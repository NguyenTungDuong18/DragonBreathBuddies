"""Bộ dựng mesh mềm có UV cho rừng tre. Tọa độ Roblox (x phải, y lên, trước -Z), mặt ngoài ngược chiều kim đồng hồ.
G gom đỉnh, pháp tuyến, màu (0..1), UV (v đi xuống như ảnh). export() ghi thẳng bằng meshpack._pack."""
import math, os, sys
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'world'))
from kit import *
UP = V3(0, 1, 0)
BOX = lambda x0, y0, x1, y1: ((x0 + 4) / 1024, (y0 + 4) / 1024, (x1 - 4) / 1024, (y1 - 4) / 1024)
SUN, DIM, FOOT = BOX(0, 0, 128, 1024), BOX(128, 0, 256, 1024), BOX(256, 0, 352, 1024)                                        # vỏ tre: lặp theo v
STONE, MOSSED, HUSK = BOX(352, 0, 512, 512), BOX(352, 512, 512, 1024), BOX(896, 576, 1024, 1024)
SPRAY, SHADY, HANG, FERN = BOX(512, 0, 1024, 288), BOX(512, 288, 1024, 576), BOX(512, 576, 704, 1024), BOX(704, 576, 896, 1024)  # các ô của BambooAtlas
def tri(x): return 1 - abs(x % 2 - 1)                                                                                         # sóng tam giác: lặp gương nên không lộ mối nối

def rough(p, seed=0):
    """nhiễu mềm -1..1 theo điểm (n, 3)"""
    p = np.atleast_2d(np.asarray(p, float)) + seed * 17.31; i = np.floor(p); f = p - i; f = f * f * (3 - 2 * f); out = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                h = np.sin((i[:, 0] + dx) * 127.1 + (i[:, 1] + dy) * 311.7 + (i[:, 2] + dz) * 74.7) * 43758.5453; h = h - np.floor(h)
                out = out + h * (f[:, 0] if dx else 1 - f[:, 0]) * (f[:, 1] if dy else 1 - f[:, 1]) * (f[:, 2] if dz else 1 - f[:, 2])
    return out * 2 - 1
def fbm(p, seed=0, n=3): p = np.atleast_2d(np.asarray(p, float)); return sum(rough(p * 2 ** k, seed + k) * .5 ** k for k in range(n)) / 1.6
def C3(c): return np.array(c[:3], float) / 255

