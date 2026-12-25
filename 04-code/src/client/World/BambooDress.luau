--!strict
-- BambooDress: dựng và điều khiển cảnh rừng tre ở máy người chơi (3 khu, sân Mộc Tinh).
-- WorldView gọi: build(level), step(dt, eye), setQuality(opts). Chiến đấu gọi: setBossBeam(on), setBossAlive(on), setBlessed(on).
-- Vị trí mọi vật đến từ BambooLayout (cùng nguồn với server). Chỉ hiện vật ở gần: mỗi 0,25 giây xét lại, rồi dựng dần gần trước xa sau.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local BambooLayout = require(ReplicatedStorage.DBB.BambooLayout)
local MeshLoader = require(ReplicatedStorage.DBB.MeshLoader)
local Remotes = require(ReplicatedStorage.DBB.Remotes)
local BamGate = require(script.Parent.BamGate)

local BambooDress = {}

type Spec = {
	mesh: string,
	range: number, -- xa hơn thì ẩn
	decor: boolean?, -- chi tiết nhỏ: chế độ Máy yếu bỏ
	solid: boolean?, -- có cột chặn đường (đá, cây đa)
	tints: { [string]: Color3 }?, -- màu theo khu
	lantern: boolean?,
}
local WHITE = Color3.new(1, 1, 1)
local SPECS: { [string]: Spec } = {
	Wall = { mesh = "BamWall", range = 250, tints = { BiaRung = Color3.fromRGB(255, 236, 158), SuoiDomDom = Color3.fromRGB(204, 246, 232), RungSau = Color3.fromRGB(150, 190, 176) } },
	Old = { mesh = "BamOld", range = 320 },
	Shoot = { mesh = "BamShoot", range = 120, decor = true },
	Broken = { mesh = "BamBroken", range = 170, decor = true },
	Rock = { mesh = "BamRock", range = 230, solid = true, tints = { BiaRung = WHITE, SuoiDomDom = Color3.fromRGB(214, 232, 255), RungSau = Color3.fromRGB(176, 196, 190) } },
	Thorn = { mesh = "BamThorn", range = 190, decor = true },
	Lamp = { mesh = "BamLamp", range = 190, lantern = true },
	Fence = { mesh = "BamFence", range = 200 },
	Banyan = { mesh = "WorldBanyan", range = 520, solid = true },
	TotemWarm = { mesh = "BamTotem", range = 900 },
	TotemPurple = { mesh = "BamTotem", range = 900 },
	Flower = { mesh = "BamFlower", range = 110, decor = true },
}
local PETALS = { Color3.fromRGB(255, 150, 190), Color3.fromRGB(255, 232, 120), Color3.fromRGB(255, 255, 255), Color3.fromRGB(196, 150, 255), Color3.fromRGB(255, 160, 90) }
local PURPLE = Color3.fromRGB(176, 110, 255)
local LANTERNS = { Color3.fromRGB(255, 190, 70), Color3.fromRGB(255, 132, 100), Color3.fromRGB(255, 226, 150) }

type Prop = { spec: Spec, kind: string, area: string, x: number, y: number, z: number, yaw: number, s: number, solidR: number, tint: Color3?, inst: Instance?, collider: Part?, bloom: number? }

local folder: Folder? = nil
local templates: { [string]: MeshPart | false } = {}
local props: { Prop } = {}
local options = { decor = true, view = 1, outlines = true, level = "High" }
local clock = 0
local lastRefresh = -1
local eyePos = Vector3.zero
local currentArea: string? = nil
local built, ready = false, false -- ready: mọi mesh gốc đã dựng xong, step được phép nhân bản

-- trạng thái cảnh
local blessed, blessAmount = false, 0
local beamOn, bossAlive = false, false
local beam: { core: Part, halo: Part, light: ParticleEmitter }? = nil
local stump: MeshPart? = nil
local stumpBlock: Part? = nil
local ambient: { anchor: Part, low: Part, flies: ParticleEmitter, mist: ParticleEmitter, motes: ParticleEmitter }? = nil
local tint: ColorCorrectionEffect? = nil

