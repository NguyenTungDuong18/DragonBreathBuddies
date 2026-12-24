"""Mặt trống đồng Đông Sơn cho quảng trường (bố cục Ngọc Lũ / Hoàng Hạ): sao 14 cánh xen lông công, vòng chấm có tiếp tuyến,
vành chữ S + răng lược, vành người múa - nhà sàn - thuyền, vành hươu - hạc, vành chim Lạc bay.
Mỗi họa tiết dựng bằng hai thứ: nét mảnh đều (gờ nổi vát hai mái) và mảng đặc có vát cạnh. Mọi mặt đều hướng lên nên không cần lo chiều xoay.
Giữ nguyên cách đặt trong SceneList: Star 1 bản, Lac 6 bản (2 chim mỗi mảnh), Deer 6 bản (3 hình), Boat 8 bản, Geo 12 bản (mỗi bản 3 vòng chấm)."""
import math, os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import M, V3, curve, rnd, unit
sh = lambda c, k: tuple(max(0, min(255, int(v * k))) for v in c)
mix2 = lambda a, b, t: tuple(int(x * (1 - t) + y * t) for x, y in zip(a, b))

# ---------- bảng màu đồng cổ ----------
GOLD = [(252, 226, 148), (242, 204, 120), (226, 180, 100)]            # mặt gờ sáng mòn
GOLD_LIT, GOLD_DK = (255, 238, 176), (150, 104, 60)                   # mái sáng, mái tối của gờ
PAT = [(150, 206, 176), (110, 170, 146), (84, 140, 120)]             # gỉ đồng xanh
PAT_DK = (52, 98, 92)
INK = (58, 40, 32)
BASE = {'star': [(192, 144, 80), (184, 136, 76), (176, 128, 72)], 'lac': [(184, 136, 76), (176, 128, 72), (168, 120, 68)],
        'deer': [(132, 90, 60), (126, 86, 58), (120, 82, 56)], 'boat': [(172, 124, 70), (164, 116, 66), (156, 110, 62)], 'geo': [(126, 86, 58), (120, 82, 56), (114, 78, 54)]}
# Cao độ mặt trên các đĩa Part của YardBuilder: DrumTop0 + (i - 1) * DrumStep, đĩa trong cao hơn. Khớp WorldLayout.Plaza: DrumTop0 = -0.36, DrumStep = 0.1; TamTrong (r 5.4) có mặt trên = DrumTop0 + 10 * DrumStep = 0.64
TOP0, STEP, LIFT = -.36, .1, .07
BASE = {k: [tuple(min(255, int(v * 1.13)) for v in c) for c in cs] for k, cs in BASE.items()}   # sáng hơn: trong Studio màu tối và nâu hơn hình dựng
TOPS = [(5.4, TOP0 + 10 * STEP), (19.6, TOP0 + 9 * STEP), (20.4, TOP0 + 8 * STEP), (34.2, TOP0 + 7 * STEP), (35, TOP0 + 6 * STEP), (43.2, TOP0 + 5 * STEP), (44, TOP0 + 4 * STEP), (53.2, TOP0 + 3 * STEP), (54, TOP0 + 2 * STEP), (60, TOP0 + STEP), (61.4, TOP0)]
CF = {'star': 0, 'lac': 0, 'deer': 0, 'boat': 0, 'geo': 0}   # mọi mesh WorldDrum* đặt ở CFrame y = 0: cao độ thật đã nằm trong mesh
LIGHT = unit((-.4, .8, .45))
RELIEF = 1.0   # gờ nổi chỉ 0,1-0,2 stud, mặt trên phẳng

def top_at(r0, r1=None):
    """Mặt trên (toạ độ thế giới) của đĩa Part cao nhất trong khoảng bán kính r0..r1"""
    r1 = r0 if r1 is None else r1; best = -9
    for r in np.linspace(r0, r1, 6):
        best = max(best, next((y for rad, y in TOPS if rad >= r), -.36))
    return best
def base_y(kind, r0, r1=None): return top_at(r0, r1) + LIFT - CF[kind]

def hashed(a, b, c=0): return rnd(a * 7.13, b * 3.71, c)
def metal(seed, patina=0.0, worn=.35):
    """(mặt, mái sáng, mái tối) cho một nét: phần lớn vàng đồng, có chỗ gỉ xanh, có chỗ mòn sáng"""
    t = rnd(seed, 1)
    if t < patina: p = PAT[int(rnd(seed, 2) * 3) % 3]; return p, tuple(min(255, int(c * 1.12)) for c in p), PAT_DK
    g = GOLD[0] if rnd(seed, 3) < worn else GOLD[1 + int(rnd(seed, 4) * 2) % 2]
    return g, GOLD_LIT, GOLD_DK

