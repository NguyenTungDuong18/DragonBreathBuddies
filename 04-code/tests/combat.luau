-- Chiến đấu phía server: chạy Main.server thật với remote giả. Chạy: tools/lune run tests/combat.luau [soak]
-- Canh: trọn vòng đánh - hạ - nhận thưởng, gian lận bị từ chối, ngưỡng thưởng, ngất, bộ nhớ và tốc độ AI.
local kit = require("./kit")
local lib = require("./server_lib")
local Vector3 = require("@lune/roblox").Vector3
local test, eq, near = kit.test, kit.eq, kit.near
local soak = require("@lune/process").args[1] == "soak"

local NAN = 0 / 0
-- Server mới, không quái, một người ở giữa trảng đầu tiên. spot là chỗ đứng (thân cách đất 3 stud).
local function world(element: string?, level: number?, stage: number?)
	local s = lib.start()
	local mobs = s.services.mobs
	for _, entry in mobs:List() do
		mobs:Remove(entry.id)
	end
	lib.skipRise(mobs)
	local c = s.layout.Clearings[1]
	local spot = Vector3.new(c.x, c.y + 3, c.z)
	local player, session = s.join(1, element or "Fire", spot, level or 1, stage)
	if (stage or 1) >= 2 then
		s.fire(player, "Mount", true) -- từ Thiếu niên phải ngồi trên rồng mới đánh được
	end
	return s, player, session, spot, mobs
end
-- Bia tập: vật thể đứng yên, máu tùy ý
local function dummy(s: any, at: any, hp: number?, level: number?): string
	return s.services.mobs:Spawn("GocTreMa", Vector3.new(at.X, s.layout.groundAt(at.X, at.Z), at.Z), level or 1, { hp = hp or 1e6 })
end
local function lost(s: any, id: string): number
	local b = s.services.mobs:Get(id).brain
	return b.hpMax - b.hp
