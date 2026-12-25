--!strict
-- EvolvePanel: tiến hóa lần 1: còn thiếu gì, kiếm ở đâu (nút chỉ đường), nút Tiến hóa khi đủ.
local AudioBridge = require(script.Parent.Parent.AudioBridge)
local Palette = require(script.Parent.Parent.Palette)
local PanelKit = require(script.Parent.Parent.PanelKit)
local ProfileStore = require(script.Parent.Parent.ProfileStore)
local Strings = require(script.Parent.Parent.Strings)
local UiKit = require(script.Parent.Parent.UiKit)
local Data = require(script.Parent.Data)
local Guide = require(script.Parent.Guide)
local Net = require(script.Parent.Net)

local EvolvePanel = {}

local ROWS = 4
local window: PanelKit.Window
local rowFrames: { { frame: Frame, label: TextLabel, where: TextLabel, count: TextLabel, nav: TextButton, mark: Frame } } = {}
local levelLabel: TextLabel
local evolveButton: TextButton
local dragonId: string? = nil

local function targetName(row: any): any
	if row.kind == "Item" then
		return Strings.get("Item_" .. row.id)
	elseif row.kind == "Elite" then
		return Data.mobName(row.id)
	end
	return row.need
end

local function refresh()
	local dragon = ProfileStore.dragon(dragonId)
	if not dragon or not PanelKit.isOpen(window) then
		return
	end
	window.title.Text = `{Strings.get("EvolveTitle")}: {ProfileStore.nameOf(dragon)}`
	local result = Data.evolution(dragon)
	local index = 0
	for _, row in result.rows do
		local done = row.have >= row.need
		local name = Strings.format("Req_" .. row.kind, targetName(row))
		if row.kind == "Level" then
			levelLabel.Text = `{if done then "✓ " else ""}{name}: {math.min(row.have, row.need)}/{row.need}`
			levelLabel.TextColor3 = if done then Palette.Elements.Wind.dark else Palette.Brown
			continue
		end
		index += 1
		local widgets = rowFrames[index]
		widgets.label.Text = name
		widgets.where.Text = if done then Strings.get("ReqDone") elseif row.area then Strings.format("ReqWhere", Strings.get("Area_" .. row.area)) else ""
		widgets.count.Text = `{math.min(row.have, row.need)}/{row.need}`
		widgets.frame.BackgroundColor3 = if done then Palette.Elements.Wind.light else Palette.Sand
		widgets.mark.Visible = done
		widgets.nav.Visible = not done and row.area ~= nil
		widgets.nav:SetAttribute("Area", row.area)
	end
	UiKit.enable(evolveButton, result.ok)
end

function EvolvePanel.init(gui: ScreenGui)
	if window then
		return
	end
	window = PanelKit.window(gui, "BangTienHoa", "EvolveTitle", 600, 358)
	local body = window.body
	levelLabel = UiKit.label(body, "", 18, Palette.Brown, UDim2.new(1, -24, 0, 24), UDim2.fromOffset(12, 0))
	levelLabel.TextXAlignment = Enum.TextXAlignment.Left
	for i = 1, ROWS do
		local frame = UiKit.frame(body, UDim2.new(1, 0, 0, 48), UDim2.fromOffset(0, 26 + (i - 1) * 52), Palette.Sand, 12)
		frame.Name = "Dong" .. i
		local label = UiKit.label(frame, "", 18, Palette.Brown, UDim2.new(1, -250, 0, 24), UDim2.fromOffset(12, 2))
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextTruncate = Enum.TextTruncate.AtEnd
		label.TextWrapped = false
		local where = UiKit.label(frame, "", 16, Palette.Brown, UDim2.new(1, -250, 0, 20), UDim2.fromOffset(12, 25))
		where.TextXAlignment = Enum.TextXAlignment.Left
		where.TextTruncate = Enum.TextTruncate.AtEnd
		where.TextWrapped = false
		local count = UiKit.label(frame, "", 20, Palette.Brown, UDim2.fromOffset(90, 48), UDim2.new(1, -180, 0, 0))
		local nav = UiKit.button(frame, "", 16, UDim2.fromOffset(48, 48), UDim2.new(1, -48, 0, 0), Palette.Elements.Wind.light, Palette.Brown)
		nav.Name = "ChiDuong"
		UiKit.icon(nav, "Map", 30, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
		local mark = Instance.new("Frame")
		mark.BackgroundTransparency = 1
		mark.Size = UDim2.fromOffset(40, 40)
		mark.Position = UDim2.new(1, -48, 0, 4)
		mark.Parent = frame
		UiKit.icon(mark, "Check", 36, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
		nav.Activated:Connect(function()
			local area = nav:GetAttribute("Area")
			if type(area) == "string" then
				AudioBridge.ui("Click")
				PanelKit.close()
				Guide.navigate(area)
			end
		end)
		rowFrames[i] = { frame = frame, label = label, where = where, count = count, nav = nav, mark = mark }
	end
	evolveButton = UiKit.button(body, "", 22, UDim2.new(1, 0, 0, 48), UDim2.fromOffset(0, ROWS * 52 + 28), Palette.Gold, Palette.Brown)
	Strings.bind(evolveButton, "EvolveNow")
	evolveButton.Name = "TienHoa"
	window.focus = evolveButton
	evolveButton.Activated:Connect(function()
		if dragonId then
			AudioBridge.ui("Buy")
			Net.fire("Evolve", dragonId)
			PanelKit.close()
		end
	end)
	window.onOpen = refresh
	ProfileStore.onChanged(refresh)
	Strings.onChanged(refresh)
end

-- Mở cho một con rồng (mặc định rồng chính)
function EvolvePanel.toggle(id: string?)
	local view = ProfileStore.get()
	dragonId = id or (view and view.mainId)
	PanelKit.toggle(window)
end

return EvolvePanel
