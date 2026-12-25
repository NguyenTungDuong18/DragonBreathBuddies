# Tiếng thu thật và công thức nhiều lớp (Mốc 7B)

Dương đồng ý 25/12/2026 dùng tiếng Pro Sound Effects trên Creator Store. **Chỉ nhận người đăng `ProSoundEffects` hoặc `Roblox`.** Không tải file về máy, không lấy tiếng của người chơi khác.

- `src/client/Audio/Library.luau`: danh sách bản thu (mã, tên, dài, người đăng, đoạn cắt). `src/client/Audio/Recipes.luau`: mỗi tiếng là 1-4 lớp chồng nhau, mỗi lớp có độ trễ, độ to, cao độ, EQ, méo, đoạn cắt.
- Tiếng chưa có công thức vẫn lấy từ gói cũ ở phần dưới. Tiếng có công thức thì bỏ qua gói cũ.
- Mỗi nhóm có hai cách phối A và B, đổi ở bảng admin "Âm A/B". Dương chọn xong thì xóa cách kia.
- Lớp đầu luôn kêu ngay. Đông tiếng thì bỏ lớp phụ trước; trần vẫn là 24.
- Mới xong nhóm **Gầm**, và chưa nạp thử, chưa nghe trong Studio. Các nhóm khác chờ tra mã.
- Tạm mượn tiếng cũ tới khi có công thức: `BreathEmpty`, `BreathReady`, `XpTick`, `UiHover`, `FlightSwoosh`, `EvolveReveal` (cuối `AudioPack.luau`).

| Khóa | Mã | Tên trên Creator Store | Giây | Người đăng | Dùng cho |
| --- | --- | --- | --- | --- | --- |
| `LionLunge2` | 9125629224 | Lion Roar Short Attack Lunge Jumping Fighting 2 | 3.7 | ProSoundEffects | AdultRoar, YouthCall |
| `LionLunge5` | 9125629454 | Lion Roar Short Attack Lunge Jumping Fighting 5 | 3.6 | ProSoundEffects | AdultRoar, YouthCall |
| `LionBlast2` | 9116302323 | Lion Roar Short Blast Attack Angry Sharp 2 | 1.5 | ProSoundEffects | AdultRoar, YouthCall |
| `LionBlast4` | 9116302511 | Lion Roar Short Blast Attack Angry Sharp 4 | 1.8 | ProSoundEffects | AdultRoar, YouthCall |
| `LionSnarl1` | 9116303194 | Lion Roar Snarl Growl Inhale Exhale 1 | 2.6 | ProSoundEffects | AdultGrowl, YouthCall |
| `LionSnarl3` | 9116303533 | Lion Roar Snarl Growl Inhale Exhale 3 | 3.3 | ProSoundEffects | AdultGrowl, YouthCall |
| `LionSnarl8` | 9116303929 | Lion Roar Snarl Growl Inhale Exhale 8 | 3.1 | ProSoundEffects | AdultGrowl |
| `LionRumble1` | 9116300504 | Lion Roar Growl Exhale Low Rumble Breath 1 | 5.8 | ProSoundEffects | AdultRoar, AdultGrowl |
| `LionBeast6` | 9116292585 | Lion Roar Beast Snarl Inhale Exhale Breath 6 | 4.5 | ProSoundEffects | AdultRoar, AdultGrowl |
| `LionGargle2` | 9116299987 | Lion Roar Gargle Low Inhale Beast 2 | 6.0 | ProSoundEffects | AdultRoar, AdultBreathe |
| `LionTired2` | 9116306703 | Lion Roar Tired 2 | 4.0 | ProSoundEffects | AdultBreathe |
| `LionTired12` | 9116304872 | Lion Roar Tired 12 | 1.7 | ProSoundEffects | AdultGrowl, AdultBreathe |
| `LionTired26` | 9116305961 | Lion Roar Tired 26 | 1.3 | ProSoundEffects | AdultGrowl |
| `ThunderLion3` | 9120031442 | Thunder With Lion Roar Searing Blast Growl 3 | 4.1 | Roblox | AdultRoar |
| `ThunderLion6` | 9120029810 | Thunder With Lion Roar Searing Blast 6 | 6.4 | ProSoundEffects | AdultRoar |

