"""Mesh của chuồng 5 cấp và sảnh Trống Đồng -> src/shared/MeshData/Yard*.luau.  Chạy: blender -b --python art/yard/build_yard.py -- [Tên ...]
Tọa độ Roblox (x phải, y lên). Chuồng: gốc ở tâm đảo, +Z là phía cổng, cùng số với WorldLayout.NestPlan. Bản "Far" gộp cả nhà và cổng."""
import math, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, '..', 'world'))
import kit, arch
from kit import M, V3, unit, lerp, curve, rnd, rotY, export
from arch import *
GOLD = [(255, 212, 112), (250, 174, 58), (204, 110, 40)]           # vàng ấm: vàng chanh trong Roblox ngả xanh
TILE_GOLD = [(255, 184, 62), (238, 150, 42), (190, 94, 34)]       # hoàng lưu ly, chỉ cấp 5
BAMB = [(214, 214, 122), (172, 184, 92), (118, 140, 70)]
DARKW = [(176, 116, 70), (132, 84, 54), (88, 56, 42)]
PI2 = math.pi * 2
def ring(n, ph=0.0): return [V3(math.sin((i + ph) / n * PI2), 0, math.cos((i + ph) / n * PI2)) for i in range(n)]
def lotus(m, c, r, h, n=10, cols=PINK, ph=0.0, lean=.35, w=None):
    """Một vành cánh sen dựng, ôm quanh trục tại c"""
    c = np.asarray(c, float)
    for o in ring(n, ph): m.blade(c + o * r * .8, c + o * r * (1 + lean) + V3(0, h, 0), w or r * 3.3 / n, r * .1, [cols[2], cols[1], cols[0]], side=np.cross(o, (0, 1, 0)), bend=o * r * .22, n=3)
def both(m, pts, z, thick, face_, side):
    """Phù điêu hai mặt, tâm dày tại z"""
    m.plate(pts, thick / 2, face_, side, o=(0, 0, z)); m.plate([(-x, y) for x, y in pts], thick / 2, face_, side, o=(0, 0, z), ex=(-1, 0, 0))
def swirl(cx, cy, r, s=1, turns=1.3, n=8, w=.3):
    """Vân mây cuộn: dải xoắn ốc 2D"""
    a = np.linspace(0, turns * PI2, n); R = r * (1 - .78 * a / a[-1]); W = r * w * (1 - .6 * a / a[-1])
    out = [(cx + s * math.cos(t) * q, cy + math.sin(t) * q) for t, q in zip(a, R)]; inn = [(cx + s * math.cos(t) * (q - k), cy + math.sin(t) * (q - k)) for t, q, k in zip(a, R, W)]
    return out + inn[::-1]
def disk(cx, cy, r, n): return [(cx + math.cos(a) * r, cy + math.sin(a) * r) for a in np.linspace(0, PI2, n + 1)[:-1]]
def roof_at(m, x, y, z, *a, **kw):
    """Mái có mặt trong: gấp đôi các mặt ngói, nhìn từ dưới lên không bị thủng"""
    k = M(); arch.roof(k, *a, **kw)
    for f, c in list(zip(k.F, k.C)):
        p, q, t = (k.V[i] for i in f[:3]); n = np.cross(q - p, t - p)
        if n[1] > .8: k.add([k.V[i] - V3(0, .12, 0) for i in f[::-1]], [tuple(range(len(f)))], RED[2] if kw.get('tile') not in (THATCH, TILE_OLD) else WOOD[2], False)
    m.join(k, t=(x, y, z))
def box(m, x, y, z, w, h, d, col, ch=0.0): block(m, (x, y, z), (w, h, d), col, ch, 1, bottom=True)

# ================= SẢNH: đôi cột đình nối bằng xà chạm mây =================
PX, PH = 12.35, 21.0                                                # nửa khoảng cách hai cột, cao độ đầu cột
def column_big(m, x, s):
    """Cột lim sơn son thếp vàng: chân tảng cánh sen, thân to dần xuống chân, rồng vàng cuốn hai vòng rưỡi, đấu củng ba lớp"""
    k = M(); block(k, (0, 0, 0), (5.4, .7, 5.4), stone_cols(), .2); lathe_open(k, [(2.7, .7), (2.75, 1.0), (2.2, 1.5)], 12, lambda i, j: STONE[1] if i else STONE[0])
    lotus(k, (0, .7, 0), 2.15, 1.45, 12, [STONE[2], STONE[1], (246, 246, 238)], lean=.2, w=.62)
    rad = lambda y: 1.42 + .58 * (1 - y / PH) ** 1.6
    ys = [1.4, 2.6, 3.1, 6, 10, 14, 17.6, 18.1, 19.6, PH]; gold = {1, 6, 8}
    lathe_open(k, [(rad(y) + (.12 if i in (1, 2, 6, 7, 8, 9) else 0), y) for i, y in enumerate(ys)], 12, lambda i, j: GILT if i in gold else RED[2] if i in (0, 7) else RED[0] if j % 6 in (1, 2) else RED[1])
    # rồng: đuôi ở chân cột, đầu rướn ra phía mặt trống (+Z)
    turns, n = 2.3, 34; P = []; a1 = -s * .55
    for i in range(n):
        t = i / (n - 1); a = a1 + s * (1 - t) * turns * PI2; y = 3.6 + 12.6 * t + .3 * math.sin(t * 19); r = rad(y) + .6 + .12 * math.sin(t * 19); P.append((math.sin(a) * r, y, math.cos(a) * r))
    d = V3(math.sin(a1), 0, math.cos(a1)); e = V3(-s * math.cos(a1), 0, s * math.sin(a1)); q = V3(*P[-1])
    P += [q + e * .9 + d * .6 + V3(0, .7, 0), q + e * 1.1 + d * 1.7 + V3(0, .9, 0), q + e * .7 + d * 2.7 + V3(0, .4, 0)]
    P = [np.asarray(p, float) for p in P]
    dragon(k, P, .82, cols=GOLD, crest=JADE, eye=WHITE, pearl=False, detail=1, n=6)
    for t in (.36, .72):                                            # chân quắp thân cột
        b = P[int(t * n)]; o = unit(V3(b[0], 0, b[2])); tan = unit(np.cross(V3(0, 1, 0), o)); kn = b + o * .75 + V3(0, .5, 0) + tan * .4; ft = b + tan * 1.5 + V3(0, .1, 0) - o * .15
        k.tube([b, kn, ft], [.34, .28, .2], GOLD[0], 5)
        for c in (-.5, 0, .5): k.blade(ft, ft + tan * .7 + V3(0, c, 0) + o * .1, .13, .12, [GILTD, CREAM], n=2, side=(0, 1, 0))
    # đấu củng ba lớp: đấu vuông loe dần, tay củng cong đỡ dưới xà
    y = PH
    for i, (w, L) in enumerate(((2.9, 5.2), (3.5, 7.0), (4.1, 8.8))):
        c = (JADE[2], RED[1], JADE[2])[i]; arm = lambda f_, j, c=c: GILT if f_ == 't' else c
        block(k, (0, y, 0), (w * .78, .5, w * .78), lambda f_, j, c=c: sh(c, .9), 0, 1, True, True, (w, w)); block(k, (0, y + .5, 0), (L, .5, .8), arm, 0, 1, True, True); block(k, (0, y + .5, 0), (.8, .5, min(L, 5.6)), arm, 0, 1, True, True)
        for g in (-1, 1): block(k, (g * (L / 2 - .35), y + .95, 0), (.7, .35, 1.0), lambda f_, j: GILT, 0, 1, True, True)
        y += 1.0
    m.join(k, t=(x, 0, 0)); return y
