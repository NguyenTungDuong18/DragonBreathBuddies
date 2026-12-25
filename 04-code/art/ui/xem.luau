-- Dựng giao diện THẬT trong Roblox giả rồi xuất cây ra JSON cho art/ui/xem.py vẽ thành ảnh duyệt (không cần Studio).
--   tools/lune.exe run art/ui/xem <rộng> <cao> <Touch|KeyboardAndMouse|Gamepad> <thư mục ra> [vi|en]
-- Rộng, cao là vùng chơi trừ dải thanh Roblox 58. Mỗi cảnh một file <tên>.json.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox")
local H = require("../../tests/ui_lib")

local width, height, input, out, language = tonumber(process.args[1]), tonumber(process.args[2]), process.args[3], process.args[4], process.args[5] or "vi"
local Vector2 = roblox.Vector2
local player, root = H.localPlayer, H.root

game = H.game
local service = game:GetService("UserInputService")
service.PreferredInput = roblox.Enum.PreferredInput[input]
game:GetService("GuiService").TopbarInset = roblox.Rect.new(215, 0, width, 58)
roblox.implementMethod("Players", "GetPlayers", function()
	return { player }
end)
roblox.implementMethod("RemoteEvent", "FireServer", function() end)

for name, value in {
	Element = "Fire", Species = "FireEpic", Level = 12, Xp = 340, XpNext = 820, Hp = 212, HpMax = 283, Mana = 64, ManaMax = 105, Stage = "Baby", Points = 12, Nest = 1,
	CompanionSpecies = "WindRare", CompanionStage = "Baby", CompanionLevel = 9, BreathReadyAt = 0, BreathEndsAt = 0, Skill1ReadyAt = 0, Skill2ReadyAt = 0, FusionReadyAt = 0, Area = "Plaza",
} do
	player:SetAttribute(name, value)
end
local stats = H.newInstance("Folder")
stats.Name = "leaderstats"
for name, amount in { ["Vảy Vàng"] = 1250, ["Tim Rồng"] = 7 } do
	local value = H.newInstance("IntValue")
	value.Name, value.Value, value.Parent = name, amount, stats
end
stats.Parent = player

local cooldowns = { Skill1 = 1, Skill2 = 1, Fusion = 1 }
H.loadedModules["src/client/Combat/Combat.luau"] = {
	press = function() end, release = function() end, cooldown = function(name) return cooldowns[name] end,
}
for _, name in { "HatchScene", "RideController", "CinemaCamera", "AudioBridge", "DragonFactory" } do
	local stub
	stub = setmetatable({}, { __index = function(_, key)
		return function()
			return if key == "isReady" or key == "isPlaying" or key == "isActive" then false elseif key == "abGet" then "A" elseif key == "abGroups" then { "Roar", "Wind" } else stub
		end
	end })
	H.loadedModules[`src/client/{name}.luau`] = stub
end

local function dragon(id, species, level, stage)
	return { id = id, species = species, level = level, xp = 0, nameKey = "", locked = id == "d3", zone = 1, stage = stage, stats = { hp = 14, atk = 9, skill = 4, mana = 1 }, autoStats = false, overflowXp = 0, kills = 61, elites = 1 }
end
local profile = {
	dragons = { dragon("d1", "FireEpic", 12, 1), dragon("d2", "WindRare", 9, 1), dragon("d3", "IceLegendary", 22, 2), dragon("d4", "StormMythic", 31, 2), dragon("d5", "FireCommon", 4, 1), dragon("d6", "WindLegendary", 1, 1), dragon("d7", "IceCommon", 2, 1), dragon("d8", "StormEpic", 7, 1) },
	mainId = "d1", companionId = "d2", pity = 3, settings = {}, tutorial = { Breath = true, Skill1 = true, Points = true, Map = true }, saving = true, items = { LaTre = 12, NhuaThieng = 1, SuongQuen = 1 },
	discovered = { FireEpic = true, WindRare = true, IceLegendary = true, StormMythic = true, FireCommon = true, WindLegendary = true, IceCommon = true, StormEpic = true },
	seals = { { id = "s1", kind = "RenThieng", tier = 3 }, { id = "s2", kind = "RenThieng", tier = 1 }, { id = "s3", kind = "RenThieng", tier = 1 }, { id = "s4", kind = "RenThieng", tier = 2 } }, bossShards = { MocTinh = 42 },
	freeReset = false, quests = { active = { m02_purify = 1 }, done = {}, tracked = "m02_purify" }, bossKills = { MocTinh = 2 }, titles = {}, whistleAt = 0,
}
profile.dragons[1].sealId = "s2"

