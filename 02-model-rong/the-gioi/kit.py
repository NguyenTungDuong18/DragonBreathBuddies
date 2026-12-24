"""Bộ dựng hình phẳng ba tông cho cảnh vật. Tọa độ viết thẳng theo Roblox: x phải, y lên, trước là -Z, 1 đơn vị = 1 stud.
Khối kín tự kiểm hướng mặt bằng thể tích có dấu; tấm mỏng thì thêm hai mặt."""
import math, os, sys
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..', 'lib'))
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
OUT = os.path.join(ROOT, 'src', 'shared', 'MeshData')
V3 = lambda *a: np.array(a, float)
def unit(v): v = np.asarray(v, float); return v / max(np.linalg.norm(v), 1e-9)
def lerp(a, b, t): return np.asarray(a, float) * (1 - t) + np.asarray(b, float) * t
def rnd(*k):
    h = 1469598103
    for x in k: h = ((h ^ (int(x * 1000) & 0xffffffff)) * 16777619) & 0xffffffff
    return ((h ^ (h >> 13)) % 100003) / 100003
def rotY(a): c, s = math.cos(a), math.sin(a); return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
def rotX(a): c, s = math.cos(a), math.sin(a); return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
def rotZ(a): c, s = math.cos(a), math.sin(a); return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])
def curve(pts, n):
    """Catmull-Rom qua các điểm điều khiển"""
    p = np.asarray(pts, float); p = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]]); m = len(p) - 3; out = []
    for t in np.linspace(0, m, n):
        i = min(int(t), m - 1); f = t - i; a, b, c, d = p[i:i + 4]
        out.append(.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f * f + (3 * b - a - 3 * c + d) * f ** 3))
    return np.array(out)

