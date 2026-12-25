--!strict
-- DragonCard: thẻ rồng: mặt rồng pixel của từng loài, khung theo độ hiếm. Nhẹ hơn nhiều so với dựng 20 model 3D.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Species = require(ReplicatedStorage.DBB.Species)
local Palette = require(script.Parent.Palette)
local UiKit = require(script.Parent.UiKit)

local DragonCard = {}

local C = Palette.Ui

local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromHex("FF7A8A")),
	ColorSequenceKeypoint.new(0.25, Color3.fromHex("FFC23D")),
	ColorSequenceKeypoint.new(0.5, Color3.fromHex("7BE08A")),
	ColorSequenceKeypoint.new(0.75, Color3.fromHex("5BB8FF")),
	ColorSequenceKeypoint.new(1, Color3.fromHex("C58BFF")),
})

-- Tô màu độ hiếm; Thần thoại là cầu vồng nên cần UIGradient. Dùng được cho cả Frame lẫn UIStroke.
function DragonCard.paint(target: Instance, rarity: string)
	local old = target:FindFirstChildOfClass("UIGradient")
	if old then
		old:Destroy()
	end
	local color = if rarity == "Mythic" then Color3.new(1, 1, 1) else (if Palette.safe() then Palette.SafeRarity else Species.rarityColor)[rarity] or Color3.new(1, 1, 1)
	if target:IsA("UIStroke") then
		target.Color = color
	elseif target:IsA("GuiObject") then
		target.BackgroundColor3 = color
	end
	if rarity == "Mythic" then
		local gradient = Instance.new("UIGradient")
		gradient.Color = RAINBOW
		gradient.Rotation = 35
		gradient.Parent = target
	end
end

-- Chữ mang màu độ hiếm (Thần thoại lấy màu hồng của nó, chữ không tô cầu vồng cho dễ đọc)
function DragonCard.paintText(label: TextLabel, rarity: string)
	label.TextColor3 = (if Palette.safe() then C.Text else Species.rarityColor[rarity]) or C.Text
end

-- Mặt rồng của một loài. known = false thì chỉ còn bóng đen để tò mò.
function DragonCard.face(parent: Instance, species: string, known: boolean, pixels: number, position: UDim2): ImageLabel
	local image = UiKit.icon(parent, species, pixels, position, Vector2.new(0.5, 0.5))
	image.Name = "MatRong"
	UiKit.corner(image, 4)
	local info = Species.get(species)
	if known and info and Palette.safe() then -- mặt rồng chỉ khác nhau ở màu: đeo thêm biểu tượng hệ
		local badge = UiKit.icon(image, info.element, 0, UDim2.fromScale(0, 1), Vector2.new(0, 1))
		badge.Name = "He"
		badge.Size = UDim2.fromScale(0.4, 0.4)
	end
	if not known then
		image.ImageColor3 = Color3.fromRGB(26, 34, 38)
		UiKit.outline(UiKit.title(image, "?", math.floor(pixels * 0.6), C.Dim, UDim2.fromScale(1, 1), UDim2.new()), 2)
	end
	return image
end

-- Dãy chấm đếm độ hiếm, để ai khó phân biệt màu vẫn đọc được
function DragonCard.pips(parent: Instance, rarity: string, size: number, position: UDim2)
	local rank = Species.rank(rarity)
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.AnchorPoint = Vector2.new(0.5, 0.5)
	row.Size = UDim2.fromOffset(rank * (size + 3), size)
	row.Position = position
	row.Parent = parent
	for i = 1, rank do
		local pip = UiKit.frame(row, UDim2.fromOffset(size, size), UDim2.fromOffset((i - 1) * (size + 3) + 1, 0), C.Gold, 1)
		pip.Rotation = 45
		UiKit.stroke(pip, C.Ink, 1.5)
	end
end

export type Options = { species: string, known: boolean, caption: string, corner: string?, locked: boolean?, order: number? }

-- Thẻ tự co theo ô lưới: hình vuông chiếm hết bề ngang, tên nằm dưới
function DragonCard.new(parent: Instance, options: Options): TextButton
	local info = Species.get(options.species) :: Species.Info
	local card = Instance.new("TextButton")
	card.Name = options.species
	card.Text = ""
	card.AutoButtonColor = false
	card.BackgroundColor3 = C.Row
	card.BorderSizePixel = 0
	card.LayoutOrder = options.order or 0
	card.Parent = parent
	UiKit.corner(card, UiKit.RADIUS)
	local stroke = UiKit.stroke(card, C.Line, if options.known then 2 else 1)
	DragonCard.paint(stroke, info.rarity)
	stroke.Transparency = if options.known then 0 else 0.6
	UiKit.feedback(card)
	local image = DragonCard.face(card, options.species, options.known, 0, UDim2.new(0.5, 0, 0, 4))
	image.AnchorPoint = Vector2.new(0.5, 0)
	image.Size = UDim2.new(1, -8, 1, -8)
	image.SizeConstraint = Enum.SizeConstraint.RelativeXX
	DragonCard.pips(card, info.rarity, 8, UDim2.new(0.5, 0, 1, -30))
	local caption = UiKit.label(card, options.caption, 16, if options.known then C.Text else C.Dim, UDim2.new(1, -4, 0, 22), UDim2.new(0, 2, 1, -23))
	caption.TextTruncate = Enum.TextTruncate.AtEnd
	caption.TextWrapped = false
	if options.corner then
		local tag = UiKit.title(card, options.corner, 17, C.Ink, UDim2.fromOffset(28, 20), UDim2.fromOffset(4, 4))
		tag.BackgroundTransparency = 0
		tag.BackgroundColor3 = C.Gold
		UiKit.corner(tag, 3)
	end
	if options.locked then
		UiKit.icon(card, "Lock", 24, UDim2.new(1, -26, 0, 3))
	end
	return card
end

return DragonCard
