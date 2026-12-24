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
            M.leaf(base, tip, w, .1, bone, SHEATH, bend=d * .12, u=6, n=4, colorfn=plate_color(z, drop), up=(d[1], -d[0], 0))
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

# ---------------------------------------------------------------------------------------------- Cú Mộc
WOOD = pal('E3B574', 'BC8444', '7B5129'); WOOD2 = pal('C99A5A', '9A6A38', '5E3F22'); PALE = pal('F7E3B0', 'DDBE82', 'A58554'); LEAF = pal('B7DB62', '6EA843', '36672F')
BEAK = pal('F2BE55', 'D28A2C', '8C5418'); CLAW = pal('F0DCA8', 'CDB076', '8B7544'); DRUM = [pal('FFE9A8', 'F0C667', 'B07F30'), pal('6A4529', '4A2D1B', '2A170E'), pal('F7E3B0', 'DDBE82', 'A58554'), pal('8A5A30', '6A4228', '3E2414')]
CM_BONES = [('Root', None, (0, 0, 2.1)), ('Body', 'Root', (0, 0, 2.1)), ('Head', 'Body', (0, -.5, 2.9)), ('EarL', 'Head', (-.4, -.4, 3.45)), ('EarR', 'Head', (.4, -.4, 3.45)), ('Beak', 'Head', (0, -1.0, 2.75)),
            ('WingL1', 'Body', (-.55, .05, 2.55)), ('WingL2', 'WingL1', (-1.6, .1, 2.7)), ('WingL3', 'WingL2', (-2.5, .15, 2.75)),
            ('WingR1', 'Body', (.55, .05, 2.55)), ('WingR2', 'WingR1', (1.6, .1, 2.7)), ('WingR3', 'WingR2', (2.5, .15, 2.75)),
            ('Tail1', 'Body', (0, .75, 1.95)), ('Tail2', 'Tail1', (0, 1.5, 1.85)), ('FootL', 'Body', (-.35, -.1, 1.7)), ('FootR', 'Body', (.35, -.1, 1.7))]

