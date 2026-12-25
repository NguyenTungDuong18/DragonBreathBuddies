"""Dựng bốn rồng thiếu niên (giai đoạn 2) từ công thức: thân dài, không cánh, cưỡi và bay được. 1 đơn vị = 1 stud, trước -Y, trên +Z.
  python3 build_youth.py [Fire Wind Ice Storm] [--fast]   (--fast: chỉ dựng trong bộ nhớ)
Ra: YouthDragons.blend, Youth*.fbx, src/shared/MeshData/DragonYouth*.luau. Phần riêng từng nguyên tố ở youth_elements.py"""
import sys, os, math, copy, inspect, pickle, hashlib, tempfile
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(os.path.dirname(HERE)); sys.path[:0] = [HERE, os.path.join(ROOT, 'art', 'lib')]
import numpy as np
from youth_core import *

BONES = [('Root', None), ('Spine2', 'Root'), ('Spine1', 'Spine2'), ('Neck1', 'Spine1'), ('Neck2', 'Neck1'), ('Head', 'Neck2'), ('Jaw', 'Head'),
         ('Spine3', 'Spine2'), ('Spine4', 'Spine3'), ('Spine5', 'Spine4'), ('Tail1', 'Spine5'), ('Tail2', 'Tail1'), ('Tail3', 'Tail2'), ('Tail4', 'Tail3'), ('Tail5', 'Tail4'), ('Tail6', 'Tail5'), ('TailTip', 'Tail6'),
         ('ManeL1', 'Head'), ('ManeL2', 'ManeL1'), ('ManeR1', 'Head'), ('ManeR2', 'ManeR1'), ('ManeC1', 'Head'), ('ManeC2', 'ManeC1'), ('ManeN1', 'Neck2'), ('ManeN2', 'ManeN1'),
         ('WhiskerL1', 'Head'), ('WhiskerL2', 'WhiskerL1'), ('WhiskerR1', 'Head'), ('WhiskerR2', 'WhiskerR1'), ('EyelidL', 'Head'), ('EyelidR', 'Head'),
         ('LegFL1', 'Spine1'), ('LegFL2', 'LegFL1'), ('LegFL3', 'LegFL2'), ('LegFR1', 'Spine1'), ('LegFR2', 'LegFR1'), ('LegFR3', 'LegFR2'), ('LegBL1', 'Spine4'), ('LegBL2', 'LegBL1'), ('LegBL3', 'LegBL2'), ('LegBR1', 'Spine4'), ('LegBR2', 'LegBR1'), ('LegBR3', 'LegBR2')]
BN = [b for b, _ in BONES]; I = BN.index
NEXT = dict(Root='Spine3', Spine2='Spine1', Spine1='Neck1', Neck1='Neck2', Neck2='Head', Spine3='Spine4', Spine4='Spine5', Spine5='Tail1', Tail6='TailTip', **{f'Tail{i}': f'Tail{i+1}' for i in range(1, 6)},
            **{f'{m}1': f'{m}2' for m in ('ManeL', 'ManeR', 'ManeC', 'ManeN', 'WhiskerL', 'WhiskerR', 'LegFL', 'LegFR', 'LegBL', 'LegBR')}, LegFL2='LegFL3', LegFR2='LegFR3', LegBL2='LegBL3', LegBR2='LegBR3')
def side(b):
    """tên xương đối xứng"""
    for a, c in (('ManeL', 'ManeR'), ('WhiskerL', 'WhiskerR'), ('EyelidL', 'EyelidR'), ('LegFL', 'LegFR'), ('LegBL', 'LegBR')):
        if b.startswith(a): return c+b[len(a):]
        if b.startswith(c): return a+b[len(c):]
    return b
FLIP = [I(side(b)) for b in BN]
OUTLINE = .05
tri = lambda *h: [rgb(x) for x in h]       # (sáng, giữa, tối)

HC = np.array([0, -3.28, 5.20]); HS = 1.25           # đầu viết trong hệ riêng rồi phóng và dời
def hp(*p): return HC+HS*np.array(p, float)
SPINE = [(-3.16, 5.14, .37), (-2.90, 4.78, .375), (-2.62, 4.24, .40), (-2.36, 3.64, .455), (-1.92, 3.02, .585), (-1.24, 2.62, .665), (-.40, 2.53, .575), (.40, 2.64, .55), (1.15, 2.80, .59), (1.92, 2.58, .51),
         (2.72, 1.98, .415), (3.50, 1.46, .335), (4.36, 1.28, .27), (5.18, 1.62, .215), (5.74, 2.34, .17), (6.02, 3.10, .13)]
HEAD = [(0, .05, .10, .57, .60, .49, 0), (.35, -.20, -.15, .26, .35, .27, .2), (0, -.72, -.10, .30, .56, .205, .2), (.115, -1.13, .035, .115, .135, .10, .10), (0, -.64, -.295, .265, .50, .15, .12), (.27, -.37, .36, .18, .22, .10, .14)]
LEGS = [[(.42, -1.42, 2.36, .43), (.80, -.96, 1.44, .27), (.75, -1.50, .58, .185), (.75, -1.53, .22, .175)], [(.42, 1.30, 2.46, .53), (.88, .76, 1.52, .335), (.80, 1.68, .80, .185), (.80, 1.50, .24, .175)]]
FEET = [(.75, -1.70, .15, .25, .33, .165), (.80, 1.32, .15, .25, .33, .165)]
TOES = [(-.185, -.29, .110), (0, -.38, .120), (.185, -.29, .110)]
ANKLE = [(.75, -1.50, .46), (.80, 1.63, .52)]            # khớp cổ chân
DENTS = [(.135, -1.27, .055, .030, .05, .020)]

