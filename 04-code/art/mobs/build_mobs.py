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

def tipped(p, base, tip, at, dark=NIGHT):
    """tô mảnh theo pal p, phần ngọn (từ tỉ lệ at tới đầu tip) nhuốm tím ác mộng: dấu hiệu chung của cả bầy"""
    base, tip = np.asarray(base, float), np.asarray(tip, float); d = tip - base; L = d @ d
    return paint([(lambda c: (c - base) @ d / L > at, dark)], p)
def brows(c):
    """hai xương lông mày: cau lại khi gồng, giãn ra thành mặt hiền khi được thanh tẩy"""
    return [('BrowL', 'Head', (-c[0], c[1], c[2])), ('BrowR', 'Head', c)]
def brow(M, sx, inner, outer, w, p=NIGHT, thick=.12):
    """lông mày xếch: gốc ở giữa thấp, ngọn ra ngoài cao, che bớt nửa trên con mắt nên nhìn là thấy hung"""
    f = lambda q: (sx * q[0], q[1], q[2]); M.leaf(f(inner), f(outer), w, thick, 'Brow' + 'LR'[sx > 0], p, u=6, n=5, up=(0, 0, 1), ink_ok=False)

# ---------------------------------------------------------------------------------------------- Măng Tinh
BAMBOO = pal('EEF2AC', 'BFD468', '6F9040'); SHOOT = pal('FBF1C4', 'E0CB86', '9A8447'); TIP = pal('9CCB58', '5E9A3C', '2F5F2F')
SHEATH = pal('D9A05A', 'A86C36', '633D25'); ROOT = pal('C99A63', '93663B', '58391F'); CREAM = pal('FFF6D0', 'F0DCA0', 'C8A870')
MT_BONES = [('Root', None, (0, 0, .55)), ('Belly', 'Root', (0, 0, .85)), ('Chest', 'Belly', (0, 0, 1.35)), ('Head', 'Chest', (0, 0, 1.8)), ('Tip', 'Head', (0, -.02, 2.65)),
            ('Sheath1', 'Belly', (0, 0, .9)), ('Sheath2', 'Chest', (0, 0, 1.4)), ('Sheath3', 'Head', (0, 0, 2.0)),
            ('LegFL', 'Root', (-.55, -.45, .62)), ('LegFR', 'Root', (.55, -.45, .62)), ('LegBL', 'Root', (-.5, .5, .62)), ('LegBR', 'Root', (.5, .5, .62)),
            ('ArmL', 'Chest', (-1.0, -.35, 1.3)), ('ArmR', 'Chest', (1.0, -.35, 1.3))] + brows((.46, -.95, 2.07))

