--!strict
-- BookPanel: Sổ Tay Rồng, ba trang: Loài (4 hệ x 5 độ hiếm, loài chưa gặp chỉ hiện bóng), Quái, Boss.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DBB.Config)
local Items = require(ReplicatedStorage.DBB.Balance.Items)
local Mobs = require(ReplicatedStorage.DBB.Balance.Mobs)
local Species = require(ReplicatedStorage.DBB.Species)
local Types = require(ReplicatedStorage.DBB.Types)
local AudioBridge = require(script.Parent.AudioBridge)
local DragonCard = require(script.Parent.DragonCard)
local DragonPreview = require(script.Parent.DragonPreview)
local Palette = require(script.Parent.Palette)
local PanelKit = require(script.Parent.PanelKit)
local ProfileStore = require(script.Parent.ProfileStore)
local Strings = require(script.Parent.Strings)
local UiKit = require(script.Parent.UiKit)
local Data = require(script.Parent.Ui.Data)

local BookPanel = {}

local MOBS = { "MangTinh", "CuMoc", "TreGay", "TreTramDot" }
local BOSSES = { "MocTinh", "NguTinh", "TrauDa", "ChanTinh", "HoTinh", "DaiBang" } -- thứ tự theo vùng (06 mục 6)
local SEAL_OF_BOSS: { [string]: string } = {}
for kind, seal in Items.seals do
	SEAL_OF_BOSS[seal.boss] = kind
end

local window: PanelKit.Window
local pages: { Frame } = {}
local tabs: { TextButton } = {}
local scroll: ScrollingFrame
local preview: DragonPreview.DragonPreview
local nameLabel: TextLabel
local infoLabel: TextLabel
local progressLabel: TextLabel
local progressFill: Frame
local mobList: ScrollingFrame
local bossList: ScrollingFrame
local selected = Species.list[1].id
local page = 1

-- Xem được cả ba giai đoạn để trẻ biết rồng sẽ lớn thế nào
local stageLevel = 1
local stageButtons: { [number]: TextButton } = {}

local function refreshDetail()
	local view = ProfileStore.get()
	local info = Species.get(selected)
	if not view or not info then
		return
	end
	local known = view.discovered[selected] == true
	preview:Show(selected, stageLevel, known)
	nameLabel.Text = if known then ProfileStore.speciesName(selected) else "???"
	infoLabel.Text = `{Strings.get(info.rarity)} · {Strings.get(info.element)}\n`
		.. (if known then Strings.format("Power", info.basePower) else Strings.format("BookHint", Strings.get(info.element)))
	for level, button in stageButtons do
		button.Visible = known
		button.BackgroundColor3 = if level == stageLevel then Palette.Gold else Palette.Sand
	end
end

local function clearList(list: ScrollingFrame)
	for _, child in list:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
end

-- Một dòng của danh sách quái hoặc boss: hình, tên, ghi chú, và dòng phụ bên phải
local function listRow(list: ScrollingFrame, order: number, title: string, note: string, right: string, known: boolean)
	local row = UiKit.frame(list, UDim2.new(1, -12, 0, 56), UDim2.new(), if known then Palette.Sand else Palette.Cream, 12)
	row.LayoutOrder = order
	UiKit.stroke(row, Palette.Brown, 2)
	UiKit.icon(row, if known then "Shield" else "Lock", 32, UDim2.fromOffset(10, 12))
	local name = UiKit.label(row, title, 19, Palette.Brown, UDim2.new(1, -220, 0, 26), UDim2.fromOffset(52, 3))
	name.TextXAlignment = Enum.TextXAlignment.Left
	local sub = UiKit.label(row, note, 16, Palette.Brown, UDim2.new(1, -220, 0, 22), UDim2.fromOffset(52, 29))
	sub.TextXAlignment = Enum.TextXAlignment.Left
	sub.TextTruncate = Enum.TextTruncate.AtEnd
	sub.TextWrapped = false
	local extra = UiKit.label(row, right, 16, Palette.Brown, UDim2.fromOffset(160, 56), UDim2.new(1, -168, 0, 0))
	extra.TextXAlignment = Enum.TextXAlignment.Right
end

local function dropsOf(kind: string): string
	local names: { string } = {}
	for _, drop in Items.mobDrops[kind] or {} do
		table.insert(names, Strings.get("Item_" .. drop.id))
	end
	return if #names > 0 then Strings.format("Drops", table.concat(names, ", ")) else ""
end

