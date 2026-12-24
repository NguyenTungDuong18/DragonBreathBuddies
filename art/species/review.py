"""Ảnh duyệt của đội LOÀI. Màu, tư thế, phụ kiện lấy từ code thật của game chạy bằng lune (sim.luau).
python3 art/species/review.py baby youth adult egg"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from look import *; from eggs import eggs, W
NAME = dict(Fire=['Than Hồng', 'Đuốc Tre', 'Lò Đồng', 'Nhật Thực', 'Lạc Hồng'], Ice=['Sương Sớm', 'Tuyết Sa Pa', 'Thạch Nhũ', 'Trăng Lạnh', 'Hàn Ngọc'], Storm=['Tia Chớp', 'Trống Hội', 'Mưa Giông', 'Bão Biển', 'Thiên Lôi'], Wind=['Sáo Trúc', 'Cánh Diều', 'Sóng Lúa', 'Mây Fansipan', 'Phù Đổng'])
RN = ['Thường', 'Hiếm', 'Sử thi', 'Huyền thoại', 'Thần thoại']; RC = [(150, 158, 172), (58, 150, 230), (160, 82, 228), (226, 158, 22), None]; EN = dict(Fire='Lửa', Ice='Băng', Storm='Sét', Wind='Gió'); F = lambda s: ImageFont.truetype(FONT, s)
def pill(d, x, y, i, s=18):
    f = F(s); w = d.textlength(RN[i], font=f)/2+14; h = s*.85
    if RC[i]: d.rounded_rectangle((x-w, y-h, x+w, y+h), h, fill=RC[i])
    else:
        import colorsys; d.rounded_rectangle((x-w, y-h, x+w, y+h), h, fill=(230, 80, 130))
        for k in range(int(2*w-2*h)): c = colorsys.hsv_to_rgb(k/(2*w-2*h)*.85, .62, .90); d.line((x-w+h+k, y-h, x-w+h+k, y+h), fill=tuple(int(q*255) for q in c))
    d.text((x, y), RN[i], font=f, fill='white', anchor='mm')
def sheet(st, fn, cam, size, title, **kw):
    w, h = size; ims = species(st, size=size, cam=cam, ss=3, time=2.2, **kw); cap = 40; S = Image.new('RGB', (w*5, 96+4*(h+cap)), tuple(int(x*255) for x in BG)); d = ImageDraw.Draw(S); d.text((24, 40), title, font=F(28), fill=INK, anchor='lm')
    for i in range(5): pill(d, w*i+w/2, 74, i, 17)
    for k, im in enumerate(ims):
        i, j = k % 5, k//5; S.paste(im, (i*w, 96+j*(h+cap))); d.text((i*w+w/2, 96+j*(h+cap)+h+14), NAME[EL[j]][i], font=F(22), fill=INK, anchor='mm')
    S.save(ROOT+'/renders/'+fn); print(fn, S.size)
A = sys.argv[1:]
if 'baby' in A: sheet('Baby', '20-loai-be.png', dict(at=(0, 1.72, .1), fov=19.5), (400, 350), 'Hai mươi loài: rồng Bé')
if 'youth' in A: sheet('Youth', '20-loai-thieu-nien.png', dict(at=(0, 4.2, .7), fov=19.5), (400, 360), 'Hai mươi loài: rồng Thiếu niên')
if 'adult' in A: sheet('Adult', '20-loai-truong-thanh.png', dict(at=(0, 8.8, 3.3), fov=17, az=46), (400, 320), 'Hai mươi loài: rồng Trưởng thành')
if 'egg' in A:
    s = (400, 400); c = dict(ss=3, dist=17, at=(0, 2.0, 0), fov=17.5); R1 = eggs([dict(egg=e, events=[W(.02)]) for e in EL]+[dict(egg='Ice', events=[W(.02)])], s, **c)[:4]; R2 = eggs([dict(egg='Fire', rarity='Legendary', events=[W(.1, crack=k), W(.9)]) for k in (1, 2, 3)]+[dict(egg='Fire', rarity='Legendary', events=[W(.1, crack=3), W(.5, open=True), W(.2)])], s, **c); R3 = eggs([dict(egg='Storm', rarity=r, events=[W(.1, crack=3), W(1.)]) for r in RA], s, **c)
    S = Image.new('RGB', (2000, 90+3*450), tuple(int(x*255) for x in BG)); d = ImageDraw.Draw(S); d.text((24, 42), 'Trứng rồng: bốn hệ, ba nấc nứt, màu ánh sáng báo độ hiếm', font=F(28), fill=INK, anchor='lm')
    for r, (ims, lab) in enumerate(((R1, ['Trứng '+EN[e] for e in EL]), (R2, ['Nứt lần 1', 'Nứt lần 2', 'Nứt lần 3', 'Vỏ bung']), (R3, None))):
        x0 = (2000-400*len(ims))//2
        for i, im in enumerate(ims):
            S.paste(im, (x0+400*i, 80+450*r)); x, y = x0+400*i+200, 80+450*r+420
            if lab: d.text((x, y), lab[i], font=F(22), fill=INK, anchor='mm')
            else: pill(d, x, y, i)
    S.save(ROOT+'/renders/trung-rong.png'); print(S.size)
