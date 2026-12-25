-- tools/lune run tests/perf_fx.luau : canh nguyên nhân làm khung hình nặng khi đánh (đo bằng MicroProfiler, 25/12/2026).
-- Roblox dựng lại CẢ CỤM mesh có xương (FastCluster::updateGeometry, 1-7 ms) ở mỗi khung mà có một mảnh: Transparency chạm hoặc rời 0,
-- chạm hoặc rời 1; đổi Parent; đổi Size; hoặc một Part mang Beam, Trail được gắn vào hay gỡ ra. Bài này đếm số khung như thế mỗi giây.
local fake = require("../art/vfx/fakeblox")
local Fake = require("../art/vfx/fakedragon")
local CFrame, Vector3 = fake.roblox.CFrame, fake.roblox.Vector3
local H = 1 / 60
local passed, failed = 0, 0
local function check(name, ok, detail)
	if ok then passed += 1 else failed += 1 end
	print((if ok then "  OK   " else "  LỖI  ") .. name .. "  [" .. tostring(detail) .. "]")
end

local function heavy(part) -- mảnh nào vào ra cảnh thì đắt
	if part.ClassName == "MeshPart" then return true end
	for _, child in part:GetChildren() do
		if child.ClassName == "Beam" or child.ClassName == "Trail" then return true end
	end
	return false
end
local function look(part)
	local t = part.Transparency or 0
	return (if t <= 0 then "đặc" elseif t >= 1 then "ẩn" else "trong") .. tostring(part.Size)
end

-- chạy `seconds` giây, trả về số khung có việc đắt và tên mảnh gây ra
local META = fake.load("Common").META
local function rebuilds(seconds, each, bonesOnly)
	local before, frames, who = nil, 0, {}
	for i = 1, seconds / H do
		if each then each(i * H, i) end
		fake.frame(H)
		local now, dirty = {}, false
		for _, part in fake.folder() and fake.folder():GetChildren() or {} do
			if heavy(part) and not (bonesOnly and not (META[part.Name] and META[part.Name].rest)) then
				now[part] = look(part)
				if before and before[part] ~= now[part] then dirty, who[part.Name] = true, true end
			end
		end
		for part in before or {} do
			if not now[part] then dirty, who[part.Name] = true, true end
		end
		if dirty then frames += 1 end
		before = now
	end
	local names = {}
	for name in who do table.insert(names, name) end
	return frames, table.concat(names, " ")
end
local function settle() for _ = 1, 40 do fake.frame(H) end end

print("== Giữ phun hơi ==")
for _, element in { "Fire", "Wind", "Ice", "Storm" } do
	for _, quality in { "High", "Medium", "Light", "Potato" } do
		local Breath = fake.load("Breath")
		coroutine.wrap(fake.load("Common").preload)(quality)
		settle()
		local aim = 0
		local handle = Breath.start(element, function() return CFrame.new(math.sin(aim) * 4, 5, 0) end, function() return Vector3.new(12 * math.sin(3 * aim), 4, -24) end, quality, false)
		rebuilds(1.5, function(t) aim = t end)
		local n, who = rebuilds(4, function(t) aim = 1.5 + t end)
		check(`phun {element} {quality}: không dựng lại cụm mesh`, n == 0, `{n} khung trong 4 giây {who}`)
		handle:Stop()
		rebuilds(2)
		local again = Breath.start(element, function() return CFrame.new(0, 5, 0) end, function() return Vector3.new(0, 4, -24) end, quality, false)
		n, who = rebuilds(1)
		check(`phun lại {element} {quality}: mảnh vào cùng một lúc`, n <= 2, `{n} khung trong giây đầu {who}`)
		again:Stop()
		rebuilds(2)
	end
end

print("== Trúng đòn 5 lần mỗi giây ==")
for _, element in { "Fire", "Wind", "Ice", "Storm" } do
	local HitFx = fake.load("HitFx")
	settle()
	local function strike(_, i)
		if i % 12 == 0 then
			HitFx.hit(element, Vector3.new(i % 5, 3, 0), Vector3.yAxis, "Breath", { quality = "High", reduced = false })
		end
	end
	rebuilds(2, strike)
	local n, who = rebuilds(4, strike)
	check(`trúng đòn {element}: không dựng lại cụm mesh`, n == 0, `{n} khung trong 4 giây {who}`)
	rebuilds(3)
end

print("== Quái ra đòn liên tục ==")
do
	local Telegraph = fake.load("Telegraph")
	local function act(_, i)
		if i % 90 == 0 then
			Telegraph.show({ shape = "Cone", range = 9, radius = 0, angle = 80, origin = Vector3.new(3, 0, -2), yaw = 0.7, at = fake.clock, hitAt = fake.clock + 1 }, { strong = false, reduced = false })
		end
	end
	rebuilds(3, act)
	local n, who = rebuilds(9, act)
	check("vệt báo dùng lại bảng cũ", n == 0, `{n} khung trong 9 giây {who}`)
	rebuilds(2)
end

print("== Hạ quái ==")
do
	local HitFx = fake.load("HitFx")
	settle()
	local function kill() HitFx.purify(Vector3.new(0, 3, 0), 5, { quality = "High", reduced = false, toward = Vector3.new(20, 4, 0) }) end
	kill()
	rebuilds(2)
	local n, who = rebuilds(2, function(_, i) if i == 2 then kill() end end)
	check("đom đóm chỉ vào và ra", n <= 3, `{n} khung một lần hạ {who}`)
end

print("== Hào quang rồng đang phun ==")
for _, element in { "Fire", "Storm" } do
	local dragon = Fake.new()
	dragon:step(H, 0, false, false, CFrame.new())
	local aura = fake.load("Aura").attach(dragon, element, { quality = "High", reduced = false, rarity = "Epic", mine = true })
	local function live()
		dragon:step(H, 0, false, true, CFrame.new())
		aura:Update(H, { speed = 0, flying = false, breathing = true, distance = 35 })
	end
	rebuilds(3, live)
	local n, who = rebuilds(4, live)
	check(`hào quang {element}`, n <= 8, `{n} khung trong 4 giây {who}`)
	aura:Destroy()
end

print("== Lốc Lửa ==")
do
	local FireTornado = fake.load("FireTornado")
	settle()
	FireTornado.play(Vector3.zero, { quality = "High", reduced = false })
	local n, who = rebuilds(4.2, nil, true)
	check("Lốc Lửa: mesh có xương đổi cỡ gom 4 khung một lần", n <= 110, `{n} khung trong 4,2 giây {who}`)
end

print("== Một lần tung chiêu (số để theo dõi, đội chiêu làm chủ) ==")
for _, id in { "FireBall", "FireCoil", "WindBlade", "WindVortex", "IceLance", "IceGarden", "StormChain", "StormStep" } do
	local Skills = fake.load("Skills")
	local element = id:match("^%u%l+")
	Skills.preload(element, "High")
	settle()
	local n, who = rebuilds(5, function(_, i)
		if i == 2 then
			Skills.play(id, { origin = Vector3.new(0, 5, 0), aim = Vector3.new(0, 5, -30), getMouth = function() return CFrame.new(0, 5, 0) end,
				getTargets = function() return { Vector3.new(0, 3, -20) } end, element = element, quality = "High", reduced = false, mine = true, seed = 3 })
		end
	end)
	print(`  {id}: {n} khung dựng lại trong một lần tung  ({who})`)
end

print(`\nKết quả: {passed} đạt, {failed} lỗi`)
if failed > 0 then
	error("có bài kiểm tra lỗi", 0)
end
