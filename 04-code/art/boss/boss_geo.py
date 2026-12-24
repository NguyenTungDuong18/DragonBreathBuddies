"""Bộ dựng hình cho boss Mộc Tinh và đồ đi kèm. Chỉ numpy (chạy trong Blender hay Python thường đều được).
Hệ trục Blender: trước -Y, trên +Z, trái của boss là +X, 1 đơn vị = 1 stud. meshpack tự đổi sang Roblox.

Ý chính:
 - Mọi khối là (V, F) kín, mặt quay ra ngoài (orient() tự lật nếu ngược).
 - Màu bake kiểu hoạt hình ba tông: mỗi mặt lấy sáng/vừa/tối theo pháp tuyến mặt so với hướng đèn LIGHT, rồi cộng độ lệch bias.
 - Trọng số xương tính từ vị trí đỉnh so với chuỗi xương (Chain), khớp mềm trong bề rộng blend.
 - Khối có viền (ol > 0) dựng lần hai ở chế độ hull (lod thấp, không gồ ghề) để làm vỏ viền."""
import numpy as np

def rgb(h):
    h = h.lstrip('#'); return np.array([int(h[i:i+2], 16)/255 for i in (0, 2, 4)])
PAL = {k: np.array([rgb(c) for c in v]) for k, v in dict(
    bark=('B08A5C', '7E5C3C', '4C3626'), bark2=('8F8250', '5F5535', '3A3322'), socket=('3A2A22', '2A1C18', '1A100E'),
    moss=('A5D95E', '63A83E', '36692F'), bamboo=('E1EC96', 'A9C555', '62853A'), cream=('FFF3C8', 'E8D49A', 'B89B62'),
    purple=('C9A8FF', '8E6BE8', '5B3BB0'), void=('4A2D7A', '2E1A52', '1C0F36'), bronze=('8FE3C6', '47AE96', '206A60'),
    gold=('FFE58A', 'E8B93E', 'A67A1E'), red=('FF9A6A', 'E2503A', '9A2430'), mouth=('5E2234', '3A1220', '200A12'),
    leaf=('B8F27A', '6ED15A', '3B9A4C'), petal=('FFFFFF', 'FFE4EE', 'F7B6CD'), ink=('4A3A33', '2B1E1A', '1A100E'), eye=('FBFFC4', 'EAF77E', 'B8D04A')).items()}
INK = np.array([.13, .07, .06])                  # màu viền
LIGHT = np.array([.35, -.55, .75]); LIGHT /= np.linalg.norm(LIGHT)

def unit(v):
    v = np.asarray(v, float); return v/np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)
def sstep(x):
    x = np.clip(x, 0, 1); return x*x*(3-2*x)
def rot(x=0, y=0, z=0):
    """ma trận xoay độ: quanh X rồi Y rồi Z"""
    a, b, c = np.radians([x, y, z]); X = np.array([[1, 0, 0], [0, np.cos(a), -np.sin(a)], [0, np.sin(a), np.cos(a)]])
    Y = np.array([[np.cos(b), 0, np.sin(b)], [0, 1, 0], [-np.sin(b), 0, np.cos(b)]]); Z = np.array([[np.cos(c), -np.sin(c), 0], [np.sin(c), np.cos(c), 0], [0, 0, 1]])
    return Z@Y@X
def bez(pts, n):
    """đường cong mượt qua các điểm (Catmull-Rom), n mẫu cách đều theo độ dài"""
    P = np.asarray(pts, float)
    if len(P) == 2: P = np.array([P[0], (P[0]+P[1])/2, P[1]])
    Q = np.vstack([2*P[0]-P[1], P, 2*P[-1]-P[-2]]); out = []
    for i in range(1, len(Q)-2):
        t = np.linspace(0, 1, 24, endpoint=False)[:, None]; p0, p1, p2, p3 = Q[i-1], Q[i], Q[i+1], Q[i+2]
        out.append(.5*((2*p1)+(-p0+p2)*t+(2*p0-5*p1+4*p2-p3)*t**2+(-p0+3*p1-3*p2+p3)*t**3))
    out.append(P[-1][None]); C = np.vstack(out); L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(C, axis=0), axis=1))]
    q = np.linspace(0, L[-1], n); return np.stack([np.interp(q, L, C[:, i]) for i in range(3)], 1)

