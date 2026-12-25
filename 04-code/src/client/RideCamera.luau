--!strict
-- RideCamera: mở rộng góc nhìn theo tốc độ, nghiêng nhẹ khi rẽ, lùi ra cho thấy trọn rồng lớn, xoay theo màn leo lên
-- rồng, và cận cảnh lúc rồng tiến hóa. Không bao giờ chui vào thân rồng, bờm hay vách đá.
-- Độ nhạy camera và đảo trục dọc khi bay cũng ở đây: mọi kiểu nhập (chuột, chạm, tay cầm) đều đi qua script camera của Roblox.
-- Chạy sau script camera của Roblox. "Giảm hiệu ứng" thì không nghiêng, không đổi góc nhìn, không cận cảnh.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BambooLayout = require(ReplicatedStorage.DBB.BambooLayout)
local Config = require(ReplicatedStorage.DBB.Config)
local CinemaCamera = require(script.Parent.CinemaCamera)
local DragonController = require(script.Parent.DragonController)
local FlightModel = require(script.Parent.FlightModel)
local Ground = require(script.Parent.Ground)
local MobView = require(script.Parent.Combat.MobView)
local Perf = require(script.Parent.Perf)
local RideController = require(script.Parent.RideController)
local Settings = require(script.Parent.Settings)

local RideCamera = {}

local BASE_FOV, EXTRA_FOV = 70, 14
local MAX_BANK = math.rad(15)

local myKey = "p" .. Players.LocalPlayer.UserId
local fov, bank, bankRate = BASE_FOV, 0, 0
local kick, wasFast = 0, false -- cú giật góc nhìn khi vọt nhanh
local pull, lift, dodge = 0, 0, 0 -- lùi, nâng, tránh thân rồng (stud)
local foePoint: Vector3? = nil -- quái đang đánh: lùi đủ thấy cả rồng lẫn nó
local foeWide = 0 -- góc nhìn mở thêm khi đánh boss khổng lồ (độ)
local foeTilt, foeLow = 0, 0 -- khi đánh boss khổng lồ: phần ngẩng thêm (radian); 1 = lùi ngang chứ không lùi lên cao
local steering = false -- màn leo lên đang xoay camera
local lastLook: Vector3? = nil
local stageMove = Vector3.zero
local turn: { point: () -> Vector3?, untilAt: number }? = nil -- Hợp Hơi vào con sau lưng: camera ngoái theo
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
local mountDodge = 0 -- nâng camera tránh thân rồng trong màn leo lên (stud)
local mountFloor = 0 -- nâng camera khỏi mặt đất trong màn leo lên (stud)
local mountWall, dragonWall = 1, 1 -- tỷ lệ khoảng lùi còn lại khi có vách sau lưng camera (1 = thoáng)
local mounting = false
local clean: CFrame? = nil
local lookBefore: Vector3? = nil -- hướng nhìn ngay trước khi script camera chạy

-- Trả khung hình gốc trước khi script camera chạy, để góc nhìn của người chơi không bị trôi
local function restore(dt: number)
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
	local look = camera.CFrame.LookVector
	local goal: Vector3?, weight, rate, limit, slack = nil, 1, 5, 4.5, 0.45
	if shot then
		goal, weight, rate, limit, slack = shot.look, shot.weight, 1.6, 1.1, 0
	elseif turn and os.clock() < turn.untilAt then
		local point = turn.point()
		goal = if point then point - camera.Focus.Position else nil
	else
		turn = nil
	end
	if not goal or Settings.reduced() then
		steering, lastLook = false, nil
		return
	end
	local last = lastLook
	if last == nil then
		steering = true
	elseif look:Dot(last) < 0.99985 then
		steering = false
	end
	if steering then
		local yaw = math.atan2(-look.X, -look.Z)
		local want = math.atan2(-goal.X, -goal.Z)
		local delta = (want - yaw + math.pi) % (2 * math.pi) - math.pi
		delta = math.sign(delta) * math.max(0, math.abs(delta) - slack) -- slack: đã thấy trong khung hình thì thôi
		local turn = math.clamp(delta * rate, -limit, limit) * weight * math.min(dt, 0.05) -- theo giây thật: cùng tốc độ xoay ở mọi số hình/giây
		local position = camera.CFrame.Position
		camera.CFrame = CFrame.Angles(0, turn, 0) * camera.CFrame.Rotation + position
	end
	lastLook = camera.CFrame.LookVector
