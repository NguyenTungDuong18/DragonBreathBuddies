"""Lõi hình học cho rồng trưởng thành (chép từ art/youth/youth_core.py; thêm khối hộp vát cho đầu góc cạnh, khối cơ vai hông): SDF thân, lưới đều, cắt màu sắc nét theo đường đẳng trị, và các khối loft
(bờm, vây, sừng, râu, vảy). Hệ trục Blender: trước -Y, trên +Z, 1 đơn vị = 1 stud. Không phụ thuộc bpy."""
import numpy as np, numba as nb
from scipy.interpolate import CubicSpline

def rgb(h):
    h = h.lstrip('#'); return np.array([int(h[i:i+2], 16)/255 for i in (0, 2, 4)])
def mix(a, b, t):
    t = np.asarray(t, float)
    return np.asarray(a)*(1-t[..., None])+np.asarray(b)*t[..., None] if t.ndim else np.asarray(a)*(1-t)+np.asarray(b)*t
def sstep(a, b, x):
    t = np.clip((x-a)/(b-a), 0, 1); return t*t*(3-2*t)
def unit(v):
    v = np.asarray(v, float); return v/np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)
def curve(ctrl, n, ts=None):
    """Spline mượt qua các điểm điều khiển, lấy n mẫu cách đều theo độ dài."""
    c = np.asarray(ctrl, float); k = np.r_[0, np.cumsum(np.linalg.norm(np.diff(c[:, :3], axis=0), axis=1)**.5)]
    f = CubicSpline(k, c); d = f(np.linspace(0, k[-1], 400)); L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(d[:, :3], axis=0), axis=1))]
    q = (np.linspace(0, 1, n) if ts is None else np.asarray(ts))*L[-1]
    return np.stack([np.interp(q, L, d[:, i]) for i in range(d.shape[1])], 1)

# ---------------------------------------------------------------- SDF
@nb.njit(fastmath=True)
def _ell(px, py, pz, c, r):
    x, y, z = px-c[0], py-c[1], pz-c[2]
    k0 = np.sqrt((x/r[0])**2+(y/r[1])**2+(z/r[2])**2); k1 = np.sqrt((x/r[0]**2)**2+(y/r[1]**2)**2+(z/r[2]**2)**2)
    return k0*(k0-1)/max(k1, 1e-6)
@nb.njit(fastmath=True)
def _smin(a, b, k):
    h = max(k-abs(a-b), 0.)/k; return min(a, b)-h*h*k*.25
@nb.njit(fastmath=True)
def _cone(px, py, pz, a, b):
    dx, dy, dz = b[0]-a[0], b[1]-a[1], b[2]-a[2]; l2 = dx*dx+dy*dy+dz*dz
    t = ((px-a[0])*dx+(py-a[1])*dy+(pz-a[2])*dz)/l2; t = min(max(t, 0.), 1.)
    return np.sqrt((px-a[0]-t*dx)**2+(py-a[1]-t*dy)**2+(pz-a[2]-t*dz)**2)-(a[3]+t*(b[3]-a[3])), t
@nb.njit(fastmath=True)
def _prim(px, py, pz, h):
    """khối đầu: [cx cy cz rx ry rz k loại pitch yaw bo]; loại 0 = elip, 1 = hộp bo cạnh, thuôn theo -y"""
    x, y, z = px-h[0], py-h[1], pz-h[2]; c, s = np.cos(h[9]), np.sin(h[9]); x, y = x*c+y*s, y*c-x*s; c, s = np.cos(h[8]), np.sin(h[8]); y, z = y*c+z*s, z*c-y*s
    if h[7] < .5:
        k0 = np.sqrt((x/h[3])**2+(y/h[4])**2+(z/h[5])**2); k1 = np.sqrt((x/h[3]**2)**2+(y/h[4]**2)**2+(z/h[5]**2)**2); return k0*(k0-1)/max(k1, 1e-6)
    r = h[10]; f = 1+h[11]*y/h[4]; qx, qy, qz = abs(x)-(h[3]*f-r), abs(y)-(h[4]-r), abs(z)-(h[5]*(1+h[11]*.6*y/h[4])-r); return (np.sqrt(max(qx, 0.)**2+max(qy, 0.)**2+max(qz, 0.)**2)+min(max(qx, max(qy, qz)), 0.)-r)*.92
