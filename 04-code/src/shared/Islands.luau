--!strict
-- Islands: tách bản đồ thành các đảo xa nhau. WorldLayout và BambooLayout vẫn tính nguyên trong tọa độ gốc (nhiễu, cây, đá nướng sẵn khớp);
-- module này gán mỗi thứ cho một đảo rồi cộng độ dời một lần, cuối file. Đổi chỗ một đảo: sửa độ dời ở bảng LIST.
local Islands = {}

export type Island = {
	id: string,
	vi: string,
	en: string,
	ox: number, -- tâm trong tọa độ gốc
	oz: number,
	x: number, -- tâm mới
	z: number,
	r: number, -- bán kính: ngoài mức này là biển
	land: boolean, -- có đất liền (bản đồ cao độ); không thì chỉ có trụ đá, bè
	reach: number?, -- bán kính nhận vật khi hai đảo giành nhau (mặc định r)
	dock: boolean?, -- bến thuộc đảo khác (cuối cầu Nam của Sảnh): chỉ có đất
}
-- dx, dz: độ dời, phải là bội của 4 (ô Terrain) thì đá và cây nướng sẵn mới khớp nhau
local function isle(id: string, vi: string, en: string, ox: number, oz: number, dx: number, dz: number, r: number, land: boolean, reach: number?): Island
	assert(dx % 4 == 0 and dz % 4 == 0, id)
	return { id = id, vi = vi, en = en, ox = ox, oz = oz, x = ox + dx, z = oz + dz, r = r, land = land, reach = reach }
end
local ben = isle("BenNam", "Bến Nam", "South Landing", 0, 440, 0, 0, 90, true, 0.01)
ben.dock = true
Islands.LIST = {
	ben, -- đứng trước Sảnh vì nằm trong vòng của Sảnh
	isle("Sanh", "Sảnh Trống Đồng", "Bronze Drum Hall", 0, 0, 0, 0, 650, false, 520),
	isle("RungTre", "Rừng tre", "Bamboo Forest", 720, 950, 1180, 552, 450, true),
	isle("HoaLu", "Cố đô Hoa Lư", "Hoa Lu Ancient Capital", 0, 640, 0, 1460, 380, true),
	isle("LangHoa", "Làng Hoa", "Flower Village", 0, 1110, 900, 2232, 300, true),
	isle("RuongBacThang", "Ruộng bậc thang", "Rice Terraces", -660, 880, -1240, 720, 420, true),
	isle("ThapCham", "Tháp Chăm", "Cham Towers", 950, 590, 1952, -392, 340, true),
	isle("HaiDang", "Hải đăng Mũi Rồng", "Dragon Cape", -1050, 450, -1852, -152, 300, true),
	isle("DenThien", "Đền Núi Thiên", "Heaven Peak", 760, -700, 940, -1200, 380, true),
	isle("VinhRongHa", "Vịnh Rồng Hạ", "Dragon Descending Bay", -560, -60, -1040, -1440, 500, false),
} :: { Island }
Islands.Radius = 4000 -- bay ra quá thì bị gió đẩy về
local RIM = 100 -- vật (trụ đá, đá biển) nằm quá mép đảo chừng này thì bỏ, chừa biển trống giữa các đảo
local sqrt = math.sqrt

-- Đảo nhận một điểm trong tọa độ gốc
function Islands.of(x: number, z: number): Island
	local best, score = Islands.LIST[1], math.huge
	for _, i in Islands.LIST do
		local s = sqrt((x - i.ox) ^ 2 + (z - i.oz) ^ 2) / (i.reach or i.r)
		if s < score then
			best, score = i, s
		end
	end
	return best
end

-- Đảo đang đứng (tọa độ mới); nil giữa biển
function Islands.at(x: number, z: number, margin: number?): Island?
	for _, i in Islands.LIST do
		if (x - i.x) ^ 2 + (z - i.z) ^ 2 < (i.r + (margin or 0)) ^ 2 then
			return i
		end
	end
	return nil
end

-- Bản sao đã dời của một bảng dữ liệu: mọi bảng con có x, z (hoặc ax..bz) được cộng độ dời
function Islands.moved(value: any, i: Island): any
	if type(value) ~= "table" then
		return value
	end
	local dx, dz = i.x - i.ox, i.z - i.oz
	local copy = {}
	for k, v in value do
		copy[k] = Islands.moved(v, i)
	end
	for _, k in { "x", "ax", "bx" } do
		if type(copy[k]) == "number" then
			copy[k] += dx
		end
	end
	for _, k in { "z", "az", "bz" } do
		if type(copy[k]) == "number" then
			copy[k] += dz
		end
	end
	return copy
