--!strict
-- Mộc Tinh (boss, thân cao 43 stud, sừng tới 53), Gốc Tre Ma và Rễ Trói. Cùng giao diện MobAnimator:
--   new(kind, parent, quality) -> Mob; SetPose, SetState, SetSpeed, Act, Hurt, Flash, GetAnchor, Update, Destroy
-- Thêm cho boss: SetHpRatio(0..1) (dưới 0,5 giận hơn), SetShield(bool), SetFrozen qua SetState("Frozen"), onStep, onImpact.
--  * mob.onStep(position, strength 0..1, legIndex): chân rễ vừa đặt xuống đất (gắn rung camera, tiếng, bụi)
--  * mob.onImpact(position, strength 0..1, kind): tay đập đất, tiếng gầm... đúng lúc trúng đòn
-- Hệ trục mesh = hệ trục model: trước -Z, trên +Y, trái của boss là -X, gốc (0,0,0) nằm dưới chân.
-- Ý chính:
--  * KINDS.scale phóng to cả con: mọi số trong tư thế, tay, chân tính ở cỡ gốc (dữ liệu mesh), chỉ nhân `S` khi ra thế giới (toWorld, sink, bước chân).
--  * Mọi xương xoay quanh đầu xương, trục song song nhau lúc nghỉ, nên tư thế = một CFrame xoay cho mỗi xương.
--  * Tay và chân giải bằng IK hai đoạn (aim từng xương), chân bám đất theo nhịp đi hai nhóm ba chân, không trượt.
--  * Đòn đánh là đường cong theo thời gian: gồng đến đúng `seconds` thì tay ở giữa vòng quét, rồi quất tiếp và thu về.
--  * Tóc, râu, ngón: lò xo tắt dần, bị đẩy bởi gia tốc thân và bước chân. Dưới nửa máu: hai cành gãy gục (SnapL, SnapR), mạch tím hiện trong khe nứt.
--  * Lớp lưới (art/boss/build_boss.py): mesh, limbs, crown = thân (ảnh màu ở World/Skins, chưa có mã thì màu đỉnh); dark = dây gai ác mộng; eyes, cracks = Neon; bloom = hoa.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("DBB")
local MeshLoader = require(Shared:WaitForChild("MeshLoader") :: any) :: any
local Veil = require(script.Parent.Veil)
local BossMesh = require(script.Parent.BossMesh)

local sin, cos, exp, abs, sqrt, atan2, acos, clamp, max, min, pi, floor = math.sin, math.cos, math.exp, math.abs, math.sqrt, math.atan2, math.acos, math.clamp, math.max, math.min, math.pi, math.floor
local V3, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local ZERO, UP = Vector3.zero, Vector3.yAxis

local KINDS: { [string]: { data: string, height: number, radius: number, scale: number } } = {
	MocTinh = { data = "BossMocTinh", height = 33, radius = 9, scale = 1.3 },
	GocTreMa = { data = "BossStump", height = 9.6, radius = 3.6, scale = 1 },
	ReTroi = { data = "BossRoot", height = 14.4, radius = 1.8, scale = 1 },
}
local ACT_TAIL: { [string]: number } = { Sweep = 0.75, Roots = 0.9, Slam = 1.2 } -- thời gian thu tay sau cú trúng
local ACT_TIME: { [string]: number } = { Sweep = 0.9, Roots = 1.1, Slam = 1.0, Roar = 1.6, Rage = 2.4, Dazed = 6, Appear = 4, Defeat = 5, Ring = 0.7 }
local QUICK: { [string]: { [string]: number } } = { GocTreMa = { Appear = 1, Defeat = 1.2 }, ReTroi = { Appear = 0.25, Defeat = 0.8 } }
local HIT_ACT: { [string]: boolean } = { Sweep = true, Roots = true, Slam = true }
local NEON_DIM = 0.6 -- Neon nhân 0,6 để không cháy trắng
local SOLID: { [string]: boolean } = { mesh = true, limbs = true, crown = true } -- lớp gỗ: che camera thì trong bớt; lớp khác thì dời đi
local LAYERS = { "mesh", "limbs", "crown", "dark", "eyes", "cracks", "bloom" }
local NEON: { [string]: boolean } = { eyes = true, cracks = true }
-- Lớp hiện rồi tắt: độ trong không bao giờ chạm 0 hay 1 (chạm là Roblox dựng lại cụm mesh), tắt hẳn thì dời ra sau camera
local FADED: { [string]: number } = { cracks = 0.98, bloom = 0.98 }
local HIDE = 80 -- sau lưng camera bao xa
local RISE = 42 -- chìm sâu bao nhiêu thì khuất cả sừng
local FLASH_GAP = 0.34 -- chớp trắng tối đa 3 lần mỗi giây

---------------------------------------------------------------------- toán
local function smooth(x: number): number
	x = clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
local function seg(t: number, a: number, b: number): number
	return clamp((t - a) / (b - a), 0, 1)
end
local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end
local function outq(x: number): number
	x = clamp(x, 0, 1)
	return 1 - (1 - x) ^ 3
end
-- Hệ số nghiệm chính xác của lò xo sau dt: x' = g + (x-g)*a + v*b, v' = (x-g)*c + v*d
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
type Spring = { x: number, v: number }
local function spring(s: Spring, goal: number, a: number, b: number, c: number, d: number)
	local dx = s.x - goal
	s.x, s.v = goal + dx * a + s.v * b, dx * c + s.v * d
end
local function rotOf(cf: CFrame): CFrame
	return cf - cf.Position
end
-- Xoay nhỏ nhất đưa hướng a về hướng b (a, b đã chuẩn hóa)
local function swing(a: Vector3, b: Vector3): CFrame
	local d = a:Dot(b)
	if d > 0.99999 then
		return CFrame.identity
	end
	if d < -0.99999 then
		local p = if abs(a.X) < 0.9 then V3(1, 0, 0):Cross(a) else V3(0, 1, 0):Cross(a)
		return CFrame.fromAxisAngle(p.Unit, pi)
	end
	local c, w = a:Cross(b), sqrt((1 + d) / 2) -- quaternion nửa góc
	local k = 0.5 / w
	return CF(0, 0, 0, c.X * k, c.Y * k, c.Z * k, w)
end
-- Hai đoạn l1, l2 từ S tới W; trả về khuỷu/gối và đích thực sự với được. pole: hướng khuỷu gập ra.
local function ik2(S: Vector3, W: Vector3, l1: number, l2: number, pole: Vector3): (Vector3, Vector3)
	local d = W - S
	local len = d.Magnitude
	local dir = if len > 1e-4 then d / len else V3(0, -1, 0)
	local D = clamp(len, abs(l1 - l2) + 0.05, l1 + l2 - 0.05)
	local a = (l1 * l1 - l2 * l2 + D * D) / (2 * D)
	local h = sqrt(max(l1 * l1 - a * a, 0))
	local p = pole - dir * pole:Dot(dir)
	p = if p.Magnitude < 1e-4 then dir:Cross(UP) else p.Unit
	return S + dir * a + p * h, S + dir * D
end
local function dirPolar(th: number): Vector3 -- th dương = quay sang trái của boss (-X); 0 = thẳng phía trước (-Z)
	return V3(-sin(th), 0, -cos(th))
end

---------------------------------------------------------------------- trạng thái chung
type Gait = {
	init: boolean,
	planted: { Vector3 },
	plantYaw: { number },
	from: { Vector3 },
	to: { Vector3 },
	pos: { Vector3 },
	group: number?, -- nhóm đang bước (0/1)
	t: number,
	dur: number,
	last: number,
	phase: number,
	stretch: number,
}
export type Mob = {
	kind: string,
	model: Model,
	height: number,
	radius: number,
	reach: number,
	onStep: ((position: Vector3, strength: number, leg: number) -> ())?,
	onImpact: ((position: Vector3, strength: number, kind: string) -> ())?,
	[any]: any,
}
local Mob: any = {}
Mob.__index = Mob

local RIGS: { [string]: { init: (any) -> (), step: (any, number) -> (), anchors: (any, string) -> CFrame? } } = {}

-- CFrame của xương i trong hệ model. Chỉ tính khi cần: Roblox tự nối xương từ bone.Transform.
local function worldOf(self: any, i: number): CFrame
	local p = self.parent[i]
	local here = self.offsetCF[i] * self.pose[i]
	return if p > 0 then worldOf(self, p) * here else here
end

-- Chỗ trong hệ model cỡ gốc -> thế giới
local function toWorld(self: any, cf: CFrame): CFrame
	return self.worldCF * (cf + cf.Position * (self.S - 1))
end

local function newState(kind: string, bones: { any }): any
	local n = #bones
	local self: any = {
		kind = kind, count = n, names = {}, index = {}, parent = {}, rest = {}, offset = {}, offsetCF = {}, pose = {}, dirRest = {},
		cf = CFrame.identity, worldCF = CFrame.identity, time = 0, state = "Idle", speed = 0, vel = ZERO, prevPos = nil, hpRatio = 1,
		anger = { x = 0, v = 0 }, shield = false, shieldA = { x = 0, v = 0 }, act = nil, actT = 0, flashAt = -9, frozen = false, stagger = 0,
		hurt = { x = { x = 0, v = 0 }, z = { x = 0, v = 0 }, d = { x = 0, v = 0 } }, dip = { x = 0, v = 0 }, darkA = 0, bloomA = 0, coreA = 0, appeared = false,
		seed = 0, owed = 0, sweepSide = 1, impacted = false, parts = {}, extra = {}, ch = {},
	}
	local cfg = KINDS[kind]
	local S = cfg.scale
	self.S, self.height, self.radius, self.reach, self.out = S, cfg.height * S, cfg.radius * S, 0, {} -- out: tư thế đã nhân S của xương có dời chỗ
	for i, b in bones do
		self.names[i], self.index[b.name], self.parent[i] = b.name, i, b.parent
		self.rest[i] = V3(b.pos[1], b.pos[2], b.pos[3])
		self.offset[i] = self.rest[i] - (if b.parent > 0 then V3(bones[b.parent].pos[1], bones[b.parent].pos[2], bones[b.parent].pos[3]) else ZERO)
		self.offsetCF[i] = CF(self.offset[i])
		self.pose[i] = CFrame.identity
	end
	for i = 1, n do -- hướng xương tới xương con đầu tiên lúc nghỉ (dùng cho aim)
		self.dirRest[i] = V3(0, 1, 0)
		for j = i + 1, n do
			if self.parent[j] == i then
				self.dirRest[i] = (self.rest[j] - self.rest[i]).Unit
				break
			end
		end
	end
	setmetatable(self, Mob)
	RIGS[kind].init(self)
	return self