def portal():
    m = M()
    for s in (-1, 1): y = column_big(m, s * PX, s)
    box(m, 0, y, 0, 41, 1.9, 1.5, lambda f, j: RED[2] if f != 't' else GILT); box(m, 0, y - .28, 0, 41.6, .3, 1.9, lambda f, j: GILT); box(m, 0, y + 1.9, 0, 41.6, .3, 2.1, lambda f, j: GILT)
    for g in (-1, 1): block(m, (g * 20.9, y - .5, 0), (1.0, 2.9, 1.9), lambda f, j: GILT, .2, 1, True, True)
    for x in (-15.6, -8.4, -3.6, 3.6, 8.4, 15.6):                      # mây chạm thếp vàng trên mặt xà, hai mặt
        s = 1 if x > 0 else -1
        for sx, r, dx in ((1, .74, 0), (-1, .52, -1.35)): both(m, swirl(x + s * dx, y + .95 + (0 if dx == 0 else -.14), r, s * sx), 0, 1.74, GOLD[0], GILTD)
    both(m, disk(0, y + .95, .8, 12), 0, 1.8, GILT, GILTD); both(m, disk(0, y + .95, .42, 8), 0, 2.0, RED[0], RED[2])
    # cửa võng: riềm gỗ chạm rủ dưới xà, sâu nhất sát cột, giữa trống cho rồng bay
    for s in (-1, 1):
        x0 = PX - 1.5; P = [(x0, y - .3), (x0, y - 5.2), (x0 - .8, y - 4.2), (x0 - 1.5, y - 4.4), (x0 - 1.9, y - 3.2), (x0 - 3.0, y - 3.1), (x0 - 3.5, y - 2.1), (x0 - 5.0, y - 1.9), (x0 - 5.8, y - 1.2), (x0 - 8.0, y - 1.0), (x0 - 9.2, y - .3)]
        both(m, [(s * a, b) for a, b in P], 0, .5, GILTD, RED[2])
        for cx, cy, r in ((x0 - 1.0, y - 2.6, .85), (x0 - 2.7, y - 1.7, .8), (x0 - 4.6, y - 1.1, .6)): both(m, swirl(s * cx, cy, r, s), 0, .8, GOLD[0], GILT)
    box(m, 0, y + 2.2, 0, 37, 1.2, 1.3, lambda f, j: RED[2])
    roof_at(m, 0, y + 2.2, 0, 44, 7.4, 3.6, 18.5, curl=.9, lift=1.5, rows=3, colw=2.8, det=0)
    moon_dragons(m, 6.5, y + 6.2, .42)
    return m

# ================= CHÙA TRỨNG =================
def shrine():
    """Đài sen khổng lồ đỡ chùa, mái đao hai tầng, cửa tròn thếp vàng làm hào quang sau quả trứng vàng. Gốc tại mặt sân giữa hồ, +Z ra giữa sân"""
    m = M(); lathe_open(m, [(2.6, 0), (2.5, 3), (2.1, 4.2)], 12, lambda i, j: STONE[j % 2]); SEN = [(255, 232, 238), (255, 186, 208), (238, 128, 164)]
    lotus(m, (0, 3.2, 0), 3.0, 4.2, 10, SEN, ph=.5, lean=1.2, w=1.9); lotus(m, (0, 5.2, 0), 5.2, 6.6, 12, SEN, lean=1.05, w=2.5)
    lathe_open(m, [(2.2, 4), (5.6, 9.4), (6.6, 9.7)], 16, lambda i, j: SEN[1 + j % 2])
    box(m, 0, 9.6, 0, 17, .5, 17, lambda f, j: GILT); box(m, 0, 10.1, 0, 16, .4, 16, lambda f, j: RED[2] if f != 't' else WOOD[0])
    for x in (-6.4, 6.4):
        for z in (-6.4, 6.4): column(m, x, z, 10.5, 9.4, .72, 8)
    for x in (-6.4, 6.4): box(m, x, 18.6, 0, .9, 1.1, 14.4, lambda f, j: RED[2])
    for z in (-6.4, 6.4): box(m, 0, 18.6, z, 14.4, 1.1, .9, lambda f, j: RED[2]); box(m, 0, 18.3, z, 14.6, .3, 1.1, lambda f, j: GILT)
    for a, b in (((-7.6, -7.6), (-7.6, 7.6)), ((7.6, -7.6), (7.6, 7.6)), ((-7.6, -7.6), (7.6, -7.6)), ((-7.6, 7.6), (-2.9, 7.6)), ((2.9, 7.6), (7.6, 7.6))):
        railing(m, [V3(a[0], 10.5, a[1]), V3(b[0], 10.5, b[1])], 1.9, 5, 1.3)
    # vách sau: nền son, cửa tròn vàng có tia như mặt trống
    face(m, [(-6.2, 10.5, -5.9), (6.2, 10.5, -5.9), (6.2, 18.6, -5.9), (-6.2, 18.6, -5.9)], RED[1], (0, 0, 1)); face(m, [(-6.2, 10.5, -6.1), (6.2, 10.5, -6.1), (6.2, 18.6, -6.1), (-6.2, 18.6, -6.1)], RED[2], (0, 0, -1))
    for n_, z in (((0, 0, 1), -5.85), ((0, 0, -1), -6.15)): round_window(m, (0, 14.7, z), 3.7, n_, hole=(255, 244, 206), nsp=14)
    for s in (-1, 1): both(m, [(s * x, y) for x, y in ((5.6, 18.5), (5.6, 14.6), (4.9, 15.6), (4.3, 15.7), (4.0, 16.8), (2.6, 17.1), (1.6, 17.8), (0, 18.0), (0, 18.5))], 6.4, .4, GILT, GILTD)
    roof_at(m, 0, 19.6, 0, 25, 25, 5.2, 7.4, curl=.9, lift=1.7, rows=4, ridge=False, det=0)
    box(m, 0, 23.2, 0, 11.4, 2.6, 11.4, lambda f, j: CREAM if f != 't' else CREAMD)
    for g in (-1, 1):
        for x in (-5.4, -1.9, 1.9, 5.4): box(m, x, 23.2, g * 5.7, .55, 2.6, .3, lambda f, j: RED[1]); box(m, g * 5.7, 23.2, x, .3, 2.6, .55, lambda f, j: RED[1])
    roof_at(m, 0, 25.6, 0, 17.5, 17.5, 6.2, 3.2, curl=1.0, lift=1.5, rows=4, det=1); moon_dragons(m, 3.4, 32.2, .4)
    for s in (-1, 1): m.tube([(s * 2.9, 12.6, 7.8), (s * 2.9, 2.6, 19.6)], .24, RED[1], 5); m.lathe([(.5, 0), (.5, 3), (.7, 3.2), (.05, 4.2)], 6, GILT, c=(s * 2.9, 0, 19.7))
    return m
def egg_stand(cols, deep, h=4.4):
    """Bệ trống đồng nhỏ và quả trứng có vành hoa văn; cols = (sáng, vừa, tối)"""
    m = M()
    lathe_open(m, [(2.4, 0), (2.45, .5), (1.75, 1.0), (1.55, 1.7), (2.05, 2.3), (2.25, 2.5), (2.25, 2.7)], 14, lambda i, j: [cols[1], cols[2], cols[1], cols[1], cols[0], cols[2]][i] if (j % 2 or i != 2) else cols[2])
    y = 2.7; lotus(m, (0, y, 0), 1.25, .95, 9, lean=.35, w=.5)
    pr = [(math.sin(t * math.pi) ** .85 * h * .37 * (1.12 - .24 * t), y + .25 + h * t) for t in np.linspace(.03, 1, 13)]; pr[-1] = (.03, pr[-1][1])
    def col(i, j):
        if i in (5, 7): return cols[2]
        if i == 6: return cols[0] if j % 2 else deep
        return cols[0] if (j % 14) in (1, 2, 3, 4) and i > 4 else cols[1] if i > 2 else cols[2]
    lathe_open(m, pr, 14, col); return m

# ================= CHUỒNG =================
FL = 1.4                                                             # mặt sàn nhà
def cane(m, a, b, r=.32, col=BAMB, nd=5):
    """Cây tre có đốt"""
    a, b = np.asarray(a, float), np.asarray(b, float); P = []; R = []
    for i in range(nd * 2 + 1): P.append(lerp(a, b, i / (nd * 2))); R.append(r * (1.16 if i % 2 == 0 else .94))
    m.tube(P, R, lambda i, j: col[0] if (j in (1, 2)) else col[1] if i % 2 else col[2], 5)
