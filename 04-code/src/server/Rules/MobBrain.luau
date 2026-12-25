--!strict
--!native
-- MobBrain: bộ não một con quái, chạy 10 lần mỗi giây. Thuần logic: đất, người, đòn đều qua Env nên chạy được bằng lune.
-- Trạng thái khớp thuộc tính State trên mạng: Spawn, Idle, Walk, Windup, Attack, Stagger, Purify.
local MobBrain = {}

MobBrain.SPAWN = 1.2 -- giây trồi lên, chưa ai đánh được; dài hơn cảnh trồi 0,9 giây ở client để hình hiện xong trước

export type Attack = {
	range: number,
	windup: number,
	cooldown: number,
	shape: string,
	radius: number?,
	angle: number?,
	width: number?,
	act: string?,
	onSelf: boolean?,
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
	seed: number, -- góc riêng của từng con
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
	foe: number?, -- người vừa đánh mình: đuổi dù đứng ngoài tầm nhìn
	foeUntil: number,
	wanderX: number?,
	wanderZ: number?,
	slowPct: number,
	slowUntil: number,
	frozenUntil: number,
	leashing: boolean,
	slot: number?, -- người mà quái đang giữ một suất "ra đòn cùng lúc"
	strike: Strike?,
}
-- Một đòn đang diễn ra: ra từ (ox, oz); (tx, tz) là tâm vòng của đòn Circle
export type Strike = { attack: Attack, ox: number, oz: number, yaw: number, tx: number, tz: number }
-- chasers: số quái đang đuổi người này; maxChasers: quá số đó thì quái khác không kéo tới nữa
export type Target = { userId: number, x: number, y: number, z: number, radius: number, chasers: number, maxChasers: number }
export type Env = {
	ground: (number, number) -> number,
	walkable: (number, number) -> boolean,
	players: { Target },
	neighbors: { Mob }, -- mọi con còn sống, kể cả chính nó
	requestSlot: (number) -> boolean,
	releaseSlot: (number) -> (),
	announce: (Mob, Strike, hitAt: number) -> (), -- phát MobAct
	resolve: (Mob, Strike, now: number) -> (), -- tìm người nằm trong vùng đòn rồi trừ máu
	random: () -> number,
}
export type Rules = { HighAltitude: number }

local CHASE = 1.4 -- đuổi nhanh hơn đi dạo
MobBrain.RANGED = { range = 60, windup = 1, cooldown = 3, shape = "Circle", radius = 4, act = "Shoot" } :: Attack -- bắn trả người bay cao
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

-- Dời tới (nx, nz) nếu đi được; vướng thì trượt theo một trục
local function moveTo(mob: Mob, nx: number, nz: number, env: Env)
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
end

local MAX_PUSH = 1.2 -- stud mỗi nhịp, để tách ra êm chứ không bật đi

-- Không chồng lên quái khác và người: chồng bao nhiêu thì lùi ra bấy nhiêu. Nhờ vậy cả bầy tự đứng thành vòng quanh mục tiêu.
-- Trả về quãng chồng sâu nhất (không lấy tổng lực đẩy: bị kẹp hai bên thì lực triệt tiêu mà vẫn đang chồng).
local function spread(mob: Mob, env: Env): number
	local px, pz, r, deepest = 0, 0, mob.def.radius, 0
	local function push(x: number, z: number, want: number, share: number)
		local dx, dz = mob.x - x, mob.z - z
		local d2 = dx * dx + dz * dz
		if d2 < want * want then
			local d = math.sqrt(d2)
			if d < 1e-3 then -- trùng khít: mỗi con lùi một hướng riêng
				dx, dz, d = math.cos(mob.seed), math.sin(mob.seed), 1
			end
			deepest = math.max(deepest, want - d)
			local k = (want - d) * share / d
			px += dx * k
			pz += dz * k
		end
	end
	local x, z = mob.x, mob.z
	for _, other in env.neighbors do
		local reach = r + other.def.radius
		if math.abs(other.x - x) < reach and math.abs(other.z - z) < reach and other ~= mob then
			local still = other.state == "Windup" or other.state == "Attack" or other.state == "Stagger"
			push(other.x, other.z, reach, if still then 1 else 0.75) -- con kia đang ra đòn, không nhường được
		end
	end
	for _, p in env.players do
		local reach = r + p.radius
		if math.abs(p.x - mob.x) < reach and math.abs(p.z - mob.z) < reach then
			push(p.x, p.z, reach, 1)
		end
	end
	local length = math.sqrt(px * px + pz * pz)
	if length > 0.02 then
		local k = math.min(1, MAX_PUSH / length)
		moveTo(mob, mob.x + px * k, mob.z + pz * k, env)
	end
	return deepest
end

local function walk(mob: Mob, tx: number, tz: number, speed: number, dt: number, env: Env)
	local dx, dz = tx - mob.x, tz - mob.z
	local length = math.sqrt(dx * dx + dz * dz)
	if length > 1e-3 then
		local step = math.min(speed * dt, length)
		moveTo(mob, mob.x + dx / length * step, mob.z + dz / length * step, env)
		mob.yaw = math.atan2(-dx, -dz)
	end
end