def cumoc(M):
    grain = stripes((0, 0, 1), .26, .3, WOOD2, WOOD)
    def belly(cen, fn, tone, col):
        out = grain(cen, fn, tone, col); core = ((cen[:, 0] ** 2 + (cen[:, 2] - 2.0) ** 2) < .2 ** 2) & (cen[:, 1] < -.5)
        out[core] = np.stack([VIOLET[t] for t in tone[core]]) if core.any() else out[core]; return out
    # thân trứng, hơi chúi về trước; ngực có viên ngọc ác mộng
    M.ellipsoid((0, .05, 2.1), (.82, .78, 1.0), ('hat', (0, 0, 1), [('Tail1', 1.7), ('Body', 2.1), ('Head', 2.9)]), WOOD, u=12, v=7, rotation=(-8, 0, 0), colorfn=belly)
    M.ellipsoid((0, -.5, 2.95), (.78, .68, .72), 'Head', WOOD, u=12, v=7, colorfn=grain)
    # mặt đĩa như mặt trống nhỏ: các vòng đồng tâm
    def drum(cen, fn, tone, col):
        d = np.hypot(cen[:, 0], cen[:, 2] - 2.97); out = col.copy()
        for lo, hi, k in ((0, .17, 0), (.17, .3, 1), (.3, .45, 2), (.45, .55, 1), (.55, 9, 3)):
            m = (d >= lo) & (d < hi) & (cen[:, 1] < -.75)
            if m.any(): out[m] = np.stack([DRUM[k][t] for t in tone[m]])
        return out
    M.ellipsoid((0, -.95, 2.97), (.68, .68, .2), 'Head', WOOD, u=16, v=8, rotation=(90, 0, 0), colorfn=drum)
    for sx in (-1, 1):
        M.ellipsoid((sx * .27, -1.08, 3.0), (.21, .12, .21), 'Head', SOCKET, u=8, v=5, ink_ok=False)
        M.leaf((sx * .42, -.4, 3.4), (sx * .78, -.3, 4.15), .19, .07, 'Ear' + 'LR'[sx > 0], LEAF, bend=(sx * .18, 0, -.15), u=6, n=4, up=(1, 0, 0))
    M.tube([(0, -1.08, 2.88), (0, -1.28, 2.84), (0, -1.38, 2.62)], [.17, .12, 0], 'Beak', BEAK, u=7, caps=(False, False))
    # cánh: xương cánh + các ván gỗ (lông bay) + lá phủ ở mép trước
    for sx, L in ((-1, 'L'), (1, 'R')):
        wb = ('hat', (sx, 0, 0), [('Wing' + L + '1', .55), ('Wing' + L + '2', 1.6), ('Wing' + L + '3', 2.5)])
        M.tube([(sx * .5, .05, 2.55), (sx * 1.6, .1, 2.7), (sx * 2.5, .15, 2.75), (sx * 3.05, .25, 2.7)], [.24, .18, .13, 0], wb, WOOD, u=7, caps=(True, False), colorfn=grain)
        for i in range(8):
            x = .7 + i * .32; psi = math.radians(3 + i * 2.6); ln = 1.55 + i * .1
            base = np.array([sx * x, .12 + .02 * i, 2.68 + .01 * i]); d = np.array([sx * math.sin(psi), math.cos(psi), -.1]); tip = base + d * ln
            M.leaf(base, tip, .27, .08, wb, WOOD, bend=(0, .0, -.16), u=6, n=5, up=(1, 0, 0), colorfn=stripes((0, 1, 0), .3, .45, WOOD2, PALE), plank=True)
        for i in range(5):
            x = .75 + i * .5; base = np.array([sx * x, -.02, 2.74]); tip = base + np.array([sx * .12, .78 - .04 * i, -.05])
            M.leaf(base, tip, .24, .07, wb, LEAF, bend=(0, 0, .12), u=6, n=4, up=(1, 0, 0), ink_ok=False)
    for i, a in enumerate((-30, -10, 10, 30)):
        d = np.array([math.sin(math.radians(a)), 1, -.12]); d /= np.linalg.norm(d); base = np.array([0, .75, 2.0]); M.leaf(base, base + d * 1.5, .27, .08, ('hat', (0, 1, 0), [('Tail1', .75), ('Tail2', 1.5)]), WOOD, u=6, n=5, up=(1, 0, 0), colorfn=stripes((0, 1, 0), .3, .45, WOOD2, PALE), plank=True)
    for sx, b in ((-1, 'FootL'), (1, 'FootR')):
        h = np.array([sx * .35, -.1, 1.75]); M.tube([h, h + [0, -.1, -.4], h + [0, -.15, -.7]], [.13, .11, .14], b, CLAW, u=6, caps=(False, True))
        for a in (-1, 0, 1): M.tube([h + [0, -.12, -.65], h + [a * .22, -.55, -.85]], [.09, 0], b, CLAW, u=5, ink_ok=False)

CM_META = dict(kind='CuMoc', height=4.2, radius=2.2, eyes=[('Head', (-.27, -1.15, 3.0), .34), ('Head', (.27, -1.15, 3.0), .34)],
               anchors=dict(Head=('Head', (0, -1.0, 2.97)), Center=('Body', (0, 0, 2.1)), Mouth=('Beak', (0, -1.3, 2.7)), Foot=('Root', (0, 0, 0))))

# ---------------------------------------------------------------------------------------------- chung cho tre
STALK = pal('E3E78F', 'A9BF55', '5F7B34'); NODE = pal('F0DFA0', 'CDAE62', '8C6E3A'); SPLINT = pal('FFF1C4', 'E8CF96', 'B09A60')
STALK2 = pal('C8DD70', '7FA23E', '3F6A2C'); NODE2 = pal('FBE59A', 'DDB650', '946E22'); MOSS = pal('B0D07A', '6E9A4C', '34603A')

def barrel(M, a, b, r, bone, p, nodepal, u=10, flare=1.12, gap=.035, ink_ok=True, ends_only=True, caps=(True, True)):
    """một đốt tre thẳng từ a tới b: hai đầu phình ra thành mắt tre màu khác"""
    a, b = np.asarray(a, float), np.asarray(b, float); d = b - a; L = np.linalg.norm(d); dn = d / L; t = [gap, .13, .5, .87, 1 - gap]
    def cf(cen, fn, tone, col):
        al = ((cen - a) @ dn) / L; m = (al < .17) | (al > .83); out = col.copy()
        if m.any(): out[m] = np.stack([nodepal[x] for x in tone[m]])
        return out
    M.tube([a + d * x for x in t], [r * .8, r * flare, r, r * flare, r * .8], bone, p, u=u, colorfn=cf, caps=caps, ink_ok=ink_ok)

