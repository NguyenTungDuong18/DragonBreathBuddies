--!strict
-- SceneList: danh sách mesh cảnh vật cần đặt, tính từ WorldLayout và WorldScatter. Chỉ là dữ liệu, chưa tạo gì.
-- Thứ tự trong danh sách cũng là thứ tự dựng: quảng trường trước, chân trời sau.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldLayout = require(ReplicatedStorage.DBB.WorldLayout)

local SceneList = {}

export type Item = {
	mesh: string,
	cf: CFrame,
	scale: Vector3,
	tint: Color3?,
	glow: number?, -- phát sáng: độ trong suốt của mesh Neon
	range: number, -- xa hơn thì ẩn (math.huge = luôn hiện)
	motion: string?, -- Boat, Lantern, Flame, Cloud, Shaft: xem Ambience
	light: boolean?, -- false: mức Nhẹ bỏ qua
	outline: boolean?,
	shadow: boolean?,
}

local Plaza = WorldLayout.Plaza
local SEA = WorldLayout.SeaLevel
local APRON = -0.5
SceneList.LANTERNS = {
	Color3.fromRGB(255, 92, 70),
	Color3.fromRGB(255, 190, 70),
	Color3.fromRGB(88, 208, 190),
	Color3.fromRGB(255, 132, 170),
	Color3.fromRGB(176, 140, 255),
}

function SceneList.nestFrame(nest: WorldLayout.Nest): CFrame
	return CFrame.new(nest.x, nest.y, nest.z) * CFrame.Angles(0, nest.yaw, 0)
end

