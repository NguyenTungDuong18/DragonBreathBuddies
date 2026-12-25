--!strict
--!native
--!optimize 2
-- Chiêu Sét. Tia Xích: sét nối thật giữa các mục tiêu, ai trúng thì điện bò quanh mình. Sấm Bước: hóa sét lao tới, trống sấm nổ ở hai đầu.
local Kit = require(script.Parent.Kit)

local smooth, span, outCubic = Kit.smooth, Kit.span, Kit.outCubic
local sin, cos, tau, min = math.sin, math.cos, math.pi * 2, math.min
local UP = Vector3.yAxis
local hex = Color3.fromHex
local GOLD, VIOLET = hex("FFE88A"), hex("A07CFF")

local Storm = {}

Storm.StormChain = {
	element = "Storm",
	meshes = {},
	start = function(scene: Kit.Scene, P: { [string]: number })
		local ctx = scene.ctx
		local origin = ctx.origin
		local dir, dist = Kit.aimFrom(origin, ctx.aim, P.range)
		local gather, step = P.windup or 0.06, P.step
		-- đường xích: nguồn rồi từng mục tiêu gần nhất trong tầm nhảy (không có mục tiêu thì bắn thẳng một tia)
		local points: { Vector3 } = { origin + dir * 1.4 }
		local pool = scene.targets()
		local cur = origin
		for hop = 1, P.hops do
			local best, bi, limit = math.huge, 0, if hop == 1 then P.range else P.jump
			for i, p in pool do
				local d = (p - cur).Magnitude
				if d < best and d <= limit then
					best, bi = d, i
				end
			end
			if bi == 0 then
				break
			end
			cur = pool[bi]
			table.insert(points, cur)
			table.remove(pool, bi)
		end
		local aimless = #points == 1
		if aimless then
			points[2] = origin + dir * dist
		end
		local links = #points - 1
		local tLast = gather + links * step
		local tEnd = tLast + 0.4
		local struck: { [number]: boolean } = {}

		return function(t: number): boolean
			if t >= tEnd then
				return false
			end
			local dt = scene.dt
			points[1] = scene.mouth() + dir * 1.4
			local fade = 1 - smooth(t, tLast + 0.12, tEnd)
			local m = points[1]
			if t < gather + 0.12 then
				scene.core(m, dir, 80 * dt, 2, 60, 1.2)
				scene.spark(m, dir, 120 * dt, 22, 50)
				scene.emit("StormArc", m, dir, 60 * dt, 1, 180, 0.7)
			end
			for k = 1, links do
				local lt = t - (gather + (k - 1) * step)
				if lt > 0 then
					local a, b = points[k], points[k + 1]
					local g = outCubic(min(1, lt / step))
					local head = a:Lerp(b, g)
					local bow = if k == 1 then 0.4 else 2.2 * g -- vồng lên khỏi đầu quái
					scene.bolt("main" .. k, a, head, 5, fade, k, bow)
					if scene.detail >= 2 then
						scene.bolt("fork" .. k, a, head, 3.2, 0.6 * fade, k + 17, bow + 1, VIOLET)
					end
					scene.emit("StormArc", a:Lerp(head, scene.rng:NextNumber()), dir, 26 * dt * fade, 2, 180, 0.7)
					if lt >= step and not struck[k] then
						struck[k] = true
						scene.spark(b, UP, 22, 30, 80, 1.2)
						scene.core(b, UP, 3, 2, 180, 1.8)
						scene.body(b, UP, 4, 8, 180, 0.7)
						scene.puff(b, UP, 2, 5, 70, 0.7)
						if k == 1 and scene.flash() then
							scene.soft.emit("StormFlash", b, UP, 1, 0.1, 0, 0.8, true)
						end
					end
				end
			end
			-- điện bò quanh từng mục tiêu đã trúng
			for k = 2, links + 1 do
				local lt = t - (gather + (k - 1) * step)
				if lt > 0 and not (aimless and k == links + 1) then
					local p = points[k]
					local a = scene.rng:NextNumber() * tau
					scene.emit("StormArc", p + Vector3.new(cos(a) * 1.3, 2.4 * scene.rng:NextNumber() - 1.2, sin(a) * 1.3), UP, 34 * dt * fade, 1, 180, 0.75)
					scene.glow(p, 1.1 * fade)
				end
			end
			return true
		end
	end,
}

