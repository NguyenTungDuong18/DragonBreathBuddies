-- boss: trọn trận Mộc Tinh trên server thật (BossService) với người chơi giả né được 90 / 75 / 50% đòn.
-- Chạy: tools/lune run tests/boss.luau
local kit = require("./kit")
local fake = require("./storyfake")
local Config = require("../src/shared/Config")
local CombatRules = require("../src/shared/CombatRules")
local StatRules = require("../src/shared/StatRules")
local Fighter = require("../src/server/Rules/Fighter")
local BlessService = require("../src/server/Story/BlessService")
local BossService = require("../src/server/Story/BossService")
local test, eq = kit.test, kit.eq

local M = Config.Boss.MocTinh
local DT = 0.1
local DPS = 2.5 -- sát thương một mục tiêu mỗi giây chia cho sức (balance.luau: 67,8 ở cấp 20 cộng đều, cả hai chiêu)
local UPTIME, CROWD = 0.8, 0.2 -- cùng giả định với balance.luau: phần thời gian đánh trúng, đông thì mỗi người đánh kém đi
local WALK = 16

local function build(seed: number, players: number, dodge: number, level: number?): any
	local w = fake.new(seed)
	w.uptime = UPTIME / (1 + CROWD * (players - 1))
	w.bless = BlessService.new(w.ctx)
	w.boss = BossService.new(w.ctx, w.bless)
	for i = 1, players do
		local d = fake.dragon("d1", "FireCommon", level or 20, 2)
		d.stats = StatRules.auto(d.stats, d.level, Config.Stats)
		local a = w.ctx.arena
		local p = w.add(i, { d }, a.x + math.cos(i) * 20, a.z + math.sin(i) * 20)
		p.busy = 0
		p.dodge = function()
			-- đang bị trói thì không né được
			if w.t < p.f.stunUntil then
				return false
			end
			local ok = w.random() < dodge
			p.busy = w.t + 0.4 -- né xong mới đánh tiếp
			return ok
		end
	end
	return w
end

-- Người chơi giả: chạy tới mục tiêu, đánh khi trong tầm. Ưu tiên cứu đồng đội, rồi gốc ma, rồi boss.
local function act(w: any, p: any)
	local f = p.f
	if Fighter.isDown(f, w.t) or not w.boss.fight then
		return
	end
	local boss, target, best = nil, nil, math.huge
	for _, m in w.mobs do
		if not m.dead then
			if m.kind == "MocTinh" then
				boss = m
			else
				local d = (m.x - p.x) ^ 2 + (m.z - p.z) ^ 2 - (if m.kind == "ReTroi" then 1e4 else 0)
				if d < best then
					target, best = m, d
				end
			end
		end
	end
	target = target or boss
	if not target then
		return
	end
	-- Yếu máu thì lùi ra thở (luật chung: 5 giây không đánh là hồi 8% mỗi giây); trong Rừng Nổi Giận thì phải phá gốc
	p.resting = target == boss and f.hp < f.hpMax * (if p.resting then 0.9 else 0.45)
	if p.resting then
		return
	end
	local dx, dz = target.x - p.x, target.z - p.z
	local d = math.sqrt(dx * dx + dz * dz)
	local reach = Config.Breath.ConeRange + target.radius - 2
	local stunned = w.t < f.stunUntil
	if d > reach then
		if not stunned then
			local step = math.min(WALK * DT, d - reach + 0.1)
			p.x += dx / d * step
			p.z += dz / d * step
		end
		return
	end
	if w.t >= p.busy then
		f.lastCombatAt = w.t -- đang đánh thì không tự hồi máu
		w.hit(target.id, p.session.power * DPS * DT * w.uptime * (if stunned then 0.6 else 1), p.id)
	end
end

local function step(w: any)
	w.t += DT
	w.fighters(DT)
	for id, p in w.players do
		p.id = id
		act(w, p)
	end
	w.boss:Step(w.t)
end

-- Một trận: "thắng", "thua" (hồi đầy), hoặc "kẹt" sau `limit` giây
local function fight(seed: number, players: number, dodge: number, limit: number?): (string, number, any)
	local w = build(seed, players, dodge)
	w.boss:Spawn(w.t)
	local from = w.t
	while w.t - from < (limit or 2400) do
		step(w)
		if not w.boss.fight then
			return "thắng", w.t - from, w
		elseif w.count("BossEvent", "Reset") > 0 then
			return "thua", w.t - from, w
		end
	end
	return "kẹt", w.t - from, w
