--!strict
-- AudioController: đầu mối âm thanh. Tự nghe Remote và attribute của Player rồi phát tiếng; module khác chỉ cần:
--   init(), step(dt), ui("Click"|"Open"|"Close"|"Error"|"Buy"), play(tên, vị trí?), setMusic(on), setSound(on)
--   cue(kind, vị trí): nhận tên khoảnh khắc từ đội Cưỡi và đội Trứng để tiếng khớp đúng khung hình:
--     Cưỡi: MountRunStep, MountLeap, MountFlip, MountLand, DismountLand (cũ: YouthHop, YouthSit, AdultLeap, AdultLand, AdultRoar, Dismount)
--     Trứng: EggShake, EggCrack1, EggCrack2, EggCrack3, EggHold, EggBurst, BabyPeek, BabyShake, HatchReveal_Common|Rare|Epic|Legendary|Mythic
--   Đã nhận cue nhóm nào thì thôi tự đoán giờ nhóm đó (tránh kêu đôi); chưa từng nhận thì vẫn dùng cách cũ.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Music = require(script.Parent.Music)
local SoundPool = require(script.Parent.SoundPool)

local AudioController = {}

type Breath = { element: string, voice: SoundPool.Voice?, endsAt: number, userId: number? }
type Later = { at: number, name: string, position: Vector3?, volume: number, legacyEgg: number? }

local player = Players.LocalPlayer
local random = Random.new()
local breaths: { [string]: Breath } = {}
local queue: { Later } = {}
local clock, slowTimer = 0, 0
local soundOn, focused = true, true
local dragons: any, ride: any, layout: any = nil, nil, nil
local cuedMount = false -- có người gọi cue của cưỡi rồng thì thôi tự đoán giờ lên rồng
local everEggCue = false -- đã từng nhận cue Egg* thì bỏ hẳn cách bắt sự kiện cũ của trứng
local eggCueAt = -100 -- lần cue trứng gần nhất, để loại tiếng cũ đang xếp hàng
local lastActive = 0

-- vùng và chuyến bay
local zone = "Plaza"
local fastTime, slowTime, isFast = 0, 0, false
local flying, speed, landedFrom = false, 0, 0
local stride = 0
local sea: SoundPool.Voice?, windLo: SoundPool.Voice?, windHi: SoundPool.Voice?, cave: SoundPool.Voice? = nil, nil, nil, nil
local eggHold: SoundPool.Voice? = nil
local eggHoldUntil = 0
local seaLevel, windLevel, hiLevel, caveLevel = 0, 0, 0, 0
local bellAt, dripAt, callAt, birdAt, breatheAt = 6, 3, 14, 9, 12

-- Khớp với HatchScene và MomentChoreo (cách cũ, khi chưa có cue)
local CRACK_AT, OPEN_AT = { 1.5, 2.7, 3.8 }, 5.2
local ASCEND_REVEAL = 3.1

---------------------------------------------------------------- tiện ích
local function play(name: string, position: Vector3?, volume: number?, pitch: number?)
	if soundOn then
		SoundPool.play(name, position, volume, pitch)
	end
end

local function later(seconds: number, name: string, position: Vector3?, volume: number?, legacyEgg: number?)
	table.insert(queue, { at = clock + seconds, name = name, position = position, volume = volume or 1, legacyEgg = legacyEgg })
end

local function active()
	lastActive = clock
end

local function rootOf(who: Player?): BasePart?
	local character = who and who.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function placeOf(userId: number): Vector3?
	local root = rootOf(Players:GetPlayerByUserId(userId))
	return if root then root.Position else nil
end

local function mouthOf(key: string, userId: number?): Vector3?
	if dragons then
		local ok, mouth = pcall(dragons.getMouth, key)
		if ok and typeof(mouth) == "CFrame" then
			return mouth.Position
		end
	end
	return if userId then placeOf(userId) else nil
end

local function nearCamera(position: Vector3, within: number): boolean
	local camera = Workspace.CurrentCamera
	return camera ~= nil and (camera.CFrame.Position - position).Magnitude < within
end

---------------------------------------------------------------- hơi thở
local function endBreath(key: string)
	local breath = breaths[key]
	if breath then
		breaths[key] = nil
		if breath.voice then
			SoundPool.release(breath.voice, 0.22)
			play("BreathEnd" .. breath.element, mouthOf(key, breath.userId))
		end
	end
