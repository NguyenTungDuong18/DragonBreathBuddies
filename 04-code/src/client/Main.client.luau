--!strict
-- Main (client): nối các phần lại và chạy MỘT vòng lặp mỗi khung hình.
-- Thứ tự cố định: nhập liệu -> cưỡi -> rồng và người cưỡi -> script camera của Roblox -> hiệu ứng.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("DBB")
local Remotes = require(Shared.Remotes)
local Types = require(Shared.Types)

local Root = script.Parent
local Net = require(Root.Combat.Net)
local AudioBridge = require(Root.AudioBridge)
local BookPanel = require(Root.BookPanel)
local Combat = require(Root.Combat.Combat)
local DragonController = require(Root.DragonController)
local DragonFactory = require(Root.DragonFactory)
local DragonsPanel = require(Root.DragonsPanel)
local EffectsController = require(Root.EffectsController)
local EggPanel = require(Root.EggPanel)
local ElementPicker = require(Root.ElementPicker)
local HatchScene = require(Root.HatchScene)
local Aim = require(Root.Combat.Aim)
local HintRing = require(Root.HintRing)
local Hud = require(Root.Hud)
local MobView = require(Root.Combat.MobView)
local Feedback = require(Root.Combat.Feedback)
local MenuBar = require(Root.MenuBar)
local PanelKit = require(Root.PanelKit)
local Perf = require(Root.Perf)
local ProfileStore = require(Root.ProfileStore)
local RideCamera = require(Root.RideCamera)
local RideController = require(Root.RideController)
local Settings = require(Root.Settings)
local SettingsPanel = require(Root.SettingsPanel)
local StandPrompts = require(Root.StandPrompts)
local Strings = require(Root.Strings)
local WorldView = require(Root.WorldView)

local player = Players.LocalPlayer
local myKey = "p" .. player.UserId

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
HintRing.init()
Combat.init(Root)
RideController.init()
RideCamera.init()
DragonController.setRideInfo(RideController.info)
ProfileStore.init()
-- Màn hình chiến đấu và bảng của GIAODIEN: thiếu hoặc lỗi thì bỏ qua, game vẫn chạy
local uiParts: { [string]: any } = {}
local uiFolder = Root:FindFirstChild("Ui")
for _, name in { "CombatHud", "BossBar", "Notices", "QuestTracker", "DownScreen", "StatPanel", "EvolvePanel", "SealPanel", "MapPanel", "AdminPanel", "Guide" } do
	local item = uiFolder and uiFolder:FindFirstChild(name)
	if item and item:IsA("ModuleScript") then
		local ok, module = pcall(require, item)
		if ok and type(module) == "table" and type(module.init) == "function" then
			local started, err = pcall(module.init, gui)
			if started then
				uiParts[name] = module
			else
				warn(`[DBB] Ui {name} lỗi khi init: {err}`)
			end
		else
			warn(`[DBB] Ui {name} không dùng được: {module}`)
		end
	end
end
local combatHud: any = uiParts.CombatHud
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
task.spawn(EffectsController.load, Root)

-- 3. Sự kiện từ server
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
	local key = "p" .. payload.userId
	local mine = key == myKey
	-- Tài khoản đã xem cảnh lên bậc này rồi: chỉ lóe sáng rồi đổi thân, không chiếm camera
	local quick = mine and payload.seen and Settings.get("skipSeenCutscenes") == true
	local shown = DragonController.evolve(key, payload.stage, quick)
	if not mine then
		return
	end
	if shown and not quick then
		RideCamera.showCloseUp(function(): Vector3
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			return DragonController.getGround(myKey) or (if root and root:IsA("BasePart") then root.Position else Vector3.zero)
		end, if payload.stage == "Adult" then 8 else 4.4) -- cảnh hóa Trưởng thành dài hơn
	end
	if payload.stage == "Youth" then
		local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		Hud.toast(if touch then Strings.get("EvolvedTouch") else Strings.format("Evolved", Settings.key("Ride").Name), 7)
	else
		Hud.toast(Strings.get("EvolvedAdult"), 5)
	end
