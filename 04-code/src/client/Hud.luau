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
local Quests = require(game:GetService("ReplicatedStorage").DBB.Balance.Quests)
local AudioBridge = require(script.Parent.AudioBridge)
local Types = require(game:GetService("ReplicatedStorage").DBB.Types)
local Assign = require(script.Parent.Ui.Assign)
local Guide = require(script.Parent.Ui.Guide)
local Icons = require(script.Parent.Ui.Icons)
local Net = require(script.Parent.Ui.Net)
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
local downChip: TextLabel
local rideIcon: ImageLabel
local rideName: TextLabel
local saveNote: TextLabel
local rideKey = "Ride"
local C = Palette.Ui

local function counter(parent: Instance, icon: UiKit.Icon, statName: string, order: number)
	local pill = UiKit.plate(parent, UDim2.fromOffset(98, 34), UDim2.new())
	pill.LayoutOrder = order
	UiKit.icon(pill, icon, 32, UDim2.fromOffset(2, 1))
	local label = UiKit.title(pill, "0", 20, C.Text, UDim2.new(1, -44, 1, 0), UDim2.fromOffset(38, 0))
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

-- Ô Cưỡi, ô Xuống: cùng dáng với ô chiêu, tên nằm ở mép dưới. Trả về nút, hình, tên
local function slotButton(name: string, icon: string, key: string): (TextButton, ImageLabel, TextLabel)
	local button = UiKit.button(screen, "", 16, UDim2.fromOffset(56, 56), UDim2.new(), C.Panel, C.Text)
	button.Name = name
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.ZIndex = 2 -- trên khay của thanh chiêu
	button.BackgroundTransparency = 0.15
	button.Visible = false
	local image = UiKit.icon(button, icon, 0, UDim2.new(0.5, 0, 0.5, -5), Vector2.new(0.5, 0.5))
	image.Size = UDim2.fromScale(0.6, 0.6)
	local label = UiKit.label(button, "", 16, C.Text, UDim2.new(1, 16, 0, 18), UDim2.new(0, -8, 1, -17))
	label.Name = "Ten"
	label.TextWrapped = false
	label.ZIndex = 3
	UiKit.outline(label, 2)
	Strings.bind(label, key)
	return button, image, label
end