# Đưa âm thanh lên Roblox

**Cả 26 file đã tải xong 25/12/2026**, mã nằm trong `src/client/Audio/AudioIds.luau`. File gốc: `07-am-thanh/nang-cap`. Đường dẫn khác trong file này tính từ `04-code/`.
Chỉ đọc phần "Tải" khi thêm hoặc đổi file. Khóa nào để trống thì game dùng tiếng có sẵn của Roblox, không báo lỗi.

Nghe thử một trận đánh đã trộn đủ nhạc và tiếng: `07-am-thanh/nang-cap/nghe-thu-mang-tinh.ogg`, `nghe-thu-moc-tinh.ogg`. Nghe từng tiếng: chạy `nghe_thu.py`, ra `art/audio/out/nghe-thu-*.mp3` (mục lục mốc thời gian đuôi `.txt`). Danh sách kèm tên hiển thị và mô tả tiếng Anh: ba file `07-am-thanh/nang-cap/DANH-SACH-TAI*.json`.

Lưu ý: người làm bản nhạc chỉ kiểm bằng số đo (độ to, đỉnh, phổ, chỗ nối), **chưa ai nghe bằng tai**. Cần Dương nghe nhất: sáo và nhị có tự nhiên không, tiếng gầm đủ oai chưa, cân bằng giữa nhạc và tiếng động.

## Các file và mã đã tải

| Khóa trong AudioIds | File | Dài (giây) | Là gì | Mã |
| --- | --- | --- | --- | --- |
| `SfxPack` | `goi-tieng-dong.ogg` | 198.0 | SFX Pack | 81026044317277 |
| `LoopPack` | `goi-vong-lap.ogg` | 60.7 | Loop Pack | 98135012337264 |
| `MusicBayNen` | `nhac-bay-nen.ogg` | 115.6 | Bay Theme - Bed | 138327910618164 |
| `MusicBayGiaiDieu` | `nhac-bay-giai-dieu.ogg` | 115.6 | Bay Theme - Melody | 109855534886167 |
| `MusicBayTrong` | `nhac-bay-trong.ogg` | 115.6 | Bay Theme - Drums | 91047526503020 |
| `MusicFlightNen` | `nhac-cuoi-may-nen.ogg` | 115.6 | Flight Theme - Bed | 90363914717390 |
| `MusicFlightGiaiDieu` | `nhac-cuoi-may-giai-dieu.ogg` | 115.6 | Flight Theme - Melody | 119046880875146 |
| `MusicFlightTrong` | `nhac-cuoi-may-trong.ogg` | 115.6 | Flight Theme - Drums | 102872204641672 |
| `MusicPlazaNen` | `nhac-quang-truong-nen.ogg` | 105.6 | Plaza Theme - Bed | 134475039856483 |
| `MusicPlazaGiaiDieu` | `nhac-quang-truong-giai-dieu.ogg` | 105.6 | Plaza Theme - Melody | 131829404888274 |
| `MusicPlazaTrong` | `nhac-quang-truong-trong.ogg` | 105.6 | Plaza Theme - Drums | 93105367753029 |
| `MusicCave` | `nhac-dong-ngoc.ogg` | 120.0 | Cave Theme | 100106159153406 |
| `MusicHatch` | `nhac-trung-no.ogg` | 10.0 | Hatch Build-up | 137689840425878 |
| `MusicNight` | `nhac-dem-em.ogg` | 96.0 | Calm Night Theme | 98331845010315 |
| `FightPack` | `goi-chien-dau.ogg` | 199.0 | Combat SFX Pack: 161 tiếng chiến đấu | 71454096902715 |
| `Fast1Pack` | `goi-nhanh-1.ogg` | 9.7 | Combat Quick SFX 1: tiếng cần kêu ngay | 79442225424739 |
| `Fast2Pack` | `goi-nhanh-2.ogg` | 9.9 | Combat Quick SFX 2: tiếng cần kêu ngay | 108722421104140 |
| `Fast3Pack` | `goi-nhanh-3.ogg` | 9.6 | Combat Quick SFX 3: tiếng cần kêu ngay | 140702000496509 |
| `Fast4Pack` | `goi-nhanh-4.ogg` | 9.8 | Combat Quick SFX 4: tiếng cần kêu ngay | 120350410871861 |
| `Fast5Pack` | `goi-nhanh-5.ogg` | 4.2 | Combat Quick SFX 5: tiếng cần kêu ngay | 114786002858837 |
| `Fast6Pack` | `goi-nhanh-6.ogg` | 8.7 | Combat Quick SFX 6: tiếng cần kêu ngay | 136783639952632 |
| `MusicBambooNen` | `nhac-rung-tre-nen.ogg` | 60.0 | Bamboo Forest - Bed | 98589708282516 |
| `MusicBambooGiaiDieu` | `nhac-rung-tre-giai-dieu.ogg` | 60.0 | Bamboo Forest - Melody | 118240530514708 |
| `MusicBambooTrong` | `nhac-rung-tre-trong.ogg` | 60.0 | Bamboo Forest - Combat Drums | 75359874373986 |
| `MusicBoss1` | `nhac-moc-tinh-1.ogg` | 68.6 | Mộc Tinh, giai đoạn 1 | 133140244381247 |
| `MusicBoss2` | `nhac-moc-tinh-2.ogg` | 61.0 | Mộc Tinh, giai đoạn 2 | 94013083195677 |

