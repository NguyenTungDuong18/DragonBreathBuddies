"""Cú Mộc: ác điểu đẽo từ gỗ mục, lông là dăm tre và lá khô sắc, đĩa mặt là lát cắt thân cây nứt toác."""
import math
import numpy as np
from mobkit import unit, step, noise, rgb, mix, fbm, crack
import sonquai as S

BONES = [('Root', None, (0, 0, 2.0)), ('Body', 'Root', (0, 0, 2.0)), ('Head', 'Body', (0, -.25, 2.6)), ('EarL', 'Head', (-.6, -.4, 3.5)), ('EarR', 'Head', (.6, -.4, 3.5)), ('Beak', 'Head', (0, -1.25, 2.85)),
         ('WingL1', 'Body', (-.6, .1, 2.35)), ('WingL2', 'WingL1', (-1.6, .15, 2.55)), ('WingL3', 'WingL2', (-2.4, .2, 2.6)),
         ('WingR1', 'Body', (.6, .1, 2.35)), ('WingR2', 'WingR1', (1.6, .15, 2.55)), ('WingR3', 'WingR2', (2.4, .2, 2.6)),
         ('Tail1', 'Body', (0, .7, 1.75)), ('Tail2', 'Tail1', (0, 1.4, 1.6)), ('FootL', 'Body', (-.38, -.1, 1.35)), ('FootR', 'Body', (.38, -.1, 1.35)), ('BrowL', 'Head', (-.57, -1.29, 3.37)), ('BrowR', 'Head', (.57, -1.29, 3.37))]
EYES = ((-.39, 3.08), (.41, 3.06)); HC = np.array([0, -.3, 3.02])  # tâm đầu
def socket(x, z):
    o = 0
    for (ex, ez), g in zip(EYES, (-1, 1)):
        u, v = (x - ex) * g, z - ez; a = .42; p, q = u * math.cos(a) + v * math.sin(a), -u * math.sin(a) + v * math.cos(a); o = np.maximum(o, step(1.2, .7, np.sqrt((p / .40) ** 2 + (q / .26) ** 2)))
    return o

def face(c, cap=False):
    """lát cắt thân cây: vòng năm, nứt tỏa từ tâm, vành vỏ cháy"""
    x, z = c.P[:, 0], c.P[:, 2] - 3.0; r = np.hypot(x, z * 1.05); a = np.arctan2(z, x); n = noise(np.cos(a) * 2 + 5, np.sin(a) * 2 + 5, r * 2); ring = np.sin((r + .10 * n) * 46) * .5 + .5; fine = noise(np.cos(a) * 14, np.sin(a) * 14, r * 3); C = mix(rgb('B08C5A'), rgb('F4E0B0'), np.clip(.35 + .5 * ring + .5 * (fine - .5), 0, 1)); h = .016 * ring + .01 * fine
    cr = np.clip(1 - np.abs(((a * 11 / 6.283 + .35 * noise(r * 4, np.floor(a * 11 / 6.283))) % 1) - .5) / (.03 + .10 * r), 0, 1) * step(.35, .6, noise(np.floor(a * 11 / 6.283) * 3.7, 2)) * step(.35, .6, r); C = mix(C, rgb('1D1216'), cr); h = h - .06 * cr
    C = mix(C, rgb('2E1D18'), step(.72, .92, r + .1 * (n - .5))); e = socket(x, c.P[:, 2]); C = mix(C, rgb('34181F'), step(0, .4, e) * .8); C = mix(C, rgb('0A060D'), step(.35, .85, e)); g = step(.55, 1, cr) * step(.7, .45, r); C = mix(C, S.VIOLET, g); return S._finish(c, C, h * (1 - e), g, np.full(len(r), .82), .05)

