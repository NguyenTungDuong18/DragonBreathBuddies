"""Ảnh duyệt thế giới từ cảnh mà file Luau thật dựng ra (dump.luau). python3 art/world/render_world.py <thư mục> <ảnh> [rộng] [mẫu] [tên góc]"""
import sys, os, json; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rlib import *
DIR, OUT = sys.argv[1], sys.argv[2]; WIDE = int(sys.argv[3]); SPP = int(sys.argv[4]); VIEW = sys.argv[5]
S = json.load(open(f'{DIR}/scene.json'))
SKY = dict(fog=((206, 232, 245), 160, 1500, .9)); CAVE = dict(fog=((104, 168, 190), 60, 420, .62))
# tên: mắt, đích, fov, ánh sáng
VIEWS = {
    'spawn': ((0, 10.5, 38), (0, 13, 0), 70, SKY), 'plaza': ((44, 30, 62), (-8, 8, -30), 62, SKY), 'plaza2': ((-96, 52, 96), (0, 6, -20), 55, SKY), 'nest': ((117, 15, -48), (156, 6, -82), 60, SKY), 'nests': ((60, 58, 78), (150, 0, -10), 60, SKY),
    'mother': ((104, 30, -128), (182, 24, -214), 58, SKY), 'bay': ((70, 96, 150), (150, 10, -190), 62, SKY), 'baysouth': ((40, 60, 70), (60, 10, 290), 62, SKY), 'terrace': ((168, 40, 96), (228, 10, 160), 60, SKY), 'village': ((40, 26, 190), (110, 4, 246), 60, SKY), 'fall': ((-96, 34, -100), (-168, 40, -196), 62, SKY),
    'mouth': ((-34, 26, -150), (2, 48, -240), 64, SKY), 'hall': ((0, 38, -304), (2, 34, -420), 74, CAVE), 'hallback': ((20, 40, -440), (-16, 28, -350), 74, CAVE), 'gallery': ((-62, 30, -398), (-112, 20, -402), 74, CAVE), 'exit': ((36, 44, -446), (110, 48, -420), 70, CAVE), 'west': ((-60, 80, 120), (-230, 20, 40), 62, SKY),
}
eye, at, fov, look = VIEWS.get(VIEW, VIEWS['spawn']); top = VIEW == 'map'; cave = look is CAVE; fog = None if top else look['fog']; reset()
MT = {}
def mat(kind, a=1.0):
    k = (kind, round(a, 2));
    if k not in MT: MT[k] = material(str(k), kind, a, fog)
    return MT[k]
def cyl(n=22):
    a = np.arange(n) / n * 2 * np.pi; r = np.stack([np.zeros(n), np.cos(a) / 2, np.sin(a) / 2], 1); V = np.concatenate([r + [.5, 0, 0], r - [.5, 0, 0]]); T = []
    for i in range(n): j = (i + 1) % n; T += [(i, n + i, n + j), (i, n + j, j)]
    for i in range(1, n - 1): T += [(0, i, i + 1), (n, n + i + 1, n + i)]
    return fix(V, T)
def fix(V, T):
    V = np.array(V, float); T = np.array(T); c = V.mean(0); a, b, d = V[T[:, 0]] - c, V[T[:, 1]] - c, V[T[:, 2]] - c; f = np.einsum('ij,ij->i', a, np.cross(b, d)) < 0; T[f] = T[f][:, ::-1]; return V, T
def sphere(n=12, m=8):
    V = [(0, .5, 0), (0, -.5, 0)] + [(.5 * math.sin(i / m * math.pi) * math.cos(j / n * 2 * math.pi), .5 * math.cos(i / m * math.pi), .5 * math.sin(i / m * math.pi) * math.sin(j / n * 2 * math.pi)) for i in range(1, m) for j in range(n)]; I = lambda i, j: 2 + (i - 1) * n + j % n; T = []
    for j in range(n):
        T += [(0, I(1, j), I(1, j + 1)), (1, I(m - 1, j), I(m - 1, j + 1))]
        for i in range(1, m - 1): T += [(I(i, j), I(i, j + 1), I(i + 1, j)), (I(i, j + 1), I(i + 1, j + 1), I(i + 1, j))]
    return fix(V, T)
