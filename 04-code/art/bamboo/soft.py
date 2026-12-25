"""Tre khổng lồ, lá, đá, rễ, đấu trường, cổng, miếu: mesh mềm có UV dựng bằng geo.py. build_bamboo.py gọi SOFT."""
from geo import *
ROCK = ((150, 154, 146), (74, 80, 80)); MOSSY = (74, 94, 48); BROWN = ((112, 101, 82), (50, 46, 41)); W1 = np.ones(3); INK = (36, 28, 44)
def flat3(a): return V3(math.sin(a), 0, math.cos(a))

def culm(g, x, z, h, r0, lean, yaw, seed, sides=10, fine=True, wrap=2, seg0=4.0, seg1=7.5):
    """một cây tre: gốc to, lóng dài dần rồi ngắn lại, mắt gồ, ngọn cong về hướng yaw (0 = -Z). Trả về hàm vị trí và bán kính theo t"""
    d = V3(-math.sin(yaw), 0, -math.cos(yaw)); w = V3(d[2], 0, -d[0])
    at = lambda t: V3(x, -1, z) + UP * (h * (t - .16 * max(0, t - .55) ** 2 / .45 ** 2)) + d * (lean * t ** 3) + w * (h * .012 * math.sin(t * 5 + seed))
    rad = lambda t: r0 * (1 + .22 * max(0, 1 - t * 14)) * (1 - .3 * t) * (1 if t < .6 else max(.12, 1 - ((t - .6) / .4) ** 1.4 * .88))
    P, R, U = [], [], []; y = 0.0; k = 0
    while y < h - 1:
        L = min(h - y, (seg0 + (seg1 - seg0) * min(1, y / (h * .3))) * (1 if y < h * .7 else .75) * (.9 + .2 * rnd(seed, k))); r = rad(y / h); v = -k * .5
        P.append(at(y / h)); R.append(r * (1.07 if fine else 1)); U.append(v)
        if fine and L > 1.5: P += [at((y + .16 * r0) / h), at((y + L * .5) / h), at((y + L - .13 * r0) / h)]; R += [r * .99, r * .965, r * .985]; U += [v - .02, v - .25, v - .482]
        y += L; k += 1
    P.append(at(1)); R.append(rad(1) * .4); U.append(-k * .5); hs = np.array([p[1] for p in P])
    def col(i, j, p):                                                       # gốc sẫm, rêu bò lên
        m = min(1, max(0, 1 - hs[i] / (5 * r0 + 3)) * 1.5 * (.5 + .6 * rnd(seed, j, i))); return W1 * (.62 + .38 * min(1, hs[i] / 9 + .15)) * (1 - m) + np.array([.46, .6, .32]) * m * .9
    g.tube(P, R, sides, col, (wrap, U)); return at, rad
def limb(at, rad, seed, lo, n, L0, i):
    """cành thứ i: gốc, hướng, dài, đường võng"""
    t = lo + (1 - lo) * ((i + rnd(seed, i)) / n) ** .8; b = at(min(t, .995)); a = i * 2.39996 + seed; o = flat3(a); L = L0 * (1.15 - .65 * t) * (.75 + .5 * rnd(seed, i, 1)); up = .5 + .3 * rnd(seed, i, 2)
    return a, o, L, lambda s: b + o * (rad(t) * .7 + L * s) + UP * (L * (up * s - 1.05 * s * s))
def crown(g, at, rad, seed, lo, n, L0, card=9.0, drop=.35):
    """thẻ lá dọc các cành; lá trong sẫm, lá ngoài sáng"""
    for i in range(n):
        a, o, L, q = limb(at, rad, seed, lo, n, L0, i); k = max(2, int(round(L / (card * .42))))
        for j in range(k):
            s0 = .1 + .8 * j / k; p = q(s0); e = a + (rnd(seed, i, j, 3) - .5) * 1.7; d = unit(unit(q(s0 + .12) - p) + flat3(e) * .7); c = np.array([1, 1, .94]) * (.58 + .42 * (j / k) ** .7) * (.86 + .22 * rnd(seed, i, j)); side = unit(np.cross(d, UP)); roll = (rnd(seed, i, j, 4) - .5) * 1.5
            g.side(p, d, UP * math.cos(roll) + side * math.sin(roll), card * (.8 + .45 * rnd(seed, i, j, 5)), card * .85, SPRAY, c, unit(UP * .8 + o * .6))
            if rnd(seed, i, j, 6) < drop: g.card(p - UP * card * 1.05, V3(math.cos(e), 0, -math.sin(e)) * card * .42, UP * card * 1.1, HANG, c * .94, unit(UP * .6 + o * .6))
