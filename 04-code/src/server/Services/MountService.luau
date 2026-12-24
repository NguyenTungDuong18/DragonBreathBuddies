--!strict
-- MountService: trạng thái đang cưỡi do server giữ. Client chỉ xin, attribute Mounted là câu trả lời.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local GrowthRules = require(ReplicatedStorage.DBB.GrowthRules)
local Remotes = require(ReplicatedStorage.DBB.Remotes)
local PlayerService = require(ServerScriptService.DBB.Services.PlayerService)

local MountService = {}
MountService.__index = MountService

type State = { players: PlayerService.PlayerService }
export type MountService = typeof(setmetatable({} :: State, MountService))

function MountService.new(players: PlayerService.PlayerService): MountService
	local state: State = { players = players }
	return setmetatable(state, MountService)
end

local function set(session: PlayerService.Session, mounted: boolean)
	if session.mounted ~= mounted then
		session.mounted = mounted
		session.player:SetAttribute("Mounted", mounted)
	end
end

function MountService.Request(self: MountService, userId: number, want: boolean)
	local session = self.players:Get(userId)
	if not session then
		return
	elseif not want then
		set(session, false)
	elseif session.element and self.players:GetPosition(userId) then
		if GrowthRules.canRide(session.stage) or Workspace:GetServerTimeNow() < (session.borrowUntil or 0) then
			set(session, true)
		else
			Remotes.get("Notice"):FireClient(session.player, "NeedYouth")
		end
	end
end

-- Nhân vật ngã hoặc biến mất thì tự xuống rồng
function MountService.Step(self: MountService)
	for userId, session in self.players.sessions do
		if session.mounted and not self.players:GetPosition(userId) then
			set(session, false)
		end
	end
end

return MountService
