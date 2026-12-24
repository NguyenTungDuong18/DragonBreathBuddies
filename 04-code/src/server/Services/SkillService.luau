--!strict
-- SkillService: 8 chiêu (mỗi hệ 2). Server kiểm mana, hồi chiêu, tầm, giai đoạn, ngất; đạn bay do server tính theo thời gian.
-- Client chỉ gửi ý định (slot, aim, targetId). Hiệu ứng do client dựng từ SkillFired.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CombatRules = require(ReplicatedStorage.DBB.CombatRules)
local Config = require(ReplicatedStorage.DBB.Config)
local Remotes = require(ReplicatedStorage.DBB.Remotes)
local Types = require(ReplicatedStorage.DBB.Types)
local Fighter = require(ServerScriptService.DBB.Rules.Fighter)
local CombatService = require(ServerScriptService.DBB.Services.CombatService)
local MobService = require(ServerScriptService.DBB.Services.MobService)
local PlayerService = require(ServerScriptService.DBB.Services.PlayerService)

local SkillService = {}
SkillService.__index = SkillService

type Skill = Config.Skill
type Pending = { at: number, run: () -> () }
type Zone = { x: number, z: number, radius: number, untilAt: number, nextAt: number, userId: number, skill: Skill, level: number, power: number, element: string, kind: string }
type State = {
	players: PlayerService.PlayerService,
	combat: CombatService.CombatService,
	mobs: MobService.MobService,
	pending: { Pending },
	zones: { Zone },
	listeners: { (number, number, { string }, number) -> () },
	teleport: (number, CFrame) -> (), -- đặt nhân vật và quên quãng đường cũ (StormStep)
	rng: Random,
}
export type SkillService = typeof(setmetatable({} :: State, SkillService))

local C = Config.Combat
local ORIGIN_LIFT = Vector3.new(0, 2, 0)
local SLOT = { "skill1", "skill2" }

-- Chiêu của hệ ở ô 1 hoặc 2
local byElement: { [string]: { string } } = {}
for id, skill in Config.Skills do
	byElement[skill.element] = byElement[skill.element] or {}
	byElement[skill.element][skill.slot] = id
end

function SkillService.new(players: PlayerService.PlayerService, combat: CombatService.CombatService, mobs: MobService.MobService, teleport: (number, CFrame) -> ()): SkillService
	local state: State = { players = players, combat = combat, mobs = mobs, pending = {}, zones = {}, listeners = {}, teleport = teleport, rng = Random.new() }
	return setmetatable(state, SkillService)
end

-- Hook cho Ấn Rễ Thiêng và nhiệm vụ: (userId, slot, targetIds, now) sau mỗi lần tung chiêu thành công
function SkillService.OnCast(self: SkillService, listener: (number, number, { string }, number) -> ())
	table.insert(self.listeners, listener)
end

local function later(self: SkillService, at: number, run: () -> ())
	table.insert(self.pending, { at = at, run = run })
end

local function levelOf(session: PlayerService.Session): number
	local dragon = session.main
	return if dragon then math.min(dragon.level, session.levelCap or dragon.level) else 1
end

-- Một lần trúng: hệ số x sức, chênh cấp, khắc hệ
local function strike(self: SkillService, userId: number, entry: MobService.Entry, power: number, element: string, level: number, coef: number): number
	local amount = CombatRules.damage(power, coef, level, entry.level, element, entry.element, C)
	return self.mobs:Damage(entry.id, amount, userId, "Skill")
end

