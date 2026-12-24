# Tiến độ

Cập nhật: 25/12/2026. **Mốc 5 Dương đã chơi thử và báo ổn (25/12). Đang làm Mốc 6 và 7 cùng lúc**, hợp đồng chung ở `08-HOP-DONG-MOC-6-7.md`. Bản chơi: `01-game/Moc5-DragonBreathBuddies.rbxlx`.
Cơ chế game: `06-CO-CHE-GAME-V2.md` (đã khóa). File đó thắng `02-CATALOG-THIET-KE.md` ở mọi chỗ khác nhau.

## Bản đồ các mốc

```text
[x] Mốc 1-4  Nền game, 12 rồng, trứng, bản đồ, âm thanh
[x] Mốc 5    Nâng cấp hình, tiếng, bản đồ
[~] Mốc 6    Lõi chiến đấu, Rừng tre 3 khu ........... <- ĐANG LÀM
[~] Mốc 7    Mộc Tinh, tiến hóa, Hợp Hơi ............. <- ĐANG LÀM (người thật chơi thử sau)
[ ] Mốc 8    Quay trứng, chuồng, trang bị
[ ] Mốc 9    3 vùng, 3 boss, 5 chiêu Hợp Hơi
[ ] Mốc 10   Động Ngọc, Rồng Mẹ, Trưởng thành, chiêu 3
[ ] Mốc 11   Ra mắt 16+, trần cấp 50
[ ] Mốc 12   Núi Thiên, Đột Phá cấp 60
[ ] Mốc 13   Tháp Chăm, đua bay, Đấu Hơi Thở
```

### Mốc 5: đã có gì

12 rồng và 20 loài, hào quang linh khí 4 hệ, leo rồng làm lại, trứng và cutscene nở, 14 file âm thanh đã tải lên Roblox, thế giới bán kính 1.500 stud với 11 vùng và 18 công trình mới. Tự chơi thử: 60 FPS (Studio khóa ở 60), không lỗi script.

### Mốc 5 còn biết là chưa hoàn hảo
- Chân rồng Trưởng thành còn đơn giản: model sát hạn 20.000 tam giác.
- Dải bảy sắc của rồng Thần thoại mảnh trên nền trời sáng.
- Camera lên rồng Trưởng thành từng nhảy 1 khung ở 2/30 lần.
- Ruộng bậc thang còn vuông như bàn cờ, làm lại ở Mốc 9.
- **Dương chê, làm ở Mốc 6:** chuồng nhỏ và sơ sài; cột đình ở sảnh Trống Đồng thô (`06` mục 16, 24).
- Chưa thử: điện thoại thật, hai người thật, lưu dữ liệu thật.
- Chưa ai duyệt nhạc và tiếng động bằng tai.

### Mốc 6 bắt đầu thế nào

1. **Chờ Dương duyệt Mốc 5** và nghe góp ý trước.
2. Chạy mô phỏng cân bằng: sát thương 12 chiêu, máu quái, đường cong cấp (`06` mục 3, 5, 6). Chốt số vào `Config`.
3. **Làm cho sướng tay trước:** một loại quái (Măng Tinh), một hệ (Lửa), phun hơi và chiêu 1, có đủ phản hồi ở `06` mục 21. Đưa Dương đánh thử. Chưa thấy sướng thì chưa nhân ra.
4. Sau đó mới tới 4 hệ, chỉ số, Rừng tre 3 khu, ngưỡng sát thương.
5. Chạy song song, không đụng mã chiến đấu: chuồng mới và cột đình (hình), khung giao diện lúc đánh, Cài đặt mới, bảng admin phần Thử nghiệm.

**Ngân sách khối:** server đang dùng 2.489 trên hạn tự đặt 2.500. Trong đó 792 là ngọc sẽ bỏ khi có quái, 598 là 16 chuồng cũ. Bỏ ngọc trước rồi mới dựng chuồng mới; phần trang trí của chuồng dùng mesh do client vẽ, server chỉ giữ khối va chạm.

Hai luật dễ quên: không ép cấp ngoài sân boss (Dương quyết, phải để ý người mới bị giành quái), và người mới khoảng phút 95 mới có Hợp Hơi (Dương sẽ tự thử).

**Dương quyết 25/12:** làm Mốc 6 và 7 cùng lúc; nới hạn 2.500 khối; Cài đặt phải có chế độ giảm đồ họa, tắt bớt thứ phải tải cho máy yếu, bản thường giữ nguyên chất lượng; chú trọng nhất là combat.

## Quyết định cũ (trước V2, giữ để tra)

| Ngày | Dương nói | Nghĩa là |
| --- | --- | --- |
| 24/12 | Hiệu ứng "cứng và bị đơ" | Bỏ nhịp giật 12 hình/giây. Mọi hiệu ứng chuyển động liên tục, có xương và sóng chạy |
| 24/12 | Duyệt dáng phác rồng Trưởng thành (cổ cao, thân dài, đuôi ba khúc, sừng gạc, bờm lớn) | Giữ bố cục đó |
| 24/12 | Trưởng thành "nhìn quá hiền", muốn oai phong, hợp nhiều người chơi chứ không riêng trẻ em | Mắt nhỏ và sắc, hàm khỏe, nanh, giáp vảy. Rồng bé vẫn dễ thương |
| 24/12 | Trưởng thành phải có hiệu ứng quanh thân | Hào quang riêng cho từng hệ, luôn hiện |
| 24/12 | "Chơi càng lâu càng lag", và mỗi lỗi sửa xong phải thành một bài kiểm tra tự động | Luật mới trong `03-QUY-UOC.md`. Bài chơi dài: `tests/sim.luau soak` |
| 24/12 | Hành động leo lên Thiếu niên và Trưởng thành phải khác nhau | Hai màn leo và hai dáng cưỡi riêng |

## Việc chỉ Dương làm được
- [ ] Chơi thử `01-game/Moc5-DragonBreathBuddies.rbxlx`, duyệt Mốc 5, nghe nhạc và tiếng động
- [ ] Đăng game ở chế độ **riêng tư** để thử lưu dữ liệu thật (cần trước Mốc 8)
- [ ] Xác minh danh tính và bật xác minh hai bước trên Roblox (cần trước Mốc 11)
- [ ] Rủ 4-6 người chơi thử ở Mốc 7
- [ ] Chơi thử trên điện thoại thật
- [ ] Xóa thư mục thừa `C:\anh` (đội dựng hình tạo nhầm)
