-- Mô phỏng cân bằng chiến đấu (dưới 1 phút). In bảng và kiểm các mục tiêu của mục 5, 7, 14.1 trong tài liệu V2.
-- Chạy: tools/lune run tests/balance.luau
local kit = require("./kit")
local Config = require("../src/shared/Config")
local GrowthRules = require("../src/shared/GrowthRules")
local StatRules = require("../src/shared/StatRules")
local CombatRules = require("../src/shared/CombatRules")
local test = kit.test

local ELEMENTS = Config.Elements
local RARITIES = { "Common", "Rare", "Epic", "Legendary", "Mythic" }
local STYLES = { "even", "attack", "defense" }
local STATS, STAT_RULES, SKILLS = Config.Growth, Config.Stats, Config.Skills
local BREATH = Config.Breath
local OVERHEAD = 3.5 -- giây đi tìm con kế tiếp giữa hai lần hạ quái
local UPTIME = 0.8 -- phần thời gian đánh trúng boss thật sự (còn lại là né, đi)
local CROWD = 0.2 -- đông người thì mỗi người đánh kém hơn: rễ trói, cứu nhau, chen chỗ, sát thương thừa lên gốc
local PHASE_FIXED = 8 -- giây mỗi pha Rừng Nổi Giận không phụ thuộc số người: gốc mọc, đi tới, né vòng gai

-- Hai chiêu mỗi hệ, theo hợp đồng mục 7
local SKILL_OF = {
	Fire = { "FireBall", "FireCoil" },
	Wind = { "WindBlade", "WindVortex" },
	Ice = { "IceLance", "IceGarden" },
	Storm = { "StormChain", "StormStep" },
}
-- Một cụm 3 con đứng gần nhau: mỗi loại chiêu trúng tối đa chừng này con
local PACK_HITS = { Ball = 3, Beam = 2, Vortex = 3, Burst = 3, Chain = 3, Step = 3 }

type Dragon = {
	element: string,
	level: number,
	stage: number,
	breath: number, -- sức phun hơi
	skill: number, -- sức chiêu
	hp: number,
}

