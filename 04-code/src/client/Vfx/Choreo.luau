--!strict
--!native
--!optimize 2
-- Choreo: biên đạo thuần toán của hiệu ứng, KHÔNG dùng API Roblox.
-- FireTornado/Breath gọi file này mỗi khung hình; art/vfx/preview.py cũng chạy đúng file này bằng lune,
-- nên bản xem trước và game luôn cùng mốc thời gian, cùng chuyển động.
--
-- Mảnh cứng:  put(slot, mesh, mode, x, y, z, a, b, c, sx, sy, sz, transparency, r, g, b)
--   mode 0: CFrame(x,y,z) * Angles(a, 0, b) * Angles(0, c, 0)      (a, b = nghiêng, c = xoay quanh trục đứng)
--   mode 1: quay mặt về camera, a = lùi ra sau (stud), b = xoay trong mặt phẳng
--   mode 2: nhìn theo hướng (a, b, c)
-- Mảnh có xương: skin(slot, mesh, x, y, z, size, transparency, r, g, b, count)
--   ghi trước Choreo.bones: mỗi xương 12 số = vị trí (hệ của hiệu ứng) + ma trận xoay theo hàng, so với tư thế nghỉ.
--   x, y, z = chỗ đặt MeshPart (chỉ để khung nhìn không cắt mất); size = độ mập đều, độ dài/bề rộng do xương quyết định.
local Choreo = {}

export type Put = (
	slot: string, mesh: string, mode: number,
	x: number, y: number, z: number,
	a: number, b: number, c: number,
	sx: number, sy: number, sz: number,
	transparency: number, r: number, g: number, b2: number
) -> ()
export type Skin = (
	slot: string, mesh: string,
	x: number, y: number, z: number, size: number,
	transparency: number, r: number, g: number, b: number, count: number
) -> ()
-- rigid: mảnh cứng đặt theo khung đầy đủ, ghi vị trí + ma trận vào 12 số đầu của Choreo.bones trước khi gọi
export type Rigid = (
	slot: string, mesh: string, sx: number, sy: number, sz: number,
	transparency: number, r: number, g: number, b: number
) -> ()
export type Vec = { x: number, y: number, z: number }

local pi, tau = math.pi, math.pi * 2
local sin, cos, floor, min, max, exp, sqrt = math.sin, math.cos, math.floor, math.min, math.max, math.exp, math.sqrt

-- Mốc thời gian (giây)
Choreo.TIME = {
	total = 4.0,
	telegraph = 0.3,
	impactStart = 0.30,
	impactEnd = 0.383, -- khung va đập ~0.08 s
	burstEnd = 0.5,
	bodyEnd = 2.5, -- từ đây lốc bung ra theo quán tính
	hitEvery = 0.3,
	hitLife = 0.46,
	kick = 0.24, -- camera giật một cái
	petalFrom = 2.35,
}
Choreo.HEIGHT = 40

export type Level = {
	outer: number, mid: number, wind: number, arcs: number, licks: number, hitLicks: number,
	base: boolean, afterglow: boolean, light: boolean, shock: boolean, speed: boolean,
	clouds: number, petals: number, cracks: number,
	embers: number, smoke: number, sparks: number,
	puffs: number, puffLicks: number, gusts: number, breathClouds: number,
	flakes: number, shards: number, bolts: number, orbs: number, breathSparks: number,
}
-- embers/smoke/sparks/breathSparks = số hạt ParticleEmitter sống cùng lúc (tối đa)
Choreo.QUALITY = {
	High = {
		outer = 5, mid = 7, wind = 4, arcs = 5, licks = 8, hitLicks = 2,
		base = true, afterglow = true, light = true, shock = true, speed = true,
		clouds = 4, petals = 80, cracks = 6,
		embers = 260, smoke = 50, sparks = 110,
		puffs = 7, puffLicks = 6, gusts = 6, breathClouds = 6,
		flakes = 9, shards = 9, bolts = 3, orbs = 7, breathSparks = 90,
	},
	Medium = {
		outer = 3, mid = 6, wind = 3, arcs = 3, licks = 5, hitLicks = 1,
		base = true, afterglow = true, light = true, shock = true, speed = true,
		clouds = 4, petals = 36, cracks = 5,
		embers = 160, smoke = 26, sparks = 60,
		puffs = 6, puffLicks = 4, gusts = 4, breathClouds = 4,
		flakes = 6, shards = 6, bolts = 2, orbs = 5, breathSparks = 50,
	},
	Light = {
		outer = 0, mid = 5, wind = 0, arcs = 0, licks = 4, hitLicks = 0,
		base = false, afterglow = false, light = false, shock = false, speed = true,
		clouds = 0, petals = 0, cracks = 4,
		embers = 80, smoke = 0, sparks = 30,
		puffs = 5, puffLicks = 2, gusts = 3, breathClouds = 2,
		flakes = 4, shards = 3, bolts = 2, orbs = 3, breathSparks = 26,
	},
} :: { [string]: Level }

----------------------------------------------------------------- tiện ích
local function clamp01(v: number): number
	return max(0, min(1, v))
end
local function span(t: number, a: number, b: number): number
	return clamp01((t - a) / (b - a))
end
local function smooth(t: number, a: number, b: number): number
	local v = clamp01((t - a) / (b - a))
	return v * v * (3 - 2 * v)
end
local function outCubic(v: number): number
	return 1 - (1 - v) ^ 3
end
local function lerp(a: number, b: number, v: number): number
	return a + (b - a) * v
end
-- lò xo tắt dần từ 0 lên 1, có vọt lố rồi lắng
local function spring(t: number, damp: number, freq: number): number
	if t <= 0 then
		return 0
	end
	return 1 - exp(-damp * t) * (cos(freq * t) + damp / freq * sin(freq * t))
end
local function hash(a: number, b: number): number
	local v = sin(a * 12.9898 + b * 78.233 + 3.1) * 43758.5453
	return v - floor(v)
end
Choreo.hash = hash

Choreo.spring, Choreo.smooth, Choreo.span, Choreo.outCubic = spring, smooth, span, outCubic

local TIMES = Choreo.TIME
local slots: { [string]: { string } } = {}
local function slot(kind: string, i: number): string
	local list = slots[kind]
	if not list then
		list = {}
		slots[kind] = list
	end
	local name = list[i]
	if not name then
		name = kind .. i
		list[i] = name
	end
	return name
end

Choreo.slot = slot

-- Danh sách mesh cần nạp trước theo mức chất lượng
local ELEMENT_MESHES: { [string]: { string } } = {
	Fire = { "VfxPuffA", "VfxPuffB", "VfxLick" },
	Wind = { "VfxGustA", "VfxGustB", "VfxCloud" },
	Ice = { "VfxFrost", "VfxFlake", "VfxShard", "VfxMist" },
	Storm = { "VfxBolt", "VfxOrb" },
}
Choreo.ELEMENT_MESHES = ELEMENT_MESHES
function Choreo.meshes(quality: string): { string }
	local q = Choreo.QUALITY[quality] or Choreo.QUALITY.Medium
	local list = {}
	for _, element in { "Fire", "Wind" } do
		for _, name in ELEMENT_MESHES[element] do
			table.insert(list, name)
		end
	end
	for _, name in { "VfxCore", "VfxSwooshA", "VfxSwooshB", "VfxDragon", "VfxSpeed", "VfxImpact", "VfxHit", "VfxCrack", "VfxDrumStar", "VfxDrumBirds", "VfxDrumTeeth" } do
		table.insert(list, name)
	end
	if q.outer > 0 then
		table.insert(list, "VfxSwooshC")
	end
	if q.wind > 0 then
		table.insert(list, "VfxWind")
	end
	if q.arcs > 0 then
		table.insert(list, "VfxArc")
	end
	if q.base then
		table.insert(list, "VfxBase")
	end
	if q.shock then
		table.insert(list, "VfxShock")
	end
	if q.afterglow then
		table.insert(list, "VfxPetal")
	end
	for _, element in { "Ice", "Storm" } do
		for _, name in ELEMENT_MESHES[element] do
			table.insert(list, name)
		end
	end
	return list
end

----------------------------------------------------------------- ghi xương
local B: { number } = table.create(12 * 48, 0)
Choreo.bones = B

-- xương chỉ xoay quanh trục đứng một góc d
local function yawBone(i: number, x: number, y: number, z: number, d: number)
	local o = (i - 1) * 12
	local c, s = cos(d), sin(d)
	B[o + 1], B[o + 2], B[o + 3] = x, y, z
	B[o + 4], B[o + 5], B[o + 6] = c, 0, s
	B[o + 7], B[o + 8], B[o + 9] = 0, 1, 0
	B[o + 10], B[o + 11], B[o + 12] = -s, 0, c
