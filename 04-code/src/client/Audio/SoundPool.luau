--!strict
-- SoundPool: chọn nguồn tiếng (mã riêng -> gói gộp -> tiếng có sẵn), giữ sẵn Sound để dùng lại, giới hạn số tiếng kêu cùng lúc.
local ContentProvider = game:GetService("ContentProvider")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local AudioIds = require(script.Parent.AudioIds)
local AudioPack = require(script.Parent.AudioPack)
local AudioPackFast = require(script.Parent.AudioPackFast)
local AudioPackFight = require(script.Parent.AudioPackFight)
local Fallback = require(script.Parent.Fallback)
local SoundBook = require(script.Parent.SoundBook)

local SoundPool = {}

export type Source = { id: string, speed: number, volume: number, from: number, to: number, real: boolean, slow: boolean } -- slow: nằm trong gói dài, khoảng 0,08 giây sau Play() mới ra tiếng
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
local reverbGoal, reverbNow = 0, 0 -- 0 ngoài trời, 1 trong hang
local lastVariant: { [string]: string } = {}

local function normalise(id: string?): string?
	if not id then
		return nil
	end
	local digits = string.match(id, "%d%d%d+")
	return if digits then "rbxassetid://" .. digits else nil
end

local function logFallback(name: string, state: string)
	if SoundPool.fallbackLog[name] then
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
		found = { id = own, speed = 1, volume = 1, from = 0, to = 0, real = true, slow = false }
	elseif pack and region then
		found = { id = pack, speed = 1, volume = 1, from = region[1] :: number, to = region[2] :: number, real = true, slow = not string.find(tostring(region[3]), "^Fast") }
	else
		local ref = Fallback.refs[name] or Fallback.refs[(string.gsub(name, "%d$", ""))]
		if ref then
			found = { id = ref.file, speed = ref.speed, volume = ref.volume, from = 0, to = 0, real = false, slow = false }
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
	for _, name in { "Music", "Sfx", "Ui", "Dragon" } do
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
	-- Vang chung cho tiếng động và tiếng rồng: ngoài trời gần như khô, trong hang vang dài (đổi bằng setReverb)
	table.clear(reverbs)
	for _, name in { "Sfx", "Dragon" } do
		local room = Instance.new("ReverbSoundEffect")
		room.Name = "DBB_Vang"
		room.DecayTime = 1.2
		room.Density = 0.6
		room.Diffusion = 0.7
		room.DryLevel = 0
		room.WetLevel = -22
		room.Parent = SoundPool.groups[name]
		table.insert(reverbs, room)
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
		-- Xa thì tối đi: Equalizer hạ tiếng cao theo khoảng cách lúc bắt đầu phát
		local eq = Instance.new("EqualizerSoundEffect")
		eq.Name = "DBB_Xa"
		eq.HighGain = 0
		eq.Parent = sound
	else
		sound.Parent = home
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
		victim.busyUntil = 0
		return true
	end
	return false
end

local function pickVoice(name: string, entry: SoundBook.Entry, source: Source, placed: boolean): Voice?
	local pool = pools[name]
	if not pool then
		pool = { flat = {}, placed = {} }
		pools[name] = pool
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

local function prepare(name: string, position: Vector3?, volume: number, speed: number): (Voice?, SoundBook.Entry?)
	local base = string.gsub(name, "%d$", "")
	local entry = SoundBook.entries[name] or SoundBook.entries[base]
	if not entry or muted and entry.group ~= "Music" then
		return nil, nil
	end
	local now = SoundPool.clock
	if now - (lastPlay[base] or -math.huge) < entry.gap or (position and not near(position, entry.far)) then
		return nil, nil
	end
	local pick = name
	if entry.variants > 1 and name == base then
		-- Bản biến thể không lặp lại bản vừa phát để tai không nhận ra
		local index = random:NextInteger(1, entry.variants)
		if base .. index == lastVariant[base] then
			index = index % entry.variants + 1
		end
		pick = base .. index
		lastVariant[base] = pick
	end
	local source = SoundPool.sourceOf(pick)
	if not source then
		return nil, nil
	end
	-- Đang đông tiếng: tiếng ưu tiên cao giật chỗ tiếng thấp hơn, không giật được thì bỏ tiếng mới
	if entry.group ~= "Music" and activeCount() >= SoundBook.MAX_ACTIVE and not steal(entry.priority) then
		return nil, nil
	end
	lastPlay[base] = now
	local voice = pickVoice(pick, entry, source, position ~= nil)
	if not voice then
		return nil, nil
	end
	voice.priority, voice.group = entry.priority, entry.group
	voice.volume = entry.volume * source.volume * volume
	voice.speed = source.speed * speed * (1 + (random:NextNumber() * 2 - 1) * entry.vary)
	voice.startedAt = now
	voice.sound.PlaybackSpeed = voice.speed
	if voice.anchor and position then
		voice.anchor.WorldPosition = position
		local eq = voice.sound:FindFirstChild("DBB_Xa")
		if eq and eq:IsA("EqualizerSoundEffect") then
			eq.HighGain = -math.clamp((distanceTo(position) - entry.near) / math.max(1, entry.far - entry.near), 0, 1) * 16
		end
	end
	return voice, entry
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

