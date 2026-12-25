# Bản đồ code

> Đường dẫn `src/`, `art/`, `tests/` tính từ `04-code/`. Bản đồ này mô tả mã hiện có (Mốc 5). Mốc 6 sẽ đổi: cấp và tiến hóa, Hợp Hơi, đập ngọc.

## Bức tranh chung (giống ASP.NET 3 lớp)

```text
 MÁY NGƯỜI CHƠI (src/client)                      SERVER (src/server)
 BreathInput, RideController, ElementPicker  -->  RemoteHandlers      (Controller: kiểm tra đầu vào)
        | RemoteEvent: chỉ gửi ý định                   |
        v                                               v
 Main.client: 1 vòng lặp mỗi khung hình           Services/*          (Service: luật chơi, giữ số)
   nhập liệu -> cưỡi -> rồng -> hiệu ứng -> HUD         |
        ^                                         Rules/*             (hàm thuần, có test)
        | RemoteEvent + attribute của Player            |
        +-----------------------------------------------+
 src/shared: Config, FusionRules, GrowthRules, ZoneRules, MeshLoader, MeshData
```

Attribute trên Player là "sự thật" mà mọi client đọc: `Element, Stage, Level, Xp, Mounted, HelperElement, Idle, Zone_<id>`.

## Muốn sửa gì thì mở file nào

| Muốn sửa | File |
| --- | --- |
| Con số cân bằng (máu ngọc, vàng, XP, tốc độ bay) | `src/shared/Config.luau` |
| Chữ trên màn hình | `src/client/Strings.luau` |
| Công thức Hợp Hơi | `src/shared/FusionRules.luau`, `src/server/Services/FusionService.luau` |
| Dáng rồng bé | `art/dragon/build_dragon.py` |
| Dáng rồng Thiếu niên | `art/youth/build_youth.py` (thân), `youth_elements.py` (từng hệ) |
| Chuyển động rồng | `src/client/DragonAnimator.luau` (bé), `YouthAnimator.luau` (Thiếu niên) |
| Rồng đi theo, tiến hóa, người ngồi yên | `src/client/DragonController.luau` |
| Cưỡi, bay, camera | `RideController.luau`, `FlightModel.luau`, `RideCamera.luau`, `CinemaCamera.luau` |
| Lốc Lửa, hơi thở | `src/client/Vfx/{FireTornado,Choreo,Breath,Common}.luau`, mesh ở `art/vfx/build_vfx.py` |
| Đảo, biển, thuyền, vòng sáng | `src/server/World/{WorldBuilder,KarstShape,YardBuilder}.luau` |
| Giao diện | `src/client/{Hud,UiKit,MenuBar,PanelKit,SettingsPanel,ElementPicker}.luau` |
| Dáng rồng Trưởng thành | `art/adult/{adult_core,adult_elements,build_adult}.py`; chuyển động `src/client/AdultAnimator.luau` |
| Hào quang, cảnh tiến hóa cấp 25 | `src/client/Vfx/{Aura,AuraChoreo,Ascend}.luau` |
| Leo lên rồng, dáng cưỡi | `src/client/Rider/{MountChoreo,RiderPose,RideStyle}.luau`; góc quay `RideCamera.frameMount` |
| 20 loài: màu, phụ kiện | `src/shared/Species.luau`, `src/client/Species/*`, `art/species/*` |
| Trứng, cảnh nở, bảng Trứng | `EggService` (server), `HatchScene`, `CinemaCamera`, `EggPanel`, `Species/EggView`, `Vfx/{HatchFx,MomentChoreo}` (client) |
| Sổ Tay, danh sách rồng, đặt tên | `BookPanel`, `DragonsPanel`, `NamePicker`; server `DragonService` |
| Lưu hồ sơ | `ProfileRepository`, `ProfileService` (server) |
| Vị trí mọi thứ trên bản đồ | `src/shared/WorldLayout.luau` (số thuần, 11 vùng, 26 vòng sáng) |
| Địa hình, khối va chạm | `src/server/World/{KarstShape,WorldBuilder,StructureKit,StructureBoxes}.luau` |
| Sảnh Trống Đồng, cột đình | `src/server/World/YardBuilder.luau`; hoa văn mặt trống `art/world/drum.py` |
| Chuồng (16 tổ) | `src/server/World/NestKit.luau`, `NestService`, client `World/NestDress.luau`, vị trí ở `WorldLayout.Nests` |
| Đặt nhà, cây, đá, núi xa | `src/client/World/{SceneList,SceneDress,Scenery}.luau` |
| Mẫu công trình | `art/world/{arch,towers,halls,lesser,field,far}.py`, bảng cỡ `art/world/CONG-TRINH.md` |
| Nhạc, tiếng động | `src/client/Audio/*` (`Music` phối 3 lớp, `SoundBook` danh mục), `AudioIds.luau`, `art/audio/*`. Gọi tiếng: `AudioBridge.cue(tên, cframe)` |
| Cài đặt người chơi | `SettingsPanel`, `Settings` (client), `DragonService.SaveSettings` (server) |
| Lệnh thử | `RemoteHandlers.debugAction`, chỉ chạy trong Studio |
| Đo lag trong Studio | `src/client/Perf.luau` (dòng chữ nhỏ góc trái dưới) |

Bản đồ thế giới: `05-hinh-duyet/moc5/ban-do.png`.

## Đường đi của một lần Hợp Hơi

```text
Bấm X -> CombatInput -> Combat.press("Fusion") -> Rules.fusionTarget chọn con (đang nhắm, hoặc gần nhất trong 45 stud)
      -> Predict.castFusion diễn ngay -> Remote FusionCast(aim, targetId)
      -> StoryHandlers -> FusionService.Cast (chọn lại con trên server, không có ai: SkillDenied NoTarget)
      -> Remote FusionStarted -> EffectsController.playFusion -> Vfx/FusionScene.play
      -> FusionService.Step trừ máu từ giây 1,6 -> RewardService -> GrowthService
```

## Quy trình ra một model rồng

```text
build_*.py (Blender bpy) -> *_blend.py xuất FBX + .blend
   -> meshpack.py đóng gói -> src/shared/MeshData/Dragon*.luau
   -> MeshLoader dựng trong game -> *Animator.luau điều khiển xương
render_*.py -> ảnh duyệt trong renders/
```

## Bài kiểm tra
- `tests/run.luau`: luật thuần.
- `tests/sim.luau`: chạy cả server lẫn client trong Roblox giả. Thêm `fakes` (module giả) hoặc `real` (animator thật).
- `tests/sim.luau soak`: chơi dài 10 vòng, canh vật thể, kết nối, đồng hồ không tăng dần và không mesh nào đổi cỡ liên tục.
- `tests/{adult,species,ride,vfx3,world,congtrinh,kit,audio,economy,profile}.luau`: từng phần.
- `art/youth/test_youth.luau`, `art/vfx/test.luau`: kiểm tra riêng chuyển động và hiệu ứng.
