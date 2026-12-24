--!strict
-- EggRules: quay độ hiếm và đếm bảo hiểm. Thuần logic: số ngẫu nhiên được truyền vào nên test được.
local EggRules = {}

export type Rarity = { weight: number, power: number, release: number }

-- Thứ tự quay cố định, từ thường tới hiếm nhất
local ORDER = { "Common", "Rare", "Epic", "Legendary", "Mythic" }

local function isTop(rarity: string): boolean
	return rarity == "Legendary" or rarity == "Mythic"
end

local function pick(roll: number, names: { string }, table_: { [string]: Rarity }): string
	local total = 0
	for _, name in names do
		total += table_[name].weight
	end
	local left = roll * total
	for _, name in names do
		left -= table_[name].weight
		if left < 0 then
			return name
		end
	end
	return names[#names]
end

-- roll trong [0, 1). pity = số quả liên tiếp chưa ra Huyền thoại trở lên.
-- Trả về độ hiếm và số đếm bảo hiểm mới.
function EggRules.roll(roll: number, pity: number, pityAt: number, rarities: { [string]: Rarity }): (string, number)
	local rarity: string
	if pity >= pityAt - 1 then
		rarity = pick(roll, { "Legendary", "Mythic" }, rarities) -- bảo hiểm vẫn có cơ hội ra Thần thoại theo đúng tỉ lệ
	else
		rarity = pick(roll, ORDER, rarities)
	end
	return rarity, if isTop(rarity) then 0 else pity + 1
end

return EggRules
