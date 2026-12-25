# Luật chung (Mốc 7B)
W7 = C:/Users/Admin/AppData/Local/Temp/claude/s/555904467826/scratchpad/w7. Bản sao của bạn: W7/<đội>.
Đọc trong bản sao: `06-tai-lieu/09-HUONG-MOI-MOC-7B.md` (đọc hết, thắng mọi file khác), `05-BAI-HOC-KY-THUAT.md`, phần mã trong `03-QUY-UOC.md`, `04-BAN-DO-CODE.md` khi cần tìm file.
1. Chỉ sửa trong bản sao và file mình làm chủ. Cần đội khác đổi thì `SendMessage` tới họ (luat, hud, vfx, quai2, boss2, rung2, am) hoặc `main`. Không merge vào main, không push, không publish, không tải gì từ mạng về.
2. Commit sau mỗi phần chạy được (có thể hết hạn mức bất cứ lúc nào). Thông điệp không dấu, kết bằng `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>`.
3. Công cụ ở `04-code/tools/` (đúng bản này). API Roblox có thể mới hơn trí nhớ: gọi `list_roblox_skills`, `get_best_practices` trước khi dùng.
4. STUDIO: xem mục LUẬT STUDIO MỚI ở cuối file. Mọi cách mở ngầm cũ (chupnen.py, đẩy cửa sổ xuống) ĐÃ BỎ.
5. Ảnh duyệt là ảnh STUDIO ở góc camera người chơi, để ở `05-hinh-duyet/moc7b/<đội>-*.jpg` (rộng tối đa 1600).
6. NÂNG CẤP, KHÔNG ĐẬP ĐI XÂY LẠI (nguyên tắc số 1 của file 09).
   TỰ CHÊ NHƯ DƯƠNG: đặt ảnh mới cạnh ảnh cũ, hỏi "người lạ nhìn có nghĩ đây là game Roblox làm nghiêm túc không". Chưa thì làm tiếp, ít nhất 3 vòng. Bản trước bị chê vì đội tự duyệt quá dễ.
7. Sửa lỗi thì có bài canh hỏng với mã cũ, đạt với mã mới. Mã gọn, gỡ mã chết. File tạm dọn sạch. Không giao việc cho agent khác.
8. Script đo nên xong trong khoảng 1 phút, phần độc lập chạy song song vừa phải.

## CẬP NHẬT
- Dương ĐỒNG Ý tải ảnh nền trong tự vẽ lên Roblox (khoảng 15-30 ảnh cho cả game). `vfx`, `rung2`: gộp vào ít ảnh nhất có thể (atlas, flipbook), mỗi ảnh tối đa 1024x1024 PNG, xong thì gửi `main` danh sách đường dẫn tuyệt đối + khóa ImageIds + mô tả. Điều phối tải và trả mã. Vẽ và gửi SỚM (ưu tiên khói, lửa, cụm lá tre) để kịp xem trong Studio.
- Dương ĐỒNG Ý dùng tiếng Pro Sound Effects; đội `am` lo.
- 14:28 STUDIO BỊ ĐĂNG XUẤT (Studio vừa tự cập nhật bản mới). KHÔNG mở Studio cho tới khi file `W7/STUDIO-OK` xuất hiện; điều phối tạo file đó sau khi Dương đăng nhập. Không ai nhập mật khẩu, không bấm vào hộp đăng nhập. Trong lúc chờ: dựng hình bằng Blender, viết mã, chạy test, commit.
- Khi đã có `STUDIO-OK`, mở lần lượt: `mkdir W7/khoa-mo` thành công mới được mở, cửa sổ vào hẳn thì đợi 30 giây rồi `rmdir W7/khoa-mo`. Khóa quá 3 phút coi như bỏ quên, được xóa.

## LUẬT STUDIO MỚI (Dương 14:35, thắng tất cả)
Dương cho mở nhiều Studio để làm nhanh, NHƯNG mở kiểu ngầm cũ đã làm giật màn hình nên bỏ.
- Chỉ dùng `python W7/studio.py mo|chup|dong` (đọc đầu file). Nó mở bình thường, lần lượt, có khóa. Cấm mọi lệnh đổi vị trí, thu nhỏ, đẩy, lấy tiêu điểm cửa sổ; cấm phím chuột thật.
- Chỉ mở được khi có `W7/STUDIO-OK` (điều phối tạo khi Dương đăng nhập xong). Chưa có thì làm việc khác, đừng hỏi lặp.
- MỞ MỘT LẦN, GIỮ LẠI dùng tiếp: mỗi lần mở là một lần cửa sổ hiện lên trước mặt Dương. Đổi mã thì nạp lại vào chính cửa sổ đó (`close_place` rồi `open_place` của MCP, hoặc cập nhật Source bằng execute_luau). Mỗi đội 1 cửa sổ. Làm xong hẳn mới `dong`.
- Phím, chơi thử, dừng: qua MCP. Cửa sổ trắng vì bị thu nhỏ: để Dương yên, chụp bằng `screen_capture`, không được thì ghi vào `W7/CAN-XEM/<đội>.md`.

- Ảnh vfx đợt 1 (trừ frost) nằm ở kho chính 04-code/art/tai-len, chờ Studio đăng nhập để tải.

## ÁNH SÁNG MỚI (rung2, nhánh b7-rung)
Số ở `src/shared/LightRig.luau`, chạy ở `src/client/World/LightRig.luau`; không đội nào khác ghi vào Lighting. Nắng 8:48 sáng, cao 35 độ, hướng tới mặt trời (0.63, 0.57, 0.52). Brightness: sảnh 2,9; Bìa Rừng 3,3; Suối 2,6; Rừng Sâu 1,9; sân boss 1,7. Nền tối hơn nên Neon và LightEmission gắt hơn khoảng 1,3 lần, Bloom ngưỡng 1,5: `vfx`, `quai2`, `boss2`, `hud` giảm tương ứng. Xem trong Blender: sun energy theo Brightness, ambient theo `Looks.<khu>.ambient`, sương `.air`. Lấy về bằng `git merge b7-rung`.

- 14:45 am tạm nghỉ (xong khung, chờ Studio). canh vào thế, nhánh b7-canh tách từ b7-rung. tools-py/chupnen.py.tat là do điều phối đổi tên, đừng commit.
