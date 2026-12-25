"""Tre Gãy: xác tre cao gầy tự đứng dậy. Lồng ngực là nan tre bung vỡ, bên trong lộ lõi ác mộng; mặt là đốt tre toác."""
import math
import numpy as np
from mobkit import unit, step, noise, rgb, mix
import sonquai as S

def _arm(sx, L): return [('Arm' + L + '1', 'Chest', (sx * .92, -.15, 5.65)), ('Arm' + L + '2', 'Arm' + L + '1', (sx * 1.55, .4, 4.0)), ('Arm' + L + '3', 'Arm' + L + '2', (sx * 1.75, -.35, 2.25))]
BONES = [('Root', None, (0, .35, 3.6)), ('Spine', 'Root', (0, .35, 4.05)), ('Chest', 'Spine', (0, .15, 4.75)), ('Neck', 'Chest', (0, -.45, 5.75)), ('Head', 'Neck', (0, -.8, 6.05)), ('Crest', 'Head', (0, -.55, 7.0))] + _arm(-1, 'L') + _arm(1, 'R') + \
        [('LegL1', 'Root', (-.36, .35, 3.6)), ('LegL2', 'LegL1', (-.85, -.4, 1.95)), ('LegR1', 'Root', (.36, .35, 3.6)), ('LegR2', 'LegR1', (.85, -.4, 1.95)), ('BrowL', 'Head', (-.38, -1.5, 6.69)), ('BrowR', 'Head', (.38, -1.5, 6.69))]
AT = {b[0]: np.array(b[2], float) for b in BONES}
TRUNK = ('hat', (0, 0, 1), [('Root', 3.6), ('Spine', 4.05), ('Chest', 4.75)])
EYES = ((-.28, 6.50), (.31, 6.46))
def eye(x, z):
    o = 0
    for (ex, ez), g, w in zip(EYES, (-1, 1), (.32, .28)):  # khe mắt là vết toác xếch
        u, v = (x - ex) * g, z - ez; a = .55; p, q = u * math.cos(a) + v * math.sin(a), -u * math.sin(a) + v * math.cos(a); o = np.maximum(o, step(1.25, .6, np.sqrt((p / w) ** 2 + (q / .13) ** 2)))
    return o
def maw(x, z):  # miệng toác răng cưa, lệch sang một bên
    m = 6.0 + .22 * x + .10 * x * x; top = m + .13 + .07 * np.sin(x * 21) + .14 * x; bot = m - .16 + .06 * np.sin(x * 17 + 1) - .16 * x; return step(0, .04, top - z) * step(0, .04, z - bot) * step(.56, .46, np.abs(x - .06))
def split(x, z): return step(.045, .0, np.abs(x - .06 - .05 * np.sin(z * 9) - .1 * (z - 6.7))) * step(6.55, 6.8, z)  # vết chẻ dọc trán

HEAD = S.culm(live='C4B37C', deep='7C6E42', dead='A88A58', dry=.55, moss=.25, glow=.12, nodes=(.08, .92))
def face(c, cap=False):
    if cap: return HEAD(c, cap=True)
    C, h, e, r = HEAD(c); x, z, f = c.P[:, 0], c.P[:, 2], c.P[:, 1] < -.95; E, m, s = eye(x, z) * f, maw(x, z) * f, split(x, z) * f; hole = np.maximum(np.maximum(E, m), s); rim = np.clip(step(0, .3, eye(x, z)) + step(0, .3, maw(x, z)) + step(0, .3, split(x, z)), 0, 1) * f
    C = mix(C, rgb('2A1620'), rim * .8); C = mix(C, rgb('0B060E'), hole); g = np.maximum(s * .9, m * step(.05, 0, np.abs(z - 6.0 - .22 * x)) * noise(x * 11, 3)); C = mix(C, S.VIOLET, g); return C, h * (1 - hole), np.maximum(e * (1 - hole), g), r