local function placeSlot(object: GuiObject, name: string)
	local item = Screen.item(name)
	UiKit.place(object, item.x + item.w / 2, item.y + item.h / 2, item.w, item.h)
	local corner = object:FindFirstChildOfClass("UICorner") :: UICorner
	corner.CornerRadius = if item.kind == "circle" then UDim.new(1, 0) else UDim.new(0, UiKit.RADIUS)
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
	Prefs.onChanged("textScale", function()
		UiKit.refitText(gui.Parent or gui) -- cả giao diện của cảnh nở
	end)
	rideButton, rideIcon, rideName = slotButton("NutCuoi", "Ride", "Ride")
	-- Cùng một chỗ: rồng còn bé thì là Còi Rồng Cổ, biết bay rồi thì là Cưỡi
	rideButton.Activated:Connect(function()
		if rideKey == "Whistle" then
			AudioBridge.ui("Click")
			Net.fire("UseWhistle")
		else
			RideController.toggle()
		end
	end)
	Guide.setTarget("Whistle", function()
		return if rideKey == "Whistle" then rideButton else nil
	end)
	rideChip = UiKit.keyChip(rideButton)
	downButton = slotButton("NutXuong", "Down", "Down")
	downChip = UiKit.keyChip(downButton)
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

	local function rideKeyName()
		downChip.Text = if Screen.input() == "Gamepad" then "L2" else "C" -- khớp RideController
		downChip.Visible = Screen.input() ~= "Touch"
		rideChip.Text = Prefs.keyLabel("Ride", Screen.input() == "Gamepad")
	end
	Prefs.onChanged("keys", rideKeyName)
	Screen.onChanged(function()
		rideKeyName()
		local item = Screen.item("wallet")
		wallet.Position = UDim2.fromOffset(item.x, item.y)
		wallet.Size = UDim2.fromOffset(item.w, item.h)
		placeSlot(rideButton, "ride")
		placeSlot(downButton, "down")
		rideChip.Visible = rideKey ~= "Whistle" and Screen.input() ~= "Touch"
	end)

	if RunService:IsStudio() then
		-- Dòng đo cho người làm game: chỉ hiện khi bật "Hiện FPS", kẻo đè lên thanh chiêu
		local perfNote = UiKit.label(gui, "", 14, C.Text, UDim2.fromOffset(330, 80), UDim2.new(0, 12, 1, -116))
		perfNote.TextXAlignment = Enum.TextXAlignment.Left
		perfNote.TextYAlignment = Enum.TextYAlignment.Bottom
		perfNote.TextStrokeTransparency = 0.4
		saveNote = UiKit.label(gui, "", 16, C.Gold, UDim2.fromOffset(620, 22), UDim2.new(0, 12, 1, -28))
		saveNote.TextXAlignment = Enum.TextXAlignment.Left
		saveNote.TextStrokeTransparency = 0.3
		local frames, since = 0, os.clock()
		RunService.RenderStepped:Connect(function()
			frames += 1
			local passed = os.clock() - since
			if passed >= 1 then
				local wanted = Prefs.get("showFps") == true
				perfNote.Visible = wanted
				perfNote.Text = if not wanted then "" else `{math.floor(frames / passed + 0.5)} FPS · ms script: {Perf.report()}`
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
	Notices.show({ title = text, color = C.Line, seconds = seconds or 2.5, priority = 1 })
end

-- Thưởng bay lên tại chỗ quái tan (vàng, rồi vật phẩm); thưởng nhiệm vụ không có chỗ thì hiện ở dòng nhắn
function Hud.popReward(reward: Types.Reward)
	local lines: { string } = {}
	if reward.gold > 0 then
		table.insert(lines, `+{reward.gold} {if reward.position then "" else Strings.get("Gold")}`)
	end
	for _, item in reward.items or {} do
		table.insert(lines, `+{item.count} {Strings.get("Item_" .. item.id)}`)
	end
	if #lines == 0 then
		return
	elseif not reward.position then
		Hud.toast(table.concat(lines, "   "), 3)
		return
	end
	local anchor = Instance.new("Attachment")
	anchor.WorldPosition = reward.position + Vector3.new(0, 3, 0)
	anchor.Parent = Workspace.Terrain
	local board = Instance.new("BillboardGui")
	board.Size = UDim2.fromOffset(240, 26 * #lines)
	board.AlwaysOnTop = true
	board.Adornee = anchor
	board.Parent = anchor
	for i, text in lines do
		local label = UiKit.label(board, text, if i == 1 and reward.gold > 0 then 26 else 18, if i == 1 and reward.gold > 0 then C.Gold else C.Text, UDim2.new(1, 0, 0, 26), UDim2.fromOffset(0, (i - 1) * 26))
		UiKit.outline(label, 2)
	end
	TweenService:Create(board, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { StudsOffsetWorldSpace = Vector3.new(0, 4, 0) }):Play()
	task.delay(1.2, function()
		anchor:Destroy()
	end)
end

-- Còi hiện khi thổi được: đủ cấp và đã hết giờ chờ, hoặc đang ở bước học thổi còi
local function canWhistle(): boolean
	local profile = ProfileStore.get()
	local level = player:GetAttribute("Level")
	if not profile or type(level) ~= "number" then
		return false
	end
	return profile.quests.active.m05_tour == 0
		or (level >= Quests.whistle.minLevel and Workspace:GetServerTimeNow() >= profile.whistleAt + Quests.whistle.wait)
end

function Hud.step(view: View)
	local hatching = HatchScene.isPlaying()
	local cinema = CinemaCamera.isActive()
	Screen.cinematic = cinema or hatching
	local shown = not Screen.cinematic and view.element ~= nil
	set(wallet, "Visible", shown)
	MenuBar.setVisible(shown)
	local show = view.active and not view.mounting and not hatching and not cinema
	set(rideButton, "Visible", show and (view.canRide or view.riding or canWhistle()))
	set(downButton, "Visible", show and view.riding)
	local key = if view.riding then "GetOff" elseif view.canRide then "Ride" else "Whistle"
	if key ~= rideKey then
		rideKey = key
		Strings.bind(rideName, key)
		Icons.set(rideIcon, if key == "Whistle" then "Whistle" else "Ride")
		rideChip.Visible = key ~= "Whistle" and Screen.input() ~= "Touch"
	end
end

return Hud