def stalk(M, pts, rad, bone, p, u=7, period=.9, nodepal=NODE, tip=None, n=None, caps=(True, True), twist_up=(1, 0, 0)):
    """thân tre cong qua pts, có mắt tre đều đặn; tip = đầu gãy nhọn màu gỗ"""
    pts = np.asarray(pts, float); seg = np.linalg.norm(np.diff(pts, axis=0), axis=1); sl = np.r_[0, np.cumsum(seg)]; n = n or max(4, int(sl[-1] / .55) + 1)
    q = np.linspace(0, sl[-1], n); P = np.stack([np.interp(q, sl, pts[:, i]) for i in range(3)], 1); ph = (q / period) % 1
    r = np.asarray(rad, float); r = np.interp(q, [0, sl[-1]], r) if r.size == 2 else np.full(n, float(r)); r = r * (1 + .2 * np.exp(-((np.minimum(ph, 1 - ph) / .09) ** 2)))
    if tip: r[-1] = 0
    def cf(cen, fn, tone, col):
        out = col.copy(); al = np.array([np.argmin(((P - c) ** 2).sum(1)) for c in cen]); m = np.minimum(ph[al], 1 - ph[al]) < .1
        if m.any(): out[m] = np.stack([nodepal[x] for x in tone[m]])
        if tip:
            e = al >= n - 2
            if e.any(): out[e] = np.stack([SPLINT[x] for x in tone[e]])
        return out
    M.tube(P, r, bone, p, u=u, colorfn=cf, caps=(caps[0], caps[1] and not tip), up=twist_up)

# ---------------------------------------------------------------------------------------------- Tre Gãy
TG_BONES = [('Root', None, (0, 0, 3.2)), ('Spine', 'Root', (0, 0, 3.9)), ('Chest', 'Spine', (0, -.05, 4.8)), ('Neck', 'Chest', (0, -.25, 5.9)), ('Head', 'Neck', (0, -.45, 6.3)), ('Crest', 'Head', (0, -.4, 6.9)),
            ('ArmL1', 'Chest', (-.85, 0, 5.6)), ('ArmL2', 'ArmL1', (-1.0, -.05, 4.0)), ('ArmL3', 'ArmL2', (-1.1, -.1, 2.4)),
            ('ArmR1', 'Chest', (.85, 0, 5.6)), ('ArmR2', 'ArmR1', (1.0, -.05, 4.0)), ('ArmR3', 'ArmR2', (1.1, -.1, 2.4)),
            ('LegL1', 'Root', (-.45, 0, 3.2)), ('LegL2', 'LegL1', (-.5, -.3, 1.7)), ('LegR1', 'Root', (.45, 0, 3.2)), ('LegR2', 'LegR1', (.5, -.3, 1.7))]

