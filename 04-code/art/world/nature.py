"""Cây cối ngoài rừng tre: thân ống mềm và thẻ lá dùng ảnh TreeLeaf (art/world/paint_scene.py). Đá tảng, đá biển, núi xa: khối đẽo, đưa qua weather.
Giữ tên, gốc và cỡ gần như bản cũ để SceneDress, CliffSpots đặt như trước. JOBS: mesh khoác TreeLeaf; ROCKS: mesh qua kit.export."""
import os, sys, math
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'bamboo'))
from geo import G, UP, unit, V3, curve, fbm, rough, ico
from kit import M
CLUMP, PINE, FROND, TUFT, BARK = (0, 0, .5, .5), (.5, 0, 1, .5), (0, .6, .5, 1), (.5, .5, 1, 1), (.004, .504, .496, .59)
rng = np.random.default_rng(11); u = lambda a, b: float(rng.uniform(a, b))
def grey(k, w=0.0): return np.array([k * (1 + w), k, k * (1 - w)])

def limb(g, P, R, n=7, k=.9, rough_=.12):
    """thân, cành: vỏ cây soi gương qua lại từng đốt nên không thấy mối nối"""
    P = np.asarray(P, float); m = len(P); seg = np.linalg.norm(np.diff(P, axis=0), axis=1); s = np.r_[0, np.cumsum(seg)] / 9; tri = np.abs((s + 1) % 2 - 1); u0, v0, u1, v1 = BARK
    t = G(); t.tube(P, R, n, lambda i, j, p: grey(k * (.5 + .5 * min(1, i / (m * .5))) * (.86 + .28 * float(rough(np.asarray(p) * .8, 3)[0] * .5 + .5)), .04), uv=(1, list(tri)), bump=lambda a, b, p: rough_ * float(rough(np.array(p) * [.9, .25, .9], 5)[0]) * (R if np.isscalar(R) else R[0]))
    U = t.U[0].copy(); uu = u0 + (u1 - u0) * U[:, 1]; vv = v0 + (v1 - v0) * (1 - np.abs(2 * U[:, 0] - 1)); t.U[0] = np.stack([uu, vv], 1); g.join(t)
def leaves(g, c, r, n, size, cell=CLUMP, tone=1.0, tint=(1, 1, 1), top=True):
    """vòm lá: thẻ chùm lá mọc từ trong ra, xếp đều trên bầu, pháp tuyến theo vòm nên tán sáng mềm; lõi và đáy sẫm"""
    c = np.asarray(c, float); r = np.asarray(r if np.iterable(r) else (r,) * 3, float)
    for i in range(n):
        y = 1 - (i + .5) / n * (1.35 if top else 2); a = i * 2.39996 + u(-.3, .3); q = math.sqrt(max(0, 1 - y * y)); d = V3(math.cos(a) * q, y, math.sin(a) * q); s = size * u(.82, 1.2); up = unit(d * .9 + UP * .5 + V3(u(-.3, .3), 0, u(-.3, .3)))
        x = unit(np.cross(up, V3(math.cos(a + 1.3), .25, math.sin(a + 1.3)))) * s * .56; o = c + d * r * .62 - up * s * .42; k = tone * (.62 + .38 * (y * .5 + .5) ** .7) * u(.88, 1.08)
        g.card(o, x, up * s, cell, np.array(tint) * k, unit(d + UP * .55), bend=.22 * s)
