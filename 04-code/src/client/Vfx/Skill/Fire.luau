--!strict
--!native
--!optimize 2
-- Chiêu Lửa. Cầu Lửa: khối lửa cuộn kéo khói, nổ bung rồi cháy lại trên đất. Hỏa Long Cuộn: luồng lửa xoắn hình rồng lao thẳng.
local Kit = require(script.Parent.Kit)

local smooth, span, hash = Kit.smooth, Kit.span, Kit.hash
local sin, cos, tau, min, max, floor = math.sin, math.cos, math.pi * 2, math.min, math.max, math.floor
local UP = Vector3.yAxis
local hex = Color3.fromHex
local HOT, EMBER, WHITE = hex("FFE3A0"), hex("FF8A34"), Color3.new(1, 1, 1)

local Fire = {}

Fire.FireBall = {
	element = "Fire",
	meshes = {},
	start = function(scene: Kit.Scene, P: { [string]: number })
		local ctx = scene.ctx
		local origin = ctx.origin
		local dir, dist = Kit.aimFrom(origin, ctx.aim, P.range)
		local right, up = Kit.basis(dir)
		local gather, fly = P.windup or 0.16, dist / P.speed
		local tBlast = gather + fly
		local endPos = origin + dir * dist
		local ground = Vector3.new(endPos.X, (Kit.ground(endPos)), endPos.Z)
		local seed, R = scene.seed, P.radius
		local blasted = false
		local tEnd = tBlast + 0.12 + P.burnTime + 0.35

		return function(t: number): boolean
			if t >= tEnd then
				return false
			end
			local dt = scene.dt
			-- 1. tụ + bay: tàn lửa bị hút vào thành khối, khối lửa cuộn lao đi, khói và tàn rớt lại
			if t < tBlast then
				if t < gather then
					local k = t / gather
					local pos = scene.mouth() + dir * 1.6
					for _ = 1, 2 do
						local a = scene.rng:NextNumber() * tau
						local from = pos + (right * cos(a) + up * sin(a)) * 3.4
						scene.spark(from, pos - from, 90 * dt, 26, 5)
					end
					scene.core(pos, dir, 60 * dt, 1, 180, 0.8 + 1.8 * k)
					scene.body(pos, dir, 40 * dt, 3, 180, 0.3 + 0.4 * k)
					scene.glow(pos, 1.2 * k, 28)
					return true
				end
				local pos = origin + dir * min(dist, 1.6 + P.speed * (t - gather))
				local back = pos - dir * P.speed * dt * 0.5
				scene.core(pos, dir, 100 * dt, P.speed * 0.75, 6, 2.6)
				scene.body(pos, dir, 80 * dt, P.speed * 0.8, 10, 1.25)
				for _ = 1, 3 do -- rải dọc quãng vừa bay để đuôi liền, không ra từng cục
					scene.emit("FireTrail", pos - dir * P.speed * dt * scene.rng:NextNumber(), dir, 60 * dt, P.speed * 0.3, 14, 1.6)
				end
				scene.emit("FireLick", back, up * 0.8 - dir, 40 * dt, 14, 40, 1.2)
				scene.spark(pos, -dir, 70 * dt, 20, 55, 1.4)
				scene.puff(back, up, 40 * dt, 4, 60, 0.9)
				scene.flow("tail", pos, pos - dir * min(dist, 18) * smooth(t, gather, gather + 0.1), 5.5, 1.2, 0.6, HOT, t * 6)
				scene.glow(pos, 1.5, 34)
				return true
			end

			-- 2. nổ: lóe, cầu lửa bung, vòng khí, đất cháy xém; hoa văn trống hắt lên mờ rồi tắt
			local s = t - tBlast
			if not blasted then
				blasted = true
				scene.burst(ground, R)
				scene.core(ground + UP * 3, UP, 6, 6, 180, 4)
				-- cầu lửa: vành thấp bung ra sát mép vùng trúng, lõi dựng lên thành nấm cao quá đầu rồng
				for k = 1, 9 do
					local a = k / 9 * tau + seed
					scene.emit("FireBoom", ground + UP * 1.6, Vector3.new(cos(a), 0.22, sin(a)), 2, R * 1.75, 10, 0.95)
				end
				scene.emit("FireBoom", ground + UP * 2, UP, 16, 26, 42, 1.25)
				scene.emit("FireBoom", ground + UP * 3, UP, 9, 46, 14, 1.35)
				scene.spark(ground + UP, UP, 40, 52, 75, 1.9)
				scene.emit("Ash", ground + UP * 6, UP, 18, 22, 80, 1.3)
				scene.emit("FirePlume", ground + UP * 4, UP, 10, 26, 40, 1.1)
			end
			scene.flat("sun", "Drum", ground + UP * 0.05, R, s * 1.2, 0.7 * smooth(s, 0, 0.06) * (1 - smooth(s, 0.35, 0.95)), HOT)
			-- 3. cháy lại trên đất trong burnTime giây rồi lụi, để lại vết cháy
			local b = s - 0.12
			local alive = smooth(b, 0, 0.25) * (1 - smooth(b, P.burnTime, P.burnTime + 0.35))
			scene.flat("scorch", "Scorch", ground + UP * 0.02, P.burnRadius * 1.25, seed, smooth(s, 0, 0.08) * (1 - smooth(b, P.burnTime - 0.3, P.burnTime + 0.35)), WHITE, 0.15)
			if b > 0 and b < P.burnTime then
				for _ = 1, 3 do
					local a, r = scene.rng:NextNumber() * tau, P.burnRadius * 0.92 * scene.rng:NextNumber() ^ 0.6
					local at = ground + Vector3.new(cos(a) * r, 0.9, sin(a) * r)
					scene.emit("FireLick", at, UP, 17 * dt * alive, 1.4, 12, 1.05 + 0.5 * hash(floor(t * 9), 3))
				end
				local a = scene.rng:NextNumber() * tau
				local at = ground + Vector3.new(cos(a), 0.12, sin(a)) * P.burnRadius * 0.6
				scene.spark(at, UP, 14 * dt * alive, 7, 25)
				scene.puff(at + UP * 2.4, UP, 7 * dt * alive, 5, 20, 0.9)
			end
			scene.glow(ground + UP * 2.6, max(3 * (1 - span(s, 0, 0.55)), 0.8 * alive * (0.9 + 0.12 * sin(17 * t) + 0.08 * sin(29 * t))), 42)
			return true
		end
	end,
}

