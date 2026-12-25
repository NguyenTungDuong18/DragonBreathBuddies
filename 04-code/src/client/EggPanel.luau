--!strict
-- EggPanel: bảng ấp trứng: chọn nguyên tố; tỉ lệ và bảo hiểm luôn hiện rõ trước khi trả tiền.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DBB.Config)
local Remotes = require(ReplicatedStorage.DBB.Remotes)
local Species = require(ReplicatedStorage.DBB.Species)
local AudioBridge = require(script.Parent.AudioBridge)
local DragonCard = require(script.Parent.DragonCard)
local HatchScene = require(script.Parent.HatchScene)
local Palette = require(script.Parent.Palette)
local PanelKit = require(script.Parent.PanelKit)
local ProfileStore = require(script.Parent.ProfileStore)
local Strings = require(script.Parent.Strings)
local UiKit = require(script.Parent.UiKit)

local EggPanel = {}

local player = Players.LocalPlayer
local window: PanelKit.Window
local element = Config.Elements[1]
local C = Palette.Ui
local ZONE = 1 -- V2 chỉ còn một loại trứng
local tiles: { [string]: { button: TextButton, stroke: UIStroke } } = {}
local oddsLabels: { [string]: { name: TextLabel, percent: TextLabel } } = {}
local pityLabel: TextLabel
local buyButton: TextButton
local chooseLabel: TextLabel
local oddsRows: { Frame } = {}

local function gold(): number
	local stats = player:FindFirstChild("leaderstats")
	local value = stats and stats:FindFirstChild("Vảy Vàng")
	return if value and value:IsA("IntValue") then value.Value else 0
end

-- Quả được bảo hiểm có tỉ lệ khác, nên phải hiện đúng tỉ lệ của chính quả sắp ấp
local function chanceOf(rarity: string, guaranteed: boolean): number
	if not guaranteed then
		return Config.Rarity[rarity].weight
	elseif Species.rank(rarity) < 4 then
		return 0
	end
	return Config.Rarity[rarity].weight / (Config.Rarity.Legendary.weight + Config.Rarity.Mythic.weight) * 100
end

local function refresh()
	local view = ProfileStore.get()
	if not view or not PanelKit.isOpen(window) then
		return
	end
	for name, tile in tiles do
		local on = name == element
		tile.stroke.Thickness = if on then 4 else 1
		tile.stroke.Color = if on then Palette.of(name).light else C.Line
		tile.button.BackgroundColor3 = C.Row:Lerp(Palette.of(name).dark, if on then 0.6 else 0.25)
	end
	local left = Config.Egg.PityAt - view.pity
	local guaranteed = left <= 1
	pityLabel.Text = if guaranteed then Strings.get("EggPityNow") else string.format(Strings.get("EggPity"), left)
	for rarity, row in oddsLabels do
		local species = Species.idOf(element, rarity)
		row.name.Text = Strings.get(rarity) .. ": " .. (if view.discovered[species] then ProfileStore.speciesName(species) else "???")
		-- %g bỏ số 0 thừa: 60, 3.5, 0.5
		row.percent.Text = string.format("%g%%", math.floor(chanceOf(rarity, guaranteed) * 10 + 0.5) / 10)
	end
	local price = if #view.dragons == 0 then 0 else Config.ZoneStats[ZONE].eggPrice
	buyButton.Text = `{Strings.get("EggBuy")}   {price}`
	local enough = gold() >= price
	UiKit.choose(buyButton, enough)
end

