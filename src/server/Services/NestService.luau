--!strict
-- NestService: chia 16 tổ cho 16 người, đưa người chơi về tổ và tìm chỗ đặt trứng.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage.DBB.Remotes)
local MotionService = require(ServerScriptService.DBB.Services.MotionService)
local MountService = require(ServerScriptService.DBB.Services.MountService)
local PlayerService = require(ServerScriptService.DBB.Services.PlayerService)

local NestService = {}
NestService.__index = NestService

type State = {
	players: PlayerService.PlayerService,
	mounts: MountService.MountService,
	motion: MotionService.MotionService,
	poses: { CFrame }, -- chỗ chủ tổ đứng, nhìn vào bệ trứng
	owners: { [number]: number }, -- số tổ -> userId
	kit: any, -- NestKit của đội World, nil nếu chưa có
	readyAt: { [number]: number },
}
export type NestService = typeof(setmetatable({} :: State, NestService))

local EGG_DISTANCE = 6
local NEAR_NEST = 16
local TRAVEL_COOLDOWN = 3

function NestService.new(
	players: PlayerService.PlayerService,
	mounts: MountService.MountService,
	motion: MotionService.MotionService,
	poses: { CFrame },
	kit: any
): NestService
	local state: State =
		{ players = players, mounts = mounts, motion = motion, poses = poses, owners = {}, kit = kit, readyAt = {} }
	return setmetatable(state, NestService)
end

local function setOwner(self: NestService, index: number, name: string?, element: string?)
	if self.kit then
		local ok, err = pcall(self.kit.setOwner, index, name, element)
		if not ok then
			warn("[DBB] NestKit.setOwner lỗi: " .. tostring(err))
		end
	end
end

function NestService.Assign(self: NestService, userId: number)
	local session = self.players:Get(userId)
	if not session or session.nest then
		return
	end
	for index in self.poses do
		if not self.owners[index] then
			self.owners[index] = userId
			session.nest = index
			session.player:SetAttribute("Nest", index)
			setOwner(self, index, session.player.DisplayName, session.element)
			return
		end
	end
end

-- Bảng tên của tổ đổi màu theo hệ của rồng chính
function NestService.Refresh(self: NestService, userId: number)
	local session = self.players:Get(userId)
	if session and session.nest then
		setOwner(self, session.nest, session.player.DisplayName, session.element)
	end
end

function NestService.RemovePlayer(self: NestService, userId: number)
	self.readyAt[userId] = nil
	for index, owner in self.owners do
		if owner == userId then
			self.owners[index] = nil
			setOwner(self, index, nil, nil)
		end
	end
end

-- Rời rồng rồi dịch chuyển. Chính server dời nên không tính là chạy quá nhanh.
function NestService.Travel(self: NestService, userId: number, cf: CFrame)
	self.mounts:Request(userId, false)
	self.players:PlaceAt(userId, cf)
	self.motion:Reset(userId)
end

function NestService.GoTo(self: NestService, userId: number, now: number)
	local session = self.players:Get(userId)
	if not session or not session.nest or not self.players:GetPosition(userId) or now < (self.readyAt[userId] or 0) then
		return
	end
	self.readyAt[userId] = now + TRAVEL_COOLDOWN
	self:Travel(userId, self.poses[session.nest] + Vector3.new(0, 3.5, 0))
	Remotes.get("Notice"):FireClient(session.player, "WelcomeNest")
end

local function groundBelow(at: Vector3, ignore: Instance?): Vector3?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = if ignore then { ignore } else {}
	params.IgnoreWater = true
	local hit = Workspace:Raycast(at + Vector3.new(0, 5, 0), Vector3.new(0, -14, 0), params)
	return if hit then hit.Position else nil
end

-- Chỗ đặt trứng: bệ trong tổ nếu đang đứng ở tổ mình, không thì ngay trước mặt. nil nếu đang ở giữa trời hoặc dưới nước.
function NestService.EggSpot(self: NestService, userId: number): Vector3?
	local session = self.players:Get(userId)
	local position = self.players:GetPosition(userId)
	local character = session and session.player.Character
	if not session or not position or not character then
		return nil
	end
	local pose = if session.nest then self.poses[session.nest] else nil
	if pose and (pose.Position - position).Magnitude < NEAR_NEST then
		return groundBelow(pose.Position + pose.LookVector * EGG_DISTANCE, character) or pose.Position + pose.LookVector * EGG_DISTANCE
	end
	local look = character:GetPivot().LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	local forward = if flat.Magnitude > 0.05 then flat.Unit else -Vector3.zAxis
	return groundBelow(position + forward * EGG_DISTANCE, character) or groundBelow(position, character)
end

return NestService
