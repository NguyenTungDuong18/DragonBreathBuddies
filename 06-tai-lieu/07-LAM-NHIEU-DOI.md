# Làm việc với nhiều đội

Dương muốn: model chính chỉ điều phối, chia việc cho các đội `worker` chạy song song, ghép lại rồi kiểm thử tới khi đạt.

**Luật model (Dương đặt 25/12/2026):** mọi đội chạy Opus 5.6, effort medium. Không dùng model khác trừ khi Dương nói.

## Chuẩn bị

1. Mỗi đội một bản sao riêng: `git worktree add -b <đội> <thư mục tạm>/<đội>`, rồi chép `04-code/tools/*.exe` vào bản sao.
2. Phạm vi file không chồng nhau. File dùng chung (`Config`, `Strings`, `Main.client`, `VfxMeta`) giao cho đúng một đội.
3. Đặc tả gồm: MỤC TIÊU, BỐI CẢNH, PHẠM VI và KHÔNG ĐƯỢC ĐỤNG, YÊU CẦU CHI TIẾT có số, GIAO DIỆN VỚI ĐỘI KHÁC, TIÊU CHÍ NGHIỆM THU.
4. Chỉ dẫn đội đọc đúng mục tài liệu cần, không bảo đọc hết.

## Luật cho mọi đội

- Chỉ sửa trong bản sao của mình, commit từng bước, không merge, không push.
- Lỗi sửa xong phải có kiểm tra tự động hỏng với mã cũ, đạt với mã mới.
- **Cấm đổi `MeshPart.Size` theo khung hình.** Đã đo: một mesh cũng tốn khoảng 8 ms.
- Blender chạy ngầm, không dùng cửa sổ Blender của Dương.
- Studio tối đa 5 cửa sổ thử cho mọi đội, giành suất bằng `mkdir khoa/studio1..5`; RAM trống dưới 4 GB thì không mở thêm. Xong phải trả suất và tắt đúng mã tiến trình của mình. Không tắt tiến trình theo tên.
- So hình thì chụp trước và sau cùng góc. Đo FPS thì bật tắt trong cùng một phiên, ghi số cửa sổ đang chạy.
- Báo cáo thật: cái gì chưa làm, chưa thử, thử mà hỏng.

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
