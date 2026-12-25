"""Dựng mesh rừng tre -> src/shared/MeshData/Bam*.luau.  Chạy: blender -b --python art/bamboo/build_bamboo.py -- [Tên ...]
Dùng bộ dựng của art/world/kit.py (ba tông phẳng). Gốc ở chân vật, mặt trước -Z, 1 đơn vị = 1 stud."""
import sys, os, math
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'world'))
from kit import *

YOUNG = [(214, 238, 130), (160, 212, 88), (112, 170, 72)]      # tre non, măng
OLD = [(132, 182, 104), (92, 142, 92), (58, 104, 86)]           # tre già
DEAD = [(214, 196, 132), (170, 150, 98), (122, 104, 72)]        # tre khô gãy
STONE = [(214, 220, 214), (166, 178, 178), (116, 128, 140)]
MOSS = [(156, 206, 112), (108, 162, 96), (72, 122, 86)]
WOOD = [(214, 164, 106), (158, 102, 64), (104, 66, 46)]
BARK = [(150, 108, 78), (112, 76, 58), (76, 52, 44)]
PURPLE = [(226, 190, 255), (166, 112, 232), (98, 62, 168)]
INK = (36, 28, 44); CREAM = (255, 238, 204); GILT = (255, 200, 88); RED = (214, 72, 60)

def ring(m, p, r, h, col, up=(0, 1, 0)):
    """đốt tre: vòng nhỏ gồ nhẹ quanh thân"""
    m.lathe([(r + .14, -h / 2), (r + .14, h / 2)], 6, col, c=p)

def stalk(m, x, z, h, r0, r1, lean, cols, node=3.2, seed=0):
    top = (x + lean[0], h, z + lean[1])
    P = curve([(x, -.4, z), (x + lean[0] * .3, h * .5, z + lean[1] * .3), top], 6)
    m.tube(P, [r0, r0 * .96, (r0 + r1) / 2, r1 * 1.05, r1, r1 * .6], lambda i, j: cols[(i + j) % 2], 5)
    y = node
    while y < h - 1:
        t = y / h
        i = min(len(P) - 2, int(t * (len(P) - 1))); f = t * (len(P) - 1) - i; c = lerp(P[i], P[i + 1], f)
        m.lathe([(r0 + (r1 - r0) * t + .13, -.13), (r0 + (r1 - r0) * t + .13, .13)], 5, cols[2], c=c)
        y += node * (.8 + .4 * rnd(seed, y))
    return top

def bam_shoot():
    m = M()
    for i in range(7):
        a = rnd(i, 1) * 6.283; d = 1 + 2.2 * rnd(i, 2); x, z = math.sin(a) * d * (i > 0), math.cos(a) * d * (i > 0); h = 2.6 + 2.8 * rnd(i, 3) if i else 5.6
        P = curve([(x, -.3, z), (x + .15, h * .5, z), (x + .3 + .2 * rnd(i, 4), h, z + .1)], 5)
        m.tube(P, [.62, .6, .46, .28, .06], lambda k, j: YOUNG[0] if k > 2 else YOUNG[1] if (k + j) % 2 else YOUNG[2], 6)
        m.tube(curve([P[-2], P[-1]], 2), [.3, .06], (168, 120, 70), 5)
        for k in range(1, 4): c = P[k]; m.lathe([(.66 - k * .1, -.07), (.66 - k * .1, .07)], 6, (176, 130, 80), c=c)
    return m

def bam_old():
    m = M()
    for i in range(6):
        a = i / 6 * 6.283 + rnd(i, 1); d = (1.2 + 1.4 * rnd(i, 2)) * (i > 0)
        x, z = math.sin(a) * d, math.cos(a) * d; h = 26 + 8 * rnd(i, 3)
        top = stalk(m, x, z, h, .42, .22, ((rnd(i, 4) - .5) * 4, (rnd(i, 5) - .5) * 4), OLD, 3.6, i)
        for k in range(3):
            b = (top[0], h * (.8 + .06 * k), top[2]); o = V3(math.sin(a + k * 2.1), .2, math.cos(a + k * 2.1)); m.blade(b, b + o * 3.2 + V3(0, 1, 0), .5, .08, [OLD[1], OLD[0]], bend=(0, -1, 0), side=np.cross(o, (0, 1, 0)), n=2)
    return m

