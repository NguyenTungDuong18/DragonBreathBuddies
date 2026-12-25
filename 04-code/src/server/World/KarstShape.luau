--!strict
-- KarstShape: công thức hình núi đá vôi, bãi thấp và Động Ngọc. Thuần toán, không dùng API Roblox.
-- depth(islet, x, y, z) > 0 là trong đá, < 0 là ngoài; trị số gần bằng khoảng cách tới mặt đá (stud).
type Layout = typeof(require(game:GetService("ReplicatedStorage").DBB.WorldLayout))
local WorldLayout: Layout = if game
	then require(game:GetService("ReplicatedStorage").DBB.WorldLayout)
	else (require :: any)("../../shared/WorldLayout") -- chạy bằng lune

local KarstShape = {}

export type Column = { x: number, z: number, radius: number, height: number, stretch: number?, angle: number?, leanX: number?, leanZ: number? }
export type Hole = { angle: number, y: number, halfWidth: number, halfHeight: number }
type Comp = { kind: string, step: number }
export type Islet = {
	name: string,
	kind: string?,
	x: number,
	z: number,
	reach: number,
	top: number,
	seed: number,
	columns: { Column },
	hole: Hole?,
	sand: boolean?,
}

local SEA = WorldLayout.SeaLevel
local noise = math.noise
KarstShape.BOTTOM = -12
KarstShape.ISLETS = WorldLayout.Islets :: { Islet }

local function smoothMax(a: number, b: number, k: number): number
	local h = math.clamp(0.5 + 0.5 * (b - a) / k, 0, 1)
	return a + (b - a) * h + k * h * (1 - h)
end

local function columnDepth(c: Column, cx: number, cz: number, baseSeed: number, x: number, y: number, z: number): number
	local up = y - SEA
	local h = math.max(0, up / c.height)
	if h > 1.15 then
		return -8
	end
	local dx, dz = x - cx - (c.leanX or 0) * up, z - cz - (c.leanZ or 0) * up
	local stretch = c.stretch
	if stretch then
		local ca, sa = math.cos(c.angle or 0), math.sin(c.angle or 0)
		dx, dz = (dx * ca + dz * sa) / stretch, -dx * sa + dz * ca
	end
	local d = math.sqrt(dx * dx + dz * dz)
	if d > c.radius * 1.9 + 8 then
		return c.radius * 1.5 - d -- xa hẳn: khỏi tính nhiễu
	end
	local ux, uz = if d > 1e-3 then dx / d else 1, if d > 1e-3 then dz / d else 0
	local seed = baseSeed + c.x * 0.37
	-- Vách gần thẳng đứng, đỉnh tròn, hơi phình ở lưng chừng, chân thắt lại vì sóng ăn mòn
	local profile = math.sqrt(math.max(0, 1 - math.min(1, h) ^ 3.4)) * (0.9 + 0.18 * math.sin(math.min(1, h) * math.pi))
	local notch = 1 - 0.34 * math.exp(-(((up - 2) / 5) ^ 2))
	-- Múi lớn, rãnh dọc do mưa, và gờ ngang của các lớp đá
	local lobes = noise(ux * 1.3 + seed, uz * 1.3, y * 0.014) * 0.5
	local flutes = noise(ux * 4.2 + seed, uz * 4.2, y * 0.02 + 7) * 0.36
	local ledges = noise(seed, y * 0.11, ux * 0.8 + uz * 0.6) * 0.3
	local radius = c.radius * profile * notch * (1 + lobes + flutes + ledges)
	local depth = radius - d
	if h > 0.75 then
		depth = math.min(depth, (1 - h) * c.height + 3 * noise(x * 0.06, z * 0.06, seed)) -- đỉnh không nhọn như kim
	end
	return depth
end

-- ===== Động Ngọc =====
local cave = WorldLayout.Cave