-- Phát một tiếng ngắn
-- seek: bỏ qua ngần ấy giây đầu (tiếng đến trễ so với mốc server)
function SoundPool.play(name: string, position: Vector3?, volume: number?, speed: number?, seek: number?): Voice?
	local voice = prepare(name, position, volume or 1, speed or 1)
	if voice then
		local skip = math.max(0, seek or 0)
		voice.busyUntil = SoundPool.clock + math.max(0.05, lengthOf(voice) - skip) / voice.speed
		voice.sound.Volume = voice.volume
		voice.sound.TimePosition = voice.source.from + skip
		voice.sound:Play()
	end
	return voice
end

-- Bật tiếng lặp, trả về voice để dời chỗ (move) và tắt (release)
function SoundPool.hold(name: string, position: Vector3?, fadeIn: number): Voice?
	local voice = prepare(name, position, 1, 1)
	if voice then
		voice.held = true
		voice.fade, voice.fadeTo, voice.fadeRate = 0, 1, 1 / fadeIn
		voice.sound.Volume = 0
		voice.sound.TimePosition = voice.source.from
		voice.sound:Play()
		if not table.find(loops, voice) then
			table.insert(loops, voice)
		end
	end
	return voice
end

function SoundPool.release(voice: Voice, fadeOut: number)
	voice.held = false
	voice.fadeTo, voice.fadeRate = 0, 1 / fadeOut
end

function SoundPool.setLevel(voice: Voice, level: number)
	voice.level = level
	voice.sound.Volume = voice.volume * voice.fade * level
end

function SoundPool.move(voice: Voice, position: Vector3)
	if voice.anchor then
		voice.anchor.WorldPosition = position
	end
end

-- Vang theo vùng: 0 ngoài trời, 1 trong hang; đổi từ từ trong step
function SoundPool.setReverb(amount: number)
	reverbGoal = math.clamp(amount, 0, 1)
end

function SoundPool.reverbLevel(): number
	return reverbNow
end

-- Tắt tiếng động: im ngay cả những tiếng lặp
function SoundPool.setMuted(on: boolean)
	muted = on
end

function SoundPool.step(dt: number)
	SoundPool.clock += dt
	if reverbNow ~= reverbGoal then
		reverbNow += math.clamp(reverbGoal - reverbNow, -dt * 0.5, dt * 0.5)
		for _, room in reverbs do
			room.WetLevel = -22 + 15 * reverbNow
			room.DecayTime = 1.2 + 2.2 * reverbNow
		end
	end
	for i = #loops, 1, -1 do
		local voice = loops[i]
		if voice.fade ~= voice.fadeTo then
			local change = voice.fadeRate * dt
			voice.fade = if voice.fade < voice.fadeTo then math.min(voice.fadeTo, voice.fade + change) else math.max(voice.fadeTo, voice.fade - change)
			voice.sound.Volume = voice.volume * voice.fade * voice.level
		end
		if voice.fade <= 0 and not voice.held then
			voice.sound:Stop()
			table.remove(loops, i)
		end
	end
end

-- Nạp trước những tiếng cần kêu đúng lúc
function SoundPool.preload(names: { string })
	-- Đưa Sound chứ không đưa chuỗi mã: chuỗi mã bị Roblox nạp như ảnh và báo lỗi "Asset type does not match"
	local list: { Sound } = {}
	local seen: { [string]: boolean } = {}
	for _, name in names do
		local source = SoundPool.sourceOf(name)
		if source and not seen[source.id] then
			seen[source.id] = true
			local sound = Instance.new("Sound")
			sound.SoundId = source.id
			sound.Parent = home
			table.insert(list, sound)
		end
	end
	pcall(function()
		ContentProvider:PreloadAsync(list)
	end)
	for _, sound in list do
		sound:Destroy()
	end
end

return SoundPool
