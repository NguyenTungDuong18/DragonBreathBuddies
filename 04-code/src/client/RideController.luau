--!strict
-- RideController: cưỡi rồng của chính mình. Nhân vật là vật thể vật lý duy nhất, máy này điều khiển nó;
-- rồng và camera chỉ đi theo nhân vật nên ba thứ không bao giờ lệch nhau.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.DBB.Config)
local GrowthRules = require(ReplicatedStorage.DBB.GrowthRules)
local Remotes = require(ReplicatedStorage.DBB.Remotes)
local ZoneRules = require(ReplicatedStorage.DBB.ZoneRules)
local DragonController = require(script.Parent.DragonController)
local FlightModel = require(script.Parent.FlightModel)
local Ground = require(script.Parent.Ground)

local RideController = {}

type Ride = {
	character: Model,
	humanoid: Humanoid,
	root: BasePart,
	attachment: Attachment,
	mover: LinearVelocity,
	turner: AlignOrientation,
	model: FlightModel.State,
	minZoom: number,
	guided: boolean, -- màn leo lên đang đưa nhân vật tới chỗ cưỡi
	lift: number, -- từ HumanoidRootPart xuống bàn chân lúc đứng
	zoomGoal: number, -- khoảng lùi camera tối thiểu khi cưỡi
	zoomNow: number,
	first: boolean,
}

local player = Players.LocalPlayer
local myKey = "p" .. player.UserId
local ride: Ride? = nil
-- Cú bật khỏi lưng rồng trên mặt đất: ta tự tính đường bay (đúng theo thời gian, không phụ thuộc số hình/giây) và đặt nhân vật mỗi khung
type Hop = { root: BasePart, humanoid: Humanoid, mover: LinearVelocity, turner: AlignOrientation, attachment: Attachment, position: Vector3, velocity: Vector3, fall: number, lift: number, yaw: number, time: number }
local hop: Hop? = nil
local LAND_BRAKE = 150 -- stud/s² hãm khi sắp chạm đất lúc bật khỏi rồng
local MountChoreo = require(script.Parent.Rider.MountChoreo)
local GLIDE_TIME = 20
local gliding = 0 -- thời gian còn rơi nhẹ sau khi xuống rồng giữa trời
local hopping = 0 -- giây kể từ lúc bật khỏi lưng rồng, 0 = không
local hopSpeed, hopFall = 0, 0
local wasClimbing = false
local wasMoving = false
local jumpAsked = -1 -- lần cuối có yêu cầu nhảy (nút cảm ứng)
local touchDown = false
local lastAsk = -1
local nearZone: ZoneRules.Zone? = nil
local override: Vector3? = nil -- lướt: ghi đè vận tốc bay vài phần giây

local function unlocked(zoneId: string): boolean
	return player:GetAttribute("Zone_" .. zoneId) == true
end

function RideController.isRiding(): boolean
	return ride ~= nil
end

function RideController.canRide(): boolean
	local stage = player:GetAttribute("Stage")
	return type(stage) == "string" and GrowthRules.canRide(stage)
end

-- Cho DragonController và camera: vận tốc êm, không phải vận tốc đo từ vật lý
function RideController.info(): { velocity: Vector3, flying: boolean, yawRate: number }?
	local current = ride
	if not current then
		return nil
	end
	return { velocity = current.model.velocity, flying = current.model.flying, yawRate = current.model.yawRate }
end

function RideController.zoneNearby(): ZoneRules.Zone?
	return nearZone
end

function RideController.toggle()
	local now = os.clock()
	if now - lastAsk < 0.35 then
		return -- tránh nhấn đúp
	end
	lastAsk = now
	Remotes.get("Mount"):FireServer(ride == nil)
end

-- Predict.step đặt khi đang lướt lúc cưỡi, nil để trả quyền lái
function RideController.setOverride(velocity: Vector3?)
	override = velocity
end

function RideController.setTouchDown(on: boolean)
	touchDown = on
end

