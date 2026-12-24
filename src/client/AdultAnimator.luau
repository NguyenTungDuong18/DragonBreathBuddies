--!strict
-- Rồng Trưởng thành (cấp 25 trở lên): thần thú dài 33 stud, 49 xương. Cùng giao diện với YouthAnimator.
-- Khác Thiếu niên: nặng và chậm hơn, thở sâu bằng lồng ngực, cổ chữ S ngẩng cao, thân uốn sóng dài, cúi đầu cho người chạy lên cổ.
-- Ý chính để chuyển động không bị cứng:
--  * Mỗi đốt thân giữ góc TUYỆT ĐỐI so với thân (pitch, yaw, roll), rồi mới đổi ra góc cục bộ. Nhờ vậy sóng thân chỉ là
--    một sóng sin chạy dọc theo chiều dài, biên độ tăng dần về đuôi.
--  * Đốt sau đuổi theo đốt trước bằng lò xo (nghiệm chính xác, ổn định ở mọi FPS), nên khi rẽ cả thân uốn thành đường cong rồi vung nhẹ.
--  * Trọng số trạng thái cũng là lò xo tắt dần: chuyển trạng thái có gia tốc đầu và cuối, không bao giờ giật.
-- Hệ trục mesh: trước -Z, trên +Y, trái rồng là -X. Góc rx dương = ngẩng, ry dương = quay trái, rz dương = nghiêng trái.
-- Quy ước: đứng/chạy thì SetTarget là điểm chân chạm đất; Fly/FlyFast/Hover thì SetTarget là tâm thân. Khi đổi giữa đất và trời,
-- hãy gọi SetState và SetTarget trong cùng một khung hình trước Update; animator tự nối hai cách tính cho mượt.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("DBB")
local MeshLoader = require(Shared:WaitForChild("MeshLoader") :: any) :: any

export type Element = "Fire" | "Wind" | "Ice" | "Storm"
export type State = "Idle" | "Run" | "Breath" | "Happy" | "Sleep" | "Fly" | "FlyFast" | "Hover" | "Bow" | "Roar" | "Rest"
export type Look = { key: string, recolor: (Color3) -> Color3 }
type Part = { part: MeshPart, bones: { Bone | false } }

local STATES = { "Idle", "Run", "Happy", "Sleep", "Fly", "FlyFast", "Hover", "Bow", "Roar", "Rest" } -- Breath là lớp phủ, không phải dáng thân
local AIR: { [string]: boolean } = { Fly = true, FlyFast = true, Hover = true }
local BLEND: { [string]: number } = { Idle = 6, Run = 8, Happy = 8, Sleep = 2.6, Fly = 4.6, FlyFast = 4.2, Hover = 4.2, Bow = 4.2, Roar = 8, Rest = 2.6 }

-- Chuỗi đốt chính, thứ tự cha trước con. 1 = Root, 2 = đốt dưới yên; 3-7 đi về trước; 8-19 đi về đuôi.
local CHAIN = { "Root", "Spine2", "Spine1", "Neck1", "Neck2", "Neck3", "Head", "Spine3", "Spine4", "Spine5", "Tail1", "Tail2", "Tail3", "Tail4", "Tail5", "Tail6", "Tail7", "Tail8", "TailTip" }
local PARENT = { 0, 1, 2, 3, 4, 5, 6, 2, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18 }
local COUNT = #CHAIN
local HEAD, FIRST_BACK = 7, 8
local LEGS = { "LegFL", "LegFR", "LegBL", "LegBR" }
-- Xếp lại từ đầu tới chóp đuôi, kèm bán kính thân tại từng khớp: dùng cho GetSpine
local SPINE = { 7, 6, 5, 4, 3, 2, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19 }
local RADIUS = { 1.0, 0.92, 1.2, 1.5, 1.45, 1.25, 1.08, 1.1, 1.12, 0.95, 0.84, 0.75, 0.67, 0.59, 0.5, 0.4, 0.3, 0.2 }
-- Ngoảnh đầu ngắm: phần góc mỗi đốt cổ gánh, và giới hạn
local AIM_SHARE = { 0, 0, 0.04, 0.16, 0.38, 0.68, 1 }
local AIM_YAW, AIM_DOWN, AIM_UP = math.rad(100), math.rad(-52), math.rad(50)
local ROAR_TIME = 1.6
local LOD_FAR = 260

local TELEPORT = 90 -- xa hơn thì nhảy thẳng tới đích
local MOUTH = Vector3.new(0, 11.40, -8.96) -- giữa miệng lúc đứng yên, hệ mesh
local SADDLE = Vector3.new(0, 6.50, -1.17) -- mặt đệm da trên vai
local RIDER_HEIGHT = 1.0 -- từ mặt yên lên tâm HumanoidRootPart khi ngồi
-- Mí mắt nằm chìm dưới da LID_HIDE stud; nhắm mắt = đẩy ra theo pháp tuyến của mắt
local LID_HIDE = 0.2635
local LID_NORMAL = Vector3.new(-0.6942, 0.0349, -0.7189).Unit

local sin, cos, exp, abs, sqrt, atan2, acos, clamp, max, min, pi = math.sin, math.cos, math.exp, math.abs, math.sqrt, math.atan2, math.acos, math.clamp, math.max, math.min, math.pi
local euler, vec = CFrame.fromEulerAnglesYXZ, Vector3.new
local ZERO = Vector3.zero
local rng = Random.new()

local function wrap(a: number): number
	return (a + pi) % (2 * pi) - pi
end
local function smooth(a: number, b: number, x: number): number
	local t = clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end
-- giới hạn mềm: gần 0 thì giữ nguyên, càng lớn càng bị ghìm, không bao giờ vượt m
local function soft(x: number, m: number): number
	return x / sqrt(1 + (x / m) * (x / m))
end
-- Hệ số nghiệm chính xác của lò xo sau dt giây: x' = g+(x-g)*a+v*b, v' = (x-g)*c+v*d
local function coef(omega: number, zeta: number, dt: number): (number, number, number, number)
	if zeta >= 0.999 then
		local e = exp(-omega * dt)
		return e * (1 + omega * dt), e * dt, -e * omega * omega * dt, e * (1 - omega * dt)
	end
	local w = omega * sqrt(1 - zeta * zeta)
	local e, s, c = exp(-zeta * omega * dt), sin(w * dt), cos(w * dt)
	local r = zeta * omega / w
	return e * (c + r * s), e * s / w, -e * omega * omega * s / w, e * (c - r * s)
end
local function finite(v: Vector3): boolean
	local s = v.X + v.Y + v.Z
	return s == s and abs(s) < 1e7
end

type Leg = {
	upper: number,
	lower: number,
	paw: number,
	parent: number, -- chỉ số trong CHAIN
	hip: Vector3, -- khớp trên so với đốt cha
	knee: Vector3,
	ankle: Vector3,
	foot: Vector3, -- vị trí cổ chân lúc đứng, hệ thân
	ky: number,
	kz: number,
	sy: number,
	sz: number,
	ax: number,
	ay: number,
	l1: number,
	l2: number,
	bend0: number,
	sign: number,
	side: number,
	front: boolean,
	gallop: number,
	trot: number,
}

local Dragon = {}
Dragon.__index = Dragon

