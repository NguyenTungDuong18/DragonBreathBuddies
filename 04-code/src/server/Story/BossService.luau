--!strict
-- BossService: lịch boss, trận Mộc Tinh (máy trạng thái), phần thưởng. Số nằm ở Balance/Boss.
-- Pha Rừng Nổi Giận chạy hết rồi mới tới pha kế; mọi đòn phát MobAct trước, trúng đúng lúc hitAt.
local Load = (require :: any)(if script then (script :: any).Parent.Load else "./Load")
local Config = Load.shared("Config")
local CombatRules = Load.shared("CombatRules")

local BossService = {}
BossService.__index = BossService

local KIND, AREA = "MocTinh", "SanMocTinh"
local B = Config.Boss
local M = B.MocTinh
local PR = B.arena.playerRadius

type Root = { x: number, z: number, hitAt: number, userId: number?, chase: boolean }
type Ring = { at: number, gaps: { any }, hit: { [number]: boolean } }
type Swing = { x: number, z: number, yaw: number, hitAt: number, speed: number }
export type Fight = {
	id: string,
	state: "Appear" | "Idle" | "Swing" | "Rage" | "Dazed",
	untilAt: number, -- hết trạng thái hiện tại
	x: number,
	z: number,
	yaw: number,
	phase: number, -- số lần đã vào Rừng Nổi Giận
	low: boolean,
	seenAt: number, -- lần cuối có người trong sân
	inside: { [number]: boolean }, -- người đang bị ép cấp
	swing: Swing?,
	combo: { userId: number, at: number }?, -- có người vừa bị trói: lao tới quật
	roots: { Root },
	binds: { [string]: { userId: number, untilAt: number } }, -- id ReTroi -> người bị trói
	free: { [number]: number }, -- tới giờ này mới bị trói lại được
	rings: { Ring },
	stumps: { [string]: boolean },
	nextSwing: number,
	nextRoots: number,
	nextRing: number,
}
type State = { ctx: any, bless: any, fight: Fight?, nextAt: number?, warned: boolean, last: number }
export type BossService = typeof(setmetatable({} :: State, BossService))

function BossService.new(ctx: any, bless: any): BossService
	local self = setmetatable({ ctx = ctx, bless = bless, warned = false, last = 0 } :: State, BossService)
	ctx.mobs.onDown(function(down)
		self:MobDown(down)
	end)
	return self
end

local function announce(self: BossService, kind: string, at: number, names: { string }?)
	self.ctx.fireAll("BossEvent", { kind = kind, boss = KIND, area = AREA, at = at, names = names })
end

-- Vẽ báo đòn. range = 0 là động tác không gây sát thương.
local function act(self: BossService, f: Fight, name: string, now: number, hitAt: number, x: number, z: number, extra: any?)
	local payload = {
		id = f.id, act = name, at = now, hitAt = hitAt, shape = "Circle", origin = { x = x, y = self.ctx.arena.y, z = z },
		yaw = f.yaw, range = 0, radius = 0, angle = 0,
	}
	for key, value in extra or {} do
		(payload :: any)[key] = value
	end
	self.ctx.fireAll("MobAct", payload)
end

local function setState(self: BossService, f: Fight, state: any, untilAt: number, shown: string)
	f.state, f.untilAt = state, untilAt
	self.ctx.mobs.setState(f.id, shown)
end

local function pose(self: BossService, f: Fight)
	self.ctx.mobs.setPose(f.id, f.x, self.ctx.arena.y, f.z, f.yaw)
end

-- Đi một đoạn về phía (x, z), dừng khi còn cách `stop`. Trả về true nếu có đi.
local function moveTo(self: BossService, f: Fight, x: number, z: number, stop: number, step: number): boolean
	local dx, dz = x - f.x, z - f.z
	local d = math.sqrt(dx * dx + dz * dz)
	if d <= stop + 0.05 then
		return false
	end
	step = math.min(step, d - stop)
	f.x, f.z = f.x + dx / d * step, f.z + dz / d * step
	f.yaw = CombatRules.yawOf(dx, dz)
	pose(self, f)
	return true
