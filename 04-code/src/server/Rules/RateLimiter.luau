--!strict
-- RateLimiter: giới hạn số yêu cầu mỗi người trong cửa sổ trượt 1 giây.
local RateLimiter = {}
RateLimiter.__index = RateLimiter

type State = { max: number, window: number, hits: { [number]: { number } } }
export type RateLimiter = typeof(setmetatable({} :: State, RateLimiter))

function RateLimiter.new(maxPerWindow: number, window: number?): RateLimiter
	local state: State = { max = maxPerWindow, window = window or 1, hits = {} }
	return setmetatable(state, RateLimiter)
end

function RateLimiter.Allow(self: RateLimiter, userId: number, now: number): boolean
	local hits = self.hits[userId]
	if not hits then
		hits = {}
		self.hits[userId] = hits
	end
	while hits[1] and now - hits[1] >= self.window do
		table.remove(hits, 1)
	end
	if #hits >= self.max then
		return false -- yêu cầu bị chặn không được tính thêm, nên danh sách không phình to
	end
	table.insert(hits, now)
	return true
end

function RateLimiter.Remove(self: RateLimiter, userId: number)
	self.hits[userId] = nil
end

return RateLimiter
