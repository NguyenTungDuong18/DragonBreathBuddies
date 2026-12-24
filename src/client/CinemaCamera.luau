--!strict
-- CinemaCamera: lùi và ngước camera để thấy trọn chiêu lớn, rồi trả lại. Người chơi vẫn xoay camera được.
-- Khung gốc được trả lại trước khi script camera của Roblox chạy, nên góc nhìn không bị trôi.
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

-- Đang chiếu chiêu lớn thì giao diện phía trên tạm ẩn
function CinemaCamera.isActive(): boolean
	return running and endsAt - os.clock() > FADE_OUT
end

return CinemaCamera
