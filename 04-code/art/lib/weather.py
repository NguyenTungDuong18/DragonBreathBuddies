"""Làm cũ một khối phẳng (kit.M) trước khi xuất: chia nhỏ mặt lớn, bo pháp tuyến chỗ cong, rồi nướng vào màu đỉnh
bóng khuất (AO), mòn cạnh, vệt nước chảy, chân ẩm, rêu. Tọa độ Roblox. bake(m, name) -> mảng cho meshpack._pack."""
import math
import numpy as np
# phát sáng, trong suốt hoặc nhuộm màu lúc chạy: giữ nguyên
SKIP = ('WorldLantern', 'WorldFlame', 'WorldCluster', 'WorldShroom', 'WorldLotus', 'WorldCaveEyes', 'WorldShaft', 'WorldEmblem', 'WorldFall', 'WorldCloud', 'WorldBird', 'WorldBanner', 'WorldRice', 'WorldFar', 'WorldTerrace', 'WorldPaddy', 'YardRingGlow')
# tên -> (rêu 0..1, bẩn 0..1, số lần tam giác được tăng); không có thì DEFAULT
DEFAULT = (.35, .8, 1.25)
TUNE = {
    'WorldVillage': (.25, 1, 1), 'WorldLiftNet': (.15, 1, 1), 'WorldTerrace': (0, 0, 1), 'WorldPaddy': (0, 0, 1),
    'WorldWallSeg': (.6, .8, 1), 'WorldWallTower': (.6, .8, 1), 'WorldGateGrand': (.5, .8, 1), 'WorldGateRuin': (.8, 1, 1.5), 'WorldChamTower': (.5, .8, 1.3), 'WorldTemple': (.4, .8, 1), 'WorldCommunalHouse': (.3, .7, 1), 'WorldWaterPavilion': (.3, .7, 1), 'WorldDrumMonument': (0, .7, 1), 'WorldPagodaTower': (.3, .6, 1), 'WorldChamGreat': (.35, .7, 1), 'YardHouse': (.3, .8, 1.15), 'YardHouse1': (.3, .8, 1),
    'WorldLantern': (0, 0, 1), 'YardPlaza': (.45, 1, 1), 'YardTamQuan': (.45, 1, 1), 'YardDragonPillar': (.15, .8, 1), 'YardRing': (0, .6, 1),
    'WorldMother': (.85, .8, 1), 'WorldCaveMouth': (.7, 1, 1.3), 'WorldStack': (.7, 1, 1), 'WorldNestRock': (.8, 1, 1), 'WorldFar': (0, .3, 1), 'WorldDragonStatue': (.6, 1, 1.2), 'WorldStoneLantern': (.7, 1, 1.4), 'WorldStoneBridge': (.7, 1, 1),
    'WorldLighthouse': (.25, .7, 1), 'WorldCliffStairs': (.8, 1, 1.4), 'YardIsle': (.8, 1, 1), 'YardBridge': (.2, 1, 1), 'YardPortal': (.12, .8, 1), 'YardPedestal': (.5, 1, 1), 'WorldDrum': (0, .7, 1), 'WorldJunk': (.1, 1, 1), 'WorldSampan': (.1, 1, 2), 'WorldRaftRoof': (.3, 1, 3), 'WorldBuffalo': (0, .5, 1.2),
}
def tune(name):
    k = max((t for t in TUNE if name.startswith(t)), key=len, default=None); return TUNE[k] if k else DEFAULT

