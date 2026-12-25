# Hợp đồng Mốc 6 + 7

> **Đã làm xong 25/12/2026.** Giữ để tra tên remote, thuộc tính, giao diện module. Mã khác file này thì tin mã (`src/shared/{Remotes,Types,Config}.luau`). Bảng chia đội ở mục 2 chỉ còn là lịch sử; vài file trong đó đã gỡ.

Lập 25/12/2026. Dương yêu cầu làm Mốc 6 và 7 cùng lúc, **chú trọng combat**. File này chốt tên, dữ liệu và chủ của từng file để các đội chạy song song.
Luật chơi ở `06-CO-CHE-GAME-V2.md`. Hai file lệch nhau về **tên và giao diện mã** thì tin file này.
Ai thấy hợp đồng sai hoặc thiếu: nhắn điều phối (`main`), không tự đổi tên.

## 1. Quyết định bổ sung (tài liệu V2 còn hở)

| Việc | Chốt |
| --- | --- |
| Né | Nút **Lướt**: 14 stud trong 0,28 giây, miễn thương 0,35 giây, hồi 3 giây. Bộ: mọi giai đoạn, cả khi cưỡi. Phím Q (Shift trái cũng được), nút riêng trên điện thoại |
| Ngắm | Máy tính: theo con trỏ hoặc tâm màn hình, có hút nhẹ vào quái gần đường ngắm. Điện thoại, tay cầm: tự khóa quái gần nhất phía trước. Có công tắc "tự ngắm" |
| Phun hơi | Giữ là phun liên tục (bỏ nhịp 2 giây phun, 1 giây nghỉ). Hình nón trước miệng rồng, trúng tối đa 3 con, mỗi 0,2 giây một nhịp |
| Quái | Server chỉ giữ số và vị trí, **không tạo Part nào**. Client dựng hình và nội suy |
| Boss đầu | Ai cũng đánh được từ sớm; từ cấp 15 mới rớt Ấn |
| Vùng | Mọi vùng mở sẵn, bỏ giá 800 vàng của Động Ngọc |
| Ngọc, Bé Khói, Hợp Hơi hai người | Bỏ hẳn |
| Giới hạn khối | Nới từ 2.500 lên **5.000** khối phía server. Khối chỉ để trang trí phải gắn tag `DBBDecor` (CollectionService) để chế độ Máy yếu bỏ đi được |

## 2. Chia việc và chủ file

| Đội | Chủ file (tính từ `04-code/`) |
| --- | --- |
| **LOI** | `src/shared/{Config,Types,Remotes,GrowthRules,CombatRules,StatRules}.luau`, `src/shared/Balance/**`, `src/server/Rules/**`, `src/server/Repositories/**`, `src/server/{Main.server,RemoteHandlers}.luau`, `src/server/Services/**`, `tests/{run,economy,profile,balance,combat}.luau` |
| **DANH** (combat phía client) | `src/client/Combat/**`, `src/client/{Main.client,BreathInput,EffectsController,RideController,DragonController,CrystalView,HintRing,Partner,FusionFallback}.luau`, `tests/sim.luau`, `tests/clientcombat.luau` |
| **QUAI** | `art/mobs/**`, `src/shared/MeshData/Mob*.luau`, `src/client/Mobs/**` trừ `Mobs/Boss*`, `tests/mobs.luau` |
| **BOSS** (hình) | `art/boss/**`, `src/shared/MeshData/Boss*.luau`, `src/client/Mobs/Boss*.luau`, `tests/bossview.luau` |
| **CHIEU** (hiệu ứng) | `src/client/Vfx/**`, `art/vfx/**`, `src/shared/MeshData/Vfx*.luau`, `tests/{vfx3,skillfx}.luau` |
| **GIAODIEN** | `src/client/{Hud,UiKit,PanelKit,MenuBar,Strings,Palette,ProfileStore,DragonsPanel,BookPanel,EggPanel,DragonCard,StandPrompts,ElementPicker}.luau`, `src/client/Ui/**`, `tests/ui.luau` |
| **TOIUU** | `src/client/{Settings,SettingsPanel,Perf,WorldView}.luau`, `src/client/Quality/**`, `src/client/World/**` trừ `NestDress`, `tests/quality.luau` |
| **SAN** (chuồng, sảnh) | `src/server/World/{YardBuilder,NestKit}.luau`, `src/client/World/NestDress.luau`, `art/yard/**`, `src/shared/MeshData/Yard*.luau`, phần `Nests*` của `WorldLayout`, `tests/yard.luau` |
| **RUNG** (rừng tre, sân boss) | `src/server/World/{WorldBuilder,KarstShape,StructureKit,StructureBoxes}.luau`, `src/shared/{WorldLayout,BambooLayout}.luau` (trừ phần Nests), `art/bamboo/**`, `src/shared/MeshData/Bam*.luau`, `src/client/World/BambooDress.luau`, `tests/{world,congtrinh}.luau` |
| **TIENG** | `src/client/Audio/**`, `src/client/AudioBridge.luau`, `art/audio/**`, `../07-am-thanh/**`, `tests/audio.luau` |

