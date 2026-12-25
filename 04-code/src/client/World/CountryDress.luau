--!strict
-- CountryDress: công trình, làng chài, ruộng và núi xa. Chỉ là dữ liệu: SceneList gọi, Scenery dựng.
-- Mỗi vùng có một vật mốc khổng lồ; phần còn lại gộp thành cụm mesh (art/world/country.py), bản xa một mesh cho cả vùng.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldLayout = require(ReplicatedStorage.DBB.WorldLayout)

local CountryDress = {}

type Add = (string, CFrame, number, any, { [string]: any }?) -> any
type Lantern = (Vector3, number, number, number) -> ()
local SEA = WorldLayout.SeaLevel

-- { tầm mesh chi tiết, tầm bản Far }. Hai bản chồng nhau 12 stud ở chỗ đổi (Scenery) nên không chớp.
local RANGE: { [string]: { number } } = {
	WorldPagodaTower = { 480, 3400 },
	WorldChamGreat = { 480, 3400 },
	WorldLighthouse = { 480, 3400 },
	WorldTemple = { 480, 3400 },
	WorldGateGrand = { 380, 1500 },
	WorldWallTower = { 500, 1300 },
	WorldCommunalHouse = { 450, 1100 },
	WorldStoneBridge = { 300, 1300 },
	WorldChamTower = { 420, 2000 },
	WorldDragonStatue = { 400, 2000 },
	WorldDrumMonument = { 320, 1000 },
	WorldWaterPavilion = { 450, 1000 },
	WorldWallSeg = { 450 },
	WorldStiltHouse = { 600 },
	WorldStoneLantern = { 260 },
}
local VILLAGE_NEAR = 520
local HIDE = Color3.fromRGB(255, 226, 196) -- da trâu nâu xám, không ngả tím
CountryDress.TERRACE_NEAR = 560

function CountryDress.add(add: Add, lantern: Lantern)
	-- 1. Công trình (va chạm do server dựng cùng chỗ: StructureKit)
	for _, s in WorldLayout.Structures do
		local cf = CFrame.new(s.x, s.y, s.z) * CFrame.Angles(0, s.yaw, 0)
		local range = RANGE[s.mesh] or { 700 }
		add(s.mesh, cf, range[1], Vector3.new(s.sx, 1, 1))
		if range[2] then
			add(s.mesh .. "Far", cf, range[2], Vector3.new(s.sx, 1, 1), { minRange = range[1] })
		end
	end

	-- 2. Làng chài: ba cụm nhà bè kèm cầu ván, một bè chợ, giàn vó khổng lồ
	local v = WorldLayout.Village
	local village = CFrame.new(v.x, SEA, v.z)
	for _, name in { "WorldVillageA", "WorldVillageB", "WorldVillageC", "WorldVillageMarket" } do
		add(name, village, VILLAGE_NEAR, 1)
	end
	add("WorldVillageFar", village, 2600, 1, { minRange = VILLAGE_NEAR })
	local net = WorldLayout.LiftNet
	add("WorldLiftNet", CFrame.new(net.x, SEA, net.z) * CFrame.Angles(0, net.yaw, 0), 1800, 1)
	for i, house in WorldLayout.RaftHouses do -- một đèn thật mỗi nhà, treo đúng cột đèn của mesh
		lantern((CFrame.new(house.x, SEA, house.z) * CFrame.Angles(0, house.yaw, 0) * CFrame.new(9, 7.9, 11)).Position, i, 1, 200)
	end

	-- 3. Ruộng bậc thang: tám dải mesh gộp (bờ, cỏ, lúa), trâu ở vài thửa ngập
	local slope = WorldLayout.TerraceSlope
	local hill = CFrame.new(slope.x, 0, slope.z)
	for k = 1, 8 do
		add("WorldTerrace" .. k, hill, CountryDress.TERRACE_NEAR, 1)
	end
	add("WorldTerraceFar", hill, 3400, 1, { minRange = CountryDress.TERRACE_NEAR })
	local herd = 0
	for i, p in WorldLayout.TerracePieces do
		if p.kind == "water" and i % 5 == 0 and herd < 4 then
			herd += 1
			add("WorldBuffalo", CFrame.new(p.x, p.level - 0.6, p.z) * CFrame.Angles(0, p.yaw + i * 1.3, 0), 240, 1.2, { tint = HIDE })
		end
	end

	-- 4. Thửa lúa quanh Hoa Lư, mỗi cánh bốn thửa 28 x 16 nghiêng theo mặt đất, một con trâu
	for i, f in { { -300, 540 }, { 300, 520 }, { -330, 800 }, { 360, 830 }, { 0, 905 }, { 210, 1030 } } do
		local fx, fz = WorldLayout.move(f[1], f[2])
		local laid = 0
		for _, o in { { -15, -9 }, { 15, -9 }, { -15, 9 }, { 15, 9 } } do
			local x, z = fx + o[1], fz + o[2]
			local g = WorldLayout.landHeight(x, z)
			local dx = (WorldLayout.landHeight(x + 12, z) - WorldLayout.landHeight(x - 12, z)) / 24
			local dz = (WorldLayout.landHeight(x, z + 7) - WorldLayout.landHeight(x, z - 7)) / 14
			if g > SEA + 2 and math.abs(dx) < 0.2 and math.abs(dz) < 0.2 and WorldLayout.trailDistance(x, z) > 18 then
				laid += 1
				add(if i % 2 == 0 then "WorldPaddyGold" else "WorldPaddyGreen", CFrame.new(x, g, z) * CFrame.Angles(-math.atan(dz), 0, math.atan(dx)), 300, 1)
			end
		end
		local bx, bz = fx + 40, fz + 4
		local bg = WorldLayout.landHeight(bx, bz)
		if laid > 0 and bg > SEA + 2 then
			add("WorldBuffalo", CFrame.new(bx, bg, bz) * CFrame.Angles(0, i * 1.3, 0), 240, 1.2, { tint = HIDE })
		end
	end

	-- 5. Núi xa: ba vòng cung đá vôi quanh đảo đang đứng, mỗi mesh một cung 45 độ; càng xa càng nhạt (đã nướng trong mesh).
	-- Các đảo cách nhau trên 1700 stud, vòng của mỗi đảo chỉ hiện trong 1100 stud quanh tâm nên không bao giờ hiện hai vòng
	for n, isle in WorldLayout.Islands do
		if isle.dock then
			continue
		end
		local around = CFrame.new(isle.x, SEA, isle.z)
		for i = 0, 7 do
			local function arc(mesh: string, turn: number, tall: number)
				add(mesh, around * CFrame.Angles(0, i * math.pi / 4 + turn + n * 1.3, 0), 1100, Vector3.new(1, tall, 1), { light = false })
			end
			arc(if i % 2 == 0 then "WorldFarA" else "WorldFarB", 0, ({ 1, 0.8, 1.15, 0.9 })[i % 4 + 1])
			arc("WorldFarC", 0.39, ({ 1, 0.8, 1.1, 0.7 })[i % 4 + 1])
			arc("WorldFarD", 0.2, ({ 0.85, 1.1, 0.7, 1 })[i % 4 + 1])
		end
	end
end

return CountryDress
