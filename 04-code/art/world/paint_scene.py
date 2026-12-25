"""Ảnh dùng chung của cảnh ngoài rừng -> art/world/tex/*.png, bản nhỏ nhúng -> src/shared/MeshData/TexTree.luau.  Chạy: python art/world/paint_scene.py
SceneTrimN (pháp tuyến) + SceneTrimR (nhám), 1024; KHÔNG có ảnh màu vì ColorMap xoá hẳn màu đỉnh của mesh. 4 dải ngang, lặp khít theo u; mỗi dải cao 8 stud và lặp mỗi 2 stud nên weather.py dời mặt nào cũng lọt một dải.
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
    y, x = np.mgrid[0:P, 0:W].astype(float); h = np.zeros((P, W)); c = np.ones((P, W)); r = np.random.default_rng(5); row = P // 2; w = 32
    for k in range(2):
        m = y // row == k; xx = (x + k * w / 2) % W; i = (xx // w).astype(int); f = (xx % w) / w * 2 - 1; t = (y % row) / row
        lip = 1 - np.clip((t - (.98 - .3 * f * f)) * 9, 0, 1); bulge = np.sqrt(np.clip(1 - f * f * .92, 0, 1))      # t = 1 là mép dưới viên ngói
        hh = bulge * (.45 + .55 * t) * lip; h[m] = hh[m]; shade = (.42 + .58 * bulge ** .8) * (.62 + .38 * np.clip(t * 2.2, 0, 1)) * (.35 + .65 * lip) * (.82 + .3 * r.random(W // w + 1)[i]); c[m] = shade[m]
    return c * (.86 + .22 * noise(P, W, 8, 128, 2, 3)), h * 5
def band_brick():
    y, x = np.mgrid[0:P, 0:W].astype(float); r = np.random.default_rng(6); row = 16; w = 32; k = (y // row).astype(int); xx = (x + (k % 2) * w / 2) % W; i = (xx // w).astype(int)
    edge = np.minimum(np.minimum(xx % w, w - xx % w), np.minimum(y % row, row - y % row)) + (noise(P, W, 16, 256, 2, 8) - .5) * 2.4; m = np.clip((edge - .9) / 1.6, 0, 1)
    n = noise(P, W, 16, 256, 2, 9); return (.5 + .5 * m) * (.78 + .34 * r.random((4, W // w + 1))[k, i]) * (.84 + .3 * n), m * 2 + n * 1.2
def band_wood():
    g = noise(P, W, 32, 8, 2, 10); f = noise(P, W, 16, 32, 2, 11); y = np.arange(P)[:, None] * np.ones((1, W)); d = np.minimum(y % 32, 32 - y % 32); gap = np.clip(d / 1.5, 0, 1)
    crack = np.clip((noise(P, W, 16, 6, 3, 12) - .74) * 9, 0, 1); return (.7 + .36 * g) * (.9 + .16 * f) * (.74 + .26 * gap) * (1 - .45 * crack), g * 1.6 + gap * .7 - crack * 2
def band_stone():
    a = noise(P, W, 2, 32, 5, 13); b = noise(P, W, 32, 512, 1, 14); c = np.abs(noise(P, W, 1, 16, 5, 15) - .5); crack = np.clip(1 - c / .018, 0, 1); pit = np.clip((noise(P, W, 16, 256, 2, 16) - .7) * 5, 0, 1)
    return (.74 + .34 * a) * (.92 + .14 * b) * (1 - .42 * crack) * (1 - .3 * pit), a * 3 + b * .8 - crack * 2.4 - pit * 2
def trim():
    C, H = zip(*(f() for f in (band_tile, band_brick, band_wood, band_stone))); base = (.62, .86, .7, .84)      # ngói tráng men hơi bóng, gỗ sơn, đá và gạch nhám; khe luôn nhám hơn mặt
    R = [np.clip(b + .55 * (1 - c / c.mean()), .3, 1) for b, c in zip(base, C)]; tile4 = lambda a: np.tile(a, (4, 1))
    return Image.fromarray(np.uint8(np.vstack([tile4(r) for r in R]) * 255)), Image.fromarray(np.vstack([np.asarray(normal(nd.gaussian_filter(tile4(h), .6, mode='wrap'), .85)) for h in H]))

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
    os.makedirs(TEX, exist_ok=True); r, n = trim(); r.save(TEX + '/SceneTrimR.png'); n.save(TEX + '/SceneTrimN.png'); B = 1024; at = Image.new('RGBA', (2 * B, 2 * B), (0, 0, 0, 0))
    for f, p in ((clump, (0, 0)), (pine, (B, 0)), (frond, (0, B)), (tuft, (B, B))): at.paste(f(B), p)
    at.paste(bark(190, B), (0, B))
    t = bleed(at.resize((B, B), Image.LANCZOS)); t.save(TEX + '/TreeLeaf.png'); pack(t, 'TexTree', (512, 512))
