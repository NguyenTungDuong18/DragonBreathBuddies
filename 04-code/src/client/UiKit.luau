--!strict
-- UiKit: các mảnh ghép giao diện dùng lại: tấm nền, chữ, nút, thanh đo, icon, lời nhắc khi rê chuột.
-- Bảng cỡ dùng chung: chữ UiKit.TEXT, góc bo UiKit.RADIUS, màu Palette.Ui. Bảng nào cũng lấy từ đây.
local AudioBridge = require(script.Parent.AudioBridge)
local Assign = require(script.Parent.Ui.Assign)
local Icons = require(script.Parent.Ui.Icons)
local Palette = require(script.Parent.Palette)
local Prefs = require(script.Parent.Ui.Prefs)

local UiKit = {}

local C = Palette.Ui

UiKit.set = Assign.set
UiKit.MIN_BUTTON = 48
UiKit.TEXT = { Small = 16, Body = 18, Head = 21, Title = 28, Hero = 84 }
UiKit.RADIUS = 6

-- Hai phông đều có sẵn trong Roblox và đủ dấu tiếng Việt
local BODY = Font.fromEnum(Enum.Font.BuilderSans)
BODY.Weight = Enum.FontWeight.Bold
local TITLE = Font.fromEnum(Enum.Font.Oswald)
TITLE.Weight = Enum.FontWeight.Bold

export type Icon = string -- tên trong Ui/IconData

local function shade(from: number, to: number): ColorSequence
	return ColorSequence.new(Color3.new(from, from, from), Color3.new(to, to, to))
end
local IDLE, HOVER, PRESSED = shade(1, 0.78), shade(1, 0.94), shade(0.72, 0.82)

local function gradient(parent: Instance, color: ColorSequence): UIGradient
	local new = Instance.new("UIGradient")
	new.Color = color
	new.Rotation = 90
	new.Parent = parent
	return new
end

-- radius < 0 nghĩa là bo tròn hoàn toàn
function UiKit.corner(parent: Instance, radius: number): UICorner
	local corner = Instance.new("UICorner")
	corner.CornerRadius = if radius < 0 then UDim.new(1, 0) else UDim.new(0, radius)
	corner.Parent = parent
	return corner
end

function UiKit.stroke(parent: Instance, color: Color3, thickness: number): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = parent
	return stroke
end

function UiKit.frame(parent: Instance, size: UDim2, position: UDim2, color: Color3, radius: number): Frame
	local frame = Instance.new("Frame")
	frame.Size = size
	frame.Position = position
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.Parent = parent
	UiKit.corner(frame, radius)
	return frame
end

-- Khung không nền, để gom đồ
function UiKit.group(parent: Instance, size: UDim2, position: UDim2): Frame
	local group = Instance.new("Frame")
	group.BackgroundTransparency = 1
	group.Size = size
	group.Position = position
	group.Parent = parent
	return group
end

-- Tấm nền tối trong, viền mảnh, sáng dần lên trên
function UiKit.plate(parent: Instance, size: UDim2, position: UDim2): (Frame, UIStroke)
	local plate = UiKit.frame(parent, size, position, C.Panel, UiKit.RADIUS)
	plate.BackgroundTransparency = 0.2
	gradient(plate, IDLE)
	local stroke = UiKit.stroke(plate, C.Line, 1)
	stroke.Transparency = 0.25
	return plate, stroke
end

-- Một dòng trong danh sách
function UiKit.row(parent: Instance, size: UDim2, position: UDim2): Frame
	local row = UiKit.frame(parent, size, position, C.Row, 4)
	UiKit.stroke(row, C.Line, 1).Transparency = 0.55
	return row
end

function UiKit.place(object: GuiObject, x: number, y: number, w: number, h: number)
	object.Position = UDim2.fromOffset(x, y)
	object.Size = UDim2.fromOffset(w, h)
end

-- Cỡ chữ người chơi chọn (textScale). Bố cục giữ nguyên: mỗi nhãn nhớ cỡ gốc và chỉ lớn tới khi đầy chỗ của nó,
-- nên không bảng nào tràn hay vỡ.
local BASE_SIZE = "CoChu"
local function fitText(label: TextLabel | TextButton)
	local base = label:GetAttribute(BASE_SIZE) :: number
	local want = math.round(base * (Prefs.get("textScale") :: number))
	label.TextSize = want
	local edge = if label:IsA("TextButton") then 12 else 0 -- nút có viền: chữ to không được chạm viền
	while want > base and (not label.TextFits or label.TextBounds.X > label.AbsoluteSize.X - edge) do
		want -= 1
		label.TextSize = want
	end
