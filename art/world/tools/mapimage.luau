-- Vẽ bản đồ nhìn từ trên (đất liền, đảo đá, đường mòn, cầu, đường đua, ngọc, công trình) ra file TGA.
-- Chạy: tools/lune run art/world/tools/mapimage.luau <file.tga> [cỡ ảnh, mặc định 1500]
-- Đổi sang PNG: blender -b --python art/world/tools/tga2png.py -- <file.tga> <file.png>
local fs = require("@lune/fs")
local process = require("@lune/process")
local K = require("../../../src/server/World/KarstShape")
local L = require("../../../src/shared/WorldLayout")

local out = process.args[1] or "map.tga"
local SIZE = tonumber(process.args[2]) or 1500
local SEA = L.SeaLevel
local SPAN = 3200 -- stud phủ bởi ảnh
local scale = SIZE / SPAN
local img = buffer.create(SIZE * SIZE * 3)
local function put(px, py, r, g, b)
	if px < 0 or py < 0 or px >= SIZE or py >= SIZE then
		return
	end
	local o = (py * SIZE + px) * 3
	buffer.writeu8(img, o, b)
	buffer.writeu8(img, o + 1, g)
	buffer.writeu8(img, o + 2, r)
end
local function toPx(x, z)
	return math.floor(SIZE / 2 + x * scale), math.floor(SIZE / 2 + z * scale)
end

-- 1. Nền: biển, đất liền có bóng đổ
for py = 0, SIZE - 1 do
	for px = 0, SIZE - 1 do
		local x, z = (px - SIZE / 2) / scale, (py - SIZE / 2) / scale
		local d = math.sqrt(x * x + z * z)
		local r, g, b = 30, 150, 168
		if d > L.Radius then
			r, g, b = 22, 70, 96
		end
		local h, owner = L.landHeight(x, z)
		if h > SEA + 0.4 then
			local k = math.clamp((h - SEA) / 180, 0, 1)
			local sh = (L.landHeight(x - 6, z - 6) - L.landHeight(x + 6, z + 6)) * 0.9
			if h < SEA + 3 then
				r, g, b = 246, 226, 170
			elseif owner and owner.kind == "Dune" then
				r, g, b = 238 - k * 30, 206 - k * 40, 140
			elseif owner and owner.kind == "Terrace" then
				r, g, b = 120 + k * 80, 170 - k * 30, 84 + k * 20
			else
				r, g, b = 104 + k * 110, 176 - k * 50, 88 + k * 100
			end
			r, g, b = r + sh, g + sh, b + sh
		end
		put(px, py, math.clamp(r, 0, 255), math.clamp(g, 0, 255), math.clamp(b, 0, 255))
	end
end
-- 2. Đảo đá vôi: chỗ nào có đá ở sát mặt biển thì tô, cao thì sáng hơn
for _, i in K.ISLETS do
	if i.kind ~= "Land" then
		local x0, z0 = toPx(i.x - i.reach, i.z - i.reach)
		local x1, z1 = toPx(i.x + i.reach, i.z + i.reach)
		for py = z0, z1 do
			for px = x0, x1 do
				local x, z = (px - SIZE / 2) / scale, (py - SIZE / 2) / scale
				local top
				for y = i.top, SEA + 1, -8 do
					if K.depth(i, x, y, z) > 0 then
						top = y
						break
					end
				end
				if top then
					local k = math.clamp((top - SEA) / 200, 0, 1)
					if i.kind == "Dome" then
						put(px, py, 246, 226, 170)
					elseif i.kind == "Massif" then
						put(px, py, 70 + k * 70, 140 + k * 40, 90 + k * 60)
					else
						put(px, py, 96 + k * 120, 150 + k * 60, 96 + k * 110)
					end
				end
			end
		end
	end
end

local function disc(x, z, radius, r, g, b)
	local cx, cz = toPx(x, z)
	local pr = math.max(1, math.floor(radius * scale + 0.5))
	for dy = -pr, pr do
		for dx = -pr, pr do
			if dx * dx + dy * dy <= pr * pr then
				put(cx + dx, cz + dy, r, g, b)
			end
		end
	end
end
local function ring(x, z, radius, r, g, b)
	local cx, cz = toPx(x, z)
	local pr = radius * scale
	for k = 0, 720 do
		local a = k / 720 * math.pi * 2
		put(cx + math.floor(math.cos(a) * pr + 0.5), cz + math.floor(math.sin(a) * pr + 0.5), r, g, b)
	end
