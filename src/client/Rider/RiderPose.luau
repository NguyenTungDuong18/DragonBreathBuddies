--!strict
-- RiderPose: dáng của người chơi khi lên, cưỡi và xuống rồng. Chỉ tính toán, không đụng Instance nên thử được ngoài Roblox.
-- Ba lớp để không bao giờ cứng:
--   1. Dáng mẫu (POSES) và chuỗi dáng theo thời gian (sample): góc khớp dễ đọc, tính bằng độ.
--   2. Lò xo: mỗi khớp đuổi theo dáng mẫu có gia tốc đầu và cuối; thân người ngả theo gia tốc của rồng.
--   3. Điểm chạm (contacts): bàn chân, bàn tay bám đúng vào lưng, bờm rồng bằng IK hai khớp.
-- Trục: trước -Z, trên +Y, phải +X. Góc dương: fwd = đưa ra trước, out = dang ra, open = mở ngang, bend = gập khuỷu/gối.
local RiderPose = {}

export type Limb = "LA" | "RA" | "LL" | "RL"
export type Pose = { number } -- 36 số, xem LAYOUT
export type Contact = {
	limb: Limb,
	at: CFrame, -- thế giới; tay: tâm lòng bàn tay, chân: mặt đế giày (UpVector = pháp tuyến)
	weight: number,
	pole: Vector3?, -- hướng khuỷu/gối chĩa ra, hệ thân người
	flat: number?, -- 0..1: bàn chân, bàn tay ép theo hướng của at
}
export type Goal = {
	frame: CFrame, -- chỗ của HumanoidRootPart nếu người thật sự ở đó
	source: string, -- đổi tên nguồn thì phần chênh được giữ lại rồi tan dần, không giật
	pose: Pose,
	contacts: { Contact }?,
	omega: number?, -- độ nhanh của lò xo khớp (mặc định 16)
	settle: number?, -- giây để tan phần chênh khi đổi nguồn (mặc định 0,3)
	grip: number?, -- độ nhanh của lò xo trọng số điểm chạm (mặc định 20); chạy nhanh thì cần chạm nhanh hơn
	accel: Vector3?, -- gia tốc thế giới, người ngả theo
	soft: number?, -- 0..1 mức ngả theo gia tốc
}
export type Rig = {
	r15: boolean,
	scale: number, -- so với người cao 5 stud
	hipToSole: number,
	rootToSole: number,
	rest: { [string]: CFrame }, -- khớp con so với khớp cha lúc nghỉ (chỉ vị trí)
	-- a, b: dài khúc trên, khúc dưới; tip: từ cổ tay/cổ chân ra đầu; bù xoay vì khớp khuỷu không nằm thẳng dưới khớp vai
	limbs: { [string]: { a: number, b: number, tip: number, upper: CFrame, lower: CFrame, whole: CFrame } },
}

---------------------------------------------------------------- bộ xương
-- Khớp R15 theo tên phần con. R6 dùng chung phép tính rồi quy về vai và háng.
RiderPose.JOINTS = {
	"LowerTorso", "UpperTorso", "Head",
	"LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
	"LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot",
}
RiderPose.PARENT = {
	LowerTorso = "", UpperTorso = "LowerTorso", Head = "UpperTorso",
	LeftUpperArm = "UpperTorso", LeftLowerArm = "LeftUpperArm", LeftHand = "LeftLowerArm",
	RightUpperArm = "UpperTorso", RightLowerArm = "RightUpperArm", RightHand = "RightLowerArm",
	LeftUpperLeg = "LowerTorso", LeftLowerLeg = "LeftUpperLeg", LeftFoot = "LeftLowerLeg",
	RightUpperLeg = "LowerTorso", RightLowerLeg = "RightUpperLeg", RightFoot = "RightLowerLeg",
} :: { [string]: string }
local CHAINS: { [string]: { string } } = {
	LA = { "LeftUpperArm", "LeftLowerArm", "LeftHand" },
	RA = { "RightUpperArm", "RightLowerArm", "RightHand" },
	LL = { "LeftUpperLeg", "LeftLowerLeg", "LeftFoot" },
	RL = { "RightUpperLeg", "RightLowerLeg", "RightFoot" },
}
local LIMBS: { Limb } = { "LA", "RA", "LL", "RL" }

local cos, sin, exp, sqrt, abs, clamp, rad, pi = math.cos, math.sin, math.exp, math.sqrt, math.abs, math.clamp, math.rad, math.pi
local vec = Vector3.new
local ZERO, IDENTITY = Vector3.zero, CFrame.identity

-- Nhân vật R15 khối vuông cao 5 stud, đúng số đo của rig mặc định
function RiderPose.defaultRig(): Rig
	local function at(x: number, y: number, z: number): CFrame
		return CFrame.new(x, y, z)
	end
	return RiderPose.measure({
		LowerTorso = at(0, -1, 0), UpperTorso = at(0, 0.4, 0), Head = at(0, 1.6, 0),
		LeftUpperArm = at(-1, 1.363, 0), RightUpperArm = at(1, 1.363, 0),
		LeftLowerArm = at(-0.5, -0.728, 0), RightLowerArm = at(0.5, -0.728, 0),
		LeftHand = at(0, -0.76, 0), RightHand = at(0, -0.76, 0),
		LeftUpperLeg = at(-0.5, 0, 0), RightUpperLeg = at(0.5, 0, 0),
		LeftLowerLeg = at(0, -0.822, 0), RightLowerLeg = at(0, -0.822, 0),
		LeftFoot = at(0, -0.926, 0), RightFoot = at(0, -0.926, 0),
	}, 0.252, 0.22, true)
end

