--!strict
-- FlightModel: cảm giác cưỡi và bay. Chỉ tính toán, không đụng Instance, nên chạy thử được ngoài Roblox.
-- Vận tốc và góc xoay đều đi qua lò xo: tăng tốc mềm, dừng thì lướt thêm một đoạn, nghiêng hơi quá đà rồi về.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DBB.Config)

local FlightModel = {}

local RIDE = Config.Ride
local WORLD = Config.World

export type Input = {
	move: Vector3, -- hướng cần đi trên mặt phẳng, dài tối đa 1
	look: Vector3, -- hướng camera
	climb: boolean,
	descend: boolean,
	jump: boolean, -- vừa nhấn nhảy trong khung này
	face: Vector3?, -- đang phun hơi hoặc tung chiêu: từ rồng tới mục tiêu, thân sẽ xoay để miệng với tới
}
export type Env = {
	position: Vector3,
	actual: Vector3, -- vận tốc thật của nhân vật, để biết khi bị vật cản chặn
	groundY: number?, -- mặt đất ngay bên dưới, nil nếu bên dưới là biển
	seatHeight: number,
	size: number?, -- 1 = Thiếu niên, 1.8 = Trưởng thành: tránh vách từ xa hơn, quay người đằm hơn
	ceiling: number?, -- trần bay riêng (sân boss)
	wall: { normal: Vector3, distance: number }?, -- vật cản phía trước
	steer: (x: number, z: number, vx: number, vz: number) -> (number, number),
}
export type State = {
	flying: boolean,
	velocity: Vector3,
	push: Vector3, -- gia tốc hiện tại
	yaw: number,
	yawRate: number,
	pitch: number,
	pitchRate: number,
	airTime: number,
	clock: number,
}

function FlightModel.new(yaw: number, velocity: Vector3): State
	return {
		flying = false,
		velocity = velocity,
		push = Vector3.zero,
		yaw = yaw,
		yawRate = 0,
		pitch = 0,
		pitchRate = 0,
		airTime = 0,
		clock = 0,
	}
end

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function clearanceTo(floor: number, env: Env): number
	return env.position.Y - floor - env.seatHeight
end

-- Vận tốc mong muốn khi bay: theo hướng camera, cộng nút lên/xuống
local function airWant(state: State, input: Input, env: Env): Vector3
	local flatLook = flat(input.look)
	flatLook = if flatLook.Magnitude > 0.01 then flatLook.Unit else -Vector3.zAxis
	local right = flatLook:Cross(Vector3.yAxis)
	local forward, side = input.move:Dot(flatLook), input.move:Dot(right)
	-- Đi lùi thì bay ngang, không bổ ngược xuống theo camera
	local want = (if forward > 0 then input.look * forward else flatLook * forward) + right * side
	if want.Magnitude > 1 then
		want = want.Unit
	end
	want *= RIDE.FlySpeed
	if input.climb then
		want += Vector3.yAxis * RIDE.ClimbSpeed
	elseif input.descend then
		want -= Vector3.yAxis * RIDE.DescendSpeed
	elseif want.Magnitude < 1 then
		want = Vector3.new(0, math.cos(state.clock * 1.9) * 0.9, 0) -- lơ lửng nhấp nhô nhẹ
	end
	return want
end

-- Càng sát vách đá càng chậm, phần còn lại trượt dọc theo vách
local function slide(velocity: Vector3, env: Env): Vector3
	local wall = env.wall
	if wall then
		local into = -velocity:Dot(wall.normal)
		local allowed = math.max(0, wall.distance - 5 * (env.size or 1)) * 4
		if into > allowed then
			return velocity + wall.normal * (into - allowed)
		end
	end
	return velocity
end

-- Giới hạn cứng nhưng mềm tay: trần, sàn, tường mây và vách đá
local function limit(velocity: Vector3, env: Env): Vector3
	local y = velocity.Y
	y = math.min(y, math.max((math.min(WORLD.Ceiling, env.ceiling or math.huge) - env.position.Y) * 1.5, -40))
	local floor = math.max(env.groundY or -math.huge, WORLD.SeaLevel + 0.6)
	local clearance = clearanceTo(floor, env)
	if clearance < 14 then
		y = math.max(y, -clearance * 3.5)
	end
	local x, z = env.steer(env.position.X, env.position.Z, velocity.X, velocity.Z)
	return slide(Vector3.new(x, y, z), env)
end

