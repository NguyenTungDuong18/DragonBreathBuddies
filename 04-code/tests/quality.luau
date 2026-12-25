-- Kiểm tra cài đặt và chất lượng đồ họa: khóa (đặt, lưu, khôi phục, từ chối giá trị xấu), gộp ghi, Auto không dao động,
-- High -> Potato -> High cho cảnh giống hệt, số mesh và Instance theo mức, dựng trải đều theo hạn mức thời gian, đổi phím báo trùng.
-- Chạy: tools/lune run tests/quality.luau
local roblox = require("@lune/roblox")
local kit = require("./kit")
local newScene = require("../art/world/tools/scene")
local test, eq = kit.test, kit.eq
local V = roblox.Vector3

-- Phần Roblox mà lune không có (đăng ký một lần cho cả tiến trình)
roblox.implementMethod("Instance", "GetPropertyChangedSignal", function()
	return { Connect = function() end }
end)
roblox.implementMethod("Instance", "WaitForChild", function(instance, name)
	return instance:FindFirstChild(name)
end)
for class, names in { RemoteEvent = { "OnClientEvent" }, ProximityPrompt = { "Triggered" }, GuiButton = { "Activated", "MouseButton1Down", "MouseButton1Up", "MouseEnter", "MouseLeave", "SelectionGained", "SelectionLost" }, GuiObject = { "InputBegan", "InputEnded" } } do
	for _, name in names do
		roblox.implementProperty(class, name, function()
			return { Connect = function() end }
		end)
	end
end
roblox.implementMethod("TweenService", "Create", function(_, instance, _, goal)
	return { Play = function()
		for k, v in goal do
			instance[k] = v
		end
	end }
end)

local function signal()
	local handlers = {}
	return {
		Connect = function(_, f)
			table.insert(handlers, f)
			return { Disconnect = function() end }
		end,
		Fire = function(_, ...)
			for _, f in handlers do
				f(...)
			end
		end,
	}
end

-- Một "máy" mới: Roblox giả dựng lại từ đầu, Settings chưa khôi phục gì. options: input (Enum.PreferredInput), clock (đồng hồ giả)
local function machine(options)
	options = options or {}
	local attrs = {}
	local player = {
		GetAttribute = function(_, k)
			return attrs[k]
		end,
		SetAttribute = function(_, k, v)
			attrs[k] = v
		end,
		FindFirstChild = function() end,
	}
	local tagged, added = {}, signal()
	local m = { attrs = attrs, sent = {}, tagged = tagged }
	m.scene = newScene({
		services = {
			Players = { LocalPlayer = player, GetPlayers = function() return {} end, PlayerAdded = signal() },
			UserInputService = { PreferredInput = options.input or roblox.Enum.PreferredInput.KeyboardAndMouse, InputBegan = signal(), InputChanged = signal(), InputEnded = signal() },
			GuiService = { ReducedMotionEnabled = false, TopbarInset = roblox.Rect.new(0, 0, 844, 58), GetPropertyChangedSignal = signal, GetGuiInset = function() return roblox.Vector2.zero, roblox.Vector2.zero end },
			LocalizationService = { RobloxLocaleId = "en-us" },
			RunService = { IsStudio = function() return false end, IsServer = function() return true end },
			CollectionService = {
				AddTag = function(_, part) table.insert(tagged, part) end,
				GetTagged = function()
					local list = {}
					for _, part in tagged do
						if part.Parent then
							table.insert(list, part)
						end
					end
					return list
				end,
				GetInstanceAddedSignal = function() return added end,
			},
		},
		env = { TweenInfo = { new = function() end }, os = { clock = options.clock or function() return 0 end } },
	})
	local c = m.scene.client
	m.S = m.scene.require(c.Settings)
	m.S._sink = function(patch)
		table.insert(m.sent, patch)
	end
	m.S.init()
	return m
end

local base = machine()
local Spec = base.scene.require(base.scene.client.Quality.Spec)

-- Giá trị hợp lệ khác mặc định cho từng kiểu khóa
local function sample(key)
	local def = Spec.DEFS[key]
	if def.kind == "bool" then
		return not def.default
	elseif def.kind == "num" then
		local mid = (def.min + def.max) / 2
		return if mid ~= def.default then mid else def.min
	elseif def.kind == "enum" then
		for _, v in def.values do
			if v ~= def.default and v ~= "Auto" then
				return v
			end
		end
	end
	return { Fusion = "Z" }