-- Phép xoay đưa hướng v về đúng -Y
local function toDown(v: Vector3): CFrame
	local d = v.Unit
	local axis = d:Cross(-Vector3.yAxis)
	local s = axis.Magnitude
	return if s < 1e-4 then IDENTITY else CFrame.fromAxisAngle(axis / s, math.atan2(s, -d.Y))
end

-- rest: vị trí khớp con trong hệ khớp cha. tip: từ cổ chân tới đế, palm: từ cổ tay tới lòng bàn tay
function RiderPose.measure(rest: { [string]: CFrame }, tip: number, palm: number, r15: boolean): Rig
	local limbs = {}
	for limb, names in CHAINS do
		local arm = limb == "LA" or limb == "RA"
		local p1, p2 = rest[names[2]].Position, rest[names[3]].Position
		limbs[limb] = {
			a = p1.Magnitude,
			b = p2.Magnitude,
			tip = if arm then palm else tip,
			upper = toDown(p1),
			lower = toDown(p2),
			whole = toDown(p1 + p2),
		}
	end
	local leg = limbs.LL
	local hipToSole = leg.a + leg.b + leg.tip - rest.LeftUpperLeg.Position.Y
	return {
		r15 = r15,
		scale = hipToSole / 2,
		hipToSole = hipToSole,
		rootToSole = hipToSole - rest.LowerTorso.Position.Y,
		rest = rest,
		limbs = limbs,
	}
end

---------------------------------------------------------------- dáng mẫu
-- LAYOUT: 1-3 hông dời (stud), 4-6 xoay hông, 7-9 eo, 10-12 cổ (độ; x dương = ngửa ra sau, y dương = quay trái, z dương = nghiêng trái),
-- rồi tay trái, tay phải, chân trái, chân phải; mỗi chi sáu số: fwd, out, open, twist, bend, tip.
local LIMB_AT = { LA = 12, RA = 18, LL = 24, RL = 30 } :: { [string]: number }
local SIZE = 36
type LimbSpec = { fwd: number?, out: number?, open: number?, twist: number?, bend: number?, tip: number? }
type Spec = { hip: Vector3?, lean: Vector3?, waist: Vector3?, neck: Vector3?, LA: LimbSpec?, RA: LimbSpec?, LL: LimbSpec?, RL: LimbSpec? }

local function pose(spec: Spec): Pose
	local p = table.create(SIZE, 0)
	for i, v in { spec.hip or ZERO, spec.lean or ZERO, spec.waist or ZERO, spec.neck or ZERO } do
		p[i * 3 - 2], p[i * 3 - 1], p[i * 3] = v.X, v.Y, v.Z
	end
	for limb, at in LIMB_AT do
		local s: LimbSpec = (spec :: any)[limb] or {}
		p[at + 1], p[at + 2], p[at + 3] = s.fwd or 0, s.out or 0, s.open or 0
		p[at + 4], p[at + 5], p[at + 6] = s.twist or 0, s.bend or 0, s.tip or 0
	end
	return p
end