# ---- ảnh SceneTrim (art/world/paint_scene.py): mỗi mặt chọn dải theo bảng màu gốc của nó ----
TILE, BRICK, WOOD, STONE = range(4); STRAW, METAL = 4, 5          # rơm dùng dải gỗ nhưng thớ chạy xuôi mái; đồng, thếp vàng dùng dải đá phóng to cho mịn, có gỉ xanh
PALETTE = [(TILE, [(226, 112, 74), (196, 82, 60), (146, 52, 52), (176, 128, 98), (146, 106, 84), (104, 78, 70), (96, 170, 150), (64, 134, 122), (40, 96, 96), (255, 184, 62), (238, 150, 42), (190, 94, 34)]),
    (BRICK, [(214, 122, 84), (190, 100, 70), (156, 78, 60), (208, 112, 74), (182, 90, 62), (146, 72, 54)]), (WOOD, [(214, 164, 106), (158, 102, 64), (104, 66, 46), (226, 84, 62), (196, 52, 44), (140, 34, 40), (176, 116, 70), (132, 84, 54), (88, 56, 42), (214, 214, 122), (172, 184, 92), (118, 140, 70)]),
    (STONE, [(224, 228, 224), (186, 196, 200), (132, 146, 164), (238, 232, 214), (206, 198, 180), (160, 152, 142), (255, 238, 204), (232, 206, 168),  (92, 150, 82), (58, 108, 70), (160, 228, 196), (96, 188, 162), (50, 134, 130)]), (METAL, [(255, 200, 88), (206, 142, 58), (92, 56, 44), (176, 128, 70), (150, 106, 60)]), (STRAW, [(238, 204, 120), (208, 168, 92), (166, 128, 72)])]
_PC = np.array([c for _, q in PALETTE for c in q], float); _PB = np.array([b for b, q in PALETTE for _ in q])
def band_of(C, name):
    """dải theo màu gốc gần nhất. C: (n, 3) 0..255"""
    b = _PB[((C[:, None] - _PC[None]) ** 2).sum(2).argmin(1)]
    if name.startswith(('WorldMother', 'WorldDragonStatue', 'WorldCaveMouth', 'WorldStack', 'WorldNestRock', 'WorldStal', 'WorldStele', 'WorldStairDragon', 'WorldBuffalo', 'YardStatue', 'YardIsle', 'WorldStoneLantern')): b[:] = STONE
    if name.startswith(('WorldDrum', 'WorldBrazier', 'YardEgg', 'YardPedestal')): b[C[:, 0] > C[:, 2] + 18] = METAL       # đồ đồng; phần xám vẫn là đá
    if name == 'YardPlaza': b[:] = np.where(C[:, 0] > C[:, 2] + 18, BRICK, STONE)       # viên đậm nhạt khác nhau vẫn cùng một loại gạch
    if name == 'WorldMother': b[C[:, 1] > C[:, 0] + 25] = TILE       # vảy đá: dải ngói phóng to
    return b
def _axes(m, T):
    """trục dài nhất của từng khối rời (thớ gỗ chạy dọc nó), cho mỗi tam giác"""
    root = list(range(len(m.V)))
    def find(i):
        while root[i] != i: root[i] = root[root[i]]; i = root[i]
        return i
    for f in m.F:
        a = find(f[0])
        for i in f[1:]: root[find(i)] = a
    r = np.array([find(i) for i in range(len(root))]); V = np.asarray(m.V, float); out = np.zeros((len(V), 3)); o = np.argsort(r, kind='stable')
    for q in np.split(o, np.flatnonzero(np.diff(r[o])) + 1): X = V[q] - V[q].mean(0); out[q] = np.linalg.eigh(X.T @ X)[1][:, -1]
    return out[T[:, 0]]
def trim_uv(A, fn, band, axis, scale):
    """u chạy theo stud và lặp mỗi 32 stud; v nằm trọn trong dải của nó (dải cao 8 stud, họa tiết lặp mỗi 2 stud)"""
    hor = fn * [1, 0, 1]; az = np.arctan2(hor[:, 0], hor[:, 2]); az = np.where(np.linalg.norm(hor, axis=1) > .12, np.round(az / (math.pi / 8)) * math.pi / 8, 0); uax = np.stack([np.cos(az), 0 * az, -np.sin(az)], 1)
    wood = axis - fn * (axis * fn).sum(1, keepdims=True); ok = (band == WOOD) & (np.linalg.norm(wood, axis=1) > .5); uax = np.where(ok[:, None], wood, uax); straw = band == STRAW
    uax = uax - fn * (uax * fn).sum(1, keepdims=True); uax /= np.maximum(np.linalg.norm(uax, axis=1, keepdims=True), 1e-9); vax = np.cross(uax, fn); flip = vax[:, 1] > 0; vax[flip] *= -1       # v đi xuống như ảnh
    uax, vax = np.where(straw[:, None], vax, uax), np.where(straw[:, None], uax, vax); U = np.einsum('ijk,ik->ij', A, uax) * scale; V = np.einsum('ijk,ik->ij', A, vax) * scale; lo, hi = V.min(1, keepdims=True), V.max(1, keepdims=True); off = np.floor(lo / 2) * 2
    for k in (4, 8): o = np.floor(lo / k) * k; off = np.where(hi - o <= 7.9, o, off)          # dời theo bước lớn nhất còn lọt: mặt kề nhau dùng chung đỉnh
    V = V - off
    U -= np.floor(U.min(1, keepdims=True) / 32) * 32; row = np.select([straw, band == METAL], [WOOD, STONE], band)[:, None]; return np.stack([U / 32, (row + np.clip(V / 8, .004, .996)) / 4], 2).reshape(-1, 2)

