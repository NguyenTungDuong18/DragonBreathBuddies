--!strict
-- BambooLayout: bản đồ chơi của rừng tre (3 khu + sân Mộc Tinh) bằng số thuần. Đọc từ WorldLayout.Bamboo.
-- Server (sinh quái), client (hiện quái, dựng cảnh) và bài kiểm tra dùng chung. Chạy được bằng lune.
-- Tính trong tọa độ gốc (WorldLayout.Source); cuối file dời cả rừng ra đảo của nó.
local World: any = if game
	then require(game:GetService("ReplicatedStorage").DBB.WorldLayout)
	else (require :: any)("./WorldLayout")
local Islands: any = if game
	then require(game:GetService("ReplicatedStorage").DBB.Islands)
	else (require :: any)("./Islands")
local WorldLayout: any = World.Source

local BambooLayout = {}

export type Area = { id: string, vi: string, en: string, x: number, z: number, radius: number, levelMin: number, levelMax: number }
export type Spawn = { area: string, kind: string, x: number, y: number, z: number, radius: number, count: number, levelMin: number, levelMax: number }
export type Gate = { x: number, y: number, z: number, yaw: number }
export type Clearing = { area: string, x: number, y: number, z: number, r: number }

local BAM = WorldLayout.Bamboo
local sqrt, atan2, floor = math.sqrt, math.atan2, math.floor

-- Mặt Terrain thật cao hơn landHeight 2 stud (đo 53 điểm bằng raycast trong Studio: trung bình +1,97, lệch tối đa 0,2)
BambooLayout.SurfaceOffset = WorldLayout.TerrainBias

local home = Islands.of(BAM.arena.x, BAM.arena.z)
local shiftX, shiftZ = home.x - home.ox, home.z - home.oz
-- cao độ của đảo thật (đã có bãi biển quanh mép)
function BambooLayout.groundAt(x: number, z: number): number
	return (World.landHeight(x + shiftX, z + shiftZ)) + BambooLayout.SurfaceOffset
end

-- Trảng đánh quái (sàn phẳng bán kính 40), có thêm cao độ mặt đất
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
-- Cách tâm trảng gần nhất ít nhất 74 stud: 25 stud quanh cổng là vùng an toàn, quái không sinh trong 35 stud (MobService).
local function gate(x: number, z: number, toX: number, toZ: number): Gate
	return { x = x, y = BambooLayout.groundAt(x, z), z = z, yaw = atan2(toX - x, toZ - z) }
