--!strict
-- ImageIds: mã ảnh nền trong tự vẽ, đã tải lên Roblox. Để "" thì nơi dùng tự lấy bản dự phòng.
-- Ảnh gốc: art/vfx/tex/<tên>.png, vẽ bằng art/vfx/ve_hat.py. Số trong ngoặc = lưới khung (Flipbook).
return {
	VfxSmoke = "", -- smoke (4x4): cụm khói cuộn rồi thủng dần
	VfxFire = "", -- fire (4x4): cụm lửa cuộn rồi nguội
	VfxFlame = "", -- flame (4x4, lặp): lưỡi lửa bốc lên
	VfxMist = "", -- mist (2x2): mảng sương
	VfxGust = "", -- gust (2x2): vệt gió cong
	VfxArc = "", -- arc (4x4): tia điện ngắn
	VfxShard = "", -- shard (4x4): mảnh băng vỡ
	VfxLeaf = "", -- leaf (4x4): lá tre
	VfxFlash = "", -- flash (2x2): lóe va chạm
	VfxBolt = "", -- bolt: dải sét lặp ngang, cho Beam
	VfxStream = "", -- stream: dải khí chảy lặp ngang, cho Beam
	VfxRing = "", -- ring: vòng xung kích
	VfxSwirl = "", -- swirl: bụi xoáy nhìn từ trên
	VfxDrum = "", -- drum: mặt trống đồng bằng ánh sáng
	VfxScorch = "", -- scorch: vết cháy nứt đỏ
	VfxFrost = "", -- frost: mặt băng nứt
	-- Rừng tre: art/bamboo/tex/<tên>.png, vẽ bằng art/bamboo/paint_tex.py
	BambooLeaf = "", -- atlas 4 ô: cành lá, chùm lá rủ, dương xỉ, lá khô (dự phòng: MeshData/TexLeaf)
	BambooBark = "", -- vỏ tre, lặp khít (dự phòng: MeshData/TexBark)
	BambooBarkN = "", -- pháp tuyến của vỏ tre
	LightShaft = "", -- vệt nắng, cho Beam (dự phòng: ảnh khói có sẵn)
	LeafFall = "", -- 2x2 khung lá rơi, cho ParticleEmitter (thiếu thì không có lá rơi)
	-- Quái: art/tai-len/<tên>.png, xuất bằng art/mobs/build_mobs.py. MobNho: Măng Tinh, Cú Mộc, Tre Gãy chung một tờ.
	-- Điền đủ cả tám mã thì xóa bản nhúng: rm src/shared/MeshData/TexMob*.luau
	MobNho = "",
	MobNhoN = "", -- pháp tuyến
	MobNhoR = "", -- nhám
	MobNhoE = "", -- phát sáng
	MobTreTramDot = "",
	MobTreTramDotN = "", -- pháp tuyến
	MobTreTramDotR = "", -- nhám
	MobTreTramDotE = "", -- phát sáng
} :: { [string]: string }
