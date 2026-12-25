"""Dựng toàn bộ mesh hiệu ứng (Lốc Lửa + hơi thở) -> src/shared/MeshData/Vfx*.luau + VfxMeshes.blend
Chạy: python3 art/vfx/build_vfx.py
Quy ước: mọi mesh có hộp bao cân tâm (0,0,0) nên tâm MeshPart = gốc mesh; độ lệch thật nằm trong
VfxMeta (đơn vị stud, trục Roblox). Mọi pháp tuyến hướng lên -> tô phẳng kiểu anime.
Mesh có xương: mọi xương b1..bn là con trực tiếp của "root" (cây phẳng), Choreo.luau tính thẳng vị trí từng xương
mỗi khung hình; "rest" trong VfxMeta là vị trí nghỉ so với tâm mesh.
"""
import sys, os, math
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
sys.path.insert(0, os.path.join(ROOT, 'art', 'lib')); sys.path.insert(0, os.path.join(ROOT, 'art', 'vfx'))
import bpy, numpy as np
import meshpack
OUT = os.path.join(ROOT, 'src', 'shared', 'MeshData')
TAU = 2 * math.pi
H = 40.0                      # chiều cao lốc

def hexc(h):
    h = h.lstrip('#'); return tuple(int(h[i:i+2], 16) / 255 for i in (0, 2, 4))
F_CORE, F_LIGHT, F_MID, F_DARK, F_INK = map(hexc, ('#FFF1B8', '#FFC23D', '#FF7A2F', '#D93A2B', '#4A1420'))
W_CORE, W_LIGHT, W_MID, W_DARK, W_INK = map(hexc, ('#F4FFFB', '#A9F5DC', '#4FD8B8', '#1E9C94', '#0F3D46'))
F_DEEP = hexc('#8E2028')      # mặt trong phễu
PETAL, PETAL_D = hexc('#FFC9B0'), hexc('#FF8E6E')
def rnd(*k):                  # nhiễu tất định 0..1
    x = 0.0
    for i, v in enumerate(k): x += v * (12.9898 + 65.137 * i)
    x = math.sin(x + 3.1) * 43758.5453; return x - math.floor(x)

class M:
    def __init__(s, name): s.name = name; s.v = []; s.f = []; s.c = []; s.t = []; s.tag = ''
    def tri(s, a, b, c, col): s.poly((a, b, c), col)
    def poly(s, pts, col):
        i = len(s.v); s.v += [tuple(map(float, p)) for p in pts]; s.t += [s.tag] * len(pts); s.f.append(tuple(range(i, i + len(pts)))); s.c.append(col)
    def strip(s, A, B, col, flip=False):
        """dải giữa hai đường gấp khúc; bỏ tứ giác suy biến"""
        for i in range(len(A) - 1):
            p = []
            for x in (A[i], A[i+1], B[i+1], B[i]):
                if not any(np.linalg.norm(np.subtract(x, y)) < 1e-3 for y in p): p.append(x)
            if len(p) < 3: continue
            if flip: p = p[::-1]
            s.tri(p[0], p[1], p[2], col)
            if len(p) == 4: s.tri(p[0], p[2], p[3], col)
    def add(s, o, mat=None, off=(0, 0, 0)):
        for f, c in zip(o.f, o.c):
            P = [np.array(o.v[i]) for i in f]
            if mat is not None: P = [mat @ p for p in P]
            keep = s.tag; s.tag = o.t[f[0]] or keep; s.poly([p + np.array(off) for p in P], c); s.tag = keep
    def hull(s, t, col):
        """viền mực: vỏ lật mặt, nở ra t"""
        V = np.array(s.v); key = np.round(V, 3); _, inv = np.unique(key, axis=0, return_inverse=True); inv = inv.reshape(-1)
        N = np.zeros((inv.max() + 1, 3))
        for f in s.f:
            a, b, c = V[f[0]], V[f[1]], V[f[2]]; n = np.cross(b - a, c - a); l = np.linalg.norm(n)
            if l < 1e-9: continue
            for i in f: N[inv[i]] += n / l
        N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
        keep = s.tag
        for f in list(s.f): s.tag = s.t[f[0]]; s.poly([V[i] + N[inv[i]] * t for i in f][::-1], col)
        s.tag = keep
    def tris(s): return sum(len(f) - 2 for f in s.f)

BUILT = {}; META = {}
def make_rig(name, rest):
    """khung xương phẳng: root ở gốc, b1..bn là con của root"""
    ad = bpy.data.armatures.new(name + 'Rig'); ao = bpy.data.objects.new(name + 'Rig', ad); bpy.context.collection.objects.link(ao)
    bpy.context.view_layer.objects.active = ao; bpy.ops.object.mode_set(mode='EDIT')
    root = ad.edit_bones.new('root'); root.head = (0, 0, 0); root.tail = (0, 0, .5)
    for i, p in enumerate(rest):
        b = ad.edit_bones.new(f'b{i+1}'); b.head = tuple(p); b.tail = (p[0], p[1], p[2] + .5); b.parent = root
    bpy.ops.object.mode_set(mode='OBJECT'); return ao
def finish(m, bones=None, wf=None):
    """bones: vị trí nghỉ (trục Blender); wf(p, tag) -> [(số thứ tự xương từ 0, trọng số)]"""
    raw = np.array(m.v); lo, hi = raw.min(0), raw.max(0); ctr = (lo + hi) / 2; V = raw - ctr
    me = bpy.data.meshes.new(m.name); me.from_pydata(V.tolist(), [], m.f); me.update()
    ca = me.color_attributes.new('Col', 'FLOAT_COLOR', 'CORNER')
    lin = lambda c: tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c) + (1.0,)
    k = 0
    for f, c in zip(m.f, m.c):
        L = lin(c)
        for _ in f: ca.data[k].color = L; k += 1
    for p in me.polygons: p.use_smooth = True
    me.normals_split_custom_set([(0, 0, 1)] * len(me.loops))
    o = bpy.data.objects.new(m.name, me); bpy.context.collection.objects.link(o); rig = None
    if bones is not None:
        rest = [np.array(b, float) - ctr for b in bones]; rig = make_rig(m.name, rest)
        groups = [o.vertex_groups.new(name=f'b{i+1}') for i in range(len(rest))]
        for i, (p, t) in enumerate(zip(raw, m.t)):
            for b, w in wf(p, t):
                if w > 1e-3: groups[b].add([i], w, 'ADD')
        o.parent = rig; md = o.modifiers.new('rig', 'ARMATURE'); md.object = rig
    meshpack.export([o], m.name, OUT, armature=rig)
    sz = hi - lo
    META[m.name] = dict(size=(sz[0], sz[2], sz[1]), center=(-ctr[0], ctr[2], ctr[1]), tris=m.tris(), rest=[(-b[0], b[2], b[1]) for b in rest] if bones is not None else None)
    BUILT[m.name] = rig or o
    return o
def lerpw(x, xs):
    """trọng số tuyến tính giữa hai mốc kề nhau trên dãy tăng dần xs"""
    if x <= xs[0]: return [(0, 1.0)]
    for i in range(len(xs) - 1):
        if x <= xs[i+1]: q = (x - xs[i]) / (xs[i+1] - xs[i]); return [(i, 1 - q), (i + 1, q)]
    return [(len(xs) - 1, 1.0)]

# ---------------------------------------------------------------- phễu
def R(z):
    h = max(0.0, min(1.12, z / H)); return 2.5 + 10.2 * h ** 1.55 + 2.6 * math.exp(-h * 13)
def cyl(r, th, z): return np.array([r * math.cos(th), r * math.sin(th), z])
SWOOSH_R, SWOOSH_COLS = 8.0, 6

def swoosh(name, span, W, licks, amp, seed, cols, inner, ink):
    """một dải lửa lưỡi liềm quấn quanh trụ bán kính 8 (tư thế nghỉ). 6 cột x 2 hàng xương: hàng dưới giữ mép gọn,
    hàng trên cầm các ngọn lửa nên ngọn quất trễ được. Bề rộng, bán kính, độ dài đều do xương quyết định."""
    m = M(name)
    xs = (0.0, .30, .55, .72, .88); hs = (0.0, .24, .62, 1.0, .34); sw = (0.0, 0.0, -.03, -.16, 0.0); S = []
    for k in range(licks):
        a = .55 + .75 * rnd(seed, k, 1.7)
        for x, h, d in zip(xs, hs, sw): S.append(((k + x) / licks, h * a, d * a / licks))
    S.append((1.0, 0.0, 0.0)); nb = len(cols) + 1; rows = [[] for _ in range(nb)]
    fr = {5: (0, 0, .40, .84, 1.0), 6: (0, 0, .24, .58, .88, 1.0)}[nb]; fl = {5: (0, 0, .30, .80, 1.0), 6: (0, 0, .16, .46, .84, 1.0)}[nb]
    for s, h, d in S:
        t = math.sin(math.pi * s ** 1.55) ** .8 if 0 < s < 1 else 0.0
        w = W * t; lk = amp * h * t ** .7; notch = .10 * W * t * math.sin(s * 9 + seed); tk = ink * min(1.0, t * 1.6)
        for b in range(nb):
            v = fr[b] * w + fl[b] * lk
            if b == 0: v = -tk
            if b == nb - 2: v = min(v, w + lk - tk * 1.2)
            rows[b].append(cyl(SWOOSH_R, span * (s + d * fl[b] * (1 if t > 0 else 0)), -.45 * w + notch * (1 - fr[b]) + v))
    for b in range(nb - 1): m.strip(rows[b], rows[b+1], cols[b])
    m.strip(*[[q * np.array([.985, .985, 1]) for q in Z] for Z in (rows[0], rows[-1])], inner, True)
    lo, hi = -.5 * W - ink, .55 * W + amp * 1.15; C = SWOOSH_COLS; ths = [span * c / (C - 1) for c in range(C)]
    bones = [cyl(SWOOSH_R, th, z) for th in ths for z in (lo, hi)]
    def wf(p, tag):
        th = math.atan2(p[1], p[0]) % TAU
        if th > TAU - .4: th -= TAU
        q = min(1, max(0, (p[2] - lo) / (hi - lo)))
        return [(c * 2 + k, w * u) for c, w in lerpw(th, ths) for k, u in ((0, 1 - q), (1, q))]
    finish(m, bones, wf)