-- Mục tiêu còn sống trong vạch, gần trước, tối đa n. Vị trí quái lùi theo độ trễ mạng (tối đa 0,2 giây).
local function inLine(self: SkillService, ox: number, oz: number, dx: number, dz: number, length: number, width: number, lag: number, now: number, limit: number): { { entry: MobService.Entry, along: number } }
	local list: { { entry: MobService.Entry, along: number } } = {}
	for _, hit in self.mobs:Nearby(ox, oz, length + 10) do
		local entry = hit.entry
		local x, z = self.mobs:PositionAt(entry, lag, now)
		if CombatRules.lineHit(ox, oz, dx, dz, length, width, x, z, entry.brain.def.radius) then
			table.insert(list, { entry = entry, along = (x - ox) * dx + (z - oz) * dz })
		end
	end
	table.sort(list, function(a: { entry: MobService.Entry, along: number }, b: { entry: MobService.Entry, along: number })
		return a.along < b.along
	end)
	while #list > limit do
		table.remove(list)
	end
	return list
end

local function inCircle(self: SkillService, cx: number, cz: number, radius: number, limit: number): { MobService.Entry }
	local list: { MobService.Entry } = {}
	for _, hit in self.mobs:Nearby(cx, cz, radius) do
		table.insert(list, hit.entry)
	end
	while #list > limit do
		table.remove(list)
	end
	return list
end

-- Lửa đốt, Băng làm chậm... sau khi trúng
local function applyEffects(self: SkillService, userId: number, entry: MobService.Entry, skill: Skill, power: number, now: number)
	if skill.slowPct then
		self.mobs:Slow(entry.id, skill.slowPct / 100, skill.slowTime or 2, now)
	end
	if skill.freezeTime then
		self.mobs:Freeze(entry.id, skill.freezeTime, now)
	end
end

-- Vùng lửa, bão hút: gây sát thương theo nhịp trong vùng
local function addZone(self: SkillService, zone: Zone)
	table.insert(self.zones, zone)
end

local function explode(self: SkillService, userId: number, skill: Skill, x: number, z: number, power: number, level: number, element: string, now: number)
	for _, entry in inCircle(self, x, z, skill.radius or 8, skill.maxTargets) do
		strike(self, userId, entry, power, element, level, skill.coef)
		applyEffects(self, userId, entry, skill, power, now)
		if skill.burnCoef then
			self.mobs:Burn(entry.id, userId, skill.burnCoef * power, skill.burnTime or 3, now)
		end
	end
end


-- Ball: bay thẳng, nổ ở quái đầu tiên chạm hoặc cuối tầm
local function castBall(self: SkillService, userId: number, skill: Skill, ox: number, oz: number, dx: number, dz: number, lag: number, now: number): { string }
	local session = self.players:Get(userId) :: PlayerService.Session
	local power, level, element = session.skillPower, levelOf(session), session.element :: string
	local first = inLine(self, ox, oz, dx, dz, skill.range, 3, lag, now, 1)[1]
	local distance = if first then first.along else skill.range
	local ex, ez = ox + dx * distance, oz + dz * distance
	later(self, now + distance / (skill.speed or 90), function()
		local t = workspace:GetServerTimeNow()
		explode(self, userId, skill, ex, ez, power, level, element, t)
	end)
	return if first then { first.entry.id } else {}
end

-- Beam: xuyên mọi quái trên vạch, trúng lần lượt theo khoảng cách
local function castBeam(self: SkillService, userId: number, skill: Skill, ox: number, oz: number, dx: number, dz: number, lag: number, now: number): { string }
	local session = self.players:Get(userId) :: PlayerService.Session
	local power, level, element = session.skillPower, levelOf(session), session.element :: string
	local ids = {}
	for pass = 0, (skill.count or 1) - 1 do
		for _, hit in inLine(self, ox, oz, dx, dz, skill.range, skill.width or 4, lag, now, skill.maxTargets) do
			local entry = hit.entry
			if pass == 0 then
				table.insert(ids, entry.id)
			end
			later(self, now + hit.along / (skill.speed or 100) + pass * (skill.gap or 0), function()
				strike(self, userId, entry, power, element, level, skill.coef)
				applyEffects(self, userId, entry, skill, power, workspace:GetServerTimeNow())
			end)
		end
	end
	return ids
end