local function capsule(h: { number }, x: number, y: number, z: number): number
	local ax, ay, az = h[1], h[2], h[3]
	local dx, dy, dz = h[4] - ax, h[5] - ay, h[6] - az
	local t = math.clamp(((x - ax) * dx + (y - ay) * dy + (z - az) * dz) / (dx * dx + dy * dy + dz * dz), 0, 1)
	local px, py, pz = x - ax - dx * t, y - ay - dy * t, z - az - dz * t
	return h[7] + (h[8] - h[7]) * t - math.sqrt(px * px + py * py + pz * pz)
end

-- Cao độ nền động: bằng phẳng để đi bộ, thoai thoải lên phía vách
local function benchAt(x: number, z: number): number
	local away = math.max(0, math.abs(x - WorldLayout.riverX(z)) - 17)
	return 2.4 + math.min(away * 0.09, 3) + 1.2 * noise(x * 0.05, z * 0.05, 3.3)
end

-- > 0: khoảng không trong động (stud tới vách), < 0: đá
function KarstShape.hollow(x: number, y: number, z: number): number
	local air = -40
	for _, h in cave.hollows do
		local d = capsule(h, x, y, z)
		if d > air - 9 then
			air = smoothMax(air, d, 9)
		end
	end
	for _, s in cave.skylights do
		if y > s.from then
			local dx, dz = x - s.x, z - s.z
			air = smoothMax(air, s.radius + (y - s.from) * 0.03 - math.sqrt(dx * dx + dz * dz), 6)
		end
	end
	if air < -14 then
		return air
	end
	-- Vách gồ ghề kiểu nhũ đá: sóng lớn và rãnh dọc
	air -= 5 * noise(x * 0.045, y * 0.05, z * 0.045 + 9) + 2.2 * noise(x * 0.16, y * 0.035, z * 0.16) + 1
	for _, p in cave.pillars do
		local dx, dz = x - p.x, z - p.z
		-- Eo thắt ở giữa như hai nhũ đá gặp nhau
		local r = p.radius * (0.72 + 0.62 * ((y - 40) / 42) ^ 2) * (1 + 0.35 * noise(y * 0.12, p.x, dx * 0.1))
		air = math.min(air, math.sqrt(dx * dx + dz * dz) - r)
	end
	local river = 13 + 2 * noise(z * 0.06, 5.5, 0) - math.abs(x - WorldLayout.riverX(z))
	air = math.min(air, math.max(y - benchAt(x, z), math.min(river, y + 10)))
	if z > -300 and z < -214 then
		air = math.max(air, math.min(river, y + 10, 6 - y)) -- sông chảy ra tới biển
	end
	return air
end

local massif = WorldLayout.Massif
local function massifDepth(x: number, y: number, z: number, seed: number): number
	local best = -60
	for i, c in massif.columns do
		local d = columnDepth(c, c.x, c.z, seed + i * 3.7, x, y, z)
		if d > -7.5 and d > best - 9 then -- d = -8 là "trên đỉnh cột": không cộng dồn, nếu không nhiều cột sẽ nâng thành một tấm phẳng giữa trời
			best = smoothMax(best, d, 9)
		end
	end
	if best <= -4 then
		return best
	end
	-- Mép vùng ghi luôn là không khí
	best = math.min(best, x - massif.minX - 5, massif.maxX - x - 5, z - massif.minZ - 5, massif.maxZ - z - 5)
	return math.min(best, -KarstShape.hollow(x, y, z))
end

local function domeDepth(c: Column, islet: Islet, x: number, y: number, z: number): number
	local dx, dz = x - islet.x - c.x, z - islet.z - c.z
	local d = math.sqrt(dx * dx + dz * dz)
	local r = c.radius * (1 + 0.45 * noise(dx / (d + 1) * 1.1 + islet.seed, dz / (d + 1) * 1.1, 0))
	local t = d / r
	return SEA + c.height * (1 - t * t) - y