-- Trong màn leo lên nhân vật được đặt thẳng tới chỗ cưỡi nên tạm không va chạm: vướng đá, tinh thể giữa đường thì vật lý đẩy lại làm rung
local ghosted: { BasePart }? = nil
local function ghost(character: Model?, on: boolean)
	if on and character and not ghosted then
		local list: { BasePart } = {}
		for _, part in character:GetDescendants() do
			if part:IsA("BasePart") and part.CanCollide then
				part.CanCollide = false
				table.insert(list, part)
			end
		end
		ghosted = list
	elseif not on and ghosted then
		for _, part in ghosted do
			part.CanCollide = true
		end
		ghosted = nil
	end
end

local function endHop(landed: boolean)
	local h = hop
	if not h then
		return
	end
	hop = nil
	h.mover:Destroy()
	h.turner:Destroy()
	h.attachment:Destroy()
	if landed and h.root.Parent and h.humanoid.Health > 0 then
		h.humanoid.AutoRotate = true
		h.root.AssemblyLinearVelocity = Vector3.zero
		h.humanoid:ChangeState(Enum.HumanoidStateType.Running)
	end
end

local function start(character: Model, humanoid: Humanoid, root: BasePart)
	endHop(false)
	local attachment = Instance.new("Attachment")
	attachment.Name = "DBBRide"
	attachment.Parent = root
	local mover = Instance.new("LinearVelocity")
	mover.Attachment0 = attachment
	mover.RelativeTo = Enum.ActuatorRelativeTo.World
	mover.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	mover.ForceLimitsEnabled = false
	mover.VectorVelocity = Vector3.zero
	mover.Parent = root
	local turner = Instance.new("AlignOrientation")
	turner.Mode = Enum.OrientationAlignmentMode.OneAttachment
	turner.Attachment0 = attachment
	turner.MaxTorque = math.huge
	turner.Responsiveness = 200
	turner.CFrame = root.CFrame.Rotation
	turner.Parent = root

	humanoid.AutoRotate = false
	humanoid:ChangeState(Enum.HumanoidStateType.Physics)
	local look = root.CFrame.LookVector
	-- chiều cao đứng của nhân vật (từ HumanoidRootPart xuống đất): R15 tính theo Humanoid cho đúng chỗ Humanoid sẽ đặt lại khi đáp
	-- (đo từ mặt đất lúc mount hay lệch vì đang đi dốc); R6 thì đo, không đo được thì 3
	local lift = 3
	if humanoid.RigType == Enum.HumanoidRigType.R15 then
		lift = humanoid.HipHeight + root.Size.Y / 2
	else
		local floor = Ground.below(root.Position, 6)
		if floor and root.Position.Y - floor > 1.8 and root.Position.Y - floor < 6 then
			lift = root.Position.Y - floor
		end
	end
	local new: Ride = {
		character = character,
		humanoid = humanoid,
		root = root,
		attachment = attachment,
		mover = mover,
		turner = turner,
		model = FlightModel.new(math.atan2(-look.X, -look.Z), root.AssemblyLinearVelocity),
		minZoom = player.CameraMinZoomDistance,
		guided = false,
		lift = lift,
		zoomGoal = 0,
		zoomNow = 0,
		first = true,
	}
	-- lùi ra để thấy cả con rồng; rồng lớn thì lùi xa hơn
	-- (nâng dần trong step: đặt một phát thì camera của Roblox bị bật ra xa trong một khung hình)
	new.zoomGoal = math.min(if DragonController.sizeOf(myKey) > 1 then 21 else 13, player.CameraMaxZoomDistance)
	local camera = Workspace.CurrentCamera
	new.zoomNow = if camera then math.clamp((camera.CFrame.Position - camera.Focus.Position).Magnitude, 0, new.zoomGoal) else new.zoomGoal
	-- Lên rồng khi đang ở trên cao (vừa rời rồng giữa trời) thì bay tiếp ngay
	wasClimbing = true
	wasMoving = true
	gliding = 0
	hopping = 0
	ride = new
end

