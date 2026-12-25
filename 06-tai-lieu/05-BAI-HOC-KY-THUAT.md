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
| Khung 3D trắng xóa, tưởng rồng biến mất | Cửa sổ Studio bị THU NHỎ. Chỉ bị che thì vẫn vẽ 60 khung/giây | Để Studio nằm dưới cùng, không thu nhỏ, không đưa lên trước: `tools-py/chupnen.py`. Game tự tắt tiếng khi mất tiêu điểm |
| `sim` hỏng trên máy này | Lune 0.11.1 không gán được `nil` cho thuộc tính Instance | Dùng đúng `04-code/tools/lune.exe` 0.11.2 |
| File ogg chỉ dài 4 KB | libsndfile trên Windows tràn ngăn xếp khi ghi cả bài một lần | Ghi từng khối 8.192 mẫu |
| Sân nhìn từ dưới đất đầy mảng trắng nhọn | Phù điêu mặt trống màu kem quá tương phản với nền đồng khi nhìn xiên | Nhuộm phù điêu màu đồng (`tint` ở SceneList). Xem tay |
| Mái vàng ngả xanh | Vàng chanh cộng PointLight màu hệ | Dùng vàng ấm; đèn nhà luôn màu ấm, màu hệ chỉ ở vòng ổ ấp và cờ |
| Boss, Tre Trăm Đốt bít kín màn hình | Quái to chen giữa camera và người, hoặc camera lọt vào thân | `Mobs/Veil`: thân trong 75%, viền và lớp phụ dời ra sau camera. Canh: `bossview` mục 7, `mobs` |
| Quái có thanh máu, ăn đòn nhưng không thấy hình | Con lấy lại từ kho của `MobView` vẫn giữ `purifyT` của lần tan trước nên trong suốt mãi | `MobAnimator:SetState` rời `Purify` thì xóa. Canh: `mobs.luau` "lấy lại từ kho sau khi tan" |
| Rồng mới nở vừa chọn làm chính đã cấp 10 | Luật cũ: lần đầu làm chính thì được nửa cấp con cũ | Dương bỏ luật này 25/12/2026: rồng mới luôn từ cấp 1. Canh: `combat` "đổi rồng chính" |
| Bước học "Dùng Hợp Hơi một lần" bấm không ra | Máy người chơi tự khóa vì chưa có rồng phụ, dù server cho mượn | `Predict.borrowing`. Canh: `sim` "mượn rồng phụ" |
| `Remotes.get("BreathAim")` báo remote không tồn tại | `Remotes.get` chỉ trả RemoteEvent; bốn kênh không tin cậy có danh sách riêng | Dùng `Remotes.unreliable(tên)` cho `BreathAim, BreathAims, Hits, MobMove` |
| Tiếng trúng đòn trễ 90-170 ms so với hình | Roblox đọc dần file dài: nhảy tới giữa gói 199 giây mất khoảng 120 ms, file 10 giây chỉ khoảng 25 ms | Tiếng phải kêu tức thì để ở file dưới 10 giây (`goi-nhanh-N.ogg`), nạp trước. Canh: `audio.luau` |
| Khung trên HUD bị phóng sai cỡ | Một khung chỉ ăn MỘT `UIScale`; cái thứ hai bị bỏ qua hoặc đè cái đầu | Mỗi khung một `UIScale`, hiệu ứng nảy đổi trên chính cái đó. Canh: `ui.luau` |
| Nút, thanh máu nằm dưới thanh Roblox hoặc tai thỏ | Tính bố cục theo cả màn hình | HUD tính theo vùng còn lại sau thanh Roblox (`Ui/Screen`, `Ui/Layout`). Canh: `ui.luau` 5 cỡ máy |
| `Stats.InstanceCount` báo dư 57 nghìn vật | Số đó đếm cả đồ của Studio và lõi Roblox | Đếm vật trong cảnh của mình (`Perf`), so trước và sau ở cùng một chỗ |
| Vừa vào game đã bị tự hạ mức đồ họa | `Quality/Auto` đo đúng lúc đang tải cảnh | Chờ `Scenery.settled()` rồi mới đo. Canh: `quality.luau` |
| Bài kiểm có lỗi mà vẫn báo đạt | Bài in LỖI nhưng thoát mã 0 | Bài kiểm phải `error` khi có lỗi; điều phối xem mã thoát và dòng LỖI |
| Chuột chưa chỉ vào quái nào thì chiêu bay ra khoảng không | Ngắm theo con trỏ tuyệt đối | Con trỏ không gần con nào thì khóa con gần nhất trước mặt (`Combat/Aim`). Canh: `clientcombat` |
| Hào quang hoặc hiệu ứng trung tâm che mất quái | Quá nhiều lớp, sáng phẳng | Mỗi hiệu ứng một ý chính, vào nhanh tan nhanh, đèn dịu. Tâm sáng dừng ở ngưỡng còn thấy mặt quái |
| Dựng lại mesh trên Windows thì git báo đổi hàng loạt | `meshpack.py` ghi CRLF, kho dùng LF | So bằng `git diff --ignore-space-at-eol`; đổi thật mới giữ, đưa về LF trước khi commit |
| Chạy lại `art/world/tools/bake.luau` ra chỗ rải khác | Bản đồ đã đổi sau lần nướng cuối | `WorldScatter` là bản chốt, chỉ còn đồ trong Động Ngọc. Chạy lại thì phải xem lại hang trong Studio |
| Mục Cài đặt bấm được mà không có tác dụng (7 mục, kể cả đổi phím Cưỡi, Về tổ, Sổ Tay) | Có trong bảng và Spec nhưng không ai đọc, hoặc đọc rồi so sai kiểu | Thêm khóa thì phải có nơi đọc. Canh: `quality.luau` "mỗi khóa trong Spec", "mỗi dòng đổi phím"; hai đầu remote: `ui.luau` |
| Đảo trục dọc rồi camera kẹt ở góc ngẩng hết cỡ | Roblox kẹp góc 80 độ trước khi ta đảo, nên chạm kẹp là không còn độ lệch để quay về | Tự kẹp ở 74 độ khi đảo. Canh: `ride.luau` "chạm hết cỡ vẫn quay về được" |
| Rồng đánh trúng quái trước khi quái hiện ra | Ba lỗi chồng nhau: client khóa và hiện số cho cả con chưa dựng xong hình; quái trồi 0,9 giây mà server cho ăn đòn từ 0,5 giây; con lấy từ kho bị vô hình (`quai2` sửa trong `MobAnimator`) | `Info.shown` của `MobView` là điều kiện khóa, đoán trúng, hiện số. Server miễn thương khi `Spawn` (1,2 giây). Dựng con gần nhất trước, dựng sẵn mọi màu. Canh: `combat` "đang trồi từ đất", `sim` "chỉ khóa con đã hiện hình" |
| Bấm nhả nút phun liên tục ra nhiều sát thương hơn giữ | Nhịp đầu ra ngay lúc bấm, còn thời gian nghỉ lại tính theo giây giữ | Nghỉ tính theo số nhịp đã ra. Canh: `combat` "bấm nhả kiểu gì" |
| Bỏ lướt rồi thì Quật Cành và vòng gai không né nổi | Vệt báo ngắn hơn quãng phải chạy | Mỗi đòn mới phải qua bài hình học trong `balance` (16 stud/giây, phản xạ 0,3 giây) |

