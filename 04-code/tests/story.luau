-- story: phần server Mốc 7 ngoài boss: Hợp Hơi, Song Hợp, Ấn, tiến hóa, rồng phụ, nhiệm vụ, còi, vùng sáng, admin.
-- Nửa đầu chạy Story/Game trên server giả; nửa sau chạy Main.server thật (server_lib) để canh chỗ nối. Chạy: tools/lune run tests/story.luau
local kit = require("./kit")
local fake = require("./storyfake")
local lib = require("./server_lib")
local Vector3 = require("@lune/roblox").Vector3
local Config = require("../src/shared/Config")
local Quests = require("../src/shared/Balance/Quests")
local QuestText = require("../src/shared/QuestText")
local Evolution = require("../src/shared/Balance/Evolution")
local GrowthRules = require("../src/shared/GrowthRules")
local StatRules = require("../src/shared/StatRules")
local ProfileSchema = require("../src/server/Rules/ProfileSchema")
local Game = require("../src/server/Story/Game")
local FusionService = require("../src/server/Services/FusionService")
local test, eq, near = kit.test, kit.eq, kit.near

local NAN = 0 / 0

local function world(): any
	local w = fake.new(3)
	w.game = Game.new(w.ctx)
	return w
end
local function run(w: any, seconds: number)
	for _ = 1, math.floor(seconds * 10 + 0.5) do
		w.t += 0.1
		w.fighters(0.1)
		w.game:Step(w.t)
	end
end
-- Người chơi cấp 20 có rồng phụ đủ điều kiện, đã xong hướng dẫn
local function veteran(w: any, userId: number, main: string, second: string, x: number?): any
	local p = w.add(userId, { fake.dragon("d1", main, 20, 2), fake.dragon("d2", second, 20, 2) }, x or 0, 0)
	p.session.profile.companionId = "d2"
	return p
end
local function dealt(m: any): number
	return m.hpMax - m.hp
end

print("Hợp Hơi")
local PAIRS = {
	FireTornado = { "FireCommon", "WindCommon" }, SteamSpring = { "FireCommon", "IceCommon" }, PlasmaCannon = { "StormCommon", "FireCommon" },
	CrystalRain = { "IceCommon", "StormCommon" }, AuroraSnow = { "WindCommon", "IceCommon" }, ThunderSpout = { "StormCommon", "WindCommon" },
	Resonance = { "IceCommon", "IceCommon" },
}
local function expected(p: any, pair: string): number
	local s = p.session
	local base = StatRules.power(10, 20, "skill", s.companion.stats, 0, Config.Stats)
	return (s.skillPower + 0.5 * base) * 12 * Config.Fusion.pairs[pair].mult
