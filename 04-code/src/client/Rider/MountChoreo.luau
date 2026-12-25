--!strict
-- MountChoreo: các màn lên và xuống rồng. Chỉ tính toán, không đụng Instance; mọi máy tự diễn giống nhau.
--   Thiếu niên (1,3 giây, tinh nghịch): rồng chạy tới cúi mình, người bước hai bước, vỗ cổ, chống tay nhảy lên như lên ngựa non.
--   Trưởng thành (2,7 giây, hào hùng): rồng hạ đầu làm cầu, người chạy qua mõm lên cổ, rồng hất cổ, người lộn nhào,
--   đáp một gối xuống vai rồng rồi đứng dậy giữa tiếng gầm.
-- Mỗi khung hình: plan() trước khi rồng cập nhật (rồng làm gì, nhân vật vật lý đi đâu), act() sau đó (dáng người theo thân rồng thật).
-- Nhân vật vật lý chỉ lướt êm tới chỗ cưỡi; mọi cú nhảy, lộn chỉ là phần hình nên server không bao giờ thấy chuyển động lạ.
local RideStyle = require(script.Parent.RideStyle)
local RiderPose = require(script.Parent.RiderPose)

local MountChoreo = {}

export type Kind = "Youth" | "Adult"
export type Event = { kind: string, at: CFrame, kick: number? } -- kick: cú nhún của rồng (âm = lún xuống)
export type Camera = { look: Vector3, pull: number, up: number, weight: number }
export type Plan = {
	pose: CFrame?, -- chỗ đứng của rồng (bàn chân). nil: rồng bay theo nhân vật như thường
	state: string?,
	ridden: boolean,
	root: CFrame?, -- chỗ nhân vật vật lý cần tới. nil: người chơi đang tự điều khiển
	speed: Vector3, -- vận tốc của điểm đó
	camera: Camera?,
	pulse: boolean,
	prev: string?, -- trạng thái trước đó nếu đổi giữa khung hình này
	lead: number, -- giây đầu của khung hình này vẫn thuộc trạng thái prev (để animator đổi trạng thái đúng lúc, không bị lệch theo số hình/giây)
}
export type Choreo = {
	kind: string,
	variant: string,
	time: number,
	length: number,
	from: CFrame, -- rồng đứng đâu lúc bắt đầu
	to: CFrame, -- rồng cần đứng đâu
	start: CFrame, -- nhân vật lúc bắt đầu
	seat: Vector3, -- chỗ cưỡi so với to
	side: number, -- 1: rồng ở bên phải người
	rig: RiderPose.Rig,
	style: RideStyle.Style,
	events: { Event },
	fired: { [string]: boolean },
	exit: Vector3?,
	turn: number?,
	strides: number?,
	root: CFrame?,
	done: boolean,
	free: boolean, -- Catch, Quick: rồng bay theo người ngay, người chơi cầm lái từ đầu màn
}

local vec, sin, pi, clamp = Vector3.new, math.sin, math.pi, math.clamp
local smooth, smoother = RiderPose.smooth, RiderPose.smoother
local POSES = RiderPose.POSES

-- Khoảng cách từ tâm rồng tới chóp mõm khi cúi (đo từ animator)
MountChoreo.REACH = { Youth = 5.2, Adult = 13.7 } :: { [string]: number }
MountChoreo.LENGTH = {
	Youth = { Full = 1.3, Short = 0.55, Catch = 0.6, Quick = 0.42 },
	Adult = { Full = 2.7, Short = 0.8, Catch = 0.85, Quick = 0.56 },
} :: { [string]: { [string]: number } }
local FAR = { Youth = 16, Adult = 34 } :: { [string]: number }

-- Mốc thời gian của màn Trưởng thành
local A = { travel = 0.62, bow = 0.16, run = 0.30, crouch = 1.22, flick = 1.16, leap = 1.38, land = 2.04, roar = 2.10, look = 2.24, rise = 2.40, stand = 2.70 }
local Y = { travel = 0.36, bow = 0.24, pat = 0.36, load = 0.62, hop = 0.76, sit = 1.06 }

local function flat(v: Vector3, fallback: Vector3): Vector3
	local f = vec(v.X, 0, v.Z)
	return if f.Magnitude > 0.05 then f.Unit else fallback
end
local function turned(v: Vector3, degrees: number): Vector3
	local w = CFrame.Angles(0, math.rad(degrees), 0):VectorToWorldSpace(v)
	return w
end

