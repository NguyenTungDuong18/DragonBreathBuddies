--!strict
-- BuddyService: Bé Khói, rồng phụ khác hệ, tới giúp khi người chơi không có bạn hợp hệ ở gần.
-- Trạng thái "đang có mặt" là attribute HelperElement trên Player nên người vào sau vẫn thấy.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.DBB.Config)
local FusionRules = require(ReplicatedStorage.DBB.FusionRules)
local Remotes = require(ReplicatedStorage.DBB.Remotes)
local Types = require(ReplicatedStorage.DBB.Types)
local CrystalService = require(ServerScriptService.DBB.Services.CrystalService)
local FusionService = require(ServerScriptService.DBB.Services.FusionService)
local PlayerService = require(ServerScriptService.DBB.Services.PlayerService)

local BuddyService = {}
BuddyService.__index = BuddyService

type Buddy = {
	visible: boolean,
	element: string, -- hệ của Bé Khói trong lần tới này
	nextAt: number, -- lần tới giúp kế tiếp
	leaveAt: number?, -- đã giúp xong, sắp bay đi
	joinAt: number?, -- hẹn giờ thổi cùng
	joinTarget: string,
}
type State = {
	players: PlayerService.PlayerService,
	crystals: CrystalService.CrystalService,
	fusion: FusionService.FusionService,
	buddies: { [number]: Buddy },
}
export type BuddyService = typeof(setmetatable({} :: State, BuddyService))

-- Lửa và Gió luôn đi với nhau; hệ khác thì Bé Khói chọn ngẫu nhiên một hệ không trùng
local PREFERRED: { [string]: string } = { Fire = "Wind", Wind = "Fire" }
local rng = Random.new()
local function partnerElement(element: string): string
	local preferred = PREFERRED[element]
	if preferred then
		return preferred
	end
	local choices: { string } = {}
	for _, other in Config.Elements do
		if other ~= element then
			table.insert(choices, other)
		end
	end
	return choices[rng:NextInteger(1, #choices)]
end
local FIRST_DELAY = if RunService:IsStudio() then Config.Buddy.StudioFirstDelay else Config.Buddy.FirstDelay
local INTERVAL = if RunService:IsStudio() then Config.Buddy.StudioInterval else Config.Buddy.Interval

function BuddyService.new(
	players: PlayerService.PlayerService,
	crystals: CrystalService.CrystalService,
	fusion: FusionService.FusionService
): BuddyService
	local state: State = { players = players, crystals = crystals, fusion = fusion, buddies = {} }
	return setmetatable(state, BuddyService)
end

local function setVisible(self: BuddyService, userId: number, buddy: Buddy, element: string?)
	buddy.visible = element ~= nil
	buddy.element = element or ""
	local session = self.players:Get(userId)
	if session then
		session.player:SetAttribute("HelperElement", element)
	end
end

-- Có người thật nào hợp hệ ở gần không? Có thì Bé Khói nhường chỗ.
local function hasRealPartner(self: BuddyService, userId: number, element: string, position: Vector3): boolean
	for otherId, session in self.players.sessions do
		local otherElement = session.element
		if otherId ~= userId and otherElement and FusionRules.recipeOf(element, otherElement) then
			local other = self.players:GetPosition(otherId)
			if other and (other - position).Magnitude <= Config.Fusion.Range + 10 then
				return true
			end
		end
	end
	return false
end

-- Gọi khi người chơi chọn hoặc đổi rồng
function BuddyService.ResetPlayer(self: BuddyService, userId: number, now: number)
	-- Đổi rồng liên tục không làm Bé Khói tới sớm hơn
	local old = self.buddies[userId]
	local nextAt = math.max(now + FIRST_DELAY, if old then old.nextAt else 0)
	local buddy: Buddy = { visible = false, element = "", nextAt = nextAt, joinTarget = "" }
	self.buddies[userId] = buddy
	setVisible(self, userId, buddy, nil)
end

function BuddyService.RemovePlayer(self: BuddyService, userId: number)
	self.buddies[userId] = nil
end

-- Người chơi vừa thổi mà chưa hợp được với ai: Bé Khói hẹn thổi theo
function BuddyService.OnPlayerBreath(self: BuddyService, userId: number, targetId: string, now: number)
	local buddy = self.buddies[userId]
	if buddy and buddy.visible and not buddy.leaveAt and targetId ~= "" and self.fusion:IsReady(userId, now) then
		buddy.joinAt = now + Config.Buddy.JoinDelay
		buddy.joinTarget = targetId
	end
end

local function breathe(self: BuddyService, userId: number, buddy: Buddy, now: number)
	local session = self.players:Get(userId)
	local position = self.players:GetPosition(userId)
	local element = session and session.element
	if not session or not position or not element or not self.crystals:GetAlive(buddy.joinTarget) then
		return
	end
	local helperElement = buddy.element
	local payload: Types.BreathBegan = {
		key = FusionRules.dragonKey(FusionRules.helperId(userId)),
		element = helperElement,
		targetId = buddy.joinTarget,
		at = now,
		endsAt = now + Config.Breath.Duration,
	}
	Remotes.get("BreathBegan"):FireAllClients(payload)
	local fused = self.fusion:Submit({
		userId = FusionRules.helperId(userId),
		element = helperElement,
		power = session.power, -- phần giảm còn 60% nằm ở FusionScale
		targetId = buddy.joinTarget,
		position = { x = position.X, y = position.Y, z = position.Z },
		at = now,
	})
	if fused then
		buddy.leaveAt = now + Config.Buddy.StayAfterFusion
		buddy.nextAt = now + INTERVAL
	end
end

-- Chỉ dùng khi thử trong Studio: gọi Bé Khói tới và thổi ngay
function BuddyService.ForceBreath(self: BuddyService, userId: number, targetId: string, now: number)
	local session = self.players:Get(userId)
	local buddy = self.buddies[userId]
	if session and session.element and buddy then
		if not buddy.visible then
			setVisible(self, userId, buddy, partnerElement(session.element))
		end
		buddy.leaveAt = nil
		buddy.joinAt = nil
		buddy.joinTarget = targetId
		breathe(self, userId, buddy, now)
	end
end

function BuddyService.Step(self: BuddyService, now: number)
	for userId, buddy in self.buddies do
		local session = self.players:Get(userId)
		local element = session and session.element
		local position = self.players:GetPosition(userId)
		if not element or not position then
			buddy.joinAt = nil
			continue
		end
		if buddy.leaveAt then
			if now >= buddy.leaveAt then
				buddy.leaveAt = nil
				setVisible(self, userId, buddy, nil)
			end
		elseif buddy.joinAt then
			if now >= buddy.joinAt then
				buddy.joinAt = nil
				if self.fusion:IsReady(userId, now) then -- có thể vừa hợp hơi với bạn thật
					breathe(self, userId, buddy, now)
				end
			end
		elseif hasRealPartner(self, userId, element, position) then
			if buddy.visible then
				setVisible(self, userId, buddy, nil)
			end
			buddy.nextAt = math.max(buddy.nextAt, now + Config.Buddy.RejoinDelay)
		elseif not buddy.visible and now >= buddy.nextAt then
			setVisible(self, userId, buddy, partnerElement(element))
		end
	end
end

return BuddyService