C_OUT = [F_INK, F_MID, F_DARK, F_INK]
C_MID = [F_INK, F_LIGHT, F_MID, F_DARK, F_INK]
CORE_LV, CORE_RING = 6, 5

def build_funnel():
    swoosh('VfxSwooshA', 3.8, 5.0, 5, 4.0, 13, C_MID, F_DEEP, .36); swoosh('VfxSwooshB', 3.8, 5.0, 4, 4.4, 27, C_MID, F_DEEP, .36)
    swoosh('VfxSwooshC', 2.8, 3.5, 4, 5.0, 33, C_OUT, F_DEEP, .40)
    m = M('VfxCore'); n = 15; J = 10; rows = []                 # lõi kín sáng rực: cột lửa vặn xoắn, viền trên răng cưa
    for j in range(J + 1):
        h = j / J; z = 35.5 * h
        rows.append([cyl(.73 * R(z) + .45 * math.sin((i % n) * 2.1 + j * .9) * h, TAU * i / n + TAU * .85 * h, z + (rnd(i % n, 0, 2) * 5 - 1.5 if j == J and i % 2 else 0)) for i in range(n + 1)])
    pat = [F_CORE, F_CORE, F_LIGHT, F_MID, F_LIGHT]
    for j in range(J):
        for i in range(n):
            c = pat[i % 5]
            if j < 2 and c != F_CORE: c = F_LIGHT
            if j >= J - 2: c = {F_CORE: F_LIGHT, F_LIGHT: F_MID, F_MID: F_DARK}[c]
            m.strip(rows[j][i:i+2], rows[j+1][i:i+2], c)
            if j >= J - 3: m.strip(rows[j][i:i+2], rows[j+1][i:i+2], F_DARK if j < J - 1 else F_DEEP, True)
    zs = [35.5 * j / (CORE_LV - 1) for j in range(CORE_LV)]; bones = [cyl(.73 * R(z), TAU * k / CORE_RING, z) for z in zs for k in range(CORE_RING)]
    def wf(p, tag):
        a = (math.atan2(p[1], p[0]) % TAU) / TAU * CORE_RING; k = int(a); q = a - k
        return [(j * CORE_RING + kk % CORE_RING, w * u) for j, w in lerpw(p[2], zs) for kk, u in ((k, 1 - q), (k + 1, q))]
    finish(m, bones, wf)
    m = M('VfxArc'); A = []; B = []; L = 8.0                   # vệt tốc độ mảnh, xương xếp dọc -Y
    for j in range(9):
        t = j / 8; h = .42 * math.sin(math.pi * min(1, t ** .7)); A.append((0, L * (t - .5), -h)); B.append((0, L * (t - .5), h))
    m.strip(A, B, F_LIGHT); m.strip([(-.02, *q[1:]) for q in A], [(-.02, *q[1:]) for q in B], F_CORE, True); chain(m, 5, -L / 2, L / 2)
def chain(m, n, y0, y1, extra=None, tagw=None):
    """dãy xương thẳng dọc trục Y: b1 ở đầu bay (-Y), bn ở đuôi"""
    ys = [y0 + (y1 - y0) * i / (n - 1) for i in range(n)]
    finish(m, [(0, y, 0) for y in ys] + (extra or []), lambda p, t: (tagw(p, t) if tagw and tagw(p, t) else lerpw(p[1], ys)))

# ---------------------------------------------------------------- lửa rời (lá lửa phẳng nhiều lớp)
def frame(d, up):
    d = np.array(d, float); d /= np.linalg.norm(d); up = np.array(up, float)
    s = np.cross(d, up); s /= max(np.linalg.norm(s), 1e-9); return d, s, np.cross(s, d)
def tongue(m, base, d, n, L, w, curl=.5, cols=(F_INK, F_DARK, F_MID, F_LIGHT), segs=5, ink=.22, gap=.13, wave=0.0):
    """lưỡi lửa 2 mặt: d = hướng, n = pháp tuyến mặt lá, curl = móc sang ngang ở ngọn"""
    base = np.array(base, float); d, s, n = frame(d, n)
    def leaf(k, start, lyr, side):
        A = []; B = []
        for i in range(segs + 1):
            t = i / segs; y = start + (L * k - start) * t
            hw = w * (math.sin(math.pi * min(1, .16 + .84 * t) ** .75) ** .9 if t < 1 else 0)
            hw = max(0, hw * (k - (1 - k) * .15)) if lyr else hw + (ink if t < 1 else 0)
            yy = y / L; off = curl * L * .38 * yy ** 2.2 + wave * math.sin(yy * 5.5) * w
            c = base + d * (y + (ink * 2 if (lyr == 0 and t == 1) else 0) - (ink if lyr == 0 and t == 0 else 0)) + s * off + n * side * (gap * lyr + .03)
            A.append(c - s * hw); B.append(c + s * hw)
        m.strip(A, B, cols[lyr], side > 0)
    for l, k in enumerate([1.0, .97, .72, .45][:len(cols)]):
        for side in (1, -1): leaf(k, 0 if l < 2 else L * .04 * l, l, side)

def teardrop(name, cols, ink, bend, seed, scale=1.0):
    """giọt lửa mập 3D, ngọn móc cong, vạch màu răng cưa; mũi tròn bay về -Y, ngọn kéo sau"""
    m = M(name); n = 8
    prof = [(-1.0, 0), (-.78, .52), (-.30, .82), (.25, .74), (.85, .42), (1.55, .16), (2.2, 0)]
    rings = []
    for j, (y, r) in enumerate(prof):
        ring_ = []
        for i in range(n):
            a = TAU * (i + (j % 2) * .5) / n; jag = (.20 if i % 2 else -.20) * (1 if 1 < j < 5 else 0); t = max(0, (y + .2) / 2.4)
            ring_.append(np.array([r * math.cos(a) + bend * t ** 2, y + jag, r * math.sin(a) + .35 * t ** 2 + .12 * math.sin(seed + a * 2) * r]) * scale)
        rings.append(ring_)
    for j in range(len(prof) - 1):
        yc = (prof[j][0] + prof[j+1][0]) / 2; t = max(0, (yc + .2) / 2.4); ctr = np.array([bend * t * t, yc, .35 * t * t]) * scale
        for i in range(n):
            a, b = rings[j][i], rings[j][(i+1) % n]; k = i if j % 2 == 0 else i + 1
            c, d = rings[j+1][k % n], rings[j+1][(k+1) % n]
            T = [(a, b, c), (b, d, c)]
            for q in T:
                if min(np.linalg.norm(q[0]-q[1]), np.linalg.norm(q[1]-q[2]), np.linalg.norm(q[0]-q[2])) < 1e-4: continue
                nn = np.cross(q[1] - q[0], q[2] - q[0]); g = sum(q) / 3 - ctr
                m.tri(*(q if np.dot(nn, g) > 0 else q[::-1]), cols[j])
    m.hull(.13 * scale, ink); return m

# ---------------------------------------------------------------- mây cuộn + dải gió
def spiral2d(turns, r0, r1, n, a0):
    return [np.array([math.cos(a0 + TAU * turns * i / n), math.sin(a0 + TAU * turns * i / n)]) * (r0 + (r1 - r0) * i / n) for i in range(n + 1)]
def ribbon2d(m, path, wid, col, y, sgn=1):
    A = []; B = []
    for i, p in enumerate(path):
        d = path[min(len(path)-1, i+1)] - path[max(0, i-1)]; d = d / max(np.linalg.norm(d), 1e-9); nn = np.array([-d[1], d[0]]); w = wid(i / (len(path) - 1)) / 2
        A.append((p[0] - nn[0]*w, y, p[1] - nn[1]*w)); B.append((p[0] + nn[0]*w, y, p[1] + nn[1]*w))
    m.strip(A, B, col, sgn < 0)
