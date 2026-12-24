"""Đồ nhỏ đi cùng Mộc Tinh: Rễ Trói (BossRoot), Gốc Tre Ma (BossStump), Gai (BossThorn). Cùng bộ dựng với boss_moc."""
import numpy as np
from boss_geo import *

def _tools(g):
    S = g.seg
    def lat(n): return max(3, int(round(n*g.lod))) if g.hull else n
    def E(c, r, pal, W, ol=0., R=None, la=6, lo=10, bias=0, color=None):
        V, F = ellipsoid(c, r, R, lat(la), S(lo, 6)); g.add(V, F, pal, W, ol, bias, color)
    def Tb(path, rx, ry, pal, W, ol=0., seg=12, up=(0, 0, 1.), ridge=0., rough=0., seed=0, cap0=True, cap1=True, pals=None, plate=2):
        V, F, rid, grv = loft(path, rx, ry, S(seg, 6), up, ridge, rough, cap0, cap1, seed, plate, g.hull); g.add(V, F, pals if pals else pal, W, ol, grv.astype(int))
    def Sp(a, b, r, pal, W, ol=0., seg=6, bend=None, bias=0):
        V, F, *_ = spike(a, b, r, S(seg, 4), bend); g.add(V, F, pal, W, ol, bias, smooth=False)
    return E, Tb, Sp

class Root:
    """Một đoạn rễ thẳng đứng cao 14, 12 xương R01..R12: dùng để trồi, uốn và quấn"""
    N = 12; STEP = 1.2
    @staticmethod
    def bones(): return [(f'R{i+1:02d}', f'R{i:02d}' if i else None, (0, 0, i*Root.STEP)) for i in range(Root.N)]
    @staticmethod
    def build(g, layer='mesh'):
        E, Tb, Sp = _tools(g); names = [b[0] for b in Root.bones()]; top = Root.N*Root.STEP-Root.STEP+1.4; ch = Chain(g, names, (0, 0, top), .9)
        n = 26; pts = np.stack([np.zeros(n), np.zeros(n), np.linspace(-.4, top, n)], 1); t = np.linspace(0, 1, n)
        r = np.interp(t, [0, .08, .5, 1], [1.5, 1.05, .78, .09])*(1+.07*np.sin(t*40)); pals = []
        for i in range(n-1): pals += ['void' if (i % 6 == 5) else 'bark']*(2*g.seg(10, 6))
        pals += ['bark']*(2*g.seg(10, 6))
        Tb(pts, r, None, 'bark', ch, .24, seg=10, ridge=.12, rough=.06, seed=4, pals=pals)
        for i, (u, a) in enumerate(((.22, 0), (.36, 140), (.5, 250), (.64, 60), (.78, 200))):
            z = u*top; d = np.array([np.cos(np.radians(a)), np.sin(np.radians(a)), 0]); rr = np.interp(u, [0, .5, 1], [1.05, .78, .1]); Sp(d*rr*.7+[0, 0, z], d*(rr+2.0)+[0, 0, z+1.3], .38, 'bark', ch, .12, seg=5, bend=[0, 0, .3])
        for a in (20, 110, 200, 290): d = np.array([np.cos(np.radians(a)), np.sin(np.radians(a)), 0]); E(d*1.1+[0, 0, .2], (1.0, 1.0, .5), 'bark2', 'R01', .15, la=3, lo=6)

