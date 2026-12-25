-- Kiểm tra dáng người khi lên, cưỡi, xuống rồng: tools/lune run tests/ride.luau
-- Điều cần chắc chắn: không khung hình nào bị giật, ở cả 60 và 25 hình/giây; không kẹt; không NaN.
local Scene = require("./ride_scene")
local lib, Pose, Choreo = Scene.lib, Scene.Pose, Scene.Choreo
local CF, V3 = lib.CFrame, lib.Vector3
local passed, failed = 0, 0
local function check(name, ok, detail)
	if ok then passed += 1 else failed += 1 end
	print((if ok then "  OK   " else "  LỖI  ") .. name .. (if detail then "  [" .. tostring(detail) .. "]" else ""))
end
-- Đo bước nhảy lớn nhất của khớp (rad/giây) và của thân (stud/giây)
local function meter(scene)
	local m = { joint = 0, jointName = "", body = 0, bodyAt = 0, spin = 0, low = math.huge }
	local before, frame = nil, nil
	function m.read(dt)
		local now = table.clone(scene.body.final)
		for name, q in now do
			for _, c in { q:GetComponents() } do assert(c == c and math.abs(c) < 60, "NaN ở " .. name) end
			if before then
				local w = Pose.rotvec(before[name].Rotation:ToObjectSpace(q.Rotation)).Magnitude / dt
				if w > m.joint then m.joint, m.jointName = w, string.format("%s %.2fs", name, scene.t) end
			end
		end
		local f = scene.body.frame
		if frame then
			local v = (f.Position - frame.Position).Magnitude / dt
			if v > m.body then m.body, m.bodyAt = v, scene.t end
			m.spin = math.max(m.spin, Pose.rotvec(frame.Rotation:ToObjectSpace(f.Rotation)).Magnitude / dt)
		end
		for _, cf in Pose.jointWorld(scene.body) do if cf.Position.Y < m.low then m.low, m.lowAt = cf.Position.Y, scene.t end end
		before, frame = now, f
	end
	return m
