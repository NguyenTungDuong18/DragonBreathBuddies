--!strict
--!native
--!optimize 2
-- MomentChoreo: biên đạo thuần toán của các khoảnh khắc ngắn: lên rồng, trứng nở, tiến hóa. KHÔNG dùng API Roblox.
-- Mỗi hàm nhận t (giây) và vẽ một khung bằng put/skin/rigid; toạ độ tương đối với gốc của hiệu ứng.
-- Mesh trắng (VfxHoop, VfxRays, VfxPillar, VfxChip, VfxShade) được nhuộm theo hệ hoặc độ hiếm.
local AuraChoreo = require(script.Parent.AuraChoreo)
local Choreo = require(script.Parent.Choreo)

local MomentChoreo = {}

local pi, tau = math.pi, math.pi * 2
local sin, cos, floor, min, max, exp, sqrt = math.sin, math.cos, math.floor, math.min, math.max, math.exp, math.sqrt
local hash, smooth, span, spring, outCubic, slot = Choreo.hash, Choreo.smooth, Choreo.span, Choreo.spring, Choreo.outCubic, Choreo.slot
local aimBone, strandBones, B = Choreo.aimBone, AuraChoreo.strandBones, Choreo.bones
local PX, PY, PZ, NX, NY, NZ = table.unpack(AuraChoreo.points)

type RGB = { number }
export type Draw = AuraChoreo.Draw
export type Frame = { quality: string, reduced: boolean, element: string, seed: number, yaw: number, scale: number }

local TINT: { [string]: { RGB } } = { -- lõi, sáng, vừa
	Fire = { { 1, 0.95, 0.72 }, { 1, 0.76, 0.24 }, { 1, 0.48, 0.18 } },
	Wind = { { 0.96, 1, 0.98 }, { 0.66, 0.96, 0.86 }, { 0.31, 0.85, 0.72 } },
	Ice = { { 0.97, 1, 1 }, { 0.75, 0.94, 1 }, { 0.44, 0.78, 0.95 } },
	Storm = { { 1, 0.98, 0.84 }, { 1, 0.89, 0.36 }, { 0.56, 0.42, 0.91 } },
}
local RARITY: { [string]: RGB } = {
	Common = { 1, 0.98, 0.92 }, Rare = { 0.36, 0.72, 1 }, Epic = { 0.74, 0.48, 1 }, Legendary = { 1, 0.78, 0.22 }, Mythic = { 1, 0.55, 0.75 },
}
local RAINBOW: { RGB } = { { 1, 0.48, 0.42 }, { 1, 0.78, 0.30 }, { 0.52, 0.90, 0.50 }, { 0.36, 0.78, 1 }, { 0.72, 0.52, 1 } }
MomentChoreo.RARITY = RARITY
local RANK: { [string]: number } = { Common = 1, Rare = 2, Epic = 3, Legendary = 4, Mythic = 5 }

-- màu độ hiếm; Thần thoại trôi chậm qua năm màu (1 vòng 2,5 giây, không chớp)
local function rarityTint(rarity: string, t: number): (number, number, number)
	if rarity == "Mythic" then
		local v = (t * 2) % 5
		local i = floor(v)
		local f = smooth(v - i, 0, 1)
		local p, q = RAINBOW[i + 1], RAINBOW[(i + 1) % 5 + 1]
		return p[1] + (q[1] - p[1]) * f, p[2] + (q[2] - p[2]) * f, p[3] + (q[3] - p[3]) * f
	end
	local c = RARITY[rarity] or RARITY.Common
	return c[1], c[2], c[3]
end

local function amount(o: Frame, high: number, medium: number, light: number): number
	return if o.quality == "High" then high elseif o.quality == "Medium" then medium else light
end

----------------------------------------------------------------- khối dựng chung
-- vòng sáng nằm ngang
local function hoop(d: Draw, name: string, y: number, radius: number, thick: number, fade: number, c: RGB)
	if radius > 0.05 and fade < 0.97 then
		d.put(name, "VfxHoop", 0, 0, y, 0, 0, 0, 0, radius, max(0.2, thick), radius, max(0, fade), c[1], c[2], c[3])
	end
end
-- vòng sáng vuông góc với hướng (fx, fy, fz)
local function ringAlong(d: Draw, name: string, x: number, y: number, z: number, fx: number, fy: number, fz: number, radius: number, thick: number, fade: number, c: RGB)
	if radius > 0.05 and fade < 0.97 then
		local px, pz = -fz, fx -- vuông góc với hướng
		if px * px + pz * pz < 1e-4 then
			px = 1
		end
		aimBone(1, x, y, z, px, 0, pz, fx, fy, fz)
		d.rigid(name, "VfxHoop", radius, thick, radius, max(0, fade), c[1], c[2], c[3])
	end
end
-- mây chạm đình: bật ra thành vòng, nảy, rồi xẹp
local DUST: { [string]: RGB } = { Fire = { 1, 0.86, 0.66 }, Wind = { 0.80, 1, 0.93 }, Ice = { 0.84, 0.95, 1 }, Storm = { 0.90, 0.84, 1 } }
local function clouds(d: Draw, o: Frame, t: number, start: number, n: number, r0: number, r1: number, size: number, life: number)
	local dust = DUST[o.element] or DUST.Fire
	for i = 1, n do
		local s0 = start + 0.06 * hash(i, o.seed)
		local u = span(t, s0, s0 + life * (0.85 + 0.3 * hash(i, 3)))
		if u > 0 and u < 1 then
			local a = tau * i / n + 0.7 * outCubic(u) + hash(i, o.seed + 2)
			local r = r0 + (r1 * (0.8 + 0.4 * hash(i, 2)) - r0) * outCubic(u)
			local s = size * (0.7 + 0.6 * hash(i, 5)) * min(1.15, spring(t - s0, 13, 17)) * (1 - u ^ 3)
			local sq = 0.14 * sin(15 * u + i)
			if s > 0.03 then
				d.put(slot("cloud", i), "VfxDust", 1, cos(a) * r, size * (0.5 + 1.5 * u * u), -sin(a) * r, 0, 0.2 * sin(8 * u + i), 0, s * (1 + sq), s * (1 - sq), s, 0, dust[1], dust[2], dust[3])
			end
		end
	end
