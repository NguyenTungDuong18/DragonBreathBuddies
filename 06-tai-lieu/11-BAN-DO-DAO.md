# Bản đồ đảo tách rời (Dương chốt hướng, tối 25/12/2026)

"Học tập Blox Fruits: các khu nằm tách biệt, đến khu nào thì chỉ load khu đó, đỡ lag; map cực kỳ rộng hợp cho combat và PvP. Di chuyển các model và sắp xếp lại thử, đừng vẽ với làm lại, tốn thời gian với token."

## Luật
1. **Chỉ dời và xếp lại.** Không dựng model mới, không vẽ ảnh mới, không nướng lại mesh. Cần bờ đảo thì dùng Terrain và đá đang có.
2. Chỉ tham khảo cách bố trí của Blox Fruits, không chép đảo của họ.
3. Chế độ PvP chưa làm ở đợt này; chỉ chừa đất trống bằng phẳng, đủ rộng cho nhiều rồng Trưởng thành.

## Bố trí thử (tâm mới, stud; +X Đông, +Z Nam). Đội được chỉnh khi có lý do, giữ khoảng nước giữa hai mép đảo từ 850
| Đảo | Tâm cũ | Tâm mới | Bán kính |
| --- | --- | --- | --- |
| Sảnh: sân, Tổ Rồng, Rồng Mẹ, Động Ngọc | 0, 0 | 0, 0 | 650 |
| Rừng tre (3 khu + sân boss) | 720, 950 | 1900, 1500 | 450 |
| Cố đô Hoa Lư | 0, 640 | 0, 2100 | 350 |
| Làng Hoa | 0, 1110 | 900, 3300 | 300 |
| Ruộng bậc thang | -660, 880 | -1900, 1600 | 420 |
| Tháp Chăm | 950, 590 | 2900, 200 | 300 |
| Hải đăng Mũi Rồng | -1050, 450 | -2900, 300 | 250 |
| Đền Núi Thiên | 760, -700 | 1700, -1900 | 380 |
| Vịnh Rồng Hạ + làng chài | -560, -60 | -1600, -1500 | 500 |

Bay 45 stud/giây: 20-35 giây giữa hai đảo, có cổng dịch chuyển cho ai muốn nhanh.

## Cách làm rẻ nhất
- Mọi vị trí lấy từ `WorldLayout`. Giữ nguyên số cũ của từng đảo; thêm bảng `WorldLayout.Islands` (id, độ dời, bán kính) và cộng độ dời một lần ở cuối file. `landHeight(x, z)` tìm đảo chứa điểm, đổi về tọa độ cũ, tính như cũ, rồi hạ dần thành bãi biển ở mép đảo. Nhờ vậy hình đất, cây, đá nướng sẵn (WorldScatter, CliffSpots) không phải tính lại.
- Tải theo khu: `StreamingEnabled` cho phần server dựng; phần client tự dựng (rừng, cây, ruộng, công trình) chỉ dựng đảo đang đứng, gỡ đảo cũ, chia khung cho khỏi khựng. Đảo khác nhìn từ xa chỉ là một bóng dáng gọn (dùng lại mesh `Far*` hoặc bản LOD xa đang có) chìm trong sương.
- Mặt biển phẳng (rung3) đi theo người chơi thay vì lát cả bản đồ.
