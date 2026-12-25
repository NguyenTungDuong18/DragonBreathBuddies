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
local ImageIds: { [string]: string } = require(script.Parent.Parent.ImageIds)
local BamGate = require(script.Parent.BamGate)
local LeafSkin = require(script.Parent.LeafSkin)
local LightRig = require(script.Parent.LightRig)

local BambooDress = {}

type Tints = { [string]: Color3 }
type Spec = {
	mesh: string,
	far: string?, -- bản ít cạnh, dùng khi xa hơn NEAR stud
	leaf: string?, -- mesh thẻ lá đi kèm, cùng gốc
	skin: string?, -- ảnh khoác lên mesh (LeafSkin)
	material: Enum.Material?,
	range: number, -- xa hơn thì ẩn
	decor: boolean?, -- chi tiết nhỏ: chế độ Máy yếu bỏ
	tints: Tints?, -- màu theo khu
	fades: boolean?, -- chen giữa camera và người thì mờ đi
	low: boolean?, -- lá mọc sát đất: lá cũng phải mờ
}
local NEAR = 66 -- co theo tầm nhìn của mức đồ họa
local WHITE = Color3.new(1, 1, 1)
local BARK: Tints = { BiaRung = Color3.fromRGB(206, 222, 170), SuoiDomDom = Color3.fromRGB(176, 214, 170), RungSau = Color3.fromRGB(150, 180, 150) }
local LEAF: Tints = { BiaRung = Color3.fromRGB(255, 255, 220), SuoiDomDom = Color3.fromRGB(204, 242, 222), RungSau = Color3.fromRGB(172, 208, 192) }
local DEAD: Tints = { BiaRung = Color3.fromRGB(230, 220, 180), SuoiDomDom = Color3.fromRGB(214, 214, 184), RungSau = Color3.fromRGB(190, 188, 168) }
local ROCK = Enum.Material.Slate
local SPECS: { [string]: Spec } = {
	Wall = { mesh = "BamWall", far = "BamWallFar", leaf = "BamWallLeaf", skin = "BambooBark", range = 300, tints = BARK, fades = true, low = true },
	Tall = { mesh = "BamGiantB", far = "BamGiantBFar", leaf = "BamGiantBLeaf", skin = "BambooBark", range = 340, tints = BARK, fades = true },
	Old = { mesh = "BamGiantA", far = "BamGiantAFar", leaf = "BamGiantALeaf", skin = "BambooBark", range = 360, tints = BARK, fades = true },
	Broken = { mesh = "BamBroken", skin = "BambooBark", range = 220, tints = DEAD, fades = true },
	Bush = { mesh = "BamBush", leaf = "BamBushLeaf", skin = "BambooBark", range = 150, decor = true, tints = BARK, fades = true, low = true },
	Fern = { mesh = "BamFern", skin = "BambooLeaf", range = 110, decor = true, tints = LEAF },
	Grass = { mesh = "BamGrass", skin = "BambooLeaf", range = 90, decor = true, tints = LEAF },
	Litter = { mesh = "BamLitter", skin = "BambooLeaf", range = 80, decor = true },
	RootLow = { mesh = "BamRootLow", material = ROCK, range = 130, decor = true },
	Boulder = { mesh = "BamBoulder", material = ROCK, range = 300, fades = true },
	Shoot = { mesh = "BamShoot", range = 130, decor = true },
	Rock = { mesh = "BamRock", material = ROCK, range = 230, tints = { BiaRung = WHITE, SuoiDomDom = Color3.fromRGB(214, 232, 240), RungSau = Color3.fromRGB(190, 206, 204) } },
	Thorn = { mesh = "BamThorn", leaf = "BamThornGlow", material = ROCK, range = 190, decor = true },
	Lamp = { mesh = "BamLamp", range = 190 },
	Fence = { mesh = "BamFence", range = 200 },
	Banyan = { mesh = "WorldBanyan", range = 520 },
	TotemWarm = { mesh = "BamTotem", range = 900 },
	TotemPurple = { mesh = "BamTotem", range = 900 },
	Flower = { mesh = "BamFlower", range = 110, decor = true },
}
local PETALS = { Color3.fromRGB(255, 150, 190), Color3.fromRGB(255, 232, 120), Color3.fromRGB(255, 255, 255), Color3.fromRGB(196, 150, 255), Color3.fromRGB(255, 160, 90) }
local PURPLE = Color3.fromRGB(176, 110, 255)
local LANTERNS = { Color3.fromRGB(255, 190, 70), Color3.fromRGB(255, 132, 100), Color3.fromRGB(255, 226, 150) }

