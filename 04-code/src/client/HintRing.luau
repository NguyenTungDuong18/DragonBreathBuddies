--!strict
-- HintRing: vòng đánh dấu dưới chân quái đang khóa.
local Workspace = game:GetService("Workspace")

local Palette = require(script.Parent.Palette)

local HintRing = {}

type Ring = { a: Attachment, b: Attachment, near: Beam, far: Beam }

local holder: Part
local targetRing: Ring
local clock = 0

local function attachment(): Attachment
	local a = Instance.new("Attachment")
	a.Parent = holder
	return a
end

local function beam(a: Attachment, b: Attachment, width: number): Beam
	local new = Instance.new("Beam")
	new.Attachment0 = a
	new.Attachment1 = b
	new.Width0 = width
	new.Width1 = width
	new.FaceCamera = true
	new.Segments = 20
	new.LightInfluence = 0
	new.LightEmission = 0.2
	new.Transparency = NumberSequence.new(0.1)
	new.Enabled = false
	new.Parent = holder
	return new
end

-- Vòng tròn ghép từ hai nửa đường cong Bezier
local function makeRing(width: number): Ring
	local a, b = attachment(), attachment()
	return { a = a, b = b, near = beam(a, b, width), far = beam(b, a, width) }
end

local function drawRing(ring: Ring, center: Vector3?, radius: number, angle: number, colorA: Color3, colorB: Color3)
	ring.near.Enabled = center ~= nil
	ring.far.Enabled = center ~= nil
	if not center then
		return
	end
	local right = Vector3.new(math.cos(angle), 0, math.sin(angle))
	local forward = right:Cross(Vector3.yAxis)
	ring.a.WorldCFrame = CFrame.fromMatrix(center - right * radius, forward, Vector3.yAxis)
	ring.b.WorldCFrame = CFrame.fromMatrix(center + right * radius, -forward, Vector3.yAxis)
	for _, half in { ring.near, ring.far } do
		half.CurveSize0 = radius * 4 / 3
		half.CurveSize1 = radius * 4 / 3
	end
	ring.near.Color = ColorSequence.new(colorA)
	ring.far.Color = ColorSequence.new(colorB)
end

function HintRing.init()
	holder = Instance.new("Part")
	holder.Name = "DBBHint"
	holder.Size = Vector3.one * 0.1
	holder.Transparency = 1
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.CFrame = CFrame.identity
	holder.Parent = Workspace
	targetRing = makeRing(0.45)
end

-- ground: chân quái đang khóa (nil = ẩn), radius: bán kính quái
function HintRing.step(dt: number, element: string?, ground: Vector3?, radius: number)
	clock += dt
	local color = Palette.of(element).mid
	local light = Palette.of(element).light
	local pulse = math.sin(clock * 5)
	drawRing(targetRing, if ground and element then ground + Vector3.new(0, 0.25, 0) else nil, radius + 1.4 + pulse * 0.15, clock * 0.8, color, light)
end

return HintRing
