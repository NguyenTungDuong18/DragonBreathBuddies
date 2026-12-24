--!strict
-- CrystalService: máu, mức nứt, vỡ và mọc lại của châu ngọc.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.DBB.Config)
local CrystalBuilder = require(ServerScriptService.DBB.World.CrystalBuilder)

local CrystalService = {}
CrystalService.__index = CrystalService

export type Crystal = {
	id: string,
	position: Vector3,
	zone: number,
	maxHealth: number,
	health: number,
	alive: boolean,
	stage: number,
	respawnAt: number,
	contributors: { [number]: boolean }, -- ai đã góp sức từ lần mọc gần nhất
	visual: CrystalBuilder.Visual,
}
export type Spot = { position: Vector3, zone: number }
type OnBroken = (position: Vector3, zone: number, contributors: { number }, now: number) -> ()
type State = { crystals: { [string]: Crystal }, onBroken: OnBroken }
export type CrystalService = typeof(setmetatable({} :: State, CrystalService))

local function publish(crystal: Crystal)
	local model = crystal.visual.model
	model:SetAttribute("Alive", crystal.alive)
	model:SetAttribute("Health", crystal.health)
end

local function applyStage(crystal: Crystal)
	local ratio = crystal.health / crystal.maxHealth
	local stage = if not crystal.alive then 3 elseif ratio > 2 / 3 then 0 elseif ratio > 1 / 3 then 1 else 2
	if stage ~= crystal.stage then
		crystal.stage = stage
		CrystalBuilder.setStage(crystal.visual, stage)
	end
end

function CrystalService.new(spots: { Spot }, parent: Instance, onBroken: OnBroken): CrystalService
	local crystals: { [string]: Crystal } = {}
	for i, spot in spots do
		local id = "crystal" .. i
		local position = spot.position
		local maxHealth = (Config.ZoneStats[spot.zone] or Config.ZoneStats[1]).crystalHealth
		-- Tham số vùng là tùy chọn với CrystalBuilder của đội World
		local visual: CrystalBuilder.Visual = (CrystalBuilder.build :: any)(id, position, parent, spot.zone)
		visual.model:SetAttribute("Zone", spot.zone)
		visual.model:SetAttribute("MaxHealth", maxHealth)
		local crystal: Crystal = {
			id = id,
			position = position + Vector3.new(0, 3, 0),
			zone = spot.zone,
			maxHealth = maxHealth,
			health = maxHealth,
			alive = true,
			stage = 0,
			respawnAt = 0,
			contributors = {},
			visual = visual,
		}
		publish(crystal)
		crystals[id] = crystal
	end
	local state: State = { crystals = crystals, onBroken = onBroken }
	return setmetatable(state, CrystalService)
end

function CrystalService.GetAlive(self: CrystalService, id: string): Crystal?
	local crystal = self.crystals[id]
	return if crystal and crystal.alive then crystal else nil
end

function CrystalService.Damage(self: CrystalService, id: string, amount: number, userIds: { number }, now: number)
	local crystal = self:GetAlive(id)
	if not crystal or amount <= 0 then
		return
	end
	for _, userId in userIds do
		crystal.contributors[userId] = true -- Bé Khói cũng ghi vào đây nhưng RewardRules sẽ bỏ qua
	end
	crystal.health = math.max(0, crystal.health - amount)
	if crystal.health <= 1e-3 then
		crystal.health = 0
		crystal.alive = false
		crystal.respawnAt = now + Config.Crystal.RespawnTime
	end
	applyStage(crystal)
	publish(crystal)
	if not crystal.alive then
		local contributors: { number } = {}
		for userId in crystal.contributors do
			table.insert(contributors, userId)
		end
		crystal.contributors = {}
		self.onBroken(crystal.position, crystal.zone, contributors, now)
	end
end

function CrystalService.DamageArea(self: CrystalService, center: Vector3, radius: number, amount: number, userIds: { number }, now: number)
	for id, crystal in self.crystals do
		if crystal.alive and (crystal.position - center).Magnitude <= radius then
			self:Damage(id, amount, userIds, now)
		end
	end
end

function CrystalService.RemovePlayer(self: CrystalService, userId: number)
	for _, crystal in self.crystals do
		crystal.contributors[userId] = nil
	end
end

function CrystalService.Step(self: CrystalService, now: number)
	for _, crystal in self.crystals do
		if not crystal.alive and now >= crystal.respawnAt then
			crystal.alive = true
			crystal.health = crystal.maxHealth
			applyStage(crystal)
			publish(crystal)
		end
	end
end

return CrystalService
