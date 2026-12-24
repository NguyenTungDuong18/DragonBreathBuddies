--!strict
-- Chạy: tools/lune run tests/run.luau
local Config = require("../src/shared/Config")
local FusionRules = require("../src/shared/FusionRules")
local BreathSync = require("../src/shared/BreathSync")
local BreathRules = require("../src/server/Rules/BreathRules")
local RateLimiter = require("../src/server/Rules/RateLimiter")
local FusionMatcher = require("../src/server/Rules/FusionMatcher")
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

local rules = Config.Fusion
local function breath(userId: number, element: string, at: number, x: number?, targetId: string?): FusionRules.Breath
	return {
		userId = userId,
		element = element,
		power = 10,
		targetId = targetId or "c1",
		position = { x = x or 0, y = 0, z = 0 },
		at = at,
	}
end

print("FusionRules")
test("lửa + gió = Lốc Lửa, sức (10+10)x2 = 40", function()
	local f = FusionRules.tryFuse(breath(1, "Fire", 10), breath(2, "Wind", 10.5), {}, rules)
	assert(f)
	eq(f.recipe, "FireTornado")
	eq(f.power, 40)
end)
test("thứ tự nguyên tố không quan trọng, đủ 6 công thức", function()
	local list, count = { "Fire", "Ice", "Storm", "Wind" }, 0
	for i, a in list do
		for j, b in list do
			eq(FusionRules.recipeOf(a, b), FusionRules.recipeOf(b, a))
			if i < j then
				assert(FusionRules.recipeOf(a, b))
				count += 1
			end
		end
		eq(FusionRules.recipeOf(a, a), nil)
	end
	eq(count, 6)
end)
test("lệch đúng 1.0 giây còn được, 1.01 thì không", function()
	assert(FusionRules.tryFuse(breath(1, "Fire", 10), breath(2, "Wind", 11), {}, rules))
	local f, why = FusionRules.tryFuse(breath(1, "Fire", 10), breath(2, "Wind", 11.01), {}, rules)
	eq(f, nil)
	eq(why, "lệch nhịp")
end)
test("cách 30 stud còn được, 30.1 thì không, tính cả độ cao", function()
	assert(FusionRules.tryFuse(breath(1, "Fire", 1), breath(2, "Wind", 1, 30), {}, rules))
	eq(FusionRules.tryFuse(breath(1, "Fire", 1), breath(2, "Wind", 1, 30.1), {}, rules), nil)
	local high = breath(2, "Wind", 1)
	high.position.y = 31
	eq(FusionRules.tryFuse(breath(1, "Fire", 1), high, {}, rules), nil)
end)
test("khác mục tiêu, không mục tiêu, cùng người, cùng hệ đều bị từ chối", function()
	eq(FusionRules.tryFuse(breath(1, "Fire", 1), breath(2, "Wind", 1, 0, "c2"), {}, rules), nil)
	eq(FusionRules.tryFuse(breath(1, "Fire", 1, 0, ""), breath(2, "Wind", 1, 0, ""), {}, rules), nil)
	eq(FusionRules.tryFuse(breath(1, "Fire", 1), breath(1, "Wind", 1), {}, rules), nil)
	eq(FusionRules.tryFuse(breath(1, "Fire", 1), breath(2, "Fire", 1), {}, rules), nil)
end)
test("hồi chiêu 6 giây cho cả hai; thất bại không ghi hồi chiêu", function()
	local ready: { [number]: number } = {}
	eq(FusionRules.tryFuse(breath(1, "Fire", 1), breath(2, "Fire", 1), ready, rules), nil)
	eq(next(ready), nil)
	assert(FusionRules.tryFuse(breath(1, "Fire", 10), breath(2, "Wind", 10), ready, rules))
	eq(FusionRules.tryFuse(breath(1, "Fire", 15.9), breath(3, "Wind", 15.9), ready, rules), nil)
	assert(FusionRules.tryFuse(breath(1, "Fire", 16), breath(3, "Wind", 16), ready, rules))
end)