end
local entr = BambooLayout.ArenaEntrance
BambooLayout.Gates = {
	BiaRung = gate(566, 776, 608, 845),
	SuoiDomDom = gate(768, 862, 775, 945),
	RungSau = gate(780, 1032, 800, 1110),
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
	local dx = BambooLayout.groundAt(x + 2, z) - BambooLayout.groundAt(x - 2, z)
	local dz = BambooLayout.groundAt(x, z + 2) - BambooLayout.groundAt(x, z - 2)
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
export type Landmark = { mesh: string, x: number, z: number, yaw: number, s: number, solids: { { number } } }
local function ahead(g: Gate, along: number, side: number): (number, number)
	return g.x + math.sin(g.yaw) * along + math.cos(g.yaw) * side, g.z + math.cos(g.yaw) * along - math.sin(g.yaw) * side
end
BambooLayout.Landmarks = {} :: { Landmark }
do
	local bia, sau = BambooLayout.Gates.BiaRung, BambooLayout.Gates.RungSau
	local x, z = ahead(bia, 34, 0)
	table.insert(BambooLayout.Landmarks, { mesh = "BamGreatGate", x = x, z = z, yaw = bia.yaw, s = 1, solids = { { -20, 0, 6 }, { 20, 0, 6 }, { -25, 1, 4.5 }, { 25, 1, 4.5 } } })
	for _, side in { -22, 22 } do -- đôi nghê đá chầu lối vào Rừng Sâu, nhìn về người vừa tới
		x, z = ahead(sau, 26, side)
		table.insert(BambooLayout.Landmarks, { mesh = "BamGuardian", x = x, z = z, yaw = sau.yaw + side * 0.012, s = 1, solids = { { 0, 0, 5.5 } } })
	end
	-- miếu cổ bên trảng sâu nhất, cửa nhìn ra trảng
	table.insert(BambooLayout.Landmarks, { mesh = "BamShrine", x = 735, z = 1152, yaw = atan2(735 - 700, 1152 - 1100), s = 1, solids = { { 0, 0, 9.5 } } })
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
	table.insert(BambooLayout.Landmarks, { mesh = "BamLog", x = 844, z = 918, yaw = 0.35, s = 1, solids = {} :: { { number } } })
end
-- Cụm rừng: mỗi loại là MỘT mesh (BamClump<tên>), gồm thân tre, tán, bụi, dương xỉ, đá. Số là các vòng chặn { ngang, dọc, bán kính };
-- art/bamboo/soft.py đọc chính bảng này và mọc thân tre bên trong từng vòng. Mặt trước (ngọn ngả ra) là -Z.
BambooLayout.Clumps = {
	Vach1 = { { -11.5, -1.6, 4 }, { -3.8, 1, 4.4 }, { 4.4, 0.6, 4 }, { 11.8, -1.8, 3.8 } }, -- tường rừng cong ôm trảng
	Vach2 = { { -10, 0, 4.4 }, { -1.4, 1.6, 4 }, { 8, -0.6, 4.6 } }, -- tường rừng có đá và rễ
	Day = { { -7.5, -3.5, 4.4 }, { 6, -4.5, 4.2 }, { 0, 4.5, 4.6 }, { 9.8, 4.6, 3.8 }, { -10, 5.4, 3.8 } }, -- cụm dày
	Thua = { { -6.5, 0.5, 4.2 }, { 7, 2.4, 3.8 } }, -- cụm thưa, nhiều dương xỉ
	Gay = { { -6, 0, 4.2 }, { 5, 3, 4 }, { 13, -2, 3.4 } }, -- tre khổng lồ gãy gục
	Da = { { 0, 0, 7.6 }, { 9.4, 2.2, 4.4 }, { -8.8, 3, 3.8 } }, -- bãi đá tảng rêu, tre mọc chen
	Hep = { { 0, 0, 4.2 } }, -- khóm hẹp, lấp chỗ chật giữa hai trảng
} :: { [string]: { { number } } }

-- Các vòng chặn { x, z, bán kính } của một cụm rừng, cây hoặc cảnh lớn, theo tọa độ thế giới
function BambooLayout.solidsOf(p: any): { { number } }
	local out: { { number } } = {}
	local c, sn = math.cos(p.yaw), math.sin(p.yaw)
	for _, k in p.solids or BambooLayout.Clumps[p.kind] or {} do
		table.insert(out, { p.x + (k[1] * c + k[2] * sn) * p.s, p.z + (k[2] * c - k[1] * sn) * p.s, k[3] * p.s })
	end
	if p.solid then
		table.insert(out, { p.x, p.z, p.solid })
	end
	return out
end

for _, m in BambooLayout.Landmarks do
	for _, k in BambooLayout.solidsOf(m) do
		BambooLayout.addSolid(k[1], k[2], k[3])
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
	-- 1. Cụm rừng (Clumps). Đặt được khi mọi vòng chặn của cụm nằm chỗ trống, không lấn vòng khác, nền dưới cụm gần phẳng.
	local brook = BAM.brooks[1]
	local taken: { { number } } = {}
	local function fits(kind: string, x: number, z: number, yaw: number, s: number): boolean
		local c, sn = math.cos(yaw), math.sin(yaw)
		local low: number, high: number = 1e9, -1e9
		for _, k in BambooLayout.Clumps[kind] do
			local px, pz, r = x + (k[1] * c + k[2] * sn) * s, z + (k[2] * c - k[1] * sn) * s, k[3] * s
			if not free(px, pz, r + 16.4, r + 13.4) then -- lá thấp vươn ra ngoài vòng tối đa 4 stud: còn cách mép trảng 12, cách tim đường 12
				return false
			end
			for i = 1, 2 do -- đoạn suối từ cầu tre lên thác để trống cho thấy thác
				local p0, p1 = brook[i], brook[i + 1]
				local dx, dz = p1[1] - p0[1], p1[2] - p0[2]
				local u = math.clamp(((px - p0[1]) * dx + (pz - p0[2]) * dz) / (dx * dx + dz * dz), 0, 1)
				if (px - p0[1] - dx * u) ^ 2 + (pz - p0[2] - dz * u) ^ 2 < 18 * 18 then
					return false
				end
			end
			for _, t in taken do
				if (px - t[1]) ^ 2 + (pz - t[2]) ^ 2 < (r + t[3] + 1) ^ 2 then
					return false
				end
			end
			local y: number = BambooLayout.groundAt(px, pz)
			low = math.min(low, y)
			high = math.max(high, y)
		end
		return high - low < 2.4
	end
	local SIZES = { 0.92, 1, 1.08 } -- vài cỡ cố định để máy dùng lại mesh
	local function clump(kinds: { string }, x: number, z: number, yaw: number, area: string?): boolean
		local s = SIZES[1 + floor(rand() * 3)]
		local first = floor(rand() * #kinds)
		for i = 1, #kinds do
			local kind = kinds[1 + (first + i) % #kinds]
			if fits(kind, x, z, yaw, s) then
				local c, sn = math.cos(yaw), math.sin(yaw)
				for _, k in BambooLayout.Clumps[kind] do
					table.insert(taken, { x + (k[1] * c + k[2] * sn) * s, z + (k[2] * c - k[1] * sn) * s, k[3] * s })
				end
				add(kind, x, z, s, nil, area, yaw)
				return true
			end
		end
		return false
	end
	-- Cây tre thần đứng riêng làm mốc đường: mỗi khu vài cây, nhìn thấy từ trảng bên
	for _, spot in { { 560, 915 }, { 655, 870 }, { 655, 965 }, { 740, 860 }, { 840, 820 }, { 970, 780 }, { 1020, 885 }, { 1110, 870 }, { 730, 1040 }, { 850, 1060 }, { 810, 1165 }, { 710, 1150 }, { 740, 1265 } } do
		for try = 0, 110 do -- xê dịch theo đường xoắn ốc tới chỗ trống gần nhất
			local x, z = spot[1] + math.sin(try * 2.4) * try * 0.6, spot[2] + math.cos(try * 2.4) * try * 0.6
			if free(x, z, 22.8, 19.8) then
				table.insert(taken, { x, z, 6.4 })
				add("Lone", x, z, 1, 6.4)
				break
			end
		end
	end
	-- Tường rừng quanh mỗi trảng, hai lớp: ngọn ngả vào trảng thành vòm
	for _, c in clearings do
		for lap, spec: any in { { 27, { "Da" } }, { 23, { "Vach1", "Vach2", "Gay", "Day", "Vach2" } }, { 22.4, { "Thua", "Hep" } }, { 46, { "Day", "Vach1", "Thua" } } } :: { { any } } do
			local r = c.r + spec[1]
			local n = floor(2 * math.pi * r / (if lap == 1 then 90 elseif lap == 4 then 34 else 5))
			if lap == 4 and c.area == "RungSau" then
				n = 0 -- trên cao nguyên một lớp tường đã kín, lớp ngoài chỉ tốn tam giác
			end
			local from = rand()
			for k = 1, n do
				local a = (k + from) / n * 2 * math.pi
				local tight = lap == 3
				clump(spec[2], c.x + math.sin(a) * (r - (if tight then 1.5 else 0)), c.z + math.cos(a) * (r - (if tight then 1.5 else 0)), a, c.area)
			end
		end
	end
	-- Rừng khép quanh sân Mộc Tinh, phía sau viền rễ
	for _, r in { 106, 124 } do
		local n = floor(2 * math.pi * r / 6)
		for k = 1, n do
			local a = k / n * 2 * math.pi
			clump(if r == 106 then { "Vach1", "Vach2" } else { "Day", "Vach1" }, arena.x + math.sin(a) * r, arena.z + math.cos(a) * r, a, "RungSau")
		end
	end
	-- 2. Dải rừng gộp phía ngoài: bít khoảng trời giữa các thân
	local bands: { { number } } = {}
	for step = 0, 2 do
		for gx = 300, 1240, 20 do
			for gz = 620, 1400, 20 do
				local x, z = gx + step * 6, gz + step * 6
				local near, face = 1e9, 0
				local function look(cx: number, cz: number, r: number)
					local d = sqrt((x - cx) ^ 2 + (z - cz) ^ 2) - r
					if d < near then
						near, face = d, math.atan2(x - cx, z - cz)
					end
				end
				for _, c in clearings do
					look(c.x, c.z, c.r)
				end
				look(arena.x, arena.z, arena.radius + 34)
				local open = near > 44 and near < 68
				for _, b in bands do
					open = open and (x - b[1]) ^ 2 + (z - b[2]) ^ 2 > 92 * 92
				end
				for t = -60, 60, 12 do -- không cắt ngang đường mòn, trảng, nhà, sân
					local px, pz = x + math.cos(face) * t, z - math.sin(face) * t
					local dx, dz = brook[3][1] - brook[1][1], brook[3][2] - brook[1][2] -- chừa khe thác
				local u = math.clamp(((px - brook[1][1]) * dx + (pz - brook[1][2]) * dz) / (dx * dx + dz * dz), 0, 1)
				open = open and (px - brook[1][1] - dx * u) ^ 2 + (pz - brook[1][2] - dz * u) ^ 2 > 34 * 34
				open = open and trailDistance(px, pz) > 14 and not nearGate(px, pz) and BambooLayout.groundAt(px, pz) > WATER + 1
					for _, h in houses do
						open = open and (px - h[1]) ^ 2 + (pz - h[2]) ^ 2 > 34 * 34
					end
					for _, c in clearings do
						open = open and (px - c.x) ^ 2 + (pz - c.z) ^ 2 > (c.r + 30) ^ 2
					end
					open = open and (px - arena.x) ^ 2 + (pz - arena.z) ^ 2 > (arena.radius + 50) ^ 2
				end
				if open then
					table.insert(bands, { x, z })
					table.insert(list, { kind = "Band", x = x, z = z, yaw = face, s = 1, area = BambooLayout.areaAt(x, z) or "BiaRung" })
				end
			end
		end
	end
	-- 3. Tầng thấp chỉ để nhìn: dải bụi viền trảng và hai bên đường mòn, chỗ chưa có cụm rừng. Không chặn đường.
	local function skirt(x: number, z: number, yaw: number, area: string?)
		for _, p in list do
			if (p.kind == "Skirt1" or p.kind == "Skirt2" or p.kind == "Skirt3") and (p.x - x) ^ 2 + (p.z - z) ^ 2 < 13 * 13 then
				return
			end
		end
		for _, t in { -6, 0, 6 } do
			if not free(x + math.cos(yaw) * t, z - math.sin(yaw) * t, 1.5, 3) then
				return
			end
		end
		add("Skirt" .. (1 + floor(rand() * 3)), x, z, SIZES[1 + floor(rand() * 3)], nil, area, yaw)
	end
	for _, c in clearings do
		local n = floor(2 * math.pi * (c.r + 7) / 15)
		for k = 1, n do
			local a = k / n * 2 * math.pi
			if rand() < 0.45 then -- từng quãng, không thành vòng kín
				skirt(c.x + math.sin(a) * (c.r + 7), c.z + math.cos(a) * (c.r + 7), a, c.area)
			end
		end
	end
	for _, tr in WorldLayout.Trails do
		if tr.pts[1][1] >= 540 and tr.pts[1][2] >= 700 then
			for i = 1, #tr.pts - 1 do
				local p0, p1 = tr.pts[i], tr.pts[i + 1]
				local dx, dz = p1[1] - p0[1], p1[2] - p0[2]
				local len = sqrt(dx * dx + dz * dz)
				for t = 7, len, 9 do
					for _, side in { -1, 1 } do
						local off = side * (tr.width / 2 + 4)
						local x, z = p0[1] + dx * t / len - dz / len * off, p0[2] + dz * t / len + dx / len * off
						if BambooLayout.areaAt(x, z) then
							skirt(x, z, math.atan2(-dz * side, dx * side))
						end
					end
				end
			end
		end
	end
	-- Măng khổng lồ ở Bìa Rừng, gai ác mộng ở Rừng Sâu
	for _, p: any in { { "BiaRung", "Shoot", 16 }, { "SuoiDomDom", "Shoot", 8 }, { "RungSau", "Thorn", 14 } } :: { { any } } do
		local cs: { Clearing } = {}
		for _, c in clearings do
			if c.area == p[1] then
				table.insert(cs, c)
			end
		end
		for k = 1, p[3] do
			for _ = 1, 60 do
				local c = cs[1 + k % #cs]
				local a, d = rand() * 6.283, c.r + 5.5 + rand() * 14
				local x, z = c.x + math.sin(a) * d, c.z + math.cos(a) * d
				local clear = free(x, z, 5, 4)
				for _, t in taken do
					clear = clear and (x - t[1]) ^ 2 + (z - t[2]) ^ 2 > (t[3] + 2.4) ^ 2
				end
				if clear then
					table.insert(taken, { x, z, 2.5 })
					add(p[2], x, z, 0.9 + rand() * 0.5, nil, p[1])
					break
				end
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
		ring(c, 0.5, 6, 7, function(x, z, k)
			if free(x, z, 0.5, 2) and rand() < 0.8 then
				add("Flower", x, z, 1.4 + rand() * 1, nil, c.area)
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
			for _, k in BambooLayout.solidsOf(p) do
				BambooLayout.addSolid(k[1], k[2], k[3])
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

-- ===== Dời ra đảo Rừng tre =====
local placed: any = table.clone(BambooLayout)
for key, value in BambooLayout :: any do
	if type(value) == "table" then
		placed[key] = Islands.moved(value, home)
	end
end
placed.Brooks = World.Bamboo.brooks -- điểm suối viết dạng { x, z }
for _, key in { "groundAt", "areaAt", "slopeAt", "walkable", "addSolid" } do
	local fn = (BambooLayout :: any)[key]
	placed[key] = function(x: number, z: number, ...)
		return fn(x - shiftX, z - shiftZ, ...)
	end
end
local movedProps: { Prop }? = nil
function placed.props(): { Prop }
	local ready: { Prop } = movedProps or Islands.moved(BambooLayout.props(), home)
	movedProps = ready
	return ready
end

return placed :: typeof(BambooLayout)
