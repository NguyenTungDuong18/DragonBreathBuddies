-- Ghi src/shared/CliffSpots.luau: chỗ đặt cây bám vách (WorldRockCliffTree) và cây trên đỉnh trụ đá, dò theo
-- KarstShape.depthAt thật để chân luôn chạm mặt đá (không lơ lửng, không chôn). Chạy: tools/lune run art/world/tools/cliffspots.luau
local fs = require("@lune/fs")
local L = require("../../../src/shared/WorldLayout")
local K = require("../../../src/server/World/KarstShape")
local SEA = L.SeaLevel
local floor, sin, cos, atan2 = math.floor, math.sin, math.cos, math.atan2

local function rng(seed: number): () -> number
	local s = seed % 2147483647
	return function()
		s = (s * 48271) % 2147483647
		return s / 2147483647
	end
end

local function d(x: number, y: number, z: number): number
	return K.depthAt(x, y, z)
end

-- Mặt đá theo phương ngang: đi từ ngoài vào theo hướng (dx, dz) ở độ cao y tới khi depth >= 0
local function wallPoint(cx: number, cz: number, y: number, dx: number, dz: number, from: number, to: number): (number?, number?)
	local t = from
	while t > to and d(cx + dx * t, y, cz + dz * t) < 0 do
		t -= 1
	end
	if t <= to then
		return nil
	end
	local lo, hi = t, t + 1 -- lo trong đá, hi ngoài đá
	for _ = 1, 8 do
		local mid = (lo + hi) / 2
		if d(cx + dx * mid, y, cz + dz * mid) >= 0 then
			lo = mid
		else
			hi = mid
		end
	end
	return cx + dx * lo, cz + dz * lo
end

local function round(n: number): number
	return floor(n * 10 + 0.5) / 10
end

local cliff, top = {}, {}
local trunk = table.clone(L.Islets)
for _, k in L.LandKarsts do
	table.insert(trunk, k)
end
for _, isle in trunk do
	if isle.kind == nil then
		local rand = rng(floor(isle.seed * 100))
		for _, c in isle.columns do
			local cx, cz = isle.x + c.x, isle.z + c.z
			do
				local want, got = math.min(if isle.name:sub(1, 5) == "HoaLu" then 5 else 2, floor(c.height / 40)), 0
				for _ = 1, 240 do
					if got >= want then
						break
					end
					local h = 0.22 + rand() * 0.5
					local a = rand() * math.pi * 2
					local sc = 0.9 + rand() * 0.4
					local y = SEA + h * c.height
					local dx, dz = cos(a), sin(a)
					local px, pz = wallPoint(cx + (c.leanX or 0) * h * c.height, cz + (c.leanZ or 0) * h * c.height, y, dx, dz, c.radius * 1.6 + 6, 2)
					if px then
						-- pháp tuyến ngang = ngược gradient của depth
						local e = 1.5
						local gx = d(px + e, y, pz) - d(px - e, y, pz)
						local gz = d(px, y, pz + e) - d(px, y, pz - e)
						local gy = d(px, y + e, pz) - d(px, y - e, pz)
						local gl = math.sqrt(gx * gx + gz * gz)
						if gl > 1e-3 and math.abs(gy) < 0.6 * gl then
							local nx, nz = -gx / gl, -gz / gl
							local yaw = atan2(nx, nz)
							local rx, rz = cos(yaw), -sin(yaw)
							local best
							-- đẩy gốc vào vách 0,5..2 stud tới khi tâm và bốn góc chân đều cách mặt đá -1..+3
							for _, push in { 1.0, 0.5, 1.5, 2.0 } do
								local ox, oz = px - nx * push, pz - nz * push
								local ok = true
								for _, p in { { 0, 0 }, { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
									local fx = ox + rx * p[1] * 4.5 * sc + nx * p[2] * 1.0
									local fz = oz + rz * p[1] * 4.5 * sc + nz * p[2] * 1.0
									local dd = d(fx, y, fz)
									if dd < -0.7 or dd > 2.7 then
										ok = false
									end
								end
								if ok then
									best = { ox, oz }
									break
								end
							end
							if best then
								table.insert(cliff, { round(best[1]), round(y), round(best[2]), round(yaw * 100) / 100, round(sc * 100) / 100 })
								got += 1
							end
						end
					end
				end
			end
			if c.height >= 30 then
				local up = c.height - 1.5
				local count = if c.radius > 18 then 4 else 2
				for k = 1, count do
					local a, dist = rand() * math.pi * 2, (0.05 + rand() * 0.2) * c.radius
					local x = cx + cos(a) * dist + (c.leanX or 0) * up
					local z = cz + sin(a) * dist + (c.leanZ or 0) * up
					local rot, sc = rand() * 6.28, 0.8 + rand() * 0.5
					-- mặt đá thật: dò từ trên xuống
					local y = SEA + c.height + 8
					while y > SEA and d(x, y, z) < 0 do
						y -= 1
					end
					if y > SEA + 4 then
						local lo, hi = y, y + 1
						for _ = 1, 6 do
							local mid = (lo + hi) / 2
							if d(x, mid, z) >= 0 then
								lo = mid
							else
								hi = mid
							end
						end
						-- chỉ đặt chỗ gần phẳng: độ dốc nhỏ
						local s = math.max(math.abs(d(x + 2, lo, z) - d(x - 2, lo, z)), math.abs(d(x, lo, z + 2) - d(x, lo, z - 2)))
						if s < 3.2 and d(x, lo + 3.4, z) < 0 and d(round(x), round(lo - 0.7), round(z)) > -0.7 and d(round(x), round(lo - 0.7), round(z)) < 2.7 then
							local big = k == 1 and c.radius > 20
							table.insert(top, { round(x), round(lo - 0.7), round(z), round(rot * 100) / 100, round(sc * (if big then 1.25 else 1) * 100) / 100, (k + isle.x) % 2, if k > 2 then 1 else 0 })
						end
					end
				end
			end
		end
	end
end

local out = { "--!strict", "-- Tự sinh bởi art/world/tools/cliffspots.luau, đừng sửa tay.", "-- cliff = { x, y, z, yaw, tỷ lệ } (gốc WorldRockCliffTree, mặt trước +Z hướng ra khỏi vách)", "-- top = { x, y, z, góc xoay, tỷ lệ, 0 = WorldTreeA | 1 = WorldTreeB, 1 nếu bỏ đèn }", "return {", "\tcliff = {" }
for _, s in cliff do
	table.insert(out, `\t\t\{ {table.concat(s, ", ")} \},`)
end
table.insert(out, "\t},")
table.insert(out, "\ttop = {")
for _, s in top do
	table.insert(out, `\t\t\{ {table.concat(s, ", ")} \},`)
end
table.insert(out, "\t},")
table.insert(out, "}")
fs.writeFile("src/shared/CliffSpots.luau", table.concat(out, "\n") .. "\n")
print("cliff", #cliff, "top", #top)
