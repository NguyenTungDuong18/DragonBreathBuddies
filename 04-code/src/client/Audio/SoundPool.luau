--!strict
-- SoundPool: chọn nguồn tiếng (công thức nhiều lớp ở Recipes -> mã riêng -> gói gộp -> tiếng có sẵn), giữ sẵn Sound để dùng lại, giới hạn số tiếng kêu cùng lúc.
-- Một tiếng có công thức là vài Sound chồng nhau: lớp đầu kêu ngay, lớp sau trễ vài phần trăm giây. Đông tiếng thì bỏ lớp phụ trước.
local ContentProvider = game:GetService("ContentProvider")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local AudioIds = require(script.Parent.AudioIds)
local AudioPack = require(script.Parent.AudioPack)
local AudioPackFast = require(script.Parent.AudioPackFast)
local AudioPackFight = require(script.Parent.AudioPackFight)
local Fallback = require(script.Parent.Fallback)
local Recipes = require(script.Parent.Recipes)
local SoundBook = require(script.Parent.SoundBook)

local SoundPool = {}

export type Source = { id: string, speed: number, volume: number, from: number, to: number, real: boolean, slow: boolean, -- slow: nằm trong gói dài, khoảng 0,08 giây sau Play() mới ra tiếng
	vary: number?, eq: { number }?, drive: number?, fade: number? } -- chỉ lớp của công thức có. eq: trầm, trung, cao (dB); drive: méo 0..1; fade: giây tắt dần ở chỗ cắt
export type Voice = {
	sound: Sound,
	anchor: Attachment?, -- nil: tiếng phẳng, không có vị trí
	source: Source,
	volume: number, -- độ to gốc
	speed: number,
	startedAt: number,
	busyUntil: number,
	fade: number, -- 0..1, cho tiếng lặp
	fadeTo: number,
	fadeRate: number,
	level: number, -- độ to thêm bớt lúc chạy (sóng, gió)
	held: boolean, -- tiếng lặp đang có chủ
	priority: number, -- 0 nền, 1 thường, 2 quan trọng, 3 tối quan trọng: tiếng cao hơn được giật chỗ của tiếng thấp hơn khi đông
	group: string,
	mates: { Voice }?, -- các lớp khác của cùng một tiếng lặp: dời, tắt, chỉnh to nhỏ cùng nhau
	startAt: number?, -- lớp phụ đang chờ tới giờ kêu
	skip: number, -- bỏ qua ngần ấy giây đầu
}

SoundPool.groups = {} :: { [string]: SoundGroup }
SoundPool.clock = 0
-- Tiếng không có mã hoặc đang dùng tiếng tạm: tên -> "thiếu" | "tạm". Trong Studio cũng in ra Output một lần mỗi tiếng.
SoundPool.fallbackLog = {} :: { [string]: string }

local sources: { [string]: Source | false } = {}
local dead: { [string]: boolean } = {} -- file không nạp được: im luôn
local pools: { [string]: { flat: { Voice }, placed: { Voice } } } = {}
local loops: { Voice } = {}
local lastPlay: { [string]: number } = {}
local random = Random.new()
local home: Instance? = nil
local muted = false
local reverbs: { ReverbSoundEffect } = {}
-- Vang theo nơi: { độ ướt (dB), độ dài (giây), độ dày }. Rừng tán xạ ngắn và mờ, sân đá dội rõ, hang vang dài
local SPACES: { [string]: { number } } = { Open = { -24, 1.1, 0.5 }, Forest = { -17, 1.7, 0.35 }, Deep = { -13, 2, 0.45 }, Yard = { -14, 2.3, 0.7 }, Cave = { -7, 3.4, 0.8 } }
local space, spaceNow = SPACES.Open, table.clone(SPACES.Open)
local tails: { Voice } = {} -- tiếng ngắn bị cắt giữa chừng: nhỏ dần ở cuối cho khỏi "tách"
local waiting: { Voice } = {} -- lớp phụ chờ tới giờ
local LOOP_EDGE = 0.35 -- giây: tiếng lặp thu thật nhỏ dần rồi to lại quanh chỗ nối, khỏi nghe vấp
local SPARE = 8 -- chỉ còn chừng này chỗ trống thì thôi phát lớp phụ (tiếng tối quan trọng vẫn đủ lớp)
local lastVariant: { [string]: number } = {}

