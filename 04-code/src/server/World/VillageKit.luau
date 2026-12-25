--!strict
-- VillageKit: khối va chạm vô hình của làng chài và chợ nổi; hình là cụm mesh phía client (CountryDress, art/world/country.py).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldLayout = require(ReplicatedStorage.DBB.WorldLayout)
local PartKit = require(script.Parent.PartKit)

local VillageKit = {}

local C = PartKit.COLOR
local part, solid = PartKit.part, PartKit.solid
local SEA = WorldLayout.SeaLevel

function VillageKit.build(parent: Instance): Model
	local model = Instance.new("Model")
	model.Name = "LangChai"
	for _, house in WorldLayout.RaftHouses do
		local base = CFrame.new(house.x, SEA, house.z) * CFrame.Angles(0, house.yaw, 0)
		solid(part(model, "San", Vector3.new(20, 3, 24), base * CFrame.new(0, 0.4, 0), C.Wood))
		solid(part(model, "Nha", Vector3.new(12, 13, 13), base * CFrame.new(-2.5, 8.4, 2), C.Wood))
	end
	for _, w in WorldLayout.RaftWalks do
		local a, b = Vector3.new(w[1], SEA + 1.4, w[2]), Vector3.new(w[3], SEA + 1.4, w[4])
		solid(part(model, "CauVan", Vector3.new(3.6, 0.6, (b - a).Magnitude + 1), CFrame.lookAt(a:Lerp(b, 0.5), b), C.WoodLight))
	end
	local m = WorldLayout.Market
	local at = CFrame.new(m.x, SEA, m.z) * CFrame.Angles(0, m.yaw, 0)
	solid(part(model, "SanCho", Vector3.new(m.width, 3, m.depth), at * CFrame.new(0, 0.5, 0), C.Wood))
	for i = 1, 8 do -- quầy của tám sạp
		local side = if i <= 4 then -1 else 1
		solid(part(model, "Quay", Vector3.new(9, 3, 3), at * CFrame.new(((i - 1) % 4 - 1.5) * 16, 3.5, side * (12 - 1.3)), C.Wood))
	end
	local net = WorldLayout.LiftNet
	solid(part(model, "BeVo", Vector3.new(16, 3, 16), CFrame.new(net.x, SEA + 0.5, net.z) * CFrame.Angles(0, net.yaw, 0) * CFrame.new(0, 0, -35.5), C.Wood))
	model.Parent = parent
	return model
end

return VillageKit
