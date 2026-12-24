-- Kiểm thử YouthAnimator ngoài Roblox: tools/lune run art/youth/test_youth.luau
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local luau = require("@lune/luau")
local process = require("@lune/process")
local R = process.cwd .. "src/"
local CF, V3 = roblox.CFrame, roblox.Vector3
local mock = { GetService = function() return { WaitForChild = function() return { WaitForChild = function() return 1 end } end } end }
local seedRng = 1
local rand = { new = function() return { NextNumber = function(_, a, b) a = a or 0 b = b or 1 seedRng = (seedRng * 16807) % 2147483647 return a + (b - a) * seedRng / 2147483647 end } end }
local mod = luau.load(luau.compile(fs.readFile(R .. "client/YouthAnimator.luau"), { optimizationLevel = 2, debugLevel = 1 }), {
	environment = { game = mock, require = function() return {} end, CFrame = CF, Vector3 = V3, Random = rand, Instance = roblox.Instance, warn = warn, print = print }, injectGlobals = true, debugName = "anim" })()
local T = mod._test
local STATES = { "Idle", "Run", "Fly", "FlyFast", "Hover", "Breath", "Happy", "Sleep" }
local AIR = { Fly = true, FlyFast = true, Hover = true }
local random = Random and Random.new(5) or nil
local function rnd(a, b) return a + (b - a) * math.random() end
math.randomseed(7)
for _, el in { "Fire", "Wind", "Ice", "Storm" } do
	local data = luau.load(luau.compile(fs.readFile(R .. "shared/MeshData/DragonYouth" .. el .. ".luau")), { debugName = "d" })()
	-- xương giống hệt nhau giữa bốn hệ
	print(el, "xương", #data.bones, "tam giác", data.mesh.triangles, "viền", data.outline.triangles)
	for _, fps in { 15, 30, 60, 144, 240, 0 } do
		local d = T.newState(el, data.bones)
		local cf, yaw, turn, speed, climb, state, ridden = CF.new(0, 20, 0), 0, 0, 0, 0, "Idle", false
		local want, wantTurn = 0, 0
		local time, nextChange = 0, 0
		local worst, worstName, lagMax, seatJump, riddenErr = 0, "", 0, 0, 0
		local last, lastSeat, seatName = nil, nil, ""
		while time < 60 do
			local dt = if fps == 0 then ({ 0, 1 / 240, 1 / 60, 1 / 20, 0.1, 0.4 })[math.random(1, 6)] else 1 / fps
			time += dt
			if time >= nextChange then
				nextChange = time + rnd(0.15, 3)
				state = STATES[math.random(1, #STATES)]
				wantTurn, climb = rnd(-1.6, 1.6), rnd(-0.6, 0.6)
				want = if AIR[state] then (if state == "Hover" then rnd(0, 6) else rnd(20, 65)) elseif state == "Run" then rnd(4, 30) else 0
				d:SetState(state)
				d:SetBreathing(math.random() < 0.3)
				if math.random() < 0.4 then ridden = not ridden d:SetRidden(ridden) end
			end
			speed += math.clamp(want - speed, -70 * dt, 70 * dt) -- tăng tốc như nhân vật thật
			turn += math.clamp(wantTurn - turn, -6 * dt, 6 * dt)
			yaw += turn * dt * (if speed > 0 then 1 else 0)
			local dir = CF.fromEulerAnglesYXZ(if AIR[d.base] then climb else 0, yaw, 0).LookVector
			cf = CF.new(cf.Position + dir * speed * dt) * CF.Angles(0, yaw, 0)
			d:SetTarget(cf)
			if AIR[d.base] and math.random() < 0.9 then d:SetFlight(dir * speed, -turn / 1.6) end
			T.advance(d, math.clamp(dt, 0, 0.1))
			for i, p in d.pose do
				for _, c in { p:GetComponents() } do assert(c == c and math.abs(c) < 50, el .. " NaN hoặc quá lớn ở " .. d.names[i] .. " " .. state) end
			end
			local seat = d:GetSeat()
			local mouth = d:GetMouth()
			assert(mouth.X == mouth.X and seat.X == seat.X, "NaN miệng/yên")
			if fps >= 144 then
				if last then
					for i, p in d.pose do
						local a = math.acos(math.clamp(last[i].LookVector:Dot(p.LookVector), -1, 1)) / dt
						local n = d.names[i]
						if a > worst and n ~= "EyelidL" and n ~= "EyelidR" then worst, worstName = a, n .. "@" .. state .. string.format(" %.2fs", d.stateTime) end
					end
				end
				last = table.clone(d.pose)
			end
			-- yên so với đích: dịch chuyển cục bộ mỗi giây
			local rel = cf:PointToObjectSpace(seat.Position)
			if lastSeat and ridden and fps > 0 then
				local v = (rel - lastSeat).Magnitude / dt
				if v > seatJump then seatJump = v seatName = string.format("%s sau %.2fs, fix %.2f", d.state .. "/" .. d.base, d.stateTime, d.fix.Magnitude) end
			end
			lastSeat = rel
			if ridden and d.fix.Magnitude < 0.01 then
				local center = d.world * d.rootRest
				riddenErr = math.max(riddenErr, if AIR[d.base] then (center - cf.Position).Magnitude else (d.world.Position - cf.Position).Magnitude)
			elseif not ridden and d.fix.Magnitude < 0.01 then
				lagMax = math.max(lagMax, (d.pos - cf.Position).Magnitude)
			end
		end
		print(string.format("  fps %3d  trễ khi không cưỡi %.2f  lệch khi cưỡi %.4f  yên nhanh nhất %.1f stud/s  xương xoay nhanh nhất %.1f rad/s (%s)  [%s]", fps, lagMax, riddenErr, seatJump, worst, worstName, seatName))
	end
end
