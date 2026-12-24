--!strict
-- Hud: số Vảy Vàng và Tim Rồng, nút thổi, lời nhắc và thông báo ngắn.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DBB.Config)
local DragonNames = require(ReplicatedStorage.DBB.DragonNames)
local GrowthRules = require(ReplicatedStorage.DBB.GrowthRules)
local Remotes = require(ReplicatedStorage.DBB.Remotes)
local Types = require(ReplicatedStorage.DBB.Types)
local BreathInput = require(script.Parent.BreathInput)
local CinemaCamera = require(script.Parent.CinemaCamera)
local HatchScene = require(script.Parent.HatchScene)
local MenuBar = require(script.Parent.MenuBar)
local Palette = require(script.Parent.Palette)
local Perf = require(script.Parent.Perf)
local ProfileStore = require(script.Parent.ProfileStore)
local RideController = require(script.Parent.RideController)
local Settings = require(script.Parent.Settings)
local Strings = require(script.Parent.Strings)
local UiKit = require(script.Parent.UiKit)

local Hud = {}

export type View = {
	now: number,
	element: string?,
	active: boolean, -- false khi đang chọn rồng hoặc nhân vật chưa có
	hasTarget: boolean,
	partnerName: string?,
	partnerElement: string?,
	urgent: boolean, -- bạn đang thổi, thổi ngay sẽ hợp hơi
	idle: boolean,
	riding: boolean,
	mounting: boolean, -- đang diễn màn leo lên
	dt: number,
	canRide: boolean,
	zone: { id: string, price: number }?, -- vùng khóa đang ở sát bên
}

local player = Players.LocalPlayer
local screen: ScreenGui
local topBar: Frame
local toastWanted = false
local breathButton: TextButton
local breathGradient: UIGradient
local breathIcons: { [string]: Frame } = {}
local keyPill: Frame
local keyLabel: TextLabel
local RIDE_HINT_SECONDS = 14 -- nhắc phím bay một lúc rồi trả màn hình cho cảnh
local rideShownFor = 0
local keyGradient: UIGradient
local prompt: Frame
local promptLabel: TextLabel
local promptGradient: UIGradient
local toast: Frame
local toastLabel: TextLabel
local toastId = 0
local lastFill, lastElement = -1, ""
local levelBar: Frame
local levelFill: Frame
local levelLabel: TextLabel
local rideButton: TextButton
local downButton: TextButton
local unlockButton: TextButton
local shownZone = ""
local saveNote: TextLabel

local function counter(parent: Instance, icon: UiKit.Icon, statName: string, order: number)
	local pill = UiKit.frame(parent, UDim2.fromOffset(124, 46), UDim2.new(), Palette.Cream, -1)
	pill.LayoutOrder = order
	UiKit.stroke(pill, Palette.Brown, 3)
	UiKit.icon(pill, icon, 36, UDim2.fromOffset(8, 5))
	local label = UiKit.label(pill, "0", 24, Palette.Brown, UDim2.new(1, -58, 1, 0), UDim2.fromOffset(46, 0))
	label.TextXAlignment = Enum.TextXAlignment.Left
	local scale = Instance.new("UIScale")
	scale.Parent = pill
	task.spawn(function()
		local stats = player:WaitForChild("leaderstats")
		local value = stats:WaitForChild(statName) :: IntValue
		label.Text = tostring(value.Value)
		value.Changed:Connect(function(new)
			label.Text = tostring(new)
			if not Settings.reduced() then
				scale.Scale = 1.2
				TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
			end
		end)
	end)
end

-- Phần đầy sáng màu từ dưới lên (nút) hoặc từ trái sang (thanh)
local function setFill(gradient: UIGradient, fill: number, bright: Color3, dim: Color3)
	local edge = math.clamp(fill, 0.01, 0.98)
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, bright),
		ColorSequenceKeypoint.new(edge, bright),
		ColorSequenceKeypoint.new(edge + 0.01, dim),
		ColorSequenceKeypoint.new(1, dim),
	})
end

local function gradient(parent: Instance, rotation: number): UIGradient
	local new = Instance.new("UIGradient")
	new.Rotation = rotation
	new.Parent = parent
	return new
end

local function roundButton(name: string, text: string, color: Color3): TextButton
	local button = UiKit.button(screen, text, 18, UDim2.fromOffset(66, 66), UDim2.new(), color, Palette.Brown)
	button.Name = name
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Visible = false
	button.TextWrapped = true
	local corner = button:FindFirstChildOfClass("UICorner")
	if corner then
		corner.CornerRadius = UDim.new(1, 0)
	end
	return button
end

