"""Bộ đồ nghề dựng phụ kiện và trứng. Dựng thẳng trong hệ Roblox: +X phải, +Y trên, -Z trước. Viền lộn ngược gộp chung vào mesh nên mỗi món chỉ là một part."""
import sys, os, base64, numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.abspath(HERE+'/../..'); sys.path[:0] = [ROOT+'/art/dragon', ROOT+'/art/lib']
from dragon_core import rgb, mix, sstep, unit, curve, loft, patch, vnorm, weld
import meshpack
tri = lambda s: [rgb(x) for x in s.split()]
METAL, SILK, INK = tri('F6CE74 D29A3E 8A5722'), tri('F2645A D8323C 961E30'), rgb('2E1A16'); GROOVE = mix(METAL[2], INK, .5)
L = unit([-.35, .80, -.48])
def shade(V, F, cols, hi=.55, lo=-.05):
    n = unit(np.cross(V[F[:, 1]]-V[F[:, 0]], V[F[:, 2]]-V[F[:, 0]])); k = n@L; return np.array(cols)[np.where(k > hi, 0, np.where(k > lo, 1, 2))]
def rot(axis, a):
    a = np.radians(a); c, s = np.cos(a), np.sin(a); return dict(x=np.array([[1, 0, 0], [0, c, -s], [0, s, c]]), y=np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]]), z=np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]]))[axis]
class Orn:
    def __init__(s, bones=None): s.bones = bones or []; s.P = []; s.n = 0
    def add(s, V, F, C, bone=0, ol=.03, M=None, T=(0, 0, 0)):
        """C: màu theo mặt, theo góc, hoặc một màu. ol = độ dày nét viền. M, T: đặt vào chỗ."""
        V = np.asarray(V, float); F = np.asarray(F, int); V = (V@np.asarray(M).T if M is not None else V)+np.asarray(T, float); C = np.asarray(C, float)
        if C.ndim == 1: C = np.broadcast_to(C, (len(F), 3))
        if C.ndim == 2: C = np.repeat(C[:, None], 3, 1)
        W = bone if isinstance(bone, np.ndarray) else np.full(len(V), bone); s.P.append((V, F, C, W, ol)); return s
    def tris(s): return sum(len(p[1])*(2 if p[4] else 1) for p in s.P)
    def pack(s, ink=INK):
        P = []; N = []; K = []; T = []; Bi = []; Wt = []; off = 0
        for V, F, C, W, ol in s.P:
            n = vnorm(V, F)
            for flip in (False, True):
                if flip and not ol: continue
                f = F[:, ::-1] if flip else F; X = V+n*ol if flip else V; c = np.broadcast_to(ink, C.shape) if flip else C; nn = -n if flip else n
                P.append(X[f].reshape(-1, 3)); N.append(nn[f].reshape(-1, 3)); K.append(c.reshape(-1, 3))
                if s.bones:
                    w = np.repeat(W, 3) if isinstance(ol, tuple) or getattr(s, 'perface', False) else W[f.reshape(-1)]
                    if w.ndim == 1: b = np.zeros((len(w), 4), np.uint8); b[:, 0] = np.round(w); q = np.zeros((len(w), 4), np.float32); q[:, 0] = 1
                    else: o = np.argsort(-w, 1)[:, :4]; q = np.take_along_axis(w, o, 1).astype(np.float32); q[q < .01] = 0; q /= q.sum(1, keepdims=True); b = np.where(q > 0, o, 0).astype(np.uint8)
                    if q.shape[1] < 4: q = np.pad(q, ((0, 0), (0, 4-q.shape[1]))); b = np.pad(b, ((0, 0), (0, 4-b.shape[1])))
                    Bi.append(b); Wt.append(q)
        P, N, K = (np.concatenate(x).astype(np.float32) for x in (P, N, K)); K = np.c_[K, np.ones(len(K))].astype(np.float32); z = np.zeros((len(P), 2), np.float32); sk = bool(s.bones)
        Bi, Wt = (np.concatenate(Bi), np.concatenate(Wt)) if sk else (z[:, :1].astype(np.uint8), z[:, :1]); body, nv, nt = meshpack._pack(P, N, K, z, Bi, Wt, np.arange(len(P)), False, sk); return body, nt, sk
    def export(s, name, ink=INK, extra={}):
        body, nt, sk = s.pack(ink); out = ['mesh='+body]
        for k, (o, i) in extra.items(): b2, n2, _ = o.pack(i); out.append(k+'='+b2); nt += n2
        if sk: out.append('bones={'+','.join('{name="%s",parent=%d,pos={%.5f,%.5f,%.5f}}' % (n, p+1, *q) for n, p, q in s.bones)+'}')
        fn = ROOT+'/src/shared/MeshData/'+name+'.luau'; open(fn, 'w').write('-- Tự sinh bởi art/species, đừng sửa tay\nreturn {'+',\n'.join(out)+'}\n'); print(f'{name:16s} {nt:5d} tam giác {os.path.getsize(fn)//1024:4d} KB'); return s
