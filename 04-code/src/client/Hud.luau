--!strict
-- Hud: ví tiền (Vảy Vàng, Tim Rồng), lời nhắn ngắn, nút Cưỡi và Xuống, thưởng bay lên.
-- Phần đánh nhau (máu, mana, chiêu, kinh nghiệm) nằm ở Ui/CombatHud; vị trí mọi thứ do Ui/Layout tính.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local CinemaCamera = require(script.Parent.CinemaCamera)
local HatchScene = require(script.Parent.HatchScene)
local MenuBar = require(script.Parent.MenuBar)
local Palette = require(script.Parent.Palette)
local Perf = require(script.Parent.Perf)
local ProfileStore = require(script.Parent.ProfileStore)
local RideController = require(script.Parent.RideController)
local Strings = require(script.Parent.Strings)
local UiKit = require(script.Parent.UiKit)
local Assign = require(script.Parent.Ui.Assign)
local Notices = require(script.Parent.Ui.Notices)
local Prefs = require(script.Parent.Ui.Prefs)
local Screen = require(script.Parent.Ui.Screen)

local Hud = {}

export type View = {
	now: number?,
	element: string?,
	active: boolean, -- false khi đang chọn rồng hoặc nhân vật chưa có
	riding: boolean,
	mounting: boolean, -- đang diễn màn leo lên
	dt: number,
	canRide: boolean,
}

local player = Players.LocalPlayer
local set = Assign.set
local screen: ScreenGui
local wallet: Frame
local rideButton: TextButton
local downButton: TextButton
local rideChip: TextLabel
local saveNote: TextLabel
local shownRiding: boolean? = nil

local function counter(parent: Instance, icon: UiKit.Icon, statName: string, order: number)
	local pill = UiKit.frame(parent, UDim2.fromOffset(98, 34), UDim2.new(), Palette.Cream, -1)
	pill.LayoutOrder = order
	UiKit.stroke(pill, Palette.Brown, 3)
	UiKit.icon(pill, icon, 24, UDim2.fromOffset(6, 5))
	local label = UiKit.label(pill, "0", 18, Palette.Brown, UDim2.new(1, -36, 1, 0), UDim2.fromOffset(32, 0))
	label.TextXAlignment = Enum.TextXAlignment.Left
	local scale = Instance.new("UIScale")
	scale.Parent = pill
	task.spawn(function()
		local stats = player:WaitForChild("leaderstats")
		local value = stats:WaitForChild(statName) :: IntValue
		label.Text = tostring(value.Value)
		value.Changed:Connect(function(new)
			label.Text = tostring(new)
			if not Prefs.reduced() then
				scale.Scale = 1.2
				TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
			end
		end)
	end)
end

local function roundButton(name: string, key: string, color: Color3): TextButton
	local button = UiKit.button(screen, "", 16, UDim2.fromOffset(56, 56), UDim2.new(), color, Palette.Brown)
	button.Name = name
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Visible = false
	button.TextWrapped = true
	Strings.bind(button, key)
	local corner = button:FindFirstChildOfClass("UICorner")
	if corner then
		corner.CornerRadius = UDim.new(1, 0)
	end
	return button
end

local function placeCircle(object: GuiObject, name: string)
	local item = Screen.item(name)
	object.Position = UDim2.fromOffset(item.x + item.w / 2, item.y + item.h / 2)
	object.Size = UDim2.fromOffset(item.w, item.h)
end