def disc(m, c, r, y, col, n=12, sgn=1):
    pts = [(c[0] + r * math.cos(TAU*i/n), y, c[1] + r * math.sin(TAU*i/n)) for i in range(n)]
    m.poly(pts if sgn > 0 else pts[::-1], col)
def cloud(m, pal=(W_INK, W_LIGHT, W_CORE, W_DARK)):
    """mây cuộn kiểu hoạ tiết Á Đông, mặt phẳng XZ, một mặt (luôn quay về camera)"""
    L = [((-2.0, .75), 1.0), ((0, 1.25), 1.55), ((2.1, .8), 1.1), ((-3.4, .35), .55), ((3.6, .4), .6)]
    for sgn in (1,):
        for c, r in L: disc(m, c, r + .20, 0, pal[0], 11, sgn)
        for c, r in L: disc(m, c, r, -.10 * sgn, pal[1], 11, sgn)
        for c, r in L[:3]: disc(m, (c[0] - .12 * r, c[1] + .14 * r), r * .74, -.20 * sgn, pal[2], 10, sgn)
        for (c, r), a in zip(L[:3], (2.6, 1.2, .4)):
            ribbon2d(m, [np.array(c) + q for q in spiral2d(1.3, r * .82, r * .12, 11, a)], lambda t: .26 * (1 - t * .45) * min(1, r), pal[3], -.30 * sgn, sgn)

def curl_tail(P, NR, W_, r0, turns, K, w1):
    """nối thêm xoắn ốc (mây cuộn) vào đầu một dải"""
    t = P[-1] - P[-2]; t /= np.linalg.norm(t); n = NR[-1]; up = np.cross(n, t); up /= np.linalg.norm(up); e = P[-1].copy(); w0 = W_[-1]
    for i in range(1, K + 1):
        q = i / K; a = -math.pi / 2 + TAU * turns * q; r = r0 * (1 - .80 * q)
        P.append(e + up * r0 + (t * math.cos(a) + up * math.sin(a)) * r + n * .25 * q); NR.append(n); W_.append(w0 * (1 - (1 - w1) * q))
def ribbon_bands(m, P, NR, W_, fr, cols, back):
    rows = [[] for _ in fr]
    for i, p in enumerate(P):
        d = P[min(i+1, len(P)-1)] - P[max(i-1, 0)]; d /= np.linalg.norm(d); u = np.cross(NR[i], d); u /= max(np.linalg.norm(u), 1e-9)
        for k, x in enumerate(fr): rows[k].append(p + u * x * W_[i])
    for k in range(len(cols)):
        m.strip(rows[k], rows[k+1], cols[k])
        if back == 'same': m.strip(*[[p - n * .04 for p, n in zip(q, NR)] for q in (rows[k], rows[k+1])], cols[k], True)
    if back == 'dark': m.strip(*[[p - n * .06 for p, n in zip(q, NR)] for q in (rows[0], rows[-1])], W_DARK, True)

WIND_R, WIND_SPAN, WIND_N = 10.0, 3.2, 8
def build_wind():
    m = M('VfxWind'); P = []; NR = []; W_ = []; segs = 14          # dải gió quấn quanh trụ, 8 xương dọc + 1 xương cuộn đầu
    for j in range(segs + 1):
        s = j / segs; th = WIND_SPAN * s; P.append(cyl(WIND_R, th, 0)); NR.append(np.array([math.cos(th), math.sin(th), 0])); W_.append(1.75 * min(1, s * 2.2) ** .8)
    e = P[-1].copy(); curl_tail(P, NR, W_, 1.7, 1.3, 13, .45)
    ribbon_bands(m, P, NR, W_, (-.5, -.36, .08, .36, .5), (W_INK, W_LIGHT, W_MID, W_INK), 'dark')
    ths = [WIND_SPAN * k / (WIND_N - 1) for k in range(WIND_N)]; cn = NR[segs]; ct = np.array([-cn[1], cn[0], 0])
    def wf(p, t):
        th = math.atan2(p[1], p[0]) % TAU
        if abs(p[2]) > .90 or np.dot(p - e, ct) > .02: return [(WIND_N, 1)]
        return lerpw(0 if th > 5 else th, ths)
    finish(m, [cyl(WIND_R, th, 0) for th in ths] + [e], wf)
    m = M('VfxCloud'); cloud(m); finish(m)

# ---------------------------------------------------------------- gốc lốc, va đập, vết nứt
def build_base():
    m = M('VfxBase'); n = 9; bones = []; hs = (0.0, 3.0, 6.2)    # 9 lưỡi lửa quanh chân, mỗi lưỡi 3 xương: gốc, giữa, ngọn
    for i in range(n):
        a = TAU * i / n; r = np.array([math.cos(a), math.sin(a), 0]); m.tag = str(i)
        tongue(m, r * 4.6 + np.array([0, 0, -.3]), (0, 0, 1), r, 6.2, 1.45, -.45, cols=(F_INK, F_DARK, F_LIGHT), segs=5)
        bones += [r * 4.6 + np.array([0, 0, h]) for h in hs]
    finish(m, bones, lambda p, t: [(int(t) * 3 + k, w) for k, w in lerpw(p[2], hs)])
    m = M('VfxLick')                                           # lưỡi lửa bong ra: đầu tròn bay trước (-Y), ngọn kéo sau
    tongue(m, (0, -2.4, 0), (0, 1, 0), (1, 0, 0), 5.0, .95, .35, cols=(F_INK, F_MID, F_LIGHT), segs=5, ink=.2); chain(m, 4, -2.2, 2.6)
    m = M('VfxHit')
    for i, (x, L) in enumerate(((-1.5, 3.4), (-.75, 5.2), (.1, 7.2), (.95, 4.8), (1.6, 3.0))):
        tongue(m, (x, .1 * i, -.2), (x * .55, 0, 1), (0, -1, 0), L, 1.0 + .06 * L, .45 * (1 if x > 0 else -1), segs=3, cols=(F_INK, F_MID, F_LIGHT))
    finish(m)
    m = M('VfxCrack')                                          # vết nứt sáng nằm trên đất, chạy theo -Y từ gốc (0,0)
    main = [(0, 0), (.7, -1.6), (-.4, -2.9), (.8, -4.6), (.1, -6.0), (1.0, -7.8), (.5, -9.4)]
    br = [[(.8, -4.6), (2.2, -5.3), (2.6, -6.6), (3.6, -7.4)], [(-.4, -2.9), (-1.8, -3.6), (-2.1, -4.9)], [(.1, -6.0), (-1.2, -6.9), (-1.3, -8.0)]]
    for path, w in [(main, 1.0)] + [(b, .62) for b in br]:
        p = [np.array(q) for q in path]
        for col, k, z in ((F_INK, 1.75, 0), (F_MID, 1.05, .07), (F_CORE, .48, .14)):
            A = []; B = []
            for i, q in enumerate(p):
                d = p[min(i+1, len(p)-1)] - p[max(i-1, 0)]; d /= np.linalg.norm(d); nn = np.array([-d[1], d[0]]); tt = i / (len(p) - 1)
                hw = w * k * .5 * (1 - tt) ** .7 if tt < 1 else 0
                if i == 0 and w == 1: hw *= .5
                A.append((*(q - nn * hw), z)); B.append((*(q + nn * hw), z))
            m.strip(A, B, col, True)
    fix_up(m); finish(m)
    m = M('VfxSpeed')                                          # đường tốc độ hút vào: nêm mảnh hướng tâm trên vòm thấp
    for i in range(26):
        a = TAU * (i + .7 * rnd(i, 1)) / 26; e = .12 + .75 * rnd(i, 2); r0 = 9 + 3 * rnd(i, 3); r1 = r0 + 6 + 5 * rnd(i, 4)
        d = np.array([math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e)]); t = np.array([-math.sin(a), math.cos(a), 0]); u = np.cross(d, t)
        w = .16 + .16 * rnd(i, 5); c = W_CORE if i % 3 else F_LIGHT
        for q in (t, u):
            p = (d * r0, d * (r0 * .35 + r1 * .65) + q * w, d * r1, d * (r0 * .35 + r1 * .65) - q * w); m.poly(p, c); m.poly(p[::-1], c)
    finish(m)
    m = M('VfxImpact')                                         # sao gai nhọn đối mặt camera (mặt XZ, nhìn từ -Y): kem trên mực xanh thẫm
    def burst(n, r0, r1, y, col, sd, sy=1.15):
        P = []
        for i in range(n * 2):
            a = TAU * i / (2 * n) + .06 * (rnd(sd, i) - .5); r = (r1 * (.62 + .5 * rnd(sd, i, 2))) if i % 2 else r0 * (.9 + .2 * rnd(sd, i, 3))
            P.append((r * math.cos(a), y, r * math.sin(a) * sy))
        for i in range(2 * n): m.tri((0, y, 0), P[i], P[(i+1) % (2*n)], col)
    burst(17, 9.2, 19, 0, W_INK, 1); burst(17, 7.4, 16.2, -.4, W_CORE, 1); burst(13, 4.2, 9.5, -.8, W_INK, 5); burst(11, 2.2, 6.4, -1.2, W_CORE, 8)
    finish(m)
    m = M('VfxShock'); n = 26                                  # vương miện gai thấp nở ra trên mặt đất
    for i in range(n):
        a = TAU * i / n; g = .7 + .7 * rnd(i, 8); r = np.array([math.cos(a), math.sin(a), 0]); t = np.array([-r[1], r[0], 0]); z = np.array([0, 0, 1])
        for col, k, o in ((F_INK, 1.0, 0), (F_LIGHT if i % 2 else F_MID, .72, .10), (F_CORE, .40, .2)):
            w = 1.36 * k; b = r * (10 + o); tip = r * (10 + 2.6 * g * k + o) + z * 3.0 * g * k + t * -1.1 * k
            m.tri(b - t * w, b + t * w, tip, col)
            if o == 0: m.tri(b + t * w, b - t * w, tip, F_DARK)
    finish(m)

