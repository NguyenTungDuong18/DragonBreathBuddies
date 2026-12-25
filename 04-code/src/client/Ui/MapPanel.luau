--!strict
-- MapPanel: các khu của Rừng tre (cấp đề nghị), boss sắp ra, các đảo khác; dịch chuyển nhanh tới cổng. Cấm dịch chuyển khi vừa đánh (server cũng chặn).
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

local C = Palette.Ui
local ICONS: { [string]: string } = { Plaza = "Egg", BiaRung = "LaTre", SuoiDomDom = "Mana", RungSau = "Bamboo", SanMocTinh = "Seal3" }
local player = Players.LocalPlayer
local window: PanelKit.Window
local order: { Frame } = {}
local scroll: ScrollingFrame
local rows: { [string]: { button: TextButton, note: TextLabel, frame: Frame } } = {}
local bossAt = 0 -- giờ boss kế tiếp xuất hiện (từ BossEvent "Soon"); 0 nếu chưa biết
local bossKind = "MocTinh"
local token = 0

local function clock(seconds: number): string
	local whole = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", whole // 60, whole % 60)
end

local function bossNote(): string
	if Data.boss() then
		return Strings.format("BossHere", Data.mobName(bossKind))
	elseif bossAt > Workspace:GetServerTimeNow() then
		return Strings.format("BossIn", Data.mobName(bossKind), clock(bossAt - Workspace:GetServerTimeNow()))
	end
	return Strings.format("BossWait", Data.mobName(bossKind))
end

local function refresh()
	local character = player.Character
	local isle = if character then Data.isleAt(character:GetPivot().Position) else nil
	local here = tostring(player:GetAttribute("Area") or if isle and rows[isle] then isle else "Plaza")
	for id, row in rows do
		row.frame.BackgroundColor3 = if id == here then C.Gold:Lerp(C.Row, 0.6) else C.Row
		UiKit.enable(row.button, id ~= here)
	end
	rows.SanMocTinh.note.Text = bossNote()
end

local function build()
	scroll = PanelKit.grid(window.body, Vector2.new(100, 52), 6)
	scroll.Size = UDim2.fromScale(1, 1)
	local function add(id: string, note: () -> string, title: { vi: string, en: string }?)
		local frame = UiKit.row(scroll, UDim2.new(), UDim2.new())
		frame.LayoutOrder = #order
		UiKit.icon(frame, ICONS[id] or "Map", 32, UDim2.new(0, 12, 0.5, 0), Vector2.new(0, 0.5))
		table.insert(order, frame)
		local name = UiKit.oneLine(UiKit.title(frame, "", 20, C.Text, UDim2.new(1, -220, 0, 26), UDim2.new(0, 56, 0.5, -25)))
		if title then
			name.Text = Strings.pick(title)
		else
			Strings.bind(name, "Area_" .. id)
		end
		local sub = UiKit.oneLine(UiKit.label(frame, note(), 16, C.Dim, UDim2.new(1, -220, 0, 22), UDim2.new(0, 56, 0.5, 2)))
		local go = UiKit.button(frame, "", 17, UDim2.fromOffset(150, 48), UDim2.new(1, -154, 0.5, -24), C.Button, C.Text)
		Strings.bind(go, "Travel")
		go.Activated:Connect(function() -- vừa đánh xong thì server từ chối và gửi lời nhắc TravelBlocked
			AudioBridge.ui("Click")
			PanelKit.close()
			Net.fire("Travel", id)
			Guide.clear()
		end)
		rows[id] = { button = go, note = sub, frame = frame }
		Strings.onChanged(function()
			sub.Text = note()
			if title then
				name.Text = Strings.pick(title)
			end
		end)
	end
	add("Plaza", function()
		return Strings.get("PlazaNote")
	end)
	for _, area in Data.areas() do
		add(area.id, function()
			return Data.levels(area.levelMin, area.levelMax)
		end)
	end
	for _, isle in Data.isles() do
		add(isle.id, function()
			return Strings.get("IsleNote")
		end, isle)
	end
end

function MapPanel.init(gui: ScreenGui)
	if window then
		return
	end
	window = PanelKit.window(gui, "BangDo", "MapTitle", 600, 358, 820, 500)
	build()
	PanelKit.arrange(window, function(wide)
		(scroll:FindFirstChildOfClass("UIGridLayout") :: UIGridLayout).CellSize = UDim2.new(1, -14, 0, if wide then 76 else 52)
	end)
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
			bossAt = event.at or 0
		else
			bossAt = 0
		end
	end)
	Strings.onChanged(refresh)
end

function MapPanel.toggle()
	PanelKit.toggle(window)
end

return MapPanel