end

type Fighter = { userId: number, x: number, y: number, z: number }

-- Gọi boss ra giữa sân. Trả về false nếu đang có boss hoặc hết chỗ.
function BossService.Spawn(self: BossService, now: number): boolean
	if self.fight then
		return false
	end
	local ctx, a = self.ctx, self.ctx.arena
	local yaw = CombatRules.yawOf(a.entrance.x - a.x, a.entrance.z - a.z)
	local id = ctx.mobs.spawn(KIND, { x = a.x, y = a.y, z = a.z }, B.arena.levelCap, { yaw = yaw, immune = true })
	if not id then
		return false
	end
	local f: Fight = {
		id = id, state = "Appear", untilAt = now + M.appear, x = a.x, z = a.z, yaw = yaw, phase = 0, low = false, seenAt = now,
		inside = {}, roots = {}, binds = {}, free = {}, rings = {}, stumps = {}, nextSwing = 0, nextRoots = 0, nextRing = 0,
	}
	self.fight = f
	ctx.mobs.setAttr(id, "Phase", 1)
	act(self, f, "Appear", now, f.untilAt, a.x, a.z)
	announce(self, "Appear", now)
	return true
end

-- broken: đồng đội đã phá rễ, để MobService tự cho nó tan
local function clearBind(self: BossService, f: Fight, id: string, now: number, broken: boolean?)
	local bind = f.binds[id]
	if bind then
		f.binds[id] = nil
		f.free[bind.userId] = now + M.roots.grace
		self.ctx.combat.unstun(bind.userId)
		if not broken then
			self.ctx.mobs.remove(id)
		end
	end
end

-- Dọn mọi thứ đang diễn ra: rễ, vòng gai, gốc ma, đòn dở
local function clearAttacks(self: BossService, f: Fight, now: number)
	for id in table.clone(f.binds) do
		clearBind(self, f, id, now)
	end
	for id in f.stumps do
		self.ctx.mobs.remove(id)
	end
	f.swing, f.combo = nil, nil
	table.clear(f.roots)
	table.clear(f.rings)
	table.clear(f.stumps)
end

local function rest(self: BossService, f: Fight, now: number)
	setState(self, f, "Idle", 0, "Idle")
	f.nextSwing = math.max(f.nextSwing, now + 1.5)
	f.nextRoots = math.max(f.nextRoots, now + 4)
end

-- Mọi người ngất hoặc bỏ đi: hồi đầy, chơi lại từ đầu
local function reset(self: BossService, f: Fight, info: any, now: number)
	local ctx, a = self.ctx, self.ctx.arena
	clearAttacks(self, f, now)
	ctx.mobs.heal(f.id, info.hpMax)
	ctx.mobs.setImmune(f.id, false)
	ctx.mobs.setTakenMult(f.id, 1)
	ctx.mobs.setAttr(f.id, "Phase", 1)
	f.x, f.z, f.phase, f.low = a.x, a.z, 0, false
	pose(self, f)
	rest(self, f, now)
	announce(self, "Reset", now)
end

-- Trúng đòn: trừ phần trăm máu tối đa. Trả về true nếu thật sự trúng (không né, không miễn thương).
local function strike(self: BossService, f: Fight, userId: number, pct: number, kind: string): boolean
	local ctx = self.ctx
	return ctx.combat.damage(userId, ctx.combat.hpMax(userId) * pct, { x = f.x, y = ctx.arena.y + 10, z = f.z }, kind, f.id) > 0
end

local function raging(f: Fight): boolean
	return f.phase >= 2 -- đã qua mốc 50% máu
end