export type Dragon = typeof(setmetatable(
	{} :: {
		element: string,
		model: Model,
		parts: { Part },
		skinned: boolean,
		state: State,
		base: string, -- dáng thân đang giữ khi state là Breath
		air: boolean,
		stateTime: number,
		frame: number,
		weight: { [string]: number },
		weightVel: { [string]: number },
		target: CFrame,
		ridden: boolean,
		rideTime: number,
		breathing: boolean,
		breath: number,
		breathVel: number,
		breathTime: number,
		flight: Vector3,
		flightTurn: number,
		flightAge: number,
		aim: Vector3?,
		aimSide: number,
		roarTime: number,
		-- thân
		placed: boolean,
		pos: Vector3,
		vel: Vector3,
		goalPos: Vector3,
		goalVel: Vector3,
		rotation: CFrame,
		fix: Vector3,
		fixVel: Vector3,
		world: CFrame,
		yaw: number,
		time: number,
		wave: number,
		stride: number,
		speed: number,
		vertical: number,
		-- xương
		names: { string },
		index: { [string]: number },
		pose: { CFrame },
		link: { Vector3 }, -- vector từ khớp cha tới khớp này lúc nghỉ
		along: { number }, -- khoảng cách dọc thân tính từ yên (âm = phía đầu)
		level: { number }, -- góc cần xoay để đốt nằm ngang
		grow: { number }, -- 0 ở yên, 1 ở chóp đuôi
		px: { number },
		yw: { number },
		rl: { number },
		at: { Vector3 },
		turn: { CFrame },
		legs: { Leg },
		-- lò xo: x = giá trị, v = vận tốc
		lagX: { number },
		lagXv: { number },
		lagY: { number },
		lagYv: { number },
		hair: { number },
		hairV: { number },
		misc: { number },
		miscV: { number },
		offset: Vector3,
		blinkIn: number,
		blink: number,
		seed: number,
		mouthRest: Vector3,
		saddleRest: Vector3,
		rootRest: Vector3,
		rest: { [string]: Vector3 },
		mark: { number }, -- vị trí 0..1 dọc sống lưng của từng khớp trong SPINE
	},
	Dragon
))

-- chỉ số trong misc: các đại lượng đi qua lò xo riêng
local BANK, CLIMB, STRETCH, LEAD, KICK, LOOK_Y, LOOK_X, WIND, INHALE, AIM_W, AIM_Y, AIM_P, REAR, YELL = 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14 -- WIND: pha gió, chỉ dùng ô v

--------------------------------------------------------------------- tính tư thế, không đụng tới Instance (kiểm thử được ngoài Roblox)
local function follow(self: Dragon, dt: number)
	local goal = self.target
	local goalYaw = select(2, goal:ToOrientation())
	if not self.placed or (goal.Position - self.pos).Magnitude > TELEPORT then
		self.placed = true
		self.pos, self.vel, self.rotation = goal.Position, ZERO, goal.Rotation
		self.goalPos, self.goalVel = goal.Position, ZERO
		self.fix, self.fixVel = ZERO, ZERO
		self.yaw = goalYaw
		for i = 1, COUNT do
			self.lagY[i], self.lagYv[i], self.lagX[i], self.lagXv[i] = goalYaw, 0, 0, 0
		end
		self.world = CFrame.new(self.pos) * self.rotation * CFrame.new(if self.air then -(self.rootRest :: any) else ZERO)
	end
	-- vận tốc của đích, dùng khi không có SetFlight và để bù trễ
	local step = (goal.Position - self.goalPos) / dt
	if step.Magnitude > 80 then
		step = step.Unit * 80
	end
	self.goalVel += (step - self.goalVel) * (1 - exp(-12 * dt))
	self.goalPos = goal.Position
	if self.ridden then
		self.pos, self.vel = goal.Position, self.goalVel
		self.rideTime += dt
		self.rotation = if self.rideTime > 0.4 then goal.Rotation else self.rotation:Lerp(goal.Rotation, 1 - exp(-(12 + 150 * self.rideTime) * dt))
	else
		local omega = 11
		local k = exp(-omega * dt)
		local lead = self.goalVel * 0.95
		local x = self.pos - (goal.Position - lead * dt) -- đích tự trôi với vận tốc lead, lò xo chỉ lo phần chênh
		local relative = self.vel - lead
		local temp = (relative + x * omega) * dt
		self.pos = goal.Position + (x + temp) * k
		self.vel = (relative - temp * omega) * k + lead
		self.rotation = self.rotation:Lerp(goal.Rotation, 1 - exp(-12 * dt))
	end
end