local function advance(state: State, input: Input, env: Env, dt: number)
	state.clock += dt
	-- Bị vật cản giữ lại thì bỏ đà cũ, không "tích lực" rồi bật ra
	if (state.velocity - env.actual).Magnitude > 16 and env.actual.Magnitude < state.velocity.Magnitude then
		state.velocity = state.velocity:Lerp(env.actual, 1 - math.exp(-10 * dt))
		state.push = Vector3.zero
	end

	local want: Vector3
	local stiffness: number
	if state.flying then
		state.airTime += dt
		want = airWant(state, input, env)
		stiffness = if want.Magnitude > 5 then 4.6 else 3.2 -- thả tay thì lướt êm hơn
	else
		want = flat(input.move) * RIDE.GroundSpeed
		stiffness = 8
	end

	-- Lò xo bậc hai gần tới hạn cho vận tốc
	local w = stiffness
	state.push += ((want - state.velocity) * w * w - state.push * 2 * 0.92 * w) * dt
	state.velocity += state.push * dt

	if state.flying then
		state.velocity = limit(state.velocity, env)
	else
		local ground = env.groundY
		local vertical = 0
		if ground then
			vertical = math.clamp((ground + env.seatHeight - env.position.Y) * 10, -30, 30)
		end
		local x, z = env.steer(env.position.X, env.position.Z, state.velocity.X, state.velocity.Z)
		local along = flat(slide(Vector3.new(x, 0, z), env))
		state.velocity = Vector3.new(along.X, vertical, along.Z)
		state.push = flat(state.push)
	end

	-- Đầu quay về hướng đang đi
	local ahead = flat(state.velocity)
	local wantYawRate = 0
	local size = env.size or 1
	local face = input.face
	local toFace = if face and flat(face).Magnitude > 2 then math.atan2(-face.X, -face.Z) else nil
	if ahead.Magnitude > 3 then
		local travel = math.atan2(-ahead.X, -ahead.Z)
		if toFace then
			-- đang bay mà phun: mũi rồng lệch về phía mục tiêu tối đa 50 độ, phần còn lại do cổ ngoảnh
			local off = wrap(toFace - travel)
			travel += math.clamp(off, -0.87, 0.87) * math.clamp((math.pi - math.abs(off)) / 0.4, 0, 1)
		end
		wantYawRate = wrap(travel - state.yaw) * (if size > 1 then 5.5 else 7)
	elseif toFace then
		-- đứng yên hoặc lơ lửng: xoay cả thân tới khi mục tiêu nằm trước mặt (lệch dưới 25 độ)
		local off = wrap(toFace - state.yaw)
		wantYawRate = math.sign(off) * math.max(0, math.abs(off) - 0.44) * 5
	end
	local most = if size > 1 then 3.6 else 4.5
	state.yawRate += (math.clamp(wantYawRate, -most, most) - state.yawRate) * (1 - math.exp(-(if size > 1 then 7 else 9) * dt))
	state.yaw = wrap(state.yaw + state.yawRate * dt)
	local wantPitch = 0
	if state.flying then
		wantPitch = math.clamp(math.atan2(state.velocity.Y, math.max(12, ahead.Magnitude)) * 0.75, -0.65, 0.65)
	end
	state.pitchRate += ((wantPitch - state.pitch) * 42 - state.pitchRate * 10.5) * dt
	state.pitch += state.pitchRate * dt
end

local function changeMode(state: State, input: Input, env: Env)
	local ground = env.groundY
	if not state.flying then
		if input.jump then
			state.flying = true
			state.airTime = 0
			state.velocity = flat(state.velocity) + Vector3.yAxis * RIDE.TakeOffSpeed
			state.push = Vector3.zero
		elseif not ground or clearanceTo(ground, env) > 5 then
			state.flying = true -- chạy qua mép sân hoặc vách đá thì bay luôn
			state.airTime = 0
		end
	elseif ground and state.airTime > 0.7 and not input.climb then
		if clearanceTo(ground, env) < RIDE.LandHeight and state.velocity.Magnitude < RIDE.LandSpeed then
			state.flying = false
			state.push = Vector3.zero
		end
	end
end

function FlightModel.step(state: State, input: Input, env: Env, dt: number)
	changeMode(state, input, env)
	-- Khung hình dài thì chia nhỏ để lò xo luôn ổn định
	local remaining = math.min(dt, 0.1)
	while remaining > 1e-6 do
		local h = math.min(remaining, 1 / 60)
		advance(state, input, env, h)
		remaining -= h
	end
end

-- Độ nhạy camera và đảo trục dọc: `before`, `after` là hướng nhìn trước và sau khi script camera của Roblox xoay trong khung này.
-- Trả hướng nhìn mới, nil nếu không phải đổi. Roblox kẹp ngẩng cúi ở 80 độ; đảo trục thì chừa 6 độ, vì chạm kẹp là bị giữ luôn ở đó.
function FlightModel.turn(before: Vector3, after: Vector3, sensitivity: number, invert: boolean): Vector3?
	if (sensitivity == 1 and not invert) or (after - before).Magnitude < 1e-5 then
		return nil
	end
	local yaw, pitch = math.atan2(-before.X, -before.Z), math.asin(math.clamp(before.Y, -1, 1))
	local turned = wrap(math.atan2(-after.X, -after.Z) - yaw)
	local tilted = math.asin(math.clamp(after.Y, -1, 1)) - pitch
	local most = math.rad(if invert then 74 else 79.5)
	yaw += turned * sensitivity
	pitch = math.clamp(pitch + tilted * (if invert then -sensitivity else sensitivity), -most, most)
	return Vector3.new(-math.sin(yaw) * math.cos(pitch), math.sin(pitch), -math.cos(yaw) * math.cos(pitch))
end

function FlightModel.rotation(state: State): CFrame
	return CFrame.Angles(0, state.yaw, 0) * CFrame.Angles(state.pitch, 0, 0)
end

return FlightModel
