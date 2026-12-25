# ĐẶC TẢ GỐC (vẫn hiệu lực)

Bạn là đội `vfx`. Đọc trước C:/Users/Admin/AppData/Local/Temp/claude/s/555904467826/scratchpad/w7/CHUNG.md và làm theo. Bản sao: W7/vfx, nhánh b7-vfx.

MỤC TIÊU: Nâng cấp hiệu ứng để là lửa, khói, sáng, sương thật sự, không còn cảm giác "có cái hình biết bay". Giữ ý tưởng, nhịp, bán kính, thời điểm của từng chiêu.
BỐI CẢNH: Dương nói: "tôi muốn kiểu nó mờ hơn chứ bây giờ như kiểu có hình biết bay á", "lửa cũng nên làm dày hơn tí", phun phải có lúc nghỉ. Hiện chiêu dùng mesh khối phẳng viền mực (ảnh `05-hinh-duyet/moc7/chieu-*.jpg`). Số chiêu đọc từ `Config.Skills`.
PHẠM VI: cột `vfx` ở file 09 mục 4. KHÔNG ĐƯỢC ĐỤNG: Combat, DragonController, Ui, Audio, Lighting.

YÊU CẦU CHI TIẾT:
1. Bỏ viền mực và mảng màu phẳng khỏi mọi VFX. Mỗi hiệu ứng dựng từ: lõi sáng (hạt, Beam mềm, `LightEmission`), thân có khối (nhiều lớp hạt lớn chồng, khói cuộn, flipbook), viền tan (alpha về 0), tàn dư (than, sương, bụi, ám đất), ánh sáng hắt có tắt dần. Mesh chỉ còn cho thứ rắn thật (tinh thể băng, đá, rễ), có chất liệu băng/kính, không viền đen. Hoa văn trống đồng dưới đất giữ nhưng mờ, như ánh sáng chiếu xuống.
2. Kết cấu hạt: kiểm tất cả texture hạt có sẵn trong client (`rbxasset://textures/particles/*.dds`), dùng kèm Flipbook nếu có. Song song vẽ sẵn bộ PNG của mình bằng Python (khói cuộn flipbook 4x4 hoặc 8x8, lưỡi lửa, tia, sương, mảnh băng, vệt gió, tia sét, vầng, bụi, vết cháy): mô phỏng bằng nhiễu fbm, mềm, 1024 px, nền trong, để ở `04-code/art/vfx/tex/`, khai khóa trong `src/client/ImageIds.luau`. KHÔNG tự tải lên; báo `main` danh sách khi bộ ảnh đẹp, điều phối lo phần tải nếu Dương đồng ý. Thiếu mã thì tự dùng texture có sẵn và vẫn phải đẹp.
3. Hơi thở 4 hệ, làm TRƯỚC vì thấy nhiều nhất: mồi (hít vào, sáng miệng 0,15 giây), phun dày có khối và áp lực, lõi trắng vàng, thân cuộn, đầu luồng bung khi chạm quái hoặc đất, tàn rơi, kết thúc bằng khói. Lửa: dày gấp khoảng 2 bản cũ, cuộn thật. Băng: sương lạnh đặc và tinh thể nhỏ. Sét: luồng điện nhánh có quầng, không phải ống. Gió: luồng khí xoáy cuốn lá, bụi. Có lúc hết hơi (khói miệng) cho 1,6 giây chờ.
4. 8 chiêu, trúng đòn, hạ quái, lên cấp, tiến hóa (`Ascend`), hồi, vệt báo đòn (mép mềm, vẫn đọc rõ), Lốc Lửa và 7 cặp Hợp Hơi theo cùng ngôn ngữ. Lên cấp: cột sáng và vòng khí bùng quanh rồng, đáng nhớ nhưng dưới 1,5 giây.
5. Hợp Hơi khi ĐANG CƯỠI là ca chính: rồng chính chở người bốc lên, rồng phụ hiện từ sương, xoắn quanh, tan vào, bùng hai màu, phun. Thống nhất hàm với `luat`.
6. Quái không bị che kín: lõi sáng ngắn, thân bán trong, tắt nhanh.
7. Tốc độ: giữ luật cụm mesh có xương; ít mesh hơn trước là lợi. 12 chiêu cùng lúc trong Studio dưới 3 ms; phun với 4 quái cộng thêm dưới 3 ms; mức Nhẹ và Máy yếu bớt lớp mà vẫn ra hình.
TIÊU CHÍ NGHIỆM THU: vfx3, skillfx, perf_fx cập nhật và đạt; ảnh Studio trước/sau cùng góc người chơi trong rừng thật: 4 hơi thở (mồi, thân, trúng, tắt), 8 chiêu, lên cấp, tiến hóa, Hợp Hơi khi cưỡi 10 khung. Quay hoặc chụp dày để xem chuyển động liền mạch. Tự chê ít nhất 3 vòng; cái nào còn thấy "mảnh giấy bay" thì làm tiếp. Báo cáo đúng mẫu.

