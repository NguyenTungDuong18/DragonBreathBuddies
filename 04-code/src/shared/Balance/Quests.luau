--!strict
-- Quests: chuỗi nhiệm vụ chính Rừng tre, điều kiện tiến hóa, Còi Rồng Cổ. Chữ nằm ở QuestText (khóa trùng id).
-- cond: loại điều kiện. Loại "kill" được đếm khi hạ quái đủ ngưỡng; các loại khác đọc thẳng từ hồ sơ mỗi giây, nên làm trước cũng được tính.
export type Cond = { t: string, n: number?, kind: string?, id: string? }
export type Dest = { area: string?, place: string? } -- đích chỉ đường: vùng, hoặc cổng (Nest, Plaza)
export type Reward = { gold: number?, xp: number?, items: { { id: string, count: number } }? }
export type Step = { id: string, cond: Cond, dest: Dest, narrator: string, tutorial: boolean?, reward: Reward }

local Quests = {
	-- Tiến hóa lần 1: cấp 20 + việc này + nguyên liệu. Mỗi rồng một bộ đếm: rồng chính đếm từ đầu, rồng phụ đếm từ khi đủ cấp 20 (nhiệm vụ riêng).
	-- LaTre rớt 15-20% mỗi quái, 60 chiếc gom xong quanh cấp 18-20 (bài story canh); NhuaThieng 50% từ tinh anh, chắc chắn từ boss.
	evolve = { kills = 40, elites = 1, materials = { { id = "LaTre", count = 60, area = "RungSau" }, { id = "NhuaThieng", count = 3, area = "RungSau" } } },
	companion = { minMainLevel = 8 }, -- đeo rồng phụ từ cấp 8 của rồng chính
	whistle = { minLevel = 10, ride = 60, wait = 300 }, -- chở bay 60 giây, chờ 5 phút
	fusion = { minLevel = 20, minStage = 2 }, -- rồng phụ phải cấp 20 và đã tiến hóa
	legacyLevel = 5, -- hồ sơ cũ đã có rồng từ cấp này thì bỏ qua hướng dẫn
	-- Chuỗi chính. 5 bước đầu là hướng dẫn 5 phút (bỏ qua được).
	chain = {
		{ id = "m01_hatch", cond = { t = "dragons", n = 1 }, dest = { place = "Nest" }, narrator = "HonRongCo", tutorial = true, reward = { gold = 30 } },
		{ id = "m02_purify", cond = { t = "kill", kind = "MangTinh", n = 3 }, dest = { area = "BiaRung" }, narrator = "HonRongCo", tutorial = true, reward = { xp = 60 } },
		{ id = "m03_fusion", cond = { t = "fusionTry" }, dest = { area = "BiaRung" }, narrator = "HonRongCo", tutorial = true, reward = { gold = 50 } },
		{ id = "m04_points", cond = { t = "spent", n = 3 }, dest = {}, narrator = "HonRongCo", tutorial = true, reward = { xp = 80 } },
		{ id = "m05_tour", cond = { t = "whistleTour" }, dest = {}, narrator = "HonRongCo", tutorial = true, reward = { gold = 50 } },
		{ id = "m06_level5", cond = { t = "level", n = 5 }, dest = { area = "BiaRung" }, narrator = "BaThen", reward = { gold = 80 } },
		{ id = "m07_egg2", cond = { t = "dragons", n = 2 }, dest = { place = "Plaza" }, narrator = "BaThen", reward = { gold = 60 } },
		{ id = "m08_companion", cond = { t = "companion" }, dest = { place = "Nest" }, narrator = "HonRongCo", reward = { xp = 150 } },
		{ id = "m09_brook", cond = { t = "area", id = "SuoiDomDom" }, dest = { area = "SuoiDomDom" }, narrator = "BaThen", reward = { gold = 100 } },
		{ id = "m10_owls", cond = { t = "kill", kind = "CuMoc", n = 15 }, dest = { area = "SuoiDomDom" }, narrator = "BaThen", reward = { xp = 300 } },
		{ id = "m11_deep", cond = { t = "area", id = "RungSau" }, dest = { area = "RungSau" }, narrator = "BaThen", reward = { gold = 150 } },
		{ id = "m12_elite", cond = { t = "elite", n = 1 }, dest = { area = "RungSau" }, narrator = "BaThen", reward = { xp = 400 } },
		{ id = "m13_evolve", cond = { t = "evolved" }, dest = { place = "Nest" }, narrator = "HonRongCo", reward = { gold = 300 } },
		{
			id = "m14_boss",
			cond = { t = "boss", id = "MocTinh" },
			dest = { area = "SanMocTinh" },
			narrator = "BaThen",
			reward = { gold = 500, xp = 800, items = { { id = "SuongQuen", count = 1 } } },
		},
	} :: { Step },
}

-- Mục tiêu và vùng của một bước, cho giao diện theo dõi nhiệm vụ
function Quests.get(id: string): { id: string, goal: number, area: string?, place: string?, kind: string, narrator: string, tutorial: boolean }?
	for _, step in Quests.chain do
		if step.id == id then
			return {
				id = id, goal = step.cond.n or 1, area = step.dest.area, place = step.dest.place,
				kind = step.cond.t, narrator = step.narrator, tutorial = step.tutorial == true,
			}
		end
	end
	return nil
end

return Quests
