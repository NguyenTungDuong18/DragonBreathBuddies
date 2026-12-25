--!strict
-- PanelKit: khung cửa sổ dùng chung cho mọi bảng. Mỗi lúc chỉ mở một bảng, tự co vừa màn hình điện thoại.
local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local AudioBridge = require(script.Parent.AudioBridge)
local Palette = require(script.Parent.Palette)
local Strings = require(script.Parent.Strings)
local UiKit = require(script.Parent.UiKit)
local Prefs = require(script.Parent.Ui.Prefs)

local PanelKit = {}

export type Window = {
	overlay: Frame,
	body: Frame, -- vùng trống bên dưới tiêu đề
	title: TextLabel,
	focus: GuiObject?, -- ô được chọn sẵn khi mở bằng tay cầm
	onOpen: () -> (),
	onClose: () -> (),
}

local HEADER = 58
local OPEN_SECONDS, CLOSE_SECONDS = 0.14, 0.1 -- mở và đóng dưới 0,2 giây
local current: Window? = nil
local busyCheck: (() -> boolean)? = nil
local closing: { [Frame]: number } = {}

function PanelKit.isOpen(window: Window): boolean
	return current == window
end

function PanelKit.anyOpen(): boolean
	return current ~= nil
end

-- Đội HUD báo "đang đánh" để bảng không tự bật lên che màn hình
function PanelKit.setBusyCheck(check: () -> boolean)
	busyCheck = check
end

function PanelKit.busy(): boolean
	return busyCheck ~= nil and busyCheck()
end

-- Mỗi khung chỉ một UIScale có tác dụng, nên cỡ vừa màn hình và cú phóng lúc mở dùng chung một cái
local function scaleOf(window: Window): (UIScale, number)
	local scale = (window.overlay:FindFirstChild("Khung") :: Frame):FindFirstChildOfClass("UIScale") :: UIScale
	return scale, scale:GetAttribute("Fit") :: number
end

