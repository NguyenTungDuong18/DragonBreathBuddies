-- lune run art/vfx/test.luau : kiểm tra biên đạo: không số hỏng, đủ mesh, ma trận xoay chuẩn, không giật hình, không mảnh nào đứng im
local Choreo = require("../../src/client/Vfx/Choreo")
local META = require("../../src/shared/MeshData/VfxMeta") :: any
local vec = function(x, y, z) return { x = x, y = y, z = z } end
local FPS = 60
local worstJump: { [string]: { any } }, pops: { [string]: { any } } = {}, {}

local function run(quality, label, last, fn, calm)
	local known = {}
	for _, name in Choreo.meshes(quality) do assert(META[name], name); known[name] = true end
	local parts, tris, trisAt, steady, bones, cost, calls = 0, 0, 0, 0, 0, 0, 0
	local meshOf, before, older = {}, {}, {}
	local stats: { [string]: { any } } = {}
	local function note(kind, p, t, x, y, z, size)
		local list = p.points
		table.insert(list, x); table.insert(list, y); table.insert(list, z)
	end
	for f = 0, last * FPS do
		local t = f / FPS
		local n, k, nb, now = 0, 0, 0, {}
		local function common(slot, mesh, tr, r, g, b)
			for _, v in { tr, r, g, b } do assert(v == v and v >= 0 and v <= 1.01, mesh .. " màu hỏng " .. t) end
			assert(known[mesh], quality .. " thiếu " .. mesh); assert(not now[slot], "trùng khe " .. slot)
			assert(meshOf[slot] == nil or meshOf[slot] == mesh, "khe đổi mesh " .. slot); meshOf[slot] = mesh
			n += 1; k += META[mesh].tris
		end
		local function put(slot, mesh, mode, x, y, z, a, b, c, sx, sy, sz, tr, r, g, bl)
			common(slot, mesh, tr, r, g, bl)
			for _, v in { x, y, z, a, b, c, sx, sy, sz } do assert(v == v and math.abs(v) < 1e4, mesh .. " số hỏng " .. t) end
			assert(sx > 0 and sy > 0 and sz > 0, mesh .. " cỡ âm tại t=" .. t)
			local s = META[mesh].size
			now[slot] = { pts = { x, y, z, x + sx * s[1] / 2 * math.cos(c), y + sy * s[2] / 2, z + sz * s[3] / 2 }, big = math.max(sx * s[1], sy * s[2], sz * s[3]) * (1 - tr), mesh = mesh, sig = a + b + c }
		end
		local function skin(slot, mesh, x, y, z, size, tr, r, g, b, count)
			common(slot, mesh, tr, r, g, b)
			local rest = META[mesh].rest
			assert(rest and #rest == count * 3, mesh .. " sai số xương " .. count)
			assert(size > 0 and size < 10, mesh .. " cỡ " .. size)
			nb += count
			local pts = table.create(count * 3)
			local low, high = math.huge, -math.huge
			local cx, cy, cz = 0, 0, 0
			for i = 0, count - 1 do
				local B, o = Choreo.bones, i * 12
				for j = 1, 12 do assert(B[o + j] == B[o + j] and math.abs(B[o + j]) < 2000, mesh .. " xương hỏng b" .. (i + 1) .. " t=" .. t) end
				local u = { B[o + 4], B[o + 7], B[o + 10] }; local v = { B[o + 5], B[o + 8], B[o + 11] }; local w = { B[o + 6], B[o + 9], B[o + 12] }
				local dot = function(p, q) return p[1] * q[1] + p[2] * q[2] + p[3] * q[3] end
				local det = u[1] * (v[2] * w[3] - v[3] * w[2]) - v[1] * (u[2] * w[3] - u[3] * w[2]) + w[1] * (u[2] * v[3] - u[3] * v[2])
				assert(math.abs(dot(u, u) - 1) < 1e-3 and math.abs(dot(v, v) - 1) < 1e-3 and math.abs(dot(u, v)) < 1e-3 and math.abs(det - 1) < 2e-3, `{mesh} b{i + 1} ma trận méo t={t} det={det}`)
				table.insert(pts, B[o + 1]); table.insert(pts, B[o + 2]); table.insert(pts, B[o + 3])
				cx += B[o + 1] / count; cy += B[o + 2] / count; cz += B[o + 3] / count
			end
			local reach = 0
			for i = 1, #pts, 3 do reach = math.max(reach, math.sqrt((pts[i] - cx) ^ 2 + (pts[i + 1] - cy) ^ 2 + (pts[i + 2] - cz) ^ 2)) end
			local thick = if rest and mesh:find("Swoosh") then math.sqrt((pts[1] - pts[4]) ^ 2 + (pts[2] - pts[5]) ^ 2 + (pts[3] - pts[6]) ^ 2) * 1.0 else size * 1.5
			now[slot] = { pts = pts, big = math.min(reach, thick), mesh = mesh, sig = 0 }
		end
		local c0 = os.clock()
		fn(t, function() end, function() end)
		cost += os.clock() - c0
		calls += 1
		fn(t, put, skin)
		for slot, p in now do
			local q, o = before[slot], older[slot]
			if q then
				local move, jerk = 0, 0
				for i = 1, #p.pts, 3 do
					local d = math.sqrt((p.pts[i] - q.pts[i]) ^ 2 + (p.pts[i + 1] - q.pts[i + 1]) ^ 2 + (p.pts[i + 2] - q.pts[i + 2]) ^ 2)
					move += d / (#p.pts / 3)
					if o then
						jerk = math.max(jerk, math.sqrt((p.pts[i] - 2 * q.pts[i] + o.pts[i]) ^ 2 + (p.pts[i + 1] - 2 * q.pts[i + 1] + o.pts[i + 1]) ^ 2 + (p.pts[i + 2] - 2 * q.pts[i + 2] + o.pts[i + 2]) ^ 2))
					end
				end
				if move > 8 and p.mesh ~= "VfxDragon" then -- khe được dùng lại cho mảnh mới: kiểm tra như một lần tắt + hiện
					for _, e in { { q.big, "tắt" }, { p.big, "sinh" } } do
						local w = pops[p.mesh .. "*"]
						if not w or e[1] > w[1] then pops[p.mesh .. "*"] = { e[1], e[2], label, t, slot } end
					end
					now[slot].fresh = true
					continue
				end
				if q.fresh then o = nil; jerk = 0 end
				move += math.abs(p.sig - q.sig)
				local key = p.mesh
				local s = stats[key] or { n = 0, sum = 0, low = math.huge, high = 0, still = 0 }
				stats[key] = s
				s.n += 1; s.sum += move; s.low = math.min(s.low, move); s.high = math.max(s.high, move)
				if move < 0.004 and p.big > 0.5 then s.still += 1 end
				if o and p.big > 1 then
					local w = worstJump[key]
					if not w or jerk > w[1] then worstJump[key] = { jerk, quality, label, t, slot, p.big } end
				end
			end
			if not q and t > 0 and p.big > 0.6 then
				local w = pops[p.mesh]
				if not w or p.big > w[1] then pops[p.mesh] = { p.big, "hiện", label, t, slot } end
			end
		end
		for slot, q in before do
			if not now[slot] and q.big > 0.6 then
				local w = pops[q.mesh]
				if not w or q.big > w[1] then pops[q.mesh] = { q.big, "tắt", label, t, slot } end
			end
		end
		older, before = before, now
		parts = math.max(parts, n); bones = math.max(bones, nb)
		if k > tris then tris, trisAt = k, t end
		if t > 1 and t < 2.4 then steady = math.max(steady, k) end
	end
	print(string.format("%-6s %-8s mảnh %3d | xương %3d | tam giác %5d (%.2fs), giữa %5d | %.3f ms/khung (chưa native, chưa ghi Transform)", quality, label, parts, bones, tris, trisAt, steady, cost / calls * 1000))
	if quality == "High" then
		local names = {}
		for name in stats do table.insert(names, name) end
		table.sort(names)
		for _, name in names do
			local s = stats[name]
			print(string.format("    %-14s tốc độ TB %6.1f stud/s, thấp nhất %6.2f, cao nhất %7.1f, khung đứng im %d/%d", name, s.sum / s.n * FPS, s.low * FPS, s.high * FPS, s.still, s.n))
		end
	end
end

for _, quality in { "High", "Medium", "Light" } do
	for _, reduced in { false, true } do
		if reduced or quality ~= "x" then
			run(quality, if reduced then "giảm" else "lốc", if quality == "Light" then 3.1 else 4, function(t, put, skin)
				Choreo.tornado(t, { quality = quality, reduced = reduced, from = { vec(-19, 5, 17), vec(20, 5, 15) }, view = 1, seed = 2 }, put, skin)
			end)
		end
	end
	for _, element in { "Fire", "Wind", "Ice", "Storm" } do
		local made = {}
		run(quality, element, 3, function(t, put, skin)
			local key = put
			-- mỗi lần gọi (đo giờ / kiểm tra) dùng một dòng hơi riêng
			made.a = made.a or Choreo.newBreath({ element = element, quality = quality, reduced = false, seed = 3, stop = 2 })
			made.b = made.b or Choreo.newBreath({ element = element, quality = quality, reduced = false, seed = 3, stop = 2 })
			made.turn = not made.turn
			local breath = if made.turn then made.a else made.b
			local alive = breath.step(t, vec(2 * math.sin(4 * t), 4, 0), vec(3 + 4 * math.sin(3 * t), 5, -24), put, skin)
			assert(alive or t > 2, "tắt sớm"); assert(not alive or t < 3, "không tắt")
		end)
	end
end
-- nhiều hạt giống: không lần tung nào hỏng số
for seed = 0, 59, 1.7 do
	for t = 0, 4, 0.05 do
		Choreo.tornado(t, { quality = "High", reduced = false, from = { vec(-9, 3, 1), vec(0, 0, 0) }, view = seed, seed = seed }, function() end, function(_, mesh, _, _, _, _, _, _, _, _, n)
			for i = 1, n * 12 do assert(Choreo.bones[i] == Choreo.bones[i], mesh .. " NaN") end
		end)
	end
end
print("-- gia tốc lớn nhất giữa 2 khung liền nhau (stud/khung²), chỉ mảnh đang to rõ")
local rows = {}
for name, w in worstJump do table.insert(rows, string.format("    %6.2f  %-13s %s %s t=%.2f %s", w[1], name, w[2], w[3], w[4], w[5])) end
table.sort(rows, function(a, b) return a > b end)
print(table.concat(rows, "\n"))
print("-- mảnh hiện/tắt khi còn to (stud)")
for name, w in pops do print(string.format("    %5.2f %-13s %s %s t=%.2f %s", w[1], name, w[2], w[3], w[4], w[5])) end