def tie(m, c, r=.5): c = np.asarray(c, float); m.lathe([(r, -.22), (r * 1.1, 0), (r, .22)], 6, (222, 178, 108), c=c)
def thatch(m, w, d, h, rl, y0, seed=0):
    """Mái tranh dày: lớp lá xếp, mép tua rua, nóc bó rơm"""
    roof_at(m, 0, y0, 0, w, d, h, rl, curl=.28, lift=.5, tile=THATCH, rows=5, colw=1.3, lip=.42, horns=False, ridge=False, edge=THATCH[1], hipcol=THATCH[0], seed=seed, det=0)
    for e in range(4):
        L = w if e % 2 == 0 else d; D = d if e % 2 == 0 else w; R = rotY(e * math.pi / 2); n = int(L / 1.5)
        for i in range(n):
            x = -L / 2 + (i + .5) * L / n; j = rnd(seed, e, i); p = R @ V3(x, 0, D / 2 - .3) + V3(0, y0 + .5, 0); o = R @ V3(0, 0, 1)
            m.blade(p, p + o * .7 + V3((j - .5) * .5, -1.5 - .5 * j, 0), .85, .16, [THATCH[1], THATCH[i % 2]], side=R @ V3(1, 0, 0), n=2)
    yt = y0 + h; m.tube([V3(x, yt + .15 + .35 * (abs(x) / (rl + 1)) ** 2, 0) for x in np.linspace(-rl - 1, rl + 1, 9)], [.5, .75, .8, .8, .85, .8, .8, .75, .5], lambda i, j: THATCH[(i + j) % 2], 6)
    for x in np.linspace(-rl, rl, 4): m.tube([(x - .7, yt - .7, .9), (x, yt + 1.0, 0), (x + .7, yt - .7, -.9)], .13, BAMB[2], 4); m.tube([(x + .7, yt - .7, .9), (x, yt + 1.0, 0), (x - .7, yt - .7, -.9)], .13, BAMB[1], 4)
def jar(m, x, y, z, s=1.0, col=((206, 120, 80), (166, 86, 60), (120, 60, 48))): lathe_open(m, [(s * .55, y), (s * .95, y + s * .7), (s * .9, y + s * 1.3), (s * .5, y + s * 1.7), (s * .62, y + s * 1.9)], 8, lambda i, j: col[0] if j in (1, 2) else col[1] if i < 3 else col[2], (x, 0, z))
def lamp(m, x, y, z, s=1.0, col=RED): m.lathe([(.25 * s, y - 2.1 * s), (.75 * s, y - 1.7 * s), (.9 * s, y - 1.1 * s), (.7 * s, y - .5 * s), (.25 * s, y - .2 * s)], 8, lambda i, j: (255, 214, 120) if i in (1, 2) and j % 2 else col[0], c=(x, 0, z)); m.blade((x, y - 2.0 * s, z), (x, y - 3.0 * s, z), .14 * s, .14 * s, [GILT], n=2)
ZC, EAVE = -2.0, 13.0                                                # tâm nhà theo z; cao độ mép mái
def house_posts(): return [(x, z) for z in (5.6, -9.6) for x in (-9.6, -4.9, 4.9, 9.6)] + [(-9.6, -2), (9.6, -2)]
def base_floor(m, cols, wood):
    block(m, (0, -.6, ZC), (23.4, 1.5, 19.4), stone_cols(cols), .2); block(m, (0, .9, ZC), (22, .5, 18), lambda f, j: cols[1] if f != 't' else wood[1], .08)
    for i in range(11): x = -10.6 + i * 1.93; face(m, [(x, FL + .02, -10.7), (x + 1.78, FL + .02, -10.7), (x + 1.78, FL + .02, 6.7), (x, FL + .02, 6.7)], wood[i % 2], (0, 1, 0))
    steps(m, (0, 0, 9.4), 10, 2.3, FL, 2, cols, toward=(0, 0, -1))
def house1(m):
    base_floor(m, LIME, [(222, 180, 118), (198, 152, 96)])
    for x, z in house_posts():
        for dx, dz in ((0, 0), (.42, .1), (.1, .42)): cane(m, (x + dx, FL - .3, z + dz), (x + dx, EAVE + .4, z + dz), .34, nd=4)
        tie(m, (x + .15, 4.4, z + .15), .66); tie(m, (x + .15, 11.2, z + .15), .66)
    for z in (5.6, -9.6): cane(m, (-11.4, 12.3, z), (11.4, 12.3, z), .4, nd=7); cane(m, (-10.6, 11.6, z + .3), (10.6, 11.6, z + .3), .26, nd=7)
    for x in (-9.6, 9.6): cane(m, (x, 12.7, -11.4), (x, 12.7, 7.4), .38, nd=6)
    for i in range(10):                                                # phên nan sau, xen màu
        x = -9.2 + i * 1.84
        for r in range(4):
            y = FL + r * 2.4; q = lambda z: [(x, y, z), (x + 1.84, y, z), (x + 1.84, y + 2.4, z), (x, y + 2.4, z)]
            face(m, q(-9.5), (THATCH[0], (226, 190, 110))[(i + r) % 2], (0, 0, 1)); face(m, q(-9.6), THATCH[1 + (i + r) % 2], (0, 0, -1))
    for s in (-1, 1):
        for y in (2.4, 4.0): cane(m, (s * 9.7, y, -9.4), (s * 9.7, y, 5.4), .2, nd=5)
        for i in range(8): z = -8.6 + i * 1.9; cane(m, (s * 9.7, FL, z), (s * 9.7, 4.3, z), .13, nd=1)
        cane(m, (s * 9.6, 8.6, 5.7), (s * 6.4, 12.2, 5.7), .2, nd=2); lamp(m, s * 7.2, 11.6, 6.2, 1.15, [(255, 150, 80)] * 3)
        for i in range(5): x = s * (.6 + i * 1.0); m.sheet([(x - .4, 12.2, 5.95), (x + .4, 12.2, 5.95), (x, 10.6 + .2 * (i % 2), 5.95)], (RED[0], GILT, JADE[1], CREAM, RED[0])[i])      # dây cờ đuôi nheo
    k = M(); thatch(k, 28.5, 24.5, 9.2, 5.2, 0, 3); m.join(k, t=(0, EAVE, ZC))
    jar(m, -8.4, FL, 4.2, 1.15); jar(m, -6.6, FL, 4.6, .8); jar(m, 8.3, FL, 4.4, 1.0)
    for x, y, z, a in ((8.0, 1.05, -7.8, .3), (5.6, 1.05, -8.2, .1), (6.8, 2.9, -8.0, .2)): k = M(); k.lathe([(1.1, -1), (1.15, 0), (1.1, 1)], 9, lambda i, j: THATCH[j % 2]); m.join(k, R=rotY(a) @ rotZ(math.pi / 2), t=(x, FL + y, z))          # cuộn rơm
def rails(m, cols, h=2.0):
    for s in (-1, 1): railing(m, [V3(s * 9.8, FL, -9.2), V3(s * 9.8, FL, 5.2)], h, 7.2, 1.25, cols=[cols[1], cols[0]], rail=cols, post=cols)
def backwall(m, wall, frame, win):
    for z, n in ((-9.4, 1), (-9.7, -1)): face(m, [(-9.4, FL, z), (9.4, FL, z), (9.4, EAVE - 1, z), (-9.4, EAVE - 1, z)], wall, (0, 0, n))
    for x in (-7.2, 0, 7.2):
        if win == 'round': round_window(m, (x, 6.6, -9.35), 2.0 if x else 2.7, (0, 0, 1), ring=frame, hole=(255, 236, 188)); round_window(m, (x, 6.6, -9.75), 2.0, (0, 0, -1), ring=frame)
        else: door(m, (x, FL, -9.35), (1, 0, 0), (0, 0, 1), 4.0, 8.4, 2, DARKW)
def house2(m):
    base_floor(m, LIME, [WOOD[0], (192, 140, 88)])
    for x, z in house_posts(): column(m, x, z, FL, EAVE - FL, .72, 8, DARKW, LIME, gild=False)
    for z in (5.6, -9.6): box(m, 0, 11.6, z, 22.4, 1.1, .8, lambda f, j: DARKW[1] if f != 't' else DARKW[0]); box(m, 0, 10.2, z, 20, .5, .5, lambda f, j: DARKW[2])
    for x in (-9.6, 9.6): box(m, x, 11.9, ZC, .8, 1.0, 18.6, lambda f, j: DARKW[1])
    for x in (-9.6, -4.9, 4.9, 9.6): bracket(m, (x, 10.4, 6.2), (x, 12.6, 9.2), .4, .4, DARKW, DARKW[0])
    backwall(m, WOOD[0], DARKW[1], 'door'); rails(m, DARKW)
    for s in (-1, 1): lamp(m, s * 7.2, 11.4, 6.2, 1.2)
    roof_at(m, 0, EAVE, ZC, 28.5, 24.5, 8.4, 5.6, curl=.6, lift=1.6, tile=TILE_OLD, rows=5, hipcol=CREAMD, edge=DARKW[0], det=0, moss=.05)
