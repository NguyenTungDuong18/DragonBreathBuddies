"""Vẽ ảnh cho rừng tre -> art/bamboo/tex/*.png và bản dự phòng nhúng -> src/shared/MeshData/Tex*.luau.  Chạy: python art/bamboo/paint_tex.py
BambooAtlas 1024 + BambooAtlasN: MỘT ảnh cho cả cụm tre (có ColorMap thì Roblox bỏ màu đỉnh, nên mọi sẫm nhạt nằm trong ảnh). Ô tính theo điểm ảnh:
  nửa trái là các cột lặp khít theo chiều dọc (hai lóng tre): x 0-128 vỏ sáng, 128-256 vỏ khuất nắng, 256-352 gốc sẫm phủ rêu; 352-512 đá (trên) và đá rêu (dưới)
  nửa phải: y 0-288 cành lá ngoài nắng, 288-576 cành lá trong bóng; dưới cùng x 512-704 chùm lá rủ, 704-896 dương xỉ, 896-1024 bẹ khô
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

def leaf_h(d, x, y, ang, L, W, z, curl):
    """hình chiếc lá đó trên ảnh độ cao, tô phẳng mức z"""
    c, s = math.cos(ang), math.sin(ang); up = []; dn = []
    for i in range(13): t = i / 12; w = W * (math.sin(math.pi * min(1, t * .985 + .015) ** .55)) ** .9 * (1 - t ** 5); b = curl * L * t * t; px = t * L; up.append((x + px * c - (b - w) * s, y + px * s + (b - w) * c)); dn.append((x + px * c - (b + w) * s, y + px * s + (b + w) * c))
    d.polygon(up + dn[::-1], fill=z)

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
    """lá dương xỉ: cuống giữa, mỗi bên 17 lá chét thon tách rời nhau, mép lá chét xẻ răng cưa"""
    im = Image.new('RGBA', (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(im); N = 17
    P = lambda t: (S * (.5 + .035 * math.sin(t * 2.4)), S * (.995 - .965 * t))
    for i in range(N):
        t = .1 + .86 * (i / N) ** .92; L = S * .4 * math.sin(math.pi * min(1, .16 + t * .82)) ** .85 * (1 - .15 * t); x, y = P(t); gap = S * .86 / N
        for sg in (-1, 1):
            a = -math.pi / 2 + sg * (1.28 - .5 * t + u(-.05, .05)); L1 = L * u(.88, 1.06); W = min(gap * .43, L1 * .16); col = ink(GREEN[int(R.integers(1, 6))], .66 + .36 * t); n = 11; ax = []; up = []; dn = []
            for k in range(n + 1):
                q = k / n; droop = S * .05 * q * q * (L1 / (S * .4)); ax.append((x + math.cos(a) * L1 * q, y + math.sin(a) * L1 * q + droop))
            nx, ny = -math.sin(a), math.cos(a)
            for k in range(n):                                                                      # mỗi đoạn một răng nhọn chĩa về phía ngọn
                q = k / n; w = W * (1 - q) ** .7 * (.55 if k == 0 else 1); (x0, y0), (x1, y1) = ax[k], ax[k + 1]; tx, ty = x0 + (x1 - x0) * .85, y0 + (y1 - y0) * .85; bx, by = x0 + (x1 - x0) * .12, y0 + (y1 - y0) * .12
                for lst, s2 in ((up, 1), (dn, -1)): lst += [(bx + nx * s2 * w * .38, by + ny * s2 * w * .38), (tx + nx * s2 * w, ty + ny * s2 * w)]
            d.polygon(up + [ax[-1]] + ax[::-1], fill=ink(col, 1.1) + (255,)); d.polygon(dn + [ax[-1]] + ax[::-1], fill=ink(col, .84) + (255,)); d.line(ax, fill=ink(col, 1.35) + (255,), width=max(1, int(S * .0025)))
    d.line([P(k / 40) for k in range(41)], fill=(112, 102, 58, 255), width=int(S * .009)); return im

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
    below = np.clip(1 - (f - .025) / .1, 0, 1) * (f > .025) * (.55 + .45 * fib); c = c * (1 - .34 * below[..., None]) + np.array([226, 232, 210.]) * .34 * below[..., None]   # phấn trắng dưới mắt
    im = Image.fromarray(np.uint8(c.clip(0, 255))); dr = ImageDraw.Draw(im, 'RGBA'); hs = Image.new('L', (W, H), 0); dh = ImageDraw.Draw(hs)
    for i in range(70):                                                                                                                   # vết xước dọc
        x, yy, L2 = u(0, W), u(0, H), u(20, 150); q = [(x + u(-3, 3), yy), (x + u(-6, 6), yy + L2)]; dr.line(q, fill=(96, 86, 54, int(u(60, 150))), width=int(u(1, 3))); dh.line(q, fill=int(u(90, 220)), width=2)
    c = np.asarray(im).astype(float)
    line = np.exp(-(d / .0075) ** 2); lip = np.exp(-((np.abs(f - .985)) / .012) ** 2) + np.exp(-((f - .017) / .01) ** 2)
    c = c * (1 - .8 * line[..., None]) + np.array([58, 48, 34.]) * .8 * line[..., None]; c = c * (1 - .45 * lip[..., None]) + np.array([214, 206, 160.]) * .45 * lip[..., None]
    h = .5 * fib + 1.2 * lip - 1.6 * line + .35 * spot - np.asarray(hs) / 255 * .7
    return c, h

def floor(S=1024):
    a = noise(S, S, 5, 5, 6, 11); b = noise(S, S, 40, 40, 3, 12); soil = np.array([116, 94, 70.]) * (.55 + .6 * a)[..., None] * (.75 + .5 * b)[..., None]
    moss = np.clip((noise(S, S, 4, 4, 5, 13) - .55) * 5, 0, 1)[..., None]; soil = soil * (1 - moss * .8) + np.array([104, 124, 62.]) * (.7 + .5 * b)[..., None] * moss * .8
    big = Image.fromarray(np.uint8(soil.clip(0, 255))).convert('RGBA'); K = 2; hh = Image.new('F', (S * K, S * K), 0.0); dc = ImageDraw.Draw(big); dh = ImageDraw.Draw(hh)
    for i in range(1300):
        k = i / 1300; x, y, an, L, W, cu = u(0, S), u(0, S), u(0, 6.283), S * u(.04, .085), S * u(.005, .0095), u(-.25, .25); col = ink(DRY[int(R.integers(len(DRY)))], .52 + .42 * k)
        for ox in (-S, 0, S):
            for oy in (-S, 0, S):
                if -100 < x + ox < S + 100 and -100 < y + oy < S + 100:
                    leaf(dc, x + ox, y + oy, an, L, W, col, cu)
                    for r in range(5): f = 1 - r * .2; leaf_h(dh, (x + ox) * K, (y + oy) * K, an, L * K, W * K * f, .7 * k + .75 * math.sqrt(1 - f * f + .02), cu)       # cùng chiếc lá, vồng dần vào gân giữa
    h = np.asarray(hh.resize((S, S), Image.BOX)); h = nd.gaussian_filter(h + a * 1.4 + b * .5, .9, mode='wrap'); return big.convert('RGB'), normal(h, 1.5)

def shaft(W=256, H=512):
    x = np.linspace(-1, 1, W)[None]; y = np.linspace(0, 1, H)[:, None]; st = noise(1, W, 1, 14, 3, 21)
    a = np.exp(-(x / .42) ** 2) * (.45 + .55 * st) * np.clip(y / .12, 0, 1) * np.clip((1 - y) / .45, 0, 1); a = np.where(np.abs(x) > .97, 0, a)
    im = np.full((H, W, 4), 255, np.uint8); im[..., 3] = (a * 255).clip(0, 255); return Image.fromarray(im)

def fall():
    S = 1024; im = Image.new('RGBA', (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    for i in range(4): cx, cy = (i % 2 + .5) * S / 2, (i // 2 + .5) * S / 2; a = [.5, 2.0, -.7, 1.2][i]; L = S * .36; leaf(d, cx - math.cos(a) * L / 2, cy - math.sin(a) * L / 2, a, L, S * [.03, .02, .035, .012][i], [GREEN[7], DRY[2], GREEN[3], DRY[0]][i], [.15, -.2, .25, .1][i])
    return bleed(im.resize((256, 256), Image.LANCZOS))

def rock(W=160, H=512, moss=0.0, seed=31):
    """đá xám lạnh có thớ, khe nứt sẫm; moss: phần phủ rêu 0..1"""
    a = noise(H, W, 6, 2, 6, seed); b = noise(H, W, 40, 14, 3, seed + 1); c = noise(H, W, 9, 3, 4, seed + 2); crack = np.exp(-((c - .5) / .018) ** 2) * (a > .35)
    lay = .5 + .5 * np.sin((np.linspace(0, 1, H)[:, None] * 26 + a * 9) * math.pi); h = .9 * a + .35 * b + .18 * lay - 1.1 * crack
    col = np.array([122, 128, 122.]) * (.5 + .62 * a)[..., None] * (.8 + .34 * b)[..., None] * (1 - .62 * crack)[..., None] * (.92 + .12 * lay)[..., None]
    if moss:
        m = np.clip((noise(H, W, 7, 3, 5, seed + 3) - (1 - moss)) * 4, 0, 1)[..., None]; t = noise(H, W, 90, 30, 2, seed + 4)
        col = col * (1 - m) + np.array([92, 116, 52.]) * (.45 + .8 * t)[..., None] * m; h = h * (1 - m[..., 0]) + (.55 + .6 * t) * m[..., 0]
    return col, h

def husk(W=128, H=448):
    """bẹ tre khô: sợi dọc nâu vàng, đốm sẫm, chân sậm, mép trên bạc"""
    fib = noise(H, W, 3, 48, 2, 41); spot = noise(H, W, 14, 7, 4, 42); y = np.linspace(0, 1, H)[:, None]
    col = np.array([168, 134, 88.]) * (.55 + .6 * fib)[..., None] * (.62 + .5 * spot)[..., None]; dark = np.clip((spot - .62) * 6, 0, 1)[..., None] * .55
    return (col * (1 - dark) + np.array([62, 44, 34.]) * dark) * (.55 + .6 * (1 - y))[..., None], fib + .4 * spot

def atlas():
    B = 1024; out = Image.new('RGBA', (B, B), (0, 0, 0, 0)); hh = np.full((B, B), .5)
    rgb = lambda c: Image.fromarray(np.uint8(np.clip(c, 0, 255))).convert('RGBA')
    col, h = bark(); g = noise(B, 512, 8, 6, 5, 51)[..., None]; f = noise(B, 512, 60, 40, 2, 52)[..., None]
    shade = col * np.array([.56, .66, .6]) * (.8 + .3 * g)                                                                  # khuất nắng: sẫm, ngả lam
    m = np.clip((g - .38) * 4, 0, 1) * .85; foot = shade * .78 * (1 - m) + np.array([72, 94, 42.]) * (.4 + .85 * f) * m           # gốc: rêu bò lên
    hm = h * (1 - m[..., 0]) + (.5 + 1.3 * f[..., 0]) * m[..., 0]
    for c, q, x, w in ((col * np.array([.96, 1, .9]), h, 0, 128), (shade, h, 128, 128), (foot, hm, 256, 96)):
        out.paste(rgb(c).resize((w, B), Image.LANCZOS), (x, 0)); hh[:, x:x + w] = np.asarray(Image.fromarray(q.astype(np.float32)).resize((w, B), Image.BOX))
    for k, (moss, y) in enumerate(((.12, 0), (.62, 512))): c, q = rock(moss=moss, seed=31 + 7 * k); out.paste(rgb(c), (352, y)); hh[y:y + 512, 352:512] = q
    c, q = husk(); out.paste(rgb(c), (896, 576)); hh[576:, 896:] = q
    for im, k, box in ((spray(1024, True), (1, 1, .94), (512, 0, 512, 288)), (spray(1024, True), (.42, .54, .5), (512, 288, 512, 288)), (spray(1024, False), (.74, .82, .72), (512, 576, 192, 448)), (fern(1024), (.84, .92, .74), (704, 576, 192, 448))):
        a = np.asarray(im).astype(float).copy(); a[..., :3] *= k; ys, xs = np.nonzero(a[..., 3] > 40); im = Image.fromarray(np.uint8(a.clip(0, 255)))
        if box[2] == 512: im = im.crop((0, int(ys.min()), 1024, int(ys.max()) + 1))                                        # bỏ phần trống trên dưới, gốc cành vẫn ở mép trái
        x, y, w, t = box; out.paste(im.resize((w - 4, t - 4), Image.LANCZOS), (x + 2, y + 2))
    n = np.asarray(normal(nd.gaussian_filter(hh, .7), 2.2)).copy(); n[:, 512:896] = n[:576, 896:] = (128, 128, 255)
    for x in (0, 128, 256, 352, 512): n[:, max(0, x - 1):x + 1] = (128, 128, 255)
    return bleed(out), Image.fromarray(n)

def pack(im, name, size, T=64):
    """bản nhúng: mỗi ô vuông T điểm một bảng 15 màu + 1 ô trong suốt, 4 bit mỗi điểm"""
    a = np.asarray(im.convert('RGBA').resize(size, Image.LANCZOS)); W, H = size; ix = np.full((H, W), 15, np.uint8); pal = ''
    for y in range(0, H, T):
        for x in range(0, W, T):
            t = a[y:y + T, x:x + T]; solid = t[..., 3] >= 110; c = t[..., :3][solid] if solid.any() else np.zeros((1, 3), np.uint8)
            q = Image.fromarray(c[None]).quantize(15, dither=Image.Dither.NONE); pal += bytes((q.getpalette() + [0] * 45)[:45]).hex()
            if solid.any(): ix[y:y + T, x:x + T][solid] = np.asarray(q)[0]
    ix = ix.reshape(-1); b = (ix[0::2] | (ix[1::2] << 4)).astype(np.uint8)
    open(os.path.join(DATA, name + '.luau'), 'w', newline='\n', encoding='utf8').write('-- Tự sinh bởi art/bamboo/paint_tex.py, đừng sửa tay\nreturn {w=%d,h=%d,tile=%d,pal="%s",px="%s"}\n' % (W, H, T, pal, base64.b64encode(b.tobytes()).decode()))

if __name__ == '__main__':
    os.makedirs(TEX, exist_ok=True); a, n = atlas(); a.save(TEX + '/BambooAtlas.png'); n.save(TEX + '/BambooAtlasN.png'); pack(a, 'TexBamboo', (1024, 1024)); pack(n, 'TexBambooN', (512, 512))
    f, n = floor(); f.save(TEX + '/ForestFloor.png'); n.save(TEX + '/ForestFloorN.png'); shaft().save(TEX + '/LightShaft.png'); fall().save(TEX + '/LeafFall.png')
