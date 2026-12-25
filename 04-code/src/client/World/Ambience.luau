--!strict
-- Ambience: mọi thứ cử động trong cảnh: thuyền nhấp nhô, đèn đung đưa, lửa, mây, chim lạc, thác, đom đóm, Rồng Mẹ thở.
-- Chim, đom đóm, thác chỉ dựng khi cài đặt cho phép (decor, water, particles) và gỡ ngay khi tắt; thác chỉ dựng khi lại gần.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.DBB.Config)
local WorldLayout = require(ReplicatedStorage.DBB.WorldLayout)
local Spec = require(script.Parent.Parent.Quality.Spec)
local Scenery = require(script.Parent.Scenery)

local Ambience = {}

local sin, cos = math.sin, math.cos
local REACH: { [string]: number } = { Boat = 420, Lantern = 130, Flame = 170, Shaft = 400, Mother = math.huge, Ring = 60 }

type Bird = { part: MeshPart, left: Bone?, right: Bone?, x: number, y: number, z: number, radius: number, speed: number, phase: number }
type Fall = { strips: { MeshPart }, base: CFrame, height: number, mist: BasePart?, width: number, built: boolean }
type Glint = { part: BasePart, x: number, y: number, z: number, phase: number }
local birds: { Bird } = {}
local falls: { Fall } = {}
local glints: { Glint } = {}
local breathA: { Bone }, breathB: { Bone }, heads: { Bone } = {}, {}, {}
local home: Folder? = nil
local motherPart: MeshPart? = nil
local fallBase: MeshPart? = nil
local want = { birds = 15, glints = 40, water = true }
local STRIP = 9 -- khoảng cách hai dải nước nối nhau
local FALLS = WorldLayout.Waterfalls -- chỗ rơi, độ cao đỉnh, hướng quay ra, bề rộng
-- Đàn chim lượn quanh năm vùng: sân, Rồng Mẹ, làng chài, đồi tre, bậc thang
local FLOCKS = { { 0, -130 }, { 255, -250 }, { -480, 160 }, { 560, 820 }, { -640, 840 } }

local function makeBird(i: number, original: MeshPart): Bird
	local flock = i % 5
	local part = original:Clone()
	part.Name = "ChimLac"
	part.CastShadow = false
	part.Parent = home
	return {
		part = part,
		left = part:FindFirstChild("WingL", true) :: Bone?,
		right = part:FindFirstChild("WingR", true) :: Bone?,
		x = FLOCKS[flock + 1][1],
		y = 58 + flock * 16 + (i % 4) * 5,
		z = FLOCKS[flock + 1][2],
		radius = 110 + flock * 22 + (i % 5) * 9,
		speed = 0.13 + 0.02 * flock,
		phase = i * 0.16 + flock * 2,
	}
end

local function makeGlint(i: number): Glint
	local part = Instance.new("Part")
	part.Name = "DomDom"
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.one * (0.35 + (i % 3) * 0.12)
	part.Material = Enum.Material.Neon
	part.Color = if i % 3 == 0 then Color3.fromRGB(198, 150, 255) else Color3.fromRGB(150, 255, 214)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	local gallery = i % 4 == 0
	return {
		part = part,
		x = if gallery then -106 + sin(i * 3.1) * 24 else sin(i * 2.4) * 30,
		y = 9 + (i * 7 % 26),
		z = if gallery then -400 + cos(i * 1.9) * 20 else -300 - (i * 37 % 170),
		phase = i * 1.7,
	}
end

local function dropFall(fall: Fall)
	for _, strip in fall.strips do
		strip:Destroy()
	end
	if fall.mist then
		fall.mist:Destroy()
	end
	fall.strips, fall.mist, fall.built = {}, nil, false
end

-- Dựng thác khi lại gần: dải nước nối nhau và sương bốc ở chân thác
local function buildFall(fall: Fall, original: MeshPart)
	for i = 1, math.ceil(fall.height / STRIP) + 1 do
		local strip = original:Clone()
		strip.Size *= Vector3.new(fall.width, 1, 1)
		local center = original:GetAttribute("Center")
		if typeof(center) == "Vector3" then
			strip.PivotOffset = CFrame.new(-center.X * fall.width, -center.Y, -center.Z)
		end
		strip.Name = "Thac"
		strip.Transparency = 0.28
		strip.CastShadow = false
		strip.Parent = home
		fall.strips[i] = strip
	end
	local mist = Instance.new("Part")
	mist.Name = "SuongThac"
	mist.Size = Vector3.new(9 * fall.width, 1, 5)
	mist.CFrame = fall.base * CFrame.new(0, 1, 2)
	mist.Transparency = 1
	mist.Anchored = true
	mist.CanCollide = false
	mist.CanQuery = false
	mist.CanTouch = false
	local spray = Instance.new("ParticleEmitter")
	spray.Texture = "rbxasset://textures/particles/smoke_main.dds"
	spray.Color = ColorSequence.new(Color3.fromRGB(214, 230, 232))
	spray.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 11) })
	spray.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.72), NumberSequenceKeypoint.new(1, 1) })
	spray.Lifetime = NumberRange.new(2.2, 3.6)
	spray.Rate = 9
	spray.Speed = NumberRange.new(2, 5)
	spray.SpreadAngle = Vector2.new(50, 50)
	spray.Rotation = NumberRange.new(0, 360)
	spray.RotSpeed = NumberRange.new(-14, 14)
	spray.LightInfluence = 1
	spray.Parent = mist
	mist.Parent = home
	fall.mist = mist
	fall.built = true