class Chain:
    """Trọng số theo chuỗi xương: mỗi đỉnh chiếu lên đường gấp khúc nối các đầu xương; blend mượt quanh mỗi khớp (bề rộng ±blend)."""
    def __init__(self, geo, names, end, blend=1.2):
        self.g = geo; self.names = names; self.blend = blend
        self.P = np.array([geo.head[n] for n in names]+[np.asarray(end, float)+geo.off]); d = np.linalg.norm(np.diff(self.P, axis=0), axis=1); self.S = np.r_[0, np.cumsum(d)]
    def __call__(self, V):
        P, S = self.P, self.S; best = np.full(len(V), 1e9); s = np.zeros(len(V))
        for i in range(len(P)-1):
            a, b = P[i], P[i+1]; ab = b-a; t = np.clip(((V-a)@ab)/max(ab@ab, 1e-9), 0, 1); d = np.linalg.norm(V-(a+t[:, None]*ab), axis=1)
            m = d < best; best[m] = d[m]; s[m] = S[i]+t[m]*(S[i+1]-S[i])
        W = np.zeros((len(V), len(self.g.names)))
        for k, n in enumerate(self.names):
            lo = 1.0 if k == 0 else sstep((s-(S[k]-self.blend))/(2*self.blend))
            hi = 0.0 if k == len(self.names)-1 else sstep((s-(S[k+1]-self.blend))/(2*self.blend))
            W[:, self.g.names.index(n)] = lo-hi
        return W
class Geo:
    def __init__(self, bones, hull=False, lod=1.0):
        self.names = [b[0] for b in bones]; self.parent = [b[1] for b in bones]; self.head = {b[0]: np.array(b[2], float) for b in bones}
        self.off = np.zeros(3); self.hull = hull; self.lod = lod; self.V = []; self.F = []; self.fc = []; self.N = []; self.W = []; self.O = []; self.n = 0; self.tag = {}
    def seg(self, n, lo=6):
        """số đoạn ở chế độ hull ít hơn; luôn chẵn"""
        return max(lo, int(round(n*self.lod/2))*2) if self.hull else n
    def w(self, W, V, s=None):
        if callable(W): return W(V)
        R = np.zeros((len(V), len(self.names)))
        for k, x in ({W: 1.} if isinstance(W, str) else W).items(): R[:, self.names.index(k)] += x
        return R
    def add(self, V, F, pal, W, ol=0., bias=0, color=None, smooth=True, tag='x', orient=True):
        """pal: tên bảng màu, hoặc list tên cho từng mặt. bias: số nguyên cộng vào tông (mảng theo mặt cũng được). color: màu cố định."""
        if self.hull and ol <= 0: return
        V = np.asarray(V, float)+self.off; F = np.asarray(F, int)
        assert not isinstance(pal, list) or len(pal) == len(F), (tag, len(pal), len(F))
        if orient: F = orient_out(V, F)
        a, b, c = V[F[:, 0]], V[F[:, 1]], V[F[:, 2]]; fn = np.cross(b-a, c-a); ar = np.linalg.norm(fn, axis=1); k = ar > 1e-8
        F, fn, ar = F[k], fn[k]/ar[k][:, None], ar[k]
        if isinstance(pal, list): pal = [p for p, kk in zip(pal, k) if kk]
        if not isinstance(bias, (int, float)): bias = np.asarray(bias)[k]
        N = vnorm(V, F, smooth)
        self.V.append(V); self.F.append(F+self.n); self.N.append(N[F] if smooth else np.repeat(fn[:, None], 3, 1)); self.W.append(self.w(W, V)); self.O.append(np.full(len(V), ol)); self.n += len(V)
        if self.hull: self.fc.append(np.zeros((len(F), 3))); self.tag[tag] = self.tag.get(tag, 0)+len(F); return
        if color is not None: cols = np.broadcast_to(np.asarray(color, float), (len(F), 3)).copy()
        else:
            t = fn@LIGHT; tone = np.where(t > .28, 0, np.where(t > -.2, 1, 2))+bias; tone = np.clip(tone, 0, 2)
            names = pal if isinstance(pal, list) else [pal]*len(F); cols = np.array([PAL[n][i] for n, i in zip(names, tone)])
        self.fc.append(cols); self.tag[tag] = self.tag.get(tag, 0)+len(F)
    def ntri(self): return sum(len(f) for f in self.F)
    def out(self):
        """đỉnh theo góc (mỗi tam giác 3 góc) cho meshpack._pack: P, N, K, U, B, W, T"""
        V = np.concatenate(self.V); F = np.concatenate(self.F); N = np.concatenate(self.N); W = np.concatenate(self.W); NB = W.shape[1]
        W = np.pad(W, ((0, 0), (0, max(0, 4-NB)))); top = np.argsort(-W, 1)[:, :4]; Wt = np.take_along_axis(W, top, 1); Wt /= np.maximum(Wt.sum(1, keepdims=True), 1e-9)
        return V, F, N, np.concatenate(self.fc) if self.fc and not self.hull else None, top.astype(np.uint8), Wt.astype(np.float32), np.concatenate(self.O)

