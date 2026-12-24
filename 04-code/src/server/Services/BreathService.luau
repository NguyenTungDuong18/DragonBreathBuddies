--!strict
-- BreathService: bắt đầu, duy trì và kết thúc hơi thở. Giờ, sức hơi và sát thương đều do server tính.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.DBB.Config)
local FusionRules = require(ReplicatedStorage.DBB.FusionRules)
local Remotes = require(ReplicatedStorage.DBB.Remotes)
local Types = require(ReplicatedStorage.DBB.Types)
local BreathRules = require(ServerScriptService.DBB.Rules.BreathRules)
local BuddyService = require(ServerScriptService.DBB.Services.BuddyService)
local CrystalService = require(ServerScriptService.DBB.Services.CrystalService)
local FusionService = require(ServerScriptService.DBB.Services.FusionService)
local PlayerService = require(ServerScriptService.DBB.Services.PlayerService)

local BreathService = {}
BreathService.__index = BreathService

type State = {
	players: PlayerService.PlayerService,
	crystals: CrystalService.CrystalService,
	fusion: FusionService.FusionService,
	buddies: BuddyService.BuddyService,
	rules: BreathRules.BreathRules,
}
export type BreathService = typeof(setmetatable({} :: State, BreathService))

local function maxRange(session: PlayerService.Session): number
	return (if session.mounted then Config.Breath.RidingRange else Config.Breath.Range) + Config.Breath.RangeTolerance
end

function BreathService.new(
	players: PlayerService.PlayerService,
	crystals: CrystalService.CrystalService,
	fusion: FusionService.FusionService,
	buddies: BuddyService.BuddyService
): BreathService
	local state: State = {
		players = players,
		crystals = crystals,
		fusion = fusion,
		buddies = buddies,
		rules = BreathRules.new(Config.Breath),
	}
	return setmetatable(state, BreathService)
end

-- targetId "" nghĩa là thổi chơi vào khoảng không. Trả về false nếu bị từ chối.
function BreathService.Start(self: BreathService, userId: number, targetId: string, now: number): boolean
	local session = self.players:Get(userId)
	local position = self.players:GetPosition(userId)
	local element = session and session.element
	if not session or not position or not element then
		return false
	end
	if targetId ~= "" then
		local target = self.crystals:GetAlive(targetId)
		if not target or (target.position - position).Magnitude > maxRange(session) then
			targetId = "" -- mục tiêu vừa vỡ hoặc quá xa: vẫn cho thổi nhưng không có tác dụng
		end
	end
	local breath = self.rules:TryStart(userId, targetId, now)
	if not breath then
		return false
	end
	local payload: Types.BreathBegan = {
		key = FusionRules.dragonKey(userId),
		element = element,
		targetId = targetId,
		at = breath.at,
		endsAt = breath.endsAt,
	}
	Remotes.get("BreathBegan"):FireAllClients(payload)
	if targetId ~= "" then
		local fused = self.fusion:Submit({
			userId = userId,
			element = element,
			power = session.power,
			targetId = targetId,
			position = { x = position.X, y = position.Y, z = position.Z },
			at = now,
		})
		if not fused then
			self.buddies:OnPlayerBreath(userId, targetId, now)
		end
	end
	return true
end

function BreathService.Stop(self: BreathService, userId: number, now: number)
	local readyAt = self.rules:Stop(userId, now)
	if readyAt then
		local payload: Types.BreathEnded = { key = FusionRules.dragonKey(userId), readyAt = readyAt }
		Remotes.get("BreathEnded"):FireAllClients(payload)
	end
end

-- Báo riêng cho người gửi là yêu cầu bị từ chối để máy họ tắt hiệu ứng chạy trước
function BreathService.Reject(self: BreathService, player: Player, now: number)
	local readyAt = math.max(self.rules:ReadyAt(player.UserId), now + 0.25)
	local payload: Types.BreathEnded = { key = FusionRules.dragonKey(player.UserId), readyAt = readyAt }
	Remotes.get("BreathEnded"):FireClient(player, payload)
end

function BreathService.RemovePlayer(self: BreathService, userId: number, now: number)
	self:Stop(userId, now)
	self.rules:Remove(userId)
end

function BreathService.Step(self: BreathService, now: number)
	-- Gom trước rồi mới xử lý, vì Stop sẽ sửa bảng active
	local userIds: { number } = {}
	for userId in self.rules.active do
		table.insert(userIds, userId)
	end
	for _, userId in userIds do
		local breath = self.rules.active[userId]
		local session = self.players:Get(userId)
		local position = self.players:GetPosition(userId)
		if not breath then
			continue
		end
		if not session or not position then
			self:Stop(userId, now) -- rời server hoặc nhân vật đã ngã
			continue
		end
		local ticks = self.rules:TakeTicks(userId, now)
		local ended = now >= breath.endsAt
		if breath.targetId ~= "" then
			local target = self.crystals:GetAlive(breath.targetId)
			if not target then
				ended = true
			elseif ticks > 0 and (target.position - position).Magnitude <= maxRange(session) then
				self.crystals:Damage(target.id, session.power * Config.Breath.TickInterval * ticks, { userId }, now)
			end
		end
		if ended then
			self:Stop(userId, now)
		end
	end
end

return BreathService