-- Chọn chỗ rồng đứng đón. ground(p): cao độ mặt đất quanh p, nil nếu không có. Trả về nil nếu đất không đủ phẳng.
function MountChoreo.place(kind: string, root: CFrame, dragon: Vector3, floor: number, ground: (Vector3) -> number?): (CFrame?, number)
	local look = flat(root.LookVector, -Vector3.zAxis)
	local feet = vec(root.Position.X, floor, root.Position.Z)
	local toDragon = flat(dragon - feet, look:Cross(Vector3.yAxis))
	local right = look:Cross(Vector3.yAxis)
	local side = if toDragon:Dot(right) >= 0 then 1 else -1
	local function level(p: Vector3): number?
		local y = ground(p)
		return if y and math.abs(y - floor) < 2.2 then y else nil
	end
	if kind == "Youth" then
		for _, s in { side, -side } do
			local p = feet + right * s * 2.9 - look * 0.75
			local y = level(p)
			if y and level(p - look * 3) then
				return CFrame.lookAlong(vec(p.X, y, p.Z), look), s
			end
		end
		return nil, side
	end
	-- Trưởng thành: giữ hướng rồng đang nằm, chỉ xoay đầu lại phía người
	for _, degrees in { 0, 30, -30, 60, -60, 100, -100, 150 } do
		local d = turned(toDragon, degrees)
		local p = feet + d * (MountChoreo.REACH.Adult + 2.4)
		local y = level(p)
		if y and level(p + d * 7) and level(feet + d * 6) then
			return CFrame.lookAlong(vec(p.X, y, p.Z), -d), side
		end
	end
	return nil, side
end

export type Start = {
	kind: string,
	rig: RiderPose.Rig,
	style: RideStyle.Style,
	root: CFrame,
	velocity: Vector3,
	dragon: CFrame, -- chỗ rồng đang đứng
	seat: Vector3, -- HumanoidRootPart khi cưỡi, so với bàn chân rồng
	floor: number?, -- mặt đất dưới chân người, nil nếu đang ở trên không
	ground: (Vector3) -> number?,
	reduced: boolean,
	quick: boolean, -- đang đánh mà bấm: rồng lao vào dưới chân, người nhảy thẳng lên, không lộn
	late: boolean, -- rồng vừa dựng xong trong lúc người đã cưỡi
}

function MountChoreo.start(o: Start): Choreo
	local variant = if o.quick then "Quick" else "Catch"
	local to, side = o.dragon, 1
	local floor = o.floor
	local gap = vec(o.dragon.X - o.root.X, 0, o.dragon.Z - o.root.Z).Magnitude
	local walking = vec(o.velocity.X, 0, o.velocity.Z).Magnitude
	if floor and not o.quick and not o.late and walking < 6 and gap < FAR[o.kind] then
		local place, s = MountChoreo.place(o.kind, o.root, o.dragon.Position, floor, o.ground)
		if place then
			to, side = place, s
			variant = if o.reduced then "Short" else "Full"
		end
	end
	if variant == "Short" then
		-- giảm hiệu ứng: rồng áp sát người, người bước lên một nhịp ngắn
		local look = flat(o.root.LookVector, -Vector3.zAxis)
		to = CFrame.lookAlong(vec(o.root.X, to.Y, o.root.Z) - look * o.seat.Z, look)
	end
	return {
		kind = o.kind,
		variant = variant,
		time = 0,
		length = MountChoreo.LENGTH[o.kind][variant],
		from = o.dragon,
		to = to,
		start = o.root,
		seat = o.seat,
		side = side,
		rig = o.rig,
		style = o.style,
		events = {},
		fired = {},
		exit = nil,
		turn = nil,
		strides = nil,
		root = o.root,
		done = false,
		free = variant == "Catch" or variant == "Quick",
	}
end

-- Nhấn nhảy hoặc di chuyển giữa màn: chuyển thẳng về chỗ ngồi, phần chênh tan trong 0,25 giây
function MountChoreo.skip(ch: Choreo)
	ch.done = true
end

local function once(ch: Choreo, name: string, after: number): boolean
	if ch.time >= after and not ch.fired[name] then
		ch.fired[name] = true
		return true
	end
	return false
end

-- Trạng thái của rồng ở thời điểm time, kèm các mốc đổi trạng thái
local function stateOf(ch: Choreo, time: number): (string, { number })
	if ch.variant == "Short" then
		local travel = ch.length * 0.7
		return if time < travel then "Run" else "Idle", { travel }
	elseif ch.kind == "Adult" then
		return if time < A.bow then "Run" elseif time < A.flick then "Bow" elseif time < A.roar then "Idle" else "Roar", { A.bow, A.flick, A.roar }
	end
	return if time < Y.bow then "Run" elseif time < Y.sit - 0.12 then "Bow" else "Happy", { Y.bow, Y.sit - 0.12 }
end