# ---------- bối cảnh dựng ----------
class Ctx:
    """map(x, r) -> (X, Z); y là cao độ nền cục bộ của họa tiết; seed tạo biến thiên màu"""
    def __init__(s, m, map, y, seed=1): s.m, s.map, s.y, s.seed = m, map, y, seed; s.k = 0; s.lv = 0; s.pl = 0
    def p(s, x, r, dy=0.0): X, Z = s.map(x, r); return V3(X, s.y + dy * RELIEF, Z)
    def tone(s, patina=0.0, worn=.35): s.k += 1; return metal(s.seed * 131 + s.k, patina, worn)
def arc_map(rc, a0):
    return lambda x, r: (math.sin(a0 + x / rc) * (rc + r), -math.cos(a0 + x / rc) * (rc + r))
def polar_map(a):
    c, s = math.cos(a), math.sin(a); return lambda v, u: (s * u + c * v, -c * u + s * v)

def up_face(m, P, col):
    n = np.zeros(3)
    for i in range(len(P)): n += np.cross(P[i], P[(i + 1) % len(P)])
    if n[1] < 0: P = P[::-1]
    m.add(list(P), [tuple(range(len(P)))], [col], False)
def shade_of(P, lit, dark):
    n = unit(np.cross(P[1] - P[0], P[2] - P[0]))
    if n[1] < 0: n = -n
    return lit if np.dot(n, LIGHT) > .72 else dark

def area(poly): return sum(poly[i][0] * poly[(i + 1) % len(poly)][1] - poly[(i + 1) % len(poly)][0] * poly[i][1] for i in range(len(poly))) / 2
def ccw(poly): return list(poly) if area(poly) > 0 else list(poly)[::-1]
def inset(poly, d):
    """Thu đa giác ngược chiều kim đồng hồ vào trong d (nối nhọn có giới hạn)"""
    n = len(poly); o = []
    for i in range(n):
        a, b, c = np.array(poly[i - 1], float), np.array(poly[i], float), np.array(poly[(i + 1) % n], float)
        d1, d2 = b - a, c - b; d1 /= max(np.linalg.norm(d1), 1e-9); d2 /= max(np.linalg.norm(d2), 1e-9)
        nn = np.array([-d1[1] - d2[1], d1[0] + d2[0]]); l = np.linalg.norm(nn)
        o.append(tuple(b + (nn / l * d * min(2.0, 2 / max(l, .5)) if l > .05 else 0)))
    return o

def plate(c, poly, h=.16, b=.1, top=None, lit=GOLD_LIT, dark=GOLD_DK):
    """Mảng đặc nổi có vát cạnh"""
    from mathutils.geometry import tessellate_polygon
    m = c.m; poly = ccw(poly); top = top or c.tone()[0]; ins = inset(poly, b); n = len(poly)
    h = .10 + .05 * (c.pl % 3); c.pl += 1; b = max(b, .1)                                  # mảng chồng nhau lệch tầng 0,05; nổi 0,10-0,20; vát mép mềm
    B = [c.p(x, r) for x, r in poly]; T = [c.p(x, r, h) for x, r in ins]
    for i in range(n):
        j = (i + 1) % n; f = [B[i], B[j], T[j], T[i]]; up_face(m, f, shade_of(np.array(f), lit, dark))
    try: tr = tessellate_polygon([[(x, y, 0) for x, y in ins]])
    except Exception: tr = [(0, i, i + 1) for i in range(1, n - 1)]
    for t in tr: up_face(m, [T[t[0]], T[t[1]], T[t[2]]], top)
def circle(cx, cy, r, n=8, a0=0.0): return [(cx + math.cos(a0 + i / n * 6.2832) * r, cy + math.sin(a0 + i / n * 6.2832) * r) for i in range(n)]
def dot(c, cx, cy, r, h=.2, n=7, top=None, lit=GOLD_LIT, dark=GOLD_DK):
    if r < .36: c.pl += 1; up_face(c.m, [c.p(x, y, .05 + .05 * (c.pl % 3)) for x, y in circle(cx, cy, r, 4, .8)], top or c.tone()[0]); return       # chấm nhỏ: một mảnh nổi
    plate(c, circle(cx, cy, r, n, .3), h, r * .32, top, lit, dark)

