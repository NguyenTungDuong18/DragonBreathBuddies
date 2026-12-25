"""Ảnh duyệt thế giới ở tầm mắt người chơi, từ cảnh mà file Luau thật dựng ra, dưới số của LightRig khu Sanh.
1) tools/lune run art/world/tools/dump.luau <thư mục>   2) blender -b -P art/world/render_world.py -- <thư mục> <ảnh ra> <rộng> <mẫu> mx,my,mz đx,đy,đz [nx,nz]
m: mắt, đ: điểm nhìn, n: chỗ đứng của người mẫu cao 5 stud."""
import sys, os, json; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rlib import *; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'lib'))
A = sys.argv[sys.argv.index('--') + 1:]; DIR = A[0]; WIDE, SPP = int(A[2]), int(A[3]); eye, at = (np.array([float(x) for x in a.split(',')]) for a in A[4:6])
S = json.load(open(f'{DIR}/scene.json', encoding='utf8')); reset(); FOG = ((206, 216, 222), 130, 2300, .84); REACH = 900
KEYS = 'LGSDMEURCYW'; COLOR = np.array([(0, 0, 0), (150, 154, 150), (92, 116, 62), (196, 178, 140), (92, 104, 138), (78, 118, 98), (136, 98, 70), (78, 84, 54), (108, 112, 110), (144, 134, 116), (168, 144, 70), (86, 116, 122)]) / 255      # khớp WorldBuilder.setupTerrain
def fix(V, T):
    V = np.array(V, float); T = np.array(T); c = V.mean(0); a, b, d = V[T[:, 0]] - c, V[T[:, 1]] - c, V[T[:, 2]] - c; f = np.einsum('ij,ij->i', a, np.cross(b, d)) < 0; T[f] = T[f][:, ::-1]; return V, T
def cyl(n=32):
    a = np.arange(n) / n * 2 * np.pi; q = np.stack([np.zeros(n), np.cos(a) / 2, np.sin(a) / 2], 1); V = np.concatenate([q + [.5, 0, 0], q - [.5, 0, 0]]); T = []
    for i in range(n): j = (i + 1) % n; T += [(i, n + i, n + j), (i, n + j, j)]
    for i in range(1, n - 1): T += [(0, i, i + 1), (n, n + i + 1, n + i)]
    return fix(V, T)
def sphere(n=12, m=8):
    V = [(0, .5, 0), (0, -.5, 0)] + [(.5 * math.sin(i / m * math.pi) * math.cos(j / n * 2 * math.pi), .5 * math.cos(i / m * math.pi), .5 * math.sin(i / m * math.pi) * math.sin(j / n * 2 * math.pi)) for i in range(1, m) for j in range(n)]; I = lambda i, j: 2 + (i - 1) * n + j % n; T = []
    for j in range(n):
        T += [(0, I(1, j), I(1, j + 1)), (1, I(m - 1, j), I(m - 1, j + 1))]
        for i in range(1, m - 1): T += [(I(i, j), I(i, j + 1), I(i + 1, j)), (I(i, j + 1), I(i + 1, j + 1), I(i + 1, j))]
    return fix(V, T)
h = .5; box = fix([(x, y, z) for x in (-h, h) for y in (-h, h) for z in (-h, h)], [(0, 1, 3), (0, 3, 2), (4, 6, 7), (4, 7, 5), (0, 4, 5), (0, 5, 1), (2, 3, 7), (2, 7, 6), (0, 2, 6), (0, 6, 4), (1, 5, 7), (1, 7, 3)]); SH = {'Block': box, 'Cylinder': cyl(), 'Ball': sphere()}
B = {}
def push(key, V, T, C, N=None, U=None):
    if N is None: V = V[T.reshape(-1)]; C = C[T.reshape(-1)]; T = np.arange(len(V)).reshape(-1, 3); N = np.repeat(np.cross(V[1::3] - V[::3], V[2::3] - V[::3]), 3, 0); N = N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
    b = B.setdefault(key, [[], [], [], [], [], 0]); b[0].append(V); b[1].append(T + b[5]); b[2].append(C); b[3].append(N); b[4].append(np.zeros((len(V), 2)) if U is None else U); b[5] += len(V)
def cfm(c): return np.array(c[:3]), np.array(c[3:]).reshape(3, 3)
for p in S['parts']:
    if p['t'] > .95 or p['n'] in ('DayBien', 'Spawn', 'LuaHe') or p['f'] not in SH: continue
    V, T = SH[p['f']]; o, R = cfm(p['c']); push(('glow' if p['m'] == 'Neon' else 'flat', None, round(1 - p['t'], 1)), (V * p['s']) @ R.T + o, T, np.tile(p['k'], (len(V), 1)))