function MountChoreo.plan(ch: Choreo, dt: number): Plan
	dt = math.min(dt, 0.05) -- khựng hình thì màn chậm lại chứ không nhảy cóc
	ch.time += dt
	local t = ch.time
	if t >= ch.length then
		ch.done = true
	end
	if ch.free then
		return { pose = nil, state = nil, ridden = true, root = nil, speed = Vector3.zero, camera = nil, pulse = ch.kind == "Adult" and once(ch, "pulse", ch.length * 0.8), prev = nil, lead = 0 }
	end
	local adult = ch.kind == "Adult"
	local short = ch.variant == "Short"
	local travel = if short then ch.length * 0.7 elseif adult then A.travel else Y.travel
	local u = smooth(t / travel)
	local from, to = ch.from, ch.to
	local pose = from:Lerp(to, u)
	local state, marks = stateOf(ch, t)
	local before = stateOf(ch, t - dt)
	local lead = 0
	if before ~= state then
		for _, mark in marks do
			if mark > t - dt and mark <= t then
				lead = mark - (t - dt)
			end
		end
	end
	-- nhân vật vật lý lướt êm từ chỗ đứng tới chỗ cưỡi
	local a, b = 0.1, ch.length * 0.95
	if not short then
		a, b = if adult then 0.5 else 0.42, if adult then A.land else Y.sit
	end
	local goal = to * CFrame.new(ch.seat)
	local function rootAt(time: number): CFrame
		return ch.start:Lerp(goal, smoother((time - a) / (b - a)))
	end
	local root = rootAt(t)
	local speed = (rootAt(t + 1 / 60).Position - root.Position) * 60
	ch.root = root
	local camera: Camera? = nil
	if not short then
		-- đường vào và ra dài, vận tốc 0 ở hai đầu: camera không bị giật quay
		local rin, rout = if adult then 0.9 else 0.55, if adult then 1.0 else 0.7
		local fade = smoother(t / rin) * smoother((ch.length - t) / rout) -- về đúng 0 khi màn hết, camera không nhảy lúc thả
		camera = {
			look = to.LookVector,
			pull = if adult then 9 else 1.5,
			up = if adult then 3.5 else 0.6,
			weight = fade,
		}
	end
	return {
		pose = pose,
		state = state,
		ridden = t > (if adult and not short then A.land else ch.length * 0.8),
		root = root,
		speed = speed,
		camera = camera,
		pulse = adult and once(ch, "pulse", if short then ch.length * 0.9 else A.roar + 0.25),
		prev = if lead > 0 then before else nil,
		lead = lead,
	}
end

local function emit(ch: Choreo, name: string, after: number, at: CFrame)
	if once(ch, name, after) then
		table.insert(ch.events, { kind = name, at = at })
	end
end
-- Như emit nhưng tên sự kiện khác khóa chống lặp, và kèm cú nhún của rồng (âm = lún xuống; -16 = thân rồng lớn lún khoảng 0,4 stud và chúi 7 độ)
local function emitAt(ch: Choreo, key: string, kind: string, after: number, at: CFrame, kick: number)
	if once(ch, key, after) then
		table.insert(ch.events, { kind = kind, at = at, kick = if kick ~= 0 then kick else nil })
	end
end

local function standing(ch: Choreo, position: Vector3, look: Vector3, dragonFloor: number): CFrame
	return CFrame.lookAlong(vec(position.X, dragonFloor + ch.rig.rootToSole, position.Z), look)
end

---------------------------------------------------------------- đường cong dùng chung
-- Hermite: p0, v0 -> p1, v1 trong h giây, u = 0..1. Liên tục cả vị trí lẫn vận tốc giữa các đoạn nếu v khớp nhau.
local function hermite(p0: Vector3, v0: Vector3, p1: Vector3, v1: Vector3, h: number, u: number): Vector3
	local u2, u3 = u * u, u * u * u
	return p0 * (2 * u3 - 3 * u2 + 1) + v0 * (h * (u3 - 2 * u2 + u)) + p1 * (3 * u2 - 2 * u3) + v1 * (h * (u3 - u2))
end
-- Nhịp nhảy: 0 -> 1 -> 0, vận tốc bằng 0 ở hai đầu
local function arc(u: number): number
	u = clamp(u, 0, 1)
	local s = sin(pi * u)
	return s * s
end
-- Cộng góc xoay theo hướng nhìn phẳng
local function yawOf(v: Vector3): number
	return math.atan2(-v.X, -v.Z)
end

