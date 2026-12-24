--!strict
-- Ascend: tiến hóa lên Trưởng thành ở cấp 25, dài 5,4 giây.
--   local moment = Ascend.play(getCFrame, element, { quality, reduced })
--   getCFrame: tư thế rồng mỗi khung (điểm bàn chân). moment.reveal = 3,1: đúng lúc này đổi sang thân Trưởng thành.
--   Rồng nên nhấc lên theo Ascend.lift(giây kể từ lúc play); không nhấc thì hiệu ứng vẫn đúng.
local Common = require(script.Parent.Common)
local Moment = require(script.Parent.Moment)
local MomentChoreo = require(script.Parent.MomentChoreo)

local Ascend = {}

export type Options = Moment.Options
export type Result = { reveal: number, duration: number }

Ascend.REVEAL = MomentChoreo.REVEAL
Ascend.lift = MomentChoreo.lift

function Ascend.play(getCFrame: () -> CFrame, element: string, opts: Options): Result
	local reveal = MomentChoreo.REVEAL
	local ok, first = pcall(getCFrame)
	local ground = if ok then first.Position else Vector3.zero
	local look = if ok then first.LookVector else -Vector3.zAxis
	local height = 0
	Moment.play({
		element = element, seconds = MomentChoreo.ASCEND_TIME, yaw = math.atan2(-look.X, -look.Z),
		meshes = MomentChoreo.meshes("Ascend", element),
		draw = function(t, frame, stage)
			MomentChoreo.ascend(t, height, frame, stage :: any, Common.META)
		end,
		origin = function()
			local good, cf = pcall(getCFrame)
			if good then
				-- theo rồng sát theo phương ngang, còn mặt trống nằm yên dưới đất
				height = math.clamp(cf.Position.Y - ground.Y, 0, 14)
				ground = Vector3.new(cf.Position.X, ground.Y, cf.Position.Z)
			end
			return ground
		end,
		colors = Moment.COLORS[element] or Moment.COLORS.Fire,
		sparks = { { 0.4, 14, 1 }, { 1.0, 16, 3 }, { 1.6, 18, 5 }, { 2.2, 20, 7 }, { reveal, 90, 9 }, { reveal + 0.15, 60, 6 }, { 4.1, 30, 8 } },
		kick = { reveal, 0.9 },
		light = function(t)
			return if t < reveal then 0.6 * (t / reveal) else math.clamp(1 - (t - reveal) / 1.6, 0, 1)
		end,
	}, opts)
	return { reveal = reveal, duration = MomentChoreo.ASCEND_TIME }
end

function Ascend.preload(element: string)
	Common.need(MomentChoreo.meshes("Ascend", element))
end

return Ascend
