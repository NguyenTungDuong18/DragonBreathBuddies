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
	local card = UiKit.button(parent, "", 20, UDim2.fromOffset(164, 224), UDim2.new(), colors.core, colors.ink)
	card.Name = element
	local egg = Instance.new("Frame")
	egg.BackgroundTransparency = 1
	egg.Size = UDim2.fromOffset(112, 112)
	egg.Position = UDim2.fromOffset(26, 8)
	egg.Parent = card
	UiKit.egg(egg, colors.light, colors.dark, colors.mid)
	UiKit.icon(card, element :: UiKit.Icon, 38, UDim2.fromOffset(8, 8))
	UiKit.label(card, Strings.get(element), 28, colors.ink, UDim2.new(1, -16, 0, 38), UDim2.fromOffset(8, 126))
	UiKit.label(card, Strings.get(element .. "Info"), 17, colors.ink, UDim2.new(1, -16, 0, 48), UDim2.fromOffset(8, 166))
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
	overlay.BackgroundColor3 = Palette.Brown
	overlay.BackgroundTransparency = 0.45
	overlay.BorderSizePixel = 0
	overlay.Active = true
	overlay.Visible = false -- chờ hồ sơ tới mới biết là người mới hay người cũ
	overlay.ZIndex = 10
	overlay.Parent = gui

	local panel = UiKit.frame(overlay, UDim2.fromOffset(748, 356), UDim2.fromScale(0.5, 0.5), Palette.Cream, 26)
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	UiKit.stroke(panel, Palette.Brown, 4)
	PanelKit.fit(gui, panel, 748, 356)
	UiKit.label(panel, Strings.get("PickTitle"), 30, Palette.Brown, UDim2.new(1, -24, 0, 40), UDim2.fromOffset(12, 14))
	UiKit.label(panel, Strings.get("PickSubtitle"), 18, Palette.Brown, UDim2.new(1, -24, 0, 26), UDim2.fromOffset(12, 54))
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
