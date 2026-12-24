--!strict
-- BambooLayout: bản đồ chơi của rừng tre (3 khu + sân Mộc Tinh) bằng số thuần. Đọc từ WorldLayout.Bamboo.
-- Server (sinh quái), client (hiện quái, dựng cảnh) và bài kiểm tra dùng chung. Chạy được bằng lune.
local WorldLayout: any = if game
	then require(game:GetService("ReplicatedStorage").DBB.WorldLayout)
	else (require :: any)("./WorldLayout")

local BambooLayout = {}

export type Area = { id: string, vi: string, en: string, x: number, z: number, radius: number, levelMin: number, levelMax: number }
export type Spawn = { area: string, kind: string, x: number, y: number, z: number, radius: number, count: number }
export type Gate = { x: number, y: number, z: number, yaw: number }
export type Clearing = { area: string, x: number, y: number, z: number, r: number }

local BAM = WorldLayout.Bamboo
local sqrt, atan2, floor = math.sqrt, math.atan2, math.floor

-- Mặt Terrain thật cao hơn landHeight 2 stud (đo 53 điểm bằng raycast trong Studio: trung bình +1,97, lệch tối đa 0,2)
BambooLayout.SurfaceOffset = WorldLayout.TerrainBias

function BambooLayout.groundAt(x: number, z: number): number
	return (WorldLayout.landHeight(x, z)) + BambooLayout.SurfaceOffset
end

-- Trảng đánh quái (sàn phẳng bán kính 22-24), có thêm cao độ mặt đất
local clearings: { Clearing } = {}
for i, c in BAM.clearings do
	clearings[i] = { area = c.area, x = c.x, y = c.y + BambooLayout.SurfaceOffset, z = c.z, r = c.r }
end
BambooLayout.Clearings = clearings

-- Khu: tâm là trung bình các trảng, bán kính phủ hết trảng cộng 8 stud
local names: { [string]: { any } } = {
	BiaRung = { "Bìa Rừng", "Forest Edge", 1, 7 },
	SuoiDomDom = { "Suối Đom Đóm", "Firefly Brook", 7, 14 },
	RungSau = { "Rừng Sâu", "Deep Forest", 14, 20 },
}
local areas: { Area } = {}
for _, id in { "BiaRung", "SuoiDomDom", "RungSau" } do
	local sx, sz, n = 0, 0, 0
	for _, c in clearings do
		if c.area == id then
			sx, sz, n = sx + c.x, sz + c.z, n + 1
		end
	end
	local cx, cz = sx / n, sz / n
	local reach = 0
	for _, c in clearings do
		if c.area == id then
			reach = math.max(reach, sqrt((c.x - cx) ^ 2 + (c.z - cz) ^ 2) + c.r)
		end
	end
	local nm = names[id]
	table.insert(areas, { id = id, vi = nm[1], en = nm[2], x = floor(cx + 0.5), z = floor(cz + 0.5), radius = floor(reach + 8.5), levelMin = nm[3], levelMax = nm[4] })
end
local arena = BAM.arena
BambooLayout.Arena = { x = arena.x, y = BAM.arenaY + BambooLayout.SurfaceOffset, z = arena.z, radius = arena.radius }
-- Bốn chỗ mọc gốc tre ma (chiêu Rừng Nổi Giận): cách tâm 38 stud, chéo 45 độ so với trục cổng - sân; đứng trên sàn phẳng
BambooLayout.Stumps = {} :: { { x: number, y: number, z: number } }
for k = 0, 3 do
	local a = math.pi / 4 + k * math.pi / 2
	table.insert(BambooLayout.Stumps, { x = arena.x + math.sin(a) * 38, y = BambooLayout.Arena.y, z = arena.z + math.cos(a) * 38 })
end
-- Sân Mộc Tinh tính cả viền rễ (rộng thêm 14 stud)
BambooLayout.ArenaRim = 14
table.insert(areas, { id = "SanMocTinh", vi = "Sân Mộc Tinh", en = "Mộc Tinh Court", x = arena.x, z = arena.z, radius = arena.radius + BambooLayout.ArenaRim, levelMin = 15, levelMax = 20 })
BambooLayout.Areas = areas

