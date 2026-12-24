--!strict
-- MountFx: hiệu ứng lúc lên và xuống rồng. Thiếu niên nhẹ và nghịch, Trưởng thành nặng và uy.
--   MountFx.play(kind, cf, element, { quality, reduced })
--   YouthHop, AdultLeap, Dismount: cf = chỗ chân người đứng.  YouthSit: cf = mặt yên.
--   AdultLand: cf = mặt đất dưới rồng (nếu đưa cf của yên thì tự tìm mặt đất trong 16 stud).  AdultRoar: cf = miệng rồng, LookVector = hướng gầm.
local Workspace = game:GetService("Workspace")

local Common = require(script.Parent.Common)
local Moment = require(script.Parent.Moment)
local MomentChoreo = require(script.Parent.MomentChoreo)

local MountFx = {}

export type Options = Moment.Options

local SPARKS: { [string]: { { number } } } = {
	YouthHop = { { 0, 10, 0.5 } }, YouthSit = { { 0, 12, 0.5 } },
	AdultLeap = { { 0, 30, 1 } }, AdultLand = { { 0, 60, 1 }, { 0.12, 30, 2 } }, AdultRoar = { { 0.05, 34, 0 } },
}

local function floorUnder(position: Vector3): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { Common.getFolder() }
	for _, player in game:GetService("Players"):GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	local hit = Workspace:Raycast(position + Vector3.new(0, 1, 0), Vector3.new(0, -17, 0), params)
	return if hit then hit.Position else position
end

function MountFx.play(kind: string, cf: CFrame, element: string, opts: Options)
	local seconds = MomentChoreo.MOUNT[kind]
	if not seconds then
		warn("[Vfx] MountFx không có kiểu " .. tostring(kind))
		return
	end
	local position = if kind == "YouthSit" or kind == "AdultRoar" then cf.Position else floorUnder(cf.Position)
	local look = cf.LookVector
	local adult = string.sub(kind, 1, 5) == "Adult"
	local kick = MomentChoreo.MOUNT_KICK[kind]
	Moment.play({
		element = element, seconds = seconds, yaw = math.atan2(-look.X, -look.Z),
		meshes = MomentChoreo.meshes(if adult then "Adult" else "Youth", element),
		draw = function(t, frame, stage)
			MomentChoreo.mount(kind, t, frame, stage :: any)
		end,
		origin = function()
			return position
		end,
		colors = Moment.COLORS[element] or Moment.COLORS.Fire,
		sparks = SPARKS[kind],
		kick = if kick then { 0, kick } else nil,
		light = if adult then function(t: number): number
			return math.clamp(t * 12, 0, 1) * math.clamp(1 - t / 0.7, 0, 1)
		end else nil,
	}, opts)
end

-- Gọi khi rồng vừa hiện để lần lên đầu tiên không thiếu mảnh
function MountFx.preload(element: string, adult: boolean?)
	Common.need(MomentChoreo.meshes(if adult == false then "Youth" else "Adult", element))
end

return MountFx