def build(M):
    bk = S.bark('8E6A48', '5E422C', '2A1A18', moss=.2, glow=.5); W1, W2, W3 = S.splint('D9B980', '7A5836', bars=2.0, tip=.95), S.splint('A67E4E', '6A4730', '2E1C1C', bars=1.7), S.splint('8C7844', '56472C', '2A2018', bars=0, moss=.15); LF = S.leaf()
    lump = lambda t, th, P: 1 + .10 * np.sin(th * 4 + P[..., 2] * 3) + .16 * (noise(P[..., 0] * 2.4, P[..., 1] * 2.4, P[..., 2] * 1.4) - .5)
    M.tube([(0, .34, 1.02), (0, .16, 1.5), (0, .06, 2.1), (0, -.04, 2.7), (0, -.1, 2.95)], [.34, .72, .82, .76, .5], ('hat', (0, 0, 1), [('Body', 2.1), ('Head', 2.8)]), bk, u=14, n=11, up=(0, -1, 0), disp=lump, caps=(True, False), lite=(6, 8))
    # đầu: khúc gỗ mắt, sau gáy tròn, trước là lát cắt
    M.tube([(0, .52, 3.0), (0, .3, 3.05), (0, -.2, 3.04), (0, -.66, 3.02), (0, -.98, 3.0)], [.40, .78, .92, .97, .93], 'Head', bk, u=18, n=9, disp=lump, caps=(True, False), lite=(5, 10))
    # đĩa mặt: lưới tròn lõm dần, hốc mắt khoét sâu
    def dish(t, th, P): return 1 + .05 * np.sin(th * 7) * (t < .15)
    n, u = (15, 30) if not M.lod else (7, 12); rr = np.linspace(1, 0, n) ** .9; th = np.linspace(-np.pi, np.pi, u + 1); R, H = np.meshgrid(rr, th, indexing='ij'); X = np.sin(H) * R * .95; Z = 3.0 + np.cos(H) * R * .93; bev = step(.80, 1, R); Y = -1.07 + .10 * bev + .16 * step(.0, .75, R) - .17 + .42 * socket(X, Z); jag = 1 + .05 * noise(H * 3 + 9, 1) * bev; P = np.stack([X * jag, Y, Z], -1)
    M.grid(P, np.stack([X + 1.05, Z - 3.0 + 1.05], -1), 1 - R, H / np.pi, 'Head', face, 'face', (2.1, 2.1), flip=True, hard=70)
    # vành dăm quanh mặt: như bờm lông dựng, dài ngắn không đều
    rs = np.random.RandomState(8)
    for i in range(34):
        a = 2 * math.pi * i / 34 + rs.uniform(-.07, .07)
        if abs(math.sin(a)) < .22 and math.cos(a) < 0: continue
        d = np.array([math.sin(a), 0, math.cos(a)]); back = i % 2; b = np.array([0, -.94 + .22 * back, 3.0]) + d * (.86 - .04 * back); ln = rs.uniform(.36, .66) * (1.3 if abs(d[0]) > .55 else 1) * (1.35 if back else 1); M.blade([b, b + d * ln * .55 + [0, -.06, 0], b + d * ln + [rs.uniform(-.06, .06), .20, rs.uniform(-.06, .06)]], [.13, .13, .08, 0], 'Head', (W2, W3, bk)[i % 3], (d[0] * .3, -1, d[2] * .3), thick=.05, n=5, m=1, small=i % 3 > 0, jag=.3, chart=('vanh' + str(i % 3)))
    # mày: hai thanh gỗ vỡ chụm xuống mỏ
    for g, b in ((-1, 'BrowL'), (1, 'BrowR')): M.blade([(g * .03, -1.34, 3.08), (g * .36, -1.36, 3.36), (g * .82, -1.14, 3.68), (g * (1.45 if g > 0 else 1.6), -.70, 4.35)], [.14, .24, .24, 0], b, S.husk('5F4128', '39241B', '1D1318', tip=.7, moss=.25), (0, -.8, .6), thick=.15, cup=.1, n=7, m=2, jag=.18, ridge=1.1, lite_n=4)
    # tai: chùm dăm gãy, bên trái cụt
    for g, b, ls in ((-1, 'EarL', (.8, .62, .45)), (1, 'EarR', (1.7, 1.25, .85))):
        for k, ln in enumerate(ls): p = np.array([g * (.52 + .13 * k), -.5 + .13 * k, 3.6 - .1 * k]); d = unit([g * (.35 + .3 * k), .25 * k + .1, 1]); M.blade([p, p + d * ln * .55, p + d * ln + [g * .1, .12, 0]], [.22, .22, 0 if not (g < 0 and k == 0) else .14], b, (W2, W3, W1)[k], (g * .1, -1, .2), thick=.06, cup=.15, n=5, m=1, split=.25 if g < 0 and k == 0 else 0)
    # mỏ: móc gỗ nứt, có mỏ dưới
    bp = S.claw('2B1D1C', '7F6240', '17101A'); M.tube([(0, -1.05, 3.06), (0, -1.42, 2.98), (0, -1.66, 2.74), (0, -1.62, 2.42)], [.25, .22, .13, .0], 'Beak', bp, u=8, n=9, flat=(1.05, .85), caps=(False, False), lite=(5, 5), disp=lambda t, th, P: 1 + .16 * step(.6, 0, np.abs(th)) + .12 * (noise(t * 9, th * 2) - .5)); M.horn([(0, -1.1, 2.72), (0, -1.36, 2.62), (0, -1.46, 2.5)], .13, 'Head', bp, u=6, n=4)
    # yếm: dăm và lá khô xếp lớp, nhọn chúc xuống
    for r, (z, n_, ln) in enumerate(((2.52, 5, .72), (2.12, 6, .72), (1.72, 5, .66))):
        for i in range(n_):
            a = (i - (n_ - 1) / 2) * .42 + rs.uniform(-.06, .06); d = np.array([math.sin(a), -math.cos(a), 0]); b = np.array([0, .08, z]) + d * .74; l = ln * rs.uniform(.85, 1.2); M.blade([b, b + d * .16 - [0, 0, l * .5], b + d * (.15 + .1 * rs.rand()) - [0, 0, l]], [.17, .20, 0], 'Body', (W3, LF, W2, S.husk())[(i * 2 + r) % 4], d + [0, 0, .35], thick=.05, cup=.2, n=5, m=1, jag=.2, chart=f'yem{(i * 2 + r) % 4}', small=(i + r) % 3 == 2)
    # lưng: gai dăm dựng dọc sống lưng, nấm, dây ác mộng
    for i, (z, y, ln) in enumerate(((3.45, .5, .5), (2.85, .75, .62), (2.35, .82, .66), (1.9, .8, .5))): M.blade([(0, y - .15, z), (.05, y + ln * .5, z + .10), (-.04, y + ln, z + .42)], [.16, .14, 0], 'Head' if i < 1 else 'Body', W2, (1, 0, 0), thick=.07, n=5, m=1)
    for a, z, r in ((2.5, 2.5, .24), (2.75, 2.25, .17)):
        d = np.array([math.sin(a), -math.cos(a), 0]); c = np.array([0, .05, z]) + d * .86; M.tube([c - [0, 0, .05], c, c + [0, 0, .06], c + [0, 0, .1]], [r * .4, r, r * .75, 0], 'Body', S.shroom, u=8, n=5, caps=(False, False), small=True, hard=70, chart='nam')
    P = [np.array([math.sin(a) * .9, .06 - math.cos(a) * .9, 1.45 + .32 * k / 14 * 3 + .06 * math.sin(k)]) for k, a in enumerate(np.linspace(.9, 6.2, 15))]; M.tube(P, [.01, .05, .05, .06, .05, .01], ('hat', (0, 0, 1), [('Body', 2.1), ('Head', 2.8)]), S.cord(.6), u=4, n=15, caps=(False, False), lite=(7, 3))
    # cánh
    rt = S.root(moss=.3)
    for sx, L in ((-1, 'L'), (1, 'R')):
        wb = ('hat', (sx, 0, 0), [(f'Wing{L}1', .6), (f'Wing{L}2', 1.6), (f'Wing{L}3', 2.4)]); gn = lambda t, th, P: 1 + .22 * (noise(P[..., 0] * 4, P[..., 1] * 5, P[..., 2] * 5) - .5) + .14 * np.sin(th * 3 + t * 9)
        M.tube([(sx * .45, .1, 2.35), (sx * 1.1, .05, 2.62), (sx * 1.6, .1, 2.55), (sx * 2.4, .14, 2.64), (sx * 3.0, .42, 2.6)], [.28, .20, .19, .13, .02], wb, bk, u=8, n=12, disp=gn, caps=(False, False), lite=(6, 4), chart='canh')
        M.horn([(sx * 2.36, .1, 2.66), (sx * 2.55, -.28, 2.72), (sx * 2.5, -.5, 2.5)], .08, f'Wing{L}3', S.claw(), u=5, n=5, chart='vuot')
        for i in range(8):  # lông chính: ván tre toác, ngọn chẻ; một chiếc gãy cụt bên trái
            x = .75 + i * .29; psi = math.radians((0, 3, 7, 13, 23, 38, 56, 74)[i]); ln = (1.7, 1.9, 2.1, 2.3, 2.5, 2.6, 2.4, 1.9)[i] * rs.uniform(.92, 1.06); b = f'Wing{L}' + ('1' if i < 3 else '2' if i < 5 else '3'); cut = sx < 0 and i == 4; ln *= .55 if cut else 1
            d = np.array([sx * math.sin(psi), math.cos(psi) * .8, -.55]); base = np.array([sx * x, .16, 2.52 + .025 * (i % 2)]); M.blade([base, base + d * ln * .5 + [0, 0, .04], base + d * ln * .85 + [0, 0, -.04], base + d * ln + [sx * .05, 0, -.16]], [.16, .29, .27, .0 if not cut else .2], b, (W1, W2)[i % 2], (0, 0, 1), thick=.05, cup=.12, n=7, m=1, jag=.35, split=.35 if cut else 0, chart=None if cut else f'long{i}', lite_n=4)
        for i in range(6):  # lông phủ: lá khô và dăm
            base = np.array([sx * (.62 + i * .36), -.02, 2.60 + .02 * i]); d = unit([sx * (.12 + .10 * i), .9, -.32]); ln = 1.05 * rs.uniform(.85, 1.15); M.blade([base, base + d * ln * .5 + [0, 0, .09], base + d * ln + [0, 0, .0]], [.20, .28, 0], b if (b := f'Wing{L}' + ('1' if i < 3 else '2' if i < 5 else '3')) else b, (W3, LF, S.husk())[i % 3], (0, 0, 1), thick=.05, cup=.2, n=5, m=1, jag=.3, chart=f'phu{i % 3}', small=i % 2 == 1)
    # đuôi
    for i, a in enumerate((-38, -19, 0, 19, 38)):
        d = unit([math.sin(math.radians(a)), 1, -.2]); base = np.array([0, .62, 1.72 + .03 * (i % 2)]); ln = 1.7 if i == 2 else 1.5 - .1 * (i % 2); M.blade([base, base + d * ln * .6, base + d * ln + [0, 0, -.12]], [.13, .21, .0], ('hat', (0, 1, 0), [('Tail1', .75), ('Tail2', 1.5)]), (W1, W2)[i % 2], (0, 0, 1), thick=.05, cup=.1, n=6, m=1, jag=.35)
    # chân: rễ xoắn, vuốt dài quặp
    for sx, b in ((-1, 'FootL'), (1, 'FootR')):
        h = np.array([sx * .38, -.06, 1.42]); f = h + [sx * .04, -.14, -.62]; M.tube([h, h + [0, .04, -.3], f], [.20, .13, .13], b, rt, u=7, n=6, caps=(False, True), lite=(3, 4), chart='chan')
        for a, ln in ((-.55, .82), (0, .95), (.55, .82), (math.pi, .6)): d = np.array([math.sin(a), -math.cos(a), 0]); M.horn([f, f + d * ln * .45 + [0, 0, .02], f + d * ln * .8 + [0, 0, -.2], f + d * ln * .72 + [0, 0, -.48]], .12, b, S.claw('4A3426', 'E0CC98', '6B5236'), u=5, n=6, chart='vuot')

META = dict(kind='CuMoc', scale=1.45, height=5.0, radius=2.2, eyes=[('Head', (EYES[0][0], -1.12, EYES[0][1]), (.40, .14, .19), -26), ('Head', (EYES[1][0], -1.12, EYES[1][1]), (.40, .14, .19), 26)],
            anchors=dict(Head=('Head', (0, -1.0, 3.0)), Center=('Body', (0, 0, 2.1)), Mouth=('Beak', (0, -1.55, 2.75)), Foot=('Root', (0, 0, 0))))
