# BẮT ĐẦU TẠI ĐÂY: Dragon Breath Buddies

Để một cửa sổ Claude mới đọc xong là làm tiếp được ngay. Cập nhật 25/12/2026.

## Dương làm gì khi mở cửa sổ mới

Mở Claude Code trong `C:\Users\Admin\source\DragonBreathBuddies`, rồi dán:

> Đọc 06-tai-lieu/00-BAT-DAU-TAI-DAY.md rồi làm tiếp dự án theo 01-TIEN-DO.md. Việc hôm nay: ...

## Dự án là gì

Game Roblox nhập vai hành động nuôi rồng Việt, nhiều người, thế giới bán mở. Dương (backend ASP.NET Core) **duyệt và góp ý**; Claude làm toàn bộ. Ngân sách 0 đồng. Trả lời tiếng Việt, ngắn, kết quả trước, có hình để duyệt.

## Đọc file nào, khi nào

Đừng đọc hết một lượt, tốn token. Đọc `01` trước, rồi chỉ mở phần cần cho việc hôm nay.

| File | Khi nào đọc |
| --- | --- |
| `01-TIEN-DO.md` | Luôn đọc đầu tiên |
| `06-CO-CHE-GAME-V2.md` | Trước khi làm tính năng. Mở đúng mục cần (dò tiêu đề `## `) |
| `03-QUY-UOC.md` | Trước khi viết mã hoặc dựng hình |
| `04-BAN-DO-CODE.md` | Khi cần biết sửa X thì mở file nào |
| `05-BAI-HOC-KY-THUAT.md` | Trước khi đụng mesh, hiệu ứng, camera, âm thanh |
| `07-LAM-NHIEU-DOI.md` | Khi giao việc cho nhiều đội chạy song song |
| `AUDIO-HUONG-DAN.md` | Khi đổi nhạc, tiếng động |
| `02-CATALOG-THIET-KE.md` | Bản gốc 23/12, **phần lớn đã bị `06` thay**. Chỉ còn dùng phần phong cách, tên 20 loài, luật Roblox |

Hai file nói khác nhau thì tin: `01` > `06` > `03` > `02`.

## Môi trường trên máy này (Windows 11)

- Kho mã: GitHub riêng tư `NguyenTungDuong18/DragonBreathBuddies`, gốc kho là cả thư mục này. `gh` đã đăng nhập.
- Công cụ nằm sẵn trong `04-code/tools/` (không đưa lên git): `rojo.exe`, `lune.exe` 0.11.2, `luau-lsp.exe` 1.71.0. **Phải dùng đúng các bản này**; lune cài sẵn trên máy là 0.11.1, chạy `sim` sẽ hỏng.
- Blender: `C:\Program Files\Blender Foundation\Blender 5.3\blender.exe -b --python file.py -- tham-số`.
- Studio: mở file `.rbxlx`, điều khiển qua công cụ Roblox Studio (MCP). Cửa sổ phải ở trên cùng thì khung 3D mới hiện và game mới có tiếng.

Chạy trong `04-code`:

```bash
tools/rojo.exe build default.project.json -o build.rbxlx      # dựng file game
tools/lune.exe run tests/run.luau                             # một bài kiểm tra
tools/rojo.exe sourcemap default.project.json -o sourcemap.json --include-non-scripts
tools/luau-lsp.exe analyze --defs=tools/globalTypes.d.luau --sourcemap=sourcemap.json --ignore="**/MeshData/**" src
```

Bài ngắn: `run adult species ride vfx3 world congtrinh kit audio economy profile`. Bài dài, chạy nền: `sim fakes`, `sim real` (mỗi bài khoảng 6-8 phút), `sim soak` (khoảng 5 phút). `kit`, `adult`, `economy` không in dòng tổng, xem mã thoát 0.

Thiếu công cụ thì tải lại từ GitHub của rojo, lune-org/lune (v0.11.2), JohnnyMorganz/luau-lsp (1.71.0).

## Giao một bản cho Dương

1. Mọi bài kiểm tra đạt, tự chơi thử trong Studio, xem Output không có lỗi.
2. Dựng ra `01-game/MocN-DragonBreathBuddies.rbxlx` (không ghi đè bản mốc trước).
3. Ảnh duyệt vào `05-hinh-duyet/mocN/`.
4. Cập nhật `01-TIEN-DO.md`, thêm dòng vào `05-BAI-HOC-KY-THUAT.md`.
5. Commit và đẩy lên GitHub.

Ghi chú cho Dương đọc nằm ở Obsidian: `C:\Users\Admin\Documents\Obsidian Vault\Dragon Breath Buddies`. Chép lại khi `06` đổi.

## Ranh giới

- Chỉ ghi trong thư mục này và thư mục Obsidian ở trên. Không đụng dự án khác.
- **STARFALL đã bỏ.** Không mở, không sửa. Game tên "Test" trong tài khoản Roblox là nó.
- Không đăng game, không tiêu Robux, không nhập mật khẩu, không tự cấp quyền. Dương làm.
- Dương đã cho phép tải âm thanh lên Roblox. Tải bằng Open Cloud cần đang mở một game đã đăng; phải hỏi Dương trước khi mở game khác.
- Không xóa file của Dương; file thừa chuyển vào `_to_delete`.
- Không đóng, không sửa cửa sổ Studio của Dương. Chỉ đóng cửa sổ mình mở, theo đúng mã tiến trình.
