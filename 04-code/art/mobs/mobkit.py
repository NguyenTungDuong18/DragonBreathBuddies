"""Bộ dựng hình cho quái: khối dạng lưới (ống, lá) có xương, UV theo stud và ảnh nướng (màu, pháp tuyến, phát sáng, độ nhám).
Mỗi khối có một hàm sơn `paint(c)` chạy trên từng điểm ảnh, nên thớ, nứt, rêu nằm trong ảnh chứ không tốn tam giác.
Hệ trục Blender: trước -Y, trên +Z, 1 đơn vị = 1 stud. Chỉ phần AO, đóng gói và dựng object cần bpy."""
import math, os, sys, zlib, struct
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..'))

# ======================================================================= số
def rgb(h): h = h.lstrip('#'); return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])
def unit(v): v = np.asarray(v, float); return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)
def step(a, b, x): u = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1); return u * u * (3 - 2 * u)
def mix(a, b, k): return a + (b - a) * np.asarray(k, float)[..., None]  # màu a, b; k từng điểm
def _hash(i, j, k):
    h = (i.astype(np.int64) * 374761393 + j.astype(np.int64) * 668265263 + k.astype(np.int64) * 2147483647) & 0xffffffff
    h = ((h ^ (h >> 13)) * 1274126177) & 0xffffffff; return ((h ^ (h >> 16)) & 0xffff) / 65535.
def noise(x, y=0., z=0.):
    """nhiễu giá trị trơn 0..1"""
    x, y, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(y, float), np.asarray(z, float)); i, j, k = np.floor(x), np.floor(y), np.floor(z)
    f = [a - b for a, b in ((x, i), (y, j), (z, k))]; f = [t * t * (3 - 2 * t) for t in f]; o = 0
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1): o = o + _hash(i + a, j + b, k + c) * (f[0] if a else 1 - f[0]) * (f[1] if b else 1 - f[1]) * (f[2] if c else 1 - f[2])
    return o
def fbm(x, y=0., z=0., n=3): return sum(noise(x * 2 ** i + 7.3 * i, np.asarray(y) * 2 ** i, np.asarray(z) * 2 ** i) * .5 ** i for i in range(n)) / sum(.5 ** i for i in range(n))
def crack(x, y=0., z=0., w=.06):
    """vết nứt: 1 ở lòng nứt, tắt dần trong bề rộng w (đường đồng mức của nhiễu)"""
    return np.clip(1 - np.abs(fbm(x, y, z, 3) - .5) / w, 0, 1)
def curve(pts, n):
    """đường cong Catmull-Rom qua pts, lấy n điểm cách đều"""
    p = np.asarray(pts, float)
    if len(p) == 2: return p[0] + (p[1] - p[0]) * np.linspace(0, 1, n)[:, None]
    q = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]]); o = []
    for i in range(len(p) - 1):
        a, b, c, d = q[i:i + 4]; t = np.linspace(0, 1, 24, endpoint=False)[:, None]; o.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3))
    o = np.vstack(o + [p[-1:]]); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(o, axis=0), axis=1))]; g = np.linspace(0, s[-1], n)
    return np.stack([np.interp(g, s, o[:, k]) for k in range(3)], 1)

class Ctx:
    """dữ liệu từng điểm ảnh của một khối: P, N, s (stud dọc thớ), c (stud ngang thớ), t (0..1 dọc), x (-1..1 ngang), ao, seed"""

