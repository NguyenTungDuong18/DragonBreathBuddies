-- Đo mức to cả tiếng sau khi chồng lớp (cao độ, EQ, độ trễ, volume như lúc chơi), trong Studio chế độ Edit, không ra loa. Chạy bằng execute_luau.
-- In mỗi dòng: nhóm|tiếng|A: to nhất, to bé nhất giữa các biến thể, đỉnh, giây bắt đầu nghe, %<200, %200-2k, %2-6k, %>6k|B: to, đỉnh, giây bắt đầu, phổ
-- shortcut: chưa tính vang, nén nhóm và méo; đủ để so giữa các tiếng, số cuối cùng nghe ra loa sẽ thấp hơn
local RunService = game:GetService("RunService")
local Audio = game:GetService("StarterPlayer").StarterPlayerScripts.DBB.Audio
local Recipes, Book, Pool = require(Audio.Recipes), require(Audio.SoundBook), require(Audio.SoundPool)
local folder = Instance.new("Folder")
folder.Name = "DBB_DoTron"
folder.Parent = game:GetService("SoundService")
local SCALE = 4 -- AudioPlayer.Volume tối đa 3 nên chia ra rồi nhân lại
local BANDS = { 200, 2000, 6000, 24000 }

local function wire(from, to)
	local w = Instance.new("Wire")
	w.SourceInstance, w.TargetInstance, w.Parent = from, to, folder
end

local function measure(entry, parts) -- parts: { { at, source } }
	local meter = Instance.new("AudioAnalyzer")
	meter.Parent = folder
	-- AudioAnalyzer báo RMS cao gấp 2,6 lần khi chỉ có một luồng vào: luôn cho thêm một luồng gần như im để mọi số so được với nhau
	local quiet = Instance.new("AudioPlayer")
	quiet.Asset, quiet.Volume, quiet.Looping, quiet.Parent = "rbxassetid://9118748093", 0.0001, true, folder
	wire(quiet, meter)
	repeat
		task.wait(0.05)
	until quiet.IsReady
	quiet:Play()
	local players, stop = {}, 0
	for _, part in parts do
		local source = part.source
		local player = Instance.new("AudioPlayer")
		player.Asset = source.id
		player.PlaybackRegion = if source.to > source.from then NumberRange.new(source.from, source.to) else NumberRange.new(0, 60)
		player.PlaybackSpeed, player.Volume, player.Parent = source.speed, math.min(3, entry.volume * source.volume / SCALE), folder
		if source.eq then
			local eq = Instance.new("AudioEqualizer")
			eq.LowGain, eq.MidGain, eq.HighGain, eq.Parent = source.eq[1], source.eq[2], source.eq[3], folder
			wire(player, eq)
			wire(eq, meter)
		else
			wire(player, meter)
		end
		table.insert(players, { player = player, at = part.at, from = source.from })
		stop = math.max(stop, part.at + (if source.to > source.from then source.to - source.from else 2) / source.speed)
	end
	local began = os.clock()
	for _, item in players do
		repeat
			task.wait(0.05)
		until item.player.IsReady or os.clock() - began > 25
		item.player.TimePosition = item.from
	end
	began = os.clock()
	stop = math.min(stop, 6) + 0.1
	local rms, peak, trace, bands = 0, 0, {}, { 0, 0, 0, 0 }
	while os.clock() - began < stop do
		for _, item in players do
			if item.at and os.clock() - began >= item.at then
				item.at = nil
				item.player:Play()
			end
		end
		RunService.Heartbeat:Wait()
		rms, peak = math.max(rms, meter.RmsLevel), math.max(peak, meter.PeakLevel)
		table.insert(trace, { os.clock() - began, meter.RmsLevel })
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
	quiet:Destroy()
	local onset = -1
	for _, p in trace do
		if p[2] > rms * 0.25 then
			onset = p[1]
			break
		end
	end
	local total = math.max(1e-9, bands[1] + bands[2] + bands[3] + bands[4])
	for i, v in bands do
		bands[i] = math.floor(v / total * 100 + 0.5)
	end
	return rms * SCALE, peak * SCALE, onset, table.concat(bands, "/")
end

local out, busy = {}, 0
local function job(f)
	while busy >= 14 do
		task.wait(0.05)
	end
	busy += 1
	task.spawn(function()
		local ok, err = pcall(f)
		if not ok then
			table.insert(out, "LOI " .. tostring(err))
		end
		busy -= 1
	end)
end
for _, name in ONLY or Recipes.names do
	job(function()
		local recipe = Recipes.book[name]
		local base = string.gsub(name, "%d$", "")
		local entry = Book.entries[name] or Book.entries[base]
		local top, low, peak, onset, spectrum = 0, math.huge, 0, 0, ""
		for take = 1, math.min(3, #recipe.layers[1].sources) do
			local parts = {}
			for _, layer in recipe.layers do
				table.insert(parts, { at = layer.at, source = layer.sources[(take - 1) % #layer.sources + 1] })
			end
			local r, p, o, s = measure(entry, parts)
			if r > top then
				top, spectrum = r, s
			end
			low, peak, onset = math.min(low, r), math.max(peak, p), math.max(onset, o)
		end
		local old = "không có"
		local source = Pool.sourceOf(if entry.variants > 1 and name == base then name .. "1" else name)
		if source and source.real then
			local r, p, o, s = measure(entry, { { at = 0, source = source } })
			old = string.format("%.3f|%.2f|%.2f|%s", r, p, o, s)
		end
		table.insert(out, string.format("%s|%s|%.3f|%.3f|%.2f|%.2f|%s|%s", recipe.group, name, top, low, peak, onset, spectrum, old))
	end)
end
while busy > 0 do
	task.wait(0.2)
end
folder:Destroy()
table.sort(out)
return table.concat(out, "\n")
