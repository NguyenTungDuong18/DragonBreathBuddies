# Nguồn âm và công thức (Mốc 7B)

Mọi tiếng động dùng bản **thu thật** trên Creator Store, chỉ của người đăng `ProSoundEffects` hoặc `Roblox`, phát bằng mã, không tải file về. Nhạc giữ nguyên, xem `AUDIO-HUONG-DAN.md`.

**Trạng thái tải (Studio, 25/12/2026):** mọi mã ở bảng "Bản thu" đã được hỏi lại bằng `GetProductInfo` (đúng người đăng, đúng loại Audio) và nạp thật (`IsLoaded`, `TimeLength` khớp cột Giây). Không mã nào lỗi.

**Chưa kiểm:** nghe bằng tai. Máy chỉ đo được độ to, đỉnh và phổ; hay hay dở chờ Dương ở bảng Thử nghiệm > Âm A/B (A mới, B cũ).

**Nạp và bộ nhớ:** `AudioController.preloadStep` chỉ nạp trước thứ sắp dùng: giao diện, gầm và trứng lúc vào; đòn, hơi, chiêu của đúng hệ khi có rồng; quái khi vào rừng; Mộc Tinh khi vào sân; Hợp Hơi khi có rồng phụ. Gói tiếng cũ chỉ nạp khi chọn bản B. Đo chơi thật 176 giây (kể cả nhạc): 66 MB lúc vào, 130 MB sau khi đánh; trước đó nạp hết một lượt là 172 MB ngay từ đầu.

## Thêm hoặc đổi một tiếng
1. Tìm trên Creator Store, chỉ lấy hai người đăng trên. Ghi `Khóa mã` vào `art/audio/tieng_that.txt`.
2. Trong Studio (Edit) chạy `art/audio/do_tieng.luau`, dán kết quả vào `do_tieng.tsv`.
3. Viết công thức ở `src/client/Audio/Recipes.luau`, rồi chạy `python art/audio/ghi_library.py` để sinh lại `Library.luau` và bảng dưới.
4. Đo cả tiếng đã chồng lớp bằng `art/audio/do_tron.luau`, dán vào `do_tron.tsv`, chạy lại bước 3. Chạy `tests/audio`.

<!-- BẢNG TỰ SINH: art/audio/ghi_library.py -->

## Công thức từng tiếng

Mỗi lớp: bản thu (thay phiên) và cách xử lý. `at` trễ, `pitch` tốc độ, `eq` trầm/trung/cao dB, `cut` lấy ngần ấy giây, `fade` tắt dần.