end
-- xương nhìn theo hướng f, "lên" gần u (mesh nghỉ nằm dọc -Z)
local function aimBone(i: number, x: number, y: number, z: number, fx: number, fy: number, fz: number, ux: number, uy: number, uz: number)
	local n = sqrt(fx * fx + fy * fy + fz * fz)
	if n < 1e-5 then
		fx, fy, fz, n = 0, 0, -1, 1
	end
	fx, fy, fz = fx / n, fy / n, fz / n
	local rx, ry, rz = fy * uz - fz * uy, fz * ux - fx * uz, fx * uy - fy * ux
	n = sqrt(rx * rx + ry * ry + rz * rz)
	if n < 1e-3 then -- hướng trùng "lên": chọn trục khác
		if math.abs(fy) < 0.9 then
			rx, ry, rz = -fz, 0, fx
		else
			rx, ry, rz = 0, fz, -fy
		end
		n = max(1e-5, sqrt(rx * rx + ry * ry + rz * rz))
	end
	rx, ry, rz = rx / n, ry / n, rz / n
	local o = (i - 1) * 12
	B[o + 1], B[o + 2], B[o + 3] = x, y, z
	B[o + 4], B[o + 5], B[o + 6] = rx, ry * fz - rz * fy, -fx
	B[o + 7], B[o + 8], B[o + 9] = ry, rz * fx - rx * fz, -fy
	B[o + 10], B[o + 11], B[o + 12] = rz, rx * fy - ry * fx, -fz
end
Choreo.aimBone = aimBone
-- xoay thêm xương i quanh trục ngang (trục X của nó) một góc
local function pitchBone(i: number, angle: number)
	local o = (i - 1) * 12
	local c, s = cos(angle), sin(angle)
	for row = 4, 10, 3 do
		local u, b = B[o + row + 1], B[o + row + 2]
		B[o + row + 1], B[o + row + 2] = u * c + b * s, b * c - u * s
	end
end
local function yawLocal(i: number, angle: number)
	local o = (i - 1) * 12
	local c, s = cos(angle), sin(angle)
	for row = 4, 10, 3 do
		local r, b = B[o + row], B[o + row + 2]
		B[o + row], B[o + row + 2] = r * c - b * s, r * s + b * c
	end
end

-- dãy điểm cho mesh dạng chuỗi (b1 = đầu bay)
local PX, PY, PZ = table.create(24, 0), table.create(24, 0), table.create(24, 0)
local function chainBones(n: number, ux: number, uy: number, uz: number, radial: boolean?)
	local lx, ly, lz = 0, 0, -1
	for i = 1, n do
		local a, b = max(1, i - 1), min(n, i + 1)
		local fx, fy, fz = PX[a] - PX[b], PY[a] - PY[b], PZ[a] - PZ[b]
		if fx * fx + fy * fy + fz * fz < 1e-6 then
			fx, fy, fz = lx, ly, lz
		end
		lx, ly, lz = fx, fy, fz
		if radial then -- mặt lá quay ra ngoài theo (ux, uz)
			aimBone(i, PX[i], PY[i], PZ[i], fx, fy, fz, -uz * fy, uz * fx - ux * fz, ux * fy)
		else
			aimBone(i, PX[i], PY[i], PZ[i], fx, fy, fz, ux, uy, uz)
		end
	end
end

----------------------------------------------------------------- trường chuyển động của lốc
-- Trục lốc uốn thành sóng chạy từ dưới lên; mỗi lớp trễ pha một chút. Tính sẵn 13 mốc cao rồi nội suy.
local LEVELS, STEP = 13, 4
local AX: { { number } } = { table.create(LEVELS, 0), table.create(LEVELS, 0), table.create(LEVELS, 0) }
local AZ: { { number } } = { table.create(LEVELS, 0), table.create(LEVELS, 0), table.create(LEVELS, 0) }
local RR: { number } = table.create(LEVELS, 0)
local RIDGE: { number } = table.create(LEVELS, 0) -- biên dạng phễu gốc
for i = 1, LEVELS do
	local h = (i - 1) * STEP / 40
	RIDGE[i] = 2.5 + 10.2 * h ^ 1.55 + 2.6 * exp(-h * 13)
end

local function prepare(t: number, seed: number, view: number, wide: number, calm: number)
	local w1, w2 = 5.1 + 0.8 * hash(seed, 1), 8.6 + hash(seed, 2)
	local p1, p2 = tau * hash(seed, 3), tau * hash(seed, 4)
	for i = 1, LEVELS do
		local y = (i - 1) * STEP
		local h = y / 40
		local big, small = (0.35 + 2.7 * h * h ^ 0.2) * calm, (0.15 + 0.85 * h) * calm
		-- cú trúng đòn xô cột lửa: xung lực đi từ gốc lên ngọn rồi tắt
		local hx, hz = 0, 0
		for k = 1, 7 do
			local ago = t - (TIMES.burstEnd + (k - 1) * TIMES.hitEvery) - y / 85
			if ago > 0 and ago < 0.8 then
				local a = view + 0.5 + k * 2.39996 + seed
				local push = -2.6 * (0.25 + h) * exp(-5.5 * ago) * sin(10.5 * ago) * (0.7 + 0.6 * hash(k, seed))
				hx += cos(a) * push
				hz -= sin(a) * push
			end
		end
		for layer = 1, 3 do
			local d = (layer - 1) * 0.42
			AX[layer][i] = big * sin(0.125 * y - w1 * t + p1 + d) + small * sin(0.27 * y - w2 * t + p2 + d * 1.7) + hx
			AZ[layer][i] = big * 0.8 * cos(0.115 * y - w1 * 0.87 * t + p2 + d) + small * cos(0.24 * y - w2 * 1.1 * t + p1 + d * 1.7) + hz
		end
		RR[i] = RIDGE[i] * wide * (1 + 0.10 * h) * (1 + 0.075 * sin(0.30 * y - 8.5 * t + p2) + 0.03 * sin(0.7 * y - 15 * t))
	end
end
local function at(layer: number, y: number): (number, number, number)
	local v = max(0, min(LEVELS - 1.001, y / STEP))
	local i = floor(v)
	local f = v - i
	local ax, az = AX[layer], AZ[layer]
	return ax[i + 1] + (ax[i + 2] - ax[i + 1]) * f, az[i + 1] + (az[i + 2] - az[i + 1]) * f, RR[i + 1] + (RR[i + 2] - RR[i + 1]) * f
end

-- Vòng quay tích luỹ (rad): bung nhanh, nhịp nhàng lúc mạnh lúc nhẹ, cuối cùng hãm dần theo quán tính
local function spin(t: number, seed: number): number
	local q = max(0, t - 0.3)
	local e = max(0, t - 2.4)
	return 5.4 * q + 2.6 * (1 - exp(-4 * q)) + 0.55 * sin(2.6 * q + seed) - 1.5 * e * e
end
-- Quãng trèo tích luỹ (vòng đời): vọt lên lúc bùng nổ, tăng tốc rời đất lúc kết
local function climb(t: number, seed: number, rush: number): number
	local q = max(0, t - 0.3)
	local e = max(0, t - 2.3)
	return 0.50 * q + 0.32 * (1 - exp(-5 * q)) + 0.05 * sin(3.9 * q + seed) + rush * e * e
end

----------------------------------------------------------------- các mảnh của lốc
type Frame = { t: number, seed: number, spin: number, sy: number, sr: number, open: number, cr: number, cg: number, cb: number, pinch: number }

-- Dải lửa: 6 cột x 2 hàng xương. Đuôi đi sau đầu; hàng trên (ngọn lửa) quất trễ, sóng chạy dọc dải.
local function swoosh(name: string, mesh: string, layer: number, f: Frame, u: number, angle: number, bind: number, arc: number, tall: number, off: number, lean: number, id: number, skin: Skin)
	local t = f.t
	local size = smooth(u, 0, 0.13) * (1 - smooth(u, max(0.45, 0.88 - 0.7 * (f.open - 1)), 1)) -- lúc kết: tan từ từ suốt đường bay
	if size < 0.012 then
		return
	end
	local fling = smooth(u, 0.70, 1)
	local g = 0.62 + 0.86 * u
	local h = tall * g * size
	local thin = min(1, 1.8 * size) -- lúc sinh/tan hai mép khép hẳn vào nhau nên không bật tắt đột ngột
	local flut = g * (0.75 + 0.45 * sin(1.9 * t + id)) * thin
	local long = arc * (0.35 + 0.65 * smooth(u, 0, 0.2)) * (1 - 0.3 * fling)
	local cy, cx, cz = 0, 0, 0
	for c = 0, 5 do
		local s = c / 5
		local uc = max(0, u - (1 - s) * 0.055)
		local y = 1.6 + 34 * (0.78 * uc + 0.22 * uc * uc) + 0.7 * g * sin(5.5 * s - 7.3 * t + id)
		local a = angle - long * (1 - s)
		local d = a - bind * s - pi
		local bow = sin(pi * min(1, s * 1.1))
		local y0, y1 = y - 0.28 * h, y + 0.72 * h
		local ax, az, r = at(layer, y0)
		r += off + 0.45 * g * sin(6.1 * t - 4.2 * s + id * 1.3) + 5 * fling * fling * f.open
		yawBone(c * 2 + 1, ax + cos(a) * r, max(0.05, y0 * f.sy), az - sin(a) * r, d)
		-- ngọn: trễ góc + phất ngang + vươn ra ngoài
		local whip = 0.10 + 0.085 * sin(8.3 * t - 3.6 * s + id * 2.1) + 0.045 * sin(15.7 * t - 6.5 * s + id) + 0.30 * fling
		local reach = lean * g * (0.8 + 0.35 * sin(5.2 * t - 3.1 * s + id)) * (0.35 + 0.65 * bow) + (4 + 4 * fling) * fling * f.open
		y1 += flut * (1.05 * sin(9.4 * t - 5.1 * s + id * 1.9) + 0.5 * sin(17 * t - 8 * s + id))
		ax, az, r = at(layer, y1)
		r += off + reach * size + 5 * fling * fling * f.open -- mép trên khép về mép dưới khi dải tan
		whip *= thin
		a -= whip * (0.5 + 0.5 * bow)
		local x1, z1 = ax + cos(a) * r, az - sin(a) * r
		yawBone(c * 2 + 2, x1, max(0.1, y1 * f.sy), z1, d - whip * 0.7)
		cx += x1
		cy += y1 * f.sy
		cz += z1
	end
	skin(name, mesh, cx / 6, cy / 6, cz / 6, 1, 0, f.cr, f.cg, f.cb, 12)