local function advance(self: Dragon, dt: number)
	if dt <= 0 then
		return
	end
	self.time += dt
	self.stateTime += dt
	self.flightAge += dt
	local t = self.time + self.seed
	local before = self.world.Position
	local wasPlaced = self.placed
	do
		-- chỗ đáng lẽ thân đã trôi tới trong khung hình này
		local drift = self.vel * dt
		local step = self.target.Position - self.goalPos
		before += if self.ridden and (step - drift).Magnitude < 0.6 then step else drift
	end
	follow(self, dt)

	-- đất <-> trời: gốc tính đổi từ bàn chân sang tâm thân, phần chênh được giữ lại rồi tan dần
	local air = AIR[self.base] == true
	local raw = CFrame.new(self.pos) * self.rotation
	if air ~= self.air then
		self.air = air
		local after = raw * (if air then -(self.rootRest :: any) else ZERO)
		local gap = before - after
		if wasPlaced and gap.Magnitude < 14 then
			self.fix = gap
		end
		self.miscV[KICK] += if air then 2.2 else -1.8 -- nhún người lúc cất cánh, chùng xuống lúc đáp
	end
	do
		local a, b, c, d = coef(6.5, 1, dt)
		self.fix, self.fixVel = self.fix * a + self.fixVel * b, self.fix * c + self.fixVel * d
	end
	self.world = (raw * CFrame.new(if air then -(self.rootRest :: any) else ZERO)) + self.fix
	local rotation = self.rotation

	-- trọng số trạng thái
	local w = self.weight
	local total = 0
	do
		local a, b, c, d = coef(BLEND[self.base], 1, dt)
		for _, name in STATES do
			local goal = if name == self.base then 1 else 0
			local x, v = w[name] - goal, self.weightVel[name]
			w[name] = max(goal + x * a + v * b, 0)
			self.weightVel[name] = x * c + v * d
			total += w[name]
		end
	end
	total = max(total, 1e-3)
	local wIdle, wRun, wHappy, wSleep = w.Idle / total, w.Run / total, w.Happy / total, w.Sleep / total
	local wFly, wFast, wHover = w.Fly / total, w.FlyFast / total, w.Hover / total
	local wBow, wRoar = w.Bow / total, w.Roar / total
	local wRest, asleep = w.Rest / total, wSleep
	wSleep += wRest -- Rest: nằm cuộn như ngủ nhưng ngóc đầu, mắt mở
	local doze = asleep + 0.38 * wRest
	local wAir = wFly + wFast + wHover
	local calm = if self.ridden then 0.6 else 1 -- có người cưỡi thì thân dưới yên êm hơn

	-- vận tốc, gia tốc
	local velocity = if self.flightAge < 0.25 then self.flight else self.goalVel
	local speed = velocity.Magnitude
	local oldSpeed = self.speed
	self.speed += (speed - self.speed) * (1 - exp(-9 * dt))
	self.vertical += (velocity.Y - self.vertical) * (1 - exp(-9 * dt))
	local pushed = (self.speed - oldSpeed) / dt
	local flatSpeed = sqrt(velocity.X * velocity.X + velocity.Z * velocity.Z)

	-- hướng thân (không bị nhảy ở ±180 độ)
	local pitchNow, yawNow = rotation:ToOrientation()
	local turned = wrap(yawNow - self.yaw)
	self.yaw += turned
	local yaw = self.yaw
	local yawRate = clamp(turned / dt, -4, 4)

	-- lò xo lẻ
	local X, V = self.misc, self.miscV
	local steer = clamp(yawRate * 0.42 - (if self.flightAge < 0.25 then self.flightTurn * 0.75 else 0), -1.2, 1.2)
	do
		local a, b, c, d = coef(4.8, 0.74, dt)
		local goal = steer * (0.36 * wAir + 0.08 * wRun)
		local x, v = X[BANK] - goal, V[BANK]
		X[BANK], V[BANK] = goal + x * a + v * b, x * c + v * d
		goal = 0
		if wAir > 0.01 and speed > 3 then
			goal = clamp(atan2(velocity.Y, max(flatSpeed, 4)), -0.75, 0.75) * 0.8 * min(speed / 12, 1)
			goal -= clamp(pitchNow, min(goal, 0), max(goal, 0)) -- đích đã tự ngẩng rồi thì chỉ thêm phần thiếu
		end
		goal *= wAir
		x, v = X[CLIMB] - goal, V[CLIMB]
		X[CLIMB], V[CLIMB] = goal + x * a + v * b, x * c + v * d
		goal = clamp(pushed * 0.0024, -0.04, 0.07) * (wAir + 0.4 * wRun) + 0.035 * wFast
		x, v = X[STRETCH] - goal, V[STRETCH]
		X[STRETCH], V[STRETCH] = goal + x * a + v * b, x * c + v * d
		goal = steer
		x, v = X[LEAD] - goal, V[LEAD]
		X[LEAD], V[LEAD] = goal + x * a + v * b, x * c + v * d
		a, b, c, d = coef(6.5, 0.45, dt)
		x, v = X[KICK], V[KICK]
		X[KICK], V[KICK] = x * a + v * b, x * c + v * d
	end
	local bank, climb, stretch, lead, kick = X[BANK], X[CLIMB], X[STRETCH], X[LEAD], X[KICK]

	-- lớp phun hơi: lấy hơi rồi mới phun; cả hai đi qua lò xo nên bật tắt lúc nào cũng mượt
	do
		local on = self.breathing or self.state == "Breath"
		self.breathTime = if on then self.breathTime + dt else 0
		local a, b, c, d = coef(13, 0.82, dt)
		local goal = if on then smooth(0.22, 0.34, self.breathTime) else 0
		local x, v = self.breath - goal, self.breathVel
		self.breath, self.breathVel = goal + x * a + v * b, x * c + v * d
		goal = if on then 1 - smooth(0.20, 0.32, self.breathTime) else 0
		x, v = X[INHALE] - goal, V[INHALE]
		X[INHALE], V[INHALE] = goal + x * a + v * b, x * c + v * d
	end
	local blow, inhale = clamp(self.breath, 0, 1.1), clamp(X[INHALE], 0, 1)
	local fire = max(blow, inhale)

	-- gầm: khuỵu lấy đà, chồm lên, gầm, đáp xuống rồi giữ thế đứng hiên ngang
	do
		local on = self.state == "Roar"
		self.roarTime = if on then self.roarTime + dt else 0
		local s = self.roarTime
		local a, b, c, d = coef(12, 0.74, dt)
		local goal = if on then smooth(0.14, 0.34, s) * (1 - smooth(1.05, 1.32, s)) - 0.30 * smooth(0, 0.08, s) * (1 - smooth(0.10, 0.2, s)) else 0
		local x, v = X[REAR] - goal, V[REAR]
		X[REAR], V[REAR] = goal + x * a + v * b, x * c + v * d
		goal = if on then smooth(0.24, 0.40, s) * (1 - smooth(1.15, ROAR_TIME, s)) else 0
		x, v = X[YELL] - goal, V[YELL]
		X[YELL], V[YELL] = goal + x * a + v * b, x * c + v * d
	end
	local rear, yell = X[REAR] * (1 - wAir), clamp(X[YELL], 0, 1.1)

	-- ngắm: hướng từ đầu tới mục tiêu, tính trong hệ của thân
	do
		local target = self.aim
		local goalW, gy, gp = 0, X[AIM_Y], X[AIM_P]
		if target then
			goalW = (1 - asleep) * (1 - wBow)
			local head = self.at[HEAD] + vec(0, self.turn[HEAD]:VectorToWorldSpace(self.mouthRest).Y, 0)
			local to = self.world:PointToObjectSpace(target) - head
			local flat = sqrt(to.X * to.X + to.Z * to.Z)
			if flat > 1.5 then
				gy = atan2(-to.X, -to.Z)
				-- mục tiêu gần như ngay sau lưng: giữ nguyên bên đang ngoảnh, không lật qua lật lại
				if abs(gy) > 2.3 and self.aimSide ~= 0 then
					gy = abs(gy) * self.aimSide
				else
					self.aimSide = if gy < 0 then -1 else 1
				end
				gy = clamp(gy, -AIM_YAW, AIM_YAW)
				gp = clamp(atan2(to.Y, flat), AIM_DOWN, AIM_UP)
			end
			if X[AIM_W] < 0.02 then
				X[AIM_Y], X[AIM_P] = self.yw[HEAD], self.px[HEAD] -- bắt đầu từ hướng đầu đang nhìn
			end
		end
		local a, b, c, d = coef(9, 1, dt)
		local x, v = X[AIM_W] - goalW, V[AIM_W]
		X[AIM_W], V[AIM_W] = clamp(goalW + x * a + v * b, 0, 1), x * c + v * d
		a, b, c, d = coef(8, 0.9, dt)
		x, v = X[AIM_Y] - gy, V[AIM_Y]
		X[AIM_Y], V[AIM_Y] = clamp(gy + x * a + v * b, -AIM_YAW, AIM_YAW), x * c + v * d
		x, v = X[AIM_P] - gp, V[AIM_P]
		X[AIM_P], V[AIM_P] = clamp(gp + x * a + v * b, AIM_DOWN, AIM_UP), x * c + v * d
	end
	local aimW, aimY, aimP = X[AIM_W], X[AIM_Y], X[AIM_P]
	local shake = (sin(t * 47) + sin(t * 31)) * 0.006 * blow

	-- sóng thân: dài và chậm, tần số theo tốc độ; pha được cộng dồn nên đổi tốc độ không giật
	local swim = wAir
	local rate = 2 * pi * ((0.36 + self.speed * 0.0078) * (wFly + wFast) + 0.34 * wHover + 0.17 * (wIdle + wRoar + wBow) + 0.24 * wHappy + 0.13 * wSleep)
	self.wave += rate * dt
	local gallop = smooth(11, 22, self.speed)
	local cadence = clamp(0.62 + self.speed * 0.032, 0.8, 1.75)
	self.stride += cadence * dt
	local stride = self.stride * 2 * pi
	local pulse = 1 + 0.14 * sin(t * 0.43) + 0.10 * sin(t * 0.71 + 1)
	local side = (0.78 * wFly + 0.56 * wFast + 0.40 * wHover) * pulse -- biên độ uốn ngang ở chóp đuôi
	local rise = (0.62 * wFly + 0.42 * wFast + 0.28 * wHover) * pulse -- biên độ uốn dọc
	local resp = sin(t * 1.25) -- thở sâu và chậm
	local joy = t * 5.0
	local hop = abs(sin(joy * 0.5)) -- giậm chân mừng

	-- nhìn quanh lúc rảnh: đổi hướng ngẫu nhiên theo sóng lệch nhịp
	local glance = (sin(t * 0.27) + sin(t * 0.46 + 2.1)) * 0.5
	do
		local a, b, c, d = coef(3.4, 0.85, dt)
		local goal = glance * (0.42 * wIdle + 0.16 * wHover) * (1 - blow)
		local x, v = X[LOOK_Y] - goal, V[LOOK_Y]
		X[LOOK_Y], V[LOOK_Y] = goal + x * a + v * b, x * c + v * d
		goal = sin(t * 0.53 + 0.7) * (0.10 * wIdle + 0.08 * wHover) * (1 - blow)
		x, v = X[LOOK_X] - goal, V[LOOK_X]
		X[LOOK_X], V[LOOK_X] = goal + x * a + v * b, x * c + v * d
	end
	local lookY, lookX = X[LOOK_Y], X[LOOK_X]

	-- đuôi đuổi theo hướng thân: mỗi đốt là một lò xo bám đốt trước
	local lagX, lagXv, lagY, lagYv = self.lagX, self.lagXv, self.lagY, self.lagYv
	do
		local a, b, c, d = coef(12.5, 0.62, dt)
		local gy, gx = yaw, climb + pitchNow
		for i = FIRST_BACK, COUNT do
			local x, v = lagY[i] - gy, lagYv[i]
			lagY[i], lagYv[i] = gy + x * a + v * b, x * c + v * d
			gy = lagY[i]
			x, v = lagX[i] - gx, lagXv[i]
			lagX[i], lagXv[i] = gx + x * a + v * b, x * c + v * d
			gx = lagX[i]
		end
	end

	-- góc tuyệt đối của từng đốt
	local px, yw, rl = self.px, self.yw, self.rl
	local along, level, grow = self.along, self.level, self.grow
	local phase = self.wave
	local rock = sin(stride + 0.9)
	local flex = sin(stride - 0.2) * gallop
	local tailLevel = 0.80 * wFly + 0.93 * wFast + 0.62 * wHover + 0.35 * wRun + 0.10 * wHappy
	local neckLevel = 0.42 * wFly + 0.74 * wFast + 0.06 * wHover + 0.24 * wRun * (0.5 + 0.5 * gallop)
	local bodyPitch = climb + (0.20 * wHover + 0.05 * wHappy) + kick * 0.12 + rock * 0.045 * wRun * calm + 0.10 * wHappy * hop - 0.04 * blow * (1 - wAir) + sin(phase + 0.6) * 0.030 * swim * calm
	bodyPitch += 0.40 * rear + 0.05 * wRoar * (1 - max(rear, 0)) - 0.17 * wBow
	local bodyRoll = bank + sin(phase * 0.5) * 0.03 * swim * calm + sin(t * 0.45) * 0.008 * wIdle
	for i = 1, COUNT do
		local g, u = grow[i], along[i]
		local pitch, turn, roll = bodyPitch, 0, bodyRoll
		if i >= FIRST_BACK then
			-- phía đuôi
			local lagTurn = soft(lagY[i] - yaw, 0.10 + 1.25 * g)
			local lagRise = soft(lagX[i] - (climb + pitchNow), 0.08 + 0.80 * g)
			local amp = 0.40 + 0.60 * g
			local p = phase - u * 0.235
			pitch += level[i] * tailLevel + lagRise + rise * amp * sin(p + 1.35)
			turn += lagTurn + side * amp * sin(p)
			roll = bodyRoll * (1 - 0.6 * g) + side * 0.4 * g * cos(p)
			if wIdle + wRoar > 0.003 then
				-- đứng yên: đuôi luôn uốn chữ S và quét chậm
				local k = wIdle + wRoar
				local s = phase - u * 0.24
				pitch += (sin(s * 1.3 + 0.8) * 0.09 * g + resp * 0.008) * k
				turn += (sin(s) * (0.10 + 0.46 * g) + 0.16 * sin(t * 0.31)) * smooth(0, 0.35, g) * k
			end
			if wRun > 0.003 then
				pitch += (-flex * 0.08 + sin(stride - u * 0.26) * (0.03 + 0.13 * g) - 0.04 * g) * wRun
				turn += sin(stride * 0.5 - u * 0.24) * (0.06 + 0.28 * g) * wRun
			end
			if wHappy > 0.003 then
				pitch += 0.10 * g * sin(joy - u * 0.24) * wHappy
				turn += sin(joy * 0.9 - u * 0.26) * (0.06 + 0.46 * g) * wHappy
			end
			if wHover > 0.003 then
				-- lơ lửng: đuôi buông xuống rồi cuộn vòng như con rồng quấn cột đình
				pitch += (0.40 * smooth(0, 0.4, g) - 0.55 * max(g - 0.45, 0)) * wHover
				turn += u * (0.030 + 0.010 * sin(t * 0.5)) * wHover
			end
			if wSleep > 0.003 then
				-- cuộn đuôi thành vòng lớn, hạ sát đất
				pitch += (level[i] * 0.99 + 0.010 * resp + (if g > 0.03 then 0.13 * (1 - g) else 0)) * wSleep
				turn += max(u - 1.5, 0) * 0.165 * wSleep
			end
			if wBow > 0.003 then
				pitch += (0.17 + 0.03 * g) * wBow
				turn += sin(phase - u * 0.22) * (0.06 + 0.34 * g) * wBow
			end
			if wRoar > 0.003 then
				pitch += -0.36 * rear * (1 - 0.35 * g) * wRoar
				turn += (sin(t * 2.2 - u * 0.24) * 0.22 * g + sin(t * 21 - u * 0.4) * 0.018 * yell) * wRoar
			end
			pitch -= blow * 0.04 * g
			turn += sin(t * 6 - u * 0.4) * 0.02 * g * blow
		elseif i >= 3 then
			-- phía đầu: f = 0.2 ở ngực tới 1 ở đầu
			local f = (i - 2) * 0.2
			local head = i == HEAD
			turn += lead * (0.08 + 0.30 * f) * (0.35 + 0.65 * (wAir + wRun)) + lookY * f * f
			pitch += lookX * f
			local p = phase - u * 0.30
			if head then
				-- đầu gần như đứng yên trong không gian: uy nghi và dễ ngắm bắn
				pitch = climb * 0.85 + lookX + kick * 0.04
				roll = bodyRoll * 0.4
				turn += side * 0.08 * sin(p)
				pitch += (0.025 * sin(phase + 2.4) + 0.04 * wFast - 0.05 * wHover) * swim
				pitch += (0.035 * sin(stride + 2.2) - 0.03) * wRun + (0.06 + 0.05 * hop) * wHappy - 0.018 * resp * wIdle - 0.03 * wIdle
				roll += sin(joy * 0.5) * 0.07 * wHappy
			else
				pitch += level[i] * neckLevel + rise * 0.30 * sin(p + 1.35)
				turn += side * 0.40 * sin(p) * (1.2 - f)
				pitch += (if i == 3 then 0.028 else 0.012 * f) * resp * (wIdle + wRoar + 0.5 * wBow) -- lồng ngực phồng lên theo nhịp thở
				pitch += (flex * 0.05 + 0.04 * f * sin(stride + 1.5)) * wRun
				pitch += 0.05 * f * (1 + hop) * wHappy
				pitch += 0.10 * f * wHover
			end
			if wSleep > 0.003 then
				if head then
					pitch += (-0.04 + 0.010 * resp) * doze
					turn += -1.45 * doze
				else
					pitch += (level[i] * (if i == 3 then 0.9 else 1.05) - 0.10 + 0.008 * resp) * doze
					turn += (if i == 3 then -0.15 elseif i == 4 then -0.45 elseif i == 5 then -0.80 else -1.15) * doze
				end
			end
			if wBow > 0.003 then
				-- hạ mình trang nghiêm: cổ trải dài thành dốc từ mặt đất lên vai, cằm chạm đất
				if head then
					pitch += (0.20 + 0.010 * resp) * wBow
				else
					pitch += (level[i] - (if i == 3 then 0 else 0.10)) * wBow
				end
			end
			if head then
				pitch += 0.26 * yell + (0.04 * (1 - yell) * wRoar) + 0.10 * min(rear, 0)
				turn += (sin(t * 27) * 0.012 + sin(t * 5.3) * 0.10) * yell
			elseif wRoar > 0.003 or yell > 0.003 then
				-- ngửa cổ lấy đà rồi vươn ra gầm
				pitch += (0.08 * f + 0.10 * max(rear, 0) * f) * wRoar - 0.30 * f * yell * (1 - wAir * 0.4) + 0.25 * f * min(rear, 0)
			end
			if fire > 0.003 then
				-- cổ rụt về sau thành chữ S, rồi phóng tới trước mà phun
				if head then
					pitch += 0.10 * inhale - 0.04 * blow + shake * 1.5
				elseif i > 3 then
					local coil = if i == 4 then 0.30 elseif i == 5 then 0.34 else 0.05
					pitch += coil * inhale - (0.12 + 0.16 * f) * blow * (1 - 0.6 * wFast - 0.25 * wFly) + shake * 0.6
				else
					pitch += 0.05 * inhale
				end
			end
			if aimW > 0.003 then
				local share = AIM_SHARE[i]
				if head then
					turn += (aimY - turn) * aimW
					pitch += (aimP + 0.08 * inhale + 0.20 * yell + shake * 1.5 - pitch) * aimW
					roll *= 1 - 0.7 * aimW
				else
					turn += (aimY * share + turn * 0.4 - turn) * aimW
					pitch += aimP * share * 0.25 * aimW
				end
			end
		else
			-- đốt dưới yên: chỉ nhận một phần rất nhỏ của sóng để người cưỡi không bị quật
			turn += side * 0.05 * sin(phase) * calm
			if i == 2 then
				pitch += resp * 0.006 * wIdle
			end
		end
		px[i], yw[i], rl[i] = pitch, turn, roll
	end

	-- vị trí thân so với đích
	local bob = 0
	bob += resp * 0.045 * wIdle
	bob += ((sin(stride - 0.6) * 0.30 * gallop + abs(sin(stride)) * 0.14 * (1 - gallop)) * calm - 0.18) * wRun
	bob += (sin(phase + 0.4) * 0.30 * (wFly + 0.6 * wFast) + (sin(t * 1.1) * 0.42 + sin(t * 0.73) * 0.16) * wHover) * calm
	bob += (hop * 0.30 - 0.12) * wHappy
	bob += (-2.45 + 0.05 * resp) * wSleep
	bob += -1.45 * wBow + (1.15 * max(rear, 0) + 1.6 * min(rear, 0)) * wRoar
	bob += kick * 0.22 - 0.22 * blow * (1 - wAir) - 0.10 * inhale
	local sway = sin(phase - 0.4) * 0.16 * swim * calm
	local recoil = (0.22 * blow - 0.20 * inhale) * calm
	local base = vec(sway, bob, recoil)
	self.offset = base

	-- góc tuyệt đối -> CFrame, vị trí khớp và góc cục bộ
	local at, turnOf, link, pose = self.at, self.turn, self.link, self.pose
	for i = 1, COUNT do
		local q = euler(px[i], yw[i], rl[i])
		turnOf[i] = q
		local parent = PARENT[i]
		if parent == 0 then
			at[i] = link[i] + base
			pose[i] = CFrame.new(base) * q
		else
			local pull = if i > 2 then link[i] * stretch else ZERO
			local qp = turnOf[parent]
			at[i] = at[parent] + qp:VectorToWorldSpace(link[i] + pull)
			pose[i] = CFrame.new(pull) * qp:ToObjectSpace(q)
		end
	end

	-- chân: đứng, chạy, ngủ dùng IK hai khớp; trên trời thì co lại và đạp nhẹ
	local index = self.index
	local reach = clamp(self.speed / cadence * 0.125, 0.45, 1.95)
	local lift = 0.75 + 0.75 * gallop
	for _, leg in self.legs do
		local parent = leg.parent
		local s = leg.side
		local qp = turnOf[parent]
		local goal = leg.foot
		local toe = 0 -- độ chúi của bàn chân so với mặt đất
		local stance = 0.58 - 0.14 * gallop
		if wRun > 0.003 then
			local cycle = (self.stride - (leg.trot + (leg.gallop - leg.trot) * gallop)) % 1
			local z, y
			if cycle < stance then
				z, y = reach * (2 * cycle / stance - 1), 0
				toe -= 0.55 * smooth(0.62, 1, cycle / stance) * wRun
			else
				local q = (cycle - stance) / (1 - stance)
				z, y = reach * cos(pi * q), lift * sin(pi * q) * (1.15 - 0.3 * q)
				toe += (-1.15 * (1 - smooth(0, 0.75, q)) + 0.30 * sin(pi * q) * q + 0.60 * (1 - smooth(0, 0.18, q))) * wRun
			end
			goal += vec(-s * 0.18, y, z) * wRun
		end
		if wSleep > 0.003 then
			goal += (if leg.front then vec(s * 0.45, 0, -1.0) else vec(s * 0.55, 0, -0.5)) * wSleep
		end
		if wHappy > 0.003 then
			-- giậm chân trước: nhấc từng bên một
			local stomp = if leg.front then max(sin(joy * 0.5 + (if s > 0 then 0 else pi)), 0) else 0
			goal += vec(0, 1.3 * stomp, -0.5 * stomp) * wHappy
			toe -= 0.7 * stomp * wHappy
		end
		if wBow > 0.003 then
			goal += (if leg.front then vec(s * 0.75, 0, -1.15) else vec(s * 0.15, 0, -0.1)) * wBow
			toe += (if leg.front then 0.10 else 0) * wBow
		end
		if wRoar > 0.003 then
			local up = max(rear, 0)
			goal += (if leg.front then vec(s * 0.25, 3.7 * up, -0.9 * up + 0.35 * sin(t * 6 + s) * up) else vec(s * 0.25, 0, 0)) * wRoar
			toe -= (if leg.front then 0.8 * up else 0) * wRoar
		end
		if fire > 0.003 then
			goal += vec(s * 0.22, 0, if leg.front then -0.30 else 0.15) * blow * (1 - wAir)
		end
		-- IK trong mặt phẳng YZ của đốt cha
		local d = qp:VectorToObjectSpace(goal - (at[parent] + qp:VectorToWorldSpace(leg.hip)))
		-- chân luôn ở dưới khớp háng và không gập sát quá: góc liên tục, không lật chân
		local dy = min(d.Y, -0.5)
		local full = leg.l1 + leg.l2
		local dist = max(sqrt(dy * dy + d.Z * d.Z), abs(leg.l1 - leg.l2) + 0.75)
		if dist > full * 0.89 then
			-- gần duỗi thẳng thì ghìm dần, gối không bật khóa
			local over = (dist / full - 0.89) * 11
			dist = full * (0.89 + over / (1 + over) / 11)
		end
		local bend = acos(clamp((dist * dist - leg.l1 * leg.l1 - leg.l2 * leg.l2) / (2 * leg.l1 * leg.l2), -1, 1))
		local delta = leg.sign * bend - leg.bend0
		local cd, sd = cos(delta), sin(delta)
		local hy, hz = leg.ky + leg.sy * cd - leg.sz * sd, leg.kz + leg.sy * sd + leg.sz * cd
		local swing = wrap(atan2(d.Z, dy) - atan2(hz, hy))
		local flat = -(px[parent] + swing + delta) + toe
		local splay = clamp(atan2(d.X, max(-d.Y, 0.8)) - atan2(leg.ax, -leg.ay), -0.6, 0.6)
		if wAir > 0.003 then
			-- dáng bay: tay co trước ngực, chân sau duỗi xuôi theo thân, đạp nước theo sóng
			local paddle = sin(phase * 1.0 - (if leg.front then 0 else 1.9) + (if s > 0 then pi else 0))
			local up, low, out, curl
			if leg.front then
				up = -0.98 * wFly - 0.72 * wFast - 0.42 * wHover + paddle * (0.15 * wFly + 0.08 * wFast + 0.26 * wHover)
				low = 1.92 * wFly - 0.62 * wFast + 1.05 * wHover + cos(phase + s) * (0.16 * wFly + 0.05 * wFast + 0.22 * wHover)
				out = s * (0.10 * wFly + 0.16 * wHover)
				curl = -0.75 * wFly - 1.15 * wFast - 0.70 * wHover - 0.25 * paddle * (wFly + wHover)
			else
				up = -1.30 * wFly - 1.56 * wFast - 0.42 * wHover + paddle * (0.17 * wFly + 0.07 * wFast + 0.24 * wHover)
				low = 0.42 * wFly + 0.66 * wFast + 0.10 * wHover + cos(phase - 1.9 + s) * (0.18 * wFly + 0.06 * wFast + 0.22 * wHover)
				out = s * (0.04 * wFly + 0.12 * wHover)
				curl = -1.05 * wFly - 1.25 * wFast - 0.75 * wHover - 0.28 * sin(phase - 2.9 + (if s > 0 then pi else 0)) * (wFly + wHover)
			end
			up += clamp(-pushed * 0.004, -0.15, 0.15) + bank * s * -0.12
			local ground = 1 - wAir
			swing = swing * ground + up
			delta = delta * ground + low
			splay = splay * ground + out
			flat = flat * ground + curl
		end
		pose[leg.upper] = CFrame.Angles(0, 0, splay) * CFrame.Angles(swing, 0, 0)
		pose[leg.lower] = CFrame.Angles(delta, 0, 0)
		pose[leg.paw] = CFrame.Angles(flat, 0, 0)
	end

	-- bờm và râu: đuổi theo đầu bằng lò xo mềm, chênh lệch chính là độ văng
	local hair, hairV = self.hair, self.hairV
	local headYaw, headPitch, headUp = yaw + yw[HEAD], px[HEAD] + pitchNow, at[HEAD].Y + clamp(self.vertical, -30, 30) * 0.022
	local function chase(i: number, goal: number, a: number, b: number, c: number, d: number): number
		local x, v = hair[i] - goal, hairV[i]
		hair[i], hairV[i] = goal + x * a + v * b, x * c + v * d
		return hair[i]
	end
	local a1, b1, c1, d1 = coef(8.2, 0.42, dt)
	local a2, b2, c2, d2 = coef(6.4, 0.44, dt)
	local y1, x1, u1 = chase(1, headYaw, a1, b1, c1, d1), chase(2, headPitch, a1, b1, c1, d1), chase(3, headUp, a1, b1, c1, d1)
	local y2, x2, u2 = chase(4, y1, a2, b2, c2, d2), chase(5, x1, a2, b2, c2, d2), chase(6, u1, a2, b2, c2, d2)
	local swingY = soft(y1 - headYaw, 0.55)
	local swingX = soft((x1 - headPitch) - (u1 - headUp) * 0.30, 0.45)
	local tipY = soft(y2 - y1, 0.6)
	local tipX = soft((x2 - x1) - (u2 - u1) * 0.32, 0.5)
	local wind = clamp(self.speed / 40, 0, 1.2)
	local gust = 1.9 + 6 * wind
	local flutter = 0.038 + 0.045 * wind
	-- gió ép bờm xuôi về sau, phun hơi thì bờm dựng lên
	local press = -0.10 * wind - 0.16 * blow + 0.10 * wSleep + 0.26 * yell
	local spread = 0.10 * blow + 0.30 * yell + 0.12 * wHappy * hop - 0.10 * wind
	V[WIND] += gust * dt
	local windPhase = V[WIND]
	local function mane(name: string, sideSign: number, lagPhase: number, gain: number)
		local f1, f2 = sin(windPhase - lagPhase) * flutter, sin(windPhase - lagPhase - 1.25) * flutter * 1.7
		local s1, s2 = cos(windPhase * 0.77 - lagPhase) * flutter * 0.7, cos(windPhase * 0.77 - lagPhase - 1.2) * flutter * 1.2
		pose[index[name .. "1"]] = euler(swingX * gain + press + f1, swingY * gain + s1 + spread * sideSign, 0)
		pose[index[name .. "2"]] = euler(tipX * gain + press * 0.4 + f2, tipY * gain + s2 + spread * 0.5 * sideSign, 0)
	end
	mane("ManeC", 0, 0, 1)
	mane("ManeL", -1, 0.7, 0.9)
	mane("ManeR", 1, 1.1, 0.9)
	mane("ManeN", 0, 1.9, 0.6)
	mane("ManeM", 0, 2.7, 0.45)
	pose[index.Beard] = euler(-(tipX * 0.6 + sin(windPhase - 0.5) * 0.06) + 0.30 * wind + 0.45 * wBow + 0.3 * wSleep, tipY * 0.6 + sin(windPhase * 0.6) * 0.05, 0)
	for s = -1, 1, 2 do
		-- râu: sợi dài mềm, sóng riêng chạy từ gốc ra ngọn
		local p = windPhase * 0.72 + s * 0.6
		local curl = 0.10 + 0.07 * wind
		local sweep = s * (-0.22 * wind + 0.18 * blow - 0.05 * wSleep)
		local name = if s < 0 then "WhiskerL" else "WhiskerR"
		pose[index[name .. "1"]] = euler(swingX * 1.2 + sin(p) * curl, swingY * 1.2 + sweep + cos(p * 0.8) * curl * 0.7, 0)
		pose[index[name .. "2"]] = euler(tipX * 1.5 + sin(p - 1.4) * curl * 1.9, tipY * 1.5 + sweep * 0.6 + cos(p * 0.8 - 1.3) * curl * 1.4, 0)
	end

	-- hàm
	local pant = (0.06 + 0.05 * sin(stride)) * wRun * gallop
	pose[index.Jaw] = CFrame.Angles(-(0.62 * yell + 0.52 * blow * (1 - 0.7 * min(yell, 1)) + 0.08 * inhale + pant + (0.10 + 0.06 * hop) * wHappy + 0.03 * wFast) + 0.01 * resp + shake * 3, 0, 0)

	-- chớp mắt ngẫu nhiên, đôi khi chớp kép
	self.blinkIn -= dt
	if self.blinkIn <= 0 then
		self.blink = 0
		self.blinkIn = if rng:NextNumber() < 0.08 then 0.32 else rng:NextNumber(3, 8)
	end
	self.blink += dt
	local shut = max(smooth(0, 0.08, self.blink) * (1 - smooth(0.13, 0.28, self.blink)), smooth(0.25, 0.85, asleep))
	for i = 1, 2 do
		local normal = if i == 1 then LID_NORMAL else vec(-LID_NORMAL.X, LID_NORMAL.Y, LID_NORMAL.Z)
		local axis = vec(-normal.Z, 0, normal.X).Unit
		local turnLid = CFrame.fromAxisAngle(axis, -math.rad(14) * sin(pi * shut))
		pose[index[if i == 1 then "EyelidL" else "EyelidR"]] = CFrame.new(normal * (LID_HIDE + 0.012) * shut) * turnLid
	end
