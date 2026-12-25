--!strict
-- SealPanel: Ấn Rồng: túi Ấn, đeo hoặc tháo, ghép 3 lên bậc, đổi Mảnh, so chỉ số trước và sau khi đeo (xanh tăng, đỏ giảm).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AudioBridge = require(script.Parent.Parent.AudioBridge)
local Palette = require(script.Parent.Parent.Palette)
local PanelKit = require(script.Parent.Parent.PanelKit)
local ProfileStore = require(script.Parent.Parent.ProfileStore)
local Strings = require(script.Parent.Parent.Strings)
local Types = require(ReplicatedStorage.DBB.Types)
local UiKit = require(script.Parent.Parent.UiKit)
local Data = require(script.Parent.Data)
local Net = require(script.Parent.Net)

local SealPanel = {}

local TIER_COLOR = { Color3.fromHex("C97B3A"), Color3.fromHex("BFC5CC"), Palette.Gold } -- Đồng, Bạc, Vàng
local STAT_KEY: { [string]: string } = { hp = "StatHp", mana = "StatMana", atk = "StatAtk", skill = "StatSkill", both = "StatBoth" }

local window: PanelKit.Window
local scroll: ScrollingFrame
local nameLabel: TextLabel
local statLabel: TextLabel
local compareLabel: TextLabel
local equipButton: TextButton
local mergeButton: TextButton
local shardLabel: TextLabel
local exchangeButton: TextButton
local dragonId: string? = nil
local selectedId: string? = nil

local function sealOf(id: string?): Types.Seal?
	local view = ProfileStore.get() :: Types.ProfileView?
	if view and id then
		for _, seal in view.seals do
			if seal.id == id then
				return seal
			end
		end
	end
	return nil
end

-- Chưa có Ấn nào thì Mảnh vẫn đổi được: mặc định loại Ấn của boss đầu tiên
local function kindOf(seal: Types.Seal?): string
	return if seal then seal.kind else "RenThieng"
end

local function countSame(seal: Types.Seal): number
	local view = ProfileStore.get() :: Types.ProfileView
	local n = 0
	for _, other in view.seals do
		if other.kind == seal.kind and other.tier == seal.tier then
			n += 1
		end
	end
	return n
end

local function describe(seal: Types.Seal): string
	local info = Data.sealInfo(seal.kind)
	return Strings.format("SealStat", Strings.get(STAT_KEY[info.stat] or "StatHp"), math.floor((info.pct[seal.tier] or 0) * 100 + 0.5))
end

-- Chỉ số trước và sau khi đeo, màu theo tăng giảm kèm mũi tên
local function compare(dragon: Types.Dragon, seal: Types.Seal?): string
	local equipped = sealOf(dragon.sealId)
	local function bonusOf(item: Types.Seal?): { [string]: number }
		local result: { [string]: number } = {}
		if item then
			local info = Data.sealInfo(item.kind)
			local pct = info.pct[item.tier] or 0
			if info.stat == "both" then
				result.atk, result.skill = pct, pct
			else
				result[info.stat] = pct
			end
		end
		return result
	end
	local before, after = Data.preview(dragon, nil, bonusOf(equipped)), Data.preview(dragon, nil, bonusOf(seal))
	local parts: { string } = {}
	for _, stat in { "hp", "mana", "atk", "skill" } do
		local from, to = math.round((before :: any)[stat] * 10) / 10, math.round((after :: any)[stat] * 10) / 10
		if from ~= to then
			local color = if to > from then "#1E9C94" else "#D93A2B"
			table.insert(parts, `{Strings.get(STAT_KEY[stat])} {from} <font color="{color}">{if to > from then "▲" else "▼"} {to}</font>`)
		end
	end
	return if #parts > 0 then table.concat(parts, "   ") else Strings.get("SealNoChange")
end

