--!strict
-- EggView: quả trứng rồng. Vỏ là một mesh có xương, mỗi mảnh vỡ là một xương, nên nứt và bung đều mượt.
-- Màu ánh sáng qua khe nứt cho biết độ hiếm TRƯỚC khi thấy rồng; Thần thoại chạy bảy sắc.
-- SetPose(cf): cf là đáy ổ, trứng cao khoảng 4 stud. Gọi Update(dt) mỗi khung hình.
--
-- BÀI HỌC (lỗi "lõi nằm trên đầu trứng"): MeshPart dựng từ EditableMesh chỉ được Roblox dời về tâm hộp bao khi
-- có xương (xương Root đã trừ tâm). Mesh KHÔNG xương (ổ, lõi, vành, vết nứt) vẽ đỉnh đúng như tọa độ gốc quanh CFrame,
-- nên PivotOffset = -tâm của MeshLoader đẩy chúng lệch đúng bằng tâm hộp bao (lõi lệch 2,1 stud lên trên).
-- Phần không xương phải để PivotOffset = identity. Canh: tests/species.luau "trứng: lõi nằm trong vỏ".
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("DBB")
local MeshLoader = require(Shared:WaitForChild("MeshLoader") :: any) :: any
local Palettes = require(script.Parent.Palettes)

-- Nơi gọi có thể giấu độ hiếm và chỉ đưa màu vào Glow; gặp đúng màu Thần thoại thì vẫn chạy bảy sắc
local mythicColor: Color3? = nil
do
	local module = Shared:FindFirstChild("Species")
	local ok, species = pcall(function()
		return if module then (require :: any)(module) else nil
	end)
	if ok and species and species.rarityColor then
		mythicColor = species.rarityColor.Mythic
	end
end

local EggView = {}
EggView.__index = EggView

type Shard = { bone: Bone, rest: Vector3, out: Vector3, pos: Vector3, vel: Vector3, axis: Vector3, spin: number, angle: number, cradle: boolean }
export type Egg = typeof(setmetatable({} :: {
	model: Model,
	shell: MeshPart, nest: MeshPart, core: MeshPart, ring: MeshPart, cracks: { MeshPart }, light: PointLight?,
	shards: { Shard }, pose: CFrame, time: number,
	tilt: Vector3, tiltVel: Vector3, hop: number, hopVel: number, twist: number, twistVel: number,
	step: number, shown: { number }, gap: number, pulse: number,
	color: Color3, rainbow: boolean, amount: number, glow: number,
	openAt: number?, rng: Random, twitchIn: number,
	holding: boolean, hold: number, half: boolean, fadeFrom: number,
}, EggView))

EggView.BABY_POINT = Vector3.new(0, 0.1, 0) -- chỗ rồng con đứng, so với đáy ổ: giữa lòng ổ (ổ rộng 1,12 stud, cao 0,66)
EggView.NEST_RADIUS, EggView.NEST_HEIGHT = 1.12, 0.66
EggView.PARTS = { "mesh", "nest", "core", "ring", "crack1", "crack2", "crack3" }

local NEST_TOP = 0.42 -- trứng lăn quanh điểm chạm này
local GAP = { 0.03, 0.075, 0.13 } -- mảnh vỏ hở dần theo từng nấc nứt: khe đủ rộng để thấy lõi sáng bên trong
local GLOW = { 0.5, 0.75, 1 }
local NEON = 0.72 -- Neon làm cháy trắng nên phải dìm màu xuống
local FADE_FROM, FADE_TIME = 1.7, 0.7
local HALF_FADE_FROM = 4.4 -- nửa vỏ dưới ở lại làm cái nôi cho rồng con
local CRADLE_Y = 2.4 -- mảnh có tâm thấp hơn mức này (tọa độ Blender của xương) thuộc nửa vỏ dưới
local GRAVITY = 24
local sin, cos, exp, clamp, pi = math.sin, math.cos, math.exp, math.clamp, math.pi

-- Bảy sắc chạy chậm, độ sáng đều nên không nhấp nháy
local function rainbowAt(t: number): Color3
	local r, g, b = 0.62 + 0.38 * cos(t), 0.62 + 0.38 * cos(t - 2.1), 0.62 + 0.38 * cos(t - 4.2)
	return Color3.new(r, g, b)