def stroke(c, pts, w=.4, h=.15, top=None, lit=None, dark=None, closed=False, mode=None, lift=0.0):
    """Nét mảnh đều: gờ nổi hai mái (mode ridge: 4 tam giác mỗi đoạn; flat: 2). w số hoặc danh sách theo điểm"""
    m = c.m; pts = [np.array(p, float) for p in pts]; n = len(pts)
    if mode is None: mode = 'ridge' if (max(w) if hasattr(w, '__len__') else w) >= .5 else 'flat'                           # nét mảnh: một dải phẳng; nét đậm: gờ hai mái
    if callable(w): W = [w(i / max(1, n - 1)) for i in range(n)]
    elif hasattr(w, '__len__'): W = list(np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(w)), w))
    else: W = [w] * n
    if top is None: t, l, d = c.tone(); top, lit, dark = top or t, lit or l, dark or d
    lit = lit or GOLD_LIT; dark = dark or GOLD_DK
    nr = []
    for i in range(n):
        a = pts[(i - 1) % n] if (closed or i > 0) else pts[0]; b = pts[(i + 1) % n] if (closed or i < n - 1) else pts[-1]
        t = b - a; t = t / max(np.linalg.norm(t), 1e-9); nr.append(np.array([-t[1], t[0]]))
        if closed or 0 < i < n - 1:
            t1 = pts[i] - a; t2 = b - pts[i]; t1 = t1 / max(np.linalg.norm(t1), 1e-9); t2 = t2 / max(np.linalg.norm(t2), 1e-9)
            q = np.array([-t1[1] - t2[1], t1[0] + t2[0]]); l = np.linalg.norm(q)
            if l > .2: nr[-1] = q / l * min(1.8, 2 / l)
    c.pl += 1; c.lv = c.pl % 3; d0 = (.05 + .05 * c.lv + lift) if mode == 'flat' else .02 + lift                                                    # nét phẳng cũng nổi cách nền tối thiểu 0,06 stud (sau khi nhân RELIEF)
    L = [c.p(*(pts[i] + nr[i] * W[i] / 2), d0) for i in range(n)]; R = [c.p(*(pts[i] - nr[i] * W[i] / 2), d0) for i in range(n)]; C = [c.p(*pts[i], h) for i in range(n)]
    for i in range(n if closed else n - 1):
        j = (i + 1) % n
        if mode == 'flat': up_face(m, [L[i], L[j], R[j], R[i]], top); continue
        up_face(m, [L[i], L[j], C[j], C[i]], lit); up_face(m, [C[i], C[j], R[j], R[i]], dark)
def blob2(pts, n=5):
    """Đường cong kín mượt qua các điểm (Catmull-Rom khép vòng)"""
    P = np.asarray(pts, float); k = len(P); out = []
    for i in range(k):
        a, b, c, d = P[(i - 1) % k], P[i], P[(i + 1) % k], P[(i + 2) % k]
        for j in range(n): f = j / n; out.append(tuple(.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f * f + (3 * b - a - 3 * c + d) * f ** 3)))
    return out
def line(pts, n=6): return [tuple(v) for v in curve(np.asarray(pts, float), n)]
def tf(pts, k=1.0, dx=0.0, dy=0.0, flip=False):
    return [((-x if flip else x) * k + dx, y * k + dy) for x, y in pts]

# ---------- hình vẽ: toạ độ cục bộ x tiến về phía mặt, y lên (ra ngoài vòng) ----------
def deer(c, ox, oy, k=1.0, flip=False):
    T = lambda p: tf(p, k, ox, oy, flip)
    body = blob2([(-3.1, .1), (-2.2, .9), (-.6, 1.05), (1.0, 1.0), (2.0, .55), (2.1, -.25), (1.0, -.62), (-1.0, -.62), (-2.6, -.4)], 2)
    plate(c, T(body), .17, .1)
    plate(c, T(blob2([(1.2, .7), (1.7, 1.9), (2.5, 2.8), (3.3, 3.0), (4.35, 2.3), (4.4, 2.0), (3.5, 2.0), (2.9, 1.5), (2.5, .5)], 2)), .17, .09)
    for a, b_, w in (((1.75, -.4), (2.25, -2.7), .42), ((1.0, -.5), (1.15, -2.75), .4), ((-2.6, -.1), (-3.25, -1.45), .46), ((-1.6, -.5), (-1.55, -2.75), .4)):
        mid = ((a[0] + b_[0]) / 2 + (.2 if a[0] < 0 else .0), (a[1] + b_[1]) / 2)
        stroke(c, T(line([a, mid, b_], 4)), [w, w * .8, w * .62], .14)
        if a[0] < 0 and b_[0] < -3: stroke(c, T(line([(-3.25, -1.45), (-2.9, -2.1), (-3.0, -2.75)], 3)), .36, .14)
    stroke(c, T(line([(-3.0, .5), (-3.8, 1.2)], 3)), .5, .14)
    A = [(3.35, 3.0), (2.5, 4.3), (1.2, 5.0), (.2, 5.0)]; stroke(c, T(line(A, 6)), .3, .14)
    for a, b_ in (((2.9, 3.8), (3.7, 4.9)), ((2.2, 4.5), (2.8, 5.7)), ((1.2, 4.95), (1.0, 6.1))): stroke(c, T(line([a, ((a[0] + b_[0]) / 2 + .1, (a[1] + b_[1]) / 2), b_], 3)), .26, .13)
    for x, y in ((-1.9, .35), (-.3, .3), (1.2, .1)): dot(c, *T([(x, y)])[0], .24 * k, .2, 6, INK, GOLD_DK, INK)
    dot(c, *T([(3.55, 2.55)])[0], .16 * k, .2, 5, INK, INK, INK)
