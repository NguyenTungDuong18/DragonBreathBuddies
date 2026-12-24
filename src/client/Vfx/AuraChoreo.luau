--!strict
--!native
--!optimize 2
-- AuraChoreo: biên đạo thuần toán của hào quang rồng Trưởng thành và vệt bay. KHÔNG dùng API Roblox,
-- nên chạy được trong lune để kiểm tra và dựng hình duyệt. Toạ độ là toạ độ thế giới.
local Choreo = require(script.Parent.Choreo)

local AuraChoreo = {}

local pi, tau = math.pi, math.pi * 2
local sin, cos, floor, min, max, exp, sqrt, abs = math.sin, math.cos, math.floor, math.min, math.max, math.exp, math.sqrt, math.abs
local hash, smooth, spring, slot = Choreo.hash, Choreo.smooth, Choreo.spring, Choreo.slot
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
export type Level = {
	samples: number, strands: number, steps: number, bits: number, second: boolean, hoops: number, bolts: number, crawl: number,
	particles: number, crown: boolean, max: number,
}
AuraChoreo.QUALITY = {
	High = { samples = 20, strands = 2, steps = 4, bits = 4, second = true, hoops = 3, bolts = 3, crawl = 4, particles = 84, crown = true, max = 14 },
	Medium = { samples = 14, strands = 2, steps = 1, bits = 1, second = false, hoops = 1, bolts = 2, crawl = 2, particles = 40, crown = true, max = 8 },
	Light = { samples = 10, strands = 1, steps = 0, bits = 0, second = false, hoops = 0, bolts = 1, crawl = 1, particles = 0, crown = false, max = 4 },
} :: { [string]: Level }

local HALO: { [string]: string } = { Fire = "VfxHaloFire", Wind = "VfxHaloWind", Ice = "VfxHaloIce", Storm = "VfxDrums" }
local OWN: { [string]: { string } } = {
	Fire = { "VfxHaloFire", "VfxRibbonFire", "VfxLick", "VfxPawFire" },
	Wind = { "VfxHaloWind", "VfxSilk", "VfxCloudHoop", "VfxLeaves", "VfxCloud" },
	Ice = { "VfxHaloIce", "VfxBlades", "VfxRibbonIce", "VfxMistRoll", "VfxFrostFlower", "VfxMist" },
	Storm = { "VfxDrums", "VfxBolt", "VfxRibbonStorm", "VfxOrb" },
}
AuraChoreo.TRAIL = { Fire = "VfxRibbonFire", Wind = "VfxSilk", Ice = "VfxRibbonIce", Storm = "VfxRibbonStorm" } :: { [string]: string }
function AuraChoreo.meshes(element: string, rarity: string?): { string }
	local list = table.clone(OWN[element] or OWN.Fire)
	if rarity == "Legendary" or rarity == "Mythic" then
		table.insert(list, "VfxCrown")
	end
	if rarity == "Mythic" then
		table.insert(list, "VfxRibbonMyth")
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

-- khung vầng: gốc C, trục X (phải), Y (lên), Z = -hướng nhìn
local cx, cy, cz = 0, 0, 0
local ax, ay, az, bx, by, bz, nx, ny, nz = 1, 0, 0, 0, 1, 0, 0, 0, 1
-- xương i ở toạ độ (x, y, z) trong khung vầng, xoay thêm góc "turn" trong mặt vầng, nghiêng "tilt" quanh trục tiếp tuyến
local function halo(i: number, x: number, y: number, z: number, turn: number)
	local o = (i - 1) * 12
	local c, s = cos(turn), sin(turn)
	B[o + 1], B[o + 2], B[o + 3] = cx + ax * x + bx * y + nx * z, cy + ay * x + by * y + ny * z, cz + az * x + bz * y + nz * z
	B[o + 4], B[o + 5], B[o + 6] = ax * c + bx * s, bx * c - ax * s, nx
	B[o + 7], B[o + 8], B[o + 9] = ay * c + by * s, by * c - ay * s, ny
	B[o + 10], B[o + 11], B[o + 12] = az * c + bz * s, bz * c - az * s, nz
end

-- Dựng khung vầng: pháp tuyến = hướng rồng (dx, dz) quay một phần về phía camera, mượt với mọi góc nhìn
local function faceCamera(dx: number, dz: number, vx: number, vy: number, vz: number, pull: number)
	local forward = math.atan2(dx, dz)
	local delta = math.atan2(vx, vz) - forward
	-- vầng hai mặt nên góc tính theo chu kỳ pi: nhìn ngang hay nhìn thẳng đều thấy trọn hình
	local yaw = forward + delta - pull * sin(2 * delta)
	local flat = max(0.01, sqrt(vx * vx + vz * vz))
	local pitch = max(-0.5, min(0.5, math.atan2(vy, flat) * 0.45))
	local s, c, sp, cp = sin(yaw), cos(yaw), sin(pitch), cos(pitch)
	local fx, fy, fz = s * cp, sp, c * cp
	ax, ay, az = -c, 0, s -- phải = nhìn x lên
	bx, by, bz = s * -sp, cp, c * -sp
	nx, ny, nz = -fx, -fy, -fz
end

----------------------------------------------------------------- hào quang
export type Aura = { step: (dt: number, info: Info, camX: number, camY: number, camZ: number, draw: Draw) -> number, pulse: () -> (), show: (on: boolean) -> (), power: () -> number }

