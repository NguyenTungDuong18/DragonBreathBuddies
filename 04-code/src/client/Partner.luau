--!strict
-- Partner: tìm rồng có thể hợp hơi với mình ngay lúc này (bạn thật trước, rồi tới Bé Khói).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DBB.Config)
local FusionRules = require(ReplicatedStorage.DBB.FusionRules)

local Partner = {}

export type Info = { key: string, name: string?, userId: number, element: string, isHelper: boolean }

local function isReady(player: Player, now: number): boolean
	return now >= ((player:GetAttribute("FusionReadyAt") :: number?) or 0)
end

function Partner.find(position: Vector3, now: number): Info?
	local me = Players.LocalPlayer
	local element = me:GetAttribute("Element")
	if type(element) ~= "string" or not isReady(me, now) then
		return nil
	end
	local best: Info?, bestDistance = nil, Config.Fusion.Range
	for _, player in Players:GetPlayers() do
		local other = player:GetAttribute("Element")
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if player ~= me and type(other) == "string" and root and root:IsA("BasePart") then
			local distance = (root.Position - position).Magnitude
			if distance <= bestDistance and FusionRules.recipeOf(element, other) and isReady(player, now) then
				bestDistance = distance
				local found: Info = {
					key = FusionRules.dragonKey(player.UserId),
					name = player.DisplayName,
					userId = player.UserId,
					element = other,
					isHelper = false,
				}
				best = found
			end
		end
	end
	local helper = me:GetAttribute("HelperElement")
	if not best and type(helper) == "string" then
		return {
			key = FusionRules.dragonKey(FusionRules.helperId(me.UserId)),
			userId = me.UserId,
			element = helper,
			isHelper = true,
		}
	end
	return best
end

return Partner
