--!strict
-- Aim: ngắm cho combat. Máy tính: theo con trỏ (hoặc tâm màn hình), hút nhẹ vào quái gần đường ngắm.
-- Điện thoại, tay cầm: tự khóa quái gần nhất phía trước. Giữ mục tiêu ổn định, hạ xong thì tự đổi.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.DBB.Config)
local MobView = require(script.Parent.MobView)
local Net = require(script.Parent.Net)
local Rules = require(script.Parent.Rules)

local Aim = {}

local current: string? = nil
local point = Vector3.zero -- điểm ngắm trong thế giới
local focus = Vector3.zero -- chân quái đang khóa, vòng đánh dấu vẽ ở đây
local hasFocus = false
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.IgnoreWater = true
local refreshTimer = 0
local NEAR_LOCK = 28
local TOUCH_LOCK = 14 -- trước mặt không có ai: con đứng sát người ở bất kỳ hướng nào
local HEIGHT = 2.5 -- điểm ngắm khi không có quái: ngang miệng rồng

local function refreshParams()
	local list: { Instance } = { Workspace.Terrain }
	for _, name in { "DBBYard", "DBBWorld" } do
		local item = Workspace:FindFirstChild(name)
		if item then
			table.insert(list, item)
		end
	end
	params.FilterDescendantsInstances = list
end

local function pointerRay(camera: Camera): (Vector3, Vector3)
	local at = camera.ViewportSize / 2
	if UserInputService.MouseBehavior ~= Enum.MouseBehavior.LockCenter then
		at = UserInputService:GetMouseLocation()
	end
	local ray = camera:ViewportPointToRay(at.X, at.Y)
	return ray.Origin, ray.Direction.Unit
end

-- Gọi mỗi khung. riding: đang cưỡi thì ngắm cả lên xuống
function Aim.step(dt: number, root: BasePart?, riding: boolean)
	local camera = Workspace.CurrentCamera
	if not root or not camera then
		current, hasFocus = nil, false
		return
	end
	refreshTimer -= dt
	if refreshTimer <= 0 then
		refreshTimer = 2
		refreshParams()
	end
	local rootPos = root.Position
	local stage = Players.LocalPlayer:GetAttribute("Stage")
	local reach = if riding and type(stage) == "string" then Config.Ride.MouthReach[stage] else 0
	local assist = Net.setting("autoAim", true) == true
	local pointer = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	local picked: string? = nil
	local look = camera.CFrame.LookVector
	local fallback: Vector3
	if pointer then
		local origin, dir = pointerRay(camera)
		local cands = MobView.candidates(rootPos, Rules.AIM_RANGE)
		picked = Rules.pickByRay(cands, origin, dir, Rules.AIM_RANGE + (origin - rootPos).Magnitude, assist, current)
		if assist and not picked then -- con trỏ không gần quái nào: khóa con gần nhất trước mặt, trong tầm phun
			picked = Rules.pickFront(cands, rootPos, look, NEAR_LOCK + reach, current) or Rules.pickClosest(cands, rootPos, TOUCH_LOCK + reach)
		end
		local hit = Workspace:Raycast(origin, dir * 300, params)
		fallback = if hit then hit.Position + Vector3.new(0, HEIGHT, 0) else origin + dir * 80
	else
		if assist then
			local cands = MobView.candidates(rootPos, Rules.AIM_RANGE)
			picked = Rules.pickFront(cands, rootPos, root.CFrame.LookVector, Rules.AIM_RANGE, current) or Rules.pickClosest(cands, rootPos, TOUCH_LOCK + reach)
		end
		local forward = if riding then look else Vector3.new(look.X, 0, look.Z)
		forward = if forward.Magnitude > 1e-3 then forward.Unit else root.CFrame.LookVector
		fallback = rootPos + forward * 40 + Vector3.new(0, HEIGHT, 0)
	end
	current = picked
	local info = if picked then MobView.get(picked :: string) else nil
	if info then
		point, focus, hasFocus = info.position, info.ground, true
	else
		local to = fallback - rootPos
		if to.Magnitude > 200 then
			fallback = rootPos + to.Unit * 200 -- server bỏ điểm ngắm quá xa (400 stud)
		end
		current, point, hasFocus = nil, fallback, false
	end
	MobView.setTargeted(current)
end

function Aim.target(): string?
	return current
end

function Aim.point(): Vector3
	return point
end

-- Chân quái đang khóa (nil nếu không có), cho vòng đánh dấu
function Aim.focus(): (Vector3?, number)
	local info = if current then MobView.get(current) else nil
	return if hasFocus then focus else nil, if info then info.radius else 2
end

-- Hướng từ miệng rồng tới điểm ngắm
function Aim.direction(from: Vector3): Vector3
	local to = point - from
	return if to.Magnitude > 1e-3 then to.Unit else Vector3.new(0, 0, -1)
end

return Aim
