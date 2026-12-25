--!strict
-- MobView: phần nhìn của quái trên client. Server chỉ giữ số và vị trí (ReplicatedStorage.DBBMobs + remote MobMove),
-- ở đây dựng hình, nội suy chuyển động trễ 0,12 giây, thanh máu, và cắt bớt theo khoảng cách.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local OptionalModules = require(script.Parent.Parent.OptionalModules)
local Palette = require(script.Parent.Parent.Palette)
local ProfileStore = require(script.Parent.Parent.ProfileStore)
local MobTemp = require(script.Parent.MobTemp)
local Net = require(script.Parent.Net)
local Rules = require(script.Parent.Rules)

local MobView = {}

export type Info = {
	id: string,
	kind: string,
	level: number,
	hp: number,
	hpMax: number,
	state: string,
	element: string?,
	boss: boolean,
	alive: boolean,
	shown: boolean, -- đã dựng hình và trồi lên xong: chỉ con này mới được khóa, đoán trúng, hiện số
	position: Vector3, -- tâm thân (điểm ngắm)
	ground: Vector3, -- chân
	radius: number,
	height: number,
}

type Entry = {
	id: string,
	n: number,
	config: Configuration,
	info: Info,
	samples: { Rules.Sample },
	attrPos: Vector3,
	attrYaw: number,
	yaw: number,
	pitch: number,
	roll: number,
	speed: number,
	frozen: boolean,
	mob: any?,
	shownFrom: number, -- giờ hình trồi lên xong
	building: boolean,
	removed: boolean,
	lastPose: Vector3,
	sleep: number,
	stopUntil: number,
	flashes: { number },
	push: Vector3, -- độ lệch hình để khỏi dính nhau
	mine: number, -- sát thương mình đã gây
	shownAt: number, -- lần cuối thanh máu cần hiện
	barPart: Part?,
	fill: Frame?,
	mark: TextLabel?,
	bar: BillboardGui?,
	hitbox: CylinderHandleAdornment?, -- chỉ khi admin bật ShowHitboxes
}

-- Số mặc định theo loại; Balance/Mobs của LOI (nếu đã có) ghi đè
local DEFAULT_SIZE: { [string]: { number } } = {
	MangTinh = { 1.6, 3 },
	CuMoc = { 2.2, 4 },
	TreGay = { 2, 5 },
	TreTramDot = { 2.6, 6 },
	MocTinh = { 8, 16 },
	GocTreMa = { 1.8, 3 },
	ReTroi = { 2, 3 },
}
local FAR_NONE = 180 -- xa hơn: không dựng
local FAR_BOSS = 600 -- Mộc Tinh to như ngọn đồi: thấy từ xa, luôn cập nhật mượt và không tính vào số mô hình tối đa
local FAR_SLOW = 60 -- xa hơn: cập nhật thưa (mỗi 3 khung)
local CAP = { High = 28, Medium = 20, Light = 12 } :: { [string]: number }
local RISE = 0.9 -- giây hình trồi lên từ đất (MobAnimator)
local POOL_MAX = 2 -- mỗi loại, mỗi biến thể giữ lại tối đa chừng này mô hình rảnh
local THRESHOLD = 0.03 -- đủ ngưỡng nhận thưởng khi gây từ 3% máu tối đa

local entries: { [string]: Entry } = {}
local byN: { [number]: Entry } = {}
local infos: { Info } = {}
local folder: Folder -- chỗ để mô hình quái
local barFolder: Folder
local animators: { [string]: any } = {}
local pool: { [string]: { any } } = {}
local visuals, building = 0, 0
local targetId: string? = nil
local sizes: any = nil
local groundAt: ((number, number) -> number)? = nil
local codec: any = nil
local blobs: { Rules.Blob } = {} -- quái, người và rồng quanh mình trong khung này, để tách hình
local bossProps: any = nil -- rễ chạy và vòng gai của Mộc Tinh
local APPEAR_QUICK = 1 -- giây, cảnh boss trồi lên khi đã xem
local onImpact: ((Vector3, number) -> ())? = nil -- boss dậm chân, đập đất: Feedback rung camera theo khoảng cách

