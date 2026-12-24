--!strict
-- RideController: cưỡi rồng của chính mình. Nhân vật là vật thể vật lý duy nhất, máy này điều khiển nó;
-- rồng và camera chỉ đi theo nhân vật nên ba thứ không bao giờ lệch nhau.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.DBB.Config)
local FusionRules = require(ReplicatedStorage.DBB.FusionRules)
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
	first: boolean,
}

local player = Players.LocalPlayer
local myKey = FusionRules.dragonKey(player.UserId)
local ride: Ride? = nil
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

function RideController.setTouchDown(on: boolean)
	touchDown = on
end

local function start(character: Model, humanoid: Humanoid, root: BasePart)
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
		first = true,
	}
	-- lùi ra để thấy cả con rồng; rồng lớn thì lùi xa hơn
	player.CameraMinZoomDistance = math.min(if DragonController.sizeOf(myKey) > 1 then 21 else 13, player.CameraMaxZoomDistance)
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
	current.mover:Destroy()
	current.turner:Destroy()
	current.attachment:Destroy()
	if current.character.Parent and current.humanoid.Health > 0 then
		current.humanoid.AutoRotate = true
		-- Đứng thẳng lại rồi rơi tự do
		local _, yaw = current.root.CFrame:ToOrientation()
		current.root.CFrame = CFrame.new(current.root.Position) * CFrame.Angles(0, yaw, 0)
		-- bật sang một bên: Thiếu niên trượt xuống sườn, Trưởng thành lộn nhào ra trước
		local kind = if DragonController.sizeOf(myKey) > 1 then "Adult" else "Youth"
		local turn = CFrame.Angles(0, yaw, 0)
		local wall = Ground.wall(current.root.Position, turn:VectorToWorldSpace(Vector3.new(-9, 0, 0)))
		local push, fall = MountChoreo.hop(kind, if wall then 1 else -1)
		local along = current.model.velocity * 0.5
		push = turn:VectorToWorldSpace(push)
		current.root.AssemblyLinearVelocity = Vector3.new(along.X + push.X, math.max(along.Y, 0) * 0.4 + push.Y, along.Z + push.Z)
		hopping, hopSpeed, hopFall = 1e-3, push.Y, fall
		current.humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
		gliding = GLIDE_TIME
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
		descend = touchDown or key(Enum.KeyCode.C) or pad(Enum.KeyCode.ButtonB),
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
	local input = readInput(current, os.clock())
	local moving = input.move.Magnitude > 0.2
	if input.jump or (moving and not wasMoving) then
		DragonController.skipMount(myKey)
		wasClimbing = false -- cú nhảy này cũng là lệnh cất cánh
	end
	wasMoving = moving
	local velocity = speed + (goal.Position - current.root.Position) * 9
	if velocity.Magnitude > 42 then
		velocity = velocity.Unit * 42
	end
	current.model.velocity = Vector3.zero
	current.mover.VectorVelocity = velocity
	current.turner.CFrame = goal.Rotation
end

function RideController.init()
	UserInputService.JumpRequest:Connect(function()
		jumpAsked = os.clock()
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and (input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.ButtonY) then
			RideController.toggle()
		end
	end)
end

-- Chạy TRƯỚC DragonController trong cùng một khung hình
function RideController.step(dt: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local alive = humanoid ~= nil and humanoid.Health > 0 and root ~= nil
	local wanted = player:GetAttribute("Mounted") == true and alive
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
		local look = current.root.CFrame.LookVector
		current.model = FlightModel.new(math.atan2(-look.X, -look.Z), Vector3.zero)
	end
	FlightModel.step(current.model, readInput(current, os.clock()), readEnv(current), dt)
	current.mover.VectorVelocity = current.model.velocity
	current.turner.CFrame = FlightModel.rotation(current.model)
end

return RideController
