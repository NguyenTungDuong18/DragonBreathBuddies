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
| Lõi trứng trồi lên đỉnh, nhà và cây lơ lửng, vành trống văng ra ngoài | Mesh KHÔNG xương được vẽ quanh tọa độ gốc, không tự dời về tâm hộp bao | `MeshLoader` trừ tâm khỏi đỉnh lúc dựng. Không bù tọa độ bằng tay. Canh: `species.luau` "gốc model nằm đúng cf" |
| Tụt còn khoảng 35 FPS khi có rồng Trưởng thành hệ Lửa | 4 lưỡi lửa của hào quang đổi `MeshPart.Size` mỗi khung | Co giãn bằng xương hoặc độ trong. Tráo sẵn nhiều bản khác cỡ cũng chậm y vậy. Canh: `vfx3.luau` "không đổi Size" |
| Phun hơi giữa bầy quái tụt còn khoảng 30 ms một khung dù script chỉ 2 ms | Một mảnh có xương ẩn hoặc hiện (Transparency chạm hoặc rời 0, 1), đổi Size, đổi Parent, hay Part mang Beam/Trail được gắn/gỡ: Roblox dựng lại cả cụm mesh có xương, gồm cả quái (MicroProfiler: `FastCluster::updateGeometry`, 1-7 ms mỗi lần) | Giấu mảnh bằng cách dời tới `Common.hidden()` (sau camera) mỗi khung, mờ thì dừng ở 0,02-0,98, Beam thì tắt `Enabled`. Canh: `perf_fx.luau` |
| Mép hiệu ứng vẫn cứng dù đã đặt alpha theo đỉnh | Roblox không vẽ alpha đỉnh của MeshPart | Làm mềm bằng Beam, ParticleEmitter; mesh chỉ để làm nét khắc mảnh |
| Người cưỡi rung | Dáng người tính theo vị trí vật lý 60 Hz cộng đoán trước, rồng tính theo khung hình | Màn leo đặt thẳng CFrame nhân vật mỗi khung với vận tốc 0. Canh: `ride.luau` gia tốc chỗ nối |
| Camera nhảy khi lên rồng | Đặt `CameraMinZoomDistance` một phát, xoay một lượng cố định mỗi khung | Tăng dần theo giây, đi theo quỹ đạo quanh điểm ngắm |
| Tấm đá phẳng treo giữa trời | Gộp nhiều cột đá, giá trị "trên đỉnh cột" bị cộng dồn | Bỏ qua cột mà điểm nằm trên đỉnh. Canh: `world.luau` |
| Mặt trống bị sọc và chớp | Các lớp cách nhau dưới 0,06 stud | Mỗi lớp cách 0,1. Đổi độ cao phải đổi cùng lúc YardBuilder, SceneList, chỗ xuất phát |
| Khung 3D trắng xóa, tưởng rồng biến mất | Cửa sổ Studio bị che hoặc mất tiêu điểm | Đưa cửa sổ lên trước. Game cũng tự tắt tiếng khi mất tiêu điểm |
| `sim` hỏng trên máy này | Lune 0.11.1 không gán được `nil` cho thuộc tính Instance | Dùng đúng `04-code/tools/lune.exe` 0.11.2 |
| File ogg chỉ dài 4 KB | libsndfile trên Windows tràn ngăn xếp khi ghi cả bài một lần | Ghi từng khối 8.192 mẫu |
| Sân nhìn từ dưới đất đầy mảng trắng nhọn | Phù điêu mặt trống màu kem quá tương phản với nền đồng khi nhìn xiên | Nhuộm phù điêu màu đồng (`tint` ở SceneList). Xem tay |
| Mái vàng ngả xanh | Vàng chanh cộng PointLight màu hệ | Dùng vàng ấm; đèn nhà luôn màu ấm, màu hệ chỉ ở vòng ổ ấp và cờ |
| Boss, Tre Trăm Đốt bít kín màn hình | Quái to chen giữa camera và người, hoặc camera lọt vào thân | `Mobs/Veil`: thân trong 75%, viền và lớp phụ dời ra sau camera. Canh: `bossview` mục 7, `mobs` |
| Rồng mới nở vừa chọn làm chính đã cấp 10 | Luật cũ: lần đầu làm chính thì được nửa cấp con cũ | Dương bỏ luật này 25/12/2026: rồng mới luôn từ cấp 1. Canh: `combat` "đổi rồng chính" |
| Bước học "Dùng Hợp Hơi một lần" bấm không ra | Máy người chơi tự khóa vì chưa có rồng phụ, dù server cho mượn | `Predict.borrowing`. Canh: `sim` "mượn rồng phụ" |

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
