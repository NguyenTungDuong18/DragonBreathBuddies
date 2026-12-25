--!strict
-- StoryHandlers: các remote của Mốc 7. Chỉ kiểm tần suất, kiểu dữ liệu rồi gọi service, giống RemoteHandlers.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.DBB.Config)
local Remotes = require(ReplicatedStorage.DBB.Remotes)
local RateLimiter = require(ServerScriptService.DBB.Rules.RateLimiter)

local StoryHandlers = {}

local limiter = RateLimiter.new(Config.Breath.MaxRequestsPerSecond)

-- story: Story/Game.Game (không require kiểu để tránh vòng lặp module)
function StoryHandlers.bind(story: any)
	local function on(name: string, handler: (player: Player, now: number, ...any) -> ())
		Remotes.get(name).OnServerEvent:Connect(function(player: Player, ...: any)
			local now = Workspace:GetServerTimeNow()
			if limiter:Allow(player.UserId, now) then
				handler(player, now, ...)
			end
		end)
	end

	on("FusionCast", function(player, now, aim, targetId)
		if typeof(aim) == "Vector3" and (targetId == nil or type(targetId) == "string") then
			local reason = story.fusion:Cast(player.UserId, { x = aim.X, y = aim.Y, z = aim.Z }, targetId, now)
			if reason then
				Remotes.get("SkillDenied"):FireClient(player, { slot = 3, reason = reason })
			end
		end
	end)
	on("SetCompanion", function(player, _, dragonId)
		if dragonId == nil or type(dragonId) == "string" then
			story.companions:Set(player.UserId, dragonId)
		end
	end)
	on("Evolve", function(player, _, dragonId)
		if type(dragonId) == "string" then
			story.companions:Evolve(player.UserId, dragonId)
		end
	end)
	on("EquipSeal", function(player, _, dragonId, sealId)
		if type(dragonId) == "string" and (sealId == nil or type(sealId) == "string") then
			story.seals:Equip(player.UserId, dragonId, sealId)
		end
	end)
	on("MergeSeals", function(player, _, kind, tier)
		if type(kind) == "string" and type(tier) == "number" then
			story.seals:Merge(player.UserId, kind, tier)
		end
	end)
	on("ExchangeShards", function(player, _, kind)
		if type(kind) == "string" then
			story.seals:Exchange(player.UserId, kind)
		end
	end)
	on("TrackQuest", function(player, _, questId)
		if questId == "SkipTutorial" then -- chuỗi chính chỉ có một bước mỗi lúc, bước đó luôn được theo dõi sẵn
			story.quests:SkipTutorial(player.UserId)
		end
	end)
	on("ClaimQuest", function(player, _, questId)
		if type(questId) == "string" then
			story.quests:Claim(player.UserId, questId)
		end
	end)
	on("UseWhistle", function(player, now)
		story.whistle:Use(player.UserId, now)
	end)
	on("AdminAction", function(player, now, action, args)
		story.admin:Run(player.UserId, action, args, now)
	end)
	Players.PlayerRemoving:Connect(function(player)
		limiter:Remove(player.UserId)
	end)
end

return StoryHandlers