end
-- Cỡ chỉ có vài bậc thưa (20%): mỗi cỡ mới bắt Roblox dựng thêm một bản mesh, nên hiệu ứng mới không phóng to mượt từng khung
local COARSE = math.log(1.2)
local function coarse(x: number): number
	return exp(floor(math.log(max(x, 0.03)) / COARSE + 0.5) * COARSE)
end
-- Rất thưa (x1,5): cho mảnh có viền mực (không được làm mờ nên không thể hiện dần bằng độ trong)
local CHUNK = math.log(1.5)
local function chunk(x: number): number
	return exp(floor(math.log(max(x, 0.03)) / CHUNK + 0.5) * CHUNK)
end
-- chùm sáng mềm: ba lớp rộng dần chồng nhau với ba độ trong, rìa tan dần. fade 0 = đậm nhất, 1 = tắt hẳn
local BEAM: { { mesh: string, tr: number } } = { { mesh = "VfxBeamA", tr = 0.42 }, { mesh = "VfxBeamB", tr = 0.72 }, { mesh = "VfxBeamC", tr = 0.92 } }
local function beams(d: Draw, name: string, y: number, size: number, spin: number, fade: number, c: RGB, layers: number)
	if size > 0.05 and fade < 0.97 then
		size = coarse(size)
		for i = 1, layers do
			local layer = BEAM[i]
			local whiten = if i == 1 then 0.55 elseif i == 2 then 0.2 else 0
			d.put(slot(name, i), layer.mesh, 0, 0, y, 0, 0.25 * sin(spin * 0.7), 0.2 * cos(spin * 0.5), spin * (1 + 0.15 * i), size, size, size, layer.tr + (1 - layer.tr) * fade,
				c[1] + (1 - c[1]) * whiten, c[2] + (1 - c[2]) * whiten, c[3] + (1 - c[3]) * whiten)
		end
	end
end
-- khói mềm bốc lên từ chỗ nổ: mỗi đám giữ nguyên cỡ, chỉ trôi, quay và mờ dần
local function smoke(d: Draw, o: Frame, t: number, start: number, n: number, r0: number, r1: number, size: number, life: number)
	local dust = DUST[o.element] or DUST.Fire
	for i = 1, n do
		local s0 = start + 0.07 * hash(i, o.seed + 4)
		local u = span(t, s0, s0 + life * (0.8 + 0.4 * hash(i, 11)))
		if u > 0 and u < 1 then
			local a = tau * i / n + hash(i, o.seed + 6) + 0.5 * u
			local r = r0 + (r1 * (0.7 + 0.5 * hash(i, 12)) - r0) * outCubic(u)
			local s = coarse(size * (0.6 + 0.8 * hash(i, 13)))
			local fade = 1 - (0.62 * smooth(u, 0, 0.18)) * (1 - smooth(u, 0.45, 1))
			d.put(slot("smoke", i), "VfxSmoke", 0, cos(a) * r, 0.5 * s + (1.6 + 2.2 * hash(i, 14)) * u, -sin(a) * r, 0.3 * sin(u * 3 + i), 2 * u + i, 0.2 * cos(u * 2 + i), s, s * 0.8, s, fade, dust[1], dust[2], dust[3])
		end
	end
end
-- Mặt trống Đông Sơn kiểu Ngọc Lũ mở dần từng vành như khắc bằng ánh sáng: nền sẫm mờ, rồi sao giữa, vòng chấm tiếp tuyến,
-- chim Lạc, hươu, răng cưa ngoài. Cỡ cố định (không phóng to từng khung), chỉ mờ hiện, xoay ngược chiều nhau.
local DRUM_RINGS: { { mesh: string, y: number } } = { { mesh = "VfxDrumCore", y = 0.26 }, { mesh = "VfxDrumDots", y = 0.23 }, { mesh = "VfxDrumLac", y = 0.21 }, { mesh = "VfxDrumDeer", y = 0.19 }, { mesh = "VfxDrumRim", y = 0.17 } }
local function drum(d: Draw, t: number, start: number, scale: number, hold: number, full: boolean)
	local q = t - start
	if q <= 0 or q > hold + 0.5 then
		return
	end
	local fade = smooth(q, hold, hold + 0.5)
	local s = coarse(scale)
	d.put("base", "VfxDrumBase", 0, 0, 0.1, 0, 0, 0, 0, s, 1, s, 1 - (1 - fade) * 0.58 * smooth(q, 0, 0.22), 1, 1, 1)
	local count = 0
	for i, ring in DRUM_RINGS do
		if full or i == 1 or i == 5 then
			count += 1
			local delay = 0.10 * count
			local open = smooth(q, delay, delay + 0.2)
			local turn = (if i % 2 == 0 then 1 else -1) * (0.12 * q + 0.35 * (1 - exp(-4 * q))) * (1 - 0.12 * i)
			d.put(slot("ring", i), ring.mesh, 0, 0, ring.y, 0, 0, 0, turn, s, 1, s, 1 - open * (1 - fade), 1, 1, 1)
		end
	end