@nb.njit(parallel=True, fastmath=True)
def sdf_parts(P, sp, he, legs, feet, toes, dents, mus, hx, lm, rd):
    """-> (n,5): tổng, đầu, thân(ống xương sống), chân, s (vị trí theo xương sống)"""
    n = len(P); out = np.empty((n, 5))
    for i in nb.prange(n):
        x, y, z = abs(P[i, 0]), P[i, 1], P[i, 2]
        dt = 1e9; s = 0.
        for j in range(len(sp)-1):
            d, t = _cone(x, y, z, sp[j, :4], sp[j+1, :4])
            if d < dt: dt = d; s = sp[j, 4]+t*(sp[j+1, 4]-sp[j, 4])
        for j in range(len(mus)): dt = _smin(dt, _ell(x, y, z, mus[j, :3], mus[j, 3:6]), mus[j, 6])
        dh = _prim(x, y, z, he[0])
        for j in range(1, len(he)): dh = _smin(dh, _prim(x, y, z, he[j]), he[j, 6])
        for j in range(len(hx)):                       # nét thêm ở đầu: gò má, gờ mày (kind 0), hõm trước mắt (kind 1)
            e = _ell(x, y, z, hx[j, :3], hx[j, 3:6])
            if hx[j, 7] < .5: dh = _smin(dh, e, hx[j, 6])
            else: dh = -_smin(-dh, e, hx[j, 6])
        if len(rd) > 0:                                # bo tròn tiết diện mõm: chỉ từ phía trước hõm mắt ra chóp mõm, chuyển mượt (rd = hc1, hc2, hs, zc, rz, rx0, taper, yA, yB theo hệ riêng của đầu)
            yl = (y-rd[0])/rd[2]; t = min(max((yl-rd[7])/(rd[8]-rd[7]), 0.), 1.)
            if t > 0:
                w = t*t*(3-2*t); rx = max(rd[5]*(1+rd[6]*(yl+.86)/.74), .1); xl = x/rd[2]; zl = (z-rd[1])/rd[2]-rd[3]; k0 = np.sqrt((xl/rx)**2+(zl/rd[4])**2); de = (k0-1)*min(rx, rd[4])*rd[2]
                dh = dh+(max(dh, de)-dh)*w
        dl = 1e9
        for q in range(len(legs)):
            d = 1e9
            for j in range(legs.shape[1]-1): d = _smin(d, _cone(x, y, z, legs[q, j], legs[q, j+1])[0], .10)
            for j in range(len(lm)):                       # cơ chân: ellipsoid nối mượt vào chân q
                if int(lm[j, 0]) == q: d = _smin(d, _ell(x, y, z, lm[j, 1:4], lm[j, 4:7]), lm[j, 7])
            d = _smin(d, _ell(x, y, z, feet[q, :3], feet[q, 3:6]), .10)
            for j in range(toes.shape[1]): d = _smin(d, _ell(x, y, z, toes[q, j, :3], toes[q, j, 3:6]), .02)
            dl = min(dl, d)
        d = _smin(dh, dt, .20); d = _smin(d, dl, .30)
        for j in range(len(dents)):   # lõm nhỏ: lỗ mũi
            e = _ell(x, y, z, dents[j, :3], dents[j, 3:6]); h = max(.03-abs(d+e), 0.)/.03; d = max(d, -e)+h*h*.03*.25
        d = max(d, -z)
        out[i, 0] = d; out[i, 1] = dh; out[i, 2] = dt; out[i, 3] = dl; out[i, 4] = s
    return out

