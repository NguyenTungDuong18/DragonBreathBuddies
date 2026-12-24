"""Dựng bốn rồng Trưởng thành (cấp 25 trở lên) từ công thức: thần thú oai phong, thân dài khoảng 33 stud, không cánh, năm vuốt.
  python3 build_adult.py [Fire Wind Ice Storm] [--fast]   (--fast: chỉ dựng trong bộ nhớ)
Mọi số đo ở đây tính theo "đơn vị dựng"; lúc xuất nhân S = 1.55 ra stud. Trước -Y, trên +Z.
Ra: AdultDragons.blend, Adult*.fbx, src/shared/MeshData/DragonAdult*.luau. Phần riêng từng hệ ở adult_elements.py"""
import sys, os, math, copy, inspect, pickle, hashlib, tempfile
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(os.path.dirname(HERE)); sys.path[:0] = [HERE, os.path.join(ROOT, 'art', 'lib')]
import numpy as np
from adult_core import *
S = 1.55
OUTLINE = .034
TAILS = 8
BONES = [('Root', None), ('Spine2', 'Root'), ('Spine1', 'Spine2'), ('Neck1', 'Spine1'), ('Neck2', 'Neck1'), ('Neck3', 'Neck2'), ('Head', 'Neck3'), ('Jaw', 'Head'), ('Beard', 'Jaw'),
         ('Spine3', 'Spine2'), ('Spine4', 'Spine3'), ('Spine5', 'Spine4'), ('Tail1', 'Spine5')]+[(f'Tail{i}', f'Tail{i-1}') for i in range(2, TAILS+1)]+[('TailTip', f'Tail{TAILS}'),
         ('ManeL1', 'Head'), ('ManeL2', 'ManeL1'), ('ManeR1', 'Head'), ('ManeR2', 'ManeR1'), ('ManeC1', 'Head'), ('ManeC2', 'ManeC1'), ('ManeN1', 'Neck3'), ('ManeN2', 'ManeN1'), ('ManeM1', 'Neck2'), ('ManeM2', 'ManeM1'),
         ('WhiskerL1', 'Head'), ('WhiskerL2', 'WhiskerL1'), ('WhiskerR1', 'Head'), ('WhiskerR2', 'WhiskerR1'), ('EyelidL', 'Head'), ('EyelidR', 'Head')]
for _c, _p in (('F', 'Spine1'), ('B', 'Spine4')):
    for _s in 'LR': BONES += [(f'Leg{_c}{_s}1', _p), (f'Leg{_c}{_s}2', f'Leg{_c}{_s}1'), (f'Leg{_c}{_s}3', f'Leg{_c}{_s}2')]
BN = [b for b, _ in BONES]; I = BN.index
NEXT = dict(Root='Spine3', Spine2='Spine1', Spine1='Neck1', Neck1='Neck2', Neck2='Neck3', Neck3='Head', Spine3='Spine4', Spine4='Spine5', Spine5='Tail1', **{f'Tail{i}': f'Tail{i+1}' for i in range(1, TAILS)}, **{f'Tail{TAILS}': 'TailTip'},
            **{f'{m}1': f'{m}2' for m in ('ManeL', 'ManeR', 'ManeC', 'ManeN', 'ManeM', 'WhiskerL', 'WhiskerR', 'LegFL', 'LegFR', 'LegBL', 'LegBR')}, **{f'{m}2': f'{m}3' for m in ('LegFL', 'LegFR', 'LegBL', 'LegBR')})
def side(b):
    """tên xương đối xứng"""
    for a, c in (('ManeL', 'ManeR'), ('WhiskerL', 'WhiskerR'), ('EyelidL', 'EyelidR'), ('LegFL', 'LegFR'), ('LegBL', 'LegBR')):
        if b.startswith(a): return c+b[len(a):]
        if b.startswith(c): return a+b[len(c):]
    return b
FLIP = [I(side(b)) for b in BN]
tri = lambda *h: [rgb(x) for x in h]       # (sáng, giữa, tối)
X = np.array([1, 0, 0.]); bk = np.array([0, 1., 0]); up = np.array([0, 0, 1.])

HC = np.array([0, -3.98, 7.62]); HS = 1.2            # đầu viết trong hệ riêng rồi phóng và dời
def hp(*p): return HC+HS*np.array(p, float)
SPINE = [(-3.74, 7.54, .40), (-3.44, 7.22, .43), (-3.16, 6.65, .47), (-3.10, 5.9, .53), (-3.22, 5.1, .61), (-3.12, 4.28, .73), (-2.64, 3.56, .88), (-1.85, 3.16, .95), (-.9, 3.10, .83), (.1, 3.22, .70), (1.1, 3.34, .62), (2.1, 3.36, .68), (3.0, 3.14, .70),
         (3.9, 2.6, .61), (4.9, 1.98, .545), (6.1, 1.54, .495), (7.4, 1.56, .45), (8.6, 1.95, .405), (9.8, 2.0, .36), (11.0, 1.58, .31), (12.1, 1.45, .262), (13.1, 1.96, .213), (13.7, 2.85, .165), (13.95, 3.7, .13)]
E_, B_ = 0, 1
HEAD = [(0, .10, .10, .42, .56, .37, 0, E_, 0, 0, 0, 0), (.27, .02, -.12, .19, .42, .26, .20, E_, 0, 0, 0, 0), (0, -.86, -.005, .26, .74, .155, .16, B_, -.05, 0, .07, .18), (0, -.72, .165, .075, .62, .07, .10, B_, .10, 0, .035, 0),
        (0, -1.50, .05, .20, .17, .135, .10, E_, 0, 0, 0, 0), (.155, -1.45, .085, .095, .16, .085, .06, E_, 0, 0, 0, 0), (0, -1.63, -.05, .13, .08, .11, .07, E_, 0, 0, 0, 0), (.31, -.38, .335, .10, .36, .07, .09, B_, .20, -.545, .035, 0),
        (0, -.72, -.345, .21, .72, .085, .10, B_, -.02, 0, .045, .30), (0, -1.36, -.33, .135, .14, .115, .07, E_, 0, 0, 0, 0), (.28, -.02, -.33, .10, .32, .15, .14, E_, 0, 0, 0, 0)]
DENTS = [(.165, -1.605, .105, .036, .06, .030), (.41, -.40, .165, .10, .24, .10)]
# vòng 2: nét thêm cho đầu (hệ riêng của đầu): gò má, gờ mày cong vuốt ra sau, cánh mũi phồng, hõm trước mắt. Mắt và mí vẫn tính trên đầu cũ (b0) nên xương mí không lệch
HX = [(.40, -.36, -.13, .12, .22, .085, .10, 0), (.21, -.90, .275, .085, .16, .060, .10, 0), (.34, -.52, .368, .115, .26, .064, .10, 0), (.47, -.14, .425, .105, .26, .062, .10, 0), (.56, .16, .46, .085, .20, .055, .09, 0), (.205, -1.40, .035, .085, .15, .085, .07, 0), (.30, -.86, .13, .10, .13, .075, .07, 1)]
RD = (-.80, -1.02, -.10, .36, .305, .18)      # bo tròn tiết diện mõm: yA, yB, tâm z, bán kính z, bán kính x, độ thon
LEGS = [[(.60, -1.72, 2.72, .56), (1.06, -1.08, 1.66, .375), (.98, -1.86, .74, .215), (.98, -1.92, .28, .21)], [(.58, 2.62, 2.74, .64), (1.10, 1.98, 1.70, .43), (1.02, 3.16, .92, .215), (1.02, 2.98, .30, .21)]]
FEET = [(.98, -2.10, .20, .34, .44, .21), (1.02, 2.78, .20, .34, .44, .21)]
LM = [(0, .84, -1.38, 2.30, .50, .60, .52, .20), (0, 1.04, -1.50, 1.24, .32, .40, .40, .14), (0, 1.12, -.98, 1.70, .17, .19, .17, .06),      # chân trước: cơ cánh tay, cơ cẳng, mũi khuỷu
      (1, .86, 2.50, 2.28, .56, .74, .68, .22), (1, 1.04, 2.74, 1.36, .32, .46, .40, .14), (1, 1.04, 3.30, .88, .20, .19, .20, .07), (1, .80, 2.10, 2.50, .36, .44, .40, .18)]      # chân sau: đùi (cơ tứ đầu, cơ gân), bắp chân, gót
TOES = [(-.31, -.28, .105), (-.105, -.46, .115), (.105, -.46, .115), (.31, -.28, .105)]
ANKLE = [(.98, -1.89, .56), (1.02, 3.10, .62)]
MUS = [(0, -1.95, 2.78, .86, .92, 1.02, .5), (.66, -1.42, 2.86, .40, .66, .66, .35), (.60, 2.36, 2.84, .42, .80, .66, .35)]      # ức sâu, vai, hông

