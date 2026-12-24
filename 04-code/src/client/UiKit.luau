--!strict
-- UiKit: các mảnh ghép giao diện dùng lại: khung bo tròn, chữ, nút, biểu tượng vẽ bằng Frame.
local Palette = require(script.Parent.Palette)

local UiKit = {}

local FONT = Font.fromEnum(Enum.Font.Nunito) -- Nunito có đủ dấu tiếng Việt
FONT.Weight = Enum.FontWeight.ExtraBold

export type Icon = "Fire" | "Ice" | "Storm" | "Wind" | "Gold" | "Heart" | "Egg" | "Dragon" | "Book" | "Nest" | "Gear" | "Lock"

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

local function styleText(label: TextLabel | TextButton, text: string, size: number, color: Color3)
	label.FontFace = FONT
	label.Text = text
	label.TextSize = size
	label.TextColor3 = color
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
	UiKit.stroke(button, Palette.Brown, 3)
	return button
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
	elseif name == "Gear" then
		for i = 0, 3 do
			bar(box, 0.5, 0.5, 0.9, 0.2, Palette.Brown, i * 45)
		end
		bar(box, 0.5, 0.5, 0.64, 0.64, Palette.Brown)
		bar(box, 0.5, 0.5, 0.28, 0.28, Palette.Cream)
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
