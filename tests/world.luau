-- Kiểm tra thế giới: không chồng lấn, bay lọt, trong biên, ngân sách khối và Terrain.
-- Chạy: tools/lune run tests/world.luau
local fs = require("@lune/fs")
local K = require("../src/server/World/KarstShape")
local L = require("../src/shared/WorldLayout")
local newScene = require("../art/world/tools/scene")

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
local function flat(a, b)
	return math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2)
end
-- Hướng chia đều trên mặt cầu
local DIRS = {}
for k = 1, 220 do
	local v = 1 - 2 * (k - 0.5) / 220
	local q, a = math.sqrt(1 - v * v), k * 2.39996
	DIRS[k] = { q * math.cos(a), v, q * math.sin(a) }
end
-- Bán kính cầu trống lớn nhất quanh một điểm (tới giới hạn)
local function clearance(x, y, z, limit)
	for r = 2, limit, 1 do
		for _, d in DIRS do
			if K.depthAt(x + d[1] * r, y + d[2] * r, z + d[3] * r) > 0 then
				return r - 1
			end
		end
	end
	return limit
end
local function along(path, step, fn)
	for i = 1, #path - 1 do
		local a, b = path[i], path[i + 1]
		local length = math.sqrt((b.x - a.x) ^ 2 + (b.y - a.y) ^ 2 + (b.z - a.z) ^ 2)
		for s = 0, length, step do
			local t = s / length
			fn(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.z + (b.z - a.z) * t, i)
		end
	end
end

print("Động Ngọc")
for name, path in { ["đường bay chính"] = L.Cave.flight, ["nhánh hồ ngọc"] = L.Cave.gallery } do
	local worst, where = math.huge, nil
	along(path, 5, function(x, y, z)
		local c = clearance(x, y, z, 30)
		if c < worst then
			worst, where = c, string.format("%.0f, %.0f, %.0f", x, y, z)
		end
	end)
	print(string.format("       %s: bán kính trống nhỏ nhất %d stud tại (%s)", name, worst, where))
	check(name .. " rộng ít nhất 18 stud mọi phía", worst >= 18, worst)
end
local south, north, high = -400, -400, 0
while K.hollow(2, 40, south) > 0 and south < -285 do
	south += 1
end
while K.hollow(2, 40, north) > 0 and north > -515 do
	north -= 1
end
for y = 40, 110 do
	if K.hollow(-4, y, -372) > 0 then
		high = y
	else
		break
	end
end
local low = 40
while K.hollow(-4, low, -372) > 0 and low > -12 do
	low -= 1
end
print(string.format("       đại sảnh dài %d, cao %d stud", south - north, high - low))
check("đại sảnh dài từ 200, cao từ 80 stud", south - north >= 199 and high - low >= 80, `{south - north} x {high - low}`)
check("trong động có ánh sáng động, ngoài sân thì không", L.insideCave(0, 40, -390) == 1 and L.insideCave(-106, 30, -400) == 1 and L.insideCave(0, 30, -225) == 0 and L.insideCave(0, 10, 0) == 0 and L.insideCave(118, 52, -432) == 0, "sai")

-- Vách động kín: tia từ giữa đại sảnh ra Bắc, Tây Nam, Đông Nam phải gặp đá trước khi ra trời
local leak
for deg = 150, 210, 5 do
	for y = 12, 60, 12 do
		local a, hit = math.rad(deg), false
		for r = 30, 150, 2 do
			if K.depthAt(2 + math.sin(a) * r, y, -400 + math.cos(a) * r) > 0 then
				hit = true
				break
			end
		end
		leak = leak or (not hit and `{deg} độ, y {y}`)
	end
end
check("vách sau đại sảnh kín", not leak, leak)

print("Vòng sáng")
local ringWorst, ringAt = math.huge, 0
for i, r in L.Rings do
	local c = clearance(r.x, r.y, r.z, 16)
	if c < ringWorst then
		ringWorst, ringAt = c, i
	end
end
check("mọi vòng (bán kính 10) có khoảng trống quanh ít nhất 13 stud", ringWorst >= 13, `vòng {ringAt}: {ringWorst}`)
local blocked, routeLength = nil, 0
along(L.Rings, 4, function(x, y, z, i)
	routeLength += 4
	for _, d in DIRS do
		if K.depthAt(x + d[1] * 7, y + d[2] * 7, z + d[3] * 7) > 0 then
			blocked = blocked or i
			break
		end
	end
end)
check("đường thẳng nối các vòng không đâm vào đá", blocked == nil, "sau vòng " .. tostring(blocked))
check("bay hết đường đua dưới 50 giây ở tốc độ 45", routeLength / 45 < 50, routeLength / 45)

