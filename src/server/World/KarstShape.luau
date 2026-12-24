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
	local notch = 1 - 0.26 * math.exp(-(((up - 2) / 5) ^ 2))
	-- Múi lớn, rãnh dọc do mưa, và gờ ngang của các lớp đá
	local lobes = noise(ux * 1.3 + seed, uz * 1.3, y * 0.014) * 0.5
	local flutes = noise(ux * 4.2 + seed, uz * 4.2, y * 0.02 + 7) * 0.24
	local ledges = noise(seed, y * 0.11, ux * 0.8 + uz * 0.6) * 0.2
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
		if d > best - 9 then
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

function KarstShape.depth(islet: Islet, x: number, y: number, z: number): number
	if islet.kind == "Massif" then
		return massifDepth(x, y, z, islet.seed)
	elseif islet.kind == "Dome" then
		return domeDepth(islet.columns[1], islet, x, y, z)
	end
	local best = -60
	for _, column in islet.columns do
		-- Hòa mượt chỗ hai trụ gặp nhau
		best = smoothMax(best, columnDepth(column, islet.x + column.x, islet.z + column.z, islet.seed, x, y, z), 7)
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

-- Độ sâu tại một điểm bất kỳ, tính mọi đảo. -100 = biển trời trống.
function KarstShape.depthAt(x: number, y: number, z: number): number
	local best = -100
	for _, islet in KarstShape.ISLETS do
		if math.abs(x - islet.x) <= islet.reach and math.abs(z - islet.z) <= islet.reach and y < islet.top then
			best = math.max(best, KarstShape.depth(islet, x, y, z))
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

-- Tên chất liệu Terrain cho một điểm trong đá
function KarstShape.material(islet: Islet, x: number, y: number, z: number, depth: number): string
	local open = depth < 6 and y > SEA + 1 and KarstShape.depth(islet, x, y + 5, z) < 0
	if islet.kind == "Dome" then
		return if islet.sand or y < SEA + 3 then "Sand" else "LeafyGrass"
	elseif islet.kind == "Massif" and KarstShape.hollow(x, y, z) > -7 and WorldLayout.insideCave(x, y, z) > 0 then
		return if open and y < 24 then "Ground" else "Slate" -- nền rêu ngọc và vách động
	end
	return if open and y > SEA + 6 then "LeafyGrass" else "Limestone"
end

return KarstShape