end

-- ===== Đất liền: bản đồ cao độ trong WorldLayout, trừ các hang xuyên núi =====
local function tunnelAir(list: { any }, x: number, y: number, z: number): number
	local air = -100
	for _, t in list do
		local dx, dy, dz = t.bx - t.ax, t.by - t.ay, t.bz - t.az
		local u = math.clamp(((x - t.ax) * dx + (y - t.ay) * dy + (z - t.az) * dz) / (dx * dx + dy * dy + dz * dz), 0, 1)
		local px, py, pz = x - t.ax - dx * u, y - t.ay - dy * u, z - t.az - dz * u
		air = math.max(air, t.r - math.sqrt(px * px + py * py + pz * pz) + 1.5 * noise(x * 0.09, y * 0.09, z * 0.09))
	end
	return air
end

KarstShape.tunnelAir = tunnelAir
-- Các hang chạm vào ô này (thường là rỗng)
function KarstShape.tunnelsNear(islet: Islet): { any }
	local list = {}
	for _, t in WorldLayout.Tunnels do
		local r = t.r + 6
		if math.max(t.ax, t.bx) + r > islet.x - islet.reach and math.min(t.ax, t.bx) - r < islet.x + islet.reach and math.max(t.az, t.bz) + r > islet.z - islet.reach and math.min(t.az, t.bz) - r < islet.z + islet.reach then
			table.insert(list, t)
		end
	end
	return list
end

-- Cột đá vôi nhô lên từ đất (LandKarsts): độ sâu lớn nhất trong các cột chạm điểm này
local function karstDepth(karsts: { any }?, x: number, y: number, z: number): (number, any?)
	local best, owner = -100, nil
	if karsts then
		for _, k in karsts do
			if y < k.top and math.abs(x - k.x) <= k.reach and math.abs(z - k.z) <= k.reach then
				local d = KarstShape.depth(k, x, y, z)
				if d > best then
					best, owner = d, k
				end
			end
		end
	end
	return best, owner
end
KarstShape.karstDepth = karstDepth

local function landDepth(islet: Islet, x: number, y: number, z: number): number
	local g = WorldLayout.landHeight(x, z)
	local kd = karstDepth((islet :: any).karsts, x, y, z)
	if y > g + 2 then
		return math.max(g - y, kd)
	end
	return math.max(math.min(g - y, -tunnelAir(WorldLayout.Tunnels, x, y, z)), kd)
end

function KarstShape.depth(islet: Islet, x: number, y: number, z: number): number
	if islet.kind == "Land" then
		return landDepth(islet, x, y, z)
	elseif islet.kind == "Massif" then
		return massifDepth(x, y, z, islet.seed)
	end
	local src = (islet :: any).src -- hình đá tính theo chỗ gốc: dời đảo không làm đổi dáng, cây bám vẫn khớp
	if src then
		x, z, islet = x - islet.x + src.x, z - islet.z + src.z, src
	end
	if islet.kind == "Dome" then
		return domeDepth(islet.columns[1], islet, x, y, z)
	end
	local best = -60
	for _, column in islet.columns do
		-- Hòa mượt chỗ hai trụ gặp nhau
		local d = columnDepth(column, islet.x + column.x, islet.z + column.z, islet.seed, x, y, z)
		if d > -7.5 then
			best = smoothMax(best, d, 7)
		end
	end
	local hole = islet.hole
	if hole then
		local ca, sa = math.cos(hole.angle), math.sin(hole.angle)
		local u = (x - islet.x) * ca + (z - islet.z) * sa
		local rough = 1 + 0.16 * noise(u * 0.05, y * 0.05, (z - islet.z) * 0.05 + islet.seed)
		local e = math.sqrt((u / hole.halfWidth) ^ 2 + ((y - hole.y) / hole.halfHeight) ^ 2) * rough
		best = math.min(best, (e - 1) * hole.halfWidth)
	end
	return best
