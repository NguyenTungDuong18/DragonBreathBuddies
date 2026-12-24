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
	b.Parent = stage
	local eye = Instance.new("Part")
	eye.Anchored, eye.CanCollide, eye.Size, eye.Color = true, false, Vector3.new(2.6, 0.6, 0.6), Color3.new(0.1, 0.1, 0.1)
	eye.Position = pos + Vector3.new(0, (h or 5) * 0.7, 2.2)
	eye.Parent = stage
end

local handlers = {}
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
	camera.FieldOfView = c.fov or 50
	camera.CFrame = CFrame.lookAt(v3(c.pos), v3(c.look))
end
function handlers.clear() clear() end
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