class Mesh:
    """Gom các khối. lod 0: bản đầy đủ. lod 1: bản gọn (ít đoạn hơn, bỏ mảnh vụn), cùng ô ảnh với bản đầy đủ."""
    def __init__(s, bones, lod=0): s.names = list(bones); s.lod = lod; s.scale = 1.; s.parts = []; s.k = 0; s.shared = {}; s.sizes = {}

    def weights(s, spec, P, t):
        nb = len(s.names); W = np.zeros((len(P), nb))
        if isinstance(spec, str): W[:, s.names.index(spec)] = 1; return W
        kind, *rest = spec
        if kind == 'hat': axis, marks = np.asarray(rest[0], float), rest[1]; x = P @ axis
        else: marks = rest[0]; x = np.asarray(t, float)
        marks = sorted(marks, key=lambda m: m[1]); pos = np.array([m[1] for m in marks])
        for k, m in enumerate(marks): e = np.zeros(len(pos)); e[k] = 1; W[:, s.names.index(m[0])] += np.interp(x, pos, e)
        return W

    def grid(s, P, UV, T, X, bone, paint, name, size, flip=False, closed=False, chart=None, small=False, hard=50):
        """P: lưới (hàng, cột, 3); UV: (hàng, cột, 2) theo stud trong ô size=(rộng, cao); chart: số hoặc tên khối đã có ô ảnh để dùng chung"""
        i = s.k; s.k += 1
        if isinstance(chart, str): chart = s.shared.setdefault(chart, (i, size))[0]
        if chart == i: chart = None
        elif chart is not None: UV = UV * np.array(s.sizes[chart]) / np.array(size)
        s.sizes[i] = size
        if s.lod and small: return i
        r, c = P.shape[:2]; a = np.arange(r * c).reshape(r, c); q = np.stack([a[:-1, :-1], a[:-1, 1:], a[1:, :-1], a[1:, 1:]], -1).reshape(-1, 4)
        F = np.vstack([q[:, [0, 1, 2]], q[:, [1, 3, 2]]]); V = P.reshape(-1, 3)
        if flip: F = F[:, ::-1]
        ar = np.linalg.norm(np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]), axis=1); F = F[ar > 1e-7]
        s.parts.append(dict(id=i, V=V, F=F, UV=UV.reshape(-1, 2), T=T.reshape(-1), X=X.reshape(-1), W=s.weights(bone, V, T.reshape(-1)), paint=paint, size=size, chart=i if chart is None else chart, name=name, seed=float(_hash(np.array(i), np.array(3), np.array(9))), hard=hard)); return i

    # ---- khối
    def tube(s, pts, rad, bone, paint, u=10, n=None, up=(0, 0, 1), flat=(1, 1), disp=None, thetas=None, caps=(True, True), jag=0., hollow=0., chart=None, small=False, lite=None, twist=0., hard=50):
        """ống dọc đường pts. rad: bán kính tại các điểm chia đều (nội suy). disp(t, góc, P) nhân vào bán kính. jag: đầu ngọn vỡ lởm chởm
        cao thấp chừng này; hollow: đầu ngọn rỗng sâu chừng này. góc 0 nằm phía up."""
        n = n or max(3, len(pts)); lite_n, lite_u = lite or (max(3, round(n * .5)), max(4, round(u * .55)))
        if s.lod: n, u = lite_n, lite_u; thetas = None
        ctr = curve(pts, n); t = np.linspace(0, 1, n); rad = np.asarray(rad, float); r = np.interp(t, np.linspace(0, 1, len(rad)), rad) if rad.ndim else np.full(n, float(rad))
        T = unit(np.gradient(ctr, axis=0)); N0 = np.asarray(up, float); N0 = N0 - T[0] * (N0 @ T[0]); N0 = N0 if np.linalg.norm(N0) > 1e-4 else np.cross(T[0], (1, .3, 0)); Ns = [unit(N0)]
        for i in range(1, n): Ns.append(unit(Ns[-1] - T[i] * (Ns[-1] @ T[i])))
        Ns = np.array(Ns); Bs = np.cross(T, Ns); th = np.linspace(-np.pi, np.pi, u + 1) if thetas is None else np.asarray(thetas, float); u = len(th) - 1
        tt, hh = np.meshgrid(t, th, indexing='ij'); ang = hh + twist * tt; R = np.repeat(r[:, None], u + 1, 1); dirs = Ns[:, None] * np.cos(ang)[..., None] * flat[0] + Bs[:, None] * np.sin(ang)[..., None] * flat[1]
        if disp is not None: R = R * disp(tt, hh, ctr[:, None] + dirs * R[..., None])
        P = ctr[:, None] + dirs * R[..., None]
        L = np.linalg.norm(np.diff(ctr, axis=0), axis=1).sum(); rm = max(r.max() * (flat[0] + flat[1]) / 2, .02); size = (2 * np.pi * rm, L)
        saw = 0
        if jag:
            j = np.random.RandomState(s.k * 13 + 5).rand(u + 1) if not s.lod else np.array([(k % 2) * .8 for k in range(u + 1)], float); j[-1] = j[0]; saw = (j - .35) * jag; P[-1] += T[-1] * saw[:, None]; size = (size[0], L + jag)
        UV = np.stack([(hh - th[0]) / (th[-1] - th[0]) * size[0], tt * L], -1)
        if jag: UV[-1, :, 1] += saw
        k = s.grid(P, UV, tt, hh / np.pi, bone, paint, 'tube', size, chart=chart, small=small, hard=hard)
        def cap(e, sg, depth):
            row = P[e]; c = row[:-1].mean(0) + T[e] * sg * -depth; G = np.stack([row, c + (row - c) * (.72 if depth else .5) , np.repeat(c[None], u + 1, 0)])
            if depth: G[1] = row - dirs[e] * R[e][:, None] * .28 - T[e] * sg * depth * .25
            rc = R[e].max(); uv = np.stack([rc * 1.05 + np.stack([np.cos(th), np.sin(th)], 1) * f * rc for f in (1, .6, 0)]); TT = np.full((3, u + 1), t[e]) ; XX = np.repeat(np.array([[1.], [.6], [0]]), u + 1, 1)
            s.grid(G, uv, TT, XX, bone, lambda c_: paint(c_, cap=True), 'cap', (2.1 * rc, 2.1 * rc), flip=sg < 0, small=small, hard=40, chart=chart + '^' if isinstance(chart, str) else None)
        if caps[0] and r[0] > 1e-3: cap(0, -1, 0)
        if caps[1] and r[-1] > 1e-3: cap(n - 1, 1, hollow)
        return k

    def blade(s, pts, w, bone, paint, nrm, thick=.06, cup=0., n=6, m=2, jag=0., back=True, chart=None, small=False, ridge=1., split=0., lite_n=None):
        """lá, bẹ, lông, dăm: bản cong dọc pts, rộng w (nửa bề ngang tại các điểm chia đều), mặt ngoài quay về nrm, gờ sống giữa dày thick,
        mép mỏng; cup: mép cong vào; jag: mép sứt; split: chẻ đầu ngọn"""
        k0 = s.k; rs = np.random.RandomState(k0 * 31 + 3)
        if s.lod: n, m = lite_n or max(3, (n + 1) // 2), 1
        ctr = curve(pts, n); t = np.linspace(0, 1, n); w = np.asarray(w, float); hw = np.interp(t, np.linspace(0, 1, len(w)), w); T = unit(np.gradient(ctr, axis=0)); nr = np.asarray(nrm, float); nr = np.repeat(nr[None], n, 0) if nr.ndim == 1 else np.stack([np.interp(t, np.linspace(0, 1, len(nr)), nr[:, k]) for k in range(3)], 1)
        nr = unit(nr - T * (nr * T).sum(1, keepdims=True)); side = np.cross(T, nr); x = np.linspace(-1, 1, 2 * m + 1); E = np.ones((n, len(x)))
        if jag and not s.lod: E[1:-1, 0] -= rs.rand(n - 2) * jag; E[1:-1, -1] -= rs.rand(n - 2) * jag
        off = x[None] * hw[:, None] * E; L = np.linalg.norm(np.diff(ctr, axis=0), axis=1).sum(); h = np.minimum(thick, hw * .8)[:, None] * (1 - np.abs(x[None])) ** ridge - cup * hw[:, None] * x[None] ** 2
        P = ctr[:, None] + side[:, None] * off[..., None] + nr[:, None] * h[..., None]
        if split and not s.lod: P[-1] += T[-1] * (np.abs(x) * split)[:, None]; P[-1] += side[-1] * (x * hw.max() * .45)[:, None]
        tt, xx = np.meshgrid(t, x, indexing='ij'); W = hw.max() + .001; UV = np.stack([off + W, tt * L], -1); size = (2 * W, L)
        k = s.grid(P, UV, tt, xx, bone, paint, 'blade', size, chart=chart, small=small, hard=65)
        if back:
            hb = -np.minimum(thick, hw * .8)[:, None] * .45 * (1 - np.abs(x[None])) - cup * hw[:, None] * x[None] ** 2; Q = P + nr[:, None] * (hb - h)[..., None]
            s.grid(Q, UV, tt, xx, bone, paint, 'back', size, flip=True, chart=s.shared[chart][0] if isinstance(chart, str) else k if chart is None else chart, small=small, hard=65)
        return k

    def horn(s, pts, r, bone, paint, u=6, n=5, small=False, chart=None, flat=(1, 1), up=(0, 0, 1), lite=None, tipr=0.):
        """vuốt, răng, gai, rễ: ống thon nhọn dần"""
        return s.tube(pts, [r, r * .86, r * .55, tipr], bone, paint, u=u, n=n, caps=(False, False), small=small, chart=chart, flat=flat, up=up, lite=lite or (3, 4))

    # ---- pháp tuyến theo góc gắt
    def corners(s):
        """mọi góc tam giác: vị trí, pháp tuyến, uv (stud), trọng số, khối"""
        out = []
        for p in s.parts:
            V, F = p['V'], p['F']; fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); fu = unit(fn); _, wid = np.unique(np.round(V, 4), axis=0, return_inverse=True); wid = wid.reshape(-1); lim = math.cos(math.radians(p['hard'])); N = np.zeros((len(F), 3, 3)); at = [[] for _ in range(wid.max() + 1)]
            for f, tri in enumerate(wid[F]):
                for q in tri: at[q].append(f)
            for f, tri in enumerate(wid[F]):
                for k, q in enumerate(tri): l = at[q]; g = [i for i in l if fu[i] @ fu[f] > lim]; N[f, k] = fn[g].sum(0)
            p['CN'] = unit(N); out.append(p)
        return out

