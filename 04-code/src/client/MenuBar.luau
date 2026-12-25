--!strict
-- MenuBar: sáu nút một hàng ở góc phải trên: Trứng, Rồng, Bản đồ, Sổ Tay, Về tổ, Cài đặt. Rê chuột thì hiện tên và phím tắt.
-- Vị trí do Ui/Layout tính. Phím: về tổ (N), Sổ Tay (B) đổi được trong Cài đặt; O Trứng, I Rồng, M Bản đồ, dấu phẩy Cài đặt.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.DBB.Config)
local AudioBridge = require(script.Parent.AudioBridge)
local BookPanel = require(script.Parent.BookPanel)
local DragonsPanel = require(script.Parent.DragonsPanel)
local EggPanel = require(script.Parent.EggPanel)
local Palette = require(script.Parent.Palette)
local Settings = require(script.Parent.Settings)
local SettingsPanel = require(script.Parent.SettingsPanel)
local Strings = require(script.Parent.Strings)
local UiKit = require(script.Parent.UiKit)
local Spec = require(script.Parent.Quality.Spec)
local Net = require(script.Parent.Ui.Net)
local Screen = require(script.Parent.Ui.Screen)

local MenuBar = {}

type Entry = { name: string, icon: string, title: string, key: () -> Enum.KeyCode?, run: () -> () }

local C = Palette.Ui
local player = Players.LocalPlayer
local bar: Frame
local buttons: { [string]: TextButton } = {}

local function optionalPanel(name: string): any
	local module = script.Parent.Ui:FindFirstChild(name)
	if module and module:IsA("ModuleScript") then
		local ok, result = pcall(require, module)
		if ok then
			return result
		end
	end
	return nil
end

local function toggleMap()
	local panel = optionalPanel("MapPanel")
	if panel then
		panel.toggle()
	end
end

local function goHome()
	AudioBridge.ui("Click")
	Net.fire("GoToNest")
end

local function dot(button: TextButton): Frame
	local mark = UiKit.frame(button, UDim2.fromOffset(16, 16), UDim2.new(1, -3, 0, 3), C.Hp, -1)
	mark.AnchorPoint = Vector2.new(0.5, 0.5)
	mark.ZIndex = 5
	UiKit.stroke(mark, C.Text, 2)
	mark.Visible = false
	return mark
end

-- Phím cố định của một nút; người chơi đã gán phím đó cho việc khác thì nút này thôi không dùng nữa
local function fixed(key: Enum.KeyCode): () -> Enum.KeyCode?
	return function()
		for action in Spec.KEYS do
			if Settings.key(action) == key then
				return nil
			end
		end
		return key
	end
end

function MenuBar.init(gui: ScreenGui)
	Screen.init(gui)
	-- Danh sách người chơi mặc định của Roblox nằm đúng góc này; tiền của mình đã có trên Hud nên tắt đi.
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
	end)
	bar = Instance.new("Frame")
	bar.Name = "ThanhMenu"
	bar.BackgroundTransparency = 1
	bar.Parent = gui
	local list: { Entry } = {
		{ name = "Egg", icon = "Egg", title = "EggTitle", key = fixed(Enum.KeyCode.O), run = EggPanel.toggle },
		{ name = "Dragons", icon = "Dragon", title = "StatTitle", key = fixed(Enum.KeyCode.I), run = DragonsPanel.toggle },
		{ name = "Map", icon = "Map", title = "MapTitle", key = fixed(Enum.KeyCode.M), run = toggleMap },
		{ name = "Book", icon = "Book", title = "BookTitle", key = function() return Settings.key("Book") end, run = BookPanel.toggle },
		{ name = "Nest", icon = "Nest", title = "GoHome", key = function() return Settings.key("Home") end, run = goHome },
		{ name = "Settings", icon = "Gear", title = "Settings", key = fixed(Enum.KeyCode.Comma), run = SettingsPanel.toggle },
	}
	for _, entry in list do
		local button = UiKit.button(bar, "", 16, UDim2.fromOffset(48, 48), UDim2.new(), C.Panel, C.Text)
		button.Name = "Nut" .. entry.name
		button.BackgroundTransparency = 0.15
		UiKit.icon(button, entry.icon, 32, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
		button.Activated:Connect(function()
			entry.run()
		end)
		UiKit.tooltip(button, function()
			local key = entry.key()
			return Strings.get(entry.title) .. (if key then `  [{if key == Enum.KeyCode.Comma then "," else key.Name}]` else ""), nil
		end, true)
		buttons[entry.name] = button
	end
	Screen.onChanged(function()
		local menu = Screen.item("menu")
		bar.Position = UDim2.fromOffset(menu.x, menu.y)
		bar.Size = UDim2.fromOffset(menu.w, menu.h)
		for name, button in buttons do
			local item = Screen.item("menu" .. name)
			button.Position = UDim2.fromOffset(item.x - menu.x, item.y - menu.y)
			button.Size = UDim2.fromOffset(item.w, item.h)
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or not bar.Visible or input.UserInputType ~= Enum.UserInputType.Keyboard then
			return
		end
		for _, entry in list do
			if input.KeyCode == entry.key() then
				entry.run()
				return
			end
		end
	end)

	-- Chấm đỏ: đủ tiền ấp trứng; có điểm chỉ số chưa cộng. Thay cho cửa sổ tự bật lên.
	local eggDot, pointsDot = dot(buttons.Egg), dot(buttons.Dragons)
	task.spawn(function()
		local value = player:WaitForChild("leaderstats"):WaitForChild("Vảy Vàng") :: IntValue
		local function refresh()
			eggDot.Visible = value.Value >= Config.ZoneStats[1].eggPrice
		end
		value.Changed:Connect(refresh)
		refresh()
	end)
	local function refreshPoints()
		local points = player:GetAttribute("Points")
		pointsDot.Visible = type(points) == "number" and points > 0
	end
	player:GetAttributeChangedSignal("Points"):Connect(refreshPoints)
	refreshPoints()
end

function MenuBar.setVisible(on: boolean)
	if bar.Visible ~= on then
		bar.Visible = on
	end
end

-- Cho hướng dẫn trỏ vào nút
function MenuBar.button(name: string): TextButton?
	return buttons[name]
end

return MenuBar
