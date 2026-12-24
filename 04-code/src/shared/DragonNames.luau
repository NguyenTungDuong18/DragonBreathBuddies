--!strict
-- DragonNames: danh sách tên để chọn cho rồng. Không cho gõ tự do để không ai đặt được tên xấu.
export type Name = { key: string, vi: string, en: string }

local DragonNames = {}

DragonNames.list = {
	{ key = "Bong", vi = "Bông", en = "Cotton" },
	{ key = "Tom", vi = "Tôm", en = "Shrimpy" },
	{ key = "Mit", vi = "Mít", en = "Jackfruit" },
	{ key = "Bap", vi = "Bắp", en = "Corny" },
	{ key = "Khoai", vi = "Khoai", en = "Spud" },
	{ key = "Gung", vi = "Gừng", en = "Ginger" },
	{ key = "Dua", vi = "Dừa", en = "Coco" },
	{ key = "Me", vi = "Me", en = "Tamarind" },
	{ key = "Mochi", vi = "Mochi", en = "Mochi" },
	{ key = "Banh", vi = "Bánh Bao", en = "Dumpling" },
	{ key = "Dau", vi = "Đậu", en = "Bean" },
	{ key = "Sen", vi = "Sen", en = "Lotus" },
	{ key = "Dao", vi = "Đào", en = "Peach" },
	{ key = "Mai", vi = "Mai", en = "Blossom" },
	{ key = "Truc", vi = "Trúc", en = "Bamboo" },
	{ key = "La", vi = "Lá", en = "Leafy" },
	{ key = "Suong", vi = "Sương", en = "Misty" },
	{ key = "May", vi = "Mây", en = "Cloudy" },
	{ key = "Nang", vi = "Nắng", en = "Sunny" },
	{ key = "Sao", vi = "Sao", en = "Star" },
	{ key = "Trang", vi = "Trăng", en = "Luna" },
	{ key = "Song", vi = "Sóng", en = "Wavy" },
	{ key = "Ngoc", vi = "Ngọc", en = "Pearl" },
	{ key = "Dieu", vi = "Diều", en = "Kite" },
	{ key = "Trong", vi = "Trống", en = "Drummer" },
	{ key = "Sao2", vi = "Sáo", en = "Piper" },
	{ key = "Vang", vi = "Vàng", en = "Goldie" },
	{ key = "Bac", vi = "Bạc", en = "Silver" },
	{ key = "Dong", vi = "Đồng", en = "Bronze" },
	{ key = "Da", vi = "Đá", en = "Rocky" },
	{ key = "Gio", vi = "Gió", en = "Breezy" },
	{ key = "Lua", vi = "Lửa", en = "Blaze" },
	{ key = "Tuyet", vi = "Tuyết", en = "Snowy" },
	{ key = "Chop", vi = "Chớp", en = "Flash" },
	{ key = "Sam", vi = "Sấm", en = "Thunder" },
	{ key = "Dung", vi = "Dũng", en = "Brave" },
	{ key = "An", vi = "An", en = "Peace" },
	{ key = "Vui", vi = "Vui", en = "Joy" },
	{ key = "Nhanh", vi = "Nhanh Nhẹn", en = "Swift" },
	{ key = "Vuong", vi = "Vương", en = "Regal" },
} :: { Name }

local byKey: { [string]: Name } = {}
for _, name in DragonNames.list do
	byKey[name.key] = name
end

function DragonNames.get(key: string?): Name?
	return if key then byKey[key] else nil
end

return DragonNames
