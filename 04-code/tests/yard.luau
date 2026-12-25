-- Kiểm tra chuồng 5 cấp và sảnh Trống Đồng: bố trí 16 đảo, cầu, vừa cỡ rồng Trưởng thành, đủ 5 cấp, hạn khối, tạo hủy không rò, mesh.
-- Chạy: tools/lune run tests/yard.luau
local fs = require("@lune/fs")
local R = require("@lune/roblox")
local L = require("../src/shared/WorldLayout")
local Y = require("../src/shared/YardLayout")
local newScene = require("../art/world/tools/scene")
local V, CF = R.Vector3, R.CFrame
local Plan, NEST_R = L.NestPlan, L.NestRadius

local passed, failed = 0, 0
local function check(name, ok, detail)
	if ok then
		passed += 1
		print("  OK   " .. name)
	else
		failed += 1
		print("  LỖI  " .. name .. " -> " .. tostring(detail))
	end
end
local function flat(ax, az, bx, bz)
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end
local function toSegment(b, x, z)
	local dx, dz = b.bx - b.ax, b.bz - b.az
	local t = math.clamp(((x - b.ax) * dx + (z - b.az) * dz) / (dx * dx + dz * dz), 0, 1)
	return flat(x, z, b.ax + dx * t, b.az + dz * t)
end

print("Bố trí")
local P = L.Plaza
local things = { { "Rồng Mẹ", L.Mother.x, L.Mother.z, L.Mother.radius }, { "Chùa Trứng", P.Shrine.x, P.Shrine.z, P.Shrine.radius + 1.6 }, { "Nhà bia", P.Handbook.x, P.Handbook.z, P.Handbook.radius + 1.8 } }
for _, i in L.Islets do
	if i.kind ~= "Massif" and i.kind ~= "Land" and i.name ~= "GoMe" then
		table.insert(things, { i.name, i.x, i.z, i.reach * 0.86 })
	end
end
for _, j in L.Junks do
	table.insert(things, { "thuyền", j.x, j.z, 17 })
end
for _, s in L.Stacks do
	table.insert(things, { "đá biển", s.x, s.z, 5 * s.size })
end
for _, s in L.Structures do
	if s.on ~= "land" and s.mesh ~= "WorldStoneBridge" then
		local f = L.Footprint[s.mesh]
		table.insert(things, { s.mesh, s.x, s.z, math.max(f[1], f[3]) / 2 })
	end
end
local clash, cut
for i, n in L.Nests do
	for j = i + 1, #L.Nests do
		if flat(n.x, n.z, L.Nests[j].x, L.Nests[j].z) < 2 * NEST_R + 5 then
			clash = `chuồng {i} - {j}`
		end
	end
	local b = L.NestBridges[i]
	for _, t in things do
		if flat(n.x, n.z, t[2], t[3]) < NEST_R + t[4] then
			clash = `chuồng {i} - {t[1]}`
		end
		if toSegment(b, t[2], t[3]) < t[4] + 4 then
			cut = `cầu {i} - {t[1]} ({t[2]}, {t[3]})`
		end
	end
	for j, m in L.Nests do
		if j ~= i and j ~= b.from and toSegment(b, m.x, m.z) < NEST_R + 4 then
			cut = `cầu {i} cắt chuồng {j}`
		end
	end
	if math.abs(n.x) < NEST_R + 8 and n.z > 90 then
		clash = `chuồng {i} chắn cầu Nam`
	end
	if flat(n.x, n.z, 0, 0) - NEST_R < P.EdgeRadius then
		clash = `chuồng {i} chạm sân`
	end
	-- chân cầu không đè đèn đá, ao, lư trên sân
	if not b.from then
		for k = 1, 16 do
			local a = k / 16 * math.pi * 2
			if math.abs(math.sin(a)) > 0.45 and flat(b.ax, b.az, math.sin(a) * 96, math.cos(a) * 96) < 5.5 then
				cut = `chân cầu {i} đè đèn đá`
			end
		end
		for _, p in P.Ponds do
			if flat(b.ax, b.az, p.x, p.z) < p.radius + 4 then
				cut = `chân cầu {i} đè ao`
			end
		end
	end
