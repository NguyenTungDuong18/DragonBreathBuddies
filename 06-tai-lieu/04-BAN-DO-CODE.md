# Bản đồ code

> Đường dẫn `src/`, `art/`, `tests/` tính từ `04-code/`. Mô tả mã Mốc 7. Tên remote, thuộc tính đầy đủ: `08-HOP-DONG-MOC-6-7.md`.

## Bức tranh chung (giống ASP.NET 3 lớp)

```text
 MÁY NGƯỜI CHƠI (src/client)                      SERVER (src/server)
 Combat/CombatInput, RideController, Ui/*    -->  RemoteHandlers, StoryHandlers  (Controller: tần suất, kiểu dữ liệu)
        | remote: chỉ gửi ý định, điểm ngắm             |
        v                                               v
 Main.client: 1 vòng lặp mỗi khung hình           Services/*   chiến đấu, quái, rồng, trứng, tổ
   đánh -> cưỡi -> rồng -> hiệu ứng ->            Story/*      boss, Ấn, tiến hóa, rồng phụ, nhiệm vụ, còi, admin
   bảng -> âm thanh -> cảnh -> HUD                      |
        ^                                         Rules/*      hàm thuần, có bài kiểm
        | remote + attribute của Player                 |
        | + ReplicatedStorage.DBBMobs (quái)            v
        +------------------------------------------ Repositories  (hồ sơ, DataStore)
 src/shared: Config + Balance/* (mọi con số), CombatRules, StatRules, GrowthRules, MobCodec, Types, Remotes, MeshData
```

Attribute trên Player là "sự thật" mà mọi client đọc: `Element, Stage, Level, Hp, HpMax, Mana, Mounted, Area, Skill1ReadyAt...`
Quái: server chỉ giữ số và vị trí, không tạo khối nào. Client dựng hình và nội suy.

## Đường đi của một đòn đánh

```text
Bấm R -> CombatInput -> Combat.press("Skill1") -> Aim chọn hướng, hút nhẹ vào quái
      -> Predict: kiểm mana, hồi chiêu tại máy mình, diễn chiêu và tiếng NGAY
      -> Remote SkillCast(1, aim, targetId)
      -> RemoteHandlers (12 lần/giây) -> SkillService: kiểm lại mana, hồi chiêu, tầm, giai đoạn, ngất
           sai  -> SkillDenied -> Predict tắt chiêu êm, trả lại hồi chiêu
           đúng -> SkillFired cho mọi người -> máy khác diễn bằng EffectsController.playSkill
      -> lúc đạn tới nơi: CombatRules.damage (cấp, hệ khắc) -> MobService.Damage (trừ máu, nhớ ai góp bao nhiêu)
      -> Hits gộp mỗi 0,1 giây -> Feedback: số, khựng, rung, chớp, tiếng trúng
      -> quái hết máu: MobDown -> RewardService: ai đủ ngưỡng nhận TRỌN vàng, XP, vật phẩm -> GrowthService
```

- Từ Thiếu niên phải `Mounted` mới đánh được (`GrowthRules.needMount`, server từ chối bằng `reason = "Mount"`). Bấm đánh dưới đất thì `Combat` gọi `RideController.quickMount`, màn `Quick` của `MountChoreo`, xong tự đánh tiếp.
- Phun một lượt 2,5 giây rồi nghỉ (`CombatRules.breathReadyAt`, thuộc tính `BreathEndsAt`, `BreathReadyAt`).
- Phun hơi: `BreathStart`, `BreathAim` (không tin cậy, 10 lần/giây), `BreathStop` -> `BreathService`, mỗi 0,2 giây một nhịp.
- Hợp Hơi: `FusionCast` -> `StoryHandlers` -> `Story` -> `FusionService`; hình ở `Vfx/FusionScene`, `Vfx/Skill/Fusion`. Không có con nào trong tầm thì không tung.
- Quái đánh người: `MobBrain` gồng -> remote `MobAct` -> client vẽ vệt đỏ (`Vfx/Telegraph`) và động tác -> tới giờ trúng thì server xét vị trí -> `CombatService.DamagePlayer` -> `PlayerHit`.

## Muốn sửa gì thì mở file nào

### Luật và con số

