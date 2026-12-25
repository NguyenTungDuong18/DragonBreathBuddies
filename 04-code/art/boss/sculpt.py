"""Bộ nặn gỗ cho Mộc Tinh và đồ đi kèm: chạy trong Blender (cần numpy, openvdb, bpy).
 Prim (Tube, Ball) = trường khoảng cách có thớ vỏ; Chunk = nhiều Prim hòa vào nhau, khoét lỗ, nứt -> lưới -> tỉa về đúng số tam giác.
 Mỗi đỉnh lấy xương, màu từ Prim gần nhất; màu nướng: khe tối, cạnh mòn, rêu mặt trên, vệt ẩm, bóng khuất (AO).
 Hệ trục Blender: trước -Y, trên +Z, trái của boss là +X, 1 đơn vị = 1 stud. Ảnh nướng: skin.py."""
import numpy as np, bpy, openvdb
from boss_geo import unit, sstep, bez

def hexc(h): return np.array([int(h[i:i+2], 16)/255 for i in (0, 2, 4)])
# (khe sâu, thân, mặt vỏ, cạnh mòn)
MAT = {k: np.array([hexc(c) for c in v]) for k, v in dict(
    bark=('0B0807', '2F2722', '54473A', '94866E'), dark=('080606', '241C1A', '3D322B', '6E5E4C'), root=('100B09', '3C3128', '66563F', 'A8946F'),
    pale=('33261A', '8A7350', 'B79C6E', 'DCC596'), bamboo=('12110B', '38382A', '5E5C40', '938C68'), void=('08050D', '1B1226', '32204A', '5C3C86'),
    bronze=('0B1715', '20423C', '4A7A69', 'B5A468'), shelf=('3A2618', '8B6137', 'BC9156', 'E4CB96')).items()}
MOSS = np.array([hexc('171D12'), hexc('2F3A20'), hexc('566036')]); LICHEN = hexc('8B9478'); WET = hexc('1D1815')

# ---------------------------------------------------------------- nhiễu
_T = {}
def noise2(x, y, px, seed=0):
    """nhiễu giá trị 2 chiều, lặp theo x với chu kỳ nguyên px"""
    if seed not in _T: _T[seed] = np.random.default_rng(seed+99).random((64, 256)).astype(np.float32)
    t = _T[seed]; xi, yi = np.floor(x).astype(int), np.floor(y).astype(int); fx, fy = sstep(x-xi), sstep(y-yi); a, b = xi % px % 64, (xi+1) % px % 64; c, d = yi % 256, (yi+1) % 256
    return (t[a, c]*(1-fx)+t[b, c]*fx)*(1-fy)+(t[a, d]*(1-fx)+t[b, d]*fx)*fy
def noise3(P, f, seed=0):
    """nhiễu 3 chiều rẻ: trung bình ba lát"""
    x, y, z = (P*f).T; return (noise2(x+z*.37, y+9.1, 64, seed)+noise2(y+x*.41, z+3.7, 64, seed+1)+noise2(z+y*.29, x+5.3, 64, seed+2))/3