## Chạy thử trong Studio
- Mở, chụp, đóng ngầm: `00-BAT-DAU-TAI-DAY.md` mục Môi trường. Cấm chuột và phím thật của Windows, cấm đưa Studio lên trước.
- Bấm phím trong game bằng `user_keyboard_input` của MCP. Đi nhanh tới chỗ cần thử bằng phím thử (bảng ở `README.md`).
- Trước khi kết luận nút hỏng, thử một nút đối chứng, rồi thử bằng phím: N về tổ, B Sổ Tay.
- So trước và sau: cùng chỗ đứng, cùng góc, đếm vật từng thư mục trong Workspace.
- Dán lệnh vào Command bar thì Studio hỏi "I trust this code": bấm hủy, đừng tự vượt qua.
- File chép về máy Dương tối đa 25 MB mỗi file.

## Trước khi phát hành
- Bật **Allow Mesh / Image APIs** trong Experience Settings > Security.
- Bật **Enable Studio Access to API Services** để thử DataStore trong Studio (sau khi đăng riêng tư).
- Người dưới 16 tuổi chưa vào được game mới. Điều kiện nằm ở mục 10 của catalog.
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
| Khung 3D trắng xóa, tưởng rồng biến mất | Cửa sổ Studio bị THU NHỎ. Chỉ bị che thì vẫn vẽ 60 khung/giây | Để Studio nằm dưới cùng, không thu nhỏ, không đưa lên trước: `tools-py/chupnen.py`. Game tự tắt tiếng khi mất tiêu điểm |
| `sim` hỏng trên máy này | Lune 0.11.1 không gán được `nil` cho thuộc tính Instance | Dùng đúng `04-code/tools/lune.exe` 0.11.2 |
| File ogg chỉ dài 4 KB | libsndfile trên Windows tràn ngăn xếp khi ghi cả bài một lần | Ghi từng khối 8.192 mẫu |
| Sân nhìn từ dưới đất đầy mảng trắng nhọn | Phù điêu mặt trống màu kem quá tương phản với nền đồng khi nhìn xiên | Nhuộm phù điêu màu đồng (`tint` ở SceneList). Xem tay |
| Mái vàng ngả xanh | Vàng chanh cộng PointLight màu hệ | Dùng vàng ấm; đèn nhà luôn màu ấm, màu hệ chỉ ở vòng ổ ấp và cờ |
| Boss, Tre Trăm Đốt bít kín màn hình | Quái to chen giữa camera và người, hoặc camera lọt vào thân | `Mobs/Veil`: thân trong 75%, viền và lớp phụ dời ra sau camera. Canh: `bossview` mục 7, `mobs` |
| Rồng mới nở vừa chọn làm chính đã cấp 10 | Luật cũ: lần đầu làm chính thì được nửa cấp con cũ | Dương bỏ luật này 25/12/2026: rồng mới luôn từ cấp 1. Canh: `combat` "đổi rồng chính" |
| Bước học "Dùng Hợp Hơi một lần" bấm không ra | Máy người chơi tự khóa vì chưa có rồng phụ, dù server cho mượn | `Predict.borrowing`. Canh: `sim` "mượn rồng phụ" |
| `Remotes.get("BreathAim")` báo remote không tồn tại | `Remotes.get` chỉ trả RemoteEvent; bốn kênh không tin cậy có danh sách riêng | Dùng `Remotes.unreliable(tên)` cho `BreathAim, BreathAims, Hits, MobMove` |
| Tiếng trúng đòn trễ 90-170 ms so với hình | Roblox đọc dần file dài: nhảy tới giữa gói 199 giây mất khoảng 120 ms, file 10 giây chỉ khoảng 25 ms | Tiếng phải kêu tức thì để ở file dưới 10 giây (`goi-nhanh-N.ogg`), nạp trước. Canh: `audio.luau` |
| Khung trên HUD bị phóng sai cỡ | Một khung chỉ ăn MỘT `UIScale`; cái thứ hai bị bỏ qua hoặc đè cái đầu | Mỗi khung một `UIScale`, hiệu ứng nảy đổi trên chính cái đó. Canh: `ui.luau` |
| Nút, thanh máu nằm dưới thanh Roblox hoặc tai thỏ | Tính bố cục theo cả màn hình | HUD tính theo vùng còn lại sau thanh Roblox (`Ui/Screen`, `Ui/Layout`). Canh: `ui.luau` 5 cỡ máy |
| `Stats.InstanceCount` báo dư 57 nghìn vật | Số đó đếm cả đồ của Studio và lõi Roblox | Đếm vật trong cảnh của mình (`Perf`), so trước và sau ở cùng một chỗ |
| Vừa vào game đã bị tự hạ mức đồ họa | `Quality/Auto` đo đúng lúc đang tải cảnh | Chờ `Scenery.settled()` rồi mới đo. Canh: `quality.luau` |
| Bài kiểm có lỗi mà vẫn báo đạt | Bài in LỖI nhưng thoát mã 0 | Bài kiểm phải `error` khi có lỗi; điều phối xem mã thoát và dòng LỖI |
| Chuột chưa chỉ vào quái nào thì chiêu bay ra khoảng không | Ngắm theo con trỏ tuyệt đối | Con trỏ không gần con nào thì khóa con gần nhất trước mặt (`Combat/Aim`). Canh: `clientcombat` |
| Hào quang hoặc hiệu ứng trung tâm che mất quái | Quá nhiều lớp, sáng phẳng | Mỗi hiệu ứng một ý chính, vào nhanh tan nhanh, đèn dịu. Tâm sáng dừng ở ngưỡng còn thấy mặt quái |
| Dựng lại mesh trên Windows thì git báo đổi hàng loạt | `meshpack.py` ghi CRLF, kho dùng LF | So bằng `git diff --ignore-space-at-eol`; đổi thật mới giữ, đưa về LF trước khi commit |
| Chạy lại `art/world/tools/bake.luau` ra chỗ rải khác | Bản đồ đã đổi sau lần nướng cuối | `WorldScatter` là bản chốt, chỉ còn đồ trong Động Ngọc. Chạy lại thì phải xem lại hang trong Studio |
| Mục Cài đặt bấm được mà không có tác dụng (7 mục, kể cả đổi phím Cưỡi, Về tổ, Sổ Tay) | Có trong bảng và Spec nhưng không ai đọc, hoặc đọc rồi so sai kiểu | Thêm khóa thì phải có nơi đọc. Canh: `quality.luau` "mỗi khóa trong Spec", "mỗi dòng đổi phím"; hai đầu remote: `ui.luau` |
| Đảo trục dọc rồi camera kẹt ở góc ngẩng hết cỡ | Roblox kẹp góc 80 độ trước khi ta đảo, nên chạm kẹp là không còn độ lệch để quay về | Tự kẹp ở 74 độ khi đảo. Canh: `ride.luau` "chạm hết cỡ vẫn quay về được" |
| Chiêu "như hình biết bay" | Mesh phẳng viền mực trượt trong không gian | Mọi hiệu ứng dựng bằng hạt và dải sáng qua `Vfx/Soft`; mesh chỉ cho vật rắn (băng, vỏ trứng). Canh: `vfx3.luau` "mesh VFX chỉ còn băng và vỏ trứng" |
| Bắn hạt ở nhiều chỗ trong cùng một khung bằng một ParticleEmitter | Engine có thể chỉ đọc chỗ đứng của vòi một lần mỗi khung, cả chùm dồn về chỗ cuối | `Soft.emit` tự lấy vòi khác cho mỗi chỗ. Canh: `fakeblox` báo lỗi ngay khi một vòi bắn hai chỗ |
| Dải Beam cụt đầu dù đã đặt độ trong giảm dần | Độ trong chỉ đổi ở mép từng đốt, `Segments = 1` thì mất mốc giữa | Dải có đầu tan thì `Segments` từ 10 trở lên (`Soft.beam` tự lo) |
| Không mở được Studio để xem hiệu ứng | Studio đăng xuất | `art/vfx/hat_sim.luau` và `hat_ve.py` chạy module thật rồi vẽ ra ảnh. Không thay được Studio ở độ sáng, chiều ảnh Beam, tốc độ |