print("BreathRules")
test("đang thổi hoặc đang nghỉ thì không thổi thêm được", function()
	local r = BreathRules.new(Config.Breath)
	local b = r:TryStart(1, "c1", 100)
	assert(b)
	eq(b.endsAt, 102)
	eq(r:TryStart(1, "c1", 101), nil)
	eq(r:Stop(1, 102.1), 103) -- server tới trễ vẫn tính nghỉ từ lúc hết hơi
	eq(r:TryStart(1, "c1", 102.9), nil)
	assert(r:TryStart(1, "c1", 103))
	assert(r:TryStart(2, "c1", 100), "người khác không bị ảnh hưởng")
end)
test("thả sớm vẫn phải nghỉ 1 giây", function()
	local r = BreathRules.new(Config.Breath)
	r:TryStart(1, "c1", 0)
	eq(r:Stop(1, 0.5), 1.5)
	eq(r:Stop(1, 0.6), nil)
	eq(r:TryStart(1, "c1", 1.4), nil)
	assert(r:TryStart(1, "c1", 1.5))
end)
test("một hơi đủ 2 giây luôn là 8 nhịp = 20 sát thương, kể cả khi server giật", function()
	for _, step in { 1 / 60, 0.1, 0.7, 5 } do
		local r = BreathRules.new(Config.Breath)
		r:TryStart(1, "c1", 0)
		local ticks, t = 0, 0
		while t < 6 do
			t += step
			ticks += r:TakeTicks(1, t)
		end
		eq(ticks, 8)
	end
end)
test("Remove xóa sạch trạng thái", function()
	local r = BreathRules.new(Config.Breath)
	r:TryStart(1, "c1", 0)
	r:Remove(1)
	eq(r:TakeTicks(1, 1), 0)
	assert(r:TryStart(1, "c1", 0.1))
end)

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