class Body:
    def __init__(s, spine, head, legs, feet, toes, dents, mus, hx=None, lm=None, rd=None):
        c = curve([(0, y, z, r) for y, z, r in spine], 420); L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(c[:, :3], axis=0), axis=1))]
        s.sp = np.c_[c, L]; s.L = L[-1]; s.a = [np.asarray(q, float) for q in (head, legs, feet, toes, dents, mus)]+[np.zeros((0, 8)) if q is None else np.asarray(q, float) for q in (hx, lm)]+[np.zeros(0) if rd is None else np.asarray(rd, float)]
    def parts(s, P): return sdf_parts(np.asarray(P, float).reshape(-1, 3), s.sp, *s.a)
    def d(s, P): return s.parts(P)[:, 0]
    def grad(s, P, e=.012):
        P = np.asarray(P, float).reshape(-1, 3); g = np.zeros_like(P)
        for i in range(3):
            o = np.zeros(3); o[i] = e; g[:, i] = s.d(P+o)-s.d(P-o)
        return unit(g)
    def snap(s, P, it=2):
        P = np.array(P, float).reshape(-1, 3)
        for _ in range(it): P -= s.grad(P)*s.d(P)[:, None]*.95
        return P
    def march(s, P, D, far=2.):
        P = np.array(P, float).reshape(-1, 3); D = np.broadcast_to(unit(D), P.shape); t = np.zeros(len(P))
        for _ in range(60):
            d = s.d(P+D*t[:, None]); t = np.minimum(t+d*.8, far)
        return P+D*t[:, None]
    def at(s, u):
        """điểm, tiếp tuyến (về phía đuôi), hướng lưng, bán kính tại vị trí u (độ dài)"""
        f = lambda q: np.array([np.interp(q, s.sp[:, 4], s.sp[:, i]) for i in range(4)])
        a, b = f(max(u-.02, 0)), f(min(u+.02, s.L)); t = unit(b[:3]-a[:3]); p = f(u)
        return p[:3], t, np.array([0, -t[2], t[1]]), p[3]
    def ventral(s, P):
        u = s.parts(P)[:, 4]; i = np.clip(np.searchsorted(s.sp[:, 4], u), 1, len(s.sp)-1); w = (u-s.sp[i-1, 4])/(s.sp[i, 4]-s.sp[i-1, 4])
        c = s.sp[i-1, :3]*(1-w)[:, None]+s.sp[i, :3]*w[:, None]
        T = np.gradient(s.sp[:, :3], axis=0); T = unit(T); t = unit(T[i-1]*(1-w)[:, None]+T[i]*w[:, None])
        v = np.stack([0*u, t[:, 2], -t[:, 1]], 1); q = unit(P-c); return (q*v).sum(1), u
    def ao(s, P, N):
        a = np.ones(len(P))
        for h, k in ((.06, .35), (.16, .35), (.38, .35)): a *= 1-k*np.clip(1-s.d(P+N*h)/h, 0, 1)
        return a

# ---------------------------------------------------------------- lưới thân
def base_mesh(body, size, lo, hi, h=.055):
    """marching cubes -> remesh đều có kích thước theo vùng -> nửa x>=0"""
    from skimage.measure import marching_cubes
    ax = [np.arange(a, b+h, h) for a, b in zip(lo, hi)]; G = np.stack(np.meshgrid(*ax, indexing='ij'), -1)
    V, F, _, _ = marching_cubes(body.d(G.reshape(-1, 3)).reshape(G.shape[:3]).astype(np.float32), 0, spacing=(h,)*3)
    V = V+np.array(lo); F = F[:, ::-1]
    n = np.cross(V[F[:, 1]]-V[F[:, 0]], V[F[:, 2]]-V[F[:, 0]])
    if (n*V[F[:, 0]]).sum() < 0: F = F[:, ::-1]
    V, F = remesh(V, F, .055)
    for L in (.075, .10, .135, .18, .24, .32):                      # nới dần kích thước ở vùng ít chi tiết
        V = body.snap(V, 2); V, F = remesh(V, F, L, size(V[F].mean(1)) >= L*.95)
    for _ in range(3):                                    # làm mượt theo mặt tiếp tuyến rồi ép lại lên bề mặt
        A = np.zeros_like(V); k = np.zeros(len(V)); e = np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]); np.add.at(A, e[:, 0], V[e[:, 1]]); np.add.at(k, e[:, 0], 1)
        V = body.snap(V+(A/np.maximum(k, 1)[:, None]-V)*.35, 1)
    return body.snap(V, 3), F
