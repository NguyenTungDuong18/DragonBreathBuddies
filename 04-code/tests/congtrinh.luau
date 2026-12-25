-- Kiểm tra bộ công trình và mặt trống: có đủ mesh, đúng cỡ bao đã chốt, chỉ số tam giác hợp lệ, trong ngân sách tam giác và dung lượng.
-- Chạy: tools/lune run tests/congtrinh.luau
local fs = require("@lune/fs")
local serde = require("@lune/serde")

local passed, failed = 0, 0
local function check(name: string, ok: boolean, detail: any?)
	if ok then
		passed += 1
		print("  OK   " .. name)
	else
		failed += 1
		print("  LỖI  " .. name .. " -> " .. tostring(detail))
	end
end

-- Giải base64 ra mảng byte
local ALPHA = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local LUT: { [number]: number } = {}
for i = 1, #ALPHA do
	LUT[string.byte(ALPHA, i)] = i - 1
end
local function decode(s: string): { number }
	local out, n, acc, bits = {}, 0, 0, 0
	for i = 1, #s do
		local v = LUT[string.byte(s, i)]
		if v then
			acc = acc * 64 + v
			bits += 6
			if bits >= 8 then
				bits -= 8
				local p = 2 ^ bits
				n += 1
				out[n] = math.floor(acc / p) % 256
				acc = acc % p
			end
		end
	end
	return out
end