end

-- Đưa số chim, đom đóm, thác về đúng cài đặt; có thể yield (đợi bản gốc chim và thác)
local function reconcile()
	if not home then
		return
	end
	if want.birds > 0 and #birds < want.birds then
		local original = Scenery.original("WorldBird")
		for i = #birds + 1, if original then want.birds else 0 do
			birds[i] = makeBird(i, original :: MeshPart)
		end
	end
	while #birds > want.birds do
		local last = birds[#birds]
		birds[#birds] = nil :: any
		last.part:Destroy()
	end
	if want.birds == 0 then
		Scenery.release("WorldBird")
	end
	while #glints < want.glints do
		glints[#glints + 1] = makeGlint(#glints + 1)
	end
	while #glints > want.glints do
		local last = glints[#glints]
		glints[#glints] = nil :: any
		last.part:Destroy()
	end
	if want.water and not fallBase then
		fallBase = Scenery.original("WorldFall")
	elseif not want.water then
		for _, fall in falls do
			dropFall(fall)
		end
		fallBase = nil
		Scenery.release("WorldFall")
	end
end

-- Cài đặt: decor (chim, đom đóm), water (thác), particles (số lượng). Gọi lúc nào cũng được
function Ambience.configure(options: { decor: boolean, water: boolean, particles: number })
	want.birds = if options.decor then math.floor(15 * options.particles + 0.5) else 0
	want.glints = if options.decor then math.floor(40 * options.particles + 0.5) else 0
	want.water = options.water
	task.spawn(reconcile)
end

-- Gọi trong task.spawn, sau khi cảnh chính đã dựng. level: đặt luôn theo bảng mức (công cụ, bài kiểm tra); bỏ trống thì theo Ambience.configure
function Ambience.build(level: string?)
	local folder = Instance.new("Folder")
	folder.Name = "DBBAmbience"
	folder.Parent = Workspace
	home = folder
	for _, f in FALLS do
		table.insert(falls, { strips = {} :: { MeshPart }, mist = nil :: BasePart?, built = false, base = CFrame.new(f.x, f.foot, f.z) * CFrame.Angles(0, f.yaw, 0), height = f.top - f.foot, width = f.width })
	end
	local preset = if level then Spec.PRESETS[level] else nil
	if preset then
		Ambience.configure({ decor = preset.decor, water = preset.water, particles = preset.particles })
	else
		task.spawn(reconcile)
	end
end

local function stepMother(clock: number, prop: Scenery.Prop)
	if motherPart ~= prop.part then
		-- Rồng Mẹ vừa được dựng lại: lấy lại xương
		motherPart = prop.part
		table.clear(breathA)
		table.clear(breathB)
		table.clear(heads)
		for name, list in { ThoA = breathA, ThoB = breathB, Dau = heads } :: { [string]: { Bone } } do
			local bone = (prop.part :: MeshPart):FindFirstChild(name, true)
			if bone and bone:IsA("Bone") then
				table.insert(list, bone)
			end
		end
	end
	-- Hít vào nhanh, thở ra chậm, ngực trước sườn sau
	local t = clock * 0.9
	local a = CFrame.new(0, 1.5 * (0.5 + 0.5 * sin(t + 0.5 * sin(t))), 0)
	local b = CFrame.new(0, 1.3 * (0.5 + 0.5 * sin(t - 0.8 + 0.5 * sin(t - 0.8))), 0)
	local head = CFrame.new(0, 0.55 * sin(t - 0.4), 0) * CFrame.Angles(0.012 * sin(t - 0.6), 0, 0.01 * sin(t * 0.5))
	for _, bone in breathA do
		bone.Transform = a
	end
	for _, bone in breathB do
		bone.Transform = b
	end
	for _, bone in heads do
		bone.Transform = head
	end
end

-- Độ trong của vòng bay theo khoảng cách từ ống kính tới viền vòng: dưới 25 stud mờ dần, dưới 8 thì tan hẳn,
-- kẻo cưỡi rồng lớn lượn sát vòng là cả dải màn hình bị che
function Ambience.ringFade(cf: CFrame, eye: Vector3, glow: number): number
	local p = cf:PointToObjectSpace(eye)
	local side = math.sqrt(p.X * p.X + p.Y * p.Y) - Config.Rings.Radius
	local near = math.sqrt(side * side + p.Z * p.Z)
	return 1 - (1 - glow) * math.clamp((near - 8) / 17, 0, 1)
end

local function stepProps(clock: number, eye: Vector3)
	for _, prop in Scenery.moving do
		if not prop.shown then
			continue
		end
		local motion = prop.item.motion :: string
		if (prop.cf.Position - eye).Magnitude > REACH[motion] then
			continue
		end
		local p = prop.phase
		local cf = prop.cf
		if motion == "Lantern" then
			cf *= CFrame.Angles(0.11 * sin(clock * 1.3 + p), 0, 0.14 * sin(clock * 1.05 + p * 1.7))
		elseif motion == "Boat" then
			cf *= CFrame.new(0, 0.35 * sin(clock * 0.9 + p), 0) * CFrame.Angles(0.02 * sin(clock * 0.7 + p), 0, 0.035 * sin(clock * 0.8 + p * 2))
		elseif motion == "Flame" then
			local lift = 1 + 0.16 * sin(clock * 9 + p) + 0.08 * sin(clock * 15.7 + p)
			-- Lửa liếm bằng cách nhấp nhô và nghiêng, KHÔNG đổi Size: đổi cỡ mesh liên tục làm game lag dần
			cf *= CFrame.new(0, (lift - 1) * 1.6, 0) * CFrame.Angles(0.10 * sin(clock * 5.3 + p), clock * 1.8, 0.12 * sin(clock * 6.1 + p * 2))
		elseif motion == "Shaft" then
			(prop.part :: MeshPart).Transparency = (prop.item.glow or 0.9) + 0.02 * sin(clock * 0.6 + p)
			continue
		elseif motion == "Ring" then
			(prop.part :: MeshPart).Transparency = Ambience.ringFade(cf, eye, prop.item.glow or 0)
			continue
		elseif motion == "Mother" then
			stepMother(clock, prop)
			continue
		end
		(prop.part :: MeshPart):PivotTo(cf)
	end
end

function Ambience.step(clock: number, eye: Vector3, cave: number)
	stepProps(clock, eye)
	for _, bird in birds do
		local a = clock * bird.speed + bird.phase
		local bob = 3 * sin(clock * 0.7 + bird.phase * 3)
		local x, z = bird.x + cos(a) * bird.radius, bird.z + sin(a) * bird.radius
		-- Đầu chim là -Z: quay theo tiếp tuyến vòng lượn, nghiêng vào tâm
		bird.part:PivotTo(CFrame.new(x, bird.y + bob, z) * CFrame.Angles(0, math.pi - a, 0) * CFrame.Angles(0, 0, 0.22))
		-- Vỗ vài nhịp rồi lượn
		local flap = sin(clock * 7 + bird.phase * 9) * math.clamp(0.35 + sin(clock * 0.8 + bird.phase * 5), 0.12, 1) * 0.75
		if bird.left and bird.right then
			bird.left.Transform = CFrame.Angles(0, 0, -flap)
			bird.right.Transform = CFrame.Angles(0, 0, flap)
		end
	end
	for _, fall in falls do
		local distance = (fall.base.Position - eye).Magnitude
		if not fall.built and distance < 420 and fallBase then
			buildFall(fall, fallBase :: MeshPart)
		elseif fall.built and distance > 520 then
			dropFall(fall)
		end
		if fall.built then
			local slide = (clock * 24) % STRIP
			for i, strip in fall.strips do
				local down = (i - 1) * STRIP + slide
				strip:PivotTo(fall.base * CFrame.new(0.5 * sin(i * 2.2), math.max(fall.height - down, 7), 0.35 * (i % 2)))
			end
		end
	end
	local lit = cave > 0.02
	for _, glint in glints do
		if lit then
			local t = clock * 0.5 + glint.phase
			glint.part.CFrame = CFrame.new(glint.x + 4 * sin(t * 1.3), glint.y + 2.6 * sin(t * 1.9), glint.z + 4 * cos(t))
			glint.part.Transparency = 0.45 + 0.45 * sin(t * 2.3)
		end
		if (glint.part.Parent ~= nil) ~= lit then
			glint.part.Parent = if lit then home else nil
		end
	end
end

-- Chỉ dùng cho công cụ xuất ảnh duyệt
Ambience._falls, Ambience._birds, Ambience._glints = falls, birds, glints

return Ambience
