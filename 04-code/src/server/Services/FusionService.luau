--!strict
-- FusionService: Hợp Hơi cá nhân (rồng chính + rồng phụ), 7 cặp với vai trò khác nhau, và Song Hợp khi hai người đánh cùng một con.
-- Sát thương bắt đầu ở giây 1,6, đúng lúc diễn hoạt phun ra. Client chỉ gửi điểm ngắm và con đang nhắm.
local Load = (require :: any)(if script then (script :: any).Parent.Parent.Story.Load else "../Story/Load")
local Config = Load.shared("Config")
local CombatRules = Load.shared("CombatRules")
local StatRules = Load.shared("StatRules")
local GrowthRules = Load.shared("GrowthRules")
local Quests = Load.shared("Balance/Quests")

local FusionService = {}
FusionService.__index = FusionService

local F = Config.Fusion
local DUET_WINDOW, DUET_BONUS = 3, 0.5
local AIM_SLACK = 8 -- nới tầm cho người mạng chậm

-- Rễ đang trói người: phun hơi là đủ cứu, không phí Hợp Hơi vào đó
local function worth(mob: any): boolean
	return mob ~= nil and mob.kind ~= "ReTroi"
end

-- Vai trò từng cặp. hits: số nhịp chia đều sát thương trong seconds giây.
local ROLES: { [string]: any } = {
	FireTornado = { radius = 14, hits = 10, seconds = 1.8, pull = 3 }, -- gom quái
	SteamSpring = { radius = 14, hits = 6, seconds = 1.8, heal = 0.3, stagger = 0.8 }, -- hất tung, hồi 30% máu người trong vùng
	PlasmaCannon = { radius = 0, hits = 6, seconds = 1.2, max = 1 }, -- dồn vào một con
	CrystalRain = { radius = 20, hits = 5, seconds = 1.5, max = 5, vuln = 1.25, vulnSeconds = 5 }, -- 5 con, phá giáp
	AuroraSnow = { radius = 24, hits = 5, seconds = 2, slow = 0.6, slowSeconds = 5, mana = 30 }, -- chậm rộng, hồi mana cả nhóm
	ThunderSpout = { radius = 11, hits = 10, seconds = 2.4, speed = 12 }, -- đi theo hướng nhìn
	Resonance = { radius = 14, hits = 1, seconds = 0, share = 0.5, breath = 2, breathSeconds = 6 }, -- nổ nửa phần, rồi phun hơi gấp đôi
}

-- Rồng mượn của Rồng Cổ cho lần thử đầu tiên
local LENT = { Fire = "WindRare", Wind = "FireRare", Ice = "StormRare", Storm = "IceRare" }

type Cast = {
	userId: number,
	pair: string,
	target: string?,
	at: number,
	x: number,
	z: number,
	power: number, -- tổng sát thương lên một con, chưa tính chênh cấp và khắc hệ
	level: number,
	element: string,
	next: number,
	left: number,
	duet: boolean,
}
type State = { ctx: any, casts: { Cast }, echoes: { { cast: Cast, at: number } }, canTry: (userId: number) -> boolean }
export type FusionService = typeof(setmetatable({} :: State, FusionService))

-- canTry: người này đang ở bước hướng dẫn được mượn rồng phụ
function FusionService.new(ctx: any, canTry: (userId: number) -> boolean): FusionService
	return setmetatable({ ctx = ctx, casts = {}, echoes = {}, canTry = canTry } :: State, FusionService)
end

function FusionService.pairOf(a: string, b: string): string
	for name, info in F.pairs do
		local e = info.elements
		if e[1] == a and e[2] == b or e[1] == b and e[2] == a then
			return name
		end
	end
	return "Resonance"
end

local function finite(p: any): boolean
	return p.x == p.x and p.z == p.z and math.abs(p.x) < 1e6 and math.abs(p.z) < 1e6
end