GOLD = tri('#FFF0B0', '#FFD052', '#D98E2B')
SPEC = dict(
    Fire=dict(
        body=tri('#FFA468', '#FF7B47', '#DE4F35'), belly=tri('#FFF4CB', '#FFE4A0', '#F2B96B'), line=rgb('#D9874C'), sock=tri('#E8553A', '#C73A2E', '#9C2430'),
        mane=[tri('#C5342F', '#AE2530', '#8A1A2C'), tri('#F0502F', '#D93A2B', '#B32A2D'), tri('#FF8A35', '#FF7A2F', '#E2542B'), tri('#FFD65C', '#FFC23D', '#FF9F33')],
        fin=[tri('#D93A2B', '#C9302C', '#A3242C'), tri('#FF7A2F', '#F25F2D', '#D3452B'), tri('#FFD25A', '#FFC23D', '#FF9F33')],
        scale=tri('#FFB675', '#FF9254', '#C9442F'), horn=tri('#FFF3CF', '#F7D696', '#D9A05F'), horntip=rgb('#E8803E'), claw=rgb('#FFF3D6'), white=rgb('#E6BFB8'),
        whisk=tri('#FFD25A', '#FFB03A', '#F0802F'), ear=rgb('#FFC59A'), blush=rgb('#FF5F5A'), ink=rgb('#4A1420'), iris=[rgb('#6E1022'), rgb('#D8382C'), rgb('#FFB63C'), rgb('#FFE680')], out=(.29, .078, .125),
        cloth=dict(base=rgb('#2C3479'), a=rgb('#FFD34F'), b=rgb('#FFF4DC'), c=rgb('#E23B3B'), hem=rgb('#FFD34F'), hem2=rgb('#C92F35'))),
    Wind=dict(
        body=tri('#A4F0DA', '#62D9BF', '#2FAAA0'), belly=tri('#FCFFF8', '#E6F8EC', '#AFDFD3'), line=rgb('#6FBFB2'), sock=None,
        mane=[tri('#5FD6C6', '#2CB0A6', '#198686'), tri('#C4F8E8', '#7BE0CF', '#3BB4AB'), tri('#F2FFFB', '#B2F0E2', '#66CFC2'), tri('#FFFFFF', '#D4FAEF', '#8FE0D3')],
        fin=[tri('#2FAFA6', '#1E9C94', '#167C7C'), tri('#8FEBD6', '#63D3C0', '#38AFA6'), tri('#F4FFFB', '#D8FFF1', '#A0E6D8')],
        scale=tri('#CFFBEC', '#93E8D4', '#23958F'), horn=tri('#FBFFE6', '#DDEBA6', '#A3BE6B'), horntip=rgb('#8DB84E'), claw=rgb('#F6FFE8'), white=rgb('#B9C6DA'),
        whisk=tri('#FFFFFF', '#D8FFF1', '#8FE3D3'), ear=rgb('#FFD0CF'), blush=rgb('#FF9A9E'), ink=rgb('#0F3D46'), iris=[rgb('#0B3550'), rgb('#148E9E'), rgb('#4FE0B0'), rgb('#E4FFA0')], out=(.06, .24, .275),
        bamboo=tri('#F0FAAE', '#BFE36B', '#7DB548'),
        cloth=dict(base=rgb('#C23A4E'), a=rgb('#FFE07A'), b=rgb('#FFF8E6'), c=rgb('#1C6E74'), hem=rgb('#FFE07A'), hem2=rgb('#8E2440'))),
    Ice=dict(
        body=tri('#D9F4FF', '#93D5F6', '#5296D3'), belly=tri('#FFFFFF', '#EDF3FF', '#C3CBF0'), line=rgb('#A3B3E4'), sock=tri('#FFFFFF', '#E3F4FF', '#A2C0EA'),
        mane=[tri('#7FC3F0', '#5AA5E0', '#3E7FC4'), tri('#CDEEFF', '#9AD3F6', '#6CAEE4'), tri('#F4FCFF', '#D3E9FF', '#A9BCF0'), tri('#FFFFFF', '#E6E0FF', '#C3B8F8')],
        fin=[tri('#7FC3F0', '#5AA5E0', '#3E7FC4'), tri('#E4F6FF', '#B9E0FA', '#86B4EA'), tri('#FFFFFF', '#E0DAFF', '#BDB2F6')],
        scale=tri('#EAF9FF', '#C4E9FC', '#4C8CCB'), horn=tri('#FFFFFF', '#E8EEFF', '#B4BEEC'), horntip=rgb('#A99BF0'), claw=rgb('#F7F9FF'), white=rgb('#B9C6F2'), lidc=tri('#CFC7FF', '#B7ACF6', '#9A90E6'),
        whisk=tri('#FFFFFF', '#E3F3FF', '#B0C8F0'), ear=rgb('#E3DBFF'), blush=rgb('#FFA3C4'), ink=rgb('#16305C'), iris=[rgb('#4A4FB4'), rgb('#8C8AF0'), rgb('#8FD3FF'), rgb('#EAFBFF')], out=(.086, .188, .36),
        cloth=dict(base=rgb('#7A2E6E'), a=rgb('#FFD879'), b=rgb('#FFF6EA'), c=rgb('#E8596F'), hem=rgb('#FFD879'), hem2=rgb('#4E1F55'))),
    Storm=dict(
        body=tri('#B69CFF', '#8E6BE8', '#5B3BB0'), belly=tri('#FFF9CF', '#FFEE9C', '#EBC257'), line=rgb('#CF9F3C'), sock=None,
        mane=[tri('#6F4CCB', '#5B3BB0', '#40288A'), tri('#FFD445', '#FFC233', '#E8982C'), tri('#FFEE74', '#FFDD48', '#F5B53A'), tri('#FFFDDC', '#FFF49C', '#FFDA5A')],
        fin=[tri('#5B3BB0', '#4A2F98', '#35217A'), tri('#FFD23E', '#FFBE30', '#E3932C'), tri('#FFF4A0', '#FFE45C', '#F5B93E')],
        scale=tri('#CBB8FF', '#A98CF6', '#50329F'), horn=tri('#FFF9DC', '#F3E2A8', '#C9A565'), horntip=rgb('#C8F04A'), claw=rgb('#FFFAE0'), white=rgb('#CBBCEB'),
        whisk=tri('#FFF08A', '#FFD640', '#F0A93A'), ear=rgb('#FFD9E8'), blush=rgb('#FF7FB4'), ink=rgb('#24124F'), iris=[rgb('#3A1C86'), rgb('#8B4FE6'), rgb('#FFC93A'), rgb('#FFF59A')], out=(.141, .071, .31), lime=rgb('#C8F04A'), drum=tri('#FFE45C', '#FFC93A', '#E09A2C'),
        cloth=dict(base=rgb('#1F5E5A'), a=rgb('#FFE45C'), b=rgb('#FFFBE6'), c=rgb('#E8506A'), hem=rgb('#C8F04A'), hem2=rgb('#123F42'))))

LIGHT = unit([0, -.28, .96])
def tone(n, hi=.62, lo=-.12):
    k = n@LIGHT; return np.where(k > hi, 0, np.where(k > lo, 1, 2))
def cel(V, F, C, bands, mode='strip'):
    """C mang (i, j) của loft; bands(i)->bộ 3 tông. 'strip': cả dải dọc một tông; 'rim': mặt dẹt sáng, cạnh tối; 'face': theo từng mặt (pha lê)."""
    n = np.cross(V[F[:, 1]]-V[F[:, 0]], V[F[:, 2]]-V[F[:, 0]]); i = np.round(C[:, 0, 0]).astype(int); j = np.round(C[:, 0, 1]).astype(int)
    if mode == 'strip':
        A = np.zeros((j.max()+1, 3)); np.add.at(A, j, n); t = tone(unit(A), .45, -.25)[j]
    elif mode == 'face': t = tone(unit(n), .35, -.25)
    else: m = j.max()+1; a = (j+.5)/m*2*np.pi; t = np.where(np.abs(np.sin(a)) > .9, 0, np.where(n@LIGHT > -.1*np.linalg.norm(n, axis=1), 1, 2))
    return np.array([bands(a)[b] for a, b in zip(i, t)])
IJ = lambda seg: (lambda i, a: np.array([i, int(round((a/np.pi*seg-1)/2)), 0.]))
def lock(path, nrm, w, t, bands, seg=6, lens=1.2, mode='strip'):
    V, F, C = loft(path, nrm, w, t, IJ(seg), seg, lens); return V, F, cel(V, F, C, bands, mode)
def band(cols, cuts, n):
    """bands(i) theo vị trí dọc khối"""
    return lambda i: cols[int(np.searchsorted(cuts, (i+.5)/(n-1)))]
def eye_bn(b): return np.eye(len(BN))[I(b)]

