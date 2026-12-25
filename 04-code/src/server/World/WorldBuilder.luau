--!strict
-- WorldBuilder: vịnh quanh sân. Đảo đá và Động Ngọc bằng Terrain; tổ rồng, làng chài, ruộng bậc thang,
-- vòng sáng, màn sương cửa động bằng khối. Cây, mái, thuyền buồm, Rồng Mẹ, thạch nhũ là mesh phía client.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.DBB.Config)
local WorldLayout = require(ReplicatedStorage.DBB.WorldLayout)
local KarstShape = require(ServerScriptService.DBB.World.KarstShape)
local NestKit = require(ServerScriptService.DBB.World.NestKit)
local PartKit = require(ServerScriptService.DBB.World.PartKit)
local StructureKit = require(ServerScriptService.DBB.World.StructureKit)
local YardBuilder = require(ServerScriptService.DBB.World.YardBuilder)

local WorldBuilder = {}

export type Result = { nests: { CFrame }, eggStand: CFrame, handbook: CFrame }

local C = PartKit.COLOR
local part, disc, post, ball, decor, solid, glow = PartKit.part, PartKit.disc, PartKit.post, PartKit.ball, PartKit.decor, PartKit.solid, PartKit.glow
local SEA = WorldLayout.SeaLevel
local VOXEL = 4
local FRAME_BUDGET = 0.008 -- giây tính đá mỗi khung hình, để server không khựng

WorldBuilder.RINGS = {} :: { Vector3 }
for i, p in WorldLayout.Rings do
	WorldBuilder.RINGS[i] = Vector3.new(p.x, p.y, p.z)
end

-- Biển rộng hơn vùng chơi để bay cao không thấy mép: chia ô 720 stud, ô giữa trước, ghi dần để server không khựng
local SEA_SIZE, SEA_CHUNK = 3600, 720
local function fillSea()
	local terrain = Workspace.Terrain
	local chunks: { { number } } = {}
	local count = SEA_SIZE // SEA_CHUNK
	for i = 0, count - 1 do
		for j = 0, count - 1 do
			local x, z = (i - (count - 1) / 2) * SEA_CHUNK, (j - (count - 1) / 2) * SEA_CHUNK
			table.insert(chunks, { x, z })
		end
	end
	table.sort(chunks, function(a: { number }, b: { number })
		return a[1] * a[1] + a[2] * a[2] < b[1] * b[1] + b[2] * b[2]
	end)
	for _, c in chunks do
		terrain:FillBlock(CFrame.new(c[1], SEA - 4, c[2]), Vector3.new(SEA_CHUNK, 8, SEA_CHUNK), Enum.Material.Water)
		task.wait()
	end
end

-- Đất rừng tre: vật liệu Terrain tùy biến, mỗi loại một slot riêng (23-27) nên không đổi màu nơi khác.
-- variant: tên MaterialVariant trong MaterialService (ảnh ForestFloor); chưa có thì dùng vật liệu gốc nhuốm màu.
-- Không dùng LeafyGrass: ảnh gốc của nó có sẵn cánh hoa hồng, nhuốm nâu vẫn ra đốm tím hồng.
local FOREST: { [string]: { slot: number, base: Enum.Material, color: Color3, variant: string? } } = {
	ForestLitter = { slot = 23, base = Enum.Material.Ground, color = Color3.fromRGB(96, 84, 58), variant = "RungLaMuc" },
	ForestMoss = { slot = 24, base = Enum.Material.Grass, color = Color3.fromRGB(70, 88, 44) },
	ForestMud = { slot = 25, base = Enum.Material.Mud, color = Color3.fromRGB(84, 68, 52) },
	ForestPath = { slot = 26, base = Enum.Material.Cobblestone, color = Color3.fromRGB(132, 128, 112) },
	ForestStone = { slot = 27, base = Enum.Material.Cobblestone, color = Color3.fromRGB(112, 114, 108) },
}
local function setupForest()
	for _, m in FOREST do
		local variant = if m.variant and game:GetService("MaterialService"):FindFirstChild(m.variant) then m.variant else ""
		Workspace.Terrain:SetMaterialSlot(m.slot, m.base, variant, if variant == "" then m.color else Color3.new(1, 1, 1))
	end
