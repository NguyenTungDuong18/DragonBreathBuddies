--!strict
-- Ctx: những gì Story cần từ phần còn lại của server. Host.luau dựng bản thật từ các Service, tests/storyfake.luau dựng bản giả.
-- Các service nhận ctx kiểu any (module Roblox và lune không chung được cách require kiểu); đây là hợp đồng, Host được kiểm kiểu theo nó.
-- Vị trí là bảng { x, y, z } thuần số để logic chạy được trong lune; Host đổi sang Vector3 ở biên.
export type Pos = { x: number, y: number, z: number }
export type Stats = { hp: number, atk: number, skill: number, mana: number }
export type Item = { id: string, count: number }
export type Amount = { gold: number?, xp: number?, items: { Item }? }
export type MobInfo = {
	id: string,
	kind: string,
	tier: string,
	level: number,
	element: string?,
	hp: number,
	hpMax: number,
	x: number,
	y: number,
	z: number,
	radius: number,
	slow: number, -- 0..1 đang bị làm chậm
}
export type Down = {
	id: string,
	kind: string,
	tier: string,
	level: number,
	x: number,
	y: number,
	z: number,
	winners: { number }, -- người đủ ngưỡng, đã nhận vàng và XP gốc
	paid: { [number]: { gold: number, xp: number } },
}
export type Override = { levelCap: number, reviveAfter: number, reviveAt: Pos }
export type Arena = {
	x: number,
	y: number,
	z: number,
	radius: number,
	rim: number,
	stumps: { Pos },
	entrance: Pos, -- chỗ vào sân, cũng là chỗ tỉnh lại
}

export type Ctx = {
	now: () -> number,
	random: () -> number, -- [0, 1)
	isStudio: () -> boolean,
	isTestServer: () -> boolean, -- server riêng
	ownerId: () -> number,
	log: (line: string) -> (),
	-- mạng: bảng Pos ở cấp đầu của payload được đổi sang Vector3
	fireAll: (remote: string, payload: any) -> (),
	fireTo: (userId: number, remote: string, payload: any) -> (),
	notice: (userId: number, key: string) -> (),
	species: (id: string) -> { id: string, element: string, basePower: number }?,
	-- người chơi
	userIds: () -> { number },
	session: (userId: number) -> any, -- PlayerService.Session hoặc nil
	name: (userId: number) -> string,
	position: (userId: number) -> Pos?,
	look: (userId: number) -> (number, number), -- hướng nhìn đơn vị trên mặt phẳng XZ
	attr: (userId: number, name: string) -> any,
	setAttr: (userId: number, name: string, value: any) -> (),
	sync: (userId: number) -> (), -- gửi ProfileSync
	save: (userId: number) -> (), -- xin lưu hồ sơ sớm
	refresh: (userId: number) -> (), -- tính lại sức, máu, attribute
	grant: (userId: number, amount: Amount, source: string, position: Pos?) -> (),
	evolve: (userId: number, dragon: any) -> boolean,
	setCompanion: (userId: number, dragon: any?) -> (),
	mount: (userId: number, on: boolean) -> (), -- lên lưng Rồng Cổ hoặc xuống rồng, không cần Thiếu niên
	travel: (userId: number, area: string) -> boolean,
	combat: {
		damage: (userId: number, amount: number, from: Pos, kind: string, by: string?) -> number,
		hpMax: (userId: number) -> number,
		isDown: (userId: number) -> boolean,
		heal: (userId: number, amount: number) -> (),
		addMana: (userId: number, amount: number) -> (),
		stun: (userId: number, seconds: number) -> (),
		unstun: (userId: number) -> (),
		setImmune: (userId: number, seconds: number) -> (),
		setOverride: (userId: number, override: Override?) -> (),
		useFusion: (userId: number, cooldown: number) -> string?, -- nil là được và đã tính hồi chiêu; chuỗi là lý do từ chối
	},
	mobs: {
		spawn: (kind: string, at: Pos, level: number, options: { yaw: number?, hp: number?, immune: boolean? }?) -> string?,
		get: (id: string) -> MobInfo?, -- nil nếu không còn sống
		near: (x: number, z: number, radius: number) -> { MobInfo }, -- gần nhất trước
		remove: (id: string) -> (),
		damage: (id: string, amount: number, userId: number, kind: string) -> number,
		heal: (id: string, amount: number) -> (),
		setImmune: (id: string, on: boolean) -> (),
		setTakenMult: (id: string, mult: number) -> (),
		setAttr: (id: string, name: string, value: any) -> (),
		setState: (id: string, state: string) -> (),
		setPose: (id: string, x: number, y: number, z: number, yaw: number) -> (),
		slow: (id: string, pct: number, seconds: number) -> (),
		freeze: (id: string, seconds: number) -> (),
		vuln: (id: string, mult: number, seconds: number) -> (),
		pull: (id: string, cx: number, cz: number, distance: number) -> (),
		onDown: (listener: (Down) -> ()) -> (),
	},
	onCast: (listener: (userId: number, slot: number, targets: { string }) -> ()) -> (),
	-- bản đồ
	arena: Arena,
	areaAt: (x: number, z: number) -> string?,
	groundAt: (x: number, z: number) -> number,
}

return {}
