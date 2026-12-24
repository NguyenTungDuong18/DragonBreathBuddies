"""Dựng 4 quái Rừng tre: blender -b --python build_mobs.py -- [MangTinh CuMoc TreGay TreTramDot] [--fast]
Mỗi con: xương + thân + viền -> src/shared/MeshData/Mob<Tên>.luau. --fast: không ghi file (chỉ đếm tam giác).
Quái là ác mộng tràn vào vật thật: thân là tre, mắt và dây buộc màu tím ác mộng. Hạn: 3000 tam giác (tinh anh 6000), viền dưới một nửa."""
import os, sys, math
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mobkit as K
from mobkit import pal, rgb, rot, Mesh, lookrot, unit

# tím ác mộng dùng chung (như hệ Sét) + mực viền
VIOLET = pal('C9A8FF', '8E6BE8', '5B3BB0'); NIGHT = pal('5B3BB0', '3A2480', '24124F'); SOCKET = pal('2A1A44', '1D1233', '120A24')
INK = (.16, .07, .13)
BUDGET = dict(MangTinh=(3000, 1500), CuMoc=(3000, 1500), TreGay=(3000, 1500), TreTramDot=(6000, 3000))

def pick(cen, regions):
    """regions: [(điều kiện(cen)->bool mảng, pal)] đầu tiên khớp thắng"""
    out = np.zeros(len(cen), int) - 1; ps = []
    for i, (cond, p) in enumerate(regions):
        hit = cond(cen) & (out < 0); out[hit] = i; ps.append(p)
    return out, ps
def paint(regions, default):
    """colorfn: tô theo vùng (bằng điều kiện trên tâm mặt) và ba tông của vùng đó"""
    def fn(cen, fn_, tone, col):
        idx, ps = pick(cen, regions); out = col.copy()
        for i, p in enumerate(ps):
            m = idx == i; out[m] = np.stack([p[t] for t in tone[m]]) if m.any() else out[m]
        return out
    return fn
def stripes(axis, period, duty, a, b, base=None):
    """vân: dọc theo axis, đoạn đầu mỗi chu kỳ dùng pal a, còn lại pal b (vân gỗ, đốt tre)"""
    ax = np.asarray(axis, float)
    def fn(cen, fn_, tone, col):
        ph = ((cen @ ax) / period) % 1.0; use = ph < duty; out = col.copy()
        for m, p in ((use, a), (~use, b)):
            if m.any(): out[m] = np.stack([p[t] for t in tone[m]])
        return out
    return fn

# ---------------------------------------------------------------------------------------------- Măng Tinh
BAMBOO = pal('E9EFA0', 'B9CF5E', '6F9040'); SHOOT = pal('F0E4A6', 'D6C177', '9A8447'); TIP = pal('9CCB58', '5E9A3C', '2F5F2F')
SHEATH = pal('D9AA66', 'A8743D', '6A4529'); ROOT = pal('C99A63', '93663B', '58391F'); CREAM = pal('FFF6D0', 'F0DCA0', 'C8A870')
MT_BONES = [('Root', None, (0, 0, .55)), ('Belly', 'Root', (0, 0, .95)), ('Chest', 'Belly', (0, 0, 1.6)), ('Head', 'Chest', (0, -.05, 2.25)), ('Tip', 'Head', (0, -.02, 2.8)),
            ('Sheath1', 'Belly', (0, 0, 1.4)), ('Sheath2', 'Chest', (0, 0, 2.0)), ('Sheath3', 'Head', (0, -.05, 2.5)),
            ('LegFL', 'Root', (-.55, -.45, .62)), ('LegFR', 'Root', (.55, -.45, .62)), ('LegBL', 'Root', (-.5, .5, .62)), ('LegBR', 'Root', (.5, .5, .62)),
            ('ArmL', 'Chest', (-.95, -.2, 1.75)), ('ArmR', 'Chest', (.95, -.2, 1.75))]

