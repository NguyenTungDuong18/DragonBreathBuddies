# RIDE
## Có gì
- **Thiếu niên (1,3 giây, tinh nghịch):** rồng chạy tới cúi mình, người bước hai bước, vỗ cổ, chống tay nhảy lên. Khi cưỡi thì ngồi nắm bờm, nhún theo nhịp chạy, rạp người khi bay nhanh, thỉnh thoảng giơ tay reo, chỉ tay khi phun hơi.
- **Trưởng thành (2,7 giây, hào hùng):** rồng hạ đầu làm cầu, người chạy qua mõm lên cổ, rồng hất cổ, người lộn nhào xoay nửa vòng, đáp một gối đấm xuống lưng, đứng dậy giữa tiếng gầm. Khi cưỡi thì **đứng** trên lưng cầm dải cương, hạ thấp một tay chống khi bay nhanh, đứng thẳng khoanh tay khi lơ lửng, chỉ tay về mục tiêu khi phun hơi.
- Màn ngắn khi đang đi, đang ở trên không, rồng ở xa, đất không phẳng, hoặc bật Giảm hiệu ứng. Nhấn nhảy hay di chuyển giữa màn thì bỏ qua trong 0,25 giây.
- Xuống rồng: Thiếu niên trượt sang bên; Trưởng thành lộn ra trước rồi đáp một gối.
- Phun hơi không còn bắn ngược qua thân: đầu ngoảnh theo mục tiêu, thân xoay lại khi đứng hoặc lơ lửng, mũi lệch tối đa 50 độ khi bay, `DragonController.reach` chặn phần còn lại.
- Rồng lớn đi theo cách 14 stud, quay đầu về phía chủ khi rảnh, mờ đi khi che camera. Tiến hóa lên Trưởng thành dùng `Vfx/Ascend`, kể cả khi đang cưỡi.
- Đã nối: AdultAnimator, màu và phụ kiện theo loài, Aura, FlightTrail, MountFx, Ascend. Thiếu module nào thì game vẫn chạy.
- Camera: lùi và nâng cho rồng lớn, giật góc nhìn khi vọt nhanh, nghiêng tối đa 15 độ, tự nhích lên khi sắp chạm thân rồng, xoay theo màn leo lên (người chơi tự xoay thì thôi).

## Code
`src/client/Rider/`: `RiderPose` (dáng, lò xo, IK) · `RideStyle` (dáng lúc cưỡi) · `MountChoreo` (các màn lên, xuống) · `RiderBody` (ghi vào khớp thật ở PreSimulation; R15, R6, Motor6D và AnimationConstraint) · `ScaledDragon` (rồng Trưởng thành tạm). Không sửa C0 hay Attachment nên xuống rồng là nhân vật trở lại nguyên vẹn.
`DragonFactory.new(element, look, parent, quality, speciesId?)`.

## Cách thử
- `tools/lune run tests/ride.luau`: 126 mục đạt (không giật ở 60 và 25 hình/giây, đúng chỗ cưỡi, bỏ qua giữa chừng, xuống rồng, khớp R15/R6).
- Trong Studio: G lên Thiếu niên, đứng yên cạnh rồng nhấn F. G lần nữa lên Trưởng thành, đứng yên nhấn F. Thử thêm: nhấn F khi đang chạy, nhấn Space giữa màn, lơ lửng rồi phun hơi vào ngọc ở sau lưng.
- Ảnh và phim: `python3 art/ride/render_ride.py strip Youth|Adult`, `film Youth|Adult ra.mp4`.

## Còn thiếu, chưa chắc
- Đã chạy trong Studio 24/12 (một người chơi). Chưa xem kỹ: khớp có nhận Transform không, dải cương (Beam), độ mờ của rồng lớn, camera lúc leo lên.
- R6 chỉ xấp xỉ: tay chân thẳng nên bàn chân, bàn tay không bám khít.
- Lúc chạy qua đầu rồng, chân có thể lướt qua vài lọn bờm và sừng.
- Người chơi khác thấy cùng màn, nhưng chỗ rồng đứng có thể lệch vài stud do trễ mạng rồi tự nối lại.

## REQUESTS
- CODE: `tests/sim.luau` cần `valueProperty("BasePart", "LocalTransparencyModifier", 0)`. Thiếu nó thì YouthAnimator mới báo lỗi trong Roblox giả ở chế độ `real` (không phải lỗi game).
- ADULT (không gấp): thêm trạng thái "Rest" (nằm cuộn, mắt mở). DragonController tự dùng khi thấy `dragon.weight.Rest`.
- LEAD: không cần ghim `AvatarJointUpgrade`. Nếu trong Studio người cưỡi đứng đơ, thử `StarterPlayer.AvatarJointUpgrade = Disabled` để khoanh vùng lỗi.

DONE (Lead chốt 24/12, 15:45)
