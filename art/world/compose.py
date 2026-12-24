"""Ghép ảnh duyệt có tiêu đề tiếng Việt. python3 art/world/compose.py <thư mục>"""
import sys, json, os, re
from PIL import Image, ImageDraw, ImageFont
D = sys.argv[1]; R = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..')) + '/renders/'
F = lambda s: ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', s); NOTE = 'Dựng bằng Blender từ đúng dữ liệu mà code Roblox tạo ra. Ánh sáng trong game sẽ hơi khác.'
def sheet(name, title, views):
    I = [(Image.open(f'{D}/v_{v}.png').convert('RGB'), t) for v, t in views]; w, h = I[0][0].size; big = len(I) % 2; H = 74
    y = H; W = w * 2 + 12; rows = []; items = I[:]
    if big: i = items.pop(0); hi = f'{D}/v_{views[0][0]}_lon.png'; i = ((Image.open(hi).convert('RGB') if os.path.exists(hi) else i[0]).resize((W, W * h // w), Image.LANCZOS), i[1]); rows.append([i])
    while items: rows.append(items[:2]); items = items[2:]
    T = H + sum(r[0][0].height + 12 for r in rows); o = Image.new('RGB', (W, T), (24, 40, 52)); d = ImageDraw.Draw(o); d.text((18, 14), title, font=F(34), fill=(255, 214, 120)); d.text((W - 16, 40), NOTE, font=F(13), fill=(170, 196, 206), anchor='rm')
    for r in rows:
        x = 0
        for im, t in r: o.paste(im, (x, y)); d.rounded_rectangle((x + 12, y + im.height - 44, x + 28 + d.textlength(t, F(18)), y + im.height - 12), 8, (24, 40, 52)); d.text((x + 20, y + im.height - 28), t, font=F(18), fill=(255, 246, 224), anchor='lm'); x += w + 12
        y += r[0][0].height + 12
    o.save(R + name); print(name, o.size)
def chart():
    im = Image.open(f'{D}/v_map.png').convert('RGB'); n = im.width; o = Image.new('RGB', (n, n + 170), (24, 40, 52)); o.paste(im, (0, 90)); d = ImageDraw.Draw(o); p = lambda x, z: (n / 2 + x * n / 1080, 90 + n / 2 + z * n / 1080)
    d.ellipse((*p(-520, -520), *p(520, 520)), outline=(255, 255, 255), width=2)
    x0, y0 = p(-178, -520); x1, y1 = p(106, -238); d.rectangle((x0, y0, x1, y1), outline=(110, 240, 214), width=4)
    src = open(os.path.join(os.path.dirname(__file__), '../../src/shared/WorldLayout.luau')).read(); ring = [tuple(map(float, m)) for m in re.findall(r'\{ x = (-?[\d.]+), y = (-?[\d.]+), z = (-?[\d.]+) \}', src[src.index('WorldLayout.Rings'):src.index('Làng chài và thuyền')])]
    P = [p(a, c) for a, b, c in ring]
    d.line(P, fill=(255, 196, 84), width=3)
    for i, q in enumerate(P): d.ellipse((q[0] - 11, q[1] - 11, q[0] + 11, q[1] + 11), fill=(255, 196, 84), outline=(92, 56, 44), width=2); d.text(q, str(i + 1), font=F(12), fill=(92, 56, 44), anchor='mm')
    for x, z, t, c in ((0, 104, 'Quảng trường Trống Đồng', (255, 226, 150)), (-196, 56, '8 tổ rồng Tây', (255, 255, 255)), (196, 56, '8 tổ rồng Đông', (255, 255, 255)), (-36, -536, 'VÙNG 2: ĐỘNG NGỌC (800 Vảy Vàng)', (150, 255, 226)), (0, -222, 'Cửa miệng rồng', (150, 255, 226)), (205, -292, 'Rồng Mẹ say ngủ', (255, 214, 224)), (232, 236, 'Ruộng bậc thang', (255, 255, 255)), (92, 300, 'Làng chài', (255, 255, 255)), (-28, 300, 'Vòm Nam', (255, 255, 255)), (372, -150, 'Vòm Đông', (255, 255, 255)), (-222, 240, 'Hòn Kiếm', (255, 255, 255)), (-226, -112, 'Hòn Đũa + thác', (255, 255, 255)), (-330, 28, 'Hòn Rùa', (255, 255, 255)), (118, 420, 'Hòn Trống Mái', (255, 255, 255)), (304, -396, 'Hòn Mây', (255, 255, 255)), (-322, -300, 'Hòn Cong', (255, 255, 255)), (-390, 142, 'Bãi Sao', (255, 255, 255)), (404, 186, 'Hòn Đảo', (255, 255, 255))):
        q = p(x, z); L = d.textlength(t, F(17)); d.rounded_rectangle((q[0] - L / 2 - 8, q[1] - 14, q[0] + L / 2 + 8, q[1] + 14), 7, (24, 40, 52)); d.text(q, t, font=F(17), fill=c, anchor='mm')
    d.text((18, 20), 'Bản đồ thế giới', font=F(36), fill=(255, 214, 120)); d.text((n - 24, 45), 'BẮC ở trên', font=F(20), fill=(255, 255, 255), anchor='rm')
    d.text((20, n + 104), 'Đường vàng: 15 vòng sáng, bay một lượt khoảng 35 giây. Vòng trắng: mép thế giới, bán kính 520 stud.', font=F(17), fill=(255, 246, 224)); d.text((20, n + 134), 'Khung xanh ngọc: vùng còn khóa. Bay từ sân tới cửa động mất khoảng 5 giây, tới mép vịnh 12 giây.', font=F(17), fill=(255, 246, 224)); o.save(R + 'the-gioi-ban-do.png'); print(o.size)
sheet('the-gioi-quang-truong.png', 'Quảng trường Trống Đồng', [('spawn', 'Chỗ xuất hiện nhìn về phía Bắc'), ('plaza', 'Mặt trống Đông Sơn, Tam quan'), ('plaza2', 'Toàn cảnh từ phía Tây Nam')])
sheet('the-gioi-to-rong.png', '16 tổ rồng', [('nests', 'Xóm tổ Đông, cầu son nối từ sân'), ('nest', 'Một tổ: bảng tên, cờ hệ, nhà mái cong, bệ trứng')])
sheet('the-gioi-vinh.png', 'Vùng 1: Vịnh Rồng Hạ', [('bay', 'Vịnh nhìn từ trên cao'), ('mother', 'Rồng Mẹ say ngủ'), ('terrace', 'Đảo ruộng bậc thang'), ('village', 'Làng chài nổi'), ('fall', 'Hòn Đũa và thác nước')])
sheet('the-gioi-dong-ngoc.png', 'Vùng 2: Động Ngọc', [('mouth', 'Cửa động hình miệng rồng'), ('hall', 'Đại sảnh: 200 stud dài, 90 cao'), ('gallery', 'Nhánh hồ ngọc'), ('hallback', 'Đại sảnh nhìn ngược ra cửa')])
if os.path.exists(f'{D}/v_map.png'): chart()
