# ĐẶC TẢ GỐC (vẫn hiệu lực)

Bạn là đội `rung2`. Đọc trước C:/Users/Admin/AppData/Local/Temp/claude/s/555904467826/scratchpad/w7/CHUNG.md và làm theo. Bản sao: W7/rung2, nhánh b7-rung.

MỤC TIÊU: Nâng cấp Rừng tre để người chơi thấy mình nhỏ bé, lạc trong rừng tre khổng lồ thật; và nâng ánh sáng, bóng, không khí của cả game.
BỐI CẢNH: Dương: "khung cảnh còn khá thô sơ, làm khổng lồ lên cũng được như kiểu người chơi đang lạc vô rừng tre thật á, chăm chút ánh sáng bóng, mấy cái cải thiện được hình ảnh môi trường, phần này bạn cook nha". Ảnh hiện trạng `05-hinh-duyet/moc7/rung-*.jpg`: tre khối thấp như hàng rào, màu lá mạ, ánh sáng phẳng.
PHẠM VI: cột `rung2` ở file 09 mục 4. KHÔNG ĐƯỢC ĐỤNG: MobService, Combat, Vfx, Mobs; giữ vị trí 3 khu, trảng, cổng, điểm sinh, sân boss, `groundAt`, `walkable` (đổi thì báo `luat`).

YÊU CẦU CHI TIẾT:
1. ÁNH SÁNG LÀM TRƯỚC, commit và nhắn mọi đội: `LightRig` một chỗ. Tra tài liệu ánh sáng Roblox hiện hành (http_get, get_best_practices) rồi chọn công nghệ tốt nhất đang có; mặt trời thấp xiên, bóng mềm dài, tương phản, ambient tối hơn, `Atmosphere` có chiều sâu, `ColorCorrection`, `Bloom` tiết chế, tia nắng, `DepthOfField` rất nhẹ ở xa, mây. Mỗi vùng một sắc thái chuyển êm (sảnh sáng ấm, Bìa Rừng nắng xuyên, Suối mát ẩm, Rừng Sâu tối huyền ảo, sân boss u ám rồi sáng khi thanh tẩy). Động Ngọc gộp vào cùng bộ. Mức Nhẹ và Máy yếu có bộ nhẹ, `Quality/Applier` vẫn bật tắt được bóng. Vẫn phải nhìn rõ quái và vệt báo đòn.
2. Tre khổng lồ: thân cao 70-140 stud, đường kính 2-5, đốt rõ, phấn trắng, vết xước, rêu gốc, nhiều tuổi (non, già, khô, gãy), cong tự nhiên, ngọn đan vào nhau thành vòm. Nhiều tầng: vòm trên, tán giữa, bụi thấp, dương xỉ, lá khô phủ đất, rễ, đá tảng lớn phủ rêu, thân đổ làm cầu, dây leo, măng to bằng người. Lá: cụm lá thật (thẻ lá có ảnh trong suốt hoặc mesh lá mảnh), không phiến to. Nắng rọi thành cột xuyên vòm, bụi sáng bay, lá rơi, sương.
3. Đất: vật liệu địa hình tùy biến (`Terrain:SetMaterialSlot`, MaterialVariant), đất ẩm, lá mục, rêu, sỏi, đường mòn lõm; bật cỏ ở mức Cao nếu đẹp và chịu được. Gờ đất, rễ nổi ở viền trảng.
4. Mỗi khu có cảnh nhớ đời: Bìa Rừng qua cổng tre khổng lồ, bản làng nhỏ xíu dưới gốc; Suối có thác, đá, cầu, đom đóm; Rừng Sâu có tượng, miếu cổ bị rễ nuốt, ác mộng bám thân; sân boss trong lòng đấu trường gốc cổ thụ, bậc đá vỡ.
5. Trảng đánh vẫn thoáng 18-28 stud, camera không bị che (cây giữa camera và người thì mờ), rồng cưỡi rộng 12 stud đi lọt đường mòn. Thân tre lớn sát lối đi có va chạm, thân xa thì không.
6. Tốc độ: gộp mesh, dựng theo khoảng cách, bản xa, tối đa 3 ms mỗi khung khi dựng; đứng trong rừng ở mức Cao trung vị dưới 17 ms khi máy vắng. Khối server toàn game dưới 5.000. Thẻ `DBBDecor` và các mức đồ họa vẫn đúng.
7. Ảnh nền trong (lá, dương xỉ, lá khô, vệt nắng) vẽ bằng Python để ở `04-code/art/bamboo/tex/`, khai trong `src/client/ImageIds.luau` (dùng chung với `vfx`, mỗi đội thêm khóa của mình); KHÔNG tự tải lên, báo `main` danh sách khi đẹp. MeshPart có thể dùng `EditableImage` lúc chạy làm bản dự phòng.
TIÊU CHÍ NGHIỆM THU: bamboo, world, congtrinh, yard, quality đạt; ảnh Studio tầm mắt người chơi trước/sau cùng góc: mỗi khu 3 góc, cổng, sân boss, sảnh dưới ánh sáng mới, 4 mức đồ họa. Tự chê ít nhất 3 vòng: người lạ nhìn phải thấy choáng vì độ lớn. Báo cáo đúng mẫu, kèm bảng đo khung hình.

# TIN ĐỘI NÀY ĐÃ GỬI (giữ lời)

main: rung2: ánh sáng mới đã commit ở nhánh b7-rung ("LightRig: mot bo anh sang..."), nhờ chuyển cho vfx, quai2, boss2, hud, luat, canh.
- Số ở src/shared/LightRig.luau, chạy ở src/client/World/LightRig.luau (thay CaveLight, đã gỡ). Không đội nào tự ghi vào Lighting.
- LightingStyle Realistic. Nắng 8:48 sáng, cao 35 độ, hướng tới mặt trời khoảng (0.63, 0.57, 0.52). Brightness: sảnh 2,9; Bìa Rừng 3,3; Suối 2,6; Rừng Sâu 1,9; sân boss 1,7.
- Nền tối hơn bản cũ nên màu tự phát sáng (Neon, LightEmission) trông gắt hơn khoảng 1,3 lần; Bloom ngưỡng 1,5.
- Muốn xem model dưới ánh sáng này trong Blender: sun energy theo Brightness, ambient theo Looks.<khu>.ambient, sương màu .air.
- Chưa nhìn được trong Studio (theo luật mới); sẽ ghi vào CAN-XEM/rung2.md.

# NHẬT KÝ CUỐI (để biết dở ở đâu, không phải lệnh)

Đọc quy ước chung trước.

`DoubleSided` đặt được bằng script và alpha của `SurfaceAppearance` dùng được, nên thẻ lá chỉ cần một mặt. Giờ viết bộ dựng mesh mới.

`geo.py` đã ghi xong. Tiếp theo viết lại các mesh trong `build_bamboo.py` trên bộ dựng này, giữ tên mesh cũ.

`geo.py` đã có. Giờ viết các mesh mới (thân, vòm lá, bụi, dương xỉ, đá, rễ, đấu trường, cổng, miếu) trong một file riêng, giữ tên mesh cũ.