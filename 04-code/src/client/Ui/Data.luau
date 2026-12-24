--!strict
-- Data: chỗ DUY NHẤT giao diện chạm vào dữ liệu của đội khác (hồ sơ V2, khu vực, định nghĩa nhiệm vụ, luật chỉ số, ấn).
-- Mọi thứ qua pcall(require) và có số tạm theo tài liệu 06, nên module bên kia chưa có thì giao diện vẫn chạy.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ProfileStore = require(script.Parent.Parent.ProfileStore)

local Data = {}

local shared = ReplicatedStorage:WaitForChild("DBB")

local function optional(path: { string }): any
	local node: Instance? = shared
	for _, name in path do
		node = if node then node:FindFirstChild(name) else nil
	end
	if node and node:IsA("ModuleScript") then
		local ok, result = pcall(require, node)
		if ok then
			return result
		end
		warn("[DBB] Giao diện không nạp được " .. table.concat(path, ".") .. ": " .. tostring(result))
	end
	return nil
end

function Data.profile(): any
	return ProfileStore.get()
end

-- Điểm chỉ số chưa cộng của rồng chính (thuộc tính server ghi)
function Data.points(): number
	local value = game:GetService("Players").LocalPlayer:GetAttribute("Points")
	return if type(value) == "number" then value else 0
end

-- Khu vực của Rừng tre (06 mục 6): id, cấp đề nghị. Tọa độ lấy từ BambooLayout nếu đã có.
local AREAS = {
	{ id = "BiaRung", levelMin = 1, levelMax = 7, boss = false },
	{ id = "SuoiDomDom", levelMin = 7, levelMax = 14, boss = false },
	{ id = "RungSau", levelMin = 14, levelMax = 20, boss = false },
	{ id = "SanMocTinh", levelMin = 15, levelMax = 20, boss = true },
}
export type Area = { id: string, levelMin: number, levelMax: number, boss: boolean, x: number?, z: number? }

function Data.areas(): { Area }
	local layout = optional({ "BambooLayout" })
	local list: { Area } = {}
	for _, base in AREAS do
		local area: Area = { id = base.id, levelMin = base.levelMin, levelMax = base.levelMax, boss = base.boss }
		for _, real in if layout and type(layout.Areas) == "table" then layout.Areas else {} do
			if real.id == base.id then
				area.levelMin, area.levelMax, area.x, area.z = real.levelMin or area.levelMin, real.levelMax or area.levelMax, real.x, real.z
			end
		end
		table.insert(list, area)
	end
	return list
end

function Data.areaPosition(id: string): Vector3?
	local layout = optional({ "BambooLayout" })
	for _, area in Data.areas() do
		if area.id == id and area.x and area.z then
			local y = if layout and type(layout.groundAt) == "function" then layout.groundAt(area.x, area.z) else 0
			return Vector3.new(area.x, y, area.z)
		end
	end
	return nil
end

function Data.quest(id: string): { goal: number?, area: string? }?
	local quests = optional({ "Balance", "Quests" })
	if quests and type(quests.get) == "function" then
		return quests.get(id)
	end
	return nil
end

-- Số sau khi cộng điểm: StatRules.preview của LOI, thiếu thì tính theo 06 mục 3 (máu và mana +1%, tấn công +0,5% mỗi điểm)
export type Preview = { hp: number, mana: number, atk: number, skill: number, power: number }
function Data.preview(dragon: any, add: { hp: number, atk: number, skill: number, mana: number }): Preview
	local rules = optional({ "StatRules" })
	if rules and type(rules.preview) == "function" then
		local ok, result = pcall(rules.preview, dragon, add)
		if ok and type(result) == "table" then
			return result :: any
		end
	end
	local stats = dragon.stats or { hp = 0, atk = 0, skill = 0, mana = 0 }
	local power = ProfileStore.powerOf(dragon)
	local base = power / (1 + 0.01 * stats.hp + 0.005 * stats.atk + 0.005 * stats.skill + 0.01 * stats.mana)
	return {
		hp = math.floor(base * 10 * (1 + 0.01 * (stats.hp + add.hp)) + 0.5),
		mana = math.floor(base * (1 + 0.01 * (stats.mana + add.mana)) + 0.5),
		atk = math.floor(base * (1 + 0.005 * (stats.atk + add.atk)) + 0.5),
		skill = math.floor(base * (1 + 0.005 * (stats.skill + add.skill)) + 0.5),
		power = math.floor(power + 0.5),
	}
end

export type Row = { kind: string, id: string, have: number, need: number, area: string? }
function Data.evolution(dragon: any): { ok: boolean, rows: { Row } }
	local rules = optional({ "Balance", "Evolution" })
	if rules and type(rules.requirements) == "function" then
		local ok, result = pcall(rules.requirements, dragon, Data.profile())
		if ok and type(result) == "table" then
			return result :: any
		end
	end
	-- Số tạm theo 06 mục 5: cấp 20, thanh tẩy 40 quái, hạ 1 tinh anh, gom nhựa Mộc Tinh
	local profile = Data.profile()
	local items = if profile and profile.items then profile.items else {}
	local level = ProfileStore.levelOf(dragon)
	local rows: { Row } = {
		{ kind = "Level", id = "Level", have = level, need = 20 },
		{ kind = "Kill", id = "MangTinh", have = 0, need = 40, area = "BiaRung" },
		{ kind = "Elite", id = "TreTramDot", have = 0, need = 1, area = "RungSau" },
		{ kind = "Item", id = "NhuaThieng", have = items.NhuaThieng or 0, need = 5, area = "SanMocTinh" },
	}
	local done = true
	for _, row in rows do
		done = done and row.have >= row.need
	end
	return { ok = done, rows = rows }
end

-- Ấn: bậc 1..3 (Đồng, Bạc, Vàng). Thiếu Balance/Seals thì dùng bảng 06 mục 7.
local SEAL_FALLBACK: { [string]: { stat: string, pct: { number } } } = {
	RenThieng = { stat = "hp", pct = { 4, 8, 12 } },
	SongNgam = { stat = "mana", pct = { 4, 8, 12 } },
	TrauDa = { stat = "hp", pct = { 4, 8, 12 } },
	KhienDong = { stat = "atk", pct = { 3, 6, 9 } },
	LuaHo = { stat = "skill", pct = { 3, 6, 9 } },
	LongTroi = { stat = "atk", pct = { 2, 4, 6 } },
}
export type SealStat = { stat: string, pct: number }
function Data.sealKinds(): { string }
	local seals = optional({ "Balance", "Seals" })
	if seals and type(seals.KINDS) == "table" then
		return seals.KINDS
	end
	return { "RenThieng", "SongNgam", "TrauDa", "KhienDong", "LuaHo", "LongTroi" }
end
function Data.sealStat(kind: string, tier: number): SealStat
	local seals = optional({ "Balance", "Seals" })
	if seals and type(seals.stat) == "function" then
		local ok, result = pcall(seals.stat, kind, tier)
		if ok and type(result) == "table" then
			return result :: any
		end
	end
	local info = SEAL_FALLBACK[kind] or SEAL_FALLBACK.RenThieng
	return { stat = info.stat, pct = info.pct[tier] or 0 }
end
function Data.shardCost(): number
	local seals = optional({ "Balance", "Seals" })
	return if seals and type(seals.SHARDS_COST) == "number" then seals.SHARDS_COST else 60
end

return Data
