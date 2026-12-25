--!strict
-- YardDress: mesh của sảnh (đôi cột đình, Chùa Trứng) và 16 chuồng, chỉ là dữ liệu cho Scenery.
-- Mỗi chuồng liệt kê đủ 5 cấp; món nào thuộc cấp khác thì NestDress cho tầm nhìn 0 nên Scenery không dựng.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldLayout = require(ReplicatedStorage.DBB.WorldLayout)
local YardLayout = require(ReplicatedStorage.DBB.YardLayout)

local YardDress = {}

type Add = (string, CFrame, number, any, { [string]: any }?) -> any
local Plaza, Plan = WorldLayout.Plaza, WorldLayout.NestPlan
local APRON = -0.5
local DETAIL, FAR = 130, 1400 -- nhà và cổng: bản kỹ trong 130 stud tính từ tâm đảo, bản xa tới 1400

function YardDress.plaza(add: Add, lantern: (Vector3, number, number, number) -> ())
	local p = YardLayout.Portal
	for i, deg in p.anglesDeg do
		local a = math.rad(deg)
		-- +Z của mesh nhìn vào giữa trống
		local at = CFrame.new(math.sin(a) * p.radius, APRON, math.cos(a) * p.radius) * CFrame.Angles(0, a + math.pi, 0)
		add("YardPortal", at, 900, 1, { shadow = true })
		for _, x in { -6.6, 6.6 } do
			lantern((at * CFrame.new(x, 23, 0)).Position, i, 1.7, 300)
		end
	end
	local s = Plaza.Shrine
	local shrine = CFrame.new(s.x, APRON, s.z) * CFrame.Angles(0, math.atan2(-s.x, -s.z), 0)
	add("YardShrine", shrine, math.huge, 1, { shadow = true })
	for kind, v in YardLayout.EggStands do
		add("YardEgg" .. kind, shrine * CFrame.new(v[1], v[2], v[3]), 420, if kind == "Gold" then 1.1 else 1)
	end
end

function YardDress.nests(add: Add)
	for _, nest in WorldLayout.Nests do
		local at = CFrame.new(nest.x, nest.y, nest.z) * CFrame.Angles(0, nest.yaw, 0)
		-- từ cấp `lo` tới cấp `hi` thì hiện
		local function put(mesh: string, cf: CFrame, range: number, lo: number, hi: number, more: { [string]: any }?)
			local extra: { [string]: any } = more or {}
			extra.nest, extra.lo, extra.hi = nest.index, lo, hi
			add(mesh, at * cf, range, 1, extra)
		end
		local function facing(v: { number }, tx: number, tz: number): CFrame
			return CFrame.new(v[1], 0, v[2]) * CFrame.Angles(0, math.atan2(tx - v[1], tz - v[2]), 0)
		end
		for level = 1, 5 do
			put("YardHouse" .. level, CFrame.identity, DETAIL, level, level, { shadow = true })
			put("YardGate" .. level, CFrame.identity, DETAIL, level, level, { shadow = true })
			put("YardFar" .. level, CFrame.identity, FAR, level, level, { minRange = DETAIL })
			for i = (if level == 1 then 0 else Plan.Levels[level - 1].pedestals) + 1, Plan.Levels[level].pedestals do
				local a = math.rad(Plan.PedestalAngles[i])
				put("YardPedestal", CFrame.new(math.sin(a) * Plan.PedestalRing, 0, math.cos(a) * Plan.PedestalRing), 190, level, 5)
			end
			for i = (if level == 1 then 0 else Plan.Levels[level - 1].slots) + 1, Plan.Levels[level].slots do
				local v = Plan.Slots[i]
				put("YardNest", CFrame.new(v[1], Plan.House.floorY, v[2]), 100, level, 5)
			end
		end
		put("YardWall1", facing(Plan.Wall, 0, Plan.Wall[2]), DETAIL, 1, 2)
		put("YardWall3", facing(Plan.Wall, 0, Plan.Wall[2]), DETAIL, 3, 5)
		put("YardForge", facing(Plan.Forge, 0, 4), DETAIL, 2, 5)
		put("YardHerb", facing(Plan.Herb, 0, 4), DETAIL, 3, 5)
		for _, v in Plan.Pond do
			put("WorldLotus", CFrame.new(v[1], 0.35, v[2]), 150, 3, 5)
		end
		for _, v in Plan.Statues do
			put("YardStatue", facing(v, 0, 20), DETAIL, 4, 5)
		end
		add("YardIsle", at, 330, 1)
		local side = if nest.index % 4 < 2 then 1 else -1
		add(if nest.index % 4 < 2 then "WorldBamboo" else "WorldPalm", at * CFrame.new(side * 2.5, 0, -36.6) * CFrame.Angles(0, nest.index, 0), 360, 1.15)
	end
	for i = 1, #WorldLayout.NestBridges do
		for _, s in YardLayout.spans(i) do
			local cf = CFrame.new(s.x, WorldLayout.NestWalk.y, s.z) * CFrame.Angles(0, s.yaw, 0)
			local size = Vector3.new(1, 1, s.length / 12)
			if s.left and s.right then
				add("YardBridge", cf, 170, size)
			elseif s.left or s.right then
				add("YardBridgeSide", if s.right then cf else cf * CFrame.Angles(0, math.pi, 0), 170, size)
			end
		end
	end
end

return YardDress
