--!strict
-- Music: nhạc nền theo vùng, phối LỚP THẬT. Plaza, Bay, Flight mỗi bài có 3 lớp cùng độ dài từng mẫu, phát đồng bộ:
--   Nen (dây nền + trầm), GiaiDieu (sáo, đàn tranh, đàn bầu, nhị), Trong (bộ gõ).
-- Mỗi tình huống chọn mức từng lớp; đổi mức chỉ bắt đầu ở phách kế tiếp (chuyển lớp theo nhịp) rồi trượt êm trong 2-3 phách.
-- Bay và Flight cùng nhịp, cùng hòa thanh, cùng độ dài nên chia chung một đồng hồ: chuyển qua lại không lệch.
-- Bamboo (Rừng tre) cũng ba lớp, nhưng lớp Trong là bộ gõ CHIẾN ĐẤU: chỉ vào khi đang đánh (Music.combat), ra êm khi ngừng đánh.
-- Boss1, Boss2 (Mộc Tinh, hai giai đoạn): mỗi giai đoạn một file, chuyển nhanh khi đổi giai đoạn (Music.setBossPhase).
-- Cave, Hatch (cảnh trứng nở, 10 giây, một lần), Night (treo máy) chỉ một file.
-- Chưa có mã nhạc thì chơi một giai điệu rất thưa bằng tiếng ping có sẵn.
local Fallback = require(script.Parent.Fallback)
local SoundBook = require(script.Parent.SoundBook)
local SoundPool = require(script.Parent.SoundPool)

local Music = {}

type Stem = { name: string, stem: string, voice: SoundPool.Voice?, playing: boolean, level: number, goal: number, idle: number }
type Set = { name: string, family: string, stems: { Stem }, weight: number, goal: number, beat: number, length: number }

-- Nhịp (giây mỗi phách) và độ dài vòng của từng bài, khớp art/audio/nhac_*.py
local BEAT: { [string]: number } = { Plaza = 0.6, Bay = 60 / 108, Flight = 60 / 108, Bamboo = 60 / 96, Boss1 = 60 / 112, Boss2 = 60 / 126, Cave = 1, Hatch = 1, Night = 1 }
local LENGTH: { [string]: number } = { Plaza = 105.6, Bay = 115.5556, Flight = 115.5556, Bamboo = 60, Boss1 = 34.2857, Boss2 = 30.4762, Cave = 120, Hatch = 10, Night = 100 }
local FAMILY: { [string]: string } = { Plaza = "Plaza", Bay = "Bay", Flight = "Bay", Bamboo = "Bamboo", Boss1 = "Boss1", Boss2 = "Boss2", Cave = "Cave", Hatch = "Hatch", Night = "Night" }
-- Thiếu file của bài nào thì lùi về bài này (Rừng tre dùng tạm nhạc Vịnh, không để im lặng)
local FALLBACK_SET: { [string]: string } = { Boss2 = "Boss1", Boss1 = "Bamboo", Bamboo = "Bay" }
local COMBAT_HOLD = 4 -- giây giữ lớp chiến đấu sau cú đánh cuối
local SET_FADE = 2.5 -- giây chuyển bài (Plaza sang Bay, vào hang)
local KEEP = 20 -- im lặng quá lâu thì dừng hẳn cho nhẹ máy
local DRIFT = 0.03 -- lệch quá 30 ms giữa các lớp thì kéo lại
local HATCH_SECONDS = 10

local sets: { [string]: Set } = {}
local order: { Set } = {}
local zone, flight = "Plaza", false
local duck, duckGoal, duckUntil = 1, 1, 0
local level = -1
local clock, syncTimer = 0, 0
local on, focus = true, true

-- tình huống: nền luôn có; giai điệu và bộ gõ thêm bớt theo người chơi đang làm gì
local still, speed, mounted, flying = 0, 0, false, false
local burstUntil = 0
local combatUntil = 0
local bossPhase = 1
local gain = 1 -- tổng độ to nhạc (thanh Tổng x thanh Nhạc)
local sceneName: string? = nil
local sceneStart = 0
local idleFor = 0
local applied: { [string]: number } = { Nen = 1, GiaiDieu = 0.5, Trong = 0 } -- mức đã chốt ở phách trước
local wantedLevels: { [string]: number } = table.clone(applied)
local pendingAt: number? = nil
local layerAt: number? = nil
local appliedSet = "Plaza"
local pendingSet: string? = nil