RiderPose.POSES = {
	Stand = pose({ LA = { fwd = 4, out = 6, bend = 14 }, RA = { fwd = 4, out = 6, bend = 14 }, LL = { fwd = 2, out = 2, bend = 4, tip = 2 }, RL = { fwd = 2, out = 2, bend = 4, tip = 2 } }),
	-- ===== Thiếu niên: vui, nhanh, gần gũi
	StepL = pose({ hip = vec(0, -0.06, 0), lean = vec(-8, -8, 0), waist = vec(-4, 12, 0), LL = { fwd = 42, bend = 38, tip = 6 }, RL = { fwd = -24, bend = 22, tip = -18 }, LA = { fwd = -34, out = 8, bend = 48 }, RA = { fwd = 46, out = 8, bend = 70 } }),
	StepR = pose({ hip = vec(0, -0.06, 0), lean = vec(-8, 8, 0), waist = vec(-4, -12, 0), RL = { fwd = 42, bend = 38, tip = 6 }, LL = { fwd = -24, bend = 22, tip = -18 }, RA = { fwd = -34, out = 8, bend = 48 }, LA = { fwd = 46, out = 8, bend = 70 } }),
	Pat = pose({ hip = vec(0, -0.10, 0), lean = vec(-8, 0, 3), waist = vec(-8, 14, 0), neck = vec(6, 12, 8), LA = { fwd = 82, out = 6, bend = 20 }, RA = { fwd = 40, out = 14, bend = 40 }, LL = { fwd = 14, out = 6, bend = 20, tip = 4 }, RL = { fwd = -4, out = 6, bend = 12, tip = -4 } }),
	Load = pose({ hip = vec(0, -0.72, 0.06), lean = vec(-28, 0, 0), waist = vec(-14, 0, 0), neck = vec(26, 0, 0), LA = { fwd = 74, out = 8, bend = 30 }, RA = { fwd = 66, out = 10, bend = 36 }, LL = { fwd = 74, out = 10, bend = 96, tip = 24 }, RL = { fwd = 74, out = 10, bend = 96, tip = 24 } }),
	-- chống tay lên lưng, hai chân vung ngang qua
	Vault = pose({ hip = vec(0, 0.1, 0), lean = vec(-34, 0, 30), waist = vec(-10, -14, 14), neck = vec(20, 10, -14), LA = { fwd = 46, out = 6, bend = 8 }, RA = { fwd = 20, out = 82, bend = 22 }, LL = { fwd = 20, out = 44, bend = 26, tip = -26 }, RL = { fwd = 26, out = 66, bend = 16, tip = -28 } }),
	Straddle = pose({ hip = vec(0, 0.05, 0), lean = vec(-4, 0, 0), waist = vec(4, 0, 0), neck = vec(4, 0, 0), LA = { fwd = 30, out = 96, bend = 24 }, RA = { fwd = 30, out = 96, bend = 24 }, LL = { fwd = 52, out = 30, open = 30, bend = 46, tip = -20 }, RL = { fwd = 52, out = 30, open = 30, bend = 46, tip = -20 } }),
	Plop = pose({ hip = vec(0, -0.12, 0.02), lean = vec(-6, 0, 0), waist = vec(-24, 0, 0), neck = vec(18, 0, 0), LA = { fwd = 58, out = 30, bend = 50 }, RA = { fwd = 58, out = 30, bend = 50 }, LL = { fwd = 66, out = 14, open = 34, bend = 74, tip = 8 }, RL = { fwd = 66, out = 14, open = 34, bend = 74, tip = 8 } }),
	-- cưỡi: ngả tới, hai tay nắm bờm
	Ride = pose({ lean = vec(-9, 0, 0), waist = vec(-11, 0, 0), neck = vec(15, 0, 0), LA = { fwd = 62, out = 8, bend = 22 }, RA = { fwd = 62, out = 8, bend = 22 }, LL = { fwd = 58, out = 14, open = 32, bend = 74, tip = 10 }, RL = { fwd = 58, out = 14, open = 32, bend = 74, tip = 10 } }),
	RideFast = pose({ hip = vec(0, 0.18, -0.12), lean = vec(-34, 0, 0), waist = vec(-28, 0, 0), neck = vec(50, 0, 0), LA = { fwd = 84, out = 10, bend = 44 }, RA = { fwd = 84, out = 10, bend = 44 }, LL = { fwd = 60, out = 12, open = 28, bend = 98, tip = 18 }, RL = { fwd = 60, out = 12, open = 28, bend = 98, tip = 18 } }),
	RideRest = pose({ lean = vec(0, 0, 0), waist = vec(-2, 0, 0), neck = vec(2, 0, 0), LA = { fwd = 48, out = 8, bend = 26 }, RA = { fwd = 48, out = 8, bend = 26 }, LL = { fwd = 54, out = 14, open = 32, bend = 66, tip = 6 }, RL = { fwd = 54, out = 14, open = 32, bend = 66, tip = 6 } }),
	-- giơ hai tay reo mừng
	Joy = pose({ hip = vec(0, 0.10, 0), lean = vec(2, 0, 0), waist = vec(10, 0, 0), neck = vec(10, 0, 0), LA = { fwd = 8, out = 152, bend = 16 }, RA = { fwd = 8, out = 152, bend = 16 }, LL = { fwd = 58, out = 14, open = 34, bend = 84, tip = 12 }, RL = { fwd = 58, out = 14, open = 34, bend = 84, tip = 12 } }),
	YouthPoint = pose({ lean = vec(-8, 0, 0), waist = vec(-8, 10, 0), neck = vec(10, -6, 0), LA = { fwd = 60, out = 8, bend = 26 }, RA = { fwd = 88, out = 2, bend = 4, tip = 0 }, LL = { fwd = 58, out = 14, open = 32, bend = 74, tip = 10 }, RL = { fwd = 58, out = 14, open = 32, bend = 74, tip = 10 } }),
	SlideOff = pose({ hip = vec(0, 0, 0), lean = vec(10, 0, 10), waist = vec(-8, 0, 8), neck = vec(6, 0, -8), LA = { fwd = 24, out = 104, bend = 30 }, RA = { fwd = 30, out = 70, bend = 40 }, LL = { fwd = 34, out = 8, bend = 30, tip = -16 }, RL = { fwd = 20, out = 12, bend = 18, tip = -20 } }),
	-- ===== Trưởng thành: hào hùng
	Brace = pose({ hip = vec(0, -0.42, 0), lean = vec(-16, 0, 0), waist = vec(-10, 0, 0), neck = vec(20, 0, 0), LA = { fwd = -30, out = 26, bend = 22 }, RA = { fwd = -30, out = 26, bend = 22 }, LL = { fwd = 52, out = 8, bend = 62, tip = 14 }, RL = { fwd = -6, out = 8, bend = 44, tip = 8 } }),
	RunL = pose({ hip = vec(0, -0.10, 0), lean = vec(-20, -10, 0), waist = vec(-6, 20, 0), neck = vec(18, -8, 0), LL = { fwd = 82, bend = 74, tip = 8 }, RL = { fwd = -34, bend = 30, tip = -32 }, LA = { fwd = -58, out = 12, bend = 84 }, RA = { fwd = 66, out = 10, bend = 96 } }),
	RunR = pose({ hip = vec(0, -0.10, 0), lean = vec(-20, 10, 0), waist = vec(-6, -20, 0), neck = vec(18, 8, 0), RL = { fwd = 82, bend = 74, tip = 8 }, LL = { fwd = -34, bend = 30, tip = -32 }, RA = { fwd = -58, out = 12, bend = 84 }, LA = { fwd = 66, out = 10, bend = 96 } }),
	Crouch = pose({ hip = vec(0, -0.80, 0.05), lean = vec(-34, 0, 0), waist = vec(-18, 0, 0), neck = vec(34, 0, 0), LA = { fwd = -46, out = 24, bend = 16 }, RA = { fwd = -46, out = 24, bend = 16 }, LL = { fwd = 92, out = 10, bend = 112, tip = 22 }, RL = { fwd = 78, out = 10, bend = 108, tip = 26 } }),
	Launch = pose({ hip = vec(0, 0.06, 0), lean = vec(8, 0, 0), waist = vec(14, 0, 0), neck = vec(12, 0, 0), LA = { fwd = 150, out = 24, bend = 12 }, RA = { fwd = 158, out = 20, bend = 10 }, LL = { fwd = -14, out = 5, bend = 12, tip = -38 }, RL = { fwd = 26, out = 5, bend = 54, tip = -30 } }),
	Tuck = pose({ lean = vec(-16, 0, 0), waist = vec(-38, 0, 0), neck = vec(-22, 0, 0), LA = { fwd = 72, out = 14, bend = 74 }, RA = { fwd = 72, out = 14, bend = 74 }, LL = { fwd = 116, out = 10, bend = 122, tip = -14 }, RL = { fwd = 122, out = 10, bend = 126, tip = -14 } }),
	Open = pose({ lean = vec(4, 0, 0), waist = vec(8, 0, 0), neck = vec(-14, 0, 0), LA = { fwd = 30, out = 88, bend = 14 }, RA = { fwd = 60, out = 96, bend = 40 }, LL = { fwd = 46, out = 12, bend = 40, tip = -18 }, RL = { fwd = 10, out = 12, bend = 34, tip = -26 } }),
	-- quỳ một gối, nắm đấm chống xuống
	Land = pose({ hip = vec(0, -1.16, 0.10), lean = vec(-30, 14, 0), waist = vec(-26, 10, 0), neck = vec(4, -10, 0), RA = { fwd = 66, out = 6, bend = 8 }, LA = { fwd = -52, out = 58, bend = 22 }, LL = { fwd = 104, out = 12, open = 14, bend = 112, tip = 12 }, RL = { fwd = 8, out = 8, open = 6, bend = 104, tip = -40 } }),
	LandLook = pose({ hip = vec(0, -1.10, 0.08), lean = vec(-22, 12, 0), waist = vec(-14, 8, 0), neck = vec(38, -10, 0), RA = { fwd = 60, out = 8, bend = 10 }, LA = { fwd = -40, out = 62, bend = 30 }, LL = { fwd = 100, out = 12, open = 14, bend = 108, tip = 12 }, RL = { fwd = 6, out = 8, open = 6, bend = 102, tip = -40 } }),
	-- đứng dậy, dang tay cùng tiếng gầm
	Triumph = pose({ hip = vec(0, -0.04, 0), lean = vec(0, -14, 0), waist = vec(14, 0, 0), neck = vec(2, 10, 0), LA = { fwd = -38, out = 46, bend = 14 }, RA = { fwd = 14, out = 158, bend = 4 }, LL = { fwd = 20, out = 14, bend = 18, tip = 2 }, RL = { fwd = -12, out = 14, bend = 12, tip = -2 } }),
	-- thế đứng lướt sóng: người xoay phải, tay giữ thăng bằng
	Stance = pose({ hip = vec(0, -0.12, 0.02), lean = vec(-4, -30, 0), waist = vec(-4, 12, 0), neck = vec(4, 18, 0), LA = { fwd = 52, out = 34, bend = 40 }, RA = { fwd = -18, out = 62, bend = 26 }, LL = { fwd = 24, out = 12, bend = 26, tip = 6 }, RL = { fwd = -8, out = 16, bend = 24, tip = 2 } }),
	StanceFly = pose({ hip = vec(0, -0.24, -0.04), lean = vec(-14, -34, 0), waist = vec(-8, 14, 0), neck = vec(16, 20, 0), LA = { fwd = 58, out = 30, bend = 34 }, RA = { fwd = -34, out = 70, bend = 18 }, LL = { fwd = 36, out = 12, bend = 42, tip = 8 }, RL = { fwd = 0, out = 18, bend = 40, tip = 6 } }),
	-- bay nhanh: hạ thấp, một tay chống lưng rồng, tay kia vuốt ra sau
	Dash = pose({ hip = vec(0, -0.72, -0.10), lean = vec(-52, -14, 0), waist = vec(-26, 6, 0), neck = vec(62, 8, 0), LA = { fwd = 96, out = 8, bend = 8 }, RA = { fwd = -8, out = 24, bend = 6 }, LL = { fwd = 100, out = 14, bend = 88, tip = 12 }, RL = { fwd = 30, out = 18, bend = 70, tip = 14 } }),
	-- lơ lửng: đứng thẳng khoanh tay
	Proud = pose({ hip = vec(0, -0.06, 0), lean = vec(3, -8, 0), waist = vec(4, 2, 0), neck = vec(0, 6, 0), LA = { fwd = 44, out = 12, open = -34, bend = 96 }, RA = { fwd = 38, out = 12, open = -34, bend = 100 }, LL = { fwd = 8, out = 9, bend = 10, tip = 2 }, RL = { fwd = -4, out = 9, bend = 8, tip = 2 } }),
	-- chỉ tay ra lệnh khi rồng phun hơi
	Command = pose({ hip = vec(0, -0.14, 0), lean = vec(-6, -34, 0), waist = vec(4, -16, 0), neck = vec(4, 46, 0), LA = { fwd = 24, out = 84, bend = 2 }, RA = { fwd = -34, out = 34, bend = 78 }, LL = { fwd = 26, out = 14, bend = 28, tip = 6 }, RL = { fwd = -12, out = 18, bend = 24, tip = 2 } }),
	Fall = pose({ lean = vec(-6, 0, 0), waist = vec(4, 0, 0), neck = vec(10, 0, 0), LA = { fwd = 10, out = 112, bend = 24 }, RA = { fwd = 10, out = 112, bend = 24 }, LL = { fwd = 24, out = 10, bend = 44, tip = -18 }, RL = { fwd = -4, out = 10, bend = 30, tip = -22 } }),
	HeroLand = pose({ hip = vec(0, -1.04, 0.05), lean = vec(-30, 0, 0), waist = vec(-20, 0, 0), neck = vec(36, 0, 0), RA = { fwd = 60, out = 8, bend = 12 }, LA = { fwd = -48, out = 52, bend = 20 }, LL = { fwd = 102, out = 14, bend = 112, tip = 14 }, RL = { fwd = 22, out = 12, bend = 112, tip = -30 } }),
	SoftLand = pose({ hip = vec(0, -0.50, 0), lean = vec(-18, 0, 0), waist = vec(-10, 0, 0), neck = vec(22, 0, 0), LA = { fwd = 30, out = 62, bend = 30 }, RA = { fwd = 30, out = 62, bend = 30 }, LL = { fwd = 58, out = 10, bend = 72, tip = 16 }, RL = { fwd = 58, out = 10, bend = 72, tip = 16 } }),
} :: { [string]: Pose }