-- Tung chiêu. Trả về lý do từ chối, hoặc nil nếu được.
function FusionService.Cast(self: FusionService, userId: number, aim: { x: number, y: number, z: number }, targetId: string?, now: number): string?
	local ctx = self.ctx
	local session, position = ctx.session(userId), ctx.position(userId)
	local main = session and session.main
	if not main or not session.element or not position or not finite(aim) then
		return "Locked"
	end
	if GrowthRules.needMount(main.stage, ctx.attr(userId, "Mounted") == true) then
		return "Mount"
	end
	local companion, rule = session.companion, Quests.fusion
	local lent = false
	if not (companion and companion.level >= rule.minLevel and companion.stage >= rule.minStage) then
		if not self.canTry(userId) then
			return "Locked"
		end
		lent = true
	end
	local partner = ctx.species(if lent then LENT[session.element] else companion.species)
	if not partner then
		return "Locked"
	end
	-- Điểm rơi luôn là một con: con đang nhắm nếu còn trong tầm, không thì con gần nhất quanh mình (tính tới mép thân)
	local target, best = nil, math.huge
	local aimed = if targetId then ctx.mobs.get(targetId) else nil
	local function gap(mob: any): number
		return math.sqrt((mob.x - position.x) ^ 2 + (mob.z - position.z) ^ 2) - mob.radius
	end
	if worth(aimed) and gap(aimed) <= F.lock + AIM_SLACK then
		target = aimed
	else
		for _, mob in ctx.mobs.near(position.x, position.z, F.lock) do
			if worth(mob) and gap(mob) < best then
				target, best = mob, gap(mob)
			end
		end
	end
	if not target then
		return "NoTarget" -- chưa trừ hồi chiêu
	end
	local reason = ctx.combat.useFusion(userId, F.cooldown)
	if reason then
		return reason
	end
	if lent then
		session.profile.tutorial.FusionTry = true
	end

	local pair = FusionService.pairOf(session.element, partner.element)
	local role = ROLES[pair]
	local level = math.min(main.level, session.levelCap or main.level)
	local second = session.skillPower -- rồng mượn mạnh bằng rồng của mình
	if not lent then
		second = StatRules.power(partner.basePower, math.min(companion.level, session.levelCap or companion.level), "skill", companion.stats, 0, Config.Stats)
	end
	local cast: Cast = {
		userId = userId, pair = pair, target = target.id, at = now, x = target.x, z = target.z,
		power = (session.skillPower + F.secondaryShare * second) * F.scale * F.pairs[pair].mult,
		level = level, element = session.element, next = now + F.hitDelay, left = role.hits, duet = false,
	}
	-- Song Hợp: trong 3 giây có người khác vừa tung vào cùng con này
	local friend: Cast? = nil
	if cast.target then
		for _, other in self.casts do
			if other.userId ~= userId and other.target == cast.target and not other.duet and now - other.at <= DUET_WINDOW then
				friend = other
			end
		end
	end
	if friend then
		friend.duet, cast.duet = true, true
		for _, c in { friend, cast } do -- mỗi chiêu thêm 50%, nổ chung một nhịp khi chiêu sau trúng
			table.insert(self.echoes, { cast = c, at = cast.next })
		end
	end
	table.insert(self.casts, cast)
	ctx.fireAll("FusionStarted", {
		userId = userId, pair = pair, main = main.species, companion = partner.id,
		origin = position, aim = { x = cast.x, y = ctx.groundAt(cast.x, cast.z), z = cast.z },
		at = now, duet = friend ~= nil, partner = friend and friend.userId, -- partner: vẽ dải sáng nối hai rồng
	})
	return nil
end

local function strike(self: FusionService, c: Cast, mob: any, share: number)
	local amount = CombatRules.damage(c.power, share, c.level, mob.level, c.element, mob.element, Config.Combat)
	self.ctx.mobs.damage(mob.id, amount, c.userId, "Fusion")
end

-- Một nhịp của chiêu
local function pulse(self: FusionService, c: Cast, first: boolean, now: number)
	local ctx, role = self.ctx, ROLES[c.pair]
	local target = if c.target then ctx.mobs.get(c.target) else nil
	if role.speed and not first then
		local dx, dz = ctx.look(c.userId)
		local step = role.speed * role.seconds / role.hits
		c.x += dx * step
		c.z += dz * step
	elseif target and not role.speed then
		c.x, c.z = target.x, target.z -- bám con đang nhắm
	end
	local list = if role.max == 1 then { target } else ctx.mobs.near(c.x, c.z, role.radius)
	for i = 1, math.min(#list, role.max or #list) do
		local mob = list[i]
		strike(self, c, mob, (role.share or 1) / role.hits)
		if ctx.mobs.get(mob.id) then -- còn sống
			if role.pull then
				ctx.mobs.pull(mob.id, c.x, c.z, role.pull)
			end
			if first and role.stagger then
				ctx.mobs.freeze(mob.id, role.stagger)
			end
			if first and role.vuln then
				ctx.mobs.vuln(mob.id, role.vuln, role.vulnSeconds)
			end
			if first and role.slow then
				ctx.mobs.slow(mob.id, role.slow, role.slowSeconds)
			end
		end
	end
	if role.heal or role.mana then
		for _, userId in ctx.userIds() do
			local p = ctx.position(userId)
			if p and (p.x - c.x) ^ 2 + (p.z - c.z) ^ 2 <= role.radius ^ 2 or userId == c.userId then
				if role.heal then
					ctx.combat.heal(userId, ctx.combat.hpMax(userId) * role.heal / role.hits)
				else
					ctx.combat.addMana(userId, role.mana / role.hits)
				end
			end
		end
	end
	if role.breath then
		local session = ctx.session(c.userId)
		if session then
			session.breathScale = { mult = role.breath, untilAt = now + role.breathSeconds }
		end
	end
end

function FusionService.Step(self: FusionService, now: number)
	for i = #self.casts, 1, -1 do
		local c = self.casts[i]
		local role = ROLES[c.pair]
		while c.left > 0 and now >= c.next do
			c.next += role.seconds / role.hits
			c.left -= 1
			if self.ctx.session(c.userId) then
				pulse(self, c, c.left == role.hits - 1, now)
			end
		end
		if c.left == 0 and now - c.at > DUET_WINDOW then
			table.remove(self.casts, i)
		end
	end
	for i = #self.echoes, 1, -1 do
		local echo = self.echoes[i]
		if now >= echo.at then
			table.remove(self.echoes, i)
			local mob = if echo.cast.target then self.ctx.mobs.get(echo.cast.target) else nil
			if mob then
				strike(self, echo.cast, mob, DUET_BONUS)
			end
		end
	end
end

return FusionService
