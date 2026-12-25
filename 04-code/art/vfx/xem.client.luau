--!nocheck
-- Khung xem hiệu ứng trong Studio (chỉ để duyệt hình). Dựng bằng: tools/rojo build art/vfx/xem.project.json -o xem-chieu.rbxlx
-- Điều khiển: ghi JSON vào thuộc tính Cmd của Workspace. Kết quả: thuộc tính Done.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Vfx = script.Parent:WaitForChild("Vfx")
local MeshLoader = require(ReplicatedStorage:WaitForChild("DBB"):WaitForChild("MeshLoader"))
local MeshData = ReplicatedStorage.DBB.MeshData
local camera = Workspace.CurrentCamera
camera.CameraType = Enum.CameraType.Scriptable
local stage = Instance.new("Folder")
stage.Name = "XemStage"
stage.Parent = Workspace

local function v3(t) return Vector3.new(t[1], t[2], t[3]) end
local function clear()
	stage:ClearAllChildren()
end

local function label(text, at)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.Transparency, p.Size, p.Position = true, false, 1, Vector3.one, at
	local g = Instance.new("BillboardGui")
	g.Size, g.AlwaysOnTop, g.StudsOffset = UDim2.fromOffset(160, 20), true, Vector3.new(0, 0, 0)
	local l = Instance.new("TextLabel")
	l.Size, l.BackgroundTransparency, l.TextColor3, l.TextScaled, l.Text = UDim2.fromScale(1, 1), 1, Color3.new(1, 1, 1), true, text
	l.Parent, g.Parent, p.Parent = g, p, stage
end