def crane(c, ox, oy, k=1.0, flip=False):
    """Hạc đứng: cổ cong, mỏ dài, chân dài, đuôi xòe"""
    T = lambda p: tf(p, k, ox, oy, flip)
    plate(c, T(blob2([(-2.2, .5), (-1.0, 1.3), (1.2, 1.4), (2.3, 1.0), (1.2, .3), (-.8, .0)], 2)), .17, .1)
    stroke(c, T(line([(1.4, 1.1), (2.4, 2.0), (1.7, 3.0), (2.0, 4.1), (2.7, 4.6)], 4)), [.7, .6, .55, .5, .45], .15)
    plate(c, T(blob2([(2.4, 4.9), (3.0, 4.9), (3.2, 4.4), (2.7, 4.2)], 2)), .17, .06)
    stroke(c, T(line([(3.1, 4.65), (4.6, 4.4), (6.0, 4.0)], 3)), [.36, .3, .12], .14)
    stroke(c, T(line([(2.3, 4.9), (1.6, 5.5), (1.0, 5.4)], 3)), .22, .12); stroke(c, T(line([(2.5, 5.0), (2.0, 5.8)], 2)), .2, .12)
    for x, w in ((-.1, .26), (.6, .24)): stroke(c, T(line([(x, .2), (x - .1, -1.3), (x, -2.3), (x + .9, -2.6)], 3)), w, .14)
    for i, (dx, dy) in enumerate(((-3.8, -.4), (-3.9, .5), (-3.5, 1.4))): stroke(c, T(line([(-2.0, .5 + i * .3), (dx, dy)], 3)), .3, .13)
    for i in range(3): stroke(c, T(line([(-.3 - i * .45, 1.1), (-1.6 - i * .5, .55 - i * .1)], 3)), .22, .12, GOLD[2])
    dot(c, *T([(2.95, 4.5)])[0], .12 * k, .18, 5, INK, INK, INK)
def lac_bird(c, ox, oy, k=1.0, lite=False):
    """Chim Lạc bay mặt về +x: mỏ dài, cổ thanh, hai cánh hất ra phía sau, đuôi xòe ba dải dài, chân duỗi"""
    T = lambda p: tf(p, k, ox, oy)
    plate(c, T(blob2([(-3.6, 0), (-1.8, .78), (1.2, .72), (3.0, .3), (3.2, -.3), (1.0, -.74), (-1.8, -.74)], 2)), .18, .1)
    stroke(c, T(line([(2.6, .25), (3.7, .7), (4.4, .45)], 3)), [.62, .5, .42], .16)
    plate(c, T(blob2([(4.1, .8), (4.7, .78), (4.9, .35), (4.4, .14), (4.0, .4)], 2)), .18, .06)
    stroke(c, T(line([(4.8, .5), (6.0, .46), (7.5, .3)], 3)), [.38, .3, .1], .16)
    for i in range(1 if lite else 3): stroke(c, T(line([(4.2, .95), (3.4 - i * .5, 1.4 + i * .28), (2.8 - i * .6, 1.55 + i * .5)], 3)), .24, .13, GOLD[2])      # mào
    dot(c, *T([(4.55, .52)])[0], .14, .2, 5, INK, INK, INK)
    for s in (1, -1):                                                                                                                         # cánh: bầu cánh + 5 lông cánh
        plate(c, T(blob2([(1.8, s * .5), (.6, s * 2.3), (-1.4, s * 3.1), (-2.5, s * 2.4), (-1.3, s * .8), (0, s * .45)], 2)), .17, .1, GOLD[1] if s > 0 else GOLD[2])
        for i in range(3 if lite else 5):
            a = (.4 + i * .52) * s; tip = (-3.1 - i * .75, s * (5.8 - i * .52)); r0 = (1.0 - i * .62, s * (1.0 + i * .5))
            stroke(c, T(line([r0, ((r0[0] + tip[0]) / 2 + .35, (r0[1] + tip[1]) / 2), tip], 4)), [.62, .56, .46, .3], .15, GOLD[0] if i % 2 else GOLD[1])
        for i in range(0 if lite else 4): stroke(c, T(line([(1.0 - i * .8, s * (.7 + i * .35)), (-.2 - i * .8, s * (1.9 + i * .3))], 2)), .2, .12, GOLD[2], mode='flat')
    for i in range(2 if lite else 3):
        d = (i - 1 + (.5 if lite else 0)) * 1.15; stroke(c, T(line([(-3.4, d * .2), (-5.2, d * .7), (-7.4 - i % 2 * 1.0, d * 1.4)], 4)), [.7, .55, .45, .12], .15)
    if not lite: stroke(c, T(line([(-1.2, -.5), (-2.8, -1.0), (-4.2, -1.5)], 3)), .22, .13); stroke(c, T(line([(-.8, -.5), (-2.4, -.4), (-3.4, -.9)], 3)), .2, .13)