local function stop()
	local current = ride
	if not current then
		return
	end
	ride = nil
	nearZone = nil
	player.CameraMinZoomDistance = current.minZoom
	ghost(nil, false)
	local alive = current.character.Parent ~= nil and current.humanoid.Health > 0
	if alive then
		-- Đứng thẳng lại rồi bật ra. Bị ngắt giữa màn leo lên thì bắt đầu từ đúng chỗ người đang được vẽ
		local seen = DragonController.riderSpot(myKey)
		local at = if seen then seen.Position else current.root.Position
		local _, yaw = (if seen then seen else current.root.CFrame):ToOrientation()
		current.root.CFrame = CFrame.new(at) * CFrame.Angles(0, yaw, 0)
		-- bật sang một bên: Thiếu niên trượt xuống sườn, Trưởng thành lộn nhào ra trước
		local kind = if DragonController.sizeOf(myKey) > 1 then "Adult" else "Youth"
		local turn = CFrame.Angles(0, yaw, 0)
		local wall = Ground.wall(current.root.Position, turn:VectorToWorldSpace(Vector3.new(-9, 0, 0)))
		local push, fall = MountChoreo.hop(kind, if wall then 1 else -1)
		local along = current.model.velocity * 0.5
		push = turn:VectorToWorldSpace(push)
		local launch = Vector3.new(along.X + push.X, math.max(along.Y, 0) * 0.4 + push.Y, along.Z + push.Z)
		if Ground.below(current.root.Position, 14) then
			-- gần đất: giữ lại bộ đẩy (vận tốc 0) và tự đưa nhân vật đi theo đường bay đã tính
			current.mover.VectorVelocity = Vector3.zero
			current.root.AssemblyLinearVelocity = Vector3.zero
			current.turner.CFrame = CFrame.Angles(0, yaw, 0)
			hop = { root = current.root, humanoid = current.humanoid, mover = current.mover, turner = current.turner, attachment = current.attachment, position = current.root.Position, velocity = launch, fall = fall, lift = current.lift, yaw = yaw, time = 0 }
			gliding = 0
			return
		end
		current.humanoid.AutoRotate = true
		current.root.AssemblyLinearVelocity = launch
		hopping, hopSpeed, hopFall = 1e-3, push.Y, fall
		current.humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
		gliding = GLIDE_TIME
	end
	current.mover:Destroy()
	current.turner:Destroy()
	current.attachment:Destroy()
end

-- Mặt đất mà Humanoid sẽ đứng lên (mọi vật va chạm được, trừ chính nhân vật và rồng), khác Ground.below chỉ tính sân/đảo/địa hình:
-- đáp theo mặt này thì Humanoid không phải kéo nhân vật xuống thêm khi trả quyền điều khiển
local walkParams = RaycastParams.new()
walkParams.FilterType = Enum.RaycastFilterType.Exclude
walkParams.IgnoreWater = true
walkParams.RespectCanCollide = true -- hạt, hiệu ứng không va chạm thì bỏ qua
local function walkFloor(h: Hop, from: Vector3, depth: number): number?
	local ignore: { Instance } = { h.root.Parent :: Instance }
	local dragons = Workspace:FindFirstChild("DBBDragons")
	if dragons then
		table.insert(ignore, dragons)
	end
	walkParams.FilterDescendantsInstances = ignore
	local hit = Workspace:Raycast(from, Vector3.new(0, -depth, 0), walkParams)
	return if hit then hit.Position.Y else nil
end

