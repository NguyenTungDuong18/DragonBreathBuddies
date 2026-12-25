-- tools/lune run tests/clientcombat.luau : kiểm tra phần tính thuần của combat client (src/client/Combat/Rules.luau).
-- Ngắm, đệm phím, nội suy quái, trần rung camera, trần khựng, trần chớp, gộp số sát thương, viền đỏ.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3

local Rules = luau.load(luau.compile(fs.readFile("src/client/Combat/Rules.luau")), {
	environment = { Vector3 = Vector3, math = math, table = table },
	debugName = "Rules",
})()

local passed, failed = 0, 0
local function check(name, ok, detail)
	if ok then
		passed += 1
	else
		failed += 1
		print("  LỖI  " .. name .. (if detail then "  [" .. tostring(detail) .. "]" else ""))
	end
end
local function near(a, b, e)
	return math.abs(a - b) <= (e or 1e-3)
end

print("== Ngắm bằng tia ==")
local function cand(id, x, y, z, r)
	return { id = id, position = Vector3.new(x, y, z), radius = r or 2 }
end
local origin, dir = Vector3.new(0, 3, 0), Vector3.new(0, 0, -1)
local list = { cand("a", 0, 3, -20), cand("b", 5, 3, -20), cand("c", 0, 3, 20) }
check("tia trúng quái ngay đường", Rules.pickByRay(list, origin, dir, 60, false, nil) == "a")
check("quái phía sau không bị chọn", Rules.pickByRay({ list[3] }, origin, dir, 60, true, nil) == nil)
check("lệch 3 stud, không hút thì trượt", Rules.pickByRay({ cand("d", 3.5, 3, -20) }, origin, dir, 60, false, nil) == nil)
check("lệch 3,5 stud, hút nhẹ thì trúng", Rules.pickByRay({ cand("d", 3.5, 3, -20) }, origin, dir, 60, true, nil) == "d")
check("lệch 8 stud, hút cũng không với", Rules.pickByRay({ cand("e", 8, 3, -20) }, origin, dir, 60, true, nil) == nil)
check("quá tầm thì bỏ", Rules.pickByRay({ cand("f", 0, 3, -70) }, origin, dir, 60, true, nil) == nil)
-- không nhảy qua lại: hai quái sát nhau, đang giữ b thì tia lệch nhẹ về a vẫn giữ b
local twin = { cand("a", 0.9, 3, -20), cand("b", -1.0, 3, -20) }
check("không có mục tiêu cũ: chọn quái gần tia hơn", Rules.pickByRay(twin, origin, dir, 60, true, nil) == "a")
check("đang giữ b: không nhảy sang a khi chênh nhẹ", Rules.pickByRay(twin, origin, dir, 60, true, "b") == "b")
local far = { cand("a", 0, 3, -20), cand("b", 3.8, 3, -20) }
check("mục tiêu cũ lệch hẳn thì đổi sang quái đúng tia", Rules.pickByRay(far, origin, dir, 60, true, "b") == "a")
-- quét 200 khung với tia dao động nhỏ: không được đổi mục tiêu quá 1 lần
local current, switches = nil, 0
for i = 1, 200 do
	local wobble = math.sin(i * 0.37) * 0.03
	local d = Vector3.new(wobble, 0, -1).Unit
	local pick = Rules.pickByRay(twin, origin, d, 60, true, current)
	if pick ~= current then
		switches += 1
	end
	current = pick
end
check("tia rung nhẹ 200 khung: đổi mục tiêu không quá 2 lần", switches <= 2, switches)

