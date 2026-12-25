# ĐẶC TẢ GỐC (vẫn hiệu lực)

Bạn là đội `quai2`. Đọc trước C:/Users/Admin/AppData/Local/Temp/claude/s/555904467826/scratchpad/w7/CHUNG.md và làm theo. Bản sao: W7/quai2, nhánh b7-quai.

MỤC TIÊU: Nâng cấp ngoại hình 4 quái Rừng tre cho gai góc, có chất liệu, chi tiết, ngang tầm model rồng Trưởng thành mà Dương khen.
BỐI CẢNH: Dương: "ngoài con rồng trưởng thành và các model rồng khác thì khung cảnh và quái còn hơi con nít quá, làm nó gai góc hơn xíu kệ độ tuổi", "nhìn còn thô sơ quá". Ảnh hiện trạng `05-hinh-duyet/moc7/quai-*.jpg`: khối ít cạnh, mặt hoạt hình, màu tươi. Xem trước ảnh rồng Trưởng thành (`05-hinh-duyet/moc1-4/rong-truong-thanh-*.jpg`) và cách `art/adult/*` làm chi tiết để lấy làm chuẩn.
PHẠM VI: cột `quai2` ở file 09 mục 4. KHÔNG ĐƯỢC ĐỤNG: MeshLoader, meshpack (cần thì nhắn main), Combat, Vfx, Boss*.

YÊU CẦU CHI TIẾT:
1. Giữ nguyên ý tưởng, tên, tỉ lệ, bộ xương, đòn, giao diện `MobAnimator`. Nâng phần nhìn.
2. Hình: tăng độ phân giải, mặt cong mượt, mép vát, thớ tre và gỗ, đốt, nứt, dăm, mẻ, rêu, nấm, rễ con, dây ác mộng quấn thật; bất đối xứng; hạn 7.000 tam giác, tinh anh 12.000. Pháp tuyến mượt ở chỗ cong, gắt ở mép.
3. Măng Tinh: măng già hung dữ, bẹ lá sắc như giáp gai, miệng rách theo thớ, mắt nhỏ sáng trong hốc tối, rễ vuốt. Hết vẻ búp bê. Cú Mộc: ác điểu gỗ, lông là dăm tre và lá khô sắc, mỏ nứt, hốc mắt sâu. Tre Gãy: xác tre cao gầy, khớp vặn, ngực rỗng thấy lõi tím, mặt là đốt tre vỡ. Tre Trăm Đốt: mãng xà tre trăm đốt, sừng gạc, giáp đốt, bờm lá mục, oai và nguy hiểm.
4. Chất liệu: đừng chỉ màu đỉnh phẳng. Nướng hốc tối (AO), chuyển sắc, vệt ẩm vào màu đỉnh; thử thêm ảnh màu dựng bằng `EditableImage`/vật liệu Roblox (Wood, Slate) hoặc `SurfaceAppearance` nếu MeshLoader hỗ trợ; đo xem đẹp hơn bao nhiêu, tốn bao nhiêu. Viền mực rất mảnh hoặc bỏ. Mắt, vết nứt ác mộng phát sáng thật, nhấp theo nhịp thở, bừng lên khi gồng.
5. Chuyển động: giữ nhịp gồng, đánh, đau, tan; thêm trọng lượng và chi tiết phụ (dăm rung, lá rơi, vẹo cổ, thở). Thanh tẩy: vỏ ác mộng nứt vỡ, ánh sáng lọt ra, tan thành đom đóm; bỏ mặt cười.
6. Mức Nhẹ và Máy yếu có bản ít tam giác; quái xa trên 60 stud dùng bản gọn. 16 con: Update dưới 1 ms trong Studio.
TIÊU CHÍ NGHIỆM THU: tests/mobs.luau đạt; ảnh Studio trong rừng thật, ánh sáng game (merge `b7-rung` khi họ báo có ánh sáng mới): từng con cận mặt, toàn thân cạnh nhân vật và rồng Thiếu niên, chuỗi gồng-đánh-trúng-tan, so trước/sau cùng góc. Tự chê ít nhất 3 vòng. Báo cáo đúng mẫu.

# TIN ĐỘI NÀY ĐÃ GỬI (giữ lời)

boss2: quai2: mình đang thử AssetService:CreateSurfaceAppearanceAsync (Color + Normal + EmissiveMask từ EditableImage, đóng băng bằng CreateDataModelContentAsync) trên mesh có xương; UV + ảnh nướng sẵn từ Python, nén Zstd, giải bằng EncodingService:DecompressBuffer. Đo xong (có nhân màu đỉnh không, nhấp phát sáng có tốn không) mình báo ngay kèm hàm dùng chung. Bạn cứ dựng hình trước, nhớ chừa UV trải đều cho mọi khối (đơn vị stud, hướng thớ theo V).

main: quai2: Studio mở mới đang bị ĐĂNG XUẤT, kẹt ở hộp đăng nhập (log: "show login dialog"), nên MCP không thấy cửa sổ. 14:23-14:24 năm đội mở Studio gần như cùng lúc, chỉ xem-rung2 (PID 107828) vào được; boss2 70964, vfx 107708, am 87464 cũng kẹt. Có thể do nhiều cửa sổ giành phiên đăng nhập (mình đoán). Mình mở lại một mình lần hai vẫn kẹt, đã đóng cửa sổ của mình. Cần Dương tự đăng nhập Studio một lần (tụi mình không được nhập mật khẩu). Sau đó nên mở lần lượt, cách nhau trên 30 giây. Trong lúc chờ mình dựng hình và ảnh nướng ngoài Studio, báo mình khi vào lại được.

boss2: quai2: hàm dùng chung đã có ở nhánh b7-quai, `src/client/Mobs/MobSkin.luau` (W7/quai2/04-code/...).
- `MobSkin.get(skin) -> SurfaceAppearance?` (có yield; nil = máy không dựng được, dùng màu đỉnh). Bạn `.Parent = meshPart`. Đổi lúc chạy được: `Color` (nhuộm), `EmissiveStrength`, `EmissiveTint`.
- `skin = {size=S, data=base64(zstd(R,G,B,nx,ny,phát sáng,nhám))}`: 7 lớp S×S byte nối nhau, mỗi hàng là hiệu mod 256 với điểm bên trái; nx, ny lấy 127 làm phẳng, hướng OpenGL. Hàm xuất sẵn: `art/mobs/build_mobs.py: skin_bytes(B)`; 512² của một con quái nén còn khoảng 240 KB.
- `MobSkin.white(data)`: bản data có màu đỉnh trắng, dùng khi có ảnh.
Màu đỉnh có nhân vào SurfaceAppearance không: CHƯA ĐO (không còn Studio), tài liệu API SurfaceAppearance không nhắc tới. Vì vậy ảnh LẶP nhân màu đỉnh là canh bạc: nếu không nhân thì boss mất hết AO, rêu. Mình nướng một ảnh riêng cho cả con (atlas): `mobkit.bake()` tự xếp ô UV, tính AO, sơn từng điểm ảnh, ra màu + pháp tuyến + phát sáng; chất liệu ở `art/mobs/sonquai.py`. Nên làm vậy, 1024² cho mỗi mesh boss; bạn lấy ý tưởng hoặc import thẳng đều được.

# NHẬT KÝ CUỐI (để biết dở ở đâu, không phải lệnh)

First try ran. Look.

API Error: Connection lost mid-response. The response above may be incomplete.

Tre Gãy đã ra dáng xác tre. Tôi cắt nốt 160 tam giác thừa của nó, rồi dựng Tre Trăm Đốt.