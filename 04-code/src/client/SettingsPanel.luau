--!strict
-- SettingsPanel: bảng Cài đặt chia sáu nhóm (Âm thanh, Hình ảnh, Điều khiển, Dễ tiếp cận, Giao diện, Khác).
-- Đổi là có hiệu lực ngay, không có nút Áp dụng; lưu do Settings lo. Mỗi trang dựng lúc mở lần đầu.
local UserInputService = game:GetService("UserInputService")

local AudioBridge = require(script.Parent.AudioBridge)
local Palette = require(script.Parent.Palette)
local PanelKit = require(script.Parent.PanelKit)
local Controls = require(script.Parent.Quality.Controls)
local Settings = require(script.Parent.Settings)
local Spec = require(script.Parent.Quality.Spec)
local Strings = require(script.Parent.Strings)
local Text = require(script.Parent.Quality.Text)
local UiKit = require(script.Parent.UiKit)

local SettingsPanel = {}

type Add = (Controls.Item) -> ()

local TABS = { "Audio", "Video", "Controls", "Access", "Interface", "More" }
local window: PanelKit.Window
local tabButtons: { [string]: TextButton } = {}
local pages: { [string]: ScrollingFrame } = {}
local items: { [string]: { Controls.Item } } = {}
local current = "Video"
local capturing: string? = nil -- hành động đang chờ phím mới
local keyMessage = ""
local lastManual = "Auto" -- mức trước khi bật Máy yếu, để tắt thì trả về
local build: { [string]: (Instance, Add) -> () } = {}

local function percent(value: number): string
	return string.format("%d%%", math.floor(value * 100 + 0.5))
end
local function times(value: number): string
	return string.format("%.1fx", value)
end
local function order(page: Instance): number
	return #page:GetChildren()
end

local function toggleOf(key: string, page: Instance, add: Add)
	add(Controls.toggle(page, order(page), Text.get("Set_" .. key), function()
		return Settings.get(key) == true
	end, function(on: boolean)
		Settings.set(key, on)
	end, Strings.get("On"), Strings.get("Off")))
end

local function sliderOf(key: string, page: Instance, add: Add, step: number, format: (number) -> string)
	local def = Spec.DEFS[key]
	add(Controls.slider(page, order(page), {
		label = Text.get("Set_" .. key),
		min = def.min :: number,
		max = def.max :: number,
		step = step,
		get = function()
			return Settings.get(key)
		end,
		set = function(value: number)
			Settings.set(key, value)
		end,
		format = format,
	}))
end

local function choiceOf(key: string, page: Instance, add: Add, values: { string })
	local options: { Controls.Choice } = {}
	for _, value in values do
		table.insert(options, { value = value, label = Text.get("Set_" .. value) })
	end
	add(Controls.choice(page, order(page), Text.get("Set_" .. key), options, function()
		return Settings.get(key)
	end, function(value: string)
		Settings.set(key, value)
	end))
end

local function updateKeys()
	for _, item in items.Controls or {} do
		item.update()
	end
end

-- Đổi phím: bấm nút rồi bấm phím mới. Esc hủy. Phím đang dùng cho hành động khác thì báo trùng và giữ nguyên.
function SettingsPanel.bind(action: string, name: string): boolean
	local keys = table.clone(Settings.get("keys") :: { [string]: string })
	for other, default in Spec.KEYS do
		if other ~= action and (keys[other] or default) == name then
			keyMessage = string.format(Text.get("Set_KeyTaken"), Text.get("Set_" .. other))
			return false
		end
	end
	keyMessage = ""
	keys[action] = if name == Spec.KEYS[action] then nil else name
	return Settings.set("keys", keys)
end

local function capture(input: InputObject)
	local action = capturing
	if not action or input.UserInputType ~= Enum.UserInputType.Keyboard then
		return
	end
	capturing = nil
	if input.KeyCode ~= Enum.KeyCode.Escape and input.KeyCode.Name ~= "Unknown" then
		SettingsPanel.bind(action, input.KeyCode.Name)
	end
	updateKeys()
end

build.Audio = function(page, add)
	for _, key in { "volMaster", "volMusic", "volSfx", "volDragon", "volUi" } do
		sliderOf(key, page, add, 0.05, percent)
	end
	toggleOf("muteUnfocused", page, add)
end

build.Video = function(page, add)
	add(Controls.big(page, 0, function()
		return Text.get(if Settings.get("quality") == "Potato" then "Set_LowSpecOn" else "Set_LowSpec")
	end, Text.get("Set_LowSpecInfo"), function()
		return Settings.get("quality") == "Potato"
	end, function()
		if Settings.get("quality") == "Potato" then
			Settings.set("quality", lastManual)
		else
			lastManual = Settings.get("quality")
			Settings.set("quality", "Potato")
		end
	end))
	add(Controls.note(page, 1, function()
		local level = Settings.level()
		return string.format(Text.get("Set_LevelNow"), if level == "Potato" then Text.get("Set_LowSpec") else Text.get("Set_" .. level))
	end))
	choiceOf("quality", page, add, { "Auto", "High", "Medium", "Light" })
	sliderOf("viewDistance", page, add, 0.05, percent)
	toggleOf("shadows", page, add)
	toggleOf("decor", page, add)
	toggleOf("outlines", page, add)
	toggleOf("water", page, add)
	sliderOf("particles", page, add, 0.05, percent)
	choiceOf("othersFx", page, add, { "Full", "Reduced", "Off" })
	toggleOf("damageNumbers", page, add)
	toggleOf("showFps", page, add)
