"""Tre Trăm Đốt: mãng xà tre trăm đốt dựng mình, giáp đốt xếp lớp, sừng gạc tre, bờm lá mục, tim ác mộng nứt giữa ngực."""
import math
import numpy as np
from mobkit import unit, step, noise, rgb, mix, fbm
import sonquai as S

def _layout():
    """điểm khớp của cột (đứng) và đuôi (cuộn trên đất)"""
    col = [np.array([0, -.22 * math.sin((z - .9) / 11 * 2 * math.pi), z]) for z in (.9, 2.3, 3.7, 5.1, 6.5, 7.9, 9.2, 10.2)] + [np.array([0, -.45, 11.25])]
    th = np.radians(105 + np.linspace(0, 380, 10)); rr = np.linspace(2.0, 4.1, 10); tail = [np.array([r * math.cos(t), r * math.sin(t), .72]) for r, t in zip(rr, th)]
    return col, tail + [tail[-1] + np.array([math.cos(th[-1] + 1.6), math.sin(th[-1] + 1.6), .1])]
COL, TAIL = _layout(); CB = ['Root', 'Spine1', 'Spine2', 'Spine3', 'Spine4', 'Spine5', 'Spine6', 'Neck']; TB = [f'Tail{k + 1}' for k in range(10)]
BONES = [('Root', None, tuple(COL[0]))] + [(n, 'Root' if k == 0 else TB[k - 1], tuple(TAIL[k])) for k, n in enumerate(TB)] + [(n, CB[i], tuple(COL[i + 1])) for i, n in enumerate(CB[1:])] + \
    [('Head', 'Neck', (0, -.45, 11.25)), ('Mane1', 'Spine6', (0, 1.0, 9.3)), ('Mane2', 'Spine6', (0, 1.1, 9.3)), ('BrowL', 'Head', (-.83, -1.5, 12.6)), ('BrowR', 'Head', (.83, -1.5, 12.6))]
for sx, L in ((-1, 'L'), (1, 'R')): BONES += [('Arm' + L + '1', 'Spine6', (sx * 1.7, -.1, 9.0)), ('Arm' + L + '2', 'Arm' + L + '1', (sx * 2.5, -.7, 7.3)), ('Arm' + L + '3', 'Arm' + L + '2', (sx * 2.8, -1.5, 5.7))]
AT = {b[0]: np.array(b[2], float) for b in BONES}; RC = [1.5, 1.3, 1.16, 1.14, 1.34, 1.66, 1.36, .92]
HEART = np.array([.05, -1.5, 8.45])
EYES = ((-.72, 12.10), (.72, 12.10))

def chest(p):
    """đốt ngực: tim ác mộng nằm sâu trong hố vỡ, vết nứt tỏa ra"""
    def paint(c, cap=False):
        C, h, e, r = p(c, cap)
        if cap: return C, h, e, r
        x, z, f = c.P[:, 0] - HEART[0], c.P[:, 2] - HEART[2], c.P[:, 1] < -.6; d = np.hypot(x, z * .8); a = np.arctan2(z, x); q = d * (1 + .35 * (noise(np.cos(a) * 3 + 4, np.sin(a) * 3 + 4) - .5)); pit = step(.62, .48, q) * f; ray = np.clip(1 - np.abs(((a * 9 / 6.283 + .5 * noise(d * 3, 5)) % 1) - .5) / (.05 + .02 / np.maximum(d, .1)), 0, 1) * step(1.5, .6, d) * step(.45, .55, noise(np.floor(a * 9 / 6.283) * 2.3, 1)) * f
        v = fbm(x * 3 + 5, z * 3 + 5, 2., 3); core = np.clip(1 - np.abs(v - .5) / .10, 0, 1); C = mix(C, rgb('1A0C24'), np.maximum(step(.85, .55, q) * f * .85, ray)); C = mix(C, mix(rgb('3A1663'), S.VIOLET, core), pit); C = mix(C, S.HOT, pit * step(.55, 1, core)); g = np.maximum(pit * (.25 + .75 * core), step(.5, .9, ray)); C = mix(C, S.VIOLET, step(.5, .9, ray) * (1 - pit)); return C, h * (1 - pit) - .08 * ray, np.maximum(e, g), r
    return paint