-- Người gần nhất trong tầm nhìn, hoặc người vừa đánh mình. Người đã có đủ quái đuổi thì bỏ qua.
local function pickTarget(mob: Mob, env: Env, now: number): Target?
	local best, bestD = nil :: Target?, math.huge
	for _, p in env.players do
		local dx, dz = p.x - mob.x, p.z - mob.z
		local d = dx * dx + dz * dz -- bình phương khoảng cách
		local mine = p.userId == mob.target
		local see = mob.def.aggro * (if mine then 1.6 else 1)
		if
			d < bestD
			and (p.userId == mob.foe and now < mob.foeUntil or d <= see * see and (mine or p.chasers < p.maxChasers))
			and dist(p.x, p.z, mob.homeX, mob.homeZ) <= mob.def.leash
		then
			best, bestD = p, d
		end
	end
	if best and best.userId ~= mob.target then
		best.chasers += 1
	end
	return best
end

local function startAttack(mob: Mob, attack: Attack, target: Target, now: number, env: Env)
	local yaw = math.atan2(-(target.x - mob.x), -(target.z - mob.z))
	local strike: Strike = { attack = attack, ox = mob.x, oz = mob.z, yaw = yaw, tx = if attack.onSelf then mob.x else target.x, tz = if attack.onSelf then mob.z else target.z }
	mob.strike = strike
	mob.yaw = yaw
	setState(mob, "Windup", now + attack.windup)
	env.announce(mob, strike, now + attack.windup)
end

-- Gồng xong thì ra đòn, trúng ngay. Cú bổ nhào lao dọc vạch.
local function land(mob: Mob, strike: Strike, now: number, env: Env)
	env.resolve(mob, strike, now)
	setState(mob, "Attack", now + (if strike.attack.dive then 0.3 else 0.4))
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
	-- Đang gồng hoặc đang ra đòn: đứng yên chờ, trừ cú bổ nhào.
	if mob.state == "Windup" then
		if now >= mob.stateUntil and mob.strike then
			land(mob, mob.strike, now, env)
		end
		return
	elseif mob.state == "Attack" then
		local strike = mob.strike
		if strike and strike.attack.dive then
			walk(mob, mob.x + -math.sin(strike.yaw) * 100, mob.z + -math.cos(strike.yaw) * 100, strike.attack.range / 0.3, dt, env)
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
		walk(mob, mob.homeX, mob.homeZ, speedNow(mob, now) * CHASE * 1.3, dt, env)
		setState(mob, "Walk", now)
		if dist(mob.x, mob.z, mob.homeX, mob.homeZ) < HOME_REACHED then
			mob.leashing = false
			setState(mob, "Idle", now + 1)
		end
		return
	end

	local target = pickTarget(mob, env, now)
	if mob.target and not target then
		mob.leashing = true -- mục tiêu ngất, vào cổng hoặc bỏ đi: về chỗ và hồi máu
	end
	mob.target = if target then target.userId else nil
	if target and attack then
		local overlap = spread(mob, env)
		local d = dist(mob.x, mob.z, target.x, target.z)
		local high = target.y - env.ground(mob.x, mob.z) > rules.HighAltitude
		local chosen = if high and d <= MobBrain.RANGED.range then MobBrain.RANGED else attack
		-- Còn chồng lên con khác thì tách ra đã: vào thế ra đòn là đứng yên, sẽ chồng suốt cú đánh
		if now >= mob.nextAttackAt and d <= chosen.range and overlap < mob.def.radius * 0.15 and env.requestSlot(target.userId) then
			mob.slot = target.userId
			startAttack(mob, chosen, target, now, env)
			return
		end
		local packed = overlap > mob.def.radius * 0.1 and d <= attack.range + mob.def.radius * 2 -- vướng con đứng trước: tách ra rồi mới lách tiếp, đừng chen
		if not high and not packed and d > math.max(attack.range * 0.7, mob.def.radius + target.radius + 0.3) then
			walk(mob, target.x, target.z, speedNow(mob, now) * CHASE, dt, env)
			spread(mob, env) -- bước tới có thể vừa chen vào con khác
			setState(mob, "Walk", now)
		elseif mob.state ~= "Idle" then
			mob.yaw = math.atan2(-(target.x - mob.x), -(target.z - mob.z))
			setState(mob, "Idle", now)
		end
		return
	end

	mob.hp = math.min(mob.hpMax, mob.hp + mob.hpMax * 0.2 * dt)
	-- Không có ai: đứng nghỉ rồi đi dạo quanh chỗ sinh
	if mob.state == "Walk" and mob.wanderX and mob.wanderZ then
		if dist(mob.x, mob.z, mob.wanderX, mob.wanderZ) < 1 or now >= mob.stateUntil then
			mob.wanderX, mob.wanderZ = nil, nil
			setState(mob, "Idle", now + 2 + env.random() * 3)
		else
			walk(mob, mob.wanderX, mob.wanderZ, speedNow(mob, now), dt, env)
			spread(mob, env)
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
		seed = #id * 1.7 + (tonumber(string.sub(id, 2)) or 0) * 2.4,
		x = x,
		y = y,
		z = z,
		yaw = 0,
		homeX = x,
		homeZ = z,
		state = "Spawn",
		stateUntil = now + (if def.speed > 0 then MobBrain.SPAWN else 0.5),
		nextAttackAt = now + 1,
		slowPct = 0,
		slowUntil = 0,
		frozenUntil = 0,
		leashing = false,
		foeUntil = 0,
	}
end

return MobBrain