end
local AT = { Youth = CF.new(7.5, 0, 1.2), Adult = CF.new(14, 0, 5) * CF.Angles(0, 1, 0) }
for _, kind in { "Youth", "Adult" } do
	for _, fps in { 60, 25 } do
		for _, case in { "Full", "Short", "Catch", "Quick", "Skip" } do
			local s = Scene.new({ kind = kind, dragonAt = AT[kind] })
			if case == "Catch" or case == "Quick" then s.root = CF.new(0, s.seat.Y, 0) s.body.frame = s.root end -- lên giữa trời
			local m = meter(s)
			local dt = 1 / fps
			local ch = s:mount({ reduced = case == "Short", late = case == "Catch", quick = case == "Quick" })
			local want = if case == "Skip" then "Full" else case
			check(`{kind} {fps} hình/giây {case}: chọn đúng màn`, ch.variant == want, ch.variant)
			if case == "Quick" then check("  nhảy nhanh dưới 0,6 giây", ch.length <= 0.6, ch.length) end
			local skipAt = if case == "Skip" then (if kind == "Adult" then 1.6 else 0.7) else 99
			local settled
			local rootBefore, rootFast = s.root.Position, 0
			while s.t < 4 do
				if s.t >= skipAt and s.choreo then Choreo.skip(s.choreo) skipAt = 99 end
				s:step(dt)
				m.read(dt)
				rootFast = math.max(rootFast, (s.root.Position - rootBefore).Magnitude / dt)
				rootBefore = s.root.Position
				if not s.choreo and not settled then settled = s.t end
			end
			local limit = 30.5
			check(`  khớp không giật`, m.joint < limit, string.format("%.1f rad/s ở %s", m.joint, m.jointName))
			check(`  thân không nhảy chỗ`, m.body < (if case == "Quick" then 52 else 46), string.format("%.1f stud/s lúc %.2f", m.body, m.bodyAt))
			check(`  nhân vật vật lý đi hợp lệ`, rootFast < 42, string.format("%.1f stud/s", rootFast))
			check(`  không lún xuống đất`, m.low > -0.15, string.format("%.2f lúc %.2f", m.low, m.lowAt))
			local home = Scene.Style.frame(kind, s.dragon, s.rig)
			check(`  cuối cùng ở đúng chỗ cưỡi`, (s.body.frame.Position - home.Position).Magnitude < 0.05 and (s.root.Position - home.Position).Magnitude < 1.6, string.format("%.2f / %.2f", (s.body.frame.Position - home.Position).Magnitude, (s.root.Position - home.Position).Magnitude))
			if case == "Full" then
				local names = {}
				for _, e in s.events do table.insert(names, string.format("%s %.2f", e.kind, e.t)) end
				-- hiệu ứng cũ giữ nguyên; thêm tiếng bước chạy, bật, lộn, đáp (AudioBridge.cue). Mỗi tên xuất hiện đúng số lần
				local count = {}
				for _, e in s.events do count[e.kind] = (count[e.kind] or 0) + 1 end
				local need = if kind == "Adult" then { AdultLeap = 1, AdultLand = 1, AdultRoar = 1, MountLeap = 1, MountFlip = 1, MountLand = 1 } else { YouthHop = 1, YouthSit = 1, MountLeap = 1, MountLand = 1 }
				local good = (count.MountRunStep or 0) >= (if kind == "Adult" then 4 else 2)
				for name, n in need do good = good and count[name] == n end
				check(`  đủ hiệu ứng và tiếng`, good, table.concat(names, ", "))
			end
		end
		-- cưỡi: chạy, bay, bay nhanh, lơ lửng, phun ra sau, bổ nhào, đổi liên tục
		local s = Scene.new({ kind = kind, dragonAt = AT[kind] })
		s:mount({ late = true })
		local dt = 1 / fps
		while s.t < 1.5 do s:step(dt) end
		local m = meter(s)
		local relative = 0
		local plan = { { v = V3.new(0, 0, -28) }, { v = V3.new(20, 12, -20), f = true }, { v = V3.new(0, 4, -45), f = true }, { f = true, v = V3.zero }, { f = true, v = V3.zero, b = true }, { f = true, v = V3.new(-40, -20, 5) }, { f = true, v = V3.new(30, 0, 20), b = true }, { v = V3.zero } }
		for _, leg in plan do
			for _ = 1, math.floor(2.2 * fps) do
				s:step(dt, { velocity = leg.v, flying = leg.f, breath = if leg.b then s.root.Position + V3.new(8, -6, 14) else nil })
				local last = s.lastRoot or s.root
				s.lastRoot = s.root
				m.body = 0
				m.read(dt)
				relative = math.max(relative, m.body - (s.root.Position - last.Position).Magnitude / dt)
			end
		end
		check(`{kind} {fps} hình/giây lúc cưỡi: khớp không giật`, m.joint < 28, string.format("%.1f rad/s ở %s", m.joint, m.jointName))
		check(`  người không văng khỏi rồng`, relative < 14, string.format("%.1f stud/s so với nhân vật", relative))
		-- hai chân người lớn bám lưng
		if kind == "Adult" then
			local w = Pose.jointWorld(s.body)
			local back = Scene.Style.onBack(s.style, s.dragon, -0.3, -0.92)
			check("  bàn chân đứng trên lưng rồng", (w.LeftFoot.Position - back.Position).Magnitude < 0.75, (w.LeftFoot.Position - back.Position).Magnitude)
		end
		s:dismount()
		m = meter(s)
		local t0 = s.t
		local drop = V3.new(0, s.seat.Y - s.root.Position.Y, 0)
		s.root += drop
		s.body.frame += drop
		s.body.raw = nil
		s:step(dt) -- dời độ cao cho đúng mặt đất giả, không tính vào phép đo
		while not s.leave.done and s.t < t0 + 4 do s:step(dt) m.read(dt) end
		check(`{kind} {fps} hình/giây xuống rồng: gọn và không giật`, s.leave.done and s.t - t0 < 2 and m.joint < 34 and m.body < 50, string.format("%.2f giây, khớp %.1f rad/s %s, thân %.1f", s.t - t0, m.joint, m.jointName, m.body))
		check(`  đứng thẳng lại`, s.body.frame.UpVector.Y > 0.99, s.body.frame.UpVector.Y)
	end
