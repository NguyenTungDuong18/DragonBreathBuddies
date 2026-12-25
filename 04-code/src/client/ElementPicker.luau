--!strict
-- ElementPicker: màn hình đầu tiên của người mới: bốn quả trứng bốn hệ, chạm để ấp miễn phí.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.DBB.Config)
local Remotes = require(ReplicatedStorage.DBB.Remotes)
local AudioBridge = require(script.Parent.AudioBridge)
local HatchScene = require(script.Parent.HatchScene)
local Palette = require(script.Parent.Palette)
local PanelKit = require(script.Parent.PanelKit)
local ProfileStore = require(script.Parent.ProfileStore)
local Strings = require(script.Parent.Strings)
local UiKit = require(script.Parent.UiKit)

local C = Palette.Ui
local SIZE = Vector2.new(748, 356)
local ElementPicker = {}

local overlay: Frame
local firstCard: TextButton?
local askedAt = -10

function ElementPicker.isOpen(): boolean
	return overlay.Visible
end

function ElementPicker.close()
	if overlay.Visible then
		overlay.Visible = false
		GuiService.TouchControlsEnabled = true
		GuiService.SelectedObject = nil
	end
end

local function open()
	overlay.Visible = true
	GuiService.TouchControlsEnabled = false
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = firstCard
	end
end

local function makeCard(parent: Instance, element: string): TextButton
	local colors = Palette.of(element)
	local card = UiKit.button(parent, "", 20, UDim2.fromOffset(164, 224), UDim2.new(), C.Row:Lerp(colors.dark, 0.45), C.Text)
	card.Name = element
	UiKit.egg(card, element, UDim2.fromOffset(112, 112), UDim2.new(0.5, 0, 0, 12))
	UiKit.icon(card, element, 32, UDim2.fromOffset(8, 8))
	UiKit.outline(UiKit.title(card, Strings.get(element), 28, colors.light, UDim2.new(1, -16, 0, 38), UDim2.fromOffset(8, 128)), 2)
	UiKit.label(card, Strings.get(element .. "Info"), 17, C.Text, UDim2.new(1, -16, 0, 48), UDim2.fromOffset(8, 168))
	card.Activated:Connect(function()
		if os.clock() - askedAt > 1.5 then -- chờ server trả lời, tránh bấm liên tục
			askedAt = os.clock()
			AudioBridge.ui("Click")
			HatchScene.preload(element)
			Remotes.get("HatchEgg"):FireServer(element)
		end
	end)
	return card
end

function ElementPicker.init(gui: ScreenGui)
	overlay = Instance.new("Frame")
	overlay.Name = "ChonRong"
	overlay.Size = UDim2.new(1, 0, 1, 200) -- phủ cả phần dưới thanh trên cùng
	overlay.Position = UDim2.fromOffset(0, -100)
	overlay.BackgroundColor3 = C.Ink
	overlay.BackgroundTransparency = 0.35
	overlay.BorderSizePixel = 0
	overlay.Active = true
	overlay.Visible = false -- chờ hồ sơ tới mới biết là người mới hay người cũ
	overlay.ZIndex = 10
	overlay.Parent = gui

	local panel = UiKit.frame(overlay, UDim2.new(), UDim2.fromScale(0.5, 0.5), C.Panel, UiKit.RADIUS)
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	PanelKit.dress(panel)
	PanelKit.fit(gui, panel, SIZE, SIZE, function() end)
	UiKit.title(panel, Strings.get("PickTitle"), 30, C.Text, UDim2.new(1, -24, 0, 46), UDim2.fromOffset(12, 6))
	UiKit.label(panel, Strings.get("PickSubtitle"), 18, C.Dim, UDim2.new(1, -24, 0, 26), UDim2.fromOffset(12, 66))
	for i, element in Config.Elements do
		local card = makeCard(panel, element)
		card.Position = UDim2.fromOffset(22 + (i - 1) * 180, 106)
		firstCard = firstCard or card
	end
	ProfileStore.onChanged(function(view)
		if #view.dragons == 0 then
			open()
		else
			ElementPicker.close()
		end
	end)
end

return ElementPicker
