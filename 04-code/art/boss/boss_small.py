"""Đồ đi cùng Mộc Tinh, nặn bằng cùng bộ gỗ: Rễ Trói (BossRoot), Gốc Tre Ma (BossStump), Gai (BossThorn).
Mỗi lớp có bones() và layers(lite) -> {tên lớp: Soup}, field (bóng khuất)."""
import numpy as np
from boss_geo import *
from sculpt import *
from boss_moc import braid

HOT = [hexc(c)*.62 for c in ('F2D9FF', 'B45CFF', '5A1FC0', '2A0A66')]; THORN = [hexc('150C22'), hexc('43277A'), hexc('A277F0')]
def polar(a, z=0.): return np.array([np.cos(np.radians(a)), np.sin(np.radians(a)), z])

class Root:
    """Một đoạn rễ thẳng đứng cao 14, 12 xương R01..R12: dùng để trồi, uốn và quấn"""
    N = 12; STEP = 1.2; TRIS = (1500, 420)
    @staticmethod
    def bones(): return [(f'R{i+1:02d}', f'R{i:02d}' if i else None, (0, 0, i*Root.STEP)) for i in range(Root.N)]
    def __init__(s):
        s.b = s.bones(); s.g = Bones(s.b); top = (s.N-1)*s.STEP+1.4; W = Chain(s.g, s.g.names, (0, 0, top), .9); c = s.c = Chunk(.09); path = [(0, 0, -.4), (0, 0, top*.33), (0, 0, top*.66), (0, 0, top)]
        braid(c, path, (1.35, .95, .72, .1), W, 3, 1.5, 11, .5, .58, bark=.13, k=.2); c.tube(path, (.9, .6, .4, .05), W, 'dark', bark=.05)
        for i in range(13): u = .1+i*.065; z = u*top; d = polar(i*137.5); r = np.interp(u, [0, .5, 1], [1.2, .75, .15]); ln = 1.7 if i % 3 else 2.7; c.tube([d*r*.5+[0, 0, z], d*(r+ln*.5)+[0, 0, z+.35], d*(r+ln)+[0, 0, z+1.3]], (.36, .24, .03), W, 'bark' if i % 2 else 'pale', bark=.05, k=.2, seed=i)
        for a in range(0, 360, 60): d = polar(a+15); c.tube([d*.4+[0, 0, 1.0], d*1.5+[0, 0, .2], d*2.6+[0, 0, -.3]], (.5, .4, .05), 'R01', bark=.08, seed=a)
        s.W, s.field = W, coarse([c], (-5, -5, -2), (5, 5, 17), .2)
    def layers(s, lite):
        g = Soup(s.b); V, F = s.c.mesh(s.TRIS[lite]-120); s.c.bake(g, V, F, s.field)
        if not lite: rope(g, helix2(1.0, .5, 1.5, 12.0, 2.6), (.05, .13, .1, .02), THORN, s.W, 3, 20)
        return dict(mesh=g)
def helix2(r0, r1, z0, z1, turns, n=24):
    t = np.linspace(0, 1, n); a = 2*np.pi*turns*t; r = r0+(r1-r0)*t; return np.stack([np.cos(a)*r, np.sin(a)*r, z0+(z1-z0)*t], 1)

