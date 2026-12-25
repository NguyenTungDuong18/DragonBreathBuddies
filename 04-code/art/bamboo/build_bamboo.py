"""Dựng mesh rừng tre -> src/shared/MeshData/Bam*.luau.  Chạy: blender -b --python art/bamboo/build_bamboo.py -- [Tên ...]
Đồ nhỏ dựng bằng khối phẳng của art/world/kit.py; tre, lá, đá, rễ, cổng ở soft.py. Gốc ở chân vật, mặt trước -Z, 1 đơn vị = 1 stud."""
import sys, os, math
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'world')); sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
from geo import export_g
from soft import SOFT

YOUNG = [(214, 238, 130), (160, 212, 88), (112, 170, 72)]      # tre non, măng
OLD = [(132, 182, 104), (92, 142, 92), (58, 104, 86)]           # tre già
DEAD = [(214, 196, 132), (170, 150, 98), (122, 104, 72)]        # tre khô gãy
STONE = [(214, 220, 214), (166, 178, 178), (116, 128, 140)]
MOSS = [(156, 206, 112), (108, 162, 96), (72, 122, 86)]
WOOD = [(214, 164, 106), (158, 102, 64), (104, 66, 46)]
BARK = [(150, 108, 78), (112, 76, 58), (76, 52, 44)]
PURPLE = [(226, 190, 255), (166, 112, 232), (98, 62, 168)]
INK = (36, 28, 44); CREAM = (255, 238, 204); GILT = (255, 200, 88); RED = (214, 72, 60)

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

JOBS = {'BamFence': bam_fence, 'BamSign': bam_sign, 'BamLamp': bam_lamp, 'BamTotem': bam_totem, 'BamFlower': bam_flower}
if __name__ == '__main__':
    import bpy; bpy.ops.wm.read_factory_settings(use_empty=True); want = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
    for name, fn in JOBS.items():
        if not want or name in want: export(fn(), name, outline=0.0)
    for name, fn in SOFT.items():
        if not want or name in want: export_g(fn(), name, OUT)
    print('tam giác', COUNT)
