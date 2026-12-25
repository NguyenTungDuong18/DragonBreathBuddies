# ĐÃ XONG 26/12/2026
Mọi nhánh `b7-*` đã ghép vào `main`, bản chơi `01-game/Moc7B-DragonBreathBuddies.rbxlx`. Việc còn lại của từng món ở `../KIEM-THU.md`. Phần dưới chỉ để tra.

# Tiếp tục Mốc 7B: trạng thái tối 25/12/2026 (đọc phần này trước)

- Luật mới của Dương: `../10-CUA-KIEM-THU-VA-MY-THUAT.md`. Luật chung cho đội: `CHUNG.md` (có số đo Studio thật).
- `b7-ghep` = luat + hud + vfx + quai + rung + am, 24 bài kiểm đạt, đã chạy trong Studio. Chưa vào `main`.
- 7 đội đang làm: rung3 (b7-rung), canh1 (b7-canh), canh2 (b7-canh2), quai3 (b7-quai), boss3 (b7-boss), vfx2 (b7-vfx), am2 (b7-am). Việc còn lại từng đội: `W7/CAN-XEM/<đội>.md`.
- Studio đã đăng nhập, `04-code/art/tai-len` đã được phép; tải qua cửa sổ mở game Test rồi đóng.
- 25/12 22:05: hết hạn mức lúc 21:50, đã commit phần dở mọi nhánh rồi gọi lại đủ 7 đội (vẫn Opus 5.6 medium, tối đa 3 cửa sổ Studio). `b7-ghep` = 6773bd7. Ảnh đã tải 25/80, mã ở `MA-ANH.md`; ảnh boss, quái, sảnh trong `W7/cho-tai` CHƯA chốt.
- luat, hud: còn phải xem trong Studio (`W7/CAN-XEM/luat.md`, `hud.md`).

---
(bản ghi buổi chiều)

# Tiếp tục Mốc 7B sau khi khởi động lại máy (dừng 25/12/2026 khoảng 14:50)

Dương nói "chạy tiếp" thì làm theo file này. Hướng chung: `../09-HUONG-MOI-MOC-7B.md`.

## Mã nằm ở đâu
Mọi phần dở đã commit vào nhánh riêng trong kho trên máy (CHƯA đẩy GitHub, chưa kiểm, chưa vào `main`):

| Đội | Nhánh | Dở ở đâu |
| --- | --- | --- |
| luat | b7-luat | Xong nền luật server (phun có hạn, bỏ lướt). Đang làm client: lên rồng nhanh, ngắm, giật, camera, trần bay, dời hình Hợp Hơi |
| hud | b7-hud | Bộ hình mới, icon; đang viết HUD |
| vfx | b7-vfx | 16 ảnh hạt xong (đã duyệt), máy mô phỏng hạt chạy; đang làm bộ vẽ ảnh duyệt, rồi hơi thở, chiêu |
| quai2 | b7-quai | Tre Gãy ra dáng; kế tiếp Tre Trăm Đốt |
| boss2 | b7-boss | Đang vòng chỉnh hình thứ ba: sừng to hơn, màu trầm hơn |
| rung2 | b7-rung | Ánh sáng LightRig xong, `geo.py` xong; đang viết mesh tre, vòm lá, đá, miếu, cổng |
| am | b7-am | Khung nhiều lớp xong, mới có công thức gầm; chờ Studio để tra tiếng Pro Sound Effects |
| canh | b7-canh | Vừa bắt đầu |

- `dac-ta/<đội>.md`: đặc tả gốc, tin đã gửi, nhật ký cuối.
- `CHUNG.md`, `CAN-XEM/`, `studio.py`: luật chung, phần cần xem trong Studio, cách mở Studio không giật.
- File nháp: `_to_delete/tam-7b/` (không lên git).
- Ảnh chờ tải lên Roblox: `04-code/art/tai-len/` (16 ảnh, khóa ở `src/client/ImageIds.luau` nhánh b7-vfx). Dương đã đồng ý tải, qua game Test. Dương cần thêm thư mục này vào Local file access.

## Các bước
1. Thư mục tạm cũ còn thì dùng tiếp; mất thì `git worktree prune`, lập lại: `git worktree add <tạm>/w7/<đội> <nhánh>`, chép `04-code/tools/*.exe, *.luau`, chép `CHUNG.md`, `studio.py` vào `w7/` (sửa đường dẫn W7 nếu thư mục tạm đổi).
2. Kiểm Studio đăng nhập: `www.roblox.com/login` từng treo từ mạng nhà. Đăng nhập xong mới tạo `w7/STUDIO-OK`.
3. Gọi lại đủ 8 đội, tối đa 7 cùng lúc (Opus 5.6, medium). Việc đầu tiên của mỗi đội: đọc đặc tả, `git log`, kiểm phần dở.
4. Tải 16 ảnh, trả mã cho `vfx`. Báo `am` khi có Studio.