local function buildLevelBar()
	levelBar = UiKit.frame(screen, UDim2.fromOffset(260, 26), UDim2.new(0.5, 0, 0, 62), Palette.Brown, -1)
	levelBar.Name = "ThanhCap"
	levelBar.AnchorPoint = Vector2.new(0.5, 0)
	levelFill = UiKit.frame(levelBar, UDim2.new(0, 20, 1, -6), UDim2.fromOffset(3, 3), Palette.Gold, -1)
	levelLabel = UiKit.label(levelBar, "", 16, Palette.Cream, UDim2.fromScale(1, 1), UDim2.new())
	levelLabel.TextStrokeColor3 = Palette.Brown
	levelLabel.TextStrokeTransparency = 0.3
	local function refresh()
		local level = (player:GetAttribute("Level") :: number?) or 1
		local xp = (player:GetAttribute("Xp") :: number?) or 0
		local ratio = if level >= Config.Growth.MaxLevel then 1 else math.clamp(xp / GrowthRules.xpForNext(level, Config.Growth), 0, 1)
		local named = DragonNames.get(player:GetAttribute("DragonName") :: string?)
		local name = if named then Strings.pick(named) else ProfileStore.speciesName((player:GetAttribute("Species") :: string?) or "")
		levelLabel.Text = `{name} · {string.format(Strings.get("Level"), level)}`
		-- Đầu bo tròn cần ít nhất 20 px để không bị méo
		TweenService:Create(levelFill, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { Size = UDim2.new(ratio, 20 - 26 * ratio, 1, -6) }):Play()
	end
	player:GetAttributeChangedSignal("Level"):Connect(refresh)
	player:GetAttributeChangedSignal("Xp"):Connect(refresh)
	player:GetAttributeChangedSignal("Species"):Connect(refresh)
	player:GetAttributeChangedSignal("DragonName"):Connect(refresh)
	refresh()
end

local function buildBreathButton()
	breathButton = UiKit.button(screen, "", 20, UDim2.fromOffset(96, 96), UDim2.new(), Color3.new(1, 1, 1), Palette.Brown)
	breathButton.Name = "NutThoi"
	breathButton.AnchorPoint = Vector2.new(0.5, 0.5)
	breathButton.AutoButtonColor = false
	local corner = breathButton:FindFirstChildOfClass("UICorner")
	if corner then
		corner.CornerRadius = UDim.new(1, 0)
	end
	breathGradient = gradient(breathButton, -90)
	for _, element in Config.Elements do
		breathIcons[element] = UiKit.icon(breathButton, element :: UiKit.Icon, 50, UDim2.fromScale(0.5, 0.42), Vector2.new(0.5, 0.5))
	end
	UiKit.label(breathButton, Strings.get("Breathe"), 18, Palette.Brown, UDim2.new(1, 0, 0, 22), UDim2.new(0, 0, 0.68, 0))

	rideButton = roundButton("NutCuoi", Strings.get("Ride"), Palette.Elements.Wind.light)
	rideButton.Activated:Connect(RideController.toggle)
	downButton = roundButton("NutXuong", Strings.get("Down"), Palette.Cream)
	local downFinger: InputObject? = nil
	downButton.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			downFinger = input
			RideController.setTouchDown(true)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if downFinger and input == downFinger then
			downFinger = nil
			RideController.setTouchDown(false)
		end
	end)

	-- Đặt bên trái nút nhảy mặc định của Roblox, trong tầm ngón cái phải
	local function placeButton()
		local size = screen.AbsoluteSize
		local small = math.min(size.X, size.Y) <= 500
		local pixels = if small then 84 else 120
		breathButton.Size = UDim2.fromOffset(pixels, pixels)
		breathButton.Position = if small then UDim2.new(1, -150, 1, -66) else UDim2.new(1, -250, 1, -150)
		-- Hai nút nhỏ hơn xếp vòng cung phía trên nút nhảy và nút thổi
		local minor = if small then 66 else 90
		rideButton.Size = UDim2.fromOffset(minor, minor)
		rideButton.Position = if small then UDim2.new(1, -60, 1, -136) else UDim2.new(1, -110, 1, -268)
		downButton.Size = UDim2.fromOffset(minor, minor)
		downButton.Position = if small then UDim2.new(1, -136, 1, -150) else UDim2.new(1, -222, 1, -268)
	end
	-- Thanh tiền, thanh cấp và thông báo nằm giữa màn hình, nhưng né sang trái nếu đụng các nút góc phải
	local function placeTop()
		local width = screen.AbsoluteSize.X
		local x = math.min(width / 2, width - MenuBar.WIDTH - 150)
		topBar.Position = UDim2.fromOffset(x, 10)
		levelBar.Position = UDim2.fromOffset(x, 62)
	end
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeTop)
	placeTop()
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeButton)
	placeButton()

	-- Theo dõi đúng ngón tay đã nhấn, kể cả khi ngón tay trượt ra ngoài nút
	local finger: InputObject? = nil
	breathButton.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch and not finger then
			finger = input
			BreathInput.press("Touch")
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if finger and input == finger then
			finger = nil
			BreathInput.release("Touch", Workspace:GetServerTimeNow())
		end
	end)