Cần đổi file của đội khác: ghi vào báo cáo mục YÊU CẦU, kèm đoạn mã đề nghị. Module của đội khác chưa có thì nạp bằng `OptionalModules` hoặc `pcall(require)`, thiếu vẫn chạy.

## 3. Thuộc tính trên Player (server ghi, ai cũng đọc)

Giữ: `Element, Stage, Level, Xp, Species, Rarity, DragonName, Mounted, Idle, Nest`. Bỏ: `HelperElement, FusionReadyAt, Zone_<id>`.

Mới:

| Thuộc tính | Nghĩa |
| --- | --- |
| `Hp, HpMax, Mana, ManaMax` | số; mana cập nhật tối đa 4 lần mỗi giây |
| `XpNext` | kinh nghiệm cần cho cấp kế |
| `Skill1ReadyAt, Skill2ReadyAt, FusionReadyAt, DashReadyAt` | giờ server (`Workspace:GetServerTimeNow()`) |
| `DownUntil` | đang ngất thì là giờ tỉnh lại, không thì nil |
| `Area` | `"BiaRung" / "SuoiDomDom" / "RungSau" / "SanMocTinh"` hoặc nil |
| `CompanionSpecies, CompanionLevel, CompanionStage` | rồng phụ, nil nếu chưa có |
| `Stunned` | giờ hết bị trói, nil nếu không |
| `Points` | điểm chỉ số chưa cộng |

`FusionReadyAt` dùng lại tên cũ với nghĩa mới: giờ sẵn sàng của Hợp Hơi cá nhân.

## 4. Quái trên mạng

- Mỗi con là một `Configuration` tên = id (`"m12"`) trong `ReplicatedStorage.DBBMobs`. Thuộc tính: `Kind, Level, Hp, HpMax, State, Element, X, Y, Z, Yaw` (vị trí lúc sinh ra hoặc lúc đứng yên), `SlowUntil, FrozenUntil`. Boss thêm `Phase, Immune`. Người vào sau tự thấy, không cần gửi lại.
- `State`: `"Spawn" | "Idle" | "Walk" | "Windup" | "Attack" | "Stagger" | "Purify"`. Hạ xong: `State="Purify"` 1,2 giây rồi xóa Instance.
- Di chuyển: remote không tin cậy `MobMove`, `buffer` 10 lần mỗi giây, chỉ gửi cho người trong 260 stud. Mã hóa/giải mã ở `src/shared/MobCodec.luau` (LOI): `encode({ {n: number, x, y, z, yaw} }) -> buffer`, `decode(buffer) -> cùng dạng`; `n` là số trong id.
- `Kind`: `MangTinh, CuMoc, TreGay, TreTramDot` (tinh anh), `MocTinh` (boss), `GocTreMa` (gốc tre ma của chiêu 2), `ReTroi` (rễ đang trói một người, phun vào để cứu).
- `src/shared/Balance/Mobs.luau`: mỗi loại `{ level = {min,max}, hp, damage, speed, radius, height, aggro, leash, attack = { range, windup, shape, ... }, xp, gold, threshold }`.

## 5. Remote

Client gửi lên (server kiểm tra hết):