function RiderPose.mix(a: Pose, b: Pose, w: number): Pose
	local p = table.create(SIZE, 0)
	for i = 1, SIZE do
		p[i] = a[i] + (b[i] - a[i]) * w
	end
	return p
end

-- Soi gương trái phải, dùng khi leo lên từ phía bên kia
function RiderPose.mirror(p: Pose): Pose
	local q = table.clone(p)
	q[1], q[5], q[6], q[8], q[9], q[11], q[12] = -p[1], -p[5], -p[6], -p[8], -p[9], -p[11], -p[12]
	for i = 1, 6 do
		q[12 + i], q[18 + i], q[24 + i], q[30 + i] = p[18 + i], p[12 + i], p[30 + i], p[24 + i]
	end
	return q
end

function RiderPose.smooth(u: number): number
	u = clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end
function RiderPose.smoother(u: number): number
	u = clamp(u, 0, 1)
	return u * u * u * (u * (u * 6 - 15) + 10)
end

export type Key = { t: number, pose: string }
-- Chuỗi dáng: Hermite đơn điệu qua các mốc (liên tục cả giá trị lẫn vận tốc, không dừng ở từng mốc; mốc là đỉnh thì giữ nguyên,
-- không quá đà). Lò xo ở lớp sau tự thêm độ trễ và quá đà.
function RiderPose.sample(keys: { Key }, t: number): Pose
	local poses = RiderPose.POSES
	local n = #keys
	if t <= keys[1].t then
		return poses[keys[1].pose]
	end
	for i = 2, n do
		local k1 = keys[i]
		if t < k1.t then
			local k0 = keys[i - 1]
			local a, b = poses[k0.pose], poses[k1.pose]
			local h = k1.t - k0.t
			local u = (t - k0.t) / h
			local u2, u3 = u * u, u * u * u
			local h00, h10, h01, h11 = 2 * u3 - 3 * u2 + 1, u3 - 2 * u2 + u, 3 * u2 - 2 * u3, u3 - u2
			local before, after = keys[i - 2], keys[i + 1]
			local pa = if before then poses[before.pose] else nil
			local pb = if after then poses[after.pose] else nil
			local p = table.create(SIZE, 0)
			for j = 1, SIZE do
				local x0, x1 = a[j], b[j]
				local slope = (x1 - x0) / h
				-- tiếp tuyến tại mốc: trung bình hai độ dốc kề nhau; đổi chiều hoặc ở đầu mút thì bằng 0
				local m0, m1 = 0, 0
				if pa then
					local s0 = (x0 - pa[j]) / (k0.t - (before :: Key).t)
					if s0 * slope > 0 then
						m0 = 2 * s0 * slope / (s0 + slope)
					end
				end
				if pb then
					local s1 = (pb[j] - x1) / ((after :: Key).t - k1.t)
					if s1 * slope > 0 then
						m1 = 2 * s1 * slope / (s1 + slope)
					end
				end
				p[j] = h00 * x0 + h10 * h * m0 + h01 * x1 + h11 * h * m1
			end
			return p
		end
	end
	return poses[keys[n].pose]