end
test("bảy cặp: đúng tên, đúng tổng sát thương, không trúng gì trước giây 1,6", function()
	for pair, species in PAIRS do
		local w = world()
		local p = veteran(w, 1, species[1], species[2])
		run(w, 1)
		local id = w.ctx.mobs.spawn("GocTreMa", { x = 0, y = 0, z = -20 }, 20, { hp = 1e6 })
		eq(w.game.fusion:Cast(1, { x = 0, y = 0, z = -20 }, id, w.t), nil, pair)
		eq(w.sent[#w.sent].payload.pair, pair)
		eq(w.sent[#w.sent].payload.duet, false)
		run(w, 1.5)
		eq(dealt(w.mobs[id]), 0, pair)
		run(w, 4)
		local want = expected(p, pair) * (if pair == "Resonance" then 0.5 elseif pair == "CrystalRain" then (1 + 4 * 1.25) / 5 else 1)
		local got = dealt(w.mobs[id])
		if pair == "ThunderSpout" then -- vòi rồng đi qua, trúng một phần
			assert(got > want * 0.35 and got <= want * 1.001, `{pair}: {got} / {want}`)
		else
			near(got, want, want * 0.01)
		end
		eq(#w.game.fusion.casts, 0, "chiêu xong phải dọn")
	end
end)
test("vai trò: gom, hồi máu, một mục tiêu, năm mục tiêu phá giáp, chậm và hồi mana, phun gấp đôi", function()
	local function cast(pair: string)
		local w = world()
		local p = veteran(w, 1, PAIRS[pair][1], PAIRS[pair][2])
		local friend = w.add(2, { fake.dragon("d1", "FireCommon", 20, 2) }, 5, -18)
		run(w, 1)
		friend.f.hp, friend.f.mana, friend.f.lastCombatAt = 10, 0, w.t + 100
		p.f.mana = 100
		local ids = {}
		for i = 1, 7 do
			table.insert(ids, w.ctx.mobs.spawn("TreTramDot", { x = i - 4, y = 0, z = -20 }, 20, { hp = 1e6 }))
		end
		w.game.fusion:Cast(1, { x = 0, y = 0, z = -20 }, ids[4], w.t)
		run(w, 4)
		local hit, all = 0, {}
		for _, id in ids do
			table.insert(all, w.mobs[id])
			hit += if dealt(w.mobs[id]) > 0 then 1 else 0
		end
		return w, p, friend, all, hit
	end
	local _, _, _, mobs, hit = cast("FireTornado")
	eq(hit, 7)
	eq(mobs[1].pulled, true)
	local _, _, friend = cast("SteamSpring")
	near(friend.f.hp, 10 + friend.f.hpMax * 0.3, 1)
	_, _, _, _, hit = cast("PlasmaCannon")
	eq(hit, 1)
	_, _, _, mobs, hit = cast("CrystalRain")
	eq(hit, 5)
	eq(mobs[4].vuln, 1.25)
	local _, _, mate, slowed = cast("AuroraSnow")
	assert(slowed[1].slowPct == 0.6 and mate.f.mana >= 30)
	local w, p = cast("Resonance")
	eq(p.session.breathScale.mult, 2)
	near(p.session.breathScale.untilAt - w.t, 3.6, 0.3)
end)
test("Song Hợp: hai người tung vào cùng con trong 3 giây thì cả hai thêm 50%; muộn hơn hoặc khác con thì không", function()
	local function duet(gap: number, same: boolean): (number, number, boolean)
		local w = world()
		local a = veteran(w, 1, "FireCommon", "WindCommon")
		local b = veteran(w, 2, "StormCommon", "FireCommon", 4)
		run(w, 1)
		local one = w.ctx.mobs.spawn("GocTreMa", { x = 0, y = 0, z = -20 }, 20, { hp = 1e6 })
		local two = w.ctx.mobs.spawn("GocTreMa", { x = 34, y = 0, z = 0 }, 20, { hp = 1e6 })
		w.game.fusion:Cast(1, { x = 0, y = 0, z = -20 }, one, w.t)
		run(w, gap)
		w.game.fusion:Cast(2, { x = 0, y = 0, z = -20 }, if same then one else two, w.t)
		local flag = w.sent[#w.sent].payload.duet
		run(w, 5)
		return dealt(w.mobs[one]) + dealt(w.mobs[two]), expected(a, "FireTornado") + expected(b, "PlasmaCannon"), flag
	end
	local got, base, flag = duet(2.5, true)
	near(got, base * 1.5, base * 0.01)
	eq(flag, true)
	got, base, flag = duet(3.4, true)
	near(got, base, base * 0.01)
	eq(flag, false)
	got, base, flag = duet(1, false)
	near(got, base, base * 0.01)
	eq(flag, false)
end)
test("Hợp Hơi bị từ chối: thiếu rồng phụ, phụ chưa tiến hóa, đang hồi, ngắm hỏng, ngất", function()
	local w = world()
	local p = veteran(w, 1, "FireCommon", "WindCommon")
	p.session.profile.quests.done = { m01_hatch = true, m02_purify = true, m03_fusion = true }
	run(w, 1)
	local aim = { x = 0, y = 0, z = -20 }
	p.session.companion = nil
	eq(w.game.fusion:Cast(1, aim, nil, w.t), "Locked")
	p.session.companion = p.session.profile.dragons[2]
	p.session.companion.stage = 1
	eq(w.game.fusion:Cast(1, aim, nil, w.t), "Locked")
	p.session.companion.stage = 2
	eq(w.game.fusion:Cast(1, { x = NAN, y = 0, z = 0 }, nil, w.t), "Locked")
	w.ctx.mobs.spawn("TreGay", { x = 0, y = 0, z = -20 }, 20, { hp = 1e6 })
	eq(w.game.fusion:Cast(1, { x = 0, y = 0, z = -5000 }, "m999", w.t), nil)
	near(w.sent[#w.sent].payload.aim.z, -20, 0.01)
	eq(w.game.fusion:Cast(1, aim, nil, w.t), "Cooldown")
	run(w, 46)
	p.f.downUntil = w.t + 5
	eq(w.game.fusion:Cast(1, aim, nil, w.t), "Down")
	eq(w.game.fusion:Cast(77, aim, nil, w.t), "Locked")
end)
test("Hợp Hơi luôn rơi vào một con: con đang nhắm, không thì con gần nhất kể cả sau lưng; không có ai trong 45 stud thì không tung, không mất hồi", function()
	local w = world()
	local p = veteran(w, 1, "FireCommon", "WindCommon")
	run(w, 1)
	local ahead = { x = 0, y = 0, z = -20 }
	local far = w.ctx.mobs.spawn("TreGay", { x = 0, y = 0, z = 60 }, 20, { hp = 1e6 })
	local root = w.ctx.mobs.spawn("ReTroi", { x = 3, y = 0, z = 0 }, 20, { hp = 1e6 })
	eq(w.game.fusion:Cast(1, ahead, nil, w.t), "NoTarget")
	eq(w.game.fusion:Cast(1, ahead, far, w.t), "NoTarget", "nhắm con quá xa")
	eq(w.game.fusion:Cast(1, ahead, root, w.t), "NoTarget", "rễ trói không đáng")
	eq(#w.game.fusion.casts, 0)
	local behind = w.ctx.mobs.spawn("TreTramDot", { x = 0, y = 0, z = 40 }, 20, { hp = 1e6 })
	eq(w.game.fusion:Cast(1, ahead, nil, w.t), nil, "vừa bị từ chối mà vẫn tung được ngay")
	near(w.sent[#w.sent].payload.aim.z, 40, 0.01)
	run(w, 5)
	near(dealt(w.mobs[behind]), expected(p, "FireTornado"), 5)
end)
test("mọi cặp hệ đều ra một chiêu có trong bảng", function()
	for _, a in Config.Elements do
		for _, b in Config.Elements do
			eq(FusionService.pairOf(a, b), FusionService.pairOf(b, a))
			eq(FusionService.pairOf(a, b) == "Resonance", a == b)
		end
	end
end)

print("Ấn")
local function sealed(tiers: { number }): (any, any)
	local w = world()
	local p = veteran(w, 1, "FireCommon", "WindCommon")
	for i, tier in tiers do
		table.insert(p.session.profile.seals, { id = "a" .. i, kind = "RenThieng", tier = tier })
	end
	run(w, 1.1)
	return w, p
end
test("đeo thì tăng chỉ số, chuyển rồng thì theo, gỡ thì về như cũ, Ấn người khác hoặc rồng lạ bị bỏ qua", function()
	local w, p = sealed({ 3 })
	local before, profile = p.f.hpMax, p.session.profile
	w.game.seals:Equip(1, "d1", "a1")
	near(p.f.hpMax / before, 1.12, 0.01)
	w.game.seals:Equip(1, "d2", "a1")
	eq(profile.dragons[1].sealId, nil)
	eq(profile.dragons[2].sealId, "a1")
	eq(p.f.hpMax, before)
	w.game.seals:Equip(1, "d1", "khong-co")
	w.game.seals:Equip(1, "khong-co", "a1")
	eq(profile.dragons[2].sealId, "a1")
	w.game.seals:Equip(1, "d2", nil)
	eq(profile.dragons[2].sealId, nil)
	eq(#profile.seals, 1)
end)
test("ghép 3 lên bậc: đúng 3 Ấn mất, 1 Ấn mới, rồng đang đeo thì đeo luôn Ấn mới; thiếu hoặc bậc sai thì không mất gì", function()
	local w, p = sealed({ 1, 1, 1, 1, 3, 3, 3 })
	local profile = p.session.profile
	w.game.seals:Equip(1, "d1", "a1")
	w.game.seals:Merge(1, "RenThieng", 1)
	eq(#profile.seals, 5)
	eq(profile.dragons[1].sealId, "a1", "ưu tiên Ấn rảnh")
	for _, bad in { 3, 0, 1.5, NAN, -1, 99 } do
		w.game.seals:Merge(1, "RenThieng", bad)
	end
	w.game.seals:Merge(1, "KhongCo", 1)
	w.game.seals:Merge(1, "RenThieng", 1) -- chỉ còn 1
	w.game.seals:Merge(1, "RenThieng", 2)
	eq(#profile.seals, 5)
	local w2, p2 = sealed({ 1, 1, 1 })
	w2.game.seals:Equip(1, "d1", "a2")
	w2.game.seals:Merge(1, "RenThieng", 1)
	eq(#p2.session.profile.seals, 1)
	eq(p2.session.profile.dragons[1].sealId, p2.session.profile.seals[1].id)
	eq(p2.session.profile.seals[1].tier, 2)
	near(p2.session.bonus.hp, 0.08, 1e-9)
end)
test("đổi 60 Mảnh lấy Ấn Vàng: thiếu thì không, đủ thì trừ đúng 60, không bao giờ âm", function()
	local w, p = sealed({})
	local profile = p.session.profile
	profile.bossShards.MocTinh = 59
	w.game.seals:Exchange(1, "RenThieng")
	eq(#profile.seals, 0)
	profile.bossShards.MocTinh = 61
	w.game.seals:Exchange(1, "RenThieng")
	w.game.seals:Exchange(1, "RenThieng")
	w.game.seals:Exchange(1, "SongNgam")
	eq(profile.bossShards.MocTinh, 1)
	eq(#profile.seals, 1)
	eq(profile.seals[1].tier, 3)
end)
test("Ấn Rễ Thiêng Vàng: chiêu 1 trói mục tiêu 1 giây; bậc Bạc hoặc chiêu 2 thì không", function()
	for _, case in { { 3, 1, true }, { 2, 1, false }, { 3, 2, false } } do
		local w = sealed({ case[1] :: number })
		w.game.seals:Equip(1, "d1", "a1")
		local id = w.ctx.mobs.spawn("MangTinh", { x = 0, y = 0, z = 0 }, 5)
		for _, listener in w.casts do
			listener(1, case[2], { id, "m999" })
		end
		eq(w.mobs[id].frozen ~= nil, case[3])
	end
end)

print("Rồng phụ và tiến hóa")
test("rồng phụ: từ cấp 8, không tự làm phụ của mình, nhận 50% kinh nghiệm, đổi rồng chính thì hết", function()
	local w = world()
	local p = w.add(1, { fake.dragon("d1", "FireCommon", 7), fake.dragon("d2", "WindCommon", 1) })
	run(w, 1)
	w.game.companions:Set(1, "d2")
	eq(p.session.companion, nil)
	p.session.main.level = 8
	w.game.companions:Set(1, "d1")
	eq(p.session.companion, nil)
	w.game.companions:Set(1, "d2")
	eq(p.session.companion.id, "d2")
	eq(p.session.profile.companionId, "d2")
	p.session.main = p.session.profile.dragons[2]
	run(w, 1.1)
	eq(p.session.companion, nil)
	eq(p.session.profile.companionId, nil)
end)
test("tiến hóa: thiếu bất cứ thứ gì đều bị từ chối và không trừ nguyên liệu; đủ thì trừ đúng một lần", function()
	eq(Evolution.LEVEL, Config.Growth.EvolveAt[1])
	local function ready(): (any, any, any)
		local w = world()
		local d = fake.dragon("d1", "FireCommon", 20)
		d.kills, d.elites = 40, 1
		local p = w.add(1, { d })
		for _, item in Quests.evolve.materials do
			p.session.profile.items[item.id] = item.count + 1
		end
		return w, d, p.session.profile.items
	end
	for _, spoil in {
		function(d) d.level = 19 end, function(d) d.kills = 39 end, function(d) d.elites = 0 end,
		function(_, items) items.LaTre = 0 end, function(_, items) items.NhuaThieng = nil end, function(d) d.stage = 2 end,
	} :: { any } do
		local w, d, items = ready()
		spoil(d, items)
		local stage, leaves, sap = d.stage, items.LaTre, items.NhuaThieng
		w.game.companions:Evolve(1, "d1")
		eq(d.stage, stage)
		eq(items.LaTre, leaves)
		eq(items.NhuaThieng, sap)
	end
	local w, d, items = ready()
	w.game.companions:Evolve(1, "d1")
	eq(d.stage, 2)
	eq(items.LaTre, 1)
	w.game.companions:Evolve(1, "d1")
	eq(items.LaTre, 1)
end)
test("đếm quái: rồng chính đếm ngay, rồng phụ chỉ đếm khi đủ cấp 20", function()
	local w = world()
	local p = w.add(1, { fake.dragon("d1", "FireCommon", 12), fake.dragon("d2", "WindCommon", 19) })
	p.session.profile.companionId = "d2"
	run(w, 1.1)
	w.kill("TreTramDot", 1)
	local main, second = p.session.main, p.session.companion
	eq(main.kills, 1)
	eq(main.elites, 1)
	eq(second.kills, nil)
	second.level = 20
	for _ = 1, 50 do
		w.kill("MangTinh", 1)
	end
	eq(main.kills, 40)
	eq(second.kills, 40)
	eq(second.elites, 0)
end)
test("nguyên liệu gom xong quanh lúc đạt cấp 20 (phút 45-65)", function()
	local minutes, leaves, elites, done = 0, 0, 0, nil
	for level = 1, 30 do
		local kind = if level <= 7 then "MangTinh" elseif level <= 14 then "CuMoc" else "TreGay"
		local kills = GrowthRules.minutes(level, Config.Growth) * Config.Growth.KillsPerMinute
		leaves += kills * Config.Items.mobDrops[kind][1].chance
		minutes += GrowthRules.minutes(level, Config.Growth)
		elites += if level >= 16 then kills / 15 else 0
		if leaves >= Quests.evolve.materials[1].count and elites * 0.5 + minutes / 15 >= Quests.evolve.materials[2].count then
			done = minutes
			print(string.format("       gom xong ở cấp %d, phút %.0f", level, minutes))
			break
		end
	end
	assert(done and done >= 45 and done <= 65, tostring(done))
end)

print("Nhiệm vụ")
test("đi hết chuỗi chính từ trứng tới Mộc Tinh, mỗi bước thưởng đúng một lần", function()
	local w = world()
	local p = w.add(1, {})
	run(w, 1.1)
	local profile = p.session.profile
	local function claim(id: string)
		eq(profile.quests.tracked, id)
		local before = #w.grants
		w.game.quests:Claim(1, id)
		w.game.quests:Claim(1, id)
		eq(#w.grants, before + 1, id)
	end
	w.game.quests:Claim(1, "m01_hatch")
	eq(next(profile.quests.done), nil, "chưa xong thì chưa nhận")
	w.game.quests:Claim(1, "m14_boss")
	eq(next(profile.quests.done), nil)
	w.game.quests:SkipTutorial(1)
	eq(next(profile.quests.done), nil, "chưa có rồng thì chưa bỏ qua được")

	profile.dragons = { fake.dragon("d1", "FireCommon", 1) }
	p.session.main = profile.dragons[1]
	w.recompute(p)
	run(w, 1.1)
	claim("m01_hatch")
	for _ = 1, 3 do
		w.kill("MangTinh", 1)
	end
	claim("m02_purify")
	assert(p.session.main.level >= 2, "đủ cấp để có 3 điểm đầu tiên")
	-- mượn rồng phụ một lần, xong thì khóa lại
	w.ctx.mobs.spawn("GocTreMa", { x = 0, y = 0, z = -10 }, 1, { hp = 1e6 })
	eq(w.game.fusion:Cast(1, { x = 0, y = 0, z = -10 }, nil, w.t), nil)
	eq(w.sent[#w.sent].payload.pair, "FireTornado")
	run(w, 50)
	eq(w.game.fusion:Cast(1, { x = 0, y = 0, z = -10 }, nil, w.t), "Locked")
	claim("m03_fusion")
	p.session.main.stats.atk = 3
	claim("m04_points")
	w.game.whistle:Use(1, w.t)
	eq(p.attrs.Mounted, true)
	claim("m05_tour")
	p.session.main.level = 5
	claim("m06_level5")
	table.insert(profile.dragons, fake.dragon("d2", "WindCommon", 1))
	claim("m07_egg2")
	p.session.main.level = 8
	w.game.companions:Set(1, "d2")
	claim("m08_companion")
	w.ctx.travel(1, "SuoiDomDom")
	run(w, 1.1)
	p.x, p.z = 0, 0 -- đi ra rồi vẫn tính là đã tới
	claim("m09_brook")
	for _ = 1, 15 do
		w.kill("CuMoc", 1)
	end
	claim("m10_owls")
	w.ctx.travel(1, "RungSau")
	run(w, 1.1)
	claim("m11_deep")
	w.kill("TreTramDot", 1)
	claim("m12_elite")
	p.session.main.stage = 2
	claim("m13_evolve")
	profile.bossKills.MocTinh = 1
	claim("m14_boss")
	run(w, 1.1)
	eq(next(profile.quests.active), nil)
	eq(profile.quests.tracked, nil)
end)
test("bỏ qua hướng dẫn, vào lại không lặp; hồ sơ cũ cấp cao tự bỏ qua; hồ sơ lưu rồi đọc lại giữ nguyên", function()
	local w = world()
	local p = w.add(1, { fake.dragon("d1", "FireCommon", 1) })
	run(w, 1.1)
	eq(p.session.profile.quests.tracked, "m01_hatch")
	w.game.quests:SkipTutorial(1)
	eq(p.session.profile.quests.tracked, "m06_level5")
	eq(p.session.profile.tutorial.Skipped, true, "bong bóng chỉ nút cũng thôi")
	eq(#w.grants, 0)
	local saved = ProfileSchema.upgrade(p.session.profile)
	eq(saved.quests.tracked, "m06_level5")
	w.players[1] = nil
	run(w, 1.1)
	local again = w.add(1, saved.dragons)
	again.session.profile = saved
	run(w, 1.1)
	eq(saved.quests.tracked, "m06_level5")
	local old = w.add(2, { fake.dragon("d1", "FireCommon", 12, 2) })
	run(w, 1.1)
	eq(old.session.profile.quests.tracked, "m06_level5")
end)
test("mỗi bước có chữ hai thứ tiếng, người dẫn chuyện, đích hợp lệ, và Quests.get", function()
	for _, step in Quests.chain do
		for _, language in { "vi", "en" } do
			local text = QuestText.get(step.id, language)
			assert(text and text.title ~= "" and text.line ~= "" and text.hint ~= "", step.id)
		end
		assert(QuestText.narrators[step.narrator], step.id)
		assert(not step.dest.area or Config.Boss and ({ BiaRung = 1, SuoiDomDom = 1, RungSau = 1, SanMocTinh = 1 })[step.dest.area], step.id)
		eq(Quests.get(step.id).goal, step.cond.n or 1)
	end
	eq(Quests.get("khong-co"), nil)
end)

print("Còi và vùng sáng")
test("còi: từ cấp 10, bay 60 giây, chờ 5 phút, tự xuống thì hết chuyến, dùng được cả trong sân boss", function()
	local w = world()
	local p = w.add(1, { fake.dragon("d1", "FireCommon", 9) })
	run(w, 1.1) -- hồ sơ cấp 9 đã qua hướng dẫn
	w.game.whistle:Use(1, w.t)
	eq(p.attrs.Mounted, nil)
	p.session.main.level = 10
	w.game.whistle:Use(1, w.t)
	eq(p.attrs.Mounted, true)
	near(p.attrs.BorrowedDragon, w.t + 60, 0.01)
	run(w, 59)
	eq(p.attrs.Mounted, true)
	run(w, 1.5)
	eq(p.attrs.Mounted, false)
	eq(p.attrs.BorrowedDragon, nil)
	eq(p.session.borrowUntil, nil)
	w.game.whistle:Use(1, w.t)
	eq(p.attrs.Mounted, false, "chưa đủ 5 phút")
	run(w, 240)
	w.ctx.travel(1, "SanMocTinh")
	w.game.whistle:Use(1, w.t)
	eq(p.attrs.Mounted, true)
	p.attrs.Mounted = false
	run(w, 0.2)
	eq(p.attrs.BorrowedDragon, nil)
end)
test("vùng sáng: thêm 25% kinh nghiệm trong 10 phút, làm mới chứ không cộng dồn, ngoài vùng không có", function()
	local w = world()
	w.add(1, { fake.dragon("d1", "FireCommon", 9) })
	run(w, 1.1)
	local c = require("../src/shared/BambooLayout").Clearings[1]
	local function extra(x: number, z: number): number
		local before = #w.grants
		w.kill("MangTinh", 1, 5, x, z)
		return if #w.grants > before then w.grants[#w.grants].amount.xp else 0
	end
	eq(extra(c.x, c.z), 0)
	w.game.bless:Apply({ "BiaRung" }, w.t)
	run(w, 300)
	w.game.bless:Apply({ "BiaRung" }, w.t)
	eq(extra(c.x, c.z), math.floor(Config.Mobs.MangTinh.xp * 0.25))
	eq(extra(0, 0), 0)
	run(w, 590)
	assert(extra(c.x, c.z) > 0)
	run(w, 20)
	eq(extra(c.x, c.z), 0)
end)

print("Admin")
test("người thường gọi thẳng từng lệnh đều bị từ chối, kể cả tự đặt IsAdmin; có ghi nhật ký", function()
	for _, setup in { { false, false }, { true, false }, { false, true } } do -- { server thử, là chủ }
		local w = world()
		w.testServer = setup[1]
		w.owner = if setup[2] then 1 else 999
		local p = w.add(1, { fake.dragon("d1", "FireCommon", 5) })
		run(w, 1.1)
		eq(p.attrs.IsAdmin, nil)
		p.attrs.IsAdmin = true
		local n = 0
		for action in w.game.admin.ACTIONS do
			n += 1
			local logs = #w.logs
			eq(w.game.admin:Run(1, action, { value = 10, id = "LaTre", kind = "MangTinh", count = 1, area = "BiaRung" }, w.t), false, action)
			eq(#w.logs, logs + 1)
		end
		assert(n >= 8)
		eq(p.session.main.level, 5)
		eq(p.session.gold.Value, 0)
		eq(w.game.boss.fight, nil)
		eq(next(w.mobs), nil)
	end
end)
test("chủ game trong server thử và mọi người trong Studio dùng được; giá trị bị giới hạn, tham số hỏng bị bỏ", function()
	local w = world()
	w.testServer, w.owner = true, 1
	local p = w.add(1, { fake.dragon("d1", "FireCommon", 5) })
	run(w, 1.1)
	eq(p.attrs.IsAdmin, true)
	local admin = w.game.admin
	local function go(action: string, args: any): boolean
		return admin:Run(1, action, args, w.t)
	end
	assert(go("SetLevel", { value = 1e9 }))
	eq(p.session.main.level, Config.Growth.MaxLevel)
	assert(go("AddGold", { value = 1e12 }))
	eq(p.session.gold.Value, 100000)
	assert(go("AddItem", { id = "LaTre", value = 1e9 }))
	eq(p.session.profile.items.LaTre, 999)
	assert(go("SpawnMob", { kind = "MangTinh", count = 500 }))
	local n = 0
	for _ in w.mobs do n += 1 end
	eq(n, 10)
	assert(go("SpawnBoss", { kind = "MocTinh" }))
	eq(go("SpawnBoss", {}), false, "đang có boss rồi")
	assert(go("God", { value = true }))
	run(w, 5)
	eq(w.ctx.combat.damage(1, 50, { x = 0, y = 0, z = 0 }, "Mob"), 0)
	assert(go("Teleport", { area = "RungSau" }))
	for _, bad in { "x", 5, true } :: { any } do
		eq(go("SetLevel", bad), false)
	end
	eq(go("SetLevel", { value = NAN }), false)
	eq(go("AddItem", { id = "KhongCo", value = 1 }), false)
	eq(go("SpawnMob", { kind = "MocTinh", count = 1 }), false)
	eq(go("SpawnMob", { kind = {}, count = 1 }), false)
	eq(go("Teleport", { area = "Sao Hoa" }), false)
	eq(admin:Run(1, {}, {}, w.t), false)
	eq(admin:Run(2, "AddGold", { value = 1 }, w.t), false)
	w.testServer, w.studio = false, true
	eq(admin:Allowed(2), true)
end)

print("Server thật (Main.server)")
local function finish(s: any)
	eq(#s.errors, 0, s.errors[1])
	for _, line in s.warnings do
		assert(not string.find(line, "Story", 1, true), line)
	end
end
test("Story được Main nạp; vào game có nhiệm vụ, IsAdmin; ngoài Studio không có quyền", function()
	local s = lib.start()
	local player, session = s.join(1, "Fire", Vector3.new(0, 5, 0), 1)
	s.run(1.5)
	eq(session.profile.quests.tracked, "m01_hatch")
	eq(player:GetAttribute("IsAdmin"), true)
	s.fire(player, "ClaimQuest", "m01_hatch")
	eq(session.profile.quests.tracked, "m02_purify")
	finish(s)
	local live = lib.start({ studio = false, env = function(env)
		env.game.PrivateServerId = ""
		env.game.CreatorId = 1
	end })
	local guest, guestSession = live.join(1, "Fire", Vector3.new(0, 5, 0), 1)
	live.run(1.5)
	eq(guest:GetAttribute("IsAdmin"), nil)
	for _, action in { "SetLevel", "AddGold", "AddItem", "SpawnBoss", "SpawnMob", "God", "Teleport", "ShowHitboxes" } do
		live.run(0.5)
		live.fire(guest, "AdminAction", action, { value = 20, id = "LaTre", kind = "MangTinh", count = 1, area = "BiaRung" })
	end
	eq(guestSession.main.level, 1)
	eq(guestSession.gold.Value, 0)
	finish(live)
end)
test("remote rác không làm hỏng server", function()
	local s = lib.start()
	local player, session = s.join(1, "Fire", Vector3.new(0, 5, 0), 10, 2)
	s.run(1.5)
	local junk: { any } = { false, NAN, "x", {}, Vector3.new(NAN, 0, 0), -1 }
	for _, name in { "FusionCast", "SetCompanion", "Evolve", "EquipSeal", "MergeSeals", "ExchangeShards", "TrackQuest", "ClaimQuest", "AdminAction" } do
		for _, a in junk do
			for _, b in junk do
				s.clock += 0.3
				s.fire(player, name, a, b)
			end
			s.fire(player, name)
		end
	end
	s.run(1)
	eq(#session.profile.seals, 0)
	finish(s)
end)
test("Hợp Hơi, Ấn, còi qua remote thật: hồi chiêu lên thuộc tính, quái mất máu, cưỡi được dù rồng còn Bé", function()
	local s = lib.start()
	local c = s.layout.Clearings[1]
	local spot = Vector3.new(c.x, c.y + 3, c.z)
	local player, session = s.join(1, "Fire", spot, 20, 2)
	s.services.motion.rings.rings[1] = { x = 0, y = 9999, z = 0 } -- thế giới giả không có vòng đua
	local second = table.clone(session.profile.dragons[1])
	second.id, second.species = "d2", "WindCommon"
	table.insert(session.profile.dragons, second)
	table.insert(session.profile.seals, { id = "s9", kind = "RenThieng", tier = 1 })
	s.run(1.2)
	s.fire(player, "SetCompanion", "d2")
	eq(player:GetAttribute("CompanionSpecies"), "WindCommon")
	local hp = player:GetAttribute("HpMax")
	s.fire(player, "EquipSeal", "d1", "s9")
	near(player:GetAttribute("HpMax") / hp, 1.04, 0.01)
	for _, entry in s.services.mobs:List() do
		s.services.mobs:Remove(entry.id)
	end
	lib.skipRise(s.services.mobs)
	s.fire(player, "FusionCast", spot + Vector3.new(0, 0, -20))
	local _, onFoot = s.count("SkillDenied", 1)
	eq(onFoot.reason, "Mount")
	s.fire(player, "Mount", true)
	local id = s.services.mobs:Spawn("GocTreMa", spot + Vector3.new(0, -3, -20), 20, { hp = 1e6 })
	s.fire(player, "FusionCast", spot + Vector3.new(0, 0, -20), id)
	local n, started = s.count("FusionStarted")
	eq(n, 1)
	eq(started.pair, "FireTornado")
	near(started.aim.Z, c.z - 20, 0.01)
	near(player:GetAttribute("FusionReadyAt") - s.clock, 45, 0.1)
	s.run(4)
	local b = s.services.mobs:Get(id).brain
	assert(b.hpMax - b.hp > 300, tostring(b.hpMax - b.hp))
	s.fire(player, "FusionCast", spot, id)
	local _, denied = s.count("SkillDenied", 1)
	eq(denied.reason, "Cooldown")
	session.main.stage = 1
	s.services.growth:Refresh(1)
	s.fire(player, "UseWhistle")
	eq(player:GetAttribute("Mounted"), true)
	s.run(61)
	eq(player:GetAttribute("Mounted"), false)
	eq(player:GetAttribute("BorrowedDragon"), nil)
	finish(s)
end)
test("trọn một trận Mộc Tinh trên server thật: gọi bằng admin, bốn pha, ngất tỉnh, thoát giữa trận, thưởng một lần", function()
	local s = lib.start()
	local mobs, a = s.services.mobs, s.layout.Arena
	local crew = {}
	for userId = 1, 5 do
		local player, session = s.join(userId, "Fire", Vector3.new(a.x + userId * 4, a.y + 3, a.z + 20), if userId == 2 then 40 else 20, 2)
		table.insert(crew, { player = player, session = session })
	end
	s.quiet = false
	s.run(1.2)
	s.fire(crew[1].player, "AdminAction", "SpawnBoss", { kind = "MocTinh" })
	s.run(0.2)
	eq(crew[2].session.levelCap, 20)
	local boss: any = nil
	for _, entry in mobs:List() do
		boss = if entry.kind == "MocTinh" then entry else boss
	end
	assert(boss and boss.immune)
	local downs, rages = 0, {}
	s.services.combat:OnDown(function()
		downs += 1
	end)
	local steps = 0
	while not boss.dead and steps < 60 * 8 do
		steps += 1
		if steps == 40 then
			s.services.combat:DamagePlayer(3, 1e9, nil, "Mob", s.clock)
			near(crew[3].player:GetAttribute("DownUntil") - s.clock, 15, 0.01)
		elseif steps == 56 then
			eq(crew[3].player:GetAttribute("DownUntil"), nil)
			eq(s.layout.areaAt(crew[3].player.Character:GetPivot().X, crew[3].player.Character:GetPivot().Z), "SanMocTinh")
		end
		s.run(1)
		local phase = boss.inst:GetAttribute("Phase")
		rages[phase] = true
		for userId, c in crew do
			if userId == 5 and steps == 60 then
				s.leave(c.player)
				crew[5] = nil
				continue
			end
			if not s.services.combat:IsDown(userId, s.clock) then
				s.services.combat:Heal(userId, 60, s.clock) -- thay cho né tránh
				s.services.players:MarkActive(userId, s.clock)
				local target = boss
				for _, entry in mobs:List() do
					if not entry.dead and (entry.kind == "GocTreMa" or entry.kind == "ReTroi") then
						target = entry
					end
				end
				mobs:Damage(target.id, if target == boss then 60 else 40, userId, "Breath")
			end
		end
	end
	assert(boss.dead, "boss không chết sau 8 phút")
	assert(downs > 0, "không ai ngất nên chưa thử được phần tỉnh lại")
	for phase = 1, 4 do
		assert(rages[phase], "thiếu pha " .. phase)
	end
	local item, event = s.count("BossEvent")
	assert(item >= 6)
	eq(event.kind, "Down")
	eq(#event.names, 4)
	for userId = 1, 4 do
		local profile = crew[userId].session.profile
		eq(profile.bossKills.MocTinh, 1)
		eq(profile.bossShards.MocTinh, 1)
		eq(profile.items.NhuaThieng, 1)
		assert(crew[userId].session.gold.Value > 0)
		eq(crew[userId].session.levelCap, nil)
	end
	s.run(3)
	assert(mobs:Get(boss.id), "còn 5 giây để diễn cảnh nở hoa")
	s.run(3)
	eq(mobs:Get(boss.id), nil)
	for _, entry in mobs:List() do
		assert(entry.kind ~= "GocTreMa" and entry.kind ~= "ReTroi", "còn sót " .. entry.kind)
	end
	print(`       hạ sau {steps} giây, {downs} lần ngất`)
	finish(s)
end)

kit.finish("story")
