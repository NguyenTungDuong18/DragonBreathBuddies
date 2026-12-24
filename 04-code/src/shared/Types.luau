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

export type SettingsView = { music: boolean, sound: boolean, quality: string?, reduced: boolean? }

export type ProfileView = {
	dragons: { Dragon },
	mainId: string?,
	pity: number, -- số quả liên tiếp chưa ra Huyền thoại
	discovered: { [string]: boolean },
	settings: SettingsView,
	tutorial: { [string]: boolean },
	saving: boolean, -- false: đang chơi bằng hồ sơ tạm, thoát ra là mất
}

return {}