| Muốn sửa | File |
| --- | --- |
| Máu, sát thương, tầm của quái | `src/shared/Balance/Mobs.luau` |
| Số của 8 chiêu, phun hơi, Hợp Hơi | `src/shared/Balance/Skills.luau` |
| Boss, vật phẩm và Ấn, nhiệm vụ, điều kiện tiến hóa | `src/shared/Balance/{Boss,Items,Quests,Evolution}.luau` |
| Đường cong cấp, chỉ số, hồi máu, cưỡi bay, giá trứng | `src/shared/Config.luau` |
| Công thức sát thương, ngưỡng thưởng, hình học trúng đòn | `src/shared/CombatRules.luau` |
| Máu, mana, sức từ điểm chỉ số | `src/shared/StatRules.luau` |
| Lên cấp, tiến hóa | `src/shared/GrowthRules.luau`, `src/server/Services/GrowthService.luau` |

### Server

| Muốn sửa | File |
| --- | --- |
| Máu, ngất, miễn thương, trói của người chơi | `Rules/Fighter`, `Services/CombatService` |
| Quái đi, đuổi, ra đòn; sinh lại | `Rules/MobBrain`, `Services/MobService`; chỗ sinh ở `src/shared/BambooLayout` |
| Trận Mộc Tinh | `Story/BossService` |
| Ấn, rồng phụ và tiến hóa, nhiệm vụ, Còi Rồng Cổ, vùng sáng, bảng admin | `Story/{SealService,CompanionService,QuestService,WhistleService,BlessService,AdminService}` |
| Nối `Story` với phần còn lại | `Story/Host` (bản thật), `tests/storyfake.luau` (bản giả) |
| Lưu hồ sơ, nâng phiên bản hồ sơ | `Rules/ProfileSchema`, `Repositories/ProfileRepository`, `Services/ProfileService` |
| Trứng, bộ sưu tập rồng, đặt tên | `Services/{EggService,DragonService}` |
| Lệnh phím thử | `RemoteHandlers.debugAction`, chỉ chạy trong Studio |

### Đánh và cảm giác (client)

| Muốn sửa | File (trong `src/client`) |
| --- | --- |
| Phím, tay cầm | `Combat/CombatInput`; đổi phím ở `SettingsPanel` |
| Ngắm, hút mục tiêu | `Combat/{Aim,Rules}` |
| Diễn trước, server từ chối thì trả lại | `Combat/Predict` |
| Số sát thương, khựng, rung, chớp | `Combat/Feedback`, hình ở `Vfx/HitFx` |
| Quái hiện, thanh máu, nội suy | `Combat/MobView`; mờ đi khi che camera `Mobs/Veil` |
| Chuyển động quái, boss, đồ của boss | `Mobs/{MobAnimator,BossAnimator,BossProps}` |
| Ảnh nướng của quái (màu, pháp tuyến, phát sáng) thành SurfaceAppearance | `Mobs/MobSkin`; dữ liệu `skin` trong `MeshData/Mob*`, sơn ở `art/mobs/sonquai.py`, dựng `art/mobs/build_mobs.py`, xem `render_mobs.py` |
| Chiêu | `Vfx/Skill/{Fire,Ice,Storm,Wind,Fusion}`, khung chung `Vfx/Skill/Kit` |
| Phun hơi, vệt báo đòn | `Vfx/{Breath,Telegraph}` |

### Giao diện và cài đặt (client)

| Muốn sửa | File (trong `src/client`) |
| --- | --- |
| Chữ trên màn hình | `Ui/Lang/{Vi,En}` (khóa phải có ở cả hai), bảng Cài đặt `Quality/Text`, nhiệm vụ `src/shared/QuestText` |
| Màu, cỡ chữ, nút, thanh đo, lời nhắc rê chuột | `Palette.Ui`, `UiKit` |
| Icon pixel, mặt rồng 20 loài | vẽ ở `art/ui/build_icons.py`, ra `Ui/IconData`, ghép ảnh ở `Ui/Icons` |
| Chữ lớn lên cấp, tiến hóa | `Ui/Moment`, gọi từ `CombatHud.levelUp`, `evolved` |
| Xem giao diện không cần Studio | `tools/lune.exe run art/ui/xem`, rồi `python art/ui/xem.py` |
| HUD lúc đánh, bố cục mọi cỡ máy | `Ui/{CombatHud,Layout,Screen}` |
| Bảng Rồng, tiến hóa, Ấn, bản đồ, admin | `Ui/{StatPanel,EvolvePanel,SealPanel,MapPanel,AdminPanel}` |
| Thanh boss, nhiệm vụ, băng rôn, mũi tên hướng dẫn, màn bị hạ | `Ui/{BossBar,QuestTracker,Notices,Guide,DownScreen}` |
| Khung bảng, hàng nút, Sổ Tay, trứng | `PanelKit`, `MenuBar`, `BookPanel`, `EggPanel`, `ElementPicker` |
| Khóa cài đặt, bốn mức đồ họa | `Quality/Spec`; áp vào cảnh `Quality/Applier`; tự hạ mức `Quality/Auto` |
| Đo khung hình | `Perf` (dòng chữ nhỏ góc trái dưới, chỉ trong Studio) |