end

local function setupTerrain()
	local terrain = Workspace.Terrain
	terrain:SetMaterialColor(Enum.Material.Limestone, Color3.fromRGB(186, 196, 200))
	terrain:SetMaterialColor(Enum.Material.LeafyGrass, Color3.fromRGB(116, 188, 92))
	terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(238, 208, 64)) -- lúa chín
	terrain:SetMaterialColor(Enum.Material.Glacier, Color3.fromRGB(110, 188, 228)) -- ruộng nước phản chiếu trời
	terrain:SetMaterialColor(Enum.Material.Sand, Color3.fromRGB(250, 228, 178))
	terrain:SetMaterialColor(Enum.Material.Sandstone, Color3.fromRGB(190, 132, 90)) -- đất đỏ bậc thang, vách đồi và cát đá
	terrain:SetMaterialColor(Enum.Material.Slate, Color3.fromRGB(130, 142, 198)) -- vách động xanh tím
	terrain:SetMaterialColor(Enum.Material.Ground, Color3.fromRGB(112, 194, 162)) -- nền động phủ rêu ngọc
	terrain:SetMaterialColor(Enum.Material.Mud, Color3.fromRGB(96, 128, 72)) -- ruộng nước
	terrain:SetMaterialColor(Enum.Material.Rock, Color3.fromRGB(150, 156, 160))
	terrain:SetMaterialColor(Enum.Material.Cobblestone, Color3.fromRGB(206, 190, 164))
	setupForest()
	terrain.WaterColor = Color3.fromRGB(38, 176, 172)
	terrain.WaterTransparency = 0.45
	terrain.WaterReflectance = 0.25
	terrain.WaterWaveSize = 0.12
	terrain.WaterWaveSpeed = 8
end

local MATERIAL: { [string]: Enum.Material } = {
	-- WriteVoxels chỉ nhận vật liệu gốc; slot rừng được tô đè ngay sau đó (paintForest)
	ForestLitter = Enum.Material.Ground,
	ForestMoss = Enum.Material.Grass,
	ForestMud = Enum.Material.Mud,
	ForestPath = Enum.Material.Cobblestone,
	ForestStone = Enum.Material.Cobblestone,
	Limestone = Enum.Material.Limestone,
	LeafyGrass = Enum.Material.LeafyGrass,
	Grass = Enum.Material.Grass,
	Sand = Enum.Material.Sand,
	Sandstone = Enum.Material.Sandstone,
	Slate = Enum.Material.Slate,
	Ground = Enum.Material.Ground,
	Earth = Enum.Material.Sandstone,
	Mud = Enum.Material.Mud,
	Rock = Enum.Material.Rock,
	Cobblestone = Enum.Material.Cobblestone,
	Glacier = Enum.Material.Glacier,
}

-- Tính một ô đá rồi ghi vào Terrain bằng một lần WriteVoxels. Tự nghỉ khi quá hạn mức thời gian.
local function writeIslet(islet: KarstShape.Islet)
	local bottom = KarstShape.BOTTOM
	local n = math.ceil(islet.reach / VOXEL) * 2
	local ny = math.ceil((islet.top - bottom) / VOXEL)
	local x0 = math.floor((islet.x - islet.reach) / VOXEL) * VOXEL
	local z0 = math.floor((islet.z - islet.reach) / VOXEL) * VOXEL
	local materials: { any } = table.create(n)
	local occupancy: { any } = table.create(n)
	local started = os.clock()
	for i = 1, n do
		local mx: { any }, ox: { any } = table.create(ny), table.create(ny)
		local x = x0 + (i - 0.5) * VOXEL
		for j = 1, ny do
			local my: { Enum.Material }, oy: { number } = {}, {}
			local y = bottom + (j - 0.5) * VOXEL
			for k = 1, n do
				local z = z0 + (k - 0.5) * VOXEL
				local depth = KarstShape.depth(islet, x, y, z)
				local fill = math.clamp(depth / VOXEL + 0.5, 0, 1)
				if fill > 0.02 then
					my[k] = MATERIAL[KarstShape.material(islet, x, y, z, depth)]
					oy[k] = fill
				else
					my[k] = if y < SEA then Enum.Material.Water else Enum.Material.Air
					oy[k] = if y < SEA then 1 else 0
				end
			end
			mx[j], ox[j] = my, oy
			if os.clock() - started > FRAME_BUDGET then
				task.wait()
				started = os.clock()
			end
		end
		materials[i], occupancy[i] = mx, ox
	end
	local low = Vector3.new(x0, bottom, z0)
	local region = Region3.new(low, low + Vector3.new(n, ny, n) * VOXEL)
	Workspace.Terrain:WriteVoxels(region, VOXEL, materials, occupancy)
