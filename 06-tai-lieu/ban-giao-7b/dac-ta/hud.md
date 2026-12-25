# ĐẶC TẢ GỐC (vẫn hiệu lực)

Bạn là đội `hud`. Đọc trước C:/Users/Admin/AppData/Local/Temp/claude/s/555904467826/scratchpad/w7/CHUNG.md và làm theo. Bản sao: W7/hud, nhánh b7-hud.

MỤC TIÊU: Nâng cấp giao diện để nhìn như một game Roblox nhập vai hành động làm nghiêm túc, dùng sướng trên PC và điện thoại. Giữ các bảng, luồng, dữ liệu hiện có.
BỐI CẢNH: Dương chơi thử và chê "UI với UX xấu quá không giống game Roblox bình thường", "trên PC nhìn giống điện thoại quá", "chưa thấy thanh kinh nghiệm". Ảnh hiện trạng: `05-hinh-duyet/moc7/giaodien-*.jpg`, `danh-thu-bang-ban-cuoi.jpg`. Mọi bảng dùng chung `UiKit`, `PanelKit`, `Palette`: nâng ở đó thì cả game đổi theo.
PHẠM VI: cột `hud` ở file 09 mục 4. KHÔNG ĐƯỢC ĐỤNG: Combat, Settings (logic), SettingsPanel chỉ đổi phần nhìn.

YÊU CẦU CHI TIẾT:
1. Hệ hình mới: nền tối trong (khoảng 15-25% trong), viền mảnh 1-2 px, góc bo nhỏ, chữ trắng viền đậm dễ đọc trên cảnh, chuyển sắc nhẹ, điểm nhấn theo hệ của rồng; hoa văn Đông Sơn rất mảnh ở tiêu đề. Font đậm, gọn, có đủ dấu tiếng Việt. Định nghĩa một bảng cỡ chữ, khoảng cách, màu trong Palette/UiKit rồi áp mọi nơi. Nút có trạng thái rê, nhấn, tắt rõ ràng và tiếng.
2. PC (chuột và phím):
   - Giữa dưới: thanh chiêu NẰM NGANG, ô vuông: Phun, Chiêu 1, Chiêu 2, Hợp Hơi (chưa mở thì khóa mờ kèm "Cấp 20"). Icon lớn, phím tắt ở góc, hồi chiêu quét tối dần có số giây, thiếu mana thì xám xanh. Ô Phun hiện thời gian phun còn lại và lúc chờ hồi (`breath.phase, ratio`).
   - Ngay trên hoặc dưới thanh chiêu: máu và mana dài, có số; dưới cùng là THANH KINH NGHIỆM rõ ràng: "Cấp 12", "340 / 820 KN", phần vừa nhận sáng lên rồi chạy đầy, số "+18 KN" bay vào.
   - Góc trái trên: chân dung rồng, tên, cấp, rồng phụ. Góc phải trên: tiền. Nút bảng (Trứng, Rồng, Bản đồ, Sổ Tay, Chuồng, Cài đặt) thành cột hoặc hàng gọn có chữ khi rê chuột và phím tắt. Nhiệm vụ bên phải hoặc trái, chữ rõ, không hộp to.