end

local function before(dt: number)
	restore(dt)
	local camera = Workspace.CurrentCamera
	lookBefore = if camera and camera.CameraType == Enum.CameraType.Custom then camera.CFrame.LookVector else nil
end

-- Ngay sau script camera: nhân lại phần góc nó vừa xoay, giữ nguyên khoảng cách tới điểm ngắm
local function sense()
	local camera, from = Workspace.CurrentCamera, lookBefore
	if not camera or not from or camera.CameraType ~= Enum.CameraType.Custom then
		return
	end
	local info = RideController.info()
	local look = FlightModel.turn(from, camera.CFrame.LookVector, Settings.get("camSensitivity"), info ~= nil and info.flying and Settings.get("invertFly") == true)
	if look then
		local focus = camera.Focus.Position
		local eye = focus - look * (camera.CFrame.Position - focus).Magnitude
		camera.CFrame = CFrame.lookAt(eye, eye + look)
	end
end

local function approach(now: number, goal: number, rate: number, dt: number): number
	return goal + (now - goal) * math.exp(-rate * dt)
end

-- Còn lùi được bao xa trước khi ra khỏi sân boss: cổng và rễ quanh vành là hình của riêng máy khách, tia dò vách không thấy
local function arenaRoom(cf: CFrame): number
	local arena = BambooLayout.Arena
	local at = Vector3.new(cf.X - arena.x, 0, cf.Z - arena.z)
	local back = -cf.LookVector * Vector3.new(1, 0, 1)
	if back.Magnitude < 0.01 then
		return 0
	end
	local along = at:Dot(back.Unit)
	local root = along * along - at:Dot(at) + (arena.radius - 4) ^ 2
	return if root > 0 then math.max(math.sqrt(root) - along, 0) else 0
end

-- Mắt của boss khổng lồ đang bị khóa: camera lùi và ngẩng cho thấy từ chân tới mắt. nil: quái thường
local function bossEyes(): Vector3?
	if foePoint then
		for _, foe in MobView.list() do
			if foe.boss and foe.shown and ((foe.ground - foePoint) * Vector3.new(1, 0, 1)).Magnitude < foe.radius + 6 then
				return foe.ground + Vector3.new(0, foe.height * 0.8, 0)
			end
		end
	end
	return nil
end

