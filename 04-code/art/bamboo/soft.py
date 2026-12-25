"""Tre khổng lồ, lá, đá, rễ, đấu trường, cổng, miếu: mesh mềm có UV dựng bằng geo.py. build_bamboo.py gọi SOFT."""
import re
from geo import *
WHITE = lambda i, j, p: np.ones(3)
ROCK = ((150, 154, 146), (74, 80, 80)); MOSSY = (74, 94, 48); BROWN = ((112, 101, 82), (50, 46, 41)); INK = (36, 28, 44)
def flat3(a): return V3(math.sin(a), 0, math.cos(a))

def culm(g, x, z, h, r0, lean, yaw, seed, sides=12, lod=0, seg0=4.0, seg1=7.5, foot=11, dim=40, side=0.0):
    """một cây tre: gốc to, lóng dài dần rồi ngắn lại, mắt gồ, ngọn cong về hướng yaw (0 = -Z). Gốc rêu, khoảng giữa khuất nắng, trên cao sáng: ba cột vỏ của atlas, trong một lóng tre u trượt dần sang cột kề nên không thành bậc sáng tối.
    lod 0 gần, 1 xa. Trả về hàm vị trí và bán kính theo t"""
    d = V3(-math.sin(yaw), 0, -math.cos(yaw)); w = V3(d[2], 0, -d[0])
    at = lambda t: V3(x, 0, z) + UP * (h * (t - .16 * max(0, t - .55) ** 2 / .45 ** 2)) + d * (lean * t ** 3) + w * (h * .012 * math.sin(t * 5 + seed) + side * t)
    rad = lambda t: r0 * (1 + .22 * max(0, 1 - t * 14)) * (1 - .3 * t) * (1 if t < .6 else max(.12, 1 - ((t - .6) / .4) ** 1.4 * .88))
    P = [V3(x, -7, z)]; R = [r0 * 1.3]; U = [.7]; Q = [FOOT]; y = 0.0; k = 0; cell = FOOT
    while y < h - 1:
        L = min(h - y, (seg0 + (seg1 - seg0) * min(1, y / (h * .3))) * (1 if y < h * .7 else .75) * (.9 + .2 * rnd(seed, k))); r = rad(y / h); v = -k * .5; big = lod == 0 and r > .55
        want = FOOT if y < foot * (.7 + .6 * rnd(seed, 1)) else DIM if y < dim * (.7 + .6 * rnd(seed, 2)) else SUN
        if lod == 0 or k % 3 == 0 or want is not cell:
            P.append(at(y / h)); R.append(r * (1.09 if lod == 0 else 1)); U.append(v); Q.append(cell)
            if big and L > 1.5:
                P += [at((y + .14 * r0) / h)]; R += [r * .985]; U += [v - .02]; Q += [cell]
                if y < 46: P += [at((y + L * .5) / h), at((y + L - .2 * r0) / h)]; R += [r * .955, r * .985]; U += [v - .25, v - .48]; Q += [tuple(lerp(a, b, .5) for a, b in zip(cell, want)), want]
            cell = want
        y += L; k += 1
    P.append(at(1)); R.append(rad(1) * .4); U.append(-k * .5); Q.append(cell); g.tube(P, R, sides, WHITE, (4 if sides >= 8 else 2, U, Q))
    return at, rad
def limb(at, rad, seed, lo, n, L0, i):
    """cành thứ i: gốc, hướng, dài, đường võng"""
    t = lo + (1 - lo) * ((i + rnd(seed, i)) / n) ** .8; b = at(min(t, .995)); a = i * 2.39996 + seed; o = flat3(a); L = L0 * (1.15 - .65 * t) * (.75 + .5 * rnd(seed, i, 1)); up = .5 + .3 * rnd(seed, i, 2)
    return a, o, L, lambda s: b + o * (rad(t) * .7 + L * s) + UP * (L * (up * s - 1.05 * s * s))
def crown(g, at, rad, seed, lo, n, L0, card=9.0, drop=.35, lod=0):
    """cành mảnh và thẻ lá; lá trong lấy ô khuất nắng, lá ngoài lấy ô sáng. Bản xa: mỗi cành một thẻ to"""
    for i in range(n):
        a, o, L, q = limb(at, rad, seed, lo, n, L0, i)
        if g.keep and not g.keep([q(.6) - UP * 10]): continue  # cành mà lá sẽ bị bỏ thì bỏ luôn, khỏi trơ que
        if lod: p = q(.12); d = unit(q(.75) - p); g.side(p, d, UP * .9 + unit(np.cross(d, UP)) * (rnd(seed, i, 4) - .5), max(L * 1.15, card * 1.5), card * 1.35, SHADY if i % 5 < 2 else SPRAY, unit(UP * .8 + o * .6), True); continue
        k = max(2, int(round(L / (card * .42)))); g.tube([q(0), q(.45), q(.85)], [.2, .12, .04], 3, WHITE, (2, [.1, .3, .45], DIM))
        for j in range(k):
            s0 = .1 + .8 * j / k; p = q(s0); e = a + (rnd(seed, i, j, 3) - .5) * 1.7; d = unit(unit(q(s0 + .12) - p) + flat3(e) * .7); sd = unit(np.cross(d, UP)); roll = (rnd(seed, i, j, 4) - .5) * 1.5
            g.side(p, d, UP * math.cos(roll) + sd * math.sin(roll), card * (.85 + .45 * rnd(seed, i, j, 5)), card * .74, SHADY if j / k < .3 + .25 * rnd(seed, i, j, 7) else SPRAY, unit(UP * .8 + o * .6))
            if rnd(seed, i, j, 6) < drop: g.card(p - UP * card * 1.05, V3(math.cos(e), 0, -math.sin(e)) * card * .3, UP * card * 1.1, HANG, soft=unit(UP * .6 + o * .6))
def sheath(g, at, rad, h, y, a, H):
    """bẹ tre khô ôm nửa thân ở mắt tre, ngọn nhọn vểnh ra"""
    P = []; U = []; m, q = 5, 5; r = rad(y / h)
    for u_ in range(q):
        f = u_ / (q - 1)
        for v_ in range(m): e = a + 1.35 * (1 - f ** 2) * (v_ / (m - 1) - .5); P.append(at((y + H * f) / h) + flat3(e) * (r * (1.05 + .04 * abs(v_ - 2)) + .06 + .45 * r * f ** 5)); U.append((lerp(HUSK[0], HUSK[2], v_ / (m - 1)), lerp(HUSK[3], HUSK[1], f)))
    g.add(P, [t3 for u_ in range(q - 1) for v_ in range(m - 1) for t3 in ((u_ * m + v_, u_ * m + v_ + 1, (u_ + 1) * m + v_ + 1), (u_ * m + v_, (u_ + 1) * m + v_ + 1, (u_ + 1) * m + v_))], WHITE(0, 0, 0), U)