h = .5; box = fix([(x, y, z) for x in (-h, h) for y in (-h, h) for z in (-h, h)], [(0, 1, 3), (0, 3, 2), (4, 6, 7), (4, 7, 5), (0, 4, 5), (0, 5, 1), (2, 3, 7), (2, 7, 6), (0, 2, 6), (0, 6, 4), (1, 5, 7), (1, 7, 3)])
wedge = fix([(-h, -h, -h), (h, -h, -h), (-h, -h, h), (h, -h, h), (-h, h, h), (h, h, h)], [(0, 1, 3), (0, 3, 2), (2, 3, 5), (2, 5, 4), (0, 4, 5), (0, 5, 1), (0, 2, 4), (1, 5, 3)])
SH = {'Block': box, 'Cylinder': cyl(), 'Ball': sphere(), 'Sphere': sphere(), 'WedgePart': wedge, 'Wedge': wedge, 'SpawnLocation': box}
B = {}
def push(key, V, T, C, smooth=False):
    b = B.setdefault((key, smooth), [[], [], [], 0]); b[0].append(V); b[1].append(T + b[3]); b[2].append(C); b[3] += len(V)
def cfm(c): return np.array(c[:3]), np.array(c[3:]).reshape(3, 3)
open_gate = VIEW != 'mouthlocked'
for p in S['parts']:
    if p['t'] > .95 or p['n'] in ('DayBien', 'Spawn') or p['f'] not in SH or (open_gate and p['n'] == 'May') or (top and p['n'] == 'Doan') or p['n'] == 'LuaHe': continue
    if p['n'] == 'Doan': p['t'] = .7
    V, T = SH[p['f']]; s = np.array(p['s'], float)
    if p['f'] == 'Ball': s[:] = s.min()
    o, R = cfm(p['c']); glow = p['m'] == 'Neon'; k = np.minimum(np.array(p['k']) * (1.0 if glow else 1), 1); push(('glow' if glow else 'flat', max(.1, 1 - p['t'])), (V * s) @ R.T + o, T, np.tile(k, (len(V), 1)))
cut = VIEW
for p in S['meshes']:
    if p['n'].startswith('WorldFar') and top or (top and p['mesh'] in ('WorldCloud', 'WorldStalactite', 'WorldShaft', 'WorldBird')): continue
    if p['mesh'].startswith('Egg'): continue
    d = load(p['mesh']);
    if p['part'] not in d: continue
    V, C, T, _ = d[p['part']]; o, R = cfm(p['c']); glow = p['m'] == 'Neon'; rim = p['part'] == 'outline'; V = (V * np.array(p['s'])) @ R.T + o
    if cave and np.linalg.norm(o - np.array(eye)) > 420: continue
    a_ = max(.05, 1 - p['t']); k = np.minimum(C * np.array(p['k']) * (1.55 if glow else 1), 1); key = 'vien' if rim else 'glow' if glow else 'flat'; push((key, a_), V, T, k)
for ((kind, a), sm), b in B.items(): obj(f'{kind}{a}' + ('_vien' if kind == 'vien' else ''), np.concatenate(b[0]), np.concatenate(b[1]), np.concatenate(b[2]), mat('flat' if kind == 'vien' else kind, a), sm)
FONT = bpy.data.fonts.load('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf')
for t in S['texts']:
    o, R = cfm(t['c'])
    if np.linalg.norm(o - np.array(eye)) > 260 or np.dot(R @ np.array([0, 0, -1.]), np.array(eye) - o) < 0 or not t['text']: continue
    L = t['text'].split('\n'); cu = bpy.data.curves.new('t', 'FONT'); cu.body = t['text']; cu.font = FONT; cu.align_x = 'CENTER'; cu.align_y = 'CENTER'; cu.size = 1; ob = bpy.data.objects.new('chu', cu); bpy.context.scene.collection.objects.link(ob); bpy.context.view_layer.update(); d = ob.dimensions; cu.size = min(t['w'] * .9 / max(d.x, .1), t['h'] * .84 / max(d.y, .1))
    from mathutils import Matrix
    X, Yy, Z = C2B @ (R @ np.array([-1., 0, 0])), C2B @ (R @ np.array([0, 1., 0])), C2B @ (R @ np.array([0, 0, -1.])); ob.matrix_world = Matrix([(X[i], Yy[i], Z[i], (C2B @ o)[i]) for i in range(3)] + [(0, 0, 0, 1)])
    m = bpy.data.materials.new('c'); m.use_nodes = True; n = m.node_tree.nodes; n.clear(); e = n.new('ShaderNodeEmission'); e.inputs[0].default_value = (*lin(np.array(t['k'])), 1); q = n.new('ShaderNodeOutputMaterial'); m.node_tree.links.new(e.outputs[0], q.inputs[0]); cu.materials.append(m)
