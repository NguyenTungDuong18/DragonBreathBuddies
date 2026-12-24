--!strict
-- Skills: số của 8 chiêu, phun hơi và Hợp Hơi. Mọi sát thương = hệ số (coef) x sức của rồng, tính bằng "giây phun hơi":
-- coef 3 nghĩa là bằng 3 giây phun hơi trúng một mục tiêu. CHIEU (hiệu ứng) đọc cùng bảng này, không chép số.
export type Skill = {
	element: string,
	slot: number, -- 1 hoặc 2
	mana: number,
	cooldown: number,
	kind: "Ball" | "Beam" | "Vortex" | "Burst" | "Chain" | "Step",
	coef: number, -- sát thương mỗi lần trúng một mục tiêu
	maxTargets: number,
	range: number,
	speed: number?, -- stud/giây, đạn bay
	width: number?, -- bề rộng đường đạn
	radius: number?, -- bán kính nổ hoặc vùng
	duration: number?, -- giây tồn tại
	count: number?, -- số nhát
	gap: number?, -- giây giữa các nhát
	delay: number?, -- trễ trước khi nổ
	hops: number?, -- số mục tiêu xích sét
	jump: number?, -- tầm nhảy xích
	step: number?, -- giây mỗi bước xích
	ticks: number?, -- số nhịp gây sát thương
	burnRadius: number?,
	burnTime: number?,
	burnCoef: number?, -- đốt: hệ số mỗi giây
	slowPct: number?,
	slowTime: number?,
	freezeTime: number?, -- boss chỉ bị làm chậm
	pull: number?, -- Bão Cuốn: tốc độ hút (stud/giây)
}

local skills: { [string]: Skill } = {
	FireBall = {
		element = "Fire", slot = 1, mana = 20, cooldown = 6, kind = "Ball",
		coef = 2.9, maxTargets = 6, range = 60, speed = 90, radius = 8,
		burnRadius = 6, burnTime = 3, burnCoef = 0.6,
	},
	FireCoil = {
		element = "Fire", slot = 2, mana = 35, cooldown = 14, kind = "Beam",
		coef = 7.5, maxTargets = 8, range = 45, speed = 75, width = 9, duration = 0.6,
	},
	WindBlade = {
		element = "Wind", slot = 1, mana = 20, cooldown = 6, kind = "Beam",
		coef = 2.0, maxTargets = 6, range = 55, speed = 110, width = 5, count = 3, gap = 0.15,
	},
	WindVortex = {
		element = "Wind", slot = 2, mana = 35, cooldown = 14, kind = "Vortex",
		coef = 1.7, maxTargets = 10, range = 40, radius = 14, duration = 2.5, ticks = 5, pull = 18,
	},
	IceLance = {
		element = "Ice", slot = 1, mana = 20, cooldown = 6, kind = "Beam",
		coef = 5.2, maxTargets = 6, range = 60, speed = 120, width = 4, slowPct = 40, slowTime = 3,
	},
	IceGarden = {
		element = "Ice", slot = 2, mana = 35, cooldown = 14, kind = "Burst",
		coef = 8.1, maxTargets = 10, range = 0, radius = 16, delay = 0.35, freezeTime = 2, slowPct = 50, slowTime = 3,
	},
	StormChain = {
		element = "Storm", slot = 1, mana = 20, cooldown = 6, kind = "Chain",
		coef = 5.2, maxTargets = 4, range = 45, hops = 4, jump = 18, step = 0.08,
	},
	StormStep = {
		element = "Storm", slot = 2, mana = 35, cooldown = 14, kind = "Step",
		coef = 8.3, maxTargets = 10, range = 30, radius = 9, delay = 0.1,
	},
}

return {
	skills = skills,
	-- Phun hơi: nón trước miệng, mỗi nhịp gây coef x sức x tick lên tối đa maxTargets con.
	-- mult: khác biệt nhỏ giữa 4 hệ. Lửa đốt thêm, Băng làm chậm, Sét lan, Gió xa hơn.
	breath = {
		tick = 0.2,
		range = 26, -- stud, tính từ miệng
		halfAngle = 18, -- độ
		maxTargets = 3,
		rangeTolerance = 6, -- nới trên server để bù trễ mạng
		element = {
			Fire = { mult = 1.00, burnCoef = 0.10, burnTime = 2 },
			Wind = { mult = 1.00, range = 1.15 },
			Ice = { mult = 0.97, slowPct = 15, slowTime = 1 },
			Storm = { mult = 0.95, arc = 0.25 }, -- arc: nhịp có 25% lan thêm một con ngoài nón
		},
	},
	-- Hợp Hơi cá nhân: (sức chính + 0.5 x sức phụ) x 12 x hệ số cặp. Hồi chiêu 45 giây.
	fusion = {
		cooldown = 45,
		secondaryShare = 0.5,
		scale = 12,
		castTime = 3.2, -- từ lúc bấm tới lúc chiêu nổ là 1.6 giây (diễn hoạt), xem FusionScene
		hitDelay = 1.6,
		radius = 14,
		range = 40,
		pairs = {
			FireTornado = { mult = 1.0, elements = { "Fire", "Wind" } },
			SteamSpring = { mult = 0.7, elements = { "Fire", "Ice" } },
			PlasmaCannon = { mult = 1.4, elements = { "Fire", "Storm" } },
			CrystalRain = { mult = 0.9, elements = { "Ice", "Storm" } },
			AuroraSnow = { mult = 0.6, elements = { "Ice", "Wind" } },
			ThunderSpout = { mult = 1.0, elements = { "Storm", "Wind" } },
			Resonance = { mult = 0.8, elements = {} }, -- cùng hệ
		},
	},
}