def stalk(g, x, z, h, r, lean, yaw, seed, lod, lo=.4, n=30, L=16, card=9.5, sides=12):
    """cây tre trọn vẹn: thân, cành lá, bẹ khô và mấy cành cụt ở mắt thấp"""
    at, rad = culm(g, x, z, h, r, lean, yaw, seed, sides if lod == 0 else 5, lod); crown(g, at, rad, seed, lo, n if lod == 0 else max(4, int(n * .55)), L, card, .35, lod)
    if lod == 0 and r > .7:
        for i in range(2): sheath(g, at, rad, h, 1 + 7 * i + 5 * rnd(seed, i, 8), rnd(seed, i, 9) * 6.28, 3.4 + 1.3 * r * rnd(seed, i, 10))
        for i in range(4): t = (9 + 7 * i + 3 * rnd(seed, i, 11)) / h; o = flat3(seed + i * 2.4); b = at(t) + o * rad(t) * .9; g.tube([b, b + o * (1 + 1.6 * rnd(seed, i, 12)) + UP * .9], [.17, .05], 4, WHITE, (2, [.1, .3], HUSK))
    return at, rad
def stone(g, c, r, seed, detail=2, amp=.3):
    """tảng đá của atlas: ảnh chiếu quanh thân, mặt ngửa lấy ô rêu"""
    q = G(); q.rock(c, r, seed, ROCK, MOSSY, detail, amp); P, N, _, _, T = q.arrays(); s = 1 / 7; turn = 2 * max(1, round(np.mean(r) * .45)); up = N[T].mean(1)[:, 1] + .3 * rough(P[T].mean(1) * .35, seed) > .42
    a = np.arctan2(P[:, 0] - c[0], P[:, 2] - c[2]) / (2 * math.pi) * turn
    for m, box in ((~up, STONE), (up, MOSSED)):
        if not m.any(): continue
        ids, inv = np.unique(T[m], return_inverse=True); X = P[ids]; u_ = a[ids] if box is STONE else X[:, 0] * s; v_ = (X[:, 1] if box is STONE else X[:, 2]) * s * .32
        g.add(X, inv.reshape(-1, 3), (1, 1, 1), np.c_[box[0] + (box[2] - box[0]) * (1 - np.abs(u_ % 2 - 1)), box[1] + (box[3] - box[1]) * (1 - np.abs(v_ % 2 - 1))], N[ids])
def creep(g, pts, R, seed, m=9, sides=6):
    """rễ bò: rêu của cột gốc tre"""
    P = curve(pts, m); R = np.interp(np.linspace(0, 1, m), np.linspace(0, 1, len(R)), R); g.tube(P, R, sides, WHITE, (2, [i * .13 for i in range(m)], HUSK if seed % 3 == 0 else FOOT) if seed % 3 else (2, [lerp(HUSK[1], HUSK[3], tri(i * .4)) for i in range(m)], HUSK), False, lambda t, a, p: .14 * fbm(p * .8, seed)[0])
def fern(g, x, z, k, seed, n=9):
    for i in range(n):
        o = flat3(i * 2.39996 + seed); L = k * (3.6 + 2 * rnd(seed, i, 1)); g.card(V3(x, -.6, z) + o * .15, V3(o[2], 0, -o[0]) * L * .36, o * L * .75 + UP * L * (.95 - .5 * i / n), FERN, (1, 1, 1), unit(UP + o * .4), -.22)
def tuft(g, x, z, k, seed, n=4):
    """cỏ lá tre mọc bụi: thẻ chùm lá lật ngược"""
    for i in range(n): a = seed + i * 1.05; o = flat3(seed + i * 2.4) * .8 * k; g.card(V3(x, 2.9 * k, z) + o, V3(math.cos(a), 0, math.sin(a)) * 1.2 * k, UP * -4 * k + o * .1, HANG, (1, 1, 1), UP)
def bush(g, x, z, k, seed, n=5, lod=0):
    """tre non, tre lùn: thân mảnh cao 7-15, lá dày sát đất"""
    for i in range(n if lod == 0 else 2):
        a = i * 2.4 + seed; o = flat3(a) * (.4 + 1.6 * rnd(seed, i, 1)); h = k * (7 + 7 * rnd(seed, i, 2)); at, rad = culm(g, x + o[0], z + o[2], h, .15, h * .42, a + math.pi, seed + i, 3, 1, 1.6, 2.2, 0, 99); crown(g, at, rad, seed + i, .16, 6 if lod == 0 else 3, 3.6 * k, 4.6 * k, .3, lod)

def splinter(g, p, d, r, seed, n=9):
    """chỗ gãy: nan tre tua tủa"""
    d = unit(d); s = unit(np.cross(d, V3(.3, .2, 1))); u = np.cross(s, d)
    for i in range(n):
        a = i / n * 6.283; o = s * math.cos(a) + u * math.sin(a); L = r * (1 + 2.6 * rnd(seed, i)); w = np.cross(d, o) * r * .34; b = p + o * r * .92 - d * r * .4; e = b + d * (L + r * .4) + o * r * .25 * rnd(seed, i, 2)
        g.add([b - w, b + w, e], [(0, 1, 2)], (1, 1, 1), [(HUSK[0], .8), (HUSK[2], .8), (.93, .6)])
def pole(g, a, b, r, seed, sides=10, seg=4.0, bow=0.0, taper=.15, cell=DIM):
    """thân tre thẳng hoặc võng từ a tới b"""
    a, b = np.asarray(a, float), np.asarray(b, float); n = max(2, int(np.linalg.norm(b - a) / seg)); Q = []; R = []; U = []
    for i in range(n):
        for s in (0, .05, .5, .95): t = (i + s) / n; Q.append(lerp(a, b, t) + UP * bow * math.sin(math.pi * t)); R.append(r * (1.08 if s == 0 else .98) * (1 - taper * t)); U.append(-(i + s) * .5)
    g.tube(Q, R, sides, WHITE, (4 if sides >= 8 else 2, U, cell), True); return Q

# ===== Cụm rừng: mỗi cụm một mesh =====
CLUMPS = {k: [tuple(map(float, re.findall(r'-?[\d.]+', c))) for c in re.findall(r'\{([^{}]+)\}', v)] for k, v in re.findall(r'^\t(\w+) = \{ (\{.*\}) \},', open(os.path.join(ROOT, 'src', 'shared', 'BambooLayout.luau'), encoding='utf8').read().split('BambooLayout.Clumps = {')[1].split('\n} ::')[0], re.M)}
LOW, OUT = 48, 4  # lá thấp hơn LOW chỉ được nằm trong vòng chặn nới OUT stud: lòng trảng, đường mòn luôn thoáng cho rồng lớn và camera (tests/bamboo canh)
def tidy(C):
    def keep(P):
        P = np.asarray(P); return P[:, 1].min() > LOW or P[:, 1].max() < 6 or all(any(math.hypot(p[0] - x, p[2] - z) < rc + OUT for x, z, rc in C) for p in P)
    return keep
