--!strict
-- WorldLayout: bản đồ thế giới bằng số thuần (stud). Đông = +X, Bắc = -Z, mặt biển ở y = -4.
-- Server dựng khối theo đây, client đặt cảnh theo đây, bài kiểm tra tests/world.luau soi chồng lấn cũng ở đây.
-- File thuần toán: không dùng API Roblox nên lune chạy được.
-- Cấu trúc: (1) sân + tổ + Rồng Mẹ, (2) đảo đá vôi (cột) và Động Ngọc, (3) ĐẤT LIỀN bằng bản đồ cao độ (landHeight),
-- (4) công trình, cầu, đường mòn, (5) ngọc, vòng sáng, tên chỗ, (6) dời thành các đảo (Islands.luau).
local WorldLayout = {}

export type Point = { x: number, y: number, z: number }
export type Column = { x: number, z: number, radius: number, height: number, stretch: number?, angle: number?, leanX: number?, leanZ: number? }
export type Hole = { angle: number, y: number, halfWidth: number, halfHeight: number }
export type Islet = {
	karsts: { any }?, -- ô đất liền: các cột đá vôi nhô lên từ đất (LandKarsts) chạm ô này
	name: string,
	kind: string?, -- bỏ trống = núi đá vôi, "Dome" = bãi thấp, "Massif" = một ô của núi Động Ngọc, "Land" = một ô đất liền
	x: number,
	z: number,
	reach: number, -- nửa cạnh ô vuông chứa đảo
	top: number,
	seed: number,
	columns: { Column },
	hole: Hole?,
	sand: boolean?,
}
export type Nest = { index: number, x: number, y: number, z: number, yaw: number, radius: number, outer: boolean }
export type Place = { key: string, vi: string, en: string, x: number, y: number, z: number, yaw: number }
export type Region = { id: string, vi: string, en: string, x: number, z: number, radius: number }
export type Struct = { mesh: string, x: number, y: number, z: number, yaw: number, sx: number, region: string, on: string }

local noise, sqrt, floor, clamp = math.noise, math.sqrt, math.floor, math.clamp

WorldLayout.Radius = 1500 -- bay ra quá thì bị gió đẩy về
WorldLayout.Ceiling = 420
WorldLayout.SeaLevel = -4
local SEA = WorldLayout.SeaLevel
WorldLayout.Floor = -12 -- đáy ghi Terrain

local function rng(seed: number): () -> number
	local s = seed % 2147483647
	return function()
		s = (s * 48271) % 2147483647
		return s / 2147483647
	end
end

-- ===== Quảng trường Trống Đồng =====
WorldLayout.Plaza = {
	DrumRadius = 60, -- mặt trống
	Radius = 100, -- sân đá quanh mặt trống
	EdgeRadius = 110, -- mép ngoài của bậc thang xuống nước
	Spawn = { x = 0, y = 0.55, z = 20 }, -- nhìn về Bắc
	DuelRadius = 19, -- vòng giữa để dành cho Đấu Hơi Thở (mốc 6)
	-- Tam quan đứng trên bệ cao; số đo của mesh gốc, phần trên bệ phóng `scale` lần: ô giữa thành 36 x 36
	Gate = { x = 0, z = -98, base = 4, openWidth = 26, openHeight = 26, halfWidth = 31, scale = 1.4 },
	Shrine = { x = -58, y = 0, z = -58, radius = 15 }, -- Chùa Một Cột giữa hồ sen
	Handbook = { x = 58, y = 0, z = -58, radius = 13 }, -- bia đá trên lưng rùa
	Banyan = { x = 70, y = 0, z = 38 },
	Braziers = { { x = -23, z = -76 }, { x = 23, z = -76 }, { x = -80, z = 17 }, { x = 46, z = 77 }, { x = -46, z = 77 }, { x = 80, z = -17 } },
	Ponds = { { x = -76, z = 44, radius = 8 }, { x = 84, z = 5, radius = 7 }, { x = -86, z = -10, radius = 7 } },
	-- Hai trống đồng đứng canh đầu cầu Nam
	Monuments = { { x = -40, z = 170, yaw = math.pi }, { x = 40, z = 170, yaw = math.pi } }, -- hai bên cầu Nam, cách sân 70 stud
	Bridgehead = { x = 0, z = 104 },
	-- Mặt trống: tầng thứ i của YardBuilder cao DrumTop0 + i * DrumStep; mesh YardDrum nằm trên các đĩa 0,07 (bảng TIER trong art/yard/build_yard.py)
	DrumTop0 = -0.36,
	DrumStep = 0.1,
}

-- ===== 16 tổ rồng: mỗi tổ là một đảo nhỏ bán kính 40 quanh quảng trường, nối sân bằng cầu ván thẳng =====
-- Chỗ đảo do bài kiểm tra tests/yard.luau soi: không chồng
-- nhau, đảo đá, thuyền, vòng bay, Rồng Mẹ, cầu Nam, lối Tam quan; cầu không cắt đảo nào. Tổ lẻ ở Tây, chẵn ở Đông.
WorldLayout.NestRadius = 40
type NestSpot = { x: number, z: number, turn: number?, from: number?, at: number? } -- turn: lệch góc chân cầu trên vành sân; from, at: cầu rẽ nhánh từ cầu của tổ `from`
local NEST_SPOTS: { NestSpot } = {
	{ x = -138, z = -78 }, { x = 156, z = -48 }, { x = -126, z = 96 }, { x = 144, z = 72 },
	{ x = -168, z = 6, turn = 0.06 }, { x = 72, z = -174, turn = -0.25 }, { x = -108, z = 204 }, { x = 180, z = -132 },
	{ x = -240, z = 96, turn = -0.12 }, { x = 198, z = 144, turn = -0.5 }, { x = -258, z = 6, from = 9, at = 0.67 }, { x = 156, z = -222, from = 8, at = 0.34 },
	{ x = -228, z = -300, turn = -0.06 }, { x = 114, z = 270, from = 10, at = 0.69 }, { x = -276, z = -132, from = 13, at = 0.28 }, { x = 258, z = 210, from = 14, at = 0.37 },
}
export type NestBridge = { index: number, ax: number, az: number, bx: number, bz: number, length: number, from: number? }
WorldLayout.NestWalk = { width = 8, y = 0.6, startRadius = 98 } -- cầu ván rộng 8, mặt ván cao 0,6, chân cầu ở mép sân đá
WorldLayout.Nests = {} :: { Nest }
WorldLayout.NestBridges = {} :: { NestBridge }
for i, spot in NEST_SPOTS do
	local x, z = spot.x, spot.z
	local ax, az
	if spot.from then
		local p, t = WorldLayout.NestBridges[spot.from], spot.at :: number
		local q = NEST_SPOTS[spot.from]
		ax, az = p.ax + (q.x - p.ax) * t, p.az + (q.z - p.az) * t
	else
		local a = math.atan2(x, z) + (spot.turn or 0)
		ax, az = math.sin(a) * WorldLayout.NestWalk.startRadius, math.cos(a) * WorldLayout.NestWalk.startRadius
	end
	local dx, dz = ax - x, az - z
	local length = sqrt(dx * dx + dz * dz)
	-- Cửa đảo (+Z cục bộ) quay về chân cầu; đầu cầu chạm mép đảo
	WorldLayout.Nests[i] = {
		index = i,
		x = x,
		y = WorldLayout.NestWalk.y,
		z = z,
		yaw = math.atan2(dx, dz),
		radius = WorldLayout.NestRadius,
		outer = sqrt(x * x + z * z) > 230,
	}
	WorldLayout.NestBridges[i] = { index = i, ax = ax, az = az, bx = x + dx / length * WorldLayout.NestRadius, bz = z + dz / length * WorldLayout.NestRadius, length = length - WorldLayout.NestRadius, from = spot.from }
end

-- Bố cục một đảo, tọa độ cục bộ: gốc ở tâm đảo, mặt đảo y = 0, +Z là phía cổng (quay về chân cầu).
-- Mesh trong art/yard/plan.py dùng đúng các số này (tests/yard.luau đối chiếu).
export type NestLevel = { slots: number, pedestals: number, forge: boolean?, herb: boolean?, ponds: boolean?, statues: boolean? }
WorldLayout.NestPlan = {
	GateZ = 33, -- tâm cổng tam quan nhỏ
	GateBay = 14, -- ô giữa rộng 14, cao 18: người và rồng bạn đi qua thoải mái
	House = { z = -2, width = 22, depth = 18, floorY = 1.4 }, -- nhà đình: nền cao 1,4
	Slots = { { 0, -1 }, { -6.5, -6 }, { 6.5, -6 }, { 0, -8.5 } }, -- ổ ấp (x, z) trong nhà, mở dần theo cấp
	Stand = { 0, 5 }, -- chủ tổ đứng, nhìn thẳng ổ số 1 cách đúng 6 stud
	PedestalRing = 27,
	PedestalRadius = 10, -- rồng Trưởng thành dài 33 nằm cuộn thế Nghỉ vừa trong bệ
	PedestalHeight = 1.6,
	PedestalAngles = { -106, 106, 156, -156, 56, -56 }, -- độ, từ +Z sang +X; mở dần theo cấp
	Pond = { { -10.5, 24 }, { 10.5, 24 } }, -- hồ sen hai bên lối vào, bán kính 4
	Statues = { { -33.6, 5.3 }, { 33.6, 5.3 } },
	Forge = { -27, -22.6 },
	Herb = { 27, -22.6 },
	Wall = { 18.6, 27.5 }, -- tường thành tích ngay sau cổng, bên phải lối vào, nhìn ra lối đi
	Levels = {
		-- ổ ấp, bệ, và các khu mở theo cấp
		{ slots = 1, pedestals = 3 },
		{ slots = 2, pedestals = 3, forge = true },
		{ slots = 2, pedestals = 4, forge = true, herb = true, ponds = true },
		{ slots = 3, pedestals = 4, forge = true, herb = true, ponds = true, statues = true },
		{ slots = 4, pedestals = 6, forge = true, herb = true, ponds = true, statues = true },
	} :: { NestLevel },
}

-- Chỗ tổ và lối đi của Mốc 5: đảo phụ và đá biển đã nướng sẵn (CliffSpots, WorldScatter) theo vùng cấm này nên giữ nguyên,
-- để không phải nướng lại cả vịnh. Đảo tổ mới tránh các đảo phụ này (tests/yard.luau).
local LEGACY_NESTS: { { number } } = {}
local LEGACY_WALK: { { number } } = {}
do
	local from, to, walk = 52, 140, 180
	local step = (to - from) / 7
	for i = 1, 16 do
		local side = if i % 2 == 1 then -1 else 1
		local slot = floor((i - 1) / 2)
		local a = math.rad(from + slot * step) * side
		local r = if slot % 2 == 1 then 205 else 155
		table.insert(LEGACY_NESTS, { math.sin(a) * r, -math.cos(a) * r })
	end
	for side = -1, 1, 2 do
		for deg = from, to, 4 do
			local a = math.rad(deg) * side
			table.insert(LEGACY_WALK, { math.sin(a) * walk, -math.cos(a) * walk })
		end
	end
end

-- ===== Rồng Mẹ ngủ cuộn tròn, lưng tựa Núi Rồng Mẹ =====
WorldLayout.Mother = { x = 291, z = -268, radius = 89, top = 84, yaw = -0.7, scale = 1.35 } -- scale: khớp MOTHER_K trong art/world/build_world.py