| Nhóm | Tiếng | Lớp | Bản thu | Xử lý |
|---|---|---|---|---|
| Hit | HitFireLight | 1 | Flame1, Flame2, Flame3 | pitch = 0.9, eq = { -2, 3, 0 }, cut = 0.4, fade = 0.15, vary = 0.07 |
|  |  | 2 | BodyHit1, BodyHit2, BodyHit4 | pitch = 1.1, volume = 0.42 |
| Hit | HitIceLight | 1 | IceShatter1, IceShatter4, IceShatter3 | pitch = 1.12, volume = 0.85, eq = { 0, 1, -6 }, cut = 0.3, vary = 0.07 |
|  |  | 2 | BodyHit1, BodyHit2, BodyHit4 | pitch = 1.1, volume = 0.42 |
| Hit | HitStormLight | 1 | Zap2, Zap3, Zap4, Zap5 | pitch = 0.72, volume = 0.75, eq = { 0, 4, -9 }, cut = 0.35, vary = 0.07 |
|  |  | 2 | BodyHit1, BodyHit2, BodyHit4 | volume = 0.42 |
| Hit | HitWindLight | 1 | BambooSwish3, BambooSwish4, BambooSwish6 | pitch = 0.85, vary = 0.08 |
|  |  | 2 | BodyHit1, BodyHit3, BodyHit4 | pitch = 1.05, volume = 0.42, cut = 0.35 |
| Hit | HitFireHeavy | 1 | SharpPunch1, SharpPunch2, SharpPunch3 | pitch = 0.85, eq = { 0, 3, -2 } |
|  |  | 2 | FireBall2, FireBall3, FireBall4 | pitch = 0.9, eq = { -4, 5, 2 }, cut = 1.1, fade = 0.4 |
|  |  | 3 | MetalWhomp1, MetalWhomp2, MetalWhomp3 | pitch = 0.75, volume = 0.4 |
| Hit | HitIceHeavy | 1 | SharpPunch1, SharpPunch2, SharpPunch3 | pitch = 0.9, eq = { 0, 3, -4 } |
|  |  | 2 | IceShatter2, IceShatter3, IceShatter6 | pitch = 0.82, volume = 0.75, eq = { 0, 0, -5 }, cut = 1 |
|  |  | 3 | MetalWhomp1, MetalWhomp2, MetalWhomp3 | pitch = 0.85, volume = 0.4 |
| Hit | HitStormHeavy | 1 | SharpPunch1, SharpPunch2, SharpPunch3 | pitch = 0.9, eq = { 0, 3, -4 } |
|  |  | 2 | StaticZap1, StaticZap2 | pitch = 0.8, volume = 0.9, eq = { 0, 0, -4 }, cut = 1, fade = 0.4 |
|  |  | 3 | MetalWhomp1, MetalWhomp2, MetalWhomp3 | pitch = 0.7, volume = 0.45 |
| Hit | HitWindHeavy | 1 | SharpPunch1, SharpPunch2, SharpPunch3 | pitch = 0.95, eq = { 0, 3, -3 } |
|  |  | 2 | AiryPass1, AiryPass2, AiryPass4 | pitch = 0.75, volume = 0.75 |
|  |  | 3 | MetalWhomp1, MetalWhomp2, MetalWhomp3 | pitch = 0.9, volume = 0.45 |
| Hit | PlayerHurt | 1 | PunchThud1, PunchThud2, PunchThud3 | pitch = 0.95 |
|  |  | 2 | BodyFall2, BodyFall3, BodyFall4 | pitch = 1.1, volume = 0.95, cut = 0.35 |
|  |  | 3 | SubBoom1, SubBoom2 | pitch = 1.3, volume = 0.35, cut = 0.6, fade = 0.3 |
| Hit | Heartbeat | 1 | Whomp1, Whomp2 | pitch = 0.95 |
|  |  | 2 | Whomp4 | at = 0.17, pitch = 0.85, volume = 0.75 |
| Hit | PlayerDown | 1 | BodyFall2 | pitch = 0.85 |
|  |  | 2 | SubBoom1 | pitch = 0.8, volume = 0.7, fade = 0.5 |
|  |  | 3 | LionTired4 | at = 0.12, pitch = 0.7, volume = 0.5, eq = { 2, 0, -8 }, fade = 0.6 |
| Hit | PlayerUp | 1 | Suck1, Suck3 | pitch = 0.9, volume = 0.7 |
|  |  | 2 | Chimes4 | at = 0.1, pitch = 0.9, volume = 0.45, eq = { 0, 0, -5 }, cut = 1.8, fade = 0.8 |
|  |  | 3 | CubRoar1 | at = 0.35, pitch = 1.1, volume = 0.45, skip = 0.3 |
| Roar | AdultRoar | 1 | LionLunge1, LionLunge2, TigerRoar4 | pitch = 0.62, eq = { 0, 4, -5 }, drive = 0.1, skip = 0.1, cut = 2.2, fade = 0.7 |
|  |  | 2 | CrabMonster2, BeastMix3 | at = 0.05, pitch = 0.5, volume = 0.65, eq = { 0, 2, -10 }, skip = 0.25, cut = 1.8, fade = 0.8 |
|  |  | 3 | ElephantRoar4, ElephantRoar5 | at = 0.1, pitch = 0.55, volume = 0.4, eq = { 2, -3, -14 }, cut = 2, fade = 0.9 |
|  |  | 4 | ThunderLow1, ThunderLow2 | at = 0.08, pitch = 0.7, volume = 0.45, eq = { 2, -4, -16 }, cut = 2.7, fade = 1.2 |
| Roar | AdultGrowl | 1 | LionSnarl1, LionSnarl2, LionSnarl3 | pitch = 0.58, eq = { 1, 3, -7 }, skip = 0.12, cut = 1.5, fade = 0.5 |
|  |  | 2 | LionTired1, LionTired2, LionTired4 | at = 0.06, pitch = 0.5, volume = 0.65, eq = { 4, -3, -14 }, cut = 1.2, fade = 0.5 |
|  |  | 3 | ThunderLow4, ThunderLow6 | pitch = 0.6, volume = 0.35, eq = { 2, -4, -16 }, cut = 1.3, fade = 0.6 |
| Roar | AdultBreathe | 1 | LionTired1, LionTired2, LionTired3 | pitch = 0.55, volume = 0.9, eq = { 3, -2, -10 }, cut = 1.4, fade = 0.5 |
|  |  | 2 | BullBreath1, BullBreath2 | at = 0.05, pitch = 0.45, volume = 0.4, eq = { 0, 0, -8 }, fade = 0.3 |
| Roar | YouthCall | 1 | LionBlast2, LionBlast4, LionLunge3 | pitch = 0.88, eq = { -2, 3, -4 }, cut = 1.7, fade = 0.4 |
|  |  | 2 | CubRoar1, CubRoar4 | at = 0.03, pitch = 0.75, volume = 0.7, skip = 0.3, cut = 1.1, fade = 0.3 |
|  |  | 3 | LionSnarl1, LionSnarl2 | at = 0.08, pitch = 0.75, volume = 0.4, eq = { 3, 0, -9 }, cut = 1.3, fade = 0.5 |
| Roar | BabyChirp | 1 | CubRoar2, CubRoar3, CubRoar4, CubRoar6 | pitch = 1.32, volume = 0.9, vary = 0.07, skip = 0.35, cut = 0.8 |
|  |  | 2 | Whinny3, Whinny4, Whinny5 | at = 0.03, pitch = 0.72, volume = 0.18, eq = { 0, 0, -9 }, vary = 0.07 |
| Roar | BabyPeek | 1 | CubGrowl1, CubGrowl2, CubGrowl3 | pitch = 1.42, vary = 0.06, cut = 0.8, fade = 0.2 |
|  |  | 2 | Whinny5, Whinny6 | at = 0.1, pitch = 0.7, volume = 0.15, eq = { 0, 0, -9 } |
| Roar | BabyShake | 1 | FoliageCrunch1, FoliageCrunch3 | pitch = 1.1, volume = 0.45, eq = { 0, 0, -6 }, cut = 0.6 |
|  |  | 2 | CubGrowl2, CubGrowl4 | at = 0.08, pitch = 1.5, volume = 0.9, cut = 0.8, fade = 0.2 |
| Wind | FlightWindLo | 1 | CloudSwirl2 | pitch = 0.82, eq = { 0, 0, -12 } |
|  |  | 2 | Plasma2 | pitch = 0.62, volume = 0.5, eq = { 0, -2, -16 } |
| Wind | FlightWindHi | 1 | Plasma1 | pitch = 0.82, volume = 0.9, eq = { -2, 0, -10 } |
|  |  | 2 | CloudSwirl1 | pitch = 0.95, volume = 0.6, eq = { 2, -3, -18 }, cut = 31 |
| Wind | FlightSwoosh | 1 | AiryPass1, AiryPass2, AiryPass4 | pitch = 0.72, eq = { 2, 0, -6 }, vary = 0.08, fade = 0.3 |
|  |  | 2 | BoomPass1, BoomPass2, BoomPass3 | volume = 0.5, cut = 1.6, fade = 0.6 |
| Egg | EggShake | 1 | Shell1, Shell2, Shell3 | pitch = 0.9, volume = 0.8, eq = { 2, 0, -5 }, cut = 0.8, fade = 0.25 |
|  |  | 2 | Whomp1, Whomp2, Whomp3 | pitch = 1.1, volume = 0.6 |
| Egg | EggCrack1 | 1 | EggCrunch1, EggCrunch2 | pitch = 0.78, volume = 0.8, eq = { 2, 3, -6 } |
|  |  | 2 | Shale3 | volume = 0.6, cut = 0.35 |
|  |  | 3 | Whomp2 | volume = 0.5 |
| Egg | EggCrack2 | 1 | EggCrunch4, EggCrunch3 | pitch = 0.7, volume = 0.8, eq = { 2, 3, -7 } |
|  |  | 2 | Shale2 | pitch = 0.85, volume = 0.8 |
|  |  | 3 | BodyHit2 | pitch = 0.9, volume = 0.6 |
| Egg | EggCrack3 | 1 | EggCrunch2 | pitch = 0.62, volume = 0.8, eq = { 2, 3, -8 } |
|  |  | 2 | Shale5 | pitch = 0.75 |
|  |  | 3 | MetalWhomp1 | pitch = 0.9, volume = 0.6 |
| Egg | EggHold | 1 | EnergyRumble | pitch = 1.15, volume = 0.9, eq = { 0, 0, -8 } |
| Egg | EggBurst | 1 | Shale1 | pitch = 0.72 |
|  |  | 2 | PowerBoom3 | pitch = 1.05, volume = 0.65, fade = 0.3 |
|  |  | 3 | SubBoom2 | volume = 0.65, fade = 0.4 |
|  |  | 4 | EggCrunch6 | at = 0.05, pitch = 0.8, volume = 0.45, eq = { 0, 2, -8 }, cut = 2.2, fade = 0.9 |
|  |  | 5 | Chimes3 | at = 0.15, pitch = 0.85, volume = 0.25, eq = { 0, 0, -8 }, cut = 2, fade = 0.9 |
| Egg | HatchReveal_Common | 1 | Whomp4 | pitch = 0.9, volume = 0.8 |
|  |  | 2 | Chimes4 | volume = 0.5, eq = { 0, 0, -6 }, cut = 2, fade = 1 |
|  |  | 3 | Suck3 | pitch = 0.8, volume = 0.4 |
| Egg | HatchReveal_Rare | 1 | MetalWhomp3 | pitch = 0.85, volume = 0.8 |
|  |  | 2 | Chimes4 | pitch = 0.9, volume = 0.5, eq = { 0, 0, -6 }, cut = 2.4, fade = 1 |
|  |  | 3 | Shimmer3 | at = 0.08, pitch = 0.75, volume = 0.3, eq = { 0, 3, -10 }, cut = 2, fade = 1 |
| Egg | HatchReveal_Epic | 1 | SubBoom1 | volume = 0.9, fade = 0.5 |
|  |  | 2 | GongWhoosh2 | pitch = 0.85, volume = 0.6, fade = 0.6 |
|  |  | 3 | Chimes3 | at = 0.2, pitch = 0.85, volume = 0.35, eq = { 0, 0, -7 }, cut = 3.4, fade = 1.2 |
| Egg | HatchReveal_Legendary | 1 | PowerBoom3 | pitch = 0.85, volume = 0.9, fade = 0.4 |
|  |  | 2 | Gong1 | pitch = 0.85, volume = 0.6, cut = 3.4, fade = 1.8 |
|  |  | 3 | Shimmer4 | at = 0.15, pitch = 0.7, volume = 0.3, eq = { 0, 3, -11 }, cut = 2.8, fade = 1.2 |
|  |  | 4 | CrabMonster2 | at = 0.25, pitch = 0.6, volume = 0.3, eq = { 3, -2, -12 }, cut = 1.8, fade = 0.8 |
| Egg | HatchReveal_Mythic | 1 | PowerBoom2 | pitch = 0.95, cut = 4, fade = 1.5 |
|  |  | 2 | Gong2 | pitch = 0.65, volume = 0.6, cut = 2.8, fade = 1.6 |
|  |  | 3 | Cymbal3 | pitch = 0.62, volume = 0.35, eq = { 0, 0, -11 }, cut = 2.7, fade = 1.5 |
|  |  | 4 | Shimmer2 | at = 0.2, pitch = 0.75, volume = 0.3, eq = { 0, 3, -12 }, cut = 3.2, fade = 1.4 |
|  |  | 5 | ThunderLion1 | at = 0.25, pitch = 0.65, volume = 0.45, eq = { 3, -2, -12 }, cut = 2.7, fade = 1.2 |
| Moment | LevelUp | 1 | Gong3 | pitch = 1.05, volume = 0.75, eq = { 2, 0, -7 }, fade = 0.5 |
|  |  | 2 | SubBoom2 | pitch = 1.15, volume = 0.7, fade = 0.4 |
|  |  | 3 | Chimes4 | at = 0.08, pitch = 1.05, volume = 0.45, eq = { 0, 0, -6 }, fade = 1 |
| Moment | EvolveStart | 1 | BuildUp1 | pitch = 0.85, volume = 0.8, eq = { 2, 0, -8 }, fade = 0.5 |
|  |  | 2 | Suction2 | at = 0.5, volume = 0.6, eq = { 0, 0, -6 }, cut = 1.9, fade = 0.2 |
|  |  | 3 | CymbalSwell2 | pitch = 1.25, volume = 0.7, eq = { 0, 0, -6 }, fade = 0.2 |
| Moment | EvolveReveal | 1 | PowerBoom1 | eq = { -1, 2, 0 }, pitch = 0.88, fade = 0.9 |
|  |  | 2 | SonicBoom1 | volume = 0.6, fade = 0.7 |
|  |  | 3 | Cymbal3 | pitch = 0.75, volume = 0.35, eq = { 0, 0, -10 }, cut = 3.2, fade = 1.6 |
|  |  | 4 | ThunderLow1 | at = 0.1, pitch = 0.75, volume = 0.5, eq = { 2, -3, -14 }, cut = 3, fade = 1.2 |
| Moment | XpTick | 1 | TempleSmall1, TempleSmall2, TempleSmall3 | pitch = 0.85, volume = 0.8, vary = 0.01 |
| Moment | Gold | 1 | Coin1, Coin2, Coin4 | pitch = 0.5, volume = 0.8, eq = { 0, 2, -6 }, vary = 0.02, cut = 0.5, fade = 0.2 |
|  |  | 2 | TempleSoft1, TempleSoft3, TempleSoft5 | pitch = 0.7, volume = 0.45, vary = 0.02 |
| Moment | Heart | 1 | CubGrowl2 | pitch = 1.35, volume = 0.7, cut = 0.6, fade = 0.2 |
|  |  | 2 | Chimes4 | pitch = 1.05, volume = 0.45, eq = { 0, 0, -6 }, cut = 1.4, fade = 0.7 |
| Breath | BreathStartFire | 1 | Flame1, Flame2, Flame3 | pitch = 0.78, eq = { 0, 2, 0 } |
|  |  | 2 | FireBall2, FireBall4 | volume = 0.7, eq = { -3, 4, 1 }, cut = 1, fade = 0.4 |
|  |  | 3 | LionBlast1, LionBlast3 | pitch = 0.55, volume = 0.4, eq = { 3, 0, -10 }, cut = 0.6, fade = 0.4 |
| Breath | BreathLoopFire | 1 | FireWhooshLoop | pitch = 0.9, eq = { 0, 2, 0 } |
|  |  | 2 | MachoFire | pitch = 0.95, volume = 0.6, eq = { -5, 5, 2 } |
| Breath | BreathEndFire | 1 | FlameLick1, FlameLick2 | pitch = 0.82, eq = { -2, 3, 0 }, skip = 0.15, fade = 0.4 |
|  |  | 2 | SteamAir1 | pitch = 0.7, volume = 0.2, eq = { 0, 2, -10 }, cut = 0.7, fade = 0.4 |
| Breath | BreathStartIce | 1 | Suck1, Suck3 | pitch = 0.95, eq = { 0, 0, -3 } |
|  |  | 2 | IceShatter1, IceShatter3 | pitch = 1.1, volume = 0.6, eq = { 0, 0, -6 }, cut = 0.4 |
|  |  | 3 | LionBlast1, LionBlast3 | pitch = 0.6, volume = 0.35, eq = { 3, 0, -10 }, cut = 0.6, fade = 0.4 |
| Breath | BreathLoopIce | 1 | WaterWake2 | pitch = 0.95, eq = { -2, 0, -5 } |
|  |  | 2 | IceFreeze2 | pitch = 0.85, volume = 0.18, eq = { 0, 0, -10 } |
| Breath | BreathEndIce | 1 | SteamAir1 | pitch = 0.8, volume = 0.9, eq = { 0, 3, -10 }, cut = 1, fade = 0.5 |
|  |  | 2 | IceBits1, IceBits2 | at = 0.05, pitch = 0.95, volume = 0.5, eq = { 0, 0, -9 }, cut = 0.7, fade = 0.3 |
| Breath | BreathStartStorm | 1 | StaticZap2, StaticZap1 | pitch = 0.95, eq = { 0, 0, -4 }, cut = 0.9, fade = 0.4 |
|  |  | 2 | Zap2, Zap5 | pitch = 0.65, volume = 0.4, eq = { 0, 4, -10 } |
|  |  | 3 | LionBlast1, LionBlast3 | pitch = 0.6, volume = 0.35, eq = { 3, 0, -10 }, cut = 0.6, fade = 0.4 |
| Breath | BreathLoopStorm | 1 | MagicGlow | pitch = 0.8, volume = 0.85, eq = { 0, 0, -9 } |
|  |  | 2 | ForceField | volume = 0.75 |
| Breath | BreathEndStorm | 1 | Zap3, Zap4 | pitch = 0.62, volume = 0.9, eq = { 0, 4, -10 } |
|  |  | 2 | Whomp4 | volume = 0.5 |
| Breath | BreathStartWind | 1 | BambooSwish3, BambooSwish4 | pitch = 0.65 |
|  |  | 2 | AiryPass1, AiryPass4 | pitch = 0.85, volume = 0.9 |
|  |  | 3 | LionBlast1, LionBlast3 | pitch = 0.6, volume = 0.35, eq = { 3, 0, -10 }, cut = 0.6, fade = 0.4 |
| Breath | BreathLoopWind | 1 | Plasma1 | pitch = 1.05, eq = { 0, 0, -6 } |
|  |  | 2 | CloudSwirl3 | pitch = 1.2, volume = 0.65, eq = { 0, 0, -10 } |
| Breath | BreathEndWind | 1 | AiryPass2, AiryPass5 | pitch = 0.8, skip = 0.12, fade = 0.4 |
|  |  | 2 | BoomPass2 | volume = 0.3, cut = 1, fade = 0.4 |
| Breath | BreathEmpty | 1 | LionTired3, LionTired2 | pitch = 0.8, volume = 0.8, eq = { 2, 0, -8 }, cut = 0.8, fade = 0.3 |
|  |  | 2 | SteamAir1 | pitch = 0.75, volume = 0.3, eq = { 0, 3, -10 }, cut = 0.8, fade = 0.5 |
| Breath | BreathReady | 1 | Suck2, Suck1 | pitch = 1.15, volume = 0.7 |
|  |  | 2 | TempleSmall2 | at = 0.1, pitch = 0.95, volume = 0.6 |
| Skill | FireBallCast | 1 | Flame1, Flame2, Flame3 | pitch = 0.72, eq = { 0, 3, 0 } |
|  |  | 2 | BoomPass1, BoomPass2, BoomPass3 | pitch = 1.2, volume = 0.35, cut = 1.6, fade = 0.6 |
|  |  | 3 | LionBlast1, LionBlast2, LionBlast3 | pitch = 0.5, volume = 0.4, eq = { 3, 0, -10 }, cut = 0.6, fade = 0.4 |
| Skill | FireBallBlast | 1 | DirtBoom2, DirtBoom3, DirtBoom4 | pitch = 0.85, eq = { 0, 2, -3 }, cut = 1.1, fade = 0.4 |
|  |  | 2 | FireBall2, FireBall3, FireBall4 | pitch = 0.75, eq = { -4, 5, 1 }, fade = 0.4 |
|  |  | 3 | SonicBoom1 | volume = 0.45, cut = 1.2, fade = 0.5 |
| Skill | FireCoilCast | 1 | Flame2, Flame3, Flame1 | pitch = 0.68, eq = { 0, 3, 0 } |
|  |  | 2 | FireWhoosh2, FireWhoosh4 | volume = 0.8, eq = { -5, 5, 2 }, cut = 1.6, fade = 0.6 |
|  |  | 3 | LionSnarl1, LionSnarl2 | pitch = 0.55, volume = 0.35, eq = { 3, 0, -10 }, cut = 0.8, fade = 0.4 |
| Skill | FireCoilBlast | 1 | PowerBoom3 | pitch = 1, eq = { -2, 4, 0 }, fade = 0.3 |
|  |  | 2 | FireBall4, FireBall2, FireBall3 | pitch = 0.7, eq = { -4, 5, 1 }, fade = 0.5 |
|  |  | 3 | FireWhoosh2, FireWhoosh4 | pitch = 0.8, volume = 0.6, eq = { -4, 5, 2 }, cut = 1.8, fade = 0.8 |
| Skill | WindBladeCast | 1 | BambooSwish4, BambooSwish3, BambooSwish6 | pitch = 0.75 |
|  |  | 2 | SwordSwish1 | pitch = 0.62, volume = 0.45, eq = { 0, 0, -10 }, vary = 0.08 |
|  |  | 3 | AiryPass1, AiryPass2, AiryPass4 | pitch = 0.95, volume = 0.65 |
| Skill | WindBladeBlast | 1 | WoodChop1, WoodChop3, WoodChop4 | pitch = 0.8, eq = { 2, 0, -5 } |
|  |  | 2 | Slash1, Slash2 | pitch = 0.65, volume = 0.45, eq = { 0, 2, -10 } |
|  |  | 3 | MetalWhomp1, MetalWhomp2, MetalWhomp3 | pitch = 0.85, volume = 0.6 |
| Skill | WindVortexCast | 1 | BambooSwish6, BambooSwish4 | pitch = 0.6, volume = 0.8 |
|  |  | 2 | HowlWind1, HowlWind3, HowlWind4 | volume = 0.9, cut = 2.4, fade = 0.9 |
|  |  | 3 | Suction1, Suction2, Suction3 | pitch = 1.1, volume = 0.45, eq = { 0, 0, -6 }, fade = 0.3 |
| Skill | WindVortexBlast | 1 | DirtBoom3, DirtBoom2 | pitch = 0.95, volume = 0.8, eq = { 0, 0, -5 }, cut = 0.9, fade = 0.4 |
|  |  | 2 | SonicBoom2 | pitch = 0.95, volume = 0.7, fade = 0.4 |
|  |  | 3 | AiryPass1, AiryPass2, AiryPass4 | pitch = 0.6, volume = 0.8 |
| Skill | IceLanceCast | 1 | IceDrop2, IceDrop3, IceDrop4 | pitch = 1.1, volume = 0.8, eq = { 0, 0, -4 } |
|  |  | 2 | AiryPass2, AiryPass4, AiryPass1 | pitch = 1.1, volume = 0.7 |
|  |  | 3 | Shimmer1, Shimmer3 | at = 0.04, pitch = 0.8, volume = 0.18, eq = { 0, 3, -11 }, cut = 1, fade = 0.6 |
| Skill | IceLanceBlast | 1 | IceShatter2, IceShatter3, IceShatter6 | pitch = 0.88, eq = { 0, 0, -4 } |
|  |  | 2 | BodyHit2, BodyHit3 | pitch = 0.85, volume = 0.5 |
|  |  | 3 | MetalWhomp1, MetalWhomp2, MetalWhomp3 | pitch = 0.9, volume = 0.4 |
| Skill | IceGardenCast | 1 | Whomp1, Whomp4 | pitch = 0.8, volume = 0.8 |
|  |  | 2 | IceCrackle1, IceCrackle2, IceCrackle3 | pitch = 0.75, volume = 0.6, eq = { 2, 0, -9 }, cut = 1.3, fade = 0.5 |
|  |  | 3 | AiryPass5, AiryPass2 | pitch = 0.65, volume = 0.6 |
| Skill | IceGardenBlast | 1 | IceShatter6, IceShatter2, IceShatter3 | pitch = 0.75, eq = { -2, 3, 0 } |
|  |  | 2 | SubBoom1, SubBoom2 | pitch = 1.1, volume = 0.5, fade = 0.4 |
|  |  | 3 | IceFreeze1 | pitch = 0.7, volume = 0.35, eq = { 0, 0, -10 }, cut = 1.3, fade = 0.6 |
| Skill | StormChainCast | 1 | StaticZap2, StaticZap1 | pitch = 1.05, eq = { 0, 0, -4 }, cut = 0.8, fade = 0.4 |
|  |  | 2 | Flash1, Flash2, Flash5 | pitch = 0.55, volume = 0.4, eq = { 0, 4, -11 }, cut = 0.5 |
|  |  | 3 | BoomPass1, BoomPass3 | pitch = 1.2, volume = 0.45, cut = 1.2, fade = 0.5 |
| Skill | StormChainBlast | 1 | StaticZap1, StaticZap2 | pitch = 0.9, eq = { 1, 0, -5 }, cut = 0.7, fade = 0.3 |
|  |  | 2 | MetalWhomp1, MetalWhomp2, MetalWhomp3 | pitch = 0.75, volume = 0.7 |
|  |  | 3 | LightningCrack3, LightningCrack4 | at = 0.02, pitch = 1.1, volume = 0.45, cut = 1.1, fade = 0.5 |
| Skill | StormStepCast | 1 | BambooSwish4, BambooSwish3 | pitch = 0.9, volume = 0.8 |
|  |  | 2 | Flash3, Flash1, Flash2 | pitch = 0.6, volume = 0.45, eq = { 0, 4, -11 }, cut = 0.4 |
|  |  | 3 | Suck1, Suck3 | pitch = 1.2, volume = 0.6 |
| Skill | StormStepBlast | 1 | Thunder2, LightningCrack3, LightningCrack4 | eq = { 2, 0, -4 }, cut = 1.7, fade = 0.8 |
|  |  | 2 | StaticZap1 | pitch = 0.8, volume = 0.6, eq = { 0, 0, -6 }, cut = 0.7, fade = 0.3 |
|  |  | 3 | SonicBoom1 | volume = 0.65, cut = 1.1, fade = 0.5 |
| Skill | NoMana | 1 | TempleSmall1, TempleSmall2, TempleSmall4 | pitch = 0.55 |
|  |  | 2 | Whomp1, Whomp2 | pitch = 1.1, volume = 0.6 |
| Skill | SkillReady | 1 | Suck1, Suck2, Suck3 | pitch = 1.2, volume = 0.6 |
|  |  | 2 | TempleSmall2, TempleSmall3 | at = 0.08, pitch = 0.9, volume = 0.7 |
| Boss | BossRoar | 1 | CrabMonster2, BeastMix3, TigerRoar5 | pitch = 0.45, eq = { 0, 4, -8 }, drive = 0.12, cut = 1.9, fade = 0.9 |
|  |  | 2 | ElephantRoar1, ElephantRoar5 | at = 0.08, pitch = 0.5, volume = 0.45, eq = { 1, -2, -14 }, cut = 1.9, fade = 1 |
|  |  | 3 | ThunderLow1, ThunderLow2, ThunderLow3 | at = 0.05, pitch = 0.62, volume = 0.4, eq = { 2, -4, -16 }, cut = 2.6, fade = 1.2 |
|  |  | 4 | TreeCrack1 | at = 0.1, pitch = 0.75, volume = 0.45, eq = { -3, 3, -4 }, cut = 2.8, fade = 1.2 |
| Boss | BossStep | 1 | MassiveStep2, MassiveStep4, MassiveStep5 | pitch = 0.85 |
|  |  | 2 | WoodBeam2, WoodBeam4, WoodBeam5 | pitch = 0.6, volume = 0.9, eq = { -4, 5, 0 } |
|  |  | 3 | QuakeDebris2, QuakeDebris3 | at = 0.05, volume = 0.6, eq = { -3, 3, 0 }, cut = 1.1, fade = 0.5 |
| Boss | BossSlam | 1 | FastPass1, FastPass2 | volume = 0.9, vary = 0 |
|  |  | 2 | DirtBoom2, DirtBoom3, DirtBoom4 | at = 0.18, pitch = 0.7, volume = 0.85, eq = { 0, 3, -3 }, cut = 1.3, fade = 0.5 |
|  |  | 3 | SonicBoom1, SonicBoom2 | at = 0.18, pitch = 0.85, volume = 0.65, fade = 0.7 |
|  |  | 4 | AxeWood1, AxeWood2, AxeWood3 | at = 0.18, pitch = 0.65, volume = 0.6, eq = { -2, 3, 0 } |
| Boss | BossRoots | 1 | QuakeCrack1, QuakeCrack2 | volume = 0.7, vary = 0, cut = 1.3, fade = 0.4 |
|  |  | 2 | DirtBoom2, DirtBoom3, DirtBoom4 | at = 0.9, pitch = 0.75, eq = { 2, 0, -4 }, cut = 1.2, fade = 0.5 |
|  |  | 3 | WoodCrash1, WoodCrash2, WoodCrash3 | at = 0.9, pitch = 0.75, volume = 0.75, eq = { 2, 0, -7 }, cut = 1.6, fade = 0.7 |
| Boss | BossThorns | 1 | AxeWood4, AxeWood1, AxeWood3 | pitch = 0.9 |
|  |  | 2 | WoodCrack1, WoodCrack2 | pitch = 0.75, volume = 0.6, eq = { 0, 0, -9 } |
|  |  | 3 | BambooSwish3, BambooSwish4, BambooSwish6 | pitch = 0.6, volume = 0.6 |
| Boss | BossStun | 1 | AxeWood2 | pitch = 0.6 |
|  |  | 2 | TreeCrack2 | at = 0.05, volume = 0.7, eq = { 0, 0, -4 }, cut = 3, fade = 1.2 |
|  |  | 3 | ElephantRoar1 | at = 0.15, pitch = 0.5, volume = 0.45, eq = { 4, -2, -14 }, cut = 1.8, fade = 0.9 |
| Boss | BossGong | 1 | Gong1, Gong2 | pitch = 0.62, cut = 2.7, fade = 1.8, vary = 0.01 |
|  |  | 2 | Gong3, Gong4 | pitch = 0.6, volume = 0.45, eq = { 3, 0, -10 }, fade = 0.6, vary = 0.01 |
|  |  | 3 | Tibet1, Tibet2 | pitch = 0.9, volume = 0.4, cut = 3.4, fade = 1.6, vary = 0.01 |
| Boss | BossPurify | 1 | PowerBoom1 | pitch = 0.8, fade = 1 |
|  |  | 2 | TreeCrack1 | volume = 0.6, cut = 3.6, fade = 1.4 |
|  |  | 3 | Gong1 | pitch = 0.75, volume = 0.45, cut = 3.2, fade = 1.8 |
|  |  | 4 | Chimes3 | at = 0.5, pitch = 0.8, volume = 0.3, eq = { 0, 0, -8 }, cut = 3, fade = 1.5 |
| Mob | MangWindup | 1 | CubGrowl1, CubGrowl2, CubGrowl3 | pitch = 0.9, volume = 0.8, cut = 0.8, fade = 0.3 |
|  |  | 2 | BowCreak1, BowCreak2, BowCreak3 | pitch = 0.8, volume = 0.4, eq = { 0, 2, -9 }, cut = 0.6 |
| Mob | MangStrike | 1 | WoodChop1, WoodChop2, WoodChop4 | pitch = 0.9, eq = { 2, 0, -4 } |
|  |  | 2 | BambooSwish3, BambooSwish4, BambooSwish6 | volume = 0.7 |
|  |  | 3 | BodyHit1, BodyHit2, BodyHit3 | volume = 0.7 |
| Mob | MangHurt | 1 | CubGrowl2, CubGrowl1, CubGrowl4 | pitch = 1.15, volume = 0.8, cut = 0.45, fade = 0.15 |
|  |  | 2 | TempleSoft1, TempleSoft3, TempleSoft6 | pitch = 0.8, volume = 0.7 |
| Mob | CuMocWindup | 1 | Owl1, Owl2, Owl3 | pitch = 0.75, volume = 0.8, cut = 0.8, fade = 0.3 |
|  |  | 2 | WingFlap1, WingFlap3, WingFlap4 | pitch = 0.85, volume = 0.6, cut = 0.7, fade = 0.2 |
| Mob | CuMocStrike | 1 | WingFlap2, WingFlap3, WingFlap5 | pitch = 0.72, cut = 0.5 |
|  |  | 2 | WoodChop1, WoodChop3, WoodChop4 | pitch = 0.75, volume = 0.8, eq = { 2, 0, -5 } |
|  |  | 3 | Raven1, Raven2, Raven3 | pitch = 0.7, volume = 0.35, eq = { 0, 0, -7 } |
| Mob | CuMocHurt | 1 | Raven1, Raven2, Raven3 | pitch = 0.78, volume = 0.75, eq = { 0, 0, -6 } |
|  |  | 2 | TempleSoft2, TempleSoft4, TempleSoft5 | pitch = 0.6, volume = 0.7 |
| Mob | TreGayWindup | 1 | CoffinCreak1, CoffinCreak2, CoffinCreak3 | pitch = 0.85, volume = 0.8, eq = { 0, 0, -6 }, cut = 0.9, fade = 0.3 |
|  |  | 2 | RulerSwish1, RulerSwish2 | at = 0.1, pitch = 0.8, volume = 0.6 |
| Mob | TreGayStrike | 1 | WoodBeam1, WoodBeam2, WoodBeam3 | eq = { 0, 2, 0 } |
|  |  | 2 | Whip3, Whip1 | pitch = 0.7, volume = 0.45, eq = { 0, 0, -9 }, cut = 0.4 |
|  |  | 3 | BambooSwish3, BambooSwish4, BambooSwish6 | pitch = 0.9, volume = 0.8 |
| Mob | TreGayHurt | 1 | TempleSmall1, TempleSmall2, TempleSmall3 | pitch = 0.6, volume = 0.8 |
|  |  | 2 | Stick3, Splinter4 | pitch = 0.7, volume = 0.4, eq = { 0, 2, -10 }, cut = 0.4 |
| Mob | TreTramDotWindup | 1 | WoodDeep1, WoodDeep2 | pitch = 1.1, eq = { -6, 5, 0 }, cut = 1.2, fade = 0.4 |
|  |  | 2 | CrabMonster2, ElephantRoar5 | pitch = 0.7, volume = 0.45, eq = { 3, 0, -10 }, cut = 1, fade = 0.4 |
| Mob | TreTramDotStrike | 1 | AxeWood1, AxeWood2, AxeWood3 | pitch = 0.8 |
|  |  | 2 | WoodCrash1, WoodCrash2, WoodCrash3 | pitch = 0.85, volume = 0.6, eq = { 0, 0, -7 }, cut = 1.3, fade = 0.6 |
|  |  | 3 | SubBoom1, SubBoom2 | pitch = 1.1, volume = 0.65, cut = 0.9, fade = 0.4 |
| Mob | TreTramDotHurt | 1 | WoodBeam1, WoodBeam3, WoodBeam2 | pitch = 0.75, volume = 0.8 |
|  |  | 2 | WoodCrack1, WoodCrack2 | pitch = 0.7, volume = 0.35, eq = { 0, 0, -10 }, cut = 0.5 |
| Mob | MobPurify | 1 | Whomp4, MetalWhomp1, MetalWhomp3 | pitch = 0.95, volume = 0.7 |
|  |  | 2 | AiryPass1, AiryPass2, AiryPass4 | pitch = 0.9, volume = 0.6 |
|  |  | 3 | Chimes3, Chimes4 | at = 0.08, pitch = 0.95, volume = 0.4, eq = { 0, 0, -7 }, cut = 1.8, fade = 0.9 |
| Hợp Hơi | FusionScene | 1 | Suction1 | volume = 0.8, vary = 0, eq = { 2, 0, -5 }, cut = 1.75, fade = 0.15 |
|  |  | 2 | CymbalSwell1 | at = 0.4, volume = 0.65, vary = 0, eq = { 0, 0, -6 }, fade = 0.12 |
|  |  | 3 | LionLunge2 | pitch = 0.6, volume = 0.5, eq = { 3, 0, -9 }, cut = 1.1, fade = 0.5 |
|  |  | 4 | BuildUp1 | pitch = 1.6, volume = 0.6, eq = { 3, 0, -8 }, fade = 0.3 |
| Hợp Hơi | FusionPair_FireTornado | 1 | DirtBoom4 | pitch = 0.75, eq = { 3, 0, -4 }, fade = 0.5 |
|  |  | 2 | SonicBoom2 | pitch = 0.8, volume = 0.8, fade = 0.5 |
|  |  | 3 | HowlWind4 | pitch = 0.8, volume = 0.75, cut = 2.6, fade = 1 |
|  |  | 4 | FireWhoosh3 | pitch = 0.9, volume = 0.8, cut = 3, fade = 1 |
| Hợp Hơi | FusionPair_SteamSpring | 1 | BigSplash2 | pitch = 0.7, eq = { 3, 0, -5 } |
|  |  | 2 | SonicBoom1 | pitch = 0.85, volume = 0.75, fade = 0.6 |
|  |  | 3 | WaterBoom3 | pitch = 0.85, volume = 0.7, eq = { 2, 0, -9 }, fade = 0.9 |
|  |  | 4 | WaterBoom1 | volume = 0.5, cut = 3.6, fade = 1.4 |
| Hợp Hơi | FusionPair_PlasmaCannon | 1 | PowerBoom1 | pitch = 0.9, fade = 0.8 |
|  |  | 2 | StaticZap2 | pitch = 0.65, volume = 0.65, fade = 0.6 |
|  |  | 3 | SonicBoom1 | pitch = 0.9, volume = 0.75, fade = 0.6 |
|  |  | 4 | SciBlast1 | at = 0.05, pitch = 0.6, volume = 0.4, eq = { 2, 0, -8 }, fade = 0.6 |
| Hợp Hơi | FusionPair_CrystalRain | 1 | IceShatter6 | pitch = 0.62 |
|  |  | 2 | SubBoom1 | volume = 0.85, fade = 0.4 |
|  |  | 3 | IceCrackle3 | at = 0.25, pitch = 0.9, volume = 0.45, eq = { 2, 0, -9 }, cut = 3, fade = 1 |
|  |  | 4 | Shimmer2 | at = 0.1, pitch = 0.8, volume = 0.22, eq = { 0, 3, -12 }, cut = 3, fade = 1.2 |
| Hợp Hơi | FusionPair_AuroraSnow | 1 | SubBoom2 | pitch = 0.85, volume = 0.9, fade = 0.5 |
|  |  | 2 | HowlWind3 | pitch = 0.85, volume = 0.8, cut = 3.2, fade = 1.2 |
|  |  | 3 | Tibet1 | volume = 0.45, cut = 3.4, fade = 1.6 |
|  |  | 4 | Shimmer4 | at = 0.1, pitch = 0.75, volume = 0.25, eq = { 0, 3, -12 }, cut = 3, fade = 1.2 |
| Hợp Hơi | FusionPair_ThunderSpout | 1 | Thunder2 | pitch = 0.88, eq = { 3, 0, -4 }, cut = 3.6, fade = 1.4 |
|  |  | 2 | SonicBoom2 | pitch = 0.85, volume = 0.6, fade = 0.5 |
|  |  | 3 | HowlWind1 | pitch = 0.85, volume = 0.6, cut = 3, fade = 1.2 |
|  |  | 4 | WaterBoom4 | at = 0.1, pitch = 0.8, volume = 0.45, eq = { 2, 0, -9 }, fade = 0.8 |
| Hợp Hơi | FusionPair_Resonance | 1 | PowerBoom2 | cut = 4, fade = 1.6 |
|  |  | 2 | Gong2 | pitch = 0.7, volume = 0.6, cut = 3, fade = 1.6 |
|  |  | 3 | LionLunge2 | at = 0.1, pitch = 0.58, volume = 0.55, eq = { 4, 0, -8 }, fade = 0.7 |
|  |  | 4 | Cymbal3 | pitch = 0.65, volume = 0.3, eq = { 0, 0, -11 }, cut = 2.8, fade = 1.4 |
| Bước chân | MountRunStep | 1 | DinoStep1, DinoStep3, DinoStep4, DinoStep5 | pitch = 1.1, vary = 0.08 |
|  |  | 2 | DirtHit1, RockCrack4 | pitch = 0.8, volume = 0.5, eq = { 0, 0, -8 }, cut = 0.25 |
| Bước chân | FootHeavy | 1 | MassiveStep1, MassiveStep3, MassiveStep5 | pitch = 1.1, cut = 0.7, fade = 0.3, vary = 0.08 |
|  |  | 2 | FoliageCrunch1, FoliageCrunch3 | pitch = 0.6, volume = 0.5, eq = { 0, 0, -9 }, cut = 0.3 |
| Bước chân | FootYouth | 1 | DinoStep1, DinoStep3, DinoStep4 | pitch = 1.3, vary = 0.08 |
|  |  | 2 | FoliageCrunch1, FoliageCrunch3 | pitch = 0.75, volume = 0.5, eq = { 0, 0, -9 }, cut = 0.25 |
| Bước chân | FootBaby | 1 | BodyHit1, BodyHit4, BodyHit6 | pitch = 1.4, volume = 0.7, vary = 0.08 |
|  |  | 2 | FoliageCrunch1, FoliageCrunch3 | pitch = 1, volume = 0.2, eq = { 0, 0, -9 }, cut = 0.2 |
| Bước chân | MountLeap | 1 | WingFlap1, WingFlap2, WingFlap4 | pitch = 0.8, cut = 0.6 |
|  |  | 2 | BodyHit3, BodyHit6 | pitch = 0.9, volume = 0.6 |
|  |  | 3 | ClothFlap3, ClothFlap4 | at = 0.05, pitch = 0.7, volume = 0.4 |
| Bước chân | MountFlip | 1 | BambooSwish4, BambooSwish3 | pitch = 0.6, volume = 0.8 |
|  |  | 2 | AiryPass1, AiryPass2, AiryPass4 | pitch = 0.85 |
|  |  | 3 | ClothFlap2, ClothFlap3 | at = 0.15, pitch = 0.7, volume = 0.4 |
| Bước chân | MountLand | 1 | MassiveStep2, MassiveStep4, MassiveStep5 | fade = 0.3 |
|  |  | 2 | BodyFall1, BodyFall2, BodyFall3 | pitch = 0.75, volume = 0.9, eq = { 0, 2, -5 }, cut = 0.8 |
|  |  | 3 | DirtBoom1, DirtBoom3 | pitch = 0.8, volume = 0.7, eq = { 0, 0, -7 }, cut = 0.8, fade = 0.4 |
| Bước chân | DismountLand | 1 | BodyFall4, BodyHit3 | pitch = 1.05 |
|  |  | 2 | FoliageCrunch1, FoliageCrunch3 | pitch = 0.85, volume = 0.5, eq = { 0, 0, -8 }, cut = 0.35 |
| Bước chân | AdultLand | 1 | MassiveStep4, MassiveStep2 | pitch = 0.82, fade = 0.4 |
|  |  | 2 | DirtBoom4, DirtBoom2 | pitch = 0.7, volume = 0.9, eq = { 0, 0, -7 }, fade = 0.5 |
|  |  | 3 | WingFlap5, WingFlap3 | pitch = 0.6, volume = 0.6 |
|  |  | 4 | RockTumble3 | at = 0.15, volume = 0.3, cut = 1.4, fade = 0.7 |
| Ui | UiClick | 1 | TempleSoft1, TempleSoft3, TempleSoft5 | pitch = 1.1, vary = 0.02 |
|  |  | 2 | PaperMove2 | pitch = 1.3, volume = 0.25, eq = { 0, 0, -6 }, cut = 0.12, fade = 0.05 |
| Ui | UiHover | 1 | TempleSoft2, TempleSoft4 | pitch = 1.5, vary = 0.02 |
| Ui | UiOpen | 1 | TempleSoft6 | pitch = 0.9, volume = 0.8, vary = 0.02 |
|  |  | 2 | Scroll1 | volume = 0.5, eq = { 0, 0, -6 } |
| Ui | UiClose | 1 | TempleSoft6 | pitch = 0.72, volume = 0.8, vary = 0.02 |
|  |  | 2 | Scroll2 | pitch = 1.2, volume = 0.4, eq = { 0, 0, -7 }, cut = 0.5, fade = 0.2 |
| Ui | UiError | 1 | TempleSmall1 | pitch = 0.5, vary = 0.02 |
|  |  | 2 | TempleSmall1 | at = 0.11, pitch = 0.45, vary = 0.02 |
|  |  | 3 | Whomp2 | volume = 0.5 |
| Ui | UiBuy | 1 | TempleSoft1 | pitch = 0.9, volume = 0.7 |
|  |  | 2 | Coin1, Coin2 | pitch = 0.6, volume = 0.6, eq = { 0, 2, -7 }, fade = 0.3 |
|  |  | 3 | CoinJingle1 | at = 0.1, pitch = 0.7, volume = 0.4, eq = { 0, 2, -7 } |
| Ui | UiPoints | 1 | TempleSmall2, TempleSmall3, TempleSmall4 | pitch = 1.05 |
|  |  | 2 | Scroll1 | pitch = 1.3, volume = 0.25, eq = { 0, 0, -7 }, cut = 0.25 |
| Ui | UiMerge | 1 | MetalWhomp3 | pitch = 1.1, volume = 0.8 |
|  |  | 2 | GongWhoosh1 | pitch = 1.1, volume = 0.6, eq = { 0, 0, -5 }, fade = 0.6 |
|  |  | 3 | Chimes4 | at = 0.1, volume = 0.4, eq = { 0, 0, -7 }, cut = 1.8, fade = 0.9 |
| Rừng, nền | LanternBell | 1 | Chimes4 | pitch = 0.85, volume = 0.8, eq = { 0, 0, -6 }, cut = 2.6, fade = 1.2, vary = 0.09 |
| Rừng, nền | CaveDrip | 1 | Drip2, Drip3, Drip4, Drip1 | volume = 0.6, eq = { 0, 0, -4 }, vary = 0.14, cut = 1.6, fade = 0.4 |
| Rừng, nền | BirdCall | 1 | BirdA1, BirdA2, BirdA3, BirdA4, Parakeet1, Parakeet2, Macaw3 | volume = 0.35, eq = { 0, 0, -5 }, vary = 0.1, cut = 1.8, fade = 0.4 |
| Rừng, nền | OwlCall | 1 | Owl1, Owl2, Owl3 | volume = 0.4, vary = 0.06, cut = 2.6, fade = 0.9 |
| Rừng, nền | SeaLoop | 1 | WaterLap1 | eq = { 0, 3, 0 } |
|  |  | 2 | SternWash1 | pitch = 0.7, volume = 0.45, eq = { -3, 0, -8 } |
| Rừng, nền | CaveAir | 1 | Eerie2 | volume = 0.8 |
|  |  | 2 | CloudSwirl3 | pitch = 0.5, volume = 0.4, eq = { 0, 0, -14 } |
| Rừng, nền | AreaBiaRung | 1 | CalmBirds | volume = 1.6, eq = { -6, 2, 0 } |
|  |  | 2 | SpiralWind | pitch = 0.5, volume = 0.2, eq = { 0, 0, -12 } |
| Rừng, nền | AreaSuoiDomDom | 1 | RainStream2 | volume = 0.9 |
|  |  | 2 | CricketFrog | pitch = 0.85, volume = 0.14, eq = { 0, 0, -8 } |
|  |  | 3 | JungleDawn2 | volume = 0.5, eq = { -10, 2, 0 } |
| Rừng, nền | AreaRungSau | 1 | JungleDawn1 | volume = 0.9, eq = { -6, 3, 0 } |
|  |  | 2 | FrogInsect | pitch = 0.75, volume = 0.12, eq = { 0, 0, -9 } |
|  |  | 3 | SpiralWind | pitch = 0.42, volume = 0.45, eq = { 2, 0, -14 } |
| Rừng, nền | AreaSanMocTinh | 1 | Eerie1 | pitch = 0.85, volume = 0.8 |
|  |  | 2 | SpiralWind | pitch = 0.45, volume = 0.45, eq = { 0, 0, -12 } |
|  |  | 3 | HollowRumble1 | volume = 0.5 |

