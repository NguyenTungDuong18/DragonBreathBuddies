--!strict
-- ZoneService: vùng nào đã mở với ai. Trả Vảy Vàng một lần, mở vĩnh viễn (nằm trong hồ sơ).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.DBB.Config)
local Remotes = require(ReplicatedStorage.DBB.Remotes)
local PlayerService = require(ServerScriptService.DBB.Services.PlayerService)
local ProfileService = require(ServerScriptService.DBB.Services.ProfileService)

local ZoneService = {}
ZoneService.__index = ZoneService

type State = { players: PlayerService.PlayerService, profiles: ProfileService.ProfileService }
export type ZoneService = typeof(setmetatable({} :: State, ZoneService))

function ZoneService.new(players: PlayerService.PlayerService, profiles: ProfileService.ProfileService): ZoneService
	local state: State = { players = players, profiles = profiles }
	return setmetatable(state, ZoneService)
end

-- Báo cho client các vùng đã mở từ lần chơi trước
function ZoneService.Restore(self: ZoneService, userId: number)
	local session = self.players:Get(userId)
	if session then
		for zoneId in session.profile.zones do
			session.player:SetAttribute("Zone_" .. zoneId, true)
		end
	end
end

function ZoneService.IsOpen(self: ZoneService, userId: number, zoneId: string?): boolean
	local session = self.players:Get(userId)
	return zoneId == nil or (session ~= nil and session.profile.zones[zoneId] == true)
end

function ZoneService.Unlock(self: ZoneService, userId: number, zoneId: string)
	local session = self.players:Get(userId)
	if not session or session.profile.zones[zoneId] then
		return
	end
	for _, zone in Config.Zones do
		if zone.id == zoneId then
			if session.gold.Value < zone.price then
				Remotes.get("Notice"):FireClient(session.player, "NotEnoughGold")
				return
			end
			session.gold.Value -= zone.price
			session.profile.zones[zoneId] = true
			session.player:SetAttribute("Zone_" .. zoneId, true)
			self.profiles:RequestSave(userId)
			Remotes.get("Notice"):FireClient(session.player, "ZoneOpened")
		end
	end
end

return ZoneService
