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
BambooLayout.Arena = { x = arena.x, y = BAM.deepY + BambooLayout.SurfaceOffset, z = arena.z, radius = arena.radius }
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

-- Vật cản đứng (tròn): đá rêu, gốc, nhà sàn... x, z, bán kính. Chia ô 32 stud để tra nhanh.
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

local WATER = WorldLayout.SeaLevel + 0.8 -- mặt đất thật thấp hơn mức này là nước hoặc bờ nước
-- Đi bộ được: có đất khô, không dốc quá 0,7, không trong vật cản (cây, đá, nhà)
function BambooLayout.walkable(x: number, z: number): boolean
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
