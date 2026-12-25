--!strict
-- Quái Rừng tre: thân mang ảnh nướng (MobSkin), bản gọn tô màu đỉnh cho xa trên 60 stud và máy nhẹ, điều khiển xương bằng code.
-- Mắt là hai khối Neon dẹt nằm sâu trong hốc; vết nứt ác mộng phát sáng đều. Nhịp thở và lúc gồng chỉ đổi MẮT:
-- mỗi lần đổi EmissiveStrength là Roblox dựng lại cụm mesh (đo bằng MicroProfiler), nên chỉ đổi lúc bắt đầu tan.
-- Ý chính để chuyển động không giật và đọc được ngay:
--  * Mọi thứ là hàm liên tục theo thời gian hoặc lò xo tắt dần: không có chỗ nào đổi dáng đột ngột.
--  * Đòn đánh có 3 nhịp, tính từ `seconds` của Act: GỒNG (nén, ngả ra sau, mắt sáng dần) -> BUNG (nhanh, chạm đúng lúc hết
--    `seconds`) -> DƯ CHẤN (rung tắt dần). Mọi dáng gồng/bung của từng loài chỉ là tổ hợp tuyến tính  che*W + st*S + af*A.
--  * Hurt cộng xung vào lò xo nghiêng và lò xo nén-nảy: hai cú liền nhau tự cộng dồn.
--  * Chớp trắng dùng Highlight (đếm giới hạn), không đổi Size, không tạo mesh.
-- Hệ trục mesh: trước -Z, trên +Y. Xương: bone.Transform xoay quanh đầu xương, trục song song mesh.
local MobAnimator = {}

local sin, cos, exp, abs, sqrt, clamp, max, min, pi = math.sin, math.cos, math.exp, math.abs, math.sqrt, math.clamp, math.max, math.min, math.pi
local CF, V3 = CFrame.new, Vector3.new
local euler = CFrame.fromEulerAnglesYXZ
local IDENT = CFrame.identity

export type State = "Spawn" | "Idle" | "Walk" | "Windup" | "Attack" | "Stagger" | "Purify" | "Frozen"

type Fields = {
	kind: string,
	meta: any,
	names: { string },
	N: number,
	I: { [string]: number },
	parent: { number },
	rest: { Vector3 }, -- vị trí đầu xương so với cha (xương gốc: tuyệt đối)
	sgn: { number }, -- dấu của X lúc nghỉ: bên nào của thân
	dirs: { Vector3 },
	T: { CFrame }, -- tư thế cục bộ từng xương
	W: { CFrame }, -- tư thế thế giới (trong hệ mesh), tính lười
	stamp: { number },
	frame: number,
	-- điều khiển từ ngoài
	state: string,
	speed: number,
	cf: CFrame,
	placed: boolean,
	-- thời gian và nhịp
	t: number,
	rt: number,
	ph: number,
	p0: number,
	walkW: number,
	stg: number,
	frozenW: number,
	holdW: number,
	-- đòn đánh
	act: { name: string, D: number, a: number, fired: boolean }?,
	che: number,
	st: number,
	af: number,
	from: { CFrame }?, -- dáng lúc bị gọi Act chồng lên đòn dở, hòa dần sang đòn mới để không giật
	fromT: number,
	onContact: (() -> ())?,
	-- hurt: nghiêng theo hướng đòn (lx, lz) và nén-nảy (sq)
	lx: number, lxv: number, lz: number, lzv: number, sq: number, sqv: number,
	leanAxis: Vector3,
	leanMag: number,
	-- vòng đời
	spawnT: number,
	purifyT: number,
	glow: number,
	glowV: number,
	flashT: number,
	flashCount: number,
	flashClock: number,
	accum: number,
	-- dựng hình
	model: Model?,
	parts: { { part: MeshPart, bones: { Bone | false }, lite: boolean, skin: SurfaceAppearance? } }, -- thân đầy đủ, rồi bản gọn
	eyes: { { part: Part, bone: number, at: CFrame } },
	gone: boolean, -- đang dùng bản gọn vì ở xa
	shades: { { part: BasePart, bone: number, at: CFrame } }, -- khối đổ bóng thay cho thân
	motes: ParticleEmitter?, -- đom đóm lúc thanh tẩy
	skinned: boolean,
	quality: string,
	highlight: Highlight?,
	frozenTint: boolean,
	tint: Color3,
	fadeOn: boolean,
	veilStep: ((any, Camera?, number, (Vector3, Vector3) -> boolean) -> (number, CFrame?))?, -- Veil.step
	height: number,
	radius: number,
	dead: boolean,
}

local Mob = {}
Mob.__index = Mob
export type Mob = typeof(setmetatable({} :: Fields, Mob))

local SPAWN_TIME, PURIFY_TIME, FLASH_TIME = 0.9, 1.2, 0.08
local LOD_FAR, LOD_CALM = 75, 30 -- xa hơn thì hai khung mới tính tư thế một lần; mốc sau cho con đang đứng hoặc đi
local SHINE, SHINE_PURE = 3, 6 -- EmissiveStrength của vết nứt: thường, lúc vỏ vỡ
local WHITE = Color3.new(1, 1, 1)
local LITE_IN, LITE_OUT = 56, 62 -- xa hơn 62 stud dùng bản gọn, về dưới 56 mới trở lại bản đầy đủ
local SHADE = Color3.fromRGB(24, 16, 26)
local PARK = 80 -- mảnh không dùng nằm sau camera: ẩn bằng Transparency thì Roblox dựng lại cả cụm mesh có xương
local ACT_TAIL = 0.95 -- sau lúc trúng chừng này thì mọi dáng đánh đã về không
local BLEND = 0.1 -- giây hòa dáng khi đòn mới chồng lên đòn cũ; dài hơn thì tay roi lệch quá nửa vòng, Lerp đi đường tắt
local OWL_FLY = 5 -- Balance/Mobs.CuMoc.fly: server đặt chân cú cách đất chừng này
local MAX_HIGHLIGHTS = 20
local highlights = 0
local seed = 0
-- giờ chạy giả của mắt: tím ác mộng tối -> sáng, và ấm lên khi được thanh tẩy
local EYE_DIM, EYE_HOT, EYE_PURE = Color3.fromRGB(176, 70, 255), Color3.fromRGB(236, 196, 255), Color3.fromRGB(255, 214, 132)

-- ====================================================================== tiện ích số
local function smooth(a: number, b: number, x: number): number
	local u = clamp((x - a) / (b - a), 0, 1)
	return u * u * (3 - 2 * u)
end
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