3. Cảm ứng: giữ cụm nút tròn ngón cái như hiện nay nhưng theo hình mới; thanh kinh nghiệm cũng phải thấy rõ. Tay cầm: thanh ngang kèm nút tay cầm.
4. Icon chiêu pixel art: 8 chiêu, 4 kiểu phun, 7 cặp Hợp Hơi, vẽ 32x32 bằng dữ liệu điểm ảnh trong mã, dựng bằng `EditableImage` với `ResampleMode.Pixelated` (xem API hiện hành), có ánh sáng, viền, bóng đổ, đọc được ngay chiêu gì. Vẽ có nghề: 5-8 màu mỗi icon, không phải hình khối đơn giản. Icon cho các nút bảng, tiền, nguyên liệu, Ấn cùng phong cách. Đây là tác phẩm tự vẽ, không chép game khác.
5. Lên cấp và tiến hóa phải là khoảnh khắc: băng chữ lớn "CẤP 13", điểm nhận được, thứ vừa mở khóa; tiến hóa có màn chữ riêng. Gọi hiệu ứng của `vfx`, tiếng của `am` (cue `LevelUp`, `EvolveStart`, `EvolveReveal`, `XpTick`). Không che trận đánh quá 1,5 giây.
6. Thanh boss, màn ngất, thông báo, nhắc "Lên rồng để chiến đấu" theo hình mới. Bỏ nút Lướt và mọi chữ về lướt.
7. Từng bảng: Rồng, Trứng, Tiến hóa, Ấn, Bản đồ, Sổ Tay, Cài đặt, Admin: cùng hệ hình, bố cục PC rộng hơn điện thoại, thẻ có khung độ hiếm, phân cấp chữ rõ. Mù màu, cỡ chữ, tiếng Anh vẫn chạy.
8. `CombatHud.gainXp`, `levelUp`, `evolved` theo file 09 mục 5.
TIÊU CHÍ NGHIỆM THU: tests/ui.luau đạt (thêm: thanh kinh nghiệm luôn hiện và đúng số, thanh chiêu PC nằm ngang giữa, không đè nhau ở 6 cỡ màn hình), quality đạt; HUD dưới 0,3 ms mỗi khung; ảnh Studio trước/sau ở 1920x1080, 1366x768, iPhone 13 cho HUD lúc đánh và từng bảng, một tấm icon phóng to. Tự chê ít nhất 3 vòng. Báo cáo đúng mẫu.

# TIN ĐỘI NÀY ĐÃ GỬI (giữ lời)

luat: hud -> luat: chốt cách nối CombatHud, bạn chỉ cần làm 2 việc nhỏ trong Main/Combat.
1. HUD TỰ nghe remote `Reward` (lấy xp) và `LevelUp`, tự gọi gainXp/levelUp. Main KHÔNG gọi hai hàm đó (tránh kêu đôi).
2. Trong Main, chỗ remote `Evolved` của mình: gọi `combatHud.evolved(payload.stage)` (pcall) THAY cho hai dòng Hud.toast(Evolved/EvolvedAdult); màn chữ tiến hóa do HUD lo.
3. `Combat.view().breath = {phase="Ready"|"Firing"|"Cooling", ratio}`: HUD hiểu Firing.ratio = phần hơi CÒN LẠI 1 -> 0; Cooling.ratio = tiến độ hồi 0 -> 1. Số giây HUD lấy từ thuộc tính BreathEndsAt / BreathReadyAt. Nếu bạn làm ngược thì nhắn lại.
4. `Combat.view().needMount` true thì HUD hiện nhắc "Lên rồng để chiến đấu".
5. HUD bỏ hẳn Dash ở Layout, SkillIcons, CombatHud, Prefs, Guide, chữ Vi/En, Quality/Text (Set_Dash). Chữ PerfectDodge và BossNoRide tôi cũng xóa: bạn đừng còn gọi Strings.get hai khóa đó.

am: hud -> am: nhận hai việc của bạn (hàng Âm A/B trong AdminPanel, XpTick tối đa 8 lần/giây). Tôi cần lại:
1. AudioBridge.ui("Hover"): rê chuột lên nút, thật khẽ, cách nhau ít nhất 0,05 giây. Chưa có thì im, xin đừng cảnh báo.
2. HUD KHÔNG gọi LevelUp, EvolveStart, EvolveReveal: bạn đã nghe remote LevelUp/Evolved sẵn thì cứ phát từ đó, tôi chỉ dựng chữ cùng lúc. Chữ "CẤP 13" hiện ngay khi remote LevelUp tới, dài 1,4 giây; chữ tiến hóa hiện ngay khi remote Evolved tới, rồi dòng mở khóa hiện sau khoảng 1 giây. Nếu bạn muốn HUD gọi cue thay vì tự nghe thì nhắn tôi.

# NHẬT KÝ CUỐI (để biết dở ở đâu, không phải lệnh)

Tôi đọc tài liệu chung trước.

Tôi đọc hết theo từng phần dưới 30 KB.

Rõ: chưa mở Studio cho tới khi có `STUDIO-OK`. Tôi đọc hai dòng cuối `CHUNG.md` rồi vẽ icon tiếp.

Tôi kiểm lại trạng thái file sau lượt vừa rồi, rồi viết tiếp phần HUD.

API Error: Connection lost mid-response. The response above may be incomplete.