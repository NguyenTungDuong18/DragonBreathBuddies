--!strict
-- IsleGates: mỗi đảo một cổng tre ở chỗ đặt chân, thêm một cổng ở Sảnh; chạm vào thì mở bản đồ chọn nơi tới.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local WorldLayout = require(ReplicatedStorage.DBB.WorldLayout)
local YardLayout = require(ReplicatedStorage.DBB.YardLayout)
local BamGate = require(script.Parent.BamGate)

local IsleGates = {}

local LABEL = { vi = "Đi đảo khác", en = "Other Islands" }

function IsleGates.build()
	for id, a in WorldLayout.Arrivals do -- cổng đứng sau lưng người vừa tới, quay mặt về họ
		local at = Vector3.new(a.x, a.y, a.z)
		local back = at - Vector3.new(math.sin(a.yaw), 0, math.cos(a.yaw)) * 12
		if WorldLayout.Arrivals[id].y > WorldLayout.SeaLevel + 2.5 then
			back = Vector3.new(back.X, (WorldLayout.landHeight(back.X, back.Z)) + WorldLayout.TerrainBias, back.Z)
		end
		BamGate.new(id, CFrame.lookAt(back, Vector3.new(at.X, back.Y, at.Z)), Workspace, { label = LABEL })
	end
	local g = YardLayout.IsleGate
	BamGate.new("Sanh", CFrame.lookAt(Vector3.new(g.x, -0.5, g.z), Vector3.new(0, -0.5, 0)), Workspace, { label = LABEL })
end

return IsleGates
