--!strict
-- Main (client): nối các phần lại và chạy MỘT vòng lặp mỗi khung hình.
-- Thứ tự cố định: nhập liệu -> cưỡi -> rồng và người cưỡi -> script camera của Roblox -> hiệu ứng.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("DBB")
local Config = require(Shared.Config)
local FusionRules = require(Shared.FusionRules)
local Remotes = require(Shared.Remotes)
local Types = require(Shared.Types)

local Root = script.Parent
local AudioBridge = require(Root.AudioBridge)
local BookPanel = require(Root.BookPanel)
local BreathInput = require(Root.BreathInput)
local CrystalView = require(Root.CrystalView)
local DragonController = require(Root.DragonController)
local DragonFactory = require(Root.DragonFactory)
local DragonsPanel = require(Root.DragonsPanel)
local EffectsController = require(Root.EffectsController)
local EggPanel = require(Root.EggPanel)
local ElementPicker = require(Root.ElementPicker)
local FusionFallback = require(Root.FusionFallback)
local HatchScene = require(Root.HatchScene)
local HintRing = require(Root.HintRing)
local Hud = require(Root.Hud)
local MenuBar = require(Root.MenuBar)
local OptionalModules = require(Root.OptionalModules)
local PanelKit = require(Root.PanelKit)
local Perf = require(Root.Perf)
local Partner = require(Root.Partner)
local ProfileStore = require(Root.ProfileStore)
local RideCamera = require(Root.RideCamera)
local RideController = require(Root.RideController)
local Settings = require(Root.Settings)
local SettingsPanel = require(Root.SettingsPanel)
local StandPrompts = require(Root.StandPrompts)
local Strings = require(Root.Strings)
local WorldView = require(Root.WorldView)

local player = Players.LocalPlayer
local myKey = FusionRules.dragonKey(player.UserId)

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

-- 1. Giao diện hiện trước để người chơi chọn rồng ngay
Settings.init()
local gui = Instance.new("ScreenGui")
gui.Name = "DBBGui"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = player:WaitForChild("PlayerGui")
MenuBar.init(gui)
Hud.init(gui)
PanelKit.init()
SettingsPanel.init(gui)
EggPanel.init(gui)
DragonsPanel.init(gui)
BookPanel.init(gui)
HatchScene.init(gui)
ElementPicker.init(gui)
StandPrompts.init({ Egg = EggPanel.toggle, Book = BookPanel.toggle })
DragonController.init()
CrystalView.init()
HintRing.init()
BreathInput.init(serverNow)
RideController.init()
RideCamera.init()
DragonController.setRideInfo(RideController.info)
ProfileStore.init()
local savingShown: boolean? = nil
ProfileStore.onChanged(function(view)
	Settings.restore(view.settings)
	if savingShown ~= view.saving then
		savingShown = view.saving
		Hud.showSaving(view.saving)
	end
end)
task.delay(2, function()
	if not ProfileStore.get() then
		Hud.toast(Strings.get("Loading"), 20) -- thường là đang chờ server cũ lưu xong
		while not ProfileStore.get() do
			task.wait(0.2)
		end
		Hud.toast(Strings.get("Loading"), 0)
	end
end)

-- 2. Nạp module của đội Rồng và VFX ở nền
task.spawn(function()
	DragonFactory.load(Root)
end)
task.spawn(AudioBridge.load, Root)
task.spawn(HatchScene.load, Root)
task.spawn(function()
	local vfx = Root:FindFirstChild("Vfx")
	local breath = OptionalModules.load(vfx, "Breath", "start")
	local tornado = OptionalModules.load(vfx, "FireTornado", "play")
	EffectsController.setModules(breath, tornado)
	-- Dựng sẵn mesh trong lúc người chơi còn đang chọn rồng, để Lốc Lửa đầu tiên không bị khựng
	local common = vfx and vfx:FindFirstChild("Common")
	if common and (breath or tornado) then
		local ok, err = pcall(function()
			(require :: any)(common).preload(Settings.quality())
		end)
		if not ok then
			warn("[DBB] Không dựng trước được hiệu ứng: " .. tostring(err))
		end
	end
end)

