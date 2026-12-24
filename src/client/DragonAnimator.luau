--!strict
-- Dựng rồng bé (mesh + viền) và điều khiển xương hoàn toàn bằng code.
-- Mỗi trạng thái cộng dồn góc quay vào một bảng tư thế theo trọng số, nên chuyển trạng thái luôn mượt.
-- Hệ trục mesh: mặt trước -Z, trên +Y, bên trái rồng là -X. Góc rx dương = ngẩng lên, ry dương = quay trái.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("DBB")
local MeshLoader = require(Shared:WaitForChild("MeshLoader") :: any) :: any

export type Element = "Fire" | "Wind" | "Ice" | "Storm"
export type Look = { key: string, recolor: (Color3) -> Color3 }
export type State = "Idle" | "Run" | "Breath" | "Happy" | "Sleep" | "Hatch"
type Part = { part: MeshPart, bones: { [string]: Bone } }

local STATES: { State } = { "Idle", "Run", "Breath", "Happy", "Sleep", "Hatch" }
-- Tốc độ hòa vào từng trạng thái (1/giây)
local BLEND: { [string]: number } = { Idle = 7, Run = 9, Breath = 12, Happy = 11, Sleep = 3.2, Hatch = 60 }
-- Nhịp thở và nhìn quanh theo tính cách: Băng khoan thai, Sét hiếu động
local TEMPO: { [string]: number } = { Fire = 1, Wind = 1, Ice = 0.75, Storm = 1.3 }
-- Đuôi mỗi bé cong khác nhau nên lúc ngủ cần uốn thêm để nằm sát đất
local SLEEP_BEND: { [string]: { number } } = { Ice = { -0.05, -0.04, -0.04, 0, 0 }, Storm = { 0.12, 0.42, 0.22, -0.05, -0.30 } }
local TAIL = { "Tail1", "Tail2", "Tail3", "Tail4", "Tail5" }
local TELEPORT = 45 -- xa hơn thì nhảy thẳng tới đích
local MOUTH = Vector3.new(0, 1.63, -1.80) -- vị trí miệng lúc đứng yên, trong hệ mesh
-- Mí mắt nằm chìm dưới da LID_HIDE stud; nhắm mắt = đẩy ra theo pháp tuyến của mắt
local LID_HIDE = 0.15
local LID_NORMAL = Vector3.new(-0.4575, 0.2427, -0.8555).Unit

local sin, cos, exp, abs, clamp, pi = math.sin, math.cos, math.exp, math.abs, math.clamp, math.pi
local rng = Random.new()

local function wrap(a: number): number
	return (a + pi) % (2 * pi) - pi
end
local function smooth(a: number, b: number, x: number): number
	local t = clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

local Dragon = {}
Dragon.__index = Dragon

export type Dragon = typeof(setmetatable(
	{} :: {
		element: string,
		model: Model,
		parts: { Part },
		skinned: boolean,
		state: State,
		stateTime: number,
		weight: { [string]: number },
		target: CFrame,
		pos: Vector3,
		vel: Vector3,
		goalPos: Vector3,
		goalVel: Vector3,
		rotation: CFrame,
		placed: boolean,
		time: number,
		phase: number,
		speed: number,
		rest: { [string]: Vector3 },
		parentOf: { [string]: string },
		order: { string },
		rx: { [string]: number },
		ry: { [string]: number },
		rz: { [string]: number },
		offset: { [string]: Vector3 },
		pose: { [string]: CFrame },
		tailYaw: { number },
		tailPitch: { number },
		mane: Vector3,
		maneVel: Vector3,
		lift: number,
		blinkIn: number,
		blink: number,
		lid: number,
		squint: number,
		seed: number,
		world: CFrame,
	},
	Dragon
))

-- Cộng góc (radian) vào xương
local function add(self: Dragon, bone: string, x: number, y: number, z: number)
	self.rx[bone] += x
	self.ry[bone] += y
	self.rz[bone] += z
end
local function move(self: Dragon, bone: string, v: Vector3)
	self.offset[bone] += v
end

