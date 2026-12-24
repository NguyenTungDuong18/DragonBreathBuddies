"""Mộc Tinh: cây cổ thụ nghìn năm biết đi, đứng trên chân rễ chống như rừng đước. Ba lớp chung một bộ xương:
 mesh  = thân gỗ, mặt, tay cành, chân rễ, bờm tre gãy, đèn lồng
 dark  = tinh thể ác mộng tím (bong ra lúc thanh tẩy)
 bloom = lá và hoa xanh tươi (nở lúc thanh tẩy)
Hệ trục Blender: trước -Y, trên +Z, trái của boss là +X. Thân dựng ở toạ độ gốc rồi nâng DZ; chân dùng toạ độ tuyệt đối."""
import numpy as np
from boss_geo import *

DZ = 1.8
ARMX = 1.1                                                  # thu tay vào cho gọn bóng dáng
LEG_ANGLE = dict(F=38, M=98, B=150)                    # độ lệch khỏi hướng trước, tính về phía trái
def leg_pts(k, s):
    """hông, gối, cổ chân của chân kiểu k (F/M/B) phía s (+1 trái, -1 phải); toạ độ tuyệt đối"""
    a = np.radians(LEG_ANGLE[k]); d = np.array([s*np.sin(a), -np.cos(a), 0.])
    return d*3.4+[0, .3, 8.8], d*7.4+[0, .3, 13.0], d*10.2+[0, .3, 2.0]
BODY = [('Root', None, (0, .3, 6.8)), ('Trunk1', 'Root', (0, .3, 8.5)), ('Trunk2', 'Trunk1', (0, .1, 13.5)), ('Trunk3', 'Trunk2', (0, -.6, 18.0)),
        ('Head', 'Trunk3', (0, -1.6, 21.4)), ('Jaw', 'Head', (0, -2.0, 20.6)),
        ('BrowL', 'Head', (4.9, -4.6, 27.0)), ('BrowR', 'Head', (-4.9, -4.6, 27.0)), ('LidL', 'Head', (2.6, -6.3, 26.1)), ('LidR', 'Head', (-2.6, -6.3, 26.1)),
        ('DoorL', 'Trunk2', (1.9, -4.5, 12.6)), ('DoorR', 'Trunk2', (-1.9, -4.5, 12.6)),
        ('ManeC1', 'Head', (0, -.9, 28.2)), ('ManeC2', 'ManeC1', (0, -.4, 31.8)), ('ManeL1', 'Head', (3.0, -1.3, 27.7)), ('ManeL2', 'ManeL1', (5.2, -.7, 30.8)),
        ('ManeR1', 'Head', (-3.0, -1.3, 27.7)), ('ManeR2', 'ManeR1', (-5.2, -.7, 30.8)), ('ManeB1', 'Head', (0, 1.5, 27.2)), ('ManeB2', 'ManeB1', (0, 3.8, 30.0)),
        ('Beard1', 'Jaw', (0, -6.0, 18.4)), ('Beard2', 'Beard1', (0, -6.2, 16.2)), ('BeardL', 'Jaw', (2.8, -5.0, 18.6)), ('BeardR', 'Jaw', (-2.8, -5.0, 18.6))]
def bones():
    B = [(n, p, tuple(np.array(h)+[0, 0, DZ])) for n, p, h in BODY]
    for s, n in ((1, 'L'), (-1, 'R')):
        for nm, p, h in ((f'Arm{n}1', 'Trunk3', (5.0*s, -.4, 18.6)), (f'Arm{n}2', f'Arm{n}1', ((10.4-ARMX)*s, -2.4, 14.6)), (f'Arm{n}3', f'Arm{n}2', ((11.6-ARMX)*s, -8.8, 9.8)),
                         (f'Finger{n}1', f'Arm{n}3', ((12.8-ARMX)*s, -10.4, 9.3)), (f'Finger{n}2', f'Arm{n}3', ((11.6-ARMX)*s, -10.8, 9.0)), (f'Finger{n}3', f'Arm{n}3', ((10.4-ARMX)*s, -10.4, 9.2))):
            B.append((nm, p, tuple(np.array(h)+[0, 0, DZ])))
    for k in 'FMB':
        for s, n in ((1, 'L'), (-1, 'R')):
            h, kn, an = leg_pts(k, s); B += [(f'Leg{k}{n}1', 'Root', tuple(h)), (f'Leg{k}{n}2', f'Leg{k}{n}1', tuple(kn)), (f'Leg{k}{n}3', f'Leg{k}{n}2', tuple(an))]
    return B