end

--------------------------------------------------------------------- khởi tạo
local function newState(element: string, bones: { any }): Dragon
	local zeros = function(n: number): { number }
		return table.create(n, 0)
	end
	local self = setmetatable({
		element = element,
		model = nil :: any,
		parts = {},
		skinned = false,
		state = "Idle" :: State,
		base = "Idle",
		air = false,
		stateTime = 0,
		frame = rng:NextInteger(0, 1),
		weight = {},
		weightVel = {},
		target = CFrame.identity,
		ridden = false,
		rideTime = 0,
		breathing = false,
		breath = 0,
		breathVel = 0,
		breathTime = 0,
		flight = ZERO,
		flightTurn = 0,
		flightAge = 100,
		aim = nil :: Vector3?,
		aimSide = 0,
		roarTime = 0,
		placed = false,
		pos = ZERO,
		vel = ZERO,
		goalPos = ZERO,
		goalVel = ZERO,
		rotation = CFrame.identity,
		fix = ZERO,
		fixVel = ZERO,
		world = CFrame.identity,
		yaw = 0,
		time = 0,
		wave = rng:NextNumber(0, 6),
		stride = rng:NextNumber(0, 1),
		speed = 0,
		vertical = 0,
		names = {},
		index = {},
		pose = {},
		link = {},
		along = zeros(COUNT),
		level = zeros(COUNT),
		grow = zeros(COUNT),
		px = zeros(COUNT),
		yw = zeros(COUNT),
		rl = zeros(COUNT),
		at = table.create(COUNT, ZERO),
		turn = table.create(COUNT, CFrame.identity),
		legs = {},
		lagX = zeros(COUNT),
		lagXv = zeros(COUNT),
		lagY = zeros(COUNT),
		lagYv = zeros(COUNT),
		hair = zeros(6),
		hairV = zeros(6),
		misc = zeros(14),
		miscV = zeros(14),
		offset = ZERO,
		blinkIn = rng:NextNumber(1, 3),
		blink = 10,
		seed = rng:NextNumber(0, 40),
		mouthRest = ZERO,
		saddleRest = ZERO,
		rootRest = vec(0, 4.89, -0.57),
		rest = {},
		mark = table.create(#SPINE, 0),
	}, Dragon) :: any
	for _, name in STATES do
		self.weight[name] = if name == "Idle" then 1 else 0
		self.weightVel[name] = 0
	end
	-- xương chính đứng đầu danh sách để dùng chung chỉ số với CHAIN
	local rest: { [string]: Vector3 } = {}
	for _, bone in bones do
		rest[bone.name] = vec(bone.pos[1], bone.pos[2], bone.pos[3])
	end
	self.rest = rest
	for i, name in CHAIN do
		self.names[i] = name
		self.index[name] = i
	end
	for _, bone in bones do
		if not self.index[bone.name] then
			self.names[#self.names + 1] = bone.name
			self.index[bone.name] = #self.names
		end
	end
	for i = 1, #self.names do
		self.pose[i] = CFrame.identity
	end
	for i, name in CHAIN do
		assert(rest[name], `thiếu xương {name}`)
		local parent = PARENT[i]
		self.link[i] = rest[name] - (if parent > 0 then rest[CHAIN[parent]] else ZERO)
		if i >= FIRST_BACK then
			self.along[i] = (if i == FIRST_BACK then 0 else self.along[i - 1]) + self.link[i].Magnitude
		elseif i > 2 then
			self.along[i] = self.along[i - 1] - self.link[i].Magnitude
		end
		self.at[i] = rest[name]
	end
	for i = 3, COUNT do
		-- hướng của đốt: tới khớp kế tiếp
		if i ~= HEAD and i ~= COUNT then
			local nextName = CHAIN[i + 1]
			local d = rest[nextName] - rest[CHAIN[i]]
			self.level[i] = wrap((if i >= FIRST_BACK then pi / 2 else -pi / 2) - atan2(d.Z, d.Y))
		elseif i == COUNT then
			self.level[i] = self.level[i - 1]
		end
		if i >= FIRST_BACK then
			self.grow[i] = self.along[i] / self.along[COUNT]
		end
	end
	for i = FIRST_BACK, COUNT do
		self.grow[i] = (self.along[i] / self.along[COUNT]) ^ 1.15
	end
	local gallops, trots = { 0.5, 0.62, 0.0, 0.12 }, { 0, 0.5, 0.5, 0 }
	for i, name in LEGS do
		local hip, knee = rest[name .. "1"], rest[name .. "2"]
		local front = i <= 2
		local parent = if front then "Spine1" else "Spine4"
		local mirrored = if i % 2 == 1 then -1 else 1
		local ankle = rest[name .. "3"]
		local k, s, a = knee - hip, ankle - knee, ankle - hip
		local bend0 = wrap(atan2(s.Z, s.Y) - atan2(k.Z, k.Y))
		self.legs[i] = {
			upper = self.index[name .. "1"],
			lower = self.index[name .. "2"],
			paw = self.index[name .. "3"],
			parent = self.index[parent],
			hip = hip - rest[parent],
			knee = k,
			ankle = s,
			foot = ankle,
			ky = k.Y,
			kz = k.Z,
			sy = s.Y,
			sz = s.Z,
			ax = a.X,
			ay = a.Y,
			l1 = sqrt(k.Y * k.Y + k.Z * k.Z),
			l2 = sqrt(s.Y * s.Y + s.Z * s.Z),
			bend0 = bend0,
			sign = if bend0 < 0 then -1 else 1,
			side = mirrored,
			front = front,
			gallop = gallops[i],
			trot = trots[i],
		}
	end
	local length = 0
	for k = 2, #SPINE do
		length += (rest[CHAIN[SPINE[k]]] - rest[CHAIN[SPINE[k - 1]]]).Magnitude
		self.mark[k] = length
	end
	for k = 1, #SPINE do
		self.mark[k] /= length
	end
	self.rootRest = rest.Root
	self.mouthRest = MOUTH - rest.Head
	self.saddleRest = SADDLE - rest.Spine2
	self.hair[3], self.hair[6] = rest.Head.Y, rest.Head.Y
	return self
end

--------------------------------------------------------------------- API
local AdultAnimator = {}

function AdultAnimator.new(element: Element, parent: Instance, quality: "High" | "Medium" | "Light", look: Look?): Dragon
	local folder = Shared:WaitForChild("MeshData")
	local data = (require :: any)(folder:WaitForChild("DragonAdult" .. element))
	local self = newState(element, data.bones or {})
	local model = Instance.new("Model")
	model.Name = "DragonAdult" .. element
	self.model = model
	local kinds = if quality == "Light" then { "mesh" } else { "mesh", "outline" }
	for _, kind in kinds do
		local ok, result = pcall(MeshLoader.create, data, kind, look)
		if ok then
			local part = result :: MeshPart
			part.Name = kind
			local bones: { Bone | false } = table.create(#self.names, false)
			local found = 0
			for _, item in part:GetDescendants() do
				if item:IsA("Bone") and self.index[item.Name] then
					bones[self.index[item.Name]] = item
					found += 1
				end
			end
			part.Parent = model
			if kind == "mesh" then
				model.PrimaryPart = part
				self.skinned = found >= #self.names
			end
			self.parts[#self.parts + 1] = { part = part, bones = bones }
		elseif kind == "mesh" then
			model:Destroy()
			error(`AdultAnimator: không dựng được mesh rồng {element}: {result}`)
		else
			warn(`AdultAnimator: không dựng được viền rồng {element}: {result}`)
		end
	end
	if not self.skinned then
		warn(`AdultAnimator: mesh rồng {element} không có đủ xương, chuyển sang chế độ khối cứng nhún nhảy`)
	end
	model.Parent = parent
	return self
end

-- Đứng/chạy: tư thế bàn chân trên đất. Bay: tư thế tâm thân.
function Dragon.SetTarget(self: Dragon, cf: CFrame)
	if finite(cf.Position) and finite(cf.LookVector) then
		self.target = cf
	end
end

function Dragon.SetState(self: Dragon, state: State)
	if state == self.state then
		return
	end
	if state == "Breath" then
		-- phun hơi là lớp phủ: đang bay thì vẫn bay, đang trên đất thì đứng tấn
		self.base = if AIR[self.base] then self.base else "Idle"
	elseif state == "Roar" then
		self.base = if AIR[self.base] then self.base else "Roar" -- đang bay thì chỉ đầu và bờm gầm
	elseif self.weight[state] then
		self.base = state :: string
	else
		return
	end
	self.state = state
	self.stateTime = 0
end

-- velocity: vận tốc thế giới (stud/giây). turn: -1 rẽ trái .. 1 rẽ phải.
function Dragon.SetFlight(self: Dragon, velocity: Vector3, turn: number)
	if finite(velocity) then
		self.flight = if velocity.Magnitude > 120 then velocity.Unit * 120 else velocity
		self.flightAge = 0
	end
	if turn == turn then
		self.flightTurn = clamp(turn, -1, 1)
	end
end

function Dragon.SetBreathing(self: Dragon, on: boolean)
	self.breathing = on
end

-- Cú nhún của thân (âm = lún xuống, dương = bật lên): người nhảy lên hay đáp xuống rồng. Đi qua lò xo KICK nên tắt dần êm.
function Dragon.Kick(self: Dragon, amount: number)
	self.miscV[KICK] += amount
end

function Dragon.SetRidden(self: Dragon, on: boolean)
	if on ~= self.ridden and self.placed then
		-- phần đang lệch được giữ lại rồi tan dần, không giật khi vừa lên hoặc xuống lưng
		self.fix += self.pos - (if on then self.target.Position else self.pos)
	end
	self.ridden = on
	self.rideTime = if self.placed then 0 else 1
end

local function rigid(self: Dragon): CFrame
	return self.world * CFrame.new(self.rootRest + self.offset) * euler(self.px[1], self.yw[1], self.rl[1]) * CFrame.new(-(self.rootRest :: any))
end

function Dragon.GetMouth(self: Dragon): CFrame
	if #self.parts > 0 and not self.skinned then
		return rigid(self) * CFrame.new(MOUTH)
	end
	return self.world * (self.turn[HEAD] + self.at[HEAD]) * CFrame.new(self.mouthRest)
end

-- CFrame cho HumanoidRootPart của người cưỡi: bám đúng mặt yên, chỉ nghiêng theo một phần để không chóng mặt.
function Dragon.GetSeat(self: Dragon): CFrame
	if #self.parts > 0 and not self.skinned then
		return rigid(self) * CFrame.new(SADDLE + vec(0, RIDER_HEIGHT, 0))
	end
	local top = self.at[2] + self.turn[2]:VectorToWorldSpace(self.saddleRest)
	return self.world * CFrame.new(top) * euler(self.px[2] * 0.7, self.yw[2] * 0.5, self.rl[2] * 0.8) * CFrame.new(0, RIDER_HEIGHT, 0)
end

-- Đầu và cổ ngoảnh về phía mục tiêu (tối đa 100 độ mỗi bên). nil = nhìn thẳng.
function Dragon.SetAim(self: Dragon, target: Vector3?)
	self.aim = if target and finite(target) then target else nil
end

-- u: 0 = đầu .. 1 = chóp đuôi. Trả về CFrame trên trục sống lưng (LookVector về phía đầu, UpVector về phía lưng) và bán kính thân.
function Dragon.GetSpine(self: Dragon, u: number): (CFrame, number)
	local mark, at, turnOf = self.mark, self.at, self.turn
	local n = #SPINE
	u = clamp(u, 0, 1)
	local k = 1
	while k < n - 1 and mark[k + 1] < u do
		k += 1
	end
	local h = mark[k + 1] - mark[k]
	local f = (u - mark[k]) / h
	local ia, ib = SPINE[k], SPINE[k + 1]
	local a, b = at[ia], at[ib]
	local slope = (b - a) / h
	-- đường cong Hermite qua các khớp: liên tục cả vị trí lẫn hướng
	local ma = if k > 1 then (b - at[SPINE[k - 1]]) / (mark[k + 1] - mark[k - 1]) else slope
	local mb = if k < n - 1 then (at[SPINE[k + 2]] - a) / (mark[k + 2] - mark[k]) else slope
	local f2 = f * f
	local f3 = f2 * f
	local p = a * (2 * f3 - 3 * f2 + 1) + ma * ((f3 - 2 * f2 + f) * h) + b * (3 * f2 - 2 * f3) + mb * ((f3 - f2) * h)
	local d = (b - a) * (6 * (f - f2) / h) + ma * (3 * f2 - 4 * f + 1) + mb * (3 * f2 - 2 * f)
	local look = -(d :: any).Unit
	local right = (turnOf[ia].RightVector:Lerp(turnOf[ib].RightVector, f) :: any)
	right = (right - look * right:Dot(look)).Unit
	return self.world * CFrame.fromMatrix(p, right, right:Cross(look), -look), RADIUS[k] + (RADIUS[k + 1] - RADIUS[k]) * f
end

-- Điểm bám cho hiệu ứng và người cưỡi, luôn theo tư thế hiện tại
local ANCHOR_SPINE: { [string]: number } = { Neck = 0.13, Hip = 0.42, TailMid = 0.70, TailTip = 1 }
local ANCHOR_BONE: { [string]: { number | Vector3 } } = {
	Head = { HEAD, vec(0, 11.9, -6.73) },
	HeadTop = { HEAD, vec(0, 12.96, -5.7) },
	Muzzle = { HEAD, vec(0, 11.81, -9.15) },
	Chest = { 3, vec(0, 4.2, -4.2) },
	Back = { 2, SADDLE },
	EyeL = { HEAD, vec(-0.57, 12.11, -6.81) },
	EyeR = { HEAD, vec(0.57, 12.11, -6.81) },
}
local ANCHOR_PAW: { [string]: number } = { PawFL = 1, PawFR = 2, PawBL = 3, PawBR = 4 }
function Dragon.GetAnchor(self: Dragon, name: string): CFrame
	local u = ANCHOR_SPINE[name]
	if u then
		return (self:GetSpine(u))
	end
	local paw = ANCHOR_PAW[name]
	if paw then
		local leg = self.legs[paw]
		local pose = self.pose
		return self.world
			* (self.turn[leg.parent] + self.at[leg.parent])
			* CFrame.new(leg.hip)
			* pose[leg.upper]
			* CFrame.new(leg.knee)
			* pose[leg.lower]
			* CFrame.new(leg.ankle)
			* pose[leg.paw]
			* CFrame.new(0, -0.6, -0.6)
	end
	local item = ANCHOR_BONE[name] or ANCHOR_BONE.Back
	local bone = item[1] :: number
	return self.world * (self.turn[bone] + self.at[bone]) * CFrame.new((item[2] :: Vector3) - self.rest[CHAIN[bone]])
end

function Dragon.Update(self: Dragon, dt: number)
	if #self.parts == 0 or dt ~= dt then
		return
	end
	advance(self, clamp(dt, 0, 0.1))
	if self.skinned then
		local pose = self.pose
		-- rồng ở xa: vẫn tính tư thế mỗi khung hình nhưng chỉ ghi xương cách khung; viền đang ẩn thì khỏi ghi
		self.frame += 1
		local camera = workspace.CurrentCamera
		local far = camera ~= nil and not self.ridden and (camera.CFrame.Position - self.pos).Magnitude > LOD_FAR
		local skip = far and self.frame % 2 == 0
		for _, item in self.parts do
			item.part:PivotTo(self.world)
			if skip or item.part.LocalTransparencyModifier >= 1 then
				continue
			end
			for i, bone in item.bones do
				if bone then
					bone.Transform = pose[i]
				end
			end
		end
	else
		-- dự phòng: cả khối nhún và nghiêng theo thân
		local cf = rigid(self)
		for _, item in self.parts do
			item.part:PivotTo(cf)
		end
	end
end

function Dragon.Destroy(self: Dragon)
	table.clear(self.parts)
	if self.model then
		self.model:Destroy()
	end
end

-- Chỉ dùng cho kiểm thử ngoài Roblox
AdultAnimator._test = { newState = newState, advance = advance }

return AdultAnimator
