--!strict
-- Placeholders: rồng tạm và hơi thở tạm khi module thật bị thiếu hay bị lỗi.
local Debris = game:GetService("Debris")
local Workspace = game:GetService("Workspace")

local Palette = require(script.Parent.Palette)

local Placeholders = {}

local function part(parent: Instance, shape: Enum.PartType, size: Vector3, color: Color3): Part
	local p = Instance.new("Part")
	p.Shape = shape
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Parent = parent
	return p
end

-- ===== Rồng =====
-- Có đủ hàm của DragonAnimator và YouthAnimator nên nơi gọi không cần biết đây là bản tạm.
local Dragon = {}
Dragon.__index = Dragon

type Piece = { part: BasePart, offset: CFrame }
type DragonState = {
	model: Model,
	pieces: { Piece },
	target: CFrame,
	current: CFrame,
	placed: boolean,
	state: string,
	clock: number,
	size: number, -- 1 = rồng bé, 2.2 = rồng thiếu niên, 4.4 = trưởng thành
	aim: Vector3?,
	ridden: boolean,
	lean: number,
	rootRest: Vector3, -- tâm thân so với bàn chân
}
type Dragon = typeof(setmetatable({} :: DragonState, Dragon))

function Placeholders.newDragon(element: string, parent: Instance, look: string?): Dragon
	local colors = Palette.of(element)
	local youth = look == "Youth" or look == "Adult"
	local size = if look == "Adult" then 4.4 elseif youth then 2.2 else 1
	local model = Instance.new("Model")
	model.Name = "RongTam_" .. element
	local pieces: { Piece } = {}
	local function add(shape: Enum.PartType, dimensions: Vector3, color: Color3, offset: CFrame)
		table.insert(pieces, { part = part(model, shape, dimensions * size, color), offset = CFrame.new(offset.Position * size) * offset.Rotation })
	end
	local ball, block = Enum.PartType.Ball, Enum.PartType.Block
	if youth then
		-- Thân dài: chuỗi bóng nhỏ dần về đuôi
		for i = 0, 5 do
			add(ball, Vector3.one * (1.45 - i * 0.18), if i % 2 == 0 then colors.mid else colors.dark, CFrame.new(0, 0.95, -0.9 + i * 0.72))
		end
		add(ball, Vector3.one * 1.3, colors.mid, CFrame.new(0, 1.75, -2))
		add(ball, Vector3.one * 0.8, colors.light, CFrame.new(0, 1.55, -2.6))
		add(ball, Vector3.one * 0.28, colors.ink, CFrame.new(0.4, 1.95, -2.45))
		add(ball, Vector3.one * 0.28, colors.ink, CFrame.new(-0.4, 1.95, -2.45))
		add(block, Vector3.new(2.6, 0.12, 1.4), colors.light, CFrame.new(1.7, 1.5, 0) * CFrame.Angles(0, 0, 0.35))
		add(block, Vector3.new(2.6, 0.12, 1.4), colors.light, CFrame.new(-1.7, 1.5, 0) * CFrame.Angles(0, 0, -0.35))
	else
		add(ball, Vector3.one * 2.4, colors.mid, CFrame.new(0, 1.5, 0))
		add(ball, Vector3.one * 2, colors.mid, CFrame.new(0, 3, -1))
		add(ball, Vector3.one * 1.1, colors.light, CFrame.new(0, 2.7, -1.9))
		add(ball, Vector3.one * 0.45, colors.ink, CFrame.new(0.5, 3.4, -1.75))
		add(ball, Vector3.one * 0.45, colors.ink, CFrame.new(-0.5, 3.4, -1.75))
		add(block, Vector3.new(1.8, 0.15, 1.2), colors.light, CFrame.new(1.6, 2.4, 0.4) * CFrame.Angles(0, 0, 0.5))
		add(block, Vector3.new(1.8, 0.15, 1.2), colors.light, CFrame.new(-1.6, 2.4, 0.4) * CFrame.Angles(0, 0, -0.5))
		add(ball, Vector3.one * 1.1, colors.dark, CFrame.new(0, 1.2, 1.6))
	end
	model.Parent = parent
	local state: DragonState = {
		model = model,
		pieces = pieces,
		target = CFrame.identity,
		current = CFrame.identity,
		placed = false,
		state = "Idle",
		clock = 0,
		size = size,
		ridden = false,
		lean = 0,
		rootRest = if youth then Vector3.new(0, size, 0) else Vector3.zero,
	}
	return setmetatable(state, Dragon)
end

function Dragon.SetTarget(self: Dragon, cf: CFrame)
	-- Khi bay, cf là tâm thân; đổi về bàn chân cho thống nhất
	local air = self.state == "Fly" or self.state == "FlyFast" or self.state == "Hover"
	self.target = if air then cf * CFrame.new(-self.rootRest) else cf
	if not self.placed then
		self.placed = true
		self.current = self.target
	end
