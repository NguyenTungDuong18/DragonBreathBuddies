--!strict
-- Data: chỗ DUY NHẤT giao diện chạm vào dữ liệu của đội khác (hồ sơ V2, khu vực, định nghĩa nhiệm vụ, luật chỉ số, ấn).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BambooLayout = require(ReplicatedStorage.DBB.BambooLayout)
local Boss = require(ReplicatedStorage.DBB.Balance.Boss)
local Config = require(ReplicatedStorage.DBB.Config)
local Evolution = require(ReplicatedStorage.DBB.Balance.Evolution)
local Items = require(ReplicatedStorage.DBB.Balance.Items)
local Mobs = require(ReplicatedStorage.DBB.Balance.Mobs)
local Quests = require(ReplicatedStorage.DBB.Balance.Quests)
local QuestText = require(ReplicatedStorage.DBB.QuestText)
local Skills = require(ReplicatedStorage.DBB.Balance.Skills)
local Strings = require(script.Parent.Parent.Strings)
local Species = require(ReplicatedStorage.DBB.Species)
local StatRules = require(ReplicatedStorage.DBB.StatRules)
local Types = require(ReplicatedStorage.DBB.Types)
local WorldLayout = require(ReplicatedStorage.DBB.WorldLayout)
local YardLayout = require(ReplicatedStorage.DBB.YardLayout)
local ProfileStore = require(script.Parent.Parent.ProfileStore)

local Data = {}

function Data.profile(): any
	return ProfileStore.get()
end

-- Điểm chỉ số chưa cộng của rồng chính (thuộc tính server ghi)
function Data.points(): number
	local value = game:GetService("Players").LocalPlayer:GetAttribute("Points")
	return if type(value) == "number" then value else 0
end

-- Khu vực của Rừng tre
export type Area = { id: string, levelMin: number, levelMax: number, x: number, z: number }
function Data.levels(low: number, high: number): string
	return if low == high then Strings.format("Level", low) else Strings.format("LevelRange", low, high)
end

-- Các đảo ngoài Rừng tre và Sảnh, để bản đồ cho dịch chuyển
function Data.isles(): { { id: string, vi: string, en: string } }
	local list = {}
	for _, i in WorldLayout.Islands do
		if WorldLayout.Arrivals[i.id] then
			table.insert(list, i)
		end
	end
	return list
end
function Data.isleAt(at: Vector3): string?
	local isle = WorldLayout.islandAt(at.X, at.Z)
	return isle and isle.id
end

function Data.areas(): { Area }
	return BambooLayout.Areas :: any
end

-- Điểm đến của mũi tên: khu trong Rừng tre, "Plaza", hoặc "Nest" (tổ của mình)
-- Đích ở đảo khác thì chỉ tới cổng dịch chuyển gần nhất: chưa có rồng lớn thì không bay qua biển được
local function gateToward(id: string): Vector3?
	local character = game:GetService("Players").LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil
	end
	local here = WorldLayout.refuge(root.Position.X, root.Position.Z)
	local home = if id == "Plaza" or id == "Nest" then "Sanh" else "RungTre"
	if here == home then
		return nil
	elseif here == "Sanh" then
		return Vector3.new(YardLayout.ForestGate.x, 4, YardLayout.ForestGate.z)
	end
	local gate = WorldLayout.Arrivals[here] or BambooLayout.Gates.BiaRung
	return Vector3.new(gate.x, gate.y + 4, gate.z)
end

function Data.placePosition(id: string): Vector3?
	local gate = gateToward(id)
	if gate then
		return gate
	end
	if id == "Plaza" then
		return Vector3.new(0, 4, 20)
	elseif id == "Nest" then
		local index = game:GetService("Players").LocalPlayer:GetAttribute("Nest")
		local nest = if type(index) == "number" then WorldLayout.Nests[index] else nil
		return if nest then Vector3.new(nest.x, 5, nest.z) else nil
	end
	for _, area in Data.areas() do
		if area.id == id and area.x and area.z then
			return Vector3.new(area.x, BambooLayout.groundAt(area.x, area.z), area.z)
		end
	end
	return nil
end

function Data.quest(id: string): { goal: number, place: string?, hint: string, line: string, tutorial: boolean }?
	local info, text = Quests.get(id), QuestText.get(id, Strings.language())
	if not info or not text then
		return nil
	end
	return { goal = info.goal, place = info.area or info.place, hint = text.hint, line = text.line, tutorial = info.tutorial }
end

-- Boss đang sống trong bản đồ (Configuration của nó), nếu có
function Data.boss(): Instance?
	local folder = ReplicatedStorage:FindFirstChild("DBBMobs")
	for _, config in if folder then folder:GetChildren() else {} do
		if config:GetAttribute("Kind") == "MocTinh" and config:GetAttribute("State") ~= "Purify" then
			return config
		end
	end
	return nil
end

-- Số sau khi cộng điểm (và sau khi đeo Ấn: bonus = phần trăm 0..1 mỗi chỉ số), tính bằng đúng StatRules mà server dùng
export type Preview = { hp: number, mana: number, atk: number, skill: number, power: number }
function Data.preview(dragon: Types.Dragon, add: Types.Stats?, bonus: { [string]: number }?): Preview
	local stats = StatRules.add(dragon.stats, add or StatRules.empty())
	local more: { [string]: number } = bonus or {}
	local level = ProfileStore.levelOf(dragon)
	local rules = Config.Stats
	local info = Species.get(dragon.species)
	local zone = Config.ZoneStats[dragon.zone] or Config.ZoneStats[1]
	local base = (if info then info.basePower else 10) * zone.eggPower
	return {
		hp = StatRules.hpMax(level, stats, more.hp or 0, rules),
		mana = StatRules.manaMax(stats, more.mana or 0, rules),
		atk = StatRules.power(base, level, "atk", stats, more.atk or 0, rules),
		skill = StatRules.power(base, level, "skill", stats, more.skill or 0, rules),
		power = math.floor(ProfileStore.powerOf(dragon) + 0.5),
	}
end

function Data.evolution(dragon: Types.Dragon): { ok: boolean, rows: { Evolution.Row } }
	return Evolution.requirements(dragon, Data.profile())
end

-- Ấn: Balance/Items.seals { boss, stat ("hp" | "mana" | "atk" | "skill" | "both"), pct = {Đồng, Bạc, Vàng} theo phần trăm 0..1 }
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
	local key = "Boss_" .. kind
	local text = Strings.get(key)
	return if text == key then Strings.get("SomeMob") else text -- không bao giờ lộ khóa hay id
end

-- Mana của chiêu (Balance/Skills), để HUD biết đủ mana hay chưa
function Data.skillMana(skill: string): number
	local info = (Skills.skills :: any)[skill]
	return if info then info.mana else 0
end

return Data