--------------------------------------------------------------------- các tư thế (w = trọng số, t = thời gian)
local function idle(self: Dragon, w: number, t: number)
	local breath = sin(t * 2.1)
	move(self, "Hips", Vector3.new(0, breath * 0.014 * w, 0))
	add(self, "Hips", 0, sin(t * 0.7) * 0.03 * w, sin(t * 0.7) * 0.025 * w)
	add(self, "Chest", breath * 0.022 * w, 0, 0)
	add(self, "Neck", breath * 0.03 * w, sin(t * 0.55) * 0.07 * w, 0)
	-- đảo mắt nhìn quanh: hai sóng lệch nhịp để không lặp lại lộ liễu, thỉnh thoảng nghiêng đầu
	local look = sin(t * 0.41 + self.seed) + sin(t * 0.67 + self.seed * 2.3)
	add(self, "Head", -breath * 0.03 * w, look * 0.13 * w, smooth(1.0, 1.7, look) * 0.22 * w)
	for i, name in TAIL do
		add(self, name, sin(t * 1.3 - i * 0.6) * 0.035 * w, sin(t * 1.55 - i * 0.62) * (0.05 + 0.035 * i) * w, 0)
	end
	-- chân bù lại độ lắc của thân để bàn chân đứng yên
	for _, name in { "LegFL", "LegFR", "LegBL", "LegBR" } do
		add(self, name, 0, 0, -sin(t * 0.7) * 0.025 * w)
	end
end

local function run(self: Dragon, w: number)
	local p = self.phase
	local hop = abs(sin(p))
	move(self, "Hips", Vector3.new(0, (hop * 0.24 - 0.05) * w, 0))
	add(self, "Hips", sin(2 * p + 0.6) * 0.11 * w, sin(p) * 0.09 * w, sin(p) * 0.06 * w)
	add(self, "Chest", -sin(2 * p + 0.2) * 0.12 * w, -sin(p + 0.5) * 0.13 * w, 0)
	add(self, "Neck", (-0.10 - sin(2 * p) * 0.07) * w, sin(p) * 0.04 * w, 0)
	add(self, "Head", (0.13 + sin(2 * p - 0.5) * 0.10) * w, sin(p + 0.5) * 0.05 * w, -sin(p) * 0.06 * w)
	-- chân chéo đi cùng nhau, đá rộng cho ra dáng chạy lon ton
	add(self, "LegFL", sin(p) * 0.72 * w, 0, 0)
	add(self, "LegBR", sin(p - 0.25) * 0.66 * w, 0, 0)
	add(self, "LegFR", -sin(p) * 0.72 * w, 0, 0)
	add(self, "LegBL", -sin(p - 0.25) * 0.66 * w, 0, 0)
	for i, name in TAIL do
		-- sóng rắn chạy dọc đuôi, càng về chóp càng trễ và càng rộng
		add(self, name, (0.05 + sin(2 * p - i * 0.75) * 0.07) * w, sin(p - i * 0.7) * (0.10 + 0.05 * i) * w, 0)
	end
	add(self, "Jaw", (-0.12 - hop * 0.10) * w, 0, 0)
end