-- Một chuỗi của mesh thành mảng byte; mesh mới nén zstd (art/lib/meshzip.py)
local function stream(block: string, key: string): { number }
	local bytes = decode(block:match(key .. '="([^"]*)"') :: string)
	if not block:find("zip=true", 1, true) then
		return bytes
	end
	local raw = buffer.create(#bytes)
	for i, b in bytes do
		buffer.writeu8(raw, i - 1, b)
	end
	local plain = serde.decompress("zstd", buffer.tostring(raw))
	local out = table.create(#plain, 0)
	for i = 1, #plain do
		out[i] = string.byte(plain, i)
	end
	return out
end

type Info = { vertices: number, triangles: number, lo: { number }, hi: { number }, bad: number, degenerate: number, bytes: number }
local function load(name: string): Info?
	local path = "src/shared/MeshData/" .. name .. ".luau"
	if not fs.isFile(path) then
		return nil
	end
	local text = fs.readFile(path)
	local at = text:find("mesh={", 1, true) :: number
	local block = text:sub(at, (text:find("}", at, true) :: number))
	local vertices = tonumber(block:match("vertices=(%d+)")) :: number
	local triangles = tonumber(block:match("triangles=(%d+)")) :: number
	local scale = tonumber(block:match("scale=([%d%.eE%-]+)")) :: number
	local pos, tri = stream(block, "pos"), stream(block, "tri")
	local lo, hi = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
	for i = 0, vertices - 1 do
		for a = 1, 3 do
			local k = i * 6 + (a - 1) * 2 + 1
			local v = pos[k] + pos[k + 1] * 256
			if v >= 32768 then
				v -= 65536
			end
			v *= scale
			lo[a], hi[a] = math.min(lo[a], v), math.max(hi[a], v)
		end
	end
	local bad, degenerate = 0, 0
	for t = 0, triangles - 1 do
		local idx = {}
		for c = 0, 2 do
			local k = t * 6 + c * 2 + 1
			idx[c + 1] = tri[k] + tri[k + 1] * 256
			if idx[c + 1] >= vertices then
				bad += 1
			end
		end
		if idx[1] == idx[2] or idx[2] == idx[3] or idx[1] == idx[3] then
			degenerate += 1
		end
	end
	return { vertices = vertices, triangles = triangles, lo = lo, hi = hi, bad = bad, degenerate = degenerate, bytes = #text }
end

-- Mesh mới: cỡ bao chốt (rộng, cao, sâu), gốc ở chân giữa. Vòng 7B (file 10): tháp Hoa Lư to ngang, tháp Chăm lớn, hải đăng cao gần gấp đôi, tường dài 60
local NEW: { [string]: { number } } = {
	PagodaTower = { 54, 110, 54 }, GateGrand = { 90, 60, 0 }, WallSeg = { 60, 22, 9 }, WallTower = { 16, 34, 16 }, CommunalHouse = { 60, 34, 34 }, Temple = { 50, 46, 50 },
	StoneBridge = { 60, 0, 14 }, StiltHouse = { 24, 20, 18 }, ChamTower = { 20, 58, 20 }, ChamGreat = { 43.6, 112, 0 }, Lighthouse = { 0, 140, 0 }, DragonStatue = { 24, 60, 24 },
	DrumMonument = { 46, 0, 46 }, FieldHut = { 6, 8, 6 }, RockCliffTree = { 0, 0, 0 }, WaterPavilion = { 26, 26, 26 }, StoneLantern = { 0, 9, 0 }, PineTree = { 0, 31.5, 0 }, GateRuin = { 30, 24, 0 }, CliffStairs = { 0, 20, 40 },
}
-- Vật mốc: gốc ở tâm thân tháp, phần nhô một phía (đầu rồng hải đăng, tiền sảnh tháp Chăm) nên hộp bao lệch tâm; file 10 cho 20.000 tam giác vì mỗi vùng chỉ có một
local LANDMARK = { PagodaTower = 1.3, ChamGreat = 12, Lighthouse = 15 }
local ROOTED = { PineTree = true, RockCliffTree = true } -- rễ, bờ ruộng cắm xuống dưới gốc để không hở chân trên đất dốc
local FAR = { "PagodaTower", "GateGrand", "WallTower", "ChamTower", "ChamGreat", "Lighthouse", "DragonStatue", "DrumMonument", "CommunalHouse", "Temple", "StoneBridge", "WaterPavilion" }
-- Mesh cũ nâng cấp: hộp bao cũ (rộng, cao, sâu) và trần tam giác (bằng bản gốc; Stele, Brazier nới ở Mốc 7B vì mặt lớn phải chia nhỏ để nướng bóng khuất và khoác ảnh), vì cảnh nhìn từ sân đã gần giới hạn 200 nghìn
local OLD: { [string]: { number } } = {
	GateTop = { 73.2, 39.9, 22.7, 5598 },
	Stele = { 11.1, 16.7, 16.2, 1300 }, StairDragon = { 5.7, 11.9, 19.2, 1586 }, Brazier = { 4.4, 3.8, 4.7, 300 },
}

print("Mesh mới")
local total = 0
for name, want in NEW do
	local d = load("World" .. name)
	check(name .. " có file", d ~= nil, "thiếu World" .. name)
	if d then
		local size = { d.hi[1] - d.lo[1], d.hi[2] - d.lo[2], d.hi[3] - d.lo[3] }
		for a, label in { "rộng", "cao", "sâu" } do
			if want[a] > 0 then
				check(`{name} {label} ~ {want[a]}`, math.abs(size[a] - want[a]) <= want[a] * 0.03 + 0.2, size[a])
			end
		end
		local zslack = LANDMARK[name] or if name == "DragonStatue" then 20 else 1.3 -- tượng rồng: gốc ở tâm bệ, đầu rồng nhô ra trước
		check(name .. " chân giữa ở gốc (y thấp nhất 0 hoặc rễ cắm sâu, x và z giữa hộp bao)", d.lo[2] < 0.2 and d.lo[2] > (if ROOTED[name] then -1.6 else -0.2) and math.abs(d.lo[1] + d.hi[1]) < (if name == "Lighthouse" then 5 else 1.2) and math.abs(d.lo[3] + d.hi[3]) < zslack, `{d.lo[2]} {d.lo[1] + d.hi[1]} {d.lo[3] + d.hi[3]}`)
		check(name .. " chỉ số tam giác hợp lệ, không tam giác suy biến", d.bad == 0 and d.degenerate == 0 and d.vertices <= 60000 and d.triangles <= 20000, `{d.bad} {d.degenerate}`)
		check(name .. " trong ngân sách (vật mốc <= 20000, lớn <= 12000, cây <= 1200)", d.triangles <= (if name == "PineTree" then 1200 elseif LANDMARK[name] then 20000 else 12000), d.triangles)
		total += d.bytes
	end
end
for _, name in FAR do
	local d = load("World" .. name .. "Far")
	check(name .. "Far có file, <= 500 tam giác", d ~= nil and d.triangles <= 500, d and d.triangles or "thiếu")
	local near = load("World" .. name)
	if d and near then
		for a = 1, 3 do
			check(`{name}Far cùng cỡ bao trục {a}`, math.abs((d.hi[a] - d.lo[a]) - (near.hi[a] - near.lo[a])) <= 0.5, "")
		end
		total += d.bytes
	end
end

print("Mesh cũ nâng cấp")
for name, old in OLD do
	local d = load("World" .. name)
	if d then
		local size = { d.hi[1] - d.lo[1], d.hi[2] - d.lo[2], d.hi[3] - d.lo[3] }
		for a = 1, 3 do
			check(`{name} giữ cỡ bao trục {a}`, math.abs(size[a] - old[a]) <= old[a] * 0.02 + 0.15, size[a])
		end
		check(name .. " không nhiều tam giác hơn bản gốc", d.triangles <= old[4], `{d.triangles} > {old[4]}`)
		check(name .. " chỉ số hợp lệ", d.bad == 0 and d.degenerate == 0, "")
	end
end

print("Cụm mesh gộp theo vùng")
do
	-- tên -> trần tam giác; mỗi cụm một MeshPart nên cạnh nào cũng phải dưới 2048 stud
	local CLUSTER = { VillageA = 12000, VillageB = 12000, VillageC = 12000, VillageMarket = 12000, VillageFar = 500, LiftNet = 5000, TerraceFar = 500, PaddyGreen = 3000, PaddyGold = 3000, FarA = 8000, FarB = 8000, FarC = 6000, FarD = 5000 }
	for k = 1, 8 do
		CLUSTER["Terrace" .. k] = 10000
	end
	for name, cap in CLUSTER do
		local d = load("World" .. name)
		check(name .. " hợp lệ, trong trần tam giác và cỡ MeshPart", d ~= nil and d.bad == 0 and d.degenerate == 0 and d.triangles <= cap and math.max(d.hi[1] - d.lo[1], d.hi[2] - d.lo[2], d.hi[3] - d.lo[3]) < 2048, d and `{d.triangles} tam giác` or "thiếu")
		total += if d then d.bytes else 0
	end
end

print("Mặt trống")
local drum = {}
for _, n in { "DrumStar", "DrumLac", "DrumDeer", "DrumBoat", "DrumGeo" } do
	local d = load("World" .. n)
	drum[n] = d
	check(n .. " hợp lệ, bán kính ngoài <= 60", d ~= nil and d.bad == 0 and d.degenerate == 0 and math.max(math.abs(d.lo[1]), math.abs(d.hi[1]), math.abs(d.lo[3]), math.abs(d.hi[3])) <= 61.4, "")
end
local sum = drum.DrumStar.triangles + 6 * (drum.DrumLac.triangles + drum.DrumDeer.triangles) + 8 * drum.DrumBoat.triangles + 12 * drum.DrumGeo.triangles
check("mặt trống ghép đủ <= 24000 tam giác", sum <= 24000, sum)

-- Hai mặt phẳng hướng lên chồng nhau trên cùng (x, z) mà cách nhau dưới 0,06 stud sẽ nhấp nháy (z-fighting): đếm trên lưới 0,5 stud
local function zfight(name: string): number
	local text = fs.readFile("src/shared/MeshData/" .. name .. ".luau")
	local block = text:sub(text:find("mesh={", 1, true) :: number)
	block = block:sub(1, (block:find("}", 1, true) :: number))
	local vertices, triangles = tonumber(block:match("vertices=(%d+)")) :: number, tonumber(block:match("triangles=(%d+)")) :: number
	local scale = tonumber(block:match("scale=([%d%.eE%-]+)")) :: number
	local pos, tri = stream(block, "pos"), stream(block, "tri")
	local function P(i: number): (number, number, number)
		local c = {}
		for a = 0, 2 do
			local k = i * 6 + a * 2 + 1
			local v = pos[k] + pos[k + 1] * 256
			c[a + 1] = (if v >= 32768 then v - 65536 else v) * scale
		end
		return c[1], c[2], c[3]
	end
	local H = 0.5
	local cells: { [number]: { number } } = {}
	for t = 0, triangles - 1 do
		local ia, ib, ic = tri[t * 6 + 1] + tri[t * 6 + 2] * 256, tri[t * 6 + 3] + tri[t * 6 + 4] * 256, tri[t * 6 + 5] + tri[t * 6 + 6] * 256
		local ax, ay, az = P(ia)
		local bx, by, bz = P(ib)
		local cx, cy, cz = P(ic)
		if math.abs(ay - by) < 0.003 and math.abs(by - cy) < 0.003 then
			local cross = (bz - az) * (cx - ax) - (bx - ax) * (cz - az) -- dấu y của pháp tuyến
			if cross > 0 then
				local x0, x1 = math.min(ax, bx, cx), math.max(ax, bx, cx)
				local z0, z1 = math.min(az, bz, cz), math.max(az, bz, cz)
				for gx = math.ceil(x0 / H), math.floor(x1 / H) do
					for gz = math.ceil(z0 / H), math.floor(z1 / H) do
						local x, z = gx * H + 0.013, gz * H + 0.007
						local d1 = (x - bx) * (az - bz) - (ax - bx) * (z - bz)
						local d2 = (x - cx) * (bz - cz) - (bx - cx) * (z - cz)
						local d3 = (x - ax) * (cz - az) - (cx - ax) * (z - az)
						if not ((d1 < 0 or d2 < 0 or d3 < 0) and (d1 > 0 or d2 > 0 or d3 > 0)) then
							local key = gx * 100003 + gz
							local list = cells[key] or {}
							cells[key] = list
							table.insert(list, ay)
						end
					end
				end
			end
		end
	end
	local bad = 0
	for _, list in cells do
		table.sort(list)
		for i = 2, #list do
			if list[i] - list[i - 1] < 0.045 then
				bad += 1
				break
			end
		end
	end
	return bad
end
for _, n in { "DrumStar", "DrumLac", "DrumDeer", "DrumBoat", "DrumGeo", "DrumMonument" } do
	local bad = zfight("World" .. n)
	check(n .. ": hai mặt phẳng chồng cách nhau < 0,045 stud (z-fighting) không quá 10 ô lưới 0,5", bad <= 10, bad) -- chỉ còn vài ô chạm mép của hai mảng nổi
end

print("Dung lượng")
local sizeNow = 0
for _, f in fs.readDir("src/shared/MeshData") do
	if f:sub(1, 5) == "World" then
		sizeNow += #fs.readFile("src/shared/MeshData/" .. f)
	end
end
check("tổng MeshData/World* <= 2,2 lần bản gốc (2.382.840 byte)", sizeNow <= 2.2 * 2382840, sizeNow)
print(string.format("\nKết quả: %d đạt, %d lỗi (tổng %d byte, mặt trống %d tam giác)", passed, failed, sizeNow, sum))
if failed > 0 then
	error("Có bài kiểm tra lỗi")
end
