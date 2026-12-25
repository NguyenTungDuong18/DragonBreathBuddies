--!strict
-- NestKit: 16 chuồng rồng, mỗi chuồng một đảo nhỏ bán kính 40 (bố cục ở WorldLayout.NestPlan). Server chỉ dựng nền đứng được,
-- va chạm, biển tên, cờ; nhà, cổng, bệ... là mesh do client đặt (World/YardDress) theo attribute "Level".
-- Hệ tọa độ riêng của chuồng: gốc ở tâm đảo, +Z là phía cổng (quay ra cầu), -Z là lưng nhà.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local WorldLayout = require(ReplicatedStorage.DBB.WorldLayout)
local YardLayout = require(ReplicatedStorage.DBB.YardLayout)
local PartKit = require(ServerScriptService.DBB.World.PartKit)

local NestKit = {}

local C = PartKit.COLOR
local Plan = WorldLayout.NestPlan
local FLOOR = Plan.House.floorY
local part, disc, post, decor, solid, glow = PartKit.part, PartKit.disc, PartKit.post, PartKit.decor, PartKit.solid, PartKit.glow

type Built = {
	model: Model,
	frame: CFrame,
	level: number,
	zone: Model?, -- phần thay theo cấp
	light: PointLight,
	element: string?,
	cloths: { BasePart },
	tips: { BasePart },
	names: { TextLabel },
}
export type Spots = { nests: { CFrame }, pedestals: { CFrame }, gate: CFrame, board: CFrame, statues: { CFrame }, stand: CFrame, forge: CFrame, herb: CFrame }
local built: { [number]: Built } = {}

-- Màu cờ từng hệ: nền, tua; chuồng trống thì cờ vải mộc
local BANNER: { [string]: { Color3 } } = {
	Fire = { Color3.fromRGB(217, 58, 43), Color3.fromRGB(255, 194, 61) },
	Ice = { Color3.fromRGB(111, 200, 242), Color3.fromRGB(247, 254, 255) },
	Storm = { Color3.fromRGB(91, 59, 176), Color3.fromRGB(255, 228, 92) },
	Wind = { Color3.fromRGB(30, 156, 148), Color3.fromRGB(169, 245, 220) },
}
local EMPTY = { Color3.fromRGB(214, 200, 176), Color3.fromRGB(178, 160, 136) }
-- Vòng sáng quanh ổ ấp: đủ đậm để Neon không cháy trắng
local RING: { [string]: Color3 } = {
	Fire = Color3.fromRGB(214, 92, 34),
	Ice = Color3.fromRGB(70, 146, 196),
	Storm = Color3.fromRGB(122, 86, 204),
	Wind = Color3.fromRGB(48, 156, 128),
}

-- Chủ chuồng đứng trong nhà, nhìn ổ số 1 cách đúng 6 stud phía trước
NestKit.STAND = Vector3.new(Plan.Stand[1], FLOOR + 0.1, Plan.Stand[2])
NestKit.PEDESTAL = Vector3.new(Plan.Slots[1][1], FLOOR, Plan.Slots[1][2])

function NestKit.frame(nest: WorldLayout.Nest): CFrame
	return CFrame.new(nest.x, nest.y, nest.z) * CFrame.Angles(0, nest.yaw, 0)
end

-- Đứng tại v (x, z cục bộ), mặt trước (-Z của CFrame trả về) nhìn về (tx, tz)
local function looking(at: CFrame, v: { number }, y: number, tx: number, tz: number): CFrame
	return at * CFrame.lookAt(Vector3.new(v[1], y, v[2]), Vector3.new(tx, y, tz))
end