# ---------------------------------------------------------------- khối cơ bản
def lathe(prof, seg=16, cols=None, closed=False, col=None):
    """prof: [(r, y)] từ trên xuống, bụng quay ra ngoài; cols: màu ba tông cho từng dải"""
    a = 2*np.pi*(np.arange(seg)+.5)/seg; R = [np.stack([r*np.sin(a), 0*a+y, -r*np.cos(a)], 1) for r, y in prof]; V = np.concatenate(R); F = []; C = []; m = len(prof)
    for i in range(m if closed else m-1):
        for j in range(seg):
            k = (j+1) % seg; i2 = (i+1) % m; p, q, r, t = i*seg+j, i*seg+k, i2*seg+k, i2*seg+j; F += [(p, q, r), (p, r, t)]; C += [(i, j)]*2
    F = np.array(F); C = np.array(C); V, F, C = weld(V, F, C); n = unit(np.cross(V[F[:, 1]]-V[F[:, 0]], V[F[:, 2]]-V[F[:, 0]])); t = np.where(n@L > .5, 0, np.where(n@L > -.1, 1, 2))
    out = np.array([(col(i, j, k) if col else (cols[i] if isinstance(cols[0], list) else cols)[k]) for (i, j), k in zip(C, t)]); return V, F, out
def tube(path, r, cols, seg=6, nr=(0, 0, 1), flat=1., lens=1.):
    path = np.asarray(path, float); r = np.broadcast_to(r, len(path)); V, F, C = loft(path, nr, r, r*flat, lambda i, a: np.array([i, 0, 0.]), seg, lens); i = np.round(C[:, 0, 0]).astype(int); b = [c if isinstance(c, list) else cols for c in (cols if isinstance(cols[0], list) else [cols]*len(path))]
    n = unit(np.cross(V[F[:, 1]]-V[F[:, 0]], V[F[:, 2]]-V[F[:, 0]]))@L; t = np.where(n > .5, 0, np.where(n > -.1, 1, 2)); return V, F, np.array([b[min(x, len(b)-1)][y] for x, y in zip(i, t)])
def plate(shape, th, face, side=None, z0=0, bev=.0, back=True, center=None):
    """tấm phẳng dày th trong mặt XY, mặt trước nhìn -Z. shape: đa giác (n,2)"""
    p = np.asarray(shape, float); c = p.mean(0) if center is None else np.asarray(center, float); m = len(p); q = c+(p-c)*(1-bev); f = np.c_[q, np.full(m, z0-th/2)]; g = np.c_[p, np.full(m, z0+th/2)]; V = np.r_[f, g, [[*c, z0-th/2]], [[*c, z0+th/2]]]; F = []; C = []; side = face*.72 if side is None else side
    for i in range(m):
        k = (i+1) % m; F.append((2*m, k, i)); C.append(face); F += [(i, k, m+k), (i, m+k, m+i)]; C += [side]*2
        if back: F.append((2*m+1, m+i, m+k)); C.append(face*.9)
    V = np.array(V); F = np.array(F); C = np.array(C); ar = np.cross(p-c, np.roll(p, -1, 0)-c).sum()
    if ar < 0: F = F[:, ::-1]
    return V, F, C
