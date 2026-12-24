--!strict
-- Ctx: những gì Story cần từ phần còn lại của server. Host.luau dựng bản thật từ các Service, bài kiểm tra dựng bản giả.
-- Các service nhận ctx kiểu any (module Roblox và lune không chung được cách require kiểu); đây là tài liệu hợp đồng và Host kiểm đủ trường.
-- Vị trí là bảng { x, y, z } thuần số để logic chạy được trong lune; Host đổi sang Vector3 ở biên.
export type Pos = { x: number, y: number, z: number }
export type Stats = { hp: number, atk: number, skill: number, mana: number }
export type Dragon = { id: string, species: string, level: number, xp: number, stage: number, stats: Stats, sealId: string? }
export type Seal = { id: string, kind: string, tier: number }
export type Profile = {
	dragons: { Dragon },
	mainId: string?,
	companionId: string?,
	items: { [string]: number },
	seals: { Seal },
	bossShards: { [string]: number },
	quests: { active: { [string]: number }, done: { [string]: boolean }, tracked: string? },
	bossKills: { [string]: number },
	titles: { [string]: boolean },
	tutorial: { [string]: boolean },
	whistleAt: number,
}
export type Session = {
	profile: Profile,
	main: Dragon?,
	companion: Dragon?,
	element: string?,
	power: number, -- sức phun hơi
	skillPower: number, -- sức chiêu
}
export type MobInfo = {
	id: string,
	kind: string,
	tier: string,
	level: number,
	hp: number,
	hpMax: number,
	x: number,
	y: number,
	z: number,
	radius: number,
	dead: boolean,
	immune: boolean,
}
export type Down = {
	id: string,
	kind: string,
	tier: string,
	level: number,
	x: number,
	y: number,
	z: number,
	winners: { number },
	paid: { [number]: { gold: number, xp: number } },
}
export type Override = { levelCap: number?, reviveAfter: number?, reviveAt: Pos? }
export type Arena = {
	x: number,
	y: number,
	z: number,
	radius: number,
	rim: number,
	stumps: { Pos },
	entrance: Pos, -- chỗ vào sân, cũng là chỗ tỉnh lại
	yaw: number, -- hướng boss nhìn lúc ngủ (về phía cổng)
}
export type Species = { element: string, rarity: string, basePower: number }

export type Ctx = {
	now: () -> number,
	random: () -> number, -- [0, 1)
	isStudio: () -> boolean,
	testServer: () -> boolean, -- server riêng để thử (VIP server)
	ownerId: () -> number, -- chủ game, hoặc chủ server thử
	log: (line: string) -> (),
	-- mạng
	fireAll: (remote: string, payload: any) -> (),
	fireTo: (userId: number, remote: string, payload: any) -> (),
	notice: (userId: number?, key: string, args: { [string]: any }?) -> (), -- nil: mọi người
	-- người chơi
	userIds: () -> { number },
	session: (userId: number) -> Session?,
	name: (userId: number) -> string,
	position: (userId: number) -> Pos?,
	attr: (userId: number, name: string) -> any,
	setAttr: (userId: number, name: string, value: any) -> (),
	sync: (userId: number) -> (), -- gửi ProfileSync
	refresh: (userId: number) -> (), -- tính lại sức, máu và attribute của rồng chính
	species: (id: string) -> Species?,
	gold: (userId: number) -> number,
	addGold: (userId: number, amount: number) -> (), -- âm thì trừ; Host không để xuống dưới 0
	addXp: (userId: number, amount: number) -> (),
	addLevels: (userId: number, count: number) -> (),
	evolve: (userId: number, dragon: Dragon) -> boolean,
	hatch: (userId: number, element: string) -> (),
	setBonus: (userId: number, bonus: { hp: number, atk: number, skill: number, mana: number }) -> (),
	setBreathScale: (userId: number, mult: number, untilAt: number) -> (),
	borrowMount: (userId: number, untilAt: number?) -> (), -- cưỡi Rồng Cổ tạm; nil là xuống
	-- chiến đấu
	combat: {
		damage: (userId: number, amount: number, from: Pos, kind: string, by: string?) -> number,
		hpMax: (userId: number) -> number,
		isDown: (userId: number) -> boolean,
		heal: (userId: number, amount: number) -> (),
		addMana: (userId: number, amount: number) -> (),
		stun: (userId: number, seconds: number) -> (),
		unstun: (userId: number) -> (),
		setOverride: (userId: number, override: Override?) -> (),
		revive: (userId: number) -> (),
		onDown: (listener: (userId: number, by: string?) -> ()) -> (),
	},
	-- quái
	mobs: {
		spawn: (kind: string, x: number, y: number, z: number, level: number, options: { yaw: number?, hp: number?, immune: boolean? }?) -> string?,
		get: (id: string) -> MobInfo?,
		list: () -> { MobInfo },
		remove: (id: string) -> (),
		damage: (id: string, amount: number, userId: number?, kind: string) -> number,
		heal: (id: string, amount: number) -> (),
		setImmune: (id: string, on: boolean) -> (),
		setTakenMult: (id: string, mult: number) -> (),
		setAttr: (id: string, name: string, value: any) -> (),
		setPose: (id: string, x: number, y: number, z: number, yaw: number) -> (),
		slow: (id: string, pct: number, seconds: number) -> (),
		freeze: (id: string, seconds: number) -> (),
		vuln: (id: string, mult: number, seconds: number) -> (),
		pull: (id: string, cx: number, cz: number, distance: number) -> (),
		burn: (id: string, userId: number, dps: number, seconds: number) -> (),
		contributions: (id: string) -> { [number]: number },
		onDown: (listener: (Down) -> ()) -> (),
	},
	onCast: (listener: (userId: number, slot: number, targets: { string }) -> ()) -> (),
	-- bản đồ
	arena: Arena,
	areaAt: (x: number, z: number) -> string?,
	groundAt: (x: number, z: number) -> number,
}

return {}