end

function UiKit.textSize(label: TextLabel | TextButton, size: number)
	label:SetAttribute(BASE_SIZE, size)
	fitText(label)
end

-- Người chơi vừa đổi cỡ chữ: tính lại mọi nhãn đang có trong `root`
function UiKit.refitText(root: Instance)
	for _, item in root:GetDescendants() do
		if (item:IsA("TextLabel") or item:IsA("TextButton")) and item:GetAttribute(BASE_SIZE) then
			fitText(item)
		end
	end
end

local function styleText(label: TextLabel | TextButton, text: string, size: number, color: Color3)
	label.FontFace = BODY
	label.Text = text
	label.TextColor3 = color
	UiKit.textSize(label, size)
	local function refit()
		if Prefs.get("textScale") ~= 1 then
			fitText(label)
		end
	end
	label:GetPropertyChangedSignal("Text"):Connect(refit)
	label:GetPropertyChangedSignal("AbsoluteSize"):Connect(refit)
end

function UiKit.label(parent: Instance, text: string, textSize: number, color: Color3, size: UDim2, position: UDim2): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = size
	label.Position = position
	label.TextWrapped = true
	styleText(label, text, textSize, color)
	label.Parent = parent
	return label
end

-- Chữ tiêu đề, tên, con số lớn
function UiKit.title(parent: Instance, text: string, textSize: number, color: Color3, size: UDim2, position: UDim2): TextLabel
	local label = UiKit.label(parent, text, textSize, color, size, position)
	label.FontFace = TITLE
	return label
end

-- Một dòng canh trái, dài quá thì cắt bằng dấu ba chấm
function UiKit.oneLine<T>(label: T & TextLabel): T & TextLabel
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.TextWrapped = false
	return label
end

-- Viền tối quanh chữ, cho chữ nằm thẳng trên cảnh
function UiKit.outline(label: TextLabel | TextButton, thickness: number): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = C.Ink
	stroke.Thickness = thickness
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.Parent = label
	return stroke
end

-- Rê chuột hoặc chọn bằng tay cầm: viền vàng, sáng lên. Nhấn: lún, tối đi.
-- UIScale "Lun" là cái DUY NHẤT của nút; Roblox chỉ ăn một UIScale mỗi khung.
function UiKit.feedback(button: GuiButton, stroke: UIStroke?, tint: UIGradient?)
	local scale = Instance.new("UIScale")
	scale.Name = "Lun"
	scale.Parent = button
	local idleColor, idleThickness = C.Line, 1
	local over = false
	local function paint(pressed: boolean)
		scale.Scale = if pressed then 0.94 else 1
		if tint then
			tint.Color = if pressed then PRESSED elseif over then HOVER else IDLE
		end
	end
	local function enter()
		if not button.Active or over then
			return
		end
		over = true
		AudioBridge.ui("Hover")
		if stroke then
			idleColor, idleThickness = stroke.Color, stroke.Thickness
			stroke.Color, stroke.Thickness = C.Flash, 2
		end
		paint(false)
	end
	local function leave()
		if over and stroke then
			stroke.Color, stroke.Thickness = idleColor, idleThickness
		end
		over = false
		paint(false)
	end
	button.MouseEnter:Connect(enter)
	button.MouseLeave:Connect(leave)
	button.SelectionGained:Connect(enter)
	button.SelectionLost:Connect(leave)
	button.MouseButton1Down:Connect(function()
		paint(button.Active)
	end)
	button.MouseButton1Up:Connect(function()
		paint(false)
	end)
end

function UiKit.button(parent: Instance, text: string, textSize: number, size: UDim2, position: UDim2, color: Color3, textColor: Color3): TextButton
	local button = Instance.new("TextButton")
	button.Size = size
	button.Position = position
	button.BackgroundColor3 = color
	button.BorderSizePixel = 0
	button.AutoButtonColor = false
	button.TextWrapped = true
	styleText(button, text, textSize, textColor)
	button.Parent = parent
	UiKit.corner(button, UiKit.RADIUS)
	local stroke = UiKit.stroke(button, color:Lerp(Color3.new(1, 1, 1), 0.3), 1)
	UiKit.feedback(button, stroke, gradient(button, IDLE))
	return button
end

