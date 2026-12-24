--!strict
--!native
--!optimize 2
-- AuraChoreo: biên đạo thuần toán của hào quang rồng Trưởng thành và vệt bay. KHÔNG dùng API Roblox,
-- nên chạy được trong lune để kiểm tra và dựng hình duyệt. Toạ độ là toạ độ thế giới.
-- Hào quang = linh khí phát sáng: vầng mặt trống Đông Sơn khắc ánh sáng sau đầu, dải khí ôm sống lưng chảy về đuôi,
-- món riêng từng hệ. Mọi mảnh chỉ co giãn bằng xương và độ trong, KHÔNG BAO GIỜ đổi Size (xem docs/05-BAI-HOC-KY-THUAT.md).
local Choreo = require(script.Parent.Choreo)

local AuraChoreo = {}

local pi, tau = math.pi, math.pi * 2
local sin, cos, floor, min, max, exp, sqrt, abs = math.sin, math.cos, math.floor, math.min, math.max, math.exp, math.sqrt, math.abs
local hash, smooth, slot = Choreo.hash, Choreo.smooth, Choreo.slot
local aimBone = Choreo.aimBone
local B = Choreo.bones

local function lerp(a: number, b: number, v: number): number
	return a + (b - a) * v
end
local function clamp01(v: number): number
	return max(0, min(1, v))
end

----------------------------------------------------------------- thân rồng: các mẫu sống lưng + lịch sử chóp đuôi
-- P[k] = { x, y, z, phải(3), lưng(3), trước(3), bán kính }
export type Body = {
	n: number,
	P: { { number } },
	head: { number }, -- vị trí + phải + lên + trước
	paws: { { number } }, -- 4 bàn chân: vị trí
	hasPaws: boolean,
	seat: number, -- u của chỗ ngồi
	length: number,
	hx: { number }, hy: { number }, hz: { number }, hn: number, hs: number, -- vòng đệm vị trí chóp đuôi
	follow: number, -- 0 đứng yên .. 1 đang bay: dải lụa đi theo vệt cũ tới mức nào
}
local HISTORY, SPACING = 96, 0.7

function AuraChoreo.newBody(n: number): Body
	local list: { { number } } = {}
	for k = 1, n do
		list[k] = table.create(13, 0)
	end
	return {
		n = n, P = list, head = table.create(12, 0),
		paws = { { 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, 0 } }, hasPaws = false,
		seat = 0.3, length = 33,
		hx = table.create(HISTORY, 0), hy = table.create(HISTORY, 0), hz = table.create(HISTORY, 0), hn = 0, hs = 0,
		follow = 0,
	}
end

-- Gọi mỗi khung sau khi nạp mẫu: ghi lại vệt đuôi, đo chiều dài
function AuraChoreo.observe(b: Body, dt: number, speed: number)
	local tip = b.P[b.n]
	local i = b.hs
	if b.hn == 0 then
		b.hn, b.hs = 1, 1
		b.hx[1], b.hy[1], b.hz[1] = tip[1], tip[2], tip[3]
	else
		local dx, dy, dz = tip[1] - b.hx[i], tip[2] - b.hy[i], tip[3] - b.hz[i]
		local d = dx * dx + dy * dy + dz * dz
		if d > 3600 then -- dịch chuyển tức thời: bỏ vệt cũ
			b.hn, b.hs = 1, 1
			b.hx[1], b.hy[1], b.hz[1] = tip[1], tip[2], tip[3]
		elseif d > SPACING * SPACING then
			b.hs = i % HISTORY + 1
			b.hn = min(HISTORY, b.hn + 1)
			b.hx[b.hs], b.hy[b.hs], b.hz[b.hs] = tip[1], tip[2], tip[3]
		end
	end
	local want = smooth(speed, 4, 22)
	b.follow += (want - b.follow) * (1 - exp(-3 * dt))
	local length = 0
	for k = 2, b.n do
		local p, q = b.P[k - 1], b.P[k]
		length += sqrt((p[1] - q[1]) ^ 2 + (p[2] - q[2]) ^ 2 + (p[3] - q[3]) ^ 2)
	end
	b.length = max(4, length)
end

-- khung tại u (0 đầu .. 1 chóp đuôi). u > 1: phần kéo dài sau đuôi, theo vệt bay cũ
local function at(b: Body, u: number): (number, number, number, number, number, number, number, number, number, number, number, number, number)
	if u <= 1 then
		local v = clamp01(u) * (b.n - 1)
		local i = min(b.n - 2, floor(v))
		local f = v - i
		local p, q = b.P[i + 1], b.P[i + 2]
		return p[1] + (q[1] - p[1]) * f, p[2] + (q[2] - p[2]) * f, p[3] + (q[3] - p[3]) * f,
			p[4] + (q[4] - p[4]) * f, p[5] + (q[5] - p[5]) * f, p[6] + (q[6] - p[6]) * f,
			p[7] + (q[7] - p[7]) * f, p[8] + (q[8] - p[8]) * f, p[9] + (q[9] - p[9]) * f,
			p[10] + (q[10] - p[10]) * f, p[11] + (q[11] - p[11]) * f, p[12] + (q[12] - p[12]) * f,
			p[13] + (q[13] - p[13]) * f
	end
	local t = b.P[b.n]
	local d = (u - 1) * b.length
	-- đứng yên: vươn thẳng ra sau đuôi, là là lên trên
	local x, y, z = t[1] - t[10] * d, t[2] - t[11] * d * 0.35 + 0.02 * d * d, t[3] - t[12] * d
	if b.follow > 0.01 and b.hn > 1 then
		local i = b.hs
		local px, py, pz = t[1], t[2], t[3]
		local left = d
		for _ = 1, b.hn do
			local qx, qy, qz = b.hx[i], b.hy[i], b.hz[i]
			local gx, gy, gz = qx - px, qy - py, qz - pz
			local g = sqrt(gx * gx + gy * gy + gz * gz)
			if g >= left then
				local f = left / g
				px, py, pz, left = px + gx * f, py + gy * f, pz + gz * f, 0
				break
			end
			px, py, pz, left = qx, qy, qz, left - g
			i = if i == 1 then HISTORY else i - 1
		end
		if left > 0 then
			px, py, pz = px - t[10] * left, py - t[11] * left, pz - t[12] * left
		end
		local w = b.follow
		x, y, z = lerp(x, px, w), lerp(y, py, w), lerp(z, pz, w)
	end
	return x, y, z, t[4], t[5], t[6], t[7], t[8], t[9], t[10], t[11], t[12], t[13]
end
AuraChoreo.at = at

