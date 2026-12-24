-- Kiểm tra đội LOÀI: tools/lune run tests/species.luau (chạy ở thư mục gốc dự án)
-- Đổi màu 20 loài, phụ kiện, trứng, trạng thái Hatch. Chạy code thật với Instance giả (art/species/sim.luau).
local roblox = require("@lune/roblox")
local sim = require("../art/species/sim")
local fails, passed = 0, 0
local function check(name: string, ok: boolean, note: any?)
	if ok then passed += 1 else fails += 1 print("HỎNG  " .. name .. (if note ~= nil then "  (" .. tostring(note) .. ")" else "")) end
end
local Palettes = sim.load("client/Species/Palettes")
local Recolor = sim.load("client/Species/Recolor")
local Look = sim.load("client/Species/SpeciesLook")
local function lab(hex: string) local c = Recolor.hex(hex) return Recolor.toLab(c[1], c[2], c[3]) end
local function gap(a, b) return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2 + (a[3] - b[3]) ^ 2) end

-- màu thật trong mesh, đọc thẳng từ MeshData
local ALPHA = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local VALUE = {} for i = 1, 64 do VALUE[string.byte(ALPHA, i)] = i - 1 end
local function colorsOf(text: string): { [string]: number }
	local out, bytes, n = {}, {}, 0
	for i = 1, #text - 3, 4 do
		local a, b, c, d = string.byte(text, i, i + 3)
		local v = VALUE[a] * 262144 + VALUE[b] * 4096 + (VALUE[c] or 0) * 64 + (VALUE[d] or 0)
		bytes[n + 1], bytes[n + 2], bytes[n + 3] = v // 65536, v // 256 % 256, v % 256
		n += 3
	end
	for i = 1, n - 3, 4 do local h = string.format("%02x%02x%02x", bytes[i], bytes[i + 1], bytes[i + 2]) out[h] = (out[h] or 0) + 1 end
	return out
end

local count = 0 for _ in Palettes.SPECIES do count += 1 end
check("đủ 16 loài có màu riêng (4 loài Thường giữ màu gốc)", count == 16, count)
for _, stage in { "Baby", "Youth", "Adult" } do
	for _, element in Palettes.ELEMENTS do
		local data = sim.dataOf("Dragon" .. stage .. element)
		if not data then print("bỏ qua: chưa có mesh", stage, element) continue end
		check(`{element}Common giữ màu gốc`, Look.of(element .. "Common", stage) == nil)
		local body, ink = colorsOf(data.mesh.col), colorsOf(data.outline.col)
		for _, rarity in Palettes.RARITIES do
			if rarity == "Common" then continue end
			local id = element .. rarity
			local look = Look.of(id, stage)
			check(`{id} {stage}: có look, key riêng`, look ~= nil and string.find(look.key, id) ~= nil)
			check(`{id} {stage}: dùng lại look`, look == Look.of(id, stage))
			local bad, same, total, darkest = 0, 0, 0, 1
			for h, n in body do
				local c = look.recolor(roblox.Color3.fromHex(h))
				if c.R ~= c.R or c.R < 0 or c.R > 1 or c.G < 0 or c.G > 1 or c.B < 0 or c.B > 1 then bad += 1 end
				total += n
				local out = c:ToHex()
				if out == h then same += n end
			end
			check(`{id} {stage}: màu hợp lệ`, bad == 0, bad)
			check(`{id} {stage}: ít nhất 60% bề mặt đã đổi màu`, same / total < 0.4, math.floor(same / total * 100))
			for h in ink do local l = Recolor.toLab(look.recolor(roblox.Color3.fromHex(h)).R, look.recolor(roblox.Color3.fromHex(h)).G, look.recolor(roblox.Color3.fromHex(h)).B)[1] darkest = l check(`{id} {stage}: viền vẫn tối`, l < 0.40, l) end
			local white = look.recolor(roblox.Color3.new(1, 1, 1))
			check(`{id} {stage}: răng và lòng trắng vẫn trắng`, white.R + white.G + white.B > 2.7, white)
		end
	end
