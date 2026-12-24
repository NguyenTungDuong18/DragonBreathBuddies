--!strict
-- Chạy: tools/lune run tests/run.luau
local Config = require("../src/shared/Config")
local FusionRules = require("../src/shared/FusionRules")
local RateLimiter = require("../src/server/Rules/RateLimiter")
local RewardRules = require("../src/server/Rules/RewardRules")
local GrowthRules = require("../src/shared/GrowthRules")
local ZoneRules = require("../src/shared/ZoneRules")
local MotionRules = require("../src/server/Rules/MotionRules")
local RingRules = require("../src/server/Rules/RingRules")

local LruCache = require("../src/shared/LruCache")
local SizeLadder = require("../src/shared/SizeLadder")
local EggRules = require("../src/server/Rules/EggRules")
local DragonRules = require("../src/server/Rules/DragonRules")
local kit = require("./kit")
local test, eq, near = kit.test, kit.eq, kit.near

print("RateLimiter")
test("tối đa 5 yêu cầu mỗi giây mỗi người", function()
	local l = RateLimiter.new(5)
	for i = 1, 5 do
		eq(l:Allow(1, i * 0.1), true)
	end
	for _ = 1, 100 do
		eq(l:Allow(1, 0.9), false)
	end
	eq(l:Allow(2, 0.9), true)
	eq(l:Allow(1, 1.1), true) -- lượt lúc 0.1 đã hết hạn
	eq(l:Allow(1, 1.15), false)
	l:Remove(1)
	eq(l:Allow(1, 1.15), true)
end)

print("RewardRules")
test("XP và vàng tăng theo cấp quái, nhân hệ số chênh cấp; rớt đồ theo tỉ lệ", function()
	eq(RewardRules.xp(20, 1, 1.05, 1), 20)
	eq(RewardRules.xp(20, 11, 1.05, 1), 33) -- 32.58
	eq(RewardRules.xp(20, 11, 1.05, 0.3), 10) -- 9.77
	eq(RewardRules.gold(3, 11, 0.1), 6)
	local drops = { { id = "a", chance = 0.5 }, { id = "b", chance = 1 } }
	eq(#(RewardRules.items(drops, function()
		return 0.7
	end) :: any), 1)
	eq(RewardRules.items(nil, math.random), nil)
end)

print("GrowthRules")
local growth = Config.Growth
test("cộng một lần nhiều XP bằng cộng nhiều lần; XP âm bị bỏ qua", function()
	local a, ax = GrowthRules.addXp(1, 0, 0, 5000, 1, growth)
	local b, bx, bo = 1, 0, 0
	for _ = 1, 500 do
		b, bx, bo = GrowthRules.addXp(b, bx, bo, 10, 1, growth)
	end
	eq(a, b)
	near(ax, bx)
	local c, cx = GrowthRules.addXp(3, 5, 0, -100, 1, growth)
	eq(c, 3)
	eq(cx, 5)
end)
test("chưa tiến hóa thì dừng ở cấp 20, dồn tối đa 2 cấp XP; tiến hóa xong nhận lại", function()
	local level, xp, over = GrowthRules.addXp(19, 0, 0, 1e9, 1, growth)
	eq(level, 20)
	eq(xp, 0)
	eq(over, 2 * GrowthRules.xpNeed(20, growth))
	eq(GrowthRules.canEvolve(19, 1, growth), false)
	local stage, newLevel, _, left = GrowthRules.evolve(level, xp, over, 1, growth)
	eq(stage, 2)
	eq(newLevel, 21)
	eq(left, 0)
	eq((GrowthRules.addXp(1, 0, 0, 1e12, 3, growth)), growth.MaxLevel)
	eq(GrowthRules.canEvolve(50, 3, growth), false)
end)
test("cưỡi được từ Thiếu niên, nhận cả số và tên cũ", function()
	for stage, can in { [1] = false, [2] = true, [3] = true, Baby = false, Youth = true, Adult = true } :: any do
		eq(GrowthRules.canRide(stage), can)
	end
end)