----------------------------------------------------------------- mức chất lượng
-- nape/flanks: số dải khí ở gáy và hai sườn; extras: món riêng từng hệ; arcs: hồ quang bò dọc lưng (Sét); birds: chim Lạc
export type Level = {
	samples: number, nape: number, flanks: number, extras: number, arcs: number, birds: number, rainbow: boolean,
	particles: number, max: number,
}
AuraChoreo.QUALITY = {
	High = { samples = 20, nape = 2, flanks = 2, extras = 3, arcs = 3, birds = 3, rainbow = true, particles = 84, max = 16 },
	Medium = { samples = 14, nape = 1, flanks = 1, extras = 1, arcs = 2, birds = 2, rainbow = true, particles = 40, max = 9 },
	Light = { samples = 10, nape = 0, flanks = 0, extras = 0, arcs = 0, birds = 0, rainbow = false, particles = 0, max = 4 },
	Potato = { samples = 10, nape = 0, flanks = 0, extras = 0, arcs = 0, birds = 0, rainbow = false, particles = 0, max = 3 },
} :: { [string]: Level }

-- Mesh linh khí không viền mực (art/vfx/aura_meshes.py). Độ hiện/tắt chỉ qua Transparency, KHÔNG bao giờ đổi Size.
local SIGIL: { [string]: string } = { Fire = "VfxAuSigilFire", Wind = "VfxAuSigilWind", Ice = "VfxAuSigilIce" }
local VEIL: { [string]: string } = { Fire = "VfxAuFlame", Wind = "VfxAuSilk", Ice = "VfxAuMist", Storm = "VfxAuZig" }
local EXTRA: { [string]: string } = { Fire = "VfxAuTongue", Wind = "VfxAuLeaf", Ice = "VfxAuShard", Storm = "VfxAuArc" }
AuraChoreo.HALO = { Fire = "VfxAuSigilFire", Wind = "VfxAuSigilWind", Ice = "VfxAuSigilIce", Storm = "VfxAuDrums" } :: { [string]: string }
AuraChoreo.VEIL = VEIL
-- TRAIL (dải kiểu cũ 18 xương có viền mực) vẫn do MomentChoreo/Ascend dùng, giữ nguyên
AuraChoreo.TRAIL = { Fire = "VfxRibbonFire", Wind = "VfxSilk", Ice = "VfxRibbonIce", Storm = "VfxRibbonStorm" } :: { [string]: string }
function AuraChoreo.meshes(element: string, rarity: string?, quality: string?): { string }
	local q = AuraChoreo.QUALITY[quality or "High"] or AuraChoreo.QUALITY.High
	local list = { VEIL[element] or VEIL.Fire }
	if q.nape > 0 then
		table.insert(list, (VEIL[element] or VEIL.Fire) .. "S")
	end
	if element == "Storm" then
		table.insert(list, "VfxAuDrums")
	else
		table.insert(list, SIGIL[element] or SIGIL.Fire)
	end
	if if element == "Storm" then q.arcs > 0 else q.extras > 0 then
		table.insert(list, EXTRA[element] or EXTRA.Fire)
	end
	if (rarity == "Legendary" or rarity == "Mythic") and q.birds > 0 then
		table.insert(list, "VfxAuBird")
	end
	return list
end

export type Meta = { [string]: { size: { number }, center: { number }, tris: number, rest: { number }? } }
export type Info = { speed: number, flying: boolean, breathing: boolean, distance: number }
export type Draw = { put: Choreo.Put, skin: Choreo.Skin, rigid: Choreo.Rigid }
export type Opts = { quality: string, rarity: string?, reduced: boolean, mine: boolean, seed: number }

-- vị trí nghỉ của từng xương so với gốc mesh (Blender), tính từ VfxMeta
local binds: { [string]: { number } } = {}
local function bindOf(meta: Meta, mesh: string): { number }
	local known = binds[mesh]
	if known then
		return known
	end
	local info = meta[mesh]
	local rest = info.rest :: { number }
	local list: { number } = {}
	for i = 1, #rest do
		list[i] = rest[i] + info.center[(i - 1) % 3 + 1]
	end
	binds[mesh] = list
	return list
end

AuraChoreo.bindOf = bindOf

local PX, PY, PZ = table.create(24, 0), table.create(24, 0), table.create(24, 0)
local NX, NY, NZ = table.create(24, 0), table.create(24, 0), table.create(24, 0) -- pháp tuyến mặt dải
local CAMX, CAMY, CAMZ = 0, 0, 0 -- camera của khung đang tính (để dải gần mắt thì tan đi)
local TG, TB = 1, 1 -- ám màu ánh kim cho Huyền thoại / Thần thoại (nhân vào xanh lá, xanh dương)

-- dải dài: xương i nhìn dọc dải, mặt dải quay theo N
local function strandBones(n: number)
	for i = 1, n do
		local a, c = max(1, i - 1), min(n, i + 1)
		local fx, fy, fz = PX[a] - PX[c], PY[a] - PY[c], PZ[a] - PZ[c]
		local nx, ny, nz = NX[i], NY[i], NZ[i]
		aimBone(i, PX[i], PY[i], PZ[i], fx, fy, fz, ny * fz - nz * fy, nz * fx - nx * fz, nx * fy - ny * fx)
	end
end
AuraChoreo.strandBones = strandBones
AuraChoreo.points = { PX, PY, PZ, NX, NY, NZ }

