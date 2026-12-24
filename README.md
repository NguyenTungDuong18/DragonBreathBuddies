# Dragon Breath Buddies

Game Roblox nhập vai hành động nuôi rồng Việt, nhiều người, thế giới bán mở.

**Cửa sổ Claude mới: đọc `06-tai-lieu/00-BAT-DAU-TAI-DAY.md` trước.** Cơ chế game: `06-tai-lieu/06-CO-CHE-GAME-V2.md`.

## Chơi thử (Mốc 5)
Mở `01-game/Moc5-DragonBreathBuddies.rbxlx` bằng Roblox Studio, bấm F5. Bấm vào cửa sổ game để có tiếng.

| Phím | Việc |
| --- | --- |
| Giữ E hoặc chuột trái | Phun hơi |
| F | Lên, xuống rồng |
| Space / C / WASD | Bay lên, hạ xuống, bay theo hướng nhìn |
| N / B | Về tổ, mở Sổ Tay Rồng |
| G | *(thử)* Rồng lớn thêm một bậc |
| H | *(thử)* Thêm 5.000 Vảy Vàng |
| J / K | *(thử)* Trứng Huyền thoại, Thần thoại |
| T / Y / U | *(thử)* Lốc Lửa, gọi Bé Khói, vào Động Ngọc |

Phím thử chỉ chạy trong Studio. Bản này vẫn theo cơ chế cũ; máu, mana, chiêu, quái bắt đầu ở Mốc 6.

## Thư mục
- `01-game`: file mở bằng Roblox Studio, mỗi mốc một file
- `02-model-rong`, `03-vfx`: bản xuất cũ để xem. Bản gốc nằm ở `04-code/art`
- `04-code`: mã Luau (`src`), script dựng hình và âm thanh (`art`), bài kiểm tra (`tests`)
- `05-hinh-duyet`: ảnh, video để duyệt. Mới nhất ở `moc5`
- `06-tai-lieu`: tài liệu
- `07-am-thanh`: nhạc, tiếng động. Bản đang dùng ở `nang-cap`

## Đọc mã theo thứ tự (so với ASP.NET Core)
`src/server/RemoteHandlers.luau` ~ Controller · `src/server/Services/` ~ Service · `src/server/Rules/` ~ luật thuần, có kiểm tra · `src/shared/Config.luau` ~ appsettings.json

## Trước khi phát hành
Bật "Allow Mesh / Image APIs" trong Experience Settings > Security, vì mesh được dựng bằng mã.