def fix_flat(m, zmax):
    """chỉ lật các mặt nằm sát đất cho hướng lên trên"""
    for k, f in enumerate(m.f):
        P = [np.array(m.v[i]) for i in f]; n = np.cross(P[1] - P[0], P[2] - P[0])
        if max(p[2] for p in P) < zmax and abs(n[2]) > .9 * np.linalg.norm(n) and n[2] < 0: m.f[k] = f[::-1]
def fix_up(m):
    for k, f in enumerate(m.f):
        a, b, c = (np.array(m.v[i]) for i in f[:3])
        if np.cross(b - a, c - a)[2] < 0: m.f[k] = f[::-1]

# ---------------------------------------------------------------- mặt trống Đông Sơn (mô phỏng mặt trống Ngọc Lũ)
# Làm bằng nét sáng mảnh như khắc bằng ánh sáng, chia thành các vành rời nhau để mở dần từng vành từ tâm ra rìa:
#   Core (sao 14 tia) -> Dots (vòng tròn chấm tiếp tuyến) -> Lac (chim Lạc bay) -> Deer (hươu) -> Rim (răng cưa, hạt)
# VfxDrumBase là nền sẫm mờ để nét sáng nổi trên mặt đất sáng. Ba mesh cũ (Star, Birds, Teeth) vẫn giữ cho Choreo.luau,
# nay là phần gộp của các vành mới cộng nền sẫm, vẫn đúng bán kính cũ: Star 0..5, Birds 5..11.4, Teeth 11.4..16.
def pol(r, a, z): return (r * math.cos(a), r * math.sin(a), z)
def ring(m, r0, r1, z, col, n=32):
    a = [TAU * i / n for i in range(n + 1)]
    m.strip([pol(r0, x, z) for x in a], [pol(r1, x, z) for x in a], col, True)
def circle(m, c, r, w, z, col, k=16):
    """vòng tròn mảnh tâm c, bán kính r, dày w"""
    P = lambda rr: [(c[0] + rr * math.cos(TAU * j / k), c[1] + rr * math.sin(TAU * j / k), z) for j in range(k + 1)]
    m.strip(P(r - w / 2), P(r + w / 2), col, True)
def dot(m, c, r, z, col, k=6): m.poly([(c[0] + r * math.cos(TAU * j / k), c[1] + r * math.sin(TAU * j / k), z) for j in range(k)], col)
ZL = .16                                                    # độ cao nét sáng so với nền
def drum_core(m, G, G2):
    n = 14; h = TAU / n / 2
    dot(m, (0, 0), .55, ZL, G2, 14); circle(m, (0, 0), .82, .08, ZL, G, 28); circle(m, (0, 0), 1.08, .06, ZL, G2, 28)
    for i in range(n):
        a = TAU * i / n; b = a + h
        m.tri(pol(1.2, a - h * .5, ZL), pol(4.45, a, ZL), pol(1.2, a + h * .5, ZL), G2)               # tia dài
        m.tri(pol(1.45, a - h * .22, ZL + .02), pol(3.75, a, ZL + .02), pol(1.45, a + h * .22, ZL + .02), G)   # gân giữa tia
        m.tri(pol(1.2, b - h * .3, ZL), pol(3.0, b, ZL), pol(1.2, b + h * .3, ZL), G)                 # tia ngắn xen kẽ
        for r, w in ((3.7, .12), (3.1, .09)):                                                      # chữ V lông công giữa hai tia
            m.poly([pol(r, b - w, ZL), pol(r - .55, b, ZL), pol(r - .38, b, ZL), pol(r, b - w * .5, ZL)], G)
            m.poly([pol(r, b + w * .5, ZL), pol(r - .38, b, ZL), pol(r - .55, b, ZL), pol(r, b + w, ZL)], G)
    circle(m, (0, 0), 4.62, .07, ZL, G2, 56); circle(m, (0, 0), 4.95, .09, ZL, G, 56)
    for i in range(28): dot(m, pol(4.78, TAU * (i + .5) / 28, 0)[:2], .07, ZL, G2, 4)
def drum_dots(m, G, G2):
    n = 24; rc = 6.65; rr = .78
    for i in range(n):
        a = TAU * i / n; c = pol(rc, a, 0)[:2]
        circle(m, c, rr, .10, ZL, G, 14); circle(m, c, rr * .55, .06, ZL, G2, 10); dot(m, c, .15, ZL + .02, G2, 6)
        # răng cưa nhỏ ở mép trong: 2 tam giác mỗi chu kỳ
        for k in range(2):
            b = a + TAU / n * (.25 + .5 * k); m.tri(pol(5.42, b - .04, ZL), pol(5.82, b, ZL), pol(5.42, b + .04, ZL), G2 if k else G)
    circle(m, (0, 0), 5.86, .07, ZL, G2, 72); circle(m, (0, 0), 7.45, .07, ZL, G2, 72)       # hai vòng tiếp tuyến chung của mọi vòng tròn
    circle(m, (0, 0), 5.32, .09, ZL, G, 72); circle(m, (0, 0), 7.98, .09, ZL, G, 72)
def drum_lac(m, G, G2):
    n = 10; r = 9.25; k = .78
    circle(m, (0, 0), 8.12, .08, ZL, G, 72); circle(m, (0, 0), 11.28, .09, ZL, G, 72)
    for i in range(20):                                                                               # chấm xoáy trang trí hai mép vành
        a = TAU * (i + .5) / 20; dot(m, pol(8.4, a, 0)[:2], .09, ZL, G2, 4); dot(m, pol(11.0, a, 0)[:2], .09, ZL, G2, 4)
    parts = [                                                                                          # chim Lạc: (dọc hướng bay, ngang ra ngoài)
        ([(2.05, .10), (.95, .42), (.95, .02)], G2), ([(1.0, .48), (.55, .62), (.38, .25), (.55, -.10), (1.0, 0)], G2),
        ([(.72, .60), (-.35, 1.30), (.36, .42)], G), ([(.46, .30), (.50, -.10), (-.25, -.34), (-.95, -.16), (-.75, .24), (-.1, .36)], G2),
        ([(.12, .30), (-.42, .26), (-1.15, 1.72), (-.62, 1.52)], G2), ([(.05, -.22), (-.45, -.28), (-1.35, -1.52), (-.75, -1.45)], G2),
        ([(-.85, .12), (-.85, -.12), (-2.05, -.40), (-1.80, .02), (-2.05, .42)], G)]
    for i in range(n):
        a = TAU * i / n
        for pts, col in parts: m.poly([pol(r + y * k, a + x * k * 1.12 / r, ZL) for x, y in pts], col)
        ec = .72 * k * 1.12 / r; dot(m, pol(r + .30 * k, a + ec, 0)[:2], .09, ZL + .04, G, 4)
        # vạch lông dọc thân và đuôi (đường mảnh) cho cảm giác khắc nét
        for x0, x1, yy in ((-.1, -1.0, .12), (-.2, -1.5, -.02), (-.1, -.95, -.12)):
            m.poly([pol(r + yy * k - .03, a + x0 * k * 1.12 / r, ZL + .03), pol(r + yy * k - .03, a + x1 * k * 1.12 / r, ZL + .03), pol(r + yy * k + .03, a + x1 * k * 1.12 / r, ZL + .03), pol(r + yy * k + .03, a + x0 * k * 1.12 / r, ZL + .03)], G)
