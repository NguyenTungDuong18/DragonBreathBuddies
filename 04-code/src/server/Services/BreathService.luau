--!strict
-- BreathService: phun hơi. Mỗi lượt tối đa Burst giây rồi nghỉ; hình nón trước miệng rồng, nhịp 0,2 giây, tối đa 3 mục tiêu.
-- Thuộc tính Player: BreathEndsAt (giờ server hết hơi), BreathReadyAt (giờ server phun lại được).
-- Client gửi điểm ngắm (BreathStart, BreathAim); server tự tính hướng từ vị trí người chơi, loại số hỏng và ngắm quá xa.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CombatRules = require(ReplicatedStorage.DBB.CombatRules)
local Config = require(ReplicatedStorage.DBB.Config)
local GrowthRules = require(ReplicatedStorage.DBB.GrowthRules)
local Remotes = require(ReplicatedStorage.DBB.Remotes)
local Types = require(ReplicatedStorage.DBB.Types)
local CombatService = require(ServerScriptService.DBB.Services.CombatService)
local MobService = require(ServerScriptService.DBB.Services.MobService)
local PlayerService = require(ServerScriptService.DBB.Services.PlayerService)

local BreathService = {}
BreathService.__index = BreathService

type Stream = { aim: Vector3, startedAt: number, ticks: number }
type State = {
	players: PlayerService.PlayerService,
	combat: CombatService.CombatService,
	mobs: MobService.MobService,
	streams: { [number]: Stream },
	readyAt: { [number]: number },
	aimSentAt: number,
}
export type BreathService = typeof(setmetatable({} :: State, BreathService))

local B = Config.Breath
local C = Config.Combat
local LIFT = Vector3.new(0, 2, 0)
local MAX_SCALE_ANGLE = 50
local EARLY = 0.3 -- lệnh tới sớm chừng này thì vẫn nhận, nhịp đầu chờ tới đúng giờ

function BreathService.new(players: PlayerService.PlayerService, combat: CombatService.CombatService, mobs: MobService.MobService): BreathService
	local state: State = { players = players, combat = combat, mobs = mobs, streams = {}, readyAt = {}, aimSentAt = 0 }
	return setmetatable(state, BreathService)
end

local function usable(aim: any): boolean
	return typeof(aim) == "Vector3" and aim.X == aim.X and aim.Y == aim.Y and aim.Z == aim.Z and aim.Magnitude < 1e6
end

function BreathService.IsActive(self: BreathService, userId: number): boolean
	return self.streams[userId] ~= nil
end

-- Bắt đầu phun. Trả về lý do nếu bị từ chối, nil nếu được.
function BreathService.Start(self: BreathService, userId: number, aim: any, now: number): string?
	local session = self.players:Get(userId)
	if not session or not session.element or not usable(aim) or self.combat:IsDown(userId, now) then
		return "Invalid"
	end
	local stream = self.streams[userId]
	if stream then
		stream.aim = aim
		return nil
	end
	local readyAt = self.readyAt[userId] or 0
	local reason = if GrowthRules.needMount(session.stage, session.mounted) then "Mount" elseif now < readyAt - EARLY then "Cooldown" else nil
	if reason then
		Remotes.get("BreathEnded"):FireClient(session.player, { key = "p" .. userId } :: Types.BreathEnded) -- máy họ đang diễn: tắt đi
		return reason
	end
	local startedAt = math.max(now, readyAt)
	self.streams[userId] = { aim = aim, startedAt = startedAt, ticks = 0 }
	session.player:SetAttribute("BreathEndsAt", startedAt + B.Burst)
	local payload: Types.BreathBegan = { key = "p" .. userId, element = session.element, aim = aim, at = now }
	Remotes.get("BreathBegan"):FireAllClients(payload)
	return nil
end

function BreathService.Aim(self: BreathService, userId: number, aim: any)
	local stream = self.streams[userId]
	if stream and usable(aim) then
		stream.aim = aim
	end
end

function BreathService.Stop(self: BreathService, userId: number)
	local stream = self.streams[userId]
	if stream then
		self.streams[userId] = nil
		local now = workspace:GetServerTimeNow()
		local readyAt = CombatRules.breathReadyAt(stream.startedAt, now, stream.ticks, B)
		self.readyAt[userId] = readyAt
		local session = self.players:Get(userId)
		if session then
			session.player:SetAttribute("BreathEndsAt", math.min(now, stream.startedAt + B.Burst))
			session.player:SetAttribute("BreathReadyAt", readyAt)
		end
		local payload: Types.BreathEnded = { key = "p" .. userId }
		Remotes.get("BreathEnded"):FireAllClients(payload)
	end
