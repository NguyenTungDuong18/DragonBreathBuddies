"""Mesh cho hào quang rồng Trưởng thành (linh khí không viền mực, xem khối LINH KHÍ cuối tệp) và vài mesh dùng chung cho tiến hóa, lên rồng, trứng nở. Gọi từ build_vfx.py (dùng lại M, finish, tongue...).
Quy ước: vầng/vòng nằm trong mặt XZ, nhìn về -Y (trong Roblox: mặt XY, nhìn về -Z). Dải dài nằm dọc Y, b1 ở phía đầu rồng (-Y),
bề rộng theo Z. Mesh "trắng" (VfxPillar, VfxRays, VfxChip, VfxShade, VfxHoop...) để nhuộm màu bằng MeshPart.Color."""
import math, numpy as np
TAU = 2 * math.pi
# mesh hào quang kiểu cũ (vầng đặc có viền mực...) không còn dùng: aura_build.py xóa file và dòng VfxMeta
RETIRED = ('VfxAuRainbow', 'VfxAuSigilStorm', 'VfxHaloFire', 'VfxHaloWind', 'VfxHaloIce', 'VfxDrums', 'VfxRibbonMyth', 'VfxMistRoll', 'VfxLeaves', 'VfxBlades', 'VfxPawFire', 'VfxFrostFlower')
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
    # (dải kiểu cũ có viền mực: MomentChoreo/Ascend vẫn dùng qua AuraChoreo.TRAIL, KHÔNG xóa)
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

    # ================================================================== LINH KHÍ MỚI (đội aura): không gộp viền mực
    # Nét khắc ánh sáng mảnh, alpha theo đỉnh để tan dần ở mép. Mọi mesh ở đây dùng độ trong của MeshPart để hiện/tắt
    # (không bao giờ đổi Size). Vầng/trống nằm mặt XZ nhìn về -Y (một mặt, code quay mặt về phía camera).
    sm = lambda x, a, b: (lambda t: t * t * (3 - 2 * t))(min(1.0, max(0.0, (x - a) / (b - a))))
    def fin(m, bones=None, wf=None, alpha=None):
        """như finish() nhưng màu có thể là (r,g,b) / (r,g,b,a) hoặc danh sách màu từng góc; alpha(p, tag) nhân thêm theo đỉnh"""
        raw = np.array(m.v); lo, hi = raw.min(0), raw.max(0); ctr = (lo + hi) / 2
        me = V.bpy.data.meshes.new(m.name); me.from_pydata((raw - ctr).tolist(), [], m.f); me.update()
        ca = me.color_attributes.new('Col', 'FLOAT_COLOR', 'CORNER')
        lin1 = lambda x: x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4
        k = 0
        for f, c in zip(m.f, m.c):
            for j, vi in enumerate(f):
                cc = c[j] if isinstance(c, list) else c
                a = (cc[3] if len(cc) > 3 else 1.0) * (alpha(raw[vi], m.t[vi]) if alpha else 1.0)
                ca.data[k].color = (lin1(cc[0]), lin1(cc[1]), lin1(cc[2]), a); k += 1
        for p in me.polygons: p.use_smooth = True
        me.normals_split_custom_set([(0, 0, 1)] * len(me.loops))
        o = V.bpy.data.objects.new(m.name, me); V.bpy.context.collection.objects.link(o); rig = None
        if bones is not None:
            rest = [np.array(b, float) - ctr for b in bones]; rig = V.make_rig(m.name, rest)
            groups = [o.vertex_groups.new(name=f'b{i+1}') for i in range(len(rest))]
            for i, (p, t) in enumerate(zip(raw, m.t)):
                for b, w in wf(p, t):
                    if w > 1e-3: groups[b].add([i], w, 'ADD')
            o.parent = rig; md = o.modifiers.new('rig', 'ARMATURE'); md.object = rig
        V.meshpack.export([o], m.name, V.OUT, armature=rig)
        sz = hi - lo
        V.META[m.name] = dict(size=(sz[0], sz[2], sz[1]), center=(-ctr[0], ctr[2], ctr[1]), tris=m.tris(), rest=[(-b[0], b[2], b[1]) for b in rest] if bones is not None else None)
        V.BUILT[m.name] = rig or o
        return o
    d3 = lambda p, y=0.0: np.array([p[0], y, p[1]], float)
    pol = lambda r, a: (r * math.cos(a), r * math.sin(a))
    def face(m, pts, col, layer=0):
        """đa giác trong mặt XZ, MỘT mặt nhìn về -Y; layer lớn hơn = gần người xem hơn (tránh z-fight)"""
        q = [d3(p, -0.025 * layer) for p in pts]; n = np.zeros(3)
        for i in range(1, len(q) - 1): n += np.cross(q[i] - q[0], q[i+1] - q[0])
        m.poly(q[::-1] if n[1] > 0 else q, col)
    def stroke(m, pts, w, col, layer=0, closed=False):
        """nét khắc: đường gấp khúc dày w (số hoặc danh sách theo điểm)"""
        n = len(pts); ws = [x * 2.4 for x in (list(w) if isinstance(w, (list, tuple)) else [w] * n)]; Q = [np.array(p, float) for p in pts]; E = []
        for i in range(n):
            a = Q[(i - 1) % n] if (closed or i > 0) else Q[i]; c = Q[(i + 1) % n] if (closed or i < n - 1) else Q[i]
            t = c - a; t = t / max(np.linalg.norm(t), 1e-9); nn = np.array([-t[1], t[0]]); E.append((Q[i] + nn * ws[i] / 2, Q[i] - nn * ws[i] / 2))
        for i in range(n if closed else n - 1):
            j = (i + 1) % n; face(m, [E[i][0], E[i][1], E[j][1], E[j][0]], col, layer)
    def ring(m, r, w, col, layer=0, n=28, a0=0.0, a1=TAU):
        full = abs(a1 - a0 - TAU) < 1e-6
        stroke(m, [pol(r, a0 + (a1 - a0) * i / (n if not full else n)) for i in range(n if full else n + 1)], w, col, layer, closed=full)
    def star(m, n, ri, ro, col, layer=0, a0=math.pi / 2):
        c = (0, 0)
        for i in range(2 * n):
            a, b = a0 + TAU * i / (2 * n), a0 + TAU * (i + 1) / (2 * n); face(m, [c, pol(ri if i % 2 == 0 else ro, a), pol(ri if i % 2 else ro, b)], col, layer)
    def dots(m, r, n, s, col, layer=0, a0=0.0):
        for i in range(n):
            a = a0 + TAU * i / n; c = pol(r, a); d = np.array([math.cos(a), math.sin(a)]); t = np.array([-d[1], d[0]])
            face(m, [c + d * s * 1.3, c + t * s * .9, c - d * s * 1.3, c - t * s * .9], col, layer)
    LAC = [([(2.05, .10), (.95, .42), (.95, .02)], 0), ([(1.0, .48), (.55, .62), (.38, .25), (.55, -.10), (1.0, 0)], 0), ([(.72, .60), (-.35, 1.30), (.36, .42)], 1), ([(.46, .30), (.50, -.10), (-.25, -.34), (-.95, -.16), (-.75, .24), (-.1, .36)], 0), ([(.12, .30), (-.42, .26), (-1.15, 1.72), (-.62, 1.52)], 1), ([(.05, -.22), (-.45, -.28), (-1.35, -1.52), (-.75, -1.45)], 2), ([(-.85, .12), (-.85, -.12), (-2.05, -.40), (-1.80, .02), (-2.05, .42)], 2)]
    def lac(m, r, a, s, cols, layer=0):
        """chim Lạc bay vòng theo chiều kim đồng hồ tại bán kính r, góc a, cỡ s"""
        t = np.array([math.sin(a), -math.cos(a)]); o = np.array(pol(r, a)); rad = np.array([math.cos(a), math.sin(a)])
        for pts, k in LAC: face(m, [o + t * x * s + rad * y * s for x, y in pts], cols[k], layer)

    SR = 5.0                                                                          # bán kính thiết kế của vầng
    def fade_r(p, t): r = math.hypot(p[0], p[2]); return 1 - .88 * sm(r, 3.5, 6.4)       # tan dần ở mép
    def disc_rig(m, rings=(2.3, 4.6), sectors=8, a=None):
        """xương: tâm + 2 vòng x 8 hướng; trọng số nội suy theo bán kính rồi theo góc (tối đa 4 xương/đỉnh)"""
        bones = [(0, 0, 0)] + [(r * math.cos(TAU * k / sectors), 0, r * math.sin(TAU * k / sectors)) for r in rings for k in range(sectors)]
        def wf(p, t):
            r = math.hypot(p[0], p[2]); ang = math.atan2(p[2], p[0]) % TAU; s = ang / TAU * sectors; k = int(s) % sectors; q = s - int(s); out = []
            if r <= rings[0]: rw = [(0, 1 - r / rings[0]), (1, r / rings[0])]
            elif r <= rings[1]: u = (r - rings[0]) / (rings[1] - rings[0]); rw = [(1, 1 - u), (2, u)]
            else: rw = [(2, 1.0)]
            for ri, w in rw:
                if ri == 0: out.append((0, w))
                else: out += [(1 + (ri - 1) * sectors + k, w * (1 - q)), (1 + (ri - 1) * sectors + (k + 1) % sectors, w * q)]
            return out
        return bones, wf

    def sigil(name, kind, tone, birds, spin=1):
        """mặt trống Đông Sơn khắc ánh sáng: sao tâm, đai răng cưa, vòng chấm, chim Lạc, vành lược; riêng từng hệ có hoa văn ngoài"""
        core, light, mid, dark = tone; m = M(name); m.tag = 'd'; lc = (core, light, mid)
        if kind == 'Fire':
            star(m, 14, .52, 1.34, core, 3); ring(m, 1.62, .07, light, 1, 20)
            for i in range(28): a = TAU * i / 28; h = TAU / 56 * .8; face(m, [pol(1.88, a - h), pol(2.52, a), pol(1.88, a + h)], light if i % 2 else mid, 1)
        elif kind == 'Wind':
            for k in range(3):
                pts = [pol(1.34 * (1 - t) ** .85 + .06, TAU * k / 3 + TAU * 1.15 * t) for t in np.linspace(0, 1, 24)]; stroke(m, pts, [.17 * (1 - .75 * t) for t in np.linspace(0, 1, 24)], core, 3)
            ring(m, 1.62, .07, light, 1, 20)
            for i in range(12):
                a = TAU * i / 12; c = np.array(pol(2.18, a)); d = 1 if i % 2 else -1
                pts = [c + .40 * (1 - .78 * t) * np.array([math.cos(a + math.pi + d * TAU * .85 * t + .6), math.sin(a + math.pi + d * TAU * .85 * t + .6)]) for t in np.linspace(0, 1, 9)]
                stroke(m, pts, [.10 * (1 - .6 * t) for t in np.linspace(0, 1, 9)], light if i % 2 else mid, 1)
        elif kind == 'Ice':
            for k in range(6):
                a = TAU * k / 6 + math.pi / 6; d = np.array([math.cos(a), math.sin(a)]); t = np.array([-d[1], d[0]]); stroke(m, [(0, 0), tuple(d * 1.42)], [.16, .05], core, 3)
                for f in (.45, .8): b = d * 1.42 * f; stroke(m, [tuple(b), tuple(b + (d * .5 + t * .42) * (1.1 - f))], [.09, .03], light, 3); stroke(m, [tuple(b), tuple(b + (d * .5 - t * .42) * (1.1 - f))], [.09, .03], light, 3)
            stroke(m, [pol(1.62, TAU * k / 6 + math.pi / 6) for k in range(6)], .07, light, 1, closed=True)
            for i in range(12): a = TAU * i / 12; c = pol(2.2, a); face(m, [pol(1.86, a), pol(2.2, a - .13), pol(2.56, a), pol(2.2, a + .13)], light if i % 2 else mid, 1)
        else:
            star(m, 8, .46, 1.30, core, 3); ring(m, 1.62, .07, light, 1, 20)
            stroke(m, [pol(1.92 if i % 2 else 2.55, TAU * i / 32) for i in range(32)], [.10] * 32, light, 1, closed=True)
        # đai chung từ vòng 2.7 trở ra
        if kind == 'Ice': stroke(m, [pol(2.78, TAU * k / 6 + math.pi / 6) for k in range(6)], .06, mid, 1, closed=True)
        else: ring(m, 2.78, .06, mid, 1, 28)
        dots(m, 3.05, 24 if kind != 'Fire' else 30, .11, light, 2)
        ring(m, 3.36, .05, mid, 1, 28)
        for i in range(birds): lac(m, 3.95, TAU * (i + .5) / birds, .20 * (5 / birds) ** .3, lc, 2)
        ring(m, 4.40, .07, light, 1, 36)
        for i in range(40): a = TAU * i / 40; h = TAU / 80 * .75; face(m, [pol(4.50, a - h), pol(4.98, a), pol(4.50, a + h)], mid, 1)
        if kind == 'Fire':
            for i in range(14):                                                       # lưỡi lửa mảnh cong, chân dính vành, ngọn thon về 0
                a = TAU * i / 14 + .05; Lg = (1.55 if i % 2 == 0 else .95) * (.8 + .4 * rnd(i, 3)); n = 12; dr = 1 if i % 3 else -1
                pts = [pol(4.95 + Lg * t, a + dr * (.30 * t * t + .10 * math.sin(TAU * .8 * t))) for t in np.linspace(0, 1, n)]
                stroke(m, pts, [.16 * (1 - t) ** .9 + .012 for t in np.linspace(0, 1, n)], light if i % 2 else mid, 1)
        elif kind == 'Wind':
            for i in range(8):
                a = TAU * i / 8; pts = [np.array(pol(4.95 + 1.0 * t, a + .26 * t * t * 2)) + .55 * (1 - .8 * t) * np.array([math.cos(a + 1.6 * TAU * t), math.sin(a + 1.6 * TAU * t)]) * t for t in np.linspace(0, 1, 12)]
                stroke(m, pts, [.13 * (1 - .7 * t) for t in np.linspace(0, 1, 12)], light, 1)
        elif kind == 'Ice':
            for i in range(12):                                                       # gai băng mảnh, ngọn thon, chân dính vành
                a = TAU * i / 12; Lg = 1.9 if i % 2 == 0 else 1.1; n = 5
                stroke(m, [pol(4.95 + Lg * t, a) for t in np.linspace(0, 1, n)], [.20 * (1 - t) ** .8 + .012 for t in np.linspace(0, 1, n)], light if i % 2 == 0 else mid, 1)
        else:
            for i in range(8):
                a = TAU * i / 8; r = 4.95; pts = [pol(r, a)]
                for j in range(1, 5): r += .33; a += (.13 if j % 2 else -.13) * (1.2 if j == 2 else 1); pts.append(pol(r, a))
                stroke(m, pts, [.15, .13, .11, .08, .04], light, 1)
        bones, wf = disc_rig(m); fin(m, bones, wf, fade_r)

    for nm, kd, tone, nb in (('VfxAuSigilFire', 'Fire', F[:4], 5), ('VfxAuSigilWind', 'Wind', W[:4], 4), ('VfxAuSigilIce', 'Ice', I[:4], 6)): sigil(nm, kd, tone, nb)

    # ---------------- dải mềm đứng trên thân: dọc trục Y (b1 ở -Y phía đầu), cao theo Z, xương nằm ở chân dải
    def ribbon(name, prof, cols, ea, cn, bones, Ln, thick=.03):
        """prof(s) -> độ cao Z các ranh giới dải màu; cols: màu từng dải; ea(s) -> alpha ở từng ranh giới; hai mặt, KHÔNG viền"""
        m = M(name); m.tag = 'b'; rows = [prof(i / cn) for i in range(cn + 1)]; al = [ea(i / cn) for i in range(cn + 1)]; ys = [Ln * (i / cn - .5) for i in range(cn + 1)]
        for k, c3 in enumerate(cols):
            for i in range(cn):
                q = [(ys[i], rows[i][k], al[i][k]), (ys[i], rows[i][k+1], al[i][k+1]), (ys[i+1], rows[i+1][k+1], al[i+1][k+1]), (ys[i+1], rows[i+1][k], al[i+1][k])]; d = []
                for p in q:
                    if all(abs(p[0] - o[0]) + abs(p[1] - o[1]) > 1e-3 for o in d): d.append(p)
                if len(d) < 3: continue
                for x, rev in ((-thick, 0), (thick, 1)):
                    pts = [np.array([x, p[0], p[1]]) for p in d]; cs = [(*c3, p[2]) for p in d]
                    m.poly(pts if rev else pts[::-1], cs if rev else cs[::-1])
        yb = [Ln * (i / (bones - 1) - .5) for i in range(bones)]
        fin(m, [(0, y, 0) for y in yb], lambda p, t: lerpw(p[1], yb))
    env = lambda s, a=.10, b=.28: min(1, s / a) ** .8 * min(1, (1 - s) / b) ** .8
    def flame(s, n):
        x = s * n; k = int(min(x, n - 1e-6)); q = x - k
        return (.50 + .85 * rnd(k, 3.3)) * np.interp(q, [0, .22, .6, .82, 1], [.18, .45, .85, 1, .0]) * env(s, .05, .2)
    def e_silk(s): w = 2.7 * env(s, .14, .40) * (1 + .16 * math.sin(9 * s)); c = .16 * math.sin(7 * s + 1); return [c - w / 2, c - w * .17, c + w * .17, c + w / 2]
    def mist(n):
        def e(s):
            v = env(s, .10, .22); b = abs(math.sin(math.pi * s * n)) ** .55 * (1 + .45 * rnd(int(min(s, .999) * n), 7)); h = (.5 + 2.6 * b) * v; return [0, h * .35, h * .7, h]
        return e
    def zig(n, amp, wd):
        def e(s):
            x = s * n; k = int(min(x, n - 1e-6)); q = x - k; zz = lambda j: (.5 if j % 2 else -.5) * amp * (.65 + .7 * rnd(j, 2.2)); c = (zz(k) + (zz(k + 1) - zz(k)) * q) * env(s, .06, .2); w = wd * env(s, .08, .25); return [c - w, c - w * .35, c + w * .35, c + w]
        return e
    ev = lambda s, a, b: env(s, a, b) ** .5
    # dải dài chạy sau yên (34 stud, 14 xương) và bản NGẮN cho gáy (8 stud, 8 xương): cùng hoa văn, nhịp dày hơn để khỏi bị nén thành hình thoi
    for suf, Ln, nb, cn, k in (('', 34.0, 14, 1.0, 1.0), ('S', 8.0, 8, .4, .25)):
        c_ = lambda x: max(10, int(x * cn))
        ribbon('VfxAuFlame' + suf, lambda s: (lambda h: [0, .13, .13 + h * .45, h + .13])(.16 + flame(s, max(3, int(13 * k))) * 2.6), [F[1], F[2], F[3]], lambda s: [.0, .85 * ev(s, .06, .22), .9 * ev(s, .06, .22), 0], c_(44), nb, Ln)
        ribbon('VfxAuSilk' + suf, e_silk, [W[2], W[0], W[2]], lambda s: [0, .62 * ev(s, .10, .35), .62 * ev(s, .10, .35), 0], c_(40), nb, Ln)
        ribbon('VfxAuMist' + suf, mist(max(2, int(9 * k))), [I[1], I[0], I[1]], lambda s: [.25 * ev(s, .1, .22), .7 * ev(s, .1, .22), .55 * ev(s, .1, .22), 0], c_(54), nb, Ln)
        ribbon('VfxAuZig' + suf, zig(max(6, int(26 * k)), 1.15, .22), [S[1], S[0], S[1]], lambda s: [0, .9 * ev(s, .08, .25), .9 * ev(s, .08, .25), 0], c_(36), nb, Ln)
    ribbon('VfxAuArc', zig(8, 1.4, .55), [S[1], S[0], S[1]], lambda s: [0, 1.0 * ev(s, .1, .25), 1.0 * ev(s, .1, .25), 0], 24, 10, 10.0)
    def e_tongue(s): w = .52 * math.sin(math.pi * min(1, s * .99) ** .45) ** .8 * (1 - .35 * s); c = .9 * s ** 2.2; return [c - w, c - w * .35, c + w * .35, c + w]
    ribbon('VfxAuTongue', e_tongue, [F[2], F[1], F[2]], lambda s: [0, .9 * (1 - s) ** .35, .9 * (1 - s) ** .35, 0], 14, 5, 4.2)

    # ---------------- lá tre, phiến băng, chim Lạc bay, trống Thần Sét
    BG = tuple(map(hexc, ('#F0FFC2', '#C6EB72', '#7CC24A', '#2F8A55')))
    m = M('VfxAuLeaf'); lb = []
    for i in range(6):
        c = np.array([i * 2.0, 0, 0]); lb.append(c); m.tag = str(i); l = (1.35 + .4 * rnd(i, 1))
        for sd, col in ((1, BG[1]), (-1, BG[2])):
            q = [(0, .50), (.24 * sd, .15), (.22 * sd, -.30), (0, -.62)]; P3 = [c + np.array([x * l, y * l, abs(x) * l * .7]) for x, y in q]
            m.poly(P3, [(*col, .85)] * 4); m.poly(P3[::-1], [(*col, .85)] * 4)
    fin(m, lb, lambda p, t: [(int(t), 1)])
    m = M('VfxAuShard'); sb = []
    for i in range(5):
        c = np.array([i * 2.0, 0, 0]); sb.append(c); m.tag = str(i); L2 = 1.5 + .5 * rnd(i, 5); w = .30 + .08 * rnd(i, 6); T, U = c + [0, -L2 * 1.05, 0], c + [0, L2 * .62, 0]; E = [c + [w, 0, 0], c + [0, 0, w * .62], c + [-w, 0, 0], c + [0, 0, -w * .62]]
        for k in range(4):
            for tri_, col in (((T, E[k], E[(k + 1) % 4]), (I[0], I[1], I[1], LAV)[k]), ((U, E[(k + 1) % 4], E[k]), (I[1], I[2], I[2], I[1])[k])):
                nrm = np.cross(tri_[1] - tri_[0], tri_[2] - tri_[0]); cen = sum(tri_) / 3 - c; m.poly(tri_ if np.dot(nrm, cen) > 0 else tri_[::-1], [(*col, .9)] * 3)
    fin(m, sb, lambda p, t: [(int(t), 1)])
    # chim Lạc Đông Sơn thanh mảnh: mỏ dài, mào, đuôi dài xoè 5 lông, mỗi cánh 5 lông tách; sải ~4,8 stud, mũi bay về -Y
    m = M('VfxAuBird'); m.tag = 'b'; GC, GL, GM = (1.0, .78, .22), (1.0, .88, .42), (.95, .60, .08)   # vàng ấm đậm, không trắng để khỏi lẫn vào nền sáng
    def flat(pts, col, a=1.0): P3 = [np.array(p, float) * 1.07 for p in pts]; m.poly(P3, [(*col, a)] * len(P3)); m.poly(P3[::-1], [(*col, a)] * len(P3))
    flat([(0, -1.55, 0), (.05, -1.0, 0), (-.05, -1.0, 0)], GM)                                   # mỏ dài
    flat([(.05, -1.0, 0), (.13, -.8, 0), (.17, -.2, 0), (.12, .5, 0), (.07, .8, 0), (-.07, .8, 0), (-.12, .5, 0), (-.17, -.2, 0), (-.13, -.8, 0), (-.05, -1.0, 0)], GC)
    for dx in (-.16, 0, .16): flat([(dx * .3 - .035, -.85, 0), (dx * .3 + .035, -.85, 0), (dx, -.25, .55)], GL)   # mào ba lông
    for j, a_ in enumerate((-.52, -.26, 0, .26, .52)):                                           # đuôi xoè
        L = 2.0 if j == 2 else (1.75 if j in (1, 3) else 1.4); tip = (math.sin(a_) * L, .75 + math.cos(a_) * L, 0)
        flat([(-.045 + math.sin(a_) * .05, .75, 0), (.045 + math.sin(a_) * .05, .75, 0), tip], GL if j % 2 == 0 else GM)
    for sd, tg in ((1, 'R'), (-1, 'L')):
        m.tag = 'i' + tg
        flat([(.15 * sd, -.30, 0), (1.15 * sd, -.12, .02), (1.35 * sd, .22, .02), (.15 * sd, .40, 0)], GL)   # lông phủ gốc cánh
        for j, (th, L) in enumerate(((.0, 2.1), (.12, 1.75), (.24, 1.4), (.36, 1.1), (.48, .85))):       # 5 lông cánh tách, gốc dọc mép sau cánh
            c, s_ = math.cos(th), math.sin(th); root = np.array([(.2 + .30 * j) * sd, -.15 + .12 * j, 0]); d = np.array([c * sd, s_, 0]); nrm = np.array([-s_ * sd, c, 0]) * .075
            flat([root - nrm, root + nrm, root + d * L + [0, 0, .12]], GC if j % 2 == 0 else GL)
    m.tag = 'b'
    def wf_bird(p, t):
        k = sm(abs(p[0]), .30, 1.9)
        if t == 'iR': return [(1, 1 - k), (2, k)]
        if t == 'iL': return [(3, 1 - k), (4, k)]
        return [(0, 1)]
    fin(m, [(0, 0, 0), (.20, 0, 0), (1.4, .10, .04), (-.20, 0, 0), (-1.4, .10, .04)], wf_bird)
    # bảy trống Thần Sét nhỏ, mỗi trống một xương; mặt trống nhìn về -Y, thành trống lùi ra sau
    m = M('VfxAuDrums'); dc = []
    ang = [math.pi / 2 + (i - 3) * .52 for i in range(7)]
    for i in range(7):
        c = pol(5.4, ang[i]); dc.append(np.array([c[0], 0, c[1]])); m.tag = f't{i}'; dsc = .8
        def at_(r, a, off=(0, 0)): return (c[0] + off[0] + r * math.cos(a), c[1] + off[1] + r * math.sin(a))
        ring_ = lambda r0, r1, col, lay, n=12: [face(m, [at_(r0, TAU * k / n), at_(r1, TAU * k / n), at_(r1, TAU * (k + 1) / n), at_(r0, TAU * (k + 1) / n)], col, lay) for k in range(n)]
        ring_(.86 * dsc, 1.0 * dsc, S[1], 1); ring_(.54 * dsc, .62 * dsc, S[2], 1)
        for k in range(8): a = TAU * k / 8 + .2; h = .22; face(m, [at_(.14 * dsc, a - h), at_(.52 * dsc, a), at_(.14 * dsc, a + h)], S[0], 2)
        for k in range(12):
            a0, a1 = TAU * k / 12, TAU * (k + 1) / 12; p = [d3(at_(dsc, a0)), d3(at_(dsc, a1)), d3(at_(.84 * dsc, a1), .45), d3(at_(.84 * dsc, a0), .45)]
            cen = sum(p) / 4 - d3(c); nn = np.cross(p[1] - p[0], p[2] - p[0]); m.poly(p if np.dot(nn, cen) > 0 else p[::-1], [(*S[3], .9)] * 4)
    fin(m, dc, lambda p, t: [(int(t[1:]), 1)])