type Prop = { spec: Spec, kind: string, area: string, x: number, y: number, z: number, yaw: number, s: number, solidR: number, tint: Color3?, inst: Instance?, leaf: MeshPart?, far: boolean, wantFar: boolean }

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
local ambient: { anchor: Part, low: Part, flies: ParticleEmitter, mist: ParticleEmitter, motes: ParticleEmitter, dust: ParticleEmitter, leaves: ParticleEmitter? }? = nil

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

-- Mesh gốc đã khoác ảnh hoặc vật liệu, mỗi màu một bản để lúc rải chỉ còn nhân bản. Thẻ lá không có ảnh thì trả về nil.
local dressed: { [string]: MeshPart | false } = {}
local function outfit(name: string, skin: string?, material: Enum.Material?, tint: Color3?): MeshPart?
	if not skin and not material then
		return original(name)
	end
	local key = `{name}|{tint}`
	if dressed[key] == nil then
		local base = original(name)
		local copy: MeshPart? = if base then base:Clone() else nil
		if copy and material then
			copy.Material = material
			copy.Color = tint or WHITE
		elseif copy and skin and not LeafSkin.put(copy, skin, tint) then
			if skin == "BambooLeaf" then
				copy = nil
			else
				copy.Color = tint or WHITE
			end
		end
		dressed[key] = copy or false
	end
	return dressed[key] or nil
end

-- Bản sao đặt tại cf; scale chỉ nhân đều (đổi Size một lần, không đổi theo khung hình)
local function place(base: MeshPart?, cf: CFrame, scale: number): MeshPart?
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
local function stamp(name: string, cf: CFrame, scale: number): MeshPart?
	return place(original(name), cf, scale)
end

-- Trụ chặn đường vô hình
local function pillar(parent: Instance, x: number, y: number, z: number, radius: number, height: number)
	local block = Instance.new("Part")
	block.Name = "Chan"
	block.Shape = Enum.PartType.Cylinder
	block.Size = Vector3.new(height, radius * 2, radius * 2)
	block.CFrame = CFrame.new(x, y + height / 2, z) * CFrame.Angles(0, 0, math.pi / 2)
	block.Transparency = 1
	block.Anchored = true
	block.CanQuery = false
	block.CanTouch = false
	block.CastShadow = false
	block.Parent = parent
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
		leaf = nil,
		far = false,
		wantFar = false,
	}
end

-- Bản xa thì phải lại gần thêm 8 stud mới đổi về bản gần, để đứng ngay ranh giới không đổi qua đổi lại
local slack = 8
local function isFar(prop: Prop, distance: number): boolean
	return prop.spec.far ~= nil and distance > (if prop.far then NEAR - slack else NEAR) * options.view
end

local function spawn(prop: Prop)
	local spec = prop.spec
	local dropY = if prop.kind == "Flower" then (blessAmount - 1) * 3.2 else 0
	local cf = CFrame.new(prop.x, prop.y + dropY, prop.z) * CFrame.Angles(0, prop.yaw, 0)
	local far = prop.wantFar
	local mesh = place(outfit(if far then spec.far :: string else spec.mesh, spec.skin, spec.material, prop.tint), cf, prop.s)
	if not mesh then
		return
	end
	mesh.Name = prop.kind
	if prop.kind == "Flower" and prop.tint then
		mesh.Color = prop.tint
	end
	mesh.CastShadow = not spec.decor and not far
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
	-- thân cây chỉ chặn đường khi ở gần
	if prop.solidR > 0 and not far then
		pillar(mesh, prop.x, prop.y, prop.z, prop.solidR, if spec.far or prop.kind == "Banyan" then 14 else 3.4 * prop.s)
	end
	mesh.Parent = folder
	if prop.inst then -- đổi giữa bản gần và bản xa: hiện bản mới rồi mới gỡ bản cũ
		prop.inst:Destroy()
	end
	prop.inst, prop.far = mesh, far
	if spec.leaf and not prop.leaf then
		local glow = prop.kind == "Thorn"
		local leaf = place(if glow then original(spec.leaf) else outfit(spec.leaf, "BambooLeaf", nil, LEAF[prop.area] or LEAF.BiaRung), cf, prop.s)
		if leaf then
			leaf.Name = "La"
			if glow then
				leaf.Material = Enum.Material.Neon
				leaf.Color = glowColor(WHITE)
			end
			-- chỉ một phần tư vòm lá đổ bóng: nắng vẫn lọt xuống thành vệt
			leaf.CastShadow = not spec.decor and math.floor(prop.x * 7 + prop.z * 13) % 4 == 0
			leaf.Parent = folder
			prop.leaf = leaf
		end
	end