end

function Hud.init(gui: ScreenGui)
	screen = gui
	local top = Instance.new("Frame")
	top.Name = "TaiSan"
	top.BackgroundTransparency = 1
	top.AnchorPoint = Vector2.new(0.5, 0)
	top.Position = UDim2.new(0.5, 0, 0, 10)
	top.Size = UDim2.fromOffset(270, 48)
	top.Parent = gui
	topBar = top
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 12)
	layout.Parent = top
	counter(top, "Gold", "Vảy Vàng", 1)
	counter(top, "Heart", "Tim Rồng", 2)

	buildLevelBar()
	buildBreathButton()

	keyPill = UiKit.frame(gui, UDim2.fromOffset(330, 44), UDim2.new(0.5, 0, 1, -18), Color3.new(1, 1, 1), -1)
	keyPill.AnchorPoint = Vector2.new(0.5, 1)
	UiKit.stroke(keyPill, Palette.Brown, 3)
	keyGradient = gradient(keyPill, 0)
	keyLabel = UiKit.label(keyPill, "", 19, Palette.Brown, UDim2.fromScale(1, 1), UDim2.new())

	prompt = UiKit.frame(gui, UDim2.fromOffset(320, 50), UDim2.new(0.5, 0, 1, -76), Color3.new(1, 1, 1), -1)
	prompt.AnchorPoint = Vector2.new(0.5, 1)
	UiKit.stroke(prompt, Palette.Brown, 3)
	promptGradient = gradient(prompt, 0)
	promptLabel = UiKit.label(prompt, "", 20, Palette.Brown, UDim2.new(1, -20, 1, 0), UDim2.fromOffset(10, 0))

	toast = UiKit.frame(gui, UDim2.fromOffset(340, 54), UDim2.new(0.5, 0, 0, 98), Palette.Cream, 18)
	toast.AnchorPoint = Vector2.new(0.5, 0)
	toast.Visible = false
	toast.ZIndex = 30 -- đọc được cả khi đang mở bảng
	UiKit.stroke(toast, Palette.Brown, 3)
	toastLabel = UiKit.label(toast, "", 21, Palette.Brown, UDim2.new(1, -20, 1, 0), UDim2.fromOffset(10, 0))

	unlockButton = UiKit.button(gui, Strings.get("Unlock"), 20, UDim2.fromOffset(130, 50), UDim2.new(0.5, 0, 1, -134), Palette.Gold, Palette.Brown)
	unlockButton.Name = "NutMoKhoa"
	unlockButton.AnchorPoint = Vector2.new(0.5, 1)
	unlockButton.Visible = false
	unlockButton.Activated:Connect(function()
		Remotes.get("UnlockZone"):FireServer(shownZone)
	end)

	if RunService:IsStudio() then
		local note = UiKit.label(gui, Strings.get("StudioKeys"), 14, Color3.new(1, 1, 1), UDim2.fromOffset(820, 20), UDim2.new(0, 12, 1, -28))
		note.TextXAlignment = Enum.TextXAlignment.Left
		note.TextStrokeTransparency = 0.4
		local perfNote = UiKit.label(gui, "", 14, Color3.new(1, 1, 1), UDim2.fromOffset(900, 20), UDim2.new(0, 12, 1, -70))
		perfNote.TextXAlignment = Enum.TextXAlignment.Left
		perfNote.TextStrokeTransparency = 0.4
		local frames, since = 0, os.clock()
		RunService.RenderStepped:Connect(function()
			frames += 1
			local passed = os.clock() - since
			if passed >= 1 then
				note.Text = `{math.floor(frames / passed + 0.5)} FPS · ` .. Strings.get("StudioKeys")
				perfNote.Text = "ms script: " .. Perf.report()
				frames, since = 0, os.clock()
			end
		end)
		saveNote = UiKit.label(gui, "", 16, Palette.Elements.Fire.light, UDim2.fromOffset(620, 22), UDim2.new(0, 12, 1, -50))
		saveNote.TextXAlignment = Enum.TextXAlignment.Left
		saveNote.TextStrokeTransparency = 0.3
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

function Hud.toast(text: string, seconds: number?)
	toastId += 1
	local id = toastId
	toastLabel.Text = text
	toastWanted = true
	task.delay(seconds or 2.5, function()
		if toastId == id then
			toastWanted = false
		end
	end)
