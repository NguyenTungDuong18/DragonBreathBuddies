--!strict
-- SoundPool: chọn nguồn tiếng (mã riêng -> gói gộp -> tiếng có sẵn), giữ sẵn Sound để dùng lại, giới hạn số tiếng kêu cùng lúc.
local ContentProvider = game:GetService("ContentProvider")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local AudioIds = require(script.Parent.AudioIds)
local AudioPack = require(script.Parent.AudioPack)
local Fallback = require(script.Parent.Fallback)
local SoundBook = require(script.Parent.SoundBook)

local SoundPool = {}

export type Source = { id: string, speed: number, volume: number, from: number, to: number, real: boolean }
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
}

SoundPool.groups = {} :: { [string]: SoundGroup }
SoundPool.clock = 0

local sources: { [string]: Source | false } = {}
local dead: { [string]: boolean } = {} -- file không nạp được: im luôn
local pools: { [string]: { flat: { Voice }, placed: { Voice } } } = {}
local loops: { Voice } = {}
local lastPlay: { [string]: number } = {}
local random = Random.new()
local home: Instance? = nil
local muted = false
local reverb: ReverbSoundEffect? = nil
local reverbGoal, reverbNow = 0, 0 -- 0 ngoài trời, 1 trong hang
local lastVariant: { [string]: string } = {}

local function normalise(id: string?): string?
	if not id then
		return nil
	end
	local digits = string.match(id, "%d%d%d+")
	return if digits then "rbxassetid://" .. digits else nil
end

-- Nguồn của một tiếng; name có thể là "EggCrack2"
function SoundPool.sourceOf(name: string): Source?
	local known = sources[name]
	if known ~= nil then
		return if known and not dead[known.id] then known else nil
	end
	local found: Source? = nil
	local own, region = normalise(AudioIds[name]), AudioPack[name]
	local pack = if region then normalise(AudioIds[tostring(region[3]) .. "Pack"]) else nil -- region[3] = "Sfx" hoặc "Loop"
	if own then
		found = { id = own, speed = 1, volume = 1, from = 0, to = 0, real = true }
	elseif pack and region then
		found = { id = pack, speed = 1, volume = 1, from = region[1] :: number, to = region[2] :: number, real = true }
	else
		local ref = Fallback.refs[name] or Fallback.refs[(string.gsub(name, "%d$", ""))]
		if ref then
			found = { id = ref.file, speed = ref.speed, volume = ref.volume, from = 0, to = 0, real = false }
		end
	end
	sources[name] = found or false
	return if found and not dead[found.id] then found else nil
end

function SoundPool.init()
	for _, name in { "Music", "Sfx", "Ui" } do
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
	-- Vang chung cho tiếng động: ngoài trời gần như khô, trong hang vang dài (đổi bằng setReverb)
	local room = Instance.new("ReverbSoundEffect")
	room.Name = "DBB_Vang"
	room.DecayTime = 1.2
	room.Density = 0.6
	room.Diffusion = 0.7
	room.DryLevel = 0
	room.WetLevel = -22
	room.Parent = SoundPool.groups.Sfx
	reverb = room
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

local function activeCount(): number
	local n = 0
	for _, pool in pools do
		for _, list in { pool.flat, pool.placed } do
			for _, voice in list do
				if not voice.held and voice.busyUntil > SoundPool.clock then
					n += 1
				end
			end
		end
	end
	return n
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
	if now - (lastPlay[base] or -1) < entry.gap or (position and not near(position, entry.far)) then
		return nil, nil
	end
	-- Đang đông tiếng thì bỏ tiếng thường; khúc hiệu, gầm, giao diện luôn được kêu
	if entry.priority < 2 and not entry.loop and activeCount() >= SoundBook.MAX_ACTIVE then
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
	lastPlay[base] = now
	local voice = pickVoice(pick, entry, source, position ~= nil)
	if not voice then
		return nil, nil
	end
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
function SoundPool.play(name: string, position: Vector3?, volume: number?, speed: number?): Voice?
	local voice = prepare(name, position, volume or 1, speed or 1)
	if voice then
		voice.busyUntil = SoundPool.clock + lengthOf(voice) / voice.speed
		voice.sound.Volume = voice.volume
		voice.sound.TimePosition = voice.source.from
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
	if reverb and reverbNow ~= reverbGoal then
		reverbNow += math.clamp(reverbGoal - reverbNow, -dt * 0.5, dt * 0.5)
		reverb.WetLevel = -22 + 15 * reverbNow
		reverb.DecayTime = 1.2 + 2.2 * reverbNow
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
	local list: { any } = {}
	for _, name in names do
		local source = SoundPool.sourceOf(name)
		if source and not table.find(list, source.id) then
			table.insert(list, source.id)
		end
	end
	pcall(function()
		ContentProvider:PreloadAsync(list)
	end)
end

return SoundPool
