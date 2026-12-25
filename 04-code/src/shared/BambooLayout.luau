--!strict
-- BambooLayout: bản đồ chơi của rừng tre (3 khu + sân Mộc Tinh) bằng số thuần. Đọc từ WorldLayout.Bamboo.
-- Server (sinh quái), client (hiện quái, dựng cảnh) và bài kiểm tra dùng chung. Chạy được bằng lune.
local WorldLayout: any = if game
	then require(game:GetService("ReplicatedStorage").DBB.WorldLayout)
	else (require :: any)("./WorldLayout")

local BambooLayout = {}

export type Area = { id: string, vi: string, en: string, x: number, z: number, radius: number, levelMin: number, levelMax: number }
export type Spawn = { area: string, kind: string, x: number, y: number, z: number, radius: number, count: number, levelMin: number, levelMax: number }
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
local ent = { x = BAM.arenaDoor.x - arena.x, z = BAM.arenaDoor.z - arena.z }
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

-- Cổng dịch chuyển: chỗ đứng khi tới, yaw là hướng nhìn vào trảng đầu của khu (sân: nhìn vào tâm).
-- Cách tâm trảng gần nhất ít nhất 45 stud: 25 stud quanh cổng là vùng an toàn, quái không sinh trong 35 stud (MobService).
local function gate(x: number, z: number, toX: number, toZ: number): Gate
	return { x = x, y = BambooLayout.groundAt(x, z), z = z, yaw = atan2(toX - x, toZ - z) }
end
local entr = BambooLayout.ArenaEntrance
BambooLayout.Gates = {
	BiaRung = gate(566, 776, 602, 817),
	SuoiDomDom = gate(723, 829, 765, 850),
	RungSau = gate(789, 970, 795, 1015),
	SanMocTinh = gate(arena.x + entr.dx * (arena.radius - 4), arena.z + entr.dz * (arena.radius - 4), arena.x, arena.z),
} :: { [string]: Gate }

-- Quái sinh ở trảng, cấp tăng dần theo quãng đường mòn từ cổng của khu. Tổng 54 con cùng lúc (Bìa Rừng 18, Suối 18, Rừng Sâu 18 gồm 4 tinh anh).
-- Chỗ sinh cách mép trảng 5 stud. y là mặt đất thật.
type Row = { kind: string, count: number, lo: number, hi: number }
local function row(kind: string, count: number, lo: number, hi: number): Row
	return { kind = kind, count = count, lo = lo, hi = hi }
end
local ROWS: { Row } = {
	row("MangTinh", 3, 1, 2), row("MangTinh", 4, 3, 4), row("MangTinh", 4, 2, 3), row("MangTinh", 3, 4, 5), row("MangTinh", 3, 6, 7),
	row("CuMoc", 4, 7, 8), row("CuMoc", 4, 8, 9), row("CuMoc", 4, 10, 11), row("CuMoc", 3, 11, 13), row("CuMoc", 3, 12, 14),
	row("TreGay", 3, 14, 15), row("TreGay", 3, 15, 16), row("TreGay", 3, 16, 17), row("TreGay", 3, 18, 20), row("TreGay", 2, 17, 18),
}
local spawns: { Spawn } = {}
-- Con đầu tiên người mới gặp: cấp 1, đứng một mình cách cổng Bìa Rừng 40 stud, ngay giữa tầm nhìn
do
	local g, c = BambooLayout.Gates.BiaRung, clearings[1]
	table.insert(spawns, { area = "BiaRung", kind = "MangTinh", x = g.x + math.sin(g.yaw) * 40, y = c.y, z = g.z + math.cos(g.yaw) * 40, radius = 3, count = 1, levelMin = 1, levelMax = 1 })
end
for i, c in clearings do
	local w = ROWS[i]
	table.insert(spawns, { area = c.area, kind = w.kind, x = c.x, y = c.y, z = c.z, radius = c.r - 5, count = w.count, levelMin = w.lo, levelMax = w.hi })
end
-- Tinh anh Tre Trăm Đốt: một con ở bốn trong năm trảng Rừng Sâu (trừ trảng đầu tiên)
for i = 12, 15 do
	local c, w = clearings[i], ROWS[i]
	table.insert(spawns, { area = c.area, kind = "TreTramDot", x = c.x, y = c.y, z = c.z, radius = c.r - 5, count = 1, levelMin = math.max(w.lo, 16), levelMax = math.max(w.hi, 16) })
end
BambooLayout.Spawns = spawns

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
for _, s in WorldLayout.Structures do
	if s.region == "RungTre" then
		BambooLayout.addSolid(s.x, s.z, 15) -- nhà sàn 24 x 18
	end