local function refreshLists(view: Types.ProfileView)
	clearList(mobList)
	for i, kind in MOBS do
		local mob = (Mobs :: any)[kind]
		listRow(mobList, i, Data.mobName(kind), Strings.format("MobLevels", mob.level.min, mob.level.max) .. "  " .. dropsOf(kind), Strings.get(if mob.tier == "elite" then "TierElite" else "TierNormal"), true)
	end
	clearList(bossList)
	for i, boss in BOSSES do
		local live = (Mobs :: any)[boss] ~= nil
		local kills = view.bossKills[boss] or 0
		local seal = SEAL_OF_BOSS[boss]
		listRow(
			bossList,
			i,
			if live then Data.mobName(boss) else "???",
			if live and seal then Strings.format("DropsSeal", Strings.get("Seal_" .. seal)) else Strings.get("ComingSoon"),
			if live then Strings.format("BossKills", kills) else "",
			live
		)
	end
end

local function refresh()
	local view = ProfileStore.get()
	if not view or not PanelKit.isOpen(window) then
		return
	end
	for _, child in scroll:GetChildren() do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end
	local found = 0
	for i, info in Species.list do
		local known = view.discovered[info.id] == true
		if known then
			found += 1
		end
		local card = DragonCard.new(scroll, {
			species = info.id,
			known = known,
			caption = if known then Strings.pick(info.name) else "???",
			order = i,
		})
		card.Activated:Connect(function()
			AudioBridge.ui("Click")
			selected = info.id
			refreshDetail()
		end)
	end
	progressLabel.Text = Strings.format("BookProgress", found, #Species.list)
	progressFill.Size = UDim2.new(found / #Species.list, -6 * found / #Species.list, 1, -6)
	refreshDetail()
	refreshLists(view)
end

local function showPage(index: number)
	page = index
	for i, frame in pages do
		frame.Visible = i == index
	end
	for i, tab in tabs do
		tab.BackgroundColor3 = if i == index then Palette.Gold else Palette.Sand
	end
end

local function newList(parent: Instance): ScrollingFrame
	local list = PanelKit.grid(parent, UDim2.fromScale(1, 1), UDim2.new(), Vector2.new(0, 0), 6)
	local grid = list:FindFirstChildOfClass("UIGridLayout")
	if grid then
		grid:Destroy()
	end
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	return list
end

function BookPanel.init(gui: ScreenGui)
	window = PanelKit.window(gui, "BangSoTay", "BookTitle", 640, 358)
	local frameOf = window.overlay:FindFirstChild("Khung") :: Instance
	for i, key in { "TabSpecies", "TabMobs", "TabBosses" } do
		local tab = UiKit.button(frameOf, "", 17, UDim2.fromOffset(104, 48), UDim2.fromOffset(150 + (i - 1) * 110, 5), Palette.Sand, Palette.Brown)
		Strings.bind(tab, key)
		tab.Name = "Tab" .. i
		tab.Activated:Connect(function()
			AudioBridge.ui("Click")
			showPage(i)
		end)
		tabs[i] = tab
		local frame = Instance.new("Frame")
		frame.Name = "Trang" .. i
		frame.BackgroundTransparency = 1
		frame.Size = UDim2.fromScale(1, 1)
		frame.Parent = window.body
		pages[i] = frame
	end
	local body = pages[1]
	scroll = PanelKit.grid(body, UDim2.fromOffset(330, 286), UDim2.new(), Vector2.new(98, 104), 8)
	local x = 342
	preview = DragonPreview.new(body, UDim2.fromOffset(266, 116), UDim2.fromOffset(x, 0))
	nameLabel = UiKit.label(body, "", 22, Palette.Brown, UDim2.fromOffset(266, 28), UDim2.fromOffset(x, 120))
	infoLabel = UiKit.label(body, "", 16, Palette.Brown, UDim2.fromOffset(266, 44), UDim2.fromOffset(x, 148))
	for i, stage in Config.Growth.Stages do
		local button = UiKit.button(body, "", 17, UDim2.fromOffset(84, 48), UDim2.fromOffset(x + (i - 1) * 91, 194), Palette.Sand, Palette.Brown)
		Strings.bind(button, "Level", stage.from)
		stageButtons[stage.from] = button
		button.Activated:Connect(function()
			AudioBridge.ui("Click")
			stageLevel = stage.from
			refreshDetail()
		end)
	end
	progressLabel = UiKit.label(body, "", 17, Palette.Brown, UDim2.fromOffset(266, 24), UDim2.fromOffset(x, 246))
	local bar = UiKit.frame(body, UDim2.fromOffset(266, 20), UDim2.fromOffset(x, 270), Palette.Brown, -1)
	progressFill = UiKit.frame(bar, UDim2.new(0, 0, 1, -6), UDim2.fromOffset(3, 3), Palette.Gold, -1)
	mobList = newList(pages[2])
	bossList = newList(pages[3])
	window.onOpen = function()
		showPage(1)
		refresh()
	end
	window.onClose = function()
		preview:Clear()
	end
	ProfileStore.onChanged(refresh)
	Strings.onChanged(refresh)
end

function BookPanel.toggle()
	PanelKit.toggle(window)
end

function BookPanel.step(dt: number)
	if PanelKit.isOpen(window) and page == 1 then
		preview:Step(dt)
	end
end

return BookPanel
