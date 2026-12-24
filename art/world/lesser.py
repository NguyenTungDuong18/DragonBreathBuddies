"""Nâng cấp các mesh công trình có sẵn, giữ nguyên tên, cỡ bao và gốc tọa độ (fit_to ép về hộp bao cũ)."""
import arch
from arch import *
import build_world as bw

OLD = {  # hộp bao cũ (lo, hi) đo từ bản gốc
    'GateTop': ((-36.6, 17.1, -11.3), (36.6, 57.0, 11.3)), 'Shrine': ((-11.7, 2.7, -12.0), (11.7, 27.4, 12.0)), 'NestRoof': ((-12.8, -.5, -8.4), (12.8, 8.1, 8.4)), 'Tower': ((-6.0, 0, -6.0), (6.0, 28.0, 6.0)),
    'RaftRoof': ((-8.0, -.4, -9.0), (8.0, 7.4, 9.0)), 'Stele': ((-5.5, -.7, -6.1), (5.6, 16.0, 10.1)), 'StairDragon': ((-2.9, -3.0, -3.2), (2.8, 8.9, 16.0)), 'Brazier': ((-2.2, .5, -2.3), (2.2, 4.3, 2.4)),
    'TreeA': ((-4.6, -1.9, -5.2), (5.3, 4.9, 4.6)), 'TreeB': ((-5.1, -1.3, -3.4), (6.3, 10.1, 3.5)), 'Banyan': ((-17.3, -1.5, -16.8), (18.5, 24.6, 16.5)), 'Junk': ((-5.3, -.6, -17.1), (5.3, 29.0, 17.4)),
}
def fit_to(m, key):
    lo, hi = OLD[key]; V = np.array(m.V); a, b = V.min(0), V.max(0); k = (np.array(hi) - np.array(lo)) / np.maximum(b - a, 1e-6)
    m.V = [(v - a) * k + np.array(lo) for v in m.V]; return m

def gate_top():
    """Mái Tam quan: hai tầng giữa, hai mái bên, lưỡng long chầu nguyệt, trụ biểu búp sen. Gốc tại mặt bệ"""
    arch.set_lod(0); m = M()
    roof(m, 41, 18, 6.2, 13, y0=29.0, curl=1.1, colw=3.6, rows=3, seed=1)
    roof(m, 30, 14.5, 7, 7, y0=40.6, curl=1.15, colw=3.4, rows=3, seed=2, orn=True, dragon_r=.8)
    for s in (-1, 1):
        k = M(); roof(k, 20, 15, 5.2, 4, y0=0, curl=1.0, colw=3.6, rows=2, seed=3 + s); m.join(k, t=(s * 23.5, 17.6, 0))
        lathe_open(m, [(1.5, 24.2), (1.2, 27.2)], 8, STONE[1], (s * 34.4, 0, 0), caps=False)
        m.lathe([(1.2, 27.2), (2.3, 28.4), (1.7, 29.6), (2.0, 30), (.2, 33)], 8, lambda i, j: PINK[i % 3] if i < 2 else GILT, c=(s * 34.4, 0, 0))   # búp sen trụ biểu
        for z in (-1, 1): m.blade((s * 14.6, 26, z * 6.2), (s * 9.5, 28.8, z * 6.4), 1.2, .3, [GILT, GILTD], side=(0, 1, 0), bend=(0, -.6, 0), n=3)
        for q in range(3): m.blade((s * 8, 47.2, 0), (s * (8 + q * .6), 53.4 - q * 1.2, 0), .5, .3, [GILTD, GILT], n=2) if False else None
    m.lathe([(.1, 49.4), (1.6, 50.4), (2.0, 51.8), (1.6, 53.2), (.1, 54.2)], 10, RED[0]); m.blade((0, 53.4, 0), (0, 57, 0), 1, .5, [RED[1], RED[0], GILT], n=3)
    return fit_to(finish(m, 0, 0, 1, 0, tone=True), 'GateTop')
