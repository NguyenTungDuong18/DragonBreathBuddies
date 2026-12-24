# SPECIES: 20 loài, phụ kiện, trứng, nở trứng

## Đã có
| File | Việc |
| --- | --- |
| `Species/Palettes` | Bảng màu 20 loài, màu ánh sáng độ hiếm |
| `Species/Recolor` | Đổi màu đỉnh theo vai trò (thân, bụng, bờm, sừng, mắt). Hàm thuần. Màu lạ được gán vào vai trò gần nhất |
| `Species/SpeciesLook` | `of(id, stage)` và `dress(dragon, id, stage)` |
| `Species/Ornaments` | Phụ kiện: Hiếm dây lụa + chuông; Sử thi kiềng + vòng sừng; Huyền thoại thêm mào lơ lửng + dải lụa; Thần thoại quạt lớn + dải lụa dài + bảo vật bay quanh |
| `Species/Fit` | Chỗ đeo cổ, sừng. **Tự sinh**, đo từ mesh |
| `Species/EggView` | Trứng nứt 3 nấc, vỏ bung thành 8 mảnh, ổ ở lại. Màu Thần thoại chạy bảy sắc |
| `DragonAnimator` | Thêm `look`, trạng thái `Hatch` (4,4 giây), `GetAnchor`, `GetSpine` |

- Rồng Trưởng thành không có bảo vật bay quanh, vì hào quang của đội VFX đã có vòng ngoài.
- Gọi `dress:Update(dt)` **sau** `dragon:Update(dt)`. Gọi `dress:Destroy()` trước khi hủy rồng.

## Thử
- `tools/lune run tests/species.luau`: chạy module thật với Instance giả.
- Xem nhanh: `python3 art/species/look.py Baby|Youth|Adult`, ảnh ở `/tmp/sp/`.
- Ảnh duyệt: `python3 art/species/review.py baby youth adult egg` ra `renders/20-loai-be.png`, `20-loai-thieu-nien.png`, `20-loai-truong-thanh.png`, `trung-rong.png`. Dựng từ code thật, **không phải ảnh Roblox**.
- Dựng lại mesh: `python3 art/species/orn.py` và `python3 art/species/egg.py`.
- **Mesh rồng đổi thì chạy lại** `python3 art/species/fit.py`. Bảng gốc của rồng Trưởng thành đổi thì sửa cả `Palettes.ADULT`.

## Chưa chắc, cần xem trong Studio
1. Chưa chạy trong Roblox lần nào: màu, Neon của vết nứt, xương của dải lụa và mảnh vỏ.
2. Phụ kiện tốn khoảng 0,2 đến 0,5 ms mỗi rồng mỗi khung (đo bằng lune, chưa tính Roblox ghi xương). Nhiều rồng Thần thoại đứng gần nhau trên điện thoại có thể nặng. Mức Nhẹ bỏ dải lụa và bảo vật.
3. Mào, quạt của rồng Trưởng thành có thể che tầm nhìn khi cưỡi, và đứng gần vầng hào quang của VFX. Đã cho quạt Thần thoại khép bớt khi có người cưỡi; mào Huyền thoại thì chưa.
4. Dải lụa và quạt chỉ xử lý va chạm với mặt đất, nên có lúc xuyên qua thân hoặc bờm.

## Chưa đẹp
- Vết nứt vàng trên trứng Lửa khó thấy vì trùng tông.
- Nấc nứt 2 và 3 nhìn từ phía trước khá giống nhau; vết mới nằm nhiều ở mặt sau.
- Trong tư thế Hatch, hơi thở nhỏ chỉ là động tác miệng. Hạt hiệu ứng phải do nơi gọi tạo.
- `Hatch` tự nhấc rồng con lên cao 0,42 stud cho vừa ổ rồi nhảy xuống.

## REQUESTS
- CODE: `HatchScene` không cần đổi. Muốn có hơi thở nhỏ đúng hệ thì gọi hiệu ứng ở giây 3,4 sau `SetState("Hatch")`, tại `baby:GetMouth()`.
- RIDE: người chơi khác nên mặc đồ ở mức thấp hơn. Hiện `dress` đọc `VfxQuality` của máy mình cho mọi rồng.
- LEAD: khi chép sang máy Dương, chép cả `MeshData/Orn*.luau`, `MeshData/Egg*.luau`.

DONE
