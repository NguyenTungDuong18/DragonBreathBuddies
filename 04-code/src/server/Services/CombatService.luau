--!strict
-- CombatService: máu, mana, ngất, lướt, miễn thương, trói của người chơi. Trạng thái nằm ở Rules/Fighter; file này đẩy ra attribute và remote.
-- Hàm cho đội khác gọi: DamagePlayer, Heal, Stun, Unstun, SetImmune, IsDown, Revive, SetOverride, OnDown, OnUp.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.DBB.Config)
local Remotes = require(ReplicatedStorage.DBB.Remotes)
local StatRules = require(ReplicatedStorage.DBB.StatRules)
local Types = require(ReplicatedStorage.DBB.Types)
local Fighter = require(ServerScriptService.DBB.Rules.Fighter)
local PlayerService = require(ServerScriptService.DBB.Services.PlayerService)

local CombatService = {}
CombatService.__index = CombatService

export type Gate = { x: number, y: number, z: number, yaw: number }
export type Deps = {
	areaAt: (number, number) -> string?,
	gates: { [string]: Gate }, -- cổng từng vùng; thiếu thì dùng fallback
	fallback: CFrame, -- chỗ tỉnh lại khi không rõ vùng
	place: (number, CFrame) -> (), -- MotionService:Place
	allow: (number, number, number) -> (), -- MotionService:Allow (userId, stud, now)
	kindOf: (string) -> string, -- id quái ("m12") -> loại, để client hiện tên con đã hạ mình
	refresh: (number) -> (), -- GrowthService:Refresh: tính lại sức khi đổi cấp ép
}
type State = {
	players: PlayerService.PlayerService,
	deps: Deps,
	fighters: { [number]: Fighter.Fighter },
	published: { [number]: { mana: number, at: number } },
	reviveAt: { [number]: Vector3 }, -- sân boss: tỉnh lại ở chỗ này thay vì cổng vùng
	areaAt: { [number]: string }, -- vùng cuối cùng người chơi đứng lúc còn tỉnh, để biết tỉnh lại ở cổng nào
	downListeners: { (number, string?) -> () },
	upListeners: { (number) -> () },
}
export type CombatService = typeof(setmetatable({} :: State, CombatService))

local RULES: Fighter.Rules = {
	ManaRegen = Config.Combat.ManaRegen,
	HpRegenOutOfCombat = Config.Combat.HpRegenOutOfCombat,
	HpRegenIdleAfter = Config.Combat.HpRegenIdleAfter,
	DownSeconds = Config.Combat.DownSeconds,
	Dash = Config.Combat.Dash,
}
local MANA_PUBLISH = 0.25 -- mana đẩy lên attribute tối đa 4 lần mỗi giây

function CombatService.new(players: PlayerService.PlayerService, deps: Deps): CombatService
	local state: State = {
		players = players,
		deps = deps,
		fighters = {},
		published = {},
		areaAt = {},
		reviveAt = {},
		downListeners = {},
		upListeners = {},
	}
	return setmetatable(state, CombatService)
end

function CombatService.OnDown(self: CombatService, listener: (number, string?) -> ())
	table.insert(self.downListeners, listener)
end

function CombatService.OnUp(self: CombatService, listener: (number) -> ())
	table.insert(self.upListeners, listener)
end

function CombatService.Get(self: CombatService, userId: number): Fighter.Fighter?
	return self.fighters[userId]
end

local function limits(session: PlayerService.Session): (number, number)
	local dragon = session.main
	if not dragon then
		return Config.Stats.BaseHp, Config.Stats.BaseMana
	end
	local level = math.min(dragon.level, session.levelCap or dragon.level)
	return StatRules.hpMax(level, dragon.stats, session.bonus.hp, Config.Stats), StatRules.manaMax(dragon.stats, session.bonus.mana, Config.Stats)
end

-- attribute: máu, mana, hồi chiêu. Hồi chiêu chỉ đổi khi tung chiêu nên đẩy riêng.
local function publish(self: CombatService, userId: number, force: boolean, now: number)
	local session, f = self.players:Get(userId), self.fighters[userId]
	if not session or not f then
		return
	end
	local player = session.player
	local last = self.published[userId]
	if force or not last or now - last.at >= MANA_PUBLISH and math.floor(f.mana) ~= last.mana then
		self.published[userId] = { mana = math.floor(f.mana), at = now }
		player:SetAttribute("Mana", math.floor(f.mana))
		player:SetAttribute("ManaMax", f.manaMax)
	end
	local hp = math.ceil(f.hp)
	if player:GetAttribute("Hp") ~= hp then
		player:SetAttribute("Hp", hp)
	end
	if player:GetAttribute("HpMax") ~= f.hpMax then
		player:SetAttribute("HpMax", f.hpMax)
	end