def shrine():
    """Chùa Một Cột: đấu sen đỡ sàn, mái đao, đôi rồng nhỏ trên nóc. Gốc tại mặt sân giữa hồ"""
    arch.set_lod(0); m = M()
    m.lathe([(2.2, 2.7), (2.6, 3.6), (2.0, 4.6)], 10, lambda i, j: STONE[1 + j % 2], c=(0, 0, 0))
    for i in range(8):
        a = i / 8 * 2 * math.pi + math.pi / 8; o = V3(math.sin(a), 0, math.cos(a))
        m.tube(curve([o * 1.6 + V3(0, 3.8, 0), o * 3.2 + V3(0, 6.4, 0), o * 6.2 + V3(0, 9.4, 0)], 5), .46, lambda i, j: WOOD[1] if j % 2 else WOOD[2], 5)
        m.blade(o * 2.2 + V3(0, 3, 0), o * 5.4 + V3(0, 6.6, 0), 1.4, .3, [PINK[2], PINK[1], PINK[0]], side=np.cross(o, (0, 1, 0)), bend=V3(0, -.8, 0) + o * .9, n=3)
        m.blade(o * 1.4 + V3(0, 3.6, 0), o * 4.0 + V3(0, 6.4, 0), 1.0, .22, [PINK[1], PINK[0]], side=np.cross(o, (0, 1, 0)), bend=V3(0, -.5, 0) + o * .5, n=2)
    for i in range(8):                                                       # sàn gỗ, lan can chấn song quanh miếu
        a0, a1 = i / 8 * 2 * math.pi, (i + 1) / 8 * 2 * math.pi
        face(m, [V3(math.sin(a0) * 8.8, 16.6, math.cos(a0) * 8.8), V3(math.sin(a1) * 8.8, 16.6, math.cos(a1) * 8.8), V3(0, 16.6, 0)], WOOD[0], (0, 1, 0))
        face(m, [V3(math.sin(a0) * 8.8, 15.4, math.cos(a0) * 8.8), V3(math.sin(a1) * 8.8, 15.4, math.cos(a1) * 8.8), V3(math.sin(a1) * 8.8, 16.6, math.cos(a1) * 8.8), V3(math.sin(a0) * 8.8, 16.6, math.cos(a0) * 8.8)], WOOD[2], V3(math.sin((a0 + a1) / 2), 0, math.cos((a0 + a1) / 2)))
        for q in range(2): a = a0 + (a1 - a0) * q / 2; m.tube([V3(math.sin(a) * 8.6, 16.6, math.cos(a) * 8.6), V3(math.sin(a) * 8.6, 18.2, math.cos(a) * 8.6)], [.2, .16], RED[1], 4)
    m.tube([V3(math.sin(i / 16 * 6.2832) * 8.6, 18.2, math.cos(i / 16 * 6.2832) * 8.6) for i in range(17)], .2, RED[0], 4)
    for sx in (-1, 1):
        for sz in (-1, 1): column(m, sx * 6.4, sz * 6.4, 16.6, 6.0, .6, 6)
    door(m, (0, 16.6, 6.5), (1, 0, 0), (0, 0, 1), 4.8, 5.0, 2, RED)
    block(m, (0, 16.6, 0), (12.4, 5.6, 12.4), lambda f, j: LIME[1] if f != 't' else LIME[0], 0, 1) if False else None
    roof(m, 18.5, 18.5, 6.4, 2.6, y0=22.6 - 0.0, curl=1.15, colw=2.4, rows=4, seed=4, orn=True, dragon_r=.55)
    m.lathe([(.1, 25.0), (1, 25.8), (1, 26.6), (.1, 27.4)], 8, RED[0]) if False else None
    return fit_to(finish(m, 0, 0, 2, 0), 'Shrine')
def nest_roof():
    arch.set_lod(0); m = M(); roof(m, 20.5, 12.5, 6, 5.4, y0=0, curl=1.15, colw=2.6, rows=3, seed=1, orn=False); return fit_to(finish(m, 0, 0, 3, 0), 'NestRoof')
