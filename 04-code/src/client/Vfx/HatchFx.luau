--!strict
-- HatchFx: trứng nở. crack 3 lần (sáng dần), burst (0,6 giây ánh độ hiếm rồi vỏ bung), pillar cho Huyền thoại trở lên.
--   cf = chân trứng (đáy trứng chạm bệ), trứng cao khoảng 4 stud. Vỏ bung ở giây HatchFx.BURST_AT sau khi gọi burst: lúc đó gọi EggView:Open().
local Moment = require(script.Parent.Moment)
local MomentChoreo = require(script.Parent.MomentChoreo)

local HatchFx = {}

export type Options = Moment.Options

HatchFx.BURST_AT = MomentChoreo.BURST_AT
HatchFx.PILLAR_TIME = MomentChoreo.PILLAR_TIME

local function colorsOf(rarity: string): { Color3 }
	if rarity == "Mythic" then
		return { Color3.fromHex("FFFFFF"), Color3.fromHex("FFC247"), Color3.fromHex("8EE07A"), Color3.fromHex("5CC8F5"), Color3.fromHex("B48CFF") }
	end
	local c = MomentChoreo.RARITY[rarity] or MomentChoreo.RARITY.Common
	local color = Color3.new(c[1], c[2], c[3])
	return { color:Lerp(Color3.new(1, 1, 1), 0.6), color, color }
end

local function still(position: Vector3): (number) -> Vector3
	return function()
		return position
	end
end

function HatchFx.crack(cf: CFrame, element: string, rarity: string, step: number, opts: Options)
	step = math.clamp(math.floor(step), 1, 3)
	Moment.play({
		element = element, seconds = MomentChoreo.CRACK_TIME, yaw = 0,
		meshes = MomentChoreo.meshes("Hatch", element),
		draw = function(t, frame, stage)
			MomentChoreo.crack(t, step, rarity, frame, stage :: any)
		end,
		origin = still(cf.Position), colors = colorsOf(rarity),
		sparks = { { 0, 6 + 5 * step, 2 } },
		light = function(t)
			return (0.3 + 0.2 * step) * math.clamp(t * 9, 0, 1) * math.clamp(1 - t / 0.8, 0, 1)
		end,
	}, opts)
end

function HatchFx.burst(cf: CFrame, element: string, rarity: string, opts: Options)
	local at = MomentChoreo.BURST_AT
	Moment.play({
		element = element, seconds = at + MomentChoreo.BURST_TIME, yaw = 0,
		meshes = MomentChoreo.meshes("Hatch", element),
		draw = function(t, frame, stage)
			MomentChoreo.burst(t, rarity, frame, stage :: any)
		end,
		origin = still(cf.Position), colors = colorsOf(rarity),
		sparks = { { at * 0.3, 8, 2 }, { at, 60, 2 } },
		light = function(t)
			return math.clamp(t / at, 0, 1) * math.clamp(1 - (t - at) / 0.9, 0, 1)
		end,
	}, opts)
end

-- Cột sáng 7 giây cho cả vùng thấy. Kiểu hiếm thấp thì bỏ qua.
function HatchFx.pillar(position: Vector3, rarity: string, opts: Options)
	if rarity ~= "Legendary" and rarity ~= "Mythic" then
		return
	end
	Moment.play({
		element = "Fire", seconds = MomentChoreo.PILLAR_TIME, yaw = 0,
		meshes = MomentChoreo.meshes("Pillar", "Fire"),
		draw = function(t, frame, stage)
			MomentChoreo.pillar(t, rarity, frame, stage :: any)
		end,
		origin = still(position), colors = colorsOf(rarity),
		sparks = { { 0.1, 30, 1 }, { 1.2, 20, 1 }, { 2.4, 20, 1 }, { 3.6, 20, 1 } },
	}, opts)
end

-- Gọi trước khi mở cảnh ấp trứng để cú nứt đầu tiên không thiếu mảnh
function HatchFx.preload(element: string)
	local Common = require(script.Parent.Common)
	Common.need(MomentChoreo.meshes("Hatch", element))
	Common.need({ "VfxCrown", "VfxPillar" })
end

return HatchFx
