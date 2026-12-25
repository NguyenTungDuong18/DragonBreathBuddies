--!strict
-- DragonController: quản lý mọi con rồng trên máy này (rồng chính, rồng phụ của mình và của người khác).
-- Rồng chỉ là hình ảnh phía client; server giữ hệ, cấp, giai đoạn và trạng thái cưỡi trong attribute của Player.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.DBB.Config)
local AudioBridge = require(script.Parent.AudioBridge)
local Bursts = require(script.Parent.Bursts)
local DragonFactory = require(script.Parent.DragonFactory)
local Ground = require(script.Parent.Ground)
local OptionalModules = require(script.Parent.OptionalModules)
local Palette = require(script.Parent.Palette)
local Perf = require(script.Parent.Perf)
local Rider = script.Parent.Rider
local MountChoreo = require(Rider.MountChoreo)
local RiderBody = require(Rider.RiderBody)
local RiderPose = require(Rider.RiderPose)
local RideStyle = require(Rider.RideStyle)
local Settings = require(script.Parent.Settings)

local DragonController = {}

-- Chuyển động êm của chính mình do RideController cung cấp; người khác thì đo từ nhân vật
export type RideInfo = { velocity: Vector3, flying: boolean, yawRate: number }

type Evolution = { startedAt: number, dragon: any, seconds: number, ascend: boolean }
type Slot = {
	key: string,
	player: Player,
	element: string,
	look: DragonFactory.Look, -- hình dáng cần có
	shownLook: DragonFactory.Look?, -- hình dáng đang hiện
	quality: string,
	species: string?,
	dragon: any, -- animator thật hoặc rồng tạm
	-- đi kèm con rồng đang hiện: phụ kiện theo loài, hào quang, vệt bay
	dress: any,
	aura: any,
	trail: any,
	auraReduced: boolean,
	fade: number, -- rồng lớn mờ đi khi che mất chủ
	fadeGoal: number,
	fadeTimer: number,
	outline: boolean,
	buildId: number, -- đổi số này để bỏ kết quả dựng cũ
	removed: boolean,
	state: string,
	-- đi theo chủ
	ground: Vector3?,
	facing: Vector3,
	farTime: number, -- thời gian dồn lại khi ở xa
	groundTimer: number,
	movedAt: number,
	happyUntil: number,
	airborne: boolean, -- chủ đang ở trên cao mà không cưỡi
	breathTarget: (() -> Vector3)?,
	evolution: Evolution?,
	-- đang cưỡi
	mounted: boolean,
	blend: number, -- 0 -> 1: rồng lướt từ chỗ đứng vào dưới người chủ
	pose: CFrame, -- tư thế đã gửi cho animator lần cuối
	-- Chỗ ngồi so với pose. Trên đất pose là bàn chân, trên trời pose là tâm thân nên phải nhớ riêng hai số.
	groundSeat: Vector3?,
	airSeat: Vector3?,
	seatHold: number, -- vừa đổi đất/trời thì tạm chưa đo lại
	velocity: Vector3,
	flying: boolean,
	heightTimer: number,
	lastYaw: number,
	lean: number,
	leanRate: number,
	accel: Vector3,
	lastVelocity: Vector3,
	mountSeen: number?, -- thấy chủ cưỡi từ lúc nào
	ridden: boolean, -- đã báo SetRidden cho animator
	rider: RiderBody.RiderBody?,
	style: RideStyle.Style?,
	choreo: MountChoreo.Choreo?,
	leave: MountChoreo.Dismount?,
	camera: MountChoreo.Camera?,
	lead: { state: string, seconds: number }?, -- trạng thái cũ của khung hình này (xem MountChoreo.Plan)
	goal: CFrame?, -- chỗ nhân vật vật lý cần tới trong màn leo lên
	goalSpeed: Vector3,
	extraState: string?, -- gầm, mừng thêm một lúc sau khi lên
	extraUntil: number,
	-- đánh nhau
	hiddenUntil: number?, -- màn Hợp Hơi đang diễn thay: ẩn rồng thật (tự hết hạn phòng khi màn diễn hỏng)
	hiddenBody: any?, -- con rồng đã áp trạng thái ẩn
	foe: Vector3?, -- quái chủ đang khóa: đứng thế đánh
	guardDir: Vector3?, -- hướng thế đánh, xoay dần để đổi mục tiêu không làm rồng chạy vụt qua mặt chủ
	guard: number?, -- 0..1, mức đã vào thế đánh
	castUntil: number?, -- đang tung chiêu tới lúc này: đầu ngó điểm ngắm, dáng phun
	castPoint: Vector3?,
	castAt: number?,
	recoil: number?, -- giật lùi khi bắn (stud)
	frozenUntil: number?, -- khựng đòn nặng
	quickUntil: number?, -- lên rồng trước giờ này thì dùng màn nhảy nhanh
	stage: CFrame?, -- màn Hợp Hơi đang chở rồng bay: phần dời thuần hình
	stageAt: number,
}

local slots: { [string]: Slot } = {}
local folder: Folder
local rideInfo: (() -> RideInfo?)? = nil
local reconcileTimer = 0
local clock = 0
local DEFAULT_RIG = RiderPose.defaultRig()

local SLOW_BUILD = 1.5 -- dựng lâu hơn mức này thì hiện rồng tạm trước
local EVOLVE_TIME, EVOLVE_QUICK = 2.2, 0.5
local HIDDEN = CFrame.new(0, -400, 0)
-- Đo dần khi có rồng; đây chỉ là số đoán ban đầu
local SEAT_GUESS = { Baby = Vector3.new(0, 4.4, 0), Youth = Vector3.new(0, 4.2, -0.4), Adult = Vector3.new(0, 9, -1) } :: { [string]: Vector3 }
-- Chỗ rồng đi theo: cách bên, lùi sau. Rồng lớn đứng xa để không che tầm nhìn.
local FOLLOW = { Baby = { side = 4.8, back = 1.2 }, Youth = { side = 7.5, back = 1.2 }, Adult = { side = 14, back = 5 } } :: { [string]: { side: number, back: number } }
-- Thế đánh: rồng bước lên trước chủ, quay mặt về phía quái, để hơi thở bắn ra xa camera và không che người
local GUARD = { Baby = { side = 4.2, back = -3 }, Youth = { side = 7, back = -5 }, Adult = { side = 13, back = -5 } } :: { [string]: { side: number, back: number } }

local vfx: { Aura: any, FlightTrail: any, Ascend: any, MountFx: any } = { Aura = nil, FlightTrail = nil, Ascend = nil, MountFx = nil }
local vfxLoaded = false
local function loadVfx()
	local parent = script.Parent:FindFirstChild("Vfx")
	if parent then
		local wanted: { [string]: string } = { Aura = "attach", FlightTrail = "attach", Ascend = "play", MountFx = "play" }
		for name, fn in wanted do
			if parent:FindFirstChild(name) then
				(vfx :: any)[name] = OptionalModules.load(parent, name, fn)
			end
		end
	end
	vfxLoaded = true
end

function DragonController.init()
	folder = Instance.new("Folder")
	folder.Name = "DBBDragons"
	folder.Parent = Workspace
	task.spawn(loadVfx)