local function sizeOf(kind: string): (number, number)
	local data: any = sizes and (sizes.Kinds or sizes)
	local row = data and data[kind]
	if type(row) == "table" and type(row.radius) == "number" and type(row.height) == "number" then
		return row.radius, row.height
	end
	local d = DEFAULT_SIZE[kind] or DEFAULT_SIZE.MangTinh
	return d[1], d[2]
end

------------------------------------------------------------ dựng và trả mô hình
local BOSS_KIND = { MocTinh = true, GocTreMa = true, ReTroi = true } -- dựng bằng BossAnimator

-- Biến thể màu của quái thường (0..2), để bầy cùng loại không giống hệt nhau
local function variantOf(entry: Entry): number
	return if BOSS_KIND[entry.info.kind] or entry.info.kind == "TreTramDot" then 0 else entry.n % 3
end

local function acquire(kind: string, variant: number): any
	local list = pool[kind .. variant]
	if list and #list > 0 then
		local mob = table.remove(list) :: any
		mob.model.Parent = folder
		return mob
	end
	local module = if BOSS_KIND[kind] then animators.Boss else animators.Mob
	if module then
		local ok, result = pcall(module.new, kind, folder, Net.quality(), variant)
		if ok and result then
			return result
		end
		warn("[DBB] Dựng quái " .. kind .. " lỗi, dùng bản tạm: " .. tostring(result))
	end
	return MobTemp.new(kind, folder)
end

local function release(kind: string, variant: number, mob: any)
	local slot = kind .. variant
	local list = pool[slot]
	if not list then
		list = {}
		pool[slot] = list
	end
	if #list < POOL_MAX then
		pcall(mob.SetState, mob, "Idle")
		mob.model.Parent = nil
		table.insert(list, mob)
	else
		pcall(mob.Destroy, mob)
	end
end

local function loadModules(root: Instance)
	local shared = ReplicatedStorage:FindFirstChild("DBB")
	local function opt(name: string, parent: Instance?): any
		local item = parent and parent:FindFirstChild(name)
		if item and item:IsA("ModuleScript") then
			local ok, result = pcall(require, item)
			return if ok then result else nil
		end
		return nil
	end
	local balance = shared and shared:FindFirstChild("Balance")
	sizes = opt("Mobs", balance)
	codec = opt("MobCodec", shared)
	local layout = opt("BambooLayout", shared)
	if layout and type(layout.groundAt) == "function" then
		groundAt = layout.groundAt
	end
	local mobs = root:FindFirstChild("Mobs")
	animators.Mob = OptionalModules.load(mobs, "MobAnimator", "new")
	animators.Boss = OptionalModules.load(mobs, "BossAnimator", "new")
	bossProps = opt("BossProps", mobs)
	-- Dựng sẵn mỗi loài, mỗi màu một con: lần đầu phải nặn mesh, để lúc gặp quái mới dựng thì quái hiện trễ
	for variant = 0, 2 do
		for _, kind in { "MangTinh", "CuMoc", "TreGay", "TreTramDot" } do
			if variant == 0 or kind ~= "TreTramDot" then
				release(kind, variant, acquire(kind, variant))
				task.wait()
			end
		end
	end
end

local function dropVisual(entry: Entry)
	if entry.mob then
		release(entry.info.kind, variantOf(entry), entry.mob)
		entry.mob = nil
		entry.info.shown, entry.shownFrom = false, math.huge
		if not entry.info.boss then
			visuals -= 1
		end
	end
	if entry.barPart then
		entry.barPart:Destroy()
		entry.barPart, entry.bar, entry.fill, entry.mark, entry.hitbox = nil, nil, nil, nil, nil
	end
end

