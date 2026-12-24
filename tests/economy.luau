-- Mô phỏng kinh tế: 300 người chơi ảo, dùng đúng số trong Config và đúng luật của game.
-- Chạy: tools/lune run tests/economy.luau
-- Giả định (mục 7 của catalog): 30% số nhịp thổi có Hợp Hơi, mất 2 giây đi giữa hai viên ngọc,
-- một nửa tiền để ấp trứng, một nửa để dành mở vùng. Người thật chậm hơn vì còn ngắm cảnh.
local Config = require("../src/shared/Config")
local GrowthRules = require("../src/shared/GrowthRules")
local EggRules = require("../src/server/Rules/EggRules")
local DragonRules = require("../src/server/Rules/DragonRules")

local PLAYERS, HOURS = 300, 1.5
local FUSION_CHANCE = 0.3
local TRAVEL = 2
local SPLASH = 2 -- một Lốc Lửa thường quét trúng 2 viên đang còn sống
local ZONE2 = 800
local growth = Config.Growth

local function rarityOf(dragon: any): any
	return Config.Rarity[dragon.species]
end
local function powerOf(dragon: any, level: number): number
	return GrowthRules.power(rarityOf(dragon).power * Config.ZoneStats[dragon.zone].eggPower, level, growth)
end

local function play(solo: boolean): { [string]: number }
	local marks: { [string]: number } = {}
	local t, eggFund, zoneFund, zone, pity, nextId = 20, 0, 0, 1, 0, 1 -- 20 giây đầu xem trứng nở
	local dragons = {}
	local main: any = nil
	local function mark(name: string)
		marks[name] = marks[name] or t / 60
	end
	local function addXp(xp: number)
		main.level, main.xp = GrowthRules.addXp(main.level, main.xp, xp, growth)
		if main.level >= 10 then
			mark("Tiến hóa cấp 10")
		end
		if main.level >= 25 then
			mark("Trưởng thành cấp 25")
		end
	end
	local function hatch()
		local rarity
		rarity, pity = EggRules.roll(math.random(), pity, Config.Egg.PityAt, Config.Rarity)
		local new = { id = "d" .. nextId, species = rarity, level = 1, xp = 0, nameKey = "", locked = false, zone = zone, trained = false }
		nextId += 1
		table.insert(dragons, new)
		if rarity == "Legendary" or rarity == "Mythic" then
			mark("Huyền thoại đầu tiên")
		end
		if not main then
			main = new
			new.trained = true
			return
		end
		mark("Trứng thứ hai")
		if powerOf(new, math.max(1, main.level // 2)) > powerOf(main, main.level) * 0.75 then
			DragonRules.promote(new, main) -- con mới có tiềm năng hơn hẳn
			main = new
		elseif DragonRules.canRelease(dragons, new.id, main.id) then
			table.remove(dragons)
			addXp(DragonRules.releaseXp(Config.Rarity[rarity].release, zone, Config.Dragons.ReleaseZoneFactor))
		end
	end
	hatch()
	local left = Config.ZoneStats[1].crystalHealth
	local function broke()
		local stats = Config.ZoneStats[zone]
		addXp(stats.crystalHealth * growth.XpPerHealth)
		if zone == 1 then
			eggFund += stats.crystalGold / 2
			zoneFund += stats.crystalGold / 2
		else
			eggFund += stats.crystalGold
		end
	end
	while t < HOURS * 3600 do
		local power = powerOf(main, main.level)
		local breathSeconds = math.min(Config.Breath.Duration, left / power)
		t += breathSeconds + Config.Breath.Cooldown
		left -= power * breathSeconds
		if math.random() < (if solo then 0.1 else FUSION_CHANCE) then
			-- Bạn chơi ngang sức; một mình thì Bé Khói giúp khoảng 30 giây một lần ở 60%
			local damage = power * 2 * Config.Fusion.Multiplier * (if solo then Config.Buddy.FusionScale else 1)
			addXp(growth.FusionXp)
			left -= damage
			for _ = 2, SPLASH do
				if damage >= Config.ZoneStats[zone].crystalHealth then
					broke()
				end
			end
		end
		if left <= 0 then
			broke()
			left = Config.ZoneStats[zone].crystalHealth
			t += TRAVEL
			if zone == 1 and zoneFund >= ZONE2 then
				zone = 2
				mark("Mở Động Ngọc")
				left = Config.ZoneStats[2].crystalHealth
			end
			if eggFund >= Config.ZoneStats[zone].eggPrice then
				eggFund -= Config.ZoneStats[zone].eggPrice
				hatch()
			end
		end
	end
	return marks
end

local GOALS = {
	{ "Trứng thứ hai", 2 },
	{ "Tiến hóa cấp 10", 5.5 },
	{ "Mở Động Ngọc", 17 },
	{ "Huyền thoại đầu tiên", 27 },
	{ "Trưởng thành cấp 25", 30 },
}
math.randomseed(2026)
local function median(name: string, runs: { any }): number
	local list = {}
	for _, marks in runs do
		table.insert(list, marks[name] or math.huge)
	end
	table.sort(list)
	return list[#list // 2]
end
local together, alone = {}, {}
for i = 1, PLAYERS do
	together[i], alone[i] = play(false), play(true)
end
print("| Mốc (phút, trung vị) | Mục tiêu | Có bạn | Một mình |")
print("| --- | --- | --- | --- |")
for _, goal in GOALS do
	print(string.format("| %s | %.1f | %.1f | %.1f |", goal[1], goal[2], median(goal[1], together), median(goal[1], alone)))
end