local function breathe(self: Dragon, w: number, t: number)
	local s = self.stateTime
	local inhale = smooth(0, 0.18, s) * (1 - smooth(0.22, 0.36, s)) -- lấy hơi: ngả ra sau, ưỡn ngực
	local blow = smooth(0.24, 0.40, s)
	local shake = sin(t * 47) * 0.012 * blow
	move(self, "Hips", Vector3.new(0, -0.07 * blow * w, (0.10 * inhale - 0.05 * blow) * w))
	add(self, "Hips", (0.06 * inhale - 0.03 * blow) * w, 0, 0)
	add(self, "Chest", (0.20 * inhale + 0.10 * blow) * w, 0, 0)
	move(self, "Chest", Vector3.new(0, 0.03 * blow * w, 0))
	add(self, "Neck", (0.28 * inhale - 0.42 * blow + shake) * w, sin(t * 3.1) * 0.04 * blow * w, 0)
	move(self, "Neck", Vector3.new(0, 0, -0.05 * blow * w))
	add(self, "Head", (0.12 * inhale + 0.36 * blow - shake) * w, 0, 0)
	add(self, "Jaw", (-0.10 * inhale - 0.58 * blow + shake * 2) * w, 0, 0)
	-- hai chân trước choãi ra chống
	add(self, "LegFL", (0.20 - 0.10 * inhale) * w, 0, -0.10 * w)
	add(self, "LegFR", (0.20 - 0.10 * inhale) * w, 0, 0.10 * w)
	add(self, "LegBL", -0.16 * w, 0, 0)
	move(self, "LegBL", Vector3.new(0, 0.10 * blow * w, 0))
	move(self, "LegBR", Vector3.new(0, 0.10 * blow * w, 0))
	add(self, "LegBR", -0.16 * w, 0, 0)
	for i, name in TAIL do
		add(self, name, (-0.05 + sin(t * 9 - i) * 0.02) * w, sin(t * 6 - i * 0.6) * 0.05 * w, 0)
	end
	-- bờm bị luồng hơi thổi bạt về sau
	self.lift += 0.35 * blow * w
end

local function happy(self: Dragon, w: number, t: number)
	local p = t * 7.4
	local hop = abs(sin(p))
	move(self, "Hips", Vector3.new(0, (hop * 0.52 - 0.06) * w, 0))
	add(self, "Hips", cos(p) * sin(p) * 0.22 * w, sin(p) * 0.10 * w, sin(p) * 0.09 * w)
	add(self, "Chest", 0.10 * w, 0, 0)
	add(self, "Neck", 0.06 * w, 0, -sin(p) * 0.10 * w)
	add(self, "Head", (0.08 - hop * 0.10) * w, 0, -sin(p) * 0.20 * w)
	add(self, "Jaw", (-0.22 - hop * 0.14) * w, 0, 0)
	add(self, "LegFL", (hop * 0.75 - 0.05) * w, 0, -hop * 0.22 * w)
	add(self, "LegFR", (hop * 0.75 - 0.05) * w, 0, hop * 0.22 * w)
	add(self, "LegBL", -hop * 0.55 * w, 0, -hop * 0.15 * w)
	add(self, "LegBR", -hop * 0.55 * w, 0, hop * 0.15 * w)
	for i, name in TAIL do
		add(self, name, -0.04 * w, sin(t * 13 - i * 0.55) * (0.20 + 0.03 * i) * w, 0)
	end
end

local function sleep(self: Dragon, w: number, t: number)
	local breath = sin(t * 1.25)
	-- nằm úp, cuộn người sang trái, cằm gác xuống, đuôi vòng ra trước mũi
	move(self, "Hips", Vector3.new(0, (-0.34 + breath * 0.012) * w, 0))
	add(self, "Hips", 0, -0.34 * w, 0)
	add(self, "Chest", (-0.24 + breath * 0.02) * w, 0.55 * w, 0)
	add(self, "Neck", -0.92 * w, 0.50 * w, 0.10 * w)
	move(self, "Neck", Vector3.new(0, -0.20 * w, 0))
	add(self, "Head", (0.80 - breath * 0.03) * w, 0.38 * w, 0.20 * w)
	-- co chân lên bụng như mèo nằm ổ bánh mì: bàn chân vẫn nằm sát đất
	for i, name in { "LegFL", "LegFR", "LegBL", "LegBR" } do
		local side = if i % 2 == 1 then -1 else 1
		move(self, name, Vector3.new(side * 0.05, if i <= 2 then 0.50 else 0.36, if i <= 2 then -0.12 else -0.02) * w)
		add(self, name, 0.10 * w, -side * 0.25 * w, 0)
	end
	move(self, "Tail1", Vector3.new(0, 0.11 * w, 0))
	local down = { -0.02, 0.0, 0.42, 0.62, 0.62 }
	local curl = { -0.62, -0.72, -0.78, -0.62, -0.50 }
	local bend = SLEEP_BEND[self.element]
	for i, name in TAIL do
		add(self, name, (down[i] + (if bend then bend[i] else 0)) * w, (curl[i] + breath * 0.01) * w, 0)
	end
	self.lift -= 0.10 * w
