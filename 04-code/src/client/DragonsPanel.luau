--!strict
-- DragonsPanel: bộ sưu tập của tôi: xem, chọn rồng chính, đặt tên, khóa, thả rồng trùng.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DBB.Config)
local Remotes = require(ReplicatedStorage.DBB.Remotes)
local Species = require(ReplicatedStorage.DBB.Species)
local Types = require(ReplicatedStorage.DBB.Types)
local AudioBridge = require(script.Parent.AudioBridge)
local DragonCard = require(script.Parent.DragonCard)
local DragonPreview = require(script.Parent.DragonPreview)
local NamePicker = require(script.Parent.NamePicker)
local Palette = require(script.Parent.Palette)
local PanelKit = require(script.Parent.PanelKit)
local ProfileStore = require(script.Parent.ProfileStore)
local Strings = require(script.Parent.Strings)
local UiKit = require(script.Parent.UiKit)

local DragonsPanel = {}

local player = Players.LocalPlayer
local window: PanelKit.Window
local scroll: ScrollingFrame
local preview: DragonPreview.DragonPreview
local nameLabel: TextLabel
local infoLabel: TextLabel
local mainButton: TextButton
local nameButton: TextButton
local lockButton: TextButton
local releaseButton: TextButton
local selectedId: string? = nil

local function hasTwin(dragon: Types.Dragon): boolean
	local view = ProfileStore.get()
	for _, other in if view then view.dragons else {} do
		if other.id ~= dragon.id and other.species == dragon.species then
			return true
		end
	end
	return false
end

local function setEnabled(button: TextButton, on: boolean)
	button.Active = on
	button.AutoButtonColor = on
	button.TextTransparency = if on then 0 else 0.55
	button.BackgroundTransparency = if on then 0 else 0.5
end

local function refreshDetail()
	local dragon = ProfileStore.dragon(selectedId)
	if not dragon then
		preview:Clear()
		return
	end
	local info = Species.get(dragon.species)
	local isMain = ProfileStore.isMain(dragon)
	local level = ProfileStore.levelOf(dragon)
	preview:Show(dragon.species, level, true)
	nameLabel.Text = ProfileStore.nameOf(dragon)
	infoLabel.Text = `{ProfileStore.speciesName(dragon.species)} · {Strings.get(if info then info.rarity else "Common")}\n`
		.. `{string.format(Strings.get("Level"), level)} · {string.format(Strings.get("Power"), math.floor(ProfileStore.powerOf(dragon) + 0.5))}`
	local half = math.floor(((player:GetAttribute("Level") :: number?) or 1) / 2)
	if not dragon.trained and half > level then
		infoLabel.Text ..= "\n" .. string.format(Strings.get("HalfLevel"), half)
	end
	mainButton.Text = Strings.get(if isMain then "IsMain" else "MakeMain")
	setEnabled(mainButton, not isMain)
	lockButton.Text = Strings.get(if dragon.locked then "Unlocked" else "Lock")
	setEnabled(releaseButton, not isMain and not dragon.locked and hasTwin(dragon))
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

local function refresh()
	local view = ProfileStore.get()
	if not view or not PanelKit.isOpen(window) then
		return
	end
	if not ProfileStore.dragon(selectedId) then
		selectedId = view.mainId
	end
	window.title.Text = `{Strings.get("DragonsTitle")}  {#view.dragons}/{Config.Dragons.Max}`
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
		end
		card.Activated:Connect(function()
			AudioBridge.ui("Click")
			selectedId = dragon.id
			refreshDetail()
		end)
	end
	refreshDetail()
end

