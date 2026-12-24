--!strict
-- MotionService: kiểm tra tốc độ, độ cao, vùng khóa; đưa người rơi xuống nước lên bờ; tính vòng sáng.
-- Sai thì nắn nhẹ về chỗ cũ, không bao giờ đuổi người chơi.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.DBB.Config)
local Remotes = require(ReplicatedStorage.DBB.Remotes)
local ZoneRules = require(ReplicatedStorage.DBB.ZoneRules)
local MotionRules = require(ServerScriptService.DBB.Rules.MotionRules)
local RingRules = require(ServerScriptService.DBB.Rules.RingRules)
local PlayerService = require(ServerScriptService.DBB.Services.PlayerService)
local RewardService = require(ServerScriptService.DBB.Services.RewardService)

local MotionService = {}
MotionService.__index = MotionService

type Footing = { safe: Vector3, wetSince: number? } -- chỗ đứng khô ráo gần nhất
type State = {
	players: PlayerService.PlayerService,
	rewards: RewardService.RewardService,
	motion: MotionRules.MotionRules,
	rings: RingRules.RingRules,
	footing: { [number]: Footing },
	start: Vector3,
}
export type MotionService = typeof(setmetatable({} :: State, MotionService))

local SEA = Config.World.SeaLevel
local INSIDE = -12 -- vào sâu hơn 12 stud mới tính là vi phạm, vì client đã đẩy ra từ ngoài mép

function MotionService.new(
	players: PlayerService.PlayerService,
	rewards: RewardService.RewardService,
	ringCenters: { Vector3 },
	start: Vector3
): MotionService
	local rings: { RingRules.Point } = {}
	for i, center in ringCenters do
		rings[i] = { x = center.X, y = center.Y, z = center.Z }
	end
	local state: State = {
		players = players,
		rewards = rewards,
		motion = MotionRules.new(Config.Motion, Config.World),
		rings = RingRules.new(Config.Rings, rings),
		footing = {},
		start = start,
	}
	return setmetatable(state, MotionService)
end

local function publishRing(self: MotionService, userId: number, session: PlayerService.Session)
	local nextRing = self.rings:NextOf(userId)
	if session.player:GetAttribute("RingNext") ~= nextRing then
		session.player:SetAttribute("RingNext", nextRing)
	end
end

-- Quên quãng đường cũ, gọi mỗi khi nhân vật bị dịch chuyển hoặc vừa hồi sinh
function MotionService.Reset(self: MotionService, userId: number)
	self.motion:Reset(userId)
	self.rings:Cancel(userId)
end

function MotionService.RemovePlayer(self: MotionService, userId: number)
	self.motion:Remove(userId)
	self.rings:Remove(userId)
	self.footing[userId] = nil
end

local function moveTo(self: MotionService, userId: number, position: Vector3)
	self.players:MoveTo(userId, position)
	self:Reset(userId)
end

local function stepFooting(self: MotionService, userId: number, session: PlayerService.Session, position: Vector3, now: number)
	local footing = self.footing[userId]
	if not footing then
		local new: Footing = { safe = self.start }
		self.footing[userId] = new
		footing = new
	end
	if session.mounted then
		footing.wetSince = nil
		return
	end
	if position.Y < SEA + 1 then
		local since = footing.wetSince
		if not since then
			footing.wetSince = now
		elseif now - since >= Config.World.ShoreDelay then
			footing.wetSince = nil
			moveTo(self, userId, footing.safe + Vector3.new(0, 4, 0))
			Remotes.get("Notice"):FireClient(session.player, "Shore")
		end
		return
	end
	footing.wetSince = nil
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = if session.player.Character then { session.player.Character } else {}
	params.IgnoreWater = true
	local hit = Workspace:Raycast(position, Vector3.new(0, -5, 0), params)
	if hit and hit.Position.Y > SEA + 1 then
		footing.safe = hit.Position
	end
end

function MotionService.Step(self: MotionService, now: number)
	for userId, session in self.players.sessions do
		local position = self.players:GetPosition(userId)
		if not position then
			self:Reset(userId)
			publishRing(self, userId, session)
			continue
		end
		local p = { x = position.X, y = position.Y, z = position.Z }
		local verdict, back = self.motion:Check(userId, p, session.mounted, now)
		local function unlocked(zoneId: string): boolean
			return session.profile.zones[zoneId] == true
		end
		if verdict ~= "ok" and back then
			moveTo(self, userId, Vector3.new(back.x, back.y, back.z))
		elseif ZoneRules.lockedAt(p.x, p.z, Config.Zones, unlocked, INSIDE) then
			local x, z = ZoneRules.exitPoint(p.x, p.z, Config.Zones, unlocked)
			moveTo(self, userId, Vector3.new(x, math.max(p.y, 30), z))
			Remotes.get("Notice"):FireClient(session.player, "ZoneLocked")
		else
			stepFooting(self, userId, session, position, now)
			if session.mounted then
				local outcome = self.rings:Move(userId, p, now)
				if outcome == "finished" then
					self.rewards:RingsDone(userId, position, now)
					Remotes.get("Notice"):FireClient(session.player, "RingsDone")
				elseif outcome == "finishedNoReward" then
					Remotes.get("Notice"):FireClient(session.player, "RingsAgain")
				elseif outcome == "timeout" then
					Remotes.get("Notice"):FireClient(session.player, "RingsTimeout")
				end
			else
				self.rings:Cancel(userId)
			end
		end
		publishRing(self, userId, session)
	end
end

return MotionService