-- Nhịp một đòn: D = số giây tới lúc trúng, a = giây đã trôi. Trả về (gồng còn lại, bung, dư chấn).
-- che: 0->1 mượt suốt thời gian gồng, về 0 khi bung. st: 0->1 trong `rel` giây, chạm 1 đúng lúc a = D, giữ rồi thả.
local function envelope(D: number, a: number): (number, number, number)
	local rel = clamp(D * 0.2, 0.06, 0.14)
	-- vào thế nhanh rồi ghì thêm từ từ: nửa đầu đã đọc ra là sắp đánh, nửa sau là lúc để né
	local ch = 0.85 * smooth(0, 0.5 * (D - rel), a) + 0.15 * smooth(0, D - rel, a)
	local rs = smooth(D - rel, D, a)
	local p = a - D
	local fall = if p > 0 then smooth(0.14, 0.62, p) else 0
	local af = if p > 0 then exp(-6.5 * p) * sin(24 * p) else 0
	return ch * (1 - rs), rs * (1 - fall), af
end

-- thời điểm so với lúc trúng (âm: chưa tới). Không có đòn, hoặc đòn bắn xa ("Shoot", không lao người) thì rất xa.
local function sinceHit(self: Mob): number
	local a = self.act
	return if a and a.name ~= "Shoot" then a.a - a.D else -100
end

-- nghiêng theo hướng đòn: xoay quanh trục (lz, 0, -lx); k là phần góc mà xương này gánh
local function lean(self: Mob, k: number): CFrame
	if self.leanMag < 1e-4 then
		return IDENT
	end
	return CFrame.fromAxisAngle(self.leanAxis, self.leanMag * k)
end

-- ====================================================================== dáng từng loài
-- Quy ước góc cho chi buông xuống: rx dương = vung ra trước; rz dương = dạng ra phía +X. Thân: rx dương = ngả ra sau.
local function legSwing(self: Mob, name: string, swing: number, roll: number, extra: number)
	local i = self.I[name]
	self.T[i] = euler(swing + extra, 0, self.sgn[i] * roll)
end

-- giật cục: vẹo nhanh một cái, ghì lại rồi từ từ về; 0 phần lớn thời gian
local function tic(t: number, period: number): number
	local u = t % period
	return smooth(0, 0.18, u) * (1 - smooth(0.6, 1.2, u))
end

-- dời xương theo stud của hình gốc, nhân cỡ thật của loài (meta.scale); advance đặt `size` trước khi gọi pose
local size = 1
local function AT(x: number, y: number, z: number): CFrame
	return CF(x * size, y * size, z * size)
end

local function poseMangTinh(self: Mob)
	local I, T = self.I, self.T
	local w, ph, t = self.walkW, self.ph, self.t
	local ch, st, af, stg = self.che, self.st, self.af, self.stg
	local s, c = sin(ph), cos(ph)
	local hop, crouch = w * max(0, s), w * max(0, -s)
	local bob = (1 - w) * sin(t * 2.3 + self.p0)
	local rattle = (0.05 * ch + 0.03 * stg) * sin(self.rt * 38) + 0.05 * w * max(0, -c) * sin(ph * 2)
	local back = ch - st * 1.1 -- dương: ngả ra sau; âm: húc về trước
	local shiver = sin(self.rt * 43) * 0.02 * ch
	local lx, lz, sq = self.lx, self.lz, self.sq
	local wob = stg * sin(t * 9 + self.p0)
	local leap = sin(smooth(-0.14, 0.12, sinceHit(self)) * pi) -- nhảy bổ tới, đầu cắm xuống
	T[I.Root] = AT(lx * 0.35, hop * 0.34 + bob * 0.03 - crouch * 0.12 - 0.4 * ch + 0.1 * st + leap * 1.1 + sq * 0.18, lz * 0.35 + 0.35 * ch - 1.7 * st)
		* euler(0.12 * crouch - 0.12 * hop + shiver, s * 0.1 * w, wob * 0.25 + c * 0.06 * w)
	T[I.Belly] = lean(self, 0.3) * euler(0.2 * back + 0.07 * bob, 0.05 * bob, 0)
	T[I.Chest] = AT(0, sq * 0.16, 0) * lean(self, 0.35) * euler(0.22 * back + 0.05 * hop, 0, wob * 0.15)
	local look = sin(t * 0.8 + self.p0) * 0.25 * (1 - w) * (1 - ch)
	T[I.Head] = AT(0, sq * 0.2, 0) * lean(self, 0.35) * euler(0.4 * back - 0.1 * hop + 0.25 * stg * sin(t * 7) + 0.3 * af, look + 0.4 * stg * sin(t * 5), 0.16 * tic(t + self.p0, 5.3) * (1 - ch))
	T[I.Tip] = AT(0, sq * 0.1, 0) * euler(-0.45 * back + 0.16 * sin(t * 3.1 + self.p0) + 0.5 * af, 0, 0.12 * sin(t * 2.7))
	local flare = 0.1 + 0.45 * ch + 0.7 * st + 0.3 * sin(ph * 2) * w
	T[I.Sheath1] = AT(0, 0.05 * ch + 0.02 * bob, 0) * euler(-0.4 * flare + 0.4 * af + rattle, 0.6 * rattle, 0)
	T[I.Sheath2] = AT(0, 0.08 * ch + 0.035 * bob, 0) * euler(-flare * 0.35 + 0.5 * af - rattle, 0, 0.8 * rattle)
	T[I.Sheath3] = AT(0, 0.05 * ch, 0) * euler(-flare * 0.3 + 0.6 * af + 0.04 * sin(t * 3.4) + rattle, -rattle, 0)
	legSwing(self, "LegFL", s * 0.8 * w, 0.06 + 0.4 * ch, -0.35 * st)
	legSwing(self, "LegBR", s * 0.8 * w, 0.06 + 0.4 * ch, 0.25 * st)
	legSwing(self, "LegFR", -s * 0.8 * w, 0.06 + 0.4 * ch, -0.35 * st)
	legSwing(self, "LegBL", -s * 0.8 * w, 0.06 + 0.4 * ch, 0.25 * st)
	for _, name in { "ArmL", "ArmR" } do
		local i = I[name]
		local g = self.sgn[i]
		T[i] = euler(-s * 0.5 * w * g - 0.5 * ch + 1.5 * st + 0.3 * af, 0, g * (0.25 + 1.2 * ch - 0.5 * st) + g * 0.1 * sin(t * 3 + self.p0) * (1 - w))
	end
end

