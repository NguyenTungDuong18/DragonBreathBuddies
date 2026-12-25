--!strict
-- TravelService: dịch chuyển tới cổng vùng trong rừng (BambooLayout.Gates) và chỗ đặt chân của từng đảo (WorldLayout.Arrivals). Cấm khi ngất hoặc vừa đánh nhau.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.DBB.Config)
local Remotes = require(ReplicatedStorage.DBB.Remotes)
local WorldLayout = require(ReplicatedStorage.DBB.WorldLayout)
local CombatService = require(ServerScriptService.DBB.Services.CombatService)
local NestService = require(ServerScriptService.DBB.Services.NestService)
local PlayerService = require(ServerScriptService.DBB.Services.PlayerService)

local TravelService = {}
TravelService.__index = TravelService

type State = {
	players: PlayerService.PlayerService,
	combat: CombatService.CombatService,
	nests: NestService.NestService,
	places: { [string]: CFrame },
}
export type TravelService = typeof(setmetatable({} :: State, TravelService))

function TravelService.new(
	players: PlayerService.PlayerService,
	combat: CombatService.CombatService,
	nests: NestService.NestService,
	gates: { [string]: CombatService.Gate },
	plaza: CFrame
): TravelService
	local places = { Plaza = plaza }
	for _, list in { gates, WorldLayout.Arrivals :: any } do
		for id, gate in list do
			places[id] = CombatService.gatePose(gate)
		end
	end
	local state: State = { players = players, combat = combat, nests = nests, places = places }
	return setmetatable(state, TravelService)
end

-- Vừa đánh, đang ngất thì không được đi
function TravelService.Allowed(self: TravelService, userId: number, now: number): boolean
	local session = self.players:Get(userId)
	if not session or not self.players:GetPosition(userId) then
		return false
	elseif self.combat:IsDown(userId, now) or self.combat:InCombat(userId, now, Config.Combat.TravelBlock) then
		Remotes.get("Notice"):FireClient(session.player, "TravelBlocked")
		return false
	end
	return true
end

function TravelService.Go(self: TravelService, userId: number, placeId: string, now: number)
	local place = self.places[placeId]
	if place and self:Allowed(userId, now) then
		self.nests:Travel(userId, place)
		self.combat:Grace(userId, now)
	end
end

return TravelService