local gui = H.newInstance("ScreenGui")
gui.Name = "DBBGui"
gui.AbsoluteSize = Vector2.new(width, height)
local ui = {}
H.runModule(root.ProfileStore).init()
for _, name in { "MenuBar", "Hud", "SettingsPanel", "EggPanel", "BookPanel", "ElementPicker" } do
	ui[name] = H.runModule(root[name])
	ui[name].init(gui)
end
for _, name in { "CombatHud", "BossBar", "Notices", "QuestTracker", "DownScreen", "StatPanel", "EvolvePanel", "SealPanel", "MapPanel", "AdminPanel" } do
	ui[name] = H.runModule(root.Ui[name])
	ui[name].init(gui)
end
H.runModule(root.Strings).setLanguage(language)
H.remotes.ProfileSync.OnClientEvent:Fire(profile)

local PROPS = {
	GuiObject = { "Size", "Position", "AnchorPoint", "Rotation", "ZIndex", "LayoutOrder", "BackgroundColor3", "BackgroundTransparency", "ClipsDescendants", "SizeConstraint", "AutomaticSize" },
	TextLabel = { "Text", "TextColor3", "TextSize", "TextXAlignment", "TextYAlignment", "TextWrapped", "TextTransparency", "TextTruncate", "RichText" },
	ImageLabel = { "ImageColor3", "ImageTransparency", "ImageRectOffset", "ImageRectSize", "ScaleType" },
	UIStroke = { "Color", "Thickness", "Transparency", "ApplyStrokeMode" },
	UIGradient = { "Color", "Transparency", "Rotation" },
	UICorner = { "CornerRadius" }, UIScale = { "Scale" },
	UIPadding = { "PaddingLeft", "PaddingRight", "PaddingTop", "PaddingBottom" },
	UIListLayout = { "FillDirection", "HorizontalAlignment", "Padding", "SortOrder" },
	UIGridLayout = { "CellSize", "CellPadding" },
}
PROPS.TextButton, PROPS.TextBox = PROPS.TextLabel, PROPS.TextLabel
local function plain(value)
	local kind = typeof(value)
	if kind == "UDim2" then
		return { value.X.Scale, value.X.Offset, value.Y.Scale, value.Y.Offset }
	elseif kind == "UDim" then
		return { value.Scale, value.Offset }
	elseif kind == "Vector2" then
		return { value.X, value.Y }
	elseif kind == "Color3" then
		return { value.R, value.G, value.B }
	elseif kind == "EnumItem" then
		return value.Name
	elseif kind == "ColorSequence" then
		local list = {}
		for _, key in value.Keypoints do
			table.insert(list, { key.Time, key.Value.R, key.Value.G, key.Value.B })
		end
		return list
	elseif kind == "NumberSequence" then
		local list = {}
		for _, key in value.Keypoints do
			table.insert(list, { key.Time, key.Value })
		end
		return list
	end
	return value
end
local function dump(item)
	if item:IsA("GuiObject") and not item.Visible then
		return nil
	end
	local node = { class = item.ClassName, name = item.Name, kids = {} }
	for class, props in PROPS do
		if item:IsA(class) then
			for _, name in props do
				node[name] = plain(item[name])
			end
		end
	end
	if item:IsA("TextLabel") or item:IsA("TextButton") or item:IsA("TextBox") then
		node.Font = item.FontFace.Family
	end
	for _, child in item:GetChildren() do
		local kid = dump(child)
		if kid then
			table.insert(node.kids, kid)
		end
	end
	return node
end
local function save(name)
	for _, message in H.errors do
		error(name .. ": " .. message)
	end
	fs.writeFile(`{out}/{name}.json`, serde.encode("json", { w = width, h = height, root = dump(gui) }))