-- ===================================================================================================
-- ĐẤT LIỀN: bản đồ cao độ ghép từ các thành phần (đoạn xương + bán kính). Một nguồn duy nhất cho server (Terrain),
-- client (đặt cây) và bài kiểm tra.
-- ===================================================================================================
export type Comp = { kind: string, x: number, z: number, x2: number, z2: number, r: number, h: number, seed: number, wob: number, w: number, tp: number, step: number, q: number, p: number }
export type Pad = { x: number, z: number, hx: number, hz: number, blend: number, y: number, round: boolean? }

local comps: { Comp } = {}
local function comp(kind: string, x: number, z: number, r: number, h: number, seed: number, o: { x2: number?, z2: number?, wob: number?, w: number?, tp: number?, step: number?, q: number?, p: number? }?): Comp
	local opt: { x2: number?, z2: number?, wob: number?, w: number?, tp: number?, step: number?, q: number?, p: number? } = o or {}
	local c: Comp = {
		kind = kind,
		x = x,
		z = z,
		x2 = opt.x2 or x,
		z2 = opt.z2 or z,
		r = r,
		h = h,
		seed = seed,
		wob = opt.wob or 0,
		w = opt.w or 0.15,
		tp = opt.tp or 0.2,
		step = opt.step or 7,
		q = opt.q or 2, -- Spire: dáng (1 - u^q)^p; mặc định vách đứng đỉnh tròn, q nhỏ p lớn thì nhọn
		p = opt.p or 0.3,
	}
	table.insert(comps, c)
	return c
end
WorldLayout.Comps = comps

-- Đất liền phía Nam: thân chính, hai cánh Đông Tây, sảnh đầu cầu, Mũi Rồng
comp("Plain", -620, 900, 430, 9, 1.3, { x2 = 620, z2 = 900, wob = 0.24 })
comp("Plain", -700, 640, 180, 9, 2.1, { x2 = -980, z2 = 520, wob = 0.2 })
comp("Plain", 720, 650, 190, 9, 3.7, { x2 = 960, z2 = 560, wob = 0.2 })
comp("Plain", 0, 545, 150, 9, 4.4, { w = 0.1 }) -- bờ phẳng đầu cầu: mép Bắc đúng z = 395
comp("Plain", -940, 520, 80, 30, 5.2, { x2 = -1130, z2 = 400, wob = 0.12, w = 0.6 }) -- Mũi Rồng, vách đá cao
-- Núi và đồi
comp("Terrace", -660, 880, 330, 58, 6.6, { step = 2.5 }) -- Mù Cang Chải: nhiều sườn đồi uốn lượn, bậc rộng 8-14 stud cao 2,5 stud
-- Rừng tre: đất thấp phẳng (Bìa Rừng, Suối Đom Đóm) và một cao nguyên thấp (Rừng Sâu, sân Mộc Tinh); chi tiết ở khối WorldLayout.Bamboo
comp("Plain", 1000, 880, 230, 9, 20.7, { wob = 0.05, w = 0.4 }) -- bờ Đông Suối Đom Đóm
comp("Plain", 830, 1165, 200, 22, 20.1, { x2 = 520, z2 = 1200, wob = 0.05, w = 0.5 })
comp("Hill", 450, 1040, 150, 22, 8.1, { wob = 0.16 }) -- đồi che phía Tây
comp("Hill", 930, 1090, 150, 26, 9.4, { wob = 0.16 }) -- đồi che phía Đông
comp("Dune", 950, 600, 230, 62, 10.2, { wob = 0.15 }) -- đồi cát Tháp Chăm
-- Dãy núi đá vôi vây Cố đô Hoa Lư là LandKarsts bên dưới (cột đá có vách, hốc, thềm như đảo ở vịnh)
-- Đảo Núi Thiên (đền trên đỉnh cao ~350 stud) và chân núi rừng
comp("Hill", 760, -700, 310, 16, 18.3, { wob = 0.2 })
comp("Spire", 760, -700, 215, 354, 19.1, { tp = 0.22, wob = 0.03, q = 1.25, p = 1.15 }) -- đỉnh nhọn, thấy từ mọi nơi

-- Sàn phẳng cho công trình: hộp (hx, hz) cộng dải chuyển mượt `blend`
local pads: { Pad } = {}
WorldLayout.Pads = pads
local function pad(x: number, z: number, hx: number, hz: number, blend: number, y: number, round: boolean?)
	table.insert(pads, { x = x, z = z, hx = hx, hz = hz, blend = blend, y = y, round = round })
end
-- ===================================================================================================
-- RỪNG TRE: ba khu nối tiếp và sân Mộc Tinh. Số thuần; src/shared/BambooLayout.luau đọc từ đây.
-- Bìa Rừng (nắng, đất thấp) -> Suối Đom Đóm (suối cạn, đất thấp) -> Rừng Sâu (cao nguyên thấp) -> sân Mộc Tinh.
-- Mỗi trảng là một sàn phẳng (pad) bán kính r; quái sinh trong trảng, cây và đá chỉ ở ngoài trảng.
-- ===================================================================================================
local BAM: any = {}
WorldLayout.Bamboo = BAM
BAM.village = { x = 540, z = 700 } -- bản nhà sàn: tâm các nhà
BAM.baseY = SEA + 9.5 -- mặt trảng ở đất thấp
BAM.depth = 3.4 -- lòng suối thấp hơn mặt nước 3,4 (Terrain thật cao hơn 2): nước sâu khoảng 1,4 stud
BAM.deepY = SEA + 22 -- mặt trảng và sân trên cao nguyên
BAM.clearings = { -- bán kính 40: đủ chỗ cho nhiều rồng Trưởng thành; hai trảng cạnh nhau cách tâm 95-120
	{ area = "BiaRung", x = 608, z = 845, r = 40 },
	{ area = "BiaRung", x = 700, z = 805, r = 40 },
	{ area = "BiaRung", x = 515, z = 885, r = 40 },
	{ area = "BiaRung", x = 700, z = 905, r = 40 },
	{ area = "BiaRung", x = 605, z = 940, r = 40 },
	{ area = "SuoiDomDom", x = 775, z = 945, r = 40 },
	{ area = "SuoiDomDom", x = 915, z = 840, r = 40 },
	{ area = "SuoiDomDom", x = 970, z = 932, r = 40 },
	{ area = "SuoiDomDom", x = 1070, z = 935, r = 40 },
	{ area = "SuoiDomDom", x = 1020, z = 835, r = 40 },
	{ area = "RungSau", x = 800, z = 1110, r = 40 },
	{ area = "RungSau", x = 700, z = 1100, r = 40 },
	{ area = "RungSau", x = 860, z = 1195, r = 40 },
	{ area = "RungSau", x = 665, z = 1200, r = 40 },
	{ area = "RungSau", x = 762, z = 1208, r = 40 },
}
BAM.arenaY = BAM.deepY - 3 -- sàn sân thấp hơn cao nguyên 3 stud
BAM.arena = { x = 520, z = 1200, radius = 66 }
BAM.arenaDoor = { x = 665, z = 1200 } -- lối vào sân mở về phía này
-- Suối cạn: chuỗi điểm (x, z); lòng suối sâu 1,4 stud dưới mặt nước, lội qua được
BAM.brooks = { { { 835, 745 }, { 818, 830 }, { 842, 915 }, { 860, 960 }, { 905, 1010 }, { 1000, 1035 }, { 1100, 1050 } } }
-- Cầu tre bắc qua suối: tâm, hướng (rad, 0 = dọc trục Z), dài, rộng
BAM.bridges = {
	{ x = 830, z = 880, yaw = math.pi / 2, length = 30, width = 5 },
}
for _, c in BAM.clearings do
	local y = if c.area == "RungSau" then BAM.deepY else BAM.baseY
	c.y = y
	pad(c.x, c.z, c.r, c.r, 16, y, true)
end
pad(BAM.arena.x, BAM.arena.z, BAM.arena.radius, BAM.arena.radius, 14, BAM.arenaY, true) -- lòng chảo: mép là ba bậc đá (mesh BamRing) cao 3,6 so với sàn

local PLAIN_Y = SEA + 9
pad(0, 640, 200, 165, 45, PLAIN_Y) -- nền thành cổ
pad(0, 440, 40, 40, 25, SEA + 4) -- đầu cầu: mặt cầu y = 0
pad(950, 595, 62, 62, 40, SEA + 54) -- đỉnh đồi cát: ba Tháp Chăm
pad(760, -700, 46, 46, 14, SEA + 354) -- sân đền trên đỉnh
pad(-1085, 430, 36, 36, 20, SEA + 30) -- Mũi Rồng: hải đăng
-- Bãi trống cho đánh nhau: tròn bán kính 80, san phẳng, không trồng cây (SceneDress). Các đảo lớn khác đã có sẵn chỗ
WorldLayout.Fields = { { x = 1090, z = 730, r = 80 }, { x = -920, z = 540, r = 80 } } -- chân đồi cát Tháp Chăm, đồng Mũi Rồng
for _, f in WorldLayout.Fields do
	pad(f.x, f.z, f.r, f.r, 30, SEA + 10, true)
end

local function smoothstep(a: number): number
	a = clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end
local function smoothMax(a: number, b: number, k: number): number
	local h = clamp(0.5 + 0.5 * (b - a) / k, 0, 1)
	return a + (b - a) * h + k * h * (1 - h)
end

local function segDist(c: Comp, x: number, z: number): number
	local dx, dz = c.x2 - c.x, c.z2 - c.z
	local len2 = dx * dx + dz * dz
	local t = if len2 < 1e-6 then 0 else clamp(((x - c.x) * dx + (z - c.z) * dz) / len2, 0, 1)
	local px, pz = x - c.x - dx * t, z - c.z - dz * t
	return sqrt(px * px + pz * pz)
end

-- Cao độ của một thành phần so với mặt biển (âm = dưới biển); -100 nếu xa hẳn
-- Ruộng bậc thang: nền là vài ụ đồi lệch tâm, kéo dài một trục, méo bằng nhiễu; rồi cắt thành bậc theo đường đồng mức bị bẻ cong
local function terraceBase(c: Comp, x: number, z: number): number
	local wx = x + 55 * noise(x * 0.0035 + c.seed, z * 0.0035, 1.1)
	local wz = z + 55 * noise(x * 0.0035, z * 0.0035 + c.seed, 2.2)
	local best = -60
	for k = 1, 5 do
		local a = k * 2.3 + c.seed
		local ox, oz = 0, 0
		if k > 1 then
			ox, oz = math.cos(a) * c.r * 0.45, math.sin(a) * c.r * 0.45
		end
		local rr = c.r * (if k == 1 then 0.85 else 0.4 + 0.07 * ((k * 7) % 3))
		local dx, dz = wx - c.x - ox, wz - c.z - oz
		local ca, sa = math.cos(a * 0.7), math.sin(a * 0.7)
		local u, v = (dx * ca + dz * sa) / 1.25, -dx * sa + dz * ca
		local d = sqrt(u * u + v * v) / rr
		local h = c.h * (1 - 0.14 * (k - 1))
		best = smoothMax(best, h * (1 - d) * (if d < 1 then 1 else 0.6), 10)
	end
	return best
end

local function terraceHeight(c: Comp, x: number, z: number): number
	local base = terraceBase(c, x, z)
	base += 3 * noise(x * 0.011 + c.seed, z * 0.011, 4.4) * clamp(base / 20, 0, 1)
	if base <= 0 then
		return base
	end
	return base -- đồi trơn; bậc ruộng dựng bằng khối thật trên sườn TerraceSlope (Terrain 4 stud không thể hiện bậc 2 stud)