def grove(g, x, z, rc, seed, lod, back=False):
    """khóm trong một vòng chặn: một thân khổng lồ, một thân vừa, một thân mảnh"""
    lean = lambda i: (rnd(seed, i, 3) - .5) * 1.1; a = rnd(seed, 1) * 6.283; o = flat3(a)
    stalk(g, x - o[0] * rc * .22, z - o[2] * rc * .22, 106 + 34 * rnd(seed, 2), rc * (.44 + .1 * rnd(seed, 3)), 15 + 8 * rnd(seed, 4), lean(0), seed, lod, .42, 22 if back else 30, 17, 9.8, 8 if back else 12)
    stalk(g, x + o[0] * rc * .62, z + o[2] * rc * .62, 62 + 26 * rnd(seed, 5), rc * .24, 13, lean(1), seed + 1, lod, .34, 12, 11, 8.8, 6 if back else 8)
    if back: return
    b = flat3(a + 1.9) * rc * .7; stalk(g, x + b[0], z + b[2], 36 + 16 * rnd(seed, 6), .5, 9, lean(2), seed + 2, lod, .4, 9, 8, 7.4, 6)
def clump(name, lod=0):
    g = G(); C = CLUMPS[name]; g.keep = tidy(C); sd = sum(map(ord, name)) * 7 % 97; w = max(abs(c[0]) + c[2] for c in C); near = lod == 0
    for i, (x, z, rc) in enumerate(C):
        s = sd + i * 11
        if name == 'Gay' and i != 1:                                                                       # gốc cụt cao và ngọn gục xuống đất
            if i == 0:
                n = 10 if near else 5; pole(g, (x, -6, z), (x + .6, 27, z + .3), 2, s, n, 7 if near else 16, 0, .2, FOOT); near and splinter(g, V3(x + .6, 26.6, z + .3), UP, 1.6, 3); a, b = V3(x + 1.5, 25.6, z), V3(13.5, -.6, -2.4)
                pole(g, a, b, 1.6, s + 1, n, 5 if near else 12, -2, .3, DIM); near and splinter(g, a, a - b, 1.4, 5); stalk(g, x - 2.6, z + 1.5, 78, .8, 10, .4, s + 2, lod, .35, 12, 9, 8, 8); stalk(g, x + 1, z + 3, 88, 1.3, 14, -.5, s + 3, lod, .4, 20, 13, 9, 10)
            else: stone(g, (x, .4, z), (3, 2.2, 2.6), s, 2 if near else 0); near and creep(g, [(x - 4, 1.6, z), (x, 2.8, z + 1), (x + 3, 1, z - 1), (x + 5, -1.4, z - 2)], [.3, .6, .5, .2], s)
            continue
        if name == 'Da' and i == 0:                                                                        # tảng đá lớn, rễ ôm, tre mọc sau lưng
            stone(g, (0, 5, 0), (7.6, 9, 6.8), 21, 3 if near else 1, .34); stone(g, (5.4, 2.2, -2.6), (4.4, 4.2, 4.2), 22, 2 if near else 0); stone(g, (-5.6, 1.2, -3), (3.2, 2.8, 2.8), 23, 2 if near else 0)
            if near:
                for k in range(3): a = k * 1.7 + 2.6; creep(g, [flat3(a) * 2 + UP * 13.4, flat3(a) * 6 + UP * 11, flat3(a + .2) * 8 + UP * 4.6, flat3(a + .1) * 10 - UP * 2], [.4, .8, .7, .4], 30 + k, 12, 7)
            stalk(g, 1, 7, 96, 1.7, 17, .2, s, lod, .4, 24, 15, 9.5, 10); continue
        grove(g, x, z, rc, s, lod, i > 2)
        if near and i < 3:
            for k in range(3): a = 2.2 + k * .95 + rnd(s, k); o = flat3(a); creep(g, [V3(x, 1.6, z) + o * rc * .3, V3(x, .7, z) + o * rc * .75, V3(x, -.9, z) + o * rc * 1.3], [.9, .6, .2], s + k, 6)
    # tầng thấp: trước mặt dày, sau lưng thưa
    front = lambda x: min(c[1] - c[2] for c in sorted(C, key=lambda c: abs(c[0] - x))[:1]) - 1
    dense = {'Thua': 1.8, 'Da': 1.3, 'Hep': .8}.get(name, 1); m = int(w * .34 * dense) + 1
    for k in range(m):
        x = (-1 + 2 * (k + .5) / m) * w * .95 + 1.4 * (rnd(sd, k, 1) - .5); z = front(x) + 1.6 * rnd(sd, k, 2); fern(g, x, z, .75 + .5 * rnd(sd, k, 3), k + sd, 8) if near else None
        if near and k % 2 == 0: tuft(g, x + 1.8, z - .6, .9 + .4 * rnd(sd, k, 4), k)
    for k in range(max(1, int(w / 6.5))): x = (-1 + 2 * rnd(sd, k, 5)) * w * .8; bush(g, x, front(x) + 2 if k % 2 == 0 else max(c[1] + c[2] for c in C), .8 + .35 * rnd(sd, k, 6), sd + k * 9, 4, lod)
    if name in ('Vach2', 'Thua', 'Hep'): x = w * .3 if name != 'Hep' else -2; stone(g, (x, .3, front(x) + .8), (2.6, 1.9, 2.1), sd, 2 if near else 0); near and stone(g, (x + 3, 0, front(x) + .4), (1.4, 1, 1.3), sd + 1, 1)
    return g
def skirt(v):
    """dải bụi thấp viền trảng và đường mòn, rộng 15 sâu 5: dương xỉ, cỏ, đá con, rễ nổi"""
    g = G()
    for k in range(5): fern(g, -6.4 + 3.2 * k, 1.6 * (rnd(v, k, 1) - .5), .6 + .45 * rnd(v, k, 2), k + v * 5, 7)
    for k in range(5): tuft(g, -5.6 + 2.9 * k, -1.3 + 2.4 * rnd(v, k, 3), .7 + .4 * rnd(v, k, 4), k + v, 3)
    if v != 2: stone(g, (-3 + 5 * v, .1, .6), (1.7, 1.2, 1.4), 60 + v, 2)
    creep(g, [(-8, -.8, 1), (-3, .4, .2), (2, .5, 1.2), (8, -.9, .4)], [.25, .6, .5, .2], 70 + v, 10); return g