-- Dời camera ra sau và lên trên, chừa vách đá, nâng lên khi sắp chạm thân rồng
local function frameDragon(camera: Camera, dt: number, info: { velocity: Vector3, flying: boolean, yawRate: number }?)
	local size = DragonController.sizeOf(myKey)
	local shot = DragonController.mountCamera(myKey)
	local wantPull, wantLift = 0, 0
	local foeEyes = if info and not shot then bossEyes() else nil
	if shot then
		wantPull, wantLift = shot.pull * shot.weight, shot.up * shot.weight
	elseif info and size > 1 then
		-- rồng lớn: bay thì nhìn từ cao xuống lưng rồng, lơ lửng thì hạ thấp cho oai
		local speed = info.velocity.Magnitude
		wantPull = if speed > 32 then 13 else 10
		wantLift = if not info.flying then 5 elseif speed > 8 then 6 else 1.5
	end
	if info and not shot and foePoint then
		-- quái càng gần rồng càng phải lùi: nó nằm sát chân thì thân rồng che mất
		local gap = (foePoint - camera.Focus.Position).Magnitude
		wantPull += math.clamp(9 - gap * 0.2, 2, 7)
		wantLift += if foeEyes then 0 else 2.5
		if foeEyes then
			local flat = (foeEyes - camera.Focus.Position) * Vector3.new(1, 0, 1)
			wantPull = math.min(wantPull + math.clamp(26 - flat.Magnitude * 0.5, 0, 16), math.max(wantPull, arenaRoom(camera.CFrame)))
		end
	end
	pull, lift = approach(pull, wantPull, 2.6, dt), approach(lift, wantLift, 2.2, dt)
	if not info and pull < 0.05 and math.abs(lift) < 0.05 then
		dodge, dragonWall, stageMove, foeTilt, foeLow, foeWide = 0, 1, Vector3.zero, 0, 0, 0
		return
	end
	local base = camera.CFrame
	clean = base
	local aim = camera.Focus.Position + stageMove
	foeLow = approach(foeLow, if foeEyes then 1 else 0, 2.6, dt)
	local offset = -(base.LookVector * Vector3.new(1, 1 - foeLow, 1)) * pull + Vector3.yAxis * (lift + dodge)
	-- có vách đá phía sau thì chỉ lùi tới sát vách
	local length = offset.Magnitude
	local free = 1
	if length > 0.1 then
		local wall = Ground.wall(base.Position, offset)
		if wall then
			free = math.clamp((wall.distance - 1) / length, 0, 1)
		end
	end
	-- vách hiện ra hay mất đi thì camera co vào, giãn ra êm chứ không bật cái một
	dragonWall = approach(dragonWall, free, if free < dragonWall then 14 else 3, dt)
	offset *= dragonWall
	-- Hợp Hơi chở rồng bay lên: camera theo mềm một phần
	stageMove = stageMove:Lerp(DragonController.stageOffset(myKey) * 0.6, 1 - math.exp(-5 * dt))
	local position = base.Position + offset + stageMove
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
	local function pitch(v: Vector3): number
		return math.asin(math.clamp(v.Unit.Y, -1, 1))
	end
	local up, wide = 0, 0
	if foeEyes then
		-- mắt boss ở dưới thanh máu của nó, nhưng người cưỡi vẫn phải ở trên hàng nút; hai thứ cách nhau quá xa thì mở rộng góc nhìn
		local eyes, rider, half = pitch(foeEyes - position), pitch(aim - position), math.tan(math.rad(camera.FieldOfView) / 2)
		up = math.max(math.min(eyes - math.atan(0.66 * half), rider + math.atan(0.46 * half)) - pitch(camera.CFrame.LookVector), 0)
		wide = math.clamp(math.deg(eyes - rider) - 42, 0, EXTRA_FOV)
	end
	foeWide = approach(foeWide, wide, 2.6, dt)
	foeTilt = approach(foeTilt, up, 3, dt)
	camera.CFrame *= CFrame.Angles(foeTilt, 0, 0)
end