# ======================================================================= ô ảnh và nướng
def pack(sizes, S, pad):
    """xếp ô chữ nhật (stud) vào ảnh S: chọn mật độ lớn nhất vừa. Trả về mật độ, vị trí, có xoay không"""
    order = sorted(range(len(sizes)), key=lambda i: -max(sizes[i])); rot = [w > h for w, h in sizes]
    def tryit(d):
        sky = np.zeros(S, int); pos = {}
        for i in order:
            w, h = sizes[i]; w, h = (h, w) if rot[i] else (w, h); w, h = int(math.ceil(w * d)) + 2 * pad, int(math.ceil(h * d)) + 2 * pad
            if w > S or h > S: return None
            best = None; top = np.lib.stride_tricks.sliding_window_view(sky, w).max(1); x = int(np.argmin(top)); y = int(top[x])
            if y + h > S: return None
            sky[x:x + w] = y + h; pos[i] = (x + pad, y + pad)
        return pos
    lo, hi = 2., 400.
    for _ in range(24):
        mid = (lo + hi) / 2; p = tryit(mid)
        if p: lo, best = mid, p
        else: hi = mid
    return lo, best, rot

def spread(mask, arrs, it):
    """loang màu ra ngoài mép ô để lọc ảnh không lem nền"""
    mask = mask.copy()
    for _ in range(it):
        acc = [np.zeros_like(a) for a in arrs]; cnt = np.zeros(mask.shape)
        for dy, dx in ((0, 1), (1, 0), (0, -1), (-1, 0)):
            m = np.roll(mask, (dy, dx), (0, 1)); cnt += m
            for a, b in zip(arrs, acc): b += np.roll(a, (dy, dx), (0, 1)) * (m[..., None] if a.ndim == 3 else m)
        new = (cnt > 0) & ~mask
        for a, b in zip(arrs, acc): a[new] = b[new] / (cnt[new][:, None] if a.ndim == 3 else cnt[new])
        mask |= new
    return mask