end
-- cú nổ theo hệ, toả tròn trên mặt đất
local function shock(d: Draw, o: Frame, t: number, start: number, k: number)
	local q = t - start
	if q <= 0 or q > 1.1 then
		return
	end
	local e = o.element
	if e == "Ice" then
		local h = spring(q, 13, 19) * (1 - smooth(q, 0.55, 1.05))
		local w = k * (0.45 + 0.35 * outCubic(span(q, 0, 0.25)))
		if h > 0.03 then
			d.put("spikes", "VfxSpikes", 0, 0, 0, 0, 0, 0, o.seed + 0.1 * q, w, max(0.05, w * 1.15 * h), w, 0, 1, 1, 1)
		end
	elseif e == "Storm" then
		local n = amount(o, 6, 4, 3)
		local grow, gone = outCubic(span(q, 0, 0.16)), smooth(q, 0.35, 0.7)
		if gone < 0.95 then
			for i = 1, n do
				local a = tau * i / n + o.seed
				local clock = q / 0.09 + i * 0.4
				local epoch = floor(clock)
				local f = smooth(clock - epoch, 0, 1)
				local r0, r1 = (2 + 9 * gone) * k, (2 + 11 * grow) * k
				for b = 1, 10 do
					local s = (b - 1) / 9
					local r = r1 + (r0 - r1) * s
					local zig = (hash(b + i * 13, epoch) * (1 - f) + hash(b + i * 13, epoch + 1) * f - 0.5) * 2.6 * k * min(1, 5 * s + 0.1, 5 * (1 - s))
					PX[b], PY[b], PZ[b] = cos(a) * r - sin(a) * zig, 0.5 * k + 0.5 * math.abs(zig), -sin(a) * r - cos(a) * zig
					NX[b], NY[b], NZ[b] = 0, 1, 0
				end
				strandBones(10)
				d.skin(slot("bolt", i), "VfxBolt", PX[5], PY[5], PZ[5], 1.8 * k * (1 - gone), 0, 1, 1, 1, 10)
			end
		end
	elseif e == "Wind" then
		for i = 1, amount(o, 2, 2, 1) do
			local u = span(q, 0.08 * (i - 1), 0.9 + 0.1 * i)
			if u > 0 and u < 1 then
				-- luồng gió mềm, trong: dải loe xoắn nhẹ không viền, nở rộng và tan dần (cỡ chỉ ~12 bậc nhờ Moment)
				local s = (k / 0.4) * (1.4 + 5.2 * outCubic(u))
				local fade = 1 - 0.5 * smooth(u, 0, 0.15) * (1 - smooth(u, 0.35, 1))
				d.put(slot("gale", i), "VfxWindBand", 0, 0, k * (0.2 + (0.6 + 1.2 * (i - 1)) * u), 0, 0, 0, (if i == 1 then 3 else -2.4) * outCubic(u), s, (k / 0.4) * (1.6 + 0.8 * i), s, fade, 1, 1, 1)
			end
		end
	else
		local n = amount(o, 9, 7, 5)
		for i = 1, n do
			local a0 = tau * i / n + o.seed
			local go, up = 13 + 6 * hash(i, 2), 13 + 9 * hash(i, 3)
			local life = 0.55 + 0.2 * hash(i, 4)
			if q < life then
				for b = 1, 4 do
					local g = max(0, q - 0.05 * (b - 1))
					local a = a0 + 1.4 * g
					local r = (1.5 + go * g * (1 - 0.35 * g)) * k
					PX[b], PY[b], PZ[b] = cos(a) * r, (0.3 + up * g - 27 * g * g) * k, -sin(a) * r
					NX[b], NY[b], NZ[b] = sin(a), 0, cos(a)
				end
				strandBones(4)
				d.skin(slot("lick", i), "VfxLick", PX[2], PY[2], PZ[2], max(0.04, 0.95 * k * sin(pi * min(1, q / life)) ^ 0.6), 0, 1, 1, 1, 4)
			end
		end
	end
end
-- mảnh nhỏ của hệ bắn lên theo cung rồi rơi, xoay liên tục
local function bits(d: Draw, o: Frame, t: number, start: number, n: number, y0: number, go: number, up: number, size: number, life: number)
	local mesh = if o.element == "Fire" then "VfxPetal" elseif o.element == "Ice" then "VfxFlake" elseif o.element == "Storm" then "VfxOrb" else "VfxPetal"
	local big = if o.element == "Storm" then 0.8 elseif o.element == "Ice" then 0.9 else 1.5
	for i = 1, n do
		local q = t - start - 0.05 * hash(i, 8)
		local l = life * (0.75 + 0.5 * hash(i, 9))
		if q > 0 and q < l then
			local a = tau * i / n + 2 * hash(i, o.seed) + 1.6 * q
			local r = go * (0.5 + hash(i, 5)) * (1 - exp(-3 * q)) / 1.6
			local s = size * big * (0.7 + 0.6 * hash(i, 6)) * min(1, q * 14) * (1 - smooth(q, l * 0.6, l))
			local v = up * (0.6 + 0.6 * hash(i, 7))
			if s > 0.03 then
				d.put(slot("bit", i), mesh, 0, cos(a) * r, y0 + v * q - 9 * q * q * (v / 9), -sin(a) * r, 4 * q + i, 3 * q + 2 * i, 5 * q, s, s, s, 0, 1, 1, 1)
			end
		end
	end
