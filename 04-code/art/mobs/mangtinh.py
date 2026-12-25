"""Măng Tinh: búp măng già nghìn năm, bẹ lá thành giáp gai, thân rách toạc thành miệng, đứng trên bộ rễ vuốt."""
import math
import numpy as np
from mobkit import unit, step, noise, rgb, mix
import sonquai as S

BONES = [('Root', None, (0, 0, .55)), ('Belly', 'Root', (0, 0, .85)), ('Chest', 'Belly', (0, 0, 1.35)), ('Head', 'Chest', (0, 0, 1.8)), ('Tip', 'Head', (0, -.02, 2.65)),
         ('Sheath1', 'Belly', (0, 0, .9)), ('Sheath2', 'Chest', (0, 0, 1.4)), ('Sheath3', 'Head', (0, 0, 2.0)),
         ('LegFL', 'Root', (-.55, -.45, .62)), ('LegFR', 'Root', (.55, -.45, .62)), ('LegBL', 'Root', (-.5, .5, .62)), ('LegBR', 'Root', (.5, .5, .62)),
         ('ArmL', 'Chest', (-1.0, -.35, 1.3)), ('ArmR', 'Chest', (1.0, -.35, 1.3)), ('BrowL', 'Head', (-.46, -.95, 2.07)), ('BrowR', 'Head', (.46, -.95, 2.07))]
ZS = np.array([.35, .6, .9, 1.25, 1.65, 2.05, 2.45, 2.85, 3.3]); RS = np.array([.48, .66, .84, .98, 1.05, .96, .66, .38, .14])
SPINE = ('hat', (0, 0, 1), [('Root', .5), ('Belly', .85), ('Chest', 1.35), ('Head', 1.8), ('Tip', 2.75)])
def axis(z): k = max(z - 2.2, 0); return np.array([.10 * k, .22 * k * k, z])  # ngọn vẹo ra sau

EYES = ((-.42, 2.00), (.44, 1.97))
def eye(x, z):  # hốc mắt xếch, trong thấp ngoài cao
    o = 0
    for (ex, ez), g in zip(EYES, (-1, 1)):
        u, v = (x - ex) * g, z - ez; a = .5; p, q = u * math.cos(a) + v * math.sin(a), -u * math.sin(a) + v * math.cos(a); o = np.maximum(o, step(1.25, .62, np.sqrt((p / .42) ** 2 + (q / .23) ** 2)))
    return o
def maw(x, z):  # miệng rách theo thớ: mép lởm chởm, lệch
    top = 1.58 + .05 * np.sin(x * 23) + .16 * x + .30 * x * x; bot = 1.03 + .07 * np.sin(x * 19 + 1) + .55 * x * x + .05 * x
    return step(.0, .05, top - z) * step(.0, .05, z - bot) * step(.90, .76, np.abs(x + .03))

def flesh(c, cap=False):
    C, h, e, r = S.culm(live='E6D6A4', deep='A08A58', dead='BFA066', dry=.35, moss=.0, glow=.25, nodes=())(c); x, z = c.P[:, 0], c.P[:, 2]; front = c.P[:, 1] < -.2
    E = eye(x, z) * front; m = maw(x, z) * front; rim = np.clip(step(.0, .3, eye(x, z)) + step(.0, .3, maw(x, z)), 0, 1) * front
    C = mix(C, rgb('3A2226'), step(1.75, 1.2, np.abs(x) * 1.2 + .3 * np.abs(z - 1.7)) * .25 * front); C = mix(C, rgb('47222E'), rim * .85); C = mix(C, rgb('0C070F'), np.maximum(E, m)); deep = m * step(.32, 0, np.abs(z - 1.30 - .3 * x * x)) * step(.75, .25, np.abs(x))
    C = mix(C, S.VIOLET, deep * (.4 + .6 * noise(x * 9, z * 13))); return C, h * (1 - np.maximum(E, m)), np.maximum(e * (1 - np.maximum(E, m)), deep * (.35 + .65 * noise(x * 9, z * 13))), r

