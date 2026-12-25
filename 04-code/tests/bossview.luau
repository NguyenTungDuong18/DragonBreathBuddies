-- Mộc Tinh, gốc tre ma, rễ trói, vòng gai ngoài Roblox: tools/lune run tests/bossview.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local E = require("./boss_env")
local Boss, Props, stage = E.Boss, E.Props, E.stage
local CF, V3 = E.roblox.CFrame, E.roblox.Vector3
local H = 1 / 60
local passed, failed = 0, 0
local function check(name, cond, detail)
	if cond then passed += 1 else
		failed += 1
		print("  HỎNG " .. name .. (if detail then ": " .. tostring(detail) else ""))
	end
end
local function sane(mob)
	for _, cf in mob.pose do
		for _, c in { cf:GetComponents() } do
			if c ~= c or math.abs(c) > 200 then return false end
		end
	end
	return true
end
local function boss(kind)
	local m = Boss.new(kind or "MocTinh", stage, "High")
	m:SetPose(CF.new())
	m:SetState("Idle")
	for _ = 1, 60 do m:Update(H) end
	return m
end

-- 1. Hạn tam giác từng mức (đặc tả boss2: Cao dưới 60.000 tính cả hoa, mức Nhẹ dưới 15.000), mỗi lưới dưới 20.000, dữ liệu dưới 2,5 MB; xương của từng lớp là con của bộ xương chung, đúng chỗ
for name, lim in { BossMocTinhHigh = 48000, BossMocTinhLow = 21500, BossMocTinhPotato = 9500, BossRoot = 1600, BossRootLight = 450, BossStump = 3900, BossStumpLight = 1500, BossThorn = 420 } do
	local d = E.data[name]
	local sum, most, place = 0, 0, {}
	for _, b in d.bones do place[b.name] = b end
	for key, layer in d.layers do
		most = math.max(most, layer.mesh.triangles)
		sum += layer.mesh.triangles
		for _, b in layer.bones or {} do
			local full = place[b.name]
			check(`{name}.{key} xương {b.name}`, full and full.pos[1] == b.pos[1] and full.pos[2] == b.pos[2] and (b.parent == 0) == (full.parent == 0) and (b.parent == 0 or layer.bones[b.parent].name == d.bones[full.parent].name))
		end
	end
	check(`{name} trong hạn tam giác`, sum <= lim and most <= 20000, `{sum}, lưới to nhất {most}`)
end
do
	local bytes = 0
	for name in E.data do bytes += #fs.readFile("src/shared/MeshData/" .. name .. ".luau") end
	check("dữ liệu mesh boss dưới 2,5 MB", bytes < 2.5e6, bytes)
	local low = E.data.BossMocTinhLow.layers
	check("mức Nhẹ dưới 15.000 tam giác", low.mesh.mesh.triangles + low.eyes.mesh.triangles < 15000)