end
-- tia sáng toả từ tâm (không phải màn chớp: lớn dần rồi thu lại)
local function rays(d: Draw, name: string, y: number, size: number, spin: number, fade: number, r: number, g: number, b: number)
	if size > 0.05 and fade < 0.97 then
		d.put(name, "VfxRays", 0, 0, y, 0, 0.3 * sin(spin), 0.3 * cos(1.3 * spin), spin, size, size, size, fade, r, g, b)
	end
end

----------------------------------------------------------------- 1. Lên rồng
MomentChoreo.MOUNT = { YouthHop = 0.65, YouthSit = 0.6, AdultLeap = 1.15, AdultLand = 1.5, AdultRoar = 1.35, Dismount = 0.65 } :: { [string]: number }
local MOUNT_KICK: { [string]: number } = { AdultLeap = 0.25, AdultLand = 0.6, AdultRoar = 0.45 }
MomentChoreo.MOUNT_KICK = MOUNT_KICK

function MomentChoreo.mount(kind: string, t: number, o: Frame, d: Draw)
	local c = TINT[o.element] or TINT.Fire
	local s = o.scale
	if kind == "YouthHop" then -- nhẹ và nghịch: hai vòng nhỏ, mây con nảy, hoa bay
		for i = 0, 1 do
			local u = span(t, 0.07 * i, 0.42 + 0.07 * i)
			hoop(d, slot("hoop", i), 0.15 + 0.5 * i * u, s * (0.4 + 2.6 * outCubic(u)), 2.5, if u <= 0 then 1 else u * u, c[2 + i])
		end
		clouds(d, o, t, 0, amount(o, 4, 3, 2), 0.6 * s, 2.6 * s, 0.34 * s, 0.5)
		bits(d, o, t, 0.03, amount(o, 5, 3, 2), 0.4, 3.2 * s, 7 * s, 0.42 * s, 0.55)
	elseif kind == "YouthSit" then -- ngồi phịch: vòng sáng nhún, vài bông văng lên
		local u = span(t, 0, 0.45)
		hoop(d, "hoop0", 0.1 - 0.4 * sin(pi * u), s * (0.6 + 1.9 * spring(t, 9, 14)), 2.5, smooth(u, 0.35, 1), c[2])
		bits(d, o, t, 0, amount(o, 6, 4, 2), 0.3, 4.0 * s, 7 * s, 0.55 * s, 0.6)
	elseif kind == "AdultLeap" then -- dậm chân bật lên: đất nứt, vòng trống, cột gió hút theo người
		drum(d, t, 0, 0.42 * s, 0.45, false)
		clouds(d, o, t, 0.02, amount(o, 6, 4, 2), 1.5 * s, 7.5 * s, 0.75 * s, 0.75)
		shock(d, o, t, 0, 0.55 * s)
		for i = 0, 1 do -- hai vòng lao lên theo cú nhảy
			local u = span(t, 0.05 + 0.10 * i, 0.55 + 0.10 * i)
			hoop(d, slot("hoop", i), (1 + 13 * outCubic(u)) * s, s * (2.3 - 1.5 * u), 5, if u <= 0 then 1 else smooth(u, 0.45, 1), c[1 + i])
		end
		for i = 1, 3 do
			local a = tau * i / 3 + o.seed
			local q = spring(t, 15, 22) * (1 - smooth(t, 0.7, 1.1))
			if q > 0.04 then
				d.put(slot("crack", i), "VfxCrack", 0, cos(a) * 1.2 * s, 0.3, -sin(a) * 1.2 * s, 0, 0, a - pi / 2, 0.55 * s * q, 1, 0.6 * s * q, 0, 1, 1, 1)
			end
		end
	elseif kind == "AdultLand" then -- đáp xuống vai rồng: đất dội, trống đồng lớn, nổ theo hệ
		drum(d, t, 0, 0.85 * s, 0.7, true)
		local u = span(t, 0, 0.5)
		if u > 0 and u < 1 and o.element == "Fire" then
			local w = s * (0.25 + 1.5 * outCubic(u))
			d.put("shock", "VfxShock", 0, 0, 0.1, 0, 0, 0, u, w, max(0.05, 1.8 * s * (1 - u) ^ 0.7), w, smooth(u, 0.75, 1), 1, 1, 1)
		end
		shock(d, o, t, 0.04, 1.0 * s)
		clouds(d, o, t, 0.03, amount(o, 9, 6, 3), 3 * s, 15 * s, 1.25 * s, 0.95)
		hoop(d, "hoop0", (0.5 + 5 * outCubic(span(t, 0.05, 0.7))) * s, s * (2 + 9 * outCubic(span(t, 0.05, 0.7))), 4, smooth(t, 0.35, 0.7), c[1])
	elseif kind == "AdultRoar" then -- sóng gầm: vòng âm thanh nối nhau lao ra trước miệng
		local fx, fz = -sin(o.yaw), -cos(o.yaw)
		for i = 0, amount(o, 4, 3, 2) - 1 do
			local u = span(t, 0.11 * i, 0.62 + 0.11 * i)
			if u > 0 and u < 1 then
				local go = 2 + 20 * outCubic(u)
				local wob = 1 + 0.10 * sin(26 * u + i)
				ringAlong(d, slot("roar", i), fx * go * s, (0.10 * go) * s, fz * go * s, fx, 0.12, fz, s * (0.8 + 6.2 * outCubic(u)) * wob, 7 * s * (1 - u) + 1, smooth(u, 0.4, 1), c[1 + i % 3])
			end
		end
		local u = span(t, 0, 0.7)
		if u > 0 and u < 1 then
			rays(d, "rays", 0, s * 5.5 * sin(pi * u ^ 0.6), 1.2 * u + o.seed, 0.25 + 0.6 * u, c[2][1], c[2][2], c[2][3])
		end
		bits(d, o, t, 0.02, amount(o, 8, 5, 2), 0, 9 * s, 5 * s, 0.6 * s, 0.9)
	else -- Dismount
		clouds(d, o, t, 0, amount(o, 5, 3, 2), 0.6 * s, 3.4 * s, 0.42 * s, 0.5)
		hoop(d, "hoop0", 0.15, s * (0.5 + 2.8 * outCubic(span(t, 0, 0.45))), 2.5, span(t, 0, 0.45) ^ 2, c[2])
	end