end

-- Tô slot rừng lên các ô vừa ghi. slots: { [i]: { [j]: { [k]: slot } } }, chỉ có ô rừng
local function paintForest(region: Region3, slots: { [number]: { [number]: { [number]: number } } })
	local voxels = Workspace.Terrain:ReadVoxelChannels(region, VOXEL, { "SolidMaterialIndex", "SolidOccupancy" })
	for i, plane in slots do
		for j, row in plane do
			for k, slot in row do
				voxels.SolidMaterialIndex[i][j][k] = slot
			end
		end
	end
	Workspace.Terrain:WriteVoxelChannels(region, VOXEL, { SolidMaterialIndex = voxels.SolidMaterialIndex, SolidOccupancy = voxels.SolidOccupancy })
end

-- Ô đất liền: tính cao độ từng cột một lần (kèm viền 1 ô để suy ra độ dốc) rồi lấp ô theo cột.
local function writeLand(islet: KarstShape.Islet)
	local bottom = KarstShape.BOTTOM
	local n = math.ceil(islet.reach / VOXEL) * 2
	local ny = math.ceil((islet.top - bottom) / VOXEL)
	local x0 = math.floor((islet.x - islet.reach) / VOXEL) * VOXEL
	local z0 = math.floor((islet.z - islet.reach) / VOXEL) * VOXEL
	local started = os.clock()
	local gs: { { number } }, owners: { { any } }, trails: { { number } } = {}, {}, {}
	for i = 0, n + 1 do
		local gi, oi, ti = {}, {}, {}
		local x = x0 + (i - 0.5) * VOXEL
		for k = 0, n + 1 do
			gi[k], oi[k], ti[k] = KarstShape.landColumn(x, z0 + (k - 0.5) * VOXEL)
		end
		gs[i], owners[i], trails[i] = gi, oi, ti
		if os.clock() - started > FRAME_BUDGET then
			task.wait()
			started = os.clock()
		end
	end
	local tunnels = KarstShape.tunnelsNear(islet)
	local karsts = (islet :: any).karsts
	local slots: { [number]: { [number]: { [number]: number } } } = {}
	local materials: { any } = table.create(n)
	local occupancy: { any } = table.create(n)
	for i = 1, n do
		local mx: { any }, ox: { any } = table.create(ny), table.create(ny)
		local x = x0 + (i - 0.5) * VOXEL
		local gi = gs[i]
		for j = 1, ny do
			local my: { Enum.Material }, oy: { number } = {}, {}
			local y = bottom + (j - 0.5) * VOXEL
			for k = 1, n do
				local g = gi[k]
				local z = z0 + (k - 0.5) * VOXEL
				local sx, sz = (gs[i + 1][k] - gs[i - 1][k]) / (2 * VOXEL), (gi[k + 1] - gi[k - 1]) / (2 * VOXEL)
				local slope = math.sqrt(sx * sx + sz * sz)
				local depth = (g - y) / math.sqrt(1 + slope * slope)
				if #tunnels > 0 and y < g + 2 then
					depth = math.min(depth, -KarstShape.tunnelAir(tunnels, x, y, z))
				end
				-- cột đá vôi nhô lên từ đất: lấy bên nào đặc hơn
				local kd, karst = -100, nil
				if karsts then
					kd, karst = KarstShape.karstDepth(karsts, x, y, z)
				end
				local rock = karst ~= nil and kd > depth
				if rock then
					depth = kd
				end
				local fill = math.clamp(depth / VOXEL + 0.5, 0, 1)
				if fill > 0.02 then
					if rock then
						my[k] = MATERIAL[KarstShape.material(karst, x, y, z, kd)]
					else
						local kind = KarstShape.landMaterial(x, y, z, g, owners[i][k], slope, trails[i][k])
						my[k] = MATERIAL[kind]
						local special = FOREST[kind]
						if special then
							local plane = slots[i] or {}
							slots[i] = plane
							local row = plane[j] or {}
							plane[j] = row
							row[k] = special.slot
						end
					end
					oy[k] = fill
				else
					my[k] = if y < SEA then Enum.Material.Water else Enum.Material.Air
					oy[k] = if y < SEA then 1 else 0
				end
			end
			mx[j], ox[j] = my, oy
		end
		materials[i], occupancy[i] = mx, ox
		if os.clock() - started > FRAME_BUDGET then
			task.wait()
			started = os.clock()
		end
	end
	local low = Vector3.new(x0, bottom, z0)
	local region = Region3.new(low, low + Vector3.new(n, ny, n) * VOXEL)
	Workspace.Terrain:WriteVoxels(region, VOXEL, materials, occupancy)
	if next(slots) then
		paintForest(region, slots)
	end
