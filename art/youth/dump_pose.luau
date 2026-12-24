-- Chạy YouthAnimator ngoài Roblox (bằng lune), ghi tư thế xương ra JSON cho render_youth.py
-- tham số: nguyên tố, JSON [{state, time, speed?, turn?, climb?, breath?, ridden?, from?, frames?}], tệp ra
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox")
local luau = require("@lune/luau")
local process = require("@lune/process")
local R = process.cwd .. "src/"
local mock = { GetService = function() return { WaitForChild = function() return { WaitForChild = function() return 1 end } end } end }
local rand = { new = function() return { NextInteger = function(_, a) return a end, NextNumber = function(_, a, b) a = a or 0 b = b or 1 return a + (b - a) * 0.5 end } end }
local mod = luau.load(luau.compile(fs.readFile(R .. "client/YouthAnimator.luau")), {
	environment = { game = mock, require = function() return {} end, CFrame = roblox.CFrame, Vector3 = roblox.Vector3, Random = rand, Instance = roblox.Instance, warn = warn, print = print },
	injectGlobals = true, debugName = "anim",
})()
local data = luau.load(luau.compile(fs.readFile(R .. "shared/MeshData/DragonYouth" .. process.args[1] .. ".luau")), { debugName = "d" })()
local T = mod._test
local out = {}
local CF, V3 = roblox.CFrame, roblox.Vector3
local H = 1 / 60
for _, s in serde.decode("json", process.args[2]) do
	local d = T.newState(process.args[1], data.bones)
	d.seed = s.seed or 3 d.wave = s.phase or 0 d.stride = 0 d.blinkIn = 99
	local cf = CF.new(0, if s.air then 12 else 0, 0)
	d:SetTarget(cf)
	d:SetRidden(s.ridden == true)
	d:SetState(s.from or s.state)
	T.advance(d, 0.016)
	local yaw, pitch = 0, 0
	local frames = {}
	local n = math.floor(s.time * 60 + 0.5)
	for i = 1, n do
		local t = i * H
		if t >= (s.switch or 0) then d:SetState(s.state) end
		if s.aim then d:SetAim(cf:PointToWorldSpace(V3.new(s.aim[1], s.aim[2], s.aim[3]))) end
		if s.breath then d:SetBreathing(t > s.time - s.breath) end
		if s.speed then
			local ramp = math.min(t / 0.6, 1)
			local turn = if s.path == "curve" then math.sin(t * 2 * math.pi / s.time * 1.5) * 1.15 else (s.turn or 0)
			local climb = if s.path == "curve" then math.sin(t * 2 * math.pi / s.time + 0.5) * 0.38 else (s.climb or 0)
			yaw += turn * H
			pitch += (climb - pitch) * 0.08
			local look = CF.fromEulerAnglesYXZ(pitch, yaw, 0).LookVector
			local p = cf.Position + look * s.speed * ramp * H
			cf = CF.new(p) * CF.Angles(0, yaw, 0)
			if s.air then d:SetFlight(look * s.speed * ramp, -turn / 1.2) end
			d:SetTarget(cf)
		end
		T.advance(d, H)
		if s.every and i % s.every == 0 or (not s.every and i == n) then
			local p = {}
			for k, name in d.names do p[name] = { d.pose[k]:GetComponents() } end
			table.insert(frames, { pose = p, world = { d.world:GetComponents() }, target = { cf:GetComponents() }, seat = { d:GetSeat():GetComponents() }, mouth = { d:GetMouth():GetComponents() } })
		end
	end
	table.insert(out, frames)
end
fs.writeFile(process.args[3], serde.encode("json", out))
