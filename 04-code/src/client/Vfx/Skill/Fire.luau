--!strict
-- Chiêu Lửa. Cầu Lửa: giọt lửa nhọn bay rồi nổ mặt trời trống đồng. Hỏa Long Cuộn: rồng lửa có đầu, thân xoáy lao thẳng.
local AuraChoreo = require(script.Parent.Parent.AuraChoreo)
local Kit = require(script.Parent.Kit)

local PTS = AuraChoreo.points
local PX, PY, PZ, NX, NY, NZ = PTS[1], PTS[2], PTS[3], PTS[4], PTS[5], PTS[6]
local smooth, span, hash, outCubic = Kit.smooth, Kit.span, Kit.hash, Kit.outCubic
local sin, cos, pi, tau, min, max = math.sin, math.cos, math.pi, math.pi * 2, math.min, math.max

local Fire = {}
local FLAT_A, FLAT_B = Vector3.xAxis, -Vector3.zAxis -- mặt phẳng nằm trên đất (pháp tuyến lên)
local TONGUES = { [0] = 0, 3, 5, 8 }
local LICKS = { [0] = 0, 2, 3, 4 }
local TAILS = { [0] = 0, 1, 2, 2 }

-- một lưỡi lửa nhọn mọc từ gốc theo hướng d (nằm ngang), dài len, ngóc lên theo độ cao h
local function lick(scene: Kit.Scene, slot: string, mesh: string, base: Vector3, d: Vector3, len: number, h: number, tr: number)
	for j = 1, 5 do
		local f = 1 - (j - 1) / 4 -- xương 1 là đầu nhọn
		PX[j], PY[j], PZ[j] = base.X + d.X * len * f, base.Y + h * f ^ 1.6, base.Z + d.Z * len * f
		NX[j], NY[j], NZ[j] = -d.Z * 0.8, 0.6, d.X * 0.8
	end
	AuraChoreo.strandBones(5)
	scene.skin(slot, mesh, PX[3], PY[3], PZ[3], 1, tr, 1, 1, 1, 5)
end