def tower():
    """Tháp năm tầng nhỏ: đế bát giác, thân gạch, mái chồng, chóp sen vàng"""
    arch.set_lod(0); m = M()
    m.lathe([(5.8, 0), (5.8, 1.0), (5.0, 1.4), (4.6, 1.8)], 8, lambda i, j: STONE[1 + j % 2], phase=.5); y = 1.8
    for i in range(5):
        w = 6.4 - i * .98; h = 3.9 - i * .3
        brick_block_ = lambda: None
        block(m, (0, y, 0), (w, h, w), lambda f, j, i=i: [CREAM, CREAMD][i % 2] if f != 't' else STONE[0], 0, 1)
        for sx in (-1, 1):
            for sz in (-1, 1): column(m, sx * (w / 2 - .1), sz * (w / 2 - .1), y, h, .26, 5)
        block(m, (0, y + h * .1, 0), (w * .34, h * .62, w + .1), BRZ, 0, 1); block(m, (0, y + h * .1, 0), (w + .1, h * .62, w * .34), BRZ, 0, 1)
        ya, _ = roof(m, w * 1.62, w * 1.62, 1.5, 0, y0=y + h - .1, curl=.9, colw=2.4, rows=2, seed=i, ridge=False); y = ya + .3
    m.lathe([(.6, y), (.9, y + .8), (.5, y + 1.6), (.8, y + 2.2), (.3, y + 3.4), (.05, y + 5.0)], 6, lambda i, j: GILT if i % 2 else GILTD)
    return fit_to(finish(m, 1.6, .35, 4, 0), 'Tower')
def raft_roof():
    arch.set_lod(0); m = M(); r = M(); saddle_roof(r, 12.6, 12.4, 4.4, 0.6, 1.2, THATCH, 3, 1.2, 1.9, 2, light=True)
    m.join(r, rotY(math.pi / 2))
    return fit_to(finish(m, 0, 0, 5, 0, tone=True), 'RaftRoof')
def junk():
    m = bw.junk()
    # tô lại thân thuyền: ván so le và đai thân; thêm mũi thuyền vẽ mắt, bánh lái, cột phụ
    for z in (-14.6, -10.4, -6.0, -1.5, 3.0, 7.6, 12.0): m.tube([V3(-5.3, 3.2, z), V3(-5.5, 1.0, z + .2)], .0, WOOD[2], 3) if False else None
    m.tube(curve([V3(0, 1.0, 17.0), V3(0, -.4, 17.6), V3(0, -1.6, 17.8)], 3), [.35, .5, .6], WOOD[2], 4); m.blade((0, -1.4, 17.4), (0, 3.2, 19.2), 1.4, .3, [WOOD[2], WOOD[1]], side=(1, 0, 0), n=2)
    for s in (-1, 1): m.blade((s * 4.4, 3.2, -14.8), (s * 4.5, 4.8, -17.0), .5, .2, [GILT, GILTD], n=2, side=(0, 0, 1))
    return m
