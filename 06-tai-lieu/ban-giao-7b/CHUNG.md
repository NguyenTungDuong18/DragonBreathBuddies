# Luật chung ca tối 25/12 (thay bản cũ)
W7 = C:/Users/Admin/AppData/Local/Temp/claude/s/555904467826/scratchpad/w7. Bản sao của bạn: W7/<đội>, đã ghép mọi nhánh (b7-ghep 151d4ca). Main repo: C:/Users/Admin/source/DragonBreathBuddies, chỉ điều phối ghi vào đó.

ĐỌC TRƯỚC, trong bản sao: `06-tai-lieu/10-CUA-KIEM-THU-VA-MY-THUAT.md` (THẮNG MỌI FILE), `09-HUONG-MOI-MOC-7B.md`, `05-BAI-HOC-KY-THUAT.md`, phần mã của `03-QUY-UOC.md`; `04-BAN-DO-CODE.md` khi tìm file.

## Hướng của Dương, đọc kỹ
"Rồng là high poly còn cảnh vật là low poly, bị lệch. Nâng công trình lên high poly, to bự hùng vĩ, nhưng giảm số lượng khoảng 40%. Quá nhiều tre làm lag: giảm số lượng, tăng chất lượng. Cái gì gom lại được thì gom thành 1. Map bự, vật khổng lồ kiểu Blox Fruits." Tham khảo cỡ và độ hoành tráng, KHÔNG chép tạo hình. Rồng giữ nguyên.

## Số đo thật trong Studio (mức Cao, đứng ở cổng khu, nặng nhất trong 4 hướng)
| Khu | Mốc 7: khối rừng / tam giác / 5% chậm | Bản ghép: khối / tam giác / 5% chậm |
| Sảnh | 52 / 544k / 18,4 ms, 731 lệnh | 108 / 556k / 18,5 ms |
| Bìa Rừng | 400 / 611k / 18,1 | 1447 / 1027k / 26,4 |
| Suối | 705 / 748k / 18,8 | 2216 / 1251k / 48,2 |
| Rừng Sâu | 815 / 846k / 18,5 | 2441 / 1280k / 25,5 |
| Sân boss | 582 / 838k / 18,3 | 2016 / 1215k / 21,7 |
Khối theo nhóm: DBBWorld 1713 (ToRong 910 trong đó 501 vô hình, CongTrinh 259, LangChai 113, RuongBacThang 64, DaBien 44, CauDongNgoc 30), DBBScenery 349 (TreeB 137, TreeA 54), TerraceDress 256, DBBYard 247, Ambience 28. Rừng Sâu: lá rời 738, Old 228, Tall 212, Wall 211, Fern 140, Rock 72, Grass 66, Bush 65.

## Bài học Studio mới (đo hôm nay)
- `CreateSurfaceAppearanceAsync` chỉ nhận nội dung từ `EditableImage`. KHÔNG nhận bản đóng băng của `CreateDataModelContentAsync`, KHÔNG nhận `Content.fromUri`. Đã sửa ở MobSkin, LeafSkin.
- (ĐÃ SAI, xem mục "ẢNH TRÊN MESH" cuối file) Gán ColorMap lúc chạy chỉ được trong execute_luau, script của game không được.
- Ảnh chưa tải được (chờ Dương mở quyền). Ảnh mới cần tải: PNG tối đa 1024, gộp atlas, đặt ở `W7/cho-tai/<Khoa>.png`, khai khóa rỗng trong `ImageIds.luau`, báo trong báo cáo. Không tự tải.
- Dịch chuyển nhân vật khi thử: `require(game.ReplicatedStorage.DBB.Remotes).get("Travel"):FireServer("Plaza"|"BiaRung"|"SuoiDomDom"|"RungSau"|"SanMocTinh")` ở client. Đặt CFrame bị server kéo về. Vào game phải bấm chọn trứng trước.
- Đo: `04-code/tools-py/do.luau`. Số ms chỉ đáng tin khi máy vắng, nên đội dùng SỐ KHỐI, TAM GIÁC, LỆNH VẼ; điều phối đo ms.