-- Dải khí ĐỨNG trên thân: chân dải bám theo sống lưng/sườn cách da `gap`, sóng chạy từ gáy về đuôi.
-- ang = góc quanh mặt cắt (0 sống lưng, + sườn phải); u0..u1 = đoạn thân (u > 1: bay quá đuôi); vis 0..1 (độ hiện).
local function sheet(
	skin: Choreo.Skin, body: Body, name: string, mesh: string, n: number,
	ang: number, u0: number, u1: number, gap: number, amp: number, id: number, phase: number, swift: number, vis: number, dim: number
)
	if vis < 0.03 then
		return
	end
	local ca, sa = cos(ang), sin(ang)
	for i = 1, n do
		local s = (i - 1) / (n - 1)
		local x, y, z, rx, ry, rz, ux, uy, uz, _, _, _, rad = at(body, u0 + (u1 - u0) * s)
		local nx, ny, nz = rx * sa + ux * ca, ry * sa + uy * ca, rz * sa + uz * ca -- ra khỏi da
		local tx, ty, tz = rx * ca - ux * sa, ry * ca - uy * sa, rz * ca - uz * sa -- tiếp tuyến mặt cắt
		local grow = smooth(s, 0, 0.14)
		local w1 = sin(4.2 * phase - 7.5 * s + id)
		local w2 = cos(3.1 * phase - 6.0 * s + id * 1.7)
		local out = rad + gap * (0.55 + 0.45 * grow) + amp * (0.15 + 0.7 * s) * (0.5 + 0.5 * w2) * (1 - 0.3 * swift)
		local side = amp * (0.25 + 0.9 * s) * w1 * (1 - 0.35 * swift) * grow
		PX[i], PY[i], PZ[i] = x + nx * out + tx * side, y + ny * out + ty * side, z + nz * out + tz * side
		local tw = 0.45 * sin(2.6 * phase - 5 * s + id * 2.3)
		local c, v = cos(tw), sin(tw)
		NX[i], NY[i], NZ[i] = tx * c + nx * v, ty * c + ny * v, tz * c + nz * v
	end
	-- điểm gần camera nhất: sát mắt người cưỡi thì cả dải tan đi, không vướng tầm nhìn
	local near = 1e9
	for i = 1, n do
		local dx, dy, dz = PX[i] - CAMX, PY[i] - CAMY, PZ[i] - CAMZ
		near = min(near, dx * dx + dy * dy + dz * dz)
	end
	vis *= smooth(sqrt(near), 7, 22)
	if vis < 0.03 then
		return
	end
	strandBones(n)
	local m = n // 2
	skin(name, mesh, PX[m], PY[m], PZ[m], 1, 1 - vis, dim, dim * TG, dim * TB, n)
end
AuraChoreo.sheet = sheet

----------------------------------------------------------------- ray khí (Beam do Aura.luau dựng)
-- Mỗi ray là một dãy điểm bám sống lưng/sườn kèm bề rộng thon hai đầu; Aura.luau nối bằng Beam (texture mây khói của Roblox).
-- tr = độ trong chung (1 = tắt). Bảng số cấp một lần, ghi đè mỗi khung, không tạo bảng mới.
export type Rail = { kind: string, hue: number, n: number, x: { number }, y: { number }, z: { number }, w: { number }, tr: number }
local function newRail(kind: string, n: number, hue: number?): Rail
	return { kind = kind, hue = hue or 0, n = n, x = table.create(n, 0), y = table.create(n, 0), z = table.create(n, 0), w = table.create(n, 0), tr = 1 }
end
-- ang: góc quanh mặt cắt (0 sống lưng, + sườn phải); u0..u1: đoạn thân; wmax: bề rộng lớn nhất (stud)
local function fillRail(r: Rail, body: Body, ang: number, u0: number, u1: number, gap: number, wmax: number, id: number, phase: number, swift: number, vis: number, off: number?, wave: number?)
	local o, wv = off or 0, wave or 1
	local ca, sa = cos(ang), sin(ang)
	local near = 1e9
	for i = 1, r.n do
		local s = (i - 1) / (r.n - 1)
		local x, y, z, rx, ry, rz, ux, uy, uz, _, _, _, rad = at(body, u0 + (u1 - u0) * s)
		local nx, ny, nz = rx * sa + ux * ca, ry * sa + uy * ca, rz * sa + uz * ca
		local tx, ty, tz = rx * ca - ux * sa, ry * ca - uy * sa, rz * ca - uz * sa
		local out = rad + gap + 0.35 * wv * sin(3.1 * phase - 6 * s + id)
		local side = 0.5 * wv * s * sin(4.2 * phase - 7.5 * s + id) * (1 - 0.35 * swift)
		-- o: các vệt song song xếp theo đường chéo (lên + sang bên) để thấy rõ cả từ bên lẫn từ sau
		local px, py, pz = x + nx * out + tx * side + (nx + tx) * 0.7071 * o, y + ny * out + ty * side + (ny + ty) * 0.7071 * o, z + nz * out + tz * side + (nz + tz) * 0.7071 * o
		r.x[i], r.y[i], r.z[i] = px, py, pz
		r.w[i] = wmax * sin(pi * s) ^ 0.7 * (0.85 + 0.15 * sin(2.3 * phase + i + id))
		local dx, dy, dz = px - CAMX, py - CAMY, pz - CAMZ
		near = min(near, dx * dx + dy * dy + dz * dz)
	end
	vis *= smooth(sqrt(near), 7, 22)
	r.tr = if vis < 0.03 then 1 else 1 - vis
end

-- khung vầng: gốc C, trục a (phải), b (lên), n (hướng ra sau mặt, = -hướng nhìn)
local cx, cy, cz = 0, 0, 0
local ax, ay, az, bx, by, bz, nx, ny, nz = 1, 0, 0, 0, 1, 0, 0, 0, 1
-- xương i ở toạ độ (x, y, z) trong khung vầng, xoay thêm góc "turn" quanh pháp tuyến
local function halo(i: number, x: number, y: number, z: number, turn: number)
	local o = (i - 1) * 12
	local c, s = cos(turn), sin(turn)
	B[o + 1], B[o + 2], B[o + 3] = cx + ax * x + bx * y + nx * z, cy + ay * x + by * y + ny * z, cz + az * x + bz * y + nz * z
	B[o + 4], B[o + 5], B[o + 6] = ax * c + bx * s, bx * c - ax * s, nx
	B[o + 7], B[o + 8], B[o + 9] = ay * c + by * s, by * c - ay * s, ny
	B[o + 10], B[o + 11], B[o + 12] = az * c + bz * s, bz * c - az * s, nz
end

-- bản sao xương src sang dst: vị trí cho trước, xoay thêm th quanh trục Z cục bộ (dùng cho cánh chim)
local function rolled(src: number, dst: number, px: number, py: number, pz: number, th: number)
	local o, d = (src - 1) * 12, (dst - 1) * 12
	local c, s = cos(th), sin(th)
	B[d + 1], B[d + 2], B[d + 3] = px, py, pz
	for r = 0, 2 do
		local a, b, k = B[o + 4 + r * 3], B[o + 5 + r * 3], B[o + 6 + r * 3]
		B[d + 4 + r * 3], B[d + 5 + r * 3], B[d + 6 + r * 3] = a * c + b * s, -a * s + b * c, k
	end
end

----------------------------------------------------------------- hào quang
export type Halo = { x: number, y: number, z: number, ux: number, uy: number, uz: number, size: number, tr: number }
export type Bird = { x: number, y: number, z: number, ux: number, uy: number, uz: number, vis: number }
export type Aura = {
	step: (dt: number, info: Info, camX: number, camY: number, camZ: number, draw: Draw) -> number, pulse: () -> (), show: (on: boolean) -> (), power: () -> number,
	rails: { Rail }, halo: Halo, birds: { Bird },
}