end

----------------------------------------------------------------- 2. Trứng nở
MomentChoreo.CRACK_TIME = 0.85
MomentChoreo.BURST_AT = 0.6 -- ánh độ hiếm 0,6 giây, rồi vỏ bung
MomentChoreo.BURST_TIME = 2.6
MomentChoreo.PILLAR_TIME = 7.0

-- màu mảnh vỏ: màu sáng của hệ pha trắng (không bao giờ tối đặc)
local function shellTint(o: Frame): (number, number, number)
	local c = (TINT[o.element] or TINT.Fire)[2]
	return c[1] + (1 - c[1]) * 0.35, c[2] + (1 - c[2]) * 0.35, c[3] + (1 - c[3]) * 0.35
end
local function chip(d: Draw, i: number, q: number, seed: number, y0: number, power: number, size: number, r: number, g: number, b: number)
	if q <= 0 then
		return
	end
	local a = tau * hash(i, seed) + i * 2.4
	local out, up = power * (0.7 + 0.6 * hash(i, 2)), power * (0.9 + 0.9 * hash(i, 3))
	local y = y0 + up * q - 24 * q * q
	local s = size * (0.7 + 0.6 * hash(i, 4)) * (1 - smooth(q, 0.6, 1.0))
	if y > -1 and s > 0.03 then
		d.put(slot("chip", i), if i % 2 == 0 then "VfxEggChipA" else "VfxEggChipB", 0, cos(a) * (0.8 + out * q), y, -sin(a) * (0.8 + out * q), 9 * q + i, 7 * q, 5 * q + i, s, s, s, 0, r, g, b)
	end
end

function MomentChoreo.crack(t: number, step: number, rarity: string, o: Frame, d: Draw)
	local r, g, b = rarityTint(rarity, t)
	local k = 0.45 + 0.28 * step -- vết sau sáng hơn vết trước
	-- hai nhịp đầu sáng trắng ấm, càng về sau màu độ hiếm càng lộ
	local w = (3 - step) * 0.4
	r, g, b = r + (1 - r) * w, g + (0.97 - g) * w, b + (0.86 - b) * w
	local glow = min(1, t * 9) * (1 - smooth(t, 0.25, MomentChoreo.CRACK_TIME))
	-- ánh sáng lọt qua khe vỏ: chùm mềm toả từ ruột trứng, phần trong vỏ bị vỏ che nên chỉ thấy phần ló ra ngoài
	beams(d, "beam", 1.9, 4.4 * k, 0.6 * step + 0.7 * t, 1 - glow, { r, g, b }, if o.quality == "Light" or o.reduced then 2 else 3)
	local u = span(t, 0, 0.5)
	hoop(d, "hoop0", 0.2, 1 + 3.2 * k * outCubic(u), 2, u ^ 1.5, { r, g, b })
	for i = 1, step + 1 do
		local cr, cg, cb = shellTint(o)
		chip(d, i, t, o.seed + step, 2.2, 3.5 + 1.2 * step, 0.5, cr, cg, cb)
	end
end

function MomentChoreo.burst(t: number, rarity: string, o: Frame, d: Draw)
	local rank = RANK[rarity] or 1
	local r, g, b = rarityTint(rarity, t)
	local at = MomentChoreo.BURST_AT
	local c = { r, g, b }
	if t < at + 0.25 then -- ánh sáng lộ độ hiếm dồn vào trứng: chùm mềm lớn dần, vòng sáng hút vào
		local u = span(t, 0, at)
		local out = 1 - smooth(t, at, at + 0.25)
		beams(d, "beam", 1.9, 3.6 + 1.2 * u + 0.2 * rank * u, 0.9 * t + 1.4 * u * u, 1 - min(1, t * 6) * (0.4 + 0.6 * out) * (0.5 + 0.35 * u), c, if o.quality == "Light" or o.reduced then 2 else 3)
		for i = 0, 1 do
			local v = (u * 1.6 + i * 0.5) % 1
			if t < at then
				hoop(d, slot("hoop", i), 0.4 + 2.6 * v, 5.5 * (1 - v) ^ 1.4 + 0.6, 2.5, 1 - 0.85 * sin(pi * v), c)
			end
		end
	end
	local q = t - at
	if q <= 0 then
		return
	end
	-- chùm sáng bung theo vỏ rồi tan dần
	beams(d, "burstbeam", 2.0, 5.6 + 0.3 * rank, 0.5 * q, smooth(q, 0.05, 0.9), c, if o.quality == "Light" then 1 else 2)
	local cr, cg, cb = shellTint(o)
	for i = 1, amount(o, 14, 9, 6) do
		chip(d, i, q, o.seed, 2.0, 9, 0.8, if i % 3 == 0 then r else cr, if i % 3 == 0 then g else cg, if i % 3 == 0 then b else cb)
	end
	drum(d, q, 0, 0.32 + 0.05 * rank, 1.2, rank >= 3)
	shock(d, o, q, 0, 0.26 + 0.03 * rank)
	smoke(d, o, q, 0.02, amount(o, 7, 5, 3), 1.2, 5 + 0.6 * rank, 0.9, 1.4)
	bits(d, o, q, 0.02, amount(o, 6 + 2 * rank, 4 + rank, 3), 1.8, 5 + rank, 9 + rank, 0.55, 1.0)
	local u = span(q, 0, 0.8)
	hoop(d, "hoop2", 0.3 + 2.5 * u, 1.5 + (5 + rank) * outCubic(u), 3, u ^ 1.4, c)
	if rank >= 4 then -- vành chim Lạc vàng nở phía sau rồng con
		local s = 0.55 * spring(q - 0.05, 8, 11) * (1 - smooth(q, 1.0, 1.4))
		if s > 0.1 then
			s = chunk(s)
			d.put("crown", "VfxCrown", 1, 0, 3.2, 0, 2.5, 0.9 * q, 0, s, s, s, 0, 1, 1, 1)
		end
	end
