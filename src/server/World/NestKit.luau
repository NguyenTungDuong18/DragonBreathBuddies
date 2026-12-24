--!strict
-- NestKit: 16 tổ rồng. Mỗi tổ là một sân tròn trên nước: cổng tên, nhà mái cong có ổ rơm, bệ trứng sen, hai cờ hệ.
-- Hệ tọa độ riêng của tổ: +Z là cửa (quay ra lối đi), -Z là nhà.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local WorldLayout = require(ReplicatedStorage.DBB.WorldLayout)
local PartKit = require(ServerScriptService.DBB.World.PartKit)

local NestKit = {}

local C = PartKit.COLOR
local part, disc, post, decor, solid, glow = PartKit.part, PartKit.disc, PartKit.post, PartKit.decor, PartKit.solid, PartKit.glow

type Built = { model: Model, cloths: { BasePart }, tips: { BasePart }, names: { TextLabel }, lamps: { BasePart } }
local built: { [number]: Built } = {}

-- Màu cờ từng hệ: nền, tua; tổ trống thì cờ vải mộc
local BANNER: { [string]: { Color3 } } = {
	Fire = { Color3.fromRGB(217, 58, 43), Color3.fromRGB(255, 194, 61) },
	Ice = { Color3.fromRGB(111, 200, 242), Color3.fromRGB(247, 254, 255) },
	Storm = { Color3.fromRGB(91, 59, 176), Color3.fromRGB(255, 228, 92) },
	Wind = { Color3.fromRGB(30, 156, 148), Color3.fromRGB(169, 245, 220) },
}
local EMPTY = { Color3.fromRGB(214, 200, 176), Color3.fromRGB(178, 160, 136) }

-- Chỗ chủ tổ đứng nhìn bệ trứng: bệ cách đúng 6 stud phía trước
NestKit.STAND = Vector3.new(3, 0.1, 4)
NestKit.PEDESTAL = Vector3.new(9, 0, 4)

function NestKit.frame(nest: WorldLayout.Nest): CFrame
	return CFrame.new(nest.x, nest.y, nest.z) * CFrame.Angles(0, nest.yaw, 0)
end

local function buildNest(parent: Instance, nest: WorldLayout.Nest): CFrame
	local model = Instance.new("Model")
	model.Name = "To" .. nest.index
	model:SetAttribute("NestIndex", nest.index)
	local at = NestKit.frame(nest)
	local center = at.Position
	disc(model, "DaKe", nest.radius + 0.8, nest.y - 0.7, 10, C.StoneDark, center)
	disc(model, "San", nest.radius, nest.y, 6, C.Stone, center)
	disc(model, "Co", nest.radius - 1.6, nest.y + 0.05, 1, if nest.outer then C.GrassDark else C.Grass, center)
	disc(model, "SanGiua", 8, nest.y + 0.1, 1, C.Brick, (at * CFrame.new(0, 0, 3)).Position)
	-- Nhà mái cong ở phía sau, phần sân trước để trống cho rồng dài 33 stud đáp ngang
	part(model, "NenNha", Vector3.new(16, 1, 9), at * CFrame.new(0, 0.3, -9.5), C.Stone)
	part(model, "SanNha", Vector3.new(15, 0.2, 8), at * CFrame.new(0, 0.85, -9.5), C.Wood)
	for _, x in { -1, 1 } do
		for _, z in { -13, -6 } do
			post(model, "Cot", 0.6, 8.4, at * CFrame.new(x * 6.8, 0.8, z), C.Lacquer)
		end
	end
	part(model, "XaTruoc", Vector3.new(15, 1, 0.8), at * CFrame.new(0, 8.9, -6), C.LacquerDark)
	part(model, "XaSau", Vector3.new(15, 1, 0.8), at * CFrame.new(0, 8.9, -13), C.LacquerDark)
	solid(part(model, "Mai", Vector3.new(19, 4, 11), at * CFrame.new(0, 11.4, -9.5), C.Brick))
	-- Ổ rơm trải lụa (client đặt mesh ổ rơm lên trên)
	disc(model, "O", 4, nest.y + 1.5, 0.8, C.Straw, (at * CFrame.new(0, 0, -9.5)).Position)
	-- Bệ trứng
	local foot = at * CFrame.new(NestKit.PEDESTAL)
	post(model, "BeTrung", 1.3, 1.9, foot, C.StoneMid)
	disc(model, "DaiSen", 1.9, nest.y + 2.3, 0.6, Color3.fromRGB(255, 176, 196), foot.Position)
	-- Cổng tên
	for _, x in { -5.4, 5.4 } do
		post(model, "CotCong", 0.5, 9, at * CFrame.new(x, 0, 15.6), C.WoodDark)
	end
	part(model, "XaCong", Vector3.new(13, 0.7, 0.9), at * CFrame.new(0, 9, 15.6), C.Lacquer)
	local board = part(model, "BangTen", Vector3.new(9, 2.2, 0.5), at * CFrame.new(0, 7.3, 15.6), C.Cream)
	board.CanCollide = false
	local names = { PartKit.text(board, Enum.NormalId.Back, "", C.LacquerDark, C.Cream), PartKit.text(board, Enum.NormalId.Front, "", C.LacquerDark, C.Cream) }
	-- Hai lá cờ hệ và hai đèn cột nhà
	local cloths: { BasePart }, tips: { BasePart }, lamps: { BasePart } = {}, {}, {}
	for _, x in { -1, 1 } do
		local pole = at * CFrame.new(x * 13.6, 0, -8)
		post(model, "CotCo", 0.35, 17, pole, C.WoodDark)
		local cloth = decor(part(model, "LuaHe", Vector3.new(3.6, 10, 0.25), pole * CFrame.new(-x * 2.1, 11, 0), EMPTY[1]))
		local tip = decor(part(model, "TuaHe", Vector3.new(3.6, 1.2, 0.35), pole * CFrame.new(-x * 2.1, 5.6, 0), EMPTY[2]))
		table.insert(cloths, cloth)
		table.insert(tips, tip)
		local lamp = glow(decor(PartKit.ball(model, "DenTo", 1.5, (at * CFrame.new(x * 6.8, 7.2, -5)).Position, C.Glow)))
		table.insert(lamps, lamp)
	end
	model.Parent = parent
	built[nest.index] = { model = model, cloths = cloths, tips = tips, names = names, lamps = lamps }
	NestKit.setOwner(nest.index, nil, nil)
	return at * CFrame.new(NestKit.STAND) * CFrame.Angles(0, -math.pi / 2, 0) -- nhìn về +X của tổ: bệ trứng