local function buildLeft(body: Frame)
	chooseLabel = UiKit.oneLine(UiKit.title(body, Strings.get("EggChoose"), 20, C.Text, UDim2.new(), UDim2.new()))
	for _, name in Config.Elements do
		local button = UiKit.button(body, "", 18, UDim2.new(), UDim2.new(), C.Row, C.Text)
		button.Name = "Trung" .. name
		UiKit.egg(button, name, UDim2.new(1, -40, 1, -40), UDim2.new(0.5, 0, 0, 6))
		UiKit.icon(button, name, 32, UDim2.fromOffset(6, 6))
		UiKit.outline(UiKit.title(button, Strings.get(name), 20, C.Text, UDim2.new(1, 0, 0, 28), UDim2.new(0, 0, 1, -32)), 1.5)
		tiles[name] = { button = button, stroke = button:FindFirstChildOfClass("UIStroke") :: UIStroke }
		button.Activated:Connect(function()
			AudioBridge.ui("Click")
			element = name
			HatchScene.preload(name)
			refresh()
		end)
	end
end

local function buildRight(body: Frame)
	for _, rarity in Species.RARITIES do
		local row = UiKit.row(body, UDim2.new(), UDim2.new())
		local bar = UiKit.frame(row, UDim2.new(0, 5, 1, -8), UDim2.fromOffset(4, 4), Color3.new(1, 1, 1), 2)
		DragonCard.paint(bar, rarity)
		local name = UiKit.oneLine(UiKit.label(row, "", 16, C.Text, UDim2.new(1, -86, 1, 0), UDim2.fromOffset(18, 0)))
		DragonCard.paintText(name, rarity)
		local percent = UiKit.title(row, "", 18, C.Text, UDim2.new(0, 62, 1, 0), UDim2.new(1, -70, 0, 0))
		percent.TextXAlignment = Enum.TextXAlignment.Right
		oddsLabels[rarity] = { name = name, percent = percent }
		table.insert(oddsRows, row)
	end
	pityLabel = UiKit.label(body, "", 16, C.Gold, UDim2.new(), UDim2.new())
	buyButton = UiKit.button(body, "", 24, UDim2.new(), UDim2.new(), C.Gold, C.Ink)
	buyButton.Name = "Ap"
	UiKit.icon(buyButton, "Gold", 34, UDim2.new(1, -46, 0.5, 0), Vector2.new(0, 0.5))
	buyButton.Activated:Connect(function()
		local view = ProfileStore.get()
		local price = Config.ZoneStats[ZONE].eggPrice
		if view and #view.dragons > 0 and gold() < price then
			AudioBridge.ui("Error")
			pityLabel.Text = Strings.get("NotEnoughGold")
			return
		end
		AudioBridge.ui("Buy")
		Remotes.get("HatchEgg"):FireServer(element, ZONE)
		PanelKit.close(true) -- nhường màn hình cho cảnh nở; bị từ chối thì server gửi lời nhắc
	end)
end

function EggPanel.init(gui: ScreenGui)
	window = PanelKit.window(gui, "BangTrung", "EggTitle", 640, 358, 900, 540)
	buildLeft(window.body)
	buildRight(window.body)
	PanelKit.arrange(window, function(wide)
		local tall = if wide then 468 else 286
		local cell, high = if wide then 196 else 134, if wide then 210 else 122
		UiKit.place(chooseLabel, 0, 0, 2 * cell + 10, 26)
		for i, name in Config.Elements do
			UiKit.place(tiles[name].button, (i - 1) % 2 * (cell + 10) + 3, 32 + (i - 1) // 2 * (high + 10), cell, high)
		end
		local x = 2 * cell + 34
		local room = (if wide then 868 else 608) - x
		for i, row in oddsRows do
			UiKit.place(row, x, 3 + (i - 1) * (if wide then 60 else 37), room, if wide then 50 else 32)
		end
		UiKit.place(pityLabel, x, tall - 102, room, 44)
		UiKit.place(buyButton, x, tall - 54, room, 52)
	end)
	window.onOpen = function()
		refresh()
		HatchScene.preload(element)
	end
	ProfileStore.onChanged(refresh)
	task.spawn(function()
		local value = player:WaitForChild("leaderstats"):WaitForChild("Vảy Vàng") :: IntValue
		value.Changed:Connect(refresh)
	end)
end

function EggPanel.toggle()
	PanelKit.toggle(window)
end

return EggPanel
