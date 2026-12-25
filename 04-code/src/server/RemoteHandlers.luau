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
local CombatService = require(ServerScriptService.DBB.Services.CombatService)
local DragonService = require(ServerScriptService.DBB.Services.DragonService)
local EggService = require(ServerScriptService.DBB.Services.EggService)
local GrowthService = require(ServerScriptService.DBB.Services.GrowthService)
local MobService = require(ServerScriptService.DBB.Services.MobService)
local MountService = require(ServerScriptService.DBB.Services.MountService)
local NestService = require(ServerScriptService.DBB.Services.NestService)
local PlayerService = require(ServerScriptService.DBB.Services.PlayerService)
local SkillService = require(ServerScriptService.DBB.Services.SkillService)
local StatService = require(ServerScriptService.DBB.Services.StatService)
local TravelService = require(ServerScriptService.DBB.Services.TravelService)

export type Services = {
	players: PlayerService.PlayerService,
	combat: CombatService.CombatService,
	mobs: MobService.MobService,
	skills: SkillService.SkillService,
	breath: BreathService.BreathService,
	growth: GrowthService.GrowthService,
	mounts: MountService.MountService,
	dragons: DragonService.DragonService,
	eggs: EggService.EggService,
	nests: NestService.NestService,
	stats: StatService.StatService,
	travel: TravelService.TravelService,
}

local RemoteHandlers = {}

-- Bấm phun, ngắm, chiêu và lướt đếm riêng để bấm dồn thứ này không nuốt mất thứ kia
local breathLimiter = RateLimiter.new(Config.Breath.MaxRequestsPerSecond * 2) -- bấm và nhả
local aimLimiter = RateLimiter.new(Config.Breath.AimPerSecond + 5) -- nới để gói tới dồn cục không bị rớt
local actionLimiter = RateLimiter.new(Config.Combat.ActionsPerSecond)
local otherLimiter = RateLimiter.new(Config.Breath.MaxRequestsPerSecond)

-- Lệnh thử, chỉ chạy trong Studio
local function debugAction(services: Services, player: Player, action: string, now: number)
	local userId = player.UserId
	local session, position = services.players:Get(userId), services.players:GetPosition(userId)
	if not session or not position then
		return
	end
	if action == "Grow" then
		services.growth:AddLevels(userId, 5)
	elseif action == "Evolve" and session.main then
		services.growth:Evolve(userId, session.main)
	elseif action == "Gold" then
		session.gold.Value += 5000
	elseif action == "Mana" then
		services.combat:AddMana(userId, 1e4)
	elseif action == "God" then
		services.combat:SetImmune(userId, 600, now)
	elseif action == "Mobs" then -- mỗi loại quái một con quanh mình, đúng cấp mình
		for i, kind in { "MangTinh", "CuMoc", "TreGay", "TreTramDot" } do
			local a = i * math.pi / 2
			local at = position + Vector3.new(math.cos(a) * 16, -3, math.sin(a) * 16)
			services.mobs:Spawn(kind, at, session.main and session.main.level or 1)
		end
	elseif action == "Legendary" or action == "Mythic" then
		services.eggs:Hatch(userId, session.element or "Fire", now, action)
	else
		services.travel:Go(userId, action, now) -- "BiaRung", "SuoiDomDom", "RungSau", "SanMocTinh", "Plaza"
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
			services.eggs:Hatch(userId, element, now)
		end
	end)
	on("HatchEgg", function(userId, now, element)
		if type(element) == "string" then
			services.eggs:Hatch(userId, element, now)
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
		if services.travel:Allowed(userId, now) then
			services.nests:GoTo(userId, now)
		end
	end)
	on("SaveSettings", function(userId, _, patch)
		if type(patch) == "table" then
			services.dragons:SaveSettings(userId, patch)
		end
	end)
	on("SpendPoints", function(userId, _, dragonId, add)
		if type(dragonId) == "string" then
			services.stats:Spend(userId, dragonId, add)
		end
	end)
	on("AutoPoints", function(userId, _, dragonId, want)
		if type(dragonId) == "string" and type(want) == "boolean" then
			services.stats:Auto(userId, dragonId, want)
		end
	end)
	on("ResetPoints", function(userId, _, dragonId)
		if type(dragonId) == "string" then
			services.stats:Reset(userId, dragonId)
		end
	end)
	on("Travel", function(userId, now, placeId)
		if type(placeId) == "string" then
			services.travel:Go(userId, placeId, now)
		end
	end)
	on("Mount", function(userId, _, want)
		if type(want) == "boolean" then
			services.mounts:Request(userId, want)
		end
	end)
	local function onLimited(remote: any, limiter: RateLimiter.RateLimiter, handler: (player: Player, now: number, ...any) -> ())
		remote.OnServerEvent:Connect(function(player: Player, ...: any)
			local now = Workspace:GetServerTimeNow()
			if limiter:Allow(player.UserId, now) then
				handler(player, now, ...)
			end
		end)
	end
	onLimited(Remotes.get("BreathStart"), breathLimiter, function(player, now, aim)
		services.players:MarkActive(player.UserId, now) -- có nhấn thả nút thật
		services.breath:Start(player.UserId, aim, now)
	end)
	onLimited(Remotes.unreliable("BreathAim"), aimLimiter, function(player, _, aim)
		services.breath:Aim(player.UserId, aim)
	end)
	-- Nhả nút thì không bao giờ được bỏ qua: rớt lệnh này là phun mãi. Stop khi không phun thì không làm gì.
	Remotes.get("BreathStop").OnServerEvent:Connect(function(player: Player)
		services.breath:Stop(player.UserId)
	end)
	onLimited(Remotes.get("SkillCast"), actionLimiter, function(player, now, slot, aim, targetId)
		services.players:MarkActive(player.UserId, now)
		local reason = services.skills:Cast(player.UserId, slot, aim, targetId, now)
		if reason and (slot == 1 or slot == 2) then
			Remotes.get("SkillDenied"):FireClient(player, { slot = slot, reason = if reason == "Invalid" then "Locked" else reason })
		end
	end)
	onLimited(Remotes.get("Dash"), actionLimiter, function(player, now, direction)
		services.players:MarkActive(player.UserId, now)
		if typeof(direction) == "Vector3" then
			services.combat:Dash(player.UserId, direction, now)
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
	for _, limiter in { breathLimiter, aimLimiter, actionLimiter, otherLimiter } do
		limiter:Remove(userId)
	end
end

return RemoteHandlers
