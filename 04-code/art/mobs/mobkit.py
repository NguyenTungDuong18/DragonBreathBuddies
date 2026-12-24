"""Bộ dựng hình cho quái: khối nguyên thủy (elip, ống, vòng) có trọng số xương, tô ba tông phẳng theo hướng mặt,
viền là bản thô hơn của chính các khối đó phình ra một lớp (vỏ lộn ngược). Chạy trong Blender, chỉ cần numpy.
Hệ trục Blender: trước -Y, trên +Z, 1 đơn vị = 1 stud. Không đụng bpy ở phần hình học; phần Blender nằm cuối file."""
import math, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..'))
LIGHT = np.array([-0.35, -0.55, 0.76]); LIGHT /= np.linalg.norm(LIGHT)

def rgb(h):
    h = h.lstrip('#'); return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])
def pal(light, mid, dark): return [rgb(light), rgb(mid), rgb(dark)]
def unit(v):
    v = np.asarray(v, float); return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)
def rot(rx=0, ry=0, rz=0):
    """độ -> ma trận xoay Z·Y·X"""
    a, b, c = map(math.radians, (rx, ry, rz)); ca, sa, cb, sb, cc, sc = math.cos(a), math.sin(a), math.cos(b), math.sin(b), math.cos(c), math.sin(c)
    X = np.array([[1, 0, 0], [0, ca, -sa], [0, sa, ca]]); Y = np.array([[cb, 0, sb], [0, 1, 0], [-sb, 0, cb]]); Z = np.array([[cc, -sc, 0], [sc, cc, 0], [0, 0, 1]])
    return Z @ Y @ X
def lookrot(axis, up=(0, 0, 1)):
    """ma trận có cột z = axis (trục dài của khối), cột x vuông góc với up"""
    z = unit(axis); x = np.cross(up, z)
    if np.linalg.norm(x) < 1e-6: x = np.cross((1, 0, 0), z)
    x = unit(x); return np.stack([x, np.cross(z, x), z], 1)

def tones(nrm, cen=None):
    d = nrm @ LIGHT
    return np.where(d > .42, 0, np.where(d > -.12, 1, 2))