def house3(m, lift=2.6, tile=TILE, orn=False):
    base_floor(m, STONE, [WOOD[0], (206, 128, 88)])
    for x, z in house_posts(): column(m, x, z, FL, EAVE - FL, .82, 8, RED, STONE)
    for z in (5.6, -9.6): box(m, 0, 11.5, z, 22.6, 1.3, .9, lambda f, j: RED[2]); box(m, 0, 11.2, z, 22.8, .3, 1.1, lambda f, j: GILT); box(m, 0, 12.8, z, 22.8, .25, 1.1, lambda f, j: GILT)
    for x in (-9.6, 9.6): box(m, x, 11.6, ZC, .9, 1.2, 18.6, lambda f, j: RED[2])
    for x in (-9.6, -4.9, 4.9, 9.6): bracket(m, (x, 10.2, 6.2), (x, 12.7, 9.6), .5, .45, RED)
    for s in (-1, 1):                                                # riềm chạm giữa các cột
        both(m, [(s * a, b) for a, b in ((4.2, 11.3), (4.2, 8.8), (3.5, 9.6), (3.0, 9.5), (2.6, 10.3), (1.4, 10.4), (.8, 10.9), (0, 10.9), (0, 11.3))], 5.6, .4, GILT, GILTD)
        both(m, [(s * a, b) for a, b in ((5.6, 11.3), (5.6, 9.4), (6.4, 10.4), (8.1, 10.4), (8.9, 9.4), (8.9, 11.3))], 5.6, .4, JADE[1], JADE[2])
    for x in (-4, 0, 4): both(m, swirl(x, 12.15, .5, 1 if x >= 0 else -1), 5.6, 1.1, GOLD[0], GILTD)
    backwall(m, CREAM, GILT, 'round'); rails(m, RED)
    if tile: roof_at(m, 0, EAVE, ZC, 29.5, 25.5, 9.2, 5.8, curl=1.0, lift=lift, tile=tile, rows=5, det=1, orn=orn, dragon_r=.55)
def stair_dragons(m, cols, r=.5):
    """Thềm rồng: hai rồng bò dọc hai bên bậc, đầu ngóc ở chân thềm"""
    for s in (-1, 1): dragon(m, curve([(s * 5.7, FL + .5, 5.6), (s * 5.7, FL + 1.5, 6.9), (s * 5.7, FL + .7, 8.2), (s * 5.7, 1.2, 9.6), (s * 5.9, 1.4, 10.8), (s * 6.1, 2.9, 11.6), (s * 6.2, 3.7, 12.8)], 18), r, cols=cols, crest=JADE, eye=WHITE, pearl=False, detail=1, n=6)
def house4(m):
    house3(m, orn=True, lift=3.0, tile=TILE_JADE); stair_dragons(m, STONE)
    for x in (-8.2, -2.6, 2.6, 8.2): lamp(m, x, 11.0, 7.4, 1.25)
def house5(m):
    house3(m, tile=None); stair_dragons(m, GOLD, .55)
    for x in (-8.2, 8.2): lamp(m, x, 11.0, 7.6, 1.5)
    roof_at(m, 0, EAVE, ZC, 30.5, 26.5, 6.4, 8.6, curl=1.05, lift=3.0, tile=TILE_GOLD, rows=4, ridge=False, det=0, colw=3.2)
    block(m, (0, 17.6, ZC), (15.6, 4.6, 11.4), lambda f, j: CREAM)
    for x in (-7.4, -2.6, 2.6, 7.4):
        for z in (ZC - 5.7, ZC + 5.7): box(m, x, 17.6, z, .8, 4.6, .5, lambda f, j: RED[1])
    for x in (-5, 5): round_window(m, (x, 20.0, ZC + 5.85), 1.35, (0, 0, 1), hole=(255, 226, 140))
    round_window(m, (0, 20.0, ZC + 5.85), 1.9, (0, 0, 1), hole=(255, 236, 170), nsp=12); box(m, 0, 21.8, ZC, 16.2, .6, 12, lambda f, j: GILT)
    roof_at(m, 0, 22.2, ZC, 23, 18.5, 7.4, 5.4, curl=1.25, lift=3.2, tile=TILE_GOLD, rows=4, det=1, orn=True, dragon_r=.8, colw=3.0)
HOUSES = [house1, house2, house3, house4, house5]
def house(n): m = M(); HOUSES[n - 1](m); return m

# cổng: dựng quanh gốc, lúc xuất dời ra z = NestPlan.GateZ (33) để tính khoảng cách cùng gốc với nhà, ô giữa rộng 14 cao 13; biển tên (server) ở y = 14.9
def gate1():
    m = M()
    for s in (-1, 1):
        for dx, dz in ((0, 0), (.8, 0), (.4, .7), (.4, -.7)): cane(m, (s * (7.6 + dx), -.4, dz), (s * (7.6 + dx), 17.0, dz), .42, nd=5)
        for y in (3, 9.5, 13): m.lathe([(1.05, y - .3), (1.15, y), (1.05, y + .3)], 8, (222, 178, 108), c=(s * 8, 0, 0))
        cane(m, (s * 7.4, 9.8, 0), (s * 3.8, 13.3, 0), .26, nd=2); lamp(m, s * 10.3, 12.6, 0, 1.3, [(255, 150, 80)] * 3); lathe_open(m, [(1.9, -.2), (1.7, .5), (1.4, .7)], 8, lambda i, j: LIME[j % 2], (s * 8, 0, 0))
    for y in (13.7, 16.2): cane(m, (-11, y, 0), (11, y, 0), .42, nd=7)
    k = M(); thatch(k, 22, 6.4, 4.0, 7.6, 0, 9); m.join(k, t=(0, 17.0, 0)); return m
def gate2():
    m = M()
    for s in (-1, 1):
        column(m, s * 8, 0, 0, 17, .95, 8, DARKW, LIME, gild=False); bracket(m, (s * 7.6, 10.4, 0), (s * 4.4, 13.3, 0), .4, .45, DARKW, DARKW[0]); lamp(m, s * 10.4, 12.8, 0, 1.3)
    box(m, 0, 13.4, 0, 22.4, .9, 1.1, lambda f, j: DARKW[1] if f != 't' else DARKW[0]); box(m, 0, 16.0, 0, 21, .8, 1.0, lambda f, j: DARKW[1])
    for x in (-6.2, 6.2): box(m, x, 14.3, 0, .6, 1.7, .6, lambda f, j: DARKW[2])
    roof_at(m, 0, 16.8, 0, 23, 7.4, 3.8, 8.0, tile=TILE_OLD, rows=3, curl=.6, lift=1.0, det=0, hipcol=CREAMD, edge=DARKW[0]); return m
def gate3(tile=TILE, gold=False):
    """Tam quan nhỏ: ô giữa cao, hai ô bên thấp có mái riêng"""
    m = M(); top = 17.0
    for s in (-1, 1):
        column(m, s * 8, 0, 0, top, 1.05, 8, RED, STONE); column(m, s * 14.2, 0, 0, 10.6, .8, 8, RED, STONE); lotus(m, (s * 8, 0, 0), 1.35, 1.1, 8, [STONE[2], STONE[1], WHITE], lean=.25, w=.6)
        box(m, s * 11.4, 9.4, 0, 7.6, .9, .9, lambda f, j: RED[2]); box(m, s * 11.4, 9.15, 0, 7.8, .25, 1.1, lambda f, j: GILT)
        roof_at(m, s * 12.0, 10.6, 0, 9.4, 6.0, 2.7, 2.2, curl=.95, lift=1.0, rows=2, tile=tile, det=0)
        both(m, [(s * a, b) for a, b in ((6.9, 13.4), (6.9, 10.4), (6.1, 11.5), (5.5, 11.4), (4.9, 12.5), (3.2, 12.6), (2.4, 13.4))], 0, .5, GILT, GILTD)
        both(m, swirl(s * 7.0, 14.9, .6, s), 0, 1.3, GOLD[0], GILTD)
    box(m, 0, 13.4, 0, 18.4, .5, 1.2, lambda f, j: GILT); box(m, 0, 15.9, 0, 18.4, 1.1, 1.1, lambda f, j: RED[2]); box(m, 0, 17.0, 0, 18.8, .3, 1.5, lambda f, j: GILT)
    roof_at(m, 0, 17.4, 0, 23.5, 8.2, 4.4, 7.6, tile=tile, rows=3, curl=1.05, lift=1.6, det=1 if gold else 0)
    if gold: moon_dragons(m, 5.6, 22.2, .5)
    return m