-- Vortex: bão ở điểm ngắm, hút và gây sát thương mỗi nhịp
local function castVortex(self: SkillService, userId: number, skill: Skill, ox: number, oz: number, dx: number, dz: number, _: number, now: number): { string }
	local session = self.players:Get(userId) :: PlayerService.Session
	local reach = math.min(skill.range, 25)
	local seconds = skill.duration or 2
	addZone(self, {
		x = ox + dx * reach, z = oz + dz * reach, radius = skill.radius or 14, untilAt = now + seconds,
		nextAt = now, userId = userId, skill = skill, level = levelOf(session), power = session.skillPower,
		element = session.element :: string, kind = "Vortex",
	})
	return {}
end

-- Burst: nở quanh mình sau một nhịp trễ, đóng băng
local function castBurst(self: SkillService, userId: number, skill: Skill, ox: number, oz: number, _: number, _: number, _: number, now: number): { string }
	local session = self.players:Get(userId) :: PlayerService.Session
	local power, level, element = session.skillPower, levelOf(session), session.element :: string
	later(self, now + (skill.delay or 0.3), function()
		local center = self.players:GetPosition(userId)
		local t = workspace:GetServerTimeNow()
		local cx, cz = if center then center.X else ox, if center then center.Z else oz
		for _, entry in inCircle(self, cx, cz, skill.radius or 16, skill.maxTargets) do
			strike(self, userId, entry, power, element, level, skill.coef)
			applyEffects(self, userId, entry, skill, power, t)
		end
	end)
	return {}
end

-- Chain: nhảy giữa các quái gần nhau, mỗi bước một nhịp ngắn
local function castChain(self: SkillService, userId: number, skill: Skill, ox: number, oz: number, dx: number, dz: number, lag: number, now: number): { string }
	local session = self.players:Get(userId) :: PlayerService.Session
	local power, level, element = session.skillPower, levelOf(session), session.element :: string
	local first = inLine(self, ox, oz, dx, dz, skill.range, 6, lag, now, 1)[1]
	local ids: { string } = {}
	if not first then
		return ids
	end
	local used: { [string]: boolean } = {}
	local current = first.entry
	for hop = 0, (skill.hops or 4) - 1 do
		used[current.id] = true
		table.insert(ids, current.id)
		local target = current
		later(self, now + hop * (skill.step or 0.08), function()
			strike(self, userId, target, power, element, level, skill.coef)
		end)
		local nextEntry, best = nil :: MobService.Entry?, math.huge
		for _, near in self.mobs:Nearby(current.brain.x, current.brain.z, skill.jump or 18) do
			if not used[near.entry.id] and near.distance < best then
				nextEntry, best = near.entry, near.distance
			end
		end
		if not nextEntry then
			break
		end
		current = nextEntry
	end
	return ids
end

-- Step: dịch chuyển tới điểm ngắm (tối đa tầm), nổ hai đầu
local function castStep(self: SkillService, userId: number, skill: Skill, ox: number, oz: number, dx: number, dz: number, _: number, now: number): { string }
	local session = self.players:Get(userId) :: PlayerService.Session
	local power, level, element = session.skillPower, levelOf(session), session.element :: string
	local from = self.players:GetPosition(userId)
	if not from then
		return {}
	end
	local tx, tz = ox + dx * skill.range, oz + dz * skill.range
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = if session.player.Character then { session.player.Character } else {}
	local hit = workspace:Raycast(Vector3.new(tx, from.Y + 60, tz), Vector3.new(0, -200, 0), params)
	local ty = if hit then hit.Position.Y + 3 else from.Y
	explode(self, userId, skill, ox, oz, power, level, element, now)
	later(self, now + (skill.delay or 0.1), function()
		local character = session.player.Character
		if character then
			self.teleport(userId, CFrame.new(tx, ty, tz) * character:GetPivot().Rotation)
		end
		explode(self, userId, skill, tx, tz, power, level, element, workspace:GetServerTimeNow())
	end)
	return {}
