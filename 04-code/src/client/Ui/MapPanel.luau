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
local order = 0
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
	local here = tostring(player:GetAttribute("Area") or "Plaza")
	for id, row in rows do
		row.frame.BackgroundColor3 = if id == here then Palette.Gold else Palette.Sand
		UiKit.enable(row.button, id ~= here)
	end
	rows.SanMocTinh.note.Text = bossNote()
end

local function build()
	local function add(id: string, note: () -> string)
		local frame = UiKit.frame(window.body, UDim2.new(1, 0, 0, 52), UDim2.fromOffset(0, order * 58), Palette.Sand, 12)
		order += 1
		local name = UiKit.label(frame, "", 19, Palette.Brown, UDim2.new(1, -190, 0, 26), UDim2.fromOffset(16, 2))
		Strings.bind(name, "Area_" .. id)
		name.TextXAlignment = Enum.TextXAlignment.Left
		local sub = UiKit.label(frame, note(), 16, Palette.Brown, UDim2.new(1, -190, 0, 22), UDim2.fromOffset(16, 27))
		sub.TextXAlignment = Enum.TextXAlignment.Left
		local go = UiKit.button(frame, "", 17, UDim2.fromOffset(150, 48), UDim2.new(1, -154, 0, 2), Palette.Elements.Wind.light, Palette.Brown)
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
		end)
	end
	add("Plaza", function()
		return Strings.get("PlazaNote")
	end)
	for _, area in Data.areas() do
		add(area.id, function()
			return Strings.format("LevelRange", area.levelMin, area.levelMax)
		end)
	end
end

function MapPanel.init(gui: ScreenGui)
	if window then
		return
	end
	window = PanelKit.window(gui, "BangDo", "MapTitle", 600, 358)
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