local function poseCuMoc(self: Mob)
	local I, T = self.I, self.T
	local w, ph, t = self.walkW, self.ph, self.t
	local ch, st, af, stg = self.che, self.st, self.af, self.stg
	local calm = clamp(ch + st, 0, 1)
	local amp = 1 - 0.9 * calm
	local fl = sin(ph) * amp
	local lx, lz, sq = self.lx, self.lz, self.sq
	local pitch = 0.5 * ch - 1.05 * st - 0.22 * w -- dương: ngả ra sau; âm: bổ nhào
	local hover = sin(t * 1.6 + self.p0) * 0.1
	-- thân đang ở độ cao bay: cắm xuống ngang tầm rồng đúng lúc trúng, lướt là là rồi vút lên
	local p = sinceHit(self)
	local dive = smooth(-0.2, 0.05, p) * (1 - smooth(0.32, 0.9, p))
	local flutter = stg * 0.7 * sin(self.rt * 22)
	T[I.Root] = AT(lx * 0.4, hover - 0.14 * fl + 0.7 * ch - 4.8 / size * dive + sq * 0.2, lz * 0.4 + 0.6 * ch - 1.6 * st)
		* euler(pitch + 0.06 * sin(ph - 1), 0.1 * sin(t * 0.9) * (1 - calm), stg * 0.5 * sin(t * 8 + self.p0) + 0.03 * fl)
	T[I.Body] = lean(self, 0.8) * euler(0.12 * af, 0, 0)
	T[I.Head] = lean(self, 0.4) * euler(-0.55 * pitch + 0.1 * sin(t * 1.1) - 0.25 * ch + 0.3 * af, sin(t * 0.7 + self.p0) * 0.35 * (1 - calm) + 0.5 * stg * sin(t * 6), 0.42 * tic(t + self.p0, 4.1) * (1 - calm))
	T[I.Beak] = euler(0.3 * ch + 0.55 * st, 0, 0)
	for _, name in { "WingL", "WingR" } do
		local i1, i2, i3 = I[name .. "1"], I[name .. "2"], I[name .. "3"]
		local g = self.sgn[i1]
		local droop = -0.12
		T[i1] = euler(0, -g * (1.2 * st + 0.08 * w), g * (0.5 * fl + 0.95 * ch + droop - 0.15 * st + 0.35 * af + 0.7 * flutter))
		T[i2] = euler(0, -g * 0.55 * st, g * (0.5 * amp * sin(ph - 0.8) + 0.5 * ch - 0.2 * st + 0.3 * af + 0.5 * flutter))
		T[i3] = euler(0, -g * 0.4 * st, g * (0.55 * amp * sin(ph - 1.6) + 0.3 * ch - 0.1 * st + 0.45 * af))
	end
	T[I.Tail1] = euler(0.25 * fl - 0.35 * st + 0.1 * w, 0, 0)
	T[I.Tail2] = euler(0.3 * amp * sin(ph - 0.9) - 0.2 * st, 0.1 * sin(t * 1.3), 0)
	T[I.FootL] = euler(-0.2 * (1 - st) + 0.9 * st, 0, self.sgn[I.FootL] * (0.1 + 0.4 * ch))
	T[I.FootR] = euler(-0.2 * (1 - st) + 0.9 * st, 0, self.sgn[I.FootR] * (0.1 + 0.4 * ch))
	for _, name in { "EarL", "EarR" } do
		local i = I[name]
		T[i] = euler(0.6 * ch + 0.5 * st, 0, self.sgn[i] * (0.06 * sin(t * 3.3 + i) + 0.1 * af + 0.05 * ch * sin(self.rt * 41 + i)))
	end
end

local function poseTreGay(self: Mob)
	local I, T = self.I, self.T
	local w, ph, t = self.walkW, self.ph, self.t
	local ch, st, af, stg = self.che, self.st, self.af, self.stg
	local a = self.act
	local lx, lz, sq = self.lx, self.lz, self.sq
	-- đoạn xa tay vung trễ hơn đoạn gần: đầu roi chạm đúng lúc, gốc tay đã xong sớm hơn một chút
	local D = if a then a.D else 1
	local aa = if a then a.a else 0
	local _, st1, af1 = envelope(D, aa + 0.09)
	local _, st2, af2 = envelope(D, aa + 0.045)
	local wob = stg * sin(t * 8 + self.p0)
	local sway = sin(t * 1.3 + self.p0)
	local snap = tic(t + self.p0, 4.7) * (1 - ch) * (1 - st)
	local limp = 0.12 * w * max(0, sin(ph))
	T[I.Root] = AT(lx * 0.4, -0.12 * ch - 0.15 * w * abs(sin(ph)) + sq * 0.3 + 0.1 * st, lz * 0.4 + 0.4 * ch - 1.1 * st)
		* euler(0.05 * w + 0.12 * ch - 0.1 * st, 0.18 * sin(ph) * w, 0.1 * sin(ph) * w + limp + wob * 0.2)
	T[I.Spine] = lean(self, 0.25) * euler(-0.08 * w + 0.25 * ch - 0.15 * st + 0.03 * sway, 0.25 * ch - 0.2 * st - 0.12 * sin(ph) * w, 0)
	T[I.Chest] = AT(0, sq * 0.2 + 0.05 * sin(t * 1.9), -0.04 * sin(t * 1.9)) * lean(self, 0.35) * euler(-0.05 * w + 0.2 * ch - 0.2 * st + 0.04 * sway, 0.45 * ch - 0.7 * st + 0.15 * af - 0.1 * sin(ph) * w, 0.04 * sway + wob * 0.15)
	T[I.Neck] = lean(self, 0.2) * euler(-0.12 * ch + 0.05 * st, 0, 0.24 * snap)
	T[I.Head] = AT(0, sq * 0.2, 0) * lean(self, 0.2) * euler(-0.16 + 0.3 * ch - 0.2 * st + 0.15 * stg * sin(t * 6) + 0.15 * af, sin(t * 0.7 + self.p0) * 0.3 * (1 - w) * (1 - ch) + 0.4 * stg * sin(t * 5), 0.10 + 0.05 * sway + 0.38 * snap)
	T[I.Crest] = euler(-0.3 * (ch - st) + 0.2 * sin(t * 2.6 + self.p0) + 0.5 * af, 0, 0)
	for _, side in { "L", "R" } do
		local i1, i2, i3 = I["Arm" .. side .. "1"], I["Arm" .. side .. "2"], I["Arm" .. side .. "3"]
		local g = self.sgn[i1]
		if g < 0 then -- tay quất (bên -X): giơ cao ra sau rồi vạch thẳng về trước
			local reach = 0.75 * st1 + 0.15 * af1 -- dây ác mộng giãn ra: roi vươn dài đúng lúc trúng
			T[i1] = euler(-2.35 * ch + 1.55 * st1 + 0.2 * af1 - 0.2 * sin(ph) * w + 0.04 * sway, 0, g * (0.05 + 0.1 * ch))
			T[i2] = CF(self.rest[i2] * reach) * euler(-0.8 * ch - 0.1 * st2 + 0.3 * af2, 0, 0)
			T[i3] = CF(self.rest[i3] * reach) * euler(-0.5 * ch + 0.45 * af, 0, 0)
		else -- tay kia giơ lên giữ thăng bằng, vung nhẹ theo bước chân
			T[i1] = euler(0.25 * sin(ph) * w - 0.95 * ch + 0.7 * st + 0.04 * sway, 0, g * (0.05 + 0.35 * ch))
			T[i2] = euler(-0.15 - 0.4 * ch - 0.2 * w + 0.2 * af, 0, 0)
			T[i3] = euler(0.15 * sin(ph - 0.6) * w + 0.3 * af, 0, 0)
		end
	end
	for _, side in { "L", "R" } do
		local i1, i2 = I["Leg" .. side .. "1"], I["Leg" .. side .. "2"]
		local g = self.sgn[i1]
		local ph2 = ph + (if g > 0 then 0 else pi)
		T[i1] = euler(0.7 * sin(ph2) * w - 0.35 * ch + 0.15 * st, 0, g * (0.05 + 0.18 * ch))
		T[i2] = euler(-w * (0.4 + 0.45 * sin(ph2 + 1.3)) + 0.7 * ch - 0.3 * st, 0, 0)
	end
