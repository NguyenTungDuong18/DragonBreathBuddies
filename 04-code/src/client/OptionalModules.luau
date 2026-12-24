--!strict
-- OptionalModules: nạp module của đội Rồng và đội VFX. Thiếu hoặc lỗi thì cảnh báo, game vẫn chạy.
local OptionalModules = {}

local TIMEOUT = 15

function OptionalModules.load(parent: Instance?, name: string, requiredFunction: string): any
	local moduleScript = parent and parent:FindFirstChild(name)
	if not moduleScript or not moduleScript:IsA("ModuleScript") then
		warn(`[DBB] Thiếu module {name}, dùng bản tạm`)
		return nil
	end
	local done, ok, result = false, false, nil :: any
	task.spawn(function()
		ok, result = pcall(require, moduleScript)
		done = true
	end)
	local started = os.clock()
	while not done and os.clock() - started < TIMEOUT do
		task.wait()
	end
	if not done or not ok or type(result) ~= "table" or type(result[requiredFunction]) ~= "function" then
		warn(`[DBB] Module {name} không dùng được, dùng bản tạm: {if done then tostring(result) else "quá thời gian chờ"}`)
		return nil
	end
	return result
end

return OptionalModules