class Stump:
    """Gốc tre ma cao 9: bụi tre khổng lồ gãy, mặt nứt vỡ trong đốt giữa. Xương: Root, S1-S3, Lid, ShootA-C, Rt1-Rt4"""
    TRIS = (3000, 900); FACE = np.array([0, -2.1, 5.2])
    @staticmethod
    def bones():
        B = [('Root', None, (0, 0, .4)), ('S1', 'Root', (0, 0, 2.2)), ('S2', 'S1', (0, 0, 4.6)), ('S3', 'S2', (0, 0, 7.0)), ('Lid', 'S2', (0, -2.2, 5.9)),
             ('ShootA', 'S3', (.9, .2, 8.2)), ('ShootB', 'S3', (-.9, .1, 8.4)), ('ShootC', 'S3', (0, .9, 8.1))]
        for i, a in enumerate((45, 135, 225, 315)): B.append((f'Rt{i+1}', 'Root', tuple(polar(a)*2.5+[0, 0, .5])))
        return B
    def __init__(s):
        s.b = s.bones(); s.g = Bones(s.b); W = Chain(s.g, ['Root', 'S1', 'S2', 'S3'], (0, 0, 9.0), 1.3); c = s.c = Chunk(.09); rng = np.random.default_rng(3)
        def stalk(b, t, r, nodes, W, sd, jag=5, h=1.6):
            """thân tre: đốt phồng, đầu gãy tướp"""
            b, t = np.array(b, float), np.array(t, float); n = 40; u = np.linspace(0, 1, n); q = np.array(nodes); rad = np.interp(u, np.linspace(0, 1, len(np.atleast_1d(r))), np.atleast_1d(r)); near = np.abs(u[:, None]-q[None]).min(1); rad = rad*(1+.13*np.exp(-(near/.022)**2)-.05*np.exp(-((near-.05)/.025)**2)); p = b+(t-b)*u[:, None]; c.tube(p, rad, W, 'bamboo', bark=.05, seed=sd, raw=True, cell=1.4, k=.18); d = unit(t-b); T = Tube(p, rad, W, raw=True)
            for i in range(jag): a = 2*np.pi*i/jag+sd; o = T.U[-1]*np.cos(a)+T.B[-1]*np.sin(a); R = rad[-1]; c.tube([t+o*R*.72-d*.7, t+o*R*.8+d*.3, t+o*R*rng.uniform(.6, 1.0)+d*rng.uniform(.5, 1.)*h], (R*.42, R*.33, .04), W, 'bamboo', bark=.05, seed=sd+i, k=.15)
            c.hole(t+d*.35, (rad[-1]*.66,)*3, k=.12)
        stalk((0, 0, -.3), (.1, .1, 8.0), (2.9, 2.55, 2.45, 2.3, 2.0), (.3, .43, .86), W, 5, 8, 2.4)
        for i, (x, y, h, r, tx, ty) in enumerate(((2.5, .6, 6.4, 1.1, .5, .2), (-2.4, 1.1, 4.9, 1.0, -.7, .3), (.8, 2.5, 7.4, 1.05, .2, .6), (-1.7, 2.1, 6.0, .8, -.5, .7), (2.4, -1.5, 2.9, .75, .6, -.5), (-2.6, -1.2, 2.3, .8, -.8, -.4))): stalk((x, y, -.3), (x+tx, y+ty, h), (r*1.1, r), (.25, .55, .8), W, 20+i*7, 5, 1.3)
        for nm, (x, y), h in (('ShootA', (.9, .2), 3.0), ('ShootB', (-.9, .1), 2.5), ('ShootC', (0, .9), 2.8)): stalk((x*.9, y, 6.4), (x*1.6, y*1.5, 8.0+h), (.5, .32), (.4, .7), nm, 60+int(h*10), 3, .8)
        for i, a in enumerate((45, 135, 225, 315)):
            for k, (da, ln) in enumerate(((0, 5.2), (28, 3.9), (-30, 4.3))): d = polar(a+da); c.tube([d*1.6+[0, 0, 1.8], d*2.7+[0, 0, .8], d*(ln*.8)+[.3*np.sin(k*2+i), 0, .55], d*ln+[0, 0, -.1]], (.75, .6, .4, .05), f'Rt{i+1}', 'root' if k else 'bark', bark=.12, seed=80+i*3+k, k=.3)
        for q in ((18, 70, 1.0, 5.6), (200, 330, .9, 3.0)): a = np.radians(np.linspace(q[0], q[1], 9)); c.tube(np.stack([np.cos(a)*2.6, np.sin(a)*2.6, np.linspace(q[2], q[3], 9)], 1), (.3, .4, .32, .06), W, 'dark', bark=.08, seed=int(q[0]), k=.15)
        f = s.FACE                                                               # mặt: đốt tre vỡ toác thành hai mắt xếch, miệng rách
        for x in (1, -1): c.hole(f+[.95*x, -.15, .55], (.68, 1.0, .36), R=rot(0, -x*28, 0), k=.12); c.tube([f+[1.75*x, .15, 1.35], f+[.95*x, -.62, 1.02], f+[.12*x, -.72, .45]], (.3, .4, .22), 'Lid', 'bark', bark=.1, seed=90+x, k=.12); c.tube([f+[1.8*x, .1, .1], f+[1.1*x, -.5, -.25], f+[.5*x, -.62, -.1]], (.2, .28, .1), 'S2', 'bamboo', bark=.05, seed=94+x, k=.15)
        for x0, x1, z0, z1 in ((-1.5, -.7, -.35, -.95), (-.7, .1, -.95, -.7), (.1, .85, -.7, -1.05), (.85, 1.6, -1.05, -.3)): c.hole(f+[(x0+x1)/2, -.1, (z0+z1)/2-.1], (.58, .95, .27), R=rot(0, -np.degrees(np.arctan2(z1-z0, x1-x0)), 0), k=.1)
        for p in ([(.5, -2.5, 6.4), (.9, -2.4, 7.2), (.6, -2.2, 8.0)], [(-1.4, -2.0, 4.0), (-1.7, -1.9, 3.0), (-1.3, -2.3, 2.0)], [(1.5, -2.0, 4.2), (1.2, -2.3, 3.2), (1.6, -2.1, 2.4)]): c.crack(p, [.05, .16, .13, .03], W)
        s.W, s.field = W, coarse([c], (-7, -7, -1), (7, 7, 13), .2)
    def layers(s, lite):
        g = Soup(s.b); V, F = s.c.mesh(s.TRIS[lite]-(260 if lite else 420)); s.c.bake(g, V, F, s.field); f = s.FACE; rng = np.random.default_rng(4); tooth = [hexc('1A140A'), hexc('857B45'), hexc('D8CE94')]
        for i, x in enumerate(np.linspace(-1.35, 1.35, 9)): z = np.interp(x, [-1.5, -.7, .1, .85, 1.6], [-.35, -.95, -.7, -1.05, -.3]); up = i % 2; rope(g, [f+[x, -.25, z+(.22 if up else -.42)], f+[x+.05, -.4, z-.1], f+[x, -.3, z+(-.42 if up else .3)*rng.uniform(.7, 1.3)]], (.13, .1, .01), tooth, 'S2', 3, 3, sharp=30)
        for i, a in enumerate(range(0, 360, 40)): d = polar(a+10); h = .9+.5*np.sin(i*2.3); rope(g, [d*2.7+[0, 0, .9], d*3.3+[0, 0, 1.3+h*.5], d*3.7+[0, 0, 1.3+h*1.7]], (.34, .22, .02), THORN, 'S1', 4, 3, sharp=30)
        e = Soup(s.b)
        for x in (1, -1): V, F = ellipsoid(f+[.95*x, .35, .5], (.55, .25, .2), rot(0, -x*28, 0), 5, 8); e.add(V, F, ramp(HOT, np.linalg.norm((V-f-[.95*x, .35, .5])*[1, 0, 2], axis=1)/.6), 'S2'); b = f+[1.1*x, .1, .55]; rope(e, [b, b+[.2*x, -.55, .5], b+[.35*x, -.5, 1.15]], (.12, .1, .01), HOT[1:], 'S2', 3, 5)
        V, F = ellipsoid(f+[0, .5, -.8], (1.2, .2, .3), None, 4, 8); e.add(V, F, np.tile(HOT[2]*.8, (len(V), 1)), 'S2')
        for p, r, W in s.c.veins: rope(e, p, np.array(r)*.7, HOT[3:]+HOT[1:3]+HOT[3:], W, 3, 9)
        return dict(mesh=g, eyes=e)

