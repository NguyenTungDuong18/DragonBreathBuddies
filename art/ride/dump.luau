-- Ghi lại màn lên rồng, cưỡi, xuống rồng bằng module thật. tham số: Youth|Adult, hình/giây, tệp ra, [mốc thời gian cách nhau dấu phẩy]
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Scene = require("../../tests/ride_scene")
local CF, V3 = Scene.lib.CFrame, Scene.lib.Vector3
local kind, fps, out = process.args[1], tonumber(process.args[2]), process.args[3]
local marks = if process.args[4] and process.args[4] ~= "" then string.split(process.args[4], ",") else nil
local s = Scene.new({ kind = kind, element = process.args[5], dragonAt = if kind == "Adult" then CF.new(14, 0, 5) * CF.Angles(0, 1, 0) else CF.new(7.5, 0, 1.2) })
s.dragon.seed = 3
s:mount({})
local L = Scene.Choreo.LENGTH[kind].Full
-- kịch bản sau khi lên: đứng, chạy, cất cánh, bay nhanh, lơ lửng phun hơi
local dir = if kind == "Adult" then CF.new(Scene.lib.Vector3.zero, V3.new(-14, 0, -5)).LookVector else V3.new(0, 0, -1)
local function plan(t)
	t -= L
	if t < 0.9 then return {} end
	if t < 2.4 then return { velocity = dir * 26 } end
	if t < 3.6 then return { velocity = dir * 26 + V3.new(0, 14, 0), flying = true } end
	if t < 5.2 then return { velocity = dir * 45, flying = true } end
	if t < 6.8 then return { flying = true } end
	local ahead = CF.new(s.root.Position, s.root.Position + s.root.LookVector)
	return { flying = true, breath = (ahead * CF.new(-9, -5, -16)).Position }
end
local frames, step, nextMark = {}, 1 / 60, 1
local every = math.floor(60 / fps + 0.5)
local total = if marks then tonumber(marks[#marks]) + 0.02 else tonumber(process.args[6] or L + 8)
local n = 0
while s.t < total do
	s:step(step, plan(s.t))
	n += 1
	local take = if marks then (marks[nextMark] ~= nil and s.t >= tonumber(marks[nextMark]) - 1e-4) else n % every == 0
	if take then
		nextMark += 1
		local d = s.d.inner
		local pose = {}
		for k, name in d.names do pose[name] = { d.pose[k]:GetComponents() } end
		local rider = {}
		for name, cf in Scene.Pose.jointWorld(s.body) do if name ~= "" then rider[name] = { cf:GetComponents() } end end
		table.insert(frames, { t = s.t, state = s.state, pose = pose, world = { d.world:GetComponents() }, target = { s.pose:GetComponents() }, seat = { s.dragon:GetSeat():GetComponents() }, mouth = { s.dragon:GetMouth():GetComponents() }, root = { s.root:GetComponents() }, rider = rider })
	end
end
fs.writeFile(out, serde.encode("json", frames))