| Tên | Tham số |
| --- | --- |
| `BreathStart` / `BreathStop` / `BreathAim` | `(aim: Vector3)` / `()` / `(aim: Vector3)` tối đa 10 lần mỗi giây, không tin cậy |
| `SkillCast` | `(slot: 1 \| 2, aim: Vector3, targetId: string?)` |
| `FusionCast` | `(aim: Vector3, targetId: string?)` |
| `Dash` | `(direction: Vector3)` |
| `SpendPoints` | `(dragonId: string, add: {hp, atk, skill, mana})`, `AutoPoints(dragonId, on: boolean)`, `ResetPoints(dragonId)` |
| `SetCompanion` | `(dragonId: string \| nil)` |
| `Evolve` | `(dragonId: string)` |
| `EquipSeal` / `MergeSeals` / `ExchangeShards` | `(dragonId, sealId \| nil)` / `(kind, tier)` / `(kind)` |
| `TrackQuest` / `ClaimQuest` | `(questId)` |
| `Travel` | `(placeId: string)` về cổng vùng, ví dụ `"BiaRung"`, `"SanMocTinh"`, `"Plaza"`; cấm khi vừa đánh trong 5 giây |
| `UseWhistle` | `()` Còi Rồng Cổ |
| `SaveSettings` | `(patch: {[string]: any})` thay `SaveSetting` |
| `AdminAction` | `(action: string, args: {})` |

Server gửi xuống:

| Tên | Dữ liệu |
| --- | --- |
| `BreathBegan` / `BreathEnded` | `{key, element, aim, at}` / `{key}` |
| `BreathAims` | không tin cậy, hướng phun của người khác: `{ {key, aim} }` |
| `SkillFired` | `{key, skill, origin, aim, targets: {string}?, at, seed}` |
| `SkillDenied` | `{slot, reason: "Mana" \| "Cooldown" \| "Down" \| "Locked" \| "NoTarget"}` (NoTarget: Hợp Hơi mà không có quái trong 45 stud, không mất hồi chiêu) |
| `Hits` | không tin cậy, chỉ gửi người đánh: `{ {id, amount, kind: "Breath"\|"Skill"\|"Burn"\|"Fusion", strong: boolean} }` gộp mỗi 0,1 giây |
| `MobAct` | `{id, act, at, hitAt, shape, origin, yaw, range, radius, angle, points?}`. Vẽ vệt đỏ từ `at` tới `hitAt` |
| `PlayerHit` | `{amount, from: Vector3, kind, hp}` chỉ gửi người bị trúng |
| `PlayerDown` / `PlayerUp` | `{userId, by, untilAt}` / `{userId}` |
| `MobDown` | `{id, kind, position, by: {userId}}` |
| `Reward` | `{gold, xp, items: { {id, count} }?, position?, source}` |
| `LevelUp` | `{userId, level, points}` |
| `FusionStarted` | `{userId, pair, main, companion, origin, aim, at, duet: boolean}` |
| `BossEvent` | `{kind: "Soon"\|"Appear"\|"Phase"\|"Low"\|"Down"\|"Reset", boss, area, at, names?}` |
| `ZoneBless` | `{area, untilAt}` vùng sáng 10 phút |
| `Notice` | `(key, args?)` |
| `ProfileSync`, `Hatched`, `Evolved` | như cũ, `ProfileView` mở rộng ở mục 6 |

`shape`: `"Circle" | "Cone" | "Line" | "Ring"`. Ring: vòng lan từ tâm, `points` là các khe hở (góc, độ rộng).

## 6. Hồ sơ phiên bản 2 (LOI)

`Dragon` thêm: `stage: 1|2|3`, `stats: {hp, atk, skill, mana}`, `autoStats: boolean`, `overflowXp`, `sealId: string?`.
`Profile` thêm: `companionId`, `items: {[string]: number}`, `seals: { {id, kind, tier} }`, `bossShards: {[string]: number}`, `freeReset: boolean`, `quests: {active: {[string]: number}, done: {[string]: true}, tracked: string?}`, `bossKills`, `titles`, `whistleAt`, `settings: {[string]: any}` (danh sách khóa hợp lệ ở `ProfileSchema.SETTINGS`, có kiểm kiểu và biên).
Chuyển dữ liệu cũ: rồng cấp 10+ là Thiếu niên, 25+ là Trưởng thành. `ProfileView` gửi đủ các trường trên.
Vật phẩm: `NhuaThieng` (nhựa Mộc Tinh), `SuongQuen`, `LaTre` (nguyên liệu vùng).

## 7. Chiêu (số khởi điểm, LOI cân lại trong `Balance/Skills.luau`; CHIEU đọc từ đó, không chép số)

