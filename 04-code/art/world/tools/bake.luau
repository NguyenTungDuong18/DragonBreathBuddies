-- Rải thạch nhũ, ngọc, nấm trong Động Ngọc theo đúng hình đá mà server dựng. Chạy: tools/lune run art/world/tools/bake.luau
-- Bản đang dùng chốt từ Mốc 5: đường bay trong hang đã đổi, chạy lại sẽ ra chỗ khác, phải xem lại trong Studio.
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
		if y < 1 or y > 18 or side > wall or pathDistance(x, y + 8, z) < 20 or not spaced(x, z, gap) then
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