end
local function pair(p: { number }, i: Island): { number }
	return { p[1] + i.x - i.ox, p[2] + i.z - i.oz }
end

-- Phần đoạn thẳng a-b nằm trong vòng tròn; nil nếu ở ngoài
local function clip(a: { number }, b: { number }, cx: number, cz: number, r: number): ({ number }?, { number }?)
	local dx, dz, fx, fz = b[1] - a[1], b[2] - a[2], a[1] - cx, a[2] - cz
	local A, B, C = dx * dx + dz * dz, fx * dx + fz * dz, fx * fx + fz * fz - r * r
	local D = B * B - A * C
	if A < 1e-6 or D <= 0 then
		return nil, nil
	end
	local t0, t1 = math.max(0, (-B - sqrt(D)) / A), math.min(1, (-B + sqrt(D)) / A)
	if t1 - t0 < 1e-3 then
		return nil, nil
	end
	-- đầu đoạn không bị cắt thì giữ nguyên số, để các đường mòn vẫn gặp nhau đúng một điểm
	return if t0 == 0 then a else { a[1] + dx * t0, a[2] + dz * t0 }, if t1 == 1 then b else { a[1] + dx * t1, a[2] + dz * t1 }
end

-- Đất hạ dần thành bãi cát quanh đảo: 40 stud ngoài cùng thoai thoải, vào trong dốc dần rồi trả về đất gốc
local function shore(i: Island, x: number, z: number, g: number, sea: number, floor: number): number
	local dx, dz = x - i.ox, z - i.oz
	local s = i.r * (1 + 0.05 * math.noise(x * 0.006, z * 0.006, 4.7)) - sqrt(dx * dx + dz * dz)
	local cap = sea + (if s < 0 then s * 0.3 else s * 0.09 + math.max(0, s - 40) * 0.55 + math.max(0, s - 100) ^ 2 * 0.01)
	local h = math.clamp(0.5 + 0.5 * (cap - g) / 5, 0, 1) -- nối mượt, không gãy khúc
	return math.max(cap + (g - cap) * h - 5 * h * (1 - h), floor)
end

