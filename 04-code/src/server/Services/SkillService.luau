--!strict
-- SkillService: 8 chiêu (mỗi hệ 2). Server kiểm mana, hồi chiêu, tầm, giai đoạn, ngất; đạn bay do server tính theo thời gian.
-- Client chỉ gửi ý định (slot, aim, targetId). Hiệu ứng do client dựng từ SkillFired.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CombatRules = require(ReplicatedStorage.DBB.CombatRules)
local Config = require(ReplicatedStorage.DBB.Config)
local GrowthRules = require(ReplicatedStorage.DBB.GrowthRules)
local Remotes = require(ReplicatedStorage.DBB.Remotes)
local Types = require(ReplicatedStorage.DBB.Types)
local Fighter = require(ServerScriptService.DBB.Rules.Fighter)
local CombatService = require(ServerScriptService.DBB.Services.CombatService)
local MobService = require(ServerScriptService.DBB.Services.MobService)
local PlayerService = require(ServerScriptService.DBB.Services.PlayerService)

local SkillService = {}
SkillService.__index = SkillService

type Skill = Config.Skill
type Pending = { at: number, run: (now: number) -> () }
-- Một lần tung chiêu: gốc, hướng (đơn vị, mặt phẳng XZ), quãng tới điểm ngắm (đã cắt theo tầm), sức lúc bấm
type Cast = {
	userId: number,
	skill: Skill,
	x: number,
	y: number,
	z: number,
	dx: number,
	dz: number,
	reach: number,
	far: number, -- tầm của chiêu, cưỡi thì cộng thêm khoảng từ người tới miệng rồng
	lag: number,
	now: number,
	start: number, -- lúc đạn rời miệng
	power: number,
	level: number,
	element: string,
}
type Zone = { cast: Cast, x: number, z: number, untilAt: number, nextAt: number }
type State = {
	players: PlayerService.PlayerService,
	combat: CombatService.CombatService,
	mobs: MobService.MobService,
	pending: { Pending },
	zones: { Zone },
	listeners: { (number, number, { string }, number) -> () },
	place: (number, CFrame) -> (), -- MotionService:Place (Sấm Bước, Bão Cuốn)
	rng: Random,
	lastStep: number,
}
export type SkillService = typeof(setmetatable({} :: State, SkillService))

local C = Config.Combat
local ORIGIN_LIFT = Vector3.new(0, 2, 0)
local RUSH_IN = 0.25 -- Bão Cuốn: người lao vào tâm rồi bão mới nổi, khớp hiệu ứng của CHIEU
local SLOT = { "skill1", "skill2" }

-- Chiêu của hệ ở ô 1 hoặc 2
local byElement: { [string]: { string } } = {}
for id, skill in Config.Skills do
	byElement[skill.element] = byElement[skill.element] or {}
	byElement[skill.element][skill.slot] = id
end

function SkillService.new(players: PlayerService.PlayerService, combat: CombatService.CombatService, mobs: MobService.MobService, place: (number, CFrame) -> ()): SkillService
	local state: State = { players = players, combat = combat, mobs = mobs, pending = {}, zones = {}, listeners = {}, place = place, rng = Random.new(), lastStep = 0 }
	return setmetatable(state, SkillService)
end

-- Hook cho Ấn Rễ Thiêng và nhiệm vụ: (userId, slot, targetIds, now) sau mỗi lần tung chiêu thành công
function SkillService.OnCast(self: SkillService, listener: (number, number, { string }, number) -> ())
	table.insert(self.listeners, listener)
end

local function later(self: SkillService, at: number, run: (now: number) -> ())
	table.insert(self.pending, { at = at, run = run })
end

local function levelOf(session: PlayerService.Session): number
	local dragon = session.main
	return if dragon then math.min(dragon.level, session.levelCap or dragon.level) else 1
end

-- Một lần trúng: hệ số x sức, chênh cấp, khắc hệ, rồi làm chậm, đóng băng, đốt
local function strike(self: SkillService, c: Cast, entry: MobService.Entry, now: number)
	local skill, id = c.skill, entry.id
	self.mobs:Damage(id, CombatRules.damage(c.power, skill.coef, c.level, entry.level, c.element, entry.element, C), c.userId, "Skill")
	if skill.slowPct then
		self.mobs:Slow(id, skill.slowPct / 100, skill.slowTime or 2, now)
	end
	if skill.freezeTime then
		self.mobs:Freeze(id, skill.freezeTime, now)
	end
	if skill.burnCoef then
		self.mobs:Burn(id, c.userId, skill.burnCoef * c.power, skill.burnTime or 3, now)
	end
end