end

-- Số thưởng bay lên tại chỗ viên ngọc vỡ
function Hud.popReward(reward: Types.Reward)
	local position = reward.position
	if not position then
		return
	end
	local anchor = Instance.new("Attachment")
	anchor.WorldPosition = position + Vector3.new(0, if reward.hearts > 0 then 5.5 else 3, 0)
	anchor.Parent = Workspace.Terrain
	local board = Instance.new("BillboardGui")
	board.Size = UDim2.fromOffset(120, 44)
	board.AlwaysOnTop = true
	board.Adornee = anchor
	board.Parent = anchor
	local icon: UiKit.Icon = if reward.hearts > 0 then "Heart" else "Gold"
	UiKit.icon(board, icon, 38, UDim2.fromOffset(12, 3))
	local amount = if reward.hearts > 0 then reward.hearts else reward.gold
	local label = UiKit.label(board, "+" .. amount, 30, Palette.Cream, UDim2.fromOffset(60, 44), UDim2.fromOffset(52, 0))
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextStrokeColor3 = Palette.Brown
	label.TextStrokeTransparency = 0
	TweenService:Create(board, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { StudsOffsetWorldSpace = Vector3.new(0, 4, 0) }):Play()
	task.delay(1.2, function()
		anchor:Destroy()
	end)
end

local function promptText(view: View): string?
	if view.idle then
		return Strings.get("IdleNotice")
	elseif view.zone then
		return string.format(Strings.get("ZonePrice"), Strings.get("Zone_" .. view.zone.id), view.zone.price)
	elseif not view.hasTarget and not view.riding then
		return Strings.get("GoToCrystal")
	elseif view.urgent and not BreathInput.isBreathing() then
		return Strings.get("Now")
	elseif view.partnerName and (view.hasTarget or not view.riding) then
		return string.format(Strings.get("TogetherWith"), view.partnerName)
	end
	return nil
end

function Hud.step(view: View)
	local input = UserInputService.PreferredInput
	local touch = input == Enum.PreferredInput.Touch
	local hatching = HatchScene.isPlaying()
	breathButton.Visible = view.active and touch and not hatching
	local mounting = view.riding and view.mounting
	rideShownFor = if view.riding then rideShownFor + view.dt else 0
	keyPill.Visible = view.active and not touch and not hatching and not mounting and rideShownFor < RIDE_HINT_SECONDS
	prompt.Visible = false
	local cinema = CinemaCamera.isActive()
	topBar.Visible = not cinema
	MenuBar.setVisible(not cinema and not hatching and ProfileStore.get() ~= nil)
	levelBar.Visible = view.active and not cinema
	rideButton.Visible = view.active and touch and view.canRide
	downButton.Visible = view.active and touch and view.riding
	unlockButton.Visible = view.active and view.zone ~= nil
	shownZone = if view.zone then view.zone.id else ""
	toast.Visible = toastWanted and not cinema
	if not view.active then
		return
	end
	local gamepad = input == Enum.PreferredInput.Gamepad
	if view.riding then
		keyLabel.Text = Strings.get(if gamepad then "RidingGamepad" else "RidingKeyboard")
		rideButton.Text = Strings.get("GetOff")
	else
		local hold = Strings.get(if gamepad then "HoldGamepad" else "HoldKeyboard")
		keyLabel.Text = if view.canRide and not gamepad then hold .. "   " .. Strings.get("RideHint") else hold
		rideButton.Text = Strings.get("Ride")
	end
	keyPill.Size = UDim2.fromOffset(if view.riding or view.canRide then 520 else 330, 44)

	local element = view.element or "Fire"
	local colors = Palette.of(element)
	local fill = math.floor(BreathInput.progress(view.now) * 50) / 50
	if fill ~= lastFill or element ~= lastElement then
		lastFill, lastElement = fill, element
		setFill(breathGradient, fill, colors.light, Palette.Sand)
		setFill(keyGradient, fill, colors.light, Palette.Cream)
		for name, icon in breathIcons do
			icon.Visible = name == element
		end
	end

	local text = if hatching or mounting then nil else promptText(view)
	if text then
		prompt.Visible = true
		promptLabel.Text = text
		prompt.Size = UDim2.fromOffset(if #text > 50 then 440 else 320, 50)
		-- Trên điện thoại lời nhắc nằm cao hơn để không che nút
		prompt.Position = UDim2.new(0.5, 0, 1, if touch then -20 else -76)
		local mine = if view.partnerName then colors.light else Palette.Cream
		local other = if view.partnerName then Palette.of(view.partnerElement).light else Palette.Cream
		promptGradient.Color = ColorSequence.new(mine, other)
	end
end

return Hud
