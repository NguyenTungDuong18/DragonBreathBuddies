"""Ve bo icon pixel 32x32 cua giao dien, xuat thanh du lieu diem anh src/client/Ui/IconData.luau.
Moi icon co bang mau rieng va 32 dong ky tu; '.' la trong suot.
  python build_icons.py [anh-xem.png]
Cach ve: net co be rong (stroke), khoi cau, da giac; to theo bac mau, anh sang tu tren trai, vien toi 1 diem.
"""
import sys, os, math
import numpy as np
from PIL import Image

N = 32
Y, X = np.mgrid[0:N, 0:N] + 0.5
BAYER = np.array([[0, 2], [3, 1]])[np.arange(N)[:, None] % 2, np.arange(N)[None] % 2] / 4 - 0.375

R = {  # nen0 nen1 nen2 | toi vua sang nong loi
    "Fire":  "180812 34101a 5c1a1c a82a1c e8541c ff9a2a ffd45a fff6cc".split(),
    "Wind":  "06181c 0b2c30 124a48 1c7a70 34b494 7ee6bc c4ffe0 ffffff".split(),
    "Ice":   "0a1430 122452 1c4080 2c6cb8 58a8e8 9cdcff d8f6ff ffffff".split(),
    "Storm": "120a2a 22124a 3c2078 6a3cc0 9c74f0 d0b8ff fff08a ffffff".split(),
    "Gold":  "1a1208 33220c 5c3a10 965a14 d28a20 f4bc3c ffe27c fffbd8".split(),
}
F, W, I, S, G = R["Fire"], R["Wind"], R["Ice"], R["Storm"], R["Gold"]
INK = "0a0d10"


def grow(m, diag=False):
    p = np.pad(m, 1)
    g = p.copy()
    for dx, dy in [(1, 0), (-1, 0), (0, 1), (0, -1)] + ([(1, 1), (-1, -1), (1, -1), (-1, 1)] if diag else []):
        g |= np.roll(np.roll(p, dx, 1), dy, 0)
    return g[1:-1, 1:-1]


def poly(pts):
    m = np.zeros((N, N), bool)
    j = len(pts) - 1
    for i in range(len(pts)):
        (x1, y1), (x2, y2) = pts[i], pts[j]
        if y1 != y2:
            m ^= ((y1 > Y) != (y2 > Y)) & (X < (x2 - x1) * (Y - y1) / (y2 - y1) + x1)
        j = i
    return m


