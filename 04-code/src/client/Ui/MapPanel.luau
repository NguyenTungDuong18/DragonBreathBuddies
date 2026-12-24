--!strict
-- MapPanel: các khu của Rừng tre (cấp đề nghị), boss sắp ra, dịch chuyển nhanh về cổng khu. Cấm dịch chuyển khi vừa đánh (server cũng chặn).
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local AudioBridge = require(script.Parent.Parent.AudioBridge)
local Palette = require(script.Parent.Parent.Palette)
local PanelKit = require(script.Parent.Parent.PanelKit)
local Strings = require(script.Parent.Parent.Strings)
local UiKit = require(script.Parent.Parent.UiKit)
local Data = require(script.Parent.Data)
local Guide = require(script.Parent.Guide)
local Net = require(script.Parent.Net)

local MapPanel = {}

local player = Players.LocalPlayer
local window: PanelKit.Window
local hereLabel: TextLabel
local list: ScrollingFrame
local rows: { [string]: { button: TextButton, note: TextLabel, frame: Frame } } = {}
local bossAt = 0 -- giờ boss kế tiếp xuất hiện (từ BossEvent "Soon"); 0 nếu chưa biết
local bossKind = "MocTinh"
local bossLive = false
local token = 0

local function clock(seconds: number): string
	local whole = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", whole // 60, whole % 60)
end

local function bossNote(): string
	if bossLive then
		return Strings.format("BossHere", Data.mobName(bossKind))
	elseif bossAt > Workspace:GetServerTimeNow() then
		return Strings.format("BossIn", Data.mobName(bossKind), clock(bossAt - Workspace:GetServerTimeNow()))
	end
	return Strings.format("BossWait", Data.mobName(bossKind))
end

local function refresh()
	if not PanelKit.isOpen(window) then
		return
	end
	local here = player:GetAttribute("Area")
	hereLabel.Text = Strings.format("MapHere", if type(here) == "string" then Strings.get("Area_" .. here) else Strings.get("Area_Plaza"))
	for id, row in rows do
		local area = id == tostring(here) or (id == "Plaza" and here == nil)
		row.frame.BackgroundColor3 = if area then Palette.Gold else Palette.Sand
		if id == "SanMocTinh" then
			row.note.Text = bossNote()
		end
	end
end

local function build()
	local order = 0
	local function add(id: string, title: string, note: string)
		order += 1
		local frame = UiKit.frame(list, UDim2.new(1, -12, 0, 56), UDim2.new(), Palette.Sand, 12)
		frame.LayoutOrder = order
		UiKit.stroke(frame, Palette.Brown, 2)
		UiKit.icon(frame, if id == "SanMocTinh" then "Shield" else "Map", 32, UDim2.fromOffset(10, 12))
		local name = UiKit.label(frame, title, 19, Palette.Brown, UDim2.new(1, -230, 0, 26), UDim2.fromOffset(52, 3))
		name.TextXAlignment = Enum.TextXAlignment.Left
		name.TextWrapped = false
		local sub = UiKit.label(frame, note, 16, Palette.Brown, UDim2.new(1, -230, 0, 22), UDim2.fromOffset(52, 29))
		sub.TextXAlignment = Enum.TextXAlignment.Left
		sub.TextWrapped = false
		sub.TextTruncate = Enum.TextTruncate.AtEnd
		local go = UiKit.button(frame, "", 17, UDim2.fromOffset(150, 48), UDim2.new(1, -156, 0, 4), Palette.Elements.Wind.light, Palette.Brown)
		Strings.bind(go, "Travel")
		go.Activated:Connect(function()
			if PanelKit.busy() then
				AudioBridge.ui("Error")
				hereLabel.Text = Strings.get("TravelBusy")
				return
			end
			AudioBridge.ui("Click")
			PanelKit.close()
			Net.fire("Travel", id)
			Guide.clear()
		end)
		rows[id] = { button = go, note = sub, frame = frame }
	end
	add("Plaza", Strings.get("Area_Plaza"), Strings.get("PlazaNote"))
	for _, area in Data.areas() do
		add(area.id, Strings.get("Area_" .. area.id), Strings.format("LevelRange", area.levelMin, area.levelMax))
	end
end

function MapPanel.init(gui: ScreenGui)
	if window then
		return
	end
	window = PanelKit.window(gui, "BangDo", "MapTitle", 600, 330)
	hereLabel = UiKit.label(window.body, "", 18, Palette.Brown, UDim2.new(1, 0, 0, 24), UDim2.new())
	hereLabel.TextXAlignment = Enum.TextXAlignment.Left
	list = PanelKit.grid(window.body, UDim2.new(1, 0, 1, -28), UDim2.fromOffset(0, 28), Vector2.new(0, 0), 6)
	local grid = list:FindFirstChildOfClass("UIGridLayout")
	if grid then
		grid:Destroy()
	end
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	build()
	window.focus = rows.Plaza.button
	window.onOpen = function()
		token += 1
		local mine = token
		task.spawn(function()
			while token == mine and PanelKit.isOpen(window) do
				refresh()
				task.wait(0.5)
			end
		end)
		Guide.mark("mapOpened")
	end
	window.onClose = function()
		token += 1
	end
	Net.on("BossEvent", function(event: any)
		if type(event) ~= "table" then
			return
		end
		bossKind = event.boss or bossKind
		if event.kind == "Soon" then
			bossAt, bossLive = event.at or 0, false
		elseif event.kind == "Appear" then
			bossLive = true
		elseif event.kind == "Down" or event.kind == "Reset" then
			bossLive, bossAt = false, 0
		end
	end)
	Strings.onChanged(refresh)
end

function MapPanel.toggle()
	PanelKit.toggle(window)
end

return MapPanel
