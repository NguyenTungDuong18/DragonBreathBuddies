--!strict
--!optimize 2
-- MountFx: hiệu ứng lúc lên và xuống rồng. Thiếu niên nhẹ, Trưởng thành nặng và uy.
--   MountFx.play(kind, cf, element, { quality, reduced })
--   YouthHop, AdultLeap, Dismount: cf = chỗ chân người đứng.  YouthSit: cf = mặt yên.
--   AdultLand: cf = mặt đất dưới rồng (nếu đưa cf của yên thì tự tìm mặt đất trong 16 stud).  AdultRoar: cf = miệng rồng, LookVector = hướng gầm.
local Common = require(script.Parent.Common)
local Kit = require(script.Parent.Skill.Kit)
local Soft = require(script.Parent.Soft)

local MountFx = {}

export type Options = { quality: string, reduced: boolean }

local sin, cos, tau = math.sin, math.cos, math.pi * 2
local smooth, outCubic = Kit.smooth, Kit.outCubic
local UP = Vector3.yAxis
local SECONDS: { [string]: number } = { YouthHop = 0.5, YouthSit = 0.5, AdultLeap = 0.9, AdultLand = 1.3, AdultRoar = 1.1, Dismount = 0.5 }
local KICK: { [string]: number } = { AdultLeap = 0.25, AdultLand = 0.6, AdultRoar = 0.45 }

function MountFx.play(kind: string, cf: CFrame, element: string, opts: Options)
	local seconds = SECONDS[kind]
	if not seconds then
		warn("[Vfx] MountFx không có kiểu " .. tostring(kind))
		return
	end
	local el = if Kit.PALETTE[element] then element else "Fire"
	local at = cf.Position
	if kind ~= "YouthSit" and kind ~= "AdultRoar" then
		at = Vector3.new(at.X, Kit.ground(at, 0), at.Z)
	end
	local look = cf.LookVector
	Kit.run({ origin = at, aim = at, element = el, quality = opts.quality, reduced = opts.reduced == true, mine = true, seed = math.random(1, 90) }, {
		meshes = {},
		start = function(scene: Kit.Scene)
			local colors = Soft.HUE[el]
			local begun, waves = false, 0
			-- bụi và khí tỏa tròn sát đất
			local function skirt(n: number, radius: number, size: number)
				for i = 1, n do
					local a = i / n * tau + scene.seed
					local out = Vector3.new(cos(a), 0.15, sin(a))
					scene.emit("Dust", at + out * radius * 0.25 + UP * 0.4, out, 1.6, radius * 2.6, 14, size)
				end
			end
			return function(t: number): boolean
				local first = not begun
				begun = true
				if kind == "AdultRoar" then -- sóng gầm: vòng khí nối nhau lao ra trước miệng
					while waves < 5 and t >= 0.1 * waves do
						waves += 1
						scene.soft.emit(el .. "GroundRing", at + look * 2, look, 1, 46, 0, 3 + 1.6 * waves, true)
						scene.body(at + look, look, 3, 40, 14, 0.7)
						scene.puff(at + look, look, 2, 26, 22, 0.7)
					end
					if first then
						scene.spark(at + look, look, 26, 44, 24, 1.4)
						scene.core(at + look, look, 4, 6, 40, 2.4)
					end
					scene.glow(at + look * 6, 1.4 * (1 - smooth(t, 0.2, 1)), 28)
				elseif kind == "AdultLand" or kind == "AdultLeap" then
					local big = kind == "AdultLand"
					local R = if big then 12 else 6
					local n = if big then 12 else 6
					if first then
						scene.burst(at, R)
						skirt(if big then 16 else 9, R, if big then 1.3 else 0.8)
						scene.spark(at + UP * 0.5, UP, if big then 44 else 20, if big then 40 else 26, 78, 1.4)
						for i = 1, n do
							local a = i / n * tau
							local out = Vector3.new(cos(a), 0.2, sin(a))
							scene.body(at + out * R * 0.25 + UP * 0.7, out, 2, R * 2.4, 12, if big then 0.95 else 0.6)
						end
					end
					scene.flat("drum", "Drum", at + UP * 0.06, R * outCubic(math.min(1, t / 0.25)), 1.2 * t, 0.75 * (1 - smooth(t, 0.35, seconds)), colors[2])
					scene.glow(at + UP * 3, (if big then 1.5 else 0.9) * (1 - smooth(t, 0.1, 0.7)), 28)
				elseif first then -- nhảy lên, ngồi phịch, xuống rồng: một vòng khí nhỏ và ít bụi
					scene.soft.emit(el .. "GroundRing", at + UP * 0.2, UP, 1, 0.1, 0, 3.4, true)
					scene.emit(el .. "Mote", at + UP * 0.4, UP, 12, 13, 70)
					if kind ~= "YouthSit" then
						skirt(6, 2.4, 0.4)
					end
				end
				return t < seconds
			end
		end,
	})
	local kick = KICK[kind]
	if kick then
		Common.kick(at, kick, 0.26, opts.reduced == true)
	end
end

function MountFx.preload(element: string, _adult: boolean?)
	Soft.warm({ element .. "GroundRing", element .. "Mote", "Dust" })
end

return MountFx