local function makeBar(entry: Entry)
	local part = Instance.new("Part")
	part.Name = "Thanh"
	part.Size = Vector3.one * 0.2
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	local bar = Instance.new("BillboardGui")
	bar.Size = UDim2.fromOffset(150, 40)
	bar.MaxDistance = 90
	bar.AlwaysOnTop = true
	bar.Enabled = false
	bar.Adornee = part
	local mark = Instance.new("TextLabel")
	mark.BackgroundTransparency = 1
	mark.Size = UDim2.fromOffset(150, 18)
	mark.Text = "★"
	mark.TextSize = 18
	mark.Font = Enum.Font.GothamBold
	mark.TextColor3 = Palette.Gold
	mark.TextStrokeColor3 = Palette.Brown
	mark.TextStrokeTransparency = 0.2
	mark.Visible = false
	mark.Parent = bar
	local level = Instance.new("TextLabel")
	level.BackgroundTransparency = 1
	level.Position = UDim2.fromOffset(0, 18)
	level.Size = UDim2.fromOffset(42, 20)
	level.Text = "Lv" .. entry.info.level
	level.TextSize = 18
	level.Font = Enum.Font.GothamBold
	level.TextColor3 = Palette.Cream
	level.TextStrokeColor3 = Palette.Brown
	level.TextStrokeTransparency = 0
	level.TextXAlignment = Enum.TextXAlignment.Left
	level.Parent = bar
	local back = Instance.new("Frame")
	back.Position = UDim2.fromOffset(42, 20)
	back.Size = UDim2.fromOffset(106, 16)
	back.BackgroundColor3 = Palette.Brown
	back.BorderSizePixel = 0
	back.Parent = bar
	local fill = Instance.new("Frame")
	fill.Position = UDim2.fromOffset(3, 3)
	fill.Size = UDim2.new(1, -6, 1, -6)
	fill.BackgroundColor3 = Palette.of(entry.info.element).mid
	fill.BorderSizePixel = 0
	fill.Parent = back
	for _, f in { back, fill } do
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = f
	end
	bar.Parent = part
	part.Parent = barFolder
	entry.barPart, entry.bar, entry.fill, entry.mark = part, bar, fill, mark
end

-- Đã hạ boss này rồi thì coi như đã xem cảnh trồi lên; người chơi chọn bỏ qua thì boss đứng dậy ngay
local function seenAppear(entry: Entry): boolean
	local profile = ProfileStore.get()
	return entry.info.boss and Net.setting("skipSeenCutscenes", false) == true and profile ~= nil and (profile.bossKills[entry.info.kind] or 0) > 0
end

local function startBuild(entry: Entry)
	entry.building = true
	building += 1
	task.spawn(function()
		local mob = acquire(entry.info.kind, variantOf(entry))
		building -= 1
		entry.building = false
		if entry.removed then
			release(entry.info.kind, variantOf(entry), mob)
			return
		end
		entry.mob = mob
		entry.shownFrom = os.clock() + (if entry.info.state == "Spawn" and not entry.info.boss then RISE else 0)
		if not entry.info.boss then
			visuals += 1
		end
		entry.info.radius = mob.radius or entry.info.radius
		entry.info.height = mob.height or entry.info.height
		pcall(mob.SetState, mob, entry.info.state)
		if entry.info.state == "Spawn" and seenAppear(entry) then
			pcall(mob.Act, mob, "Appear", APPEAR_QUICK)
		end
		if entry.info.boss then
			local function feel(position: Vector3, strength: number)
				if onImpact then
					onImpact(position, strength)
				end
			end
			mob.onImpact = feel
			mob.onStep = function(position: Vector3, strength: number)
				feel(position, strength * 0.35)
			end
			if bossProps then
				bossProps.preload(folder)
			end
		else
			makeBar(entry)
		end
	end)
end

------------------------------------------------------------ thêm và bỏ quái
local function readPosition(entry: Entry, t: number)
	local c = entry.config
	local x, y, z = c:GetAttribute("X"), c:GetAttribute("Y"), c:GetAttribute("Z")
	local yaw = (c:GetAttribute("Yaw") :: number?) or 0
	if type(x) == "number" and type(y) == "number" and type(z) == "number" then
		local pos = Vector3.new(x, y, z)
		if pos ~= entry.attrPos or yaw ~= entry.attrYaw then
			entry.attrPos, entry.attrYaw = pos, yaw
			Rules.pushSample(entry.samples, { t = t, x = x, y = y, z = z, yaw = yaw })
		end
	end
