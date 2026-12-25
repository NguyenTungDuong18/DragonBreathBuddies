# Cửa kiểm thử và chuẩn mỹ thuật (Dương chốt 25/12/2026)

Áp dụng cho mọi model, VFX, SFX, cảnh, từ nay về sau. File này thắng `09`, `06`, `03`, `08` ở chỗ khác nhau.

## 0. Phong cách: ĐẸP và NHẸ, không cần giống thật (Dương chốt thêm, tối 25/12)

"Không cần làm nhìn thực tế quá đâu, chỉ cần đẹp nhìn ưng mắt là được, chứ làm nhìn thật quá nặng lắm."

1. **Cách điệu, vẽ tay.** Dáng rõ, khối to gọn, cạnh bo mềm, màu đẹp có chuyển sắc, ánh sáng đẹp. Không đuổi theo ảnh chụp: không cần vết xước li ti, vân thật, gỉ sét, rêu từng sợi.
2. **Thứ tự ưu tiên:** dáng và cỡ > màu và ánh sáng > chất liệu > chi tiết nhỏ. Hết ngân sách thì bỏ từ dưới lên.
3. **Phân vân giữa thật hơn và nhẹ hơn thì chọn nhẹ hơn.** Chi tiết không nhìn ra ở góc người chơi (khoảng 15-25 stud) thì bỏ.
4. **Bớt ảnh:** mặc định màu đỉnh hoặc một ảnh màu. Chỉ thêm pháp tuyến khi nhìn góc người chơi thấy khác rõ. Bỏ ảnh nhám và ảnh kim loại riêng, trừ vật mốc khi thật sự ăn tiền.
5. Vẫn giữ: hùng vĩ, vật khổng lồ, ít vật, gom cụm, không trông con nít, không khối ít cạnh thô, hợp với rồng. Cái đã làm đẹp thì giữ, không đập làm lại.

## 1. Đồng bộ độ chi tiết

Vấn đề Dương thấy: rồng là high poly, cảnh vật là low poly, đứng cạnh nhau bị lệch.

1. **Rồng là chuẩn.** Công trình, cây, đá, đạo cụ phải mượt dáng và hợp phong cách với rồng Trưởng thành. Không còn khối ít cạnh thô, mặt phẳng một màu.
2. **To, bự, hùng vĩ.** Vật chính của mỗi khu phải cao gấp nhiều lần rồng. Ưu tiên ít vật khổng lồ hơn nhiều vật nhỏ. Tham khảo cỡ và độ hoành tráng của Blox Fruits; không chép tạo hình, icon, hiệu ứng, âm thanh của game đó.
3. **Giảm số lượng khoảng 40%** so với bản `01-game/Moc7`, tính trên số vật thể (BasePart) từng khu, đếm bằng máy, không ước lượng.
4. **Gom cụm.** Những thứ đứng cạnh nhau và không tự chuyển động thì xuất thành MỘT mesh: ví dụ một cụm 5-9 cây tre kèm tán, một đoạn hàng rào, một bãi đá. Mỗi loại có 3-6 biến thể, dùng lại bằng xoay và đổi cỡ.
   - Tách riêng: thứ chuyển động, thứ phá được, thứ cần va chạm riêng.
   - Cụm không quá rộng (khoảng 40-60 stud) để máy còn bỏ được phần ngoài khung nhìn.
   - Trong hạn 20.000 tam giác mỗi mesh; cụm lớn hơn thì chia.
   - Va chạm dùng khối đơn giản vô hình, không dùng hình thật.
5. **Chi tiết đặt đúng chỗ.** Gần đường đi: mesh đủ chi tiết. Xa: bản gọn. Rất xa: một dải rừng hoặc núi gộp. Chi tiết nhỏ vẽ thẳng vào màu; không dựng bằng tam giác, chỉ dùng ảnh pháp tuyến theo mục 0.

## 2. Ngân sách máy

Đo bằng `04-code/tools-py/do.luau` trong Studio, đang chơi, mức Cao, máy không chạy việc nặng khác. Đo cả bản Mốc 7 cùng lúc để so.

| Số đo | Trần, mỗi khu |
| --- | --- |
| Khung hình trung vị | 16,7 ms; 5% chậm nhất dưới 25 ms |
| Tam giác đang vẽ | 600 nghìn |
| Lệnh vẽ, gồm bóng | 500 |
| Vật thể rừng hiện cùng lúc | 40% ít hơn Mốc 7 |

Đẹp mà vượt trần thì CHƯA đạt. Bản thân `Máy yếu` phải nhẹ hơn mức Cao ít nhất một nửa.

## 3. Bảy cửa, qua đủ mới được ghi ĐẠT

Người làm không được tự ghi ĐẠT. Người làm nộp bằng chứng, điều phối chấm. Trượt cửa nào thì sửa rồi đi lại từ cửa đó. Cửa chưa kiểm được thì ghi `CHỜ`, không ghi đạt.

| Cửa | Model và cảnh | VFX | SFX |
| --- | --- | --- | --- |
| 1. Kỹ thuật | Đúng hạn tam giác, không lủng, không lơ lửng, không nhấp nháy mặt trùng | Không rò hạt, dọn sạch khi ngắt giữa chừng | Không vỡ tiếng, không khoảng lặng thừa, độ lớn đều nhau |
| 2. Hình gần | Ảnh ở khoảng 15 stud: dáng gọn, cạnh bo, màu có chuyển sắc, không thô | Ảnh từng thời điểm: mồi, thân, trúng, tan | Nghe riêng: có mở đầu, thân, đuôi |
| 3. Cạnh rồng | Đứng cạnh rồng Trưởng thành không lệch mức chi tiết | Khớp miệng, móng, cỡ rồng | Khớp đúng khung hình ra đòn, lệch dưới 50 ms |
| 4. Trong game thật | Ảnh Studio góc người chơi, sáng và tối | Quay trong rừng thật, đang cưỡi, không che quái và vệt báo | Trộn cùng nhạc và 4 quái, vẫn nghe rõ đòn chính |
| 5. Tốc độ | Bảng ngân sách ở mục 2 | Thêm dưới 2 ms khi đánh dồn | Không quá số kênh cho phép |
| 6. So sánh | Trước và sau, cùng góc. Đặt cạnh ảnh tham khảo, ghi ra 3 chỗ còn kém | Như trên | Bản A/B với tiếng cũ |
| 7. Điều phối chấm | Tự xem ảnh gốc, không tin lời kể | Như trên | Xem dạng sóng và số đo; tai Dương chốt |

**Chấm điểm:** 5 mục, mỗi mục 0-2: dáng, màu và ánh sáng, hợp cảnh, ưng mắt, nhẹ. "Giống thật" không phải tiêu chí. Đạt khi từ 8/10 và không mục nào 0. Ghi điểm và lý do vào `06-tai-lieu/KIEM-THU.md`.

**Tự động trượt:** chỉ có ảnh Blender mà chưa có ảnh Studio; ảnh chụp né chỗ xấu; "chắc là được"; nới điều kiện bài kiểm để cho qua mà không ghi lý do.

## 4. Âm thanh

- Nguồn: `ProSoundEffects` hoặc `Roblox` trên Creator Store. Không lấy tiếng người chơi khác tải lên, không tải file từ web.
- Mỗi tiếng quan trọng phối 3-5 lớp: cú chạm, thân, trầm, đuôi, không gian. Mỗi đòn 3 biến thể trở lên, đổi cao độ nhẹ.
- Rừng, hang, sân boss có độ vang khác nhau. Nhạc và tiếng nền tự nhỏ lại khi có đòn lớn.
