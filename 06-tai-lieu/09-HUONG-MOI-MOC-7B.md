# Mốc 7B: nâng cấp theo góp ý chơi thử của Dương (25/12/2026)

File này thắng `06`, `03`, `08` ở chỗ khác nhau. Các bản duyệt cũ về hình, giao diện, VFX của Mốc 6-7 không còn là chuẩn cuối: Dương đã chơi thật và góp ý.

**NGUYÊN TẮC SỐ 1 (Dương nhắc riêng): "tôi không bảo đập đi xây lại mà là cải thiện, chỉnh sửa và nâng cấp".**
- Bắt đầu từ thứ đang có: giữ bố cục, luồng, tên hàm, dữ liệu, bản đồ, ý tưởng nhân vật. Sửa đúng chỗ bị chê.
- Quái và boss giữ nguyên ý tưởng, tỉ lệ, bộ xương, đòn đánh; nâng chi tiết, mặt, chất liệu, màu. Rừng giữ nguyên vị trí 3 khu, trảng, cổng, sân boss; nâng cây, tầng tán, ánh sáng.
- Chỉ thay hẳn một phần khi sửa không cứu được, và phải ghi lý do trong báo cáo.
- Người chơi mở bản mới phải thấy "vẫn game đó, nhưng xịn hơn hẳn".

## 1. Dương chê gì

| Dương nói | Nghĩa là |
| --- | --- |
| UI, UX xấu, không giống game Roblox | Nâng cấp bộ `UiKit`, `PanelKit` đang có: nền tối trong, viền mảnh, phân cấp rõ. Giữ các bảng và luồng hiện có |
| Trên PC nhìn giống điện thoại | PC có thanh chiêu nằm ngang ở giữa dưới. Cụm nút tròn chỉ còn trên cảm ứng |
| Hình chiêu nên đầu tư, kiểu pixel cũng được | Mỗi chiêu một icon pixel art vẽ riêng |
| Chưa thấy thanh kinh nghiệm | Thanh to, rõ, luôn hiện, có số |
| Rồng đánh trúng quái trước khi quái hiện ra | Lỗi, phải tìm nguyên nhân gốc |
| Hơi thở không được thổi liên tục | Phun có hạn rồi phải chờ |
| Lửa mỏng | Dày, có khối, có lõi |
| Chiêu "như hình biết bay" | Bỏ mảnh phẳng viền mực. Làm bằng khói, lửa, sáng mờ, mép tan |
| Từ cấp 20 đã tiến hóa phải cưỡi mới đánh | Không còn rồng chạy bên cạnh đánh hộ |
| Bỏ lướt Q | Gỡ sạch |
| Tiếng đanh, trống rỗng, nghe như AI | Sửa đúng nhóm bị chê (gió, gầm, nở trứng, đánh, trúng đòn), tiếng ổn thì giữ |
| Lên cấp, tiến hóa cần âm thanh | Phải có khoảnh khắc: hình và tiếng |
| Quái, boss, cảnh con nít, thô sơ | Gai góc, có chất liệu, chi tiết |
| Rừng tre phải như lạc vào rừng thật | Khổng lồ, dày, tối dần, có ánh sáng xuyên tán |

**Giữ nguyên:** model rồng (nhất là Trưởng thành). Dương khen. Không đụng hình thân rồng.

## 2. Luật đánh mới

1. **Phun hơi:** tối đa 2,5 giây một lượt, rồi hồi 1,6 giây. Thả sớm thì hồi theo tỉ lệ, ít nhất 0,5 giây. Giữ nút thì tự phun lại khi hồi xong. Thuộc tính Player `BreathReadyAt`, `BreathEndsAt` (giờ server). Sát thương mỗi nhịp tăng bù để tổng sát thương theo thời gian như cũ.
2. **Bỏ lướt:** remote `Dash`, `DashReadyAt`, phím, nút, nhiệm vụ, tiếng, cài đặt, né sát. Đổi lại mọi đòn quái và boss phải **đi bộ ra kịp**: người chạy 16 stud/giây, phản xạ 0,3 giây. Cưỡi thì 28.
3. **Cưỡi mới đánh:** rồng chính từ giai đoạn Thiếu niên thì phun, chiêu, Hợp Hơi chỉ dùng được khi `Mounted`. Đứng dưới đất bấm đánh thì **tự lên rồng nhanh** (dưới 0,7 giây, bản rút gọn của màn leo) rồi đánh tiếp. Server từ chối với `SkillDenied.reason = "Mount"`. Rồng Bé vẫn đánh dưới đất như cũ. Bị ngất thì rơi khỏi rồng.
4. **Sân boss cưỡi được:** bỏ `BossNoRide`. Trong sân bay cao tối đa 10 stud, mọi đòn boss vẫn trúng.
5. **Quái chỉ bị đánh khi người chơi thấy nó:** đang `Spawn` thì miễn thương; client không khóa, không đoán trúng con chưa dựng hình.
6. Kinh nghiệm: `Xp`, `XpNext`, `Level` như cũ. Mỗi lần nhận có số bay vào thanh.

