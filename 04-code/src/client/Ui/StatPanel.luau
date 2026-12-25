--!strict
-- StatPanel: bảng Rồng mới (gộp DragonsPanel). Hai trang:
--   Chỉ số: mô hình xoay, 4 chỉ số có nút cộng (giữ để cộng nhanh), số trước -> sau, Xác nhận, Hoàn tác, Tự cộng, Tẩy điểm.
--   Bộ rồng: chọn rồng, đặt rồng chính và rồng phụ, tiến hóa, Ấn, đổi tên, khóa, thả.
-- Thiết kế 640x358 để ở màn hình điện thoại 667x375 vẫn không phải thu nhỏ: mọi nút >= 48 điểm.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DBB.Config)
local Species = require(ReplicatedStorage.DBB.Species)
local StatRules = require(ReplicatedStorage.DBB.StatRules)
local Types = require(ReplicatedStorage.DBB.Types)
local AudioBridge = require(script.Parent.Parent.AudioBridge)
local DragonCard = require(script.Parent.Parent.DragonCard)
local DragonPreview = require(script.Parent.Parent.DragonPreview)
local NamePicker = require(script.Parent.Parent.NamePicker)
local Palette = require(script.Parent.Parent.Palette)
local PanelKit = require(script.Parent.Parent.PanelKit)
local ProfileStore = require(script.Parent.Parent.ProfileStore)
local Strings = require(script.Parent.Parent.Strings)
local UiKit = require(script.Parent.Parent.UiKit)
local Data = require(script.Parent.Data)
local Guide = require(script.Parent.Guide)
local Net = require(script.Parent.Net)

local StatPanel = {}

local STATS = StatRules.NAMES
local STAT_KEY: { [string]: string } = { hp = "StatHp", atk = "StatAtk", skill = "StatSkill", mana = "StatMana" }
local STAT_ICON: { [string]: UiKit.Icon } = { hp = "Heart", atk = "Fire", skill = "Storm", mana = "Ice" }
local MAX_POINTS = Config.Stats.Max

local player = Players.LocalPlayer
local window: PanelKit.Window
local pages: { Frame } = {}
local showPage: (number) -> ()
local preview: DragonPreview.DragonPreview
local nameLabel: TextLabel
local infoLabel: TextLabel
local pointsLabel: TextLabel
local autoButton: TextButton
local resetButton: TextButton
local confirmButton: TextButton
local undoButton: TextButton
local rows: { [string]: { value: TextLabel, plus: TextButton, minus: TextButton } } = {}
local scroll: ScrollingFrame
local detailName: TextLabel
local detailInfo: TextLabel
local detailPreview: DragonPreview.DragonPreview
local mainButton: TextButton
local companionButton: TextButton
local evolveButton: TextButton
local sealButton: TextButton
local nameButton: TextButton
local lockButton: TextButton
local releaseButton: TextButton
local message: TextLabel
local selectedId: string? = nil
local pending: Types.Stats = StatRules.empty()
local page = 1
local holdToken = 0

local function pendingCount(): number
	return StatRules.spent(pending)
end

local function pointsOf(dragon: Types.Dragon): number
	return if ProfileStore.isMain(dragon) then Data.points() else StatRules.available(ProfileStore.levelOf(dragon), dragon.stats, Config.Stats)
end

local function selected(): Types.Dragon?
	return ProfileStore.dragon(selectedId)
end

local function clearPending()
	pending = StatRules.empty()
end

