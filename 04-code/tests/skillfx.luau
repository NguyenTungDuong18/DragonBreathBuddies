-- tools/lune run tests/skillfx.luau : 8 chiêu + phun hơi + Hợp Hơi + vệt báo bằng MODULE THẬT trong Roblox giả.
-- Kiểm: số vật thể theo chất lượng, không NaN, không đổi Size theo khung, dọn sạch, đúng giờ nổ (+-0,05 s), hạt theo Settings.
local fake = require("../art/vfx/fakeblox")
local CFrame, Vector3 = fake.roblox.CFrame, fake.roblox.Vector3
local Balance = require("../src/shared/Balance/Skills")
local H = 1 / 60
local passed, failed = 0, 0
local function check(name, ok, detail)
	if ok then passed += 1 else failed += 1 end
	if not ok then print((if ok then "  OK   " else "  LỖI  ") .. name .. (if detail then "  [" .. tostring(detail) .. "]" else "")) end
end
local CAP = { High = 60, Medium = 35, Light = 15, Potato = 8 }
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

local function emitted()
	local n = 0
	for _, part in fake.folder() and fake.folder():GetDescendants() or {} do
		if part.ClassName == "ParticleEmitter" then n += rawget(part, "emitted") or 0 end
	end
	return n
end

local function settle() for _ = 1, 40 do fake.frame(H) end end -- chờ mesh dựng xong (task.wait)

