--!strict
-- RewardService: thưởng khi hạ quái. Người đủ ngưỡng sát thương (MobService đã lọc) nhận TRỌN vàng, XP, vật phẩm; mỗi con chỉ phát một lần.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CombatRules = require(ReplicatedStorage.DBB.CombatRules)
local Config = require(ReplicatedStorage.DBB.Config)
local Remotes = require(ReplicatedStorage.DBB.Remotes)
local Types = require(ReplicatedStorage.DBB.Types)
local RewardRules = require(ServerScriptService.DBB.Rules.RewardRules)
local GrowthService = require(ServerScriptService.DBB.Services.GrowthService)
local MobService = require(ServerScriptService.DBB.Services.MobService)
local PlayerService = require(ServerScriptService.DBB.Services.PlayerService)

local RewardService = {}
RewardService.__index = RewardService

type State = { players: PlayerService.PlayerService, growth: GrowthService.GrowthService, rng: Random }
export type RewardService = typeof(setmetatable({} :: State, RewardService))
export type Amount = { gold: number?, xp: number?, items: { { id: string, count: number } }? }

function RewardService.new(players: PlayerService.PlayerService, growth: GrowthService.GrowthService, mobs: MobService.MobService): RewardService
	local self = setmetatable({ players = players, growth = growth, rng = Random.new() } :: State, RewardService)
	mobs:OnDown(function(entry, winners)
		self:MobDown(entry, winners)
	end)
	return self
end

-- Cộng thưởng cho một người và báo client. source: "Mob", "Boss", "Quest"...
function RewardService.Grant(self: RewardService, userId: number, amount: Amount, source: string, position: Vector3?)
	local session = self.players:Get(userId)
	if not session then
		return
	end
	local gold, xp = math.floor(amount.gold or 0), math.floor(amount.xp or 0)
	session.gold.Value += gold
	for _, item in amount.items or {} do
		local items = session.profile.items
		items[item.id] = (items[item.id] or 0) + item.count
	end
	self.growth:AddXp(userId, xp)
	local payload: Types.Reward = { gold = gold, xp = xp, items = amount.items, position = position, source = source }
	Remotes.get("Reward"):FireClient(session.player, payload)
end

-- Mỗi người đủ ngưỡng nhận phần của mình; entry.paid ghi lại để đội Story đọc
function RewardService.MobDown(self: RewardService, entry: MobService.Entry, winners: { number })
	local def = Config.Mobs[entry.kind]
	local position = Vector3.new(entry.brain.x, entry.brain.y, entry.brain.z)
	local paid: { [number]: { gold: number, xp: number } } = {}
	for _, userId in winners do
		local session = self.players:Get(userId)
		local level = if session and session.main then session.main.level else entry.level
		if session and not paid[userId] and session.player:GetAttribute("Idle") ~= true then -- treo máy thì không có thưởng
			local factor = CombatRules.xpFactor(entry.level, level, Config.Combat)
			local amount: Amount = {
				xp = RewardRules.xp(def.xp, entry.level, Config.Stats.LevelGrowth, factor),
				gold = RewardRules.gold(def.gold, entry.level, Config.Combat.GoldPerLevel),
				items = RewardRules.items(Config.Items.mobDrops[entry.kind], function()
					return self.rng:NextNumber()
				end),
			}
			paid[userId] = { gold = amount.gold :: number, xp = amount.xp :: number }
			self:Grant(userId, amount, "Mob", position)
		end
	end
	entry.paid = paid
end

return RewardService