def build(M):
    G = [S.culm(moss=.45, glow=.0, nodes=(.12, .86)), S.culm(live='9A9250', deep='52502C', dead='A78450', dry=.75, moss=.3, glow=.0, nodes=(.12, .86)), S.culm(live='6E7F3B', deep='34431F', dead='8A6C40', dry=.4, moss=.6, glow=.10, nodes=(.12, .86))]
    SP = S.splint(moss=.1); SP2 = S.splint('B79A5E', '7A6336', '2F281A', tip=.8); CL = S.claw('4B3A26', 'C2AC74', '21151F'); CO = S.cord(.55); LF = S.leaf(); rs = np.random.RandomState(12)
    dent = lambda t, th, P: 1 + .10 * (noise(P[..., 0] * 3, P[..., 1] * 3, P[..., 2] * 1.6) - .5)
    def culm(a, b, r0, r1, bone, p, u=9, jag=.0, hollow=.0, bend=0., chart=None, small=False, up=(0, -1, 0)):
        """một lóng tre: thắt giữa, hai đầu phình thành mắt đốt có gờ"""
        a, b = np.asarray(a, float), np.asarray(b, float); d = unit(b - a); side = unit(np.cross(d, (.2, 1, .3))); mid = (a + b) / 2 + side * bend; prof = [1.0, 1.24, 1.0, .92, 1.0, 1.26, 1.02] if not jag else [1.0, 1.24, 1.0, .94, .95, .98, 1.02]; rr = [k * (r0 + (r1 - r0) * i / 6) for i, k in enumerate(prof)]
        M.tube([a, mid, b], rr, bone, p, u=u - 1, n=7, disp=dent, jag=jag, hollow=hollow, caps=(False, bool(jag)), up=up, chart=chart, small=small, lite=(3, 4))
    def shards(p, d, r, bone, ln, k=3, chart='dam'):
        """chùm dăm toác quanh đầu lóng gãy"""
        d = unit(d); s = unit(np.cross(d, (.3, 1, .2))); o = np.cross(d, s)
        for i in range(k): a = 2 * math.pi * i / k + rs.uniform(-.3, .3); q = s * math.cos(a) + o * math.sin(a); l = ln * rs.uniform(.5, 1.15); b = p + q * r * .85; M.blade([b - d * .12, b + d * l * .5 + q * .05, b + d * l + q * .22 * l], [r * .5, r * .46, 0], bone, (SP, SP2)[i % 2], q, thick=.04, cup=.2, n=4, m=1, chart=chart + str(i % 2), small=i % 2 == 1)
    # xương sống: một cây tre già cong gù, hai cây gãy đâm chéo qua vai
    culm((0, .42, 3.35), (0, .52, 4.6), .23, .22, TRUNK, G[2], bend=.04); culm((0, .54, 4.55), (0, .12, 5.75), .23, .20, TRUNK, G[0], bend=.05)
    for a, b, r, ln in (((.12, .62, 3.75), (-.98, 1.22, 7.35), .20, .85), ((-.05, .66, 3.9), (.78, 1.12, 6.45), .165, .7)):
        a, b = np.array(a), np.array(b); m = a + (b - a) * .52; culm(a, m, r, r, TRUNK, G[1], u=8, chart='coc'); culm(m, b, r, r * .95, 'Chest', G[2], u=8, jag=.45, hollow=.3, chart='coc2'); shards(b, b - a, r, 'Chest', ln)
    for t, dx in ((.72, -.5), (.62, .45)): q = np.array([.12, .62, 3.75]) * (1 - t) + np.array([-.98, 1.22, 7.35]) * t; M.blade([q, q + [dx * .6, .12, .22], q + [dx * 1.5, .2, .05], q + [dx * 2.1, .25, -.45]], [.04, .13, .11, 0], 'Chest', LF, (0, 0, 1), thick=.02, cup=.3, n=6, m=1, jag=.35, chart='la')
    # lõi ác mộng trong ngực
    cp = S.core(); M.tube([(0, .30, 3.75), (0, .10, 4.2), (.02, .02, 4.75), (-.02, -.05, 5.3), (0, -.2, 5.75)], [.08, .20, .29, .22, .10], TRUNK, cp, u=9, n=11, disp=lambda t, th, P: 1 + .3 * np.sin(th * 3 + t * 14) + .25 * (noise(t * 9, th * 2) - .5), caps=(False, False), lite=(5, 5))
    for k in range(5): a = k * 1.26 + .4; M.tube([(0, .1, 4.4 + .2 * k), (math.sin(a) * .4, .05 - math.cos(a) * .36, 4.5 + .2 * k), (math.sin(a) * .66, .1 - math.cos(a) * .5, 4.25 + .3 * k)], [.06, .04, .02], TRUNK, cp, u=4, n=5, caps=(False, False), small=True, chart='gan')
    # lồng ngực: nan tre uốn cong, ba nan gãy chĩa ra ngoài
    for g in (-1, 1):
        for i, a in enumerate((.42, .86, 1.32, 1.85, 2.4)):
            d = lambda k, rr: np.array([g * math.sin(a) * rr * 1.0, .22 - math.cos(a) * rr * .74, 0]); brk = (g, i) in ((1, 0), (-1, 1), (1, 3)); top = np.array([g * .22 * math.sin(a), -.02 - .12 * math.cos(a), 5.72]); nrm = d(0, 1) - [0, .22, 0]; w = .15 + .02 * (i % 2); p = (G[1], SP2, G[0])[i % 3]
            if not brk: M.blade([(g * .16 * math.sin(a), .34 - .1 * math.cos(a), 3.55), d(0, .56) + [0, 0, 4.0], d(0, .80) + [0, 0, 4.6], d(0, .76) + [0, 0, 5.2], top], [w * .8, w, w * 1.1, w, w * .8], TRUNK, p, nrm, thick=.06, cup=.18, n=7, m=1, jag=.18, lite_n=4)
            else:
                M.blade([(g * .16 * math.sin(a), .34 - .1 * math.cos(a), 3.55), d(0, .60) + [0, 0, 4.0], d(0, 1.02) + [0, 0, 4.42]], [w * .8, w * 1.1, 0], TRUNK, p, nrm, thick=.06, cup=.15, n=6, m=1, split=.0, jag=.3); M.blade([top, d(0, .80) + [0, 0, 5.3], d(0, 1.12) + [0, 0, 4.98]], [w * .8, w * 1.1, 0], TRUNK, p, nrm, thick=.06, cup=.15, n=5, m=1, jag=.3)
    # xương chậu: đốt tre dập và rễ con rủ
    M.tube([(0, .34, 3.25), (0, .36, 3.5), (0, .38, 3.78)], [.40, .50, .42], 'Root', G[2], u=10, n=5, flat=(.8, 1.05), up=(0, -1, 0), disp=lambda t, th, P: 1 + .12 * np.sin(th * 5) + .1 * noise(th * 3, t * 4), lite=(3, 6))
    for k, a in enumerate((-1.1, -.5, .1, .7, 1.4, 2.6, 3.7)): d = np.array([math.sin(a), -math.cos(a), 0]); b = np.array([0, .36, 3.35]) + d * .36; ln = rs.uniform(.5, 1.0); M.tube([b, b + d * .12 - [0, 0, ln * .5], b + d * .02 - [0, 0, ln]], [.05, .035, .005], 'Root', S.root(), u=4, n=5, caps=(False, False), small=True, chart='re')
    # vai: mảnh đốt vỡ lởm chởm, trái to phải nhỏ
    for g, b, n, ln in ((-1, 'ArmL1', 5, .85), (1, 'ArmR1', 4, .6)):
        s = AT[b]; M.tube([s + [-g * .22, 0, -.1], s + [g * .02, 0, .12], s + [g * .26, 0, .02]], [.2, .33, .24], b, G[1], u=8, n=5, disp=dent, lite=(3, 5))
        for i in range(n): a = -1.1 + 2.2 * i / (n - 1); d = unit([g * (.55 + .2 * math.cos(a)), math.sin(a) * .75, .75]); M.blade([s + d * .15, s + d * (.2 + ln * .5) , s + d * (.2 + ln * rs.uniform(.8, 1.15)) + [g * .12, 0, .10]], [.13, .15, 0], b, (SP, G[0], SP2)[i % 3], unit([g * .3, d[1], 1]), thick=.06, cup=.25, n=5, m=1, jag=.25, chart=f'vai{i % 3}')
    # cổ: sợi ác mộng xoắn
    M.tube([(0, -.05, 5.55), (0, -.38, 5.78), (0, -.68, 6.02)], [.17, .14, .2], ('t', [('Neck', .1), ('Head', 1)]), S.cord(.7), u=7, n=7, twist=2.5, lite=(3, 4))
    for g in (-1, 1): M.tube([(g * .2, .1, 5.6), (g * .3, -.3, 5.72), (g * .22, -.6, 5.95)], [.05, .04, .05], ('t', [('Neck', .1), ('Head', 1)]), CO, u=4, n=5, caps=(False, False), small=True, chart='gan')
    # đầu: đốt tre lớn chúi tới, miệng ống vỡ thành vương miện dăm
    front = np.r_[np.linspace(-np.pi, -1.0, 5)[:-1], np.linspace(-1.0, 1.0, 18), np.linspace(1.0, np.pi, 5)[1:]]
    def fdisp(t, th, P):
        x, z, f = P[..., 0], P[..., 2], P[..., 1] < -.95; e, m, s = eye(x, z) * f, maw(x, z) * f, split(x, z) * f; brow = .10 * step(.16, .0, np.abs(z - 6.70 - .32 * np.abs(x))) * f; jaw = .10 * step(.2, .0, np.abs(z - 5.84)) * f; cheek = -.08 * step(.2, 0, np.abs(z - 6.22)) * step(.2, .5, np.abs(x)) * f; return dent(t, th, P) * (1 + brow + jaw + cheek - .22 * e - .30 * m - .16 * s)
    M.tube([(.10, -.80, 5.50), (.04, -.78, 5.9), (0, -.72, 6.45), (-.05, -.58, 7.1)], [.27, .47, .60, .58, .55, .60, .56, .62], 'Head', face, u=len(front) - 1, n=15, up=(0, -1, 0), thetas=front, disp=fdisp, jag=.55, hollow=.5, caps=(True, True), hard=70, lite=(8, 10))
    c = np.array([-.05, -.60, 7.02])
    for i in range(11):
        a = 2 * math.pi * i / 11 + .2 + rs.uniform(-.15, .15); d = np.array([math.sin(a), -math.cos(a), 0]); ln = (.95 if math.cos(a) < .2 else .5) * rs.uniform(.6, 1.3); M.blade([c + d * .60 - [0, 0, .14], c + d * .68 + [0, 0, ln * .5], c + d * (.70 + .28 * ln) + [0, 0, ln]], [.15, .13, .07, 0], 'Head', (SP, G[1], SP2)[i % 3], d, thick=.05, cup=.2, n=5, m=1, jag=.2, chart=f'mien{i % 3}', small=i % 2 == 1)
    for g, b in ((-1, 'BrowL'), (1, 'BrowR')): M.blade([(g * .05, -1.42, 6.52), (g * .3, -1.44, 6.70), (g * .62, -1.20, 6.88), (g * .86, -.92, 7.14)], [.07, .12, .11, 0], b, S.husk('6A5532', '3C3020', '1D1518', moss=.2, tip=.75), (0, -1, .4), thick=.10, cup=.1, n=6, m=1, jag=.25)
    for i, (x, ln, up) in enumerate(((-.40, .14, 0), (-.24, .24, 0), (.0, .13, 0), (.19, .26, 0), (.40, .40, 0), (-.30, .15, 1), (-.10, .26, 1), (.12, .16, 1), (.31, .32, 1))):
        z = 6.0 + .22 * x + .1 * x * x + (-.15 - .15 * x if up else .13 + .12 * x); y = -.76 - math.sqrt(max((.56 if up else .62) ** 2 - x * x, 0)) * .95; gz = 1 if up else -1; M.horn([(x, y, z - .05 * gz), (x, y - .05, z + ln * .5 * gz), (x + .02, y - .0, z + ln * gz)], .055, 'Head', CL, u=4, n=4, small=i % 2 == 1, chart='rang')
    for i, (x, dx, z, ln) in enumerate(((-.3, -.8, 7.0, 1.0), (.2, .25, 7.05, 1.1), (.42, .85, 6.9, .85), (-.05, -.25, 7.05, .8))): b = np.array([x, -.4, z]); M.blade([b, b + [dx * .4, .2, ln * .5], b + [dx, .5, ln * .45], b + [dx * 1.35, .7, -.05]], [.04, .15, .13, 0], 'Crest', LF, (0, 0, 1), thick=.02, cup=.3, n=6, m=1, jag=.35, chart='la')
    # tay, chân: từng lóng rời, khớp là bó sợi ác mộng vặn xoắn
    def joint(p, d0, d1, r, b0, b1): M.tube([p - d0 * .30, p, p + d1 * .30], [r * .8, r * .55, r * .8], ('t', [(b0, 0), (b1, 1)]), S.cord(.75), u=6, n=6, twist=3, caps=(False, False), chart='khop', lite=(3, 4))
    for sx, L in ((-1, 'L'), (1, 'R')):
        n = ['Arm' + L + k for k in '123']; J = [AT[k] for k in n] + [np.array([sx * 1.72, -.5, 1.45])]; whip = sx > 0; R = (.185, .175, .21 if whip else .165)
        for k in range(3):
            d = unit(J[k + 1] - J[k]); a = J[k] + d * (.10 if k == 0 else .20); b = J[k + 1] - d * (.20 if k < 2 else .02); culm(a, b, R[k], R[k] * (1.0 if k < 2 else 1.25), n[k], G[(k + (sx > 0)) % 3], u=8, bend=.03 * sx, chart=f'tay{k}'); shards(b, d, R[k], n[k], .42 if k < 2 else .3, 3)
            if k: joint(J[k], unit(J[k] - J[k - 1]), d, R[k], n[k - 1], n[k])
        h = J[3]; M.tube([h + [0, 0, .12], h + [0, -.04, -.10], h + [0, -.1, -.26]], [.17, .24, .16], n[2], S.root(moss=.2), u=7, n=5, lite=(3, 4), chart='ban')
        for off, ln, sd in ((-.24, 1.0, 0), (-.08, 1.3, 0), (.1, 1.22, 0), (.26, .92, 0), (-.3 * sx, .6, 1)):
            ln *= 1.12 if whip else .85; b = h + [off * .7, -.06, -.14]; M.horn([b, b + [off * .8, -.18, -ln * .38], b + [off * 1.1, -.16, -ln * .72], b + [off * .9, .06, -ln]], .075, n[2], CL, u=4, n=5, lite=(2, 3), chart='vuot', small=sd == 1)
        P = [J[0] + (J[1] - J[0]) * t + np.array([math.cos(t * 13), math.sin(t * 13), 0]) * .24 for t in np.linspace(.2, .9, 9)]; M.tube(P, [.01, .045, .05, .01], n[0], CO, u=4, n=11, caps=(False, False), small=True, chart='day')
        lg = ['Leg' + L + k for k in '12']; J = [AT[k] for k in lg] + [np.array([sx * .72, .2, .32])]
        for k in range(2):
            d = unit(J[k + 1] - J[k]); a, b = J[k] + d * (.08 if k == 0 else .22), J[k + 1] - d * (.22 if k == 0 else .0); culm(a, b, (.21, .19)[k], (.20, .20)[k], lg[k], G[(k + 1 + (sx > 0)) % 3], u=8, bend=-.04 * sx, chart=f'chan{k}'); shards(b if k == 0 else a, d if k == 0 else -d, .2, lg[k], .4, 3)
            if k: joint(J[1], unit(J[1] - J[0]), d, .21, lg[0], lg[1])
        f = J[2]
        for a, ln in ((-.7, .72), (-.1, .9), (.55, .74), (2.7, .5)): d = np.array([math.sin(a), -math.cos(a), 0]); M.horn([f + [0, 0, .12], f + d * ln * .45 + [0, 0, .06], f + d * ln * .8 + [0, 0, -.14], f + d * ln + [0, 0, -.31]], .12, lg[1], CL, u=4, n=5, lite=(2, 3), chart='vuot')
        for a in (.4, 2.0): d = np.array([math.sin(a) * sx, -math.cos(a), 0]); M.blade([J[1] + d * .15, J[1] + d * .3 + [0, 0, .32], J[1] + d * .42 + [0, 0, .72]], [.12, .12, 0], lg[1], SP, d, thick=.05, cup=.2, n=4, m=1, chart='dam0', small=a > 1)

META = dict(kind='TreGay', scale=1.2, height=8.0, radius=1.8, eyes=[('Head', (EYES[0][0], -1.16, EYES[0][1]), (.30, .10, .11), -31), ('Head', (EYES[1][0], -1.16, EYES[1][1]), (.26, .10, .105), 31)],
            anchors=dict(Head=('Head', (0, -.9, 6.5)), Center=('Chest', (0, 0, 4.8)), Mouth=('Head', (0, -1.5, 6.05)), Foot=('Root', (0, 0, 0))))
