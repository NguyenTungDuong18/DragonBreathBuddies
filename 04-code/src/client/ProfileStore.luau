--!strict
-- ProfileStore: bản sao hồ sơ trên máy này, chỉ để vẽ giao diện. Bản thật nằm ở server.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DBB.Config)
local DragonNames = require(ReplicatedStorage.DBB.DragonNames)
local GrowthRules = require(ReplicatedStorage.DBB.GrowthRules)
local Remotes = require(ReplicatedStorage.DBB.Remotes)
local Species = require(ReplicatedStorage.DBB.Species)
local Types = require(ReplicatedStorage.DBB.Types)
local Strings = require(script.Parent.Strings)

local ProfileStore = {}

local player = Players.LocalPlayer
local current: Types.ProfileView? = nil
local listeners: { (Types.ProfileView) -> () } = {}

function ProfileStore.init()
	Remotes.get("ProfileSync").OnClientEvent:Connect(function(view: Types.ProfileView)
		current = view
		for _, listener in listeners do
			task.spawn(listener, view)
		end
	end)
end

function ProfileStore.get(): Types.ProfileView?
	return current
end

function ProfileStore.onChanged(listener: (Types.ProfileView) -> ())
	table.insert(listeners, listener)
	if current then
		listener(current)
	end
end

function ProfileStore.dragon(id: string?): Types.Dragon?
	if current then
		for _, dragon in current.dragons do
			if dragon.id == id then
				return dragon
			end
		end
	end
	return nil
end

function ProfileStore.isMain(dragon: Types.Dragon): boolean
	return current ~= nil and current.mainId == dragon.id
end

-- Cấp của rồng chính thay đổi liên tục nên lấy từ attribute, không chờ ProfileSync
function ProfileStore.levelOf(dragon: Types.Dragon): number
	local live = if ProfileStore.isMain(dragon) then player:GetAttribute("Level") else nil
	return if type(live) == "number" then live else dragon.level
end

function ProfileStore.powerOf(dragon: Types.Dragon): number
	local info = Species.get(dragon.species)
	local zone = Config.ZoneStats[dragon.zone] or Config.ZoneStats[1]
	return GrowthRules.power((if info then info.basePower else 10) * zone.eggPower, ProfileStore.levelOf(dragon), Config.Growth)
end

function ProfileStore.speciesName(speciesId: string): string
	local info = Species.get(speciesId)
	return if info then Strings.pick(info.name) else "?"
end

-- Tên riêng nếu đã đặt, không thì tên loài
function ProfileStore.nameOf(dragon: Types.Dragon): string
	local name = DragonNames.get(dragon.nameKey)
	return if name then Strings.pick(name) else ProfileStore.speciesName(dragon.species)
end

return ProfileStore