-- Chuyển WorldLayout (tọa độ gốc) sang bản đồ đảo. Bản gốc còn ở .Source cho BambooLayout và công cụ nướng.
function Islands.apply(source: any): any
	local world = table.clone(source)
	world.Source = source
	world.Islands = Islands.LIST
	world.Radius = Islands.Radius
	local of, moved = Islands.of, Islands.moved
	local SEA, FLOOR = source.SeaLevel, source.Floor
	local byId: { [string]: Island } = {}
	local own: { [Island]: { [any]: boolean } } = {} -- đồi, núi chỉ mọc ở đảo của nó; đồng bằng thì đảo nào phủ tới đều có
	for _, i in Islands.LIST do
		byId[i.id] = i
		own[i] = {}
		for _, c in source.Comps do
			own[i][c] = c.kind == "Plain" or of(c.x, c.z) == i
		end
		for _, p in source.Pads do
			own[i][p] = i.dock or of(p.x, p.z) == i
		end
	end

	-- Hàm: đổi về tọa độ gốc của đảo đang đứng, tính như cũ
	local function back(x: number, z: number, margin: number): (Island?, number, number)
		local i = Islands.at(x, z, margin)
		if i then
			return i, x - i.x + i.ox, z - i.z + i.oz
		end
		return nil, x, z
	end
	function world.landHeight(x: number, z: number): (number, any)
		local i, ox, oz = back(x, z, 80)
		if not i or not i.land then
			return FLOOR, nil
		end
		local g, owner = source.landHeight(ox, oz, own[i])
		return shore(i, ox, oz, g, SEA, FLOOR), owner
	end
	function world.landNear(x: number, z: number, r: number, level: number?): boolean
		for k = -1, 7 do
			local d = if k < 0 then 0 else r
			if (world.landHeight(x + math.cos(k * math.pi / 4) * d, z + math.sin(k * math.pi / 4) * d)) > (level or SEA - 8) then
				return true
			end
		end
		return false
	end
	function world.trailDistance(x: number, z: number): number
		local i, ox, oz = back(x, z, 0)
		return if i and i.land then source.trailDistance(ox, oz) else 1e9
	end
	function world.onTerraceSlope(x: number, z: number): number
		local i, ox, oz = back(x, z, 0)
		return if i and i.id == "RuongBacThang" then source.onTerraceSlope(ox, oz) else 0
	end
	-- Vị trí gốc viết tay ở nơi khác (cây đa, cánh đồng): đổi sang bản đồ mới
	function world.move(x: number, z: number): (number, number)
		local i = of(x, z)
		return x + i.x - i.ox, z + i.z - i.oz
	end

	-- Chỗ cây bám đá nướng sẵn ({ x, y, z, ... }, CliffSpots): đi theo đúng trụ đá của nó, trụ bị bỏ thì bỏ
	function world.spots(list: { { number } }): { { number } }
		local out = {}
		for _, c in list do
			local best, near = nil, math.huge
			for _, group in { world.Islets, world.LandKarsts } do
				for _, v in group do
					local src = v.src or v
					if v.kind ~= "Land" and math.abs(c[1] - src.x) <= src.reach and math.abs(c[3] - src.z) <= src.reach then
						local d = ((c[1] - src.x) ^ 2 + (c[3] - src.z) ^ 2) / src.reach ^ 2
						if d < near then
							best, near = v, d
						end
					end
				end
			end
			if best then
				local src = best.src or best
				local m = table.clone(c)
				m[1], m[3] = c[1] + best.x - src.x, c[3] + best.z - src.z
				table.insert(out, m)
			end
		end
		return out
	end

	-- Danh sách: mỗi phần tử về đảo của nó (vòng bay Rings nằm trọn quanh Sảnh nên không dời)
	for _, key in { "Comps", "Regions", "Viewpoints", "Waterfalls", "Junks", "Sampans", "Places", "Forests", "Meadows", "Lakes", "Fields" } do
		world[key] = {}
		for k, v in source[key] do
			world[key][k] = moved(v, of(v.x, v.z))
		end
	end
	world.Structures = {}
	for k, s in source.Structures do
		local i = if s.on == "bridge" or s.region == "Plaza" or s.region == "CauNam" then byId.Sanh elseif s.region == "LangChai" then byId.VinhRongHa else of(s.x, s.z)
		local m = moved(s, i)
		if m.on == "land" then
			m.y = (world.landHeight(m.x, m.z))
		end
		world.Structures[k] = m
	end
	for k, p in world.Places do -- bờ đảo thấp hơn đất gốc: chỗ đứng hạ theo
		local g, before = (world.landHeight(p.x, p.z)), (source.landHeight(source.Places[k].x, source.Places[k].z))
		if g > SEA and g < before then
			p.y = math.max(g + 4, p.y - (before - g))
		end
	end
	-- Chỗ đặt chân khi tới một đảo (dịch chuyển, được vớt từ biển): { x, z } gốc, nhìn về { x, z } gốc. yaw là góc của hướng (sin, cos), như BambooLayout.Gates
	world.Arrivals = {}
	local landing: { [string]: { number } } = {
		HoaLu = { 0, 455, 0, 640 },
		LangHoa = { -10, 1060, -60, 1185 },
		RuongBacThang = { -420, 850, -500, 880 },
		ThapCham = { 950, 658, 950, 574 },
		HaiDang = { -1058, 456, -1100, 418 },
		DenThien = { 760, -664, 760, -700 },
		VinhRongHa = { -560, 330, -480, 240 }, -- giữa bè chợ nổi
	}
	for id, p in landing do
		local i = byId[id]
		local x, z = p[1] + i.x - i.ox, p[2] + i.z - i.oz
		world.Arrivals[id] = { x = x, y = if i.land then (world.landHeight(x, z)) + source.TerrainBias else SEA + 2, z = z, yaw = math.atan2(p[3] - p[1], p[4] - p[2]) }
	end
	-- Rơi xuống biển giữa đường: đảo gần nhất. nil = Sảnh hoặc Rừng tre, nơi gọi tự biết chỗ (sân, cổng Bìa Rừng)
	function world.refuge(x: number, z: number): (string, any)
		local best, score = byId.Sanh, math.huge
		for _, i in Islands.LIST do
			local s = sqrt((x - i.x) ^ 2 + (z - i.z) ^ 2) - i.r
			if not i.dock and s < score then
				best, score = i, s
			end
		end
		return best.id, world.Arrivals[best.id]
	end
	world.islandAt = Islands.at

	local terrace, bay, bamboo = byId.RuongBacThang, byId.VinhRongHa, byId.RungTre
	world.City, world.Village2 = moved(source.City, byId.HoaLu), moved(source.Village2, byId.LangHoa)
	world.TerraceTop, world.TerraceSlope, world.TerracePieces = moved(source.TerraceTop, terrace), moved(source.TerraceSlope, terrace), moved(source.TerracePieces, terrace)
	world.Village, world.RaftHouses, world.Market, world.LiftNet = moved(source.Village, bay), moved(source.RaftHouses, bay), moved(source.Market, bay), moved(source.LiftNet, bay)
	world.RaftWalks = {}
	for k, w in source.RaftWalks do
		local a, b = pair({ w[1], w[2] }, bay), pair({ w[3], w[4] }, bay)
		world.RaftWalks[k] = { a[1], a[2], b[1], b[2] }
	end
	-- Chuỗi điểm dạng { x, z }
	local function lines(list: { any }, i: Island): { any }
		local out = {}
		for k, line in list do
			out[k] = {}
			for n, p in line do
				out[k][n] = pair(p, i)
			end
		end
		return out
	end
	world.Bamboo = moved(source.Bamboo, bamboo)
	world.Bamboo.brooks = lines(source.Bamboo.brooks, bamboo)
	world.Streams = lines(source.Streams, byId.LangHoa)
	world.Tunnels = {}
	for k, t in source.Tunnels do
		world.Tunnels[k] = moved(t, of((t.ax + t.bx) / 2, (t.az + t.bz) / 2))
	end
	-- Đường mòn: cắt theo bờ từng đảo; đoạn vượt biển bỏ, mẩu cụt ngắn còn dính ở mép đảo khác cũng bỏ
	world.Trails = {}
	local STUB = 150
	for _, i in Islands.LIST do
		if i.land then
			for _, t in source.Trails do
				local run: any = nil
				local pieces: { any } = {}
				for n = 1, #t.pts - 1 do
					local a, b = clip(t.pts[n], t.pts[n + 1], i.ox, i.oz, i.r - 30)
					if a and b then
						local p = pair(a, i)
						local last = run and run[#run]
						if not (last and math.abs(last[1] - p[1]) + math.abs(last[2] - p[2]) < 0.01) then
							run = { p }
							table.insert(pieces, { id = t.id, width = t.width, steep = t.steep, pts = run, cut = false, goal = false, length = 0 })
						end
						table.insert(run, pair(b, i))
						local piece = pieces[#pieces]
						piece.cut = piece.cut or a ~= t.pts[n] or b ~= t.pts[n + 1]
						piece.goal = piece.goal or a == t.pts[1] or b == t.pts[#t.pts] -- có đầu mút thật (nhà, rừng già...)
						piece.length += sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
					end
				end
				for _, piece in pieces do
					if i.dock or not piece.cut or piece.length > (if piece.goal then 30 else STUB) then
						table.insert(world.Trails, piece)
					end
				end
			end
		end
	end

	-- Trụ đá: theo đảo của nó, nằm ngoài khơi quá xa thì bỏ. src là bản gốc: KarstShape tính hình theo chỗ gốc nên dáng đá không đổi.
	local function kept(v: any): Island?
		local i = of(v.x, v.z)
		return if (v.x - i.ox) ^ 2 + (v.z - i.oz) ^ 2 < (i.r + RIM) ^ 2 then i else nil
	end
	local function carry(v: any, i: Island): any
		local m = table.clone(v) -- cột đá ghi tương đối theo tâm nên giữ nguyên
		m.x, m.z, m.src = v.x + i.x - i.ox, v.z + i.z - i.oz, v
		return m
	end
	world.LandKarsts = {}
	for _, k in source.LandKarsts do
		table.insert(world.LandKarsts, carry(k, of(k.x, k.z)))
	end
	world.Islets = {}
	for _, v in source.Islets do
		if v.kind == "Land" then
			-- ô đất: mỗi đảo chạm vào ô thì có một bản
			for _, i in Islands.LIST do
				local dx, dz = math.max(math.abs(v.x - i.ox) - v.reach, 0), math.max(math.abs(v.z - i.oz) - v.reach, 0)
				if i.land and dx * dx + dz * dz < (i.r * 1.05 + 30) ^ 2 then
					local m = carry(v, i)
					m.name = i.id .. v.name
					local karsts = {}
					for _, k in world.LandKarsts do
						if math.abs(k.x - m.x) < k.reach + m.reach and math.abs(k.z - m.z) < k.reach + m.reach then
							table.insert(karsts, k)
						end
					end
					m.karsts = if #karsts > 0 then karsts else nil
					table.insert(world.Islets, m)
				end
			end
		elseif v.kind == "Massif" then
			table.insert(world.Islets, v)
		else
			local i = kept(v)
			if i then
				table.insert(world.Islets, carry(v, i))
			end
		end
	end
	world.Stacks = {}
	for _, s in source.Stacks do
		local i = kept(s)
		if i then
			table.insert(world.Stacks, moved(s, i))
		end
	end
	return world
end

return Islands
