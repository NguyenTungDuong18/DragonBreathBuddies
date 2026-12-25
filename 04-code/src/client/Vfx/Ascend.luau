--!strict
--!optimize 2
-- Ascend: tiến hóa của rồng, dài 5,4 giây: gom khí, bão nguyên tố cuộn quanh, bóng rồng lớn bằng ánh sáng bơi vòng rồi lao vào, bùng nổ lộ thân mới, tiếng gầm.
--   local moment = Ascend.play(getCFrame, element, { quality, reduced })
--   getCFrame: tư thế rồng mỗi khung (điểm bàn chân). moment.reveal = 3,1: đúng lúc này đổi sang thân Trưởng thành.
--   Rồng nên nhấc lên theo Ascend.lift(giây kể từ lúc play); không nhấc thì hiệu ứng vẫn đúng.
local Common = require(script.Parent.Common)
local Kit = require(script.Parent.Skill.Kit)
local Soft = require(script.Parent.Soft)

local Ascend = {}

export type Options = { quality: string, reduced: boolean }
export type Result = { reveal: number, duration: number }

local sin, cos, tau, max, min = math.sin, math.cos, math.pi * 2, math.max, math.min
local smooth, span, outCubic = Kit.smooth, Kit.span, Kit.outCubic
local UP = Vector3.yAxis
local REVEAL, TIME = 3.1, 5.4
Ascend.REVEAL = REVEAL

-- độ cao gợi ý cho rồng: nhấc lên, lơ lửng, đáp nhẹ sau khi lộ thân mới
function Ascend.lift(t: number): number
	return (6.5 * smooth(t, 0.35, 1.7) + 0.5 * sin(2.4 * t) * smooth(t, 1.2, 1.8)) * (1 - smooth(t, 3.6, 4.7))
end

