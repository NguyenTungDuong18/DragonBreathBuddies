--!strict
--!optimize 2
-- FireTornado (Lốc Lửa): hơi Lửa + hơi Gió hợp lại. Dài 4 giây, cao 40 stud, chỉ chạy ở client.
--   0,0-0,3 hai luồng hơi lao vào nhau   0,3 bùng   tới 2,5 cột lốc lửa cuộn, mỗi 0,3 giây một nhịp trúng   sau đó bung ra, tàn lửa rơi chậm
local Common = require(script.Parent.Common)
local Kit = require(script.Parent.Skill.Kit)
local Soft = require(script.Parent.Soft)

local FireTornado = {}

export type Options = { quality: string, reduced: boolean, from: { Vector3 }?, scale: number? }

local sin, cos, tau, min, floor = math.sin, math.cos, math.pi * 2, math.min, math.floor
local smooth, span, hash, outCubic = Kit.smooth, Kit.span, Kit.hash, Kit.outCubic
local UP = Vector3.yAxis
local hex = Color3.fromHex
local HOT, FLAME, DEEP, SOOT = hex("FFE9B0"), hex("FF9A3A"), hex("F0501E"), Color3.new(1, 1, 1)
local IMPACT, FIRST_HIT, HIT_EVERY, BODY_END, TOTAL = 0.3, 0.5, 0.3, 2.5, 4
local LOWER: { [string]: string } = { High = "Medium", Medium = "Light", Light = "Light", Potato = "Potato" }
local active = 0
local random = Random.new()

