--!strict
-- LruCache: bộ nhớ đệm có giới hạn. Đầy thì bỏ món lâu không dùng nhất.
-- MeshLoader dùng để giữ mesh đã đổi màu theo loài: xem hết 20 loài x 3 cỡ mà giữ tất cả thì điện thoại hết RAM.
local LruCache = {}
LruCache.__index = LruCache

type State<T> = { limit: number, items: { [any]: T }, order: { any } }
export type LruCache<T> = typeof(setmetatable({} :: State<T>, LruCache))

function LruCache.new<T>(limit: number): LruCache<T>
	local state: State<T> = { limit = limit, items = {}, order = {} }
	return setmetatable(state, LruCache) :: any
end

function LruCache.Get<T>(self: LruCache<T>, key: any): T?
	local item = self.items[key]
	if item ~= nil then
		local at = table.find(self.order, key)
		if at and at < #self.order then
			table.remove(self.order, at)
			table.insert(self.order, key)
		end
	end
	return item
end

function LruCache.Put<T>(self: LruCache<T>, key: any, item: T)
	if self.items[key] == nil then
		table.insert(self.order, key)
	end
	self.items[key] = item
	while #self.order > self.limit do
		self.items[table.remove(self.order, 1)] = nil :: any
	end
end

function LruCache.Count<T>(self: LruCache<T>): number
	return #self.order
end

return LruCache