def deer_polys():
    """hươu chạy nhìn nghiêng, quay mặt về +x, chân đặt ở y=0, cao ~3 (kể cả gạc)"""
    return [
        ([(-1.0, 1.0), (-.85, 1.40), (-.4, 1.58), (.35, 1.58), (.8, 1.46), (.95, 1.12), (.7, .95), (.2, .92), (-.5, .92)], 'b'),            # thân
        ([(.55, 1.46), (.95, 2.0), (1.2, 2.1), (1.27, 1.9), (.95, 1.40)], 'b'),                                                              # cổ
        ([(1.15, 2.07), (1.55, 1.95), (1.80, 1.86), (1.76, 1.76), (1.4, 1.75), (1.2, 1.85)], 'b'),                                           # đầu, mõm
        ([(1.15, 2.07), (1.02, 2.35), (1.27, 2.15)], 'a'),                                                                                   # tai
        ([(1.2, 2.1), (.98, 2.95), (1.06, 2.97), (1.3, 2.15)], 'a'), ([(1.03, 2.5), (.66, 2.72), (.68, 2.78), (1.1, 2.58)], 'a'),          # gạc chính và nhánh
        ([(1.02, 2.72), (1.45, 2.98), (1.42, 3.04), (1.03, 2.82)], 'a'),
        ([(.62, .95), (.82, .92), (.97, .08), (.87, .05)], 'b'), ([(.32, .95), (.52, .95), (.20, .18), (.08, .18)], 'b'),                  # hai chân trước
        ([(-.72, .95), (-.46, .95), (-.26, .06), (-.40, .04)], 'b'), ([(-.42, .95), (-.20, .95), (-.78, .22), (-.90, .28)], 'b'),          # hai chân sau
        ([(-.95, 1.45), (-1.22, 1.62), (-1.12, 1.38)], 'b')]                                                                               # đuôi
def drum_deer(m, G, G2):
    circle(m, (0, 0), 11.5, .08, ZL, G, 72); circle(m, (0, 0), 13.78, .09, ZL, G, 72)
    n = 12; r0 = 11.72; k = .80
    for i in range(n):
        a = TAU * i / n
        for pts, kind in deer_polys(): m.poly([pol(r0 + y * k, a + x * k * 1.0 / (r0 + 1.4), ZL) for x, y in pts], G2 if kind == 'a' else G)
        c = pol(12.9, a + TAU / n / 2, 0)[:2]; circle(m, c, .2, .05, ZL, G2, 8); dot(m, c, .06, ZL, G, 4)     # xoáy nhỏ giữa hai con hươu
def drum_rim(m, G, G2):
    n = 48; h = TAU / n / 2
    circle(m, (0, 0), 14.05, .08, ZL, G, 96)
    for i in range(n):
        a = TAU * i / n
        m.tri(pol(14.2, a - h * .9, ZL), pol(15.25, a, ZL), pol(14.2, a + h * .9, ZL), G)                 # răng cưa lớn
        m.tri(pol(14.5, a - h * .45, ZL + .02), pol(15.0, a, ZL + .02), pol(14.5, a + h * .45, ZL + .02), G2)
        dot(m, pol(15.55, a + h, 0)[:2], .09, ZL, G2, 4)                                                      # hạt chuỗi
    circle(m, (0, 0), 15.4, .06, ZL, G2, 96); circle(m, (0, 0), 15.78, .08, ZL, G, 96); circle(m, (0, 0), 15.95, .05, ZL, G2, 96)
def build_drum():
    G, G2, K = F_LIGHT, F_CORE, F_INK
    # các vành rời, dùng cho MomentChoreo.drum (mở dần từng vành)
    for name, fn in (('VfxDrumCore', drum_core), ('VfxDrumDots', drum_dots), ('VfxDrumLac', drum_lac), ('VfxDrumDeer', drum_deer), ('VfxDrumRim', drum_rim)):
        m = M(name); fn(m, G, G2); fix_up(m); finish(m)
    m = M('VfxDrumBase'); m.poly([pol(16.0, TAU * i / 64, 0) for i in range(64)], K); ring(m, 15.62, 16.0, .05, F_DEEP, 64); fix_up(m); finish(m)   # nền sẫm, dùng với độ trong
    # ba mesh gộp cũ cho Choreo.luau: nền sẫm đặc dưới từng vành, giữ đúng bán kính cũ
    m = M('VfxDrumStar'); m.poly([pol(5.0, TAU * i / 32, 0) for i in range(32)], K); drum_core(m, G, G2); fix_up(m); finish(m)
    m = M('VfxDrumBirds'); ring(m, 5.0, 11.4, 0, K); drum_dots(m, G, G2); drum_lac(m, G, G2); fix_up(m); finish(m)
    m = M('VfxDrumTeeth'); ring(m, 11.4, 16, 0, K, 60); drum_deer(m, G, G2); drum_rim(m, G, G2); fix_up(m); finish(m)

# ---------------------------------------------------------------- trứng nở: chùm sáng mềm, khói
def beams(name, w, n=15, seed=5, zmin=-.18):
    """n tia sáng toả từ gốc, chủ yếu lên nửa vòm trên; mỗi tia hai tấm hình thoi dài chéo nhau, hai mặt, không viền mực.
    Dài 1. Ba bản A, B, C rộng dần: vẽ chồng với ba độ trong khác nhau thành chùm có rìa mềm."""
    m = M(name); gold = (1, 1, 1)
    for i in range(n):
        t = (i + .5) / n; z = zmin + (1 - zmin) * t ** .8; rr = math.sqrt(max(0, 1 - z * z)); ph = i * 2.399963 + seed
        d = np.array([rr * math.cos(ph), rr * math.sin(ph), z]); L = .78 + .22 * rnd(seed, i, 1); pw = w * (.75 + .5 * rnd(seed, i, 2))
        up = np.array([0, 0, 1.0]) if abs(d[2]) < .9 else np.array([1.0, 0, 0]); u = np.cross(d, up); u /= np.linalg.norm(u); v = np.cross(d, u)
        for q in (u, v):
            P = [np.zeros(3), d * .06 * L + q * pw * .45, d * .30 * L + q * pw, d * .62 * L + q * pw * .62, d * .90 * L + q * pw * .24, d * L, d * .90 * L - q * pw * .24, d * .62 * L - q * pw * .62, d * .30 * L - q * pw, d * .06 * L - q * pw * .45]
            m.poly(P, gold); m.poly(P[::-1], gold)
    finish(m)
def icosphere(r, c, sub=1):
    t = (1 + 5 ** .5) / 2; V = [np.array(p, float) for p in ((-1, t, 0), (1, t, 0), (-1, -t, 0), (1, -t, 0), (0, -1, t), (0, 1, t), (0, -1, -t), (0, 1, -t), (t, 0, -1), (t, 0, 1), (-t, 0, -1), (-t, 0, 1))]
    F = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
    V = [v / np.linalg.norm(v) for v in V]
    for _ in range(sub):
        cache = {}; G = []
        def mid(a, b):
            k = (min(a, b), max(a, b))
            if k not in cache: p = V[a] + V[b]; V.append(p / np.linalg.norm(p)); cache[k] = len(V) - 1
            return cache[k]
        for a, b, c2 in F:
            ab, bc, ca = mid(a, b), mid(b, c2), mid(c2, a); G += [(a, ab, ca), (b, bc, ab), (c2, ca, bc), (ab, bc, ca)]
        F = G
    return [np.array(v) * r + c for v in V], F
def eggchip(name, pts):
    """mảnh vỏ trứng: đa giác lệch cong nhẹ, có độ dày, KHÔNG viền mực (mặt ngoài sáng, mặt trong xám nhạt); tô theo màu hệ bằng MeshPart.Color"""
    m = M(name); P = np.array(pts, float); n = len(P); bend = lambda p, z: (p[0], p[1], z + .22 * (p[0] ** 2 + p[1] ** 2))
    top = [bend(p, .03) for p in P]; bot = [bend(p * .94, -.03) for p in P]
    m.poly(top, (1, 1, 1)); m.poly(bot[::-1], (.80, .80, .84))
    for i in range(n):
        j = (i + 1) % n; m.poly([top[i], bot[i], bot[j], top[j]][::-1], (.66, .66, .72))
    finish(m)
def windband(name):
    """dải gió mềm: vành loe lên và xoắn nhẹ, hai mặt, không viền mực. Bán kính 1 ở chân, cao 1; vẽ chồng với độ trong lớn"""
    m = M(name); k = 28; rows = 5
    ring = lambda h: [(((1 + .45 * h) * math.cos(TAU * j / k + .9 * h)), ((1 + .45 * h) * math.sin(TAU * j / k + .9 * h)), h) for j in range(k + 1)]
    for r in range(rows):
        h0, h1 = r / rows, (r + 1) / rows; A, B = ring(h0), ring(h1); col = (1, 1, 1) if r % 2 == 0 else (.9, .94, .96)
        for j in range(k):
            if (j + r) % 7 == 0: continue                      # khuyết vài mảng cho dải đứt đoạn, nhẹ
            q = [A[j], A[j + 1], B[j + 1], B[j]]; m.poly(q, col); m.poly(q[::-1], col)
    finish(m)
def build_hatch():
    for name, w in (('VfxBeamA', .09), ('VfxBeamB', .20), ('VfxBeamC', .34)): beams(name, w, 8, 5, .08)   # ít chùm, toả lên và ra bên, mềm
    for name, pts in (('VfxEggChipA', ((.50, .05), (.28, .46), (-.12, .52), (-.46, .22), (-.40, -.28), (.02, -.50), (.40, -.30))), ('VfxEggChipB', ((.44, .20), (.05, .50), (-.38, .30), (-.50, -.10), (-.18, -.46), (.30, -.40)))):
        eggchip(name, pts)
    windband('VfxWindBand')
    m = M('VfxSmoke')                                                       # đám khói mềm: bảy cụm cầu thấp đa giác, không viền; trên sáng, dưới xám nhạt
    for cx, cy, cz, r in ((0, 0, 0, 1.0), (1.05, .2, .15, .72), (-.95, .3, .05, .78), (.15, .95, .3, .62), (-.25, -.9, .1, .58), (.6, -.55, .55, .5), (-.6, .55, .62, .46)):
        V, F = icosphere(r, np.array([cx, cy, cz]), 1)
        for a, b, c in F:
            P = (V[a], V[b], V[c]); z = (P[0][2] + P[1][2] + P[2][2]) / 3; k = max(0, min(1, (z + 1.0) / 2.0)); col = (.78 + .22 * k, .80 + .20 * k, .86 + .14 * k)
            m.poly(P, col)
    finish(m)