function FireTornado.play(position: Vector3, opts: Options)
	local quality = if Kit.LEVEL[opts.quality] then opts.quality else "Medium"
	if active >= 2 then -- từ cái thứ 3 trở đi hạ một mức để giữ khung hình
		quality = LOWER[quality]
	end
	active += 1
	local from = opts.from or {}
	local k = math.clamp(opts.scale or 1, 0.2, 3)
	local ground = Vector3.new(position.X, Kit.ground(position, 0), position.Z)
	local ctx: Kit.Ctx = { origin = ground, aim = ground, element = "Fire", quality = quality, reduced = opts.reduced == true, mine = true, seed = random:NextInteger(1, 90) }
	Kit.run(ctx, {
		meshes = {},
		start = function(scene: Kit.Scene)
			local seed = scene.seed
			local hits, burst = 0, false
			-- trục lốc uốn sóng từ gốc lên ngọn
			local function axis(h: number, t: number): Vector3
				return ground + Vector3.new(sin(3.1 * t - 3.6 * h + seed) * 3 * h, 38 * h, cos(2.7 * t - 3.2 * h + seed) * 3 * h) * k
			end
			local function wide(h: number): number
				return (2.6 + 9 * h ^ 1.5) * k
			end
			return function(t: number): boolean
				local dt = scene.dt
				if t < IMPACT then -- hai luồng hơi xoắn vào nhau
					local u = (t / IMPACT) ^ 1.35
					for i = 1, 2 do
						local start = from[i] or ground + Vector3.new(if i == 1 then -20 else 20, 6, 0)
						local e = u * u * (3 - 2 * u)
						local a = u * tau * 1.5 + i * math.pi
						local at = start:Lerp(ground + UP * 2.4, e) + Vector3.new(cos(a), 0.6 * sin(a) + 0.4, sin(a)) * (5 * sin(math.pi * u))
						local dir = ground + UP * 2 - at
						scene.core(at, dir, 90 * dt, 20, 10, 1.6)
						scene.emit(if i == 1 then "FireBody" else "WindBody", at, dir, 130 * dt, 26, 18, 1)
					end
					scene.glow(ground + UP * 3, u, 30)
					return true
				end
				if not burst then
					burst = true
					Common.kick(ground, 0.9 * k, 0.24, opts.reduced == true)
					scene.burst(ground, 13 * k)
					for i = 1, 14 do
						local a = i / 14 * tau
						local out = Vector3.new(cos(a), 0.2, sin(a))
						scene.body(ground + out * 3 * k + UP, out, 3, 46 * k, 12, 1.5 * k)
						scene.emit("Dust", ground + out * 5 * k + UP * 0.6, out, 1.4, 34 * k, 14, 1.4 * k)
					end
					scene.spark(ground + UP * 2, UP, 60, 60, 60, 2)
				end
				local s = t - IMPACT
				local grow = outCubic(min(1, s / 0.45))
				local alive = 1 - smooth(t, BODY_END - 0.1, BODY_END + 0.5)
				local loose = 1 + 1.4 * smooth(t, BODY_END, BODY_END + 0.7) -- lúc kết: bung rộng ra
				if alive > 0.02 then
					-- thành lốc: lửa bắn theo tiếp tuyến, cụm dưới nhỏ đặc, cụm trên to loãng
					for _ = 1, if scene.detail >= 2 then 5 else 2 do
						local h = scene.rng:NextNumber() ^ 0.85 * grow
						local a = scene.rng:NextNumber() * tau
						local out = Vector3.new(cos(a), 0, sin(a))
						local r = wide(h) * loose
						local along = Vector3.new(-sin(a), 0.42, cos(a)) - out * 0.12
						scene.body(axis(h, t) + out * r + UP * 0.6, along, 40 * dt * alive, (12 + 1.6 * r), 9, (1.15 + 1.15 * h) * k)
					end
					local h = scene.rng:NextNumber() * grow
					local a = scene.rng:NextNumber() * tau
					local out = Vector3.new(cos(a), 0, sin(a))
					scene.core(axis(h * 0.6, t) + UP, UP, 40 * dt * alive, 26, 12, (2.2 + 2 * h) * k) -- lõi rực dọc trục
					scene.emit("FireLick", ground + out * wide(0) * 1.6 + UP * 1.2 * k, UP + out * 0.4, 30 * dt * alive, 6, 14, 1.7 * k)
					scene.emit("WindWall", axis(h, t), UP, 26 * dt * alive, 8, 6, wide(h) * 1.35)
					scene.spark(axis(h, t) + out * wide(h), Vector3.new(-sin(a), 0.7, cos(a)), 90 * dt * alive, 34, 16, 1.8)
					scene.puff(axis(0.75 + 0.25 * h, t) + out * wide(1) * 0.8, UP + out, 26 * dt * alive, 12, 30, 2.1 * k)
					scene.emit("Dust", ground + out * 9 * k + UP * 0.6, Vector3.new(-sin(a), 0.1, cos(a)) - out * 0.4, 14 * dt * alive, 20, 14, 1.1 * k)
					-- dải lửa liền cuộn quanh, trườn từ gốc lên ngọn: nét xoáy đọc được từ xa
					local coils = 3 + 2 * scene.detail
					for i = 1, coils do
						local lap = (s * 0.75 + i / coils) % 1
						local h0, h1 = lap * 0.8 * grow, min(1, lap * 0.8 + 0.2) * grow
						local a0 = 7.4 * t + i * 2.4 + h0 * 6
						local function on(at: number, angle: number): (Vector3, Vector3)
							return axis(at, t) + Vector3.new(cos(angle), 0, sin(angle)) * wide(at) * loose * 1.18 + UP * 0.8, Vector3.new(-sin(angle), 0.4, cos(angle))
						end
						local p, d0 = on(h0, a0)
						local q, d1 = on(h1, a0 + 2.3)
						local pull = wide(h0) * loose * 1.15
						scene.soft.beam("coil" .. i, p, q, { tex = "Stream", w0 = (2.4 + 4 * h0) * k, w1 = (3 + 5 * h1) * k, clear = 1 - 0.85 * sin(math.pi * lap) * alive * scene.fade, color = if i % 3 == 0 then HOT elseif i % 3 == 1 then FLAME else DEEP, bright = 1.6, repeats = 16, offset = -t * 3 + i * 0.3, bow0 = d0 * pull, bow1 = d1 * pull, soft0 = true, soft1 = true, z = 2 })
					end
				end
				-- dưới chân: vết cháy, hoa văn trống rực, bụi xoáy
				local floorFade = 1 - smooth(t, 3, 3.8)
				scene.flat("scorch", "Scorch", ground + UP * 0.02, 12 * k * grow, seed, 0.95 * floorFade, SOOT, 0.2)
				scene.flat("drum", "Drum", ground + UP * 0.08, 14 * k * grow, 0.9 * s, 0.7 * smooth(s, 0, 0.1) * (1 - smooth(t, 2.2, 3)), FLAME)
				scene.flat("swirl", "Swirl", ground + UP * 0.05, 17 * k * grow, -3 * s, 0.55 * alive, FLAME, 0.6)
				-- mỗi 0,3 giây một nhịp trúng: lửa phụt lên ở một chỗ quanh chân
				while hits < 7 and t >= FIRST_HIT + hits * HIT_EVERY do
					hits += 1
					local a = hits * 2.39996 + seed
					local at = ground + Vector3.new(cos(a), 0, sin(a)) * 9.5 * k + UP * 0.8
					scene.body(at, UP, 7, 24 * k, 30, 1.1 * k)
					scene.spark(at, UP, 14, 36, 50, 1.6)
					scene.soft.emit("FireGroundRing", at, UP, 1, 0.1, 0, 7 * k, true)
				end
				-- dư âm: tàn lửa rơi chậm
				if t > 2.3 and t < 3.5 then
					local h, a = scene.rng:NextNumber(), scene.rng:NextNumber() * tau
					local out = Vector3.new(cos(a), 0, sin(a))
					scene.emit("Ash", ground + out * (4 + 14 * hash(floor(t * 60), 2)) * k + UP * (6 + 26 * h) * k, out - UP * 0.4, 70 * dt, 5, 40, 1.4)
				end
				scene.glow(axis(0.25, t), (1.5 + 0.2 * sin(19 * t)) * span(t, IMPACT, IMPACT + 0.15) * (1 - smooth(t, 2.4, 3.6)), 48 * k)
				return t < TOTAL
			end
		end,
	}, function()
		active -= 1
	end)
end

function FireTornado.preload()
	Soft.warm({ "FireBody", "FireCore", "FireBit", "FireLick", "FireSmoke", "WindWall", "WindBody" })
end

return FireTornado