def tregay(M):
    G = pal('D6DE82', '93B04C', '506D2F'); N = pal('EAD79A', 'C2A25A', '86683A')
    spine = ('hat', (0, 0, 1), [('Root', 3.2), ('Spine', 3.9), ('Chest', 4.8), ('Neck', 5.9)])
    stalk(M, [(0, .1, 3.0), (0, .02, 4.6), (0, -.2, 6.0)], [.46, .4], spine, G, u=8, tip=True, nodepal=N)
    # bó tre gãy: nhiều cây dài ngắn khác nhau, đầu gãy nhọn chĩa ra vai và lưng
    for pts, r, b in (([(-.42, .12, 3.2), (-.5, .05, 4.8), (-.6, -.05, 6.5)], .3, spine), ([(.42, .12, 3.2), (.5, .08, 4.8), (.58, .02, 5.9)], .28, spine),
                      ([(-.3, .4, 3.4), (-.35, .5, 5.2), (-.5, .75, 7.1)], .2, spine), ([(.3, .38, 3.4), (.38, .45, 5.0), (.7, .6, 6.4)], .18, spine)):
        stalk(M, pts, [r, r * .85], b, G, u=6, tip=True, period=.8, nodepal=N)
    for z, R, ax in ((3.55, .86, (0, 0, 1)), (4.9, .9, (.35, 0, 1)), (4.5, .92, (-.4, 0, 1))): M.ring((0, 0, z), R, .1, ax, spine, VIOLET, u=12, v=4)
    M.tube([(0, -.15, 5.6), (0, -.3, 6.3)], [.2, .17], 'Neck', G, u=6)
    M.ring((0, -.25, 6.02), .27, .08, (0, 0, 1), 'Neck', VIOLET, u=10, v=4)
    # đầu: đoạn tre cắt vát chúi về trước, mặt rạch nhe răng gỗ, bờm lá
    hy = -.45
    M.tube([(0, hy, 6.2), (0, hy, 6.5), (0, hy + .05, 6.9)], [.55, .6, .5], 'Head', G, u=10, caps=(True, True))
    M.ellipsoid((0, hy + .05, 6.93), (.48, .48, .12), 'Head', SPLINT, u=10, v=4, rotation=(18, 0, 0), ink_ok=False)
    for sx in (-1, 1):
        M.ellipsoid((sx * .24, hy - .52, 6.58), (.21, .1, .17), 'Head', SOCKET, u=8, v=5, rotation=(0, sx * -22, 0), ink_ok=False)
        M.ellipsoid((sx * .26, hy - .5, 6.78), (.29, .09, .06), 'Head', NIGHT, u=8, v=4, rotation=(0, sx * 24, 0), ink_ok=False)
    M.ellipsoid((0, hy - .54, 6.2), (.32, .1, .11), 'Head', SOCKET, u=8, v=4, ink_ok=False)
    for k, x in enumerate((-.22, 0, .22)): M.tube([(x, hy - .58, 6.27), (x, hy - .6, 6.12)], [.05, 0], 'Head', SPLINT, u=5, ink_ok=False)
    for k, x in enumerate((-.3, 0, .3)): M.leaf((x, hy + .1, 6.9), (x * 2.6, hy + .15 + .1 * k, 7.6 + .1 * (1 - abs(x))), .16, .05, 'Crest', LEAF, bend=(x, 0, -.2), u=6, n=4, up=(1, 0, 0))
    # tay dài tới gần đất: hai thân tre ghép, đầu xòe thành ba mảnh nhọn như roi
    for sx, L in ((-1, 'L'), (1, 'R')):
        ab = ('hat', (0, 0, -1), [('Arm' + L + '1', -5.6), ('Arm' + L + '2', -4.0), ('Arm' + L + '3', -2.4)])
        stalk(M, [(sx * .85, 0, 5.7), (sx * 1.0, -.05, 4.0), (sx * 1.1, -.1, 2.4), (sx * 1.2, -.2, 1.6)], [.24, .17], ab, G, u=7, period=.8, nodepal=N)
        stalk(M, [(sx * 1.0, .12, 5.5), (sx * 1.15, .1, 4.0), (sx * 1.25, .05, 2.6)], [.13, .1], ab, G, u=5, period=.8, tip=True, nodepal=N)
        for k, off in enumerate((-.22, 0, .22)):
            M.tube([(sx * 1.2, -.2, 1.65), (sx * (1.25 + off * .7), -.3 + off * .2, .9), (sx * (1.3 + off * 1.3), -.4 + off * .25, .25)], [.12, .08, 0], 'Arm' + L + '3', SPLINT, u=5, ink_ok=k == 1)
        for z in (4.0, 2.4): M.ring((sx * (1.0 + (4.0 - z) * .0625), -.06, z), .27, .075, (0, 0, 1), ab, VIOLET, u=10, v=4)
        M.ring((sx * .85, 0, 5.6), .33, .08, (0, 0, 1), 'Chest', VIOLET, u=10, v=4)
    for sx, L in ((-1, 'L'), (1, 'R')):
        lb = ('hat', (0, 0, -1), [('Leg' + L + '1', -3.2), ('Leg' + L + '2', -1.7)])
        stalk(M, [(sx * .45, 0, 3.3), (sx * .5, -.3, 1.7), (sx * .55, -.2, .35)], [.27, .22], lb, G, u=7, period=.8, nodepal=N)
        stalk(M, [(sx * .72, .08, 3.1), (sx * .74, -.2, 1.8), (sx * .75, -.15, .5)], [.15, .12], lb, G, u=5, period=.8, nodepal=N)
        M.ellipsoid((sx * .55, -.45, .22), (.36, .62, .24), 'Leg' + L + '2', N, u=8, v=5)
        M.ring((sx * .5, -.3, 1.7), .31, .075, (0, 0, 1), lb, VIOLET, u=10, v=4)
    M.ring((0, 0, 3.2), .9, .08, (0, 0, 1), 'Root', VIOLET, u=12, v=4)

TG_META = dict(kind='TreGay', height=7.7, radius=1.6, eyes=[('Head', (-.24, -.98, 6.58), .3), ('Head', (.24, -.98, 6.58), .3)],
               anchors=dict(Head=('Head', (0, -.95, 6.5)), Center=('Chest', (0, 0, 4.6)), Mouth=('Head', (0, -1.0, 6.2)), Foot=('Root', (0, 0, 0))))

