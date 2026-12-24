--!strict
-- FusionMatcher: giữ các hơi thở đang chờ, ghép hơi mới với hơi hợp lệ SỚM NHẤT.
-- tryFuse được truyền vào (từ FusionRules) để file này chạy test không cần Roblox.
local FusionMatcher = {}
FusionMatcher.__index = FusionMatcher

export type Breath = {
	userId: number,
	element: string,
	power: number,
	targetId: string,
	position: { x: number, y: number, z: number },
	at: number,
}
export type Fusion = { recipe: string, power: number, userIds: { number } }
export type Rules = { Window: number, Range: number, Cooldown: number, Multiplier: number }
type TryFuse = (Breath, Breath, { [number]: number }, Rules) -> (Fusion?, string?)
export type Match = { fusion: Fusion, first: Breath, second: Breath }

type State = { rules: Rules, tryFuse: TryFuse, pending: { Breath }, readyAt: { [number]: number } }
export type FusionMatcher = typeof(setmetatable({} :: State, FusionMatcher))

function FusionMatcher.new(rules: Rules, tryFuse: TryFuse): FusionMatcher
	local state: State = { rules = rules, tryFuse = tryFuse, pending = {}, readyAt = {} }
	return setmetatable(state, FusionMatcher)
end

function FusionMatcher.Submit(self: FusionMatcher, breath: Breath): Match?
	-- Bỏ hơi đã quá hạn và hơi cũ của chính người này
	for i = #self.pending, 1, -1 do
		local old = self.pending[i]
		if old.userId == breath.userId or breath.at - old.at > self.rules.Window then
			table.remove(self.pending, i)
		end
	end
	table.sort(self.pending, function(a: Breath, b: Breath)
		if a.at == b.at then
			return a.userId < b.userId
		end
		return a.at < b.at
	end)
	for i, old in self.pending do
		local fusion = self.tryFuse(old, breath, self.readyAt, self.rules)
		if fusion then
			table.remove(self.pending, i) -- mỗi hơi thở chỉ hợp một lần
			return { fusion = fusion, first = old, second = breath }
		end
	end
	table.insert(self.pending, breath)
	return nil
end

function FusionMatcher.ReadyAt(self: FusionMatcher, userId: number): number
	return self.readyAt[userId] or 0
end

function FusionMatcher.Remove(self: FusionMatcher, userId: number)
	for i = #self.pending, 1, -1 do
		if self.pending[i].userId == userId then
			table.remove(self.pending, i)
		end
	end
	self.readyAt[userId] = nil
end

return FusionMatcher
