"""Vẽ ảnh cho rừng tre -> art/bamboo/tex/*.png và bản dự phòng nhỏ -> src/shared/MeshData/Tex*.luau.  Chạy: python art/bamboo/paint_tex.py
BambooLeaf 1024: atlas 4 ô (trên trái: cành lá vươn ngang từ mép trái; trên phải: chùm lá rủ từ mép trên; dưới trái: lá dương xỉ mọc từ mép dưới; dưới phải: lá khô rụng nhìn từ trên)
BambooBark 512x1024 + BambooBarkN: vỏ tre lặp khít cả hai chiều, cao hai lóng (mắt tre ở y = 0 và y = 0,5)
ForestFloor 1024 + ForestFloorN: đất ẩm phủ lá mục, lặp khít.  LightShaft 256x512: vệt nắng.  LeafFall 256: 2x2 khung lá rơi."""
import os, math, base64
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage as nd
HERE = os.path.dirname(os.path.abspath(__file__)); TEX = os.path.join(HERE, 'tex'); DATA = os.path.join(HERE, '..', '..', 'src', 'shared', 'MeshData')
R = np.random.default_rng(7)
u = lambda a, b: float(R.uniform(a, b))
mixc = lambda a, b, t: tuple(a[i] + (b[i] - a[i]) * t for i in range(3))
ink = lambda c, k=1: tuple(int(max(0, min(255, x * k))) for x in c)

def noise(h, w, cells_y, cells_x, octaves=4, seed=0):
    """nhiễu lặp khít 0..1"""
    r = np.random.default_rng(seed); out = np.zeros((h, w)); amp = 1; tot = 0
    for o in range(octaves):
        cy, cx = cells_y * 2 ** o, cells_x * 2 ** o
        if cy > h or cx > w: break
        g = r.random((cy, cx)); yy = np.arange(h) * cy / h; xx = np.arange(w) * cx / w
        out += amp * nd.map_coordinates(g, np.meshgrid(yy, xx, indexing='ij'), order=3, mode='grid-wrap'); tot += amp; amp *= .5
    out /= tot; return np.clip((out - out.min()) / (np.ptp(out) + 1e-9), 0, 1)

def leaf(d, x, y, ang, L, W, col, curl=.12):
    """một lá tre: thon, mũi nhọn, gân giữa sáng, nửa dưới sẫm hơn"""
    c, s = math.cos(ang), math.sin(ang); n = 14; up = []; dn = []; mid = []
    for i in range(n + 1):
        t = i / n; w = W * (math.sin(math.pi * min(1, t * .985 + .015) ** .55)) ** .9 * (1 - t ** 5); b = curl * L * t * t
        px, py = t * L, b; mid.append((x + px * c - py * s, y + px * s + py * c))
        up.append((x + px * c - (py - w) * s, y + px * s + (py - w) * c)); dn.append((x + px * c - (py + w) * s, y + px * s + (py + w) * c))
    d.polygon(up + mid[::-1], fill=ink(col, 1.08) + (255,)); d.polygon(dn + mid[::-1], fill=ink(col, .84) + (255,))
    d.line(mid[:-2], fill=ink(col, 1.3) + (255,), width=max(1, int(W * .16)))

GREEN = [(142, 172, 82), (122, 158, 72), (98, 138, 66), (164, 184, 92), (84, 122, 62), (110, 148, 70), (92, 130, 70), (186, 186, 100)]
DRY = [(176, 138, 86), (148, 108, 66), (196, 164, 106), (122, 88, 58), (160, 128, 88), (104, 76, 52)]