end

-- Nở: cuộn trong vỏ -> ngóc đầu -> rũ mình -> ngáp -> phù một hơi nhỏ -> bước khỏi ổ. Dài HATCH_TIME giây, sau đó đứng thở.
local HATCH_TIME = 4.4
local function hatch(self: Dragon, w: number, t: number)
	local s = self.stateTime
	local curl = 1 - smooth(0.35, 1.15, s)
	local shake = smooth(1.15, 1.3, s) * (1 - smooth(1.75, 2.05, s))
	local yawn = smooth(2.05, 2.5, s) * (1 - smooth(2.95, 3.2, s))
	local puffIn = smooth(3.15, 3.3, s) * (1 - smooth(3.36, 3.44, s))
	local puff = smooth(3.36, 3.44, s) * (1 - smooth(3.62, 3.95, s))
	local perch = 1 - smooth(3.95, HATCH_TIME, s) -- còn đứng trên ổ
	local jump = smooth(3.9, 4.12, s) * (1 - smooth(4.12, HATCH_TIME, s))
	local awake = 1 - curl
	-- nảy nhẹ lúc bung người ra, như lò xo được thả
	local pop = smooth(0.35, 0.6, s) * exp(-3.5 * math.max(s - 0.6, 0)) * sin(math.max(s - 0.35, 0) * 13)
	move(self, "Hips", Vector3.new(0, (0.42 * perch - 0.30 * curl + 0.10 * pop + 0.35 * jump) * w, 0))
	add(self, "Hips", 0.05 * jump * w, 0, (sin(s * 29) * 0.16 * shake + pop * 0.05) * w)
	add(self, "Chest", (-0.42 * curl + 0.10 * yawn + 0.16 * puffIn - 0.06 * puff) * w, sin(s * 29 - 0.6) * 0.14 * shake * w, 0)
	add(self, "Neck", (-0.62 * curl + 0.34 * yawn + 0.26 * puffIn - 0.30 * puff + pop * 0.16) * w, (0.34 * curl + sin(s * 29 - 1.1) * 0.20 * shake) * w, 0)
	move(self, "Neck", Vector3.new(0, -0.12 * curl * w, 0.10 * curl * w))
	add(self, "Head", (-0.10 * curl + 0.30 * yawn + 0.10 * puffIn + 0.24 * puff) * w, 0.20 * curl * w, (0.18 * curl + sin(s * 29 - 1.7) * 0.34 * shake + 0.10 * yawn) * w)
	add(self, "Jaw", (-0.62 * yawn - 0.34 * puff) * w, 0, 0)
	for i, name in { "LegFL", "LegFR", "LegBL", "LegBR" } do
		local side = if i % 2 == 1 then -1 else 1
		move(self, name, Vector3.new(side * 0.03 * curl, 0.24 * curl, 0) * w)
		add(self, name, (if i <= 2 then 0.55 * curl + 0.5 * jump else -0.35 * curl - 0.4 * jump) * w, 0, side * -0.06 * yawn * w)
	end
	for i, name in TAIL do
		add(self, name, (0.10 * curl + 0.05 * yawn) * w, (-0.78 * curl + sin(t * 1.6 - i * 0.6) * 0.08 * awake + sin(s * 29 - 2 - i * 0.5) * 0.16 * shake + sin(t * 11 - i * 0.6) * 0.14 * smooth(3.4, 3.8, s)) * w, 0)
	end
	self.lift += (0.35 * puff - 0.25 * curl) * w
	self.squint = math.max(smooth(0.75, 0.95, 1 - smooth(0.7, 1.05, s) + 0.0), yawn, shake * 0.9) * w
	if s > HATCH_TIME then
		idle(self, w, t)
	end
end

