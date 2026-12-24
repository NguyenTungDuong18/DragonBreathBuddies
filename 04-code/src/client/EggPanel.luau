--!strict
-- EggPanel: bảng ấp trứng: chọn vùng trứng, nguyên tố; tỉ lệ và bảo hiểm luôn hiện rõ trước khi trả tiền.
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
local zone = 1
local tiles: { [string]: { button: TextButton, stroke: UIStroke } } = {}
local zoneButtons: { { button: TextButton, stroke: UIStroke } } = {}
local oddsLabels: { [string]: { name: TextLabel, percent: TextLabel } } = {}
local pityLabel: TextLabel
local buyButton: TextButton
local zoneInfo: TextLabel

local function zoneOpen(index: number): boolean
	local zoneId = Config.ZoneStats[index].zoneId
	return zoneId == nil or player:GetAttribute("Zone_" .. zoneId) == true
end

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
		tile.stroke.Thickness = if name == element then 6 else 2
		tile.stroke.Color = if name == element then Palette.of(name).dark else Palette.Brown
	end
	for index, item in zoneButtons do
		local open = zoneOpen(index)
		item.stroke.Thickness = if index == zone then 5 else 2
		item.button.BackgroundColor3 = if not open then Palette.Sand elseif index == zone then Palette.Gold else Palette.Cream
		item.button.TextTransparency = if open then 0 else 0.45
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
	local stats = Config.ZoneStats[zone]
	zoneInfo.Text = if zone > 1 then string.format(Strings.get("EggZone2Info"), tostring(stats.eggPower)) else ""
	local price = if #view.dragons == 0 then 0 else stats.eggPrice
	buyButton.Text = `{Strings.get("EggBuy")}   {price}`
	local enough = gold() >= price
	buyButton.BackgroundColor3 = if enough then Palette.Gold else Palette.Sand
	buyButton.TextTransparency = if enough then 0 else 0.4
end

local function buildLeft(body: Frame)
	UiKit.label(body, Strings.get("EggChoose"), 19, Palette.Brown, UDim2.fromOffset(270, 26), UDim2.fromOffset(0, 0))
	for i, name in Config.Elements do
		local colors = Palette.of(name)
		local x, y = (i - 1) % 2, math.floor((i - 1) / 2)
		local button = UiKit.button(body, "", 18, UDim2.fromOffset(128, 118), UDim2.fromOffset(x * 140 + 3, 32 + y * 130), colors.core, colors.ink)
		button.Name = "Trung" .. name
		local egg = Instance.new("Frame")
		egg.BackgroundTransparency = 1
		egg.Size = UDim2.fromOffset(76, 76)
		egg.Position = UDim2.fromOffset(26, 6)
		egg.Parent = button
		UiKit.egg(egg, colors.light, colors.dark, colors.mid)
		UiKit.icon(button, name :: UiKit.Icon, 28, UDim2.fromOffset(6, 6))
		UiKit.label(button, Strings.get(name), 19, colors.ink, UDim2.new(1, 0, 0, 28), UDim2.new(0, 0, 1, -32))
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
	local x = 296
	for index = 1, #Config.ZoneStats do
		local button = UiKit.button(body, Strings.get("EggZone" .. index), 18, UDim2.fromOffset(136, 48), UDim2.fromOffset(x + (index - 1) * 146, 0), Palette.Cream, Palette.Brown)
		button.Name = "VungTrung" .. index
		zoneButtons[index] = { button = button, stroke = button:FindFirstChildOfClass("UIStroke") :: UIStroke }
		button.Activated:Connect(function()
			if zoneOpen(index) then
				AudioBridge.ui("Click")
				zone = index
			else
				AudioBridge.ui("Error")
				zoneInfo.Text = Strings.get("EggZone2Locked")
				return
			end
			refresh()
		end)
	end
	zoneInfo = UiKit.label(body, "", 16, Palette.Brown, UDim2.fromOffset(282, 22), UDim2.fromOffset(x, 52))
	for i, rarity in Species.RARITIES do
		local row = UiKit.frame(body, UDim2.fromOffset(282, 28), UDim2.fromOffset(x, 46 + i * 31), Color3.new(1, 1, 1), 9)
		DragonCard.paint(row, rarity)
		UiKit.stroke(row, Palette.Brown, 1.5)
		local name = UiKit.label(row, "", 16, Palette.Brown, UDim2.new(1, -72, 1, 0), UDim2.fromOffset(10, 0))
		name.TextXAlignment = Enum.TextXAlignment.Left
		local percent = UiKit.label(row, "", 18, Palette.Brown, UDim2.fromOffset(62, 28), UDim2.new(1, -68, 0, 0))
		percent.TextXAlignment = Enum.TextXAlignment.Right
		oddsLabels[rarity] = { name = name, percent = percent }
	end
	pityLabel = UiKit.label(body, "", 16, Palette.Brown, UDim2.fromOffset(282, 42), UDim2.fromOffset(x, 234))
	buyButton = UiKit.button(body, "", 24, UDim2.fromOffset(282, 58), UDim2.fromOffset(x, 280), Palette.Gold, Palette.Brown)
	buyButton.Name = "Ap"
	UiKit.icon(buyButton, "Gold", 34, UDim2.new(1, -46, 0.5, 0), Vector2.new(0, 0.5))
	buyButton.Activated:Connect(function()
		local view = ProfileStore.get()
		local price = Config.ZoneStats[zone].eggPrice
		if view and #view.dragons > 0 and gold() < price then
			AudioBridge.ui("Error")
			pityLabel.Text = Strings.get("NotEnoughGold")
			return
		end
		AudioBridge.ui("Buy")
		Remotes.get("HatchEgg"):FireServer(element, zone)
		PanelKit.close(true) -- nhường màn hình cho cảnh nở; bị từ chối thì server gửi lời nhắc
	end)
end

function EggPanel.init(gui: ScreenGui)
	window = PanelKit.window(gui, "BangTrung", "EggTitle", 624, 424)
	buildLeft(window.body)
	buildRight(window.body)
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
