--!strict
-- PanelKit: khung cửa sổ dùng chung cho mọi bảng. Mỗi lúc chỉ mở một bảng.
-- Hai cỡ thiết kế: gọn cho điện thoại, rộng (WIDE) cho máy tính và máy bảng; bảng tự xếp lại qua PanelKit.arrange.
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
	arrange: ((wide: boolean) -> ())?, -- đặt chỗ mọi thứ trong thân; gọi lại khi đổi giữa hai cỡ
	wide: boolean,
	focus: GuiObject?, -- ô được chọn sẵn khi mở bằng tay cầm
	onOpen: () -> (),
	onClose: () -> (),
}

local C = Palette.Ui
local HEADER = 58
local DIM = 0.38 -- lớp tối sau bảng
local WIDE_FROM = Vector2.new(1000, 600) -- màn hình từ cỡ này thì dùng bản rộng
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
		overlay.BackgroundTransparency = DIM
		scale.Scale = fit
	else
		overlay.BackgroundTransparency = 1
		scale.Scale = fit * 0.92
		local info = TweenInfo.new(OPEN_SECONDS, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		TweenService:Create(overlay, TweenInfo.new(OPEN_SECONDS), { BackgroundTransparency = DIM }):Play()
		TweenService:Create(scale, info, { Scale = fit }):Play()
	end
	AudioBridge.ui("Open")
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService:Select(window.focus or window.body)
	end
end

function PanelKit.toggle(window: Window)
	if current == window then
		PanelKit.close()
	else
		PanelKit.open(window)
	end
end

-- Co khung cho vừa màn hình, chừa lề 8 px. Màn hình thấp (điện thoại ngang): tràn lên cả dải thanh Roblox
-- để nút không bị thu dưới 48 điểm; khi đó đầu bảng chừa chỗ cho nút Roblox ở góc trái (lead = bề rộng cần chừa).
function PanelKit.fit(gui: ScreenGui, frame: Frame, compact: Vector2, wide: Vector2, onFit: (isWide: boolean, lead: number) -> ())
	local scale = Instance.new("UIScale")
	scale.Parent = frame
	local function update()
		local size = gui.AbsoluteSize
		if size.X > 0 and size.Y > 0 then
			local isWide = size.X >= WIDE_FROM.X and size.Y >= WIDE_FROM.Y
			local want = if isWide then wide else compact
			local band = if size.Y < want.Y + 16 then GuiService:GetGuiInset().Y else 0
			local ratio = math.clamp(math.min((size.X - 16) / want.X, (size.Y + band - 16) / want.Y), 0.45, 1.45)
			scale:SetAttribute("Fit", ratio)
			scale.Scale = ratio
			frame.Size = UDim2.fromOffset(want.X, want.Y)
			frame.Position = UDim2.new(0.5, 0, 0.5, -band / 2)
			local left = (size.X - want.X * ratio) / 2
			onFit(isWide, if band > 0 then math.max(0, (GuiService.TopbarInset.Min.X - left) / ratio) else 0)
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(update)
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(update) -- tới trễ hơn lúc dựng bảng
	update()
end

-- Nền của bảng: đá đen, viền đồng mảnh, mặt trống Đông Sơn chìm ở góc phải trên
function PanelKit.dress(panel: Frame)
	panel.BackgroundColor3 = C.Panel
	panel.BackgroundTransparency = 0.05
	UiKit.stroke(panel, C.Bronze, 1.5).Transparency = 0.25
	local clip = UiKit.group(panel, UDim2.fromScale(1, 1), UDim2.new())
	clip.Name = "HoaVan"
	clip.ClipsDescendants = true
	clip.ZIndex = 0
	UiKit.drum(clip, UDim2.new(1, -70, 0, 34), 300, 0.88)
	local line = UiKit.frame(panel, UDim2.new(1, -32, 0, 1), UDim2.fromOffset(16, HEADER - 4), C.Bronze, 0)
	line.Name = "Gach"
	local fade = Instance.new("UIGradient")
	fade.Transparency = NumberSequence.new(0.1, 0.9)
	fade.Parent = line
end

function PanelKit.window(gui: ScreenGui, name: string, titleKey: string, width: number, height: number, wideWidth: number, wideHeight: number): Window
	local overlay = Instance.new("Frame")
	overlay.Name = name
	overlay.Size = UDim2.new(1, 0, 1, 200)
	overlay.Position = UDim2.fromOffset(0, -100)
	overlay.BackgroundColor3 = C.Ink
	overlay.BackgroundTransparency = DIM
	overlay.BorderSizePixel = 0
	overlay.Active = true -- chặn chuột và cảm ứng lọt xuống game
	overlay.Visible = false
	overlay.ZIndex = 12
	overlay.Parent = gui

	local panel = UiKit.frame(overlay, UDim2.new(), UDim2.fromScale(0.5, 0.5), C.Panel, UiKit.RADIUS)
	panel.Name = "Khung"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	PanelKit.dress(panel)

	local title = UiKit.oneLine(UiKit.title(panel, "", UiKit.TEXT.Title, C.Text, UDim2.new(1, -90, 0, HEADER - 4), UDim2.fromOffset(20, 0)))
	Strings.bind(title, titleKey)
	local tabs = UiKit.group(panel, UDim2.new(1, -220, 0, 48), UDim2.new())
	tabs.Name = "Trang"
	local closeButton = UiKit.button(panel, "×", 30, UDim2.fromOffset(48, 48), UDim2.new(1, -54, 0, 3), C.Bad, C.Text)
	closeButton.Name = "Dong"
	closeButton.Activated:Connect(function()
		PanelKit.close()
	end)

	local body = UiKit.group(panel, UDim2.new(1, -32, 1, -HEADER - 14), UDim2.fromOffset(16, HEADER))
	body.Name = "Than"
	local window: Window = { overlay = overlay, body = body, title = title, arrange = nil, wide = false, focus = nil, onOpen = function() end, onClose = function() end }
	PanelKit.fit(gui, panel, Vector2.new(width, height), Vector2.new(wideWidth, wideHeight), function(isWide, lead)
		local hasTabs = tabs:FindFirstChildOfClass("TextButton") ~= nil
		title.Position = UDim2.fromOffset(math.max(20, lead + 8), 0)
		title.Visible = lead == 0 or not hasTabs
		tabs.Position = UDim2.fromOffset(if isWide then 250 else math.max(178, lead + 8), 3)
		if isWide ~= window.wide then
			window.wide = isWide
			if window.arrange then
				window.arrange(isWide)
			end
		end
	end)
	return window
end

-- Đăng ký hàm xếp chỗ và xếp ngay một lần
function PanelKit.arrange(window: Window, arrange: (wide: boolean) -> ())
	window.arrange = arrange
	arrange(window.wide)
end

-- Hàng nút chuyển trang cạnh tiêu đề. Trả về hàm chọn trang theo số.
function PanelKit.tabs(window: Window, keys: { string }, width: number, pages: { Frame }, onShow: (number) -> ()): (number) -> ()
	local buttons: { TextButton } = {}
	local function show(index: number)
		for i, button in buttons do
			UiKit.choose(button, i == index)
			pages[i].Visible = i == index
		end
		onShow(index)
	end
	local row = (window.body.Parent :: Instance):FindFirstChild("Trang") :: Frame
	for i, key in keys do
		local button = UiKit.button(row, "", UiKit.TEXT.Body, UDim2.fromOffset(width, 48), UDim2.fromOffset((i - 1) * (width + 6), 0), C.Button, C.Text)
		Strings.bind(button, key)
		button.Name = "Tab" .. i
		button.Activated:Connect(function()
			AudioBridge.ui("Click")
			show(i)
		end)
		buttons[i] = button
	end
	if window.title.Position.X.Offset > 20 then -- màn hình thấp: nút Roblox chiếm chỗ của tiêu đề
		window.title.Visible = false
	end
	return show
end

-- Trang con phủ hết thân bảng
function PanelKit.page(window: Window, index: number): Frame
	local page = UiKit.group(window.body, UDim2.fromScale(1, 1), UDim2.new())
	page.Name = "Trang" .. index
	return page
end

-- Vùng cuộn xếp thẻ theo lưới
function PanelKit.grid(parent: Instance, cell: Vector2, gap: number): ScrollingFrame
	local scroll = Instance.new("ScrollingFrame")
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 6
	scroll.ScrollBarImageColor3 = C.Bronze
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
	cover.BackgroundColor3 = C.Ink
	cover.BackgroundTransparency = 0.3
	cover.BorderSizePixel = 0
	cover.ZIndex = 20
	cover.Parent = window.body.Parent
	UiKit.corner(cover, UiKit.RADIUS)
	local box = UiKit.frame(cover, UDim2.fromOffset(420, 200), UDim2.fromScale(0.5, 0.5), C.Row, UiKit.RADIUS)
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	UiKit.stroke(box, C.Bronze, 1.5)
	UiKit.label(box, text, 20, C.Text, UDim2.new(1, -32, 0, 110), UDim2.fromOffset(16, 12))
	-- "Không" nằm bên trái và nổi màu hơn, để bấm vội thì không mất gì
	local no = UiKit.button(box, Strings.get("No"), 20, UDim2.fromOffset(186, 52), UDim2.fromOffset(16, 132), C.Gold, C.Ink)
	no.Name = "Khong"
	local yes = UiKit.button(box, Strings.get("Yes"), 20, UDim2.fromOffset(186, 52), UDim2.fromOffset(218, 132), C.Bad, C.Text)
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
