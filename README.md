# Dragon Breath Buddies

## Chơi thử (Mốc 3 + 4)
1. Mở `01-game/Moc4-DragonBreathBuddies.rbxlx` bằng Roblox Studio, bấm nút Play.
2. Chọn quả trứng đầu tiên: Lửa, Băng, Sét, Gió.
3. Giữ **E** hoặc chuột trái để thổi. Cấp 10 rồng thành Thiếu niên, cấp 25 thành Trưởng thành.
4. **F** leo lên hoặc rời rồng. **Space** cất cánh và bay lên, **C** hạ xuống, WASD bay theo hướng camera.
5. **N** về tổ, **B** mở Sổ Tay Rồng.

Phím thử, chỉ có trong Studio:

| Phím | Việc |
| --- | --- |
| G | rồng lớn thêm một bậc |
| H | thêm 5000 Vảy Vàng |
| J / K | trứng Huyền thoại / Thần thoại |
| T | bắn Lốc Lửa |
| Y | gọi Bé Khói |
| U | mở khóa và vào Động Ngọc |

`Moc1-` và `Moc2-` là bản các mốc trước, giữ lại để so sánh.

## Thư mục
- `01-game`: file mở bằng Roblox Studio
- `02-model-rong`: file Blender, FBX và script dựng rồng (`be`: rồng bé, `thieu-nien`: Thiếu niên, `truong-thanh`: Trưởng thành, `loai`: 20 loài và trứng, `the-gioi`: đảo, tổ, động)
- `03-vfx`: file Blender và script dựng hiệu ứng
- `04-code`: mã Luau (server, client, shared), bài kiểm tra, cấu hình Rojo
- `05-hinh-duyet`: ảnh để duyệt
- `06-tai-lieu`: tài liệu, bắt đầu từ `00-BAT-DAU-TAI-DAY.md`
- `07-am-thanh`: nhạc và tiếng động. Nghe thử: `nghe-thu-nhac.mp3`, `nghe-thu-tieng-dong.mp3`

## Code đọc theo thứ tự nào (so với ASP.NET Core)
- `src/server/RemoteHandlers.luau` ~ Controller
- `src/server/Services/` ~ Service
- `src/server/Rules/` ~ luật thuần, có bài kiểm tra trong `tests/`
- `src/shared/Config.luau` ~ appsettings.json, mọi con số cân bằng nằm ở đây

## Trước khi phát hành
Bật "Allow Mesh / Image APIs" trong Experience Settings > Security, vì mesh được dựng bằng code.