def mangtinh(M):
    zs = np.array([.42, .58, .85, 1.2, 1.6, 2.0, 2.4, 2.75, 3.05, 3.3]); rs = np.array([.5, .86, 1.12, 1.2, 1.13, .97, .74, .5, .27, 0])
    pts = np.stack([np.zeros(len(zs)), np.zeros(len(zs)), zs], 1)
    face = lambda x, z: -.94 * math.sqrt(max(np.interp(z, zs, rs) ** 2 - x * x, 0))  # y của mặt trước thân tại (x, z)
    body = paint([(lambda c: c[:, 2] > 2.55, TIP), (lambda c: c[:, 2] > 2.2, BAMBOO)], SHOOT)
    M.tube(pts, np.stack([rs, rs * .94], 1), ('hat', (0, 0, 1), [('Root', .5), ('Belly', .85), ('Chest', 1.35), ('Head', 1.8), ('Tip', 2.75)]), SHOOT, u=14, colorfn=body, caps=(True, False))
    # bẹ măng ôm thân, mũi chĩa LÊN và loe ra như gai: bóng dáng búp măng, đứng xa vẫn nhận ra
    for bone, z, R, n, w, h, out, span in (('Sheath1', .62, 1.12, 7, .52, .95, .3, 128), ('Sheath2', 1.25, 1.18, 6, .52, 1.0, .32, 112), ('Sheath3', 1.92, .98, 5, .42, .95, .2, 118)):
        for a in np.radians(np.linspace(-span, span, n)):
            d = np.array([np.sin(a), .94 * np.cos(a), 0]); base = d * R + [0, 0, z]; tip = d * (R * (.98 if bone == 'Sheath1' else .76)) + [0, 0, z + h]
            M.leaf(base, tip, w, .13, bone, SHEATH, bend=d * out, u=6, n=5, colorfn=tipped(SHEATH, base, tip, .66), up=(np.cos(a), -np.sin(a), 0))
    # mặt to: mắt xếch, miệng cười toe nhe nanh lệch
    for sx in (-1, 1):
        M.ellipsoid((sx * .42, face(.42, 1.8) + .06, 1.8), (.32, .16, .28), 'Head', SOCKET, u=10, v=6, ink_ok=False)
        brow(M, sx, (.06, face(.1, 1.9) - .1, 1.84), (.86, face(.8, 2.2) - .06, 2.3), .15)
    mx = np.linspace(-.46, .46, 7); mz = 1.3 + .7 * mx ** 2
    M.tube([(x, face(x, z) - .0, z) for x, z in zip(mx, mz)], [0, .09, .13, .15, .13, .09, 0], 'Head', SOCKET, u=6, ink_ok=False, flat=(1, .8))
    for x, ln in ((-.24, .2), (.27, .13)): M.tube([(x, face(x, 1.4) - .08, 1.44), (x, face(x, 1.3) - .14, 1.44 - ln)], [.085, 0], 'Head', CREAM, u=5, ink_ok=False)
    # chân rễ ngắn, tay rễ có nắm đấm lá
    for b, sx, sy in (('LegFL', -1, -1), ('LegFR', 1, -1), ('LegBL', -1, 1), ('LegBR', 1, 1)):
        h = np.array([sx * .55, sy * .48, .66])
        M.tube([h, h + [sx * .06, sy * .05, -.32], h + [sx * .12, sy * .1, -.62]], [.32, .26, .34], b, ROOT, u=8, caps=(False, True))
        for a in (-1, 0, 1): M.tube([h + [sx * .12 + a * .16, sy * .1 - .18, -.5], h + [sx * .12 + a * .24, sy * .1 - .48, -.6]], [.12, 0], b, CREAM, u=5, ink_ok=False)
    for b, sx in (('ArmL', -1), ('ArmR', 1)):
        s0 = np.array([sx * .98, -.35, 1.32]); e = s0 + [sx * .42, -.28, -.22]
        M.tube([s0 - [sx * .1, 0, 0], e], [.19, .17], b, ROOT, u=7, caps=(False, False)); M.ellipsoid(e + [sx * .1, -.08, -.04], (.27, .27, .25), b, SHEATH, u=8, v=5)
        for a in (-1, 0, 1): M.tube([e + [sx * .12 + a * .12, -.26, -.08], e + [sx * .16 + a * .18, -.5, -.2]], [.08, 0], b, NIGHT, u=5, ink_ok=False)
    for sx in (-1, 1): M.leaf((0, 0, 3.12), (sx * .62, -.05, 3.62), .2, .06, 'Tip', TIP, bend=(sx * .2, 0, -.22), u=6, n=5, up=(0, -1, 0))

MT_META = dict(kind='MangTinh', height=3.5, radius=1.3, eyes=[('Head', (-.41, -.85, 1.77), .43), ('Head', (.41, -.85, 1.77), .43)],
               anchors=dict(Head=('Head', (0, -.4, 2.3)), Center=('Belly', (0, 0, 1.4)), Mouth=('Head', (0, -1.1, 1.35)), Foot=('Root', (0, 0, 0))))

