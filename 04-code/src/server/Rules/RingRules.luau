--!strict
-- RingRules: đường đua vòng sáng. Phải qua lần lượt từng vòng, đủ hết trong thời gian cho phép thì có thưởng.
local RingRules = {}
RingRules.__index = RingRules

export type Point = { x: number, y: number, z: number }
export type Rules = { Radius: number, Tolerance: number, TimeLimit: number, Cooldown: number }
type Run = { next: number, startedAt: number, last: Point?, rewardAt: number }
type State = { rules: Rules, rings: { Point }, runs: { [number]: Run } }
export type RingRules = typeof(setmetatable({} :: State, RingRules))
export type Outcome = "none" | "passed" | "finished" | "finishedNoReward" | "timeout"

function RingRules.new(rules: Rules, rings: { Point }): RingRules
	local state: State = { rules = rules, rings = rings, runs = {} }
	return setmetatable(state, RingRules)
end

-- Khoảng cách từ tâm vòng tới đoạn đường vừa bay, vì mỗi nhịp server người chơi đi được vài stud
local function distanceToPath(c: Point, a: Point, b: Point): number
	local dx, dy, dz = b.x - a.x, b.y - a.y, b.z - a.z
	local length = dx * dx + dy * dy + dz * dz
	local t = if length < 1e-6 then 0 else math.clamp(((c.x - a.x) * dx + (c.y - a.y) * dy + (c.z - a.z) * dz) / length, 0, 1)
	local x, y, z = a.x + dx * t - c.x, a.y + dy * t - c.y, a.z + dz * t - c.z
	return math.sqrt(x * x + y * y + z * z)
end

function RingRules.NextOf(self: RingRules, userId: number): number
	local run = self.runs[userId]
	return if run then run.next else 1
end

function RingRules.Move(self: RingRules, userId: number, p: Point, now: number): Outcome
	local run = self.runs[userId]
	if not run then
		local new: Run = { next = 1, startedAt = 0, rewardAt = 0 }
		self.runs[userId] = new
		run = new
	end
	local last = run.last or p
	run.last = p
	if run.next > 1 and now - run.startedAt > self.rules.TimeLimit then
		run.next = 1
		return "timeout"
	end
	if distanceToPath(self.rings[run.next], last, p) > self.rules.Radius + self.rules.Tolerance then
		return "none"
	end
	if run.next == 1 then
		run.startedAt = now
	end
	run.next += 1
	if run.next <= #self.rings then
		return "passed"
	end
	run.next = 1
	if now < run.rewardAt then
		return "finishedNoReward"
	end
	run.rewardAt = now + self.rules.Cooldown
	return "finished"
end

-- Xuống rồng hoặc bị dịch chuyển: quên vị trí cũ để không "bay xuyên" vòng; bỏ lượt đang bay
function RingRules.Cancel(self: RingRules, userId: number)
	local run = self.runs[userId]
	if run then
		run.next = 1
		run.last = nil
	end
end

function RingRules.Remove(self: RingRules, userId: number)
	self.runs[userId] = nil
end

return RingRules
