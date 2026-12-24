--!strict
-- RemoteHandlers: giống Controller trong ASP.NET. Chỉ kiểm tra đầu vào rồi gọi Service.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.DBB.Config)
local Remotes = require(ReplicatedStorage.DBB.Remotes)
local RateLimiter = require(ServerScriptService.DBB.Rules.RateLimiter)
local BreathService = require(ServerScriptService.DBB.Services.BreathService)
local BuddyService = require(ServerScriptService.DBB.Services.BuddyService)
local CrystalService = require(ServerScriptService.DBB.Services.CrystalService)
local FusionService = require(ServerScriptService.DBB.Services.FusionService)
local DragonService = require(ServerScriptService.DBB.Services.DragonService)
local EggService = require(ServerScriptService.DBB.Services.EggService)
local GrowthService = require(ServerScriptService.DBB.Services.GrowthService)
local MountService = require(ServerScriptService.DBB.Services.MountService)
local NestService = require(ServerScriptService.DBB.Services.NestService)
local PlayerService = require(ServerScriptService.DBB.Services.PlayerService)
local ZoneService = require(ServerScriptService.DBB.Services.ZoneService)

export type Services = {
	players: PlayerService.PlayerService,
	crystals: CrystalService.CrystalService,
	fusion: FusionService.FusionService,
	buddies: BuddyService.BuddyService,
	breath: BreathService.BreathService,
	growth: GrowthService.GrowthService,
	mounts: MountService.MountService,
	zones: ZoneService.ZoneService,
	dragons: DragonService.DragonService,
	eggs: EggService.EggService,
	nests: NestService.NestService,
}

local RemoteHandlers = {}

local startLimiter = RateLimiter.new(Config.Breath.MaxRequestsPerSecond)
local stopLimiter = RateLimiter.new(Config.Breath.MaxRequestsPerSecond)
local otherLimiter = RateLimiter.new(Config.Breath.MaxRequestsPerSecond)

local function debugAction(services: Services, player: Player, action: string, now: number)
	local position = services.players:GetPosition(player.UserId)
	local character = player.Character
	if not position or not character then
		return
	end
	if action == "Tornado" then
		local look = character:GetPivot().LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		local direction = if flat.Magnitude > 0.01 then flat.Unit else Vector3.zAxis
		local side = direction:Cross(Vector3.yAxis) * 4
		services.fusion:StartStorm({
			recipe = "FireTornado",
			ground = position + direction * Config.Debug.TornadoDistance - Vector3.new(0, 3, 0),
			from = { position - side, position + side },
			elements = { "Fire", "Wind" },
			keys = {},
			userIds = { player.UserId },
			power = Config.Breath.BasePower * 2 * Config.Fusion.Multiplier,
			scale = 1,
		}, now)
	elseif action == "Grow" then
		services.growth:RaiseStage(player.UserId)
	elseif action == "Gold" then
		local session = services.players:Get(player.UserId)
		if session then
			session.gold.Value += 5000
		end
	elseif action == "Cave" then
		-- Mở Động Ngọc rồi đứng cạnh viên ngọc gần tâm động nhất
		local session = services.players:Get(player.UserId)
		local spot, best = nil :: Vector3?, math.huge
		for _, crystal in services.crystals.crystals do
			local away = (crystal.position - Vector3.new(0, 10, -340)).Magnitude
			if crystal.position.Z < -240 and away < best then
				spot, best = crystal.position, away
			end
		end
		if session and spot then
			session.gold.Value += Config.Zones[1].price
			services.zones:Unlock(player.UserId, Config.Zones[1].id)
			services.nests:Travel(player.UserId, CFrame.new(spot + Vector3.new(0, 6, 9)))
		end
	elseif action == "Legendary" or action == "Mythic" then
		local session = services.players:Get(player.UserId)
		services.eggs:Hatch(player.UserId, session and session.element or "Fire", 1, now, action)
	elseif action == "Buddy" then
		-- Chọn viên ngọc gần nhất làm mục tiêu
		local bestId, bestDistance = "", Config.Breath.Range
		for id, crystal in services.crystals.crystals do
			local distance = (crystal.position - position).Magnitude
			if crystal.alive and distance < bestDistance then
				bestId, bestDistance = id, distance
			end
		end
		services.buddies:ForceBreath(player.UserId, bestId, now)
	end
