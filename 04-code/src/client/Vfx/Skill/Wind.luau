--!strict
--!native
--!optimize 2
-- Chiêu Gió. Lưỡi Gió: ba nhát khí nén cong xuyên thẳng, xé sương kéo theo. Bão Cuốn: phễu khí cuốn bụi, lá tre, hút quái vào tâm.
local Kit = require(script.Parent.Kit)

local smooth, span, outCubic = Kit.smooth, Kit.span, Kit.outCubic
local sin, cos, tau, min, floor = math.sin, math.cos, math.pi * 2, math.min, math.floor
local UP = Vector3.yAxis
local hex = Color3.fromHex
local PALE, JADE = hex("EAFFF6"), hex("8FE0C6")

local Wind = {}

Wind.WindBlade = {
	element = "Wind",
	meshes = {},
	start = function(scene: Kit.Scene, P: { [string]: number })
		local ctx = scene.ctx
		local origin = ctx.origin
		local dir = Kit.aimFrom(origin, ctx.aim, P.range)
		local right, up = Kit.basis(dir)
		local gather = P.windup or 0.1
		local fly = P.range / P.speed
		local blades, gap = P.count, P.gap
		local lanes: { { Kit.Hit } } = {}
		for i = 1, blades do
			lanes[i] = scene.hits(origin, dir, P.range + 4)
		end
		local ended: { [number]: boolean } = {}
		local tEnd = gather + (blades - 1) * gap + fly + 0.3

		return function(t: number): boolean
			if t >= tEnd then
				return false
			end
			local dt = scene.dt
			if t < gather + 0.05 then -- tụ: khí cuộn quanh miệng
				local m = scene.mouth() + dir * 1.4
				scene.emit("WindGust", m, dir, 60 * dt, 6, 6, 0.7)
				scene.body(m, dir, 40 * dt, 5, 60, 0.4)
			end
			for i = 1, blades do
				local lt = t - (gather + (i - 1) * gap)
				if lt > 0 and lt < fly + 0.16 then
					local d = min(P.range, 1.5 + P.speed * lt)
					local pos = origin + dir * d
					local vis = smooth(lt, 0, 0.04) * (1 - smooth(lt, fly - 0.03, fly + 0.14))
					local roll = (i - (blades + 1) / 2) * 0.85
					local axis = up * cos(roll) + right * sin(roll)
					local half = P.width * 0.85
					-- lưỡi: hai dải khí nén cong ra sau, lõi sáng mảnh và quầng khí dày
					local tipA, tipB = pos + axis * half - dir * half * 0.9, pos - axis * half - dir * half * 0.9
					local lead0, lead1 = (dir * 1.3 - axis * 0.55) * half * 0.75, (-dir * 1.3 - axis * 0.55) * half * 0.75
					scene.soft.beam("edge" .. i, tipA, tipB, { tex = "Stream", w0 = 1.3, w1 = 1.3, clear = 1 - 0.95 * vis * scene.fade, color = PALE, bright = 2, repeats = 12, offset = t * 5, bow0 = lead0, bow1 = lead1, soft0 = true, soft1 = true, z = 0.3 })
					scene.soft.beam("haze" .. i, tipA - dir * 0.9, tipB - dir * 0.9, { tex = "Stream", w0 = 5, w1 = 5, clear = 1 - 0.75 * vis * scene.fade, color = JADE, bright = 1.2, repeats = 9, offset = t * 3, bow0 = lead0, bow1 = lead1, soft0 = true, soft1 = true })
					if lt < fly then
						local at = pos
						for _ = 1, 3 do
							local r = (scene.rng:NextNumber() * 2 - 1) * half
							at = pos + axis * r - dir * (0.9 * half * (r / half) ^ 2 + 1 + P.speed * dt * scene.rng:NextNumber())
							scene.body(at, dir, 60 * dt, P.speed * 0.3, 14, 0.7)
						end
						scene.emit("WindGust", pos - dir, dir, 26 * dt, P.speed * 0.3, 4, 0.9)
						scene.puff(at, UP, 16 * dt, 3, 80, 0.5)
						scene.spark(pos - dir, -dir, 24 * dt, 14, 50, 1.2)
						scene.flow("wake" .. i, pos - dir, pos - dir * min(d, 16), 3, 1.2, 0.5 * vis, JADE, t * 4)
					end
					scene.strike(lanes[i], d, function(p) -- cắt: khí tóe ra hai phía theo nhát chém
						scene.body(p, axis, 3, 20, 16, 0.45)
						scene.body(p, -axis, 3, 20, 16, 0.45)
						scene.emit("WindGust", p, dir, 2, 3, 10, 0.8)
						scene.spark(p, UP, 2, 12, 70)
					end)
					if lt >= fly and not ended[i] then
						ended[i] = true
						scene.body(pos, dir, 5, 14, 60, 0.7)
						scene.emit("WindGust", pos, dir, 2, 8, 10, 1)
					end
				end
			end
			return true
		end
	end,
}