def lone(lod=0):
    """cây tre thần đứng một mình làm mốc đường: cao 190, gốc rộng 9, rễ bạnh ra"""
    g = G(); g.keep = tidy([(0, 0, 6.4)]); stalk(g, 0, 0, 190, 4.2, 26, 0, 5, lod, .42, 64, 27, 15, 16); stalk(g, 5.4, 2, 84, 1.3, 14, -.9, 8, lod, .35, 18, 12, 9, 8); stalk(g, -4.6, 3, 66, 1, 11, .8, 9, lod, .35, 14, 10, 8.6, 8)
    if lod == 0:
        for i in range(9): a = i * .7; o = flat3(a); creep(g, [o * 2.6 + UP * 5, o * 5 + UP * 2, o * 7.6 + UP * .8, flat3(a + .15) * 11 - UP * 1.2], [1.3, 1.1, .8, .3], 40 + i, 9, 8)
        for i in range(5): fern(g, *(flat3(i * 1.26 + .3) * 7.4)[[0, 2]], 1, i)
        stone(g, (6.6, .6, -4), (3, 2.3, 2.6), 81); stone(g, (-6.8, .4, -3), (2.2, 1.6, 2), 82)
    return g
def band():
    """dải rừng xa rộng 130, cao 120: bít khoảng trời giữa các thân. Ba lớp thân, tán chồng nhau từ đất lên ngọn"""
    g = G()
    for i in range(26):
        x = -62 + 124 * (i + .5 * rnd(i, 1)) / 26; z = (i % 3) * 7 - 7; h = 84 + 44 * rnd(i, 2); r = 1.3 + 1.1 * rnd(i, 3); g.tube([V3(x, -10, z), V3(x + 1, h * .5, z), V3(x + 3 * rnd(i, 4), h, z - 6)], [r * 1.1, r, r * .3], 4, WHITE, (2, [0, -3.5, -7], FOOT if i % 3 == 2 else DIM))
        for k in range(7): y = 4 + (h - 8) * (k + rnd(i, k, 5)) / 7; s = -1 if (i + k) % 2 else 1; g.side(V3(x - s * 9, y, z - 2 + 3 * rnd(i, k, 6)), V3(s, .1 - .3 * rnd(i, k, 7), .25), UP, 23, 17, SHADY if k < 5 or i % 3 == 2 else SPRAY, V3(0, .7, -.7), True)
    return g
def log():
    """thân tre đổ dài 46 dọc trục X, bắc qua suối, lưng phủ rêu"""
    g = G(); a, b = V3(-23, 2.1, 0), V3(23, 1.6, 1.4); pole(g, a, b, 2.1, 3, 12, 6.6, .9, .24, FOOT); splinter(g, a, a - b, 2, 1, 11); splinter(g, b, b - a, 1.5, 2, 9)
    for i in range(6): fern(g, -16 + 6 * i, (-1) ** i * 2.4, .5, i, 6)
    return g
