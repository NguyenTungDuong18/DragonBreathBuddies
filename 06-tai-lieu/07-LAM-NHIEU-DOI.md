# Làm việc với nhiều đội

Dương muốn: model chính chỉ điều phối, chia việc cho các đội `worker` chạy song song, ghép lại rồi kiểm thử tới khi đạt.

**Luật model (Dương đặt 25/12/2026):** mọi đội chạy Opus 5.6, effort medium. Không dùng model khác trừ khi Dương nói.

## Chuẩn bị

1. Mỗi đội một bản sao riêng: `git worktree add -b <đội> <thư mục tạm>/<đội>`, rồi chép `04-code/tools/*.exe` vào bản sao.
   Trên máy này để bản sao ngoài kho chính, ví dụ trong thư mục tạm của phiên; xong thì `git worktree remove`.
2. Phạm vi file không chồng nhau. File dùng chung (`Config`, `Strings`, `Main.client`, `VfxMeta`) giao cho đúng một đội.
3. Đặc tả gồm: MỤC TIÊU, BỐI CẢNH, PHẠM VI và KHÔNG ĐƯỢC ĐỤNG, YÊU CẦU CHI TIẾT có số, GIAO DIỆN VỚI ĐỘI KHÁC, TIÊU CHÍ NGHIỆM THU.
4. Chỉ dẫn đội đọc đúng mục tài liệu cần, không bảo đọc hết.

## Luật cho mọi đội

- Chỉ sửa trong bản sao của mình, không merge vào main, không push.
- **Commit sớm, commit thường.** Ít nhất sau mỗi phần chạy được. Hết hạn mức là phiên dừng ngay; việc chưa commit coi như mất dấu. Đội nhận lại: `git status`, sửa cho chạy, commit rồi mới làm tiếp.
- Lỗi sửa xong phải có kiểm tra tự động hỏng với mã cũ, đạt với mã mới.
- **Cấm đổi `MeshPart.Size` theo khung hình.** Đã đo: một mesh cũng tốn khoảng 8 ms.
- Blender chạy ngầm, không dùng cửa sổ Blender của Dương.
- Studio chạy ngầm bằng `04-code/tools-py/chupnen.py`, mỗi đội 1 cửa sổ, tên file `xem-<đội>.rbxlx`. Trước khi mở: RAM trống trên 4 GB và ổ C trống trên 6 GB, không đủ thì làm việc khác. Thử xong đóng ngay đúng PID của mình, xóa file `xem-*`. Không tắt tiến trình theo tên.
- Dọn ảnh tạm, bản dựng, wav tạm của đội mình khi không cần nữa.
- So hình thì chụp trước và sau cùng góc. Đo FPS thì bật tắt trong cùng một phiên, ghi số cửa sổ đang chạy.
- Báo cáo thật: cái gì chưa làm, chưa thử, thử mà hỏng.

## Số đội

- Tối đa **7 đội** chạy cùng lúc, gồm cả đội đang chờ trả lời. Hạn mức của gói tính chung: nhiều đội hơn thì hết sớm hơn, cả loạt dừng giữa chừng.
- Phần còn lại xếp hàng chờ trong một file `HANG-DOI.md`. Đội nào đã kiểm và ghép xong thì đội đầu hàng mới vào thế.
- Không nhắn đội đang chờ (tin nhắn đánh thức họ và tốn hạn mức); cần gì thì đọc nhánh của họ.
- Đặc tả và lời hứa của mỗi đội ghi ra file, để lập lại đội bằng cửa sổ mới khi ngữ cảnh cũ quá dài.

## Điều phối

- **Tự xem ảnh, không tin báo cáo.** Ở Mốc 5, nhiều lần đội báo xong nhưng nhìn ảnh thì chưa đạt.
- Ảnh dựng ngoài Studio có thể khác hẳn trong game. Phải có ảnh Studio.
- Góp ý theo từng điểm có tên file ảnh, nói rõ phần nào giữ, phần nào sửa. Tối đa 3 vòng mỗi đội.
- Ghép từng nhánh một, chạy đủ bài kiểm tra sau mỗi lần ghép. Hai nhánh đều đạt vẫn có thể hỏng khi ghép.
- Đẩy lên GitHub sau khi bài dài đạt.

## Tiết kiệm token

- Đọc đúng đoạn cần bằng tìm kiếm, không in cả file. Không bao giờ in `MeshData`.
- Ghép nhiều ảnh thành một tấm rồi mới xem.
- Bài kiểm tra chỉ in dòng lỗi và dòng tổng.
- Việc nhỏ thì làm luôn, không lập đội.