end

-- Lối đi ván gỗ cong nối các tổ, và cầu son kiểu Thê Húc từ quảng trường
local function buildWalks(parent: Instance)
	local walk = WorldLayout.NestWalk
	local model = Instance.new("Model")
	model.Name = "CauTo"
	for _, side in { -1, 1 } do
		local count = 25
		local span = math.rad(walk.toDeg - walk.fromDeg) / count
		local length = 2 * (walk.radius + walk.width / 2) * math.tan(span / 2) + 0.15
		for i = 1, count do
			local a = (math.rad(walk.fromDeg) + (i - 0.5) * span) * side
			local at = CFrame.new(math.sin(a) * walk.radius, walk.y, -math.cos(a) * walk.radius) * CFrame.Angles(0, -a, 0)
			part(model, "Van", Vector3.new(length, 0.7, walk.width), at * CFrame.new(0, -0.35, 0), if i % 2 == 0 then C.Wood else C.WoodLight)
			if i % 2 == 1 then
				for _, z in { -1, 1 } do
					post(model, "Coc", 0.45, 8, at * CFrame.new(length / 2 * -side, -7, z * (walk.width / 2 - 0.3)), C.WoodDark)
				end
			end
		end
		-- Cầu son cong nhẹ
		local a = math.rad(walk.bridgeDeg) * side
		local out = CFrame.Angles(0, -a, 0) -- -Z cục bộ hướng ra ngoài
		local from, to = walk.bridgeFrom, walk.radius - walk.width / 2
		local n = 14
		local step = (to - from) / n
		local function height(t: number): number
			return -0.3 + 0.9 * t + 6.4 * 4 * t * (1 - t)
		end
		for i = 1, n do
			local t0, t1 = (i - 1) / n, i / n
			local p0 = out * Vector3.new(0, height(t0), -(from + (i - 1) * step))
			local p1 = out * Vector3.new(0, height(t1), -(from + i * step))
			local at = CFrame.lookAt(p0:Lerp(p1, 0.5), p1)
			local long = (p1 - p0).Magnitude + 0.2
			part(model, "MatCau", Vector3.new(9, 0.7, long), at * CFrame.new(0, -0.35, 0), if i % 2 == 0 then C.WoodLight else C.Wood)
			for _, x in { -4.4, 4.4 } do
				part(model, "TayVin", Vector3.new(0.6, 0.6, long), at * CFrame.new(x, 3, 0), C.Lacquer)
				part(model, "Gong", Vector3.new(0.35, 0.4, long), at * CFrame.new(x, 1.5, 0), C.LacquerDark)
				part(model, "CotVin", Vector3.new(0.8, 3.9, 0.8), CFrame.new((at * CFrame.new(x, 1.5, 0)).Position) * out, C.Lacquer)
			end
		end
	end
	-- Bậc nối từ lối đi vào từng tổ
	for _, nest in WorldLayout.Nests do
		local at = NestKit.frame(nest)
		local gap = 25 - nest.radius - walk.width / 2 -- từ mép sân tới mép ván
		local rise = nest.y - walk.y
		local n = if rise > 1 then 3 else 1
		for i = 1, n do
			local t = (i - 0.5) / n
			local y = -rise * t + (if n == 1 then 0.02 else 0.3)
			part(model, "BacTo", Vector3.new(8, 1.2, (gap + 1.4) / n + 0.1), at * CFrame.new(0, y - 0.6, nest.radius - 0.8 + (gap + 1.4) * t), if i % 2 == 0 then C.StoneMid else C.Stone)
		end
	end
	model.Parent = parent
end

-- Dựng cả 16 tổ, trả về chỗ đứng của từng chủ tổ
function NestKit.build(parent: Instance): { CFrame }
	local folder = Instance.new("Folder")
	folder.Name = "ToRong"
	local poses: { CFrame } = {}
	for i, nest in WorldLayout.Nests do
		poses[i] = buildNest(folder, nest)
	end
	buildWalks(folder)
	folder.Parent = parent
	return poses
end

-- name = nil: tổ trống. element đổi màu cờ, tua, đèn; client đọc attribute "Element" để đặt huy hiệu.
function NestKit.setOwner(index: number, name: string?, element: string?)
	local nest = built[index]
	if not nest then
		return
	end
	local palette = if name and element then BANNER[element] or EMPTY else EMPTY
	for _, cloth in nest.cloths do
		cloth.Color = palette[1]
	end
	for _, tip in nest.tips do
		tip.Color = palette[2]
	end
	for _, lamp in nest.lamps do
		lamp.Color = if name and element and BANNER[element] then palette[2]:Lerp(palette[1], 0.25) else C.Glow
	end
	for _, label in nest.names do
		label.Text = if name then "Tổ của " .. name else "Tổ trống " .. index
	end
	nest.model:SetAttribute("Owner", name)
	nest.model:SetAttribute("Element", if name then element else nil)
end

return NestKit