end

local function core(f: Frame, tall: number, thin: number, lift: number, skin: Skin)
	local t = f.t
	local turn = -(f.spin * 0.86)
	for j = 0, 5 do
		local h = j / 5
		local y = 32.5 * h
		local ax, az, r = at(1, y)
		-- nhịp thở: khối phình chạy từ gốc lên ngọn
		local beat = 1 + 0.11 * sin(7.5 * t - 5.2 * h) + 0.05 * sin(13 * t - 9 * h + 1)
		r *= 0.73 * thin * beat * (1 - f.pinch * h * h ^ 0.2)
		local yy = lerp(y, 30 + 8 * h, lift) * tall * f.sy
		for k = 0, 4 do
			local a = tau * k / 5 + turn + 0.30 * sin(3.7 * t - 3 * h) * h
			local rk = r * (1 + 0.10 * h * sin(6.3 * t + k * 2.5 + 3 * h))
			local up = if j == 5 then 1.7 * sin(8.8 * t + k * 2.4) * min(1, tall) else 0
			yawBone(j * 5 + k + 1, ax + cos(a) * rk, max(0, yy + up), az - sin(a) * rk, a - tau * k / 5 - pi)
		end
	end
	skin("core", "VfxCore", 0, 18 * tall * f.sy, 0, 1, 0, f.cr, f.cg, f.cb, 30)
end

-- dải gió: 8 xương dọc + 1 xương cuộn, mập dần theo cỡ
local function windBand(i: number, f: Frame, u: number, angle: number, id: number, skin: Skin)
	local t = f.t
	local size = (0.62 + 0.62 * u) * smooth(u, 0, 0.12) * (1 - smooth(u, 0.82, 1))
	if size < 0.05 then
		return
	end
	local long = 3.4 * (1 - 0.18 * u) * (0.4 + 0.6 * smooth(u, 0, 0.18))
	local cx, cy, cz, lx, ly, lz, ld = 0, 0, 0, 0, 0, 0, 0
	for c = 0, 7 do
		local s = c / 7
		local uc = max(0, u - (1 - s) * 0.17)
		local y = 1.5 + 34 * uc + (0.5 + 0.8 * u) * sin(6 * s - 8.1 * t + id)
		local a = angle - long * (1 - s) + 0.10 * sin(4.4 * t - 5 * s + id)
		local ax, az, r = at(3, y)
		r += 2.7 + 2.2 * u + (0.7 + 0.5 * u) * sin(5.2 * s - 6.6 * t + id * 1.7) + 5 * smooth(u, 0.7, 1) * f.open
		lx, ly, lz, ld = ax + cos(a) * r, max(0.4, y * f.sy), az - sin(a) * r, a - 3.2 * s - pi
		yawBone(c + 1, lx, ly, lz, ld)
		cx += lx
		cy += ly
		cz += lz
	end
	-- vòng cuộn ở đầu lăn ra lăn vào quanh trục hướng tâm
	local roll = 0.55 * sin(5.3 * t + id) + 0.25 * sin(9.1 * t + id * 2) - 0.6 * u
	local n0 = 3.2 + pi
	local nx, nz = cos(n0), -sin(n0)
	local c1, s1, k1 = cos(roll), sin(roll), 1 - cos(roll)
	local m00, m01, m02 = c1 + nx * nx * k1, -nz * s1, nx * nz * k1
	local m10, m11, m12 = nz * s1, c1, -nx * s1
	local m20, m21, m22 = nx * nz * k1, nx * s1, c1 + nz * nz * k1
	local c2, s2 = cos(ld), sin(ld)
	local o = 8 * 12
	B[o + 1], B[o + 2], B[o + 3] = lx, ly, lz
	B[o + 4], B[o + 5], B[o + 6] = c2 * m00 + s2 * m20, c2 * m01 + s2 * m21, c2 * m02 + s2 * m22
	B[o + 7], B[o + 8], B[o + 9] = m10, m11, m12
	B[o + 10], B[o + 11], B[o + 12] = c2 * m20 - s2 * m00, c2 * m21 - s2 * m01, c2 * m22 - s2 * m02
	skin(slot("wind", i), "VfxWind", cx / 8, cy / 8, cz / 8, size, 0, f.cr, f.cg, f.cb, 9)
end

-- 9 lưỡi lửa quanh chân: gốc - giữa - ngọn, mỗi đốt trễ hơn đốt trước
local function base(f: Frame, env: number, skin: Skin)
	local t = f.t
	local ax, az = at(2, 0)
	for i = 0, 8 do
		local b0 = tau * i / 9 + pi
		local a = b0 - pi + f.spin * 0.55
		local nx, nz = cos(a), -sin(a) -- ra ngoài
		local tx, tz = -sin(a), -cos(a) -- theo chiều xoáy
		local id = i * 2.4 + f.seed
		local tall = env * (0.85 + 0.30 * sin(6.7 * t + id) + 0.18 * sin(12.3 * t + id * 1.7)) * (0.8 + 0.5 * hash(i, 5))
		local r = 4.7 * f.sr
		local x, y, z = ax + nx * r, -0.3 - 5 * (1 - min(1, env)), az + nz * r
		local px, py, pz = x, y, z
		for k = 0, 2 do
			local late = t - 0.07 * k
			local out = 0.38 + 0.22 * k + 0.16 * sin(5.9 * late + id)
			local back = -0.18 - 0.35 * k + (0.18 + 0.2 * k) * sin(8.7 * late + id * 1.3)
			local ux, uy, uz = nx * out + tx * back, 1, nz * out + tz * back
			local n = sqrt(ux * ux + 1 + uz * uz)
			ux, uy, uz = ux / n, uy / n, uz / n
			if k > 0 then
				local d = (if k == 1 then 3.0 else 3.2) * tall
				px, py, pz = px + ux * d, py + uy * d, pz + uz * d
			end
			-- khung (T, U, N) hiện tại so với khung nghỉ của lưỡi lửa
			local dot = nx * ux + nz * uz
			local mx, my, mz = nx - ux * dot, -uy * dot, nz - uz * dot
			n = sqrt(mx * mx + my * my + mz * mz)
			mx, my, mz = mx / n, my / n, mz / n
			local sx, sy, sz = uy * mz - uz * my, uz * mx - ux * mz, ux * my - uy * mx
			local bnx, bnz = cos(b0), -sin(b0)
			local bsx, bsz = bnz, -bnx
			local o = (i * 3 + k) * 12
			B[o + 1], B[o + 2], B[o + 3] = px, py, pz
			B[o + 4], B[o + 5], B[o + 6] = sx * bsx + mx * bnx, ux, sx * bsz + mx * bnz
			B[o + 7], B[o + 8], B[o + 9] = sy * bsx + my * bnx, uy, sy * bsz + my * bnz
			B[o + 10], B[o + 11], B[o + 12] = sz * bsx + mz * bnx, uz, sz * bsz + mz * bnz
		end
	end
	skin("base", "VfxBase", ax, 3, az, 1, 0, f.cr, f.cg, f.cb, 27)
end

----------------------------------------------------------------- rồng lửa: bơi theo đường xoắn quanh phễu
local TOP = 11.0 -- góc (rad) mà đường bơi bắt đầu dựng đứng để phóng lên trời
local ROAR = 1.74
local function swimHead(t: number): number
	local x = clamp01((t - 0.50) / 1.15)
	local rise = 10.4 * (1 - (1 - x) ^ 2.3)
	local q = max(0, t - 1.45)
	local drift = 0.62 * (q - 0.35 * (1 - exp(-q / 0.35))) + 0.10 * sin(3.4 * q)
	local coil = -0.30 * smooth(t, 2.22, 2.42) -- co lại lấy đà
	local e = max(0, t - 2.42)
	return rise + drift + coil + 17 * e * e
end
Choreo.swimHead = swimHead
local swimBase, swimSy = 0, 1
local function swimPoint(a: number): (number, number, number)
	local e = max(0, a - TOP)
	local y = max(-9, -7 + 3.45 * a) + 2.4 * e * e
	local ax, az, r = at(2, y)
	r += 2.9 + 1.0 * clamp01(y / 30) + min(9, 1.6 * e)
	local w = a + swimBase
	return ax + cos(w) * r, if y > 0 then y * swimSy else y, az - sin(w) * r