## 3. Hướng hình ảnh: giả tưởng gai góc, vẫn là rồng Việt

- **Không khí:** rừng già nghìn năm bị ác mộng gặm. Hùng vĩ, hơi rợn, đẹp. Không máu, không xác.
- **Màu:** xanh sâu, rêu, nâu ẩm, đá xám lạnh; ấm chỉ ở nắng, lửa, đèn. Bớt xanh lá mạ tươi. Tím ác mộng dùng ít mà gắt.
- **Hình:** bỏ khối ít cạnh trông như giấy gấp. Có thớ, nứt, mẻ, xù xì, bất đối xứng; mép vát để bắt sáng. Mắt quái nhỏ, sâu, sáng; không mắt to tròn, không mặt hoạt hình.
- **Viền mực:** cảnh vật bỏ hẳn. Quái, boss viền rất mảnh hoặc bỏ. VFX bỏ hẳn.
- **Chất liệu:** được dùng vật liệu có sẵn của Roblox, `MaterialVariant`, `SurfaceAppearance`/ảnh màu dựng lúc chạy bằng `EditableImage`. Ảnh hạt, lá có nền trong: nếu Dương cho tải ảnh lên thì điều phối tải, nên vẽ sẵn PNG và khai trong `src/client/ImageIds.luau` (thiếu mã thì có bản dự phòng).
- **Ánh sáng:** `rung2` làm chủ toàn bộ `Lighting`, `Atmosphere`, hậu kỳ (`src/shared/LightRig.luau` + `src/client/World/LightRig...`). Đội khác không tự đặt.
- **Hạn tam giác:** quái thường 7.000, tinh anh 12.000, boss 20.000 mỗi mesh (được nhiều mesh). Mức Nhẹ và Máy yếu có bản gọn.
- **Tốc độ:** mức Cao, đánh 4 quái trong rừng: trung vị dưới 17 ms trên máy này khi vắng. Luật cụm mesh có xương ở `05` vẫn bắt buộc.
- Tự sáng tác. Không chép giao diện, icon, tạo hình của game khác.

## 4. Đội và chủ file

| Đội | Nhánh | Chủ |
| --- | --- | --- |
| `luat` | b7-luat | `src/server/**` trừ World; `src/shared/{Config,Types,Remotes,CombatRules,StatRules,GrowthRules}`, `Balance/**`, `QuestText`; `src/client/{Combat/**,Main.client,RideController,FlightModel,RideCamera,DragonController,EffectsController,Rider/**}`; tests combat, clientcombat, balance, boss, story, run, ride, sim |
| `hud` | b7-hud | `src/client/{Hud,UiKit,PanelKit,MenuBar,Palette,*Panel,DragonCard,ElementPicker,StandPrompts,NamePicker,HatchScene}`, `Ui/**`, `Quality/{Controls,Text}`; tests ui |
| `vfx` | b7-vfx | `src/client/Vfx/**`, `Bursts`, `art/vfx/**`, `MeshData/Vfx*`; tests vfx3, skillfx, perf_fx |
| `quai2` | b7-quai | `art/mobs/**`, `MeshData/Mob*`, `client/Mobs/**` trừ Boss*; tests mobs |
| `boss2` | b7-boss | `art/boss/**`, `MeshData/Boss*`, `client/Mobs/Boss*`; tests bossview |
| `rung2` | b7-rung | `BambooLayout`, `BambooDress`, `BamGate`, `art/bamboo/**`, `MeshData/Bam*`, ánh sáng (LightRig, `CaveLight`, phần `lighting()` của YardBuilder), địa hình vùng rừng; tests bamboo |
| `am` | b7-am | `src/client/Audio/**`, `AudioBridge`, `art/audio/**`, `07-am-thanh/**`; tests audio |
| `canh` (chờ, vào sau) | b7-canh | sảnh, chuồng, vịnh, Hoa Lư, làng, ruộng, Tháp Chăm: `art/{world,yard}/**`, `client/World/**` còn lại, `server/World/**` |

## 5. Giao diện mã giữa các đội

- `luat` → mọi đội: thuộc tính `BreathReadyAt`, `BreathEndsAt`; bỏ mọi thứ tên Dash; `Combat.view()` thêm `breath = {phase = "Ready"|"Firing"|"Cooling", ratio}`, `needMount: boolean`.
- `hud`: thanh ngang đọc `Combat.cooldown(action)`, gọi `Combat.press/release`. `CombatHud.gainXp(amount)`, `CombatHud.levelUp(level, points)`, `CombatHud.evolved(stage)`.
- `vfx`: `Breath.start` giữ chữ ký, tự có mồi, thân, tắt. `HitFx.levelUp(getCFrame, element, opts)`; `Ascend` cho tiến hóa. Màn Hợp Hơi khi ĐANG CƯỠI nay là ca chính: rồng chính chở người bốc lên, rồng phụ xoắn quanh.
- `am`: cue mới `LevelUp`, `EvolveStart`, `EvolveReveal`, `XpTick`, `BreathEmpty`, `BreathReady`.
