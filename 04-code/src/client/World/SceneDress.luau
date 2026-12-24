--!strict
-- SceneDress: phần cảnh rải theo bản đồ (WorldLayout) cho thế giới lớn: công trình, cây trên đảo đá và đất liền,
-- ruộng bậc thang, tre, đèn đá dọc đường, đá biển, mây và núi xa. Chỉ là dữ liệu: SceneList gọi, Scenery dựng.
-- Mesh nào chưa có dữ liệu thì Scenery bỏ qua, nên danh sách này đặt trước cả khi mesh chưa về.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldLayout = require(ReplicatedStorage.DBB.WorldLayout)
local CliffSpots = require(ReplicatedStorage.DBB.CliffSpots)

local SceneDress = {}

type Add = (string, CFrame, number, any, { [string]: any }?) -> any
local SEA = WorldLayout.SeaLevel
local floor, sin, cos = math.floor, math.sin, math.cos

local function rng(seed: number): () -> number
	local s = seed % 2147483647
	return function()
		s = (s * 48271) % 2147483647
		return s / 2147483647
	end
end

-- Tầm nhìn từng loại công trình (stud). Chòi lớn thấy từ mọi nơi để đường chân trời luôn có điểm nhấn.
local RANGE: { [string]: number } = {
	WorldPagodaTower = math.huge,
	WorldTemple = math.huge,
	WorldLighthouse = math.huge,
	WorldDragonStatue = 1100,
	WorldGateGrand = 1000,
	WorldChamTower = 1100,
	WorldWallSeg = 450,
	WorldWallTower = 800,
	WorldCommunalHouse = 750,
	WorldStoneBridge = 900,
	WorldStiltHouse = 600,
	WorldMarketStall = 520,
	WorldDrumMonument = 700,
	WorldWaterPavilion = 700,
	WorldStoneLantern = 260,
	WorldPineTree = 420,
	WorldGateRuin = 700,
	WorldCliffStairs = 520,
}
-- Bản "Far" nhẹ (đội mesh giao kèm): hiện khi ở xa hơn tầm của mesh chi tiết, tới tận chân trời với chòi lớn
local FAR: { [string]: { number } } = { -- { tầm mesh chi tiết, tầm bản Far }
	WorldPagodaTower = { 700, 3400 },
	WorldTemple = { 700, 3400 },
	WorldLighthouse = { 700, 3400 },
	WorldGateGrand = { 600, 1500 },
	WorldWallTower = { 500, 1300 },
	WorldCommunalHouse = { 450, 1100 },
	WorldStoneBridge = { 300, 1300 },
	WorldChamTower = { 600, 2000 },
	WorldDragonStatue = { 400, 2000 },
	WorldDrumMonument = { 140, 1000 },
	WorldWaterPavilion = { 450, 1000 },
}
local BIG = { WorldPagodaTower = true, WorldTemple = true, WorldLighthouse = true, WorldDragonStatue = true, WorldGateGrand = true, WorldChamTower = true, WorldCommunalHouse = true }

-- Hình tròn chiếm chỗ của công trình, để cây không mọc xuyên
local footprints: { { number } } = {}
for _, s in WorldLayout.Structures do
	local f = WorldLayout.Footprint[s.mesh]
	if f and s.on ~= "sea" then
		table.insert(footprints, { s.x, s.z, math.max(f[1] * s.sx, f[3]) / 2 + 8 })
	end
end
-- Khu rừng tre (BambooLayout, đội Rừng): cảnh khác không mọc trong khu và cách mép 30 stud. Thiếu module thì bỏ qua.
local bambooAreas: { { x: number, z: number, radius: number } } = {}
do
	local module = ReplicatedStorage.DBB:FindFirstChild("BambooLayout")
	local ok, layout = pcall(require :: any, module)
	if ok and type(layout) == "table" and type(layout.Areas) == "table" then
		bambooAreas = layout.Areas
	end