print("== Khóa quái phía trước ==")
local front = { cand("near", 0, 3, -10), cand("far", 0, 3, -25), cand("behind", 0, 3, 6) }
check("khóa quái gần nhất phía trước", Rules.pickFront(front, origin, dir, 40, nil) == "near")
check("không khóa quái sau lưng", Rules.pickFront({ front[3] }, origin, dir, 40, nil) == nil)
check("trước mặt trống: khóa con sát lưng, gần nhất trước", Rules.pickClosest({ cand("xa", 0, 3, 12), cand("sat", 0, 3, 6) }, origin, 14) == "sat")
check("sau lưng ngoài 14 stud: không khóa", Rules.pickClosest({ cand("xa", 0, 3, 20) }, origin, 14) == nil)
check("hết tầm thì nil", Rules.pickFront({ cand("x", 0, 3, -50) }, origin, dir, 40, nil) == nil)
local pair = { cand("a", -3, 3, -12), cand("b", 3, 3, -11.6) }
check("đang khóa a, b chỉ gần hơn chút: giữ a", Rules.pickFront(pair, origin, dir, 40, "a") == "a")
check("hạ xong a thì chuyển sang b", Rules.pickFront({ pair[2] }, origin, dir, 40, "a") == "b")

print("== Hợp Hơi tự chọn mục tiêu ==")
local function foe(id, x, z, r, kind, alive) return { id = id, kind = kind or "TreGay", alive = alive ~= false, ground = Vector3.new(x, 0, z), radius = r or 2 } end
check("không có con trỏ trúng: lấy con gần nhất dù ở sau lưng", Rules.fusionTarget({ foe("a", 0, -40), foe("b", 0, 20) }, origin, 45, nil) == "b")
check("đang nhắm con trong tầm thì giữ", Rules.fusionTarget({ foe("a", 0, -40), foe("b", 0, 20) }, origin, 45, "a") == "a")
check("đang nhắm con ngoài tầm thì đổi sang con gần", Rules.fusionTarget({ foe("a", 0, -58), foe("b", 0, 20) }, origin, 45, "a") == "b")
check("boss to tính tới mép thân", Rules.fusionTarget({ foe("m", 0, 52, 9, "MocTinh") }, origin, 45, nil) == "m")
check("quá 45 stud, đã hạ, rễ trói: không tung", Rules.fusionTarget({ foe("a", 0, 60), foe("b", 0, 9, 2, "TreGay", false), foe("c", 3, 0, 2, "ReTroi") }, origin, 45, nil) == nil)

print("== Không đứng lọt giữa chân boss ==")
local px, pz = 1, 0
for _ = 1, 120 do
	local mx, mz = Rules.pushOut(px, pz, 0, 0, 9, 1 / 60)
	px, pz = px + mx, pz + mz
end
check("đứng giữa sáu chân: hai giây sau gần ra tới mép, không văng", px > 8 and px <= 9 and pz == 0, px)
check("ngoài thân: không đụng tới", Rules.pushOut(9.1, 0, 0, 0, 9, 1 / 60) == 0)
check("đúng tâm vẫn ra được", select(2, Rules.pushOut(0, 0, 0, 0, 9, 1 / 60)) > 0)

print("== Đệm phím 0,2 giây ==")
local pending = {}
Rules.bufferPress(pending, "Skill1", 10)
check("còn hồi: chưa bắn", Rules.bufferStep(pending, "Skill1", 10.05, false) == false)
check("sẵn sàng sau 0,15 giây: bắn ngay", Rules.bufferStep(pending, "Skill1", 10.15, true) == true)
check("chỉ bắn một lần", Rules.bufferStep(pending, "Skill1", 10.16, true) == false)
Rules.bufferPress(pending, "Skill2", 20)
check("quá 0,2 giây thì bỏ", Rules.bufferStep(pending, "Skill2", 20.25, true) == false)
check("bỏ rồi thì không tự bắn lại", Rules.bufferStep(pending, "Skill2", 20.3, true) == false)

print("== Nội suy quái ==")
local samples = {}
for i = 0, 5 do
	Rules.pushSample(samples, { t = i * 0.1, x = i * 2, y = 0, z = 0, yaw = 0 })