print("FusionMatcher")
test("ghép với hơi hợp lệ sớm nhất", function()
	local m = FusionMatcher.new(rules, FusionRules.tryFuse)
	eq(m:Submit(breath(1, "Fire", 10.0)), nil)
	eq(m:Submit(breath(2, "Fire", 10.2)), nil)
	local match = m:Submit(breath(3, "Wind", 10.5))
	assert(match)
	eq(match.first.userId, 1)
	eq(match.second.userId, 3)
end)
test("bỏ qua hơi quá xa hoặc quá hạn, lấy hơi hợp lệ kế tiếp", function()
	local m = FusionMatcher.new(rules, FusionRules.tryFuse)
	m:Submit(breath(1, "Fire", 9.0))
	m:Submit(breath(2, "Fire", 9.8, 99))
	m:Submit(breath(4, "Fire", 10.0))
	local match = m:Submit(breath(3, "Wind", 10.5))
	assert(match)
	eq(match.first.userId, 4)
end)
test("mỗi hơi chỉ hợp một lần, người thứ tư ghép với người còn lại", function()
	local m = FusionMatcher.new(rules, FusionRules.tryFuse)
	m:Submit(breath(1, "Fire", 10.0))
	m:Submit(breath(2, "Fire", 10.1))
	assert(m:Submit(breath(3, "Wind", 10.2)))
	local match = m:Submit(breath(4, "Wind", 10.3))
	assert(match)
	eq(match.first.userId, 2)
	eq(m:Submit(breath(5, "Wind", 10.4)), nil)
end)
test("hơi mới thay hơi cũ của cùng người; rời server thì hơi biến mất", function()
	local m = FusionMatcher.new(rules, FusionRules.tryFuse)
	m:Submit(breath(1, "Fire", 10.0, 0, "c9"))
	m:Submit(breath(1, "Fire", 10.4))
	eq(#m.pending, 1)
	m:Remove(1)
	eq(m:Submit(breath(2, "Wind", 10.5)), nil)
end)
test("Bé Khói (id lẻ .5) hợp hơi được với chủ", function()
	local m = FusionMatcher.new(rules, FusionRules.tryFuse)
	m:Submit(breath(7, "Wind", 10))
	assert(m:Submit(breath(FusionRules.helperId(7), "Fire", 10.35)))
	eq(m:ReadyAt(7), 16.35)
	eq(FusionRules.dragonKey(7), "p7")
	eq(FusionRules.dragonKey(FusionRules.helperId(7)), "k7")
	eq(FusionRules.dragonKey(-2), "p-2") -- id âm của người chơi thử trong Studio
	eq(FusionRules.dragonKey(FusionRules.helperId(-2)), "k-2")
	eq(FusionRules.isHelper(-2), false)
	eq(FusionRules.dragonKey(FusionRules.helperId(8123456789)), "k8123456789")
end)

print("RewardRules")
test("mọi người góp sức nhận đủ, không trùng, Bé Khói không nhận", function()
	local g = RewardRules.eligible({ 1, 2, 2, 1.5 }, { [1] = 100, [2] = 90 }, 101, 60)
	eq(#g, 2)
	eq(g[1], 1)
	eq(g[2], 2)
end)
test("đứng yên đủ 60 giây hoặc đã rời server thì không được thưởng", function()
	eq(#RewardRules.eligible({ 1, 2, 3 }, { [1] = 0, [2] = 0.1 }, 60, 60), 1)
end)

print("BreathSync")
test("hai người giữ nút lệch nhịp kiểu gì cũng hợp được sau tối đa một lần chờ", function()
	local cycle = Config.Breath.Duration + Config.Breath.Cooldown
	for i = 0, 300 do
		local now = i / 100
		local start = now + BreathSync.delay(now, 0, cycle, rules.Window)
		local phase = start % cycle
		assert(math.min(phase, cycle - phase) <= rules.Window * 0.7 + 1e-6, `lệch {phase}`)
		assert(start - now <= cycle)
	end
	near(BreathSync.delay(10, 0, cycle, rules.Window), 0)
end)

print("GrowthRules")
local growth = Config.Growth
test("XP cho cấp kế = 12 x cấp^1.45", function()
	eq(GrowthRules.xpForNext(1, growth), 12)
	eq(GrowthRules.xpForNext(2, growth), 33) -- 32.78
	eq(GrowthRules.xpForNext(9, growth), 290) -- 290.3
	for level = 1, 49 do
		assert(GrowthRules.xpForNext(level + 1, growth) > GrowthRules.xpForNext(level, growth))
	end
end)
test("một viên ngọc 30 máu = 18 XP, lên cấp 2 và dư 6", function()
	local level, xp = GrowthRules.addXp(1, 0, Config.ZoneStats[1].crystalHealth * growth.XpPerHealth, growth)
	eq(level, 2)
	near(xp, 6)
end)
test("cộng một lần nhiều XP bằng cộng nhiều lần; không vượt cấp tối đa; XP âm bị bỏ qua", function()
	local a, ax = GrowthRules.addXp(1, 0, 5000, growth)
	local b, bx = 1, 0
	for _ = 1, 500 do
		b, bx = GrowthRules.addXp(b, bx, 10, growth)
	end
	eq(a, b)
	near(ax, bx)
	eq(GrowthRules.addXp(1, 0, 1e9, growth), growth.MaxLevel)
	local c, cx = GrowthRules.addXp(3, 5, -100, growth)
	eq(c, 3)
	eq(cx, 5)
end)
test("giai đoạn: bé 1-9, thiếu niên từ 10, trưởng thành từ 25", function()
	for level, name in { [1] = "Baby", [9] = "Baby", [10] = "Youth", [24] = "Youth", [25] = "Adult", [50] = "Adult" } do
		eq(GrowthRules.stageOf(level, growth).name, name)
	end
	eq(GrowthRules.canRide("Baby"), false)
	eq(GrowthRules.canRide("Youth"), true)
	eq(GrowthRules.canRide("Adult"), true)
end)
test("sức hơi = 10 x (1 + 0.1 x (cấp - 1)) x hệ số giai đoạn", function()
	near(GrowthRules.power(10, 1, growth), 10)
	near(GrowthRules.power(10, 9, growth), 18)
	near(GrowthRules.power(10, 10, growth), 28.5)
	near(GrowthRules.power(10, 25, growth), 76.5)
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
	DragonRules.promote(new, dragon("a", "FireCommon", 25, true))
	eq(new.level, 12)
	eq(new.xp, 0)
	eq(new.trained, true)
end)
test("đổi qua đổi lại không được lên cấp miễn phí", function()
	local a, b = dragon("a", "FireCommon", 30, true), dragon("b", "IceRare", 1)
	DragonRules.promote(b, a)
	eq(b.level, 15)
	a.level = 50
	DragonRules.promote(b, a)
	eq(b.level, 15)
	DragonRules.promote(a, b)
	eq(a.level, 50)
	local c = dragon("c", "IceRare", 1)
	DragonRules.promote(c, dragon("d", "FireCommon", 1, true))
	eq(c.level, 1)
	eq(c.xp, 5)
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
test("Tim Rồng tối đa 60 mỗi ngày, sang ngày mới đếm lại", function()
	local day, total, sum = 0, 0, 0
	for _ = 1, 100 do
		local given
		given, day, total = RewardRules.capDaily(1, 5, day, total, 60)
		sum += given
	end
	eq(sum, 60)
	eq((RewardRules.capDaily(1, 6, day, total, 60)), 1)
end)
test("bảng sức hơi khớp catalog (28 / 76, 128 / 344)", function()
	for rarity, expected in { Common = { 10, 28, 76 }, Rare = { 14, 40, 107 }, Epic = { 20, 57, 153 }, Legendary = { 30, 86, 230 }, Mythic = { 45, 128, 344 } } do
		for i, level in { 1, 10, 25 } do
			near(GrowthRules.power(Config.Rarity[rarity].power, level, growth), expected[i], 0.6)
		end
	end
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