def orient_out(V, F):
    c = V[np.unique(F)].mean(0); a, b, d = V[F[:, 0]], V[F[:, 1]], V[F[:, 2]]
    return F[:, ::-1] if (np.cross(b-a, d-a)*((a+b+d)/3-c)).sum() < 0 else F
def vnorm(V, F, smooth=True):
    n = np.cross(V[F[:, 1]]-V[F[:, 0]], V[F[:, 2]]-V[F[:, 0]])
    if not smooth: return np.zeros_like(V)
    _, inv = np.unique(np.round(V, 4), axis=0, return_inverse=True); inv = inv.reshape(-1); A = np.zeros((inv.max()+1, 3))
    for i in range(3): np.add.at(A, inv[F[:, i]], n)
    return unit(A[inv])

# ---------------------------------------------------------------- khối cơ bản
def frames(path, up):
    T = unit(np.gradient(path, axis=0)); U = np.zeros_like(T); u = np.asarray(up, float)
    for i in range(len(path)):
        u = u-(u@T[i])*T[i]
        if np.linalg.norm(u) < 1e-6: u = np.cross(T[i], [1., 0, 0]) if abs(T[i][0]) < .9 else np.cross(T[i], [0, 1., 0])
        u = unit(u); U[i] = u
    return T, U, np.cross(T, U)