---------------------------------------------------------------- Thiếu niên
local function youthFull(ch: Choreo, dragon: any): RiderPose.Goal
	local t, side, to, rig = ch.time, ch.side, ch.to, ch.rig
	local forward, right = to.LookVector, to.RightVector
	local seat: CFrame = dragon:GetSeat()
	local seatLocal = to:PointToObjectSpace(seat.Position)
	local mirror = side < 0
	local function p(pose: RiderPose.Pose): RiderPose.Pose
		return if mirror then RiderPose.mirror(pose) else pose
	end
	local floor = to.Y
	-- chỗ đứng sát sườn, hơi về phía cổ
	local spot = to.Position - right * side * 1.95 * math.max(rig.scale, 0.9) + forward * (-seatLocal.Z + 0.55)
	local toward = (right * side + forward * 0.25).Unit
	local near: RiderPose.Limb = if mirror then "RA" else "LA"
	local far: RiderPose.Limb = if mirror then "LA" else "RA"
	local walk = smoother(t / 0.40)
	local position = ch.start.Position:Lerp(spot, walk)
	local look = ch.start:Lerp(CFrame.lookAlong(spot, toward), smooth(t / 0.26)).LookVector
	local frame = standing(ch, position, flat(look, toward), floor + (ch.start.Y - floor - rig.rootToSole) * (1 - walk))
	frame += vec(0, sin(clamp(t / 0.38, 0, 1) * pi * 2) ^ 2 * 0.12, 0)
	if t < Y.hop then
		local pose = RiderPose.sample({
			{ t = 0, pose = "Stand" }, { t = 0.10, pose = "StepL" }, { t = 0.24, pose = "StepR" }, { t = 0.40, pose = "Pat" },
			{ t = 0.54, pose = "Pat" }, { t = 0.64, pose = "Load" },
		}, t)
		local contacts: { RiderPose.Contact } = {}
		if t > 0.30 and t < 0.64 then
			-- vỗ cổ hai cái
			local spine, radius = dragon:GetSpine(RideStyle.backOf(ch.style, dragon) * 0.62)
			local tap = math.abs(sin((t - 0.30) / 0.34 * pi * 2)) * 0.32
			local pat: RiderPose.Contact = { limb = near, at = spine * CFrame.new(-side * (radius * 0.7 + tap), radius * 0.6 + tap * 0.4, 0), weight = 1 }
			table.insert(contacts, pat)
		elseif t >= 0.64 then
			local brace: RiderPose.Contact = { limb = near, at = seat * CFrame.new(-side * 0.35, -0.85, -0.75), weight = 1 }
			table.insert(contacts, brace)
		end
		emitAt(ch, "step1", "MountRunStep", 0.10, CFrame.new(position.X, floor, position.Z), 0)
		emitAt(ch, "step2", "MountRunStep", 0.24, CFrame.new(position.X, floor, position.Z), 0)
		emit(ch, "YouthHop", Y.hop - 0.04, CFrame.new(spot.X, floor, spot.Z))
		-- đoạn nhún chuẩn bị nhảy nối liền vào cú nhảy: người hạ xuống rồi mới bật, không đứng khựng
		local ready = Y.hop - 0.05
		if t > ready then
			local u = (t - ready) / (Y.sit - ready)
			local origin = standing(ch, spot, toward, floor)
			frame = origin:Lerp(seat, smoother(u)) + vec(0, 1.75 * arc(u), 0)
		end
		return { frame = frame, source = "youth", pose = p(pose), contacts = contacts, omega = 24, settle = 0.2 }
	end
	-- chống tay, vung chân qua lưng rồng
	local u = clamp((t - (Y.hop - 0.05)) / (Y.sit - (Y.hop - 0.05)), 0, 1)
	local origin = standing(ch, spot, toward, floor)
	frame = origin:Lerp(seat, smoother(u)) + vec(0, 1.75 * arc(u), 0)
	emitAt(ch, "leap", "MountLeap", Y.hop, CFrame.new(spot.X, floor, spot.Z), 0)
	local contacts: { RiderPose.Contact } = {}
	if u < 0.62 then
		local brace: RiderPose.Contact = { limb = near, at = seat * CFrame.new(-side * 0.30, -0.9, -0.7), weight = 1 }
		table.insert(contacts, brace)
	elseif u >= 1 then
		for _, limb in { near, far } :: { RiderPose.Limb } do
			local s2 = if limb == "LA" then -1 else 1
			local rest: RiderPose.Contact = { limb = limb, at = seat * CFrame.new(s2 * 0.42, -0.35, -1.3), weight = smooth((t - Y.sit) / 0.18) }
			table.insert(contacts, rest)
		end
	end
	local pose = RiderPose.sample({
		{ t = Y.hop, pose = "Load" }, { t = Y.hop + 0.12, pose = "Vault" }, { t = Y.sit - 0.05, pose = "Straddle" },
		{ t = Y.sit + 0.06, pose = "Plop" }, { t = ch.length, pose = "Ride" },
	}, t)
	if u >= 1 then
		-- nảy nhẹ trên yên, tắt dần
		local v = t - Y.sit
		frame += seat.UpVector * (0.34 * math.exp(-8 * v) * sin(14 * v) ^ 2)
		emit(ch, "YouthSit", Y.sit, RideStyle.surface(dragon))
		emitAt(ch, "land", "MountLand", Y.sit, RideStyle.surface(dragon), -10)
	end
	return { frame = frame, source = "youth", pose = if u < 1 then p(pose) else pose, contacts = contacts, omega = 24, settle = 0.2 }
end