-- Nút đang chọn: vàng, chữ tối. Không chọn: xám, chữ sáng
function UiKit.choose(button: TextButton, on: boolean)
	Assign.set(button, "BackgroundColor3", if on then C.Gold else C.Button)
	Assign.set(button, "TextColor3", if on then C.Ink else C.Text)
end

-- Nút tắt: mờ đi và không bấm được
function UiKit.enable(button: TextButton, on: boolean)
	button.Active = on
	button.TextTransparency = if on then 0 else 0.55
	button.BackgroundTransparency = if on then 0 else 0.6
	local stroke = button:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Transparency = if on then 0 else 0.7
	end
end

-- Lời nhắc khi rê chuột: một dòng tên, một dòng phụ. `below` = hiện dưới nút
function UiKit.tooltip(button: GuiButton, text: () -> (string, string?), below: boolean)
	local tip: Frame? = nil
	local function hide()
		if tip then
			tip:Destroy()
			tip = nil
		end
	end
	button.MouseEnter:Connect(function()
		hide()
		local title, sub = text()
		local plate = UiKit.plate(button, UDim2.fromOffset(0, if sub then 48 else 28), UDim2.new(0.5, 0, if below then 1 else 0, if below then 8 else -8))
		plate.Name = "Nhac"
		plate.AnchorPoint = Vector2.new(0.5, if below then 0 else 1)
		plate.BackgroundTransparency = 0.05
		plate.AutomaticSize = Enum.AutomaticSize.X
		plate.ZIndex = 30
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 10), UDim.new(0, 10)
		pad.Parent = plate
		for i, line in { title, sub } :: { string } do
			local label = UiKit.label(plate, line, 16, if i == 1 then C.Text else C.Dim, UDim2.fromOffset(0, 22), UDim2.fromOffset(0, 3 + (i - 1) * 20))
			label.AutomaticSize = Enum.AutomaticSize.X
			label.TextWrapped = false
		end
		tip = plate
	end)
	button.MouseLeave:Connect(hide)
	button.MouseButton1Down:Connect(hide)
end

-- Phím tắt ở góc trái trên của một ô
function UiKit.keyChip(parent: Instance): TextLabel
	local chip = UiKit.label(parent, "", 16, C.Text, UDim2.fromOffset(22, 20), UDim2.fromOffset(-5, -7))
	chip.Name = "Phim"
	chip.BackgroundTransparency = 0
	chip.BackgroundColor3 = C.Ink
	chip.TextWrapped = false
	chip.AutomaticSize = Enum.AutomaticSize.X
	chip.ZIndex = 8
	UiKit.corner(chip, 4)
	UiKit.stroke(chip, C.Bronze, 1)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 5), UDim.new(0, 5)
	pad.Parent = chip
	return chip
end

-- Vòng tròn rỗng (viền), tâm tại `position` theo AnchorPoint 0.5
function UiKit.ring(parent: Instance, diameter: number, position: UDim2, color: Color3, thickness: number): Frame
	local ring = UiKit.frame(parent, UDim2.fromOffset(diameter, diameter), position, color, -1)
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.BackgroundTransparency = 1
	UiKit.stroke(ring, color, thickness)
	return ring
end

-- Vòng quay hồi chiêu: phủ tối phần chưa xong. Trả về hàm nhận tiến độ 0..1 (1 = xong, lớp tối biến mất).
-- Hai nửa, mỗi nửa một UIGradient xoay quanh tâm nên dùng được cho cả ô vuông lẫn tròn; chỉ ghi khi bước góc đổi (2 độ).
function UiKit.radial(parent: GuiObject, color: Color3, transparency: number, radius: number): ((number) -> (), { UICorner })
	local gradients: { UIGradient } = {}
	local corners: { UICorner } = {}
	local halves = { { x = 0.5, inner = -1 }, { x = 0, inner = 0 } } -- phải trước, trái sau
	local holder = UiKit.group(parent, UDim2.fromScale(1, 1), UDim2.new())
	holder.Name = "VongQuay"
	holder.Visible = false
	for _, half in halves do
		local clip = UiKit.group(holder, UDim2.fromScale(0.5, 1), UDim2.fromScale(half.x, 0))
		clip.ClipsDescendants = true
		local disc = UiKit.frame(clip, UDim2.fromScale(2, 1), UDim2.fromScale(half.inner, 0), color, radius)
		disc.BackgroundTransparency = transparency
		table.insert(corners, disc:FindFirstChildOfClass("UICorner") :: UICorner)
		local sweep = Instance.new("UIGradient")
		sweep.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.499, 1),
			NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(1, 0),
		})
		sweep.Parent = disc
		table.insert(gradients, sweep)
	end
	local last = 360
	return function(progress: number)
		local angle = math.round(math.clamp(progress, 0, 1) * 180) * 2
		if angle == last then
			return
		end
		last = angle
		holder.Visible = angle < 360
		gradients[1].Rotation = math.clamp(angle, 0, 180)
		gradients[2].Rotation = math.clamp(angle, 180, 360)
	end, corners
