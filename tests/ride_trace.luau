-- Đo quỹ đạo từng khung hình của màn lên, xuống rồng: vận tốc, gia tốc, jerk. Dùng chung cho tests/ride.luau và để báo số liệu.
-- Chạy riêng: tools/lune.exe run tests/ride_trace.luau [Youth|Adult] [fps]
local Scene = require("./ride_scene")
local lib, Pose = Scene.lib, Scene.Pose
local V3 = lib.Vector3
local Trace = {}

local CFrame_new = lib.CFrame.new
local AT = { Youth = lib.CFrame.new(7.5, 0, 1.2), Adult = lib.CFrame.new(14, 0, 5) * lib.CFrame.Angles(0, 1, 0) }
Trace.AT = AT

-- Dòng thời gian dt: số cố định, hoặc "jitter" = 8-50 ms ngẫu nhiên (hạt giống cố định)
local function stepper(fps, seed)
	if fps ~= "jitter" then
		return function() return 1 / (fps :: number) end
	end
	local x = seed or 12345
	return function()
		x = (x * 1103515245 + 12345) % 2147483648
		return 0.008 + (x / 2147483648) * 0.042
	end
end
Trace.stepper = stepper

-- Chạy một màn và ghi lại; kind, fps, mode: "mount" | "dismount"
-- Trả về { t, frame (thân người), root (nhân vật vật lý), dragon (điểm bám của rồng), foot (bàn chân trái/phải), joints, ... }
function Trace.record(kind: string, fps: any, mode: string, opts: any?)
	opts = opts or {}
	local s = Scene.new({ kind = kind, dragonAt = AT[kind] })
	local nextDt = stepper(fps, opts.seed)
	local rec = { t = {}, pelvis = {}, muzzle = {}, neck = {}, reach = {}, raw = {}, frame = {}, root = {}, dragon = {}, seat = {}, joints = {}, foot = {}, state = {}, camera = {}, kind = kind }
	local function take(dt)
		table.insert(rec.t, s.t - (rec.origin or 0))
		table.insert(rec.frame, s.body.frame)
		table.insert(rec.raw, s.body.raw or s.body.frame)
		table.insert(rec.root, s.root)
		table.insert(rec.dragon, s.pose)
		table.insert(rec.seat, s.dragon:GetSeat())
		table.insert(rec.muzzle, s.dragon:GetAnchor("Muzzle"))
		table.insert(rec.neck, (s.dragon:GetSpine(0.2)))
		table.insert(rec.state, s.state)
		local w = Pose.jointWorld(s.body)
		table.insert(rec.pelvis, w.LowerTorso)
		table.insert(rec.foot, { l = w.LeftFoot, r = w.RightFoot, lh = w.LeftHand, rh = w.RightHand })
		table.insert(rec.joints, table.clone(s.body.final))
		-- sai số bám: cổ chân (cổ tay: lòng bàn tay) cách điểm đích bao xa khi trọng số điểm chạm đã cao
		local err = {}
		local names = { LL = "LeftFoot", RL = "RightFoot", LA = "LeftHand", RA = "RightHand" }
		for limb, hold in s.body.contacts do
			if hold.weight > 0.85 then
				local size = s.body.rig.limbs[limb]
				local arm = limb == "LA" or limb == "RA"
				local want = hold.at.Position + hold.gap + (if arm then V3.zero else hold.at.UpVector * size.tip)
				local got = if arm then (w[names[limb]] * lib.CFrame.new(0, -size.tip, 0)).Position else w[names[limb]].Position
				err[limb] = (got - want).Magnitude
			end
		end
		table.insert(rec.reach, err)
	end
	if mode == "mount" then
		s:mount({ reduced = opts.reduced == true })
		rec.choreo = s.choreo
		local limit = 4
		local first = true
		while s.t < limit do
			local dt = nextDt()
			s:step(dt)
			take(dt)
			if first then first = false end
			if not s.choreo and s.t > (opts.after or 0.8) + Scene.Choreo.LENGTH[kind].Full then break end
		end
	elseif mode == "interrupt" then
		-- bấm F lại giữa màn leo lên (opts.at giây): nhân vật vật lý được đặt đúng chỗ người đang được vẽ rồi bật khỏi rồng
		s:mount({})
		while s.t < opts.at - 1e-9 do s:step(math.min(nextDt(), opts.at - s.t)) end
		local spot = s.body.frame
		if not opts.noSpot then
			s.root = CFrame_new(spot.Position) * lib.CFrame.Angles(0, select(2, spot:ToOrientation()), 0)
		end
		s:dismount()
		local t0 = s.t
		rec.origin = t0
		while not s.leave.done and s.t < t0 + 3 do
			local dt = nextDt()
			s:step(dt)
			take(dt)
		end
	else
		s:mount({ late = true })
		while s.t < 1.6 - 1e-9 do s:step(math.min(nextDt(), 1.6 - s.t)) end -- dừng đúng giây 1,6 ở mọi số hình/giây
		s:dismount()
		local drop = V3.new(0, s.seat.Y - s.root.Position.Y, 0)
		s.root += drop
		s.body.frame += drop
		s.body.raw = nil
		local t0 = s.t
		rec.origin = t0
		s:step(1 / 60)
		while not s.leave.done and s.t < t0 + 3 do
			local dt = nextDt()
			s:step(dt)
			take(dt)
		end
	end
	rec.scene = s
	return rec