---------------------------------------------------------------- Trưởng thành
-- Đường cong Catmull-Rom qua các điểm
local function along(points: { Vector3 }, x: number): Vector3
	local n = #points
	x = clamp(x, 0, n - 1)
	local i = math.min(math.floor(x) + 1, n - 1)
	local f = x - (i - 1)
	local b, c = points[i], points[i + 1]
	local a, d = points[i - 1] or (b * 2 - c), points[i + 2] or (c * 2 - b)
	return (b * 2 + (c - a) * f + (a * 2 - b * 5 + c * 4 - d) * (f * f) + (b * 3 - a - c * 3 + d) * (f * f * f)) * 0.5
end

local STRIDE = 4.4 -- độ dài một bước chạy (stud)
local RUN_EXIT = 0.5 -- tốc độ lúc đạp nhảy so với lúc nhanh nhất (hãm lại trước khi bật, như người nhảy xa)
local function runway(ch: Choreo, dragon: any): { Vector3 }
	local rig, to = ch.rig, ch.to
	local start = vec(ch.start.X, ch.start.Y - rig.rootToSole, ch.start.Z)
	local muzzle: CFrame = dragon:GetAnchor("Muzzle")
	local mouth = muzzle.Position + vec(0, 0.35, 0)
	local before = vec(mouth.X, to.Y, mouth.Z) - to.LookVector * -1.7
	local back = RideStyle.backOf(ch.style, dragon)
	local function top(u: number): Vector3
		local spine, radius = dragon:GetSpine(u)
		return spine.Position + spine.UpVector * radius
	end
	return { start, before, mouth, top(back * 0.38), top(back * 0.72) }
end

