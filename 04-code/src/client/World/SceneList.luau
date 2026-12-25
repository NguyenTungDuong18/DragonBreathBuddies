--!strict
-- SceneList: danh sách mesh cảnh vật cần đặt, tính từ WorldLayout và WorldScatter. Chỉ là dữ liệu, chưa tạo gì.
-- Thứ tự trong danh sách cũng là thứ tự dựng: quảng trường trước, chân trời sau.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldLayout = require(ReplicatedStorage.DBB.WorldLayout)
local SceneDress = require(script.Parent.SceneDress)
local YardDress = require(script.Parent.YardDress)

local SceneList = {}

export type Item = {
	mesh: string,
	cf: CFrame,
	scale: Vector3,
	tint: Color3?,
	glow: number?, -- phát sáng: độ trong suốt của mesh Neon
	range: number, -- xa hơn thì ẩn (math.huge = luôn hiện)
	fade: number?, -- độ trong suốt cho núi xa: càng xa càng nhạt, tan vào sương
	minRange: number?, -- gần hơn thì ẩn: dùng cho bản "Far" nhẹ, nhường chỗ cho mesh chi tiết khi lại gần
	motion: string?, -- Boat, Lantern, Flame, Shaft: xem Ambience
	light: boolean?, -- false: mức Nhẹ bỏ qua
	nest: number?, -- thuộc chuồng số mấy, chỉ hiện khi cấp chuồng trong [lo, hi] (YardDress, NestDress)
	lo: number?,
	hi: number?,
	shadow: boolean?,
}

local Plaza = WorldLayout.Plaza
local SEA = WorldLayout.SeaLevel
local APRON = -0.5
SceneList.LANTERNS = { -- giấy dầu cũ, lửa ấm
	Color3.fromRGB(222, 78, 44),
	Color3.fromRGB(240, 156, 66),
	Color3.fromRGB(230, 122, 50),
	Color3.fromRGB(206, 62, 42),
	Color3.fromRGB(246, 180, 98),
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
			motion = "Lantern", -- không Neon: Neon nuốt sắc độ, đèn thành cục đỏ chói
		})
	end

	-- 1. Mặt trống Đông Sơn và sân lát quanh nó: mỗi thứ một mesh
	add("YardDrum", CFrame.new(0, 0, 0), math.huge, 1)
	add("YardPlaza", CFrame.new(0, APRON + 0.05, 0), math.huge, 1)

	-- 2. Công trình quanh sân
	local g = Plaza.Gate
	local gate = CFrame.new(g.x, g.base, g.z)
	local k = g.scale
	add("WorldGateTop", gate, math.huge, k, { shadow = true })
	add("YardTamQuan", gate, math.huge, k, { shadow = true })
	for _, x in { -14.7, 14.7 } do
		for _, z in { -4.4, 4.4 } do
			add("YardDragonPillar", gate * CFrame.new(x * k, 0, z * k) * CFrame.Angles(0, if z > 0 then 0 else math.pi, 0), 700, k, { shadow = true })
		end
		add("WorldStairDragon", gate * CFrame.new(x * 1.48, -4.5, 8.2 * k), 260, 1.1)
	end
	local s, h = Plaza.Shrine, Plaza.Handbook
	local shrine = CFrame.new(s.x, APRON, s.z) * CFrame.Angles(0, math.atan2(-s.x, -s.z), 0)
	local book = CFrame.new(h.x, APRON, h.z) * CFrame.Angles(0, math.atan2(-h.x, -h.z), 0)
	add("WorldRoofBia", book * CFrame.new(0, 13.8, 0), math.huge, 1, { shadow = true })
	add("WorldStele", book * CFrame.new(0, 1.5, 0), 240, 0.94)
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
	YardDress.plaza(add, lantern)
	for _, x in { -1, 1 } do
		lantern((gate * CFrame.new(x * 23 * k, 13 * k, 5.4 * k)).Position, 3, 2.2, 320)
		lantern((gate * CFrame.new(x * 8.5 * k, 23.4 * k, 4.6 * k)).Position, 0, 2.6, 400)
		lantern((shrine * CFrame.new(x * 7.6, 17.6, 7.6)).Position, 1, 1, 200)
		lantern((book * CFrame.new(x * 8.4, 13.4, 8.4)).Position, 5, 1, 200)
	end

	-- 3. Mười sáu chuồng và cầu ra chuồng
	YardDress.nests(add)
	-- Vòng bay: ngọc bích đai đồng, sợi lửa vàng bên trong cho dễ thấy từ xa. Quay theo hướng vòng trước tới vòng sau
	local rings = WorldLayout.Rings
	for i, r in rings do
		local a, b = rings[math.max(1, i - 1)], rings[math.min(#rings, i + 1)]
		local at = CFrame.new(r.x, r.y, r.z) * CFrame.Angles(0, math.atan2(b.x - a.x, b.z - a.z), 0)
		add("YardRing", at, 260, 1, { light = false }) -- máy yếu còn sợi lửa vàng
		add("YardRingGlow", at, 900, 1, { glow = 0.15 })
	end

	-- 4. Rồng Mẹ và cửa Động Ngọc: hai hình ảnh lớn nhất vịnh
	local m = WorldLayout.Mother
	add("WorldMother", CFrame.new(m.x, 0, m.z) * CFrame.Angles(0, m.yaw, 0), math.huge, 1, { motion = "Mother", shadow = true })
	local mouth = CFrame.new(0, 0, -238)
	add("WorldCaveMouth", mouth, math.huge, 1, { shadow = true })
	add("WorldCaveEyes", mouth, math.huge, 1, { glow = 0 })

	-- 5. Thạch nhũ, nấm ngọc trong động (đã rải sẵn); cây và đá ngoài trời rải theo bản đồ mới
	local range = { WorldStalactite = 260, WorldStalagmite = 210, WorldCluster = 230, WorldShroom = 170 }
	local shared = ReplicatedStorage.DBB:FindFirstChild("MeshData")
	local data = shared and shared:FindFirstChild("WorldScatter")
	local scatter: { [string]: { number } } = if data then (require :: any)(data) else {}
	for _, name in { "WorldStalactite", "WorldCluster", "WorldStalagmite", "WorldShroom" } do
		local v = scatter[name] or {}
		for i = 1, #v, 5 do
			local glows = name == "WorldCluster" or name == "WorldShroom"
			add(name, CFrame.new(v[i], v[i + 1], v[i + 2]) * CFrame.Angles(0, v[i + 3], 0), range[name], v[i + 4], {
				glow = if glows then 0 else nil,
				light = if name == "WorldShroom" then false else nil,
			})
		end
	end
	SceneDress.add(add)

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
		add("WorldJunk", CFrame.new(junk.x, SEA + 0.2, junk.z) * CFrame.Angles(0, junk.yaw, 0), 600, 1.05, { motion = "Boat", shadow = i <= 2 })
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

	return list
end

return SceneList