def bam_wall():
    """Mảnh vách tre rộng 9 stud dọc trục X: chín cây thẳng, đốt đậm nhạt xen kẽ, lá chụm từ nửa thân trở lên; mặt trong là -Z"""
    m = M(); LF = [(196, 232, 120), (140, 200, 92), (92, 158, 84)]
    for i in range(9):
        x = (i - 4) * 1.08 + (rnd(i, 1) - .5) * .6; z = (rnd(i, 2) - .5) * 3; h = 16 + 6 * rnd(i, 3); r = .3 + .1 * rnd(i, 7)
        top = V3(x * 1.12 + (rnd(i, 4) - .5) * 1.2, h, z * 1.3 + .8)
        P = curve([(x, -.6, z), (x, h * .55, z), top], 7)
        m.tube(P, [r, r, r * .97, r * .92, r * .8, r * .6, r * .3], lambda k, j: YOUNG[0] if j == 0 and k % 2 else YOUNG[1] if (k + i) % 2 else YOUNG[2], 4)
        for k in range(3):
            y = .52 + .2 * k + .1 * rnd(i, k, 1); b = lerp(P[int(y * 6) if y < 1 else 5], P[min(6, int(y * 6) + 1)], .5); a = rnd(i, k, 5) * 6.283
            for q in range(3):
                g = a + (q - 1) * .7; d = V3(math.sin(g), 0, math.cos(g)); L = 2.6 + 1.2 * rnd(i, k, q); s = V3(d[2], 0, -d[0]) * .42
                m.sheet([b, b + d * L * .45 + V3(0, .25, 0) - s, b + d * L - V3(0, 1.1, 0), b + d * L * .45 + V3(0, .25, 0) + s], LF[(i + k + q) % 3])
    return m

def bam_broken():
    m = M()
    for i in range(4):
        a = i / 4 * 6.283; x, z = math.sin(a) * 1.8, math.cos(a) * 1.8; h = 4 + 5 * rnd(i, 1)
        P = curve([(x, -.4, z), (x, h * .5, z), (x + .2, h, z)], 4)
        m.tube(P, [.42, .4, .36, .34], lambda k, j: DEAD[(k + j) % 2], 5)
        m.tube([P[-1], P[-1] + V3(.1, .5, 0)], [.34, .12], CREAM, 5)                 # mặt gãy nhọn
        d = V3(math.sin(a + .6), 0, math.cos(a + .6)); e = P[-1] + d * 5 + V3(0, -h + .5, 0)   # phần ngọn gãy gục xuống
        m.tube(curve([P[-1], P[-1] + d * 2.5 + V3(0, -.6, 0), e], 5), [.3, .28, .24, .2, .12], lambda k, j: OLD[(k + j) % 2], 5)
        for k in range(2): m.blade(e, e + d * 2 + V3(0, .3, 0), .45, .08, [OLD[1], OLD[0]], side=(0, 1, 0), n=2)
    for i in range(2):
        a = i * 2.6 + .4; d = V3(math.sin(a), 0, math.cos(a)); s = d * 6
        m.tube([s - d * 7 + V3(0, .5, 0), s + d * 7 + V3(0, 1.1, 0)], [.4, .36], lambda k, j: DEAD[(k + j) % 2], 5)
    return m

def bam_rock():
    m = M()
    for i, (x, z, s, h) in enumerate(((0, 0, 3.2, 2.6), (3.6, 1.2, 2.2, 1.8), (-2.6, 2.2, 1.7, 1.4))):
        m.blob((x, h * .45, z), (s, h, s * .9), STONE, i, .2, 7, 3)
        m.blob((x, h * 1.08, z), (s * .8, h * .38, s * .72), MOSS, i + 5, .18, 7, 2)
    return m

