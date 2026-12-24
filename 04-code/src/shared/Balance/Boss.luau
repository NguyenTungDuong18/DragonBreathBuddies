--!strict
-- Boss: số của Mộc Tinh và lịch boss. Máu nằm ở Mobs.MocTinh. Sát thương lên người chơi tính theo PHẦN TRĂM máu tối đa
-- (người cấp trần, cộng đều), nên đổi số máu rồng không làm lệch độ khó.
return {
	schedule = {
		interval = 900, -- 15 phút một boss
		warn = 120, -- báo trước 2 phút
		emptyReset = 30, -- không ai trong sân 30 giây thì hồi đầy
		downReviveInArena = 15, -- ngất trong sân tỉnh lại sau 15 giây
		lowHpAnnounce = 0.3,
	},
	rewards = {
		shardPerWin = 1, -- 1 Mảnh mỗi lần thắng, đủ 60 đổi món tự chọn
		shardsToExchange = 60,
		forgetDewChance = 0.08, -- Sương Quên
		sealChance = { 0.25, 0.05, 0.01 }, -- Đồng, Bạc, Vàng
		blessSeconds = 600, -- vùng sáng 10 phút
		blessBonus = 0.25,
		momDragonBonus = 0.10,
	},
	arena = { levelCap = 20, minLevelSealDrop = 15 }, -- ép cấp trong sân; từ cấp 15 mới rớt Ấn
	MocTinh = {
		phases = { 0.75, 0.5, 0.25 }, -- mốc máu vào pha Rừng Nổi Giận
		-- Quật Cành: quét nửa vòng trước mặt
		swing = { windup = 0.9, cooldown = 4.5, range = 22, angle = 180, damagePct = 0.18, fastFactor = 0.8 },
		-- Rễ Trói: rễ chạy dưới đất đuổi theo, trồi lên trói
		roots = { count = 5, countRage = 8, rageBelow = 0.5, speed = 14, windup = 1.2, cooldown = 12, bindSeconds = 2, damagePct = 0.30, hp = 150, radius = 3 },
		-- Rừng Nổi Giận: miễn nhiễm, 4 gốc tre ma, vòng gai lan ra chừa khe
		rage = {
			stumps = 4, stumpHp = 900, stumpRadius = 30, -- gốc mọc quanh sân
			stunSeconds = 6, stunBonus = 0.5, -- phá đủ 4 gốc thì choáng, nhận thêm 50%
			timeout = 25, timeoutHeal = 0.10,
			ring = { interval = 3.5, speed = 20, width = 3, damagePct = 0.45, gaps = 2, gapWidth = 45, windup = 1.0 },
		},
	},
}