end

local function add(config: Instance)
	if entries[config.Name] or not config:IsA("Configuration") then
		return
	end
	local kind = (config:GetAttribute("Kind") :: string?) or "MangTinh"
	local radius, height = sizeOf(kind)
	local hpMax = (config:GetAttribute("HpMax") :: number?) or 1
	local info: Info = {
		id = config.Name,
		kind = kind,
		level = (config:GetAttribute("Level") :: number?) or 1,
		hp = (config:GetAttribute("Hp") :: number?) or hpMax,
		hpMax = hpMax,
		state = (config:GetAttribute("State") :: string?) or "Idle",
		element = config:GetAttribute("Element") :: string?,
		boss = kind == "MocTinh",
		alive = true,
		shown = false,
		position = Vector3.zero,
		ground = Vector3.zero,
		radius = radius,
		height = height,
	}
	local entry: Entry = {
		id = config.Name,
		n = tonumber(string.match(config.Name, "%d+")) or 0,
		config = config,
		info = info,
		samples = {},
		attrPos = Vector3.zero,
		attrYaw = 0,
		yaw = 0,
		pitch = 0,
		roll = 0,
		speed = 0,
		frozen = false,
		mob = nil,
		shownFrom = math.huge,
		building = false,
		removed = false,
		lastPose = Vector3.zero,
		sleep = 0,
		stopUntil = 0,
		flashes = {},
		push = Vector3.zero,
		mine = 0,
		shownAt = -10,
	}
	readPosition(entry, os.clock() - 1) -- mẫu đầu đứng yên, để gói MobMove tới sau nội suy từ đây
	local first = entry.samples[1]
	if first then
		entry.yaw = first.yaw
		entry.lastPose = Vector3.new(first.x, first.y, first.z)
		info.ground = entry.lastPose
		info.position = entry.lastPose + Vector3.new(0, height * 0.5, 0)
	end
	entries[entry.id] = entry
	if entry.n > 0 then
		byN[entry.n] = entry
	end
	table.insert(infos, info)
end