-- Lối vào sân: hướng từ tâm sân ra cổng (về phía Rừng Sâu)
local ent = { x = 765 - arena.x, z = 1105 - arena.z }
local entLen = sqrt(ent.x ^ 2 + ent.z ^ 2)
ent.x, ent.z = ent.x / entLen, ent.z / entLen
BambooLayout.ArenaEntrance = { x = arena.x + ent.x * (arena.radius + BambooLayout.ArenaRim - 2), z = arena.z + ent.z * (arena.radius + BambooLayout.ArenaRim - 2), dx = ent.x, dz = ent.z }

-- Khu của một điểm: sân trước, rồi trảng gần nhất (trảng + 26 stud), rồi vòng tròn khu
function BambooLayout.areaAt(x: number, z: number): string?
	local arenaD = sqrt((x - arena.x) ^ 2 + (z - arena.z) ^ 2)
	if arenaD <= arena.radius + BambooLayout.ArenaRim then
		return "SanMocTinh"
	end
	local best: string? = nil
	local bestScore = 1e9
	for _, c in clearings do
		local d = sqrt((x - c.x) ^ 2 + (z - c.z) ^ 2)
		if d <= c.r + 26 and d < bestScore then
			best, bestScore = c.area, d
		end
	end
	if best then
		return best
	end
	local bestRatio = 1
	for _, a in areas do
		if a.id ~= "SanMocTinh" then
			local ratio = sqrt((x - a.x) ^ 2 + (z - a.z) ^ 2) / a.radius
			if ratio <= bestRatio then
				best, bestRatio = a.id, ratio
			end
		end
	end
	return best
end

-- Quái sinh ở trảng: mỗi trảng một dòng. Tổng 54 con cùng lúc (Bìa Rừng 18, Suối 18, Rừng Sâu 18 gồm 4 tinh anh).
-- Chỗ sinh cách mép trảng 5 stud. y là mặt đất thật.
local COUNTS: { [number]: { string | number } } = {
	{ "MangTinh", 4 }, { "MangTinh", 4 }, { "MangTinh", 4 }, { "MangTinh", 3 }, { "MangTinh", 3 },
	{ "CuMoc", 4 }, { "CuMoc", 4 }, { "CuMoc", 4 }, { "CuMoc", 3 }, { "CuMoc", 3 },
	{ "TreGay", 3 }, { "TreGay", 3 }, { "TreGay", 3 }, { "TreGay", 3 }, { "TreGay", 2 },
}
local spawns: { Spawn } = {}
for i, c in clearings do
	local row = COUNTS[i]
	table.insert(spawns, { area = c.area, kind = row[1] :: string, x = c.x, y = c.y, z = c.z, radius = c.r - 5, count = row[2] :: number })
end
-- Tinh anh Tre Trăm Đốt: một con ở bốn trong năm trảng Rừng Sâu (trừ trảng đầu tiên)
for i = 12, 15 do
	local c = clearings[i]
	table.insert(spawns, { area = c.area, kind = "TreTramDot", x = c.x, y = c.y, z = c.z, radius = c.r - 5, count = 1 })
end
BambooLayout.Spawns = spawns

-- Cổng dịch chuyển: chỗ đứng khi tới (hướng nhìn vào khu). Cổng sân nằm ngoài viền rễ, nhìn về tâm sân.
local function faceTo(x: number, z: number, tx: number, tz: number): number
	return atan2(tx - x, tz - z)
end
local function gate(x: number, z: number, toX: number, toZ: number): Gate
	return { x = x, y = BambooLayout.groundAt(x, z), z = z, yaw = faceTo(x, z, toX, toZ) }
end
local entr = BambooLayout.ArenaEntrance
BambooLayout.Gates = {
	BiaRung = gate(570, 778, 592, 800),
	SuoiDomDom = gate(795, 885, 830, 880),
	RungSau = gate(780, 985, 795, 1015),
	SanMocTinh = gate(entr.x, entr.z, arena.x, arena.z),
} :: { [string]: Gate }

-- Mô tả cầu tre (server dựng ván, client trang trí)
BambooLayout.Bridges = BAM.bridges
BambooLayout.Brooks = BAM.brooks