end
local function line(x0, z0, x1, z1, r, g, b, thick)
	local ax, az = toPx(x0, z0)
	local bx, bz = toPx(x1, z1)
	local n = math.max(math.abs(bx - ax), math.abs(bz - az), 1)
	for s = 0, n do
		local px, py = ax + (bx - ax) * s / n, az + (bz - az) * s / n
		for dy = 0, thick - 1 do
			for dx = 0, thick - 1 do
				put(math.floor(px) + dx, math.floor(py) + dy, r, g, b)
			end
		end
	end
end

-- 3. Quảng trường, tổ, Rồng Mẹ, vùng khóa
disc(0, 0, L.Plaza.EdgeRadius, 196, 176, 150)
disc(0, 0, L.Plaza.DrumRadius, 170, 110, 60)
for _, n in L.Nests do
	disc(n.x, n.z, n.radius, 200, 70, 60)
end
for side = -1, 1, 2 do
	local w = L.NestWalk
	for deg = w.fromDeg, w.toDeg, 1 do
		local a = math.rad(deg) * side
		disc(math.sin(a) * w.radius, -math.cos(a) * w.radius, 4, 140, 96, 60)
	end
end
disc(L.Mother.x, L.Mother.z, L.Mother.radius, 80, 190, 170)
local z = L.Zones[1]
line(z.minX, z.minZ, z.maxX, z.minZ, 120, 255, 230, 2)
line(z.maxX, z.minZ, z.maxX, z.maxZ, 120, 255, 230, 2)
line(z.maxX, z.maxZ, z.minX, z.maxZ, 120, 255, 230, 2)
line(z.minX, z.maxZ, z.minX, z.minZ, 120, 255, 230, 2)
-- biên thế giới
ring(0, 0, L.Radius, 255, 255, 255)

-- 4. Đường mòn, cầu, làng nổi
for _, t in L.Trails do
	for i = 1, #t.pts - 1 do
		line(t.pts[i][1], t.pts[i][2], t.pts[i + 1][1], t.pts[i + 1][2], 255, 236, 180, 2)
	end
end
for _, b in L.Bridges do
	line(b.x, b.z0, b.x, b.z0 + b.spans * b.span, 255, 255, 255, 3)
end
for _, h in L.RaftHouses do
	disc(h.x, h.z, 12, 150, 100, 60)
end
local m = L.Market
disc(m.x, m.z, 30, 220, 150, 60)
-- 5. Công trình
local color = { WorldPagodaTower = { 255, 60, 60 }, WorldTemple = { 255, 60, 60 }, WorldLighthouse = { 255, 255, 120 }, WorldGateGrand = { 255, 150, 40 }, WorldChamTower = { 255, 100, 200 }, WorldDragonStatue = { 120, 60, 200 } }
for _, s in L.Structures do
	local c = color[s.mesh]
	if c then
		disc(s.x, s.z, 9, c[1], c[2], c[3])
	elseif s.mesh == "WorldWallSeg" or s.mesh == "WorldWallTower" then
		disc(s.x, s.z, 5, 110, 100, 90)
	else
		disc(s.x, s.z, 5, 60, 40, 30)
	end
end
-- 6. Đường đua và ngọc
for i = 1, #L.Rings - 1 do
	line(L.Rings[i].x, L.Rings[i].z, L.Rings[i + 1].x, L.Rings[i + 1].z, 255, 190, 40, 2)
end
for i, r in L.Rings do
	disc(r.x, r.z, 11, 255, 190, 40)
	disc(r.x, r.z, 6, 120, 60, 0)
	local _ = i
end
for _, s in L.CrystalSpots do
	if s.zone == 1 then
		disc(s.x, s.z, 8, 255, 70, 220)
	end
end

