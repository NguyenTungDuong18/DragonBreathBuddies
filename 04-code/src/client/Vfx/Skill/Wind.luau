--!strict
--!native
--!optimize 2
-- Chiêu Gió. Lưỡi Gió: ba liềm cong xuyên thẳng, mỗi nhát một góc, kéo dải mây và lá tre. Bão Cuốn: phễu dải gió hút quái, lá tre bay xoáy vào tâm.
local AuraChoreo = require(script.Parent.Parent.AuraChoreo)
local Kit = require(script.Parent.Kit)

local PTS = AuraChoreo.points
local PX, PY, PZ, NX, NY, NZ = PTS[1], PTS[2], PTS[3], PTS[4], PTS[5], PTS[6]
local smooth, span, outCubic = Kit.smooth, Kit.span, Kit.outCubic
local sin, cos, pi, tau, min, floor = math.sin, math.cos, math.pi, math.pi * 2, math.min, math.floor

local Wind = {}
local FLAT_A, FLAT_B = Vector3.xAxis, -Vector3.zAxis
local BLADE_LEAVES = { [0] = 0, 0, 1, 2 }
local STRANDS = { [0] = 1, 2, 4, 6 }
local LEAVES = { [0] = 0, 3, 6, 9 }

Wind.WindBlade = {
	element = "Wind",
	meshes = { "VfxAuSilk", "VfxAuSilkS", "VfxAuLeaf" },
	start = function(scene: Kit.Scene, P: { [string]: number })
		local ctx = scene.ctx
		local origin = ctx.origin
		local dir = Kit.aimFrom(origin, ctx.aim, P.range)
		local right, up = Kit.basis(dir)
		local gather = P.windup or 0.1
		local fly = P.range / P.speed
		local blades, gap = P.count, P.gap
		local hits: { { number } } = {}
		for _, p in scene.targets() do
			local along = (p - origin):Dot(dir)
			if along > 0 and along < P.range + 4 then
				table.insert(hits, { along, p.X, p.Y, p.Z })
			end
		end
		local done: { [number]: boolean } = {}
		local tEnd = gather + (blades - 1) * gap + fly + 0.3

		return function(t: number): boolean
			if t >= tEnd then
				return false
			end
			-- tụ: hai dải gió cuộn quanh miệng rồi bắn thẳng ra
			if t < gather + 0.05 then
				local m = scene.mouth()
				local k = min(1, t / gather)
				for r = 1, 2 do
					for j = 1, 8 do
						local s = (j - 1) / 7
						local a = 14 * t + r * pi - s * 3
						local rad = (2.4 - 1.6 * k) * (1 - 0.5 * s)
						local q = m + dir * (1.2 + s * 2.6 * (0.4 + k)) + (right * cos(a) + up * sin(a)) * rad
						PX[j], PY[j], PZ[j] = q.X, q.Y, q.Z
						local radial = right * cos(a) + up * sin(a)
						NX[j], NY[j], NZ[j] = radial.X, radial.Y, radial.Z
					end
					scene.strand("coil" .. r, "VfxAuSilkS", 8, 0.2 + 0.6 * k)
				end
			end
			for i = 1, blades do
				local lt = t - (gather + (i - 1) * gap)
				if lt > 0 and lt < fly + 0.14 then
					local d = min(P.range, 1.5 + P.speed * lt)
					local pos = origin + dir * d
					local vis = smooth(lt, 0, 0.05) * (1 - smooth(lt, fly - 0.04, fly + 0.12))
					local roll = (i - (blades + 1) / 2) * 0.85
					-- lưỡi liềm: dải lụa uốn cung ôm lấy hướng bay, hai mũi nhọn vút ra sau
					local wide = P.width * 0.62
					local axis = up * cos(roll) + right * sin(roll)
					local flatN = (axis:Cross(dir) * 0.7 - dir * 0.7).Unit -- ngửa một nửa về sau: người bắn nhìn theo vẫn thấy cả lưỡi
					for j = 1, 14 do
						local a = ((j - 1) / 13 - 0.5) * 3.7
						local q = pos + axis * (wide * sin(a)) + dir * (wide * 0.9 * (cos(a) - 1))
						PX[j], PY[j], PZ[j] = q.X, q.Y, q.Z
						NX[j], NY[j], NZ[j] = flatN.X, flatN.Y, flatN.Z
					end
					AuraChoreo.strandBones(14)
					scene.skin("b" .. i, "VfxAuSilk", PX[7], PY[7], PZ[7], 1, 1 - vis, 1, 1, 1, 14)
					-- dải mây kéo sau nhát liềm, nằm trong mặt phẳng của nó
					local plane = up * cos(roll) + right * sin(roll)
					for j = 1, 14 do
						local s = (j - 1) / 13
						local sway = sin(10 * lt - s * 6 + i * 2) * 0.5 * s
						local q = pos - dir * (0.5 + s * min(d, 26)) + plane * sway
						PX[j], PY[j], PZ[j] = q.X, q.Y, q.Z
						local n = right * cos(roll) - up * sin(roll)
						NX[j], NY[j], NZ[j] = n.X, n.Y, n.Z
					end
					scene.strand("wake" .. i, "VfxAuSilk", 14, 1 - 0.75 * vis)
					for k = 1, BLADE_LEAVES[scene.detail] do
						local a = 9 * lt + k * 2.6 + i
						local ring = right * cos(a) + up * sin(a)
						local lp = pos - dir * (2.5 + k * 2.4) + ring * 1.9
						local tangent = dir * 0.6 + (up * cos(a) - right * sin(a)) * 0.9
						scene.solid("leaf" .. i .. "_" .. k, "VfxAuLeaf", lp, tangent, up, lt * 7, 0.2, 0.2, 0.2, 1 - vis, nil, true)
					end
					scene.spark(pos - dir * 0.6, -dir, 1.5, 9, 35)
					-- liềm lướt qua mục tiêu nào thì cắt tia sáng ở đó
					for h, hit in hits do
						local key = i * 10 + h
						if not done[key] and d >= hit[1] then
							done[key] = true
							local p = Vector3.new(hit[2], hit[3], hit[4])
							scene.spark(p, plane, 4, 24, 25)
							scene.spark(p, -plane, 4, 24, 25)
							scene.puff(p, up, 2, 6, 60)
						end
					end
					if lt >= fly - 0.02 and not done[i] then
						done[i] = true
						scene.puff(pos, dir, 3, 7, 50)
					end
				end
			end
			return true
		end
	end,
}

