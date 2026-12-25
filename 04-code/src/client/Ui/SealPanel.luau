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

local C = Palette.Ui
local MIN_SLOTS = 12
local TIER_COLOR = { Color3.fromHex("C97B3A"), Color3.fromHex("BFC5CC"), Palette.Ui.Gold } -- Đồng, Bạc, Vàng
local STAT_KEY: { [string]: string } = { hp = "StatHp", mana = "StatMana", atk = "StatAtk", skill = "StatSkill", both = "StatBoth" }

local window: PanelKit.Window
local scroll: ScrollingFrame
local nameLabel: TextLabel
local statLabel: TextLabel
local compareLabel: TextLabel
local equipButton: TextButton
local mergeButton: TextButton
local shardLabel: TextLabel
local shardIcon: ImageLabel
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
			local color = if to > from then "#7DEBAC" else "#FF8C7C"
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
		if child:IsA("GuiObject") then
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
		card.BackgroundColor3 = if seal.id == selectedId then C.Gold:Lerp(C.Row, 0.45) else C.Row
		card.BorderSizePixel = 0
		card.LayoutOrder = i
		card.Parent = scroll
		card.AutoButtonColor = false
		UiKit.corner(card, UiKit.RADIUS)
		UiKit.stroke(card, TIER_COLOR[seal.tier], 2)
		UiKit.feedback(card)
		UiKit.icon(card, "Seal" .. seal.tier, 48, UDim2.fromScale(0.5, 0.4), Vector2.new(0.5, 0.5))
		for p = 1, seal.tier do -- bậc đếm bằng chấm, không chỉ bằng màu
			local pip = UiKit.frame(card, UDim2.fromOffset(9, 9), UDim2.new(0.5, (p - (seal.tier + 1) / 2) * 13 - 4, 1, -17), TIER_COLOR[seal.tier], -1)
			UiKit.stroke(pip, C.Ink, 1)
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
	for i = #list + 1, MIN_SLOTS do -- ô trống: cho thấy còn chỗ để sưu tầm
		local empty = UiKit.row(scroll, UDim2.new(), UDim2.new())
		empty.LayoutOrder = i
		local ghost = UiKit.icon(empty, "Seal1", 48, UDim2.fromScale(0.5, 0.45), Vector2.new(0.5, 0.5))
		ghost.ImageColor3, ghost.ImageTransparency = C.Ink, 0.5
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
	window = PanelKit.window(gui, "BangAn", "SealTitle", 600, 330, 820, 480)
	local body = window.body
	scroll = PanelKit.grid(body, Vector2.new(78, 76), 8)
	nameLabel = UiKit.oneLine(UiKit.title(body, "", 22, C.Text, UDim2.new(), UDim2.new()))
	statLabel = UiKit.oneLine(UiKit.label(body, "", 17, C.Gold, UDim2.new(), UDim2.new()))
	compareLabel = UiKit.label(body, "", 16, C.Text, UDim2.new(), UDim2.new())
	compareLabel.TextXAlignment = Enum.TextXAlignment.Left
	compareLabel.TextYAlignment = Enum.TextYAlignment.Top
	compareLabel.RichText = true
	equipButton = UiKit.button(body, "", 17, UDim2.new(), UDim2.new(), C.Gold, C.Ink)
	mergeButton = UiKit.button(body, "", 17, UDim2.new(), UDim2.new(), C.Good, C.Text)
	shardIcon = UiKit.icon(body, "Shard", 32, UDim2.new())
	shardLabel = UiKit.oneLine(UiKit.label(body, "", 17, C.Text, UDim2.new(), UDim2.new()))
	exchangeButton = UiKit.button(body, "", 17, UDim2.new(), UDim2.new(), C.Cool, C.Text)
	Strings.bind(exchangeButton, "ShardExchange")
	PanelKit.arrange(window, function(wide)
		local tall = if wide then 408 else 258 -- chiều cao thân
		local x = if wide then 400 else 282
		local room = (if wide then 788 else 568) - x
		UiKit.place(scroll, 0, 0, x - 12, tall)
		UiKit.place(nameLabel, x, 0, room, 28)
		UiKit.place(statLabel, x, 28, room, 22)
		UiKit.place(compareLabel, x, 54, room, if wide then 130 else 44)
		local y, half = tall - 158, math.floor((room - 8) / 2)
		UiKit.place(equipButton, x, y, half, 50)
		UiKit.place(mergeButton, x + half + 8, y, half, 50)
		UiKit.place(shardIcon, x, y + 62, 32, 32)
		UiKit.place(shardLabel, x + 40, y + 62, room - 40, 32)
		UiKit.place(exchangeButton, x, y + 106, room, 50)
	end)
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