end

---------------------------------------------------------------- toán xoay và lò xo
-- Vector xoay (trục nhân góc) của một CFrame, góc trong 0..pi
local function rotvec(cf: CFrame): Vector3
	local _, _, _, a, b, c, d, e, f, g, h, i = cf:GetComponents()
	local x, y, z = h - f, c - g, d - b
	local s = sqrt(x * x + y * y + z * z)
	local angle = math.atan2(s, a + e + i - 1)
	if s < 1e-6 then
		if angle < 1 then
			return ZERO
		end
		-- gần đúng nửa vòng: lấy trục từ đường chéo
		if a > e and a > i then
			return vec(pi, 0, 0)
		end
		return if e > i then vec(0, pi, 0) else vec(0, 0, pi)
	end
	local k = angle / s
	return vec(x * k, y * k, z * k)
end
local function fromRotvec(v: Vector3): CFrame
	local angle = v.Magnitude
	return if angle < 1e-7 then IDENTITY else CFrame.fromAxisAngle(v / angle, angle)
end
RiderPose.rotvec, RiderPose.fromRotvec = rotvec, fromRotvec

-- Lò xo giải đúng, ổn định ở mọi FPS: x' = x*a + v*b, v' = x*c + v*d (x tính từ đích)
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
RiderPose.coef = coef

local function limbUpper(p: Pose, limb: string): CFrame
	local at, side = LIMB_AT[limb], if limb == "LA" or limb == "LL" then -1 else 1
	return CFrame.Angles(0, -side * rad(p[at + 3]), 0)
		* CFrame.Angles(0, 0, side * rad(p[at + 2]))
		* CFrame.Angles(rad(p[at + 1]), 0, 0)
		* CFrame.Angles(0, side * rad(p[at + 4]), 0)
end

