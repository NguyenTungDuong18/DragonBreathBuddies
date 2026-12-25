--!strict
-- UiKit: các mảnh ghép giao diện dùng lại: khung bo tròn, chữ, nút, biểu tượng vẽ bằng Frame.
local Assign = require(script.Parent.Ui.Assign)
local Palette = require(script.Parent.Palette)
local Prefs = require(script.Parent.Ui.Prefs)

local UiKit = {}

UiKit.set = Assign.set
UiKit.MIN_BUTTON = 48

local FONT = Font.fromEnum(Enum.Font.Nunito) -- Nunito có đủ dấu tiếng Việt
FONT.Weight = Enum.FontWeight.ExtraBold

export type Icon = "Fire" | "Ice" | "Storm" | "Wind" | "Gold" | "Heart" | "Egg" | "Dragon" | "Book" | "Nest" | "Gear" | "Lock" | "Map" | "Shield" | "Check" | "Flask"

function UiKit.corner(parent: Instance, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = if radius < 0 then UDim.new(1, 0) else UDim.new(0, radius)
	corner.Parent = parent
end

function UiKit.stroke(parent: Instance, color: Color3, thickness: number): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = parent
	return stroke
end

-- radius < 0 nghĩa là bo tròn hoàn toàn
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
	label.FontFace = FONT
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

function UiKit.button(parent: Instance, text: string, textSize: number, size: UDim2, position: UDim2, color: Color3, textColor: Color3): TextButton
	local button = Instance.new("TextButton")
	button.Size = size
	button.Position = position
	button.BackgroundColor3 = color
	button.BorderSizePixel = 0
	button.AutoButtonColor = true
	styleText(button, text, textSize, textColor)
	button.Parent = parent
	UiKit.corner(button, 16)
	UiKit.stroke(button, Palette.Brown, 2)
	UiKit.pressFeedback(button)
	return button
end

-- Nút tắt: mờ đi và không bấm được
function UiKit.enable(button: TextButton, on: boolean)
	button.Active = on
	button.AutoButtonColor = on
	button.TextTransparency = if on then 0 else 0.55
	button.BackgroundTransparency = if on then 0 else 0.5
end

-- Nút lún xuống ngay lúc chạm (dưới 0,1 giây), nhả ra là về cỡ cũ
function UiKit.pressFeedback(button: GuiButton)
	local scale = Instance.new("UIScale")
	scale.Name = "Lun"
	scale.Parent = button
	button.MouseButton1Down:Connect(function()
		scale.Scale = 0.93
	end)
	local function release()
		scale.Scale = 1
	end
	button.MouseButton1Up:Connect(release)
	button.MouseLeave:Connect(release)
end

-- Vòng tròn rỗng (viền), tâm tại `position` theo AnchorPoint 0.5
function UiKit.ring(parent: Instance, diameter: number, position: UDim2, color: Color3, thickness: number): Frame
	local ring = UiKit.frame(parent, UDim2.fromOffset(diameter, diameter), position, color, -1)
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.BackgroundTransparency = 1
	UiKit.stroke(ring, color, thickness)
	return ring
end

-- Vòng quay hồi chiêu: phủ tối phần chưa xong. Trả về hàm nhận tiến độ 0..1 (1 = xong, vòng tối biến mất).
-- Hai nửa vòng, mỗi nửa một UIGradient xoay quanh tâm; chỉ ghi khi bước góc đổi (2 độ).
function UiKit.radial(parent: GuiObject, color: Color3, transparency: number): (number) -> ()
	local gradients: { UIGradient } = {}
	local halves = { { x = 0.5, inner = -1 }, { x = 0, inner = 0 } } -- phải trước, trái sau
	local holder = Instance.new("Frame")
	holder.Name = "VongQuay"
	holder.Size = UDim2.fromScale(1, 1)
	holder.BackgroundTransparency = 1
	holder.Parent = parent
	for _, half in halves do
		local clip = Instance.new("Frame")
		clip.Size = UDim2.fromScale(0.5, 1)
		clip.Position = UDim2.fromScale(half.x, 0)
		clip.BackgroundTransparency = 1
		clip.ClipsDescendants = true
		clip.Parent = holder
		local disc = UiKit.frame(clip, UDim2.fromScale(2, 1), UDim2.fromScale(half.inner, 0), color, -1)
		disc.BackgroundTransparency = transparency
		local gradient = Instance.new("UIGradient")
		gradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.499, 1),
			NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(1, 0),
		})
		gradient.Parent = disc
		table.insert(gradients, gradient)
	end
	local last = -1
	return function(progress: number)
		local angle = math.round(math.clamp(progress, 0, 1) * 180) * 2
		if angle == last then
			return
		end
		last = angle
		holder.Visible = angle < 360
		gradients[1].Rotation = math.clamp(angle, 0, 180)
		gradients[2].Rotation = math.clamp(angle, 180, 360)
	end
end

