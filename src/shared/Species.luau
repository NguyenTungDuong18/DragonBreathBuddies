--!strict
-- Species: 20 loài rồng = 4 hệ x 5 độ hiếm. Bảng tên lấy từ mục 3 của catalog.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DBB.Config)

export type Info = { id: string, element: string, rarity: string, name: { vi: string, en: string }, basePower: number }

local Species = {}

Species.RARITIES = { "Common", "Rare", "Epic", "Legendary", "Mythic" }

-- Thường trắng, Hiếm xanh, Sử thi tím, Huyền thoại vàng, Thần thoại cầu vồng (màu này dùng khi chỉ tô được một màu)
Species.rarityColor = {
	Common = Color3.fromHex("F4F1E8"),
	Rare = Color3.fromHex("5BB8FF"),
	Epic = Color3.fromHex("B06CF2"),
	Legendary = Color3.fromHex("FFC23D"),
	Mythic = Color3.fromHex("FF6FB5"),
} :: { [string]: Color3 }

local NAMES: { [string]: { { vi: string, en: string } } } = {
	Fire = {
		{ vi = "Than Hồng", en = "Ember" },
		{ vi = "Đuốc Tre", en = "Bamboo Torch" },
		{ vi = "Lò Đồng", en = "Bronze Forge" },
		{ vi = "Nhật Thực", en = "Eclipse" },
		{ vi = "Lạc Hồng", en = "Lac Hong" },
	},
	Ice = {
		{ vi = "Sương Sớm", en = "Morning Dew" },
		{ vi = "Tuyết Sa Pa", en = "Sa Pa Snow" },
		{ vi = "Thạch Nhũ", en = "Stalactite" },
		{ vi = "Trăng Lạnh", en = "Cold Moon" },
		{ vi = "Hàn Ngọc", en = "Frost Jade" },
	},
	Storm = {
		{ vi = "Tia Chớp", en = "Spark" },
		{ vi = "Trống Hội", en = "Festival Drum" },
		{ vi = "Mưa Giông", en = "Thunder Rain" },
		{ vi = "Bão Biển", en = "Sea Storm" },
		{ vi = "Thiên Lôi", en = "Sky Thunder" },
	},
	Wind = {
		{ vi = "Sáo Trúc", en = "Bamboo Flute" },
		{ vi = "Cánh Diều", en = "Kite Wing" },
		{ vi = "Sóng Lúa", en = "Rice Wave" },
		{ vi = "Mây Fansipan", en = "Fansipan Cloud" },
		{ vi = "Phù Đổng", en = "Phu Dong" },
	},
}

local list: { Info } = {}
local byId: { [string]: Info } = {}
for _, element in Config.Elements do
	for i, rarity in Species.RARITIES do
		local info: Info = {
			id = element .. rarity,
			element = element,
			rarity = rarity,
			name = NAMES[element][i],
			basePower = Config.Rarity[rarity].power,
		}
		table.insert(list, info)
		byId[info.id] = info
	end
end
Species.list = list

function Species.get(id: string?): Info?
	return if id then byId[id] else nil
end

function Species.idOf(element: string, rarity: string): string
	return element .. rarity
end

-- 1 = Thường ... 5 = Thần thoại
function Species.rank(rarity: string?): number
	return if rarity then table.find(Species.RARITIES, rarity) or 1 else 1
end

return Species