def noise(p, seed=0):
    p = np.asarray(p, float) + seed * 17.31; i = np.floor(p); f = p - i; f = f * f * (3 - 2 * f); out = 0
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1):
                h = np.sin((i[:, 0] + a) * 127.1 + (i[:, 1] + b) * 311.7 + (i[:, 2] + c) * 74.7) * 43758.5453
                out = out + (h - np.floor(h)) * abs(1 - a - f[:, 0]) * abs(1 - b - f[:, 1]) * abs(1 - c - f[:, 2])
    return out
def fbm(p, seed=0, n=3): return sum(noise(np.asarray(p) * 2 ** k, seed + k) * .5 ** k for k in range(n)) / (2 - .5 ** (n - 1))

def grade(c):
    """bảng màu gai góc: bớt rực, xanh lá ngả rêu, vàng ngả đồng cũ. c: (n, 3) sRGB 0..1"""
    c = np.asarray(c, float); l = (c @ [.3, .59, .11])[:, None]; r, g, b = c.T; out = l + (c - l) * .82
    green = np.clip((g - np.maximum(r, b)) * 5, 0, 1)[:, None]; out = out * (1 - green) + (l * [.86, .98, .56]) * green * .9 + out * green * .1
    gold = np.clip((np.minimum(r, g) - b) * 2.4, 0, 1)[:, None] * (1 - green); out = out * (1 - gold * .22 * np.array([.6, 1, 1.15]))
    return np.clip(out * (1.0 - .2 * l), 0, 1)

def _split(P, C, W, T, L):
    """cắt mọi cạnh dài hơn L ở trung điểm; hai mặt chung cạnh cắt cùng chỗ nên không hở"""
    for _ in range(12):
        A = P[T]; e = np.linalg.norm(A - A[:, [1, 2, 0]], axis=2) > L; n = e.sum(1)
        if not n.any(): break
        # chỉ cắt cạnh dài nhất mỗi mặt cộng cạnh hàng xóm đã cắt: đơn giản nhất là cắt hết cạnh dài
        out = [T[n == 0]]; oc = [C[n == 0]]; newP = []; newW = []; base = len(P)
        def mid(a, b):
            nonlocal base
            newP.append((P[a] + P[b]) / 2); newW.append((W[a] + W[b]) / 2); r = np.arange(base, base + len(a)); base += len(a); return r
        for k in range(3):
            s = (n == 1) & e[:, k]; t = np.roll(T[s], -k, 1)
            if len(t): m = mid(t[:, 0], t[:, 1]); out += [np.stack([t[:, 0], m, t[:, 2]], 1), np.stack([m, t[:, 1], t[:, 2]], 1)]; oc += [C[s]] * 2
            s = (n == 2) & ~e[:, k]; t = np.roll(T[s], -k, 1)          # cạnh 0-1 ngắn
            if len(t): a, b = mid(t[:, 1], t[:, 2]), mid(t[:, 2], t[:, 0]); out += [np.stack([t[:, 0], t[:, 1], a], 1), np.stack([t[:, 0], a, b], 1), np.stack([b, a, t[:, 2]], 1)]; oc += [C[s]] * 3
        s = n == 3; t = T[s]
        if len(t): a, b, c = mid(t[:, 0], t[:, 1]), mid(t[:, 1], t[:, 2]), mid(t[:, 2], t[:, 0]); out += [np.stack(x, 1) for x in ((t[:, 0], a, c), (a, t[:, 1], b), (c, b, t[:, 2]), (a, b, c))]; oc += [C[s]] * 4
        P = np.vstack([P] + newP); W = np.vstack([W] + newW); T = np.vstack(out); C = np.vstack(oc)
    return P, C, W, T