local function language(): string
	local ok, value = pcall(function()
		return (require :: any)(script.Parent.Parent.Settings).get("language")
	end)
	return if ok and value == "en" then "en" else "vi"
end

local function original(name: string): MeshPart?
	local got = templates[name]
	if got == nil then
		templates[name] = false
		local module = ReplicatedStorage.DBB.MeshData:FindFirstChild(name)
		if module then
			local ok, made = pcall(function()
				return MeshLoader.create((require :: any)(module))
			end)
			if ok then
				templates[name] = made
			else
				warn("[DBB] BambooDress không dựng được " .. name .. ": " .. tostring(made))
			end
		end
		got = templates[name]
	end
	return got or nil
end

-- Bản sao đặt tại cf; scale chỉ nhân đều (đổi Size một lần, không đổi theo khung hình)
local function stamp(name: string, cf: CFrame, scale: number): MeshPart?
	local base = original(name)
	if not base then
		return nil
	end
	local copy = base:Clone()
	if scale ~= 1 then
		local center = base:GetAttribute("Center")
		copy.Size = base.Size * scale
		if typeof(center) == "Vector3" then
			copy.PivotOffset = CFrame.new(-center * scale)
		end
	end
	copy.Anchored = true
	copy.CanCollide = false
	copy.CanQuery = false
	copy.CanTouch = false
	copy.CastShadow = false
	copy:PivotTo(cf)
	return copy
end

local function glowColor(c: Color3): Color3
	return Color3.new(c.R * 0.62, c.G * 0.62, c.B * 0.62) -- Neon nhân sáng màu đỉnh nên phải hãm
end