def far(n):
    """Bản xa: cùng dáng mái, màu và cờ quạt lớn, bỏ chi tiết nhỏ; gộp nhà và cổng"""
    m = M(); k = n - 1; tile = [THATCH, TILE_OLD, TILE, TILE_JADE, TILE_GOLD][k]; pc = [BAMB[1], DARKW[1], RED[1], RED[1], RED[1]][k]; tr = [BAMB[2], DARKW[1], RED[2], RED[2], RED[2]][k]
    kw = dict(tile=tile, det=0, soffit=False, lip=.3, **([dict(curl=.28, lift=.5, horns=False, hipcol=THATCH[0], edge=THATCH[1]), dict(curl=.6, hipcol=CREAMD, edge=DARKW[0])] + [dict(curl=1.0)] * 3)[k])
    box(m, 0, 0, ZC, 23, FL, 19, lambda f, j: (LIME if n < 3 else STONE)[1] if f != 't' else WOOD[0])
    for x, z in house_posts(): block(m, (x, FL, z), (1.4, EAVE - FL, 1.4), lambda f, j: pc, 0, 1, False)
    box(m, 0, 11.4, 5.6, 22, 1.5, .8, lambda f, j: tr)
    for z, c, o in ((-9.4, [THATCH[1], WOOD[1], CREAM, CREAM, CREAM][k], 1), (-9.5, [THATCH[2], WOOD[2], CREAMD, CREAMD, CREAMD][k], -1)): face(m, [(-9.4, FL, z), (9.4, FL, z), (9.4, EAVE, z), (-9.4, EAVE, z)], c, (0, 0, o))
    if n < 5: roof_at(m, 0, EAVE, ZC, 29, 25, 9, 5.7, rows=4, colw=2.8, **kw)
    else: roof_at(m, 0, EAVE, ZC, 30.5, 26.5, 6.4, 8.6, rows=3, colw=3.4, ridge=False, **kw); block(m, (0, 17.6, ZC), (15.6, 4.6, 11.4), lambda f, j: CREAM); roof_at(m, 0, 22.2, ZC, 23, 18.5, 7.4, 5.4, rows=3, colw=3.2, **kw)
    if n >= 4: m.blob((0, (EAVE + 9.9 if n < 5 else 30.6), ZC), (1.0, 1.3, .8), (RED[0], RED[0], GILT), 1, 0, 6, 2)
    g = M()
    for s in (-1, 1):
        block(g, (s * 8, 0, 0), (1.9, 17, 1.9), lambda f, j: pc, 0, 1, False)
        if n >= 3: block(g, (s * 14.2, 0, 0), (1.4, 10.6, 1.4), lambda f, j: pc, 0, 1, False); roof_at(g, s * 12, 10.6, 0, 9.4, 6, 2.7, 2.2, rows=2, colw=3, **kw)
    box(g, 0, 13.4, 0, 18, 3.4, 1, lambda f, j: tr); roof_at(g, 0, 17.2, 0, 23, 7.8, 4.2, 7.8, rows=2, colw=3, **kw)
    m.join(g, t=(0, 0, 33)); return m

# ================= ĐỒ TRONG SÂN =================
ROCK = [(134, 136, 128), (108, 112, 110), (78, 84, 88)]           # đá vôi quanh đảo, trầm hơn STONE
def isle():
    """Mép đảo: vành đá vôi lớn, khóm cây tụ hai bên sau nhà, hai cột cờ; chừa lối cổng"""
    m = M()
    for i in range(13):
        a = (i + .5 + .5 * (rnd(i, 8) - .5)) / 13 * PI2
        if abs((a + math.pi) % PI2 - math.pi) < .24: continue
        s = 6.2 + 3.6 * rnd(i, 4); o = V3(math.sin(a), 0, math.cos(a)); m.blob(o * 40.6 + V3(0, -3.4 + 1.2 * rnd(i, 9), 0), (s, 3.6 + 2.6 * rnd(i, 5), s * .8), ROCK, i, .2, 9, 4)
        if o[2] < .25: m.blob(o * 38.0 + V3(0, .9, 0), (3.2, 2.2, 2.6), LEAF, i + 3, .16, 7, 3); m.blob(o * 37.2 + V3(2.4 * o[2], .6, -2.4 * o[0]), (2.2, 1.6, 2.0), LEAF, i + 9, .16, 6, 3); grass(m, [o * 36, o * 36.6 + V3(1.4, 0, 0)], 1.7, i)
    for s in (-1, 1):                                              # cột cờ; lụa do NestDress treo ở x = 12,7, y = 16
        m.lathe([(.8, 0), (.7, .7), (.34, .9), (.26, 16.8), (.5, 17), (.5, 17.5), (.04, 18.4)], 8, lambda i, j: STONE[1] if i < 2 else WOOD[2] if i == 2 else GILTD, c=(s * 10.6, 0, 36.2)); m.tube([(s * 10.6, 16.1, 36.2), (s * 14.7, 16.1, 36.2)], .16, WOOD[2], 6)
    return m
def isle_path():
    """Lối lát đá từ cổng vào và nửa vành sân trước nhà; chỉ dựng khi ở gần"""
    m = M()
    slab = lambda x, z, w, d, c: block(m, (x, -.1, z), (w, .26 + .05 * rnd(x, z), d), lambda f, j: ROCK[c] if f == 't' else ROCK[2], .05)
    for r in range(12):                                             # lối chính rộng ba tấm so le
        z = 31.5 - r * 2.0; e = (r % 2) * .8
        for x, w in ((-3.3 + e * .5, 2.6 + e), (-.1 + e, 3.0 - e * .4), (3.2 + e * .3, 2.8 - e)): slab(x, z, w - .12, 1.86, int(rnd(r, x, 5) * 2.4))
    for i in range(22):                                             # nửa vành sân trước nhà
        a = -1.35 + i / 21 * 2.7
        for r in (13.2, 15.4):
            x, z = math.sin(a) * r, 1.5 + math.cos(a) * r
            if abs(x) > 5.2: k = M(); block(k, (0, -.1, 0), (r * 2.7 / 21 - .14, .3, 2.0), lambda f, j: ROCK[(i + int(r)) % 2] if f == 't' else ROCK[2]); m.join(k, rotY(a), (x, 0, z))
    return m
def pedestal():
    """Bệ khoe: trống đồng thấp bán kính 10 cao 1,6, mặt có ngôi sao và vành chim"""
    m = M(); B = [(255, 214, 140), (226, 168, 96), (168, 108, 66)]; n = 28
    lathe_open(m, [(10, -.2), (10, .35), (9.3, .75), (9.5, 1.3), (9.9, 1.5), (9.8, 1.6)], n, lambda i, j: [B[2], B[1], B[0] if j % 2 else B[1], B[2], B[0]][i], caps=False)
    p = lambda r, t, y=1.66: V3(math.sin(t) * r, y, math.cos(t) * r)
    R = [9.8, 9.0, 8.6, 6.4, 6.0, 3.8]; Q = [B[0], B[2], B[1], B[2], B[1]]
    for i in range(5):
        for j in range(n): a, b = j / n * PI2, (j + 1) / n * PI2; face(m, [p(R[i], a, 1.6), p(R[i], b, 1.6), p(R[i + 1], b, 1.6), p(R[i + 1], a, 1.6)], Q[i], (0, 1, 0))
    face(m, [p(3.8, j / n * PI2, 1.6) for j in range(n)], B[2], (0, 1, 0))
    for i in range(12):
        a = i / 12 * PI2; face(m, [p(1.0, a - .26), p(3.6, a), p(1.0, a + .26), p(.1, a)], B[0], (0, 1, 0))
        face(m, [p(6.7, a - .1), p(7.4, a + .02), p(8.4, a + .16), p(7.3, a + .12)], B[2], (0, 1, 0)); face(m, [p(6.9, a - .02), p(7.3, a + .1), p(6.7, a + .2)], B[2], (0, 1, 0)); face(m, [p(4.2, a), p(4.9, a - .1), p(5.6, a), p(4.9, a + .1)], B[0], (0, 1, 0))
    return m