end

local UNCURL = -0.5 -- mỗi đốt đuôi duỗi ra chừng này khi quật
local function poseTreTramDot(self: Mob)
	local I, T = self.I, self.T
	local w, ph, t = self.walkW, self.ph, self.t
	local ch, st, af, stg = self.che, self.st, self.af, self.stg
	local a = self.act
	local lx, lz, sq = self.lx, self.lz, self.sq
	local slam = a ~= nil and (a.name == "Slam" or a.name == "Shoot")
	-- quật tròn: cuộn chặt lấy đà, rồi quay một vòng, đuôi bung khỏi cuộn quét rộng dẫn đầu vòng gai
	local spin, bump = 0, 0
	if a and not slam then
		local u = (sinceHit(self) + 0.2) / 0.85
		spin = 2 * pi * smooth(0, 1, u)
		bump = smooth(0, 0.3, u) * (1 - smooth(0.55, 1, u))
	end
	local lt = if slam then st else bump
	local spawnGap = (1 - smooth(0, 1, self.spawnT / SPAWN_TIME)) * 0.5
	-- tách đốt khi gồng, "khắc nhập" lại khi bung
	local gap = 0.38 * ch + spawnGap + 0.18 * stg
	local jitter = 0.012 * ch
	local function node(i: number, k: number, rx: number, ry: number, rz: number)
		local d = self.dirs[i]
		local off = d * (self.rest[i].Magnitude * gap)
		local j = sin(self.rt * 47 + k * 1.7) * jitter
		T[i] = CF(off.X, off.Y, off.Z) * euler(rx + j, ry, rz + j)
	end
	T[I.Root] = AT(lx * 0.4, 0.5 * ch + sq * 0.3 - 0.25 * st, lz * 0.4) * euler(0, spin - 0.55 * ch, 0.02 * sin(t * 0.8))
	local wave = 1.4 + 0.5 * w
	for k = 1, 6 do
		local i = I["Spine" .. k]
		local s1 = sin(t * wave - k * 0.5)
		local rx = 0.05 * s1 * (1 + w) + 0.11 * ch - 0.1 * lt * (if slam then 3 else 1) + 0.035 * af * k * 0.3
		local rz = 0.05 * sin(t * 0.9 - k * 0.45 + self.p0) + 0.1 * sin(ph - k * 0.6) * w + stg * 0.12 * sin(t * 6 - k)
		node(i, k, rx, -0.07 * ch, rz)
		if k == 1 then
			T[i] = T[i] * lean(self, 0.25) -- lực đánh nghiêng cả cột
		end
	end
	node(I.Neck, 7, -0.1 * ch + 0.05 * sin(t * 1.1), 0, 0)
	T[I.Head] = lean(self, 0.3) * euler(-0.1 + 0.22 * ch - 0.25 * st + 0.3 * af + 0.2 * stg * sin(t * 5), sin(t * 0.6 + self.p0) * 0.35 * (1 - ch) * (1 - bump), 0.14 * tic(t + self.p0, 6.1) * (1 - ch) * (1 - bump))
	T[I.Mane1] = AT(0, 0.5 * ch, 0) * euler(0.05 * sin(t * 2 + 1) + 0.3 * af - 0.3 * ch + 0.3 * st + 0.03 * ch * sin(self.rt * 44), 0, 0.02 * ch * sin(self.rt * 37)) -- mang xòe dựng lên khi dọa
	T[I.Mane2] = euler(0.12 * sin(t * 2.2) + 0.5 * af, 0, 0)
	for k = 1, 10 do
		local i = I["Tail" .. k]
		local ry = 0.07 * sin(t * 0.8 - k * 0.4) + 0.22 * sin(ph - k * 0.5) * w + UNCURL * bump - 0.06 * UNCURL * ch
		node(i, 10 + k, 0, ry + 0.03 * af * sin(k), 0)
	end
	for _, side in { "L", "R" } do
		local i1, i2, i3 = I["Arm" .. side .. "1"], I["Arm" .. side .. "2"], I["Arm" .. side .. "3"]
		local g = self.sgn[i1]
		local spread = 0.85 * ch + 1.3 * bump + 0.5 * st
		T[i1] = euler(0.1 * sin(t * 1.2 + g) - 0.4 * st * (if slam then -1 else 0), 0, g * (0.08 + spread + 0.05 * sin(t * 1.5 + g)) - g * 0.1 * af)
		T[i2] = euler(-0.15 - 0.5 * ch + 0.5 * st + 0.2 * af, 0, g * (0.4 * ch + 0.15 * bump))
		T[i3] = euler(0.1 * sin(t * 2 + g * 2) + 0.35 * ch - 0.2 * st, 0, 0)
	end
end

local KINDS: { [string]: any } = {
	MangTinh = { pose = poseMangTinh, walk = 4.5, rate = function(s: number) return 3 + s * 1.0 end },
	CuMoc = { pose = poseCuMoc, walk = 7, rate = function(s: number) return 10 + s * 0.4 end },
	TreGay = { pose = poseTreGay, walk = 4, rate = function(s: number) return 2.6 + s * 0.9 end },
	TreTramDot = { pose = poseTreTramDot, walk = 3, rate = function(s: number) return 1.4 + s * 0.3 end },
}