local function refreshStats()
	local dragon = selected()
	if not dragon then
		preview:Clear()
		return
	end
	local level = ProfileStore.levelOf(dragon)
	local left = pointsOf(dragon) - pendingCount()
	preview:Show(dragon.species, Config.Growth.Stages[dragon.stage].from, true)
	nameLabel.Text = ProfileStore.nameOf(dragon)
	infoLabel.Text = Strings.format("LevelPower", level, math.floor(ProfileStore.powerOf(dragon) + 0.5))
	pointsLabel.Text = Strings.format("PointsLeft", left)
	pointsLabel.TextColor3 = if left > 0 then Palette.Elements.Fire.dark else Palette.Brown
	local before = Data.preview(dragon, StatRules.empty())
	local after = Data.preview(dragon, pending)
	for _, stat in STATS do
		local row = rows[stat]
		local from, to = (before :: any)[stat], (after :: any)[stat]
		local total = (dragon.stats :: any)[stat] + (pending :: any)[stat]
		local form = if stat == "atk" or stat == "skill" then "%.1f" else "%d" -- sức nhỏ: hiện một số lẻ để một điểm cũng thấy tăng
		row.value.Text = if to ~= from then string.format(form .. " ▲ " .. form, from, to) else string.format(form, from)
		row.value.TextColor3 = if to ~= from then Palette.Elements.Wind.dark else Palette.Brown
		UiKit.enable(row.plus, left > 0 and total < MAX_POINTS)
		row.plus.Text = if total >= MAX_POINTS then "MAX" else "+"
		UiKit.enable(row.minus, (pending :: any)[stat] > 0)
	end
	UiKit.enable(confirmButton, pendingCount() > 0)
	UiKit.enable(undoButton, pendingCount() > 0)
	Strings.bind(autoButton, if dragon.autoStats then "AutoOn" else "AutoOff")
	local profile = Data.profile() :: Types.ProfileView
	Strings.bind(resetButton, if profile.freeReset then "ResetFree" else "ResetCost")
	UiKit.enable(resetButton, (profile.freeReset or (profile.items.SuongQuen or 0) > 0) and StatRules.spent(dragon.stats) > 0)
end

local function sorted(dragons: { Types.Dragon }): { Types.Dragon }
	local list = table.clone(dragons)
	local function score(dragon: Types.Dragon): number
		local info = Species.get(dragon.species)
		return (if ProfileStore.isMain(dragon) then 1e6 else 0) + Species.rank(if info then info.rarity else nil) * 1000 + ProfileStore.levelOf(dragon)
	end
	table.sort(list, function(a: Types.Dragon, b: Types.Dragon)
		local sa, sb = score(a), score(b)
		return if sa == sb then a.id < b.id else sa > sb
	end)
	return list
end

local function refreshDetail()
	local dragon = selected()
	if not dragon then
		detailPreview:Clear()
		return
	end
	local info = Species.get(dragon.species)
	local view = Data.profile() :: Types.ProfileView
	local isMain = ProfileStore.isMain(dragon)
	local level = ProfileStore.levelOf(dragon)
	detailPreview:Show(dragon.species, Config.Growth.Stages[dragon.stage].from, true)
	detailName.Text = ProfileStore.nameOf(dragon)
	detailInfo.Text = `{if ProfileStore.nameOf(dragon) == ProfileStore.speciesName(dragon.species) then "" else ProfileStore.speciesName(dragon.species) .. " · "}{Strings.get(if info then info.rarity else "Common")}\n{Strings.format("LevelPower", level, math.floor(ProfileStore.powerOf(dragon) + 0.5))}`
	Strings.bind(mainButton, if isMain then "MainNow" else "SetMain")
	Strings.bind(companionButton, if view.companionId == dragon.id then "CompanionOff" else "CompanionOn")
	Strings.bind(lockButton, if dragon.locked then "Unlocked" else "Lock")
	UiKit.enable(mainButton, not isMain)
	UiKit.enable(companionButton, not isMain)
	UiKit.enable(evolveButton, dragon.stage < 2)
	UiKit.enable(releaseButton, not isMain and not dragon.locked)
end

-- Khung nâu trong thẻ rồng đang xem
local function highlight()
	for _, card in scroll:GetChildren() do
		local old = card:FindFirstChild("DangXem")
		if old then
			old:Destroy()
		end
	end
	local card = if selectedId then scroll:FindFirstChild(selectedId) else nil
	if card then
		local mark = UiKit.frame(card, UDim2.new(1, -8, 1, -8), UDim2.fromOffset(4, 4), Palette.Brown, 11)
		mark.Name = "DangXem"
		mark.BackgroundTransparency = 1
		UiKit.stroke(mark, Palette.Brown, 3)
	end
end