def spray(S, side):
    """cành tre: nhánh con mảnh, đầu mỗi nhánh một chùm 4-7 lá xòe như nan quạt và rủ xuống. side: gốc cành ở mép trái, vươn ngang; hoặc mép trên, rủ xuống"""
    im = Image.new('RGBA', (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(im); fans = []; twig = (108, 114, 64, 255)
    def stem(p, a, L, w, bend, n=16):
        P = [p]
        for i in range(n): a += bend / n; P.append((P[-1][0] + math.cos(a) * L / n, P[-1][1] + math.sin(a) * L / n))
        d.line(P, fill=twig, width=max(2, int(w))); return P, a
    mains = [((0, .4), .02, .8, .35), ((.1, .41), -.42, .62, .75), ((.14, .42), .55, .6, .25), ((.02, .4), 1.0, .42, .1)] if side else [((.5, 0), 1.57, .7, 0), ((.5, .01), 1.05, .72, .5), ((.5, .01), 2.1, .72, -.5), ((.5, .06), 1.3, .5, .1), ((.5, .06), 1.85, .5, -.1)]
    for (x, y), a, L, bend in mains:
        P, end = stem((x * S, y * S), a, L * S, S * .006, bend); fans.append((P[-1], end, 1.0))
        for k in range(3, 16, 2):
            sg = 1 if k % 4 == 1 else -1; a1 = a + bend * k / 16 + sg * u(.5, 1.0); Q, e = stem(P[k], a1, S * u(.05, .13), S * .003, u(.1, .5) * (1 if math.cos(a1) > 0 else -1), 5); fans.append((Q[-1], e, u(.7, 1)))
    R.shuffle(fans); N = len(fans)
    for i, (p, a, k) in enumerate(fans):
        a += (math.pi / 2 - a) * .45; n = int(R.integers(4, 8)); spread = u(.9, 1.5); depth = .6 + .46 * i / N; col = GREEN[int(R.integers(len(GREEN)))]
        for j in sorted(range(n), key=lambda _: u(0, 1)):
            b = a + spread * ((j + .5) / n - .5) + u(-.1, .1); L = S * u(.1, .19) * k * (1 - .35 * abs((j + .5) / n - .5)); x, y = p
            for _ in range(8):                                                          # giữ lá trọn trong khung
                if 0 < x + math.cos(b) * L < S * .995 and y + math.sin(b) * L < S * .995: break
                L *= .8
            leaf(d, x, y, b, L, S * u(.008, .0135), ink(mixc(col, GREEN[int(R.integers(len(GREEN)))], .5), depth * u(.9, 1.1)), u(-.12, .22))
    return im

def fern(S):
    im = Image.new('RGBA', (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    P = [(S * (.5 + .05 * math.sin(t / 60 * 2.2)), S * (.995 - .97 * t / 60)) for t in range(61)]
    for i in range(4, 60, 2):
        t = i / 60; L = S * .34 * math.sin(math.pi * min(1, .1 + t * .9) ** .7) ** .9; x, y = P[i]
        for sg in (-1, 1):
            a = (-math.pi / 2) + sg * (1.25 - .45 * t); n = 13; col = ink(GREEN[1 + (i + (sg > 0)) % 4], .72 + .3 * t)
            for k in range(1, n):
                q = k / n; px, py = x + math.cos(a) * L * q, y + math.sin(a) * L * q + S * .03 * q * q; w = S * .0145 * (1 - q * .7)
                for s2 in (-1, 1):
                    b = a + s2 * 1.1; d.polygon([(px - math.cos(a) * w, py - math.sin(a) * w), (px + math.cos(b) * w * 2.1, py + math.sin(b) * w * 2.1), (px + math.cos(a) * w, py + math.sin(a) * w)], fill=ink(col, 1.08 if s2 < 0 else .9) + (255,))
            d.line([(x, y), (x + math.cos(a) * L, y + math.sin(a) * L + S * .03)], fill=ink(col, .8) + (255,), width=max(1, int(S * .004)))
    d.line(P, fill=(104, 96, 54, 255), width=int(S * .011)); return im

def litter(S, n=150, margin=.12):
    im = Image.new('RGBA', (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    for i in range(n):
        r = math.sqrt(u(0, 1)) * .4; a = u(0, 6.283); leaf(d, S * (.5 + r * math.cos(a)), S * (.5 + r * math.sin(a)), u(0, 6.283), S * u(.06, .13), S * u(.007, .013), ink(DRY[int(R.integers(len(DRY)))], .6 + .5 * i / n), u(-.2, .2))
    return im

def bleed(im):
    """tô màu lá ra vùng trong suốt để mép không viền trắng"""
    a = np.asarray(im).copy(); m = a[..., 3] > 40; idx = nd.distance_transform_edt(~m, return_distances=False, return_indices=True); a[..., :3] = a[..., :3][idx[0], idx[1]]; return Image.fromarray(a)

def normal(h, k):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * k; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * k
    n = np.dstack([-gx, gy, np.ones_like(h)]); n /= np.linalg.norm(n, axis=2, keepdims=True); return Image.fromarray(np.uint8(np.round(n * 127 + 127.5).clip(0, 255)))

def bark(W=512, H=1024):
    y = np.linspace(0, 2, H, endpoint=False)[:, None] * np.ones((1, W)); f = y % 1; d = np.minimum(f, 1 - f)      # d: xa mắt tre
    fib = noise(H, W, 4, 128, 2, 1); wide = noise(H, W, 3, 12, 3, 2); spot = noise(H, W, 16, 8, 4, 3); lich = noise(H, W, 10, 5, 5, 4)
    base = np.array([186, 196, 128.]); old = np.array([158, 158, 96.]); c = base + (old - base) * wide[..., None]
    c *= (.86 + .2 * fib)[..., None]; c *= (.9 + .14 * spot)[..., None]
    wear = np.clip((spot - .62) * 4, 0, 1)[..., None] * .5; c = c * (1 - wear) + np.array([176, 150, 96.]) * wear                       # chỗ ngả vàng nâu
    L = np.clip((lich - .7) * 9, 0, 1)[..., None] * .55; c = c * (1 - L) + np.array([206, 212, 186.]) * L                                # địa y trắng xám
    below = np.clip(1 - (f - .025) / .16, 0, 1) * (f > .025) * (.55 + .45 * fib); c = c * (1 - .62 * below[..., None]) + np.array([232, 238, 222.]) * .62 * below[..., None]   # phấn trắng dưới mắt
    im = Image.fromarray(np.uint8(c.clip(0, 255))); dr = ImageDraw.Draw(im, 'RGBA'); hs = Image.new('L', (W, H), 0); dh = ImageDraw.Draw(hs)
    for i in range(70):                                                                                                                   # vết xước dọc
        x, yy, L2 = u(0, W), u(0, H), u(20, 150); q = [(x + u(-3, 3), yy), (x + u(-6, 6), yy + L2)]; dr.line(q, fill=(96, 86, 54, int(u(60, 150))), width=int(u(1, 3))); dh.line(q, fill=int(u(90, 220)), width=2)
    c = np.asarray(im).astype(float)
    line = np.exp(-(d / .0075) ** 2); lip = np.exp(-((np.abs(f - .985)) / .012) ** 2) + np.exp(-((f - .017) / .01) ** 2)
    c = c * (1 - .8 * line[..., None]) + np.array([58, 48, 34.]) * .8 * line[..., None]; c = c * (1 - .45 * lip[..., None]) + np.array([214, 206, 160.]) * .45 * lip[..., None]
    h = .5 * fib + 1.2 * lip - 1.6 * line + .35 * spot - np.asarray(hs) / 255 * .7
    return Image.fromarray(np.uint8(c.clip(0, 255))), normal(nd.gaussian_filter(h, .8, mode='wrap'), 1.6)

def floor(S=1024):
    a = noise(S, S, 5, 5, 6, 11); b = noise(S, S, 40, 40, 3, 12); soil = np.array([116, 94, 70.]) * (.55 + .6 * a)[..., None] * (.75 + .5 * b)[..., None]
    moss = np.clip((noise(S, S, 4, 4, 5, 13) - .55) * 5, 0, 1)[..., None]; soil = soil * (1 - moss * .8) + np.array([104, 124, 62.]) * (.7 + .5 * b)[..., None] * moss * .8
    big = Image.fromarray(np.uint8(soil.clip(0, 255))).convert('RGBA'); hh = Image.new('L', (S, S), 0)
    for i in range(1300):
        k = i / 1300; x, y, an, L, W = u(0, S), u(0, S), u(0, 6.283), S * u(.04, .085), S * u(.005, .0095); col = ink(DRY[int(R.integers(len(DRY)))], .52 + .42 * k); cu = u(-.25, .25)
        for ox in (-S, 0, S):
            for oy in (-S, 0, S):
                if -100 < x + ox < S + 100 and -100 < y + oy < S + 100:
                    leaf(ImageDraw.Draw(big), x + ox, y + oy, an, L, W, col, cu); g = int(60 + 190 * k); ImageDraw.Draw(hh).line([(x + ox, y + oy), (x + ox + math.cos(an) * L, y + oy + math.sin(an) * L)], fill=g, width=int(W * 2))
    h = nd.gaussian_filter(np.asarray(hh).astype(float) / 255 * 2 + a * 2 + b * .6, 1.1, mode='wrap'); return big.convert('RGB'), normal(h, 1.8)

def shaft(W=256, H=512):
    x = np.linspace(-1, 1, W)[None]; y = np.linspace(0, 1, H)[:, None]; st = noise(1, W, 1, 14, 3, 21)
    a = np.exp(-(x / .42) ** 2) * (.45 + .55 * st) * np.clip(y / .12, 0, 1) * np.clip((1 - y) / .45, 0, 1); a = np.where(np.abs(x) > .97, 0, a)
    im = np.full((H, W, 4), 255, np.uint8); im[..., 3] = (a * 255).clip(0, 255); return Image.fromarray(im)

def fall():
    S = 1024; im = Image.new('RGBA', (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    for i in range(4): cx, cy = (i % 2 + .5) * S / 2, (i // 2 + .5) * S / 2; a = [.5, 2.0, -.7, 1.2][i]; L = S * .36; leaf(d, cx - math.cos(a) * L / 2, cy - math.sin(a) * L / 2, a, L, S * [.03, .02, .035, .012][i], [GREEN[7], DRY[2], GREEN[3], DRY[0]][i], [.15, -.2, .25, .1][i])
    return bleed(im.resize((256, 256), Image.LANCZOS))

def pack(im, name, size):
    """bản dự phòng: 15 màu + 1 ô trong suốt, 4 bit mỗi điểm"""
    im = im.convert('RGBA').resize(size, Image.LANCZOS); a = np.asarray(im); q = Image.fromarray(a[..., :3]).quantize(15, dither=Image.Dither.NONE); pal = (q.getpalette() + [0] * 48)[:45]
    ix = np.asarray(q).copy(); ix[a[..., 3] < 110] = 15; ix = ix.reshape(-1); b = (ix[0::2] | (ix[1::2] << 4)).astype(np.uint8)
    open(os.path.join(DATA, name + '.luau'), 'w', newline='\n', encoding='utf8').write('-- Tự sinh bởi art/bamboo/paint_tex.py, đừng sửa tay\nreturn {w=%d,h=%d,pal="%s",px="%s"}\n' % (*size, bytes(pal).hex(), base64.b64encode(b.tobytes()).decode()))

if __name__ == '__main__':
    os.makedirs(TEX, exist_ok=True); B = 1024; at = Image.new('RGBA', (2 * B, 2 * B), (0, 0, 0, 0))
    for im, p in ((spray(B, True), (0, 0)), (spray(B, False), (B, 0)), (fern(B), (0, B)), (litter(B), (B, B))): at.paste(im, p)
    lf = bleed(at.resize((B, B), Image.LANCZOS)); lf.save(TEX + '/BambooLeaf.png'); pack(lf, 'TexLeaf', (512, 512))
    b, n = bark(); b.save(TEX + '/BambooBark.png'); n.save(TEX + '/BambooBarkN.png'); pack(b, 'TexBark', (256, 512))
    f, n = floor(); f.save(TEX + '/ForestFloor.png'); n.save(TEX + '/ForestFloorN.png'); shaft().save(TEX + '/LightShaft.png'); fall().save(TEX + '/LeafFall.png')