print("Khoảng cách")
local islands = {}
for _, i in K.ISLETS do
	if i.kind ~= "Massif" and i.name ~= "GoMe" then
		table.insert(islands, { name = i.name, x = i.x, z = i.z, r = i.reach * 0.86 })
	end
end
table.insert(islands, { name = "RongMe", x = L.Mother.x, z = L.Mother.z, r = L.Mother.radius })
table.insert(islands, { name = "HonRuong", x = L.Terraces.x, z = L.Terraces.z, r = L.Terraces.reach })
local clash
for a, p in islands do
	for b = a + 1, #islands do
		local q = islands[b]
		if flat(p, q) < p.r + q.r then
			clash = p.name .. " - " .. q.name
		end
	end
	for _, n in L.Nests do
		if flat(p, n) < p.r + n.radius + 8 then
			clash = p.name .. " - tổ " .. n.index
		end
	end
	if flat(p, { x = 0, z = 0 }) < p.r + L.Plaza.EdgeRadius + 20 then
		clash = p.name .. " - quảng trường"
	end
	local dx = math.max(L.Massif.minX - p.x, 0, p.x - L.Massif.maxX)
	local dz = math.max(L.Massif.minZ - p.z, 0, p.z - L.Massif.maxZ)
	if math.sqrt(dx * dx + dz * dz) < p.r - 14 then
		clash = p.name .. " - Động Ngọc"
	end
	if flat(p, { x = 0, z = 0 }) + p.r > L.Radius then
		clash = p.name .. " ra ngoài biên"
	end
end
check("đảo, Rồng Mẹ, tổ, sân, núi động không chồng nhau và nằm trong biên " .. L.Radius, clash == nil, clash)
local nearest = math.huge
for a, n in L.Nests do
	for b = a + 1, #L.Nests do
		nearest = math.min(nearest, flat(n, L.Nests[b]))
	end
	assert(flat(n, { x = 0, z = 0 }) - n.radius > L.Plaza.EdgeRadius, "tổ chạm sân")