end
-- Bệnh cũ: hơi thở bắn ngược. Miệng phải quay về mục tiêu nằm sau lưng khi thân đã xoay
do
	local Flight = lib.flight()
	local state = Flight.new(0, V3.zero)
	state.flying = true
	local env = { position = V3.new(0, 60, 0), actual = V3.zero, groundY = nil, seatHeight = 4, wall = nil, steer = function(_, _, vx, vz) return vx, vz end }
	local target = V3.new(4, -8, 25)
	for _ = 1, 90 do Flight.step(state, { move = V3.zero, look = -V3.zAxis, climb = false, descend = false, jump = false, face = target }, env, 1 / 60) env.actual = state.velocity end
	local look = Flight.rotation(state).LookVector
	check("lơ lửng, mục tiêu sau lưng: rồng xoay lại trong 1,5 giây", look:Dot(V3.new(4, 0, 25).Unit) > 0.85, look)
	for _ = 1, 120 do Flight.step(state, { move = V3.new(0, 0, -1), look = -V3.zAxis, climb = false, descend = false, jump = false, face = V3.new(20, 0, 8) }, env, 1 / 60) env.actual = state.velocity end
	look = Flight.rotation(state).LookVector
	do -- sân boss: trần riêng, đang ở cao thì được ép xuống êm, giữ nút bay lên cũng không vượt
		local s = Flight.new(0, V3.zero)
		s.flying = true
		local e = { position = V3.new(0, 80, 0), actual = V3.zero, groundY = 0, seatHeight = 4, wall = nil, ceiling = 10, steer = env.steer }
		local fastest, top = 0, 0
		for i = 1, 600 do
			Flight.step(s, { move = V3.zero, look = -V3.zAxis, climb = true, descend = false, jump = false }, e, 1 / 60)
			e.actual = s.velocity
			e.position += s.velocity / 60
			fastest = math.max(fastest, -s.velocity.Y)
			if i > 400 then
				top = math.max(top, e.position.Y)
			end
		end
		check("sân boss: trần bay 10 stud", top < 11 and top > 6 and fastest <= 41, `{top} {fastest}`)
	end
	do -- độ nhạy camera, đảo trục dọc: `eye` giả script camera của Roblox, mỗi khung xoay thêm đúng phần chuột đưa vào, ngẩng cúi kẹp ở 80 độ
		local function drag(sensitivity, invert, yawEach, pitchEach, frames, from)
			local yaw, pitch = 0, from or 0
			for _ = 1, frames do
				local function to(y, p) return V3.new(-math.sin(y) * math.cos(p), math.sin(p), -math.cos(y) * math.cos(p)) end
				local before, after = to(yaw, pitch), to(yaw + yawEach, math.clamp(pitch + pitchEach, -math.rad(80), math.rad(80)))
				local see = Flight.turn(before, after, sensitivity, invert) or after
				yaw, pitch = math.atan2(-see.X, -see.Z), math.asin(math.clamp(see.Y, -1, 1))
			end
			return yaw, pitch
		end
		local function near(a, b) return math.abs(a - b) < 0.01 end
		local y1, p1 = drag(1, false, 0.01, 0.01, 50)
		check("độ nhạy 1, không đảo: để nguyên camera của Roblox", near(y1, 0.5) and near(p1, 0.5) and Flight.turn(V3.zAxis, V3.xAxis, 1, false) == nil, `{y1} {p1}`)
		local y2, p2 = drag(2, false, 0.01, 0.01, 50)
		local y3, p3 = drag(0.3, false, 0.01, 0.01, 50)
		check("độ nhạy 2 xoay gấp đôi, 0,3 xoay bằng một phần ba", near(y2, 1) and near(p2, 1) and near(y3, 0.15) and near(p3, 0.15), `{y2} {p2} {y3} {p3}`)
		local y4, p4 = drag(1, true, 0.01, 0.01, 50)
		check("đảo trục: ngẩng thành cúi, trái phải giữ nguyên", near(y4, 0.5) and near(p4, -0.5), `{y4} {p4}`)
		-- kéo hết cỡ rồi kéo ngược lại: không được kẹt ở mức kẹp 80 độ
		local down = select(2, drag(1, true, 0, 0.05, 200))
		local up = select(2, drag(1, true, 0, -0.05, 20, down))
		check("đảo trục: chạm hết cỡ vẫn quay về được", down < -1.2 and up > down + 0.9, `{down} {up}`)
		-- và rồng bay theo hướng nhìn đã đảo
		local fly = Flight.new(0, V3.zero)
		fly.flying = true
		local sky = table.clone(env)
		sky.position, sky.groundY, sky.actual = V3.new(0, 120, 0), nil, V3.zero
		for _ = 1, 90 do Flight.step(fly, { move = V3.new(0, 0, -1), look = V3.new(0, math.sin(p4), -math.cos(p4)), climb = false, descend = false, jump = false }, sky, 1 / 60) sky.actual = fly.velocity end
		check("đảo trục: đẩy lên thì rồng bổ xuống", fly.velocity.Y < -10, fly.velocity)
	end
	check("đang bay: mũi lệch về phía mục tiêu, vẫn bay đúng hướng", look.X > 0.5 and state.velocity.Z < -40, look)