end

local function beginBreath(payload: any)
	local key, element = payload.key, payload.element
	if type(key) ~= "string" or type(element) ~= "string" then
		return
	end
	endBreath(key)
	local userId = tonumber((string.match(key, "^%a(%-?%d+)$")))
	local breath: Breath = { element = element, voice = nil, endsAt = clock + 2.4, userId = userId }
	breaths[key] = breath
	local position = mouthOf(key, userId)
	if userId == player.UserId then
		active()
		Music.burst(2.5) -- hơi của mình: bộ gõ bùng lên
	end
	if position and soundOn then
		play("BreathStart" .. element, position)
		breath.voice = SoundPool.hold("BreathLoop" .. element, position, 0.18)
		-- Rồng lớn gừ nhẹ trước khi thổi
		local who = if userId then Players:GetPlayerByUserId(userId) else nil
		if who and who:GetAttribute("Stage") == "Adult" and random:NextNumber() < 0.4 then
			play("AdultGrowl", position, 0.55)
		end
	end
end

local function stepBreaths()
	for key, breath in breaths do
		if clock >= breath.endsAt then
			endBreath(key)
		elseif breath.voice then
			local position = mouthOf(key, breath.userId)
			if position then
				SoundPool.move(breath.voice, position)
			end
		end
	end
end

---------------------------------------------------------------- trứng nở
local function startHatchMusic()
	if Music.sceneName() == nil then
		Music.scene("Hatch")
	end
end

local function releaseEggHold()
	if eggHold then
		SoundPool.release(eggHold, 0.25)
		eggHold = nil
	end
end

---------------------------------------------------------------- sự kiện
local HANDLERS: { [string]: (any) -> () } = {
	BreathBegan = beginBreath,
	BreathEnded = function(payload)
		endBreath(payload.key)
	end,
	FusionFired = function(payload)
		local at: Vector3 = payload.position
		local size: number = payload.scale or 1
		play("StingFusion", at, 0.6 + 0.4 * size)
		later(0.4, "TornadoBurst", at + Vector3.new(0, 6, 0), size)
		task.delay(0.45, function()
			local voice = if soundOn then SoundPool.hold("TornadoLoop", at + Vector3.new(0, 8, 0), 0.3) else nil
			if voice then
				task.delay(2.3, SoundPool.release, voice, 1)
			end
		end)
		if nearCamera(at, 160) then
			Music.duck(0.4, 2.6)
			Music.burst(3)
		end
		active()
	end,
	Reward = function(reward)
		active()
		local coins = math.clamp(math.ceil((reward.gold or 0) / 6), if (reward.gold or 0) > 0 then 1 else 0, 4)
		for i = 1, coins do
			later((i - 1) * 0.075, "Gold")
		end
		if (reward.hearts or 0) > 0 then
			later(0.3, "Heart")
		end
	end,
	Evolved = function(payload)
		active()
		local mine = payload.userId == player.UserId
		local at = if mine then nil else placeOf(payload.userId)
		if not mine and not at then
			return
		elseif payload.stage == "Adult" then
			-- Khúc hiệu dâng lên và nổ đúng giây 3,1 khi thân mới hiện ra, rồi tiếng gầm
			play("StingAscend", at)
			later(ASCEND_REVEAL + 0.5, "AdultRoar", placeOf(payload.userId))
			if mine then
				Music.duck(0.12, 6)
			end
		else
			play("StingLevelUp", at)
			later(2.2, "YouthCall", placeOf(payload.userId))
			if mine then
				Music.duck(0.35, 2.6)
			end
		end
	end,
	Hatched = function(payload)
		active()
		-- Đã có đội Trứng gọi cue thì chỉ làm phần nhạc nền, không tự đoán tiếng nữa (kẻo kêu đôi)
		if everEggCue then
			return
		end
		local mine = payload.userId == player.UserId
		local at: Vector3 = payload.position
		local egg = at + Vector3.new(0, 2, 0)
		local from = clock
		if mine then
			startHatchMusic()
		end
		for i, seconds in CRACK_AT do
			later(seconds - 0.12, "EggShake", egg, 1, from)
			later(seconds, "EggCrack" .. i, egg, 1, from)
		end
		later(OPEN_AT, "EggBurst", egg, 1, from)
		later(OPEN_AT + 0.05, "HatchReveal_" .. tostring(payload.rarity), if mine then nil else egg, 1, from)
		later(OPEN_AT + 0.9, "BabyChirp", egg, 1, from)
		if mine then
			later(OPEN_AT, "_EndHatchMusic", nil, 1, from)
			Music.duck(0.3, OPEN_AT + 2.5)
		end
	end,
}