-- ====================================================================== trạng thái
local function newState(kind: string, bones: { any }, meta: any): Mob
	local def = KINDS[kind]
	assert(def, "MobAnimator: không biết loài " .. kind)
	seed += 1
	local n = #bones
	local self = setmetatable({
		kind = kind,
		meta = meta,
		names = {},
		N = n,
		I = {},
		parent = {},
		rest = {},
		sgn = {},
		dirs = {},
		T = table.create(n, IDENT),
		W = table.create(n, IDENT),
		stamp = table.create(n, -1),
		frame = math.random(0, 1), -- lệch nhau để các con không cùng tính một khung
		state = "Idle",
		speed = 0,
		cf = IDENT,
		placed = false,
		t = 0,
		rt = 0,
		ph = seed * 2.399963 % (2 * pi),
		p0 = seed * 2.399963 % (2 * pi),
		walkW = 0,
		stg = 0,
		frozenW = 0,
		holdW = 0,
		act = nil,
		che = 0,
		st = 0,
		af = 0,
		from = nil,
		fromT = 0,
		onContact = nil,
		lx = 0, lxv = 0, lz = 0, lzv = 0, sq = 0, sqv = 0,
		leanAxis = V3(1, 0, 0),
		leanMag = 0,
		spawnT = SPAWN_TIME,
		purifyT = -1,
		glow = 0.3,
		glowV = 0,
		flashT = 0,
		flashCount = 0,
		flashClock = 0,
		accum = 0,
		model = nil,
		parts = {},
		eyes = {},
		skinned = false,
		quality = "High",
		highlight = nil,
		gone = false,
		shades = {},
		motes = nil,
		frozenTint = false,
		tint = Color3.new(1, 1, 1),
		fadeOn = false,
		height = meta and meta.height or 3,
		radius = meta and meta.radius or 1,
		dead = false,
	} :: Fields, Mob)
	for i, b in bones do
		local p = if b.parent > 0 then bones[b.parent].pos else nil
		local pos = V3(b.pos[1], b.pos[2], b.pos[3])
		self.names[i] = b.name
		self.I[b.name] = i
		self.parent[i] = b.parent
		self.rest[i] = if p then pos - V3(p[1], p[2], p[3]) else pos
		self.sgn[i] = if pos.X > 0.05 then 1 elseif pos.X < -0.05 then -1 else 1
		self.dirs[i] = if self.rest[i].Magnitude > 1e-4 then self.rest[i].Unit else V3(0, 1, 0)
	end
	return self
end

local function advance(self: Mob, dt: number)
	local def = KINDS[self.kind]
	self.frame += 1
	self.rt += dt
	local state = self.state
	-- đóng băng: đồng hồ chậm gần như dừng, chỉ còn run
	local fk = 1 - exp(-20 * dt)
	self.frozenW += ((if state == "Frozen" then 1 else 0) - self.frozenW) * fk
	local td = dt * (1 - 0.97 * self.frozenW)
	self.t += td
	local moving = state == "Walk" or (self.speed > 0.2 and state ~= "Stagger" and state ~= "Purify" and state ~= "Frozen" and state ~= "Spawn")
	local sp = if moving then max(self.speed, if state == "Walk" then def.walk else 0) else 0
	self.walkW += ((if moving then 1 else 0) - self.walkW) * (1 - exp(-7 * dt))
	self.ph += td * def.rate(sp)
	self.stg += ((if state == "Stagger" then 1 else 0) - self.stg) * (1 - exp(-12 * dt))
	self.holdW += ((if state == "Windup" and not self.act then 0.9 else 0) - self.holdW) * (1 - exp(-5 * dt))
	-- đòn đánh
	local ch, st, af = self.holdW, 0, 0
	local a = self.act
	if a then
		a.a += td
		if not a.fired and a.a >= a.D then
			a.fired = true
			local cb = self.onContact
			if cb then
				cb()
			end
		end
		local c2, s2, f2 = envelope(a.D, a.a)
		ch, st, af = max(ch, c2), s2, f2
		if a.a > a.D + ACT_TAIL then
			self.act = nil
		end
	end
	self.che, self.st, self.af = ch, st, af
	-- hurt: ba lò xo tắt dần; bật lại và nảy
	local ax, bx, cx, dx = coef(17, 0.32, td)
	local x0, v0 = self.lx, self.lxv
	self.lx, self.lxv = x0 * ax + v0 * bx, x0 * cx + v0 * dx
	x0, v0 = self.lz, self.lzv
	self.lz, self.lzv = x0 * ax + v0 * bx, x0 * cx + v0 * dx
	x0, v0 = self.sq, self.sqv
	self.sq, self.sqv = x0 * ax + v0 * bx, x0 * cx + v0 * dx
	local mag = sqrt(self.lx * self.lx + self.lz * self.lz)
	self.leanMag = mag
	if mag > 1e-4 then
		self.leanAxis = V3(self.lz, 0, -self.lx).Unit
	end
	-- vòng đời
	if self.spawnT < SPAWN_TIME then
		self.spawnT += td
	end
	if self.purifyT >= 0 then
		self.purifyT = min(self.purifyT + td, PURIFY_TIME)
	end
	-- mắt: sáng dần khi gồng, bùng lên lúc trúng, tối khi choáng hoặc đóng băng
	local target = 0.3 + 0.7 * max(ch, st) + 0.15 * sin(self.rt * 2 + self.p0)
	if state == "Stagger" then
		target = 0.12 + 0.1 * sin(self.rt * 14)
	elseif state == "Frozen" then
		target = 0.08
	elseif self.purifyT >= 0 then
		target = 0.55 + 0.45 * smooth(0.25, 0.6, self.purifyT)
	elseif self.spawnT < SPAWN_TIME then
		target = 0.2 + 0.8 * smooth(0.5, 0.95, self.spawnT / SPAWN_TIME)
	end
	self.glow += (target - self.glow) * (1 - exp(-(if target > self.glow then 16 else 7) * dt))
	if self.flashT > 0 then
		self.flashT -= dt
	end
	size = self.meta.scale
	def.pose(self)
	local from = self.from
	if from then
		self.fromT += td
		local k = smooth(0, BLEND, self.fromT)
		for i, cf in from do
			self.T[i] = cf:Lerp(self.T[i], k)
		end
		if k >= 1 then
			self.from = nil
		end
	end
	-- lông mày: sập xuống khi gồng, trễ ra khi choáng
	for _, name in { "BrowL", "BrowR" } do
		local i = self.I[name]
		self.T[i] = CF(0, -self.height * 0.008 * ch, 0) * euler(0, 0, self.sgn[i] * (0.16 * ch - 0.3 * self.stg))
	end
	-- thanh tẩy: rướn lên, người chùng xuống rồi nhẹ bẫng trôi khỏi mặt đất
	if self.purifyT >= 0 then
		local p = self.purifyT
		self.T[1] = CF(0, self.height * (0.05 * smooth(0, 0.25, p) + 0.12 * smooth(0.4, 1.2, p)), 0) * self.T[1]
	end
end

-- đặt mesh theo gốc model (bản thử ngoài Roblox thay hàm này vì lune không có PivotTo)
local place = function(part: MeshPart, cf: CFrame)
	part:PivotTo(cf)
end

-- thế giới của xương i trong hệ mesh (nhớ trong khung hiện tại)
local function world(self: Mob, i: number): CFrame
	if self.stamp[i] == self.frame then
		return self.W[i]
	end
	local p = self.parent[i]
	local local_ = CF(self.rest[i]) * self.T[i]
	local w = if p > 0 then world(self, p) * local_ else local_
	self.W[i] = w
	self.stamp[i] = self.frame
	return w
