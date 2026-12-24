--!strict
-- Bursts: các mảnh hiệu ứng nhỏ dùng lại: mảnh văng, vòng lan, tia lấp lánh.
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Bursts = {}

function Bursts.block(name: string, size: Vector3, color: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	return p
end

-- Mảnh nhỏ bắn tung ra rồi rơi xuống
function Bursts.shards(position: Vector3, colors: { Color3 }, count: number, speed: number)
	for i = 1, count do
		local shard = Bursts.block("Manh", Vector3.new(0.5, 1 + math.random() * 0.8, 0.5), colors[i % #colors + 1])
		shard.CFrame = CFrame.new(position) * CFrame.Angles(math.random() * 6, math.random() * 6, 0)
		shard.Parent = Workspace
		local angle = i / count * math.pi * 2
		shard.AssemblyLinearVelocity = Vector3.new(math.cos(angle) * speed, speed * 1.5 + math.random() * 18, math.sin(angle) * speed)
		shard.AssemblyAngularVelocity = Vector3.new(math.random(-12, 12), math.random(-12, 12), 0)
		Debris:AddItem(shard, 0.9)
	end
end

-- Vòng tròn phẳng lan ra trên mặt đất
function Bursts.ring(position: Vector3, color: Color3, radius: number, seconds: number)
	local ring = Bursts.block("Vong", Vector3.new(0.25, 2, 2), color)
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.Transparency = 0.15
	ring.CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.pi / 2)
	ring.Parent = Workspace
	TweenService:Create(ring, TweenInfo.new(seconds, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.1, radius * 2, radius * 2),
		Transparency = 1,
	}):Play()
	Debris:AddItem(ring, seconds + 0.1)
end

function Bursts.sparkle(position: Vector3, color: Color3, count: number, speed: number)
	local anchor = Instance.new("Attachment")
	anchor.WorldPosition = position
	anchor.Parent = Workspace.Terrain
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
	emitter.Size = NumberSequence.new(1.2, 0)
	emitter.Lifetime = NumberRange.new(0.5, 1)
	emitter.Speed = NumberRange.new(speed * 0.5, speed)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Drag = 2
	emitter.LightEmission = 0.4
	emitter.Enabled = false
	emitter.Parent = anchor
	emitter:Emit(count)
	Debris:AddItem(anchor, 1.2)
end

return Bursts