-- Tiếng nhỏ gắn với từng cue: { trễ, tên, độ to }
local MOMENTS: { [string]: { { any } } } = {
	-- tên cũ của màn leo lên
	YouthHop = { { 0, "MountLeap", 1 } },
	YouthSit = { { 0, "YouthCall", 0.8 } },
	AdultLeap = { { 0, "MountLeap", 1 } },
	AdultLand = { { 0, "AdultLand", 1 } },
	AdultRoar = { { 0, "AdultRoar", 1 } },
	Dismount = { { 0, "DismountLand", 0.8 } },
	-- tên mới
	MountLeap = { { 0, "MountLeap", 1 } },
	MountFlip = { { 0, "MountFlip", 1 } },
	MountLand = { { 0, "MountLand", 1 } },
	DismountLand = { { 0, "DismountLand", 1 } },
	EggShake = { { 0, "EggShake", 1 } },
	EggCrack1 = { { 0, "EggCrack1", 1 } },
	EggCrack2 = { { 0, "EggCrack2", 1 } },
	EggCrack3 = { { 0, "EggCrack3", 1 } },
	BabyPeek = { { 0, "BabyPeek", 1 } },
	BabyShake = { { 0, "BabyShake", 1 } },
}

local function isEggCue(kind: string): boolean
	return string.find(kind, "^Egg") ~= nil or kind == "BabyPeek" or kind == "BabyShake" or string.find(kind, "^HatchReveal_") ~= nil
end

local function moment(kind: string, position: Vector3?)
	local stage = player:GetAttribute("Stage")
	if kind == "MountRunStep" then
		-- Bước chân theo cỡ rồng: Trưởng thành nặng, Thiếu niên nhẹ hơn
		play("MountRunStep", position)
		if stage == "Adult" then
			play("FootHeavy", position, 0.7)
		elseif stage == "Youth" then
			play("FootYouth", position, 0.55)
		end
		return
	elseif kind == "EggHold" then
		startHatchMusic()
		if not eggHold and soundOn then
			eggHold = SoundPool.hold("EggHold", position, 0.5)
			eggHoldUntil = clock + 8
		end
		return
	elseif kind == "EggBurst" then
		releaseEggHold()
		play("EggBurst", position)
		Music.duck(0.4, 2.5)
		return
	elseif string.find(kind, "^HatchReveal_") then
		releaseEggHold()
		Music.scene(nil)
		play(kind, position)
		Music.duck(0.35, 4)
		return
	end
	for _, item in MOMENTS[kind] or {} do
		play(item[2], position, item[3])
	end
	if kind == "EggShake" then
		startHatchMusic()
	end
	if kind == "AdultRoar" and position and nearCamera(position, 90) then
		Music.duck(0.3, 1.6)
	elseif kind == "MountLand" and stage == "Adult" then
		play("AdultLand", position, 0.5)
	end
end

function AudioController.cue(kind: string, where: any)
	active()
	if isEggCue(kind) then
		everEggCue = true
		eggCueAt = clock
	else
		cuedMount = true
	end
	moment(kind, if typeof(where) == "CFrame" then where.Position elseif typeof(where) == "Vector3" then where else nil)
end

local function watchPlayer(who: Player)
	local level = who:GetAttribute("Level")
	who:GetAttributeChangedSignal("Level"):Connect(function()
		local now = who:GetAttribute("Level")
		-- Lên bậc mới đã có khúc hiệu riêng (Evolved)
		if who == player and type(now) == "number" and type(level) == "number" and now > level and now ~= 10 and now ~= 25 then
			play("StingLevelUp", nil, 0.8)
		end
		level = now
	end)
	who:GetAttributeChangedSignal("Mounted"):Connect(function()
		active()
		local root = rootOf(who)
		if cuedMount or not root then
			return
		end
		local isMounted, adult = who:GetAttribute("Mounted") == true, who:GetAttribute("Stage") == "Adult"
		if not isMounted then
			moment("Dismount", root.Position)
		elseif adult then
			later(1.38, "MountLeap", root.Position)
			later(2.04, "AdultLand", root.Position, 0.7)
			later(2.15, "AdultRoar", root.Position + Vector3.new(0, 8, 0))
		else
			later(0.7, "MountLeap", root.Position)
			later(1.06, "YouthCall", root.Position, 0.8)
		end
	end)
