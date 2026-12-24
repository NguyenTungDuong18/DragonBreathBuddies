--!strict
-- Items: nguyên liệu và Ấn. Chữ hiển thị nằm ở Strings; ở đây chỉ có id và số.
export type Seal = { boss: string, stat: string, pct: { number } } -- pct: Đồng, Bạc, Vàng

return {
	materials = { "NhuaThieng", "SuongQuen", "LaTre" }, -- nhựa Mộc Tinh, tẩy điểm, nguyên liệu vùng rừng tre
	seals = {
		RenThieng = { boss = "MocTinh", stat = "hp", pct = { 0.04, 0.08, 0.12 } },
		SongNgam = { boss = "NguTinh", stat = "mana", pct = { 0.04, 0.08, 0.12 } },
		TrauDa = { boss = "TrauDa", stat = "hp", pct = { 0.04, 0.08, 0.12 } },
		KhienDong = { boss = "ChanTinh", stat = "atk", pct = { 0.03, 0.06, 0.09 } },
		LuaHo = { boss = "HoTinh", stat = "skill", pct = { 0.03, 0.06, 0.09 } },
		LongTroi = { boss = "DaiBang", stat = "both", pct = { 0.02, 0.04, 0.06 } }, -- both: atk và skill
	} :: { [string]: Seal },
	sealTiers = 3,
	mergeCount = 3, -- ghép 3 Ấn cùng loại cùng bậc lên bậc trên
	mergeGold = { 50, 300 }, -- Vảy Vàng khi ghép lên bậc 2, bậc 3
	itemMax = 9999, -- mỗi loại nguyên liệu
	-- Rớt ở quái: mỗi mục { id, chance }. Vàng và XP nằm ở Mobs.
	mobDrops = {
		MangTinh = { { id = "LaTre", chance = 0.15 } },
		CuMoc = { { id = "LaTre", chance = 0.15 } },
		TreGay = { { id = "LaTre", chance = 0.2 } },
		TreTramDot = { { id = "NhuaThieng", chance = 0.5 }, { id = "LaTre", chance = 1 } },
	} :: { [string]: { { id: string, chance: number } } },
}
