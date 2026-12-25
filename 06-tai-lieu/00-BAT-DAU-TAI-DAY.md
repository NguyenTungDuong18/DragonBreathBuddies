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
| `10-CUA-KIEM-THU-VA-MY-THUAT.md` | Trước khi làm hoặc chấm hình, chiêu, tiếng. **Thắng mọi file khác** về mỹ thuật |
| `11-BAN-DO-DAO.md` | Khi đụng bản đồ, chỗ đặt đảo |
| `KIEM-THU.md` | Khi cần biết món nào đã chấm, còn thiếu gì |
| `08-HOP-DONG-MOC-6-7.md` | Khi cần tra tên remote, thuộc tính, giao diện module của phần chiến đấu |
| `AUDIO-HUONG-DAN.md` | Khi đổi nhạc, tiếng động |
| `02-CATALOG-THIET-KE.md` | Bản gốc 23/12, **phần lớn đã bị `06` thay**. Chỉ còn dùng phần phong cách, tên 20 loài, luật Roblox |

Hai file nói khác nhau thì tin: `01` > `10` > `06` > `03` > `02`.

## Môi trường trên máy này (Windows 11)

- Kho mã: GitHub riêng tư `NguyenTungDuong18/DragonBreathBuddies`, gốc kho là cả thư mục này. `gh` đã đăng nhập.
- Công cụ nằm sẵn trong `04-code/tools/` (không đưa lên git): `rojo.exe`, `lune.exe` 0.11.2, `luau-lsp.exe` 1.71.0. **Phải dùng đúng các bản này**; lune cài sẵn trên máy là 0.11.1, chạy `sim` sẽ hỏng.
- Blender: `C:\Program Files\Blender Foundation\Blender 5.3\blender.exe -b --python file.py -- tham-số`.
- Studio: mở bình thường, **không** đẩy, dời, thu nhỏ hay giành tiêu điểm cửa sổ (từng làm giật màn hình của Dương). Dựng ra file tên `xem-<gì đó>.rbxlx`, rồi trong `04-code`:
  - `python tools-py/studio.py mo xem-abc.rbxlx`: mở, in mã tiến trình (PID). Tự giới hạn 4 cửa sổ và RAM trống từ 6 GB; cần file `STUDIO-OK` cạnh `studio.py`.
  - `python tools-py/studio.py dong <PID>`: đóng. Cửa sổ bị thu nhỏ thì Roblox ngừng vẽ: đóng rồi mở lại.
  - `tools-py/do.luau`: đo tốc độ, dán vào `execute_luau`. Phải ghim mức Cao và máy vắng.
  - `execute_luau` có quyền cao hơn script game: chỉ tin kết quả do script của game tự làm khi bấm Play.
  - Chạy, dừng, bấm phím, đọc Output, chụp khung game: công cụ Roblox Studio (MCP), chọn đúng cửa sổ theo tên file.
  - Thử xong đóng đúng PID đó, xóa file `xem-*`. Mỗi cửa sổ tốn khoảng 3 GB RAM và 2-3 GB ổ C.
  - Cần nghe tiếng thì để Dương nghe: game tự tắt tiếng khi cửa sổ mất tiêu điểm.

Chạy trong `04-code`:

```bash
tools/rojo.exe build default.project.json -o build.rbxlx      # dựng file game
tools/lune.exe run tests/run.luau                             # một bài kiểm tra
tools/rojo.exe sourcemap default.project.json -o sourcemap.json --include-non-scripts
tools/luau-lsp.exe analyze --defs=tools/globalTypes.d.luau --sourcemap=sourcemap.json --ignore="**/MeshData/**" src
```

| Nhóm | Bài | Thời gian |
| --- | --- | --- |
| Luật, server | `run balance economy profile story combat boss` | mỗi bài dưới 20 giây |
| Chiến đấu, giao diện phía client | `clientcombat mobs bossview ui quality` | dưới 40 giây |
| Hình, tiếng | `skillfx vfx3 perf_fx adult species ride audio` | 2-70 giây |
| Bản đồ | `yard bamboo congtrinh` | dưới 40 giây |
| Bản đồ, bài dài | `world` | khoảng 130 giây, chạy nền |
| Cả game | `sim`, `sim real`, `sim soak` | khoảng 75, 120, 165 giây, chạy nền |

`bash tools-py/chay.sh <thư mục 04-code> 6` chạy cả 24 bài song song, khoảng 3 phút. **Tin mã thoát, đừng tin dòng cuối**: `quality` và `adult` không in dòng tổng có số, và các bài khác nhau in dòng tổng khác nhau. `kit`, `server_lib`, `storyfake`, `boss_env`, `ride_lib`, `ride_scene`, `ride_trace` là đồ dùng chung, không phải bài kiểm.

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
