--!strict
-- EggService: ấp trứng. Server tự trừ tiền, tự quay độ hiếm, tự đếm bảo hiểm; client chỉ gửi nguyên tố muốn ấp.
-- Trứng chỉ mua bằng Vảy Vàng kiếm được khi chơi, không bao giờ bán bằng Robux.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.DBB.Config)
local Remotes = require(ReplicatedStorage.DBB.Remotes)
local Species = require(ReplicatedStorage.DBB.Species)
local Types = require(ReplicatedStorage.DBB.Types)
local EggRules = require(ServerScriptService.DBB.Rules.EggRules)
local DragonService = require(ServerScriptService.DBB.Services.DragonService)
local NestService = require(ServerScriptService.DBB.Services.NestService)
local PlayerService = require(ServerScriptService.DBB.Services.PlayerService)
local ProfileService = require(ServerScriptService.DBB.Services.ProfileService)
local ZoneService = require(ServerScriptService.DBB.Services.ZoneService)

local EggService = {}
EggService.__index = EggService

type State = {
	players: PlayerService.PlayerService,
	profiles: ProfileService.ProfileService,
	dragons: DragonService.DragonService,
	nests: NestService.NestService,
	zones: ZoneService.ZoneService,
	rng: Random,
	readyAt: { [number]: number },
	revealAt: { [number]: number }, -- trứng đầu tiên: lúc rồng tự đi theo nếu client không báo xong
}
export type EggService = typeof(setmetatable({} :: State, EggService))

function EggService.new(
	players: PlayerService.PlayerService,
	profiles: ProfileService.ProfileService,
	dragons: DragonService.DragonService,
	nests: NestService.NestService,
	zones: ZoneService.ZoneService
): EggService
	local state: State = {
		players = players,
		profiles = profiles,
		dragons = dragons,
		nests = nests,
		zones = zones,
		rng = Random.new(),
		readyAt = {},
		revealAt = {},
	}
	return setmetatable(state, EggService)
end

local function notice(session: PlayerService.Session, key: string)
	Remotes.get("Notice"):FireClient(session.player, key)
end

-- forced chỉ dùng cho phím thử trong Studio: ra đúng độ hiếm này và miễn phí
function EggService.Hatch(self: EggService, userId: number, element: string, zone: number, now: number, forced: string?)
	local session = self.players:Get(userId)
	if not session or now < (self.readyAt[userId] or 0) or not table.find(Config.Elements, element) then
		return
	end
	local profile = session.profile
	local isFirst = #profile.dragons == 0
	if isFirst then
		zone = 1
	end
	local stats = Config.ZoneStats[zone]
	if not stats then
		return
	elseif not self.zones:IsOpen(userId, stats.zoneId) then
		return notice(session, "ZoneLocked")
	elseif #profile.dragons >= Config.Dragons.Max then
		return notice(session, "DragonsFull")
	elseif session.mounted then
		return notice(session, "GetOffFirst")
	end
	local price = if isFirst or forced then 0 else stats.eggPrice
	if session.gold.Value < price then
		return notice(session, "NotEnoughGold")
	end
	local spot = self.nests:EggSpot(userId)
	if not spot then
		return notice(session, "HatchOnGround")
	end

	self.readyAt[userId] = now + Config.Egg.Cooldown
	session.gold.Value -= price
	local rarity: string
	if forced then
		rarity = forced
	else
		rarity, profile.pity = EggRules.roll(self.rng:NextNumber(), profile.pity, Config.Egg.PityAt, Config.Rarity)
	end
	local species = Species.idOf(element, rarity)
	local dragon: Types.Dragon = {
		id = "d" .. profile.nextId,
		species = species,
		level = 1,
		xp = 0,
		nameKey = "",
		locked = Species.rank(rarity) >= 4, -- rồng rất hiếm khóa sẵn để không lỡ tay thả
		zone = zone,
		trained = isFirst,
	}
	profile.nextId += 1
	table.insert(profile.dragons, dragon)
	local isNew = not profile.discovered[species]
	profile.discovered[species] = true
	profile.tutorial.Hatch = true
	local payload: Types.Hatched = {
		userId = userId,
		dragonId = dragon.id,
		species = species,
		rarity = rarity,
		element = element,
		isNew = isNew,
		isFirst = isFirst,
		position = spot,
	}
	Remotes.get("Hatched"):FireAllClients(payload)
	if isFirst then
		-- Hồ sơ ghi rồng chính ngay, nhưng rồng chỉ ra đi theo sau cảnh nở để không lộ trước.
		-- Client báo xong bằng SelectDragon; không báo thì Step tự cho ra.
		profile.mainId = dragon.id
		self.revealAt[userId] = now + Config.Egg.RevealTime
	end
	self.dragons:Sync(userId)
	self.profiles:RequestSave(userId)
end

function EggService.Step(self: EggService, now: number)
	for userId, at in self.revealAt do
		if now >= at then
			self.revealAt[userId] = nil
			self.dragons:ShowMain(userId)
		end
	end
end

function EggService.RemovePlayer(self: EggService, userId: number)
	self.readyAt[userId] = nil
	self.revealAt[userId] = nil
end

return EggService