def nest():
    """Ổ ấp: đài sen đá thấp, rơm tròn, đệm lụa; vòng sáng hệ là khối của server"""
    m = M(); S = [(255, 226, 142), (236, 192, 104), (196, 146, 76)]
    lathe_open(m, [(2.5, 0), (2.5, .35), (2.1, .55)], 14, lambda i, j: STONE[j % 2], caps=False); lotus(m, (0, .1, 0), 2.1, .9, 12, [STONE[2], STONE[1], WHITE], lean=.22, w=.6)
    for i in range(18): a = i / 18 * PI2; r = 1.65; p = V3(math.sin(a) * r, 1.0 + .22 * rnd(i, 2), math.cos(a) * r); t = V3(math.cos(a), .25 * (rnd(i, 3) - .5), -math.sin(a)); m.blade(p - t * .85, p + t * .95, .42, .34, [S[i % 3], S[(i + 1) % 3]], bend=(0, .25, 0), side=(math.sin(a), .4, math.cos(a)), n=3)
    m.lathe([(1.5, .5), (1.4, .95), (.05, .85)], 12, lambda i, j: RED[j % 2]); return m
def wall_board(cols=RED, tile=TILE, trim=GILT):
    """Tường thành tích kiểu cuốn thư, mặt trước +Z: ô chính giữa trống cho bảng chữ, sáu ô huy hiệu"""
    m = M(); block(m, (0, 0, 0), (11, .8, 2.6), stone_cols(), .15); block(m, (0, .8, 0), (10, 7.2, 1.0), lambda f, j: CREAM if f in 'fb' else CREAMD)
    for y in (.8, 7.6): box(m, 0, y, 0, 10.6, .5, 1.4, lambda f, j: cols[2])
    for s in (-1, 1): m.lathe([(.8, 0), (.85, 8.8), (1.0, 9.0), (.7, 9.4)], 8, lambda i, j: cols[j % 2] if i == 0 else trim, c=(s * 5.4, 0, 0)); both(m, swirl(s * 6.8, 2.0, 1.1, s), 0, .8, STONE[0], STONE[2]); lotus(m, (s * 5.4, 9.3, 0), .5, .9, 6, w=.32)
    box(m, 0, 3.9, 0, 9.0, 3.4, 1.16, lambda f, j: cols[1]); box(m, 0, 4.1, 0, 8.6, 3.0, 1.24, lambda f, j: (92, 30, 36))
    for i in range(6): x = -3.75 + i * 1.5; both(m, disk(x, 2.4, .58, 10), 0, 1.2, GILTD, BRZ); both(m, disk(x, 2.4, .4, 8), 0, 1.3, CREAMD, GILTD)
    roof_at(m, 0, 9.0, 0, 13.6, 4.2, 2.4, 4.6, curl=1, lift=.9, rows=2, tile=tile, det=0); return m
def forge():
    """Lò rèn: lò gạch có họng lửa, đe, chum nước, mái ngói nhỏ. Mặt trước +Z"""
    m = M(); block(m, (0, 0, 0), (9.6, .5, 8.4), stone_cols(LIME), .15); IRON = (120, 128, 146)
    for x in (-4.1, 4.1):
        for z in (-3.5, 3.5): column(m, x, z, .5, 7.6, .38, 6, DARKW, LIME, gild=False)
    block(m, (0, .5, -1.8), (5.4, 3.4, 3.4), lambda f, j: BRICK[1] if f in 'fb' else BRICK[2], .2, 1, taper=(4.6, 2.8)); block(m, (0, 3.9, -2.0), (2.0, 7.4, 1.8), lambda f, j: BRICK[0] if f == 'f' else BRICK[2], .1, 1, taper=(1.6, 1.4))
    face(m, [(-1.2, .8, 0), (1.2, .8, 0), (1.0, 2.6, -.18), (0, 3.2, -.24), (-1.0, 2.6, -.18)], (70, 34, 34), (0, 0, 1))
    for x, h in ((-.6, 1.1), (0, 1.7), (.6, 1.2)): m.blade((x, .8, .12), (x, .8 + h, .16), .45, .12, [(255, 122, 47), GILT, (255, 241, 184)], n=2)
    block(m, (2.6, .5, 1.9), (1.0, 1.2, 1.0), lambda f, j: WOOD[2]); block(m, (2.6, 1.7, 1.9), (2.2, .6, .9), lambda f, j: IRON, .08); m.blade((3.6, 2.0, 1.9), (4.8, 2.2, 1.9), .34, .25, [IRON], n=2)
    jar(m, -2.9, .5, 2.0, 1.1); roof_at(m, 0, 8.1, 0, 12, 10.6, 3.4, 2.8, curl=.6, lift=.9, tile=TILE_OLD, rows=2, det=0, hipcol=CREAMD); return m
def herb():
    """Vườn nguyên liệu: ba luống bờ tre, hoa sáng"""
    m = M(); G = (150, 110, 78)
    for i, x in enumerate((-3.6, 0, 3.6)):
        block(m, (x, 0, 0), (3, .9, 8.4), lambda f, j: BAMB[1] if f != 't' else G, .12)
        for s in (-1, 1): cane(m, (x + s * 1.5, .8, -4.3), (x + s * 1.5, .8, 4.3), .2, nd=4)
        for k in range(4):
            p = V3(x + .5 * (k % 2 - .5), .9, -3.1 + k * 2.05); C = (PINK, JADE, [(255, 244, 190), GILT, GILTD])[i]
            for o in ring(4, .3 * k): m.blade(p, p + o * 1.0 + V3(0, .8, 0), .3, .06, [LEAF[2], LEAF[0]], side=np.cross(o, (0, 1, 0)), n=2)
            m.tube([p, p + V3(0, 1.4, 0)], .08, LEAF[2], 3); lotus(m, p + V3(0, 1.3, 0), .3, .6, 5, C, lean=1.0, w=.22)
    return m
def statue():
    """Tượng boss Mộc Tinh bằng đá trên bệ vuông: gốc cây già mặt hiền, sừng cành"""
    m = M(); block(m, (0, 0, 0), (6, .8, 6), stone_cols(), .2); block(m, (0, .8, 0), (4.8, 1.8, 4.8), stone_cols(), .2, 1, taper=(4.2, 4.2)); G = STONE
    m.lathe([(2.0, 2.6), (1.5, 4), (1.7, 6), (1.5, 7.6), (.9, 8.6)], 9, lambda i, j: G[(i + j) % 2] if j not in (4, 5) else G[2])
    for o in ring(6, .4): m.tube([o * 1.2 + V3(0, 4, 0), o * 1.9 + V3(0, 3.2, 0), o * 2.4 + V3(0, 2.6, 0)], [.5, .45, .2], G[1], 5)
    for s in (-1, 1):
        m.tube(curve([(s * .7, 8, 0), (s * 1.8, 9.4, 0), (s * 1.6, 10.8, .2), (s * 2.6, 12, 0)], 6), [.4, .36, .3, .24, .16, .05], G[0], 5); m.tube([(s * 1.65, 9.8, .1), (s * 2.8, 10.2, .3)], [.22, .05], G[1], 4); m.blob((s * .62, 6.6, 1.35), .34, (GILT,) * 3, 1, 0, 6, 2)
        m.tube(curve([(s * 1.4, 6.6, 0), (s * 2.6, 5.6, .8), (s * 1.9, 4.6, 1.9)], 5), [.5, .45, .4, .4, .3], G[0], 5)
    m.blade((0, 5.8, 1.5), (0, 3.6, 1.9), .8, .4, [G[1], G[0]], n=3); m.blob((0, 9.0, 0), (1.5, .8, 1.4), JADE, 2, .1, 7, 3); return m