type Hit = { entry: MobService.Entry, along: number }
-- Quái còn sống trong vạch, gần trước, tối đa limit. Vị trí quái lùi theo độ trễ mạng (tối đa 0,2 giây).
local function inLine(self: SkillService, c: Cast, length: number, width: number, limit: number): { Hit }
	local list: { Hit } = {}
	for _, near in self.mobs:Nearby(c.x, c.z, length + 10, c.y) do
		local entry = near.entry
		local x, z = self.mobs:PositionAt(entry, c.lag, c.now)
		if CombatRules.lineHit(c.x, c.z, c.dx, c.dz, length, width, x, z, entry.brain.def.radius) then
			table.insert(list, { entry = entry, along = math.max(0, (x - c.x) * c.dx + (z - c.z) * c.dz) })
		end
	end
	table.sort(list, function(a: Hit, b: Hit)
		return a.along < b.along
	end)
	while #list > limit do
		table.remove(list)
	end
	return list
end

type Near = { entry: MobService.Entry, distance: number }
-- Trúng mọi con trong vòng tròn, gần tâm trước, tối đa maxTargets
local function blast(self: SkillService, c: Cast, x: number, z: number, now: number)
	local list = self.mobs:Nearby(x, z, c.skill.radius or 8, c.y)
	table.sort(list, function(a: Near, b: Near)
		return a.distance < b.distance
	end)
	for i = 1, math.min(#list, c.skill.maxTargets) do
		strike(self, c, list[i].entry, now)
	end
end

-- Đưa người chơi tới (x, z), đứng trên mặt đất ở đó. Đang bay thì giữ độ cao.
local function jump(self: SkillService, c: Cast, x: number, z: number)
	local session = self.players:Get(c.userId)
	local character = session and session.player.Character
	local position = self.players:GetPosition(c.userId)
	if not session or not character or not position then
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local hit = workspace:Raycast(Vector3.new(x, position.Y + 12, z), Vector3.new(0, -40, 0), params)
	local y = if hit then hit.Position.Y + 3 else position.Y
	if session.mounted then
		y = math.max(y, position.Y)
	end
	self.place(c.userId, CFrame.new(x, y, z) * character:GetPivot().Rotation)
end

-- Mỗi kiểu chiêu trả về id các mục tiêu (để client dựng hình) và điểm nổ thật nếu khác điểm ngắm
type Caster = (SkillService, Cast) -> ({ string }, Vector3?)
local CASTERS: { [string]: Caster } = {}

-- Ball: bay tới điểm ngắm, nổ ở quái đầu tiên chạm phải
function CASTERS.Ball(self: SkillService, c: Cast): ({ string }, Vector3?)
	local first = inLine(self, c, c.reach, 3, 1)[1]
	local distance = if first then first.along else c.reach
	local x, z = c.x + c.dx * distance, c.z + c.dz * distance
	later(self, c.start + distance / (c.skill.speed or 90), function(now)
		blast(self, c, x, z, now)
	end)
	if first then
		return { first.entry.id }, Vector3.new(x, first.entry.brain.y + 1, z)
	end
	return {}, nil
end

-- Beam: xuyên mọi quái trên vạch, trúng lần lượt theo khoảng cách; Lưỡi Gió có 3 nhát
function CASTERS.Beam(self: SkillService, c: Cast): ({ string }, Vector3?)
	local skill, ids = c.skill, {}
	for _, hit in inLine(self, c, c.far, skill.width or 4, skill.maxTargets) do
		table.insert(ids, hit.entry.id)
		for pass = 0, (skill.count or 1) - 1 do
			later(self, c.start + hit.along / (skill.speed or 100) + pass * (skill.gap or 0), function(now)
				strike(self, c, hit.entry, now)
			end)
		end
	end
	return ids, nil
end

-- Vortex: người lao vào điểm ngắm, bão ở đó hút và gây sát thương theo nhịp
function CASTERS.Vortex(self: SkillService, c: Cast): ({ string }, Vector3?)
	local x, z = c.x + c.dx * c.reach, c.z + c.dz * c.reach
	local start = c.now + RUSH_IN
	table.insert(self.zones, { cast = c, x = x, z = z, untilAt = start + (c.skill.duration or 2), nextAt = start })
	later(self, start, function()
		jump(self, c, x, z)
	end)
	return {}, nil
end

-- Burst: nở quanh mình sau một nhịp trễ
function CASTERS.Burst(self: SkillService, c: Cast): ({ string }, Vector3?)
	later(self, c.now + (c.skill.delay or 0.3), function(now)
		local center = self.players:GetPosition(c.userId)
		blast(self, c, if center then center.X else c.x, if center then center.Z else c.z, now)
	end)
	return {}, nil
end

-- Chain: nhảy giữa các quái gần nhau, mỗi bước một nhịp ngắn
function CASTERS.Chain(self: SkillService, c: Cast): ({ string }, Vector3?)
	local skill = c.skill
	local ids: { string } = {}
	local first = inLine(self, c, c.far, 6, 1)[1]
	local current: MobService.Entry? = if first then first.entry else nil
	while current and #ids < (skill.hops or 4) do
		local target = current
		later(self, c.start + #ids * (skill.step or 0.08), function(now)
			strike(self, c, target, now)
		end)
		table.insert(ids, target.id)
		local best = math.huge
		current = nil
		for _, near in self.mobs:Nearby(target.brain.x, target.brain.z, skill.jump or 18, c.y) do
			if not table.find(ids, near.entry.id) and near.distance < best then
				current, best = near.entry, near.distance
			end
		end
	end
	return ids, nil
end

-- Step: dịch chuyển tới điểm ngắm, nổ hai đầu
function CASTERS.Step(self: SkillService, c: Cast): ({ string }, Vector3?)
	local x, z = c.x + c.dx * c.reach, c.z + c.dz * c.reach
	blast(self, c, c.x, c.z, c.now)
	later(self, c.now + (c.skill.delay or 0.1), function(now)
		jump(self, c, x, z)
		blast(self, c, x, z, now)
	end)
	return {}, nil
end

-- Tung chiêu ở ô slot (1 hoặc 2). Trả về lý do từ chối hoặc nil nếu thành công. Bị từ chối thì không trừ gì.
function SkillService.Cast(self: SkillService, userId: number, slot: any, aim: any, targetId: any, now: number): string?
	local session, f = self.players:Get(userId), self.combat:Get(userId)
	local position = self.players:GetPosition(userId)
	if not session or not f or not position or not session.main or not session.element then
		return "Invalid"
	elseif slot ~= 1 and slot ~= 2 or typeof(aim) ~= "Vector3" or (targetId ~= nil and type(targetId) ~= "string") then
		return "Invalid"
	end
	local id = byElement[session.element][slot]
	local skill = Config.Skills[id]
	if slot == 2 and session.main.stage < 2 then
		return "Locked"
	elseif GrowthRules.needMount(session.stage, session.mounted) then
		return "Mount"
	end
	local reason = Fighter.denied(f, SLOT[slot] :: Fighter.Slot, skill.mana, now)
	if reason then
		return reason
	end
	local origin = position + ORIGIN_LIFT
	local ux, uy, uz = CombatRules.aimDirection(origin.X, origin.Y, origin.Z, aim.X, aim.Y, aim.Z, C.MaxAimDistance)
	if not ux or not uy or not uz then
		return "Invalid"
	end
	local dx, dz = ux, uz
	local flat = math.sqrt(dx * dx + dz * dz)
	if flat < 0.05 then -- ngắm thẳng đứng: lấy hướng nhân vật
		local character = session.player.Character :: Model
		local look = character:GetPivot().LookVector
		dx, dz = look.X, look.Z
		flat = math.max(0.05, math.sqrt(dx * dx + dz * dz))
	end
	local distance = (aim - origin).Magnitude
	local shot = skill.kind == "Ball" or skill.kind == "Beam" or skill.kind == "Chain" -- bắn từ miệng; các chiêu khác dịch người, giữ nguyên tầm
	local far = skill.range + (if session.mounted and shot then Config.Ride.MouthReach[session.stage] or 0 else 0)
	Fighter.spend(f, SLOT[slot] :: Fighter.Slot, skill.mana, skill.cooldown, now)
	local targets, impact = CASTERS[skill.kind](self, {
		userId = userId,
		skill = skill,
		x = position.X,
		y = position.Y,
		z = position.Z,
		dx = dx / flat,
		dz = dz / flat,
		reach = math.min(distance * math.min(flat, 1), far),
		far = far,
		lag = math.min(session.player:GetNetworkPing(), C.LagCompensation),
		now = now,
		start = now + (skill.windup or 0),
		power = session.skillPower,
		level = levelOf(session),
		element = session.element,
	})
	self.combat:PublishTimers(userId)
	local fired: Types.SkillFired = {
		key = "p" .. userId,
		skill = id,
		origin = origin,
		aim = impact or origin + Vector3.new(ux, uy, uz) * math.max(1, math.min(distance, far)),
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
			item.run(now)
		end
	end
	local dt = math.clamp(now - self.lastStep, 0, 0.2)
	self.lastStep = now
	for i = #self.zones, 1, -1 do
		local zone = self.zones[i]
		local c = zone.cast
		if now >= zone.untilAt then
			table.remove(self.zones, i)
		elseif now >= c.now + RUSH_IN then
			for _, near in self.mobs:Nearby(zone.x, zone.z, c.skill.radius or 14, c.y) do
				self.mobs:Pull(near.entry.id, zone.x, zone.z, (c.skill.pull or 18) * dt)
			end
			if now >= zone.nextAt then
				zone.nextAt += (c.skill.duration or 2) / (c.skill.ticks or 1)
				blast(self, c, zone.x, zone.z, now)
			end
		end
	end
end

function SkillService.RemovePlayer(self: SkillService, userId: number)
	for i = #self.zones, 1, -1 do
		if self.zones[i].cast.userId == userId then
			table.remove(self.zones, i)
		end
	end
end

return SkillService