def remesh(V, F, L, sel=None):
    import pymeshlab as ml
    m = ml.MeshSet(); m.add_mesh(ml.Mesh(V, F, f_scalar_array=(np.ones(len(F)) if sel is None else sel.astype(float)))); kw = {}
    if sel is not None: m.compute_selection_by_condition_per_face(condselect='fq > 0.5'); kw = dict(selectedonly=True)
    m.meshing_isotropic_explicit_remeshing(iterations=8, targetlen=ml.PureValue(L), checksurfdist=False, featuredeg=180., **kw); r = m.current_mesh(); return r.vertex_matrix().copy(), r.face_matrix().astype(np.int64)

class Skin:
    """Lưới thân có các trường vô hướng gắn ở đỉnh. cut() chẻ tam giác đúng đường đẳng trị nên ranh giới màu sắc nét."""
    def __init__(s, body, V, F, fields):
        s.b = body; s.V = V.copy(); s.F = F.copy(); s.names = list(fields); s.A = np.stack([fields[k] for k in s.names], 1); s.lock = np.zeros(len(V), bool); s.T = np.zeros(len(V), np.int64); s.nc = 0
    def f(s, k): return s.A[:, s.names.index(k)]
    def ff(s, k): return s.f(k)[s.F].mean(1)
    def cut(s, k, iso=0., sel=None, thr=.13, tag=None):
        i = s.names.index(k); F = s.F; val = s.A[:, i]-iso; val[np.abs(val) < 1e-9] = 0
        m = np.ones(len(F), bool) if sel is None else sel
        E = np.unique(np.sort(np.concatenate([F[m][:, [0, 1]], F[m][:, [1, 2]], F[m][:, [2, 0]]]), 1), axis=0)
        cr = E[val[E[:, 0]]*val[E[:, 1]] < 0]
        mid = np.abs(s.V[:, 0]) < 1e-6; moved = set()
        for a, b in cr:                               # trượt đỉnh gần đường cắt vào đúng đường cắt, tránh tam giác vụn
            t = val[a]/((val[a]-val[b]) or 1e-9)
            for p, q, u in ((a, b, t), (b, a, 1-t)):
                if u < thr and p not in moved and not s.lock[p] and (not mid[p] or mid[q]):
                    s.V[p] += (s.V[q]-s.V[p])*u; s.A[p] += (s.A[q]-s.A[p])*u; s.A[p, i] = iso; val[p] = 0; moved.add(p)
        cr = cr[val[cr[:, 0]]*val[cr[:, 1]] < 0]
        t = (val[cr[:, 0]]/(val[cr[:, 0]]-val[cr[:, 1]]))[:, None]; n0 = len(s.V)
        NV = s.V[cr[:, 0]]*(1-t)+s.V[cr[:, 1]]*t; NA = s.A[cr[:, 0]]*(1-t)+s.A[cr[:, 1]]*t; NA[:, i] = iso
        mm = mid[cr[:, 0]] & mid[cr[:, 1]]
        s.V = np.r_[s.V, NV]; s.A = np.r_[s.A, NA]; s.lock = np.r_[s.lock, np.ones(len(NV), bool)]
        for p in moved: s.lock[p] = True
        s.V[n0:][mm, 0] = 0; bit = 1 << (s.nc if tag is None else tag); s.nc += tag is None; s.T = np.r_[s.T, s.T[cr[:, 0]] & s.T[cr[:, 1]]]; s.T[n0:] |= bit; z = np.where(val == 0)[0]; s.T[np.intersect1d(z, F[m])] |= bit
        ed = {(a, b): n0+j for j, (a, b) in enumerate(map(tuple, cr))}; g = lambda a, b: ed.get((a, b) if a < b else (b, a))
        out = []
        for a, b, c in F:
            e = [g(a, b), g(b, c), g(c, a)]; n = sum(x is not None for x in e)
            if n == 0: out.append((a, b, c)); continue
            while e[0] is None or (n == 2 and e[2] is None): a, b, c = b, c, a; e = e[1:]+e[:1]   # xoay: cạnh ab (và ca) bị chẻ
            if n == 1: out += [(a, e[0], c), (e[0], b, c)]
            else:
                out.append((a, e[0], e[2]))
                if np.sum((s.V[e[0]]-s.V[c])**2) < np.sum((s.V[b]-s.V[e[2]])**2): out += [(e[0], b, c), (e[0], c, e[2])]
                else: out += [(e[0], b, e[2]), (b, c, e[2])]
        s.F = np.array(out, np.int64)
    def drop(s, keep):
        s.F = s.F[keep]; u, inv = np.unique(s.F, return_inverse=True); s.F = inv.reshape(-1, 3); s.V = s.V[u]; s.A = s.A[u]; s.lock = s.lock[u]; s.T = s.T[u]
    def simplify(s, eps=.0045, lmax=.21, keep=None):
        """Gộp đỉnh thừa: chỉ trượt dọc đường cắt màu, giữ nguyên ranh giới, bề mặt lệch không quá eps."""
        eps = np.broadcast_to(eps, len(s.V)); V, T = s.V, s.T; F = [list(f) for f in s.F]; N = s.b.grad(V); vf = [set() for _ in V]; alive = [True]*len(F)
        for i, f in enumerate(F):
            for a in f: vf[a].add(i)
        ec = {}
        for f in F:
            for a, b in ((f[0], f[1]), (f[1], f[2]), (f[2], f[0])): k = (min(a, b), max(a, b)); ec[k] = ec.get(k, 0)+1
        bd = np.zeros(len(V), bool)
        for (a, b), n in ec.items():
            if n == 1: bd[a] = bd[b] = True
        kp = np.zeros(len(V), bool) if keep is None else keep
        for _ in range(12):
            cnt = 0
            for v in np.argsort([len(x) for x in vf], kind='stable'):
                if not vf[v] or kp[v]: continue
                nb_ = {a for i in vf[v] for a in F[i]}-{v}; best = None; tv = int(T[v])
                if tv or bd[v]:
                    same = [a for a in nb_ if (int(T[a]) & tv) == tv and (not bd[v] or bd[a])]
                    if len(same) != 2: continue
                    p, q = V[same[0]], V[same[1]]; d = unit(q-p); off = np.linalg.norm((V[v]-p)-((V[v]-p)@d)*d)
                    if off > eps[v]*1.3: continue
                else: same = nb_
                for u in same:
                    if np.sum((V[u]-V[v])**2) > lmax**2: continue
                    err = 0; ok = True; un = {a for i in vf[u] for a in F[i]}
                    if len((nb_ & un)-{u}) != (2 if not bd[v] else 1): continue
                    for i in vf[v]:
                        if u in F[i]: continue
                        t = [u if a == v else a for a in F[i]]; P = V[t]; n = np.cross(P[1]-P[0], P[2]-P[0]); l = np.linalg.norm(n)
                        e2 = max(np.sum((P[1]-P[0])**2), np.sum((P[2]-P[1])**2), np.sum((P[0]-P[2])**2))
                        if l < .055*e2 or e2 > lmax**2 or (n/l)@N[v] < .70 or min((n/l)@N[a] for a in t) < .62: ok = False; break
                        err = max(err, abs((V[v]-P[0])@n)/l+.02*e2)
                    if ok and err < eps[v] and (best is None or err < best[0]): best = (err, u)
                if best is None: continue
                u = best[1]; cnt += 1
                for i in list(vf[v]):
                    if u in F[i]:
                        for a in F[i]: vf[a].discard(i)
                        alive[i] = False
                    else: F[i] = [u if a == v else a for a in F[i]]; vf[u].add(i)
                vf[v] = set()
            if not cnt: break
        s.F = np.array([f for f, a in zip(F, alive) if a]); s.drop(np.ones(len(s.F), bool))
    def reproject(s):
        mid = np.abs(s.V[:, 0]) < 1e-6; s.V = s.b.snap(s.V, 1); s.V[mid, 0] = 0