class M:
    def __init__(s): s.V = []; s.F = []; s.C = []; s.W = []; s.w = None
    def add(s, V, F, C, closed=True):
        V = np.asarray(V, float)
        if closed:
            vol = 0
            c = V.mean(0)
            for f in F:
                a = V[f[0]] - c
                for i in range(1, len(f) - 1): vol += np.dot(a, np.cross(V[f[i]] - c, V[f[i + 1]] - c))
            if vol < 0: F = [f[::-1] for f in F]
        o = len(s.V); s.V += list(V); s.W += [s.w] * len(V)
        s.F += [tuple(i + o for i in f) for f in F]; s.C += (C if isinstance(C, list) else [C] * len(F))
        return s
    def join(s, m, R=None, t=(0, 0, 0), k=1.0):
        o = len(s.V); R = np.eye(3) if R is None else R; k = np.asarray(k, float)
        s.V += [R @ (v * k) + np.asarray(t, float) for v in m.V]; s.W += [w if w is not None else s.w for w in m.W]
        s.F += [tuple(i + o for i in f) for f in m.F]; s.C += m.C; return s
    def sheet(s, pts, col, back=None):
        """Đa giác phẳng hai mặt"""
        n = len(pts); pts = [np.asarray(p, float) for p in pts]; q = unit(np.cross(pts[1] - pts[0], pts[2] - pts[0])) * .03
        s.add([p + q for p in pts], [tuple(range(n))], [col], False); s.add([p - q for p in pts], [tuple(range(n))[::-1]], [back or col], False)
    def upface(s, V, F, C):
        """mặt hở luôn ngửa lên trời"""
        V = [np.asarray(v, float) for v in V]; F = [f if np.cross(V[f[1]] - V[f[0]], V[f[2]] - V[f[0]])[1] > 0 else f[::-1] for f in F]; s.add(V, F, C, False)
    def box(s, c, size, col, R=None, top=None):
        x, y, z = np.asarray(size, float) / 2; R = np.eye(3) if R is None else R
        V = [R @ V3(a * x, b * y, d * z) + np.asarray(c, float) for a in (-1, 1) for b in (-1, 1) for d in (-1, 1)]
        F = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
        return s.add(V, F, [col, col, col, top or col, col, col])
    def lathe(s, prof, n, col, c=(0, 0, 0), k=(1, 1, 1), phase=0.0):
        """prof: [(r, y)] dưới lên; col: màu hoặc hàm (i, j) -> màu"""
        V = []; F = []; C = []; c = np.asarray(c, float); k = np.asarray(k, float)
        for r, y in prof:
            for j in range(n): a = (j + phase) / n * 2 * math.pi; V.append(V3(math.sin(a) * r, y, math.cos(a) * r) * k + c)
        f = col if callable(col) else (lambda i, j: col)
        for i in range(len(prof) - 1):
            for j in range(n): F.append((i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j)); C.append(f(i, j))
        F.append(tuple(range(n))[::-1]); C.append(f(0, 0)); m = (len(prof) - 1) * n; F.append(tuple(m + j for j in range(n))); C.append(f(len(prof) - 2, 0))
        return s.add(V, F, C)
    def tube(s, P, R, col, n=6, up=None, flat=1.0):
        """Ống dọc đường P, bán kính R (số/dãy/hàm t). col(i, j) với j = 0 ở phía up. flat: dẹt theo trục ngang."""
        P = np.asarray(P, float); m = len(P); R = [R(i / (m - 1)) for i in range(m)] if callable(R) else (np.full(m, R) if np.isscalar(R) else R)
        V = []; F = []; C = []; u = np.asarray(up if up is not None else (0, 1, 0), float); f = col if callable(col) else (lambda i, j: col); last = None
        for i in range(m):
            t = unit(P[min(i + 1, m - 1)] - P[max(i - 1, 0)]); sd = np.cross(t, u) if up is not None or last is None else last - t * np.dot(last, t)
            if np.linalg.norm(sd) < 1e-3: sd = np.cross(t, V3(1, 0, 0.01))
            sd = unit(sd); last = sd; uu = np.cross(sd, t)
            for j in range(n): a = j / n * 2 * math.pi; V.append(P[i] + R[i] * (uu * math.cos(a) + sd * math.sin(a) * flat))
        for i in range(m - 1):
            for j in range(n): F.append((i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j)); C.append(f(i, j))
        F.append(tuple(range(n))[::-1]); C.append(f(0, 0)); F.append(tuple((m - 1) * n + j for j in range(n))); C.append(f(m - 2, 0))
        return s.add(V, F, C)
    def blob(s, c, r, cols, seed=0, rough=.12, nu=7, nv=4, R=None, tone=(.52, -.12)):
        """Khối cầu gồ ghề ba tông theo hướng mặt: cols = (sáng, vừa, tối)"""
        c = np.asarray(c, float); r = np.asarray(r if np.iterable(r) else (r, r, r), float); R = np.eye(3) if R is None else R
        V = [c + R @ (V3(0, -1, 0) * r), c + R @ (V3(0, 1, 0) * r)]; F = []
        for i in range(1, nv + 1):
            th = i / (nv + 1) * math.pi
            for j in range(nu):
                a = (j + .5 * (i % 2)) / nu * 2 * math.pi; k = 1 + rough * (rnd(seed, i, j, 7) * 2 - 1)
                V.append(c + R @ (V3(math.sin(th) * math.sin(a), -math.cos(th), math.sin(th) * math.cos(a)) * r * k))
        I = lambda i, j: 2 + (i - 1) * nu + j % nu
        for j in range(nu):
            F += [(0, I(1, j + 1), I(1, j)), (1, I(nv, j), I(nv, j + 1))]
            for i in range(1, nv):
                if i % 2: F += [(I(i, j), I(i, j + 1), I(i + 1, j)), (I(i, j + 1), I(i + 1, j + 1), I(i + 1, j))]
                else: F += [(I(i, j), I(i, j + 1), I(i + 1, j + 1)), (I(i, j), I(i + 1, j + 1), I(i + 1, j))]
        C = []
        for f in F:
            a, b, d = V[f[0]], V[f[1]], V[f[2]]; n = unit(np.cross(b - a, d - a)); m = (a + b + d) / 3 - c
            if np.dot(n, m) < 0: n = -n
            t = n[1] + .25 * n[0]; C.append(cols[0] if t > tone[0] else cols[1] if t > tone[1] else cols[2])
        return s.add(V, F, C)
    def blade(s, base, tip, width, thick, cols, bend=(0, 0, 0), side=(1, 0, 0), n=4, belly=.35):
        """Lá/ngọn lửa cong bốn cạnh, nhọn đầu. cols: gốc -> ngọn"""
        b, t = np.asarray(base, float), np.asarray(tip, float); mid = lerp(b, t, .5) + np.asarray(bend, float)
        P = curve([b, mid, t], n + 1); sd = unit(side); V = []; F = []; C = []
        for i in range(n):
            u = i / n; w = width * (math.sin(math.pi * min(1, (u + belly * .6) / (1 + belly * .6))) ** .8 if i else .62); h = thick * (1 - u * .6)
            d = unit(P[i + 1] - P[max(i - 1, 0)]); a = unit(sd - d * np.dot(sd, d)); q = np.cross(d, a)
            V += [P[i] - a * w, P[i] + q * h, P[i] + a * w, P[i] - q * h]
        V.append(P[n])
        for i in range(n):
            c = cols[min(len(cols) - 1, int(i / n * len(cols)))]
            for j in range(4):
                a, bb = i * 4 + j, i * 4 + (j + 1) % 4
                if i < n - 1: F.append((a, bb, bb + 4, a + 4)); C.append(c)
                else: F.append((a, bb, len(V) - 1)); C.append(c)
        F.append((3, 2, 1, 0)); C.append(cols[0]); return s.add(V, F, C)
    def plate(s, pts, thick, face, side, o=(0, 0, 0), ex=(1, 0, 0), ey=(0, 1, 0)):
        """Phù điêu: đa giác 2D (lõm được) đùn dày theo ex x ey"""
        from mathutils.geometry import tessellate_polygon
        ex, ey, o = np.asarray(ex, float), np.asarray(ey, float), np.asarray(o, float); nz = np.cross(ex, ey); n = len(pts)
        top = [o + ex * x + ey * y + nz * thick for x, y in pts]; bot = [o + ex * x + ey * y for x, y in pts]
        F = [tuple(t) for t in tessellate_polygon([[(x, y, 0) for x, y in pts]])]; C = [face] * len(F)
        for k, f in enumerate(F):
            a, b, c = [pts[i] for i in f]
            if (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]) < 0: F[k] = f[::-1]
        ar = sum(pts[i][0] * pts[(i + 1) % n][1] - pts[(i + 1) % n][0] * pts[i][1] for i in range(n))
        for i in range(n):
            j = (i + 1) % n; f = (n + i, n + j, j, i); F.append(f if ar > 0 else f[::-1]); C.append(side)
        s.add(top + bot, F, C, False)
    def tris(s): return sum(len(f) - 2 for f in s.F)
    def warp(s, fn): s.V = [np.asarray(fn(v), float) for v in s.V]; return s

