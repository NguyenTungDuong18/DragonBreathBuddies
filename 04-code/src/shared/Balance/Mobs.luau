--!strict
-- Mobs: số của từng loại quái. hp, damage, xp là số ở cấp 1; cấp L nhân LevelGrowth^(L-1) (xem CombatRules).
-- hp chọn theo thời gian hạ đúng cấp: thường 3-6 giây, tinh anh 20-30 giây.
export type Shape = "Circle" | "Cone" | "Line" | "Ring"
export type Attack = {
	range: number, -- bắt đầu gồng khi mục tiêu trong tầm này (stud)
	windup: number, -- giây báo trước, vệt đỏ vẽ trong khoảng này
	cooldown: number, -- nghỉ giữa hai đòn (giây)
	shape: Shape,
	radius: number?, -- Circle, Ring: bán kính ngoài
	angle: number?, -- Cone: góc cả nón (độ)
	width: number?, -- Line: bề rộng; Ring: bề dày vòng
	speed: number?, -- Ring: tốc độ lan (stud/giây)
	gaps: { { angle: number, width: number } }?, -- Ring: khe hở (độ so với hướng quái)
	dive: boolean?, -- lao tới cuối vạch rồi mới trúng (Cú Mộc)
}
export type Mob = {
	level: { min: number, max: number },
	tier: "normal" | "elite" | "boss" | "object",
	hp: number,
	damage: number,
	speed: number, -- tốc độ đi (stud/giây); đuổi nhanh gấp 1.4
	radius: number,
	height: number,
	aggro: number, -- thấy người trong tầm này thì đuổi
	leash: number, -- đi quá chừng này khỏi chỗ sinh thì về
	fly: number?, -- bay lơ lửng cách đất chừng này
	attack: Attack?,
	xp: number,
	gold: number,
	threshold: number, -- phần máu phải gây để nhận thưởng
	maxRewarded: number, -- tối đa số người nhận
	respawn: { number }?, -- { thấp, cao } giây
	vi: string,
	en: string,
}

return {
	MangTinh = {
		level = { min = 1, max = 7 },
		tier = "normal",
		hp = 40,
		damage = 6,
		speed = 8,
		radius = 1.6,
		height = 3,
		aggro = 28,
		leash = 60,
		attack = { range = 5, windup = 0.6, cooldown = 2.2, shape = "Cone", angle = 80 },
		xp = 20,
		gold = 3,
		threshold = 0.2,
		maxRewarded = 5,
		respawn = { 6, 10 },
		vi = "Măng Tinh",
		en = "Sprout Imp",
	},
	CuMoc = {
		level = { min = 7, max = 14 },
		tier = "normal",
		hp = 50,
		damage = 8,
		speed = 12,
		radius = 2,
		height = 4,
		aggro = 36,
		leash = 70,
		fly = 5,
		attack = { range = 20, windup = 0.8, cooldown = 3.2, shape = "Line", width = 4, dive = true },
		xp = 23,
		gold = 4,
		threshold = 0.2,
		maxRewarded = 5,
		respawn = { 6, 10 },
		vi = "Cú Mộc",
		en = "Wood Owl",
	},
	TreGay = {
		level = { min = 14, max = 20 },
		tier = "normal",
		hp = 55,
		damage = 9,
		speed = 7,
		radius = 2,
		height = 6,
		aggro = 30,
		leash = 60,
		attack = { range = 14, windup = 0.9, cooldown = 3, shape = "Line", width = 3.5 },
		xp = 23,
		gold = 5,
		threshold = 0.2,
		maxRewarded = 5,
		respawn = { 6, 10 },
		vi = "Tre Gãy",
		en = "Broken Bamboo",
	},
	TreTramDot = {
		level = { min = 16, max = 20 },
		tier = "elite",
		hp = 250,
		damage = 14,
		speed = 6,
		radius = 3.5,
		height = 9,
		aggro = 34,
		leash = 70,
		attack = {
			range = 16,
			windup = 1.2,
			cooldown = 4,
			shape = "Ring",
			radius = 16,
			width = 3,
			speed = 24,
			gaps = { { angle = 0, width = 40 }, { angle = 180, width = 40 } },
		},
		xp = 85,
		gold = 25,
		threshold = 0.1,
		maxRewarded = 5,
		respawn = { 30, 45 },
		vi = "Tre Trăm Đốt",
		en = "Hundred-Knot Bamboo",
	},
	MocTinh = {
		level = { min = 20, max = 20 },
		tier = "boss",
		hp = 22600,
		damage = 0, -- đòn của boss nằm ở Balance/Boss.luau
		speed = 5,
		radius = 8,
		height = 30,
		aggro = 120,
		leash = 140,
		xp = 1500,
		gold = 400,
		threshold = 0.03,
		maxRewarded = 99,
		vi = "Mộc Tinh",
		en = "Wood Spirit",
	},
	GocTreMa = {
		level = { min = 20, max = 20 },
		tier = "object",
		hp = 900,
		damage = 0,
		speed = 0,
		radius = 2.2,
		height = 9,
		aggro = 0,
		leash = 0,
		xp = 0,
		gold = 0,
		threshold = 0.03,
		maxRewarded = 99,
		vi = "Gốc Tre Ma",
		en = "Ghost Stump",
	},
	ReTroi = {
		level = { min = 20, max = 20 },
		tier = "object",
		hp = 150,
		damage = 0,
		speed = 0,
		radius = 2,
		height = 6,
		aggro = 0,
		leash = 0,
		xp = 0,
		gold = 0,
		threshold = 0,
		maxRewarded = 0,
		vi = "Rễ Trói",
		en = "Binding Root",
	},
} :: { [string]: Mob }