-- ===== Vật rải theo khoảng cách =====
local function makeProp(p: BambooLayout.Prop): Prop?
	local spec = SPECS[p.kind]
	if not spec then
		return nil
	end
	local area = p.area or "BiaRung"
	local colour = if spec.tints then spec.tints[area] else nil
	if p.kind == "Flower" then
		colour = PETALS[1 + math.floor((p.x * 7 + p.z * 13) % #PETALS)]
	end
	return {
		spec = spec,
		kind = p.kind,
		area = area,
		x = p.x,
		y = BambooLayout.groundAt(p.x, p.z) - 0.3,
		z = p.z,
		yaw = p.yaw,
		s = p.s,
		solidR = p.solid or 0,
		tint = colour,
		inst = nil,
		collider = nil,
		bloom = nil,
	}
end

local function spawn(prop: Prop)
	local spec = prop.spec
	local dropY = if prop.kind == "Flower" then (blessAmount - 1) * 3.2 else 0
	local cf = CFrame.new(prop.x, prop.y + dropY, prop.z) * CFrame.Angles(0, prop.yaw, 0)
	local mesh = stamp(spec.mesh, cf, prop.s)
	if not mesh then
		return
	end
	mesh.Name = prop.kind
	if prop.tint then
		mesh.Color = prop.tint
	end
	if prop.kind == "Banyan" or prop.kind == "Fence" or prop.kind == "Wall" or prop.kind == "Old" then
		mesh.CastShadow = true
	end
	if prop.kind == "Lamp" then
		-- đèn lồng treo ở đầu cần
		local hook = cf * CFrame.new(3.1 * prop.s, 9 * prop.s, 0)
		local lantern = stamp("WorldLanternA", hook, 0.9)
		if lantern then
			local c = LANTERNS[1 + math.floor((prop.x + prop.z) % #LANTERNS)]
			lantern.Material = Enum.Material.Neon
			lantern.Color = glowColor(c)
			lantern.Parent = mesh
		end
	end
	mesh.Parent = folder
	prop.inst = mesh
	if prop.solidR > 0 then
		local block = Instance.new("Part")
		block.Name = "Chan"
		block.Shape = Enum.PartType.Cylinder
		local h = if prop.kind == "Banyan" then 14 else 3.4
		block.Size = Vector3.new(h, prop.solidR * 2, prop.solidR * 2)
		block.CFrame = CFrame.new(prop.x, prop.y + h / 2, prop.z) * CFrame.Angles(0, 0, math.pi / 2)
		block.Transparency = 1
		block.Anchored = true
		block.CanQuery = false
		block.CanTouch = false
		block.CastShadow = false
		block.Parent = mesh
		prop.collider = block
	end
end

local function despawn(prop: Prop)
	if prop.inst then
		prop.inst:Destroy()
		prop.inst = nil
		prop.collider = nil
	end
end

-- Tre chen giữa camera và nhân vật (hoặc sát camera) thì mờ đi, để đứng sát vách vẫn thấy mình và quái
local tall: { Prop } = {} -- tre cao đang hiện cách mắt dưới 45 stud
local function clearView(dt: number)
	local camera = Workspace.CurrentCamera
	if not camera or #tall == 0 then
		return
	end
	local focus = camera.Focus.Position
	local ex, ez = eyePos.X, eyePos.Z
	local fx, fz = focus.X - ex, focus.Z - ez
	local len2 = math.max(fx * fx + fz * fz, 1e-3)
	for _, prop in tall do
		local mesh = prop.inst :: MeshPart?
		if mesh then
			local u = math.clamp(((prop.x - ex) * fx + (prop.z - ez) * fz) / len2, 0, 1)
			local dx, dz = prop.x - ex - fx * u, prop.z - ez - fz * u
			local hides = dx * dx + dz * dz < 49 * prop.s * prop.s and eyePos.Y < prop.y + 26 * prop.s
			local now, goal = mesh.LocalTransparencyModifier, if hides then 0.85 else 0
			if now ~= goal then
				local step = dt * 5
				mesh.LocalTransparencyModifier = now + math.clamp(goal - now, -step, step)
			end
		end
	end
end

-- Vật đang chờ dựng, xa trước gần sau (lấy từ cuối). Mỗi khung hình chỉ dựng trong hạn mức thời gian để bay nhanh không giật
local BUDGET = 0.003
local pending: { Prop } = {}
local function spawnPending()
	local started = os.clock()
	while #pending > 0 and os.clock() - started < BUDGET do
		spawn(table.remove(pending) :: Prop)
	end
end

-- Xét lại những vật nào cần hiện quanh người xem
local function refresh()
	table.clear(tall)
	table.clear(pending)
	local view = options.view
	local ex, ez = eyePos.X, eyePos.Z
	for _, prop in props do
		local spec = prop.spec
		local want = false
		if not (spec.decor and not options.decor) and not (prop.kind == "Flower" and blessAmount <= 0) then
			local range = spec.range * view
			local dx, dz = prop.x - ex, prop.z - ez
			local d2 = dx * dx + dz * dz
			local limit = if prop.inst then range * 1.12 else range
			want = d2 < limit * limit
		end
		if want and not prop.inst then
			table.insert(pending, prop)
		elseif not want and prop.inst then
			despawn(prop)
		end
		if prop.inst and (prop.kind == "Wall" or prop.kind == "Old") and (prop.x - ex) ^ 2 + (prop.z - ez) ^ 2 < 45 * 45 then
			table.insert(tall, prop)
		end
	end
	table.sort(pending, function(a: Prop, b: Prop)
		return (a.x - ex) ^ 2 + (a.z - ez) ^ 2 > (b.x - ex) ^ 2 + (b.z - ez) ^ 2
	end)
end

-- ===== Cổng, biển, sân Mộc Tinh =====
local function groundCF(x: number, z: number, yaw: number): CFrame
	return CFrame.new(x, BambooLayout.groundAt(x, z), z) * CFrame.Angles(0, yaw, 0)
end

local function addSign(parent: Instance, sign: { area: string, x: number, z: number, yaw: number })
	local mesh = stamp("BamSign", groundCF(sign.x, sign.z, sign.yaw), 1)
	if not mesh then
		return
	end
	mesh.Name = "Bien_" .. sign.area
	mesh.Parent = parent
	local area: any = nil
	for _, a in BambooLayout.Areas do
		if a.id == sign.area then
			area = a
		end
	end
	-- chữ nằm phẳng trên mặt bảng gỗ (mặt trước -Z của mesh)
	local board = Instance.new("Part")
	board.Name = "MatBang"
	board.Size = Vector3.new(4.6, 2.1, 0.05)
	board.CFrame = groundCF(sign.x, sign.z, sign.yaw) * CFrame.new(0, 4.4, -0.42)
	board.Transparency = 1
	board.Anchored = true
	board.CanCollide = false
	board.CanQuery = false
	board.CanTouch = false
	board.CastShadow = false
	board.Parent = mesh
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Chu"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.MaxDistance = 90
	gui.LightInfluence = 0
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Name = "Noi"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.Nunito
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 246, 214)
	label.TextStrokeTransparency = 0.2
	label.TextStrokeColor3 = Color3.fromRGB(62, 38, 24)
	label.Text = if language() == "en" then `{area.en}\nLv {area.levelMin}-{area.levelMax}` else `{area.vi}\nCấp {area.levelMin}-{area.levelMax}`
	label.Parent = gui
end

local function buildArena(parent: Instance)
	local arena = BambooLayout.Arena
	local ent = BambooLayout.ArenaEntrance
	local floorY = arena.y
	-- bậc đá cổ: lối vào ở phía -Z của mesh, xoay cho -Z hướng ra cổng
	local entranceYaw = math.atan2(-ent.dx, -ent.dz)
	local ring = stamp("BamRing", CFrame.new(arena.x, floorY, arena.z) * CFrame.Angles(0, entranceYaw, 0), 1)
	if ring then
		ring.Name = "BacDa"
		ring.CastShadow = true
		ring.Parent = parent
	end
	-- viền rễ khổng lồ, chừa lối vào
	local n = 16
	for i = 1, n do
		local a = i / n * math.pi * 2 + 0.1
		local dirx, dirz = math.sin(a), math.cos(a)
		if dirx * ent.dx + dirz * ent.dz < 0.93 then
			local r = arena.radius + 15
			local x, z = arena.x + dirx * r, arena.z + dirz * r
			local root = stamp("BamRoot", groundCF(x, z, a + math.pi / 2), 1.1 + 0.3 * ((i * 7) % 3) / 2)
			if root then
				root.Name = "ReKhongLo"
				root.CastShadow = true
				root.Parent = parent
			end
		end
	end
	-- cổng vào có mặt gỗ
	local gate = stamp("BamArenaGate", CFrame.new(ent.x, BambooLayout.groundAt(ent.x, ent.z), ent.z) * CFrame.Angles(0, entranceYaw, 0), 1)
	if gate then
		gate.Name = "CongMatGo"
		gate.CastShadow = true
		gate.Parent = parent
	end
	-- gốc cây lớn giữa sân khi Mộc Tinh ngủ
	local trunk = stamp("BamStump", CFrame.new(arena.x, floorY - 0.2, arena.z), 1)
	if trunk then
		trunk.Name = "GocCoThu"
		trunk.CastShadow = true
		trunk.Parent = parent
		stump = trunk
		local block = Instance.new("Part")
		block.Name = "ChanGoc"
		block.Shape = Enum.PartType.Cylinder
		block.Size = Vector3.new(12, 12, 12)
		block.CFrame = CFrame.new(arena.x, floorY + 6, arena.z) * CFrame.Angles(0, 0, math.pi / 2)
		block.Transparency = 1
		block.Anchored = true
		block.CanQuery = false
		block.CanTouch = false
		block.Parent = parent
		stumpBlock = block
	end
	-- bốn dấu gốc tre ma
	for i, p in BambooLayout.Stumps do
		local mark = Instance.new("Part")
		mark.Name = "DauGoc" .. i
		mark.Shape = Enum.PartType.Cylinder
		mark.Size = Vector3.new(0.2, 8, 8)
		mark.CFrame = CFrame.new(p.x, p.y + 0.15, p.z) * CFrame.Angles(0, 0, math.pi / 2)
		mark.Material = Enum.Material.Neon
		mark.Color = glowColor(PURPLE)
		mark.Transparency = 0.6
		mark.Anchored = true
		mark.CanCollide = false
		mark.CanQuery = false
		mark.CanTouch = false
		mark.CastShadow = false
		mark.Parent = parent
		CollectionService:AddTag(mark, "DBBDecor")
		local thorn = stamp("BamThorn", CFrame.new(p.x, p.y - 0.2, p.z) * CFrame.Angles(0, i, 0), 0.45)
		if thorn then
			thorn.Parent = parent
			CollectionService:AddTag(thorn, "DBBDecor")
		end
	end
	-- cột sáng gọi boss: nhìn thấy từ mọi vùng
	local core = Instance.new("Part")
	core.Name = "CotSang"
	core.Shape = Enum.PartType.Cylinder
	core.Size = Vector3.new(520, 7, 7)
	core.CFrame = CFrame.new(arena.x, floorY + 260, arena.z) * CFrame.Angles(0, 0, math.pi / 2)
	core.Material = Enum.Material.Neon
	core.Color = glowColor(Color3.fromRGB(190, 255, 170))
	core.Transparency = 1
	core.Anchored = true
	core.CanCollide = false
	core.CanQuery = false
	core.CanTouch = false
	core.CastShadow = false
	core.Parent = parent
	local halo = core:Clone()
	halo.Name = "VangSang"
	halo.Size = Vector3.new(520, 22, 22)
	halo.Color = glowColor(Color3.fromRGB(255, 232, 150))
	halo.Parent = parent
	local sparks = Instance.new("ParticleEmitter")
	sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparks.Color = ColorSequence.new(Color3.fromRGB(230, 255, 190))
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 0) })
	sparks.Lifetime = NumberRange.new(3, 4.5)
	sparks.Rate = 0
	sparks.Speed = NumberRange.new(14, 26)
	sparks.EmissionDirection = Enum.NormalId.Right -- trục dài của hình trụ
	sparks.SpreadAngle = Vector2.new(8, 8)
	sparks.Shape = Enum.ParticleEmitterShape.Cylinder
	sparks.Parent = core
	beam = { core = core, halo = halo, light = sparks }
