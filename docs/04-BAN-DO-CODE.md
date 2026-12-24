# Bản đồ code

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
| Trứng, cảnh nở, bảng Trứng | `EggService` (server), `HatchScene`, `EggPanel`, `Vfx/HatchFx` (client) |
| Sổ Tay, danh sách rồng, đặt tên | `BookPanel`, `DragonsPanel`, `NamePicker`; server `DragonService` |
| Lưu hồ sơ | `ProfileRepository`, `ProfileService` (server) |
| Quảng trường, tổ, vịnh, động | `src/shared/WorldLayout.luau`, `src/server/World/*`, `src/client/World/*`, `art/world/*` |
| Nhạc, tiếng động | `src/client/Audio/*`, `AudioIds.luau`, `art/audio/*` |
| Đo lag trong Studio | `src/client/Perf.luau` (dòng chữ nhỏ góc trái dưới) |

Bản đồ thế giới trong game: `05-hinh-duyet/the-gioi-ban-do.jpg`.

## Đường đi của một lần Hợp Hơi

```text
Giữ E -> BreathInput -> Remote BreathStart(targetId)
      -> RemoteHandlers -> BreathService (trừ máu ngọc mỗi 0,25 giây)
      -> FusionService (2 hơi thở khác hệ, cùng ngọc, lệch <= 1 giây, cách <= 30 stud)
      -> Remote FusionFired -> EffectsController -> Vfx/FireTornado.play
      -> CrystalService vỡ ngọc -> RewardService -> GrowthService (XP, cấp, tiến hóa)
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
- `tests/{adult,species,ride,vfx3,world,audio,economy,profile}.luau`: từng phần của Mốc 3 và 4.
- `art/youth/test_youth.luau`, `art/vfx/test.luau`: kiểm tra riêng chuyển động và hiệu ứng.