## Studio
- `python W7/studio.py mo W7/<đội>/xem-<đội>.rbxlx | chup PID file.png | dong PID`. Mỗi đội TỐI ĐA MỘT cửa sổ, mở một lần rồi giữ. Đổi mã: `tools/rojo.exe build` ra tên mới `xem-<đội>N.rbxlx`, `dong` cửa sổ của mình rồi `mo` lại, gom nhiều thay đổi một lần. `close_place` hay kẹt ở hộp hỏi lưu, đừng dùng.
- Màn trắng nghĩa là cửa sổ bị thu nhỏ: đóng cửa sổ CỦA MÌNH rồi mở lại.
- Công cụ báo đủ cửa sổ hoặc thiếu RAM thì làm việc khác, thử lại sau. Xem xong lâu không dùng thì đóng để nhường.
- Cấm: đẩy, dời, thu nhỏ, giành tiêu điểm; phím chuột thật; động vào cửa sổ không phải của mình (nhất là `Moc7-DragonBreathBuddies.rbxlx` của Dương, `xem-ghep*` của điều phối); lưu, publish, đăng nhập, đổi quyền.
- `list_roblox_studios` mỗi lần đều có nhiều cửa sổ: chọn đúng tên file của mình.

## Cách làm
1. Chỉ sửa file mình làm chủ. Cần đội khác đổi thì SendMessage (tên đội: rung3, canh1, canh2, quai3, boss3, vfx2, am2) hoặc `main`. Không merge main, không push, không tải gì từ mạng về, không giao việc cho agent khác.
2. NÂNG CẤP trên thứ đang có, không đập đi làm lại. Hình hiện tại đã đẹp: giữ cái đẹp, làm nó gọn lại.
3. Commit sau mỗi phần chạy được, thông điệp không dấu, kết bằng `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>`.
4. Test: `bash W7/chay.sh <04-code của bạn> 3` chạy song song, nên chạy nền. Lune hoặc Blender: tối đa một Blender mỗi đội. Script đo xong trong khoảng 1 phút.
5. Sửa lỗi thì có bài canh hỏng với mã cũ. Đổi điều kiện bài kiểm thì ghi lý do. Mã gọn, gỡ mã chết, dọn file tạm của mình.
6. Đi qua các cửa 1-6 của file 10. BẠN KHÔNG ĐƯỢC TỰ GHI ĐẠT. Báo cáo gồm bảng: từng món, từng cửa, bằng chứng (đường dẫn ảnh Studio, số đo), điểm tự chấm, 3 chỗ còn kém. Cửa chưa kiểm ghi CHỜ. Ảnh Studio ở `05-hinh-duyet/moc7b/<đội>-*.jpg`, rộng tối đa 1600, không chụp né chỗ xấu.
7. Hạn mức có thể hết bất cứ lúc nào: ghi `W7/CAN-XEM/<đội>.md` việc còn lại sau mỗi chặng.

## CẬP NHẬT 21:30: cửa sổ Studio bị thu nhỏ
Mọi cửa sổ đang thu nhỏ nên khung 3D trắng. KHÔNG tự bung, KHÔNG dùng chupnen.py, KHÔNG đóng mở lại liên tục. Điều phối đang nhờ Dương bung. Trong lúc chờ: làm mã, Blender, test, và những phép đo không cần khung 3D (đếm khối, Output, IsLoaded). Thử `screen_capture` lại khoảng 10 phút một lần giữa các việc, không chạy vòng lặp canh.
- RAM chỉ còn khoảng 3,5 GB. Đội nào sắp làm Blender hoặc mã lâu thì `dong` cửa sổ của mình ngay để nhường; quay lại mở khi tới lượt xem hình. Trần chung nay là 6 cửa sổ, RAM trống từ 6 GB mới được mở.

## BÀI HỌC STUDIO (canh1 tìm, 21:20)
- SurfaceAppearance CÓ ColorMap thì MÀU ĐỈNH MẤT HẲN (mọi AlphaMode): mesh tô màu đỉnh sẽ trắng toát. Muốn giữ màu đỉnh: skin chỉ có NormalMap/RoughnessMap, KHÔNG ColorMap; hoặc không skin mà dùng `Material` (Slate, Wood...) rất đẹp.
- Mesh cần ColorMap (lá, vỏ tre, da quái, boss) thì mọi sắc độ, bóng khe phải nằm trong ẢNH; chỉ nhuộm được bằng `SurfaceAppearance.Color`.
- UnionAsync gộp khối va chạm trên server chạy được, va chạm khớp.
- Mã ảnh đã tải: W7/MA-ANH.md. ImageIds.luau chỉ vfx2 điền khóa Vfx*, rung3 điền khóa rừng; đội khác chỉ thêm khóa của mình.

