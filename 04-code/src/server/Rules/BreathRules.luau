--!strict
-- BreathRules: nhịp thổi 2 giây, nghỉ 1 giây. Chỉ tính theo giờ server.
local BreathRules = {}
BreathRules.__index = BreathRules

export type Rules = { Duration: number, Cooldown: number, TickInterval: number }
export type Active = { targetId: string, at: number, endsAt: number, nextTick: number }
type State = { rules: Rules, active: { [number]: Active }, readyAt: { [number]: number } }
export type BreathRules = typeof(setmetatable({} :: State, BreathRules))

function BreathRules.new(rules: Rules): BreathRules
	local state: State = { rules = rules, active = {}, readyAt = {} }
	return setmetatable(state, BreathRules)
end

function BreathRules.TryStart(self: BreathRules, userId: number, targetId: string, now: number): (Active?, string?)
	if self.active[userId] then
		return nil, "đang thổi"
	end
	if now < (self.readyAt[userId] or 0) then
		return nil, "đang nghỉ"
	end
	local breath: Active = {
		targetId = targetId,
		at = now,
		endsAt = now + self.rules.Duration,
		nextTick = now + self.rules.TickInterval,
	}
	self.active[userId] = breath
	return breath, nil
end

-- Kết thúc hơi thở, trả về lúc được thổi lại (nil nếu không đang thổi).
function BreathRules.Stop(self: BreathRules, userId: number, now: number): number?
	local breath = self.active[userId]
	if not breath then
		return nil
	end
	self.active[userId] = nil
	local readyAt = math.min(now, breath.endsAt) + self.rules.Cooldown
	self.readyAt[userId] = readyAt
	return readyAt
end

-- Số nhịp sát thương đã tới hạn. Server giật vẫn không mất hay thừa nhịp.
function BreathRules.TakeTicks(self: BreathRules, userId: number, now: number): number
	local breath = self.active[userId]
	if not breath then
		return 0
	end
	local limit = math.min(now, breath.endsAt) + 1e-6
	local count = 0
	while breath.nextTick <= limit do
		breath.nextTick += self.rules.TickInterval
		count += 1
	end
	return count
end

-- Sớm nhất lúc nào được thổi lại
function BreathRules.ReadyAt(self: BreathRules, userId: number): number
	local breath = self.active[userId]
	return if breath then breath.endsAt + self.rules.Cooldown else self.readyAt[userId] or 0
end

function BreathRules.Remove(self: BreathRules, userId: number)
	self.active[userId] = nil
	self.readyAt[userId] = nil
end

return BreathRules