end

-- Cảnh nhớ đời của từng khu: công trình lớn đặt cố định. solids: vòng chặn { ngang, dọc, bán kính } theo hướng của vật
export type Landmark = { mesh: string, leaf: string?, x: number, z: number, yaw: number, s: number, solids: { { number } } }
local function ahead(g: Gate, along: number, side: number): (number, number)
	return g.x + math.sin(g.yaw) * along + math.cos(g.yaw) * side, g.z + math.cos(g.yaw) * along - math.sin(g.yaw) * side
end
BambooLayout.Landmarks = {} :: { Landmark }
do
	local bia, sau = BambooLayout.Gates.BiaRung, BambooLayout.Gates.RungSau
	local x, z = ahead(bia, 34, 0)
	table.insert(BambooLayout.Landmarks, { mesh = "BamGreatGate", leaf = "BamGreatGateLeaf", x = x, z = z, yaw = bia.yaw, s = 1, solids = { { -20, 0, 6 }, { 20, 0, 6 }, { -25, 1, 4.5 }, { 25, 1, 4.5 } } })
	for _, side in { -22, 22 } do -- đôi nghê đá chầu lối vào Rừng Sâu, nhìn về người vừa tới
		x, z = ahead(sau, 26, side)
		table.insert(BambooLayout.Landmarks, { mesh = "BamGuardian", x = x, z = z, yaw = sau.yaw + side * 0.012, s = 1, solids = { { 0, 0, 5.5 } } })
	end
	-- miếu cổ bên trảng sâu nhất, cửa nhìn ra trảng
	table.insert(BambooLayout.Landmarks, { mesh = "BamShrine", x = 671, z = 1007, yaw = atan2(671 - 705, 1007 - 1020), s = 1, solids = { { 0, 0, 9.5 } } })
	-- vách đá đầu suối, thác đổ qua khe giữa (nước ở WorldLayout.Waterfalls)
	for _, r in { { 819, 738, 2.1, 0.4 }, { 852, 736, 2.3, 2.6 }, { 835, 727, 2.5, 1.5 }, { 806, 748, 1.2, 4 }, { 866, 750, 1.3, 5.2 }, { 826, 757, 0.55, 1 }, { 846, 760, 0.6, 3 } } do
		table.insert(BambooLayout.Landmarks, { mesh = "BamBoulder", x = r[1], z = r[2], yaw = r[4], s = r[3], solids = { { 0, 0, 8 * r[3] } } })
	end
	-- tám thân cổ thụ chết khổng lồ vây sân Mộc Tinh, chừa lối vào
	for k = 1, 8 do
		local a = math.atan2(BambooLayout.ArenaEntrance.dx, BambooLayout.ArenaEntrance.dz) + (k - 0.5) / 8 * 2 * math.pi
		table.insert(BambooLayout.Landmarks, { mesh = "BamPillar", x = arena.x + math.sin(a) * 104, z = arena.z + math.cos(a) * 104, yaw = a, s = 0.95 + 0.06 * (k % 3), solids = { { 0, 0, 13 } } })
	end
	-- thân tre đổ bắc qua suối phía hạ lưu cầu tre
	table.insert(BambooLayout.Landmarks, { mesh = "BamLog", x = 844, z = 918, yaw = 0.35, s = 1, solids = {} })