end

-- Chỉ mục lưới 128 stud: mỗi ô lưới giữ các đảo chạm vào nó, để hỏi một điểm không phải duyệt hàng trăm đảo
local CELL = 128
local grid: { [number]: { Islet } } = {}
local function cellKey(cx: number, cz: number): number
	return cx * 4096 + cz
end
for _, islet in KarstShape.ISLETS do
	for cx = math.floor((islet.x - islet.reach) / CELL), math.floor((islet.x + islet.reach) / CELL) do
		for cz = math.floor((islet.z - islet.reach) / CELL), math.floor((islet.z + islet.reach) / CELL) do
			local key = cellKey(cx, cz)
			local list = grid[key]
			if not list then
				list = {}
				grid[key] = list
			end
			table.insert(list, islet)
		end
	end
end

-- Độ sâu tại một điểm bất kỳ, tính mọi đảo. -100 = biển trời trống.
function KarstShape.depthAt(x: number, y: number, z: number): number
	local best = -100
	local list = grid[cellKey(math.floor(x / CELL), math.floor(z / CELL))]
	if list then
		for _, islet in list do
			if math.abs(x - islet.x) <= islet.reach and math.abs(z - islet.z) <= islet.reach and y < islet.top then
				best = math.max(best, KarstShape.depth(islet, x, y, z))
			end
		end
	end
	return best
end

-- Cao độ mặt đá tại (x, z), dò từ trên xuống; nil nếu là mặt biển. from: bắt đầu dò từ đây (trong động).
function KarstShape.surface(islet: Islet, x: number, z: number, from: number?): number?
	local y = from or islet.top
	while y > SEA do
		if KarstShape.depth(islet, x, y, z) > 0 then
			return y
		end
		y -= 1
	end
	return nil
end

-- Một cột đất liền: cao độ, thành phần chính, khoảng cách tới đường mòn
function KarstShape.landColumn(x: number, z: number): (number, Comp?, number)
	local g, owner = WorldLayout.landHeight(x, z)
	return g, owner, WorldLayout.trailDistance(x, z)
end

-- Chất liệu một ô đất liền. d: sâu dưới mặt (stud), slope: độ dốc (cao/ngang), trail: khoảng cách tới đường mòn.
-- Trong rừng tre: quanh các trảng và sân Mộc Tinh, mép rừng lượn theo nhiễu
function KarstShape.inForest(x: number, z: number): boolean
	local a = WorldLayout.Bamboo.arena -- hộp quanh rừng, tính từ tâm sân
	if x < a.x - 150 or x > a.x + 680 or z < a.z - 530 or z > a.z + 170 then
		return false
	end
	local edge = 74 + 26 * noise(x * 0.03, z * 0.03, 1.3)
	for _, c in WorldLayout.Bamboo.clearings do
		if (x - c.x) ^ 2 + (z - c.z) ^ 2 < (c.r + edge) ^ 2 then
			return true
		end
	end
	return (x - a.x) ^ 2 + (z - a.z) ^ 2 < (a.radius + edge) ^ 2
end