end

function RemoteHandlers.bind(services: Services)
	-- Hầu hết yêu cầu đều qua cùng ba bước: đúng tần suất, đúng kiểu dữ liệu, rồi mới gọi Service
	local function on(name: string, handler: (userId: number, now: number, ...any) -> ())
		Remotes.get(name).OnServerEvent:Connect(function(player: Player, ...: any)
			local now = Workspace:GetServerTimeNow()
			if otherLimiter:Allow(player.UserId, now) then
				services.players:MarkActive(player.UserId, now)
				handler(player.UserId, now, ...)
			end
		end)
	end

	on("ChooseElement", function(userId, now, element)
		local session = services.players:Get(userId)
		if type(element) == "string" and session and #session.profile.dragons == 0 then
			services.eggs:Hatch(userId, element, 1, now)
		end
	end)
	on("HatchEgg", function(userId, now, element, zone)
		if type(element) == "string" and (zone == nil or type(zone) == "number") then
			services.eggs:Hatch(userId, element, zone or 1, now)
		end
	end)
	on("SelectDragon", function(userId, _, dragonId)
		if type(dragonId) == "string" then
			services.dragons:Select(userId, dragonId)
			services.nests:Refresh(userId)
		end
	end)
	on("ReleaseDragon", function(userId, _, dragonId)
		if type(dragonId) == "string" then
			services.dragons:Release(userId, dragonId)
		end
	end)
	on("LockDragon", function(userId, _, dragonId, locked)
		if type(dragonId) == "string" and type(locked) == "boolean" then
			services.dragons:Lock(userId, dragonId, locked)
		end
	end)
	on("NameDragon", function(userId, _, dragonId, nameKey)
		if type(dragonId) == "string" and type(nameKey) == "string" then
			services.dragons:Name(userId, dragonId, nameKey)
		end
	end)
	on("GoToNest", function(userId, now)
		services.nests:GoTo(userId, now)
	end)
	on("SaveSetting", function(userId, _, key, value)
		if type(key) == "string" then
			services.dragons:SaveSetting(userId, key, value)
		end
	end)
	on("Mount", function(userId, _, want)
		if type(want) == "boolean" then
			services.mounts:Request(userId, want)
		end
	end)
	on("UnlockZone", function(userId, _, zoneId)
		if type(zoneId) == "string" then
			services.zones:Unlock(userId, zoneId)
		end
	end)

	Remotes.get("BreathStart").OnServerEvent:Connect(function(player: Player, targetId: any)
		local now = Workspace:GetServerTimeNow()
		if not startLimiter:Allow(player.UserId, now) or type(targetId) ~= "string" then
			return
		end
		if not services.breath:Start(player.UserId, targetId, now) then
			services.breath:Reject(player, now)
		end
	end)

	Remotes.get("BreathStop").OnServerEvent:Connect(function(player: Player)
		local now = Workspace:GetServerTimeNow()
		if stopLimiter:Allow(player.UserId, now) then
			services.players:MarkActive(player.UserId, now) -- có nhấn thả nút thật
			services.breath:Stop(player.UserId, now)
		end
	end)

	Remotes.get("DebugAction").OnServerEvent:Connect(function(player: Player, action: any)
		local now = Workspace:GetServerTimeNow()
		if RunService:IsStudio() and otherLimiter:Allow(player.UserId, now) and type(action) == "string" then
			debugAction(services, player, action, now)
		end
	end)
end

function RemoteHandlers.removePlayer(userId: number)
	startLimiter:Remove(userId)
	stopLimiter:Remove(userId)
	otherLimiter:Remove(userId)
end

return RemoteHandlers
