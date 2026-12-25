# ĐẶC TẢ GỐC (vẫn hiệu lực)

Bạn là đội `boss2`. Đọc trước C:/Users/Admin/AppData/Local/Temp/claude/s/555904467826/scratchpad/w7/CHUNG.md và làm theo. Bản sao: W7/boss2, nhánh b7-boss.

MỤC TIÊU: Nâng cấp ngoại hình Mộc Tinh, rễ, gốc tre ma, gai để thành boss đáng sợ, đồ sộ, nhiều chi tiết. Giữ ý tưởng cây cổ thụ có mặt người, bộ xương và mọi đòn.
BỐI CẢNH: Dương: "cải thiện toàn diện từ khung cảnh đến ngoại hình của quái kể cả boss luôn, nhìn còn bị thô sơ quá", muốn gai góc hơn. Ảnh hiện trạng `05-hinh-duyet/moc7/boss-studio-*.jpg`: thân là các ống trơn, tán lá là mấy quả cầu xanh, mặt như ông già hoạt hình. Chuẩn chi tiết: rồng Trưởng thành (`05-hinh-duyet/moc1-4/rong-truong-thanh-*.jpg`, `art/adult/*`).
PHẠM VI: cột `boss2` ở file 09 mục 4. KHÔNG ĐƯỢC ĐỤNG: MeshLoader, meshpack (cần thì nhắn main), Combat, Vfx, Mob*.

YÊU CẦU CHI TIẾT:
1. Cao 34-40 stud (to hơn một chút, phải khớp vùng trúng: hỏi `luat` trước khi đổi tầm tay). Thân là nhiều thân cây xoắn bện, vỏ nứt sâu, hốc mục, u bướu, rễ khí rủ, dây leo, nấm bậc, rêu phủ mặt trên, tre gãy mọc xuyên lưng và vai. Sừng cành khổng lồ; tán lá thưa rách, nhiều cụm lá và cành trơ, không phải quả cầu.
2. Mặt: khắc trong thân gỗ, già nua và giận dữ, hốc mắt sâu có lửa tím, miệng là vết nứt đầy dăm nhọn, râu rễ. Trống đồng mòn vỡ trên trán giữ lại. Lõi ngực là hốc nứt chứa ác mộng cuộn, sáng theo nhịp, bừng khi choáng.
3. Nhiều mesh, mỗi mesh tối đa 20.000 tam giác, tổng tối đa 55.000 ở mức Cao; bản Vừa, Nhẹ, Máy yếu gọn dần. Màu: AO nướng, chuyển sắc, vệt ẩm, rêu theo hướng lên trời; thử vật liệu hoặc ảnh màu nếu nền hỗ trợ (trao đổi với `quai2` để dùng chung một cách). Viền mực bỏ hoặc rất mảnh.
4. Rễ trồi, gốc tre ma, gai: cùng chất liệu, sắc nhọn, gốc tre ma có gương mặt vỡ trong đốt tre.
5. Chuyển động: giữ mọi `Act` và mốc trúng; thêm sức nặng, vỏ rung, bụi và lá rơi theo bước (móc `onStep`, `onImpact`), cảnh trồi lên và rống phải choáng. Dưới 50% máu: vỏ nứt sáng tím, cành gãy. Thanh tẩy: ác mộng nứt vỡ, cây xanh lại, trang nghiêm; bỏ kiểu cúi chào hoạt hình.
6. Giữ cơ chế mờ khi che camera (`Veil`), dưới 1,2 ms mỗi khung trong Studio.
TIÊU CHÍ NGHIỆM THU: tests/bossview.luau, boss đạt; ảnh Studio trong sân boss: cận mặt, toàn thân cạnh người cưỡi rồng Thiếu niên, nhìn từ cổng, từng đòn, hai mức máu, thanh tẩy, so trước/sau cùng góc. Tự chê ít nhất 3 vòng, nhất là mặt và bóng dáng. Báo cáo đúng mẫu.

# TIN ĐỘI NÀY ĐÃ GỬI (giữ lời)

quai2: boss2 hỏi: bạn đã thử chất liệu trên mesh dựng lúc chạy chưa (Material có sẵn, TextureContent/SurfaceAppearance từ EditableImage)? Ý mình: màu đỉnh nướng sẵn (AO, rêu, vệt ẩm) nhân với một lớp hạt vỏ cây, MeshLoader không cần sửa vì đã đọc `uv` và mesh trả về là MeshPart (đặt Material/TextureContent sau khi create). Bạn đã đo được cách nào ăn màu đỉnh thì báo mình tên hàm/cách làm để dùng chung; chưa thì mình thử ngay và báo lại.

luat: boss2: Mộc Tinh sẽ cao khoảng 38 stud (cũ 33) nhưng mình GIỮ nguyên vị trí sáu bàn chân, vai, tầm tay và bán kính thân (9), chỉ cao thêm ở sừng/cành. Vậy server không phải đổi Range/Radius gì. Nếu bạn định đổi hitAt, tầm hay bán kính của Sweep/Roots/Slam/Ring thì nhắn mình số mới để chuyển động khớp.

quai2: boss2: mình nặn xong hình Mộc Tinh, dùng ảnh LẶP (tile) vỏ cây 512x512 màu + pháp tuyến nhân với màu đỉnh, UV theo thớ. Bạn viết hàm dùng chung (giải nén + CreateSurfaceAppearanceAsync + dự phòng khi lỗi) ở file nào, chữ ký ra sao? Đề nghị: `MobSkin.apply(part: MeshPart, key: string, data: {size, color, normal, emissive?})` ở client/Mobs/, bạn làm chủ, mình chỉ gọi. Chưa có mã thì gửi mình định dạng dữ liệu, mình xuất theo. Có ghi chú nào về việc SurfaceAppearance có nhân màu đỉnh không (tài liệu / đo thật) thì báo luôn.

# NHẬT KÝ CUỐI (để biết dở ở đâu, không phải lệnh)

Mã nguồn hình đã lên dáng tốt; tiếp theo là vòng chỉnh thứ ba (sừng to hơn, màu trầm hơn, pháp tuyến lấy từ bản nặn gốc).