end
local function bad(key)
	local def = Spec.DEFS[key]
	local list = { {}, "x", 0 / 0, math.huge, -1e9, 1e9, true, false }
	local ok = {}
	for _, v in list do
		if type(v) ~= (if def.kind == "bool" then "boolean" elseif def.kind == "num" then "number" elseif def.kind == "enum" then "string" else "table") then
			table.insert(ok, v)
		elseif def.kind == "num" and (v ~= v or v < def.min or v > def.max) then
			table.insert(ok, v)
		elseif def.kind == "enum" and v == "x" then
			table.insert(ok, v)
		end
	end
	if def.kind == "keys" then
		table.insert(ok, { Nope = "Z" })
		table.insert(ok, { Fusion = "not a key!" })
	end
	return ok
end

local function allKeys()
	local list = {}
	for key in Spec.DEFS do
		table.insert(list, key)
	end
	table.sort(list)
	return list
end

print("Khóa cài đặt")
for _, key in allKeys() do
	test("khóa " .. key .. ": đặt, lưu, khôi phục, giá trị xấu bị từ chối", function()
		local m = machine()
		local S = m.S
		S.set("quality", "High") -- thủ công để khóa hình ảnh không đi theo Auto
		local before = S.get(key)
		for _, value in bad(key) do
			eq(S.set(key, value), false, "giá trị xấu " .. tostring(value))
			eq(S.get(key), before, "giá trị không đổi")
		end
		local value = sample(key)
		eq(S.set(key, value), true)
		if type(value) == "table" then
			eq(S.get(key).Fusion, "Z")
		else
			eq(S.get(key), value)
		end
		S.step(1.1)
		local wire = if Spec.isGraphics(key) then key .. "_Desktop" else key
		local patch = {}
		for _, p in m.sent do
			for k, v in p do
				patch[k] = v
			end
		end
		assert(patch[wire] ~= nil, "chưa gửi " .. wire)
		-- máy mới nhận hồ sơ đã lưu
		local fresh = machine()
		fresh.S.restore(patch)
		if type(value) == "table" then
			eq(fresh.S.get(key).Fusion, "Z")
		else
			eq(fresh.S.get(key), value)
		end
	end)