print("StatRules")
local StatRules = require("../src/shared/StatRules")
test("3 điểm mỗi cấp, trần 100, tự cộng chia đều và hết điểm; cộng quá thì bị từ chối", function()
	local s = Config.Stats
	eq(StatRules.available(11, StatRules.empty(), s), 30)
	local auto = StatRules.auto(StatRules.empty(), 11, s)
	eq(StatRules.spent(auto), 30)
	assert(math.abs(auto.hp - auto.mana) <= 1)
	eq(StatRules.canAdd(StatRules.empty(), { hp = 30 }, 11, s), true)
	for _, bad in { { hp = 31 }, { hp = -1, atk = 2 }, { atk = 1.5 }, { mana = 0 / 0 }, { hp = 0 } } do
		eq(StatRules.canAdd(StatRules.empty(), bad, 11, s), false)
	end
	eq(StatRules.canAdd({ hp = 99, atk = 0, skill = 0, mana = 0 }, { hp = 2 }, 50, s), false)
end)
test("pha loãng: 40% đầu trọn, tới 80% còn nửa, sau đó một phần tư", function()
	near(StatRules.dilute(0.3, Config.Stats), 0.3)
	near(StatRules.dilute(0.6, Config.Stats), 0.5)
	near(StatRules.dilute(1.2, Config.Stats), 0.7)
end)

print("CombatRules")
local CombatRules = require("../src/shared/CombatRules")
test("hình trúng đòn: nón, vạch, tròn, vòng có khe; mép tính cả bán kính mục tiêu", function()
	eq(CombatRules.coneHit(0, 0, 0, -1, 26, 18, 0, -27, 2), true)
	eq(CombatRules.coneHit(0, 0, 0, -1, 26, 18, 0, -29, 2), false)
	eq(CombatRules.coneHit(0, 0, 0, -1, 26, 18, 0, 10, 2), false)
	eq(CombatRules.lineHit(0, 0, 0, -1, 14, 4, 3.9, -10, 2), true)
	eq(CombatRules.lineHit(0, 0, 0, -1, 14, 4, 4.1, -10, 2), false)
	eq(CombatRules.circleHit(0, 0, 4, 5.9, 0, 2), true)
	local gaps = { { angle = 60, width = 45 } }
	local function ring(degrees: number, distance: number): boolean
		local x, z = CombatRules.dirOfYaw(math.rad(-degrees)) -- góc dương quay sang phải
		return CombatRules.ringHit(0, 0, 0, 10, 3, gaps, x * distance, z * distance, 1)
	end
	eq(ring(0, 9), true)
	eq(ring(60, 9), false)
	eq(ring(-60, 9), true)
	eq(ring(0, 5), false)
	eq(ring(0, 12), false)
end)
test("ngắm: số hỏng, quá xa, trùng gốc đều bị loại", function()
	for _, bad in { { 0 / 0, 0, 0 }, { math.huge, 0, 0 }, { 0, 0, -401 }, { 0, 0, 0 } } do
		eq(CombatRules.aimDirection(0, 0, 0, bad[1], bad[2], bad[3], 400), nil)
	end
	local _, _, z = CombatRules.aimDirection(0, 0, 0, 0, 0, -9, 400)
	near(z :: number, -1)
end)

print("ZoneRules")
local zones = { { id = "A", price = 800, minX = -100, maxX = 100, minZ = -300, maxZ = -200 } }
local function no(_: string): boolean
	return false
end
local function yes(_: string): boolean
	return true