def skull(p):
    def paint(c, cap=False):
        C, h, e, r = p(c, cap); x, z, y = np.abs(c.P[:, 0]), c.P[:, 2], c.P[:, 1]; k = eye(c.P[:, 0], y, z); C = mix(C, rgb('241420'), step(0, .35, k) * .85); C = mix(C, rgb('09050C'), step(.35, .8, k)); n = step(.15, .07, np.hypot(x - .27, (z - 11.86) * 1.2)) * (y < -2.35); C = mix(C, rgb('0C070E'), n); return C, h * (1 - np.maximum(k, n)), e * (1 - k), r
    return paint
def eye(x, y, z): u, v = y + 1.45, z - 12.10; a = .38; p, q = u * math.cos(a) + v * math.sin(a), -u * math.sin(a) + v * math.cos(a); return step(1.25, .65, np.sqrt((p / .42) ** 2 + (q / .23) ** 2)) * (np.abs(x) > .35)

def build(M):
    rs = np.random.RandomState(21); A = S.culm(live='6F7F3A', deep='333F1F', dead='9A7A47', dry=.45, moss=.5, glow=.10, nodes=(.06, .90), belly='A8935C'); B = S.culm(live='7F8840', deep='3E4524', dead='A68550', dry=.6, moss=.35, glow=.05, nodes=(.06, .90), belly='B39C62'); T = S.culm(live='66763A', deep='2F3B1F', dead='8A6D42', dry=.4, moss=.5, glow=0, nodes=(.06, .92), damp=1.2)
    SP, SP2 = S.splint(moss=.1), S.splint('B0935C', '6E5A32', '2A2318', tip=.72, moss=.2); HN = S.claw('4A3A28', 'C7B27C', '1E131E'); CL = S.claw('3A2B20', 'B59E6A', '180F1A'); CO = S.cord(.7); LF, LF2 = S.leaf(dead=.55), S.leaf('6F7438', '474A24', '261F18', dead=.3); PL = S.husk('80562F', '4B3022', '24181A', moss=.25, tip=.66); RT = S.root(moss=.4)
    dent = lambda t, th, P: 1 + .09 * (noise(P[..., 0] * 1.4, P[..., 1] * 1.4, P[..., 2] * 1.1) - .5) + .02 * np.sin(th * 6)
    def culm(a, b, r, bone, p, u=12, jag=.0, chart=None, up=(0, -1, 0), lite=(4, 8), disp=dent, n=7, r1=None):
        M.tube([a, b], [r * k * (1 + ((r1 or r) / r - 1) * i / 7) for i, k in enumerate((.90, 1.10, 1.12, .98, .95, .98, 1.13, .96))], bone, p, u=u, n=n, disp=disp, up=up, caps=(False, False), chart=chart, lite=lite)
    def gum(a, d, r, b0, b1, chart, u=8): M.tube([a - d * .32, a, a + d * .32], [r * .95, r * .8, r * .95], ('t', [(b0, 0), (b1, 1)]), CO, u=u, n=4, caps=(False, False), chart=chart, lite=(3, 6))
    # cột thân: từng đốt giáp, mép dưới tước nhọn chờm lên đốt dưới
    for i, b in enumerate(CB):
        a, e = COL[i], COL[i + 1]; d = unit(e - a); p = (A, B)[i % 2]
        dd = dent
        if b == 'Spine5': p = chest(p); dd = lambda t, th, P: dent(t, th, P) * (1 - .16 * step(.75, .4, np.hypot(P[..., 0] - HEART[0], (P[..., 2] - HEART[2]) * .8)) * (P[..., 1] < -.6))
        culm(a + d * .12, e, RC[i], b, p, u=20 if b == 'Spine5' else 12, n=11 if b == 'Spine5' else 7, disp=dd)
        if i: gum(a, unit(COL[i] - COL[i - 1]), min(RC[i], RC[i - 1]) * .9, CB[i - 1], b, 'keo')
        k = 9 if i not in (0, 7) else 7
        for j in range(k):  # váy giáp: vảy bẹ nhọn chúc xuống, hai bên và sau lưng to, bụng nhỏ
            th = 2 * math.pi * (j + .5 * (i % 2)) / k + rs.uniform(-.06, .06); q = np.array([math.sin(th), -math.cos(th), 0]); front = max(math.cos(th), 0); ln = (1.0 - .45 * front) * rs.uniform(.8, 1.2) * RC[i] / 1.3; r = RC[i]; s = a + (e - a) * .34 + q * r * .98
            M.blade([s + [0, 0, .10], s + q * .16 - [0, 0, ln * .4], s + q * (.34 - .16 * front) - [0, 0, ln * .95]], [.36 * r, .40 * r, .24 * r, 0], b, (PL, SP2, PL)[(i + j) % 3], q + [0, 0, .25], thick=.12, cup=.22, n=4, m=1, jag=.2, chart=f'vay{(i + j) % 3}', lite_n=3, small=front > .8 or (M.lod == 1 and j % 2 == 0))
        if 0 < i < 7:  # gai sống lưng
            m = (a + e) / 2 + [0, RC[i] * .92, .1]; ln = (0, .8, .95, 1.1, 1.3, 1.5, 1.2)[i]; M.horn([m, m + [0, ln * .55, .10], m + [0, ln, ln * .55]], .24, b, HN, u=6, n=5, chart='gai')
    # đuôi cuộn
    for i, b in enumerate(TB):
        a, e = TAIL[i], TAIL[i + 1]; d = unit(e - a); r = 1.16 - i * .085; culm(a + d * .08, e, r, b, T, u=11 if i < 6 else 9, chart=f'duoi{i % 2}', up=(0, 0, 1), lite=(3, 6), n=6)
        if i: gum(a, unit(a - TAIL[i - 1]), r * .84, TB[i - 1], b, 'keo2', 8)
        out = unit(np.array([a[0], a[1], 0])); m = (a + e) / 2
        for q, ln in ((unit(out * .7 + [0, 0, .75]), .75), (np.array([0, 0, 1.]) - out * .35, .5)): M.horn([m + unit(q) * r * .9, m + unit(q) * (r + ln * .55) + d * .1, m + unit(q) * (r + ln) + d * .45], .19, b, HN, u=4, n=4, chart='gai', small=ln < .6)
    M.tube([(0, .2, .1), (0, .15, .7), (0, .05, 1.5)], [1.9, 1.75, 1.35], 'Root', T, u=12, n=5, disp=dent, caps=(False, False), lite=(3, 8))
    e = TAIL[10]; d = unit(e - TAIL[9])
    for q, ln in (((0, 0, .45), 2.0), ((0, 0, -.05), 1.5), ((.25, .2, .2), 1.4), ((-.25, -.2, .25), 1.2)): M.blade([e - d * .3, e + d * ln * .5 + np.array(q) * .6, e + d * ln + np.array(q) * 1.5], [.22, .27, 0], 'Tail10', SP, np.cross(d, (0, 0, 1)), thick=.10, n=5, m=1, chart='chop', jag=.2)
    # bờm: lá mục rách và dăm dài, tỏa sau gáy thành vầng gai
    for lay, (n, r0, base, w, y, back) in enumerate(((11, 108, 5.3, .70, 1.05, .45), (10, 96, 4.0, .58, .80, .10), (8, 86, 2.7, .46, .50, -.15))):
        for k in range(n):
            a = math.radians(-r0 + 2 * r0 * k / (n - 1)) + rs.uniform(-.05, .05); q = np.array([math.sin(a), 0, math.cos(a)]); b = np.array([0, y, 9.35]) + q * .75; ln = base * rs.uniform(.72, 1.12) * (1.05 - .22 * abs(math.sin(a))); bone = 'Mane1'
            M.blade([b, b + q * ln * .45 + [0, -.05, 0], b + q * ln * .8 + [0, back * .5, -.05], b + q * ln + [rs.uniform(-.2, .2), back + .2, -.28 * ln * abs(q[0])]], [w * .55, w, w * .72, 0], bone, (LF, SP, LF2, SP2)[(k + lay) % 4], (0, -1, .2), thick=.09, cup=.25, n=5, m=1, jag=.4, chart=f'bom{(k + lay) % 4}', small=M.lod == 1 and (lay == 2 or k % 2 == 1), lite_n=4)
    for x, ln in ((-1.1, 2.4), (-.6, 3.2), (0, 3.7), (.55, 3.0), (1.05, 2.5)): M.blade([(x * .7, 1.0, 9.5), (x, 1.75, 9.2 - ln * .35), (x * 1.2, 1.95, 9.3 - ln)], [.35, .48, .3, 0], 'Mane2', (LF, LF2)[int(x > 0)], (0, 1, .2), thick=.06, cup=.25, n=6, m=1, jag=.4, chart=f'bom{0 if x <= 0 else 2}')
    # vai, tay
    for sx, L in ((-1, 'L'), (1, 'R')):
        c = np.array([sx * 1.75, -.05, 9.15]); M.tube([c + [-sx * .6, 0, -.25], c + [0, 0, .1], c + [sx * .6, 0, -.05], c + [sx * .95, 0, -.4]], [.7, .98, .85, .3], 'Spine6', B, u=11, n=7, disp=dent, caps=(False, True), chart='vai', lite=(3, 6))
        for k, (a, ln) in enumerate(((-.9, 1.1), (-.35, 1.7), (.25, 2.0 if sx < 0 else 1.5), (.85, 1.2))): q = unit([sx * .75, math.sin(a) * .8, .85]); b = c + q * .75 + [0, math.sin(a) * .3, 0]; M.blade([b, b + q * ln * .5 + [sx * .1, 0, .05], b + q * ln + [0, 0, .35]], [.30, .32, .16, 0], 'Spine6', (SP, PL, SP2)[k % 3], unit([sx * -.5, 0, .9]), thick=.16, cup=.15, n=6, m=1, jag=.2, chart=f'gvai{k % 3}')
        J = [AT[f'Arm{L}{k}'] for k in (1, 2, 3)]; J.append(J[2] + [sx * .15, -.35, -1.0])
        for k in range(3):
            n = f'Arm{L}{k + 1}'; d = unit(J[k + 1] - J[k]); culm(J[k] + d * .12, J[k + 1] - d * .1, (.56, .52, .56)[k], n, (A, B, A)[k], u=9, n=6, chart=f'tay{k}', lite=(3, 5))
            if k: gum(J[k], unit(J[k] - J[k - 1]), .46, f'Arm{L}{k}', n, 'keo2', 7)
            for t, ln in ((.3, .9), (.7, .7)): q = unit([sx * .8, .75, .1]); b = J[k] + (J[k + 1] - J[k]) * t + q * .42; M.blade([b, b + q * ln * .5 - [0, 0, .05], b + q * ln + [0, 0, -.35 * ln]], [.2, .2, 0], n, SP2, np.cross(q, d), thick=.10, n=4, m=1, chart='gvai2', small=t > .5)
        p = J[3]; h = f'Arm{L}3'; M.tube([p + [0, 0, .25], p + [0, -.05, -.15], p + [sx * .05, -.15, -.55]], [.45, .62, .40], h, RT, u=9, n=5, disp=dent, chart='ban', lite=(3, 5))
        for off, y, ln in ((-.42, -.2, 1.5), (-.12, -.35, 1.85), (.2, -.32, 1.75), (.46, -.12, 1.4), (-.5 * sx, .15, 1.1)): b = p + [off, y, -.3]; M.horn([b + [0, 0, .15], b + [off * .6, -.35, -ln * .35], b + [off * .9, -.38, -ln * .7], b + [off * .8, .02, -ln]], .2, h, CL, u=5, n=5, chart='vuot', lite=(3, 3))
        P = [J[0] + (J[1] - J[0]) * t + np.array([math.cos(t * 12 * sx), math.sin(t * 12 * sx), 0]) * .72 for t in np.linspace(.12, .95, 10)]; M.tube(P, [.02, .09, .10, .02], f'Arm{L}1', CO, u=4, n=12, caps=(False, False), chart='day', small=True)
    # dây ác mộng quấn thân, nấm
    P = [np.array([math.sin(a), -math.cos(a), 0]) * (np.interp(z, (.9, 3, 5, 6.5, 7.9), (1.72, 1.45, 1.36, 1.5, 1.85))) + [0, 0, z] for a, z in zip(np.linspace(.8, 10.5, 26), np.linspace(2.2, 7.4, 26))]; M.tube(P, [.02, .11, .12, .13, .11, .02], ('hat', (0, 0, 1), [('Spine1', 2.3), ('Spine2', 3.7), ('Spine3', 5.1), ('Spine4', 6.5), ('Spine5', 7.9)]), CO, u=4, n=28, caps=(False, False), lite=(14, 3), chart='day')
    for a, z, r, b in ((2.3, 4.6, .55, 'Spine2'), (2.6, 4.1, .4, 'Spine2'), (4.0, 6.9, .5, 'Spine4'), (1.4, 1.6, .5, 'Root')): q = np.array([math.sin(a), -math.cos(a), 0]); c = q * 1.45 + [0, 0, z]; M.tube([c - [0, 0, .10], c, c + [0, 0, .13], c + [0, 0, .22]], [r * .4, r, r * .75, 0], b, S.shroom, u=9, n=5, caps=(False, False), small=True, hard=70, chart='nam')
    # đầu mãng xà: sọ và mõm một khối dài, sống mũi gồ, gò mày đè lên mắt
    def head(t, th, P):
        x, y, z = P[..., 0], P[..., 1], P[..., 2]; top = np.cos(th); ridge = .10 * step(.35, .05, np.abs(x)) * step(.2, .9, top) + .16 * step(.30, .05, np.abs(z - 12.42)) * step(.3, .15, np.abs(y + 1.4)) * (np.abs(x) > .3); nostr = .16 * step(.3, .1, np.hypot(np.abs(x) - .30, (z - 11.98))) * step(-2.1, -2.35, y); return 1 + ridge + nostr - .26 * eye(x, y, z) + .05 * (noise(x * 2, y * 2, z * 2) - .5) - .10 * step(.4, .9, -top)
    HB = S.culm(live='BDB07A', deep='665E36', dead='AC8E58', dry=.6, moss=.3, glow=.0, nodes=(.30,), belly='B79F66')
    M.tube([(0, 1.05, 11.85), (0, .3, 12.0), (0, -.6, 12.0), (0, -1.5, 11.88), (0, -2.4, 11.74), (0, -2.95, 11.58)], [.55, 1.05, 1.2, 1.14, .96, .78, .68, .60, .0], 'Head', skull(HB), u=18, n=19, flat=(.78, 1.10), up=(0, 0, 1), disp=head, caps=(True, False), hard=70, lite=(8, 9))
    M.tube([(0, .35, 11.25), (0, -.6, 11.0), (0, -1.5, 10.86), (0, -2.4, 10.95)], [.72, .74, .64, .50, .0], 'Head', B, u=10, n=9, flat=(.42, 1.18), up=(0, 0, 1), disp=dent, caps=(True, False), lite=(4, 6))  # hàm dưới há
    mw = lambda c, cap=False: (mix(np.tile(rgb('1A0B1C'), (len(c.t), 1)), S.VIOLET, step(.4, .0, c.t) * .8), np.zeros(len(c.t)), step(.4, .0, c.t) * .7, np.full(len(c.t), .4)); M.tube([(0, .1, 11.5), (0, -1.0, 11.36), (0, -2.1, 11.30)], [.62, .55, .34], 'Head', mw, u=8, n=5, flat=(.45, 1.0), up=(0, 0, 1), lite=(3, 5))
    for sx in (-1, 1):
        for y, ln, up in ((-2.55, .50, 0), (-2.2, .85, 0), (-1.75, .42, 0), (-1.35, .5, 0), (-.95, .36, 0), (-2.1, .45, 1), (-1.75, .62, 1), (-1.3, .38, 1)):
            x = sx * float(np.interp(-y, (.9, 1.5, 2.2, 2.6), (.74, .58, .46, .28))); z = 11.42 if not up else 11.05; g = 1 if up else -1; M.horn([(x, y, z - .1 * g), (x * 1.12, y - .06, z + ln * .5 * g), (x * 1.02, y + .06, z + ln * g)], .125, 'Head', HN, u=5, n=4, chart='rang', small=ln < .45)
        b = 'Brow' + 'LR'[sx > 0]; M.blade([(sx * .30, -2.05, 12.18), (sx * .66, -1.72, 12.52), (sx * 1.02, -1.0, 12.80), (sx * 1.35, -.1, 13.35)], [.20, .34, .30, 0], b, PL, (sx * .45, -.35, .8), thick=.24, cup=.1, n=7, m=2, jag=.2, chart='may')
        for k, (z, ln, dz) in enumerate(((12.2, 1.7, .45), (11.8, 1.9, .05), (11.4, 1.6, -.35))): p = np.array([sx * .95, -.35, z]); M.blade([p, p + [sx * .45, .55, dz * .4], p + [sx * .75, ln, dz * 1.3]], [.26, .30, .2, 0], 'Head', (SP, PL, SP2)[k], (sx, -.35, .1), thick=.12, cup=.15, n=6, m=1, jag=.25, chart=f'gvai{k}')  # má
        # gạc tre: nhánh chính cong vút, hai nhánh phụ; bên phải gãy ngọn
        cut = sx > 0; tip = [(sx * .55, -.1, 12.75), (sx * 1.15, .35, 13.35), (sx * 1.75, .55, 14.3), (sx * 1.65, .30, 15.3)]; H = S.culm(live='A89A66', deep='5A4A30', dead='8D7048', dry=.4, moss=.35, glow=.25, nodes=(.22, .45, .66, .84)); knot = lambda t, th, P: 1 + .22 * sum(np.exp(-((t - q) / .035) ** 2) for q in (.22, .45, .66, .84)) + .15 * (noise(P[..., 0] * 3, P[..., 1] * 3, P[..., 2] * 3) - .5)
        if cut: M.tube(tip[:3], [.30, .27, .24, .22], 'Head', H, u=8, n=12, disp=knot, jag=.45, hollow=.2, caps=(False, True), chart='gac1', lite=(4, 4))
        else: M.tube(tip, [.30, .26, .22, .15, 0], 'Head', H, u=8, n=14, disp=knot, caps=(False, False), chart='gac0', lite=(5, 4))
        for p in ([(sx * 1.2, .38, 13.4), (sx * 1.9, .0, 13.65), (sx * 2.35, -.35, 14.25)], [(sx * 1.6, .5, 14.0), (sx * 2.2, .75, 14.35), (sx * 2.55, .8, 14.95)], [(sx * .75, .1, 12.95), (sx * .8, -.55, 13.4), (sx * 1.0, -.95, 13.95)]): M.horn(p, .16, 'Head', HN, u=5, n=5, chart='nhanh', lite=(3, 3))
        w = [(sx * .42, -2.6, 11.72), (sx * 1.05, -3.05, 11.55), (sx * 1.65, -2.75, 10.9), (sx * 1.85, -2.6, 10.0), (sx * 2.25, -2.75, 9.4)]; M.tube(w, [.09, .075, .06, .045, .01], 'Head', RT, u=5, n=11, caps=(False, False), chart='rau', lite=(5, 3))
    for x, ln in ((-.28, .9), (0, 1.35), (.25, 1.0)): M.blade([(x, -2.0, 10.95), (x * 1.3, -2.15, 10.9 - ln * .5), (x * 1.2, -1.85, 10.9 - ln)], [.12, .15, 0], 'Head', LF2, (0, -1, 0), thick=.05, n=5, m=1, jag=.35, chart='rau2')
    for y, z, ln in ((.75, 12.55, .8), (.2, 12.95, .95), (-.45, 12.95, .7)): M.horn([(0, y, z - .1), (0, y + ln * .35, z + ln * .5), (0, y + ln * .9, z + ln * .8)], .16, 'Head', HN, u=5, n=5, chart='gai')

META = dict(kind='TreTramDot', scale=1.3, height=14.2, radius=4.3, eyes=[('Head', (-.82, -1.58, 12.10), (.26, .74, .26), 0), ('Head', (.82, -1.58, 12.10), (.26, .74, .26), 0)],
            anchors=dict(Head=('Head', (0, -1.6, 11.9)), Center=('Spine3', (0, 0, 5.8)), Mouth=('Head', (0, -2.4, 11.2)), Foot=('Root', (0, 0, 0))))
