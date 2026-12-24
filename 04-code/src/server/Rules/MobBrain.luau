--!strict
-- MobBrain: bộ não một con quái, chạy 10 lần mỗi giây. Thuần logic: đất, người, đòn đều qua Env nên chạy được bằng lune.
-- Trạng thái khớp thuộc tính State trên mạng: Spawn, Idle, Walk, Windup, Attack, Stagger, Purify.
local MobBrain = {}

export type Attack = {
	range: number,
	windup: number,
	cooldown: number,
	shape: string,
	radius: number?,
	angle: number?,
	width: number?,
	speed: number?,
	gaps: { { angle: number, width: number } }?,
	dive: boolean?,
}
export type Def = { damage: number, speed: number, radius: number, aggro: number, leash: number, fly: number?, attack: Attack? }
export type Mob = {
	id: string,
	kind: string,
	level: number,
	def: Def,
	hp: number,
	hpMax: number,
	x: number,
	y: number,
	z: number,
	yaw: number,
	homeX: number,
	homeZ: number,
	state: string,
	stateUntil: number,
	nextAttackAt: number,
	target: number?,
	wanderX: number?,
	wanderZ: number?,
	slowPct: number,
	slowUntil: number,
	frozenUntil: number,
	leashing: boolean,
	slot: number?, -- người mà quái đang giữ một suất "ra đòn cùng lúc"
	strike: Strike?,
}
-- Một đòn đang diễn ra. Với Ring, band lan dần từ tâm.
export type Strike = { attack: Attack, ox: number, oz: number, yaw: number, started: number, hit: { [number]: boolean }, tx: number, tz: number }
export type Target = { userId: number, x: number, y: number, z: number, radius: number, high: boolean }
export type Env = {
	ground: (number, number) -> number,
	walkable: (number, number) -> boolean,
	players: { Target },
	neighbors: { { id: string, x: number, z: number, r: number } },
	requestSlot: (number) -> boolean,
	releaseSlot: (number) -> (),
	announce: (Mob, Strike, hitAt: number) -> (), -- phát MobAct
	resolve: (Mob, Strike, now: number) -> (), -- tìm người nằm trong vùng đòn rồi trừ máu
	random: () -> number,
}
export type Rules = { MobSeparation: number, MaxAttackersPerPlayer: number }

local CHASE = 1.4 -- đuổi nhanh hơn đi dạo
local RANGED: Attack = { range = 60, windup = 1, cooldown = 3, shape = "Circle", radius = 4 } -- bắn trả người bay cao
local HOME_REACHED = 3

local function setState(mob: Mob, state: string, until_: number)
	mob.state = state
	mob.stateUntil = until_
end

local function dist(ax: number, az: number, bx: number, bz: number): number
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end

local function speedNow(mob: Mob, now: number): number
	return if now < mob.slowUntil then mob.def.speed * (1 - mob.slowPct) else mob.def.speed
end

local function release(mob: Mob, env: Env)
	if mob.slot then
		env.releaseSlot(mob.slot)
		mob.slot = nil
	end
	mob.strike = nil
end

-- Đi một bước tới (tx, tz): tự tách khỏi quái bên cạnh, không bước vào chỗ không đi được
local function walk(mob: Mob, tx: number, tz: number, speed: number, dt: number, env: Env, rules: Rules)
	local dx, dz = tx - mob.x, tz - mob.z
	local length = math.sqrt(dx * dx + dz * dz)
	if length < 1e-3 then
		return
	end
	local step = math.min(speed * dt, length)
	local nx, nz = mob.x + dx / length * step, mob.z + dz / length * step
	for _, other in env.neighbors do
		if other.id ~= mob.id then
			local ox, oz = nx - other.x, nz - other.z
			local d = math.sqrt(ox * ox + oz * oz)
			local want = (other.r + mob.def.radius) * rules.MobSeparation
			if d < want and d > 1e-3 then
				nx += ox / d * (want - d) * 0.5
				nz += oz / d * (want - d) * 0.5
			end
		end
	end
	if not env.walkable(nx, nz) then
		if env.walkable(nx, mob.z) then
			nz = mob.z
		elseif env.walkable(mob.x, nz) then
			nx = mob.x
		else
			return
		end
	end
	mob.x, mob.z = nx, nz
	mob.y = env.ground(nx, nz) + (mob.def.fly or 0)
	mob.yaw = math.atan2(-dx, -dz)
end

local function pickTarget(mob: Mob, env: Env): Target?
	local best, bestD = nil :: Target?, math.huge
	for _, p in env.players do
		local d = dist(mob.x, mob.z, p.x, p.z)
		local sticky = p.userId == mob.target
		if d <= mob.def.aggro * (if sticky then 1.6 else 1) and dist(p.x, p.z, mob.homeX, mob.homeZ) <= mob.def.leash and d < bestD then
			best, bestD = p, d
		end
	end
	return best
end

local function startAttack(mob: Mob, attack: Attack, target: Target, now: number, env: Env)
	local yaw = math.atan2(-(target.x - mob.x), -(target.z - mob.z))
	local strike: Strike = { attack = attack, ox = mob.x, oz = mob.z, yaw = yaw, started = 0, hit = {}, tx = target.x, tz = target.z }
	mob.strike = strike
	mob.yaw = yaw
	setState(mob, "Windup", now + attack.windup)
	env.announce(mob, strike, now + attack.windup)
end

