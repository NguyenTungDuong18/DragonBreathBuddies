# Đưa âm thanh lên Roblox

**Chỉ cần tải 5 file, dán 5 mã.** Gói `goi-tieng-dong.ogg` gộp sẵn 53 tiếng động và khúc hiệu, nên không phải tải từng tiếng. Chưa tải thì game vẫn chạy, chỉ dùng tiếng có sẵn của Roblox.

Nghe thử trước: `art/audio/out/nghe-thu-nhac.mp3` và `nghe-thu-tieng-dong.mp3`.

## Bước 1. Tải 5 file

| Tên trong bảng mã | File (thư mục `07-am-thanh` trên máy) | Dài (giây) |
| --- | --- | --- |
| `Pack` | `goi-tieng-dong.ogg` | 137.9 |
| `MusicBay` | `nhac-vinh-rong-ha.ogg` | 80.0 |
| `MusicFlight` | `nhac-cuoi-may.ogg` | 80.0 |
| `MusicPlaza` | `nhac-quang-truong.ogg` | 76.8 |
| `MusicCave` | `nhac-dong-ngoc.ogg` | 80.0 |

Cách A, trong Studio (nhiều file một lúc):
1. Mở game, mở cửa sổ **Asset Manager**, bấm **Import**.
2. Chọn cả 5 file, xác nhận. File nào xong có dấu tích xanh.
3. Bấm chuột phải vào từng file, chọn sao chép mã (Copy ID).

Cách B, trên web: Creator Dashboard > Development Items > Audio > **Upload Asset**, làm từng file.

File phải qua kiểm duyệt rồi mới kêu, nên có thể im lặng một lúc sau khi tải.

## Bước 2. Dán mã
1. Trong Explorer: `StarterPlayer > StarterPlayerScripts > DBB > Audio > AudioIds`.
2. Dán mỗi mã vào giữa hai dấu ngoặc kép, ví dụ `Pack = "1234567890",`. Dán mỗi con số cũng được.
3. Gửi lại 5 mã cho Claude để ghi vào mã nguồn (`src/client/Audio/AudioIds.luau`). Không ghi thì lần đóng gói sau sẽ mất.

## Bước 3. Thử
- Bấm F5: ở quảng trường có nhạc hội; bay nhanh ngoài vịnh thì trống dồn mạnh hơn.
- Vẫn im: xem Output. Có dòng báo thiếu quyền thì mở trang của âm thanh đó trên Creator Dashboard, mục Permissions, thêm game này vào.
- `Pack` và `AudioPack.luau` đi thành cặp. Đổi file gói thì phải đổi cả file kia.

## Giới hạn của Roblox
Theo [tài liệu Audio assets](https://create.roblox.com/docs/audio/assets) (bản lưu ngày 20/12/2026):
- Miễn phí 100 file mỗi 30 ngày, tài khoản đã xác minh danh tính thì 2.000 file.
- Mỗi file dưới 20 MB và 7 phút; nhận mp3, ogg, wav, flac; tối đa 48 kHz.

5 file ở đây nằm trong mọi giới hạn. File lớn nhất khoảng 1,4 MB.

## Muốn thay riêng một tiếng
Tải file lẻ (trong `07-am-thanh/tung-tieng`), rồi thêm một dòng vào `AudioIds`, ví dụ `AdultRoar1 = "1234567890",`. Mã riêng luôn được ưu tiên hơn gói. Tên file lẻ là tên trong bảng cộng `.ogg`.

| Tên | Dùng khi | Dài (giây) |
| --- | --- | --- |
| `AdultLand` | rồng lớn tiếp đất | 3.0 |
| `AdultRoar1` | Trưởng thành gầm | 3.7 |
| `AdultRoar2` | Trưởng thành gầm | 4.1 |
| `AdultRoar3` | Trưởng thành gầm | 3.4 |
| `BabyChirp1` | rồng bé kêu | 0.6 |
| `BabyChirp2` | rồng bé kêu | 0.8 |
| `BabyChirp3` | rồng bé kêu | 0.9 |
| `BreathEndFire` | Lửa: dứt hơi | 0.9 |
| `BreathEndIce` | Băng: dứt hơi | 1.3 |
| `BreathEndStorm` | Sét: dứt hơi | 0.6 |
| `BreathEndWind` | Gió: dứt hơi | 0.7 |
| `BreathLoopFire` | Lửa: đang thổi (lặp) | 3.0 |
| `BreathLoopIce` | Băng: đang thổi (lặp) | 3.0 |
| `BreathLoopStorm` | Sét: đang thổi (lặp) | 3.0 |
| `BreathLoopWind` | Gió: đang thổi (lặp) | 3.0 |
| `BreathStartFire` | Lửa: bắt đầu thổi | 0.6 |
| `BreathStartIce` | Băng: bắt đầu thổi | 1.1 |
| `BreathStartStorm` | Sét: bắt đầu thổi | 0.6 |
| `BreathStartWind` | Gió: bắt đầu thổi | 0.6 |
| `CaveDrip1` | giọt nước hang | 2.8 |
| `CaveDrip2` | giọt nước hang | 2.8 |
| `CrystalBreak` | ngọc vỡ | 2.1 |
| `CrystalCrack` | ngọc nứt | 0.8 |
| `CrystalHit` | ngọc trúng hơi | 0.7 |
| `EggBurst` | vỏ bung | 2.2 |
| `EggCrack1` | nứt lần 1 | 0.7 |
| `EggCrack2` | nứt lần 2 | 0.8 |
| `EggCrack3` | nứt lần 3 | 1.0 |
| `EggWobble` | trứng lắc | 0.5 |
| `FlightWind` | gió khi bay (lặp) | 6.0 |
| `FootHeavy` | bước chân nặng | 0.6 |
| `Gold` | nhặt vàng | 0.7 |
| `Heart` | Tim Rồng | 1.8 |
| `LanternBell` | chuông đèn lồng | 2.7 |
| `MountHop` | nhảy lên, xuống rồng | 0.6 |
| `SeaLoop` | sóng biển (lặp) | 16.0 |
| `StingAscend` | lên Trưởng thành, nổ ở giây 3,1 | 8.2 |
| `StingFusion` | Hợp Hơi | 3.2 |
| `StingHatchCommon` | nở Thường | 1.7 |
| `StingHatchEpic` | nở Sử thi | 3.0 |
| `StingHatchLegendary` | nở Huyền thoại | 4.2 |
| `StingHatchMythic` | nở Thần thoại | 5.6 |
| `StingHatchRare` | nở Hiếm | 2.3 |
| `StingLevelUp` | lên cấp | 2.0 |
| `TornadoBurst` | lốc bùng nổ | 2.8 |
| `TornadoLoop` | lốc xoáy (lặp) | 4.0 |
| `UiBuy` | ấp trứng, mua | 1.0 |
| `UiClick` | chạm nút | 0.1 |
| `UiClose` | đóng bảng | 0.5 |
| `UiError` | không được | 0.5 |
| `UiOpen` | mở bảng | 0.6 |
| `YouthCall1` | Thiếu niên gọi | 1.2 |
| `YouthCall2` | Thiếu niên gọi | 1.4 |