function Ascend.play(getCFrame: () -> CFrame, element: string, opts: Options): Result
	local ok, first = pcall(getCFrame)
	local ground = if ok then first.Position else Vector3.zero
	local height = 0
	local el = if Kit.PALETTE[element] then element else "Fire"
	local colors = Soft.HUE[el]
	Kit.run({ origin = ground, aim = ground, element = el, quality = opts.quality, reduced = opts.reduced == true, mine = true, seed = math.random(1, 90) }, {
		meshes = {},
		start = function(scene: Kit.Scene)
			local revealed = false
			local roars = 0
			local function rand(): number
				return scene.rng:NextNumber()
			end
			return function(t: number): boolean
				local dt = scene.dt
				local good, cf = pcall(getCFrame)
				if good then -- theo rồng sát theo phương ngang, còn mặt trống nằm yên dưới đất
					height = math.clamp(cf.Position.Y - ground.Y, 0, 14)
					ground = Vector3.new(cf.Position.X, ground.Y, cf.Position.Z)
				end
				local mid = ground + UP * (height + 4.5) -- tâm thân rồng
				if t < REVEAL then
					local k = t / REVEAL
					local tight = smooth(t, 2.5, REVEAL)
					-- a. mặt trống hiện dưới chân, quay mỗi lúc một nhanh; bụi xoáy
					scene.flat("drum", "Drum", ground + UP * 0.07, 11 * outCubic(span(t, 0.05, 0.9)), 0.4 * t + 0.5 * t * t, 0.8 * smooth(t, 0, 0.3), colors[2])
					scene.flat("swirl", "Swirl", ground + UP * 0.04, 15 * (1 - 0.4 * tight), -1.2 * t - 0.6 * t * t, 0.5 * smooth(t, 0.3, 1), colors[3], 0.7)
					-- khí khắp nơi bị hút về
					for _ = 1, 2 do
						local a = rand() * tau
						local from = mid + Vector3.new(cos(a), 0.9 * rand() - 0.5, sin(a)) * (15 + 5 * rand())
						scene.emit(el .. "Mote", from, mid - from, (24 + 60 * k) * dt, 20 + 14 * k, 5, 1.6)
					end
					-- b. bão nguyên tố: ba luồng cuộn quanh thân, siết lại dần
					local storm = smooth(t, 0.45, 0.8)
					for i = 1, 3 do
						local h = rand()
						local a = (2.4 * t + 0.8 * t * t) + i * tau / 3 + h * 5
						local r = (7.5 + 3 * sin(math.pi * h)) * (1 - 0.5 * tight)
						local out = Vector3.new(cos(a), 0, sin(a))
						local at = ground + out * r + UP * (0.6 + (height + 13) * h)
						local along = Vector3.new(-sin(a), 0.35, cos(a)) - out * 0.35
						scene.body(at, along, 52 * dt * storm, 16 + 10 * k, 10, 1.15)
						scene.spark(at, along, 22 * dt * storm, 22, 16, 1.3)
						if i == 1 then
							scene.puff(at, along, 14 * dt * storm, 10, 20, 1)
						end
					end
					if el == "Storm" and t > 0.8 then
						local a = math.floor(t * 7) * 2.4
						scene.bolt("arc", mid + Vector3.new(cos(a), 0.6, sin(a)) * 9, mid, 4, 0.8 * storm, 4)
					end
					-- kén sáng phồng theo nhịp tim rồi nuốt trọn thân để đổi model
					local cocoon = smooth(t, 0.9, 2.8)
					scene.emit(el .. "Cocoon", mid, UP, (10 + 60 * tight) * dt * cocoon, 1, 180, (1.1 + 2.6 * cocoon + 0.3 * sin(5.5 * t)) * (1 + 1.1 * tight))
					scene.emit(el .. "Haze", mid, UP, 20 * dt * cocoon, 5, 180, 1.1 + tight)
					-- c. bóng rồng lớn bằng ánh sáng bơi quanh kén, cuối cùng lao vào
					if t > 1.15 then
						local dive = smooth(t, 2.7, REVEAL)
						for j = 0, if scene.detail >= 2 then 5 else 2 do
							local u = t - 0.045 * (j + rand())
							local a = 3.2 * (u - 1.15) + 1.1 * (u - 1.15) ^ 2
							local r = (11 + 1.4 * sin(6 * u)) * (1 - 0.9 * dive)
							local at = mid + Vector3.new(cos(a) * r, 2.6 * sin(2.3 * u) * (1 - dive) + 2, sin(a) * r)
							local along = Vector3.new(-sin(a), 0.4 * cos(2.3 * u), cos(a))
							scene.emit(el .. "Halo", at, along, 34 * dt, 5, 10, 1.25 - 0.13 * j)
							if j == 0 then
								scene.core(at, along, 50 * dt, 10, 10, 2.4)
								scene.body(at, along, 40 * dt, 12, 25, 1.1)
							end
						end
					end
					scene.glow(mid, 0.4 + 1.1 * k, 24 + 14 * k)
					return true
				end

				-- d. bung: lóe, vòng khí, nổ theo hệ, cột trời
				local q = t - REVEAL
				if not revealed then
					revealed = true
					Common.kick(ground, 0.9, 0.26, opts.reduced == true)
					scene.burst(ground, 24)
					scene.soft.emit(el .. "GroundRing", ground + UP * (height + 3), UP, 1, 0.1, 0, 22, true)
					for i = 1, 16 do
						local a = i / 16 * tau
						local out = Vector3.new(cos(a), 0.12, sin(a))
						scene.body(ground + out * 4 + UP * 1.2, out, 3, 52, 12, 1.5)
						scene.emit("Dust", ground + out * 6 + UP * 0.6, out, 1.5, 38, 14, 1.6)
					end
					scene.emit(el .. "Cocoon", mid, UP, 9, 1, 180, 7.5)
					scene.core(mid, UP, 8, 8, 180, 4.5)
					scene.emit(el .. "Haze", mid, UP, 16, 26, 180, 1.8)
					scene.spark(mid, UP, 80, 60, 180, 2)
					scene.emit(el .. "Mote", mid, UP, 60, 44, 90, 2.4)
				end
				local fade = 1 - smooth(q, 0.7, 1.9)
				scene.flat("drum", "Drum", ground + UP * 0.07, 14 + 8 * outCubic(min(1, q / 0.5)), 6 + 0.5 * q, 0.9 * (1 - smooth(q, 0.6, 1.6)), colors[1])
				scene.pillar("sky", ground, 70 * outCubic(span(q, 0, 0.3)) + 6, 7 * (1 - 0.6 * smooth(q, 0.2, 1.8)), fade, colors)
				-- tàn sáng rơi lả tả quanh thân mới
				local a = rand() * tau
				scene.emit(el .. "Mote", ground + Vector3.new(cos(a), 0, sin(a)) * 12 * rand() + UP * (6 + 14 * rand()), -UP, 60 * dt * (1 - smooth(q, 1.4, 2.2)), 3, 60, 1.6)
				-- e. tiếng gầm: ba vòng khí lan quanh thân ở giây 4,1
				while roars < 3 and t >= 4.05 + 0.13 * roars do
					roars += 1
					scene.soft.emit(el .. "GroundRing", mid + UP * (1.2 * roars), UP, 1, 0.1, 0, 20 + 5 * roars, true)
					scene.emit("Dust", ground + UP * 0.5, UP, 6, 40, 86, 1.4)
				end
				scene.glow(mid, max(1.8 * (1 - smooth(q, 0, 1.6)), 0), 40)
				return t < TIME
			end
		end,
	})
	return { reveal = REVEAL, duration = TIME }
end

function Ascend.preload(element: string)
	Soft.warm({ element .. "Halo", element .. "Haze", element .. "Mote", element .. "Body", element .. "GroundRing" })
end

return Ascend
