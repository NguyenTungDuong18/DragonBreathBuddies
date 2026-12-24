--!strict
-- FusionRules: luật Hợp Hơi thuần logic, chạy trên server (client chỉ dùng để gợi ý).
local FusionRules = {}

local RECIPES: { [string]: string } = {
	["Fire+Ice"] = "SteamBurst",
	["Fire+Storm"] = "PlasmaCannon",
	["Fire+Wind"] = "FireTornado",
	["Ice+Storm"] = "CrystalRain",
	["Ice+Wind"] = "AuroraBlizzard",
	["Storm+Wind"] = "ThunderTwister",
}

export type Rules = { Window: number, Range: number, Cooldown: number, Multiplier: number }

export type Breath = {
	userId: number, -- có phần lẻ 0.5 = Bé Khói của người chơi đó
	element: string,
	power: number,
	targetId: string,
	position: { x: number, y: number, z: number },
	at: number,
}

export type Fusion = { recipe: string, power: number, userIds: { number } }

-- Bé Khói dùng id của chủ cộng 0.5. Không dùng số âm vì người chơi thử trong Studio có id âm.
function FusionRules.helperId(userId: number): number
	return userId + 0.5
end

function FusionRules.isHelper(id: number): boolean
	return id % 1 ~= 0
end

-- Khóa rồng gửi qua mạng: người chơi "p<id>", Bé Khói "k<id của chủ>"
function FusionRules.dragonKey(id: number): string
	return if FusionRules.isHelper(id) then string.format("k%d", id - 0.5) else string.format("p%d", id)
end

function FusionRules.recipeOf(a: string, b: string): string?
	return RECIPES[if a < b then a .. "+" .. b else b .. "+" .. a]
end

-- Thử ghép hai hơi thở. Thành công thì ghi luôn hồi chiêu vào readyAt.
function FusionRules.tryFuse(a: Breath, b: Breath, readyAt: { [number]: number }, rules: Rules): (Fusion?, string?)
	if a.userId == b.userId then
		return nil, "cùng một người chơi"
	end
	if a.targetId == "" or a.targetId ~= b.targetId then
		return nil, "khác mục tiêu"
	end
	if math.abs(a.at - b.at) > rules.Window then
		return nil, "lệch nhịp"
	end
	local dx = a.position.x - b.position.x
	local dy = a.position.y - b.position.y -- rồng bay được nên tính cả độ cao
	local dz = a.position.z - b.position.z
	if dx * dx + dy * dy + dz * dz > rules.Range ^ 2 then
		return nil, "đứng quá xa"
	end
	local recipe = FusionRules.recipeOf(a.element, b.element)
	if not recipe then
		return nil, "không có công thức"
	end
	local now = math.max(a.at, b.at)
	if now < (readyAt[a.userId] or 0) or now < (readyAt[b.userId] or 0) then
		return nil, "đang hồi chiêu"
	end
	readyAt[a.userId] = now + rules.Cooldown
	readyAt[b.userId] = now + rules.Cooldown
	return {
		recipe = recipe,
		power = (a.power + b.power) * rules.Multiplier,
		userIds = { a.userId, b.userId },
	},
		nil
end

return FusionRules
