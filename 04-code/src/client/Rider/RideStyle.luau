--!strict
-- RideStyle: dáng người trong lúc cưỡi. Thiếu niên: ngồi, nắm bờm, nhún theo nhịp chạy, lâu lâu giơ tay reo.
-- Trưởng thành: ĐỨNG trên vai rồng như chiến binh lướt sóng. Chỉ tính toán, không đụng Instance.
local RiderPose = require(script.Parent.RiderPose)

local RideStyle = {}

export type Ride = {
	kind: string, -- "Youth" | "Adult"
	dragon: any,
	dt: number,
	velocity: Vector3,
	accel: Vector3,
	flying: boolean,
	breathing: boolean,
	aim: Vector3?, -- điểm đang phun hơi tới
	calm: boolean, -- giảm hiệu ứng: không reo mừng, nhún nhẹ hơn
}
export type Style = {
	rig: RiderPose.Rig,
	back: number?, -- u trên sống lưng ở chỗ ngồi, đo một lần
	weights: { [string]: number },
	speeds: { [string]: number },
	time: number,
	stride: number,
	joyUntil: number,
	joyWait: number,
	dive: number,
	wasFast: boolean,
	heave: number, -- nhún gối bù nhịp nhấp nhô của lưng rồng
	heaveV: number,
	point: Vector3, -- hướng tay chỉ, hệ thân người
	reins: number, -- 0..1: tay đang cầm dải cương
	glide: number, -- giây cộng thêm vào thời gian hấp thụ lúc vừa bỏ qua màn leo lên giữa chừng (người được đưa về yên êm hơn), tan dần
}

local clamp, exp, sin, abs = math.clamp, math.exp, math.sin, math.abs
local vec = Vector3.new
local SIT = 1 -- từ mặt lưng lên HumanoidRootPart khi ngồi (theo GetSeat)
local random = Random.new()

function RideStyle.new(rig: RiderPose.Rig): Style
	return {
		rig = rig,
		back = nil,
		weights = {},
		speeds = {},
		time = 0,
		stride = 0,
		joyUntil = 0,
		joyWait = 4,
		dive = 0,
		wasFast = false,
		heave = 0,
		heaveV = 0,
		point = -Vector3.zAxis,
		reins = 0,
		glide = 0,
	}
end

function RideStyle.backOf(style: Style, dragon: any): number
	local known = style.back
	if known then
		return known
	end
	local seat = dragon:GetSeat().Position
	local best, found = math.huge, 0.3
	for i = 4, 32 do
		local u = i / 50
		local d = ((dragon:GetSpine(u) :: CFrame).Position - seat).Magnitude
		if d < best then
			best, found = d, u
		end
	end
	style.back = found
	return found
end

-- Mặt lưng ngay dưới người cưỡi
function RideStyle.surface(dragon: any): CFrame
	return dragon:GetSeat() * CFrame.new(0, -SIT, 0)
end

-- HumanoidRootPart khi cưỡi lệch bao nhiêu so với GetSeat: đứng thì cao hơn và lùi sau bờm một chút cho thấy rõ người
local STAND_BACK = 0.5
function RideStyle.offset(kind: string, rig: RiderPose.Rig): Vector3
	return if kind == "Adult" then vec(0, rig.rootToSole - SIT, STAND_BACK) else Vector3.zero
end
function RideStyle.deck(dragon: any): CFrame
	return dragon:GetSeat() * CFrame.new(0, -SIT, STAND_BACK)
end

function RideStyle.sitFrame(dragon: any): CFrame
	return dragon:GetSeat()
end

-- Người đứng giữ thăng bằng: thẳng hơn lưng rồng, bù một phần độ nghiêng
function RideStyle.standFrame(dragon: any, rig: RiderPose.Rig): CFrame
	local ground = RideStyle.deck(dragon)
	local look = ground.LookVector
	local upright = CFrame.lookAlong(Vector3.zero, vec(look.X, look.Y * 0.25, look.Z))
	local rotation = ground.Rotation:Lerp(upright, 0.78)
	return (rotation + ground.Position) * CFrame.new(0, rig.rootToSole, 0)