class Stump:
    """Gốc tre ma cao 9, một mắt lớn. Xương: Root, S1-S3, Lid, ShootA-C, Rt1-Rt4"""
    @staticmethod
    def bones():
        B = [('Root', None, (0, 0, .4)), ('S1', 'Root', (0, 0, 2.2)), ('S2', 'S1', (0, 0, 4.6)), ('S3', 'S2', (0, 0, 7.0)), ('Lid', 'S2', (0, -2.2, 5.9)),
             ('ShootA', 'S3', (.9, .2, 8.2)), ('ShootB', 'S3', (-.9, .1, 8.4)), ('ShootC', 'S3', (0, .9, 8.1))]
        for i, a in enumerate((45, 135, 225, 315)): B.append((f'Rt{i+1}', 'Root', (np.cos(np.radians(a))*2.5, np.sin(np.radians(a))*2.5, .5)))
        return B
    @staticmethod
    def build(g, layer='mesh'):
        E, Tb, Sp = _tools(g); body = Chain(g, ['Root', 'S1', 'S2', 'S3'], (0, 0, 9.0), 1.3)
        n = 14; pts = np.stack([np.zeros(n), np.zeros(n), np.linspace(-.2, 8.6, n)], 1); t = np.linspace(0, 1, n)
        r = np.interp(t, [0, .12, .45, .8, 1], [3.5, 2.7, 2.5, 2.1, 1.9]); node = [i in (3, 8) for i in range(n-1)]; pals = []
        for i in range(n-1): pals += ['bark' if node[i] else 'sick']*(2*g.seg(14, 6))
        pals += ['bark']*g.seg(14, 6)+['cream']*g.seg(14, 6)
        V, F, rid, grv = loft(pts, r, None, g.seg(14, 6), (0, -1., 0), .06, .04, True, True, 5, 2, g.hull)
        if not g.hull:
            top = (np.arange(len(V)) >= (n-1)*14) & (np.arange(len(V)) < n*14); j = np.arange(len(V))[top] % 3; V[top, 2] += np.where(j == 0, 1.1, np.where(j == 1, .5, 0))
        g.add(V, F, pals, body, .24, grv.astype(int))
        for i, a in enumerate((45, 135, 225, 315)):
            d = np.array([np.cos(np.radians(a)), np.sin(np.radians(a)), 0]); Tb([d*1.8+[0, 0, 1.1], d*3.3+[0, 0, .65], d*4.6+[0, 0, .15]], [.8, .5, .12], None, 'bark', f'Rt{i+1}', .14, seg=6, cap0=False, cap1=False)
        E((0, -2.1, 5.3), (1.55, .9, 1.55), 'socket', 'S2', 0., la=5, lo=10)
        E((0, -2.4, 5.3), (1.2, .7, 1.2), 'purple', 'S2', 0., la=5, lo=10, bias=0, color=PAL['purple'][0])
        E((0, -2.95, 5.3), (.3, .15, .85), 'socket', 'S2', 0., la=4, lo=6)
        E((0, -2.25, 5.95), (1.7, .85, .95), 'bark', 'Lid', .12, la=4, lo=10)
        for s in (1, -1): Sp((1.6*s, -2.0, 7.5), (2.3*s, -2.6, 9.2), .45, 'purple', 'S3', 0., seg=5)
        for nm, (x, y), h in (('ShootA', (.9, .2), 3.0), ('ShootB', (-.9, .1), 2.5), ('ShootC', (0, .9), 2.8)): Tb([(x, y, 8.0), (x*1.2, y*1.2, 8.0+h*.5), (x*1.5, y*1.5, 8.0+h)], [.5, .38, .26], None, 'bamboo', nm, .1, seg=6, cap0=False, cap1=True)
        for x, y, h, r in ((2.4, .7, 6.2, 1.15), (-2.3, 1.2, 4.6, 1.0), (.7, 2.4, 7.2, 1.05)):      # các gốc con gãy cao thấp
            P = np.array([(x, y, -.2), (x*1.08, y*1.08, h*.5), (x*1.2, y*1.2, h)]); Tb(P, [r*1.15, r, r*.9], None, 'sick', body, .18, seg=8, cap0=False)
            Sp(P[2]+[-r*.5, 0, -.3], P[2]+[-r*.55, 0, 1.6], .5, 'cream', body, 0., seg=4); Sp(P[2]+[r*.5, 0, -.3], P[2]+[r*.6, 0, .9], .5, 'cream', body, 0., seg=4)
        for a, h in ((20, 1.4), (100, 1.0), (170, 1.5), (250, 1.1), (320, 1.3)): d = np.array([np.cos(np.radians(a)), np.sin(np.radians(a)), 0]); Sp(d*2.9+[0, 0, 1.2], d*3.6+[0, 0, 1.2+h*1.7], .5, 'purple', 'S1', .1, seg=5)

class Thorn:
    """Gai cho vòng gai: một gai chính cao 6 và ba gai nhỏ chĩa ra, không xương, gốc ở (0,0,0)"""
    @staticmethod
    def bones(): return [('x', None, (0, 0, 0))]
    @staticmethod
    def build(g, layer='mesh'):
        E, Tb, Sp = _tools(g)
        Tb([(0, 0, -.2), (0, 0, 2.6), (.15, 0, 6.2)], [1.45, .85, .05], None, 'void', 'x', .2, seg=8, cap0=True, cap1=False, ridge=.06)
        for i, a in enumerate((20, 140, 260)):
            d = np.array([np.cos(np.radians(a)), np.sin(np.radians(a)), 0]); Sp(d*.9+[0, 0, 0], d*2.5+[0, 0, 3.2], .6, 'purple', 'x', .12, seg=6)
        E((0, 0, .1), (1.9, 1.9, .5), 'void', 'x', .15, la=3, lo=8)
