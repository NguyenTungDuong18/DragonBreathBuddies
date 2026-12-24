--!strict
-- Screen: bố cục HUD hiện hành (ScreenGui mặc định đã tránh thanh Roblox và tai thỏ nên không cần lề riêng) (tính bằng Layout) cho mọi bảng dùng chung. Tính lại khi đổi cỡ màn hình, kiểu nhập, cỡ nút.
local UserInputService = game:GetService("UserInputService")

local Layout = require(script.Parent.Layout)
local Prefs = require(script.Parent.Prefs)

local Screen = { cinematic = false } -- cinematic: Hud ghi khi đang chiếu cảnh nở trứng hoặc cảnh phim

local gui: ScreenGui? = nil
local items: { [string]: Layout.Item } = {}
local input = "Keyboard"
local listeners: { () -> () } = {}

local function inputKind(): string
	local preferred = UserInputService.PreferredInput
	if preferred == Enum.PreferredInput.Touch then
		return "Touch"
	elseif preferred == Enum.PreferredInput.Gamepad then
		return "Gamepad"
	end
	return "Keyboard"
end

local function recompute()
	if not gui then
		return
	end
	local size = gui.AbsoluteSize
	if size.X < 100 or size.Y < 100 then
		return
	end
	local offset = Prefs.get("touchLayout")
	input = inputKind()
	items = Layout.compute({
		w = size.X,
		h = size.Y,
		input = input,
		touchScale = Prefs.get("touchScale") :: number,
		offset = if type(offset) == "table" then { x = offset.x or 0, y = offset.y or 0 } else nil,
	})
	for _, listener in listeners do
		listener()
	end
end

function Screen.init(root: ScreenGui)
	if gui then
		return
	end
	gui = root
	root:GetPropertyChangedSignal("AbsoluteSize"):Connect(recompute)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(recompute)
	Prefs.onChanged("touchScale", recompute)
	Prefs.onChanged("touchLayout", recompute)
	recompute()
end

-- Khung HudDanh của CombatHud: con của nó tự ẩn theo khi ẩn HUD, chọn trứng, xem cảnh phim
function Screen.hud(root: ScreenGui): GuiObject
	local hud = root:FindFirstChild("HudDanh") :: Frame?
	if not hud then
		local frame = Instance.new("Frame")
		frame.Name = "HudDanh"
		frame.BackgroundTransparency = 1
		frame.Size = UDim2.fromScale(1, 1)
		frame.Parent = root
		return frame
	end
	return hud
end

function Screen.item(name: string): Layout.Item
	return items[name] or { kind = "rect", x = 0, y = 0, w = 0, h = 0, touch = false }
end

function Screen.input(): string
	return input
end

-- Gọi lại mỗi khi bố cục đổi; gọi ngay một lần nếu đã có
function Screen.onChanged(listener: () -> ())
	table.insert(listeners, listener)
	if next(items) then
		listener()
	end
end

-- Đặt một GuiObject đúng chỗ của mục `name`
function Screen.place(object: GuiObject, name: string)
	local item = Screen.item(name)
	object.Position = UDim2.fromOffset(item.x, item.y)
	object.Size = UDim2.fromOffset(item.w, item.h)
end

return Screen