-- Thanh đo có lớp trễ: phần mất đi tụt từ từ phía sau. Trả về hàm nhận tỉ lệ 0..1.
export type Meter = { root: Frame, fill: Frame, lag: Frame, set: (ratio: number) -> () }
function UiKit.meter(parent: Instance, size: UDim2, position: UDim2, color: Color3, lagColor: Color3?): Meter
	local root = UiKit.frame(parent, size, position, Palette.Brown, -1)
	local lag = UiKit.frame(root, UDim2.new(1, -4, 1, -4), UDim2.fromOffset(2, 2), lagColor or Palette.Cream, -1)
	local fill = UiKit.frame(root, UDim2.new(1, -4, 1, -4), UDim2.fromOffset(2, 2), color, -1)
	lag.ZIndex = 1
	fill.ZIndex = 2
	local shown = 1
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
	return { root = root, fill = fill, lag = lag, set = apply }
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

-- Hoa văn mặt trống Đông Sơn ở góc bảng: vài vòng đồng tâm mảnh và tia sao
function UiKit.drum(parent: Instance, position: UDim2, anchor: Vector2, diameter: number)
	local box = Instance.new("Frame")
	box.Name = "DongSon"
	box.BackgroundTransparency = 1
	box.Size = UDim2.fromOffset(diameter, diameter)
	box.Position = position
	box.AnchorPoint = anchor
	box.Active = false
	box.Parent = parent
	for i = 1, 3 do
		UiKit.ring(box, diameter * (1.0 - (i - 1) * 0.3), UDim2.fromScale(0.5, 0.5), Palette.Gold, if i == 2 then 2 else 1).BackgroundTransparency = 1
	end
	for i = 0, 3 do
		UiKit.bar(box, 0.5, 0.5, 0.9, 0.06, Palette.Gold, i * 45)
	end
	UiKit.bar(box, 0.5, 0.5, 0.2, 0.2, Palette.Gold)
end

-- Giọt nước: hình tròn có một góc nhọn quay lên trên
local function drop(parent: Instance, scale: number, y: number, color: Color3)
	local shape = Instance.new("Frame")
	shape.AnchorPoint = Vector2.new(0.5, 0.5)
	shape.Position = UDim2.fromScale(0.5, y)
	shape.Size = UDim2.fromScale(scale, scale)
	shape.BackgroundColor3 = color
	shape.BorderSizePixel = 0
	shape.Rotation = 45
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.TopLeftRadius = UDim.new(0, 0)
	corner.Parent = shape
	shape.Parent = parent
end

local function bar(parent: Instance, x: number, y: number, width: number, height: number, color: Color3, rotation: number?)
	local shape = UiKit.frame(parent, UDim2.fromScale(width, height), UDim2.fromScale(x, y), color, -1)
	shape.AnchorPoint = Vector2.new(0.5, 0.5)
	shape.Rotation = rotation or 0
end

UiKit.drop = drop
UiKit.bar = bar

-- Quả trứng lấp đầy khung: vỏ, viền dưới sẫm hơn và ba đốm
function UiKit.egg(parent: Instance, shell: Color3, shade: Color3, spot: Color3)
	bar(parent, 0.5, 0.55, 0.7, 0.86, shade)
	bar(parent, 0.5, 0.52, 0.64, 0.8, shell)
	bar(parent, 0.38, 0.4, 0.14, 0.14, spot)
	bar(parent, 0.6, 0.55, 0.18, 0.18, spot)
	bar(parent, 0.42, 0.72, 0.12, 0.12, spot)
end

