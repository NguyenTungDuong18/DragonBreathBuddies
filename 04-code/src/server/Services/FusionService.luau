--!strict
-- FusionService: ghép hơi thở, báo cho mọi client và gây sát thương cơn lốc theo nhịp.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.DBB.Config)
local FusionRules = require(ReplicatedStorage.DBB.FusionRules)
local Remotes = require(ReplicatedStorage.DBB.Remotes)
local Types = require(ReplicatedStorage.DBB.Types)
local FusionMatcher = require(ServerScriptService.DBB.Rules.FusionMatcher)
local CrystalService = require(ServerScriptService.DBB.Services.CrystalService)
local PlayerService = require(ServerScriptService.DBB.Services.PlayerService)
local RewardService = require(ServerScriptService.DBB.Services.RewardService)

local FusionService = {}
FusionService.__index = FusionService

type Storm = { position: Vector3, damagePerTick: number, ticksLeft: number, nextTick: number, userIds: { number } }
type State = {
	players: PlayerService.PlayerService,
	crystals: CrystalService.CrystalService,
	rewards: RewardService.RewardService,
	matcher: FusionMatcher.FusionMatcher,
	storms: { Storm },
}
export type FusionService = typeof(setmetatable({} :: State, FusionService))

local CENTER_HEIGHT = Vector3.new(0, 3, 0) -- từ mặt đất tới giữa viên ngọc
local MOUTH_OFFSET = Vector3.new(0, 1, 0)

function FusionService.new(
	players: PlayerService.PlayerService,
	crystals: CrystalService.CrystalService,
	rewards: RewardService.RewardService
): FusionService
	local state: State = {
		players = players,
		crystals = crystals,
		rewards = rewards,
		matcher = FusionMatcher.new(Config.Fusion, FusionRules.tryFuse),
		storms = {},
	}
	return setmetatable(state, FusionService)
end

function FusionService.IsReady(self: FusionService, userId: number, now: number): boolean
	return now >= self.matcher:ReadyAt(userId)
end

export type StormInfo = {
	recipe: string,
	ground: Vector3, -- chân cơn lốc trên mặt đất
	from: { Vector3 },
	elements: { string },
	keys: { string },
	userIds: { number },
	power: number,
	scale: number,
}

function FusionService.StartStorm(self: FusionService, info: StormInfo, now: number)
	table.insert(self.storms, {
		position = info.ground + CENTER_HEIGHT,
		damagePerTick = info.power * info.scale / Config.Fusion.StormTicks,
		ticksLeft = Config.Fusion.StormTicks,
		nextTick = now + Config.Fusion.StormDelay,
		userIds = info.userIds,
	})
	local payload: Types.FusionFired = {
		recipe = info.recipe,
		position = info.ground,
		elements = info.elements,
		from = info.from,
		keys = info.keys,
		at = now,
		scale = info.scale,
	}
	Remotes.get("FusionFired"):FireAllClients(payload)
end

-- Nộp một hơi thở vừa bắt đầu. Trả về true nếu hợp hơi thành công.
function FusionService.Submit(self: FusionService, breath: FusionRules.Breath): boolean
	local target = self.crystals:GetAlive(breath.targetId)
	if not target then
		return false
	end
	local match = self.matcher:Submit(breath)
	if not match then
		return false
	end
	local a, b = match.first, match.second
	if b.element < a.element then
		a, b = b, a -- lửa trước gió sau
	end
	local withBuddy = FusionRules.isHelper(a.userId) or FusionRules.isHelper(b.userId)
	self:StartStorm({
		recipe = match.fusion.recipe,
		ground = target.position - CENTER_HEIGHT,
		from = {
			Vector3.new(a.position.x, a.position.y, a.position.z) + MOUTH_OFFSET,
			Vector3.new(b.position.x, b.position.y, b.position.z) + MOUTH_OFFSET,
		},
		elements = { a.element, b.element },
		keys = { FusionRules.dragonKey(a.userId), FusionRules.dragonKey(b.userId) },
		userIds = match.fusion.userIds,
		power = match.fusion.power,
		scale = if withBuddy then Config.Buddy.FusionScale else 1,
	}, breath.at)
	for _, userId in match.fusion.userIds do
		local session = self.players:Get(userId) -- nil nếu là Bé Khói
		if session then
			session.player:SetAttribute("FusionReadyAt", self.matcher:ReadyAt(userId)) -- client dùng để vẽ gợi ý
		end
	end
	self.rewards:FusionDone(match.fusion.userIds, target.position, breath.at)
	return true
end

function FusionService.RemovePlayer(self: FusionService, userId: number)
	self.matcher:Remove(userId)
	self.matcher:Remove(FusionRules.helperId(userId))
end

function FusionService.Step(self: FusionService, now: number)
	for i = #self.storms, 1, -1 do
		local storm = self.storms[i]
		while storm.ticksLeft > 0 and now >= storm.nextTick do
			storm.ticksLeft -= 1
			storm.nextTick += Config.Fusion.StormDuration / Config.Fusion.StormTicks
			self.crystals:DamageArea(storm.position, Config.Fusion.StormRadius, storm.damagePerTick, storm.userIds, now)
		end
		if storm.ticksLeft <= 0 then
			table.remove(self.storms, i)
		end
	end
end

return FusionService