function PanelKit.close(silent: boolean?)
	local window = current
	if window then
		current = nil
		GuiService.SelectedObject = nil
		GuiService.TouchControlsEnabled = true
		window.onClose()
		if not silent then
			AudioBridge.ui("Close")
		end
		local overlay = window.overlay
		if Prefs.reduced() or silent then
			overlay.Visible = false
			return
		end
		local token = (closing[overlay] or 0) + 1
		closing[overlay] = token
		local info = TweenInfo.new(CLOSE_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		TweenService:Create(overlay, info, { BackgroundTransparency = 1 }):Play()
		local scale, fit = scaleOf(window)
		TweenService:Create(scale, info, { Scale = fit * 0.94 }):Play()
		task.delay(CLOSE_SECONDS, function()
			if closing[overlay] == token then
				overlay.Visible = false
			end
		end)
	end
end

function PanelKit.open(window: Window)
	if current == window then
		return
	end
	PanelKit.close(true)
	current = window
	local overlay = window.overlay
	closing[overlay] = (closing[overlay] or 0) + 1
	overlay.Visible = true
	GuiService.TouchControlsEnabled = false -- cần điều khiển và nút nhảy vẽ đè lên bảng
	window.onOpen()
	local scale, fit = scaleOf(window)
	if Prefs.reduced() then
		overlay.BackgroundTransparency = 0.5
		scale.Scale = fit
	else
		overlay.BackgroundTransparency = 1
		scale.Scale = fit * 0.92
		local info = TweenInfo.new(OPEN_SECONDS, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		TweenService:Create(overlay, TweenInfo.new(OPEN_SECONDS), { BackgroundTransparency = 0.5 }):Play()
		TweenService:Create(scale, info, { Scale = fit }):Play()
	end
	AudioBridge.ui("Open")
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService:Select(window.focus or window.body)
	end
end

-- Mở do hệ thống gợi ý (không phải người chơi bấm): bỏ qua khi đang đánh
function PanelKit.openIfIdle(window: Window): boolean
	if PanelKit.busy() or PanelKit.anyOpen() then
		return false
	end
	PanelKit.open(window)
	return true
end

function PanelKit.toggle(window: Window)
	if current == window then
		PanelKit.close()
	else
		PanelKit.open(window)
	end
end

-- Co khung cho vừa màn hình, chừa lề 8 px. Màn hình thấp (điện thoại ngang): tràn lên cả dải thanh Roblox
-- để nút không bị thu dưới 48 điểm; khi đó đầu bảng chừa chỗ cho nút Roblox ở góc trái (onLow nhận bề rộng cần chừa).
function PanelKit.fit(gui: ScreenGui, frame: Frame, width: number, height: number, onLow: ((number) -> ())?)
	local scale = Instance.new("UIScale")
	scale.Parent = frame
	local function update()
		local size = gui.AbsoluteSize
		if size.X > 0 and size.Y > 0 then
			local band = if onLow and size.Y < height + 16 then GuiService:GetGuiInset().Y else 0
			local ratio = math.clamp(math.min((size.X - 16) / width, (size.Y + band - 16) / height), 0.45, 1.25)
			scale:SetAttribute("Fit", ratio)
			scale.Scale = ratio
			frame.Position = UDim2.new(0.5, 0, 0.5, -band / 2)
			if onLow then
				local left = (size.X - width * ratio) / 2
				onLow(if band > 0 then math.max(0, (GuiService.TopbarInset.Min.X - left) / ratio) else 0)
			end
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(update)
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(update) -- tới trễ hơn lúc dựng bảng
	update()
end

function PanelKit.window(gui: ScreenGui, name: string, titleKey: string, width: number, height: number): Window
	local overlay = Instance.new("Frame")
	overlay.Name = name
	overlay.Size = UDim2.new(1, 0, 1, 200)
	overlay.Position = UDim2.fromOffset(0, -100)
	overlay.BackgroundColor3 = Palette.Brown
	overlay.BackgroundTransparency = 0.5
	overlay.BorderSizePixel = 0
	overlay.Active = true -- chặn chuột và cảm ứng lọt xuống game
	overlay.Visible = false
	overlay.ZIndex = 12
	overlay.Parent = gui

	local panel = UiKit.frame(overlay, UDim2.fromOffset(width, height), UDim2.fromScale(0.5, 0.5), Palette.Cream, 24)
	panel.Name = "Khung"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	UiKit.stroke(panel, Palette.Brown, 4)
	UiKit.drum(panel, UDim2.new(1, -64, 0, 11), Vector2.new(1, 0), 40)

	local title = UiKit.label(panel, "", 28, Palette.Brown, UDim2.new(1, -90, 0, HEADER), UDim2.fromOffset(20, 0))
	Strings.bind(title, titleKey)
	title.TextXAlignment = Enum.TextXAlignment.Left
	local tabs = Instance.new("Frame")
	tabs.Name = "Trang"
	tabs.BackgroundTransparency = 1
	tabs.Size = UDim2.new(1, -220, 0, 48)
	tabs.Parent = panel
	PanelKit.fit(gui, panel, width, height, function(lead)
		title.Position = UDim2.fromOffset(math.max(20, lead + 8), 0)
		title.Visible = lead == 0 or tabs:FindFirstChildOfClass("TextButton") == nil
		tabs.Position = UDim2.fromOffset(math.max(150, lead + 8), 5)
	end)
	local closeButton = UiKit.button(panel, "X", 22, UDim2.fromOffset(48, 48), UDim2.new(1, -56, 0, 7), Palette.Elements.Fire.light, Palette.Brown)
	closeButton.Name = "Dong"
	closeButton.Activated:Connect(function()
		PanelKit.close()
	end)

	local body = Instance.new("Frame")
	body.Name = "Than"
	body.BackgroundTransparency = 1
	body.Position = UDim2.fromOffset(16, HEADER)
	body.Size = UDim2.new(1, -32, 1, -HEADER - 14)
	body.Parent = panel
	return { overlay = overlay, body = body, title = title, focus = nil, onOpen = function() end, onClose = function() end }
end

-- Hàng nút chuyển trang cạnh tiêu đề. Trả về hàm chọn trang theo số.
function PanelKit.tabs(window: Window, keys: { string }, width: number, pages: { Frame }, onShow: (number) -> ()): (number) -> ()
	local buttons: { TextButton } = {}
	local function show(index: number)
		for i, button in buttons do
			button.BackgroundColor3 = if i == index then Palette.Gold else Palette.Sand
			pages[i].Visible = i == index
		end
		onShow(index)
	end
	local row = (window.body.Parent :: Instance):FindFirstChild("Trang") :: Frame
	for i, key in keys do
		local button = UiKit.button(row, "", 17, UDim2.fromOffset(width, 48), UDim2.fromOffset((i - 1) * (width + 6), 0), Palette.Sand, Palette.Brown)
		Strings.bind(button, key)
		button.Name = "Tab" .. i
		button.Activated:Connect(function()
			AudioBridge.ui("Click")
			show(i)
		end)
		buttons[i] = button
	end
	if row.Position.X.Offset > 150 then -- màn hình thấp: hết chỗ cho tiêu đề
		window.title.Visible = false
	end
	return show
end

-- Vùng cuộn xếp thẻ theo lưới
function PanelKit.grid(parent: Instance, size: UDim2, position: UDim2, cell: Vector2, gap: number): ScrollingFrame
	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = size
	scroll.Position = position
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 8
	scroll.ScrollBarImageColor3 = Palette.Brown
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	scroll.Parent = parent
	local padding = Instance.new("UIPadding") -- chừa chỗ cho viền thẻ
	padding.PaddingTop = UDim.new(0, 5)
	padding.PaddingLeft = UDim.new(0, 5)
	padding.PaddingBottom = UDim.new(0, 5)
	padding.Parent = scroll
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(cell.X, cell.Y)
	layout.CellPadding = UDim2.fromOffset(gap, gap)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = scroll
	return scroll
end

-- Hỏi lại trước khi làm việc không lấy lại được
function PanelKit.confirm(window: Window, text: string, onYes: () -> ())
	local cover = Instance.new("TextButton")
	cover.Name = "HoiLai"
	cover.Text = ""
	cover.AutoButtonColor = false
	cover.Size = UDim2.fromScale(1, 1)
	cover.BackgroundColor3 = Palette.Brown
	cover.BackgroundTransparency = 0.4
	cover.BorderSizePixel = 0
	cover.ZIndex = 20
	cover.Parent = window.body.Parent
	UiKit.corner(cover, 24)
	local box = UiKit.frame(cover, UDim2.fromOffset(400, 200), UDim2.fromScale(0.5, 0.5), Palette.Cream, 20)
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	UiKit.stroke(box, Palette.Brown, 4)
	UiKit.label(box, text, 20, Palette.Brown, UDim2.new(1, -32, 0, 110), UDim2.fromOffset(16, 12))
	-- "Không" nằm bên trái và nổi màu hơn, để bấm vội thì không mất gì
	local no = UiKit.button(box, Strings.get("No"), 20, UDim2.fromOffset(170, 52), UDim2.fromOffset(18, 132), Palette.Elements.Wind.light, Palette.Brown)
	no.Name = "Khong"
	local yes = UiKit.button(box, Strings.get("Yes"), 20, UDim2.fromOffset(170, 52), UDim2.fromOffset(212, 132), Palette.Sand, Palette.Brown)
	yes.Name = "DongY"
	no.Activated:Connect(function()
		AudioBridge.ui("Close")
		cover:Destroy()
	end)
	yes.Activated:Connect(function()
		AudioBridge.ui("Click")
		cover:Destroy()
		onYes()
	end)
end

function PanelKit.init()
	UserInputService.InputBegan:Connect(function(input)
		if current and input.KeyCode == Enum.KeyCode.ButtonB then
			PanelKit.close()
		end
	end)
end

return PanelKit
