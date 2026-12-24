--!strict
-- CombatInput: nhập liệu combat bằng Input Action System (InputContext, InputAction, InputBinding).
-- Hành động: Breath, Skill1, Skill2, Fusion, Dash. Phím chính theo Settings.key(action) (người chơi đổi được),
-- phím phụ cố định bên dưới. Tránh phím cũ F (cưỡi), N (về tổ), B (Sổ Tay), C (hạ độ cao), Space (bay lên).
-- Nút cảm ứng của GIAODIEN gọi thẳng Combat.press/release nên không qua đây.
-- Không dựng được InputContext (ví dụ chạy ngoài Roblox) thì dùng UserInputService.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Net = require(script.Parent.Net)
local Settings = require(script.Parent.Parent.Settings)

local CombatInput = {}

export type Handler = (action: string) -> ()

local ACTIONS = { "Breath", "Skill1", "Skill2", "Fusion", "Dash" }
local KEYCODE = Enum.KeyCode
local FIXED: { [string]: { Enum.KeyCode } } = {
	Breath = { KEYCODE.MouseLeftButton, KEYCODE.E, KEYCODE.ButtonR2 },
	Skill1 = { KEYCODE.One, KEYCODE.R, KEYCODE.ButtonX },
	Skill2 = { KEYCODE.Two, KEYCODE.V, KEYCODE.ButtonY },
	Fusion = { KEYCODE.Four, KEYCODE.X, KEYCODE.ButtonR1 },
	Dash = { KEYCODE.Q, KEYCODE.LeftShift, KEYCODE.ButtonB, KEYCODE.ButtonL1 },
}

local player = Players.LocalPlayer
local onPress: Handler = function() end
local onRelease: Handler = function() end
local context: Instance? = nil
local useIas = false
local holding: { [string]: boolean } = {}

-- Phím của một hành động: phím chính theo cài đặt trước, rồi các phím phụ, không trùng
function CombatInput.keysOf(action: string): { Enum.KeyCode }
	local list: { Enum.KeyCode } = {}
	local primary = (Settings :: any).key
	if type(primary) == "function" then
		local ok, code = pcall(primary, action)
		if ok and typeof(code) == "EnumItem" then
			table.insert(list, code :: Enum.KeyCode)
		end
	end
	for _, code in FIXED[action] or {} do
		if not table.find(list, code) then
			table.insert(list, code)
		end
	end
	return list
end

-- Chuột trái đang đè lên nút giao diện thì không phải là nhát phun
local function overGui(): boolean
	local gui = player:FindFirstChild("PlayerGui")
	if not gui or not gui:IsA("PlayerGui") then
		return false
	end
	local at = UserInputService:GetMouseLocation() - GuiService:GetGuiInset()
	for _, object in gui:GetGuiObjectsAtPosition(at.X, at.Y) do
		if object:IsA("GuiButton") or object:IsA("TextBox") then
			return true
		end
	end
	return false
end

local function press(action: string)
	if action == "Breath" and UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) and overGui() then
		return
	end
	holding[action] = true
	onPress(action)
end

local function release(action: string)
	if holding[action] then
		holding[action] = nil
		onRelease(action)
	end
end

local function build()
	if context then
		context:Destroy()
		context = nil
	end
	local root = Instance.new("InputContext")
	root.Name = "DBBCombat"
	root.Priority = 1000
	for _, name in ACTIONS do
		local action = Instance.new("InputAction")
		action.Name = name
		action.Type = Enum.InputActionType.Bool
		for _, code in CombatInput.keysOf(name) do
			local binding = Instance.new("InputBinding")
			binding.KeyCode = code
			binding.Parent = action
		end
		action.Pressed:Connect(function()
			press(name)
		end)
		action.Released:Connect(function()
			release(name)
		end)
		action.Parent = root
	end
	root.Parent = player
	context = root
end

-- Dự phòng khi chưa có Input Action System
local function connectFallback()
	local function actionOf(input: InputObject): string?
		local code = input.KeyCode
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			code = KEYCODE.MouseLeftButton
		end
		for _, name in ACTIONS do
			if table.find(CombatInput.keysOf(name), code) then
				return name
			end
		end
		return nil
	end
	UserInputService.InputBegan:Connect(function(input, processed)
		local name = actionOf(input)
		if name and not processed then
			press(name)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		local name = actionOf(input)
		if name then
			release(name)
		end
	end)
end

function CombatInput.init(pressed: Handler, released: Handler)
	onPress, onRelease = pressed, released
	useIas = pcall(build)
	if not useIas then
		connectFallback()
	else
		local onChanged = (Settings :: any).onChanged
		if type(onChanged) == "function" then
			pcall(onChanged, "keys", function()
				pcall(build) -- đổi phím trong Cài đặt: dựng lại ràng buộc
			end)
		end
	end
	UserInputService.WindowFocusReleased:Connect(function()
		for name in table.clone(holding) do
			release(name)
		end
	end)
end

function CombatInput.usesActionSystem(): boolean
	return useIas
end

-- Cho Combat.release khi mất điều khiển (ngất, mở bảng)
function CombatInput.releaseAll()
	for name in table.clone(holding) do
		release(name)
	end
end

return CombatInput