end
check("30-64 xương", #E.data.BossMocTinhHigh.bones >= 30 and #E.data.BossMocTinhHigh.bones <= 64, #E.data.BossMocTinhHigh.bones)
for _, quality in { "High", "Medium", "Light", "Potato" } do
	for _, kind in { "MocTinh", "GocTreMa", "ReTroi" } do
		local m = Boss.new(kind, stage, quality)
		m:SetPose(CF.new())
		for _ = 1, 30 do m:Update(H) end
		check(`{kind} dựng được ở mức {quality}`, #m.parts >= 1 and sane(m))
		m:Destroy()
	end
end

-- giải nén ra đúng: chỉ số trong tầm, đỉnh nào cũng được dùng, pháp tuyến dài gần 1, trọng số cộng lại 255, hộp bao ôm bộ xương
for packed, bones in E.meshes do
	local used, bad, data = {}, 0, {}
	for key, value in packed do
		if type(value) == "string" then data[key] = buffer.fromstring(value) end
	end
	for i = 0, packed.triangles * 3 - 1 do used[buffer.readu16(data.tri, i * 2)] = true end
	for i = 0, packed.vertices - 1 do
		local x, y, z = buffer.readi8(data.nrm, i * 3), buffer.readi8(data.nrm, i * 3 + 1), buffer.readi8(data.nrm, i * 3 + 2)
		local sum = 0
		if packed.bw then
			for k = 0, 3 do
				sum += buffer.readu8(data.bw, i * 4 + k)
				if buffer.readu8(data.bw, i * 4 + k) > 0 and buffer.readu8(data.bi, i * 4 + k) >= #bones then bad += 1 end
			end
		else sum = 255 end
		if not used[i] or math.abs(math.sqrt(x * x + y * y + z * z) - 126) > 4 or sum ~= 255 then bad += 1 end
		if packed.uv and not (buffer.readf32(data.uv, i * 8) >= 0 and buffer.readf32(data.uv, i * 8 + 4) <= 1) then bad += 1 end
	end
	check("mesh giải nén nguyên vẹn", bad == 0 and #packed.pos == packed.vertices * 6, bad)
end

-- 2. Mọi đòn: không NaN, mốc trúng đúng giờ, tự về dáng nghỉ
for _, act in { "Sweep", "Roots", "Slam", "Roar", "Rage", "Dazed", "Appear", "Ring", "Defeat", "KhongCo" } do
	for _, fps in { 20, 60, 144 } do
		local m, hit, t = boss(), nil, 0
		m.onImpact = function() hit = hit or t end
		local T = if act == "Dazed" then 6 elseif act == "Appear" then 4 elseif act == "Defeat" then 5 else 1
		m:Act(act, T)
		local good = true
		for _ = 1, math.ceil(8 * fps) do
			t += 1 / fps
			m:Update(1 / fps)
			good = good and sane(m)
		end
		check(`{act} {fps}fps không NaN`, good)
		if act == "Sweep" or act == "Roots" or act == "Slam" then
			check(`{act} {fps}fps trúng đúng giờ`, hit and math.abs(hit - T) <= 1.01 / fps, hit)
		end
		check(`{act} {fps}fps kết thúc`, (m.act == nil) == (act ~= "Defeat"))
		m:Destroy()
	end
end

-- 3. Quật Cành: đầu ngón ở thẳng trước mặt, thấp, vươn xa và nhanh nhất quanh lúc hitAt
do
	local m = boss()
	for _, side in { "HandR", "HandL" } do -- hai tay thay phiên
		m:Act("Sweep", 1.5) -- gồng thật của Balance.Boss
		local best, bestAt, last, at = 0, 0, nil, nil
		for i = 1, 136 do
			m:Update(H)
			local p = m:GetAnchor(side).Position
			if last and (p - last).Magnitude > best then best, bestAt = (p - last).Magnitude, i * H end
			last = p
			if i == 90 then at = p end
		end
		check(side .. " quét ngang trước mặt lúc trúng", math.abs(math.deg(math.atan2(at.X, -at.Z))) < 22, at)
		local far = math.sqrt(at.X ^ 2 + at.Z ^ 2)
		print(`  {side} lúc trúng: vươn {far}, cao {at.Y}`)
		check(side .. " vươn đúng tầm đòn 24, thấp ngang người cưỡi", far > 22 and far < 26 and at.Y < 11 and at.Y > 0, at)
		check(side .. " nhanh nhất quanh hitAt", math.abs(bestAt - 1.5) < 0.12, bestAt)
	end
	m:Destroy()
end

-- 4. Chân đặt xuống không trượt, có mốc bước, đi thẳng, đi vòng, quay tại chỗ, cả khi thân giật
for _, path in { "straight", "curve", "turn" } do
	local m, steps, slip, clear = boss(), 0, 0, 99
	m.onStep = function(p, s) steps += 1 check("mốc bước hợp lệ", p.Y == 0 and s > 0 and s <= 1) end
	local cf, last, yaw = CF.new(), {}, 0
	for i = 1, 600 do
		local w = if path == "straight" then 0 elseif path == "curve" then 0.5 else 0.9
		yaw += w * H
		local pos = cf.Position + (if path == "turn" then V3.zero else CF.Angles(0, yaw, 0).LookVector * 5 * H)
		cf = CF.new(pos) * CF.Angles(0, yaw, 0)
		m:SetPose(cf) m:SetSpeed(if path == "turn" then 0 else 5)
		if i % 40 == 0 then m:Hurt(V3.new(1, 0, 0), 1) end
		m:Update(H)
		for k, leg in m.legData do
			local ankle = Boss._test.toWorld(m, Boss._test.worldOf(m, leg.a)).Position
			if m.gait.group ~= leg.group then
				if last[k] then slip = math.max(slip, (ankle - last[k]).Magnitude) end
				last[k] = last[k] or ankle
			else
				last[k] = nil
			end
			clear = math.min(clear, ankle.Y)
		end
	end
	check(path .. " có bước", steps >= 7, steps)
	check(path .. " chân trượt dưới 0,3 stud", slip < 0.3, slip)
	check(path .. " cổ chân không chìm", clear > m.ankleH - 0.3, clear)
	m:Destroy()
end

-- 5. Khiên, choáng, giận, dùng lại từ kho
do
	local m = boss()
	m:Act("Rage", 2) m:SetState("Attack")
	for _ = 1, 300 do m:Update(H) end
	check("khiên còn suốt Rừng Nổi Giận", m.shieldA.x > 0.9)
	m:SetState("Stagger") m:Act("Dazed", 6)
	for _ = 1, 120 do m:Update(H) end
	check("choáng thì khiên tắt, lõi sáng, cửa ngực mở", m.shieldA.x < 0.1 and m.coreA > 0.8 and m.ch.door > 0.9)
	check("choáng thì gục thấp", m:GetAnchor("Head").Position.Y < 35, m:GetAnchor("Head").Position.Y)
	m:SetHpRatio(0.4)
	for _ = 1, 600 do m:Update(H) end
	check("dưới nửa máu thì giận", m.anger.x > 0.9 and m.ch.brow > 0.8)
	local seen, hidden = {}, {}
	local function look()
		for _, item in m.parts do
			seen[item.name] = item.part.Transparency
			hidden[item.name] = item.part.CFrame.Position.Magnitude > 20 -- tắt = dời ra sau camera, độ trong không chạm 0 hay 1
		end
	end
	look()
	check("dưới nửa máu: mạch tím hiện, hai cành gãy gục", seen.cracks < 0.4 and not hidden.cracks and hidden.bloom and m.snap.L.x > 1.4 and m.snap.R.x < -1.5, seen.cracks)
	m:SetState("Purify")
	for _ = 1, 330 do m:Update(H) end
	check("thanh tẩy: ác mộng bong hết, hoa nở", m.darkA < 0.02 and m.bloomA > 0.98 and m.ch.brow < 0)
	look()
	check("thanh tẩy: gai, mắt, mạch tím tắt hẳn, hoa đặc", hidden.dark and hidden.eyes and hidden.cracks and not hidden.bloom and seen.bloom < 0.03)
	check("thanh tẩy: đứng thẳng làm cây, không cúi chào", m:GetAnchor("Head").Position.Y > 32, m:GetAnchor("Head").Position.Y)
	m:SetState("Idle") m:SetState("Spawn")
	m:Update(H)
	check("dùng lại từ kho: trồi lên từ đầu", m.act and m.act.name == "Appear" and m.sinkS < -25 and m.darkA == 1 and m.anger.x < 0.01 and m.snap.L.x < 0.01)
	m:Destroy()
end
for _, kind in { "GocTreMa", "ReTroi" } do
	local m = boss(kind)
	m:SetState("Spawn")
	local good = true
	for i = 1, 240 do
		if i == 90 and kind == "ReTroi" then
			local near, far, top = 99, 0, 0
			for b = 1, m.count do
				local p = Boss._test.worldOf(m, b).Position
				local r = math.sqrt(p.X ^ 2 + p.Z ^ 2)
				near, far, top = math.min(near, r), math.max(far, r), math.max(top, p.Y)
			end
			check("rễ quấn vòng quanh người, không rối", near > 1.2 and far < 2.8 and top > 3 and top < 5.5, `{near} {far} {top}`)
		end
		if i == 100 then m:Hurt(V3.new(0, 0, -1), 1) m:Flash() end
		if i == 150 then m:SetState("Purify") end
		m:Update(H)
		good = good and sane(m)
	end
	check(kind .. " không NaN, chìm hết khi thanh tẩy", good and m.sinkS < -m.height, m.sinkS)
	for _, a in { "Head", "Center", "Mouth", "Foot" } do check(kind .. " neo " .. a, typeof(m:GetAnchor(a)) == "CFrame") end
	m:Destroy()
end

-- 6. Vòng gai khớp CombatRules.ringHit; rễ chạy trồi đúng lúc, đúng chỗ
do
	local cwd = process.cwd .. (if process.cwd:sub(-1) == "/" then "" else "/")
	local Rules = luau.load(luau.compile(fs.readFile(cwd .. "src/shared/CombatRules.luau")), { debugName = "rules" })()
	local gaps = { { angle = 40, width = 45 }, { angle = 220, width = 45 } }
	local c, R, T, yaw = V3.new(100, 5, -40), 45, 2.25, 0.7
	local ring = Props.thornRing(c, R, gaps, T, { yaw = yaw, width = 3, parent = stage })
	local t, wrong, seen, most = 0, 0, 0, 0
	while not ring.done do
		t += H
		ring:Update(H)
		if ring.done then break end
		local up = 0
		for _, part in stage:GetChildren() do
			local p = part.CFrame.Position
			if p.Y > c.Y - 1.5 then
				up += 1
				if t <= T and p.Y > c.Y - 0.5 then
					seen += 1
					if not Rules.ringHit(c.X, c.Z, yaw, R / T * t, 3, gaps, p.X, p.Z, 2.4) then wrong += 1 end
				end
			end
		end
		most = math.max(most, up)
	end
	check("gai trồi chỉ ở nơi server tính trúng", seen > 300 and wrong / seen < 0.02, `{wrong}/{seen}`)
	check("vòng gai xong đúng giờ", t > T and t < T + 0.5, t)
	print(`  vòng gai: nhiều nhất {most} gai cùng lúc`)
	local to = V3.new(12, 0, -30)
	local run = Props.rootRun(V3.new(0, 0, -6), to, 1.2, stage)
	local peak, early, rt = 0, 0, 0
	while not run.done do
		rt += H
		run:Update(H)
		for _, part in stage:GetChildren() do
			if part.ClassName == "MeshPart" and not run.done then
				local top = part.CFrame.Position.Y
				if rt < 1.1 then early = math.max(early, top + 6) elseif math.abs(rt - 1.2) < 0.09 then peak = math.max(peak, top + 6) end
			end
		end
	end
	check("rễ trồi đúng hitAt", early < 0.5 and peak > 3, `{early} {peak}`)
	check("rễ rút trong 1 giây", rt < 2.2, rt)
	local n = 0
	local b = Props.bind(function() n += 1 return CF.new(n * 0.01, 3, 0) end, 2, stage)
	for _ = 1, 200 do b:Update(H) end
	check("rễ quấn tự hết", b.done)
	Props.onAct({ act = "Ring", at = 10, hitAt = 12.25, origin = c, range = R, radius = 3, yaw = 0, points = gaps }, 10.1, c, stage)
	Props.onAct({ act = "Roots", at = 10, hitAt = 11.2, origin = to, range = 3 }, 10.1, c, stage)
	Props.onAct({ act = "Rage", at = 10, hitAt = 12, origin = to, range = 0 }, 10.1, c, stage)
	Props.step(H)
	check("onAct dựng vòng gai và rễ", #stage:GetChildren() > 60, #stage:GetChildren())
	for _ = 1, 200 do Props.step(H) end
	check("step tự dọn hết", #stage:GetChildren() == 0, #stage:GetChildren())
end

-- 7. Boss che camera: mờ trong 0,15 giây, viền và lớp phụ dời đi, hết che thì hiện lại, không nhấp nháy
do
	local root = { Position = V3.new(0, 3, 40) }
	E.players.LocalPlayer = { Character = { FindFirstChild = function() return root end } }
	local camera = E.fake.camera
	local kept = camera.CFrame
	local m = boss()
	local parts = {}
	for _, item in m.parts do parts[item.name] = item.part end
	local function look(eye, at) camera.CFrame = CF.lookAt(eye, at) root.Position = at end
	local function run(seconds)
		for _ = 1, math.ceil(seconds / H) do m:Update(H) end
		return parts.mesh.Transparency
	end
	look(V3.new(0, 9, 52), V3.new(0, 3, 40))
	check("người đứng xa boss, camera sau lưng: boss đặc", run(1) == 0, parts.mesh.Transparency)
	look(V3.new(0, 9, -45), V3.new(0, 3, -32))
	check("boss ở sau lưng camera hay trước mặt người đều đặc", run(1) == 0)
	look(V3.new(0, 9, 22), V3.new(0, 3, -16))
	check("boss chen giữa: mờ trong 0,3 giây (kiểm tra mỗi 0,1 giây, chuyển 0,15 giây)", math.abs(run(0.3) - 0.75) < 0.01, parts.mesh.Transparency)
	local far = true
	check("mọi lớp gỗ cùng mờ", parts.limbs.Transparency == parts.mesh.Transparency and parts.crown.Transparency == parts.mesh.Transparency)
	for _, name in { "eyes", "dark", "bloom", "cracks" } do far = far and (parts[name].CFrame.Position - camera.CFrame.Position):Dot(camera.CFrame.LookVector) < -50 end
	check("lớp phụ nằm sau lưng camera", far)
	look(V3.new(0, 9, 52), V3.new(0, 3, 40))
	run(1.5)
	check("hết che: đặc lại, lớp phụ về chỗ", parts.mesh.Transparency == 0 and parts.dark.CFrame.Position.Magnitude < 1)
	look(V3.new(3, 6, 6), V3.new(3, 3, -8))
	check("camera lọt giữa sáu chân: mờ", math.abs(run(0.3) - 0.75) < 0.01)
	local touched = 0
	local last = parts.mesh.Transparency
	for i = 1, 40 do -- lắc qua lại mép mỗi 0,2 giây
		if i % 2 == 0 then look(V3.new(0, 9, 22), V3.new(0, 3, -16)) else look(V3.new(0, 9, 52), V3.new(0, 3, 40)) end
		run(0.2)
		if (last == 0) ~= (parts.mesh.Transparency == 0) then touched += 1 end
		last = parts.mesh.Transparency
	end
	check("lắc camera ở mép: không bật tắt liên tục", touched == 0, touched)
	m:Destroy()
	E.players.LocalPlayer, camera.CFrame = nil, kept
end

-- 7b. Cả trận: không lớp nào có độ trong chạm hoặc rời 0, 1 (mỗi lần là Roblox dựng lại cụm mesh)
do
	local m, flips, last = boss(), 0, {}
	for _, step in { { 1, "Sweep" }, { 0.4, "Rage" }, { 0.4, "Dazed" }, { 0.2, "Roots" }, { 0, "Defeat" } } do
		m:SetHpRatio(step[1])
		m:Act(step[2], 1.5)
		for _ = 1, 400 do
			m:Update(H)
			for _, item in m.parts do
				local solid = item.part.Transparency == 0
				if last[item] ~= nil and last[item] ~= solid or item.part.Transparency == 1 then flips += 1 end
				last[item] = solid
			end
		end
	end
	check("cả trận không dựng lại cụm mesh vì độ trong", flips == 0, flips)
	m:Destroy()
end

-- 7c. Đổ bóng bằng khối gọn, không mesh nào đổ bóng; khối nằm lọt trong thân lúc đứng
do
	for _, kind in { "MocTinh", "GocTreMa", "ReTroi" } do
		local m = boss(kind)
		local heavy = 0
		for _, item in m.parts do if item.part.CastShadow then heavy += 1 end end
		check(kind .. " không mesh nào đổ bóng", heavy == 0 and #m.shades <= 5, heavy)
		for _, s in m.shades do check(kind .. " khối bóng đi theo thân", s.part.CFrame.Position.Magnitude < 60 and s.part.CFrame.Position.Y > 0, s.part.CFrame.Position) end
		m:Destroy()
	end
end

-- 7d. Mẫu da: script chỉ đọc được attribute Maps, nên Maps phải trùng ColorMap; khóa trong dữ liệu mesh phải có mẫu
for _, name in { "BossMocTinhHigh", "BossStump", "BossRoot" } do
	for _, layer in E.data[name].layers do
		if layer.skin then
			local skin = require("@lune/serde").decode("json", fs.readFile(`src/client/World/Skins/{layer.skin}.model.json`))
			check(layer.skin .. " Maps trùng ColorMap", skin.properties.ColorMap == skin.attributes.Maps, skin.attributes.Maps)
		end
	end
end

-- 8. Tạo hủy không rò, không đổi Size, chi phí mỗi khung
do
	for _, kind in { "MocTinh", "GocTreMa", "ReTroi" } do
		for _ = 1, 5 do local m = boss(kind) m:Destroy() end
	end
	check("tạo hủy không rò Instance", #stage:GetChildren() == 0, #stage:GetChildren())
	local source = fs.readFile("src/client/Mobs/BossAnimator.luau") .. fs.readFile("src/client/Mobs/BossProps.luau")
	check("không đổi Size theo khung", not source:find("%.Size%s*=%s*[^\n]*dt") and not source:match("function Mob%.Update.*"):find("%.Size"))
	local all = { boss() }
	for _ = 1, 4 do table.insert(all, boss("GocTreMa")) end
	for _ = 1, 8 do table.insert(all, boss("ReTroi")) end
	all[1]:Act("Sweep", 0.9)
	local best = math.huge
	local stop = os.clock() + 12
	while best >= 1.2 and os.clock() < stop do -- lấy lượt nhanh nhất: máy hay bận việc khác
		local t0 = os.clock()
		for _ = 1, 30 do for _, m in all do m:Update(H) end end
		best = math.min(best, (os.clock() - t0) * 1000 / 30)
	end
	local a, unit = CF.Angles(1, 2, 3), math.huge
	for _ = 1, 40 do -- một phép nhân CFrame lúc này: máy bận bao nhiêu thì hạn nới bấy nhiêu (mốc đo: 1,12 ms khi một phép nhân tốn 0,42 µs)
		local t0 = os.clock()
		for _ = 1, 5000 do local _ = a * a end
		unit = math.min(unit, (os.clock() - t0) * 200)
	end
	print(string.format("  boss + 4 gốc + 8 rễ: %.2f ms mỗi khung (nhân CFrame %.2f µs)", best, unit))
	check("dưới 1,2 ms mỗi khung", best < 1.2 * math.max(1, unit / 0.42), best)
end
print(`bossview: {passed} đạt, {failed} hỏng`)
process.exit(if failed > 0 then 1 else 0)
