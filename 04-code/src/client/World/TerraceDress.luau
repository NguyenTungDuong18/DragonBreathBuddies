--!strict
-- TerraceDress: ruộng bậc thang Mù Cang Chải dựng bằng khối thật trên sườn TerraceSlope (WorldLayout):
-- tường bờ đất sẫm có mép cỏ chạy theo đường đồng mức, mặt ruộng phẳng (nước phản chiếu trời, lúa xanh, lúa chín).
-- Chỉ để nhìn (không va chạm): va chạm là khối vô hình do server dựng (WorldBuilder.buildTerraces).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local WorldLayout = require(ReplicatedStorage.DBB.WorldLayout)
local Spec = require(script.Parent.Parent.Quality.Spec)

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

local PER_FRAME = 12 -- số mảnh ruộng dựng mỗi khung hình
local RANGE = 2800 -- tầm nhìn đầy đủ thấy được ruộng từ mọi chỗ trong vịnh; tầm ngắn thì chỉ dựng khi lại gần
local home: Folder? = nil

-- Dựng trải đều nhiều khung, mảnh gần người trước
local function build(home: Folder, center: Vector3)
	local pieces = table.clone(WorldLayout.TerracePieces)
	table.sort(pieces, function(a: any, b: any)
		return (a.x - center.X) ^ 2 + (a.z - center.Z) ^ 2 < (b.x - center.X) ^ 2 + (b.z - center.Z) ^ 2
	end)
	local bank = WorldLayout.TerraceBank
	for i, p in pieces do
		local cf = CFrame.new(p.x, 0, p.z) * CFrame.Angles(0, p.yaw, 0)
		local level = p.level
		-- cục bộ: +X dọc bờ, +Z lên dốc, -Z xuống dốc (mép dưới có tường)
		local front = -(p.depth / 2 - bank / 2)
		-- khối đất đặc dưới mặt ruộng, che sườn dốc phía dưới
		block(home, "Dat", Vector3.new(p.len, 6, p.depth - bank), cf * CFrame.new(0, level - 0.4 - 3, bank / 2), EARTH, Enum.Material.Ground)
		-- tường bờ: đất sẫm, cao hơn mặt ruộng 0,3
		block(home, "Bo", Vector3.new(p.len, 4.3, bank), cf * CFrame.new(0, level + 0.3 - 2.15, front), EARTH, Enum.Material.Ground)
		block(home, "Co", Vector3.new(p.len, 0.5, bank + 0.5), cf * CFrame.new(0, level + 0.1, front - 0.1), LIP, Enum.Material.Grass)
		local water = p.kind == "water"
		local plate = block(home, "Ruong", Vector3.new(p.len, 0.3, p.depth - bank), cf * CFrame.new(0, level - (if water then 0.3 else 0.27), bank / 2), FIELD[p.kind], if water then Enum.Material.SmoothPlastic else Enum.Material.Grass)
		if water then
			plate.Reflectance = 0.2
		end
		if i % PER_FRAME == 0 then
			task.wait()
			if not home.Parent then
				return -- đã đi xa giữa chừng
			end
		end
	end
end

-- Mỗi khung hình: dựng ruộng khi trong tầm, gỡ hẳn khi ra xa (biên trễ 60 stud). viewDistance: cài đặt tầm nhìn 0..1
function TerraceDress.step(eye: Vector3, viewDistance: number)
	local hill = WorldLayout.TerraceSlope
	local distance = math.sqrt((eye.X - hill.x) ^ 2 + (eye.Z - hill.z) ^ 2)
	local reach = RANGE * Spec.viewScale(viewDistance)
	if not home and distance < reach then
		local folder = Instance.new("Folder")
		folder.Name = "TerraceDress"
		folder.Parent = Workspace
		home = folder
		task.spawn(build, folder, eye)
	elseif home and distance > reach + 60 then
		home:Destroy()
		home = nil
	end
end

return TerraceDress