end

-- aim: xoay xương i (cha đã xoay parentRot) sao cho hướng tới con của nó thành `want`; trả về xoay thế giới của i
local function aim(self: any, i: number, parentRot: CFrame, want: Vector3): CFrame
	local q = swing(self.dirRest[i], parentRot:VectorToObjectSpace(want))
	self.pose[i] = q
	return parentRot * q
end

---------------------------------------------------------------------- Mộc Tinh
local moc = {}
RIGS.MocTinh = moc
local LEGS = { "FL", "FR", "ML", "MR", "BL", "BR" }
local GROUP = { 0, 1, 1, 0, 0, 1 } -- FL MR BL / FR ML BR đi cùng nhau (ba chân chạm đất mỗi lúc)
local TIP = V3(0, -5.6, -5.9) -- chóp ngón giữa so với đầu xương ngón, lúc nghỉ
local MANE = { "ManeC1", "ManeC2", "ManeL1", "ManeL2", "ManeR1", "ManeR2", "ManeB1", "ManeB2", "Beard1", "Beard2", "BeardL", "BeardR" }
-- hệ số đẩy theo gia tốc, độ trễ riêng (omega) cho từng xương tóc râu
local MANE_GAIN: { [string]: { number } } = {
	ManeC1 = { 0.8, 0.8, 9 }, ManeC2 = { 1.6, 1.6, 7 }, ManeL1 = { 0.8, 0.8, 9 }, ManeL2 = { 1.6, 1.6, 7 }, ManeR1 = { 0.8, 0.8, 9 }, ManeR2 = { 1.6, 1.6, 7 },
	ManeB1 = { 0.8, 0.8, 9 }, ManeB2 = { 1.6, 1.6, 7 }, Beard1 = { 0.9, 0.9, 8 }, Beard2 = { 1.7, 1.7, 6.5 }, BeardL = { 1.2, 1.2, 7 }, BeardR = { 1.2, 1.2, 7 },
}

function moc.init(self: any)
	local R, I = self.rest, self.index
	local zc = R[I.Root].Z
	self.zc = zc
	self.armData = {}
	for _, side in { "L", "R" } do
		local A, B, C = I["Arm" .. side .. "1"], I["Arm" .. side .. "2"], I["Arm" .. side .. "3"]
		local F = { I["Finger" .. side .. "1"], I["Finger" .. side .. "2"], I["Finger" .. side .. "3"] }
		local w = R[C]
		local fa0, fd0 = (R[C] - R[B]).Unit, (R[F[2]] - R[C]).Unit
		local a = {
			A = A, B = B, C = C, F = F, l1 = (R[B] - R[A]).Magnitude, l2 = (R[C] - R[B]).Magnitude, sx = if R[A].X < 0 then -1 else 1,
			th0 = atan2(-w.X, -(w.Z - zc)), r0 = sqrt(w.X * w.X + (w.Z - zc) ^ 2), y0 = w.Y,
			axis0 = fa0:Cross(fd0).Unit, ang0 = acos(clamp(fa0:Dot(fd0), -1, 1)), fd0 = fd0,
		}
		self.armData[side] = a
	end
	local L = self.armData.L
	self.reach = (L.l1 + L.l2 + 7) * self.S
	self.legData = {}
	for k, name in LEGS do
		local h, kn, an = I["Leg" .. name:sub(1, 1) .. (name:sub(2, 2)) .. "1"], I["Leg" .. name .. "2"], I["Leg" .. name .. "3"]
		local out = V3(R[h].X, 0, R[h].Z - zc).Unit
		self.legData[k] = { h = h, k = kn, a = an, l1 = (R[kn] - R[h]).Magnitude, l2 = (R[an] - R[kn]).Magnitude, home = V3(R[an].X, 0, R[an].Z) * self.S, out = out, pole = (out * 0.45 + UP).Unit, group = GROUP[k] }
	end
	self.ankleH = R[self.legData[1].a].Y * self.S
	self.gait = { init = false, planted = {}, plantYaw = {}, from = {}, to = {}, pos = {}, group = nil, t = 0, dur = 0.4, last = 0, phase = 0, stretch = 0 } :: Gait
	self.sec = {}
	for _, name in MANE do
		self.sec[name] = { p = { x = 0, v = 0 }, r = { x = 0, v = 0 } }
	end
	self.headPrev, self.headVel = nil, ZERO
	self.acc = ZERO
	self.snap = { L = { x = 0, v = 0 }, R = { x = 0, v = 0 } }
	self.core = ZERO
end

-- Giá trị nền (chưa có đòn): đứng thở, đi, giận
local function baseChannels(self: any, dt: number)
	local t, anger = self.time, self.anger.x
	local ch: any = {}
	local rate = 1 + anger * 0.5
	local breath = sin(t * 1.25 * rate)
	local walk = clamp(self.speedS / 6, 0, 1)
	ch.dy, ch.pitch, ch.roll, ch.yaw = breath * 0.12, anger * 0.05, sin(self.gait.phase + 0.6) * 0.035 * walk, 0
	ch.tp, ch.ty, ch.tr = breath * 0.012 + anger * 0.05, sin(t * 0.55) * 0.02 + sin(self.gait.phase) * 0.07 * walk, sin(t * 0.7) * 0.012
	ch.hp, ch.hy, ch.hr = 0.1 + sin(t * 0.8) * 0.015 + anger * 0.04, sin(t * 0.37) * 0.06, sin(t * 0.5 + 1) * 0.01
	ch.jaw = 0.02 + breath * 0.01 + anger * 0.03
	ch.brow = 0.35 + anger * 0.6 -- 1 = giận, âm = hiền
	ch.lid = 0.0
	ch.door = 0.18
	ch.spread, ch.raise = anger * 0.25, 0
	ch.glow, ch.eye = 0.35 + anger * 0.2, 0.6 + anger * 0.3
	ch.shake, ch.sink, ch.dz = 0, 0, 0 -- dz âm: chồm người về trước
	ch.dark, ch.bloom, ch.core = 1, 0, 1
	ch.arm = {}
	for _, side in { "L", "R" } do
		local a = self.armData[side]
		local ph = if side == "L" then 0 else 1.9
		ch.arm[side] = {
			th = a.th0 + sin(t * 0.9 * rate + ph) * 0.05 + (if walk > 0 then sin(self.gait.phase + ph * 1.6) * 0.12 * walk else 0),
			r = a.r0 + sin(t * 0.7 + ph) * 0.3, y = a.y0 + sin(t * 1.1 * rate + ph) * 0.25 + (breath * 0.15), hs = 1, curl = 0.25 + sin(t * 0.6 + ph) * 0.1,
		}
	end
	if self.shield then -- đang miễn nhiễm: tán dựng lên, tay giơ khỏi người
		ch.spread, ch.raise, ch.glow, ch.eye, ch.tp = 0.9, 0.4, 0.7, 1, -0.1
		for _, side in { "L", "R" } do
			local a, s = self.armData[side], ch.arm[side]
			s.th, s.r, s.y, s.hs = -1.35 * a.sx, 13, 26, 0.3
		end
	end
	if self.stagger > 0 then
		local k = smooth(self.stagger / 0.5)
		ch.tp, ch.hp, ch.dy = ch.tp - 0.16 * k, ch.hp - 0.22 * k, ch.dy - 0.5 * k
		ch.jaw += 0.3 * k
		for _, side in { "L", "R" } do
			local s = ch.arm[side]
			s.th, s.y = s.th * (1 + 0.5 * k), s.y + 4 * k
		end
	end
	return ch
end

-- Đường cong của từng đòn. Trả về bảng giá trị ghi đè (chỉ các kênh nó điều khiển).
local function armCurve(self: any, side: string, t: number, T: number, windTh: number, windR: number, windY: number, hitTh: number, hitR: number, hitY: number, endTh: number, f: number): any
	-- gồng tới T-0.22, quất qua T, thu về; hitTh là góc ở lúc trúng, windTh là góc lúc gồng cao nhất
	local a = self.armData[side]
	local tw, te = T - 0.22, T + 0.2
	local out: any = {}
	if t < tw then
		local u = smooth(t / tw)
		out.th, out.r, out.y, out.hs, out.curl = lerp(a.th0, windTh * f, u), lerp(a.r0, windR, u), lerp(a.y0, windY, u), lerp(1, 0.6, u), lerp(0.25, 1.1, u)
	elseif t < te then
		local u = (t - tw) / (te - tw)
		local s = smooth(u)
		local uHit = (T - tw) / (te - tw)
		local sHit = smooth(uHit)
		-- th đi từ windTh tới endTh sao cho đúng lúc u = uHit thì bằng hitTh
		local th0, th1 = windTh * f, endTh * f
		local scale = (hitTh * f - th0) / sHit
		out.th = th0 + (if th1 == th0 then 0 else scale * s)
		out.r = lerp(windR, hitR, smooth(min(1, u * 1.6)))
		out.y = lerp(windY, hitY, smooth(min(1, u * 1.5)))
		local open = smooth(u * 2.2) -- bàn tay duỗi ra theo cú quất
		out.hs, out.curl = lerp(0.6, 0.05, open), lerp(1.1, 0.05, open)
	else
		local u = smooth((t - te) / 0.55)
		local thEnd = (windTh * f) + ((hitTh * f - windTh * f) / smooth((T - tw) / (te - tw))) * 1
		out.th, out.r, out.y, out.hs, out.curl = lerp(thEnd, a.th0, u), lerp(hitR, a.r0, u), lerp(hitY, a.y0, u), lerp(0.05, 1, u), lerp(0.05, 0.25, u)
	end
	return out
end