end
for _, m in BambooLayout.Landmarks do
	local c, sn = math.cos(m.yaw), math.sin(m.yaw)
	for _, k in m.solids do
		BambooLayout.addSolid(m.x + k[1] * c + k[2] * sn, m.z - k[1] * sn + k[2] * c, k[3])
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
	-- 30 stud quanh cổng và lối nhìn từ cổng ra trảng đầu luôn trống (camera sau lưng người vừa tới không bị che)
	local function nearGate(x: number, z: number): boolean
		for id, g in BambooLayout.Gates do
			local dx, dz = x - g.x, z - g.z
			if dx * dx + dz * dz < 31 * 31 then
				return true
			end
			local fx, fz = math.sin(g.yaw), math.cos(g.yaw)
			local along = dx * fx + dz * fz
			if id ~= "SanMocTinh" and along > 0 and along < 62 and math.abs(dx * fz - dz * fx) < 11 then
				return true
			end
		end
		return false
	end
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
		if nearGate(x, z) then
			return false
		end
		for _, h in houses do
			if (x - h[1]) ^ 2 + (z - h[2]) ^ 2 < 22 * 22 then
				return false
			end
		end
		if trailDistance(x, z) < trailGap then
			return false
		end
		for _, m in BambooLayout.Landmarks do
			for _, k in m.solids do
				if (x - m.x - k[1] * math.cos(m.yaw)) ^ 2 + (z - m.z + k[1] * math.sin(m.yaw)) ^ 2 < (k[3] + 3) ^ 2 then
					return false
				end
			end
		end
		return slopeAt(x, z) < 0.5
	end
	local function add(kind: string, x: number, z: number, s: number, solid: number?, area: string?, yaw: number?)
		table.insert(list, { kind = kind, x = x, z = z, yaw = yaw or rand() * 6.283, s = s, area = area or BambooLayout.areaAt(x, z), solid = solid })
	end
	local function ring(c: Clearing, gap: number, spread: number, step: number, fn: (x: number, z: number, k: number) -> ())
		local n = floor(2 * math.pi * (c.r + gap + spread / 2) / step)
		for k = 1, n do
			local a = (k + rand() * 0.6) / n * 2 * math.pi
			local d = c.r + gap + rand() * spread
			fn(c.x + math.sin(a) * d, c.z + math.cos(a) * d, k)
		end
	end
	-- Vật cao: Wall là khóm năm thân 38-86 stud, Tall và Old là tre khổng lồ 112 và 134 stud. Ngọn ngả về hướng -Z của vật.
	local TRUNK = { Wall = 2.8, Tall = 2.2, Old = 2.8, Broken = 2.4 } :: { [string]: number }
	local brook = BAM.brooks[1]
	local function tree(kind: string, x: number, z: number, s: number, area: string, yaw: number)
		for i = 1, 2 do -- đoạn suối từ cầu tre lên thác để trống cho thấy thác
			local p0, p1 = brook[i], brook[i + 1]
			local dx, dz = p1[1] - p0[1], p1[2] - p0[2]
			local u = math.clamp(((x - p0[1]) * dx + (z - p0[2]) * dz) / (dx * dx + dz * dz), 0, 1)
			if (x - p0[1] - dx * u) ^ 2 + (z - p0[2] - dz * u) ^ 2 < 18 * 18 then
				return
			end
		end
		add(kind, x, z, s, TRUNK[kind] * s, area, yaw)
	end
	-- 1. Vách tre quanh mỗi trảng: vòng trong khóm vừa xen tre khổng lồ, vòng ngoài toàn cây lớn; ngọn ngả vào trảng thành vòm
	for _, c in clearings do
		local deep = c.area == "RungSau"
		for lap, spec in { { 7, 8.4 }, { 17, 10.5 }, { 28, 14 } } do
			local r = c.r + spec[1]
			local n = floor(2 * math.pi * r / spec[2])
			for k = 1, n do
				local a = (k + lap * 0.5 + (rand() - 0.5) * 0.4) / n * 2 * math.pi
				local d = r + (rand() - 0.5) * 3
				local x, z = c.x + math.sin(a) * d, c.z + math.cos(a) * d
				local pick, turn = rand(), a + (rand() - 0.5) * 0.6
				if free(x, z, 5.5, 5.5) then
					local kind = if lap == 1 then (if pick < 0.62 then "Wall" elseif pick < 0.9 then "Tall" else "Old") elseif pick < 0.3 then "Wall" elseif pick < 0.62 then "Tall" else "Old"
					if deep and pick > 0.42 and pick < 0.5 then
						kind = "Broken"
					end
					tree(kind, x, z, 0.85 + rand() * 0.3, c.area, turn)
				end
			end
		end
	end
	-- Rừng khép quanh sân Mộc Tinh, phía sau viền rễ
	for lap, spec in { { 101, 9.5 }, { 113, 11 }, { 126, 15 } } do
		local n = floor(2 * math.pi * spec[1] / spec[2])
		for k = 1, n do
			local a = (k + lap * 0.5 + (rand() - 0.5) * 0.3) / n * 2 * math.pi
			local d = spec[1] + (rand() - 0.5) * 4
			local x, z = arena.x + math.sin(a) * d, arena.z + math.cos(a) * d
			if free(x, z, 14, 6) then
				tree(if (k + lap) % 3 == 0 then "Tall" elseif (k + lap) % 4 == 0 then "Wall" else "Old", x, z, 1 + rand() * 0.25, "RungSau", a)
			end
		end
	end
	-- 2. Rừng nền giữa các trảng: lưới 17 stud lệch ngẫu nhiên, đậm dần theo khu
	local density = { BiaRung = 0.6, SuoiDomDom = 0.62, RungSau = 0.8 }
	for gx = 440, 1010, 17 do
		for gz = 720, 1235, 17 do
			local x, z = gx + (rand() - 0.5) * 12, gz + (rand() - 0.5) * 12
			local area = BambooLayout.areaAt(x, z)
			local near = 1e9
			for _, c in clearings do
				near = math.min(near, sqrt((x - c.x) ^ 2 + (z - c.z) ^ 2) - c.r)
			end
			if near < 80 and free(x, z, 34, 8) and rand() < (density[area or ""] or 0.45) then
				local pick = rand()
				tree(if pick < 0.12 and area == "RungSau" then "Broken" elseif pick < 0.34 then "Wall" elseif pick < 0.66 then "Tall" else "Old", x, z, 0.95 + rand() * 0.3, area or "BiaRung", rand() * 6.283)
			end
		end
	end
	-- Tre cổ thụ cao trên 200 stud vây bản nhà sàn: nhà thành nhỏ xíu dưới gốc
	for k = 1, 60 do
		local a, d = rand() * 6.283, 48 + rand() * 62
		local x, z = BAM.village.x + math.sin(a) * d, BAM.village.z + math.cos(a) * d
		local clear = free(x, z, 12, 9)
		for _, p in list do
			clear = clear and (p.x - x) ^ 2 + (p.z - z) ^ 2 > 12 * 12
		end
		if clear then
			tree("Old", x, z, 1.35 + rand() * 0.3, "BiaRung", rand() * 6.283)
		end
	end
	-- 3. Đá rêu (đặc), măng non dọc đường mòn, gai ác mộng ở Rừng Sâu
	local plan: { { any } } = { { "BiaRung", "Rock", 8 }, { "SuoiDomDom", "Rock", 16 }, { "RungSau", "Rock", 30 }, { "BiaRung", "Shoot", 46 }, { "SuoiDomDom", "Shoot", 22 }, { "RungSau", "Thorn", 26 } }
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
	-- Tầng thấp chỉ để nhìn: bụi tre lùn, dương xỉ, cỏ, lá khô, rễ nổi. Không chặn đường, không lấn vào trảng.
	for _, c in clearings do
		for _, row: any in { { "RootLow", 3.2, 2.5, 19 }, { "Bush", 5, 10, 9 }, { "Fern", 1.2, 9, 4.6 }, { "Grass", 0.8, 7, 4 }, { "Litter", 1, 14, 9 }, { "Fern", 11, 14, 8 } } :: { { any } } do
			ring(c, row[2], row[3], row[4], function(x, z, k)
				if free(x, z, 0.5, if row[1] == "Bush" or row[1] == "RootLow" then 4.5 else 1) then
					add(row[1], x, z, 0.75 + rand() * 0.55, nil, c.area, if row[1] == "RootLow" then math.atan2(x - c.x, z - c.z) else nil)
				end
			end)
		end
	end
	for _, tr in WorldLayout.Trails do -- hai bên đường mòn trong rừng
		if tr.pts[1][1] >= 540 and tr.pts[1][2] >= 700 then
			for i = 1, #tr.pts - 1 do
				local p0, p1 = tr.pts[i], tr.pts[i + 1]
				local dx, dz = p1[1] - p0[1], p1[2] - p0[2]
				local len = sqrt(dx * dx + dz * dz)
				for t = 2, len, 3.4 do
					local side = if rand() < 0.5 then -1 else 1
					local off = side * (tr.width / 2 + 1.5 + rand() * 6)
					local x, z = p0[1] + dx * t / len - dz / len * off, p0[2] + dz * t / len + dx / len * off
					if free(x, z, 0.5, 1) and BambooLayout.areaAt(x, z) then
						local pick = rand()
						add(if pick < 0.34 then "Fern" elseif pick < 0.72 then "Grass" elseif pick < 0.86 then "Litter" else "Bush", x, z, 0.7 + rand() * 0.5)
					end
				end
			end
		end
	end
	-- Đá tảng lớn phủ rêu nằm sâu trong rừng
	for k = 1, 140 do
		local x, z = 540 + rand() * 440, 740 + rand() * 420
		if free(x, z, 15, 13) and rand() < 0.3 then
			local s = 0.6 + rand() * 0.6
			local clear = true
			for _, p in list do
				if (p.solid or 0) > 2 and (p.x - x) ^ 2 + (p.z - z) ^ 2 < (9 * s + 3) ^ 2 then
					clear = false
					break
				end
			end
			if clear then
				add("Boulder", x, z, s, 8.5 * s, nil)
			end
		end
	end
	-- 4. Rào tre bản làng: hai cánh cung hai bên cổng Bìa Rừng, cách cổng 34 stud
	local gate = BambooLayout.Gates.BiaRung
	for _, side in { -1, 1 } do
		for k = 0, 5 do
			local a = gate.yaw + side * (1.35 + k * 0.24)
			local x, z = gate.x + math.sin(a) * 34, gate.z + math.cos(a) * 34
			local open = BambooLayout.groundAt(x, z) > WATER + 2 and trailDistance(x, z) > 5 and slopeAt(x, z) < 0.4
			for _, h in houses do
				open = open and (x - h[1]) ^ 2 + (z - h[2]) ^ 2 > 17 * 17
			end
			if open then
				table.insert(list, { kind = "Fence", x = x, z = z, yaw = a, s = 1, area = "BiaRung" })
			end
		end
	end
	-- 5. Mốc nhìn từ xa: đa cổ thụ ở cổng Bìa Rừng, tháp đèn ở cầu tre, tháp tím ở lối lên Rừng Sâu
	table.insert(list, { kind = "Banyan", x = gate.x - 46, z = gate.z + 14, yaw = 1.2, s = 1, area = "BiaRung", solid = 3 })
	table.insert(list, { kind = "TotemWarm", x = 800, z = 856, yaw = 0, s = 1, area = "SuoiDomDom" })
	table.insert(list, { kind = "TotemPurple", x = 752, z = 984, yaw = 0, s = 1.1, area = "RungSau" })
	-- 6. Đèn lồng tre thưa dọc đường mòn Suối Đom Đóm: ngoài trảng, ngoài vùng cổng, lùi khỏi mép đường 4 stud
	for _, tr in WorldLayout.Trails do
		if tr.id == "BiaSuoi" or tr.id == "BenSuoi" then
			for i = 1, #tr.pts - 1 do
				local p0, p1 = tr.pts[i], tr.pts[i + 1]
				local dx, dz = p1[1] - p0[1], p1[2] - p0[2]
				local len = sqrt(dx * dx + dz * dz)
				local side = if i % 2 == 0 then 1 else -1
				local nx, nz = -dz / len * side, dx / len * side
				local x, z = (p0[1] + p1[1]) / 2 + nx * 7, (p0[2] + p1[2]) / 2 + nz * 7
				if free(x, z, 1, 3) then
					table.insert(list, { kind = "Lamp", x = x, z = z, yaw = math.atan2(nx, nz), s = 1, area = "SuoiDomDom" })
				end
			end
		end
	end
	for _, br in BambooLayout.Bridges do -- bốn đèn ở hai đầu cầu tre
		local ux, uz = math.sin(br.yaw), math.cos(br.yaw)
		for _, e in { -1, 1 } do
			for _, side in { -1, 1 } do
				local x, z = br.x + ux * e * (br.length / 2 + 1) + uz * side * 6, br.z + uz * e * (br.length / 2 + 1) - ux * side * 6
				if BambooLayout.groundAt(x, z) > WATER then
					table.insert(list, { kind = "Lamp", x = x, z = z, yaw = math.atan2(uz * side, -ux * side), s = 1, area = "SuoiDomDom" })
				end
			end
		end
	end
	-- 7. Hoa nở khi vùng được thanh tẩy: quanh rìa trảng
	for _, c in clearings do
		ring(c, 0.5, 8, 2.6, function(x, z, k)
			if free(x, z, 0.5, 2) and rand() < 0.7 then
				add("Flower", x, z, 1.1 + rand() * 0.8, nil, c.area)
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
			if p.solid then
				BambooLayout.addSolid(p.x, p.z, p.solid)
			end
		end
	end
	return ready
end

-- Khung cổng và biển chỉ cấp của mỗi khu: đứng hai bên lối nhìn, chếch trước người vừa tới 14 stud, quay mặt về họ.
-- Không đặt thẳng trước hay sau lưng vì sẽ che camera.
export type Stand = { area: string, x: number, z: number, yaw: number }
BambooLayout.Doors = {} :: { Stand }
BambooLayout.Signs = {
	{ area = "SanMocTinh", x = 738, z = 1108, yaw = atan2(738 - 765, 1108 - 1105) },
} :: { Stand }
for _, id in { "BiaRung", "SuoiDomDom", "RungSau" } do
	local g = BambooLayout.Gates[id]
	for side, list in { [-1] = BambooLayout.Signs, [1] = BambooLayout.Doors } :: { [number]: { Stand } } do
		local a = g.yaw - side * 1.1
		table.insert(list, { area = id, x = g.x + math.sin(a) * 15, z = g.z + math.cos(a) * 15, yaw = a })
	end
end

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