# bề mặt phía trước của đầu (elip) để đặt nét mặt
HC, HR = np.array([0, -2.4, 24.0]), np.array([5.4, 4.6, 5.4])
def surf(x, z, out=0.):
    """điểm trên mặt trước đầu tại (x, z), đẩy ra ngoài `out` theo pháp tuyến; trả (điểm, pháp tuyến)"""
    u = 1-(x/HR[0])**2-((z-HC[2])/HR[2])**2; y = HC[1]-HR[1]*np.sqrt(max(u, .02)); p = np.array([x, y, z])
    n = unit(np.array([(p[0]-HC[0])/HR[0]**2, (p[1]-HC[1])/HR[1]**2, (p[2]-HC[2])/HR[2]**2])); return p+n*out, n
def basis_to(n, up=(0, 0, 1.)):
    """ma trận có trục Z hướng n"""
    z = unit(n); x = unit(np.cross(up, z)); y = np.cross(z, x); return np.stack([x, y, z], 1)

def build(g, layer='mesh'):
    S = g.seg; sides = ((1, 'L'), (-1, 'R')); mid = lambda *p: np.mean(p, 0); rng = np.random.default_rng(7)
    H = {n: np.array(h)-[0, 0, DZ] for n, h in g.head.items()}              # đầu xương theo toạ độ chưa nâng
    def lat(n): return max(3, int(round(n*g.lod))) if g.hull else n
    def E(c, r, pal, W, ol=0., R=None, la=6, lo=10, bias=0, tag='x', color=None):
        V, F = ellipsoid(c, r, R, lat(la), S(lo, 6)); g.add(V, F, pal, W, ol, bias, color, tag=tag)
    def Tb(path, rx, ry, pal, W, ol=0., seg=12, up=(0, 0, 1.), ridge=0., rough=0., seed=0, cap0=True, cap1=True, tag='x', bias=0, pals=None, plate=3):
        V, F, rid, grv = loft(path, rx, ry, S(seg, 6), up, ridge, rough, cap0, cap1, seed, plate, g.hull)
        g.add(V, F, pals if pals else pal, W, ol, grv.astype(int)+bias, tag=tag)
    def Sp(a, b, r, pal, W, ol=0., seg=6, bend=None, r1=0., bias=0):
        V, F, *_ = spike(a, b, r, S(seg, 4), bend, r1); g.add(V, F, pal, W, ol, bias, smooth=False)
    def C(names, end, blend=1.2): return Chain(g, names, end, blend)
    g.off = np.array([0, 0, DZ]); trunk = C(['Root', 'Trunk1', 'Trunk2', 'Trunk3', 'Head'], (0, -2.3, 27), 2.2)
    if layer == 'mesh':
        # ---- thân: gốc loe, eo thắt, ngực nở, vỏ có rãnh và mảng
        path = [(0, .8, 4.6), (0, .5, 7.5), (0, .3, 10.2), (0, .2, 13.5), (0, -.4, 17.0), (0, -1.0, 20.0), (0, -1.8, 22.6)]
        rx = [4.2, 4.7, 4.0, 3.7, 4.7, 4.6, 4.0]; ry = [3.9, 4.2, 3.8, 3.5, 4.1, 4.1, 3.8]; t = np.linspace(0, 1, 18); k7 = np.linspace(0, 1, 7)
        Tb(bez(path, 18), np.interp(t, k7, rx), np.interp(t, k7, ry), 'bark', trunk, .4, seg=22, ridge=.11, rough=.08, seed=2, cap0=True, cap1=False, tag='trunk', plate=2)
        for i in range(8):                                            # rễ khí sinh rủ quanh gốc
            a = np.radians(i*45+22); d = np.array([np.sin(a), -np.cos(a), 0]); ln = (3.6, 2.4, 3.0)[i % 3]
            Tb([d*4.0+[0, .3, 8.6], d*4.2+[0, .3, 6.4], d*(3.0+.5*(i % 2))+[0, .3, 6.2-ln]], [1.2, .85, .05], None, 'bark' if i % 2 else 'bark2', 'Root', .18, seg=6, cap0=False, cap1=False, tag='skirt')
        for c, r in (((-3.2, -3.0, 11.5), (1.5, 1.3, 1.9)), ((3.4, 2.6, 12.5), (1.6, 1.4, 2.0)), ((-3.5, 1.8, 15.5), (1.4, 1.4, 1.6)), ((2.9, -3.2, 9.4), (1.2, 1.1, 1.5))): E(c, r, 'bark2', trunk, .2, la=4, lo=8, tag='burl')
        for c, ang, r in (((4.1, -.2, 12.0), 90, 1.35), ((-4.2, .6, 14.3), -95, 1.2), ((2.6, 3.6, 10.2), 50, 1.1), ((-2.9, 3.4, 16.0), -40, .95)):
            V, F = disc(c, (np.sin(np.radians(ang)), 0, .35), r, .38, S(12, 8), .75); g.add(V, F, 'cream', trunk, 0., 0)
        for c, r in (((-2.6, -3.8, 8.6), 1.7), ((3.0, -3.2, 14.6), 1.4), ((.5, 4.0, 14.0), 1.8), ((-3.9, -1.0, 19.7), 1.6), ((3.6, 1.5, 7.6), 1.5), ((0, -3.9, 10.5), 1.6)): E(c, (r, r, r*.55), 'moss', trunk, 0., la=4, lo=8, tag='moss')
        # ---- đầu và mặt: mắt to sáng dưới mày dày, mũi cành gãy, miệng rộng, râu rễ, trống đồng trên trán
        E(HC, HR, 'bark', 'Head', .38, la=10, lo=18, tag='head')
        E((0, -.2, 22.0), (4.4, 3.8, 3.2), 'bark2', 'Head', 0., la=5, lo=10, tag='nape')
        E((0, -.9, 28.4), (3.6, 3.0, 1.0), 'moss', 'Head', 0., la=4, lo=10, tag='crown')
        for s, n in sides:
            ex, ez = 2.7*s, 24.6; p, nr = surf(ex, ez, -.35); Rb = basis_to(nr)
            E(p, (2.35, 1.0, 1.85), 'socket', 'Head', 0., R=Rb, la=5, lo=10, tag='socket')
            p, nr = surf(ex, ez-.1, .3); E(p, (1.8, 1.0, 1.2), 'eye', 'Head', 0., R=basis_to(nr), la=5, lo=10, tag='eye', color=PAL['eye'][1])
            p2, n2 = surf(ex-.3*s, ez-.1, 1.42); E(p2, (.42, .8, .3), 'socket', 'Head', 0., R=basis_to(n2), la=4, lo=6, tag='pupil')
            lid, ln = surf(ex, ez+2.25, .5); E(lid, (2.25, 1.25, 1.2), 'bark2', f'Lid{n}', .12, R=rot(0, 0, -s*24), la=5, lo=10, tag='lid')
            q0, q1, q2 = surf(1.1*s, 23.4, .15)[0], surf(2.9*s, 22.7, .3)[0], surf(4.0*s, 21.2, .2)[0]
            Tb(bez([q0, q1, q2], 7), np.array([.3, .5, .55, .5, .42, .3, .12]), None, 'bark2', 'Head', 0., seg=6, tag='crease')
            E(surf(4.4*s, 22.2, .0)[0], (1.6, 1.2, 1.3), 'bark2', 'Head', .2, la=4, lo=8, tag='cheek')
            p, _ = surf(5.1*s, 28.0, .7); q, _ = surf(.9*s, 25.5, .95)
            Tb(bez([p, mid(p, q)+[0, -.6, .2], q], 8), np.linspace(1.0, .8, 8), np.linspace(1.0, .75, 8), 'bark', f'Brow{n}', .26, seg=10, ridge=.08, seed=3+s, tag='brow')
            Tb(bez([p+[-.5*s, -.4, 0], p+[1.3*s, -.5, -.2], p+[1.9*s, -.7, -2.2], p+[1.3*s, -.9, -4.6]], 9), np.interp(np.linspace(0, 1, 9), [0, .3, 1], [.6, .62, .05]), None, 'root', f'Brow{n}', .16, seg=6, cap1=False, tag='brow')   # lông mày rễ dài
        p0, _ = surf(0, 25.6, .2); tip = np.array([0, -7.9, 23.3])
        Tb(bez([p0, (p0+tip)/2+[0, -.4, .4], tip], 8), np.linspace(.6, 1.25, 8), np.linspace(.6, .8, 8), 'bark', 'Head', .22, seg=8, ridge=.06, tag='nose')
        for s, n in sides: E(tip+[1.05*s, .35, -.1], (.75, .8, .6), 'bark2', 'Head', .16, la=4, lo=8, tag='nose')
        for s, n in sides:                                            # ria rễ
            Tb(bez([(.5*s, -7.2, 21.9), (2.6*s, -7.5, 21.9), (4.7*s, -6.6, 20.2), (5.3*s, -6.3, 17.4)], 10), np.interp(np.linspace(0, 1, 10), [0, .3, 1], [.5, .72, .06]), None, 'root', C([f'Beard{n}'], (5.3*s, -6.3, 17.4), 1.), .18, seg=7, ridge=.06, cap1=False, tag='beard')
        fc, fn = surf(0, 28.3, .06)
        V, F = disc(fc, fn, 1.7, .32, S(18, 8), .93); g.add(V, F, 'bronze', 'Head', .12, 0, tag='drum')
        V, F = star(fc+fn*.25, fn, 1.35, .72, 12, .22); g.add(V, F, 'gold', 'Head', 0., 0, tag='drum')
        V, F, *_ = loft([fc+fn*.25, fc+fn*.42], [.34, .26], None, S(10, 6), cap0=True, cap1=True); g.add(V, F, 'bronze', 'Head', 0.)
        E((0, -5.3, 20.2), (3.2, 1.3, 1.0), 'mouth', 'Head', 0., la=4, lo=10, tag='mouth')
        for x in (-2.0, -.7, .7, 2.0): Sp((x, -5.6, 21.2), (x, -5.9, 20.0), .34, 'cream', 'Head', 0., seg=4)
        E((0, -4.3, 18.9), (3.6, 2.8, 1.45), 'bark', 'Jaw', .3, la=6, lo=12, tag='jaw')
        for x in (-2.4, -1.5, -.5, .5, 1.5, 2.4): Sp((x, -6.0+abs(x)*.25, 19.8), (x, -6.2+abs(x)*.25, 20.8), .3, 'cream', 'Jaw', 0., seg=4)
        E((0, -6.3, 17.8), (1.2, .95, 1.0), 'bark2', 'Jaw', .2, la=4, lo=8, tag='chin')
        bd = C(['Beard1', 'Beard2'], (0, -6.6, 12.6), 1.2)
        for x, ln, r in ((0, 4.7, .9), (.95, 4.1, .68), (-.95, 4.3, .68), (1.9, 3.7, .5), (-1.9, 3.5, .5), (2.8, 2.6, .42), (-2.8, 2.8, .42)):
            Tb(bez([(x*.9, -6.0+abs(x)*.25, 18.6), (x*1.05, -7.0+abs(x)*.2, 18.6-ln*.4), (x*.8+.15, -6.9, 18.6-ln*.75), (x*.45, -6.4, 18.6-ln)], 9), np.linspace(r, .05, 9), None, 'root', bd, .16 if abs(x) < 2 else 0., seg=7, ridge=.08, cap1=False, tag='beard')
        # ---- hốc ngực có lõi ác mộng và hai cánh cửa gỗ (giữa thân, dưới râu)
        CZ = 12.6
        E((0, -3.8, CZ), (2.0, 1.3, 2.7), 'socket', 'Trunk2', 0., la=6, lo=12, tag='cavity')
        for i in range(12):
            a = 2*np.pi*i/12; E((np.cos(a)*2.45, -4.4+(.15*np.sin(a*2)), CZ+np.sin(a)*3.1), (.8, .7, .85), ['bark', 'bark2'][i % 2], 'Trunk2', 0., la=3, lo=6, tag='rim')
        for s, n in sides:                                            # cửa ngực: nan gỗ cong, hở khe thấy lõi
            for dz, ln in ((1.95, 1.2), (.65, .75), (-.65, .7), (-1.95, 1.15)):
                Tb(bez([(2.35*s, -4.5, CZ+dz), (1.5*s, -5.5, CZ+dz*.92), ((2.1-ln)*s, -5.35, CZ+dz*.8)], 6), np.linspace(.55, .12, 6), None, 'bark', f'Door{n}', .13, seg=6, cap1=False, tag='door')
        # cành lớn mọc từ lưng vươn lên như tán cây
        for s, n in sides:
            Tb(bez([(2.2*s, 2.6, 17.0), (4.8*s, 4.2, 22.0), (8.0*s, 3.6, 26.6), (10.6*s, 2.4, 29.8)], 12), np.linspace(1.7, .22, 12), None, 'bark', trunk, .26, seg=10, ridge=.09, rough=.06, seed=41+s, cap0=False, tag='bough', plate=2)
            for u, ang in ((.35, 70), (.6, 20), (.82, 50)):
                q = bez([(2.2*s, 2.6, 17.0), (4.8*s, 4.2, 22.0), (8.0*s, 3.6, 26.6), (10.6*s, 2.4, 29.8)], 12)[int(u*11)]; d = unit([np.cos(np.radians(ang))*s, -.1, np.sin(np.radians(ang))+.3])
                Sp(q, q+d*3.2, .45, 'bark', trunk, .12, seg=5, bend=[0, 0, .4]); V, F = blade(q+d*3.0, q+d*5.4+[0, 0, .5], np.cross(d, [0, 1., 0]), 1.2); g.add(V, F, 'moss', trunk, 0., 0, smooth=False, orient=False)
            V, F = blade((10.6*s, 2.4, 29.6), (11.8*s, 2.4, 33.2), (0, 1., 0), 1.6); g.add(V, F, 'moss', trunk, 0., 0, smooth=False, orient=False)
        # ---- tán lá già: từng cụm tròn chồng lên nhau trên cành lưng và sau gáy
        for s, n in sides:
            for c, r in (((10.4, 2.6, 30.0), 3.3), ((7.6, 3.6, 31.6), 2.9), ((12.6, 2.6, 27.6), 2.4), ((8.4, 4.6, 27.6), 2.6)): E((c[0]*s, c[1], c[2]+(.5 if s < 0 else 0)), (r*1.15, r, r*.72), 'canopy', trunk, .3, la=4, lo=10, tag='canopy')
            for a, r in ((15, 3.0), (75, 3.4), (130, 3.0), (-40, 3.0)):
                b = np.array([(10.6+3.0*np.cos(np.radians(a)))*s, 2.0, 28.6+2.0*np.sin(np.radians(a))]); V, F = blade(b, b+[2.0*np.cos(np.radians(a))*s, -.3, -r], (0, 1., 0), 1.1); g.add(V, F, 'canopy', trunk, 0., 0, smooth=False, orient=False)
        for c, r in (((0, 4.4, 30.4), 3.4), ((4.2, 3.8, 28.8), 2.9), ((-4.2, 3.8, 29.2), 2.9), ((0, 5.4, 26.4), 3.2)): E(c, (r*1.15, r, r*.8), 'canopy', 'Head', .3, la=4, lo=10, tag='canopy')
        # ---- vai và tay cành
        for s, n in sides:
            sh, el, wr = H[f'Arm{n}1'], H[f'Arm{n}2'], H[f'Arm{n}3']; arm = C([f'Arm{n}1', f'Arm{n}2', f'Arm{n}3'], wr+[0, -5, -4.5], 1.8)
            E(sh+[0, 0, .8], (3.0, 2.8, 2.6), 'bark2', {'Trunk3': .5, f'Arm{n}1': .5}, .3, la=6, lo=12, tag='shoulder')
            E(sh+[.2*s, -.2, 2.9], (2.6, 2.3, 1.0), 'moss', f'Arm{n}1', 0., la=4, lo=8, tag='moss')
            Tb(bez([sh, mid(sh, el)+[0, -.3, .3], el], 8), np.linspace(2.0, 1.65, 8), np.linspace(1.9, 1.55, 8), 'bark', arm, .3, seg=14, ridge=.1, rough=.07, seed=11+s, cap0=False, cap1=False, tag='arm', plate=2)
            E(el, (2.15, 2.0, 2.0), 'bark2', arm, .26, la=5, lo=10, tag='elbow')
            Tb(bez([el, mid(el, wr)+[.4*s, -.4, .5], wr], 8), np.linspace(1.65, 1.35, 8), np.linspace(1.55, 1.3, 8), 'bark', arm, .3, seg=14, ridge=.1, rough=.07, seed=21+s, cap0=False, cap1=False, tag='arm', plate=2)
            E(wr+[0, -.7, -.3], (1.9, 1.7, 1.5), 'bark', f'Arm{n}3', .28, la=5, lo=10, tag='palm')
            tips = [((12.8, -10.4, 9.3), (13.3, -12.2, 7.9), (13.2, -14.0, 5.6), (12.9, -15.2, 4.0)), ((11.6, -10.8, 9.0), (11.7, -13.0, 7.4), (11.5, -15.3, 5.0), (11.2, -16.7, 3.4)), ((10.4, -10.4, 9.2), (10.0, -12.2, 7.8), (9.6, -13.9, 5.8), (9.2, -14.9, 4.4))]
            for i, p in enumerate(tips):
                P = [np.array([(q[0]-ARMX)*s, q[1], q[2]]) for q in p]; fb = f'Finger{n}{i+1}'
                Tb(bez(P, 8), np.interp(np.linspace(0, 1, 8), [0, .35, .75, 1], [.85, .62, .36, .04]), None, 'bark', C([fb], P[-1]+[0, 0, DZ*0], .8), .2, seg=6, ridge=.07, cap0=False, tag='finger')
                E(P[0], (.95, .95, .9), 'bark2', fb, 0., la=3, lo=6)
                pm = P[1]; d = unit([(.6 if i != 1 else -.6)*s, -.3, .5]); Sp(pm+d*.5, pm+d*2.4, .22, 'bark', fb, 0., seg=4)                           # cành con trên ngón
            Sp(wr+[-1.2*s, -1.2, .4], wr+[-3.6*s, -3.7, .6], .6, 'bark', f'Arm{n}3', .15, seg=6)
            for u, ang in ((.25, 50), (.55, -35), (.8, 70)):
                p = (sh*(1-u)+el*u); d = unit([np.cos(np.radians(ang))*s, .4, np.sin(np.radians(ang))*.9+.5]); Sp(p+d*1.2, p+d*4.6, .4, 'bark', arm, .12, seg=5, bend=[0, 0, .5])
                V, F = blade(p+d*4.4, p+d*6.4+[0, 0, .6], np.cross(d, [0, 0, 1.]), 1.0); g.add(V, F, 'moss', arm, 0., 0, smooth=False, orient=False)
            for u in (.3, .7):
                p = (el*(1-u)+wr*u); d = unit([.7*s, -.2, -.5]); Sp(p+d*1.1, p+d*4.0, .34, 'bark', arm, .12, seg=5)
        for c, hang, bone in (((10.8, -3.2, 11.4), 2.2, 'ArmL2'), ((-10.6, -2.6, 12.0), 1.8, 'ArmR2'), ((6.2, -.7, 25.2), 2.2, 'ManeL1')):
            Wd = {bone: 1.}; Tb([np.array(c)+[0, 0, hang], np.array(c)+[0, 0, .9]], [.07, .07], None, 'cream', Wd, 0., seg=4, cap0=False, cap1=False, tag='cord')
            E(c, (.95, .95, 1.15), 'red', Wd, .1, la=5, lo=10, tag='lantern')
            for dz in (1.15, -1.15): V, F = disc(np.array(c)+[0, 0, dz], (0, 0, 1), .5, .25, S(10, 6)); g.add(V, F, 'gold', Wd, 0.)
            Tb([np.array(c)+[0, 0, -1.3], np.array(c)+[0, 0, -2.3]], [.18, .1], None, 'red', Wd, 0., seg=4, cap0=False, tag='tassel')
        # ---- bờm tre gãy
        stalks = [('ManeC', (.4, -.9, 27.8), (.05, .1, 1.), 7.6, 0), ('ManeC', (-.7, -.7, 27.7), (-.2, .05, 1.), 4.6, 1), ('ManeL', (2.7, -1.3, 27.2), (.5, .1, 1.), 7.0, 2), ('ManeL', (3.9, -.4, 26.4), (.9, .25, .55), 5.4, 3),
                  ('ManeR', (-2.7, -1.3, 27.2), (-.5, .1, 1.), 6.6, 4), ('ManeR', (-3.9, -.4, 26.4), (-.9, .25, .55), 5.4, 5), ('ManeB', (.5, 1.5, 26.8), (.1, .7, .85), 5.8, 6), ('ManeB', (-1.0, 1.2, 26.6), (-.25, .8, .6), 4.6, 7)]
        for grp, base, d, L, sd in stalks:
            base = np.array(base); d = unit(d); k = max(6, int(L/.7)); pts = bez([base, base+d*L*.5+[0, -.1, 0], base+d*L+[d[0]*.4, d[1]*.4, -.2]], k)
            rads = np.linspace(.78, .55, k); node = [i % 4 == 3 for i in range(k-1)]; rads = rads*np.where(np.r_[node, False] | np.r_[False, node], 1.12, 1.); pals = []
            for i in range(k-1): pals += ['bark' if node[i] else 'bamboo']*(2*S(6, 6))
            pals += ['cream']*S(6, 6); W = C([grp+'1', grp+'2'], pts[-1], 1.4)
            V, F, rid, grv = loft(pts, rads, None, S(6, 6), (0, 1., 0), 0., 0., False, True, sd, 3, g.hull)
            if not g.hull:
                m = S(6, 6); top = np.arange(len(V)); top = (top >= (k-1)*m) & (top < k*m); jag = np.where(np.arange(len(V))[top] % 3 == 0, 1.05, np.where(np.arange(len(V))[top] % 3 == 1, .45, 0.)); V[top] += d*jag[:, None]
            g.add(V, F, pals if not g.hull else 'bamboo', W, .13, 0, tag='bamboo')
            for u, side, ln in ((.45, 1, 3.0), (.7, -1, 2.6), (.86, 1, 2.2)):
                if g.hull: break
                i = int(u*(k-1)); p = pts[i]; sdv = unit(np.cross(d, [0, 0, 1.]) if abs(d[2]) < .95 else [1., 0, 0])*side
                V, F = blade(p, p+sdv*ln*.8+d*ln*.5+[0, 0, -.6], d, .75); g.add(V, F, 'moss', W, 0., 0, smooth=False, orient=False)
        # ---- chân rễ chống (toạ độ tuyệt đối)
        g.off = np.zeros(3)
        for k in 'FMB':
            for s, n in sides:
                h, kn, an = leg_pts(k, s); lg = Chain(g, [f'Leg{k}{n}1', f'Leg{k}{n}2', f'Leg{k}{n}3'], an+unit(an-kn)*2.2, 1.8)
                out = unit([h[0], h[1]-.3, 0]); path = bez([h-out*.8, h*.6+kn*.4, kn, (kn+an)/2+out*.4, an], 12)
                Tb(path, np.interp(np.linspace(0, 1, 12), [0, .4, 1], [2.0, 1.6, .95]), None, 'bark', lg, .3, seg=10, ridge=.1, rough=.06, seed=31+ord(k)+s, cap0=False, cap1=True, tag='leg', plate=2)
                E(kn, (1.85, 1.8, 1.6), 'bark2', lg, .22, la=5, lo=10, tag='knee'); E(kn+[0, 0, 1.2], (1.4, 1.4, .55), 'moss', lg, 0., la=3, lo=8, tag='moss')
                E(an, (1.3, 1.25, 1.2), 'bark2', f'Leg{k}{n}3', 0., la=4, lo=8, tag='ankle'); E(an+[0, 0, -1.3], (1.9, 1.9, .7), 'bark', f'Leg{k}{n}3', .26, la=4, lo=10, tag='pad')
                for ta in (-52, 0, 52):
                    a = np.radians(ta); dd = unit([out[0]*np.cos(a)-out[1]*np.sin(a), out[0]*np.sin(a)+out[1]*np.cos(a), 0]); Sp(an+dd*.7+[0, 0, -.9], an+dd*3.3+[0, 0, -1.85], .62, 'bark2', f'Leg{k}{n}3', .16, seg=6)
    elif layer == 'dark':
        E((0, -4.3, 12.6), (1.5, 1.0, 2.1), 'purple', 'Trunk2', 0., la=5, lo=10, color=PAL['purple'][0], tag='core')   # lõi ác mộng
        def crystal(c, d, h, r, W, ol=0.):
            d = unit(d); Sp(np.asarray(c, float)-d*.3, np.asarray(c, float)+d*h, r, 'purple', W, ol, seg=6)
        for s, n in sides:
            sh, el, wr = H[f'Arm{n}1'], H[f'Arm{n}2'], H[f'Arm{n}3']
            for dx, dz, h in ((1.0, 2.4, 3.8), (-.6, 2.8, 2.6), (2.2, 1.4, 2.8)): crystal(sh+[dx*s, -.4, dz], [dx*s*.3, -.1, 1], h, .75, {f'Arm{n}1': 1}, .12)
            for u, h in ((.35, 2.6), (.75, 2.2)): crystal(sh*(1-u)+el*u+[0, .8, 1.3], [0, .35, 1], h, .6, {f'Arm{n}2': 1})
            crystal(el+[.2*s, .4, 1.8], [.5*s, .1, 1], 3.0, .7, {f'Arm{n}2': 1}, .1)
            Tb(helix(sh, el, 1.75, 1.8, 14), np.linspace(.42, .34, 28), None, 'void', C([f'Arm{n}1', f'Arm{n}2', f'Arm{n}3'], wr+[0, -5, -4.5], 1.8), 0., seg=6, cap0=False, cap1=False, tag='vine')
            for dx in (-1, 1): crystal(H['Head']+[3.4*s*.9, -1.0+dx*1.0, 3.9+dx*.4], [s*.8, 0, 1], 3.0, .62, 'Head')
        for dx, dz, h in ((-1.8, 1.4, 4.2), (1.6, 2.2, 3.6), (0, -.4, 3.4), (-3.0, -1.8, 3.0), (3.0, -2.0, 3.0), (.2, 4.0, 3.8)): crystal([dx, 3.4, 15.0+dz+3.0], [dx*.1, .9, .6], h, .8, trunk, .12)
        for a in np.linspace(.4, 2*np.pi-.4, 7): crystal([np.cos(a)*2.4, -4.45, 12.6+np.sin(a)*3.3], [np.cos(a)*.5, -.7, np.sin(a)*.5], 1.5, .42, 'Trunk2')
        g.off = np.zeros(3)
        for k in 'FMB':
            for s, n in sides:
                h, kn, an = leg_pts(k, s); crystal(kn+[0, 0, 1.4], [0, 0, 1], 2.0, .6, {f'Leg{k}{n}2': 1})
    else:  # bloom
        def flower(c, nrm, W, r=.9):
            nrm = unit(nrm); u = unit(np.cross(nrm, [0, 0, 1.]) if abs(nrm[2]) < .95 else [1., 0, 0]); v = np.cross(nrm, u); c = np.asarray(c, float)
            for i in range(5):
                a = 2*np.pi*i/5; d = u*np.cos(a)+v*np.sin(a); V, F = blade(c+d*.15, c+d*r+nrm*.1, np.cross(d, nrm), r*.8); g.add(V, F, 'petal', W, 0., 0, smooth=False, orient=False)
            E(c+nrm*.12, (.3, .3, .22), 'gold', W, 0., la=3, lo=5, color=PAL['gold'][1])
        def lf(c, d, W, ln=1.7):
            d = unit(d); sd = unit(np.cross(d, [0, 0, 1.]) if abs(d[2]) < .95 else [1., 0, 0]); V, F = blade(c, np.asarray(c)+d*ln, sd, ln*.5); g.add(V, F, 'leaf', W, 0., 0, smooth=False, orient=False)
        for s, n in sides:
            sh, el, wr = H[f'Arm{n}1'], H[f'Arm{n}2'], H[f'Arm{n}3']; arm = C([f'Arm{n}1', f'Arm{n}2', f'Arm{n}3'], wr+[0, -5, -4.5], 1.8)
            for u in np.linspace(.0, 1.0, 6):
                p = (sh*(1-u)+el*u) if u < .5 else (el*(1-(u-.5)*2)+wr*((u-.5)*2)); rr = 2.0 if u < .5 else 1.6; ang = rng.uniform(.3, 2.6)
                d = unit([np.cos(ang)*s*.7, -.2+np.sin(ang)*.3, np.sin(ang)+.2]); flower(p+d*rr, d, arm, .85 if u < .5 else .7)
                for j in range(2): lf(p+d*rr*.9, unit(d+rng.uniform(-.7, .7, 3)), arm, rng.uniform(1.4, 2.2))
            for dx, dz in ((0, 3.2), (1.6, 2.6), (-1.4, 2.8)): flower(sh+[dx*s, -.4, dz], [dx*s*.2, -.1, 1], {f'Arm{n}1': 1}, 1.0)
            for i in range(6): lf(sh+[rng.uniform(-1.5, 1.5), rng.uniform(-1, .8), 2.5], [rng.uniform(-.8, .8), rng.uniform(-.6, .6), 1], {f'Arm{n}1': 1}, rng.uniform(1.6, 2.4))
            for dx, dz in ((.8, 2.0), (-.9, 1.2)): flower(H['Head']+[3.4*s+dx*s*.2, -1.4, 4.7+dz], [s*.8, 0, 1], 'Head', .85)
        for grp, tip in (('ManeC', (0, -.3, 30.2)), ('ManeL', (4.6, -.6, 29.0)), ('ManeR', (-4.6, -.6, 29.0)), ('ManeB', (0, 3.4, 28.2))):
            for j in range(3): p = np.array(tip)+rng.uniform(-.7, .7, 3)+[0, 0, -rng.uniform(.3, 2.8)]; lf(p, [rng.uniform(-1, 1), rng.uniform(-.5, .5), .5], f'{grp}2', 2.2)
        for dx, dz in ((-2.0, 1.0), (1.8, 2.8), (0, -1.0), (-3.0, -3.2), (3.0, -2.4)): flower([dx, -4.6, 14.5+dz+2.4], [dx*.1, -1, .2], trunk, 1.0)
        flower((0, -5.0, 12.6), (0, -1, .1), 'Trunk2', 2.1)              # hoa nở thay chỗ lõi ác mộng
        for x, y, z, r in ((10.4, -.8, 31.2, 1.7), (7.4, .5, 33.2, 1.6), (13.4, 0, 28.0, 1.4), (12.6, .6, 32.4, 1.3), (8.6, .4, 29.2, 1.5)):
            for s in (1, -1): flower((x*s, y, z), (.25*s, -1, .55), trunk, r)
        for x, z, r in ((0, 33.0, 1.7), (4.4, 31.0, 1.5), (-4.4, 31.4, 1.5)): flower((x, 2.6, z), (x*.05, -1, .8), 'Head', r)
        for x in (-1.2, 0, 1.2): flower([x*1.2, -3.0, 28.0], [0, -.3, 1], 'Head', .9)
        for dx, dz in ((-4.6, 22.2), (4.6, 22.0), (0, 15.0)): flower([dx, -4.2 if dx else -6.2, dz], [dx*.12, -1, .15], 'Head', .85)
        g.off = np.zeros(3)
        for k in 'FMB':
            for s, n in sides:
                h, kn, an = leg_pts(k, s); lf(kn+[0, 0, 1.6], [s*.4, 0, 1], f'Leg{k}{n}2', 1.9); flower(kn+[0, 0, 1.9], [0, 0, 1], f'Leg{k}{n}2', .7)

def helix(a, b, radius, turns, n):
    """đường xoắn quanh đoạn a-b"""
    a, b = np.asarray(a, float), np.asarray(b, float); t = np.linspace(0, 1, n*2); d = unit(b-a); u = unit(np.cross(d, [0, 0, 1.])); v = np.cross(d, u); ang = 2*np.pi*turns*t
    return a+(b-a)*t[:, None]+(u*np.cos(ang)[:, None]+v*np.sin(ang)[:, None])*radius