def _group(X):
    _, inv = np.unique(np.round(X, 3), axis=0, return_inverse=True); return inv.reshape(-1)

def bake(m, name, bones=None, smooth=False, rays=20):
    far = name.endswith('Far') or name.startswith('YardFar'); moss, dirt, grow = tune(name)
    V = np.asarray(m.V, float); T = []; C = []
    for f, c in zip(m.F, m.C):
        for i in range(1, len(f) - 1): T.append((f[0], f[i], f[i + 1])); C.append(c[:3])
    T = np.array(T); C = np.array(C, float); C = np.hstack([C / 255, band_of(C, name)[:, None], _axes(m, T)]); names = [b[0] for b in bones] if bones else []; W = np.zeros((len(V), max(len(names), 1)))
    for i, w in enumerate(m.W if bones else []):
        for n, x in (w or {names[0]: 1.0}).items(): W[i, names.index(n)] = x
    ar = np.linalg.norm(np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]), axis=1); T, C = T[ar > 1e-6], C[ar > 1e-6]
    size = np.ptp(V[T.reshape(-1)], axis=0); P = V
    if not far and grow > 1:
        want = min(max(len(T) * grow, 250), 17500); lo, hi = .5, float(size.max()) * 1.5; best = None
        for _ in range(9):
            L = math.sqrt(lo * hi); r = _split(V, C, W, T, L)
            if len(r[3]) > want: lo = L
            else: hi = L; best = r
        P, C, W, T = best or (V, C, W, T)
    band, axis, C = C[:, 3].astype(int), C[:, 4:], C[:, :3]; A = P[T]; fn = np.cross(A[:, 1] - A[:, 0], A[:, 2] - A[:, 0]); area = np.linalg.norm(fn, axis=1); fn /= np.maximum(area, 1e-9)[:, None]; band[(band == TILE) & (fn[:, 1] < .15) & (name != 'WorldMother')] = WOOD; band[(band == BRICK) & (fn[:, 1] > .97) & name.startswith('YardHouse')] = WOOD
    longest = np.linalg.norm(A - A[:, [1, 2, 0]], axis=2).max(1); UV = trim_uv(A, fn, band, axis, np.minimum(np.where(band == METAL, .3, .3 if name == 'WorldMother' else 1), 5.9 / longest)[:, None])
    X = A.reshape(-1, 3); N = np.repeat(fn, 3, 0); K = np.repeat(grade(C), 3, 0); g = _group(X); order = np.argsort(g, kind='stable'); cut = np.flatnonzero(np.diff(g[order])) + 1
    SN = N.copy(); SK = K.copy(); edge = np.zeros(len(X)); w = np.repeat(area, 3); mid = np.repeat(A.mean(1), 3, 0); lim = -2 if smooth else math.cos(math.radians(38))
    for q in np.split(order, cut):                                  # các góc mặt gặp nhau ở một điểm
        n = N[q]; d = n @ n.T; near = d > lim; wn = near * w[q]; SN[q] = wn @ n; curved = (near & (d < .9985)).any(1)
        if curved.any(): c = (wn @ K[q]) / wn.sum(1, keepdims=True); SK[q] = np.where(curved[:, None], c, K[q])
        # cạnh lồi sắc: hàng xóm nằm phía sau mặt mình
        sharp = (d < .8) & (((mid[q][None] - X[q][:, None]) * n[:, None]).sum(2) < -1e-4); edge[q] = sharp.any(1)
    SN /= np.maximum(np.linalg.norm(SN, axis=1, keepdims=True), 1e-9)
    if name.startswith(SKIP) and not far:
        K = np.repeat(C, 3, 0)
        if name.startswith(('WorldFar', 'WorldTerrace', 'WorldPaddy')): K = np.stack([np.bincount(g, K[:, k]) for k in range(3)], 1)[g] / np.bincount(g)[g][:, None]          # núi xa, bờ ruộng: màu loang theo đỉnh, không thành ô tam giác
        return _out(X, SN, K, W, T, bones)
    # AO: tia nửa cầu, tầm theo cỡ vật; đất là mặt phẳng ở chân
    from mathutils.bvhtree import BVHTree
    from mathutils import Vector
    tree = BVHTree.FromPolygons([tuple(p) for p in P], [tuple(int(i) for i in t) for t in T]); reach = float(np.clip(size.max() * .16, 2.5, 14)); low = X[:, 1].min(); rng = np.random.default_rng(3)
    dirs = rng.normal(size=(rays, 3)); dirs /= np.linalg.norm(dirs, axis=1, keepdims=True); O = X + (mid - X) * .1 + SN * .05
    key = np.round(np.hstack([X, SN * 2]), 2); _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); inv = inv.reshape(-1); occ = np.zeros(len(first))
    for j, i in enumerate(first):
        o = Vector(O[i]); s = 0
        for d in dirs + SN[i] * 1.02:
            hit = tree.ray_cast(o, Vector(d), reach)[3]
            if hit is not None: s += 1 - .6 * hit / reach
        occ[j] = s / rays
    ao = 1 - occ[inv]; up = SN[:, 1]; h = X[:, 1] - low; k = 8 / max(8, min(size.max(), 40))
    if far: ao = .5 + .5 * ao
    tone = 1.2 * (.4 + .6 * ao ** 1.2); c = SK * tone[:, None] * (1 + (np.array([.86, .93, 1.06]) - 1) * (1 - ao)[:, None])
    a = fbm(X * .32, 1); b = noise(X * 1.7, 4); c *= (1 + dirt * ((a - .5) * .5 + (b - .5) * .2))[:, None]
    wall = np.clip(1 - np.abs(up) * 1.6, 0, 1); streak = noise(X * [1.3, .07, 1.3], 7) * noise(X * [.35, .12, .35], 9); c *= (1 - dirt * wall * np.clip(streak * 2.2 - .55, 0, .5))[:, None]
    wear = edge * np.clip(noise(X * .9, 12) * 1.7 - .35, 0, 1) * .3 * (not far); l = (c @ [.3, .59, .11])[:, None]; c = c * (1 - wear[:, None]) + (l * .5 + c * .5 + .13) * wear[:, None]
    wet = np.clip(1 - h / min(3.5, size[1] * .25), 0, 1) * (.5 + .5 * a) * dirt * .5; c = c * (1 - wet[:, None]) + c * [.5, .56, .46] * wet[:, None]
    rust = np.repeat(band == METAL, 3) * np.clip((fbm(X * .5, 31) * 1.5 + 1.1 * (1 - ao) - 1.02) * 2.6, 0, .75) * dirt; c = c * (1 - rust[:, None]) + np.array([.34, .47, .40]) * (.55 + .6 * ao)[:, None] * rust[:, None]
    M = np.clip((fbm(X * .22, 21) + .32 * (1 - ao) + .22 * up - .62 + .16 * moss) * 6, 0, 1) * np.clip(up * 1.8 + .25, 0, 1) * moss
    moss_c = np.array([.31, .36, .16]) * (.6 + .8 * b)[:, None] * (.55 + .5 * ao)[:, None]; c = c * (1 - M[:, None] * .85) + moss_c * M[:, None] * .85
    return _out(X, SN, np.clip(c * (1 if far else 1.08), 0, 1), W, T, bones, None if far else UV)      # SceneTrim chỉ còn pháp tuyến và nhám, không làm tối màu đỉnh nữa

def _out(X, N, K, W, T, bones, UV=None):
    n = len(X); K4 = np.ones((n, 4), np.float32); K4[:, :3] = K; w = W[T.reshape(-1)]; o = np.argsort(-w, axis=1)[:, :4]; B = np.zeros((n, 4), np.uint8); Q = np.zeros((n, 4), np.float32)
    if bones: B[:, :o.shape[1]] = o; x = np.take_along_axis(w, o, 1); Q[:, :o.shape[1]] = x / np.maximum(x.sum(1, keepdims=True), 1e-9)
    if UV is not None: UV = np.round(UV * 1024) / 1024          # bước 1/32 stud, màu 64 bậc: mắt không phân biệt, file nhẹ hẳn
    K4[:, :3] = np.round(np.clip(K4[:, :3], 0, 1) * 63) / 63; N = np.round(N * 32) / 32
    return X.astype(np.float32), N.astype(np.float32), K4, np.zeros((n, 2), np.float32) if UV is None else UV.astype(np.float32), B, Q, np.arange(n, dtype=np.int32), UV is not None
