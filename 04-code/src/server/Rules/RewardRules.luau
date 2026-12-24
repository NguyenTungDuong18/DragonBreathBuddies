--!strict
-- RewardRules: thưởng của một con quái cho một người nhận. Đủ ngưỡng sát thương thì nhận TRỌN phần, không chia.
local RewardRules = {}

-- XP của quái ở cấp bất kỳ (giống đường cong XP: nhân growth mỗi cấp), nhân hệ số chênh cấp
function RewardRules.xp(base: number, mobLevel: number, growth: number, levelFactor: number): number
	return math.floor(base * growth ^ (mobLevel - 1) * levelFactor + 0.5)
end

function RewardRules.gold(base: number, mobLevel: number, perLevel: number): number
	return math.floor(base * (1 + perLevel * (mobLevel - 1)) + 0.5)
end

-- Rớt vật phẩm: drops là { {id, chance} }, rolls là số ngẫu nhiên 0..1 cho từng mục
function RewardRules.items(drops: { { id: string, chance: number } }?, roll: () -> number): { { id: string, count: number } }?
	local result = {}
	for _, drop in drops or {} do
		if roll() < drop.chance then
			table.insert(result, { id = drop.id, count = 1 })
		end
	end
	return if #result > 0 then result else nil
end

return RewardRules
