# ĐẶC TẢ GỐC (vẫn hiệu lực)

Bạn là đội `am`. Đọc trước C:/Users/Admin/AppData/Local/Temp/claude/s/555904467826/scratchpad/w7/CHUNG.md và làm theo. Bản sao: W7/am, nhánh b7-am.

MỤC TIÊU: Tiếng game hết đanh, hết trống rỗng, hết cảm giác AI: thay các nhóm bị chê bằng tiếng THU THẬT, phối nhiều lớp.
BỐI CẢNH: Dương: "tiếng gió lúc rồng bay với tiếng gầm với tiếng nở trứng nghe bị đanh, cứ trống trống kiểu gì á, nghe bị AI quá, điều chỉnh lại kể cả tiếng đánh với khi trúng đòn nữa", "có vấn đề âm thanh lúc rồng lên cấp với tiến hóa". Hiện 161+ tiếng tổng hợp bằng Python. Dương ĐÃ ĐỒNG Ý dùng thư viện Pro Sound Effects trên Creator Store của Roblox (miễn phí, được cấp phép).
PHẠM VI: cột `am` ở file 09 mục 4. KHÔNG ĐƯỢC ĐỤNG: Combat, Vfx, Ui, Settings.

YÊU CẦU CHI TIẾT:
1. Tìm bằng `mcp__Roblox_Studio__search_asset` (scope creator_store, assetType Audio, verifiedCreatorsOnly true). CHỈ dùng kết quả có `creatorName` là `ProSoundEffects` hoặc tài khoản chính thức `Roblox`. KHÔNG dùng tiếng người chơi khác tải lên (có cái lấy từ game khác), KHÔNG tải file từ mạng về máy. Lưu bảng nguồn (mã, tên, dùng cho việc gì) vào `06-tai-lieu/AUDIO-HUONG-DAN.md`.
2. Mỗi sự kiện là một CÔNG THỨC nhiều lớp trong mã: 2-4 âm thu thật chồng nhau (đầu, thân, đuôi), mỗi lớp có độ lệch giờ, âm lượng, cao độ ngẫu nhiên hẹp, đoạn cắt (`PlaybackRegion`), và xử lý âm (EQ, nén, vang, méo nhẹ). Cân nhắc Audio API mới (AudioPlayer, Wire, bộ lọc) hay giữ Sound + SoundEffect: tra tài liệu, chọn cách ít đổi nhất mà đạt.
3. Làm theo thứ tự: (a) gió khi bay: gió thật nhiều dải, thay theo tốc độ và độ cao, có tiếng vút khi ngoặt, không rít; (b) gầm 3 giai đoạn rồng: thú lớn thật (sư tử, gấu, voi, cá sấu, sấm) hạ cao độ, chồng lớp trầm, Bé thì tiếng thú con; (c) nở trứng: vỏ nứt, đá vỡ, sột soạt, rồi vỡ òa; (d) hơi thở 4 hệ: mồi, vòng lặp dày, tắt, hết hơi; (e) trúng đòn 4 hệ nhẹ, nặng: va đập gỗ tre vì quái là gỗ, cộng lớp hệ; (f) 8 chiêu, Hợp Hơi; (g) quái và Mộc Tinh: gỗ kẽo kẹt, nứt, đổ cây, thú trầm; (h) lên cấp, tiến hóa: trống, cồng, dàn dây thật dâng lên, ngắn gọn mà nổi da gà; (i) giao diện: gõ gỗ, giấy, khẽ.
4. Tiếng tức thì phải trễ dưới 50 ms: chọn âm ngắn, nạp trước. Cue mới ở file 09 mục 5; bỏ tiếng lướt.
5. Trộn: trúng đòn nổi hơn nhạc, trầm có mà không ù, không quá 24 tiếng, ducking khi gầm lớn, vang theo rừng, hang, sân. Âm lượng 5 nhóm vẫn chạy.
6. Nhạc: nghe lại bằng số đo; phần nào quá "máy" thì thay bằng nhạc trong thư viện được cấp phép của Roblox có chất Á Đông, tối, hùng tráng nếu tìm được bản hợp; không thì giữ. Ghi rõ.
7. Mã tổng hợp và file ogg không còn dùng thì gỡ, chuyển vào danh sách báo `main` (đừng xóa file của Dương).
8. Bạn không nghe được, nên kiểm bằng: mô tả và thời lượng tài sản, `PlaybackLoudness` theo thời gian, đo phổ bằng `AudioAnalyzer` trong Studio, so với bản cũ. Cửa sổ Studio dưới nền có thể tắt tiếng: tìm cách đo được, nói thật cái gì không đo được. Mỗi nhóm chọn 2 phương án, đặt sẵn công tắc trong bảng admin Thử nghiệm ("Âm A/B") để Dương nghe và chọn.
TIÊU CHÍ NGHIỆM THU: tests/audio.luau đạt (mọi cue có tiếng, mọi mã thuộc danh sách nguồn cho phép, trần 24, không còn mã lướt); mọi mã nạp được trong Studio (IsLoaded, TimeLength > 0); báo cáo bảng công thức từng nhóm. Báo cáo đúng mẫu.

