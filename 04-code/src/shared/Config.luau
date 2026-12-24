--!strict
-- Config: mọi con số cân bằng nằm ở đây.

-- Đội World giữ vị trí các vùng trong WorldLayout. Chưa có file đó (hoặc chạy test ngoài Roblox) thì dùng vùng tạm.
local function readLayout(): any
	local module = if script then script.Parent and script.Parent:FindFirstChild("WorldLayout") else nil
	if module and module:IsA("ModuleScript") then
		local ok, layout = pcall(require :: any, module)
		if ok and type(layout) == "table" then
			return layout
		end
	end
	return {}
end
local layout = readLayout()

-- Bảng cân bằng nằm ở Balance/*. Trong Roblox nạp theo script.Parent, trong lune nạp theo đường dẫn.
local function balance(name: string): any
	local source: any = if script then (script.Parent :: any).Balance[name] else "./Balance/" .. name
	return (require :: any)(source)
end
local skillData = balance("Skills")
local LEVEL_GROWTH = 1.05 -- sức tăng 5% mỗi cấp, cộng dồn; rồng, quái và đường cong XP dùng chung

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

export type Shape = "Circle" | "Cone" | "Line" | "Ring"

-- Quái: số ở cấp 1; cấp L nhân LevelGrowth^(L-1). Xem Balance/Mobs.luau.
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
export type MobDef = {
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

export type Zone = { id: string, price: number, minX: number, maxX: number, minZ: number, maxZ: number }

local Config = {
	Elements = { "Fire", "Ice", "Storm", "Wind" }, -- thứ tự hiện trong bảng chọn rồng

	Breath = {
		Duration = 2, -- cũ, FusionService/BuddyService còn dùng tới khi gỡ
		Cooldown = 1,
		TickInterval = 0.25,
		Range = 32,
		RidingRange = 46,
		RangeTolerance = 6,
		BasePower = 10, -- sức hơi = sát thương mỗi giây của rồng Thường cấp 1
		MaxRequestsPerSecond = 5,
		Tick = skillData.breath.tick,
		ConeRange = skillData.breath.range,
		HalfAngle = skillData.breath.halfAngle,
		MaxTargets = skillData.breath.maxTargets,
		ConeTolerance = skillData.breath.rangeTolerance,
		Element = skillData.breath.element :: { [string]: { [string]: number } },
		AimPerSecond = 10, -- BreathAim tối đa mỗi giây
	},

	Fusion = {
		Window = 1.0, -- hai hơi thở lệch nhau tối đa (giây)
		Range = 30, -- hai người cách nhau tối đa (stud)
		Cooldown = 6, -- hồi chiêu mỗi người (giây)
		Multiplier = 2, -- (Sa + Sb) x 2
		StormRadius = 16,
		StormDuration = 3, -- tổng thời gian gây sát thương (giây)
		StormTicks = 10, -- mỗi 0.3 giây một nhịp, khớp nhịp trúng đòn của hiệu ứng
		StormDelay = 0.4, -- chờ hiệu ứng tụ lại rồi mới gây sát thương
	},

	-- Độ hiếm: weight = phần trăm khi ấp, power = sức hơi cấp 1 (hệ số 1,00 / 1,10 / 1,22 / 1,35 / 1,50), release = XP khi thả rồng trùng
	Rarity = {
		Common = { weight = 60, power = 10, release = 15 },
		Rare = { weight = 25, power = 11, release = 30 },
		Epic = { weight = 11, power = 12.2, release = 80 },
		Legendary = { weight = 3.5, power = 13.5, release = 300 },
		Mythic = { weight = 0.5, power = 15, release = 1000 },
	} :: { [string]: { weight: number, power: number, release: number } },

	Hearts = { DailyMax = 60 }, -- Tim Rồng kiếm được mỗi ngày

	Egg = {
		Price = 60, -- Vảy Vàng một quả (Mốc 8 làm lại bảng quay)
		PityAt = 40, -- 39 quả liền không ra Huyền thoại trở lên thì quả thứ 40 chắc chắn ra
		RevealTime = 14, -- cảnh nở trứng đầu tiên dài nhất chừng này giây rồi rồng tự đi theo
		Cooldown = 1.5, -- giữa hai lần ấp, chống bấm nhầm hai lần
	},

	Dragons = {
		Max = 150, -- giữ hồ sơ gọn, thả bớt rồng trùng khi đầy
		ReleaseZoneFactor = 5, -- rồng vùng 2 đắt trứng hơn nên thả được nhiều XP hơn
	},

	Profile = {
		SchemaVersion = 1,
		AutosaveSeconds = 180,
		LockSeconds = 600, -- khóa phiên hết hạn nếu server sập mà không kịp mở khóa
		LockWaitSeconds = 45, -- chờ server cũ lưu xong khi người chơi vừa đổi server
	},

	-- Số theo vùng. Vị trí trong bảng là số thứ tự vùng.
	ZoneStats = {
		{ crystalHealth = 30, crystalGold = 5, eggPrice = 60, eggPower = 1 },
		{ crystalHealth = 120, crystalGold = 26, eggPrice = 500, eggPower = 1.6, zoneId = "DongNgoc" },
	} :: { { crystalHealth: number, crystalGold: number, eggPrice: number, eggPower: number, zoneId: string? } },

	Crystal = {
		RespawnTime = 5,
	},

	Reward = {
		HeartsPerFusion = 1,
		IdleSeconds = 60, -- đứng yên quá lâu thì ngừng thưởng
	},

	-- Bé Khói: rồng phụ giúp người chơi đang một mình
	Buddy = {
		FirstDelay = 8,
		Interval = 30,
		StudioFirstDelay = 3,
		StudioInterval = 10,
		JoinDelay = 0.35, -- thổi sau người chơi một nhịp ngắn
		StayAfterFusion = 4.5,
		RejoinDelay = 5, -- bạn thật vừa rời đi thì chờ chút rồi mới tới
		FusionScale = 0.6,
	},

	-- Lớn lên. Đường cong cấp nằm ở GrowthRules, tính từ Anchors (phút) x KillsPerMinute x XP một quái thường.
	Growth = {
		MaxLevel = 50,
		LevelGrowth = LEVEL_GROWTH,
		EvolveAt = { 20, 50 }, -- cấp trần của giai đoạn 1 và 2; chưa tiến hóa thì không lên quá
		OverflowLevels = 2, -- chưa tiến hóa: XP dồn lại tối đa chừng này cấp
		CompanionShare = 0.5, -- rồng phụ đi theo nhận chừng này phần XP của rồng chính
		KillsPerMinute = 8, -- người đánh quái đúng cấp hạ được chừng này con mỗi phút
		NormalXp = 20, -- XP một quái thường cấp 1
		-- { cấp, phút tới đó, phút mỗi cấp tại đó } theo mục 5 của tài liệu V2
		Anchors = {
			{ 5, 3.0, 1.1 }, { 10, 10.6, 2.3 }, { 15, 26.5, 4.9 }, { 20, 60, 9.5 }, { 25, 114, 14.2 },
			{ 30, 198, 21.1 }, { 35, 324, 31.5 }, { 40, 510, 46.9 }, { 45, 786, 72 }, { 50, 1200, 102 },
		} :: { { number } },
		-- Dùng cho client cũ cho tới khi chuyển sang dragon.stage (Mốc 7 gỡ)
		Stages = {
			{ name = "Baby", from = 1, power = 1 },
			{ name = "Youth", from = 20, power = 1 },
			{ name = "Adult", from = 50, power = 1 },
		},
	},

	-- Bốn chỉ số: hp, atk (tấn công thường), skill (tấn công chiêu), mana
	Stats = {
		PerLevel = 3,
		Max = 100,
		LevelGrowth = LEVEL_GROWTH,
		PerPoint = { hp = 0.01, atk = 0.005, skill = 0.005, mana = 0.01 } :: { [string]: number },
		BaseHp = 100,
		BaseMana = 100,
		-- pha loãng phần cộng từ trang bị: tới 40% trọn vẹn, 40-80% một nửa, trên 80% một phần tư
		Dilute = { { 0.4, 1 }, { 0.8, 0.5 }, { math.huge, 0.25 } } :: { { number } },
	},

	Combat = {
		GoldPerLevel = 0.1, -- vàng quái tăng 10% (cấp 1) mỗi cấp
		DownSeconds = 8,
		ManaRegen = 5, -- mỗi giây
		HpRegenOutOfCombat = 0.08, -- phần máu tối đa hồi mỗi giây sau HpRegenIdleAfter giây không đánh
		HpRegenIdleAfter = 5,
		LevelDealt = 0.92, -- quái cao hơn mình 1 cấp: gây ra x0.92 và nhận vào x1.08
		LevelTaken = 1.08,
		ElementAdvantage = 1.25,
		XpFloor = 0.3, -- vùng thấp hơn 10 cấp còn 30% kinh nghiệm
		XpStep = 0.07,
		Beats = { Fire = "Wind", Wind = "Storm", Storm = "Ice", Ice = "Fire" } :: { [string]: string },
		MaxAimDistance = 400, -- aim xa hơn thì bỏ
		AimTolerance = 4, -- sai số giữa tầm client báo và tầm server tính
		LagCompensation = 0.2, -- bù trễ tối đa (giây)
		Dash = { distance = 14, seconds = 0.28, immune = 0.35, cooldown = 3 },
		MaxAttackersPerPlayer = 3, -- tối đa số quái cùng ra đòn vào một người
		HighAltitude = 25, -- bay cao hơn thì quái bắn trả
		MobAiHz = 10,
		MobActiveRange = 160, -- chỉ chạy AI cho quái có người trong tầm này
		MobMoveRange = 260,
		MobSeparation = 1.1, -- khoảng cách tách nhau tính theo tổng bán kính
		Respawn = { 6, 10 },
		StunBind = 2,
		MaxMobs = 120,
		Purify = 1.2, -- giây ở trạng thái Purify trước khi xóa
		TravelBlock = 5, -- vừa đánh trong chừng này giây thì không dùng Travel
	},

	Mobs = balance("Mobs") :: { [string]: MobDef },
	Skills = skillData.skills :: { [string]: Skill },
	Fusion2 = skillData.fusion,
	Boss = balance("Boss"),
	Items = balance("Items"),

	-- Cưỡi và bay (stud/giây)
	Ride = {
		GroundSpeed = 28,
		FlySpeed = 45,
		ClimbSpeed = 24, -- giữ nút nhảy
		DescendSpeed = 24,
		TakeOffSpeed = 26,
		SeatHeight = 4.4, -- chỉ dùng tới khi đo được chỗ ngồi thật của rồng
		LandHeight = 2.2, -- còn cách mặt đất chừng này và bay chậm thì đáp
		LandSpeed = 20,
		FallSpeed = 22, -- xuống rồng giữa trời thì rơi nhẹ như lông vũ
	},

	-- Server kiểm tra chuyển động; lỏng hơn số thật để không phạt nhầm người mạng chậm
	Motion = {
		Window = 1, -- so vị trí trong 1 giây gần nhất
		MaxWalk = 34,
		MaxRide = 80,
		Grace = 2.5, -- vừa xuống rồng vẫn còn đà
		CeilingTolerance = 15,
		BorderTolerance = 20,
	},

	World = {
		SeaLevel = -4,
		Radius = (layout.Radius or 420) :: number, -- bay ra quá thì bị gió đẩy về
		Ceiling = (layout.Ceiling or 250) :: number,
		ShoreDelay = 1, -- rơi xuống nước chừng này giây thì được đưa lên bờ
	},

	-- Vùng đất là hộp trên mặt phẳng XZ. price = 0 nghĩa là mở sẵn.
	Zones = (layout.Zones or {
		{ id = "DongNgoc", price = 800, minX = -430, maxX = 430, minZ = -430, maxZ = -285 },
	}) :: { Zone },

	-- Đường đua vòng sáng
	Rings = {
		Radius = 10,
		Tolerance = 3,
		TimeLimit = 200, -- giữa vòng đầu và vòng cuối: đường đua qua mọi vùng, bay một lượt khoảng 150 giây ở tốc độ 45
		Gold = 40,
		Xp = 60,
		Cooldown = 45, -- nghỉ trước khi được thưởng lại
	},

	Client = {
		EffectDistance = 200,
		MaxFullTornadoes = 4,
		ViewportDragons = true, -- xem rồng 3D trong bảng; tắt thì dùng hình vẽ
		OutlineDistance = 60, -- rồng của người khác xa hơn thì bỏ viền
		StudioLocale = "vi" :: string?, -- chạy trong Studio luôn hiện tiếng Việt; nil = theo máy
	},

	Debug = { TornadoDistance = 16 },
}

return Config
