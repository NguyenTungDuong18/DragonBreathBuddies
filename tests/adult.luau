-- Kiểm thử AdultAnimator và YouthAnimator ngoài Roblox: tools/lune run tests/adult.luau
-- Chứng minh: không NaN, yên êm, GetSpine liên tục, ngắm đúng giới hạn và không phun xuyên thân, chi phí 16 con rồng.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local luau = require("@lune/luau")
local process = require("@lune/process")
local R = process.cwd .. "src/"
local CF, V3 = roblox.CFrame, roblox.Vector3
local mock = { GetService = function() return { WaitForChild = function() return { WaitForChild = function() return 1 end } end } end }
math.randomseed(11)
local function rnd(a, b) return a + (b - a) * math.random() end
local rand = { new = function() return { NextInteger = function(_, a) return a end, NextNumber = function(_, a, b) return rnd(a or 0, b or 1) end } end }
local function load(name)
	return luau.load(luau.compile(fs.readFile(R .. "client/" .. name .. ".luau"), { optimizationLevel = 2, debugLevel = 1 }), {
		environment = { game = mock, require = function() return {} end, CFrame = CF, Vector3 = V3, Random = rand, Instance = roblox.Instance, warn = warn, print = print }, injectGlobals = true, debugName = name })()
end
local function meshOf(name) return luau.load(luau.compile(fs.readFile(R .. "shared/MeshData/" .. name .. ".luau")), { debugName = "d" })() end
local STATES = { "Idle", "Run", "Fly", "FlyFast", "Hover", "Breath", "Happy", "Sleep", "Bow", "Roar", "Rest" }
local AIR = { Fly = true, FlyFast = true, Hover = true }
local ANCHORS = { "Head", "HeadTop", "Muzzle", "Neck", "Chest", "Back", "Hip", "TailMid", "TailTip", "PawFL", "PawFR", "PawBL", "PawBR", "EyeL", "EyeR" }
local function ok(cond, message) if not cond then error(message, 2) end end
local function sane(cf, limit, message) for _, c in { cf:GetComponents() } do ok(c == c and math.abs(c) < limit, message) end end