-- nhạc tự sinh khi chưa có file
local pings: { Sound } = {}
local pingIndex, cell, cellTimer = 0, 0, 0

function Music.init()
	for setName, stems in SoundBook.MUSIC_SETS do
		local set: Set = { name = setName, family = FAMILY[setName], stems = {}, weight = 0, goal = 0, beat = BEAT[setName], length = LENGTH[setName] }
		for _, stem in stems do
			local name = "Music" .. setName .. stem
			local item: Stem = { name = name, stem = stem, voice = nil, playing = false, level = 0, goal = 0, idle = 0 }
			local source = SoundPool.sourceOf(name)
			if source then
				item.voice = SoundPool.newVoice(name, SoundBook.entries[name], source, false)
			end
			table.insert(set.stems, item)
		end
		sets[setName] = set
		table.insert(order, set)
	end
end

function Music.setZone(name: string)
	zone = name
end

function Music.setFlight(isFast: boolean)
	flight = isFast
end

-- Người chơi đang làm gì: cưỡi hay không, tốc độ, đang bay. Dùng để chọn lớp.
function Music.setSituation(isMounted: boolean, velocity: number, isFlying: boolean)
	mounted, speed, flying = isMounted, velocity, isFlying
end

function Music.setIdle(seconds: number)
	idleFor = seconds
end

-- Phun hơi, Hợp Hơi: bộ gõ và nền bùng lên trong vài giây
function Music.burst(seconds: number)
	burstUntil = math.max(burstUntil, clock + seconds)
end

-- Đang đánh nhau: lớp bộ gõ vào (đúng phách kế tiếp), ra êm sau COMBAT_HOLD giây không đánh
function Music.combat()
	combatUntil = clock + COMBAT_HOLD
end

function Music.inCombat(): boolean
	return clock < combatUntil
end

-- Giai đoạn của Mộc Tinh: 1 (trên 50% máu) hoặc 2
function Music.setBossPhase(phase: number)
	bossPhase = if phase >= 2 then 2 else 1
end

function Music.setGain(value: number)
	gain = math.clamp(value, 0, 1)
end

-- Cảnh nền riêng (trứng nở): "Hatch" phát đúng một lần từ đầu
function Music.scene(name: string?)
	if name == sceneName then
		return
	end
	sceneName = name
	if name then
		sceneStart = clock
		local set = sets[name]
		if set then
			for _, item in set.stems do
				if item.voice then
					item.voice.sound.TimePosition = 0
					item.playing = false -- start() sẽ Play lại từ đầu
				end
			end
		end
	end
end

function Music.sceneName(): string?
	return sceneName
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

---------------------------------------------------------------- chọn bài và lớp
local function hasVoice(setName: string): boolean
	for _, item in sets[setName].stems do
		if item.voice then
			return true
		end
	end
	return false
end

-- Bài muốn phát; thiếu file của bài đặc biệt (Hatch, Night, Flight, Bamboo, Boss) thì lùi về bài gần nhất có file, không để im lặng
local function wantedSet(): string
	local pick = zone
	if sceneName then
		pick = sceneName
	elseif zone == "Boss" then
		pick = "Boss" .. bossPhase
	elseif idleFor > 60 and zone ~= "Cave" and zone ~= "Bamboo" and not mounted then
		pick = "Night"
	elseif zone == "Bay" and flight then
		pick = "Flight"
	end
	while not sets[pick] or (pick ~= zone and not hasVoice(pick)) do
		local nextPick = FALLBACK_SET[pick]
		if not nextPick then
			pick = if sets[zone] then zone else "Plaza"
			break
		end
		pick = nextPick
	end
	return pick
end