end
-- hướng đầu tại thời điểm t (dùng lại với t trễ cho bờm, râu)
local function headAim(t: number, view: number): (number, number, number, number, number, number)
	local a = swimHead(t)
	local x, y, z = swimPoint(a)
	local x0, y0, z0 = swimPoint(a - 0.3)
	local fx, fy, fz = x - x0, y - y0, z - z0
	local n = max(1e-4, sqrt(fx * fx + fy * fy + fz * fz))
	fx, fy, fz = fx / n, fy / n, fz / n
	local w = a + swimBase
	local ox, oz = cos(w), -sin(w)
	local calm = 1 - smooth(t, 2.45, 2.75)
	-- nhìn quanh khi lên tới đỉnh, rồi quay về phía người xem để gầm
	local seek = smooth(t, 1.15, 1.45) * calm
	local look = smooth(t, 1.45, 1.70) * (1 - smooth(t, 2.18, 2.42)) * 0.75
	local side = (0.40 + 0.30 * sin(4.7 * t + 0.6)) * calm + 0.25 * seek * sin(8.1 * t)
	fx += ox * side + cos(view) * look
	fz += oz * side - sin(view) * look
	fy += (-0.26 + 0.20 * sin(3.9 * t + 1)) * calm
	-- gầm: ngửa ra lấy đà, bổ xuống, rung nhẹ rồi lắng
	local windup = smooth(t, ROAR - 0.26, ROAR - 0.05) * (1 - smooth(t, ROAR - 0.05, ROAR + 0.07))
	local after = max(0, t - ROAR)
	fy += 0.55 * windup - 0.38 * exp(-3.2 * after) * (if after > 0 then sin(min(pi, after * 14)) else 0) + (if after > 0 then 0.05 * sin(38 * after) * exp(-2.5 * after) else 0)
	return x, y, z, fx, fy, fz
end
local function jawOpen(t: number): number
	local after = t - ROAR
	local shut = smooth(t, ROAR - 0.24, ROAR - 0.06) * (1 - smooth(t, ROAR - 0.05, ROAR + 0.05))
	local roar = if after > 0 then spring(after, 11, 19) * (1 - smooth(after, 0.42, 0.75)) else 0
	return 0.10 * sin(4.3 * t) + 0.30 - 0.30 * shut - 0.72 * roar - (if after > 0 then 0.06 * sin(33 * after) * roar else 0)
end
Choreo.jawOpen = jawOpen

local MANE = { { 1.425, 1.2, 0.45 }, { 1.425, -0.45, 0.3 }, { -1.425, 1.2, 0.45 }, { -1.425, -0.45, 0.3 } } -- chỗ mọc so với gáy (X phải, Y lên, Z lùi), nhân dấu ở dưới
local HX, HU, HB = { 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, 0 }
local function headBasis(i: number)
	local o = (i - 1) * 12
	for k = 0, 2 do
		HX[k + 1], HU[k + 1], HB[k + 1] = B[o + 4 + k * 3], B[o + 5 + k * 3], B[o + 6 + k * 3]
	end
end
-- đặt xương i tại điểm (x,y,z) tính trong hệ đầu hiện tại, hướng lấy từ khung đang có ở xương "from"
local function hang(i: number, x: number, y: number, z: number, hx: number, hy: number, hz: number)
	local o = (i - 1) * 12
	B[o + 1] = hx + HX[1] * x + HU[1] * y + HB[1] * z
	B[o + 2] = hy + HX[2] * x + HU[2] * y + HB[2] * z
	B[o + 3] = hz + HX[3] * x + HU[3] * y + HB[3] * z
end

local function dragon(f: Frame, view: number, skin: Skin)
	local t = f.t
	swimSy = f.sy
	swimBase = view - 0.80 + 0.35 * (hash(f.seed, 8) - 0.5) - swimHead(1.95)
	local shrink = 1 - 0.55 * smooth(t, 2.85, 3.2)
	local step = 4 * shrink
	-- thân: đi lùi từ đầu theo độ dài cung, cộng sóng uốn chạy về đuôi
	local a = swimHead(t)
	local sx, sy, sz = 0, 0, 0
	for k = 1, 22 do
		local x, y, z = swimPoint(a)
		local w = a + swimBase
		local ox, oz = cos(w), -sin(w)
		local q = max(0, 1 - (k - 1) / 3.5)
		local amp = min(1, (k - 1) / 4) * (1 + 0.35 * k / 22)
		local wave = sin(10.8 * t - 1.02 * k)
		local swell = amp * 0.8 * cos(10.8 * t - 1.02 * k + 0.6) + 3.6 * q * q
		PX[k], PY[k], PZ[k] = x + ox * swell, y + amp * 1.25 * wave + 1.5 * q * q, z + oz * swell
		local e = max(0, a - TOP)
		local slope = 3.45 + 4.8 * e
		local _, _, r = at(2, y)
		r += 3.5
		a -= step / sqrt(r * r + slope * slope)
		sx += PX[k]
		sy += PY[k]
		sz += PZ[k]
	end
	for k = 1, 22 do
		local p, n = max(1, k - 1), min(22, k + 1)
		local x, z = PX[k], PZ[k]
		local d = max(1, sqrt(x * x + z * z))
		aimBone(k, x, PY[k], z, PX[p] - PX[n], PY[p] - PY[n], PZ[p] - PZ[n], 0.35 * x / d, 1, 0.35 * z / d)
	end
	-- đầu
	local _, _, _, fx, fy, fz = headAim(t, view)
	local hx, hy, hz = PX[1], PY[1], PZ[1]
	local after = t - ROAR
	local lunge = -1.3 * smooth(t, ROAR - 0.26, ROAR - 0.05) * (1 - smooth(t, ROAR - 0.05, ROAR + 0.06)) + (if after > 0 then 2.1 * exp(-3.5 * after) * sin(min(pi, 9 * after)) else 0)
	local n = max(1e-4, sqrt(fx * fx + fy * fy + fz * fz))
	hx, hy, hz = hx + fx / n * lunge, hy + fy / n * lunge, hz + fz / n * lunge
	local dd = max(1, sqrt(hx * hx + hz * hz))
	local ux, uz = 0.22 * hx / dd, 0.22 * hz / dd
	aimBone(23, hx, hy, hz, fx, fy, fz, ux + 0.10 * sin(4.7 * t), 1, uz)
	headBasis(23)
	aimBone(24, 0, 0, 0, fx, fy, fz, ux + 0.10 * sin(4.7 * t), 1, uz)
	pitchBone(24, jawOpen(t))
	hang(24, 0, -1.575 * shrink, -0.45 * shrink, hx, hy, hz)
	-- bờm, mào: giữ gốc ở đầu nhưng hướng theo đầu của quá khứ gần -> đi trễ
	local _, _, _, mx, my, mz = headAim(t - 0.085, view)
	for i = 1, 4 do
		local id = i * 1.7
		aimBone(24 + i, 0, 0, 0, mx, my, mz, ux, 1, uz)
		pitchBone(24 + i, 0.16 * sin(9.2 * t + id) + 0.07 * sin(15 * t + id))
		yawLocal(24 + i, (if i <= 2 then 1 else -1) * (0.10 + 0.13 * sin(8.1 * t + id * 1.4)))
		local m = MANE[i]
		hang(24 + i, m[1] * shrink, m[2] * shrink, m[3] * -shrink, hx, hy, hz)
	end
	aimBone(29, 0, 0, 0, mx, my, mz, ux, 1, uz)
	pitchBone(29, 0.14 * sin(7.7 * t))
	hang(29, 0, 2.25 * shrink, -0.9 * shrink, hx, hy, hz)
	aimBone(30, 0, 0, 0, mx, my, mz, ux, 1, uz)
	yawLocal(30, 0.18 * sin(8.8 * t))
	pitchBone(30, 0.12 * sin(10.5 * t + 1))
	hang(30, 0, 1.2 * shrink, -7.5 * shrink, hx, hy, hz)
	-- râu: 3 đốt, đốt sau trễ hơn đốt trước
	for j = 0, 2 do
		local _, _, _, wx, wy, wz = headAim(t - 0.05 - 0.07 * j, view)
		local u = if j == 0 then 0 elseif j == 1 then 0.42 else 0.85
		local wy0 = (0.2 - 5 * u + 0.9 * sin(u * 6.3)) * 1.5
		local wz0 = -(5.4 + 1.9 * sin(pi * u * 0.9)) * 1.5
		for side = 0, 1 do
			local i = 31 + side * 3 + j
			local sgn = if side == 0 then 1 else -1
			aimBone(i, 0, 0, 0, wx, wy, wz, ux, 1, uz)
			local sway = u * (1.1 * sin(6.8 * t - 1.4 * j + side * 2) + 0.5 * sin(11 * t - 2 * j))
			local lag = u * 2.2
			-- điểm treo = trộn khung hiện tại và khung trễ
			hang(i, sgn * (0.85 + 1.5 * u) * 1.5 * shrink + sway, wy0 * shrink, wz0 * shrink + 0.6 * u * sin(7.7 * t + side), hx, hy, hz)
			local o = (i - 1) * 12
			local g = lag * 0.9
			B[o + 1] += (wx - fx) * g
			B[o + 2] += (wy - fy) * g
			B[o + 3] += (wz - fz) * g
		end
	end
	-- chân đạp nhịp trái pha
	for j = 0, 1 do
		local k = if j == 0 then 5 else 12
		local o, src = (36 + j) * 12, (k - 1) * 12
		for c = 1, 12 do
			B[o + c] = if c <= 3 then lerp(B[src + c], B[src + 12 + c], 0.38) else B[src + c]
		end
		B[o + 1] += B[o + 4] * 0.8
		B[o + 2] += B[o + 7] * 0.8
		B[o + 3] += B[o + 10] * 0.8
		pitchBone(37 + j, 0.55 * sin(7.4 * t + j * 2.2))
	end
	skin("dragon", "VfxDragon", sx / 22, sy / 22, sz / 22, shrink, 0, f.cr, f.cg, f.cb, 38)