def shoot():
    """măng khổng lồ: bẹ xếp lớp nâu tím, mép vàng, chóp lá xanh; cao nhất gần bằng hai người"""
    g = G(); cols = [C3(c) for c in ((104, 70, 58), (150, 108, 74), (198, 164, 98), (120, 140, 66))]
    for i, (x, z, h, r) in enumerate(((0, 0, 8.6, 1.5), (3, 1.2, 5.6, 1.05), (-2.5, 1.7, 4.4, .85), (1.1, -2.6, 3.2, .7), (-2.9, -1.6, 2.2, .5))):
        R0 = lambda t: r * max(0, 1 - t) ** .72 * (1 + .1 * math.sin(t * 9)); ts = np.linspace(0, .97, 6); g.tube([V3(x, -.8 + h * t, z) for t in ts], [max(.04, R0(t)) for t in ts], 9, lambda a, j, p: C3((92, 64, 52)) if a < 4 else C3((120, 140, 66)))
        for k in range(14):
            t = (k // 2) / 7 * .9; a = (k // 2) * 2.4 + (k % 2) * 3.14 + i; H = h * (.36 - .12 * t); rb = R0(t) * 1.08 + .05; P = []; C = []; m = 5; q = 6
            for u in range(q):
                f = u / (q - 1); ww = 2.8 * (1 - f ** 2.2) ** .7 if u < q - 1 else .03; rr = max(.05, rb * (1 - f) + R0(t + H / h * f) * 1.12 * f) + .18 * r * f ** 6
                for v in range(m): e = a + ww * (v / (m - 1) - .5); P.append(V3(x, -.5 + h * t + H * f, z) + flat3(e) * rr); C.append(lerp(lerp(cols[0], cols[1], f) if f < .8 else cols[3], cols[2], .75 if v in (0, m - 1) else 0) * (.82 + .3 * rnd(i, k, v)))
            g.add(P, [t3 for u in range(q - 1) for v in range(m - 1) for t3 in ((u * m + v, u * m + v + 1, (u + 1) * m + v + 1), (u * m + v, (u + 1) * m + v + 1, (u + 1) * m + v))], np.array(C).clip(0, 1))
    return g

# ===== Đá, rễ, sân =====
def root(g, pts, R, seed, m=14, sides=10, moss=.55, cols=BROWN):
    """rễ già: thớ vặn dọc thân, u bướu, rêu bám mặt trên"""
    P = curve(pts, m); R = np.interp(np.linspace(0, 1, m), np.linspace(0, 1, len(R)), R); hi, lo, ms = C3(cols[0]), C3(cols[1]), C3(MOSSY)
    bump = lambda t, a, p: R[min(m - 1, int(round(t * (m - 1))))] * (.17 * abs(math.sin((a * 3 + t * 1.6 + seed) * math.pi)) - .1 + .16 * fbm(p * .55, seed)[0])
    def col(i, j, p): f = np.clip(.5 + .75 * fbm(p * .9, seed + 3)[0], 0, 1); w = np.clip(((p[1] - P[i][1]) / max(R[i], .1) - moss + .5 * rough(p * .8, seed + 7)[0]) * 2.4, 0, 1); return lerp(lo, hi, f) * (1 - w) + ms * (.8 + .4 * f) * w
    g.tube(P, R, sides, col, None, False, bump)
def boulder():
    """tảng đá lớn cao 15: hai khối tựa nhau, rễ ôm"""
    g = G(); g.rock((0, 6, 0), (8.6, 9.2, 7.6), 21, ROCK, MOSSY, 3, .34, .3); g.rock((7.6, 2.8, 2.4), (5, 4.6, 5.4), 22, ROCK, MOSSY, 2, .3, .3); g.rock((-6.6, 1.6, 4.4), (3.4, 2.8, 3), 23, ROCK, MOSSY, 2)
    for i in range(3): a = i * 1.5 + .4; root(g, [flat3(a) * 2 + UP * 14.6, flat3(a) * 6.8 + UP * 12, flat3(a + .2) * 9 + UP * 5, flat3(a + .1) * 12 - UP], [.5, .8, .7, .4], i, 10, 7)
    return g
def arch():
    """rễ khổng lồ vòng cung, chân trái x = -9, chân phải x = 9, đỉnh cao 8"""
    g = G(); root(g, [(-10, -2, 0), (-8.6, 3, .3), (-3.4, 7, -.4), (3, 7.2, .4), (8.4, 3.2, -.2), (10, -2, 0)], [2.9, 2.2, 1.7, 1.6, 2.2, 3], 1, 24, 14, .4); root(g, [(-9.4, 1.4, .8), (-4, 4.6, 1.8), (1.5, 8.8, .2), (6, 5, -1.7), (9, .5, -1.6)], [.9, .7, .6, .6, .8], 2, 20, 7, .4)
    for i, (s, z) in enumerate(((-1, 2.2), (-1, -2), (1, 2.4), (1, -1.8), (-1, .4), (1, .3))): root(g, [(s * 8.8, 1.2, z * .3), (s * 12, .5, z), (s * (15 + i % 3), -1.2, z * 1.9)], [1.4, .8, .35], 5 + i, 8, 7)
    return g
def root_ring():
    """một phần ba vành rễ khổng lồ quanh sân Mộc Tinh (gốc ở tâm sân, trải 106 độ quanh hướng +Z): vòng trong thấp sát bậc đá, vòng ngoài cao 18-24 thành khán đài gỗ"""
    g = G(); a = arch()
    for r, n, k, y in ((81, 5, 1.15, -.5), (93, 4, 2.3, -.5)):
        for i in range(n): e = ((i + .5) / n - .5) * 1.85; g.join(a, rotY(e), flat3(e) * r + UP * y, k * (1 + .18 * (i * 2 % 3)))
    return g
def grid(m, n): return [t for i in range(m - 1) for j in range(n) for t in ((i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n), (i * n + j, (i + 1) * n + (j + 1) % n, (i + 1) * n + j))]
def old_face(x, y, k=1.0):
    """mặt ông già ngủ khắc trong gỗ, gốc ở sống mũi: hốc mắt khép, lông mày, mũi, miệng mím"""
    e = lambda cx, cy, sx, sy: math.exp(-((x / k - cx) / sx) ** 2 - ((y / k - cy) / sy) ** 2)
    return k * (-1.0 * (e(-1.7, 1, .95, .6) + e(1.7, 1, .95, .6)) + .45 * (e(-1.7, .82, .8, .16) + e(1.7, .82, .8, .16)) + .95 * (e(-1.8, 2.25, 1.5, .45) + e(1.8, 2.25, 1.5, .45)) + 1.35 * e(0, 0, .62, 1.4) - 1.0 * e(0, -2.15, 1.7, .36) + .55 * e(0, -3.1, 1.5, .5) + .35 * (e(-2.6, -.8, .7, 1) + e(2.6, -.8, .7, 1)))
def stump():
    """gốc cổ thụ giữa sân khi Mộc Tinh ngủ: thân xoắn thớ, miệng gãy lởm chởm, mặt khắc nhìn về -Z, rễ tỏa ra"""
    g = G(); n = 64; m = 26; V = []; C = []; hi, lo, ms = C3((124, 108, 84)), C3((48, 42, 37)), C3(MOSSY); top = lambda a: 11 + 2.4 * rough(flat3(a) * 2 + UP * 3, 4)[0] + 1.6 * rough(flat3(a) * 6, 6)[0]
    for i in range(m):
        for j in range(n):
            a = j / n * 6.283; y = -.8 + (top(a) + .8) * i / (m - 1); f = math.atan2(math.sin(a), -math.cos(a)); ridge = abs(math.sin(a * 6.5 + y * .22 + .5 * math.sin(a * 3))) ** .6; calm = min(1, abs(f) / .8) ** 2
            face = old_face(f * 5.8, y - 6.6) if abs(f) < 1 else 0; r = 5.6 + 4.2 * max(0, 1 - y / 4.2) ** 2.2 + (.85 * ridge * (1 + max(0, 1 - y / 4)) - .5) * (.3 + .7 * calm) + .3 * rough(flat3(a) * 6 + UP * y * .6)[0] + face
            V.append(flat3(a) * r + UP * y); k = np.clip(.3 + .6 * ridge * calm + .3 * rough(flat3(a) * 9 + UP * y, 8)[0] + .4 * face, 0, 1); w = np.clip((1.6 - y) * .5 + .7 * rough(flat3(a) * 4 + UP * y * .5, 12)[0], 0, .85) if calm > .5 or y < 1.5 else 0; C.append(lerp(lo, hi, k) * (.6 + .4 * min(1, y / 5 + .3)) * (1 - w) + ms * w)
    g.add(V, grid(m, n), np.array(C).clip(0, 1)); rim = V[-n:]; inner = [p * V3(.72, 1, .72) - UP * (2.2 + 1.2 * rnd(j)) for j, p in enumerate(rim)]
    g.add(rim + inner + [V3(0, 7.2, 0)], grid(2, n) + [(n + j, n + (j + 1) % n, 2 * n) for j in range(n)], np.array([C3((150, 116, 78))] * n + [C3((62, 46, 36))] * n + [C3((30, 24, 22))]))
    for i in range(9): a = i / 9 * 6.283; root(g, [flat3(a) * 4.5 + UP * 3.6, flat3(a) * 8.4 + UP * 2, flat3(a + .14) * 12 + UP * .9, flat3(a + .26) * (17 + 3 * rnd(i, 1)) - UP * 1.2], [1.9, 1.5, 1, .4], 80 + i, 12, 8, .5)
    return g
def ring_steps():
    """bậc đá cổ quanh sân: ba bậc cao 1,2 từ r = 66 tới 75, từng phiến lệch, vài phiến sụp; chừa lối vào ở -Z (rộng 14)"""
    g = G()
    for k in range(3):
        N = 46 + k * 3; r = 67.5 + k * 3
        for i in range(N):
            a = (i + .5) / N * 6.283; z = rnd(i, k, 1); y = 1.2 * (k + 1) - 1.4; tilt = (rnd(i, k, 2) - .5) * .05
            if math.cos(a) < 0 and abs(math.sin(a)) * r < 9: continue
            if z < .07: tilt = .35 if z < .035 else -.35; y -= .5
            g.slab(flat3(a) * r + UP * y, (6.283 * r / N * .97, 2.8, 3.1), (138, 140, 130) if z < .5 else (118, 122, 116), rotY(a) @ rotX(tilt) @ rotZ((rnd(i, k, 3) - .5) * .04), i * 7 + k, .22, MOSSY if rnd(i, k, 4) > .45 else None)
    for i in range(15):                                                                                                                  # cự thạch đứng nghiêng trên bậc trên cùng
        a = i / 15 * 6.283 + .2; h = 8 + 7 * rnd(i, 21)
        if math.cos(a) < 0 and abs(math.sin(a)) * 78 < 17: continue
        if rnd(i, 22) < .25: h *= .4
        g.slab(flat3(a) * 78.5 + UP * (2.2 + h / 2), (3.4 + 1.6 * rnd(i, 23), h, 2), (132, 136, 128), rotY(a) @ rotZ((rnd(i, 24) - .5) * .3) @ rotX((rnd(i, 25) - .5) * .24), 90 + i, .4, MOSSY); g.rock(flat3(a + .04) * 78 + UP * 3.4, (2, 1.1, 1.7), 90 + i, ROCK, MOSSY, 2)
    for i in range(26):
        a = i / 26 * 6.283 + .1; r = 64.5 + 13 * rnd(i, 9)
        if math.cos(a) > 0 or abs(math.sin(a)) * r > 10: g.rock(flat3(a) * r + UP * (3.7 if r > 72 else .3), (1 + rnd(i, 1), .7, 1.1), i, ROCK, MOSSY, 1)
    return g
def pillar():
    """thân cổ thụ chết khổng lồ vây sân Mộc Tinh: bán kính 9, cao 128, thớ sâu, bạnh vè, dây leo to quấn quanh"""
    g = G(); hi, lo, ms = C3((108, 98, 82)), C3((40, 37, 35)), C3(MOSSY); n = 34; H = [-3, 0, 3, 7, 12, 19, 28, 40, 54, 70, 88, 108, 128]; V = []; C = []
    for i, y in enumerate(H):
        for j in range(n):
            a = j / n * 6.283; w = abs(math.sin(a * 3.5 + y * .012 + .4 * math.sin(a * 2))); r = (7.4 - .022 * y + 6.5 * math.exp(-max(0, y) / 7) * (.35 + w)) + 1.5 * w ** .7 - .8 + .7 * rough(flat3(a) * 3 + UP * y * .07, 2)[0]
            k = np.clip(.15 + .8 * w + .35 * rough(flat3(a) * 7 + UP * y * .2, 5)[0], 0, 1); m = np.clip(.9 - y / 26 + .8 * rough(flat3(a) * 3 + UP * y * .15, 9)[0], 0, .9); V.append(flat3(a) * r + UP * y + V3(math.sin(y * .03) * 2.4, 0, math.cos(y * .025) * 2)); C.append((lerp(lo, hi, k) * (1 - m) + ms * m) * (.6 + .4 * min(1, max(0, y) / 10 + .2)))
    g.add(V, grid(len(H), n), np.array(C).clip(0, 1))
    for i in range(7): a = i / 7 * 6.283 + .2; root(g, [flat3(a) * 7 + UP * 9, flat3(a) * 12 + UP * 4.6, flat3(a + .12) * 18 + UP * 1.6, flat3(a + .25) * 25 - UP * 1.5], [2.6, 2.3, 1.5, .5], 200 + i, 12, 9, .5)
    for i in range(3): b = i * 2.1; root(g, [flat3(b + t * 4.2) * (9.4 + 5 * math.exp(-t * 6)) + UP * (t * 96 - 1) + V3(math.sin(t * 2.88) * 2.4, 0, math.cos(t * 2.4) * 2) for t in np.linspace(0, 1, 9)], [1.3, 1, .8, .5], 210 + i, 34, 7, .4)
    return g
def thorn():
    """ác mộng: chùm gai đen tím mọc từ rễ héo; phần sáng là mesh BamThornGlow"""
    g = G(); dk = ((74, 58, 84), (26, 20, 34))
    for i in range(8): o = flat3(i * 2.4); h = 3 + 5.5 * rnd(i, 1) if i else 10; root(g, [o * .6 - UP, o * 1.5 + UP * h * .45, o * (1.2 + 1.6 * rnd(i, 2)) + UP * h], [.95, .6, .04], 100 + i, 8, 6, 9, dk)
    for i in range(5): o = flat3(i * 1.26 + .6); root(g, [o * .8 + UP * .4, o * 3 + UP * .5, o * 6.5 - UP * .8], [.7, .45, .15], 120 + i, 7, 6, 9, dk)
    return g
def thorn_glow():
    g = G()
    for i in range(7): o = flat3(i * 2.1 + .5) * (1.2 + .7 * rnd(i, 1)); g.tube([o + UP * (.3 + rnd(i, 2)), o * 1.15 + UP * (1.6 + 2 * rnd(i, 3)), o * 1.1 + UP * (2.6 + 3 * rnd(i, 3))], [.24, .17, .01], 5, lambda i, j, p: C3((190, 120, 255)))
    return g

# ===== Cổng, miếu =====
def lash(g, c, d, r, n=4):
    """dây mây quấn chỗ buộc"""
    d = unit(d)
    for i in range(n): g.tube([c + d * (.32 * (i - n / 2)), c + d * (.32 * (i - n / 2) + .26)], [r, r], 12, WHITE, (4, [.62, .66], HUSK), True)
def fence():
    """đoạn rào tre dài 8 dọc trục X: cọc cắt phẳng, hai thanh ngang"""
    g = G()
    for i in range(5): x = -4 + 2 * i; pole(g, (x, -.5, 0), (x, 3.4 + .4 * (i % 2), 0), .3, i, 8, 1.6)
    for y in (1.0, 2.5): pole(g, (-4.3, y, .36), (4.3, y, .36), .17, 9, 6, 2.2)
    return g
def portal():
    """cổng dịch chuyển rộng 12, cao 11: hai trụ bó ba thân tre, xà cong; ô giữa để trống cho mặt cổng sáng"""
    g = G()
    for s in (-1, 1):
        for k, (dx, dz, h) in enumerate(((0, 0, 12.5), (.95, .45, 11), (.3, -.95, 9.8))): pole(g, (s * (6.2 + dx), -1, dz), (s * (6 + dx * .8), h, dz), .55 - .06 * k, k, 9, 2.6)
        for y in (2.2, 6.4, 10.2): lash(g, V3(s * 6.6, y, 0), UP, 1.45)
        stone(g, (s * 7, .3, .2), (1.9, 1.2, 1.7), 6 + s); g.tube([V3(s * 8.1, y, 0) for y in (10.4, 9.12, 9.1, 8.9, 8.55, 8.1, 7.6, 7.3, 7.14)], [.06, .06, .15, .46, .66, .72, .6, .36, .06], 14, WHITE, (4, [1, .95, .9, .8, .7, .55, .4, .3, .2], HUSK))  # đèn lồng đan nan, tròn mượt
    pole(g, (-8.6, 10.7, 0), (8.6, 10.7, 0), .5, 4, 9, 2.6, 1.2); pole(g, (-7.6, 11.7, .2), (7.6, 11.7, .2), .36, 5, 8, 2.4, 1.6); return g
def great_gate():
    """cổng Bìa Rừng: hai bó tre khổng lồ chụm vào nhau trên cao 62, chân cách nhau 34; đá và rễ ôm chân"""
    g = G()
    for s in (-1, 1):
        stems = []
        for k, (dx, dz, r) in enumerate(((0, 0, 2.3), (3.8, 1.6, 1.8), (.9, 3.7, 1.6), (2.4, -3.3, 1.5))):
            n = 11; Q = []; R = []; U = []; C0 = curve([V3(s * (17 + dx), -1.5, dz), V3(s * (15 + dx * .7), 34, dz * .7), V3(s * 7, 54 + 2 * k, dz * .5), V3(-s * (6 + 3 * k), 60 + 3 * k - 5 * (k == 3), dz * .5)], 60)
            for i in range(n):
                for u in (0, .04, .5, .96): t = (i + u) / n; j = t * 59; a = int(j); Q.append(lerp(C0[a], C0[min(59, a + 1)], j - a)); R.append(r * (1.07 if u == 0 else .98) * (1 - .55 * t ** 1.6)); U.append(-(i + u) * .5)
            stems.append((C0, r))
            for a, b, cell in ((0, 9, FOOT), (8, 21, DIM), (20, 44, SUN)): g.tube(Q[a:b], R[a:b], 12, WHITE, (4, U[a:b], cell))
        for y in (7, 19, 32):                                                                              # vòng mây ôm vừa khít bó thân ở độ cao đó
            pts = [(C[np.argmin(np.abs(C[:, 1] - y))], r) for C, r in stems]; c = np.mean([p for p, _ in pts], 0); lash(g, V3(c[0], y, c[2]), V3(-s * .06, 1, 0), max(math.hypot(p[0] - c[0], p[2] - c[2]) + r * (1 - .4 * y / 60) for p, r in pts) * .97, 6)
        stone(g, (s * 24, 2.2, 1), (5, 4.4, 4.6), 41 + s, 3); stone(g, (s * 21, .8, -5.4), (3, 2.2, 2.6), 44 + s); fern(g, s * 15, -5, .9, 2); fern(g, s * 27, -4, 1.1, 3)
        for i in range(5): a = i * 1.2; c = V3(s * 19, 0, 0); creep(g, [c + flat3(a) * 4 + UP * 4.5, c + flat3(a) * 7 + UP * 1.4, c + flat3(a + .2) * 11 - UP], [1.1, .9, .3], 140 + i, 9, 8)
    for i in range(46):
        s = -1 if i % 2 else 1; t = rnd(i, 1); p = V3(s * (13 - 22 * t), 50 + 13 * t + 3 * rnd(i, 2), (rnd(i, 3) - .5) * 8); a = rnd(i, 4) * 6.283; o = flat3(a); g.side(p, o, UP, 13, 9, SPRAY if i % 3 else SHADY, unit(UP + o * .5))
        if i % 3 == 0: g.card(p - UP * 14, V3(math.cos(a), 0, -math.sin(a)) * 4, UP * 14, HANG, soft=unit(UP * .5 + o))
    return g
def arena_gate():
    """cổng sân Mộc Tinh rộng 22: rễ già xoắn vào nhau thành vòm, giữa vòm là mặt gỗ ngủ"""
    g = G()
    for s in (-1, 1):
        root(g, [(s * 12.5, -2, 0), (s * 11.6, 6, .4), (s * 10, 13, -.3), (s * 5, 18, 0), (-s * 1.5, 19.4, .3)], [2.6, 1.9, 1.7, 1.5, 1], 60 + s, 24, 13, .35); root(g, [(s * 14.6, -1.5, 1.2), (s * 10.4, 5, -1.4), (s * 11.2, 11, 1.3), (s * 6.6, 16.2, -1.1), (0, 20.8, .4)], [1.5, 1.1, 1, .9, .5], 64 + s, 22, 9, .35)
        for i in range(4): c = V3(s * 12.6, 0, 0); o = flat3(i * 1.5 + .4); root(g, [c + UP * 2, c + o * 4 + UP * .8, c + o * 8 - UP], [1.3, .8, .3], 70 + i, 8, 7)
    for i, (p, q) in enumerate((((-10, 12.6), (6, 21.6)), ((10, 12.8), (-6, 21.8)), ((-9.6, 14.6), (9.6, 13.4)), ((-8, 17), (4, 11.4)), ((8, 17.4), (-3.6, 11.2)))):   # rễ quấn quanh và sau mặt gỗ
        m_ = V3((p[0] + q[0]) / 2, 0, 0); side = 1 if i < 3 else -1; root(g, [V3(p[0], p[1], .2), V3(p[0] * .55, lerp(p[1], q[1], .3) + 2.6 * side, -.9), V3(m_[0] * .5, 17.4 + 5.6 * side, -.9), V3(q[0] * .7, lerp(p[1], q[1], .8) + 1.6 * side, -.6), V3(q[0] * 1.5, q[1] - 1, .4)], [.12, 1.2, 1.1, .9, .1], 170 + i, 22, 9, .5)
    n = 40; m = 16; V = []; C = []; hi, lo = C3((172, 138, 98)), C3((44, 34, 30))
    for i in range(m):
        for j in range(n):
            q = i / (m - 1); a = -j / n * 6.283; x, y = math.sin(a) * q * 5.8, math.cos(a) * q * 6.2; f = old_face(x, y - .1, 1.08) + .16 * math.sin(x * 5 + y * .7); V.append(V3(x, 17.4 + y, -1.2 - 2.6 * (max(0, 1 - q * q)) ** .7 * 1 + 1.4 * q ** 6 - f)); C.append(lerp(lo, hi, np.clip(.55 + .5 * f + .25 * rough(V3(x * 2, y * .7, 0), 3)[0], 0, 1)) * (1 - .4 * q ** 4))
    T = np.array(grid(m, n)); V = np.array(V); f = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]); g.add(V, T if f[:, 2].sum() < 0 else T[:, ::-1], np.array(C).clip(0, 1)); return g