function SceneList.build(): { Item }
	local list: { Item } = {}
	local function add(mesh: string, cf: CFrame, range: number, scale: any, more: { [string]: any }?): Item
		local item: Item = {
			mesh = mesh,
			cf = cf,
			range = range,
			scale = if typeof(scale) == "Vector3" then scale else Vector3.one * (scale or 1),
		}
		for key, value in more or {} do
			(item :: any)[key] = value
		end
		table.insert(list, item)
		return item
	end
	local function lantern(at: Vector3, index: number, size: number, range: number)
		add("WorldLantern" .. ({ "A", "B", "C" })[index % 3 + 1], CFrame.new(at) * CFrame.Angles(0, index, 0), range, size, {
			tint = SceneList.LANTERNS[index % #SceneList.LANTERNS + 1],
			glow = 0,
			motion = "Lantern",
		})
	end

	-- 1. Mặt trống Đông Sơn: ghép vòng từ các mảnh cung
	add("WorldDrumStar", CFrame.new(0, 0.17, 0), 260, 1)
	for i = 0, 5 do
		add("WorldDrumLac", CFrame.new(0, 0.05, 0) * CFrame.Angles(0, -i / 6 * math.pi * 2, 0), 230, 1)
		add("WorldDrumDeer", CFrame.new(0, -0.05, 0) * CFrame.Angles(0, -i / 6 * math.pi * 2, 0), 230, 1, { light = false })
	end
	for i = 0, 7 do
		add("WorldDrumBoat", CFrame.new(0, -0.17, 0) * CFrame.Angles(0, -i / 8 * math.pi * 2, 0), 230, 1)
	end
	for i = 0, 11 do
		add("WorldDrumGeo", CFrame.new(0, -0.05, 0) * CFrame.Angles(0, -i / 12 * math.pi * 2, 0), 230, 1, { light = false })
	end

	-- 2. Công trình quanh sân
	local g = Plaza.Gate
	local gate = CFrame.new(g.x, g.base, g.z)
	add("WorldGateTop", gate, math.huge, 1, { shadow = true })
	for _, x in { -15.4, 15.4 } do
		add("WorldStairDragon", gate * CFrame.new(x, -4.5, 8.2), 260, 1, { outline = true })
	end
	local s, h = Plaza.Shrine, Plaza.Handbook
	local shrine = CFrame.new(s.x, APRON, s.z) * CFrame.Angles(0, math.atan2(-s.x, -s.z), 0)
	local book = CFrame.new(h.x, APRON, h.z) * CFrame.Angles(0, math.atan2(-h.x, -h.z), 0)
	add("WorldShrine", shrine, math.huge, 1, { shadow = true })
	add("WorldRoofBia", book * CFrame.new(0, 13.8, 0), math.huge, 1, { shadow = true })
	add("WorldStele", book * CFrame.new(0, 1.5, 0), 240, 0.94, { outline = true })
	add("WorldBanyan", CFrame.new(Plaza.Banyan.x, APRON + 1, Plaza.Banyan.z), 420, 1, { shadow = true })
	for i = 1, 7 do
		local a = i / 7 * math.pi * 2 + 0.55
		add("WorldLotus", shrine * CFrame.new(math.sin(a) * 9.6, 1.4, math.cos(a) * 9.6) * CFrame.Angles(0, a * 2, 0), 230, 1.05)
	end
	for i, p in Plaza.Ponds do
		add("WorldLotus", CFrame.new(p.x, APRON + 0.9, p.z) * CFrame.Angles(0, i * 2, 0), 200, p.radius / 5.2)
	end
	for i, p in Plaza.Braziers do
		add("WorldBrazier", CFrame.new(p.x, APRON, p.z), 220, 1)
		add("WorldFlame", CFrame.new(p.x, APRON + 3.6, p.z) * CFrame.Angles(0, i, 0), 260, 1, { glow = 0, motion = "Flame" })
	end
	-- Dây đèn lồng Hội An giữa các trụ (chừa hai mặt Bắc và Nam cho tầm nhìn)
	for i = 1, 8 do
		if i ~= 4 and i ~= 8 then
			local a, b = (i - 0.5) / 8 * math.pi * 2, (i + 0.5) / 8 * math.pi * 2
			local p, q = Vector3.new(math.sin(a) * 62, 12.4, math.cos(a) * 62), Vector3.new(math.sin(b) * 62, 12.4, math.cos(b) * 62)
			for k = 1, 5 do
				local t = k / 6
				lantern(p:Lerp(q, t) - Vector3.yAxis * (4 * t * (1 - t) * 3.4), i * 5 + k, 1, 190)
			end
		end
	end
	for _, x in { -1, 1 } do
		for k = 0, 2 do
			lantern((gate * CFrame.new(x * (18.6 + k * 4.4), 13.8, 6.4)).Position, k + 2, 1.15, 220)
		end
		lantern((gate * CFrame.new(x * 8.5, 25.6, 5)).Position, 0, 2, 320)
		lantern((shrine * CFrame.new(x * 7.6, 17.6, 7.6)).Position, 1, 1, 200)
		lantern((book * CFrame.new(x * 8.4, 13.4, 8.4)).Position, 5, 1, 200)
	end

	-- 3. Mười sáu tổ rồng
	for _, nest in WorldLayout.Nests do
		local at = SceneList.nestFrame(nest)
		add("WorldNestRoof", at * CFrame.new(0, 9.3, -9.5), 420, 1, { shadow = true })
		add("WorldNestBed", at * CFrame.new(0, 1, -9.5), 130, 0.95)
		add("WorldLotusStand", at * CFrame.new(9, 1.9, 4), 200, 1.15)
		add("WorldNestRock", at, 330, 1)
		add(if nest.index % 4 < 2 then "WorldBamboo" else "WorldPalm", at * CFrame.new(if nest.index % 2 == 0 then 11.4 else -11.4, 0, -11.6) * CFrame.Angles(0, nest.index, 0), 360, 0.95)
	end

	-- 4. Rồng Mẹ và cửa Động Ngọc: hai hình ảnh lớn nhất vịnh
	local m = WorldLayout.Mother
	add("WorldMother", CFrame.new(m.x, 0, m.z) * CFrame.Angles(0, m.yaw, 0), math.huge, 1, { outline = true, motion = "Mother", shadow = true })
	local mouth = CFrame.new(0, 0, -238)
	add("WorldCaveMouth", mouth, math.huge, 1, { outline = true, shadow = true })
	add("WorldCaveEyes", mouth, math.huge, 1, { glow = 0 })

	-- 5. Cây, dây leo, tháp, đá biển, thạch nhũ đã rải sẵn
	local range = { WorldTreeA = 460, WorldTreeB = 440, WorldVine = 340, WorldPalm = 360, WorldStack = 560, WorldTower = math.huge, WorldStalactite = 260, WorldStalagmite = 210, WorldCluster = 230, WorldShroom = 170 }
	local shared = ReplicatedStorage.DBB:FindFirstChild("MeshData")
	local data = shared and shared:FindFirstChild("WorldScatter")
	local scatter: { [string]: { number } } = if data then (require :: any)(data) else {}
	for _, name in { "WorldTreeA", "WorldTreeB", "WorldVine", "WorldPalm", "WorldTower", "WorldStack", "WorldStalactite", "WorldCluster", "WorldStalagmite", "WorldShroom" } do
		local v = scatter[name] or {}
		for i = 1, #v, 5 do
			local glows = name == "WorldCluster" or name == "WorldShroom"
			add(name, CFrame.new(v[i], v[i + 1], v[i + 2]) * CFrame.Angles(0, v[i + 3], 0), range[name], v[i + 4], {
				glow = if glows then 0 else nil,
				light = if name == "WorldShroom" or (name == "WorldVine" and i % 2 == 0) then false else nil,
				shadow = name == "WorldTower",
			})
		end
	end

	-- 6. Trong động: tia nắng giếng trời, sen trên hồ ngọc
	for _, sky in WorldLayout.Cave.skylights do
		-- Ba lớp lồng nhau, lõi sáng hơn rìa, để tia nắng mềm chứ không như cột kính
		for k = 1, 3 do
			local wide = sky.radius * (1.25 - k * 0.32)
			add("WorldShaft", CFrame.new(sky.x, 54, sky.z) * CFrame.Angles(0.05, k, 0.04), 340, Vector3.new(wide, 53, wide), { glow = 0.955 - k * 0.012, motion = "Shaft", light = if k == 3 then false else nil })
		end
	end
	-- Hoa đăng trôi trên sông ngầm, dẫn đường từ cửa vào đại sảnh
	for i = 1, 16 do
		local z = -246 - i * 13.5
		local side = if i % 2 == 0 then 1 else -1
		add("WorldLotusStand", CFrame.new(WorldLayout.riverX(z) + side * (3 + i * 7 % 5), SEA + 0.1, z) * CFrame.Angles(0, i, 0), 240, 1.1, { glow = 0, motion = "Boat", tint = if i % 3 == 0 then Color3.fromRGB(255, 226, 150) else nil })
	end
	for i, pool in WorldLayout.Cave.pools do
		add("WorldLotus", CFrame.new(pool.x, pool.y + 0.2, pool.z) * CFrame.Angles(0, i, 0), 200, pool.radius / 5.6)
	end

	-- 7. Thuyền và làng chài
	for i, junk in WorldLayout.Junks do
		add("WorldJunk", CFrame.new(junk.x, SEA + 0.2, junk.z) * CFrame.Angles(0, junk.yaw, 0), math.huge, 1.05, { motion = "Boat", shadow = i <= 2 })
	end
	for _, boat in WorldLayout.Sampans do
		add("WorldSampan", CFrame.new(boat.x, SEA + 0.3, boat.z) * CFrame.Angles(0, boat.yaw, 0), 380, 1.15, { motion = "Boat" })
	end
	for i, house in WorldLayout.RaftHouses do
		local base = CFrame.new(house.x, SEA, house.z) * CFrame.Angles(0, house.yaw, 0)
		add("WorldRaftRoof", base * CFrame.new(-2.5, 8.9, 2), 520, Vector3.new(0.98, 0.8, 0.98))
		lantern((base * CFrame.new(9, 7.9, -11)).Position, i, 1, 200)
		lantern((base * CFrame.new(9, 7.9, 11)).Position, i + 2, 1, 200)
	end

	-- Ruộng bậc thang: khóm lúa ven bờ, cây, chòi, con trâu
	local discs = WorldLayout.terraceDiscs()
	local function covered(x: number, z: number, level: number): boolean
		for _, d in discs do
			if d.level >= level and (d.x - x) ^ 2 + (d.z - z) ^ 2 < (d.radius + (if d.level > level then 1.5 else -4)) ^ 2 and d.level > level then
				return true
			end
		end
		return false
	end
	local hut = WorldLayout.Terraces.hut
	for i, d in discs do
		for n = 1, 9 do
			local a = n / 9 * math.pi * 2 + i
			local x, z = d.x + math.cos(a) * (d.radius - 4), d.z + math.sin(a) * (d.radius - 4)
			if not covered(x, z, d.level) and (hut.x - x) ^ 2 + (hut.z - z) ^ 2 > 90 then
				if n % 9 == 0 and d.level < 6 then
					add(if i % 2 == 0 then "WorldTreeA" else "WorldPalm", CFrame.new(x, d.top, z) * CFrame.Angles(0, a, 0), 420, 0.8)
				elseif d.level % 3 ~= 2 then
					add("WorldRice", CFrame.new(x, d.top + 0.3, z) * CFrame.Angles(0, -a, 0), 260, 1, { light = if n % 2 == 0 then false else nil, tint = if d.level % 3 == 0 then Color3.fromRGB(255, 226, 120) else nil })
				end
			end
		end
	end
	local hutAt = CFrame.new(hut.x, hut.y, hut.z) * CFrame.Angles(0, hut.yaw, 0)
	add("WorldRaftRoof", hutAt * CFrame.new(0, 5.6, 0), 420, Vector3.new(0.78, 0.62, 0.72))
	for i, b in WorldLayout.Terraces.buffalo do
		add("WorldBuffalo", CFrame.new(b.x, b.y, b.z) * CFrame.Angles(0, b.yaw, 0), 200, 1.15 - i * 0.12)
	end

	-- 8. Mây trôi và bóng núi cuối chân trời
	for i = 1, 9 do
		local a = i * 2.4
		local r = 210 + (i * 67 % 330)
		add("WorldCloud", CFrame.new(math.cos(a) * r, 128 + (i * 29 % 70), math.sin(a) * r) * CFrame.Angles(0, a, 0), math.huge, 1.5 + (i % 3) * 0.6, { motion = "Cloud", light = if i > 5 then false else nil })
	end
	for i = 1, 14 do
		local a = (i + 0.35 * math.sin(i * 5)) / 14 * math.pi * 2
		local r = 740 + (i * 53 % 160)
		add(if i % 2 == 0 then "WorldFarA" else "WorldFarB", CFrame.new(math.cos(a) * r, SEA, math.sin(a) * r) * CFrame.Angles(0, -a + math.pi / 2, 0), math.huge, 1 + (i * 7 % 5) * 0.12)
	end
	return list
end

return SceneList
