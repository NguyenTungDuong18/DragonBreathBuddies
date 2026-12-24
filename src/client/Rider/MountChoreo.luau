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
export type Variant = "Full" | "Short" | "Catch"
export type Event = { kind: string, at: CFrame }
export type Camera = { look: Vector3, pull: number, up: number, weight: number }
export type Plan = {
	pose: CFrame?, -- chỗ đứng của rồng (bàn chân). nil: rồng bay theo nhân vật như thường
	state: string?,
	ridden: boolean,
	root: CFrame?, -- chỗ nhân vật vật lý cần tới. nil: người chơi đang tự điều khiển
	speed: Vector3, -- vận tốc của điểm đó
	camera: Camera?,
	pulse: boolean,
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
	launch: CFrame?,
	root: CFrame?,
	done: boolean,
}

local vec, sin, pi, clamp = Vector3.new, math.sin, math.pi, math.clamp
local smooth, smoother = RiderPose.smooth, RiderPose.smoother
local POSES = RiderPose.POSES

-- Khoảng cách từ tâm rồng tới chóp mõm khi cúi (đo từ animator)
MountChoreo.REACH = { Youth = 5.2, Adult = 13.7 } :: { [string]: number }
MountChoreo.LENGTH = {
	Youth = { Full = 1.3, Short = 0.55, Catch = 0.6 },
	Adult = { Full = 2.7, Short = 0.8, Catch = 0.85 },
} :: { [string]: { [string]: number } }
local FAR = { Youth = 16, Adult = 34 } :: { [string]: number }

-- Mốc thời gian của màn Trưởng thành
local A = { travel = 0.62, bow = 0.16, run = 0.40, crouch = 1.22, flick = 1.16, leap = 1.38, land = 2.04, roar = 2.10, look = 2.24, rise = 2.40, stand = 2.70 }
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
	late: boolean, -- rồng vừa dựng xong trong lúc người đã cưỡi
}

function MountChoreo.start(o: Start): Choreo
	local variant = "Catch"
	local to, side = o.dragon, 1
	local floor = o.floor
	local gap = vec(o.dragon.X - o.root.X, 0, o.dragon.Z - o.root.Z).Magnitude
	local walking = vec(o.velocity.X, 0, o.velocity.Z).Magnitude
	if floor and not o.late and walking < 6 and gap < FAR[o.kind] then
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
		launch = nil,
		root = o.root,
		done = false,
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

function MountChoreo.plan(ch: Choreo, dt: number): Plan
	ch.time += dt
	local t = ch.time
	if t >= ch.length then
		ch.done = true
	end
	if ch.variant == "Catch" then
		return { pose = nil, state = nil, ridden = true, root = nil, speed = Vector3.zero, camera = nil, pulse = ch.kind == "Adult" and once(ch, "pulse", ch.length * 0.8) }
	end
	local adult = ch.kind == "Adult"
	local short = ch.variant == "Short"
	local travel = if short then ch.length * 0.7 elseif adult then A.travel else Y.travel
	local u = smooth(t / travel)
	local from, to = ch.from, ch.to
	local pose = from:Lerp(to, u)
	local state: string
	if short then
		state = if t < travel then "Run" else "Idle"
	elseif adult then
		state = if t < A.bow then "Run" elseif t < A.flick then "Bow" elseif t < A.roar then "Idle" else "Roar"
	else
		state = if t < Y.bow then "Run" elseif t < Y.sit - 0.12 then "Bow" else "Happy"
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
		local fade = smooth(t / 0.35) * smooth((ch.length + 0.05 - t) / 0.5)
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
	}
end

local function emit(ch: Choreo, name: string, after: number, at: CFrame)
	if once(ch, name, after) then
		table.insert(ch.events, { kind = name, at = at })
	end
end

local function standing(ch: Choreo, position: Vector3, look: Vector3, dragonFloor: number): CFrame
	return CFrame.lookAlong(vec(position.X, dragonFloor + ch.rig.rootToSole, position.Z), look)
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
	if t < Y.hop then
		local walk = smooth(t / 0.38)
		local position = ch.start.Position:Lerp(spot, walk)
		local look = ch.start:Lerp(CFrame.lookAlong(spot, toward), smooth(t / 0.26)).LookVector
		local frame = standing(ch, position, flat(look, toward), floor + (ch.start.Y - floor - rig.rootToSole) * (1 - walk))
		frame += vec(0, sin(clamp(t / 0.38, 0, 1) * pi * 2) ^ 2 * 0.12, 0)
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
		emit(ch, "YouthHop", Y.hop - 0.04, CFrame.new(spot.X, floor, spot.Z))
		return { frame = frame, source = "youth", pose = p(pose), contacts = contacts, omega = 24, settle = 0.2 }
	end
	-- chống tay, vung chân qua lưng rồng
	local u = clamp((t - Y.hop) / (Y.sit - Y.hop), 0, 1)
	local origin = standing(ch, spot, toward, floor)
	local s = u * u * (3 - 2 * u) * 0.5 + u * 0.5
	local frame = origin:Lerp(seat, s)
	frame += vec(0, 1.75 * 4 * u * (1 - u), 0)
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
		-- nảy nhẹ trên yên
		local v = t - Y.sit
		frame += seat.UpVector * (0.42 * math.exp(-9 * v) * math.abs(sin(v * 15)))
		emit(ch, "YouthSit", Y.sit, RideStyle.surface(dragon))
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