### Rồng, cưỡi, trứng

| Muốn sửa | File |
| --- | --- |
| Dáng rồng bé, Thiếu niên, Trưởng thành | `art/{dragon,youth,adult}/build_*.py`, phần từng hệ `*_elements.py` |
| Chuyển động rồng | `src/client/{DragonAnimator,YouthAnimator,AdultAnimator}.luau` |
| Rồng đi theo, tiến hóa | `src/client/DragonController.luau` |
| Cưỡi, bay, camera | `RideController`, `FlightModel`, `RideCamera`, `CinemaCamera` |
| Leo lên rồng, dáng cưỡi | `src/client/Rider/{MountChoreo,RiderPose,RideStyle}.luau` |
| Hào quang, cảnh tiến hóa | `src/client/Vfx/{Aura,AuraChoreo,Ascend}.luau` |
| 20 loài: màu, phụ kiện | `src/shared/Species.luau`, `src/client/Species/*`, `art/species/*` |
| Cảnh nở trứng | `HatchScene`, `Species/EggView`, `Vfx/{HatchFx,MomentChoreo}` |

### Bản đồ, hình, tiếng

| Muốn sửa | File |
| --- | --- |
| Vị trí mọi thứ | `src/shared/WorldLayout.luau`; rừng tre `BambooLayout`; sảnh và cầu `YardLayout` (số thuần) |
| Địa hình, khối va chạm | `src/server/World/{KarstShape,WorldBuilder,StructureKit,StructureBoxes}.luau` |
| Sảnh Trống Đồng, 16 chuồng 5 cấp | `src/server/World/{YardBuilder,NestKit}.luau`, `src/client/World/{YardDress,NestDress}.luau`, mesh `art/yard/build_yard.py` |
| Rừng tre, sân Mộc Tinh | `src/client/World/{BambooDress,BamGate}.luau`, mesh `art/bamboo/{build_bamboo,soft,geo}.py`, ảnh `art/bamboo/paint_tex.py`, khoác ảnh `src/client/World/LeafSkin.luau`, đếm vật `art/bamboo/dem.luau` |
| Ánh sáng, sương, hậu kỳ cả game | số ở `src/shared/LightRig.luau`, chạy ở `src/client/World/LightRig.luau` |
| Đặt nhà, cây, đá, núi xa | `src/client/World/{SceneList,SceneDress,Scenery,TerraceDress}.luau` |
| Mẫu công trình | `art/world/*.py`, bảng cỡ `art/world/CONG-TRINH.md` |
| Mesh quái, boss, hiệu ứng | `art/mobs`, `art/boss`, `art/vfx/{build_vfx,aura_meshes,spell_meshes}.py` |
| Nhạc, tiếng động | `src/client/Audio/*` (`Music` phối lớp, `SoundBook` danh mục), `art/audio/*`. Gọi tiếng: `AudioBridge.cue(tên, cframe)`. Xem `AUDIO-HUONG-DAN.md` |

Bản đồ thế giới: `05-hinh-duyet/moc5/ban-do.png`.

## Module dự phòng (đừng tưởng là mã chết)

`Placeholders`, `Combat/MobTemp`, `Rider/ScaledDragon`, `Audio/Fallback` chỉ chạy khi module hoặc mesh thật hỏng trên máy người chơi. `OptionalModules` nạp chúng. `sim` không tham số cũng dùng chúng cho nhanh.

## Quy trình ra một model

```text
build_*.py (Blender chạy ngầm) -> art/lib/meshpack.py đóng gói -> src/shared/MeshData/<Tên>.luau
   -> MeshLoader dựng trong game -> *Animator.luau điều khiển xương
render_*.py -> ảnh duyệt trong renders/ (không lên git)
```

Tên mesh hay được ghép chuỗi (`"Mob" .. kind`, `"WorldEmblem" .. element`, `mesh .. "Far"`). Trước khi gỡ một mesh, tìm cả cách ghép.