def mangtinh(M):
    zs = np.array([.5, .62, .85, 1.1, 1.5, 1.9, 2.25, 2.55, 2.78, 2.95]); rs = np.array([.38, .78, 1.02, 1.1, 1.06, .96, .83, .62, .34, 0])
    pts = np.stack([np.zeros(len(zs)), np.full(len(zs), 0.0), zs], 1); pts[:, 1] = np.where(zs > 2.2, -(zs - 2.2) * .04, 0)
    body = paint([(lambda c: c[:, 2] > 2.5, TIP), (lambda c: c[:, 2] > 1.55, BAMBOO)], SHOOT)
    M.tube(pts, np.stack([rs, rs * .93], 1), ('hat', (0, 0, 1), [('Root', .5), ('Belly', .95), ('Chest', 1.6), ('Head', 2.25), ('Tip', 2.8)]), SHOOT, u=14, colorfn=body, caps=(True, False))
    # bẹ lá nhiều lớp như áo giáp: lớp càng trên càng nhỏ, mũi lá nhuốm tím
    def plate_color(base_z, drop):
        return lambda cen, f, t, col: np.where((cen[:, 2] < base_z - drop * .62)[:, None], np.stack([NIGHT[i] for i in t]), col)
    tiers = [('Sheath1', 1.45, 1.1, 7, .5, .85, 125), ('Sheath2', 2.02, .96, 6, .44, .7, 115), ('Sheath3', 2.5, .68, 4, .36, .5, 100)]
    for bone, z, R, n, w, drop, span in tiers:  # áo giáp ở lưng và hai bên, chừa mặt và bụng
        for a in np.radians(np.linspace(-span, span, n)):
            d = np.array([np.sin(a), np.cos(a), 0]); base = d * R * np.array([1, .93, 0]) + [0, 0, z]; tip = base + d * .2 + [0, 0, -drop]
            M.leaf(base, tip, w, .1, bone, SHEATH, bend=d * .12, u=6, n=4, colorfn=plate_color(z, drop), up=d)
    # mặt: hốc mắt tối, lông mày xếch, miệng cười nhe hai răng
    for sx in (-1, 1):
        M.ellipsoid((sx * .3, -.62, 2.3), (.24, .2, .21), 'Head', SOCKET, u=8, v=5, ink_ok=False)
        M.ellipsoid((sx * .33, -.6, 2.52), (.27, .13, .07), 'Head', NIGHT, u=8, v=4, rotation=(0, sx * 20, 0), ink_ok=False)
        M.tube([(sx * .2, -.8, 1.9), (sx * .2, -.86, 2.1)], [.09, 0], 'Head', CREAM, u=6, ink_ok=False)
    M.ellipsoid((0, -.8, 1.96), (.42, .12, .12), 'Head', SOCKET, u=10, v=5, ink_ok=False)
    # chân rễ ngắn và bàn tay lá
    for b, sx, sy in (('LegFL', -1, -1), ('LegFR', 1, -1), ('LegBL', -1, 1), ('LegBR', 1, 1)):
        h = np.array([sx * .55, sy * .48, .62])
        M.tube([h, h + [sx * .05, sy * .05, -.3], h + [sx * .12, sy * .1, -.57]], [.3, .24, .3], b, ROOT, u=7, caps=(False, True))
        for a in (-1, 0, 1): M.tube([h + [sx * .12, sy * .1, -.5], h + [sx * .12 + a * .2, sy * .1 - .3, -.6]], [.1, 0], b, ROOT, u=5, ink_ok=False)
    for b, sx in (('ArmL', -1), ('ArmR', 1)):
        s0 = np.array([sx * .95, -.2, 1.75]); e = s0 + [sx * .55, -.25, -.3]
        M.tube([s0 - [sx * .1, 0, 0], e], [.22, .17], b, ROOT, u=7, caps=(False, True))
        M.leaf(e, e + [sx * .35, -.55, -.35], .3, .09, b, SHEATH, bend=(0, 0, -.15), u=6, n=4, up=(0, 0, 1), colorfn=plate_color(e[2], .35))
    # mầm lá trên đỉnh
    for sx in (-1, 1): M.leaf((0, -.1, 2.88), (sx * .55, -.12, 3.45), .17, .06, 'Tip', TIP, bend=(sx * .2, 0, -.2), u=6, n=4, up=(0, -1, 0))

MT_META = dict(kind='MangTinh', height=3.3, radius=1.2, eyes=[('Head', (-.3, -.71, 2.3), .26), ('Head', (.3, -.71, 2.3), .26)],
               anchors=dict(Head=('Head', (0, -.5, 2.3)), Center=('Belly', (0, 0, 1.5)), Mouth=('Head', (0, -.85, 2.0)), Foot=('Root', (0, 0, 0))))
SPECS = dict(MangTinh=(MT_BONES, mangtinh, MT_META, .05))

# ---------------------------------------------------------------------------------------------- chạy
def build(kind, fast=False):
    import bpy
    from mathutils import Vector
    bones, fn, meta, ink = SPECS[kind]; names = [b[0] for b in bones]
    ms = []
    for thick in (0, ink):
        M = Mesh(names, ink=thick); fn(M); ms.append(M)
    body, hull = ms
    nb, nh = sum(len(f) for f in body.F), sum(len(f) for f in hull.F); lim = BUDGET[kind]
    print(f'{kind}: thân {nb} tam giác (hạn {lim[0]}), viền {nh} (hạn {lim[1]}), xương {len(bones)}')
    assert nb <= lim[0] and nh <= lim[1], 'quá hạn tam giác'
    return body, hull, bones, meta

def main(argv):
    import bpy
    kinds = [a for a in argv if a in SPECS] or list(SPECS); fast = '--fast' in argv
    for kind in kinds:
        body, hull, bones, meta = build(kind)
        if fast: continue
        bpy.ops.wm.read_factory_settings(use_empty=True); col = bpy.data.collections.new(kind); bpy.context.scene.collection.children.link(col)
        arm = K.armature('Rig' + kind, bones, col)
        mats = (K.material('MobBody'), K.material('MobInk', True))
        ob = K.blender_object(body, kind, mats[0], col, bones); oi = K.blender_object(hull, kind + 'Ink', mats[1], col, bones, INK)
        for o in (ob, oi): o.parent = arm
        K.export('Mob' + kind, bones, ob, oi, meta)
if __name__ == '__main__': main(sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else [])