local function normalise(id: string?): string?
	if not id then
		return nil
	end
	local digits = string.match(id, "%d%d%d+")
	return if digits then "rbxassetid://" .. digits else nil
end

local function logFallback(name: string, state: string)
	if SoundPool.fallbackLog[name] or Recipes.book[name] then -- có công thức mà tới đây là đang nghe bản B, bản cũ vốn không có tiếng này
		return
	end
	SoundPool.fallbackLog[name] = state
	local ok, studio = pcall(function()
		return RunService:IsStudio()
	end)
	if ok and studio then
		warn(`[DBB] Âm thanh: {name} {if state == "thiếu" then "chưa có mã nên im lặng (dán mã vào AudioIds)" else "đang dùng tiếng tạm"}`)
	end
end

-- Nguồn của một tiếng; name có thể là "EggCrack2". Thứ tự: mã riêng, gói cũ, gói nhanh, gói chiến đấu, tiếng tạm (chỉ tiếng cũ), không có thì im
function SoundPool.sourceOf(name: string): Source?
	local known = sources[name]
	if known ~= nil then
		return if known and not dead[known.id] then known else nil
	end
	local found: Source? = nil
	local own = normalise(AudioIds[name])
	local region: { any }? = nil
	local pack: string? = nil
	for _, book in { AudioPack, AudioPackFast, AudioPackFight } do -- region[3] = "Sfx", "Loop", "Fast1".. hoặc "Fight"
		region = book[name]
		pack = if region then normalise(AudioIds[tostring(region[3]) .. "Pack"]) else nil
		if pack then
			break
		end
	end
	if own then
		found = { id = own, speed = 1, volume = 1, from = 0, to = 0, real = true, slow = false } :: Source
	elseif pack and region then
		-- 0,7: gói cũ ép to hơn bản thu thật, hạ xuống để nghe A/B ngang nhau (đo bằng art/audio/do_tron.luau)
		found = { id = pack, speed = 1, volume = 0.7, from = region[1] :: number, to = region[2] :: number, real = true, slow = not string.find(tostring(region[3]), "^Fast") } :: Source
	else
		local ref = Fallback.refs[name] or Fallback.refs[(string.gsub(name, "%d$", ""))]
		if ref then
			found = { id = ref.file, speed = ref.speed, volume = ref.volume, from = 0, to = 0, real = false, slow = false } :: Source
		end
		-- Chỉ ghi nhận khi thật sự tiếng này có trong sách tiếng (tên lạ gọi nhầm không làm bẩn nhật ký)
		if SoundBook.entries[name] or SoundBook.entries[(string.gsub(name, "%d$", ""))] then
			logFallback(name, if found then "tạm" else "thiếu")
		end
	end
	sources[name] = found or false
	return if found and not dead[found.id] then found else nil
end