-- Một khung hình của cú bật khỏi rồng: tích phân đúng (vị trí và vận tốc theo công thức rơi), vách thì trượt, chạm đất thì trả quyền cho người chơi
local function stepHop(h: Hop, dt: number)
	if not h.root.Parent or h.humanoid.Health <= 0 then
		endHop(false)
		return
	end
	dt = math.min(dt, 0.05)
	h.time += dt
	local v = h.velocity
	local move = Vector3.new(v.X * dt, v.Y * dt - 0.5 * h.fall * dt * dt, v.Z * dt)
	local next = h.position + move
	local wall = Ground.wall(h.position, Vector3.new(move.X, 0, move.Z))
	if wall and wall.distance < Vector3.new(move.X, 0, move.Z).Magnitude + 0.3 then
		local n = Vector3.new(wall.normal.X, 0, wall.normal.Z).Unit
		v -= n * math.min(v:Dot(n), 0) -- trượt dọc vách
		move = Vector3.new(v.X * dt, move.Y, v.Z * dt)
		next = h.position + move
	end
	local vy = math.max(v.Y - h.fall * dt, -Config.Ride.FallSpeed)
	local floor = walkFloor(h, next + Vector3.new(0, 3, 0), 3 + h.lift + 8)
	if floor and vy < 0 then
		-- đáp mềm: gần mặt đất thì vận tốc rơi bị giới hạn theo quãng còn lại (hãm đều khoảng 150 stud/s²), như đầu gối hấp thụ cú đáp
		local dist = math.max(next.Y - h.lift - floor, 0)
		vy = math.max(vy, -math.sqrt(2 * LAND_BRAKE * dist + 64))
		next = Vector3.new(next.X, h.position.Y + (v.Y + vy) / 2 * dt, next.Z) -- vận tốc đổi đều trong khung hình: vị trí không lệch theo số hình/giây
		if dist < 2 then
			-- đà đi ngang cũng chùng dần trong 2 stud cuối, không khựng lại một khung
			local slow = math.exp(-dt * 8 * (1 - dist / 2))
			v = Vector3.new(v.X * slow, v.Y, v.Z * slow)
		end
	end
	h.velocity = Vector3.new(v.X, vy, v.Z)
	local landed = floor ~= nil and h.time > 0.1 and vy <= 0 and next.Y - h.lift <= floor + 0.05
	if landed and floor then
		-- dừng đúng điểm chạm trong khung hình, không phụ thuộc số hình/giây
		local before = h.position.Y - h.lift - floor
		local after = next.Y - h.lift - floor
		local f = math.clamp(before / math.max(before - after, 1e-6), 0, 1)
		local at = h.position:Lerp(next, f)
		next = Vector3.new(at.X, floor + h.lift, at.Z)
	end
	h.position = next
	h.root.AssemblyLinearVelocity = Vector3.zero
	h.root.CFrame = CFrame.new(next) * CFrame.Angles(0, h.yaw, 0)
	if landed or h.time > 2.5 then
		endHop(true)
	end
end

local function readInput(current: Ride, now: number): FlightModel.Input
	local camera = Workspace.CurrentCamera
	local typing = UserInputService:GetFocusedTextBox() ~= nil
	local function key(code: Enum.KeyCode): boolean
		return not typing and UserInputService:IsKeyDown(code)
	end
	local function pad(code: Enum.KeyCode): boolean
		return UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, code)
	end
	local climb = key(Enum.KeyCode.Space) or pad(Enum.KeyCode.ButtonA) or current.humanoid.Jump or now - jumpAsked < 0.12
	local jump = climb and not wasClimbing
	wasClimbing = climb
	local breath = DragonController.breathPoint(myKey)
	return {
		face = if breath then breath - current.root.Position else nil,
		move = current.humanoid.MoveDirection,
		look = if camera then camera.CFrame.LookVector else current.root.CFrame.LookVector,
		climb = climb,
		descend = touchDown or key(Enum.KeyCode.C) or pad(Enum.KeyCode.ButtonL2), -- ButtonB giờ là lướt
		jump = jump,
	}
end

local function readEnv(current: Ride): FlightModel.Env
	local position = current.root.Position
	local velocity = current.model.velocity
	local size = DragonController.sizeOf(myKey)
	-- Dò mặt đất ở dưới chân và hơi về phía trước để leo dốc êm
	local groundY: number? = nil
	local ahead = Vector3.new(velocity.X, 0, velocity.Z) * 0.12
	for _, offset in { Vector3.zero, ahead } do
		local y = Ground.below(position + offset, 60)
		if y then
			groundY = math.max(groundY or -math.huge, y)
		end
	end
	local wall: { normal: Vector3, distance: number }? = nil
	if velocity.Magnitude > 4 then
		wall = Ground.wall(position, velocity.Unit * (6 * size + velocity.Magnitude * 0.25))
	end
	nearZone = nil
	return {
		size = size,
		position = position,
		actual = current.root.AssemblyLinearVelocity,
		groundY = groundY,
		seatHeight = DragonController.seatHeight(myKey),
		wall = wall,
		steer = function(x: number, z: number, vx: number, vz: number): (number, number)
			local nx, nz, zone = ZoneRules.steer(x, z, vx, vz, Config.Zones, unlocked, Config.World.Radius)
			nearZone = zone or nearZone
			return nx, nz
		end,
	}
end

