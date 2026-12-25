--!strict
--!native
--!optimize 2
-- Chiêu Băng. Giáo Băng: mảnh pha lê bay vào hợp thành giáo xuyên thẳng. Vườn Băng: hoa băng mọc từ tâm ra, nở đúng giờ rồi vỡ.
local AuraChoreo = require(script.Parent.Parent.AuraChoreo)
local Kit = require(script.Parent.Kit)

local PTS = AuraChoreo.points
local PX, PY, PZ, NX, NY, NZ = PTS[1], PTS[2], PTS[3], PTS[4], PTS[5], PTS[6]
local smooth, span, outCubic = Kit.smooth, Kit.span, Kit.outCubic
local sin, cos, tau, min, max = math.sin, math.cos, math.pi * 2, math.min, math.max

local Ice = {}
local FLAT_A, FLAT_B = Vector3.xAxis, -Vector3.zAxis
local SATELLITES = { [0] = 0, 0, 2, 3 }

Ice.IceLance = {
	element = "Ice",
	meshes = { "VfxShard", "VfxAuMist", "VfxFlake" },
	start = function(scene: Kit.Scene, P: { [string]: number })
		local ctx = scene.ctx
		local origin = ctx.origin
		local dir = Kit.aimFrom(origin, ctx.aim, P.range)
		local right, up = Kit.basis(dir)
		local gather, fly = P.windup or 0.18, P.range / P.speed
		local w = P.width * 0.5
		local hits: { { number } } = {}
		for _, p in scene.targets() do
			local along = (p - origin):Dot(dir)
			if along > 0 and along < P.range + 4 then
				table.insert(hits, { along, p.X, p.Y, p.Z, -1 })
			end
		end
		local ended = false
		local tEnd = gather + fly + 0.5

		return function(t: number): boolean
			if t >= tEnd then
				return false
			end
			local lt = t - gather
			if lt < 0 then
				-- tụ: bốn mảnh pha lê từ bốn phía bay vào xếp thẳng hàng
				local k = outCubic(t / gather)
				local m = scene.mouth() + dir * 2.2
				for i = 1, 4 do
					local a = i * tau / 4 + 0.6
					local at = m + (right * cos(a) + up * sin(a)) * (4.5 * (1 - k)) - dir * (i - 2.5) * 1.1 * k
					scene.solid("g" .. i, "VfxShard", at, dir, up, a, w, w, w * 1.6, 1 - smooth(t / gather, 0, 0.3) * (1 - smooth(t / gather, 0.85, 1)))
				end
				scene.glow(m, k * 0.6)
				return true
			end
			local d = min(P.range, 2.2 + P.speed * lt)
			local pos = origin + dir * d
			local vis = 1 - smooth(lt, fly, fly + 0.1)
			scene.solid("spear", "VfxShard", pos, dir, up, lt * 5, w * 1.5, w * 1.5, w * 2.8, if vis > 0.5 then 0 else 1)
			-- vệt sương nằm lại dọc đường giáo bay, gốc tan dần theo mũi
			local rear = d * 0.75 * smooth(lt, 0.1, fly + 0.35)
			for j = 1, 14 do
				local s = (j - 1) / 13
				local a = 2.2 * lt
				local q = pos - dir * (1.5 + s * max(2, d - rear)) + up * (0.5 * s) + (right * cos(a) + up * sin(a)) * (0.5 * s * sin(9 * lt - s * 6))
				PX[j], PY[j], PZ[j] = q.X, q.Y, q.Z
				local n = right * cos(a * 1.7) + up * sin(a * 1.7)
				NX[j], NY[j], NZ[j] = n.X, n.Y, n.Z
			end
			scene.strand("mist", "VfxAuMist", 14, 0.25 + 0.75 * smooth(lt, fly, fly + 0.4))
			for k = 1, SATELLITES[scene.detail] do
				local a = 12 * lt + k * tau / 3
				local at = pos - dir * (1.8 + k * 0.7) + (right * cos(a) + up * sin(a)) * 1.7
				scene.solid("sat" .. k, "VfxShard", at, dir, up, a, w * 0.35, w * 0.35, w * 0.7, 1 - vis * 0.9)
			end
			scene.spark(pos - dir * 1.2, -dir, 2, 6, 40)
			scene.puff(pos - dir * 3, -dir, 0.4, 3, 45)
			for h, hit in hits do
				local p = Vector3.new(hit[2], hit[3], hit[4])
				if hit[5] < 0 and d >= hit[1] then
					hit[5] = lt
					scene.spark(p, up, 7, 18, 65)
					scene.puff(p, up, 3, 5, 60)
				end
				local age = lt - hit[5]
				if hit[5] >= 0 and age < 0.45 then
					local a = 1 - span(age, 0.1, 0.45)
					scene.put("flake" .. h, "VfxFlake", 1, p.X, p.Y + 1.5, p.Z, 1.5, age * 5, 0, 1.6, 1.6, 1.6, 1 - a * smooth(age, 0, 0.06), 1, 1, 1)
				end
			end
			if lt >= fly and not ended then
				ended = true
				scene.spark(pos, dir, 22, 20, 80)
				scene.puff(pos, dir, 4, 6, 70)
			end
			scene.glow(pos, 0.5 * vis)
			return true
		end
	end,
}