def dancer(c, ox, oy, k=1.0, flip=False, arms=0):
    """Người hóa trang lông chim, tay giơ, váy lông"""
    T = lambda p: tf(p, k, ox, oy, flip)
    dot(c, *T([(0, 3.75)])[0], .46 * k, .18, 6)
    for i, (dx, dy) in enumerate(((-.7, 5.4), (0, 5.8), (.7, 5.4))): stroke(c, T(line([(0, 4.1), (dx * .6, 4.9), (dx, dy)], 3)), .22, .12, GOLD[i % 2 + 1])
    plate(c, T([(-.55, 1.3), (.55, 1.3), (.45, 3.1), (-.45, 3.1)]), .17, .08)
    plate(c, T([(-.7, 1.4), (.7, 1.4), (1.2, -.2), (.3, .1), (0, -.7), (-.3, .1), (-1.2, -.2)]), .17, .08, GOLD[2])
    stroke(c, T(line([(-.25, .0), (-.45, -1.4), (-.6, -2.6)], 3)), .38, .14); stroke(c, T(line([(.25, .0), (.5, -1.4), (.9, -2.6)], 3)), .38, .14)
    if arms == 0: A = [[(-.4, 2.9), (-1.3, 2.5), (-1.6, 3.7)], [(.4, 2.9), (1.4, 3.2), (1.9, 4.2)]]
    else: A = [[(-.4, 2.9), (-1.4, 3.4), (-2.0, 4.4)], [(.4, 2.9), (1.3, 2.3), (1.9, 2.9)]]
    for a in A: stroke(c, T(line(a, 3)), .3, .13)
def stilt_house(c, ox, oy, k=1.0):
    T = lambda p: tf(p, k, ox, oy)
    for x in (-3.6, 0, 3.6): stroke(c, T([(x, -2.7), (x, .6)]), .36, .15)
    plate(c, T([(-4.8, .55), (4.8, .55), (4.8, 1.05), (-4.8, 1.05)]), .17, .08)
    plate(c, T([(-3.5, 1.05), (3.5, 1.05), (3.5, 2.5), (-3.5, 2.5)]), .17, .08, GOLD[2])
    for x in (-2.2, 0, 2.2): plate(c, T(circle(x, 1.8, .38, 6)), .19, .05, INK, INK, INK)
    roof = blob2([(-6.2, 3.9), (-5.2, 2.5), (-2.8, 2.35), (0, 2.5), (2.8, 2.35), (5.2, 2.5), (6.2, 3.9), (5.3, 3.3), (2.8, 3.55), (0, 3.9), (-2.8, 3.55), (-5.3, 3.3)], 2)
    plate(c, T(roof), .18, .09, GOLD[1]); stroke(c, T(line([(-5.6, 3.1), (-2.8, 2.95), (0, 3.15), (2.8, 2.95), (5.6, 3.1)], 5)), .24, .13, GOLD[0])
    for s in (-1, 1): stroke(c, T(line([(s * 5.9, 3.8), (s * 6.5, 4.5), (s * 6.1, 5.2)], 3)), [.4, .3, .18], .15)
    stroke(c, T([(4.9, .6), (5.6, -1.6)]), .26, .13); stroke(c, T([(5.4, .6), (6.1, -1.6)]), .26, .13)
    for i in range(4): stroke(c, T([(5.0 + i * .18, .2 - i * .55), (5.65 + i * .18, .2 - i * .55)]), .18, .1, mode='flat')