end
-- Ghi vào khớp thật: dựng lại nhân vật từ C0, Transform, C1 rồi so với dáng đã tính (R15 Motor6D, R15 AnimationConstraint, R6)
for _, style in { "Motor6D", "AnimationConstraint", "R6" } do
	local flush
	local Body = lib.body(function(f) flush = f end)
	local children = {}
	local function new(class, props)
		local o = table.clone(props)
		o.IsA = function(_, c) return c == class or (c == "BasePart" and class == "Part") or (c == "Model" and class == "Model") end
		return o
	end
	local character = new("Model", { Name = "Nguoi" })
	character.GetDescendants = function() return children end
	character.FindFirstChild = function(_, n) for _, c in children do if c.Name == n and c.isPart then return c end end return nil end
	local function part(name, size) local p = new("Part", { Name = name, Size = size, Parent = character, isPart = true, CFrame = CF.new() }) p.IsDescendantOf = function() return true end table.insert(children, p) return p end
	local joints = {}
	local function joint(a, b, c0, c1)
		local j
		if style == "AnimationConstraint" then
			j = new("AnimationConstraint", { Name = "J", Transform = CF.new(), Attachment0 = { Parent = a, CFrame = c0 }, Attachment1 = { Parent = b, CFrame = c1 } })
		else
			j = new("Motor6D", { Name = "J", Transform = CF.new(), Part0 = a, Part1 = b, C0 = c0, C1 = c1 })
		end
		table.insert(children, j)
		joints[b.Name] = { j = j, a = a.Name, c0 = c0, c1 = c1 }
	end
	local root = part("HumanoidRootPart", V3.new(2, 2, 1))
	root.CFrame = CF.new(3, 8, -2) * CF.Angles(0, 0.7, 0)
	if style == "R6" then
		local flip = CF.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0)
		local torso = part("Torso", V3.new(2, 2, 1))
		joint(root, torso, flip, flip)
		joint(torso, part("Head", V3.new(2, 1, 1)), CF.new(0, 1, 0) * flip, CF.new(0, -0.5, 0) * flip)
		local R, L = CF.new(0, 0, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0), CF.new(0, 0, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0)
		joint(torso, part("Right Arm", V3.new(1, 2, 1)), CF.new(1, 0.5, 0) * R, CF.new(-0.5, 0.5, 0) * R)
		joint(torso, part("Left Arm", V3.new(1, 2, 1)), CF.new(-1, 0.5, 0) * L, CF.new(0.5, 0.5, 0) * L)
		joint(torso, part("Right Leg", V3.new(1, 2, 1)), CF.new(1, -1, 0) * R, CF.new(0.5, 1, 0) * R)
		joint(torso, part("Left Leg", V3.new(1, 2, 1)), CF.new(-1, -1, 0) * L, CF.new(-0.5, 1, 0) * L)
	else
		local own = { HumanoidRootPart = V3.zero, LowerTorso = V3.new(0, -0.2, 0), UpperTorso = V3.new(0, -0.8, 0), LeftHand = V3.new(0, 0.125, 0), RightHand = V3.new(0, 0.125, 0), LeftFoot = V3.new(0, 0.102, 0), RightFoot = V3.new(0, 0.102, 0) }
		local made = { [""] = root }
		for _, name in Pose.JOINTS do made[name] = part(name, V3.new(1, 0.3, 1)) end
		for _, name in Pose.JOINTS do
			local parent = Pose.PARENT[name]
			local c1 = own[name] or V3.new(0, 0.4, 0)
			local p1 = if parent == "" then V3.zero else (own[parent] or V3.new(0, 0.4, 0))
			joint(made[parent], made[name], CF.new(Pose.defaultRig().rest[name].Position + p1), CF.new(c1))
		end
	end
	local rider = Body.bind(character)
	check(`nối khớp {style}`, rider ~= nil and flush ~= nil)
	local s = Scene.new({ kind = "Adult", dragonAt = AT.Adult })
	s:mount({ late = true })
	for _ = 1, 40 do local goal = s:step(1 / 60) Body.step(rider, goal, 1 / 60, false) end
	flush()
	local built = { HumanoidRootPart = root.CFrame }
	local function build(name)
		if not built[name] then
			local j = joints[name]
			built[name] = build(j.a) * j.c0 * j.j.Transform * j.c1:Inverse()
		end
		return built[name]
	end
	local world, worst = Pose.jointWorld(rider.body), 0
	if style == "R6" then
		-- tay chân R6 phải chĩa cùng hướng với tay chân R15 đã tính
		for _, m in { { "Left Arm", "LeftUpperArm", "LeftHand" }, { "Right Leg", "RightUpperLeg", "RightFoot" }, { "Left Leg", "LeftUpperLeg", "LeftFoot" } } do
			local want = (world[m[3]].Position - world[m[2]].Position).Unit
			local limb = rider.rig.limbs[if m[1] == "Left Arm" then "LA" elseif m[1] == "Left Leg" then "LL" else "RL"]
			local got = build(m[1]):VectorToWorldSpace(limb.whole:Inverse():VectorToWorldSpace(-V3.yAxis))
			worst = math.max(worst, (want - got).Magnitude)
		end
		check("  R6: tay chân đúng hướng", worst < 0.02, worst)
	else
		for _, name in Pose.JOINTS do worst = math.max(worst, ((build(name) * joints[name].c1).Position - world[name].Position).Magnitude) end
		check(`  {style}: mọi khớp đúng chỗ`, worst < 0.01, worst)
	end