-- Vị trí từng món theo cấp hiện tại, cho ấp trứng, khoe rồng, huy hiệu (Mốc 8)
function NestKit.getSpots(index: number): Spots?
	local nest = built[index]
	if not nest then
		return nil
	end
	local at, row = nest.frame, Plan.Levels[nest.level]
	local nests: { CFrame }, pedestals: { CFrame }, statues: { CFrame } = {}, {}, {}
	for i = 1, row.slots do
		local v = Plan.Slots[i]
		nests[i] = at * CFrame.new(v[1], FLOOR + 1, v[2]) * CFrame.Angles(0, math.pi, 0)
	end
	for i = 1, row.pedestals do
		local a = math.rad(Plan.PedestalAngles[i])
		pedestals[i] = looking(at, { math.sin(a) * Plan.PedestalRing, math.cos(a) * Plan.PedestalRing }, Plan.PedestalHeight, 0, Plan.GateZ)
	end
	if row.statues then
		for i, v in Plan.Statues do
			statues[i] = looking(at, v, 2.6, 0, 20)
		end
	end
	return {
		nests = nests,
		pedestals = pedestals,
		gate = at * CFrame.new(0, 0, Plan.GateZ) * CFrame.Angles(0, math.pi, 0),
		board = looking(at, Plan.Wall, 5.6, 0, Plan.Wall[2]),
		statues = statues,
		stand = at * CFrame.new(NestKit.STAND),
		forge = looking(at, Plan.Forge, 0.5, 0, 4),
		herb = looking(at, Plan.Herb, 0.9, 0, 4),
	}
end

local function paint(nest: Built)
	local color = if nest.element then RING[nest.element] else nil
	if nest.zone then
		for _, child in nest.zone:GetChildren() do
			if child.Name == "VongO" and child:IsA("BasePart") then
				child.Color = color or Color3.fromRGB(196, 146, 72)
			end
		end
	end
end

-- Khối thay theo cấp: ổ ấp, bệ khoe, lò rèn, vườn, hồ sen, tượng, tầng mái trên của cấp 5
local function buildZone(nest: Built)
	local at, row = nest.frame, Plan.Levels[nest.level]
	local y0 = at.Position.Y
	local zone = Instance.new("Model")
	zone.Name = "KhuCap"
	for i = 1, row.slots do
		local v = Plan.Slots[i]
		glow(decor(disc(zone, "VongO", 2.75, y0 + FLOOR + 0.12, 0.2, C.Glow, (at * CFrame.new(v[1], 0, v[2])).Position)))
	end
	for i = 1, row.pedestals do
		local a = math.rad(Plan.PedestalAngles[i])
		disc(zone, "Be" .. i, Plan.PedestalRadius - 0.6, y0 + Plan.PedestalHeight - 0.06, 3, C.BronzeDark, (at * CFrame.new(math.sin(a) * Plan.PedestalRing, 0, math.cos(a) * Plan.PedestalRing)).Position)
	end
	if row.forge then
		local f = looking(at, Plan.Forge, 0, 0, 4)
		solid(part(zone, "LoRen", Vector3.new(9, 4, 5), f * CFrame.new(0, 2, 1.6), C.Brick))
	end
	if row.herb then
		solid(part(zone, "VuonNguyenLieu", Vector3.new(10.2, 1.8, 8.4), looking(at, Plan.Herb, 0, 0, 4), C.Wood))
	end
	if row.ponds then
		for _, v in Plan.Pond do
			local p = (at * CFrame.new(v[1], 0, v[2])).Position
			disc(zone, "BoHoSen", 4, y0 + 0.5, 1.4, C.Stone, p)
			disc(zone, "NuocHoSen", 3.4, y0 + 0.56, 1, C.Pond, p)
		end
	end
	if row.statues then
		for _, v in Plan.Statues do
			solid(part(zone, "Tuong", Vector3.new(5, 9, 5), looking(at, v, 4.5, 0, 20), C.Stone))
		end
	end
	if nest.level == 5 then
		solid(part(zone, "MaiTren", Vector3.new(18, 9, 14), at * CFrame.new(0, 24.5, Plan.House.z), C.Gilt))
	end
	nest.light.Brightness = 0.4 + nest.level * 0.08
	nest.light.Range = 20 + nest.level * 3
	zone.Parent = nest.model
	nest.zone = zone