def bam_stump():
    """Gốc cây cổ thụ giữa sân khi Mộc Tinh ngủ: cao 12, mặt người khắc ở thân"""
    m = M()
    prof = [(10, 0), (8.2, 1.2), (6.8, 3), (6.2, 6), (6.0, 9), (6.3, 11), (5.6, 11.4)]
    m.lathe(prof, 12, lambda i, j: BARK[(i + j) % 3 if (i + j) % 4 == 0 else 1] if i < 6 else WOOD[0])
    m.lathe([(5.6, 11.4), (4, 11.5), (2.4, 11.4), (1.2, 11.5), (0, 11.4)], 12, lambda i, j: [WOOD[0], WOOD[1], WOOD[0], WOOD[1]][i])   # vòng năm
    for i in range(8):
        a = i / 8 * 6.283 + .2; o = V3(math.sin(a), 0, math.cos(a))
        m.tube(curve([o * 5 + V3(0, 3.4, 0), o * 8.8 + V3(0, 1.3, 0), o * 13 + V3(0, -.2, 0)], 5), [1.7, 1.2, .9, .5, .3], lambda k, j: BARK[(k + j) % 2], 5)
    for s in (-1, 1):                                                                  # hai mắt nhắm và lông mày
        m.blade((s * 1.2, 7.1, -5.6), (s * 3.2, 7.1, -5.4), .5, .3, [INK, INK], bend=(0, -.8, 0), side=(0, 1, 0), n=3)
        m.blade((s * 1.0, 8.4, -5.5), (s * 3.6, 8.7, -5.3), .55, .3, [BARK[2], BARK[2]], side=(0, 1, 0), n=3)
    m.blob((0, 5.9, -6.1), (.9, 1.5, .8), BARK, 3, .1, 6, 3)
    m.blade((-1.6, 4.2, -5.9), (1.6, 4.2, -5.9), .3, .25, [INK], bend=(0, -.5, 0), side=(0, 1, 0), n=3)
    for i, (a, y) in enumerate(((.5, 9), (2.4, 5.5), (4.1, 8), (5.3, 3))): m.blob((math.sin(a) * 6.1, y, math.cos(a) * 6.1), (1.5, .7, 1.3), MOSS, i, .15, 6, 3)
    for i in range(4): a = i * 1.6 + .5; m.tube([(math.sin(a) * 4.2, 11.3, math.cos(a) * 4.2), (math.sin(a) * 4.4, 12.6 + rnd(i, 2), math.cos(a) * 4.4)], [.3, .1], YOUNG[1], 5)   # măng non nhú trên mặt gốc
    return m

def bam_root():
    """Một rễ khổng lồ vòng cung, chân trái ở x = -9, chân phải ở x = 9"""
    m = M()
    P = curve([(-9, -1.5, 0), (-8, 3.2, 0), (-3, 7, 0), (3, 7, 0), (8, 3.2, 0), (9, -1.5, 0)], 9)
    m.tube(P, [2.6, 2.1, 1.7, 1.5, 1.5, 1.7, 2.1, 2.6, 2.8], lambda i, j: BARK[(i + j) % 2 if (i + j) % 3 else 0], 6)
    for s in (-1, 1): m.tube(curve([(s * 8.6, .6, 0), (s * 11.5, .1, 1.5), (s * 14, -.8, 2.4)], 4), [1.4, .9, .6, .3], BARK[1], 5)
    for i, x in enumerate((-4.2, 0, 4.2)): m.blob((x, 7.6, 0), (2, .7, 1.6), MOSS, i, .15, 6, 3)
    return m

def bam_fence():
    """Đoạn rào tre dài 8 dọc trục X"""
    m = M()
    for i in range(5):
        x = -4 + i * 2; h = 3.1 + .35 * (i % 2)
        m.tube([(x, -.3, 0), (x, h, 0), (x, h + .9, 0)], [.34, .32, .02], lambda k, j: YOUNG[1] if (k + j) % 2 else YOUNG[2], 6)
        m.lathe([(.46, -.1), (.46, .12)], 6, YOUNG[2], c=(x, 1.0, 0)); m.lathe([(.46, -.1), (.46, .12)], 6, YOUNG[2], c=(x, 2.3, 0))
    for y in (1.0, 2.3): m.tube([(-4.3, y, .32), (4.3, y, .32)], .2, lambda k, j: DEAD[(k + j) % 2], 5)
    return m

def bam_sign():
    m = M()
    m.tube([(0, -.3, 0), (0, 5.8, 0)], .36, lambda k, j: WOOD[1] if (k + j) % 2 else WOOD[2], 6)
    m.box((0, 4.4, -.1), (4.8, 2.3, .34), WOOD[0], top=WOOD[1])
    m.box((0, 4.4, -.32), (5.1, 2.5, .12), WOOD[2])
    m.blade((-2.2, 5.8, 0), (2.2, 5.8, 0), .45, .3, [GILT], bend=(0, .6, 0), side=(0, 0, 1), n=3)
    m.blob((0, -.3, 0), (1.1, .5, 1.1), MOSS, 2, .1, 6, 2)
    return m