## Bài kiểm tra
Danh sách và thời gian chạy ở `00-BAT-DAU-TAI-DAY.md`.
- `sim` chạy cả server lẫn client trong Roblox giả: không tham số (dùng module dự phòng), `real` (module hình thật), `soak` (chơi dài, canh vật thể và kết nối không tăng dần).
- `combat`, `story` chạy server thật với remote giả; `boss` chạy trọn trận Mộc Tinh; `balance` mô phỏng cân bằng.
- `art/vfx/test.luau`: in độ giật của biên đạo hiệu ứng, dùng khi chỉnh `Choreo`.
# Bản đồ code

> Đường dẫn `src/`, `art/`, `tests/` tính từ `04-code/`. Mô tả mã Mốc 7. Tên remote, thuộc tính đầy đủ: `08-HOP-DONG-MOC-6-7.md`.

## Bức tranh chung (giống ASP.NET 3 lớp)

```text
 MÁY NGƯỜI CHƠI (src/client)                      SERVER (src/server)
 Combat/CombatInput, RideController, Ui/*    -->  RemoteHandlers, StoryHandlers  (Controller: tần suất, kiểu dữ liệu)
        | remote: chỉ gửi ý định, điểm ngắm             |
        v                                               v
 Main.client: 1 vòng lặp mỗi khung hình           Services/*   chiến đấu, quái, rồng, trứng, tổ
   đánh -> cưỡi -> rồng -> hiệu ứng ->            Story/*      boss, Ấn, tiến hóa, rồng phụ, nhiệm vụ, còi, admin
   bảng -> âm thanh -> cảnh -> HUD                      |
        ^                                         Rules/*      hàm thuần, có bài kiểm
        | remote + attribute của Player                 |
        | + ReplicatedStorage.DBBMobs (quái)            v
        +------------------------------------------ Repositories  (hồ sơ, DataStore)
 src/shared: Config + Balance/* (mọi con số), CombatRules, StatRules, GrowthRules, MobCodec, Types, Remotes, MeshData
```

Attribute trên Player là "sự thật" mà mọi client đọc: `Element, Stage, Level, Hp, HpMax, Mana, Mounted, Area, Skill1ReadyAt...`
Quái: server chỉ giữ số và vị trí, không tạo khối nào. Client dựng hình và nội suy.

## Đường đi của một đòn đánh

```text
Bấm R -> CombatInput -> Combat.press("Skill1") -> Aim chọn hướng, hút nhẹ vào quái
      -> Predict: kiểm mana, hồi chiêu tại máy mình, diễn chiêu và tiếng NGAY
      -> Remote SkillCast(1, aim, targetId)
      -> RemoteHandlers (12 lần/giây) -> SkillService: kiểm lại mana, hồi chiêu, tầm, giai đoạn, ngất
           sai  -> SkillDenied -> Predict tắt chiêu êm, trả lại hồi chiêu
           đúng -> SkillFired cho mọi người -> máy khác diễn bằng EffectsController.playSkill
      -> lúc đạn tới nơi: CombatRules.damage (cấp, hệ khắc) -> MobService.Damage (trừ máu, nhớ ai góp bao nhiêu)
      -> Hits gộp mỗi 0,1 giây -> Feedback: số, khựng, rung, chớp, tiếng trúng
      -> quái hết máu: MobDown -> RewardService: ai đủ ngưỡng nhận TRỌN vàng, XP, vật phẩm -> GrowthService
```

- Phun hơi: `BreathStart`, `BreathAim` (không tin cậy, 10 lần/giây), `BreathStop` -> `BreathService`, mỗi 0,2 giây một nhịp.
- Hợp Hơi: `FusionCast` -> `StoryHandlers` -> `Story` -> `FusionService`; hình ở `Vfx/FusionScene`, `Vfx/Skill/Fusion`. Không có con nào trong tầm thì không tung.
- Quái đánh người: `MobBrain` gồng -> remote `MobAct` -> client vẽ vệt đỏ (`Vfx/Telegraph`) và động tác -> tới giờ trúng thì server xét vị trí, ai đang lướt thì thoát -> `CombatService.DamagePlayer` -> `PlayerHit`.

## Muốn sửa gì thì mở file nào

### Luật và con số

