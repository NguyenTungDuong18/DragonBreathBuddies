"""Mộc Tinh: cây cổ thụ nghìn năm biết đi, đứng trên chân rễ chống như rừng đước. Các lớp chung một bộ xương:
 body  = thân nhiều gốc xoắn, đầu mặt, hàm, trống đồng vỡ      limbs = tay, vuốt, sáu chân rễ
 crown = sừng cành, cành lưng, tre gãy, lá rách, rêu rủ, râu rễ, nấm
 dark  = dây gai ác mộng quấn thân (vỡ ra lúc thanh tẩy)       eyes = lửa mắt, họng, lõi ngực (Neon)
 cracks = mạch tím trong khe nứt, hiện khi dưới nửa máu (Neon)  bloom = lá non, hoa (nở lúc thanh tẩy)
Hệ trục Blender: trước -Y, trên +Z, trái của boss là +X. Bảng BODY ghi toạ độ chưa nâng DZ, phần nặn dùng toạ độ tuyệt đối."""
import numpy as np
from boss_geo import *
from sculpt import *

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
        ('Beard1', 'Jaw', (0, -6.0, 18.4)), ('Beard2', 'Beard1', (0, -6.2, 16.2)), ('BeardL', 'Jaw', (2.8, -5.0, 18.6)), ('BeardR', 'Jaw', (-2.8, -5.0, 18.6)),
        ('SnapL', 'Head', (8.6, -1.2, 31.4)), ('SnapR', 'Trunk3', (-7.2, 3.8, 24.4)),
        ('EyeL', 'Head', (2.55, -5.6, 24.62)), ('EyeR', 'Head', (-2.55, -5.6, 24.62)), ('Core', 'Trunk2', (0, -4.3, 12.8))]     # hai cành gãy gục khi dưới nửa máu
def bones():
    B = [(n, p, tuple(np.array(h)+[0, 0, DZ])) for n, p, h in BODY]
    for s, n in ((1, 'L'), (-1, 'R')):
        for nm, p, h in ((f'Arm{n}1', 'Trunk3', (5.0*s, -.4, 18.6)), (f'Arm{n}2', f'Arm{n}1', ((10.4-ARMX)*s, -2.4, 14.6)), (f'Arm{n}3', f'Arm{n}2', ((11.9-ARMX)*s, -9.6, 8.9)),
                         (f'Finger{n}1', f'Arm{n}3', ((13.45-ARMX)*s, -11.3, 8.4)), (f'Finger{n}2', f'Arm{n}3', ((12.0-ARMX)*s, -12.1, 8.2)), (f'Finger{n}3', f'Arm{n}3', ((10.55-ARMX)*s, -11.5, 8.3))):
            B.append((nm, p, tuple(np.array(h)+[0, 0, DZ])))
    for k in 'FMB':
        for s, n in ((1, 'L'), (-1, 'R')):
            h, kn, an = leg_pts(k, s); B += [(f'Leg{k}{n}1', 'Root', tuple(h)), (f'Leg{k}{n}2', f'Leg{k}{n}1', tuple(kn)), (f'Leg{k}{n}3', f'Leg{k}{n}2', tuple(an))]
    return B

def braid(ch, path, R, W, n=4, turns=.6, seed=0, spread=.5, thick=.6, step=.7, phase=0., **kw):
    """n thân xoắn bện quanh path; R[] là bán kính chung"""
    path = np.asarray(path, float); L = np.linalg.norm(np.diff(path, axis=0), axis=1).sum(); m = max(5, int(L/step)); p = bez(path, m); R = np.interp(np.linspace(0, 1, m), np.linspace(0, 1, len(R)), R); t = Tube(p, R, W, raw=True); rng = np.random.default_rng(seed)
    for i in range(n):
        a = phase+2*np.pi*(i/n+turns*np.linspace(0, 1, m))+.25*np.sin(np.linspace(0, 5, m)+i*2.1); f = rng.uniform(.82, 1.2); o = R*spread*(1.08-.1*f)
        ch.tube(p+(t.U*np.cos(a)[:, None]+t.B*np.sin(a)[:, None])*o[:, None], R*thick*f*(1+.1*np.sin(np.linspace(0, 9, m)+i)), W, seed=seed+i, raw=True, **kw)

SIDES = ((1, 'L'), (-1, 'R')); CAV = np.array([0, -4.3, 14.6])                       # tâm hốc ngực
EYE = np.array([2.65, -6.2, 26.5])                                               # tâm hốc mắt trái
HORNS = {1: [(3.0, -2.2, 29.6), (5.6, -2.4, 31.4), (8.6, -1.2, 33.2), (11.6, .2, 35.8), (12.4, -.8, 39.2)],
         -1: [(-3.0, -2.2, 29.6), (-5.8, -2.6, 31.0), (-9.0, -1.6, 32.0), (-12.2, -.4, 34.0), (-14.2, -1.6, 37.2), (-13.4, -3.0, 40.2)]}
BOUGH = {1: [(2.4, 3.0, 19.0), (5.4, 4.8, 23.8), (9.0, 4.6, 27.8), (12.6, 3.2, 30.0), (15.2, 1.8, 30.6)],
         -1: [(-2.4, 3.0, 19.0), (-5.0, 4.4, 23.4), (-7.2, 3.8, 26.2), (-9.2, 4.6, 30.0), (-9.8, 3.6, 33.6)]}
CRACKS = [('Trunk', [(1.9, -4.6, 17.4), (2.7, -4.7, 18.9), (2.2, -4.8, 20.2), (3.4, -4.4, 21.6)]), ('Trunk', [(-1.8, -4.7, 17.6), (-2.9, -4.6, 18.6), (-3.1, -4.4, 20.4)]), ('Trunk', [(-2.0, -4.4, 12.0), (-3.0, -3.8, 10.6), (-2.6, -4.2, 9.0)]),
          ('Trunk', [(2.0, -4.3, 11.8), (2.6, -4.2, 10.2), (3.6, -3.4, 8.8)]), ('Trunk', [(4.2, -1.2, 16.6), (4.4, .6, 15.0), (3.8, 1.8, 13.2)]), ('Trunk', [(-4.4, -.6, 16.8), (-4.2, 1.2, 15.2), (-4.0, .4, 13.0)]), ('Trunk', [(.6, 4.2, 20.0), (-.6, 4.4, 17.0), (.8, 4.2, 14.0)]),
          ('Head', [(2.9, -6.6, 27.8), (3.4, -6.0, 29.4), (2.6, -5.4, 30.6)]), ('Head', [(-3.7, -6.0, 25.2), (-4.6, -4.9, 24.0), (-4.4, -4.6, 22.6)]), ('Head', [(-1.2, -7.1, 28.4), (-2.0, -7.6, 27.8), (-3.2, -7.0, 28.6), (-3.8, -5.8, 29.8)]), ('Head', [(1.6, -7.2, 24.6), (2.6, -6.9, 24.2), (3.2, -6.6, 23.2)]), ('Head', [(3.9, -5.6, 25.4), (4.6, -4.8, 24.6), (4.3, -4.7, 23.0)])]