-- Độ dốc (cao / ngang) quanh một điểm, lấy mẫu cách 2 stud
local function slopeAt(x: number, z: number): number
	local dx = (WorldLayout.landHeight(x + 2, z)) - (WorldLayout.landHeight(x - 2, z))
	local dz = (WorldLayout.landHeight(x, z + 2)) - (WorldLayout.landHeight(x, z - 2))
	return sqrt(dx * dx + dz * dz) / 4
end
BambooLayout.slopeAt = slopeAt

-- Vật cản đứng (tròn): đá rêu, cây, nhà sàn, khóm tre. Chia ô 32 stud để tra nhanh. Cây cối rải tính lười ở lần gọi đầu.
local CELL = 32
local solids: { { number } } = {}
local grid: { [number]: { { number } } } = {}
local function cellKey(cx: number, cz: number): number
	return cx * 4096 + cz
end
function BambooLayout.addSolid(x: number, z: number, r: number)
	local item = { x, z, r }
	table.insert(solids, item)
	for cx = floor((x - r) / CELL), floor((x + r) / CELL) do
		for cz = floor((z - r) / CELL), floor((z + r) / CELL) do
			local key = cellKey(cx, cz)
			local list = grid[key]
			if not list then
				list = {}
				grid[key] = list
			end
			table.insert(list, item)
		end
	end
end
BambooLayout.Solids = solids
for _, s in WorldLayout.Structures do
	if s.region == "RungTre" then
		BambooLayout.addSolid(s.x, s.z, 15) -- nhà sàn 24 x 18
	end
end

-- ===== Cây, đá, rào, biển, đèn: danh sách cố định (cùng một hạt giống cho server và client) =====
export type Prop = { kind: string, x: number, z: number, yaw: number, s: number, area: string?, solid: number? }
local WATER = WorldLayout.SeaLevel + 0.8 -- mặt đất thật thấp hơn mức này là nước hoặc bờ nước
local props: { Prop }? = nil