end

-- Một nhịp phun của một người
local function tick(self: BreathService, userId: number, stream: Stream, now: number)
	local session = self.players:Get(userId)
	local position = self.players:GetPosition(userId)
	if not session or not position or not session.element then
		return
	end
	local origin = position + LIFT
	local ux, _, uz = CombatRules.aimDirection(origin.X, origin.Y, origin.Z, stream.aim.X, stream.aim.Y, stream.aim.Z, C.MaxAimDistance)
	if not ux or not uz then
		return
	end
	local flat = math.sqrt(ux * ux + uz * uz)
	if flat < 0.05 then
		return
	end
	local dx, dz = ux / flat, uz / flat
	local info = B.Element[session.element]
	local scale = session.breathScale
	local grow = if scale and now < scale.untilAt then scale.mult else 1
	local range = (B.ConeRange * (info.range or 1) + B.ConeTolerance) * (if grow > 1 then 1.2 else 1)
	if session.mounted then
		range += Config.Ride.MouthReach[session.stage] or 0
	end
	local half = math.min(B.HalfAngle * grow, MAX_SCALE_ANGLE)
	local lag = math.min(session.player:GetNetworkPing(), C.LagCompensation)
	local level = math.min(session.main and session.main.level or 1, session.levelCap or 1e9)

	local list: { { entry: MobService.Entry, distance: number } } = {}
	for _, near in self.mobs:Nearby(origin.X, origin.Z, range + 8, origin.Y) do
		local entry = near.entry
		local x, z = self.mobs:PositionAt(entry, lag, now)
		if CombatRules.coneHit(origin.X, origin.Z, dx, dz, range, half, x, z, entry.brain.def.radius) then
			table.insert(list, { entry = entry, distance = near.distance })
		end
	end
	table.sort(list, function(a: { entry: MobService.Entry, distance: number }, b: { entry: MobService.Entry, distance: number })
		return a.distance < b.distance
	end)
	local coef = info.mult * B.Tick * B.TickBoost * grow
	for i = 1, math.min(#list, B.MaxTargets) do
		local entry = list[i].entry
		local amount = CombatRules.damage(session.power, coef, level, entry.level, session.element, entry.element, C)
		self.mobs:Damage(entry.id, amount, userId, "Breath")
		if info.burnCoef then
			self.mobs:Burn(entry.id, userId, session.power * info.burnCoef, info.burnTime or 2, now)
		end
		if info.slowPct then
			self.mobs:Slow(entry.id, info.slowPct / 100, info.slowTime or 1, now)
		end
	end
	-- Sét: thỉnh thoảng lan thêm sang một con đứng gần con đầu tiên
	local first = list[1]
	if info.arc and first and #list <= B.MaxTargets then
		for _, near in self.mobs:Nearby(first.entry.brain.x, first.entry.brain.z, 8) do
			local other = near.entry
			local counted = false
			for i = 1, math.min(#list, B.MaxTargets) do
				counted = counted or list[i].entry == other
			end
			if not counted then
				self.mobs:Damage(other.id, CombatRules.damage(session.power, coef * info.arc, level, other.level, session.element, other.element, C), userId, "Breath")
				break
			end
		end
	end
	if first then -- phun vào không khí thì không tính là đang đánh
		self.combat:MarkAttack(userId, now)
	end
end

function BreathService.Step(self: BreathService, now: number)
	for userId, stream in self.streams do
		local session = self.players:Get(userId)
		if not session or self.combat:IsDown(userId, now) or GrowthRules.needMount(session.stage, session.mounted) then
			self:Stop(userId)
		elseif now >= stream.startedAt + B.Burst then
			self:Stop(userId)
		elseif now >= stream.startedAt + stream.ticks * B.Tick then
			stream.ticks += 1
			tick(self, userId, stream, now)
		end
	end
	-- Hướng phun của mọi người, cho client dựng tia cho đúng chiều (10 lần mỗi giây)
	if now - self.aimSentAt >= 0.1 and next(self.streams) then
		self.aimSentAt = now
		local list = {}
		for userId, stream in self.streams do
			table.insert(list, { key = "p" .. userId, aim = stream.aim } :: Types.BreathAim)
		end
		Remotes.unreliable("BreathAims"):FireAllClients(list)
	end
end

function BreathService.RemovePlayer(self: BreathService, userId: number)
	self:Stop(userId)
	self.readyAt[userId] = nil
end

return BreathService