def boat(c, ox, oy, k=1.0):
    """Thuyền đầu chim: lườn cong, đầu và đuôi vút, bốn người chèo hóa trang, trống giữa, sóng dưới"""
    T = lambda p: tf(p, k, ox, oy)
    hull = blob2([(-9.0, 2.9), (-8.2, .9), (-5.0, -.7), (0, -1.3), (5.0, -.7), (8.2, .9), (9.3, 3.0), (9.9, 3.1), (9.9, 2.6), (8.9, .3), (5.2, -1.6), (0, -2.1), (-5.2, -1.6), (-8.9, .2)], 2)
    plate(c, T(hull), .18, .1, GOLD[1])
    stroke(c, T(line([(-8.2, .7), (-4, -.2), (0, -.45), (4, -.2), (8.2, .7)], 6)), .26, .14, GOLD[0])
    stroke(c, T(line([(9.2, 2.9), (9.9, 3.8), (10.6, 3.6), (11.5, 3.1)], 4)), [.55, .44, .36, .12], .16); dot(c, *T([(10.2, 3.5)])[0], .13, .2, 5, INK, INK, INK)
    stroke(c, T(line([(-8.8, 2.7), (-9.7, 3.6), (-10.3, 4.6)], 3)), [.5, .36, .16], .16)
    for x in (-5.4, 0, 5.4): dancer(c, ox + x * k, oy + .05 * k, .72 * k, arms=int(x < 0))
    for x in (-3.6, 3.6): stroke(c, T(line([(x, .3), (x + 1.2, -2.7)], 2)), .22, .12, GOLD[2])
    plate(c, T(circle(0, 1.4, 1.15, 10)), .19, .12, GOLD[0]); plate(c, T(circle(0, 1.4, .55, 8)), .22, .1, GOLD[2]); dot(c, *T([(0, 1.4)])[0], .2, .26, 6, GOLD[0])
    for i, y in enumerate((-3.2, -3.9)): stroke(c, T(line([(-8 + i * 1.2, y), (-5 + i, y + .4), (-2 + i, y), (1 + i, y + .4), (4 + i, y), (7 + i, y + .4)], 5)), .26, .12, GOLD[2], mode='flat')


# ---------- nền, đường chỉ, hàng chấm ----------
def underlay(c, kind, r0, r1, ang0, ang1, cell=3.0, rc=None, seed=0):
    """Nền đồng: chuyển sắc mềm theo bán kính (mỗi vòng một màu, không loang ô), rỉ xanh nhạt chỉ ở hai mép vành. ang theo radian quanh tâm trống"""
    m = c.m; cols = BASE[kind]; rc = rc or (r0 + r1) / 2; na = max(2, int(round((ang1 - ang0) * rc / cell))); nr = max(2, int(round((r1 - r0) / 2.4)))
    for j in range(nr):
        u = (j + .5) / nr; col = mix2(cols[0], cols[2], u); col = sh(col, 1.04 - .1 * math.sin(u * math.pi))
        if j == 0 or j == nr - 1: col = mix2(col, PAT[2], .06)
        p, q = r0 + (r1 - r0) * j / nr, r0 + (r1 - r0) * (j + 1) / nr
        for i in range(na):
            a, b = ang0 + (ang1 - ang0) * i / na, ang0 + (ang1 - ang0) * (i + 1) / na
            up_face(m, [V3(math.sin(u_) * w, c.y, -math.cos(u_) * w) for u_, w in ((a, p), (b, p), (b, q), (a, q))], col)
def ring_line(m, y, r, a0, a1, w=.4, seed=1, h=.14, n=None):
    """Đường chỉ tròn bán kính r từ góc a0 tới a1"""
    c = Ctx(m, arc_map(r, 0), y, seed); n = n or max(4, int((a1 - a0) * r / 3.0))
    stroke(c, [((a0 + (a1 - a0) * i / n) * r, 0) for i in range(n + 1)], w, h, mode='flat')
def ring_ticks(m, y, r, a0, a1, step, ln, seed=1):
    """Vành vạch lược: vạch ngắn hướng tâm, cách đều"""
    c = Ctx(m, arc_map(r, 0), y, seed); n = max(1, int(round((a1 - a0) * r / step)))
    for i in range(n): x = ((i + .5) * (a1 - a0) / n + a0) * r; stroke(c, [(x, -ln / 2), (x, ln / 2)], .26, .1, GOLD[i % 2 + 1], mode='flat')
def ring_dots(m, y, r, a0, a1, step, rd=.28, n=5, h=.15, seed=1):
    c = Ctx(m, arc_map(r, 0), y, seed); na = max(1, int(round((a1 - a0) * r / step)))
    for i in range(na): dot(c, ((i + .5) * (a1 - a0) / na + a0) * r, 0, rd, h, n, GOLD[(i % 2) + 1])