function SoundPool.init()
	for _, name in { "Music", "Sfx", "Ui", "Dragon", "Ambient" } do
		local old = SoundService:FindFirstChild("DBB_" .. name)
		if old then
			old:Destroy()
		end
		local group = Instance.new("SoundGroup")
		group.Name = "DBB_" .. name
		group.Volume = 1
		group.Parent = SoundService
		SoundPool.groups[name] = group
	end
	-- Vang chung cho tiếng động và tiếng rồng, đổi theo nơi bằng setSpace. Nén: nhiều tiếng chồng nhau vẫn dày mà không vỡ
	table.clear(reverbs)
	for _, name in { "Sfx", "Dragon" } do
		local room = Instance.new("ReverbSoundEffect")
		room.Name = "DBB_Vang"
		room.WetLevel, room.DecayTime, room.Density = spaceNow[1], spaceNow[2], spaceNow[3]
		room.Diffusion = 0.85
		room.DryLevel = 0
		room.Parent = SoundPool.groups[name]
		table.insert(reverbs, room)
		local glue = Instance.new("CompressorSoundEffect")
		glue.Name = "DBB_Nen"
		glue.Threshold, glue.Ratio, glue.Attack, glue.Release, glue.GainMakeup = -14, 3, 0.1, 0.25, 0
		glue.Priority = 1
		glue.Parent = SoundPool.groups[name]
	end
	-- Tiếng động to lên thì nhạc tự lùi một chút (đòn đánh luôn nổi hơn nhạc)
	local dip = Instance.new("CompressorSoundEffect")
	dip.Name = "DBB_NhacLui"
	dip.Threshold, dip.Ratio, dip.Attack, dip.Release = -26, 3, 0.1, 0.4
	dip.SideChain = SoundPool.groups.Sfx
	dip.Parent = SoundPool.groups.Music
	-- Gió, rừng, sóng cũng lùi khi có đòn hoặc tiếng gầm, lùi sâu hơn nhạc
	for _, name in { "Sfx", "Dragon" } do
		local back = Instance.new("CompressorSoundEffect")
		back.Name = "DBB_NenLui"
		back.Threshold, back.Ratio, back.Attack, back.Release = -30, 4, 0.1, 0.6
		back.SideChain = SoundPool.groups[name]
		back.Parent = SoundPool.groups.Ambient
	end
	local folder = Instance.new("Folder")
	folder.Name = "DBB_Sounds"
	folder.Parent = SoundService
	home = folder
end

local function configure(sound: Sound, source: Source, loop: boolean)
	sound.SoundId = source.id
	sound.Looped = loop
	if source.to > source.from then
		local region = NumberRange.new(source.from, source.to)
		sound.PlaybackRegionsEnabled = true
		sound.PlaybackRegion = region
		sound.LoopRegion = region
	end
end

function SoundPool.newVoice(name: string, entry: SoundBook.Entry, source: Source, placed: boolean): Voice
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundGroup = SoundPool.groups[entry.group]
	sound.Volume = 0
	configure(sound, source, entry.loop)
	local anchor: Attachment? = nil
	if placed then
		-- Attachment trên Terrain: có vị trí trong thế giới mà không cần Part
		local point = Instance.new("Attachment")
		point.Name = "DBB_Tieng"
		point.Parent = Workspace.Terrain
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		sound.RollOffMinDistance = entry.near
		sound.RollOffMaxDistance = entry.far
		sound.Parent = point
		anchor = point
	else
		sound.Parent = home
	end
	local tone = source.eq
	if placed or tone then
		-- Xa thì tối đi: Equalizer hạ tiếng cao theo khoảng cách lúc bắt đầu phát (cộng với màu tiếng của công thức)
		local eq = Instance.new("EqualizerSoundEffect")
		eq.Name = "DBB_Xa"
		eq.LowGain, eq.MidGain, eq.HighGain = if tone then tone[1] else 0, if tone then tone[2] else 0, if tone then tone[3] else 0
		eq.Parent = sound
	end
	if source.drive then
		local drive = Instance.new("DistortionSoundEffect")
		drive.Level = source.drive
		drive.Parent = sound
	end
	return {
		sound = sound,
		anchor = anchor,
		source = source,
		volume = 0,
		speed = 1,
		startedAt = 0,
		busyUntil = 0,
		fade = 0,
		fadeTo = 0,
		fadeRate = 4,
		level = 1,
		held = false,
		priority = entry.priority,
		group = entry.group,
		skip = 0,
	}