end

function MomentChoreo.pillar(t: number, rarity: string, o: Frame, d: Draw)
	local life = MomentChoreo.PILLAR_TIME
	-- cột sáng cao sẵn, hiện dần và tan dần bằng độ trong (không phóng cao từng khung hình)
	local rise = smooth(t, 0, 0.6)
	local gone = smooth(t, life - 1.6, life)
	local mythic = rarity == "Mythic"
	for i = 1, if mythic then 3 else 2 do
		local r, g, b = rarityTint(rarity, t + i * 0.55)
		if i == 1 then -- lõi sáng
			r, g, b = 0.5 + 0.5 * r, 0.5 + 0.5 * g, 0.5 + 0.5 * b
		end
		local wide = 0.4 + 0.5 * (i - 1) -- hẹp để vẫn thấy rồng con trong cột sáng
		local base = 0.30 + 0.22 * (i - 1)
		-- tới lúc hiện thẻ (giây 2,4-3,2 sau cú bung) cột sáng nhạt đi để khỏi đè màu lên mặt rồng con
		local calm = 0.55 * smooth(t, 2.4, 3.2)
		d.put(slot("pillar", i), "VfxPillar", 0, 0, 0, 0, 0, 0, (if i % 2 == 0 then -0.5 else 0.7) * t, wide, 1.25, wide, 1 - (1 - base - (1 - base) * calm) * rise * (1 - gone), r, g, b)
	end
	local up = outCubic(span(t, 0, 0.55))
	for i = 0, amount(o, 5, 3, 2) - 1 do -- vòng sáng trôi lên dọc cột
		local n = amount(o, 5, 3, 2)
		local v = (0.28 * t + i / n) % 1
		local r, g, b = rarityTint(rarity, t + 5 * v)
		hoop(d, slot("hoop", i), 1 + 44 * v * up, (2.4 + 1.4 * sin(pi * v)) * (1 - 0.6 * gone), 5, max(1 - sin(pi * v) ^ 0.5, gone), { r, g, b })
	end
	local s = 0.8 * spring(t - 0.25, 7, 9) * (1 - gone)
	if s > 0.12 then
		s = chunk(s)
		d.put("crown", "VfxCrown", 0, 0, 20 + 0.8 * sin(1.3 * t), 0, pi / 2 + 0.12 * sin(0.9 * t), 0.12 * cos(0.8 * t), 0.5 * t, s, s, s, 0, 1, 1, 1)
	end
end

----------------------------------------------------------------- 3. Tiến hóa cấp 25
MomentChoreo.REVEAL = 3.1
MomentChoreo.ASCEND_TIME = 5.4
-- độ cao gợi ý cho rồng: nhấc lên, lơ lửng, đáp nhẹ sau khi lộ thân mới
function MomentChoreo.lift(t: number): number
	return (6.5 * smooth(t, 0.35, 1.7) + 0.5 * sin(2.4 * t) * smooth(t, 1.2, 1.8)) * (1 - smooth(t, 3.6, 4.7))
end