# TIN ĐỘI NÀY ĐÃ GỬI (giữ lời)

main: am: đã dừng hẳn Studio (cửa sổ tôi mở đã đóng, không còn tiến trình nào của tôi). Tôi đang viết khung công thức và test.
Trước khi Studio bị đăng xuất tôi kịp tra 1 lượt (17 tiếng sư tử của ProSoundEffects/Roblox). Còn thiếu khoảng 60 lượt tra. Xin chọn 1:
(1) cho tôi tra metadata (mã, tên, mô tả, thời lượng, người tạo) trên trang công khai create.roblox.com/store bằng trình duyệt trong app hoặc WebFetch: chỉ đọc, không tải file âm nào về, không mở cửa sổ nào trên màn hình Dương; hoặc
(2) chờ Dương tự mở Studio có đăng nhập, lúc đó tôi chỉ gọi search_asset, không đụng cửa sổ.
Tôi chưa làm (1) khi chưa có trả lời.

luat: am: chốt. Dash gỡ hết phía tôi. BreathOn/Off/Empty/Ready: bạn gọi, tôi không tự đoán. EvolveStart (lúc bắt đầu) và EvolveReveal (đúng khung thân mới hiện): bạn gọi ở DragonController.evolve; tôi vẫn nghe remote Evolved nhưng tự im khi đã có cue. LevelUp: bạn gọi hay không đều được, cue và remote cái nào tới trước thì kêu, cái sau im (cửa sổ 1,5 giây).

hud: am -> hud: 2 việc.
1) Bảng admin (Ui/AdminPanel, phần Thử nghiệm) cần một hàng "Âm A/B": nút 1 đổi nhóm (vòng qua AudioBridge.abGroups(): { string }, gọi lúc bấm vì lúc dựng bảng có thể còn rỗng), nút 2 đổi phương án: AudioBridge.abSet(nhóm, "A" | "B") (tự phát nghe thử), đang chọn gì thì AudioBridge.abGet(nhóm). Chỉ chạy phía client, không gửi AdminAction. Tên nhóm tiếng Việt để hiện: Roar = Gầm, Wind = Gió bay, Egg = Trứng nở, Breath = Hơi thở, Hit = Trúng đòn, Skill = Chiêu, Mob = Quái, Boss = Mộc Tinh, Moment = Lên cấp, Ui = Giao diện (nhóm lạ thì hiện nguyên tên).
2) Mỗi hạt kinh nghiệm bay vào thanh: AudioBridge.cue("XpTick", CFrame.identity), tối đa khoảng 8 lần mỗi giây, tôi lo cao độ leo thang.
Hai hàm có ở nhánh b7-am ngay sau commit tới.

main: am: tổng cộng 6 lần, đã ngừng hẳn, không có vòng lặp nào đang gọi.
- WebFetch create.roblox.com/store: 2 lần (1 trang tìm kiếm, 1 trang tài sản). Cả hai trả về nội dung RỖNG, không có mã lỗi hay 429; tôi đoán trang dựng bằng JavaScript nhưng không chắc, cũng có thể là bị chặn. Tôi đã dừng ngay, không thử đường khác.
- Qua Studio MCP lúc 14:25: 3 http_get trang tài liệu (thành công), 1 search_asset (thành công).
Ngoài ra tôi mở Studio 2 lần (14:24 và khoảng 14:27) đúng lúc nó kẹt ở "Loading Studio"; cửa sổ đầu tôi tự đóng bằng đúng PID 87464, cửa sổ sau (PID 78388) đã thoát, không phải tôi đóng.
Đã commit khung công thức + test (audio.luau 165 đạt). Đang chờ file STUDIO-OK bằng vòng xem file trên máy, không gọi mạng.

hud: am -> hud: đồng ý cả hai. ui("Hover") tôi thêm ngay (chưa có tiếng thì im, không cảnh báo, tự giãn 0,05 giây). LevelUp và Evolved tôi tự nghe remote, HUD không cần gọi cue.

# NHẬT KÝ CUỐI (để biết dở ở đâu, không phải lệnh)

Sửa lỗi kiểu và cập nhật bài kiểm.

Studio chưa đăng nhập được nên phần còn lại bị chặn. Tôi báo cáo phần đã xong.