end

local function buildGates(parent: Instance)
	local tints = { BiaRung = Color3.fromRGB(150, 255, 160), SuoiDomDom = Color3.fromRGB(120, 240, 255), RungSau = Color3.fromRGB(200, 150, 255), SanMocTinh = Color3.fromRGB(255, 226, 150) }
	local stands = table.clone(BambooLayout.Doors)
	-- cổng rút lui trong sân, đối diện lối vào
	local arena, ent = BambooLayout.Arena, BambooLayout.ArenaEntrance
	table.insert(stands, { area = "SanMocTinh", x = arena.x - ent.dx * 56, z = arena.z - ent.dz * 56, yaw = math.atan2(-ent.dx, -ent.dz) })
	for _, d in stands do
		for _, a in BambooLayout.Areas do
			if a.id == d.area then
				BamGate.new(d.area, groundCF(d.x, d.z, d.yaw) * CFrame.new(0, -0.2, 0), parent, { tint = tints[d.area], label = { vi = a.vi, en = a.en } })
			end
		end
	end
end

-- Đom đóm và sương: một cụm hạt đi theo người xem, đổi nhịp theo khu
local function buildAmbient(parent: Instance)
	local anchor = Instance.new("Part")
	anchor.Name = "HatQuanh"
	anchor.Size = Vector3.new(90, 14, 90)
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Parent = parent
	local function emitter(texture: string, color: Color3, size: NumberSequence, life: NumberRange, speed: NumberRange, emission: number, trans: NumberSequence): ParticleEmitter
		local e = Instance.new("ParticleEmitter")
		e.Texture = texture
		e.Color = ColorSequence.new(color)
		e.LightEmission = emission
		e.Size = size
		e.Transparency = trans
		e.Lifetime = life
		e.Speed = speed
		e.SpreadAngle = Vector2.new(180, 180)
		e.Shape = Enum.ParticleEmitterShape.Box
		e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		e.Rate = 0
		e.Parent = anchor
		return e
	end
	local fade = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.1), NumberSequenceKeypoint.new(0.8, 0.1), NumberSequenceKeypoint.new(1, 1) })
	local flies = emitter("rbxasset://textures/particles/sparkles_main.dds", Color3.fromRGB(226, 255, 120), NumberSequence.new(0.55), NumberRange.new(3, 5), NumberRange.new(0.4, 1.2), 1, fade)
	local motes = emitter("rbxasset://textures/particles/sparkles_main.dds", Color3.fromRGB(200, 140, 255), NumberSequence.new(0.4), NumberRange.new(4, 6), NumberRange.new(0.3, 0.9), 1, fade)
	local mist = emitter("rbxasset://textures/particles/smoke_main.dds", Color3.fromRGB(214, 206, 238), NumberSequence.new({ NumberSequenceKeypoint.new(0, 8), NumberSequenceKeypoint.new(1, 15) }), NumberRange.new(7, 10), NumberRange.new(0.4, 1), 0, NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.6), NumberSequenceKeypoint.new(0.7, 0.6), NumberSequenceKeypoint.new(1, 1) }))
	-- sương nằm riêng một tấm mỏng sát đất, đủ mờ để vẫn thấy rõ quái
	local low = anchor:Clone()
	low:ClearAllChildren()
	low.Name = "SuongDat"
	low.Size = Vector3.new(110, 2, 110)
	low.Parent = parent
	mist.LightInfluence = 0.4
	mist.Parent = low
	ambient = { anchor = anchor, low = low, flies = flies, mist = mist, motes = motes }
