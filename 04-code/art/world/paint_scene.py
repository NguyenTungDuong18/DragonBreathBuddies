"""Ảnh dùng chung của cảnh ngoài rừng -> art/world/tex/*.png, bản nhỏ nhúng -> src/shared/MeshData/TexTree.luau.  Chạy: python art/world/paint_scene.py
SceneTrimN 1024: chỉ pháp tuyến, KHÔNG có ảnh màu vì ColorMap xoá hẳn màu đỉnh của mesh. 4 dải ngang, lặp khít theo u; mỗi dải cao 8 stud và lặp mỗi 2 stud nên weather.py dời mặt nào cũng lọt một dải.
  dải 0 ngói âm dương, 1 gạch, 2 gỗ (thớ dọc theo u), 3 đá/vữa.   TreeLeaf 1024: 4 ô chùm lá rộng, kim thông, tàu cọ, khóm cỏ bụi."""
import os, sys, math
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, '..', 'bamboo'))
import paint_tex as bt
from paint_tex import noise, normal, leaf, bleed, pack, u, ink
TEX = os.path.join(HERE, 'tex'); W, P = 1024, 64              # 32 điểm ảnh một stud; chu kỳ dọc 2 stud = 64 điểm

def band_tile():
    """hai hàng ngói mũi hài mỗi chu kỳ, lệch nửa viên; sống ngói tròn"""
    y, x = np.mgrid[0:P, 0:W].astype(float); h = np.zeros((P, W)); row = P // 2; w = 32
    for k in range(2):
        m = y // row == k; xx = (x + k * w / 2) % W; f = (xx % w) / w * 2 - 1; t = (y % row) / row
        lip = 1 - np.clip((t - (.98 - .3 * f * f)) * 9, 0, 1); bulge = np.sqrt(np.clip(1 - f * f * .92, 0, 1))      # t = 1 là mép dưới viên ngói
        hh = bulge * (.45 + .55 * t) * lip; h[m] = hh[m]
    return h * 5
