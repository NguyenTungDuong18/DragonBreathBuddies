--!strict
-- MenuBar: năm nút góc phải trên: Trứng, Rồng, Sổ Tay, Về tổ, Cài đặt. Nút nào cũng có hình kèm chữ.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local Config = require(ReplicatedStorage.DBB.Config)
local Remotes = require(ReplicatedStorage.DBB.Remotes)
local AudioBridge = require(script.Parent.AudioBridge)
local BookPanel = require(script.Parent.BookPanel)
local DragonsPanel = require(script.Parent.DragonsPanel)
local EggPanel = require(script.Parent.EggPanel)
local Palette = require(script.Parent.Palette)
local SettingsPanel = require(script.Parent.SettingsPanel)
local Strings = require(script.Parent.Strings)
local UiKit = require(script.Parent.UiKit)
local UserInputService = game:GetService("UserInputService")

local MenuBar = {}

MenuBar.WIDTH = 246 -- Hud chừa chỗ này khi đặt thanh tiền

local bar: Frame
local eggDot: Frame

function MenuBar.init(gui: ScreenGui)
	-- Danh sách người chơi mặc định của Roblox nằm đúng góc này. Tiền của mình đã có trên Hud nên tắt đi.
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
	end)
	bar = Instance.new("Frame")
	bar.Name = "ThanhMenu"
	bar.BackgroundTransparency = 1
	bar.AnchorPoint = Vector2.new(1, 0)
	bar.Position = UDim2.new(1, -8, 0, 8)
	bar.Size = UDim2.fromOffset(MenuBar.WIDTH, 144)
	bar.Parent = gui
	local function add(index: number, name: string, icon: UiKit.Icon, key: string, onClick: () -> ()): TextButton
		local column, row = (index - 1) % 3, math.floor((index - 1) / 3)
		-- Hàng dưới có hai nút, dồn về bên phải
		local x = if row == 0 then column else column + 1
		local button = UiKit.button(bar, "", 16, UDim2.fromOffset(76, 66), UDim2.fromOffset(3 + x * 82, 3 + row * 72), Palette.Cream, Palette.Brown)
		button.Name = name
		UiKit.icon(button, icon, 36, UDim2.new(0.5, 0, 0, 4), Vector2.new(0.5, 0))
		UiKit.label(button, Strings.get(key), 16, Palette.Brown, UDim2.new(1, 0, 0, 22), UDim2.new(0, 0, 1, -24))
		button.Activated:Connect(function()
			onClick()
		end)
		return button
	end
	local eggs = add(1, "NutTrung", "Egg", "MenuEggs", EggPanel.toggle)
	add(2, "NutRong", "Dragon", "MenuDragons", DragonsPanel.toggle)
	add(3, "NutSoTay", "Book", "MenuBook", BookPanel.toggle)
	local function goHome()
		AudioBridge.ui("Click")
		Remotes.get("GoToNest"):FireServer()
	end
	add(4, "NutVeTo", "Nest", "MenuNest", goHome)
	-- Phím tắt trên bàn phím: N về tổ, B mở Sổ Tay
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or not bar.Visible then
			return
		elseif input.KeyCode == Enum.KeyCode.N then
			goHome()
		elseif input.KeyCode == Enum.KeyCode.B then
			BookPanel.toggle()
		end
	end)
	add(5, "NutCaiDat", "Gear", "Settings", SettingsPanel.toggle)

	-- Chấm đỏ báo đủ tiền ấp trứng, thay cho cửa sổ tự bật lên
	eggDot = UiKit.frame(eggs, UDim2.fromOffset(18, 18), UDim2.new(1, -14, 0, -5), Palette.Heart, -1)
	UiKit.stroke(eggDot, Palette.Cream, 2)
	eggDot.Visible = false
	task.spawn(function()
		local value = Players.LocalPlayer:WaitForChild("leaderstats"):WaitForChild("Vảy Vàng") :: IntValue
		local function refresh()
			eggDot.Visible = value.Value >= Config.ZoneStats[1].eggPrice
		end
		value.Changed:Connect(refresh)
		refresh()
	end)
end

function MenuBar.setVisible(on: boolean)
	bar.Visible = on
end

return MenuBar