def shrine():
    """miếu cổ trong Rừng Sâu: bệ đá ba bậc, bốn cột, mái cong sụp một góc, rễ khổng lồ trùm qua; mặt trước -Z, cao 18"""
    g = G(); st = (128, 130, 122); wd = (104, 62, 48); tile = (96, 66, 56)
    for k in range(3): g.slab((0, .2 + .9 * k, 0), (17 - 3 * k, 1.1, 15 - 3 * k), st, None, k, .2, MOSSY if k else None)
    for x in (-1, 1):
        for z in (-1, 1): g.slab((x * 4.3, 3, z * 3.6), (1.9, .7, 1.9), st, None, x + z, .15); g.tube([(x * 4.3, 3, z * 3.6), (x * 4.4, 7, z * 3.6), (x * 4.2, 11.2 - (x > 0 and z < 0) * 1.6, z * 3.5)], [.68, .64, .6], 9, lambda i, j, p: C3(wd) * (.65 + .5 * rnd(j, i)))
    g.slab((0, 6.6, 3.7), (8.4, 7, .6), (150, 136, 108), None, 4, .1); g.slab((0, 4.4, 1.2), (3.6, 2.4, 2.4), st, None, 5, .15, MOSSY); g.slab((0, 6.2, 1.3), (2.2, 1.6, 1), (92, 96, 92), None, 6, .12); lean = rotZ(-.11) @ rotX(.05); pv = V3(0, 12, 0)
    for z in (-1, 1):
        for r in range(7):
            for c in range(12):
                if (z < 0 and c > 8 and r < 3 + (c > 10)) or rnd(r, c, z) < .045: continue
                u = (c + .5) / 6 - 1; f = r / 6; w = 7.2 - 2.4 * f; p = V3(u * w, -.4 + 4.6 * f ** 1.35 + 1.5 * abs(u) ** 3 * (1 - f), z * (6.4 * (1 - f) + .3)); g.slab(lean @ p + pv, (w / 6 * .97, .3, 1.5), tuple(int(q * (.8 + .4 * rnd(r, c, z, 1))) for q in tile), lean @ rotX(z * (.42 + .3 * f)), r * 13 + c, .1, MOSSY if rnd(r, c, z, 2) > .72 else None)
    g.slab(lean @ V3(0, 4.7, 0) + pv, (10.4, .9, .9), (110, 84, 70), lean, 9, .15)
    for i, (x0, x1) in enumerate(((-9, 5), (-3, 11), (7, -6))): root(g, [V3(x0, -1.5, 7 - 2 * i), V3(x0 * .8, 9, 5.6 - i), V3(lerp(x0, x1, .45), 17.8 + .5 * i, 1.2 - i), V3(x1 * .8, 12.4, -5.2 + i), V3(x1 * 1.05, 4, -7.4 + i), V3(x1 * 1.3, -1.5, -9 + 2 * i)], [2.2, 1.6, 1.25, 1.1, .9, .5], 90 + i, 26, 11, .3)
    for i in range(6): g.rock(flat3(i * 1.1) * 10 + UP * .2, (1.4, .9, 1.1), 70 + i, ROCK, MOSSY, 1)
    return g