end
local function wait(seconds)
	H.clock += seconds
	H.flush()
end
local view = { active = true, targetId = "m1" }
local function frames(count)
	for _ = 1, count do
		H.clock += 1 / 60
		ui.Hud.step({ now = H.clock, element = "Fire", active = true, riding = view.riding == true, mounting = false, dt = 1 / 60, canRide = view.canRide == true })
		ui.CombatHud.step(1 / 60, view)
	end
end

-- 1. Người mới, rồng bé
frames(3)
save("hud-moi")
-- 2. Đang đánh: phun, chiêu 1 hồi, chiêu 2 thiếu mana, vừa nhận kinh nghiệm, có boss
player:SetAttribute("Level", 24)
player:SetAttribute("Stage", "Youth")
player:SetAttribute("CompanionStage", "Youth")
player:SetAttribute("CompanionLevel", 21)
player:SetAttribute("Mana", 28)
player:SetAttribute("Skill1ReadyAt", H.clock + 3.9)
player:SetAttribute("BreathEndsAt", H.clock + 1.6)
cooldowns.Skill1, view.riding, view.canRide = 0.35, true, true
view.breath = { phase = "Firing", ratio = 0.64 }
frames(60)
player:SetAttribute("Xp", 512)
local mobs = H.newInstance("Folder")
mobs.Name = "DBBMobs"
local boss = H.newInstance("Configuration")
boss.Name = "m1"
for key, value in { Kind = "MocTinh", Hp = 620, HpMax = 1000, Phase = 2 } do
	boss:SetAttribute(key, value)
end
boss.Parent = mobs
mobs.Parent = H.replicated
player:SetAttribute("Area", "SanMocTinh")
wait(1)
H.remotes.Hits.OnClientEvent:Fire({ { id = "m1", amount = 22 } })
frames(6)
save("hud-danh")
-- 3. Hơi đang hồi, chưa cưỡi, băng rôn
view.breath, view.riding, view.needMount = { phase = "Cooling", ratio = 0.45 }, false, true
player:SetAttribute("BreathReadyAt", H.clock + 1.1)
player:SetAttribute("Hp", 60)
frames(4)
save("hud-can-cuoi")
-- 4. Lên cấp, tiến hóa
view.needMount = false
ui.CombatHud.levelUp(10, 3)
save("len-cap")
ui.CombatHud.evolved("Youth")
save("tien-hoa-chu")
wait(4)
wait(4)
ui.Notices.show({ title = "Mộc Tinh đã xuất hiện!", color = roblox.Color3.fromHex("DE3F3F"), seconds = 12, priority = 9, button = { key = "GoThere", run = function() end } })
frames(2)
save("bang-ron")
H.remotes.PlayerDown.OnClientEvent:Fire({ userId = player.UserId, by = "TreTramDot", untilAt = H.clock + 5.4 })
frames(1)
save("bi-ha")
H.remotes.PlayerUp.OnClientEvent:Fire({ userId = player.UserId })
ui.Notices.clear()
-- 5. Các bảng
local PanelKit = H.runModule(root.PanelKit)
player:SetAttribute("IsAdmin", true)
H.propertySignal(player, "attr_IsAdmin"):Fire()
local function press(path)
	path.Activated:Fire()
end
for _, item in {
	{ "bang-rong", ui.StatPanel }, { "bang-trung", ui.EggPanel }, { "bang-tien-hoa", ui.EvolvePanel }, { "bang-an", ui.SealPanel }, { "bang-ban-do", ui.MapPanel },
	{ "bang-so-tay", ui.BookPanel }, { "bang-cai-dat", ui.SettingsPanel }, { "bang-admin", ui.AdminPanel },
} do
	item[2].toggle()
	save(item[1])
	if item[1] == "bang-rong" then
		press(gui.BangRong.Khung.Trang.Tab2)
		save("bang-rong-2")
	elseif item[1] == "bang-so-tay" then
		press(gui.BangSoTay.Khung.Trang.Tab2)
		save("bang-so-tay-2")
	end
	PanelKit.close(true)
end
profile.dragons = {}
H.remotes.ProfileSync.OnClientEvent:Fire(profile)
save("chon-trung")
