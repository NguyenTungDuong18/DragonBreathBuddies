-- tools/lune run tests/vfx3.luau : chất liệu mềm, hào quang, vệt bay, tiến hóa, lên rồng, trứng nở bằng MODULE THẬT trong Roblox giả.
-- Kiểm: không số hỏng (Roblox giả báo lỗi khi gán NaN hoặc một vòi bắn hai chỗ trong một khung), có hình, không che rồng, đúng ngân sách, dọn sạch, không đẻ Instance.
local fake = require("../art/vfx/fakeblox")
local Fake = require("../art/vfx/fakedragon")
local fs = require("@lune/fs")
local CFrame, Vector3 = fake.roblox.CFrame, fake.roblox.Vector3
local H = 1 / 60
local passed, failed = 0, 0
local function check(name, ok, detail)
	if ok then passed += 1 else failed += 1 end
	if not ok or detail then print((if ok then "  OK   " else "  LỖI  ") .. name .. (if detail then "  [" .. tostring(detail) .. "]" else "")) end
end
local function total()
	local n = 0
	for _, v in fake.created do n += v end
	return n + fake.cloned
end
local function dark() -- không còn gì sáng hay rắn trong cảnh
	local beams, lights = fake.glowing()
	return beams + lights == 0 and #fake.visible() == 0
end
local ELEMENTS = { "Fire", "Wind", "Ice", "Storm" }