end

function RideStyle.frame(kind: string, dragon: any, rig: RiderPose.Rig): CFrame
	return if kind == "Adult" then RideStyle.standFrame(dragon, rig) else RideStyle.sitFrame(dragon)
end

-- Điểm trên lưng rồng, x sang phải, z về sau (stud), bám độ cong của thân
function RideStyle.onBack(style: Style, dragon: any, x: number, z: number, yaw: number?): CFrame
	local surface = RideStyle.deck(dragon)
	local _, radius = dragon:GetSpine(RideStyle.backOf(style, dragon))
	radius = math.max(radius, 0.6)
	local s = clamp(x / radius, -0.8, 0.8)
	local drop = radius * (1 - math.sqrt(1 - s * s))
	return surface * CFrame.new(x, 0.06 - drop * 0.6, z) * CFrame.Angles(0, yaw or 0, -s * 0.45)
end

-- Chỗ nắm bờm phía trước người ngồi
local function maneGrip(style: Style, dragon: any, side: number): CFrame
	local seat = dragon:GetSeat()
	local u = RideStyle.backOf(style, dragon)
	local spine, radius = dragon:GetSpine(u * 0.72)
	local at = spine * CFrame.new(side * 0.34, radius * 0.95, 0)
	-- không với xa hơn tay người
	local offset = seat:PointToObjectSpace(at.Position)
	local reach = 1.75 * style.rig.scale
	offset = vec(clamp(offset.X, -0.7, 0.7), clamp(offset.Y, -0.4, 0.9), clamp(offset.Z, -reach, -0.95 * style.rig.scale))
	return seat * CFrame.new(offset) * CFrame.Angles(1.2, 0, 0)
end

local function weigh(style: Style, name: string, on: boolean, omega: number, dt: number): number
	local a, b, c, d = RiderPose.coef(omega, 1, dt)
	local goal = if on then 1 else 0
	local x, v = (style.weights[name] or 0) - goal, style.speeds[name] or 0
	local w = goal + x * a + v * b
	style.weights[name], style.speeds[name] = w, x * c + v * d
	return clamp(w, 0, 1)
end

local function sitting(style: Style, ride: Ride): (RiderPose.Pose, { RiderPose.Contact })
	local POSES, mix = RiderPose.POSES, RiderPose.mix
	local dt, speed = ride.dt, ride.velocity.Magnitude
	local moving = speed > 3
	local fast = speed > 32
	-- reo mừng: khi lao xuống dốc, hoặc thỉnh thoảng lúc vừa vọt nhanh
	style.dive = if ride.flying and ride.velocity.Y < -11 then style.dive + dt else 0
	style.joyWait -= dt
	if not ride.calm and not ride.breathing and style.joyWait <= 0 then
		if style.dive > 0.35 or (fast and not style.wasFast and random:NextNumber() < 0.45) then
			style.joyUntil = style.time + random:NextNumber(1.3, 2.1)
			style.joyWait = random:NextNumber(5, 9)
		end
	end
	style.wasFast = fast
	local joyful = style.time < style.joyUntil and not ride.breathing and speed > 12

	local wMove = weigh(style, "move", moving, 7, dt)
	local wFast = weigh(style, "fast", fast, 6, dt)
	local wJoy = weigh(style, "joy", joyful, 9, dt)
	local wPoint = weigh(style, "point", ride.breathing, 10, dt)
	local p = mix(POSES.RideRest, POSES.Ride, wMove)
	p = mix(p, POSES.RideFast, wFast)
	p = mix(p, POSES.Joy, wJoy)
	p = mix(p, POSES.YouthPoint, wPoint * 0.9)

	-- nhún theo nhịp chạy: hông nhấc lên, lưng gập mở so le nửa nhịp
	local cadence = if ride.flying then 0.55 + speed * 0.012 else clamp(1.05 + speed * 0.058, 1.3, 2.65)
	style.stride += cadence * dt
	local beat = style.stride * 2 * math.pi
	local amount = (if ride.flying then 0.35 else clamp(speed / 20, 0, 1)) * wMove * (if ride.calm then 0.5 else 1)
	p[2] += (0.10 + 0.12 * sin(beat)) * amount
	p[4] += 5 * sin(beat - 0.9) * amount
	p[7] += -6 * sin(beat - 1.3) * amount
	p[10] += 5 * sin(beat - 1.7) * amount
	p[26], p[32] = p[26] - 3 * sin(beat) * amount, p[32] - 3 * sin(beat) * amount
	if wJoy > 0.01 then
		-- vẫy tay
		local wave = sin(style.time * 11) * 14 * wJoy
		p[14] += wave
		p[20] += wave
		p[6] += sin(style.time * 5.5) * 4 * wJoy
	end
	local grip = 1 - wJoy
	local contacts: { RiderPose.Contact } = {
		{ limb = "LA", at = maneGrip(style, ride.dragon, -1), weight = grip },
		{ limb = "RA", at = maneGrip(style, ride.dragon, 1), weight = grip * (1 - wPoint) },
	}
	style.reins = 0
	return p, contacts