end

local function nameOf(element: string): string
	return if (Palettes.SOURCE :: any)[element] then "Egg" .. element else "EggFire"
end

-- Dựng sẵn mesh của quả trứng (có yield) để lúc nở không khựng: MeshLoader nhớ mesh đã dựng
function EggView.preload(element: string)
	local data = (require :: any)(Shared:WaitForChild("MeshData"):WaitForChild(nameOf(element)))
	for _, key in EggView.PARTS do
		local ok, made = pcall(function(): MeshPart
			return if key == "mesh" then MeshLoader.create(data) else MeshLoader.create({ mesh = data[key] })
		end)
		if ok then
			made:Destroy()
		end
		task.wait()
	end
end

function EggView.new(element: string, rarity: string?, parent: Instance, quality: string): Egg
	local folder = Shared:WaitForChild("MeshData")
	local name = nameOf(element)
	local data = (require :: any)(folder:WaitForChild(name))
	local model = Instance.new("Model")
	model.Name = name
	local function part(key: string, neon: boolean): MeshPart
		local made: MeshPart = if key == "mesh" then MeshLoader.create(data) else MeshLoader.create({ mesh = data[key] })
		made.Name = key
		if key ~= "mesh" then
			made.PivotOffset = CFrame.identity -- mesh không xương: xem BÀI HỌC ở đầu file
		end
		if neon then
			made.Material = Enum.Material.Neon
			made.CastShadow = false
			made.Transparency = 1
		end
		made.Parent = model
		return made
	end
	local shell = part("mesh", false)
	model.PrimaryPart = shell
	local rng = Random.new()
	local shards: { Shard } = {}
	for _, item in shell:GetDescendants() do
		if item:IsA("Bone") and string.sub(item.Name, 1, 1) == "P" then
			local info: any = nil
			for _, b in data.bones do
				if b.name == item.Name then
					info = b
				end
			end
			local rest = Vector3.new(info.pos[1], info.pos[2], info.pos[3])
			local flat = Vector3.new(rest.X, 0, rest.Z)
			local bottom = item.Name == "P1"
			local out = if bottom then Vector3.zero else (flat + Vector3.new(0, (rest.Y - 2) * 0.55, 0)).Unit
			local axis = if bottom then Vector3.xAxis else Vector3.yAxis:Cross(out).Unit
			if axis.X ~= axis.X then
				axis = Vector3.xAxis
			end
			shards[#shards + 1] = {
				bone = item :: Bone, rest = rest, out = out, pos = Vector3.zero, vel = Vector3.zero,
				axis = axis, spin = rng:NextNumber(2.5, 5.5), angle = 0, cradle = bottom or rest.Y < CRADLE_Y,
			}
		end
	end
	local self: Egg = setmetatable({
		model = model, shell = shell, nest = part("nest", false), core = part("core", true), ring = part("ring", true),
		cracks = { part("crack1", true), part("crack2", true), part("crack3", true) }, light = nil :: PointLight?,
		shards = shards, pose = CFrame.identity, time = rng:NextNumber(0, 10),
		tilt = Vector3.zero, tiltVel = Vector3.zero, hop = 0, hopVel = 0, twist = 0, twistVel = 0,
		step = 0, shown = { 0, 0, 0 }, gap = 0, pulse = 0,
		color = Color3.new(1, 1, 1), rainbow = false, amount = 0, glow = 0,
		openAt = nil :: number?, rng = rng, twitchIn = rng:NextNumber(1, 3),
		holding = false, hold = 0, half = false, fadeFrom = FADE_FROM,
	}, EggView)
	if quality ~= "Light" then
		local light = Instance.new("PointLight")
		light.Brightness = 0
		light.Range = 14
		light.Shadows = false
		light.Parent = self.core
		self.light = light
	end
	if rarity then
		self:SetRarity(rarity)
	end
	model.Parent = parent
	return self
end

function EggView.SetPose(self: Egg, cf: CFrame)
	self.pose = cf
end

-- Màu ánh sáng theo độ hiếm. Thần thoại thì chạy bảy sắc thay vì một màu.
function EggView.SetRarity(self: Egg, rarity: string)
	self.color = Color3.fromHex(Palettes.RARITY_LIGHT[rarity] or "FFFFFF")
	self.rainbow = rarity == "Mythic"