end
local function crowded(x: number, z: number): boolean
	for _, a in bambooAreas do
		if (x - a.x) ^ 2 + (z - a.z) ^ 2 < (a.radius + 30) ^ 2 then
			return true
		end
	end
	for _, f in footprints do
		if (x - f[1]) ^ 2 + (z - f[2]) ^ 2 < f[3] * f[3] then
			return true
		end
	end
	return false
end

local function slopeAt(x: number, z: number, g: number): number
	local a = WorldLayout.landHeight(x + 4, z)
	local b = WorldLayout.landHeight(x, z + 4)
	return math.sqrt((a - g) ^ 2 + (b - g) ^ 2) / 4
end

function SceneDress.add(add: Add)
	-- 1. Công trình (va chạm do server dựng cùng chỗ: StructureKit)
	for _, s in WorldLayout.Structures do
		local cf = CFrame.new(s.x, s.y, s.z) * CFrame.Angles(0, s.yaw, 0)
		local far = FAR[s.mesh]
		add(s.mesh, cf, if far then far[1] else RANGE[s.mesh] or 700, Vector3.new(s.sx, 1, 1), { shadow = BIG[s.mesh] == true and not far })
		if far then
			add(s.mesh .. "Far", cf, far[2], Vector3.new(s.sx, 1, 1), { minRange = far[1] })
		end
	end

	-- 2. Cây bám vách và cây trên đỉnh trụ đá: vị trí dò theo mặt đá thật (CliffSpots, tự sinh), palm trên bãi cát
	for _, c in CliffSpots.cliff do
		add("WorldRockCliffTree", CFrame.new(c[1], c[2], c[3]) * CFrame.Angles(0, c[4], 0), 320, c[5], { light = false })
	end
	for _, c in CliffSpots.top do
		add(if c[6] == 0 then "WorldTreeA" else "WorldTreeB", CFrame.new(c[1], c[2], c[3]) * CFrame.Angles(0, c[4], 0), 380, c[5], { light = if c[7] == 1 then false else nil })
	end
	for _, isle in WorldLayout.Islets do
		local rand = rng(floor(isle.seed * 100))
		if isle.kind == "Dome" then
			local c = isle.columns[1]
			for k = 1, 3 do
				local a = k * 2.1 + rand()
				local d = rand() * c.radius * 0.28
				add("WorldPalm", CFrame.new(isle.x + cos(a) * d, SEA + c.height * (1 - (d / c.radius) ^ 2) - 0.4, isle.z + sin(a) * d) * CFrame.Angles(0, rand() * 6.28, 0), 450, 0.9 + rand() * 0.3)
			end
		end
	end

	-- 3. Đất liền: quét lưới có xê dịch, chọn loài theo thành phần địa hình và độ dốc
	local rand = rng(2024)
	local function sweep(x0: number, x1: number, z0: number, z1: number, step: number, fn: (number, number, number, any, number) -> ())
		local x = x0
		while x <= x1 do
			local z = z0
			while z <= z1 do
				local px, pz = x + (rand() - 0.5) * step, z + (rand() - 0.5) * step
				local g, owner = WorldLayout.landHeight(px, pz)
				if owner and g > SEA + 1.2 then
					fn(px, pz, g, owner, rand())
				end
				z += step
			end
			x += step
		end
	end
	local city = WorldLayout.City
	local function inCity(x: number, z: number): boolean
		return math.abs(x - city.x) < city.hx + 14 and math.abs(z - city.z) < city.hz + 14
	end
	local trees = 0
	local function tree(x: number, y: number, z: number, name: string, scale: number, range: number)
		add(name, CFrame.new(x, y - 0.5, z) * CFrame.Angles(0, rand() * 6.28, 0), range, scale, { light = if trees % 3 == 0 then false else nil })
		trees += 1
	end
	-- Rừng theo cụm: tâm cụm thưa, mỗi cụm 5-12 cây cùng chủ đề (thông, lá rộng, cọ), giữa các cụm là đồng cỏ trống
	local function grove(cx: number, cz: number, theme: string, count: number, spread: number, maxSlope: number)
		for _ = 1, count do
			local a, d = rand() * math.pi * 2, math.sqrt(rand()) * spread
			local x, z = cx + cos(a) * d, cz + sin(a) * d
			local g, owner = WorldLayout.landHeight(x, z)
			if owner and g > SEA + 1.5 and not crowded(x, z) and WorldLayout.trailDistance(x, z) > 6 and slopeAt(x, z, g) < maxSlope then
				local r = rand()
				if theme == "pine" then
					tree(x, g, z, if r < 0.12 then "WorldPineTree" else "WorldTreeB", 0.8 + r * 0.7, 440)
				elseif theme == "palm" then
					tree(x, g, z, "WorldPalm", 0.85 + r * 0.45, 420)
				elseif theme == "shrub" then
					tree(x, g, z, if r < 0.5 then "WorldTreeA" else "WorldTreeB", 0.35 + r * 0.3, 300)
				else
					tree(x, g, z, if r < 0.5 then "WorldTreeA" else "WorldTreeB", 1 + r * 0.9, 460)
				end
			end
		end
	end
	local function lands(x0: number, x1: number, z0: number, z1: number)
		sweep(x0, x1, z0, z1, 64, function(x, z, g, owner, r)
			local kind = owner.kind
			if crowded(x, z) or WorldLayout.trailDistance(x, z) < 10 then
				return
			end
			local slope = slopeAt(x, z, g)
			local n = 5 + floor(rand() * 8)
			if g < SEA + 8 and slope < 0.5 then
				if r < 0.35 then
					grove(x, z, "palm", 4 + floor(rand() * 4), 22, 0.5)
				end
			elseif kind == "Plain" and slope < 0.5 then
				if inCity(x, z) then
					if r < 0.3 then
						grove(x, z, if r < 0.15 then "pine" else "broad", 5, 14, 0.5)
					end
				elseif r < 0.5 then
					grove(x, z, if r < 0.2 then "pine" elseif r < 0.4 then "broad" else "shrub", n, 18 + rand() * 14, 0.5)
				end
			elseif kind == "Hill" and slope < 0.7 and r < 0.7 then
				grove(x, z, if r < 0.3 then "pine" else "broad", n, 22, 0.7)
			elseif kind == "Spire" then
				-- cây bám trên vách và ụ rêu của núi đá vôi, kể cả chỗ khá dốc
				if r < 0.8 then
					grove(x, z, "pine", 3 + floor(rand() * 4), 16, 1.6)
				end
			elseif kind == "Dune" and slope < 0.5 and r < 0.12 then
				grove(x, z, "palm", 3, 14, 0.5)
			end
		end)
	end
	lands(-1260, 1260, 380, 1400)
	lands(380, 1100, -1040, -360) -- đảo Núi Thiên

	-- Bụi cây và đèn đá dọc chân tường thành, hai phía: che mảng gạch lớn, tạo lớp cây thấp ở tầm mắt
	do
		local c = WorldLayout.City
		local function along(x0: number, z0: number, x1: number, z1: number, nx: number, nz: number)
			local len = math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2)
			local steps = math.floor(len / 17)
			for i = 0, steps do
				local t = i / math.max(steps, 1)
				for _, side in { -1, 1 } do
					local x, z = x0 + (x1 - x0) * t + nx * side * (7 + rand() * 4), z0 + (z1 - z0) * t + nz * side * (7 + rand() * 4)
					local g, owner = WorldLayout.landHeight(x, z)
					if owner and g > SEA + 1.5 and not crowded(x, z) and (math.abs(x) > 40 or math.abs(z - c.z) > 40) and rand() < 0.75 then
						add(if rand() < 0.5 then "WorldTreeA" else "WorldTreeB", CFrame.new(x, g - 0.4, z) * CFrame.Angles(0, rand() * 6.28, 0), 300, 0.4 + rand() * 0.35, { light = false })
						if rand() < 0.3 then
							add("WorldStoneLantern", CFrame.new(x + 2, g, z) * CFrame.Angles(0, rand() * 6.28, 0), 260, 1, { light = false })
						end
					end
				end
			end
		end
		along(c.x - c.hx, c.z - c.hz, c.x + c.hx, c.z - c.hz, 0, 1)
		along(c.x - c.hx, c.z + c.hz, c.x + c.hx, c.z + c.hz, 0, 1)
		along(c.x - c.hx, c.z - c.hz, c.x - c.hx, c.z + c.hz, 1, 0)
		along(c.x + c.hx, c.z - c.hz, c.x + c.hx, c.z + c.hz, 1, 0)
	end

	-- Đá tảng nằm rải rác theo cụm 2-4 hòn
	sweep(-1200, 1200, 400, 1380, 110, function(x, z, g, owner, r)
		if r < 0.55 and not crowded(x, z) and WorldLayout.trailDistance(x, z) > 8 and slopeAt(x, z, g) < 0.8 and owner.kind ~= "Terrace" then
			for _ = 1, 2 + floor(rand() * 3) do
				local rx, rz = x + (rand() - 0.5) * 22, z + (rand() - 0.5) * 22
				local rg = WorldLayout.landHeight(rx, rz)
				add("WorldNestRock", CFrame.new(rx, rg - 0.6, rz) * CFrame.Angles(0, rand() * 6.28, 0), 260, Vector3.new(0.25 + rand() * 0.5, 0.2 + rand() * 0.4, 0.25 + rand() * 0.5), { light = false })
			end
		end
	end)
	-- Ruộng lúa vuông quanh Hoa Lư, trâu và cây đa đầu làng
	for i, f in { { -300, 540 }, { 300, 520 }, { -330, 800 }, { 360, 830 }, { 0, 905 }, { 210, 1030 } } do
		local ok = true
		for u = 0, 6 do
			for v = 0, 3 do
				local x, z = f[1] + (u - 3) * 8, f[2] + (v - 1.5) * 8
				local g, owner = WorldLayout.landHeight(x, z)
				if owner and g > SEA + 2 and slopeAt(x, z, g) < 0.3 and not crowded(x, z) and WorldLayout.trailDistance(x, z) > 6 then
					add("WorldRice", CFrame.new(x, g - 0.2, z) * CFrame.Angles(0, (u + v) * 1.7, 0), 220, 1, { light = if (u + v) % 2 == 0 then false else nil, tint = if i % 2 == 0 then Color3.fromRGB(255, 226, 120) else nil })
				else
					ok = false
				end
			end
		end
		local bx, bz = f[1] + 40, f[2] + 4
		local bg = WorldLayout.landHeight(bx, bz)
		if ok and bg > SEA + 2 then
			add("WorldBuffalo", CFrame.new(bx, bg, bz) * CFrame.Angles(0, i * 1.3, 0), 240, 1.1)
		end
	end
	for _, b in { { 40, 470 }, { -420, 640 }, { 500, 690 }, { 120, 900 }, { -250, 560 }, { 760, 720 } } do
		local g, owner = WorldLayout.landHeight(b[1], b[2])
		if owner and g > SEA + 2 and not crowded(b[1], b[2]) then
			add("WorldBanyan", CFrame.new(b[1], g, b[2]) * CFrame.Angles(0, b[1], 0), 520, 1, { shadow = false })
		end
	end

	-- Ruộng bậc thang Mù Cang Chải: mặt ruộng và bờ là khối của TerraceDress; ở đây chỉ thêm khóm lúa (mesh thưa), trâu ở ruộng nước
	for _, p in WorldLayout.TerracePieces do
		local base = CFrame.new(p.x, p.level - 0.12, p.z) * CFrame.Angles(0, p.yaw, 0)
		if p.kind == "water" then
			if (p.tread + p.u) % 3 < 1 then
				add("WorldBuffalo", base * CFrame.new(0, -0.1, 0.75) * CFrame.Angles(0, (p.tread + p.v) * 1.3, 0), 240, 1.0)
			end
		else
			for k = -1, 1, 2 do
				local c = base * CFrame.new(k * p.len * 0.25, 0, 0.75) * CFrame.Angles(0, floor((p.tread + k) * 3) * math.pi / 2, 0)
				if p.kind == "green" then
					add("WorldRiceField", c, 150, 1, { light = false })
				else
					add("WorldRiceGold", c, 110, 1, { light = false })
				end
			end
		end
	end
	-- phần đồi còn lại (ngoài sườn ruộng): cỏ và rừng thưa
	local hill = WorldLayout.Comps[1]
	for _, c in WorldLayout.Comps do
		if c.kind == "Terrace" then
			hill = c
		end
	end
	sweep(hill.x - hill.r, hill.x + hill.r, hill.z - hill.r, hill.z + hill.r, 26, function(x, z, g, owner, r)
		if owner.kind == "Terrace" and g > SEA + 6 and r < 0.55 and WorldLayout.onTerraceSlope(x, z) == 0 and WorldLayout.trailDistance(x, z) > 6 and not crowded(x, z) and slopeAt(x, z, g) < 0.6 then
			tree(x, g, z, if r < 0.07 then "WorldPineTree" elseif r < 0.3 then "WorldTreeB" else "WorldTreeA", 1.5 + r * 1.2, 380)
		end
	end)

	-- Rừng già: cổ thụ dày; đồng hoa: bông màu rải sát nhau
	for _, f in WorldLayout.Forests do
		if f.r > 0 then
			sweep(f.x - f.r, f.x + f.r, f.z - f.r, f.z + f.r, 30, function(x, z, g, owner, r)
				if (x - f.x) ^ 2 + (z - f.z) ^ 2 < f.r * f.r and g > SEA + 3 and not crowded(x, z) and WorldLayout.trailDistance(x, z) > 6 and slopeAt(x, z, g) < 0.6 and r < 0.9 then
					tree(x, g, z, if r < 0.08 then "WorldPineTree" elseif r < 0.55 then "WorldTreeB" else "WorldTreeA", 1.5 + r * 1.2, 400)
				end
			end)
		end
	end
	local petals = { Color3.fromRGB(255, 150, 190), Color3.fromRGB(196, 150, 255), Color3.fromRGB(255, 232, 120), Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 160, 90) }
	for _, m in WorldLayout.Meadows do
		sweep(m.x - m.r, m.x + m.r, m.z - m.r, m.z + m.r, 8, function(x, z, g, owner, r)
			if (x - m.x) ^ 2 + (z - m.z) ^ 2 < m.r * m.r and g > SEA + 3 and slopeAt(x, z, g) < 0.4 and WorldLayout.trailDistance(x, z) > 5 and r < 0.6 then
				add("WorldRice", CFrame.new(x, g - 0.2, z) * CFrame.Angles(0, r * 99, 0), 150, 0.7, { tint = petals[1 + floor(r * 1000) % #petals], light = false })
			end
		end)
	end

	-- 4. Đèn đá dọc đường mòn
	for _, t in WorldLayout.Trails do
		local travelled, side = 0, 1
		for i = 1, #t.pts - 1 do
			local a, b = t.pts[i], t.pts[i + 1]
			local dx, dz = b[1] - a[1], b[2] - a[2]
			local len = math.sqrt(dx * dx + dz * dz)
			local nx, nz = -dz / len, dx / len
			local d = 20 - travelled % 36
			while d < len do
				local x, z = a[1] + dx / len * d + nx * side * (t.width / 2 + 3), a[2] + dz / len * d + nz * side * (t.width / 2 + 3)
				local g = WorldLayout.landHeight(x, z)
				if g > SEA + 2 and not crowded(x, z) then
					add("WorldStoneLantern", CFrame.new(x, g, z) * CFrame.Angles(0, math.atan2(-nx * side, -nz * side), 0), 260, 1, { light = false })
				end
				side = -side
				d += 36
			end
			travelled += len
		end
	end
	-- Đèn đá quanh mép sân
	for i = 1, 16 do
		local a = i / 16 * math.pi * 2
		if math.abs(sin(a)) > 0.45 then
			add("WorldStoneLantern", CFrame.new(sin(a) * 96, -0.5 + 0.7, cos(a) * 96) * CFrame.Angles(0, a + math.pi, 0), 300, 1.1, { light = false })
		end
	end

	-- 5. Đá biển
	for _, s in WorldLayout.Stacks do
		add("WorldStack", CFrame.new(s.x, SEA, s.z) * CFrame.Angles(0, s.yaw, 0), 800, s.size)
	end

	-- 6. Mây trôi và núi mờ xa chân trời: hai lớp, lớp xa lớn và nhạt nhờ sương
	for i = 1, 12 do
		local a = i * 2.4
		local r = 240 + (i * 97 % 1100)
		add("WorldCloud", CFrame.new(cos(a) * r, 150 + (i * 37 % 170), sin(a) * r) * CFrame.Angles(0, a, 0), math.huge, 1.6 + (i % 4) * 0.7, { motion = "Cloud", light = if i > 7 then false else nil })
	end
	-- Núi xa: ba lớp màu ĐẶC, càng xa càng nhạt về màu trời; nhiều dáng (cột, đồi lệch đỉnh, khối, đá nhọn), cỡ và góc khác nhau;
	-- chân chìm dưới biển và quấn dải sương (mây thấp) nên không thấy đường chân
	local TINT = { Color3.fromRGB(205, 222, 242), Color3.fromRGB(226, 238, 250), Color3.fromRGB(255, 255, 255) }
	local SHAPES = { "WorldFarA", "WorldFarB", "WorldFarC", "WorldFarD" }
	local farRand = rng(777)
	for layer, spec in { { 12, 1560, 1700, 1.0, 1.8, 18 }, { 14, 1820, 2050, 1.8, 3, 40 }, { 12, 2200, 2500, 2.8, 4.4, 70 } } do
		local n, r0, r1, s0, s1, sink = spec[1], spec[2], spec[3], spec[4], spec[5], spec[6]
		local a0 = farRand() * 6.28
		for i = 1, n do
			-- góc không đều: có chỗ dày có chỗ thưa
			local a = a0 + (i - 1 + (farRand() - 0.5) * 1.5) / n * math.pi * 2
			local r = r0 + farRand() * (r1 - r0)
			local s = s0 + farRand() * (s1 - s0)
			local shape = SHAPES[1 + floor(farRand() * #SHAPES)]
			local stretch = Vector3.new(s * (0.7 + farRand() * 1.1), s * (0.6 + farRand() * 1), s * (0.7 + farRand() * 1.1))
			add(shape, CFrame.new(cos(a) * r, SEA - sink * (0.3 + farRand() * 0.6), sin(a) * r) * CFrame.Angles(0, farRand() * 6.28, 0), math.huge, stretch, { tint = TINT[layer], light = false })
		end
	end
	for i = 1, 10 do
		local a = i / 10 * math.pi * 2 + sin(i * 3) * 0.1
		local r = 1450 + (i * 61) % 380
		add("WorldCloud", CFrame.new(cos(a) * r, SEA + 8, sin(a) * r) * CFrame.Angles(0, a * 3, 0), math.huge, Vector3.new(7 + i % 4, 0.9, 7 + (i * 3) % 4), { light = false })
	end
end

return SceneDress