end

local function despawn(prop: Prop)
	if prop.inst then
		prop.inst:Destroy()
		prop.inst = nil
	end
	if prop.leaf then
		prop.leaf:Destroy()
		prop.leaf = nil
	end
	prop.far = false
end

-- Tre chen giữa camera và nhân vật (hoặc sát camera) thì mờ đi, để đứng sát vách vẫn thấy mình và quái
local tall: { Prop } = {} -- tre cao đang hiện cách mắt dưới 45 stud
local function fade(mesh: MeshPart, goal: number, step: number)
	local now = mesh.LocalTransparencyModifier
	if now ~= goal then
		mesh.LocalTransparencyModifier = now + math.clamp(goal - now, -step, step)
	end
end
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
			local d2 = dx * dx + dz * dz
			local body = prop.solidR + 3
			fade(mesh, if d2 < body * body then 0.85 else 0, dt * 5)
			if prop.leaf and prop.spec.low then
				local reach = 10 * prop.s
				fade(prop.leaf, if d2 < reach * reach then 0.85 else 0, dt * 5)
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
		prop.wantFar = isFar(prop, math.sqrt((prop.x - ex) ^ 2 + (prop.z - ez) ^ 2))
		if want and (not prop.inst or prop.wantFar ~= prop.far) then
			table.insert(pending, prop)
		elseif not want and prop.inst then
			despawn(prop)
		end
		if prop.inst and prop.spec.fades and (prop.x - ex) ^ 2 + (prop.z - ez) ^ 2 < 45 * 45 then
			table.insert(tall, prop)
		end
	end
	slack = 8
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

-- Đồ đá, gỗ, rễ của sân boss và các cảnh lớn: nhuốm vân đá
local function rock(parent: Instance, name: string, mesh: string, cf: CFrame, scale: number): MeshPart?
	local made = place(outfit(mesh, nil, ROCK, nil), cf, scale)
	if made then
		made.Name = name
		made.CastShadow = true
		made.Parent = parent
	end
	return made
end

-- Cảnh nhớ đời của từng khu (BambooLayout.Landmarks): cổng tre khổng lồ, nghê đá, miếu cổ, vách thác, thân cổ thụ quanh sân, thân tre bắc suối
local function buildLandmarks(parent: Instance)
	for _, m in BambooLayout.Landmarks do
		local cf = groundCF(m.x, m.z, m.yaw) * CFrame.new(0, -0.3, 0)
		if m.leaf or m.mesh == "BamLog" then
			local bark = place(outfit(m.mesh, "BambooBark", nil, BARK.BiaRung), cf, m.s)
			if bark then
				bark.Name = m.mesh
				bark.CastShadow = true
				bark.Parent = parent
			end
			local leaf = if m.leaf then place(outfit(m.leaf, "BambooLeaf", nil, LEAF.BiaRung), cf, m.s) else nil
			if leaf then
				leaf.Parent = parent
			end
		else
			rock(parent, m.mesh, m.mesh, cf, m.s)
		end
		for _, k in m.solids do
			local at = (cf * CFrame.new(k[1], 0, k[2])).Position
			pillar(parent, at.X, at.Y - 1, at.Z, k[3] * 0.85, 26)
		end
		if m.mesh == "BamLog" then -- đi được trên lưng thân tre
			local walk = Instance.new("Part")
			walk.Name = "ThanCau"
			walk.Shape = Enum.PartType.Cylinder
			walk.Size = Vector3.new(44, 3.8, 3.8)
			walk.CFrame = cf * CFrame.new(0, 2.3, 0.5)
			walk.Transparency = 1
			walk.Anchored = true
			walk.CanQuery = false
			walk.CanTouch = false
			walk.CastShadow = false
			walk.Parent = parent
		end
		task.wait()
	end