class Base:
    SOCKZ = (.98, 1.02)
    def __init__(s, el):
        s.el = el; s.k = k = SPEC[el]; W = lambda q: (*hp(*q[:3]), *(HS*np.array(q[3:6])), *q[6:])
        head = [W(q) for q in HEAD]; dents = [W(q) for q in DENTS]; toes = [[(f[0]+t[0], f[1]+t[1], .11, t[2]+.01, .15, .11) for t in TOES] for f in FEET]; s.toes = np.array(toes)
        s.sdf = (SPINE, head, LEGS, FEET, toes, dents); s.b = Body(*s.sdf); s.g = Geo(BN); s.k['out3'] = k['out']; s.tip = dict(Head=(0, -1, .3), Jaw=(0, -.9, -.1), TailTip=(0, .3, .6), EyelidL=(.05, -.1, 0), EyelidR=(-.05, -.1, 0), LegFL3=(0, -.5, -.3), LegFR3=(0, -.5, -.3), LegBL3=(0, -.5, -.3), LegBR3=(0, -.5, -.3), ManeL2=(.2, .7, 0), ManeR2=(-.2, .7, 0), ManeC2=(0, .7, .2), ManeN2=(0, .6, .1), WhiskerL2=(.3, .6, 0), WhiskerR2=(-.3, .6, 0))
        s.bones(); s.skin(); s.eyes(); s.mouth_parts(); s.feet_claws(); s.head_bits(); s.mane(); s.fins(); s.scales(); s.tail_tip(); s.marks(); s.saddle()
    # ------------------------------------------------------------ xương + trọng số
    def u_of(s, y, z): return s.b.sp[np.argmin((s.b.sp[:, 1]-y)**2+(s.b.sp[:, 2]-z)**2), 4]
    def bones(s):
        b = s.b; ch = [('Neck2', -2.62, 4.24), ('Neck1', -2.20, 3.36), ('Spine1', -1.0, 2.64), ('Spine2', -.30, 2.6), ('Spine3', .34, 2.62), ('Spine4', .95, 2.66), ('Spine5', 1.90, 2.52)]
        U = {n: s.u_of(y, z) for n, y, z in ch}; ut = np.linspace(U['Spine5'], b.L-.02, 8)[1:]
        for i in range(6): U[f'Tail{i+1}'] = ut[i]
        s.U = U; s.J = {n: tuple(b.at(u)[0]) for n, u in U.items()}; s.J['Root'] = (0, -.30, 2.6); s.J['Spine2'] = (0, -.30, 2.6); s.J['Head'] = tuple(hp(0, .16, -.18)); s.J['Jaw'] = tuple(hp(0, -.20, -.27)); s.J['TailTip'] = tuple(b.at(b.L)[0])
        for n, p, q in (('ManeL', hp(.46, .16, .20), hp(.72, .80, .22)), ('ManeC', hp(0, .22, .50), hp(0, .85, .72)), ('WhiskerL', hp(.25, -1.02, -.10), hp(.66, -.55, -.28)), ('LegFL', LEGS[0][0], LEGS[0][1]), ('LegBL', LEGS[1][0], LEGS[1][1])):
            for m, v in (('1', p), ('2', q), ('3', ANKLE['FB'.index(n[3])] if n[:3] == 'Leg' else None)):
                if v is None: continue
                v = np.array(v[:3], float); s.J[n+m] = tuple(v)
                if n[-1] == 'L': s.J[side(n+m)] = tuple(v*[-1, 1, 1])
        p, t, d, r = b.at((U['Neck2']+0)*.92); s.J['ManeN1'] = tuple(p+d*r); s.J['ManeN2'] = tuple(p+d*r+np.array([0, .62, .06]))
        o = ['Neck2', 'Neck1', 'Spine1', 'Spine2', 'Spine3', 'Spine4', 'Spine5']+[f'Tail{i}' for i in range(1, 7)]; s.chain = o; q = [0]+[U[n] for n in o[1:3]]+[U['Spine1']]; s.cuts = []
        # bên trước gốc: khớp giữa A|B nằm ở đầu gần gốc của A; bên sau: ở đầu của B
        for a, b_ in zip(o[:-1], o[1:]): s.cuts.append((U[a] if o.index(a) < 3 else U[b_], a, b_))
        us = np.array([c[0] for c in s.cuts]+[b.L]); gap = np.diff(us); s.cuts = [(u, .46*min(gap[i], gap[i-1] if i else gap[i]), a, b_) for i, (u, a, b_) in enumerate(s.cuts)]
    def body_w(s, u):
        W = np.zeros((len(u), len(BN))); prev = np.ones(len(u))
        for c, w, a, b in s.cuts: k = sstep(c-w, c+w, u); W[:, I(a)] += prev*(1-k); prev = prev*k
        W[:, I('Tail6')] += prev; return W
    def weights(s, P):
        """Trọng số trơn theo vị trí, dùng chung cho da và các mảnh bám trên thân."""
        P = np.asarray(P, float).reshape(-1, 3); q = s.b.parts(P); W = s.body_w(q[:, 4])
        for n, y in ((0, -1), (1, 1)):
            m = np.sign(P[:, 1]+.05) == y; l = sstep(.02, .46, q[:, 2]-q[:, 3])*m*(q[:, 3] < .4); W *= (1-l)[:, None]
            k = np.array(LEGS[n])[:, :3]; X = P*[1, 1, 1]; X[:, 0] = np.abs(X[:, 0]); nn = unit(unit(k[1]-k[0])+unit(k[2]-k[1])); lo = sstep(-.20, .20, (X-k[1])@nn); ft = sstep(-.15, .13, (X-ANKLE[n])@unit([0, -.35, -1.]))
            for sd, sg in (('L', 1), ('R', -1)):
                a = l*(P[:, 0]*sg >= 0); c = 'FB'[n]; W[:, I(f'Leg{c}{sd}1')] += a*(1-lo); W[:, I(f'Leg{c}{sd}2')] += a*lo*(1-ft); W[:, I(f'Leg{c}{sd}3')] += a*lo*ft
        h = sstep(-.24, .20, q[:, 2]-q[:, 1]); h = np.maximum(h, sstep(-3.1, -3.35, P[:, 1])*(q[:, 1] < .3)); W *= (1-h)[:, None]; W[:, I('Head')] += h; return W
    def one(s, p): return s.weights(np.asarray(p)[None])[0]
    def flip(s, W): return W[..., FLIP]
    def pair(s, V, F, C, W, tag):
        """thêm mảnh bên trái (+x) và bản đối xứng bên phải"""
        F, C = s.cull(V, F, C, tag); w = W(V) if callable(W) else eye_bn(W) if isinstance(W, str) else W; s.g.add(V, F, C, w, tag=tag); V2, F2, C2 = mirror(V, F, C); s.g.add(V2, F2, C2, s.flip(w), tag=tag)
    def cull(s, V, F, C, tag):
        """bỏ các mặt nằm hẳn dưới da, không bao giờ thấy"""
        if tag in ('lid', 'mouth', 'fang'): return F, C
        k = ~(s.b.d(V) < -.03)[F].all(1); return F[k], C[k]
    def put(s, V, F, C, W, tag): F, C = s.cull(V, F, C, tag); s.g.add(V, F, C, W(V) if callable(W) else W, tag=tag)
    def flow(s, base, b1, b2, root, L, a=(.02, .38), c=(.38, .85)):
        """gốc -> xương 1 -> xương 2 theo khoảng cách tới gốc: tóc, râu"""
        A = base if isinstance(base, np.ndarray) else eye_bn(base)
        def f(V):
            t = np.linalg.norm(V-root, axis=1)/L; x, y = sstep(*a, t)[:, None], sstep(*c, t)[:, None]; return A*(1-x)+(eye_bn(b1)*(1-y)+eye_bn(b2)*y)*x
        return f
    # ------------------------------------------------------------ da
    YC = -.34                                              # khóe miệng (hệ đầu)
    def zlip(s, x, y):
        t = np.clip((y+1.26)/(s.YC+1.26), 0, 1.2); return -.205-.030*np.sin(np.pi*np.clip(t, 0, 1))+.085*np.clip(t-.45, 0, 1)**1.5*2+.022*np.exp(-(x/.06)**2)*(1-sstep(0, .4, t))
    def surface(s):
        b = s.b
        def size(V):
            q = b.parts(V); h = np.clip(np.interp(q[:, 4], b.sp[:, 4], .40*b.sp[:, 3]), .075, .24); on = sstep(.12, 0, q[:, 1]-np.minimum(q[:, 2], q[:, 3])); h = h*(1-on)+.135*on
            h = np.where(q[:, 3] < np.minimum(q[:, 1], q[:, 2])-.03, .16, h); h = np.where(V[:, 2] < .34, .10, h)
            m = np.linalg.norm((V-hp(0, -.85, -.18))/[.50, .62, .30], axis=1); return np.where(m < 1, .075, h)
        return base_mesh(b, size, (-1.3, -5.1, -.1), (1.3, 6.3, 6.1))
    def skin(s):
        b, k = s.b, s.k; key = hashlib.md5(repr((s.sdf, bool(k['sock']), open(os.path.join(HERE, 'youth_core.py')).read(), inspect.getsource(Base.cut_skin), inspect.getsource(Base.surface), inspect.getsource(Base.zlip), s.SOCKZ, s.YC, s.PZ)).encode()).hexdigest(); fn = os.path.join(tempfile.gettempdir(), f'youth_skin_{key}.pkl')
        if os.path.exists(fn): S = pickle.load(open(fn, 'rb')); S.b = b
        else: S = s.cut_skin(); S.b = S.hull.b = None; pickle.dump(S, open(fn, 'wb')); S.b = b
        s.plates = S.plates; s.build_skin(S, True); H = S.hull; H.b = b; s.build_skin(H, False)
    def build_skin(s, S, main):
        b, k = s.b, s.k; F, V = S.F, S.V; cr, u, L, g = (S.ff(n) for n in ('cream', 'u', 'lit', 'g')); xf = V[F][:, :, 0].mean(1); yf, zf = (S.ff('y')-HC[1])/HS, S.ff('z')
        t = np.where(L > .62, 0, np.where(L > -.20, 1, 2)); C = np.array(k['body'])[t]; B = np.array(k['belly'])[np.where(L > -.62, 0, 1)]; C = np.where((cr > 0)[:, None], B, C); ln = np.zeros(len(F), bool)
        for p, w in s.plates: ln |= np.abs(u-p) < w
        ln &= (cr > 0) & (zf < s.PZ); C[ln] = mix(k['line'], k['belly'][2], .2)
        if k['sock']: m = (S.ff('sock') > 0) & (zf < 1.6); C[m] = np.array(k['sock'])[t[m]]
        lip = (np.abs(g) < 1) & (yf < s.YC+.04); C[lip] = k['ink']
        N = b.grad(V); ao = b.ao(V, N); dk = mix(np.ones(3), k['belly'][2]*.35+k['body'][2]*.45+.1, .8); C3 = np.repeat(C[:, None], 3, 1); a = (1-sstep(.35, .95, ao))[F][..., None]*.5; C3 = C3*(1-a)+C3*dk*a
        # tách môi: đỉnh trên đường cười được nhân đôi, môi dưới theo xương Jaw
        yl = (V[:, 1]-HC[1])/HS; gz = np.abs(S.f('g')) < 1e-7; front = gz & (yl < s.YC+.05) & (V[:, 2] > 4.5); cand = np.where(front)[0]; ang = np.arctan2(V[cand, 0], -(yl[cand]-s.YC-.05)*HS); cand = cand[np.argsort(ang)]; idx, cn = cand[:-1], cand[-1]
        dup = {a: len(V)+i for i, a in enumerate(idx)}; F2 = F.copy()
        for f in np.where((g < 0) & np.isin(F, idx).any(1))[0]: F2[f] = [dup.get(a, a) for a in F[f]]
        V = np.r_[V, V[idx]]; N = np.r_[N, N[idx]]; low = np.r_[S.f('g') < 0, np.ones(len(idx), bool)]; low[np.where(gz)[0]] = False; low[len(low)-len(idx):] = True
        mid = V[:, 0] < 1e-9; mp = np.arange(len(V)); o = np.where(~mid)[0]; mp[o] = len(V)+np.arange(len(o)); FF = np.r_[F2, mp[F2][:, ::-1]]; CC = np.r_[C3, C3[:, ::-1]]; m = np.array([-1, 1, 1.]); N[mid, 0] = 0; N = unit(N)
        VV = np.r_[V, V[o]*m]; NN = np.r_[N, N[o]*m]; low = np.r_[low, low[o]]; W = s.weights(VV); x, y, z = VV.T; y = (y-HC[1])/HS; z = (z-HC[2])/HS; A = [[] for _ in VV]
        for a, b_, c in FF: A[a] += [b_, c]; A[b_] += [a, c]; A[c] += [a, b_]
        if main:
            for _ in range(6): W = .5*W+.5*np.array([W[q].mean(0) for q in A])
        j = low*sstep(s.YC+.10, s.YC-.22, y)*sstep(-.75, -.60, z); W *= (1-j)[:, None]; W[:, I('Jaw')] += j
        lip = np.where((y < s.YC+.05) & (z > -.6), .25+.75*sstep(.03, .13, np.abs(z-s.zlip(x*0+x, y))), 1.); 
        if not main:                                       # trọng số vỏ lấy từ đỉnh da trùng vị trí để viền không tách khỏi thân
            from scipy.spatial import cKDTree; W = np.zeros_like(W); a = s.low1
            for q in (0, 1): i = np.where(low == q)[0]; o_ = np.where(a == q)[0]; W[i] = s.W0[o_][cKDTree(s.V0[o_]).query(VV[i])[1]]
            s.hullskin = (VV, FF, NN[FF], W, lip); return
        s.low1 = low; s.g.add(VV, FF, CC, W, NN, 'skin', lip)
        s.lipU = np.r_[idx, cn]; s.lipL = np.r_[[dup[a] for a in idx], cn]; s.V0 = VV; s.W0 = W; s.mp = mp
    PZ = 4.62                                              # đường vảy bụng dừng ngay dưới cằm
    def cut_skin(s):
        b, k = s.b, s.k; V, F = s.surface()
        def soft(a, n):                                    # làm trơn trường trên lưới để đường ranh tông không gợn
            e = np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]); k_ = np.bincount(e[:, 0], minlength=len(V))
            for _ in range(n): a = .4*a+.6*np.bincount(e[:, 0], a[e[:, 1]], len(V))/k_
            return a
        x, y, z = V.T; yl, zl = (y-HC[1])/HS, (z-HC[2])/HS; q = b.parts(V); N = b.grad(V); cv, u = b.ventral(V); t = np.clip((yl+1.26)/(s.YC+1.26), 0, 2)
        g = np.where((yl < .1) & (z > 4.4), (zl-s.zlip(x, yl))/np.maximum(.0185*np.sqrt(np.clip(1-t**4, 0, 1)), .003), 40.); g = np.where(yl > s.YC+.12, np.abs(g)+2, g)
        chin = (s.zlip(x, np.minimum(yl, s.YC))-zl+.012-1.25*np.clip(yl-s.YC-.02, 0, 9))*4
        bel = np.minimum(cv-np.interp(u, [0, .8, 2.2, b.L*.6, b.L], [.62, .64, .60, .68, .78]), 5*(q[:, 3]-q[:, 2])+.35); bel = np.where(q[:, 1] < q[:, 2]-.02, np.minimum(bel, (4.84-z)*3), bel)
        cream = soft(np.where((yl < .05) & (q[:, 1] < .2) & (z > 4.45), np.maximum(chin, np.where(cv > .5, bel, -1)), bel), 3); cream = np.where((yl < s.YC) & (z > 4.5), chin, cream); ao = b.ao(V, N)
        lit = soft(N@LIGHT, 5)-.22*soft(1-ao, 8); lit = soft(lit, 2)-.40*sstep(-.12, -.28, yl)*sstep(.36, .28, np.abs(x)/HS)*(z > 4.6); an = np.arctan2(x-.76, -(y-np.where(y < 0, -1.35, 1.45))); sock = (np.where(y < 0, s.SOCKZ[0], s.SOCKZ[1])+.10*np.sin(4*an)-z)*4
        S = Skin(b, V, F, dict(x=x, g=g, cream=cream, u=u, lit=lit, sock=sock, y=y, z=z)); S.V[np.abs(S.V[:, 0]) < 1e-9, 0] = 0; S.cut('x'); S.drop(S.ff('x') > 0); S.V[S.V[:, 0] < 1e-7, 0] = 0
        near = lambda: ((S.ff('y')-HC[1])/HS < s.YC+.10) & (S.ff('z') > 4.4) & (np.abs(S.ff('g')) < 60)
        S.cut('g', 0, near(), .25); S.cut('g', 1, near(), .02); S.cut('g', -1, near(), .02); S.cut('cream', 0, None, .16)
        S.plates = []; p = s.u_of(-3.0, 4.95)
        while p < b.L*.86:
            r = np.interp(p, b.sp[:, 4], b.sp[:, 3]); w = .012+.018*r; S.plates.append((p, w))
            for i, q0 in enumerate((p-w, p+w)): S.cut('u', q0, (S.ff('cream') > 0) & (S.ff('z') < s.PZ), .06, 40+i+2*(len(S.plates) % 3))
            p += .13+.46*r
        S.cut('lit', .62, None, .2); S.cut('lit', -.20, S.ff('cream') < 0, .2); S.cut('lit', -.62, S.ff('cream') > 0, .2)
        if k['sock']: S.cut('sock', 0, S.ff('z') < 1.6, .16)
        S.reproject(); n0 = len(S.F); v = (S.V-HC)/HS; mz = (v[:, 1] < -.2) & (v[:, 2] < .12) & (v[:, 2] > -.6)
        S.simplify(eps=np.where((np.abs(S.f('g')) < 1e-6) & mz, .007, np.where(S.V[:, 2] < .5, .05, np.where(mz, .012, np.where((v[:, 1] < .5) & (v[:, 2] > -.7), .032, np.where((np.abs(S.V[:, 0]) > .42) & (S.V[:, 2] < 1.9), .055, .042))))), lmax=.66)
        H = copy.copy(S); H.V, H.F, H.A, H.T, H.lock = S.V.copy(), S.F.copy(), S.A.copy(), S.T & 3, S.lock.copy(); H.simplify(eps=.026, lmax=.66); S.hull = H; print('skin', n0, '->', len(S.F), 'vỏ', len(H.F)); return S
    # ------------------------------------------------------------ mắt
    def eyes(s):
        b, k = s.b, s.k; az, el = math.radians(36), math.radians(7); n = np.array([math.sin(az)*math.cos(el), -math.cos(az)*math.cos(el), math.sin(el)])
        U = unit(np.cross([0, 0, 1.], n)); Vv = np.cross(n, U); U = U if U[0] > 0 else -U; Vv = Vv if Vv[2] > 0 else -Vv   # U hướng ra má, V hướng lên
        c, sn = math.cos(math.radians(10)), math.sin(math.radians(10)); U, Vv = U*c+Vv*sn, Vv*c-U*sn; ce = hp(.375, -.40, .115); A, B = .262, .285; ce = b.march((ce+n*.9)[None], -n)[0]; s.eye = (ce, n, U, Vv)
        def surf(u, v, off): p = ce+np.outer(u, U)+np.outer(v, Vv); return b.march(p+n*.5, -n)+n*np.asarray(off)[..., None]
        u0 = np.linspace(-1, 1, 9); gu, gv = np.meshgrid(u0*A, u0*B); mk = (gu/A)**2+(gv/B)**2 < 1.05; dp = (surf(gu[mk], gv[mk], np.zeros(mk.sum()))-ce)@n
        M = np.c_[np.ones(mk.sum()), gu[mk], gv[mk], gu[mk]**2, gv[mk]**2]; q = np.linalg.lstsq(M, dp, rcond=None)[0]; lift = (dp-M@q).max()*.6
        depth = lambda u, v: q[0]+q[1]*u+q[2]*v+q[3]*u*u+q[4]*v*v+lift+.03*(1-np.clip((u/A)**2+(v/B)**2, 0, 1))+.006
        pt = lambda u, v, o=0.: ce+np.outer(u, U)+np.outer(v, Vv)+n*(depth(u, v)+o)[:, None]
        m = 18; th = 2*np.pi*np.arange(m)/m; ex = 2/2.25; sq = lambda a: np.sign(a)*np.abs(a)**ex
        # khuôn mắt sắc hơn rồng bé: mi trên xếch lên ở đuôi mắt, khóe trong nhọn xuống
        top = np.clip(np.sin(th), 0, 1); EU = A*sq(np.cos(th)); EV = B*sq(np.sin(th))*(1-.26*top*(1-np.cos(th))*.5-.06*top)+.030*np.cos(th)*np.abs(np.cos(th))
        iu, iv, ia, ib = -.020, -.020, A*.74, B*.86; IU, IV = np.cos(th), np.sin(th); lim = np.interp(IU*ia, EU[:m//2+1][::-1], EV[:m//2+1][::-1])
        def ring(r): a, c_ = iu+ia*r*IU, iv+ib*r*IV; return a, np.minimum(c_, np.interp(a, EU[:m//2+1][::-1], EV[:m//2+1][::-1])-.004)
        rr = [.46, .72, .90, 1.0]; rings = [ring(r) for r in rr]+[(EU, EV)]; rows = [pt(a, c_) for a, c_ in rings]; dark, midc, lite, glow = k['iris']; ink = k['ink']*.62
        def col(i, j, at):
            r, a = at; v = math.sin(th[a % m])
            if i < 1: return ink
            if i == 1: return mix(mix(dark, midc, sstep(.9, -.1, v)), lite, sstep(.1, -.9, v))
            if i == 2: return mix(mix(dark, midc, sstep(.6, -.4, v)), mix(lite, glow, .7), sstep(-.2, -1, v))
            if i == 3: return mix(ink, dark, .4)
            return mix(np.array([1, 1, 1.]), k['white'], sstep(.0, .6, v))
        VV, F, C = patch(rows, lambda i, j, at: col(i+1, j, at), center=pt(np.array([iu]), np.array([iv]))[0]); s.pair(*s.fix(VV, F, C, n), 'Head', 'eye')
        for sd in (1, -1):                                # ánh sáng trong mắt: cùng phía ở cả hai mắt
            for cu, cv, a, c_, off in ((-.075, .080, .062, .070, .010), (.075, -.130, .033, .036, .010)):
                cu = cu*sd+iu; t2 = 2*np.pi*np.arange(9)/9; P = pt(cu+a*np.cos(t2)+.02*np.sin(t2)*sd, cv+c_*np.sin(t2), off); c0 = pt(np.array([cu]), np.array([cv]), off+.002)
                V1 = np.r_[c0, P]; F1 = np.array([(0, 1+i, 1+(i+1) % 9) for i in range(9)]); V1, F1, C1 = s.fix(V1, F1, np.ones((9, 3, 3)), n)
                if sd < 0: V1, F1, C1 = mirror(V1, F1, C1)
                s.g.add(V1, F1, C1, 'Head', tag='eye')
        # viền mi: dày ở trên, mảnh ở dưới, đuôi mi hất lên ở góc ngoài
        up = np.sin(th); top = sstep(-.35, .55, up); wd = .022+.026*top+.050*np.exp(-((th-.40)/.33)**2)+.02*np.exp(-((th-2*np.pi)/.3)**2); d = unit(np.c_[EU/A**2, EV/B**2]); ed = lambda e, o: pt(EU+d[:, 0]*e, EV+d[:, 1]*e, 0)+n[None]*np.asarray(o)[:, None]
        R = [ed(-.012-.012*top, .004+0*top), ed(wd*.5, .014+.020*top), ed(wd, -.05+0*top)]; VV, F, C = patch(R, lambda i, j: k['ink']*(.75 if i else .9)); s.pair(*s.fix(VV, F, C, n), 'Head', 'eye')
        if 'lidc' in k:                                  # mí trên màu tím, vẻ điềm đạm
            x = np.linspace(-.93*A, .93*A, 9); hi = np.interp(x, EU[:m//2+1][::-1], EV[:m//2+1][::-1]); lo = hi-.30*B*np.sqrt(np.clip(1-(x/A)**2, 0, 1)); q_ = lambda y, o: pt(x, y, o); VV, F, C = patch([q_(lo, .012), q_(lo*.4+hi*.6, .016), q_(hi, .008)], lambda i, j: k['lidc'][1 if i < 1 else 0], closed=False); s.pair(*s.fix(VV, F, C, n), 'Head', 'eye')
        for a0, ln, w0 in ((.22, .17, .042), (.56, .11, .032)):       # hai sợi mi
            e0 = np.array([A*.95*math.cos(a0)**ex, B*.90*math.sin(a0)**ex]); dr = unit([math.cos(a0*.9), math.sin(a0*.9)+.15]); t = np.linspace(0, 1, 4)
            uv = e0+np.outer(t*ln*1.25, dr)+np.outer(t**2*.05, [0, 1]); P = pt(uv[:, 0], uv[:, 1], 0)*1.; P += n*(.02-.03*t)[:, None]; VV, F, C = loft(P, n, w0*(1-t**1.5), .018*(1-t*.8), lambda i, a: k['ink']*.75, 4); s.pair(VV, F, C, 'Head', 'eye')
        # mí mắt: mảnh da khớp mặt mắt, lúc mở nằm chìm dưới da; chớp = đẩy ra theo n (xem YouthAnimator)
        HID = .16; pl = lambda u, v, o: ce+np.outer(u, U)+np.outer(v, Vv)+n*(np.maximum(depth(-u, -v), depth(u, v))+o-HID)[:, None]; sk = k['body']; e2 = B*sq(np.sin(th)); R = [pl(EU*r, e2*r, o+0*EU)[::2] for r, o in ((.62, .021), (1.035, .012), (1.06, -.05))]
        VV, F, C = patch(R, lambda i, j: mix(sk[0], sk[1], .80) if i < 1 else sk[1], center=pl(np.zeros(1), np.zeros(1), .022)[0]); s.pair(*s.fix(VV, F, C, n), 'EyelidL', 'lid')
        t = np.linspace(-1, 1, 8); P = pl(A*.82*t, B*(.30*t*t-.22+.10*t), .030+0*t); VV, F, C = loft(P, n, .028*np.sqrt(np.clip(1.02-t*t, 0, 1)), .014+0*t, lambda i, a: k['ink']*.8, 4); s.pair(VV, F, C, 'EyelidL', 'lid')
        s.J['EyelidL'] = tuple(ce+n*(depth(np.zeros(1), np.zeros(1))[0]-HID)); s.J['EyelidR'] = tuple(np.array(s.J['EyelidL'])*[-1, 1, 1]); s.lidn = n; s.HID = HID
    def fix(s, V, F, C, n):
        """đảm bảo mảnh hở quay mặt về phía n"""
        a = np.cross(V[F[:, 1]]-V[F[:, 0]], V[F[:, 2]]-V[F[:, 0]]).sum(0)@n; return (V, F, C) if a > 0 else (V, F[:, ::-1], C[:, ::-1])
    # ------------------------------------------------------------ miệng
    def mouth_parts(s):
        V0, W0, mp = s.V0, s.W0, s.mp; J, H = I('Jaw'), I('Head'); full = lambda l: np.r_[mp[l[1:]][::-1], l]; red, deep = rgb('#8E2436'), rgb('#5A1428'); back = hp(0, s.YC+.10, -.20)
        for lip, sg in ((full(s.lipU), 1), (full(s.lipL), -1)):
            P = V0[lip]; m = len(P); rows = [P]; ws = [W0[lip]]; f = np.clip((back[1]-P[:, 1])/(back[1]-P[:, 1].min()), 0, 1)
            for t, h in ((.25, .07), (1, 0)):
                Q = P*(1-t)+back*t; Q[:, 0] = P[:, 0]*(1-.55*t); Q[:, 2] += sg*h*np.sqrt(f)*(1.2 if sg < 0 else 1); w = np.zeros_like(W0[lip]); j = W0[lip][:, J]*(1-t**2) if sg < 0 else 0*f; w[:, J] = j; w[:, H] = 1-j; rows.append(Q); ws.append(w)
            VV, F, C = patch(rows, lambda i, jj: red if i < 1 else deep, closed=False); VV, F, C = s.fix(VV, F, C, np.array([0, 0, -sg])); s.g.add(VV, F, C, np.concatenate(ws), tag='mouth')
        t = np.linspace(0, 1, 6); path = np.array([hp(0, -.42-.58*a, -.275+.03*math.sin(a*3)) for a in t]); V, F, C = loft(path, [0, 0, 1], .17*np.sqrt(np.clip(1-t**3*.8, 0, 1)), .035+0*t, lambda i, a: rgb('#FF8D93') if math.sin(a) > 0 else rgb('#E0606E'), 6, 1.); s.g.add(V, F, C, 'Jaw', tag='mouth')
        for yy, ln, rd in ((-1.04, .125, .036), (-.72, .085, .030)):           # răng nanh trên, hai bên
            p = s.b.march([[1.2, *hp(0, yy, 0)[1:2], hp(0, 0, s.zlip(.2, yy)+.014)[2]]], [-1, 0, 0])[0]; t = np.linspace(0, 1, 3); P = p+np.outer(t, [-.012, .0, -ln])+np.array([-.004, 0, .012]); r = rd*np.sqrt(1-t**1.7*.98)
            V, F, C = loft(P, [1, 0, 0], r, r*.8, lambda i, a: rgb('#FFFFFF'), 4, 1.); s.pair(V, F, C, 'Head', 'fang')
    # ------------------------------------------------------------ móng
    def feet_claws(s):
        for q, foot in enumerate(s.toes):
            f = FEET[q]; it = [(t, unit([(t[0]-f[0])*1.6, -1, 0]), 1.) for t in foot]+[((f[0]+.02, f[1]+.24, .11, .12, .15, .11), np.array([.15, 1, 0.]), .8)]
            for t, d, z in it:
                d = unit(d); p = np.array([t[0], t[1], .085])+d*np.linalg.norm([t[3]*d[0], t[4]*d[1]])*.72; u = np.linspace(0, 1, 3); P = p+np.outer(u*.24*z, d)+np.outer(.035*np.sin(u*2.2)-.075*u**2, [0, 0, 1]); r = .062*z*np.sqrt(np.clip(1-u**2*.97, 0, 1))
                V, F, C = loft(P, [0, 0, 1], r*.9, r, lambda i, a: s.k['claw'] if math.sin(a) > -.1 else s.k['claw']*.80, 4, 1.); s.pair(V, F, C, s.weights, 'claw')
    # ------------------------------------------------------------ các chi tiết đầu dùng chung
    def horn(s, sty):
        """sừng gạc: nhánh chính vươn ra sau rồi hất lên, 2 nhánh con"""
        k, b = s.k, s.b; root = b.march([hp(.27, -.02, 1.6)], [0, 0, -1])[0]-[0, 0, .07]; seg = 6; X = lambda c: root+HS*np.array(c); crys = sty == 'crystal'
        hc = lambda n0: (lambda i, a: k['horntip'] if i >= n0 else k['horn'][0 if math.sin(a) > .5 else 1 if math.sin(a) > -.6 else 2])
        main = [(0, 0, 0), (.05, .13, .20), (.17, .33, .37), (.23, .58, .52), (.19, .78, .80)]; tw = [((.10, .20, .28), [(0, 0, 0), (.10, -.10, .15), (.12, -.13, .33)], .060), ((.215, .50, .47), [(0, 0, 0), (.13, .10, .06), (.22, .26, .20)], .052)]
        n = 7; P = curve([X(c) for c in main], n); t = np.linspace(0, 1, n); r = np.interp(t, [0, .12, .5, .85, 1], [.125, .112, .085, .058, .012])
        V, F, C = loft(P, [.3, -.7, .6], r, r*.92, hc(n-2), seg, 1.); s.pair(V, F, C, 'Head', 'horn')
        for p0, ct, rr in tw:
            Q = curve([X(np.array(p0)+c) for c in ct], 4); r2 = rr*np.array([1, 1.05, .85, .15])*HS; V, F, C = loft(Q, [.3, -.7, .6], r2, r2, hc(2), 5, 1.); s.pair(V, F, C, 'Head', 'horn')
    def ear(s, pts=((.20, .10, .03), (.42, .26, .04), (.60, .48, -.02)), at=(.50, .06, .10), wid=.15):
        k = s.k; e0 = hp(*at); n = 6; t = np.linspace(0, 1, n); P = curve([e0]+[e0+np.array(c) for c in pts], n); w = wid*np.sin(np.pi*np.clip(t*.80+.18, 0, 1))**.8*np.sqrt(np.clip(1-t**5, 0, 1)); nr = unit([.45, -.85, .25]); th = .05*np.sqrt(np.clip(1-t**2, 0, 1)); W = s.flow('Head', 'ManeL1', 'ManeL1', e0, .8, (.2, 1.), (2, 3))
        V, F, C = lock(P, nr, w, th, lambda i: k['body'], 6, 1.); s.pair(V, F, C, W, 'ear'); V, F, C = lock(P[1:]+nr*.028, nr, w[1:]*.60*np.array([.7, 1, 1, .9, 0]), th[1:]*.8, lambda i: [k['ear'], mix(k['ear'], k['blush'], .35), mix(k['ear'], k['blush'], .5)], 4, 1.); s.pair(V, F, C, W, 'ear')
    def whisker(s, ctrl, n=11, r0=.045, prof=None, sharp=False):
        k = s.k; p0 = hp(.255, -1.0, -.075); t = np.linspace(0, 1, n); Q = [p0+[-.09, .03, 0]]+[p0+HS*np.array(c) for c in ctrl[1:]]; P = np.array([np.interp(np.linspace(0, len(Q)-1, n), range(len(Q)), np.array(Q)[:, i]) for i in range(3)]).T if sharp else curve(Q, n); r = r0*np.interp(t, *(prof or ([0, .1, .6, .93, 1], [1, .92, .66, .42, .08]))); V, F, C = loft(P, [0, 0, 1], r, r, lambda i, a: k['whisk'][0 if math.sin(a) > .4 else 1], 4, 1.); L = np.linalg.norm(P[-1]-P[0]); s.pair(V, F, C, s.flow('Head', 'WhiskerL1', 'WhiskerL2', p0, L, (.02, .30), (.30, .75)), 'whisker')
    def nose(s):
        k, b = s.k, s.b; q = hp(.150, -1.21, .045); g = unit([.50, -.82, .28]); q = b.march([q+g*.6], -g)[0]; s.decal(q, g, .042, .024, [(0, 1, mix(k['body'][2], k['ink'], .8))], 7, 'Head', rot=.35, off=.009)
        s.decal(hp(.40, -.52, -.13), unit([.72, -.68, -.05]), .105, .055, [(0, 1, k['blush'])], 8, 'Head', rot=.18)
    def brow(s, pts, cols, w0, flat=False):
        k, b = s.k, s.b; nb_ = unit([.45, -.70, .60]); n = 6; t = np.linspace(0, 1, n); P = curve([hp(*c) for c in pts], n); P = b.snap(P, 4)+b.grad(P)*.02; w = w0*(np.sin(np.pi*(.22+.78*t)) if not flat else np.sqrt(np.clip(1.02-(2*t-1)**2, 0, 1))); w[-1] = 0; V, F, C = lock(P, nb_, w, .06*np.sqrt(np.clip(1.02-t, 0, 1)), band(cols, [.5], n), 4, 1.); s.pair(V, F, C, 'Head', 'brow')
    def decal(s, p, n, a, c_, rings, m, W, rot=0., pair=True, off=.012, shape=None, tag='mark'):
        """dán hình phẳng lên da: rings=[(r0,r1,màu)], shape(góc)->hệ số bán kính"""
        n = unit(n); U = unit(np.cross([0, 0, 1.], n)); Vv = np.cross(n, U); c, sn = math.cos(rot), math.sin(rot); U, Vv = U*c+Vv*sn, Vv*c-U*sn; th = 2*np.pi*np.arange(m)/m; f = np.ones(m) if shape is None else shape(th)
        put = lambda r: s.b.march(p+n*.6+np.outer(a*r*np.cos(th), U)+np.outer(c_*r*np.sin(th), Vv), -n)+n*off
        for r0, r1, col in rings:
            fn = f if shape is not None else 1
            if r0 == 0 and m < 9: V, F, C = patch([put(r1*fn)], lambda i, j: col, center=put(0*th)[0]+n*.003)
            elif r0 == 0: V, F, C = patch([put(r1*fn*.55), put(r1*fn)], lambda i, j: col, center=put(0*th)[0]+n*.003)
            else: V, F, C = patch([put(r0*fn), put(r1*fn)], lambda i, j: col)
            V, F, C = s.fix(V, F, C, n); (s.pair(V, F, C, W, tag) if pair else s.put(V, F, C, W(V) if callable(W) else W, tag))
    # ------------------------------------------------------------ vây lưng: hàng vây từ gáy tới chóp đuôi, chừa chỗ yên
    SEAT = (-1.02, .22)
    def fins(s):
        b, k = s.b, s.k; f = s.FIN; u = s.u_of(-2.02, 3.14); ua, ub = s.u_of(s.SEAT[0], 2.65), s.u_of(s.SEAT[1], 2.62)
        while u < b.L-.30:
            p, t, d, r = b.at(u); sz = np.interp(u, [0, ua-.3, ub, ub+.9, b.L*.70, b.L], [.80, .74, .62, 1.12, .95, .55])*f['size']
            if not (ua-.16 < u < ub+.10):
                base = b.march([p+d*(r+.1)], -d)[0]-d*.05; n = f['n']; q = np.linspace(0, 1, n); P = curve([base+t*a*sz+d*h*sz for a, h in f['ctrl']], n) if not f.get('sharp') else np.array([base+t*a*sz+d*h*sz for a, h in f['ctrl']]); n = len(P); q = np.linspace(0, 1, n); W = f['w']*sz*np.array(f['prof'](q)); W[-1] = 0
                V, F, C = lock(P, [1, 0, 0], W, f['th']*sz**.5*np.sqrt(np.clip(1-q, 0, 1)), band(k['fin'], f['cuts'], n), 4, 1., f.get('mode', 'strip')); s.put(V, F, C, s.one(p+d*r*.8), 'fin')
            u += (1 if u > ub else 1.7)*f['step']*sz*np.interp(u/b.L, [.6, 1], [1, 1.7])
    # ------------------------------------------------------------ vảy
    def scute(s, u, ang, sz, c0):
        b, k = s.b, s.k; D = k['scale'][2]; p, t, d, r = b.at(u); o = d*math.cos(ang)+np.array([1, 0, 0])*math.sin(ang); q = b.march([p+o*(r+.5)], -o)[0]; N = b.grad(q[None])[0]; T = unit(t-(t@N)*N); S = np.cross(N, T)
        sh = [(-.66, 0), (-.20, .60), (.42, .52), (.80, 0), (.42, -.52), (-.20, -.60)]; lift = lambda a: -.012+.060*np.clip((a+.6)/1.3, 0, 1); R = b.march([q+N*.3+(T*a+S*c)*sz for a, c in sh], -N)+N*np.array([lift(a) for a, c in sh])[:, None]*(sz/.13)
        rr = b.march([q+N*.3+(T*(a*1.13+.05*(a > 0))+S*c*1.14)*sz for a, c in sh], -N); rows = [R, rr+N*np.where(np.array([a for a, c in sh]) > -.4, .008, -.03)[:, None]]; V, F, C = patch(rows, lambda i, j: D, center=q+(T*.1*sz+N*.040)*(sz/.13)); V, F, C = s.fix(V, F, C, N)
        top = (F == len(V)-1).any(1); a = (V[F].mean(1)-q)@T; C[top] = c0; kf = top | (a > -.15*sz); F, C = F[kf], C[kf]; s.pair(V, F, C, s.one(q), 'scale')
    def scales(s):
        L, M, D = s.k['scale']; U = s.u_of
        def rows(ua, ub, n, lst):
            for row, (a, sz, o) in enumerate(lst):
                for i in range(n-int(o*2)): s.scute(ua+(ub-ua)*(i+o)/(n-1), a, sz, mix(L, M, min(1, row*.5)))
        rows(U(-2.58, 4.10), U(-2.10, 3.24), 4, ((.62, .21, 0), (1.12, .21, .5)))                      # cổ
        rows(U(-1.92, 3.02), U(-1.20, 2.62), 3, ((.62, .26, 0), (1.06, .26, .5)))                     # vai
        rows(U(.48, 2.66), U(1.98, 2.55), 6, ((.52, .27, 0), (.95, .26, .5)))                       # hông
        for i, u in enumerate(np.linspace(U(2.24, 2.36), U(3.30, 1.55), 4)): s.scute(u, .66, .25-.032*i, mix(L, M, .5))
    # ------------------------------------------------------------ yên thổ cẩm
    def saddle(s):
        """tấm thổ cẩm dệt tay vắt ngang lưng: ô màu bậc thang, viền, tua rua"""
        b, c = s.b, s.k['cloth']; ua, ub = s.u_of(s.SEAT[0]+.02, 2.65), s.u_of(s.SEAT[1]-.05, 2.62); nu, na = 9, 15; am = 1.62; us = np.linspace(ua, ub, nu+1); an = np.linspace(-am, am, na+1); G = np.zeros((nu+1, na+1, 3))
        for i, u in enumerate(us):
            p, t, d, r = b.at(u); D = np.outer(np.cos(an), d)+np.outer(np.sin(an), [1, 0, 0]); G[i] = b.march(p+D*(r+.5), -D)+D*(.045+.02*math.cos(np.pi*(i/nu-.5))**8*0)
        def pat(i, j):
            x = abs(i-(nu-1)/2); y = min(abs(j-3), abs(j-(na-4)))        # hình thoi bậc thang ở hai bên sườn, sọc ở sống lưng
            if x == (nu-1)/2: return c['hem2']
            if j in (0, na-1): return c['hem']
            if abs(j-(na-1)/2) < 1: return c['a'] if i % 2 else c['c']
            m = int(x+y); return [c['b'], c['c'], c['a'], c['base'], c['base'], c['a'], c['c']][min(m, 6)] if m != 3 else c['base']
        V = G.reshape(-1, 3); w = na+1; F, C = [], []
        for i in range(nu):
            for j in range(na): a = i*w+j; F += [(a, a+1, a+w+1), (a, a+w+1, a+w)]; C += [pat(i, j)]*2
        F, C = np.array(F), np.array(C); F, C = (F, C) if (np.cross(V[F[:, 1]]-V[F[:, 0]], V[F[:, 2]]-V[F[:, 0]])@np.array([0, 0, 1.])).sum() > 0 else (F[:, ::-1], C); s.g.add(V, F, C, s.weights(V), tag='cloth')
        for i, sg in ((0, -1), (nu, 1)):                   # hai gờ viền trước sau cho có độ dày
            n = na+1; P = G[i][1:-1]; nn = b.grad(P); V, F, C = loft(P, nn, np.full(n-2, .055), np.full(n-2, .05), lambda q, a: c['hem'] if math.sin(a) > -.3 else c['hem']*.75, 3, 1.); s.g.add(V, F, C, s.weights(V), tag='hem')
        for j in (0, na):                                  # tua rua ở mép dưới
            T = []; K = []; Fv = []
            for i in range(nu):
                a, d_ = G[i][j], G[i+1][j]; o = len(T); mid = (a+d_)/2+np.array([.04*np.sign(a[0]), 0, -.17]); T += [a, d_, mid]; f = (o, o+1, o+2); Fv += [f, f[::-1]]; K += [c['a'] if i % 2 else c['hem2']]*2
            T = np.array(T); s.g.add(T, np.array(Fv), np.array(K), s.weights(np.r_[[G[i+(q == 1)][j] for i in range(nu) for q in range(3)]]), tag='eye')
    def star(s, p, n, R, m, col, inner=.42, off=.026):
        """ngôi sao trống đồng: mỗi cánh một tam giác từ tâm"""
        n = unit(n); U = unit(np.cross([0, 0, 1.], n)); Vv = np.cross(n, U); a = 2*np.pi*np.arange(2*m)/(2*m)+np.pi/2; r = np.where(np.arange(2*m) % 2 == 0, R, R*inner); P = s.b.march(p+n*.6+np.outer(r*np.cos(a), U)+np.outer(r*np.sin(a), Vv), -n)+n*off; V = np.r_[P, [s.b.march((p+n*.6)[None], -n)[0]+n*(off+.004)]]
        F = np.array([(2*m, i, (i+1) % (2*m)) for i in range(2*m)]); V, F, C = s.fix(V, F, np.tile(col, (2*m, 3, 1)), n); s.pair(V, F, C, s.weights, 'mark')
    def ring(s, c, t, r, w, cols, W, tag='bamboo', seg=10, pair=False, h=.034):
        """vòng nổi ôm quanh ống"""
        t = unit(t); A = unit(np.cross(t, [0, .3, 1.]) if abs(t[2]) < .9 else np.cross(t, [0, 1., 0])); B = np.cross(t, A); a = 2*np.pi*np.arange(seg)/seg; D = np.outer(np.cos(a), A)+np.outer(np.sin(a), B); H = s.b.march(c+D*(r+.3), -D); rr = np.minimum(((H-c)*D).sum(1), r*1.5); row = lambda o, e: c+t*o+D*(rr+e)[:, None]
        n = D@LIGHT; tn = np.where(n > .45, 0, np.where(n > -.35, 1, 2)); V, F, C = patch([row(-w, -.02), row(-w*.70, h), row(w*.70, h), row(w, -.02)], lambda i, j, at: cols[tn[j]] if i == 1 else cols[2]*.80); m = np.cross(V[F[:, 1]]-V[F[:, 0]], V[F[:, 2]]-V[F[:, 0]]); cen = V[F].mean(1)-c; F, C = (F, C) if (m*cen).sum() > 0 else (F[:, ::-1], C[:, ::-1]); (s.pair if pair else s.put)(V, F, C, W, tag)

if __name__ == '__main__':
    import youth_blend; youth_blend.main(sys.argv[1:])
