"""Dựng mọi mesh cảnh vật -> src/shared/MeshData/World*.luau.  Chạy: python3 art/world/build_world.py [Tên ...]
Mặt trước của công trình nhìn về +Z cục bộ (server cũng đặt thế); thuyền và chim nhìn về -Z."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
TILE = [(222, 104, 70), (194, 78, 58), (146, 52, 52)]; CREAM = (255, 238, 204); GILT = (255, 200, 88); GILTD = (206, 142, 58)
STONE = [(220, 226, 224), (180, 192, 198), (128, 142, 160)]; LEAF = [(156, 212, 98), (94, 174, 88), (50, 124, 84)]
WOOD = [(214, 164, 106), (158, 102, 64), (104, 66, 46)]; RED = [(226, 84, 62), (196, 52, 44), (140, 34, 40)]
JADE = [(160, 228, 196), (96, 188, 162), (50, 134, 130)]; INK = (24, 60, 74); PINK = [(255, 214, 224), (255, 158, 186), (226, 104, 146)]
BRZ = (92, 56, 44); BRZL = (255, 226, 156); BRZM = (232, 178, 98); WHITE = (255, 255, 255)

# ---------- kiến trúc ----------
def roof(w, d, h, ridge, curl=1.0, tier=None, m=None, y0=0.0, lift=None, ns=8, nv=4):
    """Mái đao cong: w x d là mép mái, ridge là nửa dài bờ nóc, bốn góc vểnh"""
    m = m or M(); lift = h * .42 if lift is None else lift
    per = []                                              # chu vi: 4 cạnh, mỗi cạnh ns đoạn
    cor = [(-1, 1), (1, 1), (1, -1), (-1, -1)]
    for e in range(4):
        a, b = cor[e], cor[(e + 1) % 4]
        for i in range(ns): per.append((lerp(a, b, i / ns), i / ns))
    def pt(k, v, dy=0.0):
        (q, f) = per[k % len(per)]; c = abs(f * 2 - 1) ** 3 if k % ns else 1.0
        out = 1 + .1 * c * (1 - v) ** 2 * curl
        ex, ez = q[0] * w / 2 * out, q[1] * d / 2 * out; rx = max(-ridge, min(ridge, ex)); sag = 1 - (1 - v) ** 1.0
        x = ex + (rx - ex) * sag; z = ez * (1 - sag); y = y0 + h * (v ** 1.55 * .86 + v * .14) + lift * curl * c * (1 - v) ** 2.2
        return V3(x, y + dy, z)
    N = len(per); V = []; F = []; C = []
    for i in range(nv + 1):
        for k in range(N): V.append(pt(k, i / nv))
    for i in range(nv):
        for k in range(N):
            F.append((i * N + k, i * N + (k + 1) % N, (i + 1) * N + (k + 1) % N, (i + 1) * N + k))
            C.append(TILE[2] if i == 0 and k % 2 else TILE[0] if k % 2 == 0 else TILE[1])
    m.add(V, F, C, False)
    U = [pt(k, 0, -.045 * h - .25) for k in range(N)]; T = [pt(k, 0) for k in range(N)]                       # diềm và gầm mái
    m.add(T + U, [(k, N + k, N + (k + 1) % N, (k + 1) % N) for k in range(N)], [GILT if k % 2 else CREAM for k in range(N)], False)
    U2 = [u * V3(.72, 1, .72) + V3(0, .06 * h, 0) for u in U]
    m.add(U + U2, [(k, N + k, N + (k + 1) % N, (k + 1) % N) for k in range(N)], RED[2], False)
    th = max(.18, h * .05)
    for e in range(4):                                    # bờ guột + đầu đao cuộn
        k = e * ns; q = 3 if nv == 1 else 6; P = [pt(k, v, th * .6) for v in np.linspace(0, 1, q)]; dr = unit(P[0] - P[1]); dr[1] = 0; dr = unit(dr); r = h * .2 * curl
        tip = [P[0] + dr * r * math.sin(a) * 1.3 + V3(0, r * (1 - math.cos(a)) * 1.25, 0) for a in np.linspace(2.9, .3, 3 if nv == 1 else 6)] if curl else []
        m.tube(tip + P, [th * (.35 + .13 * i) for i in range(len(tip))] + [th] * q, lambda i, j: GILT if i < len(tip) - 1 else CREAM, 4 if nv == 1 else 5)
    L = ridge + .1 * w * .2; P = [V3(-L * 1.12, y0 + h + h * .3 * curl, 0), V3(-L, y0 + h + th * 1.2, 0), V3(-L * .5, y0 + h + th * .8, 0), V3(L * .5, y0 + h + th * .8, 0), V3(L, y0 + h + th * 1.2, 0), V3(L * 1.12, y0 + h + h * .3 * curl, 0)]
    m.tube(P, [th * .5, th * 1.5, th * 1.4, th * 1.4, th * 1.5, th * .5], lambda i, j: GILT if i in (0, 4) else CREAM, 6)
    return m

def ly_dragon(P, r, m=None, up=(0, 1, 0), cols=STONE, crest=RED, eye=GILT, fins=True, n=6):
    """Rồng thời Lý: thân tròn lượn nhiều khúc, mào lửa, bờm dài. P[0] = đuôi, P[-1] = đầu"""
    m = m or M(); k = len(P); R = [r * (.16 + .84 * min(1, i / (k * .45)) ** .8) for i in range(k)]
    m.tube(P, R, lambda i, j: cols[0] if j in (0,) else cols[2] if j == n // 2 else cols[1] if (i + j) % 2 else cols[0], n, up)
    u = unit(up)
    if fins:
        for i in range(1, k - 2, 1):
            t = unit(P[i + 1] - P[i - 1]); b = P[i] + u * R[i] * .7; m.blade(b, b + u * R[i] * 1.3 - t * R[i] * 1.1, R[i] * .5, R[i] * .2, [crest[1], crest[0]], side=t, n=2)
    H = P[-1]; f = unit(P[-1] - P[-3]); s = unit(np.cross(f, u)); q = np.cross(s, f)
    pos = lambda x, y, z: H + s * x * r + q * y * r + f * z * r
    m.tube([pos(0, .1, -.6), pos(0, .35, .4), pos(0, .3, 1.3), pos(0, .1, 2.4), pos(0, .25, 3.1), pos(0, .3, 3.5)], [r * x for x in (.9, 1.25, 1.1, .72, .74, .3)], lambda i, j: cols[0] if j in (0, 1, n - 1) else cols[1], n, u)
    m.tube([pos(0, -.55, .2), pos(0, -.95, 1.4), pos(0, -1.05, 2.6)], [r * .6, r * .5, r * .2], cols[1], 5, u)
    for a in (-1, 1):
        m.blob(pos(a * .85, .75, 1.35), r * .36, (eye,) * 3, 1, 0, 5, 2)
        for i in range(4):                                # bờm
            b = pos(a * .6, .5 - i * .45, -.2); m.blade(b, b - f * r * (3.4 - i * .4) + s * a * r * (.9 + .5 * i) + q * r * (1.1 - i * .5), r * .5, r * .2, [crest[2], crest[1], crest[0], GILT], bend=q * r * .5, side=q, n=4)
    for i in range(3):                                    # mào lửa thời Lý
        b = pos(0, .9, 2.6 - i * .9); m.blade(b, b + q * r * (2.6 - i * .3) - f * r * (.6 + i * .9), r * .55, r * .22, [crest[1], crest[0], GILT], bend=f * r * .6, side=f, n=4)
    return m

def tower():
    m = M(); y = 0
    m.lathe([(5.4, 0), (5.4, 1), (4.8, 1), (4.8, 1.6)], 8, STONE[2])
    for i in range(5):
        w = 6.6 - i * 1.02; h = 4 - i * .35; m.box((0, y + 1.6 + h / 2, 0), (w, h, w), [CREAM, (250, 222, 176)][i % 2]); m.box((0, y + 1.6 + h * .45, 0), (w * .34, h * .6, w + .12), BRZ); m.box((0, y + 1.6 + h * .45, 0), (w + .12, h * .6, w * .34), BRZ)
        roof(w * 1.6, w * 1.6, 1.5, .1, .8, m=m, y0=y + 1.5 + h, lift=.7, ns=4, nv=1); y += h + 1.1
    m.lathe([(.5, y + 2), (.9, y + 2.8), (.3, y + 3.6), (.5, y + 4.2), (.05, y + 6)], 6, GILT); return m

def shrine():
    """Chùa Một Cột: đấu sen đỡ sàn, mái đao, đôi rồng nhỏ trên nóc. Gốc tại mặt sân giữa hồ"""
    m = M()
    for i in range(8):                                    # tám thanh chống như cuống sen
        a = i / 8 * 2 * math.pi + math.pi / 8; o = V3(math.sin(a), 0, math.cos(a)); m.tube(curve([o * 1.6 + V3(0, 3.4, 0), o * 3 + V3(0, 6.2, 0), o * 6.4 + V3(0, 9.2, 0)], 5), .42, lambda i, j: WOOD[1] if j % 2 else WOOD[2], 5)
        p = V3(math.sin(a), 0, math.cos(a)); m.blade(p * 2.2 + V3(0, 3, 0), p * 5 + V3(0, 6.4, 0), 1.3, .3, [PINK[2], PINK[1], PINK[0]], side=np.cross(p, (0, 1, 0)), bend=V3(0, -.8, 0) + p * .9, n=3)
    roof(18.5, 18.5, 6.4, 2.6, 1.15, m=m, y0=17.2)
    for a in (-1, 1): ly_dragon(curve([(a * 6, 23.4, 0), (a * 5.2, 24.6, 0), (a * 4.2, 24.1, 0), (a * 3.2, 25.4, 0), (a * 2.3, 26, 0)], 10), .34, m, cols=[GILT, GILTD, GILTD], crest=RED, eye=WHITE)
    m.lathe([(.1, 24.2), (1, 25), (1, 25.8), (.1, 26.6)], 8, RED[0])                                             # mặt nguyệt
    return m

def gate_top():
    """Mái Tam quan: hai tầng giữa, hai mái bên, lưỡng long chầu nguyệt. Gốc tại (cổng, y = mặt bệ)"""
    m = M(); roof(41, 18, 6.2, 13, 1.1, m=m, y0=29.0); roof(30, 14.5, 7, 7, 1.2, m=m, y0=40.6)
    for s in (-1, 1):
        k = M(); roof(20, 15, 5.2, 4, 1.0, m=k); m.join(k, t=(s * 23.5, 17.6, 0))
        P = curve([(s * 9, 48, 0), (s * 7.8, 50.2, 0), (s * 6.6, 48.8, 0), (s * 5.2, 51.4, 0), (s * 4.2, 50, 0), (s * 3, 52, 0)], 16); ly_dragon(P, .62, m, cols=[(255, 224, 130), GILT, GILTD], crest=RED, eye=WHITE)
        m.lathe([(1.2, 27.2), (2.2, 28.4), (1.6, 29.6), (1.9, 30), (.2, 33)], 8, lambda i, j: PINK[i % 3] if i < 2 else GILT, c=(s * 34.4, 0, 0))   # búp sen trụ biểu
        for z in (-1, 1): m.blade((s * 14.6, 26, z * 6.2), (s * 9.5, 28.8, z * 6.4), 1.2, .3, [GILT, GILTD], side=(0, 1, 0), bend=(0, -.6, 0), n=3)
    m.lathe([(.1, 49), (1.5, 50), (1.9, 51.4), (1.5, 52.8), (.1, 53.8)], 10, RED[0]); m.blade((0, 53, 0), (0, 57, 0), 1, .4, [RED[1], RED[0], GILT], n=3)
    return m

def stair_dragon():
    """Lan can rồng thời Lý: chạy từ bệ (z = 0, cao) xuống chân thềm (z = 9)"""
    P = []
    for i in range(25):
        t = i / 24; z = -3 + 14.6 * t; y = 5.6 - 4.6 * max(0, min(1, (z - .2) / 8.6)) + .75 * math.sin(t * 6.3 * 2.6) * (1 - .3 * t); P.append((.3 * math.sin(t * 9), y, z))
    P += [(0, 2.7, 12.6), (0, 4.1, 12.8), (0, 5, 13.6)]; m = M()
    m.box((0, 1.4, 4), (1.9, 2.2, 15), STONE[1], rotX(.47)); m.box((0, -.2, 12.6), (2.6, 1.8, 3.4), STONE[2]); return ly_dragon(curve(P, 44), .95, m, cols=STONE, crest=[JADE[0], JADE[1], JADE[2]])

def stele():
    m = M(); g = [(168, 196, 186), (126, 160, 156), (84, 116, 122)]
    m.blob((0, 1.9, 0), (4.4, 2.6, 5.6), g, 3, .05, 10, 5); m.lathe([(4.6, .9), (4.9, 1.5), (4.4, 2)], 12, g[2], k=(1, 1, 1.25))
    m.tube([(0, 2, 4.6), (0, 2.8, 6.4), (0, 3.4, 7.6)], [1.5, 1.2, 1.5], lambda i, j: g[0], 7); m.blob((0, 3.7, 8.2), (1.7, 1.4, 1.9), g, 5, .04)
    for a in (-1, 1):
        m.blob((a * 1.2, 4.2, 9), .42, ((40, 36, 48),) * 3, 1, 0, 5, 2)
        for z in (-3.6, 3.6): m.blob((a * 4.2, .9, z), (1.5, 1, 1.9), g, z, .05, 6, 2)
    for i in range(6):                                    # vân mai rùa
        a = i / 6 * 6.283; m.blob((math.sin(a) * 2.6, 3.7, math.cos(a) * 3.3), (1.3, .5, 1.5), (g[0], g[0], g[2]), i, .03, 6, 2)
    m.box((0, 8.9, 0), (6.6, 9.2, 1.5), STONE[1]); m.box((0, 8.7, .1), (5.8, 7.8, 1.5), STONE[0])
    P = [(math.cos(a) * 3.5, 13.4 + math.sin(a) * 2.6) for a in np.linspace(0, math.pi, 9)]; m.plate(P, 1.7, STONE[0], STONE[2], o=(0, 0, -.85)); m.add([(-3.5, 13.4, -.86), (3.5, 13.4, -.86), (0, 16, -.86)], [(0, 1, 2), (2, 1, 0)], STONE[2], False)
    m.lathe([(.9, -.2), (1, .1), (.9, .3)], 10, GILT, c=(0, 14.3, .9), k=(1, 1, 1)); return m

def nest_roof(): return roof(20.5, 12.5, 6, 5.4, 1.15, y0=0, ns=8, nv=3)
def nest_bed():
    m = M(); S = [(255, 226, 142), (236, 192, 104), (196, 146, 76)]
    for i in range(26):
        a = i / 26 * 6.283; r = 4.4 + .4 * rnd(i, 1); p = V3(math.sin(a) * r, .5 + .5 * rnd(i, 2), math.cos(a) * r); t = V3(math.cos(a), .12 * (rnd(i, 3) - .5), -math.sin(a)); m.blade(p - t * 1.7, p + t * 1.9, .85, .6, [S[i % 3], S[(i + 1) % 3]], bend=(0, .5, 0), side=(math.sin(a), .4, math.cos(a)), n=3)
    m.lathe([(4.2, 0), (4.4, .5), (3, .75), (.1, .85)], 12, lambda i, j: RED[0] if j % 2 else RED[1]); m.lathe([(2.6, .8), (2.7, 1.1), (.1, 1.25)], 10, lambda i, j: GILT if j % 2 else CREAM)
    for a in (.6, 2.7, 4.8): m.blob((math.sin(a) * 2.6, 1.5, math.cos(a) * 2.4), (1.3, .7, .9), (JADE[0], JADE[1], JADE[2]), a, .04, 6, 3, rotY(a))
    return m
def nest_rock():
    """Chân đảo đá quanh sân tổ, đặt ở mặt sân"""
    m = M()
    for i in range(15):
        a = i / 15 * 6.283
        if abs(((a + math.pi) % 6.283) - math.pi) < .42: continue
        s = 3.2 + 2.2 * rnd(i, 4); m.blob((math.sin(a) * 18.3, -3.2 + 1.1 * rnd(i, 9), math.cos(a) * 18.3), (s, 3.4 + 1.6 * rnd(i, 5), s * .9), STONE, i, .16, 6, 3)
        if i % 3 == 0: m.blob((math.sin(a) * 17.6, .4, math.cos(a) * 17.6), (2.1, 1.5, 2), LEAF, i + 3, .12, 6, 3)
    return m
def lotus_stand():
    m = M()
    for ring, (n, r, h, t) in enumerate([(8, 1.5, .9, 1.25), (8, 1.15, 1.5, .8)]):
        for i in range(n):
            a = (i + ring * .5) / n * 6.283; o = V3(math.sin(a), 0, math.cos(a)); m.blade(o * r * .5, o * (r + t * .6) + V3(0, h, 0), .62, .12, [PINK[2], PINK[1], PINK[0]], side=np.cross(o, (0, 1, 0)), bend=o * .35, n=3)
    m.lathe([(.9, .1), (1.05, .7), (.9, .85)], 8, GILT); return m
def emblem(kind):
    m = M(); O = (0, 0, 0)
    circ = lambda r, n, c=(0, 0), a0=0: [(c[0] + math.sin(a0 + i / n * 6.283) * r, c[1] + math.cos(a0 + i / n * 6.283) * r) for i in range(n)]
    m.plate(circ(1.5, 14)[::-1], .16, CREAM, GILTD); c = (0, 0, .16)
    if kind == 'Fire': m.plate([(0, 1.3), (-.35, .5), (-.85, .1), (-.8, -.6), (-.3, -1.05), (.4, -1.05), (.85, -.5), (.6, .1), (.45, -.1), (.35, .6)], .14, (217, 58, 43), (120, 24, 30), c); m.plate([(0, .3), (-.35, -.4), (-.1, -.8), (.3, -.75), (.35, -.35)], .1, (255, 194, 61), GILTD, (0, 0, .3))
    if kind == 'Ice':
        for i in range(6): a = i / 6 * 6.283; u, v = V3(math.sin(a), math.cos(a), 0), V3(math.cos(a), -math.sin(a), 0); m.plate([(0, .1), (-.2, .7), (0, 1.25), (.2, .7)], .14, (62, 134, 201), (22, 48, 92), c, v, u)
    if kind == 'Storm': m.plate([(.35, 1.2), (-.75, -.15), (-.1, -.1), (-.4, -1.2), (.75, .25), (.1, .2)], .16, (91, 59, 176), (36, 18, 79), c)
    if kind == 'Wind':
        P = [V3(math.cos(a) * (.18 + a * .16), math.sin(a) * (.18 + a * .16), .25) for a in np.linspace(.2, 6.6, 15)]; m.tube(P, [.1 + .012 * i for i in range(15)], (30, 156, 148), 5, (0, 0, 1))
    return m
def banner():
    """Lụa cờ trắng (tô bằng Part.Color), bốn xương gợn sóng. Gốc ở mép trên"""
    m = M(); n = 8
    def q(i, z): y = -i / n * 10; return [V3(-1.8, y, z), V3(1.8, y, z)]
    for i in range(n):
        a, b = q(i, .06), q(i + 1, .06); c, d = q(i, -.06), q(i + 1, -.06)
        for f, r in ((a + b, 0), (c + d, 1)):
            k = i / n * 3; w = {f'B{int(k)}': 1 - k % 1, f'B{min(3, int(k) + 1)}': k % 1} if int(k) < 3 else {'B3': 1.0}
            k2 = (i + 1) / n * 3; w2 = {f'B{int(k2)}': 1 - k2 % 1, f'B{min(3, int(k2) + 1)}': k2 % 1} if int(k2) < 3 else {'B3': 1.0}
            o = len(m.V); m.add(f, [(0, 2, 3, 1)] if not r else [(0, 1, 3, 2)], WHITE if i not in (0, n - 1) else (226, 214, 190), False)
            for j in range(4): m.W[o + j] = w if j < 2 else w2
    return m

# ---------- mặt trống: mỗi mảnh là một cung, client xoay ghép vòng ----------
def arc_plate(m, pts, rc, a0, thick, face, side, y=0.0, mir=1):
    """pts (dọc cung, ra ngoài) quanh bán kính rc; đi theo chiều kim đồng hồ nhìn từ trên"""
    from mathutils.geometry import tessellate_polygon
    n = len(pts); P = []
    for x, r in pts: a = a0 + mir * x / rc; P.append(V3(math.sin(a) * (rc + r), 0, -math.cos(a) * (rc + r)))
    T = [tuple(t) for t in tessellate_polygon([[(p[0], p[2], 0) for p in P]])]; F = []; C = []
    for t in T:
        a, b, c = [P[i] for i in t]; F.append(t if np.cross(b - a, c - a)[1] > 0 else t[::-1]); C.append(face)
    ar = sum(P[i][0] * P[(i + 1) % n][2] - P[(i + 1) % n][0] * P[i][2] for i in range(n))
    for i in range(n): j = (i + 1) % n; f = (n + i, i, j, n + j); F.append(f if ar < 0 else f[::-1]); C.append(side)
    m.add([p + V3(0, y + thick, 0) for p in P] + [p + V3(0, y, 0) for p in P], F, C, False)
def grow(pts, k):
    """nới đa giác ra k để làm viền mực"""
    n = len(pts); ar = sum(pts[i][0] * pts[(i + 1) % n][1] - pts[(i + 1) % n][0] * pts[i][1] for i in range(n)); s = 1 if ar > 0 else -1; o = []
    for i in range(n):
        a, b, c = np.array(pts[i - 1], float), np.array(pts[i], float), np.array(pts[(i + 1) % n], float); d1, d2 = b - a, c - b; d1 /= np.linalg.norm(d1); d2 /= np.linalg.norm(d2)
        nn = np.array([d1[1] + d2[1], -d1[0] - d2[0]]) * s; l = np.linalg.norm(nn); q = b + (nn / l * k * min(1.8, 2 / max(l, .5)) if l > .1 else 0); o.append(tuple(q))
    return o
def fig(m, pts, rc, a, ox=0, oy=0, k=1.0, face=BRZL):
    p = [(x * k + ox, y * k + oy) for x, y in pts]; arc_plate(m, grow(p, .28), rc, a, .1, BRZ, BRZ); arc_plate(m, p, rc, a, .22, face, BRZM)
LAC = [(-6, .4), (-3.4, .9), (-1.6, .8), (.2, 1.0), (1.6, 1.7), (2.8, 2.2), (4.2, 2.5), (6.6, 2.2), (4.4, 1.7), (3.2, 1.2), (2.2, .4), (1, -.4), (-.6, -.7), (-2.6, -.4), (-5.6, -.9)]
LACW = [(-.8, .4), (.6, .8), (.2, 3.2), (-1.4, 5.2), (-3.6, 5.8), (-2.6, 3.4), (-1.8, 1.8)]; LACW2 = [(-.9, -.2), (.4, -.4), (-.6, -2.8), (-2.4, -4.2), (-4, -4.4), (-2.8, -2.4)]
CREST = [(3.2, 2.3), (2.2, 4), (.8, 4.4), (1.8, 3), (2.4, 2)]
DEER = [(-3.2, 0), (-3, -2.6), (-2.4, -2.6), (-2.2, -.6), (.9, -.6), (1.2, -2.6), (1.8, -2.6), (1.9, .2), (2.7, 1.5), (3.9, 1.3), (4, 1.9), (3, 2.6), (3.3, 4.3), (2.5, 3.4), (1.7, 4.3), (2, 2.6), (1.1, 1), (-2.6, 1), (-3.6, 1.4)]
MAN = [(-.9, -2.6), (-.35, -2.6), (0, -1), (.4, -2.6), (1, -2.6), (.6, -.2), (.7, .7), (1.9, 1.3), (1.7, 1.8), (.5, 1.5), (.5, 2), (1, 2.6), (.4, 4.8), (.1, 3), (-.7, 4.6), (-.5, 2.4), (-.5, .5), (-1.3, .1), (-1.1, -.4), (-.5, -.2)]
HULL = [(-13, 2.6), (-14.6, 3.6), (-14, 1), (-11, -1.6), (-6, -2.7), (6, -2.7), (11, -1.6), (14, 1), (14.8, 3.8), (12.6, 2.4), (10, 0), (5, -.6), (-5, -.6), (-10, 0)]
def drum_lac():
    m = M(); rc = 27.2
    for i in range(2): a = (i + .5) / 12 * 6.283; fig(m, LACW2, rc, a, face=BRZM); fig(m, LAC, rc, a); fig(m, LACW, rc, a, face=BRZL); fig(m, CREST, rc, a, face=(255, 246, 210))
    return m                                              # 6 mảnh
def drum_deer():
    m = M(); rc = 39
    for i in range(3): a = (i + .5) / 18 * 6.283; fig(m, DEER if i % 3 != 1 else MAN, rc, a, 0, -.6, 1.05 if i % 3 != 1 else 1.0)
    return m                                              # 6 mảnh
def drum_boat():
    m = M(); rc = 48.6; a = 6.283 / 16
    fig(m, HULL, rc, a, 0, -1); fig(m, [(-12.4, -.9), (12.4, -.9), (8, -2.6), (-8, -2.6)], rc, a, 0, -.6, .8, BRZM)
    for x in (-7.5, -3.8, 0, 3.8, 7.5): fig(m, MAN, rc, a, x, 1, .78 if x else .9, (255, 246, 210) if not x else BRZL)
    fig(m, [(-.2, -3), (.2, -3), (.2, 3), (-.2, 3)], rc, a, 10.4, .6, 1, BRZM); return m       # 8 mảnh
def drum_geo():
    m = M(); s = 6.283 / 12
    for i in range(3):
        a = (i + .5) / 3 * s; arc_plate(m, [(-2, -2.4), (2, -2.4), (0, 2.6)], 57, a, .22, BRZL, BRZM)
        c = [(math.cos(t) * 1.15, math.sin(t) * 1.15) for t in np.linspace(0, 6.283, 9)[:-1]]
        arc_plate(m, c, 34.6 + 0, a, .2, BRZL, BRZM); arc_plate(m, [(x * .72, y * .72) for x, y in c], 18.4, a, .2, BRZ, BRZ)
    return m                                              # 12 mảnh
def drum_star():
    m = M(); n = 14
    for i in range(n):
        a = i / n * 6.283; o = lambda r, d: V3(math.sin(a + d) * r, 0, -math.cos(a + d) * r); d = math.pi / n
        A, B, T, K = o(5, -d), o(5, d), o(16.6, 0), o(5, 0) + V3(0, .55, 0); up = V3(0, .02, 0)
        m.upface([A + up, T + up, K, B + up], [(0, 1, 2), (2, 1, 3)], [BRZL, BRZM])
        q = lambda r, e: V3(math.sin(a + d + e) * r, .05, -math.cos(a + d + e) * r)            # lông công giữa các tia
        m.upface([q(8.4, 0), q(15.2, -.13), q(16.4, 0), q(15.2, .13)], [(0, 1, 2, 3)], [BRZ]); m.upface([V3(0, .04, 0) + q(12.4, 0), V3(0, .04, 0) + q(14.8, -.065), V3(0, .04, 0) + q(15.6, 0), V3(0, .04, 0) + q(14.8, .065)], [(0, 1, 2, 3)], [BRZM])
    m.lathe([(5.3, .02), (5.2, .5), (3.6, .85), (.1, 1)], 14, lambda i, j: (255, 246, 210) if i else BRZL); return m

# ---------- cây cối, đá, sen, đèn ----------
def tree_a():
    m = M(); m.blob((0, 1.6, 0), (4, 3.3, 4), LEAF, 1, .14, 7, 4); m.blob((3, .6, 1.5), (2.7, 2.3, 2.7), LEAF, 2, .14, 6, 3); m.blob((-2.7, .4, 1.2), (2.4, 2, 2.4), LEAF, 3, .14, 6, 3); m.blob((.4, .3, -2.8), (2.5, 2.2, 2.3), LEAF, 4, .14, 6, 3); return m
def tree_b():
    """Cây thế trên vách đá: thân cong, tán xếp tầng"""
    m = M(); m.tube(curve([(0, -1, 0), (1, 2.4, .2), (.2, 5, 0), (1.8, 8, -.3)], 7), [.8, .72, .62, .52, .45, .36, .2], lambda i, j: WOOD[1] if j % 2 else WOOD[2], 6)
    for p, r, s in (((1.8, 8.6, -.3), (3.6, 1.5, 3.3), 1), ((-2.4, 5.9, .6), (2.9, 1.2, 2.6), 2), ((4, 5.6, .4), (2.5, 1.1, 2.3), 3)): m.blob(p, r, LEAF, s, .1, 7, 3)
    m.tube([(.4, 4.4, 0), (-2.2, 5.6, .5)], [.35, .2], WOOD[2], 5); m.tube([(.8, 4.6, 0), (3.8, 5.4, .4)], [.35, .2], WOOD[2], 5); return m
def palm():
    m = M(); m.tube(curve([(0, -1, 0), (.5, 4, 0), (.3, 8, .3), (1.2, 12, .4)], 7), [.6, .48, .44, .42, .4, .38, .34], lambda i, j: WOOD[0] if i % 2 else WOOD[1], 6)
    for i in range(8):
        a = i / 8 * 6.283 + .2; o = V3(math.sin(a), 0, math.cos(a)); b = V3(1.2, 12, .4); m.blade(b, b + o * 5.4 + V3(0, -1.6 - (i % 2), 0), .8, .22, [LEAF[2], LEAF[1], LEAF[0]], bend=V3(0, 1.9, 0), side=np.cross(o, (0, 1, 0)), n=4)
    for i in range(3): m.blob((1.2 + math.sin(i * 2.1) * .6, 11.4, .4 + math.cos(i * 2.1) * .6), .45, ((255, 170, 70),) * 3, i, 0, 5, 2)
    return m
def bamboo():
    m = M()
    for i in range(7):
        x, z = (rnd(i, 1) - .5) * 4, (rnd(i, 2) - .5) * 4; h = 10 + 5 * rnd(i, 3); lx, lz = x * .55 + (rnd(i, 4) - .5), z * .55; P = curve([(x, -.5, z), (x + lx * .3, h * .5, z + lz * .3), (x + lx * 1.6, h, z + lz * 1.6)], 6)
        m.tube(P, [.34, .32, .3, .26, .2, .1], lambda a, j: (178, 214, 92) if a % 2 else (128, 180, 78), 5)
        for k in range(4): b = P[3 + k % 3]; a = rnd(i, k, 5) * 6.283; o = V3(math.sin(a), -.35, math.cos(a)); m.blade(b, b + o * 3, .55, .1, [LEAF[1], LEAF[0]], bend=(0, .7, 0), side=np.cross(o, (0, 1, 0)), n=2)
    return m
def vine():
    """Dây leo rủ dọc vách: mặt dán vào vách ở z = 0, thả xuống từ gốc"""
    m = M()
    for i in range(5):
        x = (i - 2) * 1.7; L = 9 + 9 * rnd(i, 11); m.blade((x, .8, .2), (x + rnd(i, 3) - .5, -L, .5), 1.05, .5, [LEAF[2], LEAF[1], LEAF[1], LEAF[0]], bend=(0, 0, .9), n=5)
    m.blob((0, .8, .2), (4.6, 1.4, 1.5), LEAF, 5, .14, 7, 3); return m
def banyan():
    m = M(); W = lambda i, j: WOOD[1] if (i + j) % 2 else (128, 80, 56)
    m.tube(curve([(0, -1, 0), (.6, 5, .4), (-.6, 10, 0), (0, 15, 0)], 8), [3.4, 2.6, 2.2, 2.2, 2, 1.8, 1.4, .8], W, 9)
    for i in range(9):
        a = i / 9 * 6.283; r = 3 + 1.6 * rnd(i, 1); m.tube(curve([(math.sin(a) * r * 1.35, -1, math.cos(a) * r * 1.35), (math.sin(a) * r * .8, 3, math.cos(a) * r * .8), (math.sin(a + .5) * 1.4, 9, math.cos(a + .5) * 1.4)], 5), [.9, .6, .5, .45, .3], W, 5)
    for i in range(7):
        a = i / 7 * 6.283 + .3; e = V3(math.sin(a) * 11, 14.5 + 2 * rnd(i, 2), math.cos(a) * 11); m.tube(curve([(0, 9, 0), e * V3(.5, .86, .5), e], 5), [1.2, .9, .7, .5, .3], W, 6); m.blob(e + V3(0, 1.6, 0), (6.4 + rnd(i, 3) * 1.6, 3.6, 6.2), LEAF, i, .13, 8, 4)
        for k in range(2): p = e * V3(.86 - k * .2, 1, .86 - k * .2); m.tube([p, p * V3(1, .35 + .3 * rnd(i, k), 1)], [.2, .1], WOOD[1], 4)
    m.blob((0, 20, 0), (8.6, 4.6, 8.2), LEAF, 20, .12, 9, 4)
    for i in range(3): a = i * 2.1; m.blade((math.sin(a) * 2.5, 6, math.cos(a) * 2.5), (math.sin(a) * 2.7, 2.6, math.cos(a) * 2.7), .4, .1, [RED[0], RED[1]], side=(math.cos(a), 0, -math.sin(a)), n=2)
    return m
def lotus():
    """Cụm sen: năm lá, hai hoa, một búp"""
    m = M()
    for i, (x, z, r) in enumerate([(0, 0, 1.9), (2.8, 1, 1.5), (-2.2, 1.9, 1.6), (.8, -2.7, 1.5), (-2.4, -1.8, 1.2)]):
        m.lathe([(r * .92, .1), (r, .2), (r * .5, .14), (.05, .1)], 9, lambda a, j, i=i: LEAF[1 if (j + i) % 3 else 2] if a else LEAF[2], c=(x, 0, z))
    for x, z, k, y in ((.9, 1.2, 1.15, 1.5), (-1.9, -.4, .9, 1)):
        m.tube([(x, 0, z), (x, y, z)], .1, LEAF[2], 4)
        for ring, (n, o, h) in enumerate(((7, 1.0, .55), (6, .6, .95))):
            for i in range(n): a = (i + ring * .5) / n * 6.283; d = V3(math.sin(a), 0, math.cos(a)); b = V3(x, y, z); m.blade(b, b + (d * o + V3(0, h, 0)) * k, .36 * k, .08, [PINK[2], PINK[1], PINK[0]], side=np.cross(d, (0, 1, 0)), bend=d * .25 * k - V3(0, .1, 0), n=2)
        m.lathe([(.12, y), (.24, y + .4)], 6, GILT, c=(x, 0, z))
    m.tube([(2.4, 0, -1.4), (2.4, 1.7, -1.4)], .08, LEAF[2], 4); m.blade((2.4, 1.6, -1.4), (2.4, 2.8, -1.4), .36, .36, [PINK[1], PINK[2]], n=3); return m
def lantern(kind):
    """Đèn lồng Hội An, vải trắng để tô bằng Part.Color. Gốc ở móc treo"""
    m = M(); W, W2, W3 = (255, 255, 255), (232, 226, 218), (206, 196, 190)
    prof = {'A': [(.35, -.5), (1.05, -.95), (1.3, -1.6), (1.05, -2.25), (.35, -2.7)], 'B': [(.35, -.5), (.95, -.9), (.8, -1.9), (.55, -2.8), (.3, -3.2)], 'C': [(.4, -.5), (1.4, -.95), (1.4, -1.35), (.4, -1.85)]}[kind][::-1]
    m.lathe(prof, 8, lambda i, j: W if j % 2 else W2); e = -prof[0][1]
    m.lathe([(.42, -.52), (.42, -.3), (.1, -.22)], 6, GILT); m.lathe([(.4, -e - .15), (.42, -e + .05)], 6, GILT); m.tube([(0, 0, 0), (0, -.3, 0)], .06, BRZ, 3); m.blade((0, -e - .1, 0), (0, -e - 1.6, 0), .16, .16, [GILT, W3], n=2); return m
def brazier():
    m = M(); m.lathe([(1.6, .8), (1.1, 1.2), (.8, 2), (1.5, 2.7), (2.2, 3.4), (2.3, 4.2), (1.9, 4.3), (1.7, 3.7)], 10, lambda i, j: [BRZ, GILTD, GILTD, GILT, GILTD, (255, 224, 140), BRZ, BRZ][min(7, i)])
    for i in range(3): a = i / 3 * 6.283; o = V3(math.sin(a), 0, math.cos(a)); m.tube(curve([o * 1.5 + V3(0, .6, 0), o * 2.2 + V3(0, 1.6, 0), o * 1.9 + V3(0, 3, 0)], 4), .28, GILTD, 5)
    return m
def flame():
    m = M(); F = [(255, 122, 47), (255, 194, 61), (255, 241, 184)]
    for i in range(6): a = i / 6 * 6.283; o = V3(math.sin(a), 0, math.cos(a)); m.blade(o * .8, o * .45 + V3(0, 2.6 + .9 * (i % 2), 0), .85, .4, [F[0], F[0], F[1]], bend=o * .7, side=np.cross(o, (0, 1, 0)), n=4)
    m.blade((0, .1, 0), (0, 4.4, 0), 1, .9, [F[1], F[2], F[2]], n=4); return m
def stack():
    m = M(); m.blob((0, 3, 0), (4, 8, 3.7), STONE, 2, .2, 7, 5); m.blob((3.4, -.4, 1), (2.9, 4.6, 2.8), STONE, 5, .2, 6, 4); m.blob((-2.8, -1, 1.7), (2.4, 3, 2.3), STONE, 7, .2, 6, 3); m.blob((0, 10, 0), (2.9, 1.7, 2.7), LEAF, 3, .14, 6, 3); m.blob((3.4, 3.6, 1), (2, 1.2, 2), LEAF, 4, .14, 6, 3); return m
def far(seed):
    """Bóng núi xa: ba tông xanh nhạt, vài chục tam giác"""
    m = M(); T = [(196, 222, 232), (166, 200, 218), (138, 178, 204)]
    for i in range(4): x = (i - 1.5) * 34 + 12 * rnd(seed, i); h = 60 + 95 * rnd(seed, i, 2); r = 17 + 14 * rnd(seed, i, 3); m.lathe([(r * .86, -8), (r, h * .3), (r * .92, h * .66), (r * .6, h * .9), (r * .16, h)], 7, lambda a, j: T[0] if j in (1, 2, 3) and a > 1 else T[1] if j in (0, 1, 2, 3, 4) else T[2], c=(x, 0, 14 * (rnd(seed, i, 5) - .5)))
    return m
def cloud():
    """Mây chạm đình chùa: cuộn xoáy dẹt"""
    m = M(); K = [(255, 255, 255), (232, 243, 252), (200, 222, 242)]
    for p, r, s in (((0, 3, 0), (13, 7, 7), 1), ((11, 1, 1), (9, 5, 6), 2), ((-11, .6, -1), (10, 5, 6), 3), ((4, 0, 3), (13, 4, 6), 4), ((20, -1, 0), (6, 2.6, 4), 5), ((-20, -1.4, 0), (7, 2.6, 4), 6)): m.blob(p, r, K, s, .06, 9, 4)
    return m

# ---------- thuyền, chim, nhà bè ----------
def ring_loft(m, rings, col):
    n = len(rings[0]); V = [p for r in rings for p in r]; F = []; C = []
    for i in range(len(rings) - 1):
        for j in range(n): F.append((i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j)); C.append(col(i, j))
    F.append(tuple(range(n))[::-1]); C.append(col(0, 0)); k = (len(rings) - 1) * n; F.append(tuple(k + j for j in range(n))); C.append(col(len(rings) - 2, 0)); m.add(V, F, C)
def hull(m, L, W, H, sheer, cols):
    R = []
    for t in np.linspace(0, 1, 9):
        z = (t - .5) * L; w = W / 2 * (math.sin(math.pi * min(1, .12 + t * .95)) ** .55); up = sheer * abs(t * 2 - 1) ** 2.2 * (1.25 if t < .5 else 1); R.append([V3(-w, H + up, z), V3(-w * .96, H * .55 + up * .8, z), V3(-w * .5, up * .5 - .6, z), V3(w * .5, up * .5 - .6, z), V3(w * .96, H * .55 + up * .8, z), V3(w, H + up, z)])
    ring_loft(m, R, lambda i, j: cols[0] if j in (0, 4) else cols[2] if j == 5 else cols[1]); return R
def junk():
    m = M(); R = hull(m, 34, 10, 3.4, 3.6, [WOOD[1], WOOD[2], WOOD[0]])
    for s in (0, 5): m.tube([r[s] + V3(0, .3, 0) for r in R], .34, RED[1], 4)
    m.box((0, 5.6, 9.6), (6.6, 3.4, 7), CREAM); m.box((0, 5.4, 6), (2.2, 2.6, .3), WOOD[2]); m.lathe([(5.4, 7.2), (5, 7.7), (.3, 9.4)], 4, lambda i, j: TILE[j % 2], c=(0, 0, 9.6), phase=.5)
    S = [(238, 128, 66), (218, 96, 54), (182, 66, 48)]
    for z, h, w in ((-7, 21, 10), (1.6, 27, 13), (12.6, 15, 7)):
        m.tube([(0, 2.6, z), (0, h + 2, z)], [.36, .2], WOOD[2], 5); n = 5; b = 6.2 if z < 10 else 9.6
        prev = None
        for i in range(n + 1):                            # buồm cánh dơi: từng dải phồng, nan tre
            t = i / n; y = b + (h - b) * t; a = z - w * (.32 - .2 * t); c = z + w * (.68 - .42 * t * t); y2 = y + (c - a) * .16 * (1 - t); cur = (V3(.35, y, a), V3(1.5, (y + y2) / 2, (a + c) / 2), V3(.35, y2, c))
            m.tube(list(cur), .13, WOOD[2], 3)
            if prev: m.sheet([prev[0], prev[1], cur[1], cur[0]], S[i % 2], S[1]); m.sheet([prev[1], prev[2], cur[2], cur[1]], S[1 + i % 2], S[1])
            prev = cur
        m.sheet([(0, h + 1.8, z), (0, h + 1, z + 2.6), (0, h + .4, z)], GILT)
    for a in (-1, 1): m.blob((a * 1.9, 5.2, -15.6), .75, (WHITE, WHITE, WHITE), 1, 0, 6, 3); m.blob((a * 2.3, 5.2, -16), .42, ((30, 34, 52),) * 3, 1, 0, 5, 2)   # mắt thuyền
    return m
def sampan():
    m = M(); hull(m, 13, 3.4, 1.1, 1.3, [WOOD[1], WOOD[2], WOOD[0]])
    P = [(math.cos(a) * 1.75, math.sin(a) * 1.7 + 1) for a in np.linspace(0, math.pi, 7)]
    for z, k in ((-1.8, 0), (-.6, 1), (.6, 0), (1.8, 1)): m.plate(P, 1.2, (240, 206, 120) if k else (206, 160, 86), (240, 206, 120) if k else (206, 160, 86), o=(0, 0, z - .6)); m.plate([(-x, y) for x, y in P], .02, WOOD[2], WOOD[2], o=(0, 0, z - .6), ex=(-1, 0, 0))
    m.tube([(1.3, 1.6, 3.4), (2.8, -.6, 6.6)], [.1, .22], WOOD[0], 4); m.lathe([(1, 3.3), (.05, 4)], 7, (250, 226, 160), c=(0, .2, 4.2)); m.lathe([(.45, 1.2), (.55, 2.4), (.35, 3.2), (.36, 3.6)], 6, JADE[2], c=(0, .1, 4.2)); return m
def raft_roof():
    m = M(); S = [(250, 214, 128), (226, 180, 96), (178, 132, 72)]
    for s in (-1, 1):
        for i in range(5):
            a, b = i / 5, (i + 1.35) / 5; P = lambda t, z: V3(s * 8 * (1 - t), 6.4 * t ** .85 - (.35 if t == 0 else 0), z); m.sheet([P(a, -8.4), P(a, 8.4), P(min(1, b), 8.4), P(min(1, b), -8.4)], S[i % 2], S[2]) if i < 5 else 0
    for z in (-7.6, 7.6): m.sheet([(-6.4, 0, z), (6.4, 0, z), (0, 5.4, z)], (250, 226, 184), S[2])
    m.tube([(0, 6.5, -9), (0, 6.6, 0), (0, 6.5, 9)], .5, S[2], 5)
    for z in (-6, -2, 2, 6): m.tube([(-1.2, 7.2, z), (0, 6.6, z), (1.2, 7.2, z)], .2, WOOD[2], 4)
    return m
def bird():
    """Lạc/cò trắng: thân, hai cánh có xương vỗ"""
    m = M(); m.w = {'Body': 1.0}; W = [(255, 255, 255), (236, 240, 246), (206, 216, 232)]
    m.blade((0, 0, 1.7), (0, .1, -1.6), .5, .42, [W[1], W[0]], n=4); m.blade((0, .1, -1.2), (0, .5, -3), .2, .2, [W[0], W[0]], bend=(0, .5, 0), n=3); m.blade((0, .5, -2.8), (0, .35, -4), .13, .1, [GILT], n=2); m.blade((0, .05, 1.4), (0, .1, 3.6), .5, .1, [W[2], (60, 66, 92)], n=2)
    for s, b in ((-1, 'WingL'), (1, 'WingR')):
        m.w = {b: 1.0}; m.sheet([(s * .3, .15, -.9), (s * 2.4, .35, -1.3), (s * 2.2, .3, .7), (s * .3, .1, .9)], W[0], W[2]); m.sheet([(s * 2.4, .35, -1.3), (s * 4.8, .2, -.1), (s * 2.2, .3, .7)], (70, 78, 108), (70, 78, 108))
    return m

def rice():
    """Hai hàng lúa: gốc xanh, bông vàng; cong theo bờ (trục x là dọc bờ)"""
    m = M(); G = [(108, 184, 78), (150, 214, 90), (250, 222, 112)]
    for r in range(2):
        for i in range(6):
            x, z = (r - .5) * 2.1 + .3 * rnd(i, r), (i - 2.5) * 1.5
            for q in range(3): a = q * 2.1 + rnd(i, r, 2); d = V3(math.sin(a), 0, math.cos(a)); m.blade((x, 0, z), V3(x, 1.7 + .5 * rnd(i, q), z) + d * .9, .2, .1, [G[0], G[1], G[2]], bend=(0, .5, 0), side=np.cross(d, (0, 1, 0)), n=2)
    return m
def buffalo():
    """Con trâu. Mặt nhìn -Z"""
    m = M(); K = [(132, 124, 140), (98, 92, 112), (66, 62, 82)]
    m.blob((0, 2.3, .4), (1.7, 1.6, 3), K, 1, .05, 9, 5); m.blob((0, 3, -1.6), (1.35, 1.3, 1.5), K, 2, .05, 8, 4); m.tube([(0, 3.1, -2.2), (0, 3.2, -3.4), (0, 2.6, -4.5), (0, 2.3, -5)], [.95, .85, .62, .5], lambda i, j: K[0] if i == 2 else K[1], 7)
    for s in (-1, 1):
        m.tube(curve([(s * .5, 3.9, -3.3), (s * 1.9, 4.2, -3), (s * 2.5, 4.7, -2), (s * 2, 5.1, -1.2)], 7), [.34, .33, .3, .25, .2, .13, .05], CREAM, 5); m.blade((s * .7, 3.6, -3.1), (s * 1.9, 3.2, -2.9), .4, .16, [K[1], PINK[1]], side=(0, 0, 1), n=2); m.blob((s * .74, 3.35, -3.9), .17, (INK,) * 3, 1, 0, 5, 2)
        for z in (-1.4, 2.3): m.tube([(s * .95, 2, z), (s * 1, .9, z + .1), (s * 1, -.3, z)], [.62, .45, .42], K[2], 6)
    m.tube([(0, 2.9, 3.1), (0, 2, 3.7), (.2, 1, 3.6)], [.16, .1, .2], K[2], 4); return m

# ---------- động ----------
CAVE = [(150, 168, 220), (112, 126, 188), (74, 82, 146)]; GLOW = [(190, 255, 236), (110, 240, 214), (60, 200, 196)]
def stalactite():
    m = M()
    for i, (x, z, r, L) in enumerate([(0, 0, 3.2, 17), (3.6, 1, 2, 10), (-3, 1.8, 1.8, 8), (-1, -3.2, 2, 11)]):
        m.lathe([(.12, -L), (r * .22, -L * .8), (r * .45, -L * .5), (r * .6, -L * .47), (r, 0), (r * 1.2, 2.5)], 7, lambda a, j: GLOW[0] if a == 0 else GLOW[1 + j % 2] if a == 1 else CAVE[(a + j) % 3], c=(x, 0, z))
    return m
def stalagmite():
    m = M()
    for i, (x, z, r, L) in enumerate([(0, 0, 2.6, 9), (3, 1, 1.7, 5), (-2.4, 1.6, 1.5, 4)]): m.lathe([(r * 1.3, -1.5), (r, .6), (r * .7, L * .45), (r * .5, L * .5), (r * .3, L * .8), (.1, L)], 7, lambda a, j: GLOW[0] if a == 4 else GLOW[1 + j % 2] if a == 3 else CAVE[(a + j) % 3], c=(x, 0, z))
    return m
def cluster():
    m = M()
    for i in range(7):
        a = i * 2.4; l = .25 + .5 * rnd(i, 1); d = unit(V3(math.sin(a) * l, 1, math.cos(a) * l)) if i else V3(0, 1, 0.05); L = 7.5 - i * .7; r = 1.1 - i * .07; b = V3(math.sin(a) * .8, -1, math.cos(a) * .8) * (1 if i else .5)
        C = [[(214, 255, 244), (120, 236, 214), (64, 188, 196)], [(238, 220, 255), (190, 158, 255), (132, 104, 226)]][i % 2]; m.tube([b, b + d * L * .78, b + d * L], [r, r * 1.08, .06], lambda k, j: C[j % 3], 6, (1, 0, .1))
    return m
def shroom():
    m = M()
    for x, z, h, r in ((0, 0, 3, 1.9), (2, 1, 1.8, 1.2), (-1.6, 1.4, 1.3, .9)): m.tube([(x, -.6, z), (x + .2, h, z)], [r * .28, r * .2], (226, 240, 250), 5); m.lathe([(r * .7, h - .12), (r, h), (r * .75, h + r * .42), (.1, h + r * .62)], 8, lambda a, j: GLOW[2] if a == 0 else GLOW[0] if a == 2 else GLOW[1], c=(x + .2, 0, z))
    return m
def shaft():
    """Tia nắng qua giếng trời: nón cụt, cao 1, bán kính 1 -> client co giãn"""
    m = M(); n = 10; V = [V3(math.sin(j / n * 6.283) * r, y, math.cos(j / n * 6.283) * r) for r, y in ((1.3, -1), (.92, 1)) for j in range(n)]
    F = [(j, (j + 1) % n, n + (j + 1) % n, n + j) for j in range(n)]; m.add(V, F, [(255, 250, 214) if j % 2 else (236, 252, 240) for j in range(n)], False); return m
def fall():
    """Một dải nước rơi, client cho trượt xuống nối nhau"""
    m = M(); K = [(244, 254, 255), (206, 244, 248), (160, 226, 238)]
    for i, x in enumerate((-2.7, -1.8, -.9, 0, .9, 1.8, 2.7)): L = 15 + 7 * rnd(i, 4); y = 8 * rnd(i, 5); m.blade((x, y, .5 * rnd(i, 6)), (x + .5 * (rnd(i, 7) - .5), y - L, .3 + .4 * rnd(i, 8)), .62, .4, [K[0], K[1 - i % 2], K[0]], n=4, belly=.1)
    return m

# ---------- Rồng Mẹ và miệng động ----------
def big_head(m, cols, mane, eyes, jaw=0.0, k=1.0, moss=True):
    """Đầu rồng Việt lớn, nhìn về +Z, gốc ở gáy, dài 41"""
    H = M(); n = 14
    def ring(z, w, t, b, p=2.4):
        o = []
        for j in range(n): a = j / n * 6.283; s, c = math.sin(a), math.cos(a); o.append(V3(w * math.copysign(abs(s) ** (2 / p), s), (t if c > 0 else -b) * math.copysign(abs(c) ** (2 / p), c), z))
        return o
    up = [(-4, 8, 9, -7), (2, 11, 13, -8), (9, 12.4, 15, -7), (15, 11.6, 14.4, -2), (20, 8.8, 9.6, -1), (27, 7.6, 7.6, -1), (33, 8.8, 8.8, -1), (38, 7.6, 7.4, -.6), (41, 3.4, 4, .6)]
    ring_loft(H, [ring(z, w, t, b) for z, w, t, b in up], lambda i, j: CREAM if j in (6, 7, 8) else cols[0] if j in (0, 1, 13) and i % 2 else cols[1] if j in (0, 1, 2, 12, 13) else cols[2] if (i + j) % 3 == 0 else cols[1])
    J = M(); ring_loft(J, [ring(z, w, t, b) for z, w, t, b in [(2, 8.5, -1.2, -9), (12, 9, -1.4, -8), (22, 7, -1.6, -6.4), (31, 6.4, -1.6, -5.4), (36, 3, -1.8, -4)]], lambda i, j: CREAM if 4 <= j <= 10 else cols[1]); H.join(J, rotX(jaw), (0, 0, 0))
    H.tube([ring(z, w * 1.03, t, b)[4] * V3(1, 0, 1) + V3(0, -.9, 0) for z, w, t, b in up[3:8]] + [V3(0, -.7, 42)] + [ring(z, w * 1.03, t, b)[10] * V3(1, 0, 1) + V3(0, -.9, 0) for z, w, t, b in up[3:8]][::-1], .5, INK, 4)
    for s in (-1, 1):
        H.blob((s * 10.4, 8.4, 15.6), (3.6, 3.8, 4.6), (cols[0], cols[0], cols[1]), 3, .02, 9, 5)                    # bầu mắt
        if eyes == 'closed':
            H.tube(curve([(s * 12.4, 8.6, 11.4), (s * 14.2, 6.4, 14.4), (s * 13.6, 6, 17.6), (s * 11.8, 7.6, 20.2)], 8), [.3, .62, .72, .74, .72, .62, .5, .25], INK, 5)
            for q in range(3): b = V3(s * (13.9 - q * .3), 6.1, 14.4 + q * 2.2); H.blade(b, b + V3(s * 1.3, -1.9, .7), .5, .3, [INK], side=(0, 0, 1), n=2)
        for q in range(4):                                                                                            # lông mày lửa
            b = V3(s * (6.6 + q * 1.5), 14.4 - q * .7, 18.4 - q * 2.4); H.blade(b, b + V3(s * (3.4 + q * 1.1), 5.6 - q * .5, -4.4 - q * 1.6), 2, .8, [GILTD, GILT, (255, 236, 170)], bend=(0, 1.5, 1.5), side=(0, .4, 1), n=4)
        H.blob((s * 4.8, 8.4, 37), (2.7, 2, 2.7), (cols[0], cols[1], cols[2]), 4, .02, 7, 3); H.blob((s * 5.4, 7.9, 39.2), (1.1, .9, 1), (INK,) * 3, 1, 0, 5, 2)
        H.blade((s * 5.6, -.4, 35), (s * 5.8, -5, 35.6), 1, .8, [WHITE, CREAM], n=3); H.blade((s * 7.2, -.4, 26), (s * 7.4, -3, 26.4), .8, .7, [WHITE], n=2)
        H.tube(curve([(s * 7, 5, 36), (s * 14, 8, 40), (s * 21, 3, 37), (s * 25, -6, 31), (s * 29, -9, 34), (s * 33, -5, 33)], 18), lambda t: 1.0 * (1 - t) + .22, lambda i, j: GILT if j % 2 else GILTD, 5)  # râu
        A = [(s * 5, 13, 5), (s * 8, 21, 0), (s * 10, 28, -7), (s * 9, 36, -13), (s * 12, 43, -16)]; H.tube(curve(A, 15), lambda t: 1.9 - 1.5 * t, lambda i, j: CREAM if i < 11 else GILT, 7)
        for b, e in (((s * 8.2, 21.6, -.4), (s * 13, 28, 4)), ((s * 10, 28.4, -7.4), (s * 17, 33, -9)), ((s * 9.2, 34, -12), (s * 5, 41, -8))): H.tube(curve([b, lerp(b, e, .5) + V3(0, -1, 0), e], 6), [1.2, 1.05, .9, .7, .45, .15], lambda i, j: CREAM if i < 3 else GILT, 6)
        H.blade((s * 10.5, 9, 3), (s * 20, 14, -6), 3, .9, [cols[1], cols[0], PINK[0]], bend=(0, 1, 2), side=(0, 1, .3), n=4)      # tai
        for q in range(9):                                                                                             # bờm ba tầng
            row = q // 3; a = .35 + (q % 3) * .62; b = V3(s * math.sin(a) * 11, math.cos(a) * 11 + 1, 1 - row * 4.5); e = V3(s * math.sin(a + .2) * (18 + row * 3), math.cos(a) * 20 - 1 - row * 3, -13 - row * 7 - (q % 2) * 4)
            H.blade(b, e, 3.6, 1.2, [mane[2], mane[1], mane[1], mane[0], (255, 244, 206)], bend=V3(s * 2, 4, 0), side=np.cross(unit(e - b), unit(V3(s * math.sin(a), math.cos(a), 0))), n=7)
        for q in range(3): b = V3(s * (6.6 - q * 1.8), -7, 14 + q * 6); H.blade(b, b + V3(s * 1.6, -7 + q, -4), 1.6, .7, [mane[2], mane[1], mane[0]], bend=(0, 0, 1.6), n=4)
    for q in range(4): b = V3(0, 14.4 - q * .3, 6 - q * 4); H.blade(b, b + V3(0, 10 - q, -11), 2.8, 1.2, [mane[2], mane[1], mane[0], (255, 244, 206)], bend=(0, 4, 2), side=(1, 0, 0), n=5)
    for q in range(3): b = V3(0, 9.6 - q, 21 + q * 5); H.blade(b, b + V3(0, 3.4, -3.4), 1.5, .7, [GILTD, GILT], n=3)
    if moss: H.blob((2, 15, 11), (5, 1.8, 4), LEAF, 2, .15, 7, 3); H.blob((-1.4, 8.6, 29), (3.4, 1.2, 3), LEAF, 8, .15, 6, 3)
    return H
def coil(t):
    a = -.5 + t * math.pi * 2 * 1.18; r = 56 - 22 * t; b = 3 + 11 * min(1, t * 1.9) ** .7; return V3(math.sin(a) * r, -4 + b * .45, math.cos(a) * r), b
def mother():
    m = M(); MN = [(255, 214, 122), (246, 148, 84), (208, 92, 76)]; C = JADE; n = 14; N = 66
    P = [coil(t)[0] for t in np.linspace(.0, 1, N)]; R = [coil(t)[1] for t in np.linspace(.0, 1, N)]
    neck = curve([P[-1], (24, 7, 8), (12, 17, -7), (0, 25, -2), (0, 26, 12), (0, 25.4, 20)], 15)[1:]; P += list(neck); R += list(np.linspace(13.2, 9.6, 14)); K = len(P)
    def col(i, j):
        d = min(j, n - j)                                       # 0 = sống lưng, n/2 = bụng
        if d >= n // 2 - 1: return CREAM if (i + d) % 3 else (250, 232, 190)            # yếm bụng chia ô
        if d <= 1: return LEAF[1] if (i * 7 + j * 3) % 5 < 2 and i < N else C[2]
        if d == 2: return C[1] if i % 3 else (74, 162, 146)
        return (124, 208, 178) if (i + d) % 2 == 0 else C[1] if rnd(i // 2, j) > .12 else (112, 198, 170)         # vảy xếp so le
    m.tube(P, R, col, n, (0, 1, 0))
    def weight(v, t):
        h = max(0, min(1, (v[1] - 1) / 12)); a = max(0, 1 - abs(t - .42) / .2); b = max(0, 1 - abs(t - .68) / .2); w = {'ThoA': a * h, 'ThoB': b * h}; w['Goc'] = 1 - sum(w.values()); return {q: x for q, x in w.items() if x > 1e-3}
    def tag(o, t=None):
        for i in range(o, len(m.V)):
            v = m.V[i]; tt = t if t is not None else min(range(N), key=lambda q: np.linalg.norm(P[q] - v)) / (N - 1); m.W[i] = weight(v, tt)
    for i in range(K):
        for j in range(n): m.W[i * n + j] = weight(m.V[i * n + j], i / (N - 1)) if i < N else ({'Dau': 1.0} if i > K - 6 else {'Goc': 1.0})
    for i in range(3, K - 7, 1):                          # vây lưng
        t = unit(P[i + 1] - P[i - 1]); sd = unit(np.cross(t, (0, 1, 0))); u = np.cross(sd, t); b = P[i] + u * R[i] * .9; o = len(m.V); s = R[i] * (.62 if i % 2 else .44); m.blade(b, b + u * s * 1.05 - t * s * .9, s * .6, s * .22, [MN[2], MN[1], MN[0]], side=t, bend=u * s * .2, n=4); tag(o, min(1, i / (N - 1)))
    for i, (t, off, r) in enumerate([(.3, 4, 5), (.36, -5, 6), (.45, 3, 7), (.52, -4, 6), (.6, 5, 7), (.66, -3, 6), (.74, 4, 6), (.8, -5, 6)]):
        p, b = coil(t); q = unit(coil(t + .01)[0] - p); sd = np.cross(q, (0, 1, 0)); c = p + V3(0, math.sqrt(max(1, b * b - off * off)), 0) + sd * off; o = len(m.V); m.blob(c, (r, 1.7, r * .9), LEAF, i, .16, 7, 3)
        if i % 2 == 0: m.tube(curve([c, c + V3(.6, 4, 0), c + V3(-.4, 8, .4)], 4), [.9, .7, .6, .4], WOOD[1], 5); m.blob(c + V3(0, 10, 0), (4.6, 3.6, 4.4), LEAF, i + 9, .13, 7, 4); m.blob(c + V3(3, 8, 1), (2.8, 2.2, 2.8), LEAF, i + 19, .13, 6, 3)
        tag(o, t)
    for s, a in ((1, 1.05), (-1, -.95)):                    # hai chân trước gập, đặt lên bờ
        b = V3(math.sin(a) * 38, 4, math.cos(a) * 38); f = V3(math.sin(a * .8) * 57, -2.4, math.cos(a * .8) * 57); m.w = {'Goc': 1.0}; m.tube(curve([b, lerp(b, f, .5) + V3(0, 5, 0), f], 6), [6.4, 6, 5, 4.2, 4, 4.4], lambda i, j: C[1] if j % 2 else C[0], 8, (0, 1, 0)); d = unit(f * V3(1, 0, 1))
        for q in (-1, 0, 1, 2): e = unit(d + np.cross(d, (0, 1, 0)) * (q - .5) * .42); m.tube([f + e * 2, f + e * 6 + V3(0, .6, 0), f + e * 8.6 - V3(0, .8, 0)], [2, 1.8, 1.4], C[0], 6); m.blade(f + e * 8, f + e * 12.4 - V3(0, 2, 0), 1.1, .9, [CREAM, WHITE], bend=(0, .8, 0), side=np.cross(e, (0, 1, 0)), n=3)
    m.w = {'Goc': 1.0}; T = P[0]; d = unit(P[0] - P[1])       # chùm lông đuôi
    for i in range(7): a = (i - 3) * .3; e = rotY(a) @ d; m.blade(T, T + e * (15 - abs(i - 3) * 2) + V3(0, 4 + (i % 2) * 3, 0), 2.6, 1, [MN[2], MN[1], MN[0], (255, 244, 206)], bend=(0, 3, 0), side=(0, 1, 0) if i % 2 else np.cross(e, (0, 1, 0)), n=5)
    H = big_head(m, JADE, MN, 'closed'); m.w = {'Dau': 1.0}; H.W = [None] * len(H.V); m.join(H, rotX(.1), (0, 24.4, 17)); m.w = None; return m
def cave_mouth():
    """Cửa Động Ngọc: hàm rồng đá ôm miệng hang bán kính 27 (tâm cao 31). Gốc ở mặt biển y = 0, tâm cửa; +Z ra ngoài"""
    m = M(); S = [(206, 216, 222), (166, 180, 194), (112, 126, 150)]; MN = [(178, 240, 208), (98, 196, 168), (48, 138, 134)]; R = []; n = 26
    for i in range(n):                                     # môi trên cuộn thành vòm
        a = lerp(-.36, math.pi + .36, i / (n - 1)); c, s = math.cos(a), math.sin(a); o = V3(c, s, 0); top = max(0, s) ** 1.5; w = 7 + 5 * top + (1.4 if i % 2 else 0); q = V3(0, 31, 0) + V3(c * 28.4, s * 28.4, 0); d = 7 + 11 * top
        R.append([q + V3(0, 0, -20), q + V3(0, 0, d * .7), q + o * w * .3 + V3(0, 0, d), q + o * w * .8 + V3(0, 0, d * .9), q + o * w * 1.15 + V3(0, 0, d * .3), q + o * w * 1.2 + V3(0, 0, -20)])
    ring_loft(m, R, lambda i, j: (214, 150, 140) if j in (0, 5) else CREAM if j == 1 else S[0] if j == 2 else S[(i + j) % 2 + 1] if j != 3 else S[1])
    N = M(); k = 12                                        # sống mũi nhô ra trên vòm
    ring_loft(N, [[V3(math.sin(j / k * 6.283) * w, y + math.cos(j / k * 6.283) * h, z) for j in range(k)] for z, w, y, h in ((-36, 30, 74, 18), (-14, 27, 75, 16), (2, 19, 73, 11), (14, 15, 70, 9), (22, 15.5, 69.5, 9.4), (28, 11, 68.5, 6.6), (30, 5, 68, 3))], lambda i, j: S[0] if j in (0, 1, 11) else S[1] if j in (2, 10, 3, 9) else S[2]); m.join(N)
    for s in (-1, 1):
        m.blob((s * 7.6, 73, 25), (5, 3.8, 5), S, 2, .04, 8, 4); m.blob((s * 8.8, 71.6, 29.2), (2.2, 1.7, 1.6), (INK,) * 3, 1, 0, 6, 2)
        m.blob((s * 21, 80, 4), (8.6, 7.4, 8.6), S, 5, .04, 9, 5)
        for q in range(5): b = V3(s * (10 + q * 4.6), 86 + q * .4, 11 - q * 2.6); m.blade(b, b + V3(s * (7 + q * 3), 13 - q * 1.2, -8 - q), 4.4, 1.8, [MN[2], MN[1], MN[0]], bend=(0, 3, 4), side=(0, .5, 1), n=4)
        A = [(s * 15, 88, -8), (s * 22, 106, -16), (s * 30, 122, -26), (s * 29, 138, -34), (s * 38, 152, -36)]; m.tube(curve(A, 12), lambda t: 4.6 - 3.6 * t, lambda i, j: CREAM if i < 8 else GILT, 7)
        for b, e in (((s * 23, 108, -17), (s * 38, 122, -10)), ((s * 30, 123, -27), (s * 48, 134, -28)), ((s * 29, 134, -32), (s * 16, 148, -26))): m.tube(curve([b, lerp(b, e, .5) + V3(0, -2, 0), e], 5), [3, 2.6, 2, 1.4, .3], lambda i, j: CREAM if i < 3 else GILT, 6)
        for q in range(9): a = 1.2 - q * .27; b = V3(s * (33 + 4 * math.cos(a)), 34 + 44 * max(-.5, math.sin(a)), -12); e = b + V3(s * (26 * math.cos(a * .7) + 5 * (q % 2)), 20 * math.sin(a) + 7, -10 + 4 * (q % 3)); m.blade(b, e, 6.4, 2.4, [MN[2], MN[1], MN[1], MN[0], (232, 255, 226)], bend=V3(s * 2, 5, 6), side=np.cross(unit(e - b), (0, 0, 1)), n=5)
        m.tube(curve([(s * 13, 67, 22), (s * 30, 74, 27), (s * 43, 60, 20), (s * 41, 40, 16), (s * 47, 22, 18), (s * 42, 8, 22)], 18), lambda t: 2 - 1.5 * t, lambda i, j: GILT if j % 2 else GILTD, 6)
        m.blade((s * 17, 57, 8), (s * 18.5, 42.5, 9), 4, 3.4, [WHITE, CREAM], n=4); m.blade((s * 7.5, 60.5, 13), (s * 8, 53, 14), 2.4, 2.2, [WHITE], n=3); m.blade((s * 25.5, 47, 5), (s * 25.8, 39, 5.6), 2.2, 2, [WHITE], n=3)
        m.blade((s * 25.5, 6, 6), (s * 26.5, 21, 8), 3.6, 3, [WHITE, CREAM], n=4); m.blob((s * 34, 2, 2), (11, 9, 12), S, 7, .12, 8, 4); m.blob((s * 47, -1, 0), (9, 7, 9), S, 9, .14, 7, 4)
    return m
def cave_eyes():
    m = M()
    for s in (-1, 1): m.blob((s * 23.4, 79.4, 9), (5.2, 3.6, 4.6), ((206, 255, 236), (120, 246, 212), (120, 246, 212)), 1, 0, 9, 4); m.blade((s * 24.4, 76.4, 13.6), (s * 24.4, 82.6, 13.4), 1.1, .5, [INK], n=3)
    return m

L4 = [('B0', None, (0, 0, 0)), ('B1', 'B0', (0, -3.33, 0)), ('B2', 'B1', (0, -6.66, 0)), ('B3', 'B2', (0, -9.4, 0))]
JOBS = {
    'WorldGateTop': (gate_top, {}), 'WorldShrine': (shrine, {}), 'WorldStele': (stele, {'outline': .1}), 'WorldRoofBia': (lambda: roof(21, 21, 7.4, 2.4, 1.15), {}), 'WorldTower': (tower, {}),
    'WorldStairDragon': (stair_dragon, {'outline': .09}), 'WorldNestRoof': (nest_roof, {}), 'WorldNestBed': (nest_bed, {}), 'WorldNestRock': (nest_rock, {}), 'WorldLotusStand': (lotus_stand, {}),
    'WorldBanner': (banner, {'bones': L4}), 'WorldDrumLac': (drum_lac, {}), 'WorldDrumDeer': (drum_deer, {}), 'WorldDrumBoat': (drum_boat, {}), 'WorldDrumGeo': (drum_geo, {}), 'WorldDrumStar': (drum_star, {}),
    'WorldTreeA': (tree_a, {}), 'WorldTreeB': (tree_b, {}), 'WorldPalm': (palm, {}), 'WorldBamboo': (bamboo, {}), 'WorldVine': (vine, {}), 'WorldBanyan': (banyan, {}), 'WorldLotus': (lotus, {}),
    'WorldBrazier': (brazier, {}), 'WorldFlame': (flame, {}), 'WorldStack': (stack, {}), 'WorldFarA': (lambda: far(3), {}), 'WorldFarB': (lambda: far(8), {}), 'WorldCloud': (cloud, {}),
    'WorldJunk': (junk, {}), 'WorldSampan': (sampan, {}), 'WorldRaftRoof': (raft_roof, {}), 'WorldBird': (bird, {'bones': [('Body', None, (0, 0, 0)), ('WingL', 'Body', (-.3, .15, 0)), ('WingR', 'Body', (.3, .15, 0))]}),
    'WorldStalactite': (stalactite, {}), 'WorldStalagmite': (stalagmite, {}), 'WorldCluster': (cluster, {}), 'WorldShroom': (shroom, {}), 'WorldShaft': (shaft, {}), 'WorldFall': (fall, {}), 'WorldRice': (rice, {}), 'WorldBuffalo': (buffalo, {'outline': .07}),
    'WorldMother': (mother, {'outline': .34, 'ink': (.09, .22, .27), 'bones': [('Goc', None, (0, 0, 0)), ('ThoA', 'Goc', (0, 0, 0)), ('ThoB', 'Goc', (0, 0, 0)), ('Dau', 'Goc', (0, 16, 12))]}),
    'WorldCaveMouth': (cave_mouth, {'outline': .4, 'ink': (.13, .18, .27)}), 'WorldCaveEyes': (cave_eyes, {}),
}
for _k in 'ABC': JOBS['WorldLantern' + _k] = (lambda k=_k: lantern(k), {})
for _k in ('Fire', 'Ice', 'Storm', 'Wind'): JOBS['WorldEmblem' + _k] = (lambda k=_k: emblem(k), {})
if __name__ == '__main__':
    import bpy; bpy.ops.wm.read_factory_settings(use_empty=True); want = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else sys.argv[1:]
    for name, (fn, o) in JOBS.items():
        if not want or name in want or name[5:] in want: export(fn(), name, **o)
    print('tổng tam giác', sum(COUNT.values()), 'mesh', len(COUNT))