end

-- Nấc nứt 0..3; mỗi nấc trứng giật một cái và khe hở rộng thêm
function EggView.SetCrack(self: Egg, step: number)
	step = clamp(math.floor(step), 0, 3)
	if step > self.step then
		self.pulse = 1
		self:Wobble(0.45 + 0.2 * step)
	end
	self.step = step
end

-- strength 0..1: trứng lắc và nhún, tự tắt dần
function EggView.Wobble(self: Egg, strength: number)
	local a = self.rng:NextNumber(0, 2 * pi)
	local s = clamp(strength, 0, 1.5)
	self.tiltVel += Vector3.new(cos(a), 0, sin(a)) * s * 3.4
	self.twistVel += self.rng:NextNumber(-1, 1) * s * 2.5
	if self.hop < 0.02 then
		self.hopVel += s * 3.1
	end
end

-- Nín một nhịp: ngừng cựa quậy, lõi sáng hết cỡ và rung rất khẽ
function EggView.Hold(self: Egg, on: boolean)
	self.holding = on
end

-- amount 0..1: độ sáng của lõi và vành ổ. Không gọi thì sáng theo nấc nứt.
function EggView.Glow(self: Egg, color: Color3, amount: number)
	if mythicColor and color == mythicColor then
		self.rainbow = true
	elseif not self.rainbow then
		self.color = color
	end
	self.amount = clamp(amount, 0, 1)
end

-- Vỏ bung thành mảnh rơi quanh ổ rồi mờ dần; ổ ở lại. keepHalf: nửa vỏ dưới ở lại làm nôi cho rồng con.
function EggView.Open(self: Egg, keepHalf: boolean?)
	if self.openAt then
		return
	end
	self.openAt = self.time
	self.half = keepHalf == true
	self.fadeFrom = if self.half then HALF_FADE_FROM else FADE_FROM
	self.holding = false
	self.tiltVel, self.twistVel = Vector3.zero, 0
	for _, s in self.shards do
		if s.out.Magnitude > 0 and not (self.half and s.cradle) then
			s.vel = s.out * self.rng:NextNumber(4.2, 6.4) + Vector3.new(0, self.rng:NextNumber(4.5, 7.5), 0)
		end
	end
end

function EggView.IsOpen(self: Egg): boolean
	return self.openAt ~= nil
end

-- Chỉ còn ổ (vỏ đã tan): cho cảnh nở dùng lại ổ làm nền
function EggView.IsGone(self: Egg): boolean
	local opened = self.openAt
	return opened ~= nil and self.time - opened > self.fadeFrom + FADE_TIME
end

local function tint(part: MeshPart, color: Color3, alpha: number)
	part.Color = Color3.new(color.R * NEON, color.G * NEON, color.B * NEON)
	part.Transparency = 1 - clamp(alpha, 0, 1)
end