end

local function rotvec(a, b) return Pose.rotvec(a.Rotation:ToObjectSpace(b.Rotation)) end

-- Lấy mẫu lại về lưới đều 60 Hz (nội suy tuyến tính) để so sánh gia tốc giữa các số hình/giây
local GRID = 1 / 60
local function resample(t: { number }, p: { any }): ({ any }, { number })
	local out, times = {}, {}
	local j = 1
	local x = t[1]
	while x <= t[#t] do
		while j < #t and t[j + 1] < x do j += 1 end
		local u = if j >= #t then 1 else math.clamp((x - t[j]) / (t[j + 1] - t[j]), 0, 1)
		table.insert(out, if j >= #t then p[#t] else p[j]:Lerp(p[j + 1], u))
		table.insert(times, x)
		x += GRID
	end
	return out, times
end
Trace.resample = resample

-- Gia tốc điểm (stud/s²): sai phân bậc hai trên lưới 60 Hz. Trả về giá trị lớn nhất và thời điểm
function Trace.peakAccel(t: { number }, p: { any }, from: number?, to: number?)
	local g, gt = resample(t, p)
	local best, at = 0, 0
	for i = 2, #g - 1 do
		if gt[i] < (from or -1) or gt[i] > (to or 1e9) then continue end
		local a = (g[i + 1].Position - 2 * g[i].Position + g[i - 1].Position).Magnitude / (GRID * GRID)
		if a > best then best, at = a, gt[i] end
	end
	return best, at
end

-- Gia tốc góc lớn nhất (rad/s²) của khung thân
function Trace.peakSpinAccel(t: { number }, p: { any })
	local g, gt = resample(t, p)
	local best, at = 0, 0
	for i = 2, #g - 1 do
		local w1 = rotvec(g[i - 1], g[i]) / GRID
		local w2 = rotvec(g[i], g[i + 1]) / GRID
		local a = (w2 - w1).Magnitude / GRID
		if a > best then best, at = a, gt[i] end
	end
	return best, at
end

-- Gia tốc góc lớn nhất của một khớp
function Trace.peakJoint(rec)
	local best, name, at = 0, "", 0
	for joint in rec.joints[1] do
		local series = {}
		for i = 1, #rec.t do table.insert(series, rec.joints[i][joint]) end
		local g, gt = resample(rec.t, series)
		for i = 2, #g - 1 do
			local a = (rotvec(g[i], g[i + 1]) / GRID - rotvec(g[i - 1], g[i]) / GRID).Magnitude / GRID
			if a > best then best, name, at = a, joint, gt[i] end
		end
	end
	return best, name, at
end

-- Nội suy vị trí tại thời điểm x
local function at(rec, field, x)
	local t = rec.t
	if x <= t[1] then return rec[field][1] end
	for i = 2, #t do
		if x <= t[i] then
			local u = (x - t[i - 1]) / (t[i] - t[i - 1])
			return rec[field][i - 1]:Lerp(rec[field][i], u)
		end
	end
	return rec[field][#t]
end
Trace.at = at

-- Lệch lớn nhất (stud) của thân giữa hai lần chạy ở cùng thời điểm: lấy đúng các thời điểm của lần chạy thưa b, nội suy lần dày a
function Trace.deviation(a, b, field)
	local worst, when = 0, 0
	for i, x in b.t do
		if x < a.t[1] or x > a.t[#a.t] then continue end
		local d = (at(a, field, x).Position - b[field][i].Position).Magnitude
		if d > worst then worst, when = d, x end
	end
	return worst, when
end

-- Bàn chân trượt: trong các đoạn bàn chân chạm bề mặt, đo quãng đường bàn chân đi so với điểm bám trên rồng (hệ thân rồng)
function Trace.report(kind, fps, mode, opts)
	local r = Trace.record(kind, fps, mode, opts)
	local aF, tF = Trace.peakAccel(r.t, r.frame)
	local aR, tR = Trace.peakAccel(r.t, r.root)
	local aD, tD = Trace.peakAccel(r.t, r.dragon)
	local aS, tS = Trace.peakSpinAccel(r.t, r.frame)
	local aJ, nJ, tJ = Trace.peakJoint(r)
	return { rec = r, accel = aF, accelAt = tF, rootAccel = aR, rootAt = tR, dragonAccel = aD, dragonAt = tD, spin = aS, spinAt = tS, joint = aJ, jointName = nJ, jointAt = tJ }
end

return Trace
