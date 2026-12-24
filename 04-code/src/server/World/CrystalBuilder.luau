--!strict
-- CrystalBuilder: dựng một cụm châu ngọc và đổi hình theo mức nứt.
local CollectionService = game:GetService("CollectionService")

local CrystalBuilder = {}

export type Visual = {
	model: Model,
	pearl: BasePart,
	shards: { { BasePart } }, -- mỗi mảnh gồm thân và chóp vát
	cracks: { BasePart },
	pearlColors: { Color3 }, -- nguyên vẹn, nứt nhẹ, sắp vỡ
}

type Style = { pearl: { Color3 }, shard: { Color3 }, crack: Color3, base: Color3, rim: Color3, size: number }
-- Vùng 1: ngọc tím hồng nhỏ. Vùng 2: hàn ngọc xanh lớn hơn, cứng hơn thì trông cũng phải quý hơn.
local STYLES: { Style } = {
	{
		pearl = { Color3.fromRGB(196, 170, 255), Color3.fromRGB(176, 146, 240), Color3.fromRGB(150, 118, 214) },
		shard = { Color3.fromRGB(140, 118, 255), Color3.fromRGB(255, 140, 208), Color3.fromRGB(122, 160, 255) },
		crack = Color3.fromRGB(58, 34, 92),
		base = Color3.fromRGB(122, 92, 74),
		rim = Color3.fromRGB(243, 206, 140),
		size = 1,
	},
	{
		pearl = { Color3.fromRGB(150, 255, 222), Color3.fromRGB(104, 226, 196), Color3.fromRGB(70, 184, 168) },
		shard = { Color3.fromRGB(70, 214, 196), Color3.fromRGB(170, 250, 226), Color3.fromRGB(110, 150, 250) },
		crack = Color3.fromRGB(14, 70, 84),
		base = Color3.fromRGB(70, 88, 128),
		rim = Color3.fromRGB(170, 236, 216),
		size = 1.22,
	},
}
local CENTER_HEIGHT = 3

local function makePart(model: Model, name: string, shape: Enum.PartType, size: Vector3, cf: CFrame, color: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanTouch = false
	p.Parent = model
	return p
end

function CrystalBuilder.build(id: string, at: Vector3, parent: Instance, zone: number?): Visual
	local style = STYLES[math.clamp(zone or 1, 1, #STYLES)]
	local k = style.size
	local PEARL_COLORS, SHARD_COLORS = style.pearl, style.shard
	local model = Instance.new("Model")
	model.Name = id
	local flat = CFrame.Angles(0, 0, math.pi / 2)
	makePart(model, "De", Enum.PartType.Cylinder, Vector3.new(0.7, 7, 7), CFrame.new(at + Vector3.new(0, 0.35, 0)) * flat, style.base)
	makePart(model, "Vien", Enum.PartType.Cylinder, Vector3.new(0.3, 5.6, 5.6), CFrame.new(at + Vector3.new(0, 0.85, 0)) * flat, style.rim)

	local center = CFrame.new(at + Vector3.new(0, CENTER_HEIGHT, 0))
	local pearl = makePart(model, "Ngoc", Enum.PartType.Ball, Vector3.one * 3.2 * k, center, PEARL_COLORS[1])
	pearl.Reflectance = 0.08

	local shards: { { BasePart } } = {}
	for i = 1, 6 do
		local a = (i - 0.5) / 6 * math.pi * 2 -- chừa khe để nhìn thấy viên ngọc từ phía trước
		local length = (if i % 2 == 0 then 5 else 3.6) * k
		local cf = CFrame.new(at + Vector3.new(math.sin(a) * 1.8 * k, 0.6, math.cos(a) * 1.8 * k))
			* CFrame.Angles(0, a, 0)
			* CFrame.Angles(0.42, 0, 0)
			* CFrame.new(0, length / 2, 0)
			* CFrame.Angles(0, math.pi / 4, 0)
		local color = SHARD_COLORS[i % 3 + 1]
		shards[i] = {
			makePart(model, "Manh", Enum.PartType.Block, Vector3.new(0.95, length, 0.95), cf, color),
			makePart(model, "Chop", Enum.PartType.Wedge, Vector3.new(0.95, 1, 0.95), cf * CFrame.new(0, length / 2 + 0.5, 0), color:Lerp(Color3.new(1, 1, 1), 0.25)),
		}
	end

	-- Vết nứt: đĩa sẫm rất mỏng xuyên qua viên ngọc, nhìn như đường nứt chạy quanh
	local cracks: { BasePart } = {}
	for i, tilt in { Vector3.new(0.5, 0.3, 0.2), Vector3.new(-0.6, 1.4, 0.7), Vector3.new(0.2, 2.4, -0.8) } do
		local crack = makePart(
			model,
			"Nut",
			Enum.PartType.Cylinder,
			Vector3.new(0.12, 3.27 * k, 3.27 * k),
			center * CFrame.Angles(tilt.X, tilt.Y, tilt.Z),
			style.crack
		)
		crack.CanCollide = false
		crack.CanQuery = false
		crack.CastShadow = false
		crack.Transparency = 1
		cracks[i] = crack
	end

	model.PrimaryPart = pearl
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	model:SetAttribute("CrystalId", id)
	model:SetAttribute("Styled", true)
	CollectionService:AddTag(model, "DBBCrystal")
	model.Parent = parent
	return { model = model, pearl = pearl, shards = shards, cracks = cracks, pearlColors = PEARL_COLORS }
end

-- stage 0 = nguyên vẹn, 1 = nứt nhẹ, 2 = sắp vỡ, 3 = đã vỡ
function CrystalBuilder.setStage(visual: Visual, stage: number)
	local broken = stage >= 3
	visual.pearl.Transparency = if broken then 1 else 0
	visual.pearl.CanCollide = not broken
	visual.pearl.Color = visual.pearlColors[math.min(stage, 2) + 1]
	for i, shard in visual.shards do
		local hidden = broken or (stage >= 1 and i == 1) or (stage >= 2 and (i == 4 or i == 5))
		for _, piece in shard do
			piece.Transparency = if hidden then 1 else 0
			piece.CanCollide = not hidden
		end
	end
	for i, crack in visual.cracks do
		local visible = not broken and ((stage == 1 and i == 1) or stage == 2)
		crack.Transparency = if visible then 0 else 1
	end
end

return CrystalBuilder
