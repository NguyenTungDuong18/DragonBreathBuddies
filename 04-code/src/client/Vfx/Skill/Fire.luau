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
					scene.core(pos, dir, 60 * dt, 1, 180, 0.6 + 1.1 * k)
					scene.glow(pos, 0.9 * k)
					return true
				end
				local pos = origin + dir * min(dist, 1.6 + P.speed * (t - gather))
				local back = pos - dir * P.speed * dt * 0.5
				scene.core(pos, dir, 100 * dt, P.speed * 0.7, 6, 1.7)
				scene.body(pos, dir, 70 * dt, P.speed * 0.8, 10, 0.75)
				for _ = 1, 3 do -- rải dọc quãng vừa bay để đuôi liền, không ra từng cục
					scene.emit("FireTrail", pos - dir * P.speed * dt * scene.rng:NextNumber(), dir, 60 * dt, P.speed * 0.3, 14)
				end
				scene.spark(pos, -dir, 80 * dt, 14, 50)
				scene.puff(back, up, 34 * dt, 4, 60, 0.55)
				scene.flow("tail", pos, pos - dir * min(dist, 12) * smooth(t, gather, gather + 0.1), 2.6, 0.6, 0.5, HOT, t * 6)
				scene.glow(pos, 1.1)
				return true
			end

			-- 2. nổ: lóe, cầu lửa bung, vòng khí, đất cháy xém; hoa văn trống hắt lên mờ rồi tắt
			local s = t - tBlast
			if not blasted then
				blasted = true
				scene.burst(ground, R)
				scene.core(ground + UP * 2, UP, 5, 6, 180, 2.4)
				scene.body(ground + UP * 1.4, UP, 22, 30, 64, 1.45)
				for k = 1, 7 do
					local a = k / 7 * tau + seed
					scene.body(ground + UP * 0.8, Vector3.new(cos(a), 0.28, sin(a)), 3, 34, 12, 1.15)
				end
				scene.spark(ground + UP, UP, 46, 40, 75, 1.3)
				scene.puff(ground + UP * 2.4, UP, 14, 18, 60, 1.5)
			end
			scene.flat("sun", "Drum", ground + UP * 0.05, R, s * 1.2, 0.5 * smooth(s, 0, 0.06) * (1 - smooth(s, 0.3, 0.85)), HOT)
			-- 3. cháy lại trên đất trong burnTime giây rồi lụi, để lại vết cháy
			local b = s - 0.12
			local alive = smooth(b, 0, 0.25) * (1 - smooth(b, P.burnTime, P.burnTime + 0.35))
			scene.flat("scorch", "Scorch", ground + UP * 0.02, P.burnRadius * 1.25, seed, smooth(s, 0, 0.08) * (1 - smooth(b, P.burnTime - 0.3, P.burnTime + 0.35)), WHITE, 0.15)
			if b > 0 and b < P.burnTime then
				for _ = 1, 2 do
					local a, r = scene.rng:NextNumber() * tau, P.burnRadius * 0.92 * scene.rng:NextNumber() ^ 0.6
					local at = ground + Vector3.new(cos(a) * r, 0.9, sin(a) * r)
					scene.emit("FireLick", at, UP, 17 * dt * alive, 1.4, 12, 0.75 + 0.35 * hash(floor(t * 9), 3))
				end
				local a = scene.rng:NextNumber() * tau
				local at = ground + Vector3.new(cos(a), 0.12, sin(a)) * P.burnRadius * 0.6
				scene.spark(at, UP, 14 * dt * alive, 7, 25)
				scene.puff(at + UP * 1.6, UP, 5 * dt * alive, 4, 20, 0.6)
			end
			scene.glow(ground + UP * 2.6, max(1.6 * (1 - span(s, 0, 0.5)), 0.55 * alive * (0.9 + 0.12 * sin(17 * t) + 0.08 * sin(29 * t))), 26)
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
		local tEnd = gather + fly + 0.4
		local finished = false
		-- đường bơi của rồng: xoắn ốc quanh trục bay, u = giây kể từ lúc rời miệng
		local function swim(u: number, side: number): Vector3
			local d = max(0, min(P.range, P.speed * u))
			local a = 11 * u + side
			return origin + dir * (1.2 + d) + (right * cos(a) + up * sin(a)) * (wide * 0.66 * smooth(d, 0, 12))
		end

		return function(t: number): boolean
			if t >= tEnd then
				return false
			end
			local dt = scene.dt
			local lt = t - gather
			if lt <= 0 then -- tụ: lửa xoáy thành vành trước miệng
				local m = scene.mouth() + dir * 1.6
				for k = 1, 3 do
					local a = 22 * t + k * tau / 3
					local out = right * cos(a) + up * sin(a)
					scene.body(m + out * 2.2, up * cos(a) - right * sin(a) - out, 50 * dt, 16, 10, 0.3)
				end
				scene.core(m, dir, 60 * dt, 1, 180, 1.2)
				scene.glow(m, t / gather)
				return true
			end
			local tail = 1 - span(lt, fly, fly + 0.35)
			if lt < fly + 0.05 then
				local head = swim(lt, 0)
				local aim = swim(lt + 0.03, 0) - head
				local fast = P.speed * 0.62
				-- đầu: khối lửa đặc, lõi trắng, hai dải râu và bờm lửa hất ngược
				scene.core(head, aim, 100 * dt, fast, 8, 1.9)
				scene.body(head, aim, 120 * dt, fast, 16, 1)
				for side = -1, 1, 2 do
					local out = right * side + up * 0.7
					scene.emit("FireLick", head + out * 0.9, out * 0.8 - dir, 34 * dt, 16, 14, 1)
				end
				-- thân: lửa nằm lại đúng đường bơi nên thấy rõ dáng cuộn, mập ở ngực, thon về đuôi
				for _ = 1, 3 do
					local back = 0.09 * scene.rng:NextNumber()
					scene.body(swim(lt - back, 0), dir, 60 * dt, 5, 60, 0.78 - 2 * back)
				end
				scene.spark(head, -dir, 90 * dt, 22, 50, 1.2)
				scene.puff(swim(lt - 0.1, 2), up, 34 * dt, 6, 60, 0.9)
			end
			-- sống lưng rực sáng nối từ đuôi lên đầu
			for k = 1, 4 do
				local u0 = lt - (k - 1) * 0.06
				if u0 > 0.01 then
					scene.flow("spine" .. k, swim(u0, 0), swim(u0 - 0.065, 0), 3.8 - 0.6 * k, 3.4 - 0.6 * k, 0.75 * tail, if k == 1 then HOT else EMBER, t * 5)
				end
			end
			scene.strike(hits, P.speed * lt + 1.2, function(p)
				scene.body(p, dir + up * 0.4, 5, 16, 60, 0.7)
				scene.spark(p, dir + up, 14, 28, 60)
			end)
			if lt >= fly and not finished then -- hết đường: rồng vỡ thành lửa và khói
				finished = true
				local at = swim(fly, 0)
				scene.body(at, dir, 12, 22, 80, 1.2)
				scene.spark(at, dir, 34, 34, 80, 1.2)
				scene.puff(at, up, 8, 9, 80, 1.1)
			end
			scene.glow(swim(min(lt, fly), 0), 1.2 * tail, 26)
			return true
		end
	end,
}

return Fire