end

build.Controls = function(page, add)
	sliderOf("camSensitivity", page, add, 0.1, times)
	toggleOf("invertFly", page, add)
	toggleOf("holdBreath", page, add)
	toggleOf("autoAim", page, add)
	toggleOf("haptics", page, add)
	sliderOf("touchScale", page, add, 0.1, times)
	choiceOf("touchLayout", page, add, { "Right", "Left" })
	if Settings.device() == "Touch" then
		return -- điện thoại không có phím để đổi
	end
	add(Controls.header(page, order(page), Text.get("Set_Keys")))
	add(Controls.note(page, order(page), function()
		return keyMessage
	end))
	for _, action in Spec.KEY_ORDER do
		add(Controls.keybind(page, order(page), Text.get("Set_" .. action), function()
			return if capturing == action then Text.get("Set_PressKey") else Settings.key(action).Name
		end, function()
			capturing = action
			keyMessage = ""
			updateKeys()
		end))
	end
end

build.Access = function(page, add)
	toggleOf("reducedEffects", page, add)
	toggleOf("cameraShake", page, add)
	toggleOf("colorBlind", page, add)
	toggleOf("strongTelegraph", page, add)
	sliderOf("textScale", page, add, 0.1, times)
end

build.Interface = function(page, add)
	add(Controls.choice(page, 0, Text.get("Set_language"), {
		{ value = "vi", label = "Tiếng Việt" },
		{ value = "en", label = "English" },
	}, function()
		return Settings.get("language")
	end, function(value: string)
		Settings.set("language", value)
	end))
	toggleOf("compactHud", page, add)
	toggleOf("hideNames", page, add)
	toggleOf("hideHud", page, add)
end

build.More = function(page, add)
	toggleOf("skipSeenCutscenes", page, add)
	add(Controls.button(page, order(page), function()
		return Text.get("Set_Reset")
	end, function()
		PanelKit.confirm(window, Text.get("Set_ResetAsk"), Settings.reset)
	end))
	local code = if game.JobId ~= "" then string.sub(game.JobId, 1, 8) else "studio"
	add(Controls.note(page, order(page), function()
		return string.format(Text.get("Set_Session"), code)
	end))
end

local function refresh()
	for _, item in items[current] or {} do
		item.update()
	end
	for name, button in tabButtons do
		button.BackgroundColor3 = if name == current then Palette.Elements.Wind.light else Palette.Sand
	end
end

function SettingsPanel.select(name: string)
	current = name
	if not pages[name] then
		local list: { Controls.Item } = {}
		items[name] = list
		local page = Instance.new("ScrollingFrame")
		page.Name = name
		page.BackgroundTransparency = 1
		page.BorderSizePixel = 0
		page.Position = UDim2.fromOffset(0, 58)
		page.Size = UDim2.new(1, 0, 1, -58)
		page.ScrollBarThickness = 8
		page.ScrollBarImageColor3 = Palette.Brown
		page.AutomaticCanvasSize = Enum.AutomaticSize.Y
		page.CanvasSize = UDim2.new()
		page.Parent = window.body
		local layout = Instance.new("UIListLayout")
		layout.Padding = UDim.new(0, 8)
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Parent = page
		local pad = Instance.new("UIPadding") -- chừa chỗ cho viền
		pad.PaddingTop, pad.PaddingLeft, pad.PaddingBottom = UDim.new(0, 4), UDim.new(0, 4), UDim.new(0, 8)
		pad.Parent = page
		pages[name] = page
		build[name](page, function(item)
			table.insert(list, item)
		end)
	end
	for other, page in pages do
		page.Visible = other == name
	end
	refresh()
end

function SettingsPanel.init(gui: ScreenGui)
	window = PanelKit.window(gui, "BangCaiDat", "Settings", 640, 358)
	for i, name in TABS do
		local button = UiKit.button(window.body, Text.get("Set_" .. name), 16, UDim2.new(1 / #TABS, -4, 0, 48), UDim2.new((i - 1) / #TABS, 2, 0, 2), Palette.Sand, Palette.Brown)
		button.Name = "Tab" .. name
		button.TextWrapped = true
		button.Activated:Connect(function()
			AudioBridge.ui("Click")
			SettingsPanel.select(name)
		end)
		tabButtons[name] = button
	end
	window.onOpen = function()
		SettingsPanel.select(current)
	end
	window.onClose = function()
		capturing = nil
	end
	UserInputService.InputBegan:Connect(capture)
	-- Đổi ngôn ngữ: chữ các trang viết sẵn lúc dựng nên dựng lại trang đang mở, trang khác dựng lại khi mở
	Settings.onChanged("language", function()
		for name, button in tabButtons do
			button.Text = Text.get("Set_" .. name)
		end
		for _, page in pages do
			page:Destroy()
		end
		table.clear(pages)
		table.clear(items)
		SettingsPanel.select(current)
	end)
	Settings.onChanged("*", function()
		if PanelKit.isOpen(window) then
			refresh()
		end
	end)
end

function SettingsPanel.toggle()
	PanelKit.toggle(window)
end

return SettingsPanel
