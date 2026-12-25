-- storyfake: server giả cho các bài kiểm tra Story: đồng hồ tay, quái và người chơi chỉ là bảng số, ghi lại mọi remote.
-- Máu, ngất, miễn thương dùng đúng Rules/Fighter thật; đóng góp và ngưỡng dùng đúng CombatRules thật.
local Config = require("../src/shared/Config")
local CombatRules = require("../src/shared/CombatRules")
local StatRules = require("../src/shared/StatRules")
local GrowthRules = require("../src/shared/GrowthRules")
local ProfileSchema = require("../src/server/Rules/ProfileSchema")
local Fighter = require("../src/server/Rules/Fighter")
local BambooLayout = require("../src/shared/BambooLayout")

local RULES = {
	ManaRegen = Config.Combat.ManaRegen, HpRegenOutOfCombat = Config.Combat.HpRegenOutOfCombat,
	HpRegenIdleAfter = Config.Combat.HpRegenIdleAfter, DownSeconds = Config.Combat.DownSeconds,
}

-- Species.luau chỉ nạp được trong Roblox; id loài = hệ + độ hiếm
local Species = {}
function Species.get(id: string): any
	for _, element in Config.Elements do
		local rarity = if string.sub(id, 1, #element) == element then Config.Rarity[string.sub(id, #element + 1)] else nil
		if rarity then
			return { id = id, element = element, basePower = rarity.power }
		end
	end
	return nil
end

local fake = {}

function fake.dragon(id: string, species: string, level: number, stage: number?): any
	return {
		id = id, species = species, level = level, xp = 0, nameKey = "", locked = false, zone = 1,
		stage = stage or 1, stats = StatRules.empty(), autoStats = false, overflowXp = 0,
	}
end

-- seed cố định để bài chạy lại y hệt
function fake.new(seed: number?): any
	local w: any = { t = 1000, players = {}, mobs = {}, nextMob = 1, sent = {}, notices = {}, grants = {}, logs = {}, downs = {}, casts = {}, studio = false, testServer = false, owner = 999 }
	local rng = (seed or 1) * 7919 % 2147483647
	local function random(): number
		rng = rng * 48271 % 2147483647
		return rng / 2147483647
	end
	w.random = random

	function w.recompute(p: any)
		local s, d = p.session, p.session.main
		if d then
			local level = math.min(d.level, s.levelCap or d.level)
			local base = Species.get(d.species).basePower
			s.element = Species.get(d.species).element
			s.power = StatRules.power(base, level, "atk", d.stats, s.bonus.atk, Config.Stats)
			s.skillPower = StatRules.power(base, level, "skill", d.stats, s.bonus.skill, Config.Stats)
			Fighter.setMax(p.f, StatRules.hpMax(level, d.stats, s.bonus.hp, Config.Stats), StatRules.manaMax(d.stats, s.bonus.mana, Config.Stats))
		end
	end
	function w.add(userId: number, dragons: { any }?, x: number?, z: number?): any
		local profile = ProfileSchema.new()
		profile.dragons = dragons or {}
		profile.nextId = #profile.dragons + 1
		profile.mainId = if profile.dragons[1] then profile.dragons[1].id else nil
		local p: any = {
			x = x or 0, z = z or 0, y = 3,
			attrs = { Mounted = if dragons and dragons[1] and dragons[1].stage >= 2 then true else nil }, -- rồng lớn thì cưỡi mới đánh được
			f = Fighter.new(100, 100, w.t),
			session = { profile = profile, main = profile.dragons[1], gold = { Value = 0 }, bonus = StatRules.empty(), stage = "Baby" },
			syncs = 0,
		}
		w.players[userId] = p
		w.recompute(p)
		return p
	end
	function w.count(remote: string, kind: string?): number
		local n = 0
		for _, item in w.sent do
			if not item.to and item.remote == remote and (not kind or item.payload.kind == kind or item.payload.act == kind) then
				n += 1
			end
		end
		return n
	end
	-- Trừ máu quái như MobService.Damage
	function w.hit(id: string, amount: number, userId: number?): number
		local m = w.mobs[id]
		if not m or m.dead or m.immune or amount <= 0 then
			return 0
		end
		amount *= m.taken * (if w.t < m.vulnUntil then m.vuln else 1)
		local dealt = math.min(amount, m.hp)
		m.hp -= dealt
		if userId then
			CombatRules.credit(m.contrib, userId, dealt)
		end
		if m.hp <= 0 then
			m.dead = true
			local def = Config.Mobs[m.kind]
			local winners = CombatRules.qualified(m.contrib, m.hpMax, def.threshold, def.maxRewarded)
			local paid = {}
			for _, u in winners do
				paid[u] = { gold = def.gold, xp = def.xp }
				if w.players[u] and w.players[u].session.main then
					w.addXp(w.players[u], def.xp)
				end
			end
			for _, listener in w.downs do
				listener({ id = id, kind = m.kind, tier = m.tier, level = m.level, x = m.x, y = m.y, z = m.z, winners = winners, paid = paid })
			end
		end
		return dealt
	end
	function w.kill(kind: string, userId: number, level: number?, x: number?, z: number?)
		local id = w.ctx.mobs.spawn(kind, { x = x or 0, y = 0, z = z or 0 }, level or 5)
		w.hit(id, 1e9, userId)
	end
	function w.addXp(p: any, gain: number)
		for _, d in { p.session.main, p.session.companion } do
			d.level, d.xp, d.overflowXp = GrowthRules.addXp(d.level, d.xp, d.overflowXp, gain, d.stage, Config.Growth)
		end
		w.recompute(p)
	end

	local function mob(id: string): any
		local m = w.mobs[id]
		return if m and not m.dead then m else nil
	end
	local function player(userId: number): any
		return w.players[userId]
	end
	local a = BambooLayout.Arena
	local e = BambooLayout.Gates.SanMocTinh
	w.ctx = {
		now = function() return w.t end,
		random = random,
		isStudio = function() return w.studio end,
		isTestServer = function() return w.testServer end,
		species = Species.get,
		ownerId = function() return w.owner end,
		log = function(line) table.insert(w.logs, line) end,
		fireAll = function(remote, payload) table.insert(w.sent, { remote = remote, payload = payload, at = w.t }) end,
		fireTo = function(userId, remote, payload) table.insert(w.sent, { remote = remote, payload = payload, at = w.t, to = userId }) end,
		notice = function(userId, key) table.insert(w.notices, { userId = userId, key = key }) end,
		userIds = function()
			local list = {}
			for userId in w.players do table.insert(list, userId) end
			table.sort(list)
			return list
		end,
		session = function(userId) return player(userId) and player(userId).session end,
		name = function(userId) return "P" .. userId end,
		position = function(userId)
			local p = player(userId)
			return if p then { x = p.x, y = p.y, z = p.z } else nil
		end,
		look = function() return 0, -1 end,
		attr = function(userId, name) return player(userId).attrs[name] end,
		setAttr = function(userId, name, value) player(userId).attrs[name] = value end,
		sync = function(userId) player(userId).syncs += 1 end,
		save = function() end,
		refresh = function(userId) w.recompute(player(userId)) end,
		grant = function(userId, amount, source)
			table.insert(w.grants, { userId = userId, amount = amount, source = source })
			local p = player(userId)
			p.session.gold.Value += amount.gold or 0
			for _, item in amount.items or {} do
				local items = p.session.profile.items
				items[item.id] = (items[item.id] or 0) + item.count
			end
			if p.session.main and (amount.xp or 0) > 0 then
				w.addXp(p, amount.xp)
			end
		end,
		evolve = function(_, d)
			if not GrowthRules.canEvolve(d.level, d.stage, Config.Growth) then return false end
			d.stage, d.level, d.xp, d.overflowXp = GrowthRules.evolve(d.level, d.xp, d.overflowXp, d.stage, Config.Growth)
			return true
		end,
		setCompanion = function(userId, d) player(userId).session.companion = d end,
		mount = function(userId, on) player(userId).attrs.Mounted = on end,
		travel = function(userId, area)
			local g = BambooLayout.Gates[area]
			if not g then return false end
			player(userId).x, player(userId).z = g.x, g.z
			return true
		end,
		combat = {
			damage = function(userId, amount, _, kind)
				local p = player(userId)
				if p.dodge and p.dodge(kind) then return 0 end
				return (Fighter.damage(p.f, amount, w.t, RULES))
			end,
			hpMax = function(userId) return player(userId).f.hpMax end,
			isDown = function(userId) return Fighter.isDown(player(userId).f, w.t) end,
			heal = function(userId, amount) Fighter.heal(player(userId).f, amount, w.t) end,
			addMana = function(userId, amount) local f = player(userId).f f.mana = math.min(f.manaMax, f.mana + amount) end,
			stun = function(userId, seconds) Fighter.stun(player(userId).f, seconds, w.t) end,
			unstun = function(userId) if player(userId) then player(userId).f.stunUntil = 0 end end,
			setImmune = function(userId, seconds) Fighter.setImmune(player(userId).f, seconds, w.t) end,
			setOverride = function(userId, o)
				local p = player(userId)
				if p then
					p.session.levelCap = o and o.levelCap
					p.f.downSeconds = o and o.reviveAfter
					p.reviveAt = o and o.reviveAt
					w.recompute(p)
				end
			end,
			useFusion = function(userId, cooldown)
				local f = player(userId).f
				local reason = Fighter.denied(f, "fusion", 0, w.t)
				if not reason then Fighter.spend(f, "fusion", 0, cooldown, w.t) end
				return reason
			end,
		},
		mobs = {
			spawn = function(kind, at, level, options)
				local def, o = Config.Mobs[kind], options or {}
				local id = "m" .. w.nextMob
				w.nextMob += 1
				local hp = o.hp or (if def.tier == "normal" or def.tier == "elite" then CombatRules.atLevel(def.hp, level, Config.Stats.LevelGrowth) else def.hp)
				w.mobs[id] = { id = id, kind = kind, tier = def.tier, level = level, hp = hp, hpMax = hp, x = at.x, y = at.y, z = at.z, radius = def.radius,
					immune = o.immune == true, taken = 1, vuln = 1, vulnUntil = 0, slowPct = 0, slowUntil = 0, attrs = {}, state = "Spawn", contrib = CombatRules.newContrib() }
				return id
			end,
			get = function(id)
				local m = mob(id)
				if m then m.slow = if w.t < m.slowUntil then m.slowPct else 0 end
				return m
			end,
			near = function(x, z, radius)
				local list = {}
				for _, m in w.mobs do
					local d = math.sqrt((m.x - x) ^ 2 + (m.z - z) ^ 2)
					if not m.dead and d <= radius + m.radius then
						m.d = d
						table.insert(list, m)
					end
				end
				table.sort(list, function(p, q) return p.d < q.d end)
				return list
			end,
			remove = function(id) w.mobs[id] = nil end,
			damage = function(id, amount, userId) return w.hit(id, amount, userId) end,
			heal = function(id, amount)
				local m = mob(id)
				local gain = math.min(amount, m.hpMax - m.hp)
				m.hp += gain
				CombatRules.heal(m.contrib, gain)
			end,
			setImmune = function(id, on) mob(id).immune = on end,
			setTakenMult = function(id, mult) mob(id).taken = mult end,
			setAttr = function(id, name, value) mob(id).attrs[name] = value end,
			setState = function(id, state) mob(id).state = state end,
			setPose = function(id, x, y, z, yaw)
				local m = mob(id)
				m.x, m.y, m.z, m.yaw = x, y, z, yaw
				assert(x == x and z == z and yaw == yaw, "tư thế NaN")
			end,
			slow = function(id, pct, seconds) local m = mob(id) m.slowPct, m.slowUntil = pct, w.t + seconds end,
			freeze = function(id, seconds) local m = mob(id) m.frozen = w.t + seconds end,
			vuln = function(id, mult, seconds) local m = mob(id) m.vuln, m.vulnUntil = mult, w.t + seconds end,
			pull = function(id) mob(id).pulled = true end,
			onDown = function(listener) table.insert(w.downs, listener) end,
		},
		onCast = function(listener) table.insert(w.casts, listener) end,
		arena = { x = a.x, y = a.y, z = a.z, radius = a.radius, rim = BambooLayout.ArenaRim, stumps = BambooLayout.Stumps, entrance = { x = e.x, y = e.y, z = e.z } },
		areaAt = BambooLayout.areaAt,
		groundAt = function() return a.y end,
	}
	-- Máu người chơi: tỉnh lại, hồi khi ngừng đánh
	function w.fighters(dt: number)
		for _, p in w.players do
			local f = p.f
			if f.downUntil and w.t >= f.downUntil then
				Fighter.revive(f, w.t)
				if p.reviveAt then p.x, p.z = p.reviveAt.x, p.reviveAt.z end
			end
			Fighter.regen(f, dt, w.t, RULES)
		end
	end
	return w
end

return fake
