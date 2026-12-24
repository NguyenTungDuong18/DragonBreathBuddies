--!strict
-- BookPanel: Sổ Tay Rồng: 4 hàng nguyên tố x 5 cột độ hiếm. Loài chưa gặp chỉ hiện bóng.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DBB.Config)
local Species = require(ReplicatedStorage.DBB.Species)
local AudioBridge = require(script.Parent.AudioBridge)
local DragonCard = require(script.Parent.DragonCard)
local DragonPreview = require(script.Parent.DragonPreview)
local Palette = require(script.Parent.Palette)
local PanelKit = require(script.Parent.PanelKit)
local ProfileStore = require(script.Parent.ProfileStore)
local Strings = require(script.Parent.Strings)
local UiKit = require(script.Parent.UiKit)

local BookPanel = {}

local window: PanelKit.Window
local scroll: ScrollingFrame
local preview: DragonPreview.DragonPreview
local nameLabel: TextLabel
local infoLabel: TextLabel
local progressLabel: TextLabel
local progressFill: Frame
local selected = Species.list[1].id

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
		.. (if known
			then string.format(Strings.get("Power"), info.basePower)
			else string.format(Strings.get("BookHint"), Strings.get(info.element)))
	for level, button in stageButtons do
		button.Visible = known
		button.BackgroundColor3 = if level == stageLevel then Palette.Gold else Palette.Sand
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
	progressLabel.Text = string.format(Strings.get("BookProgress"), found, #Species.list)
	progressFill.Size = UDim2.new(found / #Species.list, -6 * found / #Species.list, 1, -6)
	refreshDetail()
end

function BookPanel.init(gui: ScreenGui)
	window = PanelKit.window(gui, "BangSoTay", "BookTitle", 760, 442)
	local body = window.body
	scroll = PanelKit.grid(body, UDim2.fromOffset(462, 368), UDim2.new(), Vector2.new(80, 104), 9)
	local x = 472
	preview = DragonPreview.new(body, UDim2.fromOffset(252, 164), UDim2.fromOffset(x, 0))
	nameLabel = UiKit.label(body, "", 24, Palette.Brown, UDim2.fromOffset(252, 32), UDim2.fromOffset(x, 170))
	infoLabel = UiKit.label(body, "", 17, Palette.Brown, UDim2.fromOffset(252, 46), UDim2.fromOffset(x, 202))
	for i, stage in Config.Growth.Stages do
		local button = UiKit.button(body, tostring(stage.from), 18, UDim2.fromOffset(78, 48), UDim2.fromOffset(x + (i - 1) * 87, 254), Palette.Sand, Palette.Brown)
		button.Text = string.format(Strings.get("Level"), stage.from)
		stageButtons[stage.from] = button
		button.Activated:Connect(function()
			AudioBridge.ui("Click")
			stageLevel = stage.from
			refreshDetail()
		end)
	end
	progressLabel = UiKit.label(body, "", 18, Palette.Brown, UDim2.fromOffset(252, 26), UDim2.fromOffset(x, 312))
	local bar = UiKit.frame(body, UDim2.fromOffset(252, 20), UDim2.fromOffset(x, 342), Palette.Brown, -1)
	progressFill = UiKit.frame(bar, UDim2.new(0, 0, 1, -6), UDim2.fromOffset(3, 3), Palette.Gold, -1)
	window.onOpen = refresh
	window.onClose = function()
		preview:Clear()
	end
	ProfileStore.onChanged(refresh)
end

function BookPanel.toggle()
	PanelKit.toggle(window)
end

function BookPanel.step(dt: number)
	if PanelKit.isOpen(window) then
		preview:Step(dt)
	end
end

return BookPanel