end
test("vùng khóa chặn người chưa mở, cho qua người đã mở", function()
	assert(ZoneRules.lockedAt(0, -250, zones, no, 0))
	eq(ZoneRules.lockedAt(0, -250, zones, yes, 0), nil)
	eq(ZoneRules.lockedAt(0, -190, zones, no, 0), nil)
	assert(ZoneRules.lockedAt(0, -190, zones, no, 15))
	eq(ZoneRules.lockedAt(0, -205, zones, no, -10), nil) -- mép vùng, server có nới
end)
test("bay hết tốc lực vào tường mây từ mọi hướng cũng không lọt vào", function()
	for degrees = 0, 350, 10 do
		local a = math.rad(degrees)
		local x, z = math.cos(a) * 250, -250 + math.sin(a) * 250
		for _ = 1, 60 * 20 do
			local dx, dz = 0 - x, -250 - z
			local d = math.max(1e-6, math.sqrt(dx * dx + dz * dz))
			local vx, vz = ZoneRules.steer(x, z, dx / d * 45, dz / d * 45, zones, no, 1000)
			x += vx / 60
			z += vz / 60
			eq(ZoneRules.lockedAt(x, z, zones, no, 0), nil)
		end
	end
end)
test("lỡ ở trong vùng khóa thì được đẩy ra; đã mở thì bay tự do", function()
	local x, z = 90, -250
	for _ = 1, 60 * 5 do
		local vx, vz = ZoneRules.steer(x, z, -45, 0, zones, no, 1000)
		x += vx / 60
		z += vz / 60
	end
	eq(ZoneRules.lockedAt(x, z, zones, no, 0), nil)
	local vx = ZoneRules.steer(0, -250, 45, 0, zones, yes, 1000)
	eq(vx, 45)
end)
test("mép thế giới giữ người chơi bên trong", function()
	local x = 0
	for _ = 1, 60 * 30 do
		local vx = ZoneRules.steer(x, 0, 45, 0, {}, no, 420)
		x += vx / 60
	end
	assert(x < 421 and x > 400, tostring(x))
end)

test("điểm đưa ra khỏi vùng khóa luôn nằm ngoài vùng khóa", function()
	for _, x in { -99, -40, 0, 70 } do
		local ex, ez = ZoneRules.exitPoint(x, -260, zones, no)
		eq(ZoneRules.lockedAt(ex, ez, zones, no, 5), nil)
	end
end)

print("MotionRules")
local function motion(): MotionRules.MotionRules
	return MotionRules.new(Config.Motion, Config.World)
end
local function fly(m: MotionRules.MotionRules, speed: number, seconds: number, mounted: boolean, step: number?): string
	local dt = step or 0.1
	for i = 1, math.floor(seconds / dt) do
		local verdict = m:Check(1, { x = -200 + speed * i * dt, y = 50, z = 0 }, mounted, i * dt)
		if verdict ~= "ok" then
			return verdict
		end
	end
	return "ok"
end
test("bay 51 stud/giây (45 ngang + 24 lên) hợp lệ, 120 thì không", function()
	eq(fly(motion(), 51, 7, true), "ok")
	eq(fly(motion(), 120, 3, true), "speed")
end)
test("đi bộ 16 hợp lệ, chạy 60 khi không cưỡi thì không", function()
	eq(fly(motion(), 16, 10, false), "ok")
	eq(fly(motion(), 60, 5, false), "speed")
end)
test("mạng giật từng đợt nửa giây không bị phạt", function()
	eq(fly(motion(), 45, 9, true, 0.5), "ok")
	local m = motion()
	for i = 1, 80 do
		local seen = math.floor(i * 0.1 / 0.5) * 0.5 -- vị trí chỉ cập nhật mỗi 0.5 giây
		eq((m:Check(1, { x = -200 + 45 * seen, y = 20, z = 0 }, true, i * 0.1)), "ok")
	end
end)
test("nắn về điểm cũ trong 1 giây, không phạt tiếp sau khi nắn", function()
	local m = motion()
	for i = 1, 12 do
		m:Check(1, { x = 0, y = 5, z = 0 }, false, i * 0.1)
	end
	local verdict, back = m:Check(1, { x = 300, y = 5, z = 0 }, false, 1.3)
	eq(verdict, "speed")
	assert(back)
	eq(back.x, 0)
	eq((m:Check(1, { x = 0, y = 5, z = 0 }, false, 1.4)), "ok")
end)
test("vừa xuống rồng còn đà thì chưa bị phạt; rơi nhanh không bị phạt", function()
	local m = motion()
	m:Check(1, { x = 0, y = 100, z = 0 }, true, 0)
	for i = 1, 20 do
		eq((m:Check(1, { x = 4.5 * i, y = 100 - i * 9, z = 0 }, false, i * 0.1)), "ok")
	end
end)
test("trần 250 và mép thế giới có nới, vượt thì đưa về trong giới hạn", function()
	local m = motion()
	eq((m:Check(1, { x = 0, y = 260, z = 0 }, true, 0)), "ok")
	local v, back = m:Check(1, { x = 0, y = 270, z = 0 }, true, 0.1)
	eq(v, "height")
	assert(back and back.y <= 250)
	local v2, back2 = m:Check(1, { x = 0, y = 20, z = 500 }, true, 0.2)
	eq(v2, "border")
	assert(back2 and back2.z <= 420)
end)

