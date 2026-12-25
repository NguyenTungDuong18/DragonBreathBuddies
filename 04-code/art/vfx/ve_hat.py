"""Ve bo anh hat cho VFX (khoi, lua, suong, set, gio...), chi can numpy + scipy + Pillow.
  python ve_hat.py            ve tat ca vao tex/
  python ve_hat.py smoke fire ve rieng vai anh
Anh hat la luoi khung deu nhau (Flipbook). Anh xam de emitter tu nhuom; lua, la, vet chay co mau san."""
import os, sys
from multiprocessing import Pool
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter, map_coordinates

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "tex")
def rng(s): return np.random.default_rng(s)
def ss(a, b, x):
    v = np.clip((x - a) / (b - a), 0, 1); return v * v * (3 - 2 * v)
def field(shape, power, seed, low=1.0):
    """nhieu fbm lap duoc moi chieu, chuan hoa trung binh 0 lech 1"""
    f = np.meshgrid(*[np.fft.fftfreq(n) * n for n in shape], indexing="ij")
    k = np.sqrt(sum(a * a for a in f)); k[(0,) * len(shape)] = 1
    amp = k ** (-power / 2) * (k >= low); amp[(0,) * len(shape)] = 0
    v = np.fft.ifftn(np.fft.fftn(rng(seed).standard_normal(shape)) * amp).real
    return (v / v.std()).astype(np.float32)