function AuraChoreo.new(element: string, body: Body, meta: Meta, ground: (number, number, number) -> number, o: Opts): Aura
	local q = AuraChoreo.QUALITY[o.quality] or AuraChoreo.QUALITY.Medium
	local seed = o.seed
	local legendary = o.rarity == "Legendary" or o.rarity == "Mythic"
	local mythic = o.rarity == "Mythic"
	local dim = if o.reduced then 0.82 else 1
	local calm = if o.reduced then 0.6 else 1
	local storm = element == "Storm"
	local veilMesh = VEIL[element] or VEIL.Fire
	local veilShort = veilMesh .. "S"
	local sigilMesh = if storm then "VfxAuDrums" else (SIGIL[element] or SIGIL.Fire)

	local t = 0
	local power, swift = 0.3, 0 -- mạnh/yếu; độ kéo dài khi bay nhanh
	local shown, wantShown = 0, true
	local pulseAt = -10
	local phase, roll, beat = tau * hash(seed, 1), tau * hash(seed, 3), 0 -- pha tích luỹ, không nhân t với tốc độ
	local crawl = 0
	local lagX, lagY, lagZ, placed = 0, 0, 0, false
	local near, far = 1, 1
	local glow = 0 -- 0..1: độ rực của vầng/trống
	local skin: Choreo.Skin = nil :: any
	local bindSigil = bindOf(meta, sigilMesh)
	local nSigil = #bindSigil // 3
	-- ray khí cho Beam (Aura.luau dựng): sống lưng, hai sườn, gáy; Huyền thoại thêm ray vàng, Thần thoại thêm ray bảy sắc
	local rails: { Rail } = {}
	local railTop = newRail("glow", if o.quality == "Light" then 4 else 6)
	table.insert(rails, railTop)
	local railFlank: { Rail } = {}
	for _ = 1, q.flanks do
		local r = newRail("glow", 5)
		table.insert(railFlank, r)
		table.insert(rails, r)
	end
	local railNape: { Rail } = {}
	for _ = 1, q.nape do
		local r = newRail("glow", 3)
		table.insert(railNape, r)
		table.insert(rails, r)
	end
	local railGold = if legendary and o.quality ~= "Light" then newRail("gold", 5) else nil
	-- bảy vệt song song: mỗi vệt một Beam mảnh một màu, xếp cạnh nhau thành dải lụa bảy sắc
	local railRainbow: { Rail } = {}
	if mythic and q.rainbow then
		for h = 0, 6 do
			railRainbow[h + 1] = newRail("rainbow", 7, h)
		end
	end
	if railGold then
		table.insert(rails, railGold)
	end
	for _, r in railRainbow do
		table.insert(rails, r)
	end
	local birdInfo: { Bird } = {}
	for i = 1, if legendary then q.birds else 0 do
		birdInfo[i] = { x = 0, y = 0, z = 0, ux = 0, uy = 1, uz = 0, vis = 0 }
	end
	local ringInfo: Halo = { x = 0, y = 0, z = 0, ux = 0, uy = 1, uz = 0, size = 10, tr = 1 }

	local function burst(): number -- cú bung khi gầm / lên cấp
		local age = t - pulseAt
		return if age < 1.6 then exp(-3.0 * age) * sin(min(pi, age * 9)) + 0.5 * exp(-2.2 * age) * smooth(age, 0, 0.12) else 0
	end

	-- Khung vầng: đứng trong mặt phẳng dọc thân (nhìn từ bên là thấy tròn), nghiêng tối đa ~30° về phía camera,
	-- đặt SAU đầu (lệch xa camera). Nhìn từ sau/trước thì thành lát mỏng và mờ đi, không che người cưỡi.
	local function frame(camX: number, camY: number, camZ: number, dt: number)
		local h = body.head
		local headAz = math.atan2(h[10], h[12])
		local tx, ty, tz = h[1] - h[10] * 2.6, h[2] - h[11] * 2.6 + 1.3, h[3] - h[12] * 2.6
		if not placed then
			placed = true
			lagX, lagY, lagZ = tx, ty, tz
		end
		local vx, vy, vz = camX - lagX, camY - lagY, camZ - lagZ
		local d = max(1, sqrt(vx * vx + vy * vy + vz * vz))
		local delta = (math.atan2(vx, vz) - headAz + pi) % tau - pi -- (-pi, pi]; 0 = camera ở trước mũi rồng
		local sgn = if delta >= 0 then 1 else -1
		local eps = delta - sgn * pi / 2 -- lệch khỏi phương ngang thân
		local azN = headAz + sgn * pi / 2 + 0.55 * sin(2 * eps)
		local flat = max(0.01, sqrt(vx * vx + vz * vz))
		local phi = max(-0.25, min(0.45, math.atan2(vy, flat) * 0.4))
		local cp = cos(phi)
		local fx, fy, fz = cp * sin(azN), sin(phi), cp * cos(azN)
		-- lệch xa camera để vầng nằm sau đầu
		tx, tz = tx - fx * 1.9, tz - fz * 1.9
		local k = 1 - exp(-18 * dt)
		lagX += (tx - lagX) * k
		lagY += (ty - lagY) * k
		lagZ += (tz - lagZ) * k
		local ex, ey, ez = tx - lagX, ty - lagY, tz - lagZ -- trễ tối đa 0,8 stud để vầng không rời đầu khi bay nhanh
		local e = sqrt(ex * ex + ey * ey + ez * ez)
		if e > 0.8 then
			lagX, lagY, lagZ = tx - ex / e * 0.8, ty - ey / e * 0.8, tz - ez / e * 0.8
		end
		cx, cy, cz = lagX, lagY, lagZ
		local len = max(1e-3, sqrt(fx * fx + fz * fz))
		ax, ay, az = -fz / len, 0, fx / len
		bx, by, bz = -(fy * az - fz * ay), -(fz * ax - fx * az), -(fx * ay - fy * ax)
		nx, ny, nz = -fx, -fy, -fz
		-- camera ở sau lưng rồng, gần: vầng gần như biến mất để thấy đường bay
		local back = clamp01(-(vx * h[10] + vz * h[12]) / d * 1.6 - 0.25)
		local close = 1 - smooth(d, 42, 80)
		near = 1 - back * close * (if o.mine then 1 else 0.7)
		local facing = abs(fx * vx + fy * vy + fz * vz) / d
		return smooth(facing, 0.10, 0.45) * (0.04 + 0.96 * near)
	end

	-- vầng mặt trống Đông Sơn khắc ánh sáng: 17 xương = tâm + 2 vòng x 8 hướng
	local function sigil(see: number)
		local b = burst()
		local k = 0.56 * (1 + 0.10 * power + 0.42 * b)
		halo(1, 0, 0, 0, roll)
		for i = 2, nSigil do
			local outer = i > 9
			local x, y = bindSigil[(i - 1) * 3 + 1], bindSigil[(i - 1) * 3 + 2]
			local turn = roll + (if outer then 0.35 * sin(0.5 * t + 1.0) else 0.12 * sin(0.7 * t))
			local ct, st = cos(turn), sin(turn)
			local kr = k * (if outer then 1 + 0.05 * sin(1.3 * t + i * 0.7) + 0.12 * b else 1 + 0.03 * sin(1.9 * t + i))
			halo(i, (x * ct - y * st) * kr, (x * st + y * ct) * kr, (if outer then 0.12 * sin(1.5 * t + i) * k else 0), turn)
		end
		local vis = clamp01(glow) * see * shown
		ringInfo.x, ringInfo.y, ringInfo.z, ringInfo.ux, ringInfo.uy, ringInfo.uz = cx, cy, cz, bx, by, bz
		ringInfo.size, ringInfo.tr = 17.5 * k, 1 - 0.85 * vis
		skin("sigil", sigilMesh, cx, cy, cz, 1, 1 - 0.8 * vis, dim, dim * TG, dim * TB, nSigil)
	end

	-- bảy trống Thần Sét nhỏ thành cung sau đầu, mỗi trống gõ lần lượt
	local DX, DY, DZ = table.create(7, 0), table.create(7, 0), table.create(7, 0)
	local function drums(see: number)
		local b = burst()
		local arcR = min(6.4, 4.0 * (1 + 0.10 * power + 0.55 * b))
		local arc = arcR / 5.4 -- bán kính cung / bán kính nghỉ của mesh
		for i = 0, 6 do
			local x, y = bindSigil[i * 3 + 1], bindSigil[i * 3 + 2]
			local age = ((beat - i / 7) % 1) * 1.05
			local hit = exp(-6 * age) * sin(min(pi, age * 16))
			local ring = exp(-4.5 * age) * sin(30 * age)
			local id = i * 1.7 + seed
			local out = arc * (1 + 0.03 * sin(1.8 * t + id) + 0.05 * hit)
			local turn = 0.10 * sin(0.7 * t + i) + 0.10 * ring
			halo(i + 1, x * out, y * out, (0.7 * hit + 0.25 * sin(1.5 * t + id)), turn)
			DX[i + 1], DY[i + 1], DZ[i + 1] = B[i * 12 + 1] - nx * 0.4, B[i * 12 + 2] - ny * 0.4, B[i * 12 + 3] - nz * 0.4
		end
		local vis = clamp01(0.35 + 0.65 * glow) * see * shown
		ringInfo.x, ringInfo.y, ringInfo.z, ringInfo.ux, ringInfo.uy, ringInfo.uz = cx, cy, cz, bx, by, bz
		ringInfo.size, ringInfo.tr = arcR * 3.5, 1 - 0.65 * vis
		skin("sigil", "VfxAuDrums", cx, cy, cz, 1, 1 - 0.9 * vis, dim, dim * TG, dim * TB, 7)
	end

	-- tia điện nhảy giữa hai trống kề nhau, chạy theo nhịp gõ
	local function jump(name: string, j: number, k: number, vis: number)
		local x0, y0, z0, x1, y1, z1 = DX[k], DY[k], DZ[k], DX[k + 1], DY[k + 1], DZ[k + 1]
		local clock = t / 0.11 + j * 0.37
		local epoch = floor(clock)
		local f = clock - epoch
		f = f * f * (3 - 2 * f)
		local dx, dy, dz = x1 - x0, y1 - y0, z1 - z0
		local d = max(0.1, sqrt(dx * dx + dy * dy + dz * dz))
		local wx, wy, wz = (dy * bz - dz * by) / d, (dz * bx - dx * bz) / d, (dx * by - dy * bx) / d
		for i = 1, 10 do
			local s = (i - 1) / 9
			local edge = min(1, 6 * s, 6 * (1 - s))
			local j1 = (lerp(hash(i + j * 13, epoch), hash(i + j * 13, epoch + 1), f) - 0.5) * 2 * 0.35 * edge
			local j2 = (lerp(hash(i + j * 29, epoch), hash(i + j * 29, epoch + 1), f) - 0.5) * 2 * 0.35 * edge
			PX[i], PY[i], PZ[i] = x0 + dx * s + bx * j1 + wx * j2, y0 + dy * s + by * j1 + wy * j2, z0 + dz * s + bz * j1 + wz * j2
			NX[i], NY[i], NZ[i] = wx, wy, wz
		end
		strandBones(10)
		skin(name, "VfxAuArc", PX[5], PY[5], PZ[5], 1, 1 - vis, dim, dim, dim, 10)
	end

	local function stormArcs(vis: number)
		for j = 0, q.arcs - 1 do
			local p = beat * 0.5 + j / q.arcs
			local cyc = floor(p * 7)
			local a = p * 7 - cyc
			local k = cyc % 7 + 1
			if k < 7 then
				local v = vis * sin(pi * a) ^ 0.8
				if v > 0.04 then
					jump(slot("arc", j), j, k, 0.9 * v)
				end
			end
		end
	end

	-- tia sét mảnh bò dọc sống lưng từ đuôi lên vai
	local function crawling(vis: number)
		local seat = body.seat
		local count = max(0, q.arcs - 1)
		for j = 0, count - 1 do
			local p = crawl + j / count
			local cyc = floor(p)
			local a = p - cyc
			local id = cyc * 3.7 + j * 9.1 + seed
			local u1 = lerp(1.02, seat + 0.34, a)
			local side = if hash(id, 1) > 0.5 then 1 else -1
			sheet(skin, body, slot("crawl", j), "VfxAuArc", 10, side * (0.25 + 0.9 * hash(id, 2)), u1 - 0.24, u1, 0.7, 0.18, id, phase, swift, vis * sin(pi * a) ^ 0.8, dim)
		end
	end

	-- lưỡi lửa mỏng bong khỏi lưng, tự bay theo cung riêng
	local function licks(vis: number)
		for i = 0, q.extras - 1 do
			local life = 1.1 + 0.4 * hash(i, seed + 2)
			local p = t / life + i / max(1, q.extras)
			local cyc = floor(p)
			local a = p - cyc
			local id = i * 5.1 + cyc * 3.9 + seed
			local u = clamp01(body.seat + 0.12 + 0.55 * hash(id, 1))
			local x, y, z, rx, ry, rz, ux, uy, uz, fx, fy, fz, rad = at(body, u)
			local ang = (if hash(id, 4) > 0.5 then 1 else -1) * pi * (0.06 + 0.22 * hash(id, 2))
			local c, v = cos(ang), sin(ang)
			local dx, dy, dz = ux * c + rx * v, uy * c + ry * v, uz * c + rz * v
			for k = 0, 4 do
				local g = max(0, a - 0.08 * k)
				local r = rad + 0.6 + 2.4 * g * (0.7 + 0.6 * power)
				local drift = (1.6 + 9 * swift) * g * g
				local sway = 0.35 * sin(8 * t - 1.3 * k + id) * g
				PX[k + 1], PY[k + 1], PZ[k + 1] = x + dx * r - fx * drift + rx * sway, y + dy * r - fy * drift + 1.8 * g * g, z + dz * r - fz * drift + rz * sway
				NX[k + 1], NY[k + 1], NZ[k + 1] = rx, ry, rz
			end
			strandBones(5)
			local v2 = vis * sin(pi * a) ^ 0.8
			if v2 > 0.04 then
				skin(slot("lick", i), "VfxAuTongue", PX[3], PY[3], PZ[3], 1, 1 - v2, dim, dim, dim, 5)
			end
		end
	end

	-- vài lá tre bay thưa quanh thân
	local function leaves(vis: number)
		local mx, my, mz = 0, 0, 0
		for i = 0, 5 do
			local sp = 0.9 + 0.5 * hash(i, seed)
			local a = tau * i / 6 + 1.5 * roll * sp + i
			local p = 0.05 * t * sp + hash(i, seed + 4)
			local u = lerp(body.seat + 0.12, 1.0 + 0.3 * swift, 0.5 - 0.5 * cos(tau * p))
			local x, y, z, rx, ry, rz, ux, uy, uz, fx, fy, fz, rad = at(body, u)
			local r = rad + 2.0 + 1.1 * hash(i, 7) + 0.6 * sin(2.2 * t + i * 2)
			local c, v = cos(a), sin(a)
			local px, py, pz = x + (rx * c + ux * v) * r, y + (ry * c + uy * v) * r, z + (rz * c + uz * v) * r
			local gx, gy, gz = -rx * v + ux * c - fx * 0.5, -ry * v + uy * c - fy * 0.5, -rz * v + uz * c - fz * 0.5
			local tum = 2.6 * t * sp + i
			aimBone(i + 1, px, py, pz, gx, gy, gz, rx * cos(tum) + fx * sin(tum), ry * cos(tum) + fy * sin(tum) + 0.2, rz * cos(tum) + fz * sin(tum))
			mx += px / 6
			my += py / 6
			mz += pz / 6
		end
		skin("leaves", "VfxAuLeaf", mx, my, mz, 1, 1 - vis, dim, dim, dim, 6)
	end

	-- phiến băng nhỏ lơ lửng quanh vai, xoay chậm
	local function shards(vis: number)
		local x, y, z, rx, ry, rz, ux, uy, uz, fx, fy, fz, rad = at(body, max(0.12, body.seat - 0.04))
		local mx, my, mz = 0, 0, 0
		for i = 0, 4 do
			local a = tau * i / 5 + 0.9 * roll + i
			local r = rad + 3.4 + 0.5 * sin(2.4 * t + i * 1.7) + 1.4 * burst()
			local c, v = cos(a), sin(a) * 0.8 + 0.15
			local slide = -1.2 + 0.8 * sin(1.6 * t + i) - 3.2 * swift
			local px, py, pz = x + (rx * c + ux * v) * r + fx * slide, y + (ry * c + uy * v) * r + fy * slide + 0.4, z + (rz * c + uz * v) * r + fz * slide
			local ox, oy, oz = rx * c + ux * v, ry * c + uy * v, rz * c + uz * v
			local lean = -1.4 * swift
			aimBone(i + 1, px, py, pz, ox + fx * lean, oy + fy * lean, oz + fz * lean, fx + ox * 0.2, fy + 0.1, fz + oz * 0.2)
			local o1, tw = i * 12, 1.1 * sin(1.9 * t + i * 2.2)
			local ct, st = cos(tw), sin(tw)
			for row = 4, 10, 3 do
				local r1, u1 = B[o1 + row], B[o1 + row + 1]
				B[o1 + row], B[o1 + row + 1] = r1 * ct + u1 * st, u1 * ct - r1 * st
			end
			mx += px / 5
			my += py / 5
			mz += pz / 5
		end
		skin("shards", "VfxAuShard", mx, my, mz, 1, 1 - vis, dim, dim, dim, 5)
	end

	-- chim Lạc ánh vàng bay thật quanh thân, vỗ cánh
	local function birdPos(i: number, tt: number): (number, number, number, number, number, number)
		local u0 = min(0.7, body.seat + 0.12) -- sau yên, thân thẳng, không lượn vào cổ/ngực
		local u = u0 + (0.84 - u0) * (0.5 - 0.5 * cos(0.26 * tt + i * 2.1 + seed))
		local x, y, z, rx, ry, rz, ux, uy, uz, fx, fy, fz, rad = at(body, u)
		-- vòng elip nằm trên lưng và hai sườn (đáy vòng vẫn cao hơn da), nên không chui xuống đất hay xuyên thân
		local a = (1.0 + 0.17 * i) * tt + i * 2.1
		local c, v = cos(a), sin(a)
		local sx = rad + 3.8 + 0.6 * sin(0.8 * tt + i * 1.3)
		local sy = 9.0 + 1.8 * v
		-- "hướng lên" của chim = pháp tuyến mặt cánh: nghiêng ra ngoài và luôn có thành phần lên (không bao giờ về 0 nên khung không lật), cánh quay mặt ra phía người xem
		return x + rx * c * sx + ux * sy, y + ry * c * sx + uy * sy, z + rz * c * sx + uz * sy, rx * c + ux * 0.9 + fx * 0.9, ry * c + uy * 0.9 + fy * 0.9, rz * c + uz * 0.9 + fz * 0.9 -- + trục thân: không bao giờ song song hướng bay
	end
	local roll_: { { number } } = {}
	local function birds(vis: number, dt: number)
		local bind = bindOf(meta, "VfxAuBird")
		for i = 0, q.birds - 1 do
			local px, py, pz = birdPos(i, t)
			local qx, qy, qz = birdPos(i, t + 0.08)
			-- mặt cánh luôn quay về phía camera để thấy trọn dáng chim (vẫn vuông góc hướng bay)
			local ox, oy, oz = CAMX - px, CAMY - py, CAMZ - pz
			-- Pháp tuyến cánh `st` luôn vuông góc hướng bay và quay liên tục (không bao giờ lật): mỗi khung chiếu lại
			-- lên mặt phẳng vuông góc hướng bay rồi nghiêng dần về hướng mong muốn; hướng mong muốn gần song song thì giữ nguyên
			local hx, hy, hz = qx - px, qy - py, qz - pz
			local hl = max(1e-4, sqrt(hx * hx + hy * hy + hz * hz))
			hx, hy, hz = hx / hl, hy / hl, hz / hl
			local st = roll_[i + 1]
			if not st then
				st = { ox, oy, oz }
				roll_[i + 1] = st
			end
			local a1, a2, a3 = st[1] :: number, st[2] :: number, st[3] :: number
			local ds = a1 * hx + a2 * hy + a3 * hz
			local sx0, sy0, sz0 = a1 - ds * hx, a2 - ds * hy, a3 - ds * hz
			local sl: number = sqrt(sx0 * sx0 + sy0 * sy0 + sz0 * sz0)
			if sl < 1e-3 then
				local ol: number = max(1e-3, sqrt(ox * ox + oy * oy + oz * oz))
				sx0, sy0, sz0, sl = ox, oy, oz, ol
			end
			sx0, sy0, sz0 = sx0 / sl, sy0 / sl, sz0 / sl
			local dw = ox * hx + oy * hy + oz * hz
			local wx, wy, wz = ox - dw * hx, oy - dw * hy, oz - dw * hz
			local wl = sqrt(wx * wx + wy * wy + wz * wz)
			if wl > 0.3 then
				local k = 1 - exp(-4 * dt)
				sx0, sy0, sz0 = sx0 + (wx / wl - sx0) * k, sy0 + (wy / wl - sy0) * k, sz0 + (wz / wl - sz0) * k
			end
			st[1], st[2], st[3] = sx0, sy0, sz0
			aimBone(1, px, py, pz, hx, hy, hz, sx0, sy0, sz0)
			local flap = 0.8 * sin(tau * 2.4 * t + i * 1.9)
			for w = 0, 1 do
				local inner, outer = 2 + w * 2, 3 + w * 2
				local ix, iy, iz = bind[(inner - 1) * 3 + 1], bind[(inner - 1) * 3 + 2], bind[(inner - 1) * 3 + 3]
				local ox2, oy2, oz2 = bind[(outer - 1) * 3 + 1] - ix, bind[(outer - 1) * 3 + 2] - iy, bind[(outer - 1) * 3 + 3] - iz
				local rb = bind[1]
				local dx0, dy0, dz0 = ix - rb, iy - bind[2], iz - bind[3]
				local r0, r1, r2, r3, r4, r5, r6, r7, r8 = B[4], B[5], B[6], B[7], B[8], B[9], B[10], B[11], B[12]
				local th = flap * (if ix > 0 then 1 else -1)
				rolled(1, inner, px + r0 * dx0 + r1 * dy0 + r2 * dz0, py + r3 * dx0 + r4 * dy0 + r5 * dz0, pz + r6 * dx0 + r7 * dy0 + r8 * dz0, th)
				-- cánh ngoài: nối vào cánh trong, chậm pha
				local o2 = (inner - 1) * 12
				local s0, s1, s2, s3, s4, s5, s6, s7, s8 = B[o2 + 4], B[o2 + 5], B[o2 + 6], B[o2 + 7], B[o2 + 8], B[o2 + 9], B[o2 + 10], B[o2 + 11], B[o2 + 12]
				local ipx, ipy, ipz = B[o2 + 1], B[o2 + 2], B[o2 + 3]
				rolled(inner, outer, ipx + s0 * ox2 + s1 * oy2 + s2 * oz2, ipy + s3 * ox2 + s4 * oy2 + s5 * oz2, ipz + s6 * ox2 + s7 * oy2 + s8 * oz2, 0.55 * flap * (if ix > 0 then 1 else -1))
			end
			-- mờ vừa phải (độ trong 0,35-0,5): nhận ra chim nhờ dáng và nhịp vỗ, không nhờ khối đặc
			local see = clamp01(vis) * (0.9 + 0.1 * sin(1.1 * t + i))
			skin(slot("bird", i), "VfxAuBird", px, py, pz, 1, 1 - 0.75 * see, dim, dim, dim, 5)
			local info = birdInfo[i + 1]
			info.x, info.y, info.z, info.ux, info.uy, info.uz, info.vis = px, py, pz, ox, oy, oz, see
		end
	end

	-- vòng chuyển động chung của một hệ
	local function body_(vis: number, seat: number, extra: number, soft: number)
		-- dải khí chạy sau yên: sống lưng + hai sườn, kéo dài quá đuôi khi bay nhanh
		local tail0 = min(0.72, seat + 0.09)
		local tail1 = 1 + extra / body.length
		sheet(skin, body, "top", veilMesh, 14, 0, tail0, tail1, 0.8, 0.55 + 0.45 * power, seed, phase, swift, vis, dim)
		fillRail(railTop, body, 0, tail0 - 0.03, tail1, 0.9, 2.6 + 0.8 * power, seed, phase, swift, soft)
		for f = 1, q.flanks do
			local sd = if f == 1 then 1 else -1
			sheet(skin, body, slot("flank", f), veilMesh, 14, sd * 1.12, tail0 + 0.03 * f, tail1 * 0.97, 0.5, 0.45 + 0.4 * power, seed + 2.6 * f, phase, swift, vis * 0.8, dim)
			fillRail(railFlank[f], body, sd * 1.12, tail0 + 0.03 * f, tail1 * 0.97, 0.8, 2.0 + 0.6 * power, seed + 2.6 * f, phase, swift, soft * 0.85)
		end
		-- gáy: dải ngắn ôm hai bên cổ, chừa hẳn sống lưng và vùng yên
		local nape1 = seat - 0.075
		if q.nape > 0 and nape1 - 0.06 > 0.06 then
			for f = 1, q.nape do
				local sd = if f == 1 then 1 else -1
				sheet(skin, body, slot("nape", f), veilShort, 8, sd * 1.05, 0.06, nape1, 0.55, 0.28, seed + 5.1 * f, phase, swift, vis * 0.85, dim)
				fillRail(railNape[f], body, sd * 1.05, 0.06, nape1, 0.9, 1.6, seed + 5.1 * f, phase, swift, soft * 0.8)
			end
		end
		if railGold then
			fillRail(railGold, body, 0.35, tail0, tail1, 1.5, 1.7, seed + 9, phase * 1.1, swift, soft * 0.85)
		end
		for h, r in railRainbow do
			-- từ gáy qua vai phải tới quá đuôi, uốn sóng mềm; mỗi vệt lệch 0,26 stud
			fillRail(r, body, 0.35, 0.07, tail1, 3.0, 1.0, seed + 4, phase * 0.9, swift, soft, (h - 4) * 0.25, 2.4)
		end
	end

	local self = {}
	function self.step(dt: number, info: Info, camX: number, camY: number, camZ: number, draw: Draw): number
		dt = min(dt, 0.1)
		t += dt
		skin = draw.skin
		CAMX, CAMY, CAMZ = camX, camY, camZ
		TG, TB = if legendary then 0.9 else 1, if legendary then 0.62 else 1
		local fast = if info.flying then smooth(info.speed, 24, 48) else 0
		local want = 0.28 + 0.20 * smooth(info.speed, 2, 16) + (if info.flying then 0.12 else 0) + 0.20 * fast
		if info.breathing then
			want = 1
		end
		power += (want * calm - power) * (1 - exp(-(if want > power then 6 else 2.2) * dt))
		swift += (fast - swift) * (1 - exp(-2.6 * dt))
		shown += ((if wantShown then 1 else 0) - shown) * (1 - exp(-7 * dt))
		if wantShown and shown > 0.995 then
			shown = 1
		end
		phase += dt * (0.75 + 0.75 * power + 0.8 * swift)
		roll += dt * (0.16 + 0.26 * power) * (1 + 2.0 * burst())
		beat += dt * (0.22 + 0.20 * power)
		crawl += dt / (1.5 - 0.4 * power)
		-- độ rực: nhẹ khi đứng yên, rực khi phun hơi / gầm / vọt nhanh
		local goal = 0.50 + 0.32 * clamp01((power - 0.28) / 0.72) + 0.12 * fast + 0.50 * burst()
		glow += (goal - glow) * (1 - exp(-(if goal > glow then 7 else 2.5) * dt))
		far = 1 - smooth(info.distance, 108, 122)
		local gone = 1 - smooth(info.distance, 235, 250)
		if shown < 0.02 or gone < 0.02 then
			placed = false
			ringInfo.tr = 1
			for _, r in rails do
				r.tr = 1
			end
			for _, b in birdInfo do
				b.vis = 0
			end
			return 0
		end
		local keep = shown
		shown *= gone
		AuraChoreo.observe(body, dt, info.speed)
		local see = frame(camX, camY, camZ, dt)
		if storm then
			drums(see)
		else
			sigil(see)
		end
		if far > 0.03 then
			local vis = shown * far * (0.62 + 0.30 * power + 0.30 * burst())
			vis = clamp01(vis)
			vis = clamp01(vis * (if element == "Wind" or element == "Ice" then 1.4 elseif element == "Storm" then 1.25 else 1))
			body_(vis, body.seat, 4 + 12 * swift + 3 * power, clamp01(shown * far * (0.80 + 0.20 * power + 0.35 * burst())))
			if storm then
				if q.arcs > 0 then
					stormArcs(shown * far)
					crawling(vis)
				end
			elseif q.extras > 0 then
				if element == "Fire" then
					licks(vis)
				elseif element == "Wind" then
					leaves(vis)
				else
					shards(vis)
				end
			end
			if legendary and q.birds > 0 then
				birds(shown * far * 0.95, dt)
			end
		else
			for _, r in rails do
				r.tr = 1
			end
			for _, b in birdInfo do
				b.vis = 0
			end
		end
		shown = keep
		return shown * far
	end
	function self.pulse()
		pulseAt = t
	end
	function self.show(on: boolean)
		wantShown = on
	end
	function self.power(): number
		return power
	end
	self.rails, self.halo, self.birds = rails, ringInfo, birdInfo
	return self