# ---------------------------------------------------------------- khối
# độ dày nét viền theo loại mảnh (0 = không viền): nét ngoài đậm, chi tiết trong mảnh
OUTW = dict(skin=1, eye=0, lid=.3, mouth=0, fang=.32, claw=.6, horn=.9, brow=.75, bridge=0, frill=.75, spike=.6, ear=.8, whisker=.6, mark=0, belly=0, scale=0, seam=0, crest=.85, beard=.85, mane=1., nape=1., collar=.8, fin=.85, tailtip=1., plate=0, disc=0, tuft=.8, bamboo=.65, band=.65, inlay=0, cloth=0, hem=0, strap=0, saddle=.7, tassel=0)
class Geo:
    """Gom mọi mảnh: đỉnh, tam giác, màu + pháp tuyến theo góc, trọng số theo đỉnh."""
    def __init__(s, bones): s.bones = bones; s.V = []; s.F = []; s.C = []; s.N = []; s.W = []; s.n = 0; s.tag = {}; s.O = []; s.TF = []
    def add(s, V, F, C, W, N=None, tag='misc', ol=None):
        V = np.asarray(V, float); F = np.asarray(F, int); C = np.asarray(C, float)
        if C.ndim == 1: C = np.broadcast_to(C, (len(F), 3, 3))
        elif C.ndim == 2: C = np.repeat(C[:, None], 3, 1)
        e = np.linalg.norm(np.cross(V[F[:, 1]]-V[F[:, 0]], V[F[:, 2]]-V[F[:, 0]]), axis=1) > 1e-9; F = F[e]; C = C[e]
        if N is None: N = vnorm(V, F)
        N = N[F] if N.ndim == 2 else N[e]
        s.V.append(V); s.F.append(F+s.n); s.C.append(C); s.N.append(N); s.W.append(s.w(W, len(V))); s.n += len(V); s.TF += [tag]*len(F); s.O.append(np.full(len(V), OUTW.get(tag, 1.)) if ol is None else np.broadcast_to(ol, len(V))); s.tag[tag] = s.tag.get(tag, 0)+len(F)
    def w(s, W, n):
        if isinstance(W, np.ndarray): return W if W.ndim == 2 else np.repeat(W[None], n, 0)
        R = np.zeros((n, len(s.bones)))
        for k, v in ({W: 1.} if isinstance(W, str) else W).items(): R[:, s.bones.index(k)] += v
        return R
    def out(s): return tuple(np.concatenate(x) for x in (s.V, s.F, s.C, s.N, s.W))