## Mức to đo trong Studio

Đo cả tiếng đã chồng lớp, trước nén nhóm (`do_tron.luau`). RMS là khoảnh khắc to nhất; phổ như bảng dưới; Kêu sau là giây từ lúc phát tới lúc nghe thấy.

| Nhóm | Tiếng | RMS mới | Đỉnh mới | Kêu sau | Phổ mới | RMS cũ | Đỉnh cũ | Phổ cũ |
|---|---|---|---|---|---|---|---|---|
| Boss | BossGong | 0.127 | 0.90 | 0.02 | 5/90/5/0 | 0.159 | 0.76 | 50/50/0/0 |
| Boss | BossPurify | 0.129 | 0.76 | 0.03 | 42/55/3/0 | 0.134 | 0.73 | 23/74/3/0 |
| Boss | BossRoar | 0.115 | 0.52 | 0.15 | 67/33/1/0 | 0.163 | 0.64 | 37/63/0/0 |
| Boss | BossRoots | 0.134 | 0.84 | 0.60 | 39/53/7/0 | 0.130 | 0.60 | 10/89/1/0 |
| Boss | BossSlam | 0.153 | 1.01 | 0.15 | 75/22/2/0 | 0.146 | 0.77 | 48/44/7/1 |
| Boss | BossStep | 0.076 | 0.45 | 0.03 | 65/25/7/3 | 0.124 | 0.63 | 34/65/1/0 |
| Boss | BossStun | 0.072 | 0.32 | 0.02 | 59/41/0/0 | 0.084 | 0.41 | 38/52/9/0 |
| Boss | BossThorns | 0.078 | 0.42 | 0.07 | 51/42/7/0 | 0.096 | 0.44 | 11/39/47/3 |
| Breath | BreathEmpty | 0.035 | 0.17 | 0.03 | 74/20/5/1 | 0.021 | 0.13 | 0/80/17/2 |
| Breath | BreathEndFire | 0.041 | 0.23 | 0.02 | 60/38/2/0 | 0.046 | 0.24 | 25/68/6/2 |
| Breath | BreathEndIce | 0.032 | 0.21 | 0.02 | 0/37/53/10 | 0.023 | 0.11 | 0/46/54/1 |
| Breath | BreathEndStorm | 0.026 | 0.33 | 0.02 | 25/36/38/1 | 0.039 | 0.30 | 53/15/15/17 |
| Breath | BreathEndWind | 0.046 | 0.32 | 0.23 | 31/69/0/0 | 0.021 | 0.13 | 0/81/17/3 |
| Breath | BreathLoopFire | 0.039 | 0.24 | 0.05 | 50/48/1/0 | 0.039 | 0.21 | 29/64/6/1 |
| Breath | BreathLoopIce | 0.042 | 0.30 | 0.05 | 34/44/21/1 | 0.023 | 0.17 | 1/34/44/21 |
| Breath | BreathLoopStorm | 0.059 | 0.29 | 0.07 | 47/43/9/0 | 0.039 | 0.37 | 63/21/9/7 |
| Breath | BreathLoopWind | 0.044 | 0.28 | 0.12 | 47/53/0/0 | 0.031 | 0.20 | 4/85/10/0 |
| Breath | BreathReady | 0.021 | 0.13 | 0.07 | 6/80/10/4 | 0.031 | 0.13 | 0/53/46/1 |
| Breath | BreathStartFire | 0.084 | 0.47 | 0.05 | 69/27/3/1 | 0.091 | 0.40 | 41/55/3/0 |
| Breath | BreathStartIce | 0.046 | 0.30 | 0.02 | 41/48/10/2 | 0.047 | 0.29 | 0/47/50/3 |
| Breath | BreathStartStorm | 0.050 | 0.25 | 0.07 | 34/55/11/0 | 0.076 | 0.44 | 6/69/14/11 |
| Breath | BreathStartWind | 0.061 | 0.33 | 0.05 | 26/73/1/0 | 0.054 | 0.36 | 0/62/35/3 |
| Bước chân | AdultLand | 0.138 | 0.85 | 0.02 | 59/39/2/0 | 0.160 | 0.71 | 83/14/2/0 |
| Bước chân | DismountLand | 0.068 | 0.46 | 0.03 | 83/11/5/1 | 0.091 | 0.39 | 76/17/7/1 |
| Bước chân | FootBaby | 0.040 | 0.25 | 0.03 | 52/43/4/1 | 0.037 | 0.16 | 0/99/1/0 |
| Bước chân | FootHeavy | 0.048 | 0.28 | 0.05 | 84/12/4/0 | 0.084 | 0.36 | 94/6/0/0 |
| Bước chân | FootYouth | 0.046 | 0.23 | 0.05 | 80/14/6/1 | 0.076 | 0.34 | 67/33/0/0 |
| Bước chân | MountFlip | 0.076 | 0.38 | 0.05 | 19/81/0/0 | 0.030 | 0.23 | 0/56/39/5 |
| Bước chân | MountLand | 0.120 | 0.83 | 0.03 | 70/27/3/0 | 0.187 | 0.66 | 97/2/0/0 |
| Bước chân | MountLeap | 0.063 | 0.33 | 0.03 | 68/31/0/0 | 0.049 | 0.34 | 15/55/27/3 |
| Bước chân | MountRunStep | 0.053 | 0.28 | 0.04 | 87/8/5/0 | 0.077 | 0.37 | 91/8/0/1 |
| Egg | EggBurst | 0.137 | 0.87 | 0.02 | 70/26/3/0 | 0.097 | 0.54 | 45/33/20/2 |
| Egg | EggCrack1 | 0.055 | 0.44 | 0.03 | 27/29/41/3 | 0.056 | 0.49 | 0/86/11/3 |
| Egg | EggCrack2 | 0.074 | 0.50 | 0.03 | 57/28/13/2 | 0.073 | 0.49 | 0/86/9/5 |
| Egg | EggCrack3 | 0.111 | 0.59 | 0.03 | 48/29/23/1 | 0.079 | 0.49 | 0/76/22/3 |
| Egg | EggHold | 0.031 | 0.16 | 0.05 | 61/39/0/0 | 0.023 | 0.10 | 72/27/1/1 |
| Egg | EggShake | 0.043 | 0.32 | 0.02 | 34/59/7/0 | 0.069 | 0.37 | 0/99/1/0 |
| Egg | HatchReveal_Common | 0.053 | 0.20 | 0.03 | 71/15/13/1 | 0.051 | 0.34 | 0/90/10/0 |
| Egg | HatchReveal_Epic | 0.090 | 0.37 | 0.02 | 43/55/2/0 | 0.061 | 0.40 | 18/75/7/0 |
| Egg | HatchReveal_Legendary | 0.105 | 0.52 | 0.02 | 26/67/7/0 | 0.071 | 0.51 | 36/55/7/2 |
| Egg | HatchReveal_Mythic | 0.100 | 0.58 | 0.02 | 56/39/5/0 | 0.086 | 0.46 | 39/52/8/1 |
| Egg | HatchReveal_Rare | 0.076 | 0.32 | 0.02 | 73/7/19/1 | 0.061 | 0.39 | 0/85/14/0 |
| Hit | Heartbeat | 0.022 | 0.08 | 0.03 | 100/0/0/0 | 0.023 | 0.13 | 61/39/0/0 |
| Hit | HitFireHeavy | 0.120 | 0.95 | 0.03 | 57/28/14/1 | 0.080 | 0.57 | 20/33/42/4 |
| Hit | HitFireLight | 0.061 | 0.38 | 0.03 | 12/82/5/1 | 0.046 | 0.33 | 1/36/58/5 |
| Hit | HitIceHeavy | 0.122 | 0.99 | 0.03 | 61/26/13/0 | 0.080 | 0.44 | 31/50/18/1 |
| Hit | HitIceLight | 0.055 | 0.40 | 0.03 | 45/39/14/1 | 0.046 | 0.30 | 1/12/87/1 |
| Hit | HitStormHeavy | 0.123 | 0.85 | 0.03 | 53/29/16/2 | 0.084 | 0.47 | 83/12/5/1 |
| Hit | HitStormLight | 0.033 | 0.34 | 0.03 | 29/35/34/2 | 0.054 | 0.36 | 33/61/4/2 |
| Hit | HitWindHeavy | 0.117 | 0.87 | 0.03 | 37/53/9/0 | 0.081 | 0.54 | 30/20/45/5 |
| Hit | HitWindLight | 0.051 | 0.29 | 0.03 | 44/52/4/0 | 0.041 | 0.36 | 1/25/70/4 |
| Hit | PlayerDown | 0.084 | 0.33 | 0.03 | 87/13/0/0 | 0.149 | 0.67 | 60/33/7/0 |
| Hit | PlayerHurt | 0.088 | 0.56 | 0.03 | 82/15/2/0 | 0.137 | 0.60 | 53/43/4/0 |
| Hit | PlayerUp | 0.032 | 0.20 | 0.08 | 5/75/18/3 | 0.044 | 0.21 | 7/81/13/0 |
| Hợp Hơi | FusionPair_AuroraSnow | 0.113 | 0.55 | 0.03 | 47/50/4/0 | 0.100 | 0.51 | 0/78/22/0 |
| Hợp Hơi | FusionPair_CrystalRain | 0.124 | 0.53 | 0.03 | 77/14/8/0 | 0.083 | 0.41 | 0/60/39/1 |
| Hợp Hơi | FusionPair_FireTornado | 0.135 | 0.82 | 0.02 | 58/41/1/0 | 0.133 | 0.66 | 21/73/6/1 |
| Hợp Hơi | FusionPair_PlasmaCannon | 0.146 | 0.72 | 0.02 | 67/31/2/0 | 0.136 | 0.59 | 53/44/3/0 |
| Hợp Hơi | FusionPair_Resonance | 0.118 | 0.68 | 0.03 | 53/44/4/0 | 0.124 | 0.66 | 58/42/0/0 |
| Hợp Hơi | FusionPair_SteamSpring | 0.128 | 0.68 | 0.03 | 66/24/9/1 | 0.136 | 0.59 | 30/58/8/3 |
| Hợp Hơi | FusionPair_ThunderSpout | 0.144 | 1.00 | 0.02 | 42/54/3/1 | 0.150 | 0.66 | 56/40/3/1 |
| Hợp Hơi | FusionScene | 0.105 | 0.84 | 0.08 | 33/65/1/0 | 0.189 | 0.70 | 82/13/5/1 |
| Mob | CuMocHurt | 0.040 | 0.24 | 0.02 | 0/88/12/0 | 0.050 | 0.19 | 0/100/0/0 |
| Mob | CuMocStrike | 0.107 | 0.84 | 0.03 | 27/71/2/0 | 0.110 | 0.54 | 11/43/43/2 |
| Mob | CuMocWindup | 0.056 | 0.23 | 0.08 | 4/96/0/0 | 0.054 | 0.23 | 1/99/0/0 |
| Mob | MangHurt | 0.034 | 0.15 | 0.03 | 0/94/6/0 | 0.037 | 0.14 | 0/33/67/0 |
| Mob | MangStrike | 0.131 | 0.79 | 0.03 | 25/69/6/1 | 0.134 | 0.66 | 0/80/19/1 |
| Mob | MangWindup | 0.040 | 0.24 | 0.13 | 6/88/7/0 | 0.047 | 0.23 | 0/96/4/0 |
| Mob | MobPurify | 0.053 | 0.27 | 0.03 | 53/46/0/0 | 0.089 | 0.37 | 4/90/6/0 |
| Mob | TreGayHurt | 0.039 | 0.19 | 0.03 | 1/95/4/0 | 0.044 | 0.26 | 0/99/1/0 |
| Mob | TreGayStrike | 0.095 | 0.68 | 0.03 | 48/41/11/0 | 0.104 | 0.60 | 5/26/59/11 |
| Mob | TreGayWindup | 0.052 | 0.31 | 0.12 | 70/29/0/0 | 0.057 | 0.24 | 0/99/1/0 |
| Mob | TreTramDotHurt | 0.035 | 0.24 | 0.03 | 42/49/9/0 | 0.041 | 0.20 | 0/95/5/0 |
| Mob | TreTramDotStrike | 0.125 | 0.64 | 0.03 | 53/41/6/0 | 0.076 | 0.47 | 36/48/16/1 |
| Mob | TreTramDotWindup | 0.044 | 0.23 | 0.33 | 70/30/0/0 | 0.034 | 0.16 | 0/91/9/0 |
| Moment | EvolveReveal | 0.148 | 0.79 | 0.03 | 75/22/2/0 | 0.147 | 0.74 | 57/34/8/1 |
| Moment | EvolveStart | 0.118 | 0.83 | 0.10 | 70/29/1/0 | 0.119 | 0.61 | 54/40/5/1 |
| Moment | Gold | 0.029 | 0.22 | 0.03 | 0/18/52/29 | 0.033 | 0.16 | 0/28/66/6 |
| Moment | Heart | 0.032 | 0.13 | 0.08 | 0/79/20/1 | 0.036 | 0.23 | 0/93/7/0 |
| Moment | LevelUp | 0.092 | 0.55 | 0.03 | 38/38/24/0 | 0.070 | 0.41 | 29/66/4/0 |
| Moment | XpTick | 0.023 | 0.09 | 0.03 | 0/98/2/0 | 0.016 | 0.06 | 0/98/2/0 |
| Roar | AdultBreathe | 0.056 | 0.23 | 0.15 | 83/17/0/0 | 0.020 | 0.13 | 2/88/9/2 |
| Roar | AdultGrowl | 0.096 | 0.51 | 0.20 | 75/24/0/0 | 0.073 | 0.40 | 46/52/1/0 |
| Roar | AdultRoar | 0.130 | 0.65 | 0.13 | 73/26/0/0 | 0.170 | 0.84 | 31/63/5/1 |
| Roar | BabyChirp | 0.039 | 0.19 | 0.17 | 0/92/7/0 | 0.049 | 0.20 | 0/92/8/0 |
| Roar | BabyPeek | 0.042 | 0.18 | 0.08 | 0/98/2/0 | 0.037 | 0.16 | 0/93/7/0 |
| Roar | BabyShake | 0.037 | 0.16 | 0.12 | 0/96/3/1 | 0.044 | 0.19 | 0/95/4/1 |
| Roar | YouthCall | 0.059 | 0.37 | 0.08 | 43/41/16/0 | 0.060 | 0.24 | 0/96/3/0 |
| Rừng, nền | AreaBiaRung | 0.017 | 0.11 | 0.07 | 40/35/4/21 | không có |  |  |
| Rừng, nền | AreaRungSau | 0.027 | 0.14 | 0.02 | 81/19/0/0 | không có |  |  |
| Rừng, nền | AreaSanMocTinh | 0.034 | 0.17 | 0.03 | 89/11/0/0 | không có |  |  |
| Rừng, nền | AreaSuoiDomDom | 0.034 | 0.26 | 0.13 | 3/94/3/0 | không có |  |  |
| Rừng, nền | BirdCall | 0.015 | 0.08 | 0.23 | 0/100/0/0 | 0.010 | 0.04 | 0/0/94/6 |
| Rừng, nền | CaveAir | 0.040 | 0.22 | 0.10 | 94/6/0/0 | 0.017 | 0.09 | 74/26/0/0 |
| Rừng, nền | CaveDrip | 0.021 | 0.14 | 0.03 | 1/84/12/3 | 0.050 | 0.20 | 0/100/0/0 |
| Rừng, nền | LanternBell | 0.018 | 0.14 | 0.02 | 1/17/81/2 | 0.013 | 0.06 | 0/78/22/0 |
| Rừng, nền | OwlCall | 0.016 | 0.06 | 0.08 | 0/100/0/0 | không có |  |  |
| Rừng, nền | SeaLoop | 0.023 | 0.13 | 0.05 | 59/37/3/0 | 0.023 | 0.14 | 31/65/4/1 |
| Skill | FireBallBlast | 0.123 | 0.90 | 0.03 | 56/39/5/1 | 0.133 | 0.70 | 52/31/16/1 |
| Skill | FireBallCast | 0.105 | 0.56 | 0.07 | 80/17/2/1 | 0.083 | 0.43 | 36/56/7/1 |
| Skill | FireCoilBlast | 0.083 | 0.46 | 0.05 | 64/29/7/1 | 0.133 | 0.66 | 54/45/0/0 |
| Skill | FireCoilCast | 0.095 | 0.58 | 0.12 | 67/25/6/2 | 0.056 | 0.29 | 17/74/8/1 |
| Skill | IceGardenBlast | 0.115 | 0.85 | 0.05 | 49/22/28/2 | 0.113 | 0.61 | 11/26/59/4 |
| Skill | IceGardenCast | 0.044 | 0.31 | 0.03 | 19/70/10/0 | 0.050 | 0.26 | 0/78/22/0 |
| Skill | IceLanceBlast | 0.106 | 0.74 | 0.03 | 54/22/21/2 | chưa đo |  |  |
| Skill | IceLanceCast | 0.053 | 0.48 | 0.03 | 6/90/4/0 | 0.066 | 0.37 | 0/5/92/3 |
| Skill | NoMana | 0.041 | 0.17 | 0.03 | 36/64/0/0 | 0.066 | 0.27 | 56/44/0/0 |
| Skill | SkillReady | 0.030 | 0.15 | 0.09 | 4/83/10/3 | 0.044 | 0.19 | 0/60/39/1 |
| Skill | StormChainBlast | 0.080 | 0.53 | 0.03 | 54/36/8/2 | 0.114 | 0.57 | 39/32/28/1 |
| Skill | StormChainCast | 0.051 | 0.38 | 0.05 | 50/32/15/3 | chưa đo |  |  |
| Skill | StormStepBlast | 0.107 | 0.90 | 0.04 | 50/46/3/1 | 0.161 | 0.67 | 84/13/3/0 |
| Skill | StormStepCast | 0.047 | 0.26 | 0.03 | 9/44/42/5 | 0.080 | 0.41 | 0/83/15/1 |
| Skill | WindBladeBlast | 0.113 | 0.84 | 0.03 | 57/37/6/0 | 0.101 | 0.64 | 0/15/81/4 |
| Skill | WindBladeCast | 0.063 | 0.33 | 0.03 | 11/88/1/0 | 0.050 | 0.33 | 0/10/84/6 |
| Skill | WindVortexBlast | 0.079 | 0.42 | 0.02 | 40/58/2/0 | 0.139 | 0.71 | 39/35/24/1 |
| Skill | WindVortexCast | 0.063 | 0.40 | 0.05 | 21/79/0/0 | 0.061 | 0.30 | 9/84/7/0 |
| Ui | UiBuy | 0.031 | 0.15 | 0.02 | 0/56/27/17 | 0.036 | 0.21 | 0/38/59/3 |
| Ui | UiClick | 0.027 | 0.12 | 0.03 | 0/99/1/0 | 0.016 | 0.06 | 0/99/1/0 |
| Ui | UiClose | 0.025 | 0.10 | 0.02 | 0/85/14/1 | 0.023 | 0.10 | 0/100/0/0 |
| Ui | UiError | 0.037 | 0.15 | 0.03 | 11/89/0/0 | 0.031 | 0.20 | 6/94/0/0 |
| Ui | UiHover | 0.008 | 0.05 | 0.03 | 0/98/2/0 | 0.007 | 0.03 | 0/98/2/0 |
| Ui | UiMerge | 0.050 | 0.23 | 0.03 | 29/62/9/0 | 0.024 | 0.13 | 38/29/33/1 |
| Ui | UiOpen | 0.027 | 0.10 | 0.02 | 0/95/5/0 | 0.026 | 0.14 | 0/99/1/0 |
| Ui | UiPoints | 0.037 | 0.15 | 0.03 | 0/98/1/0 | 0.030 | 0.11 | 0/95/5/0 |
| Wind | FlightSwoosh | 0.052 | 0.33 | 0.13 | 41/59/0/0 | 0.036 | 0.24 | 0/63/35/3 |
| Wind | FlightWindHi | 0.030 | 0.17 | 0.05 | 69/31/0/0 | 0.027 | 0.17 | 12/53/27/8 |
| Wind | FlightWindLo | 0.039 | 0.22 | 0.07 | 62/38/0/0 | 0.016 | 0.09 | 14/85/1/0 |