end
local function finish(s: any)
	eq(#s.errors, 0, s.errors[1])
end

print("Trọn vòng")
test("vào game, phun Măng Tinh tới khi hạ, nhận đúng một lần thưởng, quái tan rồi xóa", function()
	local s, player, session, spot, mobs = world("Fire", 3)
	local id = mobs:Spawn("MangTinh", spot + Vector3.new(0, -3, -8), 3)
	local seconds = 0
	while mobs:Get(id) and not mobs:Get(id).dead and seconds < 15 do
		local b = mobs:Get(id).brain
		s.fire(player, "BreathStart", Vector3.new(b.x, b.y + 1, b.z)) -- giữ nút: hồi xong thì phun tiếp
		s.run(0.1)
		seconds += 0.1
	end
	assert(seconds >= 3 and seconds <= 6.5, `hạ sau {seconds} giây`)
	s.run(3)
	local n, reward = s.count("Reward", 1)
	eq(n, 1)
	assert(reward.xp > 0 and reward.gold > 0)
	eq(session.gold.Value, reward.gold)
	eq(session.main.xp, reward.xp)
	eq(player:GetAttribute("Xp"), reward.xp)
	eq((s.count("MobDown")), 1)
	assert(s.count("Hits", 1) > 5)
	eq(mobs:Get(id), nil)
	eq((s.count("BreathBegan")), 2) -- hạ trong hai lượt phun
	finish(s)
end)
test("lên cấp: báo LevelUp, có 3 điểm, cộng điểm tăng máu tối đa, tẩy được một lần miễn phí", function()
	local s, player, session = world("Ice", 1)
	s.services.growth:AddXp(1, session.main and 200 or 0)
	local n, up = s.count("LevelUp")
	eq(n, 1)
	eq(up.points, (session.main.level - 1) * 3)
	local before = player:GetAttribute("HpMax")
	s.fire(player, "SpendPoints", "d1", { hp = 3 })
	assert(player:GetAttribute("HpMax") > before)
	eq(player:GetAttribute("Points"), up.points - 3)
	for _, bad in { { hp = 1e9 }, { hp = -3, atk = 4 }, { hp = 0.5 }, { hp = NAN }, { hp = up.points }, "x", {} } do
		s.fire(player, "SpendPoints", "d1", bad)
		s.run(1)
	end
	eq(session.main.stats.hp, 3)
	s.fire(player, "ResetPoints", "d1")
	eq(session.main.stats.hp, 0)
	s.fire(player, "SpendPoints", "d1", { atk = 3 })
	s.run(1)
	s.fire(player, "ResetPoints", "d1")
	eq(session.main.stats.atk, 3, "lần hai cần Sương Quên")
	session.profile.items.SuongQuen = 1
	s.run(1)
	s.fire(player, "ResetPoints", "d1")
	eq(session.main.stats.atk, 0)
	eq(session.profile.items.SuongQuen, 0)
	finish(s)
end)

print("Phun hơi")
test("quái đang trồi từ đất thì miễn thương, không chiếm suất mục tiêu; trồi xong mới đánh được", function()
	local s, player, _, spot, mobs = world("Fire", 20, 2)
	mobs.Spawn = nil -- dùng bản thật, có lúc trồi
	local ids = {}
	for i = 1, 3 do
		ids[i] = mobs:Spawn("MangTinh", spot + Vector3.new(i - 2, -3, -8), 1, { hp = 1e6 })
	end
	local behind = dummy(s, spot + Vector3.new(0, 0, -16))
	mobs:Get(behind).brain.state = "Idle"
	s.fire(player, "SkillCast", 1, spot + Vector3.new(0, 0, -8))
	s.fire(player, "BreathStart", spot + Vector3.new(0, 0, -8))
	s.run(1)
	eq(lost(s, ids[1]) + lost(s, ids[2]) + lost(s, ids[3]), 0)
	assert(lost(s, behind) > 0, "con đã hiện đứng sau phải trúng")
	s.run(1)
	assert(lost(s, ids[1]) > 0, "trồi xong rồi mà vẫn miễn thương")
	finish(s)
end)
test("từ Thiếu niên: đứng dưới đất thì phun, chiêu đều bị từ chối Mount; lên rồng thì được; xuống giữa lúc phun thì tắt", function()
	local s, player, _, spot = world("Fire", 20, 2)
	local id = dummy(s, spot + Vector3.new(0, 0, -8))
	local aim = spot + Vector3.new(0, 0, -8)
	s.fire(player, "Mount", false)
	s.clear()
	s.fire(player, "BreathStart", aim)
	local n, denied = s.count("SkillDenied", 1)
	eq(n, 1)
	eq(denied.slot, 0)
	eq(denied.reason, "Mount")
	s.fire(player, "SkillCast", 1, aim)
	local _, second = s.count("SkillDenied", 1)
	eq(second.slot, 1)
	eq(second.reason, "Mount")
	eq(player:GetAttribute("Mana"), 100, "không trừ mana")
	s.run(0.5)
	eq(lost(s, id), 0)
	s.fire(player, "Mount", true)
	s.fire(player, "BreathStart", aim)
	s.run(0.5)
	assert(lost(s, id) > 0)
	s.fire(player, "Mount", false)
	s.run(0.1)
	eq(s.services.breath:IsActive(1), false)
	finish(s)
end)
test("phun tối đa 2,5 giây rồi nghỉ 1,6; nhả sớm nghỉ ít hơn; gửi sớm quá thì bị từ chối", function()
	local s, player, _, spot = world("Wind")
	local id = dummy(s, spot + Vector3.new(0, 0, -8))
	local aim = spot + Vector3.new(0, 0, -8)
	local began = s.clock
	s.fire(player, "BreathStart", aim)
	near(player:GetAttribute("BreathEndsAt"), began + 2.5, 0.01)
	s.run(2.4)
	eq(s.services.breath:IsActive(1), true)
	s.run(0.2)
	eq(s.services.breath:IsActive(1), false)
	near(player:GetAttribute("BreathReadyAt"), began + 4.1, 0.06)
	local dealt = lost(s, id)
	s.clear()
	s.fire(player, "BreathStart", aim)
	eq(s.services.breath:IsActive(1), false)
	eq((s.count("BreathEnded", 1)), 1) -- máy bấm sớm được báo tắt hơi
	s.run(1.4)
	eq(lost(s, id), dealt)
	s.fire(player, "BreathStart", aim) -- sớm hơn chưa tới 0,3 giây thì nhận, chờ đúng giờ mới ra nhịp
	eq(s.services.breath:IsActive(1), true)
	s.run(0.6)
	assert(lost(s, id) > dealt)
	s.fire(player, "BreathStop")
	near(player:GetAttribute("BreathReadyAt"), s.clock + 0.5, 0.25)
	finish(s)
end)
test("bấm nhả kiểu gì cũng không được lợi hơn giữ nút, và giữ nút ra đủ 10 mỗi giây", function()
	-- hold: mỗi lượt giữ bao lâu rồi nhả (0 = bấm nhả từng khung)
	local function dps(hold: number): number
		local s, player, _, spot = world("Wind")
		local id = dummy(s, spot + Vector3.new(0, 0, -8))
		local aim = spot + Vector3.new(0, 0, -8)
		local pressedAt = -10
		s.run(12.3, function()
			if s.services.breath:IsActive(1) then
				if s.clock - pressedAt >= hold then
					s.fire(player, "BreathStop")
				end
			elseif s.clock >= (player:GetAttribute("BreathReadyAt") or 0) then
				s.fire(player, "BreathStart", aim)
				pressedAt = s.clock
			end
		end)
		finish(s)
		return lost(s, id) / 12.3
	end
	local full = dps(9)
	near(full, 10, 0.6)
	for _, hold in { 0, 0.02, 0.21, 0.41, 0.61, 0.81, 1.01, 1.6 } do
		local got = dps(hold)
		assert(got <= full * 1.02, `giữ hết {full}, nhả sau {hold} giây được {got}`)
	end
end)
test("ngắm NaN, vô cực, quá xa, sai kiểu đều không gây sát thương và không lỗi", function()
	for _, aim in { Vector3.new(NAN, 0, 0), Vector3.new(math.huge, 0, 0), Vector3.new(1e9, 1e9, 1e9), "x", 5, false } do
		local s, player, _, spot = world()
		local id = dummy(s, spot + Vector3.new(0, 0, -8))
		s.fire(player, "BreathStart", aim)
		s.run(1)
		eq(lost(s, id), 0)
		s.fire(player, "BreathStop")
		s.fire(player, "BreathStart", spot + Vector3.new(0, 0, 8)) -- quay lưng lại rồi gửi số hỏng
		s.fire(player, "BreathAim", aim)
		s.run(1)
		eq(lost(s, id), 0)
		finish(s)
	end
end)
test("ngoài tầm, sau lưng, bay quá cao thì không trúng; tối đa 3 mục tiêu", function()
	local s, player, _, spot = world()
	local far = dummy(s, spot + Vector3.new(0, 0, -45))
	local behind = dummy(s, spot + Vector3.new(0, 0, 10))
	s.fire(player, "BreathStart", spot + Vector3.new(0, 0, -45))
	s.run(2)
	eq(lost(s, far) + lost(s, behind), 0)
	s.services.mobs:Remove(far)
	local ids = {}
	for i = 1, 5 do
		ids[i] = dummy(s, spot + Vector3.new(i - 3, 0, -10 - i))
	end
	s.run(0.2)
	local hit = 0
	for _, id in ids do
		hit += if lost(s, id) > 0 then 1 else 0
	end
	eq(hit, 3)
	s.run(3) -- cho đốt tắt
	local before = lost(s, ids[1])
	s.at(player, spot + Vector3.new(0, 60, 0))
	s.run(3)
	local burnt = lost(s, ids[1]) - before
	s.run(2)
	eq(lost(s, ids[1]) - before, burnt)
	finish(s)
end)

print("Chiêu")
local function cast(s: any, player: any, slot: any, aim: any): string
	s.clear()
	s.fire(player, "SkillCast", slot, aim)
	local n, denied = s.count("SkillDenied", 1)
	return if n > 0 then denied.reason else (if s.count("SkillFired") > 0 then "ok" else "im")
end
test("hồi chiêu, mana, giai đoạn, ngất, trói, số hỏng: từ chối và không trừ mana", function()
	local s, player, session, spot = world("Fire")
	local ahead = spot + Vector3.new(0, 0, -20)
	eq(cast(s, player, 1, ahead), "ok")
	eq(player:GetAttribute("Mana"), 80)
	near(player:GetAttribute("Skill1ReadyAt"), s.clock + 6)
	eq(cast(s, player, 1, ahead), "Cooldown")
	eq(cast(s, player, 2, ahead), "Locked")
	s.run(6.1)
	local f = s.services.combat:Get(1)
	for _, bad in { Vector3.new(NAN, 0, 0), Vector3.new(1e6, 0, 0), "x", 7 } do
		eq(cast(s, player, 1, bad), "Locked")
		s.run(0.3)
	end
	for _, slot in { 0, 3, 1.5, "1", NAN } do
		eq(cast(s, player, slot, ahead), "im")
		s.run(0.3)
	end
	eq(f.mana, f.manaMax)
	f.mana = 19
	eq(cast(s, player, 1, ahead), "Mana")
	f.mana = 100
	s.services.combat:Stun(1, 2, s.clock)
	eq(cast(s, player, 1, ahead), "Down")
	s.services.combat:Unstun(1)
	session.main.stage = 2
	eq(cast(s, player, 2, ahead), "ok")
	s.services.combat:DamagePlayer(1, 1e9, nil, "Test", s.clock)
	eq(cast(s, player, 1, ahead), "Down")
	s.fire(player, "BreathStart", ahead)
	eq(s.services.breath:IsActive(1), false)
	finish(s)
end)
test("bấm dồn 1000 lần chỉ ra một chiêu", function()
	local s, player, _, spot = world("Storm")
	for _ = 1, 1000 do
		s.fire(player, "SkillCast", 1, spot + Vector3.new(0, 0, -9))
	end
	eq((s.count("SkillFired")), 1)
	assert(s.count("SkillDenied") <= 12)
	finish(s)
end)
test("Cầu Lửa: nổ ở quái đầu tiên, không có quái thì nổ ở điểm ngắm; trúng sau khi cầu bay tới", function()
	local s, player, _, spot = world("Fire")
	local aim = spot + Vector3.new(0, 0, -20)
	local beside, beyond = dummy(s, aim + Vector3.new(6, 0, 0)), dummy(s, spot + Vector3.new(0, 0, -45))
	eq(cast(s, player, 1, aim), "ok")
	s.run(0.3) -- tụ 0,16 + bay 20/90 = 0,38 giây
	eq(lost(s, beside), 0)
	s.run(0.2)
	assert(lost(s, beside) > 0)
	eq(lost(s, beyond), 0)
	s.run(6)
	local first = dummy(s, spot + Vector3.new(0, 0, -10))
	s.clear()
	s.fire(player, "SkillCast", 1, spot + Vector3.new(0, 0, -45))
	local _, fired = s.count("SkillFired")
	eq(fired.targets[1], first)
	near(fired.aim.Z, spot.Z - 10, 0.01)
	s.run(1)
	assert(lost(s, first) > 0)
	eq(lost(s, beyond), 0)
	finish(s)
end)
test("Bão Cuốn nổi đúng điểm ngắm, hút quái vào; Sấm Bước nhảy đúng quãng, không bị kéo về", function()
	local s, player, _, spot, mobs = world("Wind", 20, 2)
	local id = mobs:Spawn("MangTinh", spot + Vector3.new(9, -3, -12), 1, { hp = 1e6 })
	eq(cast(s, player, 2, spot + Vector3.new(0, 0, -12)), "ok")
	s.run(2.5)
	local b = mobs:Get(id).brain
	assert(math.abs(b.x - spot.X) + math.abs(b.z - spot.Z + 12) < 7, "chưa bị hút")
	assert(lost(s, id) > 0)
	near(player.Character.HumanoidRootPart.Position.Z, spot.Z - 12, 0.5)
	finish(s)

	s, player, _, spot = world("Storm", 20, 2)
	local a, z = dummy(s, spot + Vector3.new(5, 0, 0)), dummy(s, spot + Vector3.new(5, 0, -20))
	eq(cast(s, player, 2, spot + Vector3.new(0, 0, -20)), "ok")
	s.run(3)
	near(player.Character.HumanoidRootPart.Position.Z, spot.Z - 20, 0.5)
	assert(lost(s, a) > 0 and lost(s, z) > 0)
	s.run(14)
	eq(cast(s, player, 2, spot + Vector3.new(0, 0, -300)), "ok")
	s.run(0.3)
	near(player.Character.HumanoidRootPart.Position.Z, spot.Z - 50, 1) -- tầm tối đa 30
	finish(s)
end)
test("Giáo Băng làm chậm, Vườn Băng đóng băng quái thường nhưng boss chỉ chậm; Tia Xích đúng 4 con", function()
	local s, player, _, spot, mobs = world("Ice", 20, 2)
	local id = mobs:Spawn("MangTinh", spot + Vector3.new(0, -3, -8), 1, { hp = 1e6 })
	local boss = mobs:Spawn("MocTinh", spot + Vector3.new(0, -3, 14), 20)
	eq(cast(s, player, 1, spot + Vector3.new(0, 0, -8)), "ok")
	s.run(0.5)
	assert(mobs:Get(id).brain.slowUntil > s.clock)
	eq(cast(s, player, 2, spot), "ok")
	s.run(0.5)
	assert(mobs:Get(id).brain.frozenUntil > s.clock)
	eq(mobs:Get(boss).brain.frozenUntil, 0)
	assert(mobs:Get(boss).brain.slowUntil > s.clock)
	finish(s)

	s, player, _, spot = world("Storm")
	local ids = {}
	for i = 1, 6 do
		ids[i] = dummy(s, spot + Vector3.new(0, 0, -8 * i))
	end
	s.fire(player, "SkillCast", 1, spot + Vector3.new(0, 0, -8))
	local _, fired = s.count("SkillFired")
	eq(#fired.targets, 4)
	s.run(1)
	for i, target in ids do
		eq(lost(s, target) > 0, i <= 4)
	end
	finish(s)
end)

print("Thưởng")
test("ngưỡng 20%: đủ thì nhận trọn, thiếu thì không; tối đa 5 người; không nhận hai lần", function()
	local s, player, _, spot, mobs = world("Fire", 5)
	for userId = 2, 7 do
		s.join(userId, "Ice", spot, 5)
	end
	local id = mobs:Spawn("MangTinh", spot, 5)
	local hp = mobs:Get(id).brain.hpMax
	mobs:Damage(id, hp * 0.19, 2, "Skill")
	mobs:Damage(id, hp * 0.2, 3, "Skill")
	mobs:Damage(id, 1e9, 1, "Skill")
	eq(mobs:Damage(id, 1e9, 1, "Skill"), 0)
	s.run(2)
	eq((s.count("Reward", 1)), 1)
	eq((s.count("Reward", 2)), 0)
	eq((s.count("Reward", 3)), 1)
	local _, a = s.count("Reward", 1)
	local _, b = s.count("Reward", 3)
	eq(a.xp, b.xp) -- không chia
	-- tinh anh ngưỡng 10%: 7 người đều đủ, chỉ 5 người nhiều nhất nhận
	s.clear()
	id = mobs:Spawn("TreTramDot", spot, 5)
	hp = mobs:Get(id).brain.hpMax
	for userId = 1, 7 do
		mobs:Damage(id, hp * (0.1 + userId * 0.01), userId, "Skill")
	end
	mobs:Damage(id, 1e9, nil, "Skill")
	eq((s.count("Reward")), 5)
	eq((s.count("Reward", 1)), 0)
	eq((s.count("Reward", 7)), 1)
	eq(player.UserId, 1)
	finish(s)
end)
test("quái hồi máu thì phần đã gây bị trừ; treo máy thì không có thưởng", function()
	local s, player, _, spot, mobs = world("Fire", 5)
	s.join(2, "Ice", spot, 5)
	local id = mobs:Spawn("MangTinh", spot, 5)
	local hp = mobs:Get(id).brain.hpMax
	mobs:Damage(id, hp * 0.25, 2, "Skill")
	mobs:Heal(id, hp * 0.1)
	near(mobs:Contributions(id)[2], hp * 0.15, 1e-6)
	-- về chỗ vừa đi vừa hồi cũng trừ
	local b = mobs:Get(id).brain
	b.x += 65
	s.run(1.5)
	eq(b.leashing, true)
	assert(mobs:Contributions(id)[2] < hp * 0.05, "về chỗ hồi máu mà không trừ đóng góp")
	player:SetAttribute("Idle", true)
	mobs:Damage(id, 1e9, 1, "Skill")
	eq((s.count("Reward")), 0)
	finish(s)
end)
test("chênh cấp: quái hơn 10 cấp nhận 43%, quái kém 10 cấp cho 30% kinh nghiệm", function()
	local function hit(level: number, mobLevel: number): number
		local s, player, session, spot = world("Wind", level)
		local id = dummy(s, spot + Vector3.new(0, 0, -8), 1e6, mobLevel)
		s.fire(player, "BreathStart", spot + Vector3.new(0, 0, -8))
		s.run(2)
		return lost(s, id) / session.power
	end
	near(hit(5, 15) / hit(5, 5), 0.92 ^ 10, 0.02)
	near(hit(15, 5) / hit(5, 5), 1, 0.02)
	local s, _, _, spot, mobs = world("Fire", 15)
	mobs:Damage(mobs:Spawn("MangTinh", spot, 5), 1e9, 1, "Skill")
	local _, low = s.count("Reward", 1)
	near(low.xp, math.floor(s.Config.Mobs.MangTinh.xp * 1.05 ^ 4 * 0.3 + 0.5), 1)
	finish(s)
end)

print("Quái")
test("số con cùng ra đòn theo cấp: dưới 5 là 1, dưới 11 là 2, còn lại 3; dưới 5 chỉ 2 con kéo tới", function()
	for level, limit in { [1] = 1, [4] = 1, [5] = 2, [10] = 2, [11] = 3, [20] = 3 } do
	local s, player, _, spot, mobs = world("Fire", level)
	s.services.combat:SetImmune(1, 1e4, s.clock)
	for i = 1, 10 do
		mobs:Spawn("MangTinh", spot + Vector3.new(math.cos(i * 0.63) * 12, -3, math.sin(i * 0.63) * 12), 5) -- vòng 12 stud: vừa 10 con cỡ mới (bán kính 2,85), không chồng sẵn từ đầu
	end
	local most, any, chasing = 0, 0, 0
	s.run(20, function()
		local busy, chase = 0, 0
		for _, entry in mobs:List() do
			local state = entry.brain.state
			busy += if state == "Windup" or state == "Attack" then 1 else 0
			chase += if entry.brain.target then 1 else 0
		end
		chasing = math.max(chasing, chase)
		most = math.max(most, busy)
		any += busy
	end)
	eq(most, limit)
	eq(chasing, if level < 5 then 2 elseif level < 11 then 4 else 10)
	assert(any > 60)
	eq(player.UserId, 1)
	finish(s)
	end
end)
test("quái không chồng lên nhau, không đứng đè lên người, vây thành vòng", function()
	local s, player, _, spot, mobs = world("Fire", 20)
	s.services.combat:SetImmune(1, 1e4, s.clock)
	for i = 1, 6 do
		mobs:Spawn("MangTinh", spot + Vector3.new(-14 + i * 0.1, -3, 8), 5) -- cùng một chỗ, cùng một phía
	end
	s.run(6)
	local worst, closest, tight, pairsSeen = math.huge, math.huge, 0, 0
	s.run(6, function()
		local list = mobs:List()
		for i, one in list do
			local a = one.brain
			closest = math.min(closest, math.sqrt((a.x - spot.X) ^ 2 + (a.z - spot.Z) ^ 2) - a.def.radius)
			for j = i + 1, #list do
				local b = list[j].brain
				local ratio = math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2) / (a.def.radius + b.def.radius)
				worst = math.min(worst, ratio)
				tight += if ratio < 0.9 then 1 else 0 -- lẹm 0,3 stud thì mắt không thấy
				pairsSeen += 1
			end
		end
	end)
	assert(worst > 0.8, `hai con sát nhau {worst} lần tổng bán kính`) -- lúc đang lách qua nhau
	assert(tight / pairsSeen < 0.05, `{tight / pairsSeen} số cặp chồng nhau`)
	assert(closest > 1.2, `cách người {closest} stud`)
	eq(player.UserId, 1)
	finish(s)
end)
test("cấp 1 dịch chuyển tới từng cổng rồi đứng yên 60 giây: không mất máu, không con nào vào vùng an toàn", function()
	for _, place in { "BiaRung", "SuoiDomDom", "RungSau" } do
		local s = lib.start()
		local player = s.join(1, "Fire", Vector3.new(0, 4, 20), 1)
		s.fire(player, "Travel", place)
		local gate = s.layout.Gates[place]
		s.run(60, function()
			for _, entry in s.services.mobs:List() do
				local b = entry.brain
				assert((b.x - gate.x) ^ 2 + (b.z - gate.z) ^ 2 > 25 ^ 2, entry.kind .. " vào vùng an toàn")
			end
		end)
		eq(player:GetAttribute("Hp"), 100)
		finish(s)
	end
end)
test("bản đồ đảo: dịch chuyển tới đủ 7 đảo; rơi xuống biển xa bờ thì lên đảo gần nhất, gần bờ thì về chỗ khô cũ", function()
	local L = require("../src/shared/WorldLayout")
	local s = lib.start()
	local player = s.join(1, "Fire", Vector3.new(0, 4, 20), 1)
	local function where()
		local at = player.Character:GetPivot().Position
		local isle = L.islandAt(at.X, at.Z)
		return isle and isle.id, at
	end
	for _, i in L.Islands do
		if L.Arrivals[i.id] then
			s.fire(player, "Travel", i.id)
			s.run(1)
			eq((where()), i.id)
		end
	end
	for id, sea in { HoaLu = Vector3.new(0, -5, 1250), RungTre = Vector3.new(1300, -5, 1000), ThapCham = Vector3.new(2450, -5, 100) } do
		s.fire(player, "Travel", "HaiDang") -- chỗ khô gần nhất ở tận Mũi Rồng
		s.run(1)
		s.at(player, sea)
		s.run(2)
		eq((where()), id)
	end
	s.fire(player, "Travel", "Plaza")
	s.run(1)
	local _, dry = where()
	s.at(player, Vector3.new(130, -5, 20))
	s.run(2)
	local isle, back = where()
	eq(isle, "Sanh")
	assert((back - dry).Magnitude < 60, "gần bờ mà bị đưa đi xa")
	finish(s)
end)
test("bị hạ rồi: quái về chỗ và hồi đầy; tỉnh lại đứng yên thì không bị vây tiếp", function()
	local s = lib.start()
	local c = s.layout.Clearings[1]
	local player = s.join(1, "Fire", Vector3.new(c.x, c.y + 3, c.z), 1)
	local first = true
	s.run(90, function()
		if first and s.count("PlayerHit", 1) > 0 then
			first = false
			for _, entry in s.services.mobs:Nearby(c.x, c.z, 40) do
				s.services.mobs:Damage(entry.entry.id, 5, nil, "Skill")
			end
		end
	end)
	eq((s.count("PlayerDown")), 1)
	local _, down = s.count("PlayerDown")
	eq(down.by, "MangTinh") -- tên loại, không phải id
	eq(player:GetAttribute("Hp"), 100)
	for _, near in s.services.mobs:Nearby(c.x, c.z, 40) do
		local b = near.entry.brain
		eq(b.hp, b.hpMax)
		assert(math.sqrt((b.x - b.homeX) ^ 2 + (b.z - b.homeZ) ^ 2) < 12, "chưa về chỗ")
	end
	finish(s)
end)
test("miễn thương 3 giây khi tới nơi, mất ngay khi ra đòn", function()
	local s, player, _, spot = world("Fire", 1)
	local combat = s.services.combat
	combat:Grace(1, s.clock)
	s.run(2.8)
	eq(combat:DamagePlayer(1, 5, nil, "Test", s.clock), 0)
	s.run(0.4)
	eq(combat:DamagePlayer(1, 5, nil, "Test", s.clock), 5)
	combat:Grace(1, s.clock)
	s.fire(player, "SkillCast", 1, spot + Vector3.new(0, 0, -9))
	eq(combat:DamagePlayer(1, 5, nil, "Test", s.clock), 5)
	finish(s)
end)
test("cấp quái theo đúng bản đồ; con gần cổng Bìa Rừng nhất chỉ cấp 1-2", function()
	local s = lib.start()
	local mobs, gate = s.services.mobs, s.layout.Gates.BiaRung
	local best, level = math.huge, 0
	for _, entry in mobs:List() do
		local row = mobs.rows[entry.slot]
		assert(entry.level >= row.low and entry.level <= row.high)
		local d = (entry.brain.x - gate.x) ^ 2 + (entry.brain.z - gate.z) ^ 2
		if d < best then
			best, level = d, entry.level
		end
	end
	assert(level <= 2 and best > 35 ^ 2)
end)
test("đòn báo trước khớp lúc trúng: đứng yên thì trúng đúng hitAt, bước ra khỏi vệt thì không", function()
	for _, kind in { "MangTinh", "CuMoc", "TreGay", "TreTramDot" } do
		for _, dodge in { false, true } do
			local s, player, _, spot, mobs = world("Fire", 20)
			mobs:Spawn(kind, spot + Vector3.new(0, -3, -9), 1)
			local act
			s.run(8, function()
				if not act and s.count("MobAct") > 0 then
					act = select(2, s.count("MobAct"))
					if dodge then
						s.at(player, spot + Vector3.new(40, 0, 0))
					end
				end
				if s.count("PlayerHit") > 0 and act and not act.seen then
					act.seen = s.clock
				end
			end)
			assert(act, kind .. " không đánh")
			assert(act.hitAt - act.at >= 0.5, "báo trước quá ngắn")
			if dodge then
				assert(not act.seen or act.seen > act.hitAt + 1, kind .. ": đã né mà vẫn trúng")
			else
				assert(act.seen, kind .. ": đứng yên mà không trúng")
				near(act.seen, act.hitAt, 0.15)
				eq(act.act, "Attack") -- kể cả vòng quật của Tre Trăm Đốt: Shoot chỉ dành cho đòn bắn
				if kind == "TreTramDot" then
					eq(act.shape, "Circle")
					near(act.range, 16)
					near(act.origin.Z, spot.Z - 9, 3) -- tâm ở con quái, không phải ở người
				end
			end
			finish(s)
		end
	end
end)
test("đứng ở cổng vùng: không đánh thì quái bỏ qua, đánh rồi thì quái đánh lại", function()
	local s, player, _, _, mobs = world("Fire", 1)
	local gate = s.layout.Gates.BiaRung
	local at = Vector3.new(gate.x, gate.y + 3, gate.z)
	s.at(player, at)
	local id = mobs:Spawn("MangTinh", at + Vector3.new(6, -3, 6), 1, { hp = 1e6 })
	s.run(20)
	eq((s.count("MobAct")), 0)
	local b = mobs:Get(id).brain
	s.fire(player, "SkillCast", 1, Vector3.new(b.x, b.y + 1, b.z))
	s.run(8)
	assert(s.count("PlayerHit", 1) > 0)
	finish(s)
end)
test("bay cao hơn 25 stud: mọi loại quái bắn trả (Shoot, vệt tròn dưới chân), trúng đúng hitAt; bay thấp thì đánh thường", function()
	for _, kind in { "MangTinh", "CuMoc", "TreGay", "TreTramDot" } do
		for _, height in { 40, 10 } do
			local s, _, _, spot, mobs = world("Fire", 20)
			s.at(s.players[1], spot + Vector3.new(0, height, 0))
			mobs:Spawn(kind, spot + Vector3.new(0, -3, -9), 1)
			local seen
			s.run(6, function()
				seen = seen or (s.count("PlayerHit") > 0 and s.clock or nil)
			end)
			local n, act = s.count("MobAct")
			assert(n > 0, kind .. " không đánh")
			eq(act.act, if height == 40 then "Shoot" else "Attack")
			if height == 40 then
				eq(act.shape, "Circle")
				near(act.origin.X, spot.X, 0.01)
				assert(seen, kind .. " bắn không trúng người đứng yên trên cao")
			end
			finish(s)
		end
	end
end)
test("quái sinh đủ theo BambooLayout, chết thì sinh lại, đi xa chỗ thì về, không ra chỗ cấm", function()
	local s = lib.start()
	local mobs, total = s.services.mobs, 0
	for _, row in s.layout.Spawns do
		total += row.count
	end
	eq(mobs.count, total)
	local c = s.layout.Clearings[3]
	s.join(1, "Fire", Vector3.new(c.x, c.y + 3, c.z), 5)
	s.services.combat:SetImmune(1, 1e4, s.clock)
	local slotted = mobs:List()[1]
	slotted.brain.state = "Idle"
	mobs:Damage(slotted.id, 1e9, nil, "Skill")
	s.run(2)
	eq(mobs.count, total - 1)
	s.run(45)
	eq(mobs.count, total)
	for _, entry in mobs:List() do
		assert(mobs.env.walkable(entry.brain.x, entry.brain.z), entry.kind .. " đứng chỗ cấm")
		near(entry.brain.y - (entry.brain.def.fly or 0), s.layout.groundAt(entry.brain.x, entry.brain.z), 0.4)
	end
	finish(s)
end)
-- Trảng thứ hai của Bìa Rừng: hạ hết quái của một hàng, gọi watch(quái mới, giây) mỗi lần có con mọc lại
local function respawnScene(place: (any) -> { any }, watch: ((any, number) -> ())?)
	local s = lib.start()
	local mobs = s.services.mobs
	local index, row = nil, nil
	for i, r in mobs.rows do
		if r.kind == "MangTinh" and r.radius > 30 then
			index, row = i, r
			break
		end
	end
	for i, spot in place(row) do
		s.join(i, "Fire", Vector3.new(spot[1], s.layout.groundAt(spot[1], spot[2]) + 3, spot[2]), 5)
		s.services.combat:SetImmune(i, 1e4, s.clock)
	end
	local old
	for _, entry in mobs:List() do
		if entry.slot == index then
			old = entry
		end
	end
	old.brain.state = "Idle"
	mobs:Damage(old.id, 1e9, nil, "Skill")
	local from, born = s.clock, nil
	s.run(30, function()
		for _, entry in mobs:List() do
			if not born and entry.slot == index and entry ~= old then
				born = { x = entry.brain.homeX, z = entry.brain.homeZ, after = s.clock - from }
			end
		end
	end)
	finish(s)
	return born, row
end
test("mọc lại: sau 12-18 giây, cách người chơi từ 25 stud, vẫn trong trảng", function()
	for _ = 1, 12 do
		local spot
		local born, row = respawnScene(function(r)
			spot = { r.x + 15, r.z }
			return { spot }
		end)
		assert(born, "không mọc lại")
		assert(born.after >= 12 and born.after <= 18 + 8 + 0.3, `mọc sau {born.after} giây`)
		local d = math.sqrt((born.x - spot[1]) ^ 2 + (born.z - spot[2]) ^ 2)
		assert(d >= 25, `mọc cách người {d} stud`)
		assert(math.sqrt((born.x - row.x) ^ 2 + (born.z - row.z) ^ 2) <= row.radius + 0.01, "ra ngoài trảng")
	end
end)
test("mọc lại: người đứng kín trảng thì đợi thêm 8 giây rồi vẫn mọc, ở chỗ xa người", function()
	local total = 0
	for _ = 1, 8 do
		local spots
		local born = respawnScene(function(r)
			spots = { { r.x, r.z } }
			for i = 0, 5 do
				table.insert(spots, { r.x + math.cos(i * math.pi / 3) * 28, r.z + math.sin(i * math.pi / 3) * 28 })
			end
			return spots
		end)
		assert(born, "khu bị thiếu quái")
		assert(born.after >= 12 + 8 and born.after <= 18 + 8 + 0.3, `mọc sau {born.after} giây`)
		local best = math.huge
		for _, p in spots do
			best = math.min(best, math.sqrt((born.x - p[1]) ^ 2 + (born.z - p[2]) ^ 2))
		end
		total += best
	end
	assert(total / 8 > 13, `trung bình chỉ cách người {total / 8} stud: không chọn chỗ xa nhất`)
end)
test("hạ sạch mọi khu rồi chờ: đủ lại đúng số từng loại", function()
	local s = lib.start()
	local mobs = s.services.mobs
	local c = s.layout.Clearings[3]
	s.join(1, "Fire", Vector3.new(c.x, c.y + 3, c.z), 5)
	s.services.combat:SetImmune(1, 1e4, s.clock)
	local function census(): { [string]: number }
		local n = {}
		for _, entry in mobs:List() do
			if not entry.dead then
				n[entry.kind] = (n[entry.kind] or 0) + 1
			end
		end
		return n
	end
	local before = census()
	for _, entry in mobs:List() do
		entry.brain.state = "Idle"
		mobs:Damage(entry.id, 1e9, nil, "Skill")
	end
	s.run(11)
	eq(next(census()), nil, "mọc lại sớm hơn 12 giây")
	s.run(18 + 8 - 11 + 1)
	local mid = census()
	eq(mid.MangTinh, before.MangTinh)
	eq(mid.CuMoc, before.CuMoc)
	eq(mid.TreGay, before.TreGay)
	eq(mid.TreTramDot, nil, "tinh anh mọc lại sớm hơn 60 giây")
	s.run(75)
	eq(census().TreTramDot, before.TreTramDot)
	eq(mobs.count, before.MangTinh + before.CuMoc + before.TreGay + before.TreTramDot)
	finish(s)
end)
test("hạ quái giữa vòng lặp mà có người nghe sinh thêm quái thì không lỗi", function()
	local s, _, _, spot, mobs = world("Fire", 20)
	mobs:OnDown(function(entry: any)
		if entry.kind == "MangTinh" then
			for _ = 1, 8 do
				mobs:Spawn("GocTreMa", spot, 1)
			end
		end
	end)
	for _ = 1, 5 do
		local id = mobs:Spawn("MangTinh", spot, 1, { hp = 5 })
		mobs:Burn(id, 1, 1000, 2, s.clock)
	end
	s.run(1)
	eq(#mobs:List(), 5 * 8 + 5)
	finish(s)
end)

print("Người chơi")
test("ngất: mọi thứ dừng, tỉnh sau 8 giây ở cổng vùng, nhìn vào khu, không bị kéo về", function()
	local s, player, session, spot = world("Fire", 20, 2)
	s.run(0.2)
	s.fire(player, "Mount", true)
	eq(player:GetAttribute("Mounted"), true)
	s.fire(player, "BreathStart", spot + Vector3.new(0, 0, -9))
	s.services.combat:DamagePlayer(1, 1e9, nil, "Test", s.clock)
	eq((s.count("PlayerDown")), 1)
	eq(player:GetAttribute("Mounted"), false)
	eq(s.services.breath:IsActive(1), false)
	eq(s.services.combat:DamagePlayer(1, 5, nil, "Test", s.clock), 0)
	s.fire(player, "Travel", "Plaza")
	near(player.Character.HumanoidRootPart.Position.X, spot.X)
	s.run(7.8)
	eq(player:GetAttribute("Hp"), 0)
	s.run(2)
	eq(player:GetAttribute("Hp"), player:GetAttribute("HpMax"))
	eq(player:GetAttribute("DownUntil"), nil)
	local gate = s.layout.Gates.BiaRung
	local cf = player.Character.HumanoidRootPart.CFrame
	near(cf.Position.X, gate.x, 0.01)
	near(cf.Position.Z, gate.z, 0.01)
	assert(cf.LookVector:Dot(Vector3.new(math.sin(gate.yaw), 0, math.cos(gate.yaw))) > 0.99, "nhìn ngược cổng")
	eq(session.gold.Value, 0)
	finish(s)
end)
test("máu hồi khi 5 giây không đánh; vừa đánh thì không Travel được, nghỉ rồi thì được", function()
	local s, player, _, spot = world("Fire", 5)
	local combat = s.services.combat
	combat:DamagePlayer(1, 50, nil, "Test", s.clock)
	local hurt = player:GetAttribute("Hp")
	s.fire(player, "Travel", "SuoiDomDom")
	eq((s.count("Notice", 1)), 1)
	s.run(4.8)
	eq(player:GetAttribute("Hp"), hurt)
	s.run(3)
	assert(player:GetAttribute("Hp") > hurt)
	s.fire(player, "Travel", "KhongCo")
	near(player.Character.HumanoidRootPart.Position.X, spot.X)
	s.fire(player, "Travel", "SuoiDomDom")
	near(player.Character.HumanoidRootPart.Position.X, s.layout.Gates.SuoiDomDom.x, 0.01)
	s.run(1)
	eq(player:GetAttribute("Area"), "SuoiDomDom")
	finish(s)
end)
test("đổi rồng chính: rồng phụ lên làm chính thì ô phụ trống; chọn rồng cấp 1 thì vẫn cấp 1; không thả được rồng phụ", function()
	local s, player, session = world("Fire", 48, 2)
	local baby = table.clone(session.main)
	baby.id, baby.species, baby.level, baby.stage = "d2", "IceCommon", 1, 1
	baby.xp = 5
	baby.stats = { hp = 0, atk = 0, skill = 0, mana = 0 }
	local twin = table.clone(baby)
	twin.id = "d3"
	table.insert(session.profile.dragons, baby)
	table.insert(session.profile.dragons, twin)
	session.profile.companionId = "d2"
	s.fire(player, "ReleaseDragon", "d2")
	eq(#session.profile.dragons, 3)
	s.fire(player, "SelectDragon", "d2")
	eq(session.main.id, "d2")
	eq(session.profile.companionId, nil)
	eq(session.main.level, 1)
	eq(session.main.xp, 5)
	eq(player:GetAttribute("Element"), "Ice")
	finish(s)
end)
test("cài đặt: khóa lạ và giá trị hỏng bị bỏ, khóa đúng được giữ", function()
	local s, player, session = world()
	s.fire(player, "SaveSettings", { quality = "Potato", volSfx = NAN, la = 1, shadows = "x", particles = 9 })
	eq(session.profile.settings.quality, "Potato")
	eq(session.profile.settings.particles, 1)
	eq(session.profile.settings.volSfx, nil)
	eq(session.profile.settings.la, nil)
	eq(session.profile.settings.shadows, nil)
	finish(s)
end)

print("Tốc độ và bộ nhớ")
local function crowd(people: number): (any, { any })
	local s = lib.start()
	s.quiet = true
	local list = {}
	local elements = { "Fire", "Ice", "Storm", "Wind" }
	for i = 1, people do
		local c = s.layout.Clearings[(i - 1) % #s.layout.Clearings + 1]
		list[i] = s.join(i, elements[i % 4 + 1], Vector3.new(c.x, c.y + 3, c.z), 12, 2)
	end
	return s, list
end
test("một nhịp MobService với 54+ quái và 16 người dưới 1,5 ms", function()
	local s = crowd(16)
	local mobs = s.services.mobs
	for i = 1, 16 do
		s.services.combat:SetImmune(i, 1e6, s.clock) -- ngất hết thì quái đứng im, đo ra số đẹp giả
	end
	while mobs.count < 60 do
		local c = s.layout.Clearings[1]
		mobs:Spawn("MangTinh", Vector3.new(c.x, c.y, c.z), 5)
	end
	s.run(5)
	-- Máy chung nhiều đội nên giờ đo nhiễu tới 2-3 lần: đo từng đợt 60 nhịp, lấy trung vị của đợt ít bị chen nhất, tối đa 40 đợt
	-- Mỗi nhịp kèm một phép tính cố định: phép tính chậm hơn lúc nhanh nhất mấy lần thì máy đang bận bấy nhiêu lần
	local best, all, quiet = math.huge, {}, math.huge
	for round = 1, 40 do
		if round > 10 and best < 1.5 then
			break
		end
		local times, load = {}, {}
		for i = 1, 60 do
			local from, sum = os.clock(), 0
			for k = 1, 4000 do
				sum += math.sqrt(k)
			end
			load[i] = os.clock() - from + sum * 0
			quiet = math.min(quiet, load[i])
			s.clock += 0.1
			local t = os.clock()
			mobs:Step(s.clock)
			times[i] = (os.clock() - t) * 1000
			table.insert(all, times[i])
		end
		table.sort(times)
		table.sort(load)
		best = math.min(best, times[30] / (load[30] / quiet))
		s.run(5)
	end
	table.sort(all)
	print(string.format("       trung vị quy về máy rảnh %.3f ms, đo thô %.3f ms, %d quái", best, all[#all // 2], mobs.count))
	eq(#mobs.targets, 16)
	assert(best < 1.5)
	finish(s)
end)
-- Số mục còn giữ được từ các service. Rò rỉ là số này tăng mãi; gcinfo thì nhảy theo lúc dọn rác nên không dùng.
local function weigh(root: any): number
	local seen, n = {}, 0
	local function go(t: any)
		if not seen[t] then
			seen[t] = true
			for k, v in t do
				n += 1
				if type(k) == "table" then
					go(k)
				end
				if type(v) == "table" then
					go(v)
				end
			end
		end
	end
	go(root)
	return n
end
test(if soak then "30 phút, 16 người đánh và ra vào: bộ nhớ không tăng dần" else "3 phút, 16 người đánh và ra vào: không lỗi, không để sót trạng thái", function()
	local s, list = crowd(16)
	local minutes = if soak then 30 else 3
	local marks = {}
	local nextId = 100
	for minute = 1, minutes do
		s.run(60, function()
			local player = list[math.random(#list)]
			local position = player.Character.HumanoidRootPart.Position
			local target = s.services.mobs:Nearby(position.X, position.Z, 40)[1]
			local aim = if target then Vector3.new(target.entry.brain.x, position.Y, target.entry.brain.z) else position + Vector3.new(0, 0, -10)
			s.fire(player, "BreathStart", aim)
			s.fire(player, "SkillCast", math.random(2), aim)
		end)
		local old = table.remove(list, 1)
		s.leave(old)
		nextId += 1
		local c = s.layout.Clearings[minute % 15 + 1]
		table.insert(list, (s.join(nextId, "Fire", Vector3.new(c.x, c.y + 3, c.z), 12, 2)))
		if soak and (minute == 6 or minute == 30) then
			s.run(100) -- nghỉ tay cho quái sinh lại đủ (tinh anh 60-90 giây), không thì số mục đổi theo số quái còn sống
			marks[minute] = weigh(s.services)
		end
	end
	local function size(t: any): number
		local n = 0
		for _ in t do
			n += 1
		end
		return n
	end
	local v = s.services
	assert(size(v.mobs.attackers) <= 16 and size(v.combat.fighters) == 16 and size(v.breath.readyAt) <= 16 and size(v.breath.streams) <= 16)
	for _, entry in v.mobs:List() do
		for userId in entry.contrib.by do
			assert(v.players:Get(userId), "giữ đóng góp của người đã rời")
		end
	end
	assert(#v.skills.pending < 200 and #v.skills.zones <= 16, `còn {#v.skills.pending} việc chờ`)
	if soak then
		local early, late = marks[6], marks[30]
		print(string.format("       số mục giữ lại sau 6 phút: %d, sau 30 phút: %d", early, late))
		assert(late < early * 1.03, "bộ nhớ tăng dần")
	end
	finish(s)
end)
kit.finish("combat")