local function emitImpact(self: any, pos: Vector3, strength: number, kind: string)
	local f = self.onImpact :: ((Vector3, number, string) -> ())?
	if f then
		f(pos, strength, kind)
	end
	self:Dust(pos, strength)
	self:Shed(self:GetAnchor("Head").Position, strength * 0.4)
end

local ACTS: { [string]: (any, number, number) -> any } = {}

function ACTS.Sweep(self: any, t: number, T: number): any
	local side = if self.act.side == 1 then "R" else "L"
	local f = if side == "R" then 1 else -1 -- tay phải quét từ bên phải sang trái, tay trái ngược lại
	local a = armCurve(self, side, t, T, -1.55, 13, 27, -0.2, 18.8, 7.6, 1.75, f)
	local tw, te = T - 0.22, T + 0.2
	local wind, swingU, recover = smooth(t / tw), smooth((t - tw) / (te - tw)), smooth((t - te) / 0.55)
	local twist = if t < tw then lerp(0, -0.5, wind) elseif t < te then lerp(-0.5, 0.5, smooth((t - tw) / (T + 0.05 - tw))) else lerp(0.5, 0, recover)
	local r: any = { arm = { [side] = a }, ty = twist * f, dz = 1.2 * wind * (1 - swingU) - 3.2 * smooth((t - tw) / 0.2) * (1 - recover), tp = 0.05 + 0.16 * smooth(1 - abs(t - T) / 0.3), dy = -0.5 * wind * (1 - swingU) - 0.3 * smooth(1 - abs(t - T) / 0.25), hy = twist * f * 0.5, jaw = 0.35 * swingU * (1 - recover), brow = 1, shake = 0.6 * smooth(1 - abs(t - T - 0.12) / 0.3), glow = 0.6, eye = 0.9 }
	local other = if side == "R" then "L" else "R"
	local o = self.armData[other]
	r.arm[other] = { th = o.th0 * (1 + 0.35 * wind), r = o.r0 + 1.5 * wind, y = o.y0 + 2.5 * wind, hs = 1, curl = 0.5 }
	return r
end

function ACTS.Roots(self: any, t: number, T: number): any
	local tw, te = T - 0.16, T + 0.12
	local hit = smooth(1 - abs(t - T) / 0.28)
	local a: any = {}
	if t < tw then
		local u = smooth(t / tw)
		a.th, a.r, a.y, a.hs, a.curl = lerp(self.armData.R.th0, -1.25, u), lerp(self.armData.R.r0, 9, u), lerp(self.armData.R.y0, 32, u), lerp(1, 0.5, u), lerp(0.25, 1.2, u)
	elseif t < te + 0.35 then
		local u = clamp((t - tw) / (T - tw), 0, 1)
		a.th, a.r, a.y, a.hs, a.curl = lerp(-1.25, -0.15, u), lerp(9, 16.5, smooth(u)), lerp(32, 1.2, u * u), 0.35, 0.2
	else
		local u = smooth((t - te - 0.35) / 0.55)
		a.th, a.r, a.y, a.hs, a.curl = lerp(-0.15, self.armData.R.th0, u), lerp(16.5, self.armData.R.r0, u), lerp(1.2, self.armData.R.y0, u), lerp(0.35, 1, u), 0.25
	end
	local wind = smooth(t / tw) * (1 - smooth((t - T) / 0.6))
	local L = self.armData.L
	return {
		arm = { R = a, L = { th = L.th0 * (1 + 0.8 * wind), r = L.r0 + 3 * wind, y = L.y0 - 1 * wind, hs = 0.8, curl = 0.4 } },
		tp = 0.4 * smooth((t - tw + 0.1) / 0.2) * (1 - smooth((t - T - 0.3) / 0.6)) - 0.12 * wind * (1 - smooth((t - tw) / 0.15)), dy = -1.5 * hit - 0.4 * wind, hp = 0.1 * hit, jaw = 0.4 * hit, brow = 1, shake = hit * 0.8, glow = 0.6, eye = 1,
	}
end

function ACTS.Slam(self: any, t: number, T: number): any
	local tw = T - 0.2
	local hit = smooth(1 - abs(t - T) / 0.3)
	local r: any = { arm = {} }
	for _, side in { "L", "R" } do
		local a, f, o: any, _, _ = self.armData[side], if side == "L" then -1 else 1, {}, 0, 0
		if t < tw then
			local u = smooth(t / tw)
			o.th, o.r, o.y, o.hs, o.curl = lerp(a.th0, -1.25 * f, u), lerp(a.r0, 8, u), lerp(a.y0, 33, u), lerp(1, 0.5, u), lerp(0.25, 1.2, u)
		elseif t < T + 0.4 then
			local u = clamp((t - tw) / (T - tw), 0, 1)
			o.th, o.r, o.y, o.hs, o.curl = lerp(-1.25 * f, -0.5 * f, u), lerp(8, 14.5, smooth(u)), lerp(33, 1.0, u * u), 0.3, 0.1
		else
			local u = smooth((t - T - 0.4) / 0.7)
			o.th, o.r, o.y, o.hs, o.curl = lerp(-0.5 * f, a.th0, u), lerp(14.5, a.r0, u), lerp(1.0, a.y0, u), lerp(0.3, 1, u), 0.25
		end
		r.arm[side] = o
	end
	local wind = smooth(t / tw) * (1 - smooth((t - T) / 0.9))
	r.tp, r.dy, r.hp, r.jaw, r.brow, r.shake, r.glow, r.eye = -0.15 * wind * (1 - smooth((t - tw) / 0.2)) + 0.42 * smooth((t - tw + 0.1) / 0.2) * (1 - smooth((t - T - 0.45) / 0.7)), -2.0 * hit - 0.4 * wind, 0.12 * hit, 0.5 * hit, 1, hit * 1.2, 0.7, 1
	return r
end

-- Mỗi vòng gai lan ra: nhún mạnh, hai tay ấn xuống rồi trở lại dáng giơ
function ACTS.Ring(self: any, t: number, _T: number): any
	local k = smooth(t / 0.14) * (1 - smooth((t - 0.2) / 0.5))
	local r: any = { arm = {}, dy = -2.2 * k, tp = 0.22 * k, hp = 0.2 * k, jaw = 0.5 * k, shake = 0.5 * k }
	for _, side in { "L", "R" } do
		local a = self.armData[side]
		r.arm[side] = { y = lerp(a.y0 + 6, a.y0 - 2, k), r = lerp(a.r0 * 0.8, a.r0 + 2, k) }
	end
	return r
end

function ACTS.Roar(self: any, t: number, T: number): any
	local on = smooth(seg(t, 0, 0.3)) * (1 - smooth(seg(t, T - 0.4, T)))
	local open = smooth(seg(t, 0.25, 0.5)) * (1 - smooth(seg(t, T - 0.5, T - 0.15)))
	local r: any = { arm = {}, tp = -0.12 * on, hp = -0.22 * on, jaw = 0.75 * open, brow = 1, spread = 0.9 * on, raise = 0.5 * on, shake = 0.55 * open, glow = 0.9, eye = 1, dy = 0.3 * on }
	for _, side in { "L", "R" } do
		local a = self.armData[side]
		r.arm[side] = { th = lerp(a.th0, a.th0 * 1.9, on), r = lerp(a.r0, 11, on), y = lerp(a.y0, 15, on), hs = lerp(1, 0.5, on), curl = lerp(0.25, 0.9, on) }
	end
	return r
end

function ACTS.Rage(self: any, t: number, T: number): any
	local on = smooth(seg(t, 0, 0.35)) * (1 - smooth(seg(t, T - 0.4, T)))
	local open = smooth(seg(t, 0.3, 0.6)) * (1 - smooth(seg(t, T - 0.6, T - 0.2)))
	local r: any = { arm = {}, tp = -0.2 * on, hp = -0.28 * on, jaw = 0.85 * open, brow = 1, spread = 1, raise = 0.9 * on, shake = 0.9 * open, glow = 1, eye = 1, dy = 0.5 * on }
	for _, side in { "L", "R" } do
		local a, f = self.armData[side], if side == "L" then -1 else 1
		r.arm[side] = { th = lerp(a.th0, -1.4 * f, on), r = lerp(a.r0, 13.5, on), y = lerp(a.y0, 30, on), hs = lerp(1, 0.2, on), curl = lerp(0.25, 1.2, on) }
	end
	return r
end

function ACTS.Dazed(self: any, t: number, T: number): any
	local down = smooth(seg(t, 0, 0.6)) * (1 - smooth(seg(t, T - 0.7, T)))
	local r: any = { arm = {}, dy = -1.4 * down, tp = -0.06 * down, hp = 0.22 * down + sin(t * 1.3) * 0.08 * down, lid = 0.65 * down, door = lerp(0.18, 1, down), brow = lerp(0.35, -0.7, down), glow = lerp(0.35, 1, down),
		eye = lerp(0.6, 0.2, down), spread = -0.3 * down, raise = -0.4 * down, jaw = 0.12 * down, tr = sin(t * 1.7) * 0.07 * down, ty = sin(t * 1.1) * 0.1 * down, core = 1 }
	for _, side in { "L", "R" } do
		local a, f = self.armData[side], if side == "L" then -1 else 1
		r.arm[side] = { th = lerp(a.th0, -1.15 * f, down), r = lerp(a.r0, 10, down), y = lerp(a.y0, 4.2 + sin(t * 1.4 + f) * 0.3, down), hs = lerp(1, 1.5, down), curl = lerp(0.25, 0.05, down) }
	end
	return r
end

