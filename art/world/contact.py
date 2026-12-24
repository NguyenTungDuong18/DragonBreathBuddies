"""Ghép ảnh hai góc của nhiều mesh thành một tấm: python art/world/contact.py <thư mục ảnh> <ảnh ra> Tên1 Tên2 ... [--w 560]"""
import sys
from PIL import Image, ImageDraw
a = sys.argv[1:]; d, out = a[0], a[1]; W = 560
if '--w' in a: W = int(a[a.index('--w') + 1]); a = [x for i, x in enumerate(a) if x != '--w' and (i == 0 or a[i - 1] != '--w')]
names = a[2:]; rows = []
for n in names:
    ims = [Image.open(f'{d}/{n}_{t}.png').convert('RGB') for t in 'ab']; ims = [i.resize((W, int(i.height * W / i.width))) for i in ims]; rows.append((n, ims))
h = rows[0][1][0].height; o = Image.new('RGB', (W * 2, h * len(rows)), (30, 40, 50)); dr = ImageDraw.Draw(o)
for r, (n, ims) in enumerate(rows):
    for c, im in enumerate(ims): o.paste(im, (c * W, r * h))
    dr.text((8, r * h + 6), n, fill=(255, 255, 255))
o.save(out); print(o.size)
