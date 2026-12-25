-- Kiểm tra thế giới: không chồng lấn, bay lọt, trong biên, đất liền nối liền, công trình đứng trên đất, ngân sách khối và Terrain.
-- Chạy: tools/lune run tests/world.luau        (thêm "fast" để bỏ phần dựng thật và cảnh client khi đang chỉnh bản đồ)
local fs = require("@lune/fs")
local process = require("@lune/process")
local K = require("../src/server/World/KarstShape")
local L = require("../src/shared/WorldLayout")
local newScene = require("../art/world/tools/scene")
local fast = process.args[1] == "fast"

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
local SEA = L.SeaLevel
-- Hướng chia đều trên mặt cầu
local function directions(count)
	local list = {}
	for k = 1, count do
		local v = 1 - 2 * (k - 0.5) / count
		local q, a = math.sqrt(1 - v * v), k * 2.39996
		list[k] = { q * math.cos(a), v, q * math.sin(a) }
	end
	return list
end
local DIRS, DIRS_FEW = directions(220), directions(48)
-- Bán kính cầu trống lớn nhất quanh một điểm (tới giới hạn)
local function clearance(x, y, z, limit, dirs)
	for r = 2, limit, 1 do
		for _, d in dirs or DIRS do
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

print("Quy mô và vùng")
check("bán kính thế giới 4000 (bản đồ đảo tách rời, trước là 1500), trần 420", L.Radius == 4000 and L.Ceiling == 420, `{L.Radius} {L.Ceiling}`)
check("quảng trường rộng gấp ít nhất 1,45 lần cũ (bán kính 82)", (L.Plaza.Radius / 82) ^ 2 >= 1.45, L.Plaza.Radius)
local regionClash
for a, p in L.Regions do
	for b = a + 1, #L.Regions do
		local q = L.Regions[b]
		if flat(p, q) < p.radius + q.radius then
			regionClash = p.id .. " - " .. q.id
		end
	end
	if math.sqrt(p.x ^ 2 + p.z ^ 2) + p.radius > L.Radius then
		regionClash = p.id .. " ra ngoài biên"
	end
