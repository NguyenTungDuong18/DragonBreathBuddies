--!strict
-- Host: dựng Ctx thật từ các Service của server. Chỗ duy nhất Story chạm vào Vector3, Instance và Service của đội khác.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local BambooLayout = require(ReplicatedStorage.DBB.BambooLayout)
local Remotes = require(ReplicatedStorage.DBB.Remotes)
local Species = require(ReplicatedStorage.DBB.Species)
local Ctx = require(ServerScriptService.DBB.Story.Ctx)
local Fighter = require(ServerScriptService.DBB.Rules.Fighter)
local CombatService = require(ServerScriptService.DBB.Services.CombatService)
local DragonService = require(ServerScriptService.DBB.Services.DragonService)
local GrowthService = require(ServerScriptService.DBB.Services.GrowthService)
local MobService = require(ServerScriptService.DBB.Services.MobService)
local MotionService = require(ServerScriptService.DBB.Services.MotionService)
local MountService = require(ServerScriptService.DBB.Services.MountService)
local PlayerService = require(ServerScriptService.DBB.Services.PlayerService)
local ProfileService = require(ServerScriptService.DBB.Services.ProfileService)
local RewardService = require(ServerScriptService.DBB.Services.RewardService)
local SkillService = require(ServerScriptService.DBB.Services.SkillService)

export type Services = {
	players: PlayerService.PlayerService,
	combat: CombatService.CombatService,
	mobs: MobService.MobService,
	skills: SkillService.SkillService,
	rewards: RewardService.RewardService,
	growth: GrowthService.GrowthService,
	mounts: MountService.MountService,
	dragons: DragonService.DragonService,
	motion: MotionService.MotionService,
	profiles: ProfileService.ProfileService,
}

local Host = {}

local PURIFY_BOSS = 5 -- giây thanh tẩy của boss trước khi xóa, để client diễn xong cảnh nở hoa

local function clock(): number
	return Workspace:GetServerTimeNow()
end

local function vector(p: Ctx.Pos): Vector3
	return Vector3.new(p.x, p.y, p.z)
end

-- Bảng { x, y, z } ở cấp đầu của payload thành Vector3
local function wire(payload: any): any
	local result = {}
	for key, value in payload do
		result[key] = if type(value) == "table" and value.x and value.y and value.z then vector(value) else value
	end
	return result
end