def bridge(sides=(-1, 1)):
    """Một nhịp lan can cầu dài 12 dọc trục Z (ván đi là khối của server): trụ son búp sen, tay vịn, cọc xuống nước"""
    m = M()
    for s in sides:
        x = s * 4.1; m.lathe([(.36, -5), (.36, 3.0), (.5, 3.2), (.42, 3.8), (.03, 4.6)], 5, lambda i, j: RED[j % 2] if i == 0 else GILT, c=(x, 0, -6)); m.tube([(x, 2.7, -6), (x, 2.7, 6)], .2, RED[0], 4); m.tube([(x, 1.5, -6), (x, 1.5, 6)], .13, RED[1], 3)
        for z in (-3, 0, 3): m.tube([(x, 0, z), (x, 2.7, z)], .13, WOOD[1], 3)
    box(m, 0, -.5, -6, 8.6, .4, .7, lambda f, j: WOOD[2]); return m

# ================= SÂN TRỐNG, TAM QUAN, VÒNG BAY =================
TIER = [(0, .64), (5.4, .64), (12, .62), (19.5, .61), (20.3, .41), (27, .41), (34.1, .41), (34.9, .21), (39, .21), (43.1, .21), (43.9, .01), (48.6, .01), (53.1, .01), (53.9, -.19), (57, -.19), (60, -.19), (60.7, -.2), (61.4, -.3), (61.5, -.6)]      # (bán kính, cao độ thế giới) mặt trống; đĩa va chạm của YardBuilder thấp hơn 0,07
def drum_face(n=10):
    """Mặt trống: lưới cực phẳng khoác ảnh DrumFace (art/world/paint_drum.py), u lặp mỗi múi 45 độ; hoa văn nằm hết trong ảnh pháp tuyến"""
    import meshpack, meshzip
    X, N, K, U, T = [], [], [], [], []
    for s in range(8):
        o = len(X)
        for i, (r, y) in enumerate(TIER):
            q, p = TIER[min(i + 1, len(TIER) - 1)], TIER[max(i - 1, 0)]; tilt = min(.6, max(0, (p[1] - q[1]) / max(q[0] - p[0], .1)))
            for j in range(n + 1): a = (s + j / n) * PI2 / 8; d = V3(math.sin(a), 0, -math.cos(a)); X.append(d * r + V3(0, y, 0)); N.append(unit(d * tilt + V3(0, 1, 0))); c = (150, 108, 62) if r < 20 or 34 < r < 44 else (128, 92, 54); K.append([v / 255 for v in c] + [1]); U.append((j / n, min(r / 61.4, .999)))
        for i in range(len(TIER) - 1):
            for j in range(n): a = o + i * (n + 1) + j; b = a + n + 1; T += [(a, b + 1, b)] + ([(a, a + 1, b + 1)] if i else [])
    X = np.array(X, np.float32); T = np.array(T); f = np.cross(X[T[:, 1]] - X[T[:, 0]], X[T[:, 2]] - X[T[:, 0]])[:, 1] < 0; T[f] = T[f][:, ::-1]; Z = np.zeros((len(X), 4), np.uint8)
    body, nv, nt = meshpack._pack(X, np.array(N, np.float32), np.array(K, np.float32), np.array(U, np.float32), Z, Z.astype(np.float32), T.astype(np.int32).reshape(-1), True, False)
    open(os.path.join(kit.OUT, 'YardDrum.luau'), 'w', newline='\n', encoding='utf8').write('-- Tự sinh bởi art/yard/build_yard.py, đừng sửa tay\nreturn {mesh=' + meshzip.squeeze(body) + ',\nskin="DrumFace"}\n'); print('YardDrum', nt)
def plaza():
    """Sân lát quanh trống: vành gạch nung xen vành đá, viên đá mép to có gờ, bốn bậc tròn xuống nước. y = 0 là mặt sân"""
    m = M(); n = 90; R = [(61.4, STONE, 0), (64.4, STONE, 1), (67, BRICK, 0), (71.4, BRICK, 1), (74.6, STONE, 1), (76.6, BRICK, 1), (81, BRICK, 0), (85.4, BRICK, 1), (89.6, STONE, 0), (92, STONE, 1), (96.2, STONE, 0), (99.4, None, 0)]
    p = lambda r, i, y, h=0: V3(math.sin((i + h) / n * PI2) * r, y, math.cos((i + h) / n * PI2) * r)
    for k in range(len(R) - 1):
        r0, cols, c = R[k]; r1 = R[k + 1][0]; h = .5 * (k % 2)
        for i in range(n): face(m, [p(r0, i, 0, h), p(r1, i, 0, h), p(r1, i + 1, 0, h), p(r0, i + 1, 0, h)], sh(cols[c], .86 + .2 * rnd(k, i)), (0, 1, 0))
    prof = [(99.4, 0), (99.4, .22), (100.3, .22), (100.5, 0), (100.5, -.9)]
    for q in range(1, 5): prof += [(100 + q * 2 + .5, -.9 * q), (100 + q * 2 + .5, -.9 * (q + 1) - (3 if q == 4 else 0))]
    for (r0, y0), (r1, y1) in zip(prof, prof[1:]):
        for i in range(n): o = p(1, i, 0, .5); flat_ = abs(y1 - y0) < .01; face(m, [p(r0, i, y0), p(r1, i, y1), p(r1, i + 1, y1), p(r0, i + 1, y0)], sh(STONE[0 if flat_ else 1], .84 + .2 * rnd(int(r0 * 3), i)), (0, 1, 0) if flat_ else o if r1 >= r0 and y0 != 0 or y1 < y0 else -o)
    return m