end

local function buildArena(parent: Instance)
	local arena = BambooLayout.Arena
	local ent = BambooLayout.ArenaEntrance
	local floorY = arena.y
	-- bậc đá cổ: lối vào ở phía -Z của mesh, xoay cho -Z hướng ra cổng
	local entranceYaw = math.atan2(-ent.dx, -ent.dz)
	rock(parent, "BacDa", "BamRing", CFrame.new(arena.x, floorY, arena.z) * CFrame.Angles(0, entranceYaw, 0), 1)
	-- hai vòng rễ khổng lồ, chừa lối vào: vòng trong thấp sát bậc đá, vòng ngoài cao 18-24 stud thành khán đài gỗ
	for _, row in { { 15, 16, 1.15, 0.93 }, { 27, 13, 2.3, 0.9 } } do
		for i = 1, row[2] do
			local a = i / row[2] * math.pi * 2 + 0.1
			local dirx, dirz = math.sin(a), math.cos(a)
			if dirx * ent.dx + dirz * ent.dz < row[4] then
				local r = arena.radius + row[1]
				rock(parent, "ReKhongLo", "BamRoot", groundCF(arena.x + dirx * r, arena.z + dirz * r, a) * CFrame.new(0, -0.5, 0), row[3] * (1 + 0.18 * ((i * 7) % 3)))
			end
		end
	end
	-- cổng vào có mặt gỗ
	rock(parent, "CongMatGo", "BamArenaGate", groundCF(ent.x, ent.z, entranceYaw), 1)
	-- gốc cây lớn giữa sân khi Mộc Tinh ngủ, mặt nhìn ra cổng
	stump = rock(parent, "GocCoThu", "BamStump", CFrame.new(arena.x, floorY - 0.2, arena.z) * CFrame.Angles(0, entranceYaw, 0), 1.4)
	if stump then
		local block = Instance.new("Part")
		block.Name = "ChanGoc"
		block.Shape = Enum.PartType.Cylinder
		block.Size = Vector3.new(16, 16, 16)
		block.CFrame = CFrame.new(arena.x, floorY + 8, arena.z) * CFrame.Angles(0, 0, math.pi / 2)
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
		local thorn = place(outfit("BamThorn", nil, ROCK, nil), CFrame.new(p.x, p.y - 0.2, p.z) * CFrame.Angles(0, i, 0), 0.4)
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