SPEC = dict(
    Fire=dict(
        body=tri('#FF8A45', '#EA5A2C', '#B3302A'), belly=tri('#FFEDB4', '#FFCF73', '#D98A3C'), line=rgb('#7A2420'), sock=tri('#9C2A28', '#7A1D24', '#54131F'),
        mane=[tri('#8E1E28', '#741724', '#54101E'), tri('#D9362B', '#BE2A2A', '#8E1E28'), tri('#FF7A2F', '#F25F2A', '#C43D29'), tri('#FFD65C', '#FFC23D', '#F58F2F')],
        fin=[tri('#A3242C', '#8A1B28', '#641320'), tri('#F0502F', '#D93A2B', '#A3242C'), tri('#FFD25A', '#FFB636', '#F0802F')],
        scale=tri('#FFC24A', '#F08A33', '#8A1E26'), plate=tri('#B32B2C', '#8E1F28', '#5E1420'), rim=tri('#FFE48A', '#FFC23D', '#C9772A'), glow=rgb('#FFF1B8'), glow2=rgb('#FFC23D'),
        horn=tri('#FFE9B8', '#E2B06A', '#9A5A38'), horntip=rgb('#4A1420'), claw=tri('#FFF3D6', '#E8C48C', '#8A4A38'), whisk=tri('#FFD25A', '#FFB03A', '#D9632B'), ear=rgb('#7A1D24'), ink=rgb('#4A1420'),
        iris=[rgb('#E2471F'), rgb('#FF9A2A'), rgb('#FFD84A'), rgb('#FFFBD0')], sclera=rgb('#3A0D18'), out=(.24, .055, .10),
        cloth=dict(base=rgb('#232A66'), a=rgb('#FFD34F'), b=rgb('#FFF4DC'), c=rgb('#E23B3B'), hem=rgb('#FFD34F'), hem2=rgb('#A3242C')), leather=tri('#7A3B2A', '#5C2A22', '#3E1A1A')),
    Wind=dict(
        body=tri('#7FE6CE', '#36BFA9', '#16807E'), belly=tri('#FAFFF4', '#D6F3E2', '#8CC9BC'), line=rgb('#1A6E70'), sock=tri('#1E8F8A', '#13686B', '#0F474F'),
        mane=[tri('#1B8A86', '#126C6E', '#0E4E55'), tri('#5FD6C6', '#2CB0A6', '#157F7E'), tri('#C9FBEC', '#8BE6D4', '#3BB4AB'), tri('#FFFFFF', '#DDFCF2', '#86DCCD')],
        fin=[tri('#1B8A86', '#126C6E', '#0E4E55'), tri('#5FD6C6', '#35B9AC', '#1A8784'), tri('#FFFFFF', '#CFF9EC', '#7FD8C8')],
        scale=tri('#D9FFF1', '#7FE3D0', '#125E63'), plate=tri('#1E7F80', '#12595F', '#0C3C46'), rim=tri('#F6FFB8', '#CBE86A', '#7DA83E'), glow=rgb('#F4FFFB'), glow2=rgb('#A9F5DC'),
        horn=tri('#FBFFE0', '#CFE08E', '#7C9A48'), horntip=rgb('#0F3D46'), claw=tri('#FBFFEE', '#D6E8C4', '#5F8F78'), whisk=tri('#FFFFFF', '#D8FFF1', '#7FD3C3'), ear=rgb('#12595F'), ink=rgb('#0F3D46'),
        iris=[rgb('#14A08C'), rgb('#4FE0B0'), rgb('#C8FF7A'), rgb('#FBFFD8')], sclera=rgb('#08262E'), out=(.045, .19, .225), bamboo=tri('#F0FAAE', '#BFE36B', '#7DB548'),
        cloth=dict(base=rgb('#A32A42'), a=rgb('#FFE07A'), b=rgb('#FFF8E6'), c=rgb('#0F4E56'), hem=rgb('#FFE07A'), hem2=rgb('#6E1A36')), leather=tri('#6E4A34', '#523427', '#36211E')),
    Ice=dict(
        body=tri('#A9E2FF', '#5DB2EA', '#2E72BC'), belly=tri('#FFFFFF', '#E4EEFF', '#A9B8E6'), line=rgb('#3A5FA6'), sock=tri('#3E78C6', '#2C579E', '#1D3B74'),
        mane=[tri('#3E86C9', '#2C66AC', '#1E4788'), tri('#8FD6FA', '#5DB2EA', '#3178BE'), tri('#E2F6FF', '#B4DFFA', '#7299DE'), tri('#FFFFFF', '#E4DEFF', '#A99BF0')],
        fin=[tri('#3E86C9', '#2C66AC', '#1E4788'), tri('#C6ECFF', '#8CCBF3', '#5C8EDB'), tri('#FFFFFF', '#DAD2FF', '#A99BF0')],
        scale=tri('#F4FBFF', '#B4DFFA', '#234F94'), plate=tri('#4E7FD0', '#2F57A6', '#1B346E'), rim=tri('#FFFFFF', '#D9DCFF', '#8F8BE0'), glow=rgb('#F7FEFF'), glow2=rgb('#C9C2FF'),
        horn=tri('#FFFFFF', '#CFE4FF', '#7C90D8'), horntip=rgb('#6E5FD0'), claw=tri('#FFFFFF', '#D6E2FF', '#6E86CC'), whisk=tri('#FFFFFF', '#DCEBFF', '#94AEE6'), ear=rgb('#2F57A6'), ink=rgb('#16305C'),
        iris=[rgb('#5B7BF0'), rgb('#7FC8FF'), rgb('#C6F4FF'), rgb('#FFFFFF')], sclera=rgb('#0C1B3C'), out=(.066, .145, .30),
        cloth=dict(base=rgb('#5E2360'), a=rgb('#FFD879'), b=rgb('#FFF6EA'), c=rgb('#D94C6A'), hem=rgb('#E4E0FF'), hem2=rgb('#38184A')), leather=tri('#5B4A7A', '#42345E', '#2A2142')),
    Storm=dict(
        body=tri('#A88AFA', '#7A54DB', '#46299E'), belly=tri('#FFF9CF', '#F6DC84', '#C49544'), line=rgb('#5B3680'), sock=tri('#46309A', '#33207A', '#22145A'),
        mane=[tri('#4B2FA0', '#371F82', '#251262'), tri('#FFC93A', '#F2A92B', '#B8701F'), tri('#FFE45C', '#FFCB35', '#E0902A'), tri('#FFFDDC', '#FFF08A', '#FFC93A')],
        fin=[tri('#4B2FA0', '#371F82', '#251262'), tri('#FFC93A', '#F2A92B', '#C07A22'), tri('#FFF9C0', '#FFE45C', '#F2B136')],
        scale=tri('#D9C8FF', '#A98CF6', '#33207A'), plate=tri('#4A2F9C', '#321C78', '#201052'), rim=tri('#FFF08A', '#FFC93A', '#B8781F'), glow=rgb('#FFFBD6'), glow2=rgb('#C8F04A'),
        horn=tri('#FFF6D0', '#DDBE78', '#8A6640'), horntip=rgb('#C8F04A'), claw=tri('#FFFAE0', '#E6D29A', '#6A4C8A'), whisk=tri('#FFF08A', '#FFD640', '#D98E2C'), ear=rgb('#321C78'), ink=rgb('#24124F'),
        iris=[rgb('#E89A1C'), rgb('#FFD640'), rgb('#E8FF5A'), rgb('#FFFFE8')], sclera=rgb('#160A34'), out=(.115, .055, .26), lime=rgb('#C8F04A'),
        cloth=dict(base=rgb('#164A4A'), a=rgb('#FFE45C'), b=rgb('#FFFBE6'), c=rgb('#D93F5E'), hem=rgb('#C8F04A'), hem2=rgb('#0E2F36')), leather=tri('#4A3560', '#352449', '#221634')))
BRONZE = tri('#F2D08A', '#B9843C', '#6B4423')
LIGHT = unit([0, -.30, .95])
def tone(n, hi=.62, lo=-.12): k = n@LIGHT; return np.where(k > hi, 0, np.where(k > lo, 1, 2))
def fn(V, F): return unit(np.cross(V[F[:, 1]]-V[F[:, 0]], V[F[:, 2]]-V[F[:, 0]]))
def cel(V, F, C, bands, mode='strip'):
    """C mang (i, j) của loft; bands(i) -> bộ 3 tông. 'strip': cả dải dọc một tông; 'face': từng mặt; 'edge': dải trên sáng, dưới tối (lưỡi gươm)."""
    n = np.cross(V[F[:, 1]]-V[F[:, 0]], V[F[:, 2]]-V[F[:, 0]]); i = np.round(C[:, 0, 0]).astype(int); j = np.round(C[:, 0, 1]).astype(int)
    if mode == 'strip': A = np.zeros((j.max()+1, 3)); np.add.at(A, j, n); t = tone(unit(A), .40, -.25)[j]
    else: t = tone(unit(n), .35, -.25)
    return np.array([bands(a)[b] for a, b in zip(i, t)])
IJ = lambda seg: (lambda i, a: np.array([i, int(round((a/np.pi*seg-1)/2)), 0.]))
def lock(path, nrm, w, t, bands, seg=6, lens=1.2, mode='strip'): V, F, C = loft(path, nrm, w, t, IJ(seg), seg, lens); return V, F, cel(V, F, C, bands, mode)
def band(cols, cuts, n): return lambda i: cols[int(np.searchsorted(cuts, (i+.5)/(n-1)))]
def eye_bn(b): return np.eye(len(BN))[I(b)]

