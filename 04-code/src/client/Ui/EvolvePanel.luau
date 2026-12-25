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
local Icons = require(script.Parent.Icons)
local Net = require(script.Parent.Net)

local EvolvePanel = {}

local C = Palette.Ui
local ROWS = 4
local window: PanelKit.Window
local rowFrames: { { frame: Frame, label: TextLabel, where: TextLabel, count: TextLabel, nav: TextButton, mark: ImageLabel, icon: ImageLabel } } = {}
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
			levelLabel.TextColor3 = if done then C.GoodText else C.Text
			continue
		end
		index += 1
		local widgets = rowFrames[index]
		widgets.label.Text = name
		widgets.where.Text = if done then Strings.get("ReqDone") elseif row.area then Strings.format("ReqWhere", Strings.get("Area_" .. row.area)) else ""
		widgets.count.Text = `{math.min(row.have, row.need)}/{row.need}`
		widgets.frame.BackgroundColor3 = if done then C.Good:Lerp(C.Row, 0.45) else C.Row
		widgets.mark.Visible = done
		Icons.set(widgets.icon, if row.kind == "Item" then row.id elseif row.kind == "Elite" then "Star" else "Sword")
		widgets.nav.Visible = not done and row.area ~= nil
		widgets.nav:SetAttribute("Area", row.area)
	end
	UiKit.enable(evolveButton, result.ok)
end

function EvolvePanel.init(gui: ScreenGui)
	if window then
		return
	end
	window = PanelKit.window(gui, "BangTienHoa", "EvolveTitle", 600, 358, 820, 500)
	local body = window.body
	levelLabel = UiKit.oneLine(UiKit.title(body, "", 20, C.Text, UDim2.new(1, -24, 0, 26), UDim2.fromOffset(4, 0)))
	for i = 1, ROWS do
		local frame = UiKit.row(body, UDim2.new(), UDim2.new())
		frame.Name = "Dong" .. i
		local label = UiKit.oneLine(UiKit.label(frame, "", 18, C.Text, UDim2.new(1, -250, 0, 24), UDim2.new(0, 52, 0.5, -23)))
		local where = UiKit.oneLine(UiKit.label(frame, "", 16, C.Dim, UDim2.new(1, -250, 0, 20), UDim2.new(0, 52, 0.5, 1)))
		local count = UiKit.title(frame, "", 22, C.Text, UDim2.new(0, 90, 1, 0), UDim2.new(1, -150, 0, 0))
		local nav = UiKit.button(frame, "", 16, UDim2.fromOffset(48, 48), UDim2.new(1, -50, 0.5, -24), C.Button, C.Text)
		nav.Name = "ChiDuong"
		UiKit.icon(nav, "Map", 32, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
		local mark = UiKit.icon(frame, "Check", 32, UDim2.new(1, -26, 0.5, 0), Vector2.new(0.5, 0.5))
		local icon = UiKit.icon(frame, "Sword", 32, UDim2.new(0, 10, 0.5, 0), Vector2.new(0, 0.5))
		nav.Activated:Connect(function()
			local area = nav:GetAttribute("Area")
			if type(area) == "string" then
				AudioBridge.ui("Click")
				PanelKit.close()
				Guide.navigate(area)
			end
		end)
		rowFrames[i] = { frame = frame, label = label, where = where, count = count, nav = nav, mark = mark, icon = icon }
	end
	evolveButton = UiKit.button(body, "", 22, UDim2.new(1, 0, 0, 50), UDim2.new(0, 0, 1, -50), C.Gold, C.Ink)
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
	PanelKit.arrange(window, function(wide)
		local height, step = if wide then 72 else 50, if wide then 82 else 52
		for i, row in rowFrames do
			row.frame.Position = UDim2.fromOffset(0, (if wide then 36 else 27) + (i - 1) * step)
			row.frame.Size = UDim2.new(1, 0, 0, height)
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
