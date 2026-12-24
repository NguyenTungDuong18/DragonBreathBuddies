-- Rải cây, dây leo, tháp, thạch nhũ... theo đúng hình đá mà server dựng. Chạy: tools/lune run art/world/tools/bake.luau
-- Kết quả: src/shared/MeshData/WorldScatter.luau  { Tên mesh = { x, y, z, yaw, cỡ, x, y, ... } }
local fs = require("@lune/fs")
local K = require("../../../src/server/World/KarstShape")
local L = require("../../../src/shared/WorldLayout")
local seed = 20261224
local function rnd(a, b)
	seed = (seed * 48271) % 2147483647
	return a + (b - a) * (seed / 2147483647)
end
local out, order = {}, {}
local function put(name, x, y, z, yaw, scale)
	if not out[name] then
		out[name] = {}
		table.insert(order, name)
	end
	for _, v in { x, y, z, yaw, scale } do
		table.insert(out[name], string.format("%.4g", v))
	end
end
local function pathDistance(x, y, z)
	local best = 1e9
	local function segment(a, b)
		local dx, dy, dz = b.x - a.x, b.y - a.y, b.z - a.z
		local t = math.clamp(((x - a.x) * dx + (y - a.y) * dy + (z - a.z) * dz) / (dx * dx + dy * dy + dz * dz), 0, 1)
		best = math.min(best, math.sqrt((x - a.x - dx * t) ^ 2 + (y - a.y - dy * t) ^ 2 + (z - a.z - dz * t) ^ 2))
	end
	for _, path in { L.Cave.flight, L.Cave.gallery, L.Rings } do
		for i = 1, #path - 1 do
			segment(path[i], path[i + 1])
		end
	end
	return best
end
local function nearCrystal(x, z, r)
	for _, s in L.CrystalSpots do
		if (s.x - x) ^ 2 + (s.z - z) ^ 2 < r * r then
			return true
		end
	end
	return false
end
local function islet(name)
	for _, i in K.ISLETS do
		if i.name == name then
			return i
		end
	end
end
-- mặt đá cao nhất tại (x, z), tính mọi ô
local function top(x, z)
	local best
	for _, i in K.ISLETS do
		if math.abs(x - i.x) <= i.reach and math.abs(z - i.z) <= i.reach then
			local y = K.surface(i, x, z)
			if y and (not best or y > best) then
				best = y
			end
		end
	end
	return best
end
local function slope(x, z, y)
	local a, b = top(x + 3, z) or -4, top(x, z + 3) or -4
	return math.max(math.abs(a - y), math.abs(b - y)) / 3
end
local spots = {}
local function spaced(x, z, r)
	for _, s in spots do
		if (s[1] - x) ^ 2 + (s[2] - z) ^ 2 < r * r then
			return false
		end
	end
	table.insert(spots, { x, z })
	return true
end
local function plant(cx, cz, reach, want, low)
	local done = 0
	for _ = 1, want * 14 do
		local a, d = rnd(0, math.pi * 2), reach * math.sqrt(rnd(0, 1))
		local x, z = cx + math.cos(a) * d, cz + math.sin(a) * d
		local y = top(x, z)
		if y and y > low and slope(x, z, y) < 1.9 and not nearCrystal(x, z, 13) and pathDistance(x, y, z) > 14 and spaced(x, z, 6.5) then
			local scale = rnd(0.75, 1.35)
			if rnd(0, 1) < 0.62 then
				put("WorldTreeA", x, y, z, rnd(0, 6.28), scale)
			else
				put("WorldTreeB", x, y, z, rnd(0, 6.28), scale)
			end
			done += 1
			if done >= want then
				break
			end
		end
	end
end
-- dây leo: dò từ ngoài vào vách ở một độ cao
local function vines(cx, cz, reach, want, y0, y1)
	local done = 0
	for _ = 1, want * 12 do
		local a, y = rnd(0, math.pi * 2), rnd(y0, y1)
		local d = reach
		while d > 4 and K.depthAt(cx + math.cos(a) * d, y, cz + math.sin(a) * d) <= 0 do
			d -= 1
		end
		if d > 4 and d < reach then
			local x, z = cx + math.cos(a) * d, cz + math.sin(a) * d
			local function g(dx, dz)
				return K.depthAt(x + dx, y, z + dz)
			end
			local nx, nz = g(-2, 0) - g(2, 0), g(0, -2) - g(0, 2)
			if pathDistance(x, y, z) > 16 and spaced(x, z, 5) and (nx ~= 0 or nz ~= 0) then
				put("WorldVine", x, y, z, math.atan2(nx, nz), rnd(0.8, 1.5))
				done += 1
				if done >= want then
					break
				end
			end
		end
	end
end
for _, i in K.ISLETS do
	if not i.kind then
		plant(i.x, i.z, i.reach * 0.68, 13, 9)
		vines(i.x, i.z, i.reach, 5, 18, i.top * 0.62)
	end
