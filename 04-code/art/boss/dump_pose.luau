-- Chạy BossAnimator thật bằng lune, ghi tư thế xương ra JSON cho render_boss.py
-- tools/lune run art/boss/dump_pose.luau '<JSON [{name, act?, T?, t, speed?, hp?, state?}]>' <tệp ra>
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local E = require("../../tests/boss_env")
local CF = E.roblox.CFrame
local out = {}
for _, s in serde.decode("json", process.args[1]) do
	local m = E.Boss.new(s.kind or "MocTinh", E.stage, "High")
	local cf = CF.new()
	m:SetPose(cf)
	m:SetState("Idle")
	m:SetHpRatio(s.hp or 1)
	for _ = 1, 90 do m:Update(1 / 60) end
	if s.act then m:Act(s.act, s.T) end
	for _ = 1, math.floor(s.t * 60 + 0.5) do
		cf *= CF.new(0, 0, -(s.speed or 0) / 60)
		m:SetPose(cf)
		m:SetSpeed(s.speed or 0)
		m:Update(1 / 60)
	end
	local pose = {}
	for i, name in m.names do pose[name] = { m.pose[i]:GetComponents() } end
	table.insert(out, { name = s.name, kind = s.kind or "MocTinh", pose = pose, sink = m.sinkS, dark = m.darkA, eyes = m.darkA, bloom = m.bloomA, cracks = m.anger.x * m.darkA })
	m:Destroy()
end
fs.writeFile(process.args[2], serde.encode("json", out))