function AuraChoreo.new(element: string, body: Body, meta: Meta, ground: (number, number, number) -> number, o: Opts): Aura
	local q = AuraChoreo.QUALITY[o.quality] or AuraChoreo.QUALITY.Medium
	local seed = o.seed
	local legendary = o.rarity == "Legendary" or o.rarity == "Mythic"
	local mythic = o.rarity == "Mythic"
	local rich = if o.rarity == "Rare" then 1.05 elseif o.rarity == "Epic" then 1.10 elseif legendary then 1.15 else 1
	local dim = if o.reduced then 0.82 else 1
	local calm = if o.reduced then 0.6 else 1

	local t = 0
	local power, swift = 0.3, 0 -- mạnh/yếu; độ kéo dài khi bay nhanh
	local shown, wantShown = 0, true
	local pulseAt = -10
	local phase, coil, roll, beat = tau * hash(seed, 1), tau * hash(seed, 2), tau * hash(seed, 3), 0 -- pha tích luỹ, không nhân t với tốc độ
	local crawl = 0
	local lagX, lagY, lagZ, placed = 0, 0, 0, false
	local near, far = 1, 1
	local put: Choreo.Put = nil :: any
	local skin: Choreo.Skin = nil :: any
	local rigid: Choreo.Rigid = nil :: any
	-- dấu chân
	local prints: { { number } } = {} -- x, y, z, góc, lúc in
	for i = 1, max(1, q.steps) do
		prints[i] = { 0, 0, 0, 0, -10 }
	end
	local nextPrint = 1
	local pawX, pawZ = { 0, 0, 0, 0 }, { 0, 0, 0, 0 }
	local pawDown, pawLast, pawGo = { true, true, true, true }, { -1, -1, -1, -1 }, { 0, 0, 0, 0 }

	local function burst(): number -- cú bung khi gầm / lên cấp
		local age = t - pulseAt
		return if age < 1.6 then exp(-3.0 * age) * sin(min(pi, age * 9)) + 0.5 * exp(-2.2 * age) * smooth(age, 0, 0.12) else 0
	end

	-- dải cuộn quanh thân. dir = chiều xoắn, turns = số vòng, gap = cách da
	local function coilStrand(name: string, mesh: string, dir: number, start: number, turns: number, u0: number, u1: number, gap: number, wild: number, size: number, tint: number)
		local puff = burst()
		for i = 1, 18 do
			local s = (i - 1) / 17
			local u = u0 + (u1 - u0) * s
			local x, y, z, rx, ry, rz, ux, uy, uz, _, _, _, rad = at(body, u)
			local a = start + dir * (tau * turns * s) + dir * 0.22 * sin(2.3 * phase - 7 * s)
			local c, v = cos(a), sin(a)
			-- quanh yên: phần đi qua phía trên lặn vào trong thân, không che người cưỡi
			local seat = 1 - smooth(abs(u - body.seat), 0.05, 0.13)
			if v > 0 then
				v *= 1 - seat
			end
			local r = rad + (0.5 + 0.5 * near) * (gap + wild * (0.5 + 0.5 * sin(3.1 * phase * 1.7 - 9 * s + start)) + 1.6 * puff) * smooth(s, 0, 0.12) * (1 - 0.45 * swift * s)
			local lift = 0.35 * wild * sin(2.7 * phase * 1.7 - 6.5 * s + start * 2)
			PX[i], PY[i], PZ[i] = x + (rx * c + ux * v) * r + ux * lift, y + (ry * c + uy * v) * r + uy * lift, z + (rz * c + uz * v) * r + uz * lift
			NX[i], NY[i], NZ[i] = rx * c + ux * v, ry * c + uy * v, rz * c + uz * v
		end
		strandBones(18)
		skin(name, mesh, PX[9], PY[9], PZ[9], max(0.03, size * shown * far * (0.4 + 0.6 * near)), tint, dim, dim, dim, 18)
	end

	-- lụa bay: chạy song song sống lưng, sóng ngang truyền về đuôi rồi bay quá đuôi
	local function silk(name: string, mesh: string, side: number, rise: number, u0: number, extra: number, amp: number, id: number, size: number, tint: number, bones: number)
		local puff = burst()
		local u1 = 1 + extra / body.length
		for i = 1, bones do
			local s = (i - 1) / (bones - 1)
			local u = u0 + (u1 - u0) * s
			local x, y, z, rx, ry, rz, ux, uy, uz, _, _, _, rad = at(body, u)
			local w1 = sin(4.4 * phase - 8.5 * s + id)
			local w2 = cos(3.3 * phase - 6.7 * s + id * 1.7)
			local grow = smooth(s, 0, 0.18)
			local out = side * (rad + 0.55 + (0.5 + 0.9 * s) * amp + 1.4 * puff) * grow + amp * (0.35 + 0.9 * s) * w1 * (1 - 0.35 * swift)
			local up = rise * grow * (1 + 0.5 * puff) + amp * (0.30 + 0.75 * s) * w2 * (1 - 0.3 * swift)
			PX[i], PY[i], PZ[i] = x + rx * out + ux * up, y + ry * out + uy * up, z + rz * out + uz * up
			-- mặt lụa hướng chếch ra ngoài và vặn nhẹ như vải thật
			local tw = 0.55 * sin(3.0 * phase - 5.5 * s + id * 2.3) + 0.45
			local c, v = cos(tw) * side, sin(tw)
			NX[i], NY[i], NZ[i] = rx * c + ux * v, ry * c + uy * v, rz * c + uz * v
		end
		strandBones(bones)
		local m = bones // 2
		skin(name, mesh, PX[m], PY[m], PZ[m], max(0.03, size * shown * far * (0.4 + 0.6 * near)), tint, dim, dim, dim, bones)
	end

	-- tia sét giữa hai điểm, các khớp trượt liên tục nên không chớp
	local function bolt(name: string, x0: number, y0: number, z0: number, x1: number, y1: number, z1: number, bow: number, amp: number, id: number, size: number)
		if size < 0.06 then
			return
		end
		local clock = t / 0.09 + id * 0.37
		local epoch = floor(clock)
		local f = clock - epoch
		f = f * f * (3 - 2 * f)
		local dx, dy, dz = x1 - x0, y1 - y0, z1 - z0
		local d = max(0.1, sqrt(dx * dx + dy * dy + dz * dz))
		-- hai trục vuông góc: "lên" của vầng và tích có hướng
		local ux, uy, uz = bx, by, bz
		local wx, wy, wz = (dy * uz - dz * uy) / d, (dz * ux - dx * uz) / d, (dx * uy - dy * ux) / d
		for i = 1, 10 do
			local s = (i - 1) / 9
			local edge = min(1, 6 * s, 6 * (1 - s))
			local j1 = (lerp(hash(i + id * 13, epoch), hash(i + id * 13, epoch + 1), f) - 0.5) * 2 * amp * edge + bow * sin(pi * s)
			local j2 = (lerp(hash(i + id * 29, epoch), hash(i + id * 29, epoch + 1), f) - 0.5) * 2 * amp * edge
			PX[i], PY[i], PZ[i] = x0 + dx * s + ux * j1 + wx * j2, y0 + dy * s + uy * j1 + wy * j2, z0 + dz * s + uz * j1 + wz * j2
			NX[i], NY[i], NZ[i] = wx, wy, wz
		end
		strandBones(10)
		skin(name, "VfxBolt", PX[5], PY[5], PZ[5], size * shown, 0, dim, dim, dim, 10)
	end

	-- tâm vầng ở sau đầu, trễ một chút so với đầu cho có quán tính
	local function placeHalo(camX: number, camY: number, camZ: number, dt: number, back: number, lift: number, u: number, pull: number)
		local h = body.head
		local x, y, z, fx, fz
		if u < 0 then
			x, y, z = h[1] - h[10] * back, h[2] - h[11] * back + lift, h[3] - h[12] * back
			fx, fz = h[10], h[12]
		else
			local px, py, pz, _, _, _, ux, uy, uz, gx, gy, gz = at(body, u)
			x, y, z = px + ux * lift - gx * back, py + uy * lift - gy * back, pz + uz * lift - gz * back
			fx, fz = gx, gz
		end
		if not placed then
			placed = true
			lagX, lagY, lagZ = x, y, z
		end
		local k = 1 - exp(-18 * dt)
		lagX += (x - lagX) * k
		lagY += (y - lagY) * k
		lagZ += (z - lagZ) * k
		local ex, ey, ez = x - lagX, y - lagY, z - lagZ -- giới hạn trễ 0,8 stud để vầng không rời đầu khi bay nhanh
		local e = sqrt(ex * ex + ey * ey + ez * ez)
		if e > 0.8 then
			lagX, lagY, lagZ = x - ex / e * 0.8, y - ey / e * 0.8, z - ez / e * 0.8
		end
		cx, cy, cz = lagX, lagY, lagZ
		local vx, vy, vz = camX - cx, camY - cy, camZ - cz
		faceCamera(fx, fz, vx, vy, vz, pull)
		-- camera ở sau lưng rồng (đang cưỡi) thì vầng mờ và nhỏ lại để thấy đường bay
		local d = max(1, sqrt(vx * vx + vy * vy + vz * vz))
		local behind = clamp01(-(vx * fx + vz * fz) / d * 1.6 - 0.25)
		local close = 1 - smooth(d, 42, 80)
		near = 1 - behind * close * (if o.mine then 1 else 0.7)
	end
	-- Mesh vầng gộp sẵn viền đen. Trong Roblox hễ đặt trong suốt là viền lộ xuyên qua màu, nên vầng luôn đặc
	-- và chỉ thu nhỏ khi camera ở sát sau lưng. Dàn trống thì nâng cao lên khỏi người cưỡi.
	local function haloFade(): number
		return 0
	end
	local function haloScale(): number
		return shown * rich * (1 + 0.30 * burst()) * (0.94 + 0.10 * power) * (1 - 0.38 * (1 - near)) * (1 + 0.012 * sin(2.1 * t))
	end

	local function sunHalo()
		local bind = bindOf(meta, "VfxHaloFire")
		local k = 0.76 * haloScale()
		halo(1, 0, 0, 0, roll)
		local c, s = cos(roll), sin(roll)
		for i = 0, 13 do
			local x, y = bind[i * 3 + 4], bind[i * 3 + 5]
			local r = sqrt(x * x + y * y)
			local ox, oy = x / r, y / r
			local id = i * 2.4 + seed
			-- ngọn lửa liếm ra ngoài, quất ngược chiều quay
			local lick = 0.60 * sin(4.3 * t + id) + 0.40 * sin(7.7 * t + id * 1.7)
			local out = r - 0.25 + (1.0 + 0.8 * power) * (0.5 + 0.5 * lick) + 1.6 * burst()
			local whip = 0.50 * sin(3.6 * t + id * 1.3) + 0.24 * sin(6.9 * t + id) - 0.25 * power
			-- ngọn chĩa xuống thì ngắn lại, để hở ngực và người cưỡi
			local down = smooth(-(ox * s + oy * c), 0.35, 0.95)
			out -= (out - 6.4) * 0.72 * down
			local px, py = ox * out - oy * whip, oy * out + ox * whip
			halo(i + 2, (px * c - py * s) * k, (px * s + py * c) * k, 0.30 * sin(3.7 * t + id) * k, roll + 0.22 * whip)
		end
		skin("halo", "VfxHaloFire", cx, cy, cz, k, 0, dim, dim, dim, 15)
	end
	local function cloudHalo()
		local bind = bindOf(meta, "VfxHaloWind")
		local k = haloScale()
		halo(1, 0, 0, 0, roll)
		local c, s = cos(roll), sin(roll)
		for i = 0, 7 do
			local x, y = bind[i * 3 + 4], bind[i * 3 + 5]
			local id = i * 1.9 + seed
			local breathe = 1 + 0.05 * sin(2.6 * t + id) + 0.05 * power + 0.18 * burst()
			x, y = x * breathe, y * breathe
			-- từng cuộn mây lăn tại chỗ
			halo(i + 2, (x * c - y * s) * k, (x * s + y * c) * k, 0.35 * sin(2.1 * t + id) * k, roll - 0.55 * t * (0.7 + 0.5 * hash(i, 3)) - 0.25 * sin(1.9 * t + id))
		end
		skin("halo", "VfxHaloWind", cx, cy, cz, k, haloFade(), dim, dim, dim, 9)
	end
	local function frostHalo()
		local bind = bindOf(meta, "VfxHaloIce")
		local k = haloScale()
		halo(1, 0, 0, 0, roll)
		local c, s = cos(roll), sin(roll)
		for i = 0, 11 do
			local x, y = bind[i * 3 + 4], bind[i * 3 + 5]
			local id = i * 2.1 + seed
			local r = sqrt(x * x + y * y)
			-- tinh thể nhấp nhô ra vào như đang thở, lan theo vòng
			local out = (r + 0.32 * sin(2.4 * t - i * 1.05) + 0.55 * power + 1.8 * burst()) / r
			x, y = x * out, y * out
			halo(i + 2, (x * c - y * s) * k, (x * s + y * c) * k, 0.22 * sin(1.7 * t + id) * k, roll + 0.07 * sin(2.2 * t + id))
		end
		skin("halo", "VfxHaloIce", cx, cy, cz, k, haloFade(), dim, dim, dim, 13)
	end

	local DX, DY, DZ = table.create(7, 0), table.create(7, 0), table.create(7, 0)
	local function drumRing()
		local bind = bindOf(meta, "VfxDrums")
		local k = 0.84 * haloScale()
		for i = 0, 6 do
			local x, y = bind[i * 3 + 1], bind[i * 3 + 2]
			-- nhịp trống chạy vòng: mỗi trống bị gõ thì giật lùi, rung rồi lắng
			local age = ((beat - i / 7) % 1) * 1.05
			local hit = exp(-6 * age) * sin(min(pi, age * 16))
			local ring = exp(-4.5 * age) * sin(30 * age)
			local id = i * 1.7 + seed
			local out = 1 + 0.03 * sin(1.8 * t + id) + 0.05 * power + 0.10 * hit * (0.5 + power) + 0.16 * burst()
			local turn = 0.14 * sin(0.7 * t) + 0.05 * sin(1.3 * t + i)
			local c, s = cos(turn), sin(turn)
			local px, py = (x * c - y * s) * out * k, (x * s + y * c) * out * k
			local pz = (0.9 * hit * (0.4 + power) + 0.25 * sin(1.5 * t + id)) * k
			halo(i + 1, px, py, pz, turn + 0.10 * ring)
			DX[i + 1], DY[i + 1], DZ[i + 1] = B[i * 12 + 1] - nx * 0.7, B[i * 12 + 2] - ny * 0.7, B[i * 12 + 3] - nz * 0.7
		end
		skin("halo", "VfxDrums", cx, cy + 2 * k, cz, k, haloFade(), dim, dim, dim, 7)
	end

	-- vàng Huyền thoại: vành chim Lạc bay ngược chiều vầng
	local function crown()
		local k = haloScale() * 0.88
		local turn = -0.75 * roll + 0.05 * sin(1.7 * t)
		halo(1, 0, 0, 0.5 * k, turn)
		rigid("crown", "VfxCrown", k, k, k, haloFade(), dim, dim, dim)
	end

	-- dấu chân: rồng đi tới đâu in tới đó
	local function track(dt: number, speed: number, flying: boolean)
		if q.steps == 0 or not body.hasPaws or dt <= 0 then
			return
		end
		for i = 1, 4 do
			local p = body.paws[i]
			local vx, vz = (p[1] - pawX[i]) / dt, (p[3] - pawZ[i]) / dt
			pawX[i], pawZ[i] = p[1], p[3]
			local v = sqrt(vx * vx + vz * vz)
			pawGo[i] += min(v, 60) * dt
			if flying or speed < 2 then
				pawDown[i] = true
				pawGo[i] = i * 1.3
			else
				local down = v < 0.45 * speed + 1
				-- chân chạm đất, hoặc animator trượt chân thì cứ mỗi 6 stud in một dấu
				if ((down and not pawDown[i]) or pawGo[i] > 6.5) and t - pawLast[i] > 0.28 then
					pawLast[i], pawGo[i] = t, 0
					local mark = prints[nextPrint]
					nextPrint = nextPrint % #prints + 1
					local f = body.P[1]
					mark[1], mark[2], mark[3], mark[4], mark[5] = p[1], ground(p[1], p[2], p[3]), p[3], math.atan2(-f[10], -f[12]) + 0.3 * (hash(t, i) - 0.5), t
				end
				pawDown[i] = down
			end
		end
	end
	local function marks(mesh: string, life: number, size: number, flat: boolean)
		for i = 1, q.steps do
			local m = prints[i]
			local age = t - m[5]
			if age < life then
				local s = size * rich * max(0.05, spring(age, 9, 15)) * (1 - smooth(age, life * 0.45, life)) * shown * far
				if s > 0.05 then
					if flat then
						local h = s * (1 + 0.20 * sin(9 * t + i * 2)) * (1 - 0.4 * smooth(age, 0.3, life))
						put(slot("mark", i), mesh, 0, m[1], m[2] + 0.08 + 0.015 * i, m[3], 0, 0, m[4], s, h, s, 0, dim, dim, dim)
					else
						put(slot("mark", i), mesh, 1, m[1], m[2] + 0.3 + 0.9 * age, m[3], 0, 0.25 * sin(4 * t + i), 0, s * (1 + 0.1 * sin(7 * age)), s, s, 0.1, dim, dim, dim)
					end
				end
			end
		end
	end

	local function fire()
		sunHalo()
		if far < 0.03 then
			return
		end
		local wild = 0.45 + 0.75 * power
		local tail = 1.0 + 0.55 * swift
		coilStrand("ribA", "VfxRibbonFire", 1, coil, 1.9 - 0.7 * swift, 0.13, tail, 0.75, wild, 0.92 + 0.28 * power, 0)
		if q.strands > 1 then
			coilStrand("ribB", "VfxRibbonFire", -1, coil * 0.83 + 2.4, 2.2 - 0.8 * swift, 0.16, tail - 0.04, 1.05, wild, 0.82 + 0.26 * power, 0)
		end
		if q.second then
			coilStrand("ribC", "VfxRibbonFire", 1, coil * 1.15 + 4.4, 2.6 - swift, 0.30, tail - 0.02, 1.5, wild, 0.72 + 0.24 * power, 0)
		end
		-- lưỡi lửa bong khỏi lưng, tự bay theo cung riêng
		for i = 0, q.bits - 1 do
			local life = 0.85 + 0.35 * hash(i, seed + 2)
			local p = t / life + i / max(1, q.bits)
			local cyc = floor(p)
			local a = p - cyc
			local id = i * 5.1 + cyc * 3.9 + seed
			local u = 0.36 + 0.60 * hash(id, 1)
			local x, y, z, rx, ry, rz, ux, uy, uz, fx, fy, fz, rad = at(body, u)
			local ang = pi * (0.18 + 0.64 * hash(id, 2))
			local c, v = cos(ang), sin(ang)
			local dx, dy, dz = rx * c + ux * v, ry * c + uy * v, rz * c + uz * v
			for k = 0, 3 do
				local g = max(0, a - 0.11 * k)
				local r = rad * 0.7 + 3.4 * g * (0.7 + 0.6 * power)
				local drift = (2.2 + 9 * swift) * g * g
				local sway = 0.35 * sin(9 * t - 1.3 * k + id) * g
				PX[k + 1], PY[k + 1], PZ[k + 1] = x + dx * r - fx * drift + rx * sway, y + dy * r - fy * drift + 2.6 * g * g, z + dz * r - fz * drift + rz * sway
				NX[k + 1], NY[k + 1], NZ[k + 1] = fx, fy, fz
			end
			strandBones(4)
			local size = (0.42 + 0.35 * hash(id, 5)) * rich * sin(pi * a) ^ 0.7 * shown * far
			if size > 0.05 then
				skin(slot("lick", i), "VfxLick", PX[2], PY[2], PZ[2], size, 0, dim, dim, dim, 4)
			end
		end
		marks("VfxPawFire", 2.6, 1.45, true)
	end

	local function wind()
		cloudHalo()
		if far < 0.03 then
			return
		end
		local extra = 5 + 26 * swift + 5 * power
		silk("silkA", "VfxSilk", 1, 0.9, 0.14, extra, 0.9 + 0.5 * power, seed, 1.05 * rich, 0, 18)
		if q.strands > 1 then -- dải lụa quấn quanh thân
			coilStrand("silkC", "VfxSilk", -1, coil * 0.9, 2.0 - 0.8 * swift, 0.18, 1.0 + 0.5 * swift, 1.0, 0.5 + 0.6 * power, 0.95 + 0.2 * power, 0)
		end
		if q.second then
			silk("silkB", "VfxSilk", -1, 0.5, 0.16, extra * 0.85, 1.0 + 0.5 * power, seed + 2.6, 0.95 * rich, 0, 18)
		end
		-- vòng mây trôi dọc thân về đuôi
		local first = min(0.72, body.seat + 0.10)
		for i = 0, q.hoops - 1 do
			local p = roll * 0.55 + i / q.hoops + 0.05 * swift
			local a = p - floor(p)
			local u = first + (1.0 - first) * a
			local x, y, z, _, _, _, ux, uy, uz, fx, fy, fz, rad = at(body, u)
			local s = (rad + 1.05 + 0.5 * power + 1.2 * burst()) / 3.0 * smooth(a, 0, 0.16) * (1 - smooth(a, 0.80, 1)) * shown * far * (0.7 + 0.3 * near)
			if s > 0.06 then
				-- nghiêng lảo đảo như vòng đang quay
				local w1, w2 = 0.36 * sin(2.3 * t + i * 2.1), 0.30 * cos(1.9 * t + i * 1.4)
				local gx, gy, gz = fx + ux * w1 - uz * w2, fy + uy * w1, fz + uz * w1 + ux * w2
				local n = max(1e-4, sqrt(gx * gx + gy * gy + gz * gz))
				aimBone(1, x, y, z, gx / n, gy / n, gz / n, ux, uy, uz)
				local c, v = cos(2.0 * roll * 1.6 + i * 2), sin(2.0 * roll * 1.6 + i * 2)
				for row = 4, 10, 3 do
					local r1, u1 = B[row], B[row + 1]
					B[row], B[row + 1] = r1 * c + u1 * v, u1 * c - r1 * v
				end
				rigid(slot("hoop", i), "VfxCloudHoop", s, s, s, 0, dim, dim, dim)
			end
		end
		-- lá tre xoáy quanh thân: 10 lá trong 1 mesh
		if o.quality ~= "Light" then
			local mx, my, mz = 0, 0, 0
			for i = 0, 9 do
				local sp = 0.9 + 0.5 * hash(i, seed)
				local a = tau * i / 10 + 1.9 * roll * sp + i
				local p = 0.06 * t * sp + hash(i, seed + 4)
				-- lượn đi rồi lượn về dọc thân nên không bao giờ phải nhảy chỗ
				local u = lerp(body.seat + 0.12, 1.0 + 0.4 * swift, 0.5 - 0.5 * cos(tau * p))
				local x, y, z, rx, ry, rz, ux, uy, uz, fx, fy, fz, rad = at(body, u)
				local r = (rad + 1.8 + 1.1 * hash(i, 7) + 0.6 * sin(2.2 * t + i * 2) + 2 * burst())
				local c, v = cos(a), sin(a)
				local px, py, pz = x + (rx * c + ux * v) * r, y + (ry * c + uy * v) * r, z + (rz * c + uz * v) * r
				local gx, gy, gz = -rx * v + ux * c - fx * 0.5, -ry * v + uy * c - fy * 0.5, -rz * v + uz * c - fz * 0.5
				local tum = 3.1 * t * sp + i
				aimBone(i + 1, px, py, pz, gx, gy, gz, rx * cos(tum) + fx * sin(tum), ry * cos(tum) + fy * sin(tum) + 0.2, rz * cos(tum) + fz * sin(tum))
				mx += px / 10
				my += py / 10
				mz += pz / 10
			end
			skin("leaves", "VfxLeaves", mx, my, mz, max(0.05, 1.05 * rich * shown * far * (0.35 + 0.65 * near)), 0, dim, dim, dim, 10)
		end
		marks("VfxCloud", 0.8, 0.55, false)
	end

	local function ice()
		frostHalo()
		if far < 0.03 then
			return
		end
		-- dải băng răng cưa uốn quanh thân
		coilStrand("ribA", "VfxRibbonIce", 1, coil * 0.8, 1.35 - 0.4 * swift, 0.15, 1.0 + 0.45 * swift, 0.95, 0.35 + 0.5 * power, 1.1 + 0.2 * power, 0)
		if q.second then
			coilStrand("ribB", "VfxRibbonIce", -1, coil * 0.7 + 2.6, 1.9 - 0.6 * swift, 0.26, 1.0 + 0.4 * swift, 1.4, 0.35 + 0.5 * power, 0.85 + 0.2 * power, 0)
		end
		-- phiến tinh thể xoè như đuôi công quanh vai, khi phun hơi thì chĩa tới, khi bay nhanh thì xuôi về sau
		if o.quality ~= "Light" then
			local x, y, z, rx, ry, rz, ux, uy, uz, fx, fy, fz, rad = at(body, max(0.12, body.seat - 0.06))
			local aim = (power - 0.45) * 1.5
			for set = 1, if q.second then 2 else 1 do
				local dir = if set == 1 then 1 else -0.75
				local mx, my, mz = 0, 0, 0
				for i = 0, 7 do
					local a = tau * i / 8 + dir * 1.3 * roll + set
					local r = rad + (if set == 1 then 3.6 else 5.3) + 0.45 * sin(2.6 * t + i * 1.7) + 0.9 * power + 2.4 * burst()
					local c, v = cos(a), sin(a) * 0.86 + 0.12
					local slide = (if set == 1 then -0.4 else -3.0) + 0.8 * sin(1.6 * t + i) - 3.2 * swift
					local px, py, pz = x + (rx * c + ux * v) * r + fx * slide, y + (ry * c + uy * v) * r + fy * slide + 0.4, z + (rz * c + uz * v) * r + fz * slide
					-- mũi lưỡi: toả ra ngoài, ngả dần theo hướng bay/hơi thở
					local ox, oy, oz = rx * c + ux * v, ry * c + uy * v, rz * c + uz * v
					local lean = aim * (1 - swift) - 1.4 * swift
					aimBone(i + 1, px, py, pz, ox + fx * lean, oy + fy * lean, oz + fz * lean, fx + ox * 0.2, fy + 0.1, fz + oz * 0.2)
					local o1 = i * 12
					local tw = 1.1 * sin(1.9 * t + i * 2.2)
					local ct, st = cos(tw), sin(tw)
					for row = 4, 10, 3 do
						local r1, u1 = B[o1 + row], B[o1 + row + 1]
						B[o1 + row], B[o1 + row + 1] = r1 * ct + u1 * st, u1 * ct - r1 * st
					end
					mx += px / 8
					my += py / 8
					mz += pz / 8
				end
				skin(slot("blade", set), "VfxBlades", mx, my, mz, max(0.05, (if set == 1 then 1.0 else 0.75) * rich * shown * far), 0, dim, dim, dim, 8)
			end
		end
		-- sương mây lăn khỏi bụng, trôi thấp về đuôi
		for j = 0, if o.quality == "High" then 1 elseif o.quality == "Medium" then 0 else -1 do
			local side = if j == 0 then 1 else -1
			local slide = 0.10 * sin(0.9 * t + j * 2)
			for i = 1, 14 do
				local s = (i - 1) / 13
				local u = 0.26 + 0.02 * j + slide + (0.78 + 0.4 * swift) * s
				local x, y, z, rx, ry, rz, ux, uy, uz, _, _, _, rad = at(body, u)
				local out = side * (rad * 0.85 + 0.5 + 0.5 * sin(2.1 * phase - 6 * s + j * 2) + 1.2 * s + 1.5 * burst())
				local drop = -rad * 0.95 - 0.45 + 0.30 * sin(2.9 * phase - 8 * s + j)
				PX[i], PY[i], PZ[i] = x + rx * out + ux * drop, y + ry * out + uy * drop, z + rz * out + uz * drop
				local tw = 0.5 + 0.3 * sin(1.7 * phase - 5 * s)
				NX[i], NY[i], NZ[i] = (rx * cos(tw)) * side + ux * sin(tw), ry * cos(tw) * side + uy * sin(tw), rz * cos(tw) * side + uz * sin(tw)
			end
			strandBones(14)
			skin(slot("mist", j), "VfxMistRoll", PX[7], PY[7], PZ[7], max(0.03, (0.72 + 0.25 * power) * shown * far * (0.35 + 0.65 * near)), 0, dim, dim, dim, 14)
		end
		marks("VfxFrostFlower", 2.8, 1.0, true)
	end

	local function storm()
		drumRing()
		if far < 0.03 then
			return
		end
		-- hồ quang nhảy giữa hai trống kề nhau, chạy theo nhịp gõ
		for j = 0, q.bolts - 1 do
			local p = beat + j / q.bolts
			local cyc = floor(p * 7)
			local a = p * 7 - cyc
			local k = cyc % 7 + 1
			if k < 7 then
				local size = (0.62 + 0.5 * power) * sin(pi * a) ^ 1.5 * (0.5 + 0.5 * near)
				bolt(slot("arc", j), DX[k], DY[k], DZ[k], DX[k + 1], DY[k + 1], DZ[k + 1], 1.1 * sin(k * 2 + j), 0.45, j + k * 3, size)
			end
		end
		-- tia sét nhỏ bò dọc sống lưng từ đuôi lên vai
		for j = 0, q.crawl - 1 do
			local p = crawl + j / q.crawl
			local cyc = floor(p)
			local a = p - cyc
			local id = cyc * 3.7 + j * 9.1 + seed
			local clock = t / 0.10 + j
			local epoch = floor(clock)
			local f = clock - epoch
			f = f * f * (3 - 2 * f)
			local u0 = 1.0 - (0.98 - body.seat - 0.08) * a - 0.04
			local side = if hash(id, 1) > 0.5 then 1 else -1
			for i = 1, 10 do
				local s = (i - 1) / 9
				local u = min(1, u0 + 0.20 * s)
				local x, y, z, rx, ry, rz, ux, uy, uz, _, _, _, rad = at(body, u)
				local zig = (if i % 2 == 0 then 1 else -1) * (0.25 + 0.45 * lerp(hash(i + j * 13, epoch), hash(i + j * 13, epoch + 1), f)) * min(1, 6 * s, 6 * (1 - s))
				local ang = pi / 2 + side * (0.55 + 0.7 * hash(id, 2)) + zig * 0.6
				local c, v = cos(ang), sin(ang)
				local r = rad + 0.55 + 0.45 * abs(zig)
				PX[i], PY[i], PZ[i] = x + (rx * c + ux * v) * r, y + (ry * c + uy * v) * r, z + (rz * c + uz * v) * r
				NX[i], NY[i], NZ[i] = rx * c + ux * v, ry * c + uy * v, rz * c + uz * v
			end
			strandBones(10)
			local size = (1.45 + 0.55 * power) * sin(pi * a) * shown * far
			if size > 0.06 then
				skin(slot("crawl", j), "VfxBolt", PX[5], PY[5], PZ[5], size, 0, dim, dim, dim, 10)
			end
		end
		if q.strands > 1 then
			coilStrand("ribA", "VfxRibbonStorm", 1, coil, 1.8 - 0.6 * swift, 0.17, 1.0 + 0.5 * swift, 0.95, 0.4 + 0.6 * power, 1.0 + 0.25 * power, 0)
		end
		if q.second then
			coilStrand("ribB", "VfxRibbonStorm", -1, coil * 0.9 + 2.2, 2.3 - 0.8 * swift, 0.24, 1.0 + 0.45 * swift, 1.35, 0.4 + 0.6 * power, 0.80 + 0.25 * power, 0)
		end
		if q.second then -- hai quả cầu điện bay quanh hông
			for j = 0, 1 do
				local u = 0.62 + 0.24 * sin(0.7 * t + j * pi)
				local x, y, z, rx, ry, rz, ux, uy, uz, _, _, _, rad = at(body, u)
				local a = (if j == 0 then 1 else -1) * 2.0 * roll + j * pi
				local r = rad + 1.5 + 0.4 * sin(3 * t + j)
				local s = (0.75 + 0.25 * sin(6 * t + j * 2) + 0.4 * power) * shown * far * (0.3 + 0.7 * near)
				put(slot("orb", j), "VfxOrb", 0, x + (rx * cos(a) + ux * sin(a)) * r, y + (ry * cos(a) + uy * sin(a)) * r, z + (rz * cos(a) + uz * sin(a)) * r, sin(2 * t + j), cos(1.7 * t), 5 * t, s, s, s, 0, dim, dim, dim)
			end
		end
	end

	local self = {}
	function self.step(dt: number, info: Info, camX: number, camY: number, camZ: number, draw: Draw): number
		dt = min(dt, 0.1)
		t += dt
		put, skin, rigid = draw.put, draw.skin, draw.rigid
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
		coil += dt * (1.5 + 1.8 * power + 1.4 * swift)
		roll += dt * (0.24 + 0.40 * power) * (1 + 2.5 * burst())
		beat += dt * (0.22 + 0.20 * power)
		crawl += dt / (1.15 - 0.35 * power)
		far = 1 - smooth(info.distance, 108, 122)
		local gone = 1 - smooth(info.distance, 235, 250)
		if shown < 0.02 or gone < 0.02 then
			placed = false
			return 0
		end
		local keep = shown
		shown *= gone
		AuraChoreo.observe(body, dt, info.speed)
		track(dt, info.speed, info.flying)
		if element == "Storm" then
			placeHalo(camX, camY, camZ, dt, 0.2, 2.3 + 4 * (1 - near), max(0.08, body.seat - 0.05), 0.36)
			storm()
		else
			placeHalo(camX, camY, camZ, dt, 3.4, 1.0, -1, 0.30)
			if element == "Wind" then
				wind()
			elseif element == "Ice" then
				ice()
			else
				fire()
			end
		end
		if legendary and q.crown then
			crown()
		end
		if mythic and far > 0.03 then
			silk("myth", "VfxRibbonMyth", if element == "Wind" then 1 else -1, 2.2, 0.34, 7 + 22 * swift, 1.4 + 0.5 * power, seed + 5, 0.8, 0, 18)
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
	return self
