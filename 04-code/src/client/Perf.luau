--!strict
-- Perf: số FPS cho người chơi (khi bật cài đặt showFps) và đồng hồ đo thời gian script từng phần, chỉ chạy trong Studio.
-- Hud in kết quả đo ở dòng nhắc phím thử.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Settings = require(script.Parent.Settings)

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

local fpsCount, fpsSince, fpsNow = 0, os.clock(), 0
local fpsLabel: TextLabel? = nil

-- Số khung hình mỗi giây, cập nhật nửa giây một lần
function Perf.fps(): number
	return fpsNow
end

local function showFps()
	local gui = Players.LocalPlayer and Players.LocalPlayer:FindFirstChild("PlayerGui")
	if not gui then
		return
	end
	if not fpsLabel then
		local screen = Instance.new("ScreenGui")
		screen.Name = "DBBFps"
		screen.ResetOnSpawn = false
		screen.DisplayOrder = 50
		local label = Instance.new("TextLabel")
		label.AnchorPoint = Vector2.new(1, 0)
		label.Position = UDim2.new(1, -10, 0, 156) -- dưới thanh nút góc phải
		label.Size = UDim2.fromOffset(96, 26)
		label.BackgroundColor3 = Color3.new(0, 0, 0)
		label.BackgroundTransparency = 0.55
		label.TextColor3 = Color3.new(1, 1, 1)
		label.TextSize = 18
		label.Font = Enum.Font.GothamBold
		label.Parent = screen
		Instance.new("UICorner").Parent = label
		screen.Parent = gui
		fpsLabel = label
	end
	local label = fpsLabel :: TextLabel
	(label.Parent :: ScreenGui).Enabled = true
	label.Text = string.format("%d FPS", fpsNow)
	label.TextColor3 = if fpsNow >= 50 then Color3.fromRGB(160, 255, 170) elseif fpsNow >= 30 then Color3.fromRGB(255, 232, 130) else Color3.fromRGB(255, 150, 140)
end

function Perf.frame()
	frames += 1
	fpsCount += 1
	local now = os.clock()
	if now - fpsSince >= 0.5 then
		fpsNow = math.floor(fpsCount / (now - fpsSince) + 0.5)
		fpsCount, fpsSince = 0, now
		if Settings.get("showFps") then
			showFps()
		elseif fpsLabel then
			(fpsLabel.Parent :: ScreenGui).Enabled = false
		end
	end
end

-- Số đếm để so các mức đồ họa: Instance, bộ nhớ mesh, bộ nhớ tổng
function Perf.snapshot(): { instances: number, meshMb: number, totalMb: number }
	local stats = game:GetService("Stats")
	return {
		instances = stats.InstanceCount,
		meshMb = stats:GetMemoryUsageMbForTag(Enum.DeveloperMemoryTag.GraphicsMeshParts),
		totalMb = stats:GetTotalMemoryUsageMb(),
	}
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
