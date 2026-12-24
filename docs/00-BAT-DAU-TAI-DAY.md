# BẮT ĐẦU TẠI ĐÂY: Dragon Breath Buddies

Tài liệu này để một cửa sổ Claude mới đọc 5 phút là làm tiếp được ngay.

## Dương làm gì khi mở cửa sổ mới

1. Mở app Claude trên máy tính, bấm dấu **+** → **Add folder** → chọn `C:\Users\Admin\source\DragonBreathBuddies`.
2. Mở sẵn Roblox Studio nếu muốn Claude tự chạy thử.
3. Dán câu này:

> Đọc file 06-tai-lieu/00-BAT-DAU-TAI-DAY.md trong thư mục DragonBreathBuddies rồi làm tiếp dự án. Việc tôi muốn hôm nay là: ...

## Dự án là gì

Game Roblox: ấp trứng, nuôi rồng Việt, cưỡi rồng bay trên vịnh đảo đá, và **Hợp Hơi**: hai con rồng khác hệ cùng thổi vào một viên ngọc thì ra chiêu lớn. Không có thanh máu người chơi, không ai chết.

Dương (Nguyễn Tùng Dương, sinh viên FPT, backend ASP.NET Core) **chỉ duyệt và góp ý**. Claude làm toàn bộ: model, hiệu ứng, code, âm thanh, tài liệu. Ngân sách 0 đồng. Trả lời bằng tiếng Việt, ngắn, có hình để duyệt.

## Đọc theo thứ tự

| File | Trả lời câu hỏi |
| --- | --- |
| `01-TIEN-DO.md` | Đang ở mốc nào, cái gì xong, cái gì đang dở, việc kế tiếp |
| `02-CATALOG-THIET-KE.md` | Luật chơi, con số, nội dung cả game |
| `03-QUY-UOC.md` | Phong cách hình, cách đặt tên, luật code, cách làm việc |
| `04-BAN-DO-CODE.md` | Mỗi file nằm đâu, dữ liệu chạy thế nào, muốn sửa X thì mở file nào |
| `05-BAI-HOC-KY-THUAT.md` | Lỗi đã gặp trong Roblox và cách tránh. Đọc trước khi viết code |
| `AUDIO-HUONG-DAN.md` | Cách tải nhạc, tiếng động lên Roblox và dán mã |

Nếu hai file nói khác nhau, tin theo thứ tự: `01` > `03` > `02`. Catalog là bản thiết kế gốc ngày 23/12/2026, các quyết định mới hơn ghi ở `01`.

## Claude khôi phục môi trường làm việc

Nguồn đầy đủ nằm trong `04-code/nguon-day-du.zip` (mã Luau, script Blender, script hiệu ứng, bài kiểm tra, tài liệu).

```bash
# 1. device_stage_files: C:\Users\Admin\source\DragonBreathBuddies\04-code\nguon-day-du.zip
# 2. trong workspace của Claude:
mkdir -p /home/claude/dbb && cd /home/claude/dbb && unzip -q <đường dẫn đã stage>
./khoi-phuc.sh          # tải rojo, lune, luau-lsp, cài bpy, rồi chạy kiểm tra
```

Kiểm tra: `./check.sh` (kiểu + dựng `build.rbxlx`), `tools/lune run tests/run.luau`, `tools/lune run tests/sim.luau`, thêm `fakes`, `real` hoặc `soak` (chơi dài, bắt lỗi lag tăng dần). Các bài khác trong `tests/`: `adult, species, ride, vfx3, world, audio, economy, profile`.

**Luật bắt buộc:** mỗi lỗi sửa xong phải thành một bài kiểm tra tự động (xem `03-QUY-UOC.md`).

Giao cho Dương: chép `build.rbxlx` vào `01-game/MocN-DragonBreathBuddies.rbxlx`, ảnh vào `05-hinh-duyet`, cập nhật `01-TIEN-DO.md`, nén lại `nguon-day-du.zip`.

## Ranh giới

- Chỉ ghi trong thư mục `DragonBreathBuddies`. Không đụng dự án khác trong `source`.
- Không tự phát hành game, không tự nhập mật khẩu, không mua gì. Các việc đó Dương tự làm.
- Không tự xóa file của Dương; file thừa chuyển vào `_to_delete`.

Bản catalog trên web: https://claude.ai/artifact/9LN9UkUUeWFhrveFyMzEGx