end

-- File không có trên máy: đợi 10 giây không nạp được thì bỏ hẳn, không thử lại nên không báo lỗi lặp
local function watchLoad(voice: Voice)
	local sound, id = voice.sound, voice.source.id
	task.delay(10, function()
		pcall(function()
			if not sound.IsLoaded and sound.TimeLength == 0 then
				dead[id] = true
				sound:Stop()
			end
		end)
	end)
end

local function distanceTo(position: Vector3): number
	local camera = Workspace.CurrentCamera
	return if camera then (camera.CFrame.Position - position).Magnitude else 0
end

local function near(position: Vector3, far: number): boolean
	return distanceTo(position) <= far
end

local function playing(voice: Voice): boolean
	return voice.held or voice.busyUntil > SoundPool.clock
end

-- Số tiếng đang kêu (không tính nhạc). Tiếng lặp có chủ cũng tính.
local function activeCount(): number
	local n = 0
	for _, pool in pools do
		for _, list in { pool.flat, pool.placed } do
			for _, voice in list do
				if voice.group ~= "Music" and playing(voice) then
					n += 1
				end
			end
		end
	end
	return n
end

function SoundPool.activeCount(): number -- cho bài kiểm tra
	return activeCount()
end

-- Đủ số tiếng: giật chỗ của tiếng ngắn có ưu tiên thấp hơn (thấp nhất trước, cũ nhất trước). Không có thì tiếng mới bị bỏ.
local function steal(priority: number): boolean
	local victim: Voice? = nil
	for _, pool in pools do
		for _, list in { pool.flat, pool.placed } do
			for _, voice in list do
				if voice.group ~= "Music" and not voice.held and voice.busyUntil > SoundPool.clock and voice.priority < priority then
					if not victim or voice.priority < victim.priority or (voice.priority == victim.priority and voice.startedAt < victim.startedAt) then
						victim = voice
					end
				end
			end
		end
	end
	if victim then
		victim.sound:Stop()
		victim.busyUntil, victim.startAt = 0, nil
		return true
	end
	return false
end

-- key: mỗi lớp mỗi bản thu có kho Sound riêng (đổi SoundId lúc chơi thì phải nạp lại, trễ)
local function pickVoice(key: string, name: string, entry: SoundBook.Entry, source: Source, placed: boolean): Voice?
	local pool = pools[key]
	if not pool then
		pool = { flat = {}, placed = {} }
		pools[key] = pool
	end
	local list = if placed then pool.placed else pool.flat
	local oldest: Voice? = nil
	for _, voice in list do
		if not voice.held and voice.busyUntil <= SoundPool.clock and voice.fade <= 0 then
			return voice
		end
		if not oldest or voice.startedAt < oldest.startedAt then
			oldest = voice
		end
	end
	if #list < entry.voices then
		local voice = SoundPool.newVoice(name, entry, source, placed)
		table.insert(list, voice)
		watchLoad(voice)
		return voice
	end
	return if entry.loop then nil else oldest -- đủ số tiếng rồi: tiếng ngắn cũ nhất nhường chỗ, tiếng lặp thì thôi
end

-- Tiếng này có được kêu lúc này không (tên lạ, tắt tiếng, vừa kêu xong, ngoài tầm nghe thì không)
local function admit(name: string, position: Vector3?): (SoundBook.Entry?, string)
	local base = string.gsub(name, "%d$", "")
	local entry = SoundBook.entries[name] or SoundBook.entries[base]
	if not entry or muted and entry.group ~= "Music" then
		return nil, base
	end
	if SoundPool.clock - (lastPlay[base] or -math.huge) < entry.gap or (position and not near(position, entry.far)) then
		return nil, base
	end
	return entry, base
end

-- Bốc ngẫu nhiên 1..count, không lặp lại bản vừa phát để tai không nhận ra
local function pickIndex(key: string, count: number): number
	local index = random:NextInteger(1, count)
	if count > 1 and index == lastVariant[key] then
		index = index % count + 1
	end
	lastVariant[key] = index
	return index
