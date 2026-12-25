-- Đo bản thu thật ngay trong Studio (chế độ Edit), không phát ra loa. Chạy bằng execute_luau: dán DS = "Khoa ma ma ma\n..." (tieng_that.txt) lên đầu.
-- In mỗi dòng: khóa|mã|giây|bắt đầu nghe thấy|hết nghe thấy|giây đỉnh|to (RMS cao nhất)|đỉnh|%<200Hz|%200-2k|%2-6k|%>6k|người đăng|tên
local RunService, Market = game:GetService("RunService"), game:GetService("MarketplaceService")
local folder = Instance.new("Folder")
folder.Name = "DBB_DoTieng"
folder.Parent = game:GetService("SoundService")
local out, busy = {}, 0
local BANDS = { 200, 2000, 6000, 24000 }
local function measure(key: string, id: string)
	local player = Instance.new("AudioPlayer")
	player.Asset, player.Parent = "rbxassetid://" .. id, folder
	local began = os.clock()
	repeat task.wait(0.1) until player.IsReady or os.clock() - began > 20
	if not player.IsReady then
		return `{key}|{id}|LOI khong nap`
	end
	local meter, wire = Instance.new("AudioAnalyzer"), Instance.new("Wire")
	meter.Parent, wire.Parent = folder, folder
	wire.SourceInstance, wire.TargetInstance = player, meter
	local length, count = player.TimeLength, 0
	local ok, wave = pcall(player.GetWaveformAsync, player, NumberRange.new(0, length), math.clamp(math.floor(length * 200), 100, 2000))
	local first, last = 0, length
	if ok then
		local top = 0
		for _, v in wave do
			top = math.max(top, math.abs(v))
		end
		count = #wave
		for i, v in wave do
			if math.abs(v) > top * 0.08 then
				first = (i - 1) / count * length
				break
			end
		end
		for i = count, 1, -1 do
			if math.abs(wave[i]) > top * 0.04 then
				last = i / count * length
				break
			end
		end
	end
	local rms, peak, rmsAt, bands = 0, 0, 0, { 0, 0, 0, 0 }
	player:Play()
	local stop = os.clock() + math.min(length, 12) + 0.3
	while os.clock() < stop do
		RunService.Heartbeat:Wait()
		if meter.RmsLevel > rms then
			rms, rmsAt = meter.RmsLevel, player.TimePosition
		end
		peak = math.max(peak, meter.PeakLevel)
		local spectrum = meter:GetSpectrum()
		for i, v in spectrum do
			local hz = (i - 0.5) / #spectrum * 24000
			for b, top in BANDS do
				if hz < top then
					bands[b] += v * v
					break
				end
			end
		end
	end
	local total = math.max(1e-9, bands[1] + bands[2] + bands[3] + bands[4])
	local infoOk, info = pcall(Market.GetProductInfo, Market, tonumber(id))
	return string.format("%s|%s|%.2f|%.3f|%.3f|%.2f|%.3f|%.3f|%d|%d|%d|%d|%s|%s", key, id, length, first, last, rmsAt, rms, peak,
		bands[1] / total * 100, bands[2] / total * 100, bands[3] / total * 100, bands[4] / total * 100,
		if infoOk then info.Creator.Name else "?", if infoOk then info.Name else "?")
end
for line in string.gmatch(DS, "[^\n]+") do
	local ids = string.split(line, " ")
	for i = 2, #ids do
		while busy >= 40 do
			task.wait(0.1)
		end
		busy += 1
		task.spawn(function()
			local ok, text = pcall(measure, if #ids > 2 then ids[1] .. (i - 1) else ids[1], ids[i])
			table.insert(out, if ok then text else `{ids[1]}|{ids[i]}|LOI {text}`)
			busy -= 1
		end)
	end
end
while busy > 0 do
	task.wait(0.2)
end
folder:Destroy()
table.sort(out)
return table.concat(out, "\n")