end

local function watchCrystal(model: Instance)
	if not model:IsA("Model") or model:GetAttribute("DBB_Nghe") then
		return
	end
	model:SetAttribute("DBB_Nghe", true)
	local health, alive, heardAt = model:GetAttribute("Health"), model:GetAttribute("Alive"), 0
	local function here(): Vector3?
		local part = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
		return if part and part:IsA("BasePart") then part.Position else nil
	end
	model:GetAttributeChangedSignal("Health"):Connect(function()
		local now, most = model:GetAttribute("Health"), model:GetAttribute("MaxHealth") or 30
		if type(now) == "number" and type(health) == "number" and type(most) == "number" and now < health and now > 0 then
			local a, b = math.ceil(health / most * 3), math.ceil(now / most * 3)
			if b < a then
				play("CrystalCrack", here())
			elseif clock - heardAt > 0.4 then
				heardAt = clock
				play("CrystalHit", here())
			end
		end
		health = now
	end)
	model:GetAttributeChangedSignal("Alive"):Connect(function()
		local now = model:GetAttribute("Alive")
		if alive == true and now == false then
			play("CrystalBreak", here())
		end
		alive = now
	end)
end

---------------------------------------------------------------- vùng, bay, tiếng nền
local function stepZone(at: Vector3)
	local far = math.sqrt(at.X * at.X + at.Z * at.Z)
	local inside = -100
	if layout and at.Z < -200 then
		local ok, depth = pcall(layout.insideCave, at.X, at.Y, at.Z)
		inside = if ok and type(depth) == "number" then depth else -100
	end
	-- Có độ trễ hai chiều để đứng ở ranh giới nhạc không đổi qua đổi lại
	if inside > (if zone == "Cave" then -14 else 0) then
		zone = "Cave"
	elseif far < (if zone == "Plaza" then 160 else 125) and not (flying and at.Y > 45) then
		zone = "Plaza"
	else
		zone = "Bay"
	end
	Music.setZone(zone)
	SoundPool.setReverb(if zone == "Cave" then 1 else 0) -- trong hang tiếng vang dài
end

local function readRide(root: BasePart?)
	local wasFlying = flying
	flying, speed = false, 0
	if ride then
		local ok, info = pcall(ride.info)
		if ok and type(info) == "table" then
			local now: any = info
			flying, speed = now.flying == true, now.velocity.Magnitude
		end
	elseif root and player:GetAttribute("Mounted") == true then
		speed = root.AssemblyLinearVelocity.Magnitude
		flying = root.Position.Y > 12
	end
	if speed < 1 and root and player:GetAttribute("Mounted") ~= true then
		speed = root.AssemblyLinearVelocity.Magnitude -- đi bộ cũng tính để chọn lớp nhạc
	end
	if wasFlying and not flying and clock - landedFrom > 1.2 then
		if not cuedMount and root and player:GetAttribute("Stage") == "Adult" and player:GetAttribute("Mounted") == true then
			play("MountLand", root.Position)
		end
	end
	if flying then
		landedFrom = if wasFlying then landedFrom else clock
	end
	if speed > 1 or flying or player:GetAttribute("Mounted") == true then
		active()
	end
end

