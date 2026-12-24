# Quy ước

## Cách làm việc với Dương
- Tiếng Việt, câu ngắn, dễ đọc trên điện thoại. Kết quả trước, chi tiết sau.
- Luôn kèm hình hoặc video để duyệt, và nói thật cái gì chưa thử, chưa xong.
- Dương duyệt mốc nào xong mới chốt mốc đó. Làm nhiều mốc cùng lúc khi Dương yêu cầu.
- Khi Dương đưa ý mới: đánh giá thẳng, tính bằng số thật của game, nói rõ chỗ hỏng kèm cách sửa. Không khen lấy lệ.
- Dương quen ASP.NET Core 3 lớp, nên giải thích kiến trúc bằng cách so với Controller, Service, Repository.
- Model rồng phải "cực kỳ chi tiết, tỉ mỉ, đầu tư".

## Phong cách hình
- Anime: ba tông màu phẳng (sáng, vừa, tối), viền đậm, hình khối gọn. Không ảnh thật, không bóng loáng.
- Rồng Việt: thân dài, bờm lửa, **không cánh**. Bé dễ thương, Thiếu niên nhanh nhẹn, Trưởng thành oai phong.
- Hoa văn Việt có mặt ở mọi nơi: trống đồng Đông Sơn, mây chạm đình chùa, thổ cẩm, tre trúc, đèn lồng, sen.
- Mỗi hệ khác nhau cả hình lẫn màu (cho người mù màu):

| Hệ | Màu lõi, sáng, vừa, tối, viền | Hình | Mô típ |
| --- | --- | --- | --- |
| Lửa | FFF1B8 FFC23D FF7A2F D93A2B 4A1420 | giọt nhọn đuôi | mặt trời, ngọn lửa thời Lý |
| Gió | F4FFFB A9F5DC 4FD8B8 1E9C94 0F3D46 | dải cong | mây cuộn, đốt trúc |
| Băng | F7FEFF BFEFFF 6FC8F2 3E86C9 16305C, tím C9C2FF | lục giác, mảnh nhọn | thạch nhũ, hoa sương |
| Sét | FFFBD6 FFE45C 8E6BE8 5B3BB0 24124F, chanh C8F04A | đường gấp khúc | trống hội |

- Độ hiếm: Thường trắng, Hiếm xanh, Sử thi tím, Huyền thoại vàng, Thần thoại cầu vồng.
- An toàn mắt: không quá 3 lần chớp mỗi giây, không chớp trắng hay đỏ cả màn hình, rung camera tối đa 0,3 giây. Nút Giảm hiệu ứng phải tắt được rung.

## Model
- 1 đơn vị Blender = 1 stud. Trong Blender trước là -Y, trên là +Z. Vào Roblox trước là -Z, trên là +Y (`meshpack.py` tự đổi).
- Model dựng bằng script Python, không nặn tay, để sửa thông số là ra bản mới.
- Không tải mesh lên Roblox. Mesh nằm trong file Luau (`src/shared/MeshData`) và dựng lúc chạy bằng `MeshLoader`.
- Rồng Trưởng thành: thân tối đa 19.800 tam giác (hạn của Roblox là 20.000 mỗi mesh), viền 8.000. Bé và Thiếu niên khoảng 11-12 nghìn. Tối đa 4 xương mỗi đỉnh.
- Quái thường tối đa 3.000 tam giác, tinh anh 6.000, boss 15.000.
- Nhân vật cao 5 stud. Rồng bé cao 3, Thiếu niên dài 12, Trưởng thành dài khoảng 33.

## Code
- Luau `--!strict`, tab, tên biến và hàm tiếng Anh, chú thích tiếng Việt ngắn gọn.
- Server giữ mọi con số. Client chỉ gửi ý định. Không bao giờ tin số do client gửi.
- `Rules/` là hàm thuần, phải có bài kiểm tra trong `tests/run.luau`.
- Số cân bằng nằm ở `Config.luau`. Chữ hiện trên màn hình nằm ở `Strings.luau`, đủ tiếng Anh và tiếng Việt.
- Chỉ một vòng lặp mỗi khung hình phía client (`Main.client.luau`). Module khác có hàm `step(dt)`.
- Server không tạo hiệu ứng, chỉ báo tên chiêu, vị trí, thời điểm.
- Trước khi giao: `./check.sh` sạch lỗi, mọi bài kiểm tra đạt, chạy thử trong Studio không có lỗi đỏ.

## Luật sửa lỗi (Dương đặt ngày 24/12)
**Mỗi lỗi sửa xong phải thành một bài kiểm tra tự động, để lần sau không mắc lại.**
1. Viết bài kiểm tra trước, chạy trên code cũ và thấy nó HỎNG. Không hỏng thì chưa tìm đúng nguyên nhân.
2. Sửa, chạy lại và thấy ĐẠT.
3. Ghi một dòng vào `05-BAI-HOC-KY-THUAT.md`: chuyện gì, vì sao, bài kiểm tra nào canh.
4. Lỗi máy không bắt được (cảm giác, thẩm mỹ) thì ghi vào danh sách xem tay ở `01-TIEN-DO.md`.

## Bán hàng và trẻ em
- Không bán tiền, trứng, may mắn hay sức mạnh. Không đếm ngược ép mua. Không trao đổi rồng.
- Tên rồng chọn từ danh sách, không gõ tự do. Hợp tác không cần chat.
- Không máu me, không kinh dị: quái được thanh tẩy, tan thành đom đóm. Có chiến đấu nên phải khai trung thực trong bảng câu hỏi của Roblox; nhãn do Roblox quyết định.

## Giao diện
- Làm cho điện thoại trước. Nút ít nhất 48 điểm, chữ ít nhất 16, phản hồi trong 0,1 giây.
- Dùng chung `UiKit`, `PanelKit`. Không vẽ lẻ từng bảng. Chi tiết ở `06` mục 21.
- Màu luôn đi kèm hình hoặc chữ.

## Admin và bảo mật
- Server kiểm tra quyền từng lệnh theo UserId, ghi nhật ký mọi lệnh. Danh sách admin không để ở `ReplicatedStorage`. Chi tiết ở `06` mục 23.
- Lệnh thử chỉ chạy trong Studio hoặc server thử.

## Thư mục
`01-game` file .rbxlx · `02-model-rong`, `03-vfx` bản xuất cũ để xem, **bản gốc là `04-code/art`** · `04-code` mã, script dựng hình, bài kiểm tra · `05-hinh-duyet` ảnh, video · `06-tai-lieu` · `07-am-thanh` (`nang-cap` là bản đang dùng) · `_to_delete` file thừa
