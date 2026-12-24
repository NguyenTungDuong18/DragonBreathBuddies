--!strict
-- Music: nhạc nền theo vùng, chuyển bài êm, lớp "Cưỡi mây" chạy song song đúng nhịp với "Vịnh Rồng Hạ".
-- Chưa có mã nhạc thì chơi một giai điệu rất thưa bằng tiếng ping có sẵn.
local Fallback = require(script.Parent.Fallback)
local SoundBook = require(script.Parent.SoundBook)
local SoundPool = require(script.Parent.SoundPool)

local Music = {}

type Track = { name: string, voice: SoundPool.Voice?, weight: number, goal: number, idle: number, playing: boolean }

local FADE = 2.5 -- giây chuyển bài
local KEEP = 20 -- im lặng quá lâu thì dừng hẳn cho nhẹ máy
local tracks: { Track } = {}
local byName: { [string]: Track } = {}
local zone, flight = "Plaza", false
local duck, duckGoal, duckUntil = 1, 1, 0
local level = -1
local clock, syncTimer = 0, 0
local on, focus = true, true

-- nhạc tự sinh
local pings: { Sound } = {}
local pingIndex, cell, cellTimer = 0, 0, 0

function Music.init()
	for _, name in { "MusicPlaza", "MusicBay", "MusicFlight", "MusicCave" } do
		local track: Track = { name = name, voice = nil, weight = 0, goal = 0, idle = 0, playing = false }
		local source = SoundPool.sourceOf(name)
		if source then
			track.voice = SoundPool.newVoice(name, SoundBook.entries[name], source, false)
		end
		table.insert(tracks, track)
		byName[name] = track
	end
	if not byName.MusicFlight.voice then
		byName.MusicFlight = byName.MusicBay
	end
end

function Music.setZone(name: string)
	zone = name
end

function Music.setFlight(isFast: boolean)
	flight = isFast
end

-- Hạ nhạc trong lúc có khoảnh khắc lớn
function Music.duck(amount: number, seconds: number)
	if clock >= duckUntil or amount <= duckGoal then
		duckGoal = amount
	end
	duckUntil = math.max(duckUntil, clock + seconds)
end

function Music.setOn(value: boolean)
	on = value
end

function Music.setFocus(value: boolean)
	focus = value
end

local function wanted(): Track
	return byName[if zone == "Bay" then (if flight then "MusicFlight" else "MusicBay") else "Music" .. zone]
end

local function start(track: Track)
	local voice = track.voice :: SoundPool.Voice
	if track.playing then
		return
	end
	-- Hai bài của vịnh luôn chạy chung đồng hồ
	local twin = if track.name == "MusicBay" then byName.MusicFlight elseif track.name == "MusicFlight" then byName.MusicBay else nil
	track.playing = true
	voice.sound:Play()
	if twin and twin ~= track and twin.voice and twin.playing then
		voice.sound.TimePosition = twin.voice.sound.TimePosition
	end
end

local function stepTracks(dt: number)
	local want = wanted()
	for _, track in tracks do
		local voice = track.voice
		if voice then
			local target = if track == want and on then 1 else 0
			if target > 0 then
				start(track)
			end
			if track.weight ~= target then
				local change = dt / (if track.name == "MusicFlight" or (want.name == "MusicFlight" and track.name == "MusicBay") then 1.4 else FADE)
				track.weight = if track.weight < target then math.min(target, track.weight + change) else math.max(target, track.weight - change)
				-- Hai bản của vịnh giống nhau phần giai điệu nên cộng thẳng; bài khác nhau thì giữ đều công suất
				local shape = if zone == "Bay" and track.name ~= "MusicPlaza" and track.name ~= "MusicCave" then track.weight else math.sin(track.weight * math.pi / 2)
				voice.sound.Volume = SoundBook.entries[track.name].volume * shape
			end
			if track.weight == 0 and track.playing then
				track.idle += dt
				if track.idle > KEEP then
					voice.sound:Pause()
					track.playing = false
				end
			else
				track.idle = 0
			end
		end
	end
	syncTimer += dt
	if syncTimer > 2 then
		syncTimer = 0
		local bay, fast = byName.MusicBay, byName.MusicFlight
		if bay ~= fast and bay.voice and fast.voice and bay.playing and fast.playing then
			local a, b = bay.voice.sound, fast.voice.sound
			-- Chỉ chỉnh bản đang im để không nghe tiếng giật
			if math.abs(a.TimePosition - b.TimePosition) > 0.04 then
				if bay.weight == 0 then
					a.TimePosition = b.TimePosition
				elseif fast.weight == 0 then
					b.TimePosition = a.TimePosition
				end
			end
		end
	end
end

local function ping(pitch: number, volume: number)
	pingIndex = pingIndex % 8 + 1
	local sound = pings[pingIndex]
	if not sound then
		local source: SoundPool.Source = { id = Fallback.PING, speed = 1, volume = 1, from = 0, to = 0, real = false }
		sound = SoundPool.newVoice("NhacTam", { group = "Music", volume = 1, near = 10, far = 60, voices = 8, vary = 0, loop = false, variants = 1, gap = 0 }, source, false).sound
		local echo = Instance.new("ReverbSoundEffect") -- ngân dài cho đỡ khô
		echo.DecayTime = 3
		echo.WetLevel = -4
		echo.Parent = sound
		pings[pingIndex] = sound
	end
	sound.PlaybackSpeed = pitch
	sound.Volume = volume
	sound:Play()
end

local function stepTune(dt: number)
	local tune = Fallback.tunes[zone]
	if not tune or not on or not focus then
		return
	end
	cellTimer += dt
	local length = if flight and zone == "Bay" then tune.beat * 0.8 else tune.beat
	if cellTimer < length then
		return
	end
	cellTimer = if cellTimer > length * 2 then 0 else cellTimer - length
	local index = cell % #tune.melody + 1
	cell += 1
	local degree = tune.melody[index]
	if degree > 0 then
		ping(Fallback.pitch(tune, degree), tune.volume * (0.85 + 0.15 * math.sin(cell * 1.7)))
	end
	if index % 8 == 1 then
		ping(Fallback.pitch(tune, tune.low[(index - 1) // 8 % #tune.low + 1]) * 0.5, tune.volume * 0.8)
	end
end

function Music.step(dt: number)
	clock += dt
	stepTracks(dt)
	if not wanted().voice then
		stepTune(dt)
	end
	if clock >= duckUntil then
		duckGoal = 1
	end
	duck += (duckGoal - duck) * (1 - math.exp(-(if duckGoal < duck then 9 else 1.6) * dt))
	local goal = if on and focus then duck else 0
	if math.abs(goal - level) > 0.004 then
		level = goal
		SoundPool.groups.Music.Volume = level
	end
end

-- Cho bài kiểm tra
function Music.state(): (string, number, number, number)
	return wanted().name, byName.MusicBay.weight, byName.MusicFlight.weight, duck
end

return Music