COUNT = {}
def export(m, name, outline=0.0, ink=(.16, .1, .14), bones=None, smooth=False):
    """bones: [(tên, cha, (x, y, z))]; m.W mỗi đỉnh là {tên: trọng số}"""
    import bpy, meshpack
    V = [(-v[0], v[2], v[1]) for v in m.V]; me = bpy.data.meshes.new(name); me.from_pydata(V, [], m.F); me.update()
    ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob)
    a = me.color_attributes.new('Col', 'FLOAT_COLOR', 'CORNER'); col = np.ones((len(me.loops), 4), np.float32); k = 0
    lin = {}
    for f, c in zip(m.F, m.C):
        if c not in lin: x = np.array(c[:3]) / 255; lin[c] = np.where(x <= .04045, x / 12.92, ((x + .055) / 1.055) ** 2.4)
        col[k:k + len(f), :3] = lin[c]; k += len(f)
    a.data.foreach_set('color', col.reshape(-1)); arm = None
    if smooth: me.polygons.foreach_set('use_smooth', [True] * len(me.polygons))
    if bones:
        ad = bpy.data.armatures.new(name); arm = bpy.data.objects.new(name + 'Arm', ad); bpy.context.scene.collection.objects.link(arm)
        bpy.context.view_layer.objects.active = arm; bpy.ops.object.mode_set(mode='EDIT')
        for n, p, h in bones:
            b = ad.edit_bones.new(n); b.head = (-h[0], h[2], h[1]); b.tail = (-h[0], h[2], h[1] + 1)
            if p: b.parent = ad.edit_bones[p]
        bpy.ops.object.mode_set(mode='OBJECT')
        for n, _, _ in bones: ob.vertex_groups.new(name=n)
        for i, w in enumerate(m.W):
            for n, x in (w or {bones[0][0]: 1.0}).items(): ob.vertex_groups[n].add([i], x, 'ADD')
    meshpack.export([ob], name, OUT, arm, outline, ink); COUNT[name] = m.tris()