class Base:
    NOL = False      # True: mảnh thêm vào không có nét viền (lớp bờm trong, chi tiết nhỏ)
    SOCKZ = (1.30, 1.36); FAT = 1.; YC = -.20; PZ = 6.95; SKE = .42      # SKE: hệ số dung sai rút gọn da, nhỏ = da mịn hơn
    def __init__(s, el):
        s.el = el; s.k = k = SPEC[el]; f = s.FAT; hd = []
        for q in HEAD: hd.append((*hp(*q[:3]), *(HS*np.array(q[3:6])), q[6]*HS, *q[7:10], q[10]*HS, q[11]))
        W = lambda q: (*hp(*q[:3]), *(HS*np.array(q[3:6]))); toes = [[(f_[0]+t[0], f_[1]+t[1], .135, t[2]+.01, .215, .125) for t in TOES] for f_ in FEET]; s.toes = np.array(toes)
        s.sdf = ([(y, z, r*(1+(f-1)*min(1, max(0, (6.9-z)/2)))) for y, z, r in SPINE], hd, LEGS, FEET, toes, [W(q) for q in DENTS], [(*m[:3], *(np.array(m[3:6])*f), m[6]) for m in MUS]); s.b0 = Body(*s.sdf); s.sdf2 = s.sdf+([(*W(q), q[6]*HS, q[7]) for q in HX], [(m[0], *m[1:4], *m[4:7], m[7]) for m in LM], [HC[1], HC[2], HS, RD[2], RD[3], RD[4], RD[5], RD[0], RD[1]]); s.b = Body(*s.sdf2); s.g = Geo(BN); s.k['out3'] = k['out']
        s.tip = dict(Head=(0, -1.6, .1), Jaw=(0, -1.4, -.1), Beard=(0, .2, -.8), TailTip=(0, .3, .9), EyelidL=(.05, -.1, 0), EyelidR=(-.05, -.1, 0), LegFL3=(0, -.6, -.35), LegFR3=(0, -.6, -.35), LegBL3=(0, -.6, -.35), LegBR3=(0, -.6, -.35), ManeL2=(.2, 1, 0), ManeR2=(-.2, 1, 0), ManeC2=(0, 1, .2), ManeN2=(0, .8, -.2), ManeM2=(0, .8, -.3), WhiskerL2=(.4, 1, 0), WhiskerR2=(-.4, 1, 0))
        s.bones(); s.skin(); s.eyes(); s.mouth_parts(); s.claws(); s.face(); s.head_bits(); s.mane(); s.belly(); s.fins(); s.scales(); s.armor(); s.tail_tip(); s.marks(); s.harness()
    # ------------------------------------------------------------ xương + trọng số
    def u_of(s, y, z): return s.b.sp[np.argmin((s.b.sp[:, 1]-y)**2+(s.b.sp[:, 2]-z)**2), 4]
    def bones(s):
        b = s.b; ch = [('Neck3', -3.14, 5.45), ('Neck2', -3.12, 4.28), ('Neck1', -2.50, 3.45), ('Spine1', -1.05, 3.10), ('Spine2', -.35, 3.16), ('Spine3', .55, 3.28), ('Spine4', 1.75, 3.36), ('Spine5', 3.20, 3.05)]
        U = {n: s.u_of(y, z) for n, y, z in ch}; ut = np.linspace(U['Spine5'], b.L-.02, TAILS+2)[1:]
        for i in range(TAILS): U[f'Tail{i+1}'] = ut[i]
        s.U = U; s.J = {n: tuple(b.at(u)[0]) for n, u in U.items()}; s.J['Root'] = s.J['Spine2']; s.J['Head'] = tuple(hp(0, .30, -.10)); s.J['Jaw'] = tuple(hp(0, -.02, -.24)); s.J['Beard'] = tuple(hp(0, -1.20, -.44)); s.J['TailTip'] = tuple(b.at(b.L)[0])
        for n, *q in (('ManeL', hp(.42, .30, .10), hp(.66, 1.25, .0)), ('ManeC', hp(0, .30, .46), hp(0, 1.25, .62)), ('WhiskerL', hp(.24, -1.28, .0), hp(.75, -.55, -.12)), ('LegFL', LEGS[0][0], LEGS[0][1], ANKLE[0]), ('LegBL', LEGS[1][0], LEGS[1][1], ANKLE[1])):
            for m, v in enumerate(q):
                v = np.array(v[:3], float); s.J[f'{n}{m+1}'] = tuple(v)
                if n[-1] == 'L': s.J[side(f'{n}{m+1}')] = tuple(v*[-1, 1, 1])
        for n, y, z in (('ManeN', -3.14, 6.1), ('ManeM', -3.18, 4.8)): p, t, d, r = b.at(s.u_of(y, z)); s.J[n+'1'] = tuple(p+d*r*.9); s.J[n+'2'] = tuple(p+d*(r+.55)-np.array([0, 0, .55]))
        o = [n for n, *_ in ch]+[f'Tail{i}' for i in range(1, TAILS+1)]; s.chain = o; m = o.index('Spine2'); s.cuts = []
        for a, b_ in zip(o[:-1], o[1:]): s.cuts.append((U[a] if o.index(a) < m else U[b_], a, b_))
        us = np.array([c[0] for c in s.cuts]+[b.L]); gap = np.diff(us); s.cuts = [(u, .47*min(gap[i], gap[i-1] if i else gap[i]), a, b_) for i, (u, a, b_) in enumerate(s.cuts)]
    def body_w(s, u):
        W = np.zeros((len(u), len(BN))); prev = np.ones(len(u))
        for c, w, a, b in s.cuts: k = sstep(c-w, c+w, u); W[:, I(a)] += prev*(1-k); prev = prev*k
        W[:, I(f'Tail{TAILS}')] += prev; return W
    def weights(s, P):
        """Trọng số trơn theo vị trí, dùng chung cho da và các mảnh bám trên thân."""
        P = np.asarray(P, float).reshape(-1, 3); q = s.b.parts(P); W = s.body_w(q[:, 4])
        for n, y in ((0, -1), (1, 1)):
            m = np.sign(P[:, 1]-.4) == y; l = sstep(-.02, .55, q[:, 2]-q[:, 3])*m*(q[:, 3] < .5); W *= (1-l)[:, None]
            k = np.array(LEGS[n])[:, :3]; Q = P.copy(); Q[:, 0] = np.abs(Q[:, 0]); nn = unit(unit(k[1]-k[0])+unit(k[2]-k[1])); lo = sstep(-.26, .26, (Q-k[1])@nn); ft = sstep(-.18, .16, (Q-ANKLE[n])@unit([0, -.35, -1.]))
            for sd, sg in (('L', 1), ('R', -1)):
                a = l*(P[:, 0]*sg >= 0); c = 'FB'[n]; W[:, I(f'Leg{c}{sd}1')] += a*(1-lo); W[:, I(f'Leg{c}{sd}2')] += a*lo*(1-ft); W[:, I(f'Leg{c}{sd}3')] += a*lo*ft
        h = sstep(-.26, .20, q[:, 2]-q[:, 1]); h = np.maximum(h, sstep(-3.75, -4.0, P[:, 1])*(P[:, 2] > 6.6)); W *= (1-h)[:, None]; W[:, I('Head')] += h; return W
    def one(s, p): return s.weights(np.asarray(p)[None])[0]
    def rigid(s, p, V): return np.repeat(s.one(p)[None], len(V), 0)
    def flip(s, W): return W[..., FLIP]
    def pair(s, V, F, C, W, tag, cull=True):
        """thêm mảnh bên trái (+x) và bản đối xứng bên phải"""
        if cull: F, C = s.cull(V, F, C, tag)
        if not len(F): return
        w = W(V) if callable(W) else eye_bn(W) if isinstance(W, str) else W; ol = 0. if s.NOL else None; s.g.add(V, F, C, w, tag=tag, ol=ol); V2, F2, C2 = mirror(V, F, C); s.g.add(V2, F2, C2, s.flip(w), tag=tag, ol=ol)
    def cull(s, V, F, C, tag):
        """bỏ các mặt nằm hẳn dưới da, không bao giờ thấy"""
        if tag in ('lid', 'mouth', 'fang'): return F, C
        k = ~(s.b.d(V) < -.035)[F].all(1); return F[k], C[k]
    def put(s, V, F, C, W, tag, cull=True):
        if cull: F, C = s.cull(V, F, C, tag)
        if len(F): s.g.add(V, F, C, W(V) if callable(W) else W, tag=tag, ol=0. if s.NOL else None)
    def emit(s, pr, V, F, C, W, tag): (s.pair if pr else s.put)(V, F, C, W, tag)
    def flow(s, base, b1, b2, root, L, a=(.02, .38), c=(.38, .85)):
        """gốc -> xương 1 -> xương 2 theo khoảng cách tới gốc: tóc, râu"""
        A = base if isinstance(base, np.ndarray) else eye_bn(base)
        def f(V): t = np.linalg.norm(V-root, axis=1)/L; x, y = sstep(*a, t)[:, None], sstep(*c, t)[:, None]; return A*(1-x)+(eye_bn(b1)*(1-y)+eye_bn(b2)*y)*x
        return f
    def out(s, p, D, f=None):
        """điểm trên mặt trụ thân (không tính chân, đầu) từ trục p theo hướng D"""
        D = unit(np.atleast_2d(D)); p = np.broadcast_to(p, D.shape); lo, hi = np.full(len(D), .05), np.full(len(D), 2.2)
        for _ in range(26): m = (lo+hi)/2; q = s.b.parts(p+D*m[:, None]); i = np.minimum(q[:, 2], q[:, 1] if f else 9) < 0; lo, hi = np.where(i, m, lo), np.where(i, hi, m)
        return p+D*lo[:, None]
    # ------------------------------------------------------------ da
    LIPT, LIPZ = [0, .10, .26, .50, .76, 1], [-.140, -.200, -.200, -.160, -.205, -.315]
    def zlip(s, x, y):
        """đường miệng: chúc xuống ở khóe, không cười"""
        t = np.clip((y+1.72)/(s.YC+1.72), 0, 1); return np.interp(t, np.linspace(0, 1, 60), curve(np.c_[s.LIPT, s.LIPZ, np.zeros(6)], 60, np.linspace(0, 1, 60))[:, 1]) if False else np.interp(t, s.LIPT, s.LIPZ)+.02*np.exp(-(x/.05)**2)*(1-sstep(0, .3, t))
    def surface(s):
        b = s.b
        def size(V):
            q = b.parts(V); h = np.clip(np.interp(q[:, 4], b.sp[:, 4], .44*b.sp[:, 3]), .10, .32); on = sstep(.14, 0, q[:, 1]-np.minimum(q[:, 2], q[:, 3])); h = h*(1-on)+.135*on
            h = np.where(q[:, 3] < np.minimum(q[:, 1], q[:, 2])-.03, .18, h); h = np.where(V[:, 2] < .46, .135, h); m = np.linalg.norm((V-hp(0, -.85, -.12))/[.48, 1.25, .42], axis=1); return np.where(m < 1, .075, h)
        return base_mesh(b, size, (-1.55, -6.25, -.1), (1.55, 14.35, 8.6))
    def skin(s):
        b, k = s.b, s.k; src = ''.join(inspect.getsource(f) for f in (Base.cut_skin, Base.surface, Base.zlip)); key = hashlib.md5(repr((s.sdf2, open(os.path.join(HERE, 'adult_core.py')).read(), src, s.SOCKZ, s.YC, s.LIPT, s.LIPZ)).encode()).hexdigest(); fn_ = os.path.join(tempfile.gettempdir(), f'adult_skin_{key}.pkl')
        if os.path.exists(fn_): S_ = pickle.load(open(fn_, 'rb')); S_.b = b
        else: S_ = s.cut_skin(); S_.b = S_.hull.b = None; pickle.dump(S_, open(fn_, 'wb')); S_.b = b
        s.build_skin(S_, True); H = S_.hull; H.b = b; s.build_skin(H, False)
    def cut_skin(s):
        b, k = s.b, s.k; V, F = s.surface()
        def soft(a, n):                                    # làm trơn trường trên lưới để đường ranh tông không gợn
            e = np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]); k_ = np.bincount(e[:, 0], minlength=len(V))
            for _ in range(n): a = .4*a+.6*np.bincount(e[:, 0], a[e[:, 1]], len(V))/k_
            return a
        x, y, z = V.T; yl, zl = (y-HC[1])/HS, (z-HC[2])/HS; q = b.parts(V); N = b.grad(V); cv, u = b.ventral(V); t = np.clip((yl+1.72)/(s.YC+1.72), 0, 2); hd = (yl < .4) & (zl > -.75)
        g = np.where(hd & (yl < s.YC+.3), (zl-s.zlip(x, yl))/np.maximum(.0165*np.sqrt(np.clip(1-t**4, 0, 1)), .003), 40.); g = np.where(yl > s.YC+.12, np.abs(g)+2, g)
        bel = np.minimum(cv-.70, 5*(q[:, 3]-q[:, 2])+.35); bel = np.where(q[:, 1] < q[:, 2]-.02, np.minimum(bel, (hp(0, 0, -.62)[2]-z)*3), bel); cream = soft(np.where(hd & (yl < .1), (-.385-zl)*4-np.clip(yl+.15, 0, 9)*3, bel), 3); ao = b.ao(V, N)
        lit = soft(N@LIGHT, 4)-.24*soft(1-ao, 6); lit = soft(lit, 2); an = np.arctan2(x-1.0, -(y-np.where(y < .4, -1.8, 2.9))); sock = (np.where(y < .4, s.SOCKZ[0], s.SOCKZ[1])+.13*np.sin(5*an)-z)*4
        S_ = Skin(b, V, F, dict(x=x, g=g, cream=cream, u=u, lit=lit, sock=sock, y=y, z=z)); S_.V[np.abs(S_.V[:, 0]) < 1e-9, 0] = 0; S_.cut('x'); S_.drop(S_.ff('x') > 0); S_.V[S_.V[:, 0] < 1e-7, 0] = 0
        near = lambda: ((S_.ff('y')-HC[1])/HS < s.YC+.10) & ((S_.ff('z')-HC[2])/HS > -.7) & (np.abs(S_.ff('g')) < 60)
        S_.cut('g', 0, near(), .25); S_.cut('g', 1, near(), .02); S_.cut('g', -1, near(), .02); S_.cut('cream', 0, None, .16); S_.cut('lit', .60, S_.ff('cream') < 0, .2); S_.cut('lit', -.14, S_.ff('cream') < 0, .2)
        S_.reproject(); n0 = len(S_.F); v = (S_.V-HC)/HS; mz = (v[:, 1] < .0) & (v[:, 2] < .3) & (v[:, 2] > -.6); hd = (v[:, 1] < .7) & (v[:, 2] > -.75); cr = S_.f('cream') > .02
        S_.simplify(eps=s.SKE*np.where((np.abs(S_.f('g')) < 1e-6) & mz, .008, np.where(S_.V[:, 2] < .6, .055, np.where(mz, .017, np.where(hd, .034, np.where(cr, .07, np.where((np.abs(S_.V[:, 0]) > .6) & (S_.V[:, 2] < 2.2), .08, .088)))))), lmax=1.2)
        H = copy.copy(S_); H.V, H.F, H.A, H.T, H.lock = S_.V.copy(), S_.F.copy(), S_.A.copy(), S_.T & 3, S_.lock.copy(); H.simplify(eps=.075, lmax=1.3); S_.hull = H; print('skin', n0, '->', len(S_.F), 'vỏ', len(H.F)); return S_
    def build_skin(s, S_, main):
        b, k = s.b, s.k; F, V = S_.F, S_.V; cr, L, g = (S_.ff(n) for n in ('cream', 'lit', 'g')); yf, zf = (S_.ff('y')-HC[1])/HS, S_.ff('z')
        t = np.where(L > .60, 0, np.where(L > -.14, 1, 2)); C = np.array(k['body'])[t]; C = np.where((cr > 0)[:, None], np.where((zf < HC[2]-.62*HS)[:, None], k['belly'][2], np.array(k['belly'])[np.minimum(t+1, 2)]), C)
        lip = (np.abs(g) < 1) & (yf < s.YC+.04); C[lip] = k['ink']*.8
        N = b.grad(V); ao = b.ao(V, N); dk = mix(np.ones(3), k['body'][2]*.9, .8); C3 = np.repeat(C[:, None], 3, 1)
        sk = (sstep(-.9, 2.1, S_.f('sock'))*(V[:, 2] < 2.2))[F][..., None]; C3 = C3*(1-sk)+np.array(k['sock'])[t][:, None, :]*sk      # đùi -> cổ chân chuyển sắc mềm, không còn ranh giới đi tất
        a = ((1-sstep(.35, .95, ao))*(.5+.38*(V[:, 2] < 2.8)))[F][..., None]; C3 = C3*(1-a)+C3*dk*a      # chân: khe giữa các khối cơ tối hơn để thấy đường cơ
        vv = b.ventral(V)[0]; a = (sstep(.05, .85, vv)[F]*.42)[..., None]*(cr <= 0)[:, None, None]; C3 = C3*(1-a)+C3*dk*a      # chuyển sắc từ lưng xuống bụng: sườn dưới tối dần
        # tách môi: đỉnh trên đường miệng được nhân đôi, môi dưới theo xương Jaw
        yl = (V[:, 1]-HC[1])/HS; gz = np.abs(S_.f('g')) < 1e-7; front = gz & (yl < s.YC+.05) & (V[:, 2] > hp(0, 0, -.7)[2]); cand = np.where(front)[0]; ang = np.arctan2(V[cand, 0], -(yl[cand]-s.YC-.05)*HS); cand = cand[np.argsort(ang)]; idx, cn = cand[:-1], cand[-1]
        dup = {a: len(V)+i for i, a in enumerate(idx)}; F2 = F.copy()
        for f in np.where((g < 0) & np.isin(F, idx).any(1))[0]: F2[f] = [dup.get(a, a) for a in F[f]]
        V = np.r_[V, V[idx]]; N = np.r_[N, N[idx]]; low = np.r_[S_.f('g') < 0, np.ones(len(idx), bool)]; low[np.where(gz)[0]] = False; low[len(low)-len(idx):] = True
        mid = V[:, 0] < 1e-9; mp = np.arange(len(V)); o = np.where(~mid)[0]; mp[o] = len(V)+np.arange(len(o)); FF = np.r_[F2, mp[F2][:, ::-1]]; CC = np.r_[C3, C3[:, ::-1]]; m = np.array([-1, 1, 1.]); N[mid, 0] = 0; N = unit(N)
        VV = np.r_[V, V[o]*m]; NN = np.r_[N, N[o]*m]; low = np.r_[low, low[o]]; W = s.weights(VV); x, y, z = VV.T; y = (y-HC[1])/HS; z = (z-HC[2])/HS
        if main:
            A = [[] for _ in VV]
            for a, b_, c in FF: A[a] += [b_, c]; A[b_] += [a, c]; A[c] += [a, b_]
            for _ in range(5): W = .5*W+.5*np.array([W[q].mean(0) if q else W[i_] for i_, q in enumerate(A)])
        j = low*sstep(s.YC+.10, s.YC-.26, y)*sstep(-.80, -.62, z); W *= (1-j)[:, None]; W[:, I('Jaw')] += j; lip = np.where((y < s.YC+.05) & (z > -.6), .25+.75*sstep(.03, .13, np.abs(z-s.zlip(x*0+x, y))), 1.)
        if not main:                                       # trọng số vỏ lấy từ đỉnh da trùng vị trí để viền không tách khỏi thân
            from scipy.spatial import cKDTree; W = np.zeros_like(W); a = s.low1
            for q in (0, 1): i = np.where(low == q)[0]; o_ = np.where(a == q)[0]; W[i] = s.W0[o_][cKDTree(s.V0[o_]).query(VV[i])[1]]
            s.hullskin = (VV, FF, NN[FF], W, lip); return
        s.low1 = low; s.g.add(VV, FF, CC, W, NN, 'skin', lip); s.lipU = np.r_[idx, cn]; s.lipL = np.r_[[dup[a] for a in idx], cn]; s.V0 = VV; s.W0 = W; s.mp = mp
    # ------------------------------------------------------------ mắt: hẹp, xếch, con ngươi dọc, mống mắt phát sáng trong hốc tối
    EYE = dict(p=(.40, -.44, .165), az=44, el=2, tilt=17, A=.300, B=.135)
    def eyes(s):
        b, k, E = s.b0, s.k, s.EYE; az, el = math.radians(E['az']), math.radians(E['el']); n = np.array([math.sin(az)*math.cos(el), -math.cos(az)*math.cos(el), math.sin(el)]); U = unit(np.cross([0, 0, 1.], n)); Vv = np.cross(n, U); U = U if U[0] > 0 else -U; Vv = Vv if Vv[2] > 0 else -Vv
        c, sn = math.cos(math.radians(E['tilt'])), math.sin(math.radians(E['tilt'])); U, Vv = U*c+Vv*sn, Vv*c-U*sn; A, B = E['A'], E['B']; ce = hp(*E['p']); ce = b.march((ce+n*.9)[None], -n)[0]; s.eye = (ce, n, U, Vv)
        u0 = np.linspace(-1, 1, 9); gu, gv = np.meshgrid(u0*A, u0*B); gu, gv = gu.ravel(), gv.ravel(); dp = (b.march(ce+np.outer(gu, U)+np.outer(gv, Vv)+n*.5, -n)-ce)@n; M = np.c_[np.ones(81), gu, gv, gu**2]; q = np.linalg.lstsq(M, dp, rcond=None)[0]; lift = (dp-M@q).max()*.75
        depth = lambda u, v: q[0]+q[1]*u+q[2]*v+q[3]*u*u+lift+.035*(1-np.clip((u/A)**2+(v/B)**2, 0, 1))+.008; pt = lambda u, v, o=0.: ce+np.outer(u, U)+np.outer(v, Vv)+n*(depth(u, v)+o)[:, None]
        # viền hạnh nhân: mí trên gần thẳng (bị gờ mày đè), mí dưới cong, hai góc nhọn
        hi = lambda u: B*(.62*(1-np.abs(u/A)**2.6)+.16*(u/A)-.02); lo = lambda u: -B*(.98*np.clip(1-np.abs(u/A)**2.2, 0, 1)**.85)+B*.10*(u/A); m = 9; uu = A*np.cos(np.linspace(np.pi, 0, m)); ring = lambda uu_: (np.r_[uu_, uu_[::-1][1:-1]], np.r_[hi(uu_), lo(uu_)[::-1][1:-1]]); EU, EV = ring(uu); M_ = len(EU)
        ink = k['ink']*.45; dark, midc, lite, glow = k['iris']; cu, cv = -.035, -.012; th = np.arctan2(EV-cv, EU-cu)
        def lim(a, c_, e=.006): return a, np.clip(c_, lo(a)+e, hi(a)-e)
        R = [pt(*lim(cu+r*np.cos(th)*w, cv+r*np.sin(th))) for r, w in ((B*.42, 1), (B*.80, 1), (B*1.02, 1))]+[pt(EU, EV)]
        V, F, C = patch(R, lambda i, j, at: [None, mix(lite, midc, sstep(-.3, .9, math.sin(th[at[1] % M_]))), mix(midc, dark, .55), k['sclera']][max(i+1, 1) if i >= 0 else 1] if i >= 0 else glow, center=pt(np.array([cu]), np.array([cv]))[0]); s.pair(*s.fix(V, F, C, n), 'Head', 'eye')
        t = np.array([[0, 1], [.30, .1], [0, -1], [-.30, .1]]); P = pt(*lim(cu+t[:, 0]*B*.42, cv+t[:, 1]*B*.92), .010); V, F, C = patch([P], lambda i, j: ink, center=pt(np.array([cu]), np.array([cv]), .013)[0]); s.pair(*s.fix(V, F, C, n), 'Head', 'eye')      # con ngươi dọc
        for sd in (1, -1):
            a = np.arange(5)*2*np.pi/5; P = pt(cu-.030*sd+.026*np.cos(a), cv+.052+.022*np.sin(a), .017); V, F, C = s.fix(P, np.array([(0, 1, 2), (0, 2, 3), (0, 3, 4)]), np.ones((3, 3, 3)), n); (V, F, C) = (V, F, C) if sd > 0 else mirror(V, F, C); s.g.add(V, F, C, 'Head', tag='eye')
        # hốc mắt tối, kéo dài thành vệt nhọn ra sau và xuống sống mũi
        d = unit(np.c_[EU/A**2, EV/B**2]); wd = .040+.150*np.exp(-((EU/A-1)/.22)**2)+.085*np.exp(-((EU/A+1)/.20)**2); hd = lambda e, o: s.b.march(pt(EU+d[:, 0]*e, EV+d[:, 1]*e*.62, .5), -n)+n*o; R = [pt(EU, EV, .006), pt(EU+d[:, 0]*wd*.45, EV+d[:, 1]*wd*.40, .016), hd(wd, .004)]
        V, F, C = patch(R, lambda i, j: ink if i == 0 else k['ink']*.8); s.pair(*s.fix(V, F, C, n), 'Head', 'eye')
        # mí mắt: nằm chìm dưới da lúc mở; chớp = đẩy ra theo n
        HID = .17; pl = lambda u, v, o: ce+np.outer(u, U)+np.outer(v, Vv)+n*(depth(u, v)+o-HID)[:, None]; sk = k['body']; R = [pl(EU*1.02, EV*1.05, .014+0*EU)[::2], pl(EU*1.08, EV*1.12, -.05+0*EU)[::2]]; V, F, C = patch(R, lambda i, j: mix(sk[1], sk[2], .5), center=pl(np.zeros(1), np.zeros(1), .022)[0]); s.pair(*s.fix(V, F, C, n), 'EyelidL', 'lid')
        t = np.linspace(-1, 1, 6); P = pl(A*.9*t, lo(A*.9*t)*.35, .032+0*t); V, F, C = loft(P, n, .024*np.sqrt(np.clip(1.02-t*t, 0, 1)), .014+0*t, lambda i, a: ink, 4); s.pair(V, F, C, 'EyelidL', 'lid')
        s.J['EyelidL'] = tuple(ce+n*(depth(np.zeros(1), np.zeros(1))[0]-HID)); s.J['EyelidR'] = tuple(np.array(s.J['EyelidL'])*[-1, 1, 1]); s.lidn = n; s.HID = HID
    def fix(s, V, F, C, n):
        """đảm bảo mảnh hở quay mặt về phía n"""
        a = np.cross(V[F[:, 1]]-V[F[:, 0]], V[F[:, 2]]-V[F[:, 0]]).sum(0)@n; return (V, F, C) if a > 0 else (V, F[:, ::-1], C[:, ::-1])
    # ------------------------------------------------------------ miệng, nanh
    def mouth_parts(s):
        V0, W0, mp = s.V0, s.W0, s.mp; J, H = I('Jaw'), I('Head'); full = lambda l: np.r_[mp[l[1:]][::-1], l]; red, deep = rgb('#7A1C30'), rgb('#3E0D1E'); back = hp(0, s.YC+.12, -.24)
        for lip, sg in ((full(s.lipU), 1), (full(s.lipL), -1)):
            P = V0[lip]; m = len(P); rows = [P]; ws = [W0[lip]]; f = np.clip((back[1]-P[:, 1])/(back[1]-P[:, 1].min()), 0, 1)
            for t, h in ((.25, .09), (1, 0)): Q = P*(1-t)+back*t; Q[:, 0] = P[:, 0]*(1-.55*t); Q[:, 2] += sg*h*np.sqrt(f)*(1.1 if sg < 0 else 1); w = np.zeros_like(W0[lip]); j = W0[lip][:, J]*(1-t**2) if sg < 0 else 0*f; w[:, J] = j; w[:, H] = 1-j; rows.append(Q); ws.append(w)
            V, F, C = patch(rows, lambda i, jj: red if i < 1 else deep, closed=False); V, F, C = s.fix(V, F, C, np.array([0, 0, -sg])); s.g.add(V, F, C, np.concatenate(ws), tag='mouth')
        t = np.linspace(0, 1, 6); path = np.array([hp(0, -.40-.95*a, -.29+.03*math.sin(a*3)) for a in t]); V, F, C = loft(path, [0, 0, 1], .19*np.sqrt(np.clip(1-t**3*.85, 0, 1)), .04+0*t, lambda i, a: rgb('#D9505E') if math.sin(a) > 0 else rgb('#8E2436'), 4, 1.); s.g.add(V, F, C, 'Jaw', tag='mouth')
        iv, iv2 = rgb('#FFFBEA'), rgb('#E2CFA0')
        def tooth(y, ln, rd, low, lean=0., sink=.02):
            """nanh cong: trên chĩa xuống, dưới chĩa lên, ôm ngoài môi"""
            z = s.zlip(np.array([.2]), np.array([y]))[0]; p = s.b.march(np.array([[1.6, hp(0, y, 0)[1], hp(0, 0, z+(-.09 if low else .10))[2]]]), [-1, 0, 0])[0]; t = np.linspace(0, 1, 3); sg = 1 if low else -1
            ln = ln+.08; P = p+np.outer(t, [-.03, lean, sg*ln])+np.outer(np.sin(t*np.pi), [.022, -.02, 0])+np.array([sink-.045, 0, -sg*.02]); r = rd*(1-t**1.4*.97); V, F, C = loft(P, [1, 0, 0], r*1.15, r*.8, lambda i, a: iv if math.sin(a) > -.2 else iv2, 4, 1.); s.pair(V, F, C, 'Jaw' if low else 'Head', 'fang')
        for q in ((-1.42, .30, .068, 0, .05), (-1.12, .135, .042, 0), (-.90, .115, .036, 0), (-1.27, .205, .052, 1, .02), (-1.00, .10, .034, 1)): tooth(*q)
        def teeth(lip, low, ys):
            """5 răng đều, to vừa nhìn rõ, dọc cung môi phía sau nanh (vị trí theo y của đầu), chóp ba mặt"""
            P = V0[lip[:-1]]; sg = 1 if low else -1
            for yl in ys:
                i = int(np.argmin(abs(P[:, 1]-(HC[1]+HS*yl)))); p = P[i]; T = unit(P[min(i+2, len(P)-1)]-P[max(i-2, 0)])
                inw = unit(np.array([-p[0]*2, 0, 0])+np.array([0, .6, 0])*(abs(p[0]) < .12)); lat = unit(np.cross(T, [0, 0, 1.])); c = p+inw*.03+np.array([0, 0, sg*.015]); a_ = 2*np.pi*np.arange(3)/3
                V = np.r_[c+np.outer(np.cos(a_)*.042, T)+np.outer(np.sin(a_)*.042, lat), (c+np.array([0, 0, sg*.21])+inw*.025)[None]]; F = np.array([(0, 1, 3), (1, 2, 3), (2, 0, 3)]); C = np.array([[iv, iv2, iv2], [iv2, iv2, iv2], [iv, iv, iv2]])
                V, F, C = s.fix(V, F, C, -inw); s.pair(V, F, C, 'Jaw' if low else 'Head', 'fang', False)
        teeth(s.lipU, False, (-.80, -.64, -.50, -.37, -.25)); teeth(s.lipL, True, (-.78, -.62, -.48, -.35, -.24))
    # ------------------------------------------------------------ năm vuốt mỗi chân
    def claws(s):
        k = s.k['claw']
        for q, foot in enumerate(s.toes):
            f = FEET[q]; it = [(t, unit([(t[0]-f[0])*1.3, -1, 0]), 1.) for t in foot]+[((f[0]+.03, f[1]+.34, .15, .15, .2, .13), np.array([.15, 1, 0.]), .85)]
            for t, d, z in it:
                d = unit(d); p = np.array([t[0], t[1], .15])+d*np.linalg.norm([t[3]*d[0], t[4]*d[1]])*.55; u = np.linspace(0, 1, 3); P = p+np.outer(u*.52*z, d)+np.outer(.10*np.sin(u*2.6)-.115*u**2, up); r = .095*z*np.array([1, .78, .03])
                V, F, C = loft(P, [0, 0, 1], r*.85, r*1.1, IJ(4), 4, 1.); C = cel(V, F, C, lambda i: k, 'strip'); s.pair(V, F, C, s.weights, 'claw')
            for t in foot:                                     # đệm ngón: mũ vảy tròn trên mỗi đốt ngón
                c = np.array([t[0], t[1]-t[4]*.15, t[2]+t[5]*.74]); R_ = t[3]*.80; a_ = 2*np.pi*np.arange(6)/6; V = np.r_[c+np.outer(np.cos(a_)*R_, X)+np.outer(np.sin(a_)*R_*1.35, bk), (c+np.array([0, -.02, .07]))[None]]
                F = np.array([(j, (j+1) % 6, 6) for j in range(6)]); C = np.array([[k[2], k[2], k[1]] for j in range(6)]); V, F, C = s.fix(V, F, C, up); s.pair(V, F, C, s.weights, 'claw')
    # ------------------------------------------------------------ khối dùng chung
    def blade(s, ctrl, nr, w, th, cols, cuts, W, tag, n=7, prof=None, pr=True, seg=4, mode='strip', raw=False):
        """lưỡi: khối dẹt nhọn đầu theo đường cong. nr = hướng mặt dẹt"""
        P = np.asarray(ctrl, float) if raw else curve(ctrl, n); n = len(P); q = np.linspace(0, 1, n); pw = np.interp(q, *(prof or ([0, .2, .5, .8, 1], [.75, 1, .85, .45, 0]))); wd, tk = w*pw, th*np.interp(q, [0, .3, .7, 1], [.9, 1, .7, 0])
        if mode == 'strip' and s.GRAD and tag in s.GRADTAGS and len(cols) > 1: V, F, C = s.grad_loft(P, nr, wd, tk, cols, cuts, seg)
        else: V, F, C = lock(P, nr, wd, tk, band(cols, cuts, n), seg, 1., mode)
        s.emit(pr, V, F, C, W, tag)
    GRAD = True; GRADTAGS = ('mane', 'nape', 'crest', 'fin', 'beard', 'tuft', 'tailtip', 'frill', 'ear')
    def grad_loft(s, P, nr, wd, tk, cols, cuts, seg):
        """lưỡi chuyển sắc gốc -> ngọn theo các tông của từng đoạn màu; tông sáng/tối lấy theo hướng mặt, chuyển mềm nửa nấc"""
        n = len(P); T = unit(np.gradient(P, axis=0)); nr = np.broadcast_to(np.asarray(nr, float), P.shape); U = unit(nr-(nr*T).sum(1)[:, None]*T); Sd = np.cross(T, U)
        ed = np.r_[0, np.asarray(cuts, float), 1][:len(cols)+1]; cen = (ed[:-1]+ed[1:])/2; cen[0] = 0; cen[-1] = 1; cl = np.array([[np.asarray(t_, float) for t_ in c_] for c_ in cols])    # (đoạn, tông, rgb)
        def at(y, tau):
            tq = np.clip(tau, 0, 2); i0 = min(int(tq), 1); c = cl[:, i0]*(1-(tq-i0))+cl[:, i0+1]*(tq-i0); return np.array([np.interp(y, cen, c[:, j]) for j in range(3)])
        def col(i, a):
            nv = unit(math.cos(a)/max(wd[i], .03)*Sd[i]+math.sin(a)/max(tk[i], .02)*U[i]); lit = nv@LIGHT; tau = np.clip(2*(.40-lit)/.65, 0, 2); tq = np.round(tau); tau = tq+(tau-tq)*.35
            return np.stack([at(i/(n-1), tau), at((i+1)/(n-1), tau)])
        return loft(P, nr, wd, tk, col, seg, 1.)
    def plate(s, p, n, T, shape, sz, W, cols=None, rim=None, h=.07, inner=.74, pr=True, tag='plate', dome=.05, lift0=.45):
        """tấm giáp: viền kim loại nổi, lòng tối; mép sau vênh lên để tấm trên đè tấm dưới. shape = [(dọc, ngang)]"""
        k = s.k; cols = cols or k['plate']; rim = rim or k['rim']; n = unit(n); T = unit(np.asarray(T, float)-(np.asarray(T, float)@n)*n); Sd = np.cross(n, T); a = np.array(shape, float)[:, 0]; c = np.array(shape, float)[:, 1]; lf = h*(lift0+(1-lift0)*(a-a.min())/(a.max()-a.min())); cen = np.array([a.mean(), 0])
        # mặt giáp là vòm trơn khớp theo da rồi nâng lên khỏi chỗ cao nhất, nên không bị cơ bắp chọc thủng
        gx, gy = np.meshgrid(np.linspace(a.min(), a.max(), 6), np.linspace(-1, 1, 5)*np.abs(c).max()); gx, gy = gx.ravel(), gy.ravel(); on = lambda x, y: s.b.march(p+n*.9+(np.outer(x, T)+np.outer(y, Sd))*sz, -n); dep = np.maximum((on(gx, gy)-p)@n, -.55*sz); B_ = lambda x, y: np.c_[np.ones(len(x)), x, y, x*x, y*y]; cf = np.linalg.lstsq(B_(gx, gy), dep, rcond=None)[0]; lf = lf+np.quantile(dep-B_(gx, gy)@cf, .86)*.9+.075
        at = lambda f, e: (lambda x, y: p+(np.outer(x, T)+np.outer(y, Sd))*sz+n*np.maximum(B_(x, y)@cf+np.asarray(e), (on(x, y)-p)@n+(.075 if f < 1.02 else -.12)+(.03 if f < .9 else 0))[:, None])(cen[0]+(a-cen[0])*f, c*f); c0 = at(0, lf.mean()+h*.2+dome)[0]
        V, F, C = patch([at(1.03, lf-h-.20), at(1., lf), at(inner+.06, lf+.022), at(inner, lf-.012)], lambda i, j: k['ink'], center=None); m = len(a); o = len(V); V = np.r_[V, c0[None]]; F = np.r_[F, [(o, 3*m+j, 3*m+(j+1) % m) for j in range(m)]]; C = np.zeros((len(F), 3, 3)); V, F, C = s.fix(V, F, C, n); ring = np.min(F, 1)//m; tn = tone(fn(V, F), .55, -.1); tn2 = tone(unit(np.cross(V[F[:, 1]]-V[F[:, 0]], V[F[:, 2]]-V[F[:, 0]])), .5, 0)
        for i in range(len(F)): C[i] = k['ink']*.85 if ring[i] == 0 else rim[tn[i]] if ring[i] == 1 else cols[2]*.7 if ring[i] == 2 else cols[tn2[i]]
        q_ = ring < 2; s.emit(pr, V, F[q_], C[q_], W, tag); s.emit(pr, V, F[~q_], C[~q_], W, 'inlay')
    def disc(s, p, n, R, W, pr=True, m=10, star=8, h=.06, rot=0., cols=None, lite=False):
        """mặt trống đồng Đông Sơn nổi khối: viền đồng vát cạnh, vành răng cưa, vành chim Lạc (hoặc chấm), ngôi sao 12-14 cánh có núm"""
        k = s.k; b_, dk, gl = cols or (BRONZE, BRONZE[2]*.55, k['glow2']); n = unit(n); lite = lite or R <= .27; tiny = R < .22
        if not lite: star = max(star, 12)
        M = 8 if tiny else 12 if lite else 16 if R < .40 else 20; U = unit(np.cross([0, 0, 1.] if abs(n[2]) < .9 else [0, 1., 0], n)); Vv = np.cross(n, U); h = max(h, .045)
        A = 2*np.pi*np.arange(M)/M+rot; AM = A+np.pi/M; ci = lambda r, e, a=A: p+np.outer(np.cos(a)*r*R, U)+np.outer(np.sin(a)*r*R, Vv)+n*(e*R/.30)
        deep = dk*1.15; lit_ = lambda a: b_[0] if Vv[2]*math.sin(a)+U[2]*math.cos(a)*.4 > .15 else b_[1]
        rings = [ci(1.07, -.10), ci(1.0, h*.50), ci(.93, h)]+([ci(.80, h), ci(.74, h-.03)] if not lite else [] if tiny else [ci(.78, h-.01)])      # vát cạnh, mặt đồng, rãnh
        nr = len(rings); V = np.concatenate(rings); F, C = [], []
        for i in range(nr-1):
            for j in range(M):
                q = (j+1) % M; a, b, c, d = i*M+j, i*M+q, (i+1)*M+q, (i+1)*M+j; F += [(a, b, c), (a, c, d)]; mid = a_ = A[j]+np.pi/M
                col = k['ink']*.9 if i == 0 else lit_(mid) if i == 1 else b_[0] if (i == 2 and not lite) else deep if i == nr-2 else b_[1]
                C += [col, col*.92 if i != 1 else b_[2]]
        base = (nr-1)*M; rin = .50 if not lite else .46
        T = ci(.58, h-.02, AM); V = np.r_[V, T]; o = len(V)-M                        # đỉnh răng cưa nằm giữa hai đỉnh vành
        for j in range(M):
            q = (j+1) % M; F += [(base+j, base+q, o+j), (base+q, o+q, o+j)]; C += [mix(b_[0], gl, .35), deep*.9]
        if tiny: o2 = o
        elif not lite:                                                    # vành chim Lạc: sáu con chim cách điệu bay quanh trên nền tối
            I_ = ci(.42, h-.025, AM); V = np.r_[V, I_]; o2 = len(V)-M
            for j in range(M):
                q = (j+1) % M; F += [(o+j, o+q, o2+q), (o+j, o2+q, o2+j)]; C += [deep*.7, deep*.7]
            nb = 6 if M < 20 else 7
            for j in range(nb):
                th = rot+2*np.pi*j/nb; at = lambda r, d_: p+(U*math.cos(th+d_)+Vv*math.sin(th+d_))*r*R+n*((h+.004)*R/.30); o3 = len(V)
                V = np.r_[V, [at(.50, .34), at(.575, -.04), at(.50, -.34), at(.425, -.06)]]; F += [(o3, o3+3, o3+2), (o3, o3+2, o3+1)]; C += [gl, mix(gl, b_[1], .4)]
        else:
            I_ = ci(.42, h-.025, AM); V = np.r_[V, I_]; o2 = len(V)-M
            for j in range(M):
                q = (j+1) % M; F += [(o+j, o+q, o2+q), (o+j, o2+q, o2+j)]; C += [gl if j % 2 else deep*.7]*2
        c0 = len(V); V = np.r_[V, (p+n*((h-.03)*R/.30))[None]]
        for j in range(M): F.append((o2+j, o2+(j+1) % M, c0)); C.append(deep*.7)
        ns = star; sa = 2*np.pi*np.arange(2*ns)/(2*ns)+np.pi/2+rot; rr = np.where(np.arange(2*ns) % 2 == 0, .40, .17); o4 = len(V)       # ngôi sao nhiều cánh, đỉnh nâng lên thành núm
        V = np.r_[V, p+np.outer(np.cos(sa)*rr*R, U)+np.outer(np.sin(sa)*rr*R, Vv)+n*((h+.012)*R/.30), (p+n*((h+.065)*R/.30))[None]]
        for j in range(2*ns): F.append((o4+j, o4+(j+1) % (2*ns), o4+2*ns)); C.append(gl if j % 2 else mix(gl, b_[1], .45))
        F = np.array(F); C = np.repeat(np.array(C)[:, None], 3, 1); V, F, C = s.fix(V, F, C, n); q_ = np.max(F, 1) < o2; s.emit(pr, V, F[q_], C[q_], W, 'disc'); s.emit(pr, V, F[~q_], C[~q_], W, 'inlay')
    def ring(s, c, t, r, w, cols, W, tag='band', seg=10, pr=False, h=.05):
        """vòng nổi ôm quanh ống"""
        t = unit(t); A = unit(np.cross(t, [0, .3, 1.]) if abs(t[2]) < .9 else np.cross(t, [0, 1., 0])); B = np.cross(t, A); a = 2*np.pi*np.arange(seg)/seg; D = np.outer(np.cos(a), A)+np.outer(np.sin(a), B); H = s.b.march(c+D*(r+.35), -D); rr = np.minimum(((H-c)*D).sum(1), r*1.6); row = lambda o, e: c+t*o+D*(rr+e)[:, None]
        n = D@LIGHT; tn = np.where(n > .45, 0, np.where(n > -.35, 1, 2)); V, F, C = patch([row(-w, -.03), row(-w*.72, h), row(w*.72, h), row(w, -.03)], lambda i, j, at: cols[tn[j]] if i == 1 else cols[2]*.75); m = np.cross(V[F[:, 1]]-V[F[:, 0]], V[F[:, 2]]-V[F[:, 0]]); cen = V[F].mean(1)-c; F, C = (F, C) if (m*cen).sum() > 0 else (F[:, ::-1], C[:, ::-1]); s.emit(pr, V, F, C, W, tag)
    def strap(s, P, w, h, cols, tag='strap', pr=False, W=None):
        """đai vải/da ôm sát thân theo dãy điểm"""
        P = np.asarray(P, float); N = s.b.grad(P); V, F, C = loft(P, N, np.full(len(P), w), np.full(len(P), h), IJ(4), 4, 1., cap=False); j = np.round(C[:, 0, 1]).astype(int); m = fn(V, F); cen = V[F].mean(1); nr = s.b.grad(cen); C = np.array([cols[0 if a > .55 else 1 if a > .1 else 2] for a in (m*nr).sum(1)]); kf = (m*nr).sum(1) > -.2; s.emit(pr, V, F[kf], C[kf], W or s.weights, tag)
    # ------------------------------------------------------------ mặt: gờ mày, sống mũi, gai hàm, tai, râu, ria
    def face(s):
        k, b = s.k, s.b; H = 'Head'; P_, R_ = k['plate'], k['rim']
        # gờ mày: MỘT gờ cong liền nặn ngay trong SDF của đầu (HX), vuốt từ gốc mũi ra sau; không còn thanh dẹt riêng nên viền sạch
        # vảy sống mũi xếp lớp, nhọn dần lên trán
        for y, z, w, L in ((-1.36, .17, .105, .36), (-1.08, .215, .115, .40), (-.78, .262, .125, .46), (-.46, .33, .135, .56)): s.blade([hp(0, y-.05, z-.05), hp(0, y+.08, z+.035), hp(0, y+L*.75, z+.085+.10*L)], up, w*HS, .055, [P_, R_], (.5,), H, 'bridge', 4, ([0, .35, 1], [.8, 1, 0]), pr=False)
        # cánh mũi
        s.blade([hp(.20, -1.62, .06), hp(.235, -1.50, .14), hp(.225, -1.32, .175), hp(.20, -1.10, .16)], unit([.8, -.2, .5]), .062, .05, [k['body']], (), H, 'bridge', 5, ([0, .3, .7, 1], [.5, 1, .7, 0]))
        q = hp(.165, -1.63, .100); g = unit([.42, -.90, .12]); q = b.march([q+g*.5], -g)[0]; s.decal(q, g, .062, .042, [(0, 1, k['ink']*.45)], 6, H, rot=.5, off=.012)
        # vây má: quạt gai xòe ở góc hàm
        for y, z, d, L, w in ((.10, .06, (.62, 1, .22), .95, .125), (.06, -.12, (.72, 1, -.05), 1.05, .135), (-.02, -.30, (.66, .95, -.34), .92, .125), (-.14, -.42, (.50, .80, -.60), .70, .105)): p = b.march([hp(1.2, y, z)], [-1, 0, 0])[0]; d = unit(d); s.blade([p-d*.12, p+d*L*.4+X*.10, p+d*L*.78+X*.06, p+d*L+up*.10], unit([.8, -.5, .35]), w, .055, s.FRILL(k), (.42, .74), s.flow(H, 'ManeL1', 'ManeL1', p, 1.4, (.2, 1.), (2, 3)), 'frill', 5)
        # gai dọc hàm dưới
        for y, L in ((-.95, .17), (-.70, .23), (-.44, .30)): p = b.march([hp(1.2, y, -.375)], [-1, 0, 0])[0]; s.blade([p-X*.05, p+np.array([.07, .10, -.05])*L*4, p+np.array([.09, .26, -.13])*L*4], unit([.3, 0, 1]), .072, .06, [P_, R_], (.45,), 'Jaw', 'spike', 4)
        # tai nhọn ép ra sau
        e0 = hp(.42, .22, .26); s.blade([e0, e0+[.24, .20, .10], e0+[.44, .52, .22], e0+[.54, .98, .44]], unit([.62, -.62, .30]), .15, .06, [k['body']], (), s.flow(H, 'ManeL1', 'ManeL1', e0, 1.3, (.2, 1.), (2, 3)), 'ear', 6, ([0, .3, .6, 1], [.7, 1, .7, 0])); s.blade([e0+[.10, .06, .07], e0+[.27, .20, .15], e0+[.45, .50, .27], e0+[.52, .84, .42]], unit([.62, -.62, .30]), .075, .05, [tri('#000000', '#000000', '#000000') and [k['ear']]*3], (), s.flow(H, 'ManeL1', 'ManeL1', e0, 1.3, (.2, 1.), (2, 3)), 'ear', 5)
    FRILL = staticmethod(lambda k: [k['plate'], k['mane'][1], k['mane'][3]])
    def antler(s, main, tines, r0=.165, seg=5, flat=.92, sharp=False, n=9, nr=(.3, -.7, .6)):
        """gạc lớn vuốt ra sau, bốn nhánh trở lên; gốc có vòng đồng"""
        k, b = s.k, s.b; root = b.march([hp(.25, .16, 1.6)], [0, 0, -1])[0]-[0, 0, .10]; G = lambda c: root+HS*np.array(c, float); tip = [k['horntip']]*3
        P = np.array([G(c) for c in main]) if sharp else curve([G(c) for c in main], n); n = len(P); t = np.linspace(0, 1, n); r = r0*np.interp(t, [0, .10, .5, .85, 1], [1, .92, .68, .40, .03]); s.antler_seg(P, r, [k['horn'], tip], (.80,), seg, flat, nr)
        for f, ct, rr in tines:
            p0 = P[int(round(f*(n-1)))]; Q = np.array([p0]+[p0+HS*np.array(c) for c in ct]) if sharp else curve([p0]+[p0+HS*np.array(c) for c in ct], 4); r2 = rr*np.interp(np.linspace(0, 1, len(Q)), [0, .3, .7, 1], [1, .95, .6, .04]); s.antler_seg(Q, r2, [k['horn'], tip], (.62,), 4, flat, nr)
        tt = np.linspace(0, 1, len(P)); at = lambda f, a_: np.array([np.interp(f, tt, a_[:, i]) for i in range(3)])      # đốt sừng: vòng nổi dọc thân gạc chính
        for f in (.20, .36, .52, .68, .82):
            c = at(f, P); T = unit(at(min(f+.03, 1), P)-at(max(f-.03, 0), P)); rr = np.interp(f, tt, r)*np.array([1.10, 1.52, 1.10]); Q = np.array([c-T*.055, c, c+T*.055]); V, F, C = loft(Q, nr, rr, rr*flat, lambda i, a_: k['horn'][2] if math.sin(a_) > -.2 else k['horn'][2]*.75, seg, 1., cap=False); s.pair(V, F, C, 'Head', 'horn')
    def antler_seg(s, P, r, cols, cuts, seg, flat, nr):
        k = s.k; h = k['horn']; ht = k['horntip']; tp = [mix(h[0], ht, .5), mix(h[1], ht, .6), mix(h[2], ht, .8)]      # gốc -> thân -> ngọn: màu đổi dần, không còn chóp đen cắt ngang
        V, F, C = s.grad_loft(P, nr, r, r*flat, [h, h, tp], (.45, .90), seg); s.pair(V, F, C, 'Head', 'horn')
    def whisker(s, ctrl, n=17, r0=.062, prof=None, sharp=False):
        """ria dài uốn sóng: tiết diện tròn, thon dần, chuyển sắc gốc -> ngọn"""
        k = s.k; p0 = hp(.235, -1.30, .01); t = np.linspace(0, 1, n); Q = [p0+[-.10, .03, 0]]+[p0+HS*np.array(c) for c in ctrl]; P = np.array([np.interp(np.linspace(0, len(Q)-1, n), range(len(Q)), np.array(Q)[:, i]) for i in range(3)]).T if sharp else curve(Q, n); r = r0*np.interp(t, *(prof or ([0, .1, .6, .93, 1], [1, .92, .62, .30, .05]))); w_ = k['whisk']
        W = s.flow('Head', 'WhiskerL1', 'WhiskerL2', p0, np.linalg.norm(P[-1]-P[0]), (.02, .30), (.30, .75))
        if sharp: V, F, C = loft(P, [0, 0, 1], r, r, IJ(4), 4, 1.); s.pair(V, F, cel(V, F, C, lambda i: w_), W, 'whisker'); return
        def col(i, a): f0, f1 = (i/(n-1))**1.4*.75, ((i+1)/(n-1))**1.4*.75; b = w_[0] if math.sin(a) > -.15 else w_[1]; return np.stack([mix(b, w_[2], f0), mix(b, w_[2], f1)])
        V, F, C = loft(P, [0, 0, 1], r, r, col, 6, 1.); s.pair(V, F, C, W, 'whisker')
    def decal(s, p, n, a, c_, rings, m, W, rot=0., pr=True, off=.016, shape=None, tag='mark'):
        """dán hình phẳng lên da: rings=[(r0,r1,màu)]"""
        n = unit(n); U = unit(np.cross([0, 0, 1.], n)); Vv = np.cross(n, U); c, sn = math.cos(rot), math.sin(rot); U, Vv = U*c+Vv*sn, Vv*c-U*sn; th = 2*np.pi*np.arange(m)/m; f = np.ones(m) if shape is None else shape(th); put = lambda r: s.b.march(p+n*.6+np.outer(a*r*np.cos(th), U)+np.outer(c_*r*np.sin(th), Vv), -n)+n*off
        for r0, r1, col in rings: V, F, C = patch([put(r1*f)], lambda i, j: col, center=put(0*th)[0]+n*.004) if r0 == 0 else patch([put(r0*f), put(r1*f)], lambda i, j: col); V, F, C = s.fix(V, F, C, n); s.emit(pr, V, F, C, W, tag)
    # ------------------------------------------------------------ vảy bụng: từng tấm nổi, tấm trước đè tấm sau
    def belly(s):
        """giáp bụng: từng tấm cong như mai, mép trước chìm, mặt nổi có gờ sáng, mép sau nâng lên đè tấm kế, khe tối giữa hai tấm"""
        b, k = s.b, s.k; u = s.u_of(-3.17, 6.95); u1 = b.L*.90; bl, dk = k['belly'], k['line']
        uc = s.u_of(-2.95, 3.95)      # chỗ trống ngực: bỏ tấm giáp bụng ở đây để mặt trống nằm áp trên da
        while u < u1:
            if abs(u+(.20+.60*b.at(u)[3])*.55-uc) < .42: u += .20+.60*b.at(u)[3]; continue
            r = b.at(u)[3]; st = .20+.60*r; am = np.interp(u/b.L, [0, .25, .6, 1], [.90, .84, .84, .80]); an = np.linspace(-am, am, 5); rows = []; ca = np.cos(an/am*np.pi/2)
            for f, lf in ((0, .0), (.30, .045+.02*r), (.74, .09+.05*r), (1.10, .085+.07*r)):
                p, t, d, r_ = b.at(min(u+st*f, b.L-.01)); D = np.outer(np.cos(an), -d)+np.outer(np.sin(an), X); q = s.out(p, D); sag = t*(.16*r_*ca*min(1, .4+f))[:, None]; rows.append(q+D*(lf*ca**.5+.035)[:, None]+sag)
            p, t, d, r_ = b.at(min(u+st*1.10, b.L-.01)); D = unit(rows[3]-p); rows.append(rows[3]-D*(.10+.06*r_)); e = (np.abs(an)/am)**2
            cl = [mix(bl[2], dk, .5)+0*e[0], None, None, None, mix(bl[2], dk, .7)]; cols = lambda i, j: mix(bl[2], dk, .5) if i == 0 else mix(bl[1], bl[2], .5+.4*e[j]) if i == 1 else mix(bl[0], bl[1], .15+.8*e[j]) if i == 2 else mix(bl[0], bl[1], .45*e[j]) if i == 3 else mix(bl[2], dk, .7)
            V, F, C = patch(rows, cols, closed=False); V, F, C = s.fix(V, F, C, -b.at(u+st*.5)[2]); s.g.add(V, F, C, s.weights(V), tag='belly'); u += st
    # ------------------------------------------------------------ vây lưng
    SEAT = (-1.36, -.02)
    def fin_rows(s):
        """(u, cỡ) của từng vây: chừa chỗ yên và phần cổ đã có bờm"""
        b = s.b; ub = s.u_of(s.SEAT[1], 3.2); u = ub+.22; o = []
        while u < b.L-.35: sz = np.interp(u, [ub, ub+1.2, ub+3.2, b.L*.72, b.L], [.62, 1.10, 1.25, .95, .52]); o.append((u, sz)); u += s.FSTEP*sz
        return o
    FSTEP = .56
    # ------------------------------------------------------------ vảy lưng xếp lớp chạy tới gần chóp đuôi
    def dscale(s, u, ang, L, w, h, cols, tag='scale', avoid=()):
        """viên ngói tròn mép sau: 6 đỉnh viền + gờ giữa, 2 vách sau; chuyển sắc trước tối, sau sáng"""
        b = s.b; p, t, d, r = b.at(u); o = d*math.cos(ang)+X*math.sin(ang); q = s.out(p, o)[0]
        if b.d(q[None])[0] < -.05 or any(np.linalg.norm(q-c_) < r_ for c_, r_ in avoid): return      # bỏ viên nằm dưới giáp hoặc yên: không ai thấy
        N = unit(b.grad(q[None])[0]*.5+o*.5); T = unit(t-(t@N)*N); Sd = np.cross(N, T); w = w*1.30; L = L*.88; h = h*.80; g = lambda a, c, z: q+T*c*L+Sd*a*w+N*z
        V = np.array([g(0, -.55, -.03), g(.95, -.06, h*.30), g(.70, .38, h*.62), g(0, .62, h), g(-.70, .38, h*.62), g(-.95, -.06, h*.30), g(0, .04, h*.92+.015), g(.70, .38, -.05), g(0, .62, -.05), g(-.70, .38, -.05)])
        F = np.array([(0, 1, 6), (1, 2, 6), (2, 3, 6), (3, 4, 6), (4, 5, 6), (5, 0, 6), (2, 7, 8), (2, 8, 3), (3, 8, 9), (3, 9, 4)]); C = np.zeros((10, 3, 3)); V, F, C = s.fix(V, F, C, N); n = fn(V, F); tn = tone(n, .55, .0)
        SH = np.array([.70, .20, -.10, -.35, -.10, .20, -.05, 1., 1., 1.])           # <0 sáng hơn (mép sau), >0 tối hơn (mép trước): mỗi viên ngói chuyển sắc, nổi khối
        for i in range(10):
            if F[i].max() > 6: C[i] = cols[2]; continue
            cf = cols[0] if tn[i] == 0 else cols[1] if tn[i] == 1 else mix(cols[1], cols[2], .3)
            C[i] = [mix(cf, cols[2], SH[v]) if SH[v] >= 0 else mix(cf, cols[0], -SH[v]*.9) for v in F[i]]
        s.pair(V, F, C, s.one(q), tag)
    def scales(s):
        b, k = s.b, s.k; c = k['scale']; u0 = s.u_of(-2.75, 3.75); u1 = b.L*.86; ua, ub = s.u_of(s.SEAT[0], 3.1), s.u_of(s.SEAT[1], 3.2)
        out_ = lambda y, z, n: b.march([np.array([0, y, z])+unit(n)*2.6], -unit(n))[0]; av = [(out_(y, z, n), .62*sz) for y, z, n, sz in ((-1.50, 2.12, (1, -.25, -.05), .62), (-1.62, 2.62, (1, -.25, .15), .80), (-1.62, 3.14, (1, -.15, .50), .90), (2.22, 2.08, (1, -.10, -.05), .68), (2.40, 2.64, (1, 0, .15), .86), (2.50, 3.16, (1, 0, .52), .96))]
        un0, un1 = s.u_of(-3.16, 6.55), u0                      # sườn cổ: ngói nhỏ dần về phía đầu, hàng dưới chuyển sắc sang màu bụng
        for row, (a, fw, bm) in enumerate(((1.28, .190, .35), (1.70, .205, .45), (2.06, .215, .55))):
            u = un0+row*.10
            while u < un1:
                r = b.at(u)[3]; sz_ = .45+.55*(u-un0)/(un1-un0); w = fw*sz_*(r/.62)**.75; L = w*2.42; bl = (0, 0, .30)[row]
                s.dscale(u+(row % 2)*L*.45, a, L, w*.92, .06*(r/.6)**.5+.012, [*(mix(mix(c[q], k['body'][q], bm), k['belly'][q], bl) for q in range(3)), mix(k['body'][1], k['body'][2], .35)], avoid=av); u += L*.94
        for row, a in enumerate((.34, .72, 1.08, 1.40, 1.66)):          # năm hàng ngói so le, nhỏ dần từ lưng xuống sườn
            u = u0+row*.16; fw = (.34, .31, .27, .235, .20)[row]; end = (u1, u1, s.U['Tail5'], s.U['Tail3'], s.U['Tail2'])[row]
            while u < end:
                r = b.at(u)[3]; w = fw*(r/.62)**.75; L = w*2.42
                if not (ua-.05 < u < ub+.05): s.dscale(u+(row % 2)*L*.45, a, L, w*.92, .085*(r/.6)**.5+.02, [*(mix(c[q], k['body'][q], (0, 0, .2, .45, .6)[row]) for q in range(3)), mix(k['body'][1], k['body'][2], .35)], avoid=av)
                u += L*.94
        # đường vảy phát sáng chạy dọc sườn
        u = s.u_of(-3.2, 5.2)
        while u < b.L*.92:
            r = b.at(u)[3]; p, t, d, _ = b.at(u); o = d*math.cos(1.80)+X*math.sin(1.80); q = s.out(p, o)[0]
            if b.d(q[None])[0] > -.04:
                N = b.grad(q[None])[0]; T = unit(t-(t@N)*N); Sd = np.cross(N, T); L, w = .17*(r/.6)**.6+.04, .062*(r/.6)**.6+.012; V = np.array([q-T*L+N*.01, q+Sd*w+N*.012, q+T*L+N*.03, q-Sd*w+N*.012, q+N*.055]); F = np.array([(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)]); V, F, C = s.fix(V, F, np.repeat(np.array([k['glow'], k['glow'], k['glow2'], k['glow2']])[:, None], 3, 1), N); s.pair(V, F, C, s.one(q), 'seam')
            u += .42+.48*r
    # ------------------------------------------------------------ giáp vai, hông, cẳng chân, cổ
    SHIELD = [(-.62, -.40), (-.62, .40), (.05, .58), (.50, .34), (.78, 0), (.50, -.34), (.05, -.58)]
    def armor(s):
        b, k = s.b, s.k; out = lambda y, z, n=(1, 0, 0): b.march([np.array([0, y, z])+unit(n)*2.6], -unit(n))[0]; Q = s.SHIELD
        for y, z, n, T, sz, h in ((-1.50, 2.12, (1, -.25, -.05), (0, .35, -1), .62, .06), (-1.62, 2.62, (1, -.25, .15), (0, .28, -1), .80, .09), (-1.62, 3.14, (1, -.15, .50), (0, .18, -1), .90, .12)): p = out(y, z, n); s.plate(p, n, T, Q, sz, s.rigid(p-unit(n)*.3, np.zeros((29, 3)))[0], h=h)
        p = out(-1.66, 3.02, (1, -.2, .40)); g_ = unit(b.grad(p[None])[0]*.7+unit([1, -.2, .40])*.3); s.disc(p+g_*.20, g_, .42, s.one(p-X*.3), star=s.STAR)
        for y, z, n, T, sz, h in ((2.22, 2.08, (1, -.10, -.05), (0, -.40, -1), .68, .06), (2.40, 2.64, (1, 0, .15), (0, -.30, -1), .86, .09), (2.50, 3.16, (1, 0, .52), (0, -.14, -1), .96, .12)): p = out(y, z, n); s.plate(p, n, T, Q, sz, s.rigid(p-unit(n)*.3, np.zeros((29, 3)))[0], h=h)
        p = out(2.46, 3.04, (1, 0, .42)); g_ = unit(b.grad(p[None])[0]*.7+unit([1, 0, .42])*.3); s.disc(p+g_*.20, g_, .46, s.one(p-X*.3), star=s.STAR)
        G = [(-.60, -.42), (-.60, .42), (.35, .40), (.85, 0), (.35, -.40)]
        for a, c, n0 in ((LEGS[0][1], LEGS[0][2], (.55, -1, .1)), (LEGS[1][1], LEGS[1][2], (.55, -1, .1))):      # giáp cẳng: hai tấm chồng, mũi hất lên khuỷu
            a, c = np.array(a[:3]), np.array(c[:3]); ax = unit(c-a); n = unit(np.array(n0)-(np.array(n0)@ax)*ax)
            for f, sz in ((.92, .36), (.52, .46)): m = a+(c-a)*f; p = b.march([m+n*1.0], -n)[0]; s.plate(p, n, -ax, G, sz, s.one(m), h=.10, inner=.70)
        N_ = [(-.55, -.34), (-.55, .34), (.25, .40), (.95, .05), (.25, -.40)]
        for i, (y, z) in enumerate(((-3.14, 4.55), (-2.78, 3.74))): u = s.u_of(y, z); p, t, d, r = b.at(u); o = unit(X*math.cos(.10)-d*math.sin(.10)*0+d*.18); q = s.out(p, o)[0]; s.plate(q, o, t, N_, .66+.12*i, s.one(q-o*.1), h=.09)
        for u, sz in ((s.u_of(4.0, 2.5), .52), (s.u_of(4.95, 1.96), .44)): p, t, d, r = b.at(u); o = unit(X+d*.25); q = s.out(p, o)[0]; s.plate(q, o, t, N_, sz, s.one(q-o*.1), h=.09)
    STAR = 12
    # ------------------------------------------------------------ yên cương: thổ cẩm + đồng + da
    def harness(s):
        b, k, c = s.b, s.k, s.k['cloth']; ua, ub = s.u_of(s.SEAT[0]+.10, 3.12), s.u_of(s.SEAT[1]-.02, 3.2); nu, na = 8, 15; am = 1.60; us = np.linspace(ua, ub, nu+1); an = np.linspace(-am, am, na+1); G = np.zeros((nu+1, na+1, 3)); lf = .10
        for i, u in enumerate(us): p, t, d, r = b.at(u); D = np.outer(np.cos(an), d)+np.outer(np.sin(an), X); q = s.out(p, D); q2 = b.march(p+D*2.2, -D); far = ((q2-q)*D).sum(1) < .35; G[i] = np.where(far[:, None], q2, q)+D*lf
        def pat(i, j):
            x = min(abs(i-1.5), abs(i-(nu-2.5))); y = min(abs(j-3), abs(j-(na-4)))
            if i in (0, nu-1): return c['hem2']
            if j in (0, na-1): return c['hem']
            if abs(j-(na-1)/2) < 2: return c['base']
            return [c['a'], c['c'], c['base'], c['base'], c['a'], c['base'], c['base']][min(int(x+y), 6)]
        V = G.reshape(-1, 3); w = na+1; F, C = [], []
        for i in range(nu):
            for j in range(na): a = i*w+j; F += [(a, a+1, a+w+1), (a, a+w+1, a+w)]; C += [pat(i, j)]*2
        F, C = np.array(F), np.repeat(np.array(C)[:, None], 3, 1); V, F, C = s.fix(V, F, C, up); Wc = s.weights(V-(V-np.array([0, 0, 3.1]))*[.1, 0, .1]); s.g.add(V, F, C, Wc, tag='cloth')
        for i in (0, nu): P = G[i]; nn = b.grad(P); V, F, C = loft(P, nn, np.full(len(P), .06), np.full(len(P), .06), lambda q, a: k['rim'][0] if math.sin(a) > .3 else k['rim'][1] if math.sin(a) > -.3 else k['rim'][2], 3, 1.); s.g.add(V, F, C, s.weights(V-(V-np.array([0, 0, 3.1]))*[.1, 0, .1]), tag='hem')
        for j in (0, na):                                  # tua rua đuôi én
            T, K, Fv, Bs = [], [], [], []
            for i in range(nu):                          # tua hai tầng: tầng ngắn màu vàng, tầng dài xen kẽ đỏ thẫm và trắng
                a, d_ = G[i][j], G[i+1][j]
                for lv, (ln, col, wd) in enumerate(((.26, c['a'] if i % 2 else c['hem2'], .5), (.40, c['b'] if i % 2 else c['c'], .24))): o = len(T); T += [a*(1-.5*wd)+d_*.5*wd, d_*(1-.5*wd)+a*.5*wd, (a+d_)/2+np.array([.05*np.sign(a[0]), 0, -ln])]; Bs += [a, d_, (a+d_)/2]; f = (o, o+1, o+2); Fv += [f, f[::-1]]; K += [col]*2
            T = np.array(T); base = np.array(Bs); s.g.add(T, np.array(Fv), np.array(K), s.weights(base-[.1*np.sign(base[0][0]), 0, 0]), tag='tassel')
        # đệm da + hai vành đồng
        top = lambda u, e: (lambda q: q[0]+q[2]*((s.out(q[0], q[2])[0]-q[0])@q[2]+e))(b.at(u)); W1 = s.one(b.at((ua+ub)/2)[0]); Wf, Wr = s.one(b.at(ua)[0]), s.one(b.at(ub)[0]); L_ = k['leather']; cu = np.linspace(ua+.16, ub-.14, 6); P = np.array([top(u, .17) for u in cu]); V, F, C = lock(P, up, np.array([.30, .40, .44, .46, .44, .34]), np.array([.13, .12, .11, .11, .13, .15]), lambda i: L_, 6, 1., 'face'); s.put(V, F, C, W1, 'saddle')
        for u, ht, lean, wd, W in ((ua+.10, .62, -.10, .46, Wf), (ub-.06, .74, .22, .52, Wr)):      # vành trước, vành sau cong như lưng ngai
            p, t, d, r = b.at(u); a = np.linspace(-1, 1, 9); base = top(u, .06); P = np.array([base+X*wd*math.sin(x*1.25)+d*(ht*max(0, math.cos(x*1.25))**.7-.16)+t*lean*max(0, math.cos(x*1.25)) for x in a]); V, F, C = lock(P, unit(t+d*.2), .115*np.interp(np.abs(a), [0, .5, 1], [1.25, .9, .6]), .060+0*a, lambda i: BRONZE, 4, 1.); s.put(V, F, C, W, 'saddle')
        q = top(ua+.08, .52); s.disc(q-b.at(ua)[1]*.10, -b.at(ua)[1]+b.at(ua)[2]*.35, .20, Wf, pr=False, m=8, star=5, h=.03)
        # đai ức vòng trước ngực, có mặt trống đồng ở giữa; đai bụng
        pts = []
        for x in np.linspace(0, 1, 9):
            u = ua+.05+(s.u_of(-2.95, 3.95)-ua-.05)*x**.9; p, t, d, r = b.at(u); a = np.interp(x, [0, .3, .7, 1], [1.05, 1.45, 2.25, math.pi]); D = d*math.cos(a)+X*math.sin(a); q = b.march((p+D*2.2)[None], -D)[0]; pts.append(q+D*.05)
        s.strap(pts, .15, .055, [c['hem2'], c['hem2']*.85, k['rim'][1]], pr=True); p, t, d, r = b.at(s.u_of(-2.95, 3.95)); q = s.out(p, -d)[0]; s.disc(q-d*.04, -d, .42, s.one(q), pr=False, m=12, star=s.STAR, h=.05)
        pf = np.array(pts)+b.grad(np.array(pts))*.035; s.strap(pf, .085, .04, [k['rim'][0], k['rim'][1], k['rim'][2]], pr=True)      # khung đồng chạy dọc đai chữ V
        for i, pt in enumerate(pts[2:7:2]): s.stud(pt, k['rim'], .075)
        u = (ua+ub)/2-.05; p, t, d, r = b.at(u); an = np.linspace(1.55, math.pi, 7); D = np.outer(np.cos(an), d)+np.outer(np.sin(an), X); s.strap(s.out(p, D)+D*.05, .13, .05, [L_[0], L_[1], L_[2]], pr=True)
    def stud(s, q, cols, r, h=.05):
        n = s.b.grad(q[None])[0]; U = unit(np.cross(up, n)); Vv = np.cross(n, U); a = np.arange(5)*2*np.pi/5; V = np.r_[q+n*.02+np.outer(np.cos(a)*r, U)+np.outer(np.sin(a)*r, Vv), (q+n*(h+.05))[None]]; F = np.array([(j, (j+1) % 5, 5) for j in range(5)]); C = np.array([cols[0], cols[0], cols[1], cols[2], cols[1]]); s.pair(*s.fix(V, F, np.repeat(C[:, None], 3, 1), n), s.weights, 'seam')
if __name__ == '__main__':
    import adult_blend; adult_blend.main(sys.argv[1:])
