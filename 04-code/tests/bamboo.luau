-- Kiểm tra rừng tre: 3 khu + sân Mộc Tinh theo hợp đồng Mốc 6-7. Chạy: tools/lune run tests/bamboo
local B = require("../src/shared/BambooLayout")
local L = require("../src/shared/WorldLayout")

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
local function dist(ax, az, bx, bz)
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end
local SEA = L.SeaLevel
local function ring(c, r, n, fn)
	fn(c.x, c.z)
	for k = 1, n do
		local a = k / n * math.pi * 2
		fn(c.x + math.sin(a) * r, c.z + math.cos(a) * r)
	end
end

print("Khu và trảng")
check("có 4 khu: Bìa Rừng, Suối Đom Đóm, Rừng Sâu, Sân Mộc Tinh, cấp nối tiếp 1-7, 7-14, 14-20", #B.Areas == 4 and B.Areas[1].levelMin == 1 and B.Areas[1].levelMax == 7 and B.Areas[2].levelMax == 14 and B.Areas[3].levelMax == 20 and B.Areas[4].id == "SanMocTinh", #B.Areas)
local perArea = { BiaRung = {}, SuoiDomDom = {}, RungSau = {} }
for _, c in B.Clearings do
	table.insert(perArea[c.area], c)
end
local okCount, okRadius, flatBad, wetBad, spacingBad, rockBad = true, true, nil, nil, nil, nil
for id, list in perArea do
	okCount = okCount and #list >= 4 and #list <= 6
	for _, c in list do
		okRadius = okRadius and c.r >= 40 and c.r <= 48
		local y0 = B.groundAt(c.x, c.z)
		ring(c, c.r - 1, 16, function(x, z)
			if math.abs(B.groundAt(x, z) - y0) > 0.3 then
				flatBad = `{id} ({c.x},{c.z}) lệch {B.groundAt(x, z) - y0}`
			end
			if B.groundAt(x, z) < SEA + 1.5 then
				wetBad = `{id} ({c.x},{c.z}) ngập`
			end
		end)
		-- khoảng cách tới trảng gần nhất cùng khu: 85-125; không trảng nào gần hơn 85
		local near = math.huge
		for _, o in B.Clearings do
			if o ~= c then
				local d = dist(c.x, c.z, o.x, o.z)
				if d < 85 then
					spacingBad = `{c.x},{c.z} cách {o.x},{o.z} chỉ {d}`
				end
				near = math.min(near, d) -- tính cả trảng khu bên: trảng đầu Suối bị lòng suối ngăn với bốn trảng kia
			end
		end
		if near < 85 or near > 125 then
			spacingBad = `{id} ({c.x},{c.z}) láng giềng gần nhất {near}`
		end
		for _, p in B.props() do
			if dist(p.x, p.z, c.x, c.z) < c.r then
				rockBad = `{p.kind} ({p.x},{p.z}) nằm trong trảng ({c.x},{c.z})`
			end
			for _, k in B.solidsOf(p) do
				if dist(k[1], k[2], c.x, c.z) < c.r + k[3] then
					rockBad = `{p.kind}: vòng chặn ({k[1]},{k[2]}) lấn trảng ({c.x},{c.z})`
				end
			end
		end
	end
end
check("mỗi khu 4-6 trảng, bán kính 40-48 (đủ cho nhiều rồng Trưởng thành)", okCount and okRadius, "số trảng hoặc bán kính sai")
check("trảng phẳng trong 0,3 stud (16 điểm trên vành và tâm)", flatBad == nil, flatBad)
check("trảng khô ráo (cao hơn mặt nước ít nhất 1,5)", wetBad == nil, wetBad)
check("láng giềng gần nhất 85-125 stud, không hai trảng gần hơn 85", spacingBad == nil, spacingBad)
check("không cây, đá, rào nào nằm giữa trảng", rockBad == nil, rockBad)

print("Quái")
local total, kinds, spawnBad = 0, {}, nil
for _, s in B.Spawns do
	total += s.count
	kinds[s.kind] = (kinds[s.kind] or 0) + s.count
	ring(s, s.radius, 16, function(x, z)
		if not B.walkable(x, z) then
			spawnBad = `{s.kind} ({x},{z}) không đi được`
		end
		if math.abs(B.groundAt(x, z) - s.y) > 0.3 then
			spawnBad = `{s.kind} ({x},{z}) y lệch {B.groundAt(x, z) - s.y}`
		end
	end)
	if B.areaAt(s.x, s.z) ~= s.area then
		spawnBad = `{s.kind} ({s.x},{s.z}) sai khu`
	end
end
print(string.format("       %d quái cùng lúc: Măng Tinh %d, Cú Mộc %d, Tre Gãy %d, Tre Trăm Đốt %d", total, kinds.MangTinh, kinds.CuMoc, kinds.TreGay, kinds.TreTramDot))
check("tổng quái cùng lúc 45-60", total >= 45 and total <= 60, total)
check("mọi điểm sinh đứng trên đất, đi được, đúng khu, y khớp mặt đất", spawnBad == nil, spawnBad)
local gate = B.Gates.BiaRung
local first = B.Spawns[1]
local firstD = dist(gate.x, gate.z, first.x, first.z)
check("con đầu tiên: Măng Tinh cấp 1 cách cổng Bìa Rừng 35-45 stud", first.kind == "MangTinh" and first.count == 1 and first.levelMin == 1 and first.levelMax == 1 and firstD - first.radius >= 35 and firstD + first.radius <= 45, firstD)
local levelBad, safeBad = nil, nil
for _, s in B.Spawns do
	for id, g in B.Gates do
		if dist(g.x, g.z, s.x, s.z) - s.radius < 25 then
			safeBad = `{s.kind} ({s.x},{s.z}) lọt vùng an toàn cổng {id}`
		end
	end
	for _, a in B.Areas do
		if a.id == s.area and (s.levelMin < a.levelMin or s.levelMax > a.levelMax or s.levelMin > s.levelMax) then
			levelBad = `{s.kind} cấp {s.levelMin}-{s.levelMax} ngoài khu {a.id}`
		end
	end
end
check("không chỗ sinh nào chạm vùng an toàn 25 stud quanh cổng", safeBad == nil, safeBad)
check("cấp quái nằm trong cấp của khu", levelBad == nil, levelBad)
-- Quãng đường mòn từ cổng tới mọi điểm nút (đường mòn nối nhau ở điểm chung, cầu tre nối hai bờ)
local function trailWalk(g)
	local cost = {}
	local function key(p)
		return `{p[1]},{p[2]}`
	end
	local segs = {}
	for _, t in L.Trails do
		for i = 1, #t.pts - 1 do
			table.insert(segs, { t.pts[i], t.pts[i + 1] })
		end
	end
	local ax, az = L.move(812, 882)
	local bx, bz = L.move(848, 880)
	table.insert(segs, { { ax, az }, { bx, bz } })
	for _, s in segs do -- vào đường mòn ở đoạn sát cổng
		local dx, dz = s[2][1] - s[1][1], s[2][2] - s[1][2]
		local u = math.clamp(((g.x - s[1][1]) * dx + (g.z - s[1][2]) * dz) / (dx * dx + dz * dz), 0, 1)
		if dist(g.x, g.z, s[1][1] + dx * u, s[1][2] + dz * u) < 6 then
			for _, p in s do
				cost[key(p)] = math.min(cost[key(p)] or math.huge, dist(g.x, g.z, p[1], p[2]))
			end
		end
	end
	for _ = 1, #segs do
		for _, s in segs do
			local a, b, len = key(s[1]), key(s[2]), dist(s[1][1], s[1][2], s[2][1], s[2][2])
			cost[b] = math.min(cost[b] or math.huge, (cost[a] or math.huge) + len)
			cost[a] = math.min(cost[a] or math.huge, (cost[b] or math.huge) + len)
		end
	end
	return function(c)
		return cost[key({ c.x, c.z })] or math.huge
	end
end
local orderBad, shortcutBad = nil, nil
for area, list in perArea do
	local g, rows = B.Gates[area], {}
	local walk = trailWalk(g)
	for _, c in list do
		local lo
		for _, s in B.Spawns do
			if s.x == c.x and s.z == c.z and s.kind ~= "TreTramDot" then
				lo = s.levelMin
			end
		end
		table.insert(rows, { c = c, walk = walk(c), lo = lo })
	end
	table.sort(rows, function(a, b)
		return a.walk < b.walk
	end)
	for i, a in rows do
		if a.walk == math.huge then
			orderBad = `{area}: đường mòn không tới ({a.c.x},{a.c.z})`
		end
		for k = i + 1, #rows do -- hơn kém dưới 10 stud coi như bằng
			if rows[k].walk > a.walk + 10 and rows[k].lo < a.lo then
				orderBad = `{area}: ({rows[k].c.x},{rows[k].c.z}) đi xa hơn ({a.c.x},{a.c.z}) mà cấp thấp hơn`
			end
		end
		-- đi thẳng từ cổng, cắt qua bãi cỏ: trảng nào gặp ngay (không phải băng qua trảng khác) thì hơn trảng đầu nhiều nhất 3 cấp
		local dx, dz = a.c.x - g.x, a.c.z - g.z
		local len, open = math.sqrt(dx * dx + dz * dz), true
		for _, o in list do
			local along = ((o.x - g.x) * dx + (o.z - g.z) * dz) / len
			if o ~= a.c and along > 0 and along < len and math.abs((o.x - g.x) * dz - (o.z - g.z) * dx) / len < o.r then
				open = false
			end
		end
		if open and a.lo - rows[1].lo > 3 then
			shortcutBad = `{area}: ({a.c.x},{a.c.z}) cấp {a.lo} gặp ngay khi đi thẳng từ cổng`
		end
	end
end
check("cấp quái tăng dần theo quãng đường mòn từ cổng", orderBad == nil, orderBad)
check("đi thẳng từ cổng cắt qua bãi cỏ không gặp ngay trảng hơn trảng đầu quá 3 cấp", shortcutBad == nil, shortcutBad)
local crowd = nil
for id, g in B.Gates do
	local fx, fz = math.sin(g.yaw), math.cos(g.yaw)
	for _, p in B.props() do
		local dx, dz = p.x - g.x, p.z - g.z
		local along = dx * fx + dz * fz
		if dist(p.x, p.z, g.x, g.z) < 30 or (id ~= "SanMocTinh" and along > 0 and along < 45 and math.abs(dx * fz - dz * fx) < 10) then
			crowd = `{p.kind} ({p.x // 1},{p.z // 1}) chen vào cổng {id}`
		end
	end
	for _, s in L.Structures do
		if dist(s.x, s.z, g.x, g.z) < 30 then
			crowd = `{s.mesh} ({s.x // 1},{s.z // 1}) chen vào cổng {id}`
		end
	end
end
check("trống 30 stud quanh mọi cổng và dọc hướng nhìn ra trảng đầu", crowd == nil, crowd)

print("Suối")
local deepest, wetCells, bankBad = math.huge, 0, nil
for _, brook in B.Brooks do
	for i = 1, #brook - 1 do
		local a, b = brook[i], brook[i + 1]
		for t = 0, 1, 0.05 do
			local y = B.groundAt(a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)
			deepest = math.min(deepest, y)
			if y < SEA then
				wetCells += 1
			end
		end
	end
end
check("suối cạn: có nước nhưng sâu tối đa 2 stud (lội qua được)", wetCells > 20 and deepest >= SEA - 2 and deepest <= SEA - 0.8, `ngập {wetCells} điểm, đáy {deepest - SEA}`)
for _, br in B.Bridges do
	local ux, uz = math.sin(br.yaw), math.cos(br.yaw)
	for _, s in { -1, 1 } do
		local x, z = br.x + ux * s * br.length / 2, br.z + uz * s * br.length / 2
		if B.groundAt(x, z) < SEA + 1 then
			bankBad = `đầu cầu ({x},{z}) còn ướt`
		end
	end
	if B.groundAt(br.x, br.z) > SEA - 0.5 then
		bankBad = "giữa cầu không bắc qua nước"
	end
end
check("cầu tre bắc từ bờ khô qua nước", bankBad == nil, bankBad)

print("Sân Mộc Tinh")
local A = B.Arena
check("sân tròn bán kính 60-70, đủ chỗ 16 rồng Thiếu niên (mỗi con 12 x 6 stud)", A.radius >= 60 and A.radius <= 70 and math.pi * A.radius ^ 2 >= 16 * 12 * 6 * 6, A.radius)
local arenaBad
for r = 0, A.radius - 4, 6 do
	for k = 0, 11 do
		local a = k / 12 * math.pi * 2
		local x, z = A.x + math.sin(a) * r, A.z + math.cos(a) * r
		if math.abs(B.groundAt(x, z) - A.y) > 0.3 or not B.walkable(x, z) then
			arenaBad = `({x},{z}) r={r} lệch {B.groundAt(x, z) - A.y}`
		end
	end
end
check("sàn sân phẳng trong 0,3 stud và đi được", arenaBad == nil, arenaBad)
check("bốn chỗ mọc gốc tre ma trên sàn, cách đều tâm", #B.Stumps == 4 and math.abs(B.groundAt(B.Stumps[1].x, B.Stumps[1].z) - A.y) < 0.3 and math.abs(dist(B.Stumps[1].x, B.Stumps[1].z, A.x, A.z) - dist(B.Stumps[3].x, B.Stumps[3].z, A.x, A.z)) < 0.01, #B.Stumps)
check("areaAt: tâm sân là SanMocTinh, cổng là các khu", B.areaAt(A.x, A.z) == "SanMocTinh" and B.areaAt(gate.x, gate.z) == "BiaRung" and B.areaAt(B.Gates.SuoiDomDom.x, B.Gates.SuoiDomDom.z) == "SuoiDomDom" and B.areaAt(B.Gates.RungSau.x, B.Gates.RungSau.z) == "RungSau", "sai")

print("Đi bộ từ cổng")
-- lưới 4 stud; ván cầu tre coi như đi được
local X0, Z0 = L.move(500, 750) -- một điểm trong rừng; lưới phủ từ góc (400, 690) tọa độ gốc
X0, Z0 = X0 - 100, Z0 - 60
local STEP, X1, Z1 = 4, X0 + 760, Z0 + 630
local nx, nz = (X1 - X0) // STEP + 1, (Z1 - Z0) // STEP + 1
local function onBridge(x, z)
	for _, br in B.Bridges do
		local ux, uz = math.sin(br.yaw), math.cos(br.yaw)
		local along = (x - br.x) * ux + (z - br.z) * uz
		local side = (x - br.x) * uz - (z - br.z) * ux
		if math.abs(along) <= br.length / 2 and math.abs(side) <= br.width / 2 then
			return true
		end
	end
	return false
end
local cache = {}
local function ok(i, j)
	if i < 0 or j < 0 or i >= nx or j >= nz then
		return false
	end
	local key = i * 4096 + j
	local v = cache[key]
	if v == nil then
		local x, z = X0 + i * STEP, Z0 + j * STEP
		v = B.walkable(x, z) or onBridge(x, z)
		cache[key] = v
	end
	return v
end
local seen = {}
local function flood(sx, sz)
	local stack = { { (sx - X0) // STEP, (sz - Z0) // STEP } }
	seen[stack[1][1] * 4096 + stack[1][2]] = true
	while #stack > 0 do
		local cur = table.remove(stack)
		for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local i, j = cur[1] + d[1], cur[2] + d[2]
			local key = i * 4096 + j
			if not seen[key] and ok(i, j) then
				seen[key] = true
				table.insert(stack, { i, j })
			end
		end
	end
end
flood(gate.x, gate.z)
local lost
local function reach(name, x, z)
	local best = math.huge
	for di = -2, 2 do
		for dj = -2, 2 do
			local i, j = (x - X0) // STEP + di, (z - Z0) // STEP + dj
			if seen[i * 4096 + j] then
				best = 0
			end
		end
	end
	if best ~= 0 then
		lost = lost or name
	end
end
for _, c in B.Clearings do
	reach(`trảng {c.area} ({c.x},{c.z})`, c.x, c.z)
end
for id, g in B.Gates do
	reach("cổng " .. id, g.x, g.z)
end
reach("tâm sân Mộc Tinh", A.x, A.z)
for _, st in B.Stumps do
	reach("chỗ gốc tre ma", st.x, st.z)
end
check("đi bộ liền một mạch từ cổng Bìa Rừng tới mọi trảng, cổng, sân boss", lost == nil, lost)

print("Chung")
check("bề mặt Terrain thật cao hơn cao độ tính đúng TerrainBias (đo 53 điểm bằng raycast: trung bình +1,97, lệch tối đa 0,2)", B.SurfaceOffset == L.TerrainBias and L.TerrainBias == 2, B.SurfaceOffset)
local kindCount, bad = {}, nil
for _, p in B.props() do
	kindCount[p.kind] = (kindCount[p.kind] or 0) + 1
	local g = B.groundAt(p.x, p.z)
	if g < SEA + 0.8 then
		bad = `{p.kind} ({p.x},{p.z}) đứng trong nước`
	end
end
check("không cây hay đá nào đứng trong nước", bad == nil, bad)
local groves = 0
for kind in B.Clumps do
	groves += kindCount[kind] or 0
	check(`cụm rừng {kind} có mặt trong rừng`, (kindCount[kind] or 0) >= 10, kindCount[kind])
end
-- Mốc 7B gom cây lẻ (Old, Tall, Wall, Rock...) thành cụm nên đếm cụm thay cho đếm từng cây
check("đủ cụm rừng, cây mốc đường, dải rừng xa, măng, hai tháp đèn, rào bản làng", groves >= 120 and groves <= 210 and (kindCount.Lone or 0) >= 8 and (kindCount.Band or 0) >= 10 and (kindCount.Shoot or 0) >= 20 and (kindCount.TotemWarm or 0) + (kindCount.TotemPurple or 0) == 2 and (kindCount.Fence or 0) >= 6, `{groves} cụm`)
local narrow
for _, p in B.props() do -- rồng cưỡi rộng 12 stud: tim đường tới mép vòng chặn ít nhất 6
	for _, k in B.solidsOf(p) do
		local d = L.trailDistance(k[1], k[2]) + 3 - k[3]
		if p.kind ~= "Banyan" and d < 6 then
			narrow = `{p.kind} ({k[1] // 1},{k[2] // 1}) còn {d}`
		end
	end
end
check("đường mòn thông thoáng 12 stud cho rồng cưỡi", narrow == nil, narrow)
print(string.format("       %d vật rải: %s", #B.props(), (function()
	local out = {}
	for k, v in kindCount do
		table.insert(out, k .. " " .. v)
	end
	table.sort(out)
	return table.concat(out, ", ")
end)()))

print("Thoáng cho rồng Trưởng thành (lá thấp hơn 48 stud)")
do
	local fs = require("@lune/fs")
	local function bytes(text)
		local map = {}
		for i = 1, 64 do
			map[("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"):byte(i)] = i - 1
		end
		local out = buffer.create(#text // 4 * 3)
		for i = 0, #text // 4 - 1 do
			local a, b, c, d = text:byte(i * 4 + 1, i * 4 + 4)
			local v = map[a] * 262144 + map[b] * 4096 + (map[c] or 0) * 64 + (map[d] or 0)
			buffer.writeu8(out, i * 3, v // 65536)
			buffer.writeu8(out, i * 3 + 1, v // 256 % 256)
			buffer.writeu8(out, i * 3 + 2, v % 256)
		end
		return out
	end
	-- 1. mesh: mọi thẻ lá thấp nằm trong vòng chặn nới 4 stud (dương xỉ, cỏ dưới 6 stud được phép)
	local out = nil
	local rings = table.clone(B.Clumps)
	rings.Lone = { { 0, 0, 6.4 } }
	for kind, list in rings do
		for _, tail in { "", "Far" } do
			local text = fs.readFile(`src/shared/MeshData/Bam{if kind == "Lone" then "" else "Clump"}{kind}{tail}.luau`)
			local scale, n = tonumber(text:match("scale=([%d%.e-]+)")), tonumber(text:match("vertices=(%d+)"))
			local pos, uv = bytes(text:match('pos="([^"]*)"')), bytes(text:match('uv="([^"]*)"'))
			for i = 0, n - 1 do
				local x, y, z = buffer.readi16(pos, i * 6) * scale, buffer.readi16(pos, i * 6 + 2) * scale, buffer.readi16(pos, i * 6 + 4) * scale
				local u, v = buffer.readf32(uv, i * 8), buffer.readf32(uv, i * 8 + 4)
				local leaf = u > 0.5 and (v < 0.5625 or u < 0.875)
				if leaf and y > 6 and y < 48 then
					local inside = false
					for _, k in list do
						inside = inside or dist(x, z, k[1], k[2]) < k[3] + 4.1
					end
					-- thẻ lá của tán (ngọn trên 48) được rủ xuống dưới một chút
					if not inside and y < 42 then
						out = `{kind}{tail} ({x // 1},{y // 1},{z // 1})`
					end
				end
			end
		end
	end
	-- dải bụi viền trảng không có vòng chặn nên không được làm mờ: phải thấp hơn tầm mắt người đi bộ
	local tallSkirt = nil
	for i = 1, 3 do
		local text = fs.readFile(`src/shared/MeshData/BamSkirt{i}.luau`)
		local scale, pos = tonumber(text:match("scale=([%d%.e-]+)")), bytes(text:match('pos="([^"]*)"'))
		for k = 0, tonumber(text:match("vertices=(%d+)")) - 1 do
			local y = buffer.readi16(pos, k * 6 + 2) * scale
			if y > 6 then
				tallSkirt = `BamSkirt{i} cao {y}`
			end
		end
	end
	check("dải bụi viền trảng thấp hơn 6 stud", tallSkirt == nil, tallSkirt)
	check("cụm rừng: lá thấp không vươn quá 4 stud ngoài vòng thân", out == nil, out)
	-- 2. chỗ đặt: vòng thân nới 4 stud (vùng có lá thấp) cách mép trảng 12, cách tim đường 12, ngoài sân boss
	local zones, near = {}, nil
	for _, p in B.props() do
		if B.Clumps[p.kind] or p.kind == "Lone" then
			for _, k in B.solidsOf(p) do
				local r = k[3] + 4 * p.s
				table.insert(zones, { k[1], k[2], r })
				for _, c in L.Bamboo.clearings do
					if dist(k[1], k[2], c.x, c.z) - r < c.r + 11.6 then
						near = `{p.kind} ({k[1] // 1},{k[2] // 1}) sát trảng ({c.x},{c.z})`
					end
				end
				if L.trailDistance(k[1], k[2]) + 3 - r < 11.6 then
					near = `{p.kind} ({k[1] // 1},{k[2] // 1}) sát đường mòn`
				end
				if dist(k[1], k[2], B.Arena.x, B.Arena.z) - r < B.Arena.radius + 12 then
					near = `{p.kind} ({k[1] // 1},{k[2] // 1}) lấn sân boss`
				end
			end
		end
	end
	check("lá thấp cách mép trảng, cách tim đường mòn, cách mép sân boss 12 stud", near == nil, near)
	-- 3. camera sau lưng 21 stud (cưỡi rồng lớn), người ở bất cứ đâu trong trảng: tia nhìn tới mọi chỗ mọc quái không cắt vùng lá
	local blind = nil
	for _, sp in B.Spawns do
		for a = 0, 330, 30 do
			local mx, mz = sp.x + math.sin(math.rad(a)) * sp.radius, sp.z + math.cos(math.rad(a)) * sp.radius
			for b = 0, 330, 30 do
				local ex, ez = sp.x + math.sin(math.rad(b)) * 21, sp.z + math.cos(math.rad(b)) * 21
				local dx, dz = mx - ex, mz - ez
				local len2 = math.max(dx * dx + dz * dz, 1e-6)
				for _, zone in zones do
					local u = math.clamp(((zone[1] - ex) * dx + (zone[2] - ez) * dz) / len2, 0, 1)
					if dist(ex + dx * u, ez + dz * u, zone[1], zone[2]) < zone[3] then
						blind = `trảng ({sp.x // 1},{sp.z // 1}) bị ({zone[1] // 1},{zone[2] // 1}) che`
					end
				end
			end
		end
	end
	check("từ camera cưỡi rồng nhìn tới mọi chỗ mọc quái không bị lá che", blind == nil, blind)
end

print("Ngân sách (chạy BambooDress thật, mức Cao đứng ở cổng khu)")
do
	local fs = require("@lune/fs")
	local none = { Connect = function() end }
	local worn = {}
	local scene = require("../art/world/tools/scene")({
		env = { TweenInfo = { new = function() end } },
		services = { TweenService = { Create = function()
			return { Play = function() end }
		end } },
		modules = {
			Remotes = { get = function()
				return { OnClientEvent = none }
			end },
			LeafSkin = {
				load = function()
					return true
				end,
				put = function(_, name)
					worn[name] = true
					return true
				end,
			},
		},
	})
	local V = require("@lune/roblox").Vector3
	local D = scene.require(scene.client.World.BambooDress)
	D.build("High")
	local naked = nil
	for name in fs.readFile("src/client/World/BambooDress.luau"):gmatch('"(World%w+)"') do
		local skin = fs.readFile(`src/shared/MeshData/{name}.luau`):match('skin="(%w+)"')
		if skin and not worn[skin] then
			naked = `{name} cần ảnh {skin}`
		end
	end
	check("mesh cảnh chung khai ảnh (skin) thì được khoác ảnh, không trắng như giấy", naked == nil, naked)
	local folder = scene.Workspace.DBBBamboo
	local function blocks()
		local n = 0
		for _, item in folder:GetDescendants() do
			n += if item:IsA("BasePart") then 1 else 0
		end
		return n
	end
	-- mỗi khung hình chỉ dựng, đổi hoặc gỡ vài vật, kể cả khi dịch chuyển đi xa
	local worst = 0
	local function go(id)
		local g = B.Gates[id]
		for _ = 1, 400 do -- đủ cho máy bận: BUDGET tính theo đồng hồ thật
			local before = {}
			for _, item in folder:GetChildren() do
				before[item] = true
			end
			D.step(0.3, V.new(g.x, 20, g.z))
			local changed = 0
			for _, item in folder:GetChildren() do
				if before[item] then
					before[item] = nil
				else
					changed += 1
				end
			end
			for _ in before do
				changed += 1
			end
			worst = math.max(worst, changed)
		end
		return blocks()
	end
	local high = {}
	for id, cap in { BiaRung = 240, SuoiDomDom = 420, RungSau = 490, SanMocTinh = 350 } do -- Mốc 7 trừ 40%
		high[id] = go(id)
		check(`{id}: khối rừng không quá {cap}`, high[id] <= cap, high[id])
	end
	check("dịch chuyển qua lại: mỗi khung đổi không quá 6 khối (3 vật, mỗi vật một bản cũ một bản mới)", worst <= 6 and worst > 0, worst)
	for _, q in { { "Light", 0.6, 0.6 }, { "Potato", 0.32, 0.4 } } do
		D.setQuality({ decor = false, view = q[2], level = q[1] })
		local bad
		for id, n in high do
			local now = go(id)
			if now > n * q[3] then
				bad = `{id} {now} / {n}`
			end
		end
		check(`mức {q[1]}: khối rừng dưới {q[3] * 100}% mức Cao`, bad == nil, bad)
	end
	local fat
	for kind in B.Clumps do
		for _, tail in { "", "Far" } do
			local n = tonumber(fs.readFile(`src/shared/MeshData/BamClump{kind}{tail}.luau`):match("triangles=(%d+)"))
			if n > (if tail == "" then 20000 else 1500) then
				fat = `{kind}{tail} {n}`
			end
		end
	end
	check("cụm gần dưới 20.000 tam giác, bản gọn dưới 1.500", fat == nil, fat)
end

print("Ánh sáng")
do
	local R = require("../src/shared/LightRig")
	local function at(x, z, cave, bless)
		return R.at(x, z, B.Clearings, B.Arena, cave or 0, bless or 0)
	end
	local function same(a, b)
		return math.abs(a.density - b.density) < 1e-6 and math.abs(a.air[1] - b.air[1]) < 1e-6 and math.abs(a.brightness - b.brightness) < 1e-6
	end
	local c = B.Clearings
	check("mỗi nơi đúng sắc: sảnh, tâm Rừng Sâu, sân Mộc Tinh, động; thanh tẩy chỉ đổi trong rừng", same(at(0, 0), R.Looks.Sanh) and same(at(c[12].x, c[12].z), R.Looks.RungSau) and same(at(B.Arena.x, B.Arena.z), R.Looks.SanMocTinh) and same(at(0, -400, 1), R.Looks.Dong) and same(at(0, 0, 0, 1), R.Looks.Sanh) and same(at(c[1].x, c[1].z, 0, 1), R.Looks.ThanhTay), "sai sắc")
	local jump, dark = 0, nil
	local last
	for _, tr in L.Trails do -- đi dọc mọi đường mòn, mỗi bước 1 stud
		last = nil
		for i = 1, #tr.pts - 1 do
			local a, b = tr.pts[i], tr.pts[i + 1]
			local n = math.ceil(dist(a[1], a[2], b[1], b[2]))
			for k = 0, n do
				local look = at(a[1] + (b[1] - a[1]) * k / n, a[2] + (b[2] - a[2]) * k / n)
				if last then
					jump = math.max(jump, math.abs(look.air[1] - last.air[1]), math.abs(look.outdoor[1] - last.outdoor[1]))
				end
				last = look
			end
		end
	end
	for id, look in R.Looks do
		if math.min(look.ambient[1], look.ambient[2], look.ambient[3]) < 60 then
			dark = id
		end
	end
	check("đi dọc đường mòn sắc chuyển êm (mỗi stud đổi không quá 5/255)", jump <= 5, jump)
	check("chỗ khuất nắng vẫn thấy quái (Ambient từ 60 trở lên)", dark == nil, dark)
end

print(string.format("\nKết quả: %d đạt, %d lỗi", passed, failed))
if failed > 0 then
	error("Có bài kiểm tra lỗi")
end