def band_brick():
    y, x = np.mgrid[0:P, 0:W].astype(float); row = 16; w = 32; k = (y // row).astype(int); xx = (x + (k % 2) * w / 2) % W
    edge = np.minimum(np.minimum(xx % w, w - xx % w), np.minimum(y % row, row - y % row)) + (noise(P, W, 16, 256, 2, 8) - .5) * 2.4; m = np.clip((edge - .9) / 1.6, 0, 1)
    n = noise(P, W, 16, 256, 2, 9); return m * 2 + n * 1.2
def band_wood():
    g = noise(P, W, 32, 8, 2, 10); y = np.arange(P)[:, None] * np.ones((1, W)); d = np.minimum(y % 32, 32 - y % 32); gap = np.clip(d / 1.5, 0, 1)
    crack = np.clip((noise(P, W, 16, 6, 3, 12) - .74) * 9, 0, 1); return g * 1.6 + gap * .7 - crack * 2
def band_stone():
    a = noise(P, W, 2, 32, 5, 13); b = noise(P, W, 32, 512, 1, 14); c = np.abs(noise(P, W, 1, 16, 5, 15) - .5); crack = np.clip(1 - c / .018, 0, 1); pit = np.clip((noise(P, W, 16, 256, 2, 16) - .7) * 5, 0, 1)
    return a * 3 + b * .8 - crack * 2.4 - pit * 2
def trim():
    return Image.fromarray(np.vstack([np.asarray(normal(nd.gaussian_filter(np.tile(f(), (4, 1)), .6, mode='wrap'), .85)) for f in (band_tile, band_brick, band_wood, band_stone)]))

LEAF = [(112, 140, 66), (92, 120, 58), (132, 152, 74), (78, 104, 56), (150, 160, 82), (104, 128, 70)]
def clump(S, n=420):
    """chùm lá rộng: cành toả từ giữa mép dưới, lá bầu dục chồng nhiều lớp, viền xù"""
    im = Image.new('RGBA', (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(im); J = []
    for k in range(11):
        a = -math.pi / 2 + (k - 5) * .27; L = S * u(.62, .84) * (1 - .035 * abs(k - 5)); x0, y0 = S * .5, S * .97; q = [(x0 + math.cos(a + .16 * t * (k - 5) / 5) * L * t, y0 + math.sin(a) * L * t) for t in np.linspace(0, 1, 12)]; d.line(q, fill=(70, 54, 38, 255), width=max(2, int(S * .008)))
        for j in range(n // 11): t = u(.18, 1); p = q[int(t * 11)]; J.append((p[0] + S * u(-.07, .07), p[1] + S * u(-.06, .06), a + u(-1.25, 1.25), S * u(.055, .1), t))
    bt.R.shuffle(J); N = len(J)
    for i, (x, y, a, L, t) in enumerate(J):
        x, y = min(max(x, S * .1), S * .9), max(y, S * .1); leaf(d, x, y, a, L, L * u(.24, .34), ink(LEAF[int(bt.R.integers(6))], .5 + .62 * i / N), u(-.15, .15))
    return im
def pine(S):
    """cành thông: chùm kim xoè dọc cành ngang"""
    im = Image.new('RGBA', (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(im); J = []
    for (x1, y1) in ((.94, .5), (.8, .24), (.82, .76), (.55, .14), (.56, .86)):
        x0, y0 = (0, .5) if x1 > .9 else (.16, .5); d.line([(x0 * S, y0 * S), (x1 * S, y1 * S)], fill=(74, 56, 42, 255), width=int(S * .012))
        for t in np.linspace(.12, 1, 11): J.append((S * (x0 + (x1 - x0) * t), S * (y0 + (y1 - y0) * t), math.atan2(y1 - y0, x1 - x0)))
    bt.R.shuffle(J)
    for i, (x, y, a) in enumerate(J):
        for k in range(34): b = a + u(-1.5, 1.5); L = S * u(.07, .125); g = .5 + .7 * i / len(J) + u(-.1, .1); d.line([(x, y), (x + math.cos(b) * L, y + math.sin(b) * L)], fill=ink((88, 116, 74) if k % 3 else (118, 140, 86), g) + (255,), width=max(2, int(S * .0045)))
    return im
def frond(S):
    """tàu cọ nằm ngang: gân giữa, lá chét rủ"""
    im = Image.new('RGBA', (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(im); Q = [(S * t, S * (.42 + .16 * t * t)) for t in np.linspace(0, .97, 50)]
    for i in range(3, 50):
        t = i / 49; L = S * .36 * math.sin(math.pi * min(1, .16 + t * .86)) ** .7 + S * .03; col = ink(LEAF[i % 6], .72 + .35 * t)
        for sg in (-1, 1): leaf(d, *Q[i], sg * (1.15 - .6 * t) + .18, L * (1 if sg > 0 else .84), S * .0125, col if sg < 0 else ink(col, .82), .12)
    d.line(Q, fill=(128, 118, 66, 255), width=int(S * .012)); return im
def tuft(S):
    """khóm cỏ dại: lá dài toả từ gốc; màu nhạt để nhuộm được xanh, vàng bằng màu đỉnh"""
    im = Image.new('RGBA', (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(im); n = 120
    for i in range(n):
        x = S * (.5 + u(-.24, .24)); a = -math.pi / 2 + (x / S - .5) * 2.4 + u(-.3, .3); leaf(d, x, S * .995, a, S * u(.4, .9) * (1 - .35 * abs(a + math.pi / 2)), S * u(.007, .014), ink([(188, 192, 128), (168, 178, 116), (206, 194, 134), (150, 164, 108)][i % 4], .5 + .6 * i / n), u(-.22, .22))
    return im
def bark(h, w):
    """vỏ cây nứt dọc theo u, nằm ở dải trên cùng của ô tàu cọ"""
    g = noise(h, w, 24, 4, 3, 31); c = np.clip((np.abs(noise(h, w, 10, 5, 4, 32) - .5)) / .09, 0, 1); k = (.5 + .5 * c) * (.72 + .5 * g); return Image.fromarray(np.uint8((np.array([150, 128, 104.]) * k[..., None]).clip(0, 255))).convert('RGBA')
if __name__ == '__main__':
    os.makedirs(TEX, exist_ok=True); trim().save(TEX + '/SceneTrimN.png'); B = 1024; at = Image.new('RGBA', (2 * B, 2 * B), (0, 0, 0, 0))
    for f, p in ((clump, (0, 0)), (pine, (B, 0)), (frond, (0, B)), (tuft, (B, B))): at.paste(f(B), p)
    at.paste(bark(190, B), (0, B))
    t = bleed(at.resize((B, B), Image.LANCZOS)); t.save(TEX + '/TreeLeaf.png'); pack(t, 'TexTree', (512, 512))