-- Mức từng lớp cho tình huống hiện tại
local function layerGoals(setName: string): { [string]: number }
	if SoundBook.MUSIC_SETS[setName][1] == "" then
		return { [""] = 1 }
	end
	local goals: { [string]: number }
	if setName == "Bamboo" then
		goals = { Nen = 1, GiaiDieu = if speed > 1 then 0.75 else 0.6, Trong = 0 } -- Rừng tre: trống chỉ có khi đánh nhau
	elseif setName == "Flight" then
		goals = { Nen = 1, GiaiDieu = 1, Trong = 1 }
	elseif mounted and (speed > 6 or flying) then
		goals = { Nen = 1, GiaiDieu = 1, Trong = 0.7 } -- cưỡi nhanh: thêm trống
	elseif speed > 1 then
		goals = { Nen = 1, GiaiDieu = 0.75, Trong = if setName == "Plaza" then 0.35 else 0 } -- đi bộ: nền và giai điệu nhẹ
	elseif still > 4 then
		goals = { Nen = 1, GiaiDieu = 0.45, Trong = 0 } -- đứng yên: rút bớt
	else
		goals = { Nen = 1, GiaiDieu = 0.6, Trong = 0 }
	end
	if clock < combatUntil and setName ~= "Flight" then
		goals.Trong = math.max(goals.Trong, 0.9) -- đang đánh: bộ gõ thêm vào nhạc vùng
		goals.GiaiDieu = math.max(goals.GiaiDieu, 0.7)
	end
	if clock < burstUntil then
		goals.Nen = 1.1
		goals.GiaiDieu = 1
		goals.Trong = 1.2
	end
	return goals
end

local function reference(set: Set): Sound?
	for _, item in set.stems do
		if item.voice and item.playing then
			return item.voice.sound
		end
	end
	return nil
end

-- Giây còn lại tới phách kế tiếp của bài đang phát
local function secondsToBeat(): number
	local set = sets[appliedSet]
	local ref = if set then reference(set) else nil
	if not set or not ref then
		return 0
	end
	local into = ref.TimePosition % set.beat
	return set.beat - into
end

local function start(set: Set, item: Stem)
	local voice = item.voice
	if not voice or item.playing then
		return
	end
	-- Cùng họ (Bay và Flight) thì vào đúng chỗ bài đang chạy; Hatch luôn từ đầu
	local position = 0
	if set.name ~= "Hatch" then
		for _, other in order do
			if other.family == set.family and other ~= set then
				local ref = reference(other)
				if ref then
					position = ref.TimePosition
					break
				end
			end
		end
		for _, mate in set.stems do
			if mate ~= item and mate.voice and mate.playing then
				position = mate.voice.sound.TimePosition
				break
			end
		end
	end
	item.playing = true
	voice.sound.TimePosition = position
	voice.sound:Play()
end

local function stepSets(dt: number)
	local want = wantedSet()
	if not on or not focus then
		-- tắt nhạc hay rời cửa sổ: trượt về 0 nhanh, không đợi phách
		for _, set in order do
			set.goal = 0
		end
	else
		-- Đổi bài đợi tới phách kế (tối đa nửa giây) để đỡ chênh nhịp
		if want ~= appliedSet then
			if pendingSet ~= want then
				pendingSet = want
				pendingAt = clock + math.min(0.6, secondsToBeat())
			end
			if pendingAt and clock >= pendingAt then
				appliedSet = want
				pendingSet, pendingAt = nil, nil
			end
		else
			pendingSet, pendingAt = nil, nil
		end
		for _, set in order do
			set.goal = if set.name == appliedSet then 1 else 0
		end
	end
	-- Lớp: mức muốn đổi thì chốt ở phách kế tiếp, không đổi giữa phách
	local goals = layerGoals(appliedSet)
	local differs = false
	for stem, value in goals do
		if math.abs((applied[stem] or 0) - value) > 0.01 then
			differs = true
		end
	end
	if differs then
		wantedLevels = goals
		local due = layerAt or (clock + secondsToBeat())
		layerAt = due
		if clock >= due then
			for stem, value in wantedLevels do
				applied[stem] = value
			end
			layerAt = nil
		end
	else
		layerAt = nil
	end
	for _, set in order do
		local beat = set.beat
		-- cùng họ (Bay, Flight) chuyển nhanh để khớp nhịp, khác họ thì trượt lâu hơn
		local rate = if set.name == "Flight" or appliedSet == "Flight" and set.name == "Bay" then 1 / (2 * beat) else 1 / SET_FADE
		if set.weight ~= set.goal then
			local change = dt * rate
			set.weight = if set.weight < set.goal then math.min(set.goal, set.weight + change) else math.max(set.goal, set.weight - change)
		end
		for _, item in set.stems do
			local voice = item.voice
			if voice then
				local target = (applied[item.stem] or (if item.stem == "" then 1 else 0)) * set.weight
				item.goal = target
				-- Mức từng lớp trượt trong khoảng hai phách, vào chậm hơn một chút để không bật gắt
				local step = dt / (if target > item.level then 2 * beat else 3 * beat)
				item.level = if item.level < target then math.min(target, item.level + step) else math.max(target, item.level - step)
				if set.weight > 0 and (item.stem == "" or (applied[item.stem] or 0) > 0 or item.level > 0) then
					start(set, item)
				end
				local volume = SoundBook.entries[item.name].volume * item.level
				-- Hatch tàn dần ở giây cuối
				if set.name == "Hatch" and sceneName == "Hatch" then
					local left = HATCH_SECONDS - (clock - sceneStart)
					volume *= math.clamp(left / 1.2, 0, 1)
				end
				voice.sound.Volume = volume
				if item.level <= 0.0005 and item.playing then
					item.idle += dt
					if item.idle > KEEP or set.name == "Hatch" then
						voice.sound:Pause()
						item.playing = false
						item.idle = 0
					end
				else
					item.idle = 0
				end
			end
		end
	end
	-- Hatch xong thì trả lại nhạc thường
	if sceneName == "Hatch" and clock - sceneStart > HATCH_SECONDS then
		sceneName = nil
	end
