# Tiến độ

Cập nhật: 24/12/2026, 15:45. **Mốc 3 và Mốc 4 đã dựng xong, CHỜ DƯƠNG DUYỆT.** Bản chơi: `01-game/Moc4-DragonBreathBuddies.rbxlx`.

## Bản đồ các mốc

```text
[x] Mốc 1  Lốc Lửa, rồng bé Lửa + Gió ........ duyệt 24/12
[x] Mốc 2  4 rồng bé, 4 Thiếu niên, cưỡi, bay . duyệt 24/12
[?] Mốc 3  Trưởng thành, hào quang, leo rồng,
           trứng, 20 loài, Sổ Tay, lưu dữ liệu  <- CHỜ DUYỆT
[?] Mốc 4  Quảng trường, 16 tổ, Vịnh Rồng Hạ,
           Động Ngọc, nhạc, âm thanh .......... <- CHỜ DUYỆT
[ ] Mốc 5  Năm chiêu Hợp Hơi còn lại, tối ưu RAM 6 GB, 16 người  <- VIỆC KẾ TIẾP
[ ] Mốc 6  Rồng Mẹ mỗi giờ, Đấu Hơi Thở, bánh xe biểu cảm, hướng dẫn, cửa hàng 5 món
[ ] Mốc 7  Ra mắt 16+, đọc số liệu, đủ điều kiện thì mở cho dưới 16 tuổi
     Sau đó: hệ Đất, vùng 3 và 4, lai tạo
```

## Quyết định mới hơn catalog

| Ngày | Dương nói | Nghĩa là |
| --- | --- | --- |
| 24/12 | Hiệu ứng "cứng và bị đơ" | Bỏ nhịp giật 12 hình/giây. Mọi hiệu ứng chuyển động liên tục, có xương và sóng chạy |
| 24/12 | Duyệt dáng phác rồng Trưởng thành (cổ cao, thân dài, đuôi ba khúc, sừng gạc, bờm lớn) | Giữ bố cục đó |
| 24/12 | Trưởng thành "nhìn quá hiền", muốn oai phong, hợp nhiều người chơi chứ không riêng trẻ em | Mắt nhỏ và sắc, hàm khỏe, nanh, giáp vảy. Rồng bé vẫn dễ thương |
| 24/12 | Trưởng thành phải có hiệu ứng quanh thân | Hào quang riêng cho từng hệ, luôn hiện |
| 24/12 | "Chơi càng lâu càng lag", và mỗi lỗi sửa xong phải thành một bài kiểm tra tự động | Luật mới trong `03-QUY-UOC.md`. Bài chơi dài: `tests/sim.luau soak` |
| 24/12 | Hành động leo lên Thiếu niên và Trưởng thành phải khác nhau | Hai màn leo và hai dáng cưỡi riêng |

## Mốc 3: việc con
- [x] 4 model + hoạt ảnh Trưởng thành
- [x] Hào quang 4 hệ, cảnh tiến hóa cấp 25
- [x] Leo Thiếu niên, leo Trưởng thành, dáng cưỡi riêng
- [x] Hơi thở không bắn ngược khi mục tiêu ở sau lưng
- [x] Ấp trứng, 5 độ hiếm, 20 loài, bảo hiểm 40 quả
- [x] Sổ Tay Rồng, đổi rồng chính, đặt tên từ danh sách, thả rồng trùng
- [x] Lưu hồ sơ (DataStore, khóa phiên, schemaVersion): mới chạy với DataStore giả

## Mốc 4: việc con
- [x] Quảng trường Trống Đồng, 16 tổ cá nhân
- [x] Vịnh Rồng Hạ, Động Ngọc bay được bên trong
- [x] Nhạc sáo + trống, tiếng động: đã làm file, CHƯA có tiếng trong game vì chưa tải lên Roblox

## Chưa thử (đừng coi là đã chạy)
- Điện thoại thật, máy RAM 6 GB, hai người thật, 16 người.
- Lưu dữ liệu với DataStore thật (cần đăng riêng tư).
- Âm thanh trong game; chưa có ai nghe thử các file nhạc.
- Trong Studio mới xem kỹ rồng Trưởng thành Lửa và Sét. Băng và Gió mới xem qua ảnh dựng và bài kiểm tra.
- Nút Rồng, Về tổ, Cài đặt chưa được bấm bằng tay trong Studio (bấm từ xa không tới được game). Bài mô phỏng bấm được; phím N về tổ và B mở Sổ Tay đã chạy.

## Đã biết là còn thiếu
- 5 chiêu Hợp Hơi khác Lốc Lửa đang dùng hiệu ứng tạm (Mốc 5).
- Với rồng Trưởng thành, trong Studio trên máy Dương: quảng trường 56-57 FPS, ở tổ 41, động 43-52, bay trên vịnh 40-50. Ở tổ đo lại sau khoảng 4 phút vẫn 41. Studio tự tụt còn khoảng 15 FPS khi cửa sổ mất tiêu điểm, không phải lag của game.
- Rồng bay xuyên qua cây và thạch nhũ. Dải hào quang đôi lúc lấn vào thân.
- Vết nứt vàng trên trứng Lửa khó thấy. Đồng hồ hẹn Rồng Mẹ đứng yên tới Mốc 6.

## Việc chỉ Dương làm được
- [ ] Xác minh danh tính và bật xác minh hai bước trên Roblox
- [ ] Đăng game ở chế độ **riêng tư** để thử lưu dữ liệu thật (DataStore không chạy khi chưa đăng)
- [ ] Nghe thử `07-am-thanh/nghe-thu-*.mp3`, rồi tải 5 file lên và dán mã vào `AudioIds.luau` (cách làm: `AUDIO-HUONG-DAN.md`)
- [ ] Chơi thử trên điện thoại thật và với người thứ hai