function UiKit.icon(parent: Instance, name: Icon, pixels: number, position: UDim2, anchor: Vector2?): Frame
	local box = Instance.new("Frame")
	box.Size = UDim2.fromOffset(pixels, pixels)
	box.Position = position
	box.AnchorPoint = anchor or Vector2.zero
	box.BackgroundTransparency = 1
	box.Parent = parent
	local fire, wind = Palette.Elements.Fire, Palette.Elements.Wind
	if name == "Fire" then
		drop(box, 0.68, 0.56, fire.dark)
		drop(box, 0.5, 0.62, fire.mid)
		drop(box, 0.3, 0.7, fire.light)
	elseif name == "Wind" then
		bar(box, 0.46, 0.28, 0.6, 0.15, wind.dark)
		bar(box, 0.54, 0.5, 0.84, 0.15, wind.mid)
		bar(box, 0.4, 0.72, 0.52, 0.15, wind.dark)
	elseif name == "Ice" then
		-- Bông tuyết: ba thanh bắt chéo và tâm sáng
		local ice = Palette.Elements.Ice
		for i = 0, 2 do
			bar(box, 0.5, 0.5, 0.82, 0.15, if i == 1 then ice.mid else ice.dark, i * 60)
		end
		bar(box, 0.5, 0.5, 0.3, 0.3, ice.core)
	elseif name == "Storm" then
		-- Tia sét: ba thanh gấp khúc
		local storm = Palette.Elements.Storm
		bar(box, 0.52, 0.28, 0.2, 0.52, storm.dark, 28)
		bar(box, 0.5, 0.5, 0.5, 0.18, storm.mid, 0)
		bar(box, 0.48, 0.72, 0.2, 0.52, storm.dark, 28)
	elseif name == "Gold" then
		drop(box, 0.64, 0.56, Palette.Brown)
		drop(box, 0.5, 0.57, Palette.Gold)
		drop(box, 0.24, 0.6, fire.core)
	elseif name == "Egg" then
		UiKit.egg(box, Palette.Sand, Palette.Brown, Palette.Gold)
	elseif name == "Dragon" then
		drop(box, 0.5, 0.36, wind.dark)
		bar(box, 0.28, 0.3, 0.12, 0.4, Palette.Gold, -24)
		bar(box, 0.72, 0.3, 0.12, 0.4, Palette.Gold, 24)
		bar(box, 0.5, 0.6, 0.74, 0.62, wind.mid)
		bar(box, 0.5, 0.76, 0.46, 0.28, wind.core)
		bar(box, 0.34, 0.55, 0.13, 0.2, wind.ink)
		bar(box, 0.66, 0.55, 0.13, 0.2, wind.ink)
	elseif name == "Book" then
		UiKit.frame(box, UDim2.fromScale(0.42, 0.68), UDim2.fromScale(0.08, 0.16), fire.dark, 5)
		UiKit.frame(box, UDim2.fromScale(0.42, 0.68), UDim2.fromScale(0.5, 0.16), fire.mid, 5)
		bar(box, 0.29, 0.36, 0.24, 0.08, fire.core)
		bar(box, 0.29, 0.52, 0.24, 0.08, fire.core)
		bar(box, 0.71, 0.36, 0.24, 0.08, fire.core)
		bar(box, 0.71, 0.52, 0.24, 0.08, fire.core)
	elseif name == "Nest" then
		-- Mái cong và thân nhà
		bar(box, 0.31, 0.36, 0.56, 0.16, fire.dark, -34)
		bar(box, 0.69, 0.36, 0.56, 0.16, fire.dark, 34)
		UiKit.frame(box, UDim2.fromScale(0.56, 0.4), UDim2.fromScale(0.22, 0.46), Palette.Sand, 4)
		UiKit.frame(box, UDim2.fromScale(0.2, 0.28), UDim2.fromScale(0.4, 0.58), Palette.Brown, 3)
	elseif name == "Flask" then
		-- Bình thử nghiệm: cổ, thân tròn, nước tím
		bar(box, 0.5, 0.12, 0.46, 0.12, Palette.Brown)
		bar(box, 0.5, 0.3, 0.26, 0.36, Palette.Brown)
		bar(box, 0.5, 0.66, 0.66, 0.6, Palette.Brown)
		bar(box, 0.5, 0.72, 0.46, 0.34, Palette.Elements.Storm.mid)
		bar(box, 0.4, 0.66, 0.12, 0.12, Palette.Cream)
	elseif name == "Gear" then
		for i = 0, 3 do
			bar(box, 0.5, 0.5, 0.9, 0.2, Palette.Brown, i * 45)
		end
		bar(box, 0.5, 0.5, 0.64, 0.64, Palette.Brown)
		bar(box, 0.5, 0.5, 0.28, 0.28, Palette.Cream)
	elseif name == "Map" then
		-- Tờ bản đồ gấp ba, đường đi và cọc đỏ
		for i = 0, 2 do
			UiKit.frame(box, UDim2.fromScale(0.3, 0.64), UDim2.fromScale(0.06 + i * 0.29, 0.18), if i == 1 then Palette.Elements.Wind.light else Palette.Elements.Wind.mid, 3)
		end
		bar(box, 0.34, 0.66, 0.34, 0.07, Palette.Brown, -30)
		bar(box, 0.62, 0.6, 0.3, 0.07, Palette.Brown, 25)
		drop(box, 0.3, 0.38, Palette.Heart)
	elseif name == "Shield" then
		-- Khiên: thân tròn đáy nhọn
		drop(box, 0.74, 0.5, Palette.Brown)
		drop(box, 0.58, 0.52, Palette.Gold)
		bar(box, 0.5, 0.46, 0.08, 0.5, Palette.Brown)
	elseif name == "Check" then
		bar(box, 0.34, 0.6, 0.3, 0.14, Palette.Elements.Wind.dark, 45)
		bar(box, 0.58, 0.5, 0.6, 0.14, Palette.Elements.Wind.dark, -50)
	elseif name == "Lock" then
		local ring = UiKit.frame(box, UDim2.fromScale(0.44, 0.5), UDim2.fromScale(0.28, 0.12), Palette.Cream, -1)
		ring.BackgroundTransparency = 1
		UiKit.stroke(ring, Palette.Brown, math.max(2, pixels * 0.1))
		UiKit.frame(box, UDim2.fromScale(0.68, 0.48), UDim2.fromScale(0.16, 0.42), Palette.Gold, 4)
	else
		-- Trái tim: hai thanh bo tròn bắt chéo
		bar(box, 0.38, 0.5, 0.36, 0.66, Palette.Heart, -45)
		bar(box, 0.62, 0.5, 0.36, 0.66, Palette.Heart, 45)
	end
	return box
end

return UiKit
