--!strict
-- Data: chỗ DUY NHẤT giao diện chạm vào dữ liệu của đội khác (hồ sơ V2, khu vực, định nghĩa nhiệm vụ, luật chỉ số, ấn).
-- Mọi thứ qua pcall(require) và có số tạm theo tài liệu 06, nên module bên kia chưa có thì giao diện vẫn chạy.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Boss = require(ReplicatedStorage.DBB.Balance.Boss)
local Config = require(ReplicatedStorage.DBB.Config)
local Items = require(ReplicatedStorage.DBB.Balance.Items)
local Mobs = require(ReplicatedStorage.DBB.Balance.Mobs)
local Skills = require(ReplicatedStorage.DBB.Balance.Skills)
local Strings = require(script.Parent.Parent.Strings)
local Species = require(ReplicatedStorage.DBB.Species)
local StatRules = require(ReplicatedStorage.DBB.StatRules)
local Types = require(ReplicatedStorage.DBB.Types)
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
			local ok, y = pcall(layout.groundAt, area.x, area.z)
			return Vector3.new(area.x, if ok then y else 0, area.z)
		end
	end
	return nil
end

function Data.quest(id: string): { goal: number?, area: string? }?
	local quests = optional({ "Balance", "Quests" })
	if quests then
		local ok, result = pcall(quests.get, id)
		if ok then
			return result
		end
	end
	return nil
end

-- Số sau khi cộng điểm (và sau khi đeo Ấn: bonus = phần trăm 0..1 mỗi chỉ số), tính bằng đúng StatRules mà server dùng
export type Preview = { hp: number, mana: number, atk: number, skill: number, power: number }
function Data.preview(dragon: Types.Dragon, add: Types.Stats?, bonus: { [string]: number }?): Preview
	local stats = StatRules.add(dragon.stats, add or StatRules.empty())
	local more = bonus or {}
	local level = ProfileStore.levelOf(dragon)
	local rules = Config.Stats
	local info = Species.get(dragon.species)
	local zone = Config.ZoneStats[dragon.zone] or Config.ZoneStats[1]
	local base = (if info then info.basePower else 10) * zone.eggPower
	return {
		hp = StatRules.hpMax(level, stats, more.hp or 0, rules),
		mana = StatRules.manaMax(stats, more.mana or 0, rules),
		atk = math.floor(StatRules.power(base, level, "atk", stats, more.atk or 0, rules) + 0.5),
		skill = math.floor(StatRules.power(base, level, "skill", stats, more.skill or 0, rules) + 0.5),
		power = math.floor(ProfileStore.powerOf(dragon) + 0.5),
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

-- Ấn: Balance/Items.seals { boss, stat ("hp" | "mana" | "atk" | "skill" | "both"), pct = {Đồng, Bạc, Vàng} theo phần trăm 0..1 }
local SEAL_ORDER = { "RenThieng", "SongNgam", "TrauDa", "KhienDong", "LuaHo", "LongTroi" }
function Data.sealKinds(): { string }
	return SEAL_ORDER
end
function Data.sealInfo(kind: string): { boss: string, stat: string, pct: { number } }
	return Items.seals[kind] or Items.seals.RenThieng
end
function Data.shardCost(): number
	return Boss.rewards.shardsToExchange
end
function Data.mergeCount(): number
	return Items.mergeCount
end

-- Tên quái hoặc boss: quái đã có vi/en trong Balance/Mobs, boss chưa làm thì lấy khóa Boss_<id> ở Strings
function Data.mobName(kind: string): string
	local mob = (Mobs :: any)[kind]
	if mob then
		return Strings.pick(mob)
	end
	return Strings.get("Boss_" .. kind)
end

-- Mana của chiêu (Balance/Skills), để HUD biết đủ mana hay chưa
function Data.skillMana(skill: string): number
	local info = Skills.skills[skill]
	return if info then info.mana else 0
end

return Data
