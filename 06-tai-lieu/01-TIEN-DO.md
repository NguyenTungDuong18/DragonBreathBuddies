# Tiến độ

Cập nhật: 25/12/2026. **Mốc 7B (nâng cấp theo góp ý chơi thử) đã ghép xong, CHỜ DƯƠNG DUYỆT.** Bản chơi: `01-game/Moc7B-DragonBreathBuddies.rbxlx`. Chấm từng món: `KIEM-THU.md`. Luật mỹ thuật và kiểm thử: `10`. Bản đồ đảo: `11`.
Cơ chế game: `06-CO-CHE-GAME-V2.md` (đã khóa). Tên remote, thuộc tính, chủ file: `08-HOP-DONG-MOC-6-7.md`.

## Bản đồ các mốc

```text
[x] Mốc 1-5  Nền game, 12 rồng, trứng, bản đồ, hình, âm thanh
[?] Mốc 6    Lõi chiến đấu, Rừng tre 3 khu ........... <- CHỜ DUYỆT
[?] Mốc 7    Mộc Tinh, tiến hóa, Hợp Hơi ............. <- CHỜ DUYỆT, cần 4-6 người thật
[?] Mốc 7B   Nâng hình, tiếng, chiêu, đảo tách rời .... <- CHỜ DUYỆT
[ ] Mốc 8    Quay trứng, chuồng, trang bị ............ <- VIỆC KẾ TIẾP
[ ] Mốc 9    3 vùng, 3 boss, 5 chiêu Hợp Hơi
[ ] Mốc 10   Động Ngọc, Rồng Mẹ, Trưởng thành, chiêu 3
[ ] Mốc 11   Ra mắt 16+, trần cấp 50
[ ] Mốc 12   Núi Thiên, Đột Phá cấp 60
[ ] Mốc 13   Tháp Chăm, đua bay, Đấu Hơi Thở
```

### Mốc 7B: đã đổi gì

- **Bản đồ 9 đảo xa nhau**, mỗi đảo một cổng dịch chuyển, chỉ tải đảo đang đứng. Biển phẳng thay nước Terrain. Sửa chỗ đảo: `src/shared/Islands.luau`.
- Rừng tre gom cụm (Rừng Sâu 2.441 còn 241 khối), trảng bán kính 40, đường thông 24, cụm che camera tự mờ.
- Sảnh, Tổ Rồng, Hoa Lư, Tháp Chăm, hải đăng, làng chài nâng hình. 16 Tổ từ 911 còn 165 khối.
- 4 quái và Mộc Tinh dựng lại (Mộc Tinh to 1,3 lần, Quật Cành gồng 1,5 giây). Mỗi quái một khối đổ bóng.
- Hiệu ứng 4 hệ bằng ảnh tự vẽ, tối đa 600 hạt. Phun có hạn rồi nạp lại. Bỏ lướt. Từ Thiếu niên phải cưỡi mới đánh.
- Giao diện mới, icon pixel, thanh kinh nghiệm.
- Tiếng thu thật nhiều lớp (`NGUON-AM.md`); so với tiếng cũ ở Thử nghiệm > Âm A/B.
- Quái mọc lại: thường 12-18 giây, tinh anh 60-90 giây, cách người từ 25 stud, số mỗi khu cố định.

Đo trong Studio, mức Cao, máy vắng (25/12, 1736x810):

| Nơi | Khung trung vị / 5% chậm | Lệnh vẽ | Tam giác |
| --- | --- | --- | --- |
| Sảnh | 16,8 / 18,7 ms | 231 | 212 nghìn |
| Bìa Rừng | 16,7 / 18,1 | 223 | 360 nghìn |
| Suối | 16,7 / 17,9 | 238 | 416 nghìn |
| Rừng Sâu | 16,6 / 18,2 | 272 | 456 nghìn |
| Sân Mộc Tinh | 16,7 / 17,9 | 206 | 290 nghìn |