## Chạy thử trong Studio
- Mở, chụp, đóng ngầm: `00-BAT-DAU-TAI-DAY.md` mục Môi trường. Cấm chuột và phím thật của Windows, cấm đưa Studio lên trước.
- Bấm phím trong game bằng `user_keyboard_input` của MCP. Đi nhanh tới chỗ cần thử bằng phím thử (bảng ở `README.md`).
- Trước khi kết luận nút hỏng, thử một nút đối chứng, rồi thử bằng phím: N về tổ, B Sổ Tay.
- So trước và sau: cùng chỗ đứng, cùng góc, đếm vật từng thư mục trong Workspace.
- Dán lệnh vào Command bar thì Studio hỏi "I trust this code": bấm hủy, đừng tự vượt qua.
- File chép về máy Dương tối đa 25 MB mỗi file.

## Trước khi phát hành
- Bật **Allow Mesh / Image APIs** trong Experience Settings > Security.
- Bật **Enable Studio Access to API Services** để thử DataStore trong Studio (sau khi đăng riêng tư).
- Người dưới 16 tuổi chưa vào được game mới. Điều kiện nằm ở mục 10 của catalog.

## Hiệu ứng hạt (đo trong Studio 25/12)
- Beam cho trục DỌC của ảnh chạy theo chiều dài tia. Ảnh chưa vào bộ nhớ hình thì Beam hiện ô trắng đặc: `Soft.hold` vẽ chấm li ti trước ống kính để nạp trước.
- `PreloadAsync` cho ảnh phải truyền ImageLabel, truyền chuỗi luôn báo Failure.
- Trần hạt phải tách sổ chiêu và sổ hiệu ứng phụ, nếu không hạ cả đàn quái là chiêu đang tung mất hình.
- Máy mở nhiều Studio thì game tự hạ mức chất lượng: ghim mức Cao trước khi chụp, đo.
