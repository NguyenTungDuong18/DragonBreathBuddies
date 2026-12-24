--!strict
-- RewardService: cộng Vảy Vàng và Tim Rồng theo RewardRules.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.DBB.Config)
local Remotes = require(ReplicatedStorage.DBB.Remotes)
local Types = require(ReplicatedStorage.DBB.Types)
local RewardRules = require(ServerScriptService.DBB.Rules.RewardRules)
local GrowthService = require(ServerScriptService.DBB.Services.GrowthService)
local PlayerService = require(ServerScriptService.DBB.Services.PlayerService)

local RewardService = {}
RewardService.__index = RewardService

type Amount = { gold: number, hearts: number, xp: number }
type State = { players: PlayerService.PlayerService, growth: GrowthService.GrowthService }
export type RewardService = typeof(setmetatable({} :: State, RewardService))

function RewardService.new(players: PlayerService.PlayerService, growth: GrowthService.GrowthService): RewardService
	local state: State = { players = players, growth = growth }
	return setmetatable(state, RewardService)
end

local function grant(self: RewardService, userIds: { number }, amount: Amount, position: Vector3?, now: number)
	for _, userId in RewardRules.eligible(userIds, self.players.lastActive, now, Config.Reward.IdleSeconds) do
		local session = self.players:Get(userId)
		if session then
			local profile = session.profile
			local hearts
			hearts, profile.heartsDay, profile.heartsToday =
				RewardRules.capDaily(amount.hearts, math.floor(now / 86400), profile.heartsDay, profile.heartsToday, Config.Hearts.DailyMax)
			session.gold.Value += amount.gold
			session.hearts.Value += hearts
			self.growth:AddXp(userId, amount.xp)
			local payload: Types.Reward = { gold = amount.gold, hearts = hearts, xp = amount.xp, position = position }
			Remotes.get("Reward"):FireClient(session.player, payload)
		end
	end
end

function RewardService.CrystalBroken(self: RewardService, position: Vector3, zone: number, contributors: { number }, now: number)
	local stats = Config.ZoneStats[zone] or Config.ZoneStats[1]
	local xp = stats.crystalHealth * Config.Growth.XpPerHealth
	grant(self, contributors, { gold = stats.crystalGold, hearts = 0, xp = xp }, position, now)
end

function RewardService.FusionDone(self: RewardService, userIds: { number }, position: Vector3, now: number)
	grant(self, userIds, { gold = 0, hearts = Config.Reward.HeartsPerFusion, xp = Config.Growth.FusionXp }, position, now)
end

function RewardService.RingsDone(self: RewardService, userId: number, position: Vector3, now: number)
	grant(self, { userId }, { gold = Config.Rings.Gold, hearts = 0, xp = Config.Rings.Xp }, position, now)
end

return RewardService