end
plant(-20, -380, 120, 56, 34)
vines(-20, -390, 150, 16, 26, 88)
for _, name in { "BaiCat", "BaiDua", "BaiSao", "GoMe" } do
	local i = islet(name)
	for n = 1, 4 do
		local a = n * 1.57 + rnd(-0.3, 0.3)
		local x, z = i.x + math.cos(a) * 15, i.z + math.sin(a) * 15
		put("WorldPalm", x, (K.surface(i, x, z) or 0) - 0.4, z, rnd(0, 6.28), rnd(0.85, 1.25))
	end
end
-- tháp trên đỉnh núi
for _, t in { { "HonKiem", 21, -18, 1.35 }, { "HonCanh", -12, 24, 1.2 }, { "HonMay", -30, 10, 1.5 }, { "HonCong", 19, 18, 1.3 }, { "HonRua", 0, 6, 1.5 } } do
	local i = islet(t[1])
	local x, z = i.x + t[2], i.z + t[3]
	put("WorldTower", x, (top(x, z) or 0) - 1.2, z, rnd(0, 1.5), t[4])
end
-- đá mồ côi trên biển
local rocks = 0
for _ = 1, 900 do
	local a, d = rnd(0, 6.28), rnd(205, 500)
	local x, z = math.cos(a) * d, math.sin(a) * d
	local clear = pathDistance(x, 8, z) > 26
	for _, i in K.ISLETS do
		clear = clear and (x - i.x) ^ 2 + (z - i.z) ^ 2 > (i.reach + 6) ^ 2
	end
	for _, list in { L.RaftHouses, L.Junks, L.Sampans, { L.Mother, L.Terraces } } do
		for _, o in list do
			clear = clear and (x - o.x) ^ 2 + (z - o.z) ^ 2 > ((o.radius or o.reach or 14) + 18) ^ 2
		end
	end
	if clear and spaced(x, z, 46) then
		put("WorldStack", x, -4, z, rnd(0, 6.28), rnd(0.7, 1.6))
		rocks += 1
		if rocks >= 24 then
			break
		end
	end
end
-- trong động
spots = {}
local function inCave(count, tries, gap, fn)
	local done = 0
	for _ = 1, tries do
		local x, z
		if rnd(0, 1) < 0.76 then
			x, z = rnd(-46, 48), rnd(-486, -300)
		else
			x, z = rnd(-140, -50), rnd(-432, -366)
		end
		if K.hollow(x, 34, z) > 2 and fn(x, z, gap) then
			done += 1
			if done >= count then
				break
			end
		end
	end
	print("động", count, done)
end
local function nearSkylight(x, z)
	for _, s in L.Cave.skylights do
		if (s.x - x) ^ 2 + (s.z - z) ^ 2 < (s.radius + 5) ^ 2 then
			return true
		end
	end
	return false
end
inCave(46, 3000, 10, function(x, z, gap)
	local y = 36
	while y < 110 and K.hollow(x, y, z) > 0 do
		y += 1
	end
	local scale = rnd(0.7, 1.75)
	if y > 104 or nearSkylight(x, z) or pathDistance(x, y - 17 * scale, z) < 22 + 3 * scale or not spaced(x, z, gap) then
		return false
	end
	put("WorldStalactite", x, y, z, rnd(0, 6.28), scale)
	return true
end)
local function ground(x, z)
	local y = 26
	while y > -3 and K.hollow(x, y, z) > 0 do
		y -= 0.5
	end
	return y
end
local function onFloor(name, count, gap, wall, low, high)
	spots = {}
	inCave(count, 4000, gap, function(x, z)
		local y = ground(x, z)
		local side = K.hollow(x, y + 9, z)
		if y < 1 or y > 18 or side > wall or nearCrystal(x, z, 9) or pathDistance(x, y + 8, z) < 20 or not spaced(x, z, gap) then
			return false
		end
		for _, p in L.Cave.pools do
			if (p.x - x) ^ 2 + (p.z - z) ^ 2 < (p.radius + 3) ^ 2 then
				return false
			end
		end
		put(name, x, y, z, rnd(0, 6.28), rnd(low, high))
		return true
	end)
end
onFloor("WorldStalagmite", 24, 11, 9, 0.8, 1.7)
onFloor("WorldCluster", 22, 13, 8, 0.7, 1.5)
onFloor("WorldShroom", 22, 9, 14, 0.8, 1.6)

local text = { "-- Tự sinh bởi art/world/tools/bake.luau, đừng sửa tay\nreturn {" }
table.sort(order)
for _, name in order do
	table.insert(text, `\t{name} = \{{table.concat(out[name], ",")}},`)
	print(name, #out[name] / 5)
end
table.insert(text, "}\n")
fs.writeFile("src/shared/MeshData/WorldScatter.luau", table.concat(text, "\n"))
