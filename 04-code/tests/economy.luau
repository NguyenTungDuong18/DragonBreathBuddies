-- Mô phỏng kinh tế: 300 người chơi ảo đánh quái đúng cấp, dồn vàng ấp trứng. Dùng đúng số trong Config và đúng luật của game.
-- Chạy: tools/lune run tests/economy.luau. Bảng quay trứng làm lại ở Mốc 8; bài này canh để giá hiện tại không vỡ.
-- Thời gian lên cấp ở đây chỉ là nhịp danh nghĩa (KillsPerMinute); balance.luau mới tính theo sức đánh thật.
local kit = require("./kit")
local Config = require("../src/shared/Config")
local GrowthRules = require("../src/shared/GrowthRules")
local EggRules = require("../src/server/Rules/EggRules")
local RewardRules = require("../src/server/Rules/RewardRules")

local PLAYERS, MINUTES = 300, 120
local growth = Config.Growth

local function mobAt(level: number): any
	return if level <= 7 then Config.Mobs.MangTinh elseif level <= 14 then Config.Mobs.CuMoc else Config.Mobs.TreGay
end
local function play(): { [string]: number }
	local marks: { [string]: number } = {}
	local level, xp, over, stage, gold, pity = 1, 0, 0, 1, 0, 0
	for kill = 1, MINUTES * growth.KillsPerMinute do
		local minute = kill / growth.KillsPerMinute
		local mob, mobLevel = mobAt(level), math.min(level, 20)
		gold += RewardRules.gold(mob.gold, mobLevel, Config.Combat.GoldPerLevel)
		level, xp, over = GrowthRules.addXp(level, xp, over, RewardRules.xp(mob.xp, mobLevel, Config.Stats.LevelGrowth, 1), stage, growth)
		if level == 20 and stage == 1 then
			marks.level20 = minute
			stage, level, xp, over = GrowthRules.evolve(level, xp, over, stage, growth)
		end
		if gold >= Config.Egg.Price then
			gold -= Config.Egg.Price
			marks.egg = marks.egg or minute
			marks.eggs = (marks.eggs or 0) + 1
			local rarity
			rarity, pity = EggRules.roll(math.random(), pity, Config.Egg.PityAt, Config.Rarity)
			if rarity == "Legendary" or rarity == "Mythic" then
				marks.legendary = marks.legendary or minute
			end
		end
	end
	return marks
end

math.randomseed(2026)
local runs = {}
for i = 1, PLAYERS do
	runs[i] = play()
end
local function median(name: string): number
	local list = {}
	for i, marks in runs do
		list[i] = marks[name] or math.huge
	end
	table.sort(list)
	return list[#list // 2]
end
print(string.format("Trung vị: trứng thứ hai phút %.1f, Huyền thoại đầu tiên phút %.0f, cấp 20 phút %.0f, %d trứng sau %d phút", median("egg"), median("legendary"), median("level20"), median("eggs"), MINUTES))
kit.test("trứng thứ hai trong 2-4 phút", function()
	assert(median("egg") >= 2 and median("egg") <= 4)
end)
kit.test("Huyền thoại đầu tiên trong 20-50 phút", function()
	assert(median("legendary") >= 20 and median("legendary") <= 50)
end)
kit.finish("economy")