local function ambience(at: Vector3, root: BasePart?)
	local stage = player:GetAttribute("Stage") :: string?
	local isMounted = player:GetAttribute("Mounted") == true
	-- Sóng biển nhỏ dần theo độ cao, tắt hẳn trong động
	local wantSea = if zone == "Cave" then 0 else math.clamp(1 - (at.Y + 4) / 170, 0.1, 1) * (if zone == "Plaza" then 0.6 else 1)
	-- Gió bay hai tầng: nhẹ từ lúc bay chậm, gầm khi nhanh
	local wantLo = if flying then math.clamp((speed - 8) / 24, 0.12, 1) else 0
	local wantHi = if flying then math.clamp((speed - 26) / 26, 0, 1) else 0
	seaLevel += (wantSea - seaLevel) * 0.12
	windLevel += (wantLo - windLevel) * 0.2
	hiLevel += (wantHi - hiLevel) * 0.2
	caveLevel += ((if zone == "Cave" then 1 else 0) - caveLevel) * 0.1
	if soundOn and not sea then
		sea = SoundPool.hold("SeaLoop", nil, 2)
	end
	if soundOn and not windLo and wantLo > 0 then
		windLo = SoundPool.hold("FlightWindLo", nil, 0.6)
	end
	if soundOn and not windHi and wantHi > 0 then
		windHi = SoundPool.hold("FlightWindHi", nil, 0.8)
	end
	if soundOn and not cave and zone == "Cave" then
		cave = SoundPool.hold("CaveAir", nil, 2.5)
	end
	if sea then
		SoundPool.setLevel(sea, seaLevel)
	end
	if windLo then
		SoundPool.setLevel(windLo, windLevel)
		windLo.sound.PlaybackSpeed = windLo.speed * (0.9 + 0.3 * windLevel)
		if windLevel < 0.02 and wantLo == 0 then
			SoundPool.release(windLo, 0.1)
			windLo = nil
		end
	end
	if windHi then
		SoundPool.setLevel(windHi, hiLevel)
		windHi.sound.PlaybackSpeed = windHi.speed * (0.92 + 0.2 * hiLevel)
		if hiLevel < 0.02 and wantHi == 0 then
			SoundPool.release(windHi, 0.1)
			windHi = nil
		end
	end
	if cave then
		SoundPool.setLevel(cave, caveLevel)
		if caveLevel < 0.02 and zone ~= "Cave" then
			SoundPool.release(cave, 0.1)
			cave = nil
		end
	end
	if zone == "Cave" and clock > dripAt then
		dripAt = clock + random:NextNumber(1.6, 5)
		play("CaveDrip", at + Vector3.new(random:NextNumber(-30, 30), random:NextNumber(4, 20), random:NextNumber(-30, 30)))
	elseif zone == "Plaza" and clock > bellAt then
		bellAt = clock + random:NextNumber(8, 20)
		play("LanternBell", at + Vector3.new(random:NextNumber(-34, 34), 12, random:NextNumber(-34, 34)))
	end
	-- Chim ở ngoài trời, gần mặt đất
	if zone ~= "Cave" and not flying and at.Y < 60 and clock > birdAt then
		birdAt = clock + random:NextNumber(7, 18)
		play("BirdCall", at + Vector3.new(random:NextNumber(-45, 45), random:NextNumber(6, 18), random:NextNumber(-45, 45)))
	end
	if root and clock > callAt then
		callAt = clock + random:NextNumber(26, 55)
		if player:GetAttribute("Element") ~= nil and not flying and stage ~= "Adult" then
			play(if stage == "Youth" then "YouthCall" else "BabyChirp", root.Position + root.CFrame.RightVector * 4, 0.55)
		end
	end
	-- Rồng lớn thở nặng khi đứng chờ
	if root and stage == "Adult" and isMounted and speed < 3 and not flying and clock > breatheAt then
		breatheAt = clock + random:NextNumber(9, 16)
		play("AdultBreathe", root.Position + Vector3.new(0, 4, 0))
	end
	-- Bước chân theo cỡ rồng khi cưỡi dưới đất. Chưa có cue MountRunStep thì tự đoán theo quãng đường
	if root and not cuedMount and not flying and speed > 5 and isMounted then
		stride += speed * 0.1
		local limit = if stage == "Adult" then 8 else 5
		if stride > limit then
			stride = 0
			play(if stage == "Adult" then "FootHeavy" else "FootYouth", root.Position - Vector3.new(0, if stage == "Adult" then 6 else 3, 0))
		end
	end
	-- Nhạc "Cưỡi mây" vào sau nửa giây bay nhanh, ra sau 2,5 giây bay chậm
	if flying and speed > 26 then
		fastTime += 0.1
		slowTime = 0
	else
		slowTime += 0.1
		fastTime = 0
	end
	if not isFast and fastTime > 0.5 or isFast and slowTime > 2.5 then
		isFast = not isFast
		Music.setFlight(isFast)
	end
	Music.setSituation(isMounted, speed, flying)
	Music.setIdle(clock - lastActive)
