--!strict
-- AudioController: đầu mối âm thanh. Tự nghe Remote và attribute của Player rồi phát tiếng; module khác chỉ cần:
--   init(), step(dt), ui("Click"|"Open"|"Close"|"Error"|"Buy"), play(tên, vị trí?), setMusic(on), setSound(on)
--   cue(kind, vị trí): nhận tên khoảnh khắc của MountFx (YouthHop, AdultLand, AdultRoar...) để tiếng khớp đúng khung hình.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Music = require(script.Parent.Music)
local SoundPool = require(script.Parent.SoundPool)

local AudioController = {}

type Breath = { element: string, voice: SoundPool.Voice?, endsAt: number, userId: number? }
type Later = { at: number, name: string, position: Vector3?, volume: number }

local player = Players.LocalPlayer
local random = Random.new()
local breaths: { [string]: Breath } = {}
local queue: { Later } = {}
local clock, slowTimer = 0, 0
local soundOn, focused = true, true
local dragons: any, ride: any, layout: any = nil, nil, nil
local cued = false -- có người gọi cue() thì thôi tự đoán giờ lên rồng

-- vùng và chuyến bay
local zone = "Plaza"
local fastTime, slowTime, isFast = 0, 0, false
local flying, speed, landedFrom = false, 0, 0
local stride = 0
local sea: SoundPool.Voice?, wind: SoundPool.Voice? = nil, nil
local seaLevel, windLevel = 0, 0
local bellAt, dripAt, callAt = 6, 3, 14

-- Khớp với HatchScene và MomentChoreo
local CRACK_AT, OPEN_AT = { 0.9, 1.9, 2.9 }, 3.8
local ASCEND_REVEAL = 3.1

---------------------------------------------------------------- tiện ích
local function play(name: string, position: Vector3?, volume: number?, pitch: number?)
	if soundOn then
		SoundPool.play(name, position, volume, pitch)
	end
end

local function later(seconds: number, name: string, position: Vector3?, volume: number?)
	table.insert(queue, { at = clock + seconds, name = name, position = position, volume = volume or 1 })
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
	if position and soundOn then
		play("BreathStart" .. element, position)
		breath.voice = SoundPool.hold("BreathLoop" .. element, position, 0.18)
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
		local camera = Workspace.CurrentCamera
		if camera and (camera.CFrame.Position - at).Magnitude < 160 then
			Music.duck(0.4, 2.6)
		end
	end,
	Reward = function(reward)
		local coins = math.clamp(math.ceil((reward.gold or 0) / 6), if (reward.gold or 0) > 0 then 1 else 0, 4)
		for i = 1, coins do
			later((i - 1) * 0.075, "Gold")
		end
		if (reward.hearts or 0) > 0 then
			later(0.3, "Heart")
		end
	end,
	Evolved = function(payload)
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
		local mine = payload.userId == player.UserId
		local at: Vector3 = payload.position
		local egg = at + Vector3.new(0, 2, 0)
		for i, seconds in CRACK_AT do
			later(seconds - 0.12, "EggWobble", egg)
			later(seconds, "EggCrack" .. i, egg)
		end
		later(OPEN_AT, "EggBurst", egg)
		later(OPEN_AT + 0.05, "StingHatch" .. tostring(payload.rarity), if mine then nil else egg)
		later(OPEN_AT + 0.9, "BabyChirp", egg)
		if mine then
			Music.duck(0.3, OPEN_AT + 2.5)
		end
	end,
}

local MOMENTS: { [string]: { { any } } } = {
	YouthHop = { { 0, "MountHop", 1 } },
	YouthSit = { { 0, "YouthCall", 0.8 } },
	AdultLeap = { { 0, "MountHop", 1 } },
	AdultLand = { { 0, "AdultLand", 1 } },
	AdultRoar = { { 0, "AdultRoar", 1 } },
	Dismount = { { 0, "MountHop", 0.7 } },
}

local function moment(kind: string, position: Vector3?)
	for _, item in MOMENTS[kind] or {} do
		play(item[2], position, item[3])
	end
	if kind == "AdultRoar" and position then
		local camera = Workspace.CurrentCamera
		if camera and (camera.CFrame.Position - position).Magnitude < 90 then
			Music.duck(0.3, 1.6)
		end
	end