| Muốn sửa | File |
| --- | --- |
| Máu, sát thương, tầm của quái | `src/shared/Balance/Mobs.luau` |
| Số của 8 chiêu, phun hơi, Hợp Hơi | `src/shared/Balance/Skills.luau` |
| Boss, vật phẩm và Ấn, nhiệm vụ, điều kiện tiến hóa | `src/shared/Balance/{Boss,Items,Quests,Evolution}.luau` |
| Đường cong cấp, chỉ số, lướt, hồi máu, cưỡi bay, giá trứng | `src/shared/Config.luau` |
| Công thức sát thương, ngưỡng thưởng, hình học trúng đòn | `src/shared/CombatRules.luau` |
| Máu, mana, sức từ điểm chỉ số | `src/shared/StatRules.luau` |
| Lên cấp, tiến hóa | `src/shared/GrowthRules.luau`, `src/server/Services/GrowthService.luau` |

### Server

| Muốn sửa | File |
| --- | --- |
| Máu, ngất, lướt, miễn thương, trói của người chơi | `Rules/Fighter`, `Services/CombatService` |
| Quái đi, đuổi, ra đòn; sinh lại | `Rules/MobBrain`, `Services/MobService`; chỗ sinh ở `src/shared/BambooLayout` |
| Trận Mộc Tinh | `Story/BossService` |
| Ấn, rồng phụ và tiến hóa, nhiệm vụ, Còi Rồng Cổ, vùng sáng, bảng admin | `Story/{SealService,CompanionService,QuestService,WhistleService,BlessService,AdminService}` |
| Nối `Story` với phần còn lại | `Story/Host` (bản thật), `tests/storyfake.luau` (bản giả) |
| Lưu hồ sơ, nâng phiên bản hồ sơ | `Rules/ProfileSchema`, `Repositories/ProfileRepository`, `Services/ProfileService` |
| Trứng, bộ sưu tập rồng, đặt tên | `Services/{EggService,DragonService}` |
| Lệnh phím thử | `RemoteHandlers.debugAction`, chỉ chạy trong Studio |

### Đánh và cảm giác (client)

| Muốn sửa | File (trong `src/client`) |
| --- | --- |
| Phím, tay cầm | `Combat/CombatInput`; đổi phím ở `SettingsPanel` |
| Ngắm, hút mục tiêu | `Combat/{Aim,Rules}` |
| Diễn trước, server từ chối thì trả lại | `Combat/Predict` |
| Số sát thương, khựng, rung, chớp | `Combat/Feedback`, hình ở `Vfx/HitFx` |
| Quái hiện, thanh máu, nội suy | `Combat/MobView`; mờ đi khi che camera `Mobs/Veil` |
| Chuyển động quái, boss, đồ của boss | `Mobs/{MobAnimator,BossAnimator,BossProps}` |
| Chiêu | `Vfx/Skill/{Fire,Ice,Storm,Wind,Fusion}`, khung chung `Vfx/Skill/Kit` |
| Phun hơi, vệt báo đòn | `Vfx/{Breath,Telegraph}` |

### Giao diện và cài đặt (client)

| Muốn sửa | File (trong `src/client`) |
| --- | --- |
| Chữ trên màn hình | `Ui/Lang/{Vi,En}` (khóa phải có ở cả hai), bảng Cài đặt `Quality/Text`, nhiệm vụ `src/shared/QuestText` |
| HUD lúc đánh, bố cục mọi cỡ máy | `Ui/{CombatHud,Layout,Screen}` |
| Bảng Rồng, tiến hóa, Ấn, bản đồ, admin | `Ui/{StatPanel,EvolvePanel,SealPanel,MapPanel,AdminPanel}` |
| Thanh boss, nhiệm vụ, băng rôn, mũi tên hướng dẫn, màn bị hạ | `Ui/{BossBar,QuestTracker,Notices,Guide,DownScreen}` |
| Khung bảng, hàng nút, Sổ Tay, trứng | `PanelKit`, `MenuBar`, `BookPanel`, `EggPanel`, `ElementPicker` |
| Khóa cài đặt, bốn mức đồ họa | `Quality/Spec`; áp vào cảnh `Quality/Applier`; tự hạ mức `Quality/Auto` |
| Đo khung hình | `Perf` (dòng chữ nhỏ góc trái dưới, chỉ trong Studio) |

### Rồng, cưỡi, trứng