-- Màn leo lên: camera đi trên MỘT đường cong liền mạch quanh điểm ngắm: từ chỗ người chơi đang đứng, vòng sang hông rồng cho thấy
-- trọn người và rồng, rồi trả về đúng sau lưng. Nội suy theo góc quanh điểm ngắm (không cắt thẳng qua thân rồng).
local function wrapAngle(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end
local function frameMount(camera: Camera, dt: number)
	local shot = DragonController.mountCamera(myKey)
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local neck = DragonController.bodyPoint(myKey, 0.22)
	if not shot or not neck or not root or not root:IsA("BasePart") then
		mounting = false
		mountDodge = approach(mountDodge, 0, 4, dt)
		mountFloor = approach(mountFloor, 0, 4, dt)
		mountWall = approach(mountWall, 1, 4, dt)
		return
	end
	clean = clean or camera.CFrame
	local side = shot.look:Cross(Vector3.yAxis)
	if not mounting then
		mounting = true
		mountSide = if side:Dot(camera.CFrame.Position - neck) >= 0 then 1 else -1
	end
	local big = DragonController.sizeOf(myKey) > 1
	local base = camera.CFrame
	local focus = camera.Focus.Position
	local aimT = root.Position:Lerp(neck, 0.5) + Vector3.new(0, if big then 1.5 else 0.6, 0)
	local w = shot.weight
	local aim = focus:Lerp(aimT, w)
	-- góc, khoảng cách, độ cao của camera hiện có và của góc quay mong muốn, cùng tính quanh điểm ngắm
	local from = base.Position - aim
	local want = (side * mountSide + shot.look * 0.45).Unit * (if big then 23 else 12) + Vector3.new(0, if big then 5 else 3, 0)
	local wall = Ground.wall(aim, want)
	local room = if wall then math.clamp((wall.distance - 1) / want.Magnitude, 0.35, 1) else 1
	mountWall = approach(mountWall, room, if room < mountWall then 14 else 3, dt)
	want *= mountWall
	local fromFlat = Vector3.new(from.X, 0, from.Z).Magnitude
	local wantFlat = Vector3.new(want.X, 0, want.Z).Magnitude
	local yaw0, yaw1 = math.atan2(from.X, from.Z), math.atan2(want.X, want.Z)
	-- góc quay tối đa có hạn (đến mức camera quay tối đa khoảng 2,5 rad/giây): không cần đúng ngang hông, chỉ cần thấy cả người lẫn rồng
	local swing = if big then 1.0 else 0.75
	local yaw = yaw0 + math.clamp(wrapAngle(yaw1 - yaw0), -swing, swing) * w
	local flat = fromFlat + (wantFlat - fromFlat) * w
	local height = from.Y + (want.Y - from.Y) * w
	local position = aim + Vector3.new(math.sin(yaw) * flat, height, math.cos(yaw) * flat)
	-- không chui vào thân rồng: tới gần thân thì đẩy ra xa theo phương ngang, êm dần
	local need = 0
	for i = 0, 10 do
		local point, radius = DragonController.bodyPoint(myKey, i / 10)
		if point then
			local clear = radius + (if big then 4.5 else 3)
			local away = Vector3.new(position.X - point.X, 0, position.Z - point.Z)
			if away.Magnitude < clear and math.abs(position.Y - point.Y) < clear then
				need = math.max(need, clear - away.Magnitude)
			end
		end
	end
	mountDodge = approach(mountDodge, math.min(need, 8), if need > mountDodge then 5 else 2, dt)
	if mountDodge > 0.02 then
		position += Vector3.new(0, mountDodge, 0)
	end
	-- không chui xuống đất: nâng êm dần chứ không bật lên tức thì khi quỹ đạo đi ngang gò đất
	local floor = Ground.below(position + Vector3.new(0, 3, 0), 8)
	local raise = if floor and position.Y < floor + 1.2 then floor + 1.2 - position.Y else 0
	mountFloor = approach(mountFloor, raise, if raise > mountFloor then 14 else 3, dt)
	position += Vector3.new(0, mountFloor, 0)
	camera.CFrame = base.Rotation:Lerp(CFrame.lookAt(position, aim).Rotation, w) + position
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
		frameMount(camera, dt)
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
		wantFov += math.max(EXTRA_FOV * ratio ^ 1.6, foeWide) + kick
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
	RunService:BindToRenderStep("DBB_RideCamRestore", Enum.RenderPriority.Camera.Value - 1, before)
	RunService:BindToRenderStep("DBB_CamSense", Enum.RenderPriority.Camera.Value + 1, sense)
	RunService:BindToRenderStep("DBB_RideCam", Enum.RenderPriority.Camera.Value + 3, apply)
end

-- Xoay góc nhìn cho thấy một điểm trong vài giây. Người chơi tự xoay camera thì thôi ngay.
function RideCamera.turnTo(point: () -> Vector3?, seconds: number)
	turn = { point = point, untilAt = os.clock() + seconds }
	lastLook = nil
end

-- Quái đang đánh, nil khi thôi
function RideCamera.setFoe(point: Vector3?)
	foePoint = point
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
