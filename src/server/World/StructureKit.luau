--!strict
-- StructureKit: khối va chạm vô hình cho công trình lớn (mesh đẹp là việc của client, SceneList đặt đúng chỗ này).
-- Mỗi công trình dựng từ vài hộp đơn giản khớp hình dạng mesh; mọi cổng chừa lối >= 26 x 26 cho rồng Trưởng thành.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local WorldLayout = require(ReplicatedStorage.DBB.WorldLayout)
local PartKit = require(ServerScriptService.DBB.World.PartKit)

local StructureKit = {}

local C = PartKit.COLOR
local part, post, solid, decor = PartKit.part, PartKit.post, PartKit.solid, PartKit.decor
local SEA = WorldLayout.SeaLevel

-- Một hộp trong hệ của công trình (gốc ở chân giữa, +Z là mặt trước)
local function box(model: Instance, base: CFrame, name: string, size: Vector3, at: Vector3)
	solid(part(model, name, size, base * CFrame.new(at.X, at.Y + size.Y / 2, at.Z), C.Stone))
end
local function pillar(model: Instance, base: CFrame, name: string, radius: number, height: number, at: Vector3)
	solid(post(model, name, radius, height, base * CFrame.new(at), C.Stone))
end

type Builder = (Instance, CFrame, number) -> ()
local BUILD: { [string]: Builder } = {
	WorldPagodaTower = function(m, b)
		box(m, b, "Dai", Vector3.new(34, 30, 34), Vector3.new(0, 0, 0))
		box(m, b, "Than", Vector3.new(26, 40, 26), Vector3.new(0, 30, 0))
		box(m, b, "Dinh", Vector3.new(18, 40, 18), Vector3.new(0, 70, 0))
	end,
	-- Hai khối bên, dầm trên: lối giữa 30 x 30 sát đất
	WorldGateGrand = function(m, b)
		local open = WorldLayout.GATE_OPEN
		local side = (90 - open) / 2
		for _, s in { -1, 1 } do
			box(m, b, "TruCong", Vector3.new(side, 60, 20), Vector3.new(s * (open / 2 + side / 2), 0, 0))
		end
		box(m, b, "DamCong", Vector3.new(open, 60 - open, 20), Vector3.new(0, open, 0))
	end,
	WorldWallSeg = function(m, b, sx)
		box(m, b, "Tuong", Vector3.new(40 * sx, 18, 8), Vector3.zero)
	end,
	WorldWallTower = function(m, b)
		box(m, b, "Choi", Vector3.new(16, 34, 16), Vector3.zero)
	end,
	-- Đình: sàn và mái, giữa thoáng cho người đi vào
	WorldCommunalHouse = function(m, b)
		box(m, b, "San", Vector3.new(60, 1.5, 34), Vector3.zero)
		box(m, b, "Mai", Vector3.new(60, 14, 34), Vector3.new(0, 20, 0))
	end,
	WorldTemple = function(m, b)
		box(m, b, "San", Vector3.new(50, 2, 50), Vector3.zero)
		box(m, b, "Mai", Vector3.new(50, 16, 50), Vector3.new(0, 30, 0))
	end,
	WorldStiltHouse = function(m, b)
		box(m, b, "San", Vector3.new(24, 2, 18), Vector3.new(0, 8, 0))
		box(m, b, "Mai", Vector3.new(24, 8, 18), Vector3.new(0, 12, 0))
	end,
	WorldMarketStall = function(m, b)
		box(m, b, "Mai", Vector3.new(10, 2, 8), Vector3.new(0, 8, 0))
		box(m, b, "Quay", Vector3.new(10, 4, 2), Vector3.new(0, 0, 3))
	end,
	WorldChamTower = function(m, b)
		box(m, b, "Chan", Vector3.new(20, 30, 20), Vector3.zero)
		box(m, b, "Dinh", Vector3.new(14, 28, 14), Vector3.new(0, 30, 0))
	end,
	WorldLighthouse = function(m, b)
		pillar(m, b, "Than", 7, 70, Vector3.zero)
		box(m, b, "Den", Vector3.new(14, 10, 14), Vector3.new(0, 70, 0))
	end,
	WorldDragonStatue = function(m, b)
		box(m, b, "De", Vector3.new(24, 14, 24), Vector3.zero)
		pillar(m, b, "Than", 7, 36, Vector3.new(0, 14, 0))
		box(m, b, "Dau", Vector3.new(10, 10, 14), Vector3.new(0, 50, 4))
	end,
	WorldDrumMonument = function(m, b)
		pillar(m, b, "Be", 23, 6, Vector3.zero)
		-- Mặt trống dựng đứng: trụ ngang trục Z
		local drum = part(m, "MatTrong", Vector3.new(18, 46, 46), b * CFrame.new(0, 6 + 23, 0) * CFrame.Angles(0, math.pi / 2, 0), C.Bronze) :: Part
		drum.Shape = Enum.PartType.Cylinder
		solid(drum)
	end,
	WorldWaterPavilion = function(m, b)
		box(m, b, "San", Vector3.new(26, 2, 26), Vector3.new(0, -2, 0))
		box(m, b, "Mai", Vector3.new(26, 6, 26), Vector3.new(0, 20, 0))
	end,
	WorldCliffStairs = function(m, b)
		local low, high = Vector3.new(0, 0, 20), Vector3.new(0, 20, -20)
		local length = (high - low).Magnitude
		local cf = CFrame.lookAt((low + high) / 2, high) * CFrame.new(0, -0.5, 0)
		solid(part(m, "Doc", Vector3.new(10, 1, length), b * cf, C.Stone))
	end,
}