end

----------------------------------------------------------------- sao chổi báo trước
-- đầu lửa (i=1) và đầu gió (i=2) xoắn vào nhau. u 0..1 -> toạ độ tương đối với tâm lốc
local function streak(from: Vec, i: number, u: number): (number, number, number)
	u = clamp01(u)
	local e = u * u * (3 - 2 * u)
	local x, y, z = from.x * (1 - e), lerp(from.y, 2.2, e), from.z * (1 - e)
	local r = 5.2 * sin(pi * u) ^ 0.8
	local a = u * tau * 1.5 + i * pi
	local len = max(0.01, sqrt(from.x * from.x + from.z * from.z))
	local nx, nz = -from.z / len, from.x / len
	return x + nx * cos(a) * r, y + (sin(a) * 0.55 + 0.45) * r, z + nz * cos(a) * r
end
Choreo.streak = streak

export type TornadoOpts = {
	quality: string,
	reduced: boolean,
	from: { Vec }, -- hai miệng rồng, toạ độ tương đối với tâm lốc
	view: number, -- góc hướng tới camera: atan2(-dz, dx)
	seed: number, -- mỗi lần tung một số khác -> không lốc nào giống lốc nào
}

local frame: Frame = { t = 0, seed = 0, spin = 0, sy = 1, sr = 1, open = 1, cr = 1, cg = 1, cb = 1, pinch = 0 }