end

-- Đổi cấp chuồng: khối theo cấp dựng lại, client thấy attribute "Level" đổi thì thay mesh
function NestKit.setLevel(index: number, level: number)
	local nest = built[index]
	local new = math.clamp(math.floor(level), 1, #Plan.Levels)
	if not nest or (nest.zone and nest.level == new) then
		return
	end
	if nest.zone then
		nest.zone:Destroy()
	end
	nest.level = new
	buildZone(nest)
	paint(nest)
	nest.model:SetAttribute("Level", new)
end

local function buildNest(parent: Instance, info: WorldLayout.Nest): CFrame
	local model = Instance.new("Model")
	model.Name = "To" .. info.index
	model:SetAttribute("NestIndex", info.index)
	local at = NestKit.frame(info)
	local center = at.Position
	disc(model, "DaKe", info.radius + 0.4, info.y - 0.7, 10, C.StoneDark, center)
	disc(model, "San", info.radius - 0.4, info.y, 6, C.StoneMid, center)
	disc(model, "Co", info.radius - 1.8, info.y + 0.05, 1, if info.outer then C.GrassDark else C.Grass, center)
	part(model, "LoiVao", Vector3.new(9, 1, info.radius - 9.6), at * CFrame.new(0, -0.38, (info.radius + 9) / 2), C.Brick)
	-- Nhà: nền thấy được (mesh ốp ngoài), cột, vách, lan can và mái chỉ là va chạm
	local house = Plan.House
	part(model, "NenNha", Vector3.new(house.width - 0.2, FLOOR, house.depth - 0.2), at * CFrame.new(0, FLOOR / 2 - 0.02, house.z), C.Wood)
	solid(part(model, "BacNha", Vector3.new(10, 0.7, 2.4), at * CFrame.new(0, 0.35, 8.2), C.Stone))
	for _, x in { -9.6, -4.9, 4.9, 9.6 } do
		for _, z in { -9.6, 5.6 } do
			solid(post(model, "CotNha", 0.8, 12, at * CFrame.new(x, FLOOR, z), C.Wood))
		end
	end
	solid(part(model, "VachSau", Vector3.new(19, 11, 0.6), at * CFrame.new(0, 7, -9.6), C.Cream))
	for _, x in { -9.8, 9.8 } do
		solid(part(model, "LanCan", Vector3.new(0.5, 2.6, 14.6), at * CFrame.new(x, 2.7, -2), C.Wood))
	end
	solid(part(model, "Mai", Vector3.new(25, 6, 21), at * CFrame.new(0, 16.4, house.z), C.Brick))
	-- Cổng: hai cột cái, xà và mái ở trên lối 14 x 13
	local gate = at * CFrame.new(0, 0, Plan.GateZ)
	for _, x in { -8.1, 8.1 } do
		solid(post(model, "CotCong", 1.05, 16.8, gate * CFrame.new(x, 0, 0), C.Wood))
	end
	solid(part(model, "MaiCong", Vector3.new(22, 7.4, 4), gate * CFrame.new(0, 17.1, 0), C.Brick))
	local board = decor(part(model, "BangTen", Vector3.new(11, 1.9, 0.9), gate * CFrame.new(0, 14.9, 0), C.Cream))
	local names = { PartKit.text(board, Enum.NormalId.Back, "", C.LacquerDark, C.Cream), PartKit.text(board, Enum.NormalId.Front, "", C.LacquerDark, C.Cream) }
	solid(part(model, "TuongThanhTich", Vector3.new(11, 9, 1.4), looking(at, Plan.Wall, 4.5, 0, Plan.Wall[2]), C.Cream))
	-- Hai lá cờ hệ đứng đầu cầu, thấy được từ quảng trường
	local cloths: { BasePart }, tips: { BasePart } = {}, {}
	for _, x in { -1, 1 } do
		local pole = at * CFrame.new(x * 10.6, 0, 36.2)
		post(model, "CotCo", 0.32, 17, pole, C.WoodDark)
		table.insert(cloths, decor(part(model, "LuaHe", Vector3.new(3.6, 10, 0.25), pole * CFrame.new(x * 2.1, 11, 0), EMPTY[1])))
		table.insert(tips, decor(part(model, "TuaHe", Vector3.new(3.6, 0.5, 0.4), pole * CFrame.new(x * 2.1, 16.2, 0), EMPTY[2])))
	end
	local bulb = decor(part(model, "DenNha", Vector3.new(0.4, 0.4, 0.4), at * CFrame.new(0, 10, house.z), C.Glow))
	bulb.Transparency = 1
	local light = Instance.new("PointLight")
	light.Shadows = false
	light.Color = Color3.fromRGB(255, 206, 140) -- luôn ấm: đèn màu hệ làm mái vàng cấp 5 ngả xanh
	light.Parent = bulb
	model.Parent = parent
	built[info.index] = { model = model, frame = at, level = 0, zone = nil, light = light, element = nil, cloths = cloths, tips = tips, names = names }
	NestKit.setLevel(info.index, 1)
	NestKit.setOwner(info.index, nil, nil)
	return at * CFrame.new(NestKit.STAND) -- nhìn về -Z: ổ số 1
end

-- Cầu ván từ sân ra từng chuồng; lan can thấy được là mesh cùng chỗ (YardDress)
local function buildBridges(parent: Instance)
	local walk = WorldLayout.NestWalk
	local model = Instance.new("Model")
	model.Name = "CauTo"
	for i, b in WorldLayout.NestBridges do
		for k, s in YardLayout.spans(i) do
			-- cầu nhánh thấp hơn 0,03 để chỗ gối lên cầu chính không nhấp nháy
			local at = CFrame.new(s.x, walk.y - (if b.from then 0.03 else 0), s.z) * CFrame.Angles(0, s.yaw, 0)
			part(model, "Van", Vector3.new(walk.width, 0.7, s.length), at * CFrame.new(0, -0.35, 0), if k % 2 == 0 then C.Wood else C.WoodLight)
			for side, on in { [-1] = s.left, [1] = s.right } do
				if on then
					solid(part(model, "TayVin", Vector3.new(0.4, 3, s.length), at * CFrame.new(side * 4.1, 1.5, 0), C.Lacquer))
				end
			end
		end
		if not b.from then
			local yaw = math.atan2(b.bx - b.ax, b.bz - b.az)
			part(model, "BacCau", Vector3.new(walk.width, 0.8, 2), CFrame.new(b.ax, -0.35, b.az) * CFrame.Angles(0, yaw, 0) * CFrame.new(0, 0, -1), C.StoneMid)
		end
	end
	model.Parent = parent
end

-- Dựng cả 16 chuồng, trả về chỗ đứng của từng chủ
function NestKit.build(parent: Instance): { CFrame }
	local folder = Instance.new("Folder")
	folder.Name = "ToRong"
	local poses: { CFrame } = {}
	for i, nest in WorldLayout.Nests do
		poses[i] = buildNest(folder, nest)
	end
	buildBridges(folder)
	folder.Parent = parent
	return poses
end

-- name = nil: chuồng trống. element đổi màu cờ, tua, vòng ổ ấp, đèn; client đọc attribute "Element" để đặt huy hiệu.
function NestKit.setOwner(index: number, name: string?, element: string?)
	local nest = built[index]
	if not nest then
		return
	end
	nest.element = if name and element and BANNER[element] then element else nil
	local palette = if nest.element then BANNER[nest.element] else EMPTY
	for _, cloth in nest.cloths do
		cloth.Color = palette[1]
	end
	for _, tip in nest.tips do
		tip.Color = palette[2]
	end
	paint(nest)
	for _, label in nest.names do
		label.Text = if name then "Tổ của " .. name else "Tổ trống " .. index
	end
	nest.model:SetAttribute("Owner", name)
	nest.model:SetAttribute("Element", if name then element else nil)
end

return NestKit