## Dương cho tải tối đa 80 ảnh (đã dùng 20, còn 60)
Hạn mỗi đội: rung3 8, canh1 10, canh2 8, quai3 12, boss3 8, vfx2 6, để dành 8 (icon giao diện, sửa lại). Mỗi lần vẽ lại cũng tính một ảnh, nên chỉ nộp bản đã chốt, gộp atlas. Đặt PNG (tối đa 1024) vào W7/cho-tai/<Khoa>.png rồi báo `main`; điều phối tải và trả mã ở MA-ANH.md. Ảnh tự vẽ, không lấy của ai.
- Beam: trục DỌC (chiều cao) của ảnh chạy theo chiều dài tia. Ảnh cho Beam phải vẽ dọc.
- Ảnh TẢI LÊN chưa nạp xong hoặc hỏng: mesh có ColorMap hiện thành khối xanh xám nhạt (quai3 thử). Vì vậy: nạp trước bằng ContentProvider:PreloadAsync, chỉ gắn SurfaceAppearance khi ảnh đã tải; trước đó dùng màu đỉnh hoặc bản nhúng. Áp dụng cho rừng, quái, boss, công trình.
- Trước khi nộp ảnh: không chừa vùng trắng/trống trong atlas (mip kéo viền), nới mép đảo từ 8 điểm ảnh, đã thử trên mesh trong Studio bằng EditableImage. Thiếu một trong ba thì điều phối trả lại.
- Lượt Studio: mỗi cửa sổ tốn khoảng 3,2 GB. Mở để xem/đo, xong ĐÓNG ngay, không giữ trong lúc viết mã hoặc dựng Blender. Lượt kế tiếp: boss3, rồi canh2.

## CHẠY TIẾP sau khi hết hạn mức (25/12, 22:05)
- Phần dở của mọi đội đã commit ("Phan do ..., CHUA KIEM"). Việc đầu tiên: `git log -3`, chạy test, build. Mọi cửa sổ Studio của các đội đã đóng, mã cửa sổ cũ không dùng được nữa.
- Studio: tối đa 4 cửa sổ, và RAM trống từ 6 GB mới mở được. Mỗi lượt khoảng 20 phút: gom sẵn việc cần xem, chụp, đo rồi đóng, dù chưa xong hết. Bị báo đầy thì làm việc khác, thử lại sau 5-10 phút, không canh liên tục. Mở để xem, xong đóng ngay. Không bung, không thu nhỏ, không giành tiêu điểm.
- Commit sau mỗi phần chạy được. Có thể lại hết hạn mức bất cứ lúc nào, nên giữ `W7/CAN-XEM/<đội>.md` đúng hiện trạng.

## ĐỔI HƯỚNG CỦA DƯƠNG (22:15), ĐỌC NGAY
"Không cần làm nhìn thực tế quá đâu, chỉ cần đẹp nhìn ưng mắt là được, chứ làm nhìn thật quá nặng lắm."
Đọc mục 0 mới trong `C:/Users/Admin/source/DragonBreathBuddies/06-tai-lieu/10-CUA-KIEM-THU-VA-MY-THUAT.md`. Tóm tắt: cách điệu vẽ tay, dáng to gọn, màu đẹp; phân vân thì chọn NHẸ hơn; bỏ chi tiết không thấy ở góc người chơi; mặc định màu đỉnh hoặc một ảnh màu, pháp tuyến chỉ khi thấy khác rõ, bỏ ảnh nhám/kim loại riêng. Giữ cái đang đẹp, không đập làm lại. Vẫn hùng vĩ, ít vật, gom cụm, không con nít.

## ĐO VÀ BIỂN (22:25)
- Chế độ Auto tự hạ mức khi máy bận. Trước khi đo phải ghim mức Cao trong Cài đặt của game đang chạy và ghi lại mức thật cùng số khối rừng. Số đo không ghim mức thì bỏ.
- Nước Terrain là khoản nặng nhất. Đã duyệt: rung3 thay mặt biển bằng tấm phẳng, độ cao vẫn SeaLevel = -4. rung3 sửa phần nước trong WorldBuilder; canh1, canh2 KHÔNG đổ thêm nước Terrain, không sửa đoạn đó, và kiểm chân đảo, cầu, thuyền, nhà sàn vẫn đẹp với mặt biển mới.
- Bóng: mỗi con quái, boss, công trình chỉ cho một khối gọn đổ bóng; vật ở xa không đổ bóng.
- Lượt Studio kế tiếp: vfx2, rồi am2 (6 phút), rồi boss3. Đội đang mở hết 20 phút thì đóng.