## Tải file mới hoặc file thay

Cách A, trong Studio (nhiều file một lúc): mở **Asset Manager**, bấm **Import**, chọn các file, xác nhận. Bấm chuột phải từng file, chọn Copy ID.
Cách B, trên web: Creator Dashboard > Development Items > Audio > **Upload Asset**, làm từng file.
File phải qua kiểm duyệt rồi mới kêu, nên có thể im lặng một lúc sau khi tải.

### Dán mã
1. Mở `src/client/Audio/AudioIds.luau` (trong Studio: `StarterPlayer > StarterPlayerScripts > DBB > Audio > AudioIds`).
2. Dán mỗi mã vào giữa hai dấu ngoặc kép, ví dụ `SfxPack = "1234567890",`. Dán mỗi con số cũng được.
3. Gửi lại các mã cho Claude để ghi vào mã nguồn. Không ghi thì lần đóng gói sau sẽ mất.
4. Mỗi gói đi thành cặp với một bảng vị trí từng tiếng: `SfxPack`, `LoopPack` với `AudioPack.luau`; `FightPack` với `AudioPackFight.luau`; `Fast1Pack`-`Fast6Pack` với `AudioPackFast.luau`. Đổi file gói thì phải đổi cả bảng.

Claude tải được bằng Open Cloud khi đang mở một game đã đăng, phải hỏi Dương trước. Mở Studio ngầm: `python tools-py/chupnen.py mo` (không kèm file).

## Tiếng chiến đấu và gói nhanh

- `FightPack` chứa đủ 161 tiếng: trúng đòn 4 hệ, 8 chiêu, lướt, quái, Mộc Tinh, Hợp Hơi, người chơi. Danh mục: `src/client/Audio/SoundBook.luau`.
- 75 tiếng trong đó phải kêu đúng lúc bấm hoặc trúng nên có thêm bản ở sáu gói nhanh dưới 10 giây. Roblox đọc dần file dài: gói 199 giây trễ khoảng 120 ms, file 10 giây khoảng 25 ms.
- Thứ tự tìm tiếng: mã riêng, gói thường, gói nhanh, gói chiến đấu, tiếng có sẵn.
- Tiếng mới cần tức thì: thêm vào `chien_dau.py`, rồi vào danh sách của `dong_goi_nhanh.py`.