# ---------------------------------------------------------------- rồng lửa kiểu Lý: thân dài uốn khúc, bờm, không cánh
def tube(m, P, U, Rr, colf, sides, hull=None):
    rows = []
    for i, p in enumerate(P):
        d = P[min(i+1, len(P)-1)] - P[max(i-1, 0)]; d /= np.linalg.norm(d); u = U[i] - d * np.dot(U[i], d); u /= np.linalg.norm(u); s = np.cross(d, u)
        rows.append([p + (u * math.cos(TAU*(k+.5)/sides) + s * math.sin(TAU*(k+.5)/sides) * .92) * Rr[i] for k in range(sides)])
    for i in range(len(P) - 1):
        c0 = (P[i] + P[i+1]) / 2
        for k in range(sides):
            a, b, c, e = rows[i][k], rows[i][(k+1) % sides], rows[i+1][(k+1) % sides], rows[i+1][k]; col = hull or colf(i, k)
            for q in ((a, e, c), (a, c, b)):
                if min(np.linalg.norm(q[0]-q[1]), np.linalg.norm(q[1]-q[2]), np.linalg.norm(q[0]-q[2])) < 1e-4: continue
                out = np.dot(np.cross(q[1] - q[0], q[2] - q[0]), sum(q) / 3 - c0) > 0
                m.tri(*(q if out != bool(hull) else q[::-1]), col)
def loft(m, secs, col):
    """khối nối các mặt cắt 6 cạnh (dọc y, rộng, cao, tâm z)"""
    R_ = [[np.array([x * w, f, z + y * h]) for x, y in ((.5, .12), (.30, .5), (-.30, .5), (-.5, .12), (-.36, -.5), (.36, -.5))] for f, w, h, z in secs]
    def face(P, c, ctr):
        n = np.cross(P[1] - P[0], P[2] - P[0]); m.poly(P if np.dot(n, sum(P) / len(P) - ctr) > 0 else P[::-1], c)
    for j in range(len(R_) - 1):
        ctr = (sum(R_[j]) + sum(R_[j+1])) / 12
        for k in range(6):
            a, b, c, d = R_[j][k], R_[j][(k+1) % 6], R_[j+1][(k+1) % 6], R_[j+1][k]
            face([a, b, c], col(j, k), ctr); face([a, c, d], col(j, k), ctr)
    ctr = sum(sum(r) for r in R_) / (6 * len(R_)); face(R_[0], col(0, 0), ctr); face(R_[-1], col(len(R_) - 1, 1), ctr)

D_BACK, D_SIDE, D_BELLY = F_MID, F_LIGHT, F_CORE
GOLD = hexc('#FFDB70')
def both(m, P, col): m.poly(P, col); m.poly([np.array(p) + np.array([1e-3, 0, 0]) for p in P[::-1]], col)
def dragon_head():
    """đầu rồng nhìn về +Y (nội bộ), gốc ở gáy, dài ~7 stud"""
    b = M('h'); b.tag = 'head'
    loft(b, [(-.6, 2.0, 2.0, .1), (.9, 2.7, 2.5, .35), (2.2, 2.3, 2.0, .45), (3.3, 1.75, 1.25, .35), (4.8, 2.0, 1.2, .42), (5.7, 1.5, .8, .45)],
         lambda j, k: F_MID if j == 5 or (k == 1 and j < 4) else F_DEEP if k == 4 and j >= 2 else F_CORE if k == 4 else F_LIGHT if k == 1 else (F_CORE if j < 3 else GOLD))
    lj = M('j'); lj.tag = 'jaw'; loft(lj, [(0, 1.9, 1.0, 0), (2.2, 1.35, .75, 0), (4.0, 1.15, .6, .05), (4.9, .7, .4, .15)], lambda j, k: F_DARK if k == 1 else (D_BELLY if k in (3, 4, 5) else D_SIDE))
    a = -.50; J = np.array([[1, 0, 0], [0, math.cos(a), -math.sin(a)], [0, math.sin(a), math.cos(a)]])
    b.add(lj, J, (0, .3, -1.05)); b.hull(.32, F_INK)
    m = M('head'); m.tag = 'head'; m.add(b); LF = (F_INK, F_DARK, F_MID, F_LIGHT)
    for sx in (1, -1):                                        # mắt to, mày lửa, răng nanh, sừng, râu, bờm
        y0 = 2.35; X = 1.20 * sx
        e = [(X * 1.10, y0 - .85, 1.0), (X * 1.0, y0 - .20, 1.55), (X * .62, y0 + 1.15, .86), (X * .72, y0 + .85, .30), (X * 1.0, y0 - .25, .10)]
        en = np.array([.88 * sx, .47, 0]); w = [np.array(p) + en * .16 for p in e]; c = sum(w) / 5
        both(m, [c + (p - c) * 1.34 for p in w], F_INK); both(m, [p + en * .07 for p in w], W_CORE)
        ez = np.array([0, 0, 1.0]); et = np.array([-.42 * sx, .90, 0]); pc = c + et * .16     # con ngươi thoi dọc + đốm sáng
        both(m, [pc + en * .14 + et * .30 * math.cos(q) + ez * .56 * math.sin(q) for q in (0, .9, 1.57, 2.24, 3.14, 4.04, 4.71, 5.38)], W_INK)
        both(m, [pc + en * .21 + et * (.10 + .11 * math.cos(q)) + ez * (.22 + .15 * math.sin(q)) for q in (0, 1.57, 3.14, 4.71)], W_CORE)
        tongue(m, (X * .60, y0 + 1.35, 1.10), (.75 * sx, -1.0, .55), (.5 * sx, .4, .9), 3.4, .50, -.4 * sx, cols=LF[:3], segs=4, ink=.14)
        for yy, zz, l in ((5.1, .1, 1.15), (4.25, -.05, .6)):
            p = np.array([.74 * sx, yy, zz]); both(m, [p + np.array([0, .28, 0]), p + np.array([0, -.28, 0]), p + np.array([.05 * sx, .05, -l])], W_CORE)
        P = [np.array([.75 * sx, .9, 1.4]) + np.array([sx * (.9 * t + .5 * t * t), -3.6 * t, 2.6 * t - .5 * t * t]) for t in np.linspace(0, 1, 5)]
        hr = M('horn'); tube(hr, P, [np.array([sx, 0, .3])] * 5, [.48, .42, .34, .24, .02], lambda i, k: W_CORE if i > 2 else F_LIGHT, 4)
        Q = [P[2] + np.array([sx * .3 * t, -.3 * t, 1.7 * t]) for t in np.linspace(0, 1, 3)]
        tube(hr, Q, [np.array([sx, 0, 0])] * 3, [.28, .20, .02], lambda i, k: W_CORE, 4); hr.hull(.15, F_INK); m.add(hr)
        m.tag = f'wh{sx}'; A = []; B = []; A2 = []; B2 = []     # râu dài lượn sóng từ mõm
        for t in np.linspace(0, 1, 8):
            p = np.array([sx * (.85 + 1.5 * t), 5.4 + 1.9 * math.sin(math.pi * t * .9), .2 - 5.0 * t + .9 * math.sin(t * 6.3)]); hw = .30 * (1 - t) ** .6 + (.02 if t < 1 else 0); up = np.array([0, 1.0, .25])
            A.append(p - up * hw); B.append(p + up * hw); o = np.array([.09 * sx, 0, 0]); A2.append(p - up * hw * .4 + o); B2.append(p + up * hw * .4 + o)
        for f in (0, 1): g = np.array([-.03 * sx * f, 0, 0]); m.strip([q + g for q in A], [q + g for q in B], F_INK, bool(f) == (sx > 0)); m.strip([q - g * 2 for q in A2], [q - g * 2 for q in B2], F_LIGHT, bool(f) == (sx > 0))
        for ang, L, w_ in ((.15, 6.4, .95), (.75, 5.6, .95), (-.55, 5.4, .9), (-1.2, 4.0, .8)):
            m.tag = f'mane{"U" if ang > 0 else "L"}{sx}'; tongue(m, (sx * .95, .35 - .1 * abs(ang), .35 + ang * .75), (sx * .62, -1.0, math.sin(ang) * 1.05), (sx * .9, .35, .25), L, w_, .55 * (1 if ang > 0 else -1) * sx, segs=3, cols=(F_INK, F_DARK, F_MID), ink=.24)
        m.tag = 'jaw'; tongue(m, (.5 * sx, 1.7, -1.9), (.25 * sx, -.55, -1), (sx, 0, 0), 2.6, .5, .6 * sx, cols=LF[:3], segs=4, ink=.14)
        m.tag = 'head'; both(m, [(.55 * sx, 5.76, .55), (.18 * sx, 5.78, .5), (.35 * sx, 5.74, .75)], F_INK)
    pearl = M('pearl'); pearl.tag = 'pearl'; n = 7; pr = [(-1, 0), (-.55, .84), (.35, .94), (1, 0)]     # ngậm ngọc lửa
    RW = [[np.array([k * math.cos(TAU * (i + j * .5) / n), y, k * math.sin(TAU * (i + j * .5) / n)]) * .66 for i in range(n)] for j, (y, k) in enumerate(pr)]
    for j in range(3):
        for i in range(n):
            for q in ((RW[j][i], RW[j][(i+1) % n], RW[j+1][i]), (RW[j][(i+1) % n], RW[j+1][(i+1) % n], RW[j+1][i])):
                if np.linalg.norm(np.cross(q[1] - q[0], q[2] - q[0])) > 1e-5: pearl.tri(*(q if np.dot(np.cross(q[1] - q[0], q[2] - q[0]), sum(q)) > 0 else q[::-1]), (F_LIGHT, F_CORE, W_CORE)[j])
    pearl.hull(.2, F_DARK); m.add(pearl, None, (0, 4.3, -1.35))
    m.tag = 'nose'; tongue(m, (0, 5.0, .8), (0, .25, 1), (1, 0, 0), 3.6, .62, -.9, cols=LF, segs=5, ink=.16, wave=.8)   # mào lửa chữ S đặc trưng rồng Lý
    m.tag = 'crest'; tongue(m, (0, .6, 1.5), (0, -1.0, .75), (1, 0, 0), 6.2, 1.0, .5, cols=LF[:3], segs=4, ink=.2)
    return m

