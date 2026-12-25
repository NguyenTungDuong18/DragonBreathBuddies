--!strict
--!native
--!optimize 2
-- Chiêu Lửa. Cầu Lửa: giọt lửa nhọn bay rồi nổ mặt trời trống đồng. Hỏa Long Cuộn: rồng lửa có đầu, thân xoáy lao thẳng.
local AuraChoreo = require(script.Parent.Parent.AuraChoreo)
local Kit = require(script.Parent.Kit)

local PTS = AuraChoreo.points
local PX, PY, PZ, NX, NY, NZ = PTS[1], PTS[2], PTS[3], PTS[4], PTS[5], PTS[6]
local smooth, span, hash, outCubic = Kit.smooth, Kit.span, Kit.hash, Kit.outCubic
local sin, cos, pi, tau, min, max = math.sin, math.cos, math.pi, math.pi * 2, math.min, math.max

local Fire = {}
local FLAT_A, FLAT_B = Vector3.xAxis, -Vector3.zAxis -- mặt phẳng nằm trên đất (pháp tuyến lên)
local TONGUES = { [0] = 3, 5, 6, 8 }
local LICKS = { [0] = 0, 2, 4, 5 }
local TAILS = { [0] = 0, 1, 2, 2 }

-- đốm lửa thấp cháy lại trên đất: gốc đứng yên, ngọn cao h và ngả theo lean, bản rộng luôn quay về camera
local function lick(scene: Kit.Scene, slot: string, base: Vector3, lean: Vector3, h: number, tr: number)
	local camera = workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position - base else Vector3.zAxis
	local nx, nz = eye.X, eye.Z
	local far = math.max(0.1, math.sqrt(nx * nx + nz * nz))
	for j = 1, 5 do
		local f = 1 - (j - 1) / 4 -- xương 1 là đầu nhọn
		PX[j], PY[j], PZ[j] = base.X + lean.X * f * f, base.Y - 0.2 + h * f, base.Z + lean.Z * f * f
		NX[j], NY[j], NZ[j] = nx / far, 0, nz / far
	end
	AuraChoreo.strandBones(5)
	scene.skin(slot, "VfxFlameHorn", PX[3], PY[3], PZ[3], 0.38, tr, 1, 1, 1, 5)
end