end

-- Đẩy lại hồi chiêu và trạng thái ngất, trói lên attribute
function CombatService.PublishTimers(self: CombatService, userId: number)
	local session, f = self.players:Get(userId), self.fighters[userId]
	if session and f then
		local player = session.player
		player:SetAttribute("Mana", math.floor(f.mana))
		player:SetAttribute("Skill1ReadyAt", f.readyAt.skill1)
		player:SetAttribute("Skill2ReadyAt", f.readyAt.skill2)
		player:SetAttribute("FusionReadyAt", f.readyAt.fusion)
		player:SetAttribute("DashReadyAt", f.readyAt.dash)
		player:SetAttribute("DownUntil", f.downUntil)
		player:SetAttribute("Stunned", if f.stunUntil > 0 then f.stunUntil else nil)
	end
end

-- Tạo hoặc tính lại giới hạn máu, mana khi rồng đổi, lên cấp, cộng điểm
function CombatService.Recompute(self: CombatService, userId: number, now: number)
	local session = self.players:Get(userId)
	if not session then
		return
	end
	local hpMax, manaMax = limits(session)
	local f = self.fighters[userId]
	if f then
		Fighter.setMax(f, hpMax, manaMax)
	else
		self.fighters[userId] = Fighter.new(hpMax, manaMax, now)
	end
	publish(self, userId, true, now)
	self:PublishTimers(userId)
end

function CombatService.Remove(self: CombatService, userId: number)
	self.fighters[userId], self.published[userId], self.areaAt[userId], self.reviveAt[userId] = nil, nil, nil, nil
end

function CombatService.HpMax(self: CombatService, userId: number): number?
	local f = self.fighters[userId]
	return if f then f.hpMax else nil
end

function CombatService.AddMana(self: CombatService, userId: number, amount: number)
	local f = self.fighters[userId]
	if f and amount == amount then
		f.mana = math.clamp(f.mana + amount, 0, f.manaMax)
	end
end

-- Sân boss: ép cấp lực và máu về levelCap, ngất tính lại sau reviveAfter giây tại reviveAt. nil thì trả về như thường.
function CombatService.SetOverride(self: CombatService, userId: number, override: { levelCap: number?, reviveAfter: number?, reviveAt: Vector3? }?)
	local session, f = self.players:Get(userId), self.fighters[userId]
	if not session or not f then
		return
	end
	session.levelCap = if override then override.levelCap else nil
	f.downSeconds = if override then override.reviveAfter else nil
	self.reviveAt[userId] = if override then override.reviveAt else nil
	self.deps.refresh(userId) -- GrowthService tính lại sức rồi báo ngược để Recompute chạy
end

function CombatService.IsDown(self: CombatService, userId: number, now: number): boolean
	local f = self.fighters[userId]
	return f ~= nil and Fighter.isDown(f, now)
end

-- Vừa ra đòn trúng (phun hơi; chiêu tự ghi khi trừ mana)
function CombatService.MarkAttack(self: CombatService, userId: number, now: number)
	local f = self.fighters[userId]
	if f then
		Fighter.attacked(f, now)
	end
end

-- Mới ra đòn trong `within` giây. Bị đánh mà không đánh lại thì không tính.
function CombatService.Attacked(self: CombatService, userId: number, now: number, within: number): boolean
	local f = self.fighters[userId]
	return f ~= nil and now - f.lastAttackAt < within
end

-- Miễn thương lúc vừa tới nơi, mất khi ra đòn
function CombatService.Grace(self: CombatService, userId: number, now: number)
	local f = self.fighters[userId]
	if f then
		f.graceUntil = now + Config.Combat.ArriveGrace
	end
end

-- Mới đánh hoặc bị đánh trong `within` giây
function CombatService.InCombat(self: CombatService, userId: number, now: number, within: number): boolean
	local f = self.fighters[userId]
	return f ~= nil and now - f.lastCombatAt < within
end