# Terrain
from skimage.measure import marching_cubes
G = 264; Y = 46; O = np.zeros((G, Y, G), np.float32); MM = np.zeros((G, Y, G), 'u1'); CODE = {c: i + 1 for i, c in enumerate('LGSDM')}; COL = np.array([(0, 0, 0), (186, 196, 200), (116, 188, 92), (250, 228, 178), (130, 142, 198), (112, 194, 162)]) / 255.
for t in S['tiles']:
    n = t['n']; m = np.frombuffer(t['mat'].encode(), 'u1').reshape(n); o = (np.frombuffer(t['occ'].encode(), 'u1').reshape(n).astype(np.float32) - 48) / 40; i = [int(round((t['low'][0] + 528) / 4)), int(round((t['low'][1] + 12) / 4)) + 1, int(round((t['low'][2] + 528) / 4))]; mm = np.zeros(n, 'u1')
    for c, k in CODE.items(): mm[m == ord(c)] = k
    o = np.where(mm > 0, o, 0); s = tuple(slice(a, a + b) for a, b in zip(i, n)); w = o > O[s]; O[s] = np.where(w, o, O[s]); MM[s] = np.where(w, mm, MM[s])
V, T, N, _ = marching_cubes(O, .5); q = np.clip(np.round(V - 0 * N).astype(int), 0, [G - 1, Y - 1, G - 1]); mm = MM[q[:, 0], q[:, 1], q[:, 2]]
for dx, dy, dz in ((0, -1, 0), (1, 0, 0), (-1, 0, 0), (0, 0, 1), (0, 0, -1), (0, 1, 0)):
    z = mm == 0; e = np.clip(q[z] + [dx, dy, dz], 0, [G - 1, Y - 1, G - 1]); mm[z] = MM[e[:, 0], e[:, 1], e[:, 2]]
W = (V + .5) * 4 + [-528, -16, -528]; a, b, c = W[T[0]]; g = O; e = np.cross(W[T[:, 1]] - W[T[:, 0]], W[T[:, 2]] - W[T[:, 0]]); mid = W[T].mean(1) + e / np.maximum(np.linalg.norm(e, axis=1, keepdims=True), 1e-9) * 2.4; iv = np.clip(((mid - [-528, -16, -528]) / 4 - .5).round().astype(int), 0, [G - 1, Y - 1, G - 1])
if O[iv[:, 0], iv[:, 1], iv[:, 2]].mean() > .5: T = T[:, ::-1]
obj('dat', W, T, COL[mm], mat('flat'), True)
R = 3000; obj('bien', [(-R, -4, -R), (R, -4, -R), (R, -4, R), (-R, -4, R)], [(0, 2, 1), (0, 3, 2)], [np.array((44, 176, 180)) / 255.] * 4, mat('flat' if top else 'water')); print('khung', len(W), len(T))
if top: render(OUT, (0, 900, 0.01), (0, 0, 0), ortho=1080, size=(WIDE, WIDE), spp=SPP, sun=(-.5, 1, .35), sun_e=2.2, amb=.9)
elif cave:
    for i, (x, y, z, w) in enumerate([(0, 20, -320, .5), (-20, 14, -374, 1), (26, 16, -392, 0), (-18, 18, -446, .5), (22, 20, -452, 1), (-112, 16, -412, 0), (-96, 20, -388, 1), (66, 34, -446, 0)]):
        l = bpy.data.lights.new('d', 'POINT'); l.energy = 9000; l.color = tuple(lin(np.array((96, 240, 214)) / 255. * (1 - w) + np.array((178, 130, 255)) / 255. * w)); l.shadow_soft_size = 2; o = bpy.data.objects.new('d', l); o.location = C2B @ np.array((x, y, z)); bpy.context.scene.collection.objects.link(o)
    # Ambient của Roblox không bị đá che: giả bằng đèn mềm đi theo camera
    l = bpy.data.lights.new('a', 'POINT'); l.energy = 95000; l.color = tuple(lin(np.array((170, 186, 232)) / 255.)); l.shadow_soft_size = 20; l.use_shadow = False; o = bpy.data.objects.new('a', l); o.location = C2B @ (np.array(eye) + (0, 14, 0)); bpy.context.scene.collection.objects.link(o)
    render(OUT, eye, at, fov, (WIDE, WIDE * 9 // 16), SPP, sun=(-.25, 1, .2), sun_e=3)
else: render(OUT, eye, at, fov, (WIDE, WIDE * 9 // 16), SPP, sun=(-.55, 1, .62), sun_e=2.3, amb=.95)