-- 3. Sự kiện từ server
Remotes.get("BreathBegan").OnClientEvent:Connect(function(payload: Types.BreathBegan)
	if payload.key == myKey then
		BreathInput.onBegan(payload) -- hiệu ứng của mình đã chạy ngay lúc nhấn
	else
		DragonController.refresh()
		EffectsController.startBreath(payload.key, payload.element, payload.targetId, payload.at, payload.endsAt)
	end
end)
Remotes.get("BreathEnded").OnClientEvent:Connect(function(payload: Types.BreathEnded)
	if payload.key == myKey then
		BreathInput.onEnded(payload)
	else
		EffectsController.stopBreath(payload.key)
	end
end)
Remotes.get("FusionFired").OnClientEvent:Connect(function(payload: Types.FusionFired)
	EffectsController.playFusion(payload)
	if table.find(payload.keys, myKey) then
		Hud.toast(Strings.get(payload.recipe), 2)
	end
end)
Remotes.get("Reward").OnClientEvent:Connect(function(reward: Types.Reward)
	Hud.popReward(reward)
	DragonController.cheer(myKey, 1.2)
end)
Remotes.get("Hatched").OnClientEvent:Connect(function(payload: Types.Hatched)
	if payload.userId == player.UserId then
		ElementPicker.close()
	end
	HatchScene.play(payload)
end)
Remotes.get("Evolved").OnClientEvent:Connect(function(payload: Types.Evolved)
	local key = FusionRules.dragonKey(payload.userId)
	local mine = key == myKey
	local shown = DragonController.evolve(key, payload.stage)
	if not mine then
		return
	end
	if shown then
		RideCamera.showCloseUp(function(): Vector3
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			return DragonController.getGround(myKey) or (if root and root:IsA("BasePart") then root.Position else Vector3.zero)
		end, if payload.stage == "Adult" then 8 else 4.4) -- cảnh hóa Trưởng thành dài hơn
	end
	if payload.stage == "Youth" then
		local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		Hud.toast(Strings.get(if touch then "EvolvedTouch" else "Evolved"), 7)
	else
		Hud.toast(Strings.get("EvolvedAdult"), 5)
	end
end)
Remotes.get("Notice").OnClientEvent:Connect(function(key: string)
	Hud.toast(Strings.get(key), 3)
end)
Players.PlayerRemoving:Connect(function(leaving)
	EffectsController.forget(FusionRules.dragonKey(leaving.UserId))
	EffectsController.forget(FusionRules.dragonKey(FusionRules.helperId(leaving.UserId)))
end)
player:GetAttributeChangedSignal("HelperElement"):Connect(function()
	if player:GetAttribute("HelperElement") then
		Hud.toast(Strings.get("HelperHere"))
	end
end)

-- 4. Phím thử, chỉ có trong Studio (server cũng tự kiểm tra lại)
local DEBUG_KEYS: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.T] = "Tornado",
	[Enum.KeyCode.Y] = "Buddy",
	[Enum.KeyCode.G] = "Grow",
	[Enum.KeyCode.H] = "Gold",
	[Enum.KeyCode.J] = "Legendary",
	[Enum.KeyCode.K] = "Mythic",
	[Enum.KeyCode.U] = "Cave",
}
if RunService:IsStudio() then
	UserInputService.InputBegan:Connect(function(input, processed)
		local action = DEBUG_KEYS[input.KeyCode]
		if action and not processed then
			Remotes.get("DebugAction"):FireServer(action)
		end
	end)
end

-- 5. Vòng lặp duy nhất của client
local function aliveRoot(): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local lockedTarget: string? = nil

local function step(dt: number)
	local now = serverNow()
	local root = aliveRoot()
	local element = player:GetAttribute("Element") :: string?
	local riding = RideController.isRiding()
	local active = root ~= nil and element ~= nil and not ElementPicker.isOpen()

	local partner: Partner.Info? = nil
	local urgent = false
	if root and active then
		partner = Partner.find(root.Position, now)
		local last = if partner then EffectsController.lastBreathOf(partner.key) else nil
		if not BreathInput.isBreathing() then
			local preferred = if last and now - last.at < 4 then last.targetId else nil
			lockedTarget = CrystalView.pick(
				root.Position,
				preferred,
				if riding then Config.Breath.RidingRange else Config.Breath.Range,
				if riding then root.CFrame.LookVector else nil
			)
		end
		urgent = last ~= nil and now - last.at < Config.Fusion.Window * 0.85 and last.targetId == lockedTarget
	else
		lockedTarget = nil
	end

	Perf.frame()
	local lap = Perf.start()
	BreathInput.step(now, active, lockedTarget, partner)
	RideController.step(dt)
	lap = Perf.lap("cưỡi", lap)
	DragonController.step(dt)
	lap = Perf.lap("rồng-tổng", lap)
	EffectsController.step(now)
	FusionFallback.step(dt)
	HatchScene.step(dt)
	DragonsPanel.step(dt)
	BookPanel.step(dt)
	lap = Perf.lap("hiệu ứng, bảng", lap)
	AudioBridge.step(dt)
	lap = Perf.lap("âm", lap)
	WorldView.step(dt, riding, RideController.zoneNearby(), if root then root.Position else nil)
	lap = Perf.lap("cảnh", lap)
	local targetPosition = if lockedTarget then CrystalView.positionOf(lockedTarget) else nil
	HintRing.step(dt, myKey, element, targetPosition, partner, urgent)
	Hud.step({
		now = now,
		element = element,
		active = active,
		hasTarget = lockedTarget ~= nil,
		partnerName = if partner then partner.name or Strings.get("Helper") else nil,
		partnerElement = if partner then partner.element else nil,
		urgent = urgent,
		idle = player:GetAttribute("Idle") == true,
		riding = riding,
		mounting = DragonController.isMounting(myKey),
		dt = dt,
		canRide = RideController.canRide(),
		zone = RideController.zoneNearby(),
	})
	Perf.lap("hud", lap)
end

-- Sau bước nhập liệu (100), trước camera (200): cả rồng, người cưỡi và camera đều dùng
-- cùng một vị trí nhân vật trong khung hình này nên không rung
RunService:BindToRenderStep("DBB_Main", Enum.RenderPriority.Camera.Value - 10, step)