function Host.new(services: Services): Ctx.Ctx
	local players, combat, mobs = services.players, services.combat, services.mobs

	local function playerOf(userId: number): Player?
		local session = players:Get(userId)
		return if session then session.player else nil
	end
	local function info(entry: MobService.Entry): Ctx.MobInfo
		local b = entry.brain
		return {
			id = entry.id, kind = entry.kind, tier = entry.tier, level = entry.level, element = entry.element,
			hp = b.hp, hpMax = b.hpMax, x = b.x, y = b.y, z = b.z, radius = b.def.radius,
			slow = if clock() < b.slowUntil then b.slowPct else 0,
		}
	end

	return {
		now = clock,
		random = function()
			return math.random()
		end,
		isStudio = function()
			return RunService:IsStudio()
		end,
		isTestServer = function()
			return game.PrivateServerId ~= ""
		end,
		ownerId = function()
			return if game.CreatorType == Enum.CreatorType.User then game.CreatorId else 0 -- game của nhóm: thêm người ở AdminService
		end,
		log = function(line)
			print("[DBB Admin] " .. line)
		end,
		fireAll = function(remote, payload)
			Remotes.get(remote):FireAllClients(wire(payload))
		end,
		fireTo = function(userId, remote, payload)
			local player = playerOf(userId)
			if player then
				Remotes.get(remote):FireClient(player, wire(payload))
			end
		end,
		notice = function(userId, key)
			local player = playerOf(userId)
			if player then
				Remotes.get("Notice"):FireClient(player, key)
			end
		end,
		species = function(id)
			return Species.get(id)
		end,
		userIds = function()
			local list = {}
			for userId in players.sessions do
				table.insert(list, userId)
			end
			return list
		end,
		session = function(userId)
			return players:Get(userId)
		end,
		name = function(userId)
			local player = playerOf(userId)
			return if player then player.DisplayName else tostring(userId)
		end,
		position = function(userId)
			local p = players:GetPosition(userId)
			return if p then { x = p.X, y = p.Y, z = p.Z } else nil
		end,
		look = function(userId)
			local player = playerOf(userId)
			local character = player and player.Character
			local look = if character then character:GetPivot().LookVector else Vector3.zero
			local flat = math.sqrt(look.X * look.X + look.Z * look.Z)
			if flat < 0.01 then
				return 0, -1
			end
			return look.X / flat, look.Z / flat
		end,
		attr = function(userId, name)
			local player = playerOf(userId)
			return if player then player:GetAttribute(name) else nil
		end,
		setAttr = function(userId, name, value)
			local player = playerOf(userId)
			if player then
				player:SetAttribute(name, value)
			end
		end,
		sync = function(userId)
			services.dragons:Sync(userId)
		end,
		save = function(userId)
			services.profiles:RequestSave(userId)
		end,
		refresh = function(userId)
			services.growth:Refresh(userId)
		end,
		grant = function(userId, amount, source, position)
			services.rewards:Grant(userId, amount, source, if position then vector(position) else nil)
		end,
		evolve = function(userId, dragon)
			return services.growth:Evolve(userId, dragon)
		end,
		setCompanion = function(userId, dragon)
			local session = players:Get(userId)
			if session and session.main then
				services.growth:SetMain(userId, session.main, dragon)
			end
		end,
		mount = function(userId, on)
			services.mounts:Request(userId, on)
		end,
		travel = function(userId, area)
			local gate = BambooLayout.Gates[area]
			if gate then
				services.motion:Place(userId, CombatService.gatePose(gate))
			end
			return gate ~= nil
		end,
		combat = {
			damage = function(userId, amount, from, kind, by)
				return combat:DamagePlayer(userId, amount, vector(from), kind, clock(), by)
			end,
			hpMax = function(userId)
				return combat:HpMax(userId) or 0
			end,
			isDown = function(userId)
				return combat:IsDown(userId, clock())
			end,
			heal = function(userId, amount)
				combat:Heal(userId, amount, clock())
			end,
			addMana = function(userId, amount)
				combat:AddMana(userId, amount)
			end,
			stun = function(userId, seconds)
				combat:Stun(userId, seconds, clock())
			end,
			unstun = function(userId)
				combat:Unstun(userId)
			end,
			setImmune = function(userId, seconds)
				combat:SetImmune(userId, seconds, clock())
			end,
			setOverride = function(userId, o)
				combat:SetOverride(userId, if o
					then { levelCap = o.levelCap, reviveAfter = o.reviveAfter, reviveAt = vector(o.reviveAt) + Vector3.new(0, 4, 0) }
					else nil)
			end,
			useFusion = function(userId, cooldown): string?
				local f, now = combat:Get(userId), clock()
				if not f then
					return "Locked"
				end
				local reason = Fighter.denied(f, "fusion", 0, now)
				if not reason then
					Fighter.spend(f, "fusion", 0, cooldown, now)
					combat:PublishTimers(userId)
				end
				return reason
			end,
		},
		mobs = {
			spawn = function(kind, at, level, options)
				return mobs:Spawn(kind, vector(at), level, options :: any)
			end,
			get = function(id)
				local entry = mobs:Get(id)
				return if entry and not entry.dead then info(entry) else nil
			end,
			near = function(x, z, radius)
				local found = mobs:Nearby(x, z, radius)
				table.sort(found, function(a: any, b: any)
					return a.distance < b.distance
				end)
				local list = {}
				for _, item in found do
					table.insert(list, info(item.entry))
				end
				return list
			end,
			remove = function(id)
				mobs:Remove(id)
			end,
			damage = function(id, amount, userId, kind)
				return mobs:Damage(id, amount, userId, kind)
			end,
			heal = function(id, amount)
				mobs:Heal(id, amount)
			end,
			setImmune = function(id, on)
				mobs:SetImmune(id, on)
			end,
			setTakenMult = function(id, mult)
				mobs:SetTakenMult(id, mult)
			end,
			setAttr = function(id, name, value)
				mobs:SetAttr(id, name, value)
			end,
			setState = function(id, state)
				local entry = mobs:Get(id)
				if entry and entry.brain.state ~= state then
					mobs:SetAttr(id, "State", state)
				end
			end,
			setPose = function(id, x, y, z, yaw)
				mobs:SetPose(id, x, y, z, yaw)
			end,
			slow = function(id, pct, seconds)
				mobs:Slow(id, pct, seconds, clock())
			end,
			freeze = function(id, seconds)
				mobs:Freeze(id, seconds, clock())
			end,
			vuln = function(id, mult, seconds)
				mobs:Vuln(id, mult, clock() + seconds)
			end,
			pull = function(id, cx, cz, distance)
				mobs:Pull(id, cx, cz, distance)
			end,
			onDown = function(listener)
				mobs:OnDown(function(entry, winners)
					if entry.tier == "boss" then
						entry.removeAt = clock() + PURIFY_BOSS
					end
					local b = entry.brain
					listener({
						id = entry.id, kind = entry.kind, tier = entry.tier, level = entry.level,
						x = b.x, y = b.y, z = b.z, winners = winners, paid = entry.paid or {},
					})
				end)
			end,
		},
		onCast = function(listener)
			services.skills:OnCast(function(userId, slot, targets)
				listener(userId, slot, targets)
			end)
		end,
		arena = {
			x = BambooLayout.Arena.x,
			y = BambooLayout.Arena.y,
			z = BambooLayout.Arena.z,
			radius = BambooLayout.Arena.radius,
			rim = BambooLayout.ArenaRim,
			stumps = BambooLayout.Stumps,
			entrance = BambooLayout.Gates.SanMocTinh,
		},
		areaAt = BambooLayout.areaAt,
		groundAt = BambooLayout.groundAt,
	}
end

return Host