-- Quật Cành: chọn chỗ đáp cách mục tiêu một tầm tay, báo đòn ngay tại đó rồi lao tới trong lúc gồng
local function startSwing(self: BossService, f: Fight, target: Fighter, now: number)
	local windup = M.swing.windup * (if raging(f) then M.swing.fastFactor else 1)
	local dx, dz = target.x - f.x, target.z - f.z
	local d = math.max(0.01, math.sqrt(dx * dx + dz * dz))
	local move = math.clamp(d - M.swing.reach, 0, M.glide * windup)
	f.yaw = CombatRules.yawOf(dx, dz)
	local swing = { x = f.x + dx / d * move, z = f.z + dz / d * move, yaw = f.yaw, hitAt = now + windup, speed = move / windup }
	f.swing = swing
	f.nextSwing = now + M.swing.cooldown * (if raging(f) then M.swing.fastFactor else 1)
	setState(self, f, "Swing", swing.hitAt + M.swing.recover, "Attack")
	pose(self, f)
	act(self, f, "Sweep", now, swing.hitAt, swing.x, swing.z, { shape = "Cone", range = M.swing.range, angle = M.swing.angle })
end

local function addRoot(self: BossService, f: Fight, x: number, z: number, userId: number?, chase: boolean, now: number)
	local r = M.roots
	local hitAt = now + (if chase then r.windup else r.chaseWindup)
	table.insert(f.roots, { x = x, z = z, hitAt = hitAt, userId = userId, chase = chase })
	act(self, f, if chase then "Roots" else "Root", now, hitAt, x, z, { range = r.radius, radius = r.radius, yaw = CombatRules.yawOf(x - f.x, z - f.z) })
end

