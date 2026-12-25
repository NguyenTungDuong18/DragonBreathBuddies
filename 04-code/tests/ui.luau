-- Kiểm tra giao diện: chữ đủ hai thứ tiếng, bố cục 5 cỡ màn hình, nút >= 48, bảng vừa điện thoại, HUD không gán thừa.
-- Chạy: tools/lune.exe run tests/ui
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Layout = require("../src/client/Ui/Layout")
local En = require("../src/client/Ui/Lang/En")
local Vi = require("../src/client/Ui/Lang/Vi")
local Assign = require("../src/client/Ui/Assign")

local passed, failed = 0, 0
local function check(name, ok, detail)
	if ok then
		passed += 1
		print("  OK   " .. name)
	else
		failed += 1
		print("  LỖI  " .. name .. " -> " .. tostring(detail))
	end
end

local function sourceOf(path)
	return fs.readFile(path)
end

local function walk(dir, list)
	for _, entry in fs.readDir(dir) do
		local full = dir .. "/" .. entry
		if fs.isDir(full) then
			walk(full, list)
		elseif full:match("%.luau$") then
			table.insert(list, full)
		end
	end
	return list
end

-- ===== 1. Chữ =====
local function count(tbl)
	local n = 0
	for _ in tbl do
		n += 1
	end
	return n
end
local function missing(a, b)
	local list = {}
	for key in a do
		if b[key] == nil then
			table.insert(list, key)
		end
	end
	table.sort(list)
	return list