end

-- Giữ các lớp của cùng một bài khít nhau: lệch quá 30 ms thì kéo về lớp đầu tiên đang phát
local function syncStems()
	for _, set in order do
		if set.name ~= "Hatch" then
			local head: Sound? = nil
			for _, item in set.stems do
				local voice = item.voice
				if voice and item.playing then
					if not head then
						head = voice.sound
					else
						local diff = voice.sound.TimePosition - head.TimePosition
						local half = set.length / 2
						diff = (diff + half) % set.length - half
						if math.abs(diff) > DRIFT then
							voice.sound.TimePosition = head.TimePosition
						end
					end
				end
			end
		end
	end
	-- Bay và Flight chung đồng hồ
	local bay, fast = sets.Bay, sets.Flight
	local a, b = reference(bay), reference(fast)
	if a and b then
		local diff = b.TimePosition - a.TimePosition
		local half = bay.length / 2
		diff = (diff + half) % bay.length - half
		if math.abs(diff) > DRIFT then
			(if bay.weight <= fast.weight then a else b).TimePosition = (if bay.weight <= fast.weight then b else a).TimePosition
		end
	end
end

---------------------------------------------------------------- nhạc tự sinh
local function ping(pitch: number, volume: number)
	pingIndex = pingIndex % 8 + 1
	local sound = pings[pingIndex]
	if not sound then
		local source: SoundPool.Source = { id = Fallback.PING, speed = 1, volume = 1, from = 0, to = 0, real = false }
		sound = SoundPool.newVoice("NhacTam", { group = "Music", volume = 1, near = 10, far = 60, voices = 8, vary = 0, loop = false, variants = 1, gap = 0, priority = 1 }, source, false).sound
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
	local name = if zone == "Bay" or zone == "Plaza" or zone == "Cave" then zone else "Plaza"
	local tune = Fallback.tunes[name]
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
	still = if speed < 1 and not mounted then still + dt else 0
	stepSets(dt)
	syncTimer += dt
	if syncTimer > 1 then
		syncTimer = 0
		syncStems()
	end
	if not hasVoice(wantedSet()) then
		stepTune(dt)
	end
	if clock >= duckUntil then
		duckGoal = 1
	end
	duck += (duckGoal - duck) * (1 - math.exp(-(if duckGoal < duck then 9 else 1.6) * dt))
	local goal = if on and focus then duck * gain else 0
	if math.abs(goal - level) > 0.004 then
		level = goal
		SoundPool.groups.Music.Volume = level
	end
end

---------------------------------------------------------------- cho bài kiểm tra
-- Tên bài đang chọn, mức đã chốt của ba lớp, mức hạ nhạc
function Music.state(): (string, { [string]: number }, number)
	return appliedSet, applied, duck
end

-- Mức hiện tại (đang trượt) của một lớp: Music.levelOf("Bay", "Trong")
function Music.levelOf(setName: string, stem: string): number
	local set = sets[setName]
	for _, item in set.stems do
		if item.stem == stem then
			return item.level
		end
	end
	return 0
end

function Music.weightOf(setName: string): number
	return sets[setName].weight
end

return Music