end

----------------------------------------------------------------- vệt bay cho rồng đang chở người
-- Ba dải mọc từ hông (hai sườn + sống lưng), dài dần theo tốc độ; đứng yên thì thu hết vào thân.
export type Trail = { step: (dt: number, info: Info, draw: Draw) -> number, show: (on: boolean) -> (), pulse: () -> () }
function AuraChoreo.newTrail(element: string, body: Body, o: Opts): Trail
	local mesh = VEIL[element] or VEIL.Fire
	local t, phase, amount, shown, want, kick = 0, tau * hash(o.seed, 1), 0, 0, true, -10
	local dim = if o.reduced then 0.82 else 1
	local lanes = if o.quality == "High" then 3 elseif o.quality == "Medium" then 2 else 1
	local self = {}
	function self.step(dt: number, info: Info, draw: Draw): number
		dt = min(dt, 0.1)
		t += dt
		local goal = if info.flying then smooth(info.speed, 8, 44) else 0
		amount += (goal - amount) * (1 - exp(-(if goal > amount then 3 else 2) * dt))
		shown += ((if want then 1 else 0) - shown) * (1 - exp(-7 * dt))
		phase += dt * (1.6 + 2.2 * amount)
		AuraChoreo.observe(body, dt, info.speed)
		local size = amount ^ 0.6 * shown * (1 - smooth(info.distance, 150, 180))
		if size < 0.04 then
			return 0
		end
		TG, TB = 1, 1
		CAMX, CAMY, CAMZ = 1e6, 0, 0 -- vệt bay không tan theo khoảng cách camera: người cưỡi phải thấy rõ
		local small = min(1, body.length / 26) -- rồng Thiếu niên ngắn hơn thì vệt cũng gọn hơn
		local reach = (10 + 30 * amount) * (0.55 + 0.45 * small) * (1 + 0.3 * exp(-3 * (t - kick)))
		for lane = 1, lanes do
			local ang = if lane == 1 then 1.1 elseif lane == 2 then -1.1 else 0
			local u1 = 1 + (if ang == 0 then 1.15 else 1) * reach / body.length
			sheet(draw.skin, body, slot("trail", lane), mesh, 14, ang, 0.52, u1, 0.7, (0.5 + 0.7 * small) * (0.4 + 0.6 * amount), o.seed + lane * 2.1, phase, amount, 0.8 * size, dim)
		end
		return size
	end
	function self.show(on: boolean)
		want = on
	end
	function self.pulse()
		kick = t
	end
	return self
end

return AuraChoreo