def layout(Ms, S, base=1024, pad=4):
    """xếp ô của nhiều con vào chung một ảnh, ở cỡ base rồi co về S nên ảnh cỡ nào cũng dùng chung một UV. Trả về mỗi con một bảng ô"""
    own = [(m, p) for m, M in enumerate(Ms) for p in M.parts if p['chart'] == p['id']]; d, pos, rot = pack([p['size'] for _, p in own], base, pad); k = S / base; out = [{} for _ in Ms]
    for i, (m, p) in enumerate(own): out[m][p['id']] = ((pos[i][0] * k, pos[i][1] * k), rot[i], p['size'])
    return [(d * k, table) for table in out]
def to_px(p, lay):
    d, table = lay; (x, y), r, (w, h) = table[p['chart']]; uv = p['UV'] * d; uv = np.stack([uv[:, 1], w * d - uv[:, 0]], 1) if r else uv; return uv + [x, y]

def bake(M, S, reach=1.2, lay=None):
    """nướng ảnh S×S: màu sRGB, pháp tuyến tiếp tuyến (x, y), phát sáng, nhám. reach: tầm dò AO (stud)"""
    from mathutils.bvhtree import BVHTree
    from mathutils import Vector
    parts = M.corners(); lay = lay or layout([M], S)[0]; tri_id = np.full((S, S), -1); own = [p for p in parts if p['chart'] == p['id']]
    att = {k: np.zeros((S, S) + ((3,) if k in 'PN' else ())) for k in ('P', 'N', 's', 'c', 't', 'x')}; pid = np.full((S, S), -1)
    for k, p in enumerate(own):
        px = to_px(p, lay); F = p['F']; A = px[F]
        for f in range(len(F)):
            a, b, c = A[f]; x0, y0 = np.floor(A[f].min(0) - .5).astype(int); x1, y1 = np.ceil(A[f].max(0) + .5).astype(int); x0, y0 = max(x0, 0), max(y0, 0); x1, y1 = min(x1, S - 1), min(y1, S - 1); det = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
            if abs(det) < 1e-9: continue
            X, Y = np.meshgrid(np.arange(x0, x1 + 1) + .5, np.arange(y0, y1 + 1) + .5); l1 = ((X - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (Y - a[1])) / det; l2 = ((b[0] - a[0]) * (Y - a[1]) - (X - a[0]) * (b[1] - a[1])) / det; l0 = 1 - l1 - l2; e = -.02
            m = (l0 >= e) & (l1 >= e) & (l2 >= e)
            if not m.any(): continue
            yy, xx = (Y[m] - .5).astype(int), (X[m] - .5).astype(int); L = np.stack([l0[m], l1[m], l2[m]], 1); i = F[f]; pid[yy, xx] = k
            att['P'][yy, xx] = L @ p['V'][i]; att['N'][yy, xx] = L @ p['CN'][f]; att['t'][yy, xx] = L @ p['T'][i]; att['x'][yy, xx] = L @ p['X'][i]; att['c'][yy, xx] = L @ p['UV'][i, 0]; att['s'][yy, xx] = L @ p['UV'][i, 1]
    mask = pid >= 0; N = unit(att['N'])
    # AO: dò tia ở lưới thưa rồi nội suy
    allV = np.vstack([p['V'] for p in parts]); base = np.cumsum([0] + [len(p['V']) for p in parts]); allF = np.vstack([p['F'] + b for p, b in zip(parts, base)]); tree = BVHTree.FromPolygons(allV.tolist(), allF.tolist()); g = 4 if S <= 512 else 6
    n = 28; i = np.arange(n) + .5; cz = np.sqrt(1 - i / n); sz = np.sqrt(i / n); ph = i * 2.399963; D = np.stack([sz * np.cos(ph), sz * np.sin(ph), cz], 1)
    small = np.zeros((S // g + 1, S // g + 1)); sm = np.zeros(small.shape, bool)
    for y in range(small.shape[0]):
        for x in range(small.shape[1]):
            blk = mask[y * g:(y + 1) * g, x * g:(x + 1) * g]
            if not blk.any(): continue
            q = np.argwhere(blk); yy, xx = q[len(q) // 2] + (y * g, x * g); nn = N[yy, xx]; pp = att['P'][yy, xx] + nn * .012; a = np.cross(nn, (.31, .77, .55)); a /= np.linalg.norm(a); b = np.cross(nn, a); R = np.stack([a, b, nn]); o = 0.; v = Vector(pp)
            for dd in D @ R:
                h = tree.ray_cast(v, Vector(dd), reach)[3]
                if h is not None: o += (1 - h / reach) ** .7
            small[y, x] = 1 - o / n; sm[y, x] = True
    spread(sm, [small], 3); yy, xx = np.mgrid[0:S, 0:S]; fy, fx = np.clip((yy + .5) / g - .5, 0, small.shape[0] - 1.01), np.clip((xx + .5) / g - .5, 0, small.shape[1] - 1.01); iy, ix = fy.astype(int), fx.astype(int); fy -= iy; fx -= ix
    ao = (small[iy, ix] * (1 - fx) + small[iy, ix + 1] * fx) * (1 - fy) + (small[iy + 1, ix] * (1 - fx) + small[iy + 1, ix + 1] * fx) * fy; ao = np.clip(ao, 0, 1)
    shared = {v[0] for v in M.shared.values()}; col = np.zeros((S, S, 3)); H = np.zeros((S, S)); emi = np.zeros((S, S)); rgh = np.ones((S, S))
    for k, p in enumerate(own):
        m = pid == k
        if not m.any(): continue
        if p['id'] in shared: ao[m] = np.maximum(ao[m], .6)  # ô dùng chung cho nhiều khối: hốc tối của khối đầu không đúng cho các khối kia
        c = Ctx(); c.P, c.N, c.s, c.c, c.t, c.x, c.ao, c.seed = att['P'][m], N[m], att['s'][m], att['c'][m], att['t'][m], att['x'][m], ao[m], p['seed']; c.w, c.h = p['size']; c.k = p['seed'] * 61.7
        C, h, e, r = p['paint'](c); col[m] = C; H[m] = h; emi[m] = e; rgh[m] = r
    # gộp AO: hốc ngả tím lạnh, chỗ hở ngả sáng; ánh trời nhẹ từ trên
    k = np.clip(ao, 0, 1) ** 1.25; sky = .84 + .2 * (N[..., 2] * .5 + .5); shade = 1.28 * (.24 + .76 * k)[..., None] * sky[..., None]; cold = np.array([.80, .84, 1.0]); col = col * shade * (cold + (1 - cold) * k[..., None]) * (1 - emi[..., None]) + col * emi[..., None]
    # Studio tương phản gắt hơn Blender: nâng vùng tối (giữ sắc độ), chân hơi chìm vào đất
    lum = np.maximum(col.max(-1), .004); z = att['P'][..., 2]; low, top = z[mask].min(), z[mask].max(); lift = 1.04 * lum ** -.2 * (.86 + .14 * step(0, .4, (z - low) / (top - low))); col = np.clip(col * (lift * (1 - emi) + emi)[..., None], 0, 1)
    spread(mask, [H], 3); d = lay[0]; gy, gx = np.gradient(H); nx, ny = -gx * d, gy * d; ln = np.sqrt(nx ** 2 + ny ** 2 + 1); nx, ny = nx / ln, ny / ln
    nx[~mask] = ny[~mask] = 0; full = spread(mask, [col, nx, ny, emi, rgh], 5); avg = col[mask].mean(0); col[~full] = avg
    return dict(S=S, lay=lay, col=col, nx=nx, ny=ny, emi=emi, rgh=rgh, density=d, used=mask.mean(), parts=parts, mask=mask, full=full)

def merge(Bs):
    """gộp ảnh của các con cùng nằm trên một tờ; mép loang không được đè lên ô của con khác"""
    out = dict(Bs[0]); taken = np.any([B['mask'] for B in Bs], 0)
    for k in ('col', 'nx', 'ny', 'emi', 'rgh'):
        a = out[k] = Bs[0][k].copy()
        for B in Bs[1:]: a[B['full'] & ~taken] = B[k][B['full'] & ~taken]
        for B in Bs: a[B['mask']] = B[k][B['mask']]
    return out

def flatten(M, B, colors):
    """gộp mọi khối thành mảng góc: P, N, màu, UV 0..1, trọng số, tam giác. colors: lấy màu đỉnh từ ảnh (bản không dùng ảnh), không thì trắng"""
    S = B['S']; P, N, K, U, W = [], [], [], [], []; blur = B['col']
    for _ in range(3): blur = (blur + np.roll(blur, 1, 0) + np.roll(blur, -1, 0) + np.roll(blur, 1, 1) + np.roll(blur, -1, 1)) / 5
    for p in M.corners():
        F = p['F'].reshape(-1); px = to_px(p, B['lay']); P.append(p['V'][F] * M.scale); N.append(p['CN'].reshape(-1, 3)); U.append(px[F] / S); W.append(p['W'][F])
        q = np.clip(px[F], 1, S - 2).astype(int); K.append(blur[q[:, 1], q[:, 0]] if colors else np.ones((len(F), 3)))
    P, N, K, U, W = map(np.vstack, (P, N, K, U, W)); o = np.argsort(-W, 1)[:, 4:]; np.put_along_axis(W, o, 0, 1); W[W < .012] = 0; W /= np.maximum(W.sum(1, keepdims=True), 1e-9)
    return P, N, K, U, W

def png(path, a):
    a = np.clip(np.round(a * 255), 0, 255).astype(np.uint8); h, w, c = a.shape; raw = np.hstack([np.zeros((h, 1), np.uint8), a.reshape(h, -1)]).tobytes(); ck = lambda t, d: struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d))
    open(path, 'wb').write(b'\x89PNG\r\n\x1a\n' + ck(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, {1: 0, 3: 2, 4: 6}[c], 0, 0, 0)) + ck(b'IDAT', zlib.compress(raw, 6)) + ck(b'IEND', b''))
