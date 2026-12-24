--!strict
-- Types: hình dạng dữ liệu gửi qua mạng.
export type BreathBegan = {
	key: string, -- "p<userId>" là rồng của người chơi, "k<userId>" là Bé Khói
	element: string,
	targetId: string, -- "" nếu thổi vào khoảng không
	at: number,
	endsAt: number,
}

export type BreathEnded = { key: string, readyAt: number }

export type FusionFired = {
	recipe: string,
	position: Vector3, -- điểm trên mặt đất, chân cơn lốc
	elements: { string }, -- hai nguyên tố, cùng thứ tự với from
	from: { Vector3 }, -- vị trí hai rồng, lửa trước gió sau
	keys: { string }, -- khóa hai rồng, cùng thứ tự với from
	at: number,
	scale: number, -- 1 = đầy đủ, 0.6 = làm cùng Bé Khói
}

export type Reward = { gold: number, hearts: number, xp: number, position: Vector3? }

export type Evolved = { userId: number, stage: string }

export type Stats = { hp: number, atk: number, skill: number, mana: number }

-- Một con rồng trong bộ sưu tập (cũng là dạng lưu vào DataStore)
export type Dragon = {
	id: string,
	species: string, -- id trong Species, ví dụ "FireCommon"
	level: number,
	xp: number,
	nameKey: string, -- key trong DragonNames
	locked: boolean,
	zone: number, -- trứng của vùng nào, quyết định hệ số sức gốc
	trained: boolean, -- đã từng làm rồng chính
	stage: number, -- 1 Bé, 2 Thiếu niên, 3 Trưởng thành; đổi khi tiến hóa, không suy ra từ cấp
	stats: Stats, -- điểm đã cộng
	autoStats: boolean,
	overflowXp: number, -- XP dồn lại khi chưa tiến hóa
	sealId: string?, -- Ấn đang đeo
}

export type Hatched = {
	userId: number,
	dragonId: string,
	species: string,
	rarity: string,
	element: string,
	isNew: boolean, -- loài mới trong Sổ Tay
	isFirst: boolean, -- quả trứng đầu tiên của người chơi
	position: Vector3, -- chỗ đặt trứng, trên mặt đất
}

export type SettingsView = { [string]: any } -- khóa hợp lệ ở ProfileSchema.SETTINGS

export type Seal = { id: string, kind: string, tier: number }
export type Quests = { active: { [string]: number }, done: { [string]: boolean }, tracked: string? }

export type ProfileView = {
	dragons: { Dragon },
	mainId: string?,
	pity: number, -- số quả liên tiếp chưa ra Huyền thoại
	discovered: { [string]: boolean },
	settings: SettingsView,
	tutorial: { [string]: boolean },
	saving: boolean, -- false: đang chơi bằng hồ sơ tạm, thoát ra là mất
	companionId: string?,
	items: { [string]: number },
	seals: { Seal },
	bossShards: { [string]: number },
	freeReset: boolean,
	quests: Quests,
	bossKills: { [string]: number },
	titles: { [string]: boolean },
	whistleAt: number,
}

-- Chiến đấu. Vị trí là Vector3 thế giới, thời điểm là giờ server (Workspace:GetServerTimeNow()).
export type Shape = "Circle" | "Cone" | "Line" | "Ring"

export type BreathBeganV2 = { key: string, element: string, aim: Vector3, at: number }
export type BreathEndedV2 = { key: string }
export type BreathAim = { key: string, aim: Vector3 }
export type SkillFired = {
	key: string,
	skill: string,
	origin: Vector3,
	aim: Vector3,
	targets: { string }?,
	at: number,
	seed: number,
}
export type SkillDenied = { slot: number, reason: "Mana" | "Cooldown" | "Down" | "Locked" }
export type Hit = { id: string, amount: number, kind: "Breath" | "Skill" | "Burn" | "Fusion", strong: boolean }
export type MobAct = {
	id: string,
	act: string,
	at: number,
	hitAt: number,
	shape: Shape,
	origin: Vector3,
	yaw: number,
	range: number,
	radius: number,
	angle: number,
	points: { { angle: number, width: number } }?, -- Ring: khe hở
}
export type PlayerHit = { amount: number, from: Vector3, kind: string, hp: number }
export type PlayerDown = { userId: number, by: string?, untilAt: number }
export type MobDown = { id: string, kind: string, position: Vector3, by: { number } }
export type RewardV2 = { gold: number, xp: number, items: { { id: string, count: number } }?, position: Vector3?, source: string }
export type LevelUp = { userId: number, level: number, points: number }
export type FusionStarted = {
	userId: number,
	pair: string,
	main: string,
	companion: string,
	origin: Vector3,
	aim: Vector3,
	at: number,
	duet: boolean,
}
export type BossEvent = { kind: "Soon" | "Appear" | "Phase" | "Low" | "Down" | "Reset", boss: string, area: string, at: number, names: { string }? }
export type ZoneBless = { area: string, untilAt: number }

return {}