---------------------------------------------------------------- thân người đang diễn
type Spring = { q: CFrame, v: Vector3 }
export type Body = {
	rig: Rig,
	joints: { [string]: Spring },
	hip: Vector3,
	hipV: Vector3,
	-- khung thân và phần chênh đang tan dần
	frame: CFrame,
	raw: CFrame?,
	source: string,
	gapP: Vector3,
	gapPv: Vector3,
	gapR: Vector3,
	gapRv: Vector3,
	settle: number,
	speed: Vector3, -- vận tốc khung vừa rồi
	spin: Vector3, -- vận tốc góc (rad/giây, hệ thế giới) của khung vừa rồi
	rawV: Vector3, -- vận tốc của khung đích
	rawW: Vector3,
	-- ngả theo gia tốc
	sway: Vector3,
	swayV: Vector3,
	contacts: { [string]: { weight: number, v: number, at: CFrame, pole: Vector3?, flat: number, gap: Vector3, gapV: Vector3 } },
	final: { [string]: CFrame }, -- góc cục bộ của từng khớp sau IK
	shown: { [string]: CFrame }, -- góc đã vẽ ở khung trước
	time: number,
	fresh: boolean,
}

function RiderPose.newBody(rig: Rig): Body
	local joints: { [string]: Spring } = {}
	local final: { [string]: CFrame } = {}
	for _, name in RiderPose.JOINTS do
		joints[name] = { q = IDENTITY, v = ZERO }
		final[name] = IDENTITY
	end
	return {
		rig = rig,
		joints = joints,
		hip = ZERO,
		hipV = ZERO,
		frame = IDENTITY,
		raw = nil,
		source = "",
		gapP = ZERO,
		gapPv = ZERO,
		gapR = ZERO,
		gapRv = ZERO,
		settle = 0.3,
		speed = ZERO,
		spin = ZERO,
		rawV = ZERO,
		rawW = ZERO,
		sway = ZERO,
		swayV = ZERO,
		contacts = {},
		final = final,
		shown = {},
		time = 0,
		fresh = true,
	}
end

-- Bắt đầu từ dáng nhân vật đang có (đọc từ khớp thật) để không có khung hình nào bị nhảy
function RiderPose.seed(body: Body, frame: CFrame, current: { [string]: CFrame }?)
	body.frame, body.raw = frame, nil
	body.gapP, body.gapPv, body.gapR, body.gapRv = ZERO, ZERO, ZERO, ZERO
	body.speed, body.spin, body.rawV, body.rawW = ZERO, ZERO, ZERO, ZERO
	if current then
		for name, q in current do
			local spring = body.joints[name]
			if spring then
				spring.q, spring.v = q.Rotation, ZERO
				if name == "LowerTorso" then
					body.hip, body.hipV = q.Position, ZERO
				end
			end
		end
	end
	body.fresh = false
end

local JUMP = 70 -- khung mục tiêu nhảy nhanh hơn mức này (stud/giây) thì coi là cắt cảnh và nối lại

-- Khung thân = khung đích + phần chênh (gap). Phần chênh là một lò xo tới hạn nên vị trí, hướng LUÔN liên tục;
-- mỗi khung ta lại nhận phần đổi vận tốc của khung đích vào phần chênh, nên cả vận tốc cũng liên tục (C1)
-- dù đích có gấp khúc, đổi pha hay đổi nguồn. Kết quả không phụ thuộc số hình/giây (nghiệm lò xo là nghiệm đúng).
local function stepFrame(body: Body, goal: Goal, dt: number)
	local raw = goal.frame
	local before = body.raw
	local cut = before == nil or goal.source ~= body.source
	if before and not cut and (raw.Position - before.Position).Magnitude / dt > JUMP then
		cut = true -- đích nhảy cóc (dịch chuyển): coi là đổi cảnh
	end
	local omega = 5.2 / (goal.settle or 0.3)
	if cut then
		-- giữ nguyên chỗ và đà đang có; vận tốc của đích mới chưa biết nên coi là 0, khung sau sẽ nhận phần đổi
		local old = body.frame
		body.gapP = old.Position + body.speed * dt - raw.Position
		body.gapPv = body.speed
		body.gapR = rotvec(old.Rotation * raw.Rotation:Inverse())
		body.gapRv = body.spin
		body.rawV, body.rawW = ZERO, ZERO
		body.source = goal.source
	else
		-- đích di chuyển thẳng đều trong khung hình này (vận tốc v): lò xo giải đúng cho đoạn đó, nên không lệch theo số hình/giây.
		-- Vận tốc người nhìn thấy giữ nguyên lúc đầu khung; chỉ phần so với đích đổi theo vận tốc mới của đích.
		local v = (raw.Position - (before :: CFrame).Position) / dt
		local w = rotvec(raw.Rotation * (before :: CFrame).Rotation:Inverse()) / dt
		body.gapPv = body.gapPv - (v - body.rawV)
		body.gapRv = body.gapRv - (w - body.rawW)
		body.rawV, body.rawW = v, w
		local a, b, c, d = coef(omega, 1, dt)
		body.gapP, body.gapPv = body.gapP * a + body.gapPv * b, body.gapP * c + body.gapPv * d
		body.gapR, body.gapRv = body.gapR * a + body.gapRv * b, body.gapR * c + body.gapRv * d
	end
	body.settle = goal.settle or 0.3
	body.raw = raw
	local frame = (fromRotvec(body.gapR) * raw.Rotation) + (raw.Position + body.gapP)
	body.speed = body.rawV + body.gapPv
	body.spin = body.rawW + body.gapRv
	body.frame = frame
end