## Nhạc phối lớp thật
Plaza, Bay, Flight và Rừng tre (Bamboo) mỗi bài có 3 file **cùng độ dài từng mẫu**, game phát cùng lúc và chỉnh to nhỏ từng lớp:
- `Nen`: dây nền và đàn trầm. `GiaiDieu`: sáo, đàn tranh, đàn bầu, đàn nhị, tù và. `Trong`: bộ gõ.
- Đi bộ: nền và giai điệu nhẹ (Plaza thêm chút trống). Đứng yên quá 4 giây: giai điệu rút còn nửa, hết trống.
- Cưỡi hoặc bay chậm: thêm trống. Bay nhanh: sang bài Flight đủ ba lớp. Phun hơi, Hợp Hơi: trống và nền bùng 2,5 đến 3 giây.
- Đổi lớp chỉ bắt đầu ở phách kế tiếp rồi trượt trong 2-3 phách. Lệch quá 30 ms giữa các lớp thì tự kéo về.
- Bay và Flight cùng nhịp 108, cùng 52 ô nhịp, cùng hòa thanh nên chuyển qua lại không lệch.
- Rừng tre nhịp 96: lớp `Trong` là bộ gõ chiến đấu, chỉ vào khi đang đánh, ngừng đánh thì ra êm.
- Mộc Tinh hai file, giai đoạn 1 nhịp 112, giai đoạn 2 nhịp 126; đổi khi boss đổi giai đoạn. Thiếu file thì lùi về nhạc Rừng tre.
- Cave và Night chỉ một file. Hatch là nền 10 giây cho cảnh trứng nở, phát một lần, tự tàn khi lộ diện.
- Chủ đề của game (động cơ Rê-Mi-Sol rồi câu hỏi-đáp) có mặt ở mọi bài: sáo nêu ở Bay, t'rưng nêu ở Plaza, đàn bầu vọng ở Cave, ru chậm ở Night.

## Cue cho đội Cưỡi và đội Trứng
Gọi `AudioBridge.cue(tên, CFrame)` đúng khung hình:
- Cưỡi: `MountRunStep`, `MountLeap`, `MountFlip`, `MountLand`, `DismountLand` (tên cũ `YouthHop`, `YouthSit`, `AdultLeap`, `AdultLand`, `AdultRoar`, `Dismount` vẫn dùng được).
- Trứng: `EggShake`, `EggCrack1`, `EggCrack2`, `EggCrack3`, `EggHold` (tiếng giữ, thả bằng `EggBurst` hoặc `HatchReveal_*` hoặc tự tắt sau 8 giây), `EggBurst`, `BabyPeek`, `BabyShake`, `HatchReveal_Common|Rare|Epic|Legendary|Mythic`.
- Đã nhận cue nhóm nào thì game thôi tự đoán giờ nhóm đó (không kêu đôi). Chưa từng nhận cue `Egg*` thì vẫn dùng cách cũ theo Remote `Hatched`.
- `EggShake` hoặc `EggHold` đầu tiên mở nhạc Hatch (10 giây); `HatchReveal_*` tắt nhạc Hatch và hạ nhạc nền.