def broad(h, w, lobes, seed, n, size, tone=.95, tint=(1, 1, 1), lean=.4):
    global rng; rng = np.random.default_rng(seed); g = G(); top = V3(lean * h * .12, h * .62, 0); limb(g, curve([V3(0, -1.2, 0), V3(-.2, h * .28, .1), top], 5), np.linspace(h * .062, h * .03, 5), 6)
    for i in range(lobes):
        a = i / lobes * 6.283 + seed; e = V3(math.cos(a) * w * .27, h * (.66 + .12 * (i % 2)), math.sin(a) * w * .27) if lobes > 1 else V3(0, h * .74, 0)
        limb(g, curve([top * [1, .8, 1], lerp_(top, e, .5) + V3(0, -.2, 0), e], 3), [h * .026, h * .018, h * .008], 4); leaves(g, e, (w * .3, h * .22, w * .3), n // lobes, size, tone=tone * u(.88, 1.05), tint=tint)
    return g
def lerp_(a, b, t): return np.asarray(a) * (1 - t) + np.asarray(b) * t
def cluster(parts):
    """cụm cây chung gốc: nhiều thân nghiêng ra từ một bụi rễ, tán chồng lớp; mỗi cụm thay 3-4 cây lẻ"""
    g = G()
    for x, z, h, w, lobes, seed, n, size, tone, tint in parts: g.join(broad(h, w, lobes, seed, n, size, tone, tint, .16), t=(x, 0, z))
    return g
def tree_a(): return cluster([(0, 0, 8.6, 11, 4, 1, 40, 4.4, .95, (1, 1, .92)), (3.4, 1.8, 6.4, 8.5, 3, 5, 24, 3.8, .9, (1, .98, .88)), (-3.0, 2.2, 5.0, 7.5, 3, 7, 21, 3.4, .86, (.96, 1, .86))])
def tree_b(): return cluster([(0, 0, 14.5, 11, 5, 2, 50, 4.8, .9, (.92, .98, .92)), (-3.6, 1.6, 10.6, 9, 4, 6, 32, 4.2, .86, (.94, 1, .9)), (3.2, -2.4, 8.4, 8, 3, 8, 24, 3.9, .84, (1, 1, .88))])
def banyan():
    """đa cổ thụ: thân nhiều múi, bạnh rễ, rễ phụ rủ thành cột"""
    global rng; rng = np.random.default_rng(4); g = G(); hub = V3(0, 10, 0)
    for i in range(7): a = i / 7 * 6.283; r = 1.5; limb(g, curve([V3(math.cos(a) * 5.6, -1.4, math.sin(a) * 5.6), V3(math.cos(a) * 2.6, 1.6, math.sin(a) * 2.6), V3(math.cos(a + .5) * r, 6, math.sin(a + .5) * r), V3(math.cos(a + .9) * .9, 11, math.sin(a + .9) * .9)], 7), np.linspace(.75, 1.25, 7), 6, .82, .3)
    limb(g, curve([V3(0, -1, 0), V3(.3, 6, 0), hub], 4), [2.4, 2.0, 1.9, 1.7], 8, .75, .3)
    for i in range(8):
        a = i / 8 * 6.283 + .3; L = 9.5 + 3 * (i % 2); e = V3(math.cos(a) * L, 14.5 + 2.5 * (i % 3), math.sin(a) * L); limb(g, curve([hub, V3(math.cos(a) * L * .45, 13.2, math.sin(a) * L * .45), e], 5), np.linspace(1.15, .3, 5), 6, .85, .2)
        leaves(g, e, (5.6, 3.6, 5.6), 15, 6.6, tone=.8 + .12 * (i % 2), tint=(.92, .96, .88))
        for q in range(2): t = .55 + .3 * q; b = V3(math.cos(a) * L * t, 13.4, math.sin(a) * L * t) + V3(u(-1, 1), 0, u(-1, 1)); f = V3(b[0] + u(-.7, .7), -1 if (i + q) % 3 == 0 else u(3, 8), b[2] + u(-.7, .7)); limb(g, curve([b, lerp_(b, f, .5) + V3(u(-.4, .4), 0, u(-.4, .4)), f], 4), [.2, .15, .16, .26 if f[1] < 0 else .05], 4, .8, 0)
    leaves(g, (0, 19.5, 0), (8, 4, 8), 24, 7.2, tone=.95, tint=(.95, 1, .9)); return g
def pine():
    """thông già trên vách: thân vặn, tán xếp tầng lệch gió"""
    global rng; rng = np.random.default_rng(6); g = G(); P = curve([V3(0, -1, 0), V3(-1.4, 8, .5), V3(1.0, 17, -.4), V3(.2, 24, .5), V3(1.6, 29, 0)], 11); limb(g, P, np.linspace(1.35, .22, 11), 8, .85, .25)
    for i in range(22):
        t = .3 + .68 * i / 21; b = P[int(t * 10)]; a = i * 2.4 + .4; L = (11.5 - 7.5 * (t - .3) / .7) * u(.8, 1.1) * (1.12 if math.cos(a) > 0 else .82); d = V3(math.cos(a), .16, math.sin(a)); e = b + d * L * .7; limb(g, curve([b, b + d * L * .35 + V3(0, -.3, 0), e], 3), [.4 * (1.2 - t), .24, .1], 4, .8, 0)
        for s in (-.7, -.2, .45): h = V3(math.cos(a + s), .1, math.sin(a + s)); g.side(b + d * L * (.32 if s else .42), h, unit(np.cross(np.cross(h, UP), h) + np.cross(h, UP) * (1.1 * (1 if i % 2 else -1))), L * .7, L * .74, PINE, grey(u(.78, 1.0)))
    for s in range(4): a = s * 1.57; g.side(P[-1] - V3(0, 1.6, 0), V3(math.cos(a) * .6, .8, math.sin(a) * .6), V3(-math.sin(a), .1, math.cos(a)), 4.2, 3.6, PINE, grey(1))
    return g
def palm():
    global rng; rng = np.random.default_rng(8); g = G(); P = curve([V3(0, -1, 0), V3(.5, 4.5, .1), V3(1.7, 9.6, .3)], 7); limb(g, P, [.62, .46, .4, .37, .35, .34, .4], 7, .95, .1); t = P[-1]
    for i in range(15):
        a = i * 2.4; el = .85 - 1.15 * (i / 15); d = unit(V3(math.cos(a), el, math.sin(a))); L = 5.0 * u(.88, 1.12); mid = t + d * L * .5; e = mid + unit(d + V3(0, -.75, 0)) * L * .55; w = unit(np.cross(d, UP)); H = 1.9; u0, v0, u1, v1 = FROND; vm = v0 + (v1 - v0) * .36; X = []; U = []; ax = unit(np.cross(w, d))
        for p, uu, dr in ((t, u0, 0), (mid, (u0 + u1) / 2, .5), (e, u1, .5)):
            for s, vv in ((-1, v0), (0, vm), (1, v1)): X.append(p + w * s * H - ax * abs(s) * .3 * (.4 + dr)); U.append((uu, vv))
        F = [];
        for r in (0, 3): F += [(r, r + 3, r + 4), (r, r + 4, r + 1), (r + 1, r + 4, r + 5), (r + 1, r + 5, r + 2)]
        k = .72 + .36 * (el + .25); g.add(X, F, grey(min(1, k), .03), U, np.tile(unit(UP + d * .5), (9, 1)))
    return g
def cliff_tree():
    global rng; rng = np.random.default_rng(9); g = G()
    for i, (x, y, z, r) in enumerate(((0, 1.6, -.6, 3.4), (-3, 1.1, 0, 2.2), (3, 1.0, 0, 2.4))):
        t = G(); t.rock((x, y, z), (r, r * .75, r * .62), 30 + i, ((205, 242, 255), (112, 140, 160)), (92, 116, 60), 1); q = t.P[0]; t.U[0] = np.stack([BARK[0] + np.abs((q[:, 1] * .12) % 2 - 1) * .49, BARK[1] + np.abs((q[:, 0] * .16 + q[:, 2] * .1) % 2 - 1) * .08], 1); g.join(t)
    for i, (x, h, ln) in enumerate(((-2.4, 6.2, -1.6), (.4, 8.0, 1.0), (3.0, 5.2, 1.8))):
        P = curve([V3(x, 1.2, 0), V3(x + ln * .2, h * .5, .5), V3(x + ln, h, .3)], 4); limb(g, P, [.4, .3, .2, .1], 5); leaves(g, P[-1], (1.7, .9, 1.4), 8, 2.9, tone=.9, tint=(.92, 1, .86))
    return g
def grass(n=9, w=3.0, h=2.3, seed=3, tint=(.62, .7, .46)):
    global rng; rng = np.random.default_rng(seed); g = G()
    for i in range(n): a = i * 2.4; r = math.sqrt(i / n) * 1.5; k = u(.75, 1.05); g.card(V3(math.cos(a) * r, -.15, math.sin(a) * r * 2), V3(math.cos(a * 1.7), 0, math.sin(a * 1.7)) * w / 2, V3(u(-.3, .3), h * u(.75, 1.1), u(-.3, .3)), TUFT, np.array(tint) * k, UP, bend=.12)
    return g
def paddy(gold):
    """thửa lúa 12x12: bờ đất, luống lúa dày"""
    global rng; rng = np.random.default_rng(5); g = G(); tint = np.array((.98, .8, .42) if gold else (.56, .72, .36)); w = 11.2
    for a, b in (((-5.7, -5.9), (-5.7, 5.9)), ((5.7, -5.9), (5.7, 5.9)), ((-5.9, -5.7), (5.9, -5.7)), ((-5.9, 5.7), (5.9, 5.7))): limb(g, [V3(a[0], .3, a[1]), V3((a[0] + b[0]) / 2, .38, (a[1] + b[1]) / 2), V3(b[0], .3, b[1])], .55, 5, .72, .1)
    c = (np.array(BARK[:2]) + BARK[2:]) / 2; g.add([(-5.6, .3, -5.6), (-5.6, .3, 5.6), (5.6, .3, 5.6), (5.6, .3, -5.6)], [(0, 1, 2), (0, 2, 3)], (.42, .4, .3) if gold else (.36, .44, .4), np.tile(c, (4, 1)))
    for ax in (0, 1):
        for i in range(6):
            for j in range(4): p = -4.7 + i * 1.88 + u(-.2, .2); q = -4.2 + j * 2.8; o = V3(q, .2, p) if ax else V3(p, .2, q); x = V3(1.7, 0, u(-.25, .25)); x = x if ax else x[[2, 1, 0]]; g.card(o, x, V3(u(-.25, .25), u(1.9, 2.5), u(-.25, .25)), TUFT, tint * u(.78, 1.02), UP, bend=.15)
    return g

# ---------- đá: khối đẽo -> kit.M, màu theo bảng STONE ----------
def solid(m, P, T, col):
    m.add(P, [tuple(t) for t in T], [col] * len(T), False); return m
def boulder(m, c, r, seed, detail=3, col=(172, 176, 172)):
    g = G(); g.rock(c, r, seed, ((1, 1, 1), (1, 1, 1)), (1, 1, 1), detail, .5); return solid(m, g.P[0], g.T[0], col)
def nest_rock():
    m = M(); R = np.random.default_rng(2)
    for i, (x, z, a, h) in enumerate(((0, 0, 11, 6.5), (-12, -8, 8.5, 5), (12.5, -6, 8, 5.2), (4, -14, 8, 5), (-8, 8, 8, 5), (10, 8, 8.5, 5.2), (-17, 1, 5, 4), (17, 2, 5, 4))): boulder(m, (x, -4.4, z), (a, h, a * .85), i + 3, 2 if i < 3 else 1)
    return m
def stack():
    """đá biển: cụm ba trụ đá vôi chân thót vì sóng, vách nứt dọc, đỉnh có rêu"""
    m = M(); karst(m, 0, 0, 3.7, 12.4, 3, 20, 15, base=-5); karst(m, 3.3, -1.6, 1.9, 7.6, 8, 12, 8, base=-5); karst(m, -2.9, 1.9, 1.6, 4.6, 5, 10, 6, base=-5); boulder(m, (-3.6, -2.2, -1.6), (2.2, 2.6, 2.0), 4, 1); return m
def karst(m, cx, cz, r, h, seed, n, k, base=-8, col=(186, 196, 200), squash=1.0):
    """trụ đá vôi: vách dựng, rãnh mưa dọc, gờ lớp đá, chân thót, đỉnh gồ ghề lệch tâm"""
    y = np.linspace(0, 1, k + 1); V = []
    for i, t in enumerate(y):
        prof = (1 - .82 * t ** 6) ** .5 * (1 if i < k else .55) * (.92 + .16 * math.sin(t * 3)) * (1 - .24 * math.exp(-((t * h - 1.5) / max(1.2, h * .035)) ** 2))
        for j in range(n):
            a = j / n * 6.283; d = np.array([math.cos(a), 0, math.sin(a)]); q = np.array([d * 1.4 + [seed * 3, t * .9, 0]]); f = 1 + .85 * fbm(q, seed)[0] + .42 * rough(np.array([d * 4.6 + [0, t * 1.1 + seed, 0]]), seed)[0] + .2 * rough(np.array([[seed, t * 9, math.cos(a) * .8]]), seed)[0]
            V.append((cx + d[0] * r * prof * f + r * .2 * t * math.sin(seed), base + (h - base) * t * (1 - .16 * t * rough(np.array([d * 1.6 + seed]), 7)[0]), cz + d[2] * r * prof * f * squash))
    T = []
    for i in range(k):
        for j in range(n): a, b, c, d = i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j; T += [(a, c, b), (a, d, c)]
    V.append(tuple(np.mean(V[-n:], 0) + [0, h * .02, 0])); T += [(k * n + (j + 1) % n, k * n + j, len(V) - 1) for j in range(n)]
    return solid(m, V, T, col)
def far(spec):
    """núi xa: dãy trụ đá vôi nhiều lớp cao thấp. Màu xanh xám, chân nhạt dần vào sương, mảng cây sẫm trên đỉnh"""
    m = M()
    for i, (x, z, r, h) in enumerate(spec): karst(m, x, z, r, h, i * 1.7 + r, 9, 7)
    V = np.array(m.V); C = []; hi = V[:, 1].max()
    for f in m.F:
        p = V[list(f)]; c = p.mean(0); n = unit(np.cross(p[1] - p[0], p[2] - p[0])); g = fbm(c[None] * .05, 3)[0]; t = np.clip(c[1] / hi, 0, 1); rock = np.array([112, 128, 138.]) * (.9 + .25 * g); tree = np.array([70, 92, 86.]); k = np.clip((n[1] * 1.6 + g * .9 - .15) * 2, 0, 1); q = rock * (1 - k) + tree * k; q = q + (np.array([176, 190, 198]) - q) * (1 - t) ** 1.8 * .7; C.append(tuple(int(v) for v in q))
    m.C = C; return m
FARS = {'WorldFarA': [(-52, 0, 20, 84), (-22, 8, 17, 121), (8, -10, 22, 98), (40, 6, 18, 74), (68, -4, 16, 52)], 'WorldFarB': [(-56, 4, 16, 58), (-28, -8, 20, 96), (4, 6, 18, 114), (34, -6, 22, 80), (62, 4, 15, 46)],
        'WorldFarC': [(-30, 6, 15, 142), (4, -8, 19, 175), (36, 8, 14, 108), (-8, 14, 11, 76)], 'WorldFarD': [(-56, 0, 26, 44), (-22, -6, 24, 66), (16, 4, 26, 118), (52, -4, 24, 58), (80, 8, 16, 34)]}
JOBS = {'WorldTreeA': tree_a, 'WorldTreeB': tree_b, 'WorldBanyan': banyan, 'WorldPineTree': pine, 'WorldPalm': palm, 'WorldRockCliffTree': cliff_tree, 'WorldRice': grass, 'WorldRiceField': lambda: paddy(False), 'WorldRiceGold': lambda: paddy(True)}
ROCKS = {'WorldNestRock': nest_rock, 'WorldStack': stack, **{k: (lambda v=v: far(v)) for k, v in FARS.items()}}
def export_leaf(g, name):
    import kit, meshpack, meshzip
    P, N, C, U, T = g.arrays(); n = len(P); K = np.ones((n, 4), np.float32); K[:, :3] = C.clip(0, 1); Z = np.zeros((n, 4), np.uint8); body, nv, nt = meshpack._pack(P.astype(np.float32), N.astype(np.float32), K, U.astype(np.float32), Z, Z.astype(np.float32), T.astype(np.int32).reshape(-1), True, False)
    p = os.path.join(kit.OUT, name + '.luau'); open(p, 'w', newline='\n', encoding='utf8').write('-- Tự sinh bởi art/world/nature.py, đừng sửa tay\nreturn {mesh=' + meshzip.squeeze(body) + ',\nskin="TreeLeaf"}\n'); print(name, 'tam giác', nt, 'KB', os.path.getsize(p) // 1024, P.min(0).round(1), P.max(0).round(1), flush=True)
if __name__ == '__main__':
    import kit; want = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
    for n, f in JOBS.items():
        if not want or n in want: export_leaf(f(), n)
    for n, f in ROCKS.items():
        if not want or n in want: kit.export(f(), n, smooth=n.startswith('WorldFar'))