end

---------------------------------------------------------------- API
local function setGroups()
	local volume = if soundOn and focused then 1 else 0
	SoundPool.groups.Sfx.Volume = volume
	SoundPool.groups.Ui.Volume = volume
	Music.setFocus(focused)
end

local function optional(parent: Instance?, name: string): any
	local item = parent and parent:FindFirstChild(name)
	if item and item:IsA("ModuleScript") then
		local ok, result = pcall(require, item)
		return if ok then result else nil
	end
	return nil
end

local started = false
function AudioController.init()
	if started then
		return
	end
	started = true
	SoundPool.init()
	Music.init()
	local client = script.Parent and script.Parent.Parent
	dragons = optional(client, "DragonController")
	ride = optional(client, "RideController")
	layout = optional(ReplicatedStorage:FindFirstChild("DBB"), "WorldLayout")
	-- Remote chưa có thì thôi, không chờ và không báo lỗi
	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild("DBBRemotes", 20)
		for name, handler in HANDLERS do
			local remote = folder and folder:FindFirstChild(name)
			if remote and remote:IsA("RemoteEvent") then
				remote.OnClientEvent:Connect(function(payload: any)
					if type(payload) == "table" then
						handler(payload)
					end
				end)
			end
		end
	end)
	for _, who in Players:GetPlayers() do
		watchPlayer(who)
	end
	Players.PlayerAdded:Connect(watchPlayer)
	for _, model in CollectionService:GetTagged("DBBCrystal") do
		watchCrystal(model)
	end
	CollectionService:GetInstanceAddedSignal("DBBCrystal"):Connect(watchCrystal)
	-- Rời cửa sổ game thì im, quay lại thì kêu tiếp. Chạm phím hay màn hình thì không còn là treo máy
	pcall(function()
		UserInputService.WindowFocusReleased:Connect(function()
			focused = false
			setGroups()
		end)
		UserInputService.WindowFocused:Connect(function()
			focused = true
			setGroups()
		end)
		UserInputService.InputBegan:Connect(active)
	end)
	setGroups()
	task.spawn(SoundPool.preload, { "UiClick1", "UiOpen1", "Gold1", "CrystalBreak1", "StingFusion", "AdultRoar1", "BreathLoopFire", "MusicPlazaNen", "MusicPlazaGiaiDieu", "MusicPlazaTrong", "MusicBayNen", "MusicBayGiaiDieu", "MusicBayTrong" })
end

function AudioController.step(dt: number)
	clock += dt
	SoundPool.step(dt)
	for i = #queue, 1, -1 do
		local item = queue[i]
		if clock >= item.at then
			table.remove(queue, i)
			-- Tiếng xếp hàng theo cách cũ của trứng: bỏ nếu cutscene mới đã tự gọi cue
			local stale = item.legacyEgg ~= nil and (everEggCue or eggCueAt >= item.legacyEgg)
			if item.name == "_EndHatchMusic" then
				if not stale then
					Music.scene(nil)
				end
			elseif not stale then
				play(item.name, item.position, item.volume)
			end
		end
	end
	if eggHold and clock > eggHoldUntil then
		releaseEggHold()
	end
	stepBreaths()
	slowTimer += dt
	if slowTimer >= 0.1 then
		slowTimer = 0
		local root, camera = rootOf(player), Workspace.CurrentCamera
		local at = if root then root.Position elseif camera then camera.CFrame.Position else Vector3.zero
		readRide(root)
		stepZone(at)
		ambience(at, root)
	end
	Music.step(dt)
end

function AudioController.ui(name: string)
	active()
	play("Ui" .. name)
end

function AudioController.play(name: string, position: Vector3?)
	play(name, position)
end

function AudioController.setMusic(on: boolean)
	Music.setOn(on)
end

function AudioController.setSound(on: boolean)
	soundOn = on
	SoundPool.setMuted(not on)
	setGroups()
end

-- Cho bài kiểm tra
function AudioController.state(): (string, boolean, number, number)
	return zone, isFast, windLevel, seaLevel
end

return AudioController