local function dummy(pos, h)
	local b = Instance.new("Part")
	b.Anchored, b.CanCollide, b.Shape = true, false, Enum.PartType.Cylinder
	b.Size = Vector3.new(h or 5, 4.5, 4.5)
	b.CFrame = CFrame.new(pos + Vector3.new(0, (h or 5) / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	b.Color, b.Material = Color3.fromRGB(110, 140, 90), Enum.Material.SmoothPlastic
	b.CanQuery = false -- như quái thật: tia dò đất đi xuyên qua
	b.Parent = stage
	local eye = Instance.new("Part")
	eye.Anchored, eye.CanCollide, eye.Size, eye.Color = true, false, Vector3.new(2.6, 0.6, 0.6), Color3.new(0.1, 0.1, 0.1)
	eye.CanQuery = false
	eye.Position = pos + Vector3.new(0, (h or 5) * 0.7, 2.2)
	eye.Parent = stage
end

local handlers = {}
local held
function handlers.catalog(c)
	local x, z = 0, 0
	for i, name in c.names do
		local ok, part = pcall(function() return MeshLoader.create(require(MeshData[name])) end)
		if ok and part then
			part.Anchored, part.Material, part.Color = true, Enum.Material.Neon, Color3.new(0.6, 0.6, 0.6)
			local col, row = (i - 1) % c.cols, (i - 1) // c.cols
			local at = Vector3.new(col * c.gap, 6, -row * c.gap)
			part.CFrame = CFrame.new(at) * CFrame.Angles(c.rx or 0, c.ry or 0, 0)
			part.Parent = stage
			label(name, at + Vector3.new(0, -4, 0))
		end
	end
end
function handlers.cam(c)
	held = { fov = c.fov or 50, cf = CFrame.lookAt(v3(c.pos), v3(c.look), if c.up then v3(c.up) else Vector3.yAxis) }
end
function handlers.clear() clear() end
local Common = require(Vfx.Common)
RunService:BindToRenderStep("XemCam", Enum.RenderPriority.Camera.Value + 5, function()
	if held then
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = held.cf
		camera.FieldOfView = held.fov
	end
end)
Players.LocalPlayer.CharacterAdded:Connect(function(char) task.wait(0.5) char:PivotTo(CFrame.new(0, 600, 0)) end)
local function hideCharacter()
	local char = Players.LocalPlayer.Character
	if char then char:PivotTo(CFrame.new(0, 600, 0)) end
end
hideCharacter()
local live = {}
local floor = Workspace:FindFirstChild("Floor")
if floor then floor.CFrame = CFrame.new(0, -1, 0) end
-- Đồng hồ: slow quay chậm, pauseAt đóng băng khi chạy tới giây đó (Common.pace nhân dt của mọi hiệu ứng)
local clock, pauseAt, slow = 0, nil, 1
RunService:BindToRenderStep("XemClock", Enum.RenderPriority.Camera.Value, function(dt)
	clock += math.min(dt, 0.1) * Common.pace
	local pace = if pauseAt and clock >= pauseAt then 0 else slow
	if pace ~= Common.pace then
		Common.pace = pace
		for _, item in require(Vfx.Soft).host():GetDescendants() do
			if item:IsA("ParticleEmitter") then item.TimeScale = pace end
		end
	end
end)
local function go(c) clock, pauseAt, slow = 0, c.pauseAt, c.slow or 1 Common.pace = slow end
function handlers.resume(c) pauseAt = c.at end
function handlers.skill(c)
	hideCharacter()
	local Skills = require(Vfx.Skills)
	local origin = v3(c.origin or { 0, 5, 0 })
	local targets = {}
	for i, p in c.targets or {} do
		targets[i] = v3(p)
		dummy(Vector3.new(p[1], 0, p[3]), 5)
	end
	Skills.preload(c.element, c.quality)
	task.wait(c.wait or 3)
	go(c)
	local ctx = { origin = origin, aim = v3(c.aim), element = c.element, quality = c.quality or "High", reduced = false, mine = true, seed = c.seed or 5,
		getMouth = function() return CFrame.new(origin) end, getTargets = function() return targets end }
	table.insert(live, Skills.play(c.id, ctx))
end
function handlers.stopAll() for _, h in live do h:Stop() end table.clear(live) pauseAt = nil Common.pace = 1 slow = 1 end
-- bốn hệ phun cạnh nhau, đầu lắc qua lại
function handlers.breath(c)
	local Breath = require(Vfx.Breath)
	task.wait(c.wait or 4)
	go(c)
	for i, e in c.elements or { "Fire", "Wind", "Ice", "Storm" } do
		local x = (i - 2.5) * (c.gap or 14)
		local t = 0
		local mouth = CFrame.new(x, 5, 0)
		table.insert(live, Breath.start(e, function() return mouth end, function()
			t += 1 / 60
			return Vector3.new(x + (c.sway or 0) * math.sin(3 * t), 4, -(c.dist or 24))
		end, c.quality or "High", false, function() return c.k or 1.5 end))
	end
end
function handlers.ascend(c)
	require(Vfx.Ascend).preload(c.element or "Fire")
	task.wait(1) go(c)
	require(Vfx.Ascend).play(function() return CFrame.new(v3(c.at or { 0, 0, 0 })) end, c.element or "Fire", { quality = "High", reduced = false })
end
function handlers.hits(c)
	local HitFx = require(Vfx.HitFx)
	local names = { "Fire", "Wind", "Ice", "Storm" }
	for _, e in names do HitFx.hit(e, Vector3.new(0, -50, 0), Vector3.zAxis, "Breath", { quality = "High", reduced = false }) end
	task.wait(3)
	go(c)
	for i, e in names do
		for j, kind in { "Breath", "Skill", "Fusion" } do
			local p = Vector3.new((i - 2.5) * 11, 0, -(j - 1) * 12)
			dummy(p, 5)
			HitFx.hit(e, p + Vector3.new(0, 3, 2.4), Vector3.zAxis, kind, { quality = "High", reduced = false })
		end
	end
end
function handlers.fx(c) -- purify, levelUp, heal
	local HitFx = require(Vfx.HitFx)
	local e = c.element or "Fire"
	local o = { quality = c.quality or "High", reduced = false, toward = c.toward and v3(c.toward) }
	local function run()
		if c.what == "purify" then HitFx.purify(v3(c.at), c.h or 5, o)
		elseif c.what == "levelUp" then HitFx.levelUp(function() return CFrame.new(v3(c.at)) end, e, o)
		else HitFx.heal(function() return CFrame.new(v3(c.at)) end, o) end
	end
	run() task.wait(c.wait or 3.5) go(c) run()
end
-- màn Hợp Hơi: rồng chính thật (Thiếu niên) đứng tại gốc, rồng phụ do FusionScene tự dựng
local mainDragon
function handlers.fusion(c)
	local Factory = require(script.Parent.DragonFactory)
	if not Factory.isReady() then Factory.load(script.Parent) end
	local FusionScene = require(Vfx.FusionScene)
	local me = Players.LocalPlayer
	me:SetAttribute("CompanionStage", c.stage or 2)
	if mainDragon then mainDragon:Destroy() end
	mainDragon = Factory.new(c.main, "Youth", Workspace, "High")
	local dragon = mainDragon
	dragon:SetState("Idle")
	dragon:SetTarget(CFrame.new(0, 0, 0))
	RunService:UnbindFromRenderStep("XemRong")
	RunService:BindToRenderStep("XemRong", Enum.RenderPriority.Camera.Value - 5, function(dt) dragon:Update(dt * Common.pace) end)
	FusionScene.preload(me, c.companion, "High")
	task.wait(c.wait or 5)
	for _, p in c.dummies or {} do dummy(v3(p), 5) end
	go(c)
	table.insert(live, FusionScene.play({ pair = c.pair, mainKey = "p" .. me.UserId, getMain = function() return dragon:GetMouth() end, main = c.main, companion = c.companion,
		aim = v3(c.aim), at = Workspace:GetServerTimeNow(), duet = c.duet == true, quality = c.quality or "High", reduced = false,
		getPartner = c.partner and function() return v3(c.partner) end }))
end
function handlers.tele(c)
	go(c)
	local now = Workspace:GetServerTimeNow()
	for _, a in c.acts do
		a.origin = v3(a.origin)
		a.at, a.hitAt = now, now + (c.seconds or 1)
		require(Vfx.Telegraph).show(a, { strong = a.strong == true, reduced = false })
		dummy(a.origin, 5)
	end
end
function handlers.dummy(c) for _, p in c.at do dummy(v3(p), c.h) end end
function handlers.run(c) -- chạy hàm trong module Xem phụ (Xem/<tên>)
	local mod = script:FindFirstChild(c.name)
	return mod and require(mod)(c, { stage = stage, camera = camera, dummy = dummy, label = label, v3 = v3, Vfx = Vfx })
end

local last
local function onCmd()
	local raw = Workspace:GetAttribute("Cmd")
	if not raw or raw == last then return end
	last = raw
	local ok, err = pcall(function()
		local c = HttpService:JSONDecode(raw)
		local h = handlers[c.c]
		assert(h, "lệnh lạ " .. tostring(c.c))
		h(c)
	end)
	Workspace:SetAttribute("Done", (ok and "ok " or "LOI ") .. (ok and "" or tostring(err)) .. " #" .. os.clock())
end
Workspace:GetAttributeChangedSignal("Cmd"):Connect(onCmd)
Workspace:SetAttribute("Done", "san sang")
onCmd()