def vnorm(V, F):
    n = np.cross(V[F[:, 1]]-V[F[:, 0]], V[F[:, 2]]-V[F[:, 0]]); N = np.zeros_like(V)
    # hàn theo vị trí để đỉnh trùng nhau có cùng pháp tuyến
    _, inv = np.unique(np.round(V, 5), axis=0, return_inverse=True); inv = inv.reshape(-1); A = np.zeros((inv.max()+1, 3))
    for i in range(3): np.add.at(A, inv[F[:, i]], n)
    N = A[inv]; return unit(N)
def mirror(V, F, C, N=None):
    m = np.array([-1, 1, 1.]); return V*m, F[:, ::-1], (C[:, ::-1] if C.ndim == 3 else C)

def loft(path, nrm, width, thick, col, seg=6, lens=1.25, cap=True):
    """Ống dẹt theo path. nrm = hướng mặt dẹt. width/thick theo từng vòng. col(i,phi)->màu cho dải giữa vòng i,i+1 (3 hoặc (2,3) gradient).
    Đầu nhọn khi width = 0."""
    path = np.asarray(path, float); n = len(path); T = unit(np.gradient(path, axis=0)); nr = np.broadcast_to(np.asarray(nrm, float), path.shape)
    U = unit(nr-(nr*T).sum(1)[:, None]*T); S = np.cross(T, U); a = 2*np.pi*(np.arange(seg))/seg
    ca, sa = np.cos(a), np.sin(a); la = np.sign(sa)*np.abs(sa)**lens
    V = [path[i]+S[i]*(width[i]*ca)[:, None]+U[i]*(thick[i]*la)[:, None] for i in range(n)]
    V = np.concatenate(V); F = []; C = []
    for i in range(n-1):
        for j in range(seg):
            k = (j+1) % seg; p, q, r, t = i*seg+j, i*seg+k, (i+1)*seg+k, (i+1)*seg+j
            c = np.asarray(col(i, a[j]+np.pi/seg), float)
            if c.ndim == 1: c = np.stack([c, c])
            F += [(p, q, r), (p, r, t)]; C += [(c[0], c[0], c[1]), (c[0], c[1], c[1])]
    if cap:
        for i, rev in ((n-1, False),):               # gốc luôn chìm trong thân nên để hở
            if max(width[i], thick[i]) < 1e-6: continue
            o = len(V); V = np.r_[V, path[i][None]+T[i]*(0 if rev else thick[i]*.45)]
            for j in range(seg):
                k = (j+1) % seg; f = (i*seg+k, i*seg+j, o) if rev else (i*seg+j, i*seg+k, o); F.append(f)
                c = np.asarray(col(0 if rev else n-2, a[j]+np.pi/seg), float); c = c if c.ndim == 1 else c[0 if rev else 1]; C.append((c, c, c))
    F = np.array(F)[:, ::-1]; C = np.array(C)[:, ::-1]; V, F, C = weld(V, F, C)
    # đảm bảo mặt quay ra ngoài
    c0 = V.mean(0); vol = np.einsum('ij,ij->i', V[F[:, 0]]-c0, np.cross(V[F[:, 1]]-c0, V[F[:, 2]]-c0)).sum()
    if vol < 0: F = F[:, ::-1]; C = C[:, ::-1]
    return V, F, C