for p in S['meshes']:
    o, R = cfm(p['c']); d = np.linalg.norm(o - eye)
    if d > p.get('far', 1e5) or d < p.get('near', 0) or not os.path.exists(f"{ROOT}/src/shared/MeshData/{p['mesh']}.luau"): continue
    m = load(p['mesh']); V, C, T, N = m['mesh']; s = np.array(p['s']); sk = m['skin']; glow = p['m'] == 'Neon'; n = (N / s) @ R.T; n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
    push(('glow' if glow else 'flat', sk and sk[0], round(max(.05, 1 - p['t']), 2)), (V * s) @ R.T + o, T, np.minimum(C * p['k'] * (1.3 if glow else 1), 1), n, sk and sk[1])
for (kind, sk, a), b in B.items(): obj(f'{kind}{sk}{a}', np.concatenate(b[0]), np.concatenate(b[1]), np.concatenate(b[2]), skinned(sk, FOG) if sk else material(f'{kind}{a}', kind, a, FOG), N=np.concatenate(b[3]), uv=np.concatenate(b[4]) if sk else None)
import openvdb
G = int(REACH * 2 / 4); base = np.floor((eye - [REACH, 0, REACH]) / 4).astype(int); base[1] = -3; Y = 110; O = np.zeros((G, Y, G), np.float32); K = np.zeros((G, Y, G), 'u1')
for t in S['tiles']:
    n = t['n']; i = np.round(np.array(t['low']) / 4).astype(int) - base
    if (i + n <= 0).any() or (i >= [G, Y, G]).any(): continue
    m = np.frombuffer(t['mat'].encode(), 'u1').reshape(n); o = (np.frombuffer(t['occ'].encode(), 'u1').reshape(n).astype(np.float32) - 48) / 40; k = np.zeros(n, 'u1')
    for q, c in enumerate(KEYS): k[m == ord(c)] = q + 1
    o = np.where(k > 0, o, 0); lo = np.maximum(i, 0); hi = np.minimum(i + n, [G, Y, G]); s = tuple(slice(a, b) for a, b in zip(lo, hi)); z = tuple(slice(a, b) for a, b in zip(lo - i, hi - i)); w = o[z] > O[s]; O[s] = np.where(w, o[z], O[s]); K[s] = np.where(w, k[z], K[s])
g = openvdb.FloatGrid(); g.copyFromArray(O); P, T3, Q = g.convertToPolygons(isovalue=.5); T = np.vstack([T3.reshape(-1, 3), Q[:, [0, 1, 2]], Q[:, [0, 2, 3]]]).astype(int); q = np.clip(np.round(P).astype(int), 0, [G - 1, Y - 1, G - 1]); mm = K[q[:, 0], q[:, 1], q[:, 2]]
for dv in ((0, -1, 0), (1, 0, 0), (-1, 0, 0), (0, 0, 1), (0, 0, -1), (0, 1, 0)): z = mm == 0; e = np.clip(q[z] + dv, 0, [G - 1, Y - 1, G - 1]); mm[z] = K[e[:, 0], e[:, 1], e[:, 2]]
W = (P + .5 + base) * 4; f = np.cross(W[T[:, 1]] - W[T[:, 0]], W[T[:, 2]] - W[T[:, 0]]); e = np.clip(np.round((W[T].mean(1) + f / np.maximum(np.linalg.norm(f, axis=1, keepdims=True), 1e-9) * 3) / 4 - .5 - base).astype(int), 0, [G - 1, Y - 1, G - 1])
if O[e[:, 0], e[:, 1], e[:, 2]].mean() > .5: T = T[:, ::-1]
import weather
nz = weather.fbm(W * .22, 5)[:, None]; obj('dat', W, T, np.clip(COLOR[mm] * (.72 + .56 * nz), 0, 1), material('dat', fog=FOG), True)      # nhiễu thay cho vân Terrain của Roblox
R = 4000; obj('bien', [(-R, -4, -R), (R, -4, -R), (R, -4, R), (-R, -4, R)], [(0, 2, 1), (0, 3, 2)], [np.array((26, 78, 84)) / 255.] * 4, material('bien', 'water', 1, FOG))
if len(A) > 6:
    x, z = (float(v) for v in A[6].split(',')); i = np.round(np.array([x, 0, z]) / 4 - .5 - base).astype(int); col = np.flatnonzero(O[i[0], :, i[2]] > .5); y = float(A[7]) if len(A) > 7 else (col.max() + .5 + O[i[0], col.max(), i[2]] - .5 + base[1]) * 4 if len(col) else 0
    for k, (lo, hi, c) in enumerate((((-1.0, 0, -.5), (1.0, 2, .5), (28, 32, 44)), ((-1.0, 2, -.5), (1.0, 4, .5), (96, 40, 34)), ((-.6, 4, -.6), (.6, 5.1, .6), (220, 178, 140)))): V, T = box; obj(f'ng{k}', (V + .5) * (np.array(hi) - lo) + lo + [x, y, z], T, np.array(c) / 255., material(f'ng{k}'))
render(A[1], eye, at, 70, (WIDE, WIDE * 9 // 16), SPP, 14, sun=(.63, .57, .52), sun_e=2.9, amb=.75, sky=((.80, .85, .87), (.36, .52, .70)))