end

local function particleScale(): number
	local level = options.level
	return if level == "Potato" then 0 elseif level == "Light" then 0.4 elseif level == "Medium" then 0.7 else 1
end

-- Nhịp hạt theo khu người xem đang đứng (mỗi giây trên 90 x 90 stud)
local function updateAmbient(ground: number)
	local a = ambient
	if not a then
		return
	end
	local k = particleScale()
	local boost = 1 + blessAmount * 1.6
	local area = currentArea
	a.flies.Rate = if area == "SuoiDomDom" then 40 * k * boost elseif area == "BiaRung" then 5 * k * boost elseif area == "RungSau" then 7 * k * boost elseif area == "SanMocTinh" then 5 * k else 0
	a.flies.Color = ColorSequence.new(if blessAmount > 0.5 then Color3.fromRGB(255, 230, 130) else Color3.fromRGB(214, 255, 120))
	a.motes.Rate = if area == "RungSau" or area == "SanMocTinh" then 10 * k else 0
	a.mist.Rate = if area == "RungSau" then 8 * k elseif area == "SanMocTinh" then 2 * k else 0
	a.anchor.CFrame = CFrame.new(eyePos.X, ground + (if area == "RungSau" then 7 else 6), eyePos.Z)
	a.low.CFrame = CFrame.new(eyePos.X, ground + 1, eyePos.Z)