def gate_frame(w, h, r, face=False):
    m = M()
    for s in (-1, 1):
        m.tube([(s * w / 2, -.5, 0), (s * w / 2, h, 0)], r, lambda k, j: YOUNG[1] if (k + j) % 2 else YOUNG[2] if not face else WOOD[1 + (k + j) % 2], 7)
        for y in (h * .25, h * .5, h * .75): m.lathe([(r + .2, -.12), (r + .2, .12)], 7, DEAD[1], c=(s * w / 2, y, 0))
        m.tube(curve([(s * w / 2, h * .8, 0), (s * (w / 2 - w * .18), h * 1.08, 0), (s * w * .05, h * 1.16, 0)], 6), [r * .9, r * .85, r * .7, r * .6, r * .6, r * .5], lambda k, j: YOUNG[1] if not face else WOOD[1], 6)
    bar = .62 if face else .96                                     # cổng dịch chuyển: xà ngang nằm trên mặt cổng sáng, không cắt ngang
    m.tube([(-w / 2 - r * 1.5, h * bar, 0), (w / 2 + r * 1.5, h * bar, 0)], r * .8, lambda k, j: DEAD[(k + j) % 2] if not face else WOOD[(k + j) % 2], 6)
    for k, x in enumerate((-w * .5 - r * 1.3, w * .5 + r * 1.3) if not face else (-w * .3, w * .3)):
        m.tube([(x, h * bar, 0), (x, h * bar - 1.2, 0)], .08, INK, 3); m.lathe([(.12, 0), (.5, -.4), (.55, -1.1), (.2, -1.7), (.08, -1.9)], 6, (255, 176, 78), c=(x, h * bar - 1.2, 0))   # đèn lồng vàng ấm
    if face:
        c = (0, h * .62 + r * 4.2, -r * 1.1)
        m.blob(c, (r * 4.4, r * 5, r * 2.6), WOOD, 1, .08, 9, 5)
        for s in (-1, 1):
            m.blade((s * r * .8, c[1] + r * .9, c[2] - r * 2.4), (s * r * 2.4, c[1] + r * .9, c[2] - r * 2.2), r * .35, r * .22, [INK, INK], bend=(0, -r * .5, 0), side=(0, 1, 0), n=3)
            m.blade((s * r * .8, c[1] + r * 2.1, c[2] - r * 2.2), (s * r * 2.8, c[1] + r * 2.5, c[2] - r * 2.0), r * .45, r * .25, [BARK[2]], side=(0, 1, 0), n=3)
        m.blob((0, c[1] + r * .2, c[2] - r * 2.5), (r * .6, r * 1.2, r * .7), WOOD, 4, .08, 6, 3)
        m.blade((-r * 1.3, c[1] - r * 1.8, c[2] - r * 2.2), (r * 1.3, c[1] - r * 1.8, c[2] - r * 2.2), r * .32, r * .22, [INK], bend=(0, r * .4, 0), side=(0, 1, 0), n=3)
        for i, s in enumerate((-1, 1)): m.blob((s * r * 3.6, c[1] + r * 2.8, c[2]), (r * 1.3, r * .5, r * 1.1), MOSS, i, .12, 6, 3)
    return m

def bam_gate(): return gate_frame(12, 11, .62)
def bam_arena_gate(): return gate_frame(22, 15, 1.0, True)

def bam_ring():
    """Bậc đá cổ quanh sân: ba bậc cao 1,2 từ r = 66 đến 75, chừa lối vào ở phía -Z (rộng 14); chân chìm xuống đất"""
    m = M(); N = 40; gap = 7.5 / 66
    pt = lambda a, r, y: V3(math.sin(a) * r, y, math.cos(a) * r)
    for k in range(3):
        r0, r1, y1 = 66 + k * 3, 69 + k * 3, 1.2 * (k + 1)
        for i in range(N):
            a0, a1 = i / N * 6.283, (i + 1) / N * 6.283; am = (a0 + a1) / 2
            if math.cos(am) < 0 and abs(math.sin(am)) < gap * 1.12: continue          # lối vào: hướng -Z
            c = STONE[(i + k) % 3] if (i * 7 + k) % 5 == 0 else STONE[1 if (i + k) % 2 else 0]
            V = [pt(a0, r0, y1), pt(a1, r0, y1), pt(a1, r1, y1), pt(a0, r1, y1), pt(a0, r0, -.5), pt(a1, r0, -.5), pt(a1, r1, -.5), pt(a0, r1, -.5)]
            m.add(V, [(3, 2, 1, 0), (5, 4, 0, 1), (6, 5, 1, 2), (7, 6, 2, 3)], [c, STONE[2], STONE[1], STONE[1]], False)
        for i in range(0, N, 3):
            a = (i + .5) / N * 6.283
            if math.cos(a) < 0 and abs(math.sin(a)) < gap * 1.3: continue
            m.blob(pt(a, r0 + 1.5, y1), (1.4, .35, 1.1), MOSS, i + k, .15, 5, 2)
    return m

