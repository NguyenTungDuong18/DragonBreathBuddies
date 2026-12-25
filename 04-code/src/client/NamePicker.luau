--!strict
-- NamePicker: lưới tên có sẵn phủ lên bảng Rồng của tôi. Không có ô gõ chữ.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DragonNames = require(ReplicatedStorage.DBB.DragonNames)
local AudioBridge = require(script.Parent.AudioBridge)
local Palette = require(script.Parent.Palette)
local PanelKit = require(script.Parent.PanelKit)
local Strings = require(script.Parent.Strings)
local UiKit = require(script.Parent.UiKit)

local C = Palette.Ui
local NamePicker = {}

function NamePicker.open(window: PanelKit.Window, currentKey: string, onPick: (key: string) -> ())
	local cover = UiKit.frame(window.body.Parent :: Instance, UDim2.fromScale(1, 1), UDim2.new(), C.Panel, UiKit.RADIUS)
	cover.Name = "ChonTen"
	cover.Active = true
	cover.ZIndex = 15
	local title = UiKit.title(cover, Strings.get("NameTitle"), 26, C.Text, UDim2.new(1, -120, 0, 56), UDim2.fromOffset(60, 0))
	title.TextXAlignment = Enum.TextXAlignment.Center
	local back = UiKit.button(cover, "×", 30, UDim2.fromOffset(48, 48), UDim2.new(1, -56, 0, 7), C.Bad, C.Text)
	back.Activated:Connect(function()
		AudioBridge.ui("Close")
		cover:Destroy()
	end)
	local scroll = PanelKit.grid(cover, Vector2.new(110, 50), 9)
	scroll.Size, scroll.Position = UDim2.new(1, -32, 1, -72), UDim2.fromOffset(16, 58)
	for i, name in DragonNames.list do
		local button = UiKit.button(scroll, Strings.pick(name), 18, UDim2.new(), UDim2.new(), C.Button, C.Text)
		UiKit.choose(button, name.key == currentKey)
		button.Name = name.key
		button.LayoutOrder = i
		button.Activated:Connect(function()
			AudioBridge.ui("Click")
			cover:Destroy()
			onPick(name.key)
		end)
	end
end

return NamePicker