end

function AudioController.cue(kind: string, where: any)
	cued = true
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
		local root = rootOf(who)
		if cued or not root then
			return
		end
		local mounted, adult = who:GetAttribute("Mounted") == true, who:GetAttribute("Stage") == "Adult"
		if not mounted then
			moment("Dismount", root.Position)
		elseif adult then
			later(1.38, "MountHop", root.Position)
			later(2.04, "AdultLand", root.Position, 0.7)
			later(2.15, "AdultRoar", root.Position + Vector3.new(0, 8, 0))
		else
			later(0.7, "MountHop", root.Position)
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
	if wasFlying and not flying and clock - landedFrom > 1.2 then
		if root and player:GetAttribute("Stage") == "Adult" and player:GetAttribute("Mounted") == true then
			play("AdultLand", root.Position)
		end
	end
	if flying then
		landedFrom = if wasFlying then landedFrom else clock
	end
end

local function ambience(at: Vector3, root: BasePart?)
	-- Sóng biển nhỏ dần theo độ cao, tắt hẳn trong động
	local wantSea = if zone == "Cave" then 0 else math.clamp(1 - (at.Y + 4) / 170, 0.1, 1) * (if zone == "Plaza" then 0.6 else 1)
	local wantWind = if flying then math.clamp((speed - 12) / 34, 0.1, 1) else 0
	seaLevel += (wantSea - seaLevel) * 0.12
	windLevel += (wantWind - windLevel) * 0.2
	if soundOn and not sea then
		sea = SoundPool.hold("SeaLoop", nil, 2)
	end
	if soundOn and not wind and wantWind > 0 then
		wind = SoundPool.hold("FlightWind", nil, 0.6)
	end
	if sea then
		SoundPool.setLevel(sea, seaLevel)
	end
	if wind then
		SoundPool.setLevel(wind, windLevel)
		wind.sound.PlaybackSpeed = wind.speed * (0.85 + 0.35 * windLevel)
		if windLevel < 0.02 and wantWind == 0 then
			SoundPool.release(wind, 0.1)
			wind = nil
		end
	end
	if zone == "Cave" and clock > dripAt then
		dripAt = clock + random:NextNumber(1.6, 5)
		play("CaveDrip", at + Vector3.new(random:NextNumber(-30, 30), random:NextNumber(4, 20), random:NextNumber(-30, 30)))
	elseif zone == "Plaza" and clock > bellAt then
		bellAt = clock + random:NextNumber(8, 20)
		play("LanternBell", at + Vector3.new(random:NextNumber(-34, 34), 12, random:NextNumber(-34, 34)))
	end
	if root and clock > callAt then
		callAt = clock + random:NextNumber(26, 55)
		local stage = player:GetAttribute("Stage") :: string?
		if player:GetAttribute("Element") ~= nil and not flying and stage ~= "Adult" then
			play(if stage == "Youth" then "YouthCall" else "BabyChirp", root.Position + root.CFrame.RightVector * 4, 0.55)
		end
	end
	-- Bước chân nặng khi cưỡi rồng Trưởng thành dưới đất
	if root and not flying and speed > 5 and player:GetAttribute("Stage") == "Adult" then
		stride += speed * 0.1
		if stride > 8 then
			stride = 0
			play("FootHeavy", root.Position - Vector3.new(0, 6, 0))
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
	-- Rời cửa sổ game thì im, quay lại thì kêu tiếp
	pcall(function()
		UserInputService.WindowFocusReleased:Connect(function()
			focused = false
			setGroups()
		end)
		UserInputService.WindowFocused:Connect(function()
			focused = true
			setGroups()
		end)
	end)
	setGroups()
	task.spawn(SoundPool.preload, { "UiClick", "UiOpen", "Gold", "CrystalBreak", "StingFusion", "AdultRoar1", "BreathLoopFire", "MusicPlaza", "MusicBay" })
end

function AudioController.step(dt: number)
	clock += dt
	SoundPool.step(dt)
	for i = #queue, 1, -1 do
		local item = queue[i]
		if clock >= item.at then
			table.remove(queue, i)
			play(item.name, item.position, item.volume)
		end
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