--------------------------------------------------------------------- tính tư thế, không đụng tới Instance (kiểm thử được ngoài Roblox)
local function advance(self: Dragon, dt: number)
	self.time += dt
	self.stateTime += dt
	local t = self.time + self.seed
	local tempo = TEMPO[self.element] or 1

	-- thân bám đích bằng lò xo tắt dần tới hạn, hướng xoay theo hàm mũ
	local goal = self.target
	if not self.placed or (goal.Position - self.pos).Magnitude > TELEPORT then
		self.placed = true
		self.pos, self.vel, self.rotation = goal.Position, Vector3.zero, goal.Rotation
		self.goalPos, self.goalVel = goal.Position, Vector3.zero
		local _, yaw = goal:ToOrientation()
		for i = 1, 5 do
			self.tailYaw[i] = yaw
			self.tailPitch[i] = 0
		end
	end
	local omega = 13
	local x = self.pos - goal.Position
	local k = exp(-omega * dt)
	-- ước lượng vận tốc của đích để lúc chạy đều rồng không bị tụt lại phía sau
	if dt > 0 then
		local step = (goal.Position - self.goalPos) / dt
		if step.Magnitude > 60 then
			step = step.Unit * 60
		end
		self.goalVel += (step - self.goalVel) * (1 - exp(-9 * dt))
		self.goalPos = goal.Position
	end
	local lead = self.goalVel * 0.7
	local relative = self.vel - lead
	local temp = (relative + x * omega) * dt
	local oldVel = self.vel
	self.pos = goal.Position + (x + temp) * k
	self.vel = (relative - temp * omega) * k + lead
	self.rotation = self.rotation:Lerp(goal.Rotation, 1 - exp(-11 * dt))
	local flat = Vector3.new(self.vel.X, 0, self.vel.Z)
	self.speed += (flat.Magnitude - self.speed) * (1 - exp(-10 * dt))
	self.phase += dt * clamp(5.5 + self.speed * 0.32, 5.5, 13)

	for _, name in self.order do
		self.rx[name], self.ry[name], self.rz[name] = 0, 0, 0
		self.offset[name] = Vector3.zero
	end
	self.lift, self.squint = 0, 0

	-- hòa trọng số trạng thái rồi chuẩn hóa về tổng 1
	local total = 0
	for _, name in STATES do
		local want = if name == self.state then 1 else 0
		local rate = BLEND[self.state]
		self.weight[name] += (want - self.weight[name]) * (1 - exp(-rate * dt))
		total += self.weight[name]
	end
	local w = self.weight
	for _, name in STATES do
		w[name] /= total
	end
	if w.Idle > 0.002 then
		idle(self, w.Idle, self.time * tempo + self.seed)
	end
	if w.Run > 0.002 then
		run(self, w.Run)
	end
	if w.Breath > 0.002 then
		breathe(self, w.Breath, t)
	end
	if w.Happy > 0.002 then
		happy(self, w.Happy, t)
	end
	if w.Sleep > 0.002 then
		sleep(self, w.Sleep, t)
	end

	if w.Hatch > 0.002 then
		hatch(self, w.Hatch, t)
	end

	-- đuôi: mỗi đốt có hướng riêng, đuổi theo đốt trước nên khi rẽ sẽ vẽ thành đường cong
	local _, yaw = self.rotation:ToOrientation()
	local climb = clamp(self.vel.Y * 0.03, -0.35, 0.35)
	local before, beforePitch = yaw, climb
	local awake = 1 - w.Sleep
	for i, name in TAIL do
		local follow = 1 - exp(-(15 - i * 1.6) * dt)
		self.tailYaw[i] += wrap(before - self.tailYaw[i]) * follow
		self.tailPitch[i] += (beforePitch - self.tailPitch[i]) * follow
		add(self, name, clamp(self.tailPitch[i] - beforePitch, -0.3, 0.3) * awake, clamp(wrap(self.tailYaw[i] - before), -0.5, 0.5) * awake, 0)
		before, beforePitch = self.tailYaw[i], self.tailPitch[i]
	end
	-- nghiêng người khi rẽ, đầu quay vào trong cua trước
	local turn = clamp(wrap(yaw - self.tailYaw[2]) * 1.4, -0.4, 0.4) * awake
	add(self, "Hips", 0, 0, turn * 0.30)
	add(self, "Neck", 0, turn * 0.35, 0)
	add(self, "Head", 0, turn * 0.25, 0)

	-- bờm, tai, râu: con lắc lò xo chịu gia tốc của thân
	local accel = if dt > 0 then self.rotation:VectorToObjectSpace((self.vel - oldVel) / dt) else Vector3.zero
	local pull = Vector3.new(clamp(accel.X * 0.004, -0.4, 0.4), clamp(accel.Y * 0.004, -0.4, 0.4), clamp(accel.Z * 0.004 - self.speed * 0.006, -0.4, 0.4))
	local hopVel = -(self.offset.Hips.Y) * 0.9 * (w.Run + w.Happy)
	local steps = math.max(1, math.ceil(dt / 0.02))
	local h = dt / steps
	for _ = 1, steps do
		local force = (pull + Vector3.new(0, hopVel, 0) - self.mane) * 130 - self.maneVel * 11
		self.maneVel += force * h
		self.mane += self.maneVel * h
	end
	local m = self.mane
	local wave = sin(t * 2.6) * 0.045 + sin(t * 4.3) * 0.02 + sin(t * 15) * 0.05 * clamp(self.speed / 20, 0, 1)
	local up = m.Y + m.Z * 0.6 - self.lift * 0.5 + wave
	add(self, "ManeC", up, m.X * 0.6 + sin(t * 1.9) * 0.05, 0)
	add(self, "ManeL", up * 0.8 + sin(t * 2.6 - 0.7) * 0.03, m.X * 0.5 - self.lift * 0.35 - m.Z * 0.5 + wave * 0.6, m.Y * 0.5)
	add(self, "ManeR", up * 0.8 + sin(t * 2.6 - 1.1) * 0.03, m.X * 0.5 + self.lift * 0.35 + m.Z * 0.5 - wave * 0.6, -m.Y * 0.5)
	local curlL, curlR = sin(t * 2.2) * 0.13, sin(t * 2.2 + 0.9) * 0.13
	add(self, "WhiskerL", 0, m.Z * 0.9 + m.X - self.lift * 0.8 + curlL * 0.6, -m.Y * 1.3 + curlL)
	add(self, "WhiskerR", 0, -m.Z * 0.9 + m.X + self.lift * 0.8 - curlR * 0.6, m.Y * 1.3 - curlR)

	-- chớp mắt ngẫu nhiên, đôi khi chớp kép
	self.blinkIn -= dt
	if self.blinkIn <= 0 then
		self.blink = 0
		self.blinkIn = if rng:NextNumber() < 0.18 then 0.26 else rng:NextNumber(1.8, 5) / tempo
	end
	self.blink += dt
	local blinkShut = smooth(0, 0.055, self.blink) * (1 - smooth(0.095, 0.19, self.blink))
	local shut = math.max(blinkShut * (1 - w.Happy), smooth(0.25, 0.85, w.Sleep), smooth(0.35, 0.75, w.Happy), self.squint)
	self.lid = shut
	local smile = w.Happy > 0.35
	for i = 1, 2 do
		local normal = if i == 1 then LID_NORMAL else Vector3.new(-LID_NORMAL.X, LID_NORMAL.Y, LID_NORMAL.Z)
		local axis = Vector3.new(-normal.Z, 0, normal.X).Unit
		-- mép trên ló ra trước nên mí trông như kéo từ trên xuống; mắt cười thì lật ngược đường mi
		local turnLid = if smile then CFrame.fromAxisAngle(normal, pi) else CFrame.fromAxisAngle(axis, -math.rad(22) * sin(pi * shut))
		self.pose[if i == 1 then "EyelidL" else "EyelidR"] = CFrame.new(normal * (LID_HIDE + 0.012) * shut) * turnLid
	end

	for _, name in self.order do
		if name ~= "EyelidL" and name ~= "EyelidR" then
			self.pose[name] = CFrame.new(self.offset[name]) * CFrame.fromEulerAnglesYXZ(self.rx[name], self.ry[name], self.rz[name])
		end
	end
	self.world = CFrame.new(self.pos) * self.rotation