# ---------------------------------------------------------------------------------------------- Tre Trăm Đốt
def ttd_layout():
    """điểm khớp của cột (đứng) và đuôi (cuộn trên đất)"""
    col_z = [.9, 2.3, 3.7, 5.1, 6.5, 7.9, 9.2, 10.2]; col = [np.array([0, -.22 * math.sin((z - .9) / 11 * 2 * math.pi), z]) for z in col_z]
    col.append(np.array([0, -.45, 11.25]))  # đỉnh đầu bắt đầu
    th = np.radians(105 + np.linspace(0, 380, 10)); rr = np.linspace(2.0, 4.1, 10); tail = [np.array([r * math.cos(t), r * math.sin(t), .72]) for r, t in zip(rr, th)]
    tail.append(tail[-1] + np.array([math.cos(th[-1] + 1.6) * 1.0, math.sin(th[-1] + 1.6) * 1.0, .1]))
    return col, tail
TTD_COL, TTD_TAIL = ttd_layout()
TTD_BONES = [('Root', None, tuple(TTD_COL[0]))] + [(f'Tail{k + 1}', 'Root' if k == 0 else f'Tail{k}', tuple(TTD_TAIL[k])) for k in range(10)] + \
    [(n, 'Root' if i == 0 else prev, tuple(TTD_COL[i + 1])) for i, (n, prev) in enumerate(zip(['Spine1', 'Spine2', 'Spine3', 'Spine4', 'Spine5', 'Spine6', 'Neck'], ['Root', 'Spine1', 'Spine2', 'Spine3', 'Spine4', 'Spine5', 'Spine6']))] + \
    [('Head', 'Neck', (0, -.45, 11.25)), ('Mane1', 'Spine6', (0, .75, 9.9)), ('Mane2', 'Mane1', (0, 1.0, 9.0))]
for sx, L in ((-1, 'L'), (1, 'R')):
    TTD_BONES += [('Arm' + L + '1', 'Spine6', (sx * 1.7, -.1, 9.0)), ('Arm' + L + '2', 'Arm' + L + '1', (sx * 2.5, -.7, 7.3)), ('Arm' + L + '3', 'Arm' + L + '2', (sx * 2.8, -1.5, 5.7))]

