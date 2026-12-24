# Đưa âm thanh lên Roblox

**Cần tải 14 file** (trong giới hạn 20 file). Có sẵn khóa trống trong `src/client/Audio/AudioIds.luau`. Chưa tải thì game vẫn chạy, chỉ dùng tiếng có sẵn của Roblox và một giai điệu ping rất thưa.

Nghe thử trước: `art/audio/out/nghe-thu-nhac.mp3` và `nghe-thu-tieng-dong.mp3` (mục lục mốc thời gian nằm cạnh, đuôi `.txt`). Danh sách để tải kèm tên hiển thị và mô tả tiếng Anh: `art/audio/out/DANH-SACH-TAI.json`.

Lưu ý: người làm bản nhạc chỉ kiểm bằng số đo (độ to, đỉnh, phổ, chỗ nối), **chưa ai nghe bằng tai**. Cần Dương nghe nhất: sáo và nhị có tự nhiên không, tiếng gầm đủ oai chưa, cân bằng giữa nhạc và tiếng động.

## Bước 1. Tải 14 file
Thư mục chứa file: `art/audio/out/` (chép sang `07-am-thanh` trên máy).

| Khóa trong AudioIds | File | Dài (giây) | Là gì |
| --- | --- | --- | --- |
| `SfxPack` | `goi-tieng-dong.ogg` | 198.0 | SFX Pack |
| `LoopPack` | `goi-vong-lap.ogg` | 60.7 | Loop Pack |
| `MusicBayNen` | `nhac-bay-nen.ogg` | 115.6 | Bay Theme - Bed |
| `MusicBayGiaiDieu` | `nhac-bay-giai-dieu.ogg` | 115.6 | Bay Theme - Melody |
| `MusicBayTrong` | `nhac-bay-trong.ogg` | 115.6 | Bay Theme - Drums |
| `MusicFlightNen` | `nhac-cuoi-may-nen.ogg` | 115.6 | Flight Theme - Bed |
| `MusicFlightGiaiDieu` | `nhac-cuoi-may-giai-dieu.ogg` | 115.6 | Flight Theme - Melody |
| `MusicFlightTrong` | `nhac-cuoi-may-trong.ogg` | 115.6 | Flight Theme - Drums |
| `MusicPlazaNen` | `nhac-quang-truong-nen.ogg` | 105.6 | Plaza Theme - Bed |
| `MusicPlazaGiaiDieu` | `nhac-quang-truong-giai-dieu.ogg` | 105.6 | Plaza Theme - Melody |
| `MusicPlazaTrong` | `nhac-quang-truong-trong.ogg` | 105.6 | Plaza Theme - Drums |
| `MusicCave` | `nhac-dong-ngoc.ogg` | 120.0 | Cave Theme |
| `MusicHatch` | `nhac-trung-no.ogg` | 10.0 | Hatch Build-up |
| `MusicNight` | `nhac-dem-em.ogg` | 96.0 | Calm Night Theme |

Cách A, trong Studio (nhiều file một lúc): mở **Asset Manager**, bấm **Import**, chọn các file, xác nhận. Bấm chuột phải từng file, chọn Copy ID.
Cách B, trên web: Creator Dashboard > Development Items > Audio > **Upload Asset**, làm từng file.
File phải qua kiểm duyệt rồi mới kêu, nên có thể im lặng một lúc sau khi tải.

## Bước 2. Dán mã
1. Mở `src/client/Audio/AudioIds.luau` (trong Studio: `StarterPlayer > StarterPlayerScripts > DBB > Audio > AudioIds`).
2. Dán mỗi mã vào giữa hai dấu ngoặc kép, ví dụ `SfxPack = "1234567890",`. Dán mỗi con số cũng được.
3. Gửi lại các mã cho Claude để ghi vào mã nguồn. Không ghi thì lần đóng gói sau sẽ mất.
4. `SfxPack`, `LoopPack` đi thành cặp với `AudioPack.luau` (vị trí từng tiếng trong gói). Đổi file gói thì phải đổi cả file kia.

## Nhạc phối lớp thật
Plaza, Bay và Flight mỗi bài có 3 file **cùng độ dài từng mẫu**, game phát cùng lúc và chỉnh to nhỏ từng lớp:
- `Nen`: dây nền và đàn trầm. `GiaiDieu`: sáo, đàn tranh, đàn bầu, đàn nhị, tù và. `Trong`: bộ gõ.
- Đi bộ: nền và giai điệu nhẹ (Plaza thêm chút trống). Đứng yên quá 4 giây: giai điệu rút còn nửa, hết trống.
- Cưỡi hoặc bay chậm: thêm trống. Bay nhanh: sang bài Flight đủ ba lớp. Phun hơi, Hợp Hơi: trống và nền bùng 2,5 đến 3 giây.
- Đổi lớp chỉ bắt đầu ở phách kế tiếp rồi trượt trong 2-3 phách. Lệch quá 30 ms giữa các lớp thì tự kéo về.
- Bay và Flight cùng nhịp 108, cùng 52 ô nhịp, cùng hòa thanh nên chuyển qua lại không lệch.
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
5. `python nghe_thu.py` làm hai file nghe thử; `python anh_pho.py <thư mục>` vẽ ảnh phổ trước và sau.
Trong game: `tools/lune.exe run tests/audio.luau`.

## Giới hạn của Roblox
Theo [tài liệu Audio assets](https://create.roblox.com/docs/audio/assets):
- Miễn phí 100 file mỗi 30 ngày, tài khoản đã xác minh danh tính thì 2.000 file.
- Mỗi file dưới 20 MB và 7 phút; nhận mp3, ogg, wav, flac; tối đa 48 kHz.
File lớn nhất ở đây khoảng 3,2 MB, dài nhất 198 giây, 44,1 kHz.

## Muốn thay riêng một tiếng
Tải file lẻ rồi thêm một dòng vào `AudioIds`, ví dụ `AdultRoar1 = "1234567890",`. Mã riêng luôn được ưu tiên hơn gói. Tên là tên trong bảng dưới. Muốn có file lẻ: dùng bản gốc không nén ở `art/audio/out/tmp/<tên>.wav` (Roblox nhận cả wav).

## Danh mục tiếng động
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