end
check("giữ tối đa 6 mẫu", #samples == 6)
Rules.pushSample(samples, { t = 0.2, x = 99, y = 0, z = 0, yaw = 0 })
check("mẫu cũ hơn bị bỏ", #samples == 6 and samples[6].x == 10)
local x = Rules.sample(samples, 0.25)
check("giữa hai mẫu thì nội suy", x ~= nil and near(x, 5))
check("quá mẫu cuối thì giữ mẫu cuối", near(Rules.sample(samples, 9) :: number, 10))
check("trước mẫu đầu thì giữ mẫu đầu", near(Rules.sample(samples, -1) :: number, 0))
local _, _, _, yaw = Rules.sample({ { t = 0, x = 0, y = 0, z = 0, yaw = 3 }, { t = 1, x = 0, y = 0, z = 0, yaw = -3 } }, 0.5)
check("yaw đi đường ngắn qua ±pi", math.abs(yaw) > 3 and math.abs(yaw) <= math.pi + 1e-6, yaw)
-- bước đều theo khung: vị trí không nhảy quá một nhịp
local worst = 0
local lastX = 0
local steps = {}
for i = 0, 40 do
	Rules.pushSample(steps, { t = i * 0.1, x = i * 1.6, y = 0, z = 0, yaw = 0 }) -- 16 stud/s
end
for i = 0, 120 do
	local t = 0.5 + i / 60
	local px = Rules.sample(steps, t) :: number
	if i > 0 then
		worst = math.max(worst, math.abs(px - lastX))
	end
	lastX = px
end
check("quái đi 16 stud/s: mỗi khung 60 Hz nhích đều 0,27 stud", worst < 0.3, worst)

print("== Dốc ==")
local pitch, roll = Rules.slopeTilt(0, 0, 1, 2)
check("dốc lên phía trước thì ngóc đầu", pitch > 0 and near(roll, 0))
local p2 = Rules.slopeTilt(0, 0, 50, 2)
check("dốc đứng bị chặn 0,5 rad", near(p2, 0.5))

print("== Rung camera có trần ==")
local trauma = 0
for _ = 1, 20 do
	trauma = Rules.shakeAdd(trauma, 0.5)
end
check("cộng dồn không vượt 1", trauma == 1)
check("biên độ không quá trần", Rules.shakeAmplitude(trauma) <= Rules.SHAKE_MAX + 1e-9)
local t = 1
local frames = 0
while t > 0 do
	t = Rules.shakeDecay(t, 1 / 60)
	frames += 1
end
check("rung hết trong 0,3 giây", frames / 60 <= 0.3 + 1 / 60, frames / 60)
check("trauma 0 thì không rung", Rules.shakeAmplitude(0) == 0)

print("== Khựng 0,05 giây ==")
local stop = { last = -10, windowStart = 0, spent = 0 }
check("lần đầu: 0,05", near(Rules.hitstop(stop, 100, 0.2), 0.05))
check("liền sau đó: chưa được", Rules.hitstop(stop, 100.05, 0.05) == 0)
check("cách 0,15 giây: được", near(Rules.hitstop(stop, 100.2, 0.05), 0.05))
local total = 0
local state = { last = -10, windowStart = 0, spent = 0 }
for i = 0, 99 do
	total += Rules.hitstop(state, 200 + i * 0.01, 0.05)
end
check("trong 1 giây tổng khựng không quá 0,3", total <= 0.3 + 1e-9, total)

print("== Trần số lần chớp ==")
local history = {}
local granted = 0
for i = 0, 29 do
	if Rules.rateAllowed(history, i / 30, Rules.FLASH_PER_SECOND) then
		granted += 1
	end
end
check("30 yêu cầu trong 1 giây: tối đa 3 lần chớp", granted == 3, granted)
check("giây sau lại được chớp", Rules.rateAllowed(history, 1.5, 3))

print("== Gộp số sát thương ==")
local n1, merged1 = Rules.mergeNumber(nil, 1, 10, false, "Breath", 0.35)
local n2, merged2 = Rules.mergeNumber(n1, 1.2, 12, false, "Breath", 0.35)
local n3, merged3 = Rules.mergeNumber(n2, 1.3, 5, false, "Skill", 0.35)
local n4, merged4 = Rules.mergeNumber(n2, 2, 5, true, "Breath", 0.35)
check("không có số cũ thì tạo mới", n1.amount == 10 and not merged1)
check("cùng loại trong nhịp thì cộng dồn", n2.amount == 22 and merged2)
check("khác loại thì tách", n3.amount == 5 and not merged3)
check("quá nhịp thì tách", n4.amount == 5 and not merged4 and n4.strong)
local chain, mergedAll = nil, 0
for i = 0, 29 do -- phun liên tục 3 giây, mỗi 0,1 giây một nhịp
	local made, did = Rules.mergeNumber(chain, 5 + i * 0.1, 10, false, "Breath", 0.35)
	if not did then
		mergedAll += 1
	end
	chain = made
end
check("phun liên tục 3 giây: số tách mỗi 0,35 giây, không cộng mãi", mergedAll >= 8 and mergedAll <= 10, mergedAll)
check("đòn nặng to hơn", Rules.numberSize(true, "Skill", 100) > Rules.numberSize(false, "Skill", 100))
check("đốt nhỏ hơn phun hơi", Rules.numberSize(false, "Burn", 5) < Rules.numberSize(false, "Breath", 5))

print("== Đoán trúng của chiêu ==")
local SK = luau.load(luau.compile(fs.readFile("src/shared/Balance/Skills.luau")), { debugName = "Skills" })().skills
local o = Vector3.new(0, 3, 0)
local crowd = { cand("m1", 0, 2, -20), cand("m2", 5, 2, -22), cand("m3", 30, 2, -20), cand("m4", 0, 2, -40), cand("m5", 0, 2, 20) }
local function ids(hits)
	local seen = {}
	for _, h in hits do
		seen[h.id] = (seen[h.id] or 0) + 1
	end
	return seen
end
local aimAt = Vector3.new(0, 2, -20)
local ball = Rules.skillHits(SK.FireBall, o, aimAt, crowd, "m1")
check("Cầu Lửa: trúng con ngắm và con sát bên, không trúng con xa", ids(ball).m1 == 1 and ids(ball).m2 == 1 and not ids(ball).m3 and not ids(ball).m4)
check("Cầu Lửa: trễ = tụ + quãng bay", near(ball[1].delay, (SK.FireBall.windup or 0) + 20 / SK.FireBall.speed), ball[1].delay)
local lance = Rules.skillHits(SK.IceLance, o, aimAt, crowd, "m1")
check("Thương Băng: xuyên thẳng, gần trước xa sau, không trúng phía sau lưng", lance[1].id == "m1" and lance[#lance].id == "m4" and not ids(lance).m5)
local blade = ids(Rules.skillHits(SK.WindBlade, o, aimAt, crowd, "m1"))
check("Phong Đao: mỗi con ăn đủ 3 nhát", blade.m1 == 3 and blade.m4 == 3, blade.m1)
check("Vườn Băng: nổ quanh mình cả trước lẫn sau", (function()
	local h = ids(Rules.skillHits(SK.IceGarden, o, aimAt, { cand("a", 0, 2, 10), cand("b", 0, 2, -10), cand("c", 0, 2, -40) }, nil))
	return h.a and h.b and not h.c
end)())
check("Xích Sét: chỉ đoán con đang khóa", #Rules.skillHits(SK.StormChain, o, aimAt, crowd, "m1") == 1)
check("không vượt số mục tiêu tối đa", (function()
	local many = {}
	for i = 1, 30 do
		many[i] = cand("x" .. i, i * 0.1, 2, -20)
	end
	return #Rules.skillHits(SK.FireBall, o, aimAt, many, nil) == SK.FireBall.maxTargets
end)())
check("ngắm trùng chỗ đứng không ra số hỏng", (function()
	for _, h in Rules.skillHits(SK.FireBall, o, o, crowd, "m1") do
		if h.delay ~= h.delay then
			return false
		end
	end
	return true
end)())

print("== Vùng đòn của quái (né sát) ==")
local function shape(kind, extra)
	local act = { shape = kind, origin = Vector3.new(0, 0, 0), yaw = 0, range = 10, radius = 4, angle = 80 }
	for k, v in extra or {} do
		act[k] = v
	end
	return act
end
check("nón: trước mặt trúng, sau lưng không", Rules.inShape(shape("Cone"), Vector3.new(0, 0, -6)) and not Rules.inShape(shape("Cone"), Vector3.new(0, 0, 6)))
check("nón: lệch quá góc thì không", not Rules.inShape(shape("Cone"), Vector3.new(6, 0, -3)))
check("vạch: trong bề rộng trúng, ngoài thì không", Rules.inShape(shape("Line"), Vector3.new(2, 0, -8)) and not Rules.inShape(shape("Line"), Vector3.new(5, 0, -8)))
check("vạch: quay theo yaw", Rules.inShape(shape("Line", { yaw = math.pi / 2 }), Vector3.new(-8, 0, 0)))
check("tròn: theo bán kính", Rules.inShape(shape("Circle"), Vector3.new(4, 0, 0)) and not Rules.inShape(shape("Circle"), Vector3.new(6, 0, 0)))

print("== Số không đè nhau, quái không dính nhau ==")
check("cột số: giữa trước, rồi hai bên", Rules.numberLane({}) == 0 and Rules.numberLane({ [0] = true }) == 1 and Rules.numberLane({ [0] = true, [1] = true }) == -1)
check("số chiêu to gấp rưỡi số phun", Rules.numberSize(false, "Skill", 20) >= 1.35 * Rules.numberSize(false, "Breath", 20))
local function settle(blobs, rounds)
	-- hình = vị trí server + độ lệch, tính lại từ vị trí server mỗi khung
	local out = {}
	for i, b in blobs do
		local x, z = Rules.separate(b, blobs, rounds)
		out[i] = { x = b.x + x, z = b.z + z }
	end
	return out
end
local two = settle({ { x = 0, z = 0, radius = 1.6, id = "m1" }, { x = 1, z = 0, radius = 1.6, id = "m2" } }, 2.5)
check("hai quái chồng nhau thì tách đủ hai bán kính", math.abs(two[2].x - two[1].x) >= 3.19, two[2].x - two[1].x)
local onMe = settle({ { x = 0.5, z = 0, radius = 1.6, id = "m1" }, { x = 0, z = 0, radius = 1.4, id = "" } }, 2.5)
check("quái đè lên người thì lùi ra, người không bị đẩy", onMe[1].x >= 2.99, onMe[1].x)
local sx, sz = Rules.separate({ x = 0, z = 0, radius = 3, id = "m1" }, { { x = 0, z = 0, radius = 3, id = "" } }, 2.5)
check("trùng khít vẫn tách và không quá giới hạn", near(math.sqrt(sx * sx + sz * sz), 2.5), sx)
local fx, fz = Rules.separate({ x = 0, z = 0, radius = 1, id = "m1" }, { { x = 9, z = 0, radius = 1, id = "m2" } }, 2.5)
check("đứng xa thì không đẩy", fx == 0 and fz == 0)

print("== Viền đỏ ==")
check("máu 30%: không viền", Rules.lowHealthAlpha(0.3, 0, false) == 0)
check("máu 10%: có viền", Rules.lowHealthAlpha(0.1, 0, true) > 0.2)
check("máu 5% đậm hơn 20%", Rules.lowHealthAlpha(0.05, 0, true) > Rules.lowHealthAlpha(0.2, 0, true))
local maxAlpha = 0
for i = 0, 600 do
	maxAlpha = math.max(maxAlpha, Rules.lowHealthAlpha(0.01, i / 60, false))
end
check("viền đỏ không bao giờ đậm quá 0,5", maxAlpha < 0.5, maxAlpha)

print(string.format("\n%d đạt, %d lỗi", passed, failed))
if failed > 0 then
	require("@lune/process").exit(1)
end