-- Nhịp cầu cong: các đoạn dốc nối nhau theo parabol, hai bên chắn tay vịn
local function bridge(model: Instance, b: WorldLayout.Struct, info: any)
	local base = CFrame.new(b.x, b.y, b.z)
	local half, width, rise = info.span / 2, info.width, info.rise
	local n = 8
	local function height(t: number): number
		return rise * 4 * t * (1 - t)
	end
	for i = 1, n do
		local t0, t1 = (i - 1) / n, i / n
		local p0 = Vector3.new(0, height(t0), -half + t0 * info.span)
		local p1 = Vector3.new(0, height(t1), -half + t1 * info.span)
		local at = CFrame.lookAt(p0:Lerp(p1, 0.5), p1)
		local long = (p1 - p0).Magnitude + 0.3
		solid(part(model, "MatCau", Vector3.new(width, 1.2, long), base * at * CFrame.new(0, -0.6, 0), C.Stone))
		for _, s in { -1, 1 } do
			solid(part(model, "TayVin", Vector3.new(0.8, 4, long), base * at * CFrame.new(s * (width / 2 - 0.4), 1.4, 0), C.Stone))
		end
	end
	-- Mố cầu: trụ xuống nước ở hai đầu nhịp
	solid(post(model, "TruCau", 3.2, b.y - SEA + 8, CFrame.new(b.x, SEA - 8, b.z + half), C.Stone))
end

-- Dựng toàn bộ công trình trong một Model
function StructureKit.build(parent: Instance): Model
	local model = Instance.new("Model")
	model.Name = "CongTrinh"
	local info = WorldLayout.Bridges[1]
	for _, s in WorldLayout.Structures do
		local base = CFrame.new(s.x, s.y, s.z) * CFrame.Angles(0, s.yaw, 0)
		if s.on == "bridge" then
			bridge(model, s, info)
		else
			local builder = BUILD[s.mesh]
			if builder then
				builder(model, base, s.sx)
			end
		end
	end
	model.Parent = parent
	return model
end

-- Chỗ ngắm cảnh: bục gỗ, lan can, đèn
function StructureKit.viewpoints(parent: Instance)
	local model = Instance.new("Model")
	model.Name = "ChoNgamCanh"
	for _, v in WorldLayout.Viewpoints do
		local y = (WorldLayout.landHeight(v.x, v.z))
		local base = CFrame.new(v.x, y, v.z)
		part(model, "Buc", Vector3.new(14, 1, 14), base * CFrame.new(0, 0.3, 0), C.WoodLight)
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				post(model, "Coc", 0.5, 4.5, base * CFrame.new(sx * 6.6, 0, sz * 6.6), C.WoodDark)
			end
		end
		for _, s in { -1, 1 } do
			part(model, "LanCan", Vector3.new(14, 0.6, 0.6), base * CFrame.new(0, 3.6, s * 6.6), C.Lacquer)
			part(model, "LanCan", Vector3.new(0.6, 0.6, 14), base * CFrame.new(s * 6.6, 3.6, 0), C.Lacquer)
		end
		PartKit.glow(decor(PartKit.ball(model, "Den", 1.6, (base * CFrame.new(0, 6, 0)).Position, C.Glow)))
		post(model, "CotDen", 0.35, 5.4, base, C.WoodDark)
	end
	model.Parent = parent
end

return StructureKit
