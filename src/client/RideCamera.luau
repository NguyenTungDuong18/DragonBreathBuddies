--!strict
-- RideCamera: mở rộng góc nhìn theo tốc độ, nghiêng nhẹ khi rẽ, lùi ra cho thấy trọn rồng lớn, xoay theo màn leo lên
-- rồng, và cận cảnh lúc rồng tiến hóa. Không bao giờ chui vào thân rồng, bờm hay vách đá.
-- Chạy sau script camera của Roblox. "Giảm hiệu ứng" thì không nghiêng, không đổi góc nhìn, không cận cảnh.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DBB.Config)
local FusionRules = require(ReplicatedStorage.DBB.FusionRules)
local CinemaCamera = require(script.Parent.CinemaCamera)
local DragonController = require(script.Parent.DragonController)
local Ground = require(script.Parent.Ground)
local Perf = require(script.Parent.Perf)
local RideController = require(script.Parent.RideController)
local Settings = require(script.Parent.Settings)

local RideCamera = {}

local BASE_FOV, EXTRA_FOV = 70, 14
local MAX_BANK = math.rad(15)

local myKey = FusionRules.dragonKey(Players.LocalPlayer.UserId)
local fov, bank, bankRate = BASE_FOV, 0, 0
local kick, wasFast = 0, false -- cú giật góc nhìn khi vọt nhanh
local pull, lift, dodge = 0, 0, 0 -- lùi, nâng, tránh thân rồng (stud)
local steering = false -- màn leo lên đang xoay camera
local lastLook: Vector3? = nil
local changedFov = false
type CloseUp = {
	focus: () -> Vector3,
	startedAt: number,
	seconds: number,
	size: number,
	away: Vector3?, -- hướng từ tâm ra camera, nil = giữ phía camera đang đứng
	distance: number,
	still: (() -> boolean)?, -- trả false thì nhả camera sớm
}
local closeUp: CloseUp? = nil
local mountSide = 1 -- quay màn leo lên từ bên nào của rồng
local mounting = false
local clean: CFrame? = nil

-- Trả khung hình gốc trước khi script camera chạy, để góc nhìn của người chơi không bị trôi
local function restore()
	local camera = Workspace.CurrentCamera
	if camera and clean then
		camera.CFrame = clean :: CFrame
	end
	clean = nil
	if not camera then
		return
	end
	-- Màn leo lên: xoay dần góc nhìn tới sau lưng rồng. Script camera của Roblox giữ hướng này làm hướng mới.
	-- Người chơi tự xoay camera thì thôi ngay.
	local shot = DragonController.mountCamera(myKey)
	if not shot or Settings.reduced() then
		steering, lastLook = false, nil
		return
	end
	local look = camera.CFrame.LookVector
	local last = lastLook
	if last == nil then
		steering = true
	elseif look:Dot(last) < 0.99985 then
		steering = false
	end
	if steering then
		local yaw = math.atan2(-look.X, -look.Z)
		local want = math.atan2(-shot.look.X, -shot.look.Z)
		local delta = (want - yaw + math.pi) % (2 * math.pi) - math.pi
		local turn = math.clamp(delta * 2.6, -1.9, 1.9) * shot.weight / 60
		local position = camera.CFrame.Position
		camera.CFrame = CFrame.Angles(0, turn, 0) * camera.CFrame.Rotation + position
	end
	lastLook = camera.CFrame.LookVector
end

local function approach(now: number, goal: number, rate: number, dt: number): number
	return goal + (now - goal) * math.exp(-rate * dt)
end