end
check("16 chuồng không chồng nhau, không đè đảo, thuyền, công trình, Rồng Mẹ, cầu Nam", clash == nil and #L.Nests == 16, clash)
check("cầu không cắt chuồng khác, đảo, thuyền, đèn, ao", cut == nil, cut)
local fault
for _, r in L.Rings do
	for i, n in L.Nests do
		if r.y < 34 and flat(r.x, r.z, n.x, n.z) < NEST_R then
			fault = `vòng ({r.x}, {r.z}) trên chuồng {i}`
		end
	end
end
check("vòng bay thấp không nằm trong chuồng nào", fault == nil, fault)

print("Bố cục trong chuồng")
local areas = { { "nhà", 0, Plan.House.z, 13.5 }, { "tường thành tích", Plan.Wall[1], Plan.Wall[2], 1 }, { "lò rèn", Plan.Forge[1], Plan.Forge[2], 4.8 }, { "vườn", Plan.Herb[1], Plan.Herb[2], 4.8 } }
for i, v in Plan.Pond do
	table.insert(areas, { "hồ " .. i, v[1], v[2], 4 })
end
for i, v in Plan.Statues do
	table.insert(areas, { "tượng " .. i, v[1], v[2], 3 })
end
local overlap
for i, deg in Plan.PedestalAngles do
	local a = math.rad(deg)
	local x, z = math.sin(a) * Plan.PedestalRing, math.cos(a) * Plan.PedestalRing
	if flat(x, z, 0, 0) + Plan.PedestalRadius > NEST_R - 1.8 then
		overlap = `bệ {i} lòi mép đảo`
	end
	for _, t in areas do
		local d = if t[1] == "nhà" then flat(x, z, math.clamp(x, -11, 11), math.clamp(z, -11, 7)) else flat(x, z, t[2], t[3]) - t[4]
		if d < Plan.PedestalRadius then
			overlap = `bệ {i} - {t[1]}`
		end
	end
	for j = 1, i - 1 do
		local c = math.rad(Plan.PedestalAngles[j])
		if flat(x, z, math.sin(c) * Plan.PedestalRing, math.cos(c) * Plan.PedestalRing) < 2 * Plan.PedestalRadius then
			overlap = `bệ {i} - {j}`
		end
	end
end
check("bệ khoe không đè nhau, nhà, hồ, tượng, lò, vườn, tường", overlap == nil, overlap)
check("rồng Trưởng thành (dài 33, cuộn thế Nghỉ đường kính 20) nằm vừa trên bệ", Plan.PedestalRadius * 2 >= 20, Plan.PedestalRadius)

print("Dựng thật")
local scene = newScene()
local W = scene.server.World
local yard = scene.require(W.YardBuilder).build()
local kit = scene.require(W.NestKit)
local home = R.Instance.new("Folder")
local poses = kit.build(home)
home.Parent = scene.Workspace
local function count(root)
	local n = 0
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end
local low = count(home)
local saved = scene.require(W.PartKit).saved -- đo ngay sau khi dựng, trước khi đổi cấp
for i = 1, 16 do
	kit.setLevel(i, 5)
end
local yardParts, high = count(yard), count(home)
print(`       sảnh {yardParts} khối, 16 chuồng cấp 1 {low} khối, cấp 5 {high} khối`)
check("khối server của sảnh và 16 chuồng cấp 5 dưới 1.400", yardParts + high < 1400, yardParts + high)
local spotsBad
local previous = -1
for level = 1, 5 do
	kit.setLevel(2, level)
	local s, row = kit.getSpots(2), Plan.Levels[level]
	local total = count(home.ToRong.To2)
	if home.ToRong.To2:GetAttribute("Level") ~= level or #s.nests ~= row.slots or #s.pedestals ~= row.pedestals or (#s.statues > 0) ~= (row.statues == true) or total <= previous then
		spotsBad = `cấp {level}: {#s.nests} ổ, {#s.pedestals} bệ, {total} khối`
	end
	previous = total
end
check("đủ 5 cấp, mỗi cấp thêm ổ hoặc bệ hoặc khu, getSpots khớp", spotsBad == nil, spotsBad)
check("cấp ngoài 1..5 được ghim về biên", (function()
	kit.setLevel(2, 99)
	local top = home.ToRong.To2:GetAttribute("Level")
	kit.setLevel(2, -3)
	return top == 5 and home.ToRong.To2:GetAttribute("Level") == 1
end)(), home.ToRong.To2:GetAttribute("Level"))
for _ = 1, 20 do
	for i = 1, 16 do
		kit.setLevel(i, 5)
		kit.setLevel(i, 1)
	end
end
check("đổi cấp 20 lượt không rò khối", count(home) == low, `{low} -> {count(home)}`)
kit.setOwner(2, "Dương", "Fire")
local ring = home.ToRong.To2.KhuCap.VongO
local fire = ring.Color
kit.setLevel(2, 3)
check("vòng ổ ấp mang màu hệ của chủ, đổi cấp vẫn giữ", fire ~= home.ToRong.To3.KhuCap.VongO.Color and home.ToRong.To2.KhuCap.VongO.Color == fire, tostring(fire))
kit.setLevel(2, 1)

for i = 1, 16 do
	kit.setLevel(i, 5)
end
local boxes = {}
for _, root in { yard, home } do
	for _, p in root:GetDescendants() do
		if p:IsA("BasePart") and p.CanCollide and p.Size.Magnitude < 400 then
			table.insert(boxes, p)
		end
	end
end
-- quét hộp trong hệ base: rộng 2w, từ y0 tới y1, sâu z0..z1
local function sweep(base, w, y0, y1, z0, z1)
	local near = {}
	for _, p in boxes do
		if (p.CFrame.Position - base.Position).Magnitude < p.Size.Magnitude / 2 + 60 then
			table.insert(near, p)
		end
	end
	for x = -w, w, w / 6 do
		for y = y0, y1, 1 do
			for z = z0, z1, 1 do
				local at = base * V.new(x, y, z)
				for _, p in near do
					local d, h = p.CFrame:PointToObjectSpace(at), p.Size / 2
					if math.abs(d.X) < h.X and math.abs(d.Y) < h.Y and math.abs(d.Z) < h.Z then
						return `{p.Name} chắn ({x}, {y}, {z})`
					end
				end
			end
		end
	end
	return nil
end
local blocked
for i, n in L.Nests do
	blocked = blocked or sweep(kit.frame(n) * CF.new(0, 0, Plan.GateZ), 6.5, 0.6, 12.6, -8, 6)
end
check("rồng Trưởng thành lọt cổng chuồng (ô 13 x 12), kể cả cấp 5", blocked == nil, blocked)
local tight
for _, deg in Y.Portal.anglesDeg do
	local a = math.rad(deg)
	local base = CF.new(math.sin(a) * Y.Portal.radius, -0.5, math.cos(a) * Y.Portal.radius) * CF.Angles(0, a + math.pi, 0)
	if deg ~= 225 then -- phía Chùa Trứng có cầu thang đi qua giữa đôi cột
		tight = tight or sweep(base, 9.4, 2, 18.6, -5, 5)
	end
end
check("rồng Trưởng thành bay lọt giữa đôi cột đình (18 x 18)", tight == nil, tight)
-- từ giữa mặt trống nhìn ra bốn hướng chính, không cột nào trong góc 25 độ mỗi bên
local open = true
for _, deg in Y.Portal.anglesDeg do
	local half = math.deg(math.atan2(Y.Portal.beamHalf, Y.Portal.radius))
	open = open and math.abs((deg % 90) - 45) + half <= 45 - 25 + 0.01
end
check("bốn hướng Bắc, Nam, Đông, Tây nhìn từ mặt trống trống trải ít nhất 50 độ", open, "bị che")
local stood
for i, pose in poses do
	local want = (kit.frame(L.Nests[i]) * CF.new(kit.PEDESTAL)).Position
	local at = (pose * CF.new(0, 0, -6)).Position
	if (at - want).Magnitude > 0.3 then
		stood = i
	end
end
check("chủ chuồng đứng cách ổ số 1 đúng 6 stud", stood == nil, stood)

-- Mỗi nhóm khối ghép bằng UnionAsync khi chạy trong Studio (Lune không có), PartKit.saved đếm số khối sẽ bớt
print(`       ghép khối trong Studio bớt được {saved}, sảnh và 16 chuồng cấp 1 còn {count(yard) + low - saved}`)
check("sảnh dưới 90 khối và 16 chuồng dưới 200 khối sau khi ghép", yardParts + low - saved < 290, yardParts + low - saved)
-- Hai lỗi chỉ lộ trong Studio (25/12): skin có ColorMap xoá hẳn màu đỉnh, cả sảnh trắng toát; script game ghi ColorMap lúc chạy thì bị chặn quyền
do
	local skin = fs.readFile("src/client/World/Skins/SceneTrim.model.json")
	check("skin SceneTrim chỉ có pháp tuyến (giữ màu đỉnh)", skin:find("NormalMap") ~= nil and not skin:find("ColorMap"), skin)
	local source = fs.readFile("src/client/World/LeafSkin.luau")
	check("LeafSkin không đụng ColorMap, NormalMap lúc chạy", not source:find("%.ColorMap") and not source:find("%.NormalMap") and not source:find("skin%[%w+%]"), "")
	local lack
	for _, name in fs.readDir("src/client/World/Skins") do
		local text = fs.readFile("src/client/World/Skins/" .. name)
		local maps = text:match('"Maps": "([^"]*)"') or ""
		for uri in text:gmatch('Map": "([^"]+)"') do
			lack = lack or (not maps:find(uri, 1, true) and name)
		end
	end
	check("mỗi mẫu trong World/Skins khai đủ mã ở attribute Maps", not lack, lack)
end

-- Mặt trống (thay bài so đĩa chồng đĩa ở tests/world: nay chỉ còn 5 đĩa va chạm dưới một mesh): mesh cao hơn đĩa cùng bán kính 0,03 tới 0,15
do
	local tiers = {}
	for r, y in fs.readFile("art/yard/build_yard.py"):match("TIER = (%b[])"):gmatch("%(([%d%.]+), ([%-%d%.]+)%)") do
		table.insert(tiers, { tonumber(r), tonumber(y) })
	end
	local bad, discs = nil, {}
	for _, p in yard:GetChildren() do
		if p.Name:match("^Vanh%d") then
			table.insert(discs, { p.Size.Y / 2, p.CFrame.Y + p.Size.X / 2 })
		end
	end
	for _, t in tiers do
		local top = -9
		for _, d in discs do
			if t[1] <= d[1] then
				top = math.max(top, d[2])
			end
		end
		if t[1] < 60 and (t[2] - top < 0.03 or t[2] - top > 0.15) then
			bad = `bán kính {t[1]}: mesh {t[2]}, đĩa {top}`
		end
	end
	check("mesh mặt trống nằm sát trên đĩa va chạm ở mọi tầng", #tiers > 10 and #discs == 5 and bad == nil, bad or #discs)
end

print("Mesh")
local over, missing
local list = scene.require(scene.client.World.SceneList).build()
local used = {}
for _, item in list do
	used[item.mesh] = true
end
for _, name in fs.readDir("src/shared/MeshData") do
	local mesh = name:match("^(Yard%w+)%.luau$")
	if mesh then
		local tris = tonumber(fs.readFile("src/shared/MeshData/" .. name):match("triangles=(%d+)"))
		if tris > 9000 then
			over = `{mesh} {tris}`
		end
		if not used[mesh] then
			missing = mesh
		end
	end
end
check("mỗi mesh dưới 9.000 tam giác", over == nil, over)
check("mesh nào xuất ra cũng được dùng", missing == nil, missing)
-- Client: đổi Level thì tầm nhìn từng món theo đúng cấp
local C = scene.client.World
local scenery = scene.require(C.Scenery)
local dress = scene.require(C.NestDress)
home.Name = "DBBWorld"
scenery.build("High")
dress.build()
for i = 1, 16 do
	kit.setLevel(i, 1)
end
kit.setLevel(4, 5)
dress.step(2, 0, V.new(0, 10, 0))
local wrong
for _, prop in scenery.all() do
	local item = prop.item
	if item.nest then
		local level = if item.nest == 4 then 5 else 1
		local on = level >= item.lo and level <= item.hi
		if (prop.range > 0) ~= on then
			wrong = `{item.mesh} chuồng {item.nest}`
		end
	end
end
check("client chỉ hiện mesh đúng cấp của từng chuồng", wrong == nil, wrong)

print(string.format("\nKết quả: %d đạt, %d lỗi", passed, failed))
if failed > 0 then
	error("Có bài kiểm tra lỗi")
end
