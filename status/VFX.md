# Đội VFX — mốc 3 + 4

## Đã có (`src/client/Vfx`)
| Module | Dùng cho | Ghi chú khi gọi |
| --- | --- | --- |
| `Aura` | Hào quang quanh rồng Trưởng thành | `Update` mỗi khung **sau** `dragon:Update`. `distance` = camera tới rồng. `Pulse()` lúc gầm, lên cấp. `Destroy()` trước khi hủy rồng |
| `FlightTrail` | Vệt bay khi cưỡi | Cùng giao diện `Aura`. Đứng hoặc chạy thì tự ẩn. Nên dùng cho Thiếu niên; Trưởng thành đã có dải của hào quang |
| `Ascend` | Tiến hóa cấp 25, dài 5,4 giây | `reveal = 3.1`: đúng lúc đó đổi thân. Nhấc rồng theo `Ascend.lift(t)`. Gọi `Ascend.preload(element)` sớm |
| `MountFx` | Lên, xuống rồng | Hop, Leap, Land, Dismount tự tìm mặt đất dưới `cf`. `AdultRoar`: `cf` = miệng rồng. Có `preload(element, adult)` |
| `HatchFx` | Trứng nở | `cf` = đáy trứng, trứng cao khoảng 4 stud. Mở vỏ ở giây `HatchFx.BURST_AT` = 0,6 sau `burst`. Có `preload(element)` |

Mỗi hệ một dấu riêng:
- **Lửa:** vầng mặt trời Đông Sơn, ba dải lửa quấn thân, dấu chân cháy.
- **Gió:** vầng cuộn mây, lụa bay, vòng mây xuyên thân, lá tre.
- **Băng:** vầng lục giác, phiến tinh thể, sương lăn dưới bụng, hoa sương.
- **Sét:** vành bảy trống Thần Sét quanh vai, hồ quang giữa các trống, tia bò trên thân.
- Huyền thoại thêm vành chim Lạc vàng. Thần thoại thêm dải cầu vồng.

## Chi phí
- Hào quang nhiều nhất 14 mảnh ở mức Cao, 8 ở mức Vừa, 4 ở mức Nhẹ. Hạt tối đa 84, 40, 0.
- Quá khoảng 120 stud chỉ còn vầng, quá 250 stud thì ẩn.
- Phần toán khoảng 0,02 tới 0,04 ms mỗi rồng (đo bằng lune). Chưa tính thời gian Roblox ghi xương.

## Thử
- `tools/lune run tests/vfx3.luau`: chạy module thật trong Roblox giả, gồm cả AdultAnimator thật.
- Dựng mesh: `python3 art/vfx/build_vfx.py`. Dựng ảnh: `python3 art/vfx/aura_preview.py review|hatch|mount|ascend|clip|clip-ascend`.
- Ảnh duyệt trong `renders/`: `hao-quang-{lua,gio,bang,set}.png`, `hieu-ung-trung.png`, `hieu-ung-len-rong.png`, `hao-quang-chuyen-dong.mp4`, `tien-hoa.mp4`. Đây là hình dựng từ code thật, **không phải ảnh Roblox**; hạt nhỏ chỉ mô phỏng. Trong `tien-hoa.mp4`, rồng trước lúc lộ thân là rồng Trưởng thành thu nhỏ, đóng thế cho Thiếu niên.

## Chưa chắc, cần xem trong Studio
1. Chưa chạy trong Roblox: màu Neon của mesh mới, mesh trắng nhuộm màu, độ mờ của vầng khi cưỡi.
2. Dải dài 34 stud có bị Roblox cắt ở mép màn hình không (thân uốn khác tư thế nghỉ).
3. Tốc độ khung hình khi 16 rồng Trưởng thành đứng gần nhau trên điện thoại.
4. Dấu chân dựa vào vận tốc bàn chân từ `GetAnchor("Paw..")`. Nếu in dày hoặc thưa quá thì chỉnh `track` trong `AuraChoreo`.
5. `Ascend` trên đất dốc: mặt trống nằm ngang nên có thể lún.
6. Chưa có âm thanh trong các module này.

## REQUESTS
- RIDE: người chơi khác nên đưa quality thấp hơn một mức vào `Aura.attach` (`mine = false`), mức Nhẹ khi có trên 5 rồng Trưởng thành.
- CODE: gọi `HatchFx.preload(element)` khi mở bảng ấp trứng.
- LEAD: khi chép sang máy Dương, chép cả các file `MeshData/Vfx*.luau` mới.

DONE
