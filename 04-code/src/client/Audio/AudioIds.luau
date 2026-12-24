--!strict
-- AudioIds: nơi DUY NHẤT cần dán mã âm thanh sau khi tải file lên Roblox (do art/audio/dong_goi.py sinh khung, dán xong thì giữ nguyên).
-- Dán mỗi con số hoặc cả chuỗi rbxassetid://... đều được. Để trống "" thì game tự dùng tiếng có sẵn của Roblox (Fallback.luau), không báo lỗi.
-- Mã riêng của một tiếng lẻ (ví dụ AdultRoar1 = "...") luôn được ưu tiên hơn gói. Đổi file gói thì phải đổi cả AudioPack.luau đi cùng.
local AudioIds: { [string]: string } = {
	SfxPack = "81026044317277", -- goi-tieng-dong.ogg
	LoopPack = "98135012337264", -- goi-vong-lap.ogg
	MusicBayNen = "138327910618164", -- nhac-bay-nen.ogg
	MusicBayGiaiDieu = "109855534886167", -- nhac-bay-giai-dieu.ogg
	MusicBayTrong = "91047526503020", -- nhac-bay-trong.ogg
	MusicFlightNen = "90363914717390", -- nhac-cuoi-may-nen.ogg
	MusicFlightGiaiDieu = "119046880875146", -- nhac-cuoi-may-giai-dieu.ogg
	MusicFlightTrong = "102872204641672", -- nhac-cuoi-may-trong.ogg
	MusicPlazaNen = "134475039856483", -- nhac-quang-truong-nen.ogg
	MusicPlazaGiaiDieu = "131829404888274", -- nhac-quang-truong-giai-dieu.ogg
	MusicPlazaTrong = "93105367753029", -- nhac-quang-truong-trong.ogg
	MusicCave = "100106159153406", -- nhac-dong-ngoc.ogg
	MusicHatch = "137689840425878", -- nhac-trung-no.ogg
	MusicNight = "98331845010315", -- nhac-dem-em.ogg
	-- Mốc 6+7 (file ở 07-am-thanh/nang-cap, đã tải 25/12/2026)
	FightPack = "71454096902715", -- goi-chien-dau.ogg (đi cặp với AudioPackFight.luau)
	Fast1Pack = "79442225424739", -- goi-nhanh-1.ogg (đi cặp với AudioPackFast.luau; trống thì dùng FightPack, trễ hơn khoảng 0,1 giây)
	Fast2Pack = "108722421104140", -- goi-nhanh-2.ogg
	Fast3Pack = "140702000496509", -- goi-nhanh-3.ogg
	Fast4Pack = "120350410871861", -- goi-nhanh-4.ogg
	Fast5Pack = "114786002858837", -- goi-nhanh-5.ogg
	Fast6Pack = "136783639952632", -- goi-nhanh-6.ogg (hạ quái, quái kêu đau)
	MusicBambooNen = "98589708282516", -- nhac-rung-tre-nen.ogg
	MusicBambooGiaiDieu = "118240530514708", -- nhac-rung-tre-giai-dieu.ogg
	MusicBambooTrong = "75359874373986", -- nhac-rung-tre-trong.ogg
	MusicBoss1 = "133140244381247", -- nhac-moc-tinh-1.ogg
	MusicBoss2 = "94013083195677", -- nhac-moc-tinh-2.ogg
}

return AudioIds