end

local function compHeight(c: Comp, x: number, z: number): number
	local d = segDist(c, x, z)
	if d > c.r * 1.5 then
		return -100
	end
	if c.kind == "Terrace" then
		return terraceHeight(c, x, z)
	end
	local R = c.r
	if c.wob > 0 then
		R *= 1 + c.wob * (0.5 * noise(x * 0.0045 + c.seed, z * 0.0045, 3.7) + 0.3 * noise(x * 0.013, z * 0.013, c.seed + 9.1) + 0.2 * noise(x * 0.035 + c.seed, z * 0.035, 5.3))
	end
	local t = d / R
	if t >= 1 then
		return -(t - 1) * (R * 0.45 + 30)
	end
	local s = 1 - t
	local kind = c.kind
	if kind == "Plain" then
		local ramp = smoothstep(s / c.w)
		return c.h * ramp + 2.4 * noise(x * 0.011 + c.seed, z * 0.011, 1.9) * ramp * ramp
	elseif kind == "Hill" then
		local body = 1 - t * t
		return c.h * body * body * (1 + 0.14 * noise(x * 0.012 + c.seed, z * 0.012, 4.4))
	elseif kind == "Dune" then
		local body = 1 - t * t
		local ridge = clamp(1 - math.abs(noise(x * 0.016 + c.seed, z * 0.026, 6.3)) * 1.8, 0, 1)
		return c.h * body ^ 1.4 * (0.5 + 0.5 * ridge) + 2.4 * noise(x * 0.04, z * 0.04, c.seed) * body
	end
	-- Spire: đỉnh bằng, vách gần đứng, rãnh dọc theo góc
	local u = clamp((t - c.tp) / (1 - c.tp), 0, 1)
	local ang = math.atan2(z - c.z, x - c.x)
	local ca, sa = math.cos(ang), math.sin(ang)
	-- rãnh dọc lớn và nhỏ, cộng thêm gờ ngang theo độ cao để vách có tầng lớp như đá vôi thật
	local flute = 0.15 * noise(ca * 3.2 + c.seed, sa * 3.2, 1.3) + 0.08 * noise(ca * 8 + 3, sa * 8 + c.seed, 5.5)
	u = clamp(u + flute * u, 0, 1)
	local height = c.h * (1 - u ^ c.q) ^ c.p
	return height * (1 + 0.05 * noise(ca * 5 + c.seed, sa * 5, height * 0.045)) - 3 * u * math.abs(noise(x * 0.05, z * 0.05, height * 0.09))
end

-- Hồ (x, z, bán kính) và suối (chuỗi điểm) ở đất liền phía Nam
WorldLayout.Lakes = { { x = -60, z = 1185, r = 62 }, { x = 215, z = 1165, r = 48 } }
WorldLayout.Streams = {
	{ { -60, 1185 }, { -80, 1262 }, { -100, 1345 } },
	{ { 215, 1165 }, { 232, 1250 }, { 245, 1345 } },
	{ { -4, 1196 }, { 72, 1255 }, { 150, 1215 }, { 215, 1165 } },
} :: { { { number } } }

-- Mặt Terrain dựng thật cao hơn landHeight khoảng nửa ô (2 stud): đo bằng raycast trong Studio ở nhiều nơi (đồng bằng, đồi, mũi đất)
WorldLayout.TerrainBias = 2

-- Sườn ruộng bậc thang: một mặt dốc đều (có uốn theo nhiễu) cắm vào đồi Terrace, quay mặt về phía Đông (Hoa Lư).
-- Hệ tọa độ cục bộ: u = z - z0 chạy dọc đường đồng mức, v = x - x0 chạy xuống dốc. Cao độ = hc - s * (v + bend(u)).
local Slope = { x = -500, z = 880, halfU = 90, halfV = 70, margin = 34, s = 0.14, step = 1.8, treads = 8, hc = 0, on = false }
local function slopeBend(u: number): number
	return 9 * noise(u * 0.018 + 3.1, 7.7, 2.2) + 3.5 * noise(u * 0.05, 1.3, 5.5)
end
local function slopeWeight(u: number, v: number): number
	local du, dv = math.max(math.abs(u) - Slope.halfU, 0), math.max(math.abs(v) - Slope.halfV, 0)
	return 1 - smoothstep(sqrt(du * du + dv * dv) / Slope.margin)
end

-- Cao độ mặt đất (y thật) tại (x, z); trả thêm thành phần cao nhất để chọn chất liệu. Dưới đáy thì là Floor.
-- own: chỉ tính các thành phần và sàn này (Islands: đất của một đảo)
function WorldLayout.landHeight(x: number, z: number, own: { [any]: boolean }?): (number, Comp?)
	local best, owner, top = -100, nil :: Comp?, -100
	for _, c in comps do
		if own and not own[c] then
			continue
		end
		local h = compHeight(c, x, z)
		if h > best - 6 then
			best = smoothMax(best, h, 6)
		end
		if h > top then
			top, owner = h, c
		end
	end
	local g = SEA + best
	if Slope.on then
		local u, v = z - Slope.z, x - Slope.x
		local w = slopeWeight(u, v)
		if w > 0 then
			g += (Slope.hc - Slope.s * (v + slopeBend(u)) - g) * w
		end
	end
	-- hồ và suối: lòng thấp hơn mực nước, bờ thoai thoải (nước do Terrain lấp ở y < mặt biển)
	for _, l in WorldLayout.Lakes do
		local dx, dz = x - l.x, z - l.z
		local d = sqrt(dx * dx + dz * dz)
		local R = l.r * (1 + 0.2 * noise(dx * 0.03, dz * 0.03, l.x * 0.01))
		if d < R + 32 then
			g = math.min(g, SEA - 3.5 + math.max(0, d - R) * 0.32)
		end
	end
	for _, st in WorldLayout.Streams do
		for i = 1, #st - 1 do
			local a, b = st[i], st[i + 1]
			local ex, ez = b[1] - a[1], b[2] - a[2]
			local len2 = ex * ex + ez * ez
			local t = clamp(((x - a[1]) * ex + (z - a[2]) * ez) / len2, 0, 1)
			local px, pz = x - a[1] - ex * t, z - a[2] - ez * t
			local ds = sqrt(px * px + pz * pz)
			if ds < 24 then
				g = math.min(g, SEA - 1.4 + math.max(0, ds - 4) * 0.45)
			end
		end
	end
	-- suối cạn của rừng tre: lòng sâu BROOK_DEPTH dưới mặt nước, bờ dốc 0,5
	for _, st in BAM.brooks do
		for i = 1, #st - 1 do
			local a, b = st[i], st[i + 1]
			local ex, ez = b[1] - a[1], b[2] - a[2]
			local t = clamp(((x - a[1]) * ex + (z - a[2]) * ez) / (ex * ex + ez * ez), 0, 1)
			local px, pz = x - a[1] - ex * t, z - a[2] - ez * t
			local ds = sqrt(px * px + pz * pz)
			if ds < 40 then
				g = math.min(g, SEA - BAM.depth + math.max(0, ds - 4) * 0.5)
			end
		end
	end
	for _, p in pads do
		if own and not own[p] then
			continue
		end
		local dx, dz = math.max(math.abs(x - p.x) - p.hx, 0), math.max(math.abs(z - p.z) - p.hz, 0)
		local d = sqrt(dx * dx + dz * dz)
		if p.round then
			d = math.max(sqrt((x - p.x) ^ 2 + (z - p.z) ^ 2) - p.hx, 0)
		end
		if d < p.blend then
			g += (p.y - g) * (1 - smoothstep(d / p.blend))
		end
	end
	return math.max(g, WorldLayout.Floor), owner
end

-- Có đất khô quanh điểm này không (kiểm 9 mẫu trên vòng bán kính r)
function WorldLayout.landNear(x: number, z: number, r: number, level: number?): boolean
	local lv = level or SEA - 8
	if (WorldLayout.landHeight(x, z)) > lv then
		return true
	end
	for k = 0, 7 do
		local a = k * math.pi / 4
		if (WorldLayout.landHeight(x + math.cos(a) * r, z + math.sin(a) * r)) > lv then
			return true
		end
	end
	return false
end

-- Ô Terrain đất liền: lưới 128 stud, chỉ giữ ô có đất
local TILE = 128
local function addLandTiles(list: { Islet })
	local seen: { [string]: boolean } = {}
	local tiles: { { number } } = {}
	for _, c in comps do
		local reach = c.r * 1.5
		local x0, x1 = floor((math.min(c.x, c.x2) - reach) / TILE), floor((math.max(c.x, c.x2) + reach) / TILE)
		local z0, z1 = floor((math.min(c.z, c.z2) - reach) / TILE), floor((math.max(c.z, c.z2) + reach) / TILE)
		for gx = x0, x1 do
			for gz = z0, z1 do
				local key = gx .. "_" .. gz
				if not seen[key] then
					seen[key] = true
					table.insert(tiles, { gx, gz })
				end
			end
		end
	end
	table.sort(tiles, function(a: { number }, b: { number })
		return a[1] * 1000 + a[2] < b[1] * 1000 + b[2]
	end)
	for _, t in tiles do
		local cx, cz = (t[1] + 0.5) * TILE, (t[2] + 0.5) * TILE
		local peak, wet = SEA - 100, false
		for i = 0, 8 do
			for j = 0, 8 do
				local g = WorldLayout.landHeight(cx + (i / 8 - 0.5) * TILE, cz + (j / 8 - 0.5) * TILE)
				peak = math.max(peak, g)
				wet = wet or g > WorldLayout.Floor + 0.5
			end
		end
		local karsts: { any } = {}
		for _, k in WorldLayout.LandKarsts do
			if math.abs(k.x - cx) < k.reach + TILE / 2 and math.abs(k.z - cz) < k.reach + TILE / 2 then
				table.insert(karsts, k)
				peak = math.max(peak, k.top - 14)
				wet = true
			end
		end
		if wet then
			table.insert(list, {
				karsts = if #karsts > 0 then karsts else nil,
				name = "Dat" .. t[1] .. "_" .. t[2],
				kind = "Land",
				x = cx,
				z = cz,
				reach = TILE / 2,
				top = math.ceil((peak + 14) / 4) * 4,
				seed = 1,
				columns = {},
			})
		end
	end
end

-- Đỉnh cao nhất của núi bậc thang: sân ngắm cảnh phẳng ở đó
do
	local best, bx, bz = -1e9, -660, 880
	for gx = -250, 250, 10 do
		for gz = -250, 250, 10 do
			local g = WorldLayout.landHeight(-660 + gx, 880 + gz)
			if g > best then
				best, bx, bz = g, -660 + gx, 880 + gz
			end
		end
	end
	WorldLayout.TerraceTop = { x = bx, z = bz, y = best }
	pad(bx, bz, 14, 14, 22, best)
end

-- Bật sườn ruộng (hc = cao độ tự nhiên ở tâm) rồi tính các mảnh bậc: mỗi bậc rộng step / s stud, cao `step`.
-- Mảnh: { tread, x, z, yaw, len, depth, level (mặt bậc), kind = "water" | "green" | "gold", u, v (tâm cục bộ) }.
-- Khối tường bờ nằm ở mép dưới (xuống dốc) của mảnh, dày 1,5; mặt ruộng là phần còn lại.
WorldLayout.TerraceSlope = Slope
function WorldLayout.onTerraceSlope(x: number, z: number): number
	return slopeWeight(z - Slope.z, x - Slope.x)
