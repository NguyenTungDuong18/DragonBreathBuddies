--!strict
-- CinemaCamera: (1) show: lùi và ngước camera để thấy trọn chiêu lớn, rồi trả lại. Người chơi vẫn xoay camera được.
-- Khung gốc được trả lại trước khi script camera của Roblox chạy, nên góc nhìn không bị trôi.
-- (2) shotBegin / shotEnd: cảnh phim do script quyết định từng khung (cảnh nở trứng). Chiếm camera ở chế độ Scriptable,
-- khi hết thì tự trượt êm về khung chỉ định rồi trả lại CameraType cũ. shotEnd gọi lúc nào cũng được, gọi thừa không sao.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CinemaCamera = {}

local NORMAL_FOV, WIDE_FOV = 70, 84
local FADE_IN, FADE_OUT = 0.45, 0.9
local MIN_DISTANCE = 40
local AIM_HEIGHT, PULL_BACK, STRENGTH = 19, 24, 0.9

local running = false
local startedAt, endsAt = 0, 0
local focus = Vector3.zero
local clean: CFrame? = nil

local function weight(now: number): number
	local into = math.clamp((now - startedAt) / FADE_IN, 0, 1)
	local out = math.clamp((endsAt - now) / FADE_OUT, 0, 1)
	local w = math.min(into, out)
	return w * w * (3 - 2 * w)
end

local function restore()
	local camera = Workspace.CurrentCamera
	if camera and clean then
		camera.CFrame = clean :: CFrame
	end
	clean = nil
end

local function apply()
	local camera = Workspace.CurrentCamera
	local now = os.clock()
	if not camera or now >= endsAt then
		running = false
		if camera then
			camera.FieldOfView = NORMAL_FOV
		end
		RunService:UnbindFromRenderStep("DBB_CinemaRestore")
		RunService:UnbindFromRenderStep("DBB_CinemaApply")
		return
	end
	local w = weight(now)
	local base = camera.CFrame
	clean = base
	local position = base.Position - base.LookVector * PULL_BACK * w + Vector3.yAxis * 2 * w
	-- Chiêu nổ quá gần camera thì lùi thêm ra xa trục lốc, tránh lửa che kín màn hình
	local flat = Vector3.new(position.X - focus.X, 0, position.Z - focus.Z)
	if flat.Magnitude < MIN_DISTANCE then
		local away = if flat.Magnitude > 0.5 then flat.Unit else -Vector3.new(base.LookVector.X, 0, base.LookVector.Z).Unit
		position += away * (MIN_DISTANCE - flat.Magnitude) * w
	end
	local aim = CFrame.lookAt(position, focus + Vector3.yAxis * AIM_HEIGHT)
	camera.CFrame = (base.Rotation + position):Lerp(aim, w * STRENGTH)
	camera.FieldOfView = NORMAL_FOV + (WIDE_FOV - NORMAL_FOV) * w
end

function CinemaCamera.show(position: Vector3, duration: number)
	local now = os.clock()
	focus = position
	endsAt = now + duration
	if running then
		return
	end
	running = true
	startedAt = now
	RunService:BindToRenderStep("DBB_CinemaRestore", Enum.RenderPriority.Camera.Value - 1, restore)
	RunService:BindToRenderStep("DBB_CinemaApply", Enum.RenderPriority.Camera.Value + 2, apply)
end

----------------------------------------------------------------- cảnh phim do script dẫn
-- getShot(dt) trả về CFrame và FieldOfView của khung này; trả nil thì giữ khung trước.
local RELEASE_PRIORITY = Enum.RenderPriority.Camera.Value + 10
local shotFn: ((dt: number) -> (CFrame?, number?))? = nil
local shotLast: CFrame? = nil
local shotFov = NORMAL_FOV
local shotType: Enum.CameraType? = nil
local shotReturn: CFrame? = nil
local shotReturnFov = NORMAL_FOV
local shotLeft, shotTotal = 0, 0 -- đang trượt về: còn lại / tổng số giây
local shotFrom: CFrame? = nil
local shotFromFov = NORMAL_FOV

local function unbindShot()
	RunService:UnbindFromRenderStep("DBB_CinemaShot")
end

local function finishShot(camera: Camera?)
	shotFn, shotLast, shotFrom, shotReturn = nil, nil, nil, nil
	shotLeft = 0
	unbindShot()
	if camera then
		camera.FieldOfView = shotReturnFov
		if shotType then
			camera.CameraType = shotType
		end
	end
	shotType = nil
end

local function stepShot(dt: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		finishShot(nil)
		return
	end
	if shotFn then
		local cf, fov = shotFn(dt)
		if cf then
			shotLast = cf
			shotFov = fov or shotFov
		end
		if shotLast then
			camera.CFrame = shotLast
			camera.FieldOfView = shotFov
		end
	elseif shotFrom and shotReturn then
		shotLeft -= dt
		local u = math.clamp(1 - shotLeft / math.max(shotTotal, 1e-3), 0, 1)
		u = u * u * (3 - 2 * u)
		camera.CFrame = shotFrom:Lerp(shotReturn, u)
		camera.FieldOfView = shotFromFov + (shotReturnFov - shotFromFov) * u
		if shotLeft <= 0 then
			camera.CFrame = shotReturn
			finishShot(camera)
		end
	else
		finishShot(camera)
	end
end

function CinemaCamera.shotBegin(getShot: (dt: number) -> (CFrame?, number?))
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	if shotFn == nil and shotFrom == nil then
		shotType = camera.CameraType
		shotReturn, shotReturnFov = camera.CFrame, camera.FieldOfView
	end
	shotFn, shotFrom = getShot, nil
	shotLast, shotFov = camera.CFrame, camera.FieldOfView
	camera.CameraType = Enum.CameraType.Scriptable
	RunService:BindToRenderStep("DBB_CinemaShot", RELEASE_PRIORITY, stepShot)
end

-- Khung camera lúc bắt đầu cảnh (để cảnh biết mình đi từ đâu)
function CinemaCamera.shotOrigin(): (CFrame?, number)
	return shotReturn, shotReturnFov
end

-- Trượt êm về khung chỉ định (mặc định: khung camera trước cảnh) trong `seconds` giây
function CinemaCamera.shotEnd(seconds: number, returnTo: CFrame?)
	if shotFn == nil then
		return
	end
	local camera = Workspace.CurrentCamera
	if returnTo then
		shotReturn = returnTo
	end
	if not camera or not shotLast or not shotReturn or seconds <= 0.01 then
		finishShot(camera)
		return
	end
	shotFn = nil
	shotFrom, shotFromFov = shotLast, shotFov
	shotLeft, shotTotal = seconds, seconds
end

function CinemaCamera.shotActive(): boolean
	return shotFn ~= nil or shotFrom ~= nil
end

-- Đang chiếu chiêu lớn thì giao diện phía trên tạm ẩn
function CinemaCamera.isActive(): boolean
	return (running and endsAt - os.clock() > FADE_OUT) or shotFn ~= nil
end

return CinemaCamera
