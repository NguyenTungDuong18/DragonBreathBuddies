--!strict
-- Inv: cộng trừ vật phẩm trong hồ sơ. Không bao giờ để số âm hay vượt trần; lỗi thì không đổi gì.
local Load = (require :: any)(if script then (script :: any).Parent.Load else "./Load")
local Items = Load.shared("Balance/Items")

local Inv = {}

export type Bag = { [string]: number }

function Inv.count(items: Bag, id: string): number
	return items[id] or 0
end

-- Cộng, trả về số thật sự cộng được (có trần mỗi loại)
function Inv.add(items: Bag, id: string, amount: number): number
	if amount ~= amount or amount <= 0 then
		return 0
	end
	local have = items[id] or 0
	local added = math.min(math.floor(amount), Items.itemMax - have)
	if added > 0 then
		items[id] = have + added
	end
	return math.max(0, added)
end

-- Trừ nếu đủ cả danh sách; không đủ một món thì không trừ món nào
function Inv.take(items: Bag, cost: { [string]: number }): boolean
	for id, amount in cost do
		if (items[id] or 0) < amount then
			return false
		end
	end
	for id, amount in cost do
		items[id] = (items[id] or 0) - amount
	end
	return true
end

return Inv
