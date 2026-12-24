"""Mesh cho hào quang rồng Trưởng thành, tiến hóa, lên rồng, trứng nở. Gọi từ build_vfx.py (dùng lại M, finish, tongue...).
Quy ước: vầng/vòng nằm trong mặt XZ, nhìn về -Y (trong Roblox: mặt XY, nhìn về -Z). Dải dài nằm dọc Y, b1 ở phía đầu rồng (-Y),
bề rộng theo Z. Mesh "trắng" (VfxPillar, VfxRays, VfxChip, VfxShade, VfxHoop...) để nhuộm màu bằng MeshPart.Color."""
import math, numpy as np
TAU = 2 * math.pi
def build(V):
    M, finish, tongue, chain, lerpw, rnd, both_, hexc = V.M, V.finish, V.tongue, V.chain, V.lerpw, V.rnd, V.both, V.hexc
    F = (V.F_CORE, V.F_LIGHT, V.F_MID, V.F_DARK, V.F_INK); W = (V.W_CORE, V.W_LIGHT, V.W_MID, V.W_DARK, V.W_INK)
    I = (V.I_CORE, V.I_LIGHT, V.I_MID, V.I_DARK, V.I_INK); S = (V.S_CORE, V.S_LIGHT, V.S_MID, V.S_DARK, V.S_INK); LAV, LIME = V.I_LAV, V.S_LIME
    G = tuple(map(hexc, ('#FFF7CF', '#FFD95A', '#F2A81D', '#B8690F', '#4A2408')))
    P = lambda r, a, y=0.0: np.array([r * math.cos(a), y, r * math.sin(a)])          # toạ độ cực trong mặt vầng
    def two(m, pts, col, y):                                                         # đa giác phẳng hai mặt, lớp cách tâm y
        pts = [np.array(p, float) for p in pts]; n = np.zeros(3)
        for i in range(1, len(pts) - 1): n += np.cross(pts[i] - pts[0], pts[i+1] - pts[0])
        if n[1] > 0: pts = pts[::-1]                                                 # mặt trước nhìn về -Y
        m.poly([p + [0, -y, 0] for p in pts], col); m.poly([p + [0, y, 0] for p in pts[::-1]], col)
    def band(m, r0, r1, col, y, n=36, a0=0.0, a1=TAU):
        for i in range(n):
            a, b = a0 + (a1 - a0) * i / n, a0 + (a1 - a0) * (i + 1) / n; two(m, [P(r0, a), P(r1, a), P(r1, b), P(r0, b)], col, y)
    def spiral(m, c, r, turns, w, cols, a0, y, n=16, sgn=1):                          # cuộn mây: dải xoắn ốc nhỏ dần
        def path(t): a = a0 + sgn * TAU * turns * t; q = r * (1 - .86 * t); return np.array([c[0] + q * math.cos(a), 0, c[1] + q * math.sin(a)]), a
        for col, k, yy in cols:
            for i in range(n):
                q = []
                for t in (i / n, (i + 1) / n): p, a = path(t); d = np.array([math.cos(a), 0, math.sin(a)]); h = w * k * (1 - .5 * t) * .5; q.append((p - d * h, p + d * h))
                two(m, [q[0][0], q[0][1], q[1][1], q[1][0]], col, y + yy)

    # ============ VẦNG LỬA: mặt trời Đông Sơn + 14 ngọn lửa, mỗi ngọn 1 xương
    m = M('VfxHaloFire'); m.tag = 'c'; band(m, 5.0, 6.05, F[4], 0, 42); band(m, 5.08, 5.20, F[0], .07, 42); band(m, 5.86, 5.98, F[1], .07, 42)
    for i in range(28): a = TAU * i / 28; h = TAU / 56 * .9; two(m, [P(5.26, a - h * .8), P(5.52, a), P(5.26, a + h * .8)], F[1], .07)
    for i in range(14):
        a = TAU * (i + .5) / 14; c = P(5.69, a); two(m, [c + P(.12, TAU * j / 5) for j in range(5)], F[0], .07)
    tips = []
    for i in range(14):
        a = TAU * i / 14; big = i % 2 == 0; L = (4.3 if big else 2.6) * (.68 + .62 * rnd(i, 6.1)); m.tag = f't{i}'; tips.append(P(5.9 + L * .66, a))
        tongue(m, P(5.85, a), P(1, a), (0, -1, 0), L, .56 if big else .42, 1.5 if big else 1.1, cols=(F[4], F[3], F[2], F[1]) if big else (F[4], F[3], F[2]), segs=5, ink=.12, gap=.05)
    def wf(p, t):
        if t == 'c': return [(0, 1)]
        q = min(1, max(0, (math.hypot(p[0], p[2]) - 5.95) / 3.0)) ** 1.2; return [(0, 1 - q), (int(t[1:]) + 1, q)]
    finish(m, [np.zeros(3)] + tips, wf)

    # ============ VẦNG GIÓ: 8 cuộn mây nối nhau
    m = M('VfxHaloWind'); m.tag = 'c'; band(m, 4.5, 5.0, W[4], 0, 40); band(m, 4.6, 4.9, W[1], .06, 40); sc = []
    for i in range(8):
        a = TAU * i / 8; r = 1.45 if i % 2 == 0 else 1.05; c = P(4.95 + r * .92, a); m.tag = f't{i}'; sc.append(c)
        spiral(m, (c[0], c[2]), r, 1.55, .62 * (r / 1.3) ** .5, ((W[4], 1.55, 0), (W[0], 1.0, .06), (W[2], .32, .10)), a + math.pi * .75, 0, 18, 1)
        A = [P(5.0 + r * 1.75, a - .10), P(5.0 + r * 1.75 + .95, a + .22), P(5.0 + r * 1.55, a + .12)]; two(m, A, W[2], .03); two(m, [A[0] * .985, A[1] * 1.03, A[2] * .97], W[4], 0)
    finish(m, [np.zeros(3)] + sc, lambda p, t: [(0, 1)] if t == 'c' else [(int(t[1:]) + 1, 1)])

    # ============ VẦNG BĂNG: lục giác sương, 6 mũi tinh thể lớn + 6 nhỏ
    m = M('VfxHaloIce'); m.tag = 'c'; hx = lambda r, k: P(r, TAU * k / 6 + TAU / 12)
    for r0, r1, col, y in ((4.5, 5.75, I[4], 0), (4.68, 4.98, I[0], .07), (5.3, 5.58, I[2], .07)):
        for k in range(6): two(m, [hx(r0 * 1.06, k), hx(r1 * 1.06, k), hx(r1 * 1.06, k + 1), hx(r0 * 1.06, k + 1)], col, y)
    for k in range(6):
        for j in range(1, 6): c = hx(5.45, k) * (1 - j / 6) + hx(5.45, k + 1) * (j / 6); two(m, [c + P(.13, TAU * q / 4) for q in range(4)], LAV, .13)
    cr = []
    def crystal(base, d, L, w, tag):
        d = d / np.linalg.norm(d); s = np.array([-d[2], 0, d[0]]); m.tag = tag
        o = [base - d * .35, base + s * w + d * L * .22, base + d * L, base - s * w + d * L * .22]; k = [base - d * .2, base + s * w * .72 + d * L * .23, base + d * L * .9, base - s * w * .72 + d * L * .23]
        two(m, o, I[4], .02); two(m, [k[0], k[1], k[2]], I[1], .14); two(m, [k[0], k[2], k[3]], I[0], .14); two(m, [k[0] + d * L * .3 - s * w * .12, k[2], k[0] + d * L * .3 + s * w * .22], I[2], .19)
    for k in range(6):
        p = hx(5.95, k); crystal(p, p, 4.6, .70, f't{k}'); cr.append(p)
        for e in (1, -1): d = p / np.linalg.norm(p); s = np.array([-d[2], 0, d[0]]); crystal(p + d * .55 + s * e * .35, d * .8 + s * e, 1.45, .34, f't{k}')
    for k in range(6): p = (hx(5.95, k) + hx(5.95, k + 1)) / 2; crystal(p, p, 2.5, .46, f't{k+6}'); cr.append(p)
    finish(m, [np.zeros(3)] + cr, lambda p, t: [(0, 1)] if t == 'c' else [(int(t[1:]) + 1, 1)])

    # ============ VÀNH TRỐNG SẤM: 7 trống nối bằng đai vàng, mỗi trống 1 xương
    m = M('VfxDrums'); ND, RD = 7, 7.2; ang = [math.pi / 2 + (i - 3) * .56 for i in range(ND)]; C = [P(RD, a) for a in ang]
    def drum(c, tag):
        m.tag = tag; n = 10; r, d = 1.28, .62; e = lambda k, q, y: np.array([c[0] + q * math.cos(TAU * k / n), y, c[2] + q * math.sin(TAU * k / n)])
        for q0, y0, q1, y1, col in ((r, -d, r * 1.13, -.18, S[1]), (r * 1.13, -.18, r * 1.13, .18, S[3]), (r * 1.13, .18, r, d, S[1])):
            for k in range(n): m.poly([e(k, q0, y0), e(k + 1, q0, y0), e(k + 1, q1, y1), e(k, q1, y1)], col)
        two(m, [e(k, r, 0) for k in range(n)], S[4], d); two(m, [e(k, r * .86, 0) for k in range(n)], S[0], d + .04); two(m, [e(k, r * .70, 0) for k in range(n)], S[2], d + .08)
        for k in range(8): a = TAU * k / 8; h = .30; two(m, [c + P(.24, a - h), c + P(.80, a), c + P(.24, a + h)], S[1], d + .12)
        two(m, [c + P(.27, TAU * k / 8 + .39) for k in range(8)], S[0], d + .12)
        for k in range(n): m.poly([e(k + 1, r * 1.27, -.52), e(k, r * 1.27, -.52), e(k, r * 1.27, .52), e(k + 1, r * 1.27, .52)], S[4])
    for i, c in enumerate(C): drum(c, f't{i}')
    for i in range(ND - 1):                                                          # đai: khúc giữa hai trống uốn theo cả hai xương
        for k in range(3):
            q = []
            for s in (k / 3, (k + 1) / 3): a = ang[i] + (ang[i+1] - ang[i]) * s; q.append((s, a))
            for r0, r1, col, y in ((RD - .32, RD + .32, S[4], 0), (RD - .17, RD + .17, S[1], .05)):
                Q = [P(r0, q[0][1]), P(r1, q[0][1]), P(r1, q[1][1]), P(r0, q[1][1])]; m.tag = f'h{i}'; two(m, Q, col, y)
    def wf(p, t):
        k = int(t[1:])
        if t[0] == 't': return [(k, 1)]
        a = math.atan2(p[2], p[0]); a += TAU if a < -math.pi / 2 else 0; s = min(1, max(0, (a - ang[k]) / (ang[k+1] - ang[k]))); return [(k, 1 - s), (k + 1, s)]
    finish(m, C, wf)

    # ============ DẢI DÀI dọc thân: 18 xương
    K, L = 18, 34.0
    def strand(name, edges, cols, cn, bones=K, extra=None):
        """edges(s) -> các mép từ dưới lên (Z); cols: màu từng dải; hai mặt"""
        m = M(name); m.tag = 'b'; R = [edges(i / cn) for i in range(cn + 1)]; ys = [L * (i / cn - .5) for i in range(cn + 1)]; nb = len(cols)
        for k in range(nb):
            for i in range(cn):
                a, b, c, d = ((ys[i], R[i][k]), (ys[i], R[i][k+1]), (ys[i+1], R[i+1][k+1]), (ys[i+1], R[i+1][k]))
                for x, rev in ((-.03, 0), (.03, 1)):
                    q = [np.array([x, p[0], p[1]]) for p in (a, b, c, d)]; q = [p for j, p in enumerate(q) if all(np.linalg.norm(p - o) > 1e-3 for o in q[:j])]
                    if len(q) > 2:
                        q = q if rev else q[::-1]
                        for j in range(1, len(q) - 1): m.tri(q[0], q[j], q[j+1], cols[k])
        if extra: extra(m)
        chain(m, bones, -L / 2, L / 2)
    env = lambda s, a=.10, b=.45: min(1, s / a) ** .7 * min(1, (1 - s) / b) ** .8                 # thuôn hai đầu
    LK = 11
    def e_fire(s):
        w = .62 * env(s); x = s * LK; k = int(min(x, LK - 1e-6)); q = x - k; h = (.55 + .75 * rnd(k, 3.3)) * 1.75 * np.interp(q, [0, .25, .62, .80, 1], [0, .15, .75, 1, 0]) * env(s, .06, .3)
        ink = .13 * min(1, 3 * env(s)); b = -.5 * w; t = b + w + h; return [b - ink, b, b + w * .42 + h * .12, b + w * .78 + h * .5, t - ink * (h > .1) * .8, t + ink]
    strand('VfxRibbonFire', e_fire, [F[4], F[1], F[2], F[3], F[4]], 55)
    def e_silk(s):
        w = 1.35 * env(s, .16, .62) * (1 + .16 * math.sin(9 * s)); c = .18 * math.sin(7 * s + 1); ink = .10 * min(1, 3 * env(s)); b, t = c - w / 2, c + w / 2; return [b - ink, b, b + w * .52, b + w * .84, t, t + ink]
    strand('VfxSilk', e_silk, [W[4], W[0], W[1], W[2], W[4]], 40)
    def e_ice(s):
        n = 20; x = s * n; q = x - int(min(x, n - 1e-6)); k = int(min(x, n - 1e-6)); z = lambda j, o: (.35 + .65 * rnd(j, o)) * env(s, .08, .5)
        up = 1.35 * z(k, 1.1) * np.interp(q, [0, .72, 1], [.15, 1, .15]); dn = .75 * z(k, 5.7) * np.interp(q, [0, .4, 1], [.2, 1, .2]); w = .42 * env(s, .08, .5); ink = .12 * min(1, 3 * env(s)); return [-w - dn - ink, -w - dn, -w * .1, w * .8 + up * .3, w + up, w + up + ink]
    strand('VfxRibbonIce', e_ice, [I[4], I[2], I[1], I[0], I[4]], 60)
    def e_storm(s):
        n = 24; x = s * n; k = int(min(x, n - 1e-6)); q = x - k; zz = lambda j: (.62 if j % 2 else -.62) * (.55 + .8 * rnd(j, 2.2)); c = (zz(k) + (zz(k + 1) - zz(k)) * q) * env(s, .06, .4); w = .52 * env(s, .10, .55); ink = .13 * min(1, 3 * env(s)); return [c - w - ink * 1.4, c - w - ink * .5, c - w * .42, c + w * .42, c + w + ink * .5, c + w + ink * 1.4]
    strand('VfxRibbonStorm', e_storm, [S[4], S[2], S[1], S[2], S[4]], 48)
    RB = tuple(map(hexc, ('#FF7A6B', '#FFC247', '#8EE07A', '#5CC8F5', '#B48CFF')))
    def e_myth(s):
        w = 1.25 * env(s, .14, .5); c = .15 * math.sin(8 * s); g = .16 * min(1, 3 * env(s)); return [c - w / 2 - g, c - w / 2] + [c - w / 2 + w * j / 5 for j in range(1, 6)] + [c + w / 2 + g]
    strand('VfxRibbonMyth', e_myth, [G[1], *RB, G[1]], 36)
    def mist():                                                                      # dải sương mây cuộn, mép trên từng búi tròn
        n = 9; bump = lambda s: abs(math.sin(math.pi * s * n)) ** .55 * (1.0 + .5 * rnd(int(min(s, .999) * n), 7))
        def e(s): v = env(s, .10, .25); h = .30 * v + 1.15 * bump(s) * v; ink = .11 * min(1, 3 * v); return [-.42 * v - ink, -.42 * v, -.42 * v + h * .45, h, h + ink]
        def curls(m):
            for k in range(n):
                s = (k + .5) / n; v = env(s, .10, .25); y = L * (s - .5); r = .52 * v * (1 + .3 * rnd(k, 7)); keep = len(m.v)
                for i in range(12):
                    q = []
                    for t in (i / 12, (i + 1) / 12): a = 2.4 + TAU * 1.25 * t; rr = r * (1 - .82 * t); w = .15 * (1 - .4 * t); q.append(((rr - w / 2) * math.cos(a), (rr - w / 2) * math.sin(a), (rr + w / 2) * math.cos(a), (rr + w / 2) * math.sin(a)))
                    z0 = .42 * v
                    for x, rev in ((-.09, 0), (.09, 1)): Q = [(x, y + q[0][0], z0 + q[0][1]), (x, y + q[0][2], z0 + q[0][3]), (x, y + q[1][2], z0 + q[1][3]), (x, y + q[1][0], z0 + q[1][1])]; m.poly(Q if rev else Q[::-1], I[2])
        strand('VfxMistRoll', e, [I[4], I[1], I[0], I[4]], 54, 14, curls)
    mist()

    # ============ VÒNG MÂY xuyên thân (đai quanh trục Y, bán kính 1.0 -> phóng theo thân)
    m = M('VfxCloudHoop'); Rn = 3.0; cy = lambda a, y, o=0.0: np.array([(Rn + o) * math.cos(a), y, (Rn + o) * math.sin(a)])
    def wrap(pts, col, o):                                                           # đa giác trên mặt trụ, hai mặt
        q = [cy(a, y, o) for a, y in pts]; n = np.cross(q[1] - q[0], q[2] - q[0]); out = np.dot(n, q[0] * [1, 0, 1]) > 0; q = q if out else q[::-1]; m.poly(q, col); m.poly([cy(a, y, -o) for a, y in (pts if out else pts[::-1])][::-1], col)
    for w0, col, o in ((.27, W[4], 0), (.16, W[0], .05)):
        for i in range(30): a, b = TAU * i / 30, TAU * (i + 1) / 30; f = lambda x: .16 * math.sin(3 * x); wrap([(a, f(a) - w0), (a, f(a) + w0), (b, f(b) + w0), (b, f(b) - w0)], col, o)
    for k in range(6):
        a0 = TAU * k / 6; sg = 1 if k % 2 else -1; r = .80 if k % 2 else .62; n = 13
        for w0, col, o in ((.40, W[4], .02), (.23, W[1], .07)):
            for i in range(n):
                q = []
                for t in (i / n, (i + 1) / n): a = -math.pi / 2 + TAU * 1.25 * t; rr = r * (1 - .80 * t); h = w0 * (1 - .45 * t) / 2; q.append((a, rr - h, rr + h))
                pt = lambda a, rr: (a0 + rr * math.cos(a) / Rn, sg * (r + .10 + rr * math.sin(a)) + .16 * math.sin(3 * a0)); wrap([pt(q[0][0], q[0][1]), pt(q[0][0], q[0][2]), pt(q[1][0], q[1][2]), pt(q[1][0], q[1][1])], col, o)
    finish(m)

    # ============ LÁ TRE: 10 lá, mỗi lá 1 xương (1 MeshPart)
    BG = tuple(map(hexc, ('#F0FFC2', '#C6EB72', '#7CC24A', '#2F8A55'))); m = M('VfxLeaves'); c = []
    for i in range(10):
        p = P(6.5, TAU * i / 10) + [0, 2.5 * math.sin(i * 2.1), 0]; c.append(p); m.tag = str(i); l, w = 1.05 + .35 * rnd(i, 1), .27
        o = [(-l, 0), (-.35 * l, -w), (.45 * l, -w * .75), (l * 1.15, 0), (.45 * l, w * .75), (-.35 * l, w)]; f = lambda x, z, k: p + [0, 0, 0] + np.array([z * k, x * k * 1.0, abs(z) * .5])
        for sd in (1, -1):
            for k, cols, off in ((1.22, (W[4],) * 2, 0), (.92, (BG[1], BG[2]), .05)):
                A = [f(x, z, k) + [0, 0, off * sd] for x, z in o]; tr = (([A[0], A[1], A[2], A[3]], cols[0]), ([A[0], A[3], A[4], A[5]], cols[1]))
                for q, col in tr:
                    n = np.cross(q[1] - q[0], q[2] - q[0]); m.poly(q if n[2] * sd > 0 else q[::-1], col)
    finish(m, c, lambda p, t: [(int(t), 1)])

    # ============ PHIẾN TINH THỂ: 8 lưỡi băng, mỗi lưỡi 1 xương, mũi hướng -Y
    m = M('VfxBlades'); c = []
    for i in range(8):
        p = P(6.0, TAU * i / 8); c.append(p); b = M('b'); b.tag = str(i); l = 2.0 if i % 2 == 0 else 1.45; w, d = .44, .20; q = [np.array(x) for x in ((w, .35, 0), (0, .2, d), (-w, .35, 0), (0, .2, -d))]; T, U = np.array([0, -l, 0]), np.array([0, l * .62, 0])
        for k in range(4):
            for tr, col in (((T, q[k], q[(k+1) % 4]), (I[0], I[1], I[1], LAV)[k]), ((U, q[(k+1) % 4], q[k]), (I[1], I[2], I[2], I[3])[k])): n = np.cross(tr[1] - tr[0], tr[2] - tr[0]); b.tri(*(tr if np.dot(n, sum(tr) / 3) > 0 else tr[::-1]), col)
        b.hull(.13, I[4]); m.add(b, None, p)
    finish(m, c, lambda p, t: [(int(t), 1)])

    # ============ DẤU CHÂN
    m = M('VfxPawFire')
    for k, (x, y, r, l) in enumerate(((0, .25, .62, 0), (-.72, -.55, .24, .95), (0, -.82, .26, 1.15), (.72, -.55, .24, .95))):
        n = 8; o = [(x + r * math.cos(TAU * j / n), y + r * math.sin(TAU * j / n) - (l if math.sin(TAU * j / n) < -.9 else 0)) for j in range(n)]
        for q, col, z in ((1.35, F[4], 0), (1.0, F[2], .05), (.6, F[0], .10)): m.poly([((a - x) * q + x, (b - y) * q + y, z) for a, b in o], col)
    for x, y, h in ((-.72, -.9, .9), (.05, .2, 1.4), (.72, -.9, .9)): tongue(m, (x, y, 0), (0, .15, 1), (0, -1, 0), h, .26, .5, cols=(F[4], F[2], F[1]), segs=3, ink=.09, gap=.04)
    V.fix_flat(m, .2); finish(m)
    m = M('VfxFrostFlower')
    for k in range(6):
        a = TAU * k / 6; d = np.array([math.cos(a), math.sin(a), 0]); s = np.array([-d[1], d[0], 0])
        for q, col, z in ((1.0, I[4], 0), (.80, I[1], .06)): m.poly([d * .1 + [0, 0, z], d * .8 * q + s * .42 * q + [0, 0, z], d * 1.75 * (.5 + .5 * q) + [0, 0, z], d * .8 * q - s * .42 * q + [0, 0, z]], col)
        a2 = a + TAU / 12; e = np.array([math.cos(a2), math.sin(a2), 0]); s2 = np.array([-e[1], e[0], 0]); b0 = e * .62; tp = e * 1.0 + np.array([0, 0, .95])
        for q in ((b0 + s2 * .2, b0 - s2 * .2, tp), (b0 - s2 * .2, b0 + s2 * .2, tp)): m.poly(q, I[0] if q[0][0] == (b0 + s2 * .2)[0] else I[2])
    m.poly([(.3 * math.cos(TAU * j / 6), .3 * math.sin(TAU * j / 6), .12) for j in range(6)], LAV); V.fix_flat(m, .2); finish(m)

    # ============ VÀNG HUYỀN THOẠI: vành chim Lạc thưa
    m = M('VfxCrown'); band(m, 9.35, 9.62, G[4], 0, 48); band(m, 9.41, 9.56, G[1], .05, 48)
    for i in range(24): a = TAU * i / 24; two(m, [P(9.6, a - .045), P(10.05 if i % 2 else 10.35, a), P(9.6, a + .045)], G[1] if i % 2 else G[0], .02)
    bird = [([(2.05, .10), (.95, .42), (.95, .02)], 0), ([(1.0, .48), (.55, .62), (.38, .25), (.55, -.10), (1.0, 0)], 0), ([(.72, .60), (-.35, 1.30), (.36, .42)], 2), ([(.46, .30), (.50, -.10), (-.25, -.34), (-.95, -.16), (-.75, .24), (-.1, .36)], 1), ([(.12, .30), (-.42, .26), (-1.15, 1.72), (-.62, 1.52)], 0), ([(.05, -.22), (-.45, -.28), (-1.35, -1.52), (-.75, -1.45)], 1), ([(-.85, .12), (-.85, -.12), (-2.05, -.40), (-1.80, .02), (-2.05, .42)], 2)]
    for i in range(6):
        a = TAU * i / 6; r = 11.35
        for pts, k in bird: two(m, [P(r + y * .95, a + x * 1.02 / r) for x, y in pts], G[k], .04)
    finish(m)

    # ============ MESH TRẮNG để nhuộm màu
    w0, w1, w2 = (1, 1, 1), (.80, .80, .80), (.58, .58, .58)
    m = M('VfxPillar'); n = 16; hs = (0, 6, 22, 60); rr = (1.25, 1.0, .92, .55)      # cột sáng, bán kính 1, cao 60
    for j in range(3):
        for i in range(n):
            a, b = TAU * i / n + .10 * j, TAU * (i + 1) / n + .10 * j; c = (w0, w1, w0, w2)[i % 4]; q = [np.array([rr[j] * math.cos(a), rr[j] * math.sin(a), hs[j]]), np.array([rr[j] * math.cos(b), rr[j] * math.sin(b), hs[j]]), np.array([rr[j+1] * math.cos(b + .1), rr[j+1] * math.sin(b + .1), hs[j+1]]), np.array([rr[j+1] * math.cos(a + .1), rr[j+1] * math.sin(a + .1), hs[j+1]])]; m.poly(q, c); m.poly(q[::-1], c)
    finish(m)
    m = M('VfxRays')                                                                # chùm tia sáng toả từ tâm, dài 1
    for i in range(14):
        z = 1 - 2 * (i + .5) / 14; a = i * 2.39996; h = math.sqrt(1 - z * z); d = np.array([h * math.cos(a), h * math.sin(a), z]); t = np.cross(d, [0, 0, 1.0]); t /= np.linalg.norm(t); u = np.cross(d, t); l = .65 + .35 * rnd(i, 2)
        for q, c in ((t, w0), (u, w1)): Q = [d * .06, d * l * .30 + q * .062, d * l * 1.06, d * l * .30 - q * .062]; m.poly(Q, c); m.poly(Q[::-1], c)
    finish(m)
    m = M('VfxDust'); V.cloud(m, ((.30, .25, .30), (.86, .85, .86), w0, (.55, .52, .56))); finish(m)
    m = M('VfxHoop')                                                                # vòng sáng mảnh nằm ngang, bán kính 1
    for r0, r1, z0, z1, c in ((.93, 1.0, .0, .05, w0), (1.0, 1.05, .05, 0, w2)):
        for i in range(40): a, b = TAU * i / 40, TAU * (i + 1) / 40; Q = [(r0 * math.cos(a), r0 * math.sin(a), z0), (r1 * math.cos(a), r1 * math.sin(a), z1), (r1 * math.cos(b), r1 * math.sin(b), z1), (r0 * math.cos(b), r0 * math.sin(b), z0)]; m.poly(Q, c); m.poly(Q[::-1], c)
    finish(m)
    m = M('VfxChip')                                                                # mảnh vỏ trứng cong, viền răng cưa
    o = [(-.5, -.35), (.05, -.55), (.5, -.3), (.42, .2), (.15, .12), (-.05, .5), (-.45, .3)]; f = lambda x, y, k, z: (x * k, y * k, z - .5 * (x * x + y * y) * k)
    for k, c, z in ((1.18, (.25, .20, .26), 0), (1, w0, .05)): m.poly([f(x, y, k, z) for x, y in o], c); m.poly([f(x, y, k, z - .1) for x, y in o][::-1], c if k > 1 else w1)
    finish(m)
    # ============ GAI BĂNG mọc quanh chân
    m = M('VfxSpikes')
    for i in range(14):
        a = TAU * i / 14; r = 9.3 + 1.4 * rnd(i, 4); h = 2.2 + 2.6 * rnd(i, 9); d = np.array([math.cos(a), math.sin(a), 0]); s = np.array([-d[1], d[0], 0]); b = M('b'); B = [d * (r + x) + s * y for x, y in ((-.7, 0), (0, .62), (.7, 0), (0, -.62))]; T = d * (r + h * .45) + np.array([0, 0, h])
        for k in range(4): b.tri(B[k], B[k-1], T, (I[1], I[0], I[2], I[3])[k])
        b.hull(.16, I[4]); m.add(b)
    V.fix_out(m) if hasattr(V, 'fix_out') else None; finish(m)