local function remove(config: Instance)
	local entry = entries[config.Name]
	if not entry or entry.config ~= config then
		return
	end
	entry.removed = true
	dropVisual(entry)
	entries[entry.id] = nil
	if byN[entry.n] == entry then
		byN[entry.n] = nil
	end
	local i = table.find(infos, entry.info)
	if i then
		infos[i] = infos[#infos]
		infos[#infos] = nil
	end
	if targetId == entry.id then
		targetId = nil
	end
end

function MobView.init(root: Instance)
	folder = Instance.new("Folder")
	folder.Name = "DBBMobView"
	folder.Parent = Workspace
	barFolder = Instance.new("Folder")
	barFolder.Name = "DBBMobBars"
	barFolder.Parent = Workspace
	task.spawn(loadModules, root)
	task.spawn(function()
		local mobs = ReplicatedStorage:WaitForChild("DBBMobs", 30)
		if not mobs then
			warn("[DBB] Chưa có DBBMobs, không hiện quái")
			return
		end
		mobs.ChildAdded:Connect(add)
		mobs.ChildRemoved:Connect(remove)
		for _, child in mobs:GetChildren() do
			add(child)
		end
	end)
	Net.on("MobMove", function(data: any)
		if not codec or type(codec.decode) ~= "function" then
			return
		end
		local ok, list = pcall(codec.decode, data)
		if not ok then
			return
		end
		local t = os.clock()
		for _, m in list do
			local entry = byN[m.n]
			if entry then
				Rules.pushSample(entry.samples, { t = t, x = m.x, y = m.y, z = m.z, yaw = m.yaw })
			end
		end
	end)
end

------------------------------------------------------------ mỗi khung hình
local function syncBoss(boss: any, ratio: number, immune: boolean)
	boss:SetHpRatio(ratio)
	boss:SetShield(immune)
end

local function refresh(entry: Entry, serverNow: number)
	local c, info = entry.config, entry.info
	local hp = (c:GetAttribute("Hp") :: number?) or info.hp
	if hp < info.hp then
		entry.shownAt = os.clock() -- bị ai đánh thì hiện thanh máu thêm 6 giây
	end
	info.hp = hp
	info.hpMax = (c:GetAttribute("HpMax") :: number?) or info.hpMax
	if info.boss and entry.mob then
		syncBoss(entry.mob, info.hp / math.max(info.hpMax, 1), c:GetAttribute("Immune") == true)
	end
	local state = (c:GetAttribute("State") :: string?) or info.state
	local frozen = ((c:GetAttribute("FrozenUntil") :: number?) or 0) > serverNow
	info.alive = state ~= "Purify" and info.hp > 0
	info.shown = info.alive and state ~= "Spawn" and os.clock() >= entry.shownFrom
	if state ~= info.state or frozen ~= entry.frozen then
		info.state, entry.frozen = state, frozen
		if entry.mob then
			pcall(entry.mob.SetState, entry.mob, if frozen and state ~= "Purify" then "Frozen" else state)
		end
	end
end

local function pose(entry: Entry, dt: number, renderT: number)
	local info = entry.info
	local x, y, z, yaw = Rules.sample(entry.samples, renderT)
	local dx, dz = x - entry.lastPose.X, z - entry.lastPose.Z
	entry.lastPose = Vector3.new(x, y, z)
	local follow = 1 - math.exp(-14 * dt)
	local px, pz = 0, 0
	if entry.speed < 20 and not info.boss and #blobs > 0 then
		px, pz = Rules.separate({ x = x, z = z, radius = info.radius, id = info.id }, blobs, 2.5)
	end
	entry.push = entry.push:Lerp(Vector3.new(px, 0, pz), 1 - math.exp(-9 * dt))
	info.ground = entry.lastPose + entry.push
	info.position = info.ground + Vector3.new(0, info.height * 0.5, 0)
	local d = (yaw - entry.yaw + math.pi) % (2 * math.pi) - math.pi
	entry.yaw += d * follow
	entry.speed += ((math.sqrt(dx * dx + dz * dz) / math.max(dt, 1e-3)) - entry.speed) * follow
	-- Nghiêng theo dốc: tính từ độ cao mặt đất thật ở hai điểm cạnh chân
	local pitch, roll = 0, 0
	if groundAt and entry.speed > 0.2 and not info.boss then
		local right = Vector3.new(math.cos(entry.yaw), 0, -math.sin(entry.yaw))
		local fwd = Vector3.new(-math.sin(entry.yaw), 0, -math.cos(entry.yaw))
		local step = math.max(info.radius, 1.2)
		local g = groundAt
		pitch, roll = Rules.slopeTilt(g(x, z), g(x + right.X * step, z + right.Z * step), g(x + fwd.X * step, z + fwd.Z * step), step)
	end
	entry.pitch += (pitch - entry.pitch) * follow
	entry.roll += (roll - entry.roll) * follow
end

local function showBar(entry: Entry, now: number)
	local bar, fill, info = entry.bar, entry.fill, entry.info
	if not bar or not fill or not entry.mob or not entry.barPart then
		return
	end
	local show = info.alive and (targetId == entry.id or (info.hp < info.hpMax and now - entry.shownAt < 6))
	bar.Enabled = show
	if show then
		local ratio = math.clamp(info.hp / math.max(info.hpMax, 1), 0, 1)
		fill.Size = UDim2.new(ratio, -6 * ratio, 1, -6)
		local mark = entry.mark
		if mark then
			mark.Visible = entry.mine >= THRESHOLD * info.hpMax
		end
		local head = (entry.mob.GetAnchor(entry.mob, "Head") :: CFrame).Position + Vector3.new(0, 1.4, 0)
		if (entry.barPart.Position - head).Magnitude > 0.05 then
			entry.barPart.Position = head
		end
	end
end

-- Admin bật ShowHitboxes: vẽ vùng trúng thật của quái
local function showHitbox(entry: Entry, on: boolean)
	local box = entry.hitbox
	if on and not box and entry.barPart then
		box = Instance.new("CylinderHandleAdornment")
		box.Color3 = Color3.new(1, 0.2, 0.2)
		box.Transparency = 0.6
		box.Height = 0.2
		box.Radius = entry.info.radius
		box.AlwaysOnTop = true
		box.Adornee = entry.barPart
		box.Parent = entry.barPart
		entry.hitbox = box
	end
	if box and entry.barPart then
		box.Visible = on
		box.CFrame = entry.barPart.CFrame:ToObjectSpace(CFrame.new(entry.info.ground + Vector3.new(0, 0.3, 0)) * CFrame.Angles(math.pi / 2, 0, 0))
	end
end

-- Dựng con gần nhất trước, để quái có hình từ rất xa trước khi lọt vào tầm đánh. Hết chỗ thì lấy chỗ của con xa nhất.
local function buildNearest(camPos: Vector3, cap: number)
	if building >= 2 then
		return
	end
	local worst: Entry?, worstD = nil, 0
	local next: Entry?, nextD = nil, FAR_NONE
	for _, entry in entries do
		if not entry.info.boss then
			local d = (entry.info.ground - camPos).Magnitude
			if entry.mob and d > worstD then
				worst, worstD = entry, d
			elseif not entry.mob and not entry.building and entry.info.alive and d < nextD then
				next, nextD = entry, d
			end
		end
	end
	if next and visuals + building >= cap and worst and nextD + 12 < worstD then
		dropVisual(worst)
	end
	if next and visuals + building < cap then
		startBuild(next)
	end
end

-- bodies: người chơi trước, rồi rồng (id rỗng): quái đứng tránh ra, không đè lên
function MobView.step(dt: number, camPos: Vector3, bodies: { Rules.Blob })
	local now = os.clock()
	local serverNow = Net.now()
	local renderT = now - Rules.INTERP_DELAY
	local hitboxes = Players.LocalPlayer:GetAttribute("ShowHitboxes") == true
	local cap = CAP[Net.quality()] or 20
	if Net.potato() then
		cap = 8
	end
	table.clear(blobs)
	local center = bodies[1]
	if center then -- chỉ lo quái quanh mình, chỗ xa nhìn không ra
		for _, body in bodies do
			table.insert(blobs, body)
		end
		for _, info in infos do
			local pose = entries[info.id].lastPose
			if info.alive and not info.boss and math.abs(pose.X - center.x) < 14 and math.abs(pose.Z - center.z) < 14 then
				table.insert(blobs, { x = pose.X, z = pose.Z, radius = info.radius, id = info.id })
			end
		end
	end
	for _, entry in entries do
		local info = entry.info
		refresh(entry, serverNow)
		readPosition(entry, now)
		local distance = (info.ground - camPos).Magnitude
		if distance > (if info.boss then FAR_BOSS else FAR_NONE) then
			if entry.mob then
				dropVisual(entry)
			end
			-- Xa thì chỉ giữ vị trí cho khỏi nhảy khi lại gần
			local x, y, z, yaw = Rules.sample(entry.samples, renderT)
			entry.lastPose = Vector3.new(x, y, z)
			info.ground, entry.yaw = entry.lastPose, yaw
			info.position = entry.lastPose + Vector3.new(0, info.height * 0.5, 0)
			continue
		end
		if info.boss and not entry.mob and not entry.building and info.alive then
			startBuild(entry)
		end
		-- 60-180 stud: cập nhật thưa, mỗi 3 khung
		local step = dt
		if distance > FAR_SLOW and not info.boss then
			entry.sleep += dt
			if entry.sleep < dt * 2.5 then
				continue
			end
			step, entry.sleep = entry.sleep, 0
		elseif entry.sleep > 0 and now >= entry.stopUntil then
			step, entry.sleep = math.min(0.1, dt + entry.sleep), 0
		end
		if now < entry.stopUntil then
			entry.sleep += dt -- trả lại sau khi khựng, để đòn đang gồng vẫn trúng đúng giờ
			continue -- khựng đòn nặng: quái trúng đứng hình một chút
		end
		pose(entry, step, renderT)
		local mob = entry.mob
		if mob then
			mob.SetPose(mob, CFrame.new(info.ground) * CFrame.Angles(0, entry.yaw, 0) * CFrame.Angles(entry.pitch, 0, entry.roll))
			mob.SetSpeed(mob, entry.speed)
			mob.Update(mob, step)
			info.position = (mob.GetAnchor(mob, "Center") :: CFrame).Position
			showBar(entry, now)
			if hitboxes or entry.hitbox then
				showHitbox(entry, hitboxes)
			end
		end
	end
	if bossProps then
		bossProps.step(dt)
	end
	buildNearest(camPos, cap)
end

------------------------------------------------------------ cho module khác
function MobView.list(): { Info }
	return infos
end

function MobView.get(id: string): Info?
	local entry = entries[id]
	return if entry then entry.info else nil
end

-- Tâm quái, nil nếu không có
function MobView.positionOf(id: string): Vector3?
	local entry = entries[id]
	return if entry then entry.info.position else nil
end

-- Quái sống gần `position` nhất trong tầm (tính khoảng cách tới chân, trừ bán kính)
function MobView.nearest(position: Vector3, range: number): Info?
	local best: Info? = nil
	local bestD = range
	for _, info in infos do
		if info.alive then
			local d = (info.ground - position).Magnitude - info.radius
			if d <= bestD then
				best, bestD = info, d
			end
		end
	end
	return best
end

local cands: { Rules.Cand } = {}
-- Danh sách ứng viên ngắm: quái đang thấy được trong tầm. Bảng dùng lại giữa các lần gọi.
function MobView.candidates(origin: Vector3, range: number): { Rules.Cand }
	table.clear(cands)
	for _, info in infos do
		if info.shown and (info.ground - origin).Magnitude <= range + info.radius then
			table.insert(cands, { id = info.id, position = info.position, radius = info.radius })
		end
	end
	return cands
end

function MobView.setTargeted(id: string?)
	targetId = id
end

function MobView.noteDamage(id: string, amount: number)
	local entry = entries[id]
	if entry then
		entry.mine += amount
		entry.shownAt = os.clock()
	end
end

-- Giật theo hướng đòn và chớp: đòn nặng chớp mạnh; phun hơi chỉ loé nhẹ, thưa, để luôn thấy mặt quái
function MobView.hurt(id: string, direction: Vector3, strength: number, heavy: boolean)
	local entry = entries[id]
	local mob = entry and entry.mob
	if not entry or not mob then
		return
	end
	mob.Hurt(mob, direction, strength)
	if heavy or Rules.rateAllowed(entry.flashes, os.clock(), if Net.reduced() then 1 else 2) then
		mob.Flash(mob, if heavy then 1 else 0.3)
	end
end

function MobView.freeze(id: string, seconds: number)
	local entry = entries[id]
	if entry then
		entry.stopUntil = os.clock() + seconds
	end
end

-- Quái ra đòn: gồng rồi trúng đúng lúc hitAt dù mạng trễ
function MobView.act(act: Net.MobAct)
	local entry = entries[act.id]
	local mob = entry and entry.mob
	if mob then
		local seconds = math.max(0, act.hitAt - Net.now())
		if act.act ~= "Appear" or not seenAppear(entry) then
			mob.Act(mob, act.act, seconds)
		elseif not mob.appeared then
			mob.Act(mob, act.act, math.min(seconds, APPEAR_QUICK))
		end
		if bossProps and entry.info.boss then
			bossProps.onAct(act, Net.now(), entry.info.ground, folder)
		end
	end
end

function MobView.setImpact(fn: (Vector3, number) -> ())
	onImpact = fn
end

function MobView.count(): (number, number)
	local n = 0
	for _ in entries do
		n += 1
	end
	return n, visuals
end

return MobView