local function generate(): { Prop }
	local list: { Prop } = {}
	local seed = 20261225
	local function rand(): number
		seed = (seed * 48271) % 2147483647
		return seed / 2147483647
	end
	local houses: { { number } } = {}
	for _, st in WorldLayout.Structures do
		if st.region == "RungTre" then
			table.insert(houses, { st.x, st.z })
		end
	end
	local trailDistance = WorldLayout.trailDistance
	-- chỗ trống cho cây: khô, thoải, cách trảng, đường mòn, cổng, nhà, sân
	local function free(x: number, z: number, clearingGap: number, trailGap: number): boolean
		if BambooLayout.groundAt(x, z) < WATER + 1.6 then
			return false
		end
		for _, c in clearings do
			if (x - c.x) ^ 2 + (z - c.z) ^ 2 < (c.r + clearingGap) ^ 2 then
				return false
			end
		end
		if sqrt((x - arena.x) ^ 2 + (z - arena.z) ^ 2) < arena.radius + BambooLayout.ArenaRim + 16 then
			return false
		end
		for _, g in BambooLayout.Gates do
			if (x - g.x) ^ 2 + (z - g.z) ^ 2 < 100 then
				return false
			end
		end
		for _, h in houses do
			if (x - h[1]) ^ 2 + (z - h[2]) ^ 2 < 22 * 22 then
				return false
			end
		end
		if trailDistance(x, z) < trailGap then
			return false
		end
		return slopeAt(x, z) < 0.5
	end
	local function add(kind: string, x: number, z: number, s: number, solid: number?, area: string?)
		table.insert(list, { kind = kind, x = x, z = z, yaw = rand() * 6.283, s = s, area = area or BambooLayout.areaAt(x, z), solid = solid })
	end
	local function ring(c: Clearing, gap: number, spread: number, step: number, fn: (x: number, z: number, k: number) -> ())
		local n = floor(2 * math.pi * (c.r + gap + spread / 2) / step)
		for k = 1, n do
			local a = (k + rand() * 0.6) / n * 2 * math.pi
			local d = c.r + gap + rand() * spread
			fn(c.x + math.sin(a) * d, c.z + math.cos(a) * d, k)
		end
	end
	-- 1. Tường tre quanh mỗi trảng: thấp và thưa ở Bìa Rừng, cao vút và thưa hơn ở Rừng Sâu (camera không bị thân tre che)
	for _, c in clearings do
		ring(c, 4, 7, if c.area == "RungSau" then 9 else 6, function(x, z, k)
			if not free(x, z, 3, 4) then
				return
			end
			if c.area == "BiaRung" then
				add(if k % 3 == 0 then "Shoot" else "Clump", x, z, 0.55 + rand() * 0.3, nil, c.area)
			elseif c.area == "SuoiDomDom" then
				add(if k % 4 == 0 then "Shoot" else "Clump", x, z, 0.65 + rand() * 0.3, nil, c.area)
			elseif k % 5 == 0 then
				add("Broken", x, z, 0.9 + rand() * 0.3, nil, c.area)
			elseif rand() < 0.75 then
				add("Old", x, z, 0.85 + rand() * 0.3, nil, c.area)
			end
		end)
	end
	-- 2. Rừng nền giữa các trảng: lưới 17 stud lệch ngẫu nhiên, đậm dần theo khu
	local density = { BiaRung = 0.42, SuoiDomDom = 0.5, RungSau = 0.7 }
	for gx = 440, 1010, 17 do
		for gz = 720, 1235, 17 do
			local x, z = gx + (rand() - 0.5) * 12, gz + (rand() - 0.5) * 12
			local area = BambooLayout.areaAt(x, z)
			local near = 1e9
			for _, c in clearings do
				near = math.min(near, sqrt((x - c.x) ^ 2 + (z - c.z) ^ 2) - c.r)
			end
			if near < 70 and free(x, z, 16, 5) and rand() < (density[area or ""] or 0.3) then
				local a = area or "BiaRung"
				if a == "RungSau" then
					add(if rand() < 0.2 then "Broken" else "Old", x, z, 0.9 + rand() * 0.5, nil, a)
				else
					add("Clump", x, z, 0.8 + rand() * 0.5, nil, a)
				end
			end
		end
	end
	-- 3. Đá rêu (đặc), măng non dọc đường mòn, gai ác mộng ở Rừng Sâu
	local plan: { { any } } = { { "BiaRung", "Rock", 8 }, { "SuoiDomDom", "Rock", 16 }, { "RungSau", "Rock", 30 }, { "BiaRung", "Shoot", 70 }, { "SuoiDomDom", "Shoot", 30 }, { "RungSau", "Thorn", 22 } }
	for _, p in plan do
		local made, tries = 0, 0
		local cs: { Clearing } = {}
		for _, c in clearings do
			if c.area == p[1] then
				table.insert(cs, c)
			end
		end
		while made < p[3] and tries < p[3] * 60 do
			tries += 1
			local c = cs[1 + floor(rand() * #cs)]
			local a, d = rand() * 6.283, c.r + 6 + rand() * 24
			local x, z = c.x + math.sin(a) * d, c.z + math.cos(a) * d
			if free(x, z, 5, if p[2] == "Shoot" then 3 else 6) then
				made += 1
				if p[2] == "Rock" then
					local s = 0.7 + rand() * 0.8
					add("Rock", x, z, s, 3.2 * s, p[1])
				else
					add(p[2], x, z, 0.8 + rand() * 0.5, nil, p[1])
				end
			end
		end
	end
	-- 4. Rào tre bản làng hai bên cổng Bìa Rừng, chừa lối đường mòn
	local gate = BambooLayout.Gates.BiaRung
	for _, side in { -1, 1 } do
		for k = 0, 4 do
			local x, z = gate.x + side * (16 + k * 8), gate.z - 8
			if BambooLayout.groundAt(x, z) > WATER + 2 and trailDistance(x, z) > 4 and slopeAt(x, z) < 0.4 then
				table.insert(list, { kind = "Fence", x = x, z = z, yaw = 0, s = 1, area = "BiaRung" })
			end
		end
	end
	-- 5. Mốc nhìn từ xa: đa cổ thụ ở cổng Bìa Rừng, tháp đèn ở cầu tre, tháp tím ở lối lên Rừng Sâu
	table.insert(list, { kind = "Banyan", x = gate.x - 24, z = gate.z + 6, yaw = 1.2, s = 1, area = "BiaRung", solid = 3 })
	table.insert(list, { kind = "TotemWarm", x = 800, z = 856, yaw = 0, s = 1, area = "SuoiDomDom" })
	table.insert(list, { kind = "TotemPurple", x = 752, z = 984, yaw = 0, s = 1.1, area = "RungSau" })
	-- 6. Đèn lồng treo dọc đường mòn ở Suối Đom Đóm và quanh cầu; hai cột ở cổng Bìa Rừng
	for _, tr in WorldLayout.Trails do
		if tr.id == "BiaSuoi" or tr.id == "BenSuoi" then
			local travelled = 0
			for i = 1, #tr.pts - 1 do
				local p0, p1 = tr.pts[i], tr.pts[i + 1]
				local dx, dz = p1[1] - p0[1], p1[2] - p0[2]
				local len = sqrt(dx * dx + dz * dz)
				local nx, nz = -dz / len, dx / len
				local d = 8 - travelled % 22
				if d < 0 then
					d += 22
				end
				while d < len do
					local side = if floor((travelled + d) / 22) % 2 == 0 then 1 else -1
					local x, z = p0[1] + dx / len * d + nx * side * 4.2, p0[2] + dz / len * d + nz * side * 4.2
					if BambooLayout.groundAt(x, z) > WATER + 2 then
						table.insert(list, { kind = "Lamp", x = x, z = z, yaw = math.atan2(nx * side, nz * side), s = 1, area = "SuoiDomDom" })
					end
					d += 22
				end
				travelled += len
			end
		end
	end
	for _, side in { -1, 1 } do
		table.insert(list, { kind = "Lamp", x = gate.x + side * 9, z = gate.z, yaw = if side > 0 then -1.57 else 1.57, s = 1, area = "BiaRung" })
	end
	-- 7. Hoa nở khi vùng được thanh tẩy: quanh rìa trảng
	for _, c in clearings do
		ring(c, 1, 14, 3.4, function(x, z, k)
			if free(x, z, 0.5, 2) and rand() < 0.55 then
				add("Flower", x, z, 0.8 + rand() * 0.5, nil, c.area)
			end
		end)
	end
	return list
end

-- Danh sách cây cối. Khóm tre, đá, cây to có vòng đặc (solid) được ghi vào bảng vật cản của walkable.
function BambooLayout.props(): { Prop }
	local ready: { Prop } = props or generate()
	if not props then
		props = ready
		for _, p in ready do
			local r = p.solid or (if p.kind == "Clump" or p.kind == "Old" then 1.1 * p.s else nil)
			if r then
				BambooLayout.addSolid(p.x, p.z, r)
			end
		end
	end
	return ready
end

-- Biển chỉ cấp: ở mỗi cổng và đầu mỗi lối giữa hai khu
BambooLayout.Signs = {
	{ area = "BiaRung", x = 579, z = 782, yaw = 0.2 },
	{ area = "BiaRung", x = 700, z = 812, yaw = -1.2 },
	{ area = "SuoiDomDom", x = 803, z = 892, yaw = 1.0 },
	{ area = "RungSau", x = 790, z = 975, yaw = 0.3 },
	{ area = "SanMocTinh", x = 749, z = 1100, yaw = -1.0 },
} :: { { area: string, x: number, z: number, yaw: number } }

-- Đi bộ được: có đất khô, không dốc quá 0,7, không trong vật cản (cây, đá, nhà)
function BambooLayout.walkable(x: number, z: number): boolean
	BambooLayout.props()
	if BambooLayout.groundAt(x, z) < WATER then
		return false
	end
	if slopeAt(x, z) > 0.7 then
		return false
	end
	local list = grid[cellKey(floor(x / CELL), floor(z / CELL))]
	if list then
		for _, s in list do
			if (x - s[1]) ^ 2 + (z - s[2]) ^ 2 < s[3] * s[3] then
				return false
			end
		end
	end
	return true
end

return BambooLayout