-- Khung xương và ngân sách hình của bản nâng cấp: xương phải y nguyên bản gốc (tên, cha, vị trí nghỉ) để AdultAnimator, Fit, hào quang, yên không lệch.
local BONES0 = {
	Fire = "Root,0,0.00000,4.88942,-0.57175;Spine2,1,0.00000,4.88942,-0.57175;Spine1,2,0.00000,4.79496,-1.58542;Neck1,3,0.00000,5.33324,-3.85566;Neck2,4,0.00000,6.67352,-4.84962;Neck3,5,0.00000,8.43369,-4.91693;Head,6,0.00000,11.62500,-5.61100;Jaw,7,0.00000,11.36460,-6.20620;Beard,8,0.00000,10.99260,-8.40100;ManeL1,7,-0.78120,11.99700,-5.61100;ManeL2,10,-1.22760,11.81100,-3.84400;ManeR1,7,0.78120,11.99700,-5.61100;ManeR2,12,1.22760,11.81100,-3.84400;ManeC1,7,0.00000,12.66660,-5.61100;ManeC2,14,0.00000,12.96420,-3.84400;WhiskerL1,7,-0.44640,11.81100,-8.54980;WhiskerL2,16,-1.39500,11.58780,-7.19200;WhiskerR1,7,0.44640,11.81100,-8.54980;WhiskerR2,18,1.39500,11.58780,-7.19200;EyelidL,7,-0.59143,12.11023,-6.82941;EyelidR,7,0.59143,12.11023,-6.82941;ManeN1,6,0.00000,9.43391,-4.06097;ManeN2,22,0.00000,8.57026,-3.12767;ManeM1,5,0.00000,7.48280,-4.05521;ManeM2,24,0.00000,6.69299,-3.10009;LegFL1,3,-0.93000,4.21600,-2.66600;LegFL2,26,-1.64300,2.57300,-1.67400;LegFL3,27,-1.51900,0.86800,-2.92950;LegFR1,3,0.93000,4.21600,-2.66600;LegFR2,29,1.64300,2.57300,-1.67400;LegFR3,30,1.51900,0.86800,-2.92950;Spine3,2,0.00000,5.08521,0.85761;Spine4,32,0.00000,5.22900,2.71800;Spine5,33,0.00000,4.73131,4.92986;Tail1,34,0.00000,3.56282,6.75177;Tail2,35,0.00000,2.59342,8.68219;Tail3,36,0.00000,2.31595,10.81374;Tail4,37,0.00000,2.88838,12.89404;Tail5,38,0.00000,3.12977,15.02342;Tail6,39,0.00000,2.44179,17.07216;Tail7,40,0.00000,2.36192,19.19382;Tail8,41,0.00000,3.69341,20.85175;TailTip,42,0.00000,5.73500,21.62250;LegBL1,33,-0.89900,4.24700,4.06100;LegBL2,44,-1.70500,2.63500,3.06900;LegBL3,45,-1.58100,0.96100,4.80500;LegBR1,33,0.89900,4.24700,4.06100;LegBR2,47,1.70500,2.63500,3.06900;LegBR3,48,1.58100,0.96100,4.80500",
	Wind = "Root,0,0.00000,4.88942,-0.57175;Spine2,1,0.00000,4.88942,-0.57175;Spine1,2,0.00000,4.79496,-1.58542;Neck1,3,0.00000,5.33324,-3.85566;Neck2,4,0.00000,6.67352,-4.84962;Neck3,5,0.00000,8.43369,-4.91693;Head,6,0.00000,11.62500,-5.61100;Jaw,7,0.00000,11.36460,-6.20620;Beard,8,0.00000,10.99260,-8.40100;ManeL1,7,-0.78120,11.99700,-5.61100;ManeL2,10,-1.22760,11.81100,-3.84400;ManeR1,7,0.78120,11.99700,-5.61100;ManeR2,12,1.22760,11.81100,-3.84400;ManeC1,7,0.00000,12.66660,-5.61100;ManeC2,14,0.00000,12.96420,-3.84400;WhiskerL1,7,-0.44640,11.81100,-8.54980;WhiskerL2,16,-1.39500,11.58780,-7.19200;WhiskerR1,7,0.44640,11.81100,-8.54980;WhiskerR2,18,1.39500,11.58780,-7.19200;EyelidL,7,-0.59143,12.11023,-6.82941;EyelidR,7,0.59143,12.11023,-6.82941;ManeN1,6,0.00000,9.43431,-4.09463;ManeN2,22,0.00000,8.57071,-3.16507;ManeM1,5,0.00000,7.47591,-4.16026;ManeM2,24,0.00000,6.68533,-3.21682;LegFL1,3,-0.93000,4.21600,-2.66600;LegFL2,26,-1.64300,2.57300,-1.67400;LegFL3,27,-1.51900,0.86800,-2.92950;LegFR1,3,0.93000,4.21600,-2.66600;LegFR2,29,1.64300,2.57300,-1.67400;LegFR3,30,1.51900,0.86800,-2.92950;Spine3,2,0.00000,5.08521,0.85761;Spine4,32,0.00000,5.22900,2.71800;Spine5,33,0.00000,4.73131,4.92986;Tail1,34,0.00000,3.56282,6.75177;Tail2,35,0.00000,2.59342,8.68219;Tail3,36,0.00000,2.31595,10.81374;Tail4,37,0.00000,2.88838,12.89404;Tail5,38,0.00000,3.12977,15.02342;Tail6,39,0.00000,2.44179,17.07216;Tail7,40,0.00000,2.36192,19.19382;Tail8,41,0.00000,3.69341,20.85175;TailTip,42,0.00000,5.73500,21.62250;LegBL1,33,-0.89900,4.24700,4.06100;LegBL2,44,-1.70500,2.63500,3.06900;LegBL3,45,-1.58100,0.96100,4.80500;LegBR1,33,0.89900,4.24700,4.06100;LegBR2,47,1.70500,2.63500,3.06900;LegBR3,48,1.58100,0.96100,4.80500",
	Ice = "Root,0,0.00000,4.88942,-0.57175;Spine2,1,0.00000,4.88942,-0.57175;Spine1,2,0.00000,4.79496,-1.58542;Neck1,3,0.00000,5.33324,-3.85566;Neck2,4,0.00000,6.67352,-4.84962;Neck3,5,0.00000,8.43369,-4.91693;Head,6,0.00000,11.62500,-5.61100;Jaw,7,0.00000,11.36460,-6.20620;Beard,8,0.00000,10.99260,-8.40100;ManeL1,7,-0.78120,11.99700,-5.61100;ManeL2,10,-1.22760,11.81100,-3.84400;ManeR1,7,0.78120,11.99700,-5.61100;ManeR2,12,1.22760,11.81100,-3.84400;ManeC1,7,0.00000,12.66660,-5.61100;ManeC2,14,0.00000,12.96420,-3.84400;WhiskerL1,7,-0.44640,11.81100,-8.54980;WhiskerL2,16,-1.39500,11.58780,-7.19200;WhiskerR1,7,0.44640,11.81100,-8.54980;WhiskerR2,18,1.39500,11.58780,-7.19200;EyelidL,7,-0.59143,12.11023,-6.82941;EyelidR,7,0.59143,12.11023,-6.82941;ManeN1,6,0.00000,9.43404,-4.07219;ManeN2,22,0.00000,8.57041,-3.14014;ManeM1,5,0.00000,7.48051,-4.09022;ManeM2,24,0.00000,6.69043,-3.13900;LegFL1,3,-0.93000,4.21600,-2.66600;LegFL2,26,-1.64300,2.57300,-1.67400;LegFL3,27,-1.51900,0.86800,-2.92950;LegFR1,3,0.93000,4.21600,-2.66600;LegFR2,29,1.64300,2.57300,-1.67400;LegFR3,30,1.51900,0.86800,-2.92950;Spine3,2,0.00000,5.08521,0.85761;Spine4,32,0.00000,5.22900,2.71800;Spine5,33,0.00000,4.73131,4.92986;Tail1,34,0.00000,3.56282,6.75177;Tail2,35,0.00000,2.59342,8.68219;Tail3,36,0.00000,2.31595,10.81374;Tail4,37,0.00000,2.88838,12.89404;Tail5,38,0.00000,3.12977,15.02342;Tail6,39,0.00000,2.44179,17.07216;Tail7,40,0.00000,2.36192,19.19382;Tail8,41,0.00000,3.69341,20.85175;TailTip,42,0.00000,5.73500,21.62250;LegBL1,33,-0.89900,4.24700,4.06100;LegBL2,44,-1.70500,2.63500,3.06900;LegBL3,45,-1.58100,0.96100,4.80500;LegBR1,33,0.89900,4.24700,4.06100;LegBR2,47,1.70500,2.63500,3.06900;LegBR3,48,1.58100,0.96100,4.80500",
	Storm = "Root,0,0.00000,4.88942,-0.57175;Spine2,1,0.00000,4.88942,-0.57175;Spine1,2,0.00000,4.79496,-1.58542;Neck1,3,0.00000,5.33324,-3.85566;Neck2,4,0.00000,6.67352,-4.84962;Neck3,5,0.00000,8.43369,-4.91693;Head,6,0.00000,11.62500,-5.61100;Jaw,7,0.00000,11.36460,-6.20620;Beard,8,0.00000,10.99260,-8.40100;ManeL1,7,-0.78120,11.99700,-5.61100;ManeL2,10,-1.22760,11.81100,-3.84400;ManeR1,7,0.78120,11.99700,-5.61100;ManeR2,12,1.22760,11.81100,-3.84400;ManeC1,7,0.00000,12.66660,-5.61100;ManeC2,14,0.00000,12.96420,-3.84400;WhiskerL1,7,-0.44640,11.81100,-8.54980;WhiskerL2,16,-1.39500,11.58780,-7.19200;WhiskerR1,7,0.44640,11.81100,-8.54980;WhiskerR2,18,1.39500,11.58780,-7.19200;EyelidL,7,-0.59143,12.11023,-6.82941;EyelidR,7,0.59143,12.11023,-6.82941;ManeN1,6,0.00000,9.43397,-4.06658;ManeN2,22,0.00000,8.57033,-3.13390;ManeM1,5,0.00000,7.48166,-4.07271;ManeM2,24,0.00000,6.69171,-3.11955;LegFL1,3,-0.93000,4.21600,-2.66600;LegFL2,26,-1.64300,2.57300,-1.67400;LegFL3,27,-1.51900,0.86800,-2.92950;LegFR1,3,0.93000,4.21600,-2.66600;LegFR2,29,1.64300,2.57300,-1.67400;LegFR3,30,1.51900,0.86800,-2.92950;Spine3,2,0.00000,5.08521,0.85761;Spine4,32,0.00000,5.22900,2.71800;Spine5,33,0.00000,4.73131,4.92986;Tail1,34,0.00000,3.56282,6.75177;Tail2,35,0.00000,2.59342,8.68219;Tail3,36,0.00000,2.31595,10.81374;Tail4,37,0.00000,2.88838,12.89404;Tail5,38,0.00000,3.12977,15.02342;Tail6,39,0.00000,2.44179,17.07216;Tail7,40,0.00000,2.36192,19.19382;Tail8,41,0.00000,3.69341,20.85175;TailTip,42,0.00000,5.73500,21.62250;LegBL1,33,-0.89900,4.24700,4.06100;LegBL2,44,-1.70500,2.63500,3.06900;LegBL3,45,-1.58100,0.96100,4.80500;LegBR1,33,0.89900,4.24700,4.06100;LegBR2,47,1.70500,2.63500,3.06900;LegBR3,48,1.58100,0.96100,4.80500",
}
local SIZE0 = { Fire = 707229, Wind = 714809, Ice = 679749, Storm = 702121 } -- cỡ file Luau bản gốc (byte)
for el, text in BONES0 do
	local data = meshOf("Dragon" .. "Adult" .. el)
	local n = 0
	for entry in string.gmatch(text, "[^;]+") do
		n += 1
		local name, parent, x, y, z = string.match(entry, "^([%w_]+),(%d+),([%-%.%d]+),([%-%.%d]+),([%-%.%d]+)$")
		local b = data.bones[n]
		ok(b ~= nil and b.name == name, `xương {el} #{n} đổi tên: {b and b.name} khác {name}`)
		ok(b.parent == tonumber(parent), `xương {el} {name} đổi cha`)
		ok(math.abs(b.pos[1] - tonumber(x)) < 2e-3 and math.abs(b.pos[2] - tonumber(y)) < 2e-3 and math.abs(b.pos[3] - tonumber(z)) < 2e-3, `xương {el} {name} lệch vị trí nghỉ`)
	end
	ok(#data.bones == n, `{el}: số xương {#data.bones} khác bản gốc {n}`)
	ok(data.mesh.triangles <= 19500 and data.mesh.vertices <= 60000, `{el}: mesh chính quá ngân sách ({data.mesh.triangles} tam giác, {data.mesh.vertices} đỉnh)`)
	ok(data.outline.triangles <= 8000, `{el}: viền quá ngân sách ({data.outline.triangles})`)
	ok(#fs.readFile(R .. "shared/MeshData/DragonAdult" .. el .. ".luau") <= SIZE0[el] * 1.3, `{el}: file Luau quá 1,3 lần cỡ cũ`)
	print(string.format("Adult %-5s ngân sách: %d tam giác chính, %d đỉnh, %d tam giác viền, file %d KB (%.2f lần cũ), %d xương khớp bản gốc", el, data.mesh.triangles, data.mesh.vertices, data.outline.triangles, #fs.readFile(R .. "shared/MeshData/DragonAdult" .. el .. ".luau") // 1024, #fs.readFile(R .. "shared/MeshData/DragonAdult" .. el .. ".luau") / SIZE0[el], n))
end

for _, kind in { "Youth", "Adult" } do
	local T = load(kind .. "Animator")._test
	local size = if kind == "Adult" then 2.75 else 1
	local bones0
	for _, el in { "Fire", "Wind", "Ice", "Storm" } do
		local data = meshOf("Dragon" .. kind .. el)
		bones0 = bones0 or #data.bones
		ok(#data.bones == bones0, "số xương khác nhau giữa các hệ")
		local seatMax, jointMax, jointName, spineMax, bendMax = 0, 0, "", 0, 0
		for _, fps in { 15, 30, 60, 144, 0 } do
			local d = T.newState(el, data.bones)
			local cf, yaw, turn, wantTurn, speed, want, climb, ridden = CF.new(0, 30, 0), 0, 0, 0, 0, 0, 0, false
			local time, nextChange, lastSeat, last, state = 0, 0, nil, nil, "Idle"
			while time < 45 do
				local dt = if fps == 0 then ({ 0, 1 / 240, 1 / 60, 1 / 20, 0.1, 0.4 })[math.random(1, 6)] else 1 / fps
				time += dt
				if time >= nextChange then
					nextChange = time + rnd(0.1, 3)
					state = STATES[math.random(1, #STATES)]
					wantTurn, climb = rnd(-1.4, 1.4), rnd(-0.6, 0.6)
					want = if AIR[state] then (if state == "Hover" then rnd(0, 6) else rnd(20, 60)) elseif state == "Run" then rnd(4, 30) else 0
					d:SetState(state)
					d:SetBreathing(math.random() < 0.3)
					d:SetAim(if math.random() < 0.4 then cf.Position + V3.new(rnd(-30, 30), rnd(-15, 15), rnd(-30, 30)) else nil)
					if math.random() < 0.4 then ridden = not ridden d:SetRidden(ridden) lastSeat = nil end
				end
				speed += math.clamp(want - speed, -60 * dt, 60 * dt)
				turn += math.clamp(wantTurn - turn, -5 * dt, 5 * dt)
				yaw += turn * dt * (if speed > 0 then 1 else 0)
				local dir = CF.fromEulerAnglesYXZ(if AIR[d.base] then climb else 0, yaw, 0).LookVector
				cf = CF.new(cf.Position + dir * speed * dt) * CF.Angles(0, yaw, 0)
				d:SetTarget(cf)
				if AIR[d.base] then d:SetFlight(dir * speed, -turn / 1.6) end
				T.advance(d, math.clamp(dt, 0, 0.1))
				for i, p in d.pose do sane(p, 60, `{kind} {el} NaN hoặc quá lớn: {d.names[i]} {state} fps {fps}`) end
				local seat = d:GetSeat()
				sane(seat, 1e6, "yên NaN")
				sane(d:GetMouth(), 1e6, "miệng NaN")
				if fps >= 60 then
					-- yên so với đích (bỏ qua lúc đang nối đất và trời)
					local rel = cf:PointToObjectSpace(seat.Position)
					if lastSeat and ridden and d.fix.Magnitude < 0.02 and d.stateTime > 0.9 and state ~= "Happy" then seatMax = math.max(seatMax, (rel - lastSeat).Magnitude / dt) end
					lastSeat = rel
				end
				if fps == 144 then
					if last then for i, p in d.pose do
						local a = math.acos(math.clamp(last[i].LookVector:Dot(p.LookVector), -1, 1)) / dt
						if a > jointMax and not string.find(d.names[i], "Eyelid") then jointMax, jointName = a, d.names[i] .. "@" .. state end
					end end
					last = table.clone(d.pose)
				end
				if fps == 30 and math.random() < 0.1 then
					local before, look
					for k = 0, 160 do
						local c, radius = d:GetSpine(k / 160)
						sane(c, 1e6, "sống lưng NaN")
						ok(radius > 0.05 and radius < 3, "bán kính lạ")
						if before then
							spineMax = math.max(spineMax, (c.Position - before).Magnitude)
							bendMax = math.max(bendMax, math.acos(math.clamp(look:Dot(c.LookVector), -1, 1)))
							ok((c.Position - before).Unit:Dot(c.LookVector) < 0.2, "sống lưng gập ngược")
						end
						before, look = c.Position, c.LookVector
					end
					for _, name in ANCHORS do sane(d:GetAnchor(name), 1e6, "điểm bám NaN " .. name) end
				end
			end
		end
		print(string.format("%s %-5s xương %d, tam giác %d + viền %d | yên nhanh nhất %.1f stud/s | khớp nhanh nhất %.0f rad/s (%s) | GetSpine bước 1/160: %.2f stud, %.0f độ", kind, el, #data.bones, data.mesh.triangles, data.outline.triangles, seatMax, jointMax, jointName, spineMax, math.deg(bendMax)))
		ok(seatMax < 6 * size, "yên giật")
		ok(spineMax < 0.30 * size and bendMax < math.rad(30), "GetSpine không liên tục")
	end

	-- ngắm: quét mục tiêu quanh rồng ở nhiều dáng
	local data = meshOf("Dragon" .. kind .. "Fire")
	local worst, hits, maxYaw, checks, rider = 0, 0, 0, 0, math.huge
	for _, state in { "Idle", "Run", "Fly", "FlyFast", "Hover" } do
		for deg = -180, 180, 20 do
			for _, height in { -10, 0, 12 } do
				local d = T.newState("Fire", data.bones)
				local base = CF.new(0, 40, 0)
				d:SetTarget(base)
				d:SetRidden(true)
				d:SetState(state)
				d:SetBreathing(true)
				local a = math.rad(deg)
				local target = base.Position + V3.new(-math.sin(a) * 24 * size ^ 0.5, height, -math.cos(a) * 24 * size ^ 0.5)
				d:SetAim(target)
				for _ = 1, 150 do
					if AIR[state] then d:SetFlight(V3.new(0, 0, if state == "Hover" then 0 else -40), 0) end
					T.advance(d, 1 / 60)
				end
				local mouth = d:GetMouth()
				local look = mouth.LookVector
				local yaw = math.deg(math.atan2(-look.X, -look.Z))
				maxYaw = math.max(maxYaw, math.abs(yaw))
				local to = (target - mouth.Position)
				local need = math.abs(math.deg(math.atan2(-to.X, -to.Z)))
				if need < 92 then worst = math.max(worst, math.deg(math.acos(math.clamp(look:Dot(to.Unit), -1, 1)))) end
				-- tia hơi thở có chạm vào thân mình không
				for u = 0.16, 1, 0.02 do
					local c, radius = d:GetSpine(u)
					local rel = c.Position - mouth.Position
					local along = rel:Dot(look)
					if along > 0 and (rel - look * along).Magnitude < radius then hits += 1 end
				end
				-- khoảng cách từ người cưỡi (đầu và thân) tới trục hơi thở
				for _, up in { 0, 1.5 } do
					local rel = (d:GetSeat() * CF.new(0, up, 0)).Position - mouth.Position
					local along = math.max(rel:Dot(look), 0)
					rider = math.min(rider, (rel - look * along).Magnitude)
				end
				checks += 1
			end
		end
	end
	print(string.format("%s ngắm: %d hướng, lệch lớn nhất trong tầm %.1f độ, ngoảnh tối đa %.0f độ, tia chạm thân %d lần", kind, checks, worst, maxYaw, hits))
	print(string.format("%s hơi thở cách người cưỡi gần nhất %.1f stud", kind, rider))
	ok(rider > 1.8, "hơi thở quét trúng người cưỡi")
	ok(maxYaw <= 101.5, "ngoảnh quá giới hạn")
	ok(hits == 0, "hơi thở xuyên thân")
	ok(worst < 14, "ngắm lệch")

	-- chi phí
	local herd = {}
	for i = 1, 16 do herd[i] = T.newState("Fire", data.bones) herd[i]:SetTarget(CF.new(i * 9, 20, 0)) herd[i]:SetState(if i % 2 == 0 then "Fly" else "Idle") end
	local t0 = os.clock()
	for _ = 1, 200 do for _, d in herd do T.advance(d, 1 / 60) end end
	local t1 = os.clock()
	for _ = 1, 200 do for _, d in herd do for k = 1, 40 do d:GetSpine(k / 40) end end end
	local t2 = os.clock()
	print(string.format("%s 16 con mỗi khung hình (lune, chậm hơn Roblox): tư thế %.2f ms, 40 lần GetSpine mỗi con %.2f ms", kind, (t1 - t0) * 5, (t2 - t1) * 5))
end
print("ĐẠT")
