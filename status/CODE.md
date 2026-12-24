# CODE

**Đã xong**
- Server: 20 loài, bộ sưu tập rồng, ấp trứng có bảo hiểm 40 quả, đổi rồng chính, đặt tên, khóa, thả rồng trùng, 16 tổ, giá và máu theo vùng.
- Lưu hồ sơ: `ProfileRepository` + `ProfileService` (khóa phiên, thử lại, phiên bản dữ liệu, tự lưu 180 giây, lưu khi rời và khi server tắt). Chưa đăng game thì chơi bằng hồ sơ tạm và có dòng báo.
- Client: chọn trứng đầu tiên, cảnh nở (`HatchScene`), bảng Trứng, Rồng của tôi, Sổ Tay Rồng, Cài đặt (nhạc, âm thanh), năm nút góc phải trên.
- Chọn mục tiêu khi cưỡi: ưu tiên phía trước, nửa góc 75 độ (`TargetRules`).

**Kiểm tra**
- `tools/lune run tests/run.luau`: luật thuần và lưu hồ sơ với kho DataStore giả.
- `tools/lune run tests/sim.luau none|fakes|real`: cả server lẫn client trong Roblox giả. Mỗi chế độ mất vài phút.
- `tools/lune run tests/economy.luau`: bảng cân bằng.

**Phím thử trong Studio:** T Lốc Lửa, Y Bé Khói, G lớn thêm một bậc (10 rồi 25), H +5000 vàng, J trứng Huyền thoại, K trứng Thần thoại.

**Còn thiếu, chưa thử**
- Chưa chạy trong Roblox Studio. DataStore thật chỉ thử được khi game đã đăng riêng tư.
- Rồng 3D trong bảng dùng ViewportFrame: chưa biết mesh dựng lúc chạy có hiện không. Không hiện thì đặt `Config.Client.ViewportDragons = false` để dùng hình vẽ.
- Danh sách người chơi mặc định của Roblox bị tắt vì nằm đúng chỗ các nút góc phải trên.
- Rồng của người khác chỉ có tên trong attribute `DragonName`, chưa hiện bảng tên trên đầu.

## Cho đội WORLD
- `Main.server` đọc kết quả `WorldBuilder.build` qua `WorldResult`: nhận cả dạng cũ (danh sách Vector3) lẫn dạng mới `{ crystals, nests, eggStand, handbook }`.
- `Config.Zones`, `Config.World.Radius`, `Ceiling` tự lấy từ `WorldLayout`.
- Có `eggStand`, `handbook` thì lại gần sẽ hiện lời nhắc mở bảng (phím R, vì E là thổi).
- Làm đẹp ngọc vùng 2 trong `CrystalBuilder` thì đặt attribute `Styled = true` để client không tô đè. `build` nhận thêm tham số thứ tư `zone`.

## REQUESTS
- WORLD: `WorldBuilder.RINGS` còn là đường cũ nên đâm vào đảo mới của `WorldLayout` (kẹt ở vòng 9). Đổi sang `WorldLayout.Rings` là qua: đã thử, một lượt 34 giây.

DONE (Lead chốt 24/12, 15:45)