local STRIDES = 4 -- số chặng: đất, đất, mõm, gáy, vai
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
		local points = runway(ch, dragon)
		local x = clamp((t - A.run) / (A.crouch - A.run), 0, 1)
		x = (x * 0.75 + x * x * 0.25) * STRIDES
		local sole = along(points, x)
		local beat = x % 1
		local hop = if x >= STRIDES then 0 else 0.42 * 4 * beat * (1 - beat)
		local ahead = flat(along(points, x + 0.3) - along(points, x - 0.3), heading)
		local lift = rig.rootToSole
		local frame = CFrame.lookAlong(sole + vec(0, lift + hop, 0), flat(ahead:Lerp(heading, 0.4), heading))
		-- mỗi chặng một bước: chân trụ bám đúng điểm đặt trên thân rồng
		local step = math.floor(x)
		local contacts: { RiderPose.Contact } = {}
		local pose: RiderPose.Pose
		if t < A.crouch then
			local a, b = if step % 2 == 0 then POSES.RunL else POSES.RunR, if step % 2 == 0 then POSES.RunR else POSES.RunL
			pose = RiderPose.mix(a, b, smooth((beat - 0.25) / 0.75))
			if step >= 1 and beat < 0.42 then
				local plant: RiderPose.Contact = { limb = if step % 2 == 0 then "RL" else "LL", at = CFrame.lookAlong(along(points, step), ahead), weight = 0.85 }
				table.insert(contacts, plant)
			end
		else
			-- rồng hất cổ: người nén xuống rồi bật
			pose = RiderPose.sample({ { t = A.crouch, pose = "RunL" }, { t = A.crouch + 0.09, pose = "Crouch" }, { t = A.leap, pose = "Launch" } }, t)
		end
		ch.launch = frame
		return { frame = frame, source = "adult", pose = pose, contacts = contacts, omega = 24, settle = 0.2 }
	end
	local stand = RideStyle.standFrame(dragon, rig)
	local launch = ch.launch or stand
	if t < A.land then
		-- lộn một vòng kèm nửa vòng xoay để đáp xuống đúng hướng rồng nhìn
		emit(ch, "AdultLeap", A.leap, launch * CFrame.new(0, -rig.rootToSole, 0))
		local u = clamp((t - A.leap) / (A.land - A.leap), 0, 1)
		local position = launch.Position:Lerp(stand.Position, u) + vec(0, 5.6 * 4 * u * (1 - u), 0)
		local spin = smooth((u - 0.04) / 0.86)
		local twist = smooth((u - 0.30) / 0.66)
		local level = CFrame.lookAlong(Vector3.zero, heading):Lerp(CFrame.lookAlong(Vector3.zero, -to.RightVector), smooth(twist * 2))
		if twist > 0.5 then
			level = CFrame.lookAlong(Vector3.zero, -to.RightVector):Lerp(stand.Rotation, smooth(twist * 2 - 1))
		end
		local pose = RiderPose.sample({
			{ t = A.leap, pose = "Launch" }, { t = A.leap + 0.17, pose = "Tuck" }, { t = A.land - 0.24, pose = "Tuck" },
			{ t = A.land - 0.09, pose = "Open" }, { t = A.land, pose = "Land" },
		}, t)
		return { frame = (level * CFrame.Angles(-2 * pi * spin, 0, 0)) + position, source = "flip", pose = pose, omega = 26, settle = 0.16 }
	end
	-- quỳ một gối, đấm xuống lưng rồng, rồi đứng dậy giữa tiếng gầm
	emit(ch, "AdultLand", A.land, RideStyle.surface(dragon))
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
	return { frame = stand, source = "stand", pose = pose, contacts = contacts, omega = if t < A.look then 30 else 15, settle = 0.12 }
end

---------------------------------------------------------------- màn ngắn: rồng lướt vào dưới chân, giảm hiệu ứng, hoặc lên giữa trời
local function brief(ch: Choreo, dragon: any, root: CFrame): RiderPose.Goal
	local adult = ch.kind == "Adult"
	local u = clamp(ch.time / ch.length, 0, 1)
	local seat = RideStyle.frame(ch.kind, dragon, ch.rig)
	local flip = adult and ch.variant == "Catch"
	local catch = 0.72 -- tới đây thì chân đã chạm lưng rồng
	local s = clamp(u / catch, 0, 1)
	local from = if ch.variant == "Catch" then root else ch.start
	local frame = from:Lerp(seat, smooth(s))
	frame += vec(0, (if flip then 4.2 elseif adult then 2.6 else 2) * 4 * s * (1 - s), 0)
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
export type Dismount = { kind: string, side: number, time: number, landed: number?, spun: number, weight: number, done: boolean, high: boolean }

function MountChoreo.dismount(kind: string, side: number, high: boolean): Dismount
	return { kind = kind, side = side, time = 0, landed = nil, spun = 0, weight = 1, done = false, high = high }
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
	end
	local adult = d.kind == "Adult"
	local landed = d.landed
	local pose: RiderPose.Pose
	local frame = root
	if adult then
		-- lộn trọn một vòng; chạm đất sớm thì xoay nốt thật nhanh
		local want = smooth(t / 0.62)
		if landed then
			want = 1
		end
		d.spun = math.min(1, math.max(d.spun, RideStyle.fade(d.spun, want, if landed then 26 else 34, dt)))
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
	return { frame = frame, source = "off", pose = pose, omega = if landed then 26 else 20, settle = 0.18 }
end

return MountChoreo
