--!strict
-- Ambience: mọi thứ cử động trong cảnh: thuyền nhấp nhô, đèn đung đưa, lửa, mây, chim lạc, thác, đom đóm, Rồng Mẹ thở.
-- Không tạo bảng hay Instance mới trong step; chỉ làm việc với vật đang hiện và ở gần.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local WorldLayout = require(ReplicatedStorage.DBB.WorldLayout)
local Scenery = require(script.Parent.Scenery)

local Ambience = {}

local sin, cos = math.sin, math.cos
local REACH: { [string]: number } = { Boat = 420, Lantern = 130, Flame = 170, Cloud = math.huge, Shaft = 400, Mother = math.huge }

type Bird = { part: MeshPart, left: Bone?, right: Bone?, x: number, y: number, z: number, radius: number, speed: number, phase: number }
type Fall = { strips: { MeshPart }, base: CFrame, height: number, puffs: { BasePart }, shown: boolean }
type Glint = { part: BasePart, x: number, y: number, z: number, phase: number }
local birds: { Bird } = {}
local falls: { Fall } = {}
local glints: { Glint } = {}
local breathA: { Bone }, breathB: { Bone }, heads: { Bone } = {}, {}, {}
local home: Folder? = nil
local motherReady = false
local STRIP = 9 -- khoảng cách hai dải nước nối nhau
local FALLS = {
	-- chỗ rơi, độ cao đỉnh, hướng quay ra, bề rộng
	{ x = -161, z = -130, top = 58, foot = -4, yaw = 0.86, width = 1.7 },
	{ x = -106, z = -398, top = 66, foot = 5, yaw = 0.3, width = 1.1 },
	{ x = 62, z = -248, top = 74, foot = -4, yaw = 0.35, width = 1.5 },
}

local function buildBirds(parent: Instance, count: number)
	local original = Scenery.original("WorldBird")
	if not original then
		return
	end
	for i = 1, count do
		local flock = i % 3
		local part = original:Clone()
		part.Name = "ChimLac"
		part.CastShadow = false
		part.Parent = parent
		birds[i] = {
			part = part,
			left = part:FindFirstChild("WingL", true) :: Bone?,
			right = part:FindFirstChild("WingR", true) :: Bone?,
			x = if flock == 0 then 0 elseif flock == 1 then 120 else -150,
			y = 58 + flock * 22 + (i % 4) * 5,
			z = if flock == 0 then -120 elseif flock == 1 then 190 else 90,
			radius = 82 + flock * 26 + (i % 5) * 7,
			speed = 0.13 + 0.02 * flock,
			phase = i * 0.16 + flock * 2,
		}
	end
end

local function buildFalls(parent: Instance)
	local original = Scenery.original("WorldFall")
	if not original then
		return
	end
	for _, f in FALLS do
		local height = f.top - f.foot
		local fall: Fall = { strips = {}, puffs = {}, base = CFrame.new(f.x, f.foot, f.z) * CFrame.Angles(0, f.yaw, 0), height = height, shown = false }
		for i = 1, math.ceil(height / STRIP) + 1 do
			local strip = original:Clone()
			strip.Size *= Vector3.new(f.width, 1, 1)
			local center = original:GetAttribute("Center")
			if typeof(center) == "Vector3" then
				strip.PivotOffset = CFrame.new(-center.X * f.width, -center.Y, -center.Z)
			end
			strip.Name = "Thac"
			strip.Transparency = 0.12
			strip.CastShadow = false
			fall.strips[i] = strip
		end
		for i = 1, 7 do
			local puff = Instance.new("Part")
			puff.Name = "BotThac"
			puff.Shape = Enum.PartType.Ball
			puff.Material = Enum.Material.SmoothPlastic
			puff.Color = Color3.fromRGB(240, 254, 255)
			puff.Anchored = true
			puff.CanCollide = false
			puff.CanQuery = false
			puff.CanTouch = false
			puff.CastShadow = false
			puff.Transparency = 0.15
			puff.Size = Vector3.one * (4 + i % 3 * 1.6)
			puff.CFrame = fall.base * CFrame.new((i - 4) * 1.5 * f.width, 0.6, (i % 2) * 2)
			fall.puffs[i] = puff
		end
		table.insert(falls, fall)
	end
end

local function buildGlints(parent: Instance, count: number)
	for i = 1, count do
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
		glints[i] = {
			part = part,
			x = if gallery then -106 + sin(i * 3.1) * 24 else sin(i * 2.4) * 30,
			y = 9 + (i * 7 % 26),
			z = if gallery then -400 + cos(i * 1.9) * 20 else -300 - (i * 37 % 170),
			phase = i * 1.7,
		}
	end
end

-- Gọi trong task.spawn, sau khi cảnh chính đã dựng
function Ambience.build(level: string)
	local folder = Instance.new("Folder")
	folder.Name = "DBBAmbience"
	folder.Parent = Workspace
	home = folder
	buildBirds(folder, if level == "Light" then 6 elseif level == "Medium" then 10 else 15)
	buildFalls(folder)
	buildGlints(folder, if level == "Light" then 12 elseif level == "Medium" then 24 else 40)
end

local function stepMother(clock: number, prop: Scenery.Prop)
	if not motherReady then
		motherReady = true
		for _, part in { prop.part, prop.rim } :: { any } do
			for name, list in { ThoA = breathA, ThoB = breathB, Dau = heads } :: { [string]: { Bone } } do
				local bone = part:FindFirstChild(name, true)
				if bone and bone:IsA("Bone") then
					table.insert(list, bone)
				end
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
		elseif motion == "Cloud" then
			cf = CFrame.new(((cf.X + clock * 2.2 + 620) % 1240) - 620, cf.Y + 3 * sin(clock * 0.1 + p), cf.Z) * cf.Rotation
		elseif motion == "Shaft" then
			prop.part.Transparency = (prop.item.glow or 0.9) + 0.02 * sin(clock * 0.6 + p)
			continue
		elseif motion == "Mother" then
			stepMother(clock, prop)
			continue
		end
		prop.part:PivotTo(cf)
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
		local near = (fall.base.Position - eye).Magnitude < 420
		if near ~= fall.shown then
			fall.shown = near
			for _, strip in fall.strips do
				strip.Parent = if near then home else nil
			end
			for _, puff in fall.puffs do
				puff.Parent = if near then home else nil
			end
		end
		if near then
			local slide = (clock * 24) % STRIP
			for i, strip in fall.strips do
				local down = (i - 1) * STRIP + slide
				strip:PivotTo(fall.base * CFrame.new(0.5 * sin(i * 2.2), math.max(fall.height - down, 7), 0.35 * (i % 2)))
			end
			for i, puff in fall.puffs do
				puff.CFrame = fall.base * CFrame.new((i - 4) * 2.1, 0.3 + 0.9 * sin(clock * 3.1 + i * 2), 1 + (i % 2) * 1.8)
			end
		end
	end
	local lit = cave > 0.02
	for i, glint in glints do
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
Ambience.WATER = WorldLayout.SeaLevel

return Ambience