-- Đường chạy tính theo độ dài cung: các bước đều nhau dù các điểm mốc cách nhau xa gần khác nhau
local SAMPLES = 48
type Course = { points: { Vector3 }, cum: { number }, length: number, strides: number }
local function course(ch: Choreo, points: { Vector3 }): Course
	local cum = table.create(SAMPLES + 1, 0)
	local last = points[1]
	for i = 1, SAMPLES do
		local p = along(points, i / SAMPLES * (#points - 1))
		cum[i + 1] = cum[i] + (p - last).Magnitude
		last = p
	end
	local length = cum[SAMPLES + 1]
	ch.strides = ch.strides or clamp(math.round(length / STRIDE), 4, 9)
	return { points = points, cum = cum, length = length, strides = ch.strides :: number }
end
-- s: quãng đường đã đi (stud) -> điểm trên đường
local function pointAt(c: Course, s: number): Vector3
	s = clamp(s, 0, c.length)
	local cum = c.cum
	local i = 1
	while i < SAMPLES and cum[i + 1] < s do
		i += 1
	end
	local f = (s - cum[i]) / math.max(cum[i + 1] - cum[i], 1e-6)
	return along(c.points, (i - 1 + f) / SAMPLES * (#c.points - 1))
end

-- Vị trí chạy tại thời điểm t: vận tốc bằng 0 lúc xuất phát và chậm lại khi sắp bật. Trả về khung người và số bước đã đi (thực)
local function runAt(ch: Choreo, c: Course, t: number, heading: Vector3): (CFrame, number)
	local u = clamp((t - A.run) / (A.leap - A.run), 0, 1)
	local progress = (3 - RUN_EXIT) * u * u + (RUN_EXIT - 2) * u * u * u
	local x = progress * c.strides
	local unit = c.length / c.strides
	local sole = pointAt(c, x * unit)
	local beat = x % 1
	local hop = if x >= c.strides then 0 else 0.42 * sin(pi * beat) ^ 2
	local ahead = flat(pointAt(c, (x + 0.3) * unit) - pointAt(c, (x - 0.3) * unit), heading)
	return CFrame.lookAlong(sole + vec(0, ch.rig.rootToSole + hop, 0), flat(ahead:Lerp(heading, 0.4), heading)), x
end

local function adultFull(ch: Choreo, dragon: any): RiderPose.Goal
	local t, rig, to = ch.time, ch.rig, ch.to
	local heading = -to.LookVector -- người chạy ngược hướng rồng: từ mõm về phía vai
	if t < A.run then
		-- lấy đà trong lúc rồng hạ đầu
		local w = smooth(t / 0.3)
		local look = flat(ch.start:Lerp(CFrame.lookAlong(ch.start.Position, heading), w).LookVector, heading)
		local pose = RiderPose.sample({ { t = 0, pose = "Stand" }, { t = A.run - 0.08, pose = "Brace" }, { t = A.run, pose = "Brace" } }, t)
		return { frame = CFrame.lookAlong(ch.start.Position, look), source = "adult", pose = pose, omega = 18, settle = 0.2 }
	elseif t < A.leap then
		local c = course(ch, runway(ch, dragon))
		local frame, x = runAt(ch, c, t, heading)
		local ahead = frame.LookVector
		local unit = c.length / c.strides
		local contacts: { RiderPose.Contact } = {}
		-- mỗi bước một chân trụ, ghim đúng điểm đặt trên thân rồng suốt lúc người đi ngang qua nó, rồi nhả dần
		for n = 0, c.strides do
			local gap = math.abs(x - n)
			local weight = 1 - smooth((gap - 0.12) / 0.34)
			if weight > 0.01 then
				local limb: RiderPose.Limb = if n % 2 == 0 then "RL" else "LL"
				local spot = pointAt(c, n * unit)
				local plant: RiderPose.Contact = { limb = limb, at = CFrame.lookAlong(spot, ahead), weight = weight, flat = 0.6 }
				table.insert(contacts, plant)
				if n == c.strides then
					-- bước cuối: hai chân cùng đạp để bật
					local other: RiderPose.Contact = { limb = if limb == "RL" then "LL" else "RL", at = CFrame.lookAlong(spot + ahead * 0.55, ahead), weight = weight * smooth((t - A.crouch) / 0.12), flat = 0.6 }
					table.insert(contacts, other)
				end
				if weight > 0.5 and n >= 1 then
					emitAt(ch, "run" .. n, "MountRunStep", 0, CFrame.lookAlong(spot, ahead), if n >= 2 then -3 else 0)
				end
			end
		end
		local beat = x % 1
		local step = math.floor(x)
		local a, b = if step % 2 == 0 then POSES.RunL else POSES.RunR, if step % 2 == 0 then POSES.RunR else POSES.RunL
		local pose = RiderPose.mix(a, b, smooth((beat - 0.25) / 0.75))
		-- rồng hất cổ: người nén xuống rồi bật
		local crouch = RiderPose.sample({ { t = A.crouch, pose = "RunL" }, { t = A.crouch + 0.09, pose = "Crouch" }, { t = A.leap, pose = "Launch" } }, t)
		pose = RiderPose.mix(pose, crouch, smooth((t - (A.crouch - 0.10)) / 0.10))
		return { frame = frame, source = "adult", pose = pose, contacts = contacts, omega = 24, settle = 0.2, grip = 36 }
	end
	local stand = RideStyle.standFrame(dragon, rig)
	if t < A.land then
		-- điểm bật và vận tốc chạy tới đó tính đúng tại giây A.leap (không lấy khung hình gần nhất), nên không lệch theo số hình/giây
		local c = course(ch, runway(ch, dragon))
		local launch = runAt(ch, c, A.leap, heading)
		ch.exit = (launch.Position - (runAt(ch, c, A.leap - 1 / 120, heading)).Position) * 120
		-- lộn một vòng kèm nửa vòng xoay để đáp xuống đúng hướng rồng nhìn; mọi đại lượng đều bắt đầu từ vận tốc 0 nên nối êm với đoạn chạy
		emit(ch, "AdultLeap", A.leap, launch * CFrame.new(0, -rig.rootToSole, 0))
		emitAt(ch, "leap", "MountLeap", A.leap, launch * CFrame.new(0, -rig.rootToSole, 0), 8)
		emitAt(ch, "flip", "MountFlip", A.leap + 0.22, launch, 0)
		local u = clamp((t - A.leap) / (A.land - A.leap), 0, 1)
		local lateral = hermite(launch.Position, ch.exit or Vector3.zero, stand.Position, Vector3.zero, A.land - A.leap, u)
		local position = lateral + vec(0, 5.6 * arc(u), 0)
		local spin = smooth((u - 0.04) / 0.86)
		-- xoay quanh trục đứng từ hướng chạy tới hướng rồng nhìn, theo một chiều cố định (không đổi nhánh giữa chừng)
		local yawA, yawB = yawOf(launch.LookVector), yawOf(stand.LookVector)
		local turn = (yawB - yawA + pi) % (2 * pi) - pi
		local cached = ch.turn
		if cached then
			turn += 2 * pi * math.round((cached - turn) / (2 * pi))
		elseif math.abs(turn) > pi - 0.25 then
			turn = if ch.side > 0 then pi else -pi
		end
		ch.turn = turn
		local tiltEnd = CFrame.Angles(0, yawB, 0):Inverse() * stand.Rotation
		local level = CFrame.Angles(0, yawA + turn * smooth(u), 0) * CFrame.identity:Lerp(tiltEnd, smooth(u))
		local pose = RiderPose.sample({
			{ t = A.leap, pose = "Launch" }, { t = A.leap + 0.17, pose = "Tuck" }, { t = A.land - 0.24, pose = "Tuck" },
			{ t = A.land - 0.09, pose = "Open" }, { t = A.land, pose = "Land" },
		}, t)
		return { frame = (level * CFrame.Angles(-2 * pi * spin, 0, 0)) + position, source = "adult", pose = pose, omega = 26, settle = 0.16 }
	end
	-- quỳ một gối, đấm xuống lưng rồng, rồi đứng dậy giữa tiếng gầm
	emit(ch, "AdultLand", A.land, RideStyle.surface(dragon))
	emitAt(ch, "land", "MountLand", A.land, RideStyle.surface(dragon), -16)
	emit(ch, "AdultRoar", A.roar + 0.24, dragon:GetAnchor("Muzzle"))
	local pose = RiderPose.sample({
		{ t = A.land, pose = "Land" }, { t = A.look, pose = "Land" }, { t = A.rise, pose = "LandLook" },
		{ t = A.stand - 0.06, pose = "Triumph" }, { t = A.stand + 0.2, pose = "Triumph" },
	}, t)
	local rise = smooth((t - A.rise + 0.05) / 0.25)
	local contacts: { RiderPose.Contact } = {
		{ limb = "LL", at = RideStyle.onBack(ch.style, dragon, -0.36, -0.95, 0.2), weight = 1, flat = 1, pole = vec(-0.3, 0.1, -1) },
		{ limb = "RL", at = RideStyle.onBack(ch.style, dragon, 0.36, 0.95 - 0.1 * rise, -0.4 * rise), weight = 1, flat = rise, pole = vec(0.35, -0.6 + 0.6 * rise, -1) },
		{ limb = "RA", at = RideStyle.onBack(ch.style, dragon, 0.42, -0.72), weight = 1 - rise, pole = vec(0.8, 0.4, 0.4) },
	}
	return { frame = stand, source = "adult", pose = pose, contacts = contacts, omega = if t < A.look then 30 else 15, settle = 0.12 }
end

---------------------------------------------------------------- màn ngắn: rồng lướt vào dưới chân, giảm hiệu ứng, hoặc lên giữa trời
local function brief(ch: Choreo, dragon: any, root: CFrame): RiderPose.Goal
	local adult = ch.kind == "Adult"
	local u = clamp(ch.time / ch.length, 0, 1)
	local seat = RideStyle.frame(ch.kind, dragon, ch.rig)
	local flip = adult and ch.variant == "Catch"
	local catch = 0.72 -- tới đây thì chân đã chạm lưng rồng
	local s = clamp(u / catch, 0, 1)
	-- luôn xuất phát từ chỗ lúc bắt đầu (không đọc nhân vật vật lý từng khung): máy khác nhận vị trí trễ, rớt gói, nhảy từng nấc thì dáng người vẫn mượt
	local from = ch.start
	local frame = from:Lerp(seat, smooth(s))
	frame += vec(0, (if flip then 4.2 elseif ch.variant == "Quick" then 1 elseif adult then 2.6 else 2) * 4 * s * (1 - s), 0)
	if flip then
		frame = frame * CFrame.Angles(-2 * pi * smooth((s - 0.05) / 0.9), 0, 0)
	end
	local L = ch.length * catch
	local pose: RiderPose.Pose
	local contacts: { RiderPose.Contact } = {}
	if adult then
		emit(ch, "AdultLeap", 0, root * CFrame.new(0, -ch.rig.rootToSole, 0))
		pose = RiderPose.sample({
			{ t = 0, pose = "Launch" }, { t = L * 0.4, pose = if flip then "Tuck" else "Open" }, { t = L * 0.68, pose = if flip then "Tuck" else "Open" },
			{ t = L, pose = "Land" }, { t = L * 1.15, pose = "LandLook" }, { t = ch.length + 0.1, pose = "Stance" },
		}, ch.time)
		if s >= 1 then
			emit(ch, "AdultLand", 0, RideStyle.surface(dragon))
			local feet: { RiderPose.Contact } = {
				{ limb = "LL", at = RideStyle.onBack(ch.style, dragon, -0.34, -0.93, 0.35), weight = 1, flat = 1, pole = vec(-0.35, 0, -1) },
				{ limb = "RL", at = RideStyle.onBack(ch.style, dragon, 0.35, 0.90, -0.6), weight = 1, flat = 1, pole = vec(0.6, 0, -1) },
			}
			contacts = feet
		end
	else
		emit(ch, "YouthHop", 0, root * CFrame.new(0, -ch.rig.rootToSole, 0))
		pose = RiderPose.sample({ { t = 0, pose = "Load" }, { t = L * 0.35, pose = "Straddle" }, { t = L * 0.9, pose = "Straddle" }, { t = L * 1.12, pose = "Plop" }, { t = ch.length + 0.1, pose = "Ride" } }, ch.time)
		if s >= 1 then
			emit(ch, "YouthSit", 0, RideStyle.surface(dragon))
		end
	end
	return { frame = frame, source = "brief", pose = pose, contacts = contacts, omega = 22, settle = 0.2 }
end

-- Dáng người của khung hình này, sau khi rồng đã cập nhật
function MountChoreo.act(ch: Choreo, dragon: any, root: CFrame): RiderPose.Goal
	if ch.variant ~= "Full" then
		return brief(ch, dragon, root)
	elseif ch.kind == "Adult" then
		return adultFull(ch, dragon)
	end
	return youthFull(ch, dragon)
end

---------------------------------------------------------------- xuống rồng
export type Dismount = { kind: string, side: number, time: number, landed: number?, spun: number, weight: number, done: boolean, high: boolean, feet: { CFrame }?, cued: boolean }

function MountChoreo.dismount(kind: string, side: number, high: boolean): Dismount
	return { kind = kind, side = side, time = 0, landed = nil, spun = 0, weight = 1, done = false, high = high, feet = nil, cued = false }
end

-- Vận tốc bật ra khi xuống rồng (hệ của rồng), RideController dùng cho nhân vật thật
function MountChoreo.hop(kind: string, side: number): (Vector3, number)
	if kind == "Adult" then
		return vec(side * 9, 25, -7), 82 -- lộn ra trước-bên, rơi chậm hơn trọng lực thường để kịp một vòng
	end
	return vec(side * 9, 9, -1), 95
end

-- grounded: chân đã chạm đất
function MountChoreo.stepDismount(d: Dismount, root: CFrame, rig: RiderPose.Rig, grounded: boolean, dt: number): RiderPose.Goal
	d.time += dt
	local t = d.time
	if grounded and t > 0.12 and not d.landed then
		d.landed = t
		-- hai bàn chân ghim xuống đất tại chỗ vừa chạm, đầu gối gập hấp thụ cú đáp
		local look = vec(root.LookVector.X, 0, root.LookVector.Z)
		look = if look.Magnitude > 0.05 then look.Unit else -Vector3.zAxis
		local base = root.Position - vec(0, rig.rootToSole, 0)
		local right = look:Cross(Vector3.yAxis)
		d.feet = { CFrame.lookAlong(base - right * 0.42, look), CFrame.lookAlong(base + right * 0.42, look) }
	end
	local adult = d.kind == "Adult"
	local landed = d.landed
	local pose: RiderPose.Pose
	local frame = root
	if adult then
		-- lộn trọn một vòng; chạm đất sớm thì xoay nốt thật nhanh
		-- theo đúng đường cong thời gian (khung thân tự làm mượt); chạm đất sớm thì xoay nốt thật nhanh bằng lò xo (đích cố định nên đúng ở mọi số hình/giây)
		if landed then
			d.spun = math.min(1, RideStyle.fade(math.max(d.spun, smooth(t / 0.62)), 1, 26, dt))
		else
			d.spun = smooth(t / 0.62)
		end
		if d.spun > 0.995 then
			d.spun = 1
		end
		frame = root * CFrame.Angles(-2 * pi * d.spun, 0, 0)
	else
		frame = root * CFrame.Angles(0, 0, -d.side * 0.35 * math.exp(-5 * t) * smooth(t / 0.1))
	end
	local stay = if adult then 0.34 else 0.16
	if landed then
		local v = t - landed
		pose = RiderPose.mix(if adult then POSES.HeroLand else POSES.SoftLand, POSES.Stand, smooth((v - stay * 0.6) / (stay * 0.9)))
		d.weight = 1 - smooth((v - stay) / 0.28)
		d.done = v > stay + 0.3
	elseif adult then
		pose = RiderPose.sample({ { t = 0, pose = "Crouch" }, { t = 0.10, pose = "Launch" }, { t = 0.24, pose = "Tuck" }, { t = 0.46, pose = "Tuck" }, { t = 0.60, pose = "Open" }, { t = 0.9, pose = "Fall" } }, t)
	else
		pose = RiderPose.sample({ { t = 0, pose = "Straddle" }, { t = 0.12, pose = "SlideOff" }, { t = 0.4, pose = "SlideOff" }, { t = 0.7, pose = "Fall" } }, t)
	end
	if not landed and t > 1.1 then
		-- còn lơ lửng lâu: trả lại hoạt ảnh rơi của Roblox
		d.weight = 1 - smooth((t - 1.1) / 0.5)
		d.done = t > 1.65
	end
	local contacts: { RiderPose.Contact }? = nil
	local feet = d.feet
	if landed and feet then
		local left: RiderPose.Contact = { limb = "LL", at = feet[1], weight = d.weight, flat = 1, pole = vec(-0.2, 0.1, -1) }
		local right: RiderPose.Contact = { limb = "RL", at = feet[2], weight = d.weight, flat = 1, pole = vec(0.2, 0.1, -1) }
		contacts = { left, right }
	end
	return { frame = frame, source = "off", pose = pose, contacts = contacts, omega = if landed then 17 else 20, settle = if landed then 0.18 + 0.10 * smooth((t - landed) / 0.06) else 0.18 }
end

return MountChoreo