class Thorn:
    """Gai cho vòng gai: một vuốt rễ xoắn cao 6 và ba gai nhỏ chĩa ra, không xương, gốc ở (0,0,0)"""
    TRIS = (400, 400)
    @staticmethod
    def bones(): return [('x', None, (0, 0, 0))]
    def __init__(s):
        s.b = s.bones(); c = s.c = Chunk(.08); braid(c, [(0, 0, -.4), (0, .15, 2.2), (.1, -.1, 4.4), (.5, -.5, 6.4)], (1.15, .85, .5, .05), 'x', 3, .7, 5, .45, .62, mat='void', bark=.12, k=.15, moss=0.)
        for i, (a, h) in enumerate(((20, 3.4), (140, 2.6), (255, 3.9))): d = polar(a); c.tube([d*.5+[0, 0, -.3], d*1.6+[0, 0, 1.0], d*2.3+[0, 0, h]], (.65, .45, .03), 'x', 'void', bark=.1, seed=i, k=.2, moss=0.)
        s.field = coarse([c], (-4, -4, -1), (4, 4, 8), .2)
    def layers(s, lite):
        g = Soup(s.b); V, F = s.c.mesh(400); s.c.bake(g, V, F, s.field); C, V = g.C[0], g.V[0][g.F[0]]; tip = sstep((V[..., 2]-2.0)/3.8)[..., None]; g.C[0] = np.clip(C*(1-tip)+(hexc('9A6CF0')*(.5+C.mean(2)[..., None]))*tip, 0, 1); return dict(mesh=g)   # ngọn ngả tím sáng