print("RingRules")
local course = { { x = 0, y = 0, z = 0 }, { x = 50, y = 0, z = 0 }, { x = 100, y = 0, z = 0 } }
local function race(r: RingRules.RingRules, from: number, at: number): string
	local result = "none"
	for i = 0, 30 do
		local outcome = r:Move(1, { x = from + i * 5, y = 0, z = 3 }, at + i * 0.1)
		if outcome ~= "none" then
			result = outcome
		end
	end
	return result
end
test("qua đủ vòng theo thứ tự thì có thưởng, bay lại ngay thì không", function()
	local r = RingRules.new(Config.Rings, course)
	eq(race(r, -20, 0), "finished")
	r:Cancel(1)
	eq(race(r, -20, 10), "finishedNoReward")
	r:Cancel(1)
	eq(race(r, -20, 60), "finished")
end)
test("bay nhanh giữa hai nhịp vẫn tính, bay lệch thì không", function()
	local r = RingRules.new(Config.Rings, course)
	r:Move(1, { x = -30, y = 0, z = 0 }, 0)
	eq(r:Move(1, { x = 30, y = 0, z = 0 }, 0.5), "passed")
	eq(r:Move(1, { x = 50, y = 20, z = 0 }, 1), "none")
	eq(r:NextOf(1), 2)
end)
test("quá giờ thì làm lại từ đầu", function()
	local r = RingRules.new(Config.Rings, course)
	r:Move(1, { x = 0, y = 0, z = 0 }, 0)
	eq(r:NextOf(1), 2)
	eq(r:Move(1, { x = 20, y = 0, z = 0 }, Config.Rings.TimeLimit + 5), "timeout")
	eq(r:NextOf(1), 1)
end)

print("EggRules")
test("200.000 lần quay (không bảo hiểm) đúng tỉ lệ 60 / 25 / 11 / 3.5 / 0.5", function()
	local rng = Random and Random.new(7)
	local count: { [string]: number } = {}
	local n = 200000
	for _ = 1, n do
		local rarity = EggRules.roll(if rng then rng:NextNumber() else math.random(), 0, 40, Config.Rarity)
		count[rarity] = (count[rarity] or 0) + 1
	end
	for name, rarity in Config.Rarity do
		local p = rarity.weight / 100
		local sigma = math.sqrt(p * (1 - p) / n)
		near((count[name] or 0) / n, p, sigma * 5)
	end
end)
test("tổng tỉ lệ đúng 100, roll sát mép không lỗi", function()
	local total = 0
	for _, rarity in Config.Rarity do
		total += rarity.weight
	end
	near(total, 100)
	eq((EggRules.roll(0, 0, 40, Config.Rarity)), "Common")
	eq((EggRules.roll(0.5999, 0, 40, Config.Rarity)), "Common")
	eq((EggRules.roll(0.6001, 0, 40, Config.Rarity)), "Rare")
	eq((EggRules.roll(0.999999, 0, 40, Config.Rarity)), "Mythic")
end)
test("39 quả xui liên tiếp thì quả thứ 40 chắc chắn Huyền thoại trở lên, rồi đếm lại từ đầu", function()
	local pity = 0
	for i = 1, 39 do
		local rarity
		rarity, pity = EggRules.roll(0, pity, 40, Config.Rarity)
		eq(rarity, "Common")
		eq(pity, i)
	end
	local rarity
	rarity, pity = EggRules.roll(0, pity, 40, Config.Rarity)
	eq(rarity, "Legendary")
	eq(pity, 0)
	eq((EggRules.roll(0.99, 39, 40, Config.Rarity)), "Mythic")
end)
test("ra Huyền thoại sớm thì bảo hiểm đếm lại; trung bình khoảng 20 quả", function()
	local _, pity = EggRules.roll(0.97, 12, 40, Config.Rarity)
	eq(pity, 0)
	local eggs, hits, longest, current = 0, 0, 0, 0
	pity = 0
	while hits < 5000 do
		local rarity
		rarity, pity = EggRules.roll(math.random(), pity, 40, Config.Rarity)
		eggs += 1
		current += 1
		if rarity == "Legendary" or rarity == "Mythic" then
			hits += 1
			longest = math.max(longest, current)
			current = 0
		end
	end
	assert(longest <= 40, `chờ tới {longest} quả`)
	assert(eggs / hits > 18 and eggs / hits < 22, `trung bình {eggs / hits}`)
end)

