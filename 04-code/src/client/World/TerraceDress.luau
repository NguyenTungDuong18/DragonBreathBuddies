--!strict
-- TerraceDress: mặt nước phản chiếu trời của các thửa ngập trên sườn TerraceSlope (WorldLayout).
-- Bờ đất, cỏ, lúa là mesh gộp WorldTerrace1-8 và bản xa WorldTerraceFar (art/world/country.py, CountryDress đặt chỗ).
-- Chỉ để nhìn (không va chạm): va chạm là khối vô hình do server dựng (WorldBuilder.buildTerraces).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local WorldLayout = require(ReplicatedStorage.DBB.WorldLayout)
local Spec = require(script.Parent.Parent.Quality.Spec)

local TerraceDress = {}

local WATER = Color3.fromRGB(86, 108, 112)
local RANGE = 640 -- hơn tầm mesh gần (CountryDress.TERRACE_NEAR) một chút: nước có mặt trước khi bản xa nhường chỗ
local home: Folder? = nil

local function build(folder: Folder)
	local bank = WorldLayout.TerraceBank
	for _, piece in WorldLayout.TerracePieces do
		if piece.kind == "water" then
			local p = Instance.new("Part")
			p.Name = "Ruong"
			p.Size = Vector3.new(piece.len, 0.3, piece.depth - bank)
			p.CFrame = CFrame.new(piece.x, piece.level - 0.3, piece.z) * CFrame.Angles(0, piece.yaw, 0) * CFrame.new(0, 0, bank / 2)
			p.Color = WATER
			p.Material = Enum.Material.SmoothPlastic
			p.Reflectance = 0.35
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.Parent = folder
		end
	end
end

-- Mỗi khung hình: dựng mặt nước khi trong tầm, gỡ hẳn khi ra xa (biên trễ 60 stud). viewDistance: cài đặt tầm nhìn 0..1
function TerraceDress.step(eye: Vector3, viewDistance: number)
	local hill = WorldLayout.TerraceSlope
	local distance = math.sqrt((eye.X - hill.x) ^ 2 + (eye.Z - hill.z) ^ 2)
	local reach = RANGE * Spec.viewScale(viewDistance)
	if not home and distance < reach then
		local folder = Instance.new("Folder")
		folder.Name = "TerraceDress"
		folder.Parent = Workspace
		home = folder
		build(folder)
	elseif home and distance > reach + 60 then
		home:Destroy()
		home = nil
	end
end

return TerraceDress