local function refresh()
	local view = ProfileStore.get() :: Types.ProfileView?
	local dragon = ProfileStore.dragon(dragonId)
	if not view or not dragon or not PanelKit.isOpen(window) then
		return
	end
	window.title.Text = `{Strings.get("SealTitle")}: {ProfileStore.nameOf(dragon)}`
	for _, child in scroll:GetChildren() do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end
	local list = table.clone(view.seals)
	table.sort(list, function(a: Types.Seal, b: Types.Seal)
		return if a.kind == b.kind then a.tier > b.tier else a.kind < b.kind
	end)
	if not sealOf(selectedId) then
		selectedId = dragon.sealId or (if list[1] then list[1].id else nil)
	end
	for i, seal in list do
		local card = Instance.new("TextButton")
		card.Name = seal.id
		card.Text = ""
		card.BackgroundColor3 = if seal.id == selectedId then Palette.Gold else Palette.Sand
		card.BorderSizePixel = 0
		card.LayoutOrder = i
		card.Parent = scroll
		UiKit.corner(card, 12)
		UiKit.stroke(card, TIER_COLOR[seal.tier], 4)
		UiKit.icon(card, "Shield", 34, UDim2.fromScale(0.5, 0.4), Vector2.new(0.5, 0.5))
		for p = 1, seal.tier do -- bậc đếm bằng chấm, không chỉ bằng màu
			local pip = UiKit.frame(card, UDim2.fromOffset(9, 9), UDim2.new(0.5, (p - (seal.tier + 1) / 2) * 13 - 4, 1, -17), TIER_COLOR[seal.tier], -1)
			UiKit.stroke(pip, Palette.Brown, 1)
		end
		if seal.id == dragon.sealId then
			UiKit.icon(card, "Check", 20, UDim2.new(1, -22, 0, 2))
		end
		card.Activated:Connect(function()
			AudioBridge.ui("Click")
			selectedId = seal.id
			refresh()
		end)
	end
	local seal = sealOf(selectedId)
	local worn = seal ~= nil and seal.id == dragon.sealId
	nameLabel.Text = if seal then `{Strings.get("Seal_" .. seal.kind)} · {Strings.get("Tier_" .. seal.tier)}` else Strings.get("SealNone")
	local owner = ""
	for _, other in view.dragons do
		if seal and other.sealId == seal.id and other.id ~= dragon.id then
			owner = " · " .. Strings.format("SealWornBy", ProfileStore.nameOf(other))
		end
	end
	statLabel.Text = if seal then describe(seal) .. owner else ""
	compareLabel.Text = if seal then compare(dragon, if worn then nil else seal) else ""
	Strings.bind(equipButton, if worn then "SealTake" else "SealWear")
	UiKit.enable(equipButton, seal ~= nil)
	local same = if seal then countSame(seal) else 0
	local need = Data.mergeCount()
	mergeButton.Text = Strings.format("SealMerge", math.min(same, need), need)
	UiKit.enable(mergeButton, seal ~= nil and seal.tier < 3 and same >= need)
	-- Mảnh của boss sinh ra loại Ấn đang chọn
	local shards = view.bossShards[Data.sealInfo(kindOf(seal)).boss] or 0
	local cost = Data.shardCost()
	shardLabel.Text = Strings.format("ShardCount", shards, cost)
	UiKit.enable(exchangeButton, shards >= cost)
end

function SealPanel.init(gui: ScreenGui)
	if window then
		return
	end
	window = PanelKit.window(gui, "BangAn", "SealTitle", 600, 330)
	local body = window.body
	scroll = PanelKit.grid(body, UDim2.fromOffset(270, 258), UDim2.new(), Vector2.new(78, 76), 8)
	local x = 282
	nameLabel = UiKit.label(body, "", 20, Palette.Brown, UDim2.fromOffset(286, 26), UDim2.fromOffset(x, 0))
	statLabel = UiKit.label(body, "", 17, Palette.Brown, UDim2.fromOffset(286, 22), UDim2.fromOffset(x, 28))
	compareLabel = UiKit.label(body, "", 16, Palette.Brown, UDim2.fromOffset(286, 44), UDim2.fromOffset(x, 52))
	compareLabel.RichText = true
	equipButton = UiKit.button(body, "", 17, UDim2.fromOffset(140, 48), UDim2.fromOffset(x, 100), Palette.Gold, Palette.Brown)
	mergeButton = UiKit.button(body, "", 16, UDim2.fromOffset(142, 48), UDim2.fromOffset(x + 146, 100), Palette.Elements.Wind.light, Palette.Brown)
	shardLabel = UiKit.label(body, "", 17, Palette.Brown, UDim2.fromOffset(286, 24), UDim2.fromOffset(x, 158))
	exchangeButton = UiKit.button(body, "", 17, UDim2.fromOffset(286, 48), UDim2.fromOffset(x, 186), Palette.Elements.Storm.light, Palette.Brown)
	Strings.bind(exchangeButton, "ShardExchange")
	window.focus = equipButton
	equipButton.Activated:Connect(function()
		local seal = sealOf(selectedId)
		local dragon = ProfileStore.dragon(dragonId)
		if seal and dragon then
			AudioBridge.ui("Buy")
			Net.fire("EquipSeal", dragon.id, if dragon.sealId == seal.id then nil else seal.id)
		end
	end)
	mergeButton.Activated:Connect(function()
		local seal = sealOf(selectedId)
		if seal then
			AudioBridge.ui("Buy")
			Net.fire("MergeSeals", seal.kind, seal.tier)
		end
	end)
	exchangeButton.Activated:Connect(function()
		local seal = sealOf(selectedId)
		AudioBridge.ui("Buy")
		Net.fire("ExchangeShards", kindOf(seal))
	end)
	window.onOpen = refresh
	ProfileStore.onChanged(refresh)
	Strings.onChanged(refresh)
end

function SealPanel.toggle(id: string?)
	local view = ProfileStore.get()
	dragonId = id or (view and view.mainId)
	selectedId = nil
	PanelKit.toggle(window)
end

return SealPanel
