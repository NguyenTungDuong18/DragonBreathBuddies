--!strict
-- Boss: số của Mộc Tinh và lịch boss. Máu nằm ở Mobs.MocTinh. Sát thương lên người chơi tính theo PHẦN TRĂM máu tối đa
-- (người cấp trần, cộng đều), nên đổi số máu rồng không làm lệch độ khó. Mọi đòn đều báo trước; đòn lớn nhất là 45%, nên không có đòn nào hạ người đầy máu.
return {
	schedule = {
		interval = 900, -- 15 phút một boss
		warn = 120, -- báo trước 2 phút
		emptyReset = 30, -- không ai trong sân 30 giây thì hồi đầy
		downReviveInArena = 15, -- ngất trong sân tỉnh lại sau 15 giây nếu còn đồng đội
		lowHpAnnounce = 0.3,
		tick = 0.1, -- nhịp AI của boss
	},
	rewards = {
		shardPerWin = 1, -- 1 Mảnh mỗi lần thắng, đủ 60 đổi món tự chọn
		shardsToExchange = 60,
		forgetDewChance = 0.08, -- Sương Quên
		sealChance = { 0.25, 0.05, 0.01 }, -- Đồng, Bạc, Vàng (chia riêng nhau, tổng 31%)
		blessSeconds = 600, -- vùng sáng 10 phút
		blessBonus = 0.25,
		sap = 1, -- Nhựa Thiêng chắc chắn mỗi lần đủ ngưỡng
		title = "MocTinh", -- danh hiệu lần đầu
		blessAreas = { "BiaRung", "SuoiDomDom", "RungSau" }, -- vùng sáng sau khi hạ Mộc Tinh
	},
	arena = { levelCap = 20, minLevelSealDrop = 15, playerRadius = 1.5 }, -- ép cấp trong sân; từ cấp 15 mới rớt Ấn
	MocTinh = {
		phases = { 0.75, 0.5, 0.25 }, -- mốc máu vào pha Rừng Nổi Giận
		appear = 4, -- trồi từ đất, chưa nhận sát thương
		walk = 5, -- đi chậm về phía người gần nhất khi chưa có đòn
		glide = 45, -- lao tới mục tiêu trong lúc gồng Quật Cành
		-- Quật Cành: quét nửa vòng trước mặt. windup, khe vòng gai và tốc độ vòng chọn để đi bộ (16 stud/giây) né kịp, canh ở tests/balance.luau
		swing = { windup = 1.5, cooldown = 8, reach = 17, range = 24, angle = 180, damagePct = 0.21, fastFactor = 0.85, recover = 0.5 },
		-- Rễ Trói: rễ dưới đất khóa vị trí rồi trồi lên, trượt thì đuổi một lần nữa. damagePct là cú trồi lên; cộng Quật Cành đi kèm là khoảng một phần ba máu
		roots = {
			count = 5, countRage = 8, -- 8 đường khi dưới 50% máu
			 spread = 7.5, windup = 1.2, chaseWindup = 0.9, cooldown = 16,
			bindSeconds = 2, damagePct = 0.12, hp = 150, radius = 3, grace = 1.5, comboAt = 0.4,
		},
		-- Rừng Nổi Giận: miễn nhiễm, 4 gốc tre ma, vòng gai lan ra chừa khe.
		-- stumpHp: một người cấp 20 (khoảng 68 sát thương mỗi giây) phá đủ 4 gốc trong khoảng 20 giây kể cả chạy giữa các gốc, nhóm 5 người khoảng 6 giây.
		rage = {
			stumps = 4, -- chỗ mọc ở BambooLayout.Stumps
			stumpHp = 220, roar = 1.0, firstRing = 1.5,
			stunSeconds = 6, stunBonus = 0.5, -- phá đủ 4 gốc thì choáng, nhận thêm 50%
			healPct = 1, -- và nhựa cây chữa lành người còn đứng: đánh một mình chia thành 4 chặng
			timeout = 25, timeoutHeal = 0.10,
			ring = { interval = 2.5, speed = 16, width = 3, damagePct = 0.45, gaps = 4, gapWidth = 46 },
		},
	},
}
