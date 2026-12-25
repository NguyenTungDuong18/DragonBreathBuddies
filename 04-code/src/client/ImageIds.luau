--!strict
-- ImageIds: mã ảnh nền trong tự vẽ, đã tải lên Roblox. Để "" thì nơi dùng tự lấy bản dự phòng.
-- Ảnh gốc: art/vfx/tex/<tên>.png, vẽ bằng art/vfx/ve_hat.py. Số trong ngoặc = lưới khung (Flipbook).
return {
	VfxSmoke = "rbxassetid://88797365384503", -- smoke (4x4): cụm khói cuộn rồi thủng dần
	VfxFire = "rbxassetid://102088331558662", -- fire (4x4): cụm lửa cuộn rồi nguội
	VfxFlame = "rbxassetid://123554372820837", -- flame (4x4, lặp): lưỡi lửa bốc lên
	VfxMist = "rbxassetid://89090184299477", -- mist (2x2): mảng sương
	VfxGust = "rbxassetid://140496809783216", -- gust (2x2): vệt gió cong
	VfxArc = "rbxassetid://89164955207821", -- arc (4x4): tia điện ngắn
	VfxShard = "rbxassetid://134612179072768", -- shard (4x4): mảnh băng vỡ
	VfxLeaf = "rbxassetid://134410401339985", -- leaf (4x4): lá tre
	VfxFlash = "rbxassetid://137463901860969", -- flash (2x2): lóe va chạm
	VfxBolt = "rbxassetid://83158273917237", -- bolt: dải sét lặp ngang, cho Beam
	VfxStream = "rbxassetid://89883315880955", -- stream: dải khí chảy lặp ngang, cho Beam
	VfxRing = "rbxassetid://111412810320079", -- ring: vòng xung kích
	VfxSwirl = "rbxassetid://96101636003500", -- swirl: bụi xoáy nhìn từ trên
	VfxDrum = "rbxassetid://88339252374491", -- drum: mặt trống đồng bằng ánh sáng
	VfxScorch = "rbxassetid://123446410780502", -- scorch: vết cháy nứt đỏ
	VfxFrost = "rbxassetid://140212252836600", -- frost: mặt băng nứt
	VfxRubble = "rbxassetid://98627468572156", -- rubble (4x4): cục đất đá văng
	-- Rừng tre: art/bamboo/tex/<tên>.png, vẽ bằng art/bamboo/paint_tex.py
	BambooLeaf = "", -- atlas 4 ô: cành lá, chùm lá rủ, dương xỉ, lá khô (dự phòng: MeshData/TexLeaf)
	BambooBark = "", -- vỏ tre, lặp khít (dự phòng: MeshData/TexBark)
	BambooBarkN = "", -- pháp tuyến của vỏ tre
	LightShaft = "", -- vệt nắng, cho Beam (dự phòng: ảnh khói có sẵn)
	LeafFall = "", -- 2x2 khung lá rơi, cho ParticleEmitter (thiếu thì không có lá rơi)
} :: { [string]: string }
