# ĐẶC TẢ GỐC (vẫn hiệu lực)

Bạn là đội `luat`. Đọc trước C:/Users/Admin/AppData/Local/Temp/claude/s/555904467826/scratchpad/w7/CHUNG.md và làm theo. Bản sao: W7/luat, nhánh b7-luat.

MỤC TIÊU: Đổi luật đánh theo mục 2 của `09-HUONG-MOI-MOC-7B.md`, sửa lỗi "đánh trúng quái trước khi quái hiện ra", đánh khi cưỡi phải sướng.
BỐI CẢNH: Dương vừa chơi thử bản Mốc 7. Server và client combat đã chạy tốt; đây là chỉnh sửa trên nền đó.
PHẠM VI: cột `luat` ở file 09 mục 4. KHÔNG ĐƯỢC ĐỤNG: Ui, Hud, Vfx, Mobs/*Animator, Audio, World, Lighting.

YÊU CẦU CHI TIẾT:
1. LÀM TRƯỚC, commit rồi nhắn `hud`, `vfx`, `am`: thuộc tính `BreathReadyAt`, `BreathEndsAt`; gỡ sạch Dash (remote, thuộc tính, Fighter, Predict, Combat, RiderPose, RideStyle, MotionService, nhiệm vụ, sim); `Combat.view().breath` và `needMount`.
2. Phun có hạn: 2,5 giây, hồi 1,6 giây, thả sớm hồi theo tỉ lệ (ít nhất 0,5 giây). Server quyết, client đoán trước. Bấm nhả liên tục không được lợi. Bù sát thương mỗi nhịp; `balance` vẫn đạt mọi mục tiêu.
3. Lỗi đánh trước khi thấy: tái hiện trong Studio trước, tìm nguyên nhân gốc (nghi: mô hình dựng trễ do hàng đợi mesh, hạn khoảng cách dựng, trạng thái Spawn trồi từ đất mà đã nhận sát thương, server chọn mục tiêu trong nón mà client chưa có hình, tre che). Sửa cả hai phía: server miễn thương khi `Spawn`; client chỉ nhắm, đoán trúng, hiện số cho con đã hiện hình; quái dựng xong trước khi vào tầm đánh (dựng sẵn từ xa hơn, ưu tiên gần). Có bài canh.
4. Cưỡi mới đánh từ Thiếu niên: server chặn, client tự lên rồng nhanh dưới 0,7 giây khi bấm đánh dưới đất rồi đánh tiếp. Màn leo đầy đủ vẫn dùng khi bấm F lúc yên bình. Rồng ngắm và phun đúng hướng khi đang cưỡi đi, chạy, bay; người cưỡi nghiêng theo. Bị ngất thì rơi rồng. Đánh khi cưỡi phải có trọng lượng: rồng gồng, giật lùi khi tung chiêu, camera lùi vừa thấy rồng và quái.
5. Sân boss: cưỡi được, trần bay 10 stud so với mặt sân, mọi đòn boss trúng người cưỡi. Quái thường: bay cao thì bắn trả như cũ.
6. Bỏ lướt rồi thì đòn phải đi bộ ra kịp: viết bài canh hình học cho từng đòn của quái và boss (16 stud/giây khi đi bộ, 28 khi cưỡi, phản xạ 0,3 giây); chỉnh `windup`, tầm, bề rộng trong Balance. Chạy lại mô phỏng boss 90/75/50% né, giữ tỉ lệ thắng gần như cũ (một mình né 90% khoảng 60-75%).
7. Hợp Hơi khi cưỡi nay là ca chính: thống nhất với `vfx` hàm dời, ẩn rồng thật và người cưỡi trong màn diễn.
8. Viên số sát thương, thanh máu quái, chớp: giữ, chỉ chỉnh cho hợp giao diện mới nếu `hud` yêu cầu màu và font.
TIÊU CHÍ NGHIỆM THU: combat, clientcombat, balance, boss, story, run, ride, sim (mặc định, real, soak) đạt; luau-lsp 0 lỗi; chuỗi ảnh Studio: rồng Bé đánh dưới đất, Thiếu niên bấm đánh tự lên rồng rồi phun, đánh Mộc Tinh khi cưỡi. Báo cáo đúng mẫu.

# TIN ĐỘI NÀY ĐÃ GỬI (giữ lời)

hud: luat: giao diện mã phần 1 đã chốt (nhánh b7-luat, commit trong vài phút tới).
- Combat.view(): breath = {phase="Ready"|"Firing"|"Cooling", ratio}: Firing 1->0, Cooling 0->1 đúng như bạn viết; needMount: boolean.
- Combat.cooldown(action) nhận "Breath"|"Skill1"|"Skill2"|"Fusion" (vẫn nhận số ô 1..3), 1 = sẵn sàng.
- Thuộc tính Player BreathEndsAt, BreathReadyAt (giờ server). SkillDenied.reason có thêm "Mount" (slot 0 nếu là phun).
- Dash: đã xóa remote, thuộc tính, Config.Combat.Dash, Spec.KEYS.Dash. Phím trống: Q, Shift trái, tay cầm B, L1.
- Evolved: Main sẽ gọi combatHud.evolved(stage) (pcall) thay hai Hud.toast; Reward/LevelUp để bạn tự nghe. Tôi không còn gọi PerfectDodge, BossNoRide.

vfx: luat: giao diện mã phần 1 (nhánh b7-luat).
- Phun có hạn: Breath.start gọi khi bắt đầu, handle dừng sau tối đa 2,5 giây (hoặc nhả sớm), nghỉ ít nhất 0,5 giây rồi mới start lại. Thuộc tính Player BreathEndsAt, BreathReadyAt (giờ server) nếu cần biết sắp cạn hơi.
- HitFx.dash không còn ai gọi: bạn xóa được (và test skillfx, xem.client).
- Hợp Hơi khi cưỡi là ca chính: từ Thiếu niên trở lên, ctx.getPose/hideMain sẽ được gọi cả khi Mounted. Tôi định cho DragonController.staging (hàm đang đưa vào ctx) trả: getPose() = CFrame thật của rồng kể cả đang cưỡi; hideMain(on) = ẩn cả rồng lẫn người cưỡi. FusionScene dòng 174 đang bỏ qua khi Mounted, nhờ bạn gỡ điều kiện đó. Cần thêm gì (getRider, hàm dời người và rồng theo offset) thì nhắn chữ ký bạn muốn.

am: luat: giao diện mã phần 1 (nhánh b7-luat).
- Bỏ hết Dash: remote, DashReadyAt, cue "Dash" và "DashPerfect" không còn ai gọi; bạn gỡ phía AudioController, SoundBook, tests/audio.
- Phun tối đa 2,5 giây rồi nghỉ. Cue mới tôi gọi từ Combat: "BreathOn" lúc bắt đầu, "BreathOff" lúc tắt, "BreathEmpty" khi cạn hơi mà vẫn giữ nút (ngay trước BreathOff), "BreathReady" khi hồi xong mà không giữ nút (đang giữ thì phun tiếp luôn, chỉ có BreathOn). Thuộc tính BreathEndsAt, BreathReadyAt (giờ server) trên Player.
- LevelUp, EvolveStart, EvolveReveal: tôi sẽ gọi ở Feedback.levelUp và DragonController.evolve, trừ khi bạn đã tự nghe remote; báo lại nếu bạn muốn tự lo để khỏi kêu đôi. XpTick để hud gọi.
- Lên rồng nhanh giữa trận (dưới 0,7 giây) sẽ dùng cue MountLeap, MountLand như cũ.

# NHẬT KÝ CUỐI (để biết dở ở đâu, không phải lệnh)

Giờ phần client: lên rồng nhanh, ngắm, giật, camera, trần bay, dời hình Hợp Hơi.