def bark_disp(s, a, r, seed, cell=.95):
    """độ nhô của vỏ (-1..1): mảng vỏ dài theo thớ, khe sâu lượn, khe ngang gãy"""
    n = np.maximum(4, np.round(2*np.pi*r/cell)).astype(int); n = int(n) if np.ndim(n) == 0 else n; x = a/(2*np.pi)*n
    w = noise2(x, s*.55, n, seed+3); v = noise2(x*1.0+w*.0, s*.42+w*.8, n, seed); ridge = np.abs(2*v-1)                       # 0 ở khe
    v2 = noise2(x*2, s*.8, n*2, seed+1); plate = np.clip((ridge-.05)/.2, 0, 1); cross = np.clip((np.abs(2*noise2(x*.5+7, s*1.1, max(n//2, 2), seed+2)-1)-.03)/.12, 0, 1); fine = np.clip(np.abs(2*v2-1)/.25, 0, 1)
    return plate*1.55-1.1+.4*fine*plate-.2*(1-cross)*plate

# ---------------------------------------------------------------- hình gốc
class Tube:
    """thân, cành, rễ: ống tròn theo đường path, bán kính r[], vỏ nứt cao bark"""
    def __init__(s, path, r, W, mat='bark', bark=.16, k=.35, seed=0, step=.55, cell=.95, moss=1., raw=False):
        path = np.asarray(path, float); L = np.linalg.norm(np.diff(path, axis=0), axis=1).sum(); n = max(4, int(L/step)+1); s.p = path if raw else bez(path, n); n = len(s.p)
        s.r = np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(np.atleast_1d(r))), np.atleast_1d(r)) if len(np.atleast_1d(r)) > 1 else np.full(n, float(np.ravel(r)[0]))
        s.S = np.r_[0, np.cumsum(np.linalg.norm(np.diff(s.p, axis=0), axis=1))]; s.W, s.mat, s.bark, s.k, s.seed, s.cell, s.moss = W, mat, bark, k, seed, cell, moss
        T = unit(np.gradient(s.p, axis=0)); u = np.array([.31, 1., .17]); s.U = np.zeros_like(T)
        for i in range(n): u = unit(u-(u@T[i])*T[i]); s.U[i] = u
        s.B = np.cross(T, s.U); s.rm = max(s.r.mean(), .12)
    def box(s, m): return (s.p-s.r[:, None]).min(0)-m, (s.p+s.r[:, None]).max(0)+m
    def seg(s, i, P):
        a, ab = s.p[i], s.p[i+1]-s.p[i]; q = P-a; t = np.clip(q@ab/max(ab@ab, 1e-9), 0, 1); q = q-t[..., None]*ab; d = np.linalg.norm(q, axis=-1)-(s.r[i]+(s.r[i+1]-s.r[i])*t)
        U = s.U[i]*(1-t[..., None])+s.U[i+1]*t[..., None]; B = s.B[i]*(1-t[..., None])+s.B[i+1]*t[..., None]; return d, s.S[i]+t*(s.S[i+1]-s.S[i]), np.arctan2((q*B).sum(-1), (q*U).sum(-1))
    def eval(s, P):
        d = np.full(len(P), 1e3); S = np.zeros(len(P)); A = np.zeros(len(P))
        for i in range(len(s.p)-1):
            dd, ss, aa = s.seg(i, P); m = dd < d; d[m] = dd[m]; S[m] = ss[m]; A[m] = aa[m]
        return d, S, A
    def disp(s, S, A): return s.bark*1.45*np.minimum(1, np.interp(S, s.S, s.r)/.6)*bark_disp(S, A, s.rm, s.seed, s.cell) if s.bark else 0.
class Ball:
    """u bướu, khối đầu: elip có xoay"""
    def __init__(s, c, r, W, mat='bark', bark=.14, k=.5, R=None, seed=0, moss=1.):
        s.c, s.rad, s.W, s.mat, s.bark, s.k, s.seed, s.moss = np.asarray(c, float), np.broadcast_to(np.asarray(r, float), 3), W, mat, bark, k, seed, moss
        s.R = np.eye(3) if R is None else np.asarray(R); s.rm = float(np.mean(s.rad)); s.cell = .95
    def box(s, m): return s.c-s.rad.max()-m, s.c+s.rad.max()+m
    def eval(s, P):
        q = (P-s.c)@s.R; k0 = np.linalg.norm(q/s.rad, axis=-1); k1 = np.linalg.norm(q/s.rad**2, axis=-1); d = np.where(k0 < 1e-3, -s.rad.min(), k0*(k0-1)/np.maximum(k1, 1e-6)); return d, q[..., 2]+50, np.arctan2(q[..., 1], q[..., 0])
    disp = lambda s, S, A: s.bark*1.45*bark_disp(S, A, s.rm, s.seed, s.cell) if s.bark else 0.
def smin(a, b, k):
    h = np.maximum(k-np.abs(a-b), 0)/k; return np.minimum(a, b)-h*h*k*.25

class Grid:
    def __init__(s, lo, hi, h): s.h, s.lo = h, np.floor(np.asarray(lo)/h)*h; s.n = np.ceil((np.asarray(hi)-s.lo)/h).astype(int)+1; s.f = np.full(s.n, 3., np.float32)
    def win(s, lo, hi):
        a = np.maximum(((lo-s.lo)/s.h).astype(int), 0); b = np.minimum(((hi-s.lo)/s.h).astype(int)+2, s.n); return a, b
    def pts(s, a, b): return np.stack(np.meshgrid(*[s.lo[i]+s.h*np.arange(a[i], b[i]) for i in range(3)], indexing='ij'), -1)
    def put(s, p, bark=True, sub=False, k=None):
        m = .9; lo, hi = p.box(m); a, b = s.win(lo, hi)
        if (b <= a).any(): return
        sh = tuple(b-a); sl = tuple(slice(x, y) for x, y in zip(a, b))
        if isinstance(p, Tube):
            d = np.full(sh, 3., np.float32); S = np.zeros(sh, np.float32); A = np.zeros(sh, np.float32)
            for i in range(len(p.p)-1):
                r = max(p.r[i], p.r[i+1])+m; c, e = s.win(np.minimum(p.p[i], p.p[i+1])-r, np.maximum(p.p[i], p.p[i+1])+r); c = np.maximum(c, a); e = np.minimum(e, b)
                if (e <= c).any(): continue
                w = tuple(slice(x-y, z-y) for x, y, z in zip(c, a, e)); dd, ss, aa = p.seg(i, s.pts(c, e)); mm = dd < d[w]; d[w] = np.where(mm, dd, d[w]); S[w] = np.where(mm, ss, S[w]); A[w] = np.where(mm, aa, A[w])
        else: d, S, A = p.eval(s.pts(a, b))
        if bark and p.bark:
            near = d < .8; q = np.zeros(sh, np.float32); q[near] = p.disp(S[near], A[near]); d = d-q
        s.f[sl] = np.maximum(s.f[sl], -d) if sub and not k else -smin(-s.f[sl], d, k) if sub else smin(s.f[sl], d, p.k)
    def at(s, P):
        q = np.clip((P-s.lo)/s.h, 0, np.array(s.n)-1.001); i = q.astype(int); t = q-i; r = 0
        for c in range(8):
            o = np.array([c & 1, c >> 1 & 1, c >> 2]); w = np.prod(np.where(o, t, 1-t), 1); j = i+o; r = r+w*s.f[j[:, 0], j[:, 1], j[:, 2]]
        return r
    def blur(s, n):
        g = Grid.__new__(Grid); g.h, g.lo, g.n = s.h, s.lo, s.n; f = s.f
        for ax in range(3):
            c = np.cumsum(np.concatenate([np.repeat(f.take([0], ax), n+1, ax), f, np.repeat(f.take([-1], ax), n, ax)], ax), ax, dtype=np.float64); m = f.shape[ax]
            f = ((c.take(range(2*n+1, 2*n+1+m), ax)-c.take(range(0, m), ax))/(2*n+1)).astype(np.float32)
        g.f = f; return g

class Soup:
    """tam giác đã có màu, UV, xương; gom nhiều mảnh vào một lớp"""
    def __init__(s, bones): s.names = [b[0] for b in bones]; s.V, s.F, s.N, s.C, s.UV, s.W, s.src, s.v0 = [], [], [], [], [], [], [], []; s.n = 0
    def weights(s, W, V):
        if callable(W): return W(V)
        if isinstance(W, np.ndarray): return np.broadcast_to(W, (len(V), len(s.names)))
        R = np.zeros((len(V), len(s.names)))
        for k, x in ({W: 1.} if isinstance(W, str) else W).items(): R[:, s.names.index(k)] = x
        return R
    def add(s, V, F, C, W, UV=None, sharp=45., N=None, src=None):
        """V, F; C màu đỉnh (n,3) hoặc một màu; sharp: góc gập thì tách pháp tuyến; src: (Chunk, thớ của từng mặt, độ thoáng) để nướng ảnh, hoặc 'leaf'"""
        V = np.asarray(V, float); F = np.asarray(F, int); a, b, c = V[F[:, 0]], V[F[:, 1]], V[F[:, 2]]; fn = np.cross(b-a, c-a); ar = np.linalg.norm(fn, axis=1); k = ar > 1e-9; F, fn = F[k], fn[k]; un = unit(fn)
        s.V.append(V); s.F.append(F+s.n); s.v0.append(s.n); s.n += len(V); s.C.append(np.broadcast_to(np.asarray(C, float), V.shape)[F]); s.W.append(s.weights(W, V))
        s.UV.append(np.zeros((len(F), 3, 2)) if UV is None else (UV[k] if UV.ndim == 3 else UV[F])); s.N.append(corner_normals(len(V), F, fn, un, sharp, N)); s.src.append((src[0], src[1][k], src[2]) if isinstance(src, tuple) else src)
    def tri(s): return sum(map(len, s.F))
def corner_normals(nv, F, fn, un, sharp, N=None):
    """pháp tuyến góc: gộp các mặt quanh đỉnh lệch dưới `sharp` độ"""
    if N is None: N = np.zeros((nv, 3)); [np.add.at(N, F[:, i], fn) for i in range(3)]
    N = unit(N)[F]; bad = (N*un[:, None]).sum(2) < np.cos(np.radians(sharp)); mix = unit(N+un[:, None]*1.2); return np.where(bad[..., None], mix, N)
def ao(P, N, field, reach=1., seed=0):
    """độ thoáng 0..1: 22 tia bán cầu đi qua trường khoảng cách, cộng mặt đất"""
    rng = np.random.default_rng(seed); d = unit(rng.normal(size=(22, 3))); out = np.zeros(len(P)); tot = np.zeros(len(P))
    for v in d:
        c = N@v; v = np.where(c[:, None] < 0, -v, v); w = np.abs(c); vis = np.ones(len(P))
        for t in (.7, 1.5, 2.8, 4.5, 7.):
            t *= reach; q = P+N*.25+v*t; vis = np.minimum(vis, np.clip(field.at(q)/(.3*t)+.25, 0, 1)); vis = np.minimum(vis, np.clip(q[:, 2]/(.4*t)+.6, .15, 1))
        out += vis*w; tot += w
    return out/np.maximum(tot, 1e-6)

class Chunk:
    def __init__(s, h=.17): s.h, s.add, s.cut, s.veins = h, [], [], []
    def tube(s, *a, **k): s.add.append(Tube(*a, **k)); return s.add[-1]
    def ball(s, *a, **k): s.add.append(Ball(*a, **k)); return s.add[-1]
    def crack(s, path, r, W):
        """khe nứt bám mặt gỗ (tự hít vào bề mặt lúc nặn); đường khe giữ ở s.veins để đặt mạch sáng"""
        s.veins.append([path, r, W])
    def hole(s, c, r, R=None, k=.3): s.cut.append((Ball(c, r, 'Root', bark=0, R=R), k))
    def mesh(s, tris, focus=None):
        """nặn, tỉa còn `tris` tam giác. focus(V) -> 0..1: chỗ cần giữ chi tiết"""
        lo = np.min([p.box(.6)[0] for p in s.add], 0); hi = np.max([p.box(.6)[1] for p in s.add], 0); g = Grid(lo, hi, s.h)
        for p in s.add: g.put(p)
        for p, k in s.cut: g.put(p, sub=True, k=k)
        for i, (path, r, W) in enumerate(s.veins):
            q = bez(path, 16); q[1:-1] += np.random.default_rng(i).normal(size=(14, 3))*.16
            for _ in range(12): d = np.stack([g.at(q+e*.15)-g.at(q-e*.15) for e in np.eye(3)], 1); n = unit(d); q = q-n*np.clip(g.at(q), -.4, .4)[:, None]*.7
            s.veins[i] = (q-n*.1, r, W); g.put(Tube(q, r, 'Root', bark=0, step=.3), sub=True, k=.12)
        s.g = g; f = openvdb.FloatGrid(3.); f.copyFromArray(np.ascontiguousarray(np.clip(g.f, -3, 3))); P, T, Q = f.convertToPolygons(isovalue=0., adaptivity=0.)
        F = np.concatenate([np.asarray(T, int).reshape(-1, 3), np.asarray(Q, int)[:, [0, 1, 2]], np.asarray(Q, int)[:, [0, 2, 3]]]); V = P*g.h+g.lo; V, F = largest(V, F); s.full = (V, F)
        return s.lod(tris, focus)
    def lod(s, tris, focus=None):
        V, F = s.full; me = bpy.data.meshes.new('c'); me.vertices.add(len(V)); me.vertices.foreach_set('co', V.astype(np.float32).ravel()); me.loops.add(len(F)*3); me.loops.foreach_set('vertex_index', F.astype(np.int32).ravel()); me.polygons.add(len(F)); me.polygons.foreach_set('loop_start', np.arange(len(F), dtype=np.int32)*3); me.update()
        o = bpy.data.objects.new('c', me); bpy.context.scene.collection.objects.link(o); m = o.modifiers.new('d', 'DECIMATE'); m.ratio = min(1, tris/len(F)); m.use_collapse_triangulate = True
        if focus is not None:
            gr = o.vertex_groups.new(name='w'); w = np.clip(1-focus(V), 0, 1)
            for lv in range(11): idx = np.nonzero(np.round(w*10) == lv)[0]; gr.add(idx.tolist(), lv/10, 'REPLACE') if len(idx) else None
            m.vertex_group = 'w'; m.vertex_group_factor = 1.
        ev = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); ev.calc_loop_triangles(); W = np.empty(len(ev.vertices)*3, np.float32); ev.vertices.foreach_get('co', W); T = np.empty(len(ev.loop_triangles)*3, np.int32); ev.loop_triangles.foreach_get('vertices', T)
        bpy.data.objects.remove(o); W, T = W.reshape(-1, 3).astype(float), T.reshape(-1, 3); a, b, c = W[T[:, 0]], W[T[:, 1]], W[T[:, 2]]
        n = np.cross(b-a, c-a); g = np.stack([s.g.at((a+b+c)/3+e*.2)-s.g.at((a+b+c)/3-e*.2) for e in np.eye(3)], 1)
        if (n*g).sum() < 0: T = T[:, ::-1]
        return W, T
    def bake(s, soup, V, F, field):
        """màu, xương cho lưới đã tỉa rồi thả vào soup"""
        a, b, c = V[F[:, 0]], V[F[:, 1]], V[F[:, 2]]; fn = np.cross(b-a, c-a); N = np.zeros_like(V); [np.add.at(N, F[:, i], fn) for i in range(3)]; N = unit(N); E = [p.eval(V) for p in s.add]; D = np.array([e[0] for e in E]); own = D.argmin(0)
        w = np.exp(-(D-D.min(0))/.22); w[w < .02] = 0; w /= w.sum(0); W = sum(w[i][:, None]*soup.weights(p.W, V) for i, p in enumerate(s.add) if w[i].any())
        ow = own[F]; maj = np.where(ow[:, 1] == ow[:, 2], ow[:, 1], ow[:, 0])                                    # tam giác nằm giữa hai thớ: theo đa số
        occ = ao(V, N, field); C = s.paint(V, N, own)*(.22+.86*sstep(occ*1.12))[:, None]
        soup.add(V, F, np.clip(C, 0, 1), W, None, 62., unit(N*.55+s.normal(V)), (s, maj, occ))
    def normal(s, V, e=.12): return unit(np.stack([s.g.at(V+d*e)-s.g.at(V-d*e) for d in np.eye(3)], 1))
    def paint(s, V, N, own, grain=None):
        """màu gỗ tại điểm bất kỳ trên mặt (đỉnh lưới hoặc điểm ảnh). grain 0..1: thớ mịn, chỉ có khi nướng ảnh"""
        if not hasattr(s, 'soft'): s.soft, s.wide = s.g.blur(max(2, round(.32/s.h))), s.g.blur(max(3, round(.9/s.h)))
        cav = np.clip(-s.soft.at(V)/.16, -1, 1); big = np.clip(-s.wide.at(V)/.5, -1, 1)
        x = .5-cav*.8-big*.15+(noise3(V, .5, 5)-.5)*.35; x = np.clip(x if grain is None else x+(grain-.55)*.85, 0, 1); C = np.zeros_like(V); mats = np.array([p.mat for p in s.add])[own]
        for mt in set(mats): m = mats == mt; C[m] = ramp(MAT[mt], np.interp(x[m], [0, .38, .68, 1], [0, 1/3, 2/3, 1]))
        n1, n2, n3, n4 = noise3(V, .33, 11), noise3(V, 1.3, 21), noise3(V*[1, 1, .16], 1.5, 31), noise3(V, 2.7, 51); fz = 0 if grain is None else (noise3(V, 7., 53)-.5)*.5+(grain-.5)*.25; mk = np.array([p.moss for p in s.add])[own]
        C = C*(.72+.62*(noise3(V, .16, 41)-.15))[:, None]; cool = sstep((noise3(V, .22, 61)-.45)/.2)*.5; C = C*(1-cool[:, None]*np.array([.22, .06, -.06]))              # mảng đậm nhạt, mảng xám lạnh
        lick = sstep((n1-.55)/.1)*sstep((n2+fz-.5)/.1)*sstep((N[:, 2]*.4+.5))*.24*(mk > 0); C = C*(1-lick[:, None])+LICHEN*(.55+.5*x)[:, None]*lick[:, None]
        wet = sstep((n3-.52)/.1)*sstep((.35-N[:, 2])/.4)*.45; C = C*(1-wet[:, None])+WET*wet[:, None]
        ms = np.clip(sstep((N[:, 2]+(n1-.5)*1.6+(n2-.5)*.9-.5+(n4-.5)*.9+fz)/.16)*(1+.35*np.clip(-cav, 0, 1)), 0, 1)*np.clip(mk, 0, 1); C = C*(1-ms[:, None])+ramp(MOSS, np.clip(n2*1.4-.4+(x-.5)*1.1, 0, 1))*ms[:, None]
        return C
def largest(V, F, keep=60):
    """bỏ mảnh vụn trôi nổi dưới `keep` tam giác"""
    lab = np.arange(len(V))
    while True:
        m = lab[F].min(1); new = lab.copy(); [np.minimum.at(new, F[:, i], m) for i in range(3)]; new = new[new]
        if (new == lab).all(): break
        lab = new
    cnt = np.bincount(lab[F[:, 0]], minlength=len(V)); F = F[cnt[lab[F[:, 0]]] > keep]; u, inv = np.unique(F, return_inverse=True); return V[u], inv.reshape(-1, 3)
def coarse(chunks, lo, hi, h=.4):
    """trường thô cả con để tính bóng khuất giữa các phần"""
    g = Grid(lo, hi, h)
    for c in chunks:
        for p in c.add: g.put(p, bark=False)
        for p, k in c.cut:
            if min(p.rad if isinstance(p, Ball) else p.r) > .7: g.put(p, sub=True, k=k)
    return g

# ---------------------------------------------------------------- mảnh nhỏ dựng thẳng bằng tam giác
def ramp(cols, t): t = np.clip(t, 0, 1); x = np.linspace(0, 1, len(cols)); return np.stack([np.interp(t, x, np.asarray(cols)[:, j]) for j in range(3)], -1)
def rope(soup, path, r, cols, W, seg=5, n=10, field=None, sharp=60., shade=1.):
    """ống nhỏ màu chuyển từ gốc tới ngọn"""
    p = bez(path, n); r = np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(np.atleast_1d(r))), np.atleast_1d(r)); t = Tube(p, r, W, raw=True); a = 2*np.pi*np.arange(seg)/seg
    V = (p[:, None]+t.U[:, None]*(np.cos(a)[None, :, None]*r[:, None, None])+t.B[:, None]*(np.sin(a)[None, :, None]*r[:, None, None])).reshape(-1, 3); V = np.vstack([V, p[:1], p[-1:]]); F = []
    for i in range(n-1):
        for j in range(seg): k = (j+1) % seg; F += [(i*seg+j, i*seg+k, (i+1)*seg+k), (i*seg+j, (i+1)*seg+k, (i+1)*seg+j)]
    F += [(n*seg, (j+1) % seg, j) for j in range(seg)]+[(n*seg+1, (n-1)*seg+j, (n-1)*seg+(j+1) % seg) for j in range(seg)]; F = np.array(F)
    u = np.r_[np.repeat(np.linspace(0, 1, n), seg), 0, 1]; C = ramp(cols, u)*shade; a0, b0, c0 = V[F[:, 0]], V[F[:, 1]], V[F[:, 2]]
    if (np.cross(b0-a0, c0-a0)*((a0+b0+c0)/3-p[np.clip(np.minimum(F.min(1)//seg, n-1), 0, n-1)])).sum() < 0: F = F[:, ::-1]
    if field is not None: N = np.vstack([unit(V[:-2]-np.repeat(p, seg, 0)), -t.U[:1], t.U[-1:]]); C = C*(.3+.75*ao(V, N, field, .6))[:, None]
    soup.add(V, F, C, W, None, sharp); return p
def frond(soup, base, tip, width, side, cols, W, sag=.0, k=1):
    """lá, dải rêu hai mặt; k khúc, gập nhẹ ở gân giữa"""
    base, tip = np.asarray(base, float), np.asarray(tip, float); d = tip-base; sd = unit(side)*width/2; up = unit(np.cross(sd, d)); t = np.linspace(0, 1, k+2); P = base+d*t[:, None]-np.array([0, 0, 1.])*(sag*np.sin(t*np.pi))[:, None]; V = [P[0]]; F = []
    for i in range(1, k+1): w = np.sin((t[i]**.7)*np.pi)**.6; V += [P[i]+sd*w, P[i]-sd*w]
    V.append(P[-1]); F = [(0, 1, 2)]
    for i in range(1, k): a = 2*i-1; F += [(a, a+2, a+3), (a, a+3, a+1)]
    F.append((2*k-1, 2*k+1, 2*k)); F = np.array(F); V = np.array(V); C = ramp(cols, np.r_[0, np.repeat(t[1:-1], 2), 1]); q = int(abs(base@[7.3, 3.1, 5.7])*10) % 8; uv = np.vstack([[.5, 0], np.stack([np.tile([0, 1.], k), np.repeat(t[1:-1], 2)], 1), [.5, 1]])*[.9, .96]+[.05, .02]; uv = (uv+[q, 0])/[8, 1]
    soup.add(V, F, C, W, uv, src='leaf'); soup.add(V+up*.02, F[:, ::-1], C*.8, W, uv, src='leaf')