def branches(g, at, rad, seed, lo, n, L0):
    for i in range(n): q = limb(at, rad, seed, lo, n, L0, i)[3]; g.tube([q(s) for s in (0, .4, .85)], [.2, .13, .05], 3, lambda i, j, p: W1 * .8, (1, [.1, .3, .45]))

GIANTS = {'A': (134, 2.35, 17, 40, 18), 'B': (112, 1.85, 20, 34, 16)}      # cao, bán kính gốc, độ ngả ngọn, số cành, dài cành
def giant(v, part):
    h, r, lean, n, L = GIANTS[v]; s = ord(v); g = G(); body = G(); at, rad = culm(body, 0, 0, h, r, lean, 0, s, 12 if part == 'near' else 6, part == 'near', 2)
    if part == 'leaf': crown(g, at, rad, s, .4, n, L, 9.5); return g
    if part == 'near': branches(body, at, rad, s, .4, n, L)
    return body
WALL = ((-2.6, .4, 86, 1.25, 17), (1.1, -1.2, 70, .95, 14), (3.4, 1.2, 58, .72, 12), (-.6, 2.4, 47, .5, 9), (4.9, -.9, 38, .38, 8))
def wall(part):
    g = G()
    for i, (x, z, h, r, lean) in enumerate(WALL):
        b = G(); at, rad = culm(b, x, z, h, r, lean, (rnd(i, 3) - .5) * 1.3, 40 + i, (9, 8, 7, 6, 6)[i] if part == 'near' else 4, part == 'near', 1, 3, 6)
        if part == 'leaf': crown(g, at, rad, 40 + i, max(.34, 22 / h), 15 - i, 11 - i, 8.4 - i * .5, .4); continue
        if part == 'near': branches(b, at, rad, 40 + i, max(.34, 22 / h), 15 - i, 11 - i)
        g.join(b)
    return g
def bush(part):
    """tre non, tre lùn: khóm thân mảnh cao 7-15, lá dày sát đất"""
    g = G()
    for i in range(9):
        a = i * 2.4; o = flat3(a) * (.5 + 2.2 * rnd(i, 1)); h = 7 + 8 * rnd(i, 2); b = G(); at, rad = culm(b, o[0], o[2], h, .16, h * .42, a + math.pi, i, 4, False, 1, 1.6, 2.2)
        if part == 'leaf': crown(g, at, rad, i, .16, 7, 3.6, 4.4, .5)
        else: g.join(b)
    return g
def fern():
    g = G()
    for i in range(11):
        o = flat3(i * 2.39996); L = 3.6 + 2 * rnd(i, 1); g.card(o * .15 - UP * .3, V3(o[2], 0, -o[0]) * L * .42, o * L * .75 + UP * L * (.95 - .5 * i / 11), FERN, W1 * (.7 + .4 * rnd(i, 2)), unit(UP + o * .4), -.22)
    return g
def grass():
    """cỏ lá tre mọc bụi: thẻ chùm lá lật ngược"""
    g = G()
    for i in range(6): o = flat3(i * 2.4) * .8; g.card(o + UP * 2.9, V3(math.cos(i * 1.05), 0, math.sin(i * 1.05)) * 1.5, UP * -3.2 + o * .1, HANG, W1 * (.72 + .3 * rnd(i, 4)), UP)
    return g
def litter():
    g = G()
    for i in range(5): a = i * 1.7; o = flat3(a) * (3.2 if i else 0) + UP * (.34 + .03 * i); y = flat3(-a) * 6.8; g.card(o - y / 2, V3(math.cos(a), 0, math.sin(a)) * 3.4, y, LITTER, W1 * (.7 + .25 * rnd(i, 1)), UP)
    return g
def splinter(g, p, d, r, seed, n=9):
    """chỗ gãy: nan tre tua tủa"""
    d = unit(d); s = unit(np.cross(d, V3(.3, .2, 1))); u = np.cross(s, d); UVS = [(.4, .3), (.5, .3), (.45, .2)]
    for i in range(n):
        a = i / n * 6.283; o = s * math.cos(a) + u * math.sin(a); L = r * (1 + 2.6 * rnd(seed, i)); w = np.cross(d, o) * r * .34; b = p + o * r * .92 - d * r * .4; e = b + d * (L + r * .4) + o * r * .25 * rnd(seed, i, 2)
        for q, k in (([b - w, b + w, e], .95), ([b + w, b - w, e], .7)): g.add(q, [(0, 1, 2)], C3((226, 206, 154)) * k, UVS)