-- Dời camera ra sau và lên trên, chừa vách đá, nâng lên khi sắp chạm thân rồng
local function frameDragon(camera: Camera, dt: number, info: { velocity: Vector3, flying: boolean, yawRate: number }?)
	local size = DragonController.sizeOf(myKey)
	local shot = DragonController.mountCamera(myKey)
	local wantPull, wantLift = 0, 0
	if shot then
		wantPull, wantLift = shot.pull * shot.weight, shot.up * shot.weight
	elseif info and size > 1 then
		-- rồng lớn: bay thì nhìn từ cao xuống lưng rồng, lơ lửng thì hạ thấp cho oai
		local speed = info.velocity.Magnitude
		wantPull = if speed > 32 then 13 else 10
		wantLift = if not info.flying then 5 elseif speed > 8 then 6 else 1.5
	end
	pull, lift = approach(pull, wantPull, 2.6, dt), approach(lift, wantLift, 2.2, dt)
	if not info and pull < 0.05 and math.abs(lift) < 0.05 then
		dodge = 0
		return
	end
	local base = camera.CFrame
	clean = base
	local aim = camera.Focus.Position
	local offset = -base.LookVector * pull + Vector3.yAxis * (lift + dodge)
	-- có vách đá phía sau thì chỉ lùi tới sát vách
	local length = offset.Magnitude
	if length > 0.1 then
		local wall = Ground.wall(base.Position, offset)
		if wall then
			offset *= math.clamp((wall.distance - 1) / length, 0, 1)
		end
	end
	local position = base.Position + offset
	local floor = Ground.below(position + Vector3.new(0, 3, 0), 6)
	if floor and position.Y < floor + 1.2 then
		position = Vector3.new(position.X, floor + 1.2, position.Z)
	end
	-- đuôi hay bờm tới gần camera thì camera nhích lên trước khi chạm
	local need = 0
	if info then
		for i = 0, 10 do
			local point, radius = DragonController.bodyPoint(myKey, i / 10)
			if point then
				local clear = radius + (if i <= 2 then 4.5 else 2.6) * (if size > 1 then 1.2 else 1)
				local away = position - Vector3.yAxis * dodge - point
				local side = math.sqrt(away.X * away.X + away.Z * away.Z)
				if side < clear and math.abs(away.Y) < clear * 1.6 then
					need = math.max(need, math.sqrt(clear * clear - side * side) - away.Y)
				end
			end
		end
	end
	dodge = approach(dodge, math.min(need, 9), if need > dodge then 9 else 2.5, dt)
	-- Camera nâng lên thì cúi xuống theo, để người cưỡi vẫn ở giữa màn hình chứ không tụt xuống dưới các nút
	local rise = math.clamp((lift + dodge) / 4, 0, 1)
	local toAim = aim - position
	if rise > 0 and toAim.Magnitude > 4 then
		camera.CFrame = (base.Rotation + position):Lerp(CFrame.lookAt(position, aim), rise * 0.85)
	else
		camera.CFrame = base.Rotation + position
	end
end

-- Màn leo lên: quay ngang hông rồng để thấy trọn người và rồng, rồi trả về sau lưng
local function frameMount(camera: Camera)
	local shot = DragonController.mountCamera(myKey)
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local neck = DragonController.bodyPoint(myKey, 0.22)
	if not shot or not neck or not root or not root:IsA("BasePart") then
		mounting = false
		return
	end
	clean = clean or camera.CFrame
	local side = shot.look:Cross(Vector3.yAxis)
	if not mounting then
		mounting = true
		mountSide = if side:Dot(camera.CFrame.Position - neck) >= 0 then 1 else -1
	end
	local big = DragonController.sizeOf(myKey) > 1
	local aim = root.Position:Lerp(neck, 0.5) + Vector3.new(0, if big then 1.5 else 0.6, 0)
	local offset = (side * mountSide + shot.look * 0.45).Unit * (if big then 23 else 12) + Vector3.new(0, if big then 5 else 3, 0)
	local wall = Ground.wall(aim, offset)
	if wall then
		offset *= math.clamp((wall.distance - 1) / offset.Magnitude, 0.35, 1)
	end
	camera.CFrame = camera.CFrame:Lerp(CFrame.lookAt(aim + offset, aim), shot.weight)
end