function ACTS.Appear(self: any, t: number, T: number): any
	-- 0-2,6: trồi khỏi đất (chân, thân, đầu), 2,6-3,6: đứng thẳng, vươn tay, 3,5: gầm, hết giờ: đứng yên
	local k = T / 4
	local rise = 0.3 * smooth(seg(t, 0, 1.2 * k)) + 0.7 * outq(seg(t, 1.35 * k, 2.6 * k)) -- tán nhô lên trước, khựng, rồi cả thân bật dậy
	local stand = smooth(seg(t, 2.6 * k, 3.6 * k))
	local roar = smooth(seg(t, 3.3 * k, 3.6 * k)) * (1 - smooth(seg(t, 3.85 * k, T)))
	local r: any = { arm = {}, sink = -RISE * (1 - rise) , tp = 0.5 * (1 - stand), hp = 0.4 * (1 - stand) - 0.35 * roar, jaw = 0.7 * roar, lid = 0.9 * (1 - smooth(seg(t, 2.8 * k, 3.4 * k))), brow = 1, spread = lerp(0.2, 1, roar), raise = 0.6 * roar,
		shake = (1 - rise) * 1.1 + roar * 0.6, glow = stand, eye = lerp(0.3, 1, stand), door = 0.18, legFree = t < 2.6 * k, dy = 0 }
	for _, side in { "L", "R" } do
		local a, f = self.armData[side], if side == "L" then -1 else 1
		local reach = (1 - stand) * (1 - rise * 0.4) + roar
		r.arm[side] = { th = lerp(a.th0, a.th0 * (1.5 + 0.5 * reach), min(1, reach)), r = lerp(a.r0, 10 + sin(t * 3 + f) * 1.2, reach), y = lerp(a.y0, 18 + sin(t * 2.3 + f * 2) * 2, reach), hs = 0.5, curl = 0.7 + sin(t * 6) * 0.2 }
	end
	return r
end

function ACTS.Defeat(self: any, t: number, T: number): any
	-- 0-1,2: gồng, mạch tím bùng lên; 1,2-2,2: ác mộng nứt vỡ; 2-3,6: vươn thẳng dậy, ngẩng mặt; 3,6-5: tay thành cành, nhắm mắt, đứng yên làm cây
	local k = T / 5
	local fight = smooth(seg(t, 0, 0.35 * k)) * (1 - smooth(seg(t, 1.2 * k, 2.0 * k)))
	local calm = smooth(seg(t, 1.3 * k, 2.6 * k))
	local tall = smooth(seg(t, 2.0 * k, 3.6 * k))
	local tree = smooth(seg(t, 3.2 * k, 5 * k))
	local r: any = { arm = {}, shake = fight * 1.5, dark = 1 - smooth(seg(t, 1.2 * k, 2.2 * k)), bloom = smooth(seg(t, 2.2 * k, 3.8 * k)), core = 1 - smooth(seg(t, 1.6 * k, 2.4 * k)),
		door = lerp(smooth(seg(t, 0, 0.6 * k)), 0, tree), glow = max(1 - calm, 0), eye = 1 - tree, brow = lerp(1, -0.8, calm), lid = 0.95 * tree, jaw = 0.8 * fight,
		tp = 0.26 * fight - 0.07 * tall, hp = lerp(0.34 * fight - 0.2 * tall, 0.06, tree), dy = -1.2 * fight + 0.5 * tall, spread = lerp(0.9 * fight, 0.12, calm), raise = 0.3 * tall, hy = 0 }
	for _, side in { "L", "R" } do
		local a, f = self.armData[side], if side == "L" then -1 else 1
		r.arm[side] = { th = lerp(lerp(a.th0, a.th0 * 0.6, fight), -1.3 * f, tall), r = lerp(lerp(a.r0, 9, fight), 11, tall), y = lerp(lerp(a.y0, a.y0 + 5, fight), 32, tall), hs = lerp(1.3, 0.3, tall), curl = lerp(1.2 * fight, 0.05, calm) }
	end
	return r
end

local function mixAct(self: any, ch: any, a: any, w: number)
	for k, v in a do
		if k == "arm" then
			for side, o in v do
				local s = ch.arm[side]
				for kk, vv in o do
					s[kk] = lerp(s[kk], vv, w)
				end
			end
		elseif type(v) == "number" and type(ch[k]) == "number" then
			ch[k] = lerp(ch[k], v, w)
		elseif type(v) == "boolean" then
			ch[k] = v
		end
	end
end

local function startAct(self: any, name: string, seconds: number?)
	local quick = QUICK[self.kind]
	local T = if seconds and seconds > 0 then seconds else (if quick then quick[name] else ACT_TIME[name])
	if not T then
		return
	end
	local now = self.act
	if now and now.name == name and abs((now.T - self.actT) - T) < 0.15 then
		return -- server báo mỗi đường rễ một MobAct: cùng một cú giậm tay
	end
	self.act = { name = name, T = T, total = T + (ACT_TAIL[name] or 0), side = self.sweepSide, fired = false }
	self.actT = 0
	if name == "Sweep" then
		self.sweepSide = -self.sweepSide
	end
	if name == "Rage" then
		self.shield = true
	elseif name == "Dazed" or name == "Defeat" then
		self.shield = false
	end
	if name == "Appear" then
		self.appeared = true
	end
end

-- Hai nhóm ba chân: nhóm này bước thì nhóm kia đứng, mỗi chân đặt xuống là một mốc `onStep`
local function gaitStep(self: any, dt: number, free: boolean)
	local g: Gait = self.gait
	local cf = self.worldCF
	local gy = self.cf.Position.Y
	local ankleY = gy + self.ankleH
	local yaw = atan2(-cf.LookVector.X, -cf.LookVector.Z)
	local speed = self.vel.Magnitude
	if not g.init or free then
		for k, d in self.legData do
			g.planted[k] = cf:PointToWorldSpace(d.home) * V3(1, 0, 1) + V3(0, ankleY, 0)
			g.planted[k] = V3(g.planted[k].X, ankleY, g.planted[k].Z)
			g.plantYaw[k] = yaw
			g.pos[k] = g.planted[k]
		end
		g.init, g.group = true, nil
		return
	end
	local function homeOf(k: number): Vector3
		local p = cf:PointToWorldSpace(self.legData[k].home)
		return V3(p.X, ankleY, p.Z)
	end
	if g.group ~= nil then
		g.t = min(1, g.t + dt / g.dur)
		local e = smooth(g.t)
		for k, d in self.legData do
			if d.group == g.group then
				local p = g.from[k]:Lerp(g.to[k], e)
				g.pos[k] = V3(p.X, ankleY + 3.0 * self.S * sin(pi * g.t) * clamp(0.5 + speed / 10, 0.5, 1.2), p.Z)
				g.plantYaw[k] = lerp(g.plantYaw[k], yaw, 0.2)
			end
		end
		if g.t >= 1 then
			for k, d in self.legData do
				if d.group == g.group then
					g.planted[k] = g.to[k]
					g.pos[k] = g.to[k]
					g.plantYaw[k] = yaw
					local f = self.onStep :: ((Vector3, number, number) -> ())?
					if f then
						f(V3(g.to[k].X, gy, g.to[k].Z), clamp(0.55 + speed / 20, 0.55, 1), k)
					end
					self.dip.v -= 7 + speed * 0.4 -- cả thân trĩu xuống theo bước chân
					self:Dust(V3(g.to[k].X, gy, g.to[k].Z), 0.25)
				end
			end
			self:Shed(self:GetAnchor("Head").Position, 0.15)
			g.last, g.group = g.group :: number, nil
		end
	else
		for k in self.legData do
			g.pos[k] = g.planted[k]
		end
		local thresh = 2.6 * self.S + 0.08 * speed
		local best = { 0, 0 }
		for k, d in self.legData do
			local s = (g.planted[k] - homeOf(k)).Magnitude
			if s > best[d.group + 1] then
				best[d.group + 1] = s
			end
		end
		g.stretch = max(best[1], best[2])
		local grp = if best[1] >= best[2] then 0 else 1
		if best[grp + 1] > thresh then
			g.group, g.t = grp, 0
			g.dur = clamp(5.5 / (speed + 8), 0.24, 0.42)
			local lead = self.vel * g.dur * 0.6
			for k, d in self.legData do
				if d.group == grp then
					g.from[k] = g.planted[k]
					g.to[k] = homeOf(k) + lead
				end
			end
			g.phase += pi
		end
	end
end

local function solveLegs(self: any, free: boolean, t: number)
	local g: Gait = self.gait
	local root: CFrame = worldOf(self, self.index.Root)
	local rootRot = rotOf(root)
	local modelYaw = atan2(-self.worldCF.LookVector.X, -self.worldCF.LookVector.Z)
	for k, d in self.legData do
		local hipPos = root:PointToWorldSpace(self.offset[d.h])
		if free then -- đang trồi: chân quẫy tại chỗ
			self.pose[d.h] = ANG(sin(t * 5 + k) * 0.25, 0, cos(t * 4 + k * 2) * 0.25)
			self.pose[d.k] = ANG(sin(t * 6 + k * 3) * 0.3, 0, 0)
		else
			local target = self.worldCF:PointToObjectSpace(g.pos[k]) / self.S
			local hipRot = rootRot
			local knee, ankle = ik2(hipPos, target, d.l1, d.l2, rootRot:VectorToWorldSpace(d.pole))
			local rh = aim(self, d.h, hipRot, (knee - hipPos).Unit)
			local rk = aim(self, d.k, rh, (ankle - knee).Unit)
			local want = ANG(0, g.plantYaw[k] - modelYaw, 0)
			self.pose[d.a] = rk:ToObjectSpace(want)
		end
	end
end

local function solveArm(self: any, chest: CFrame, side: string, s: any)
	local a = self.armData[side]
	local shoulder = chest:PointToWorldSpace(self.offset[a.A])
	local target = V3(0, s.y, self.zc) + dirPolar(s.th) * s.r
	local elbow, wrist = ik2(shoulder, target, a.l1, a.l2, V3(a.sx * 0.5, 1.2, 0.7).Unit)
	local parentRot = rotOf(chest)
	local ra = aim(self, a.A, parentRot, (elbow - shoulder).Unit)
	local rb = aim(self, a.B, ra, (wrist - elbow).Unit)
	local fa = (wrist - elbow).Unit
	-- bàn tay: thẳng theo cẳng tay (hs = 0) đến rủ xuống như lúc nghỉ (hs = 1), hs > 1 cụp hơn
	local axis = swing(self.dirRest[a.B], fa):VectorToWorldSpace(a.axis0)
	local want = CFrame.fromAxisAngle(axis, a.ang0 * s.hs):VectorToWorldSpace(fa)
	aim(self, a.C, rb, want)
	for i, f in a.F do
		self.pose[f] = ANG(s.curl * (0.9 + 0.2 * i) + sin(self.time * 1.7 + i * 1.3 + a.sx) * 0.05, 0, 0)
	end