end

function Dragon.SetState(self: Dragon, state: string)
	self.state = state
end

function Dragon.SetFlight(self: Dragon, _velocity: Vector3, turn: number)
	self.lean = -turn -- turn dương là rẽ phải, còn lean dương là nghiêng trái
end

function Dragon.SetBreathing(_self: Dragon, _on: boolean) end

function Dragon.SetRidden(self: Dragon, on: boolean)
	self.ridden = on
end

function Dragon.SetAim(self: Dragon, target: Vector3?)
	self.aim = target
end

local function posed(self: Dragon): CFrame
	return self.current * CFrame.Angles(0, 0, self.lean * 0.4)
end

function Dragon.GetMouth(self: Dragon): CFrame
	local s = self.size
	local mouth = self.current * CFrame.new(if s > 1 then Vector3.new(0, 1.55, -3) * s else Vector3.new(0, 2.7, -2.5))
	local aim = self.aim
	return if aim and (aim - mouth.Position).Magnitude > 1 then CFrame.lookAt(mouth.Position, aim) else mouth
end

function Dragon.GetSeat(self: Dragon): CFrame
	return posed(self) * CFrame.new(0, 1.64 * self.size + 1, -0.27 * self.size)
end

-- Sống lưng gần đúng: đầu ở trước, thân thẳng về sau
function Dragon.GetSpine(self: Dragon, u: number): (CFrame, number)
	local s = self.size
	local z = -2.4 + u * 5.4
	local y = 0.95 + 0.8 * math.clamp((-0.9 - z) / 1.1, 0, 1)
	return posed(self) * CFrame.new(0, y * s, z * s), (0.72 - 0.45 * u) * s
end

function Dragon.GetAnchor(self: Dragon, name: string): CFrame
	if name == "Muzzle" or name == "Head" or name == "HeadTop" or name == "EyeL" or name == "EyeR" then
		return posed(self) * CFrame.new(0, (if name == "HeadTop" then 2.4 else 1.75) * self.size, -2.2 * self.size)
	elseif string.sub(name, 1, 3) == "Paw" then
		return posed(self) * CFrame.new(0, 0.1, if string.sub(name, 4, 4) == "F" then -self.size else self.size)
	end
	local where: { [string]: number } = { Neck = 0.13, Chest = 0.22, Back = 0.33, Hip = 0.5, TailMid = 0.76, TailTip = 1 }
	return (self:GetSpine(where[name] or 0.33))
end

function Dragon.Update(self: Dragon, dt: number)
	self.clock += dt
	if self.ridden then
		self.current = self.target
	else
		self.current = self.current:Lerp(self.target, 1 - math.exp(-8 * dt))
	end
	local fast = self.state == "Run" or self.state == "Happy"
	local bounce = math.abs(math.sin(self.clock * (if fast then 10 else 2))) * (if fast then 0.6 else 0.12)
	local base = self.current * CFrame.Angles(0, 0, self.lean * 0.4) * CFrame.new(0, if self.ridden then 0 else bounce, 0)
	for i, piece in self.pieces do
		local wave = if self.size > 1 and i <= 6 then math.sin(self.clock * 6 - i * 0.8) * 0.12 * i else 0
		piece.part.CFrame = base * CFrame.new(wave, 0, 0) * piece.offset
	end
end

function Dragon.Destroy(self: Dragon)
	self.model:Destroy()
end

-- ===== Hơi thở =====
function Placeholders.startBreath(element: string, getMouth: () -> CFrame, getTarget: () -> Vector3): { Stop: (any) -> () }
	local colors = Palette.of(element)
	local holder = part(Workspace.CurrentCamera or Workspace, Enum.PartType.Block, Vector3.one * 0.2, colors.light)
	holder.Transparency = 1
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = if element == "Fire"
		then "rbxasset://textures/particles/fire_main.dds"
		else "rbxasset://textures/particles/smoke_main.dds"
	emitter.Color = ColorSequence.new(colors.light, colors.mid)
	emitter.Size = NumberSequence.new(0.8, 3)
	emitter.Transparency = NumberSequence.new(0.2, 1)
	emitter.Lifetime = NumberRange.new(0.5, 0.6)
	emitter.Rate = 50
	emitter.SpreadAngle = Vector2.new(6, 6)
	emitter.EmissionDirection = Enum.NormalId.Front
	emitter.Parent = holder
	local running = true
	task.spawn(function()
		while running do
			local mouth, target = getMouth().Position, getTarget()
			if (target - mouth).Magnitude > 0.1 then
				holder.CFrame = CFrame.lookAt(mouth, target)
				emitter.Speed = NumberRange.new((target - mouth).Magnitude / 0.55)
			end
			task.wait()
		end
	end)
	return {
		Stop = function(_self: any)
			if running then
				running = false
				emitter.Enabled = false
				Debris:AddItem(holder, 1)
			end
		end,
	}
end

return Placeholders