## BẢN ĐỒ ĐẢO TÁCH RỜI (22:35), đọc W7/BAN-DO-DAO.md
- Mọi đội NGỪNG dựng model mới, vẽ ảnh mới, làm lại thứ đang ổn. Từ giờ chỉ: sửa lỗi, làm nhẹ, kiểm trong Studio, khép lại phần dở. Dương muốn đỡ tốn thời gian và token.
- canh2 làm chủ `WorldLayout.luau` và việc dời đảo. Đội khác muốn đổi số bản đồ thì gửi canh2. Không viết cứng tọa độ thế giới trong mã, lấy từ WorldLayout / BambooLayout.
- rung3 giữ BambooLayout và phần rừng trong tọa độ CŨ; canh2 cộng độ dời sau.
- Rơi xuống biển: MotionService đã có sẵn việc đưa lên bờ sau 1 giây (Config.World.ShoreDelay). Dùng lại, không viết mới.

## LỖI CHUNG: ảnh đã tải không hiện (canh1 đo, 22:35)
`ContentProvider:PreloadAsync({ "rbxassetid://..." })` với CHUỖI luôn trả Failure cho ảnh, nên mã rơi về dự phòng. Truyền SurfaceAppearance thì không gọi callback. Cách đúng: `local l = Instance.new("ImageLabel"); l.Image = uri; ContentProvider:PreloadAsync({ l }, callback)`. Mỗi đội sửa file của mình (MobSkin, BossAnimator, Vfx/Soft); LeafSkin do canh1 sửa ở b7-canh, rung3 lấy về, không sửa riêng. Sửa xong nhìn lại trong Studio là ảnh TẢI LÊN đang hiện, không phải bản dự phòng.
- Bóng quái mẫu: tắt CastShadow mọi mesh, một Part + SpecialMesh Sphere trong thân làm khối đổ bóng (606 nghìn xuống 5,6 nghìn tam giác).

## ẢNH TRÊN MESH: cách đúng duy nhất (canh1 đo, 22:45, thay mọi chỉ dẫn trước)
- Script trong game KHÔNG được ghi SurfaceAppearance.ColorMap/NormalMap ("lacking capability Plugin"). Phép thử qua `execute_luau` có quyền Plugin nên cho kết quả giả. Chỉ tin kết quả do script của game tự làm khi bấm Play.
- Cách làm: đặt sẵn SurfaceAppearance trong file game bằng Rojo, mỗi ảnh một file `src/client/World/Skins/<Khóa>.model.json` (ColorMap, NormalMap, AlphaMode...), lúc chạy chỉ `Clone()` rồi gắn vào mesh; muốn nhuộm thì đổi `.Color`. Mọi đội dùng chung thư mục này, mỗi đội thêm file của mình, không sửa file đội khác.
- Particle, Beam, ImageLabel không dính lỗi này.
- Ảnh chưa kịp nạp thì vẫn phải có màu đúng: giữ màu đỉnh hoặc màu MeshPart hợp lý, chỉ gắn bản Clone khi đã nạp xong.
- Nền chung mới nhất: b7-ghep 5e128f7 (biển phẳng, sảnh, Hoa Lư, âm thanh, LeafSkin + Skins chuẩn, số quái). Mọi đội gộp vào trước lần build tới.
- Script game cũng KHÔNG ĐỌC được ColorMap/NormalMap. Mẫu Skins phải ghi lại mã ảnh ở `attributes.Maps` (các mã cách nhau dấu cách); script đọc Maps, nạp trước bằng ImageLabel + PreloadAsync, xong mới Clone. Dùng ĐÚNG tên `Maps`: tests/yard soát mọi mẫu theo tên này. Mẫu tham khảo: src/client/World/Skins/TreeLeaf.model.json, hàm uploaded() trong LeafSkin.luau (b7-ghep 5e128f7).
- 23:20 b7-ghep đã gộp rừng a363aec, quái d9fe608, boss 0b3095c, vfx e3125aa, sảnh 22f9e87; đang chạy đủ bài kiểm. Gộp b7-ghep trước lần build tới.
- 23:25 b7-ghep: 22/24 bài đạt; world quá 943 tam giác ở sân sảnh (canh1 sửa), sim đang chạy lại. Gộp được.
- 23:35 b7-ghep: sim 140, sim real 141, sim soak 11 đều đạt; còn world quá 943 tam giác (canh1 sửa).