end
check("hai tổ gần nhau nhất vẫn cách tâm ít nhất 45 stud (sân tổ rộng 36, rồng dài 33)", nearest >= 45 and #L.Nests == 16, nearest)
local spotClash
for a, s in L.CrystalSpots do
	for b = a + 1, #L.CrystalSpots do
		if flat(s, L.CrystalSpots[b]) < 12 then
			spotClash = `{a} - {b}`
		end
	end
	for _, r in L.Rings do
		if flat(s, r) < 10 and s.y and r.y < s.y + 16 then
			spotClash = "vòng"
		end
	end
	if s.zone == 2 then
		for _, p in L.Cave.pools do
			if flat(s, p) < p.radius + 4.5 then
				spotClash = `ngọc {a} trong hồ`
			end
		end
		for _, p in L.Cave.pillars do
			if flat(s, p) < p.radius + 5 then
				spotClash = `ngọc {a} trong cột đá`
			end
		end
	end
end
check("các cụm ngọc không chồng nhau, không nằm trong hồ hay cột đá", spotClash == nil, spotClash)
local z2 = 0
local zone = L.Zones[1]
for _, s in L.CrystalSpots do
	local inside = s.x > zone.minX and s.x < zone.maxX and s.z > zone.minZ and s.z < zone.maxZ
	assert(inside == (s.zone == 2), "ngọc nằm sai vùng")
	z2 += if s.zone == 2 then 1 else 0
end
check("vùng 2 có ít nhất 10 cụm ngọc, đúng vùng", z2 >= 10, z2)

local overlap
for a, p in K.ISLETS do
	for b = a + 1, #K.ISLETS do
		local q = K.ISLETS[b]
		if math.abs(p.x - q.x) < p.reach + q.reach and math.abs(p.z - q.z) < p.reach + q.reach then
			overlap = p.name .. " - " .. q.name
		end
	end
end
check("các ô ghi Terrain không đè nhau", overlap == nil, overlap)

print("Dựng thật")
local scene = newScene()
local W = scene.server.World
local yard, spawnLocation, yardCrystals = scene.require(W.YardBuilder).build()
local result = scene.require(W.WorldBuilder).build(yard)
check("giá trị trả về đúng CONTRACT", #yardCrystals == 6 and #result.nests == 16 and #result.crystals == #L.CrystalSpots and result.eggStand and result.handbook, "thiếu")
local bad
for i, spot in result.crystals do
	local p = spot.position
	if p.Y < 1 or (spot.zone == 2 and (p.Y > 14 or K.hollow(p.X, p.Y + 5, p.Z) < 3)) or (spot.zone == 1 and K.depthAt(p.X, p.Y + 5, p.Z) > 0) then
		bad = `{i}: {p}`
	end
end
check("ngọc đứng trên mặt đất, có chỗ trống phía trên", bad == nil, bad)
local kit = scene.require(W.NestKit)
bad = nil
for i, pose in result.nests do
	local n = L.Nests[i]
	local pedestal = (pose * require("@lune/roblox").CFrame.new(0, 0, -6)).Position
	local want = (kit.frame(n) * require("@lune/roblox").CFrame.new(kit.PEDESTAL)).Position
	if (pedestal - want).Magnitude > 0.3 then
		bad = i
	end
end
check("đứng ở tổ thì bệ trứng cách đúng 6 stud trước mặt", bad == nil, bad)
kit.setOwner(3, "Dương", "Fire")
local nest = scene.Workspace.DBBWorld.ToRong.To3
check("setOwner đổi tên và hệ", nest:GetAttribute("Element") == "Fire" and nest.BangTen.Chu.Noi.Text:find("Dương") ~= nil, "không đổi")
kit.setOwner(3, nil, nil)
check("trả tổ thì về trạng thái trống", nest:GetAttribute("Element") == nil and nest.BangTen.Chu.Noi.Text:find("trống") ~= nil, "không đổi")
kit.setOwner(99, "x", "y")

-- Cửa động và Tam quan: không khối va chạm nào chắn đường bay
local boxes, count = {}, 0
for _, name in { "DBBYard", "DBBWorld" } do
	for _, p in scene.Workspace[name]:GetDescendants() do
		if p:IsA("BasePart") then
			count += 1
			if p.CanCollide and p.Size.Magnitude < 300 then
				table.insert(boxes, p)
			end
		end
	end
end
print("       số khối phía server (chưa kể ngọc): " .. count .. ", ngọc thêm " .. (#L.CrystalSpots + 6) * 18)
check("khối tĩnh không quá 3500", count + (#L.CrystalSpots + 6) * 18 <= 3500, count)
local V = require("@lune/roblox").Vector3
local function hits(x, y, z, r)
	for _, p in boxes do
		local d = p.CFrame:PointToObjectSpace(V.new(x, y, z))
		local h = p.Size / 2
		local ex, ey, ez = math.max(math.abs(d.X) - h.X, 0), math.max(math.abs(d.Y) - h.Y, 0), math.max(math.abs(d.Z) - h.Z, 0)
		if ex * ex + ey * ey + ez * ez < r * r then
			return p.Name
		end
	end
	return nil
end
local wall
along(L.Rings, 5, function(x, y, z, i)
	wall = wall or (hits(x, y, z, 6) and `{hits(x, y, z, 6)} sau vòng {i}`)
end)
along(L.Cave.flight, 5, function(x, y, z)
	wall = wall or hits(x, y, z, 18)
end)
check("không khối nào chắn đường đua và đường bay trong động", wall == nil, wall)
local s = spawnLocation.CFrame.Position
check("chỗ xuất hiện có sàn ngay bên dưới", hits(s.X, s.Y - 0.6, s.Z, 0.3) ~= nil, "hụt")
-- Lối đi bộ: từ sân ra từng tổ, mỗi bước 1 stud phải có mặt đứng, chênh không quá 2,2 stud
local function standAt(x, z, y)
	local best
	for _, p in boxes do
		local size = p.Size
		local reach = size.Magnitude / 2
		local c = p.CFrame.Position
		if math.abs(c.X - x) < reach and math.abs(c.Z - z) < reach then
			local h = y + 2.4
			while h > y - 2.6 do
				local d = p.CFrame:PointToObjectSpace(V.new(x, h, z))
				if math.abs(d.X) <= size.X / 2 and math.abs(d.Y) <= size.Y / 2 and math.abs(d.Z) <= size.Z / 2 then
					best = math.max(best or -99, h)
					break
				end
				h -= 0.2
			end
		end
	end
	return best
end
local lost
for _, n in L.Nests do
	local side = if n.x < 0 then -1 else 1
	local a0, a1 = math.rad(L.NestWalk.bridgeDeg) * side, math.atan2(n.x, -n.z)
	local route = {}
	for r = 76, L.NestWalk.radius do
		table.insert(route, { math.sin(a0) * r, -math.cos(a0) * r })
	end
	for t = 0, 1, 0.01 do
		local a = a0 + (a1 - a0) * t
		table.insert(route, { math.sin(a) * L.NestWalk.radius, -math.cos(a) * L.NestWalk.radius })
	end
	local r0 = L.NestWalk.radius
	local r1 = math.sqrt(n.x ^ 2 + n.z ^ 2) + (if n.outer then -12 else 12)
	for t = 0, 1, 0.05 do
		local r = r0 + (r1 - r0) * t
		table.insert(route, { math.sin(a1) * r, -math.cos(a1) * r })
	end
	local y = 0
	for _, p in route do
		local g = standAt(p[1], p[2], y)
		if not g then
			lost = lost or string.format("tổ %d hụt chân tại %.0f, %.0f", n.index, p[1], p[2])
			break
		end
		y = g
	end
end
check("đi bộ được từ sân tới cả 16 tổ", lost == nil, lost)

print("Terrain")
local voxels, largest = 0, 0
for _, v in scene.voxels do
	local n = v.size.X * v.size.Y * v.size.Z / 64
	voxels += n
	largest = math.max(largest, n)
end
print(string.format("       %d lần ghi, %.0f nghìn ô, lần lớn nhất %.0f nghìn ô", #scene.voxels, voxels / 1000, largest / 1000))
check("mỗi ô đất đúng một lần WriteVoxels, không quá 45 nghìn ô", #scene.voxels == #K.ISLETS and largest <= 45000, largest)
local started = os.clock()
for _, i in K.ISLETS do
	for x = i.x - i.reach, i.x + i.reach, 16 do
		for y = -10, i.top, 8 do
			for z = i.z - i.reach, i.z + i.reach, 16 do
				K.depth(i, x, y, z)
			end
		end
	end
end
print(string.format("       ước tính tổng thời gian tính đá: %.1f giây, chia mỗi khung 6 ms", (os.clock() - started) * 32))

print("Cảnh phía client")
local C = scene.client.World
local scenery = scene.require(C.Scenery)
scenery.build("High")
scene.require(C.Ambience).build("High")
scene.require(C.NestDress).buildEggs("High")
local used, near, all = {}, 0, scenery.all()
local tris, seen = 0, {}
for _, prop in all do
	local name = prop.item.mesh
	if not used[name] then
		used[name] = tonumber(fs.readFile("src/shared/MeshData/" .. name .. ".luau"):match("triangles=(%d+)"))
		seen[#seen + 1] = name
	end
	if (prop.cf.Position - V.new(0, 10, 30)).Magnitude < prop.range then
		near += 1
		tris += used[name] * (if prop.rim then 2 else 1)
	end
end
print(string.format("       %d vật từ %d loại mesh; đứng ở sân: %d vật hiện, %.0f nghìn tam giác", #all, #seen, near, tris / 1000))
check("mọi mesh trong danh sách đều có dữ liệu", not scene.warned, "thiếu mesh")
check("cảnh nhìn từ sân dưới 200 nghìn tam giác", tris < 200000, tris)
local V0 = V.new(0, 12, 30)
local before = gcinfo()
local ambience, dress = scene.require(C.Ambience), scene.require(C.NestDress)
for f = 1, 90 do
	scenery.step(V0)
	ambience.step(f / 30, V0, 0)
	dress.step(1 / 30, f / 30, V0)
	ambience.step(f / 30, V.new(0, 40, -390), 1)
end
check("chạy 90 khung hình cử động không lỗi", true)
print(string.format("\nKết quả: %d đạt, %d lỗi (bộ nhớ +%d KB)", passed, failed, gcinfo() - before))
if failed > 0 then
	error("Có bài kiểm tra lỗi")
end