def stele():
    """Bia rùa: rùa đá có mai chia ô lục giác, đầu rồng ngẩng, bia khắc có diềm lưỡng long chầu nguyệt"""
    arch.set_lod(0); m = M(); g = [(168, 196, 186), (126, 160, 156), (84, 116, 122)]
    m.blob((0, 1.9, 0), (4.4, 2.6, 5.6), g, 3, .05, 12, 6); m.lathe([(4.6, .9), (4.9, 1.5), (4.4, 2)], 14, g[2], k=(1, 1, 1.25))
    for i in range(7):                                                      # ô mai rùa
        a = i / 7 * 6.283 if i else 0; r = 2.5 if i else 0
        m.blob((math.sin(a) * r, 3.9 - r * .04, math.cos(a) * r * 1.2), (1.35, .45, 1.55), (g[0], g[0], g[1]), i, .03, 6, 2)
    m.tube([(0, 2, 4.6), (0, 2.9, 6.4), (0, 3.7, 7.6)], [1.5, 1.2, 1.5], lambda i, j: g[0], 8); m.blob((0, 3.9, 8.3), (1.7, 1.4, 1.9), g, 5, .04, 8, 4)
    for a in (-1, 1):
        m.blob((a * 1.2, 4.3, 9.1), .42, ((30, 30, 40),) * 3, 1, 0, 5, 2); m.blade((a * .7, 4.8, 8.6), (a * 2.0, 6.6, 6.0), .6, .3, [g[2], g[1]], bend=(a * .3, .4, 0), n=3)   # sừng nhỏ
        m.tube(curve([(a * .8, 3.0, 9.4), (a * 2.4, 2.4, 9.6), (a * 3.2, 1.6, 8.4)], 5), lambda t: .22 * (1 - t) + .04, GILT, 3)                                       # râu
        for z in (-3.6, 3.6): m.blob((a * 4.2, .9, z), (1.5, 1, 1.9), g, z + a, .05, 7, 2)
    m.box((0, 9.0, 0), (6.8, 9.6, 1.6), STONE[1]); m.box((0, 8.8, .12), (5.8, 8.2, 1.6), STONE[0])
    for i in range(5): m.box((0, 5.6 + i * 1.4 + 1.2, .95), (4.0 - (i % 2) * .8, .12, .2), STONE[2])                    # dòng chữ khắc giả
    P = [(math.cos(a) * 3.5, 13.8 + math.sin(a) * 2.8) for a in np.linspace(0, math.pi, 11)]; m.plate(P, 1.7, STONE[0], STONE[2], o=(0, 0, -.85)); m.add([(-3.5, 13.8, -.86), (3.5, 13.8, -.86), (0, 16.6, -.86)], [(0, 1, 2), (2, 1, 0)], STONE[2], False)
    m.lathe([(.9, -.2), (1.1, .1), (.9, .3)], 10, GILT, c=(0, 14.9, .9))
    for s in (-1, 1): m.tube(curve([(s * 3.0, 14.0, .9), (s * 2.0, 15.2, 1.0), (s * 1.0, 14.6, 1.0)], 6), lambda t: .4 * (1 - t) + .1, GILT, 4)       # hai rồng chầu mặt nguyệt
    return fit_to(finish(m, 1.4, .2, 6, 0), 'Stele')
def stair_dragon():
    arch.set_lod(0); P = []
    for i in range(25):
        t = i / 24; z = -3 + 14.6 * t; y = 5.6 - 4.6 * max(0, min(1, (z - .2) / 8.6)) + .75 * math.sin(t * 6.3 * 2.6) * (1 - .3 * t); P.append((.3 * math.sin(t * 9), y, z))
    P += [(0, 2.7, 12.6), (0, 4.1, 12.8), (0, 5, 13.6)]; m = M()
    m.box((0, 1.4, 4), (1.9, 2.2, 15), STONE[1], rotX(.47)); m.box((0, -.2, 12.6), (2.6, 1.8, 3.4), STONE[2])
    dragon(m, curve(P, 52), .95, cols=STONE, crest=[JADE[0], JADE[1], JADE[2]], n=8)
    return fit_to(finish(m, 0, 0, 7, 0), 'StairDragon')
def brazier():
    arch.set_lod(0); m = M()
    lathe_open(m, [(2.0, .5), (1.0, 1.4), (.8, 2.0), (1.5, 2.7), (2.2, 3.5), (2.3, 4.1), (1.8, 3.9)], 8, lambda i, j: [BRZ, GILTD, GILTD, GILT, (255, 224, 140), BRZ][min(5, i)])
    for i in range(3):
        a = i / 3 * 6.2832; o = V3(math.sin(a), 0, math.cos(a)); m.tube(curve([o * 1.4 + V3(0, 1.0, 0), o * 2.2 + V3(0, .7, 0), o * 2.4 + V3(0, .5, 0)], 3), [.3, .28, .36], GILTD, 4)
    return fit_to(finish(m, 0, 0, 8, 0, tone=False), 'Brazier')
def tree_a():
    arch.set_lod(0); m = M(); K = [(180, 232, 112), (110, 190, 96), (58, 138, 90)]
    for i, (p, r) in enumerate((((0, 1.8, 0), (4, 3.4, 4)), ((3, .7, 1.5), (2.8, 2.4, 2.8)), ((-2.7, .6, 1.2), (2.5, 2.1, 2.5)), ((.4, .5, -2.8), (2.6, 2.3, 2.4)))): m.blob(p, r, K, i, .16, 6, 3)
    return fit_to(finish(m, 0, 0, 9, 0, tone=False), 'TreeA')
