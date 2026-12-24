--!strict
-- StatRules: bốn chỉ số (hp, atk, skill, mana), điểm mỗi cấp, pha loãng. Thuần logic.
local StatRules = {}

export type Stats = { hp: number, atk: number, skill: number, mana: number }
export type Rules = {
	PerLevel: number,
	Max: number,
	LevelGrowth: number,
	PerPoint: { [string]: number },
	BaseHp: number,
	BaseMana: number,
	Dilute: { { number } },
}

StatRules.NAMES = { "hp", "atk", "skill", "mana" }

function StatRules.empty(): Stats
	return { hp = 0, atk = 0, skill = 0, mana = 0 }
end

function StatRules.spent(stats: Stats): number
	return stats.hp + stats.atk + stats.skill + stats.mana
end

-- Sức tăng 5% mỗi cấp, cộng dồn
function StatRules.levelMult(level: number, rules: Rules): number
	return rules.LevelGrowth ^ (level - 1)
end

function StatRules.available(level: number, stats: Stats, rules: Rules): number
	return math.max(0, rules.PerLevel * (level - 1) - StatRules.spent(stats))
end

-- Phần cộng từ trang bị, Ấn, sao, thiên phú: 40% đầu trọn vẹn, 40-80% một nửa, trên 80% một phần tư
function StatRules.dilute(bonus: number, rules: Rules): number
	local total, from = 0, 0
	for _, band in rules.Dilute do
		local top, weight = band[1], band[2]
		if bonus <= from then
			break
		end
		total += (math.min(bonus, top) - from) * weight
		from = top
	end
	return total
end

-- Hệ số của một chỉ số: điểm cộng (không pha loãng) + phần cộng từ đồ (đã pha loãng)
function StatRules.mult(name: string, stats: Stats, bonus: number, rules: Rules): number
	return 1 + rules.PerPoint[name] * (stats :: any)[name] + StatRules.dilute(bonus, rules)
end

function StatRules.hpMax(level: number, stats: Stats, bonus: number, rules: Rules): number
	return math.floor(rules.BaseHp * StatRules.levelMult(level, rules) * StatRules.mult("hp", stats, bonus, rules) + 0.5)
end

function StatRules.manaMax(stats: Stats, bonus: number, rules: Rules): number
	return math.floor(rules.BaseMana * StatRules.mult("mana", stats, bonus, rules) + 0.5)
end

-- Sức phun hơi hoặc chiêu: sức gốc x cấp x chỉ số
function StatRules.power(base: number, level: number, name: string, stats: Stats, bonus: number, rules: Rules): number
	return base * StatRules.levelMult(level, rules) * StatRules.mult(name, stats, bonus, rules)
end

-- Kiểm tra yêu cầu cộng điểm từ client. Số nguyên không âm, không vượt điểm đang có, không vượt trần mỗi chỉ số.
function StatRules.canAdd(stats: Stats, add: any, level: number, rules: Rules): boolean
	if type(add) ~= "table" then
		return false
	end
	local sum = 0
	for _, name in StatRules.NAMES do
		local n = add[name] or 0
		if type(n) ~= "number" or n ~= n or n < 0 or n % 1 ~= 0 or n > rules.Max then
			return false
		end
		if (stats :: any)[name] + n > rules.Max then
			return false
		end
		sum += n
	end
	return sum > 0 and sum <= StatRules.available(level, stats, rules)
end

function StatRules.add(stats: Stats, add: any): Stats
	local result = StatRules.empty()
	for _, name in StatRules.NAMES do
		(result :: any)[name] = (stats :: any)[name] + (add[name] or 0)
	end
	return result
end

-- Tự cộng: chia đều, lần lượt máu, tấn công, chiêu, mana, bỏ qua chỉ số đã đầy
function StatRules.auto(stats: Stats, level: number, rules: Rules): Stats
	local result = StatRules.add(stats, {})
	local left = StatRules.available(level, result, rules)
	local i, stuck = 0, 0
	while left > 0 and stuck < 4 do
		local name = StatRules.NAMES[i % 4 + 1]
		i += 1
		if (result :: any)[name] < rules.Max then
			(result :: any)[name] += 1
			left -= 1
			stuck = 0
		else
			stuck += 1
		end
	end
	return result
end

return StatRules