## Bản thu

Đo trong Studio 25/12/2026: mọi mã dưới đây `IsReady`, độ dài lớn hơn 0. Phổ là phần trăm năng lượng dưới 200 Hz / 200-2000 / 2000-6000 / trên 6000.

| Khóa | Mã | Tên trên Creator Store | Người đăng | Giây | RMS | Đỉnh | Phổ | Dùng ở |
|---|---|---|---|---|---|---|---|---|
| AiryPass1 | 9113080102 | Airy Pass By Fast Breathing Rush Of Air 2 | ProSoundEffects | 2.4 | 0.33 | 0.83 | 11/88/0/0 | HitWindHeavy, FlightSwoosh, BreathStartWind, WindBladeCast, WindVortexBlast, IceLanceCast, MobPurify, MountFlip |
| AiryPass2 | 9113080188 | Airy Pass By Fast Breathing Rush Of Air 4 | ProSoundEffects | 2.4 | 0.336 | 0.761 | 8/90/0/0 | HitWindHeavy, FlightSwoosh, BreathEndWind, WindBladeCast, WindVortexBlast, IceLanceCast, IceGardenCast, MobPurify, MountFlip |
| AiryPass4 | 9113080104 | Airy Pass By Fast Breathing Rush Of Air 3 | ProSoundEffects | 2.3 | 0.304 | 0.733 | 8/91/0/0 | HitWindHeavy, FlightSwoosh, BreathStartWind, WindBladeCast, WindVortexBlast, IceLanceCast, MobPurify, MountFlip |
| AiryPass5 | 9113079909 | Airy Pass By Fast Breathing Rush Of Air 1 | ProSoundEffects | 3.1 | 0.185 | 0.67 | 5/93/0/0 | BreathEndWind, IceGardenCast |
| AxeWood1 | 9113225986 | Axe Impact Giant Thuddy Hits On Wood Floor 5 | ProSoundEffects | 0.9 | 0.47 | 0.725 | 56/41/1/0 | BossSlam, BossThorns, TreTramDotStrike |
| AxeWood2 | 9113225979 | Axe Impact Giant Thuddy Hits On Wood Floor 4 | ProSoundEffects | 1.0 | 0.449 | 0.726 | 63/34/1/0 | BossSlam, BossStun, TreTramDotStrike |
| AxeWood3 | 9113225985 | Axe Impact Giant Thuddy Hits On Wood Floor 6 | ProSoundEffects | 1.2 | 0.483 | 0.732 | 59/38/1/0 | BossSlam, BossThorns, TreTramDotStrike |
| AxeWood4 | 9113225734 | Axe Impact Giant Thuddy Hits On Wood Floor 2 | ProSoundEffects | 0.7 | 0.349 | 0.722 | 61/21/9/8 | BossThorns |
| BambooSwish3 | 9125495641 | Dowel Swish Bamboo Thick Midrange Leg Kicks | ProSoundEffects | 0.6 | 0.216 | 0.609 | 16/74/7/0 | HitWindLight, BreathStartWind, WindBladeCast, StormStepCast, BossThorns, MangStrike, TreGayStrike, MountFlip |
| BambooSwish4 | 9125496167 | Dowel Swish Bamboo Thick Midrange Leg Kicks | ProSoundEffects | 0.5 | 0.173 | 0.484 | 10/84/4/0 | HitWindLight, BreathStartWind, WindBladeCast, WindVortexCast, StormStepCast, BossThorns, MangStrike, TreGayStrike, MountFlip |
| BambooSwish6 | 9125495493 | Dowel Swish Bamboo Thick Midrange Leg Kicks | ProSoundEffects | 0.8 | 0.159 | 0.494 | 56/40/1/0 | HitWindLight, WindBladeCast, WindVortexCast, BossThorns, MangStrike, TreGayStrike |
| BeastMix3 | 9116967287 | Monster Vocals 1 | ProSoundEffects | 3.1 | 0.453 | 1.0 | 64/33/1/0 | AdultRoar, BossRoar |
| BigSplash2 | 9119479214 | Splashes Large Objects Thrown In Water 3 | ProSoundEffects | 3.4 | 0.212 | 0.522 | 13/47/24/13 | FusionPair_SteamSpring |
| BirdA1 | 9114622898 | Goat Birds Chirp 2 | ProSoundEffects | 1.3 | 0.022 | 0.059 | 1/93/4/0 | BirdCall |
| BirdA2 | 9114623426 | Goat Birds Chirp 12 | ProSoundEffects | 1.3 | 0.028 | 0.074 | 0/93/6/0 | BirdCall |
| BirdA3 | 9114622894 | Goat Birds Chirp 1 | ProSoundEffects | 1.5 | 0.101 | 0.185 | 0/99/0/0 | BirdCall |
| BirdA4 | 9114623078 | Goat Birds Chirp 4 | ProSoundEffects | 2.2 | 0.017 | 0.039 | 1/96/2/0 | BirdCall |
| BodyFall1 | 9113470969 | Body Fall Heavy Rustle 3 | ProSoundEffects | 2.4 | 0.286 | 0.608 | 15/54/19/11 | MountLand |
| BodyFall2 | 9113469292 | Body Fall 1 | ProSoundEffects | 1.7 | 0.462 | 0.812 | 40/57/1/0 | PlayerHurt, PlayerDown, MountLand |
| BodyFall3 | 9113470178 | Body Fall Heavy 3 | ProSoundEffects | 2.2 | 0.351 | 0.794 | 15/72/9/2 | PlayerHurt, MountLand |
| BodyFall4 | 9113480915 | Body Fall Thud 2 | ProSoundEffects | 1.1 | 0.247 | 0.512 | 39/55/4/0 | PlayerHurt, DismountLand |
| BodyHit1 | 9113487470 | Body Hit 2 | ProSoundEffects | 1.1 | 0.137 | 0.453 | 84/14/0/0 | HitFireLight, HitIceLight, HitStormLight, HitWindLight, MangStrike, FootBaby |
| BodyHit2 | 9113487341 | Body Hit 1 | ProSoundEffects | 0.8 | 0.175 | 0.56 | 97/2/0/0 | HitFireLight, HitIceLight, HitStormLight, EggCrack2, IceLanceBlast, MangStrike |
| BodyHit3 | 9113487449 | Body Hit 3 | ProSoundEffects | 0.8 | 0.188 | 0.517 | 97/2/0/0 | HitWindLight, IceLanceBlast, MangStrike, MountLeap, DismountLand |
| BodyHit4 | 9113487646 | Body Hit 9 | ProSoundEffects | 0.6 | 0.096 | 0.232 | 95/4/0/0 | HitFireLight, HitIceLight, HitStormLight, HitWindLight, FootBaby |
| BodyHit6 | 9113485579 | Body Hit 1 | ProSoundEffects | 0.9 | 0.13 | 0.445 | 96/2/0/0 | FootBaby, MountLeap |
| BoomPass1 | 9113551598 | Boom Pass By Low End Multiple Variations 2 | ProSoundEffects | 3.5 | 0.077 | 0.173 | 94/5/0/0 | FlightSwoosh, FireBallCast, StormChainCast |
| BoomPass2 | 9125404594 | Boom Pass By Subtle Low End Five Variations | ProSoundEffects | 3.2 | 0.073 | 0.172 | 94/5/0/0 | FlightSwoosh, BreathEndWind, FireBallCast |
| BoomPass3 | 9125404568 | Boom Pass By Subtle Low End Five Variations | ProSoundEffects | 3.1 | 0.072 | 0.174 | 94/5/0/0 | FlightSwoosh, FireBallCast, StormChainCast |
| BowCreak1 | 9125407239 | Bow Stretches Wood Creaking Ripping Tearing | ProSoundEffects | 1.1 | 0.085 | 0.515 | 0/29/48/21 | MangWindup |
| BowCreak2 | 9125407481 | Bow Stretches Wood Creaking Ripping Tearing | ProSoundEffects | 1.1 | 0.093 | 0.524 | 0/16/72/10 | MangWindup |
| BowCreak3 | 9125405163 | Bow Stretches Wood Creaking Ripping Tearing | ProSoundEffects | 0.8 | 0.098 | 0.529 | 0/29/54/15 | MangWindup |
| BuildUp1 | 9126102843 | Time Warp Searing Build Up Large Suck Rumble | ProSoundEffects | 2.9 | 0.053 | 0.13 | 87/11/0/0 | EvolveStart, FusionScene |
| BullBreath1 | 9113629973 | Bull Breaths 9 | ProSoundEffects | 0.9 | 0.044 | 0.117 | 10/77/11/0 | AdultBreathe |
| BullBreath2 | 9113630543 | Bull Breaths 19 | ProSoundEffects | 0.6 | 0.058 | 0.13 | 8/79/11/0 | AdultBreathe |
| CalmBirds | 9112802475 | Jungle Birds 1 | ProSoundEffects | 36.0 | 0.012 | 0.03 | 2/14/21/60 | AreaBiaRung |
| Chimes3 | 9120752412 | Wind Chimes Random Metal Ceramic Clinks 6 | ProSoundEffects | 4.1 | 0.013 | 0.054 | 0/19/66/14 | EggBurst, HatchReveal_Epic, BossPurify, MobPurify |
| Chimes4 | 9120751432 | Wind Chimes Random Metal Ceramic Clinks 1 | ProSoundEffects | 3.6 | 0.038 | 0.157 | 0/18/71/9 | PlayerUp, HatchReveal_Common, HatchReveal_Rare, LevelUp, Heart, MobPurify, UiMerge, LanternBell |
| ClothFlap2 | 9113819222 | Cloth Flap 2 | ProSoundEffects | 0.5 | 0.24 | 0.544 | 47/52/0/0 | MountFlip |
| ClothFlap3 | 9113819190 | Cloth Flap 1 | ProSoundEffects | 0.6 | 0.25 | 0.599 | 68/31/0/0 | MountLeap, MountFlip |
| ClothFlap4 | 9113819490 | Cloth Flap 6 | ProSoundEffects | 0.6 | 0.134 | 0.319 | 6/93/0/0 | MountLeap |
| CloudSwirl1 | 9125443744 | Clouds Swirl Swirling Steamy Rumble Churning | ProSoundEffects | 36.0 | 0.101 | 0.321 | 78/20/0/0 | FlightWindHi |
| CloudSwirl2 | 9125443949 | Clouds Swirl Swirling Steamy Rumble Churning | ProSoundEffects | 36.0 | 0.116 | 0.296 | 50/49/0/0 | FlightWindLo |
| CloudSwirl3 | 9125443951 | Clouds Swirl Swirling Steamy Rumble Churning | ProSoundEffects | 36.0 | 0.125 | 0.304 | 71/28/0/0 | BreathLoopWind, CaveAir |
| CoffinCreak1 | 9126263691 | Wood Groan Creak Opening Wood Chest Coffin 1 | ProSoundEffects | 1.9 | 0.04 | 0.246 | 1/61/31/5 | TreGayWindup |
| CoffinCreak2 | 9120881979 | Wood Groan Creak Opening Wood Chest Coffin 9 | ProSoundEffects | 0.8 | 0.062 | 0.225 | 41/57/1/0 | TreGayWindup |
| CoffinCreak3 | 9120881682 | Wood Groan Creak Opening Wood Chest Coffin 5 | ProSoundEffects | 1.1 | 0.105 | 0.428 | 5/80/11/2 | TreGayWindup |
| Coin1 | 9113849651 | Coin Throws 3 | ProSoundEffects | 1.4 | 0.255 | 0.656 | 0/0/0/99 | Gold, UiBuy |
| Coin2 | 9113849731 | Coin Throws 2 | ProSoundEffects | 1.7 | 0.234 | 0.627 | 0/0/0/99 | Gold, UiBuy |
| Coin4 | 9113850111 | Coin Throws 8 | ProSoundEffects | 1.5 | 0.273 | 0.626 | 0/0/0/99 | Gold |
| CoinJingle1 | 9113849492 | Coins Or Keys Jingle 6 | ProSoundEffects | 1.2 | 0.066 | 0.189 | 0/0/0/99 | UiBuy |
| CrabMonster2 | 9113987603 | Creature Vocal Giant Crab Monster Roars 1 | ProSoundEffects | 6.2 | 0.258 | 0.488 | 27/69/1/0 | AdultRoar, HatchReveal_Legendary, BossRoar, TreTramDotWindup |
| CricketFrog | 9112762863 | Crickets And Frogs 1 | ProSoundEffects | 41.0 | 0.033 | 0.132 | 0/0/99/0 | AreaSuoiDomDom |
| CubGrowl1 | 9116290233 | Lion Cub Short Growls 10 | ProSoundEffects | 2.1 | 0.288 | 0.648 | 1/95/2/0 | BabyPeek, MangWindup, MangHurt |
| CubGrowl2 | 9116290245 | Lion Cub Short Growls 9 | ProSoundEffects | 1.9 | 0.357 | 0.735 | 1/98/0/0 | BabyPeek, BabyShake, Heart, MangWindup, MangHurt |
| CubGrowl3 | 9116290197 | Lion Cub Short Growls 8 | ProSoundEffects | 2.8 | 0.235 | 0.489 | 1/97/0/0 | BabyPeek, MangWindup |
| CubGrowl4 | 9116290016 | Lion Cub Short Growls 7 | ProSoundEffects | 3.5 | 0.223 | 0.482 | 2/97/0/0 | BabyShake, MangHurt |
| CubRoar1 | 9116288510 | Lion Cub Roar 1 | ProSoundEffects | 2.5 | 0.336 | 0.841 | 1/97/0/0 | PlayerUp, YouthCall |
| CubRoar2 | 9116288693 | Lion Cub Roar 4 | ProSoundEffects | 1.7 | 0.155 | 0.406 | 0/99/0/0 | BabyChirp |
| CubRoar3 | 9116289317 | Lion Cub Roar 10 | ProSoundEffects | 1.6 | 0.245 | 0.575 | 0/99/0/0 | BabyChirp |
| CubRoar4 | 9116288897 | Lion Cub Roar 7 | ProSoundEffects | 2.1 | 0.298 | 0.695 | 0/99/0/0 | YouthCall, BabyChirp |
| CubRoar6 | 9116288759 | Lion Cub Roar 3 | ProSoundEffects | 1.7 | 0.218 | 0.495 | 0/99/0/0 | BabyChirp |
| Cymbal3 | 9113966184 | Crash Cymbal Metal Hit Various Hits 2 | ProSoundEffects | 5.6 | 0.151 | 0.559 | 0/45/31/22 | HatchReveal_Mythic, EvolveReveal, FusionPair_Resonance |
| CymbalSwell1 | 9125626856 | Light Cone Suck Synth And Reverse Cymbal Bui | ProSoundEffects | 3.1 | 0.25 | 0.812 | 0/88/10/1 | FusionScene |
| CymbalSwell2 | 9125626779 | Light Cone Suck Synth And Reverse Cymbal Bui | ProSoundEffects | 5.5 | 0.21 | 0.582 | 23/74/2/0 | EvolveStart |
| DinoStep1 | 9114080709 | Dinosaur Footsteps Boomy Thumps 16 | ProSoundEffects | 2.0 | 0.08 | 0.203 | 95/2/1/0 | MountRunStep, FootYouth |
| DinoStep3 | 9114081009 | Dinosaur Footsteps Boomy Thumps 22 | ProSoundEffects | 0.9 | 0.078 | 0.175 | 95/3/1/0 | MountRunStep, FootYouth |
| DinoStep4 | 9114080859 | Dinosaur Footsteps Boomy Thumps 17 | ProSoundEffects | 1.8 | 0.076 | 0.176 | 95/3/1/0 | MountRunStep, FootYouth |
| DinoStep5 | 9114080407 | Dinosaur Footsteps Boomy Thumps 10 | ProSoundEffects | 1.9 | 0.073 | 0.188 | 89/7/3/0 | MountRunStep |
| DirtBoom1 | 9114086657 | Dirt Explosion 1 | ProSoundEffects | 1.1 | 0.121 | 0.598 | 12/65/14/7 | MountLand |
| DirtBoom2 | 9114086583 | Dirt Explosion 4 | ProSoundEffects | 1.9 | 0.393 | 0.993 | 27/60/8/3 | FireBallBlast, WindVortexBlast, BossSlam, BossRoots, AdultLand |
| DirtBoom3 | 9114086949 | Dirt Explosion 1 | ProSoundEffects | 1.9 | 0.388 | 0.983 | 16/64/11/6 | FireBallBlast, WindVortexBlast, BossSlam, BossRoots, MountLand |
| DirtBoom4 | 9114086405 | Dirt Explosion 1 | ProSoundEffects | 3.4 | 0.337 | 0.987 | 28/59/8/2 | FireBallBlast, BossSlam, BossRoots, FusionPair_FireTornado, AdultLand |
| DirtHit1 | 9114109952 | Dirt Impacts 2 | ProSoundEffects | 1.3 | 0.063 | 0.258 | 4/36/38/20 | MountRunStep |
| Drip1 | 9126190246 | Water Drips Into Filled Bowl Cave Water Drop | ProSoundEffects | 2.7 | 0.136 | 0.377 | 0/97/1/1 | CaveDrip |
| Drip2 | 9126190364 | Water Drips Into Filled Bowl Cave Water Drop | ProSoundEffects | 1.9 | 0.31 | 0.681 | 1/88/8/2 | CaveDrip |
| Drip3 | 9126190182 | Water Drips Into Filled Bowl Cave Water Drop | ProSoundEffects | 1.5 | 0.243 | 0.712 | 0/81/16/1 | CaveDrip |
| Drip4 | 9126190341 | Water Drips Into Filled Bowl Cave Water Drop | ProSoundEffects | 4.4 | 0.154 | 0.625 | 0/63/31/4 | CaveDrip |
| Eerie1 | 9112775612 | Eerie Presence 1 | ProSoundEffects | 36.0 | 0.154 | 0.33 | 97/2/0/0 | AreaSanMocTinh |
| Eerie2 | 9112775901 | Eerie Presence 3 | ProSoundEffects | 63.9 | 0.085 | 0.217 | 94/5/0/0 | CaveAir |
| EggCrunch1 | 9113959332 | Crack Egg Crunchy 9 | ProSoundEffects | 1.1 | 0.105 | 0.492 | 1/27/37/33 | EggCrack1 |
| EggCrunch2 | 9113959343 | Crack Egg Crunchy 11 | ProSoundEffects | 1.0 | 0.114 | 0.502 | 1/8/54/35 | EggCrack1, EggCrack3 |
| EggCrunch3 | 9113959071 | Crack Egg Crunchy 6 | ProSoundEffects | 1.3 | 0.062 | 0.391 | 4/19/32/43 | EggCrack2 |
| EggCrunch4 | 9113958797 | Crack Egg Crunchy 4 | ProSoundEffects | 1.4 | 0.079 | 0.487 | 1/14/34/50 | EggCrack2 |
| EggCrunch6 | 9113958660 | Crack Egg Crunchy 1 | ProSoundEffects | 6.4 | 0.136 | 0.542 | 5/19/32/42 | EggBurst |
| ElephantRoar1 | 9114300445 | Elephant Roars 1 | ProSoundEffects | 8.1 | 0.295 | 0.667 | 3/96/0/0 | BossRoar, BossStun |
| ElephantRoar4 | 9114297519 | Elephant Growls 1 | ProSoundEffects | 4.8 | 0.156 | 0.374 | 80/18/0/0 | AdultRoar |
| ElephantRoar5 | 9114297664 | Elephant Growls 2 | ProSoundEffects | 6.4 | 0.17 | 0.31 | 31/68/0/0 | AdultRoar, BossRoar, TreTramDotWindup |
| EnergyRumble | 9118748093 | Rumble Constant Roar Energy Building 2 | ProSoundEffects | 35.2 | 0.067 | 0.147 | 65/34/0/0 | EggHold |
| FastPass1 | 9114374625 | Fast Pass By Airy Whooshes Windy 18 | ProSoundEffects | 1.0 | 0.096 | 0.23 | 76/22/0/0 | BossSlam |
| FastPass2 | 9114374276 | Fast Pass By Airy Whooshes Windy 11 | ProSoundEffects | 0.8 | 0.055 | 0.178 | 24/73/1/0 | BossSlam |
| FireBall2 | 9117985343 | Pyro Fire Ball Burst 1 | ProSoundEffects | 1.9 | 0.22 | 0.375 | 72/25/1/0 | HitFireHeavy, BreathStartFire, FireBallBlast, FireCoilBlast |
| FireBall3 | 9117985469 | Pyro Fire Ball Burst 3 | ProSoundEffects | 2.4 | 0.229 | 0.683 | 61/32/4/1 | HitFireHeavy, FireBallBlast, FireCoilBlast |
| FireBall4 | 9117985841 | Pyro Fire Ball Burst 5 | ProSoundEffects | 2.4 | 0.289 | 0.702 | 82/14/1/0 | HitFireHeavy, BreathStartFire, FireBallBlast, FireCoilBlast |
| FireWhoosh2 | 9114428740 | Fireball Pass By 1 | ProSoundEffects | 4.0 | 0.178 | 0.504 | 84/12/1/1 | FireCoilCast, FireCoilBlast |
| FireWhoosh3 | 9114428742 | Fireball Burning Whoosh By 1 | ProSoundEffects | 5.8 | 0.431 | 1.0 | 89/9/1/0 | FusionPair_FireTornado |
| FireWhoosh4 | 9114428863 | Fireball Pass By 2 | ProSoundEffects | 4.0 | 0.186 | 0.616 | 88/9/1/0 | FireCoilCast, FireCoilBlast |
| FireWhooshLoop | 9112780561 | Fire Whoosh 1 | ProSoundEffects | 49.0 | 0.051 | 0.202 | 47/52/0/0 | BreathLoopFire |
| Flame1 | 9114446852 | Fire Whoosh 15 | ProSoundEffects | 0.8 | 0.117 | 0.403 | 14/67/9/8 | HitFireLight, BreathStartFire, FireBallCast, FireCoilCast |
| Flame2 | 9114446277 | Fire Whoosh 6 | ProSoundEffects | 1.5 | 0.228 | 0.511 | 7/85/3/2 | HitFireLight, BreathStartFire, FireBallCast, FireCoilCast |
| Flame3 | 9114444052 | Fire Whoosh 5 | ProSoundEffects | 1.3 | 0.116 | 0.414 | 62/32/0/4 | HitFireLight, BreathStartFire, FireBallCast, FireCoilCast |
| FlameLick1 | 9114463410 | Flame Licks 10 | ProSoundEffects | 1.9 | 0.182 | 0.523 | 54/44/0/0 | BreathEndFire |
| FlameLick2 | 9114463219 | Flame Licks 8 | ProSoundEffects | 1.7 | 0.177 | 0.508 | 61/37/0/0 | BreathEndFire |
| Flash1 | 9116275998 | Lightning Flashes Quick Electrical Bursts 13 | ProSoundEffects | 1.3 | 0.28 | 0.761 | 0/4/26/68 | StormChainCast, StormStepCast |
| Flash2 | 9116276051 | Lightning Flashes Quick Electrical Bursts 11 | ProSoundEffects | 1.1 | 0.265 | 0.672 | 0/1/14/83 | StormChainCast, StormStepCast |
| Flash3 | 9116276288 | Lightning Flashes Quick Electrical Bursts 14 | ProSoundEffects | 0.9 | 0.263 | 0.652 | 0/1/28/69 | StormStepCast |
| Flash5 | 9116275285 | Lightning Flashes Quick Electrical Bursts 4 | ProSoundEffects | 1.1 | 0.27 | 0.771 | 0/3/30/65 | StormChainCast |
| FoliageCrunch1 | 9114515257 | Foliage Crunchy Rustle 1 | ProSoundEffects | 1.3 | 0.222 | 0.539 | 1/32/46/19 | BabyShake, FootHeavy, FootYouth, FootBaby, DismountLand |
| FoliageCrunch3 | 9114515722 | Foliage Crunchy Rustle 10 | ProSoundEffects | 2.7 | 0.206 | 0.793 | 0/19/49/31 | BabyShake, FootHeavy, FootYouth, FootBaby, DismountLand |
| ForceField | 9125566550 | Force Field Constant Sci Fi Electrical Arcin | ProSoundEffects | 27.0 | 0.229 | 0.504 | 90/6/3/0 | BreathLoopStorm |
| FrogInsect | 9112786110 | Frogs And Insects 2 | ProSoundEffects | 58.0 | 0.101 | 0.185 | 0/0/98/0 | AreaRungSau |
| Gong1 | 9114630316 | Gong Hit Resonant Trail 1 | ProSoundEffects | 7.0 | 0.15 | 0.488 | 2/90/6/0 | HatchReveal_Legendary, BossGong, BossPurify |
| Gong2 | 9114630421 | Gong Hit Resonant Trail 2 | ProSoundEffects | 4.8 | 0.151 | 0.472 | 2/80/16/0 | HatchReveal_Mythic, BossGong, FusionPair_Resonance |
| Gong3 | 9125585526 | Gong Chinese Style Single Hits Various Versi | ProSoundEffects | 6.5 | 0.23 | 0.775 | 0/57/41/0 | LevelUp, BossGong |
| Gong4 | 9125585550 | Gong Chinese Style Single Hits Various Versi | ProSoundEffects | 5.8 | 0.16 | 0.553 | 0/42/51/5 | BossGong |
| GongWhoosh1 | 9114631053 | Gong Whoosh 2 | ProSoundEffects | 3.6 | 0.19 | 0.448 | 5/86/7/0 | UiMerge |
| GongWhoosh2 | 9114631036 | Gong Whoosh 1 | ProSoundEffects | 3.4 | 0.238 | 0.573 | 6/88/4/0 | HatchReveal_Epic |
| HollowRumble1 | 9112795571 | Hollow Rumble 2 | ProSoundEffects | 76.8 | 0.22 | 0.52 | 98/0/0/0 | AreaSanMocTinh |
| HowlWind1 | 9120698183 | Whoosh By Howling Wind Light Rumbling 7 | ProSoundEffects | 6.3 | 0.206 | 0.598 | 20/79/0/0 | WindVortexCast, FusionPair_ThunderSpout |
| HowlWind3 | 9120698408 | Whoosh By Howling Wind Light Rumbling 11 | ProSoundEffects | 6.5 | 0.214 | 0.637 | 25/74/0/0 | WindVortexCast, FusionPair_AuroraSnow |
| HowlWind4 | 9120698415 | Whoosh By Howling Wind Light Rumbling 12 | ProSoundEffects | 5.6 | 0.252 | 0.62 | 10/89/0/0 | WindVortexCast, FusionPair_FireTornado |
| IceBits1 | 9125610574 | Ice Break Small Pieces Break Fall To Concret | ProSoundEffects | 3.0 | 0.502 | 1.0 | 0/17/55/26 | BreathEndIce |
| IceBits2 | 9125610305 | Ice Break Small Pieces Break Fall To Concret | ProSoundEffects | 2.8 | 0.558 | 1.0 | 0/8/66/24 | BreathEndIce |
| IceCrackle1 | 9114858583 | Ice Crackle Large Block Cracks 1 | ProSoundEffects | 4.0 | 0.389 | 1.0 | 0/24/59/16 | IceGardenCast |
| IceCrackle2 | 9114858588 | Ice Crackle Large Block Cracks 3 | ProSoundEffects | 3.7 | 0.394 | 1.0 | 0/20/64/14 | IceGardenCast |
| IceCrackle3 | 9114858605 | Ice Crackle Large Block Cracks 2 | ProSoundEffects | 5.6 | 0.446 | 1.0 | 0/23/49/26 | IceGardenCast, FusionPair_CrystalRain |
| IceDrop2 | 9114856932 | Ice Chunk Drop Onto Concrete Some Break 3 | ProSoundEffects | 1.4 | 0.131 | 0.552 | 2/73/13/10 | IceLanceCast |
| IceDrop3 | 9114856903 | Ice Chunk Drop Onto Concrete Some Break 2 | ProSoundEffects | 1.5 | 0.253 | 0.594 | 5/79/11/3 | IceLanceCast |
| IceDrop4 | 9114857058 | Ice Chunk Drop Onto Concrete Some Break 5 | ProSoundEffects | 1.5 | 0.387 | 0.654 | 4/80/10/5 | IceLanceCast |
| IceFreeze1 | 9125611419 | Ice Freeze Large Piece Crackles Liquid Nitro | ProSoundEffects | 2.5 | 0.574 | 1.0 | 0/12/66/21 | IceGardenBlast |
| IceFreeze2 | 9125611312 | Ice Freeze Large Piece Crackles Liquid Nitro | ProSoundEffects | 6.3 | 0.448 | 1.0 | 0/11/54/33 | BreathLoopIce |
| IceShatter1 | 9114855870 | Ice Block Drop To Concrete Shatter 1 | ProSoundEffects | 2.1 | 0.252 | 0.599 | 6/60/25/7 | HitIceLight, BreathStartIce |
| IceShatter2 | 9114856215 | Ice Block Drop To Concrete Shatter 2 | ProSoundEffects | 2.0 | 0.372 | 0.676 | 30/58/8/2 | HitIceHeavy, IceLanceBlast, IceGardenBlast |
| IceShatter3 | 9114856304 | Ice Block Drop To Concrete Shatter 3 | ProSoundEffects | 1.7 | 0.286 | 0.715 | 20/27/39/11 | HitIceLight, HitIceHeavy, BreathStartIce, IceLanceBlast, IceGardenBlast |
| IceShatter4 | 9114855626 | Ice Block Drop To Concrete Shatter 1 | ProSoundEffects | 1.3 | 0.164 | 0.581 | 7/56/27/8 | HitIceLight |
| IceShatter6 | 9114856372 | Ice Block Drop To Concrete Shatter 5 | ProSoundEffects | 2.6 | 0.466 | 0.826 | 44/51/3/1 | HitIceHeavy, IceLanceBlast, IceGardenBlast, FusionPair_CrystalRain |
| JungleDawn1 | 9112807051 | Jungle Dawn 3 | ProSoundEffects | 36.0 | 0.002 | 0.008 | 68/18/10/2 | AreaRungSau |
| JungleDawn2 | 9112806424 | Jungle Dawn 1 | ProSoundEffects | 36.0 | 0.008 | 0.019 | 66/12/18/2 | AreaSuoiDomDom |
| LightningCrack3 | 9126068434 | Synth Lightning Crack Sharp Some Rolling Tai | ProSoundEffects | 4.6 | 0.162 | 0.438 | 14/78/6/0 | StormChainBlast, StormStepBlast |
| LightningCrack4 | 9126069469 | Synth Lightning Crack Sharp Some Rolling Tai | ProSoundEffects | 4.7 | 0.141 | 0.45 | 16/76/6/0 | StormChainBlast, StormStepBlast |
| LionBlast1 | 9116302323 | Lion Roar Short Blast Attack Angry Sharp 2 | ProSoundEffects | 1.3 | 0.187 | 0.47 | 29/51/13/5 | BreathStartFire, BreathStartIce, BreathStartStorm, BreathStartWind, FireBallCast |
| LionBlast2 | 9116302511 | Lion Roar Short Blast Attack Angry Sharp 4 | ProSoundEffects | 1.6 | 0.273 | 0.578 | 39/41/14/4 | YouthCall, FireBallCast |
| LionBlast3 | 9116302309 | Lion Roar Short Blast Attack Angry Sharp 1 | ProSoundEffects | 1.5 | 0.158 | 0.356 | 27/52/14/5 | BreathStartFire, BreathStartIce, BreathStartStorm, BreathStartWind, FireBallCast |
| LionBlast4 | 9116302367 | Lion Roar Short Blast Attack Angry Sharp 3 | ProSoundEffects | 2.4 | 0.352 | 0.745 | 57/26/15/0 | YouthCall |
| LionLunge1 | 9125629224 | Lion Roar Short Attack Lunge Jumping Fightin | ProSoundEffects | 3.7 | 0.284 | 0.665 | 8/88/3/0 | AdultRoar |
| LionLunge2 | 9125629454 | Lion Roar Short Attack Lunge Jumping Fightin | ProSoundEffects | 3.6 | 0.319 | 0.677 | 15/81/2/0 | AdultRoar, FusionScene, FusionPair_Resonance |
| LionLunge3 | 9125629222 | Lion Roar Short Attack Lunge Jumping Fightin | ProSoundEffects | 3.5 | 0.208 | 0.644 | 8/83/6/1 | YouthCall |
| LionSnarl1 | 9116303194 | Lion Roar Snarl Growl Inhale Exhale 1 | ProSoundEffects | 2.6 | 0.242 | 0.516 | 28/67/3/0 | AdultGrowl, YouthCall, FireCoilCast |
| LionSnarl2 | 9116303533 | Lion Roar Snarl Growl Inhale Exhale 3 | ProSoundEffects | 3.3 | 0.26 | 0.619 | 33/63/2/0 | AdultGrowl, YouthCall, FireCoilCast |
| LionSnarl3 | 9116303929 | Lion Roar Snarl Growl Inhale Exhale 8 | ProSoundEffects | 3.1 | 0.35 | 0.686 | 25/70/3/0 | AdultGrowl |
| LionTired1 | 9116306703 | Lion Roar Tired 2 | ProSoundEffects | 4.0 | 0.225 | 0.535 | 67/32/0/0 | AdultGrowl, AdultBreathe |
| LionTired2 | 9116304872 | Lion Roar Tired 12 | ProSoundEffects | 1.4 | 0.162 | 0.315 | 75/24/0/0 | AdultGrowl, AdultBreathe, BreathEmpty |
| LionTired3 | 9116305961 | Lion Roar Tired 26 | ProSoundEffects | 1.2 | 0.125 | 0.302 | 77/22/0/0 | AdultBreathe, BreathEmpty |
| LionTired4 | 9116308360 | Lion Roar Tired 7 | ProSoundEffects | 2.8 | 0.329 | 0.72 | 61/38/0/0 | PlayerDown, AdultGrowl |
| Macaw3 | 9116333071 | Macaw Various Versions 7 | ProSoundEffects | 1.5 | 0.176 | 0.433 | 0/15/82/1 | BirdCall |
| MachoFire | 9112825609 | Macho Destructo Fire 2 | ProSoundEffects | 53.2 | 0.439 | 0.667 | 88/10/0/0 | BreathLoopFire |
| MagicGlow | 9125636403 | Magic Glow Constant Arcing Zaps Electrical H | ProSoundEffects | 47.2 | 0.268 | 0.8 | 0/64/34/0 | BreathLoopStorm |
| MassiveStep1 | 9116478399 | Massive Footstep Impact 22 | ProSoundEffects | 1.3 | 0.262 | 0.438 | 98/1/0/0 | FootHeavy |
| MassiveStep2 | 9116476848 | Massive Footstep Impact 4 | ProSoundEffects | 1.3 | 0.367 | 0.614 | 99/0/0/0 | BossStep, MountLand, AdultLand |
| MassiveStep3 | 9116479622 | Massive Footstep Impact 12 | ProSoundEffects | 1.4 | 0.306 | 0.493 | 98/1/0/0 | FootHeavy |
| MassiveStep4 | 9116477734 | Massive Footstep Impact 14 | ProSoundEffects | 1.6 | 0.4 | 0.698 | 99/0/0/0 | BossStep, MountLand, AdultLand |
| MassiveStep5 | 9116480085 | Massive Footstep Impact 17 | ProSoundEffects | 1.6 | 0.308 | 0.653 | 97/2/0/0 | BossStep, FootHeavy, MountLand |
| MetalWhomp1 | 9116907550 | Metal Whomps Deep Pounding Impacts 3 | ProSoundEffects | 0.7 | 0.221 | 0.59 | 95/4/0/0 | HitFireHeavy, HitIceHeavy, HitStormHeavy, HitWindHeavy, EggCrack3, WindBladeBlast, IceLanceBlast, StormChainBlast, MobPurify |
| MetalWhomp2 | 9116907754 | Metal Whomps Deep Pounding Impacts 5 | ProSoundEffects | 1.1 | 0.423 | 0.652 | 96/3/0/0 | HitFireHeavy, HitIceHeavy, HitStormHeavy, HitWindHeavy, WindBladeBlast, IceLanceBlast, StormChainBlast |
| MetalWhomp3 | 9116907739 | Metal Whomps Deep Pounding Impacts 4 | ProSoundEffects | 0.9 | 0.252 | 0.504 | 97/2/0/0 | HitFireHeavy, HitIceHeavy, HitStormHeavy, HitWindHeavy, HatchReveal_Rare, WindBladeBlast, IceLanceBlast, StormChainBlast, MobPurify, UiMerge |
| Owl1 | 9117181540 | Owl Hooting Reverberant Several 1 | ProSoundEffects | 5.5 | 0.117 | 0.199 | 0/99/0/0 | CuMocWindup, OwlCall |
| Owl2 | 9117181543 | Owl Hooting Reverberant Dry Several 5 | ProSoundEffects | 8.3 | 0.052 | 0.096 | 0/99/0/0 | CuMocWindup, OwlCall |
| Owl3 | 9117181035 | Owl Hooting Reverberant Dry Several 1 | ProSoundEffects | 8.0 | 0.111 | 0.199 | 0/99/0/0 | CuMocWindup, OwlCall |
| PaperMove2 | 9125723208 | Paper Movement Cu Handling Grabs Flips Wavin | ProSoundEffects | 1.3 | 0.041 | 0.319 | 5/64/21/8 | UiClick |
| Parakeet1 | 9117236946 | Parakeet Chirps 6 | ProSoundEffects | 2.7 | 0.048 | 0.11 | 0/14/85/0 | BirdCall |
| Parakeet2 | 9117236763 | Parakeet Chirps 3 | ProSoundEffects | 3.5 | 0.081 | 0.151 | 0/5/93/0 | BirdCall |
| Plasma1 | 9125742262 | Plasma Trails Constant Airy Whooshing Windy | ProSoundEffects | 33.2 | 0.123 | 0.284 | 25/74/0/0 | FlightWindHi, BreathLoopWind |
| Plasma2 | 9125742111 | Plasma Trails Constant Airy Whooshing Windy | ProSoundEffects | 18.0 | 0.126 | 0.387 | 35/64/0/0 | FlightWindLo |
| PowerBoom1 | 9117876706 | Power Explosions Big Heavy Searing Boom 2 | ProSoundEffects | 4.9 | 0.353 | 0.73 | 56/38/4/0 | EvolveReveal, BossPurify, FusionPair_PlasmaCannon |
| PowerBoom2 | 9126102254 | Time Warp Big Explosion Blast Boom Tonal Tai | ProSoundEffects | 5.7 | 0.709 | 0.956 | 93/5/0/0 | HatchReveal_Mythic, FusionPair_Resonance |
| PowerBoom3 | 9120705982 | Whoosh Explosion 1 | ProSoundEffects | 1.8 | 0.474 | 1.0 | 77/20/1/0 | EggBurst, HatchReveal_Legendary, FireCoilBlast |
| PunchThud1 | 9117973532 | Punch Thud 9 | ProSoundEffects | 1.9 | 0.167 | 0.562 | 90/6/2/0 | PlayerHurt |
| PunchThud2 | 9117973375 | Punch Thud 8 | ProSoundEffects | 1.9 | 0.155 | 0.543 | 88/6/3/0 | PlayerHurt |
| PunchThud3 | 9117970694 | Punch Some Crack 5 | ProSoundEffects | 2.3 | 0.159 | 0.502 | 92/5/1/0 | PlayerHurt |
| QuakeCrack1 | 9114219864 | Earthquake Cracking 3 | ProSoundEffects | 5.1 | 0.255 | 0.627 | 64/27/7/0 | BossRoots |
| QuakeCrack2 | 9114219688 | Earthquake Cracking 2 | ProSoundEffects | 6.9 | 0.347 | 0.842 | 71/20/6/0 | BossRoots |
| QuakeDebris2 | 9114221264 | Earthquake Debris 2 | ProSoundEffects | 4.3 | 0.152 | 0.359 | 62/31/4/1 | BossStep |
| QuakeDebris3 | 9114220912 | Earthquake Debris 2 | ProSoundEffects | 3.8 | 0.132 | 0.345 | 51/39/5/3 | BossStep |
| RainStream2 | 9112854854 | Rain On Water 3 | ProSoundEffects | 57.8 | 0.046 | 0.17 | 3/95/1/0 | AreaSuoiDomDom |
| Raven1 | 9118066001 | Raven 4 | ProSoundEffects | 1.1 | 0.091 | 0.262 | 0/79/16/3 | CuMocStrike, CuMocHurt |
| Raven2 | 9118066003 | Raven 5 | ProSoundEffects | 0.9 | 0.113 | 0.317 | 0/86/12/0 | CuMocStrike, CuMocHurt |
| Raven3 | 9118066014 | Raven 3 | ProSoundEffects | 1.1 | 0.092 | 0.272 | 0/76/19/3 | CuMocStrike, CuMocHurt |
| RockCrack4 | 9125869141 | Rock Cracks Rock Hitting Rock Impact Debris | ProSoundEffects | 1.5 | 0.051 | 0.235 | 13/33/34/18 | MountRunStep |
| RockTumble3 | 9125884445 | Rocks Tumble Falling Down Cliff Grit Scatter | ProSoundEffects | 3.3 | 0.071 | 0.239 | 65/28/4/1 | AdultLand |
| RulerSwish1 | 9126283592 | Wood Swish Ruler Whoosh Fast Movement In Air | ProSoundEffects | 0.7 | 0.05 | 0.12 | 98/0/0/0 | TreGayWindup |
| RulerSwish2 | 9126283272 | Wood Swish Ruler Whoosh Fast Movement In Air | ProSoundEffects | 0.6 | 0.083 | 0.197 | 99/0/0/0 | TreGayWindup |
| SciBlast1 | 9118788799 | Sci- Fi Weapon 9 | ProSoundEffects | 3.2 | 0.18 | 0.409 | 31/54/13/0 | FusionPair_PlasmaCannon |
| Scroll1 | 9117231552 | Paper Scroll Unroll Handle 4 | ProSoundEffects | 1.1 | 0.092 | 0.494 | 0/20/71/8 | UiOpen, UiPoints |
| Scroll2 | 9117231544 | Paper Scroll Unroll Handle 3 | ProSoundEffects | 1.6 | 0.158 | 0.602 | 0/24/69/6 | UiClose |
| Shale1 | 9119050283 | Shale Break Low End Crackling Rock 1 | ProSoundEffects | 1.4 | 0.399 | 0.998 | 17/68/12/1 | EggBurst |
| Shale2 | 9119050772 | Shale Break Low End Crackling Rock 6 | ProSoundEffects | 1.2 | 0.277 | 0.995 | 25/64/9/0 | EggCrack2 |
| Shale3 | 9119050441 | Shale Break Low End Crackling Rock 2 | ProSoundEffects | 1.1 | 0.37 | 0.994 | 21/66/11/1 | EggCrack1 |
| Shale5 | 9119049668 | Shale Break Low End Crackling Rock 1 | ProSoundEffects | 1.9 | 0.365 | 0.941 | 56/37/5/0 | EggCrack3 |
| SharpPunch1 | 9119061517 | Sharp Punch 6 | ProSoundEffects | 1.9 | 0.144 | 0.443 | 72/16/10/1 | HitFireHeavy, HitIceHeavy, HitStormHeavy, HitWindHeavy |
| SharpPunch2 | 9119061515 | Sharp Punch 7 | ProSoundEffects | 2.0 | 0.088 | 0.327 | 58/28/12/0 | HitFireHeavy, HitIceHeavy, HitStormHeavy, HitWindHeavy |
| SharpPunch3 | 9119061631 | Sharp Punch 8 | ProSoundEffects | 2.0 | 0.108 | 0.386 | 66/19/12/1 | HitFireHeavy, HitIceHeavy, HitStormHeavy, HitWindHeavy |
| Shell1 | 9119070428 | Shell Grinds 6 | ProSoundEffects | 1.1 | 0.147 | 0.656 | 1/85/12/1 | EggShake |
| Shell2 | 9119071703 | Shell Grinds 7 | ProSoundEffects | 1.6 | 0.042 | 0.229 | 1/57/27/13 | EggShake |
| Shell3 | 9119071370 | Shell Grinds 5 | ProSoundEffects | 2.2 | 0.073 | 0.35 | 2/68/26/3 | EggShake |
| Shimmer1 | 9116418035 | Magic Tone Falling Shimmer Flanged 3 | ProSoundEffects | 3.3 | 0.099 | 0.315 | 0/0/35/64 | IceLanceCast |
| Shimmer2 | 9116418291 | Magic Tone Falling Shimmer Flanged 2 | ProSoundEffects | 6.3 | 0.087 | 0.298 | 0/2/71/25 | HatchReveal_Mythic, FusionPair_CrystalRain |
| Shimmer3 | 9116417884 | Magic Tone Falling Shimmer Flanged 1 | ProSoundEffects | 3.9 | 0.105 | 0.274 | 0/1/48/50 | HatchReveal_Rare, IceLanceCast |
| Shimmer4 | 9116418313 | Magic Tone Falling Shimmer Flanged 3 | ProSoundEffects | 4.6 | 0.126 | 0.376 | 0/0/53/46 | HatchReveal_Legendary, FusionPair_AuroraSnow |
| Slash1 | 9114486437 | Flesh Slash 8 | ProSoundEffects | 1.3 | 0.09 | 0.3 | 13/28/18/39 | WindBladeBlast |
| Slash2 | 9114486180 | Flesh Slash 2 | ProSoundEffects | 1.4 | 0.112 | 0.3 | 16/24/7/51 | WindBladeBlast |
| SonicBoom1 | 9119382258 | Sonic Boom 1 | ProSoundEffects | 4.5 | 0.609 | 1.0 | 98/1/0/0 | EvolveReveal, FireBallBlast, StormStepBlast, BossSlam, FusionPair_SteamSpring, FusionPair_PlasmaCannon |
| SonicBoom2 | 9120769331 | Wind Whoosh Sonic Boom Low End Impact 1 | ProSoundEffects | 5.8 | 0.784 | 1.0 | 95/4/0/0 | WindVortexBlast, BossSlam, FusionPair_FireTornado, FusionPair_ThunderSpout |
| SpiralWind | 9119462099 | Spiraling Wind Data Tunnel Travelling 1 | ProSoundEffects | 18.0 | 0.072 | 0.242 | 35/64/0/0 | AreaBiaRung, AreaRungSau, AreaSanMocTinh |
| Splinter4 | 9119483540 | Splintering Wood Break Drop Wobble 13 | ProSoundEffects | 1.0 | 0.218 | 0.466 | 3/65/24/7 | TreGayHurt |
| StaticZap1 | 9119594928 | Static Zap Impact Gun Shot Buzz Twice 2 | ProSoundEffects | 2.3 | 0.32 | 0.979 | 31/39/16/12 | HitStormHeavy, BreathStartStorm, StormChainCast, StormChainBlast, StormStepBlast |
| StaticZap2 | 9119594183 | Static Transform Thunder 1 | ProSoundEffects | 2.7 | 0.201 | 0.47 | 6/80/12/0 | HitStormHeavy, BreathStartStorm, StormChainCast, StormChainBlast, FusionPair_PlasmaCannon |
| SteamAir1 | 9125976163 | Spaceship Doors Air Release Some With Suck H | ProSoundEffects | 5.1 | 0.068 | 0.198 | 0/9/26/64 | BreathEndFire, BreathEndIce, BreathEmpty |
| SternWash1 | 9112871350 | Ship Stern Wash 2 | ProSoundEffects | 45.2 | 0.137 | 0.415 | 42/53/3/0 | SeaLoop |
| Stick3 | 9113581974 | Branch Snap Wood Stick Crack Various Sizes 3 | ProSoundEffects | 0.6 | 0.122 | 0.811 | 0/9/22/67 | TreGayHurt |
| SubBoom1 | 9119661508 | Sub Boom Slapback Element 2 | ProSoundEffects | 4.7 | 0.377 | 0.696 | 97/2/0/0 | PlayerHurt, PlayerDown, HatchReveal_Epic, IceGardenBlast, TreTramDotStrike, FusionPair_CrystalRain |
| SubBoom2 | 9119661511 | Sub Boom Slapback Element 1 | ProSoundEffects | 4.7 | 0.371 | 0.691 | 95/4/0/0 | PlayerHurt, EggBurst, LevelUp, IceGardenBlast, TreTramDotStrike, FusionPair_AuroraSnow |
| Suck1 | 9118158113 | Reversed Whoosh Backwards Hissing Burst 2 | ProSoundEffects | 1.3 | 0.183 | 0.5 | 8/73/12/5 | PlayerUp, BreathStartIce, BreathReady, StormStepCast, SkillReady |
| Suck2 | 9118158081 | Reversed Whoosh Backwards Hissing Burst 1 | ProSoundEffects | 1.3 | 0.064 | 0.219 | 13/61/14/10 | BreathReady, SkillReady |
| Suck3 | 9118158252 | Reversed Whoosh Backwards Hissing Burst 3 | ProSoundEffects | 1.5 | 0.144 | 0.434 | 13/67/11/7 | PlayerUp, HatchReveal_Common, BreathStartIce, StormStepCast, SkillReady |
| Suction1 | 9120736182 | Whoosh Suction 1 | ProSoundEffects | 3.7 | 0.241 | 0.717 | 30/69/0/0 | WindVortexCast, FusionScene |
| Suction2 | 9120736816 | Whoosh Suction 8 | ProSoundEffects | 3.7 | 0.259 | 0.754 | 8/90/0/0 | EvolveStart, WindVortexCast |
| Suction3 | 9120736369 | Whoosh Suction 4 | ProSoundEffects | 4.1 | 0.268 | 0.786 | 15/83/1/0 | WindVortexCast |
| SwordSwish1 | 9119749145 | Sword Swish 102 | ProSoundEffects | 1.0 | 0.328 | 0.839 | 0/50/8/40 | WindBladeCast |
| TempleSmall1 | 9119982410 | Temple Block Small Wooden Pinging Impacts 10 | ProSoundEffects | 1.4 | 0.157 | 0.308 | 0/99/0/0 | XpTick, NoMana, TreGayHurt, UiError |
| TempleSmall2 | 9119982397 | Temple Block Small Wooden Pinging Impacts 9 | ProSoundEffects | 1.4 | 0.186 | 0.312 | 0/97/2/0 | XpTick, BreathReady, NoMana, SkillReady, TreGayHurt, UiPoints |
| TempleSmall3 | 9119982224 | Temple Block Small Wooden Pinging Impacts 8 | ProSoundEffects | 1.5 | 0.182 | 0.297 | 0/98/1/0 | XpTick, SkillReady, TreGayHurt, UiPoints |
| TempleSmall4 | 9119982031 | Temple Block Small Wooden Pinging Impacts 4 | ProSoundEffects | 1.4 | 0.143 | 0.298 | 0/98/1/0 | NoMana, UiPoints |
| TempleSoft1 | 9120917813 | Wood Impacts Soft Impacts On Temple Blocks 6 | ProSoundEffects | 0.5 | 0.151 | 0.308 | 0/99/0/0 | Gold, MangHurt, UiClick, UiBuy |
| TempleSoft2 | 9120917438 | Wood Impacts Soft Impacts On Temple Blocks 1 | ProSoundEffects | 0.5 | 0.108 | 0.275 | 0/98/1/0 | CuMocHurt, UiHover |
| TempleSoft3 | 9120917861 | Wood Impacts Soft Impacts On Temple Blocks 7 | ProSoundEffects | 0.5 | 0.122 | 0.263 | 0/99/0/0 | Gold, MangHurt, UiClick |
| TempleSoft4 | 9120917794 | Wood Impacts Soft Impacts On Temple Blocks 5 | ProSoundEffects | 0.5 | 0.14 | 0.287 | 0/98/1/0 | CuMocHurt, UiHover |
| TempleSoft5 | 9120917978 | Wood Impacts Soft Impacts On Temple Blocks 8 | ProSoundEffects | 0.5 | 0.139 | 0.278 | 0/99/0/0 | Gold, CuMocHurt, UiClick |
| TempleSoft6 | 9120917604 | Wood Impacts Soft Impacts On Temple Blocks 3 | ProSoundEffects | 0.5 | 0.165 | 0.292 | 0/99/0/0 | MangHurt, UiOpen, UiClose |
| Thunder2 | 9120021818 | Thunder Sharp Striking Rumbling Crackling 1 | ProSoundEffects | 6.5 | 0.224 | 0.752 | 25/64/5/4 | StormStepBlast, FusionPair_ThunderSpout |
| ThunderLion1 | 9120031442 | Thunder With Lion Roar Searing Blast Growl 3 | Roblox | 4.1 | 0.133 | 0.285 | 45/51/2/0 | HatchReveal_Mythic |
| ThunderLow1 | 9126100301 | Thunder With Lion Roar Growl Low Rumble Roar | ProSoundEffects | 4.5 | 0.248 | 0.519 | 88/11/0/0 | AdultRoar, EvolveReveal, BossRoar |
| ThunderLow2 | 9126100407 | Thunder With Lion Roar Growl Low Rumble Roar | ProSoundEffects | 4.7 | 0.216 | 0.419 | 83/16/0/0 | AdultRoar, BossRoar |
| ThunderLow3 | 9126100708 | Thunder With Lion Roar Growl Low Rumble Roar | ProSoundEffects | 3.8 | 0.162 | 0.401 | 70/28/0/0 | BossRoar |
| ThunderLow4 | 9126100618 | Thunder With Lion Roar Growl Low Rumble Roar | ProSoundEffects | 3.5 | 0.159 | 0.364 | 82/16/0/0 | AdultGrowl |
| ThunderLow6 | 9126100731 | Thunder With Lion Roar Growl Low Rumble Roar | ProSoundEffects | 3.6 | 0.178 | 0.403 | 84/15/0/0 | AdultGrowl |
| Tibet1 | 9120033014 | Tibetan Instrument 3 | ProSoundEffects | 7.8 | 0.394 | 0.731 | 99/0/0/0 | BossGong, FusionPair_AuroraSnow |
| Tibet2 | 9120033190 | Tibetan Instrument 5 | ProSoundEffects | 8.3 | 0.403 | 0.728 | 99/0/0/0 | BossGong |
| TigerRoar4 | 9120049293 | Tiger Roars 6 | ProSoundEffects | 3.2 | 0.577 | 1.0 | 4/95/0/0 | AdultRoar |
| TigerRoar5 | 9120049316 | Tiger Roars 5 | ProSoundEffects | 3.4 | 0.128 | 0.418 | 40/57/1/0 | BossRoar |
| TreeCrack1 | 9120261684 | Tree Crack Slowly Breaking Apart 4 | ProSoundEffects | 8.4 | 0.41 | 0.824 | 50/47/1/0 | BossRoar, BossPurify |
| TreeCrack2 | 9120261701 | Tree Crack Slowly Breaking Apart 6 | ProSoundEffects | 7.6 | 0.396 | 0.815 | 68/31/0/0 | BossStun |
| WaterBoom1 | 9120549037 | Water Explosion Bubbling Surf 4 | ProSoundEffects | 9.1 | 0.101 | 0.214 | 74/22/1/1 | FusionPair_SteamSpring |
| WaterBoom3 | 9120503525 | Water Burst Boom Blast Some Whirring Hum 1 | ProSoundEffects | 3.8 | 0.367 | 0.801 | 21/24/26/27 | FusionPair_SteamSpring |
| WaterBoom4 | 9120502958 | Water Burst Boom Blast Hissing Spray 1 | ProSoundEffects | 3.4 | 0.248 | 0.767 | 35/19/22/22 | FusionPair_ThunderSpout |
| WaterLap1 | 9120572579 | Water Lap Small Waves 2 | ProSoundEffects | 41.1 | 0.019 | 0.055 | 71/24/3/0 | SeaLoop |
| WaterWake2 | 9120610020 | Water Wake Constant 1 | ProSoundEffects | 22.5 | 0.165 | 0.503 | 33/40/21/4 | BreathLoopIce |
| Whinny3 | 9119235227 | Small Creature Whinnying Whiny Neighing 3 | ProSoundEffects | 1.0 | 0.112 | 0.297 | 0/15/79/4 | BabyChirp |
| Whinny4 | 9119235230 | Small Creature Whinnying Whiny Neighing 4 | ProSoundEffects | 1.0 | 0.126 | 0.364 | 0/17/80/2 | BabyChirp |
| Whinny5 | 9119235222 | Small Creature Whinnying Whiny Neighing 5 | ProSoundEffects | 1.1 | 0.071 | 0.244 | 0/51/46/2 | BabyChirp, BabyPeek |
| Whinny6 | 9119235506 | Small Creature Whinnying Whiny Neighing 8 | ProSoundEffects | 0.6 | 0.081 | 0.2 | 0/5/88/5 | BabyPeek |
| Whip1 | 9120660402 | Whip Cracks 3 | ProSoundEffects | 1.3 | 0.304 | 0.689 | 0/23/60/14 | TreGayStrike |
| Whip3 | 9126212438 | Whip Cracks Recorded In Reverberant Hallway | ProSoundEffects | 1.1 | 0.131 | 0.447 | 2/61/33/2 | TreGayStrike |
| Whomp1 | 9113042060 | Acoustic Whomps 6 | ProSoundEffects | 0.8 | 0.13 | 0.21 | 99/0/0/0 | Heartbeat, EggShake, IceGardenCast, NoMana |
| Whomp2 | 9113041746 | Acoustic Whomps 2 | ProSoundEffects | 1.1 | 0.087 | 0.143 | 99/0/0/0 | Heartbeat, EggShake, EggCrack1, NoMana, UiError |
| Whomp3 | 9113041979 | Acoustic Whomps 5 | ProSoundEffects | 0.8 | 0.064 | 0.129 | 98/1/0/0 | EggShake |
| Whomp4 | 9119882039 | Synth Whomps 38 | ProSoundEffects | 0.9 | 0.17 | 0.262 | 99/0/0/0 | Heartbeat, HatchReveal_Common, BreathEndStorm, IceGardenCast, MobPurify |
| WingFlap1 | 9120776015 | Wing Flaps 24 | ProSoundEffects | 1.7 | 0.193 | 0.439 | 31/66/1/0 | CuMocWindup, MountLeap |
| WingFlap2 | 9120771864 | Wing Flaps 27 | ProSoundEffects | 0.7 | 0.175 | 0.517 | 54/45/0/0 | CuMocStrike, MountLeap |
| WingFlap3 | 9120776877 | Wing Flaps 1 | ProSoundEffects | 1.6 | 0.377 | 0.71 | 40/58/0/0 | CuMocWindup, CuMocStrike, AdultLand |
| WingFlap4 | 9120774711 | Wing Flaps 7 | ProSoundEffects | 1.4 | 0.192 | 0.434 | 29/68/1/0 | CuMocWindup, MountLeap |
| WingFlap5 | 9120777676 | Wing Flaps 6 | ProSoundEffects | 2.0 | 0.355 | 0.948 | 6/92/1/0 | CuMocStrike, AdultLand |
| WoodBeam1 | 9126267420 | Wood Hit Giant Wood Beam Dull Thuds Knocks 1 | ProSoundEffects | 0.8 | 0.164 | 0.663 | 71/25/3/0 | TreGayStrike, TreTramDotHurt |
| WoodBeam2 | 9120885468 | Wood Hit Giant Wood Beam Dull Thuds Knocks 7 | ProSoundEffects | 0.9 | 0.263 | 0.708 | 82/16/0/0 | BossStep, TreGayStrike, TreTramDotHurt |
| WoodBeam3 | 9126267607 | Wood Hit Giant Wood Beam Dull Thuds Knocks 1 | ProSoundEffects | 0.7 | 0.222 | 0.678 | 72/27/0/0 | TreGayStrike, TreTramDotHurt |
| WoodBeam4 | 9126267639 | Wood Hit Giant Wood Beam Dull Thuds Knocks 1 | ProSoundEffects | 0.8 | 0.17 | 0.489 | 92/7/0/0 | BossStep |
| WoodBeam5 | 9120885223 | Wood Hit Giant Wood Beam Dull Thuds Knocks 4 | ProSoundEffects | 0.8 | 0.23 | 0.467 | 90/9/0/0 | BossStep |
| WoodChop1 | 9120808574 | Wood Chopping Exterior Single Hits 12 | ProSoundEffects | 1.3 | 0.205 | 0.631 | 5/77/14/2 | WindBladeBlast, MangStrike, CuMocStrike |
| WoodChop2 | 9120811299 | Wood Chopping Exterior Single Hits 14 | ProSoundEffects | 0.6 | 0.202 | 0.594 | 11/84/3/0 | MangStrike |
| WoodChop3 | 9120807653 | Wood Chopping Exterior Single Hits 11 | ProSoundEffects | 1.4 | 0.156 | 0.648 | 15/70/11/2 | WindBladeBlast, CuMocStrike |
| WoodChop4 | 9120808946 | Wood Chopping Exterior Single Hits 17 | ProSoundEffects | 1.5 | 0.234 | 0.689 | 7/73/17/1 | WindBladeBlast, MangStrike, CuMocStrike |
| WoodCrack1 | 9120826936 | Wood Cracks Multiple Variations 4 | ProSoundEffects | 1.1 | 0.529 | 0.696 | 1/38/35/24 | BossThorns, TreTramDotHurt |
| WoodCrack2 | 9120826764 | Wood Cracks Multiple Variations 3 | ProSoundEffects | 1.8 | 0.47 | 0.826 | 3/25/48/22 | BossThorns, TreTramDotHurt |
| WoodCrash1 | 9120829330 | Wood Crash 5 | ProSoundEffects | 3.5 | 0.315 | 0.764 | 14/58/19/7 | BossRoots, TreTramDotStrike |
| WoodCrash2 | 9120829141 | Wood Crash 2 | ProSoundEffects | 3.5 | 0.307 | 0.739 | 13/58/20/6 | BossRoots, TreTramDotStrike |
| WoodCrash3 | 9120829387 | Wood Crash 6 | ProSoundEffects | 3.5 | 0.304 | 0.693 | 14/60/18/6 | BossRoots, TreTramDotStrike |
| WoodDeep1 | 9120819874 | Wood Crack Deep Clunky Scrapes Crackling 1 | ProSoundEffects | 4.1 | 0.684 | 0.87 | 89/10/0/0 | TreTramDotWindup |
| WoodDeep2 | 9120820293 | Wood Crack Deep Clunky Scrapes Crackling 1 | ProSoundEffects | 4.8 | 0.604 | 0.86 | 89/10/0/0 | TreTramDotWindup |
| Zap2 | 9114277402 | Electric Zaps 6 | ProSoundEffects | 2.1 | 0.164 | 0.69 | 1/11/34/52 | HitStormLight, BreathStartStorm |
| Zap3 | 9114277338 | Electric Zaps 4 | ProSoundEffects | 2.0 | 0.123 | 0.605 | 1/10/35/52 | HitStormLight, BreathEndStorm |
| Zap4 | 9114277623 | Electric Zaps 8 | ProSoundEffects | 2.0 | 0.147 | 0.725 | 1/12/40/45 | HitStormLight, BreathEndStorm |
| Zap5 | 9114277528 | Electric Zaps 7 | ProSoundEffects | 2.1 | 0.18 | 0.838 | 2/7/39/50 | HitStormLight, BreathStartStorm |