## Dựng lại và kiểm tra trước khi tải
Cần Python 3.12 với `numpy scipy numba matplotlib soundfile` (không cần ffmpeg: soundfile tự mã hóa OGG Vorbis). Trong `art/audio`:
1. `./_chay_nhac.sh` dựng 12 file nhạc (mỗi lần hai bài để khỏi hết RAM, khoảng 10 phút). Từng bài chạy riêng: `python nhac_bay.py bay|bay_xa`, `nhac_quang_truong.py`, `nhac_dong_ngoc.py`, `nhac_nen_khac.py hatch|night`.
2. `python ra_tieng.py` dựng 120 tiếng ra `out/tmp/*.wav` (chạy song song, khoảng 3 phút). Chỉ dựng lại một tiếng: `python ra_tieng.py AdultRoar1`.
3. `python dong_goi.py` gộp thành 2 gói, ghi `AudioPack.luau`, `AudioIds.luau`, `DANH-SACH-TAI.json`.
4. `python kiem_tra.py` đo từng file bằng số, in ĐẠT hoặc LỖI, ghi `out/bao-cao-kiem-tra.txt` (thoát mã 1 nếu có lỗi).
5. Tiếng và nhạc Mốc 6-7: `python chien_dau.py`, `python nhac_chien.py tre|boss1|boss2`, `python dong_goi_chien.py`, `python dong_goi_nhanh.py`, đo bằng `python kiem_tra_chien.py`, nghe thử cả trận bằng `python tron_thu.py`.
6. `python nghe_thu.py` làm hai file nghe thử.
Trong game: `tools/lune.exe run tests/audio.luau`.