DR_SEG, DR_N, HS = 4.0, 22, 1.5                               # 22 đốt thân, mỗi đốt 4 stud; đầu phóng 1.5 lần
def build_dragon(name='VfxDragon'):
    """thân thẳng dọc trục Y (đầu ở -Y), Choreo.luau uốn thân theo đường xoắn quanh phễu"""
    m = M(name); N = 48; L = DR_SEG * (DR_N - 1); Z = np.array([0, 0, 1.0])
    S = [i / N for i in range(N + 1)]; P = [np.array([0, L * (1 - s), 0]) for s in S]; U = [Z] * (N + 1); m.tag = 'body'
    Rr = [max(.05, 1.5 * min(1, (s * 3.0) ** .75) * (1 - .22 * max(0, s - .8) / .2)) for s in S]
    tube(m, P, U, Rr, lambda i, k: ((F_LIGHT if i % 2 else F_MID) if k in (0, 5) else (D_BELLY if i % 2 else F_LIGHT) if k in (2, 3) else (F_CORE if i % 2 else GOLD)), 6)
    tube(m, P[::2], U[::2], [r + .42 for r in Rr[::2]], None, 5, hull=F_INK)
    d = np.array([0, -1.0, 0]); s_ = np.cross(d, Z)     # vây lưng lửa
    for i in range(3, N - 2, 2):
        b = P[i] + Z * Rr[i] * .72; hgt = (1.5 + .5 * (i % 4 == 1)) * min(1, S[i] * 3.2 + .25)
        for col, k, o in ((F_INK, 1.3, .03), (F_DARK, .84, .13)):
            for sd in (1, -1):
                q = [b - d * .95 * k + s_ * o * sd, b + d * .95 * k + s_ * o * sd, b + Z * hgt * k - d * 1.25 * k + s_ * o * sd]
                n = np.cross(q[1] - q[0], q[2] - q[0]); m.tri(*(q if np.dot(n, s_ * sd) > 0 else q[::-1]), col)
    legs = []; o = np.array([-1.0, 0, 0])                          # chân có vuốt, vươn ra phía ngoài phễu
    for li, i in enumerate((int(N * .80), int(N * .46))):
        m.tag = f'leg{li}'; legs.append(P[i] + o * .8)
        Q = [P[i] + o * .5 - Z * .4, P[i] + o * 2.3 - Z * 1.0 - d * .5, P[i] + o * 2.9 - Z * 2.4 + d * .9]
        lg = M('leg'); tube(lg, Q, [d] * 3, [.75, .55, .40], lambda i, k: D_SIDE if k % 2 else D_BACK, 5); lg.hull(.2, F_INK); m.add(lg)
        for k in (-1, 0, 1): tongue(m, Q[-1], -Z * .8 + d * (.9 + .1 * k) + o * .6 * k, o, 1.7, .34, .5, cols=(F_INK, W_CORE), segs=3, ink=.12)
    m.tag = 'body'
    tongue(m, P[1], (0, 1, 0), o, 5.0, 1.0, .7, segs=5); tongue(m, P[2], (0, 1, .45), o, 3.8, .8, -.7, segs=4)
    m.tag = ''; H0 = dragon_head(); T = np.diag([-HS, -HS, HS]); m.add(H0, T, P[-1]); print('head tris', H0.tris())
    hp = lambda x, y, z: T @ np.array([x, y, z])
    wk = lambda sx, t: hp(sx * (.85 + 1.5 * t), 5.4 + 1.9 * math.sin(math.pi * t * .9), .2 - 5.0 * t + .9 * math.sin(t * 6.3))
    bones = [np.array([0, DR_SEG * i, 0]) for i in range(DR_N)] + [np.zeros(3), hp(0, .3, -1.05)]
    piv = {'maneU1': hp(.95, .3, .8), 'maneL1': hp(.95, .2, -.3), 'maneU-1': hp(-.95, .3, .8), 'maneL-1': hp(-.95, .2, -.3), 'crest': hp(0, .6, 1.5), 'nose': hp(0, 5.0, .8)}
    names = {}
    for k, v in piv.items(): names[k] = len(bones); bones.append(v)
    whisk = {}
    for sx in (1, -1):
        whisk[f'wh{sx}'] = len(bones); bones += [wk(sx, t) for t in (0.0, .42, .85)]
    leg0 = len(bones); bones += legs; ys = [DR_SEG * i for i in range(DR_N)]
    def wf(p, t):
        if t == 'jaw': return [(DR_N + 1, 1)]
        if t == 'pearl': return [(DR_N, .5), (DR_N + 1, .5)]
        if t in names: q = min(1, max(0, (np.linalg.norm(p - piv[t]) - .6) / 4.0)) ** .8; return [(DR_N, 1 - q), (names[t], q)]
        if t.startswith('wh'):
            z = -(p[2]); a = [-(wk(1, u)[2]) for u in (0.0, .42, .85)]; return [(whisk[t] + i, w) for i, w in lerpw(z, a)]
        if t.startswith('leg'): return [(leg0 + int(t[3:]), 1)]
        if t == 'body': return lerpw(p[1], ys)
        return [(DR_N, 1)]
    if name == 'VfxShade':                                      # bóng rồng bằng ánh sáng: trắng để nhuộm màu
        lum = lambda c: .3 * c[0] + .6 * c[1] + .1 * c[2]; m.c = [(.70, .62, .60) if c == F_INK else (.90, .88, .86) if lum(c) < .5 else (.97, .97, .96) if lum(c) < .75 else (1, 1, 1) for c in m.c]
    finish(m, bones, wf)

# ---------------------------------------------------------------- hơi thở
I_CORE, I_LIGHT, I_MID, I_DARK, I_INK, I_LAV = map(hexc, ('#F7FEFF', '#BFEFFF', '#6FC8F2', '#3E86C9', '#16305C', '#C9C2FF'))
S_CORE, S_LIGHT, S_MID, S_DARK, S_INK, S_LIME = map(hexc, ('#FFFBD6', '#FFE45C', '#8E6BE8', '#5B3BB0', '#24124F', '#C8F04A'))
def puff(name, cols, ink, seed):
    """cụm lửa dài 5 xương nối đuôi nhau thành dòng: thân tròn răng cưa + 3 lưỡi lửa bám ngoài"""
    m = teardrop(name, cols, ink, .35, seed); m.v = [(x, y * 1.55, z) for x, y, z in m.v]
    for k in range(2):
        a = math.pi * k + seed; r = np.array([math.cos(a), 0, math.sin(a)])
        tongue(m, r * .55 + np.array([0, .3 + .6 * k, 0]), r * .55 + np.array([0, 1.0, 0]), r, 2.6, .55, .5 * (1 if k % 2 else -1), cols=(ink, cols[5], cols[3]), segs=3, ink=.10, gap=.08)
    chain(m, 5, -1.2, 3.2)