class Mesh:
    """Gom các khối. ink > 0: dựng bản viền (thô hơn, phình ra ink stud, mặt lộn ngược)."""
    def __init__(s, bones, ink=0.0):
        s.names = list(bones); s.ink = ink; s.V = []; s.N = []; s.F = []; s.C = []; s.W = []; s.n = 0

    def weights(s, spec, P, t):
        nb = len(s.names); W = np.zeros((len(P), nb))
        if isinstance(spec, str): W[:, s.names.index(spec)] = 1; return W
        kind, *rest = spec
        if kind == 'hat': axis, marks = np.asarray(rest[0], float), rest[1]; x = P @ axis
        else: marks = rest[0]; x = np.asarray(t, float)
        marks = sorted(marks, key=lambda m: m[1]); pos = np.array([m[1] for m in marks]); ids = [s.names.index(m[0]) for m in marks]
        for k, i in enumerate(ids):
            w = np.zeros(len(x))
            if k > 0: lo = pos[k - 1]; w = np.where((x >= lo) & (x <= pos[k]), (x - lo) / max(pos[k] - lo, 1e-9), w)
            if k < len(ids) - 1: hi = pos[k + 1]; w = np.where((x > pos[k]) & (x <= hi), (hi - x) / max(hi - pos[k], 1e-9), w)
            if k == 0: w = np.where(x <= pos[0], 1, w)
            if k == len(ids) - 1: w = np.where(x >= pos[-1], 1, w)
            W[:, i] = w
        return W

    def add(s, V, F, spec, p, colorfn=None, t=None, N=None, quad=None):
        V = np.asarray(V, float); F = np.asarray(F, int)
        if N is None:
            fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); N = np.zeros_like(V)
            for k in range(3): np.add.at(N, F[:, k], fn)
            N = unit(N)
        fn = unit(np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])); cen = V[F].mean(1)
        if quad is not None:  # hai tam giác của một ô chung màu, không thì vân gãy thành răng cưa
            n = np.bincount(quad)[quad][:, None]; avg = lambda a: np.stack([np.bincount(quad, a[:, k])[quad] for k in range(3)], 1) / n; cen, fn = avg(cen), unit(avg(fn))
        tone = tones(fn)
        col = np.stack([p[i] for i in tone]) if p else np.ones((len(F), 3))
        if colorfn is not None and not s.ink: col = colorfn(cen, fn, tone, col)
        if s.ink: col = np.ones_like(col)
        W = s.weights(spec, V, np.zeros(len(V)) if t is None else t)
        s.V.append(V); s.N.append(N); s.F.append(F + s.n); s.C.append(col); s.W.append(W); s.n += len(V)

    # ---- khối nguyên thủy
    def ellipsoid(s, c, r, bone, p, u=10, v=6, rotation=(0, 0, 0), colorfn=None, ink_ok=True):
        if s.ink:
            if not ink_ok: return
            u, v = max(6, round(u * .62)), max(4, round(v * .66)); f = 1 / math.cos(math.pi / u); r = [x * f + s.ink for x in r]
        R = rot(*rotation) if not isinstance(rotation, np.ndarray) else rotation
        th = np.pi * np.arange(1, v) / v; ph = 2 * np.pi * np.arange(u) / u
        ring = np.stack([np.outer(np.sin(th), np.cos(ph)), np.outer(np.sin(th), np.sin(ph)), np.outer(np.cos(th), np.ones(u))], -1).reshape(-1, 3)
        pts = np.vstack([[0, 0, 1], ring, [0, 0, -1]]) * np.asarray(r, float)
        F = []
        for k in range(u): F.append([0, 1 + k, 1 + (k + 1) % u])
        for j in range(v - 2):
            for k in range(u):
                a, b, cc, d = 1 + j * u + k, 1 + j * u + (k + 1) % u, 1 + (j + 1) * u + k, 1 + (j + 1) * u + (k + 1) % u
                F += [[a, cc, b], [b, cc, d]]
        e = len(pts) - 1
        for k in range(u): F.append([e, 1 + (v - 2) * u + (k + 1) % u, 1 + (v - 2) * u + k])
        # đỉnh cực nằm trên trục z cục bộ; mặt ngoài quay ra ngoài vì th chạy từ cực +z xuống
        F = np.array(F); P = pts @ R.T + np.asarray(c, float)
        cen = P[F].mean(1); fn = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]); bad = ((fn * (cen - np.asarray(c, float))).sum(1) < 0); F[bad] = F[bad][:, ::-1]
        m = (v - 2) * u; s.add(P, F, bone, p, colorfn, quad=np.r_[np.arange(u), u + np.arange(2 * m) // 2, u + m + np.arange(u)])

    def tube(s, pts, radii, bone, p, u=10, caps=(True, True), flat=(1, 1), closed=False, colorfn=None, ink_ok=True, up=(0, 0, 1), twist=0.0):
        """ống chạy dọc đường pts, bán kính từng điểm (số hoặc (rx, ry)). bone có thể là ('t', [(xương, t)...])"""
        pts = np.asarray(pts, float); n = len(pts); rad = np.asarray(radii, float)
        if rad.ndim == 0: rad = np.full(n, float(rad))
        if rad.ndim == 1: rad = np.stack([rad, rad], 1)
        rad = rad * np.asarray(flat, float)
        if s.ink:
            if not ink_ok: return
            u = max(5, round(u * .6)); rad = np.where(rad > 0, rad / math.cos(math.pi / u) + s.ink, 0)
            if not closed:  # đẩy hai đầu ra theo bề dày viền để thành ống khớp với nắp
                pts = pts.copy(); d0, d1 = unit(pts[0] - pts[1]), unit(pts[-1] - pts[-2]); pts[0] += d0 * s.ink; pts[-1] += d1 * s.ink
        T = np.zeros_like(pts)
        for i in range(n):
            lo, hi = ((i - 1) % n, (i + 1) % n) if closed else (max(i - 1, 0), min(i + 1, n - 1)); T[i] = unit(pts[hi] - pts[lo])
        N0 = np.asarray(up, float); N0 = N0 - T[0] * (N0 @ T[0])
        if np.linalg.norm(N0) < 1e-6: N0 = np.cross(T[0], (1, 0, 0))
        Ns = [unit(N0)]
        for i in range(1, n):
            q = Ns[-1] - T[i] * (Ns[-1] @ T[i]); Ns.append(unit(q) if np.linalg.norm(q) > 1e-9 else Ns[-1])
        Ns = np.array(Ns); Bs = np.cross(T, Ns); ph = 2 * np.pi * np.arange(u) / u + twist; tp = np.linspace(0, 1, n)
        apex0 = bool((rad[0] == 0).all()) and not closed; apex1 = bool((rad[-1] == 0).all()) and not closed
        ids = list(range(1 if apex0 else 0, n - 1 if apex1 else n)); V = []; tv = []
        for i in ids:
            for k in range(u): V.append(pts[i] + Ns[i] * np.cos(ph[k]) * rad[i, 0] + Bs[i] * np.sin(ph[k]) * rad[i, 1]); tv.append(tp[i])
        rows = len(ids); F = []
        for i in range(rows - 1 + (1 if closed else 0)):
            j = (i + 1) % rows
            for k in range(u):
                a, b, cc, d = i * u + k, i * u + (k + 1) % u, j * u + k, j * u + (k + 1) % u; F += [[a, b, cc], [b, d, cc]]
        if apex0:
            V.append(pts[0]); tv.append(0.); ap = len(V) - 1; F += [[ap, (k + 1) % u, k] for k in range(u)]
        if apex1:
            V.append(pts[-1]); tv.append(1.); ap = len(V) - 1; e = (rows - 1) * u; F += [[ap, e + k, e + (k + 1) % u] for k in range(u)]
        V = np.array(V); tv = np.array(tv); F = np.array(F)
        # mặt quay ra ngoài: so với điểm gần nhất trên đường tâm
        cen = V[F].mean(1); fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); near = pts[np.argmin(((cen[:, None] - pts[None]) ** 2).sum(-1), 1)]
        bad = ((fn * (cen - near)).sum(1) < 0); F[bad] = F[bad][:, ::-1]
        nq = 2 * u * (rows - 1 + (1 if closed else 0)); s.add(V, F, bone, p, colorfn, t=tv, quad=np.r_[np.arange(nq) // 2, nq // 2 + np.arange(len(F) - nq)])
        c0, c1 = caps  # nắp phẳng, đỉnh riêng để pháp tuyến cứng
        for end, on in ((0, c0 and not apex0 and not closed), (n - 1, c1 and not apex1 and not closed)):
            if not on: continue
            sign = -1 if end == 0 else 1; ring = np.array([pts[end] + Ns[end] * np.cos(ph[k]) * rad[end, 0] + Bs[end] * np.sin(ph[k]) * rad[end, 1] for k in range(u)])
            cen = pts[end]; CV = np.vstack([cen, ring]); CF = np.array([[0, 1 + k, 1 + (k + 1) % u] for k in range(u)])
            if np.cross(CV[CF[0, 1]] - CV[0], CV[CF[0, 2]] - CV[0]) @ T[end] * sign < 0: CF = CF[:, ::-1]
            s.add(CV, CF, bone, p, colorfn, t=np.full(len(CV), tp[end]), N=np.tile(T[end] * sign, (len(CV), 1)))

    def ring(s, c, R, r, axis, bone, p, u=14, v=5, colorfn=None, ink_ok=False):
        """vòng (dây, đai): tâm c, bán kính lớn R (số hoặc (rx, ry)), bán kính tiết diện r, quanh trục axis"""
        rx, ry = R if isinstance(R, tuple) else (R, R)
        Rm = lookrot(axis); ph = np.linspace(0, 2 * np.pi, u, endpoint=False)
        pts = np.stack([np.cos(ph) * rx, np.sin(ph) * ry, np.zeros(u)], 1) @ Rm.T + np.asarray(c, float)
        s.tube(pts, r, bone, p, u=v, closed=True, colorfn=colorfn, ink_ok=ink_ok)

    def leaf(s, base, tip, width, thick, bone, p, bend=(0, 0, 0), u=8, n=4, colorfn=None, up=(0, 0, 1), ink_ok=True, plank=False):
        """lá/lông/ván: ống dẹt từ base tới tip, cong về phía bend. up = hướng của bề RỘNG (bề dày vuông góc với nó)"""
        base, tip = np.asarray(base, float), np.asarray(tip, float); t = np.linspace(0, 1, n)[:, None]
        pts = base + (tip - base) * t + np.asarray(bend, float) * (t ** 2)
        if plank:  # ván gỗ: bản đều, đầu cắt tròn
            rad = width * np.array([.85, 1, 1, .92, .6, .3][:n] if n <= 6 else [.85] + [1] * (n - 4) + [.92, .6, .3]); s.tube(pts, rad, bone, p, u=u, flat=(1, thick / width), colorfn=colorfn, up=up, caps=(True, True), ink_ok=ink_ok); return
        rad = width * np.sin(np.pi * np.clip(np.linspace(0.12, 1, n) ** .8, 0, 1)) ** .7; rad[-1] = 0; rad[0] = max(rad[0], width * .25)
        s.tube(pts, rad, bone, p, u=u, flat=(1, thick / width), colorfn=colorfn, up=up, caps=(True, False), ink_ok=ink_ok)

    def out(s):
        V, N, C, W = np.vstack(s.V), np.vstack(s.N), np.vstack(s.C), np.vstack(s.W); F = np.vstack(s.F)
        if s.ink: F = F[:, ::-1]; N = -N
        # tối đa 4 xương mỗi đỉnh
        o = np.argsort(-W, 1)[:, 4:]; W = W.copy(); np.put_along_axis(W, o, 0, 1); W[W < .012] = 0; W /= np.maximum(W.sum(1, keepdims=True), 1e-9)
        return V, F, C[np.arange(len(F))], N, W

# ======================================================================= phần Blender
def lin(c): c = np.clip(c, 0, 1); return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)

def material(name, outline=False, soft=.16):
    import bpy
    m = bpy.data.materials.new(name); m.use_nodes = True; t = m.node_tree; t.nodes.clear(); N = t.nodes.new
    o = N('ShaderNodeOutputMaterial'); e = N('ShaderNodeEmission'); a = N('ShaderNodeVertexColor'); a.layer_name = 'Col'; mx = N('ShaderNodeMixShader')
    t.links.new(a.outputs[0], e.inputs[0]); g = N('ShaderNodeNewGeometry'); tr = N('ShaderNodeBsdfTransparent')
    if outline: t.links.new(e.outputs[0], mx.inputs[1])
    else:
        d = N('ShaderNodeBsdfDiffuse'); t.links.new(a.outputs[0], d.inputs[0]); x2 = N('ShaderNodeMixShader'); x2.inputs[0].default_value = soft
        t.links.new(e.outputs[0], x2.inputs[1]); t.links.new(d.outputs[0], x2.inputs[2]); t.links.new(x2.outputs[0], mx.inputs[1])
    t.links.new(g.outputs['Backfacing'], mx.inputs[0]); t.links.new(tr.outputs[0], mx.inputs[2]); t.links.new(mx.outputs[0], o.inputs[0]); m.use_backface_culling = True
    return m

def blender_object(M, name, mat, col, bones, ink_color=(.16, .07, .09)):
    import bpy
    V, F, C, N, W = M.out(); me = bpy.data.meshes.new(name); me.from_pydata(V.tolist(), [], F.tolist()); me.polygons.foreach_set('use_smooth', np.ones(len(F), bool))
    cc = np.repeat(C[:, None, :], 3, 1)
    if M.ink: cc = np.broadcast_to(np.array(ink_color), cc.shape)
    a = me.color_attributes.new('Col', 'FLOAT_COLOR', 'CORNER'); a.data.foreach_set('color', np.c_[lin(cc.reshape(-1, 3)), np.ones(len(F) * 3)].astype(np.float32).ravel()); me.color_attributes.active_color = a
    me.normals_split_custom_set(N[F].reshape(-1, 3).tolist()); me.materials.append(mat); o = bpy.data.objects.new(name, me); col.objects.link(o)
    for i, b in enumerate(M.names):
        g = o.vertex_groups.new(name=b); w = W[:, i]
        for v in np.where(w > 1e-3)[0]: g.add([int(v)], float(w[v]), 'REPLACE')
    return o

def armature(name, spec, col):
    """spec: [(tên, cha hoặc None, (x, y, z))] cha đứng trước con"""
    import bpy
    from mathutils import Vector
    ar = bpy.data.armatures.new(name); o = bpy.data.objects.new(name, ar); col.objects.link(o); bpy.context.view_layer.objects.active = o; bpy.ops.object.mode_set(mode='EDIT')
    for b, par, h in spec:
        e = ar.edit_bones.new(b); e.head = Vector(h); e.tail = Vector(h) + Vector((0, 0, .25))
        if par: e.parent = ar.edit_bones[par]
    bpy.ops.object.mode_set(mode='OBJECT'); return o

def export(name, bones, body, ink, meta, out_dir=None):
    """ghi MeshData/<name>.luau: thân + viền + xương + meta (mắt, mốc bám) đổi sang trục Roblox"""
    sys.path.insert(0, os.path.join(ROOT, 'art', 'lib')); import meshpack
    out_dir = out_dir or os.path.join(ROOT, 'src', 'shared', 'MeshData')
    arm = body.parent; idx = {}
    order = []
    def walk(b):
        order.append(b.name)
        for c in b.children: walk(c)
    for b in arm.data.bones:
        if not b.parent: walk(b)
    idx = {b: i for i, b in enumerate(order)}
    p = meshpack.export([body], name, out_dir, armature=arm)
    P, N, K, U, Bi, W, T, _ = meshpack._collect([ink], arm, idx); t, nv, nt = meshpack._pack(P, N, K, U, Bi, W, T, False, True)
    s = open(p, encoding='utf-8').read(); s = s.replace(',\nbones={', ',\noutline=' + t + ',\nbones={', 1); assert 'outline=' in s
    head = {b: np.array(arm.data.bones[b].head_local) for b in order}
    def rb(x): return np.array([-x[0], x[2], x[1]])
    def pos(bone, q): v = rb(np.asarray(q) - head[bone]); return '{%.4f,%.4f,%.4f}' % tuple(v)
    eyes = ','.join('{bone="%s",pos=%s,size=%.3f}' % (b, pos(b, q), sz) for b, q, sz in meta['eyes'])
    anchors = ','.join('%s={bone="%s",pos=%s}' % (k, b, pos(b, q)) for k, (b, q) in meta['anchors'].items())
    m = 'meta={kind="%s",height=%.2f,radius=%.2f,eyes={%s},anchors={%s}}' % (meta['kind'], meta['height'], meta['radius'], eyes, anchors)
    s = s.rstrip()[:-1] + ',\n' + m + '}\n'
    open(p, 'w', encoding='utf-8').write(s)
    print('MOB', name, 'tris', len(body.data.polygons), 'ink', len(ink.data.polygons), 'bones', len(order), 'KB', len(s) // 1024); return p