-- Xoay khúc trên và khúc dưới để đầu chi chạm đích. knee = true thì gập kiểu đầu gối.
-- Trả về hai góc trong hệ khớp cha của khúc trên.
local function solve(shoulder: Vector3, target: Vector3, pole: Vector3, l1: number, l2: number, knee: boolean): (CFrame, CFrame)
	local d = target - shoulder
	local full = l1 + l2
	local dist = clamp(d.Magnitude, abs(l1 - l2) + 0.08, math.huge)
	if dist > full * 0.94 then
		local over = (dist / full - 0.94) * 14 -- gần duỗi hết thì ghìm dần, khớp không bật khóa
		dist = full * (0.94 + 0.056 * over / (1 + over))
	end
	local n = if d.Magnitude > 1e-4 then d.Unit else -Vector3.yAxis
	local side = pole - n * pole:Dot(n)
	if side.Magnitude < 1e-3 then
		side = Vector3.zAxis - n * n.Z
	end
	side = side.Unit
	local ca = clamp((l1 * l1 + dist * dist - l2 * l2) / (2 * l1 * dist), -1, 1)
	local sa = sqrt(1 - ca * ca)
	local u = n * ca + side * sa
	local w = (n * dist - u * l1).Unit
	local x = if knee then n:Cross(side) else side:Cross(n)
	local upper = CFrame.fromMatrix(ZERO, x, -u, x:Cross(-u))
	local lower = CFrame.fromMatrix(ZERO, x, -w, x:Cross(-w))
	return upper, lower
end

local function blendRotation(a: CFrame, b: CFrame, w: number): CFrame
	return if w <= 0 then a elseif w >= 1 then b else a:Lerp(b, w)
end

local LEAN_FORWARD, LEAN_SIDE = 0.0075, 0.010 -- rad cho mỗi stud/giây²

function RiderPose.step(body: Body, goal: Goal, dt: number)
	if dt <= 0 or dt ~= dt then
		return
	end
	dt = math.min(dt, 0.1)
	body.time += dt
	if body.fresh then
		RiderPose.seed(body, goal.frame)
	end
	stepFrame(body, goal, dt)
	local rig, p, joints, final = body.rig, goal.pose, body.joints, body.final
	local omega = goal.omega or 16
	local t = body.time

	-- ngả theo gia tốc: rồng tăng tốc thì người ngả sau, rẽ thì ngả vào trong cua, hơi quá đà rồi về
	do
		local soft = goal.soft or 1
		local pull = body.frame:VectorToObjectSpace(goal.accel or ZERO)
		local want = vec(
			clamp(-pull.Z * LEAN_FORWARD, -0.26, 0.30) * soft,
			0,
			clamp(-pull.X * LEAN_SIDE, -0.34, 0.34) * soft
		)
		local a, b, c, d = coef(8.5, 0.55, dt)
		local x = body.sway - want
		body.sway, body.swayV = want + x * a + body.swayV * b, x * c + body.swayV * d
	end
	local breath = sin(t * 2.1)
	local drift = sin(t * 0.83) * 0.6 + sin(t * 1.37 + 1) * 0.4

	-- dáng mẫu -> đích của từng khớp -> lò xo
	local sway = body.sway
	local want: { [string]: CFrame } = {
		LowerTorso = CFrame.Angles(0, rad(p[5]), 0) * CFrame.Angles(rad(p[4]) + sway.X * 0.35, 0, rad(p[6]) + sway.Z * 0.35),
		UpperTorso = CFrame.Angles(rad(p[7] + breath * 1.2) + sway.X * 0.65, rad(p[8] + drift), rad(p[9]) + sway.Z * 0.65),
		Head = CFrame.Angles(0, rad(p[11] + drift * 1.5), 0) * CFrame.Angles(rad(p[10] - breath * 0.8) - sway.X * 0.7, 0, rad(p[12]) - sway.Z * 0.6),
	}
	for _, limb in LIMBS do
		local at, names = LIMB_AT[limb], CHAINS[limb]
		local arm = limb == "LA" or limb == "RA"
		local loose = if arm then breath * 1.4 else 0
		want[names[1]] = (if arm then CFrame.Angles(-sway.X * 0.4, 0, -sway.Z * 0.5 + rad(loose) * (if limb == "LA" then -1 else 1)) else IDENTITY) * limbUpper(p, limb)
		want[names[2]] = CFrame.Angles(rad(p[at + 5]) * (if arm then 1 else -1), 0, 0)
		want[names[3]] = CFrame.Angles(rad(p[at + 6]), 0, 0)
	end
	do
		-- đầu chi hơi trễ và non hơn gốc chi: chuyển động lan từ thân ra ngoài
		local a1, b1, c1, d1 = coef(omega, 0.86, dt)
		local a2, b2, c2, d2 = coef(omega * 0.92, 0.68, dt)
		for _, name in RiderPose.JOINTS do
			local spring, target = joints[name], want[name]
			local tip = name ~= "LowerTorso" and name ~= "UpperTorso" and name ~= "LeftUpperLeg" and name ~= "RightUpperLeg"
			local x = rotvec(spring.q * target:Inverse())
			local v = spring.v
			if tip then
				spring.q, spring.v = fromRotvec(x * a2 + v * b2) * target, x * c2 + v * d2
			else
				spring.q, spring.v = fromRotvec(x * a1 + v * b1) * target, x * c1 + v * d1
			end
			final[name] = spring.q
		end
		local hipGoal = vec(p[1], p[2], p[3]) * rig.scale
		local x = body.hip - hipGoal
		body.hip, body.hipV = hipGoal + x * a1 + body.hipV * b1, x * c1 + body.hipV * d1
	end
	final.LowerTorso = final.LowerTorso + body.hip

	-- điểm chạm: trọng số cũng đi qua lò xo nên tay bám vào và buông ra đều mềm
	local seen: { [string]: Contact } = {}
	for _, contact in goal.contacts or {} do
		seen[contact.limb] = contact
	end
	local rest = rig.rest
	local a, b, c, d = coef(goal.grip or 20, 1, dt)
	for _, limb in LIMBS do
		local contact, hold = seen[limb], body.contacts[limb]
		if contact and not hold then
			hold = { weight = 0, v = 0, at = contact.at, pole = contact.pole, flat = contact.flat or 0, gap = ZERO, gapV = ZERO }
			body.contacts[limb] = hold
		end
		if not hold then
			continue
		end
		local goalWeight = if contact then contact.weight else 0
		local x = hold.weight - goalWeight
		hold.weight, hold.v = goalWeight + x * a + hold.v * b, x * c + hold.v * d
		hold.gap, hold.gapV = hold.gap * a + hold.gapV * b, hold.gap * c + hold.gapV * d
		if contact then
			-- đổi điểm chạm đột ngột (vỗ cổ -> chống yên): tay lướt sang chứ không nhảy
			local jump = hold.at.Position + body.speed * dt - contact.at.Position
			if jump.Magnitude > 0.12 + 14 * dt then
				hold.gap += jump
			end
			hold.at, hold.pole, hold.flat = contact.at, contact.pole, contact.flat or 0
		else
			-- buông ra: điểm cũ trôi theo người trong lúc trọng số tan
			hold.at += body.speed * dt
			if hold.weight < 0.004 then
				body.contacts[limb] = nil
				continue
			end
		end
		local weight = clamp(hold.weight, 0, 1)
		local names, size = CHAINS[limb], rig.limbs[limb]
		local arm = limb == "LA" or limb == "RA"
		local parent = body.frame * rest.LowerTorso * final.LowerTorso
		if arm then
			parent = parent * rest.UpperTorso * final.UpperTorso
		end
		local at = hold.at + hold.gap
		local target = parent:PointToObjectSpace(if arm then at.Position else at.Position + at.UpVector * size.tip)
		local pole = hold.pole or (if arm then vec(if limb == "LA" then -0.5 else 0.5, -0.5, 1) else vec(if limb == "LL" then -0.25 else 0.25, 0.1, -1))
		local shoulder = rest[names[1]].Position
		do
			-- trộn ở điểm đích thay vì trộn góc: cánh tay đi đường ngắn, không quật vòng qua lưng
			local fk = CFrame.new(shoulder) * final[names[1]] * rest[names[2]]
			local joint = fk.Position
			local hand = (fk * final[names[2]] * rest[names[3]] * CFrame.new(0, if arm then -size.tip else 0, 0)).Position
			target = hand:Lerp(target, weight)
			local line = hand - shoulder
			local bow = joint - shoulder
			if line.Magnitude > 0.05 then
				bow -= line.Unit * bow:Dot(line.Unit)
			end
			if bow.Magnitude > 0.05 then
				pole = (bow.Unit :: Vector3):Lerp(pole.Unit, weight)
			end
		end
		local upper, lower = solve(shoulder, target, pole, size.a, size.b + (if arm then size.tip else 0), not arm)
		upper, lower = upper * size.upper, lower * size.lower
		local take = RiderPose.smooth(weight * 3)
		final[names[1]] = blendRotation(final[names[1]], upper, take)
		final[names[2]] = blendRotation(final[names[2]], upper:ToObjectSpace(lower), take)
		if hold.flat > 0 then
			local shin = parent.Rotation * final[names[1]] * final[names[2]]
			local level = shin:ToObjectSpace(at.Rotation)
			-- cổ chân, cổ tay chỉ gập trong giới hạn người thật
			local turn = rotvec(level)
			local most = if arm then 0.9 else 0.85
			if turn.Magnitude > most then
				turn = turn.Unit * (most + (turn.Magnitude - most) * 0.15)
			end
			final[names[3]] = blendRotation(final[names[3]], fromRotvec(turn), weight * hold.flat)
		end
	end

	-- chốt an toàn cuối: không khớp nào quay nhanh hơn người thật, dù mọi thứ ở trên có lỡ nhảy
	local most = 30 * dt
	local shown = body.shown
	for name, q in final do
		local old = shown[name]
		if old then
			local turn = rotvec(old:ToObjectSpace(q.Rotation))
			if turn.Magnitude > most then
				q = (old * fromRotvec(turn.Unit * most)) + q.Position
				final[name] = q
			end
		end
		shown[name] = q.Rotation
	end