end

print("== Mộc Tinh: tỉ lệ thắng và thời gian (phút), rồng Thường cấp 20 cộng đều ==")
local RUNS = 40
local table_: { [string]: { rate: number, minutes: number, rage: number, stuck: number } } = {}
for _, players in { 1, 3, 5, 16 } do
	for _, dodge in { 0.9, 0.75, 0.5 } do
		local wins, minutes, stuck, rages, rageTime = 0, 0, 0, 0, 0
		for seed = 1, if players == 16 then 6 else RUNS do
			local result, seconds, w = fight(seed * 31 + players, players, dodge)
			if result == "kẹt" then
				stuck += 1
			elseif result == "thắng" then
				wins += 1
				minutes += seconds / 60
			end
			local started = nil
			for _, item in w.sent do
				if item.remote == "MobAct" and item.payload.act == "Rage" then
					started = item.at
				elseif item.remote == "MobAct" and item.payload.act == "Dazed" and started then
					rages += 1
					rageTime += item.at - started
				end
			end
		end
		local runs = if players == 16 then 6 else RUNS
		local row = { rate = wins / runs, minutes = if wins > 0 then minutes / wins else 0, rage = rageTime / math.max(1, rages), stuck = stuck }
		table_[players .. "/" .. dodge] = row
		print(string.format("%2d người, né %2d%%: thắng %3d%%, hạ trong %4.1f phút, phá 4 gốc %4.1f giây", players, dodge * 100, row.rate * 100, row.minutes, row.rage))
	end
end

print("\nKiểm mục tiêu")
test("đi một mình: né 90% thì thắng được, né 50% thì thua", function()
	assert(table_["1/0.9"].rate >= 0.6, `né 90%: {table_["1/0.9"].rate}`)
	assert(table_["1/0.75"].rate <= 0.35, `né 75%: {table_["1/0.75"].rate}`)
	eq(table_["1/0.5"].rate, 0)
end)
test("thời gian hạ: một người 10-15 phút, 5 người khoảng 4 phút", function()
	assert(table_["1/0.9"].minutes >= 10 and table_["1/0.9"].minutes <= 15, `một người: {table_["1/0.9"].minutes}`)
	assert(table_["5/0.9"].minutes >= 3.4 and table_["5/0.9"].minutes <= 4.6, `5 người: {table_["5/0.9"].minutes}`)
	assert(table_["5/0.75"].rate >= 0.9)
end)
test("phá 4 gốc: một người 18-22 giây, 5 người dưới 9 giây", function()
	assert(table_["1/0.9"].rage >= 18 and table_["1/0.9"].rage <= 22, `một người: {table_["1/0.9"].rage}`)
	assert(table_["5/0.9"].rage <= 9, `5 người: {table_["5/0.9"].rage}`)
end)
test("1, 3, 5, 16 người: không trận nào kẹt", function()
	for key, row in table_ do
		eq(row.stuck, 0, key)
	end
end)

print("\nTừng luật của trận")
-- Chạy tới khi điều kiện đúng; quá hạn thì hỏng bài
local function untilTrue(w: any, limit: number, check: () -> boolean, label: string)
	local from = w.t
	while not check() do
		assert(w.t - from < limit, "quá giờ chờ: " .. label)
		step(w)
	end
end
local function bossOf(w: any): any
	return w.mobs[w.boss.fight.id]
end
local function idleWorld(players: number): any -- không ai né, không ai đánh
	local w = build(5, players, 0)
	w.uptime = 0
	return w
end