end

-- gốc đặt mesh: bàn chân (có trồi lên từ đất và nghiêng lúc xuất hiện)
local function pivotOf(self: Mob): CFrame
	local cf = self.cf
	if self.spawnT < SPAWN_TIME then
		local u = self.spawnT / SPAWN_TIME
		local e = smooth(0, 1, u)
		local pop = sin(smooth(0.55, 1, u) * pi) * 0.05 * self.height
		cf = cf * CF(0, -(1 - e) * (self.height * 1.05 + (if self.kind == "CuMoc" then OWL_FLY else 0)) + pop, 0) * euler(0, (1 - e) * 1.4, 0)
	end
	return cf
end

-- ====================================================================== dựng
local deps: any = nil
local function modules(): any
	if deps then
		return deps
	end
	local Shared = game:GetService("ReplicatedStorage"):WaitForChild("DBB")
	return { loader = (require :: any)(Shared:WaitForChild("MeshLoader")), data = Shared:WaitForChild("MeshData"), veil = require(script.Parent.Veil), skin = require(script.Parent.MobSkin) }
end

-- Biến thể màu: MeshPart.Color nhân với màu đỉnh, nên đổi màu mà không phải dựng thêm mesh nào.
-- 0 = gốc, 1 = xanh lạnh, 2 = tím ác mộng (màu tre khô lẫn vào nền lá)
local TINTS: { Color3 } = { Color3.fromRGB(150, 235, 225), Color3.fromRGB(222, 176, 255) }
local FROZEN, GHOST = Color3.fromRGB(140, 205, 255), Color3.fromRGB(150, 96, 255)

-- nhuộm cả con: thân có ảnh thì nhuộm qua SurfaceAppearance, không thì qua màu mảnh
local function dye(self: Mob, color: Color3)
	for _, item in self.parts do
		item.part.Color = color
		if item.skin then
			item.skin.Color = color
		end
	end
end

-- Mỗi con chỉ một khối bầu dục đơn giản nằm trong thân đổ bóng (tinh anh hai: thân và đầu bờm); thân 7.000 tam giác mà đổ bóng
-- thì cả khu tốn hơn triệu tam giác. Cỡ ngang, cao, dày theo hình gốc, nhân meta.scale.
local SHADES: { [string]: { { bone: string, size: Vector3, back: number? } } } = {
	MangTinh = { { bone = "Chest", size = V3(1.5, 1.7, 1.5) } },
	CuMoc = { { bone = "Body", size = V3(1.3, 1.6, 1.2) } },
	TreGay = { { bone = "Chest", size = V3(1, 2.4, 0.45), back = 0.4 } },
	TreTramDot = { { bone = "Spine3", size = V3(2, 9, 2) }, { bone = "Head", size = V3(2, 2.2, 2) } },
}
local function shade(self: Mob, model: Model, bone: string, dims: Vector3, back: number)
	local part = Instance.new("Part")
	part.Name = "shade"
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, true
	part.Size = dims
	part.Color = SHADE
	part.CFrame = CF(0, -5000, 0)
	local ball = Instance.new("SpecialMesh")
	ball.MeshType = Enum.MeshType.Sphere
	ball.Parent = part
	part.Parent = model
	self.shades[#self.shades + 1] = { part = part, bone = self.I[bone], at = CF(0, 0, back) }
end

-- vỏ ác mộng nứt ra thì đom đóm bay lên: một nguồn hạt đứng yên, chỉ phun lúc thanh tẩy
local function fireflies(self: Mob, model: Model): ParticleEmitter
	local box = Instance.new("Part")
	box.Name = "motes"
	box.Anchored, box.CanCollide, box.CanQuery, box.CanTouch, box.CastShadow = true, false, false, false, false
	box.Transparency = 1
	box.Size = V3(self.radius * 1.4, self.height * 0.8, self.radius * 1.4)
	box.CFrame = CF(0, -5000, 0)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Rate = 0
	e.Lifetime = NumberRange.new(0.9, 2)
	e.Speed = NumberRange.new(1, 4)
	e.SpreadAngle = Vector2.new(50, 50)
	e.Acceleration = V3(0, 2.5, 0)
	e.Drag = 1.6
	e.LightEmission = 0.75
	e.Color = ColorSequence.new(Color3.fromRGB(255, 232, 150), Color3.fromRGB(150, 210, 90))
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.15, 0.38), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.6, 0.3), NumberSequenceKeypoint.new(1, 1) })
	e.Parent = box
	box.Parent = model
	return e
end