local function applyCloseUp(camera: Camera): boolean
	local shot = closeUp
	if not shot then
		return false
	end
	local t = os.clock() - shot.startedAt
	if shot.still and t < shot.seconds - 0.7 and not shot.still() then
		shot.seconds = t + 0.7
	end
	if t >= shot.seconds then
		closeUp = nil
		return false
	end
	local w = math.clamp(t / 0.6, 0, 1) * math.clamp((shot.seconds - t) / 0.7, 0, 1)
	w = w * w * (3 - 2 * w)
	local focus = shot.focus()
	local base = camera.CFrame
	clean = base
	local away = shot.away or Vector3.new(base.Position.X - focus.X, 0, base.Position.Z - focus.Z)
	away = if away.Magnitude > 0.5 then away.Unit else Vector3.zAxis
	local side = away:Cross(Vector3.yAxis)
	-- lên Trưởng thành thì lùi xa để thấy trọn thân mới (attribute Stage có thể tới sau sự kiện một nhịp)
	local grown = not shot.away and Players.LocalPlayer:GetAttribute("Stage") == "Adult"
	shot.size = approach(shot.size, if grown then 2 else 1, 4, 1 / 60)
	local size = shot.size
	local reach = shot.distance * size
	local offset = away * reach + side * math.sin(t * 0.5) * 0.35 * reach + Vector3.new(0, 0.35 * reach, 0)
	local eye = focus + Vector3.new(0, 2.5, 0)
	local wall = Ground.wall(eye, offset)
	if wall then
		offset *= math.clamp((wall.distance - 1) / offset.Magnitude, 0.4, 1)
	end
	local position = focus + offset
	camera.CFrame = base:Lerp(CFrame.lookAt(position, focus + Vector3.new(0, 2.5 * size * size, 0)), w)
	return true
end

local function apply(dt: number)
	local lap = Perf.start()
	local camera = Workspace.CurrentCamera
	if not camera or applyCloseUp(camera) then
		return
	end
	local info = RideController.info()
	local reduced = Settings.reduced()
	local wantFov, wantBank = BASE_FOV, 0
	if not reduced then
		frameDragon(camera, dt, info)
		frameMount(camera)
	else
		pull, lift, dodge = 0, 0, 0
	end
	local fast = info ~= nil and info.velocity.Magnitude > 34
	if fast and not wasFast then
		kick = if DragonController.sizeOf(myKey) > 1 then 8 else 5
	end
	wasFast = fast
	kick = approach(kick, 0, 2.2, dt)
	if info and not reduced then
		local ratio = math.clamp(info.velocity.Magnitude / Config.Ride.FlySpeed, 0, 1.1)
		wantFov += EXTRA_FOV * ratio ^ 1.6 + kick
		wantBank = math.clamp(info.yawRate * 0.13, -1, 1) * MAX_BANK * 0.8 * math.min(1, ratio * 1.4)
	end
	fov += (wantFov - fov) * (1 - math.exp(-3.5 * dt))
	local h = math.min(dt, 1 / 30)
	bankRate += ((wantBank - bank) * 40 - bankRate * 9.5) * h
	bank = math.clamp(bank + bankRate * h, -MAX_BANK, MAX_BANK)
	if reduced then
		bank, bankRate = 0, 0
	end
	if math.abs(bank) > 1e-4 then
		camera.CFrame *= CFrame.Angles(0, 0, bank) -- chỉ lăn quanh trục nhìn nên hướng nhìn không đổi
	end
	Perf.lap("camera", lap)
	if not CinemaCamera.isActive() then
		if math.abs(fov - BASE_FOV) > 0.05 then
			camera.FieldOfView = fov
			changedFov = true
		elseif changedFov then
			camera.FieldOfView = BASE_FOV
			changedFov = false
		end
	end
end

function RideCamera.init()
	RunService:BindToRenderStep("DBB_RideCamRestore", Enum.RenderPriority.Camera.Value - 1, restore)
	RunService:BindToRenderStep("DBB_RideCam", Enum.RenderPriority.Camera.Value + 3, apply)
end

function RideCamera.showCloseUp(focus: () -> Vector3, seconds: number, away: Vector3?, distance: number?, still: (() -> boolean)?)
	-- đang cưỡi thì hướng nhìn là tay lái, không giành camera
	if not Settings.reduced() and not RideController.isRiding() then
		closeUp = {
			focus = focus,
			startedAt = os.clock(),
			seconds = seconds,
			size = 1,
			away = away,
			distance = distance or 17,
			still = still,
		}
	end
end

return RideCamera