local function refresh()
	local view = Data.profile() :: Types.ProfileView?
	if not view or not PanelKit.isOpen(window) then
		return
	end
	if not ProfileStore.dragon(selectedId) then
		selectedId = view.mainId
		clearPending()
	end
	window.title.Text = `{Strings.get("StatTitle")}  {#view.dragons}/{Config.Dragons.Max}`
	for _, child in scroll:GetChildren() do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end
	for i, dragon in sorted(view.dragons) do
		local card = DragonCard.new(scroll, {
			species = dragon.species,
			known = true,
			caption = ProfileStore.nameOf(dragon),
			corner = tostring(ProfileStore.levelOf(dragon)),
			locked = dragon.locked,
			order = i,
		})
		card.Name = dragon.id
		if ProfileStore.isMain(dragon) then
			card.BackgroundColor3 = Palette.Gold
		elseif view.companionId == dragon.id then
			card.BackgroundColor3 = Palette.Elements.Wind.light
		end
		card.Activated:Connect(function()
			AudioBridge.ui("Click")
			selectedId = dragon.id
			clearPending()
			highlight()
			refreshDetail()
			refreshStats()
		end)
	end
	highlight()
	refreshDetail()
	refreshStats()
end

local function button(parent: Instance, key: string, size: Vector2, at: Vector2, color: Color3): TextButton
	local new = UiKit.button(parent, "", 17, UDim2.fromOffset(size.X, size.Y), UDim2.fromOffset(at.X, at.Y), color, Palette.Brown)
	Strings.bind(new, key)
	return new
end

-- Giữ nút: cộng ngay một lần, sau 0,35 giây lặp nhanh dần
local function holdable(target: TextButton, step: () -> boolean)
	target.InputBegan:Connect(function(input: InputObject)
		local kind = input.UserInputType
		if kind ~= Enum.UserInputType.Touch and kind ~= Enum.UserInputType.MouseButton1 then
			return
		end
		holdToken += 1
		local token = holdToken
		if not step() then
			return
		end
		AudioBridge.ui("Click")
		task.spawn(function()
			task.wait(0.35)
			local gap = 0.12
			while holdToken == token and target.Active and step() do
				AudioBridge.ui("Click")
				gap = math.max(0.04, gap * 0.9)
				task.wait(gap)
			end
		end)
	end)
	target.InputEnded:Connect(function()
		holdToken += 1
	end)
end

local function addPoint(stat: string, delta: number): boolean
	local dragon = selected()
	if not dragon then
		return false
	end
	local current = (pending :: any)[stat] :: number
	if delta > 0 then
		if pointsOf(dragon) - pendingCount() <= 0 or (dragon.stats :: any)[stat] + current >= MAX_POINTS then
			return false
		end
	elseif current <= 0 then
		return false
	end
	(pending :: any)[stat] = current + delta
	refreshStats()
	return true
end

