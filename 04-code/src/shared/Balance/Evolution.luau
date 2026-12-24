--!strict
-- Evolution: điều kiện tiến hóa lần 1 của một con rồng. Server xét bằng đúng hàm này, giao diện vẽ từng dòng có / cần.
local Quests = (require :: any)(if script then (script.Parent :: any).Quests else "./Quests")

local Evolution = {}

-- kind: Level, Kill, Elite, Item
export type Row = { kind: string, id: string, have: number, need: number, area: string? }

Evolution.LEVEL = 20 -- trùng Config.Growth.EvolveAt[1], có bài kiểm tra canh

-- dragon.kills, dragon.elites: quái và tinh anh con rồng này đã thanh tẩy
function Evolution.requirements(dragon: any, profile: any): { ok: boolean, rows: { Row } }
	local need = Quests.evolve
	local items = if profile and profile.items then profile.items else {}
	local rows: { Row } = {
		{ kind = "Level", id = "Level", have = dragon.level, need = Evolution.LEVEL },
		{ kind = "Kill", id = "Kill", have = dragon.kills or 0, need = need.kills, area = "RungSau" },
		{ kind = "Elite", id = "TreTramDot", have = dragon.elites or 0, need = need.elites, area = "RungSau" },
	}
	for _, item in need.materials do
		table.insert(rows, { kind = "Item", id = item.id, have = items[item.id] or 0, need = item.count, area = item.area })
	end
	local ok = dragon.stage == 1 -- lần 2 (Rồng Mẹ) mở ở mốc sau
	for _, row in rows do
		ok = ok and row.have >= row.need
	end
	return { ok = ok, rows = rows }
end

return Evolution