end
do
	Slope.hc = (WorldLayout.landHeight(Slope.x, Slope.z))
	Slope.on = true
	local w = Slope.step / Slope.s
	local pieces = {}
	local SEG = 8
	local len = Slope.halfU * 2 / SEG
	for k = 1, Slope.treads do
		local front0 = (Slope.treads * 0.5 - (k - 1)) * w -- mép dưới của bậc k khi chưa uốn
		local back0 = front0 - w
		local level = Slope.hc - Slope.s * back0 + WorldLayout.TerrainBias + 0.9
		for i = 1, SEG do
			local u0, u1 = -Slope.halfU + (i - 1) * len, -Slope.halfU + i * len
			local ua, ub = u0 - 1.2, u1 + 1.2 -- chồng mép để không hở ở chỗ gãy
			local v0, v1 = back0 - slopeBend(ua), back0 - slopeBend(ub)
			local f0, f1 = v0 + w, v1 + w
			local cu, cv = (ua + ub) / 2, (v0 + v1 + f0 + f1) / 4
			local seg = sqrt((ub - ua) ^ 2 + (v1 - v0) ^ 2)
			local n = noise(i * 0.77 + k * 3.1, k * 1.9, 5.5)
			table.insert(pieces, {
				tread = k,
				x = Slope.x + cv,
				z = Slope.z + cu,
				yaw = -math.atan2(ub - ua, v1 - v0),
				len = seg,
				depth = w,
				level = level,
				kind = if n < -0.12 then "water" elseif n < 0.05 then "green" else "gold",
				u = cu,
				v = cv,
			})
		end
	end
	WorldLayout.TerracePieces = pieces
	WorldLayout.TerraceBank = 1.5
end

-- Đường tắt tới Terrain: chất liệu theo cột (xem KarstShape.landMaterial)
-- Hang xuyên núi: đầu, cuối, bán kính (khoét khỏi đất liền)
WorldLayout.Tunnels = {
	{ ax = -940, ay = 6.5, az = 880, bx = -800, by = 7, bz = 880, r = 7, name = "HangBacThang", dead = true },
	{ ax = -1075, ay = 7, az = 523, bx = -995, by = 7, bz = 397, r = 8, name = "HangMuiRong" },
}

-- ===================================================================================================
-- ĐẢO ĐÁ VÔI (cột) và Động Ngọc
-- ===================================================================================================
-- Cột là các trụ đá hòa vào nhau (tọa độ tương đối); hole là vòm bay xuyên qua.
local function islet(name: string, x: number, z: number, top: number, seed: number, columns: { Column }, hole: Hole?): Islet
	local reach = 0
	for _, c in columns do
		reach = math.max(reach, sqrt(c.x * c.x + c.z * c.z) + c.radius * (if c.stretch then 1.35 * c.stretch else 1.35) + 10)
	end
	return { name = name, x = x, z = z, reach = math.ceil(reach / 4) * 4, top = top, seed = seed, columns = columns, hole = hole }
end

WorldLayout.LandKarsts = {
	islet("HoaLuA", -380, 960, 216, 111.1, {
		{ x = 0, z = 0, radius = 30, height = 200, leanX = 0.04 },
		{ x = 30, z = 18, radius = 22, height = 130 },
		{ x = -26, z = 22, radius = 18, height = 90 },
	}),
	islet("HoaLuB", -280, 1030, 266, 112.5, {
		{ x = 0, z = 0, radius = 34, height = 250, stretch = 1.4, angle = 0.5 },
		{ x = 36, z = -20, radius = 24, height = 160 },
		{ x = -34, z = 10, radius = 20, height = 100 },
	}),
	islet("HoaLuC", 330, 910, 200, 113.2, {
		{ x = 0, z = 0, radius = 28, height = 185 },
		{ x = -24, z = -18, radius = 20, height = 120 },
	}),
	islet("HoaLuD", 70, 1130, 286, 114.7, {
		{ x = 0, z = 0, radius = 38, height = 270, leanZ = -0.03 },
		{ x = 40, z = 24, radius = 26, height = 170 },
		{ x = -36, z = 18, radius = 24, height = 130 },
	}),
	islet("HoaLuE", -110, 1010, 180, 115.9, {
		{ x = 0, z = 0, radius = 26, height = 165 },
		{ x = 22, z = -20, radius = 18, height = 100 },
	}),
	islet("HoaLuF", 250, 1010, 226, 116.4, {
		{ x = 0, z = 0, radius = 30, height = 210 },
		{ x = -26, z = 22, radius = 20, height = 130 },
		{ x = 26, z = -24, radius = 18, height = 90 },
	}),
	islet("HoaLuG", 110, 960, 140, 117.2, {
		{ x = 0, z = 0, radius = 24, height = 125 },
		{ x = 22, z = 10, radius = 16, height = 80 },
	}),
} :: { Islet }

WorldLayout.Islets = {
	islet("HonDua", -352, -232, 134, 3.1, {
		{ x = 0, z = 0, radius = 26, height = 122, leanX = 0.05 },
		{ x = 27, z = 15, radius = 20, height = 74 },
		{ x = -22, z = 22, radius = 22, height = 46 },
		{ x = 8, z = -28, radius = 17, height = 88 },
	}),
	islet("VomDong", 306, -92, 92, 8.7, {
		{ x = 0, z = 0, radius = 26, height = 80, stretch = 1.75, angle = 0.7 },
		{ x = 34, z = 34, radius = 17, height = 50 },
	}, { angle = 0.7, y = 8, halfWidth = 22, halfHeight = 40 }),
	islet("HonCanh", 330, 60, 96, 5.4, {
		{ x = 0, z = 0, radius = 21, height = 84, leanX = 0.08 },
		{ x = -12, z = 24, radius = 18, height = 52 },
	}),
	islet("VomNam", -230, 220, 104, 14.3, {
		{ x = 0, z = 0, radius = 29, height = 92, stretch = 1.8, angle = 0.1 },
		{ x = -46, z = 14, radius = 18, height = 40 },
	}, { angle = 0.1, y = 10, halfWidth = 25, halfHeight = 46 }),
	islet("HonKiem", -420, 150, 150, 17.7, {
		{ x = 0, z = 0, radius = 24, height = 136, leanZ = -0.04 },
		{ x = 21, z = -18, radius = 19, height = 78 },
		{ x = -23, z = 14, radius = 18, height = 50 },
	}),
	islet("HonRua", -560, -60, 70, 21.2, {
		{ x = 0, z = 6, radius = 38, height = 42 },
		{ x = 30, z = -26, radius = 18, height = 58 },
		{ x = -30, z = 30, radius = 13, height = 26 },
	}),
	islet("HonCong", -540, -340, 108, 25.5, {
		{ x = 0, z = 0, radius = 24, height = 96, leanX = -0.06 },
		{ x = 19, z = 18, radius = 19, height = 48 },
		{ x = -20, z = 12, radius = 15, height = 66 },
	}),
	islet("HonMay", 540, -250, 150, 31.4, {
		{ x = 0, z = 0, radius = 28, height = 138 },
		{ x = -30, z = 10, radius = 21, height = 88 },
		{ x = 27, z = -14, radius = 21, height = 62 },
	}),
	-- Hòn Trống Mái: hai khối nghiêng vào nhau
	islet("TrongMai", 240, 330, 62, 41.2, {
		{ x = -17, z = 0, radius = 14, height = 52, leanX = 0.16 },
		{ x = 18, z = 2, radius = 12, height = 40, leanX = -0.2 },
	}),
	islet("HonBut", -380, 310, 106, 44.8, {
		{ x = 0, z = 0, radius = 21, height = 96 },
		{ x = 18, z = -14, radius = 16, height = 42 },
	}),
	islet("HonDao", 500, 170, 120, 52.6, {
		{ x = 0, z = 0, radius = 24, height = 108, leanZ = 0.06 },
		{ x = -20, z = -20, radius = 17, height = 58 },
		{ x = 16, z = 22, radius = 18, height = 36 },
	}),
	islet("HonNgu", -420, -520, 88, 61.3, {
		{ x = 0, z = 0, radius = 23, height = 74 },
		{ x = -17, z = -16, radius = 17, height = 50 },
	}),
	-- Núi Rồng Mẹ: dãy vách cao làm phông sau lưng bà
	islet("NuiRongMe", 255, -460, 206, 47.7, {
		{ x = 0, z = 0, radius = 30, height = 190, stretch = 1.4, angle = 0.8 },
		{ x = -44, z = 26, radius = 22, height = 140 },
		{ x = 42, z = -28, radius = 24, height = 150 },
		{ x = 4, z = 50, radius = 18, height = 90 },
	}),
	-- Hang thuyền: vòm thấp sát mặt nước, chèo thuyền hay bay lướt vào được
	islet("HangThuyen", -120, -650, 112, 55.5, {
		{ x = 0, z = 0, radius = 30, height = 100, stretch = 1.9, angle = 1.2 },
		{ x = 36, z = 22, radius = 18, height = 60 },
	}, { angle = 1.2, y = 6, halfWidth = 20, halfHeight = 18 }),
	-- Bãi cát và gò cỏ thấp: chỗ đáp cho rồng
	{ name = "BaiCat", kind = "Dome", x = -320, z = 90, reach = 32, top = 8, seed = 70.1, sand = true, columns = { { x = 0, z = 0, radius = 26, height = 8 } } },
	{ name = "BaiDua", kind = "Dome", x = 190, z = 250, reach = 32, top = 8, seed = 73.4, sand = true, columns = { { x = 0, z = 0, radius = 25, height = 7 } } },
	{ name = "BaiSao", kind = "Dome", x = -640, z = 60, reach = 36, top = 10, seed = 77.7, sand = true, columns = { { x = 0, z = 0, radius = 29, height = 8.5 } } },
	{ name = "GoMe", kind = "Dome", x = 255, z = -290, reach = 36, top = 12, seed = 81.9, columns = { { x = 0, z = 0, radius = 30, height = 10 } } },
} :: { Islet }

-- ===== Động Ngọc: một khối núi lớn, chia 16 ô vuông để ghi Terrain dần =====
WorldLayout.Massif = {
	minX = -180, maxX = 108, minZ = -520, maxZ = -232, top = 168,
	columns = { -- tọa độ thật
		{ x = 0, z = -381, radius = 74, height = 112, stretch = 1.58, angle = math.pi / 2 },
		{ x = -104, z = -400, radius = 56, height = 92 },
		{ x = -50, z = -268, radius = 27, height = 104, leanX = 0.04 },
		{ x = 50, z = -272, radius = 26, height = 126, leanX = -0.03 },
		{ x = -34, z = -330, radius = 33, height = 160 },
		{ x = 30, z = -352, radius = 28, height = 138 },
		{ x = 2, z = -300, radius = 30, height = 122 },
		{ x = -46, z = -442, radius = 34, height = 142 },
		{ x = 38, z = -464, radius = 30, height = 120 },
		{ x = -134, z = -432, radius = 27, height = 112 },
		{ x = 4, z = -486, radius = 27, height = 98 },
		{ x = -26, z = -482, radius = 22, height = 104 },
	} :: { Column },
}