end

-- ===== Giao diện module =====
function BambooDress.setQuality(opts: { decor: boolean?, view: number?, outlines: boolean?, level: string? })
	if opts.decor ~= nil then
		options.decor = opts.decor
	end
	if opts.view then
		options.view = math.clamp(opts.view, 0.2, 1.5)
	end
	if opts.outlines ~= nil then
		options.outlines = opts.outlines
	end
	if opts.level then
		options.level = opts.level
	end
	lastRefresh = -1
end

local function fadeBeam(on: boolean)
	local b = beam
	if not b then
		return
	end
	local info = TweenInfo.new(1, Enum.EasingStyle.Quad)
	TweenService:Create(b.core, info, { Transparency = if on then 0.25 else 1 }):Play()
	TweenService:Create(b.halo, info, { Transparency = if on then 0.8 else 1 }):Play()
	b.light.Rate = if on then 30 * math.max(particleScale(), 0.4) else 0
end

-- Cột sáng gọi boss: bật khi báo "Sắp xuất hiện", tắt khi boss bị hạ hoặc biến mất
function BambooDress.setBossBeam(on: boolean)
	beamOn = on
	fadeBeam(on)
end

-- Boss đang đứng giữa sân: gốc cây ngủ biến mất, chân cột sáng nâng lên trên đầu boss để không phủ màu lên nó
function BambooDress.setBossAlive(on: boolean)
	bossAlive = on
	if beam then
		local arena = BambooLayout.Arena
		local cf = CFrame.new(arena.x, arena.y + 260 + (if on then 48 else 0), arena.z) * CFrame.Angles(0, 0, math.pi / 2)
		beam.core.CFrame = cf
		beam.halo.CFrame = cf
	end
	if stump then
		TweenService:Create(stump, TweenInfo.new(0.6), { Transparency = if on then 1 else 0 }):Play()
	end
	if stumpBlock then
		stumpBlock.CanCollide = not on
	end
