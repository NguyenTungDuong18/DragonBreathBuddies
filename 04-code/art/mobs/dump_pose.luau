-- Chạy MobAnimator thật ngoài Roblox (lune), ghi tư thế xương của chuỗi gồng - đánh - trúng - đau - tan ra JSON cho render_mobs.py.
-- tools/lune run art/mobs/dump_pose.luau <Kind> <tệp ra.json> [Act]
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox")
local luau = require("@lune/luau")
local process = require("@lune/process")
local R = process.cwd .. "src/"
local kind, out, actName = process.args[1], process.args[2], process.args[3] or "Strike"
local env = {
	game = { GetService = function() return {} end }, workspace = {}, require = function() return {} end,
	CFrame = roblox.CFrame, Vector3 = roblox.Vector3, Color3 = roblox.Color3, Enum = roblox.Enum, Instance = roblox.Instance, warn = warn, print = print,
}
local mod = luau.load(luau.compile(fs.readFile(R .. "client/Mobs/MobAnimator.luau")), { environment = env, injectGlobals = true, debugName = "anim" })()
local data = luau.load(luau.compile(fs.readFile(R .. "shared/MeshData/Mob" .. kind .. ".luau")), { debugName = "d" })()
local T = mod._test
local CF, V3 = roblox.CFrame, roblox.Vector3
local mob = T.newState(kind, data.bones, data.meta)
mob.placed = true
mob.p0, mob.ph = 1, 1
local H = 1 / 60
local t = 0
local frames = {}
local function step(seconds)
	for _ = 1, math.floor(seconds / H + 0.5) do
		T.advance(mob, H)
		t += H
	end
end
local function snap(tag)
	mob.frame += 1 -- làm mới bộ nhớ đệm FK
	local pose = {}
	for i, name in mob.names do
		pose[name] = { mob.T[i]:GetComponents() }
	end
	local eyes = {}
	local pivot = T.pivot(mob)
	local color, transparency = T.eyeLook(mob)
	for _, e in data.meta.eyes do
		local p = (pivot * T.world(mob, mob.I[e.bone]) * CF.new(e.pos[1], e.pos[2], e.pos[3])).Position
		table.insert(eyes, { pos = { -p.X, p.Z, p.Y }, size = e.size, color = { color.R, color.G, color.B }, alpha = transparency })
	end
	local pp = pivot.Position
	local pu = mob.purifyT
	local fade = if pu >= 0 then math.clamp((pu - 0.75) / 0.4, 0, 1) else 0
	local lift = if pu >= 0 then math.clamp((pu - 0.05) / 0.55, 0, 1) * mob.height * 0.5 else 0
	table.insert(frames, { tag = tag, pose = pose, eyes = eyes, base = { pp.X, pp.Y, pp.Z }, fade = fade, lift = lift })
end

-- gồng -> bung -> đau -> thanh tẩy; D là số giây từ lúc bắt đầu gồng tới lúc trúng
local D = 0.9
mob.spawnT = 10
step(0.6)
snap("nghi")
mob:SetState("Windup")
mob.act = { name = actName, D = D, a = 0, fired = false }
mob.holdW = 0
step(0.3)
snap("gong 1/3")
step(0.3)
snap("gong 2/3")
step(D - 0.6 - 0.04)
snap("gong tron")
step(0.04)
snap("trung")
step(0.1)
snap("trung +0.1s")
step(0.2)
snap("du chan")
step(1.0)
mob.state = "Idle"
step(0.3)
-- cú đánh từ trước mặt đẩy ra sau
mob.lx += 0 * 0.22
mob.lz += 0.9 * 0.22
mob.lzv += 0.9 * 9
mob.sq -= 0.9 * 0.25
mob.sqv -= 0.9 * 5
step(0.06)
snap("trung don")
step(0.1)
snap("nay lai")
step(0.6)
mob.state = "Purify"
mob.purifyT = 0
mob.act = nil
for _, at in { 0.15, 0.3, 0.6, 0.9, 1.15 } do
	step(at - mob.purifyT)
	snap(string.format("thanh tay %.2f", at))
end
fs.writeFile(out, serde.encode("json", frames))