end
check("mọi khóa chữ có đủ Việt và Anh", #missing(En, Vi) == 0 and #missing(Vi, En) == 0, table.concat(missing(En, Vi), ",") .. " | " .. table.concat(missing(Vi, En), ","))
local function holes(key)
	local _, e = En[key]:gsub("%%[sd]", "")
	local _, v = Vi[key]:gsub("%%[sd]", "")
	return e ~= v
end
local badHoles = {}
for key in En do
	if Vi[key] and holes(key) then
		table.insert(badHoles, key)
	end
end
table.sort(badHoles)
check("số chỗ %s %d của hai thứ tiếng khớp nhau", #badHoles == 0, table.concat(badHoles, ","))
local empties = {}
for _, tbl in { En, Vi } do
	for key, text in tbl do
		if text == "" then
			table.insert(empties, key)
		end
	end
end
check("không khóa chữ nào rỗng", #empties == 0, table.concat(empties, ","))

-- Khóa viết thẳng trong mã (Strings.get/format/bind) phải có trong bảng
local clientFiles = walk("src/client", {})
local used, unknown = {}, {}
for _, path in clientFiles do
	if not path:find("Lang/") and not path:find("Strings.luau") then
		local text = sourceOf(path)
		for key in text:gmatch('Strings%.get%("([%w_]+)"%)') do
			used[key] = path
		end
		for key in text:gmatch('Strings%.format%("([%w_]+)"[,%)]') do
			used[key] = path
		end
		for key in text:gmatch('Strings%.bind%([%w_%.]+,%s*"([%w_]+)"[,%)]') do
			used[key] = path
		end
		for key in text:gmatch('Strings%.bind%([%w_%.]+,%s*if [^"]-"([%w_]+)"%s*else%s*"([%w_]+)"') do
			used[key] = path
		end
		for key in text:gmatch('window%(gui, "%w+", "([%w_]+)"') do
			used[key] = path
		end
		for key in text:gmatch('"(Tab%u%w+)"') do
			used[key] = path
		end
	end
end
for key, path in used do
	if En[key] == nil then
		table.insert(unknown, key .. "@" .. path)
	end
end
table.sort(unknown)
check("khóa chữ trong mã đều có trong Ui/Lang", #unknown == 0, table.concat(unknown, ", "))

-- Khóa server gửi qua Notice, và khóa ghép từ id của bảng số liệu
do
	local list = {}
	for _, path in walk("src/server", {}) do
		for line in sourceOf(path):gmatch("[^\n]+") do
			local key = line:match('[nN]otice.-, "([%u][%w_]+)"')
			if key == "SealDrop" then
				for tier = 1, 3 do
					list["SealDrop" .. tier] = true
				end
			elseif key and not line:find('"' .. key .. '" %.%.') then
				list[key] = true
			end
		end
	end
	local Items = require("../src/shared/Balance/Items")
	for _, id in Items.materials do
		list["Item_" .. id] = true
	end
	for kind, seal in Items.seals do
		list["Seal_" .. kind], list["Boss_" .. seal.boss] = true, true
	end
	for _, area in { "BiaRung", "SuoiDomDom", "RungSau", "SanMocTinh", "Plaza" } do
		list["Area_" .. area] = true
	end
	local lost = {}
	for key in list do
		if En[key] == nil then
			table.insert(lost, key)
		end
	end
	table.sort(lost)
	check("lời nhắc của server và tên vật phẩm, Ấn, khu đều có chữ", count(list) > 25 and #lost == 0, table.concat(lost, ","))
end

-- Khóa thừa: không ai dùng thì phải xóa
do
	local all = {}
	for _, dir in { "src/client", "src/server", "src/shared/Balance" } do
		for _, path in walk(dir, {}) do
			if not path:find("Lang/") then
				table.insert(all, sourceOf(path))
			end
		end
	end
	local text = table.concat(all)
	local idle = {}
	for key in En do
		local head = key:match("^(%a+_)") or key:match("^(SealDrop)%d")
		if not text:find('"' .. key .. '"', 1, true) and not (head and text:find('"' .. head .. '"', 1, true)) and not key:match("Info$") then
			table.insert(idle, key)
		end
	end
	table.sort(idle)
	check("không khóa chữ nào bỏ không", #idle == 0, table.concat(idle, ","))
end

-- ===== 2. Bố cục năm cỡ màn hình =====
local SIZES = { { 686, 281 }, { 667, 317 }, { 749, 332 }, { 1024, 710 }, { 1366, 710 }, { 1920, 1022 } } -- 5 cỡ của đặc tả, trừ dải thanh Roblox 58 và tai thỏ (đo thật trong Device Simulator)
local BUTTONS = { "fire", "Skill1", "Skill2", "Fusion", "ride", "down", "questNav", "menuEgg", "menuDragons", "menuMap", "menuBook", "menuNest", "menuSettings" }
for _, size in SIZES do
	for _, input in { "Touch", "Keyboard", "Gamepad" } do
		local label = `{size[1]}x{size[2]} {input}`
		local items = Layout.compute({ w = size[1], h = size[2], input = input, touchScale = 1, band = 58, bandLeft = 215 })
		local clash = {}
		for i, a in Layout.CHECKED do
			for j = i + 1, #Layout.CHECKED do
				local b = Layout.CHECKED[j]
				if Layout.overlap(items[a], items[b]) and not (a == "banner" and b == "mountHint") then
					table.insert(clash, a .. "x" .. b)
				end
			end
			if input == "Touch" and Layout.overlap(items[a], items.jump) then
				table.insert(clash, a .. "xnutNhay")
			end
		end
		check("không đè nhau: " .. label, #clash == 0, table.concat(clash, ","))
		local fire, one, two, fusion, xp, hp = items.fire, items.Skill1, items.Skill2, items.Fusion, items.xp, items.hp
		if input ~= "Touch" then
			local flat = fire.y == one.y and one.y == two.y and two.y == fusion.y and fire.x < one.x and one.x < two.x and two.x < fusion.x
			check("thanh chiêu nằm ngang, giữa dưới: " .. label, flat and math.abs((fire.x + fusion.x + fusion.w) / 2 - size[1] / 2) <= 2 and fire.y > size[2] / 2, `{fire.x} {fusion.x}`)
			check("máu trên, kinh nghiệm dưới thanh chiêu: " .. label, hp.y + hp.h <= fire.y and xp.y >= fire.y + fire.h and xp.w >= 200, `{hp.y} {fire.y} {xp.y}`)
		end
		check("thanh kinh nghiệm đủ to để đọc số: " .. label, xp.w >= 160 and xp.h >= 18, `{xp.w}x{xp.h}`)
		local small = {}
		for _, name in BUTTONS do
			if items[name].w < 48 or items[name].h < 48 then
				table.insert(small, name)
			end
		end
		check("nút >= 48 điểm: " .. label, #small == 0, table.concat(small, ","))
		local off = {}
		for name, item in items do
			if item.x < -0.5 or item.y < -58 or item.x + item.w > size[1] + 0.5 or item.y + item.h > size[2] + 0.5 then
				table.insert(off, name)
			end
		end
		check("nằm trong màn hình: " .. label, #off == 0, table.concat(off, ","))
	end
end
check("màn hình dọc, hẹp: tính bố cục không lỗi", pcall(Layout.compute, { w = 375, h = 609, input = "Touch", band = 58, bandLeft = 215 }))
-- Cỡ nút nhỏ nhất vẫn >= 48 và cụm nút dời được
do
	local tiny = Layout.compute({ w = 667, h = 317, input = "Touch", touchScale = 0.7, band = 58 })
	check("touchScale 0.7 vẫn không có nút dưới 48", tiny.Skill1.w >= 48 and tiny.fire.w >= 48, tiny.Skill1.w)
	local big = Layout.compute({ w = 749, h = 332, input = "Touch", touchScale = 1.5, band = 58 })
	local clash = {}
	for i, a in Layout.CHECKED do
		for j = i + 1, #Layout.CHECKED do
			if Layout.overlap(big[a], big[Layout.CHECKED[j]]) then
				table.insert(clash, a .. "x" .. Layout.CHECKED[j])
			end
		end
	end
	check("touchScale 1.5 ở 844x390 (còn 749x332) không đè nhau", #clash == 0, table.concat(clash, ","))
	for _, size in SIZES do
		local base = Layout.compute({ w = size[1], h = size[2], input = "Touch", band = 58, bandLeft = 215 })
		local moved = Layout.compute({ w = size[1], h = size[2], input = "Touch", band = 58, bandLeft = 215, inward = true })
		local bad = {}
		for i, a in Layout.CHECKED do
			for j = i + 1, #Layout.CHECKED do
				if Layout.overlap(moved[a], moved[Layout.CHECKED[j]]) then
					table.insert(bad, a .. "x" .. Layout.CHECKED[j])
				end
			end
			if a ~= "banner" then
				for name, items in { thuong = base, vaoTrong = moved } do
					if Layout.overlap(items.questSkip, items[a]) then
						table.insert(bad, `boHuongDan({name})x{a}`)
					end
				end
			end
		end
		check(`cụm nút "Vào trong" dời thật, không đè; nút Bỏ hướng dẫn không đè: {size[1]}x{size[2]}`, #bad == 0 and moved.fire.x < base.fire.x and moved.fire.y <= base.fire.y, `{table.concat(bad, ",")} {moved.fire.x} {base.fire.x}`)
	end
end

-- ===== 3. Bảng vừa màn hình điện thoại, nút >= 48 =====
local PHONE_W, PHONE_H = 667 - 16, 375 - 16
local tooBig, tinyButtons = {}, {}
for _, path in clientFiles do
	local text = sourceOf(path)
	for name, w, h in text:gmatch('PanelKit%.window%(gui, "(%w+)", "[%w_]+", (%d+), (%d+), %d+, %d+%)') do
		if tonumber(w) > PHONE_W or tonumber(h) > PHONE_H then
			table.insert(tooBig, `{name} {w}x{h} ({path})`)
		end
	end
	-- Nút viết thẳng kích thước: UiKit.button(... UDim2.fromOffset(w, h) ...) hoặc button(frame, key, Vector2.new(w, h) ...)
	if path:find("Ui/") or path:find("Panel") or path:find("Menu") or path:find("PanelKit") then
		local lineNo = 0
		for line in text:gmatch("[^\n]+") do
			lineNo += 1
			if line:find("UiKit%.button%(") or line:find("[^%w]button%(") or line:find("slot%(") then
				local w, h = line:match("Vector2%.new%((%d+), (%d+)%)")
				if not w then
					w, h = line:match("UiKit%.button%([^%)]-UDim2%.fromOffset%((%d+), (%d+)%)")
				end
				if not w then
					w, h = line:match("UiKit%.button%([^%)]-UDim2%.new%(%d, %-?%d+, 0, (%d+)%)")
					if h then
						w = 48
					end
				end
				if w and h and (tonumber(w) < 48 or tonumber(h) < 48) then
					table.insert(tinyButtons, `{path}:{lineNo} {w}x{h}`)
				end
			end
		end
	end
end
check("mọi bảng của GIAODIEN vừa điện thoại 667x375 không phải thu nhỏ", #tooBig == 0, table.concat(tooBig, "; "))
check("nút viết thẳng kích thước đều >= 48", #tinyButtons == 0, table.concat(tinyButtons, "; "))

-- ===== 4. Assign chỉ ghi khi đổi =====
do
	local writes = 0
	local object = setmetatable({}, { __newindex = function(t, k, v)
		writes += 1
		rawset(t, k, v)
	end })
	local before = Assign.writes
	for _ = 1, 100 do
		Assign.set(object, "Text", "x")
		Assign.set(object, "Visible", true)
	end
	check("Assign.set ghi đúng 1 lần mỗi giá trị", writes == 2 and Assign.writes - before == 2, writes)
end

-- ===== 5. Chạy thật CombatHud trong Roblox giả =====
local H = require("./ui_lib")
local Vector2, UDim2, Color3 = roblox.Vector2, roblox.UDim2, roblox.Color3
local game, root, remotes, replicated, localPlayer = H.game, H.root, H.remotes, H.replicated, H.localPlayer
local newInstance, dataOf, propertySignal, runModule = H.newInstance, H.dataOf, H.propertySignal, H.runModule
local loadedModules, sources, remoteNames, errors = H.loadedModules, H.sources, H.remoteNames, H.errors
localPlayer:SetAttribute("Element", "Fire")
localPlayer:SetAttribute("Species", "FireCommon")
localPlayer:SetAttribute("Level", 12)
localPlayer:SetAttribute("Xp", 40)
localPlayer:SetAttribute("XpNext", 100)
localPlayer:SetAttribute("Hp", 80)
localPlayer:SetAttribute("HpMax", 120)
localPlayer:SetAttribute("Mana", 50)
localPlayer:SetAttribute("ManaMax", 100)
localPlayer:SetAttribute("Stage", 2)
localPlayer:SetAttribute("CompanionSpecies", "IceCommon")
localPlayer:SetAttribute("CompanionStage", 2)
localPlayer:SetAttribute("CompanionLevel", 8)
localPlayer:SetAttribute("Skill1ReadyAt", H.clock + 4)
localPlayer:SetAttribute("Skill2ReadyAt", 0)
localPlayer:SetAttribute("FusionReadyAt", 0)

local presses = {}
loadedModules["src/client/Combat/Combat.luau"] = {
	press = function(action)
		table.insert(presses, "+" .. action)
	end,
	release = function(action)
		table.insert(presses, "-" .. action)
	end,
}
local ok, hudOrErr = pcall(function()
	local hud = runModule(root.Ui.CombatHud)
	local gui = newInstance("ScreenGui")
	gui.Name = "DBBGui"
	dataOf(gui).AbsoluteSize = Vector2.new(844, 390)
	hud.init(gui)
	return { hud = hud, gui = gui }
end)
check("CombatHud nạp và init không lỗi", ok, hudOrErr)
if ok then
	local hud = hudOrErr.hud
	-- Người mới: rồng bé, chưa có rồng phụ ngay từ khung đầu
	localPlayer:SetAttribute("Stage", "Baby")
	localPlayer:SetAttribute("CompanionSpecies", nil)
	pcall(hud.step, 0, { active = true })
	local fresh = hudOrErr.gui.HudDanh
	check("người mới, cảm ứng: ẩn hẳn chiêu 2 và Hợp Hơi", fresh.Skill1.Visible and not fresh.Skill2.Visible and not fresh.Fusion.Visible, "")
	localPlayer:SetAttribute("Stage", "Youth")
	localPlayer:SetAttribute("CompanionSpecies", "IceCommon")
	local stepOk, stepErr = pcall(function()
		for _ = 1, 5 do
			H.clock += 1 / 60
			hud.step(1 / 60, { active = true })
		end
	end)
	check("CombatHud.step chạy 5 khung không lỗi", stepOk, stepErr)
	local before = Assign.writes
	local steady, steadyErr = pcall(function()
		for _ = 1, 120 do
			hud.step(0, { active = true }) -- đồng hồ đứng: không đổi gì thì không được ghi gì
		end
	end)
	check("120 khung đứng yên: HUD không gán thừa", steady and Assign.writes == before, `{steadyErr} writes={Assign.writes - before}`)
	local panel = hudOrErr.gui.HudDanh
	-- Nhiều ngón: giữ phun, bấm chiêu bằng ngón khác, nhả chiêu trước, nhả phun sau
	local one, two = { UserInputType = roblox.Enum.UserInputType.Touch }, { UserInputType = roblox.Enum.UserInputType.Touch }
	local service = game:GetService("UserInputService")
	panel.NutPhun.InputBegan:Fire(one)
	panel.Skill1.InputBegan:Fire(two)
	service.InputEnded:Fire(two)
	service.InputEnded:Fire(one)
	check("hai ngón cùng lúc: mỗi ngón giữ đúng nút của mình", table.concat(presses, " ") == "+Breath +Skill1 -Skill1 -Breath", table.concat(presses, " "))
	-- Tay cầm và bàn phím: chữ trên nút đổi theo kiểu nhập
	local function chips(kind)
		service.PreferredInput = roblox.Enum.PreferredInput[kind]
		propertySignal(service, "PreferredInput"):Fire()
		local list = {}
		for _, name in { "NutPhun", "Skill1", "Skill2", "Fusion" } do
			table.insert(list, if panel[name].Phim.Visible then panel[name].Phim.Text else "-")
		end
		return table.concat(list, " ")
	end
	local pad, keys, touch = chips("Gamepad"), chips("KeyboardAndMouse"), chips("Touch")
	check("nút hiện đúng nút tay cầm, phím, và không hiện khi chạm", pad == "R2 X Y R1" and keys == "E R V X" and touch == "- - - -", `{pad} | {keys} | {touch}`)
	hud.step(0, { active = true, down = true })
	check("ngất: ẩn mọi nút đánh", not (panel.NutPhun.Visible or panel.Skill1.Visible or panel.KinhNghiem.Visible == false), "")
	hud.step(0, { active = true })
	-- Đổi một giá trị thì chỉ vài thuộc tính được ghi
	localPlayer:SetAttribute("Hp", 60)
	local base = Assign.writes
	hud.step(0, { active = true })
	check("máu đổi: chỉ ghi vài thuộc tính (<= 6)", Assign.writes - base <= 6, Assign.writes - base)
	-- Thanh kinh nghiệm: luôn hiện, đúng số; nhận thêm thì chạy tới; lên cấp thì qua vòng mới
	local bar = panel.KinhNghiem
	local function bars()
		local number, level = "", bar.Cap.Text
		for _, item in bar:GetChildren() do
			if item.ClassName == "TextLabel" and item.Name ~= "Cap" then
				number = item.Text
			end
		end
		return number, level
	end
	local function run(seconds)
		for _ = 1, seconds * 60 do
			H.clock += 1 / 60
			hud.step(1 / 60, { active = true })
		end
	end
	local function filled()
		local widest = 0
		for _, item in bar:GetChildren() do
			if item.ClassName == "Frame" and item.ZIndex == 2 then
				widest = item.Size.X.Scale
			end
		end
		return widest
	end
	local number, level = bars()
	check("thanh kinh nghiệm hiện đúng số", bar.Visible and number == "40 / 100 KN" and level == "Cấp 12" and math.abs(filled() - 0.4) < 0.001, `{number} {level} {filled()}`)
	localPlayer:SetAttribute("Xp", 70)
	hud.step(1 / 60, { active = true })
	local held = filled()
	run(3)
	check("nhận kinh nghiệm: phần mới sáng lên rồi thanh mới chạy tới", math.abs(held - 0.4) < 0.001 and math.abs(filled() - 0.7) < 0.001 and bars() == "70 / 100 KN", `{held} {filled()}`)
	localPlayer:SetAttribute("Level", 13)
	localPlayer:SetAttribute("Xp", 10)
	localPlayer:SetAttribute("XpNext", 200)
	run(0.5)
	local _, during = bars()
	run(4)
	local _, after = bars()
	check("lên cấp: thanh chạy hết vòng cũ rồi mới sang cấp mới", during == "Cấp 12" and after == "Cấp 13" and math.abs(filled() - 0.05) < 0.001, `{during} {after} {filled()}`)
	-- Ô Phun: đang phun thì vạch hơi, hết hơi thì quét tối
	hud.step(0, { active = true, breath = { phase = "Firing", ratio = 0.5 } })
	local firing = panel.NutPhun.VongQuay.Visible
	hud.step(0, { active = true, breath = { phase = "Cooling", ratio = 0.5 } })
	check("ô Phun: phun thì sáng, chờ hồi thì quét tối", not firing and panel.NutPhun.VongQuay.Visible, "")
	hud.step(0, { active = true, needMount = true, targetId = "m1" })
	check("cần cưỡi mà có quái trước mặt thì nhắc lên rồng", panel.NhacLenRong.Visible, "")
	hud.step(0, { active = true })
	-- Bàn phím: chiêu chưa mở vẫn hiện, khóa mờ kèm cấp
	chips("KeyboardAndMouse")
	localPlayer:SetAttribute("Stage", "Baby")
	hud.step(0, { active = true })
	check("bàn phím: ô chưa mở thì khóa mờ kèm cấp 20", panel.Skill2.Visible and panel.Skill2.Khoa.Visible and panel.Khay.Visible, "")
	localPlayer:SetAttribute("Stage", "Youth")
	chips("Touch")
	hud.levelUp(13, 3)
	hud.evolved("Youth")
	hud.gainXp(18)
	check("lên cấp, tiến hóa, nhận kinh nghiệm đều có chữ", hudOrErr.gui:FindFirstChild("KhoanhKhac") ~= nil and panel:FindFirstChild("CongKN") ~= nil, "")
	local t0 = os.clock()
	for _ = 1, 2000 do
		hud.step(1 / 60, { active = true })
	end
	print(string.format("       HUD: %.3f ms mỗi khung (lune, Roblox giả chậm hơn thật)", (os.clock() - t0) / 2))
	check("không lỗi ngầm trong coroutine", #errors == 0, errors[1])
end

-- ===== 6. Mọi bảng với hồ sơ thật: mở, đổi trang, đổi ngôn ngữ, đóng =====
do
	local sent = {}
	roblox.implementMethod("RemoteEvent", "FireServer", function(remote, ...)
		table.insert(sent, { name = remote.Name, args = { ... } })
	end)
	roblox.implementMethod("Players", "GetPlayers", function()
		return { localPlayer }
	end)
	local stats = newInstance("Folder")
	stats.Name = "leaderstats"
	for _, name in { "Vảy Vàng", "Tim Rồng" } do
		local value = newInstance("IntValue")
		value.Name = name
		value.Parent = stats
	end
	stats.Parent = localPlayer
	localPlayer:SetAttribute("Nest", 1)
	localPlayer:SetAttribute("Points", 6)
	local function dragon(id, species, level, stage)
		return { id = id, species = species, level = level, xp = 0, nameKey = "", locked = false, zone = 1, stage = stage, stats = { hp = 5, atk = 5, skill = 0, mana = 0 }, autoStats = false, overflowXp = 0, kills = 40, elites = 0 }
	end
	local profile = {
		dragons = { dragon("d1", "FireCommon", 20, 1), dragon("d2", "IceRare", 8, 1) }, mainId = "d1", pity = 3, discovered = { FireCommon = true }, settings = {}, tutorial = {}, saving = true,
		companionId = "d2", items = { LaTre = 12, NhuaThieng = 1 }, seals = {}, bossShards = { MocTinh = 60 }, freeReset = true,
		quests = { active = { m02_purify = 1 }, done = {}, tracked = "m02_purify" }, bossKills = {}, titles = {}, whistleAt = 0,
	}
	local gui = newInstance("ScreenGui")
	local ui = {}
	-- Phần 3D và âm thanh không thuộc bài này: thay bằng module rỗng, hàm nào cũng gọi được
	for _, name in { "DragonPreview", "HatchScene", "RideController", "CinemaCamera", "AudioBridge" } do
		local stub
		stub = setmetatable({ frame = newInstance("Frame") }, { __index = function()
			return function()
				return stub
			end
		end })
		loadedModules[`src/client/{name}.luau`] = stub
	end
	local loaded, loadErr = pcall(function()
		runModule(root.ProfileStore).init()
		for _, name in { "Hud", "MenuBar", "EggPanel", "BookPanel" } do
			ui[name] = runModule(root[name])
			ui[name].init(gui)
		end
		for _, name in { "BossBar", "Notices", "QuestTracker", "DownScreen", "StatPanel", "EvolvePanel", "SealPanel", "MapPanel", "AdminPanel" } do
			ui[name] = runModule(root.Ui[name])
			ui[name].init(gui)
		end
		localPlayer:SetAttribute("IsAdmin", true)
		propertySignal(localPlayer, "attr_IsAdmin"):Fire()
		remotes.ProfileSync.OnClientEvent:Fire(profile)
	end)
	check("mọi bảng nạp và init không lỗi", loaded and #errors == 0, loadErr or errors[1])
	if loaded then
		local Strings, PanelKit = runModule(root.Strings), runModule(root.PanelKit)
		local quest = gui.HudDanh.NhiemVu
		check("ô nhiệm vụ lấy chữ từ QuestText và có tiến độ", quest.Visible and quest:FindFirstChildOfClass("TextLabel").Text == "Thanh tẩy 3 Măng Tinh", quest:FindFirstChildOfClass("TextLabel").Text)
		for _, code in { "vi", "en" } do
			Strings.setLanguage(code)
			for _, name in { "StatPanel", "EvolvePanel", "SealPanel", "MapPanel", "AdminPanel", "EggPanel", "BookPanel" } do
				local ok, err = pcall(ui[name].toggle)
				local raw = {}
				for _, item in gui:GetDescendants() do
					if (item.ClassName == "TextLabel" or item.ClassName == "TextButton") and (item.Text:match("^%u%w+_%w+$") or item.Text:find("%%[sd]")) then
						table.insert(raw, item.Text)
					end
				end
				check(`{name} mở ({code}) không lỗi, không lộ khóa chữ`, ok and #errors == 0 and #raw == 0 and PanelKit.anyOpen(), `{err} {errors[1]} {table.concat(raw, ",")}`)
				PanelKit.close(true)
			end
		end
		local doubled = {}
		for _, item in gui:GetDescendants() do
			local n = 0
			for _, child in item:GetChildren() do
				n += if child.ClassName == "UIScale" then 1 else 0
			end
			if n > 1 then
				table.insert(doubled, item.Name)
			end
		end
		check("không khung nào có hai UIScale (Roblox chỉ dùng một)", #doubled == 0, table.concat(doubled, ","))
		-- Bỏ hướng dẫn: chỉ có trong bước hướng dẫn, hỏi lại một lần, lần hai mới gửi
		local skip = gui.HudDanh.BoHuongDan
		local count0 = #sent
		skip.Activated:Fire()
		local asked = skip.Text
		check("Bỏ hướng dẫn: lần bấm đầu chỉ hỏi lại", skip.Visible and #sent == count0 and asked == Strings.get("SkipTutorialSure"), `{skip.Visible} {asked}`)
		skip.Activated:Fire()
		check("Bỏ hướng dẫn: bấm lần nữa thì gửi lên server", #sent == count0 + 1 and sent[#sent].name == "TrackQuest" and sent[#sent].args[1] == "SkipTutorial", sent[#sent] and sent[#sent].name)
		profile.quests = { active = { m06_level5 = 0 }, done = {}, tracked = "m06_level5" }
		remotes.ProfileSync.OnClientEvent:Fire(profile)
		check("hết hướng dẫn thì nút biến mất", not skip.Visible and quest.Visible, tostring(skip.Visible))
		-- Đổi phím Cưỡi: chữ trên nút đổi theo
		local input = game:GetService("UserInputService")
		input.PreferredInput = roblox.Enum.PreferredInput.KeyboardAndMouse
		propertySignal(input, "PreferredInput"):Fire()
		local chip = gui.NutCuoi.Phim
		local first = chip.Text
		runModule(root.Settings).set("keys", { Ride = "Z" })
		check("đổi phím Cưỡi thì chữ trên nút đổi theo", first == "F" and chip.Text == "Z", `{first} {chip.Text}`)
		runModule(root.Settings).set("keys", {})
		-- Cỡ chữ: lớn tới khi đầy chỗ rồi thôi, chữ đã chật thì giữ cỡ gốc, về 1 là như cũ
		local Settings, UiKit = runModule(root.Settings), runModule(root.UiKit)
		local short = UiKit.label(gui, "abc", 16, Color3.new(), UDim2.fromOffset(100, 22), UDim2.new())
		local long = UiKit.label(gui, "mười hai chữ dài", 16, Color3.new(), UDim2.fromOffset(100, 22), UDim2.new())
		long.TextFits = false
		local before = {}
		for _, item in gui:GetDescendants() do
			if item:IsA("TextLabel") or item:IsA("TextButton") then
				before[item] = item.TextSize
			end
		end
		Settings.set("textScale", 1.4)
		local grew = 0
		for item, size in before do
			grew += if item.TextSize > size then 1 else 0
		end
		check("cỡ chữ 1,4: mọi nhãn lớn lên, nhãn đã chật giữ cỡ gốc", short.TextSize == 22 and long.TextSize == 16 and grew > 20, `{short.TextSize} {long.TextSize} {grew}`)
		short.Text, short.TextFits = "chữ mới dài hơn nhiều", false
		propertySignal(short, "Text"):Fire()
		check("đổi chữ khi đang phóng to thì đo lại", short.TextSize == 16, short.TextSize)
		Settings.set("textScale", 1)
		local off = 0
		for item, size in before do
			off += if item.TextSize ~= size then 1 else 0
		end
		check("cỡ chữ về 1 thì mọi nhãn như cũ", off == 0, off)
		-- Tiến hóa: đủ dòng, rồng còn thiếu thì nút mờ
		ui.EvolvePanel.toggle("d1")
		local body = gui.BangTienHoa.Khung.Than
		check("bảng tiến hóa hiện đủ mọi điều kiện của Balance/Evolution", body.Dong4.Visible and body.Dong4:FindFirstChildOfClass("TextLabel").Text == "Collect Sacred Sap" and not body.TienHoa.Active, body.Dong4:FindFirstChildOfClass("TextLabel").Text)
		PanelKit.close(true)
		-- Chưa có Ấn nào vẫn đổi được 60 Mảnh
		ui.SealPanel.toggle("d1")
		for _, item in gui.BangAn:GetDescendants() do
			if item.ClassName == "TextButton" and item.Text == "Exchange for a Gold seal" and item.Active then
				item.Activated:Fire()
			end
		end
		local last = sent[#sent]
		check("chưa có Ấn vẫn đổi được Mảnh", last and last.name == "ExchangeShards" and last.args[1] == "RenThieng", last and last.name)
		PanelKit.close(true)
		-- Thanh boss cộng phần mình góp từ remote Hits (không tin cậy)
		local mobs = newInstance("Folder")
		mobs.Name = "DBBMobs"
		local boss = newInstance("Configuration")
		boss.Name = "m1"
		for key, value in { Kind = "MocTinh", Hp = 900, HpMax = 1000, Phase = 1 } do
			boss:SetAttribute(key, value)
		end
		boss.Parent = mobs
		mobs.Parent = replicated
		localPlayer:SetAttribute("Area", "SanMocTinh")
		for _ = 1, 3 do -- chạy các luồng đang task.wait
			H.clock += 1
			H.flush()
		end
		remotes.Hits.OnClientEvent:Fire({ { id = "m1", amount = 40 } })
		local mine = ""
		for _, item in gui.HudDanh.ThanhBoss:GetDescendants() do
			if item.ClassName == "TextLabel" and item.Text:find("/3%%") then
				mine = item.Text
			end
		end
		check("thanh boss hiện phần mình góp", gui.HudDanh.ThanhBoss.Visible and mine == "✓ 4.0%/3%", mine)
		check("không lỗi ngầm sau khi dùng mọi bảng", #errors == 0, errors[1])
		local same = nil
		for _, item in gui:GetDescendants() do
			if item:IsA("TextLabel") then
				local low, high = item.Text:match("(%d+)%-(%d+)")
				same = same or (low ~= nil and low == high and item.Text)
			end
		end
		check("khoảng cấp hai đầu bằng nhau thì ghi một số", not same, same)
	end
end

-- Mọi remote mà giao diện gọi hoặc nghe phải có trong Remotes.luau
local unknownRemotes = {}
for _, path in clientFiles do
	local text = sourceOf(path)
	for name in text:gmatch('Net%.fire%("(%w+)"') do
		if not remoteNames[name] then
			table.insert(unknownRemotes, name)
		end
	end
	for name in text:gmatch('Net%.on%("(%w+)"') do
		if not remoteNames[name] then
			table.insert(unknownRemotes, name)
		end
	end
end
table.sort(unknownRemotes)
check("remote giao diện dùng đều có trong Remotes.luau", #unknownRemotes == 0, table.concat(unknownRemotes, ","))

-- Hai đầu của mỗi remote: bên gửi và bên nhận đều phải có thật
do
	local serverText, clientText = {}, {}
	for _, path in walk("src/server", {}) do
		table.insert(serverText, sourceOf(path))
	end
	for _, path in clientFiles do
		table.insert(clientText, sourceOf(path))
	end
	local server, client = table.concat(serverText), table.concat(clientText)
	local function any(text, name, patterns)
		for _, pattern in patterns do
			if text:find((pattern:gsub("@", '"' .. name .. '"'))) then
				return true
			end
		end
		return false
	end
	local names = sources["src/shared/Remotes.luau"]:match("local NAMES = (%b{})")
	local cut = names:find("-- server -> client", 1, true)
	local up, down = { BreathAim = true }, { BreathAims = true, Hits = true, MobMove = true }
	for at, name in names:gmatch('\n%s*()"(%w+)"') do
		(if at < cut then up else down)[name] = true
	end
	local loose = {}
	for name in up do
		if not any(client, name, { "Net%.fire%(@", "get%(@%):FireServer", "get%(@%)\n" }) then
			table.insert(loose, name .. " không ai gửi")
		end
		if not any(server, name, { "%f[%w]on%(@", "get%(@%)", "unreliable%(@%)" }) then
			table.insert(loose, name .. " không ai nhận")
		end
	end
	for name in down do
		if not any(server, name, { "get%(@%):Fire", "unreliable%(@%)", "%f[%w]%w+%(@", "%(%w+, @", "broadcast%(@" }) then
			table.insert(loose, name .. " server không gửi")
		end
		if not any(client, name, { "%.on%(@", "get%(@%)%.OnClientEvent" }) then
			table.insert(loose, name .. " client không nghe")
		end
	end
	table.sort(loose)
	check("mỗi remote có đủ bên gửi và bên nhận", count(up) + count(down) == count(remoteNames) and #loose == 0, table.concat(loose, "; "))
end

for _, name in { "SaveSetting", "UnlockZone", "FusionFired" } do
	check("remote cũ đã gỡ: " .. name, not remoteNames[name])
end
check("nút admin không trùng hình với nút Cài đặt", not sourceOf("src/client/Ui/AdminPanel.luau"):find('UiKit%.icon%(pill, "Gear"'))

print(`ui: {passed} đạt, {failed} lỗi`)
if failed > 0 then
	require("@lune/process").exit(1)
end