end

-- Vùng được thanh tẩy: nắng vàng, hoa nở, thêm đom đóm; chuyển trong 3 giây
function BambooDress.setBlessed(on: boolean)
	blessed = on
	lastRefresh = -1
end

-- Vừa dịch chuyển tới cổng thì xoay camera nhìn theo hướng cổng (vào khu), không để người chơi quay lưng lại rừng
local lastFocus = Vector3.zero
local function turnOnArrival()
	local camera = Workspace.CurrentCamera
	local character = Players.LocalPlayer.Character
	local root = character and character.PrimaryPart
	if not camera or not root then
		return
	end
	local at = root.Position
	if (at - lastFocus).Magnitude > 40 then
		for _, g in BambooLayout.Gates do
			if (at.X - g.x) ^ 2 + (at.Z - g.z) ^ 2 < 36 and math.abs(at.Y - g.y) < 8 then
				camera.CFrame = CFrame.lookAt(at - Vector3.new(math.sin(g.yaw), -0.25, math.cos(g.yaw)) * 12, at)
			end
		end
	end
	lastFocus = at
end

-- Nghe server: boss sắp ra thì bật cột sáng, boss đứng giữa sân thì ẩn gốc cây, hạ xong thì vùng sáng tới untilAt
local blessedUntil = 0
local function listen()
	Remotes.get("BossEvent").OnClientEvent:Connect(function(event: any)
		local over = event.kind == "Down" or event.kind == "Reset"
		BambooDress.setBossBeam(not over)
		BambooDress.setBossAlive(not over and event.kind ~= "Soon")
	end)
	Remotes.get("ZoneBless").OnClientEvent:Connect(function(bless: any)
		blessedUntil = math.max(blessedUntil, bless.untilAt)
		BambooDress.setBlessed(true)
	end)
end