-- bóng rồng lớn bằng ánh sáng: bơi theo đường xoắn quanh kén, 38 xương
local function shade(d: Draw, bind: { number }, t: number, o: Frame, mid: number, c: RGB)
	local born = span(t, 1.15, 2.0)
	local dive = smooth(t, 2.70, 3.12)
	local size = (0.55 + 0.45 * outCubic(born)) * (1 - 0.72 * dive)
	local fade = 1 - 0.90 * smooth(t, 1.15, 1.7) + 0.9 * smooth(t, 3.02, 3.14)
	if fade > 0.96 then
		return
	end
	-- đầu đi trước, mỗi đốt lùi lại một đoạn cung
	local head = 3.2 * (t - 1.15) + 1.1 * (t - 1.15) ^ 2 + o.yaw
	local a = 0
	local mx, my, mz = 0, 0, 0
	for k = 1, 22 do
		local h = 13 - 0.62 * k -- cao dần về phía đầu
		local r = (9.5 + 1.4 * sin(0.5 * k - 6 * t)) * (1 - 0.85 * dive) * (0.75 + 0.25 * born)
		local w = head - a
		local lead = max(0, 1 - (k - 1) / 4)
		PX[k] = cos(w) * r
		PY[k] = mid + (h - 6) * (1 - 0.8 * dive) + (0.9 * sin(7 * t - 0.75 * k) + 3.5 * lead * lead * (1 - dive)) * size
		PZ[k] = -sin(w) * r
		a += 4 * size / max(2, r)
		mx += PX[k] / 22
		my += PY[k] / 22
		mz += PZ[k] / 22
	end
	for k = 1, 22 do
		local p, n = max(1, k - 1), min(22, k + 1)
		aimBone(k, PX[k], PY[k], PZ[k], PX[p] - PX[n], PY[p] - PY[n], PZ[p] - PZ[n], 0, 1, 0)
	end
	-- đầu ngẩng nhìn ra ngoài; hàm mở khi sắp lao xuống
	local fx, fy, fz = PX[1] - PX[3], PY[1] - PY[3], PZ[1] - PZ[3]
	local n = max(0.01, sqrt(fx * fx + fy * fy + fz * fz))
	aimBone(23, PX[1], PY[1], PZ[1], fx / n + 0.35 * cos(head), fy / n - 0.25 + 0.12 * sin(4 * t), fz / n - 0.35 * sin(head), 0, 1, 0)
	local base = 22 * 12
	for i = 24, 38 do
		local src = if i <= 36 then base else (if i == 37 then 4 else 11) * 12
		local from = if i <= 36 then 23 else (if i == 37 then 5 else 12)
		local e = (i - 1) * 12
		local lx, ly, lz = (bind[i * 3 - 2] - bind[from * 3 - 2]) * size, (bind[i * 3 - 1] - bind[from * 3 - 1]) * size, (bind[i * 3] - bind[from * 3]) * size
		for c12 = 4, 12 do
			B[e + c12] = B[src + c12]
		end
		B[e + 1] = B[src + 1] + B[src + 4] * lx + B[src + 5] * ly + B[src + 6] * lz
		B[e + 2] = B[src + 2] + B[src + 7] * lx + B[src + 8] * ly + B[src + 9] * lz
		B[e + 3] = B[src + 3] + B[src + 10] * lx + B[src + 11] * ly + B[src + 12] * lz
		-- hàm, bờm, râu, chân: xoay nhẹ quanh trục ngang, lệch pha
		local turn = if i == 24 then -0.35 - 0.35 * dive elseif i > 36 then 0.5 * sin(7 * t + i) else 0.14 * sin(8 * t + i * 1.7)
		local cs, sn = cos(turn), sin(turn)
		for row = 4, 10, 3 do
			local u1, b1 = B[e + row + 1], B[e + row + 2]
			B[e + row + 1], B[e + row + 2] = u1 * cs + b1 * sn, b1 * cs - u1 * sn
		end
	end
	d.skin("shade", "VfxShade", mx, my, mz, size, fade, c[1], c[2], c[3], 38)
end

