--!nocheck
-- Đo trong Studio: thời gian từ lúc bấm tới lúc có phản hồi trên máy mình, và khung hình xấu nhất.
-- Kết quả in ra Output với tiền tố [DO]. Chỉ có trong bản xem-danh.
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local DBB = script.Parent:WaitForChild("DBB")
local Effects = require(DBB:WaitForChild("EffectsController"))
local Dragon = require(DBB:WaitForChild("DragonController"))

local lastPress, lastKey = 0, ""
UserInputService.InputBegan:Connect(function(input)
	lastPress, lastKey = os.clock(), input.KeyCode.Name
end)
local function wrap(tbl, name, label)
	local original = tbl[name]
	tbl[name] = function(...)
		if os.clock() - lastPress < 0.5 then
			print(string.format("[DO] %s phản hồi sau %.1f ms (phím %s)", label, (os.clock() - lastPress) * 1000, lastKey))
			lastPress = -10
		end
		return original(...)
	end
end
wrap(Effects, "startBreath", "phun hơi")
wrap(Effects, "playSkill", "chiêu")
wrap(Effects, "playFusion", "Hợp Hơi")
wrap(Dragon, "cast", "rồng gồng")

local frames, worst, over, total, list = 0, 0, 0, 0, {}
RunService.RenderStepped:Connect(function(dt)
	frames += 1
	total += dt
	worst = math.max(worst, dt)
	if dt > 0.025 then over += 1 end
	table.insert(list, dt)
end)
task.spawn(function()
	while true do
		task.wait(10)
		table.sort(list)
		local p99 = list[math.max(1, math.floor(#list * 0.99))] or 0
		print(string.format("[DO] 10 giây: %d khung, trung bình %.1f ms, p99 %.1f ms, xấu nhất %.1f ms, %d khung trên 25 ms, FPS %.0f", frames, total / math.max(frames, 1) * 1000, p99 * 1000, worst * 1000, over, frames / total))
		frames, worst, over, total, list = 0, 0, 0, 0, {}
	end
end)

game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.Chat, false)
