--!strict
-- TerraceDress: ruộng bậc thang Mù Cang Chải dựng bằng khối thật trên sườn TerraceSlope (WorldLayout):
-- tường bờ đất sẫm có mép cỏ chạy theo đường đồng mức, mặt ruộng phẳng (nước phản chiếu trời, lúa xanh, lúa chín).
-- Chỉ để nhìn (không va chạm): va chạm là khối vô hình do server dựng (WorldBuilder.buildTerraces).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local WorldLayout = require(ReplicatedStorage.DBB.WorldLayout)

local TerraceDress = {}

local EARTH = Color3.fromRGB(150, 102, 66)
local LIP = Color3.fromRGB(104, 176, 66)
local FIELD = {
	water = Color3.fromRGB(70, 148, 204),
	green = Color3.fromRGB(86, 172, 64),
	gold = Color3.fromRGB(226, 190, 72),
}

local function block(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

function TerraceDress.build(_quality: string)
	if Workspace:FindFirstChild("TerraceDress") then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "TerraceDress"
	local bank = WorldLayout.TerraceBank
	for _, p in WorldLayout.TerracePieces do
		local cf = CFrame.new(p.x, 0, p.z) * CFrame.Angles(0, p.yaw, 0)
		local level = p.level
		-- cục bộ: +X dọc bờ, +Z lên dốc, -Z xuống dốc (mép dưới có tường)
		local front = -(p.depth / 2 - bank / 2)
		-- khối đất đặc dưới mặt ruộng, che sườn dốc phía dưới
		block(folder, "Dat", Vector3.new(p.len, 6, p.depth - bank), cf * CFrame.new(0, level - 0.4 - 3, bank / 2), EARTH, Enum.Material.Ground)
		-- tường bờ: đất sẫm, cao hơn mặt ruộng 0,3
		block(folder, "Bo", Vector3.new(p.len, 4.3, bank), cf * CFrame.new(0, level + 0.3 - 2.15, front), EARTH, Enum.Material.Ground)
		block(folder, "Co", Vector3.new(p.len, 0.5, bank + 0.5), cf * CFrame.new(0, level + 0.1, front - 0.1), LIP, Enum.Material.Grass)
		local water = p.kind == "water"
		local plate = block(folder, "Ruong", Vector3.new(p.len, 0.3, p.depth - bank), cf * CFrame.new(0, level - (if water then 0.3 else 0.27), bank / 2), FIELD[p.kind], if water then Enum.Material.SmoothPlastic else Enum.Material.Grass)
		if water then
			plate.Reflectance = 0.2
		end
	end
	folder.Parent = Workspace
end

return TerraceDress
