--!strict
-- DragonRules: đổi rồng chính, thả rồng trùng. Thuần logic.
local DragonRules = {}

export type Dragon = {
	id: string,
	species: string,
	level: number,
	xp: number,
	nameKey: string,
	locked: boolean,
	zone: number,
	stage: number,
	stats: { hp: number, atk: number, skill: number, mana: number },
	autoStats: boolean,
	overflowXp: number,
	kills: number,
	elites: number,
	sealId: string?,
}

function DragonRules.find(dragons: { Dragon }, id: string?): (Dragon?, number?)
	for i, dragon in dragons do
		if dragon.id == id then
			return dragon, i
		end
	end
	return nil, nil
end

-- Chỉ thả được rồng trùng loài, không khóa và không phải rồng chính. Trả về lý do nếu không được.
function DragonRules.canRelease(dragons: { Dragon }, id: string, mainId: string?, companionId: string?): (boolean, string?)
	local dragon = DragonRules.find(dragons, id)
	if not dragon then
		return false, "missing"
	elseif id == mainId then
		return false, "main"
	elseif id == companionId then
		return false, "companion"
	elseif dragon.locked then
		return false, "locked"
	end
	for _, other in dragons do
		if other.id ~= id and other.species == dragon.species then
			return true, nil
		end
	end
	return false, "last"
end

function DragonRules.releaseXp(base: number, zone: number, zoneFactor: number): number
	return base * (if zone > 1 then zoneFactor ^ (zone - 1) else 1)
end

return DragonRules
