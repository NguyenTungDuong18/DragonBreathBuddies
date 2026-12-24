--!strict
-- SettingsPanel: bảng Cài đặt: chất lượng, giảm hiệu ứng, nhạc, âm thanh. Đổi gì lưu nấy vào hồ sơ.
local AudioBridge = require(script.Parent.AudioBridge)
local Palette = require(script.Parent.Palette)
local PanelKit = require(script.Parent.PanelKit)
local Settings = require(script.Parent.Settings)
local Strings = require(script.Parent.Strings)
local UiKit = require(script.Parent.UiKit)

local SettingsPanel = {}

local window: PanelKit.Window
local ROW = 54

function SettingsPanel.init(gui: ScreenGui)
	window = PanelKit.window(gui, "BangCaiDat", "Settings", 440, 330)
	local rows: { () -> () } = {}
	local function refresh()
		for _, update in rows do
			update()
		end
	end
	local function row(name: string, labelKey: string, value: () -> string, isOn: () -> boolean, change: () -> ())
		local y = #rows * (ROW + 9) + 2
		local button = UiKit.button(window.body, "", 19, UDim2.new(1, -6, 0, ROW), UDim2.fromOffset(3, y), Palette.Sand, Palette.Brown)
		button.Name = name
		button.Activated:Connect(function()
			change()
			refresh()
			AudioBridge.ui("Click")
		end)
		table.insert(rows, function()
			button.Text = `{Strings.get(labelKey)}: {value()}`
			button.BackgroundColor3 = if isOn() then Palette.Elements.Wind.light else Palette.Sand
		end)
	end
	local function onOff(on: boolean): string
		return Strings.get(if on then "On" else "Off")
	end
	row("ChatLuong", "Quality", function()
		return Strings.get(Settings.quality())
	end, function()
		return true
	end, Settings.nextQuality)
	row("GiamHieuUng", "Reduced", function()
		return onOff(Settings.reduced())
	end, Settings.reduced, Settings.toggleReduced)
	row("Nhac", "Music", function()
		return onOff(Settings.music())
	end, Settings.music, Settings.toggleMusic)
	row("AmThanh", "Sound", function()
		return onOff(Settings.sound())
	end, Settings.sound, Settings.toggleSound)
	window.onOpen = refresh
end

function SettingsPanel.toggle()
	PanelKit.toggle(window)
end

return SettingsPanel