WorldLayout.Cave = {
	-- Đường bay chính: cửa miệng rồng (Nam) -> họng -> đại sảnh -> cửa sau (Đông)
	flight = {
		{ x = 0, y = 30, z = -212 },
		{ x = 0, y = 31, z = -262 },
		{ x = 0, y = 34, z = -300 },
		{ x = 0, y = 40, z = -335 },
		{ x = 2, y = 42, z = -400 },
		{ x = 8, y = 43, z = -436 },
		{ x = 36, y = 45, z = -446 },
		{ x = 70, y = 48, z = -444 },
		{ x = 118, y = 52, z = -432 },
	} :: { Point },
	gallery = {
		{ x = 0, y = 38, z = -392 },
		{ x = -40, y = 32, z = -396 },
		{ x = -74, y = 31, z = -399 },
		{ x = -106, y = 31, z = -400 },
	} :: { Point },
	-- Khoảng rỗng: các viên nhộng (đầu, cuối, bán kính hai đầu)
	hollows = {
		{ 0, 30, -220, 0, 31, -262, 27, 27 },
		{ 0, 31, -262, 0, 34, -300, 27, 27 },
		{ 0, 34, -300, 0, 40, -336, 27, 44 },
		{ 0, 40, -336, 2, 42, -440, 46, 46 },
		{ 4, 42, -440, 44, 45, -446, 34, 26 },
		{ 44, 45, -446, 76, 48, -444, 26, 26 },
		{ 76, 48, -444, 124, 52, -431, 26, 34 },
		{ -20, 34, -394, -74, 31, -399, 25, 25 },
		{ -96, 31, -400, -116, 32, -400, 36, 36 },
		{ 0, 6.2, -260, 0, 10.4, -302, 7.5, 7.5 }, -- khoét lối đi bộ trên cầu ván (để cuối: insideCave dựa vào thứ tự)
	} :: { { number } },
	-- Giếng trời: x, z, bán kính, cao độ bắt đầu
	skylights = {
		{ x = 14, z = -388, radius = 12, from = 70 },
		{ x = -8, z = -424, radius = 10, from = 70 },
		{ x = -106, z = -398, radius = 12, from = 50 },
	},
	-- Cột đá chống trần hai bên đại sảnh
	pillars = {
		{ x = -35, z = -346, radius = 7 },
		{ x = 37, z = -364, radius = 8 },
		{ x = -37, z = -432, radius = 8 },
		{ x = 33, z = -410, radius = 6 },
	},
	-- Hồ ngọc bậc thang: x, y, z, bán kính
	pools = {
		{ x = -118, y = 5.2, z = -418, radius = 11 },
		{ x = -103, y = 3.4, z = -424, radius = 8 },
		{ x = -128, y = 7, z = -403, radius = 8 },
		{ x = 30, y = 4.4, z = -345, radius = 8 },
		{ x = -29, y = 4.6, z = -374, radius = 7 },
	},
}

for iz = 0, 3 do
	for ix = 0, 3 do
		table.insert(WorldLayout.Islets, {
			name = "NuiNgoc" .. (iz * 4 + ix + 1),
			kind = "Massif",
			x = -144 + ix * 72,
			z = -268 - iz * 72,
			reach = 36,
			top = WorldLayout.Massif.top,
			seed = 90.3,
			columns = {},
		})
	end
end

-- Lòng sông ngầm uốn nhẹ quanh trục động
function WorldLayout.riverX(z: number): number
	return 9 * math.sin((z + 250) / 42)
end

-- 0 = ngoài trời, 1 = ở sâu trong động. Client dùng để hòa ánh sáng.
function WorldLayout.insideCave(x: number, y: number, z: number): number
	local best = -1e9
	for i, h in WorldLayout.Cave.hollows do
		local ax, ay, az = h[1], h[2], h[3]
		local dx, dy, dz = h[4] - ax, h[5] - ay, h[6] - az
		local t = clamp(((x - ax) * dx + (y - ay) * dy + (z - az) * dz) / (dx * dx + dy * dy + dz * dz), 0, 1)
		local px, py, pz = x - ax - dx * t, y - ay - dy * t, z - az - dz * t
		-- Cửa trước và cửa sau: chỉ tính là "trong" khi đã đi qua mép đá
		local depth = if i == 1 then t * 42 - 22 elseif i == 7 then (1 - t) * 50 - 34 else 40
		best = math.max(best, math.min(h[7] + (h[8] - h[7]) * t + 6 - sqrt(px * px + py * py + pz * pz), depth))
	end
	return clamp(best / 12, 0, 1)
end

-- Cầu ván từ bến Tam quan vào Động Ngọc cho người chưa bay được: dốc thoải đều, luồn dưới đường bay
WorldLayout.CaveBridge = { z0 = -128, y0 = -1.7, z1 = -302, y1 = 2.2, width = 8, spans = 6 }

-- ===================================================================================================
-- Bộ lọc vị trí tự do (dùng để rải đảo phụ và đá biển): trả true nếu chỗ này đã có thứ khác
-- ===================================================================================================
local WALK_POINTS = LEGACY_WALK

local function blocked(x: number, z: number, r: number): boolean
	local d = sqrt(x * x + z * z)
	if d < WorldLayout.Plaza.EdgeRadius + r + 45 or d + r > WorldLayout.Radius - 140 then
		return true
	end
	for _, n in LEGACY_NESTS do
		if (x - n[1]) ^ 2 + (z - n[2]) ^ 2 < (18 + r + 16) ^ 2 then
			return true
		end
	end
	for _, p in WALK_POINTS do
		if (x - p[1]) ^ 2 + (z - p[2]) ^ 2 < (r + 14) ^ 2 then
			return true
		end
	end
	local m = WorldLayout.Massif
	local dx, dz = math.max(m.minX - x, 0, x - m.maxX), math.max(m.minZ - z, 0, z - m.maxZ)
	if sqrt(dx * dx + dz * dz) < r + 24 then
		return true
	end
	local mo = WorldLayout.Mother
	if (x - mo.x) ^ 2 + (z - mo.z) ^ 2 < (mo.radius + r + 14) ^ 2 then
		return true
	end
	-- hành lang cầu Nam và lối Tam quan -> Động Ngọc
	if math.abs(x) < r + 30 and z > 90 and z < 470 then
		return true
	end
	if math.abs(x) < r + 44 and z < -90 and z > -250 then
		return true
	end
	return WorldLayout.landNear(x, z, r + 20)
end

local function filler(name: string, cx: number, cz: number, radius: number, count: number, seed: number, taken: { Islet })
	local rand = rng(seed)
	local made = 0
	local tries = 0
	while made < count and tries < count * 150 do
		tries += 1
		local a, d = rand() * math.pi * 2, sqrt(rand()) * radius
		local x, z = cx + math.cos(a) * d, cz + math.sin(a) * d
		local s = 0.6 + rand() ^ 2 * 0.95 -- nhiều trụ nhỏ, thỉnh thoảng một khối lớn
		local mainR, mainH = (16 + rand() * 12) * s, (54 + rand() * 80) * s
		local cols: { Column } = { { x = 0, z = 0, radius = mainR, height = mainH, leanX = (rand() - 0.5) * 0.12, leanZ = (rand() - 0.5) * 0.12 } }
		for k = 1, 1 + floor(rand() * 2.4) do
			local ang = rand() * math.pi * 2
			local off = mainR * (0.95 + rand() * 0.5)
			table.insert(cols, { x = math.cos(ang) * off, z = math.sin(ang) * off, radius = mainR * (0.5 + rand() * 0.3), height = mainH * (0.3 + rand() * 0.4) })
		end
		local hole: Hole? = nil
		if made % 4 == 2 then
			cols[1].stretch = 1.7
			cols[1].angle = rand() * math.pi
			hole = { angle = cols[1].angle :: number, y = 8, halfWidth = mainR * 0.8, halfHeight = mainH * 0.42 }
		end
		local item = islet(name .. (made + 1), x, z, math.ceil((mainH + 16) / 2) * 2, 100 + seed + made * 3.3, cols, hole)
		-- ô ghi Terrain không quá lớn (dưới 130 nghìn ô) để mỗi lần ghi nhẹ
		local ok = (math.ceil(item.reach / 4) * 2) ^ 2 * math.ceil((item.top + 12) / 4) <= 120000
		if ok then
			for _, other in taken do
				-- ô ghi Terrain không được đè nhau, và hai đảo cách nhau ít nhất 12 stud
				local gap = if other.kind == "Land" then item.reach + other.reach + 8 else item.reach * 0.86 + other.reach * 0.86 + 12
				if (x - other.x) ^ 2 + (z - other.z) ^ 2 < gap * gap or (math.abs(x - other.x) < item.reach + other.reach + 4 and math.abs(z - other.z) < item.reach + other.reach + 4) then
					ok = false
					break
				end
			end
		end
		ok = ok and not blocked(x, z, item.reach * 0.86)
		if ok then
			made += 1
			table.insert(taken, item)
			table.insert(WorldLayout.Islets, item)
		end
	end
end
addLandTiles(WorldLayout.Islets)
do
	-- Các đảo đã đặt tay và ô đất liền cũng phải được giữ chỗ
	local taken: { Islet } = {}
	for _, i in WorldLayout.Islets do
		if i.kind ~= "Massif" then
			table.insert(taken, i)
		end
	end
	-- Vịnh Rồng Hạ: rừng núi đá vôi dày ở Bắc, Tây, Đông
	filler("KBac", -220, -640, 430, 34, 11, taken)
	filler("KDong", 760, -150, 360, 24, 12, taken)
	filler("KTay", -820, -140, 320, 22, 13, taken)
	filler("KTrungTay", -420, -150, 260, 12, 22, taken)
	filler("KTrungDong", 520, -300, 260, 12, 23, taken)
	filler("KDongNam", 760, 360, 260, 14, 14, taken)
	filler("KTayNam", -760, 330, 220, 11, 15, taken)
	filler("KXaBac", 60, -980, 420, 30, 16, taken)
	filler("KXaTay", -1060, -520, 280, 18, 17, taken)
	filler("KXaDong", 1130, -320, 260, 16, 18, taken)
	filler("KXaTayNam", -1150, 160, 160, 9, 19, taken)
	filler("KXaDongNam", 1150, 220, 200, 11, 20, taken)
	filler("KNamSan", 80, 360, 240, 6, 21, taken)
end

-- ===================================================================================================
-- CÔNG TRÌNH: tên mesh, chỗ đứng, hướng, cỡ. Server dựng va chạm theo Footprint; client đặt mesh.
-- ===================================================================================================
-- { rộng (X), cao (Y), sâu (Z) } theo hợp đồng với đội mesh: gốc ở chân giữa vật, mặt trước hướng +Z
WorldLayout.Footprint = {
	WorldPagodaTower = { 46, 110, 46 },
	WorldGateGrand = { 90, 60, 20 },
	WorldWallSeg = { 60, 22, 9 },
	WorldWallTower = { 16, 34, 16 },
	WorldCommunalHouse = { 60, 34, 34 },
	WorldTemple = { 50, 46, 50 },
	WorldStoneBridge = { 14, 8, 60 },
	WorldStiltHouse = { 24, 20, 18 },
	WorldChamTower = { 20, 58, 20 },
	WorldChamGreat = { 44, 112, 44 }, -- vật mốc vùng Chăm; tiền sảnh và bậc nhô thêm 11 stud về phía trước
	WorldLighthouse = { 34, 140, 34 },
	WorldDragonStatue = { 24, 60, 24 },
	WorldDrumMonument = { 46, 52, 18 },
	WorldWaterPavilion = { 26, 26, 26 },
	WorldStoneLantern = { 3, 9, 3 },
	WorldPineTree = { 14, 30, 14 },
	WorldGateRuin = { 30, 24, 6 },
	WorldCliffStairs = { 10, 20, 40 },
	WorldFieldHut = { 6, 8, 6 },
	WorldRiceField = { 12, 3, 12 },
	WorldRiceGold = { 12, 3, 12 },
	WorldRockCliffTree = { 10, 12, 10 },
} :: { [string]: { number } }
WorldLayout.GATE_OPEN = 30 -- lối của WorldGateGrand: 30 x 30