end

-- Suối cạn: đất lấp dở ô lưới 4 stud nên nước của ô đó không nổi lên mặt; rót thêm một lớp mỏng vào ô ngay trên
-- lòng suối (mặt nước khoảng y = -3,2, sâu khoảng 2 stud, lội qua được).
local BROOK_FILL = 0.2
local function fillBrooks()
	local terrain = Workspace.Terrain
	for _, brook in WorldLayout.Bamboo.brooks do
		for i = 1, #brook - 1 do
			local a, b = brook[i], brook[i + 1]
			local low = Vector3.new((math.min(a[1], b[1]) - 16) // VOXEL * VOXEL, SEA, (math.min(a[2], b[2]) - 16) // VOXEL * VOXEL)
			local high = Vector3.new((math.max(a[1], b[1]) + 16) // VOXEL * VOXEL, SEA + VOXEL, (math.max(a[2], b[2]) + 16) // VOXEL * VOXEL)
			local region = Region3.new(low, high)
			local liquid = terrain:ReadVoxelChannels(region, VOXEL, { "LiquidOccupancy" }).LiquidOccupancy
			for ix, plane in liquid do
				for iz in plane[1] do
					if WorldLayout.landHeight(low.X + (ix - 0.5) * VOXEL, low.Z + (iz - 0.5) * VOXEL) + WorldLayout.TerrainBias < SEA + 0.8 then
						plane[1][iz] = BROOK_FILL
					end
				end
			end
			terrain:WriteVoxelChannels(region, VOXEL, { LiquidOccupancy = liquid })
			task.wait()
		end
	end
end

local RING_SEGMENTS = 8
local function buildRings(parent: Instance)
	local rings = WorldBuilder.RINGS
	for i, center in rings do
		local before, after = rings[math.max(1, i - 1)], rings[math.min(#rings, i + 1)]
		local direction = after - before
		local frame = CFrame.lookAt(center, center + Vector3.new(direction.X, 0, direction.Z))
		local model = Instance.new("Model")
		model.Name = "Vong" .. i
		model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		model:SetAttribute("Index", i)
		model:SetAttribute("Center", center)
		local radius = Config.Rings.Radius
		local length = 2 * radius * math.tan(math.pi / RING_SEGMENTS) + 0.25
		for s = 1, RING_SEGMENTS do
			local cf = frame * CFrame.Angles(0, 0, s / RING_SEGMENTS * math.pi * 2) * CFrame.new(0, radius, 0)
			glow(decor(part(model, "Doan", Vector3.new(length, 0.9, 0.9), cf, Color3.fromRGB(255, 196, 84))))
		end
		model.Parent = parent
	end
end

local WALLS = { Color3.fromRGB(112, 190, 204), Color3.fromRGB(250, 214, 140), Color3.fromRGB(236, 150, 122) }
local function buildVillage(parent: Instance)
	local model = Instance.new("Model")
	model.Name = "LangChai"
	local houses = WorldLayout.RaftHouses
	for _, house in houses do
		local base = CFrame.new(house.x, SEA, house.z) * CFrame.Angles(0, house.yaw, 0)
		for _, x in { -7, 0, 7 } do
			local float = part(model, "Phao", Vector3.new(22, 2.6, 2.6), base * CFrame.new(x, 0, 0) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(72, 128, 168)) :: Part
			float.Shape = Enum.PartType.Cylinder
		end
		part(model, "San", Vector3.new(20, 0.8, 24), base * CFrame.new(0, 1.5, 0), C.Wood)
		part(model, "Nha", Vector3.new(11, 7, 12), base * CFrame.new(-2.5, 5.4, 2), WALLS[house.tint])
		part(model, "Cua", Vector3.new(3, 5, 0.4), base * CFrame.new(-2.5, 4.4, -4.1), C.WoodDark)
		part(model, "CuaSo", Vector3.new(0.4, 2.4, 4), base * CFrame.new(3.1, 6, 2), C.Glow)
		solid(part(model, "Mai", Vector3.new(14, 3, 15), base * CFrame.new(-2.5, 10.2, 2), C.Straw))
		for _, z in { -11, 11 } do
			post(model, "CocDen", 0.28, 6, base * CFrame.new(9, 1.9, z), C.WoodDark)
		end
		part(model, "Thung", Vector3.new(2.4, 2.2, 2.4), base * CFrame.new(6, 3, 4) * CFrame.Angles(0, 0.4, 0), C.Jade)
	end
	-- Cầu ván nối các nhà thành một xóm
	for i = 2, #houses do
		local b = houses[i]
		local a = houses[1]
		for j = 2, i - 1 do -- nối vào nhà gần nhất đã có
			if (houses[j].x - b.x) ^ 2 + (houses[j].z - b.z) ^ 2 < (a.x - b.x) ^ 2 + (a.z - b.z) ^ 2 then
				a = houses[j]
			end
		end
		local p0, p1 = Vector3.new(a.x, SEA + 1.4, a.z), Vector3.new(b.x, SEA + 1.4, b.z)
		local away = (p1 - p0).Unit
		local length = (p1 - p0).Magnitude - 22
		if length > 2 then
			part(model, "CauVan", Vector3.new(3.4, 0.6, length), CFrame.lookAt(p0:Lerp(p1, 0.5), p0:Lerp(p1, 0.5) + away), C.WoodLight)
		end
	end
	-- Chợ nổi: bè lớn, sạp mái (mesh phía client), ván nối vào làng
	local m = WorldLayout.Market
	local at = CFrame.new(m.x, SEA, m.z) * CFrame.Angles(0, m.yaw, 0)
	for _, x in { -m.width / 3, 0, m.width / 3 } do
		local float = part(model, "PhaoCho", Vector3.new(m.depth + 4, 3, 3), at * CFrame.new(x, 0, 0) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(72, 128, 168)) :: Part
		float.Shape = Enum.PartType.Cylinder
	end
	part(model, "SanCho", Vector3.new(m.width, 0.8, m.depth), at * CFrame.new(0, 1.6, 0), C.Wood)
	part(model, "ThamCho", Vector3.new(m.width - 6, 0.2, 6), at * CFrame.new(0, 2.05, 0), C.Brick)
	local v = WorldLayout.Village
	local link0, link1 = Vector3.new(v.x - 20, SEA + 1.4, v.z + 60), Vector3.new(m.x + 16, SEA + 1.4, m.z - m.depth / 2)
	local link = (link1 - link0)
	part(model, "CauVanCho", Vector3.new(3.4, 0.6, link.Magnitude), CFrame.lookAt(link0:Lerp(link1, 0.5), link1), C.WoodLight)
	model.Parent = parent
end

-- Thuyền buồm neo: khối va chạm vô hình, client dựng thuyền thật nhấp nhô ngay tại đó
local function buildJunks(parent: Instance)
	for _, junk in WorldLayout.Junks do
		local base = CFrame.new(junk.x, SEA, junk.z) * CFrame.Angles(0, junk.yaw, 0)
		solid(part(parent, "Thuyen", Vector3.new(9, 6, 32), base * CFrame.new(0, 0.6, 0), C.Wood))
		solid(part(parent, "ThuyenDuoi", Vector3.new(8, 4, 8), base * CFrame.new(0, 5.4, 12), C.Wood))
	end
	-- Đá biển: vị trí nằm trong WorldLayout.Stacks (client đặt hình ở cùng chỗ)
	for _, s in WorldLayout.Stacks do
		solid(post(parent, "DaBien", 3.4 * s.size, 12 * s.size, CFrame.new(s.x, SEA - 1, s.z), C.StoneMid))
	end
end

-- Rồng Mẹ: chuỗi trụ vô hình theo thân cuộn, đáp và đi lên được. Hình thật là mesh phía client.
function WorldBuilder.motherCoil(t: number): (number, number, number, number)
	-- t = 0 chóp đuôi, 1 = vai. Trả về x, y (tâm thân), z trong hệ của bà và bán kính thân
	local a = -0.5 + t * math.pi * 2 * 1.18
	local r = 56 - 22 * t
	local body = 3 + 11 * math.min(1, t * 1.9) ^ 0.7
	return math.sin(a) * r, SEA + body * 0.45, math.cos(a) * r, body
end
local function buildMother(parent: Instance)
	local m = WorldLayout.Mother
	local base = CFrame.new(m.x, 0, m.z) * CFrame.Angles(0, m.yaw, 0)
	local model = Instance.new("Model")
	model.Name = "RongMe"
	for i = 1, 22 do
		local x, y, z, body = WorldBuilder.motherCoil(i / 22)
		solid(ball(model, "Than", body * 1.9, (base * CFrame.new(x, y, z)).Position, C.Jade))
	end
	solid(part(model, "Dau", Vector3.new(22, 14, 40), base * CFrame.new(0, 24, 40), C.Jade))
	model.Parent = parent
end

local function buildPools(parent: Instance)
	for i, pool in WorldLayout.Cave.pools do
		local at = Vector3.new(pool.x, 0, pool.z)
		disc(parent, "BoHoNgoc", pool.radius, pool.y, 6, Color3.fromRGB(150, 176, 190), at)
		disc(parent, "GoHoNgoc", pool.radius - 0.8, pool.y + 0.05, 1, Color3.fromRGB(196, 232, 222), at)
		glow(disc(parent, "HoNgoc" .. i, pool.radius - 1.5, pool.y + 0.12, 0.6, Color3.fromRGB(64, 196, 176), at))
	end
end

-- Cầu tre bắc qua suối cạn: một tấm ván đặc, lan can và cọc chỉ để nhìn (client thêm dây, đèn lồng)
local function buildBridges(parent: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "CauTre"
	for i, b in WorldLayout.Bamboo.bridges do
		local ux, uz = math.sin(b.yaw), math.cos(b.yaw)
		local g0 = WorldLayout.landHeight(b.x - ux * b.length / 2, b.z - uz * b.length / 2)
		local g1 = WorldLayout.landHeight(b.x + ux * b.length / 2, b.z + uz * b.length / 2)
		local ground = math.max(g0, g1)
		local deck = CFrame.new(b.x, ground + WorldLayout.TerrainBias + 0.5, b.z) * CFrame.Angles(0, b.yaw, 0)
		part(folder, "VanCau" .. i, Vector3.new(b.width, 0.6, b.length), deck, C.WoodLight)
		for _, side in { -1, 1 } do
			decor(part(folder, "LanCan", Vector3.new(0.4, 0.4, b.length), deck * CFrame.new(side * (b.width / 2 - 0.2), 2.2, 0), C.Grass))
			for _, along in { -1, 0, 1 } do
				decor(post(folder, "CocCau", 0.35, 3, deck * CFrame.new(side * (b.width / 2 - 0.2), 0.3, along * (b.length / 2 - 0.5)), C.Straw))
			end
		end
	end
	folder.Parent = parent
end

-- Cầu ván vào Động Ngọc: mỗi nhịp một tấm đặc; cọc và lan can chỉ để nhìn
local function buildCaveBridge(parent: Instance)
	local b = WorldLayout.CaveBridge
	local model = Instance.new("Model")
	model.Name = "CauDongNgoc"
	local from, to = Vector3.new(0, b.y0, b.z0), Vector3.new(0, b.y1, b.z1)
	local length = (to - from).Magnitude / b.spans
	for i = 1, b.spans do
		local mid = CFrame.lookAt(from:Lerp(to, (i - 0.5) / b.spans), to)
		part(model, "Van", Vector3.new(b.width, 0.8, length + 0.2), mid * CFrame.new(0, -0.4, 0), if i % 2 == 0 then C.Wood else C.WoodLight)
		for _, side in { -1, 1 } do
			local edge = mid * CFrame.new(side * (b.width / 2 - 0.3), 0, 0)
			decor(part(model, "LanCan", Vector3.new(0.4, 0.4, length), edge * CFrame.new(0, 2.6, 0), C.Lacquer))
			decor(post(model, "Coc", 0.5, 13, edge * CFrame.new(0, -10, length / 2), C.WoodDark))
		end
	end
	model.Parent = parent
end

-- Dựng phần khối ngay, phần đá Terrain ghi dần ở nền (gần quảng trường trước).
-- Trả về: ngọc (luôn rỗng), 16 chỗ đứng trong tổ, chỗ đứng mua trứng, chỗ đứng xem Sổ Tay.
-- Ruộng bậc thang: chỉ khối va chạm thô vô hình (mỗi mảnh một khối đặc từ mặt bậc xuống sâu quá chân dốc);
-- tường bờ, mặt ruộng nước và lúa do client dựng (TerraceDress)
local function buildTerraces(parent: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "RuongBacThang"
	for _, p in WorldLayout.TerracePieces do
		local top = p.level - 0.1
		local block = part(folder, "Bac" .. p.tread, Vector3.new(p.len, 6, p.depth), CFrame.new(p.x, top - 3, p.z) * CFrame.Angles(0, p.yaw, 0), C.WoodDark)
		block.CanQuery = true
		solid(block)
	end
	folder.Parent = parent
end

function WorldBuilder.build(yard: Model): Result
	setupTerrain()
	local world = Instance.new("Folder")
	world.Name = "DBBWorld"
	world.Parent = Workspace
	local nests = NestKit.build(world)
	buildRings(world)
	buildVillage(world)
	buildJunks(world)
	StructureKit.build(world)
	StructureKit.viewpoints(world)
	buildMother(world)
	buildPools(world)
	buildTerraces(world)
	buildBridges(world)
	buildCaveBridge(world)
	-- Khối chỉ để nhìn (không va chạm, không dò, không chạm) gắn tag để chế độ Máy yếu bỏ đi
	for _, d in world:GetDescendants() do
		if d:IsA("BasePart") and not d.CanCollide and not d.CanQuery and not d.CanTouch then
			CollectionService:AddTag(d, "DBBDecor")
		end
	end

	task.spawn(function()
		fillSea()
		local order = table.clone(KarstShape.ISLETS)
		table.sort(order, function(a: KarstShape.Islet, b: KarstShape.Islet)
			return a.x * a.x + a.z * a.z < b.x * b.x + b.z * b.z
		end)
		for _, islet in order do
			if islet.kind == "Land" then
				writeLand(islet)
			else
				writeIslet(islet)
			end
			task.wait() -- mỗi khung hình nhiều nhất một ô
		end
		fillBrooks()
		world:SetAttribute("TerrainReady", true)
	end)
	local stands = YardBuilder.stands
	local fallback = CFrame.new(0, 0.2, 10)
	return {
		nests = nests,
		eggStand = if stands then stands.eggStand else fallback,
		handbook = if stands then stands.handbook else fallback,
	}
end

return WorldBuilder