def look(v, *p): return map_coordinates(v, np.stack(p), order=1, mode="grid-wrap")
def save(name, rgba, size=None):
    if name in ("bolt", "stream"): rgba = np.rot90(rgba) # Beam: truc DOC cua anh chay theo chieu dai tia (xem trong Studio 25/12)
    im = Image.fromarray((np.clip(rgba, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA")
    if size: im = im.resize(size, Image.LANCZOS)
    im.save(os.path.join(OUT, name + ".png"), optimize=True)
    print(name, im.size)
def sheet(frames, n):
    s = frames[0].shape[0]; W = np.zeros((s * n, s * n, 4), np.float32)
    for i, f in enumerate(frames): W[(i // n) * s:(i // n + 1) * s, (i % n) * s:(i % n + 1) * s] = f
    return W
def grid(s): # x phai, y len, -1..1
    a = (np.arange(s) + 0.5) / s * 2 - 1; return np.meshgrid(a, -a)
def edge(s, r0=0.8, r1=0.98): # khong cham mep khung
    x, y = grid(s); return 1 - ss(r0, r1, np.hypot(x, y))
def gray(lum, alpha): return np.dstack([lum, lum, lum, alpha])
def ramp(h, stops):
    xs = [s[0] for s in stops]; return np.dstack([np.interp(h, xs, [s[1][c] for s in stops]) for c in range(3)])

S, Z = 256, 88
N3 = 96
def puff(args):
    """mot cum khoi/lua khoi that: truong mat do 3D, chieu sang tu tren trai, nhin tu truoc"""
    i, kind = args
    t = i / 15
    base, rough, wx, wy, wz = (field((N3,) * 3, p, sd, lo) for p, sd, lo in ((4.2, 1, 2), (3.4, 2, 5), (4.6, 3, 1), (4.6, 4, 1), (4.6, 5, 1)))
    a = (np.arange(S) + 0.5) / S * 2 - 1; z = (np.arange(Z) + 0.5) / Z * 2 - 1
    Y, X, D = np.meshgrid(-a, a, z, indexing="ij")
    X, Y, D = (v.astype(np.float32) for v in (X, Y, D))
    q = 1 - (1 - t) ** 2
    R = 0.46 + 0.30 * q
    turn = 0.9 * q # ca cum cuon quanh truc ngang
    Y2, D2 = Y * np.cos(turn) - D * np.sin(turn), Y * np.sin(turn) + D * np.cos(turn)
    g = N3 / 2 * 0.62
    P = (Y2 * g / (0.7 + 0.5 * q), X * g / (0.7 + 0.5 * q), D2 * g / (0.7 + 0.5 * q))
    k = 8 + 7 * q
    P = tuple(p + k * look(w, *(pp + t * 6 for pp in P)) for p, w in zip(P, (wx, wy, wz)))
    b, r2 = look(base, *P), look(rough, *(p * 1.35 + 11 for p in P))
    rad = np.sqrt(X * X + Y * Y + D * D)
    big = look(wx, *(p * .55 + 40 for p in P))
    bil = 1 - np.abs(b) * 0.9
    lump = 0.22 * bil + 0.10 * (1 - np.abs(r2)) + 0.13 * big # sup lo, meo mo
    hole = q ** 1.6 * (0.40 + 0.34 * b + 0.16 * r2) # tan: thung dan tu trong ra
    f = R - rad + lump - 0.12 - hole
    dens = np.clip(f * (13 - 7 * t), 0, 1) * (1 - ss(0.80, 0.99, rad + .05 * b))
    dz = 2 / Z
    if kind == "smoke":
        dens = dens * (0.95 - 0.55 * t)
        up = np.cumsum(dens, axis=0) * (2 / S); left = np.cumsum(dens, axis=1) * (2 / S)
        T = np.exp(-(3.4 * up + 1.8 * left))
        ext = dens * 9 * dz
        trans = np.exp(-np.cumsum(ext[:, :, ::-1], axis=2))[:, :, ::-1]
        w = trans * ext
        A = 1 - trans[:, :, 0]
        L = ((w * (0.30 + 0.78 * T)).sum(2) + .02) / (w.sum(2) + .03)
        L = gaussian_filter(L, 0.7)
        return gray(np.clip(L, 0, 1), np.clip(A * 1.04, 0, 1) * edge(S))
    heat = np.clip(1.62 - 0.95 * rad / R + 0.30 * b + 0.16 * r2 - 0.85 * t, 0, 1.5)
    ext = dens * (10 - 4 * t) * dz
    trans = np.exp(-np.cumsum(ext[:, :, ::-1], axis=2))[:, :, ::-1]
    w = trans * ext
    A = 1 - trans[:, :, 0]
    H = (w * heat).sum(2) / np.maximum(w.sum(2), 1e-4)
    shade = np.clip((w * np.clip(f * 5, 0, 1)).sum(2) / np.maximum(w.sum(2), 1e-4), 0, 1)
    H = np.clip(H * (0.80 + 0.45 * shade), 0, 1)
    C = ramp(H, FIRE)
    return np.dstack([C, np.clip(A * 1.05, 0, 1) * edge(S)])
FIRE = [(0, (.16, .03, .015)), (.18, (.50, .08, .02)), (.38, (.90, .24, .035)), (.58, (1, .50, .08)), (.78, (1, .78, .28)), (1, (1, .97, .78))]

def smoke(): return lambda p: save("smoke", sheet(p.map(puff, [(i, "smoke") for i in range(16)]), 4))
def fire(): return lambda p: save("fire", sheet(p.map(puff, [(i, "fire") for i in range(16)]), 4))

def flameFrame(i):
    """luoi lua boc len, lap kin sau 16 khung"""
    x, y = grid(S); t = i / 16; n = 192
    a, b, c = field((n, n), 3.6, 21, 1), field((n, n), 3.0, 22, 3), field((n, n), 2.6, 23, 6)
    v = (y + 1) / 2
    def at(f, sx, sy, k): return look(f, (-y * sy + t * k) * n / 2 % n, (x * sx) * n / 2 % n)
    bend = 0.20 * v ** 1.1 * at(a, .35, .5, 1 * 2) + 0.07 * v * at(b, .7, .5, 2 * 2)
    X = x + bend
    wide = 0.60 * np.sin(np.pi * np.clip(v * 0.93 + 0.07, 0, 1) ** 0.62) * (1 - v) ** 0.35 + 0.02
    tongue = 1 - np.abs(X) / wide # 1 o truc
    n1 = 0.5 * at(b, .8, .38, 2 * 2) + 0.30 * at(c, 1.0, .40, 3 * 2)
    f = tongue + 0.44 * n1 * (0.35 + v) - 0.42 * v
    A = ss(0.0, 0.42, f) * ss(-.99, -.60, y - .30 * X * X * 2.2) * (1 - ss(.80, .97, np.abs(x))) * (1 - ss(.72, .98, y))
    heat = np.clip(0.30 + 0.75 * f - 0.28 * v + 0.10 * n1, 0, 1)
    return np.dstack([ramp(heat, FIRE), A])
def flame(): return lambda p: save("flame", sheet(p.map(flameFrame, range(16)), 4))

def mist():
    def go(p):
        fr = []
        s = 512; x, y = grid(s)
        for i in range(4):
            a, b = field((256, 256), 3.9, 40 + i, 1), field((256, 256), 3.0, 50 + i, 3)
            u, v = x * 60 + 128, y * 95 + 128
            w = look(field((256, 256), 4.4, 60 + i, 1), v * .7, u * .7) * 17
            d = look(a, v + w, u - w) * .6 + look(b, v * .9 - w, u + w * 1.2) * .34
            body = 1 - ss(.15, .95, np.hypot(x, y * 1.25))
            A = np.clip(ss(-1.25, 1.6, d) * body * 1.3, 0, 1)
            fr.append(gray(np.clip(.80 + .20 * d, .55, 1), A * .92))
        save("mist", sheet(fr, 2))
    return go

def strokes(s, draw, blurs):
    """ve net trang roi chong cac lop nhoe: [(do nhoe, do manh)]"""
    im = Image.new("L", (s * 2, s * 2), 0); draw(ImageDraw.Draw(im), s * 2)
    a = np.asarray(im.resize((s, s), Image.LANCZOS), np.float32) / 255
    out = np.zeros_like(a)
    for r, k in blurs: out = 1 - (1 - out) * (1 - np.clip((gaussian_filter(a, r) if r else a) * k, 0, 1))
    return out
def crooked(r, p, q, jag, depth=7):
    pts = [np.array(p, float), np.array(q, float)]
    for d in range(depth):
        new = [pts[0]]
        for a, b in zip(pts, pts[1:]):
            m = (a + b) / 2; v = b - a; new += [m + np.array([-v[1], v[0]]) * r.normal(0, jag), b]
        pts = new
    return pts
def bolts(d, r, pts, w, depth):
    n = len(pts)
    for i in range(n - 1):
        k = w * (1 - .55 * i / n) if depth else w
        d.line([tuple(pts[i]), tuple(pts[i + 1])], fill=255, width=max(1, int(k)))
    if depth < 2:
        for _ in range(r.integers(2, 5) if depth == 0 else 1):
            i = r.integers(n // 8, n * 7 // 8); v = pts[min(n - 1, i + n // 6)] - pts[i]
            a = r.choice([-1, 1]) * r.uniform(.4, 1.0); c, s_ = np.cos(a), np.sin(a)
            v = np.array([v[0] * c - v[1] * s_, v[0] * s_ + v[1] * c]) * r.uniform(.7, 1.5)
            bolts(d, r, crooked(r, pts[i], pts[i] + v, .17, 5), w * .5, depth + 1)
def arc():
    def go(p):
        fr = []
        for i in range(16):
            r = rng(300 + i)
            def draw(d, s):
                a = r.uniform(0, 2 * np.pi); L = s * r.uniform(.30, .37); c = np.array([s / 2, s / 2]); u = np.array([np.cos(a), np.sin(a)])
                bolts(d, r, crooked(r, c - u * L, c + u * L, .19), s / 120, 0)
            A = strokes(256, draw, [(0, 1), (1.6, 1.2), (5, 1.5), (14, 1.6)])
            core = np.clip(A * 1.2, 0, 1)
            fr.append(gray(.55 + .45 * core, A * edge(256)))
        save("arc", sheet(fr, 4))
    return go
def bolt():
    """dai set lap duoc theo chieu dai, dung cho Beam"""
    def go(p):
        W, H = 1024, 256; r = rng(77)
        im = Image.new("L", (W * 2 * 3, H * 2), 0); d = ImageDraw.Draw(im)
        k = 9; ys = r.uniform(-.20, .20, k); ys[0] = 0
        base = []
        for i in range(k): 
            a = (i * W * 2 / k, H + ys[i] * H); b = ((i + 1) * W * 2 / k, H + ys[(i + 1) % k] * H)
            base += crooked(r, a, b, .13, 6)[:-1]
        base = [np.array(q) for q in base]
        st = r.bit_generator.state
        for o in range(3):
            r.bit_generator.state = st
            bolts(d, r, [q + np.array([o * W * 2, 0]) for q in base] + [np.array([(o + 1) * W * 2, H])], 7, 0)
            for j in range(5): 
                i = r.integers(0, len(base)); q = base[i] + np.array([o * W * 2, 0])
                bolts(d, r, crooked(r, q, q + np.array([r.uniform(120, 330), r.choice([-1, 1]) * r.uniform(50, 130)]), .15, 5), 4, 1)
        a = np.asarray(im.resize((W * 3, H), Image.LANCZOS), np.float32) / 255
        out = np.zeros_like(a)
        for s, g in [(0, 1), (2, 1.1), (8, 1.0), (22, .9)]: out = 1 - (1 - out) * (1 - np.clip((gaussian_filter(a, s) if s else a) * g, 0, 1))
        out = out[:, W:2 * W]
        y = np.abs(np.linspace(-1, 1, H))[:, None]
        save("bolt", gray(.55 + .45 * np.clip(out * 1.2, 0, 1), out * (1 - ss(.72, 1, y))))
    return go
def stream():
    """dai khi chay (Beam): soi cuon theo chieu dai, mep tan, lap duoc theo chieu dai"""
    def go(p):
        W, H = 1024, 256
        a, b, c = field((256, 256), 3.4, 81, 1), field((256, 256), 2.8, 82, 3), field((256, 256), 4.2, 83, 1)
        x = np.arange(W) / W * 256; y = (np.arange(H) + .5) / H
        V, U = np.meshgrid(y * 256, x, indexing="ij")
        w = look(c, V * .35, U) * 9
        d = look(a, V * 1.0 + w, U * 1 + w * .5) * .6 + look(b, V * 1.3 + w * 1.4, U * 2) * .4
        v = np.abs(V / 128 - 1)
        A = np.clip(ss(-1.0, 1.4, d + .5 * (1 - v)) * (1 - ss(.15, .92, v + .14 * d)), 0, 1)
        save("stream", gray(np.clip(.78 + .2 * d, .5, 1), A))
    return go
def gust():
    def go(p):
        fr = []
        for i in range(4):
            r = rng(500 + i); s = 512
            def draw(d, n): # bo net cong cung tam, dam nhat khac nhau
                for k in range(60):
                    rad = n * r.uniform(.17, .44); a0 = r.uniform(-.9, .9) + i * 1.3; span = r.uniform(1.0, 2.9); w0 = r.uniform(.25, 1) ** 1.5; m = 60; grow = r.uniform(.04, .16)
                    pts = [(n / 2 + rad * (1 + grow * j / m) * np.cos(a0 + span * j / m), n / 2 + rad * (1 + grow * j / m) * np.sin(a0 + span * j / m)) for j in range(m + 1)]
                    for j in range(m):
                        w = np.sin(np.pi * (j + .5) / m) ** 1.2 * w0
                        d.line([pts[j], pts[j + 1]], fill=int(255 * w), width=max(1, int(1 + 7 * w)))
            A = strokes(s, draw, [(1.4, .75), (6, .85), (20, .9)])
            n = field((256, 256), 3.0, 520 + i, 2); x, y = grid(s)
            A = A * np.clip(.85 + .28 * look(n, y * 90 + 128, x * 90 + 128), .2, 1.1) * edge(s)
            fr.append(gray(.75 + .25 * np.clip(A * 1.3, 0, 1), np.clip(A, 0, 1)))
        save("gust", sheet(fr, 2))
    return go
def shard():
    """manh bang vo: khoi nhieu mat co do trong, sang canh; 16 dang"""
    def go(p):
        fr = []
        for i in range(16):
            r = rng(700 + i); s = 512; im = Image.new("RGBA", (s, s), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
            L, W = s * r.uniform(.33, .42), s * r.uniform(.08, .19); a = r.uniform(-.5, .5)
            n = r.integers(6, 9); ang = (np.arange(n) + r.uniform(-.25, .25, n)) * 2 * np.pi / n + np.pi / 2
            ring = [np.array([W * np.cos(q) * r.uniform(.8, 1.1), L * np.sin(q) * (1 if j in (0, n // 2) else r.uniform(.55, .8))]) for j, q in enumerate(ang)]
            hub = [np.array([W * r.uniform(-.35, .35), -L * r.uniform(.25, .5)]), np.array([W * r.uniform(-.35, .35), L * r.uniform(.2, .5)])]
            c, k = np.cos(a), np.sin(a); T = lambda q: (s / 2 + q[0] * c - q[1] * k, s / 2 + q[0] * k + q[1] * c)
            d.polygon([T(q) for q in ring], fill=(120, 165, 205, 175))
            for j in range(len(ring)):
                q0, q1 = ring[j], ring[(j + 1) % len(ring)]; h = hub[0] if (q0[1] + q1[1]) < 0 else hub[1]
                g = int(np.clip(150 + 85 * np.cos(np.arctan2(*(q0 + q1)[::-1]) + 2.2) + r.uniform(-25, 25), 70, 255))
                d.polygon([T(q0), T(q1), T(h)], fill=(int(g * .86), int(g * .95), g if g > 200 else min(255, g + 25), int(150 + g * .35)))
                other = hub[1] if h is hub[0] else hub[0]
            d.polygon([T(hub[0]), T(hub[1]), T(ring[0])], fill=(225, 243, 255, 205)); d.polygon([T(hub[0]), T(hub[1]), T(ring[len(ring) // 2])], fill=(170, 210, 240, 190))
            for q in ring: d.line([T(q), T(hub[0] if q[1] < 0 else hub[1])], fill=(255, 255, 255, 235), width=3)
            v = np.asarray(im.resize((256, 256), Image.LANCZOS), np.float32) / 255
            C = np.dstack([v[..., q] for q in range(3)]); al = v[..., 3]
            nn = field((256, 256), 2.6, 720 + i, 3); C = np.clip(C * (1 + .10 * nn[..., None]), 0, 1)
            halo = gaussian_filter(al, 9) * .35
            tot = np.maximum(al, halo); mix = (al / np.maximum(tot, 1e-3))[..., None]
            fr.append(np.dstack([np.where(tot[..., None] > 0, C * mix + np.array([.75, .92, 1]) * (1 - mix), 1), tot * edge(256, .86, .99)]))
        save("shard", sheet(fr, 4))
    return go
def rubble():
    """cuc dat da vang len: khoi nhieu mat duc, sang tu tren, 16 dang"""
    def go(p):
        fr = []
        for i in range(16):
            r = rng(1100 + i); s = 512; im = Image.new("RGBA", (s, s), (70, 58, 44, 0)); d = ImageDraw.Draw(im); c = s / 2
            n = r.integers(6, 10); ang = np.sort(r.uniform(0, 2 * np.pi, n) * .35 + np.arange(n) * 2 * np.pi / n); rad = s * r.uniform(.20, .38, n)
            ring = [np.array([c + q * np.cos(a), c + q * np.sin(a) * .8]) for a, q in zip(ang, rad)]; hub = np.array([c, c]) + r.uniform(-.07, .07, 2) * s
            for j in range(n):
                a, b = ring[j], ring[(j + 1) % n]; m = (a + b) / 2 - hub; g = .62 - .42 * m[1] / np.hypot(*m) + r.uniform(-.1, .1)
                d.polygon([tuple(a), tuple(b), tuple(hub)], fill=(int(150 * g), int(126 * g), int(96 * g), 255))
            v = np.asarray(im.resize((256, 256), Image.LANCZOS), np.float32) / 255; k = 1 + .22 * field((256, 256), 2.4, 1120 + i, 4)[..., None]
            fr.append(np.dstack([np.clip(v[..., :3] * k, 0, 1), v[..., 3]]))
        save("rubble", sheet(fr, 4), (512, 512))
    return go
def leaf():
    def go(p):
        fr = []
        cols = [(.36, .46, .16), (.52, .55, .20), (.62, .50, .22), (.28, .38, .15)]
        for i in range(16):
            r = rng(900 + i); s = 256; x, y = grid(s); a = r.uniform(-.6, .6)
            u, v = x * np.cos(a) + y * np.sin(a), -x * np.sin(a) + y * np.cos(a)
            curve = r.uniform(-.35, .35); v = v - curve * (u * u - .2); open_ = r.uniform(.35, 1)
            k = np.clip((u + .82) / 1.64, 0, 1); half = .155 * open_ * np.sin(np.pi * k ** .75) ** .85 + 1e-3
            A = 1 - ss(.86, 1.05, np.abs(v) / half); A *= (np.abs(u) < .82)
            c = np.array(cols[i % 4]) * r.uniform(.85, 1.25)
            light = np.where(v > 0, 1.12, .78) + .10 * np.sin(v * 210) - .25 * ss(.02, 0, np.abs(v)) + .12 * look(field((64, 64), 2.6, i), y * 32 + 32, x * 32 + 32)
            fr.append(np.dstack([np.clip(c[None, None] * light[..., None], 0, 1), A]))
        save("leaf", sheet(fr, 4))
    return go
def ring():
    def go(p):
        s = 512; x, y = grid(s); r = np.hypot(x, y); a = np.arctan2(y, x)
        n1, n2 = field((256, 256), 3.2, 91, 1), field((256, 256), 2.6, 92, 3)
        A_ = a / (2 * np.pi) * 256
        w = look(n1, r * 60, A_ * 2) * .022
        fil = look(n2, r * 40, A_ * 3) # soi toa tron
        q = r + w
        A = np.exp(-((q - .80) / .030) ** 2) + .55 * ss(.30, .80, q) * (q < .80) * np.clip(.55 + .38 * fil, 0, 1.2) ** 1.6 + .5 * np.exp(-((q - .80) / .07) ** 2)
        A = np.clip(A, 0, 1) * (1 - ss(.88, .985, r))
        save("ring", gray(.8 + .2 * np.exp(-((q - .8) / .05) ** 2), A))
    return go
def swirl():
    def go(p):
        s = 1024; x, y = grid(s); r = np.hypot(x, y) + 1e-4; a = np.arctan2(y, x)
        n1, n2, n3 = field((256, 256), 3.2, 95, 1), field((256, 256), 2.7, 96, 3), field((256, 256), 3.6, 97, 1)
        th = (a + 2.4 * np.log(r + .06)) / (2 * np.pi) * 256
        L = np.log(r + .06) * 22
        w = look(n3, L, th) * 5
        d = .62 * look(n1, L * .8 + w, th * 3) + .38 * look(n2, L * 1.1 + w, th * 5)
        A = ss(-.25, 1.7, d) * ss(.03, .22, r) * (1 - ss(.55, .97, r + .05 * d))
        save("swirl", gray(np.clip(.75 + .2 * d, .5, 1), np.clip(A * 1.15, 0, 1)), (1024, 1024))
    return go
def flash():
    """loe va cham: tia khong deu, 4 dang"""
    def go(p):
        fr = []
        for i in range(4):
            s = 512; x, y = grid(s); r = np.hypot(x, y) + 1e-4; a = np.arctan2(y, x); g = rng(800 + i)
            ray = np.zeros_like(r)
            for _ in range(26):
                c, w, L = g.uniform(-np.pi, np.pi), g.uniform(.012, .06), g.uniform(.35, .95) ** 1.2
                da = np.abs((a - c + np.pi) % (2 * np.pi) - np.pi)
                ray = np.maximum(ray, np.exp(-(da / (w * (1.1 - .7 * np.clip(r / L, 0, 1)))) ** 2) * (1 - ss(.15, 1, r / L)) * g.uniform(.5, 1))
            n = look(field((256, 256), 3, 820 + i, 2), y * 90 + 128, x * 90 + 128)
            A = np.clip(ray * .9 + np.exp(-(r / .20) ** 2) * 1.1 + .42 * np.exp(-(r / .42) ** 2) * (1 + .3 * n), 0, 1) * edge(s)
            fr.append(gray(.7 + .3 * np.clip(A * 1.2, 0, 1), A))
        save("flash", sheet(fr, 2))
    return go
def cracks(s, seed, n, width):
    r = rng(seed)
    def draw(d, m):
        for i in range(n):
            a = 2 * np.pi * (i + r.uniform(-.3, .3)) / n; L = m * r.uniform(.26, .43); u = np.array([np.cos(a), np.sin(a)]); c = np.array([m / 2, m / 2])
            bolts(d, r, crooked(r, c + u * m * .03, c + u * L, .10, 6), width, 0)
    return draw
def scorch():
    def go(p):
        s = 512; x, y = grid(s); r = np.hypot(x, y); n = look(field((256, 256), 3.0, 61, 2), y * 80 + 128, x * 80 + 128); m = look(field((256, 256), 2.4, 62, 4), y * 110 + 128, x * 110 + 128)
        soot = np.clip((1 - ss(.30, .90, r + .07 * n)) * (.86 + .10 * m), 0, 1)
        e = strokes(s, cracks(s, 5, 11, 5), [(0, .9), (2, .9), (7, .7)]) * np.clip(.8 + .45 * m, 0, 1.3) * (1 - ss(.35, .85, r))
        C = ramp(np.clip(e, 0, 1), [(0, (.035, .022, .018)), (.25, (.30, .05, .01)), (.55, (.95, .30, .04)), (1, (1, .82, .38))])
        save("scorch", np.dstack([C, np.maximum(soot, e) * (1 - ss(.86, .98, r))]))
    return go
def frost():
    """mat bang nhin tu tren: mang tinh the nhieu mat, vet nut manh ben trong, suong gia long to vien ngoai"""
    def go(p):
        from scipy.spatial import cKDTree
        s = 1024; x, y = grid(s); r, a = np.hypot(x, y), np.arctan2(y, x); g = rng(9)
        F = lambda pw, sd, lo, k: look(field((256, 256), pw, sd, lo), y * k + 128, x * k + 128)
        n, fine = F(2.9, 65, 2, 90), F(2.2, 66, 6, 120)
        rim = .74 + .07 * look(field((256, 256), 2.4, 67, 2), r * 0 + 3, a / (2 * np.pi) * 256) + .03 * n # mep loi lom
        q = np.dstack([x + .012 * n, y + .012 * F(3, 68, 2, 90)]).reshape(-1, 2)
        C, crack = np.zeros((s, s, 3)), np.zeros((s, s)); tone = np.zeros((s, s))
        for m, k in ((34, .55), (190, .45)): # mang lon roi mat nho: moi mat nghieng mot kieu, sang mot ben
            t = np.sqrt(g.uniform(0, 1, m)); w = g.uniform(0, 2 * np.pi, m); pts = np.c_[t * np.cos(w), t * np.sin(w)]
            f, i = cKDTree(pts).query(q, 2); i = i[:, 0]; tilt = g.uniform(0, 2 * np.pi, m)[i]; rel = q - pts[i]
            tone += k * (g.uniform(-.55, .55, m)[i] + 3.2 * (rel[:, 0] * np.cos(tilt) + rel[:, 1] * np.sin(tilt))).reshape(s, s)
            if m < 100: crack = np.exp(-((f[:, 1] - f[:, 0]).reshape(s, s) / .006) ** 1.3)
        crack *= np.clip(.55 + .45 * n, .08, 1)
        tone = np.clip(.52 + .42 * tone + .04 * fine, 0, 1)
        feather = np.zeros((s, s)) # long suong moc ra ngoai mep
        A_ = a / (2 * np.pi) * 256
        hair = look(field((256, 256), 2.2, 69, 5), r * 14, A_ * 5)
        feather = ss(-.2, 1.4, hair + 1.2 * (1 - (r - rim) / .15)) * (1 - ss(.0, .15, r - rim - .02 * hair)) * ss(-.16, .03, r - rim)
        body = 1 - ss(-.02, .03, r - rim)
        C = ramp(tone, [(0, (.16, .34, .50)), (.45, (.42, .66, .80)), (.8, (.76, .91, .97)), (1, (.97, 1, 1))])
        C = C * (1 - .8 * crack[..., None]) + np.array([.90, .97, 1]) * .8 * crack[..., None]
        rime = np.clip(ss(-.30, 0, r - rim) * .75 + .18 * np.clip(fine, 0, 2), 0, 1)[..., None]
        C = C * (1 - rime) + np.array([.90, .96, 1]) * rime
        A = np.maximum(body * np.clip(.60 + .28 * tone + .3 * crack + .2 * rime[..., 0], 0, .95), gaussian_filter(feather, 1.5) * .7)
        save("frost", np.dstack([C, A * (1 - ss(.93, .995, r))]))
    return go

def drum():
    """mat trong dong: lay dung hoa van mesh cu o hoa-van/, thanh anh sang chieu xuong dat (thay viec ve khoi)"""
    def go(p):
        import base64, re
        s = 2048; im = Image.new("L", (s, s), 0); d = ImageDraw.Draw(im); half = 0; got = []
        for name in ("Core", "Dots", "Lac", "Deer", "Rim"):
            t = open(os.path.join(OUT, "../hoa-van/VfxDrum%s.luau" % name)).read()
            k = float(re.search(r"scale=([\d.e-]+)", t)[1]); g = lambda n, ty, w: np.frombuffer(base64.b64decode(re.search(n + '="([^"]*)"', t)[1]), ty).reshape(-1, w)
            P, C, T = g("pos", np.int16, 3) * k, g("col", np.uint8, 4)[:, :3].mean(1) / 255, g("tri", np.uint16, 3).astype(int); got.append((P, C, T)); half = max(half, np.abs(P[:, [0, 2]]).max())
        for P, C, T in got:
            q = P[:, [0, 2]] / half * s * .47 + s / 2
            for t in sorted(T, key=lambda t: P[t, 1].mean()):
                v = C[t].mean(); d.polygon([tuple(q[i]) for i in t], fill=int(255 * ss(.18, .62, v)))
        a = np.asarray(im.resize((1024, 1024), Image.LANCZOS), np.float32) / 255
        x, y = grid(1024); r = np.hypot(x, y); n = look(field((256, 256), 3, 66, 2), y * 90 + 128, x * 90 + 128)
        A = 1 - (1 - .85 * gaussian_filter(a, 1.2)) * (1 - .55 * gaussian_filter(a, 9)) * (1 - .10 * (1 - ss(.7, .98, r)))
        save("drum", gray(np.full_like(A, 1), A * np.clip(.82 + .16 * n, .3, 1) * (1 - ss(.94, 1, r))))
    return go

ALL = dict(drum=drum, smoke=smoke, fire=fire, flame=flame, mist=mist, arc=arc, bolt=bolt, stream=stream, gust=gust, shard=shard, leaf=leaf, rubble=rubble, ring=ring, swirl=swirl, flash=flash, scorch=scorch, frost=frost)
if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    with Pool(6) as p:
        for name in sys.argv[1:] or ALL: ALL[name]()(p)