def weld(V, F, C):
    _, first, inv = np.unique(np.round(V, 5), axis=0, return_index=True, return_inverse=True); F = inv.reshape(-1)[F]; V = V[first]
    k = (F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2]); return V, F[k], C[k]
def patch(rows, col, closed=True, center=None):
    """Lưới từ các vòng điểm rows[i][j]; center = điểm giữa trước vòng 0."""
    V = np.concatenate(rows); m = len(rows[0]); F = []; C = []; rng = m if closed else m-1
    for i in range(len(rows)-1):
        for j in range(rng):
            k = (j+1) % m; p, q, r, t = i*m+j, i*m+k, (i+1)*m+k, (i+1)*m+j; F += [(p, q, r), (p, r, t)]
            c = [col(i, j), col(i, k), col(i+1, k), col(i+1, j)] if col.__code__.co_argcount == 2 else [col(i, j, x) for x in ((i, j), (i, k), (i+1, k), (i+1, j))]
            C += [(c[0], c[1], c[2]), (c[0], c[2], c[3])]
    if center is not None:
        o = len(V); V = np.r_[V, center[None]]
        for j in range(rng):
            k = (j+1) % m; F.append((o, k, j)); c = col(0, 0) if col.__code__.co_argcount == 2 else col(-1, j, (0, j)); C.append((c, c, c))
    return V, np.array(F), np.array(C, float)