| id | Hệ, ô | Hình dạng | Số |
| --- | --- | --- | --- |
| `FireBall` | Lửa 1 | cầu bay rồi nổ, để lại lửa | nhanh 90, xa 60, nổ bán kính 8, lửa bán kính 6 trong 3 giây |
| `FireCoil` | Lửa 2 | rồng lửa xoáy lao thẳng, xuyên bầy | dài 45, rộng 9, 0,6 giây |
| `WindBlade` | Gió 1 | 3 nhát liềm xuyên | cách nhau 0,15 giây, nhanh 110, xa 55, rộng 5 |
| `WindVortex` | Gió 2 | bão hút quái, người lướt vào giữa | xa 40, bán kính 14, 2,5 giây, 5 nhịp |
| `IceLance` | Băng 1 | giáo đâm xuyên, làm chậm | nhanh 120, xa 60, rộng 4, chậm 40% trong 3 giây |
| `IceGarden` | Băng 2 | hoa băng nở quanh mình | trễ 0,35 giây, bán kính 16, đóng băng 2 giây (boss chỉ chậm) |
| `StormChain` | Sét 1 | xích sét nhảy 4 mục tiêu | xa 45, nhảy tối đa 18, mỗi bước 0,08 giây |
| `StormStep` | Sét 2 | dịch chuyển, nổ hai đầu | xa 30, nổ bán kính 9, trễ 0,1 giây |

Hợp Hơi `pair`: `FireTornado, SteamSpring, PlasmaCannon, CrystalRain, AuroraSnow, ThunderSpout, Resonance`. Mốc 7 bắt buộc đẹp ở `FireTornado` và màn hợp thể 3,2 giây; các cặp khác dùng hiệu ứng tạm nhưng **khác nhau rõ và chạy được**.

## 8. Giao diện module

```lua
-- QUAI và BOSS: src/client/Mobs/MobAnimator.luau (QUAI), Mobs/BossAnimator.luau (BOSS), cùng giao diện
MobAnimator.new(kind: string, parent: Instance, quality: string) -> Mob   -- có thể yield lúc dựng
mob.model, mob.height, mob.radius
mob:SetPose(cf: CFrame)            -- chân, gọi mỗi khung
mob:SetState(state: string)        -- như mục 4, thêm "Frozen"
mob:SetSpeed(studsPerSecond: number)
mob:Act(act: string, seconds: number)   -- gồng rồi ra đòn, trúng đúng lúc hết `seconds`
mob:Hurt(direction: Vector3, strength: number)  -- 0..1: giật, nghiêng, nén rồi nảy lại
mob:Flash()                        -- chớp trắng 0,08 giây, tối đa 3 lần mỗi giây khi bật giảm hiệu ứng
mob:GetAnchor(name): CFrame        -- "Head","Center","Mouth","Foot"
mob:Update(dt); mob:Destroy()

-- CHIEU: src/client/Vfx/Skills.luau
Skills.play(skill: string, ctx: { origin, aim, getMouth: () -> CFrame, getTargets: (() -> {Vector3})?, element, quality, reduced, mine: boolean, seed }) -> { Stop: (self) -> () }
Skills.preload(element, quality)
-- src/client/Vfx/HitFx.luau
HitFx.hit(element, position: Vector3, normal: Vector3, kind: "Breath"|"Skill"|"Fusion", opts)
HitFx.purify(position: Vector3, height: number, opts)   -- quái tan thành đom đóm bay về phía người hạ
HitFx.levelUp(getCFrame, element, opts); HitFx.dash(from: CFrame, to: CFrame, element, opts); HitFx.heal(...)
-- src/client/Vfx/Telegraph.luau
Telegraph.show(act: MobAct, opts: { strong: boolean, reduced: boolean }) -> { Stop }   -- vệt báo đòn mục 5
-- src/client/Vfx/FusionScene.luau
FusionScene.play(ctx: { pair, mainKey, getMain: () -> CFrame, main, companion, aim, at, duet, quality, reduced }) -> { castAt: number, Stop }
-- Vfx/Breath.start giữ nguyên chữ ký, nay phải chạy được không giới hạn thời gian

-- DANH: src/client/Combat/
MobView.nearest/inRay/positionOf(id)/list()   -- thay CrystalView
Combat.isHolding(), Combat.cooldown(slot): number (0..1), Combat.target(): string?, Combat.press(action), Combat.release(action)
-- action: "Breath" | "Skill1" | "Skill2" | "Fusion" | "Dash". GIAODIEN gọi press/release từ nút cảm ứng.
Feedback.*  số sát thương, khựng, rung camera, viền đỏ

-- GIAODIEN: src/client/Ui/
CombatHud.init(gui); CombatHud.step(dt, view)
BossBar, QuestTracker, StatPanel, EvolvePanel, SealPanel, DownScreen, AdminPanel, MapPanel: init(gui), toggle()

-- TOIUU: src/client/Settings.luau
Settings.get(key): any; Settings.set(key, value); Settings.onChanged(key, fn) -> disconnect
Settings.quality(), Settings.reduced() giữ nguyên. Khóa: mục 9.

-- RUNG: src/shared/BambooLayout.luau (số thuần, lune chạy được)
BambooLayout.Areas = { {id, vi, en, x, z, radius, levelMin, levelMax} }  -- 3 khu + SanMocTinh
BambooLayout.areaAt(x, z): string?
BambooLayout.Spawns = { {area, kind, x, y, z, radius, count} }
BambooLayout.Arena = { x, y, z, radius }
BambooLayout.Gates = { [placeId]: {x, y, z, yaw} }
BambooLayout.groundAt(x, z): number      -- độ cao mặt đất thật, quái đứng theo đây
BambooLayout.walkable(x, z): boolean
```