end
-- ============ Quỹ đạo từng khung (tests/ride_trace.luau): giật tại chỗ nối, chân trượt, phụ thuộc số hình/giây ============
do
	local Trace = require("./ride_trace")
	local JUNCTIONS = { Youth = { 0.36, 0.70, 0.76, 1.06, 1.30 }, Adult = { 0.30, 0.40, 1.22, 1.38, 2.04, 2.40, 2.70 } }
	for _, kind in { "Youth", "Adult" } do
		for _, fps in { 60, 144 } do
			local r = Trace.record(kind, fps, "mount")
			local worst, at = 0, 0
			for _, j in JUNCTIONS[kind] do
				local a = Trace.peakAccel(r.t, r.frame, j - 0.07, j + 0.07)
				if a > worst then worst, at = a, j end
			end
			check(`{kind} {fps} lên: gia tốc thân quanh các chỗ nối`, worst < 500, string.format("%.0f stud/s² ở mốc %.2f", worst, at))
			local all, allAt = Trace.peakAccel(r.t, r.frame)
			check(`  gia tốc thân cả màn`, all < (if kind == "Adult" then 800 else 450), string.format("%.0f lúc %.2f", all, allAt))
			local spin, spinAt = Trace.peakSpinAccel(r.t, r.frame)
			check(`  gia tốc xoay thân`, spin < (if kind == "Adult" then 600 else 250), string.format("%.0f rad/s² lúc %.2f", spin, spinAt))
			local slip, slipAt = 0, 0
			for i, e in r.reach do
				for limb, d in e do
					if (limb == "LL" or limb == "RL") and d > slip then slip, slipAt = d, r.t[i] end
				end
			end
			check(`  bàn chân bám điểm đặt khi chạm`, slip < 0.35, string.format("%.2f stud lúc %.2f", slip, slipAt))
		end
		for _, fps in { 60, 144 } do
			local r = Trace.record(kind, fps, "dismount")
			local a, at = Trace.peakAccel(r.t, r.frame)
			local ap, apAt = Trace.peakAccel(r.t, r.pelvis)
			check(`  gia tốc chậu thật (cả cú nhún gối)`, ap < 800, string.format("%.0f lúc %.2f", ap, apAt))
			check(`{kind} {fps} xuống: gia tốc thân`, a < (if kind == "Adult" then 600 else 450), string.format("%.0f lúc %.2f", a, at))
		end
		-- độc lập số hình/giây: cùng thời điểm thì thân ở cùng chỗ (so với bản 240 hình/giây)
		for _, mode in { "mount", "dismount" } do
			local ref = Trace.record(kind, 240, mode)
			for _, fps in { 144, 60, 30, "jitter", 20 } do
				local r = Trace.record(kind, fps, mode)
				local d, when = Trace.deviation(ref, r, "frame")
				local limit = if fps == 144 or fps == 60 then 0.1 elseif fps == 20 then 0.45 else 0.25 -- 30 và dt dao động 8-50 ms: chạm đất, đổi trạng thái chỉ biết theo khung
				check(`{kind} {mode} {fps} hình/giây: lệch so với 240`, d < limit, string.format("%.3f stud lúc %.2f", d, when))
			end
		end
	end
	-- bấm F lại giữa màn leo lên: người không bị kéo vọt đi, không đứng hình
	for _, kind in { "Youth", "Adult" } do
		for _, at in (if kind == "Adult" then { 0.5, 1.0, 1.5, 1.9, 2.3 } else { 0.3, 0.6, 0.9, 1.1 }) do
			local r = Trace.record(kind, 60, "interrupt", { at = at })
			local fast = 0
			for i = 2, #r.t do fast = math.max(fast, (r.frame[i].Position - r.frame[i - 1].Position).Magnitude / (r.t[i] - r.t[i - 1])) end
			local a, aAt = Trace.peakAccel(r.t, r.frame)
			check(`{kind} ngắt ở {at}s: không vọt, không giật`, fast < 62 and a < 1700, string.format("%.0f stud/s, %.0f stud/s² lúc %.2f", fast, a, aAt))
		end
	end
	do
		-- đối chứng: không đặt nhân vật vật lý về chỗ đang vẽ (cách cũ) thì người bị kéo đi nhanh hơn hẳn
		local function top(o)
			local r = Trace.record("Adult", 60, "interrupt", o)
			local fast = 0
			for i = 2, #r.t do fast = math.max(fast, (r.frame[i].Position - r.frame[i - 1].Position).Magnitude / (r.t[i] - r.t[i - 1])) end
			return fast
		end
		local old, new = top({ at = 1.0, noSpot = true }), top({ at = 1.0 })
		check("đối chứng: cách cũ (không riderSpot) bị kéo nhanh hơn rõ rệt", old > new * 1.4, string.format("%.0f so với %.0f stud/s", old, new))
	end
	-- người chơi khác: vị trí nhân vật tới trễ 100-300 ms, nấc 20 gói/giây, mất 25% gói. Dáng người vẽ không được phụ thuộc vào nó
	for _, kind in { "Youth", "Adult" } do
		for _, case in { "Full", "Short", "Catch" } do
			local s = Scene.new({ kind = kind, dragonAt = AT[kind] })
			if case == "Catch" or case == "Quick" then s.root = CF.new(0, s.seat.Y, 0) s.body.frame = s.root end
			local ch = s:mount({ reduced = case == "Short", late = case == "Catch" })
			local history, seed, held, worst = {}, 99, s.root, 0
			local clean = Pose.newBody(s.rig)
			Pose.seed(clean, s.root)
			while s.choreo and s.t < 4 do
				local goal = s:step(1 / 60, { velocity = V3.new(12, 0, -6) }) -- người đang di chuyển
				table.insert(history, { s.t, s.root })
				local delay = 0.1 + 0.2 * ((math.floor(s.t * 3) % 3) / 2)
				seed = (seed * 16807) % 2147483647
				if #history % 3 == 0 and seed / 2147483647 > 0.25 then
					for i = #history, 1, -1 do
						if history[i][1] <= s.t - delay then held = history[i][2] break end
					end
				end
				if s.choreo then
					local noisy = Choreo.act(s.choreo, s.dragon, held)
					worst = math.max(worst, (noisy.frame.Position - goal.frame.Position).Magnitude)
				end
			end
			check(`{kind} {case}: máy khác, nhân vật tới trễ/rớt gói mà dáng người không lệch`, worst < 0.02, string.format("%.3f stud", worst))
		end
	end
	-- tên tiếng lạ phải bị bộ âm thanh bỏ qua, không lỗi
	local audio = require("@lune/fs").readFile(require("@lune/process").cwd .. "src/client/Audio/AudioController.luau")
	check("AudioController bỏ qua tên cue lạ", string.find(audio, "MOMENTS[kind] or {}", 1, true) ~= nil)
end
print(`\nKết quả RIDE: {passed} đạt, {failed} lỗi (rồng lớn: {if lib.dragon("Adult", "Fire").real then "model thật" else "Thiếu niên phóng to"})`)
if failed > 0 then error("Có test lỗi") end