end
test("khóa lạ và khóa sai kiểu bị từ chối, hồ sơ hỏng không làm hỏng mặc định", function()
	local m = machine()
	eq(m.S.set("khongCo", 1), false)
	m.S.restore({ volMusic = "to", shadows_Desktop = 5, decor_Desktop = false, ["quality_Touch"] = "Potato" })
	eq(m.S.get("volMusic"), 1)
	eq(m.S.get("shadows"), true)
	eq(m.S.get("quality"), "Auto", "quality của máy cảm ứng không áp cho máy tính")
	m.S.set("quality", "High")
	eq(m.S.get("decor"), true)
end)
test("chất lượng hình lưu riêng theo loại máy", function()
	local touch = machine({ input = roblox.Enum.PreferredInput.Touch })
	touch.S.set("quality", "Potato")
	touch.S.step(1.1)
	eq(touch.sent[1].quality_Touch, "Potato")
	eq(touch.sent[1].quality_Desktop, nil)
	eq(touch.S.device(), "Touch")
	local pad = machine({ input = roblox.Enum.PreferredInput.Gamepad })
	eq(pad.S.device(), "Console")
end)
test("giữ tương thích mã cũ: quality() chỉ High|Medium|Light, reduced(), attribute", function()
	local m = machine()
	m.S.set("quality", "Potato")
	eq(m.S.quality(), "Light")
	eq(m.S.level(), "Potato")
	eq(m.attrs.VfxQuality, "Light")
	m.S.set("quality", "Medium")
	eq(m.attrs.VfxQuality, "Medium")
	eq(m.S.reduced(), false)
	m.S.set("reducedEffects", true)
	eq(m.S.reduced(), true)
	eq(m.attrs.ReducedEffects, true)
end)
test("chọn mức thì ghi cả tám khóa hình ảnh; sửa một mục khi đang Auto thì chuyển sang thủ công", function()
	local m = machine()
	m.S.set("quality", "Potato")
	eq(m.S.get("decor"), false)
	eq(m.S.get("viewDistance"), Spec.PRESETS.Potato.viewDistance)
	m.S.set("quality", "Auto")
	local level = m.S.level()
	m.S.set("shadows", not m.S.get("shadows"))
	eq(m.S.get("quality"), level)
end)
test("gộp ghi: tối đa mỗi giây một lần, chỉ gửi phần đã đổi", function()
	local m = machine()
	m.S.set("volMusic", 0.3)
	m.S.set("volSfx", 0.2)
	m.S.set("volMusic", 0.4)
	eq(#m.sent, 0, "chưa gửi trước khi tới khung hình")
	m.S.step(0.1)
	eq(#m.sent, 1, "lâu không đổi thì gửi ngay ở khung kế tiếp, gộp cả ba lần đặt")
	eq(m.sent[1].volMusic, 0.4)
	eq(m.sent[1].volSfx, 0.2)
	eq(m.sent[1].volUi, nil, "khóa không đổi thì không gửi")
	m.S.set("volUi", 0.1)
	m.S.step(0.5)
	eq(#m.sent, 1, "vừa gửi xong thì chờ")
	m.S.step(0.6)
	eq(#m.sent, 2)
	eq(m.sent[2].volUi, 0.1)
	m.S.step(5)
	eq(#m.sent, 2, "không đổi gì thì không gửi")
	for _ = 1, 30 do
		m.S.set("volMusic", math.random())
		m.S.step(0.1)
	end
	assert(#m.sent <= 2 + 4, "kéo thanh trong 3 giây chỉ gửi vài lần: " .. #m.sent)
end)
test("onChanged: nghe một khóa, nghe mọi khóa, hủy nghe", function()
	local m = machine()
	local a, any = 0, 0
	local off = m.S.onChanged("volSfx", function()
		a += 1
	end)
	m.S.onChanged("*", function()
		any += 1
	end)
	m.S.set("volSfx", 0.5)
	m.S.set("volMusic", 0.5)
	eq(a, 1)
	eq(any, 2)
	off()
	m.S.set("volSfx", 0.6)
	eq(a, 1)
end)
test("về mặc định đưa mọi khóa về như ban đầu", function()
	local m = machine()
	m.S.set("quality", "Potato")
	m.S.set("volMaster", 0.2)
	m.S.set("keys", { Fusion = "Z" })
	m.S.reset()
	eq(m.S.get("volMaster"), 1)
	eq(m.S.get("quality"), "Auto")
	eq(m.S.key("Fusion"), roblox.Enum.KeyCode.X)
end)
test("phím: mặc định Breath E, Skill1 R, Skill2 V, Fusion X; đổi được", function()
	local m = machine()
	for action, name in { Breath = "E", Skill1 = "R", Skill2 = "V", Fusion = "X" } do
		eq(m.S.key(action).Name, name)
	end
	m.S.set("keys", { Fusion = "Z" })
	eq(m.S.key("Fusion").Name, "Z")
end)


print("Mục nào trong bảng cũng phải có tác dụng")
local fs = require("@lune/fs")
local clientText = {}
local function gather(dir)
	for _, entry in fs.readDir(dir) do
		local path = dir .. "/" .. entry
		if fs.isDir(path) then
			gather(path)
		elseif path:find("%.luau$") then
			clientText[path:gsub("^src/client/", "")] = fs.readFile(path):gsub("%-%-[^\n]*", "")
		end
	end
end
gather("src/client")
-- Nơi khai báo, vẽ bảng, hoặc chỉ giữ giá trị mặc định: không tính là có người dùng
local NOT_USERS = { ["Quality/Spec.luau"] = true, ["Quality/Text.luau"] = true, ["SettingsPanel.luau"] = true, ["Settings.luau"] = true, ["Ui/Prefs.luau"] = true }
local function usedBy(pattern)
	for path, text in clientText do
		if not NOT_USERS[path] and text:find(pattern) then
			return true
		end
	end
	return false
end
test("mỗi khóa trong Spec được ít nhất một nơi đọc tới", function()
	local idle = {}
	for _, key in allKeys() do
		if not usedBy("%f[%w]" .. key .. "%f[%W]") then
			table.insert(idle, key)
		end
	end
	eq(table.concat(idle, " "), "")
end)
test("mỗi dòng đổi phím đều đổi phím thật, phím mặc định không bị viết cứng ở nơi khác", function()
	for _, action in Spec.KEY_ORDER do
		local combat = clientText["Combat/CombatInput.luau"]:match("local ACTIONS = (%b{})"):find('"' .. action .. '"')
		assert(combat or usedBy('Settings%.key%("' .. action .. '"%)'), action .. " không ai đọc Settings.key")
		local key = Spec.KEYS[action] .. "%f[%W]"
		assert(not usedBy("== Enum%.KeyCode%." .. key) and not usedBy("KEYCODE%." .. key), action .. ": phím " .. Spec.KEYS[action] .. " viết cứng")
	end
end)
-- Mắt thiếu nón (Machado 2009, mức nặng nhất), trong không gian màu tuyến tính
local EYES = {
	{ { 0.152286, 1.052583, -0.204868 }, { 0.114503, 0.786281, 0.099216 }, { -0.003882, -0.048116, 1.051998 } }, -- đỏ
	{ { 0.367322, 0.860646, -0.227968 }, { 0.280085, 0.672501, 0.047413 }, { -0.011820, 0.042940, 0.968881 } }, -- lục
}
local function seen(color, eye)
	local c = { color.R ^ 2.2, color.G ^ 2.2, color.B ^ 2.2 }
	local out = {}
	for i, row in eye do
		out[i] = math.clamp(row[1] * c[1] + row[2] * c[2] + row[3] * c[3], 0, 1) ^ (1 / 2.2)
	end
	return V.new(out[1], out[2], out[3])
end
local function closest(colors)
	local least = math.huge
	for _, eye in EYES do
		for i, a in colors do
			for j = i + 1, #colors do
				least = math.min(least, (seen(a, eye) - seen(colors[j], eye)).Magnitude)
			end
		end
	end
	return least
end
test("mù màu: bốn hệ, độ hiếm, vệt báo đòn tách nhau rõ hơn bảng thường khi giả lập mắt thiếu nón đỏ, lục", function()
	local m = machine()
	local c = m.scene.client
	local Palette, Species = m.scene.require(c.Palette), m.scene.require(m.scene.game:GetService("ReplicatedStorage").DBB.Species)
	local function elements()
		local list = {}
		for _, element in { "Fire", "Ice", "Storm", "Wind" } do
			table.insert(list, Palette.of(element).mid)
		end
		return list
	end
	local function rarities(from)
		return { from.Common, from.Rare, from.Epic, from.Legendary }
	end
	local before = closest(elements())
	m.S.set("colorBlind", true)
	local after = closest(elements())
	assert(after > before * 1.5 and after > 0.3, `hệ: {before} -> {after}`)
	local r0, r1 = closest(rarities(Species.rarityColor)), closest(rarities(Palette.SafeRarity))
	assert(r1 > r0 and r1 > 0.3, `độ hiếm: {r0} -> {r1}`)
	local grass = roblox.Color3.fromHex("6FA04A")
	local colors = clientText["Vfx/Telegraph.luau"]
	local function warn(name)
		local list = { grass }
		for hex in colors:match("local " .. name .. " = (%b{})"):gmatch('fromHex%("(%x+)"%)') do
			table.insert(list, roblox.Color3.fromHex(hex))
		end
		return closest({ list[1], list[2], list[3] })
	end
	assert(warn("SAFE") > warn("NORMAL") * 1.5, `vệt trên cỏ: {warn("NORMAL")} -> {warn("SAFE")}`)
	m.S.set("colorBlind", false)
	eq(closest(elements()), before, "tắt thì về bảng màu cũ")
end)

print("Auto")
local Auto = base.scene.require(base.scene.client.Quality.Auto)
-- Chạy Auto với đường khung hình giả; fpsAt(giây) -> số khung mỗi giây. Trả về danh sách lần đổi mức
local function drive(start, seconds, fpsAt)
	local state, changes, t = Auto.new(start), {}, 0
	while t < seconds do
		local dt = 1 / fpsAt(t)
		t += dt
		local level = Auto.feed(state, dt)
		if level then
			table.insert(changes, { at = t, level = level })
		end
	end
	return changes, state
end
test("Auto: máy mượt thì giữ nguyên", function()
	eq(#drive("High", 600, function() return 60 end), 0)
end)
test("Auto: 20 FPS đều thì hạ đúng một lần sau 10 giây đầu rồi đứng yên", function()
	local changes = drive("High", 900, function() return 20 end)
	eq(#changes, 1)
	eq(changes[1].level, "Light")
	assert(changes[1].at >= Auto.WARM and changes[1].at < Auto.WARM + 1)
end)
test("Auto: 12 FPS thì xuống Máy yếu và đứng yên", function()
	local changes = drive("High", 900, function() return 12 end)
	eq(#changes, 1)
	eq(changes[1].level, "Potato")
end)
test("Auto: tải lúc nặng lúc nhẹ không dao động", function()
	local changes = drive("Medium", 1800, function(t) return if t % 40 < 30 then 60 else 20 end)
	assert(#changes <= 4, "đổi mức " .. #changes .. " lần")
	local downAt = {}
	for i, c in changes do
		if i > 1 then
			assert(c.at - changes[i - 1].at >= Auto.COOLDOWN - 0.5, "hai lần đổi quá gần nhau")
		end
		local order = table.find(Spec.LEVELS, c.level)
		local before = if i == 1 then table.find(Spec.LEVELS, "Medium") else table.find(Spec.LEVELS, changes[i - 1].level)
		if order > before then
			downAt[Spec.LEVELS[before]] = c.at
		elseif downAt[c.level] then
			assert(c.at - downAt[c.level] >= Auto.BLOCK, "nâng lại mức vừa bị hạ trong " .. (c.at - downAt[c.level]) .. " giây")
		end
	end
end)
test("Auto: khung dừng hình đơn lẻ (tải cảnh) không bị tính", function()
	local n = 0
	eq(#drive("High", 600, function()
		n += 1
		return if n % 300 == 0 then 0.5 else 60
	end), 0)
end)
test("Auto: hồi phục thì nâng chậm từng bậc, không nâng trước 32 giây mượt", function()
	local changes = drive("High", 900, function(t) return if t < 60 then 15 else 60 end)
	eq(changes[1].level, "Potato")
	assert(#changes >= 2, "không nâng lại")
	local firstUp = changes[2]
	assert(firstUp.at >= 60 + Auto.UP_WINDOWS * Auto.WINDOW - 5, "nâng quá sớm: " .. firstUp.at)
	eq(firstUp.level, "Light", "nâng từng bậc")
end)
test("Auto: đoán mức xuất phát theo loại máy", function()
	eq(Auto.guess("Touch", nil), "Medium")
	eq(Auto.guess("Desktop", nil), "High")
	eq(Auto.guess("Desktop", 2), "Light")
	eq(Auto.guess("Console", 10), "High")
end)
test("Auto nối với Settings: khung chậm thì mức và các khóa hình ảnh đi theo", function()
	local m = machine()
	eq(m.S.get("quality"), "Auto")
	eq(m.S.level(), "High")
	for _ = 1, 11 * 20 do
		m.S.step(1 / 20)
	end
	eq(m.S.level(), "Light")
	eq(m.S.get("shadows"), false)
	eq(m.S.get("quality"), "Auto")
	eq(m.attrs.VfxQuality, "Light")
end)

print("Mức đồ họa trên cảnh thật")
local PLACES = { ["sảnh"] = V.new(0, 14, 60), ["Rừng tre"] = V.new(650 + 1180, 40, 860 + 552) } -- rừng: chỗ cũ cộng độ dời của đảo (Islands)
-- Máy có cả cảnh: Scenery, Ambience, BambooDress chạy qua Applier như trong game
local function world(clock)
	local m = machine({ clock = clock })
	local W, c = m.scene.Workspace, m.scene.client
	local lighting = m.scene.game:GetService("Lighting")
	lighting.GlobalShadows = true
	local air = roblox.Instance.new("Atmosphere")
	air.Density = 0.3
	air.Parent = lighting
	m.Sea = m.scene.require(c.World.SeaView)
	local post = roblox.Instance.new("Part")
	post.Name = "KhoiTrangTri"
	post.Parent = W
	table.insert(m.tagged, post)
	m.Scenery = m.scene.require(c.World.Scenery)
	m.Ambience = m.scene.require(c.World.Ambience)
	m.Terrace = m.scene.require(c.World.TerraceDress)
	m.Bamboo = m.scene.require(c.World.BambooDress)
	m.Applier = m.scene.require(c.Quality.Applier)
	m.S.set("quality", "High")
	m.Applier.init(m.Bamboo)
	m.Scenery.build()
	m.Ambience.build()
	m.scene.require(c.World.NestDress).build() -- như trong game: mỗi chuồng chỉ hiện mesh đúng cấp, không phải cả 5 cấp chồng nhau
	m.Bamboo.build(m.S.level())
	function m.settle(eye)
		m.Applier.step()
		for _ = 1, 160 do
			m.Scenery.step(eye)
			m.Bamboo.step(0.3, eye)
			m.Terrace.step(eye, m.S.get("viewDistance"))
		end
		m.Ambience.step(0, eye, 0)
		m.Sea.step(0, eye, nil, false)
		assert((W.DBBSea.MatBien.Reflectance > 0) == m.S.get("water"), "mặt biển không theo cài đặt Nước")
	end
	function m.count()
		local mesh, all = 0, 0
		for _, item in W:GetDescendants() do
			all += 1
			if item:IsA("MeshPart") then
				mesh += 1
			end
		end
		return mesh, all
	end
	-- Chụp lại mọi thứ nhìn thấy: từng khối kèm chỗ, cỡ, màu, bóng; ánh sáng; nước
	function m.snapshot()
		local list = {}
		for _, item in W:GetDescendants() do
			local text = item.Parent.Name .. "/" .. item.Name .. "/" .. item.ClassName
			if item:IsA("BasePart") and item.ClassName ~= "Terrain" then
				text ..= `|{item.CFrame}|{item.Size}|{item.Color}|{item.Transparency}|{item.Material}|{item.CastShadow}`
			elseif item:IsA("ParticleEmitter") then
				text ..= "|" .. item.Rate
			end
			table.insert(list, text)
		end
		table.sort(list)
		table.insert(list, `{lighting.GlobalShadows}|{air.Density}|{W.DBBSea.MatBien.Reflectance}`)
		return list
	end
	return m
end
for place, eye in PLACES do
	test(place .. ": High -> Potato -> High giống hệt; Potato bớt ít nhất 60% mesh, 50% Instance", function()
		local m = world()
		m.settle(eye)
		local before, line, base = m.snapshot(), {}, {}
		for _, level in Spec.LEVELS do
			m.S.set("quality", level)
			m.settle(eye)
			local mesh, all = m.count()
			base[level] = { mesh, all }
			table.insert(line, `{level} {mesh} mesh, {all} Instance, {m.Scenery.stats().originals} bản gốc`)
		end
		print("       " .. place .. ": " .. table.concat(line, " · "))
		local high, low = base.High, base.Potato
		assert(low[1] <= high[1] * 0.4, `mesh còn quá nhiều: {low[1]}`)
		assert(low[2] <= high[2] * 0.5, `Instance còn quá nhiều: {low[2]}`)
		m.S.set("quality", "High")
		m.settle(eye)
		local after = m.snapshot()
		if #after ~= #before then -- nêu tên vật thừa, thiếu cho dễ lần
			local left = {}
			for _, text in before do
				left[text] = (left[text] or 0) + 1
			end
			for _, text in after do
				left[text] = (left[text] or 0) - 1
			end
			for text, n in left do
				if n ~= 0 then
					print(`       lệch {-n}: {text:sub(1, 160)}`)
				end
			end
		end
		eq(#after, #before, "số vật")
		for i, text in before do
			eq(after[i], text)
		end
	end)
end
test("mặt biển đi theo người chơi: phủ 1700 stud mỗi phía ở mọi nơi, đáy đỡ người mà vẫn tính là dưới nước", function()
	local m = world()
	local SEA = m.scene.require(m.scene.game:GetService("ReplicatedStorage").DBB.WorldLayout).SeaLevel
	for _, at in { V.new(0, 5, 0), V.new(3999, 5, -3990), V.new(-255, 5, 257) } do
		m.Sea.step(0.1, at, at, false)
		for _, name in { "MatBien", "DayBien" } do
			for _, probe in { V.new(0, 0, 0), V.new(1700, 0, 1700), V.new(-1700, 0, 1700), V.new(1700, 0, -1700), V.new(-1700, 0, -1700) } do
				local covered = false
				for _, p in m.scene.Workspace.DBBSea:GetChildren() do
					local d = p.CFrame.Position - at - probe
					if p.Name == name and math.abs(d.X) <= p.Size.X / 2 and math.abs(d.Z) <= p.Size.Z / 2 then
						covered = true
						local top = p.CFrame.Position.Y + p.Size.Y / 2
						assert(not p.CanQuery, "tia dò mặt đất trúng biển")
						assert(p.CanCollide == (name == "DayBien"), name .. " va chạm sai")
						if name == "MatBien" then
							eq(top, SEA)
						else
							assert(top + 3 < SEA + 1, "đứng trên đáy phải thấp hơn mức MotionService đưa lên bờ")
						end
					end
				end
				assert(covered, name .. " hở")
			end
		end
	end
end)
test("bay qua vùng mới: mỗi khung hình dừng dựng khi hết hạn mức thời gian, gần dựng trước", function()
	local now = 0
	local m = world(function() -- mỗi lần nhìn đồng hồ trôi 1 ms: giả máy chậm
		now += 0.001
		return now
	end)
	for _, eye in { V.new(0, 14, 60), V.new(500, 60, 600), V.new(-600, 60, 800) } do
		for _ = 1, 60 do
			local before = m.Scenery.stats().built
			m.Scenery.step(eye)
			assert(m.Scenery.stats().built - before <= 3, "dựng quá hạn mức trong một khung hình")
		end
	end
end)

test("Auto không tính khung hình lúc đang tải cảnh", function()
	local m = machine()
	for _ = 1, 15 * 20 do
		m.S.step(1 / 20, true)
	end
	eq(m.S.level(), "High", "giật lúc tải không được hạ mức")
	for _ = 1, 60 * 20 do
		m.S.step(1 / 60, false)
	end
	eq(m.S.level(), "High")
end)

print("Đổi phím và điều khiển")
local function panelMachine()
	local m = machine()
	local c = m.scene.client
	m.Panel = m.scene.require(c.SettingsPanel)
	m.Controls = m.scene.require(c.Quality.Controls)
	m.gui = roblox.Instance.new("ScreenGui")
	m.gui.AbsoluteSize = roblox.Vector2.new(844, 390)
	m.Panel.init(m.gui)
	return m
end
test("thanh kéo làm tròn theo bước và kẹp biên", function()
	local m = panelMachine()
	eq(m.Controls.snap(0.52, 0, 1, 0.05), 0.5)
	eq(m.Controls.snap(0.53, 0, 1, 0.05), 0.55)
	eq(m.Controls.snap(-3, 0.3, 2, 0.1), 0.3)
	eq(m.Controls.snap(9, 0.3, 2, 0.1), 2)
end)
test("bảng Cài đặt: sáu trang đều dựng được, trang Hình ảnh có nút Máy yếu ở đầu", function()
	local m = panelMachine()
	m.Panel.toggle()
	for _, name in { "Audio", "Video", "Controls", "Access", "Interface", "More" } do
		m.Panel.select(name)
	end
	local video = m.gui:FindFirstChild("BangCaiDat", true):FindFirstChild("Video", true)
	assert(video, "không có trang Hình ảnh")
	local first
	for _, child in video:GetChildren() do
		if child:IsA("GuiObject") and (not first or child.LayoutOrder < first.LayoutOrder) then
			first = child
		end
	end
	assert(first and first:IsA("TextButton") and first.Size.Y.Offset >= 80, "nút lớn Máy yếu phải ở đầu trang")
end)
test("đổi ngôn ngữ: mọi chữ trên bảng đổi ngay, trang đang mở được dựng lại", function()
	local m = panelMachine()
	m.S.set("language", "en")
	m.Panel.toggle()
	m.Panel.select("Video")
	m.S.set("language", "vi")
	local texts = {}
	for _, item in m.gui:GetDescendants() do
		if item:IsA("TextLabel") or item:IsA("TextButton") then
			texts[item.Text] = true
		end
	end
	assert(texts["Hình ảnh"] and texts["Bóng đổ"], "chưa sang tiếng Việt")
	assert(not texts["Shadows"] and not texts["Graphics"], "còn chữ tiếng Anh")
end)
test("đổi phím: nhận phím mới, báo trùng và giữ nguyên, về mặc định thì bỏ khỏi bảng", function()
	local m = panelMachine()
	eq(m.Panel.bind("Fusion", "Z"), true)
	eq(m.S.key("Fusion").Name, "Z")
	eq(m.Panel.bind("Skill1", "Z"), false, "Z đang dùng cho Hợp Hơi")
	eq(m.S.key("Skill1").Name, "R")
	eq(m.Panel.bind("Skill1", "E"), false, "E là phím phun hơi mặc định")
	eq(m.Panel.bind("Fusion", "X"), true)
	eq(next(m.S.get("keys")), nil, "phím về mặc định thì không lưu")
end)

kit.finish("quality")
return kit
