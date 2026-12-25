-- tools/lune run tests/skillfx.luau : 8 chiêu + phun hơi + trúng đòn + Hợp Hơi + vệt báo bằng MODULE THẬT trong Roblox giả.
-- Kiểm: có hình, số vật rắn và dải sáng theo chất lượng, không NaN, một vòi hạt chỉ bắn một chỗ mỗi khung (fakeblox tự báo lỗi), không đẻ thêm vòi khi tung lại,
-- dọn sạch, đúng giờ nổ (+-0,05 s), hạt theo Settings.
local fake = require("../art/vfx/fakeblox")
local CFrame, Vector3 = fake.roblox.CFrame, fake.roblox.Vector3
local Balance = require("../src/shared/Balance/Skills")
local H = 1 / 60
local RING = require("../src/client/ImageIds").VfxRing -- ảnh vòng xung kích
local passed, failed = 0, 0
local function check(name, ok, detail)
	if ok then passed += 1 else failed += 1 end
	if not ok then print((if ok then "  OK   " else "  LỖI  ") .. name .. (if detail then "  [" .. tostring(detail) .. "]" else "")) end
end
local CAP = { High = 60, Medium = 40, Light = 26, Potato = 20 } -- vật rắn + dải sáng cùng lúc
local IDS = { "FireBall", "FireCoil", "WindBlade", "WindVortex", "IceLance", "IceGarden", "StormChain", "StormStep" }
local ORIGIN, AIM = Vector3.new(0, 5, 0), Vector3.new(0, 5, -50)
local TARGETS = { Vector3.new(0, 3, -14), Vector3.new(4, 3, -22), Vector3.new(-3, 3, -30), Vector3.new(2, 3, -38) }
local dist = (AIM - ORIGIN).Magnitude

-- giờ nổ mong đợi (giây từ lúc play) theo số của LOI
local function blastAt(id, P)
	local d = math.min(P.range, dist)
	if id == "FireBall" then return 0.16 + d / P.speed end
	if id == "IceGarden" then return P.delay end
	if id == "StormStep" then return P.delay end
	if id == "StormChain" then return 0.06 + P.step end
	return nil
end

