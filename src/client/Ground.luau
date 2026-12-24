--!strict
-- Ground: dò mặt đất và vách đá. Chỉ tính sân, đảo và Terrain, bỏ qua nhân vật, rồng và nước.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.DBB.Config)

local Ground = {}

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.IgnoreWater = true
local SHORE = Config.World.SeaLevel - 0.6 -- thấp hơn mức này là đáy biển

-- Gọi thỉnh thoảng, vì sân và thế giới có thể tới sau
function Ground.refresh()
	local list: { Instance } = { Workspace.Terrain }
	for _, name in { "DBBYard", "DBBWorld" } do
		local item = Workspace:FindFirstChild(name)
		if item then
			table.insert(list, item)
		end
	end
	params.FilterDescendantsInstances = list
end

-- Cao độ mặt đất khô bên dưới, nil nếu là biển hoặc quá sâu
function Ground.below(position: Vector3, depth: number): number?
	local hit = Workspace:Raycast(position, Vector3.new(0, -depth, 0), params)
	return if hit and hit.Position.Y > SHORE then hit.Position.Y else nil
end

-- Vách đứng phía trước (mặt đất nghiêng không tính)
function Ground.wall(position: Vector3, move: Vector3): { normal: Vector3, distance: number }?
	local hit = Workspace:Spherecast(position, 2.5, move, params)
	if hit and hit.Normal.Y < 0.6 then
		return { normal = hit.Normal, distance = hit.Distance }
	end
	return nil
end

return Ground