end
check("ít nhất 9 vùng có tên, không chồng nhau, nằm trong biên", #L.Regions >= 9 and regionClash == nil, regionClash or #L.Regions)
local known = {}
for _, r in L.Regions do
	known[r.id] = true
end
local lost
for _, s in L.Structures do
	if not (known[s.region] or s.region == "CauNam" or s.region == "Vinh") then
		lost = s.region
	end
	if s.mesh ~= "WorldStoneBridge" and not L.Footprint[s.mesh] then
		lost = s.mesh .. " thiếu Footprint"
	end
end
check("mọi công trình thuộc một vùng có tên và có cỡ", lost == nil, lost)
local highest = 0
for _, c in L.Comps do
	if c.kind == "Spire" then
		highest = math.max(highest, c.h)
	end
end
local temple
for _, s in L.Structures do
	if s.mesh == "WorldTemple" then
		temple = s
	end
end
check("đền đứng trên đỉnh núi cao nhất, khoảng 350 stud", temple ~= nil and highest >= 340 and temple.y >= 340 and temple.y + 46 < L.Ceiling, temple and temple.y)
local peakG = L.landHeight(temple.x, temple.z)
check("đỉnh núi phẳng đủ cho đền 50 x 50", math.abs(L.landHeight(temple.x + 30, temple.z + 30) - peakG) < 1.5 and math.abs(L.landHeight(temple.x - 30, temple.z - 30) - peakG) < 1.5, peakG)
local gates, gateBad = 0, nil
for _, s in L.Structures do
	if s.mesh == "WorldGateGrand" then
		gates += 1
		gateBad = gateBad or (L.GATE_OPEN < 26 and "lối hẹp")
	end
end
check("Hoa Lư có ít nhất 3 cổng thành, lối 30 x 30 (rồng cần 26)", gates >= 3 and not gateBad and L.Plaza.Gate.openWidth >= 26 and L.Plaza.Gate.openHeight >= 26, gates)

print("Vòng sáng")
local ringWorst, ringAt = math.huge, 0
for i, r in L.Rings do
	local c = clearance(r.x, r.y, r.z, 16)
	if c < ringWorst then
		ringWorst, ringAt = c, i
	end
	if r.y > L.Ceiling - 20 or flat(r, { x = 0, z = 0 }) > L.Radius - 30 then
		ringWorst = -1
		ringAt = i
	end
end
check("mọi vòng (bán kính 10) trong biên, có khoảng trống quanh ít nhất 13 stud", ringWorst >= 13, `vòng {ringAt}: {ringWorst}`)
local blocked, routeLength = nil, 0
along(L.Rings, 6, function(x, y, z, i)
	routeLength += 6
	for _, d in DIRS_FEW do
		if K.depthAt(x + d[1] * 7, y + d[2] * 7, z + d[3] * 7) > 0 then
			blocked = blocked or i
			break
		end
	end
end)
check("đường thẳng nối các vòng không đâm vào đá", blocked == nil, "sau vòng " .. tostring(blocked))
print(string.format("       đường đua %d vòng, dài %.0f stud, bay %.0f giây ở tốc độ 45", #L.Rings, routeLength, routeLength / 45))
check("đường đua từ 18 vòng quanh Sảnh, bay hết trong 90 đến 165 giây và vừa giới hạn giờ của Config", #L.Rings >= 18 and routeLength / 45 >= 90 and routeLength / 45 <= 165 and routeLength / 45 + 25 <= require("../src/shared/Config").Rings.TimeLimit, routeLength / 45)
-- Bản đồ đảo (BAN-DO-DAO.md): mép cách mép từ 850 stud để đứng đảo này không phải dựng đảo kia, đảo gần nhất vẫn bay tới trong khoảng 45 giây
do
	local isles = {}
	for _, i in L.Islands do
		if not i.dock then
			table.insert(isles, i)
		end
	end
	local tight, lonely
	for _, a in isles do
		local best = math.huge
		for _, b in isles do
			if a ~= b then
				best = math.min(best, flat(a, b) - a.r - b.r)
			end
		end
		tight = tight or best < 850 and `{a.id}: {best // 1}`
		lonely = lonely or best > 45 * 45 and `{a.id}: {best // 1}`
	end
	check("9 đảo, mép cách mép từ 850 stud, bay tới đảo gần nhất dưới 45 giây", #isles == 9 and not tight and not lonely, `{#isles} {tight} {lonely}`)
	local off
	for _, i in L.Islands do
		off = off or (i.x - i.ox) % 4 ~= 0 and i.id or (i.z - i.oz) % 4 ~= 0 and i.id
		if i.land then
			for a = 0, 23 do -- mép đảo là bãi thoai thoải: ngay trong bờ thấp hơn 9 stud, ngoài bờ là biển
				local c, d = math.cos(a / 24 * math.pi * 2), math.sin(a / 24 * math.pi * 2)
				if L.landHeight(i.x + c * i.r * 0.92, i.z + d * i.r * 0.92) > SEA + 14 or L.landHeight(i.x + c * i.r * 1.06, i.z + d * i.r * 1.06) > SEA + 1 then
					off = off or `{i.id} góc {a * 15}`
				end
			end
		end
	end
	check("độ dời chẵn ô Terrain, bờ đảo hạ thành bãi biển", not off, off)
	local rough
	for _, f in L.Fields do
		local lo, hi = math.huge, -math.huge
		for d = 0, f.r, 10 do
			for a = 0, 23 do
				local x, z = f.x + math.cos(a * 0.2618) * d, f.z + math.sin(a * 0.2618) * d
				local g = L.landHeight(x, z)
				lo, hi = math.min(lo, g), math.max(hi, g)
				rough = rough or K.depthAt(x, g + 6, z) > 0 and `({x // 1}, {z // 1}) vướng đá`
			end
		end
		rough = rough or (hi - lo > 2 or lo < SEA + 6) and `({f.x}, {f.z}) chênh {hi - lo}, thấp nhất {lo}`
		for _, s in L.Structures do
			rough = rough or flat(f, s) < f.r and s.mesh
		end
	end
	check("Tháp Chăm và Mũi Rồng có bãi trống bán kính 80, phẳng, khô, không công trình", #L.Fields == 2 and not rough, rough)
	-- Chỗ đặt chân: khô, thoáng, cả cổng phía sau; ai rơi ở đâu cũng có một đảo để lên
	local bad, count = nil, 0
	for id, p in L.Arrivals do
		count += 1
		for _, back in { 0, 12 } do
			local x, z = p.x - math.sin(p.yaw) * back, p.z - math.cos(p.yaw) * back
			if L.islandAt(x, z).id ~= id or K.depthAt(x, p.y + 4, z) > 0 or (id ~= "VinhRongHa" and L.landHeight(x, z) < SEA + 2) then
				bad = `{id} lùi {back}`
			end
			for _, s in L.Structures do
				local f = L.Footprint[s.mesh]
				if f and math.abs(x - s.x) < math.min(f[1], f[3]) / 2 + 6 and math.abs(z - s.z) < math.min(f[1], f[3]) / 2 + 6 then
					bad = `{id} lùi {back} vướng {s.mesh}`
				end
			end
		end
		bad = bad or L.refuge(p.x, p.z) ~= id and id .. " cứu nhầm đảo" or nil
	end
	check("7 đảo ngoài Sảnh và Rừng tre có chỗ đặt chân khô, thoáng, đúng đảo", count == 7 and not bad, bad or count)
end

print("Khoảng cách")
local islands = {}
for _, i in K.ISLETS do
	if i.kind ~= "Massif" and i.kind ~= "Land" and i.name ~= "GoMe" then
		table.insert(islands, { name = i.name, x = i.x, z = i.z, r = i.reach * 0.86 })
	end
end
table.insert(islands, { name = "RongMe", x = L.Mother.x, z = L.Mother.z, r = L.Mother.radius })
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
	-- không chui vào đất liền
	for k = 0, 11 do
		local a2 = k / 12 * math.pi * 2
		if L.landHeight(p.x + math.cos(a2) * p.r * 0.95, p.z + math.sin(a2) * p.r * 0.95) > SEA - 1 then
			clash = p.name .. " - đất liền"
		end
	end
end
check("đảo, Rồng Mẹ, tổ, sân, núi động, đất liền không chồng nhau và nằm trong biên " .. L.Radius, clash == nil, clash)
local nearest = math.huge
for a, n in L.Nests do
	for b = a + 1, #L.Nests do
		nearest = math.min(nearest, flat(n, L.Nests[b]))
	end
	assert(flat(n, { x = 0, z = 0 }) - n.radius > L.Plaza.EdgeRadius, "tổ chạm sân")
	assert(flat(n, { x = 0, z = 0 }) + n.radius < L.Radius, "tổ ngoài biên")
	assert(L.landHeight(n.x, n.z) < SEA, "tổ chạm đất liền")
end
check("hai chuồng gần nhau nhất vẫn hở mặt nước ít nhất 5 stud; đủ 16 chuồng", nearest >= 2 * L.NestRadius + 5 and #L.Nests == 16, nearest)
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
local rim
for _, i in K.ISLETS do
	if i.kind == nil then
		for e = -i.reach, i.reach, 8 do
			for y = -8, i.top, 10 do
				for _, p in { { e, i.reach }, { e, -i.reach }, { i.reach, e }, { -i.reach, e } } do
					if K.depth(i, i.x + p[1], y, i.z + p[2]) > 0 then
						rim = i.name
					end
				end
			end
		end
	elseif i.kind == "Land" then
		local peak = -100
		for u = -i.reach, i.reach, 8 do
			for v = -i.reach, i.reach, 8 do
				peak = math.max(peak, (L.landHeight(i.x + u, i.z + v)))
			end
		end
		if peak > i.top then
			rim = i.name .. " cắt đỉnh"
		end
	end
end
check("đảo đá nằm gọn trong ô ghi; ô đất liền không cắt đỉnh núi", rim == nil, rim)

-- Lỗi cũ: nhiều cột đá cộng dồn "trên đỉnh cột" thành một tấm phẳng giữa trời phía trên Động Ngọc.
-- Mọi chỗ có đá ở độ cao y phải nằm trong tầm của một cột cao hơn y - 12.
local slab
for x = L.Massif.minX, L.Massif.maxX, 8 do
	for z = L.Massif.minZ, L.Massif.maxZ, 8 do
		for y = 130, 166, 12 do
			if K.depthAt(x, y, z) > -3 then
				local held = false
				for _, c in L.Massif.columns do
					local reach = c.radius * (c.stretch or 1) * 1.7 + 6
					held = held or (c.height >= y + 4 + 12 * 0 and math.sqrt((x - c.x) ^ 2 + (z - c.z) ^ 2) < reach)
				end
				if not held then
					slab = `({x}, {y}, {z})`
				end
			end
		end
	end
end
check("không có tấm đá phẳng lơ lửng giữa các cột của Động Ngọc", slab == nil, slab)

do
	local light, statue
	for _, s in L.Structures do
		if s.mesh == "WorldLighthouse" then light = s elseif s.mesh == "WorldDragonStatue" and s.x < -1000 then statue = s end
	end
	local gap = light and statue and math.sqrt((light.x - statue.x) ^ 2 + (light.z - statue.z) ^ 2) or 0
	check("tượng rồng ở Mũi Rồng cách hải đăng ít nhất 45 stud và lệch khỏi đường lên mũi", gap >= 45 and L.trailDistance(statue.x, statue.z) >= 20, gap)
end

-- Cây bám vách và cây trên đỉnh trụ đá phải chạm mặt đá thật (không lơ lửng giữa trời, không chôn)
do
	local baked = require("../src/shared/CliffSpots")
	local C = { cliff = L.spots(baked.cliff), top = L.spots(baked.top) } -- cây đi theo trụ đá của nó khi dời đảo
	local far, farName = 0, nil
	for _, c in C.cliff do
		local yaw, sc = c[4], c[5]
		local rx, rz, fx, fz = math.cos(yaw), -math.sin(yaw), math.sin(yaw), math.cos(yaw)
		for _, p in { { 0, 0 }, { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
			local d = K.depthAt(c[1] + rx * p[1] * 4.5 * sc + fx * p[2], c[2], c[3] + rz * p[1] * 4.5 * sc + fz * p[2])
			if d < -1 or d > 3 then
				far += 1
				farName = farName or string.format("(%.0f, %.0f, %.0f) depth %.2f", c[1], c[2], c[3], d)
			end
		end
	end
	check("cây bám vách: tâm và 4 góc chân cách mặt đá -1..+3 stud", #C.cliff >= 40 and far == 0, farName or #C.cliff)
	local topFar, topName = 0, nil
	for _, c in C.top do
		local d = K.depthAt(c[1], c[2], c[3])
		local above = K.depthAt(c[1], c[2] + 4, c[3])
		if d < -1 or d > 3 or above > 0 then
			topFar += 1
			topName = topName or string.format("(%.0f, %.0f, %.0f) depth %.2f", c[1], c[2], c[3], d)
		end
	end
	check("cây trên đỉnh trụ đá: chân chạm mặt đá, trên đầu là trời", #C.top >= 200 and topFar == 0, topName or #C.top)
end

print("Nơi có tên")
local places = {}
local badPlace
for _, p in L.Places do
	if math.sqrt(p.x ^ 2 + p.z ^ 2) > L.Radius - 20 or K.depthAt(p.x, p.y, p.z) > 0 then
		badPlace = p.key
	end
	table.insert(places, p)
end
check("mọi nơi có tên nằm trong biên và ngoài đá", badPlace == nil, badPlace)
local lonely, closest = nil, math.huge
local gaps = 0
for a, p in places do
	local best = math.huge
	for b, q in places do
		if a ~= b then
			best = math.min(best, flat(p, q))
		end
	end
	closest = math.min(closest, best)
	if best > 450 then
		lonely = p.key
	end
	gaps += best
end
print(string.format("       %d nơi có tên, điểm nhấn kế tiếp trung bình cách %.0f stud, gần nhất %.0f", #places, gaps / #places, closest))
check("mọi nơi có tên đều có điểm nhấn kế tiếp trong 450 stud", lonely == nil, lonely)

print("Đất liền, đường mòn, công trình")
local land = 0
for _, i in K.ISLETS do
	land += if i.kind == "Land" then 1 else 0
end
check("có ô đất liền", land >= 80, land)
local badTrail, steepest = nil, 0
for _, t in L.Trails do
	for i = 1, #t.pts - 1 do
		local a, b = t.pts[i], t.pts[i + 1]
		local len = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
		for s = 0, len, 5 do
			local x, z = a[1] + (b[1] - a[1]) * s / len, a[2] + (b[2] - a[2]) * s / len
			local g = L.landHeight(x, z)
			local slope = math.sqrt((L.landHeight(x + 4, z) - g) ^ 2 + (L.landHeight(x, z + 4) - g) ^ 2) / 4
			if g < SEA + 1.2 then
				badTrail = `{t.id} ngập nước tại {math.floor(x)}, {math.floor(z)}`
			end
			if not t.steep then
				steepest = math.max(steepest, slope)
			end
		end
	end
end
check("mọi đường mòn nằm trên đất khô", badTrail == nil, badTrail)
print(string.format("       đoạn đường mòn dốc nhất: %.2f", steepest))
check("đường mòn không dốc quá 1,2 (đi bộ được)", steepest <= 1.2, steepest)
-- Các đảo không còn nối bằng đường bộ. Trên mỗi đảo, đường mòn hoặc nối với đường khác ở đầu mút, hoặc chạy ra bãi biển (đoạn bị cắt)
local cut
for i, n in L.Trails do
	local joined = n.cut
	for j, m in L.Trails do
		for _, p in m.pts do
			for _, q in { n.pts[1], n.pts[#n.pts] } do
				joined = joined or i ~= j and math.sqrt((p[1] - q[1]) ^ 2 + (p[2] - q[2]) ^ 2) < 40
			end
		end
	end
	cut = cut or not joined and n.id
end
check("trên mỗi đảo đường mòn nối nhau hoặc ra tới bãi biển", not cut, cut)
local far
for _, p in L.Places do
	if L.landHeight(p.x, p.z) > SEA + 1 and p.y < 60 and p.key ~= "Plaza" and math.sqrt(p.x ^ 2 + p.z ^ 2) > 130 and p.z > 380 then
		local best = math.huge
		for _, t in L.Trails do
			for _, q in t.pts do
				best = math.min(best, flat(p, { x = q[1], z = q[2] }))
			end
		end
		if best > 180 then
			far = `{p.key} cách đường mòn {math.floor(best)}`
		end
	end
end
check("nơi có tên trên đất liền (thấp) đều gần một đường mòn", far == nil, far)
local float
for _, s in L.Structures do
	if s.on == "land" then
		local g = L.landHeight(s.x, s.z)
		if math.abs(g - s.y) > 0.5 or g < SEA + 1.2 then
			float = `{s.mesh} ({s.x}, {s.z}): đất {g} công trình {s.y}`
		end
		-- bốn góc của đế phải cùng mặt đất (chênh dưới 6 stud, nhà sàn có cột nên nới)
		local f = L.Footprint[s.mesh]
		local half = math.min(f[1] * s.sx, f[3]) / 2 * 0.8
		local allow = if s.mesh == "WorldStiltHouse" then 9 elseif s.mesh == "WorldWallSeg" then 7 else 5
		local lo, hi = math.huge, -math.huge
		for _, o in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
			local h = L.landHeight(s.x + o[1] * half, s.z + o[2] * half)
			lo, hi = math.min(lo, h), math.max(hi, h)
		end
		if hi - lo > allow then
			float = `{s.mesh} ({s.x}, {s.z}) đế lệch {hi - lo}`
		end
	elseif s.on == "sea" then
		if L.landHeight(s.x, s.z) > SEA - 2 then
			float = `{s.mesh} trên nước nhưng có đất`
		end
	end
	if math.sqrt(s.x ^ 2 + s.z ^ 2) > L.Radius - 20 then
		float = `{s.mesh} ngoài biên`
	end
end
check("mọi công trình đứng trên mặt đất (hoặc nổi trên nước), trong biên", float == nil, float)
local over
for a, s in L.Structures do
	local fa = L.Footprint[s.mesh]
	local skip = { WorldWallSeg = true, WorldWallTower = true, WorldGateGrand = true, WorldStoneLantern = true, WorldStoneBridge = true, WorldPineTree = true, WorldGateRuin = true }
	if fa and not skip[s.mesh] then
		for b = a + 1, #L.Structures do
			local t = L.Structures[b]
			local fb = L.Footprint[t.mesh]
			if fb and not skip[t.mesh] and s.on == t.on then
				local ra, rb = math.max(fa[1], fa[3]) / 2 * 0.7, math.max(fb[1], fb[3]) / 2 * 0.7
				if flat(s, t) < ra + rb then
					over = `{s.mesh} - {t.mesh} tại ({s.x}, {s.z})`
				end
			end
		end
	end
end
check("công trình không chồng nhau", over == nil, over)
local tunnelBad
for _, t in L.Tunnels do
	local mid = { (t.ax + t.bx) / 2, (t.ay + t.by) / 2, (t.az + t.bz) / 2 }
	if not (K.tunnelAir({ t }, mid[1], mid[2], mid[3]) > 0 and L.landHeight(mid[1], mid[3]) > mid[2] + t.r + 2) then
		tunnelBad = t.name .. " giữa hang không nằm trong núi"
	end
	for _, p in { { t.ax, t.ay, t.az }, { t.bx, t.by, t.bz } } do
		if L.landHeight(p[1], p[3]) > p[2] + t.r + 1 and not (t.dead and p[1] == t.bx) then
			tunnelBad = tunnelBad or (t.name .. " đầu hang bị lấp")
		end
	end
end
check("hang xuyên núi có thật: giữa hang trong lòng núi, hai đầu mở ra ngoài", tunnelBad == nil, tunnelBad)

-- Vòng 2: ruộng bậc thang đúng cỡ Mù Cang Chải, núi đá vôi trên đất có vách, vòng Nam, trống đồng ra khỏi sân
do
	local tt = L.TerraceTop
	-- sườn ruộng: khối thật, 7-9 bậc, rộng khoảng 180, quay mặt về Hoa Lư (Đông), bờ cao 2,5-3 trên mặt đất
	local S = L.TerraceSlope
	local pieces = L.TerracePieces
	local treads, minGap, bankLo, bankHi, poke = {}, 1e9, 1e9, -1e9, nil
	for _, p in pieces do
		treads[p.tread] = true
		local ca, sa = math.cos(p.yaw), math.sin(p.yaw)
		for _, o in { { -0.45, -0.45 }, { 0, 0 }, { 0.45, 0.45 }, { -0.45, 0.45 }, { 0.45, -0.45 } } do
			-- cục bộ: +X dọc bờ, +Z lên dốc
			local lx, lz = o[1] * p.len, o[2] * (p.depth - L.TerraceBank)
			local g = L.landHeight(p.x + lx * ca + lz * sa, p.z - lx * sa + lz * ca) + L.TerrainBias
			minGap = math.min(minGap, p.level - g)
			if g > p.level - 0.2 then
				poke = `bậc {p.tread} tại ({math.floor(p.x)}, {math.floor(p.z)}): đất {g} mặt ruộng {p.level}`
			end
		end
		-- mép dưới của tường bờ: mặt đất ngay trước tường
		local fx, fz = p.x - math.sin(p.yaw) * 0, p.z
		local gx = p.x + math.sin(p.yaw) * (-(p.depth / 2 + 0.5))
		local gz = p.z + math.cos(p.yaw) * (-(p.depth / 2 + 0.5))
		local bank = p.level + 0.3 - (L.landHeight(gx, gz) + L.TerrainBias)
		bankLo, bankHi = math.min(bankLo, bank), math.max(bankHi, bank)
	end
	local count = 0
	for _ in treads do
		count += 1
	end
	print(string.format("       sườn ruộng: %d bậc, %d mảnh, bờ cao %.1f-%.1f trên đất, mặt ruộng cách đất ít nhất %.1f", count, #pieces, bankLo, bankHi, minGap))
	check("sườn ruộng bậc thang: 7-9 bậc, dài khoảng 180 stud, nằm phía Đông đồi (quay về Hoa Lư)", count >= 7 and count <= 9 and S.halfU * 2 >= 170 and S.halfU * 2 <= 190 and S.x > L.TerraceTop.x + 80, `{count} bậc`)
	check("mặt ruộng cao hơn đất tự nhiên (Terrain không đội qua mặt ruộng)", poke == nil and minGap >= 0.2, poke or minGap)
	check("tường bờ cao 2,5-3,5 stud trên mặt đất trước tường", bankLo >= 2.5 and bankHi <= 3.5, `{bankLo} .. {bankHi}`)
	local width = S.step / S.s
	check("bậc rộng 8-15 stud, cao 1,5-3 stud", width >= 8 and width <= 15 and S.step >= 1.5 and S.step <= 3, width)
	local inside
	local function inPatch(x: number, z: number): boolean
		return L.onTerraceSlope(x, z) > 0.99 -- lõi sườn; vùng nối mềm quanh đó là đất thường
	end
	for _, r in L.Rings do
		if inPatch(r.x, r.z) then
			inside = `vòng ({r.x}, {r.z})`
		end
	end
	for _, st in L.Structures do
		if st.on == "land" and inPatch(st.x, st.z) then
			inside = `{st.mesh} ({st.x}, {st.z})`
		end
	end
	check("sườn ruộng bậc thang không có vòng hay công trình đứng trên đất", inside == nil, inside)
	-- sườn không đối xứng: độ cao ở bốn hướng cách đỉnh 150 stud khác nhau rõ
	local hs = {}
	for _, deg in { 0, 90, 180, 270 } do
		hs[#hs + 1] = L.landHeight(tt.x + math.cos(math.rad(deg)) * 150, tt.z + math.sin(math.rad(deg)) * 150)
	end
	table.sort(hs)
	check("núi bậc thang không đối xứng quanh đỉnh (chênh ít nhất 12 stud giữa các hướng)", hs[4] - hs[1] >= 12, hs[4] - hs[1])
	local loop = 0
	for _, t in L.Trails do
		loop = math.max(loop, if t.id == "VongNam" then #t.pts else 0)
	end
	check("đường mòn vòng Nam còn từ 6 điểm trên đảo Làng Hoa", loop >= 6, loop)
	local mono
	for _, m in L.Plaza.Monuments do
		if flat(m, { x = 0, z = 0 }) < L.Plaza.EdgeRadius + 30 then
			mono = "trống đồng đứng còn sát sân"
		end
	end
	check("trống đồng đứng dời ra hai bên cầu Nam, cách mép sân ít nhất 30 stud", mono == nil and #L.Plaza.Monuments == 2, mono)
	local karstBad
	for _, k in L.LandKarsts do
		local c = k.columns[1]
		if K.depthAt(k.x + c.x, SEA + c.height * 0.5, k.z + c.z) <= 0 or L.landHeight(k.x, k.z) < SEA then
			karstBad = k.name
		end
		-- ba mặt cắt ngang: vách có thay đổi bán kính theo độ cao (không phải trụ tròn đều)
		local radii = {}
		for _, f in { 0.3, 0.6, 0.85 } do
			local y = SEA + c.height * f
			local r = 0
			while K.depthAt(k.x + c.x + r, y, k.z + c.z) > 0 and r < 120 do
				r += 1
			end
			table.insert(radii, r)
		end
		if radii[1] == radii[2] and radii[2] == radii[3] then
			karstBad = k.name .. " trụ đều"
		end
	end
	check("núi đá vôi sau Hoa Lư dựng bằng cột đá có vách (3D), nằm trên đất", karstBad == nil, karstBad)
	local lakeBad
	for _, lk in L.Lakes do
		if (L.landHeight(lk.x, lk.z)) > SEA - 2 then
			lakeBad = "hồ không có nước"
		end
	end
	check("hồ có nước (đáy thấp hơn mặt biển)", lakeBad == nil and #L.Lakes >= 2, lakeBad)
end

if fast then
	print(string.format("\nKết quả (nhanh): %d đạt, %d lỗi", passed, failed))
	if failed > 0 then
		error("Có bài kiểm tra lỗi")
	end
	return
end

print("Dựng thật")
local scene = newScene()
local W = scene.server.World
local yard, spawnLocation = scene.require(W.YardBuilder).build()
local result = scene.require(W.WorldBuilder).build(yard)
check("giá trị trả về đủ 16 tổ, bệ trứng, Sổ Tay", #result.nests == 16 and result.eggStand and result.handbook, "thiếu")
local bad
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
			if p.CanCollide and p.Size.Magnitude < 400 then
				table.insert(boxes, p)
			end
		end
	end
end
print("       số khối phía server: " .. count)
check("tổng khối toàn thế giới dưới 5.000 (hợp đồng mục 1)", count < 5000, count)
-- Mốc 7B: vùng gộp cụm không được phình lại thành khối lẻ (trước: làng chài 113, công trình 259, ruộng 256)
do
	local function size(name: string): number
		local n = 0
		for _, d in scene.Workspace.DBBWorld[name]:GetDescendants() do
			n += if d:IsA("BasePart") then 1 else 0
		end
		return n
	end
	local village, build, wet = size("LangChai"), size("CongTrinh"), 0
	for _, p in L.TerracePieces do
		wet += if p.kind == "water" then 1 else 0 -- TerraceDress: mỗi thửa ngập một tấm nước, còn lại là mesh gộp
	end
	check("khối gộp: làng chài dưới 40, công trình dưới 150, ruộng dưới 60", village < 40 and build < 150 and wet + 9 < 60, `{village} {build} {wet + 9}`)
end
local V = require("@lune/roblox").Vector3
local function hits(x, y, z, r, list)
	for _, p in list or boxes do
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
along(L.Rings, 6, function(x, y, z, i)
	wall = wall or (hits(x, y, z, 6) and `{hits(x, y, z, 6)} sau vòng {i}`)
end)
along(L.Cave.flight, 5, function(x, y, z)
	wall = wall or hits(x, y, z, 18)
end)
check("không khối nào chắn đường đua và đường bay trong động", wall == nil, wall)
-- Mọi cổng (Tam quan, cổng thành) chừa lối ít nhất 26 x 26 cho rồng Trưởng thành: quét hộp 26 x 26 x 24 qua lối
local function gateClear(base, name)
	local near = {}
	for _, p in boxes do
		if (p.CFrame.Position - base.Position).Magnitude < 90 then
			table.insert(near, p)
		end
	end
	for u = -12.6, 12.6, 2.1 do
		for h = 1.2, 24.8, 2.4 do
			for d = -12, 12, 3 do
				local p = (base * V.new(u, h, d))
				local what = hits(p.X, p.Y, p.Z, 0.3, near)
				if what then
					return `{name}: {what} chắn tại ({u}, {h}, {d})`
				end
			end
		end
	end
	return nil
end
local g = L.Plaza.Gate
local gateWhy = gateClear(require("@lune/roblox").CFrame.new(g.x, g.base, g.z), "Tam quan")
for _, s in L.Structures do
	if s.mesh == "WorldGateGrand" then
		gateWhy = gateWhy or gateClear(require("@lune/roblox").CFrame.new(s.x, s.y, s.z) * require("@lune/roblox").CFrame.Angles(0, s.yaw, 0), `cổng ({s.x}, {s.z})`)
	end
end
check("mọi cổng chừa lối 26 x 26 cho rồng Trưởng thành", gateWhy == nil, gateWhy)
local s = spawnLocation.CFrame.Position
check("chỗ xuất hiện có sàn ngay bên dưới", hits(s.X, s.Y - 0.6, s.Z, 0.3) ~= nil, "hụt")
-- Đi bộ: từ mỗi bước 1 stud phải có mặt đứng, chênh không quá 2,2 stud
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
for i, n in L.Nests do
	-- lên cầu ở mép sân (cầu nhánh thì từ giữa cầu chính), qua cổng, tới bậc nhà
	local b = L.NestBridges[i]
	local back = if b.from then 0 else 6
	local dx, dz = (n.x - b.ax) / (b.length + n.radius), (n.z - b.az) / (b.length + n.radius)
	local y = 0
	for r = -back, b.length + n.radius do
		local x, z = b.ax + dx * r, b.az + dz * r
		local g2 = standAt(x, z, y)
		if not g2 then
			lost = lost or string.format("tổ %d hụt chân tại %.0f, %.0f", n.index, x, z)
			break
		end
		y = g2
	end
end
check("đi bộ được từ sân tới cả 16 tổ", lost == nil, lost)
-- Cầu đá Nam: từ mép sân (z = 96) tới đất liền, qua khối cầu rồi tới mặt Terrain
local bridgeLost
do
	local y = 0
	for z = 96, 470 do
		local ground
		if z >= 402 then
			ground = L.landHeight(0, z)
			if math.abs(ground - y) > 2.2 then
				bridgeLost = bridgeLost or `Terrain lệch {ground - y} tại z {z}`
			end
		else
			ground = standAt(0, z, y)
		end
		if not ground then
			bridgeLost = bridgeLost or ("hụt chân tại z " .. z)
			break
		end
		y = ground
	end
end
check("đi bộ liền một mạch từ sân qua cầu đá lên đất liền", bridgeLost == nil, bridgeLost)
-- Chưa bay được vẫn vào được Động Ngọc: sân -> Tam quan -> bến -> cầu ván -> nền đá trong động
local caveLost
do
	local y = 0
	for z = -60, -345, -1 do
		local x = if z < -302 then math.min((-302 - z) * 0.5, 14) else 0
		local rock = -math.huge
		if z < -290 then
			rock = y + 3
			while rock > -13 and K.depthAt(x, rock, z) <= 0 do
				rock -= 0.25
			end
		end
		local ground = math.max(standAt(x, z, y) or -math.huge, rock)
		if ground < L.SeaLevel or math.abs(ground - y) > 2.2 then
			caveLost = caveLost or `z {z}: mặt {ground}, đang ở {y}`
			break
		end
		y = ground
	end
end
for z = L.CaveBridge.z0, L.CaveBridge.z1, -2 do -- lối đi trên cầu rộng 8, cao 7 không vướng đá (Terrain thật từng chặn ở z = -270)
	local b = L.CaveBridge
	local deck = b.y0 + (b.y1 - b.y0) * (z - b.z0) / (b.z1 - b.z0)
	for x = -4, 4, 2 do
		for up = 2, 7 do
			if K.depthAt(x, deck + up, z) > 0 then
				caveLost = caveLost or `đá chắn trên cầu tại ({x},{deck + up},{z})`
			end
		end
	end
end
check("chưa bay được vẫn đi bộ từ sân vào tới đại sảnh Động Ngọc", caveLost == nil, caveLost)

print("Terrain")
local voxels, largest = 0, 0
for _, v in scene.voxels do
	local n = v.size.X * v.size.Y * v.size.Z / 64
	voxels += n
	largest = math.max(largest, n)
end
print(string.format("       %d lần ghi, %.0f nghìn ô, lần lớn nhất %.0f nghìn ô", #scene.voxels, voxels / 1000, largest / 1000))
check("mỗi ô đất đúng một lần WriteVoxels, không quá 130 nghìn ô", #scene.voxels == #K.ISLETS and largest <= 130000, largest)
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
print(string.format("       ước tính tổng thời gian tính đá: %.1f giây, chia mỗi khung 8 ms", (os.clock() - started) * 24))

print("Cảnh phía client")
local C = scene.client.World
local scenery = scene.require(C.Scenery)
scenery.build("High")
scene.require(C.Ambience).build("High")
scene.require(C.NestDress).build()
local used, all = {}, scenery.all()
local seen = {}
for _, prop in all do
	local name = prop.item.mesh
	if not used[name] then
		used[name] = tonumber(fs.readFile("src/shared/MeshData/" .. name .. ".luau"):match("triangles=(%d+)"))
		seen[#seen + 1] = name
	end
end
local function visibleFrom(eye)
	local props, tris = 0, 0
	for _, prop in all do
		local d = (prop.cf.Position - eye).Magnitude
		if d < (if prop.range == math.huge then 3000 else prop.range) and d >= prop.minRange then
			props += 1
			tris += used[prop.item.mesh]
		end
	end
	return props, tris
end
print(string.format("       %d vật từ %d loại mesh", #all, #seen))
local worstTris, worstWhere, plazaTris = 0, "", 0
local eyes = { { "Quảng trường", V.new(0, 10, 30) } }
for _, r in L.Regions do
	table.insert(eyes, { r.vi, V.new(r.x, math.max(L.landHeight(r.x, r.z), 0) + 30, r.z) })
end
for _, e in eyes do
	local props, tris = visibleFrom(e[2])
	print(string.format("       %-34s %4d vật hiện, %6.0f nghìn tam giác", e[1], props, tris / 1000))
	if tris > worstTris then
		worstTris, worstWhere = tris, e[1]
	end
	if e[1] == "Quảng trường" then
		plazaTris = tris
	end
end
check("mọi mesh trong danh sách đều có dữ liệu", not scene.warned, "thiếu mesh")
do -- mesh nào tốn nhất khi đứng ở sân, để biết giảm ở đâu
	local cost, names = {}, {}
	for _, prop in all do
		local d = (prop.cf.Position - eyes[1][2]).Magnitude
		if d < prop.range and d >= prop.minRange then
			local name = prop.item.mesh
			if not cost[name] then
				cost[name] = 0
				table.insert(names, name)
			end
			cost[name] += used[name] / 1000
		end
	end
	table.sort(names, function(a, b)
		return cost[a] > cost[b]
	end)
	for i = 1, 10 do
		names[i] = string.format("%s %.0f", names[i], cost[names[i]])
	end
	print("       tốn nhất ở sân (nghìn): " .. table.concat(names, ", ", 1, 10))
end
check("cảnh nhìn từ sân dưới 250 nghìn tam giác (Mốc 7 nới từ 200: bốn đôi cột đình, chuồng lớn; máy yếu đã có chế độ riêng)", plazaTris < 250000, plazaTris)
check("cảnh nhìn từ mọi vùng dưới 450 nghìn tam giác cảnh vật (cả hạn 900 nghìn còn chỗ cho Terrain, rồng, hiệu ứng)", worstTris < 450000, `{worstWhere}: {worstTris}`)
local V0 = V.new(0, 12, 30)
local before = gcinfo()
local ambience, dress = scene.require(C.Ambience), scene.require(C.NestDress)
local worstActive = 0
for f = 1, 90 do
	scenery.step(V0)
	ambience.step(f / 30, V0, 0)
	dress.step(1 / 30, f / 30, V0)
	ambience.step(f / 30, V.new(0, 40, -390), 1)
end
-- Bay thật qua cả bản đồ: danh sách vật đang xét luôn nhỏ, không hiện vật xa quá tầm
local shownFar
for step = 0, 120 do
	local eye = V.new(-900 + step * 15, 120, 700 - step * 8)
	scenery.step(eye)
	worstActive = math.max(worstActive, scenery.activeCount())
	for _ = 1, math.ceil(worstActive / 70) + 2 do
		scenery.step(eye)
	end
	for _, prop in all do
		if prop.shown and prop.range ~= math.huge and (prop.cf.Position - eye).Magnitude > prop.range + 60 then
			shownFar = shownFar or prop.item.mesh
		end
	end
end
print(string.format("       vật đang xét mỗi khung nhiều nhất %d (tổng %d)", worstActive, #all))
check("Scenery chia ô: chỉ xét vật gần, không hiện vật quá tầm khi bay xa", shownFar == nil and worstActive < #all / 3, shownFar or worstActive)
do
	local shapes, fades = {}, 0
	for _, prop in all do
		if prop.item.mesh:find("^WorldFar%u$") then
			shapes[prop.item.mesh] = true
		end
		if prop.item.fade then
			fades += 1
		end
	end
	local n = 0
	for _ in shapes do
		n += 1
	end
	check("núi xa có từ 4 dáng khác nhau và màu đặc (không dùng độ trong suốt)", n >= 4 and fades == 0, `{n} dáng, {fades} vật trong suốt`)
end
check("chạy 90 khung hình cử động không lỗi", true)
do -- vòng bay sát ống kính từng che cả dải màn hình khi cưỡi rồng lớn
	local at = require("@lune/roblox").CFrame.new(0, 50, 0)
	local close, mid, far = ambience.ringFade(at, V.new(10, 50, 5), 0.15), ambience.ringFade(at, V.new(10, 50, 16), 0.15), ambience.ringFade(at, V.new(10, 50, 26), 0.15)
	check("vòng bay tan khi ống kính sát viền, rõ lại từ 25 stud", close == 1 and mid < 1 and mid > 0.15 and math.abs(far - 0.15) < 1e-6, `{close} {mid} {far}`)
end
print(string.format("\nKết quả: %d đạt, %d lỗi (bộ nhớ +%d KB)", passed, failed, gcinfo() - before))
if failed > 0 then
	error("Có bài kiểm tra lỗi")
end