class G:
    def __init__(s): s.P = []; s.N = []; s.C = []; s.U = []; s.T = []; s.n = 0; s.keep = None  # keep(P): có giữ thẻ lá này không
    def add(s, P, T, C, U=None, N=None):
        P = np.asarray(P, float).reshape(-1, 3); T = np.asarray(T, int).reshape(-1, 3)
        if N is None:
            f = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]); N = np.zeros_like(P)
            for k in range(3): np.add.at(N, T[:, k], f)
        N = np.asarray(N, float).reshape(-1, 3); N = N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
        C = np.asarray(C, float); C = np.tile(C, (len(P), 1)) if C.ndim == 1 else C
        s.P.append(P); s.N.append(N); s.C.append(C); s.U.append(np.full((len(P), 2), .27) if U is None else np.asarray(U, float)); s.T.append(T + s.n); s.n += len(P); return s
    def join(s, g, R=None, t=(0, 0, 0), k=1.0):
        R = np.eye(3) if R is None else R
        for P, N, C, U, T in zip(g.P, g.N, g.C, g.U, g.T): s.P.append((P * k) @ R.T + np.asarray(t, float)); s.N.append(N @ R.T); s.C.append(C); s.U.append(U); s.T.append(T - T.min() * 0 + s.n)
        s.n += g.n; return s
    def flat(s, m, R=None, t=(0, 0, 0), k=1.0):
        """gộp một khối phẳng dựng bằng kit.M"""
        R = np.eye(3) if R is None else R
        for f, c in zip(m.F, m.C):
            P = np.array([m.V[i] for i in f]) * k @ R.T + np.asarray(t, float); s.add(P, [(0, i, i + 1) for i in range(1, len(f) - 1)], C3(c), N=np.tile(np.cross(P[1] - P[0], P[2] - P[0]), (len(f), 1)))
        return s
    def tube(s, P, R, n, col, uv=None, cap=False, bump=None):
        """ống mềm dọc P. R: dãy bán kính; col(i, j, điểm) -> màu 0..1; uv = (số nửa vòng gương, dãy v, ô atlas hoặc mỗi vòng một ô); bump(điểm) cộng vào bán kính"""
        P = np.asarray(P, float); m = len(P); R = np.full(m, R) if np.isscalar(R) else np.asarray(R, float); V = []; C = []; U = []; last = None; cells = uv[2] if uv and isinstance(uv[2], list) else [uv and uv[2]] * m
        for i in range(m):
            t = unit(P[min(i + 1, m - 1)] - P[max(i - 1, 0)]); sd = np.cross(t, V3(0, 0, 1) if abs(t[2]) < .9 else V3(1, 0, 0)) if last is None else last - t * np.dot(last, t); sd = unit(sd); last = sd; uu = np.cross(sd, t)
            for j in range(n + 1):
                a = j / n * 2 * math.pi; d = uu * math.cos(a) + sd * math.sin(a); r = R[i] + (bump(i / (m - 1), j % n / n, P[i] + d * R[i]) if bump else 0); V.append(P[i] + d * r); C.append(col(i, j % n, V[-1])); U.append((lerp(cells[i][0], cells[i][2], tri(j / n * uv[0])), uv[1][i]) if uv else (.27, .27))
        w = n + 1; T = []
        for i in range(m - 1):
            for j in range(n): a, b, c, d = i * w + j, i * w + j + 1, (i + 1) * w + j + 1, (i + 1) * w + j; T += [(a, b, c), (a, c, d)]
        V = np.array(V); T = np.array(T); f = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]); N = np.zeros_like(V)
        if np.sum(f * (V[T].mean(1) - P[np.minimum(np.arange(len(T)) // (2 * n), m - 1)])) < 0: T = T[:, ::-1]; f = -f
        for k in range(3): np.add.at(N, T[:, k], f)
        for i in range(m): x = N[i * w] + N[i * w + n]; N[i * w] = N[i * w + n] = x                      # nối mép
        s.add(V, T, C, U, N)
        if cap:
            for i, sg in ((0, -1), (m - 1, 1)):
                q = V[i * w:i * w + n]; d = unit(P[-1] - P[-2]) if sg > 0 else unit(P[0] - P[1]); o = [(k, (k + 1) % n, n) for k in range(n)]; X = np.vstack([q, P[i][None]])
                if np.dot(np.cross(X[1] - X[0], X[n] - X[0]), d) < 0: o = [(b, a, c) for a, b, c in o]
                s.add(X, o, cap if not isinstance(cap, bool) else C[i * w], np.tile([.94, .8], (n + 1, 1)) if uv else None, np.tile(d, (n + 1, 1)))
        return s
    def card(s, o, x, y, uv, col=(1, 1, 1), soft=None, bend=0.0):
        """thẻ ảnh: o giữa cạnh đáy ảnh (hoặc giữa mép trên nếu y hướng xuống), x nửa bề ngang, y chiều cao; bend gập võng ở giữa"""
        o, x, y = (np.asarray(q, float) for q in (o, x, y)); u0, v0, u1, v1 = uv; n = np.cross(x, y); n = unit(n); b = n * bend
        P = [o - x, o + x, o - x + y * .5 + b, o + x + y * .5 + b, o - x + y, o + x + y]; vm = (v0 + v1) / 2; U = [(u0, v1), (u1, v1), (u0, vm), (u1, vm), (u0, v0), (u1, v0)]
        if s.keep and not s.keep(P): return s
        soft = unit(n * .3 + UP * 1.0) if soft is None else unit(soft); s.add(P, [(0, 1, 3), (0, 3, 2), (2, 3, 5), (2, 5, 4)], col, U, np.tile(soft, (6, 1))); return s
    def side(s, o, d, up, L, H, uv, soft=None, flat=False):
        """thẻ cành vươn ngang: gốc ở giữa mép trái ảnh, đi theo d dài L, cao H; flat: hai tam giác cho bản xa"""
        o, d, up = np.asarray(o, float), unit(d), unit(up); u0, v0, u1, v1 = uv; a = up * H * .42; b = up * -H * .58; m = d * L * .5; e = d * L - UP * L * .12
        P = [o + b, o + a, o + m + b, o + m + a, o + e + b, o + e + a]; um = (u0 + u1) / 2; U = [(u0, v1), (u0, v0), (um, v1), (um, v0), (u1, v1), (u1, v0)]
        if s.keep and not s.keep(P): return s
        soft = unit(UP * .9 + d * .5) if soft is None else unit(soft); s.add(P, [(0, 4, 5), (0, 5, 1)] if flat else [(0, 2, 3), (0, 3, 1), (2, 4, 5), (2, 5, 3)], (1, 1, 1), U, np.tile(soft, (6, 1))); return s
    def rock(s, c, r, seed, cols, moss, detail=2, amp=.3, up=.45, floor=None):
        """tảng đá: cầu 20 mặt chia nhỏ, đẽo thành mặt vát rồi làm sần; rêu bám phía trên. cols = (sáng, tối)"""
        P, T = ico(detail); c = np.asarray(c, float); r = np.asarray(r if np.iterable(r) else (r, r, r), float); rng = np.random.default_rng(seed); k = np.ones(len(P))
        for _ in range(11): d = unit(rng.normal(size=3)); h = rng.uniform(.62, .95); q = P @ d; k = np.minimum(k, np.where(q > h, h / np.maximum(q, 1e-6), 1))          # cắt mặt phẳng
        k = k * (1 + amp * .35 * fbm(P * 2.1, seed) + amp * .2 * rough(P * 7, seed + 5)); Q = P * k[:, None] * r + c
        f = np.cross(Q[T[:, 1]] - Q[T[:, 0]], Q[T[:, 2]] - Q[T[:, 0]]); N = np.zeros_like(Q)
        for i in range(3): np.add.at(N, T[:, i], f)
        N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9); a, b = C3(cols[0]), C3(cols[1]); g = np.clip(.5 + .7 * fbm(P * 3.3, seed + 2), 0, 1)[:, None]; C = b + (a - b) * g
        low = np.clip((Q[:, 1] - Q[:, 1].min()) / (r[1] * 1.1), .35, 1)[:, None]; C = C * (.55 + .45 * low); w = np.clip((N[:, 1] - up + .45 * fbm(P * 4, seed + 9)) * 3.2, 0, 1)[:, None]; m = C3(moss) * (.75 + .5 * g); C = C * (1 - w) + m * w
        return s.add(Q, T, C.clip(0, 1), N=N)
    def slab(s, c, size, col, R=None, seed=0, bev=.12, moss=None):
        """phiến đá, gỗ vát mép, hơi lệch"""
        c = np.asarray(c, float); h = np.asarray(size, float) / 2; R = np.eye(3) if R is None else R; b = min(bev, h.min() * .45); X = []
        for ax in range(3):
            for sg in (-1, 1):
                u_, v_ = (ax + 1) % 3, (ax + 2) % 3; q = []
                for du, dv in ((-1, -1), (1, -1), (1, 1), (-1, 1)): p = np.zeros(3); p[ax] = sg * h[ax]; p[u_] = du * (h[u_] - b); p[v_] = dv * (h[v_] - b); q.append(p)
                X.append((ax, sg, q))
        def quad(q, n, k=1.0):
            q = np.array(q); n = unit(n)
            if np.dot(np.cross(q[1] - q[0], q[2] - q[0]), n) < 0: q = q[::-1]
            j = np.array([.5 * bev * rough(p * .37 + c * .11, seed)[0] for p in q])[:, None]; W = (q * (1 + j / np.maximum(np.linalg.norm(q, axis=1, keepdims=True), .1))) @ R.T + c; nn = R @ n
            cc = C3(col) * k * (.88 + .24 * rnd(seed, *(q.mean(0) * 1.0)))
            if moss is not None and nn[1] > .5: cc = cc * .35 + C3(moss) * .65 if rnd(seed, 5) > .4 else cc
            s.add(W, [(0, 1, 2), (0, 2, 3)][:len(q) - 2], np.clip(cc, 0, 1), N=np.tile(nn, (len(q), 1)))
        for ax, sg, q in X: n = np.zeros(3); n[ax] = sg; quad(q, n, 1.0 if ax != 1 or sg > 0 else .6)
        for ax in range(3):                                                                    # mười hai cạnh vát
            u_, v_ = (ax + 1) % 3, (ax + 2) % 3
            for a in (-1, 1):
                for d in (-1, 1):
                    q = []
                    for e, w in ((-1, 0), (1, 0), (1, 1), (-1, 1)):
                        p = np.zeros(3); p[ax] = e * (h[ax] - b); p[u_] = a * (h[u_] - (b if w else 0)); p[v_] = d * (h[v_] - (0 if w else b)); q.append(p)
                    n = np.zeros(3); n[u_] = a; n[v_] = d; quad(q, n, 1.12)
        for a in (-1, 1):                                                                      # tám góc
            for d in (-1, 1):
                for e in (-1, 1): k = np.array([a, d, e], float); quad([k * (h - b * (1 - np.eye(3)[i])) for i in range(3)], k, 1.1)
        return s
    def tris(s): return sum(len(t) for t in s.T)
    def arrays(s): return np.vstack(s.P), np.vstack(s.N), np.vstack(s.C), np.vstack(s.U), np.vstack(s.T)

_ICO = {}
def ico(k):
    if k in _ICO: return _ICO[k]
    if k == 0:
        t = (1 + 5 ** .5) / 2; P = [(-1, t, 0), (1, t, 0), (-1, -t, 0), (1, -t, 0), (0, -1, t), (0, 1, t), (0, -1, -t), (0, 1, -t), (t, 0, -1), (t, 0, 1), (-t, 0, -1), (-t, 0, 1)]
        T = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
    else:
        P0, T0 = ico(k - 1); P = [tuple(p) for p in P0]; mid = {}; T = []
        def m(a, b):
            key = (min(a, b), max(a, b))
            if key not in mid: mid[key] = len(P); P.append(tuple(np.add(P[a], P[b]) / 2))
            return mid[key]
        for a, b, c in T0: ab, bc, ca = m(a, b), m(b, c), m(c, a); T += [(a, ab, ca), (b, bc, ab), (c, ca, bc), (ab, bc, ca)]
    P = np.array(P, float); P /= np.linalg.norm(P, axis=1, keepdims=True); _ICO[k] = (P, np.array(T)); return _ICO[k]

def export_g(g, name, out):
    import meshpack
    P, N, C, U, T = g.arrays(); n = len(P); K = np.ones((n, 4), np.float32); K[:, :3] = C.clip(0, 1); uv = np.ptp(U) > 0; Z = np.zeros((n, 4), np.uint8)
    body, nv, nt = meshpack._pack(P.astype(np.float32), N.astype(np.float32), K, U.astype(np.float32), Z, Z.astype(np.float32), T.astype(np.int32).reshape(-1), uv, False)
    p = os.path.join(out, name + '.luau'); open(p, 'w', newline='\n', encoding='utf8').write('-- Tự sinh bởi art/bamboo/build_bamboo.py, đừng sửa tay\nreturn {mesh=' + body + '}\n'); print(name, 'đỉnh', nv, 'tam giác', nt, 'KB', os.path.getsize(p) // 1024)
