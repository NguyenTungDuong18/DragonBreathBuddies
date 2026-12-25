--!strict
-- DragonCard: thẻ rồng vẽ bằng Frame: mặt rồng theo hệ, khung theo độ hiếm. Nhẹ hơn nhiều so với dựng 20 model 3D.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Species = require(ReplicatedStorage.DBB.Species)
local Palette = require(script.Parent.Palette)
local UiKit = require(script.Parent.UiKit)

local DragonCard = {}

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

-- Mặt rồng bé. known = false thì chỉ còn bóng đen để tò mò.
function DragonCard.face(parent: Instance, element: string, rarity: string, known: boolean, pixels: number, position: UDim2): Frame
	local box = Instance.new("Frame")
	box.Name = "MatRong"
	box.Size = UDim2.fromOffset(pixels, pixels)
	box.Position = position
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.BackgroundTransparency = 1
	box.Parent = parent
	local colors = Palette.of(element)
	local shadow = Color3.fromHex("8A6A55")
	local function tint(color: Color3): Color3
		return if known then color else shadow
	end
	local rank = Species.rank(rarity)
	-- Bờm: càng hiếm càng xòe rộng
	for i = -2, 2 do
		UiKit.drop(box, 0.3 + rank * 0.025, 0.26 + math.abs(i) * 0.05, tint(colors.dark))
		local petal = box:GetChildren()[#box:GetChildren()] :: Frame
		petal.Position = UDim2.fromScale(0.5 + i * (0.13 + rank * 0.012), 0.27 + math.abs(i) * 0.06)
		petal.Rotation = 45 + i * 22
	end
	local horn = tint(if rank >= 4 then Palette.Gold else colors.core)
	UiKit.bar(box, 0.3, 0.26, 0.1, 0.3 + rank * 0.03, horn, -26)
	UiKit.bar(box, 0.7, 0.26, 0.1, 0.3 + rank * 0.03, horn, 26)
	UiKit.bar(box, 0.5, 0.58, 0.72, 0.6, tint(colors.mid))
	UiKit.bar(box, 0.5, 0.74, 0.46, 0.27, tint(colors.light))
	if known then
		for _, side in { -1, 1 } do
			UiKit.bar(box, 0.5 + side * 0.17, 0.53, 0.14, 0.2, colors.ink)
			UiKit.bar(box, 0.5 + side * 0.17 - 0.02, 0.48, 0.05, 0.07, Color3.new(1, 1, 1))
			UiKit.bar(box, 0.5 + side * 0.07, 0.7, 0.04, 0.05, colors.ink)
		end
		if Palette.safe() then -- khuôn mặt chỉ khác nhau ở màu: đeo thêm biểu tượng hệ
			local badge = UiKit.frame(box, UDim2.fromScale(0.44, 0.44), UDim2.fromScale(0.2, 0.84), Palette.Cream, -1)
			badge.Name = "He"
			badge.AnchorPoint = Vector2.new(0.5, 0.5)
			UiKit.stroke(badge, Palette.Brown, 1.5)
			UiKit.icon(badge, element :: UiKit.Icon, pixels * 0.34, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
		end
	else
		UiKit.label(box, "?", math.floor(pixels * 0.42), Palette.Cream, UDim2.fromScale(1, 0.6), UDim2.fromScale(0, 0.28))
	end
	return box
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
		local pip = UiKit.frame(row, UDim2.fromOffset(size, size), UDim2.fromOffset((i - 1) * (size + 3) + 1, 0), Palette.Gold, 2)
		pip.Rotation = 45
		UiKit.stroke(pip, Palette.Brown, 1)
	end
end

export type Options = { species: string, known: boolean, caption: string, corner: string?, locked: boolean?, order: number? }

function DragonCard.new(parent: Instance, options: Options): TextButton
	local info = Species.get(options.species) :: Species.Info
	local card = Instance.new("TextButton")
	card.Name = options.species
	card.Text = ""
	card.BackgroundColor3 = if options.known then Palette.of(info.element).core else Palette.Sand
	card.BorderSizePixel = 0
	card.LayoutOrder = options.order or 0
	card.Parent = parent
	UiKit.corner(card, 14)
	DragonCard.paint(UiKit.stroke(card, Color3.new(1, 1, 1), 4), info.rarity)
	DragonCard.face(card, info.element, info.rarity, options.known, 60, UDim2.new(0.5, 0, 0, 36))
	DragonCard.pips(card, info.rarity, 8, UDim2.new(0.5, 0, 0, 72))
	local caption = UiKit.label(card, options.caption, 16, Palette.Brown, UDim2.new(1, -4, 1, -78), UDim2.fromOffset(2, 78))
	caption.TextTruncate = Enum.TextTruncate.AtEnd
	caption.TextWrapped = false
	if options.corner then
		local tag = UiKit.frame(card, UDim2.fromOffset(34, 22), UDim2.fromOffset(3, 3), Palette.Brown, 8)
		UiKit.label(tag, options.corner, 16, Palette.Cream, UDim2.fromScale(1, 1), UDim2.new())
	end
	if options.locked then
		UiKit.icon(card, "Lock", 22, UDim2.new(1, -25, 0, 3))
	end
	return card
end

return DragonCard