end

function DragonController.setRideInfo(provider: () -> RideInfo?)
	rideInfo = provider
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- Đang ngất (DownUntil) cũng như hết máu nhân vật: rồng nằm nghỉ
local function isStunnedDown(player: Player): boolean
	local untilAt = player:GetAttribute("DownUntil")
	return type(untilAt) == "number" and untilAt > Workspace:GetServerTimeNow()
end

local function isDown(player: Player): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return not humanoid or humanoid.Health <= 0 or isStunnedDown(player)
end

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

local function flat(v: Vector3, fallback: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 0.05 then f.Unit else fallback
end

local function ease(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

---------------------------------------------------------------- đồ đi kèm con rồng
local function safely(what: string, fn: (...any) -> ...any, ...: any): any
	local ok, result = pcall(fn, ...)
	if not ok then
		warn(`[DBB] {what} bị lỗi: {result}`)
		return nil
	end
	return result
end

local function fxOptions(slot: Slot): { [string]: any }
	return { quality = slot.quality, reduced = Settings.reduced(), mine = slot.player == Players.LocalPlayer, rarity = slot.player:GetAttribute("Rarity") }
end

local function dropExtras(slot: Slot)
	for _, item in { dress = slot.dress, aura = slot.aura, trail = slot.trail } :: { [string]: any } do
		safely("Đồ đi kèm rồng", item.Destroy, item)
	end
	slot.dress, slot.aura, slot.trail = nil, nil, nil
end

local function attachExtras(slot: Slot)
	local dragon = slot.dragon
	slot.auraReduced = Settings.reduced()
	if not dragon or DragonFactory.modelOf(dragon) == nil or type(dragon.GetSpine) ~= "function" then
		return
	end
	slot.dress = DragonFactory.dress(dragon, slot.look, slot.species)
	if slot.look == "Adult" and vfx.Aura then
		local options, adults = fxOptions(slot), 0
		for _, other in slots do
			adults += if other.look == "Adult" then 1 else 0
		end
		if adults > 5 and not options.mine then
			options.quality = "Light" -- đông rồng lớn thì hào quang của người khác giản lược
		end
		slot.aura = safely("Hào quang", vfx.Aura.attach, dragon, slot.element, options)
	end
	if slot.look ~= "Baby" and vfx.FlightTrail then
		slot.trail = safely("Vệt bay", vfx.FlightTrail.attach, dragon, slot.element, fxOptions(slot))
	end
end

-- Chỉ có tiếng, không có hình (MountFx không biết các tên này)
local AUDIO_ONLY: { [string]: boolean } = { MountRunStep = true, MountLeap = true, MountFlip = true, MountLand = true, DismountLand = true }

-- Tên cũ đã có tên mới đúng khoảnh khắc hơn (bộ âm thanh ánh xạ cả hai về cùng tiếng): chỉ giữ hình, bỏ tiếng để không kêu đôi
local VISUAL_ONLY: { [string]: boolean } = { YouthHop = true, AdultLeap = true, Dismount = true }

local function playFx(slot: Slot, kind: string, cf: CFrame)
	if not VISUAL_ONLY[kind] then
		AudioBridge.cue(kind, cf)
	end
	if AUDIO_ONLY[kind] then
		return
	end
	if vfx.MountFx then
		safely("Hiệu ứng lên rồng", vfx.MountFx.play, kind, cf, slot.element, fxOptions(slot))
	end
end

local function stepExtras(slot: Slot, dt: number, distance: number)
	if slot.auraReduced ~= Settings.reduced() then
		dropExtras(slot)
		attachExtras(slot)
	end
	local info = { speed = slot.velocity.Magnitude, flying = slot.flying, breathing = slot.breathTarget ~= nil, distance = distance }
	for name, item in { dress = slot.dress, aura = slot.aura, trail = slot.trail } :: { [string]: any } do
		local lap = Perf.start()
		local ok, err = pcall(item.Update, item, dt, info)
		Perf.lap(name, lap)
		if not ok then
			warn(`[DBB] {name} bị lỗi, tắt đi: {err}`);
			(slot :: any)[name] = nil
			pcall(item.Destroy, item)
		end
	end
end

---------------------------------------------------------------- dựng, đổi, hủy
local function destroyDragon(dragon: any)
	if dragon then
		local ok, err = pcall(dragon.Destroy, dragon)
		if not ok then
			warn("[DBB] Lỗi khi hủy rồng: " .. tostring(err))
		end
	end
end

local function swapDragon(slot: Slot, dragon: any)
	local old = slot.dragon
	dropExtras(slot)
	slot.dragon = dragon
	slot.shownLook = slot.look
	slot.state = ""
	slot.outline = true
	slot.groundSeat, slot.airSeat = nil, nil
	slot.seatHold = 0
	slot.fade, slot.fadeGoal = 0, 0
	local style = slot.style
	if style then
		style.back = nil
	end
	if slot.ground then
		dragon:SetTarget(slot.pose) -- xuất hiện đúng chỗ rồng cũ, không bay từ gốc tọa độ tới
	end
	DragonFactory.try(dragon, "SetRidden", slot.ridden)
	destroyDragon(old)
	attachExtras(slot)
end

local function qualityFor(player: Player): string
	local quality = Settings.quality()
	return if player == Players.LocalPlayer then quality else DragonFactory.lowerQuality(quality)
end

local function build(slot: Slot)
	slot.buildId += 1
	local id = slot.buildId
	local element, look, quality = slot.element, slot.look, slot.quality
	local function stale(): boolean
		return slot.removed or slot.buildId ~= id
	end
	task.delay(SLOW_BUILD, function()
		if not stale() and not slot.dragon then
			swapDragon(slot, DragonFactory.placeholder(element, look, folder))
		end
	end)
	task.spawn(function()
		while not (DragonFactory.isReady() and vfxLoaded) do
			task.wait()
		end
		if stale() then
			return
		end
		local dragon = DragonFactory.new(element, look, folder, quality, slot.species)
		if stale() then
			destroyDragon(dragon) -- người chơi đã rời đi hoặc đổi rồng trong lúc dựng
			return
		end
		local evolution = slot.evolution
		if evolution and slot.dragon then
			dragon:SetTarget(HIDDEN) -- giấu đi, chờ tới đúng khoảnh khắc bùng sáng
			dragon:Update(1 / 60)
			evolution.dragon = dragon
		else
			swapDragon(slot, dragon)
		end
	end)
end

local function cancelEvolution(slot: Slot)
	local evolution = slot.evolution
	if evolution then
		slot.evolution = nil
		destroyDragon(evolution.dragon)
	end
end

local function releaseRider(slot: Slot)
	local rider = slot.rider
	if rider then
		slot.rider = nil
		RiderBody.release(rider)
	end
	slot.style, slot.choreo, slot.leave, slot.camera, slot.goal = nil, nil, nil, nil, nil
end

local function removeSlot(slot: Slot)
	slot.removed = true
	slots[slot.key] = nil
	releaseRider(slot)
	cancelEvolution(slot)
	dropExtras(slot)
	destroyDragon(slot.dragon)
	slot.dragon = nil
end

local function ensure(key: string, player: Player, element: string)
	local slot = slots[key]
	local quality = qualityFor(player)
	-- Còi Rồng Cổ: đang mượn thì cưỡi một con Trưởng thành cùng hệ, dù rồng của mình còn Bé
	local borrowed = player:GetAttribute("BorrowedDragon") ~= nil
	local look: DragonFactory.Look = if borrowed then "Adult" else DragonFactory.lookOf(player:GetAttribute("Stage") :: string?)
	local species = if borrowed then element .. "Common" else player:GetAttribute("Species")
	if type(species) ~= "string" or string.sub(species, 1, #element) ~= element then
		species = nil -- attribute loài tới sau hệ: chờ, đừng tô nhầm màu
	end
	if not slot then
		local new: Slot = {
			key = key,
			player = player,
			element = element,
			look = look,
			quality = quality,
			species = species :: string?,
			dragon = nil,
			auraReduced = Settings.reduced(),
			fade = 0,
			fadeGoal = 0,
			fadeTimer = 0,
			outline = true,
			buildId = 0,
			removed = false,
			state = "",
			facing = -Vector3.zAxis,
			farTime = 0,
			groundTimer = 0,
			movedAt = -10,
			happyUntil = 0,
			airborne = false,
			mounted = false,
			stageAt = 0,
			blend = 0,
			pose = CFrame.identity,
			seatHold = 0,
			velocity = Vector3.zero,
			flying = false,
			heightTimer = 0,
			lastYaw = 0,
			lean = 0,
			leanRate = 0,
			accel = Vector3.zero,
			lastVelocity = Vector3.zero,
			ridden = false,
			goalSpeed = Vector3.zero,
			extraUntil = 0,
		}
		slots[key] = new
		build(new)
	elseif slot.element ~= element or slot.look ~= look or slot.quality ~= quality or slot.species ~= species then
		if slot.look == look then
			cancelEvolution(slot)
		end
		slot.element = element
		slot.look = look
		slot.quality = quality
		slot.species = species :: string?
		build(slot) -- giữ rồng cũ tới khi rồng mới dựng xong
	end
end

-- So sánh rồng đang có với attribute của người chơi. Cách này không sợ sự kiện đến sai thứ tự.
local function reconcile()
	local wanted: { [string]: boolean } = {}
	for _, player in Players:GetPlayers() do
		local element = player:GetAttribute("Element")
		if type(element) == "string" and rootOf(player) then
			local key = "p" .. player.UserId
			wanted[key] = true
			ensure(key, player, element)
		end
	end
	for key, slot in slots do
		-- Chủ đang chờ hồi sinh thì giữ rồng lại
		if not wanted[key] and not (slot.player.Parent and slot.player:GetAttribute("Element")) then
			removeSlot(slot)
		end
	end
	Ground.refresh()
end

---------------------------------------------------------------- đi theo chủ
local function turnFacing(slot: Slot, want: Vector3, dt: number)
	local guard = slot.guard or 0
	if slot.look ~= "Adult" and guard < 0.02 then
		slot.facing = want
		return
	end
	-- thân dài: quay người từ tốn, đầu ngoảnh trước
	local now = math.atan2(-slot.facing.X, -slot.facing.Z)
	local delta = wrap(math.atan2(-want.X, -want.Z) - now)
	local yaw = now + (if slot.look ~= "Adult" then delta * (1 - math.exp(-16 * dt)) else math.clamp(delta * (1 - math.exp(-(3.2 + 5 * guard) * dt)), -(2.6 + 3 * guard) * dt, (2.6 + 3 * guard) * dt))
	slot.facing = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
end

-- Tung chiêu: chồm tới một nhịp ngắn (gồng) rồi giật lùi và về chỗ cũ (stud, âm = lùi)
local function lungeOf(slot: Slot): number
	local castAt, recoil = slot.castAt, slot.recoil
	if not castAt or not recoil or recoil <= 0 or clock - castAt >= 0.3 then
		return 0
	end
	local age = clock - castAt
	local u = (age - 0.06) / 0.24
	return (if age < 0.06 then 0.35 * age / 0.06 elseif u < 0.25 then 0.35 - 1.35 * u / 0.25 else -1 + (u - 0.25) / 0.75) * recoil
end

local function casting(slot: Slot): Vector3?
	return if slot.castUntil and clock < slot.castUntil then slot.castPoint else nil
end

local function place(slot: Slot, root: BasePart, dt: number)
	local rootCf = root.CFrame
	local adult = slot.look == "Adult"
	local forward = flat(rootCf.LookVector, slot.facing)
	local right = forward:Cross(Vector3.yAxis)
	local follow = FOLLOW[slot.look]
	local side = follow.side
	local anchor = rootCf.Position + right * side - forward * follow.back
	local breathTarget = slot.breathTarget
	local castPoint = casting(slot)
	local foe = if breathTarget then breathTarget() else castPoint or slot.foe
	local guard = (slot.guard or 0) + ((if foe then 1 else 0) - (slot.guard or 0)) * (1 - math.exp(-7 * dt))
	slot.guard = guard
	if not foe then
		slot.guardDir = nil
	else
		local ahead = flat((slot.guardDir or forward):Lerp(flat(foe - rootCf.Position, forward), 1 - math.exp(-7 * dt)), forward)
		slot.guardDir = ahead
		local stance = GUARD[slot.look]
		-- quái sát người thì đứng ngang chủ, không bước đè lên quái
		local front = math.min(-stance.back, math.max(1.5, (foe - rootCf.Position).Magnitude - 8))
		anchor = anchor:Lerp(rootCf.Position + ahead:Cross(Vector3.yAxis) * stance.side + ahead * front, guard)
	end
	local velocity = root.AssemblyLinearVelocity
	local moving = Vector3.new(velocity.X, 0, velocity.Z).Magnitude > 1.5
	local ground = slot.ground
	local gap = if ground then Vector3.new(anchor.X - ground.X, 0, anchor.Z - ground.Z).Magnitude else math.huge
	local facing = slot.facing

	-- Chủ đứng yên và chỉ xoay người thì rồng đứng nguyên, không chạy vòng quanh
	if not ground or moving or slot.airborne or (foe and gap > 0.3) or gap > (if adult then 22 else side * 2 + 3) or (gap > 18 and not adult) then
		if moving then
			slot.movedAt = clock
			facing = flat(velocity, slot.facing)
		end
		slot.groundTimer -= dt
		local y = if ground then ground.Y else rootCf.Position.Y - 3
		if slot.groundTimer <= 0 or not ground then
			slot.groundTimer = 0.1
			local below = Ground.below(anchor + Vector3.new(0, 5, 0), 40)
			-- Chủ rơi giữa trời hoặc cưỡi rồng nơi khác: rồng bay kèm bên cạnh
			slot.airborne = below == nil and Ground.below(rootCf.Position, 14) == nil
			y = below or rootCf.Position.Y - 3
		end
		if slot.airborne then
			y = rootCf.Position.Y - 2
		end
		local spot = Vector3.new(anchor.X, y, anchor.Z)
		if ground and (adult or guard > 0.02) and (spot - ground).Magnitude < 60 then
			spot = ground:Lerp(spot, 1 - math.exp(-(if adult then 5 else 10) * dt)) -- thân nặng, hoặc đang bước vào thế đánh: có đà
			if foe and not breathTarget and (spot - ground).Magnitude > 4 * dt then
				slot.movedAt = clock -- đang bước thì chân phải chạy
			end
		end
		ground = spot
		slot.ground = ground
	elseif adult and ground and clock - slot.movedAt > 0.8 then
		-- chủ dừng lại: nằm chếch về phía chủ để đầu ngó sang
		facing = flat(forward + flat(rootCf.Position - ground, forward) * 1.25, slot.facing)
	end

	if foe and ground then
		facing = flat(foe - ground, slot.facing)
	end
	turnFacing(slot, facing, dt)
	if ground then
		slot.pose = CFrame.lookAt(ground, ground + slot.facing) + slot.facing * lungeOf(slot)
	end
end

local function followState(slot: Slot): string
	if isStunnedDown(slot.player) then
		return "Sleep"
	elseif slot.breathTarget or casting(slot) then
		return "Breath"
	elseif slot.airborne and slot.look ~= "Baby" then
		return "Hover"
	elseif clock - slot.movedAt < 0.3 then
		return "Run"
	elseif slot.extraState and clock < slot.extraUntil then
		return slot.extraState
	elseif clock < slot.happyUntil then
		return "Happy"
	elseif slot.player:GetAttribute("Idle") == true then
		return "Sleep"
	elseif slot.look == "Adult" and clock - slot.movedAt > 5 then
		-- nằm cuộn mắt mở (nếu animator có dáng này)
		local weights: any = slot.dragon.weight
		return if type(weights) == "table" and weights.Rest then "Rest" else "Idle"
	end
	return "Idle"
end

---------------------------------------------------------------- tiến hóa
local function stepEvolution(slot: Slot, evolution: Evolution)
	local t = clock - evolution.startedAt
	local ground = slot.ground
	if not ground then
		return
	end
	local u = math.clamp(t / evolution.seconds, 0, 1)
	local reduced = Settings.reduced()
	-- Bay lên và xoay nhanh dần
	local turns = if evolution.ascend then 0 elseif reduced then u * u * 1.5 else u * u * u * 5
	slot.pose = CFrame.new(ground + Vector3.new(0, ease(u) * 2.4, 0))
		* CFrame.lookAt(Vector3.zero, slot.facing).Rotation
		* CFrame.Angles(0, turns * math.pi * 2, 0)
	local colors = Palette.of(slot.element)
	local model = DragonFactory.modelOf(slot.dragon)
	if model then
		local glow = model:FindFirstChild("TienHoa") :: Highlight?
		if not glow then
			local new = Instance.new("Highlight")
			new.Name = "TienHoa"
			new.Adornee = model
			new.FillColor = colors.core
			new.OutlineColor = colors.light
			new.DepthMode = Enum.HighlightDepthMode.Occluded
			new.Parent = model
			glow = new
		end
		if glow then
			glow.FillTransparency = 1 - ease(u) * (if reduced then 0.5 else 0.95)
			glow.OutlineTransparency = 1 - ease(u)
		end
	end
	if t >= evolution.seconds and evolution.dragon then
		slot.evolution = nil
		slot.pose = CFrame.lookAt(ground, ground + slot.facing)
		swapDragon(slot, evolution.dragon)
		AudioBridge.cue("EvolveReveal", slot.pose)
		if evolution.ascend then
			-- hình dáng mới hiện ra cùng tiếng gầm; phần bùng sáng do Vfx/Ascend lo
			slot.extraState, slot.extraUntil = "Roar", clock + 2.4
			if slot.aura then
				safely("Hào quang", slot.aura.Pulse, slot.aura)
			end
			return
		end
		slot.happyUntil = clock + 3
		local center = ground + Vector3.new(0, 3, 0)
		Bursts.ring(ground + Vector3.new(0, 0.4, 0), colors.light, 16, 0.8)
		Bursts.ring(ground + Vector3.new(0, 0.7, 0), colors.core, 10, 1)
		Bursts.shards(center, { colors.light, colors.mid, colors.core }, if reduced then 6 else 18, 22)
		Bursts.sparkle(center, colors.light, if reduced then 15 else 60, 34)
	elseif t > evolution.seconds + 8 then
		cancelEvolution(slot) -- dựng mãi không xong: thôi cảnh này, rồng mới sẽ hiện khi dựng xong
	end
end

-- Server báo rồng lớn lên. Attribute Stage đổi ngay sau đó và tự kích hoạt việc dựng rồng mới.
function DragonController.evolve(key: string, stage: string, quick: boolean?): boolean
	local slot = slots[key]
	if not slot or not slot.dragon or slot.shownLook == DragonFactory.lookOf(stage) then
		return false
	end
	cancelEvolution(slot)
	local seconds, ascend = if quick then EVOLVE_QUICK else EVOLVE_TIME, false
	if stage == "Adult" and vfx.Ascend and not quick then
		local shown = safely("Cảnh lên Trưởng thành", vfx.Ascend.play, function(): CFrame
			return slot.pose
		end, slot.element, fxOptions(slot))
		if type(shown) == "table" and type(shown.reveal) == "number" then
			seconds, ascend = shown.reveal, true
		end
	end
	slot.evolution = { startedAt = clock, dragon = nil, seconds = seconds, ascend = ascend }
	AudioBridge.cue("EvolveStart", slot.pose)
	return true
end

---------------------------------------------------------------- cưỡi
local function seatOf(slot: Slot): Vector3
	local onGround = slot.groundSeat or SEAT_GUESS[slot.look]
	if not slot.flying then
		return onGround
	end
	local inAir = slot.airSeat
	if not inAir then
		-- Lần bay đầu: suy ra từ độ cao tâm thân của animator (nếu có), sau đó sẽ đo lại
		local rest: any = slot.dragon.rootRest
		inAir = if typeof(rest) == "Vector3" then onGround - rest else onGround
		slot.airSeat = inAir
	end
	return inAir :: Vector3
end

local function poseRidden(slot: Slot, root: BasePart, dt: number)
	local own = if slot.player == Players.LocalPlayer and rideInfo then rideInfo() else nil
	local rotation = root.CFrame.Rotation
	local look = rotation.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	local yawRate = 0
	local wasFlying = slot.flying
	if own then
		slot.velocity = own.velocity
		slot.flying = own.flying
		yawRate = own.yawRate
	else
		slot.velocity = slot.velocity:Lerp(root.AssemblyLinearVelocity, 1 - math.exp(-8 * dt))
		yawRate = math.clamp(wrap(yaw - slot.lastYaw) / math.max(dt, 1e-3), -5, 5)
		slot.heightTimer -= dt
		if slot.heightTimer <= 0 then
			slot.heightTimer = 0.1
			local below = Ground.below(root.Position, 40)
			local height = if below then root.Position.Y - below else math.huge
			slot.flying = height > DragonController.seatHeight(slot.key) + (if slot.flying then 1.2 else 2.5)
		end
	end
	slot.lastYaw = yaw
	do
		local before = slot.accel
		local change = (slot.velocity - slot.lastVelocity) / math.max(dt, 1e-3)
		if change.Magnitude > 90 then
			change = change.Unit * 90
		end
		slot.accel = before:Lerp(change, 1 - math.exp(-10 * dt))
		slot.lastVelocity = slot.velocity
	end
	-- Nghiêng theo tốc độ quay, qua lò xo hơi non nên có quá đà một chút
	local speed = slot.velocity.Magnitude
	local wantLean = math.clamp(yawRate / 2.2, -1, 1) * math.min(1, speed / 22)
	local steps = math.max(1, math.ceil(dt * 60))
	for _ = 1, steps do
		local h = math.min(dt, 0.1) / steps
		slot.leanRate += ((wantLean - slot.lean) * 46 - slot.leanRate * 8) * h
		slot.lean += slot.leanRate * h
	end

	-- màn Hợp Hơi: rồng thật chở người bay theo quỹ đạo của VFX; nơi gọi quên trả thì tự về
	if slot.stage and clock - slot.stageAt > 0.5 then
		slot.stage = nil
	end
	local stage = slot.stage
	slot.flying = slot.flying or stage ~= nil
	if slot.flying ~= wasFlying then
		slot.seatHold = 0.7
	end
	slot.seatHold -= dt
	local seat = seatOf(slot)
	local goal = CFrame.new(root.Position) * rotation * CFrame.new(-seat)
	local lunge = lungeOf(slot) * (if slot.look == "Adult" then 2 else 1.4) -- thân có người cưỡi: giật nặng hơn lúc đi bộ
	if lunge ~= 0 then -- cả thân lẫn người cưỡi (bám theo thân) cùng chồm, giật
		goal *= CFrame.new(0, 0, -lunge) * CFrame.Angles(-lunge * 0.05, 0, 0)
	end
	if stage then
		goal = CFrame.new(stage.Position) * goal * stage.Rotation
		slot.seatHold = math.max(slot.seatHold, 0.1) -- thân đang bị dời, chưa đo chỗ ngồi
	end
	slot.blend = math.min(1, slot.blend + dt / (if slot.look == "Adult" then 0.5 else 0.35))
	slot.pose = if slot.blend < 1 then slot.pose:Lerp(goal, ease(slot.blend)) else goal
	slot.facing = flat(look, slot.facing)
	slot.ground = slot.pose.Position
	DragonFactory.try(slot.dragon, "SetFlight", slot.velocity, math.clamp(-slot.lean, -1, 1)) -- animator: 1 = rẽ phải
	DragonFactory.try(slot.dragon, "SetBreathing", slot.breathTarget ~= nil or casting(slot) ~= nil)
end

local function riddenState(slot: Slot): string
	local speed = slot.velocity.Magnitude
	if slot.flying then
		return if speed > 32 then "FlyFast" elseif speed > 5 then "Fly" else "Hover"
	end
	return if speed > 2 then "Run" else "Idle"
end

-- Đo chỗ cưỡi so với pose, êm dần, để nhân vật vật lý luôn ở đúng độ cao
local function measureSeat(slot: Slot, dt: number)
	local dragon = slot.dragon :: any
	if type(dragon.GetSeat) ~= "function" or slot.seatHold > 0 then
		return
	end
	local rider = slot.rider
	local rig = if rider then rider.rig else DEFAULT_RIG
	local seat: CFrame = (dragon.GetSeat :: any)(dragon)
	local offset = slot.pose:PointToObjectSpace(seat.Position)
	offset += RideStyle.offset(slot.look, rig)
	offset = Vector3.new(0, math.clamp(offset.Y, 0, 16), math.clamp(offset.Z, -8, 8))
	local k = 1 - math.exp(-4 * dt)
	if slot.flying then
		slot.airSeat = (slot.airSeat or offset):Lerp(offset, k)
	else
		slot.groundSeat = (slot.groundSeat or offset):Lerp(offset, k)
	end
end

local function setRidden(slot: Slot, on: boolean)
	if slot.ridden ~= on then
		slot.ridden = on
		DragonFactory.try(slot.dragon, "SetRidden", on)
	end
end

-- Người cưỡi có thể tải xong sau rồng, hoặc vừa hồi sinh: nối lại bất cứ lúc nào
local function ensureRider(slot: Slot, root: BasePart): RiderBody.RiderBody?
	local rider = slot.rider
	local character = root.Parent
	if rider and (rider.character ~= character or not RiderBody.alive(rider)) then
		RiderBody.release(rider)
		slot.rider, rider = nil, nil
	end
	if not rider and character and character:IsA("Model") then
		rider = RiderBody.bind(character)
		slot.rider = rider
		local style = slot.style
		if rider and style then
			style.rig = rider.rig
		end
		local choreo = slot.choreo
		if rider and choreo then
			choreo.rig = rider.rig
		end
	end
	return rider
end

-- Sau khi rồng đã cập nhật tư thế: đặt dáng người theo thân rồng thật
local function poseRider(slot: Slot, root: BasePart, dt: number)
	local dragon = slot.dragon :: any
	local rider = ensureRider(slot, root)
	if not rider or type(dragon.GetSpine) ~= "function" then
		return
	end
	local style = slot.style or RideStyle.new(rider.rig)
	slot.style = style
	local choreo = slot.choreo
	if choreo then
		-- Máy mình: nhân vật vật lý được đặt đúng chỗ từng khung nên không cần đoán trước; máy khác thì đoán theo vận tốc
		local predict = choreo.root ~= nil and not choreo.free and slot.player ~= Players.LocalPlayer
		RiderBody.step(rider, MountChoreo.act(choreo, dragon, root.CFrame), dt, predict)
		for _, event in choreo.events do
			playFx(slot, event.kind, event.at)
			if event.kick then
				DragonFactory.try(dragon, "Kick", event.kick)
			end
		end
		table.clear(choreo.events)
		RiderBody.setReins(rider, 0, nil, Color3.new())
		return
	end
	local cast = casting(slot)
	local target = slot.breathTarget or (if cast then function(): Vector3
		return cast
	end else nil)
	RiderBody.step(rider, RideStyle.step(style, {
		kind = slot.look,
		dragon = dragon,
		dt = dt,
		velocity = slot.velocity,
		accel = slot.accel,
		flying = slot.flying,
		breathing = target ~= nil,
		aim = if target then target() else nil,
		calm = Settings.reduced(),
	}), dt, false)
	if slot.look == "Adult" and (slot.quality ~= "Light" or slot.player == Players.LocalPlayer) then
		local neck: CFrame, radius: number = (dragon.GetSpine :: any)(dragon, RideStyle.backOf(style, dragon) * 0.5)
		RiderBody.setReins(rider, style.reins, (neck * CFrame.new(-radius * 0.75, radius * 0.4, 0)).Position, Palette.of(slot.element).light)
	else
		RiderBody.setReins(rider, 0, nil, Color3.new())
	end
end

local function stepLeaving(slot: Slot, root: BasePart?, dt: number)
	local leave, rider = slot.leave, slot.rider
	if not leave or not rider then
		return
	end
	if not root or rider.root ~= root or not RiderBody.alive(rider) or isDown(slot.player) then
		releaseRider(slot)
		return
	end
	local grounded = Ground.below(root.Position, rider.rig.rootToSole + 0.7) ~= nil
	local goal = MountChoreo.stepDismount(leave, root.CFrame, rider.rig, grounded, dt)
	rider.weight = leave.weight
	-- máy mình bật khỏi rồng trên đất thì nhân vật được đặt chính xác từng khung; bay giữa trời hoặc máy khác thì đoán trước theo vận tốc
	RiderBody.step(rider, goal, dt, leave.high or slot.player ~= Players.LocalPlayer)
	if leave.landed and not leave.cued then
		leave.cued = true
		playFx(slot, "DismountLand", root.CFrame * CFrame.new(0, -rider.rig.rootToSole, 0))
	end
	if leave.done then
		releaseRider(slot)
	end
end

local function setMounted(slot: Slot, mounted: boolean, root: BasePart?)
	slot.mounted = mounted
	slot.blend = 0
	slot.velocity = Vector3.zero
	slot.lastVelocity = Vector3.zero
	slot.accel = Vector3.zero
	slot.lean, slot.leanRate = 0, 0
	slot.flying = false
	slot.seatHold = 0
	slot.extraState = nil
	local dragon = slot.dragon :: any
	if mounted and root then
		slot.airborne = false
		slot.leave = nil
		local rider = ensureRider(slot, root)
		if rider then
			rider.weight = 1
			RiderBody.setReins(rider, 0, nil, Color3.new())
		end
		if slot.look == "Baby" or type(dragon.GetSpine) ~= "function" then
			setRidden(slot, true)
			return
		end
		local rig = if rider then rider.rig else DEFAULT_RIG
		local style = RideStyle.new(rig)
		slot.style = style
		local from = slot.pose
		if not slot.ground then
			from = CFrame.lookAlong(root.Position - Vector3.new(0, 3, 0), flat(root.CFrame.LookVector, slot.facing))
		end
		local floor = Ground.below(root.Position, 4.6 * rig.scale)
		slot.choreo = MountChoreo.start({
			kind = slot.look,
			rig = rig,
			style = style,
			root = root.CFrame,
			velocity = root.AssemblyLinearVelocity,
			dragon = from,
			seat = slot.groundSeat or SEAT_GUESS[slot.look],
			floor = floor,
			ground = function(p: Vector3): number?
				return Ground.below(p + Vector3.new(0, 4, 0), 9)
			end,
			reduced = Settings.reduced(),
			quick = (slot.quickUntil or 0) > clock,
			late = not slot.ground or clock - (slot.mountSeen or clock) > 0.5,
		})
	else
		setRidden(slot, false)
		slot.choreo, slot.goal, slot.camera = nil, nil, nil
		local rider = slot.rider
		if rider and root and not isDown(slot.player) then
			slot.leave = MountChoreo.dismount(slot.look, -1, Ground.below(root.Position, 14) == nil)
			RiderBody.setReins(rider, 0, nil, Color3.new())
			playFx(slot, "Dismount", root.CFrame * CFrame.new(0, -rider.rig.rootToSole, 0))
			DragonFactory.try(dragon, "Kick", 10) -- người bật đi, lưng rồng nhún lên
		else
			releaseRider(slot)
		end
		slot.ground = nil
		slot.movedAt = clock + 0.4 -- chạy sang bên nhường chỗ
		DragonFactory.try(dragon, "SetFlight", Vector3.zero, 0)
		DragonFactory.try(dragon, "SetBreathing", false)
		DragonFactory.try(dragon, "SetAim", nil)
	end
end

-- Kết thúc màn leo lên: từ đây rồng đi theo nhân vật
local function finishChoreo(slot: Slot, choreo: MountChoreo.Choreo)
	slot.choreo, slot.goal, slot.camera = nil, nil, nil
	setRidden(slot, true)
	if not choreo.free then
		slot.blend = 0 -- rồng lướt từ chỗ đang đứng vào dưới người, không nhảy một đoạn đầu
	end
	if choreo.time < choreo.length and slot.style then
		slot.style.glide = 0.4 -- bị ngắt giữa chừng: đưa người về yên chậm và êm hơn
	end
	if choreo.variant == "Full" and choreo.time >= choreo.length then
		slot.extraState = if slot.look == "Adult" then "Roar" else "Happy"
		slot.extraUntil = clock + (if slot.look == "Adult" then 0.9 else 0.45)
	end
end

-- Một khung hình khi đang cưỡi. Trả về trạng thái cho animator
local function stepRiding(slot: Slot, root: BasePart, dt: number): string
	local choreo = slot.choreo
	if choreo then
		local mine = slot.player == Players.LocalPlayer
		local plan = MountChoreo.plan(choreo, dt)
		if plan.pulse and slot.aura then
			safely("Hào quang", slot.aura.Pulse, slot.aura)
		end
		-- máy khác thấy chủ rồng đã đi chỗ khác (bấm bỏ qua) hoặc đã đánh: cũng bỏ qua
		if not mine and (slot.breathTarget or casting(slot)) then
			MountChoreo.skip(choreo)
		elseif not mine and plan.root and (root.Position - plan.root.Position).Magnitude > 11 then
			MountChoreo.skip(choreo)
		end
		if choreo.done then
			finishChoreo(slot, choreo)
		elseif plan.pose then
			slot.pose = plan.pose
			slot.ground = plan.pose.Position
			slot.facing = flat(plan.pose.LookVector, slot.facing)
			slot.velocity = Vector3.zero
			slot.flying = false
			slot.goal, slot.goalSpeed, slot.camera = plan.root, plan.speed, plan.camera
			setRidden(slot, plan.ridden)
			slot.lead = if plan.prev then { state = plan.prev, seconds = plan.lead } else nil
			DragonFactory.try(slot.dragon, "SetBreathing", slot.breathTarget ~= nil)
			return plan.state or "Idle"
		else
			setRidden(slot, true)
		end
	end
	poseRidden(slot, root, dt)
	measureSeat(slot, dt)
	local state = riddenState(slot)
	if slot.extraState and clock < slot.extraUntil and state == "Idle" and not slot.breathTarget then
		return slot.extraState
	end
	return state
end

-- Đầu rồng nhìn đâu: đang phun thì về phía mục tiêu, rảnh thì ngó chủ
local function aimHead(slot: Slot, root: BasePart?)
	local target = slot.breathTarget
	if target then
		DragonFactory.try(slot.dragon, "SetAim", target())
	elseif casting(slot) then
		DragonFactory.try(slot.dragon, "SetAim", casting(slot))
	elseif slot.foe then
		DragonFactory.try(slot.dragon, "SetAim", slot.foe)
	elseif root and not slot.mounted and slot.look ~= "Baby" and not slot.evolution and clock - slot.movedAt > 1 and (root.Position - slot.pose.Position).Magnitude < 30 then
		DragonFactory.try(slot.dragon, "SetAim", root.Position + Vector3.new(0, 1.5, 0))
	else
		DragonFactory.try(slot.dragon, "SetAim", nil)
	end
end

-- Chiều cao chỗ ngồi so với mặt đất, để RideController giữ nhân vật đúng độ cao
function DragonController.seatHeight(key: string): number
	local slot = slots[key]
	local seat = slot and slot.groundSeat
	return if seat then seat.Y elseif slot then SEAT_GUESS[slot.look].Y else Config.Ride.SeatHeight
end

-- Cỡ rồng so với Thiếu niên, để camera và phép tránh vách tự nới ra
function DragonController.sizeOf(key: string): number
	local slot = slots[key]
	return if slot and (slot.shownLook or slot.look) == "Adult" then 1.8 else 1
end

-- Hình dáng đang hiện: "Baby" | "Youth" | "Adult"
function DragonController.lookOf(key: string): string
	local slot = slots[key]
	return if slot then slot.shownLook or slot.look else "Baby"
end

-- Màn leo lên của chính mình: nhân vật vật lý cần lướt tới đâu. nil = người chơi tự lái
function DragonController.mountPath(key: string): (CFrame?, Vector3)
	local slot = slots[key]
	if slot and slot.choreo and slot.goal then
		return slot.goal, slot.goalSpeed
	end
	return nil, Vector3.zero
end

-- Chỗ người đang được vẽ khi màn leo lên còn dở. RideController dùng khi bị ngắt giữa chừng (bấm F lại): nhân vật vật lý
-- được đặt đúng chỗ này trước khi bật khỏi rồng, nên người không bị kéo vọt đi
function DragonController.riderSpot(key: string): CFrame?
	local slot = slots[key]
	local rider = slot and slot.rider
	return if slot and slot.choreo and rider then rider.body.frame else nil
end

function DragonController.isMounting(key: string): boolean
	local slot = slots[key]
	return slot ~= nil and slot.choreo ~= nil
end

function DragonController.skipMount(key: string)
	local slot = slots[key]
	local choreo = slot and slot.choreo
	if choreo then
		MountChoreo.skip(choreo)
	end
end

function DragonController.mountCamera(key: string): MountChoreo.Camera?
	local slot = slots[key]
	return if slot and slot.choreo then slot.camera else nil
end

-- Các điểm trên thân rồng của mình, để camera không chui vào đuôi hay bờm
function DragonController.bodyPoint(key: string, u: number): (Vector3?, number)
	local slot = slots[key]
	local dragon: any = slot and slot.dragon
	if dragon and slot.ground and type(dragon.GetSpine) == "function" then
		local ok, cf, radius = pcall(dragon.GetSpine, dragon, u)
		if ok then
			return (cf :: CFrame).Position, radius
		end
	end
	return nil, 0
end

-- Điểm rồng đang phun hoặc tung chiêu tới, nil nếu không đánh. Đang cưỡi thì thân xoay theo.
function DragonController.aimPoint(key: string): Vector3?
	local slot = slots[key]
	local target = slot and slot.breathTarget
	return if target then target() elseif slot then casting(slot) else nil
end

-- Lần lên rồng sắp tới dùng màn nhảy nhanh (đang đánh mà bấm)
function DragonController.quickMount(key: string)
	local slot = slots[key]
	if slot then
		slot.quickUntil = clock + 1.5
	end
end

-- Hợp Hơi lúc cưỡi: dời rồng (kèm người cưỡi) thuần hình so với chỗ thật. nil = về chỗ cũ.
function DragonController.setStage(key: string, offset: CFrame?)
	local slot = slots[key]
	if slot then
		slot.stage, slot.stageAt = offset, clock
	end
end

function DragonController.stageOffset(key: string): Vector3
	local slot = slots[key]
	return if slot and slot.stage and slot.mounted then slot.stage.Position else Vector3.zero
end

-- Giữ mục tiêu trong tầm xoay của miệng: đầu đã ngoảnh hết cỡ mà vẫn chưa tới thì hơi thở chếch theo miệng,
-- không bao giờ bắn ngược xuyên qua thân rồng
function DragonController.reach(key: string, target: Vector3): Vector3
	local mouth = DragonController.getMouth(key)
	if not mouth then
		return target
	end
	local to = target - mouth.Position
	local distance = to.Magnitude
	if distance < 0.5 then
		return target
	end
	local angle = math.acos(math.clamp(mouth.LookVector:Dot(to / distance), -1, 1))
	local most = 0.7
	if angle <= most then
		return target
	end
	local axis = mouth.LookVector:Cross(to)
	axis = if axis.Magnitude > 1e-3 then axis.Unit else Vector3.yAxis
	return mouth.Position + CFrame.fromAxisAngle(axis, most):VectorToWorldSpace(mouth.LookVector) * math.min(distance, 30)
end

---------------------------------------------------------------- vòng lặp
local function stepSlot(slot: Slot, dt: number)
	if slot.frozenUntil and clock < slot.frozenUntil then
		return -- khựng đòn nặng: đứng hình, không cập nhật gì
	end
	local root = rootOf(slot.player)
	local mounted = root ~= nil and slot.look ~= "Baby" and slot.player:GetAttribute("Mounted") == true
	mounted = mounted and not isDown(slot.player)
	if mounted ~= slot.mounted then
		setMounted(slot, mounted, root)
	end
	local early = slot.evolution
	if mounted and early and not slot.choreo and early.dragon and clock - early.startedAt >= (if early.ascend then early.seconds else 0) then
		slot.evolution = nil -- lớn lên ngay dưới chân người cưỡi
		swapDragon(slot, early.dragon)
		AudioBridge.cue("EvolveReveal", slot.pose)
		slot.extraState, slot.extraUntil = "Roar", clock + 1.6
	end
	local state: string
	if mounted and root then
		state = stepRiding(slot, root, dt)
	else
		if root and not slot.evolution then
			place(slot, root, dt)
		end
		local evolution = slot.evolution
		if evolution then
			stepEvolution(slot, evolution)
			state = if evolution.ascend then "Roar" else "Happy"
		else
			state = followState(slot)
			if state == "Idle" and clock - slot.movedAt > 0.8 then
				measureSeat(slot, dt)
			end
		end
	end
	aimHead(slot, root)
	-- Trạng thái trước, đích sau: animator hiểu đích theo trạng thái (bàn chân hay tâm thân)
	local lead = slot.lead
	slot.lead = nil
	if lead and slot.ground and lead.seconds > 0 and lead.seconds < dt then
		-- trạng thái đổi giữa khung hình: chạy phần đầu bằng trạng thái cũ để màn diễn đúng lúc ở mọi số hình/giây
		slot.state = lead.state
		slot.dragon:SetState(lead.state)
		slot.dragon:SetTarget(slot.pose)
		slot.dragon:Update(lead.seconds)
		dt -= lead.seconds
	end
	if state ~= slot.state then
		slot.state = state
		slot.dragon:SetState(state)
	end
	if slot.ground then
		slot.dragon:SetTarget(slot.pose)
	end
	slot.dragon:Update(dt)
	if mounted and root then
		poseRider(slot, root, dt)
	else
		stepLeaving(slot, root, dt)
	end
end

-- Rồng lớn đứng chắn giữa camera và chủ thì mờ đi, đi khỏi thì hiện lại
local function stepFade(slot: Slot, eye: Vector3, dt: number)
	local dragon = slot.dragon :: any
	local hide = slot.hiddenUntil ~= nil and clock < slot.hiddenUntil and not slot.mounted
	if hide and slot.hiddenBody ~= dragon then
		slot.hiddenBody = dragon
		dropExtras(slot)
		DragonFactory.setFade(dragon, 1, false)
	elseif not hide and slot.hiddenBody then
		slot.hiddenBody = nil
		DragonFactory.setFade(dragon, slot.fade, slot.outline)
		attachExtras(slot)
	end
	if hide then
		return
	end
	slot.fadeTimer -= dt
	if slot.fadeTimer <= 0 then
		slot.fadeTimer = 0.12
		slot.fadeGoal = 0
		local mine = rootOf(Players.LocalPlayer)
		if mine and not slot.mounted and slot.look == "Adult" and not slot.evolution and type(dragon.GetSpine) == "function" and (slot.pose.Position - eye).Magnitude < 60 then
			local line = mine.Position + Vector3.new(0, 1.5, 0) - eye
			for i = 0, 8 do
				local cf: CFrame, radius: number = (dragon.GetSpine :: any)(dragon, i / 8)
				local w = math.clamp((cf.Position - eye):Dot(line) / math.max(line:Dot(line), 1), 0, 0.92)
				if (eye + line * w - cf.Position).Magnitude < radius + 1.4 then
					slot.fadeGoal = 0.78
				end
			end
		end
	end
	local before = slot.fade
	slot.fade = RideStyle.fade(slot.fade, slot.fadeGoal, 8, dt)
	if math.abs(slot.fade - slot.fadeGoal) < 0.01 then
		slot.fade = slot.fadeGoal
	end
	if slot.fade ~= before then
		DragonFactory.setFade(dragon, slot.fade, slot.outline)
	end
end

-- Cập nhật ngay danh sách rồng, dùng khi có rồng vừa tới đã thổi luôn
function DragonController.refresh()
	reconcileTimer = 0.25
	reconcile()
end

function DragonController.step(dt: number)
	clock += dt
	reconcileTimer -= dt
	if reconcileTimer <= 0 then
		DragonController.refresh()
	end
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	for _, slot in slots do
		if slot.player:GetAttribute("Mounted") == true then
			slot.mountSeen = slot.mountSeen or clock
		else
			slot.mountSeen = nil
		end
		if not slot.dragon then
			continue
		end
		local root = rootOf(slot.player)
		local distance = if root then (root.Position - eye).Magnitude else 0
		-- Rồng ở xa chỉ cập nhật khoảng 20 lần mỗi giây cho nhẹ máy
		local stepTime = dt
		if distance > Config.Client.EffectDistance then
			slot.farTime += dt
			if slot.farTime < 0.05 then
				continue
			end
			stepTime = slot.farTime
			slot.farTime = 0
		end
		local outline = slot.player == Players.LocalPlayer or distance < Config.Client.OutlineDistance
		if outline ~= slot.outline then
			slot.outline = outline
			if not slot.hiddenBody then
				DragonFactory.setFade(slot.dragon, slot.fade, outline)
			end
		end
		local lap = Perf.start()
		local ok, err = pcall(stepSlot, slot, stepTime)
		Perf.lap("thân " .. slot.look, lap)
		if not ok then
			warn(`[DBB] Rồng {slot.key} bị lỗi, chuyển sang rồng tạm: {err}`)
			swapDragon(slot, DragonFactory.placeholder(slot.element, slot.look, folder))
		end
		stepExtras(slot, stepTime, distance)
		stepFade(slot, eye, stepTime)
	end
end

---------------------------------------------------------------- cho các module khác
-- Miệng rồng; nếu rồng chưa dựng xong thì lấy tạm vị trí trước ngực chủ
function DragonController.getMouth(key: string): CFrame?
	local slot = slots[key]
	if not slot then
		return nil
	end
	if slot.dragon and slot.ground then
		local ok, result = pcall(slot.dragon.GetMouth, slot.dragon)
		if ok then
			return result
		end
	end
	local root = rootOf(slot.player)
	return if root then root.CFrame * CFrame.new(0, 0, -2) else nil
end

-- Hướng thổi khi không có mục tiêu: trước mặt rồng, bay lên xuống thì chếch theo
function DragonController.getAim(key: string): Vector3
	local slot = slots[key]
	if not slot then
		return -Vector3.zAxis
	end
	return if slot.mounted then slot.pose.LookVector else slot.facing
end

-- Vị trí chân rồng, dùng để vẽ vòng gợi ý
function DragonController.getGround(key: string): Vector3?
	local slot = slots[key]
	return if slot and slot.dragon then slot.ground else nil
end

function DragonController.setBreathTarget(key: string, getTarget: (() -> Vector3)?)
	local slot = slots[key]
	if slot then
		slot.breathTarget = getTarget
	end
end

-- Quái chủ đang nhắm (nil = thôi): rồng bước lên thế đánh trước cả khi bấm phun
function DragonController.setFoe(key: string, position: Vector3?)
	local slot = slots[key]
	if slot then
		slot.foe = position
	end
end

function DragonController.cheer(key: string, seconds: number)
	local slot = slots[key]
	if slot then
		slot.happyUntil = clock + seconds
	end
end

-- Tung chiêu: đầu ngó `point`, dáng phun trong `seconds`, giật lùi `recoil` stud
function DragonController.cast(key: string, point: Vector3, seconds: number, recoil: number)
	local slot = slots[key]
	if slot then
		slot.castUntil, slot.castPoint, slot.castAt, slot.recoil = clock + seconds, point, clock, recoil
	end
end

-- Tư thế bàn chân: chỗ rồng đứng, hoặc dưới người cưỡi (chưa cộng phần dời của Hợp Hơi). nil khi bay kèm, leo lên, tiến hóa, chưa dựng xong
function DragonController.standPose(key: string): CFrame?
	local slot = slots[key]
	if not slot or not slot.dragon or not slot.ground or slot.choreo or slot.evolution then
		return nil
	elseif slot.mounted then
		local root = rootOf(slot.player)
		return if root then root.CFrame * CFrame.new(-(slot.groundSeat or SEAT_GUESS[slot.look])) else nil
	end
	return if slot.airborne then nil else slot.pose
end

-- Ẩn cả thân, phụ kiện, hào quang, vệt bay (màn Hợp Hơi dùng bản diễn riêng). Chủ lên lưng thì tự hiện lại.
function DragonController.setHidden(key: string, hidden: boolean)
	local slot = slots[key]
	if slot then
		slot.hiddenUntil = if hidden then clock + 4 else nil
	end
end

-- Khựng đòn nặng: chỉ rồng này đứng hình
function DragonController.freeze(key: string, seconds: number)
	local slot = slots[key]
	if slot then
		slot.frozenUntil = clock + seconds
	end
end

return DragonController