function MobAnimator.new(kind: string, parent: Instance, quality: string, variant: number?): Mob
	local m = modules()
	local data = (require :: any)(m.data:WaitForChild("Mob" .. kind))
	local self = newState(kind, data.bones, data.meta)
	self.quality = quality
	self.veilStep = m.veil.step
	local model = Instance.new("Model")
	model.Name = kind
	self.model = model
	self.tint = TINTS[variant or 0] or WHITE
	-- máy nhẹ: chỉ bản gọn. Còn lại: bản đầy đủ mang ảnh nướng; không dựng được ảnh thì chính mesh đó có sẵn màu đỉnh
	local names = if quality == "Light" or quality == "Potato" then { "lite" } else { "mesh", "lite" }
	for _, name in names do
		local ok, result = pcall(m.loader.create, data, name)
		if not ok then
			if #self.parts == 0 and name == "lite" then
				model:Destroy()
				error(`MobAnimator: không dựng được {kind}: {result}`)
			end
			warn(`MobAnimator: không dựng được {name} của {kind}: {result}`)
			continue
		end
		local mp = result :: MeshPart
		mp.Name = if name == "mesh" then "body" else "lite"
		mp.CastShadow = false -- xem SHADES
		local bones: { Bone | false } = table.create(self.N, false)
		local found = 0
		for _, item in mp:GetDescendants() do
			if item:IsA("Bone") and self.I[item.Name] then
				bones[self.I[item.Name]] = item
				found += 1
			end
		end
		mp.Parent = model
		if #self.parts == 0 then
			model.PrimaryPart = mp
			self.skinned = found >= self.N
		end
		local item = { part = mp, bones = bones, lite = name == "lite", skin = nil :: SurfaceAppearance? }
		self.parts[#self.parts + 1] = item
		if name == "mesh" and m.skin then
			-- ảnh chưa về thì thân mang màu đỉnh: gắn ColorMap chưa tải xong là cả con hiện thành khối nhạt
			task.spawn(function()
				local skin = m.skin.get(data.meta.skin)
				if skin and not self.dead then
					skin.Color = mp.Color
					skin.EmissiveStrength = if self.fadeOn then SHINE_PURE else SHINE
					skin.EmissiveTint = if self.fadeOn then EYE_PURE else WHITE
					skin.Parent = mp
					item.skin = skin
				end
			end)
		end
	end
	dye(self, self.tint)
	for _, e in data.meta.eyes do
		local eye = Instance.new("Part")
		eye.Name = "eye"
		eye.Material = Enum.Material.Neon
		eye.Anchored, eye.CanCollide, eye.CanQuery, eye.CanTouch, eye.CastShadow = true, false, false, false, false
		eye.Size = V3(e.size[1], e.size[2], e.size[3])
		eye.Color = EYE_DIM
		local ball = Instance.new("SpecialMesh") -- Shape Ball luôn tròn, không dẹt thành khe mắt được
		ball.MeshType = Enum.MeshType.Sphere
		ball.Parent = eye
		eye.Parent = model
		self.eyes[#self.eyes + 1] = { part = eye, bone = self.I[e.bone], at = CF(e.pos[1], e.pos[2], e.pos[3]) * euler(0, 0, math.rad(e.tilt)) }
	end
	if #self.parts > 1 then
		for _, s in SHADES[kind] do
			shade(self, model, s.bone, s.size * data.meta.scale, (s.back or 0) * data.meta.scale) -- back: lùi ra sau, khỏi che tim tím
		end
	end
	-- chưa có chỗ đứng thì giấu dưới đất
	for _, item in self.parts do
		place(item.part, CF(0, -5000, 0))
	end
	for _, e in self.eyes do
		e.part.CFrame = CF(0, -5000, 0)
	end
	self.gone = #self.parts == 1
	model.Parent = parent
	return self
end

-- ====================================================================== API
function Mob.SetPose(self: Mob, cf: CFrame)
	if finite(cf.Position) and finite(cf.LookVector) then
		self.cf = cf
		self.placed = true
	end
end

function Mob.SetState(self: Mob, state: string)
	if state == self.state then
		return
	end
	local old = self.state
	self.state = state
	if state ~= "Purify" then
		self.purifyT = -1 -- con lấy lại từ kho (MobView) đã tan một lần: không xóa thì nó sống lại mà vô hình
	end
	if state == "Spawn" then
		self.spawnT = 0
	elseif state == "Purify" then
		self.purifyT = 0
		self.act = nil
		if self.quality ~= "Potato" and not self.motes then
			self.motes = fireflies(self, self.model :: Model) -- chỉ con nào bị hạ mới tốn thêm khối này
		end
		local motes = self.motes
		if motes and self.placed then
			(motes.Parent :: BasePart).CFrame = self.cf * CF(0, self.height * 0.5, 0)
			motes:Emit(math.floor((if self.quality == "High" then 26 else 14) * sqrt(self.height / 4)))
		end
	elseif state == "Attack" and not self.act and old ~= "Attack" then
		self:Act("Attack", 0.12)
	end
end

function Mob.SetSpeed(self: Mob, studsPerSecond: number)
	if studsPerSecond == studsPerSecond then
		self.speed = clamp(studsPerSecond, 0, 80)
	end
end

-- Gồng rồi ra đòn: chạm đúng lúc `seconds` trôi hết. Gọi lại giữa chừng thì làm lại từ đầu.
function Mob.Act(self: Mob, act: string, seconds: number)
	if self.purifyT >= 0 or seconds ~= seconds then
		return
	end
	if self.act then
		self.from, self.fromT = table.clone(self.T), 0
	end
	self.act = { name = act, D = max(seconds, 0.12), a = 0, fired = false }
end

-- direction: hướng đòn (thế giới), strength 0..1
function Mob.Hurt(self: Mob, direction: Vector3, strength: number)
	if not finite(direction) or strength ~= strength then
		return
	end
	strength = clamp(strength, 0, 1)
	local d = self.cf:VectorToObjectSpace(direction)
	local h = V3(d.X, 0, d.Z)
	if h.Magnitude < 1e-3 then
		h = V3(0, 0, -1) -- đòn từ trên xuống: nghiêng về trước
	end
	h = h.Unit
	self.lx += h.X * strength * 0.27
	self.lz += h.Z * strength * 0.27
	self.lxv += h.X * strength * 11
	self.lzv += h.Z * strength * 11
	self.sq -= strength * 0.25
	self.sqv -= strength * 5
end

local function highlightFor(self: Mob): Highlight?
	if self.highlight then
		return self.highlight
	end
	if highlights >= MAX_HIGHLIGHTS or not self.model then
		return nil
	end
	local ok, h = pcall(function()
		local x = Instance.new("Highlight")
		x.FillColor = Color3.new(1, 1, 1)
		x.OutlineTransparency = 1
		x.DepthMode = Enum.HighlightDepthMode.Occluded
		x.Enabled = false
		x.Parent = self.model
		return x
	end)
	if not ok then
		return nil
	end
	highlights += 1
	self.highlight = h :: Highlight
	return self.highlight
end

-- strength 0..1: 1 = đòn nặng (trắng gần kín), nhỏ = nhịp phun (chỉ ửng lên, không che mặt quái)
function Mob.Flash(self: Mob, strength: number?)
	local k = if strength and strength == strength then clamp(strength, 0, 1) else 1
	-- giảm hiệu ứng: tối đa 3 lần mỗi giây
	local reduced = false
	pcall(function()
		local lp = game:GetService("Players").LocalPlayer
		reduced = lp ~= nil and lp:GetAttribute("ReducedEffects") == true
	end)
	if reduced then
		if self.rt - self.flashClock > 1 then
			self.flashClock, self.flashCount = self.rt, 0
		end
		if self.flashCount >= 3 then
			return
		end
		self.flashCount += 1
	end
	self.flashT = FLASH_TIME * (0.6 + 0.4 * k)
	local body = self.parts[if self.gone then #self.parts else 1]
	local h = highlightFor(self)
	if h and body then
		h.Adornee = body.part
		h.FillTransparency = 1 - 0.85 * k
		h.Enabled = true
	elseif body and k >= 0.5 then
		body.part.Material = Enum.Material.Neon -- không còn Highlight: sáng bằng chất liệu
	end
end

function Mob.GetAnchor(self: Mob, name: string): CFrame
	local a = self.meta.anchors[name] or self.meta.anchors.Center
	local i = self.I[a.bone]
	local p = a.pos
	return pivotOf(self) * world(self, i) * CF(p[1], p[2], p[3])
end

-- màu và độ trong của mắt lúc này
local function eyeLook(self: Mob): (Color3, number)
	local g = clamp(self.glow, 0, 1)
	local pu = self.purifyT
	local color = EYE_DIM:Lerp(EYE_HOT, g)
	if pu >= 0 then
		color = color:Lerp(EYE_PURE, smooth(0.2, 0.55, pu))
	end
	return color, clamp(0.45 - g * 0.45 + (if pu >= 0 then smooth(0.88, 1.2, pu) else 0), 0, 1)
end

-- Đường nhìn từ mắt tới đầu người chơi có cắt thân không (thân là trụ từ chân tới đầu, theo dáng đang nghiêng)
function Mob.Covers(self: Mob, eye: Vector3, head: Vector3): boolean
	local foot = self.cf.Position
	local axis = (self:GetAnchor("Head") :: CFrame).Position + V3(0, 1.5, 0) - foot
	local count = math.max(2, math.floor((head - eye).Magnitude / 1.5))
	for i = 0, count do
		local p = eye:Lerp(head, i / count) - foot
		if (p - axis * clamp(p:Dot(axis) / math.max(axis:Dot(axis), 1e-6), 0, 1)).Magnitude < self.radius then
			return true
		end
	end
	return false
end

-- đẩy tư thế lên xương, vết sáng và mắt; bản gọn làm vỏ tím bong ra khi thanh tẩy
local function present(self: Mob, dt: number)
	local pivot = pivotOf(self)
	local pu = self.purifyT
	local fading = pu >= 0
	local camera = (workspace :: any).CurrentCamera
	local clear, parked = 0, nil :: CFrame?
	-- che mặt người chơi chỉ xảy ra khi camera ở gần: xa thì khỏi tính
	local close = camera ~= nil and (camera.CFrame.Position - self.cf.Position).Magnitude < 45
	if self.veilStep and not fading and (close or ((self :: any).veil or 0) > 0) then
		clear, parked = self.veilStep(self, camera, dt, function(eye: Vector3, head: Vector3): boolean
			return self:Covers(eye, head)
		end)
	end
	local hidden = if camera then CF(camera.CFrame.Position - camera.CFrame.LookVector * PARK) else CF(0, -5000, 0)
	-- đang mờ vì che người chơi mà bị hạ: giữ độ mờ, bỏ vỏ tím, không thì vỏ phủ kín màn hình
	local veiled = (self :: any).veil or 0
	local fade = if fading then max(smooth(0.8, 1.2, pu), 0.75 * veiled) else clear
	for _, item in self.parts do
		local part = item.part
		local ghost = fading and item.lite and not self.gone and veiled == 0
		if item.lite ~= self.gone and not ghost then
			place(part, hidden)
			continue
		end
		place(part, if ghost then pivot * CF(0, smooth(0.05, 0.7, pu) * self.height * 0.3, 0) else pivot)
		local through = if ghost then clamp(0.35 + smooth(0.05, 0.65, pu) * 0.65, 0, 1) else fade
		if part.Transparency ~= through then
			part.Transparency = through
		end
		if self.skinned and through < 1 then
			local T = self.T
			for i, bone in item.bones do
				if bone then
					bone.Transform = T[i]
				end
			end
		end
	end
	if fading ~= self.fadeOn then
		self.fadeOn = fading
		local skin = self.parts[1].skin
		if skin then
			skin.EmissiveStrength = if fading then SHINE_PURE else SHINE
			skin.EmissiveTint = if fading then EYE_PURE else WHITE
		end
		local lite = self.parts[#self.parts]
		if not self.gone then
			lite.part.Color = if fading then GHOST else self.tint
		end
		if not fading then
			for _, item in self.parts do
				item.part.Transparency = 0
			end
		end
	end
	local body = self.parts[1]
	if body then
		local frozen = self.state == "Frozen"
		if frozen ~= self.frozenTint then
			self.frozenTint = frozen
			dye(self, if frozen then FROZEN else self.tint)
		end
		if self.flashT <= 0 then
			local h = self.highlight
			if h and h.Enabled then
				h.Enabled = false
			elseif not h then
				for _, item in self.parts do
					if item.part.Material == Enum.Material.Neon then
						item.part.Material = Enum.Material.SmoothPlastic
					end
				end
			end
		end
	end
	local dark = if self.gone or fading or clear > 0 then 1 else 0 -- xa hơn 62 stud, đang tan hoặc đang mờ: không bóng
	for _, s in self.shades do
		if s.part.Transparency ~= dark then
			s.part.Transparency = dark
		end
		if dark == 0 then
			s.part.CFrame = pivot * world(self, s.bone) * s.at
		end
	end
	local color, transparency = eyeLook(self)
	for _, e in self.eyes do
		local part = e.part
		part.CFrame = parked or pivot * world(self, e.bone) * e.at
		part.Color = color
		part.Transparency = transparency
	end
end

-- khung không tính tư thế: chỉ dời chỗ, để con quái đi vẫn trơn
local function follow(self: Mob)
	for _, item in self.parts do
		if item.lite == self.gone then
			place(item.part, self.cf)
		end
	end
	for _, e in self.eyes do
		e.part.CFrame = self.cf * self.W[e.bone] * e.at
	end
	for _, s in self.shades do
		s.part.CFrame = self.cf * self.W[s.bone] * s.at
	end
end

function Mob.Update(self: Mob, dt: number)
	if self.dead or not self.placed or dt ~= dt then
		return
	end
	-- ở xa thì tính cách khung nhưng gộp dt, nên chuyển động vẫn đúng tốc độ
	local camera = (workspace :: any).CurrentCamera
	local away = if camera then (camera.CFrame.Position - self.cf.Position).Magnitude else 0
	local calm = (self.state == "Idle" or self.state == "Walk") and not self.act and self.flashT <= 0 and self.spawnT >= SPAWN_TIME and ((self :: any).veil or 0) == 0
	local was = self.gone
	if #self.parts > 1 and self.purifyT < 0 then
		self.gone = away > (if self.gone then LITE_IN else LITE_OUT)
	end
	self.accum += dt
	if self.frame > 1 and self.frame % 2 == 0 and (away > LOD_FAR or (calm and away > LOD_CALM)) and self.gone == was then
		self.frame += 1
		if calm then
			follow(self)
		end
		return
	end
	dt = clamp(self.accum, 0, 0.1)
	self.accum = 0
	advance(self, dt)
	present(self, dt)
end

function Mob.Destroy(self: Mob)
	if self.dead then
		return
	end
	self.dead = true
	if self.highlight then
		highlights -= 1
		self.highlight = nil
	end
	table.clear(self.parts)
	table.clear(self.eyes)
	if self.model then
		self.model:Destroy()
		self.model = nil
	end
end

MobAnimator.VARIANTS = #TINTS
MobAnimator.KINDS = { "MangTinh", "CuMoc", "TreGay", "TreTramDot" }
-- Chỉ dùng cho kiểm thử ngoài Roblox
MobAnimator._test = {
	newState = newState,
	advance = advance,
	world = world,
	pivot = pivotOf,
	eyeLook = eyeLook,
	envelope = envelope,
	setDeps = function(d: any, placer: ((MeshPart, CFrame) -> ())?)
		deps = d
		place = placer or place
	end,
	highlights = function(): number
		return highlights
	end,
}

return MobAnimator
