--!strict
-- StatService: cộng điểm, tự cộng, tẩy điểm chỉ số cho mọi rồng trong bộ sưu tập.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.DBB.Config)
local Remotes = require(ReplicatedStorage.DBB.Remotes)
local StatRules = require(ReplicatedStorage.DBB.StatRules)
local Types = require(ReplicatedStorage.DBB.Types)
local DragonRules = require(ServerScriptService.DBB.Rules.DragonRules)
local DragonService = require(ServerScriptService.DBB.Services.DragonService)
local GrowthService = require(ServerScriptService.DBB.Services.GrowthService)
local PlayerService = require(ServerScriptService.DBB.Services.PlayerService)

local StatService = {}
StatService.__index = StatService

type State = { players: PlayerService.PlayerService, growth: GrowthService.GrowthService, dragons: DragonService.DragonService }
export type StatService = typeof(setmetatable({} :: State, StatService))

local RESET_ITEM = "SuongQuen"

function StatService.new(players: PlayerService.PlayerService, growth: GrowthService.GrowthService, dragons: DragonService.DragonService): StatService
	local state: State = { players = players, growth = growth, dragons = dragons }
	return setmetatable(state, StatService)
end

local function find(self: StatService, userId: number, dragonId: string): (PlayerService.Session?, Types.Dragon?)
	local session = self.players:Get(userId)
	return session, if session then (DragonRules.find(session.profile.dragons, dragonId)) else nil
end

local function apply(self: StatService, userId: number, dragon: Types.Dragon, stats: Types.Stats)
	self.growth:SetStats(userId, dragon, stats)
	self.dragons:Sync(userId)
end

function StatService.Spend(self: StatService, userId: number, dragonId: string, add: any)
	local _, dragon = find(self, userId, dragonId)
	if dragon and StatRules.canAdd(dragon.stats, add, dragon.level, Config.Stats) then
		apply(self, userId, dragon, StatRules.add(dragon.stats, add))
	end
end

function StatService.Auto(self: StatService, userId: number, dragonId: string, on: boolean)
	local _, dragon = find(self, userId, dragonId)
	if dragon and dragon.autoStats ~= on then
		dragon.autoStats = on
		apply(self, userId, dragon, if on then StatRules.auto(dragon.stats, dragon.level, Config.Stats) else dragon.stats)
	end
end

-- Lần đầu miễn phí, sau đó tốn một Sương Quên. Tẩy xong thì tắt tự cộng, không thì điểm bị cộng lại ngay.
function StatService.Reset(self: StatService, userId: number, dragonId: string)
	local session, dragon = find(self, userId, dragonId)
	if not session or not dragon or StatRules.spent(dragon.stats) == 0 then
		return
	end
	local profile = session.profile
	if profile.freeReset then
		profile.freeReset = false
	elseif (profile.items[RESET_ITEM] or 0) > 0 then
		profile.items[RESET_ITEM] -= 1
	else
		Remotes.get("Notice"):FireClient(session.player, "NeedDew")
		return
	end
	dragon.autoStats = false
	apply(self, userId, dragon, StatRules.empty())
end

return StatService
