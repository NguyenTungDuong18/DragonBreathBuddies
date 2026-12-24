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

export type Zone = { id: string, price: number, minX: number, maxX: number, minZ: number, maxZ: number }

local Config = {
	Elements = { "Fire", "Ice", "Storm", "Wind" }, -- thứ tự hiện trong bảng chọn rồng

	Breath = {
		Duration = 2, -- thổi tối đa (giây)
		Cooldown = 1, -- nghỉ sau khi thổi (giây)
		TickInterval = 0.25, -- nhịp trừ máu (giây)
		Range = 32, -- tầm thổi tính từ nhân vật (stud)
		RidingRange = 46, -- đang cưỡi thì thổi xa hơn vì bay nhanh
		RangeTolerance = 6, -- nới thêm trên server để bù trễ mạng
		BasePower = 10, -- sức hơi = sát thương mỗi giây
		MaxRequestsPerSecond = 5,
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

	-- Độ hiếm: weight = phần trăm khi ấp, power = sức hơi cấp 1, release = XP khi thả rồng trùng
	Rarity = {
		Common = { weight = 60, power = 10, release = 15 },
		Rare = { weight = 25, power = 14, release = 30 },
		Epic = { weight = 11, power = 20, release = 80 },
		Legendary = { weight = 3.5, power = 30, release = 300 },
		Mythic = { weight = 0.5, power = 45, release = 1000 },
	} :: { [string]: { weight: number, power: number, release: number } },

	Hearts = { DailyMax = 60 }, -- Tim Rồng kiếm được mỗi ngày

	Egg = {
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

	-- Trưởng thành: XP tới cấp kế = XpBase * cấp ^ XpExponent
	Growth = {
		XpBase = 12,
		XpExponent = 1.45,
		XpPerHealth = 0.6, -- ngọc 30 máu = 18 XP
		FusionXp = 5,
		PowerPerLevel = 0.1,
		MaxLevel = 50,
		Stages = { -- xếp từ nhỏ tới lớn
			{ name = "Baby", from = 1, power = 1 },
			{ name = "Youth", from = 10, power = 1.5 },
			{ name = "Adult", from = 25, power = 2.25 },
		},
	},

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