def pole(g, a, b, r, seed, sides=10, seg=4.0, bow=0.0, taper=.15, dead=False, moss=0.0):
    """thân tre thẳng hoặc võng từ a tới b"""
    a, b = np.asarray(a, float), np.asarray(b, float); n = max(2, int(np.linalg.norm(b - a) / seg)); Q = []; R = []; U = []; base = np.array([.9, .77, .53] if dead else [.95, .9, .7])
    for i in range(n):
        for s in (0, .05, .5, .95): t = (i + s) / n; Q.append(lerp(a, b, t) + UP * bow * math.sin(math.pi * t)); R.append(r * (1.08 if s == 0 else .98) * (1 - taper * t)); U.append(-(i + s) * .5)
    def col(i, j, p): m = min(1, max(0, (p[1] - Q[i][1]) / R[i] - .3) * 1.7 * (.6 + .5 * rnd(i, j))) * moss; return base * (.66 + .34 * min(1, max(0, p[1]) / 5 + .1)) * (.86 + .2 * rnd(seed, j, i // 4)) * (1 - m) + np.array([.42, .58, .28]) * m
    g.tube(Q, R, sides, col, (max(1, round(r)), U), True); return Q
def broken():
    """tre khổng lồ gãy: gốc còn đứng 26 stud, phần ngọn gục chống xuống đất, quanh gốc là mấy thân khô"""
    g = G(); pole(g, (0, -1, 0), (.8, 26, .4), 1.95, 1, 11, 8, 0, .2, True); splinter(g, V3(.8, 25.6, .4), UP, 1.55, 3); a, b = V3(1.6, 24.8, .8), V3(33, .8, 9)
    pole(g, a, b, 1.5, 2, 9, 5, -3, .65, True, .8); splinter(g, a, a - b, 1.35, 5)
    for i, (x, z, h) in enumerate(((-3.4, 1.8, 11), (-2.2, -2.6, 7), (3.2, -2.4, 5))): r = .8 - .12 * i; pole(g, (x, -1, z), (x * 1.1, h, z), r, 5 + i, 7, 3, 0, .1, True); splinter(g, V3(x * 1.1, h - .2, z), UP, r, i + 11, 6)
    return g
def log():
    """thân tre đổ dài 46 dọc trục X, bắc qua suối, lưng phủ rêu"""
    g = G(); a, b = V3(-23, 2.1, 0), V3(23, 1.6, 1.4); pole(g, a, b, 2.1, 3, 12, 6.6, .9, .24, True, 1); splinter(g, a, a - b, 2, 1, 11); splinter(g, b, b - a, 1.5, 2, 9); return g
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
def rocks():
    g = G()
    for i, (x, z, rx, ry, rz) in enumerate(((0, 0, 3.3, 2.9, 2.9), (3.5, 1.3, 2, 1.6, 2.1), (-2.7, 2.1, 1.7, 1.3, 1.5), (-1.2, -2.8, 1.1, .8, 1.2))): g.rock((x, ry * .42, z), (rx, ry, rz), 3 + i, ROCK, MOSSY, 3 if i < 1 else 2)
    return g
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
def root_low():
    """rễ nổi viền trảng: chùm rễ thấp bò trên đất dài 14"""
    g = G()
    for i in range(5): z = (i - 2) * 1.5; root(g, [(-7, -.7, z * .3), (-3, .35, z * .7 + .8 * math.sin(i * 2)), (2, .5, z + .9 * math.sin(i * 3)), (6, .1, z * 1.6), (8.5, -.9, z * 2)], [.3, .75, .6, .42, .2], 30 + i, 11, 7, .5)
    for i in range(4): g.rock((-4 + 3 * i, .1, 2.2 * math.sin(i * 2.6)), (.9, .55, .8), 60 + i, ROCK, MOSSY, 1)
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
def lash(g, c, d, r, n=4, seed=0):
    """dây mây quấn chỗ buộc"""
    d = unit(d)
    for i in range(n): g.tube([c + d * (.32 * (i - n / 2)), c + d * (.32 * (i - n / 2) + .26)], [r, r], 12, lambda i, j, p: C3((120, 92, 58)) * (.75 + .3 * rnd(i, j, seed)), None, True)
def portal():
    """cổng dịch chuyển rộng 12, cao 11: hai trụ bó ba thân tre, xà cong; ô giữa để trống cho mặt cổng sáng"""
    g = G()
    for s in (-1, 1):
        for k, (dx, dz, h) in enumerate(((0, 0, 12.5), (.95, .45, 11), (.3, -.95, 9.8))): pole(g, (s * (6.2 + dx), -1, dz), (s * (6 + dx * .8), h, dz), .55 - .06 * k, k, 9, 2.6)
        for y in (2.2, 6.4, 10.2): lash(g, V3(s * 6.6, y, 0), UP, 1.45)
        g.rock((s * 7, .3, .2), (1.9, 1.2, 1.7), 6 + s, ROCK, MOSSY, 2); m = M(); m.tube([(0, 0, 0), (0, -1.4, 0)], .07, INK, 4); m.lathe([(.12, 0), (.62, -.35), (.72, -1), (.62, -1.6), (.15, -1.95)], 8, (255, 176, 78), c=(0, -1.3, 0)); g.flat(m, t=(s * 8.1, 10.4, 0))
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
            g.tube(Q, R, 11, lambda i, j, p: np.array([.96, .97, .86]) * (.6 + .4 * min(1, max(0, p[1]) / 9 + .1)), (2, U)); stems.append((C0, r))
        for y in (7, 19, 32):                                                                              # vòng mây ôm vừa khít bó thân ở độ cao đó
            pts = [(C[np.argmin(np.abs(C[:, 1] - y))], r) for C, r in stems]; c = np.mean([p for p, _ in pts], 0); lash(g, V3(c[0], y, c[2]), V3(-s * .06, 1, 0), max(math.hypot(p[0] - c[0], p[2] - c[2]) + r * (1 - .4 * y / 60) for p, r in pts) * .97, 6)
        g.rock((s * 24, 2.2, 1), (5, 4.4, 4.6), 41 + s, ROCK, MOSSY, 3); g.rock((s * 21, .8, -5.4), (3, 2.2, 2.6), 44 + s, ROCK, MOSSY, 2)
        for i in range(5): a = i * 1.2; c = V3(s * 19, 0, 0); root(g, [c + flat3(a) * 4 + UP * 4.5, c + flat3(a) * 7 + UP * 1.4, c + flat3(a + .2) * 11 - UP], [1.1, .9, .3], 140 + i, 9, 8)
    return g
def great_gate_leaf():
    g = G()
    for i in range(46):
        s = -1 if i % 2 else 1; t = rnd(i, 1); p = V3(s * (13 - 22 * t), 50 + 13 * t + 3 * rnd(i, 2), (rnd(i, 3) - .5) * 8); a = rnd(i, 4) * 6.283; o = flat3(a); k = .62 + .4 * rnd(i, 5); g.side(p, o, UP, 13, 11, SPRAY, W1 * k, unit(UP + o * .5))
        if i % 3 == 0: g.card(p - UP * 14, V3(math.cos(a), 0, -math.sin(a)) * 5.4, UP * 14, HANG, W1 * k * .92, unit(UP * .5 + o))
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

SOFT = {'BamWall': lambda: wall('near'), 'BamWallFar': lambda: wall('far'), 'BamWallLeaf': lambda: wall('leaf'), 'BamBush': lambda: bush('near'), 'BamBushLeaf': lambda: bush('leaf'), 'BamFern': fern, 'BamGrass': grass, 'BamLitter': litter, 'BamBroken': broken, 'BamLog': log, 'BamShoot': shoot,
        'BamRock': rocks, 'BamBoulder': boulder, 'BamRoot': arch, 'BamRootLow': root_low, 'BamStump': stump, 'BamRing': ring_steps, 'BamThorn': thorn, 'BamThornGlow': thorn_glow, 'BamGate': portal, 'BamGreatGate': great_gate, 'BamGreatGateLeaf': great_gate_leaf, 'BamArenaGate': arena_gate, 'BamShrine': shrine, 'BamGuardian': guardian, 'BamPillar': pillar}
for _v in GIANTS:
    for _p, _n in (('near', ''), ('far', 'Far'), ('leaf', 'Leaf')): SOFT['BamGiant' + _v + _n] = lambda v=_v, p=_p: giant(v, p)