Storm.StormStep = {
	element = "Storm",
	meshes = {},
	start = function(scene: Kit.Scene, P: { [string]: number })
		local ctx = scene.ctx
		local origin = ctx.origin
		local dir, dist = Kit.aimFrom(origin, ctx.aim, P.range)
		local flat = Vector3.new(dir.X, 0, dir.Z)
		flat = if flat.Magnitude > 0.01 then flat.Unit else -Vector3.zAxis
		local dest = origin + flat * dist
		local g0 = Vector3.new(origin.X, (Kit.ground(origin)), origin.Z)
		local g1 = Vector3.new(dest.X, (Kit.ground(dest)), dest.Z)
		local delay, R = P.delay, P.radius
		local tEnd = delay + 0.9
		local blasted = false

		return function(t: number): boolean
			if t >= tEnd then
				return false
			end
			local dt = scene.dt
			if t < delay then -- tụ: điện dồn từ đất lên, mặt trống sáng dưới chân
				local k = t / delay
				scene.flat("d1", "Drum", g0 + UP * 0.05, R * (0.5 + 0.5 * k), t * 4, 0.6 * k, GOLD)
				local a = scene.rng:NextNumber() * tau
				scene.emit("StormArc", g0 + Vector3.new(cos(a) * R * 0.5, 1, sin(a) * R * 0.5), UP, 90 * dt, 3, 180, 0.9)
				scene.spark(g0 + UP * 0.4, UP, 160 * dt, 26, 40)
				scene.glow(g0 + UP * 2, k)
				return true
			end
			local s = t - delay
			local fade = 1 - span(s, 0.22, 0.75)
			if not blasted then
				blasted = true
				for i, g in { g0, g1 } do
					scene.burst(g, if i == 1 then R * 0.7 else R)
					scene.spark(g + UP, UP, 26, 38, 80, 1.3)
					scene.body(g + UP * 1.4, UP, 7, 16, 85, 1)
					scene.puff(g + UP, UP, 5, 9, 85, 1.1)
					for k = 1, 6 do -- sét chạy sát đất ra tới mép vùng nổ
						local a = k / 6 * tau + scene.seed
						local out = Vector3.new(cos(a), 0, sin(a))
						scene.emit("StormArc", g + out * R * 0.55 + UP * 0.7, out, 2, 12, 20, 1.2)
					end
				end
			end
			for i, g in { g0, g1 } do -- trống sấm: hoa văn hắt sáng trên đất
				scene.flat("d" .. i, "Drum", g + UP * 0.05, if i == 1 then R * 0.8 else R, t * (if i == 1 then 1.6 else -1.6), 0.65 * fade, GOLD)
			end
			-- cột sét đánh xuống chỗ đến, vệt sét dọc đường đi
			local strike = 1 - span(s, 0.05, 0.3)
			if strike > 0.02 then
				scene.bolt("fall1", g1 + UP * 34 + flat * -3, g1, 8, strike, 3)
				scene.bolt("fall2", g1 + UP * 34 + flat * 2, g1, 5, 0.7 * strike, 9, 0, VIOLET)
				local a, b = g0 + UP * 3, g1 + UP * 3
				scene.bolt("path1", a, b, 5, strike, 5)
				scene.bolt("path2", a, b, 3.6, 0.7 * strike, 12, 1, VIOLET)
				scene.body(a:Lerp(b, scene.rng:NextNumber()), flat, 60 * dt, 8, 60, 0.9)
			end
			local a = scene.rng:NextNumber() * tau
			scene.emit("StormArc", g1 + Vector3.new(cos(a), 0, sin(a)) * R * 0.7 * scene.rng:NextNumber() + UP * 0.8, UP, 44 * dt * fade, 2, 180, 1)
			scene.glow(g1 + UP * 3, 1.8 * fade, 30)
			return true
		end
	end,
}

return Storm