# ---------- năm mesh ----------
def star():
    m = M(); y = base_y('star', 5.6, 19.5); yh = top_at(3) + LIFT; ID = lambda x, r: (x, -r)
    c0, ch = Ctx(m, ID, y, 3), Ctx(m, ID, yh, 3)
    underlay(c0, 'star', 5.6, 19.4, 0, 6.2832, 3.0, 12, 3)
    ring_line(m, yh, 5.55, 0, 6.2832, .42, 4, n=48)
    plate(ch, circle(0, 0, 5.0, 20), .12, .15, (250, 226, 158), GOLD_LIT, GOLD[2])                 # mặt trời giữa: đĩa, tia ngắn, chấm tâm
    for i in range(20):
        a = i / 20 * 6.2832; stroke(ch, [(math.sin(a) * 3.1, math.cos(a) * 3.1), (math.sin(a) * 4.6, math.cos(a) * 4.6)], .3, .25, GOLD[2 - i % 2], mode='ridge', lift=0)
    ring_line(m, yh + .24, 2.6, 0, 6.2832, .32, 6, n=40); dot(ch, 0, 0, 1.5, .24, 8, (255, 238, 176))
    for i in range(14):
        a = i / 14 * 6.2832; d = math.pi / 14; cr = Ctx(m, polar_map(a), y, i); cr.pl = i % 3; cf = Ctx(m, polar_map(a + d), y, i + 40); cf.pl = 1
        tone = (238, 200, 118) if i % 2 else (226, 184, 100)
        plate(cr, [(-1.6, 5.9), (-.35, 12), (0, 16.7), (.35, 12), (1.6, 5.9), (0, 6.4)], .2, .14, tone)                                # tia nhọn
        stroke(cr, [(0, 7.2), (0, 15.8)], .3, .25, GOLD_DK, GOLD_DK, GOLD_DK, mode='ridge', lift=0)
        stroke(cr, [(-1.1, 6.9), (-.5, 11.5), (-.12, 15.2)], .28, .25, mode='ridge', lift=0); stroke(cr, [(1.1, 6.9), (.5, 11.5), (.12, 15.2)], .28, .25, mode='ridge', lift=0)
        leaf = [(0, 7.4), (.7, 9.5), (.95, 12), (.5, 14.7), (0, 15.6), (-.5, 14.7), (-.95, 12), (-.7, 9.5)]  # lông công
        plate(cf, leaf, .16, .1, PAT[1] if i % 3 else PAT[0], PAT[0], PAT_DK)
        plate(cf, circle(0, 12.8, .5, 6), .2, .08, (60, 120, 112), PAT[1], PAT_DK)
        for j in range(4):
            yy = 8.6 + j * 1.0; w = .85 - abs(j - 1.5) * .08; stroke(cf, [(-w, yy + .25), (0, yy - .2), (w, yy + .25)], .2, .25, GOLD[1 + j % 2], mode='ridge', lift=0)
        stroke(cf, [(-.8, 8.6), (-.95, 12), (0, 15.9)], .22, .25, GOLD[0], mode='ridge', lift=0); stroke(cf, [(.8, 8.6), (.95, 12), (0, 15.9)], .22, .25, GOLD[0], mode='ridge', lift=0)
    ring_line(m, y, 17.3, 0, 6.2832, .42, 7, n=56); ring_line(m, y, 19.2, 0, 6.2832, .46, 8, n=64); ring_dots(m, y, 18.25, 0, 6.2832, 3.5, .3, 5, .17, 9)
    return m
def lac():
    m = M(); rc = 27.2; y = base_y('lac', 20.6, 33.8); s6 = 6.2832 / 6
    underlay(Ctx(m, lambda x, r: (x, r), y, 5), 'lac', 20.6, 33.8, 0, s6, 3.0, rc, 7)
    ring_line(m, y, 21.7, 0, s6, .42, 20); ring_line(m, y, 32.7, 0, s6, .42, 21); ring_dots(m, y, 20.9, 0, s6, 3.0, .3, 5, .15, 22); ring_dots(m, y, 33.5, 0, s6, 3.0, .3, 5, .15, 23)
    for i in range(2): lac_bird(Ctx(m, arc_map(rc, (i + .5) / 12 * 6.2832), y, 10 + i), 0, 0, .78, lite=True)
    for i in range(2):                                                                      # đệm giữa các chim: chấm + hai cung nhỏ
        ca = Ctx(m, arc_map(rc, i / 12 * 6.2832), y, 30 + i)
        dot(ca, 0, 0, .34, .2, 6, GOLD[0]); stroke(ca, line([(-1.2, -1.4), (-.6, -2.0), (0, -2.1), (.6, -2.0), (1.2, -1.4)], 3), .26, .13); stroke(ca, line([(-1.2, 1.4), (-.6, 2.0), (0, 2.1), (.6, 2.0), (1.2, 1.4)], 3), .26, .13)
    return m