function Choreo.tornado(t: number, o: TornadoOpts, put: Put, skin: Skin)
	local q = Choreo.QUALITY[o.quality] or Choreo.QUALITY.Medium
	local seed, view = o.seed, o.view
	local impact = not o.reduced and t >= TIMES.impactStart and t < TIMES.impactEnd
	local dim = if o.reduced then 0.82 else 1 -- giảm sáng
	local endAt = if q.afterglow then 3.45 else 3.05

	-- 1. Báo trước: hai dòng hơi uốn lượn lao vào nhau, càng gần càng nhanh ------
	if t < TIMES.telegraph then
		local u = (max(0, t) / TIMES.telegraph) ^ 1.35
		local n = if q.mid >= 7 then 3 else 2
		for k = 0, n - 1 do
			for b = 0, 4 do
				local d = u - (k * 4 + b) * 0.030
				PX[b + 1], PY[b + 1], PZ[b + 1] = streak(o.from[1], 1, d)
				PY[b + 1] += (0.3 + 0.35 * k) * sin(38 * t - 1.3 * (k * 4 + b))
			end
			local fat = (1.55 - 0.42 * k) * smooth(u, 0.02 + 0.1 * k, 0.25 + 0.1 * k) * (1 - 0.6 * smooth(u, 0.9, 1.1))
			if fat > 0.05 then
				chainBones(5, 0, 1, 0)
				skin(slot("cf", k), if k == 1 then "VfxPuffB" else "VfxPuffA", PX[2], PY[2], PZ[2], fat, 0, dim, dim, dim, 5)
			end
		end
		for k = 0, n - 1 do
			for b = 0, 6 do
				local d = u - 0.02 * k - b * 0.045
				local x, y, z = streak(o.from[2] or o.from[1], 2, d)
				local a = 9 * d + tau * k / n - 14 * t
				local r = 1.3 * smooth(b, 0, 3) + 0.25
				PX[b + 1], PY[b + 1], PZ[b + 1] = x + r * cos(a), y + r * sin(a), z + r * sin(a + 1)
			end
			local fat = 1.55 * smooth(u, 0.05, 0.3) * (1 - 0.7 * smooth(u, 0.9, 1.1))
			if fat > 0.05 then
				chainBones(7, 0, 1, 0)
				aimBone(8, PX[1], PY[1], PZ[1], PX[1] - PX[2], PY[1] - PY[2], PZ[1] - PZ[2], 0, 1, 0)
				pitchBone(8, 10 * t)
				skin(slot("cw", k), if k % 2 == 0 then "VfxGustA" else "VfxGustB", PX[3], PY[3], PZ[3], fat, 0, dim, dim, dim, 8)
			end
		end
		if q.speed then
			local v = span(t, 0.02, TIMES.telegraph)
			if v > 0 and v < 1 then
				local s = lerp(1.75, 0.36, v * v)
				put("speed", "VfxSpeed", 0, 0, 0.6, 0, 0, 0, -v * v * 1.3, s, s * 0.9, s, 0, dim, dim, dim)
			end
		end
	end

	-- 2. Bùng nổ --------------------------------------------------------------
	if impact then
		local v = span(t, TIMES.impactStart, TIMES.impactEnd)
		local s = lerp(0.95, 1.15, outCubic(v))
		put("impact", "VfxImpact", 1, 0, 14, 0, 6, 0.2 + 0.05 * v, 0, s, s * 0.97, 1, 0, 1, 1, 1)
	end
	if q.shock and t >= TIMES.impactStart and not impact and t < 0.60 then
		local u = outCubic(span(t, TIMES.impactStart, 0.64))
		local s = lerp(0.35, 2.8, u)
		put("shock", "VfxShock", 0, 0, 0.1, 0, 0, 0, u * 0.6, s, max(0.05, 2.6 * (1 - u) ^ 0.7), s, span(t, 0.50, 0.60), dim, dim, dim)
	end
	-- mặt trống đồng: sao -> chim Lạc -> răng cưa bật ra bằng lò xo; vành răng cưa chạy tiếp thành sóng xung kích
	if t >= TIMES.impactStart and not impact and (q.afterglow or t < 2.9) then
		local cool = span(t, TIMES.bodyEnd, 3.6)
		local fade = if q.afterglow then span(t, 3.3, 4.0) ^ 1.4 else span(t, 2.6, 2.9)
		local glow = 0.96 + 0.04 * sin(7.5 * t)
		local r, g, b = dim * lerp(1, 0.95, cool) * glow, dim * lerp(1, 0.50, cool) * glow, dim * lerp(1, 0.42, cool) * glow
		local w1 = 0.55 * (t - 0.3) + 1.1 * (1 - exp(-6 * (t - 0.3)))
		local w2 = 0.42 * (t - 0.33) - 0.9 * (1 - exp(-5 * max(0, t - 0.33)))
		local s1, s2 = max(0.1, 1.42 * spring(t - 0.28, 13, 17)), max(0.1, 1.42 * spring(t - 0.31, 11, 14))
		put("star", "VfxDrumStar", 0, 0, 0.22, 0, 0, 0, w1, s1, 1, s1, fade, r, g, b)
		put("birds", "VfxDrumBirds", 0, 0, 0.18, 0, 0, 0, w2, s2, 1, s2, fade, r, g, b)
		if t > 0.35 and t < 0.76 then
			local s3 = lerp(0.5, 1.42, outCubic(span(t, 0.33, 0.56))) + 1.3 * span(t, 0.48, 0.78) ^ 1.5
			put("teeth", "VfxDrumTeeth", 0, 0, 0.14, 0, 0, 0, -t * 0.9, s3, 1, s3, span(t, 0.58, 0.76), dim, dim, dim)
		end
	end
	-- mây gió cuộn bật ra quanh chân lốc, nảy rồi tan
	if q.clouds > 0 and t > 0.36 and t < 0.95 then
		for i = 1, q.clouds do
			local start = 0.36 + 0.05 * hash(i, seed + 1)
			local u = span(t, start, start + 0.44 + 0.1 * hash(i, 3))
			if u > 0 and u < 1 then
				local a = tau * i / q.clouds + 0.9 * outCubic(u) + hash(i, seed)
				local rad = lerp(5, 21 + 5 * hash(i, 2), outCubic(u))
				local s = (0.75 + 0.55 * hash(i, 5)) * spring(t - start, 14, 18) * (1 - u ^ 3)
				local sq = 0.16 * sin(16 * u + i)
				put(slot("cloud", i), "VfxCloud", 1, cos(a) * rad, 1.4 + 2.4 * u * u + sin(pi * u), -sin(a) * rad, 0, 0.18 * sin(9 * u + i), 0,
					max(0.03, s * (1 + sq)), max(0.03, s * (1 - sq)), max(0.03, s), 0, dim, dim, dim)
			end
		end
	end

	-- 3. Thân lốc -------------------------------------------------------------
	if t >= 0.14 and t < endAt then
		-- lấy đà: khối cầu lửa nén xuống, run rẩy -> phóng vọt lên, gầy khi kéo dài, phình khi lắng
		local q0 = t - 0.275
		local loose = max(0, t - 2.42)
		local gather = smooth(t, 0.14, 0.24) * 0.16 - 0.07 * smooth(t, 0.23, 0.28)
		local grow = max(gather, spring(q0, 8.6, 13))
		local fat = if q0 < 0 then lerp(0.75, 1.3, smooth(t, 0.14, 0.275)) + 0.05 * sin(90 * t) else 1 - 0.45 * exp(-6.5 * q0) * (cos(12 * q0) + 0.35 * sin(12 * q0))
		local breathe = 0.035 * sin(5.0 * t + seed) + 0.018 * sin(8.7 * t)
		for k = 1, 7 do -- mỗi cú trúng đòn ép cột lùn xuống rồi bật lại
			local ago = t - (TIMES.burstEnd + (k - 1) * TIMES.hitEvery)
			if ago > 0 and ago < 0.7 then
				breathe -= 0.055 * exp(-6 * ago) * sin(13 * ago)
			end
		end
		local f = frame
		f.t, f.seed = t, seed
		f.spin = spin(t, seed)
		f.sy = max(0.02, grow * (1 + breathe) * (1 + 0.30 * loose))
		f.sr = fat / sqrt(1 + breathe) * (1 + 0.42 * loose)
		f.open = 1 + 1.3 * loose
		f.pinch = 0.85 * (1 - smooth(t, 0.27, 0.42)) -- lúc nén: chụm lại như nụ hoa, rồi bung miệng phễu
		f.cr, f.cg, f.cb = dim, dim, dim
		if impact then -- khung va đập: lốc thành bóng mực xanh thẫm trên nền kem
			f.cr, f.cg, f.cb = 0.06, 0.16, 0.20
		end
		prepare(t, seed, view, f.sr, min(1, max(0, q0) * 2.5) * (1 + 0.35 * loose))

		local away = smooth(t, 2.45, if q.afterglow then 3.1 else 2.95)
		if away < 0.985 then
			core(f, 1 + 0.35 * away, (1 - 0.8 * away) * (1 - 0.5 * smooth(t, 2.38, 2.52) * (1 - away)), away, skin)
		end
		if t >= TIMES.impactStart then
			local rush = if q.afterglow then 1.05 else 1.9
			local c, stopAt = climb(t, seed, rush), climb(2.3, seed, rush)
			for i = 0, q.mid - 1 do
				local p = i / q.mid + c
				local cyc = floor(p)
				if cyc - i / q.mid <= stopAt then -- sau 2,3 s không sinh dải mới: cột rỗng dần từ dưới lên
					local id = i * 3.7 + cyc * 5.3 + seed
					local u = p - cyc
					swoosh(slot("mid", i), if i % 2 == 0 then "VfxSwooshA" else "VfxSwooshB", 2, f, u,
						i * 2.23 * 7 / q.mid + 1.7 * cyc + 0.7 * hash(id, 1) + f.spin + 1.5 * u, 3.8, 4.0 + 0.5 * hash(id, 2), 11.8, 0, 3.4, id, skin)
				end
			end
			for i = 0, q.outer - 1 do
				local p = i / q.outer + 0.1 + c * 1.12
				local cyc = floor(p)
				if cyc - i / q.outer - 0.1 <= stopAt * 1.12 then
					local id = i * 4.1 + cyc * 7.9 + seed + 40
					local u = p - cyc
					swoosh(slot("out", i), "VfxSwooshC", 3, f, u,
						i * 2.75 + 2.1 * cyc + 0.8 * hash(id, 1) + f.spin * 0.76 + 1.1 * u, 2.8, 2.5 + 0.5 * hash(id, 2), 11.2, 1.6 + 0.9 * u, 5.6, id, skin)
				end
			end
			for i = 0, q.wind - 1 do
				local p = i / q.wind + 0.06 + c * 1.35
				local cyc = floor(p)
				if cyc - i / q.wind - 0.06 <= stopAt * 1.35 then
					local id = i * 2.9 + cyc * 6.1 + seed + 80
					windBand(i, f, p - cyc, i * 2.5 + 1.9 * cyc + hash(id, 1) + f.spin * 1.18, id, skin)
				end
			end
			if q.base and t > 0.36 then
				local env = spring(t - 0.38, 9, 13) * (1 - smooth(t, 2.42, 2.9))
				if env > 0.02 then
					base(f, env, skin)
				end
			end
			if t > 0.62 and t < 3.3 then -- trước đó rồng còn nằm dưới đất
				dragon(f, view, skin)
			end
			-- vệt tốc độ
			for i = 0, q.arcs - 1 do
				local life = 0.46 + 0.2 * hash(i, seed)
				local p = (t - 0.34) / life + i / q.arcs
				local cyc = floor(p)
				local u = p - cyc
				if t - u * life < 2.65 and t - u * life > 0.3 then
					local id = i * 3.3 + cyc * 4.7 + seed
					local fatness = sin(pi * u) ^ 0.7
					local y0 = 4 + 28 * hash(id, 1)
					local a0 = tau * hash(id, 2) + f.spin * 0.4 + 6.5 * (1 - (1 - u) ^ 1.6)
					for k = 0, 4 do
						local late = k * 0.36 * min(1, u * 3)
						local y = y0 + 9 * u - 1.7 * late
						local a = a0 - late
						local ax, az, r = at(3, y)
						r += 5 + 3.4 * y / 36 + 1.5 * u
						PX[k + 1], PY[k + 1], PZ[k + 1] = ax + cos(a) * r, y * f.sy, az - sin(a) * r
					end
					chainBones(5, 0, 1, 0)
					skin(slot("arc", i), "VfxArc", PX[3], PY[3], PZ[3], max(0.05, fatness), 0, dim, dim, dim, 5)
				end
			end
			-- lưỡi lửa bong khỏi cột: đầu lao trước, đuôi quét theo đường cong riêng
			for i = 0, q.licks - 1 do
				local life = 0.62 + 0.22 * hash(i, seed + 2)
				local p = (t - 0.42) / life + i / q.licks
				local cyc = floor(p)
				local age = (p - cyc) * life
				local born = t - age
				if born > 0.40 and born < 2.4 then
					local id = i * 5.1 + cyc * 3.9 + seed
					local y0 = 5 + 27 * hash(id, 1)
					local ax, az, r0 = at(3, y0)
					local a0 = tau * hash(id, 2) + spin(born, seed)
					local swing, burst = 3.2 + 2 * hash(id, 3), 9 + 9 * hash(id, 4)
					for k = 0, 3 do
						local q1 = max(0, age - 0.055 * k)
						local a = a0 + swing * q1 * (1 - 0.35 * q1 / life)
						local r = r0 + 1.2 + burst * q1 * (1 - 0.45 * q1 / life)
						PX[k + 1], PY[k + 1], PZ[k + 1] = ax + cos(a) * r, (y0 + 7 * q1 + 24 * q1 * q1) * f.sy + 0.5 * sin(15 * t - 1.3 * k + id), az - sin(a) * r
					end
					local fatness = (0.45 + 0.50 * hash(id, 5)) * sin(pi * min(1, age / life)) ^ 0.7
					if fatness > 0.05 then
						local a = a0 + swing * age
						chainBones(4, cos(a), 0, -sin(a), true)
						skin(slot("lick", i), "VfxLick", PX[2], PY[2], PZ[2], fatness, 0, dim, dim, dim, 4)
					end
				end
			end
		end
	end

	-- 4. Nhịp trúng đòn mỗi 0,3 giây: vết nứt + cụm lửa ở chân ------------------
	local hits = floor((TIMES.bodyEnd - TIMES.burstEnd) / TIMES.hitEvery + 1e-4) + 1
	for k = 1, min(hits, q.cracks) do
		local h0 = TIMES.burstEnd + (k - 1) * TIMES.hitEvery
		if t >= h0 then
			local a = view + 0.5 + k * 2.39996 + seed
			local gone = if q.afterglow then span(t, 2.9, 3.7) else span(t, 2.4, 2.8)
			if gone < 1 then
				local s = 1.35 * max(0.05, spring(t - h0, 16, 24)) * (0.85 + 0.4 * hash(k, 9))
				local hot = 0.86 + 0.14 * sin(8 * t + k * 2) * exp(-0.8 * (t - h0))
				put(slot("crack", k), "VfxCrack", 0, cos(a) * 7, 0.42, -sin(a) * 7, 0, 0, a - pi / 2,
					max(0.03, s * (1 - gone) * (1 + 0.12 * sin(8 * t + k * 2))), 1, max(0.05, s), 0, dim, dim * (1 - 0.4 * gone) * hot, dim * (1 - 0.5 * gone) * hot)
			end
		end
	end
	for k = 1, hits do
		local h0 = TIMES.burstEnd + (k - 1) * TIMES.hitEvery
		local ago = t - h0
		if ago >= 0 and ago < TIMES.hitLife then
			for j = 0, 1 do
				local a = view + 0.5 + k * 2.39996 + seed + j * pi * (0.75 + 0.2 * hash(k, 8))
				local rad = 9.5 + 3 * hash(k, j)
				local s = (1.05 + 0.35 * hash(k, j + 4)) * (if j == 0 then 1 else 0.7)
				local late = max(0, ago - 0.05 * j)
				local u = late / TIMES.hitLife
				-- bật cao, gầy; rồi xòe ngang và tụt xuống
				local h = spring(late, 15, 22) * (1 - smooth(u, 0.35, 1))
				local w = lerp(0.55, 1.25, smooth(u, 0, 0.6)) * (1 - 0.7 * smooth(u, 0.65, 1))
				if h > 0.03 then
					put(slot("hit", k * 2 + j), "VfxHit", 0, cos(a) * (rad + 2.5 * u), 0.1, -sin(a) * (rad + 2.5 * u), 0.12 * sin(22 * late), 0.16 * sin(19 * late + j), view - pi / 2 + 0.6 * (hash(k, j + 7) - 0.5),
						max(0.05, s * w), max(0.05, s * h * 1.25), max(0.05, s), 0, dim, dim, dim)
				end
			end
			for j = 0, q.hitLicks - 1 do -- lửa văng theo cung parabol
				local id = k * 7.3 + j * 2.9 + seed
				local a = view + 0.5 + k * 2.39996 + seed + 1.5 * (hash(id, 1) - 0.5)
				local go, up = 10 + 10 * hash(id, 2), 20 + 12 * hash(id, 3)
				for b = 0, 3 do
					local q1 = max(0, ago - 0.045 * b)
					local r = 9 + go * q1
					PX[b + 1], PY[b + 1], PZ[b + 1] = cos(a) * r - sin(a) * 3 * q1, 0.4 + up * q1 - 42 * q1 * q1, -sin(a) * r - cos(a) * 3 * q1
				end
				local fatness = (0.45 + 0.35 * hash(id, 4)) * sin(pi * min(1, ago / TIMES.hitLife)) ^ 0.6
				if fatness > 0.05 then
					chainBones(4, cos(a + 1.4), 0, -sin(a + 1.4), true)
					skin(slot("hlick", (k % 2) * 4 + j), "VfxLick", PX[2], PY[2], PZ[2], fatness, 0, dim, dim, dim, 4)
				end
			end
		end
	end

	-- 5. Dư âm: tàn lửa rơi chậm như cánh hoa đào --------------------------------
	if q.petals > 0 and t > TIMES.petalFrom then
		for i = 1, q.petals do
			local born = TIMES.petalFrom + 0.85 * hash(i, 1)
			local age = t - born
			if age > 0 then
				local a0 = tau * hash(i, 2) + seed
				local hgt = 5 + 34 * hash(i, 3)
				local rad = (4 + 0.3 * hgt) * (0.6 + 0.8 * hash(i, 4)) + 9 * (1 - exp(-2.4 * age)) * (0.4 + hash(i, 6))
				local a = a0 + 2.2 * (1 - exp(-1.7 * age)) + 0.12 * sin(age * 4 + i)
				local y = hgt + 6 * (1 - exp(-5 * age)) - (4.5 + 3 * hash(i, 7)) * age - 1.6 * age * age + 0.5 * sin(age * 5.2 + i)
				if y > 0.3 then
					local s = (1.3 + 1.1 * hash(i, 8)) * min(1, age * 8) * (1 - span(t, 3.55 + 0.4 * hash(i, 9), 4.0))
					if s > 0.03 then
						local hot = 1 - 0.35 * span(age, 0.3, 1.5) * hash(i, 10)
						put(slot("petal", i), "VfxPetal", 0, cos(a) * rad + 1.1 * sin(age * 3 + i), y, -sin(a) * rad + 1.1 * cos(age * 2.6 + i),
							1.0 * sin(age * 3.4 + i), 1.1 * cos(age * 2.9 + i * 2), i + age * 2.2, s, s, s, 0, dim, dim * hot, dim * hot)
					end
				end
			end
		end
	end