end

-- Thanh đo có lớp trễ sáng phía sau: phần vừa mất tụt từ từ. set nhận tỉ lệ 0..1.
export type Meter = { root: Frame, fill: Frame, lag: Frame, text: TextLabel, set: (ratio: number) -> () }
function UiKit.meter(parent: Instance, color: Color3, textSize: number): Meter
	local root = UiKit.frame(parent, UDim2.new(), UDim2.new(), C.Ink, 4)
	root.BackgroundTransparency = 0.25
	UiKit.stroke(root, C.Ink, 1).Transparency = 0.2
	local function layer(tint: Color3, z: number): Frame
		local bar = UiKit.frame(root, UDim2.new(1, -4, 1, -4), UDim2.fromOffset(2, 2), tint, 3)
		bar.ZIndex = z
		return bar
	end
	local lag, fill = layer(color:Lerp(Color3.new(1, 1, 1), 0.62), 1), layer(color, 2)
	gradient(fill, shade(1, 0.62))
	local text = UiKit.label(root, "", textSize, C.Text, UDim2.fromScale(1, 1), UDim2.new())
	text.ZIndex = 5
	text.TextWrapped = false
	UiKit.outline(text, 1.5)
	local shown = -1 -- lần đầu: cả hai lớp vào thẳng chỗ
	local function apply(ratio: number)
		local clamped = math.clamp(ratio, 0, 1)
		if clamped ~= shown then
			local grew = clamped > shown
			shown = clamped
			fill.Size = UDim2.new(clamped, -4 * clamped, 1, -4)
			if grew then
				lag.Size = fill.Size
			end
		end
	end
	return { root = root, fill = fill, lag = lag, text = text, set = apply }
end

-- Đưa lớp trễ lại gần giá trị thật; trả về true nếu còn đang chạy
function UiKit.meterStep(meter: Meter, dt: number, ratio: number): boolean
	local lagRatio = meter.lag.Size.X.Scale
	if lagRatio > ratio + 0.002 then
		local nextRatio = math.max(ratio, lagRatio - dt * 0.45)
		meter.lag.Size = UDim2.new(nextRatio, -4 * nextRatio, 1, -4)
		return true
	end
	return false
end

-- Mặt trống Đông Sơn vẽ mảnh, mờ, sau tiêu đề
function UiKit.drum(parent: Instance, position: UDim2, diameter: number, transparency: number): ImageLabel
	local drum = UiKit.icon(parent, "Drum", diameter, position, Vector2.new(0.5, 0.5))
	drum.Name = "DongSon"
	drum.ImageColor3 = C.Bronze
	drum.ImageTransparency = transparency
	return drum
end

-- Icon pixel 32x32 (Ui/IconData); nét nhất ở cỡ 32, 48, 64, 96
function UiKit.icon(parent: Instance, name: Icon, pixels: number, position: UDim2, anchor: Vector2?): ImageLabel
	local label = Instance.new("ImageLabel")
	label.Name = "Hinh"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromOffset(pixels, pixels)
	label.Position = position
	label.AnchorPoint = anchor or Vector2.zero
	Icons.set(label, name)
	label.Parent = parent
	return label
end

-- Trứng của một hệ, vuông theo cạnh ngắn, treo ở giữa mép trên
function UiKit.egg(parent: Instance, element: string, size: UDim2, position: UDim2)
	local egg = UiKit.icon(parent, "Egg" .. element, 0, position, Vector2.new(0.5, 0))
	egg.Size = size
	egg.ScaleType = Enum.ScaleType.Fit
end

-- Icon lấp đầy khung vuông `parent`
function UiKit.iconFill(parent: Instance, name: Icon, inset: number): ImageLabel
	local label = UiKit.icon(parent, name, 0, UDim2.fromOffset(inset, inset))
	label.Size = UDim2.new(1, -2 * inset, 1, -2 * inset)
	return label
end

return UiKit