Fire.FireCoil = {
	element = "Fire",
	meshes = {},
	start = function(scene: Kit.Scene, P: { [string]: number })
		local ctx = scene.ctx
		local origin = ctx.origin
		local dir = Kit.aimFrom(origin, ctx.aim, P.range)
		local right, up = Kit.basis(dir)
		local gather, fly = P.windup or 0.14, P.range / P.speed
		local hits = scene.hits(origin, dir, P.range + 4)
		local wide = P.width * 0.5
		local travel = gather + fly
		local tEnd = travel + 1.5
		local finished = false
		-- đường bơi của rồng lửa: xoắn ốc quanh trục bay, u = giây kể từ lúc rời miệng
		local function swim(u: number, side: number): Vector3
			local d = max(0, min(P.range, P.speed * u))
			local a = 11 * u + side
			return origin + dir * (1.2 + d) + (right * cos(a) + up * sin(a)) * (wide * 0.62 * smooth(d, 0, 10))
		end
		-- vệt cháy để lại trên đất dưới đường bay
		local burns: { { at: Vector3, from: number, turn: number } } = {}
		local count = if scene.detail >= 3 then 6 else 2 * scene.detail
		for i = 1, count do
			local u = (i - 0.3) / count * fly
			local p = origin + dir * P.speed * u
			local y = Kit.ground(p, 99)
			if p.Y - y < 14 then
				table.insert(burns, { at = Vector3.new(p.X, y, p.Z), from = gather + u, turn = i * 2.4 + scene.seed })
			end
		end
		local strands = if scene.detail >= 2 then 2 else 1

		return function(t: number): boolean
			if t >= tEnd then
				return false
			end
			local dt = scene.dt
			local lt = t - gather
			if lt <= 0 then -- tụ: lửa xoáy thành vành trước miệng, miệng rực dần
				local m = scene.mouth() + dir * 2
				local k = t / gather
				for i = 1, 3 do
					local a = 22 * t + i * tau / 3
					local out = right * cos(a) + up * sin(a)
					scene.body(m + out * 3.2, up * cos(a) - right * sin(a) - out, 50 * dt, 20, 10, 0.5)
					scene.spark(m + out * 5, -out, 40 * dt, 30, 6, 1.4)
				end
				scene.core(m, dir, 60 * dt, 1, 180, 1 + 1.6 * k)
				scene.glow(m, 1.6 * k, 30)
				return true
			end
			local tail = 1 - span(lt, fly, fly + 0.35)
			if lt < fly + 0.05 then
				local fast = P.speed * 0.62
				for s = 1, strands do -- hai con rồng lửa bện vào nhau, con đầu to hơn
					local side, big = (s - 1) * tau / 2, if s == 1 then 1 else 0.72
					local head = swim(lt, side)
					local aim = swim(lt + 0.03, side) - head
					-- đầu: khối lửa đặc, lõi trắng, bờm lửa hất ngược
					scene.core(head, aim, 90 * dt, fast, 8, 2.8 * big)
					scene.body(head, aim, 100 * dt, fast, 16, 1.35 * big)
					for w = -1, 1, 2 do
						local out = right * w + up * 0.7
						scene.emit("FireLick", head + out * 1.2 * big, out * 0.8 - dir, 30 * dt, 18, 14, 1.5 * big)
					end
					-- thân: lửa nằm lại đúng đường bơi nên thấy rõ dáng cuộn, mập ở ngực, thon về đuôi
					for _ = 1, 3 do
						local back = 0.11 * scene.rng:NextNumber()
						scene.body(swim(lt - back, side), dir, 46 * dt, 5, 60, (1.05 - 2.4 * back) * big)
					end
				end
				scene.spark(swim(lt, 0), -dir, 70 * dt, 26, 55, 1.6)
				scene.emit("FirePlume", swim(lt - 0.12, 2), up, 22 * dt, 6, 60, 0.7)
			end
			-- sống lưng rực sáng nối từ đuôi lên đầu
			for s = 1, strands do
				for k = 1, 4 do
					local u0 = lt - (k - 1) * 0.06
					if u0 > 0.01 then
						scene.flow("spine" .. s .. k, swim(u0, (s - 1) * tau / 2), swim(u0 - 0.065, (s - 1) * tau / 2), 5.4 - 0.9 * k, 4.6 - 0.9 * k, 0.8 * tail, if k == 1 then HOT else EMBER, t * 5)
					end
				end
			end
			scene.strike(hits, P.speed * lt + 1.2, function(p)
				scene.emit("FireBoom", p, dir + up * 0.4, 5, 18, 60, 0.8)
				scene.spark(p, dir + up, 16, 32, 60, 1.4)
				scene.soft.emit("FireShock", p, UP, 1, 0.1, 0, 3.4, true)
			end)
			for i, burn in burns do
				local s = t - burn.from
				if s > 0 then
					local alive = smooth(s, 0, 0.1) * (1 - smooth(t, travel + 0.7, tEnd - 0.05))
					scene.flat("burn" .. i, "Scorch", burn.at + UP * (0.02 + 0.01 * i), wide * 1.15, burn.turn, alive, WHITE, 0.15)
					local a = scene.rng:NextNumber() * tau
					scene.emit("FireLick", burn.at + Vector3.new(cos(a), 0, sin(a)) * wide * 0.7 * scene.rng:NextNumber() + UP, UP, 16 * dt * alive, 1.5, 12, 1.2)
				end
			end
			if lt >= fly and not finished then -- hết đường: hai con rồng lao vào nhau, nổ thành cột lửa
				finished = true
				local at = origin + dir * P.range
				local y = Kit.ground(at, 99)
				if at.Y - y < 14 then
					scene.burst(Vector3.new(at.X, y, at.Z), wide * 1.6)
				end
				scene.core(at, dir, 5, 4, 180, 4)
				scene.emit("FireBoom", at, dir, 12, 16, 80, 1.2)
				scene.emit("FireBoom", at, UP, 10, 44, 20, 1.2)
				scene.spark(at, UP, 30, 46, 80, 1.7)
				scene.emit("FirePlume", at, UP, 7, 20, 50, 1)
			end
			scene.glow(swim(min(lt, fly), 0), (if finished then 3 else 1.7) * tail, 40)
			return true
		end
	end,
}

return Fire