test("lịch: người đầu vào thì báo trước 2 phút, boss ra ở phút 15, người vào sau được báo lại", function()
	local w = idleWorld(0)
	w.t += 5000
	w.boss:Step(w.t)
	eq(w.boss.nextAt, nil)
	w.add(1, { fake.dragon("d1", "FireCommon", 5) })
	local start = w.t
	while not w.boss.fight do
		w.t += 1
		w.boss:Step(w.t)
		assert(w.t - start <= 902)
		if w.t - start == 779 then
			eq(w.count("BossEvent"), 0)
		end
	end
	eq(w.count("BossEvent", "Soon"), 1)
	eq(w.count("BossEvent", "Appear"), 1)
	assert(math.abs(w.t - start - 900) <= 2)
	w.boss:Join(1, w.t)
	eq(w.sent[#w.sent].to, 1)
	eq(w.sent[#w.sent].payload.kind, "Appear")
	-- còn sống thì không có con thứ hai, và không báo trước
	for _ = 1, 2000 do
		w.t += 1
		w.boss:Step(w.t)
	end
	eq(w.count("BossEvent", "Appear"), 1)
	eq(w.count("BossEvent", "Soon"), 1)
	w.hit(w.boss.fight.id, 1e9, 1)
	local down = w.t
	untilTrue(w, 1000, function() return w.boss.fight ~= nil end, "con kế")
	assert(w.t - down >= 119, "con kế phải có 2 phút báo trước")
	eq(w.count("BossEvent", "Soon"), 2)
end)

test("mọi đòn báo trước ít nhất 0,7 giây, trúng đúng hitAt, không đòn nào hạ người đầy máu", function()
	local w = idleWorld(1)
	local p = w.players[1]
	local pending: { any } = {}
	w.ctx.combat.damage = function(_, amount, _, kind)
		assert(amount < p.f.hpMax * 0.5, "đòn quá mạnh")
		if kind ~= "Thorn" then
			local ok = false
			for _, item in w.sent do
				local a = item.payload
				if item.remote == "MobAct" and a.range > 0 and a.shape ~= "Ring" and w.t >= a.hitAt - 1e-6 and w.t - a.hitAt < DT + 1e-6 then
					ok = true
					assert(a.hitAt - a.at >= 0.7, "báo trước quá ngắn")
				end
			end
			assert(ok, kind .. " trúng mà không báo")
		end
		pending[kind] = true
		return 0
	end
	w.boss:Spawn(w.t)
	untilTrue(w, 60, function() return pending.Swing and pending.Root end, "quật và rễ")
	bossOf(w).hp = bossOf(w).hpMax * 0.7
	untilTrue(w, 60, function() return pending.Thorn end, "vòng gai")
end)

test("Quật Cành chỉ trúng phía trước; đứng sau lưng thì không sao", function()
	local w = idleWorld(1)
	local p, hits = w.players[1], 0
	w.ctx.combat.damage = function(_, _, _, kind)
		hits += if kind == "Swing" then 1 else 0
		return 0
	end
	w.boss:Spawn(w.t)
	for _ = 1, 3 do
		untilTrue(w, 40, function() return w.boss.fight.swing ~= nil end, "gồng")
		local swing = w.boss.fight.swing
		local dx, dz = CombatRules.dirOfYaw(swing.yaw)
		p.x, p.z = swing.x - dx * 6, swing.z - dz * 6
		untilTrue(w, 3, function() return w.boss.fight.swing == nil end, "quật xong")
	end
	eq(hits, 0)
end)

test("khe của vòng gai an toàn, ngoài khe thì trúng", function()
	local w = idleWorld(2)
	local hits: { [number]: number } = {}
	w.ctx.combat.damage = function(userId, _, _, kind)
		hits[userId] = (hits[userId] or 0) + (if kind == "Thorn" then 1 else 0)
		return 0
	end
	w.boss:Spawn(w.t)
	untilTrue(w, 20, function() return w.boss.fight.state == "Idle" end, "xuất hiện xong")
	bossOf(w).hp = bossOf(w).hpMax * 0.7
	untilTrue(w, 20, function() return #w.boss.fight.rings > 0 end, "vòng gai")
	w.boss.fight.nextRing = math.huge -- chỉ xét một vòng
	local gap = w.boss.fight.rings[1].gaps[1].angle
	local a = w.ctx.arena
	for userId, degrees in { gap, gap + 180 / M.rage.ring.gaps } do -- giữa khe, và chính giữa hai khe
		-- góc đo như CombatRules.ringHit với yaw 0 (nhìn -Z)
		local r = math.rad(degrees)
		w.players[userId].x, w.players[userId].z = a.x + math.sin(r) * 20, a.z - math.cos(r) * 20
	end
	local first = w.boss.fight.rings[1]
	untilTrue(w, 10, function() return not table.find(w.boss.fight.rings, first) end, "vòng đầu lan hết")
	eq(hits[1] or 0, 0)
	assert(hits[2] == 1, `trúng {hits[2]} lần`)
end)

test("Rễ Trói: trúng thì bị trói, đồng đội phá rễ là thoát ngay, boss lao tới quật người bị trói", function()
	local w = idleWorld(2)
	w.boss:Spawn(w.t)
	untilTrue(w, 60, function() return next(w.boss.fight.binds) ~= nil end, "trói")
	local id, held = next(w.boss.fight.binds)
	local p = w.players[held.userId]
	assert(w.t < p.f.stunUntil)
	eq(w.mobs[id].kind, "ReTroi")
	w.hit(id, 1e9, 3 - held.userId)
	assert(w.t >= p.f.stunUntil, "phá rễ mà vẫn bị trói")
	eq(next(w.boss.fight.binds) == id, false)
	-- không cứu: quật trúng lúc còn bị trói
	local w2 = idleWorld(1)
	w2.boss:Spawn(w2.t)
	untilTrue(w2, 60, function() return next(w2.boss.fight.binds) ~= nil end, "trói một mình")
	untilTrue(w2, 2, function() return w2.boss.fight.swing ~= nil end, "lao tới")
	assert(w2.boss.fight.swing.hitAt <= w2.players[1].f.stunUntil + 0.05, "quật phải tới lúc còn bị trói")
end)

test("Rừng Nổi Giận: miễn nhiễm; phá đủ 4 gốc thì choáng và nhận thêm 50%", function()
	local w = idleWorld(5)
	w.boss:Spawn(w.t)
	untilTrue(w, 20, function() return w.boss.fight.state == "Idle" end, "xuất hiện")
	local boss = bossOf(w)
	w.hit(boss.id, boss.hpMax * 0.26, 1)
	step(w)
	eq(w.boss.fight.state, "Rage")
	eq(w.hit(boss.id, 100, 1), 0)
	local stumps = 0
	for _, m in w.mobs do
		if m.kind == "GocTreMa" then
			stumps += 1
			w.hit(m.id, 1e9, 1)
		end
	end
	eq(stumps, 4)
	step(w)
	eq(w.boss.fight.state, "Dazed")
	eq(w.hit(boss.id, 100, 1), 150)
	untilTrue(w, 8, function() return w.boss.fight.state == "Idle" end, "tỉnh choáng")
	eq(w.hit(boss.id, 100, 1), 100)
end)

test("Rừng Nổi Giận quá 25 giây: boss hồi 10%, gốc biến mất, trận tiếp tục", function()
	local w = idleWorld(1)
	w.ctx.combat.damage = function() return 0 end
	w.boss:Spawn(w.t)
	untilTrue(w, 20, function() return w.boss.fight.state == "Idle" end, "xuất hiện")
	local boss = bossOf(w)
	w.hit(boss.id, boss.hpMax * 0.3, 1)
	step(w)
	local before = boss.hp
	untilTrue(w, 27, function() return w.boss.fight.state ~= "Rage" end, "hết giờ")
	kit.near(boss.hp - before, boss.hpMax * 0.1, 1)
	eq(boss.immune, false)
	for _, m in w.mobs do
		assert(m.kind ~= "GocTreMa")
	end
end)

test("ngất hết thì boss hồi đầy và xóa đóng góp; còn đồng đội thì tỉnh lại sau 15 giây ở cổng sân", function()
	local w = idleWorld(1)
	w.boss:Spawn(w.t)
	untilTrue(w, 20, function() return w.boss.fight.state == "Idle" end, "xuất hiện")
	local boss = bossOf(w)
	w.hit(boss.id, 5000, 1)
	Fighter.damage(w.players[1].f, 1e9, w.t, { DownSeconds = 8 } :: any)
	step(w)
	eq(boss.hp, boss.hpMax)
	kit.near(boss.contrib.by[1], 0, 1)
	eq(w.count("BossEvent", "Reset"), 1)

	local w2 = idleWorld(2)
	w2.boss:Spawn(w2.t)
	untilTrue(w2, 20, function() return w2.boss.fight.state == "Idle" end, "xuất hiện")
	w2.ctx.combat.damage = function() return 0 end
	local f = w2.players[1].f
	Fighter.damage(f, 1e9, w2.t, { DownSeconds = 8 } :: any)
	kit.near(f.downUntil - w2.t, 15, 0.01)
	untilTrue(w2, 16, function() return f.downUntil == nil end, "tỉnh lại")
	eq(w2.count("BossEvent", "Reset"), 0)
end)

test("không ai trong sân 30 giây thì hồi đầy; thoát game giữa trận rồi quay lại vẫn giữ phần đã góp", function()
	local w = idleWorld(2)
	w.ctx.combat.damage = function() return 0 end
	w.boss:Spawn(w.t)
	untilTrue(w, 20, function() return w.boss.fight.state == "Idle" end, "xuất hiện")
	local boss = bossOf(w)
	w.hit(boss.id, boss.hpMax * 0.05, 1)
	local p = w.players[1]
	w.players[1] = nil
	w.boss:Leave(1)
	for _ = 1, 50 do
		step(w)
	end
	w.players[1] = p
	w.hit(boss.id, 1e9, 2)
	eq(w.boss.fight, nil)
	eq(p.session.profile.bossShards.MocTinh, 1)
	-- bỏ sân
	local w2 = idleWorld(1)
	w2.boss:Spawn(w2.t)
	untilTrue(w2, 20, function() return w2.boss.fight.state == "Idle" end, "xuất hiện")
	w2.hit(w2.boss.fight.id, 3000, 1)
	w2.players[1].x = 0
	w2.players[1].z = 0
	for _ = 1, 290 do
		step(w2)
	end
	eq(w2.count("BossEvent", "Reset"), 0)
	for _ = 1, 20 do
		step(w2)
	end
	eq(w2.count("BossEvent", "Reset"), 1)
	eq(w2.players[1].session.levelCap, nil)
end)

test("ép cấp 20 trong sân, ra ngoài hoặc boss chết thì trả lại; đang cưỡi thì vẫn cưỡi", function()
	local w = build(3, 1, 1, 40)
	local p = w.players[1]
	local strong = p.session.power
	p.attrs.Mounted = true
	w.uptime = 0
	w.boss:Spawn(w.t)
	step(w)
	eq(p.session.levelCap, 20)
	assert(p.session.power < strong * 0.5)
	eq(p.attrs.Mounted, true)
	w.hit(w.boss.fight.id, 1, 1)
	bossOf(w).immune = false
	w.hit(w.boss.fight.id, 1e9, 1)
	eq(p.session.levelCap, nil)
	eq(p.session.power, strong)
end)

test("thưởng: đủ 3% mới có, mỗi con một lần, danh hiệu lần đầu, dưới cấp 15 không có Ấn", function()
	local w = idleWorld(3)
	w.players[3].session.main.level = 14
	w.random = function() return 0 end
	w.ctx.random = function() return 0 end -- mọi lượt quay đều trúng
	w.boss:Spawn(w.t)
	untilTrue(w, 20, function() return w.boss.fight.state == "Idle" end, "xuất hiện")
	local boss = bossOf(w)
	w.hit(boss.id, boss.hpMax * 0.02, 2)
	w.hit(boss.id, boss.hpMax * 0.04, 3)
	w.hit(boss.id, 1e9, 1)
	local one, two, three = w.players[1].session.profile, w.players[2].session.profile, w.players[3].session.profile
	eq(one.items.NhuaThieng, 1)
	eq(one.items.SuongQuen, 1)
	eq(#one.seals, 1)
	eq(one.seals[1].tier, 3)
	eq(one.bossKills.MocTinh, 1)
	eq(one.titles.MocTinh, true)
	eq(next(two.items), nil)
	eq(two.bossShards.MocTinh, nil)
	eq(#three.seals, 0)
	eq(three.bossShards.MocTinh, 1)
	-- báo hạ lần nữa (lỗi gọi hai lần) không phát thêm
	w.boss:MobDown({ id = boss.id, winners = { 1 }, x = 0, y = 0, z = 0 })
	eq(one.items.NhuaThieng, 1)
	eq(w.bless:Bonus("BiaRung", w.t), 0.25)
	eq(#w.sent[#w.sent].payload.names, 2)
end)

test("tỉ lệ Ấn đúng 25 / 5 / 1%", function()
	local counts = { 0, 0, 0 }
	for i = 0, 9999 do
		local tier = BossService.rollSeal(i / 10000, Config.Boss.rewards.sealChance)
		if tier then
			counts[tier] += 1
		end
	end
	kit.near(counts[1], 2500, 1)
	kit.near(counts[2], 500, 1)
	kit.near(counts[3], 100, 1)
end)

test("boss bị xóa từ ngoài giữa trận: trả người về như thường, không lỗi", function()
	local w = idleWorld(2)
	w.boss:Spawn(w.t)
	step(w)
	w.mobs[w.boss.fight.id] = nil
	step(w)
	eq(w.boss.fight, nil)
	eq(w.players[1].session.levelCap, nil)
end)

kit.finish("boss")