function Hud.init(gui: ScreenGui)
	screen = gui
	Screen.init(gui)
	Strings.watch(gui)
	wallet = Instance.new("Frame")
	wallet.Name = "TaiSan"
	wallet.BackgroundTransparency = 1
	wallet.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 8)
	layout.Parent = wallet
	counter(wallet, "Gold", "Vảy Vàng", 1)
	counter(wallet, "Heart", "Tim Rồng", 2)

	Prefs.onChanged("language", function(code: any)
		if type(code) == "string" then
			Strings.setLanguage(code)
		end
	end)
	local saved = Prefs.get("language")
	if type(saved) == "string" then
		Strings.setLanguage(saved)
	end
	rideButton = roundButton("NutCuoi", "Ride", Palette.Elements.Wind.light)
	rideButton.Activated:Connect(RideController.toggle)
	rideChip = UiKit.label(rideButton, "F", 16, Palette.Cream, UDim2.fromOffset(24, 20), UDim2.fromScale(0.5, 1))
	rideChip.AnchorPoint = Vector2.new(0.5, 0.5)
	rideChip.BackgroundTransparency = 0.15
	rideChip.BackgroundColor3 = Palette.Brown
	UiKit.corner(rideChip, 8)
	downButton = roundButton("NutXuong", "Down", Palette.Cream)
	local downFinger: InputObject? = nil
	downButton.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			downFinger = input
			RideController.setTouchDown(true)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if downFinger and (input == downFinger or input.UserInputType == Enum.UserInputType.MouseButton1) then
			downFinger = nil
			RideController.setTouchDown(false)
		end
	end)

	Screen.onChanged(function()
		local item = Screen.item("wallet")
		wallet.Position = UDim2.fromOffset(item.x, item.y)
		wallet.Size = UDim2.fromOffset(item.w, item.h)
		placeCircle(rideButton, "ride")
		placeCircle(downButton, "down")
		rideChip.Visible = Screen.input() ~= "Touch"
	end)

	if RunService:IsStudio() then
		local perfNote = UiKit.label(gui, "", 14, Color3.new(1, 1, 1), UDim2.fromOffset(900, 20), UDim2.new(0, 12, 1, -48))
		perfNote.TextXAlignment = Enum.TextXAlignment.Left
		perfNote.TextStrokeTransparency = 0.4
		saveNote = UiKit.label(gui, "", 16, Palette.Elements.Fire.light, UDim2.fromOffset(620, 22), UDim2.new(0, 12, 1, -28))
		saveNote.TextXAlignment = Enum.TextXAlignment.Left
		saveNote.TextStrokeTransparency = 0.3
		local frames, since = 0, os.clock()
		RunService.RenderStepped:Connect(function()
			frames += 1
			local passed = os.clock() - since
			if passed >= 1 then
				perfNote.Text = `{math.floor(frames / passed + 0.5)} FPS · ms script: {Perf.report()}`
				frames, since = 0, os.clock()
			end
		end)
	end
end

-- Hồ sơ không lưu được thì phải nói rõ, kẻo người chơi tưởng còn giữ được rồng
function Hud.showSaving(saving: boolean)
	if saveNote then
		saveNote.Text = if saving then "" else Strings.get("TempProfileStudio")
	elseif not saving then
		Hud.toast(Strings.get("TempProfile"), 6)
	end
end

-- Lời nhắn ngắn dùng chung chỗ với băng rôn; seconds <= 0 thì thôi
function Hud.toast(text: string, seconds: number?)
	if (seconds or 2.5) <= 0 then
		return
	end
	Notices.show({ title = text, color = Palette.Brown, seconds = seconds or 2.5, priority = 1 })
end

-- Số thưởng bay lên tại chỗ quái tan; Reward mới có gold, xp, items
function Hud.popReward(reward: any)
	local position = reward.position
	if not position then
		return
	end
	local anchor = Instance.new("Attachment")
	anchor.WorldPosition = position + Vector3.new(0, 3, 0)
	anchor.Parent = Workspace.Terrain
	local board = Instance.new("BillboardGui")
	board.Size = UDim2.fromOffset(120, 44)
	board.AlwaysOnTop = true
	board.Adornee = anchor
	board.Parent = anchor
	local hearts = reward.hearts or 0
	local icon: UiKit.Icon = if hearts > 0 then "Heart" else "Gold"
	UiKit.icon(board, icon, 38, UDim2.fromOffset(12, 3))
	local label = UiKit.label(board, "+" .. (if hearts > 0 then hearts else reward.gold or 0), 30, Palette.Cream, UDim2.fromOffset(60, 44), UDim2.fromOffset(52, 0))
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextStrokeColor3 = Palette.Brown
	label.TextStrokeTransparency = 0
	TweenService:Create(board, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { StudsOffsetWorldSpace = Vector3.new(0, 4, 0) }):Play()
	task.delay(1.2, function()
		anchor:Destroy()
	end)
end

function Hud.step(view: View)
	local hatching = HatchScene.isPlaying()
	local cinema = CinemaCamera.isActive()
	set(wallet, "Visible", not cinema)
	MenuBar.setVisible(not cinema and not hatching and ProfileStore.get() ~= nil)
	local show = view.active and not view.mounting and not hatching and not cinema
	set(rideButton, "Visible", show and (view.canRide or view.riding))
	set(downButton, "Visible", show and view.riding)
	if view.riding ~= shownRiding then
		shownRiding = view.riding
		Strings.bind(rideButton, if view.riding then "GetOff" else "Ride")
	end
end

return Hud