def flight_ring():
    """Vòng bay: vòng ngọc bích bán kính 10 chia tám đốt, đai đồng cổ có hạt, bốn đốm lửa vàng. Nằm trong mặt XY"""
    m = M(); n = 40; J = [(150, 214, 178), (112, 184, 148), (84, 156, 128)]
    def at(a, r=10.0): return V3(math.cos(a) * r, math.sin(a) * r, 0)
    V, F, C = [], [], []; k = 8
    for i in range(n):
        a = i / n * PI2; w = .62 + .1 * math.cos(a * 8 + math.pi)
        for j in range(k): b = j / k * PI2; V.append(at(a, 10 + math.cos(b) * w) + V3(0, 0, math.sin(b) * w * 1.15))
        for j in range(k): F.append((i * k + j, i * k + (j + 1) % k, (i + 1) % n * k + (j + 1) % k, (i + 1) % n * k + j)); C.append(J[int(rnd(i // 2, j // 2) * 3) % 3])
    m.add(V, F, C)
    for q in range(8):
        a = q / 8 * PI2; t = V3(-math.sin(a), math.cos(a), 0); o = at(a, 1)
        for d, w in ((-.62, .84), (0, 1.02), (.62, .84)): P = [at(a) + t * (d - .22), at(a) + t * (d + .22)]; m.tube(P, w, (206, 142, 58) if w < 1 else (255, 200, 88), 8, (0, 0, 1))
        m.blade(at(a, 11) - t * .1, at(a, 12.7), .8, .5, [GILTD, GILT, GILT], side=t, n=3); m.blade(at(a, 9.2), at(a, 8.3), .4, .35, [GILTD, GILT], side=t, n=2)
    return m
def ring_glow():
    m = M(); n = 32; m.tube([(math.cos(i / n * PI2) * 9.25, math.sin(i / n * PI2) * 9.25, 0) for i in range(n + 1)], .16, (255, 214, 130), 4, (0, 0, 1)); return m
def dragon_pillar():
    """Cột cái Tam quan: cùng khuôn cột rồng ở sảnh, cao 28, bỏ đấu củng"""
    k = M(); column_big(k, 0, 1); m = M(); top = max(i for i, v in enumerate(k.V) if v[1] < PH + .02) + 1
    keep = [(f, c) for f, c in zip(k.F, k.C) if all(k.V[i][1] < PH + .02 for i in f)]; m.V = k.V; m.W = k.W; m.F = [f for f, _ in keep]; m.C = [c for _, c in keep]; return m.warp(lambda v: v * V3(.95, 28 / PH, .95))
def tam_quan():
    """Thân Tam quan: bệ đá có gờ sen, tường vữa cũ cửa sổ tròn, cột quân, xà chạm, trụ biểu, lầu giữa. y = 0 là mặt bệ; mái là WorldGateTop, bốn cột cái là YardDragonPillar"""
    m = M(); block(m, (0, -9, 0), (73.4, 9, 16.4), stone_cols(), 0, 3)
    for y, h, e in ((-1.0, 1.0, 1.0), (-1.7, .5, .3), (-5.0, .8, .9)): block(m, (0, y, 0), (73.4 + e * 2, h, 16.4 + e * 2), stone_cols(), .15, 1, True, True)
    for g in (-1, 1):
        for x0 in (-36.4, 14.4): brick(m, (x0, -4.1, g * 8.24), (1, 0, 0), (0, 1, 0), 22, 2.3, 3.6, 1.15, [STONE[0], STONE[1], LIME[1]], (0, 0, g), seed=g + 3, mortar=STONE[2])
        for i in range(13): x = 15.4 + i * 1.7; [m.blade((q * x, -1.75, g * 8.5), (q * x, -2.7, g * 9.0), .62, .2, [STONE[1], STONE[0]], n=2) for q in (-1, 1)]
    for i in range(18): x = -34 + i * 4; face(m, [(x - 1.94, .03, -8.6), (x + 1.94, .03, -8.6), (x + 1.94, .03, 8.6), (x - 1.94, .03, 8.6)], [BRICK[1], BRICK[0], BRICK[2]][i % 3], (0, 1, 0))
    for s in (-1, 1):
        for z in (-4.4, 4.4): column(m, s * 28, z, 0, 16, 1.25, 10)
        x = s * 18.4; block(m, (x, 0, 0), (4.0, 2.4, 9.8), stone_cols(), .2); block(m, (x, 2.4, 0), (3.3, 12.6, 8.8), lambda f, j: LIME[0] if f in 'lr' else LIME[1], 0, 3); block(m, (x, 14.4, 0), (4.2, .8, 9.8), lambda f, j: GILTD, .1, 1, True, True)
        for g in (-1, 1): box(m, x, 3.4, g * 4.42, 2.3, 10, .16, lambda f, j: RED[2]); box(m, x, 3.8, g * 4.5, 1.7, 9.2, .16, lambda f, j: GILTD); round_window(m, (x + g * 1.7, 9, 0), 2.6, (g, 0, 0), hole=(66, 44, 38), nsp=10)
        cx = s * 23; box(m, cx, 15.0, 0, 15.2, 2.3, 9.6, lambda f, j: RED[2]); box(m, cx, 14.75, 0, 15.6, .3, 10.2, lambda f, j: GILT); box(m, cx, 17.1, 0, 15.6, .35, 10.4, lambda f, j: GILTD)
        for g in (-1, 1): both(m, [(s * a, b) for a, b in ((20.4, 14.8), (20.4, 11.4), (21.2, 12.6), (22.4, 12.9), (23.4, 13.9), (24.4, 12.9), (25.6, 12.6), (26.4, 11.4), (26.4, 14.8))], g * 4.4, .4, GILTD, RED[2]); both(m, swirl(cx, 16.1, .8, s), g * 4.9, .2, GILT, GILTD)
        t = s * 34.4; block(m, (t, 0, 0), (5, .9, 5), stone_cols(), .2); block(m, (t, .9, 0), (4.4, 2.2, 4.4), stone_cols(), .3); block(m, (t, 3.1, 0), (3.2, 22.6, 3.2), lambda f, j: LIME[j % 2], 0, 4)
        for g in (-1, 1): box(m, t, 5, g * 1.62, 2.0, 13.4, .14, lambda f, j: RED[2]); box(m, t + g * 1.62, 5, 0, .14, 13.4, 2.0, lambda f, j: RED[2])
        for y, w, c in ((19.6, 4.2, GILTD), (21.0, 3.7, STONE[1]), (25.4, 4.6, JADE[2]), (26.2, 4.0, JADE[1])): block(m, (t, y, 0), (w, .8, w), lambda f, j, c=c: c, .15, 1, True, True)
        lotus(m, (t, 18.2, 0), 1.9, 1.3, 10, [STONE[2], STONE[1], STONE[0]], lean=.3)
        P = [(13.2, 26), (13.2, 18.6), (12.2, 20.2), (11.2, 20), (10.4, 22), (8.6, 22.2), (7.8, 23.6), (5.6, 23.9), (4.4, 25), (2, 25.2), (0, 26)]; both(m, [(s * a, b) for a, b in P], 0, .7, GILTD, RED[2])
        for a, b, r in ((11.7, 22.4, 1.3), (9.0, 23.6, 1.0), (6.4, 24.6, .8)): both(m, swirl(s * a, b, r, s), 0, 1.1, GOLD[0], GILT)
        for z in (-4.4, 4.4): bracket(m, (s * 14.0, 22.4, z), (s * 10.4, 26, z), .7, .7, RED, GILT)
    box(m, 0, 26, 0, 36, 2.6, 10.6, lambda f, j: RED[2]); box(m, 0, 25.7, 0, 36.6, .4, 11.2, lambda f, j: GILT); box(m, 0, 28.6, 0, 36.6, .4, 11.2, lambda f, j: GILTD)
    block(m, (0, 30.6, 0), (22.6, 10.2, 6.8), lambda f, j: LIME[0] if f in 'fb' else LIME[1], 0, 2)
    for x in (-11.6, -6.4, 6.4, 11.6): box(m, x, 30.6, 0, 1.0, 10.2, 7.6, lambda f, j: RED[1])
    for y in (30.6, 40.2): box(m, 0, y, 0, 24, .7, 7.9, lambda f, j: GILTD)
    for g in (-1, 1):
        for x in (-9, 9):
            box(m, x, 32.6, g * 3.42, 3.8, 6, .14, lambda f, j: (70, 44, 36))
            for q in range(5): box(m, x - 1.5 + q * .75, 32.6, g * 3.5, .2, 6, .2, lambda f, j: WOOD[1])
    return m

def at_gate(fn): return lambda: M().join(fn(), t=(0, 0, 33))
LIST = {
    'YardPlaza': plaza, 'YardTamQuan': tam_quan, 'YardDragonPillar': dragon_pillar, 'YardRing': flight_ring, 'YardRingGlow': ring_glow, 'YardPortal': portal, 'YardShrine': shrine,
    'YardEggBronze': lambda: egg_stand([(255, 196, 120), (214, 138, 78), (150, 88, 56)], (110, 66, 50)), 'YardEggSilver': lambda: egg_stand([(248, 252, 255), (196, 210, 226), (134, 150, 176)], (92, 110, 144)), 'YardEggGold': lambda: egg_stand([(255, 244, 178), (255, 208, 84), (222, 150, 50)], (196, 60, 46), 5.2),
    'YardIsle': isle, 'YardIslePath': isle_path, 'YardPedestal': pedestal, 'YardNest': nest, 'YardWall1': lambda: wall_board(DARKW, TILE_OLD, WOOD[0]), 'YardWall3': wall_board, 'YardForge': forge, 'YardHerb': herb, 'YardStatue': statue, 'YardBridge': bridge, 'YardBridgeSide': lambda: bridge((1,)),
    'YardGate1': at_gate(gate1), 'YardGate2': at_gate(gate2), 'YardGate3': at_gate(gate3), 'YardGate4': at_gate(lambda: gate3(TILE_JADE)), 'YardGate5': at_gate(lambda: gate3(TILE_GOLD, True)),
    **{f'YardHouse{n}': (lambda n=n: house(n)) for n in range(1, 6)}, **{f'YardFar{n}': (lambda n=n: far(n)) for n in range(1, 6)},
}
if __name__ == '__main__':
    want = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
    if not want or 'YardDrum' in want: drum_face()
    for name, fn in LIST.items():
        if want and name not in want: continue
        m = finish(fn(), moss_h=1.4, amount=0 if name in ('YardPlaza', 'YardIsle', 'YardIslePath') else .25, seed=len(name)); t = m.tris(); print('TRIS', name, t); assert t <= 9000 or print("VUOT", name, t); export(m, name, smooth=name == 'YardIsle')