def build(M):
    front = np.r_[np.linspace(-np.pi, -1.2, 6)[:-1], np.linspace(-1.15, 1.15, 25), np.linspace(1.2, np.pi, 6)[1:]]
    def disp(t, th, P):
        x, z, f = P[..., 0], P[..., 2], (P[..., 1] < -.2); e = eye(x, z) * f; m = maw(x, z) * f; lump = .05 * np.sin(th * 5 + z * 2) + .07 * (noise(x * 2, P[..., 1] * 2, z * 2) - .5)
        brow = .10 * step(.45, .1, np.abs(z - 2.16 - .3 * np.abs(x))) * f * step(.8, .3, np.abs(x)); lip = .06 * (step(.22, .02, np.abs(z - 1.6 - .3 * x * x)) + step(.2, .02, np.abs(z - 1.08 - .5 * x * x))) * f * step(.8, .5, np.abs(x))
        return 1 + lump + brow + lip - .20 * e - .34 * m
    zz = np.r_[ZS]; M.tube([axis(z) for z in zz], RS, SPINE, flesh, u=len(front) - 1, n=26, up=(0, -1, 0), thetas=front, disp=disp, caps=(True, False), hard=75, lite=(12, 14))
    # răng dăm: mọc lởm chởm từ hai mép rách
    R = lambda z: float(np.interp(z, ZS, RS))
    def on(a, z, k=1.): d = np.array([math.sin(a), -math.cos(a), 0]); return axis(z) + d * R(z) * k, d
    tooth = S.claw('8A6A44', 'F2E4BC', 'D8C08C')
    for x, ln, up in ((-.64, .24, 0), (-.40, .46, 0), (-.12, .28, 0), (.14, .32, 0), (.42, .50, 0), (.66, .22, 0), (-.54, .34, 1), (-.24, .44, 1), (.02, .28, 1), (.28, .42, 1), (.56, .30, 1)):
        a = math.asin(x / 1.1); z = 1.05 + .55 * x * x if up else 1.63 + .3 * x * x + .14 * x; p, d = on(a, z, .97); g = 1 if up else -1; M.horn([p - [0, 0, .06 * g], p + d * .06 + [0, 0, ln * .55 * g], p + d * .02 + [.02 * g, 0, ln * g]], .10, 'Head' if not up else 'Chest', tooth, u=5, n=4, small=abs(x) > .6, chart='rang')
    # giáp bẹ: ba tầng, mũi cong ra như móc, tấm to tấm nhỏ, có tấm gãy
    rs = np.random.RandomState(4); shell = [S.husk('74502F', '43291D', tip=.8), S.husk('4E3626', '2C1C18', '170F14', moss=.5, tip=.8), S.husk('8A6238', '553A24', moss=.1, tip=.8)]
    for bone, z, n, a0, w, h, out in (('Sheath1', .5, 8, .0, .54, .80, .62), ('Sheath2', 1.08, 6, 1.12, .62, 1.45, 1.45), ('Sheath3', 1.72, 5, 1.15, .54, 1.5, 1.05)):
        for i in range(n):
            a = 2 * math.pi * i / n if bone == 'Sheath1' else a0 + (2 * math.pi - 2 * a0) * i / (n - 1); a += rs.uniform(-.08, .08); hh = h * rs.uniform(.82, 1.18); ww = w * rs.uniform(.9, 1.1); broken = (bone, i) in (('Sheath2', 1), ('Sheath3', 3), ('Sheath1', 5)); ft = bone == 'Sheath1' and math.cos(a) > .6
            if ft: hh *= .62
            if broken: hh *= .62
            b, d = on(a, z, 1.0); q, _ = on(a, z + hh * .5, 1.05); e, _ = on(a + rs.uniform(-.1, .1), min(z + hh, 3.0), 1.02); o = out * rs.uniform(.8, 1.35)
            M.blade([b - d * .03, q + d * .12, e + d * (o * .55) + [0, 0, -.04], e + d * o + [0, 0, .42 * o if not broken else -.05]], [ww * .8, ww, ww * .78, ww * .4, .0] if not broken else [ww * .8, ww, ww * .95, ww * .7], bone, shell[(i + len(bone) + rs.randint(2)) % 3], d, thick=.1, cup=.34, n=7, m=2, jag=.14, ridge=1.3, split=.3 if broken else 0, lite_n=5)
    # bẹ trán: ba tấm chồng mái ngói, khép lên thành mũi giáo
    for a, z, w, h, o in ((0.05, 2.12, .40, 1.05, .10), (-.72, 1.98, .42, 1.15, .24), (.80, 2.02, .40, 1.0, .30)):
        b, d = on(a, z, 1.04); q, _ = on(a, z + h * .5, 1.12); e, _ = on(a, z + h * .85, 1.2); M.blade([b - d * .02, q + d * .05, e + d * o * .5, e + d * o + [0, 0, h * .22]], [w * .75, w, w * .8, w * .4, 0], 'Head', shell[int(a * 9) % 3], d, thick=.1, cup=.42, n=8, m=2, jag=.12, ridge=1.3, lite_n=4)
    # gai lưng: rễ khí mọc thành sừng dọc sống lưng
    for a, z, ln in ((3.0, 1.0, .5), (3.3, 1.5, .62), (2.95, 2.0, .55), (2.2, 1.35, .4), (4.05, 1.75, .42)):
        p, d = on(a, z, 1.); M.horn([p, p + d * ln * .6 + [0, 0, .08], p + d * ln + [0, 0, ln * .75]], .11, 'Chest' if z < 1.8 else 'Head', S.claw(), u=6, n=5, small=z == 1.35, chart='gai')
    # mày: hai tấm bẹ cứng sập xuống che nửa hốc mắt
    for g, b in ((-1, 'BrowL'), (1, 'BrowR')):
        p = [np.array([g * .05, -.95, 2.06]), np.array([g * .36, -.97, 2.30]), np.array([g * .72, -.76, 2.54]), np.array([g * (1.2 if g < 0 else 1.02), -.50, 3.0])]; M.blade(p, [.09, .14, .16, .12, .0], b, S.husk('6E5033', '3E2A20', '1C131A', tip=.72, moss=0), (0, -.7, .7), thick=.12, cup=.15, n=7, m=2, jag=.1, lite_n=4)
    # ngọn: mũi giáo xoắn với lá non rách
    for i, (a, ln, w) in enumerate(((.4, 1.6, .34), (2.4, 2.0, .36), (4.4, 1.45, .32))):
        b = axis(2.55); d = np.array([math.sin(a), -math.cos(a), 0]); t = axis(3.05) + [0, .02, 0]; M.blade([b + d * .5, b + d * .36 + [0, 0, .4], t + d * .12, t + d * (-.02 if i == 1 else .08) + [.05, .16, ln * .55]], [w, w * 1.05, w * .6, 0], 'Tip', S.husk('8E8040', '5C5A2B', '2C2A1C', tip=.8, moss=.2), d, thick=.08, cup=.4, n=7, m=2, jag=.1)
    for a, ln, dz in ((-1.0, .62, -.05), (1.9, .75, .12), (3.3, .6, -.1)):
        b = axis(3.1); d = np.array([math.sin(a), -math.cos(a), 0]); M.blade([b, b + d * ln * .5 + [0, 0, .3 + dz], b + d * ln + [0, 0, .12 + dz], b + d * ln * 1.25 + [0, 0, -.25 + dz]], [.07, .22, .17, 0], 'Tip', S.leaf(), (0, 0, 1), thick=.02, cup=.3, n=7, m=1, jag=.4)
    # chân: chùm rễ xoắn bám đất như móng
    gnarl = lambda t, th, P: 1 + .16 * np.sin(th * 3 + t * 7) + .22 * (noise(P[..., 0] * 5, P[..., 1] * 5, P[..., 2] * 5) - .5); rt = S.root(moss=.12, damp=.45); cl = S.claw('3E2C22', 'E0CC98', '6B5236')
    for b, sx, sy in (('LegFL', -1, -1), ('LegFR', 1, -1), ('LegBL', -1, 1), ('LegBR', 1, 1)):
        h = np.array([sx * .5, sy * .42, .72]); kn = h + [sx * .34, sy * .24, -.12]; f = h + [sx * .38, sy * .34, -.56]; M.tube([h, kn, f], [.30, .25, .19, .20], b, rt, u=8, n=7, disp=gnarl, caps=(False, True), lite=(4, 5), chart='chan')
        an = math.atan2(sx, -sy)
        for k, da in enumerate((-.75, 0, .7)):
            d = np.array([math.sin(an + da), -math.cos(an + da), 0]); ln = (.42, .55, .46)[k]; M.horn([f + [0, 0, .06], f + d * ln * .55 + [0, 0, .06], f + d * ln + [0, 0, -.13]], .10, b, cl, u=5, n=5, lite=(3, 3), chart='vuot')
        d = np.array([math.sin(an + 1.7), -math.cos(an + 1.7), 0]); M.tube([h + [0, 0, -.1], h + d * .22 + [sx * .15, sy * .1, -.3], f + d * .3 + [0, 0, -.13]], [.10, .08, .02], b, rt, u=4, n=5, caps=(False, False), small=True, chart='re')
    # tay: rễ khẳng khiu, bàn tay ba vuốt dài
    for b, g in (('ArmL', -1), ('ArmR', 1)):
        s0 = np.array([g * .92, -.35, 1.32]); el = s0 + [g * .72, -.02, .12]; w = s0 + [g * .98, -.82, -.30]; M.tube([s0, el, w], [.26, .20, .18, .25], b, rt, u=8, n=8, disp=gnarl, caps=(False, True), lite=(5, 4), chart='tay')
        for k, (dx, dz, ln) in enumerate(((-.26, .06, .66), (.02, .12, .86), (.28, .04, .72), (.14, -.18, .45))):
            p = w + [dx * .5, 0, dz * .3]; M.horn([p, p + [dx * 1.1 + g * .06, -ln * .6, dz + .03], p + [dx * 1.3 + g * .02, -ln, dz - .42]], .115, b, cl, u=5, n=5, lite=(3, 3), small=k == 3, chart='vuot')
        M.blade([s0 + [0, 0, .05], s0 + [g * .22, -.02, .12], s0 + [g * .5, .04, .22], s0 + [g * .72, .1, .42]], [.2, .24, .15, 0], b, shell[1], (0, -.35, 1), thick=.07, cup=.35, n=6, m=1, jag=.15)
    # dây ác mộng siết quanh thân, nấm mọc lưng
    for z0, a0, turn, w in ((.95, 1.5, 3.3, .055), (2.25, .9, 4.4, .045)):
        P = []
        for k in range(16): a = a0 + turn * k / 15; z = z0 + .16 * math.sin(k * .9) + .015 * k; P.append(on(a, z, 1.09 + .03 * math.sin(k * 2))[0])
        M.tube(P, [.01, w, w, w * 1.2, w, .01], SPINE, S.cord(.6), u=4, n=16, caps=(False, False), lite=(8, 3), chart='day')
    for a, z, r in ((2.35, 2.35, .24), (2.62, 2.15, .17), (4.2, 1.2, .2)):
        p, d = on(a, z, 1.); c = p + d * .14; M.tube([c - [0, 0, .05], c, c + [0, 0, .06], c + [0, 0, .10]], [r * .4, r, r * .75, .0], 'Head' if z > 1.8 else 'Chest', S.shroom, u=8, n=5, caps=(False, False), small=True, hard=70, chart='nam')

META = dict(kind='MangTinh', scale=1.5, height=4.1, radius=1.5, eyes=[('Head', (EYES[0][0], -.84, EYES[0][1]), (.40, .12, .15), -28), ('Head', (EYES[1][0], -.84, EYES[1][1]), (.40, .12, .15), 28)],
            anchors=dict(Head=('Head', (0, -.4, 2.3)), Center=('Belly', (0, 0, 1.4)), Mouth=('Head', (0, -1.1, 1.35)), Foot=('Root', (0, 0, 0))))