## Giới hạn của Roblox
Theo [tài liệu Audio assets](https://create.roblox.com/docs/audio/assets):
- Miễn phí 100 file mỗi 30 ngày, tài khoản đã xác minh danh tính thì 2.000 file.
- Mỗi file dưới 20 MB và 7 phút; nhận mp3, ogg, wav, flac; tối đa 48 kHz.
File lớn nhất ở đây khoảng 3,2 MB, dài nhất 198 giây, 44,1 kHz.

## Muốn thay riêng một tiếng
Tải file lẻ rồi thêm một dòng vào `AudioIds`, ví dụ `AdultRoar1 = "1234567890",`. Mã riêng luôn được ưu tiên hơn gói. Tên là tên trong bảng dưới. Muốn có file lẻ: dùng bản gốc không nén ở `art/audio/out/tmp/<tên>.wav` (Roblox nhận cả wav).

## Danh mục tiếng động (gói Sfx và Loop)
Số trong ngoặc là số biến thể (Tên1, Tên2...). Game chọn ngẫu nhiên, không lặp lại bản vừa kêu, cao độ lệch nhẹ mỗi lần.

| Tên | Dùng khi | Dài (giây) | Gói |
| --- | --- | --- | --- |
| `AdultBreathe` | rồng lớn thở nặng lúc chờ (3) | 2.2 | Sfx |
| `AdultGrowl` | rồng lớn gừ trước khi thổi (3) | 2.1 | Sfx |
| `AdultLand` | rồng lớn tiếp đất (2) | 3.0 | Sfx |
| `AdultRoar` | rồng Trưởng thành gầm (4 kiểu) | 3.6 | Sfx |
| `BabyChirp` | rồng bé kêu (4) | 0.7 | Sfx |
| `BabyPeek` | rồng bé ló đầu khỏi vỏ (2) | 0.8 | Sfx |
| `BabyShake` | rồng bé lắc mình (2) | 1.0 | Sfx |
| `BirdCall` | chim hót (4) | 2.6 | Sfx |
| `BreathEndFire` | Lửa: dứt hơi (2) | 0.9 | Sfx |
| `BreathEndIce` | Băng: dứt hơi (2) | 1.3 | Sfx |
| `BreathEndStorm` | Sét: dứt hơi (2) | 0.6 | Sfx |
| `BreathEndWind` | Gió: dứt hơi (2) | 0.7 | Sfx |
| `BreathLoopFire` | Lửa: đang thổi (lặp) | 3.0 | Loop |
| `BreathLoopIce` | Băng: đang thổi (lặp) | 3.0 | Loop |
| `BreathLoopStorm` | Sét: đang thổi (lặp) | 3.0 | Loop |
| `BreathLoopWind` | Gió: đang thổi (lặp) | 3.0 | Loop |
| `BreathStartFire` | Lửa: bắt đầu thổi (2) | 0.6 | Sfx |
| `BreathStartIce` | Băng: bắt đầu (2) | 1.1 | Sfx |
| `BreathStartStorm` | Sét: bắt đầu (2) | 0.5 | Sfx |
| `BreathStartWind` | Gió: bắt đầu (2) | 0.6 | Sfx |
| `CaveAir` | hơi hang (lặp) | 8.0 | Loop |
| `CaveDrip` | giọt nước hang (4) | 2.8 | Sfx |
| `CrystalBreak` | ngọc vỡ (3) | 2.1 | Sfx |
| `CrystalCrack` | ngọc nứt (3) | 0.8 | Sfx |
| `CrystalHit` | ngọc trúng hơi (4) | 0.7 | Sfx |
| `DismountLand` | nhảy xuống khỏi rồng (2) | 0.8 | Sfx |
| `EggBurst` | vỏ bung | 2.2 | Sfx |
| `EggCrack1` | nứt lần 1 | 0.7 | Sfx |
| `EggCrack2` | nứt lần 2 | 0.9 | Sfx |
| `EggCrack3` | nứt lần 3 | 1.0 | Sfx |
| `EggHold` | trứng rung chờ nở (lặp) | 3.0 | Loop |
| `EggShake` | trứng lắc (3) | 0.9 | Sfx |
| `FlightWindHi` | gió bay mạnh (lặp) | 6.0 | Loop |
| `FlightWindLo` | gió bay nhẹ (lặp) | 6.0 | Loop |
| `FootBaby` | bước chân rồng bé (3) | 0.3 | Sfx |
| `FootHeavy` | bước chân Trưởng thành (4) | 0.6 | Sfx |
| `FootYouth` | bước chân Thiếu niên (3) | 0.6 | Sfx |
| `Gold` | nhặt vàng (3) | 0.7 | Sfx |
| `HatchReveal_Common` | lộ diện Thường | 1.7 | Sfx |
| `HatchReveal_Epic` | lộ diện Sử thi | 3.0 | Sfx |
| `HatchReveal_Legendary` | lộ diện Huyền thoại | 4.2 | Sfx |
| `HatchReveal_Mythic` | lộ diện Thần thoại | 5.6 | Sfx |
| `HatchReveal_Rare` | lộ diện Hiếm | 2.3 | Sfx |
| `Heart` | Tim Rồng | 1.8 | Sfx |
| `LanternBell` | chuông đèn lồng (2) | 2.7 | Sfx |
| `MountFlip` | lộn vòng (2) | 1.6 | Sfx |
| `MountLand` | rồng đáp xuống (3) | 2.1 | Sfx |
| `MountLeap` | nhảy lên rồng (2) | 1.0 | Sfx |
| `MountRunStep` | bước chạy khi cưỡi (4) | 0.7 | Sfx |
| `SeaLoop` | sóng biển (lặp) | 16.0 | Loop |
| `StingAscend` | lên Trưởng thành, nổ ở giây 3,1 | 8.2 | Sfx |
| `StingFusion` | Hợp Hơi | 3.2 | Sfx |
| `StingLevelUp` | lên cấp | 2.0 | Sfx |
| `TornadoBurst` | lốc bùng nổ | 2.8 | Sfx |
| `TornadoLoop` | lốc xoáy (lặp) | 4.0 | Loop |
| `UiBuy` | ấp trứng, mua | 1.3 | Sfx |
| `UiClick` | chạm nút, gỗ và tre (3) | 0.1 | Sfx |
| `UiClose` | đóng bảng | 0.6 | Sfx |
| `UiError` | không được | 0.6 | Sfx |
| `UiOpen` | mở bảng (2) | 0.8 | Sfx |
| `YouthCall` | Thiếu niên gọi (3) | 1.3 | Sfx |