def bam_thorn():
    """Gai ác mộng tím: năm lưỡi cong, tô sáng bằng Neon phía client"""
    m = M()
    for i in range(5):
        a = i / 5 * 6.283 + .4; o = V3(math.sin(a), 0, math.cos(a)); h = 3.5 + 3.5 * rnd(i, 1)
        m.blade(o * .7 - V3(0, .3, 0), o * 1.8 + V3(0, h, 0), .8, .5, [PURPLE[2], PURPLE[1], PURPLE[0]], bend=o * 1.2, side=np.cross(o, (0, 1, 0)), n=4)
    m.blade((0, -.3, 0), (.2, 7.8, 0), .9, .6, [PURPLE[2], PURPLE[1], PURPLE[0]], bend=(.6, 0, .4), side=(1, 0, 0), n=4)
    return m

def bam_lamp():
    m = M()
    m.tube(curve([(0, -.3, 0), (0, 6, 0), (.2, 9.4, 0), (1.6, 10.6, 0), (3.1, 10, 0)], 8), [.3, .3, .26, .22, .18, .14, .12, .1], lambda k, j: YOUNG[1] if (k + j) % 2 else YOUNG[2], 5)
    m.tube([(3.1, 10, 0), (3.1, 9.2, 0)], .05, INK, 3)
    return m

def bam_totem():
    """Mốc nhìn từ xa: ba cột tre chéo buộc dây, đỉnh có mâm đèn"""
    m = M()
    for i in range(3):
        a = i / 3 * 6.283 + .5; o = V3(math.sin(a), 0, math.cos(a))
        m.tube(curve([o * 4.2 - V3(0, .5, 0), o * 2.4 + V3(0, 12, 0), o * .5 + V3(0, 26, 0)], 6), [.7, .62, .5, .42, .34, .3], lambda k, j: YOUNG[1] if (k + j) % 2 else YOUNG[2], 6)
    for y, r in ((8, 3.1), (16, 2.1), (23, 1.3)): m.lathe([(r, -.3), (r, .3)], 8, DEAD[1], c=(0, y, 0))
    m.lathe([(2.6, 25.6), (1.8, 26.4), (.4, 27)], 8, DEAD[0]); m.lathe([(.3, 26.8), (1.2, 28), (.3, 30.2)], 8, (255, 255, 255))
    return m

def bam_flower():
    m = M()
    m.tube([(0, -.2, 0), (.1, 1.4, 0), (0, 2.4, 0)], .1, MOSS[1], 4)
    for i in range(6):
        a = i / 6 * 6.283; o = V3(math.sin(a), 0, math.cos(a)); m.blade((0, 2.2, 0), o * 1.1 + V3(0, 3.1, 0), .55, .12, [(255, 255, 255), (255, 255, 255)], bend=o * .3, side=np.cross(o, (0, 1, 0)), n=2)
    m.blob((0, 2.5, 0), .35, [GILT] * 3, 1, 0, 5, 2)
    return m

JOBS = {'BamShoot': bam_shoot, 'BamWall': bam_wall, 'BamOld': bam_old, 'BamBroken': bam_broken, 'BamRock': bam_rock, 'BamStump': bam_stump, 'BamRoot': bam_root, 'BamFence': bam_fence,
        'BamSign': bam_sign, 'BamGate': bam_gate, 'BamArenaGate': bam_arena_gate, 'BamRing': bam_ring, 'BamThorn': bam_thorn, 'BamLamp': bam_lamp, 'BamTotem': bam_totem, 'BamFlower': bam_flower}
if __name__ == '__main__':
    import bpy; bpy.ops.wm.read_factory_settings(use_empty=True); want = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
    for name, fn in JOBS.items():
        if not want or name in want: export(fn(), name, outline=0.0)
    print('tam giác', COUNT)