function MomentChoreo.ascend(t: number, height: number, o: Frame, d: Draw, meta: AuraChoreo.Meta)
	local c = TINT[o.element] or TINT.Fire
	local reveal = MomentChoreo.REVEAL
	local mid = height + 4 -- tâm thân rồng so với mặt đất
	-- a. gom khí: vòng sáng co về, mặt trống hiện dưới chân và quay mỗi lúc một nhanh
	if t < reveal then
		local wind = 0.5 * t + 0.55 * t * t
		local s = 0.75 * outCubic(span(t, 0.05, 0.9)) * (1 - 0.35 * smooth(t, 2.75, reveal))
		if s > 0.03 then
			d.put("star", "VfxDrumStar", 0, 0, 0.24, 0, 0, 0, wind, s, 1, s, 0, 1, 1, 1)
			d.put("birds", "VfxDrumBirds", 0, 0, 0.18, 0, 0, 0, -0.7 * wind, s, 1, s, 0, 1, 1, 1)
		end
		for i = 0, amount(o, 2, 2, 1) - 1 do
			local v = (0.55 * t + 0.09 * t * t + i * 0.5) % 1
			hoop(d, slot("hoop", i), 0.4 + (mid + 5) * v, (11 * (1 - v) ^ 1.3 + 2.5), 4, max(1 - 0.9 * sin(pi * v), 1 - smooth(t, 0, 0.3), smooth(t, 2.85, reveal)), c[1 + i])
		end
	end
	-- b. bão nguyên tố cuộn lên: các dải xoắn ngược chiều nhau, co chặt trước khi bung
	local coil = AuraChoreo.TRAIL[o.element] or AuraChoreo.TRAIL.Fire
	local tight = smooth(t, 2.6, reveal - 0.05)
	local loose = max(0, t - reveal)
	local thick = smooth(t, 0.35, 1.1) * (1 - smooth(loose, 0.05, 0.65))
	if thick > 0.04 then
		local turn = 2.2 * t + 0.75 * t * t
		for i = 0, amount(o, 4, 3, 2) - 1 do
			local dir = if i % 2 == 0 then 1 else -0.8
			for b = 1, 18 do
				local v = (b - 1) / 17
				local h = v * (0.35 + 0.65 * smooth(t, 0.3, 1.5))
				local y = 0.8 + (mid + 11) * h + 0.7 * sin(5 * t - 7 * v + i) + 14 * loose * v
				local r = (7.0 + 3.0 * (i % 2) + 3.2 * sin(pi * v) + 0.8 * sin(6 * t - 8 * v + i * 2)) * (1 - 0.55 * tight) + 30 * loose * (0.4 + v)
				local w = dir * (turn - 5.2 * v) + tau * i / 4 + o.seed
				PX[b], PY[b], PZ[b] = cos(w) * r, y, -sin(w) * r
				NX[b], NY[b], NZ[b] = cos(w), 0.2, -sin(w)
			end
			strandBones(18)
			d.skin(slot("coil", i), coil, PX[9], PY[9], PZ[9], max(0.04, (1.15 - 0.15 * (i % 2)) * thick), 0, 1, 1, 1, 18)
		end
	end
	-- kén sáng quanh rồng nhỏ, phồng dần như nhịp tim rồi nuốt trọn thân để đổi model
	if t > 0.9 and t < reveal + 0.35 then
		local grow = smooth(t, 0.9, 2.7)
		local beat = 0.35 * sin(5.5 * t) * grow
		local out = smooth(t, reveal, reveal + 0.35)
		rays(d, "rays", mid, (3.5 + 13 * grow + beat) * (1 - 0.35 * tight) + 9 * out, 0.8 * t + 0.35 * t * t, 0.10 + 0.85 * out, c[2][1], c[2][2], c[2][3])
		if o.quality ~= "Light" then
			rays(d, "rays2", mid, (2.5 + 9.0 * grow - beat) * (1 - 0.35 * tight) + 6 * out, -1.1 * t, 0.05 + 0.85 * out, c[1][1], c[1][2], c[1][3])
		end
	end
	-- c. bóng rồng lớn
	if t > 1.15 and t < reveal + 0.05 then
		shade(d, AuraChoreo.bindOf(meta, "VfxShade"), t, o, mid, c[2])
	end
	-- d. bung: trống đồng, nổ theo hệ, cột trời
	local q = t - reveal
	if q > 0 then
		drum(d, q, 0, 1.75, 0.9, true)
		local u = span(q, 0, 0.6)
		if u < 1 and o.element ~= "Fire" then
			hoop(d, "wave", 0.6 + 2 * u, 4 + 30 * outCubic(u), 14 * (1 - u) + 1, smooth(u, 0.5, 1), c[2])
		elseif u < 1 then
			local w = 0.4 + 2.9 * outCubic(u)
			d.put("shock", "VfxShock", 0, 0, 0.1, 0, 0, 0, u, w, max(0.05, 3.4 * (1 - u) ^ 0.7), w, smooth(u, 0.7, 1), 1, 1, 1)
		end
		shock(d, o, q, 0.03, 1.9)
		clouds(d, o, q, 0.02, amount(o, 9, 6, 3), 5, 27, 1.9, 1.15)
		local up = outCubic(span(q, 0, 0.35))
		local gone = smooth(q, 0.75, 1.9)
		if gone < 0.97 then
			for i = 1, amount(o, 2, 2, 1) do
				local w = (2.4 + 2.6 * (i - 1)) * (1 - 0.75 * gone) * (1.7 - 0.7 * up)
				d.put(slot("pillar", i), "VfxPillar", 0, 0, 0, 0, 0, 0, (if i == 1 then 1.2 else -0.8) * q, w, max(0.02, 1.5 * up), w, (0.35 + 0.25 * (i - 1)) + (0.65 - 0.25 * (i - 1)) * gone, c[i][1], c[i][2], c[i][3])
			end
		end
		-- e. tiếng gầm: ba vòng lan ra quanh thân ở giây 4,1
		for i = 0, amount(o, 3, 3, 2) - 1 do
			local v = span(t, 4.05 + 0.13 * i, 4.75 + 0.13 * i)
			if v > 0 and v < 1 then
				hoop(d, slot("roar", i), mid + 2 + 1.5 * i, 3 + 21 * outCubic(v), 9 * (1 - v) + 1, smooth(v, 0.3, 1), c[1 + i])
			end
		end
	end
end

----------------------------------------------------------------- mesh cần cho từng loại
local SHOCK: { [string]: { string } } = { Fire = { "VfxLick", "VfxPetal" }, Wind = { "VfxWindBand", "VfxPetal" }, Ice = { "VfxSpikes", "VfxFlake" }, Storm = { "VfxBolt", "VfxOrb" } }
function MomentChoreo.meshes(what: string, element: string): { string }
	local list = { "VfxHoop", "VfxDust" }
	local function add(names: { string })
		for _, name in names do
			table.insert(list, name)
		end
	end
	add(SHOCK[element] or SHOCK.Fire)
	if what == "Hatch" then
		add({ "VfxBeamA", "VfxBeamB", "VfxBeamC", "VfxSmoke", "VfxEggChipA", "VfxEggChipB", "VfxCrown", "VfxDrumBase", "VfxDrumCore", "VfxDrumDots", "VfxDrumLac", "VfxDrumDeer", "VfxDrumRim" })
	elseif what == "Pillar" then
		return { "VfxPillar", "VfxHoop", "VfxCrown" }
	elseif what == "Ascend" then
		add({ "VfxDrumStar", "VfxDrumBirds", "VfxDrumTeeth", "VfxDrumBase", "VfxDrumCore", "VfxDrumDots", "VfxDrumLac", "VfxDrumDeer", "VfxDrumRim", "VfxRays", "VfxShade", "VfxShock", "VfxPillar", AuraChoreo.TRAIL[element] or "VfxRibbonFire" })
	elseif what == "Adult" then
		add({ "VfxDrumBase", "VfxDrumCore", "VfxDrumDots", "VfxDrumLac", "VfxDrumDeer", "VfxDrumRim", "VfxShock", "VfxCrack", "VfxRays" })
	end
	return list
end

return MomentChoreo