end

-- Vị trí khớp trong thế giới (gốc của từng khúc). Dùng cho kiểm thử, dựng ảnh và gắn dây cương.
function RiderPose.jointWorld(body: Body): { [string]: CFrame }
	local world: { [string]: CFrame } = { [""] = body.frame }
	for _, name in RiderPose.JOINTS do
		world[name] = world[RiderPose.PARENT[name]] * body.rig.rest[name] * body.final[name]
	end
	return world
end

function RiderPose.palm(body: Body, limb: "LA" | "RA"): CFrame
	local rest, final = body.rig.rest, body.final
	local cf = body.frame
	for _, name in { "LowerTorso", "UpperTorso", CHAINS[limb][1], CHAINS[limb][2], CHAINS[limb][3] } do
		cf = cf * rest[name] * final[name]
	end
	return cf * CFrame.new(0, -body.rig.limbs[limb].tip, 0)
end

-- R6: mỗi chi là một khối thẳng, nên hướng khối về chỗ mà bàn tay, bàn chân R15 đang ở
function RiderPose.r6(body: Body, limb: Limb): CFrame
	local rest, final, names = body.rig.rest, body.final, CHAINS[limb]
	local upper = final[names[1]]
	local tip = upper * rest[names[2]] * final[names[2]] * rest[names[3]]
	local down = tip.Position
	local x = upper.RightVector
	if down.Magnitude < 1e-3 then
		return upper
	end
	local y = -down.Unit
	local z = x:Cross(y)
	if z.Magnitude < 1e-3 then
		return upper
	end
	z = z.Unit
	return CFrame.fromMatrix(ZERO, y:Cross(z), y, z) * body.rig.limbs[limb].whole
end

return RiderPose