def curve(pts, n=160):
    """duong cong Catmull-Rom qua cac diem"""
    P = np.array([pts[0]] + list(pts) + [pts[-1]], float)
    out = []
    k = len(pts) - 1
    for i in range(k):
        a, b, c, d = P[i:i + 4]
        for t in np.linspace(0, 1, n // k, endpoint=False):
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(out + [P[-1]])


def stroke(pts, w, smooth=True):
    """tra ve (r: 0 giua net .. 1 mep, t: 0..1 doc net, k: -1..1 lech trai phai)"""
    if smooth:
        C = curve(pts)
    else:
        P = np.array(pts, float)
        C = np.concatenate([np.linspace(a, b, 40, endpoint=False) for a, b in zip(P[:-1], P[1:])] + [P[-1:]])
    T = np.linspace(0, 1, len(C))
    wide = np.array([w(t) if callable(w) else w for t in T])
    dx, dy = X[..., None] - C[:, 0], Y[..., None] - C[:, 1]
    q = np.hypot(dx, dy) / np.maximum(wide, 1e-3)
    i = q.argmin(-1)
    g = np.gradient(C, axis=0)
    near = lambda a: np.take_along_axis(a, i[..., None], -1)[..., 0]
    k = (g[i, 0] * near(dy) - g[i, 1] * near(dx)) / (np.hypot(g[i, 0], g[i, 1]) + 1e-6) / np.maximum(wide[i], 1e-3)
    return q.min(-1), T[i], k


def ball(cx, cy, r):
    d = np.hypot(X - cx, Y - cy) / r
    nz = np.sqrt(np.clip(1 - d * d, 0, 1))
    return d < 1, np.clip(0.18 + 0.82 * ((X - cx) / r * -0.5 + (Y - cy) / r * -0.62 + nz * 0.6), 0, 0.999), d


def ell(cx, cy, rx, ry):
    return np.hypot((X - cx) / rx, (Y - cy) / ry)


class Icon:
    def __init__(s, ramp=None, cx=16, cy=16, reach=20):
        """co ramp thi nen toi, sang dan ve tam, chuyen bac bang cham xen"""
        s.c = np.full((N, N), "", dtype="<U6")
        if ramp:
            t = 1 - np.hypot(X - cx, Y - cy) / reach + BAYER * 0.22
            s.c[:] = ramp[0]
            s.put(t > 0.22, ramp[1])
            s.put(t > 0.55, ramp[2])

    def put(s, m, color):
        s.c[m] = color

    def tone(s, m, t, ramp, dither=0.0):
        k = np.clip(((t + BAYER * dither) * len(ramp)).astype(int), 0, len(ramp) - 1)
        s.c[m] = np.array(ramp)[k][m]

    def poly(s, pts, color):
        s.put(poly(pts), color)

    def line(s, pts, w, color, smooth=False):
        s.put(stroke(pts, w, smooth)[0] < 1, color)

    def px(s, color, *pts):
        for x, y in pts:
            if 0 <= x < N and 0 <= y < N:
                s.c[y, x] = color

    def done(s):
        """vat roi: vien toi quanh hinh va bong do 1 diem"""
        m = s.c != ""
        s.put(grow(m, True) & ~m, INK)
        m = s.c != ""
        d = np.zeros_like(m)
        d[1:, :] = m[:-1, :]
        s.put(d & ~m, "05070a")
        return s


def bolt(s, pts, ramp, w=2.4):
    r = stroke(pts, w, False)[0]
    s.put(r < 1, ramp[0])
    s.put(r < 0.66, ramp[1])
    s.put(r < 0.32, ramp[2])


ICONS = {}


def icon(f):
    ICONS[f.__name__] = f
    return f


# ---------------------------------------------------------------- bon kieu phun: dau rong ha mieng o goc duoi trai
def head(s, r):
    m = poly([(0, 14), (4, 12), (8, 12), (11, 14), (15, 14.6), (17, 16.6), (16, 18.6), (11, 19), (9.5, 20.5), (11, 23), (15, 25), (14.6, 27.2), (10, 28), (6, 27.2), (4, 29.5), (3.5, 32), (0, 32)])
    horn = poly([(7, 13), (4, 9), (0, 6), (0, 9.4), (2, 12), (3, 14)])
    s.put(grow(grow(m | horn, True)), r[0])
    s.put(m, r[3])
    s.put(horn, r[6])
    s.put(horn & (Y - X * 0.6 > 9), r[5])
    s.put(m & (Y > 20.6), r[2])
    s.poly([(6, 24), (11, 24), (14.4, 25.6), (10, 26.4), (6, 26)], r[3])
    s.poly([(3, 12.6), (8, 12), (11, 14), (15, 14.6), (17, 16.6), (10, 15.6), (3, 14.6)], r[5])
    s.poly([(3, 14.6), (10, 15.6), (12, 17), (3, 16.8)], r[4])
    s.px(r[0], (7, 17), (8, 17), (6, 16), (15, 16))
    s.px(r[7], (7, 16), (8, 16), (12, 19), (14, 19), (12, 24), (14, 24))
    s.px(r[4], (3, 19), (2, 22), (5, 21), (4, 25))
    return s


@icon
def BreathFire():
    r, s = F, Icon(F, 22, 12)
    for pts, w in [([(13, 21), (20, 20), (27, 22), (32, 19)], lambda t: 1.5 + 4.6 * t), ([(13, 21), (19, 16), (25, 13), (32, 12)], lambda t: 1.5 + 6 * t), ([(13, 20), (17, 12), (22, 7), (25, 1)], lambda t: 1.5 + 4.2 * t * (1.25 - t))]:
        q = stroke(pts, w)[0] + 0.16 * np.sin(X * 1.1 + Y * 0.7)
        s.put(q < 1, r[3])
        s.put(q < 0.82, r[4])
        s.put(q < 0.58, r[5])
    q = stroke([(12, 21), (19, 17), (26, 15), (32, 13)], lambda t: 1.4 + 3.4 * t)[0] + 0.18 * np.sin(X * 1.3 - Y)
    s.put(q < 0.95, r[6])
    s.put(q < 0.55, r[7])
    s.px(r[6], (17, 5), (28, 3), (20, 27), (29, 27))
    s.px(r[5], (18, 6), (14, 8), (24, 28))
    s.px(r[4], (30, 29), (12, 5))
    return head(s, r)


@icon
def BreathWind():
    r, s = W, Icon(W, 22, 14)
    for pts in ([(13, 21), (20, 23), (27, 22), (30, 18), (27, 16), (25, 18)], [(13, 20), (20, 17), (27, 13), (30, 8), (26, 5), (23, 8), (25, 10)], [(13, 19), (16, 13), (19, 8), (17, 4), (14, 5)]):
        q, t, k = stroke(pts, lambda t: 2.7 - 1.7 * t)
        s.put(q < 1, r[3])
        s.put((q < 0.8) & (k < 0.35), r[5])
        s.put((q < 0.8) & (k < -0.15), r[7])
    s.px(r[6], (28, 26), (20, 28), (24, 2), (30, 2))
    s.px(r[4], (27, 26), (26, 26), (19, 28), (18, 28), (23, 2))
    return head(s, r)


def crystal(s, x, y, a, L, w, lit, dim, core, edge):
    """tinh the hai mat, song sang o giua"""
    a = math.radians(a)
    u, v = math.cos(a), math.sin(a)
    P = lambda f, k: (x + u * L * f + v * w * k, y + v * L * f - u * w * k)
    s.put(grow(poly([P(0, 0), P(0.32, 1), P(1, 0), P(0.32, -1)]), True), edge)
    s.poly([P(0, 0), P(0.32, 1), P(1, 0)], lit)
    s.poly([P(0, 0), P(0.32, -1), P(1, 0)], dim)
    s.line([P(0.05, 0), P(0.95, 0)], 0.6, core)


@icon
def BreathIce():
    r, s = I, Icon(I, 22, 13)
    q = stroke([(13, 21), (22, 17), (32, 13)], lambda t: 1.5 + 9 * t)[0] + 0.13 * np.sin(X * 1.4 + Y * 1.1)
    s.put(q < 1, r[3])
    s.put((q < 0.8) & (BAYER + q < 0.75), r[4])
    for q in [(16, 14, -84, 12, 2.2), (17, 17, -56, 15, 2.8), (16, 20, -28, 17, 3.2), (17, 22, 6, 14, 2.6)]:
        crystal(s, *q, r[6], r[4], r[7], r[2])
    s.px(r[7], (28, 3), (28, 27), (21, 28))
    s.px(r[5], (27, 3), (29, 3), (28, 2), (28, 4), (27, 27), (29, 27), (28, 26), (28, 28))
    return head(s, r)


@icon
def BreathStorm():
    r, s = S, Icon(S, 22, 13)
    q = stroke([(13, 21), (22, 16), (32, 12)], lambda t: 1.5 + 8 * t)[0]
    s.put((q < 1) & (BAYER * 1.4 + q < 0.8), r[3])
    c = [r[4], r[6], r[7]]
    bolt(s, [(13, 20), (17, 13), (20, 14), (21, 7), (25, 8), (26, 1)], c, 1.9)
    bolt(s, [(13, 22), (19, 24), (21, 21), (26, 25), (32, 23)], c, 1.9)
    bolt(s, [(13, 21), (19, 17), (21, 19), (25, 12), (27, 15), (32, 9)], c, 2.7)
    s.px(r[7], (29, 4), (18, 28))
    s.px(r[5], (24, 29), (15, 9), (30, 18))
    return head(s, r)


# ---------------------------------------------------------------- tam chieu
@icon
def FireBall():
    r, s = F, Icon(F, 20, 19)
    for pts, w in [([(21, 20), (12, 14), (5, 3), (1, 1)], lambda t: 8.6 * (1 - t) ** 0.8), ([(23, 17), (18, 8), (17, 1)], lambda t: 5.5 * (1 - t)), ([(18, 23), (9, 22), (1, 17)], lambda t: 5.5 * (1 - t))]:
        q = stroke(pts, w)[0]
        s.put(q < 1, r[3])
        s.put(q < 0.74, r[4])
        s.put(q < 0.42, r[5])
    m, _, d = ball(21, 21, 8.4)
    s.put(grow(m), r[2])
    s.tone(m, 1 - d * 0.98, [r[3], r[4], r[5], r[6], r[7]], 0.10)
    s.put((stroke([(15, 24), (19, 27), (24, 27), (28, 23)], 1.1)[0] < 1) & m, r[3])
    s.put((stroke([(16, 18), (18, 15), (22, 14)], 0.8)[0] < 1) & m, r[6])
    s.px(r[6], (8, 3), (4, 11), (24, 4), (13, 27))
    s.px(r[5], (3, 7), (28, 8), (5, 26))
    s.px(r[4], (12, 2), (9, 28), (30, 12))
    return s


@icon
def FireCoil():
    r, s = F, Icon(F, 16, 17)
    q, t, k = stroke([(20, 30), (27, 26), (28, 17), (22, 8), (12, 7), (6, 14), (8, 22), (15, 25), (20, 21), (19, 15), (14, 14)], lambda t: 1.2 + 3.3 * math.sin(min(1, t * 1.5 + 0.05) * math.pi / 2))
    mane = q + 0.22 * np.sin(t * 70) * (k < 0)
    s.put(mane < 1.18, r[1])
    s.put(mane < 1, r[3])
    s.put(mane < 0.8, r[4])
    s.put((q < 0.66) & (k > -0.25), r[5])
    s.put((q < 0.4) & (k > 0), r[6])
    s.put((q < 0.8) & (k < 0.1) & (np.sin(t * 95) > 0.72), r[3])
    up = poly([(20, 10.5), (21, 16), (16, 18), (12, 17.4), (7, 17), (5.6, 14.8), (8, 12.8), (11.5, 12.8), (14, 10.4)])
    jaw = poly([(16, 18), (20.6, 16), (19, 21.6), (14, 22.4), (8.6, 20.6), (8.4, 19), (13, 19.4)])
    horn = poly([(15.5, 11), (18.6, 5.6), (23, 4.6), (20.4, 11.4)])
    s.put(grow(grow(up | jaw | horn, True)), r[0])
    s.put(up, r[5])
    s.put(up & (Y < 13.6), r[6])
    s.put(jaw, r[4])
    s.put(horn, r[7])
    s.put(horn & (X + Y > 27), r[5])
    s.px(r[0], (12, 14), (13, 14), (14, 13), (7, 14))
    s.px(r[7], (12, 13), (9, 17), (11, 18), (10, 18))
    s.px(r[6], (4, 5), (27, 5), (4, 27))
    s.px(r[4], (3, 10), (29, 10), (9, 29), (25, 30))
    return s


@icon
def WindBlade():
    r, s = W, Icon(W, 17, 16)
    for i, (ox, oy, L) in enumerate([(-9, 5, 0.66), (-2, 1, 0.88), (6, -2, 1.1)]):
        A = [(16 + ox - 2 * L, 16 + oy - 13 * L), (16 + ox + 6.5 * L, 16 + oy - 6 * L), (16 + ox + 7 * L, 16 + oy + 4 * L), (16 + ox - 5 * L, 16 + oy + 12 * L)]
        q, t, k = stroke(A, lambda t: 3.7 * L * math.sin(math.pi * t) ** 0.8 + 0.15)
        s.put(q < 1.25, r[0])
        s.put(q < 1, r[3])
        s.put((q < 0.94) & (k < 0.35), r[4] if i == 0 else r[5])
        s.put((q < 0.9) & (k < -0.2), r[6])
        if i:
            s.put((q < 0.86) & (k < -0.5), r[7])
    for y, a, b in [(4, 1, 6), (28, 14, 22), (24, 25, 31), (9, 0, 3)]:
        s.put((np.abs(Y - y - 0.5) < 0.4) & (X > a) & (X < b), r[3])
        s.px(r[5], (b - 1, y))
    return s


def funnel(s, dark, mid, lit, hot, rim):
    """loc xoay: than thu hep xuong duoi, soc xoan cheo, mieng loc toi co vien sang"""
    f = np.clip((29 - Y) / 23, 0, 1)
    cx, rx = 16 + np.sin(f * 5) * 1.8, 1.6 + 11.5 * f ** 1.25 + 0.7 * np.sin(Y * 1.6)
    k = (X - cx) / rx
    m = (np.abs(k) < 1) & (Y > 6) & (Y < 30)
    s.put(grow(grow(m, True)), dark)
    band = ((Y + k * 2.6 + k * k * 1.6) / 4.2) % 1
    s.put(m, mid)
    s.put(m & (band < 0.62), lit)
    s.put(m & (band < 0.36) & (k < 0.55), hot)
    s.put(m & (band < 0.16) & (k < 0.1), rim)
    s.put(m & (k > 0.72), mid)
    top = ell(16 + math.sin(5) * 1.8, 6.5, 13.4, 4)
    s.put(top < 1.12, dark)
    s.put(top < 1, lit)
    s.put((top < 1) & (Y > 7), hot)
    s.put(ell(16 + math.sin(5) * 1.8, 6.1, 10.6, 2.6) < 1, dark)
    s.put(np.abs(ell(16 + math.sin(5) * 1.8, 6.4, 7, 1.6) - 0.9) < 0.22, mid)


@icon
def WindVortex():
    r, s = W, Icon(W, 16, 12)
    funnel(s, r[0], r[3], r[4], r[5], r[7])
    for pts in ([(1, 20), (5, 24), (11, 25)], [(31, 16), (28, 21), (22, 23)], [(4, 30), (12, 31), (22, 30), (28, 27)]):
        s.line(pts, lambda t: 1.1 * (1 - abs(2 * t - 1)) + 0.25, r[5], True)
    s.px(r[7], (3, 14), (28, 27), (6, 28))
    s.px(r[4], (4, 15), (29, 12), (2, 9))
    return s


@icon
def IceLance():
    r, s = I, Icon(I, 19, 13)
    for pts in ([(1, 22), (12, 14)], [(10, 31), (18, 21)]):
        s.line(pts, lambda t: 0.3 + t, r[3])
    tip, a, b, tail = (30.5, 1.5), (15.5, 10.5), (21.5, 16.5), (2, 30)
    s.put(grow(poly([tip, a, tail, b]), True), r[0])
    s.poly([tip, a, tail], r[6])
    s.poly([tip, b, tail], r[3])
    s.poly([(28, 4), (17, 12), (9, 22.5), (21, 14.8)], r[4])
    s.line([(29, 3), (5, 27)], 0.75, r[7])
    for g, c in (([(15, 10.5), (8.5, 10.5), (12, 16)], r[5]), ([(21.5, 17), (21.5, 23.5), (16, 20)], r[4])):
        s.put(grow(poly(g)), r[0])
        s.poly(g, c)
    s.px(r[7], (6, 6), (26, 25), (25, 8))
    s.px(r[5], (5, 6), (7, 6), (6, 5), (6, 7), (25, 25), (27, 25), (26, 24), (26, 26))
    s.px(r[6], (28, 14), (13, 3))
    return s


@icon
def IceGarden():
    r, s = I, Icon(I, 16, 15)
    e = ell(16, 27, 15, 4.6)
    s.put(e < 1, r[3])
    s.put((e < 0.8) & (Y < 28), r[4])
    for q in [(9, 26, -152, 9, 2.2), (23, 26, -28, 9, 2.2), (10, 28, -122, 18, 3.2), (22, 28, -58, 18, 3.2), (16, 29, -90, 27, 4.4), (12.5, 30, -106, 12, 2.4), (19.5, 30, -74, 12, 2.4)]:
        crystal(s, *q, r[6], r[4], r[7], r[0])
    s.px(r[7], (5, 6), (27, 5))
    s.px(r[5], (4, 6), (6, 6), (5, 5), (5, 7), (26, 5), (28, 5), (27, 4), (27, 6), (10, 3), (22, 8), (2, 14), (30, 13))
    return s


@icon
def StormChain():
    r, s = S, Icon(S, 16, 16)
    c = [r[4], r[6], r[7]]
    bolt(s, [(5, 24), (9, 17), (11, 20), (14, 10)], c, 2.5)
    bolt(s, [(15, 10), (19, 16), (21, 13), (26, 21)], c, 2.5)
    bolt(s, [(26, 21), (28, 26), (25, 27), (27, 32)], c, 1.6)
    bolt(s, [(14, 9), (17, 5), (15, 4), (18, 0)], c, 1.5)
    for x, y, q in [(5.5, 24, 4.2), (14.5, 9.5, 4.8), (26, 21, 4.2)]:
        m, _, d = ball(x, y, q)
        s.put(grow(m, True), r[0])
        for lim, col in ((1, r[3]), (0.78, r[4]), (0.55, r[5]), (0.32, r[7])):
            s.put(d < lim, col)
    s.px(r[6], (3, 14), (23, 4), (12, 28), (29, 11))
    s.px(r[4], (6, 10), (20, 27), (26, 8), (2, 30))
    return s


@icon
def StormStep():
    r, s = S, Icon(S, 17, 22)
    e = ell(17, 27, 14.5, 4.4)
    for lim, col in ((1, r[3]), (0.76, r[2]), (0.56, r[4]), (0.3, r[6])):
        s.put(e < lim, col)
    m = poly([(20, 0), (9, 15), (15, 15), (9.5, 27.5), (25, 11), (18.5, 11), (27, 0)])
    s.put(grow(m, True), r[0])
    s.put(m, r[6])
    s.put(m & ~np.roll(m, -1, 1), r[5])
    s.poly([(21, 0), (11, 14), (16, 14), (23, 0)], r[7])
    for pts in ([(10, 27), (5, 23), (4, 25), (0, 20)], [(22, 27), (26, 22), (28, 24), (32, 19)]):
        bolt(s, pts, [r[4], r[6], r[7]], 1.4)
    s.px(r[5], (4, 8), (29, 8), (6, 15), (27, 16))
    s.px(r[7], (3, 30), (30, 30))
    s.px(r[4], (3, 4), (30, 13), (8, 4))
    return s


# ---------------------------------------------------------------- bay cap Hop Hoi
@icon
def FireTornado():
    s = Icon(F, 16, 16)
    funnel(s, F[0], F[3], F[4], F[5], F[6])
    for pts, w in [([(6, 7), (4, 3), (7, 0)], 2.4), ([(12, 9), (10, 4), (12, -1)], 3), ([(19, 9), (21, 4), (18, 0)], 3), ([(25, 7), (28, 3), (26, 0)], 2.4), ([(9, 31), (4, 27), (5, 22)], 2.6), ([(22, 31), (28, 28), (27, 22)], 2.6)]:
        q = stroke(pts, lambda t: w * (1 - t) + 0.2)[0]
        s.put(q < 1, F[4])
        s.put(q < 0.55, F[6])
    for pts in ([(0, 16), (8, 22), (20, 21), (28, 14)], [(5, 25), (13, 28), (21, 26), (25, 21)]):
        q = stroke(pts, lambda t: 1.7 * math.sin(math.pi * t) + 0.1)[0]
        s.put(q < 1.4, F[0])
        s.put(q < 1, W[4])
        s.put(q < 0.55, W[6])
    s.px(F[6], (2, 11), (30, 12), (1, 28), (30, 20))
    return s


@icon
def SteamSpring():
    s = Icon(I, 16, 12)
    q, _, k = stroke([(16, 30), (16, 18), (16, 8)], lambda t: 5.2 - 2.2 * math.sin(t * 2.6))
    s.put(q < 1.15, I[0])
    s.put(q < 1, I[3])
    s.put((q < 0.8) & (k > -0.2), I[4])
    s.put(q < 0.45, I[6])
    for x, y, q in [(6, 12, 4.6), (26, 12, 4.6), (10, 6, 5.4), (22, 6, 5.2), (16, 4.5, 5.6)]:
        m, t, _ = ball(x, y, q)
        s.put(grow(m), I[1])
        s.tone(m, t, [I[4], I[5], I[6], I[7], I[7]], 0.08)
    for x, y, q in [(4, 28, 3.4), (28, 28, 3.4), (9, 29.5, 3.6), (23, 29.5, 3.6)]:  # da nung do
        m, t, _ = ball(x, y, q)
        s.put(grow(m), F[1])
        s.put(m, F[3])
        s.put(m & (t > 0.55), F[5])
    s.px(I[7], (9, 17), (23, 18), (6, 21), (26, 20))
    s.px(I[5], (9, 18), (23, 19), (6, 22), (26, 21), (3, 18))
    return s


@icon
def PlasmaCannon():
    s = Icon(S, 12, 16)
    q, t, _ = stroke([(9, 22), (20, 13), (33, 2)], lambda t: 5.6 + 2.2 * t)
    q = q + 0.1 * np.sin(t * 60)
    for lim, col in ((1.12, S[2]), (1, F[3]), (0.8, F[5]), (0.55, S[5]), (0.34, S[7])):
        s.put(q < lim, col)
    d = ball(9.5, 21.5, 8.6)[2] + 0.05 * np.sin(np.arctan2(Y - 21.5, X - 9.5) * 7)
    for lim, col in ((1.12, S[0]), (1, S[3]), (0.84, S[4]), (0.62, F[5]), (0.42, S[7])):
        s.put(d < lim, col)
    bolt(s, [(2, 12), (5, 9), (8, 11), (13, 5)], [S[4], S[6], S[7]], 1.4)
    bolt(s, [(14, 30), (19, 28), (20, 24), (27, 24)], [S[4], S[6], S[7]], 1.4)
    s.px(F[5], (28, 14), (22, 3), (30, 18))
    s.px(S[5], (25, 20), (17, 4), (4, 4))
    return s


@icon
def CrystalRain():
    s = Icon(S, 18, 6, 22)
    for x, y, q in [(5, 3, 5), (13, 2, 5.6), (22, 2, 5.4), (29, 4, 4.6)]:
        m = ball(x, y, q)[0]
        s.put(grow(m), S[0])
        s.put(m, S[4])
        s.put(m & (Y > y + 0.6), S[3])
        s.put(m & (Y > y + 3), S[2])
    bolt(s, [(25, 6), (20, 14), (24, 15), (18, 25)], [S[4], S[6], S[7]], 2.2)
    for q in [(9, 12, 110, 15, 2.5), (18, 12, 110, 18, 3.2), (29, 15, 110, 14, 2.5)]:
        crystal(s, *q, I[4], I[6], I[7], I[0])
    s.px(I[5], (9, 29), (20, 30), (30, 30), (2, 14))
    s.px(S[6], (14, 28), (8, 30), (22, 28))
    return s


@icon
def AuroraSnow():
    s = Icon(I, 16, 20, 18)
    for pts, c in [([(0, 14), (7, 8), (14, 12), (22, 6), (32, 10)], (W[3], W[4], W[5], W[7])), ([(0, 7), (9, 2), (18, 7), (26, 2), (32, 4)], (S[3], S[4], S[5], S[5]))]:
        C = curve(pts)
        d = Y - np.interp(X[0], C[:, 0], C[:, 1])[None]
        fray = np.sin(X * 2.1) * 1.6
        s.put((d > -8 - fray) & (d <= 0) & (BAYER * 0.9 - d / 11 < 0.72), c[0])
        s.put((d > -5 - fray) & (d <= 0), c[1])
        s.put((d > -2.4) & (d <= 0), c[2])
        s.put((d > -1) & (d <= 0), c[3])
    snow(s, 16, 21, 9, I[7], I[6], I[2])
    s.px(I[7], (3, 20), (28, 18), (5, 29), (27, 29))
    s.px(I[5], (2, 26), (30, 25))
    return s


def snow(s, cx, cy, L, lit, dim, edge=None):
    """bong tuyet sau canh co nhanh"""
    arms = []
    for i in range(6):
        a = math.radians(i * 60 + 30)
        u, v = math.cos(a), math.sin(a)
        P = lambda f, k=0.0: (cx + u * L * f - v * k * L, cy + v * L * f + u * k * L)
        arms += [([P(0), P(1)], v), ([P(0.5), P(0.84, 0.3)], v), ([P(0.5), P(0.84, -0.3)], v)]
    if edge:
        for pts, _ in arms:
            s.line(pts, 1.7, edge)
    for pts, v in arms:
        s.line(pts, 0.8, lit if v < 0.1 else dim)


@icon
def ThunderSpout():
    s = Icon(S, 16, 10)
    funnel(s, S[0], S[3], W[3], W[4], W[6])
    c = [S[4], S[6], S[7]]
    bolt(s, [(22, 2), (17, 10), (21, 12), (13, 21), (17, 22), (12, 31)], c, 2.5)
    bolt(s, [(4, 9), (7, 14), (4, 16), (7, 22)], c, 1.4)
    bolt(s, [(28, 13), (25, 18), (28, 20), (24, 26)], c, 1.4)
    s.px(S[5], (2, 4), (30, 5), (3, 27), (29, 29))
    return s


@icon
def Resonance():
    s = Icon(G, 16, 16)
    for sg, c in [(1, (W[2], W[3], W[4], W[6])), (-1, (G[3], G[4], G[5], G[6]))]:
        pts = [(16 + sg * x, 16 + sg * y) for x, y in [(3, -1), (7, -6), (3, -11), (-5, -10.5), (-11, -4), (-11, 4), (-7, 9)]]
        q, t, k = stroke(pts, lambda t: 5.2 * (1 - t) ** 0.7 + 0.3)
        s.put(q < 1.2, G[0])
        s.put(q < 1, c[0])
        s.put(q < 0.84, c[1])
        s.put((q < 0.7) & (k > -0.3), c[2])
        s.put((q < 0.4) & (k > -0.1), c[3])
        x, y = 16 + sg * 3.6, 16 - sg * 4.2
        s.put(ell(x, y, 1.7, 1.7) < 1, G[0])
        s.put(ell(x - 0.3, y - 0.3, 1, 1) < 1, G[7])
    for a in range(22, 360, 45):
        u, v = math.cos(math.radians(a)), math.sin(math.radians(a))
        s.line([(16 + u * 13.6, 16 + v * 13.6), (16 + u * 17, 16 + v * 17)], 0.8, G[5])
    return s


# ---------------------------------------------------------------- vat roi: nen trong, vien toi
@icon
def Fire():
    r, s = F, Icon()
    a = stroke([(16, 22), (13, 15), (18, 8), (16, 1)], lambda t: 8.4 * (1 - t) ** 0.85 + 0.2)[0]
    b = stroke([(21, 22), (25, 16), (24, 9)], lambda t: 5 * (1 - t) + 0.2)[0]
    c = stroke([(11, 22), (7, 17), (8, 11)], lambda t: 4.6 * (1 - t) + 0.2)[0]
    q = np.minimum(np.minimum(a, b), c)
    s.put(q < 1, r[3])
    s.put(q < 0.78, r[4])
    s.put(a < 0.66, r[5])
    d = stroke([(16, 24), (17, 20), (15, 14)], lambda t: 4.2 * (1 - t) + 0.2)[0]
    s.put(d < 1, r[6])
    s.put(d < 0.55, r[7])
    return s.done()


@icon
def Ice():
    s = Icon()
    snow(s, 16, 16, 13, I[4], I[4])
    for i in range(6):
        a = math.radians(i * 60 + 30)
        s.line([(16, 16), (16 + math.cos(a) * 12, 16 + math.sin(a) * 12)], 1.7, I[5] if math.sin(a) < 0.2 else I[4])
        s.line([(16, 16), (16 + math.cos(a) * 11, 16 + math.sin(a) * 11)], 0.7, I[7])
    s.put(ell(16, 16, 3.2, 3.2) < 1, I[6])
    s.put(ell(16, 16, 1.6, 1.6) < 1, I[7])
    return s.done()


@icon
def Storm():
    s = Icon()
    m = poly([(18, 2), (6, 18), (14, 18), (10, 29), (26, 13), (17.5, 13), (23, 2)])
    s.put(m, S[6])
    s.put(m & (~np.roll(m, -1, 0) | ~np.roll(m, -1, 1)), "e0a020")
    s.poly([(18, 2), (8, 17), (12, 17), (20, 2)], S[7])
    return s.done()


@icon
def Wind():
    r, s = W, Icon()
    for pts in ([(3, 12), (14, 12), (21, 11), (22, 6), (17, 4), (15, 7)], [(4, 18), (18, 18), (27, 17), (28, 11), (24, 10)], [(7, 24), (15, 24), (21, 25), (20, 29), (16, 29)]):
        q, t, k = stroke(pts, lambda t: 1.1 + 1.2 * math.sin(math.pi * min(1, t + 0.1)))
        s.put(q < 1, r[3])
        s.put((q < 0.95) & (k < 0.3), r[4])
        s.put((q < 0.9) & (k < -0.1), r[6])
    return s.done()


@icon
def Gold():  # Vay Vang: mot chiec vay rong
    r, s = G, Icon()
    m = poly([(16, 2.5), (24, 5), (28, 12), (26.5, 20), (21, 26), (16, 29.5), (11, 26), (5.5, 20), (4, 12), (8, 5)])
    s.put(m, r[4])
    s.put(m & (X < 16) & (X + Y < 34), r[5])
    s.put(m & (X > 16) & (Y > 14), r[3])
    i = poly([(16, 7), (21.5, 9), (24, 14), (22, 20), (16, 26), (10, 20), (8, 14), (10.5, 9)])
    s.put(i, r[5])
    s.put(i & (X > 16), r[4])
    s.put(i & (X + Y < 25), r[6])
    s.line([(16, 7), (16, 26)], 0.8, r[3])
    for y in (13, 18):
        for sg in (-1, 1):
            s.put((stroke([(16, y + 3), (16 + sg * 5, y)], 0.7, False)[0] < 1) & i, r[3])
    s.px(r[7], (9, 7), (10, 6), (8, 9), (12, 10), (11, 11))
    return s.done()


@icon
def Heart():
    c = ["5e0f22", "a01c34", "dc3448", "ff6a6e", "ffc4b8"]
    s = Icon()
    u, v = (X - 16) / 11, (17 - Y) / 11
    m = (u * u + v * v - 1) ** 3 - u * u * v ** 3 * 1.4 < 0
    s.put(m, c[2])
    s.put(m & (X * 0.7 + Y > 31), c[1])
    s.put(m & (X * 0.7 + Y > 37), c[0])
    s.put(ell(10.5, 11.5, 3.6, 3) < 1, c[3])
    s.px(c[4], (8, 11), (9, 10), (10, 10), (8, 12))
    return s.done()


@icon
def Egg():
    c, g = ["4a2f1c", "8a6238", "c89a5c", "ecd09a", "fff2cf"], ["1c5c50", "34a084", "8ce8c0"]
    s = Icon()
    e = np.where(Y < 17.5, ell(16, 17.5, 10.4, 15), ell(16, 17.5, 10.4, 12))
    m = e < 1
    s.tone(m, np.clip(0.62 - (X - 16) * 0.028 - (Y - 16) * 0.026 - np.maximum(e - 0.72, 0) * 0.9, 0, 0.99), c, 0.12)
    for y in (13, 22):
        band = m & (np.abs(Y - y - np.abs((X + 1) % 6 - 3) * 0.9) < 1.1)
        s.put(band, g[1])
        s.put(band & (X < 13), g[2])
        s.put(band & (X > 21), g[0])
    s.px(c[4], (11, 8), (12, 7), (10, 10), (11, 9))
    return s.done()


@icon
def Dragon():
    r, s = W, Icon()
    for pts, w in [([(22, 10), (27, 6), (30, 7)], 2.2), ([(23, 14), (29, 12), (30, 14)], 2.2), ([(24, 19), (29, 19), (30, 22)], 2.2), ([(23, 23), (27, 25), (28, 28)], 2.4)]:
        q = stroke(pts, lambda t: w * (1 - t) + 0.3)[0]
        s.put(q < 1, F[4])
        s.put(q < 0.5, F[6])
    m = poly([(24, 8), (25, 17), (24, 25), (20, 29), (14, 29), (16, 25), (11, 25), (6, 24), (4, 22), (6, 20.4), (10, 20.6), (11, 19), (4, 18), (1.5, 15), (3, 12), (7, 11.6), (11, 9), (17, 6.5)])
    s.put(m, r[3])
    s.put(m & (Y < 16), r[4])
    s.put(m & (Y < 11.6) & (X > 8), r[5])
    s.put(m & (Y > 20) & (X < 15), r[2])
    s.put(poly([(16, 24), (20, 22), (21, 27), (18, 29), (14, 29)]), r[5])
    for h in ([(14, 8), (16, 2), (22, 1), (19, 4), (19, 8)], [(20, 8), (23, 4), (28, 2.5), (25, 6), (24, 10)]):
        s.put(grow(poly(h)), INK)
        s.poly(h, G[5])
        s.poly(h[:3], G[6])
    s.put(ell(12.6, 13.6, 2.4, 1.6) < 1, INK)
    s.px(G[6], (12, 13), (13, 13))
    s.px(INK, (4, 14))
    s.px(r[7], (6, 18), (9, 19), (7, 20))
    s.px(r[6], (3, 13), (8, 12), (18, 14), (20, 17), (21, 12))
    return s.done()


@icon
def Map():
    c = ["6a4a26", "a87e46", "d8b878", "f0dca8", "3c8a68", "c03c34", "3c78a8"]
    s = Icon()
    for i, (x, y) in enumerate([(3, 6), (11.6, 8.6), (20.2, 6)]):
        d = -2.6 if i == 1 else 2.6
        p = poly([(x, y), (x + 8.6, y + d), (x + 8.6, y + d + 18), (x, y + 18)])
        s.put(p, c[2 if i == 1 else 3])
        s.put(p & ~np.roll(p, -1, 0), c[1])
    s.put(ell(8, 12, 3.4, 2.8) < 1, c[4])
    s.put(ell(24, 20, 4, 3) < 1, c[6])
    s.put((stroke([(6, 21), (11, 18), (16, 21), (20, 14), (24, 12)], 1.0)[0] < 1) & ((X + Y).astype(int) % 5 < 3), c[0])
    s.line([(22, 9), (26, 13)], 1.0, c[5])
    s.line([(26, 9), (22, 13)], 1.0, c[5])
    return s.done()


@icon
def Book():
    c, p = ["3a1420", "6a2030", "9c3440", "c85450"], ["b89868", "f0e2bc"]
    s = Icon()
    s.poly([(6, 4), (24, 3), (27, 5), (27, 27), (24, 29), (6, 29)], c[2])
    s.poly([(6, 4), (10, 4), (10, 29), (6, 29)], c[1])
    s.poly([(10, 4), (24, 3), (24, 5), (10, 6)], c[3])
    s.poly([(8, 25.6), (26, 25), (26, 28), (8, 29)], p[1])
    s.poly([(8, 27), (26, 26.6), (26, 27.6), (8, 28)], p[0])
    s.put(np.abs(ell(17.5, 14.5, 5.6, 5.6) - 0.9) < 0.14, G[5])
    for a in range(0, 360, 60):
        u, v = math.cos(math.radians(a)), math.sin(math.radians(a))
        s.line([(17.5, 14.5), (17.5 + u * 3.4, 14.5 + v * 3.4)], 0.8, G[6])
    s.px(G[4], (12, 8), (24, 7), (12, 22), (24, 22))
    return s.done()


@icon
def Nest():
    r, w = ["5a1c18", "9c3424", "d0583a", "f08c5c"], ["4a2e1a", "7e5430", "b48450", "dcb47c"]
    s = Icon()
    s.poly([(8, 16), (24, 16), (24, 28), (8, 28)], w[2])
    s.poly([(8, 16), (24, 16), (24, 18.4), (8, 18.4)], w[0])
    s.poly([(8, 16), (10, 16), (10, 28), (8, 28)], w[3])
    s.poly([(22, 16), (24, 16), (24, 28), (22, 28)], w[1])
    s.poly([(13, 20), (19, 20), (19, 28), (13, 28)], w[0])
    s.poly([(14, 21), (18, 21), (18, 28), (14, 28)], G[5])
    s.poly([(16, 21), (18, 21), (18, 28), (16, 28)], G[4])
    m = poly([(1, 13.5), (3, 15.5), (7, 17), (25, 17), (29, 15.5), (31, 13.5), (27, 13), (22, 8), (19, 5), (16, 4), (13, 5), (10, 8), (5, 13)])
    s.put(m, r[1])
    s.put(m & (Y < 12.5), r[2])
    s.put(m & (X.astype(int) % 4 == 1) & (Y > 7), r[0])
    s.put(m & (Y < 6.5), r[3])
    s.put(m & (Y > 15), r[0])
    s.px(G[5], (1, 12), (30, 12), (1, 11), (30, 11), (15, 2), (16, 2), (15, 3), (16, 3))
    s.poly([(6, 28), (26, 28), (28, 30), (4, 30)], "6c7478")
    s.put((Y > 28) & (Y < 29) & (X > 6) & (X < 26), "a8b0b0")
    return s.done()


@icon
def Gear():
    c = ["3c464c", "66747a", "98a8ac", "d4e0e0"]
    s = Icon()
    a, d = np.arctan2(Y - 16, X - 16), np.hypot(X - 16, Y - 16)
    m = d < 9.4 + 3.2 * (np.cos(a * 8) > 0.05)
    s.put(m, c[1])
    s.put(m & (X + Y < 33), c[2])
    s.put(m & (X + Y < 20), c[3])
    s.put((d < 7.8) & (d > 6.6), c[0])
    s.put((d < 4.6) & (X + Y > 32), c[3])
    s.put((d < 4.6) & (X + Y <= 32), c[0])
    s.put(d < 3.2, "")
    return s.done()


@icon
def Flask():
    c = ["5b3bb0", "9c74f0", "d8c4ff"]
    s = Icon()
    s.put((ell(16, 20.5, 9.6, 8.8) < 1) | ((X > 12.5) & (X < 19.5) & (Y > 5) & (Y < 14)), "7c98a4")
    i = ell(16, 20.5, 8, 7.2) < 1
    s.put(i, "24343c")
    s.put(i & (Y > 18 + np.sin(X) * 0.6), c[0])
    s.put(i & (Y > 20) & (X < 19), c[1])
    s.put((X > 11) & (X < 21) & (Y > 3) & (Y < 6), G[4])
    s.px(c[2], (12, 22), (15, 25), (19, 21), (17, 17), (15, 14))
    s.px("c8e0e8", (9, 17), (9, 18), (10, 15), (13, 8), (13, 9), (13, 10))
    return s.done()


@icon
def Lock():
    s = Icon()
    d = ell(16, 12, 7.4, 8.4)
    m = (d < 1) & (d > 0.58) & (Y < 16)
    s.put(m, "98a8ac")
    s.put(m & (X < 11.5), "d4e0e0")
    s.put(m & (X > 21), "66747a")
    b = poly([(6, 14), (26, 14), (26, 27), (24, 29), (8, 29), (6, 27)])
    s.put(b, G[4])
    s.put(b & (Y < 16), G[6])
    s.put(b & ((Y > 26) | (X > 24)), G[3])
    s.put(ell(16, 20, 2.4, 2.4) < 1, INK)
    s.put((np.abs(X - 16) < 1.2) & (Y > 20) & (Y < 25.4), INK)
    return s.done()


@icon
def Check():
    s = Icon()
    q, _, k = stroke([(5, 17), (12, 24), (27, 7)], 2.9, False)
    s.put(q < 1, "2c9c5c")
    s.put((q < 1) & (k < 0.2), "5cdc84")
    s.put((q < 0.9) & (k < -0.4), "c8ffd0")
    return s.done()


def seal(ring):  # An Rong: dia dong, bac, vang vien rang, long ngoc khac chu trien
    c, s = ["2c5c50", "4c9880", "9ce0bc"], Icon()
    d, a = np.hypot(X - 16, Y - 17), np.arctan2(Y - 17, X - 16)
    m = d < 11.6 + 0.9 * np.cos(a * 12)
    s.put(m, ring[2])
    s.put(m & (X + Y < 28), ring[3])
    s.put(m & (X + Y > 40), ring[1])
    s.put(d < 8.8, ring[0])
    s.put(d < 7.8, c[0])
    s.put((d < 7.8) & (X + Y < 34), c[1])
    s.line([(19, 12.5), (13.5, 12.5), (13.5, 17), (18.5, 17), (18.5, 21.5), (13, 21.5)], 1.0, c[2])
    s.px("ffffff", (8, 11), (9, 10), (10, 9))
    s.line([(16, 5), (13, 2), (19, 2), (16, 5)], 1.0, "c03c34")
    return s.done()


for tier, ring in enumerate((["3c1c10", "7a3c1c", "b0602c", "e09858"], ["2c343c", "68747c", "a4b0b8", "e4ecf0"], G[2:6]), 1):
    ICONS[f"Seal{tier}"] = lambda ring=ring: seal(ring)


def egg(r):  # trung theo he: vo phu vay, anh hoi tu ben trong qua ba duong nut
    s = Icon()
    e = np.where(Y < 17.5, ell(16, 17.5, 11, 15.4), ell(16, 17.5, 11, 12.2))
    m = e < 1
    scale = np.hypot((X + 2.5 * (((Y - 1) // 4) % 2)) % 5 - 2.5, (Y - 1) % 4 - 0.4)
    light = 0.66 - (X - 16) * 0.03 - (Y - 16) * 0.024 - np.maximum(e - 0.7, 0) * 1.1 - (scale > 2.5) * 0.2
    s.tone(m, np.clip(light, 0, 0.99), [r[1], r[2], r[3], r[4], r[5]], 0.08)
    for pts in ([(6, 15), (11, 17.5), (13, 14.5), (17, 18.5), (21, 15.5), (26, 18)], [(17, 18.5), (16, 23), (18, 27)], [(13, 14.5), (14, 10), (12, 6)]):
        q = stroke(pts, 1.25, False)[0]
        s.put((q < 1) & m, r[6])
        s.put((q < 0.5) & m, r[7])
    s.px(r[7], (11, 8), (10, 9))
    return s.done()


for element in ("Fire", "Wind", "Ice", "Storm"):
    ICONS["Egg" + element] = lambda element=element: egg(R[element])


@icon
def Bamboo():
    g, s = ["1c4c30", "2f7c44", "62b454", "b8ec88"], Icon()
    for x, w, top in ((8, 2.6, 2), (23.5, 2.6, 5), (15.5, 3.4, 0)):
        m = (np.abs(X - x) < w) & (Y > top) & (Y < 30)
        s.put(grow(m), INK)
        s.put(m, g[1])
        s.put(m & (X < x), g[2])
        s.put(m & (X < x - w * 0.5), g[3])
        for y in range(int(top) + 5, 30, 7):
            s.put(m & (Y > y) & (Y < y + 1), g[0])
            s.put(m & (Y > y - 1) & (Y < y), g[3])
    for pts in ([(19, 11), (24, 9), (30, 11)], [(11, 17), (5, 15), (1, 18)]):
        q, t, k = stroke(pts, lambda t: 2.2 * math.sin(math.pi * min(1, t + 0.08)) + 0.2)
        s.put(q < 1.4, INK)
        s.put(q < 1, g[2])
        s.put((q < 1) & (k > 0.2), g[1])
    return s.done()


@icon
def Whistle():  # Coi Rong Co: tu va
    r, s = ["5a3a1c", "94602c", "cc9448", "f4d08c"], Icon()
    s.line([(24, 14), (27, 21), (25, 28)], 1.1, "c03c34", True)
    q, t, k = stroke([(28, 5), (25, 14), (18, 21), (8, 23)], lambda t: 1.8 + 4.2 * t)
    s.put(q < 1, r[1])
    s.put((q < 0.95) & (k > -0.35), r[2])
    s.put((q < 0.85) & (k > 0.2) & (k < 0.7), r[3])
    s.put(ell(6, 23, 2.6, 5.4) < 1, r[0])
    s.put(ell(5.8, 23, 1.4, 3.6) < 1, INK)
    for a in (0.3, 0.62):
        s.put((q < 1.04) & (np.abs(t - a) < 0.035), G[5])
    return s.done()


@icon
def Ride():  # rong uon minh, co yen do
    r, s = W, Icon()
    q, t, k = stroke([(3, 28), (8, 20), (17, 19), (23, 22), (27, 16), (24, 9)], lambda t: 2.4 + 2.4 * math.sin(t * 3))
    s.put(q < 1, r[3])
    s.put((q < 0.9) & (k < 0.1), r[4])
    s.put((q < 0.8) & (k < -0.4), r[6])
    h = poly([(28, 11), (25, 5), (20, 5), (13, 8), (13, 10.4), (18, 11), (16, 13), (22, 14.4)])
    s.put(grow(h), INK)
    s.put(h, r[4])
    s.put(h & (Y < 8), r[6])
    s.poly([(23, 6), (27, 1), (29, 2), (26, 7)], G[5])
    s.px(INK, (20, 8))
    s.px(G[6], (21, 8))
    b = poly([(9, 17), (16, 15.6), (17, 19), (10, 20.5)])
    s.put(grow(b), INK)
    s.put(b, "c03c34")
    s.put(b & (Y < 17.4), "f07058")
    return s.done()


@icon
def Down():
    s = Icon()
    m = poly([(12, 4), (20, 4), (20, 15), (27, 15), (16, 28), (5, 15), (12, 15)])
    s.put(m, W[4])
    s.put(m & (X < 15), W[6])
    s.put(m & (X - Y * 0.2 > 15), W[3])
    return s.done()


@icon
def Sword():
    s = Icon()
    s.poly([(28, 2), (29.5, 4), (14, 21), (10.5, 18)], "98a8ac")
    s.poly([(28, 2), (29, 3), (12.5, 19.8), (10.5, 18)], "ecf6f6")
    q = stroke([(7, 14), (17, 25)], 1.8, False)[0]
    s.put(q < 1, G[4])
    s.put(q < 0.5, G[6])
    s.line([(11, 21), (5, 27)], 1.7, "8c3a2c")
    s.put(ell(4.5, 27, 2.4, 2.4) < 1, G[5])
    return s.done()


@icon
def Star():
    s = Icon()
    m = poly([(16 + (13 if i % 2 == 0 else 5) * math.sin(i * math.pi / 4), 16 - (13 if i % 2 == 0 else 5) * math.cos(i * math.pi / 4)) for i in range(8)])
    s.put(m, S[4])
    s.put(m & (X + Y < 32), S[5])
    s.put(m & (X > Y) & (X + Y > 32), S[3])
    s.put(ell(16, 16, 3.6, 3.6) < 1, S[7])
    s.px(S[5], (5, 6), (26, 26), (27, 5))
    return s.done()


def drop(s, c, cy, r, top):
    m = stroke([(16, cy), (16, cy - r * 0.7), (16, top)], lambda t: r * (1 - t) ** 0.9 + 0.2)[0] < 1
    s.put(m, c[1])
    s.put(m & ((X > 16 + r * 0.35) | (Y > cy + r * 0.45)), c[0])
    s.put(ell(16 - r * 0.2, cy + 0.5, r * 0.55, r * 0.55) < 1, c[2])
    s.put(ell(16 - r * 0.35, cy - 1, r * 0.24, r * 0.36) < 1, c[3])


@icon
def Mana():
    s = Icon()
    drop(s, ["1c3c94", "2c6cd8", "58a8f8", "d8f6ff"], 19, 8.6, 3)
    return s.done()


@icon
def NhuaThieng():  # khoi ho phach co chiec la nam trong
    c, s = ["6a2c08", "a85410", "e08c20", "ffc850", "fff4c0"], Icon()
    s.poly([(12, 3), (20, 3), (27, 11), (27, 21), (20, 29), (12, 29), (5, 21), (5, 11)], c[2])
    s.poly([(12, 3), (20, 3), (22, 10), (10, 10)], c[4])
    s.poly([(12, 3), (10, 10), (10, 22), (5, 21), (5, 11)], c[3])
    s.poly([(27, 11), (22, 10), (22, 22), (27, 21)], c[1])
    s.poly([(10, 22), (22, 22), (20, 29), (12, 29)], c[1])
    s.poly([(22, 22), (27, 21), (20, 29)], c[0])
    q, _, k = stroke([(12, 20), (15, 16), (20, 12)], lambda t: 2.7 * math.sin(math.pi * min(1, t + 0.06)) + 0.2)
    s.put(q < 1, c[0])
    s.put((q < 0.7) & (k < 0.1), "4c8c30")
    s.px(c[4], (11, 12), (11, 13), (12, 12), (7, 12), (7, 13))
    return s.done()


@icon
def SuongQuen():
    s = Icon()
    b = ell(16, 20, 9, 9) < 1
    s.put(b, "2c3c5c")
    s.put(b & (Y > 17), "8c74d8")
    s.put(b & (Y > 17) & (X < 17), "b8a4f8")
    s.put(b & (ell(16, 20, 7.6, 7.6) >= 1), "88a4b0")
    s.put((np.abs(X - 16) < 3.4) & (Y > 6) & (Y < 12), "88a4b0")
    s.put((np.abs(X - 16) < 4.4) & (Y > 3) & (Y < 7), "a87848")
    s.px("dcf0f4", (10, 16), (9, 18), (9, 19), (14, 8), (14, 9))
    s.px("ffffff", (14, 21), (19, 19), (17, 24))
    return s.done()


@icon
def LaTre():
    g, s = ["1c5c34", "38944c", "74cc60", "ccf4a0"], Icon()
    for pts, w in [([(5, 27), (15, 20), (29, 16)], 3.4), ([(5, 27), (11, 16), (22, 4)], 3.9)]:
        q, t, k = stroke(pts, lambda t: w * math.sin(math.pi * min(1, t * 0.96 + 0.04)) ** 0.8 + 0.2)
        s.put(q < 1.25, INK)
        s.put(q < 1, g[1])
        s.put((q < 0.95) & (k < 0), g[2])
        s.put((q < 1) & (np.abs(k) < 0.14), g[3])
    s.line([(2, 30), (6, 26)], 1.1, g[0])
    return s.done()


@icon
def Shard():
    c, s = ["2c5c50", "4c9880", "9ce0bc", "f0fff4"], Icon()
    s.poly([(18, 2), (9, 12), (13, 29), (17, 16)], c[2])
    s.poly([(18, 2), (17, 16), (13, 29), (24, 21), (25, 10)], c[1])
    s.poly([(17, 16), (13, 29), (24, 21)], c[0])
    s.line([(18, 3), (17, 16), (13, 28)], 0.6, c[3])
    s.px(G[5], (11, 14), (12, 17), (22, 12))
    return s.done()


# ---------------------------------------------------------------- mat 20 loai rong: 5 dang theo do hiem, to bang mau that cua loai
ROLES = "ink bg0 bg1 dark mid light belly maneD maneM maneL tip hornD hornL iris white".split()


def face(rank):
    s = Icon(["bg0", "bg0", "bg1"], 13, 16, 19)
    spikes = [([(20, 8), (25, 3), (31, 3)], 3), ([(22, 12), (28, 9), (34, 11)], 3.2), ([(23, 17), (29, 16), (34, 20)], 3.4), ([(23, 22), (28, 24), (31, 29)], 3.4), ([(21, 26), (24, 30), (24, 35)], 3)]
    if rank >= 3:
        spikes += [([(19, 7), (21, 1), (26, -2)], 2.6), ([(22, 14), (29, 12.5), (35, 15)], 2.4)]
    big = 0.86 + rank * 0.07
    for pts, w in spikes:
        q, t, _ = stroke(pts, lambda t: w * big * (1 - t) ** 0.8 + 0.3)
        s.put(q < 1.3, "ink")
        s.put(q < 1, "maneD")
        s.put(q < 0.78, "maneM")
        s.put((q < 0.5) & (t > 0.15), "maneL")
        s.put((q < 0.8) & (t > 0.66), "tip")
    up = poly([(24, 9), (25, 17), (24, 26), (22, 33), (13, 33), (15, 27), (17, 22), (13, 21), (11, 19.6), (5, 19), (1.6, 17), (1.6, 14), (4, 12), (8, 12), (11, 9), (17, 6.6)])
    jaw = poly([(13, 21), (17, 21), (18, 26), (14, 27.6), (8, 26.6), (4, 24.6), (4, 22.6), (9, 22.8)])
    s.put(grow(up | jaw, True), "ink")
    s.put(up, "mid")
    s.put(up & (Y > 17.4) & (X < 21), "dark")
    s.put(up & (Y < 12.4) & (X > 7) & (Y - X * 0.1 < 11.4), "light")
    s.poly([(3, 13), (8, 12.2), (11, 11.6), (10, 13.4), (4, 14.4)], "light")
    s.put(jaw, "dark")
    s.poly([(4, 24), (9, 24.6), (15, 25), (14, 27.6), (8, 26.6)], "mid")
    s.poly([(17, 25), (21, 22), (22, 33), (15, 33)], "belly")
    for y in (27, 30):
        s.line([(16, y + 1.5), (22, y)], 0.55, "light")
    s.line([(8.5, 13), (12, 12.4), (16, 13.6)], 1.0, "ink")           # may cau co
    s.poly([(10, 14), (15, 13.6), (15, 16), (12, 16.4)], "ink")
    s.px("iris", (11, 14), (12, 14), (13, 14), (12, 15), (13, 15))
    s.px("white", (11, 14), (6, 19), (9, 20), (12, 20), (7, 22), (10, 22))
    s.px("ink", (3, 15), (4, 15), (19, 15), (20, 19), (18, 18))
    s.px("light", (18, 14), (19, 18), (17, 17), (21, 14), (20, 22))
    horn = [[(13, 9.4), (15, 3), (20, 0.6), (18, 4.6), (18, 8.4)], [(18, 8), (21, 3), (27, 1), (24, 5.4), (23, 9)]]
    if rank >= 4:
        horn = [[(12, 9.6), (12.6, 3), (17, -1), (22, -1), (18, 3), (18, 8.4)], [(18, 8), (20, 3), (25, -1), (31, -1), (25, 4.6), (23, 9)], [(5, 12.4), (5.4, 8.4), (8, 7), (8.4, 12)]]
    elif rank == 1:
        horn = [[(14, 9), (15.6, 4.6), (19, 3), (18, 6), (18, 8.6)]]
    for h in horn:
        s.put(grow(poly(h), True), "ink")
        s.poly(h, "hornL")
        s.put(poly(h) & (X * 0.7 + Y > h[2][0] * 0.7 + h[2][1] + 2.6), "hornD")
    if rank == 5:                                                       # ngoc giua tran
        s.put(ell(15.5, 10.4, 1.9, 1.9) < 1, "ink")
        s.px("white", (15, 9), (15, 10))
        s.px("tip", (14, 10), (16, 10), (15, 11))
    for x0, x1, y1 in ((3, 0, 21), (5, 1, 26)) if rank > 1 else ():     # rau
        s.line([(x0, 17.6), (x0 - 2, 19), (x1, y1)], 0.55, "tip", True)
    return s.c


def species():
    """ten loai -> 15 mau theo ROLES, doc tu Species/Palettes.luau"""
    import re
    text = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../src/client/Species/Palettes.luau"), encoding="utf8").read()
    source, own = text[text.index("Palettes.SOURCE"):text.index("Palettes.ADULT")], text[text.index("Palettes.SPECIES"):]
    out = {}
    for el in ("Fire", "Ice", "Storm", "Wind"):
        for rank, rarity in enumerate(("Common", "Rare", "Epic", "Legendary", "Mythic"), 1):
            block = source if rank == 1 else own
            block = block[re.search(r"\n\t%s = \{" % (el if rank == 1 else el + rarity), block).end():]
            get = lambda k: re.search(r"\b%s = (\{[^}]*\}|\"[^\"]*\")" % k, block).group(1).replace("{", "").replace("}", "")
            tri = lambda k: get(k).strip('" ').lower().split()
            mane = [m.strip('" ').lower().split() for m in get("mane").split(",")]
            body, horn, bg = tri("body"), tri("horn"), R[el][1:]
            out[el + rarity] = (rank, [INK, bg[0], bg[1], body[2], body[1], body[0], tri("belly")[1], mane[0][2], mane[1][1], mane[2][1], mane[3][1], horn[2], horn[0], tri("iris")[2], "ffffff"])
    return out


def drum():
    """mot phan tu mat trong Dong Son 64x64, 16 bac do dam; ben Luau soi guong thanh 128x128"""
    k = 4
    y, x = (np.mgrid[0:64 * k, 0:64 * k] + 0.5) / k
    r, a = np.hypot(x, y), np.arctan2(y, x) / (2 * np.pi)
    saw = lambda n, shift=0.0: np.abs(((a * n + shift) % 1) * 2 - 1)     # 0 o giua, 1 o mep
    m = (r < 5) | (r < 6 + 12 * (1 - saw(16, 0.5)) ** 1.2)
    m |= (r > 9) & (r < 18) & (saw(16) < 0.30) & (((r + saw(16) * 3) % 2.2) < 0.7)
    for edge in (20, 27.6, 34.6, 36.4, 47.6, 49.4, 56.4, 63):
        m |= np.abs(r - edge) < 0.42
    u = saw(24) * np.pi * 24 / 24
    c = np.hypot(r - 23.8, u)
    m |= (np.abs(c - 2.3) < 0.42) | (c < 0.8)
    m |= (r > 29) & (r < 33.2) & (saw(96) < 0.42)
    z = 38 + 8 * saw(16)
    m |= (np.abs(r - z) < 0.6) | (np.abs(r - z - 2.2) < 0.4) & (r < 46.6) | (r < 42 - 0.0) & (r > 38) & (saw(16, 0.5) < (42 - r) * 0.05)
    m |= (r > 50.6) & (r < 50.6 + 4.6 * (1 - saw(48)))
    m |= (r > 57.6) & (r < 61.8) & (saw(120) < 0.42)
    return np.rint(m.reshape(64, k, 64, k).mean((1, 3)) * 15).astype(int)


def main():
    out, sheet = [], []
    for name, draw in ICONS.items():
        c = draw().c
        cols = sorted(x for x in set(c.ravel()) if x)
        assert len(cols) <= 15, (name, len(cols))
        out.append((name, cols, c))
    faces = [face(rank) for rank in range(1, 6)]
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../src/client/Ui/IconData.luau")
    grid = lambda c, cols: "[[\n" + "\n".join("".join("%x" % (cols.index(v) + 1) if v else "." for v in row) for row in c) + "]]"
    with open(path, "w", encoding="utf8", newline="\n") as f:
        f.write("--!strict\n-- IconData: icon pixel 32x32, sinh bởi art/ui/build_icons.py. Đừng sửa tay.\n-- Mỗi icon: bảng màu (ký tự 1..f theo thứ tự) và 32 dòng điểm ảnh, '.' là trong suốt. FACE: mặt rồng theo độ hiếm, tô bằng màu của loài.\nlocal FACE = {\n")
        for c in faces:
            f.write(f"\t{grid(c, ROLES)},\n")
        f.write("}\nlocal ICONS: { [string]: { colors: string, pixels: string } } = {\n")
        for name, cols, c in out:
            f.write(f"\t{name} = {{\n\t\tcolors = \"{' '.join(cols)}\",\n\t\tpixels = {grid(c, cols)},\n\t}},\n")
            sheet.append(c)
        for name, (rank, cols) in species().items():
            f.write(f"\t{name} = {{ colors = \"{' '.join(cols)}\", pixels = FACE[{rank}] }},\n")
            look = dict(zip(ROLES, cols))
            sheet.append([[look[v] for v in row] for row in faces[rank - 1]])
        f.write("}\n-- Một phần tư mặt trống Đông Sơn 64x64, mỗi ký tự là độ đậm 0..f\nlocal DRUM = [[\n" + "\n".join("".join("%x" % v for v in row) for row in drum()) + "]]\nreturn { icons = ICONS, drum = DRUM }\n")
    if len(sys.argv) > 1:
        Z, cols = 6, 10
        P = N * Z + 8
        im = Image.new("RGB", (cols * P, -(-len(sheet) // cols) * P), (46, 62, 52))
        for i, c in enumerate(sheet):
            a = np.array([[[int(v[k:k + 2], 16) for k in (0, 2, 4)] + [255] if v else [0] * 4 for v in row] for row in c], np.uint8)
            t = Image.fromarray(a).resize((N * Z, N * Z), 0)
            im.paste(t, (i % cols * P + 4, i // cols * P + 4), t)
        im.save(sys.argv[1])
        q = drum() * 17
        q = np.concatenate([q[:, ::-1], q], 1)
        Image.fromarray(np.concatenate([q[::-1], q]).astype(np.uint8)).resize((512, 512), 1).save(sys.argv[1].replace(".png", "-trong.png"))
    print(len(sheet), "icon, nhieu mau nhat:", max((len(cols), n) for n, cols, _ in out))


main()