local function buildStats(frame: Frame)
	preview = DragonPreview.new(frame, UDim2.fromOffset(190, 122), UDim2.new())
	nameLabel = UiKit.label(frame, "", 19, Palette.Brown, UDim2.fromOffset(190, 22), UDim2.fromOffset(0, 126))
	infoLabel = UiKit.label(frame, "", 16, Palette.Brown, UDim2.fromOffset(190, 22), UDim2.fromOffset(0, 150))
	autoButton = button(frame, "AutoOff", Vector2.new(190, 48), Vector2.new(0, 180), Palette.Elements.Wind.light)
	resetButton = button(frame, "ResetCost", Vector2.new(190, 48), Vector2.new(0, 236), Palette.Elements.Fire.light)
	pointsLabel = UiKit.label(frame, "", 19, Palette.Brown, UDim2.fromOffset(408, 24), UDim2.fromOffset(200, 0))
	pointsLabel.TextXAlignment = Enum.TextXAlignment.Left
	for i, stat in STATS do
		local row = UiKit.frame(frame, UDim2.fromOffset(408, 48), UDim2.fromOffset(200, 26 + (i - 1) * 52), Palette.Sand, 12)
		row.Name = stat
		UiKit.icon(row, STAT_ICON[stat], 28, UDim2.fromOffset(8, 10))
		local label = UiKit.label(row, "", 18, Palette.Brown, UDim2.fromOffset(86, 48), UDim2.fromOffset(42, 0))
		Strings.bind(label, STAT_KEY[stat])
		label.TextXAlignment = Enum.TextXAlignment.Left
		local value = UiKit.label(row, "", 18, Palette.Brown, UDim2.fromOffset(120, 48), UDim2.fromOffset(132, 0))
		local minus = UiKit.button(row, "−", 26, UDim2.fromOffset(48, 48), UDim2.fromOffset(256, 0), Palette.Cream, Palette.Brown)
		local plus = UiKit.button(row, "+", 26, UDim2.fromOffset(96, 48), UDim2.fromOffset(310, 0), Palette.Gold, Palette.Brown)
		minus.Name, plus.Name = "Tru", "Cong"
		rows[stat] = { value = value, plus = plus, minus = minus }
		holdable(plus, function()
			return addPoint(stat, 1)
		end)
		holdable(minus, function()
			return addPoint(stat, -1)
		end)
	end
	confirmButton = button(frame, "Confirm", Vector2.new(268, 48), Vector2.new(200, 236), Palette.Elements.Wind.mid)
	undoButton = button(frame, "Undo", Vector2.new(132, 48), Vector2.new(476, 236), Palette.Cream)
	confirmButton.Activated:Connect(function()
		local dragon = selected()
		if dragon and pendingCount() > 0 then
			AudioBridge.ui("Buy")
			Net.fire("SpendPoints", dragon.id, table.clone(pending))
			clearPending()
			refreshStats()
		end
	end)
	undoButton.Activated:Connect(function()
		AudioBridge.ui("Click")
		clearPending()
		refreshStats()
	end)
	autoButton.Activated:Connect(function()
		local dragon = selected()
		if dragon then
			AudioBridge.ui("Click")
			Net.fire("AutoPoints", dragon.id, not dragon.autoStats)
		end
	end)
	resetButton.Activated:Connect(function()
		local dragon = selected()
		if dragon then
			PanelKit.confirm(window, Strings.format("ResetAsk", ProfileStore.nameOf(dragon)), function()
				clearPending()
				Net.fire("ResetPoints", dragon.id)
			end)
		end
	end)
end

local function optionalPanel(name: string): any
	local module = script.Parent:FindFirstChild(name)
	if module and module:IsA("ModuleScript") then
		local ok, result = pcall(require, module)
		if ok then
			return result
		end
	end
	return nil
end

