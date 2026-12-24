--!strict
-- StandPrompts: lại gần bệ trứng hoặc bục Sổ Tay ở quảng trường thì hiện lời nhắc mở bảng.
local Workspace = game:GetService("Workspace")

local Strings = require(script.Parent.Strings)

local StandPrompts = {}

local TITLES: { [string]: string } = { Egg = "EggTitle", Book = "BookTitle" }

function StandPrompts.init(actions: { [string]: () -> () })
	local function attach(item: Instance)
		local kind = item:GetAttribute("Stand")
		if not item:IsA("BasePart") or type(kind) ~= "string" or not actions[kind] or item:FindFirstChild("MoBang") then
			return
		end
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "MoBang"
		prompt.ObjectText = Strings.get(TITLES[kind])
		prompt.ActionText = Strings.get("OpenStand")
		prompt.KeyboardKeyCode = Enum.KeyCode.R -- E đã dùng để thổi
		prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 11
		prompt.RequiresLineOfSight = false
		prompt.Triggered:Connect(function()
			actions[kind]()
		end)
		prompt.Parent = item
	end
	Workspace.ChildAdded:Connect(attach)
	for _, item in Workspace:GetChildren() do
		attach(item)
	end
end

return StandPrompts