end
-- hai loài cùng hệ phải khác nhau rõ; thân tách khỏi viền
for _, element in Palettes.ELEMENTS do
	local list = { { "Common", Palettes.SOURCE[element] } }
	for _, r in Palettes.RARITIES do if r ~= "Common" then list[#list + 1] = { r, Palettes.SPECIES[element .. r] } end end
	for i = 1, #list do
		local a = list[i][2]
		check(`{element}{list[i][1]}: thân khác viền`, gap(lab(string.sub(a.body, 8, 13)), lab(a.ink)) > 0.10)
		local iris = string.split(a.iris, " ")
		check(`{element}{list[i][1]}: tròng mắt sáng dần, đọc được`, lab(iris[4])[1] - lab(iris[1])[1] > 0.4)
		for j = i + 1, #list do
			local b = list[j][2]
			local d = gap(lab(string.sub(a.body, 8, 13)), lab(string.sub(b.body, 8, 13))) + 0.7 * gap(lab(string.sub(a.mane[2], 8, 13)), lab(string.sub(b.mane[2], 8, 13)))
			check(`{element}: {list[i][1]} khác {list[j][1]}`, d > 0.12, d)
		end
	end
end
-- phụ kiện: mọi loài, mọi giai đoạn, mọi trạng thái; không NaN, không sinh Instance mỗi khung, dọn sạch khi hủy
local STATES = { Baby = { "Idle", "Run", "Breath", "Happy", "Sleep", "Hatch" }, Youth = { "Idle", "Run", "Fly", "FlyFast", "Sleep", "Roar" }, Adult = { "Idle", "Run", "Fly", "FlyFast", "Sleep", "Roar", "Bow" } }
local PATH = { Baby = "client/DragonAnimator", Youth = "client/YouthAnimator", Adult = "client/AdultAnimator" }
local expect = { Common = 0, Rare = 2, Epic = 3, Legendary = 6 }
for _, stage in { "Baby", "Youth", "Adult" } do
	local cost, frames = 0, 0
	for _, element in Palettes.ELEMENTS do
		for _, rarity in Palettes.RARITIES do
			local id = element .. rarity
			local ok, err = pcall(function()
				local root = sim.inst("Folder")
				local dragon = sim.load(PATH[stage]).new(element, root, "High", Look.of(id, stage))
				local dress = Look.dress(dragon, id, stage)
				local folder = dragon.model:FindFirstChild("Ornaments")
				local n = if folder then #folder:GetChildren() else 0
				check(`{id} {stage}: số phụ kiện`, if expect[rarity] then n == expect[rarity] else n >= 8, n)
				local cf = roblox.CFrame.new(0, 0, 0)
				dragon:SetTarget(cf) dragon:Update(1 / 60) dress:Update(1 / 60)
				local before = sim.count()
				for _, state in STATES[stage] do
					dragon:SetState(state)
					for i = 1, 40 do
						if state ~= "Idle" and state ~= "Sleep" then cf = cf * roblox.CFrame.Angles(0, 0.02, 0) * roblox.CFrame.new(0, 0, -0.5) dragon:SetTarget(cf) end
						dragon:Update(1 / 60)
						local t = os.clock() dress:Update(1 / 60) cost += os.clock() - t frames += 1
						if folder then for _, part in folder:GetChildren() do local d = (part.CFrame.Position - cf.Position).Magnitude assert(d < 45, `{part.Name} văng xa {d} ở {state}`) end end
					end
				end
				check(`{id} {stage}: không tạo Instance mỗi khung`, sim.count() == before, sim.count() - before)
				dress:Destroy() dress:Update(1 / 60)
				check(`{id} {stage}: hủy sạch`, dragon.model:FindFirstChild("Ornaments") == nil)
			end)
			check(`{id} {stage}: mặc đồ chạy được`, ok, err)
		end
	end
	print(string.format("phụ kiện %s: %.0f micro giây mỗi rồng mỗi khung (trung bình 20 loài, lune)", stage, cost / frames * 1e6))
end
check("rồng lạ không làm hỏng", pcall(function() Look.dress({ model = nil }, "FireRare", "Baby"):Update(0.1) Look.dress({}, nil, "Baby"):Update(0.1) Look.dress({}, "LoaiLa", "Baby"):Update(0.1) end))
-- rồng bé: Hatch, GetAnchor, GetSpine
do
	local d = sim.load(PATH.Baby).new("Fire", sim.inst("Folder"), "High")
	d:SetTarget(roblox.CFrame.new()) d:SetState("Hatch")
	d:Update(0.05) local low = d:GetAnchor("HeadTop").Position.Y
	check("Hatch: lúc đầu nhắm mắt", d.lid > 0.9, d.lid)
	for _ = 1, 100 do d:Update(1 / 60) end
	check("Hatch: ngóc đầu dậy", d:GetAnchor("HeadTop").Position.Y > low + 0.8)
	for _ = 1, 300 do d:Update(1 / 60) end
	check("Hatch: cuối cùng đứng trên đất", math.abs(d:GetAnchor("PawFL").Position.Y) < 0.15, d:GetAnchor("PawFL").Position)
	for _, n in { "Head", "HeadTop", "Muzzle", "Neck", "Chest", "Back", "Hip", "TailMid", "TailTip", "PawFL", "PawFR", "PawBL", "PawBR", "EyeL", "EyeR" } do check("GetAnchor " .. n, d:GetAnchor(n).X == d:GetAnchor(n).X) end
	local a, b = d:GetSpine(0), d:GetSpine(1)
	check("GetSpine từ đầu tới đuôi", a.Position.Z < -0.5 and b.Position.Z > 1.2 and a.LookVector.Z < 0)
end
-- trứng
for _, element in Palettes.ELEMENTS do
	local ok, err = pcall(function()
		local egg = sim.load("client/Species/EggView").new(element, "Mythic", sim.inst("Folder"), "High")
		egg:SetPose(roblox.CFrame.new(5, 1, 5))
		local before = sim.count()
		for step = 1, 3 do egg:SetCrack(step) egg:Glow(roblox.Color3.new(1, 0, 0), step / 3) for _ = 1, 60 do egg:Update(1 / 60) end end
		check(`trứng {element}: nứt đủ ba nấc`, egg.cracks[3].Transparency < 0.05)
		check(`trứng {element}: chưa mở thì vỏ còn liền`, egg.shards[2].bone.Transform.Position.Magnitude < 0.2)
		egg:Open() for _ = 1, 150 do egg:Update(1 / 60) end
		check(`trứng {element}: vỏ bung rồi mờ hẳn`, egg.shell.Transparency > 0.98 and egg.cracks[1].Transparency > 0.98)
		check(`trứng {element}: ổ ở lại`, egg.nest.Transparency == 0)
		check(`trứng {element}: không tạo Instance mỗi khung`, sim.count() == before)
		egg:Destroy()
	end)
	check(`trứng {element} chạy được`, ok, err)
end
-- Lỗi 24/12: lõi sáng nằm trên đầu quả trứng. Nguyên nhân: mesh không xương (lõi, ổ, vành, vết nứt) vẽ đỉnh đúng tọa độ gốc
-- quanh CFrame, còn MeshLoader đặt PivotOffset = -tâm hộp bao nên PivotTo đẩy chúng lệch đúng bằng tâm đó. Giả lập y như thật.
do
	local function worldBox(part, data, key)
		local low, high = sim.rawBox(key == "mesh" and data.mesh or data[key])
		-- Quy luật đo ở Studio: có xương thì xương Root trừ tâm nên vẽ quanh CFrame * PivotOffset; không xương thì engine vẽ đỉnh thô quanh
		-- CFrame, và MeshLoader thật đã trừ vertexShift (tâm hộp bao) khỏi mọi đỉnh lúc dựng
		local skinned = key == "mesh"
		local shift = rawget(part, "_shift") or roblox.Vector3.zero
		low, high = low - shift, high - shift
		local cf = if skinned then part.CFrame * part.PivotOffset else part.CFrame
		local lo, hi = roblox.Vector3.new(math.huge, math.huge, math.huge), roblox.Vector3.new(-math.huge, -math.huge, -math.huge)
		for _, x in { low.X, high.X } do for _, y in { low.Y, high.Y } do for _, z in { low.Z, high.Z } do
			local p = cf * roblox.Vector3.new(x, y, z)
			lo, hi = lo:Min(p), hi:Max(p)
		end end end
		return lo, hi
	end
	local function inside(a0, a1, b0, b1, slack)
		return a0.X >= b0.X - slack and a0.Y >= b0.Y - slack and a0.Z >= b0.Z - slack and a1.X <= b1.X + slack and a1.Y <= b1.Y + slack and a1.Z <= b1.Z + slack
	end
	sim.faithfulPivot = true
	local View = sim.load("client/Species/EggView")
	local pose = roblox.CFrame.new(5, 1, 5)
	for _, element in Palettes.ELEMENTS do
		local data = sim.dataOf("Egg" .. element)
		local egg = View.new(element, "Legendary", sim.inst("Folder"), "High")
		egg:SetPose(pose)
		local bad = {}
		local function look(label)
			for _ = 1, 40 do egg:Update(1 / 60) end
			local s0, s1 = worldBox(egg.shell, data, "mesh")
			local c0, c1 = worldBox(egg.core, data, "core")
			if not inside(c0, c1, s0, s1, 0.15) then table.insert(bad, `lõi lệch ở {label}: lõi {c0} {c1} vỏ {s0} {s1}`) end
			for i, key in { "crack1", "crack2", "crack3" } do
				local k0, k1 = worldBox(egg.cracks[i], data, key)
				if not inside(k0, k1, s0, s1, 0.3) then table.insert(bad, `vết nứt {i} lệch ở {label}: {k0} {k1}`) end
			end
			local n0, n1 = worldBox(egg.nest, data, "nest")
			if math.abs(n0.Y - 1) > 0.05 or math.abs((n0.X + n1.X) / 2 - 5) > 0.1 then table.insert(bad, `ổ lệch ở {label}: {n0} {n1}`) end
		end
		look("nấc 0")
		for step = 1, 3 do egg:SetCrack(step) look(`nấc {step}`) end
		egg:Open(true) look("vừa mở")
		check(`trứng {element}: lõi, vết nứt, ổ nằm trọn trong vỏ ở mọi nấc`, #bad == 0, bad[1])
		-- rồng con hiện trong lòng ổ, không phải trên đỉnh trứng
		local b, n0, n1 = View.BABY_POINT, worldBox(egg.nest, data, "nest")
		local _, n1b = worldBox(egg.nest, data, "nest")
		local at = pose * b
		check(`trứng {element}: điểm hiện của rồng con nằm trong lòng ổ`, math.sqrt(b.X ^ 2 + b.Z ^ 2) < View.NEST_RADIUS and b.Y >= 0 and b.Y <= View.NEST_HEIGHT
			and at.Y >= n0.Y and at.Y <= n1b.Y and at.X > n0.X and at.X < n1b.X and at.Z > n0.Z and at.Z < n1b.Z, tostring(at))
		-- MeshLoader: sau PivotTo(cf), gốc (0,0,0) của model phải nằm đúng cf, kể cả khi phóng Size (Scenery.stamp: PivotOffset = -tâm * tỉ lệ)
		for key, part in { nest = egg.nest, core = egg.core } do
			local low, high = sim.rawBox(data[key])
			local center = (low + high) / 2
			local shift = rawget(part, "_shift")
			for _, scale in { 1, 2.5 } do
				part.PivotOffset = roblox.CFrame.new(-center * scale)
				local cf = roblox.CFrame.new(10, 20, 30) * roblox.CFrame.Angles(0, 1, 0)
				part:PivotTo(cf)
				local origin = part.CFrame * ((roblox.Vector3.zero - shift) * scale)
				check(`MeshLoader {element} {key} x{scale}: gốc model nằm đúng cf sau PivotTo`, (origin - cf.Position).Magnitude < 1e-3, tostring(origin - cf.Position))
			end
		end
		egg:Destroy()
	end
	sim.faithfulPivot = false
end
do -- cảnh nở trứng giấu độ hiếm và chỉ đưa màu qua Glow
	local colors = sim.load("shared/Species").rarityColor
	local egg = sim.load("client/Species/EggView").new("Fire", nil, sim.inst("Folder"), "High")
	egg:Glow(colors.Legendary, 1) check("Glow vàng: một màu", egg.rainbow == false)
	egg:Glow(colors.Mythic, 1) check("Glow màu Thần thoại: chạy bảy sắc", egg.rainbow == true)
end
print(string.format("LOÀI: %d đạt, %d hỏng", passed, fails))
if fails > 0 then error("có bài kiểm tra hỏng") end