Fire.FireBall = {
	element = "Fire",
	meshes = { "VfxAuFlameS", "VfxAuSigilFire", "VfxAuTongue", "VfxDrumCore", "VfxDrumDots", "VfxFlameHorn", "VfxFireBurst" },
	start = function(scene: Kit.Scene, P: { [string]: number })
		local ctx = scene.ctx
		local origin = ctx.origin
		local dir, dist = Kit.aimFrom(origin, ctx.aim, P.range)
		local right, up = Kit.basis(dir)
		local gather, fly = P.windup or 0.16, dist / P.speed
		local tBlast = gather + fly
		local endPos = origin + dir * dist
		local ground = Vector3.new(endPos.X, (Kit.ground(endPos)), endPos.Z)
		local sun = P.radius / 8 -- hai mặt trống tự nhiên đúng 16 stud = bán kính nổ 8
		local detail, seed = scene.detail, scene.seed
		local blasted = false
		local flashOk: boolean? = nil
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
				-- giọt lửa: ba lưỡi nhọn chụm đầu, xoay quanh trục bay nên nhìn phía nào cũng đầy
				local ph = t * 15
				for k = 1, 3 do
					local a = k * pi / 3 + 6 * t
					local side = right * cos(a) + up * sin(a)
					for i = 1, 5 do
						local s = 1 - (i - 1) / 4 -- xương 1 là đuôi nhọn
						local q = pos + dir * (0.9 - s * len) + side * (0.45 * s * sin(ph - s * 4 + k))
						PX[i], PY[i], PZ[i] = q.X, q.Y, q.Z
						local n = side:Cross(dir)
						NX[i], NY[i], NZ[i] = n.X, n.Y, n.Z
					end
					AuraChoreo.strandBones(5)
					scene.skin("ball" .. k, "VfxAuTongue", PX[3], PY[3], PZ[3], 1.9, 1 - u ^ 0.6, 1, 1, 1, 5)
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

			-- 2. nổ: lõi trắng vàng bung, lưỡi lửa bật lên, mặt trời trống đồng trải trên đất
			local u = (t - tBlast) / 0.7
			if not blasted then
				blasted = true
				scene.spark(ground + Vector3.new(0, 0.6, 0), Vector3.yAxis, 14, 26, 75)
				for k = 1, 6 do
					local a = k / 6 * tau + seed
					scene.spark(ground + Vector3.new(0, 0.4, 0), Vector3.new(cos(a), 0.15, sin(a)), 2, 22, 12)
				end
				scene.puff(ground + Vector3.new(0, 1, 0), Vector3.yAxis, 8, 9, 70)
			end
			if u < 1 then
				local fade = 1 - span(u, 0.4, 1)
				scene.put("sunC", "VfxDrumCore", 0, ground.X, ground.Y, ground.Z, 0, 0, u * 2.6, sun, sun, sun, 1 - smooth(u, 0, 0.05) * fade, 1, 1, 1)
				scene.put("sunD", "VfxDrumDots", 0, ground.X, ground.Y + 0.03, ground.Z, 0, 0, -u * 1.9, sun, sun, sun, 1 - smooth(u, 0.04, 0.12) * fade, 1, 1, 1)
				-- lõi sáng: hai nấc cỡ cố định thay nhau trong 0,06 giây rồi tắt. Không được chớp thì chỉ có nấc nhỏ
				local s = t - tBlast
				if s < 0.13 then
					flashOk = if flashOk == nil then scene.flash() else flashOk
					local big = flashOk and s >= 0.03
					scene.put(if big then "coreB" else "coreA", "VfxFireBurst", 1, ground.X, ground.Y + 2.8, ground.Z, 0, seed, 0, if big then 1 else 0.62, if big then 1 else 0.62, 1, smooth(s, 0.07, 0.13), 1, 1, 1)
				end
				-- lưỡi lửa bật từ tâm lên cao rồi ngả ra ngoài; gốc đuổi theo ngọn nên giữa vùng nổ trống ngay
				local w = s / 0.35
				if w < 1 then
					local soft = w > 0.6 -- mesh có viền mực mờ đi thì đen: nửa cuối đổi sang lưỡi không viền rồi mới tan
					local head, tail = outCubic(min(1, w * 3.4)), 0.42 * smooth(w, 0.1, 0.62) -- không dồn ngắn hơn: viền mực sẽ chồng thành cục đen
					for i = 1, TONGUES[detail] do
						local a0 = i / TONGUES[detail] * tau + seed
						local reach = P.radius * (0.74 + 0.2 * hash(i, seed))
						local height = 5.4 + 1.6 * hash(i, 4)
						for j = 1, 5 do
							local f = tail + (head - tail) * (1 - (j - 1) / 4) -- xương 1 là đầu nhọn
							local r = 0.7 + (reach - 0.7) * f ^ 1.5
							local a = a0 + 0.55 * f * f
							PX[j], PY[j], PZ[j] = ground.X + cos(a) * r, ground.Y - 0.3 + height * sin(pi * 0.56 * f), ground.Z + sin(a) * r
							NX[j], NY[j], NZ[j] = -sin(a), 0, cos(a)
						end
						AuraChoreo.strandBones(5)
						scene.skin("t" .. i, if soft then "VfxAuTongue" else "VfxFlameHorn", PX[3], PY[3], PZ[3], if soft then 1.35 else 1.05, if soft then smooth(w, 0.55, 1) else 0, 1, 1, 1, 5)
					end
				end
				scene.glow(ground + Vector3.new(0, 3, 0), 1 - u)
			end

			-- 3. lửa cháy lại trên đất trong burnTime giây rồi lụi
			local b = t - tBlast - 0.12
			if b > 0 then
				local alive = smooth(b, 0, 0.3) * (1 - smooth(b, P.burnTime, P.burnTime + 0.35))
				scene.disc("burn", "VfxAuSigilFire", ground, FLAT_A, FLAT_B, P.burnRadius, -t * 0.5, 1 - 0.7 * alive * (0.9 + 0.1 * sin(8 * t)))
				for i = 1, LICKS[detail] do
					local a = i / LICKS[detail] * tau + seed
					local d = Vector3.new(cos(a), 0, sin(a))
					local flick = 1.9 + 0.35 * sin(9 * t + i * 2.1)
					lick(scene, "f" .. i, ground + d * (P.burnRadius * (0.62 + 0.3 * hash(i, 8))), Vector3.new(0.5 * sin(6 * t + i), 0, 0.5 * cos(5 * t + i * 2)), flick * alive, 1 - min(1, alive * 2))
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
		local gather, fly = P.windup or 0.14, P.range / P.speed
		local lag = 0.02 -- mỗi xương đi sau xương trước 0,02 giây: thân bung dần ra khỏi vầng lửa
		local detail = scene.detail
		local targets: { { number } } = {}
		for _, p in scene.targets() do
			local along = (p - origin):Dot(dir)
			if along > 0 and along < P.range + 4 then
				table.insert(targets, { along, p.X, p.Y, p.Z, 0 })
			end
		end
		local finished = false
		local tEnd = gather + fly + 0.4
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
			-- tung: đầu rồng dẫn, xoắn ốc quanh trục; thân đi theo vết của đầu
			for k = 1, 22 do
				local d = axis(lt - (k - 1) * lag)
				local ang = 13 * lt - 0.5 * (k - 1)
				local rho = (0.8 + 1.8 * (k - 1) / 21) * smooth(d, 0, 5)
				local q = origin + dir * (1.2 + d) + (right * cos(ang) + up * sin(ang)) * rho
				PX[k], PY[k], PZ[k] = q.X, q.Y, q.Z
			end
			Kit.dragonPose(lt, 0.35 + 0.3 * sin(9 * lt))
			local tail = 1 - span(lt, fly + 0.05, fly + 0.35)
			-- mesh có viền mực nên không làm mờ: hiện hẳn khi thân đã duỗi, hết đường thì vỡ thành tàn lửa dọc thân
			if lt > 0.1 and lt < fly + 0.1 then
				scene.skin("dragon", "VfxDragon", PX[11], PY[11], PZ[11], 1, 0, 1, 1, 1, 38)
			end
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
					scene.spark(p, Vector3.yAxis, 9, 26, 70)
					scene.puff(p, Vector3.yAxis, 4, 8, 60)
				end
			end
			if lt < fly then
				scene.spark(head, -dir, 3, 14, 40)
				scene.puff(head - dir * 2, -dir, 0.8, 5, 40)
			elseif lt >= fly + 0.1 and not finished then
				finished = true
				for k = 1, 11 do
					local d = axis(lt - (k - 1) * 2 * lag)
					local at = origin + dir * (1.2 + d)
					scene.spark(at, up, 4, 16, 80)
					scene.puff(at, dir, 1, 5, 80)
				end
			end
			scene.glow(head, 0.85 * tail)
			return true
		end
	end,
}

return Fire