Wind.WindVortex = {
	element = "Wind",
	meshes = { "VfxAuSilk", "VfxAuSilkS", "VfxAuSigilWind", "VfxAuLeaf" },
	start = function(scene: Kit.Scene, P: { [string]: number })
		local ctx = scene.ctx
		local origin = ctx.origin
		local dir, dist = Kit.aimFrom(origin, ctx.aim, P.range)
		local flat = Vector3.new(dir.X, 0, dir.Z)
		flat = if flat.Magnitude > 0.01 then flat.Unit else -Vector3.zAxis
		local aimed = origin + flat * min(dist, P.range)
		local center = Vector3.new(aimed.X, (Kit.ground(aimed)), aimed.Z)
		local R, life = P.radius, P.duration
		local dash = 0.25 -- người lướt vào giữa
		local tickEvery = life / P.ticks
		local strands, leaves = STRANDS[scene.detail], LEAVES[scene.detail]
		local seed = scene.seed
		local ticked = 0
		local tickAt = -10
		local opened = false

		return function(t: number): boolean
			local v = t - dash
			if v >= life + 0.45 then
				return false
			end
			-- tụ: vệt lướt từ chỗ đứng vào tâm bão
			if t < dash + 0.2 then
				local head = origin:Lerp(center + Vector3.new(0, 1.2, 0), outCubic(min(1, t / dash)))
				local back = (origin - center).Unit
				local right = flat:Cross(Vector3.yAxis)
				for j = 1, 14 do
					local s = (j - 1) / 13
					local q = head + back * (s * 9 * (1 - 0.6 * smooth(t, dash * 0.6, dash + 0.2))) + right * sin(14 * t - s * 5) * 0.4 * s
					PX[j], PY[j], PZ[j] = q.X, q.Y, q.Z
					NX[j], NY[j], NZ[j] = 0, 1, 0
				end
				scene.strand("dash", "VfxAuSilk", 14, 0.2 + 0.8 * smooth(t, dash * 0.7, dash + 0.2))
			end
			if v <= 0 then
				return true
			end
			if not opened then
				opened = true
				scene.puff(center + Vector3.new(0, 0.5, 0), Vector3.yAxis, 8, 8, 85)
			end
			local grow = smooth(v, 0, 0.3)
			local amp = grow * (1 - smooth(v, life, life + 0.45))
			-- phễu: các dải xoắn quanh trục, rộng dần lên đỉnh
			for k = 1, strands do
				for j = 1, 14 do
					local s = (j - 1) / 13 -- xương 1 ở đỉnh
					local y = 11 * grow * (1 - s)
					local r = (2.0 + (0.62 * R - 2.0) * (y / 11) ^ 1.2) * (1 + 0.06 * sin(7 * v - s * 5 + k))
					local a = 6.5 * v + (1 - s) * 5.2 + k * tau / strands + seed -- quấn gần một vòng: ra hình phễu
					local radial = Vector3.new(cos(a), 0, sin(a))
					local q = center + radial * r + Vector3.new(0, y + 0.3, 0)
					PX[j], PY[j], PZ[j] = q.X, q.Y, q.Z
					NX[j], NY[j], NZ[j] = radial.X, 0, radial.Z
				end
				scene.strand("funnel" .. k, "VfxAuSilk", 14, 1 - 0.8 * amp)
			end
			-- vùng hút: vầng gió trên đất đúng bán kính, mỗi nhịp một vòng thu vào tâm
			scene.disc("ground", "VfxAuSigilWind", center + Vector3.new(0, 0.12, 0), FLAT_A, FLAT_B, R * (0.5 + 0.5 * grow), -v * 0.9, 1 - 0.55 * amp)
			local tickNow = min(P.ticks, floor(v / tickEvery))
			if tickNow > ticked and v < life then
				ticked = tickNow
				tickAt = v
				for k = 1, 6 do
					local a = k / 6 * tau + seed + ticked
					local rim = center + Vector3.new(cos(a), 0.6, sin(a)) * R * 0.85
					scene.spark(rim, center + Vector3.new(0, 1, 0) - rim, 5, 34, 6)
				end
			end
			local age = v - tickAt
			if age < 0.4 then
				local k = span(age, 0, 0.4)
				scene.disc("pulse", "VfxAuSigilWind", center + Vector3.new(0, 0.3, 0), FLAT_A, FLAT_B, R * (1 - 0.75 * k), v * 1.6, 1 - 0.8 * (1 - k) * amp)
			end
			-- lá tre bị cuốn: bay vòng, thu dần vào tâm và bốc lên
			for i = 1, leaves do
				local u = (v * 0.7 + i / leaves) % 1
				local a = 4.2 * v + i * 2.4 + u * 3
				local r = 2 + R * 0.9 * (1 - u) ^ 1.3
				local y = 0.8 + 10 * u ^ 1.3
				local radial = Vector3.new(cos(a), 0, sin(a))
				local vis = smooth(u, 0, 0.1) * (1 - smooth(u, 0.85, 1)) * amp
				scene.solid("leaf" .. i, "VfxAuLeaf", center + radial * r + Vector3.new(0, y, 0), Vector3.new(-radial.Z, 0.35, radial.X), Vector3.yAxis, v * 6 + i, 0.22, 0.22, 0.22, 1 - vis, nil, true)
			end
			if v < life then
				local a = scene.rng:NextNumber() * tau
				local rr = 2 + scene.rng:NextNumber() * R * 0.5
				scene.spark(center + Vector3.new(cos(a) * rr, 0.5 + scene.rng:NextNumber() * 9, sin(a) * rr), Vector3.new(-sin(a), 0.2, cos(a)), 1.2, 14, 10)
			end
			return true
		end
	end,
}

return Wind
