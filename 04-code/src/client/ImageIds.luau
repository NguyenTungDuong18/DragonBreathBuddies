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
	BambooAtlas = "rbxassetid://111127344440791", -- vỏ tre, đá, rêu, bẹ khô, lá: một ảnh cho cả cụm (dự phòng: MeshData/TexBamboo)
	BambooAtlasN = "rbxassetid://89970566083375", -- pháp tuyến của BambooAtlas (dự phòng: MeshData/TexBambooN)
	LightShaft = "rbxassetid://88846650636559", -- vệt nắng, cho Beam (dự phòng: ảnh khói có sẵn)
	LeafFall = "rbxassetid://73744966923678", -- 2x2 khung lá rơi, cho ParticleEmitter (thiếu thì không có lá rơi)
	-- Cảnh ngoài rừng: art/world/tex/<tên>.png, vẽ bằng art/world/paint_scene.py
	TreeLeaf = "", -- atlas 4 ô: chùm lá rộng, kim thông, tàu cọ (và vỏ cây), khóm cỏ (dự phòng: MeshData/TexTree)
	SceneTrimN = "", -- pháp tuyến 4 dải ngói, gạch, gỗ, đá; không có ảnh màu vì ColorMap xoá màu đỉnh của mesh
	-- Mặt trống đồng: vẽ bằng art/world/paint_drum.py (thiếu thì mesh dùng màu đỉnh)
	DrumFace = "",
	DrumFaceN = "",
} :: { [string]: string }