def tree_b():
    arch.set_lod(0); m = M(); K = [(170, 226, 108), (96, 176, 92), (52, 128, 86)]
    m.tube(curve([(0, -1, 0), (1, 2.4, .2), (.2, 5, 0), (1.8, 8, -.3)], 5), [.9, .76, .6, .48, .3], lambda i, j: WOOD[1] if (i + j) % 2 else WOOD[2], 5)
    for p, r, s in (((1.8, 8.8, -.3), (3.8, 1.6, 3.4), 1), ((-2.4, 6.0, .6), (3.0, 1.3, 2.7), 2), ((4.2, 5.8, .4), (2.6, 1.2, 2.4), 3)): m.blob(p, r, K, s, .12, 7, 3)
    m.tube([(.4, 4.4, 0), (-2.2, 5.6, .5)], [.4, .2], WOOD[2], 4); m.tube([(.8, 4.6, 0), (3.8, 5.4, .4)], [.4, .2], WOOD[2], 4)
    return fit_to(finish(m, 0, 0, 10, 0, tone=False), 'TreeB')
def banyan():
    arch.set_lod(0); m = M(); K = [(150, 214, 96), (88, 168, 86), (46, 118, 80)]; Wd = lambda i, j: WOOD[1] if (i + j) % 2 else (128, 80, 56)
    m.tube(curve([(0, -1, 0), (.6, 5, .4), (-.6, 10, 0), (0, 15, 0)], 8), [3.6, 2.8, 2.3, 2.2, 2.0, 1.8, 1.4, .8], Wd, 8)
    for i in range(7):
        a = i / 7 * 6.283; r = 3 + 1.4 * rnd(i, 1); m.tube(curve([(math.sin(a) * r * 1.4, -1, math.cos(a) * r * 1.4), (math.sin(a) * r * .8, 3, math.cos(a) * r * .8), (math.sin(a + .5) * 1.4, 9, math.cos(a + .5) * 1.4)], 4), [1.0, .7, .5, .3], Wd, 5)
    for i in range(6):
        a = i / 6 * 6.283 + .3; e = V3(math.sin(a) * 11.5, 14.5 + 2 * rnd(i, 2), math.cos(a) * 11.5); m.tube(curve([(0, 9, 0), e * V3(.5, .86, .5), e], 4), [1.2, .8, .5, .3], Wd, 5)
        m.blob(e + V3(0, 1.6, 0), (6.6 + rnd(i, 3) * 1.6, 3.8, 6.4), K, i, .13, 8, 4); m.blob(e + V3(math.sin(a) * 3.6, -.6, math.cos(a) * 3.6), (3.4, 2.0, 3.2), K, i + 30, .13, 6, 3)
        for k in range(3): p = e * V3(.9 - k * .16, 1, .9 - k * .16) + V3(0, -1.0, 0); m.tube([p, V3(p[0], 1 + 8 * rnd(i, k), p[2])], [.22, .1], WOOD[1], 3)     # rễ phụ rủ
    m.blob((0, 20, 0), (9, 4.8, 8.6), K, 20, .12, 9, 4)
    return fit_to(finish(m, 0, 0, 11, 0, tone=False), 'Banyan')

JOBS = {
    'WorldGateTop': (gate_top, {}), 'WorldShrine': (shrine, {}), 'WorldNestRoof': (nest_roof, {}), 'WorldTower': (tower, {}), 'WorldRaftRoof': (raft_roof, {}), 'WorldJunk': (junk, {}),
    'WorldStele': (stele, {'outline': .1}), 'WorldStairDragon': (stair_dragon, {'outline': .09}), 'WorldBrazier': (brazier, {}), 'WorldTreeA': (tree_a, {}), 'WorldTreeB': (tree_b, {}), 'WorldBanyan': (banyan, {}),
}