| Muốn sửa | File |
| --- | --- |
| Dáng rồng bé, Thiếu niên, Trưởng thành | `art/{dragon,youth,adult}/build_*.py`, phần từng hệ `*_elements.py` |
| Chuyển động rồng | `src/client/{DragonAnimator,YouthAnimator,AdultAnimator}.luau` |
| Rồng đi theo, tiến hóa | `src/client/DragonController.luau` |
| Cưỡi, bay, camera | `RideController`, `FlightModel`, `RideCamera`, `CinemaCamera` |
| Leo lên rồng, dáng cưỡi | `src/client/Rider/{MountChoreo,RiderPose,RideStyle}.luau` |
| Hào quang, cảnh tiến hóa | `src/client/Vfx/{Aura,FlightTrail,Ascend}.luau` |
| 20 loài: màu, phụ kiện | `src/shared/Species.luau`, `src/client/Species/*`, `art/species/*` |
| Cảnh nở trứng | `HatchScene`, `Species/EggView`, `Vfx/HatchFx` |

### Bản đồ, hình, tiếng

| Muốn sửa | File |
| --- | --- |
| Vị trí mọi thứ | `src/shared/WorldLayout.luau`; rừng tre `BambooLayout`; sảnh và cầu `YardLayout` (số thuần) |
| Địa hình, khối va chạm | `src/server/World/{KarstShape,WorldBuilder,StructureKit,StructureBoxes}.luau` |
| Sảnh Trống Đồng, 16 chuồng 5 cấp | `src/server/World/{YardBuilder,NestKit}.luau`, `src/client/World/{YardDress,NestDress}.luau`, mesh `art/yard/build_yard.py` |
| Rừng tre, sân Mộc Tinh | `src/client/World/{BambooDress,BamGate}.luau`, mesh `art/bamboo/build_bamboo.py` |
| Đặt nhà, cây, đá, núi xa | `src/client/World/{SceneList,SceneDress,Scenery,TerraceDress}.luau` |
| Mẫu công trình | `art/world/*.py`, bảng cỡ `art/world/CONG-TRINH.md` |
| Mesh quái, boss, hiệu ứng | `art/mobs`, `art/boss`, `art/vfx/bang_mesh.py` (băng, vỏ trứng)
| Chất liệu lửa, khói, sương, điện (công thức hạt, dải sáng) | `Vfx/Soft`; ảnh hạt vẽ bằng `art/vfx/ve_hat.py`, mã ảnh ở `src/client/ImageIds.luau` |
| Nhạc, tiếng động | `src/client/Audio/*` (`Music` phối lớp, `SoundBook` danh mục), `art/audio/*`. Gọi tiếng: `AudioBridge.cue(tên, cframe)`. Xem `AUDIO-HUONG-DAN.md` |

Bản đồ thế giới: `05-hinh-duyet/moc5/ban-do.png`.

## Module dự phòng (đừng tưởng là mã chết)

`Placeholders`, `Combat/MobTemp`, `Rider/ScaledDragon`, `Audio/Fallback` chỉ chạy khi module hoặc mesh thật hỏng trên máy người chơi. `OptionalModules` nạp chúng. `sim` không tham số cũng dùng chúng cho nhanh.

## Quy trình ra một model

```text
build_*.py (Blender chạy ngầm) -> art/lib/meshpack.py đóng gói -> src/shared/MeshData/<Tên>.luau
   -> MeshLoader dựng trong game -> *Animator.luau điều khiển xương
render_*.py -> ảnh duyệt trong renders/ (không lên git)
```

Tên mesh hay được ghép chuỗi (`"Mob" .. kind`, `"WorldEmblem" .. element`, `mesh .. "Far"`). Trước khi gỡ một mesh, tìm cả cách ghép.

## Bài kiểm tra
Danh sách và thời gian chạy ở `00-BAT-DAU-TAI-DAY.md`.
- `sim` chạy cả server lẫn client trong Roblox giả: không tham số (dùng module dự phòng), `real` (module hình thật), `soak` (chơi dài, canh vật thể và kết nối không tăng dần).
- `combat`, `story` chạy server thật với remote giả; `boss` chạy trọn trận Mộc Tinh; `balance` mô phỏng cân bằng.
- Xem hiệu ứng không cần Studio: `VFX_XEM=1 tools/lune run art/vfx/hat_sim.luau skill ra.json 0.2,0.5 id=FireBall` rồi `python art/vfx/hat_ve.py ra.json ra.jpg`. Kịch bản ở `art/vfx/hat_canh.luau`.