local function buildDetail(body: Frame)
	local x = 404
	preview = DragonPreview.new(body, UDim2.fromOffset(264, 158), UDim2.fromOffset(x, 0))
	nameLabel = UiKit.label(body, "", 24, Palette.Brown, UDim2.fromOffset(264, 30), UDim2.fromOffset(x, 162))
	infoLabel = UiKit.label(body, "", 16, Palette.Brown, UDim2.fromOffset(264, 62), UDim2.fromOffset(x, 190))
	infoLabel.TextYAlignment = Enum.TextYAlignment.Top
	local function button(name: string, key: string, size: Vector2, at: Vector2, color: Color3): TextButton
		local new = UiKit.button(body, Strings.get(key), 18, UDim2.fromOffset(size.X, size.Y), UDim2.fromOffset(x + at.X, at.Y), color, Palette.Brown)
		new.Name = name
		return new
	end
	mainButton = button("RongChinh", "MakeMain", Vector2.new(264, 50), Vector2.new(0, 256), Palette.Gold)
	nameButton = button("DatTen", "Rename", Vector2.new(84, 50), Vector2.new(0, 314), Palette.Elements.Wind.light)
	lockButton = button("Khoa", "Lock", Vector2.new(88, 50), Vector2.new(90, 314), Palette.Elements.Ice.light)
	releaseButton = button("Tha", "Release", Vector2.new(80, 50), Vector2.new(184, 314), Palette.Elements.Fire.light)

	mainButton.Activated:Connect(function()
		if selectedId then
			AudioBridge.ui("Click")
			Remotes.get("SelectDragon"):FireServer(selectedId)
		end
	end)
	nameButton.Activated:Connect(function()
		local dragon = ProfileStore.dragon(selectedId)
		if dragon then
			AudioBridge.ui("Open")
			NamePicker.open(window, dragon.nameKey, function(key)
				Remotes.get("NameDragon"):FireServer(dragon.id, key)
			end)
		end
	end)
	lockButton.Activated:Connect(function()
		local dragon = ProfileStore.dragon(selectedId)
		if dragon then
			AudioBridge.ui("Click")
			Remotes.get("LockDragon"):FireServer(dragon.id, not dragon.locked)
		end
	end)
	releaseButton.Activated:Connect(function()
		local dragon = ProfileStore.dragon(selectedId)
		local info = dragon and Species.get(dragon.species)
		if not dragon or not info then
			return
		end
		if dragon.locked or ProfileStore.isMain(dragon) or not hasTwin(dragon) then
			AudioBridge.ui("Error")
			infoLabel.Text = Strings.get(if dragon.locked then "Release_locked" elseif ProfileStore.isMain(dragon) then "Release_main" else "Release_last")
			return
		end
		local xp = Config.Rarity[info.rarity].release * (if dragon.zone > 1 then Config.Dragons.ReleaseZoneFactor ^ (dragon.zone - 1) else 1)
		local who = `{ProfileStore.nameOf(dragon)} ({string.format(Strings.get("Level"), dragon.level)})`
		PanelKit.confirm(window, string.format(Strings.get("ReleaseAsk"), who, xp), function()
			Remotes.get("ReleaseDragon"):FireServer(dragon.id)
		end)
	end)
end

function DragonsPanel.init(gui: ScreenGui)
	window = PanelKit.window(gui, "BangRong", "DragonsTitle", 704, 442)
	scroll = PanelKit.grid(window.body, UDim2.fromOffset(394, 368), UDim2.new(), Vector2.new(86, 104), 9)
	buildDetail(window.body)
	window.onOpen = refresh
	window.onClose = function()
		preview:Clear()
		local cover = (window.body.Parent :: Instance):FindFirstChild("ChonTen")
		if cover then
			cover:Destroy()
		end
	end
	ProfileStore.onChanged(refresh)
	player:GetAttributeChangedSignal("Level"):Connect(function()
		if PanelKit.isOpen(window) then
			refreshDetail()
		end
	end)
end

function DragonsPanel.toggle()
	PanelKit.toggle(window)
end

function DragonsPanel.step(dt: number)
	if PanelKit.isOpen(window) then
		preview:Step(dt)
	end
end

return DragonsPanel
