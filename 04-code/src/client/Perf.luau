--!strict
-- Perf: đồng hồ đo thời gian script từng phần, chỉ chạy trong Studio. Hud in kết quả ở dòng nhắc phím thử.
local RunService = game:GetService("RunService")

local Perf = {}

local on = RunService:IsStudio()
local total: { [string]: number } = {}
local frames = 0

function Perf.start(): number
	return if on then os.clock() else 0
end

-- Cộng thời gian từ `from` tới giờ vào mục `name`, trả về mốc mới để đo tiếp phần sau
function Perf.lap(name: string, from: number): number
	if not on then
		return 0
	end
	local now = os.clock()
	total[name] = (total[name] or 0) + now - from
	return now
end

function Perf.frame()
	frames += 1
end

-- "Rồng 2.1 · Aura 1.4": mili giây trung bình mỗi khung hình, lớn trước
function Perf.report(): string
	local list: { { name: string, ms: number } } = {}
	for name, seconds in total do
		table.insert(list, { name = name, ms = seconds / math.max(1, frames) * 1000 })
	end
	table.sort(list, function(a: { name: string, ms: number }, b: { name: string, ms: number })
		return a.ms > b.ms
	end)
	local parts = {}
	for i = 1, math.min(9, #list) do
		table.insert(parts, string.format("%s %.1f", list[i].name, list[i].ms))
	end
	table.clear(total)
	frames = 0
	-- Thứ hay phình dần: số Instance, bộ nhớ mesh, bộ nhớ Lua
	local stats = game:GetService("Stats")
	local ok, memory = pcall(function()
		return string.format(
			" | Instance %d · tổng %d MB · mesh %d · Lua %d",
			stats.InstanceCount,
			stats:GetTotalMemoryUsageMb(),
			stats:GetMemoryUsageMbForTag(Enum.DeveloperMemoryTag.GraphicsMeshParts),
			gcinfo() / 1024
		)
	end)
	return table.concat(parts, " · ") .. (if ok then memory else "")
end

return Perf