def guardian():
    """nghê đá canh rừng: ngồi chầu trên bệ, cao 16, rêu phủ, vỡ một bên tai, rễ quấn; nhìn về -Z"""
    g = G(); s = (142, 146, 136), (72, 78, 76); R = lambda c, r, sd, d=3: g.rock(c, r, sd, s, MOSSY, d, .12, .62); L = lambda P, Rr, sd: root(g, P, Rr, sd, 12, 11, .75, s)
    g.slab((0, .7, 0), (9, 2, 12), (122, 126, 118), None, 1, .3, MOSSY); g.slab((0, 2.1, 0), (7.8, 1, 10.8), (134, 138, 128), None, 2, .25); L([(0, 3.4, 3.4), (0, 6.4, 2.6), (0, 9.6, -.6), (0, 11, -2)], [2.7, 2.9, 2.3, 1.7], 1)
    for x in (-1, 1):
        L([(x * 1.5, 8.6, -1.6), (x * 1.8, 5.8, -3), (x * 1.8, 3, -3.4)], [1.2, .9, .85], 3); R((x * 1.8, 2.9, -4), (1, .55, 1.3), 5, 2); L([(x * 1.8, 5.6, 3), (x * 2.7, 5, .6), (x * 2.5, 3, .8)], [1.7, 1.35, .9], 4); R((x * 2.5, 2.9, -.4), (1, .5, 1.6), 6, 2); R((x * 1.15, 13.45, -4.75), (1.05, .42, .72), 15 + x, 2)
        g.rock((x * 1.02, 12.95, -4.86), (.62, .36, .3), 19, ((44, 46, 46), (26, 28, 30)), MOSSY, 2, .05, 9); g.rock((x * 1.02, 12.95, -5.08), (.2, .17, .14), 19, ((206, 160, 84), (170, 120, 60)), MOSSY, 1, .02, 9)
        for k in range(4): L([(x * 1.8, 12.6 - k * 1.1, -1.4), (x * (2.6 + .3 * k), 12.8 - k * 1.3, .2), (x * (2.3 + .3 * k), 12.2 - k * 1.5, 1.7)], [.75, .55, .12], 20 + k)
    L([(-1.6, 14.2, -2.4), (-2.3, 15.6, -1.6), (-2.2, 16.6, -.6)], [.7, .5, .06], 9); R((0, 12.6, -2.8), (2.5, 2.3, 2.3), 11); R((0, 11.7, -4.9), (1.75, 1.15, 1.4), 12); R((0, 10.4, -4.4), (1.5, .55, 1.3), 13, 2); R((0, 12.6, -6), (.65, .5, .45), 14, 2)
    for k in range(6): x = (k - 2.5) * .45; g.tube([(x, 11, -5.9), (x, 10.6, -5.95)], [.14, .02], 5, lambda i, j, p: C3((176, 176, 160)))
    L([(0, 5, 5), (0, 8, 6), (0, 11, 5)], [.9, .9, .15], 17); root(g, [(-5, -1, 5), (-3.4, 5, 3.4), (.4, 8.6, 3), (3.2, 5.4, -.6), (4.6, 1.4, -3), (6.4, -1, -4)], [.9, .7, .6, .5, .45, .2], 18, 18, 8, .3); return g

SOFT = {'BamFence': fence, 'BamLog': log, 'BamShoot': shoot, 'BamBoulder': boulder, 'BamRootRing': root_ring, 'BamStump': stump, 'BamRing': ring_steps, 'BamThorn': thorn, 'BamThornGlow': thorn_glow, 'BamGate': portal, 'BamGreatGate': great_gate, 'BamArenaGate': arena_gate, 'BamShrine': shrine, 'BamGuardian': guardian, 'BamPillar': pillar,
        'BamLone': lone, 'BamLoneFar': lambda: lone(1), 'BamBand': band}
for _i in range(3): SOFT[f'BamSkirt{_i + 1}'] = lambda v=_i: skirt(v)
for _k in CLUMPS: SOFT['BamClump' + _k] = lambda k=_k: clump(k); SOFT[f'BamClump{_k}Far'] = lambda k=_k: clump(k, 1)
