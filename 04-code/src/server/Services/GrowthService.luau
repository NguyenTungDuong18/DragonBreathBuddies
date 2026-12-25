--!strict
-- GrowthService: cộng XP cho rồng chính (và rồng phụ 50%), lên cấp, tiến hóa, cộng điểm chỉ số.
-- Mọi attribute của rồng chính trên Player đều được đặt ở file này (trừ máu, mana, hồi chiêu: CombatService, SkillService).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.DBB.Config)
local GrowthRules = require(ReplicatedStorage.DBB.GrowthRules)
local Remotes = require(ReplicatedStorage.DBB.Remotes)
local Species = require(ReplicatedStorage.DBB.Species)
local StatRules = require(ReplicatedStorage.DBB.StatRules)
local Types = require(ReplicatedStorage.DBB.Types)
local PlayerService = require(ServerScriptService.DBB.Services.PlayerService)

local GrowthService = {}
GrowthService.__index = GrowthService

local STAGE_NAMES = { "Baby", "Youth", "Adult" } -- tên cũ cho attribute Stage

type State = {
	players: PlayerService.PlayerService,
	listeners: { (number, boolean) -> () }, -- (userId, vừa lên cấp hoặc tiến hóa): CombatService tính lại máu, mana
}
export type GrowthService = typeof(setmetatable({} :: State, GrowthService))

function GrowthService.new(players: PlayerService.PlayerService): GrowthService
	local state: State = { players = players, listeners = {} }
	return setmetatable(state, GrowthService)
end

function GrowthService.OnChange(self: GrowthService, listener: (number, boolean) -> ())
	table.insert(self.listeners, listener)
end

-- Sức phun hơi và sức chiêu của rồng chính (chưa tính trang bị: Mốc 8)
local function powers(session: PlayerService.Session, dragon: Types.Dragon, base: number): (number, number)
	local rules, level, bonus = Config.Stats, math.min(dragon.level, session.levelCap or dragon.level), session.bonus
	return StatRules.power(base, level, "atk", dragon.stats, bonus.atk, rules), StatRules.power(base, level, "skill", dragon.stats, bonus.skill, rules)
end

-- Tính lại giai đoạn, sức và đẩy attribute. announce = false khi chỉ đổi rồng, không phải tiến hóa.
local function publish(self: GrowthService, session: PlayerService.Session, announce: boolean, grown: boolean?)
	local dragon = session.main
	local info = dragon and Species.get(dragon.species)
	if not dragon or not info then
		return
	end
	local oldStage = session.stage
	local stage = STAGE_NAMES[dragon.stage] or "Baby"
	session.stage = stage
	session.element = info.element
	session.power, session.skillPower = powers(session, dragon, info.basePower)
	local player = session.player
	player:SetAttribute("Level", dragon.level)
	player:SetAttribute("Xp", dragon.xp)
	player:SetAttribute("XpNext", GrowthRules.xpNeed(dragon.level, Config.Growth))
	player:SetAttribute("Points", StatRules.available(dragon.level, dragon.stats, Config.Stats))
	player:SetAttribute("Species", info.id)
	player:SetAttribute("Rarity", info.rarity)
	player:SetAttribute("DragonName", if dragon.nameKey ~= "" then dragon.nameKey else nil)
	local companion = session.companion
	local companionInfo = companion and Species.get(companion.species)
	player:SetAttribute("CompanionSpecies", if companionInfo then companionInfo.id else nil)
	player:SetAttribute("CompanionLevel", if companion and companionInfo then companion.level else nil)
	player:SetAttribute("CompanionStage", if companion and companionInfo then companion.stage else nil)
	if announce and stage ~= oldStage then
		local seen, flag = session.profile.tutorial, "Evolve" .. stage
		local payload: Types.Evolved = { userId = player.UserId, stage = stage, seen = seen[flag] == true }
		seen[flag] = true
		Remotes.get("Evolved"):FireAllClients(payload) -- gửi trước để client kịp chuẩn bị cảnh tiến hóa
	end
	player:SetAttribute("Stage", stage)
	player:SetAttribute("Element", info.element) -- sau cùng: có Element là client bắt đầu dựng rồng
	for _, listener in self.listeners do
		listener(player.UserId, announce or grown == true)
	end
end

-- Gọi khi vào game hoặc đổi rồng chính hoặc rồng phụ
function GrowthService.SetMain(self: GrowthService, userId: number, dragon: Types.Dragon, companion: Types.Dragon?)
	local session = self.players:Get(userId)
	if session then
		session.main = dragon
		session.companion = companion
		publish(self, session, false)
	end
end

-- Làm mới attribute sau khi đổi tên, đổi chỉ số, đổi rồng phụ
function GrowthService.Refresh(self: GrowthService, userId: number)
	local session = self.players:Get(userId)
	if session then
		publish(self, session, false)
	end
end

-- Cộng XP vào một rồng. Trả về số cấp vừa lên.
local function feed(dragon: Types.Dragon, gain: number): number
	local before = dragon.level
	dragon.level, dragon.xp, dragon.overflowXp = GrowthRules.addXp(dragon.level, dragon.xp, dragon.overflowXp, gain, dragon.stage, Config.Growth)
	if dragon.autoStats and dragon.level > before then
		dragon.stats = StatRules.auto(dragon.stats, dragon.level, Config.Stats)
	end
	return dragon.level - before
end

function GrowthService.AddXp(self: GrowthService, userId: number, gain: number)
	local session = self.players:Get(userId)
	local dragon = session and session.main
	if not session or not dragon or gain <= 0 then
		return
	end
	local gained, companionGained = feed(dragon, gain), 0
	if session.companion and session.companion ~= dragon then
		companionGained = feed(session.companion, gain * Config.Growth.CompanionShare)
	end
	publish(self, session, false, gained + companionGained > 0)
	if gained > 0 then
		local payload: Types.LevelUp = {
			userId = userId,
			level = dragon.level,
			points = StatRules.available(dragon.level, dragon.stats, Config.Stats),
		}
		Remotes.get("LevelUp"):FireAllClients(payload)
	end
end

-- Tiến hóa rồng chính lên giai đoạn kế. Nơi gọi (Mốc 7) tự kiểm điều kiện nhiệm vụ và nguyên liệu.
function GrowthService.Evolve(self: GrowthService, userId: number, dragon: Types.Dragon): boolean
	if not GrowthRules.canEvolve(dragon.level, dragon.stage, Config.Growth) then
		return false
	end
	dragon.stage, dragon.level, dragon.xp, dragon.overflowXp = GrowthRules.evolve(dragon.level, dragon.xp, dragon.overflowXp, dragon.stage, Config.Growth)
	local session = self.players:Get(userId)
	if session and (session.main == dragon or session.companion == dragon) then
		publish(self, session, true)
	end
	return true
end

-- Cộng điểm chỉ số (đã kiểm ở StatService)
function GrowthService.SetStats(self: GrowthService, userId: number, dragon: Types.Dragon, stats: Types.Stats)
	dragon.stats = stats
	local session = self.players:Get(userId)
	if session and (session.main == dragon or session.companion == dragon) then
		publish(self, session, false)
	end
end

-- Chỉ dùng khi thử trong Studio: lên thẳng n cấp (qua cấp trần giai đoạn thì dồn vào XP dư)
function GrowthService.AddLevels(self: GrowthService, userId: number, count: number)
	local session = self.players:Get(userId)
	local dragon = session and session.main
	if dragon then
		for _ = 1, count do
			self:AddXp(userId, GrowthRules.xpNeed(dragon.level, Config.Growth) - dragon.xp)
		end
	end
end

return GrowthService