-- Vệt nắng xuyên vòm lá: mỗi trảng ba dải, nằm đúng hướng mặt trời. Mỗi dải một Beam trên một neo cố định.
local shafts: { { beam: Beam, x: number, z: number } } = {}
local function buildShafts(parent: Instance)
	local ok, sun = pcall(function()
		return Lighting:GetSunDirection()
	end)
	local dir = if ok and typeof(sun) == "Vector3" and sun.Y > 0.2 then sun else Vector3.new(0.55, 0.65, 0.52)
	local anchor = Instance.new("Part")
	anchor.Name = "NeoNang"
	anchor.Size = Vector3.one
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Parent = parent
	local id = ImageIds.LightShaft or ""
	for _, c in BambooLayout.Clearings do
		local deep = c.area == "RungSau"
		for k = 1, 3 do
			local a = k * 2.1 + c.x
			local foot = Vector3.new(c.x + math.sin(a) * 13, c.y - 1, c.z + math.cos(a) * 13)
			local low, high = Instance.new("Attachment"), Instance.new("Attachment")
			low.Parent, high.Parent = anchor, anchor
			low.WorldPosition, high.WorldPosition = foot, foot + dir.Unit * 95
			local item = Instance.new("Beam")
			item.Name = "VetNang"
			item.Attachment0, item.Attachment1 = high, low
			item.FaceCamera = true
			item.Segments = 1
			item.Width0, item.Width1 = 11 + 4 * (k % 2), 15 + 6 * (k % 2)
			item.LightEmission = 1
			item.LightInfluence = 0
			item.Texture = if id == "" then "rbxasset://textures/particles/smoke_main.dds" elseif id:match("^%d+$") then "rbxassetid://" .. id else id
			item.TextureMode = Enum.TextureMode.Stretch
			item.TextureLength = 1
			item.Color = ColorSequence.new(if deep then Color3.fromRGB(150, 190, 196) else Color3.fromRGB(255, 236, 186))
			item.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, if deep then 0.86 else 0.78), NumberSequenceKeypoint.new(0.7, if deep then 0.9 else 0.84), NumberSequenceKeypoint.new(1, 1) })
			item.Enabled = false
			item.Parent = anchor
			table.insert(shafts, { beam = item, x = c.x, z = c.z })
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
	-- bụi sáng lơ lửng trong nắng
	local dust = emitter("rbxasset://textures/particles/sparkles_main.dds", Color3.fromRGB(255, 240, 204), NumberSequence.new(0.16), NumberRange.new(5, 8), NumberRange.new(0.2, 0.7), 0.7, fade)
	-- lá tre rơi xoay từ vòm xuống (chỉ khi đã có ảnh)
	local leaves: ParticleEmitter? = nil
	local id = ImageIds.LeafFall or ""
	if id ~= "" then
		local top = low:Clone()
		top:ClearAllChildren()
		top.Name = "LaRoi"
		top.Parent = parent
		local e = emitter(if id:match("^%d+$") then "rbxassetid://" .. id else id, WHITE, NumberSequence.new(1.1), NumberRange.new(9, 13), NumberRange.new(2.5, 4), 0, NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.1, 0), NumberSequenceKeypoint.new(0.92, 0), NumberSequenceKeypoint.new(1, 1) }))
		e.LightInfluence = 1
		e.EmissionDirection = Enum.NormalId.Bottom
		e.SpreadAngle = Vector2.new(35, 35)
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-90, 90)
		e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2
		e.FlipbookMode = Enum.ParticleFlipbookMode.Random
		e.FlipbookFramerate = NumberRange.new(0)
		e.FlipbookStartRandom = true
		e.Parent = top
		leaves = e
	end
	ambient = { anchor = anchor, low = low, flies = flies, mist = mist, motes = motes, dust = dust, leaves = leaves }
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
	a.dust.Rate = if area == "BiaRung" then 34 * k * boost elseif area then 12 * k * boost else 0
	if a.leaves then
		a.leaves.Rate = if area and area ~= "SanMocTinh" then 5 * k else 0;
		(a.leaves.Parent :: Part).CFrame = CFrame.new(eyePos.X, ground + 34, eyePos.Z)
	end
	for _, s in shafts do
		s.beam.Enabled = k >= 0.7 and area ~= nil and (s.x - eyePos.X) ^ 2 + (s.z - eyePos.Z) ^ 2 < 170 * 170
	end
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
	slack = 0 -- đổi mức đồ họa: xét lại bản gần, bản xa từ đầu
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
	LeafSkin.load("BambooBark")
	LeafSkin.load("BambooLeaf")
	for _, spec in SPECS do
		for _, name in { spec.mesh, spec.far or spec.mesh, spec.leaf or spec.mesh } do
			original(name)
			task.wait()
		end
	end
	ready = true
	for _, sign in BambooLayout.Signs do
		addSign(fixed, sign)
		task.wait()
	end
	buildArena(fixed)
	task.wait()
	buildLandmarks(fixed)
	buildShafts(fixed)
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
		LightRig.setBless(blessAmount)
		lastRefresh = -1
	end
	if clock - lastRefresh >= 0.25 or lastRefresh < 0 then
		lastRefresh = clock
		local camera = Workspace.CurrentCamera
		local area = if camera then BambooLayout.areaAt(camera.Focus.X, camera.Focus.Z) else nil -- khu của nhân vật, không phải của camera
		currentArea = area
		refresh()
		updateAmbient(BambooLayout.groundAt(eye.X, eye.Z))
	end
	spawnPending()
end

listen()

return BambooDress