# ---------------------------------------------------------------------------------------------- Cú Mộc
WOOD = pal('E3B574', 'BC8444', '7B5129'); WOOD2 = pal('B98548', '875A2E', '553619'); PALE = pal('FBEBC0', 'E3C88C', 'A58554'); LEAF = pal('B7DB62', '6EA843', '36672F')
BEAK = pal('FFCF62', 'E0952F', '8C5418'); CLAW = pal('F0DCA8', 'CDB076', '8B7544'); DRUM = [pal('FFE9A8', 'F0C667', 'B07F30'), pal('7A5230', '553720', '2E1B10')]
CM_BONES = [('Root', None, (0, 0, 2.0)), ('Body', 'Root', (0, 0, 2.0)), ('Head', 'Body', (0, -.25, 2.6)), ('EarL', 'Head', (-.6, -.4, 3.5)), ('EarR', 'Head', (.6, -.4, 3.5)), ('Beak', 'Head', (0, -1.25, 2.85)),
            ('WingL1', 'Body', (-.6, .1, 2.35)), ('WingL2', 'WingL1', (-1.6, .15, 2.55)), ('WingL3', 'WingL2', (-2.4, .2, 2.6)),
            ('WingR1', 'Body', (.6, .1, 2.35)), ('WingR2', 'WingR1', (1.6, .15, 2.55)), ('WingR3', 'WingR2', (2.4, .2, 2.6)),
            ('Tail1', 'Body', (0, .7, 1.75)), ('Tail2', 'Tail1', (0, 1.4, 1.6)), ('FootL', 'Body', (-.38, -.1, 1.35)), ('FootR', 'Body', (.38, -.1, 1.35))] + brows((.57, -1.29, 3.37))

def cumoc(M):
    grain = stripes((0, 0, 1), .42, .3, WOOD2, WOOD)
    M.ellipsoid((0, .1, 1.95), (.86, .8, .98), ('hat', (0, 0, 1), [('Body', 2.1), ('Head', 2.8)]), WOOD, u=12, v=7, colorfn=grain)
    M.ellipsoid((0, -.25, 3.0), (1.06, .88, .88), 'Head', WOOD, u=14, v=8, colorfn=grain)
    # yếm lá xếp vảy ở ngực
    for z, xs in ((2.12, (-.42, 0, .42)), (1.72, (-.24, .24))):
        for x in xs: M.leaf((x, -.58, z + .3), (x * 1.05, -.76, z - .4), .28, .09, 'Body', LEAF, bend=(0, .16, 0), u=6, n=4, up=(1, 0, 0), ink_ok=False)
    # mặt đĩa như mặt trống đồng nhỏ: vành gỗ dày, mặt vàng có vòng đồng tâm
    def drum(cen, fn, tone, col):
        d = np.hypot(cen[:, 0], cen[:, 2] - 3.0); ring = ((d > .42) & (d < .56)); return np.where(ring[:, None], np.stack([DRUM[0][min(t + 1, 2)] for t in tone]), col)
    M.tube([(0, -.85, 3.0), (0, -1.12, 3.0)], [1.0, .95], 'Head', DRUM[1], u=18, caps=(False, True))
    M.tube([(0, -1.13, 3.0), (0, -1.18, 3.0), (0, -1.2, 3.0), (0, -1.21, 3.0)], [.82, .56, .42, 0], 'Head', DRUM[0], u=18, colorfn=drum, caps=(False, False), ink_ok=False)
    for sx in (-1, 1):
        M.ellipsoid((sx * .38, -1.2, 3.0), (.33, .1, .33), 'Head', SOCKET, u=10, v=6, ink_ok=False)
        brow(M, sx, (.02, -1.42, 3.02), (1.12, -1.16, 3.72), .2, DRUM[1], .16)
        ear = [(sx * .55, -.45, 3.5), (sx * 1.05, -.3, 4.35)]; M.leaf(*ear, .27, .1, 'Ear' + 'LR'[sx > 0], LEAF, bend=(sx * .22, .1, -.1), u=6, n=5, up=(1, 0, 0), colorfn=tipped(LEAF, *ear, .7))
    M.tube([(0, -1.18, 2.95), (0, -1.5, 2.86), (0, -1.6, 2.52)], [.21, .16, 0], 'Beak', BEAK, u=7, caps=(False, False))
    # cánh: ống gỗ thon + lông ván xòe dần ra ngoài như ngón tay, ngọn lông tím; lá phủ mép trước
    for sx, L in ((-1, 'L'), (1, 'R')):
        wb = ('hat', (sx, 0, 0), [('Wing' + L + '1', .6), ('Wing' + L + '2', 1.6), ('Wing' + L + '3', 2.4)])
        M.tube([(sx * .5, .1, 2.35), (sx * 1.6, .15, 2.55), (sx * 2.4, .2, 2.6), (sx * 2.85, .35, 2.58)], [.27, .2, .14, 0], wb, WOOD, u=7, caps=(True, False), colorfn=stripes((1, 0, 0), .5, .35, WOOD2, WOOD))
        for i in range(7):
            x = .85 + i * .31; psi = math.radians((4, 6, 9, 14, 24, 40, 60)[i]); ln = (1.3, 1.4, 1.5, 1.62, 1.75, 1.8, 1.7)[i]; b = 'Wing' + L + ('1' if i < 3 else '2' if i < 5 else '3')
            base = np.array([sx * x, .2, 2.5 - .012 * i]); tip = base + np.array([sx * math.sin(psi), math.cos(psi), -.1]) * ln
            p = (PALE, WOOD)[i % 2]; M.leaf(base, tip, .25, .08, b, p, bend=(0, 0, -.14), u=6, n=5, up=(math.cos(psi), -sx * math.sin(psi), 0), colorfn=tipped(p, base, tip, .72), plank=True)
        for i in range(4):
            base = np.array([sx * (.8 + i * .5), 0, 2.6 + .03 * i]); M.leaf(base, base + [sx * .3, .85 - .06 * i, .02], .27, .08, wb, LEAF, bend=(0, 0, .06), u=6, n=4, up=(1, 0, 0), ink_ok=False)
    for i, a in enumerate((-32, -11, 11, 32)):
        d = np.array([math.sin(math.radians(a)), 1, -.2]); d /= np.linalg.norm(d); base = np.array([0, .7, 1.75 + .02 * (i % 2)]); p = (WOOD, PALE, PALE, WOOD)[i]
        M.leaf(base, base + d * 1.5, .27, .08, ('hat', (0, 1, 0), [('Tail1', .75), ('Tail2', 1.5)]), p, u=6, n=5, up=(1, 0, 0), colorfn=tipped(p, base, base + d * 1.5, .72), plank=True)
    for sx, b in ((-1, 'FootL'), (1, 'FootR')):
        h = np.array([sx * .38, -.1, 1.35]); M.tube([h, h + [0, -.1, -.45]], [.2, .16], b, BEAK, u=6, caps=(False, True))
        for a in (-1, 0, 1): M.tube([h + [a * .08, -.1, -.4], h + [a * .2, -.42, -.5], h + [a * .26, -.55, -.82]], [.13, .11, 0], b, BEAK, u=5, ink_ok=False)