end

----------------------------------------------------------------- vệt bay cho rồng đang chở người
-- Hai dải mọc từ hông, dài dần theo tốc độ; đứng yên thì thu hết vào thân.
export type Trail = { step: (dt: number, info: Info, draw: Draw) -> number, show: (on: boolean) -> (), pulse: () -> () }
function AuraChoreo.newTrail(element: string, body: Body, o: Opts): Trail
	local mesh = AuraChoreo.TRAIL[element] or AuraChoreo.TRAIL.Fire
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
		local small = min(1, body.length / 26) -- rồng Thiếu niên ngắn hơn thì vệt cũng gọn hơn
		local reach = (10 + 30 * amount) * (0.55 + 0.45 * small) * (1 + 0.3 * exp(-3 * (t - kick)))
		for lane = 1, lanes do
			local side = if lane == 1 then 1 elseif lane == 2 then -1 else 0
			local u1 = 1 + (if side == 0 then 1.15 else 1) * reach / body.length
			for i = 1, 18 do
				local s = (i - 1) / 17
				local u = 0.52 + (u1 - 0.52) * s
				local x, y, z, rx, ry, rz, ux, uy, uz, _, _, _, rad = at(body, u)
				local grow = smooth(s, 0, 0.2)
				local a = 5.2 * phase - 9 * s + lane * 2.1
				local out = side * (rad + 0.5 + 1.5 * s) * grow + (0.25 + 0.9 * s) * small * sin(a)
				local up = (if side == 0 then rad + 0.5 else 0.2) * grow + (0.2 + 0.7 * s) * small * cos(0.8 * a + lane)
				PX[i], PY[i], PZ[i] = x + rx * out + ux * up, y + ry * out + uy * up, z + rz * out + uz * up
				local tw = 0.6 * sin(0.6 * a) + (if side == 0 then 1.2 else 0.3)
				local c, v = cos(tw) * (if side < 0 then -1 else 1), sin(tw)
				NX[i], NY[i], NZ[i] = rx * c + ux * v, ry * c + uy * v, rz * c + uz * v
			end
			strandBones(18)
			draw.skin(slot("trail", lane), mesh, PX[9], PY[9], PZ[9], (if side == 0 then 0.8 else 0.65) * (0.6 + 0.5 * small) * size, 0.12, dim, dim, dim, 18)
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

AuraChoreo.HALO = HALO
return AuraChoreo