print("DragonRules")
local function dragon(id: string, species: string, level: number, trained: boolean?): any
	return { id = id, species = species, level = level, xp = 5, nameKey = "", locked = false, zone = 1, trained = trained == true }
end
test("rồng chưa từng làm rồng chính bắt đầu bằng nửa cấp con cũ", function()
	local new = dragon("b", "IceRare", 1)
	DragonRules.promote(new, dragon("a", "FireCommon", 25, true), 50)
	eq(new.level, 12)
	eq(new.xp, 0)
	eq(new.trained, true)
end)
test("đổi qua đổi lại không được lên cấp miễn phí", function()
	local a, b = dragon("a", "FireCommon", 30, true), dragon("b", "IceRare", 1)
	DragonRules.promote(b, a, 50)
	eq(b.level, 15)
	a.level = 50
	DragonRules.promote(b, a, 50)
	eq(b.level, 15)
	DragonRules.promote(a, b, 50)
	eq(a.level, 50)
	local c = dragon("c", "IceRare", 1)
	DragonRules.promote(c, dragon("d", "FireCommon", 1, true), 50)
	eq(c.level, 1)
	eq(c.xp, 5)
	local d = dragon("d", "IceRare", 1)
	DragonRules.promote(d, dragon("a", "FireCommon", 50, true), 20) -- chưa tiến hóa thì không vượt cấp trần
	eq(d.level, 20)
end)
test("chỉ thả được rồng trùng, không khóa, không phải rồng chính", function()
	local list = { dragon("a", "FireCommon", 5), dragon("b", "FireCommon", 1), dragon("c", "IceRare", 1), dragon("d", "IceRare", 1) }
	list[4].locked = true
	local function why(id: string): string
		local ok, reason = DragonRules.canRelease(list, id, "a")
		return if ok then "ok" else reason :: string
	end
	eq(why("a"), "main")
	eq(why("b"), "ok")
	eq(why("c"), "ok")
	eq(why("d"), "locked")
	eq(why("zzz"), "missing")
	table.remove(list, 4)
	eq(why("c"), "last")
end)
test("XP khi thả tăng theo độ hiếm và vùng", function()
	eq(DragonRules.releaseXp(40, 1, 5), 40)
	eq(DragonRules.releaseXp(40, 2, 5), 200)
end)

-- Lỗi 24/12: chơi càng lâu càng lag. Mỗi cỡ mới của MeshPart là một bản mesh mới, nên số cỡ phải có hạn.
test("SizeLadder: đổi cỡ mượt vẫn chỉ ra vài nấc", function()
	local seen, n = {}, 0
	for i = 1, 20000 do
		local size = SizeLadder.snap(0.9 + 0.12 * math.sin(i * 0.37))
		if not seen[size] then
			seen[size] = true
			n += 1
		end
	end
	assert(n <= 9, n)
	near(SizeLadder.snap(1), 1, 1e-9)
	for _, x in { 0.05, 0.4, 1.7, 9 } do
		near(SizeLadder.snap(x) / x, 1, 0.021)
	end
end)
-- Lỗi 24/12: xem hết Sổ Tay thì mesh của mọi loài nằm lại trong bộ nhớ mãi.
test("LruCache: đầy thì bỏ món lâu không dùng nhất", function()
	local cache = LruCache.new(3)
	for _, key in { "a", "b", "c" } do
		cache:Put(key, key)
	end
	eq(cache:Get("a"), "a")
	cache:Put("d", "d")
	eq(cache:Get("b"), nil)
	eq(cache:Get("a"), "a")
	for i = 1, 100 do
		cache:Put("loai" .. i, i)
	end
	eq(cache:Count(), 3)
end)

require("./profile")

kit.finish("luật thuần")