-- 7. Chữ (phông 5x7, chỉ chữ hoa và số, không dấu)
local FONT: { [string]: { string } } = {
	A = { "01110", "10001", "10001", "11111", "10001", "10001", "10001" },
	B = { "11110", "10001", "10001", "11110", "10001", "10001", "11110" },
	C = { "01110", "10001", "10000", "10000", "10000", "10001", "01110" },
	D = { "11110", "10001", "10001", "10001", "10001", "10001", "11110" },
	E = { "11111", "10000", "10000", "11110", "10000", "10000", "11111" },
	F = { "11111", "10000", "10000", "11110", "10000", "10000", "10000" },
	G = { "01110", "10001", "10000", "10111", "10001", "10001", "01110" },
	H = { "10001", "10001", "10001", "11111", "10001", "10001", "10001" },
	I = { "01110", "00100", "00100", "00100", "00100", "00100", "01110" },
	J = { "00111", "00010", "00010", "00010", "00010", "10010", "01100" },
	K = { "10001", "10010", "10100", "11000", "10100", "10010", "10001" },
	L = { "10000", "10000", "10000", "10000", "10000", "10000", "11111" },
	M = { "10001", "11011", "10101", "10101", "10001", "10001", "10001" },
	N = { "10001", "11001", "10101", "10011", "10001", "10001", "10001" },
	O = { "01110", "10001", "10001", "10001", "10001", "10001", "01110" },
	P = { "11110", "10001", "10001", "11110", "10000", "10000", "10000" },
	Q = { "01110", "10001", "10001", "10001", "10101", "10010", "01101" },
	R = { "11110", "10001", "10001", "11110", "10100", "10010", "10001" },
	S = { "01111", "10000", "10000", "01110", "00001", "00001", "11110" },
	T = { "11111", "00100", "00100", "00100", "00100", "00100", "00100" },
	U = { "10001", "10001", "10001", "10001", "10001", "10001", "01110" },
	V = { "10001", "10001", "10001", "10001", "10001", "01010", "00100" },
	W = { "10001", "10001", "10001", "10101", "10101", "11011", "10001" },
	X = { "10001", "10001", "01010", "00100", "01010", "10001", "10001" },
	Y = { "10001", "10001", "01010", "00100", "00100", "00100", "00100" },
	Z = { "11111", "00001", "00010", "00100", "01000", "10000", "11111" },
	["0"] = { "01110", "10001", "10011", "10101", "11001", "10001", "01110" },
	["1"] = { "00100", "01100", "00100", "00100", "00100", "00100", "01110" },
	["2"] = { "01110", "10001", "00001", "00110", "01000", "10000", "11111" },
	["3"] = { "11110", "00001", "00001", "01110", "00001", "00001", "11110" },
	["4"] = { "00010", "00110", "01010", "10010", "11111", "00010", "00010" },
	["5"] = { "11111", "10000", "11110", "00001", "00001", "10001", "01110" },
	["6"] = { "00110", "01000", "10000", "11110", "10001", "10001", "01110" },
	["7"] = { "11111", "00001", "00010", "00100", "01000", "01000", "01000" },
	["8"] = { "01110", "10001", "10001", "01110", "10001", "10001", "01110" },
	["9"] = { "01110", "10001", "10001", "01111", "00001", "00010", "01100" },
	["-"] = { "00000", "00000", "00000", "11111", "00000", "00000", "00000" },
	[" "] = { "00000", "00000", "00000", "00000", "00000", "00000", "00000" },
}
local function text(x, z, content, size, r, g, b)
	local px0, py0 = toPx(x, z)
	px0 -= math.floor(#content * 6 * size / 2)
	for ci = 1, #content do
		local glyph = FONT[content:sub(ci, ci):upper()] or FONT[" "]
		for row = 1, 7 do
			for col = 1, 5 do
				if glyph[row]:sub(col, col) == "1" then
					for dy = 0, size - 1 do
						for dx = 0, size - 1 do
							local px, py = px0 + ((ci - 1) * 6 + col - 1) * size + dx, py0 + (row - 1) * size + dy
							-- viền đen cho dễ đọc
							for ox = -1, 1 do
								for oy = -1, 1 do
									put(px + ox, py + oy, 10, 20, 30)
								end
							end
						end
					end
				end
			end
		end
	end
	for ci = 1, #content do
		local glyph = FONT[content:sub(ci, ci):upper()] or FONT[" "]
		for row = 1, 7 do
			for col = 1, 5 do
				if glyph[row]:sub(col, col) == "1" then
					for dy = 0, size - 1 do
						for dx = 0, size - 1 do
							put(px0 + ((ci - 1) * 6 + col - 1) * size + dx, py0 + (row - 1) * size + dy, r, g, b)
						end
					end
				end
			end
		end
	end
end
for _, r in L.Regions do
	text(r.x, r.z - r.radius * 0.35, r.id, 2, 255, 255, 255)
end
for i, r in L.Rings do
	text(r.x + 14, r.z - 4, tostring(i), 1, 255, 210, 80)
end
text(0, -L.Radius - 40, "N", 3, 255, 255, 255)

-- TGA không nén, gốc trên trái
local header = string.char(0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, SIZE % 256, math.floor(SIZE / 256), SIZE % 256, math.floor(SIZE / 256), 24, 32)
fs.writeFile(out, header .. buffer.tostring(img))
print("đã ghi " .. out)
