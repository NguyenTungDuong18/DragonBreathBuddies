--!strict
-- GrowthService: cộng XP cho rồng chính, lên cấp và báo khi rồng lớn lên.
-- Mọi attribute của rồng chính trên Player đều được đặt ở file này.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.DBB.Config)
local GrowthRules = require(ReplicatedStorage.DBB.GrowthRules)
local Remotes = require(ReplicatedStorage.DBB.Remotes)
local Species = require(ReplicatedStorage.DBB.Species)
local Types = require(ReplicatedStorage.DBB.Types)
local PlayerService = require(ServerScriptService.DBB.Services.PlayerService)

local GrowthService = {}
GrowthService.__index = GrowthService

type State = { players: PlayerService.PlayerService }
export type GrowthService = typeof(setmetatable({} :: State, GrowthService))

function GrowthService.new(players: PlayerService.PlayerService): GrowthService
	local state: State = { players = players }
	return setmetatable(state, GrowthService)
end

-- Tính lại giai đoạn, sức hơi và đẩy attribute. announce = false khi chỉ đổi rồng, không phải tiến hóa.
local function publish(session: PlayerService.Session, announce: boolean)
	local dragon = session.main
	local info = dragon and Species.get(dragon.species)
	if not dragon or not info then
		return
	end
	local oldStage = session.stage
	local stage = GrowthRules.stageOf(dragon.level, Config.Growth).name
	local zone = Config.ZoneStats[dragon.zone] or Config.ZoneStats[1]
	session.stage = stage
	session.element = info.element
	session.power = GrowthRules.power(info.basePower * zone.eggPower, dragon.level, Config.Growth)
	local player = session.player
	player:SetAttribute("Level", dragon.level)
	player:SetAttribute("Xp", dragon.xp)
	player:SetAttribute("Species", info.id)
	player:SetAttribute("Rarity", info.rarity)
	player:SetAttribute("DragonName", if dragon.nameKey ~= "" then dragon.nameKey else nil)
	if announce and stage ~= oldStage then
		local payload: Types.Evolved = { userId = player.UserId, stage = stage }
		Remotes.get("Evolved"):FireAllClients(payload) -- gửi trước để client kịp chuẩn bị cảnh tiến hóa
	end
	player:SetAttribute("Stage", stage)
	player:SetAttribute("Element", info.element) -- sau cùng: có Element là client bắt đầu dựng rồng
end

-- Gọi khi vào game hoặc đổi rồng chính
function GrowthService.SetMain(self: GrowthService, userId: number, dragon: Types.Dragon)
	local session = self.players:Get(userId)
	if session then
		session.main = dragon
		publish(session, false)
	end
end

-- Làm mới attribute sau khi đổi tên
function GrowthService.Refresh(self: GrowthService, userId: number)
	local session = self.players:Get(userId)
	if session then
		publish(session, false)
	end
end

function GrowthService.AddXp(self: GrowthService, userId: number, gain: number)
	local session = self.players:Get(userId)
	local dragon = session and session.main
	if session and dragon and gain > 0 then
		dragon.level, dragon.xp = GrowthRules.addXp(dragon.level, dragon.xp, gain, Config.Growth)
		publish(session, true)
	end
end

-- Chỉ dùng khi thử trong Studio: nhảy tới giai đoạn kế tiếp
function GrowthService.RaiseStage(self: GrowthService, userId: number)
	local session = self.players:Get(userId)
	local dragon = session and session.main
	if session and dragon then
		for _, stage in Config.Growth.Stages do
			if stage.from > dragon.level then
				dragon.level, dragon.xp = stage.from, 0
				publish(session, true)
				return
			end
		end
	end
end

return GrowthService