CM_META = dict(kind='CuMoc', height=4.3, radius=2.2, eyes=[('Head', (-.38, -1.27, 2.98), .5), ('Head', (.38, -1.27, 2.98), .5)],
               anchors=dict(Head=('Head', (0, -1.0, 3.0)), Center=('Body', (0, 0, 2.1)), Mouth=('Beak', (0, -1.55, 2.75)), Foot=('Root', (0, 0, 0))))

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
def _tg(sx, L): return [('Arm' + L + '1', 'Chest', (sx * .92, -.15, 5.65)), ('Arm' + L + '2', 'Arm' + L + '1', (sx * 1.55, .4, 4.0)), ('Arm' + L + '3', 'Arm' + L + '2', (sx * 1.75, -.35, 2.25))]
TG_BONES = [('Root', None, (0, .35, 3.6)), ('Spine', 'Root', (0, .35, 4.05)), ('Chest', 'Spine', (0, .15, 4.75)), ('Neck', 'Chest', (0, -.45, 5.75)), ('Head', 'Neck', (0, -.8, 6.05)), ('Crest', 'Head', (0, -.55, 7.0))] + _tg(-1, 'L') + _tg(1, 'R') + \
           [('LegL1', 'Root', (-.36, .35, 3.6)), ('LegL2', 'LegL1', (-.85, -.4, 1.95)), ('LegR1', 'Root', (.36, .35, 3.6)), ('LegR2', 'LegR1', (.85, -.4, 1.95))] + brows((.38, -1.5, 6.69))