def loft(path, rx, ry=None, seg=12, up=(0, 0, 1.), ridge=0., rough=0., cap0=True, cap1=True, seed=0, plate=3, hull=False, phase=0.):
    """Ống theo path. rx, ry: bán kính từng vòng (ry mặc định = rx). ridge: rãnh dọc (đỉnh lẻ nhô, đỉnh chẵn lõm). rough: nhám theo mảng.
    Trả V, F, rid (số vòng của từng đỉnh, để chia trọng số nếu cần), groove (mặt nào ở rãnh)."""
    path = np.asarray(path, float); n = len(path); rx = np.broadcast_to(np.asarray(rx, float), (n,)); ry = rx if ry is None else np.broadcast_to(np.asarray(ry, float), (n,))
    T, U, S = frames(path, up); a = 2*np.pi*np.arange(seg)/seg+phase; rng = np.random.default_rng(seed); noise = rng.uniform(-1, 1, (n//plate+2, seg))
    zig = np.where(np.arange(seg) % 2 == 1, 1., -1.)
    ring = np.ones((n, seg))
    if not hull: ring += ridge*zig[None]+rough*noise[np.arange(n)//plate]
    else: ring += ridge*.6
    V = np.concatenate([path[i]+S[i]*(rx[i]*ring[i]*np.cos(a))[:, None]+U[i]*(ry[i]*ring[i]*np.sin(a))[:, None] for i in range(n)])
    F = []; G = []
    for i in range(n-1):
        for j in range(seg):
            k = (j+1) % seg; p, q, r, t = i*seg+j, i*seg+k, (i+1)*seg+k, (i+1)*seg+j
            F += [(p, q, r), (p, r, t)]; G += [zig[j] < 0 or zig[k] < 0]*2
    rid = np.repeat(np.arange(n), seg)
    for i, on, d in ((0, cap0, -1), (n-1, cap1, 1)):
        if on and max(rx[i], ry[i]) > 1e-6:
            o = len(V); V = np.r_[V, path[i][None]+T[i]*d*max(rx[i], ry[i])*.15]; rid = np.r_[rid, i]
            for j in range(seg):
                k = (j+1) % seg; F.append((i*seg+j, i*seg+k, o)); G.append(False)
    return V, np.array(F), rid, np.array(G)
def ellipsoid(c, r, R=None, lat=6, lon=10):
    """elip: lat dải vĩ độ, lon đoạn kinh độ"""
    v = np.linspace(0, np.pi, lat+1)[1:-1]; u = 2*np.pi*np.arange(lon)/lon; P = [[0, 0, 1.]]
    for t in v:
        for s in u: P.append([np.sin(t)*np.cos(s), np.sin(t)*np.sin(s), np.cos(t)])
    P.append([0, 0, -1.]); P = np.array(P); F = []; m = len(v)
    for j in range(lon): F.append((0, 1+j, 1+(j+1) % lon))
    for i in range(m-1):
        for j in range(lon):
            k = (j+1) % lon; a0, a1, a2, a3 = 1+i*lon+j, 1+i*lon+k, 1+(i+1)*lon+k, 1+(i+1)*lon+j; F += [(a0, a3, a2), (a0, a2, a1)]
    e = len(P)-1
    for j in range(lon): F.append((e, 1+(m-1)*lon+(j+1) % lon, 1+(m-1)*lon+j))
    P = P*np.asarray(r, float)
    if R is not None: P = P@np.asarray(R).T
    return P+np.asarray(c, float), np.array(F)
def spike(a, b, r, seg=6, bend=None, r1=0.):
    """gai/nón từ a (đáy) tới b (nhọn)"""
    a, b = np.asarray(a, float), np.asarray(b, float); path = np.array([a, (a+b)/2+(0 if bend is None else np.asarray(bend, float)), b])
    return loft(path, [r, r*.55+r1*.3, r1], None, seg, up=(0, 0, 1.) if abs(unit(b-a)[2]) < .9 else (1., 0, 0), cap0=True, cap1=False)
def disc(c, normal, r, h, seg=12, taper=1.):
    """đĩa dày h có trục normal, mép dưới bán kính r, trên r*taper"""
    c = np.asarray(c, float); n = unit(normal); path = np.array([c-n*h/2, c+n*h/2]); return loft(path, [r, r*taper], None, seg, up=(0, 0, 1.) if abs(n[2]) < .9 else (1., 0, 0), cap0=True, cap1=True)[:2]
def leaf(base, tip, side, width, rise=.12):
    """lá phẳng hai mặt: base->tip dọc, side: hướng bề rộng; 5 đỉnh, 8 mặt"""
    base, tip = np.asarray(base, float), np.asarray(tip, float); m = (base+tip)/2; s = unit(side)*width/2; d = tip-base; nrm = unit(np.cross(d, s))*rise*np.linalg.norm(d)
    V = np.array([base, m+s, tip, m-s, m+nrm*.5, m-nrm*.5]); F = [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (1, 0, 5), (2, 1, 5), (3, 2, 5), (0, 3, 5)]
    return V, np.array(F)
def blade(base, tip, side, width):
    """lá dẹt hai mặt, 4 mặt: nhẹ cho hoa lá"""
    base, tip = np.asarray(base, float), np.asarray(tip, float); m = (base+tip)/2; s = unit(side)*width/2
    return np.array([base, m+s, tip, m-s]), np.array([(0, 1, 2), (0, 2, 3), (1, 0, 3), (1, 3, 2)])
def star(c, normal, r_out, r_in, n, h, up=(0, 0, 1.)):
    """sao n cánh dày h (mặt trời trống đồng)"""
    c = np.asarray(c, float); nn = unit(normal); u = unit(np.cross(nn, up)); v = np.cross(nn, u); P = []
    for i in range(2*n):
        a = np.pi*i/n; r = r_out if i % 2 == 0 else r_in; P.append(c+u*np.cos(a)*r+v*np.sin(a)*r)
    P = np.array(P); V = np.vstack([P+nn*h/2, P-nn*h/2, (c+nn*h/2)[None], (c-nn*h/2)[None]]); m = 2*n; F = []
    for i in range(m):
        k = (i+1) % m; F += [(2*m, i, k), (2*m+1, m+k, m+i), (i, m+i, m+k), (i, m+k, k)]
    return V, np.array(F)
def box(c, size, R=None):
    c = np.asarray(c, float); s = np.asarray(size, float)/2
    V = np.array([[x, y, z] for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)])*s
    F = [(0, 1, 3), (0, 3, 2), (4, 6, 7), (4, 7, 5), (0, 4, 5), (0, 5, 1), (2, 3, 7), (2, 7, 6), (0, 2, 6), (0, 6, 4), (1, 5, 7), (1, 7, 3)]
    if R is not None: V = V@np.asarray(R).T
    return V+c, np.array(F)
