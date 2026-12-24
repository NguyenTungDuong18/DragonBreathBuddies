# WORLD — thế giới mốc 4

**Đã xong hết phần được giao, chưa có ai xem trong Studio.** `tests/world.luau` 26/26 đạt, `tests/sim.luau` 103/103 đạt, `check.sh` sạch ở file của đội.

## Có gì
- **Quảng trường Trống Đồng:** mặt trống có vành chim Lạc, hươu và người múa, thuyền chèo lông chim; Tam quan hai tầng mái với lưỡng long chầu nguyệt và thềm rồng thời Lý; Chùa Một Cột bày 4 trứng; nhà bia rùa đội Sổ Tay; cây đa, hồ sen, lư lửa, dây đèn lồng, biển chỉ đường; mặt đồng hồ Rồng Mẹ.
- **16 tổ rồng:** hai cánh cung Đông và Tây, nối bằng cầu son và lối ván. Hai tổ gần nhau nhất cách tâm trên 45 stud, sân mỗi tổ rộng 36.
- **Vịnh Rồng Hạ:** 12 núi đá, 2 vòm bay qua, 3 bãi cát, làng chài 6 nhà, 7 thuyền buồm, 8 thuyền nan, ruộng bậc thang có chòi và trâu, thác, Rồng Mẹ cuộn ngủ và thở.
- **Động Ngọc (800):** cửa miệng rồng, đại sảnh dài 200 cao 90, 3 giếng trời, sông ngầm có hoa đăng, nhánh hồ ngọc, cửa sau phía Đông, 12 cụm ngọc. Bán kính trống nhỏ nhất trên đường bay 22 stud, nhánh hồ ngọc 21.
- **Đường đua:** 15 vòng, mô phỏng bay hết 34 giây.

## File
| File | Việc |
| --- | --- |
| `src/shared/WorldLayout.luau` | mọi tọa độ, thuần số |
| `src/server/World/*` | khối, va chạm, Terrain; `NestKit.setOwner` |
| `src/client/World/SceneList.luau` | mesh nào đặt ở đâu |
| `src/client/World/{Scenery,Ambience,NestDress,CaveLight}.luau` | dựng và ẩn theo khoảng cách, cử động, cờ và trứng, ánh sáng động |
| `art/world/build_world.py` | dựng 51 mesh -> `MeshData/World*` (2,4 MB) |
| `art/world/tools/bake.luau` | rải cây, dây leo, thạch nhũ -> `WorldScatter` |

**Đổi hình núi, động, đường bay thì chạy lại `tools/lune run art/world/tools/bake.luau`**, nếu không cây sẽ lơ lửng.

## Số đo (chạy ngoài Roblox)
Khoảng 1.900 khối tĩnh tính cả ngọc (ngân sách 3.500). Terrain 32 lần ghi, mỗi khung hình tính tối đa 6 ms. Đứng ở sân có khoảng 196 nghìn tam giác cảnh, chưa kể rồng.

## Cách thử
- `tools/lune run tests/world.luau`
- Studio: đứng ở chỗ xuất hiện nhìn về Bắc; đi bộ qua cầu son ra tổ; phím G lên cấp rồi bay theo vòng sáng; mở Động Ngọc, bay vào miệng rồng, ra cửa sau.
- Ảnh duyệt: `renders/the-gioi-{quang-truong,to-rong,vinh,dong-ngoc,ban-do}.png`. Dựng bằng Blender từ đúng dữ liệu code tạo ra, **không phải ảnh chụp trong Roblox**. Lệnh: `dump.luau` -> `render_world.py` -> `compose.py`.

## Chưa chắc, còn thiếu
- Chưa đo trên Studio hay điện thoại: tốc độ khung hình, thời gian dựng mesh lúc vào game, độ sáng Neon, độ sáng trong động, chất đá Terrain thật.
- Mái, cây, phù điêu do client dựng nên hiện dần sau khi vào game.
- Cây, thạch nhũ, dây leo, tháp, hàm rồng ở cửa động không va chạm: bay xuyên qua được.
- Từ chỗ xuất hiện chỉ thấy miệng hang qua ô cửa Tam quan và cặp sừng trên nóc; mái che mặt rồng, bay lên hoặc qua cổng mới thấy trọn.
- Đồng hồ Rồng Mẹ đang ghi "đang say ngủ" vì sự kiện chưa có. Mốc 6: đặt attribute `Enabled = true` và `NextEventAt` (giây Unix) trên `DBBYard.DongHoRongMe`.
- Vòng Đấu Hơi Thở mới để chỗ: attribute `DuelRadius` trên `DBBYard`.

## REQUESTS
- LEAD: xem trong Studio trước hết là độ sáng Neon (đèn lồng, lửa, tinh thể) và ánh sáng trong động. Chỉnh ở `NEON` trong `Scenery.luau` và bảng `CAVE` trong `CaveLight.luau`.
- LEAD: đưa `renders/the-gioi-ban-do.png` vào docs làm bản đồ chỉ đường.
- CODE: `WorldLayout.Places` có sẵn 13 nơi có tên Việt và Anh, dùng được cho dịch chuyển. `eggStand` và `handbook` là chỗ người chơi đứng, nhìn vào công trình.

DONE