-- Gồng xong thì ra đòn. Cú bổ nhào lao dọc vạch; vòng gai lan dần; còn lại trúng ngay.
local function land(mob: Mob, strike: Strike, now: number, env: Env)
	local attack = strike.attack
	strike.started = now
	if attack.shape == "Ring" then
		setState(mob, "Attack", now + (attack.radius or 0) / (attack.speed or 20))
	else
		env.resolve(mob, strike, now)
		setState(mob, "Attack", now + (if attack.dive then 0.3 else 0.4))
	end
end

-- Một nhịp suy nghĩ. dt là thời gian từ nhịp trước.
function MobBrain.step(mob: Mob, dt: number, now: number, env: Env, rules: Rules)
	if mob.state == "Purify" then
		return
	elseif now < mob.frozenUntil then
		if mob.state ~= "Idle" then
			release(mob, env)
			setState(mob, "Idle", mob.frozenUntil)
		end
		return
	elseif mob.state == "Spawn" or mob.state == "Stagger" then
		if now >= mob.stateUntil then
			setState(mob, "Idle", now)
		end
		return
	end

	local attack = mob.def.attack
	-- Đang gồng hoặc đang ra đòn: đứng yên chờ, trừ cú bổ nhào và vòng gai
	if mob.state == "Windup" then
		if now >= mob.stateUntil and mob.strike then
			land(mob, mob.strike, now, env)
		end
		return
	elseif mob.state == "Attack" then
		local strike = mob.strike
		if strike and strike.attack.dive then
			walk(mob, mob.x + -math.sin(strike.yaw) * 100, mob.z + -math.cos(strike.yaw) * 100, strike.attack.range / 0.3, dt, env, rules)
		elseif strike and strike.attack.shape == "Ring" then
			env.resolve(mob, strike, now)
		end
		if now >= mob.stateUntil then
			mob.nextAttackAt = now + (if strike then strike.attack.cooldown else 1)
			release(mob, env)
			setState(mob, "Idle", now)
		end
		return
	end

	-- Quá xa chỗ sinh thì về, vừa đi vừa hồi máu
	if dist(mob.x, mob.z, mob.homeX, mob.homeZ) > mob.def.leash then
		mob.leashing = true
		mob.target = nil
	end
	if mob.leashing then
		mob.hp = math.min(mob.hpMax, mob.hp + mob.hpMax * 0.2 * dt)
		walk(mob, mob.homeX, mob.homeZ, speedNow(mob, now) * CHASE * 1.3, dt, env, rules)
		setState(mob, "Walk", now)
		if dist(mob.x, mob.z, mob.homeX, mob.homeZ) < HOME_REACHED then
			mob.leashing = false
			setState(mob, "Idle", now + 1)
		end
		return
	end

	local target = pickTarget(mob, env)
	mob.target = if target then target.userId else nil
	if target and attack then
		local d = dist(mob.x, mob.z, target.x, target.z)
		local chosen = if target.high and d <= RANGED.range then RANGED else attack
		if now >= mob.nextAttackAt and d <= chosen.range and env.requestSlot(target.userId) then
			mob.slot = target.userId
			startAttack(mob, chosen, target, now, env)
			return
		end
		if not target.high and d > attack.range * 0.7 then
			walk(mob, target.x, target.z, speedNow(mob, now) * CHASE, dt, env, rules)
			setState(mob, "Walk", now)
		elseif mob.state ~= "Idle" then
			mob.yaw = math.atan2(-(target.x - mob.x), -(target.z - mob.z))
			setState(mob, "Idle", now)
		end
		return
	end

	-- Không có ai: đứng nghỉ rồi đi dạo quanh chỗ sinh
	if mob.state == "Walk" and mob.wanderX and mob.wanderZ then
		if dist(mob.x, mob.z, mob.wanderX, mob.wanderZ) < 1 or now >= mob.stateUntil then
			mob.wanderX, mob.wanderZ = nil, nil
			setState(mob, "Idle", now + 2 + env.random() * 3)
		else
			walk(mob, mob.wanderX, mob.wanderZ, speedNow(mob, now), dt, env, rules)
		end
	elseif now >= mob.stateUntil and mob.def.speed > 0 then
		local angle, radius = env.random() * math.pi * 2, 3 + env.random() * 5
		mob.wanderX, mob.wanderZ = mob.homeX + math.cos(angle) * radius, mob.homeZ + math.sin(angle) * radius
		setState(mob, "Walk", now + 4)
	elseif mob.state ~= "Idle" and mob.state ~= "Walk" then
		setState(mob, "Idle", now + 2)
	end
end

-- Bị đánh mạnh thì khựng
function MobBrain.stagger(mob: Mob, seconds: number, now: number, env: Env)
	if mob.state ~= "Purify" and mob.state ~= "Spawn" then
		release(mob, env)
		setState(mob, "Stagger", now + seconds)
	end
end

-- Hạ xong: ngừng mọi thứ, trả suất
function MobBrain.purify(mob: Mob, now: number, seconds: number, env: Env)
	release(mob, env)
	setState(mob, "Purify", now + seconds)
end

function MobBrain.new(id: string, kind: string, level: number, def: Def, hpMax: number, x: number, y: number, z: number, now: number): Mob
	return {
		id = id,
		kind = kind,
		level = level,
		def = def,
		hp = hpMax,
		hpMax = hpMax,
		x = x,
		y = y,
		z = z,
		yaw = 0,
		homeX = x,
		homeZ = z,
		state = "Spawn",
		stateUntil = now + 0.5,
		nextAttackAt = now + 1,
		slowPct = 0,
		slowUntil = 0,
		frozenUntil = 0,
		leashing = false,
	}
end

return MobBrain