end

--------------------------------------------------------------------- API
local function newState(element: string, bones: { any }): Dragon
	local self = setmetatable({
		element = element,
		model = nil :: any,
		parts = {},
		skinned = false,
		state = "Idle" :: State,
		stateTime = 0,
		weight = { Idle = 1, Run = 0, Breath = 0, Happy = 0, Sleep = 0, Hatch = 0 },
		target = CFrame.identity,
		pos = Vector3.zero,
		vel = Vector3.zero,
		goalPos = Vector3.zero,
		goalVel = Vector3.zero,
		rotation = CFrame.identity,
		placed = false,
		time = 0,
		phase = rng:NextNumber(0, 6),
		speed = 0,
		rest = {},
		parentOf = {},
		order = {},
		rx = {},
		ry = {},
		rz = {},
		offset = {},
		pose = {},
		tailYaw = { 0, 0, 0, 0, 0 },
		tailPitch = { 0, 0, 0, 0, 0 },
		mane = Vector3.zero,
		maneVel = Vector3.zero,
		lift = 0,
		blinkIn = rng:NextNumber(1, 3),
		blink = 10,
		lid = 0,
		squint = 0,
		seed = rng:NextNumber(0, 40),
		world = CFrame.identity,
	}, Dragon) :: any
	for _, bone in bones do
		self.order[#self.order + 1] = bone.name
		self.rest[bone.name] = Vector3.new(bone.pos[1], bone.pos[2], bone.pos[3])
		if bone.parent > 0 then
			self.parentOf[bone.name] = bones[bone.parent].name
		end
		self.rx[bone.name], self.ry[bone.name], self.rz[bone.name] = 0, 0, 0
		self.offset[bone.name] = Vector3.zero
		self.pose[bone.name] = CFrame.identity
	end
	return self
end

-- CFrame thế giới của một xương trong tư thế hiện tại
local function boneWorld(self: Dragon, name: string): CFrame
	local parent = self.parentOf[name]
	if not parent then
		return self.world * CFrame.new(self.rest[name]) * self.pose[name]
	end
	return boneWorld(self, parent) * CFrame.new(self.rest[name] - self.rest[parent]) * self.pose[name]
end

local DragonAnimator = {}

function DragonAnimator.new(element: Element, parent: Instance, quality: "High" | "Medium" | "Light", look: Look?): Dragon
	local folder = Shared:WaitForChild("MeshData")
	local data = (require :: any)(folder:WaitForChild(if TEMPO[element] then "DragonBaby" .. element else "DragonBabyFire"))
	local self = newState(element, data.bones or {})
	local model = Instance.new("Model")
	model.Name = "Dragon" .. element
	self.model = model
	local kinds = if quality == "Light" then { "mesh" } else { "mesh", "outline" }
	for _, kind in kinds do
		local ok, result = pcall(MeshLoader.create, data, kind, look)
		if ok then
			local part = result :: MeshPart
			part.Name = kind
			local bones: { [string]: Bone } = {}
			for _, item in part:GetDescendants() do
				if item:IsA("Bone") then
					bones[item.Name] = item
				end
			end
			part.Parent = model
			if kind == "mesh" then
				model.PrimaryPart = part
				self.skinned = bones.Head ~= nil and bones.Tail5 ~= nil
			end
			self.parts[#self.parts + 1] = { part = part, bones = bones }
		elseif kind == "mesh" then
			model:Destroy()
			error(`DragonAnimator: không dựng được mesh rồng {element}: {result}`)
		else
			warn(`DragonAnimator: không dựng được viền rồng {element}: {result}`)
		end
	end
	if not self.skinned then
		warn(`DragonAnimator: mesh rồng {element} không có xương, chuyển sang chế độ khối cứng nhún nhảy`)
	end
	model.Parent = parent
	return self
end

function Dragon.SetTarget(self: Dragon, cf: CFrame)
	self.target = cf
end

function Dragon.SetState(self: Dragon, state: State)
	if state ~= self.state and self.weight[state] then
		self.state = state
		self.stateTime = 0
	end
end

function Dragon.GetMouth(self: Dragon): CFrame
	if not self.rest.Head then
		return self.world * CFrame.new(MOUTH)
	end
	return boneWorld(self, "Head") * CFrame.new(MOUTH - self.rest.Head)
end

-- Điểm mốc sống theo tư thế, cùng tên với rồng lớn (xấp xỉ). LookVector = hướng tới trước của thân.
local ANCHOR: { [string]: { any } } = {
	Head = { "Head", 0, 1.95, -1.05 }, HeadTop = { "Head", 0, 2.75, -0.75 }, Muzzle = { "Head", 0, 1.68, -1.78 },
	EyeL = { "Head", -0.36, 2.0, -1.40 }, EyeR = { "Head", 0.36, 2.0, -1.40 }, Neck = { "Neck", 0, 1.30, -0.62 },
	Chest = { "Chest", 0, 0.95, -0.45 }, Back = { "Chest", 0, 1.38, 0.05 }, Hip = { "Hips", 0, 0.85, 0.50 },
	TailMid = { "Tail3", 0, 0, 0, true }, TailTip = { "Tail5", 0, 0, 0, true },
	PawFL = { "LegFL", -0.41, 0.05, -0.55 }, PawFR = { "LegFR", 0.41, 0.05, -0.55 }, PawBL = { "LegBL", -0.47, 0.05, 0.45 }, PawBR = { "LegBR", 0.47, 0.05, 0.45 },
}
function Dragon.GetAnchor(self: Dragon, name: string): CFrame
	local spot = ANCHOR[name]
	if not spot or not self.rest[spot[1]] then
		return self.world * CFrame.new(0, 1, 0)
	end
	local at = if spot[5] then self.rest[spot[1]] else Vector3.new(spot[2], spot[3], spot[4])
	return boneWorld(self, spot[1]) * CFrame.new(at - self.rest[spot[1]])
end

-- Trục thân: u = 0 đầu .. 1 chóp đuôi, kèm bán kính thân tại đó
local SPINE = { { "Head", 0.62 }, { "Neck", 0.36 }, { "Chest", 0.50 }, { "Hips", 0.48 }, { "Tail1", 0.36 }, { "Tail2", 0.28 }, { "Tail3", 0.22 }, { "Tail4", 0.17 }, { "Tail5", 0.12 } }
function Dragon.GetSpine(self: Dragon, u: number): (CFrame, number)
	if not self.rest.Tail5 then
		return self.world * CFrame.new(0, 1, (u - 0.4) * 3), 0.4
	end
	local x = clamp(u, 0, 1) * (#SPINE - 1) + 1
	local i = math.min(math.floor(x), #SPINE - 1)
	local a, b = boneWorld(self, SPINE[i][1] :: any), boneWorld(self, SPINE[i + 1][1] :: any)
	local position = a.Position:Lerp(b.Position, x - i)
	local ahead = a.Position - b.Position
	if ahead.Magnitude < 0.01 then
		return a, SPINE[i][2] :: any
	end
	local up = if math.abs(ahead.Unit.Y) > 0.98 then self.world.LookVector else Vector3.yAxis
	return CFrame.lookAt(position, position + ahead, up), (SPINE[i][2] :: any) + ((SPINE[i + 1][2] :: any) - (SPINE[i][2] :: any)) * (x - i)
end

function Dragon.Update(self: Dragon, dt: number)
	if #self.parts == 0 then
		return
	end
	advance(self, clamp(dt, 0, 0.1))
	if self.skinned then
		for _, item in self.parts do
			item.part:PivotTo(self.world)
			for name, bone in item.bones do
				local pose = self.pose[name]
				if pose then
					bone.Transform = pose
				end
			end
		end
	else
		-- dự phòng: cả khối nhún và nghiêng theo chuyển động của hông
		local rigid = self.world * CFrame.new(self.offset.Hips or Vector3.zero) * CFrame.Angles((self.rx.Hips or 0) + (self.rx.Chest or 0) * 0.5, 0, self.rz.Hips or 0)
		for _, item in self.parts do
			item.part:PivotTo(rigid)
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
DragonAnimator._test = { newState = newState, advance = advance }

return DragonAnimator
