--!strict
-- AudioIds: nơi DUY NHẤT cần dán mã âm thanh sau khi tải file lên Roblox.
--
-- Cách nhanh (chỉ 5 mã): tải 4 file nhạc và 1 file gói "goi-tieng-dong.ogg", rồi dán vào Pack và 4 dòng Music.
--   Ví dụ: MusicBay = "rbxassetid://1234567890",   (dán mỗi con số "1234567890" cũng được)
-- Cách kỹ: tải từng file tiếng động trong art/audio/out/ và dán vào đúng tên. Mã riêng được ưu tiên hơn Pack.
-- Để trống "" thì game tự dùng tiếng có sẵn của Roblox (Fallback.luau), không báo lỗi.
-- Tải Pack bản mới thì phải thay cả AudioPack.luau đi cùng, vì vị trí từng tiếng nằm trong đó.
local AudioIds: { [string]: string } = {
	-- Gói gộp mọi tiếng động và khúc hiệu
	Pack = "", -- goi-tieng-dong.ogg

	-- Nhạc nền (lặp liền mạch)
	MusicBay = "", -- nhac-vinh-rong-ha.ogg
	MusicFlight = "", -- nhac-cuoi-may.ogg (phải tải cùng MusicBay để chuyển qua lại khớp nhịp)
	MusicPlaza = "", -- nhac-quang-truong.ogg
	MusicCave = "", -- nhac-dong-ngoc.ogg

	-- Từ đây trở xuống: chỉ điền khi muốn thay riêng một tiếng, ví dụ: AdultRoar1 = "rbxassetid://...",
}

return AudioIds