function KarstShape.landMaterial(x: number, y: number, z: number, g: number, owner: Comp?, slope: number, trail: number): string
	local d = g - y
	local kind = if owner then owner.kind else "Plain"
	if d >= 9 and g >= SEA + 4 then
		return if kind == "Dune" then "Sandstone" elseif kind == "Spire" then "Limestone" elseif slope > 0.8 then "Rock" else "Earth"
	end
	local n = noise(x * 0.045, z * 0.045, 2.7)
	if g < SEA + 3 + n * 1.5 then
		return "Sand" -- bãi cạn và bờ
	end
	if d < 5 then
		-- Sàn đá cổ của sân Mộc Tinh: tâm, một vành (có bốn chỗ mọc gốc tre ma) và bốn lối ra
		local arena = WorldLayout.Bamboo.arena
		local ex, ez = WorldLayout.Bamboo.arenaDoor.x - arena.x, WorldLayout.Bamboo.arenaDoor.z - arena.z
		local el = math.sqrt(ex * ex + ez * ez)
		local ox, oz = x - arena.x, z - arena.z
		local ax, az = (ox * ex + oz * ez) / el, (ox * ez - oz * ex) / el -- xoay cho một lối đá chạy ra đúng cổng
		local ar = math.sqrt(ax * ax + az * az)
		if ar < arena.radius and (ar < 17 or math.abs(ar - 38) < 5 or math.min(math.abs(ax), math.abs(az)) < 4) then
			return "ForestStone"
		end
		local forest = KarstShape.inForest(x, z)
		if trail < 0 and slope < 0.7 then
			return if kind == "Dune" then "Sandstone" elseif forest then "ForestPath" else "Cobblestone"
		elseif trail < 3 and slope < 0.7 and n > 0 then
			return if forest then "ForestMud" else "Earth"
		end
		if forest then
			-- nền rừng: lá mục là chính, mảng rêu nhung và vũng đất ẩm xen vào
			local m = noise(x * 0.034 + 9.4, z * 0.034, 4.1) + 0.4 * noise(x * 0.11, z * 0.11 + 3.7, 6.6)
			return if slope > 1.1 then "Rock" elseif m > 0.12 then "ForestMoss" elseif m < -0.34 then "ForestMud" else "ForestLitter"
		end
		if kind == "Dune" then
			return if slope > 0.9 then "Sandstone" else "Sand"
		elseif kind == "Spire" then
			-- rêu bám thành mảng trên vách, đỉnh phủ cỏ
			local moss = noise(x * 0.06 + 3.3, z * 0.06, y * 0.04)
			if slope < 0.5 + n * 0.12 and y > SEA + 12 then
				return "LeafyGrass"
			end
			return if moss > 0.12 and slope < 2.2 and y > SEA + 6 then "LeafyGrass" else "Limestone"
		elseif slope > 1.1 then
			return "Rock"
		elseif slope > 0.65 then
			return "Earth"
		end
		-- Mảng cỏ nhạt và đất ẩm rải theo nhiễu tần thấp cho đồng cỏ đỡ đơn điệu
		local patch = noise(x * 0.012 + 5.1, z * 0.012, 8.8)
		return if patch < -0.3 then "Mud" else "LeafyGrass"
	end
	if kind == "Dune" then
		return "Sandstone"
	elseif kind == "Spire" then
		return "Limestone"
	elseif d < 9 then
		return "Earth"
	end
	return if slope > 0.8 then "Rock" else "Earth"
end

-- Tên chất liệu Terrain cho một điểm trong đá
function KarstShape.material(islet: Islet, x: number, y: number, z: number, depth: number): string
	local open = depth < 6 and y > SEA + 1 and KarstShape.depth(islet, x, y + 5, z) < 0
	if islet.kind == "Dome" then
		return if islet.sand or y < SEA + 3 then "Sand" else "LeafyGrass"
	elseif islet.kind == "Massif" and KarstShape.hollow(x, y, z) > -7 and WorldLayout.insideCave(x, y, z) > 0 then
		return if open and y < 24 then "Ground" else "Slate" -- nền rêu ngọc và vách động
	end
	if open and y > SEA + 6 and (y > islet.top * 0.8 or noise(x * 0.05, y * 0.05, z * 0.05 + 4) > -0.12) then
		return "LeafyGrass" -- cỏ bám gờ đá thành mảng, chừa lại vách trần
	end
	-- vệt đá sẫm: ngấn nước triều dưới chân và dải nước mưa chảy dọc vách
	return if y < SEA + 5 or noise(x * 0.09 + 2.2, z * 0.09, y * 0.012) > 0.22 then "Rock" else "Limestone"
end

return KarstShape
