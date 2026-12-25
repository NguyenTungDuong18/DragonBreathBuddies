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

-- Hộp va chạm lấy từ bảng của đội mesh (art/world/CONG-TRINH.md, đã đổi thành StructureBoxes). Cây, đèn đá, cổng đổ không chắn.
local BOXES: { [string]: { { number } } } = (require :: any)(script.Parent.StructureBoxes)
local DECOR = { WorldStoneLantern = true, WorldPineTree = true, WorldGateRuin = true }

-- Phần không phải hộp thẳng: dốc lên đền, dốc bậc đá
local function ramp(m: Instance, name: string, width: number, base: CFrame, low: Vector3, high: Vector3)
	solid(part(m, name, Vector3.new(width, 1, (high - low).Magnitude + 0.5), base * CFrame.lookAt((low + high) / 2, high) * CFrame.new(0, -0.5, 0), C.Stone))
end
-- Mặt cầu vòm: { x, cao độ } theo toạ độ mesh; sáu tấm dốc thay 12 hộp bậc nên đi không khựng
local ARCH = { { -30, 3.6 }, { -24, 5.3 }, { -13, 8.1 }, { 0, 9.2 }, { 13, 8.1 }, { 24, 5.3 }, { 30, 3.6 } }
local EXTRA: { [string]: (Instance, CFrame) -> () } = {
	WorldStoneBridge = function(m, b)
		for i = 2, #ARCH do
			local p, q = ARCH[i - 1], ARCH[i]
			ramp(m, "MatCau", 12.6, b, Vector3.new(p[1], p[2], 0), Vector3.new(q[1], q[2], 0))
		end
	end,
	WorldPagodaTower = function(m, b)
		for k = 0, 3 do
			ramp(m, "BacThap", 9, b * CFrame.Angles(0, k * math.pi / 2, 0), Vector3.new(0, 0, 27), Vector3.new(0, 7, 19))
		end
	end,
	WorldChamGreat = function(m, b)
		ramp(m, "BacCham", 8, b, Vector3.new(0, 0, 31), Vector3.new(0, 8, 22))
	end,
	WorldTemple = function(m, b)
		ramp(m, "BacDen", 12, b, Vector3.new(0, 0, 25), Vector3.new(0, 4.8, 14))
	end,
	WorldCliffStairs = function(m, b)
		ramp(m, "Doc", 11.8, b, Vector3.new(0, 0, 20), Vector3.new(0, 20, -20))
	end,
}

-- Móng đá: chỗ đất dốc hay thấp hơn chân công trình thì đổ một khối đá xuống tận đáy dốc, để chân không hở ở mọi góc
local FOUNDED = { WorldGateGrand = true, WorldWallTower = true, WorldWallSeg = true, WorldTemple = true, WorldPagodaTower = true, WorldChamTower = true, WorldChamGreat = true, WorldCommunalHouse = true, WorldLighthouse = true, WorldDragonStatue = true }
local function foundation(model: Instance, s: WorldLayout.Struct)
	local f = WorldLayout.Footprint[s.mesh]
	local w, d = f[1] * s.sx, f[3]
	local ca, sa = math.cos(s.yaw), math.sin(s.yaw)
	local low = s.y
	for _, o in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 }, { 0, 1 }, { 0, -1 }, { 1, 0 }, { -1, 0 } } do
		local lx, lz = o[1] * w / 2, o[2] * d / 2
		local x, z = s.x + lx * ca + lz * sa, s.z - lx * sa + lz * ca
		low = math.min(low, (WorldLayout.landHeight(x, z)))
	end
	if s.y - low > 0.4 then
		local h = s.y - low + 1.5
		part(model, "Mong", Vector3.new(w + 2, h, d + 2), CFrame.new(s.x, s.y + 0.2 - h / 2, s.z) * CFrame.Angles(0, s.yaw, 0), C.StoneMid)
	end
end

local function build(model: Instance, s: WorldLayout.Struct)
	local boxes = BOXES[s.mesh]
	if not boxes or DECOR[s.mesh] then
		return
	end
	local base = CFrame.new(s.x, s.y, s.z) * CFrame.Angles(0, s.yaw, 0)
	if s.on == "land" and FOUNDED[s.mesh] then
		foundation(model, s)
	end
	for _, b in boxes do
		solid(part(model, "Va_" .. s.mesh, Vector3.new(b[4] * s.sx, b[5], b[6]), base * CFrame.new(b[1] * s.sx, b[2], b[3]), C.Stone))
	end
	local extra = EXTRA[s.mesh]
	if extra then
		extra(model, base)
	end
end

-- Dựng toàn bộ công trình trong một Model
function StructureKit.build(parent: Instance): Model
	local model = Instance.new("Model")
	model.Name = "CongTrinh"
	local info = WorldLayout.Bridges[1]
	for _, s in WorldLayout.Structures do
		build(model, s)
		if s.on == "bridge" then
			-- Mố cầu: trụ xuống nước ở cuối nhịp
			solid(post(model, "TruCau", 3.2, s.y + 3.8 - SEA + 8, CFrame.new(s.x, SEA - 8, s.z + info.span / 2), C.Stone))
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