end

local CASTERS: { [string]: (SkillService, number, Skill, number, number, number, number, number, number) -> { string } } = {
	Ball = castBall, Beam = castBeam, Vortex = castVortex, Burst = castBurst, Chain = castChain, Step = castStep,
}

-- Tung chiêu ở ô slot (1 hoặc 2). Trả về lý do từ chối hoặc nil nếu thành công. Từ chối vì dữ liệu hỏng thì không trừ gì.
function SkillService.Cast(self: SkillService, userId: number, slot: any, aim: any, targetId: any, now: number): string?
	local session, f = self.players:Get(userId), self.combat:Get(userId)
	if not session or not f or not session.main or not session.element then
		return "Invalid"
	elseif slot ~= 1 and slot ~= 2 or typeof(aim) ~= "Vector3" or (targetId ~= nil and type(targetId) ~= "string") then
		return "Invalid"
	end
	local id = byElement[session.element][slot]
	local skill = Config.Skills[id]
	if slot == 2 and session.main.stage < 2 then
		return "Locked"
	end
	local reason = Fighter.denied(f, SLOT[slot] :: Fighter.Slot, skill.mana, now)
	if reason then
		return reason
	end
	local position = self.players:GetPosition(userId)
	if not position then
		return "Invalid"
	end
	local origin = position + ORIGIN_LIFT
	local ux, uy, uz = CombatRules.aimDirection(origin.X, origin.Y, origin.Z, aim.X, aim.Y, aim.Z, C.MaxAimDistance)
	if not ux or not uz then
		return "Invalid"
	end
	local flat = math.sqrt(ux * ux + uz * uz)
	if flat < 0.05 then
		return "Invalid"
	end
	Fighter.spend(f, SLOT[slot] :: Fighter.Slot, skill.mana, skill.cooldown, now)
	local dx, dz = ux / flat, uz / flat
	local lag = math.min(session.player:GetNetworkPing(), C.LagCompensation)
	local targets = CASTERS[skill.kind](self, userId, skill, position.X, position.Z, dx, dz, lag, now)
	self.combat:PublishTimers(userId)
	local fired: Types.SkillFired = {
		key = "p" .. userId,
		skill = id,
		origin = origin,
		aim = origin + Vector3.new(ux, uy :: number, uz) * math.min(skill.range, 60),
		targets = targets,
		at = now,
		seed = self.rng:NextInteger(1, 1e6),
	}
	Remotes.get("SkillFired"):FireAllClients(fired)
	for _, listener in self.listeners do
		listener(userId, slot, targets, now)
	end
	return nil
end

function SkillService.Step(self: SkillService, now: number)
	for i = #self.pending, 1, -1 do
		local item = self.pending[i]
		if now >= item.at then
			table.remove(self.pending, i)
			item.run()
		end
	end
	for i = #self.zones, 1, -1 do
		local zone = self.zones[i]
		if now >= zone.untilAt then
			table.remove(self.zones, i)
		elseif now >= zone.nextAt then
			local skill = zone.skill
			zone.nextAt = now + (skill.duration or 2) / (skill.ticks or 1)
			for _, entry in inCircle(self, zone.x, zone.z, zone.radius, skill.maxTargets) do
				strike(self, zone.userId, entry, zone.power, zone.element, zone.level, skill.coef)
			end
		end
		if zone.kind == "Vortex" and now < zone.untilAt then
			for _, entry in inCircle(self, zone.x, zone.z, zone.radius, zone.skill.maxTargets) do
				self.mobs:Pull(entry.id, zone.x, zone.z, (zone.skill.pull or 18) * 0.1)
			end
		end
	end
end

function SkillService.RemovePlayer(self: SkillService, userId: number)
	for i = #self.zones, 1, -1 do
		if self.zones[i].userId == userId then
			table.remove(self.zones, i)
		end
	end
end

return SkillService