print("== Chất liệu ==")
do
	local Soft = fake.load("Soft")
	local names, soft, solid = 0, 0, {}
	for name, r in Soft.RECIPES do
		names += 1
		local last = r.clear[#r.clear]
		if last[1] == 1 and last[2] == 1 or r.size[#r.size][2] <= 0.4 then soft += 1 else table.insert(solid, name) end
	end
	check("mọi loại hạt đều tan hết trước khi biến mất", soft == names, `{soft}/{names} {table.concat(solid, " ")}`)
	for _, element in ELEMENTS do
		for _, layer in { "Core", "Body", "Bit", "Smoke", "Flash", "GroundRing", "Mote", "Haze", "Halo", "Cocoon" } do
			if not Soft.RECIPES[element .. layer] then check(`thiếu {element}{layer}`, false) end
		end
	end
	-- mesh VFX chỉ còn vật rắn
	local meshes = {}
	for _, file in fs.readDir("src/shared/MeshData") do
		local mesh = file:match("^(Vfx%w+)%.luau$")
		if mesh and mesh ~= "VfxMeta" then table.insert(meshes, mesh) end
	end
	table.sort(meshes)
	check("mesh VFX chỉ còn băng và vỏ trứng", table.concat(meshes, " ") == "VfxCrystal VfxIceCluster VfxShell", table.concat(meshes, " "))
	-- mỗi khóa ảnh hoặc có ảnh gốc trong kho
	for key in fs.readFile("src/client/ImageIds.luau"):gmatch("\n%s*Vfx(%w+) =") do
		check("ảnh gốc của Vfx" .. key, fs.isFile("art/vfx/tex/" .. key:lower() .. ".png"))
	end
	-- hai lần emit cùng khung ở hai chỗ phải dùng hai vòi; khung sau dùng lại
	local s = Soft.open(1, false)
	local used = {}
	fake.onEmit = function(e) used[e] = true end
	local made = fake.created.ParticleEmitter or 0
	for frame = 1, 30 do
		fake.clock += H
		for i = 1, 3 do s.emit("FireBit", Vector3.new(i, frame, 0), Vector3.yAxis, 1, 5, 10, 1, true) end
		s.finish()
	end
	fake.onEmit = nil
	local n = 0
	for _ in used do n += 1 end
	check("ba chỗ mỗi khung thì đúng ba vòi", n == 3 and fake.created.ParticleEmitter - made == 3, n)
	s.beam("a", Vector3.zero, Vector3.new(0, 0, 5), { tex = "Stream", w0 = 1, w1 = 1, clear = 0.2, color = Soft.HUE.Fire[1], soft1 = true })
	s.finish()
	local on = fake.glowing()
	s.finish()
	check("dải không vẽ lại thì tắt", on == 1 and fake.glowing() == 0, on)
	s.close()
end

print("== Hào quang ==")
local function plan(t)
	if t < 1.5 then return 0, false, false elseif t < 2.8 then return 0, false, true elseif t < 4.3 then return 22, false, false elseif t < 5.3 then return 34, true, false else return 56, true, false end
end
for _, element in ELEMENTS do
	for quality, cap in { High = 220, Medium = 110, Light = 40 } do -- hạt mỗi giây lúc đứng yên
		local dragon = Fake.new()
		local cf, z = CFrame.new(), 0
		dragon:step(H, 0, false, false, cf)
		local aura = fake.load("Aura").attach(dragon, element, { quality = quality, reduced = false, rarity = "Mythic", mine = true })
		local near, calm, base = 1e9, 0, nil
		local from = fake.emitted
		for i = 1, 60 * 7 do
			local speed, flying, breathing = plan(i * H)
			z -= dragon.speed * H
			cf = CFrame.new(0, if flying then 9 else 0, z)
			dragon:step(H, speed, flying, breathing, cf)
			local mouth = dragon:GetMouth().Position
			fake.onEmit = function(e) near = math.min(near, (e.Parent.WorldCFrame.Position - mouth).Magnitude) end
			fake.frame(H)
			aura:Update(H, { speed = dragon.speed, flying = flying, breathing = breathing, distance = 35 })
			if i == 85 then calm = (fake.emitted - from) / (85 * H) end
			if i == 200 then base = total() end
		end
		fake.onEmit = nil
		local name = `{element} {quality}`
		check(name .. " thưa: hạt mỗi giây lúc yên", calm > 4 and calm <= cap, string.format("%.0f", calm))
		check(name .. " không phủ lên mặt rồng", near > 0.9, near)
		check(name .. " không đẻ Instance khi chạy lâu", total() - base <= 24, total() - base)
		local beams = fake.glowing()
		check(name .. " có vầng sau đầu", beams == 1, beams)
		aura:SetVisible(false)
		for _ = 1, 90 do fake.frame(H) aura:Update(H, { speed = 0, flying = false, breathing = false, distance = 35 }) end
		check(name .. " ẩn êm", fake.glowing() == 0)
		aura:Destroy()
		check(name .. " dọn sạch", dark())
	end
end
do
	local dragon = Fake.new()
	dragon:step(H, 0, false, false, CFrame.new())
	local aura = fake.load("Aura").attach(dragon, "Fire", { quality = "High", reduced = false, mine = false })
	local function at(distance)
		for _ = 1, 40 do fake.frame(H) aura:Update(H, { speed = 0, flying = false, breathing = false, distance = distance }) end
		local from = fake.emitted
		for _ = 1, 40 do fake.frame(H) aura:Update(H, { speed = 0, flying = false, breathing = false, distance = distance }) end
		return fake.emitted - from, (fake.glowing())
	end
	local n1, b1 = at(40)
	local n2, b2 = at(130)
	local n3, b3 = at(260)
	check("gần: vầng và khí; xa 130: chỉ vầng; xa 260: không gì", n1 > 0 and b1 == 1 and n2 == 0 and b2 == 1 and n3 == 0 and b3 == 0, `{n1} {b1}, {n2} {b2}, {n3} {b3}`)
	aura:Destroy()
	-- rồng tối giản và rồng lỗi
	local poor = { GetMouth = function() return CFrame.new(0, 4, -5) end, GetSeat = function() return CFrame.new(0, 5, 0) end }
	local weak = fake.load("Aura").attach(poor, "Wind", { quality = "High", reduced = true, mine = true })
	for _ = 1, 30 do fake.frame(H) weak:Update(H, { speed = 0, flying = false, breathing = false, distance = 40 }) end
	check("rồng thiếu GetSpine vẫn chạy", fake.glowing() == 1)
	poor.GetMouth = function() error("đã huỷ") end
	for _ = 1, 5 do weak:Update(H, { speed = 0, flying = false, breathing = false, distance = 40 }) end
	check("rồng bị huỷ: hào quang tự dọn", dark())
	weak:Destroy()
	table.clear(fake.warnings)
end

print("== Rồng thật của đội ADULT ==")
for _, element in ELEMENTS do
	local ok, result = pcall(function()
		local dragon = require("../art/vfx/realdragon").new(element)
		local cf = CFrame.new()
		dragon:step(H, 0, false, false, cf)
		local opts = { quality = "High", reduced = false, rarity = "Mythic", mine = true }
		local aura, trail = fake.load("Aura").attach(dragon, element, opts), fake.load("FlightTrail").attach(dragon, element, opts)
		local z, from, still, air = 0, 0, 0, 0
		for i = 1, 360 do
			local speed, flying, breathing = plan(i * H * 1.1)
			z -= dragon.speed * H
			cf = CFrame.new(0, if flying then 9 else 0, z)
			dragon:step(H, speed, flying, breathing, cf)
			fake.frame(H)
			local info = { speed = dragon.speed, flying = flying, breathing = breathing, distance = 40 }
			aura:Update(H, info)
			from = fake.emitted
			trail:Update(H, info)
			if flying then air += fake.emitted - from else still += fake.emitted - from end
		end
		aura:Destroy()
		trail:Destroy()
		assert(still == 0, "đứng dưới đất mà có vệt bay")
		assert(air > 60, "vệt bay quá thưa " .. air)
		return air .. " hạt vệt bay"
	end)
	check(element .. " hào quang và vệt bay với AdultAnimator", ok and dark(), result)
end

print("== Khoảnh khắc ==")
local function moment(name, call, seconds, cap)
	local warns, from = #fake.warnings, fake.emitted
	call()
	local peak, flashes = 0, {}
	local t = 0
	fake.onEmit = function(e) if e.ZOffset == 1 and e.Texture:find("implosion") then table.insert(flashes, t) end end
	while t < seconds + 0.3 do
		fake.frame(H)
		t += H
		peak = math.max(peak, (fake.glowing()) + #fake.visible())
	end
	fake.onEmit = nil
	local worst = 0
	for i, a in flashes do
		local n = 0
		for j = i, #flashes do if flashes[j] - a < 1 then n += 1 end end
		worst = math.max(worst, n)
	end
	check(name, dark() and #fake.warnings == warns and peak <= cap and worst <= 3 and fake.emitted - from >= 3, `{peak} vật rắn và dải, {fake.emitted - from} hạt, {worst} lần lóe`)
end
for _, element in ELEMENTS do
	for _, quality in { "High", "Light" } do
		local opts = { quality = quality, reduced = quality == "Light" }
		if quality == "High" then
			for _, kind in { "YouthHop", "YouthSit", "AdultLeap", "AdultLand", "AdultRoar", "Dismount" } do
				fake.load("MountFx").preload(element)
				moment(`{kind} {element}`, function() fake.load("MountFx").play(kind, CFrame.new(0, 2, 0), element, opts) end, 1.4, 8)
			end
		end
		fake.load("Ascend").preload(element)
		moment(`Ascend {element} {quality}`, function()
			local result = fake.load("Ascend").play(function() return CFrame.new(3, 1, 2) end, element, opts)
			check("reveal", result.reveal == 3.1 and result.duration == 5.4)
		end, 5.5, 8)
		moment(`HatchFx {element} {quality}`, function()
			local HatchFx = fake.load("HatchFx")
			HatchFx.preload(element)
			for _ = 1, 30 do fake.frame(H) end
			HatchFx.crack(CFrame.new(), element, "Mythic", 3, opts)
			HatchFx.burst(CFrame.new(), element, "Mythic", opts)
			HatchFx.pillar(Vector3.zero, "Mythic", opts)
		end, 7.2, 48)
	end
end
do -- kén sáng phải phủ kín trước lúc đổi hình rồng
	local cocoon = 0
	fake.load("Ascend").play(function() return CFrame.new() end, "Ice", { quality = "High", reduced = false })
	local t = 0
	fake.onEmit = function(e, n) if e.ZOffset == 9 and t > 2.8 and t < 3.1 then cocoon += n end end
	while t < 5.6 do fake.frame(H) t += H end
	fake.onEmit = nil
	check("kén sáng dày đặc ngay trước giây 3,1", cocoon >= 8, cocoon)
end
check("không cảnh báo nào", #fake.warnings == 0, fake.warnings[1])
check("vòng lặp ngắt khi rảnh", not fake.running())
print(`\nKết quả: {passed} đạt, {failed} lỗi`)
if failed > 0 then
	error("có bài kiểm tra lỗi")
end