end)
Remotes.get("Notice").OnClientEvent:Connect(function(key: string, args: any?)
	Hud.toast((Strings :: any).get(key, args), 3)
end)
-- Ngất: mở màn "Bị hạ" của GIAODIEN (nó tự đếm ngược tới DownUntil)
Net.on("PlayerDown", function(payload: { userId: number, by: string?, untilAt: number })
	local screen: any = uiParts.DownScreen
	if payload.userId == player.UserId and screen and type(screen.show) == "function" then
		pcall(screen.show, payload)
	end
end)
Net.on("PlayerUp", function(payload: { userId: number })
	local screen: any = uiParts.DownScreen
	if payload.userId == player.UserId and screen and type(screen.hide) == "function" then
		pcall(screen.hide)
	end
end)
Players.PlayerRemoving:Connect(function(leaving)
	EffectsController.forget("p" .. leaving.UserId)
end)

-- 4. Phím thử, chỉ có trong Studio (server cũng tự kiểm tra lại)
local DEBUG_KEYS: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.G] = "Grow",
	[Enum.KeyCode.H] = "Gold",
	[Enum.KeyCode.J] = "Legendary",
	[Enum.KeyCode.K] = "Mythic",
	[Enum.KeyCode.L] = "Evolve",
	[Enum.KeyCode.U] = "BiaRung",
	[Enum.KeyCode.P] = "Mobs",
	[Enum.KeyCode.T] = "God",
	[Enum.KeyCode.Y] = "Mana",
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

local function step(dt: number)
	local now = serverNow()
	local root = aliveRoot()
	local element = player:GetAttribute("Element") :: string?
	local riding = RideController.isRiding()
	local active = root ~= nil and element ~= nil and not ElementPicker.isOpen()

	Perf.frame()
	local lap = Perf.start()
	local camera = Workspace.CurrentCamera
	local bodies: { any } = {}
	if root and not riding then
		table.insert(bodies, { x = root.Position.X, z = root.Position.Z, radius = 1.4, id = "" })
		local dragon = DragonController.getGround(myKey)
		if dragon then
			table.insert(bodies, { x = dragon.X, z = dragon.Z, radius = 1.6, id = "" })
		end
	end
	MobView.step(dt, if camera then camera.CFrame.Position else Vector3.zero, bodies)
	Combat.step(dt, root, riding, active)
	lap = Perf.lap("đánh", lap)
	RideController.step(dt)
	lap = Perf.lap("cưỡi", lap)
	DragonController.step(dt)
	lap = Perf.lap("rồng-tổng", lap)
	EffectsController.step()
	HatchScene.step(dt)
	DragonsPanel.step(dt)
	BookPanel.step(dt)
	lap = Perf.lap("hiệu ứng, bảng", lap)
	AudioBridge.step(dt)
	lap = Perf.lap("âm", lap)
	WorldView.step(dt, riding, if root then root.Position else nil)
	lap = Perf.lap("cảnh", lap)
	local focus, radius = Aim.focus()
	HintRing.step(dt, element, focus, radius)
	local hp, hpMax = player:GetAttribute("Hp"), player:GetAttribute("HpMax")
	Feedback.step(dt, if type(hp) == "number" and type(hpMax) == "number" and hpMax > 0 then hp / hpMax else 1)
	local mounting = DragonController.isMounting(myKey)
	Hud.step({
		now = now,
		element = element,
		active = active,
		riding = riding,
		mounting = mounting,
		dt = dt,
		canRide = RideController.canRide(),
	})
	if combatHud then
		local view = Combat.view()
		view.active, view.riding, view.mounting = active, riding, mounting
		pcall(combatHud.step, dt, view)
	end
	Perf.lap("hud", lap)
end

-- Sau bước nhập liệu (100), trước camera (200): cả rồng, người cưỡi và camera đều dùng
-- cùng một vị trí nhân vật trong khung hình này nên không rung
RunService:BindToRenderStep("DBB_Main", Enum.RenderPriority.Camera.Value - 10, step)
