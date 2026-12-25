# Dragon Breath Buddies

Game Roblox nhập vai hành động nuôi rồng Việt, nhiều người, thế giới bán mở.

**Cửa sổ Claude mới: đọc `06-tai-lieu/00-BAT-DAU-TAI-DAY.md` trước.** Cơ chế game: `06-tai-lieu/06-CO-CHE-GAME-V2.md`.

## Chơi thử (Mốc 7)
Mở `01-game/Moc7-DragonBreathBuddies.rbxlx` bằng Roblox Studio, bấm F5. Bấm vào cửa sổ game để có tiếng.

| Phím | Việc |
| --- | --- |
| Giữ chuột trái hoặc E | Phun hơi |
| R hoặc 1 | Chiêu 1 |
| V hoặc 2 | Chiêu 2 (rồng Thiếu niên trở lên) |
| X hoặc 4 | Hợp Hơi với rồng phụ |
| Q hoặc Shift trái | Lướt né |
| F | Lên, xuống rồng (rồng Thiếu niên trở lên) |
| WASD, Space, C | Bay theo hướng nhìn, bay lên, hạ xuống |
| M / N / B | Bản đồ, về tổ, Sổ Tay Rồng |

Tay cầm: R2 phun, X và Y là hai chiêu, R1 Hợp Hơi, B hoặc L1 lướt, L3 lên xuống rồng. Đổi phím trong Cài đặt.

Phím thử, chỉ chạy trong Studio:

| Phím | Việc |
| --- | --- |
| G | Rồng lên 5 cấp |
| L | Tiến hóa rồng chính (đủ cấp là được, khỏi cần nguyên liệu) |
| H | Thêm 5.000 Vảy Vàng |
| J / K | Trứng Huyền thoại, Thần thoại |
| U | Tới Bìa Rừng |
| P | Gọi bốn loại quái quanh mình |
| T / Y | Bất tử 10 phút, đầy mana |

Gọi boss, thêm nguyên liệu, tới từng khu: nút bình thí nghiệm ở góc phải trên (bảng admin).

## Thư mục
- `01-game`: file mở bằng Roblox Studio, mỗi mốc một file
- `04-code`: mã Luau (`src`), script dựng hình và âm thanh (`art`), bài kiểm tra (`tests`), công cụ Python (`tools-py`)
- `05-hinh-duyet`: ảnh, video để duyệt, chia theo mốc. Mới nhất ở `moc7`
- `06-tai-lieu`: tài liệu
- `07-am-thanh/nang-cap`: nhạc, tiếng động đang dùng

## Đọc mã theo thứ tự (so với ASP.NET Core)
`src/server/RemoteHandlers.luau`, `StoryHandlers.luau` ~ Controller · `src/server/Services/`, `src/server/Story/` ~ Service · `src/server/Rules/` ~ luật thuần, có kiểm tra · `src/shared/Config.luau`, `src/shared/Balance/` ~ appsettings.json

## Trước khi phát hành
Bật "Allow Mesh / Image APIs" trong Experience Settings > Security, vì mesh được dựng bằng mã.