local structs: { Struct } = {}
WorldLayout.Structures = structs
local function faceTo(x: number, z: number, tx: number, tz: number): number
	return math.atan2(tx - x, tz - z)
end
-- on: "land" (y theo đất), "sea" (nổi trên nước), "fixed" (y cho sẵn)
local function put(mesh: string, x: number, z: number, yaw: number, region: string, o: { y: number?, sx: number?, on: string? }?)
	local opt: { y: number?, sx: number?, on: string? } = o or {}
	local on = opt.on or "land"
	local y = opt.y
	if not y then
		y = if on == "sea" then SEA else (WorldLayout.landHeight(x, z))
	end
	table.insert(structs, { mesh = mesh, x = x, y = y :: number, z = z, yaw = yaw, sx = opt.sx or 1, region = region, on = on })
end

-- ---- Cố đô Hoa Lư: thành chữ nhật, bốn cổng, tháp chùa giữa, hai đình, tượng rồng ----
local CITY = { x = 0, z = 640, hx = 180, hz = 150 }
WorldLayout.City = CITY
do
	local R = "HoaLu"
	-- cổng: Bắc, Nam, Đông, Tây (mặt trước ra ngoài)
	put("WorldGateGrand", CITY.x, CITY.z - CITY.hz, math.pi, R)
	put("WorldGateGrand", CITY.x, CITY.z + CITY.hz, 0, R)
	put("WorldGateGrand", CITY.x + CITY.hx, CITY.z, math.pi / 2, R)
	put("WorldGateGrand", CITY.x - CITY.hx, CITY.z, -math.pi / 2, R)
	-- chòi góc
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			put("WorldWallTower", CITY.x + sx * CITY.hx, CITY.z + sz * CITY.hz, faceTo(sx, sz, 0, 0), R)
		end
	end
	-- đoạn tường: lấp khoảng giữa chòi góc (rộng 16) và cổng (rộng 90), kéo giãn cho vừa
	local function wall(fromA: number, toA: number, fixed: number, alongX: boolean, yaw: number)
		local length = math.abs(toA - fromA)
		local n = math.max(1, math.floor(length / 56 + 0.5))
		local seg = length / n
		for i = 1, n do
			local a = math.min(fromA, toA) + (i - 0.5) * seg
			if alongX then
				put("WorldWallSeg", a, fixed, yaw, R, { sx = seg / 60 })
			else
				put("WorldWallSeg", fixed, a, yaw, R, { sx = seg / 60 })
			end
		end
	end
	for _, side in { -1, 1 } do
		wall(CITY.x + 45, CITY.x + CITY.hx - 8, CITY.z + side * CITY.hz, true, 0)
		wall(CITY.x - CITY.hx + 8, CITY.x - 45, CITY.z + side * CITY.hz, true, 0)
		wall(CITY.z + 45, CITY.z + CITY.hz - 8, CITY.x + side * CITY.hx, false, math.pi / 2)
		wall(CITY.z - CITY.hz + 8, CITY.z - 45, CITY.x + side * CITY.hx, false, math.pi / 2)
	end
	put("WorldPagodaTower", CITY.x, CITY.z, 0, R)
	for _, sx in { -1, 1 } do
		put("WorldCommunalHouse", CITY.x + sx * 100, CITY.z - 70, faceTo(sx * 100, -70, 0, 0), R)
		put("WorldCommunalHouse", CITY.x + sx * 100, CITY.z + 78, faceTo(sx * 100, 78, 0, 0), R)
		put("WorldDragonStatue", CITY.x + sx * 44, CITY.z - 110, math.pi, R)
		put("WorldDragonStatue", CITY.x + sx * 34, 432, math.pi, "HoaLu") -- hai bên đầu cầu
	end
	put("WorldGateRuin", -330, 585, math.pi / 2, R)
	put("WorldGateRuin", 300, 560, -math.pi / 2, R)
	put("WorldGateRuin", 0, 960, math.pi, R)
end

-- ---- Cầu đá lớn từ sân xuống đất liền: 5 nhịp dài 60 ----
WorldLayout.Bridges = {
	-- Mesh cầu nằm dọc trục X (dài 60), mặt cầu cao 3,8 ở hai đầu nhịp và 9,2 ở giữa: đặt y = -3,8 để đầu nhịp ngang mặt sân
	{ id = "CauNam", x = 0, z0 = 100, spans = 5, span = 60, y = -3.8, width = 14, rise = 5.4 },
}
for _, b in WorldLayout.Bridges do
	for i = 1, b.spans do
		table.insert(structs, { mesh = "WorldStoneBridge", x = b.x, y = b.y, z = b.z0 + (i - 0.5) * b.span, yaw = math.pi / 2, sx = 1, region = "CauNam", on = "bridge" })
	end
end

-- ---- Tháp Chăm trên đồi cát ----
do
	-- một tháp chính khổng lồ, hai tháp phụ hai bên
	for i, p in { { 950, 574 }, { 920, 622 }, { 984, 626 } } do
		put(if i == 1 then "WorldChamGreat" else "WorldChamTower", p[1], p[2], faceTo(p[1], p[2], 950, 700) + (i - 2) * 0.15 * math.min(i - 1, 1), "ThapCham", { y = SEA + 54 })
	end
end

-- ---- Mũi Rồng: hải đăng và tượng rồng ----
put("WorldLighthouse", -1100, 418, 0, "HaiDang", { y = SEA + 30 })
put("WorldDragonStatue", -1052, 405, faceTo(-1052, 405, -1300, 300), "HaiDang", { y = SEA + 30 }) -- cách hải đăng 50 stud, lệch khỏi trục đường lên mũi

-- ---- Đền Núi Thiên: sân đỉnh cao nhất ----
put("WorldTemple", 760, -700, math.pi / 2, "DenThien", { y = SEA + 354 })
for _, sx in { -1, 1 } do
	put("WorldStoneLantern", 760 + sx * 33, -668, 0, "DenThien", { y = SEA + 354 })
end

-- ---- Rừng tre và bản nhà sàn ----
do
	local c = BAM.village
	for i = 1, 7 do
		local a = i / 7 * math.pi * 2 + 0.3
		local r = 44 + (i % 2) * 14
		local x, z = c.x + math.cos(a) * r, c.z + math.sin(a) * r * 0.8
		put("WorldStiltHouse", x, z, faceTo(x, z, c.x, c.z), "RungTre")
	end
end

-- ---- Tìm chỗ bằng nhất quanh một điểm (cho chòi, nhà) ----
local function flatSpot(cx: number, cz: number, search: number, half: number): (number, number)
	local bx, bz, best = cx, cz, 1e9
	for gx = -search, search, 6 do
		for gz = -search, search, 6 do
			local x, z = cx + gx, cz + gz
			local lo: number, hi: number = 1e9, -1e9
			for _, o in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 }, { 0, 0 } } do
				local h = (WorldLayout.landHeight(x + o[1] * half, z + o[2] * half))
				lo, hi = math.min(lo, h), math.max(hi, h)
			end
			local score = ((hi :: number) - (lo :: number)) + 0.004 * sqrt(gx * gx + gz * gz)
			if lo > SEA + 3 and score < best then
				best, bx, bz = score, x, z
			end
		end
	end
	return bx, bz
end
WorldLayout.flatSpot = flatSpot

-- ---- Ruộng bậc thang: bốn chòi ngay trên các bậc, vài chòi và nhà sàn rải ở phần đồi còn lại (ngoài sườn ruộng) ----
do
	local tt = WorldLayout.TerraceTop
	for _, spec in { { 2, 3 }, { 4, 6 }, { 6, 2 }, { 8, 5 } } do
		for _, p in WorldLayout.TerracePieces do
			if p.tread == spec[1] and p.u == (-WorldLayout.TerraceSlope.halfU + (spec[2] - 0.5) * WorldLayout.TerraceSlope.halfU * 2 / 8) then
				put("WorldFieldHut", p.x, p.z, math.pi / 2, "RuongBacThang", { on = "fixed", y = p.level - 0.1 })
			end
		end
	end
	for i, spec in { { 95, 150 }, { 170, 90 }, { 240, 190 }, { 300, 120 }, { 345, 220 }, { 60, 230 }, { 200, 230 } } do
		local a = math.rad(spec[1])
		local x, z = flatSpot(tt.x + math.cos(a) * spec[2], tt.z + math.sin(a) * spec[2], 24, 4)
		if WorldLayout.onTerraceSlope(x, z) == 0 then
			put("WorldFieldHut", x, z, a + math.pi + i * 0.4, "RuongBacThang")
		end
	end
	for _, spec in { { 150, 170 }, { 200, 150 }, { 270, 150 } } do
		local a = math.rad(spec[1])
		local x, z = flatSpot(tt.x + math.cos(a) * spec[2], tt.z + math.sin(a) * spec[2], 30, 12)
		if WorldLayout.onTerraceSlope(x, z) == 0 then
			put("WorldStiltHouse", x, z, a + math.pi, "RuongBacThang")
		end
	end
end

-- ---- Làng Hoa phía Nam: bản nhà sàn quanh một cây đa, hai hồ, suối chảy ra biển ----
do
	WorldLayout.Village2 = { x = -10, z = 1060 }
	local v = WorldLayout.Village2
	for i = 1, 6 do
		local a = i / 6 * math.pi * 2 + 0.4
		local x, z = flatSpot(v.x + math.cos(a) * 48, v.z + math.sin(a) * 40, 14, 12)
		put("WorldStiltHouse", x, z, faceTo(x, z, v.x, v.z), "LangHoa")
	end
	put("WorldWaterPavilion", -60, 1185, math.pi, "LangHoa", { on = "fixed", y = SEA + 2 })
end

-- Rừng già (cổ thụ dày), đồng hoa: client rải theo các đĩa này
WorldLayout.Forests = { { x = -430, z = 1150, r = 170 }, { x = 470, z = 1240, r = 150 }, { x = -80, z = 760, r = 0 } }
WorldLayout.Meadows = { { x = 310, z = 1215, r = 75 }, { x = -300, z = 1260, r = 65 }, { x = 60, z = 790, r = 55 } }

-- ---- Làng chài nổi và chợ nổi (trên mặt nước, phía Tây) ----
WorldLayout.Village = { x = -480, z = 240 }
WorldLayout.RaftHouses = {} :: { { x: number, z: number, yaw: number, tint: number } }
WorldLayout.Market = { x = -560, z = 330, width = 70, depth = 44, yaw = 0.35 }
do
	local v = WorldLayout.Village
	local rand = rng(77)
	local ring = { { 0, 0 }, { 44, 12 }, { -40, 26 }, { 18, -46 }, { -30, -40 }, { 80, -20 }, { 70, 50 }, { -84, 0 }, { 100, 20 } }
	for i, p in ring do
		table.insert(WorldLayout.RaftHouses, { x = v.x + p[1] + rand() * 8, z = v.z + p[2] + rand() * 8, yaw = rand() * math.pi * 2, tint = i % 3 + 1 })
	end
	-- Cầu ván nối mỗi nhà vào nhà gần nhất đã có, thêm một cầu sang chợ: { x0, z0, x1, z1 } hai đầu ván
	local houses, walks = WorldLayout.RaftHouses, {} :: { { number } }
	WorldLayout.RaftWalks = walks
	for i = 2, #houses do
		local b, a = houses[i], houses[1]
		for j = 2, i - 1 do
			if (houses[j].x - b.x) ^ 2 + (houses[j].z - b.z) ^ 2 < (a.x - b.x) ^ 2 + (a.z - b.z) ^ 2 then
				a = houses[j]
			end
		end
		local dx, dz = b.x - a.x, b.z - a.z
		local length = math.sqrt(dx * dx + dz * dz)
		if length > 24 then
			local k = 11 / length -- chừa bán kính sàn bè ở hai đầu
			table.insert(walks, { a.x + dx * k, a.z + dz * k, b.x - dx * k, b.z - dz * k })
		end
	end
	local m = WorldLayout.Market
	table.insert(walks, { v.x - 20, v.z + 60, m.x + 16, m.z - m.depth / 2 })
	WorldLayout.LiftNet = { x = -350, z = 205, yaw = 0.5 } -- giàn vó khổng lồ, vật mốc của làng chài
	put("WorldWaterPavilion", m.x + 56, m.z + 40, 0, "LangChai", { on = "sea", y = SEA + 2 })