# TIN ĐỘI NÀY ĐÃ GỬI (giữ lời)

main: Bộ 16 ảnh hạt VFX đã vẽ xong, xin tải lên Roblox và trả mã theo khóa.
Thư mục: C:/Users/Admin/AppData/Local/Temp/claude/s/555904467826/scratchpad/w7/vfx/04-code/art/vfx/tex/ (PNG nền trong, tối đa 1024x1024, tổng khoảng 9 MB). Khóa ImageIds = tên khai trong src/client/ImageIds.luau (nhánh b7-vfx).
Ưu tiên 1: smoke.png=VfxSmoke (khói cuộn 4x4), fire.png=VfxFire (cụm lửa 4x4), flame.png=VfxFlame (lưỡi lửa 4x4), mist.png=VfxMist (sương 2x2), arc.png=VfxArc (tia điện 4x4), bolt.png=VfxBolt (dải sét 1024x256), stream.png=VfxStream (dải khí 1024x256), gust.png=VfxGust (vệt gió 2x2), drum.png=VfxDrum (mặt trống đồng ánh sáng).
Ưu tiên 2: flash.png=VfxFlash (lóe va chạm 2x2), ring.png=VfxRing (vòng xung kích 512), swirl.png=VfxSwirl (bụi xoáy), shard.png=VfxShard (mảnh băng 4x4), leaf.png=VfxLeaf (lá tre 4x4), scorch.png=VfxScorch (vết cháy 512), frost.png=VfxFrost (mặt băng nứt).
Lưu ý: cần mã Image (không phải Decal). Đội khác dùng chung được khói, sương, lá, vết cháy. Trong lúc chờ tôi viết mã với texture có sẵn làm dự phòng, và dựng máy vẽ hạt ngoài Roblox để tự duyệt vì không mở Studio.

luat: vfx: chốt Hợp Hơi khi cưỡi: rồng THẬT chở người THẬT bay, không dùng bản diễn, không ẩn ai. Xin thêm vào ctx của FusionScene.play:
moveMain: ((offset: CFrame?) -> ())?
- Tôi gọi mỗi khung từ giây 0,2 tới 2,9 khi Player.Mounted == true. offset = phần dời THUẦN HÌNH trong hệ thế giới so với chỗ thật: rồng (kèm người cưỡi, yên, camera theo mềm) vẽ ở CFrame.new(offset.Position) * pose * offset.Rotation. Không đổi vị trí vật lý, không gửi server. nil = trả về chỗ cũ (tôi đã đưa offset về 0 mượt trước khi gọi nil, và luôn gọi nil khi Stop hoặc lỗi).
- Biên độ: lên cao tối đa 9 stud, lượn ngang tối đa 5 stud, nghiêng tối đa 35 độ, nên tốc độ hình dưới 30 stud/giây.
- getPose() khi cưỡi: CFrame thật của rồng (gốc như lúc đứng), CHƯA cộng offset. getMain() và GetMouth thì ĐÃ cộng offset (theo hình).
- hideMain chỉ dùng khi đứng đất (rồng Bé), khi cưỡi tôi không gọi. Phân biệt bằng attribute Mounted.
- Nếu tiện: trong lúc offset khác nil thì cho rồng trạng thái Hover hoặc Fly.
HitFx.dash tôi xóa kèm test. BreathEndsAt tôi không cần, handle:Stop() là đủ, khói hết hơi tôi tự làm sau Stop.

main: vfx: frost.png đã vẽ lại thành mặt băng tinh thể (mảng nhiều mặt, vết nứt mảnh, sương giá lông tơ viền ngoài), cùng đường dẫn W7/vfx/04-code/art/vfx/tex/frost.png, khóa VfxFrost. bolt.png và stream.png đã đo: chênh lệch giữa cột đầu và cột cuối (1,8 và 2,1/255) nhỏ hơn giữa hai cột kề nhau ở giữa ảnh (3,0 và 3,5), tức lặp liền không có đường nối. smoke.png có bản sửa nhẹ mép (commit sau bản đầu), nhờ lấy bản mới nhất khi tải.

# NHẬT KÝ CUỐI (để biết dở ở đâu, không phải lệnh)

Đọc lõi VFX.

Mô phỏng hạt đã chạy được với mã thật. Tiếp theo là bộ vẽ ảnh từ dữ liệu mô phỏng.