end

function moc.step(self: any, dt: number)
	local t = self.time
	local ch: any = baseChannels(self, dt)
	local act = self.act
	if act then
		local at = self.actT
		local fn = ACTS[act.name]
		if fn then
			local fadeIn = if act.name == "Appear" then 0 else 0.12
			local w = smooth(at / fadeIn) * (if act.name == "Defeat" then 1 else 1 - smooth((at - act.total + 0.3) / 0.3))
			if fadeIn == 0 then
				w = 1
			end
			mixAct(self, ch, fn(self, at, act.T), w)
			if HIT_ACT[act.name] and not act.fired and at >= act.T then
				act.fired = true
				local tip = self:GetAnchor(if act.name == "Sweep" then (if act.side == 1 then "HandR" else "HandL") else "HandR")
				emitImpact(self, tip.Position * V3(1, 0, 1) + V3(0, self.cf.Position.Y, 0), 1, act.name)
			elseif act.name == "Roar" and not act.fired and at >= 0.3 then
				act.fired = true
				emitImpact(self, self.cf.Position, 0.7, "Roar")
			elseif act.name == "Rage" and not act.fired and at >= 0.35 then
				act.fired = true
				self:Shed(self:GetAnchor("Head").Position, 1)
				emitImpact(self, self.cf.Position, 1, "Rage")
			elseif act.name == "Appear" then
				if not act.fired and at >= 2.6 * act.T / 4 then
					act.fired = true
					emitImpact(self, self.cf.Position, 1, "Appear")
				elseif act.fired and not act.fired2 and at >= 3.4 * act.T / 4 then
					act.fired2 = true
					self:Shed(self:GetAnchor("Head").Position, 1)
					emitImpact(self, self.cf.Position, 0.8, "Roar")
				elseif not act.fired and floor(at * 12) ~= floor((at - dt) * 12) then -- đất đùn lên quanh chân suốt lúc trồi
					local a = at * 47
					self:Dust(self.cf.Position + V3(sin(a), 0, cos(a)) * 8 * self.S, 0.5)
				end
			elseif act.name == "Defeat" and not act.fired2 and ch.dark <= 0.5 then
				act.fired2 = true
				self:Shatter()
			elseif act.name == "Defeat" and not act.fired and at >= 3.4 * act.T / 5 then
				act.fired = true
				emitImpact(self, self.cf.Position, 0.3, "Calm")
			end
		end
		if at >= act.total and act.name ~= "Defeat" then
			self.act = nil
		end
	end
	if ch.legFree == nil then
		ch.legFree = false
	end
	self.sinkS = ch.sink
	self.darkA, self.bloomA = ch.dark, ch.bloom

	-- lò xo của người: nhún khi chân đặt xuống, nghiêng khi bị đánh
	local a1, b1, c1, d1 = coef(11, 0.32, dt)
	spring(self.dip, 0, a1, b1, c1, d1)
	for _, k in { "x", "z" } do
		spring(self.hurt[k], 0, a1, b1, c1, d1)
	end
	spring(self.hurt.d, 0, a1, b1, c1, d1)
	local gust = self.hurt

	-- thân: Root quay quanh hông, ba đốt thân chia nhau độ nghiêng và độ xoắn
	local I, pose = self.index, self.pose
	local sh = ch.shake
	local jx, jy, jz = sin(t * 37) * sh * 0.1, sin(t * 43) * sh * 0.07, sin(t * 31) * sh * 0.1
	pose[I.Root] = CF(jx, ch.dy + self.dip.x + jy, jz + ch.dz) * ANG(0, ch.yaw, 0) * ANG(-(ch.pitch + gust.z.x), 0, ch.roll + gust.x.x)
	local lean = ch.tp
	pose[I.Trunk1] = ANG(-lean * 0.3, ch.ty * 0.2, ch.tr * 0.3)
	pose[I.Trunk2] = ANG(-lean * 0.4, ch.ty * 0.35, ch.tr * 0.3)
	pose[I.Trunk3] = ANG(-lean * 0.3 - gust.d.x * 0.5, ch.ty * 0.45, ch.tr * 0.4)
	pose[I.Head] = ANG(-ch.hp + gust.d.x, ch.hy, ch.hr)
	pose[I.Jaw] = ANG(-ch.jaw, 0, 0)
	local brow = clamp(ch.brow, -1, 1) * 0.16
	pose[I.BrowL], pose[I.BrowR] = ANG(0, 0, -brow), ANG(0, 0, brow)
	local lid = clamp(ch.lid, 0, 1)
	pose[I.LidL] = CF(0, -2.4 * lid, -1.3 * lid)
	pose[I.LidR] = pose[I.LidL]
	local door = clamp(ch.door, 0, 1) * 1.5
	pose[I.DoorL], pose[I.DoorR] = ANG(0, door, 0), ANG(0, -door, 0)

	-- tóc, râu: lò xo bị gia tốc đầu đẩy
	local hp = toWorld(self, worldOf(self, I.Head)).Position
	if self.headPrev and dt > 1e-4 then
		local v = (hp - self.headPrev) / dt
		local acc = (v - self.headVel) / dt / self.S
		self.headVel = v
		self.acc = self.acc:Lerp(self.worldCF:VectorToObjectSpace(acc), clamp(dt * 12, 0, 1))
	end
	self.headPrev = hp
	local acc: Vector3 = self.acc
	local ap, ar = clamp(-acc.Z * 0.012, -0.5, 0.5), clamp(acc.X * 0.012, -0.5, 0.5)
	local spread, raise = ch.spread, ch.raise
	for _, name in MANE do
		local s, gn = self.sec[name], MANE_GAIN[name]
		local aa, bb, cc, dd = coef(gn[3], 0.28, dt)
		local base = sin(t * 1.3 + #name * 0.9) * 0.05 * (1 + sh)
		local bp, br = 0, 0
		local isTip = name:sub(-1) == "2"
		local side = name:sub(5, 5)
		if name:sub(1, 4) == "Mane" then
			if not isTip then
				if side == "L" then br = spread * 0.55
				elseif side == "R" then br = -spread * 0.55
				elseif side == "B" then bp = raise * 0.5 + spread * 0.3 end
				bp += (if side == "C" then -raise * 0.15 else 0)
			else
				bp = (if side == "B" then raise * 0.35 else -raise * 0.2)
				br = (if side == "L" then spread * 0.25 elseif side == "R" then -spread * 0.25 else 0)
			end
		end
		local shakeKick = sin(t * 29 + #name) * sh * 0.08
		spring(s.p, bp + base + ap * gn[1] + shakeKick, aa, bb, cc, dd)
		spring(s.r, br + base * 0.6 + ar * gn[2] - shakeKick, aa, bb, cc, dd)
		pose[I[name]] = ANG(s.p.x, 0, s.r.x)
	end
	-- cành gãy: gục xuống, đung đưa theo thân; thanh tẩy thì vươn lại
	local broken = self.anger.x > 0.5 and ch.dark > 0.5
	if broken and not self.snapped then
		self:Shed(self:GetAnchor("Head").Position, 1)
	end
	self.snapped = broken
	local sa, sb, sc, sd = coef(if broken then 5.5 else 2, if broken then 0.3 else 1, dt)
	for side, s in self.snap do
		local down = if side == "L" then 1.75 else -1.9
		spring(s, if broken then down + ar * 1.5 + sin(t * 1.1 + down) * 0.05 else 0, sa, sb, sc, sd)
		pose[I["Snap" .. side]] = ANG(if broken then ap else 0, 0, s.x)
	end
	local free = ch.legFree == true
	gaitStep(self, dt, free)
	solveLegs(self, free, t)
	local chest = worldOf(self, I.Trunk3)
	for _, side in { "L", "R" } do
		solveArm(self, chest, side, ch.arm[side])
	end
	for _, name in { "Root", "LidL", "LidR" } do
		local cf = pose[I[name]]
		self.out[I[name]] = cf + cf.Position * (self.S - 1)
	end
	self.ch = ch
	self.coreA = ch.core * ch.glow
end

function moc.anchors(self: any, name: string): CFrame?
	local I = self.index
	if name == "Head" then
		return worldOf(self, I.Head) * CF(0, 1.5, -2.5)
	elseif name == "Mouth" then
		return worldOf(self, I.Jaw) * CF(0, -0.3, -5.2)
	elseif name == "Center" then
		return worldOf(self, I.Trunk2) * CF(0, 1.5, 0)
	elseif name == "Core" then
		return worldOf(self, I.Core)
	elseif name == "Top" then
		return worldOf(self, I.ManeC2) * CF(0, 1, 0)
	elseif name == "EyeL" or name == "EyeR" then
		return worldOf(self, I[name])
	elseif name == "HandL" or name == "HandR" then
		local a = self.armData[if name == "HandL" then "L" else "R"]
		return worldOf(self, a.F[2]) * CF(TIP)
	end
	return nil
end

---------------------------------------------------------------------- Gốc Tre Ma
local stump = {}
RIGS.GocTreMa = stump

function stump.init(self: any)
	self.blinkAt = 1.5 + (self.seed % 3)
	self.wob = { x = 0, v = 0 }
	self.lidS = { x = 0, v = 0 }
end

function stump.step(self: any, dt: number)
	local t, I, pose = self.time, self.index, self.pose
	local act, state = self.act, self.state
	local ph = self.seed * 1.7
	local sway, lid, sink, shake = 1, 0, 0, 0
	local anger = 0
	if state == "Frozen" then
		sway = 0
	end
	if act and act.name == "Appear" then
		local u = self.actT / act.T
		sink = -(9.6 + 1) * (1 - (1 - clamp(u, 0, 1)) ^ 3)
		shake = (1 - clamp(u * 1.4, 0, 1)) * 1.2
		lid = 1 - smooth(seg(u, 0.55, 0.85))
		if self.actT >= act.T then
			self.act = nil
		end
	elseif act and act.name == "Defeat" then
		local u = clamp(self.actT / act.T, 0, 1)
		lid = smooth(seg(u, 0, 0.35))
		shake = (1 - u) * 1.2
		sink = -10.6 * smooth(seg(u, 0.35, 1))
		sway = 0
	elseif state == "Purify" and not self.purifying then
		self.purifying = true
		startAct(self, "Defeat", nil)
	end
	if state == "Windup" or state == "Attack" then
		anger = 1
	end
	-- chớp mắt định kỳ, hiền đi thì ngủ
	local blink = 0
	if t > self.blinkAt then
		blink = smooth(1 - abs(t - self.blinkAt - 0.1) / 0.1)
		if t > self.blinkAt + 0.25 then
			self.blinkAt = t + 2 + (floor(t * 7) % 3)
		end
	end
	local a, b, c, d = coef(14, 0.3, dt)
	spring(self.wob, 0, a, b, c, d)
	spring(self.hurt.x, 0, a, b, c, d)
	spring(self.hurt.z, 0, a, b, c, d)
	self.sinkS = sink
	local lean = self.hurt.z.x
	local roll = self.hurt.x.x
	local jx, jz = sin(t * 41) * shake * 0.12, sin(t * 37) * shake * 0.12
	pose[I.Root] = CF(jx, 0, jz) * ANG(-lean * 0.3, 0, roll * 0.3)
	pose[I.S1] = ANG(-lean * 0.4 + sin(t * 0.9 + ph) * 0.02 * sway, 0, roll * 0.4 + sin(t * 0.7 + ph) * 0.025 * sway)
	pose[I.S2] = ANG(-lean * 0.5 + sin(t * 1.1 + ph + 1) * 0.03 * sway, 0, roll * 0.5 + sin(t * 0.8 + ph + 2) * 0.035 * sway)
	pose[I.S3] = ANG(-lean * 0.6 + sin(t * 1.3 + ph + 2) * 0.04 * sway, 0, roll * 0.6 + sin(t * 1.0 + ph) * 0.045 * sway)
	local close = clamp(max(lid, blink, if state == "Frozen" then 0.5 else 0), 0, 1)
	pose[I.Lid] = CF(0, -1.6 * close + 0.15 * anger, 0)
	for i, name in { "ShootA", "ShootB", "ShootC" } do
		pose[I[name]] = ANG(sin(t * 2.1 + i * 2 + ph) * 0.09 * sway + shake * sin(t * 33 + i) * 0.08, 0, sin(t * 1.7 + i + ph) * 0.09 * sway)
	end
	local grow = if act and act.name == "Appear" then 1 - clamp(self.actT / act.T, 0, 1) else 0
	for i = 1, 4 do
		local f = if i % 2 == 0 then 1 else -1
		pose[I["Rt" .. i]] = ANG(sin(t * 2.3 + i * 1.7 + ph) * 0.07 + 0.5 * grow * f, 0, cos(t * 2 + i) * 0.07 + 0.5 * grow)
	end
end

function stump.anchors(self: any, name: string): CFrame?
	local I = self.index
	if name == "Head" or name == "Top" then
		return worldOf(self, I.S3) * CF(0, 1.6, 0)
	elseif name == "Center" or name == "Core" then
		return worldOf(self, I.S2) * CF(0, 0, -2.0)
	elseif name == "Mouth" then
		return worldOf(self, I.S2) * CF(0, 0, -2.6)
	end
	return nil
end

---------------------------------------------------------------------- Rễ Trói
local root = {}
RIGS.ReTroi = root

function root.init(self: any)
	self.shape = nil
	self.coil = { x = 0, v = 0 } -- 0 = rễ thả lỏng, 1 = quấn chặt
end

-- Dựng chuỗi xương theo các điểm đầu xương mong muốn (hệ model); mỗi xương chỉ xoay tới điểm kế
local function shapeChain(self: any, points: { Vector3 })
	local parentRot = CFrame.identity
	local n = self.count
	for i = 1, n - 1 do
		parentRot = aim(self, i, parentRot, (points[i + 1] - points[i]).Unit)
	end
	self.pose[n] = CFrame.identity
	self.pose[1] = CF(points[1] - self.rest[1]) * self.pose[1]
end

function root.step(self: any, dt: number)
	local t, state = self.time, self.state
	local act = self.act
	local sink, shakeA = 0, 0
	local coilGoal = 1 -- ReTroi luôn đang quấn một người; hình khác thì đặt bằng SetShape
	if act and act.name == "Appear" then
		local u = clamp(self.actT / act.T, 0, 1)
		sink = -(14.4 + 1) * (1 - outq(u))
		shakeA = 1 - u
		if self.actT >= act.T then
			self.act = nil
		end
	elseif act and act.name == "Defeat" then
		local u = clamp(self.actT / act.T, 0, 1)
		coilGoal, shakeA = 0, 1 - u
		sink = -15.4 * smooth(seg(u, 0.4, 1))
	elseif state == "Purify" and not self.purifying then
		self.purifying = true
		startAct(self, "Defeat", nil)
	end
	local a, b, c, d = coef(10, 0.5, dt)
	spring(self.coil, coilGoal, a, b, c, d)
	spring(self.hurt.x, 0, a, b, c, d)
	self.sinkS = sink
	local coil = clamp(self.coil.x, 0, 1)
	local pts: { Vector3 } = {}
	local step = (self.rest[2] - self.rest[1]).Y
	local shape = self.shape :: ((number, number, number, number) -> Vector3)?
	local tremble = self.hurt.x.x
	for i = 1, self.count do
		local s = (i - 1) * step
		local pos: Vector3
		if shape then
			pos = shape(i, self.count, t, s)
		else
			-- quấn (coil = 1): xoắn ốc vừa khít một người, mỗi đốt đi đúng một độ dài đốt để không rối; thả lỏng: dựng đứng, uốn sóng
			local u = (i - 1) / (self.count - 1)
			local turn = (i - 1) * 0.62 + sin(t * 7) * 0.04 + self.seed
			local r = 1.85 + sin(t * 9 + i) * 0.04 + tremble * 0.5 * sin(t * 31 + i)
			local loose = V3(sin(t * 1.9 + s * 0.5) * 0.6 * u + sin(t * 40 + s) * shakeA * 0.15, s, cos(t * 1.4 + s * 0.6) * 0.6 * u)
			pos = loose:Lerp(V3(cos(turn) * r, s * 0.32 - 0.2, sin(turn) * r), coil)
		end
		pts[i] = pos
	end
	shapeChain(self, pts)
	self.points = pts
end

function root.anchors(self: any, name: string): CFrame?
	local pts = self.points
	if pts and (name == "Head" or name == "Top") then
		return CF(pts[self.count])
	elseif pts and (name == "Center" or name == "Core" or name == "Mouth") then
		return CF(pts[floor(self.count / 2)])
	end
	return nil
end

---------------------------------------------------------------------- giao diện chung
function Mob.SetPose(self: any, cf: CFrame)
	self.cf = cf
	self.worldCF = cf * CF(0, (self.sinkS or 0) * self.S, 0)
end

function Mob.SetSpeed(self: any, studsPerSecond: number)
	self.speed = studsPerSecond
end

function Mob.SetHpRatio(self: any, ratio: number)
	self.hpRatio = clamp(ratio, 0, 1)
end

function Mob.SetShield(self: any, on: boolean)
	self.shield = on
end

function Mob.SetState(self: any, state: string)
	if state == self.state then
		return
	end
	local old = self.state
	self.state = state
	if old == "Purify" then -- MobView dùng lại mô hình cho lần sau: trả về như mới
		self.act, self.purifying, self.appeared, self.hpRatio, self.sinkS = nil, false, false, 1, 0
		self.prevPos, self.headPrev, self.vel = nil, nil, ZERO
		self.anger = { x = 0, v = 0 }
		if self.gait then
			self.gait.init = false
			self.snap = { L = { x = 0, v = 0 }, R = { x = 0, v = 0 } }
		end
	end
	if state == "Idle" or state == "Walk" or state == "Stagger" or state == "Purify" then
		self.shield = false -- hết Rừng Nổi Giận (phá đủ gốc hoặc quá giờ)
	end
	if state == "Stagger" then
		self.stagger = 0.5
	elseif state == "Spawn" then
		if not self.appeared then
			startAct(self, "Appear", nil)
		end
	elseif state == "Purify" and self.kind == "MocTinh" and not (self.act and self.act.name == "Defeat") then
		startAct(self, "Defeat", nil)
	elseif state == "Frozen" then
		self.frozen = true
	end
	if old == "Frozen" then
		self.frozen = false
	end
	if old == "Spawn" and state == "Idle" then
		self.appeared = true
	end
end

function Mob.Act(self: any, act: string, seconds: number?)
	if self.kind == "MocTinh" then
		startAct(self, act, seconds)
	elseif act == "Appear" or act == "Defeat" then
		startAct(self, act, seconds)
	end
end

function Mob.Hurt(self: any, direction: Vector3, strength: number)
	local s = clamp(strength, 0, 1)
	local d = self.worldCF:VectorToObjectSpace(direction)
	d = V3(d.X, 0, d.Z)
	d = if d.Magnitude > 1e-3 then d.Unit else V3(0, 0, 1)
	local k = if self.kind == "MocTinh" then 0.55 else 1.6
	self.hurt.z.v += -d.Z * s * k * 1.4 -- lực đánh về phía -Z làm thân ngả ra sau
	self.hurt.x.v += -d.X * s * k * 1.1
	self.hurt.d.v += s * k * 1.1
	self.dip.v -= s * 4
end

function Mob.Flash(self: any)
	local t = self.time
	if t - self.flashAt < FLASH_GAP then
		return
	end
	self.flashAt = t
	local h = self.extra.highlight
	if h then
		h.Enabled = true
	end
end

function Mob.GetAnchor(self: any, name: string): CFrame
	if name == "Foot" then
		return self.cf
	end
	local local_ = RIGS[self.kind].anchors(self, name)
	if local_ then
		return toWorld(self, local_)
	end
	return self.worldCF * CF(0, self.height * 0.5, 0)
end

local function advance(self: any, dt: number)
	if self.frozen then
		dt = 0
	end
	self.time += dt
	-- vận tốc ngang từ SetPose (lọc)
	local pos = self.cf.Position
	if self.prevPos and dt > 1e-4 then
		local v = (pos - self.prevPos) / dt
		v = V3(v.X, 0, v.Z)
		if v.Magnitude > 120 then
			v = ZERO
		end
		self.vel = self.vel:Lerp(v, clamp(dt * 8, 0, 1))
	end
	self.prevPos = pos
	self.speedS = max(self.vel.Magnitude, self.speed * 0.0)
	if dt <= 0 then
		return
	end
	self.stagger = max(0, self.stagger - dt)
	local a, b, c, d = coef(5, 0.9, dt)
	spring(self.anger, if self.hpRatio < 0.5 then 1 else 0, a, b, c, d)
	spring(self.shieldA, if self.shield then 1 else 0, a, b, c, d)
	self:SetPose(self.cf)
	self.actT += dt
	RIGS[self.kind].step(self, dt)
	self:SetPose(self.cf)
end

---------------------------------------------------------------------- dựng trong game
local BossAnimator = {}

local function imageId(key: string): string
	local module = script.Parent.Parent:FindFirstChild("ImageIds")
	return if module then (require :: any)(module)[key] or "" else ""
end

-- Khoác da vẽ sẵn: bản sao của World/Skins/<khóa> (script trong game không được ghi hay đọc ColorMap nên mã ảnh ghi thêm ở attribute Maps). Chỉ gắn khi ảnh đã về máy
-- (mesh mang ảnh chưa tải xong hiện thành khối xám); chưa có mã hoặc tải hỏng thì giữ màu đỉnh, cùng bộ màu.
local function wear(part: MeshPart, key: string)
	local world = script.Parent.Parent:FindFirstChild("World")
	local skins = world and world:FindFirstChild("Skins")
	local skin = skins and skins:FindFirstChild(key)
	local id = skin and skin:GetAttribute("Maps")
	if not skin or not id or id == "" then
		return
	end
	local fetched, carrier = false, Instance.new("ImageLabel")
	carrier.Image = id :: string; -- đưa thẳng chuỗi mã ảnh thì PreloadAsync luôn báo hỏng
	(game:GetService("ContentProvider") :: any):PreloadAsync({ carrier }, function(_, status)
		fetched = status == Enum.AssetFetchStatus.Success
	end)
	if fetched and part.Parent then
		skin:Clone().Parent = part
	end
end

-- Khối bầu dục nằm lọt trong thân đổ bóng thay cho mesh (hàng chục nghìn tam giác). Cỡ ngang, cao, dày và chỗ lệch so với xương ở cỡ gốc.
local SHADES: { [string]: { { bone: string, size: Vector3, at: Vector3 } } } = {
	MocTinh = {
		{ bone = "Trunk2", size = V3(8, 17, 7), at = ZERO },
		{ bone = "Head", size = V3(8, 9, 7), at = V3(0, 4, 0) },
		{ bone = "Root", size = V3(9, 6, 9), at = V3(0, 1.5, 1) },
		{ bone = "ArmL2", size = V3(2.8, 5, 2.8), at = ZERO },
		{ bone = "ArmR2", size = V3(2.8, 5, 2.8), at = ZERO },
	},
	GocTreMa = { { bone = "S2", size = V3(3.8, 7.6, 3.6), at = ZERO } },
	ReTroi = {},
}
local function makeShade(self: any, info: { bone: string, size: Vector3, at: Vector3 })
	local part, ball = Instance.new("Part"), Instance.new("SpecialMesh")
	part.Name, part.Size, part.Color = "Shade", info.size * self.S, Color3.fromRGB(24, 16, 26)
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, true
	ball.MeshType, ball.Parent = Enum.MeshType.Sphere, part
	part.Parent = self.model
	table.insert(self.shades, { part = part, bone = self.index[info.bone], at = CF(info.at) })
end

-- Hạt: ảnh tự vẽ nếu đã tải lên (ImageIds), không thì ảnh có sẵn; "" = không có gì thay được
local function particles(key: string, cells: number, spare: string): (string, Enum.ParticleFlipbookLayout?)
	local id = imageId(key)
	if id ~= "" then
		return id, if cells == 4 then Enum.ParticleFlipbookLayout.Grid4x4 else Enum.ParticleFlipbookLayout.Grid2x2
	end
	return spare, nil
end
local function emitter(parent: Instance, key: string, cells: number, spare: string, props: { [string]: any }): ParticleEmitter?
	local texture, layout = particles(key, cells, spare)
	if texture == "" then
		return nil
	end
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.Rate, e.LightEmission = texture, 0, 0
	if layout then
		e.FlipbookLayout = layout
		e.FlipbookMode = if cells == 2 then Enum.ParticleFlipbookMode.Random else Enum.ParticleFlipbookMode.OneShot
	end
	for name, value in props do
		(e :: any)[name] = value
	end
	e.Parent = parent
	return e
end
local function curve(a: number, b: number, c: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(0.3, b), NumberSequenceKeypoint.new(1, c) })
end
local function makeFx(self: any)
	local fx = Instance.new("Part")
	fx.Name, fx.Anchored, fx.CanCollide, fx.CanQuery, fx.CanTouch, fx.Transparency, fx.Size = "Fx", true, false, false, false, 1, V3(1, 1, 1)
	fx.Parent = self.model
	local e, wide = self.extra, NumberRange.new(-180, 180)
	e.fx = fx
	e.dust = emitter(fx, "VfxSmoke", 4, "rbxasset://textures/particles/smoke_main.dds", {
		Color = ColorSequence.new(Color3.fromRGB(104, 94, 76), Color3.fromRGB(70, 66, 58)), Lifetime = NumberRange.new(0.9, 1.7), Speed = NumberRange.new(8, 18), SpreadAngle = Vector2.new(75, 75), Drag = 3, Rotation = wide, RotSpeed = NumberRange.new(-30, 30),
		Size = curve(2.5, 6, 9), Transparency = curve(0.35, 0.55, 1), Acceleration = V3(0, 1.5, 0),
	})
	if self.kind ~= "MocTinh" then
		return
	end
	local crown = Instance.new("Part") -- vùng tán: lá, vụn vỏ rơi ra từ đây
	crown.Name, crown.Anchored, crown.CanCollide, crown.CanQuery, crown.CanTouch, crown.Transparency, crown.Size = "FxCrown", true, false, false, false, 1, V3(20, 5, 9) * self.S
	crown.Parent = self.model
	e.crown = crown
	e.leaf = emitter(crown, "LeafFall", 2, "", {
		Lifetime = NumberRange.new(3, 5), Speed = NumberRange.new(1, 5), SpreadAngle = Vector2.new(180, 180), Drag = 1.2, Rotation = wide, RotSpeed = NumberRange.new(-160, 160), Color = ColorSequence.new(Color3.fromRGB(150, 150, 96)),
		Size = NumberSequence.new(0.9), Transparency = curve(0, 0, 1), Acceleration = V3(0, -9, 0), Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
	})
	e.crumbs = emitter(crown, "", 4, "rbxasset://textures/particles/smoke_main.dds", { -- bụi gỗ
		Lifetime = NumberRange.new(1.2, 2.2), Speed = NumberRange.new(0, 3), SpreadAngle = Vector2.new(180, 180), Rotation = wide, Color = ColorSequence.new(Color3.fromRGB(96, 80, 60)),
		Size = curve(0.6, 1.6, 2.6), Transparency = curve(0.4, 0.6, 1), Acceleration = V3(0, -14, 0), Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
	})
	e.shards = emitter(fx, "VfxSmoke", 4, "rbxasset://textures/particles/smoke_main.dds", { -- ác mộng vỡ: khói tím bung ra
		Lifetime = NumberRange.new(1.2, 2.4), Speed = NumberRange.new(10, 26), SpreadAngle = Vector2.new(180, 180), Drag = 2.5, Rotation = wide, RotSpeed = NumberRange.new(-60, 60), LightEmission = 0.4,
		Color = ColorSequence.new(Color3.fromRGB(150, 80, 230), Color3.fromRGB(40, 20, 70)), Size = curve(2, 5, 8), Transparency = curve(0.2, 0.5, 1), Acceleration = V3(0, 6, 0),
	})
	e.flames = {}
end
-- Lửa tím liếm lên từ hai hốc mắt, bám thẳng vào xương của lớp eyes
local function makeEyeFire(self: any, bone: Bone, small: boolean)
	table.insert(self.extra.flames, emitter(bone, "VfxFlame", 4, "rbxasset://textures/particles/fire_main.dds", {
		Rate = if small then 12 else 22, Lifetime = NumberRange.new(0.35, 0.7), Speed = NumberRange.new(2.5, 4.5), EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(14, 14), Rotation = NumberRange.new(-15, 15), LightEmission = 0.8, LockedToPart = false,
		Color = ColorSequence.new(Color3.fromRGB(196, 130, 255), Color3.fromRGB(84, 26, 190)), Size = curve(0.9, 1.1, 0.1), Transparency = curve(0.35, 0.45, 1),
	}))
end

-- Bụi đất tung lên tại `position`; strength 0..1
function Mob.Dust(self: any, position: Vector3, strength: number)
	local e = self.extra
	if e.fx then
		e.fx.CFrame = CF(position)
		e.dust:Emit(floor(4 + 22 * strength))
	end
end
-- Lá và vụn vỏ rơi từ tán quanh `position`
function Mob.Shed(self: any, position: Vector3, strength: number)
	local e = self.extra
	if e.crown then
		e.crown.CFrame = CF(position + V3(0, 5, 0)) * rotOf(self.cf)
		e.crumbs:Emit(floor(2 + 14 * strength))
		if e.leaf then
			e.leaf:Emit(floor(2 + 26 * strength))
		end
	end
end
function Mob.Shatter(self: any)
	local e = self.extra
	if e.shards then
		e.fx.CFrame = self:GetAnchor("Core")
		e.shards:Emit(60)
	end
end

BossAnimator.level = "High" -- mức hình của con boss gần nhất: rễ và gai của BossProps dựng theo

function BossAnimator.new(kind: string, parent: Instance, quality: string): Mob
	local cfg = KINDS[kind]
	assert(cfg, "BossAnimator: không có loại " .. tostring(kind))
	local low = quality == "Light" or quality == "Potato"
	local file = if kind == "MocTinh" then cfg.data .. (if quality == "High" or quality == "Potato" then quality else "Low") elseif low then cfg.data .. "Light" else cfg.data
	local data = (require :: any)(Shared:WaitForChild("MeshData"):WaitForChild(file))
	local self = newState(kind, data.bones)
	self.frame = math.random(0, 1)
	self.seed = math.random() * 6 -- mỗi gốc tre lắc và chớp mắt lệch nhau
	local model = Instance.new("Model")
	model.Name = kind
	self.model = model
	if kind == "MocTinh" then
		BossAnimator.level = quality
	end
	makeFx(self)
	self.shades = {}
	for _, info in SHADES[kind] do
		makeShade(self, info)
	end
	for _, name in LAYERS do
		local layer = data.layers[name]
		if not layer or (low and name ~= "mesh" and name ~= "eyes") then -- Vừa và Nhẹ chung một file: Nhẹ bỏ ảnh và lớp phụ
			continue
		end
		local ok, result = pcall(function()
			return MeshLoader.create(BossMesh.open(layer, cfg.scale), "mesh", nil)
		end)
		if ok then
			local part = result :: MeshPart
			part.Name, part.CastShadow = name, false -- bóng do SHADES lo
			local bones: { [number]: Bone } = {}
			for _, item in part:GetDescendants() do
				if item:IsA("Bone") and self.index[item.Name] then
					bones[self.index[item.Name]] = item
				end
			end
			if NEON[name] then
				part.Material = Enum.Material.Neon
			elseif SOLID[name] and kind == "MocTinh" then
				part.Color = Color3.fromRGB(196, 158, 118) -- màu đỉnh lên hình nhạt hơn ảnh da: ngả nâu cho bằng nhau. Có ảnh da thì không còn tác dụng
			end
			if not low and layer.skin then
				task.spawn(wear, part, layer.skin)
			end
			part.Transparency = FADED[name] or 0
			part.Parent = model
			if name == "mesh" then
				model.PrimaryPart = part
			end
			if name == "eyes" and kind == "MocTinh" and quality ~= "Potato" then
				makeEyeFire(self, bones[self.index.EyeL], low)
				makeEyeFire(self, bones[self.index.EyeR], low)
			end
			self.parts[#self.parts + 1] = { part = part, bones = bones, name = name }
		elseif name == "mesh" then
			model:Destroy()
			error(`BossAnimator: không dựng được {kind}: {result}`)
		else
			warn(`BossAnimator: không dựng được lớp {name} của {kind}: {result}`)
		end
	end
	if kind == "MocTinh" then
		local core = Instance.new("Part")
		core.Name, core.Shape, core.Material, core.Size, core.Anchored = "Core", Enum.PartType.Ball, Enum.Material.Neon, V3(1.1, 1.1, 1.1) * cfg.scale, true
		core.CanCollide, core.CanQuery, core.CanTouch, core.CastShadow, core.Transparency = false, false, false, false, 1
		core.Color = Color3.new(0.78 * NEON_DIM, 0.52 * NEON_DIM, 1 * NEON_DIM)
		local pl = Instance.new("PointLight")
		pl.Color, pl.Range, pl.Brightness, pl.Parent = Color3.fromRGB(170, 100, 255), 16 * cfg.scale, 0, core -- chỉ hắt quanh hốc ngực, không nhuộm cả thân
		core.Parent = model
		self.extra.core, self.extra.coreLight = core, pl
		if not low then
			local shield = Instance.new("Part")
			shield.Name, shield.Shape, shield.Material, shield.Size, shield.Anchored = "Shield", Enum.PartType.Ball, Enum.Material.ForceField, V3(46, 46, 46) * cfg.scale, true
			shield.CanCollide, shield.CanQuery, shield.CanTouch, shield.CastShadow, shield.Transparency = false, false, false, false, 1
			shield.Color = Color3.fromRGB(255, 190, 70) -- chỉ sáng ở mép nên không che boss
			shield.Parent = model
			self.extra.shield = shield
		end
	end
	local hl = Instance.new("Highlight")
	hl.FillColor, hl.FillTransparency, hl.OutlineTransparency, hl.DepthMode, hl.Enabled = Color3.new(1, 1, 1), 0.3, 1, Enum.HighlightDepthMode.Occluded, false
	hl.Parent = model
	self.extra.highlight = hl
	model.Parent = parent
	return self
end

-- Khối che đường nhìn (Veil) theo dáng thật: gầm bụng giữa sáu chân, thân tới đầu, hai tay. Vị trí thế giới.
local BELLY_R, BELLY_Y = 12.5, 14
local VEIL_BONES = { { "Root", "Head", 6.5 }, { "Head", "ManeC1", 9 }, { "ArmL1", "ArmL2", 3 }, { "ArmL2", "FingerL2", 3 }, { "ArmR1", "ArmR2", 3 }, { "ArmR2", "FingerR2", 3 } }

function Mob.Covers(self: any, eye: Vector3, head: Vector3): boolean
	local a, b = self.worldCF:PointToObjectSpace(eye) / self.S, self.worldCF:PointToObjectSpace(head) / self.S
	if max(min(abs(a.X), abs(b.X)), min(abs(a.Z), abs(b.Z))) > 60 then
		return false
	end
	local bars = {}
	for i, bar in VEIL_BONES do
		bars[i] = { from = worldOf(self, self.index[bar[1]]).Position, to = worldOf(self, self.index[bar[2]]).Position, r = bar[3] }
	end
	local count = max(2, floor((b - a).Magnitude / 1.5))
	for i = 0, count do
		local p = a:Lerp(b, i / count)
		if p.Y < BELLY_Y and p.X * p.X + p.Z * p.Z < BELLY_R * BELLY_R then
			return true
		end
		for _, bar in bars do
			local d = bar.to - bar.from
			local u = clamp((p - bar.from):Dot(d) / max(d:Dot(d), 1e-6), 0, 1)
			if (p - bar.from - d * u).Magnitude < bar.r then
				return true
			end
		end
	end
	return false
end

function Mob.Update(self: any, dt: number)
	if #self.parts == 0 or dt ~= dt then
		return
	end
	dt = clamp(dt, 0, 0.1)
	local camera = workspace.CurrentCamera
	local far = camera ~= nil and (camera.CFrame.Position - self.cf.Position).Magnitude > 420
	self.frame = (self.frame or 0) + 1
	if self.kind ~= "MocTinh" and not self.act and not self.shape then -- gốc tre, rễ đang quấn: 30 lần mỗi giây là đủ mịn
		self.owed += dt
		if self.frame % 2 == 0 then
			return
		end
		dt = min(self.owed, 0.1)
	end
	self.owed = 0
	advance(self, dt)
	local pose = self.pose
	local skip = far and self.frame % 2 == 0
	local pivot = self.worldCF
	local h = self.extra.highlight
	if h and h.Enabled and self.time - self.flashAt > 0.08 then
		h.Enabled = false
	end
	local dark, bloom = clamp(self.darkA, 0, 1), clamp(self.bloomA, 0, 1)
	local rot = clamp(self.anger.x + (if self.act and self.act.name == "Defeat" then 1 else 0), 0, 1) * dark -- mạch tím trong khe nứt
	local glow = rot * (0.86 + 0.14 * sin(self.time * 6))
	local clear, parked = 0, nil :: CFrame?
	if self.kind == "MocTinh" then
		clear, parked = Veil.step(self, camera, dt, function(eye, head)
			return self:Covers(eye, head)
		end)
	end
	local away = parked or (if camera then camera.CFrame * CF(0, 0, HIDE) else CF(0, -5000, 0))
	local out = self.out
	for _, item in self.parts do
		local part: MeshPart, name = item.part, item.name
		local show = 1 -- rõ tới đâu
		if self.kind == "MocTinh" then
			show = if SOLID[name] then 1 - clear elseif name == "cracks" then glow elseif name == "bloom" then bloom elseif dark > 0.5 then 1 else 0 -- gai và mắt vỡ tan một phát, khói che (Shatter)
		end
		if show < 0.02 or (parked and not SOLID[name]) then
			part:PivotTo(away)
			continue
		end
		part:PivotTo(pivot)
		local see = if FADED[name] then clamp(1 - show, 0.02, FADED[name]) else 1 - show
		if part.Transparency ~= see then
			part.Transparency = see
		end
		if not skip then
			for i, bone in item.bones do
				bone.Transform = out[i] or pose[i]
			end
		end
	end
	for _, s in self.shades do
		s.part.CFrame = parked or toWorld(self, worldOf(self, s.bone) * s.at)
	end
	local e = self.extra
	if e.flames and #e.flames > 0 then
		local burn = parked == nil and dark > 0.5 and (self.ch.eye or 1) > 0.3
		if burn ~= self.burning then
			self.burning = burn
			for _, flame in e.flames do
				flame.Enabled = burn
			end
		end
	end
	if e.core then
		local core, light = e.core, e.coreLight
		local pulse = 0.75 + 0.25 * sin(self.time * 5)
		core.CFrame = parked or self:GetAnchor("Core")
		local a = clamp(self.coreA, 0, 1) * pulse
		core.Transparency = 1 - clamp(a, 0, 1)
		light.Brightness = a * 1.4 -- choáng thì a gần 1: hốc ngực bừng sáng
	end
	if e.shield then
		local s = e.shield
		s.CFrame = pivot * CF(0, self.height * 0.5 - 2, 0)
		s.Transparency = 1 - clamp(self.shieldA.x, 0, 1) * (0.9 + 0.1 * sin(self.time * 7))
	end
end

function Mob.Destroy(self: any)
	table.clear(self.parts)
	self.onStep, self.onImpact = nil, nil
	if self.model then
		self.model:Destroy()
	end
end

-- Dùng cho BossProps (rễ chạy, rễ quấn): đặt dáng tùy ý cho chuỗi xương rễ
function Mob.SetShape(self: any, fn: ((number, number, number, number) -> Vector3)?)
	self.shape = fn
end

-- Chỉ dùng cho kiểm thử ngoài Roblox
BossAnimator._test = { newState = newState, advance = advance, worldOf = worldOf, toWorld = toWorld }

return BossAnimator