def tregay(M):
    G = pal('D3E07A', '93B548', '4E6F2E'); N = pal('F0DFA0', 'C9A85C', '86683A'); at = {b[0]: np.array(b[2], float) for b in TG_BONES}
    def snapped(tip, d, r, bone, n=3, ln=.7):  # đầu gãy: vài mảnh vót nhọn chĩa theo hướng d
        d = unit(d); side = unit(np.cross(d, (.3, 1, .2))); oth = np.cross(d, side)
        for k in range(n):
            a = 2 * math.pi * k / n; q = tip + (side * math.cos(a) + oth * math.sin(a)) * r * .55; M.tube([q - d * .15, q + d * ln * (1, .6, .8)[k % 3]], [r * .55, 0], bone, SPLINT, u=5, ink_ok=k == 0)
    # thân: ba cây tre xiên bó chặt bằng dây tím, hai cây gãy vượt qua vai như giáo: bóng dáng lởm chởm, lưng gù
    spine = ('hat', (0, 0, 1), [('Root', 3.6), ('Spine', 4.05), ('Chest', 4.75)])
    for a, e, r in (((0, .15, 3.4), (0, -.35, 5.75), .34), ((-.28, .4, 3.65), (-.55, .0, 5.85), .26), ((.28, .4, 3.65), (.55, .0, 5.85), .26)):
        stalk(M, [a, e], [r, r * 1.1], spine, G, u=8, period=.95, nodepal=N)
    for a, e, r in (((.05, .55, 3.7), (-1.0, 1.15, 7.7), .2), ((.1, .6, 3.8), (.85, 1.05, 6.7), .17)):
        a, e = np.array(a), np.array(e); stalk(M, [a, e], [r, r], spine, G, u=6, period=.85, nodepal=N); snapped(e, e - a, r, 'Chest')
    for z, R, ax in ((3.95, (.66, .5), (0, .1, 1)), (4.9, (.82, .55), (.35, .15, 1)), (4.95, (.82, .55), (-.35, .15, 1))): M.ring((0, .3 - (z - 3.95) * .15, z), R, .1, ax, spine, VIOLET, u=14, v=5)
    M.tube([(0, -.25, 5.5), (0, -.6, 6.0)], [.24, .2], ('t', [('Neck', 0), ('Head', 1)]), VIOLET, u=7)
    # đầu: ống tre lớn chúi về trước, miệng ống vát vỡ thành vương miện dằm
    hb, ht = np.array([0, -.75, 5.85]), np.array([0, -.55, 6.95]); fy = lambda z: -.75 + (z - 5.85) * .18 - .74
    M.tube([hb, hb + (ht - hb) * .14, hb + (ht - hb) * .5, hb + (ht - hb) * .86, ht], [.62, .8, .72, .8, .7], 'Head', G, u=12, colorfn=paint([(lambda c: (c[:, 2] < 6.02) | (c[:, 2] > 6.86), N)], G))
    for k in range(7):
        a = 2 * math.pi * k / 7 + .2; q = ht + [math.cos(a) * .58, math.sin(a) * .56, -.05]; M.tube([q, q + [math.cos(a) * .12, math.sin(a) * .12, .28 + .5 * (.5 + .5 * math.sin(a))]], [.2, 0], 'Head', SPLINT, u=5, ink_ok=k % 2 == 0)
    for sx in (-1, 1):
        M.ellipsoid((sx * .32, fy(6.45) + .08, 6.45), (.26, .12, .23), 'Head', SOCKET, u=10, v=6, ink_ok=False); brow(M, sx, (.03, fy(6.5) - .1, 6.46), (.72, fy(6.8) + .16, 6.92), .13)
    zig = [(-.42, 6.12), (-.28, 6.0), (-.14, 6.14), (0, 6.0), (.14, 6.14), (.28, 6.0), (.42, 6.12)]
    M.tube([(x, fy(z) + .34 * x * x + .0, z) for x, z in zig], [.03, .075, .075, .075, .075, .075, .03], 'Head', SOCKET, u=5, ink_ok=False)
    for x, z, dx in ((-.25, .5, -.55), (.1, .55, .1), (.35, .35, .7)):
        b, e = (x, -.35, 6.95), (x + dx, z - .2, 7.75 - abs(dx) * .35); M.leaf(b, e, .22, .06, 'Crest', LEAF, bend=(dx * .4, .2, -.25), u=6, n=5, up=(1, 0, 0), colorfn=tipped(LEAF, b, e, .7))
    # tay, chân: từng đốt rời, nối nhau bằng dây ác mộng lộ ra ở khớp
    def limb(names, end, r, tk):
        J = [at[n] for n in names] + [np.array(end, float)]
        for k, n in enumerate(names):
            a, b = J[k], J[k + 1]; d = unit(b - a); barrel(M, a + d * (.05 if k == 0 else .16), b - d * (.16 if k < len(names) - 1 else 0), r[k], n, G, N, u=8, flare=1.22)
            if k: p = unit(J[k] - J[k - 1]); M.tube([J[k] - p * .32, J[k], J[k] + d * .32], [r[k] * .62] * 3, ('t', [(names[k - 1], 0), (n, 1)]), VIOLET, u=5, ink_ok=tk)
        return J
    for sx, L in ((-1, 'L'), (1, 'R')):
        arm = ['Arm' + L + c for c in '123']; whip = sx > 0  # tay phải là tay quất: bàn tay dằm to và dài hơn
        J = limb(arm, (sx * 1.72, -.5, 1.45), (.2, .19, .27 if whip else .2), True); h = J[3]
        M.ellipsoid(at[arm[0]] + [0, 0, .05], (.3, .3, .3), arm[0], N, u=7, v=4)
        for off, ln in ((-.2, 1.0), (0, 1.25), (.2, .95)):
            M.tube([h + [off * .7, 0, .1], h + [off * 1.6, -.1, -ln * .5], h + [off * 1.9, -.32, -ln * (1.1 if whip else .8)]], [.15 if whip else .12, .11, 0], arm[2], SPLINT, u=5, ink_ok=True)
        leg = ['Leg' + L + c for c in '12']; J = limb(leg, (sx * .72, .2, .32), (.22, .2), True)
        for a in (-.8, 0, .8): f = J[2]; M.tube([f + [0, 0, .12], f + [math.sin(a) * .3, -math.cos(a) * .35, -.12], f + [math.sin(a) * .62, -math.cos(a) * .72, -.3]], [.19, .15, 0], leg[1], N, u=5, ink_ok=a == 0)