Còn thiếu của 7B: tai Dương nghe, điện thoại và máy yếu thật, nhiều người cùng lúc, Tổ cấp 2-5 trong Studio, bãi combat rộng ở Sảnh, Đền Thiên, Vịnh. Nhóm 2-3 người đứng mãi một trảng lên cấp chậm hơn trước khoảng 35-50% theo mô phỏng. Khựng khoảng 0,5 giây lúc Mộc Tinh hiện lần đầu; 118 ms lúc vào Bìa Rừng lần đầu.

### Mốc 6 và 7: đã có gì

- Combat: phun liên tục, 8 chiêu của 4 hệ, 4 chỉ số, ngưỡng nhận thưởng, tự ngắm.
- 4 quái, Rừng tre 3 khu, boss Mộc Tinh đủ 3 lượt nổi giận, Ấn, thanh tẩy vùng.
- Tiến hóa lần 1, rồng phụ, 7 cặp Hợp Hơi, Song Hợp, Còi Rồng Cổ, chuỗi nhiệm vụ, hướng dẫn bỏ qua được.
- 161 tiếng tự làm, nhạc Rừng tre và Mộc Tinh, đã tải lên Roblox.
- HUD và các bảng mới, Cài đặt đủ mục, chế độ Máy yếu, bảng admin phần Thử nghiệm.
- Hình chuồng 5 cấp, cột đình, Chùa Trứng (chức năng ở Mốc 8).

### Còn biết là chưa hoàn hảo

- Độ khó boss mới chỉ mô phỏng: né 90% đòn thì một mình thắng khoảng 70%, né 75% thắng 17%. Chưa có người thật đánh.
- Chưa ai nghe tiếng bằng tai.
- Chưa thử điện thoại thật, tay cầm thật, nhiều người cùng lúc, Song Hợp hai người, lưu dữ liệu thật.
- Thỉnh thoảng có khung giật lẻ 40-50 ms. Bay nhanh qua rừng có lúc 85 ms do Roblox nặn lưới Terrain.
- Máy yếu giảm 67-74% số mesh nhưng chưa đo được là có giảm RAM.
- Tre đi xuyên được. Lốc Lửa sát người che gần kín màn hình khoảng 1 giây.
- Mọi chuồng đang ở cấp 1, bệ Đồng, Bạc, Vàng mới là hình.

### Mốc 8 bắt đầu thế nào

1. Chờ Dương duyệt Mốc 7 và 4-6 người thật chơi thử. Đây là cửa quyết định: họ có tự chờ boss lần sau không.
2. Túi, quay trứng ở sảnh, ấp ở chuồng (`06` mục 15, 16, 20). Hình đã có sẵn: `NestKit.setLevel`, `NestKit.getSpots`.
3. Trang bị và pha loãng chỉ số, Thiên phú, Thức sao, nhiệm vụ ngày (`06` mục 14, 17, 18). `StatRules.dilute` đã có.

### Dương quyết 25/12

- Hạn khối server nới từ 2.500 lên 5.000 (đang dùng 1.928). Máy yếu tự tắt bớt trong Cài đặt.
- Rồng mới bắt đầu từ cấp 1, bỏ luật nửa cấp. Phá đủ 4 gốc tre ma thì hồi đầy máu.
- Mọi đội chạy Opus 5.6, effort medium. Studio mở bình thường bằng `studio.py`, không dùng mẹo chạy ngầm (từng làm giật màn hình).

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
- [ ] Chơi thử `01-game/Moc7B-DragonBreathBuddies.rbxlx`, chấm cảm giác đánh và nghe tiếng
- [ ] Rủ 4-6 người chơi thử 2 giờ
- [ ] Chơi thử trên điện thoại thật
- [ ] Đăng game ở chế độ **riêng tư** để thử lưu dữ liệu thật (cần trước Mốc 8)
- [ ] Xác minh danh tính và bật xác minh hai bước trên Roblox (cần trước Mốc 11)
- [ ] Xóa thư mục thừa `C:\anh` và `C:\boss-tmp` (đội dựng hình tạo nhầm)