Wind.WindVortex = {
	element = "Wind",
	meshes = {},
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
		local ticked, tickAt = 0, -10

		return function(t: number): boolean
			local dt = scene.dt
			local v = t - dash
			if v >= life + 0.45 then
				return false
			end
			if t < dash + 0.15 then -- tụ: luồng gió từ chỗ đứng xộc vào tâm bão
				local head = origin:Lerp(center + UP * 1.2, outCubic(min(1, t / dash)))
				scene.body(head, center - origin, 90 * dt, 14, 20, 0.7)
				scene.flow("dash", head, head:Lerp(origin, 0.7 * (1 - smooth(t, dash * 0.6, dash + 0.15))), 3, 1.4, 0.5 * (1 - smooth(t, dash * 0.7, dash + 0.15)), PALE, t * 4)
			end
			if v <= 0 then
				return true
			end
			local grow = smooth(v, 0, 0.3)
			local amp = grow * (1 - smooth(v, life, life + 0.45))
			scene.funnel(center, 13 * grow, 2, R * 0.58, amp, v)
			-- vùng hút: bụi xoáy sát đất đúng bán kính, mỗi nhịp một vòng thu vào tâm
			scene.flat("ground", "Swirl", center + UP * 0.06, R * (0.5 + 0.55 * grow), -v * 2.6, 0.5 * amp, JADE, 0.5)
			local tickNow = min(P.ticks, floor(v / tickEvery))
			if tickNow > ticked and v < life then
				ticked, tickAt = tickNow, v
				for k = 1, 8 do
					local a = k / 8 * tau + scene.seed + ticked
					local rim = center + Vector3.new(cos(a), 0.07, sin(a)) * R * 0.9
					scene.body(rim, center - rim, 3, 34, 8, 0.6)
					scene.puff(rim, center - rim, 1, 22, 12, 0.7)
				end
			end
			local age = v - tickAt
			if age < 0.45 then
				scene.flat("pulse", "Ring", center + UP * 0.12, R * 1.2 * (1 - 0.8 * span(age, 0, 0.45)), v, 0.6 * smooth(age, 0, 0.08) * (1 - smooth(age, 0.25, 0.45)) * amp, PALE)
			end
			if v < life then -- lá, bụi bị cuốn từ mép vào
				for _ = 1, 2 do
					local a = scene.rng:NextNumber() * tau
					local out = Vector3.new(cos(a), 0, sin(a))
					local spin = Vector3.new(-sin(a), 0, cos(a))
					scene.spark(center + out * R * 0.85 + UP * scene.rng:NextNumber() * 4, spin * 1.2 - out + UP * 0.35, 13 * dt, 24, 14, 1.1)
				end
			end
			scene.glow(center + UP * 4, 0.5 * amp)
			return true
		end
	end,
}

return Wind