Ice.IceGarden = {
	element = "Ice",
	meshes = { "VfxShard", "VfxAuSigilIce", "VfxFlake" },
	start = function(scene: Kit.Scene, P: { [string]: number })
		local ctx = scene.ctx
		local center = Vector3.new(ctx.origin.X, (Kit.ground(ctx.origin)), ctx.origin.Z)
		local R, delay = P.radius, P.delay
		local hold = P.freezeTime * 0.8
		local tEnd = delay + hold + 0.5
		local detail, seed = scene.detail, scene.seed
		-- hoa băng: vòng trong to, vòng ngoài nhỏ, mọc theo thứ tự từ tâm ra
		local RINGS = { { 0.3, 6, 1 }, { 0.62, 10, 2 }, { 0.92, 14, 3 } }
		local SIZE = { { 1.1, 1.1, 1.1 }, { 1.3, 1.3, 1.5 }, { 1.5, 1.5, 1.9 } } -- giữa thấp, mép cao: không che người đứng trong
		local crystals: { { number } } = {}
		for ring, info in RINGS do
			local count = info[2]
			if detail == 2 and ring == 3 then
				count = 0
			elseif detail == 1 then
				count = if ring == 1 then 6 elseif ring == 2 then 5 else 0
			elseif detail == 0 then
				count = if ring == 1 then 4 else 0
			end
			for i = 1, count do
				local a = i / info[2] * tau + ring * 0.5 + seed
				table.insert(crystals, { a, info[1] * R, info[3], (i * 7 + ring * 3) % 5 / 40, 0 })
			end
		end
		local burst, popOk = false, false

		return function(t: number): boolean
			if t >= tEnd then
				return false
			end
			local melt = smooth(t, delay + hold, tEnd)
			scene.disc("ground", "VfxAuSigilIce", center + Vector3.new(0, 0.1, 0), FLAT_A, FLAT_B, R * (0.15 + 0.85 * outCubic(span(t, 0, delay))), t * 0.7, 1 - 0.7 * smooth(t, 0, 0.12) * (1 - melt))
			for i, c in crystals do
				local grown = smooth(t - c[2] / R * delay * 0.9 - c[4], 0, 0.17) * (1 - smooth(t, delay + hold + c[4] * 2, tEnd)) -- tan thì tụt xuống đất, không làm mờ (mesh có viền mực)
				if grown > 0.01 then
					local s = SIZE[c[3]]
					local height = s[3] * 2.45
					local out = Vector3.new(cos(c[1]), 0, sin(c[1]))
					local fwd = (Vector3.yAxis + out * (0.18 + c[4] * 2)).Unit
					local base = center + out * c[2]
					local at = base + fwd * (height * (0.62 * grown - 0.5)) -- chân cắm dưới đất
					scene.solid("c" .. i, "VfxShard", at, fwd, out, c[1], s[1], s[2], s[3], 0)
				end
			end
			if t >= delay and not burst then
				burst = true
				for k = 1, 10 do
					local a = k / 10 * tau + seed
					scene.spark(center + Vector3.new(0, 0.8, 0), Vector3.new(cos(a), 0.12, sin(a)), 3, R * 1.6, 8)
				end
				scene.puff(center + Vector3.new(0, 0.6, 0), Vector3.yAxis, 6, 9, 88)
				popOk = scene.flash()
			end
			if popOk and t < delay + 0.12 then
				scene.put("pop", "VfxFlake", 1, center.X, center.Y + 2.5, center.Z, 3, t * 9, 0, 3, 3, 3, 0.1, 1, 1, 1)
			end
			if t >= delay and t < delay + hold then
				local a = scene.rng:NextNumber() * tau
				local r = scene.rng:NextNumber() * R
				scene.spark(center + Vector3.new(cos(a) * r, 2 + scene.rng:NextNumber() * 4, sin(a) * r), Vector3.yAxis, 0.6, 2.5, 40)
			elseif t >= delay + hold then
				local a = scene.rng:NextNumber() * tau
				local r = scene.rng:NextNumber() * R
				scene.spark(center + Vector3.new(cos(a) * r, 3, sin(a) * r), -Vector3.yAxis, 2.5, 7, 50)
			end
			scene.glow(center + Vector3.new(0, 3, 0), 0.5 * smooth(t, 0, delay) * (1 - melt))
			return true
		end
	end,
}

return Ice