function EggView.Update(self: Egg, dt: number)
	dt = clamp(dt, 0, 0.1)
	self.time += dt
	local t = self.time
	local opened = self.openAt
	-- sống động cả khi chưa ai động vào: thở nhẹ, thỉnh thoảng cựa mình
	if not opened and not self.holding then
		self.twitchIn -= dt
		if self.twitchIn <= 0 then
			self.twitchIn = self.rng:NextNumber(1.6, 3.8) / (1 + self.step)
			self:Wobble(0.16 + 0.08 * self.step)
		end
	end
	self.hold += ((if self.holding then 1 else 0) - self.hold) * (1 - exp(-7 * dt))
	-- con lật đật: lò xo nghiêng, xoay, nhún, chia nhỏ bước cho ổn định
	local steps = math.max(1, math.ceil(dt / 0.012))
	local h = dt / steps
	for _ = 1, steps do
		self.tiltVel += (self.tilt * -120 - self.tiltVel * 3.6) * h
		self.tilt += self.tiltVel * h
		self.twistVel += (self.twist * -70 - self.twistVel * 4) * h
		self.twist += self.twistVel * h
		self.hopVel -= GRAVITY * h
		self.hop += self.hopVel * h
		if self.hop < 0 then
			self.hop = 0
			self.hopVel = if self.hopVel < -1.2 then -self.hopVel * 0.32 else 0
		end
	end
	local sway = sin(t * 1.7) * 0.012
	-- nín: rung khẽ rất nhanh quanh trục đứng, không đổi chỗ nên không gây say
	local tremble = self.hold * sin(t * 47) * 0.018
	local tilt = CFrame.fromEulerAnglesXYZ(clamp(self.tilt.Z, -0.3, 0.3) + cos(t * 1.3) * 0.010 + tremble, self.twist, -clamp(self.tilt.X, -0.3, 0.3) + sway - tremble)
	local shellCf = self.pose * CFrame.new(0, NEST_TOP + self.hop, 0) * tilt * CFrame.new(0, -NEST_TOP, 0)

	-- mảnh vỏ
	self.pulse *= exp(-6 * dt)
	local wantGap = if self.step > 0 then GAP[self.step] else 0
	self.gap += (wantGap - self.gap) * (1 - exp(-14 * dt))
	local fade = 0
	if opened then
		local since = t - opened
		fade = clamp((since - self.fadeFrom) / FADE_TIME, 0, 1)
		for _, s in self.shards do
			if self.half and s.cradle then
				-- nửa vỏ dưới nằm yên, hở nhẹ ra ngoài như cánh hoa
				s.bone.Transform = CFrame.new(s.out * 0.09)
				continue
			end
			if s.out.Magnitude > 0 then
				s.vel -= Vector3.new(0, GRAVITY * dt, 0)
				s.pos += s.vel * dt
				s.angle += s.spin * dt
				local floor = 0.12 - s.rest.Y
				if s.pos.Y < floor and s.vel.Y < 0 then
					s.pos = Vector3.new(s.pos.X, floor, s.pos.Z)
					s.vel = Vector3.new(s.vel.X * 0.45, -s.vel.Y * 0.28, s.vel.Z * 0.45)
					s.spin *= 0.3
				end
			end
			s.bone.Transform = CFrame.new(s.pos) * CFrame.fromAxisAngle(s.axis, s.angle)
		end
	else
		for i, s in self.shards do
			local breathe = self.gap * (1 + 0.25 * sin(t * 3.1 + i * 1.9)) + self.pulse * 0.05 * (if self.step > 0 then 1 else 0) + self.hold * 0.012
			s.bone.Transform = CFrame.new(s.out * breathe)
		end
	end

	-- ánh sáng
	local wanted = math.max(self.amount, if self.step > 0 then GLOW[self.step] else 0, self.hold)
	if opened then
		wanted = clamp(1 - (t - opened) / 0.35, 0, 1)
	end
	self.glow += (wanted - self.glow) * (1 - exp(-8 * dt))
	local beat = self.glow * (0.88 + 0.12 * sin(t * 4))
	local color = if self.rainbow then rainbowAt(t * 1.6) else self.color
	for i, crack in self.cracks do
		local on = if i <= self.step and not opened then 1 else 0
		self.shown[i] += (on - self.shown[i]) * (1 - exp((if opened then -30 else -11) * dt))
		-- vết nứt luôn sáng hơn màu độ hiếm một nấc để nổi trên mọi màu vỏ; viền tối nằm sẵn trong mesh
		tint(crack, if self.rainbow then rainbowAt(t * 1.6 + i * 1.5) else color:Lerp(Color3.new(1, 1, 1), 0.35), self.shown[i])
		crack:PivotTo(shellCf)
	end
	tint(self.core, color, if self.step > 0 or opened or self.amount > 0 or self.holding then (if opened then self.glow * 0.55 else 1) else 0)
	tint(self.ring, if self.rainbow then rainbowAt(t * 1.6 + 3) else color, beat)
	local light = self.light
	if light then
		light.Color = color
		light.Brightness = beat * 2.2
	end
	self.shell.Transparency = fade
	self.shell:PivotTo(shellCf)
	self.core:PivotTo(shellCf)
	self.nest:PivotTo(self.pose)
	self.ring:PivotTo(self.pose)
end

function EggView.Destroy(self: Egg)
	table.clear(self.shards)
	self.model:Destroy()
end

return EggView
