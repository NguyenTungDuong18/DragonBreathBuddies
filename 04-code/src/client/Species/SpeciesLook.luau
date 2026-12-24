--!strict
-- SpeciesLook: ngoại hình của 20 loài. Đổi màu nằm ở Recolor + Palettes, phụ kiện nằm ở Ornaments.
local Ornaments = require(script.Parent.Ornaments)
local Recolor = require(script.Parent.Recolor)

export type Look = { key: string, recolor: (Color3) -> Color3 }
export type Dress = { Update: (self: any, dt: number) -> (), Destroy: (self: any) -> () }

local SpeciesLook = {}
local looks: { [string]: Look | false } = {}

-- Màu của loài; nil với loài Thường (giữ màu gốc của mesh). Kết quả dùng chung nên MeshLoader chỉ dựng một lần.
function SpeciesLook.of(speciesId: string?, stage: string): Look?
	if not speciesId then
		return nil
	end
	local id = if stage == "Adult" then speciesId .. "@Adult" else speciesId
	local known = looks[id]
	if known == nil then
		local recolor = Recolor.species(speciesId, stage)
		if recolor then
			local look: Look = { key = id, recolor = recolor }
			looks[id] = look
			return look
		end
		looks[id] = false
		return nil
	end
	return if known then known :: Look else nil
end

-- Phụ kiện theo độ hiếm. Gọi Update(dt) sau dragon:Update(dt); Destroy trước khi hủy rồng.
function SpeciesLook.dress(dragon: any, speciesId: string?, stage: string): Dress
	return Ornaments.dress(dragon, speciesId, stage)
end

return SpeciesLook