end
put("WorldWaterPavilion", 40, 262, math.pi / 2, "CauNam", { on = "sea", y = SEA + 2 })

-- ---- Trống đồng đứng canh đầu cầu ----
for _, m in WorldLayout.Plaza.Monuments do
	table.insert(structs, { mesh = "WorldDrumMonument", x = m.x, y = 0, z = m.z, yaw = m.yaw, sx = 1, region = "Plaza", on = "fixed" })
end

-- ===================================================================================================
-- ĐƯỜNG MÒN: chuỗi điểm trên đất liền (Terrain lát đá dọc đường), nối cầu với mọi vùng
-- ===================================================================================================
export type Trail = { id: string, width: number, steep: boolean?, pts: { { number } } }
WorldLayout.Trails = {
	{ id = "DauCau", width = 10, pts = { { 0, 420 }, { 0, 490 } } },
	{ id = "ThanDao", width = 12, pts = { { 0, 490 }, { 0, 595 }, { -50, 640 }, { 0, 685 }, { 50, 640 }, { 0, 595 } } },
	{ id = "NamThanh", width = 10, pts = { { 0, 685 }, { 0, 790 }, { 0, 850 } } },
	{ id = "DongThanh", width = 10, pts = { { 50, 640 }, { 180, 640 }, { 300, 620 }, { 440, 640 }, { 540, 700 } } },
	{ id = "TayThanh", width = 10, pts = { { -50, 640 }, { -180, 640 }, { -300, 620 }, { -420, 590 }, { -540, 545 }, { -640, 535 } } },
	{ id = "DenCham", width = 9, pts = { { 540, 700 }, { 700, 650 }, { 830, 610 }, { 950, 640 } } },
	{ id = "NamDong", width = 8, pts = { { 0, 850 }, { 250, 840 }, { 440, 780 }, { 540, 700 } } },
	{ id = "DenMuiRong", width = 9, pts = { { -640, 535 }, { -820, 570 }, { -960, 520 }, { -1085, 430 } } },
	-- đường mòn trong rừng tre: bản làng -> Bìa Rừng -> Suối (qua cầu tre) -> Rừng Sâu -> sân Mộc Tinh
	{ id = "BiaRung", width = 6, pts = { { 540, 700 }, { 566, 776 }, { 608, 845 }, { 700, 805 }, { 700, 905 } } },
	{ id = "BiaNhanh1", width = 5, pts = { { 608, 845 }, { 515, 885 } } }, -- hai nhánh cụt: trảng cấp 2-3 và trảng khó nhất khu
	{ id = "BiaNhanh2", width = 5, pts = { { 700, 905 }, { 605, 940 } } },
	{ id = "BiaSuoi", width = 6, pts = { { 700, 905 }, { 768, 862 }, { 775, 945 }, { 812, 882 } } },
	{ id = "BenSuoi", width = 6, pts = { { 848, 880 }, { 915, 840 }, { 970, 932 }, { 1070, 935 }, { 1020, 835 } } },
	{ id = "LenRungSau", width = 6, pts = { { 775, 945 }, { 780, 1032 }, { 800, 1110 }, { 860, 1195 }, { 762, 1208 } } },
	{ id = "RungSauVong", width = 6, pts = { { 800, 1110 }, { 700, 1100 } } },
	{ id = "RungSauNgang", width = 6, pts = { { 762, 1208 }, { 665, 1200 } } },
	{ id = "VaoSan", width = 6, pts = { { 665, 1200 }, { 600, 1200 } } },
	-- vòng Nam khép kín: từ cổng Nam thành cổ qua Làng Hoa, hồ, đồng hoa, rồi về
	{ id = "VongNam", width = 8, pts = { { 0, 850 }, { -190, 930 }, { -205, 1075 }, { -170, 1105 }, { -10, 1060 }, { 120, 1090 }, { 310, 1090 }, { 360, 1010 }, { 200, 890 }, { 0, 850 } } },
	{ id = "RungGia", width = 7, pts = { { -205, 1075 }, { -320, 1120 }, { -430, 1150 } } },
	{ id = "RungDong", width = 7, pts = { { 310, 1090 }, { 385, 1190 }, { 395, 1260 } } },
	{ id = "DongHoa", width = 6, pts = { { 310, 1090 }, { 310, 1215 } } },
} :: { Trail }

-- Đường mòn lên sân ngắm cảnh ở đỉnh núi bậc thang (mỗi bờ ruộng là một dốc thoai thoải, đi bộ được)
table.insert(WorldLayout.Trails, 1, { id = "LenBacThang", width = 7, pts = { { -540, 545 }, { -600, 700 }, { WorldLayout.TerraceTop.x, WorldLayout.TerraceTop.z } } })

-- Khoảng cách tới đường mòn gần nhất (cho Terrain lát đá)
function WorldLayout.trailDistance(x: number, z: number): number
	local best = 1e9
	for _, t in WorldLayout.Trails do
		local half = t.width / 2
		for i = 1, #t.pts - 1 do
			local a, b = t.pts[i], t.pts[i + 1]
			local dx, dz = b[1] - a[1], b[2] - a[2]
			local len2 = dx * dx + dz * dz
			local u = clamp(((x - a[1]) * dx + (z - a[2]) * dz) / len2, 0, 1)
			local px, pz = x - a[1] - dx * u, z - a[2] - dz * u
			best = math.min(best, sqrt(px * px + pz * pz) - half)
		end
	end
	return best
end

-- ===================================================================================================
-- Vùng có tên (vòng tròn không chồng nhau), chỗ ngắm cảnh, nơi có tên
-- ===================================================================================================
WorldLayout.Regions = {
	{ id = "Plaza", vi = "Quảng trường Trống Đồng", en = "Bronze Drum Plaza", x = 0, z = 0, radius = 125 },
	{ id = "HoaLu", vi = "Cố đô Hoa Lư", en = "Hoa Lu Ancient Capital", x = 0, z = 640, radius = 250 },
	{ id = "VinhRongHa", vi = "Vịnh Rồng Hạ", en = "Dragon Descending Bay", x = -600, z = -330, radius = 290 },
	{ id = "LangChai", vi = "Làng chài và chợ nổi", en = "Floating Village and Market", x = -500, z = 270, radius = 170 },
	{ id = "RuongBacThang", vi = "Ruộng bậc thang Mù Cang Chải", en = "Mu Cang Chai Rice Terraces", x = -660, z = 880, radius = 330 },
	{ id = "LangHoa", vi = "Làng Hoa và rừng già", en = "Flower Village and Old Forest", x = 0, z = 1110, radius = 190 },
	{ id = "RungTre", vi = "Rừng tre và bản nhà sàn", en = "Bamboo Forest and Stilt Village", x = 720, z = 950, radius = 450 },
	{ id = "ThapCham", vi = "Tháp Chăm trên đồi cát", en = "Cham Towers on the Dunes", x = 950, z = 590, radius = 150 },
	{ id = "NuiRongMe", vi = "Núi Rồng Mẹ", en = "Mother Dragon Mountain", x = 255, z = -380, radius = 100 },
	{ id = "DongNgoc", vi = "Động Ngọc", en = "Jade Cave", x = -36, z = -376, radius = 190 },
	{ id = "HaiDang", vi = "Hải đăng Mũi Rồng", en = "Dragon Cape Lighthouse", x = -1050, z = 450, radius = 170 },
	{ id = "DenThien", vi = "Đền Núi Thiên", en = "Heaven Peak Temple", x = 760, z = -700, radius = 250 },
} :: { Region }

WorldLayout.Viewpoints = {
	{ key = "ViewCape", vi = "Mũi Rồng", en = "Dragon Cape View", x = -1020, z = 480 },
	{ key = "ViewTerrace", vi = "Đỉnh bậc thang", en = "Terrace Summit", x = WorldLayout.TerraceTop.x, z = WorldLayout.TerraceTop.z },
}

-- Thác nước: x, z, đỉnh, chân, hướng, độ rộng
WorldLayout.Waterfalls = {
	{ x = -352 + 35, z = -232 + 38, top = 58, foot = -4, yaw = 0.86, width = 1.7 },
	{ x = -106, z = -398, top = 66, foot = 5, yaw = 0.3, width = 1.1 },
	{ x = 62, z = -248, top = 74, foot = -4, yaw = 0.35, width = 1.5 },
	{ x = 70, z = 1166, top = 150, foot = 5, yaw = 0, width = 1.6 }, -- Thác Bạc dưới vách núi Hoa Lư
	{ x = -380, z = 995, top = 130, foot = 5, yaw = 0, width = 1.3 },
	{ x = 835, z = 749, top = 38, foot = -4, yaw = 0, width = 1.5 }, -- thác đầu suối rừng tre, giữa vách đá (BambooLayout.Landmarks)
}

-- Đá biển rải quanh (client đặt mesh, server dựng trụ va chạm vô hình)
WorldLayout.Stacks = {} :: { { x: number, z: number, size: number, yaw: number } }
do
	local rand = rng(4242)
	local n = 0
	while n < 24 do -- ít mà lớn: mỗi cụm là một mốc giữa vịnh
		local a, d = rand() * math.pi * 2, 160 + sqrt(rand()) * 1300
		local x, z = math.cos(a) * d, math.sin(a) * d
		local size = 1.7 + rand() * 2.2
		if not blocked(x, z, size * 14) then
			n += 1
			table.insert(WorldLayout.Stacks, { x = x, z = z, size = size, yaw = rand() * math.pi * 2 })
		end
	end
end

-- Thuyền neo: có khối va chạm của server
WorldLayout.Junks = {
	{ x = -78, z = -150, yaw = 0.5, solid = true },
	{ x = 96, z = -118, yaw = -0.7, solid = true },
	{ x = 226, z = -36, yaw = 2.6, solid = true },
	{ x = -76, z = 290, yaw = 1.9, solid = true },
	{ x = 420, z = -200, yaw = -1.1, solid = true },
	{ x = -296, z = 130, yaw = 0.9, solid = true },
	{ x = -450, z = -110, yaw = -2.2, solid = true },
	{ x = 700, z = 120, yaw = 0.4, solid = true },
	{ x = 880, z = -300, yaw = 2.0, solid = true },
	{ x = -900, z = 10, yaw = 1.0, solid = true },
	{ x = 120, z = -560, yaw = 0.2, solid = true },
	{ x = -700, z = -460, yaw = -0.6, solid = true },
}
WorldLayout.Sampans = {
	{ x = -30, z = -126, yaw = 0.8 }, { x = 26, z = -146, yaw = -0.4 }, { x = -400, z = 260, yaw = 2.1 },
	{ x = -520, z = 190, yaw = 0.4 }, { x = -440, z = 330, yaw = 1.4 }, { x = -600, z = 270, yaw = -0.8 },
	{ x = -540, z = 380, yaw = 0.3 }, { x = -610, z = 330, yaw = -1.1 }, { x = -470, z = 160, yaw = 2.6 },
	{ x = 120, z = 190, yaw = 0.3 }, { x = -110, z = 150, yaw = -1.1 }, { x = 560, z = 20, yaw = 1.3 },
	{ x = 420, z = 360, yaw = 2.2 }, { x = -250, z = -80, yaw = 0.7 },
}

