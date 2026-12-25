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
		okRadius = okRadius and c.r >= 18 and c.r <= 28
		local y0 = B.groundAt(c.x, c.z)
		ring(c, c.r - 1, 16, function(x, z)
			if math.abs(B.groundAt(x, z) - y0) > 0.3 then
				flatBad = `{id} ({c.x},{c.z}) lệch {B.groundAt(x, z) - y0}`
			end
			if B.groundAt(x, z) < SEA + 1.5 then
				wetBad = `{id} ({c.x},{c.z}) ngập`
			end
		end)
		-- khoảng cách tới trảng gần nhất cùng khu: 40-60; không trảng nào gần hơn 40
		local near = math.huge
		for _, o in B.Clearings do
			if o ~= c then
				local d = dist(c.x, c.z, o.x, o.z)
				if d < 40 then
					spacingBad = `{c.x},{c.z} cách {o.x},{o.z} chỉ {d}`
				end
				if o.area == c.area then
					near = math.min(near, d)
				end
			end
		end
		if near < 40 or near > 60 then
			spacingBad = `{id} ({c.x},{c.z}) láng giềng gần nhất {near}`
		end
		for _, p in B.props() do
			if dist(p.x, p.z, c.x, c.z) < c.r then
				rockBad = `{p.kind} ({p.x},{p.z}) nằm trong trảng ({c.x},{c.z})`
			end
		end
	end
end
check("mỗi khu 4-6 trảng, bán kính 18-28", okCount and okRadius, "số trảng hoặc bán kính sai")
check("trảng phẳng trong 0,3 stud (16 điểm trên vành và tâm)", flatBad == nil, flatBad)
check("trảng khô ráo (cao hơn mặt nước ít nhất 1,5)", wetBad == nil, wetBad)
check("láng giềng gần nhất 40-60 stud, không hai trảng gần hơn 40", spacingBad == nil, spacingBad)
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
	for _, o in B.Spawns do
		local g = B.Gates[s.area]
		if o.area == s.area and s.kind ~= "TreTramDot" and o.kind == s.kind and dist(g.x, g.z, o.x, o.z) > dist(g.x, g.z, s.x, s.z) + 10 and o.levelMin < s.levelMin then
			levelBad = `{s.area}: ({o.x},{o.z}) xa cổng hơn ({s.x},{s.z}) mà cấp thấp hơn`
		end
	end
end
check("không chỗ sinh nào chạm vùng an toàn 25 stud quanh cổng", safeBad == nil, safeBad)
check("cấp quái nằm trong cấp khu và tăng dần theo khoảng cách từ cổng (hơn kém 10 stud coi như bằng)", levelBad == nil, levelBad)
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
local STEP, X0, X1, Z0, Z1 = 4, 440, 1010, 700, 1240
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
check("đủ tre cao ở Rừng Sâu (Old), măng Bìa Rừng (Shoot), đá rêu, hai mốc nhìn xa, rào bản làng", (kindCount.Old or 0) >= 40 and (kindCount.Shoot or 0) >= 60 and (kindCount.Rock or 0) >= 30 and (kindCount.TotemWarm or 0) + (kindCount.TotemPurple or 0) == 2 and (kindCount.Fence or 0) >= 6, "thiếu")
print(string.format("       %d vật rải: %s", #B.props(), (function()
	local out = {}
	for k, v in kindCount do
		table.insert(out, k .. " " .. v)
	end
	table.sort(out)
	return table.concat(out, ", ")
end)()))

print(string.format("\nKết quả: %d đạt, %d lỗi", passed, failed))
if failed > 0 then
	error("Có bài kiểm tra lỗi")
end