local function stepGlide(dt: number)
	gliding -= dt
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	-- Vài khung đầu FloorMaterial còn là giá trị cũ nên chưa tin được
	local landed = humanoid and gliding < GLIDE_TIME - 0.4 and humanoid.FloorMaterial ~= Enum.Material.Air
	if not root or not root:IsA("BasePart") or landed then
		gliding, hopping = 0, 0
		return
	end
	local velocity = root.AssemblyLinearVelocity
	if hopping > 0 then
		-- nửa giây đầu tự tính độ cao: rơi chậm hơn trọng lực thường để kịp lộn nhào
		hopping += dt
		hopSpeed = math.max(hopSpeed - hopFall * dt, -Config.Ride.FallSpeed)
		root.AssemblyLinearVelocity = Vector3.new(velocity.X, hopSpeed, velocity.Z)
		if hopping > 1 then
			hopping = 0
		end
		return
	end
	if velocity.Y < -Config.Ride.FallSpeed then
		root.AssemblyLinearVelocity = Vector3.new(velocity.X, -Config.Ride.FallSpeed, velocity.Z)
	end
end

-- Trong màn leo lên: nhân vật lướt tới chỗ cưỡi. Nhấn nhảy hoặc đi thì bỏ qua ngay.
local function stepGuided(current: Ride, goal: CFrame, speed: Vector3)
	current.guided = true
	ghost(current.character, true)
	local input = readInput(current, os.clock())
	local moving = input.move.Magnitude > 0.2
	if input.jump or (moving and not wasMoving) then
		DragonController.skipMount(myKey)
		wasClimbing = false -- cú nhảy này cũng là lệnh cất cánh
	end
	wasMoving = moving
	-- Đặt thẳng nhân vật vào đúng chỗ của màn diễn mỗi khung hình, vận tốc 0: vật lý không dịch thêm chút nào giữa lúc ta đo và lúc vẽ,
	-- nên dáng người (tính theo chỗ nhân vật) khớp từng khung, không rung ở bất kỳ số hình/giây nào
	current.model.velocity = Vector3.zero
	current.mover.VectorVelocity = Vector3.zero
	current.root.AssemblyLinearVelocity = Vector3.zero
	current.root.AssemblyAngularVelocity = Vector3.zero
	current.turner.CFrame = goal.Rotation
	current.root.CFrame = goal
end

function RideController.init()
	UserInputService.JumpRequest:Connect(function()
		jumpAsked = os.clock()
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and (input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.ButtonL3) then
			RideController.toggle()
		end
	end)
end

-- Chạy TRƯỚC DragonController trong cùng một khung hình
function RideController.step(dt: number)
	local flying = hop
	if flying then
		stepHop(flying, dt)
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local alive = humanoid ~= nil and humanoid.Health > 0 and root ~= nil
	local downUntil = player:GetAttribute("DownUntil")
	local downed = type(downUntil) == "number" and downUntil > Workspace:GetServerTimeNow()
	local wanted = player:GetAttribute("Mounted") == true and alive and not downed
	local current = ride
	if current and (not wanted or current.character ~= character) then
		stop()
		current = nil
	end
	if not current then
		if wanted and character and humanoid and root and root:IsA("BasePart") then
			start(character, humanoid, root)
			current = ride
		elseif gliding > 0 then
			stepGlide(dt)
		end
	end
	if not current then
		return
	end
	if current.zoomNow < current.zoomGoal then
		current.zoomNow = math.min(current.zoomGoal, current.zoomNow + 12 * dt)
		player.CameraMinZoomDistance = current.zoomNow
	end
	if current.humanoid:GetState() ~= Enum.HumanoidStateType.Physics then
		current.humanoid:ChangeState(Enum.HumanoidStateType.Physics)
	end
	if current.first then
		current.first = false -- khung đầu: chờ DragonController chọn màn leo lên
		current.mover.VectorVelocity = Vector3.zero
		return
	end
	local goal, speed = DragonController.mountPath(myKey)
	if goal then
		stepGuided(current, goal, speed)
		return
	elseif current.guided then
		-- màn leo lên vừa xong: người chơi cầm lái từ đúng tư thế này
		current.guided = false
		ghost(nil, false)
		local look = current.root.CFrame.LookVector
		current.model = FlightModel.new(math.atan2(-look.X, -look.Z), Vector3.zero)
	end
	FlightModel.step(current.model, readInput(current, os.clock()), readEnv(current), dt)
	current.mover.VectorVelocity = override or current.model.velocity
	current.turner.CFrame = FlightModel.rotation(current.model)
end

return RideController