-- Rễ Trói: mỗi người một rễ nhắm thẳng (trượt thì đuổi thêm một lần), rễ dư mọc quanh để chặn đường chạy
local function startRoots(self: BossService, f: Fight, standing: { Fighter }, now: number)
	local random = self.ctx.random
	f.nextRoots = now + M.roots.cooldown
	local order = table.clone(standing)
	for i = #order, 2, -1 do
		local j = 1 + math.floor(random() * i)
		order[i], order[j] = order[j], order[i]
	end
	local spin = random() * math.pi * 2
	for k = 1, if raging(f) then M.roots.countRage else M.roots.count do
		local p = order[(k - 1) % #order + 1]
		if k <= #order then
			addRoot(self, f, p.x, p.z, p.userId, true, now)
		else
			local angle = spin + k * 2.4 -- góc vàng: rễ dư không chồng nhau
			addRoot(self, f, p.x + math.cos(angle) * M.roots.spread, p.z + math.sin(angle) * M.roots.spread, nil, true, now)
		end
	end
end

local function bind(self: BossService, f: Fight, p: Fighter, now: number)
	local ctx, r = self.ctx, M.roots
	local id = ctx.mobs.spawn("ReTroi", { x = p.x, y = ctx.groundAt(p.x, p.z), z = p.z }, B.arena.levelCap, { hp = r.hp })
	if not id then
		return
	end
	f.binds[id] = { userId = p.userId, untilAt = now + r.bindSeconds }
	ctx.combat.stun(p.userId, r.bindSeconds)
	f.combo = f.combo or { userId = p.userId, at = now + r.comboAt }
end

local function stepRoots(self: BossService, f: Fight, standing: { Fighter }, now: number)
	for i = #f.roots, 1, -1 do
		local root = f.roots[i]
		if now >= root.hitAt then
			table.remove(f.roots, i)
			local target: Fighter? = nil
			local caught = false
			for _, p in standing do
				if p.userId == root.userId then
					target = p
				end
				if now >= (f.free[p.userId] or 0) and CombatRules.circleHit(root.x, root.z, M.roots.radius, p.x, p.z, PR) then
					if strike(self, f, p.userId, M.roots.damagePct, "Root") then
						caught = true
						if not self.ctx.combat.isDown(p.userId) then
							f.free[p.userId] = now + M.roots.bindSeconds + M.roots.grace
							bind(self, f, p, now)
						end
					end
				end
			end
			if target and root.chase and not caught and f.state ~= "Rage" then
				addRoot(self, f, target.x, target.z, target.userId, false, now)
			end
		end
	end
	for id, held in table.clone(f.binds) do
		if now >= held.untilAt or self.ctx.combat.isDown(held.userId) or not self.ctx.session(held.userId) then
			clearBind(self, f, id, now)
		end
	end
end

local function startRage(self: BossService, f: Fight, now: number)
	local ctx, a, g = self.ctx, self.ctx.arena, M.rage
	clearAttacks(self, f, now)
	f.phase += 1
	f.x, f.z = a.x, a.z
	pose(self, f)
	ctx.mobs.setImmune(f.id, true)
	ctx.mobs.setAttr(f.id, "Phase", f.phase + 1)
	setState(self, f, "Rage", now + g.timeout, "Attack")
	f.nextRing = now + g.roar + g.firstRing
	act(self, f, "Rage", now, now + g.roar, a.x, a.z)
	for _, spot in a.stumps do
		local id = ctx.mobs.spawn("GocTreMa", spot, B.arena.levelCap, { hp = g.stumpHp })
		if id then
			f.stumps[id] = true
		end
	end
	announce(self, "Phase", now)
end

-- Hết Rừng Nổi Giận: phá đủ gốc thì choáng và chịu thêm đòn, quá giờ thì boss hồi máu
local function endRage(self: BossService, f: Fight, info: any, broken: boolean, standing: { Fighter }, now: number)
	local ctx, g = self.ctx, M.rage
	clearAttacks(self, f, now)
	ctx.mobs.setImmune(f.id, false)
	if broken then
		ctx.mobs.setTakenMult(f.id, 1 + g.stunBonus)
		setState(self, f, "Dazed", now + g.stunSeconds, "Stagger")
		act(self, f, "Dazed", now, now + g.stunSeconds, f.x, f.z)
		for _, p in standing do
			ctx.combat.heal(p.userId, ctx.combat.hpMax(p.userId) * g.healPct)
		end
	else
		ctx.mobs.heal(f.id, info.hpMax * g.timeoutHeal)
		rest(self, f, now)
	end
end

local function stepRings(self: BossService, f: Fight, standing: { Fighter }, now: number)
	local a, r, random = self.ctx.arena, M.rage.ring, self.ctx.random
	if now >= f.nextRing then
		f.nextRing = now + r.interval
		local gaps: { any }, start = {}, random() * 360
		for k = 1, r.gaps do
			table.insert(gaps, { angle = (start + (k - 1) * 360 / r.gaps) % 360, width = r.gapWidth })
		end
		local new: Ring = { at = now, gaps = gaps, hit = {} }
		table.insert(f.rings, new)
		act(self, f, "Ring", now, now + a.radius / r.speed, a.x, a.z, { shape = "Ring", yaw = 0, range = a.radius, radius = r.width, points = gaps })
	end
	for i = #f.rings, 1, -1 do
		local ring = f.rings[i]
		local outer = (now - ring.at) * r.speed
		if outer > a.radius + r.width then
			table.remove(f.rings, i)
			continue
		end
		for _, p in standing do
			if not ring.hit[p.userId] and CombatRules.ringHit(a.x, a.z, 0, outer, r.width, ring.gaps, p.x, p.z, PR) then
				ring.hit[p.userId] = true
				strike(self, f, p.userId, r.damagePct, "Thorn")
			end
		end
	end
end

local function nearest(f: Fight, standing: { Fighter }): (Fighter, number)
	local best, bestD = standing[1], math.huge
	for _, p in standing do
		local d = math.sqrt((p.x - f.x) ^ 2 + (p.z - f.z) ^ 2)
		if d < bestD then
			best, bestD = p, d
		end
	end
	return best, bestD
end

-- Ép cấp người trong sân, cho xuống rồng, trả lại khi ra. Trả về người còn đứng và số người ngất.
local function roster(self: BossService, f: Fight): ({ Fighter }, number)
	local ctx, a, s = self.ctx, self.ctx.arena, B.schedule
	local standing: { Fighter }, downs, now = {}, 0, {} :: { [number]: boolean }
	for _, userId in ctx.userIds() do
		local p = ctx.position(userId)
		if p and (p.x - a.x) ^ 2 + (p.z - a.z) ^ 2 <= (a.radius + a.rim) ^ 2 then
			now[userId] = true
			if not f.inside[userId] then
				ctx.combat.setOverride(userId, { levelCap = B.arena.levelCap, reviveAfter = s.downReviveInArena, reviveAt = a.entrance })
			end
			if ctx.attr(userId, "Mounted") then
				ctx.mount(userId, false)
				ctx.notice(userId, "BossNoRide")
			end
			if ctx.combat.isDown(userId) then
				downs += 1
			else
				table.insert(standing, { userId = userId, x = p.x, y = p.y, z = p.z })
			end
		end
	end
	for userId in f.inside do
		if not now[userId] then
			ctx.combat.setOverride(userId, nil)
		end
	end
	f.inside = now
	return standing, downs
end

local function stepFight(self: BossService, f: Fight, now: number, dt: number)
	local ctx = self.ctx
	local info = ctx.mobs.get(f.id)
	if not info then -- bị xóa từ ngoài
		return self:Clear(now)
	end
	local standing, downs = roster(self, f)
	local touched = info.hp < info.hpMax or f.phase > 0
	if #standing > 0 then
		f.seenAt = now
	elseif touched and (downs > 0 or now - f.seenAt >= B.schedule.emptyReset) then
		return reset(self, f, info, now)
	end
	if not f.low and info.hp <= info.hpMax * B.schedule.lowHpAnnounce then
		f.low = true
		announce(self, "Low", now)
	end
	stepRoots(self, f, standing, now)
	if f.state == "Appear" then
		if now >= f.untilAt then
			ctx.mobs.setImmune(f.id, false)
			rest(self, f, now)
		end
		return
	elseif f.state == "Rage" then
		stepRings(self, f, standing, now)
		if not next(f.stumps) then
			endRage(self, f, info, true, standing, now)
		elseif now >= f.untilAt then
			endRage(self, f, info, false, standing, now)
		end
		return
	end
	local mark = M.phases[f.phase + 1]
	if mark and info.hp <= info.hpMax * mark then
		ctx.mobs.setTakenMult(f.id, 1)
		return startRage(self, f, now)
	elseif f.state == "Dazed" then
		if now >= f.untilAt then
			ctx.mobs.setTakenMult(f.id, 1)
			rest(self, f, now)
		end
		return
	end
	-- Bị làm chậm: đi chậm và ra đòn thưa hơn (nửa mức chậm)
	f.nextSwing += dt * info.slow * 0.5
	f.nextRoots += dt * info.slow * 0.5
	local swing = f.swing
	if swing then
		moveTo(self, f, swing.x, swing.z, 0, swing.speed * dt)
		if now >= swing.hitAt then
			f.swing = nil
			f.x, f.z, f.yaw = swing.x, swing.z, swing.yaw
			pose(self, f)
			local dx, dz = CombatRules.dirOfYaw(swing.yaw)
			for _, p in standing do
				if CombatRules.coneHit(swing.x, swing.z, dx, dz, M.swing.range, M.swing.angle / 2, p.x, p.z, PR) then
					strike(self, f, p.userId, M.swing.damagePct, "Swing")
				end
			end
		end
		return
	elseif f.state == "Swing" then
		if now >= f.untilAt then
			setState(self, f, "Idle", 0, "Idle")
		end
		return
	elseif #standing == 0 then
		return
	end
	local combo = f.combo
	if combo and now >= combo.at then
		f.combo = nil
		for _, p in standing do
			if p.userId == combo.userId then
				return startSwing(self, f, p, now)
			end
		end
	end
	local target, distance = nearest(f, standing)
	if now >= f.nextRoots and #f.roots == 0 then
		startRoots(self, f, standing, now)
	elseif now >= f.nextSwing and distance <= M.swing.reach + M.glide * M.swing.windup and not f.combo then
		startSwing(self, f, target, now)
	else
		local walking = moveTo(self, f, target.x, target.z, M.swing.reach, M.walk * (1 - info.slow) * dt)
		ctx.mobs.setState(f.id, if walking then "Walk" else "Idle")
	end
end

-- Bỏ trận (boss đã hạ hoặc bị xóa): trả mọi người về như thường
function BossService.Clear(self: BossService, now: number)
	local f = self.fight
	if f then
		self.fight = nil
		clearAttacks(self, f, now)
		for userId in f.inside do
			self.ctx.combat.setOverride(userId, nil)
		end
	end
end

-- Gọi 10 lần mỗi giây
function BossService.Step(self: BossService, now: number)
	local dt = math.clamp(now - self.last, 0, 0.5)
	self.last = now
	local s = B.schedule
	if not self.nextAt and #self.ctx.userIds() > 0 then
		self.nextAt = now + s.interval
	end
	local fight = self.fight
	local nextAt = self.nextAt
	if fight then
		self.nextAt = math.max(nextAt or 0, now + s.warn + s.tick) -- boss còn sống thì chưa gọi con kế
		stepFight(self, fight, now, dt)
	elseif nextAt then
		if not self.warned and now >= nextAt - s.warn then
			self.warned = true
			announce(self, "Soon", nextAt)
		end
		if now >= nextAt and self:Spawn(now) then
			self.warned = false
			self.nextAt = nextAt + s.interval
		end
	end
end

-- Người mới vào biết boss sắp tới hay đang ở sân
function BossService.Join(self: BossService, userId: number, now: number)
	local kind = if self.fight then "Appear" elseif self.warned then "Soon" else nil
	if kind then
		self.ctx.fireTo(userId, "BossEvent", { kind = kind, boss = KIND, area = AREA, at = if kind == "Soon" then self.nextAt else now })
	end
end

function BossService.Leave(self: BossService, userId: number)
	local f = self.fight
	if f then
		f.inside[userId] = nil
		f.free[userId] = nil
	end
end

-- Một lượt quay Ấn: Vàng, Bạc, Đồng chia riêng nhau. nil là không ra.
function BossService.rollSeal(roll: number, chances: { number }): number?
	local edge = 0
	for tier = #chances, 1, -1 do
		edge += chances[tier]
		if roll < edge then
			return tier
		end
	end
	return nil
end

-- Phần thưởng riêng của boss. Vàng và XP đã do RewardService phát.
local function pay(self: BossService, userId: number, down: any)
	local ctx, r = self.ctx, B.rewards
	local session = ctx.session(userId)
	local profile = session.profile
	local items: { { id: string, count: number } } = { { id = "NhuaThieng", count = r.sap } }
	if ctx.random() < r.forgetDewChance then
		table.insert(items, { id = "SuongQuen", count = 1 })
	end
	profile.bossKills[KIND] = (profile.bossKills[KIND] or 0) + 1
	profile.bossShards[KIND] = (profile.bossShards[KIND] or 0) + r.shardPerWin
	if not profile.titles[r.title] then
		profile.titles[r.title] = true
		ctx.notice(userId, "TitleMocTinh")
	end
	if session.main and session.main.level >= B.arena.minLevelSealDrop then
		local tier = BossService.rollSeal(ctx.random(), r.sealChance)
		if tier then
			table.insert(profile.seals, { id = "s" .. profile.nextId, kind = "RenThieng", tier = tier })
			profile.nextId += 1
			ctx.notice(userId, "SealDrop" .. tier)
		end
	end
	ctx.grant(userId, { items = items }, "Boss", { x = down.x, y = down.y, z = down.z })
	ctx.sync(userId)
	ctx.save(userId)
end

function BossService.MobDown(self: BossService, down: any)
	local f = self.fight
	if not f then
		return
	end
	local now = self.ctx.now()
	if f.stumps[down.id] then
		f.stumps[down.id] = nil
	elseif f.binds[down.id] then
		clearBind(self, f, down.id, now, true)
	elseif down.id == f.id then
		self:Clear(now)
		local names: { string } = {}
		for _, userId in down.winners do
			if self.ctx.session(userId) then -- người đã thoát game thì không còn phần
				table.insert(names, self.ctx.name(userId) :: string)
				pay(self, userId, down)
			end
		end
		self.bless:Apply(B.rewards.blessAreas, now)
		announce(self, "Down", now, names)
	end
end

return BossService