end

local function standing(style: Style, ride: Ride): (RiderPose.Pose, { RiderPose.Contact })
	local POSES, mix = RiderPose.POSES, RiderPose.mix
	local dt, speed = ride.dt, ride.velocity.Magnitude
	local wMove = weigh(style, "move", speed > 5, 5, dt)
	local wFast = weigh(style, "fast", speed > 32 and not ride.breathing, 5.5, dt)
	local still = speed < 4 and not ride.breathing
	style.dive = if still then style.dive + dt else 0
	local wProud = weigh(style, "proud", still and style.dive > 0.9, 5, dt)
	local wPoint = weigh(style, "point", ride.breathing, 9, dt)
	local p = mix(POSES.Stance, POSES.StanceFly, wMove)
	p = mix(p, POSES.Fast, wFast)
	p = mix(p, POSES.Proud, wProud)
	p = mix(p, POSES.Command, wPoint)

	-- gối làm giảm xóc: lưng rồng nhấp lên thì gối chùng, hạ xuống thì gối duỗi
	local a, b, c, d = RiderPose.coef(6.5, 0.6, dt)
	local goal = clamp(-ride.accel.Y * 0.006, -0.22, 0.10)
	local x = style.heave - goal
	style.heave, style.heaveV = goal + x * a + style.heaveV * b, x * c + style.heaveV * d
	p[2] += style.heave
	-- lướt sóng: thân trên đung đưa giữ thăng bằng, tay lên xuống so le
	local t = style.time
	local surf = (0.35 + 0.65 * wMove) * (1 - wProud) * (if ride.calm then 0.5 else 1)
	p[2] += sin(t * 2.3) * 0.05 * surf
	p[6] += sin(t * 1.55) * 3.5 * surf
	p[9] += sin(t * 1.55 - 0.7) * 3.5 * surf
	p[14] += sin(t * 1.55 + 0.6) * 7 * surf * (1 - wFast)
	p[20] += sin(t * 1.55 + 3.4) * 9 * surf * (1 - wPoint)
	p[7] += sin(t * 2.3 + 1) * 2 * surf

	-- Phun hơi: cánh tay trái duỗi thẳng về phía mục tiêu. Giữ hướng cũ trong lúc hạ tay.
	local frame = RideStyle.standFrame(ride.dragon, style.rig)
	local aim = ride.aim
	if aim then
		local to = frame:PointToObjectSpace(aim) - vec(-0.5, 1, 0)
		local yaw = clamp(math.atan2(-to.X, -to.Z), -0.6, 1.3)
		local pitch = clamp(math.atan2(to.Y, math.sqrt(to.X * to.X + to.Z * to.Z)), -0.45, 0.6)
		style.point = vec(-sin(yaw) * math.cos(pitch), sin(pitch), -math.cos(yaw) * math.cos(pitch))
	end
	if wPoint > 0.02 then
		p[8] += math.deg(math.atan2(-style.point.X, -style.point.Z)) * 0.4 * wPoint
	end

	local function mixAt(a0: number, b0: number, w: number): number
		return a0 + (b0 - a0) * w
	end
	local spread = 1 - 0.55 * wProud
	local dragon = ride.dragon
	local surface = RideStyle.deck(dragon)
	-- dải cương nối vào gáy rồng: tay trái cầm khi lướt, buông khi khoanh tay hoặc chỉ tay
	local hold = (1 - wProud) * (1 - wPoint) * (1 - wFast)
	style.reins = hold
	local contacts: { RiderPose.Contact } = {
		{ limb = "LL", at = RideStyle.onBack(style, dragon, mixAt(-0.30, -0.42, wProud), -0.74 * spread, mixAt(0.45, 0.12, wProud)), weight = 1, flat = 1, pole = vec(-0.35, 0, -1) },
		{ limb = "RL", at = RideStyle.onBack(style, dragon, mixAt(0.34, 0.42, wProud), 0.70 * spread, mixAt(-1.0, -0.12, wProud)), weight = 1, flat = 1, pole = vec(0.75, 0, -1) },
	}
	-- tay trái: cầm cương khi lướt, chống xuống lưng rồng khi bay nhanh
	local keep = math.max(hold * 0.85, RiderPose.smooth(wFast * 1.15 - 0.15))
	if keep > 0.02 then
		local rein = surface * CFrame.new(-0.42, 2.65 * style.rig.scale + style.heave + sin(t * 1.55) * 0.05, -1.35)
		local low = RideStyle.onBack(style, dragon, -0.30, -1.35)
		local grip: RiderPose.Contact = { limb = "LA", at = rein:Lerp(low, RiderPose.smooth(wFast)), weight = keep, pole = vec(-0.8, -0.8 + wFast, 0.4) }
		table.insert(contacts, grip)
	end
	if wPoint > keep then
		local shoulder = vec(-0.75, 1.05 * style.rig.scale, -0.35)
		local reach: RiderPose.Contact = { limb = "LA", at = frame * CFrame.new(shoulder + style.point * 2.3 * style.rig.scale), weight = wPoint, pole = vec(-0.6, -0.8, 0.2) }
		contacts[3] = reach
	end
	return p, contacts
end

-- Mỗi khung hình một lần. Trả về đích cho RiderPose.step
function RideStyle.step(style: Style, ride: Ride): RiderPose.Goal
	style.time += ride.dt
	local glide = style.glide
	style.glide = math.max(0, glide - ride.dt * 0.6)
	local p, contacts
	if ride.kind == "Adult" then
		p, contacts = standing(style, ride)
	else
		p, contacts = sitting(style, ride)
	end
	return {
		frame = RideStyle.frame(ride.kind, ride.dragon, style.rig),
		source = "ride",
		pose = p,
		contacts = contacts,
		omega = if ride.kind == "Adult" then 10 else 14,
		settle = 0.12 + glide, -- đổi pha chạy/bay/đáp của rồng được hấp thụ trong khoảng 0,1 giây, người vẫn bám sát yên
		accel = ride.accel,
		soft = if ride.calm then 0.5 else (if abs(ride.accel.Magnitude) > 0 then 1 else 0.8),
	}
end

function RideStyle.fade(value: number, goal: number, rate: number, dt: number): number
	return goal + (value - goal) * exp(-rate * dt)
end

return RideStyle