def deer_band():
    m = M(); rc = 39.0; y = base_y('deer', 35.3, 43.0); s6 = 6.2832 / 6
    underlay(Ctx(m, lambda x, r: (x, r), y, 5), 'deer', 35.3, 43.0, 0, s6, 3.0, rc, 9)
    for r_, sd in ((35.55, 41), (42.85, 42)): ring_ticks(m, y, r_, 0, s6, 3.0, .6, sd)                                   # vành vạch lược mảnh ở hai mép
    for i in range(3):
        c = Ctx(m, arc_map(rc, (i + .5) / 18 * 6.2832), y, 50 + i)
        if i % 3 != 1: deer(c, -.4, -.75, .84)
        else: crane(c, -.3, -.8, .84)
    return m
def boat_band():
    m = M(); rc = 48.6; y = base_y('boat', 44.4, 53.0); s8 = 6.2832 / 8
    underlay(Ctx(m, lambda x, r: (x, r), y, 5), 'boat', 44.4, 53.0, 0, s8, 3.0, rc, 12)
    ring_line(m, y, 45.0, 0, s8, .4, 60); ring_line(m, y, 52.4, 0, s8, .4, 61); ring_dots(m, y, 45.9, 0, s8, 3.8, .3, 4, .12, 62); ring_dots(m, y, 51.5, 0, s8, 3.8, .3, 4, .12, 63)
    c = Ctx(m, arc_map(rc, s8 / 2), y, 70)
    boat(c, 9.2, -.2, .80); stilt_house(c, -9.6, -.4, .9)
    return m
def geo():
    m = M(); s = 6.2832 / 12
    y = base_y('geo', 54.1, 59.9)                                                         # vành ngoài: răng lược + chữ S giữa hai đường chỉ
    underlay(Ctx(m, lambda x, r: (x, r), y, 5), 'geo', 54.3, 59.8, 0, s, 3.0, 57, 14)
    ring_line(m, y, 54.9, 0, s, .4, 80); ring_line(m, y, 59.2, 0, s, .4, 81)
    for k in range(3):                                                                    # ba chuỗi chữ S mỗi mảnh, giãn đều
        c = Ctx(m, arc_map(57, (k + .5) * s / 3), y, 90 + k)
        stroke(c, [(x, 1.5 * math.sin(x * 1.3)) for x in np.linspace(-4.2, 4.2, 13)], .55, .16, mode='ridge')
        for x in (-4.2 + 4.2 * 0, 0, 4.2): dot(c, x, 0, .5, .24, 6, GOLD[0])
    for i in range(10): up_face(m, [Ctx(m, arc_map(57, (i + .5) / 10 * s), y, 120).p(*q, .2) for q in ((-1.0, 2.8), (1.0, 2.8), (0, 1.3))], GOLD[1])   # răng cưa đều một cỡ
    y2 = base_y('geo', 33.4, 35.9); d = s / 3 * 34.6                                      # vòng tròn chấm có tiếp tuyến
    for i in range(3):
        c = Ctx(m, arc_map(34.6, (i + .5) / 3 * s), y2, 130 + i)
        plate(c, circle(0, 0, 1.28, 8), .12, .13, GOLD[1]); plate(c, circle(0, 0, .85, 6), .16, .12, (96, 62, 44), GOLD_DK, INK)
        dot(c, 0, 0, .34, .3, 4, GOLD[0]); stroke(c, circle(0, 0, 1.28, 8), .2, .16, GOLD_LIT, closed=True)
        for sg in (-1, 1):
            if i < 2: stroke(c, [(.7, sg * 1.05), (d - .7, sg * 1.05)], .22, .12, GOLD[0])
            if i == 2: stroke(c, [(.7, sg * 1.05), (d / 2, sg * 1.05)], .22, .12, GOLD[0])
            if i == 0: stroke(c, [(-d / 2, sg * 1.05), (-.7, sg * 1.05)], .22, .12, GOLD[0])
    for r, sd in ((43.6, 3), (53.6, 4)): ring_dots(m, base_y('geo', r - .4, r + .4), r, 0, s, 1.8, .27, 5, .14, sd)
    return m
JOBS = {'WorldDrumStar': (star, {}), 'WorldDrumLac': (lac, {}), 'WorldDrumDeer': (deer_band, {}), 'WorldDrumBoat': (boat_band, {}), 'WorldDrumGeo': (geo, {})}