local function emitted() return fake.emitted end
-- vật rắn đang có trong cảnh + dải sáng đang bật
local function busy()
	return (if fake.folder() then #fake.folder():GetChildren() else 0) + (fake.glowing())
end
-- bảng vệt báo nghỉ thì ở lại trong cảnh với mọi Beam đã tắt (gỡ ra là Roblox dựng lại cả cụm mesh)
local function empty()
	for _, part in fake.folder() and fake.folder():GetChildren() or {} do
		if part.Name ~= "VetBao" then return false end
		for _, beam in part:GetChildren() do
			if beam.ClassName == "Beam" and beam.Enabled then return false end
		end
	end
	local beams, lights = fake.glowing()
	return beams + lights == 0
end

local function settle() for _ = 1, 40 do fake.frame(H) end end -- chờ mesh dựng xong (task.wait)

print("== Tải ảnh ==")
do
	local Soft = fake.load("Soft")
	coroutine.wrap(Soft.fetch)()
	local tex = ""
	fake.onEmit = function(e) tex = e.Texture end
	local soft = Soft.open(1, false, true)
	soft.emit("FireBody", Vector3.new(0, 5, 0), Vector3.yAxis, 1, 5, 5, 1, true)
	soft.close()
	fake.onEmit = nil
	check("tải xong thì hạt dùng ảnh của mình, không phải ảnh dự phòng", tex == Soft.own("Fire"), tex)
end

print("== Tám chiêu ==")
for _, id in IDS do
	local P = Balance.skills[id]
	for quality, cap in CAP do
		local Skills = fake.load("Skills")
		Skills.preload(P.element, quality)
		settle()
		local warns = #fake.warnings
		local function cast()
			return Skills.play(id, {
				origin = ORIGIN, aim = AIM, getMouth = function() return CFrame.new(ORIGIN) end,
				getTargets = function() return TARGETS end, element = P.element, quality = quality, reduced = false, mine = true, seed = 3,
			})
		end
		cast()
		local first = emitted()
		local peak, blastSeen, lastEmit = 0, nil, emitted()
		local sizes, writes = {}, 0
		local t = 0
		if id == "IceGarden" then -- sóng băng trồi rải hạt trước đó, nên nhìn vòng xung kích lúc đóng băng
			fake.onEmit = function(e) if e.Texture == RING then blastSeen = blastSeen or t + H end end
		end
		while fake.running() and t < 8 do
			fake.frame(H)
			t += H
			for _, part in fake.folder() and fake.folder():GetChildren() or {} do
				if sizes[part] ~= nil and sizes[part] ~= part.Size then writes += 1 end
				sizes[part] = part.Size
			end
			peak = math.max(peak, busy())
			local now = emitted()
			local want = if quality == "High" then 24 elseif quality == "Medium" then 12 else 5
			if not blastSeen and id ~= "IceGarden" and now - lastEmit >= want then blastSeen = t end
			lastEmit = now
		end
		fake.onEmit = nil
		local name = `{id} {quality}`
		check(name .. " vật rắn và dải sáng <= " .. cap, peak <= cap, peak)
		check(name .. " có hình", emitted() - first >= (if quality == "Potato" then 4 else 12), emitted() - first)
		check(name .. " tự dọn", not fake.running() and empty(), t)
		check(name .. " không đổi Size theo khung", writes == 0, writes)
		check(name .. " không cảnh báo", #fake.warnings == warns, fake.warnings[#fake.warnings])
		check(name .. " không dài quá", t < 7, t)
		-- hạt cũ tan hết rồi tung lại: dùng lại vòi trong kho
		for _ = 1, 130 do fake.frame(H) end
		local made = fake.created.ParticleEmitter
		cast()
		t = 0
		while fake.running() and t < 8 do fake.frame(H) t += H end
		check(name .. " tung lại không đẻ thêm vòi hạt", fake.created.ParticleEmitter - made <= 6, fake.created.ParticleEmitter - made)
		local want = blastAt(id, P)
		if want and (quality == "High" or quality == "Medium") then
			check(name .. " nổ đúng giờ (+-0,05)", blastSeen ~= nil and math.abs(blastSeen - want) <= 0.05, `{blastSeen} so với {want}`)
		end
		if quality == "High" and id == "FireBall" then
			-- Stop giữa chừng thì tắt mềm trong 0,3 giây rồi dọn sạch
			local h2 = Skills.play(id, { origin = ORIGIN, aim = AIM, getMouth = function() return CFrame.new(ORIGIN) end, element = "Fire", quality = quality, reduced = false, mine = true, seed = 1 })
			for _ = 1, 20 do fake.frame(H) end
			h2:Stop()
			local left = 0
			while fake.running() and left < 60 do fake.frame(H) left += 1 end
			check("FireBall Stop tắt trong 0,3 s", left <= 20 and empty(), left)
		end
	end
end

-- chạy n giây, trả về số vật rắn + dải sáng lớn nhất và thời gian thật
local function watch(seconds, each)
	local peak, t = 0, 0
	while t < seconds and (fake.running() or t < 0.05) do
		if each then each(t) end
		fake.frame(H)
		t += H
		peak = math.max(peak, busy())
	end
	return peak, t
end

print("== Hình Vườn Băng ==")
do
	local function count(mesh, small)
		local n = 0
		for _, part in fake.visible() do if part.Name == mesh and (part.Size.X < 2) == small then n += 1 end end
		return n
	end
	local Skills, P = fake.load("Skills"), Balance.skills.IceGarden
	settle()
	Skills.play("IceGarden", { origin = ORIGIN, aim = AIM, getMouth = function() return CFrame.new(ORIGIN) end, getTargets = function() return { Vector3.new(0, 3, -14), Vector3.new(4, 3, -40) } end,
		element = "Ice", quality = "High", reduced = false, mine = true, seed = 3 })
	local first, all, feet, after = nil, 0, 0, 0
	watch(5, function(t)
		local n = count("VfxIceCluster", false)
		if n > 0 and not first then first = n end
		if t > P.delay and t < P.delay + 0.1 then all = math.max(all, n) end
		if t > P.delay + 0.2 and t < P.delay + P.freezeTime then feet = math.max(feet, count("VfxIceCluster", true)) end
		if t > P.delay + P.freezeTime + 0.05 then after = math.max(after, #fake.visible()) end
	end)
	check("Vườn Băng 12-16 cụm, trồi dần từ trong ra", all >= 12 and all <= 16 and first < all, `{first} rồi {all}`)
	check("Vườn Băng khóa chân đúng số quái trong vùng", feet == 3, feet) -- 3 cụm nhỏ quanh một con
	check("Vườn Băng hết giờ thì vỡ gọn", after == 0, after)
end

print("== Phun hơi ==")
for _, element in { "Fire", "Wind", "Ice", "Storm" } do
	for quality, cap in { High = 7, Medium = 7, Light = 3, Potato = 3 } do
		local Breath = fake.load("Breath")
		settle()
		local name = `Breath {element} {quality}`
		local aim, from = 0, emitted()
		local handle = Breath.start(element, function() return CFrame.new(math.sin(aim) * 4, 5, 0) end, function() return Vector3.new(12 * math.sin(3 * aim), 4, -24) end, quality, false)
		local lit, seen, inhale, flow = nil, {}, 0, 0
		local keep = fake.onEmit
		fake.onEmit = function(e, n) seen[e] = (seen[e] or 0) + n end
		local peak = watch(2.5, function(t)
			aim = t
			if not lit and emitted() > from then lit = t end
			if t < 0.14 then inhale = emitted() - from end
			flow = emitted() - from
		end)
		local most = 0
		for _, n in seen do most = math.max(most, n / 2.5) end
		fake.onEmit = keep
		check(name .. " có hình dưới 0,1 s", lit ~= nil and lit < 0.12 or quality == "Potato", lit)
		check(name .. " mồi nhẹ rồi mới phun dày", inhale < flow * 0.15, `{inhale} / {flow}`)
		check(name .. " dải sáng <= " .. cap, peak <= cap, peak)
		check(name .. " mỗi vòi dưới 100 hạt/giây (trần điện thoại)", most < 100, most)
		local made = fake.created.ParticleEmitter
		watch(if quality == "High" then 12 else 3, function(t) aim = t end)
		check(name .. " giữ lâu không đẻ thêm vòi", fake.created.ParticleEmitter - made <= 4, fake.created.ParticleEmitter - made)
		-- hết hơi: luồng tắt ngay, miệng còn khói nhạt rồi dọn sạch trước lượt sau (nghỉ ít nhất 1,6 giây)
		handle:Stop()
		local stopped = emitted()
		watch(0.5)
		local smoke = emitted() - stopped
		local _, off = watch(3)
		check(name .. " hết hơi còn khói miệng", smoke > 0 and smoke < flow * 0.15 or quality ~= "High", smoke)
		check(name .. " tắt rồi dọn sạch", off + 0.5 < 1.1 and empty(), off)
	end
end

print("== HitFx ==")
for quality, cap in CAP do
	local HitFx = fake.load("HitFx")
	local opts = { quality = quality, reduced = false }
	local n, from = 0, emitted()
	local peak = watch(3, function(t)
		while n < t * 20 do
			n += 1
			HitFx.hit(({ "Fire", "Wind", "Ice", "Storm" })[n % 4 + 1], Vector3.new(n % 5, 3, 0), Vector3.zAxis, ({ "Breath", "Skill", "Fusion" })[n % 3 + 1], opts)
		end
	end)
	check(`hit {quality}: chỉ hạt, không vật rắn hay dải`, peak == 0 and emitted() - from >= 60, `{peak} vật, {emitted() - from} hạt`)
	local made = fake.created.ParticleEmitter
	watch(3, function(t)
		while n < 60 + t * 20 do
			n += 1
			HitFx.hit(({ "Fire", "Wind", "Ice", "Storm" })[n % 4 + 1], Vector3.new(n % 5, 3, 0), Vector3.zAxis, ({ "Breath", "Skill", "Fusion" })[n % 3 + 1], opts)
		end
	end)
	check(`hit {quality} đánh dồn không đẻ thêm vòi`, fake.created.ParticleEmitter - made <= 6, fake.created.ParticleEmitter - made)
	local _, off = watch(4)
	check(`hit {quality} tự dọn`, off < 2 and empty(), off)
	-- đom đóm bay về đúng chỗ người hạ đang chạy tới
	local dragon, home, last = Vector3.new(20, 4, 0), 1e9, 0
	HitFx.purify(Vector3.new(0, 3, 0), 5, { quality = quality, reduced = false, toward = function() dragon += Vector3.new(0.1, 0, 0) return dragon end })
	local t = 0
	fake.onEmit = function(e) local d = (e.Parent.WorldCFrame.Position - dragon).Magnitude if d < home then home, last = d, t end end
	local _, off2 = watch(3, function(now) t = now end)
	fake.onEmit = nil
	check(`purify {quality} đom đóm về tới trong 1,2 s`, home < 2.5 and last > 0.8 and last < 1.2, `{home} stud, {last} s`)
	check(`purify {quality} dọn sạch`, off2 < 1.4 and empty(), off2)
	for name, run in {
		levelUp = function() HitFx.levelUp(function() return CFrame.new(0, 5, 0) end, "Fire", opts) end,
		heal = function() HitFx.heal(function() return CFrame.new(0, 5, 0) end, opts) end,
	} do
		from = emitted()
		run()
		local p, o = watch(3)
		check(`{name} {quality} có hình, dưới 1,5 s, dọn sạch`, p >= 1 and p <= cap and emitted() - from > 3 and o < 1.5 and empty(), `{p} vật, {emitted() - from} hạt, {o} s`)
	end
end

print("== Settings hạt = 0 ==")
do -- người chơi kéo hạt về 0: chiêu vẫn chạy bằng dải sáng và vài hạt chính, không lỗi
	fake.particles = 0
	local warns = #fake.warnings
	for _, id in IDS do
		fake.load("Skills").play(id, { origin = ORIGIN, aim = AIM, getMouth = function() return CFrame.new(ORIGIN) end, getTargets = function() return TARGETS end, element = "Fire", quality = "High", reduced = false, mine = true, seed = 3 })
	end
	watch(6)
	fake.particles = 1
	check("hạt = 0 không lỗi, dọn sạch", #fake.warnings == warns and empty(), fake.warnings[#fake.warnings])
end

print("== Telegraph ==")
local Rules = require("../src/shared/CombatRules")
local ACTS = {
	Circle = { range = 6, radius = 6, angle = 0 },
	Cone = { range = 9, radius = 0, angle = 80 },
	Line = { range = 14, radius = 4, angle = 0 },
	Ring = { range = 12, radius = 3, angle = 0, points = { { angle = 0, width = 45 }, { angle = 180, width = 40 } } },
}
local FILL = fake.roblox.Color3.fromHex("FF6A2A")
for shape, act in ACTS do
	for _, strong in { false, true } do
		local Telegraph = fake.load("Telegraph")
		local yaw = 0.7
		local a = table.clone(act)
		a.shape, a.origin, a.yaw, a.at, a.hitAt = shape, Vector3.new(3, 0, -2), yaw, fake.clock, fake.clock + 1
		Telegraph.show(a, { strong = strong, reduced = false })
		local board = fake.folder():FindFirstChild("VetBao")
		-- phần tô đã vươn tới đâu (stud tính từ tâm)
		local function reach()
			local far = 0
			for _, beam in board:GetChildren() do
				if beam.ClassName == "Beam" and beam.Enabled and beam.Color.Keypoints[1].Value == FILL and beam.Width1 > 0 then
					local d = beam.Attachment1.WorldCFrame.Position - a.origin
					far = math.max(far, Vector3.new(d.X, 0, d.Z).Magnitude)
				end
			end
			return far
		end
		local name = `{shape}{if strong then " đậm" else ""}`
		local half, full = nil, nil
		local peak, off = watch(2, function(t)
			if not half and t >= 0.5 then half = reach() end
			if t >= 0.98 and t < 0.999 then full = reach() end
		end)
		check(name .. " tô nửa đường lúc nửa giờ", math.abs(half - a.range / 2) < 0.6, half)
		check(name .. " đầy đúng hitAt", math.abs(full - a.range) < 0.6, full)
		check(name .. " tắt trong 0,2 s, dọn sạch", off > 1 and off < 1.25 and empty() and peak == 1, off)
	end
end
-- khe của vòng gai: không múi tô nào phủ vào vùng mà hàm trúng của server coi là an toàn, và ngược lại
do
	local Telegraph = fake.load("Telegraph")
	local a = table.clone(ACTS.Ring)
	a.shape, a.origin, a.yaw, a.at, a.hitAt = "Ring", Vector3.zero, 0.7, fake.clock, fake.clock + 1
	Telegraph.show(a, { strong = false, reduced = false })
	for _ = 1, 57 do fake.frame(H) end
	local wrong = 0
	for deg = 0, 359, 3 do
		local x, z = 11 * math.sin(math.rad(deg)), -11 * math.cos(math.rad(deg))
		local hit = Rules.ringHit(0, 0, 0.7, 12, 3, a.points, x, z, 0)
		local painted = false
		for _, beam in fake.folder():FindFirstChild("VetBao"):GetChildren() do
			if beam.ClassName == "Beam" and beam.Enabled and beam.Color.Keypoints[1].Value == FILL then
				local p = beam.Attachment1.WorldCFrame.Position
				local wide = math.deg(math.asin(math.min(1, beam.Width1 / 2 / Vector3.new(p.X, 0, p.Z).Magnitude)))
				local off = math.abs((math.deg(math.atan2(p.X, -p.Z)) - deg + 180) % 360 - 180)
				if off <= wide + 0.5 then painted = true end
			end
		end
		if hit ~= painted then wrong += 1 end
	end
	check("Ring hình khớp hàm trúng của server", wrong <= 4, wrong)
	watch(3)
end

print("== Hạ cả đàn giữa lúc tung chiêu ==")
do
	-- mã cũ: 5 con tan cùng lúc bắn gần 4.000 đốm, chiếm hết trần, Bão Cuốn mất phễu
	local function vortex(kills)
		local n = 0
		fake.load("Skills").play("WindVortex", { origin = ORIGIN, aim = Vector3.new(0, 5, -14), getMouth = function() return CFrame.new(ORIGIN) end, getTargets = function() return {} end, element = "Wind", quality = "High", reduced = false, mine = true, seed = 7 })
		fake.onEmit = function(e, c) if e.RotSpeed and e.RotSpeed.Max == 700 then n += c end end -- WindWall: thành phễu
		for i = 1, 150 do
			if i % 30 == 1 then
				for _ = 1, kills do fake.load("HitFx").purify(Vector3.new(0, 3, -10), 5, { quality = "High", reduced = false, toward = ORIGIN }) end
			end
			fake.frame(H)
		end
		fake.onEmit = nil
		for _ = 1, 120 do fake.frame(H) end
		return n
	end
	local alone, crowd = vortex(0), vortex(5)
	check("hạ cả đàn không làm mất phễu gió", alone > 60 and crowd > alone * 0.8, `{alone} một mình, {crowd} khi hạ 25 con`)
end

print("== Hợp Hơi ==")
-- DragonFactory giả: đếm tạo, hủy, xem rồng phụ có bị bỏ quên không
local dragons = { made = 0, dead = 0 }
local factory = fake.new("ModuleScript")
factory.Name = "DragonFactory"
rawset(factory, "value", {
	isReady = function() return true end,
	new = function(_, _, parent)
		dragons.made += 1
		local model = fake.new("Model")
		model.Parent = parent
		local cf = CFrame.new()
		return {
			model = model,
			SetTarget = function(_, to) cf = to end, SetState = function() end, Update = function() end,
			GetSpine = function(_, u) return cf * CFrame.new(0, 0, u * 12 - 5), 0.8 end,
			Destroy = function() dragons.dead += 1 model:Destroy() end,
		}
	end,
	modelOf = function(dragon) return dragon.model end,
	try = function() end,
	dress = function() return nil end,
	setFade = function(_, fade) assert(fade >= 0 and fade <= 1, "mờ sai") end,
})
factory.Parent = fake.client
-- đếm lúc chiêu của cặp thật sự bắt đầu
local casts = 0
for name, pair in fake.fusion() do
	local start = pair.start
	pair.start = function(...) casts += 1 return start(...) end
end
do
	local FireTornado = fake.load("FireTornado")
	local play = FireTornado.play
	FireTornado.play = function(...) casts += 1 return play(...) end
end
local PAIRS = {
	FireTornado = { "Fire", "Wind" }, SteamSpring = { "Fire", "Ice" }, PlasmaCannon = { "Fire", "Storm" }, CrystalRain = { "Ice", "Storm" },
	AuroraSnow = { "Ice", "Wind" }, ThunderSpout = { "Storm", "Wind" }, Resonance = { "Wind", "Wind" },
}
for pair, elements in PAIRS do
	for quality, cap in CAP do
		for _, duet in if quality == "High" then { false, true } else { false } do
			local FusionScene = fake.load("FusionScene")
			local warns = #fake.warnings
			local function play()
				return FusionScene.play({ pair = pair, mainKey = "p1", getMain = function() return CFrame.new(0, 5, 0) end, main = elements[1], companion = elements[2],
					aim = Vector3.new(0, 0, -30), at = fake.clock, duet = duet, quality = quality, reduced = false, getPartner = function() return Vector3.new(20, 5, 0) end })
			end
			if not duet then
				play() -- lần đầu nạp mesh
				watch(8)
			end
			local t0 = fake.clock
			casts = 0
			local handle = play()
			local castPart, from = nil, emitted()
			local peak = watch(8, function(t)
				if not castPart and casts > 0 then castPart = t - H end
			end)
			local name = `{pair} {quality}{if duet then " song hợp" else ""}`
			local want = if pair == "FireTornado" then 1.3 else 1.6
			check(name .. " nổ đúng giờ (+-0,05)", castPart ~= nil and math.abs(castPart - want) <= 0.05 and math.abs(handle.castAt - t0 - 1.6) < 1e-6, castPart)
			check(name .. " có hình, dọn sạch", emitted() - from > 20 and empty(), emitted() - from)
			check(name .. " không cảnh báo", #fake.warnings == warns, fake.warnings[#fake.warnings])
			if pair ~= "FireTornado" then
				check(name .. " số vật thể", peak <= cap * 1.5, peak) -- màn hợp thể đang tan gối lên chiêu của cặp
			end
			local h2 = play()
			watch(1)
			h2:Stop()
			local _, off = watch(6)
			check(name .. " Stop giữa chừng", off < 0.5 and empty(), off)
		end
	end
end
check("rồng diễn không rò", dragons.made - dragons.dead <= 2, `{dragons.made} tạo, {dragons.dead} hủy`)

-- Hai con xoắn quanh nhau: animator THẬT, bản diễn thay rồng thật, thân không đâm nhau, trả chỗ đúng lúc
print("== Hợp Hơi: hai rồng xoắn ==")
do
	local LOOK = { Youth = "YouthAnimator", Adult = "AdultAnimator" }
	local stageLook = "Youth"
	local built, faded = {}, {}
	for name, fn in { -- cùng một bảng: FusionScene đã giữ nó từ bài trên
		isReady = function() return true end,
		new = function(element, look, parent)
			local dragon = fake.load(LOOK[stageLook]).new(element, parent, "High")
			table.insert(built, dragon)
			return dragon
		end,
		modelOf = function(dragon) return dragon.model end,
		try = function(dragon, method, ...) if dragon[method] then dragon[method](dragon, ...) end end,
		dress = function() return nil end,
		setFade = function(dragon, fade) faded[dragon] = fade end,
	} do
		rawget(factory, "value")[name] = fn
	end
	local player = fake.new("Folder")
	local Players = fake.players
	local noPlayer = rawget(Players, "GetPlayerByUserId")
	rawset(Players, "GetPlayerByUserId", function() return player end)
	for look in LOOK do
		stageLook = look
		player:SetAttribute("Stage", look)
		player:SetAttribute("CompanionStage", if look == "Adult" then 3 else 2)
		local FusionScene = fake.load("FusionScene")
		local pose, hides, mounted = CFrame.new(0, 0, 0), {}, false
		local function play(at)
			built, faded, hides = {}, {}, {}
			return FusionScene.play({ pair = "SteamSpring", mainKey = "p1", getMain = function() return CFrame.new(0, 5, -3) end, main = "Fire", companion = "Ice",
				aim = Vector3.new(0, 0, -30), at = at or fake.clock, duet = false, quality = "High", reduced = false,
				getPose = function() return if mounted then nil else pose end,
				hideMain = function(hidden) table.insert(hides, { fake.clock, hidden }) end })
		end
		local t0 = fake.clock
		play()
		local gap, most, jump, high, prev = 1e9, 0, 0, 0, {}
		watch(4, function(t)
			local list = {}
			for _, dragon in built do
				if dragon.model.Parent == fake.folder() then table.insert(list, dragon) end
			end
			most = math.max(most, #list)
			for _, dragon in list do
				local at = dragon:GetSpine(0.45).Position
				high = math.max(high, at.Y)
				local old = prev[dragon]
				if old and faded[dragon] == 0 and t > 0.95 then jump = math.max(jump, (at - old[1] - (old[1] - (old[2] or old[1]))).Magnitude) end
				prev[dragon] = { at, old and old[1] }
			end
			if #list == 2 and t > 0.8 and (faded[list[1]] or 1) < 0.5 and (faded[list[2]] or 1) < 0.5 then
				for i = 0, 10 do
					local a, ra = list[1]:GetSpine(i / 10)
					for j = 0, 10 do
						local b, rb = list[2]:GetSpine(j / 10)
						gap = math.min(gap, (a.Position - b.Position).Magnitude - ra - rb)
					end
				end
			end
		end)
		check(look .. " có đủ hai con", most == 2, most)
		check(look .. " hai thân không đâm nhau", gap > 0, gap)
		check(look .. " bay lên cao", high > 6, high)
		check(look .. " đường bay không giật", jump < 1.6, jump)
		check(look .. " ẩn rồng thật rồi trả đúng một lần", #hides == 2 and hides[1][2] and not hides[2][2] and math.abs(hides[1][1] - t0 - 0.8) < 0.05 and math.abs(hides[2][1] - t0 - 2.9) < 0.05, #hides)
		check(look .. " dọn sạch", empty(), #fake.folder():GetChildren())
		-- dừng giữa màn, nhảy lên lưng giữa màn: rồng thật phải hiện lại
		local h = play()
		watch(1.2)
		h:Stop()
		watch(2)
		check(look .. " Stop thì rồng thật hiện lại", #hides == 2 and not hides[2][2] and empty(), #hides)
		play()
		watch(1.2)
		mounted = true
		watch(0.05)
		check(look .. " leo lên lưng thì trả rồng thật ngay", #hides == 2 and not hides[2][2], #hides)
		watch(4)
		-- đang cưỡi từ đầu (ca chính): không diễn thay; rồng thật chở người bay lên rồi về đúng chỗ, không giật
		local moves, high2, side, step, old, nils = 0, 0, 0, 0, Vector3.zero, 0
		local function ride()
			moves, high2, side, step, old, nils = 0, 0, 0, 0, Vector3.zero, 0
			built, faded, hides = {}, {}, {}
			return FusionScene.play({ pair = "SteamSpring", mainKey = "p1", getMain = function() return CFrame.new(0, 5, -3) end, main = "Fire", companion = "Ice",
				aim = Vector3.new(0, 0, -30), at = fake.clock, duet = false, quality = "High", reduced = false, getPose = function() return pose end,
				hideMain = function(hidden) table.insert(hides, { fake.clock, hidden }) end,
				moveMain = function(offset)
					if not offset then nils += 1 return end
					local p = offset.Position
					moves += 1
					high2, side = math.max(high2, p.Y), math.max(side, Vector3.new(p.X, 0, p.Z).Magnitude)
					step, old = math.max(step, (p - old).Magnitude), p
				end })
		end
		player:SetAttribute("Mounted", true)
		mounted = false
		ride()
		watch(4)
		check(look .. " đang cưỡi thì không ẩn rồng, không diễn thay", #hides == 0 and #built <= 1 and empty(), `{#hides} {#built}`)
		check(look .. " chở người bốc lên 5-10 stud, lượn dưới 6 stud", high2 > 5 and high2 < 10 and side > 1.5 and side < 6, `cao {high2}, ngang {side}`)
		check(look .. " đường bay liền mạch, về đúng chỗ rồi mới trả", step < 0.9 and old.Magnitude < 0.6 and nils == 1 and moves > 120, `bước {step}, cuối {old.Magnitude}, {nils} lần trả`)
		local h2 = ride()
		watch(1.4)
		h2:Stop()
		watch(2)
		check(look .. " Stop lúc đang bay thì trả rồng ngay", nils == 1 and empty(), nils)
		player:SetAttribute("Mounted", false)
	end
	rawset(Players, "GetPlayerByUserId", noPlayer)
end

-- chỉ đo phần tính toán của chiêu: Stage rỗng, vì Instance giả chậm hơn Roblox thật nhiều lần (số thật đo trong Studio)
print("== 12 chiêu cùng lúc ==")
do
	local none = function() end
	fake.load("Common").newStage = function() return { solid = none, begin = none, finish = none, destroy = none } end
	local nothing = { emit = none, beam = none, flat = none, light = none, finish = none, close = function() return 0 end, fx = 1, big = 1 }
	fake.load("Soft").open = function() return nothing end
	local Skills = fake.load("Skills")
	for i = 0, 11 do
		local id = IDS[i % 8 + 1]
		Skills.play(id, { origin = ORIGIN + Vector3.new(i * 8, 0, 0), aim = AIM, getMouth = function() return CFrame.new(ORIGIN) end, getTargets = function() return TARGETS end,
			element = Balance.skills[id].element, quality = "High", reduced = false, mine = i == 0, seed = i }) -- như trong trận: một của mình, 11 của người khác (Skills tự hạ một bậc)
	end
	local clock = os.clock
	local worst, sum, n = 0, 0, 0
	for _ = 1, 60 do
		local from = clock()
		fake.frame(H)
		local ms = (clock() - from) * 1000
		sum += ms
		n += 1
		worst = math.max(worst, ms)
	end
	-- Vector3 của lune là userdata nên chậm hơn Roblox khoảng 2,5 lần. Trong Studio cùng cảnh này: 1,9-2,5 ms (đo 25/12)
	check("12 chiêu không nặng thêm", sum / n < 9, sum / n)
	print(string.format("  12 chiêu: trung bình %.2f ms, tệ nhất %.2f ms", sum / n, worst))
end

print(`\nKết quả: {passed} đạt, {failed} lỗi`)
if failed > 0 then error("có bài kiểm tra lỗi") end
