--!strict
-- HintRing: vòng dưới viên ngọc đang ngắm, và dải hai màu nối hai rồng khi có thể hợp hơi.
local Workspace = game:GetService("Workspace")

local DragonController = require(script.Parent.DragonController)
local Palette = require(script.Parent.Palette)
local Partner = require(script.Parent.Partner)

local HintRing = {}

type Ring = { a: Attachment, b: Attachment, near: Beam, far: Beam }

local holder: Part
local targetRing: Ring
local myRing: Ring
local friendRing: Ring
local linkA: Attachment
local linkB: Attachment
local link: Beam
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
	myRing = makeRing(0.28)
	friendRing = makeRing(0.28)
	linkA, linkB = attachment(), attachment()
	link = beam(linkA, linkB, 0.4)
	link.CurveSize0 = 4
	link.CurveSize1 = 4
end

function HintRing.step(dt: number, myKey: string, element: string?, targetPosition: Vector3?, partner: Partner.Info?, urgent: boolean)
	clock += dt
	local mine = Palette.of(element).mid
	local mineGround = DragonController.getGround(myKey)
	local friendGround = if partner and targetPosition then DragonController.getGround(partner.key) else nil
	local friendColor = if partner then Palette.of(partner.element).mid else mine
	local pulse = math.sin(clock * (if urgent then 14 else 5))

	drawRing(
		targetRing,
		if targetPosition and element then targetPosition - Vector3.new(0, 2.4, 0) else nil,
		4.1 + pulse * 0.2,
		clock * 0.8,
		mine,
		if friendGround then friendColor else mine
	)
	local lift = Vector3.new(0, 0.3, 0)
	local linked = friendGround ~= nil and mineGround ~= nil
	drawRing(myRing, if linked and mineGround then mineGround + lift else nil, 2.3, clock, mine, friendColor)
	drawRing(friendRing, if linked and friendGround then friendGround + lift else nil, 2.3, -clock, friendColor, mine)

	link.Enabled = linked
	if mineGround and friendGround then
		local chest = Vector3.new(0, 1.6, 0)
		linkA.WorldCFrame = CFrame.fromMatrix(mineGround + chest, Vector3.yAxis, Vector3.xAxis)
		linkB.WorldCFrame = CFrame.fromMatrix(friendGround + chest, -Vector3.yAxis, Vector3.xAxis)
		link.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, mine),
			ColorSequenceKeypoint.new(0.45, mine),
			ColorSequenceKeypoint.new(0.55, friendColor),
			ColorSequenceKeypoint.new(1, friendColor),
		})
		local width = if urgent then 0.7 else 0.4
		link.Width0 = width + pulse * 0.08
		link.Width1 = width + pulse * 0.08
	end
end

return HintRing