def treTramDot(M):
    col, tail = TTD_COL, TTD_TAIL; cb = ['Root', 'Spine1', 'Spine2', 'Spine3', 'Spine4', 'Spine5', 'Spine6', 'Neck']; tb = [f'Tail{k + 1}' for k in range(10)]
    # gò cuộn ở gốc: nối cột với đuôi
    M.ellipsoid((0, .2, 1.0), (1.8, 1.8, .85), 'Root', STALK2, u=12, v=6, colorfn=paint([(lambda c: c[:, 2] < .5, MOSS)], STALK2))
    # cột: mỗi đốt là một đoạn tre thẳng riêng, giữa hai đốt là que tím (keo ác mộng) kéo giãn được
    rc = [1.35, 1.32, 1.3, 1.28, 1.3, 1.42, .92, .78]
    for i, b in enumerate(cb):
        a, e = col[i], col[i + 1]; barrel(M, a + [0, 0, .04], e, rc[i], b, STALK2, NODE2, u=10)
        if i > 0: M.tube([col[i] - (e - a) * .14, col[i] + (e - a) * .14], rc[i] * .8, ('t', [(cb[i - 1], 0), (b, 1)]), VIOLET, u=8, ink_ok=False)
    for i, b in enumerate(tb):
        a, e = tail[i], tail[i + 1]; r = 1.15 - i * .09
        barrel(M, a, e, r, b, STALK2, NODE2, u=10 if i < 6 else 8)
        if i > 0: M.tube([a - (e - a) * .12, a + (e - a) * .12], r * .78, ('t', [(tb[i - 1], 0), (b, 1)]), VIOLET, u=8, ink_ok=False)
    # ngực: ngọc ác mộng; vai: giáp tre
    M.ellipsoid((0, -1.18, 7.2), (.5, .22, .6), 'Spine4', VIOLET, u=10, v=5, ink_ok=False)
    for sx, L in ((-1, 'L'), (1, 'R')):
        M.ellipsoid((sx * 1.55, -.05, 9.05), (.95, .8, .75), 'Spine6', STALK2, u=10, v=6, colorfn=paint([(lambda c: c[:, 2] > 9.4, NODE2)], STALK2))
        M.ring((sx * 1.55, -.05, 8.55), .78, .11, (0, 0, 1), 'Spine6', VIOLET, u=12, v=4)
        j = [np.array(b[2]) for b in TTD_BONES if b[0].startswith('Arm' + L)]
        for k in range(3):
            end = j[k + 1] if k < 2 else j[2] + [sx * .25, -.5, -1.3]; barrel(M, j[k] + [0, 0, -.02 * k], end, .62 - k * .09, 'Arm' + L + str(k + 1), STALK2, NODE2, u=8)
        for k, off in enumerate((-.35, 0, .35)): M.tube([j[2] + [sx * off * .3, 0, -.3], j[2] + [sx * (.2 + off), -.8, -1.5]], [.2, 0], 'Arm' + L + '3', SPLINT, u=5, ink_ok=k == 1)
    # đầu: mặt nạ tre dữ tợn, sừng cong như gạc, mào lá, bờm sau gáy
    h = col[8]; M.ellipsoid(h + [0, -.05, .7], (1.3, 1.2, 1.1), 'Head', STALK2, u=12, v=7, colorfn=paint([(lambda c: c[:, 2] > 12.75, NODE2)], STALK2))
    M.ellipsoid(h + [0, -.45, -.4], (.95, .85, .5), 'Head', NODE2, u=10, v=5, ink_ok=False)   # hàm
    for sx in (-1, 1):
        M.ellipsoid((sx * .55, -1.5, 12.0), (.42, .22, .32), 'Head', SOCKET, u=8, v=5, rotation=(0, sx * -18, 0), ink_ok=False)
        M.ellipsoid((sx * .62, -1.5, 12.5), (.64, .2, .13), 'Head', NIGHT, u=8, v=4, rotation=(0, sx * 26, 0), ink_ok=False)
        stalk(M, [(sx * .8, -.1, 12.2), (sx * 1.7, -.15, 12.5), (sx * 2.3, -.2, 13.7)], [.3, .12], 'Head', NODE2, u=6, tip=True, period=.6)
        stalk(M, [(sx * .6, .05, 12.4), (sx * 1.0, 0, 13.0), (sx * 1.1, 0, 13.9)], [.2, .07], 'Head', NODE2, u=5, tip=True, period=.5)
    M.ellipsoid((0, -1.5, 11.35), (.7, .22, .22), 'Head', SOCKET, u=10, v=4, ink_ok=False)
    for x in (-.5, -.17, .17, .5): M.tube([(x, -1.62, 11.55), (x, -1.7, 11.12)], [.09, 0], 'Head', SPLINT, u=5, ink_ok=False)
    for k, x in enumerate((-.6, 0, .6)): M.leaf((x * .5, -.2, 12.55), (x * 1.5, .05, 13.9 + .2 * (1 - abs(x))), .28, .07, 'Head', LEAF, bend=(x * .3, 0, -.3), u=6, n=4, up=(1, 0, 0))
    for k, (b, z0) in enumerate((('Mane1', 10.2), ('Mane2', 9.3))):
        for x in (-.6, 0, .6): M.leaf((x * .5, .7, z0 + .5), (x * 1.6, 1.5, z0 - 1.8), .38, .08, b, MOSS, bend=(0, .3, -.2), u=6, n=4, up=(1, 0, 0))
    # chóp đuôi: túm lá
    for k, ang in enumerate((-.5, 0, .5)): M.leaf(tail[10], tail[10] + np.array([math.cos(math.atan2(tail[10][1], tail[10][0]) + ang) * .9, math.sin(math.atan2(tail[10][1], tail[10][0]) + ang) * .9, .9]), .2, .05, 'Tail10', LEAF, u=6, n=4, up=(0, 0, 1), ink_ok=False)

TTD_META = dict(kind='TreTramDot', height=13.9, radius=4.3, eyes=[('Head', (-.55, -1.58, 12.0), .66), ('Head', (.55, -1.58, 12.0), .66)],
                anchors=dict(Head=('Head', (0, -1.6, 11.9)), Center=('Spine3', (0, 0, 5.8)), Mouth=('Head', (0, -1.6, 11.3)), Foot=('Root', (0, 0, 0))))
SPECS = dict(MangTinh=(MT_BONES, mangtinh, MT_META, .05), CuMoc=(CM_BONES, cumoc, CM_META, .05), TreGay=(TG_BONES, tregay, TG_META, .06), TreTramDot=(TTD_BONES, treTramDot, TTD_META, .11))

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