function BambooDress.build(level: string?)
	if built then
		return
	end
	built = true
	if level then
		options.level = level
	end
	local root = Instance.new("Folder")
	root.Name = "DBBBamboo"
	root.Parent = Workspace
	folder = root
	local fixed = Instance.new("Folder")
	fixed.Name = "CoDinh"
	fixed.Parent = root
	-- cây cối: mỗi vật một dòng, chưa dựng hình
	for _, p in BambooLayout.props() do
		local prop = makeProp(p)
		if prop then
			table.insert(props, prop)
			if p.kind == "TotemWarm" or p.kind == "TotemPurple" then
				prop.s = 1.1
			end
		end
	end
	-- dựng sẵn mesh gốc, mỗi khung một cái, để vòng lặp khung hình chỉ còn nhân bản
	original("WorldLanternA")
	for _, spec in SPECS do
		original(spec.mesh)
		task.wait()
	end
	ready = true
	for _, sign in BambooLayout.Signs do
		addSign(fixed, sign)
		task.wait()
	end
	buildArena(fixed)
	task.wait()
	buildGates(fixed)
	buildAmbient(root)
	-- mốc phát sáng trên đỉnh hai tháp đèn
	for _, p in props do
		if p.kind == "TotemWarm" or p.kind == "TotemPurple" then
			local orb = Instance.new("Part")
			orb.Name = "DenMoc"
			orb.Shape = Enum.PartType.Ball
			orb.Size = Vector3.one * 4.6
			orb.Position = Vector3.new(p.x, p.y + 29.5 * p.s, p.z)
			orb.Material = Enum.Material.Neon
			orb.Color = glowColor(if p.kind == "TotemWarm" then Color3.fromRGB(255, 196, 90) else PURPLE)
			orb.Anchored = true
			orb.CanCollide = false
			orb.CanQuery = false
			orb.CanTouch = false
			orb.CastShadow = false
			orb.Parent = fixed
			local light = Instance.new("PointLight")
			light.Range = 36
			light.Brightness = 1.4
			light.Color = orb.Color
			light.Parent = orb
		end
	end
	local effect = Instance.new("ColorCorrectionEffect")
	effect.Name = "DBBBlessed"
	effect.Enabled = false
	effect.Parent = Lighting
	tint = effect
	lastRefresh = -1
	-- tin về boss có thể tới trước khi dựng xong
	BambooDress.setBossBeam(beamOn)
	BambooDress.setBossAlive(bossAlive)
end

function BambooDress.step(dt: number, eye: Vector3)
	if not ready then
		return
	end
	clock += dt
	eyePos = eye
	clearView(dt)
	turnOnArrival()
	if blessedUntil > 0 and Workspace:GetServerTimeNow() > blessedUntil then
		blessedUntil = 0
		BambooDress.setBlessed(false)
	end
	-- hoa nở: dâng dần theo 3 giây, vật Flower hạ xuống đất khi tắt
	local target = if blessed then 1 else 0
	if blessAmount ~= target then
		local step = dt / 3
		blessAmount = if target > blessAmount then math.min(target, blessAmount + step) else math.max(target, blessAmount - step)
		for _, p in props do
			local inst = p.inst :: MeshPart?
			if inst and p.kind == "Flower" then
				inst:PivotTo(CFrame.new(p.x, p.y + (blessAmount - 1) * 3.2, p.z) * CFrame.Angles(0, p.yaw, 0))
			end
		end
		if tint then
			local k = blessAmount * (if currentArea then 1 else 0)
			tint.TintColor = Color3.new(1, 1 - 0.05 * k, 1 - 0.22 * k)
			tint.Saturation = 0.18 * k
			tint.Brightness = 0.05 * k
			tint.Enabled = blessAmount > 0
		end
		lastRefresh = -1
	end
	if clock - lastRefresh >= 0.25 or lastRefresh < 0 then
		lastRefresh = clock
		local camera = Workspace.CurrentCamera
		local area = if camera then BambooLayout.areaAt(camera.Focus.X, camera.Focus.Z) else nil -- khu của nhân vật, không phải của camera
		if area ~= currentArea then
			currentArea = area
			if tint then
				local k = blessAmount * (if area then 1 else 0)
				tint.TintColor = Color3.new(1, 1 - 0.05 * k, 1 - 0.22 * k)
				tint.Saturation = 0.18 * k
				tint.Brightness = 0.05 * k
				tint.Enabled = k > 0
			end
		end
		refresh()
		updateAmbient(BambooLayout.groundAt(eye.X, eye.Z))
	end
	spawnPending()
end

listen()

return BambooDress