end

-- Xa thì đục: hạ tiếng cao theo khoảng cách tới máy quay
local function dull(voice: Voice, position: Vector3)
	local eq = voice.sound:FindFirstChild("DBB_Xa")
	if eq and eq:IsA("EqualizerSoundEffect") then
		local tone, near0, far0 = voice.source.eq, voice.sound.RollOffMinDistance, voice.sound.RollOffMaxDistance
		eq.HighGain = (if tone then tone[3] else 0) - math.clamp((distanceTo(position) - near0) / math.max(1, far0 - near0), 0, 1) * 16
	end
end

-- Lấy một Sound cho nguồn này, đặt sẵn độ to, cao độ, chỗ đứng. Hết chỗ thì trả nil
local function equip(key: string, name: string, entry: SoundBook.Entry, source: Source, position: Vector3?, volume: number, speed: number): Voice?
	-- Đang đông tiếng: tiếng ưu tiên cao giật chỗ tiếng thấp hơn, không giật được thì bỏ tiếng mới
	if entry.group ~= "Music" and activeCount() >= SoundBook.MAX_ACTIVE and not steal(entry.priority) then
		return nil
	end
	local voice = pickVoice(key, name, entry, source, position ~= nil)
	if not voice then
		return nil
	end
	voice.priority, voice.group = entry.priority, entry.group
	voice.volume = entry.volume * source.volume * volume
	voice.speed = source.speed * speed * (1 + (random:NextNumber() * 2 - 1) * (source.vary or entry.vary))
	voice.startedAt = SoundPool.clock
	voice.busyUntil = SoundPool.clock + 0.05 -- giữ chỗ ngay để lớp kế đếm đúng số tiếng; play đặt lại
	voice.startAt, voice.skip, voice.mates = nil, 0, nil
	voice.sound.PlaybackSpeed = voice.speed
	if voice.anchor and position then
		voice.anchor.WorldPosition = position
		dull(voice, position)
	end
	return voice
end