## 9. Khóa cài đặt (TOIUU làm, LOI kiểm tra, ai cũng đọc qua `Settings.get`)

Âm thanh: `volMaster, volMusic, volSfx, volDragon, volUi` (0..1), `muteUnfocused`.
Hình: `quality` (`"Auto"|"High"|"Medium"|"Light"|"Potato"`), `viewDistance` (0..1), `shadows`, `othersFx` (`"Full"|"Reduced"|"Off"`), `damageNumbers`, `showFps`, `decor`, `outlines`, `water`, `particles` (0..1).
Điều khiển: `camSensitivity, invertFly, holdBreath, autoAim, touchScale, touchLayout, haptics, keys`. `touchLayout`: `"Right"` sát góc, `"Left"` lùi vào trong. Độ nhạy và đảo trục nhân vào phần góc script camera của Roblox vừa xoay (`FlightModel.turn`), nên có tác dụng cho chuột, chạm, tay cầm.
Dễ tiếp cận: `reducedEffects, cameraShake, textScale, colorBlind, strongTelegraph`. `textScale` từ 1 tới 1,4, chữ chỉ lớn tới khi đầy khung (`UiKit`).
Giao diện: `language` (`"vi"|"en"`), `compactHud, hideNames, hideHud`. Khác: `skipSeenCutscenes`.

`"Potato"` là **chế độ Máy yếu**: tắt bóng, bỏ `DBBDecor`, tầm nhìn ngắn, rồng người khác dùng bản nhẹ, không viền, hạt 25%, không dựng những mesh không cần. **Chế độ thường không được xấu đi vì chế độ này.**

## 10. Chuẩn combat "đã tay" (điều phối chấm theo đây)

1. Bấm tới lúc thấy phản hồi trên máy mình: dưới 0,1 giây. Client chạy trước, server sửa sau.
2. Mỗi nhịp trúng có đủ: chớp trắng, tia theo hệ, số nảy, tiếng, quái giật theo hướng đòn.
3. Đòn nặng (chiêu, hạ quái): khựng 0,05 giây, rung camera nhẹ, tiếng trầm. Tắt được. Tối đa 0,3 giây.
4. Quái có phản ứng ở mọi trạng thái; bị hạ thì tan thành đom đóm bay về người hạ, kèm vảy vàng nảy ra.
5. Đòn của quái luôn báo trước, vệt đỏ khớp đúng vùng trúng thật.
6. Đánh 4 con cùng lúc vẫn đọc được: hiệu ứng của mình không che kín quái.
7. Bốn hệ đánh thấy khác nhau rõ, không chỉ khác màu.
8. Không khung hình nào trên 25 ms trên máy này khi có 12 quái và 4 người giả.

## 11. Luật chung

Theo `03-QUY-UOC.md` và `05-BAI-HOC-KY-THUAT.md`, nhất là: cấm đổi `MeshPart.Size` theo khung hình, Neon nhân 0,6, một vòng lặp client, `--!strict`, chú thích tiếng Việt ngắn, chữ hiện ra nằm trong `Strings.luau` (gửi khóa và hai thứ tiếng cho GIAODIEN trong báo cáo, tạm thời dùng `pcall`).
Quái dễ thương hơi nghịch, không ghê, không máu.
