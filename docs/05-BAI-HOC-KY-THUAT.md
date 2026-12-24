# Bài học kỹ thuật (đọc trước khi viết code)

| Chuyện đã xảy ra | Nguyên nhân | Cách làm đúng |
| --- | --- | --- |
| Thân lốc lửa biến mất trong Studio | Client có hạn mức nhỏ cho EditableMesh | Luôn dựng qua `MeshLoader.create`: dựng từng mesh, đóng băng bằng `CreateDataModelContentAsync`, xóa bản nháp |
| Xương lệch chỗ | Gốc MeshPart là tâm hộp bao, không phải gốc Blender | `MeshLoader` tự trừ tâm và đặt PivotOffset. Dùng `PivotTo`. Nếu đổi `Size` thì nhân cả độ lệch ở attribute `Center` |
| Roblox không tự sinh Bone cho mesh dựng lúc chạy | Giới hạn của Roblox | `MeshLoader` tạo Bone bằng tay; chỉ đặt `bone.Transform` |
| Màu Neon cháy trắng | Neon nhân sáng màu đỉnh | Nhân màu với `Common.NEON_DIM = 0.6`, bớt PointLight |
| Server sập ngay khi vào | Script không được ghi `Terrain.Decoration` | Đặt trong `default.project.json` |
| Hiệu ứng "đơ" | Đổi hình 12 lần/giây, trượt khối cứng | Xương + sóng chạy liên tục mỗi khung hình |
| Khung chat Roblox che nút Cài đặt | Góc trái trên là của Roblox | Nút đặt giữa cạnh trái |
| ParticleEmitter, Beam, Trail không nhận ảnh tự vẽ | Chỉ nhận mã asset | Dùng ảnh có sẵn: `rbxasset://textures/particles/{sparkles_main,smoke_main,fire_main,explosion01_implosion_main,explosion01_shockwave_main,explosion01_core_main,explosion01_smoke_main}.dds` |
| Mất dữ liệu khi thử trong Studio | DataStore không chạy với game chưa đăng | Game phải tự chạy tiếp bằng hồ sơ tạm và báo cho người chơi |
| Chơi càng lâu càng lag | Đổi `MeshPart.Size` mỗi khung hình: mỗi cỡ mới Roblox dựng thêm một mesh. Mesh đổi màu của các loài giữ mãi không bỏ | Lửa và vầng chỉ nhấp nhô, xoay; cần đổi cỡ thì qua `SizeLadder` (bậc 4%). Mesh đổi màu qua `LruCache`, giữ 14. Canh: `sim.luau soak`, `run.luau` |
| Vầng hào quang, mặt trống bị đen | Mesh có viền mực bên trong; hơi trong suốt là lộ khối viền đen | Mesh có viền luôn `Transparency = 0`. Canh: `vfx3.luau` "vầng luôn đặc" |
| Cảnh nở bị nhân vật che | Camera quay từ sau lưng người chơi | Camera đứng phía bên kia quả trứng. Canh: `sim.luau real` |
| Màn leo rồng bị thanh nhắc phím che | HUD không biết đang leo | `Hud` ẩn khi `mounting`. Canh: `sim.luau soak` |

## Chạy thử trong Studio bằng computer use
- Mở file: `Ctrl+O`, bấm vào ô tên file, `Ctrl+A`, gõ đường dẫn đầy đủ, `Enter`. Làm từng bước, chụp màn hình giữa các bước.
- `F5` chạy, `Shift+F5` dừng. Giữ phím thì mỗi lệnh `hold_key` chỉ một phím.
- Đôi khi phải gọi mở Roblox Studio lần nữa để cửa sổ lên trước.
- **Bấm chuột từ xa đôi khi không tới được game** (con trỏ trong game đứng yên dù chuột đã đi). Trước khi kết luận nút hỏng, bấm thử một nút đối chứng, rồi thử bằng phím: N về tổ, B Sổ Tay.
- Dán lệnh vào Command bar thì Studio hỏi "I trust this code": bấm hủy, đừng tự vượt qua.
- Phím thử chỉ có trong Studio: xem dòng nhắc cuối màn hình.
- File chép về máy Dương tối đa 25 MB mỗi file.

## Trước khi phát hành
- Bật **Allow Mesh / Image APIs** trong Experience Settings > Security.
- Bật **Enable Studio Access to API Services** để thử DataStore trong Studio (sau khi đăng riêng tư).
- Người dưới 16 tuổi chưa vào được game mới. Điều kiện nằm ở mục 10 của catalog.
