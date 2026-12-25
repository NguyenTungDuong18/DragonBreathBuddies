--!strict
-- MenuBar: sáu nút một hàng ở góc phải trên: Trứng, Rồng, Bản đồ, Sổ Tay, Về tổ, Cài đặt. Chỉ hình, không chữ (hình rõ, 48 điểm trở lên).
-- Vị trí do Ui/Layout tính. Phím tắt máy tính: về tổ (N), Sổ Tay (B) đổi được trong Cài đặt, M Bản đồ.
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
local UiKit = require(script.Parent.UiKit)
local Net = require(script.Parent.Ui.Net)
local Screen = require(script.Parent.Ui.Screen)

local MenuBar = {}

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
	local mark = UiKit.frame(button, UDim2.fromOffset(18, 18), UDim2.new(1, -4, 0, 4), Palette.Heart, -1)
	mark.AnchorPoint = Vector2.new(0.5, 0.5)
	mark.ZIndex = 5
	UiKit.stroke(mark, Palette.Cream, 2)
	mark.Visible = false
	return mark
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
	local list: { { name: string, icon: UiKit.Icon, run: () -> () } } = {
		{ name = "Egg", icon = "Egg", run = EggPanel.toggle },
		{ name = "Dragons", icon = "Dragon", run = DragonsPanel.toggle },
		{ name = "Map", icon = "Map", run = toggleMap },
		{ name = "Book", icon = "Book", run = BookPanel.toggle },
		{ name = "Nest", icon = "Nest", run = goHome },
		{ name = "Settings", icon = "Gear", run = SettingsPanel.toggle },
	}
	for _, entry in list do
		local name, icon, onClick = entry.name, entry.icon, entry.run
		local button = UiKit.button(bar, "", 16, UDim2.fromOffset(48, 48), UDim2.new(), Palette.Cream, Palette.Brown)
		button.Name = "Nut" .. name
		UiKit.icon(button, icon, 32, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
		button.Activated:Connect(function()
			onClick()
		end)
		buttons[name] = button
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
		if processed or not bar.Visible then
			return
		elseif input.KeyCode == Settings.key("Home") then
			goHome()
		elseif input.KeyCode == Settings.key("Book") then
			BookPanel.toggle()
		elseif input.KeyCode == Enum.KeyCode.M then
			toggleMap()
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