def disc(r, n=20, a0=0, c=(0, 0)): a = a0+2*np.pi*np.arange(n)/n; return np.c_[c[0]+r*np.sin(a), c[1]+r*np.cos(a)]
def star(r, r2, n, a0=0, c=(0, 0)): a = a0+np.pi*np.arange(2*n)/n; q = np.where(np.arange(2*n) % 2 == 0, r, r2); return np.c_[c[0]+q*np.sin(a), c[1]+q*np.cos(a)]
def ringplate(ro, ri, th, face, n=20, z0=0):
    V = np.concatenate([np.c_[disc(r, n), np.full(n, z)] for r, z in ((ro, z0-th/2), (ri, z0-th/2), (ri, z0+th/2), (ro, z0+th/2))]); F = []; C = []
    for i in range(4):
        for j in range(n): k = (j+1) % n; p, q, r, t = i*n+j, i*n+k, (i+1) % 4*n+k, (i+1) % 4*n+j; F += [(p, r, q), (p, t, r)]; C += [face*(1 if i == 0 else .72 if i != 2 else .9)]*2
    F = np.array(F); n_ = np.cross(V[F[0, 1]]-V[F[0, 0]], V[F[0, 2]]-V[F[0, 0]]); F = F if n_[2] < 0 else F[:, ::-1]; return V, F, np.array(C)
def leafshape(L_, w, n=9, p=.8, a=.12):
    """lá / lông / ngọn lửa dọc +Y, gốc ở 0"""
    t = np.linspace(0, 1, n); q = w*np.sin(np.pi*(a+(1-a)*t))**p; q[-1] = 0; return np.r_[np.c_[q, t*L_], np.c_[-q[-2::-1], t[-2::-1]*L_]]
def blade(L_, w, th, cols, cuts, curve_z=0., curve_x=0., n=8, seg=6, p=.8, a=.12, lens=1.2):
    """khối lá phồng dọc +Y, đổi màu theo dải"""
    t = np.linspace(0, 1, n); W = w*np.sin(np.pi*(a+(1-a)*t))**p; W[-1] = 0; P = np.c_[curve_x*np.sin(np.pi*t*.9), t*L_, curve_z*t**2]; b = [cols[int(np.searchsorted(cuts, (i+.5)/(n-1)))] for i in range(n-1)]; return tube(P, 1., b, seg, (0, 0, 1), 1., lens) if False else _blade(P, W, th*np.sqrt(np.clip(1-t**2, 0, 1)), b, seg, lens)
def _blade(P, W, T, b, seg, lens):
    V, F, C = loft(P, [0, 0, 1], W, T, lambda i, a: np.array([i, 0, 0.]), seg, lens); i = np.round(C[:, 0, 0]).astype(int); n = unit(np.cross(V[F[:, 1]]-V[F[:, 0]], V[F[:, 2]]-V[F[:, 0]]))@L; t = np.where(n > .45, 0, np.where(n > -.35, 1, 2)); return V, F, np.array([b[x][y] for x, y in zip(i, t)])
def scroll(L_, R, w, th, cols, turns=1.2, n=12, seg=5, flip=1):
    """mây cuộn trong mặt XY: cuống dọc +Y rồi cuộn sang flip*X"""
    ph = np.linspace(-np.pi/2, -np.pi/2+turns*2*np.pi, 50); f = np.linspace(0, 1, 50); r = R*(1-.80*f**.85); q = np.r_[np.c_[np.linspace(0, L_*.9, 7), np.zeros(7)], np.c_[L_+r*np.cos(ph), R+r*np.sin(ph)]]; l = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]; g = np.linspace(0, 1, n)**.92*l[-1]; t = np.linspace(0, 1, n)
    P = np.c_[np.interp(g, l, q[:, 1])*flip, np.interp(g, l, q[:, 0]), 0*g]; W = w*np.interp(t, [0, .25, .55, .85, 1], [.75, 1.05, .95, .72, .5]); return _blade(P, W, th*np.interp(t, [0, 1], [1, .8]), [cols[min(int(x*len(cols)), len(cols)-1)] for x in t[:-1]], seg, .9)
def ball(r, cols, c=(0, 0, 0), seg=8, rings=4, sy=1.): a = np.linspace(0, np.pi, rings+1); V, F, C = lathe([(max(r*np.sin(x), 0), r*np.cos(x)*sy) for x in a], seg, cols); return V+np.array(c), F, C
def bolt2(L_, w): return np.array([(-.02, 0), (.30, .42), (.08, .42), (.24, 1), (-.26, .46), (-.04, .46), (-.24, .06)])*[w, L_]