Fire.FireBall = {
	element = "Fire",
	meshes = { "VfxPuffA", "VfxPuffB", "VfxAuFlameS", "VfxAuSigilFire", "VfxAuTongue", "VfxDrumCore", "VfxDrumDots", "VfxHit" },
	start = function(scene: Kit.Scene, P: { [string]: number })
		local ctx = scene.ctx
		local origin = ctx.origin
		local dir, dist = Kit.aimFrom(origin, ctx.aim, P.range)
		local right, up = Kit.basis(dir)
		local gather, fly = 0.16, dist / P.speed
		local tBlast = gather + fly
		local endPos = origin + dir * dist
		local ground = Vector3.new(endPos.X, (Kit.ground(endPos)), endPos.Z)
		local sun = P.radius / 8 -- hai mặt trống tự nhiên đúng 16 stud = bán kính nổ 8
		local detail, seed = scene.detail, scene.seed
		local blasted = false
		local tEnd = tBlast + 0.12 + P.burnTime + 0.35

		return function(t: number): boolean
			if t >= tEnd then
				return false
			end
			-- 1. tụ + bay: giọt lửa nhọn kéo đuôi, hai dải lửa xoắn quanh
			if t < tBlast then
				local pos: Vector3
				if t < gather then
					pos = scene.mouth() + dir * 1.4
				else
					pos = origin + dir * min(dist, 1.4 + P.speed * (t - gather))
				end
				local u = min(1, t / gather)
				if t < gather + 0.04 then
					local k = min(1, t / (gather + 0.04))
					scene.disc("sig", "VfxAuSigilFire", pos, right, up, 3.4 - 1.9 * k, t * 11, 1 - 0.8 * sin(pi * k) ^ 0.8)
					local a = scene.rng:NextNumber() * tau
					local at = pos + (right * cos(a) + up * sin(a)) * 3.2
					scene.spark(at, pos - at, 2, 24, 6)
				end
				local len = if t < gather then 1.2 + 3.4 * u else 4.6
				local ph = t * 15
				for k = 1, 2 do
					for i = 1, 5 do
						local s = (i - 1) / 4
						local w = 0.2 * s * (if k == 1 then 1 else 0.7)
						local q = pos - dir * (s * len * (if k == 1 then 1 else 0.82)) + right * (w * sin(ph - i * 1.3 + k)) + up * (w * cos(ph * 0.8 - i * 1.1))
						PX[i], PY[i], PZ[i] = q.X, q.Y, q.Z
					end
					Kit.chain(5, up.X, up.Y, up.Z)
					Kit.twist(5, k * 2.4 + 5 * t, -0.35)
					scene.skin(if k == 1 then "ballA" else "ballB", if k == 1 then "VfxPuffA" else "VfxPuffB", PX[3], PY[3], PZ[3], 1, 1 - u ^ 0.6, 1, 1, 1, 5)
				end
				if t >= gather then
					for k = 1, TAILS[detail] do
						for i = 1, 8 do
							local s = (i - 1) / 7
							local a = seed + ph * (if k == 1 then 1 else -1) * 0.5 + s * 4.5 + k * pi
							local r = 0.3 + s * 1.5
							local radial = right * cos(a) + up * sin(a)
							local q = pos - dir * (0.5 + s * 7) + radial * r
							PX[i], PY[i], PZ[i] = q.X, q.Y, q.Z
							NX[i], NY[i], NZ[i] = radial.X, radial.Y, radial.Z
						end
						scene.strand("tail" .. k, "VfxAuFlameS", 8, 0.12 + 0.25 * (k - 1))
					end
					scene.spark(pos - dir * 0.8, -dir, 2, 10, 24)
					scene.puff(pos - dir * 1.6, -dir, 0.6, 4, 20)
				end
				scene.glow(pos, 0.9 * u)
				return true
			end

			-- 2. nổ: mặt trời trống đồng trải trên đất, giọt lửa nhọn bắn tỏa
			local u = (t - tBlast) / 0.7
			if not blasted then
				blasted = true
				scene.kick(ground, 0.9)
				scene.spark(ground + Vector3.new(0, 0.6, 0), Vector3.yAxis, 30, 40, 75)
				for k = 1, 6 do
					local a = k / 6 * tau + seed
					scene.spark(ground + Vector3.new(0, 0.4, 0), Vector3.new(cos(a), 0.15, sin(a)), 5, 26, 12)
				end
				scene.puff(ground + Vector3.new(0, 1, 0), Vector3.yAxis, 8, 9, 70)
			end
			if u < 1 then
				local fade = 1 - span(u, 0.4, 1)
				scene.put("sunC", "VfxDrumCore", 0, ground.X, ground.Y, ground.Z, 0, 0, u * 2.6, sun, sun, sun, 1 - smooth(u, 0, 0.05) * fade, 1, 1, 1)
				scene.put("sunD", "VfxDrumDots", 0, ground.X, ground.Y + 0.03, ground.Z, 0, 0, -u * 1.9, sun, sun, sun, 1 - smooth(u, 0.04, 0.12) * fade, 1, 1, 1)
				if u < 0.14 and scene.flash() then
					scene.put("flash", "VfxHit", 1, ground.X, ground.Y + 2.5, ground.Z, 2, 0.4, 0, sun, sun, sun, 0, 1, 1, 1)
				end
				for i = 1, TONGUES[detail] do
					local a = i / TONGUES[detail] * tau + seed
					local len = P.radius * (0.55 + 0.4 * hash(i, seed)) * outCubic(span(u, 0, 0.3))
					local d = Vector3.new(cos(a), 0, sin(a))
					lick(scene, "t" .. i, "VfxAuTongue", ground + Vector3.new(0, 0.3, 0), d, len, len * (0.5 + 0.2 * hash(i, 4)), span(u, 0.35, 1))
				end
				scene.glow(ground + Vector3.new(0, 3, 0), 1 - u)
			end

			-- 3. lửa cháy lại trên đất trong burnTime giây rồi lụi
			local b = t - tBlast - 0.12
			if b > 0 then
				local alive = smooth(b, 0, 0.3) * (1 - smooth(b, P.burnTime, P.burnTime + 0.35))
				scene.disc("burn", "VfxAuSigilFire", ground, FLAT_A, FLAT_B, P.burnRadius, -t * 0.5, 1 - 0.7 * alive * (0.9 + 0.1 * sin(8 * t)))
				for i = 1, LICKS[detail] do
					local a = i / LICKS[detail] * tau + t * 0.6 + seed
					local d = Vector3.new(cos(a), 0, sin(a))
					local flick = 1.8 + 0.9 * sin(9 * t + i * 2.1)
					lick(scene, "f" .. i, "VfxAuTongue", ground + d * (P.burnRadius * 0.55), d * 0.2, 1, flick * alive, 1 - alive)
				end
				if alive > 0.3 then
					local a = scene.rng:NextNumber() * tau
					scene.spark(ground + Vector3.new(cos(a), 0, sin(a)) * P.burnRadius * 0.6, Vector3.yAxis, 0.3, 7, 20)
				end
			end
			return true
		end
	end,
}
Fire.FireCoil = {
	element = "Fire",
	meshes = { "VfxDragon", "VfxAuFlame", "VfxAuSigilFire", "VfxDrumCore" },
	start = function(scene: Kit.Scene, P: { [string]: number })
		local ctx = scene.ctx
		local origin = ctx.origin
		local dir = Kit.aimFrom(origin, ctx.aim, P.range)
		local right, up = Kit.basis(dir)
		local gather, fly = 0.14, P.range / P.speed
		local lag = 0.02 -- mỗi xương đi sau xương trước 0,02 giây: thân bung dần ra khỏi vầng lửa
		local detail = scene.detail
		local targets: { { number } } = {}
		for _, p in scene.targets() do
			local along = (p - origin):Dot(dir)
			if along > 0 and along < P.range + 4 then
				table.insert(targets, { along, p.X, p.Y, p.Z, 0 })
			end
		end
		local finished, kicked = false, false
		local tEnd = gather + fly + 22 * lag + 0.2
		local function axis(lt: number): number
			return max(0, min(P.range, P.speed * lt))
		end

		return function(t: number): boolean
			if t >= tEnd then
				return false
			end
			local lt = t - gather
			-- tụ: vầng trống lửa dựng đứng trước miệng, rồng trồi ra từ trong
			local ringTr = 1 - 0.85 * smooth(t, 0, 0.1) * (1 - smooth(lt, 0.1, 0.45))
			if ringTr < 0.99 then
				local at = (if lt < 0 then scene.mouth() else origin) + dir * 1.6
				scene.disc("ring", "VfxAuSigilFire", at, right, up, 3.2 + 1.8 * smooth(t, 0, 0.14), t * 7, ringTr)
			end
			if lt <= 0 then
				return true
			end
			if not kicked then
				kicked = true
				scene.kick(origin + dir * 6, 0.5)
			end
			-- tung: đầu rồng dẫn, xoắn ốc quanh trục; thân đi theo vết của đầu
			for k = 1, 22 do
				local d = axis(lt - (k - 1) * lag)
				local ang = 13 * lt - 0.5 * (k - 1)
				local rho = (0.8 + 1.8 * (k - 1) / 21) * smooth(d, 0, 5)
				local q = origin + dir * (1.2 + d) + (right * cos(ang) + up * sin(ang)) * rho
				PX[k], PY[k], PZ[k] = q.X, q.Y, q.Z
			end
			Kit.dragonPose(lt, 0.35 + 0.3 * sin(9 * lt))
			local tail = 1 - span(lt, fly + 0.1, fly + 22 * lag + 0.15) -- tan: thân co hết vào đầu rồi tắt
			scene.skin("dragon", "VfxDragon", PX[11], PY[11], PZ[11], 1, 1 - smooth(lt, 0, 0.06) * tail, 1, 1, 1, 38)
			local head = Vector3.new(PX[1], PY[1], PZ[1])
			-- hai dải lửa bện ngược chiều quanh rồng
			for r = 1, (if detail >= 2 then 2 elseif detail == 1 then 1 else 0) do
				for j = 1, 14 do
					local s = (j - 1) / 13
					local d = axis(lt - s * 0.3)
					local a = (if r == 1 then 1 else -1) * (9 * lt - s * 5) + r * 2.1
					local rad = (right * cos(a) + up * sin(a))
					local q = origin + dir * (1.2 + d) + rad * (3.4 * (0.4 + 0.6 * s) * smooth(d, 0, 5))
					PX[j], PY[j], PZ[j] = q.X, q.Y, q.Z
					NX[j], NY[j], NZ[j] = rad.X, rad.Y, rad.Z
				end
				scene.strand("flame" .. r, "VfxAuFlame", 14, 0.25 + 0.75 * (1 - tail) ^ 0.5)
			end
			-- xuyên bầy: đầu qua mục tiêu nào thì mục tiêu đó bùng tia lửa
			local reach = axis(lt) + 1.2
			for _, hit in targets do
				if hit[5] == 0 and reach >= hit[1] then
					hit[5] = 1
					local p = Vector3.new(hit[2], hit[3], hit[4])
					scene.spark(p, Vector3.yAxis, 22, 30, 70)
					scene.puff(p, Vector3.yAxis, 4, 8, 60)
				end
			end
			if lt < fly then
				scene.spark(head, -dir, 3, 14, 40)
				scene.puff(head - dir * 2, -dir, 0.8, 5, 40)
			elseif not finished then
				finished = true
				scene.spark(head, dir, 30, 28, 80)
				scene.puff(head, dir, 6, 10, 70)
			end
			scene.glow(head, 0.85 * tail)
			return true
		end
	end,
}

return Fire
