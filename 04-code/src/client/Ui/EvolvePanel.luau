--!strict
-- EvolvePanel: tiến hóa lần 1: còn thiếu gì, kiếm ở đâu (nút chỉ đường), nút Tiến hóa khi đủ.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AudioBridge = require(script.Parent.Parent.AudioBridge)
local Palette = require(script.Parent.Parent.Palette)
local PanelKit = require(script.Parent.Parent.PanelKit)
local ProfileStore = require(script.Parent.Parent.ProfileStore)
local Strings = require(script.Parent.Parent.Strings)
local Types = require(ReplicatedStorage.DBB.Types)
local UiKit = require(script.Parent.Parent.UiKit)
local Data = require(script.Parent.Data)
local Guide = require(script.Parent.Guide)
local Net = require(script.Parent.Net)

local EvolvePanel = {}

local ROWS = 4
local window: PanelKit.Window
local rowFrames: { { frame: Frame, label: TextLabel, where: TextLabel, count: TextLabel, nav: TextButton, mark: Frame } } = {}
local evolveButton: TextButton
local dragonId: string? = nil

local function targetName(row: Data.Row): string
	if row.kind == "Item" or row.kind == "Shard" then
		return Strings.get("Item_" .. row.id)
	elseif row.kind == "Level" then
		return ""
	end
	return Data.mobName(row.id)
end

local function refresh()
	local view = ProfileStore.get() :: Types.ProfileView?
	local dragon = ProfileStore.dragon(dragonId)
	if not view or not dragon or not PanelKit.isOpen(window) then
		return
	end
	window.title.Text = `{Strings.get("EvolveTitle")}: {ProfileStore.nameOf(dragon)}`
	local result = Data.evolution(dragon)
	for i, widgets in rowFrames do
		local row = result.rows[i]
		widgets.frame.Visible = row ~= nil
		if row then
			local done = row.have >= row.need
			widgets.label.Text = Strings.format("Req_" .. row.kind, targetName(row))
			widgets.where.Text = if done then Strings.get("ReqDone") elseif row.area then Strings.format("ReqWhere", Strings.get("Area_" .. row.area)) else ""
			widgets.count.Text = `{math.min(row.have, row.need)}/{row.need}`
			widgets.frame.BackgroundColor3 = if done then Palette.Elements.Wind.light else Palette.Sand
			widgets.mark.Visible = done
			widgets.nav.Visible = not done and row.area ~= nil
			widgets.nav:SetAttribute("Area", row.area)
		end
	end
	UiKit.enable(evolveButton, result.ok and dragon.stage < 2)
end

function EvolvePanel.init(gui: ScreenGui)
	if window then
		return
	end
	window = PanelKit.window(gui, "BangTienHoa", "EvolveTitle", 600, 330)
	local body = window.body
	for i = 1, ROWS do
		local frame = UiKit.frame(body, UDim2.new(1, 0, 0, 48), UDim2.fromOffset(0, (i - 1) * 52), Palette.Sand, 12)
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
		local nav = UiKit.button(frame, "", 16, UDim2.fromOffset(48, 44), UDim2.new(1, -54, 0, 2), Palette.Elements.Wind.light, Palette.Brown)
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
	evolveButton = UiKit.button(body, "", 22, UDim2.new(1, 0, 0, 48), UDim2.fromOffset(0, ROWS * 52 + 2), Palette.Gold, Palette.Brown)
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