DRUM = np.array([.15, -6.75, 30.0]); DRUM_R = rot(68, 0, 0)@rot(0, 0, 9)                                            # trống đồng vỡ trên trán

class Boss:
    """nặn một lần, xuất nhiều mức"""
    def __init__(s, quick=1.):
        s.b = bones(); s.H = {n: np.array(h) for n, _, h in s.b}; s.q = quick; s.g = Bones(s.b); s.ribs = []
        s.trunkW = s.C(['Root', 'Trunk1', 'Trunk2', 'Trunk3'], (0, -1.6, 23.6), 2.0); s.armW = {n: s.C([f'Arm{n}1', f'Arm{n}2', f'Arm{n}3'], s.H[f'Arm{n}3']+[0, -2.6, -2], 1.7) for _, n in SIDES}
        s.chunks = dict(trunk=s.trunk(), head=s.head(), jaw=s.jaw(), **{f'arm{n}': s.arm(x, n) for x, n in SIDES}, **{f'leg{k}{n}': s.leg(k, x, n) for k in 'FMB' for x, n in SIDES}, horns=s.horns(), beard=s.beard(), belly=s.belly())
        s.field = coarse(s.chunks.values(), (-19, -20, -1), (19, 11, 42))
    def C(s, names, end, blend=1.2): return Chain(s.g, names, end, blend)
    # ---------------------------------------------------------------- thân
    def trunk(s):
        c = Chunk(.15*s.q); c.glow = [(CAV, 5.5)]; W = s.trunkW; path = [(0, .8, 7.0), (0, .6, 9.4), (0, .4, 12.0), (0, .3, 15.2), (0, -.3, 18.6), (0, -.9, 21.8), (0, -1.4, 24.2)]; R = [3.0, 4.1, 3.9, 3.9, 4.9, 4.7, 3.6]
        c.tube(path, np.array(R)*.62, W, 'dark', bark=.1); braid(c, path, R, W, 8, .42, 3, .66, .43, bark=.2, k=.3)
        for x, n in SIDES:                                                       # cơ ngực, bả vai: rễ lớn bám từ thân lên vai
            sh = s.H[f'Arm{n}1']; ws = lambda V, n=n: (lambda t: W(V)*(1-t[:, None])+s.armW[n](V)*t[:, None])(.75*sstep((np.abs(V[:, 0])-3.6)/3.2))
            for a, b, m, r, sd in (((1.2, -3.6, 12.2), (3.4, -4.6, 17.0), (5.8, -2.6, 20.6), .95, 31), ((.5, -4.2, 18.6), (2.8, -4.7, 20.4), (6.0, -1.8, 22.0), .9, 33), ((3.2, 1.6, 12.0), (5.2, 1.6, 17.0), (6.2, .6, 21.4), 1.1, 35), ((1.2, 3.6, 16.0), (3.4, 4.4, 20.6), (6.2, 1.4, 22.6), 1.25, 37), ((.2, 2.4, 23.4), (2.8, 2.6, 24.2), (5.6, .4, 22.8), 1.1, 39)):
                c.tube([np.array(q)*[x, 1, 1] for q in (a, b, m)], [r*.6, r*1.1, r*.9], ws, seed=sd+(x < 0), bark=.18, k=.3)
            c.ball(sh+[.1*x, 0, .7], (2.7, 2.6, 2.5), ws, seed=41+(x < 0), bark=.24, k=.6, moss=1.4)
        for q, r in (((-3.6, -2.6, 13.0), 1.25), ((3.9, 2.0, 14.4), 1.4), ((-3.6, 2.6, 18.0), 1.3), ((3.2, -3.4, 10.4), 1.0), ((-1.2, 4.2, 12.0), 1.4)): c.ball(q, (r, r, r*1.15), W, seed=int(abs(q[0])*9), bark=.22, k=.5)
        for i in range(17):                                                      # đáy thân: rễ khí tua tủa, dài ngắn lệch nhau
            a = np.radians(i*137.5); d = np.array([np.sin(a), -np.cos(a), 0]); ln = (5.6, 3.0, 4.4, 6.0, 2.4)[i % 5]; k = 3.7*np.sqrt((i+2)/19); w = .5*np.sin(i*2.2)
            c.tube([d*k+[0, .5, 9.0], d*(k*1.12)+[0, .5, 6.9], d*(k*.95)+[w, .5+w*.6, 6.6-ln*.45], d*(k*1.1)+[-w*.6, .5, 6.9-ln]], [1.0, .72, .36, .05], 'Root', 'root' if i % 3 else 'dark', bark=.13, seed=i, k=.3)
        for i in range(16):                                                      # vành hốc ngực: thớ gỗ rách, bị xé từ trong ra
            a = 2*np.pi*i/16; d = np.array([np.cos(a), 0, np.sin(a)]); p = CAV+d*[2.15, 0, 3.0]; out = .75+.5*np.sin(i*2.7); c.tube([p+d*.9+[0, .8, 0], p+d*.35+[0, -.35, 0], p+d*(.2-.25*np.sin(i*1.9))+[0, -.6-out, 0]], [.62, .46, .07], 'Trunk2', 'dark', bark=.08, seed=50+i, k=.3)
        for x, n in SIDES:                                                       # nan sườn gãy khép hờ trước lõi; choáng thì bật ra (DoorL, DoorR)
            for dz, ln in ((1.7, 1.5), (.35, 1.05), (-1.0, 1.35)): s.ribs.append((n, [(2.5*x, -4.7, CAV[2]+dz), (1.75*x, -6.2, CAV[2]+dz*.95+.2), ((2.2-ln)*x, -6.35, CAV[2]+dz*.8)]))
        c.hole(CAV+[0, .1, 0], (1.95, 2.5, 2.8)); c.hole((-3.9, 1.2, 10.8), (1.0, 1.1, 1.3)); c.hole((3.3, 3.4, 18.4), (1.1, 1.4, 1.5)); c.hole((-4.7, -1.6, 15.2), (.9, .8, 1.2))
        for w, p in CRACKS:
            if w == 'Trunk': c.crack(p, [.1, .3, .26, .06], W)
        return c
    def belly(s):
        """khối rễ nặng dưới bụng và sau lưng, lấp khoảng trống giữa sáu chân"""
        c = Chunk(.16*s.q); c.ball((0, 3.4, 9.2), (3.7, 3.1, 3.2), 'Root', 'dark', bark=.22, k=.6, seed=7); c.ball((0, -.2, 8.0), (3.4, 3.0, 1.9), 'Root', 'dark', bark=.2, k=.6, seed=9)
        for i, (P, r) in enumerate((([(0, 3.0, 12.4), (0, 6.3, 9.6), (.5, 7.6, 5.2), (-.4, 8.4, 1.0)], (1.7, 2.0, 1.2, .1)), ([(1.6, 2.6, 11.6), (3.0, 5.2, 8.6), (2.4, 6.4, 4.6), (3.2, 6.6, .9)], (1.3, 1.5, .95, .1)), ([(-1.6, 2.6, 11.6), (-3.1, 5.0, 8.4), (-2.2, 6.2, 4.4), (-2.6, 7.2, 1.2)], (1.3, 1.5, .9, .1)), ([(3.0, .8, 10.0), (4.2, 1.6, 7.4), (3.4, 2.2, 4.0), (4.0, 2.4, 1.4)], (1.1, 1.1, .7, .08)), ([(-3.0, .8, 10.0), (-4.1, 1.8, 7.2), (-3.6, 2.4, 3.6), (-4.0, 2.0, 1.0)], (1.1, 1.1, .7, .08)))): braid(c, P, r, 'Root', 3, .5*(-1)**i, 400+i*9, .45, .62, bark=.2, k=.25)
        for i in range(11):                                                      # rễ rủ gần chạm đất, dài ngắn lệch nhau
            a = np.radians(i*137.5+40); d = np.array([np.sin(a), -np.cos(a), 0]); k = 3.3*np.sqrt((i+1)/11); z = (.7, 2.6, 1.3, 3.4, .9)[i % 5]; w = .6*np.sin(i*2.6); c.tube([d*k*.8+[0, .3, 8.6], d*k*1.1+[w*.4, .3, 6.0], d*k+[w, .3+w*.5, 3.6], d*k*1.15+[-w*.5, .3, z]], (1.0, .8, .52, .05), 'Root', 'root' if i % 3 else 'bark', bark=.16, seed=440+i, k=.2)
        return c
    # ---------------------------------------------------------------- đầu: gỗ khắc, không phải mặt người
    def head(s):
        c = Chunk(.115*s.q); c.glow = [(EYE*[x, 1, 1], 2.4) for x in (1, -1)]; H = 'Head'; c.ball((0, -1.8, 26.4), (4.5, 4.0, 5.0), H, 'dark', bark=.12, seed=3); c.ball((0, -.4, 23.4), (3.9, 3.4, 3.0), {'Head': .7, 'Trunk3': .3}, 'dark', bark=.12)
        for x, n in SIDES:
            m = lambda *P: [np.array(q, float)*[x, 1, 1] for q in P]
            for P, r, sd in ((((.7, -3.0, 31.0), (1.3, -5.6, 29.6), (1.0, -6.6, 28.0), (.75, -7.0, 26.4)), (.8, .85, .7, .55), 61), (((2.2, -2.0, 31.2), (3.4, -4.4, 30.0), (4.5, -4.6, 28.0), (5.0, -3.6, 25.0), (4.4, -2.0, 22.0)), (.9, .95, .9, .9, .6), 63), (((3.4, .4, 31.0), (4.9, -1.2, 28.8), (5.2, -.8, 25.4), (4.4, .4, 21.8)), (1., 1.05, 1.05, .7), 65), (((2.0, 1.8, 31.0), (3.4, 2.4, 28.0), (3.0, 2.6, 24.0)), (1.2, 1.3, 1.1), 67)):
                c.tube(m(*P), r, H, seed=sd+(x < 0), bark=.17, k=.28)                        # thớ chạy từ đỉnh sọ vòng quanh hốc mắt
            c.tube(m((5.0, -3.0, 25.4), (4.7, -5.0, 24.9), (3.4, -6.5, 24.5), (1.9, -7.0, 24.0), (1.25, -6.9, 23.0)), (.7, 1.0, .95, .62, .3), H, seed=71+(x < 0), bark=.17, k=.3)              # gò má gồ
            c.tube(m((4.9, -3.2, 24.6), (4.5, -5.1, 23.4), (4.0, -5.4, 22.0), (3.7, -5.0, 20.8)), (.6, .7, .55, .1), H, seed=73+(x < 0), bark=.12, k=.25)                                     # gân kéo xuống khóe miệng
            c.tube(m((.35, -6.9, 23.9), (1.6, -7.3, 23.5), (3.0, -6.7, 22.9), (4.1, -5.6, 21.6)), (.34, .42, .36, .2), H, 'bark', seed=75+(x < 0), bark=.1, k=.22)                              # môi trên trễ xuống
            c.tube(m((5.7, -3.2, 29.6), (4.4, -6.0, 29.0), (2.6, -7.4, 27.9), (.95, -7.9, 26.75), (.5, -7.6, 26.0)), (.75, 1.15, 1.1, .85, .3), f'Brow{n}', seed=77+(x < 0), bark=.24, k=.24)  # mày: hai rễ lớn chụm lại thành chữ V
            c.tube(m((5.2, -4.0, 28.5), (3.9, -6.2, 28.0), (2.2, -7.3, 27.2)), (.35, .55, .3), f'Brow{n}', 'root', seed=79+(x < 0), bark=.1, k=.18)
            c.tube(m((.95, -6.9, 25.7), (2.3, -7.1, 25.2), (3.7, -6.2, 25.35), (4.5, -5.2, 26.4)), (.2, .3, .3, .18), H, 'dark', seed=81, bark=.06, k=.2)                                      # bọng mắt
            c.hole(EYE*[x, 1, 1]+[0, .1, 0], (1.65, 2.1, 1.05), R=rot(0, -x*24, 0), k=.22)
        c.tube([(0, -6.6, 28.4), (0, -7.6, 26.8), (.1, -8.5, 25.4), (.05, -8.9, 24.5)], (.55, .72, .85, .55), H, seed=85, bark=.17, k=.25)                                                  # mũi: cành gãy khoằm
        for x in (1, -1): c.tube([(.35*x, -7.6, 25.4), (.95*x, -7.7, 24.7), (.8*x, -7.1, 24.1)], (.35, .52, .25), H, seed=87+x, bark=.08, k=.2); c.hole((.55*x, -8.2, 24.2), (.3, .55, .32), k=.1)
        c.hole((0, -6.3, 22.1), (3.7, 3.4, 1.15), k=.25)
        rng = np.random.default_rng(5)
        for i in range(17):                                                      # đỉnh sọ: thân gãy ngang, dăm nhọn dựng lởm chởm
            a = 2*np.pi*i/17; d = np.array([np.sin(a)*3.4, np.cos(a)*2.9-.6, 0]); h = rng.uniform(1.8, 5.2)*(1.0 if np.cos(a) > -.3 else .4); c.tube([d+[0, 0, 29.4], d*1.1+[0, 0, 30.9], d*(1.14+rng.uniform(-.1, .22))+[rng.uniform(-.3, .3), 0, 31+h]], (.85, .62, .05), H, 'bark' if i % 3 else 'pale', seed=90+i, bark=.12, k=.25)
        for x, a in ((1, 25), (-1, -20), (1, 118), (-1, -125)):                  # rễ kẹp vành trống đồng
            d = np.array([np.sin(np.radians(a)), 0, np.cos(np.radians(a))]); q = DRUM+DRUM_R@[d[0], d[2], 0]*2.3; c.tube([q+[0, 1.2, 0], q+DRUM_R@[0, 0, .1], DRUM+DRUM_R@[d[0]*1.3, d[2]*1.3, .32]], (.5, .4, .1), H, 'root', bark=.08, seed=130+abs(a), k=.2)
        for w, p in CRACKS:
            if w == 'Head': c.crack(p, [.08, .3, .26, .05], H)
        return c
    def jaw(s):
        c = Chunk(.115*s.q); J = 'Jaw'
        c.tube([(4.4, -1.6, 23.0), (4.2, -4.4, 21.6), (2.9, -6.5, 20.7), (0, -7.4, 20.3), (-2.9, -6.5, 20.7), (-4.2, -4.4, 21.6), (-4.4, -1.6, 23.0)], (.7, .95, 1.05, 1.2, 1.05, .95, .7), J, seed=101, bark=.2, k=.3); c.ball((0, -4.2, 19.9), (3.2, 2.9, 1.1), J, 'dark', seed=103, bark=.14)
        for x, l in ((-.9, 2.2), (.25, 3.2), (1.2, 1.8)): c.tube([(x, -6.9, 20.4), (x*1.1, -8.0, 19.3), (x*1.2, -8.2, 19.2-l)], (.8, .7, .06), J, seed=105+int(x*9), bark=.16, k=.25)      # cằm: ba rễ nhọn chìa ra
        c.crack([(1.3, -7.9, 21.2), (1.9, -8.0, 20.3), (1.4, -8.2, 19.5), (2.0, -7.6, 18.6)], [.06, .26, .22, .04], J)
        for i, x in enumerate((-3.4, -2.2, -1.2, 1.3, 2.3, 3.5)): c.tube([(x, -6.4+abs(x)*.35, 21.0), (x*1.02, -7.0+abs(x)*.36, 19.9), (x*.92, -6.4+abs(x)*.3, 18.4)], (.35, .6, .25), J, seed=107+i, bark=.12, k=.25)
        return c
    def beard(s):
        """râu rễ và rễ rủ hai má"""
        c = Chunk(.13*s.q); rng = np.random.default_rng(8); bd = s.C(['Beard1', 'Beard2'], (0, -6.6, 13.6), 1.2)
        for i, x in enumerate(np.linspace(-3.1, 3.1, 13)):
            ln = (6.4-abs(x)*1.1)*rng.uniform(.72, 1.15); w = rng.uniform(-.5, .5); y = -7.3+abs(x)*.42+(.5 if i % 2 else 0); c.tube([(x*.95, y+.9, 20.0), (x, y-.2, 18.8), (x*.92+w, y-.1, 18.8-ln*.45), (x*.75-w*.6, y+.5, 18.8-ln*.8), (x*.62+w, y+.1, 18.8-ln)], (.5, .46, .36, .2, .04), bd, 'bark' if i % 3 else 'dark', bark=.13, k=.12, seed=120+i, cell=.6)
        for x, n in SIDES:
            for j, (dx, ln) in enumerate(((0, 6.2), (.7, 4.2), (-.7, 3.4))): c.tube([((4.0+dx*.4)*x, -4.9, 22.0), ((4.5+dx)*x, -5.7, 20.2), ((4.2+dx*1.3)*x, -5.6, 20.2-ln*.5), ((4.5+dx)*x, -5.2, 20.2-ln)], (.4, .46, .28, .04), f'Beard{n}', 'root', bark=.1, k=.14, seed=140+j, cell=.6)
        return c
    # ---------------------------------------------------------------- tay, chân
    def arm(s, x, n):
        c = Chunk(.15*s.q); sh, el, wr = (s.H[f'Arm{n}{i}'] for i in (1, 2, 3)); W = s.armW[n]; sd = 160 if x > 0 else 190
        braid(c, [sh+[0, 0, .4], sh*.5+el*.5+[.3*x, 0, .7], el], (2.0, 1.75, 1.6), W, 4, .55*x, sd, .52, .6, bark=.22, k=.28); c.ball(el+[.2*x, .2, .1], (1.7, 1.7, 1.75), W, seed=sd+5, bark=.26, k=.45, moss=1.4)
        braid(c, [el, el*.55+wr*.45+[.6*x, -.2, .7], wr], (1.6, 1.95, 1.5, .98), W, 5, .6*x, sd+10, .55, .52, bark=.22, k=.24)
        hand = f'Arm{n}3'; c.ball(wr+[-.85*x, .1, .15], (.62, .7, .6), hand, bark=.1, k=.15, seed=sd+15, moss=1.4)                                          # mắt cá cổ tay
        for i, (kn, p1, p2, tip) in enumerate((((1.55, -1.7, -.5), (2.3, -4.0, -1.0), (2.5, -5.6, -3.4), (1.9, -6.6, -6.4)), ((.1, -2.5, -.7), (.35, -5.1, -1.2), (.3, -6.9, -3.8), (-.3, -7.9, -7.2)), ((-1.35, -1.9, -.6), (-1.95, -4.1, -1.2), (-2.3, -5.7, -3.5), (-2.3, -6.6, -6.2)))):
            kn, p1, p2, tip = (wr+np.array(q)*[x, 1, 1] for q in (kn, p1, p2, tip)); fb = f'Finger{n}{i+1}'; fw = lambda V, fb=fb, y=kn[1]: (lambda t: s.g.w(fb, V)*t[:, None]+s.g.w(hand, V)*(1-t[:, None]))(sstep((y+.45-V[:, 1])/.9))
            c.tube([wr+[(kn-wr)[0]*.35, .5, .1], (wr+kn)/2+[0, -.1, .4], kn], (.8, .8, .74), hand, bark=.14, k=.16, seed=sd+16+i)                          # gân mu bàn tay, giữa các gân là rãnh
            for a, b, r0, r1 in ((kn, p1, .8, .62), (p1, p2, .68, .52)): c.tube([a, a*.5+b*.5+[0, 0, .08], b], (r0, r0*.8, r1), fw, bark=.12, k=.1, seed=sd+20+i, cell=.6)
            for q, rr in ((kn, 1.05), (p1, .93), (p2, .74)): c.ball(q+[0, 0, .14], (rr, rr*.92, rr*.95), fw, bark=.15, k=.09, seed=sd+24+i, moss=1.3)            # đốt ngón
            c.tube([p2, p2*.55+tip*.45+[0, -.35, .1], tip], (.54, .46, .03), fw, 'pale', bark=.05, k=.08, seed=2)                                              # vuốt gỗ mòn nhẵn
        t0, t1, t2 = (wr+np.array(q)*[x, 1, 1] for q in ((-1.0, -.7, -.3), (-2.9, -2.0, -1.0), (-3.3, -3.8, -3.0))); c.tube([t0, (t0+t1)/2+[0, 0, .2], t1], (.75, .6, .5), hand, bark=.14, k=.15, seed=sd+30); c.ball(t1, (.74, .74, .7), hand, bark=.14, k=.09, seed=sd+31); c.tube([t1, (t1+t2)/2+[0, -.4, .1], t2], (.48, .4, .03), hand, 'pale', bark=.05, k=.08, seed=4)       # ngón cái
        for u, d, ln, r in ((.2, (.5, .5, .9), 3.0, .6), (.55, (.9, .2, .6), 4.2, .55), (.85, (.6, .7, .7), 2.6, .6)):         # cành gãy đâm ra
            p = sh*(1-u)+el*u; d = unit(np.array(d)*[x, 1, 1]); c.tube([p+d*.8, p+d*ln*.6+[0, 0, .2], p+d*ln+[0, 0, .7]], (r, r*.7, .06), W, bark=.12, seed=sd+40+int(u*9))
        for u, d, ln in ((.05, (.5, 1., .3), 4.2), (.3, (.9, .5, .1), 2.6), (.6, (.8, .1, -.7), 2.2)):
            p = el*(1-u)+wr*u; d = unit(np.array(d)*[x, 1, 1]); c.tube([p+d*.8, p+d*ln*.6, p+d*ln+[0, 0, .5]], (.62, .42, .05), W, bark=.12, seed=sd+50+int(u*9))
        c.crack([el+[.4*x, -.6, 1.5], el*.65+wr*.35+[.9*x, -.3, 2.0], el*.3+wr*.7+[.2*x, -.2, 1.9], wr+[.3*x, -.8, 1.0]], [.06, .28, .22, .05], W)
        for u, ln in ((.12, 3.4), (.3, 2.2), (.5, 4.0), (.72, 2.6)): p = el*(1-u)+wr*u+[.3*x*np.sin(u*20), 0, -1.2]; c.tube([p+[0, 0, .4], p+[.2, 0, -ln*.5], p+[-.1, .2, -ln]], (.3, .16, .03), W, 'root', bark=.05, k=.2, seed=3)
        return c
    def leg(s, k, x, n):
        c = Chunk(.15*s.q); h, kn, an = (s.H[f'Leg{k}{n}{i}'] for i in (1, 2, 3)); W = s.C([f'Leg{k}{n}{i}' for i in (1, 2, 3)], an+unit(an-kn)*2.2, 1.6); out = unit([h[0], h[1]-.3, 0]); sd = 200+ord(k)*3+(x < 0); side = np.array([-out[1], out[0], 0])
        braid(c, [h-out*1.4+[0, 0, -.4], h*.55+kn*.45+[0, 0, .7], kn+[0, 0, .1], (kn+an)/2+out*.7, an+[0, 0, .3]], (1.9, 1.8, 1.65, 1.35, 1.15), W, 4, .7*x, sd, .52, .56, bark=.22, k=.28)
        c.ball(kn+[0, 0, .3], (1.5, 1.5, 1.35), W, bark=.28, seed=sd+4, k=.45, moss=1.5); c.tube([kn+[0, 0, .8], kn+out*1.2+[0, 0, 2.6], kn+out*1.7+[0, 0, 4.0]], (.8, .5, .05), W, bark=.14, seed=sd+6)                    # gai gối
        mid = (kn+an)/2; c.crack([kn+out*1.3+[0, 0, -.6], mid+out*1.5+side*.5+[0, 0, 1.2], mid+out*1.4-side*.3+[0, 0, -1.2], an+out*1.0+[0, 0, 1.6]], [.06, .26, .2, .04], W)
        for i, (ta, ln) in enumerate(((-105, 2.6), (-58, 3.6), (-16, 4.3), (27, 3.9), (70, 3.3), (125, 2.4))):                                                                             # rễ bám đất
            a = np.radians(ta); d = np.array([out[0]*np.cos(a)-out[1]*np.sin(a), out[0]*np.sin(a)+out[1]*np.cos(a), 0]); sv = np.array([-d[1], d[0], 0])*.5*np.sin(i*2.3)
            c.tube([an+[0, 0, 1.4], an+d*.9+[0, 0, .1], an*[1, 1, 0]+d*ln*.6+sv+[0, 0, .5], an*[1, 1, 0]+d*ln+[0, 0, -.1]], (.6, .66, .48, .1), f'Leg{k}{n}3', bark=.15, seed=sd+10+i, k=.3)
        for q, ln in ((h*.4+kn*.6, 4.4), (h*.7+kn*.3, 2.6), (kn*.6+an*.4, 2.4)): c.tube([q+[0, 0, -.8], q+side*.3+[0, 0, -.8-ln*.5], q+[0, 0, -.8-ln]], (.34, .2, .03), W, 'root', bark=.05, k=.25, seed=5)
        return c
    # ---------------------------------------------------------------- sừng và cành lưng
    def horns(s):
        c = Chunk(.14*s.q); s.tips = []; H = 'Head'
        def limb(path, r, W0, sd, tw=()):                                 # nhánh con theo hẳn xương ở gốc của nó, không bị kéo giãn
            W = W0
            t = c.tube(path, r, W, seed=sd, bark=.2, k=.3); c.tube(bez(path, 9)+np.stack([np.zeros(9), .5*np.sin(np.linspace(0, 7, 9)), .5*np.cos(np.linspace(0, 7, 9))], 1)*np.linspace(1, .3, 9)[:, None], np.array(r)*.55, W, seed=sd+1, bark=.12, k=.25)
            for u, d, ln, rr in tw:
                p = t.p[int(u*(len(t.p)-1))]; W = W0 if isinstance(W0, str) else W0(p[None])[0]; d = unit(d); e = p+d*ln; bnd = np.array([0, 0, .18*ln]); c.tube([p, p+d*ln*.5-bnd*.4, e+bnd], (rr, rr*.62, .06), W, seed=sd+7+int(u*50), bark=.12, k=.3); s.tips.append((e+bnd, d, W)); q = p+d*ln*.55
                e2 = q+unit(d+[.5*np.sin(u*31), .6*np.cos(u*17), .7])*ln*.45; c.tube([q-bnd*.3, e2], (rr*.5, .05), W, seed=3, bark=.06, k=.2); s.tips.append((e2, d, W))
        for x, n in SIDES:
            P = HORNS[x]; snap = s.C(['Head', 'SnapL'], P[-1], .9) if x > 0 else H
            limb(P, (1.9, 1.75, 1.3, .9, .12) if x > 0 else (1.9, 1.8, 1.45, 1.05, .6, .08), snap, 300+x*10, ((.2, (.1*x, -.9, .9), 3.4, .75), (.36, (.35*x, .2, 1.), 5.2, .8), (.5, (.6*x, -.9, .5), 4.6, .7), (.64, (1.*x, .2, .15), 5.0, .65), (.8, (-.5*x, .5, .9), 3.2, .45), (.88, (.9*x, -.4, .5), 2.6, .36)))
            Q = BOUGH[x]; bw = s.trunkW if x > 0 else s.C(['Trunk3', 'SnapR'], Q[-1], .9); limb(Q, (2.1, 1.7, 1.2, .75, .08), bw, 330+x*10, ((.42, (.6*x, .8, .7), 4.4, .6), (.6, (1.*x, -.7, .3), 3.8, .5), (.78, (.2*x, .5, 1.), 3.4, .4), (.9, (1.*x, .3, -.2), 2.4, .3)))
        return c
    # ---------------------------------------------------------------- đồ gắn thêm
    def drum(s, g, n=44):
        """trống đồng Đông Sơn mòn vỡ: vành nổi, sao 12 cánh, mẻ một góc"""
        rad = [0, .3, .52, .95, 1.02, 1.16, 1.3, 1.42, 1.5, 1.72, 1.8, 1.98, 2.05]; a = 2*np.pi*np.arange(n)/n; k = len(rad); V = []; C = []; rng = np.random.default_rng(4); bite = np.interp(np.degrees(a), [0, 28, 40, 62, 84, 96, 200, 212, 226, 360], [9, 9, 1.35, .85, 1.25, 9, 9, 1.62, 9, 9]); big = 1.22
        for i, r in enumerate(rad):
            star = r < 1.0 and r > .2; h = np.where((i in (4, 5, 8, 10, 11)), .2, .1)+(np.where(np.cos(a*12) > (r-.35)*2.4, .14, 0) if star else (.18 if r < .2 else 0)); rr = np.minimum(r, bite+rng.uniform(-.05, .05, n)); V.append(np.stack([np.cos(a)*rr, np.sin(a)*rr, h-.04*rr+.03*np.sin(a*3+r)], 1)); hi = np.clip((h-.1)/.12, 0, 1)
            C.append(ramp(MAT['bronze'], np.clip(.33+hi*.62+.25*noise3(V[-1]+7, 2.2, 3), 0, 1))*(.75+.6*sstep((noise3(V[-1], 1.4, 8)-.3)/.4))[:, None])
        for h, r in ((-.28, 2.05),): V.append(np.stack([np.cos(a)*np.minimum(r, bite), np.sin(a)*np.minimum(r, bite), np.full(n, h)], 1)); C.append(np.tile(MAT['bronze'][0], (n, 1)))
        V = np.concatenate(V); C = np.concatenate(C); F = []
        for i in range(k):
            for j in range(n): q = (j+1) % n; F += [(i*n+j, (i+1)*n+j, (i+1)*n+q), (i*n+j, (i+1)*n+q, i*n+q)]
        g.add(DRUM+(V*big)@DRUM_R.T, np.array(F), C, 'Head', None, 28.)
    def teeth(s, g):
        """răng: dăm gỗ gãy, dài ngắn lệch nhau"""
        rng = np.random.default_rng(21); cols = [hexc('1A110D'), hexc('6B5338'), hexc('C9B184'), hexc('E6D6AC')]
        for i, x in enumerate(np.linspace(-3.3, 3.3, 12)): ln = rng.uniform(.6, 1.0)*(1.75 if i in (3, 8) else 1.); y = -6.95+abs(x)**1.7*.2; rope(g, [(x, y+.25, 23.15-abs(x)*.22), (x+.1*np.sin(i*3), y-.12, 22.7-abs(x)*.25), (x*1.02+.22*np.sin(i*5), y+.08, 22.75-abs(x)*.3-ln)], (.3, .24, .02), cols, 'Head', 4, 3, sharp=30)
        for i, x in enumerate(np.linspace(-3.0, 3.0, 11)): ln = rng.uniform(.6, 1.0)*(1.8 if i in (2, 8) else 1.); y = -6.6+abs(x)**1.7*.2; rope(g, [(x, y, 20.9+abs(x)*.12), (x-.1*np.sin(i*3), y-.2, 21.4+abs(x)*.12), (x*.98+.22*np.sin(i*4), y+.05, 21.2+abs(x)*.12+ln)], (.32, .24, .02), cols, 'Jaw', 4, 3, sharp=30)
    def moving(s, g):
        """nan sườn trước ngực, mí mắt gỗ (nằm khuất dưới mày, trượt xuống khi nhắm)"""
        cols = [MAT['bark'][1], MAT['bark'][2], MAT['pale'][2]]
        for n, p in s.ribs: rope(g, p, (.5, .4, .04), cols, f'Door{n}', 6, 6, s.field)
        for x, n in SIDES: V, F = ellipsoid(EYE*[x, 1, 1]+[0, 1.35, 2.4], (1.75, .75, 1.05), rot(0, -x*24, 0), 6, 10); g.add(V, F, MAT['bark'][1]*(.8+.5*noise3(V, 2., 4))[:, None], f'Lid{n}')
    def leaves(s, g, n, cols, rng, ln=1.8, droop=1.1):
        """cụm lá thưa, rách, rủ xuống ở ngọn cành; cụm nào cũng có khoảng trống"""
        for q, (tip, d, W) in enumerate(s.tips):
            if rng.random() < .16: continue
            for i in range(max(2, int(n*rng.uniform(.6, 1.4)))):
                u = rng.uniform(-1.9, .5); v = unit(d*.5+rng.normal(size=3)*.75+[0, 0, -droop*rng.uniform(.3, 1.2)]); b = tip+d*u+rng.normal(size=3)*.22; l = ln*rng.uniform(.6, 1.35); c = cols[rng.integers(len(cols))]*rng.uniform(.75, 1.2); frond(g, b, b+v*l, l*.3, unit(np.cross(v, rng.normal(size=3))), [c*.55, c, c*1.15], W)
    def rags(s, g, n, rng):
        """rêu rủ thành dải rách dưới sừng, cành, tay"""
        src = [s.chunks['horns'].add[i] for i in (0, 1)]+[t for t in s.chunks['horns'].add if t.r[0] > 1.5]+[t for x in 'LR' for t in s.chunks[f'arm{x}'].add[:2]]; cols = [hexc('4A6A30'), hexc('6F9440'), hexc('A0B858')]
        for i in range(n):
            t = src[i % len(src)]; j = rng.integers(2, len(t.p)-3); b = t.p[j]-[0, 0, t.r[j]*.75]; ln = rng.uniform(1.4, 4.2); a = rng.uniform(0, 3.14); f = rng.uniform(.7, 1.1); frond(g, b+[0, 0, .3], b+[rng.uniform(-.4, .4), rng.uniform(-.3, .3), -ln], rng.uniform(.35, .85), (np.cos(a), np.sin(a), .1), [c*f for c in cols], t.W, k=3)
    def bamboo(s, g, few=False):
        for i, (b, d, L, r, W) in enumerate((((-4.6, 1.8, 20.5), (-.55, .55, 1.), 9.5, .72, s.trunkW), ((-3.2, 3.0, 19.0), (-.3, .9, .8), 7.0, .62, s.trunkW), ((4.4, 2.0, 21.0), (.35, .8, .9), 7.6, .7, s.trunkW), ((1.2, 3.4, 18.0), (.2, 1., .75), 8.4, .66, s.trunkW), ((-6.2, .4, 21.4), (-.9, .2, .8), 5.6, .55, 'ArmR1'), ((6.4, .6, 21.6), (.8, .4, .9), 4.6, .5, 'ArmL1'), ((.8, 1.0, 30.6), (.12, .35, 1.), 5.8, .5, s.C(['ManeB1', 'ManeB2'], (1, 4, 36), 1.4)), ((-1.4, .8, 30.4), (-.25, .3, 1.), 4.6, .46, s.C(['ManeC1', 'ManeC2'], (-1, 0, 36), 1.4)))):
            if few and i % 2: continue
            b = np.array(b); d = unit(d); m = 6; n = max(5, int(L/.9)); p = b+d*np.linspace(0, L, n)[:, None]; t = Tube(p, r, W, raw=True); a = 2*np.pi*np.arange(m)/m; V = []; C = []; rng = np.random.default_rng(i)
            for j in range(n):
                node = j % 3 == 2; rr = r*(1.14 if node else 1.)*(1-.12*j/n); top = d*(rng.uniform(-.9, 1.5, m)[:, None] if j == n-1 else 0); V.append(p[j]+t.U[j]*(np.cos(a)*rr)[:, None]+t.B[j]*(np.sin(a)*rr)[:, None]+top); C.append(np.tile(MAT['bamboo'][0 if node else 2 if j % 3 else 1]*(.65+.5*j/n), (m, 1)))
            V.append(p[-1]-d*1.2+(V[-1]-p[-1])*.55*0); C.append(np.tile(hexc('0D0C07'), (m, 1))); V = np.concatenate(V); C = np.concatenate(C)*(.8+.4*rng.random(len(V)*0+m*(n+1)))[:, None]; F = []
            for j in range(n):
                for q in range(m): k = (q+1) % m; F += [(j*m+q, j*m+k, (j+1)*m+k), (j*m+q, (j+1)*m+k, (j+1)*m+q)]
            F = np.array(F); a0 = V[F[0, 0]]; F = F if np.cross(V[F[0, 1]]-a0, V[F[0, 2]]-a0)@(V[F[0]].mean(0)-p[0]) > 0 else F[:, ::-1]; g.add(V, F, C, W, None, 40)
    def fungi(s, g):
        """nấm bậc mọc chồng ở sườn, vai, gối"""
        tr = s.chunks['trunk'].g; rng = np.random.default_rng(13)
        for (x, y, z), a, cnt in (((4.6, -1.5, 11.2), 65, 4), ((-4.8, .6, 17.6), -95, 4), ((2.8, 4.6, 14.6), 150, 3)):
            for i in range(cnt):
                th = np.radians(a+rng.uniform(-16, 16)); d = np.array([np.sin(th), -np.cos(th), 0]); c = np.array([0, .3, z+i*1.05]); q = np.linspace(0, 8, 50); hit = np.nonzero(tr.at(c+d*q[:, None]) < 0)[0]; c = c+d*(q[hit[-1]]-.25 if len(hit) else 3.5); r = rng.uniform(.75, 1.5)*(1-.1*i); sd = np.array([-d[1], d[0], 0]); an = np.linspace(-1.45, 1.45, 9); wob = 1+.12*np.sin(an*5+i)
                rim = np.array([c+(d*np.cos(t)+sd*np.sin(t))*r*w-[0, 0, .1*r] for t, w in zip(an, wob)]); mid = np.array([c+(d*np.cos(t)+sd*np.sin(t))*r*.6+[0, 0, .12*r] for t in an]); V = np.vstack([c+[0, 0, .25*r], mid, rim, rim-[0, 0, .16], c-[0, 0, .4*r]]); M_ = MAT['shelf']; C = np.vstack([M_[0], np.tile(M_[1], (9, 1)), np.tile(M_[3], (9, 1)), np.tile(M_[2]*.8, (9, 1)), M_[0]*.6]); F = []
                for j in range(8): F += [(0, 1+j, 2+j), (1+j, 10+j, 11+j), (1+j, 11+j, 2+j), (10+j, 19+j, 20+j), (10+j, 20+j, 11+j), (19+j, 28, 20+j)]
                g.add(V, np.array(F), C, s.trunkW, None, 35)
    def vines(s, g):
        """dây leo chùng từ vai xuống tay, từ sừng xuống lưng; hai đầu bám hai xương"""
        cols = [hexc('2E2A1A'), hexc('4C5228'), hexc('39301F')]; rng = np.random.default_rng(17)
        def hang(a, b, sag, A, B, r=.17):
            a, b = np.array(a, float), np.array(b, float); m = (a+b)/2-[0, 0, sag]; W = lambda V: (lambda t: s.g.w(A, V)*(1-t[:, None])+s.g.w(B, V)*t[:, None])(np.clip((V-a)@(b-a)/((b-a)@(b-a)), 0, 1)); p = rope(g, [a, (a+m)/2-[0, 0, sag*.18], m, (b+m)/2-[0, 0, sag*.18], b], (r, r*.8, r), cols, W, 5, 12, s.field)
            for q in p[1:-1]:
                if rng.random() < .75: v = unit(rng.normal(size=3)*[1, 1, .4]+[0, 0, -.7]); c = hexc('55622C')*rng.uniform(.7, 1.2); frond(g, q, q+v*rng.uniform(.7, 1.2), .42, np.cross(v, [1, .3, 0]), [c*.6, c, c], W)
        H = s.H
        for x, n in SIDES: hang(H[f'Arm{n}1']+[1.2*x, -1.6, .6], H[f'Arm{n}3']*.45+H[f'Arm{n}2']*.55+[.2*x, 0, -1], 2.6, f'Arm{n}1', f'Arm{n}2'); hang(H[f'Arm{n}1']+[-1.0*x, -2.4, -.4], H[f'Arm{n}2']+[-.6*x, -1.2, -.4], 3.4, f'Trunk3', f'Arm{n}2', .13)
        hang((6.2, 4.4, 24.6), (2.0, 4.6, 13.0), 1.2, 'Trunk3', 'Trunk2'); hang((-5.4, 4.6, 23.0), (-3.6, 3.4, 9.6), 1.0, 'Trunk3', 'Trunk1'); hang((-3.6, -3.8, 18.8), (3.4, -4.2, 17.6), 1.6, 'Trunk3', 'Trunk3', .15)
    # ---------------------------------------------------------------- lớp ác mộng, lớp sáng, lớp hoa
    def dark(s, g, few=False):
        """dây gai ác mộng siết quanh tay, sườn, sừng"""
        cols = [hexc('0B0712'), hexc('1D1230'), hexc('2D1B4C')]; th = [hexc('150C22'), hexc('43277A'), hexc('A277F0')]; rng = np.random.default_rng(6); H = s.H
        def coil(a, b, rad, turns, r, W, m, nz):
            p = rope(g, helix(np.array(a), np.array(b), rad, turns, 14)[::1], (r*.4, r, r, r*.3), cols, W, 5, m, None, 60); ax = (np.array(b)-a)
            for i in range(1, m-1, nz): q = p[i]; o = q-a; o = unit(o-ax*(o@ax)/(ax@ax)); e = unit(o+.7*rng.normal(size=3)*.6); l = rng.uniform(.8, 1.9); rope(g, [q, q+e*l*.6, q+e*l+[0, 0, .3*l]], (r*.75, r*.4, .02), th, W, 4, 3, sharp=30)
        k = 2 if few else 1
        for x, n in SIDES: sh, el, wr = (H[f'Arm{n}{i}'] for i in (1, 2, 3)); coil(el+[0, 0, .2], wr*.85+el*.15, 1.95, 1.7*x, .3, s.armW[n], 20//k, k); coil(sh*.8+el*.2, el*.85+sh*.15, 2.15, 1.0*x, .26, s.armW[n], 14//k, k)
        coil((0, .4, 8.6), (0, .1, 13.0), 4.35, 1.1, .32, s.trunkW, 24//k, k); coil((0, -.2, 16.4), (0, -.9, 21.0), 4.95, -1.15, .34, s.trunkW, 22//k, k)
        for i in range(12): a = 2*np.pi*i/12+.2; d = np.array([np.cos(a), 0, np.sin(a)]); q = CAV+d*[2.1, 0, 2.9]; rope(g, [q+[0, .6, 0], q+d*.5+[0, -.7, 0], q+d*rng.uniform(.4, 1.2)+[0, -rng.uniform(1.2, 2.2), 0]], (.42, .3, .02), th, 'Trunk2', 4, 3, sharp=30)
    def eyes(s, g):
        """phần luôn sáng: than hồng trong hốc mắt (lửa liếm là hạt, xem BossAnimator), họng, ác mộng cuộn trong ngực. Neon nhân màu với 0,6"""
        hot = [hexc(c)*.62 for c in ('F2D9FF', 'B45CFF', '5A1FC0', '2A0A66')]
        for x, n in SIDES:
            e = EYE*[x, 1, 1]+[-.1*x, .45, -.12]; V, F = ellipsoid(e, (1.3, .5, .44), rot(0, -x*31, 0), 6, 12); d = np.linalg.norm((V-e)*[1, 0, 2.2], axis=1); g.add(V, F, ramp(hot, d/1.2), f'Eye{n}')
        V, F = ellipsoid((0, -3.6, 22.0), (2.6, 1.0, .8), None, 5, 10); g.add(V, F, np.tile(hexc('3A1378')*.6, (len(V), 1)), 'Head')
        for i in range(7):                                                       # ác mộng cuộn: bảy tua xoắn vào tâm, giữa các tua là khoảng tối
            t = np.linspace(0, 1, 9); a = 2*np.pi*i/7+t*(2.4+1.1*(i % 3))+.5*np.sin(t*9+i*2); r = 1.8*(1-t)**(.6+.25*(i % 2))*(1+.12*np.sin(t*13+i*4)); p = np.stack([np.cos(a)*r, 1.5-1.5*t+.35*np.sin(a*2), np.sin(a)*r*1.42], 1)+CAV; rope(g, p, (.03, .1+.07*(i % 3), .22, .16, .1), [hot[3]*.6, hot[2]*.8, hot[1], hot[0]], 'Core', 4, 11)
        V, F = ellipsoid(CAV+[0, .1, 0], (.42, .35, .6), None, 6, 8); g.add(V, F, np.tile(hot[0], (len(V), 1)), 'Core')
    def cracks(s, g):
        for c in s.chunks.values():
            for p, r, W in c.veins: rope(g, p+c.normal(p)*.12, np.array(r)*1.3, [hexc('4A17A8')*.6, hexc('A650FF')*.6, hexc('D9A8FF')*.6, hexc('5A1FC0')*.6], W, 3, 13)
    def bloom(s, g):
        rng = np.random.default_rng(31); s.leaves(g, 7, [hexc('4B8A34'), hexc('6FAA40'), hexc('A2CC55')], rng, 2.5, .5)
        def flower(c, nrm, W, r=.9):
            nrm = unit(nrm); u = unit(np.cross(nrm, [.2, .1, 1.])); v = np.cross(nrm, u)
            for i in range(5): a = 2*np.pi*i/5; d = u*np.cos(a)+v*np.sin(a); frond(g, c+d*.08, c+d*r+nrm*.3*r, r*.75, np.cross(d, nrm), [hexc('F2B8C6'), hexc('FFF2EC'), hexc('FFFFFF')], W)
            rope(g, [c, c+nrm*.12*r, c+nrm*.25*r], (.16*r, .2*r, .05), [hexc('D99A2B'), hexc('F6CF5A')], W, 4, 3)
        for tip, d, W in s.tips[::2]: flower(tip+[0, -.3, .2], unit(d+[0, -1.2, .4]), W, rng.uniform(1.5, 2.3))
        for i in range(5): a = 2*np.pi*i/5; d = np.array([np.cos(a), 0, np.sin(a)]); flower(CAV+d*[1.5, 0, 2.2]+[0, -.6, 0], unit(d*.4+[0, -1, .1]), 'Trunk2', 1.5)
        for x, n in SIDES:
            for q in ((.4, -1, 3.0), (1.6, -.4, 2.6), (-.8, -1.4, 2.7)): flower(s.H[f'Arm{n}1']+np.array(q)*[x, 1, 1], (x*.2, -.5, 1), f'Arm{n}1', 1.7)
            for q in ((3.4, -5.6, 30.6), (5.4, -4.0, 29.8)): flower(np.array(q)*[x, 1, 1], (x*.3, -.9, .7), 'Head', 1.6)
    # ---------------------------------------------------------------- các mức
    def layers(s, lv):
        """High: ba lưới gỗ; Low (mức Vừa có ảnh, mức Nhẹ dùng màu đỉnh) và Potato: gộp thành một lưới"""
        B = dict(High=(5000, 6600, 1300, 3000, 1150, 3200, 1100, 1500), Low=(1700, 2600, 480, 1000, 420, 1000, 360, 500), Potato=(950, 1500, 260, 480, 250, 580, 160, 260))[lv]; big = lv == 'High'; S = lambda: Soup(s.b); rng = np.random.default_rng(9); body = S(); limbs, crown = (S(), S()) if big else (body, body)
        def put(g, name, tris, focus=None): c = s.chunks[name]; V, F = c.lod(tris, focus) if hasattr(c, 'full') else c.mesh(tris, focus); c.bake(g, V, F, s.field)
        put(body, 'trunk', B[0]); put(body, 'head', B[1]); put(body, 'jaw', B[2]); s.drum(body, 44 if big else 16); s.teeth(body); s.moving(body)
        for n in 'LR': put(limbs, f'arm{n}', B[3], lambda V, y=s.H[f'Arm{n}3'][1]: .7*sstep((y+.8-V[:, 1])/1.2))      # giữ chi tiết cho bàn tay
        for k in 'FMB':
            for n in 'LR': put(limbs, f'leg{k}{n}', B[4])
        put(crown, 'horns', B[5]); put(crown, 'beard', B[6]); put(crown, 'belly', B[7]); s.leaves(crown, dict(High=8, Low=4, Potato=3)[lv], [hexc('4E7A2A'), hexc('6E9A34'), hexc('9AB846'), hexc('B8863C')], rng, 2.6); s.bamboo(crown, not big)
        if lv != 'Potato': s.rags(crown, 20 if big else 8, rng)
        if big: s.fungi(crown); s.vines(crown)
        out = dict(mesh=body, limbs=limbs, crown=crown) if big else dict(mesh=body)
        out['eyes'] = S(); s.eyes(out['eyes'])
        if lv != 'Potato': out['dark'], out['cracks'], out['bloom'] = S(), S(), S(); s.dark(out['dark'], not big); s.cracks(out['cracks']); s.bloom(out['bloom'])
        return out

def helix(a, b, radius, turns, n):
    """đường xoắn quanh đoạn a-b"""
    t = np.linspace(0, 1, n*2); d = unit(b-a); u = unit(np.cross(d, [.1, .2, 1.])) if abs(d[2]) < .95 else np.array([1., 0, 0]); v = np.cross(d, u); ang = 2*np.pi*turns*t
    return a+(b-a)*t[:, None]+(u*np.cos(ang)[:, None]+v*np.sin(ang)[:, None])*radius