-- ===================================================================================================
-- ĐƯỜNG BAY VÒNG SÁNG: một lượt quanh Sảnh và rừng đá gần đó, khoảng 125 giây ở tốc độ 45 (các đảo khác quá xa, không đặt vòng)
-- ===================================================================================================
WorldLayout.Rings = {
	{ x = 0, y = 20, z = -98 }, -- lọt ô giữa Tam quan
	{ x = 20, y = 32, z = -165 },
	{ x = 150, y = 70, z = -232 },
	{ x = 255, y = 110, z = -290 }, -- lượn trên lưng Rồng Mẹ
	{ x = 420, y = 160, z = -360 },
	{ x = 620, y = 190, z = -330 },
	{ x = 720, y = 150, z = -120 }, -- vòng ra rừng đá phía Đông
	{ x = 680, y = 110, z = 90 },
	{ x = 560, y = 130, z = -60 },
	{ x = 420, y = 113, z = -227 },
	{ x = 306, y = 20, z = -92 }, -- Vòm Đông (bay từ Đông Bắc xuống Tây Nam)
	{ x = 190, y = 45, z = 40 },
	{ x = 270, y = 70, z = 230 },
	{ x = 200, y = 80, z = 400 },
	{ x = 0, y = 40, z = 440 }, -- trên bến Nam
	{ x = -190, y = 70, z = 400 },
	{ x = -230, y = 20, z = 220 }, -- Vòm Nam
	{ x = -232, y = 38, z = 125 },
	{ x = -330, y = 74, z = 50 },
	{ x = -540, y = 120, z = 40 }, -- vòng ra biển phía Tây
	{ x = -720, y = 170, z = -200 },
	{ x = -580, y = 170, z = -450 },
	{ x = -330, y = 160, z = -600 }, -- rừng đá phía Bắc
	{ x = -120, y = 170, z = -740 },
	{ x = 90, y = 190, z = -660 },
	{ x = 150, y = 190, z = -520 },
	{ x = 0, y = 196, z = -380 }, -- trên nóc Động Ngọc
	{ x = -150, y = 110, z = -200 },
	{ x = -40, y = 34, z = -4 }, -- về lại mặt trống
} :: { Point }

-- ===== Nơi có tên: biển chỉ đường, dịch chuyển, bản đồ. yaw theo CFrame.Angles(0, yaw, 0). =====
WorldLayout.Places = {
	{ key = "Plaza", vi = "Quảng trường Trống Đồng", en = "Bronze Drum Plaza", x = 0, y = 4, z = 20, yaw = 0 },
	{ key = "EggShrine", vi = "Chùa Trứng Một Cột", en = "One-Pillar Egg Shrine", x = -41, y = 4, z = -41, yaw = math.pi / 4 },
	{ key = "Handbook", vi = "Bia Sổ Tay Rồng", en = "Dragon Handbook Stele", x = 41, y = 4, z = -41, yaw = -math.pi / 4 },
	{ key = "NestsWest", vi = "Xóm Tổ Tây", en = "West Nests", x = (WorldLayout.NestBridges[5].ax + WorldLayout.NestBridges[5].bx) / 2, y = 5, z = (WorldLayout.NestBridges[5].az + WorldLayout.NestBridges[5].bz) / 2, yaw = math.pi / 2 },
	{ key = "NestsEast", vi = "Xóm Tổ Đông", en = "East Nests", x = (WorldLayout.NestBridges[2].ax + WorldLayout.NestBridges[2].bx) / 2, y = 5, z = (WorldLayout.NestBridges[2].az + WorldLayout.NestBridges[2].bz) / 2, yaw = -math.pi / 2 },
	{ key = "Mother", vi = "Rồng Mẹ say ngủ", en = "Sleeping Mother Dragon", x = 255, y = 12, z = -222, yaw = 0 },
	{ key = "MotherMtn", vi = "Núi Rồng Mẹ", en = "Mother Dragon Mountain", x = 255, y = 250, z = -460, yaw = 0 },
	{ key = "Cave", vi = "Động Ngọc", en = "Jade Cave", x = 0, y = 30, z = -205, yaw = 0 },
	{ key = "BoatCave", vi = "Hang Thuyền", en = "Boat Cave", x = -120, y = 8, z = -650, yaw = 0 },
	{ key = "Sword", vi = "Hòn Kiếm", en = "Sword Rock", x = -420, y = 40, z = 190, yaw = 0 },
	{ key = "Village", vi = "Làng chài nổi", en = "Floating Village", x = -480, y = 4, z = 240, yaw = 0 },
	{ key = "Market", vi = "Chợ nổi", en = "Floating Market", x = -560, y = 4, z = 330, yaw = 0 },
	{ key = "SouthArch", vi = "Vòm Nam", en = "South Arch", x = -230, y = 24, z = 130, yaw = math.pi },
	{ key = "EastArch", vi = "Vòm Đông", en = "East Arch", x = 340, y = 25, z = -135, yaw = 0 },
	{ key = "TrongMai", vi = "Hòn Trống Mái", en = "Rooster and Hen Rocks", x = 240, y = 30, z = 290, yaw = math.pi },
	{ key = "Bridge", vi = "Cầu đá Nam", en = "South Stone Bridge", x = 0, y = 12, z = 262, yaw = 0 },
	{ key = "HoaLu", vi = "Cố đô Hoa Lư", en = "Hoa Lu Ancient Capital", x = 0, y = 8, z = 470, yaw = math.pi },
	{ key = "Pagoda", vi = "Tháp chùa Hoa Lư", en = "Hoa Lu Pagoda", x = 0, y = 8, z = 600, yaw = 0 },
	{ key = "Bamboo", vi = "Rừng tre", en = "Bamboo Forest", x = 540, y = 20, z = 700, yaw = 0 },
	{ key = "BiaRung", vi = "Bìa Rừng", en = "Forest Edge", x = 592, y = 20, z = 800, yaw = 0 },
	{ key = "SuoiDomDom", vi = "Suối Đom Đóm", en = "Firefly Brook", x = 830, y = 20, z = 900, yaw = 0 },
	{ key = "RungSau", vi = "Rừng Sâu", en = "Deep Forest", x = 765, y = 40, z = 1060, yaw = 0 },
	{ key = "SanMocTinh", vi = "Sân Mộc Tinh", en = "Mộc Tinh Court", x = 650, y = 40, z = 1145, yaw = 0 },
	{ key = "DuneRidge", vi = "Sống cát", en = "Dune Ridge", x = 800, y = 30, z = 560, yaw = 0 },
	{ key = "Cham", vi = "Tháp Chăm", en = "Cham Towers", x = 950, y = 54, z = 660, yaw = 0 },
	{ key = "Terraces", vi = "Ruộng bậc thang Mù Cang Chải", en = "Mu Cang Chai Rice Terraces", x = -520, y = 40, z = 780, yaw = 0 },
	{ key = "TerraceTop", vi = "Đỉnh bậc thang", en = "Terrace Summit", x = WorldLayout.TerraceTop.x, y = 80, z = WorldLayout.TerraceTop.z, yaw = 0 },
	{ key = "LangHoa", vi = "Làng Hoa", en = "Flower Village", x = -10, y = 12, z = 1060, yaw = 0 },
	{ key = "HoSen", vi = "Hồ Sen", en = "Lotus Lake", x = -60, y = 12, z = 1130, yaw = 0 },
	{ key = "HoGuong", vi = "Hồ Gương", en = "Mirror Lake", x = 215, y = 12, z = 1110, yaw = 0 },
	{ key = "ThacBac", vi = "Thác Bạc", en = "Silver Falls", x = 70, y = 12, z = 1200, yaw = 0 },
	{ key = "RungGia", vi = "Rừng già", en = "Old Forest", x = -380, y = 12, z = 1150, yaw = 0 },
	{ key = "DongHoa", vi = "Đồng hoa", en = "Flower Meadow", x = 310, y = 12, z = 1215, yaw = 0 },
	{ key = "RungDong", vi = "Rừng cổ thụ Đông", en = "East Old Forest", x = 470, y = 12, z = 1240, yaw = 0 },
	{ key = "Cape", vi = "Mũi Rồng", en = "Dragon Cape", x = -1060, y = 30, z = 450, yaw = 0 },
	{ key = "Lighthouse", vi = "Hải đăng", en = "Lighthouse", x = -1100, y = 30, z = 440, yaw = 0 },
	{ key = "Temple", vi = "Đền Núi Thiên", en = "Heaven Peak Temple", x = 760, y = 352, z = -660, yaw = 0 },
	{ key = "PeakBase", vi = "Chân Núi Thiên", en = "Heaven Peak Foot", x = 700, y = 10, z = -700, yaw = 0 },
	{ key = "NorthKarst", vi = "Rừng đá Bắc", en = "North Karst Forest", x = -220, y = 40, z = -640, yaw = 0 },
	{ key = "WestIsle", vi = "Đảo Tây", en = "West Isle", x = -560, y = 40, z = -60, yaw = 0 },
	{ key = "EastIsle", vi = "Hòn Đảo", en = "Peach Rock", x = 500, y = 112, z = 170, yaw = 0 },
	{ key = "FarEast", vi = "Rừng đá Đông", en = "East Karst Forest", x = 640, y = 40, z = -60, yaw = 0 },
	{ key = "FarNorth", vi = "Vịnh Bắc", en = "North Bay", x = 40, y = 40, z = -900, yaw = 0 },
	{ key = "FarWest", vi = "Vịnh Tây", en = "West Bay", x = -820, y = 40, z = -140, yaw = 0 },
} :: { Place }
-- Chỗ nằm trên đất liền thì nâng cao hơn mặt đất một chút để không chìm
for _, p in WorldLayout.Places do
	local g = WorldLayout.landHeight(p.x, p.z)
	if g > SEA then
		p.y = math.max(p.y, g + 4)
	end
end

-- Mọi số ở trên là tọa độ gốc (một khối đất liền). Bản đồ chơi thật là các đảo tách rời: Islands dời từng phần, một lần, tại đây.
local Islands: any = if game
	then require(game:GetService("ReplicatedStorage").DBB.Islands)
	else (require :: any)("./Islands")
-- Phần chỉ có sau khi dời
export type Isle = { id: string, vi: string, en: string, ox: number, oz: number, x: number, z: number, r: number, land: boolean, dock: boolean? }
export type Arrival = { x: number, y: number, z: number, yaw: number }
type Placed = {
	Source: typeof(WorldLayout),
	Islands: { Isle },
	Arrivals: { [string]: Arrival },
	islandAt: (x: number, z: number, margin: number?) -> Isle?,
	refuge: (x: number, z: number) -> (string, Arrival?),
	move: (x: number, z: number) -> (number, number),
	spots: (list: { { number } }) -> { { number } },
}
return Islands.apply(WorldLayout) :: typeof(WorldLayout) & Placed