end

----------------------------------------------------------------- hơi thở
-- Mỗi phần hơi "nhớ" miệng và đích ở lúc nó được phun ra, nên khi đầu rồng quay thì dòng hơi uốn cong
-- và vệt cũ trôi tiếp như vòi nước. Các mảnh có xương nối đuôi nhau thành một dòng liền.
Choreo.BREATH = { Fire = 0.46, Wind = 0.58, Ice = 0.52, Storm = 0.40 } :: { [string]: number }

export type BreathOpts = { element: string, quality: string, reduced: boolean, seed: number, stop: number? }
export type Breath = { step: (t: number, m: Vec, d: Vec, put: Put, skin: Skin) -> boolean }

function Choreo.newBreath(o: BreathOpts): Breath
	local q = Choreo.QUALITY[o.quality] or Choreo.QUALITY.Medium
	local life = Choreo.BREATH[o.element] or Choreo.BREATH.Fire
	local dim = if o.reduced then 0.82 else 1
	local seed = o.seed
	local HT: { number }, H: { { number } } = {}, { {}, {}, {}, {}, {}, {} }
	local count = 0
	local now, stop = 0, math.huge
	local dist, fat = 20, 1

	-- miệng + đích tại thời điểm e
	local mx, my, mz, dx, dy, dz = 0, 0, 0, 0, 0, 0
	local function recall(e: number)
		local lo, hi = 1, count
		if e >= HT[hi] or hi == 1 then
			lo = hi
		elseif e <= HT[1] then
			hi = 1
		else
			while hi - lo > 1 do
				local mid = (lo + hi) // 2
				if HT[mid] <= e then
					lo = mid
				else
					hi = mid
				end
			end
		end
		local f = if hi > lo then (e - HT[lo]) / max(1e-6, HT[hi] - HT[lo]) else 0
		mx, my, mz = lerp(H[1][lo], H[1][hi], f), lerp(H[2][lo], H[2][hi], f), lerp(H[3][lo], H[3][hi], f)
		dx, dy, dz = lerp(H[4][lo], H[4][hi], f), lerp(H[5][lo], H[5][hi], f), lerp(H[6][lo], H[6][hi], f)
	end
	-- vị trí hiện giờ của phần hơi phun lúc e; (a, r) = lệch cực quanh tâm dòng
	local function flow(e: number, wild: number, a: number, r: number): (number, number, number, number)
		e = min(e, now, stop)
		recall(e)
		local u = clamp01((now - e) / life)
		local k = 1 - (1 - u) ^ 1.35
		local fx, fy, fz = dx - mx, dy - my, dz - mz
		local n = max(1, sqrt(fx * fx + fy * fy + fz * fz))
		local hl = max(1e-3, sqrt(fx * fx + fz * fz))
		local rx, rz = -fz / hl, fx / hl
		local vx, vy, vz = -rz * fy / n, (rz * fx - rx * fz) / n, rx * fy / n
		local w = wild * n * 0.045 * u ^ 0.9
		local p = w * (sin(11 * e + seed) + 0.5 * sin(23 * e + seed * 2)) + r * cos(a)
		local v = w * (cos(9.3 * e + seed) + 0.5 * sin(19 * e + seed)) + r * sin(a)
		return mx + fx * k + rx * p + vx * v, my + fy * k + vy * v, mz + fz * k + rz * p + vz * v, u
	end

	local function fire(put: Put, skin: Skin)
		local gap = life / q.puffs
		local ring = q.puffs + 4
		local last = floor(min(now, stop) / gap)
		for k = last, max(0, last - ring + 1), -1 do
			local e = k * gap
			local a = (now - e - 1.2 * gap) / life
			local puffy = (0.40 + 1.45 * max(0, a) ^ 0.75) * smooth(now - e, 0, 0.05) * (1 - smooth(a, 0.70, 1.08))
			if puffy > 0.04 then
				puffy *= fat * (1 + 0.16 * sin(k * 2.7 + seed) + 0.09 * sin(23 * now + k * 1.9))
				for b = 0, 4 do
					local x, y, z, u = flow(e + b * 0.62 * gap, 1, 0, 0)
					PX[b + 1], PY[b + 1], PZ[b + 1] = x, y + 1.1 * u * u, z
				end
				for b = 0, 4 do -- phần chưa kịp phun còn nằm trong miệng: lùi nhẹ để không co thành một điểm
					local tuck = min(1, 9 * max(0, e + b * 0.62 * gap - min(now, stop)))
					PX[b + 1] -= (dx - mx) / dist * tuck
					PY[b + 1] -= (dy - my) / dist * tuck
					PZ[b + 1] -= (dz - mz) / dist * tuck
				end
				chainBones(5, 0.2, 1, 0.1)
				for b = 1, 5 do -- cuộn nhẹ quanh trục bay
					local o1 = (b - 1) * 12
					local c, s = cos(k * 2.4 + 3.5 * now - 0.25 * b), sin(k * 2.4 + 3.5 * now - 0.25 * b)
					for row = 4, 10, 3 do
						local r1, u1 = B[o1 + row], B[o1 + row + 1]
						B[o1 + row], B[o1 + row + 1] = r1 * c + u1 * s, u1 * c - r1 * s
					end
				end
				local hot = clamp01(1.15 - a)
				local id = k % ring
				skin(slot("puff", id), if id % 2 == 0 then "VfxPuffA" else "VfxPuffB", PX[3], PY[3], PZ[3], puffy, 0,
					dim, dim * lerp(0.74, 1, hot), dim * lerp(0.62, 1, hot), 5)
			end
		end
		-- lưỡi lửa tách khỏi dòng, bốc lên
		local every = 0.5 / q.puffLicks
		local head = floor(min(now, stop) / every)
		for k = head, max(0, head - q.puffLicks), -1 do
			local e = k * every
			local age = (now - e) / 0.5
			if age > 0 and age < 1 then
				local id = k * 1.7 + seed
				local a = tau * hash(id, 1)
				for b = 0, 3 do
					local g = max(0, age - 0.10 * b)
					local x, y, z = flow(now - g * 0.5 * (0.55 + 0.4 * hash(id, 2)), 1, a, 0.4 + 2.6 * g)
					PX[b + 1], PY[b + 1], PZ[b + 1] = x, y + 3.4 * g * g, z
				end
				chainBones(4, cos(a), 0.3, sin(a))
				skin(slot("blick", k % (q.puffLicks + 1)), "VfxLick", PX[2], PY[2], PZ[2], max(0.05, fat * (0.30 + 0.25 * hash(id, 3)) * sin(pi * age) ^ 0.7), 0, dim, dim, dim, 4)
			end
		end
	end

	-- dải mảnh bện quanh dòng hơi (gió, băng)
	local function ribbons(meshA: string, meshB: string, total: number, window: number, twist: number, curl: boolean, wideness: number, skin: Skin)
		local gap = (life + window) / total
		local ring = total + 2
		local last = floor(min(now, stop) / gap)
		for k = last, max(0, last - ring + 1), -1 do
			local e = k * gap
			local a = (now - e) / (life + window)
			local size = wideness * fat * (0.5 + 0.75 * a) * smooth(now - e, 0, 0.07) * (1 - smooth(a, 0.74, 1))
			if size > 0.04 then
				local turn = k * 2.1 + seed
				for b = 0, 6 do
					local eb = e + window * b / 6
					local u0 = clamp01((now - eb) / life)
					local x, y, z = flow(eb, 0.8, turn + twist * u0 + 5 * eb, (0.15 + 1.75 * u0 ^ 0.8) * (0.85 + 0.25 * sin(9 * now - b)))
					PX[b + 1], PY[b + 1], PZ[b + 1] = x, y, z
				end
				chainBones(7, cos(turn) * 0.4, 1, sin(turn) * 0.4)
				if curl then
					aimBone(8, PX[1], PY[1], PZ[1], PX[1] - PX[2], PY[1] - PY[2], PZ[1] - PZ[2], cos(turn) * 0.4, 1, sin(turn) * 0.4)
					pitchBone(8, -2.2 * a + 0.6 * sin(8 * now + k))
				end
				local id = k % ring
				skin(slot("rib", id), if id % 2 == 0 then meshA else meshB, PX[4], PY[4], PZ[4], size, 0, dim, dim, dim, if curl then 8 else 7)
			end
		end
	end

	-- phần tử bay lẻ: gọi each(k, tuổi 0..1, x, y, z) theo nhịp phun đều
	local function each(total: number, spread: number, wild: number, draw: (number, number, number, number, number, number) -> ())
		local gap = life / total
		local last = floor(min(now, stop) / gap)
		for k = last, max(0, last - total - 1), -1 do
			local e = (k + 0.35 * hash(k, seed)) * gap
			local a = (now - e) / life
			if a > 0 and a < 1 and e <= stop then
				local ang = tau * hash(k, seed + 1) + 2.5 * a
				local x, y, z = flow(e, wild, ang, spread * (0.25 + hash(k, 3)) * a ^ 0.75)
				draw(k, a, x, y, z, k % (total + 2))
			end
		end
	end
	local function puffClouds(mesh: string, total: number, bulk: number, put: Put)
		each(total, 2.8, 1, function(k: number, a: number, x: number, y: number, z: number, id: number)
			local s = fat * bulk * (0.65 + 0.6 * hash(k, 6)) * smooth(a, 0, 0.35) * (1 - smooth(a, 0.7, 1))
			local sq = 0.14 * sin(13 * now + k)
			if s > 0.03 then
				put(slot("bc", id), mesh, 1, x, y + 0.8 * a * a, z, 0, 0.35 * sin(6 * now + k) + 0.5 * a, 0, s * (1 + sq), s * (1 - sq), s, 0, dim, dim, dim)
			end
		end)
	end

	local function ice(put: Put, skin: Skin)
		ribbons("VfxFrost", "VfxFrost", max(2, q.gusts // 2 + 1), 0.30, 2.6, false, 1.0, skin)
		puffClouds("VfxMist", max(2, q.breathClouds - 2), 0.46, put)
		each(q.flakes, 3.0, 1, function(k: number, a: number, x: number, y: number, z: number, id: number)
			local s = fat * (0.95 + 1.0 * hash(k, 4)) * (0.4 + 0.6 * a) * smooth(a, 0, 0.15) * (1 - smooth(a, 0.78, 1)) * (1 + 0.1 * sin(11 * now + k))
			if s > 0.03 then
				put(slot("flake", id), "VfxFlake", 0, x, y - 0.7 * a * a, z, pi / 2 + 0.9 * sin(5.1 * now + k * 2), 0.8 * sin(4.3 * now + k), (2.4 + 3 * hash(k, 5)) * now * (if k % 2 == 0 then 1 else -1) + k, s, s, s, 0, dim, dim, dim)
			end
		end)
		each(q.shards, 1.7, 1, function(k: number, a: number, x: number, y: number, z: number, id: number)
			local s = fat * (0.70 + 0.8 * hash(k, 14)) * smooth(a, 0, 0.12) * (1 - smooth(a, 0.84, 1))
			if s > 0.03 then
				local sp = 7 + 6 * hash(k, 15)
				put(slot("shard", id), "VfxShard", 0, x, y - 1.2 * a * a, z, sp * now + k, 0.6 * sp * now + k * 2, k, s, s, s, 0, dim, dim, dim)
			end
		end)
	end

	-- Sét: tia chạy dọc dòng hơi, các khớp đổi chỗ liên tục (trượt nhanh sang dáng mới, không tắt/bật nên không chớp)
	local function bolt(name: string, from: number, to: number, amp: number, id: number, size: number, skin: Skin)
		local clock = now / 0.085 + id * 0.37
		local epoch = floor(clock)
		local f = clock - epoch
		f = f * f * (3 - 2 * f)
		for b = 0, 9 do
			local s = b / 9
			local u = to + (from - to) * s
			local edge = min(1, 5 * s + 0.15, 5 * (1 - s) + 0.15)
			local n0, n1 = hash(b + id * 13, epoch), hash(b + id * 13, epoch + 1)
			local m0, m1 = hash(b + id * 29, epoch), hash(b + id * 29, epoch + 1)
			local zig = if b % 2 == 0 then 1 else -1
			local r = amp * edge * (0.45 + 0.9 * lerp(n0, n1, f)) * (0.85 + 0.45 * u)
			local a = id * 2.1 + 3.4 * u + 1.3 * now + 1.7 * (lerp(m0, m1, f) - 0.5) + (if zig < 0 then pi else 0)
			PX[b + 1], PY[b + 1], PZ[b + 1] = flow(now - u * life, 0.8, a, r)
		end
		chainBones(10, 0.2, 1, 0.1)
		skin(name, "VfxBolt", PX[5], PY[5], PZ[5], size, 0, dim, dim, dim, 10)
	end
	local function storm(put: Put, skin: Skin)
		local head = min(1, now / life) -- đầu tia
		local tail = clamp01((now - stop) / life) -- sau khi nhả phím, đuôi rời miệng chạy theo
		if head - tail > 0.06 then
			for i = 1, q.bolts do
				bolt(slot("bolt", i), tail, head, 0.75 + 0.35 * i, i, fat * (1.45 - 0.28 * i) * (1 + 0.12 * sin(17 * now + i)), skin)
			end
			-- nhánh con chạy dọc tia chính rồi tắt
			for i = 1, q.bolts do
				local p = now / 0.30 + i / q.bolts
				local g = p - floor(p)
				local a, b = max(tail, g * 0.9), min(head, g * 0.9 + 0.30)
				if b - a > 0.04 then
					bolt(slot("fork", i), a, b, 1.7, i + 10 + floor(p) * 3, fat * 0.7 * sin(pi * min(1, g)) ^ 0.5 + 0.05, skin)
				end
			end
		end
		each(q.orbs, 2.4, 1, function(k: number, a: number, x: number, y: number, z: number, id: number)
			local s = fat * (0.75 + 0.7 * hash(k, 4)) * smooth(a, 0, 0.15) * (1 - smooth(a, 0.80, 1)) * (1 + 0.16 * sin(19 * now + k * 2))
			if s > 0.03 then
				put(slot("orb", id), "VfxOrb", 0, x, y, z, 2.1 * sin(3 * now + k), 1.7 * cos(2.6 * now + k), (6 + 5 * hash(k, 5)) * now, s, s, s, 0, dim, dim, dim)
			end
		end)
	end

	local function step(t: number, m: Vec, d: Vec, put: Put, skin: Skin): boolean
		now = t
		stop = o.stop or math.huge
		if t <= stop then
			if count >= 400 then
				count = 200
				table.move(HT, 201, 400, 1)
				for _, list in H do
					table.move(list, 201, 400, 1)
				end
			end
			count += 1
			HT[count] = t
			H[1][count], H[2][count], H[3][count], H[4][count], H[5][count], H[6][count] = m.x, m.y, m.z, d.x, d.y, d.z
		end
		if count == 0 then
			return false
		end
		dist = max(1, sqrt((d.x - m.x) ^ 2 + (d.y - m.y) ^ 2 + (d.z - m.z) ^ 2))
		fat = min(1.3, 0.7 + dist / 40)
		if o.element == "Wind" then
			ribbons("VfxGustA", "VfxGustB", q.gusts, 0.28, 3.4, true, 1.25, skin)
			puffClouds("VfxCloud", max(2, q.breathClouds - 1), 0.52, put)
		elseif o.element == "Ice" then
			ice(put, skin)
		elseif o.element == "Storm" then
			storm(put, skin)
		else
			fire(put, skin)
		end
		return t < stop + life + 0.32
	end
	return { step = step }
end

return Choreo