def gust(name, cols, W, jag=0.0):
    """dải cong mảnh: 7 xương dọc thân + 1 xương cuộn ở đầu (jag > 0: mép răng cưa kiểu băng, đầu nhọn)"""
    m = M(name); N = 14; L = 7.0; P = [np.array([0, L / 2 - L * i / N, 0]) for i in range(N + 1)]; NR = [np.array([1.0, 0, 0])] * (N + 1)
    if jag:
        W_ = [W * math.sin(math.pi * min(1, .03 + .97 * i / N) ** 1.3) ** .8 * (1 + jag * (1 if i % 2 else -.55)) for i in range(N + 1)]; W_[-1] = .01
        m.tag = 'b'; ribbon_bands(m, P, NR, W_, (-.5, -.34, .10, .36, .5), cols, 'same'); return chain(m, 7, -L / 2, L / 2)
    W_ = [W * math.sin(math.pi * min(1, .04 + i / N * .75)) ** .8 for i in range(N + 1)]; curl_tail(P, NR, W_, .95, 1.3, 14, .5)
    ribbon_bands(m, P, NR, W_, (-.5, -.32, .22, .5), cols, 'same'); y = -L / 2
    for i, p in enumerate(m.v): m.t[i] = 'curl' if abs(p[2]) > W * .52 or p[1] < y - .01 else 'b'
    chain(m, 7, y, L / 2, [(0, y, 0)], lambda p, t: [(7, 1)] if t == 'curl' else None)
def build_breath():
    puff('VfxPuffA', [F_CORE, F_CORE, F_LIGHT, F_MID, F_DARK, F_DARK], F_INK, 0.4); puff('VfxPuffB', [F_CORE, F_LIGHT, F_LIGHT, F_MID, F_MID, F_DARK], F_INK, 2.1)
    gust('VfxGustA', (W_INK, W_CORE, W_MID), .78); gust('VfxGustB', (W_INK, W_CORE, W_LIGHT), .70)
    gust('VfxFrost', (I_INK, I_CORE, I_LIGHT, I_MID), .95, .45)
    # bông tuyết sáu cánh, hai mặt
    m = M('VfxFlake'); H6 = [np.array([math.cos(TAU * i / 6), 0, math.sin(TAU * i / 6)]) for i in range(6)]
    def bar(a, b, w0, w1, y, col):
        d = b - a; d = d / np.linalg.norm(d); n = np.array([-d[2], 0, d[0]]); Y = np.array([0, y, 0]); q = [a - n * w0 + Y, b - n * w1 + Y, b + n * w1 + Y, a + n * w0 + Y]; m.poly(q if y < 0 else q[::-1], col)
    for sd in (-1, 1):
        for y, g, ca, cb in ((.03, .10, I_INK, I_INK), (.11, 0, I_CORE, I_LIGHT)):
            for i, h in enumerate(H6):
                bar(h * .1, h * (1.0 + g), .11 + g, .05 + g, y * sd, ca); t = np.array([-h[2], 0, h[0]])
                for e in (1, -1): bar(h * .52, h * (.82 + g * .7) + t * e * (.34 + g * .5), .07 + g, .03 + g * .8, y * sd * 1.02, cb)
            q = [h * (.27 + g) + np.array([0, y * sd * 1.3, 0]) for h in H6]; m.poly(q if sd > 0 else q[::-1], ca if g else I_LAV)
    finish(m)
    # mảnh băng nhọn hai đầu
    m = M('VfxShard'); q = [np.array([.34 * math.cos(TAU * i / 6), .25, .34 * math.sin(TAU * i / 6)]) for i in range(6)]; a, b = np.array([0, -1.25, 0]), np.array([0, 1.0, 0])
    for i in range(6):
        for tr, c in (((a, q[i], q[(i+1) % 6]), (I_CORE, I_LIGHT, I_MID)[i % 3]), ((b, q[(i+1) % 6], q[i]), (I_LIGHT, I_MID, I_DARK)[i % 3])):
            n = np.cross(tr[1] - tr[0], tr[2] - tr[0]); m.tri(*(tr if np.dot(n, sum(tr) / 3) > 0 else tr[::-1]), c)
    m.hull(.10, I_INK); finish(m)
    m = M('VfxMist'); cloud(m, (I_INK, I_LIGHT, I_CORE, I_MID)); finish(m)
    # tia sét: mỗi khớp là một xương nên gấp khúc sắc cạnh
    m = M('VfxBolt'); K = 10; rr = lambda i: .19 * min(1, .35 + i * .5, .35 + (K - 1 - i) * .35) if 0 < i < K - 1 else .02
    P = [np.array([0, i - (K - 1) / 2, 0]) for i in range(K)]; tube(m, P, [np.array([0, 0, 1.0])] * K, [rr(i) for i in range(K)], lambda i, k: S_CORE if k % 2 else S_LIGHT, 4)
    tube(m, P, [np.array([0, 0, 1.0])] * K, [rr(i) + .12 for i in range(K)], None, 4, hull=S_MID); tube(m, P, [np.array([0, 0, 1.0])] * K, [rr(i) + .21 for i in range(K)], None, 4, hull=S_INK)
    chain(m, K, P[0][1], P[-1][1])
    # quả cầu điện tròn có vành tia
    m = M('VfxOrb'); n = 8; pr = [(-1, 0), (-.62, .78), (.1, 1.0), (.72, .70), (1, 0)]
    RW = [[np.array([k * math.cos(TAU * i / n), k * math.sin(TAU * i / n), z]) * .5 for i in range(n)] for z, k in pr]
    for j in range(4):
        for i in range(n):
            for t in ((RW[j][i], RW[j][(i+1) % n], RW[j+1][i]), (RW[j][(i+1) % n], RW[j+1][(i+1) % n], RW[j+1][i])):
                nn = np.cross(t[1] - t[0], t[2] - t[0])
                if np.linalg.norm(nn) > 1e-6: m.tri(*(t if np.dot(nn, sum(t)) > 0 else t[::-1]), (S_MID, S_LIGHT, S_CORE, S_CORE)[j])
    m.hull(.10, S_INK)
    for i in range(3):
        a = TAU * i / 3; Q = [np.array([math.cos(a + x) * r, .1 * (-1) ** k, math.sin(a + x) * r]) for k, (x, r) in enumerate(((0, .62), (.22, 1.0), (.45, .78), (.7, 1.25)))]
        for k in range(3):
            n2 = np.array([math.cos(a + .35), 0, math.sin(a + .35)]) * (.12 if k < 2 else .02); n1 = np.array([math.cos(a + .35), 0, math.sin(a + .35)]) * .12
            both(m, [Q[k] - n1, Q[k+1] - n2, Q[k+1] + n2, Q[k] + n1], S_LIME)
    finish(m)

def build_small():
    m = M('VfxPetal')                                          # cánh hoa đào tàn lửa: khuyết đầu cánh, hai mặt, hơi cong
    O = [(0, -.5, 0), (.36, -.12, .10), (.34, .30, .14), (.10, .46, .06), (0, .30, .04), (-.10, .46, .06), (-.34, .30, .14), (-.36, -.12, .10)]
    for i in range(1, len(O) - 1): m.tri(O[0], O[i], O[i+1], PETAL); m.tri(*[(x, y, z - .03) for x, y, z in (O[0], O[i+1], O[i])], PETAL_D)
    m.tri((0, -.5, .03), (.10, 0, .12), (-.10, 0, .12), F_LIGHT); finish(m)

if __name__ == '__main__':
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for f in os.listdir(OUT):                                  # dọn mesh cũ không còn dùng
        if f.startswith('Vfx'): os.remove(os.path.join(OUT, f))
    build_funnel(); build_wind(); build_base(); build_drum(); build_hatch(); build_dragon(); build_dragon('VfxShade'); build_breath(); build_small()
    import aura_meshes; aura_meshes.build(sys.modules['__main__'])
    import spell_meshes; spell_meshes.build(sys.modules['__main__'])
    with open(os.path.join(OUT, 'VfxMeta.luau'), 'w') as fh:
        fh.write('-- Tự sinh bởi art/vfx/build_vfx.py, đừng sửa tay. size/center theo trục Roblox, đơn vị stud\nreturn {\n')
        for k, v in META.items():
            rest = ', rest = { ' + ', '.join('%.3f' % x for b in v['rest'] for x in b) + ' }' if v['rest'] else ''
            fh.write('\t%s = { size = { %.4f, %.4f, %.4f }, center = { %.4f, %.4f, %.4f }, tris = %d%s },\n' % (k, *v['size'], *v['center'], v['tris'], rest))
        fh.write('}\n')
    mat = bpy.data.materials.new('VfxFlat'); mat.use_nodes = True; nt = mat.node_tree; nt.nodes.clear()
    at = nt.nodes.new('ShaderNodeVertexColor'); at.layer_name = 'Col'; em = nt.nodes.new('ShaderNodeEmission'); ou = nt.nodes.new('ShaderNodeOutputMaterial')
    nt.links.new(at.outputs[0], em.inputs[0]); nt.links.new(em.outputs[0], ou.inputs[0])
    x = 0.0
    for k, o in BUILT.items():
        ob = o if o.type == 'MESH' else o.children[0]; ob.data.materials.append(mat); w = ob.dimensions.x; o.location = (x + w / 2, 0, 0); x += w + 4
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, 'art', 'vfx', 'VfxMeshes.blend'))
    print('TOTAL', sum(v['tris'] for v in META.values()))
