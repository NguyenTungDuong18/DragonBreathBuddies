-- Đo lên/xuống rồng trong Studio thật. Cách dùng: chạy game, hatch + DebugAction "Grow" tới Thiếu niên (1 lần) hoặc Trưởng thành (3 lần),
-- rồi dán file này vào mcp__Roblox_Studio__execute_luau (datamodel Client) kèm dòng cuối `return PROBE(8, 4.6, 2.9)`.
-- Đo tại Heartbeat (sau vật lý): vị trí HumanoidRootPart, LowerTorso, Head, camera. Chỉ số: gia tốc tương đương a = 2r/(dt1*dt2),
-- r = độ lệch của mẫu giữa so với đường thẳng nối hai mẫu bên cạnh (không nhạy với vận tốc đều, nhạy với giật cục). Bỏ khung khựng > 80 ms.
-- PROBE(số lần, giây chờ trước khi xuống, độ dài cửa sổ "lên" tính bằng giây)
function PROBE(N, mountWait, window)
	local Players, RunService, Workspace, RS = game:GetService("Players"), game:GetService("RunService"), game:GetService("Workspace"), game:GetService("ReplicatedStorage")
	local P = Players.LocalPlayer
	local rows, conn = {}, nil
	local function start()
		table.clear(rows)
		conn = RunService.Heartbeat:Connect(function()
			local ch = P.Character
			local root, low, head, cam = ch and ch:FindFirstChild("HumanoidRootPart"), ch and ch:FindFirstChild("LowerTorso"), ch and ch:FindFirstChild("Head"), Workspace.CurrentCamera
			if root and low and head and cam then
				table.insert(rows, { os.clock(), root.Position, low.Position, head.Position, cam.CFrame.Position, cam.FieldOfView, cam.CFrame.LookVector })
			end
		end)
	end
	local function stop() if conn then conn:Disconnect() conn = nil end end
	local function series(idx, from, to)
		local worst, wat, list = 0, 0, {}
		for i = 2, #rows - 1 do
			local a, b, c = rows[i - 1], rows[i], rows[i + 1]
			if b[1] >= from and b[1] <= to then
				local d1, d2 = b[1] - a[1], c[1] - b[1]
				if d1 > 0.08 or d2 > 0.08 then continue end
				local r = (b[idx] - a[idx]:Lerp(c[idx], d1 / (d1 + d2))).Magnitude
				local acc = 2 * r / (d1 * d2)
				table.insert(list, acc)
				if acc > worst then worst, wat = acc, b[1] - from end
			end
		end
		table.sort(list)
		return worst, wat, list[math.max(1, math.floor(#list * 0.95))] or 0
	end
	local function turn(from, to) -- tốc độ quay camera, đo trên cửa sổ >= 0.1 giây
		local worst, j = 0, 1
		for i = 1, #rows do
			if rows[i][1] >= from and rows[i][1] <= to then
				j = math.max(j, i)
				while j < #rows and rows[j][1] - rows[i][1] < 0.1 do j += 1 end
				if rows[j][1] - rows[i][1] >= 0.1 and rows[j][1] <= to then
					worst = math.max(worst, math.acos(math.clamp(rows[i][7]:Dot(rows[j][7]), -1, 1)) / (rows[j][1] - rows[i][1]))
				end
			end
		end
		return worst
	end
	local function fov(from, to)
		local worst = 0
		for i = 2, #rows do
			if rows[i][1] >= from and rows[i][1] <= to and rows[i][1] - rows[i - 1][1] < 0.08 then worst = math.max(worst, math.abs(rows[i][6] - rows[i - 1][6]) / (rows[i][1] - rows[i - 1][1])) end
		end
		return worst
	end
	local names = { [2] = "root", [3] = "pelvis", [4] = "head", [5] = "cam" }
	local function report(tag, from, to)
		local sum, n, mx = 0, 0, 0
		for i = 2, #rows do if rows[i][1] >= from and rows[i][1] <= to then local d = rows[i][1] - rows[i - 1][1] sum += d n += 1 mx = math.max(mx, d) end end
		local line = { tag, string.format("fps %.0f maxdt %.0fms", n / sum, mx * 1000) }
		for _, idx in { 2, 3, 4, 5 } do
			local w, at, p95 = series(idx, from, to)
			table.insert(line, string.format("%s a=%.0f@%.2f p95=%.0f", names[idx], w, at, p95))
		end
		table.insert(line, string.format("camturn %.2f rad/s fov %.1f/s", turn(from, to), fov(from, to)))
		return table.concat(line, " | ")
	end
	local out = {}
	for i = 1, N do
		start()
		task.wait(0.5)
		local t0 = os.clock()
		RS.DBBRemotes.Mount:FireServer(true)
		task.wait(mountWait)
		local t1 = os.clock()
		RS.DBBRemotes.Mount:FireServer(false)
		task.wait(3.2)
		stop()
		table.insert(out, report("lên " .. i, t0, t0 + window))
		table.insert(out, report("xuống " .. i, t1, t1 + 2.0))
		task.wait(1.5)
	end
	return table.concat(out, "\n")
end