TG_META = dict(kind='TreGay', height=7.8, radius=1.7, eyes=[('Head', (-.33, -1.32, 6.42), .4), ('Head', (.33, -1.32, 6.42), .4)],
               anchors=dict(Head=('Head', (0, -.9, 6.5)), Center=('Chest', (0, 0, 4.8)), Mouth=('Head', (0, -1.5, 6.05)), Foot=('Root', (0, 0, 0))))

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
    [('Head', 'Neck', (0, -.45, 11.25)), ('Mane1', 'Spine6', (0, 1.0, 9.3)), ('Mane2', 'Spine6', (0, 1.1, 9.3))]
TTD_BONES += brows((.83, -1.5, 12.6))
for sx, L in ((-1, 'L'), (1, 'R')):
    TTD_BONES += [('Arm' + L + '1', 'Spine6', (sx * 1.7, -.1, 9.0)), ('Arm' + L + '2', 'Arm' + L + '1', (sx * 2.5, -.7, 7.3)), ('Arm' + L + '3', 'Arm' + L + '2', (sx * 2.8, -1.5, 5.7))]

def treTramDot(M):
    col, tail = TTD_COL, TTD_TAIL; cb = ['Root', 'Spine1', 'Spine2', 'Spine3', 'Spine4', 'Spine5', 'Spine6', 'Neck']; tb = [f'Tail{k + 1}' for k in range(10)]
    # gò cuộn ở gốc: nối cột với đuôi
    M.ellipsoid((0, .2, 1.0), (1.8, 1.8, .85), 'Root', STALK2, u=12, v=6, colorfn=paint([(lambda c: c[:, 2] < .5, MOSS)], STALK2))
    # cột: mỗi đốt là một đoạn tre riêng, eo thon ngực nở; giữa hai đốt là keo tím kéo giãn được
    rc = [1.5, 1.28, 1.12, 1.1, 1.3, 1.62, 1.3, .84]
    for i, b in enumerate(cb):
        a, e = col[i], col[i + 1]; barrel(M, a + [0, 0, .04], e, rc[i], b, STALK2, NODE2, u=12, flare=1.14)
        if i > 0: M.tube([col[i] - (e - a) * .14, col[i] + (e - a) * .14], min(rc[i], rc[i - 1]) * .82, ('t', [(cb[i - 1], 0), (b, 1)]), VIOLET, u=8, ink_ok=False)
    for i, b in enumerate(tb):
        a, e = tail[i], tail[i + 1]; r = 1.15 - i * .085
        barrel(M, a, e, r, b, STALK2, NODE2, u=10 if i < 6 else 8)
        if i > 0: M.tube([a - (e - a) * .12, a + (e - a) * .12], r * .78, ('t', [(tb[i - 1], 0), (b, 1)]), VIOLET, u=8, ink_ok=False)
    # ngọc ác mộng khảm giữa ngực
    M.ellipsoid((0, -1.5, 8.45), (.78, .3, .78), 'Spine5', SOCKET, u=10, v=5, ink_ok=False); M.ellipsoid((0, -1.72, 8.45), (.52, .3, .55), 'Spine5', VIOLET, u=8, v=5, ink_ok=False)
    # mang lá xòe sau gáy như rắn hổ mang: thứ làm nó oai từ xa
    for k, a in enumerate(np.radians((-82, -56, -30, 0, 30, 56, 82))):
        base = np.array([math.sin(a) * .7, 1.0, 9.3 + math.cos(a) * .6]); ln = (3.2, 3.8, 4.3, 4.6, 4.3, 3.8, 3.2)[k]; tip = base + np.array([math.sin(a), .12, math.cos(a)]) * ln
        p = (LEAF, MOSS)[k % 2]; M.leaf(base, tip, .72, .12, 'Mane1', p, bend=(0, -.35, 0), u=6, n=5, up=(math.cos(a), 0, -math.sin(a)), colorfn=tipped(p, base, tip, .68))
    for x in (-.8, 0, .8): b0, e = (x * .6, 1.1, 9.3), (x * 1.5, 1.9, 6.6); M.leaf(b0, e, .5, .1, 'Mane2', MOSS, bend=(0, .3, 0), u=6, n=4, up=(1, 0, 0), colorfn=tipped(MOSS, b0, e, .7))
    for sx, L in ((-1, 'L'), (1, 'R')):
        # giáp vai có gai tre
        M.ellipsoid((sx * 1.85, -.05, 9.1), (1.05, .95, .85), 'Spine6', NODE2, u=10, v=6, colorfn=paint([(lambda c: c[:, 2] < 8.95, STALK2)], NODE2))
        for q, d in (((2.2, 0, 9.6), (1.0, 0, 1.5)), ((2.6, 0, 9.2), (1.35, 0, .7))): M.tube([(sx * q[0], q[1], q[2]), (sx * (q[0] + d[0]), q[1] + d[1], q[2] + d[2])], [.34, 0], 'Spine6', SPLINT, u=6)
        j = [np.array(b[2]) for b in TTD_BONES if b[0].startswith('Arm' + L)]
        for k in range(3):
            n = 'Arm' + L + str(k + 1); end = j[k + 1] if k < 2 else j[2] + [sx * .15, -.35, -1.0]; barrel(M, j[k], end, (.62, .6, .7)[k], n, STALK2, NODE2, u=8, flare=1.16)
            if k: d = unit(end - j[k]); M.tube([j[k] - d * .3, j[k] + d * .3], .44, n, VIOLET, u=7, ink_ok=False)
        palm = j[2] + [sx * .2, -.45, -1.25]; M.ellipsoid(palm, (.66, .6, .5), 'Arm' + L + '3', STALK2, u=8, v=5)
        for off in (-.5, 0, .5): M.tube([palm + [off, -.2, -.1], palm + [off * 1.5, -.75, -.7], palm + [off * 1.4, -.6, -1.55]], [.25, .2, 0], 'Arm' + L + '3', SPLINT, u=6)
    # đầu: mặt nạ tre, mày rậm xếch, hàm bạnh có nanh, gạc tre hai nhánh
    h = col[8]; M.ellipsoid(h + [0, .05, .75], (1.32, 1.25, 1.05), 'Head', STALK2, u=12, v=7)
    M.tube([h + [0, -.2, .4], h + [0, -1.1, .32], h + [0, -1.62, .22]], [(.62, 1.05), (.55, .95), (.36, .66)], 'Head', STALK2, u=10, caps=(False, True), up=(0, 0, 1), colorfn=paint([(lambda c: c[:, 1] < h[1] - 1.2, NODE2)], STALK2))  # mõm
    M.tube([h + [0, .2, -.35], h + [0, -.9, -.5], h + [0, -1.45, -.42]], [(.34, 1.0), (.3, .9), (.2, .6)], 'Head', NODE2, u=8, caps=(False, True), up=(0, 0, 1))  # hàm dưới
    M.tube([h + [0, -.3, -.1], h + [0, -1.6, -.12]], [(.24, .9), (.16, .55)], 'Head', SOCKET, u=8, ink_ok=False, up=(0, 0, 1))
    for x, ln in ((-.55, .52), (-.2, .3), (.2, .3), (.55, .52)): M.tube([h + [x, -1.52 + abs(x) * .5, .0], h + [x * 1.02, -1.62 + abs(x) * .5, -ln]], [.14, 0], 'Head', CREAM, u=5, ink_ok=False)
    for sx in (-1, 1):
        M.ellipsoid(h + [sx * .66, -1.0, .98], (.44, .22, .36), 'Head', SOCKET, u=10, v=6, rotation=(0, 0, sx * 22), ink_ok=False)
        brow(M, sx, (.12, h[1] - 1.42, h[2] + .95), (1.55, h[1] - .72, h[2] + 1.75), .3, NODE2, .26)
        stalk(M, [(sx * .7, -.4, 12.6), (sx * 1.7, -.3, 13.0), (sx * 2.35, -.35, 14.5)], [.32, .16], 'Head', NODE2, u=6, tip=True, period=.7, nodepal=STALK2)
        stalk(M, [(sx * 1.6, -.3, 12.95), (sx * 2.5, -.5, 13.05), (sx * 3.0, -.6, 13.6)], [.2, .1], 'Head', NODE2, u=5, tip=True, period=.6, nodepal=STALK2)
    # chóp đuôi: ngọn giáo tre
    d = unit(tail[10] - tail[9]); e = tail[10]; tip = e + d * 1.6 + [0, 0, .5]; M.leaf(e - d * .2, tip, .55, .2, 'Tail10', SPLINT, u=6, n=5, up=np.cross(d, (0, 0, 1)), colorfn=tipped(SPLINT, e, tip, .5))

TTD_META = dict(kind='TreTramDot', height=14.2, radius=4.3, eyes=[('Head', (-.66, -1.5, 12.2), .62), ('Head', (.66, -1.5, 12.2), .62)],
                anchors=dict(Head=('Head', (0, -1.6, 11.9)), Center=('Spine3', (0, 0, 5.8)), Mouth=('Head', (0, -2.0, 11.2)), Foot=('Root', (0, 0, 0))))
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
        ob = K.blender_object(body, kind, mats[0], col, bones); oi = K.blender_object(hull, kind + 'Ink', mats[1], col, bones, (1, 1, 1))  # viền để trắng: MobAnimator tô mực qua Color, lúc thanh tẩy đổi thành bóng tím
        for o in (ob, oi): o.parent = arm
        K.export('Mob' + kind, bones, ob, oi, meta)
if __name__ == '__main__': main(sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else [])