print("== Tám chiêu ==")
for _, id in IDS do
	local P = Balance.skills[id]
	for quality, cap in CAP do
		local Skills = fake.load("Skills")
		Skills.preload(P.element, quality)
		settle()
		local before, warns = fake.cloned, #fake.warnings
		local handle = Skills.play(id, {
			origin = ORIGIN, aim = AIM, getMouth = function() return CFrame.new(ORIGIN) end,
			getTargets = function() return TARGETS end, element = P.element, quality = quality, reduced = false, mine = true, seed = 3,
		})
		local peakAll, peakVisible, frames, blastSeen, lastEmit = 0, 0, 0, nil, emitted()
		local sizes, writes, kinds = {}, 0, {}
		local t = 0
		while fake.running() and t < 8 do
			fake.frame(H)
			t += H
			frames += 1
			local folder = fake.folder()
			if folder then
				peakAll = math.max(peakAll, #folder:GetChildren())
				for _, part in folder:GetChildren() do
					if part.ClassName == "MeshPart" then
						if sizes[part] ~= nil and sizes[part] ~= part.Size then writes += 1 end
						sizes[part] = part.Size
						kinds[part.Name] = kinds[part.Name] or {}
						kinds[part.Name][tostring(part.Size)] = true
					end
				end
			end
			peakVisible = math.max(peakVisible, #fake.visible())
			local now = emitted()
			local want = if quality == "High" then 12 elseif quality == "Medium" then 6 else 3
			if id == "StormChain" then want /= 2 end -- xích sét bắn ít hạt mỗi mục tiêu
			if not blastSeen and now - lastEmit >= want then blastSeen = t end
			lastEmit = now
		end
		local name = `{id} {quality}`
		check(name .. " số vật thể <= " .. cap, peakAll <= cap, peakAll)
		check(name .. " có hình", peakVisible > 0 or quality == "Potato")
		check(name .. " tự dọn", not fake.running() and (fake.folder() == nil or #fake.folder():GetChildren() == 0), t)
		check(name .. " không đổi Size theo khung", writes <= 3, writes)
		check(name .. " không cảnh báo", #fake.warnings == warns, fake.warnings[#fake.warnings])
		check(name .. " không dài quá", t < 7, t)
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
			check("FireBall Stop tắt trong 0,3 s", left <= 20 and #fake.folder():GetChildren() == 0, left)
		end
	end
end

-- chạy n giây, đếm số vật thể lớn nhất và số lần một mảnh đổi Size
local function watch(seconds, each)
	local peak, writes, sizes = 0, 0, {}
	local t = 0
	while t < seconds and (fake.running() or t < 0.05) do
		if each then each(t) end
		fake.frame(H)
		t += H
		local folder = fake.folder()
		local parts = if folder then folder:GetChildren() else {}
		peak = math.max(peak, #parts)
		for _, part in parts do
			if part.ClassName == "MeshPart" then
				if sizes[part] and sizes[part] ~= part.Size then writes += 1 end
				sizes[part] = part.Size
			end
		end
	end
	return peak, writes, t
end
-- bảng vệt báo nghỉ thì ở lại trong cảnh với mọi Beam đã tắt (gỡ ra là Roblox dựng lại cả cụm mesh)
local function empty()
	for _, part in fake.folder() and fake.folder():GetChildren() or {} do
		if part.Name ~= "VetBao" then return false end
		for _, beam in part:GetChildren() do
			if beam.ClassName == "Beam" and beam.Enabled then return false end
		end
	end
	return true
end

-- hình của hai chiêu: Cầu Lửa bật cao rồi nhường chỗ cho quái, Vườn Băng nở thành sóng và khóa chân
print("== Hình Cầu Lửa, Vườn Băng ==")
do
	local META = fake.load("Common").META
	-- các xương (vị trí thế giới) của mọi mảnh đang hiện có tên mesh
	local function bonesOf(mesh)
		local list, parts = {}, 0
		for _, part in fake.visible() do
			if part.Name == mesh then
				parts += 1
				local rest = META[mesh].rest
				for _, bone in part:FindFirstChild("root")._children do
					local i = tonumber(bone.Name:sub(2)) * 3
					table.insert(list, part.CFrame.Position + Vector3.new(rest[i - 2], rest[i - 1], rest[i]) + bone.Transform.Position)
				end
			end
		end
		return list, parts
	end
	local function count(mesh)
		local n = 0
		for _, part in fake.visible() do if part.Name == mesh then n += 1 end end
		return n
	end
	local function cast(id, aim)
		local Skills, P = fake.load("Skills"), Balance.skills[id]
		Skills.preload(P.element, "High")
		settle()
		Skills.play(id, { origin = ORIGIN, aim = aim, getMouth = function() return CFrame.new(ORIGIN) end, getTargets = function() return { Vector3.new(0, 3, -14), Vector3.new(4, 3, -22) } end,
			element = P.element, quality = "High", reduced = false, mine = true, seed = 3 })
		return P
	end
	local blast = blastAt("FireBall", Balance.skills.FireBall)
	cast("FireBall", AIM)
	local high, wide, low, burst, late = 0, 0, 0, 0, 0
	local function out(p) return Vector3.new(p.X - AIM.X, 0, p.Z - AIM.Z).Magnitude end
	watch(5, function(t)
		local s = t - blast
		if s > 0.02 and s < 0.12 then burst = math.max(burst, count("VfxFireBurst")) end
		if s > 0.16 then late = math.max(late, count("VfxFireBurst")) end
		for _, p in bonesOf("VfxFlameHorn") do
			if s < 0.4 then high = math.max(high, p.Y) wide = math.max(wide, out(p)) else low = math.max(low, p.Y) end
		end
	end)
	check("Cầu Lửa lõi sáng bung rồi tắt", burst == 1 and late == 0, `{burst} {late}`)
	check("Cầu Lửa lưỡi lửa cao 5-7,5, trong bán kính nổ", high > 5 and high < 7.5 and wide > 5.5 and wide <= 8.1, `cao {high}, rộng {wide}`)
	check("Cầu Lửa vùng cháy thấp, không che quái", low > 1 and low < 3, low)

	local P = cast("IceGarden", AIM)
	local first, all, feet, after = nil, 0, 0, 0
	watch(5, function(t)
		local _, n = bonesOf("VfxIceBloom")
		if n > 0 and not first then first = n end
		if t > P.delay and t < P.delay + 0.1 then all = math.max(all, n) end
		if t > P.delay + 0.2 and t < P.delay + P.freezeTime then feet = math.max(feet, count("VfxIceFoot")) end
		if t > P.delay + P.freezeTime + 0.45 then after = math.max(after, n + count("VfxIceFoot")) end
	end)
	check("Vườn Băng 8-10 cụm, nở dần từ trong ra", all >= 8 and all <= 10 and first < all, `{first} rồi {all}`)
	check("Vườn Băng khóa chân đúng số quái trong vùng", feet == 1, feet)
	check("Vườn Băng hết giờ thì vỡ gọn", after == 0, after)
end

print("== Phun hơi không giới hạn ==")
local BREATH_CAP = { High = 60, Medium = 35, Light = 15, Potato = 8 }
for _, element in { "Fire", "Wind", "Ice", "Storm" } do
	for quality, cap in BREATH_CAP do
		local Breath = fake.load("Breath")
		coroutine.wrap(fake.load("Common").preload)(quality) -- hàm này nhường luồng
		settle()
		local aim = 0
		local handle = Breath.start(element, function() return CFrame.new(math.sin(aim) * 4, 5, 0) end, function() return Vector3.new(12 * math.sin(3 * aim), 4, -24) end, quality, false)
		local lit = nil
		watch(1.5, function(t)
			aim = t
			if not lit and #fake.visible() > 0 then lit = t end
		end)
		local made = fake.created.MeshPart
		local cloned = fake.cloned
		local peak, writes = watch(if quality == "High" then 20 else 5, function(t) aim = t end)
		local name = `Breath {element} {quality}`
		check(name .. " có hình dưới 0,1 s", lit ~= nil and lit < 0.1, lit)
		check(name .. " số vật thể <= " .. cap, peak <= cap, peak)
		check(name .. " giữ lâu không đổi Size", writes == 0, writes)
		check(name .. " giữ lâu không sinh thêm mảnh", fake.created.MeshPart == made and fake.cloned - cloned <= 12, fake.cloned - cloned)
		handle:Stop()
		local _, _, off = watch(3)
		check(name .. " tắt mềm rồi dọn sạch", off > 0.3 and off < 1.3 and empty(), off)
	end
end

print("== HitFx ==")
for quality, cap in CAP do
	local HitFx = fake.load("HitFx")
	local opts = { quality = quality, reduced = false }
	for _, element in { "Fire", "Wind", "Ice", "Storm" } do HitFx.hit(element, Vector3.zero, Vector3.zAxis, "Skill", opts) end
	settle()
	local n = 0
	local peak, writes = watch(3, function(t)
		while n < t * 20 do
			n += 1
			HitFx.hit(({ "Fire", "Wind", "Ice", "Storm" })[n % 4 + 1], Vector3.new(n % 5, 3, 0), Vector3.zAxis, ({ "Breath", "Skill", "Fusion" })[n % 3 + 1], opts)
		end
	end)
	check(`hit {quality} 20 lần/giây: vật thể <= {cap}`, peak <= cap, peak)
	local _, _, off = watch(4)
	check(`hit {quality} tự dọn`, off < 2 and empty(), off)
	local dragon = Vector3.new(20, 4, 0)
	HitFx.purify(Vector3.new(0, 3, 0), 5, { quality = quality, reduced = false, toward = function() dragon += Vector3.new(0.1, 0, 0) return dragon end })
	local last = 0
	local p2, _, off2 = watch(3, function(t)
		for _, part in fake.folder() and fake.folder():GetChildren() or {} do
			for _, trail in if part.Name == "DomDom" then part:GetChildren() else {} do
				if trail.ClassName == "Trail" and trail.Enabled then last = t end
			end
		end
	end)
	check(`purify {quality} gọn và dọn sạch`, p2 <= 20 and off2 < 1.6 and empty(), `{p2} mảnh, {off2} s`)
	check(`purify {quality} đom đóm về tới trong 1,2 s`, last > 0.8 and last < 1.2, last)
	for name, run in {
		dash = function() HitFx.dash(CFrame.new(0, 3, 0), CFrame.new(14, 3, 0), "Storm", opts) end,
		levelUp = function() HitFx.levelUp(function() return CFrame.new(0, 3, 0) end, "Fire", opts) end,
		heal = function() HitFx.heal(function() return CFrame.new(0, 3, 0) end, opts) end,
	} do
		run()
		local p, w, o = watch(3)
		check(`{name} {quality}`, p <= 8 and w <= 3 and o < 1.5 and empty(), `{p} mảnh, {w} lần đổi Size, {o} s`)
	end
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
		local peak, _, off = watch(2, function(t)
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
			local handle = play()
			local castPart, peak = nil, 0
			watch(8, function(t)
				local rigs = 0
				for _, part in fake.folder():GetChildren() do
					if part.Name == "ChieuHat" then rigs += 1 end
				end
				if not castPart and (rigs >= 2 or fake.folder():FindFirstChild("LocLuaHat")) then castPart = t end
				peak = math.max(peak, #fake.visible())
			end)
			local name = `{pair} {quality}{if duet then " song hợp" else ""}`
			local want = if pair == "FireTornado" then 1.3 else 1.6
			check(name .. " nổ đúng giờ (+-0,05)", castPart ~= nil and math.abs(castPart - want) <= 0.05 and math.abs(handle.castAt - t0 - 1.6) < 1e-6, castPart)
			check(name .. " có hình, dọn sạch", peak > 0 and empty(), peak)
			check(name .. " không cảnh báo", #fake.warnings == warns, fake.warnings[#fake.warnings])
			if pair ~= "FireTornado" then
				check(name .. " số vật thể", peak <= cap * 1.5, peak) -- màn hợp thể đang tan gối lên chiêu của cặp
			end
			local h2 = play()
			watch(1)
			h2:Stop()
			local _, _, off = watch(6)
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
		play() -- đang cưỡi từ đầu
		watch(4)
		check(look .. " đang cưỡi thì không diễn thay", #hides == 0 and empty(), #hides)
	end
	rawset(Players, "GetPlayerByUserId", noPlayer)
end

-- chỉ đo phần tính toán của chiêu: Stage rỗng, vì Instance giả chậm hơn Roblox thật nhiều lần (số thật đo trong Studio)
print("== 12 chiêu cùng lúc ==")
do
	local none = function() end
	fake.load("Common").newStage = function() return { put = none, skin = none, rigid = none, begin = none, finish = none, destroy = none } end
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
