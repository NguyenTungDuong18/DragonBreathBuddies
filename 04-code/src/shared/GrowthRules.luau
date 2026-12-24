--!strict
-- GrowthRules: cấp, XP, giai đoạn và sức hơi. Thuần logic, server quyết định, client chỉ đọc để vẽ.
local GrowthRules = {}

export type Stage = { name: string, from: number, power: number }
export type Rules = {
	XpBase: number,
	XpExponent: number,
	PowerPerLevel: number,
	MaxLevel: number,
	Stages: { Stage },
}

-- XP cần để từ cấp này lên cấp kế
function GrowthRules.xpForNext(level: number, rules: Rules): number
	return math.floor(rules.XpBase * level ^ rules.XpExponent + 0.5)
end

function GrowthRules.stageOf(level: number, rules: Rules): Stage
	local best = rules.Stages[1]
	for _, stage in rules.Stages do
		if level >= stage.from then
			best = stage
		end
	end
	return best
end

function GrowthRules.power(base: number, level: number, rules: Rules): number
	return base * (1 + rules.PowerPerLevel * (level - 1)) * GrowthRules.stageOf(level, rules).power
end

-- Cộng XP, có thể lên nhiều cấp một lúc. Trả về cấp và XP dư.
function GrowthRules.addXp(level: number, xp: number, gain: number, rules: Rules): (number, number)
	xp += math.max(0, gain)
	while level < rules.MaxLevel do
		local need = GrowthRules.xpForNext(level, rules)
		if xp < need then
			return level, xp
		end
		xp -= need
		level += 1
	end
	return level, 0 -- cấp tối đa: không tích thêm
end

function GrowthRules.canRide(stageName: string): boolean
	return stageName == "Youth" or stageName == "Adult"
end

return GrowthRules