local function buildDragons(frame: Frame)
	scroll = PanelKit.grid(frame, UDim2.fromOffset(196, 286), UDim2.new(), Vector2.new(86, 104), 6)
	detailPreview = DragonPreview.new(frame, UDim2.fromOffset(200, 134), UDim2.fromOffset(208, 0))
	detailName = UiKit.label(frame, "", 20, Palette.Brown, UDim2.fromOffset(196, 28), UDim2.fromOffset(412, 24))
	detailInfo = UiKit.label(frame, "", 16, Palette.Brown, UDim2.fromOffset(196, 66), UDim2.fromOffset(412, 56))
	detailInfo.TextYAlignment = Enum.TextYAlignment.Top
	local function slot(key: string, column: number, row: number, color: Color3): TextButton
		return button(frame, key, Vector2.new(94, 48), Vector2.new(208 + column * 102, 146 + row * 58), color)
	end
	mainButton = slot("SetMain", 0, 0, Palette.Gold)
	companionButton = slot("CompanionOn", 1, 0, Palette.Elements.Wind.light)
	evolveButton = slot("Evolve", 2, 0, Palette.Elements.Fire.light)
	sealButton = slot("Seal", 3, 0, Palette.Elements.Storm.light)
	nameButton = slot("Rename", 0, 1, Palette.Elements.Wind.light)
	lockButton = slot("Lock", 1, 1, Palette.Elements.Ice.light)
	releaseButton = slot("Release", 2, 1, Palette.Elements.Fire.light)
	message = UiKit.label(frame, "", 16, Palette.Brown, UDim2.fromOffset(400, 28), UDim2.fromOffset(208, 257))
	message.TextYAlignment = Enum.TextYAlignment.Top
	message.TextXAlignment = Enum.TextXAlignment.Left
	mainButton.Activated:Connect(function()
		if selectedId then
			AudioBridge.ui("Click")
			Net.fire("SelectDragon", selectedId)
		end
	end)
	companionButton.Activated:Connect(function()
		local view = Data.profile() :: Types.ProfileView?
		if selectedId and view then
			AudioBridge.ui("Click")
			Net.fire("SetCompanion", if view.companionId == selectedId then nil else selectedId)
		end
	end)
	evolveButton.Activated:Connect(function()
		local panel = optionalPanel("EvolvePanel")
		if panel and selectedId then
			panel.toggle(selectedId)
		end
	end)
	sealButton.Activated:Connect(function()
		local panel = optionalPanel("SealPanel")
		if panel and selectedId then
			panel.toggle(selectedId)
		end
	end)
	nameButton.Activated:Connect(function()
		local dragon = selected()
		if dragon then
			AudioBridge.ui("Open")
			NamePicker.open(window, dragon.nameKey, function(key)
				Net.fire("NameDragon", dragon.id, key)
			end)
		end
	end)
	lockButton.Activated:Connect(function()
		local dragon = selected()
		if dragon then
			AudioBridge.ui("Click")
			Net.fire("LockDragon", dragon.id, not dragon.locked)
		end
	end)
	releaseButton.Activated:Connect(function()
		local dragon = selected()
		local info = dragon and Species.get(dragon.species)
		if not dragon or not info then
			return
		end
		if dragon.locked or ProfileStore.isMain(dragon) then
			AudioBridge.ui("Error")
			message.Text = Strings.get(if dragon.locked then "Release_locked" else "Release_main")
			return
		end
		local xp = Config.Rarity[info.rarity].release * (if dragon.zone > 1 then Config.Dragons.ReleaseZoneFactor ^ (dragon.zone - 1) else 1)
		local who = `{ProfileStore.nameOf(dragon)} ({Strings.format("Level", dragon.level)})`
		PanelKit.confirm(window, Strings.format("ReleaseAsk", who, xp), function()
			Net.fire("ReleaseDragon", dragon.id)
		end)
	end)
end

function StatPanel.init(gui: ScreenGui)
	if window then
		return
	end
	window = PanelKit.window(gui, "BangRong", "StatTitle", 640, 358)
	local frameOf = window.overlay:FindFirstChild("Khung") :: Instance
	for i = 1, 2 do
		local frame = Instance.new("Frame")
		frame.Name = "Trang" .. i
		frame.BackgroundTransparency = 1
		frame.Size = UDim2.fromScale(1, 1)
		frame.Parent = window.body
		pages[i] = frame
	end
	showPage = PanelKit.tabs(window, { "TabStats", "TabDragons" }, 132, pages, function(index)
		page = index
	end)
	buildStats(pages[1])
	buildDragons(pages[2])
	window.focus = confirmButton
	window.onOpen = function()
		Guide.mark("statsOpened")
		clearPending()
		selectedId = nil
		showPage(1)
		refresh()
	end
	window.onClose = function()
		preview:Clear()
		detailPreview:Clear()
		clearPending()
		holdToken += 1
		local cover = frameOf:FindFirstChild("ChonTen")
		if cover then
			cover:Destroy()
		end
	end
	ProfileStore.onChanged(refresh)
	for _, name in { "Level", "Points" } do
		player:GetAttributeChangedSignal(name):Connect(function()
			if PanelKit.isOpen(window) then
				refreshStats()
			end
		end)
	end
	Strings.onChanged(function()
		if PanelKit.isOpen(window) then
			refresh()
		end
	end)
end

function StatPanel.toggle()
	PanelKit.toggle(window)
end

function StatPanel.step(dt: number)
	if PanelKit.isOpen(window) then
		(if page == 1 then preview else detailPreview):Step(dt)
	end
end

return StatPanel