-- Các lớp của một tiếng, đã sẵn sàng phát: { voice, trễ }. Tiếng chưa có công thức thì là một lớp lấy từ gói cũ
local function prepare(name: string, position: Vector3?, volume: number, speed: number): { { voice: Voice, at: number } }
	local out = {}
	local entry, base = admit(name, position)
	if not entry then
		return out
	end
	local recipe = Recipes.of(name)
	if not recipe then
		local pick = if entry.variants > 1 and name == base then base .. pickIndex(base, entry.variants) else name
		local source = SoundPool.sourceOf(pick)
		local voice = if source then equip(pick, pick, entry, source, position, volume, speed) else nil
		if voice then
			table.insert(out, { voice = voice, at = 0 })
		end
	else
		for i, layer in recipe do
			if i > 1 and entry.priority < 3 and activeCount() >= SoundBook.MAX_ACTIVE - SPARE then
				break
			end
			local key = Recipes.key(name, i)
			local take = pickIndex(key, #layer.sources)
			local source: Source = layer.sources[take]
			if not dead[source.id] then
				-- Lớp phụ mang tên "+Tên" để đếm tiếng thì chỉ đếm lớp chính
				local voice = equip(key .. "/" .. take, if i == 1 then name else "+" .. name, entry, source, position, volume, speed)
				if voice then
					table.insert(out, { voice = voice, at = layer.at })
				end
			end
		end
	end
	if #out > 0 then
		lastPlay[base] = SoundPool.clock
	end
	return out
end

local function lengthOf(voice: Voice): number
	local source = voice.source
	if source.to > source.from then
		return source.to - source.from
	end
	local ok, length = pcall(function()
		return voice.sound.TimeLength
	end)
	return if ok and length > 0 then length else 1.5 -- chưa nạp xong thì đoán
end

local function fire(voice: Voice)
	voice.startAt = nil
	voice.sound.Volume = voice.volume
	voice.sound.TimePosition = voice.source.from + voice.skip
	voice.sound:Play()
end

-- Phát một tiếng ngắn, trả về lớp chính
-- seek: bỏ qua ngần ấy giây đầu (tiếng đến trễ so với mốc server)
function SoundPool.play(name: string, position: Vector3?, volume: number?, speed: number?, seek: number?): Voice?
	local late = math.max(0, seek or 0)
	local first: Voice? = nil
	for _, item in prepare(name, position, volume or 1, speed or 1) do
		local voice, wait = item.voice, item.at - late
		voice.skip = math.max(0, -wait) * voice.speed -- TimePosition tính theo giây của file
		local left = lengthOf(voice) - voice.skip
		if left > 0 then
			voice.busyUntil = SoundPool.clock + math.max(0, wait) + math.max(0.05, left / voice.speed)
			if wait > 0 then
				voice.startAt = SoundPool.clock + wait
				if not table.find(waiting, voice) then
					table.insert(waiting, voice)
				end
			else
				fire(voice)
			end
			if voice.source.fade and not table.find(tails, voice) then
				table.insert(tails, voice)
			end
			first = first or voice
		end
	end
	return first
end

-- Bật tiếng lặp, trả về voice để dời chỗ (move) và tắt (release)
function SoundPool.hold(name: string, position: Vector3?, fadeIn: number): Voice?
	local first: Voice? = nil
	for _, item in prepare(name, position, 1, 1) do
		local voice = item.voice
		voice.held = true
		voice.fade, voice.fadeTo, voice.fadeRate, voice.level = 0, 1, 1 / fadeIn, 1
		voice.sound.Volume = 0
		voice.sound.TimePosition = voice.source.from + (if voice.source.vary then LOOP_EDGE else 0)
		voice.sound:Play()
		if not table.find(loops, voice) then
			table.insert(loops, voice)
		end
		if first then
			local mates = first.mates or {}
			table.insert(mates, voice)
			first.mates = mates
		else
			first = voice
		end
	end
	return first
end

local function each(voice: Voice, action: (Voice) -> ())
	action(voice)
	for _, mate in voice.mates or {} do
		action(mate)
	end
end

function SoundPool.release(voice: Voice, fadeOut: number)
	each(voice, function(item)
		item.held = false
		item.fadeTo, item.fadeRate = 0, 1 / fadeOut
	end)
end

-- Chỗ nối của tiếng lặp thu thật: nhỏ dần trước khi hết đoạn, to dần khi vào lại
local function loopEdge(voice: Voice): number
	local source = voice.source
	if not source.vary then
		return 1 -- vòng lặp cũ đã khít sẵn trong file
	end
	local at = voice.sound.TimePosition
	return math.clamp(math.min(at - source.from, source.to - at) / LOOP_EDGE, 0, 1)
end

local function refresh(voice: Voice)
	voice.sound.Volume = voice.volume * voice.fade * voice.level * loopEdge(voice)
end

function SoundPool.setLevel(voice: Voice, level: number)
	each(voice, function(item)
		item.level = level
		refresh(item)
	end)
end

-- Đổi cao độ tiếng lặp (gió theo tốc độ)
function SoundPool.setPitch(voice: Voice, ratio: number)
	each(voice, function(item)
		item.sound.PlaybackSpeed = item.speed * ratio
	end)
end

function SoundPool.move(voice: Voice, position: Vector3)
	each(voice, function(item)
		if item.anchor then
			item.anchor.WorldPosition = position
			dull(item, position)
		end
	end)
end

-- Vang theo nơi: "Open", "Forest", "Yard", "Cave"; đổi từ từ trong step
function SoundPool.setSpace(name: string)
	space = SPACES[name]
end

-- 0 ngoài trời, 1 trong hang (cho bài kiểm tra)
function SoundPool.reverbLevel(): number
	return (spaceNow[2] - SPACES.Open[2]) / (SPACES.Cave[2] - SPACES.Open[2])
end

-- Tiếng nằm trong gói dài ra chậm chừng này giây: ai hẹn giờ thì gọi sớm lên cho khớp hình
function SoundPool.lead(name: string): number
	local entry = SoundBook.entries[name]
	if not entry or Recipes.of(name) then
		return 0
	end
	local source = SoundPool.sourceOf(if entry.variants > 1 then name .. "1" else name)
	return if source and source.slow then 0.08 else 0
end

-- Tắt tiếng động: im ngay cả những tiếng lặp
function SoundPool.setMuted(on: boolean)
	muted = on
end

function SoundPool.step(dt: number)
	SoundPool.clock += dt
	if math.abs(spaceNow[2] - space[2]) > 0.01 then
		for i = 1, 3 do
			spaceNow[i] += (space[i] - spaceNow[i]) * (1 - math.exp(-1.5 * dt))
		end
		for _, room in reverbs do
			room.WetLevel, room.DecayTime, room.Density = spaceNow[1], spaceNow[2], spaceNow[3]
		end
	end
	for i = #waiting, 1, -1 do
		local voice = waiting[i]
		local due = voice.startAt
		if not due or SoundPool.clock >= due then
			table.remove(waiting, i)
			if due then
				fire(voice)
			end
		end
	end
	for i = #tails, 1, -1 do
		local voice = tails[i]
		local left = voice.busyUntil - SoundPool.clock
		if left <= 0 then
			table.remove(tails, i)
		elseif not voice.startAt then
			voice.sound.Volume = voice.volume * math.clamp(left / (voice.source.fade or 0.01), 0, 1)
		end
	end
	for i = #loops, 1, -1 do
		local voice = loops[i]
		if voice.fade ~= voice.fadeTo then
			local change = voice.fadeRate * dt
			voice.fade = if voice.fade < voice.fadeTo then math.min(voice.fadeTo, voice.fade + change) else math.max(voice.fadeTo, voice.fade - change)
			refresh(voice)
		elseif voice.source.vary then
			refresh(voice)
		end
		if voice.fade <= 0 and not voice.held then
			voice.sound:Stop()
			table.remove(loops, i)
		end
	end
end

-- Nạp trước những tiếng cần kêu đúng lúc. Giữ lại một Sound cho mỗi file ngắn: hủy đi là Roblox dỡ file, lần phát sau trễ 0,3 giây (đo trong Studio)
local KEEP_UNDER = 12 -- giây; file dài hơn là tiếng nền, trễ không sao
local kept: { [string]: boolean } = {}
function SoundPool.preload(names: { string })
	-- Đưa Sound chứ không đưa chuỗi mã: chuỗi mã bị Roblox nạp như ảnh và báo lỗi "Asset type does not match"
	local list: { Sound } = {}
	local seen: { [string]: boolean } = {}
	local function want(source: Source?)
		if source and not seen[source.id] and not kept[source.id] then
			seen[source.id] = true
			local sound = Instance.new("Sound")
			sound.SoundId = source.id
			sound.Parent = home
			table.insert(list, sound)
		end
	end
	for _, name in names do
		local recipe = Recipes.of(name)
		if recipe then
			for _, layer in recipe do
				for _, source in layer.sources do
					want(source)
				end
			end
		else
			want(SoundPool.sourceOf(name))
		end
	end
	pcall(function()
		ContentProvider:PreloadAsync(list)
	end)
	for _, sound in list do
		if sound.IsLoaded and sound.TimeLength < KEEP_UNDER then
			sound.Name = "DBB_Giu"
			kept[sound.SoundId] = true
		else
			sound:Destroy()
		end
	end
end

return SoundPool