-- Trừ máu người chơi. Trả về máu thật bị trừ (0 nếu miễn thương hoặc đang ngất). from: nơi đòn tới, để client vẽ hướng.
function CombatService.DamagePlayer(self: CombatService, userId: number, amount: number, from: Vector3?, kind: string, now: number, by: string?): number
	local f, session = self.fighters[userId], self.players:Get(userId)
	if not f or not session then
		return 0
	end
	local dealt, downed = Fighter.damage(f, amount, now, RULES)
	if dealt <= 0 then
		return 0
	end
	local payload: Types.PlayerHit = { amount = dealt, from = from or Vector3.zero, kind = kind, hp = f.hp }
	Remotes.get("PlayerHit"):FireClient(session.player, payload)
	if downed then
		local down: Types.PlayerDown = { userId = userId, by = if by then self.deps.kindOf(by) else nil, untilAt = f.downUntil :: number }
		Remotes.get("PlayerDown"):FireAllClients(down)
		self:PublishTimers(userId)
		for _, listener in self.downListeners do
			listener(userId, by)
		end
	end
	publish(self, userId, false, now)
	return dealt
end

function CombatService.Heal(self: CombatService, userId: number, amount: number, now: number)
	local f = self.fighters[userId]
	if f then
		Fighter.heal(f, amount, now)
		publish(self, userId, false, now)
	end
end

function CombatService.Stun(self: CombatService, userId: number, seconds: number, now: number)
	local f = self.fighters[userId]
	if f and seconds > 0 then
		Fighter.stun(f, seconds, now)
		self:PublishTimers(userId)
	end
end

-- Phá Rễ Trói thì được thả ngay
function CombatService.Unstun(self: CombatService, userId: number)
	local f = self.fighters[userId]
	if f then
		f.stunUntil = 0
		self:PublishTimers(userId)
	end
end

function CombatService.SetImmune(self: CombatService, userId: number, seconds: number, now: number)
	local f = self.fighters[userId]
	if f then
		Fighter.setImmune(f, seconds, now)
	end
end

-- Lướt: server chỉ cấp miễn thương, hồi chiêu và nới giới hạn tốc độ; client tự di chuyển
function CombatService.Dash(self: CombatService, userId: number, direction: Vector3, now: number): boolean
	local f = self.fighters[userId]
	local mag = direction.Magnitude
	if not f or mag ~= mag or mag < 0.1 or mag > 1e4 then
		return false
	elseif not Fighter.dash(f, now, RULES) then
		return false
	end
	self.deps.allow(userId, Config.Combat.Dash.distance, now)
	self:PublishTimers(userId)
	return true
end

-- BambooLayout.Gates: yaw là góc của hướng (sin, cos), ngược dấu với Roblox nên cộng nửa vòng
function CombatService.gatePose(gate: Gate): CFrame
	return CFrame.new(gate.x, gate.y + 4, gate.z) * CFrame.Angles(0, gate.yaw + math.pi, 0)
end

-- Tỉnh lại ở cổng của vùng đã ngất
function CombatService.Revive(self: CombatService, userId: number, now: number)
	local f, session = self.fighters[userId], self.players:Get(userId)
	if not f or not session then
		return
	end
	Fighter.revive(f, now, Config.Combat.ArriveGrace)
	local area = self.areaAt[userId]
	local gate = if area then self.deps.gates[area] else nil
	local spot = self.reviveAt[userId]
	self.deps.place(userId, if spot then CFrame.new(spot) elseif gate then CombatService.gatePose(gate) else self.deps.fallback)
	local up = { userId = userId }
	Remotes.get("PlayerUp"):FireAllClients(up)
	self:PublishTimers(userId)
	publish(self, userId, true, now)
	for _, listener in self.upListeners do
		listener(userId)
	end
end

function CombatService.Step(self: CombatService, now: number, dt: number)
	for userId, f in self.fighters do
		if f.downUntil and now >= f.downUntil then
			self:Revive(userId, now)
		end
		Fighter.regen(f, dt, now, RULES)
		if f.stunUntil > 0 and now >= f.stunUntil then
			f.stunUntil = 0
			self:PublishTimers(userId)
		end
		publish(self, userId, false, now)
		local session = self.players:Get(userId)
		local position = self.players:GetPosition(userId)
		if session and position then
			local area = self.deps.areaAt(position.X, position.Z)
			if session.player:GetAttribute("Area") ~= area then
				session.player:SetAttribute("Area", area)
			end
			if area and not Fighter.isDown(f, now) then
				self.areaAt[userId] = area
			end
		end
	end
end

return CombatService
