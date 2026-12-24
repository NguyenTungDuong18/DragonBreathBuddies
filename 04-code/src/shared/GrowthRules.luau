--!strict
-- GrowthRules: đường cong cấp, XP, tiến hóa. Thuần logic, server quyết định, client chỉ đọc để vẽ.
-- XP cho một cấp = số phút theo bảng mục 5 x số quái/phút x XP một quái thường cùng cấp, nên đổi sức quái không lệch thời gian.
local GrowthRules = {}

export type Stage = { name: string, from: number, power: number }
export type Rules = {
	MaxLevel: number,
	EvolveAt: { number },
	OverflowLevels: number,
	KillsPerMinute: number,
	NormalXp: number,
	LevelGrowth: number,
	Anchors: { { number } }, -- { cấp, tổng phút tới đó, phút mỗi cấp tại đó }
	Stages: { Stage },
}

local minutesCache: { [Rules]: { number } } = {}

-- Nội suy theo cấp (hàm mũ giữa hai mốc), rồi co từng đoạn cho khớp tổng phút của bảng
local function build(rules: Rules): { number }
	local anchors = rules.Anchors
	local out: { number } = {}
	local prevLevel, prevTotal = 1, 0
	for i, anchor in anchors do
		local level, total, perLevel = anchor[1], anchor[2], anchor[3]
		local from = if i == 1
			then perLevel * (anchors[2][3] / perLevel) ^ (-(level - 1) / (anchors[2][1] - level))
			else anchors[i - 1][3]
		local raw, sum = {}, 0
		for l = prevLevel, level - 1 do
			raw[l] = from * (perLevel / from) ^ ((l - prevLevel) / (level - prevLevel))
			sum += raw[l]
		end
		for l = prevLevel, level - 1 do
			out[l] = raw[l] * (total - prevTotal) / sum
		end
		prevLevel, prevTotal = level, total
	end
	out[prevLevel] = anchors[#anchors][3] -- cấp tối đa: chỉ để tính trần dồn XP
	return out
end

-- Số phút để lên từ cấp này
function GrowthRules.minutes(level: number, rules: Rules): number
	local list = minutesCache[rules]
	if not list then
		list = build(rules)
		minutesCache[rules] = list
	end
	return list[math.clamp(level, 1, rules.MaxLevel)]
end

-- XP cần để từ cấp này lên cấp kế
function GrowthRules.xpNeed(level: number, rules: Rules): number
	return math.floor(GrowthRules.minutes(level, rules) * rules.KillsPerMinute * rules.NormalXp * rules.LevelGrowth ^ (level - 1) + 0.5)
end

-- Cấp trần của giai đoạn (1 Bé, 2 Thiếu niên, 3 Trưởng thành)
function GrowthRules.capOf(stage: number, rules: Rules): number
	return rules.EvolveAt[stage] or rules.MaxLevel
end

-- Cộng XP. Tới cấp trần của giai đoạn thì dồn vào overflow (tối đa OverflowLevels cấp), không mất trắng.
function GrowthRules.addXp(level: number, xp: number, overflow: number, gain: number, stage: number, rules: Rules): (number, number, number)
	xp += math.max(0, gain)
	local cap = GrowthRules.capOf(stage, rules)
	while level < cap do
		local need = GrowthRules.xpNeed(level, rules)
		if xp < need then
			return level, xp, overflow
		end
		xp -= need
		level += 1
	end
	local room = if level >= rules.MaxLevel then 0 else rules.OverflowLevels * GrowthRules.xpNeed(level, rules)
	return level, 0, math.min(overflow + xp, room)
end

function GrowthRules.canEvolve(level: number, stage: number, rules: Rules): boolean
	return stage < #rules.EvolveAt + 1 and level >= GrowthRules.capOf(stage, rules)
end

-- Tiến hóa lên giai đoạn kế rồi trả lại phần XP đã dồn. Trả về giai đoạn mới, cấp, XP, XP dồn.
function GrowthRules.evolve(level: number, xp: number, overflow: number, stage: number, rules: Rules): (number, number, number, number)
	if not GrowthRules.canEvolve(level, stage, rules) then
		return stage, level, xp, overflow
	end
	local newLevel, newXp, newOverflow = GrowthRules.addXp(level, xp, 0, overflow, stage + 1, rules)
	return stage + 1, newLevel, newXp, newOverflow
end

-- Cưỡi và bay từ Thiếu niên. Nhận số giai đoạn hoặc tên cũ ("Youth", "Adult") cho client chưa đổi.
function GrowthRules.canRide(stage: number | string): boolean
	return if type(stage) == "number" then stage >= 2 else stage == "Youth" or stage == "Adult"
end

-- Chuyển dữ liệu cũ: cấp 10+ là Thiếu niên, 25+ là Trưởng thành
function GrowthRules.stageFromOldLevel(level: number): number
	return if level >= 25 then 3 elseif level >= 10 then 2 else 1
end

-- Tương thích client cũ, gỡ khi client đọc dragon.stage (Mốc 7)
function GrowthRules.stageOf(level: number, rules: Rules): Stage
	local best = rules.Stages[1]
	for _, stage in rules.Stages do
		if level >= stage.from then
			best = stage
		end
	end
	return best
end

function GrowthRules.xpForNext(level: number, rules: Rules): number
	return GrowthRules.xpNeed(level, rules)
end

function GrowthRules.power(base: number, level: number, rules: Rules): number
	return base * rules.LevelGrowth ^ (level - 1)
end

return GrowthRules
