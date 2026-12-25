--!strict
-- DragonService: bộ sưu tập rồng của mỗi người: đổi rồng chính, đặt tên, khóa, thả rồng trùng.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.DBB.Config)
local GrowthRules = require(ReplicatedStorage.DBB.GrowthRules)
local DragonNames = require(ReplicatedStorage.DBB.DragonNames)
local Remotes = require(ReplicatedStorage.DBB.Remotes)
local Species = require(ReplicatedStorage.DBB.Species)
local Types = require(ReplicatedStorage.DBB.Types)
local DragonRules = require(ServerScriptService.DBB.Rules.DragonRules)
local ProfileSchema = require(ServerScriptService.DBB.Rules.ProfileSchema)
local BreathService = require(ServerScriptService.DBB.Services.BreathService)
local GrowthService = require(ServerScriptService.DBB.Services.GrowthService)
local MountService = require(ServerScriptService.DBB.Services.MountService)
local PlayerService = require(ServerScriptService.DBB.Services.PlayerService)
local ProfileService = require(ServerScriptService.DBB.Services.ProfileService)

local DragonService = {}
DragonService.__index = DragonService

export type Dependencies = {
	players: PlayerService.PlayerService,
	profiles: ProfileService.ProfileService,
	growth: GrowthService.GrowthService,
	mounts: MountService.MountService,
	breath: BreathService.BreathService,
}
type State = { deps: Dependencies }
export type DragonService = typeof(setmetatable({} :: State, DragonService))

function DragonService.new(deps: Dependencies): DragonService
	local state: State = { deps = deps }
	return setmetatable(state, DragonService)
end

-- Gửi toàn bộ hồ sơ cho chủ. Chỉ gọi khi bộ sưu tập thay đổi; cấp và XP của rồng chính đã có attribute lo.
function DragonService.Sync(self: DragonService, userId: number)
	local session = self.deps.players:Get(userId)
	if not session then
		return
	end
	local profile = session.profile
	local view: Types.ProfileView = {
		dragons = profile.dragons,
		mainId = profile.mainId,
		pity = profile.pity,
		discovered = profile.discovered,
		settings = profile.settings,
		tutorial = profile.tutorial,
		saving = self.deps.profiles:IsSaving(userId),
		companionId = profile.companionId,
		items = profile.items,
		seals = profile.seals,
		bossShards = profile.bossShards,
		freeReset = profile.freeReset,
		quests = profile.quests,
		bossKills = profile.bossKills,
		titles = profile.titles,
		whistleAt = profile.whistleAt,
	}
	Remotes.get("ProfileSync"):FireClient(session.player, view)
end

-- Cho rồng chính trong hồ sơ ra đi theo chủ
function DragonService.ShowMain(self: DragonService, userId: number)
	local deps = self.deps
	local session = deps.players:Get(userId)
	local dragon = session and DragonRules.find(session.profile.dragons, session.profile.mainId)
	if not session or not dragon or session.main == dragon then
		return
	end
	-- Đang thổi hoặc đang cưỡi con cũ thì dừng lại trước
	deps.breath:Stop(userId)
	deps.mounts:Request(userId, false)
	deps.growth:SetMain(userId, dragon, (DragonRules.find(session.profile.dragons, session.profile.companionId)))
end

function DragonService.Select(self: DragonService, userId: number, dragonId: string)
	local session = self.deps.players:Get(userId)
	local dragon = session and DragonRules.find(session.profile.dragons, dragonId)
	if not session or not dragon then
		return
	end
	local profile = session.profile
	if profile.mainId ~= dragonId then
		DragonRules.promote(dragon, (DragonRules.find(profile.dragons, profile.mainId)), GrowthRules.capOf(dragon.stage, Config.Growth))
		if profile.companionId == dragonId then
			profile.companionId = nil -- một con không thể vừa chính vừa phụ
		end
		profile.mainId = dragonId
	end
	self:ShowMain(userId)
	self:Sync(userId)
end

function DragonService.Release(self: DragonService, userId: number, dragonId: string)
	local session = self.deps.players:Get(userId)
	if not session then
		return
	end
	local dragons = session.profile.dragons
	local dragon, index = DragonRules.find(dragons, dragonId)
	local allowed, reason = DragonRules.canRelease(dragons, dragonId, session.profile.mainId, session.profile.companionId)
	local info = dragon and Species.get(dragon.species)
	if not allowed or not dragon or not index or not info then
		if reason ~= "missing" then
			Remotes.get("Notice"):FireClient(session.player, "Release_" .. (reason or "missing"))
		end
		return
	end
	table.remove(dragons, index)
	local xp = DragonRules.releaseXp(Config.Rarity[info.rarity].release, dragon.zone, Config.Dragons.ReleaseZoneFactor)
	self.deps.growth:AddXp(userId, xp)
	self.deps.profiles:RequestSave(userId)
	Remotes.get("Notice"):FireClient(session.player, "Released")
	self:Sync(userId)
end

function DragonService.Lock(self: DragonService, userId: number, dragonId: string, on: boolean)
	local session = self.deps.players:Get(userId)
	local dragon = session and DragonRules.find(session.profile.dragons, dragonId)
	if dragon and dragon.locked ~= on then
		dragon.locked = on
		self:Sync(userId)
	end
end

function DragonService.Name(self: DragonService, userId: number, dragonId: string, nameKey: string)
	local session = self.deps.players:Get(userId)
	local dragon = session and DragonRules.find(session.profile.dragons, dragonId)
	if session and dragon and DragonNames.get(nameKey) then
		dragon.nameKey = nameKey
		if session.main == dragon then
			self.deps.growth:Refresh(userId)
		end
		self:Sync(userId)
	end
end

-- Cài đặt không ảnh hưởng luật chơi: khóa lạ hay giá trị sai kiểu thì bỏ
function DragonService.SaveSettings(self: DragonService, userId: number, patch: { [any]: any })
	local session = self.deps.players:Get(userId)
	if session then
		for key, value in patch do
			local clean = ProfileSchema.cleanSetting(key, value)
			if clean ~= nil then
				session.profile.settings[key] = clean
			end
		end
	end
end

return DragonService