local function allocate(style: string, level: number): StatRules.Stats
	local points = STAT_RULES.PerLevel * (level - 1)
	if style == "attack" then
		local atk = math.min(STAT_RULES.Max, points // 2)
		return { hp = 0, atk = atk, skill = math.min(STAT_RULES.Max, points - atk), mana = 0 }
	elseif style == "defense" then
		local hp = math.min(STAT_RULES.Max, points // 2)
		return { hp = hp, atk = 0, skill = 0, mana = math.min(STAT_RULES.Max, points - hp) }
	end
	return StatRules.auto(StatRules.empty(), level, STAT_RULES)
end

local function dragon(element: string, rarity: string, level: number, stage: number, style: string): Dragon
	local stats = allocate(style, level)
	local base = Config.Rarity[rarity].power
	return {
		element = element,
		level = level,
		stage = stage,
		breath = StatRules.power(base, level, "atk", stats, 0, STAT_RULES),
		skill = StatRules.power(base, level, "skill", stats, 0, STAT_RULES),
		hp = StatRules.hpMax(level, stats, 0, STAT_RULES),
	}
end

-- Sát thương một lần tung chiêu lên một mục tiêu (cả đốt)
local function castDamage(d: Dragon, skill: any): number
	local hits = skill.count or skill.ticks or 1
	local burn = if skill.burnCoef then skill.burnCoef * skill.burnTime else 0
	return d.skill * (skill.coef * hits + burn)
end

-- Đánh từ lúc bắt đầu tới khi hết `seconds`, hoặc chết hết. Trả về thời gian hạ và sát thương đã gây.
-- targets: máu từng con; mỗi nhịp phun trúng tối đa breathHits con, chiêu trúng theo PACK_HITS.
local function fight(d: Dragon, hps: { number }, seconds: number, breathHits: number, breathOnly: boolean?): (number, number)
	local alive = table.clone(hps)
	local elementInfo = BREATH.Element[d.element]
	local mana, cooldown, dealt, t = Config.Stats.BaseMana, { 0, 0 }, 0, 0
	local DT = 0.05
	local ticks, started = 0, 0 -- lượt phun hiện tại
	local burning: { [number]: number } = {}
	local function hit(i: number, amount: number)
		local take = math.min(alive[i], amount)
		alive[i] -= take
		dealt += take
	end
	local function living(): { number }
		local list = {}
		for i, hp in alive do
			if hp > 0 then
				table.insert(list, i)
			end
		end
		return list
	end
	while t < seconds and #living() > 0 do
		mana = math.min(Config.Stats.BaseMana, mana + Config.Combat.ManaRegen * DT)
		for slot = 1, if breathOnly then 0 elseif d.stage >= 2 then 2 else 1 do
			local skill = SKILLS[SKILL_OF[d.element][slot]]
			if t >= cooldown[slot] and mana >= skill.mana then
				mana -= skill.mana
				cooldown[slot] = t + skill.cooldown
				local list = living()
				for n = 1, math.min(#list, skill.maxTargets, PACK_HITS[skill.kind]) do
					hit(list[n], castDamage(d, skill))
				end
			end
		end
		if ticks > 0 and t >= started + BREATH.Burst then
			started, ticks = CombatRules.breathReadyAt(started, t, ticks, BREATH), 0
		elseif t >= started + ticks * BREATH.Tick then
			ticks += 1
			local list = living()
			local per = d.breath * elementInfo.mult * BREATH.Tick * BREATH.TickBoost
			for n = 1, math.min(#list, breathHits) do
				hit(list[n], per)
				burning[list[n]] = t + (elementInfo.burnTime or 0)
			end
			if elementInfo.arc and #list > breathHits then -- Sét: lan thêm một con ngoài nón
				hit(list[breathHits + 1], per * elementInfo.arc)
			end
		end
		for i, untilAt in burning do -- vết đốt cháy cả lúc nghỉ hơi
			if t < untilAt then
				hit(i, d.breath * elementInfo.burnCoef * DT)
			end
		end
		t += DT
	end
	return t, dealt
end

-- Sát thương mỗi giây lên 1 con (đứng yên) và lên cụm 3 con, đo 60 giây; giảm sát thương nhận vào nhờ làm chậm
local function efficiency(element: string, level: number, stage: number): (number, number, number)
	local d = dragon(element, "Common", level, stage, "even")
	local _, single = fight(d, { 1e9 }, 60, 1)
	local _, pack = fight(d, { 1e9, 1e9, 1e9 }, 60, 2)
	local slow = 0
	local info = BREATH.Element[element]
	if info.slowPct then
		slow = info.slowPct / 100 * 0.5 -- phun hơi làm chậm gần như liên tục
	end
	for slot = 1, if stage >= 2 then 2 else 1 do
		local skill = SKILLS[SKILL_OF[element][slot]]
		local covered = math.min(1, ((skill.slowTime or 0) + (skill.freezeTime or 0)) / skill.cooldown)
		slow += (skill.slowPct or 0) / 100 * covered * 0.5
	end
	return single / 60, pack / 60, ((single + pack) / 120) * (1 + 0.5 * math.min(slow, 0.5))
end

-- Thời gian hạ một con quái đúng cấp, chỉ phun hơi (chiêu chỉ làm nhanh hơn một chút)
local function killTime(d: Dragon, kind: string): number
	local hp = CombatRules.atLevel(Config.Mobs[kind].hp, d.level, STAT_RULES.LevelGrowth)
	return (fight(d, { hp }, 120, 1, true))
end

local function kindAt(level: number): string
	return if level <= 7 then "MangTinh" elseif level <= 14 then "CuMoc" else "TreGay"
end

-- Phút tính tới khi lên tới cấp `target`, cày quái đúng cấp
local function minutesTo(element: string, style: string, target: number): number
	local seconds = 0
	for level = 1, target - 1 do
		local d = dragon(element, "Common", level, if level >= 20 then 2 else 1, style)
		local kind = kindAt(level)
		local perKill = CombatRules.atLevel(Config.Mobs[kind].xp, level, STAT_RULES.LevelGrowth)
		local kills = GrowthRules.xpNeed(level, STATS) / perKill
		seconds += kills * (killTime(d, kind) + OVERHEAD)
	end
	return seconds / 60
end

-- Hạ Mộc Tinh. dps lấy từ đo 60 giây lên một mục tiêu; mỗi pha Rừng Nổi Giận phải phá 4 gốc rồi boss choáng.
local function bossMinutes(element: string, rarity: string, players: number): number
	local d = dragon(element, rarity, Config.Boss.arena.levelCap, 2, "even")
	local _, damage = fight(d, { 1e9 }, 60, 1)
	local dps = damage / 60 * UPTIME
	local boss, rage = Config.Mobs.MocTinh.hp, Config.Boss.MocTinh.rage
	local group = players * dps / (1 + CROWD * (players - 1))
	local seconds, hp = 0, boss
	local phases = #Config.Boss.MocTinh.phases
	for phase = 0, phases do
		local floor = if phase < phases then boss * Config.Boss.MocTinh.phases[phase + 1] else 0
		seconds += (hp - floor) / group
		hp = floor
		if phase < phases then
			seconds += PHASE_FIXED + rage.stumps * rage.stumpHp / group -- phá đủ các gốc
			hp -= group * rage.stunSeconds * rage.stunBonus -- choáng: nhận thêm 50% trong 6 giây
			seconds += rage.stunSeconds
			hp = math.max(hp, 0)
		end
	end
	return seconds / 60
end

print("== Thời gian hạ quái đúng cấp (giây) ==")
print(string.format("%-8s %-9s %-7s %-7s %-7s", "Hệ", "Kiểu", "Cấp 1", "Cấp 10", "Cấp 20"))
local kills: { { element: string, style: string, level: number, seconds: number } } = {}
for _, element in ELEMENTS do
	for _, style in STYLES do
		local row = {}
		for _, level in { 1, 10, 20 } do
			local seconds = killTime(dragon(element, "Common", level, if level >= 20 then 2 else 1, style), kindAt(level))
			table.insert(kills, { element = element, style = style, level = level, seconds = seconds })
			table.insert(row, string.format("%-7.1f", seconds))
		end
		print(string.format("%-8s %-9s %s", element, style, table.concat(row, " ")))
	end
end

print("\n== Thời gian tới cấp (phút), bảng mục tiêu 3,0 / 10,6 / 60 ==")
local goals = { [5] = 3.0, [10] = 10.6, [20] = 60 }
local levelRows: { { element: string, style: string, target: number, minutes: number } } = {}
for _, element in ELEMENTS do
	for _, style in STYLES do
		local row = {}
		for _, target in { 5, 10, 20 } do
			local minutes = minutesTo(element, style, target)
			table.insert(levelRows, { element = element, style = style, target = target, minutes = minutes })
			table.insert(row, string.format("%-8.1f", minutes))
		end
		print(string.format("%-8s %-9s %s", element, style, table.concat(row, " ")))
	end
end

print("\n== Hiệu quả tổng 4 hệ (sát thương/giây, trung bình 1 con và cụm 3 con, cộng làm chậm) ==")
local spreads: { [number]: number } = {}
for _, setup in { { 5, 1 }, { 20, 2 } } do
	local values = {}
	local line = string.format("cấp %-3d", setup[1])
	for _, element in ELEMENTS do
		local single, pack, total = efficiency(element, setup[1], setup[2])
		table.insert(values, total)
		line ..= string.format("  %s đơn %.1f cụm %.1f tổng %.1f |", element, single, pack, total)
	end
	local low, high = math.min(table.unpack(values)), math.max(table.unpack(values))
	spreads[setup[1]] = (high - low) / high
	print(line .. string.format(" chênh %.1f%%", spreads[setup[1]] * 100))
end

print("\n== Một người cấp 20 hạ Mộc Tinh theo độ hiếm (phút), mục tiêu 10,0 / 9,1 / 8,2 / 7,4 / 6,7 ==")
local bossRows = {}
for _, rarity in RARITIES do
	local line = rarity
	bossRows[rarity] = {}
	for _, element in ELEMENTS do
		bossRows[rarity][element] = bossMinutes(element, rarity, 1)
		line ..= string.format("  %s %.1f", element, bossRows[rarity][element])
	end
	print(line)
end
print(string.format("5 người cấp 20 đồ Thường: %.1f phút | 3 người: %.1f | 16 người: %.1f",
	bossMinutes("Fire", "Common", 5), bossMinutes("Fire", "Common", 3), bossMinutes("Fire", "Common", 16)))

print("\nKiểm mục tiêu")
test("quái thường đúng cấp chết sau 3-6 giây (mọi hệ, mọi kiểu cộng điểm)", function()
	for _, k in kills do
		assert(k.seconds >= 3 and k.seconds <= 6, `{k.element} {k.style} cấp {k.level}: {k.seconds}`)
	end
end)
test("tinh anh đúng cấp chết sau 20-30 giây", function()
	for _, element in ELEMENTS do
		for _, style in STYLES do
			local d = dragon(element, "Common", 18, 1, style)
			local seconds = killTime(d, "TreTramDot")
			assert(seconds >= 20 and seconds <= 30, `{element} {style}: {seconds}`)
		end
	end
end)
test("lên cấp 5, 10, 20 đúng bảng, sai số 10%", function()
	for _, r in levelRows do
		local goal = goals[r.target]
		assert(math.abs(r.minutes / goal - 1) <= 0.1, `{r.element} {r.style} cấp {r.target}: {r.minutes} so với {goal}`)
	end
end)
test("cấp sau luôn lâu hơn cấp trước", function()
	for level = 1, STATS.MaxLevel - 1 do
		assert(GrowthRules.minutes(level + 1, STATS) > GrowthRules.minutes(level, STATS), `cấp {level}`)
	end
end)
test("đường cong cấp đúng bảng mục 5 (sai số 1%)", function()
	local anchors = { [20] = 60, [30] = 198, [40] = 510, [50] = 1200 }
	for level, minutes in anchors do
		local total = 0
		for l = 1, level - 1 do
			total += GrowthRules.minutes(l, STATS)
		end
		assert(math.abs(total / minutes - 1) <= 0.01, `cấp {level}: {total}`)
	end
end)
test("4 hệ chênh nhau không quá 15% về hiệu quả tổng", function()
	for level, spread in spreads do
		assert(spread <= 0.15, `cấp {level}: chênh {spread}`)
	end
end)
test("Mộc Tinh một người cấp 20 đồ Thường khoảng 10 phút, sai số 15%", function()
	for _, element in ELEMENTS do
		local minutes = bossRows.Common[element]
		assert(math.abs(minutes / 10 - 1) <= 0.15, `{element}: {minutes}`)
	end
end)
test("rồng Thần thoại hạ Mộc Tinh trong 6-7,5 phút", function()
	for _, element in ELEMENTS do
		local minutes = bossRows.Mythic[element]
		assert(minutes >= 6 and minutes <= 7.5, `{element}: {minutes}`)
	end
end)
test("5 người hạ Mộc Tinh khoảng 4 phút, sai số 15%", function()
	for _, element in ELEMENTS do
		local minutes = bossMinutes(element, "Common", 5)
		assert(math.abs(minutes / 4 - 1) <= 0.15, `{element}: {minutes}`)
	end
end)
test("độ hiếm xếp đúng thứ tự: mạnh hơn thì nhanh hơn", function()
	for _, element in ELEMENTS do
		for i = 2, #RARITIES do
			assert(bossRows[RARITIES[i]][element] < bossRows[RARITIES[i - 1]][element])
		end
	end
end)

-- ===== Né bằng chân: thấy vệt đỏ, 0,3 giây sau mới chạy, chạy thẳng một hướng. Phải thoát được ở mọi chỗ đứng.
local MobBrain = require("../src/server/Rules/MobBrain")
local BambooLayout = require("../src/shared/BambooLayout")
local REACT, WALK, RIDE, BODY = 0.3, 16, Config.Ride.GroundSpeed, 1.5
local BOSS = Config.Boss.MocTinh

-- Có hướng nào thoát không: người ở (x, z), còn `seconds` giây; quái ở gốc tọa độ, không chạy xuyên qua thân (bán kính body)
local function canRun(x: number, z: number, seconds: number, speed: number, body: number, hit: (number, number) -> boolean): boolean
	local far = speed * math.max(0, seconds - REACT)
	for degrees = 0, 355, 5 do
		local dx, dz = math.sin(math.rad(degrees)), math.cos(math.rad(degrees))
		local along = math.clamp(-(x * dx + z * dz), 0, far) -- chỗ trên đường chạy gần tâm quái nhất
		local free = (x + dx * along) ^ 2 + (z + dz * along) ^ 2 >= body * body - 1e-3
		if free and not hit(x + dx * far, z + dz * far) then
			return true
		end
	end
	return false
end
local function mobEscape(def: any, attack: any, speed: number, low: number, high: number): string?
	for d = low, high, 0.25 do
		local ok = canRun(0, -d, attack.windup, speed, math.min(def.radius, d), function(px, pz)
			if attack.shape == "Circle" then
				return CombatRules.circleHit(0, if attack.onSelf then 0 else -d, attack.radius, px, pz, BODY)
			elseif attack.shape == "Cone" then
				return CombatRules.coneHit(0, 0, 0, -1, attack.range, attack.angle / 2, px, pz, BODY)
			end
			return CombatRules.lineHit(0, 0, 0, -1, attack.range, attack.width, px, pz, BODY)
		end)
		if not ok then
			return `đứng cách {d} stud, chạy {speed}`
		end
	end
	return nil
end
test("đòn của mọi quái thường, tinh anh, và đòn bắn trả: đi bộ ra kịp ở mọi khoảng cách, cưỡi cũng vậy", function()
	for kind, def in Config.Mobs do
		if def.attack then
			for _, speed in { WALK, RIDE } do
				local bad = mobEscape(def, def.attack, speed, def.radius + BODY, def.attack.range)
					or mobEscape(def, MobBrain.RANGED, speed, def.radius + BODY, MobBrain.RANGED.range)
				assert(not bad, `{kind}: {bad}`)
			end
		end
	end
end)
test("Quật Cành (cả lúc nổi giận): đi bộ ra kịp dù boss dừng ở đâu", function()
	for _, factor in { 1, BOSS.swing.fastFactor } do
		local attack = { windup = BOSS.swing.windup * factor, shape = "Cone", range = BOSS.swing.range, angle = BOSS.swing.angle }
		local bad = mobEscape(Config.Mobs.MocTinh, attack, WALK, Config.Mobs.MocTinh.radius + BODY, BOSS.swing.range)
		assert(not bad, `x{factor}: {bad}`)
	end
end)
test("Rễ Trói: chạy thoát cả cụm rễ quanh mình và rễ đuổi", function()
	local r = BOSS.roots
	for _, count in { r.count, r.countRage } do
		for spin = 0, 6.2, 0.2 do
			local ok = canRun(0, 0, r.windup, WALK, 0, function(px, pz)
				for k = 1, count do
					local angle, spread = spin + k * 2.4, if k == 1 then 0 else r.spread
					if CombatRules.circleHit(math.cos(angle) * spread, math.sin(angle) * spread, r.radius, px, pz, BODY) then
						return true
					end
				end
				return false
			end)
			assert(ok, `{count} rễ, xoay {spin}`)
		end
	end
	assert(canRun(0, 0, r.chaseWindup, WALK, 0, function(px, pz)
		return CombatRules.circleHit(0, 0, r.radius, px, pz, BODY)
	end), "rễ đuổi")
end)
test("Vòng gai: đứng xa khe nhất cũng đi bộ vòng tới khe kịp, ở mọi bán kính trong sân", function()
	local ring = BOSS.rage.ring
	local gaps = {}
	for k = 1, ring.gaps do
		table.insert(gaps, { angle = (k - 1) * 360 / ring.gaps, width = ring.gapWidth })
	end
	for radius = Config.Mobs.MocTinh.radius + BODY, BambooLayout.Arena.radius do
		local angle = 180 / ring.gaps -- chính giữa hai khe
		for t = 0, (radius + ring.width + 3) / ring.speed, 0.05 do
			if t > REACT then
				angle = math.max(0, angle - math.deg(WALK * 0.05 / radius))
			end
			local a = math.rad(angle)
			-- ringHit đo góc từ hướng nhìn (yaw 0 là -Z)
			assert(not CombatRules.ringHit(0, 0, 0, t * ring.speed, ring.width, gaps, math.sin(a) * radius, -math.cos(a) * radius, BODY), `bán kính {radius}, giây {t}`)
		end
	end
end)

kit.finish("balance")
