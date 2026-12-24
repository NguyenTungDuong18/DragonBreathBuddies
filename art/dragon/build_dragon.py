"""Dựng hai rồng bé Than Hồng (Fire) và Sáo Trúc (Wind) từ công thức.
  python3 build_dragon.py [Fire|Wind ...] [--fast]   (--fast: chỉ .blend, không FBX/Luau)
Ra: BabyDragons.blend, BabyFire.fbx, BabyWind.fbx, src/shared/MeshData/DragonBaby*.luau"""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(os.path.dirname(HERE)); sys.path[:0] = [HERE, os.path.join(ROOT, 'art', 'lib')]
import numpy as np
from dragon_core import *

BONES = [('Root', None), ('Hips', 'Root'), ('Chest', 'Hips'), ('Neck', 'Chest'), ('Head', 'Neck'), ('Jaw', 'Head'), ('ManeL', 'Head'), ('ManeR', 'Head'),
         ('ManeC', 'Head'), ('WhiskerL', 'Head'), ('WhiskerR', 'Head'), ('EyelidL', 'Head'), ('EyelidR', 'Head'), ('LegFL', 'Chest'), ('LegFR', 'Chest'),
         ('Tail1', 'Hips'), ('Tail2', 'Tail1'), ('Tail3', 'Tail2'), ('Tail4', 'Tail3'), ('Tail5', 'Tail4'), ('LegBL', 'Hips'), ('LegBR', 'Hips')]
BN = [b for b, _ in BONES]
OUTLINE = .034
tri = lambda *h: [rgb(x) for x in h]       # (sáng, giữa, tối)

HO = np.array([0, .06, -.24])      # các số đo ở đầu viết trong hệ riêng, cộng HO để ra tọa độ thật
def hp_(*p): return np.array(p, float)+HO
COMMON = dict(
    front=[(-.72, 1.50, .33), (-.62, 1.27, .390), (-.40, 1.00, .475), (0, .87, .515), (.42, .84, .495)],
    head=[(0, -.98, 2.27, .72, .64, .59, 0), (.36, -1.12, 1.98, .37, .42, .31, .24), (0, -1.50, 1.985, .30, .33, .20, .17), (0, -1.47, 1.80, .27, .30, .15, .20),
          (.10, -1.76, 2.075, .078, .07, .058, .07)],
    legs=[[(.30, -.38, .72, .25), (.38, -.42, .40, .215), (.40, -.44, .16, .19)], [(.30, .50, .70, .33), (.41, .57, .42, .26), (.46, .57, .16, .195)]],
    feet=[(.41, -.51, .11, .22, .26, .125), (.47, .50, .11, .22, .26, .125)],
    toe=[(-.135, -.175, .098), (0, -.235, .103), (.135, -.175, .098)],
    dents=[(.105, -5, 2.105, .024, .035, .015)])
for q in ('head', 'dents'): COMMON[q] = [tuple(np.array(h[:3])+HO)+tuple(h[3:]) for h in COMMON[q]]
SPEC = dict(
    Fire=dict(
        tail=[(.84, .68, .365), (1.22, .48, .285), (1.60, .42, .225), (1.92, .60, .182), (2.02, .92, .150), (1.88, 1.22, .124), (1.76, 1.46, .100)],
        body=tri('#FFA468', '#FF7B47', '#DE4F35'), belly=tri('#FFF4CB', '#FFE4A0', '#F2B96B'), line=rgb('#D9874C'), sock=tri('#E8553A', '#C73A2E', '#9C2430'),
        mane=[tri('#C5342F', '#AE2530', '#8A1A2C'), tri('#F0502F', '#D93A2B', '#B32A2D'), tri('#FF8A35', '#FF7A2F', '#E2542B'), tri('#FFD65C', '#FFC23D', '#FF9F33')],
        fin=[tri('#D93A2B', '#C9302C', '#A3242C'), tri('#FF7A2F', '#F25F2D', '#D3452B'), tri('#FFD25A', '#FFC23D', '#FF9F33')],
        scale=tri('#FFB675', '#FF9254', '#C9442F'), horn=tri('#FFF3CF', '#F7D696', '#D9A05F'), horntip=rgb('#E8803E'), claw=rgb('#FFF3D6'),
        whisk=tri('#FFD25A', '#FFB03A', '#F0802F'), ear=rgb('#FFC59A'), blush=rgb('#FF5F5A'), ink=rgb('#4A1420'), iris=[rgb('#6E1022'), rgb('#D8382C'), rgb('#FFB63C'), rgb('#FFE680')], out=(.29, .078, .125)),
    Wind=dict(
        tail=[(.84, .70, .355), (1.24, .50, .275), (1.62, .48, .22), (1.92, .70, .178), (1.96, 1.04, .148), (1.76, 1.32, .124), (1.50, 1.42, .10)],
        body=tri('#A4F0DA', '#62D9BF', '#2FAAA0'), belly=tri('#FCFFF8', '#E6F8EC', '#AFDFD3'), line=rgb('#6FBFB2'), sock=None,
        mane=[tri('#5FD6C6', '#2CB0A6', '#198686'), tri('#C4F8E8', '#7BE0CF', '#3BB4AB'), tri('#F2FFFB', '#B2F0E2', '#66CFC2'), tri('#FFFFFF', '#D4FAEF', '#8FE0D3')],
        fin=[tri('#2FAFA6', '#1E9C94', '#167C7C'), tri('#8FEBD6', '#63D3C0', '#38AFA6'), tri('#F4FFFB', '#D8FFF1', '#A0E6D8')],
        scale=tri('#CFFBEC', '#93E8D4', '#23958F'), horn=tri('#FBFFE6', '#DDEBA6', '#A3BE6B'), horntip=rgb('#8DB84E'), claw=rgb('#F6FFE8'),
        whisk=tri('#FFFFFF', '#D8FFF1', '#8FE3D3'), ear=rgb('#FFD0CF'), blush=rgb('#FF9A9E'), ink=rgb('#0F3D46'), iris=[rgb('#0B3550'), rgb('#148E9E'), rgb('#4FE0B0'), rgb('#E4FFA0')], out=(.06, .24, .275),
        bamboo=tri('#F0FAAE', '#BFE36B', '#7DB548')),
    Ice=dict(
        tail=[(.84, .68, .355), (1.22, .47, .275), (1.62, .39, .215), (1.98, .48, .172), (2.22, .74, .142), (2.26, 1.06, .118), (2.17, 1.34, .098)],
        body=tri('#D9F4FF', '#93D5F6', '#5296D3'), belly=tri('#FFFFFF', '#EDF3FF', '#C3CBF0'), line=rgb('#A3B3E4'), sock=tri('#FFFFFF', '#E3F4FF', '#A2C0EA'),
        mane=[tri('#7FC3F0', '#5AA5E0', '#3E7FC4'), tri('#CDEEFF', '#9AD3F6', '#6CAEE4'), tri('#F4FCFF', '#D3E9FF', '#A9BCF0'), tri('#FFFFFF', '#E6E0FF', '#C3B8F8')],
        fin=[tri('#7FC3F0', '#5AA5E0', '#3E7FC4'), tri('#E4F6FF', '#B9E0FA', '#86B4EA'), tri('#FFFFFF', '#E0DAFF', '#BDB2F6')],
        scale=tri('#EAF9FF', '#C4E9FC', '#4C8CCB'), horn=tri('#FFFFFF', '#E8EEFF', '#B4BEEC'), horntip=rgb('#A99BF0'), claw=rgb('#F7F9FF'),
        whisk=tri('#FFFFFF', '#E3F3FF', '#B0C8F0'), ear=rgb('#E3DBFF'), blush=rgb('#FFA3C4'), ink=rgb('#16305C'), iris=[rgb('#4A4FB4'), rgb('#8C8AF0'), rgb('#8FD3FF'), rgb('#EAFBFF')], out=(.086, .188, .36), shade=rgb('#B9C6F2'), lidc=tri('#CFC7FF', '#B7ACF6', '#9A90E6')),
    Storm=dict(
        tail=[(.86, .74, .35), (1.24, .66, .27), (1.56, .82, .215), (1.70, 1.14, .175), (1.78, 1.46, .145), (1.98, 1.70, .122), (2.22, 1.84, .100)],
        body=tri('#B69CFF', '#8E6BE8', '#5B3BB0'), belly=tri('#FFF9CF', '#FFEE9C', '#EBC257'), line=rgb('#CF9F3C'), sock=None,
        mane=[tri('#6F4CCB', '#5B3BB0', '#40288A'), tri('#FFD445', '#FFC233', '#E8982C'), tri('#FFEE74', '#FFDD48', '#F5B53A'), tri('#FFFDDC', '#FFF49C', '#FFDA5A')],
        fin=[tri('#5B3BB0', '#4A2F98', '#35217A'), tri('#FFD23E', '#FFBE30', '#E3932C'), tri('#FFF4A0', '#FFE45C', '#F5B93E')],
        scale=tri('#CBB8FF', '#A98CF6', '#50329F'), horn=tri('#FFF9DC', '#F3E2A8', '#C9A565'), horntip=rgb('#C8F04A'), claw=rgb('#FFFAE0'),
        whisk=tri('#FFF08A', '#FFD640', '#F0A93A'), ear=rgb('#FFD9E8'), blush=rgb('#FF7FB4'), ink=rgb('#24124F'), iris=[rgb('#3A1C86'), rgb('#8B4FE6'), rgb('#FFC93A'), rgb('#FFF59A')], out=(.141, .071, .31), shade=rgb('#CBBCEB'),
        drum=tri('#FFE45C', '#FFC93A', '#E09A2C')))

LIGHT = unit([0, -.28, .96])
def tone(n, hi=.62, lo=-.12):
    k = n@LIGHT; return np.where(k > hi, 0, np.where(k > lo, 1, 2))
def cel(V, F, C, bands, mode='strip'):
    """C mang (i, j) của loft; bands(i)->bộ 3 tông. 'strip': cả dải dọc một tông; 'rim': mặt dẹt sáng, cạnh tối (kiểu mây chạm)."""
    n = np.cross(V[F[:, 1]]-V[F[:, 0]], V[F[:, 2]]-V[F[:, 0]]); i = np.round(C[:, 0, 0]).astype(int); j = np.round(C[:, 0, 1]).astype(int)
    if mode == 'strip':
        A = np.zeros((j.max()+1, 3)); np.add.at(A, j, n); t = tone(unit(A), .45, -.25)[j]
    elif mode == 'face': t = tone(unit(n))
    else: m = j.max()+1; a = (j+.5)/m*2*np.pi; t = np.where(np.abs(np.sin(a)) > .9, 0, np.where(n@LIGHT > -.1*np.linalg.norm(n, axis=1), 1, 2))
    return np.array([bands(a)[b] for a, b in zip(i, t)])
IJ = lambda seg: (lambda i, a: np.array([i, int(round((a/np.pi*seg-1)/2)), 0.]))
def lock(path, nrm, w, t, bands, seg=6, lens=1.2, mode='strip'):
    V, F, C = loft(path, nrm, w, t, IJ(seg), seg, lens); return V, F, cel(V, F, C, bands, mode)
def band(cols, cuts, n):
    """bands(i) theo vị trí dọc khối"""
    return lambda i: cols[int(np.searchsorted(cuts, (i+.5)/(n-1)))]

class Dragon:
    def __init__(s, el):
        s.el = el; s.k = k = SPEC[el]; c = COMMON
        toes = [[(f[0]+t[0], f[1]+t[1], .088, t[2], .115, .088) for t in c['toe']] for f in c['feet']]; s.toes = np.array(toes)
        s.b = Body(c['front']+k['tail'], c['head'], c['legs'], c['feet'], toes, c['dents']); s.g = Geo(BN); s.k['out3'] = k['out']
        s.bones(); s.skin(); s.eyes(); s.mouth_parts(); s.feet_claws(); s.head_bits(); s.mane(); s.fins(); s.scales(); s.tail_tip(); s.marks()
    # ------------------------------------------------------------ xương + trọng số
    def u_of(s, y, z): return s.b.sp[np.argmin((s.b.sp[:, 1]-y)**2+(s.b.sp[:, 2]-z)**2), 4]
    def bones(s):
        b = s.b; ut = s.u_of(.84, .70); s.ut = np.linspace(ut, b.L-.02, 6)[:5]; T = [b.at(u)[0] for u in s.ut]
        s.J = dict(Root=(0, 0, 0), Hips=(0, .42, .82), Chest=(0, 0, .86), Neck=(0, -.52, 1.14), Head=(0, -.74, 1.50), Jaw=hp_(0, -1.12, 1.87), ManeL=hp_(.45, -.72, 2.3), ManeR=hp_(-.45, -.72, 2.3), ManeC=hp_(0, -.62, 2.55),
                   WhiskerL=hp_(.25, -1.62, 1.95), WhiskerR=hp_(-.25, -1.62, 1.95), LegFL=(.32, -.40, .72), LegFR=(-.32, -.40, .72), LegBL=(.36, .52, .70), LegBR=(-.36, .52, .70), **{f'Tail{i+1}': tuple(p) for i, p in enumerate(T)})
        s.cuts = [(s.u_of(-.58, 1.20), .15, 'Neck', 'Chest'), (s.u_of(0, .86), .26, 'Chest', 'Hips')]+[(u, .13, 'Hips' if i == 0 else f'Tail{i}', f'Tail{i+1}') for i, u in enumerate(s.ut)]
    def weights(s, P, side=None):
        """Trọng số trơn theo vị trí, dùng chung cho da và các mảnh bám trên thân."""
        P = np.asarray(P, float).reshape(-1, 3); q = s.b.parts(P); u = q[:, 4]; W = np.zeros((len(P), len(BN))); I = BN.index
        cum = [sstep(c-w, c+w, u) for c, w, _, _ in s.cuts]; prev = np.ones(len(P))
        for (c, w, a, b), k in zip(s.cuts, cum): W[:, I(a)] += prev*(1-k); prev = prev*k
        W[:, I('Tail5')] += prev
        for n, y in (('F', -1), ('B', 1)):
            m = (np.sign(P[:, 1]+.10) == y); l = sstep(-.02, .24, q[:, 2]-q[:, 3])*m*(q[:, 3] < .3)
            W *= (1-l)[:, None]; L = np.where(P[:, 0] >= 0, I(f'Leg{n}L'), I(f'Leg{n}R')); W[np.arange(len(P)), L] += l
        h = sstep(-.16, .12, q[:, 2]-q[:, 1]); W *= (1-h)[:, None]; W[:, I('Head')] += h; return W
    def one(s, p): return s.weights(np.asarray(p)[None])[0]
    def pair(s, V, F, C, W, tag, N=None):
        """thêm mảnh bên trái (+x) và bản đối xứng bên phải"""
        F, C = s.cull(V, F, C, tag)
        s.g.add(V, F, C, W if not callable(W) else W(V), tag=tag); V2, F2, C2 = mirror(V, F, C)
        if callable(W): w2 = W(V2)
        elif isinstance(W, np.ndarray): w2 = s.flip(W)
        else: w2 = W[:-1]+'R' if isinstance(W, str) and W.endswith('L') else W
        s.g.add(V2, F2, C2, w2, tag=tag)
    def cull(s, V, F, C, tag):
        """bỏ các mặt nằm hẳn dưới da, không bao giờ thấy"""
        if tag in ('lid', 'mouth', 'fang'): return F, C
        k = ~(s.b.d(V) < -.022)[F].all(1); return F[k], C[k]
    def put(s, V, F, C, W, tag): F, C = s.cull(V, F, C, tag); s.g.add(V, F, C, W, tag=tag)
    def flip(s, W):
        o = [BN.index(b[:-1]+{'L': 'R', 'R': 'L'}[b[-1]]) if b[-1] in 'LR' and b[:-1]+'L' in BN and b[:-1]+'R' in BN else i for i, b in enumerate(BN)]; return W[..., o]
    def ramp(s, a, b, V, root, L, p0=.05, p1=.8):
        """a ở gốc, chuyển dần sang b theo khoảng cách tới gốc"""
        t = sstep(p0*L, p1*L, np.linalg.norm(V-root, axis=1)); W = np.zeros((len(V), len(BN)))
        A = s.one(root) if a is None else np.eye(len(BN))[BN.index(a)]; return A[None]*(1-t)[:, None]+np.eye(len(BN))[BN.index(b)][None]*t[:, None]
    # ------------------------------------------------------------ da
    XC, ZM = .245, 1.888-.24
    def zsmile(s, x): x = np.abs(x); return s.ZM+.080*(np.minimum(x, .34)/s.XC)**2+.026*np.exp(-(x/.06)**2)
    def skin(s):
        b, k = s.b, s.k
        def size(V):
            q = b.parts(V); h = np.clip(np.interp(q[:, 4], b.sp[:, 4], .36*b.sp[:, 3]), .06, .15); on = sstep(.1, 0, q[:, 1]-np.minimum(q[:, 2], q[:, 3])); h = h*(1-on)+.12*on
            h = np.where(q[:, 3] < np.minimum(q[:, 1], q[:, 2])-.03, .12, h); h = np.where(V[:, 2] < .22, .069, h)
            m = np.linalg.norm((V-hp_(0, -1.68, 1.93))/[.33, .25, .20], axis=1); return np.where(m < 1, .05, h)
        V, F = base_mesh(b, size, (-.98, -2.05, -.08), (.98, 2.45, 3.0))
        def soft(a, n):                                      # làm trơn trường trên lưới để đường ranh tông không gợn
            e = np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]); k_ = np.bincount(e[:, 0], minlength=len(V))
            for _ in range(n): a = .4*a+.6*np.bincount(e[:, 0], a[e[:, 1]], len(V))/k_
            return a
        x, y, z = V.T; q = b.parts(V); N = b.grad(V); cv, u = b.ventral(V)
        g = (z-s.zsmile(x))/np.maximum(.013*np.sqrt(np.clip(1-(np.abs(x)/(s.XC+.05))**2, 0, 1)), .0035)
        chin = (.345-np.linalg.norm((V-hp_(0, -1.52, 1.795))*[1.0, .8, 1.22], axis=1))*3
        bel = np.minimum(cv-np.interp(u, [0, .5, 1.2, b.L*.6, b.L], [.62, .62, .60, .66, .74]), 5*(q[:, 3]-q[:, 2])+.35)
        bel = np.where(z > 1.40, np.minimum(bel, (1.62-z)*3), bel)
        cream = soft(np.maximum(chin, bel), 3); ao = b.ao(V, N)
        lit = soft(N@LIGHT, 5)-.25*soft(1-ao, 8)-np.where(cream > 0, -.22, 0)*0; lit = soft(lit, 2)-.35*sstep(-1.35, -1.50, y)*sstep(2.10, 1.98, z)*(z > 1.65)      # sống mũi giữ một tông
        ang = np.arctan2(x-np.where(y < .08, .40, .46), -(y-np.where(y < .08, -.46, .56))); sock = (.27+.035*np.sin(4*ang)-z)*4
        S = Skin(b, V, F, dict(x=x, g=g, cream=cream, u=u, lit=lit, sock=sock, y=y, z=z)); S.V[np.abs(S.V[:, 0]) < 1e-9, 0] = 0
        S.cut('x'); S.drop(S.ff('x') > 0); S.V[S.V[:, 0] < 1e-7, 0] = 0
        near = lambda: (S.ff('y') < -1.35) & (S.V[S.F][:, :, 0].mean(1) < s.XC+.06) & (np.abs(S.ff('g')) < 60)
        S.cut('g', 0, near(), .25); S.cut('g', 1, near(), .02); S.cut('g', -1, near(), .02)
        S.cut('cream', 0, None, .16)
        s.plates = []; w = .0125; p = s.u_of(-.68, 1.40)
        while p < b.L-.12:
            r = np.interp(p, b.sp[:, 4], b.sp[:, 3]); s.plates.append(p)
            for q0 in (p-w, p+w): S.cut('u', q0, (S.ff('cream') > 0) & (S.ff('z') < 1.44), .06)
            p += .085+.20*r
        S.cut('lit', .62, None, .18); S.cut('lit', -.20, S.ff('cream') < 0, .18); S.cut('lit', -.62, S.ff('cream') > 0, .18)
        if k['sock']: S.cut('sock', 0, S.ff('z') < .4, .16)
        S.reproject(); n0 = len(S.F); S.simplify(eps=np.where(S.V[:, 2] < .42, .026, np.where((S.V[:, 1] < -1.0) & (S.V[:, 2] < 1.95), .007, .017)), lmax=.31, keep=(np.abs(S.f('g')) < 1e-6) & (S.V[:, 1] < -1.3) & (S.V[:, 0] < .32)); print('skin', n0, '->', len(S.F))
        F, V = S.F, S.V; cr, u, L, g = (S.ff(n) for n in ('cream', 'u', 'lit', 'g')); xf = V[F][:, :, 0].mean(1); yf, zf = S.ff('y'), S.ff('z')
        t = np.where(L > .62, 0, np.where(L > -.20, 1, 2)); C = np.array(k['body'])[t]; B = np.array(k['belly'])[np.where(L > -.62, 0, 1)]
        C = np.where((cr > 0)[:, None], B, C); ln = np.zeros(len(F), bool)
        for p in s.plates: ln |= np.abs(u-p) < w
        ln &= (cr > 0) & (zf < 1.44); C[ln] = mix(k['line'], k['belly'][2], .25*(t[ln] == 0))
        if k['sock']: m = (S.ff('sock') > 0) & (zf < .4); C[m] = np.array(k['sock'])[t[m]]
        lip = (np.abs(g) < 1) & (yf < -1.35) & (xf < s.XC+.055); C[lip] = k['ink']
        N = b.grad(V); ao = b.ao(V, N); dk = mix(np.ones(3), k['belly'][2]*.35+k['body'][2]*.45+.1, .8)
        C3 = np.repeat(C[:, None], 3, 1); a = (1-sstep(.35, .95, ao))[F][..., None]*.55; C3 = C3*(1-a)+C3*dk*a
        # tách môi: đỉnh trên đường cười được nhân đôi, môi dưới theo xương Jaw
        gz = np.abs(S.f('g')) < 1e-7; on = gz & (V[:, 1] < -1.35) & (V[:, 0] < s.XC); corner = np.where(gz & (V[:, 1] < -1.35) & (V[:, 0] >= s.XC))[0]
        idx = np.where(on)[0]; idx = idx[np.argsort(V[idx, 0])]; cn = corner[np.argmin(V[corner, 0])]; dup = {a: len(V)+i for i, a in enumerate(idx)}
        F2 = F.copy()
        for f in np.where((g < 0) & np.isin(F, idx).any(1))[0]: F2[f] = [dup.get(a, a) for a in F[f]]
        V = np.r_[V, V[idx]]; N = np.r_[N, N[idx]]; low = np.r_[S.f('g') < 0, np.ones(len(idx), bool)]; low[np.where(gz)[0]] = False; low[len(low)-len(idx):] = True
        # đối xứng
        mid = V[:, 0] < 1e-9; mp = np.arange(len(V)); o = np.where(~mid)[0]; mp[o] = len(V)+np.arange(len(o))
        FF = np.r_[F2, mp[F2][:, ::-1]]; CC = np.r_[C3, C3[:, ::-1]]; m = np.array([-1, 1, 1.]); N[mid, 0] = 0; N = unit(N)
        VV = np.r_[V, V[o]*m]; NN = np.r_[N, N[o]*m]; low = np.r_[low, low[o]]
        W = s.weights(VV); I = BN.index; x, y, z = VV.T
        A = [[] for _ in VV]
        for a, b_, c in FF: A[a] += [b_, c]; A[b_] += [a, c]; A[c] += [a, b_]
        for _ in range(4): W = .5*W+.5*np.array([W[q].mean(0) for q in A])
        j = low*sstep(-1.10, -1.36, y)*sstep(s.XC+.02, s.XC*.62, np.abs(x)*np.where(z > 1.56, 1, .75))*sstep(1.36, 1.50, z); s.jaww = j
        W *= (1-j)[:, None]; W[:, I('Jaw')] += j; lip = np.where(y < -1.25, .25+.75*sstep(.03, .13, np.abs(z-s.zsmile(x))), 1.); s.g.add(VV, FF, CC, W, NN, 'skin', lip)
        s.lipU = np.r_[idx, cn]; s.lipL = np.r_[[dup[a] for a in idx], cn]; s.V0 = VV; s.W0 = W; s.mp = mp
    # ------------------------------------------------------------ mắt
    def eyes(s):
        b, k = s.b, s.k; s.tilt = dict(Storm=9, Ice=2).get(s.el, 5); ice = s.el == 'Ice'; az, el = math.radians(27), math.radians(4); n = np.array([math.sin(az)*math.cos(el), -math.cos(az)*math.cos(el), math.sin(el)])
        U = unit(np.cross([0, 0, 1.], n)); Vv = np.cross(n, U); U = U if U[0] > 0 else -U; Vv = Vv if Vv[2] > 0 else -Vv   # U hướng ra má, V hướng lên
        c, sn = math.cos(math.radians(s.tilt)), math.sin(math.radians(s.tilt)); U, Vv = U*c+Vv*sn, Vv*c-U*sn
        ce = hp_(.362, -1.45, 2.265); A, B = .255, dict(Storm=.330, Ice=.300).get(s.el, .315); ce = b.march((ce+n*.8)[None], -n)[0]; s.eye = (ce, n, U, Vv)
        def surf(u, v, off): p = ce+np.outer(u, U)+np.outer(v, Vv); return b.march(p+n*.5, -n)+n*np.asarray(off)[..., None]
        u0 = np.linspace(-1, 1, 9); gu, gv = np.meshgrid(u0*A, u0*.315); mk = (gu/A)**2+(gv/.315)**2 < 1.05; dp = (surf(gu[mk], gv[mk], np.zeros(mk.sum()))-ce)@n
        M = np.c_[np.ones(mk.sum()), gu[mk], gv[mk], gu[mk]**2, gv[mk]**2]; q = np.linalg.lstsq(M, dp, rcond=None)[0]; lift = (dp-M@q).max()*.7
        depth = lambda u, v: q[0]+q[1]*u+q[2]*v+q[3]*u*u+q[4]*v*v+lift+.03*(1-np.clip((u/A)**2+(v/B)**2, 0, 1))+.006      # mặt mắt trơn, lồi nhẹ
        pt = lambda u, v, o=0.: ce+np.outer(u, U)+np.outer(v, Vv)+n*(depth(u, v)+o)[:, None]
        m = 28; th = 2*np.pi*np.arange(m)/m; ex = 2/2.35; sq = lambda a: np.sign(a)*np.abs(a)**ex; EU, EV = A*sq(np.cos(th)), B*sq(np.sin(th))
        iu, iv, ia, ib = -.022, -.004, A*.83, B*.875; IU, IV = np.cos(th), np.sin(th)
        rr = [.40 if s.el == 'Storm' else .48, .72, .90, 1.0]; rings = [(iu+ia*r*IU, iv+ib*r*IV) for r in rr]+[(EU, EV)]
        rows = [pt(a, c_) for a, c_ in rings]; dark, midc, lite, glow = k['iris']; ink = k['ink']*.62
        def col(i, j, at):
            r, a = at; v = math.sin(th[a % m])
            if i < 1: return ink
            if i == 1: return mix(mix(dark, midc, sstep(.9, -.1, v)), lite, sstep(.1, -.9, v))
            if i == 2: return mix(mix(dark, midc, sstep(.6, -.4, v)), mix(lite, glow, .7), sstep(-.2, -1, v))
            if i == 3: return mix(ink, dark, .4)
            return mix(np.array([1, 1, 1.]), k.get('shade', rgb('#B9C6DA') if s.el == 'Wind' else rgb('#E6BFB8')), sstep(.1, .75, v))
        # i = chỉ số vành
        VV, F, C = patch(rows, lambda i, j, at: col(i+1, j, at), center=pt(np.array([iu]), np.array([iv]))[0])
        s.pair(*s.fix(VV, F, C, n), 'Head', 'eye')
        # ánh sáng trong mắt: cùng phía ở cả hai mắt
        for side in (1, -1):
            for cu, cv, a, c_, off in ((-.085, .075 if ice else .125, .062 if ice else .072, .070 if ice else .088, .010), (.085, -.135, .036, .042, .010)):
                cu = cu*side; cu += iu; t2 = 2*np.pi*np.arange(14)/14; P = pt(cu+a*np.cos(t2)+.02*np.sin(t2)*side, cv+c_*np.sin(t2), off); c0 = pt(np.array([cu]), np.array([cv]), off+.002)
                V1 = np.r_[c0, P]; F1 = np.array([(0, 1+i, 1+(i+1) % 14) for i in range(14)]); C1 = np.ones((14, 3, 3)); V1, F1, C1 = s.fix(V1, F1, C1, n)
                if side < 0: V1, F1, C1 = mirror(V1, F1, C1)
                s.g.add(V1, F1, C1, 'Head', tag='eye')
        # viền mi: dày ở trên, mảnh ở dưới, đuôi mi hất lên ở góc ngoài
        up = np.sin(th); top = sstep(-.35, .55, up)*(.35 if ice else 1); wd = .024+.018*top+.024*np.exp(-((th-.62)/.33)**2); d = unit(np.c_[EU/A**2, EV/B**2]); ed = lambda e, o: pt(EU+d[:, 0]*e, EV+d[:, 1]*e, 0)+n[None]*np.asarray(o)[:, None]
        R = [ed(-.012-.010*top, .004+0*top), ed(wd*.5, .012+.014*top), ed(wd, -.05+0*top)]
        VV, F, C = patch(R, lambda i, j: k['ink']*(.75 if i else .9)); s.pair(*s.fix(VV, F, C, n), 'Head', 'eye')
        if ice:      # mí trên khép hờ, phủ phấn oải hương; đường mi nằm ở mép mí
            m2 = 11; x = np.linspace(-1, 1, m2)*A*1.03; ye = B*(1-np.clip(np.abs(x/A), 0, 1)**2.35)**(1/2.35); cut = np.minimum(B*(.64-.34*(x/A)**2-.08*x/A), ye); lo = np.where(ye < cut+.002, ye-.004, cut); hi = np.maximum(ye*1.03, lo+.004)
            q_ = lambda y, o: pt(x, y, o); VV, F, C = patch([q_(lo, .011), q_(lo*.45+hi*.55, .016), q_(hi, .006), q_(hi*1.06, -.05)], lambda i, j: k['lidc'][1 if i < 1 else 0 if i < 2 else 1], closed=False); s.pair(*s.fix(VV, F, C, n), 'Head', 'eye')
            sl = np.linspace(0, 1, m2); wl = .010+.016*np.sin(np.pi*np.clip(sl*.9+.1, 0, 1)); VV, F, C = patch([q_(lo-wl, .012), q_(lo, .022), q_(lo+wl*.8, .013)], lambda i, j: k['ink']*.8, closed=False); s.pair(*s.fix(VV, F, C, n), 'Head', 'eye')
        for a0, ln, w0 in ((.02, .10, .030), (.24, .115, .032)) if ice else ((.40, .125, .036), (.74, .085, .028)):       # hai sợi mi
            e0 = np.array([A*.93*math.cos(a0)**ex, B*.93*math.sin(a0)**ex]); dr = unit([math.cos(a0*.75), math.sin(a0*.75)]); t = np.linspace(0, 1, 4)
            uv = e0+np.outer(t*ln*1.25, dr)+np.outer(t**2*.05, [0, 1]); P = pt(uv[:, 0], uv[:, 1], 0)*1.; P += n*(.02-.03*t)[:, None]
            VV, F, C = loft(P, n, w0*(1-t**1.5), .018*(1-t*.8), lambda i, a: k['ink']*.75, 4); s.pair(VV, F, C, 'Head', 'eye')
        # mí mắt: mảnh da khớp mặt mắt, lúc mở nằm chìm .13 dưới da; chớp = đẩy ra theo n (xem DragonAnimator)
        HID = .15; nl = unit(n-q[1]*U-q[2]*Vv); pl = lambda u, v, o: pt(u, v, o)-nl*HID; LB = B*(1. if not ice else 1.02)
        sk = k['body']; R = [pl(EU*r, EV*r*LB/B, o+0*EU) for r, o in ((.62, .021), (1.035, .012), (1.06, -.05))]; R = [r[::2] for r in R]
        VV, F, C = patch(R, lambda i, j: mix(sk[0], sk[1], .80) if i < 1 else sk[1], center=pl(np.zeros(1), np.zeros(1), .022)[0])
        lid = {1: 'EyelidL', -1: 'EyelidR'}; s.pair(*s.fix(VV, F, C, n), 'EyelidL', 'lid')
        t = np.linspace(-1, 1, 8); P = pl(A*.80*t, B*(.30*t*t-.22), .030+0*t); VV, F, C = loft(P, n, .026*np.sqrt(np.clip(1.02-t*t, 0, 1)), .014+0*t, lambda i, a: k['ink']*.8, 4, cap=True); s.pair(VV, F, C, 'EyelidL', 'lid')
        s.J['EyelidL'] = tuple(pl(np.zeros(1), np.zeros(1), 0.)[0]); s.J['EyelidR'] = tuple(np.array(s.J['EyelidL'])*[-1, 1, 1]); s.lidn = nl; s.HID = HID
    def fix(s, V, F, C, n):
        """đảm bảo mảnh hở quay mặt về phía n"""
        a = np.cross(V[F[:, 1]]-V[F[:, 0]], V[F[:, 2]]-V[F[:, 0]]).sum(0)@n
        return (V, F, C) if a > 0 else (V, F[:, ::-1], C[:, ::-1])
    # ------------------------------------------------------------ miệng
    def mouth_parts(s):
        V0, W0, k = s.V0, s.W0, s.k; mp = s.mp; J, H = BN.index('Jaw'), BN.index('Head')
        full = lambda l: np.r_[mp[l[1:]][::-1], l]                     # phải -> giữa -> trái
        red, deep = rgb('#8E2436'), rgb('#5A1428')
        for lip, sg in ((full(s.lipU), 1), (full(s.lipL), -1)):
            P = V0[lip]; m = len(P); rows = [P]; ws = [W0[lip]]
            for t, h in ((.15, .04), (.55, .075), (1, 0)):
                Q = P.copy(); Q[:, 1] = P[:, 1]*(1-t)+(-1.11)*t; Q[:, 0] *= 1-.25*t; e = 1-(np.abs(P[:, 0])/np.abs(P[:, 0]).max())**2
                Q[:, 2] = P[:, 2]*(1-t)+1.655*t+sg*h*e*(1.35 if sg < 0 else 1); w = np.zeros_like(W0[lip]); j = W0[lip][:, J]*(1-t) if sg < 0 else 0*e
                if sg < 0: j = np.maximum(j, sstep(1, .55, np.full(m, t))*sstep(0, .5, e))
                w[:, J] = j; w[:, H] = 1-j; rows.append(Q); ws.append(w)
            VV, F, C = patch(rows, lambda i, jj: red if i < 1 else deep, closed=False); VV, F, C = s.fix(VV, F, C, np.array([0, 0, -sg])); s.g.add(VV, F, C, np.concatenate(ws), tag='mouth')
        t = np.linspace(0, 1, 6); path = np.c_[0*t, -1.16-.40*t, 1.588+.018*t]
        V, F, C = loft(path, [0, 0, 1], .115*np.sqrt(np.clip(1-(t*1.0)**3*.75, 0, 1)), .032+0*t, lambda i, a: rgb('#FF8D93') if math.sin(a) > 0 else rgb('#E0606E'), 8, 1.); s.g.add(V, F, C, 'Jaw', tag='mouth')
        # một chiếc răng nanh nhỏ
        x = .125; z = s.zsmile(x); p = s.b.march([[x, -2.3, z+.012]], [0, 1, 0])[0]; t = np.linspace(0, 1, 4); P = p+np.outer(t, [.004, -.004, -.095])+np.array([0, -.006, .006]); r = .036*np.sqrt(1-t**1.7*.98)
        V, F, C = loft(P, [0, -1, 0], r, r*.8, lambda i, a: rgb('#FFFFFF'), 5, 1.); s.g.add(V, F, C, 'Head', tag='fang')
    # ------------------------------------------------------------ móng
    def feet_claws(s):
        for q, foot in enumerate(s.toes):
            for t in foot:
                d = unit([(t[0]-COMMON['feet'][q][0])*2.2, -1, 0]); p = np.array([t[0], t[1], .062])+d*np.linalg.norm([t[3]*d[0], t[4]*d[1]])*.80
                u = np.linspace(0, 1, 3); P = p+np.outer(u*.105, d)+np.outer(-(u**2)*.030, [0, 0, 1]); r = .040*np.sqrt(np.clip(1-u**2*.96, 0, 1))
                V, F, C = loft(P, [0, 0, 1], r, r*.85, lambda i, a: s.k['claw'] if math.sin(a) > -.1 else s.k['claw']*.82, 5, 1.); s.pair(V, F, C, s.weights, 'claw')
    # ------------------------------------------------------------ sừng, tai, râu, mào, má, lông mày
    def head_bits(s):
        k, b = s.k, s.b; fire = s.el == 'Fire'
        # sừng gạc non
        root = b.march([hp_(.30, -.92, 3.6)], [0, 0, -1])[0]-[0, 0, .05]; n = 6
        P = curve([root, root+[.05, .05, .16], root+[.13, .13, .31], root+[.13, .16, .45]], n); t = np.linspace(0, 1, n); r = np.interp(t, [0, .12, .5, .85, 1], [.098, .088, .070, .062, .040])
        hc = lambda i, a: k['horntip'] if i >= n-2 else k['horn'][0 if math.sin(a) > .5 else 1 if math.sin(a) > -.6 else 2]
        V, F, C = loft(P, [.3, -.7, .6], r, r, hc, 7, 1.); s.pair(V, F, C, 'Head', 'horn')
        q0 = P[2]+[.0, 0, .02]; Q = curve([q0, q0+[.075, -.06, .06], q0+[.12, -.09, .17]], 4); r2 = np.array([.05, .052, .048, .030]); V, F, C = loft(Q, [.3, -.7, .6], r2, r2, lambda i, a: k['horntip'] if i >= 2 else k['horn'][0 if math.sin(a) > 0 else 1], 6, 1.); s.pair(V, F, C, 'Head', 'horn')
        # tai hình lá
        e0 = hp_(.61, -.90, 2.33); n = 7; t = np.linspace(0, 1, n); P = curve([e0, e0+[.16, .05, .05], e0+[.33, .12, .05], e0+[.50, .20, -.03]] if fire else [e0, e0+[.16, .06, .02], e0+[.32, .14, -.06], e0+[.45, .22, -.19]], n)
        ew = .135
        if s.el == 'Ice': P = curve([e0, e0+[.14, .05, -.02], e0+[.25, .10, -.12], e0+[.31, .14, -.26]], n); ew = .150        # tai cụp tròn
        if s.el == 'Storm': e0 = hp_(.52, -.88, 2.52); P = curve([e0, e0+[.14, .03, .15], e0+[.28, .08, .30], e0+[.45, .15, .42]], n); ew = .165        # tai vểnh cao
        w = ew*np.sin(np.pi*np.clip(t*.80+.18, 0, 1))**.8*np.sqrt(np.clip(1-t**5, 0, 1)); nr = unit([.25, -.90, .30]); th = .045*np.sqrt(np.clip(1-t**2, 0, 1))
        W = lambda V: s.ramp('Head', 'ManeL' if V[:, 0].mean() > 0 else 'ManeR', V, e0*[np.sign(V[:, 0].mean()), 1, 1], .5, .1, .9)
        V, F, C = lock(P, nr, w, th, lambda i: k['body'], 6, 1.); s.pair(V, F, C, W, 'ear')
        V, F, C = lock(P[1:6]+nr*.024, nr, w[1:6]*.60*np.array([.7, 1, 1, .9, 0]), th[1:6]*.8, lambda i: [k['ear'], mix(k['ear'], k['blush'], .35), mix(k['ear'], k['blush'], .5)], 4, 1.); s.pair(V, F, C, W, 'ear')
        # râu mềm: mọc từ mép trên, vòng dưới má rồi hất lên
        r0 = hp_(.275, -1.57, 1.93); n = 10; t = np.linspace(0, 1, n)
        ctrl = [(0, 0, 0), (.10, -.07, -.03), (.24, -.05, -.12), (.40, .05, -.17), (.55, .13, -.11), (.61, .15, .01)] if fire else [(0, 0, 0), (.10, -.07, -.01), (.25, -.04, -.09), (.42, .06, -.15), (.58, .14, -.12), (.64, .15, -.01), (.57, .13, .05), (.53, .11, -.01)]
        P = curve([r0+np.array(c) for c in ctrl], n); r = np.interp(t, [0, .1, .6, .93, 1], [.030, .027, .020, .014, .006])
        if s.el == 'Ice': P = curve([r0+np.array(c) for c in [(0, 0, 0), (.10, -.07, -.05), (.22, -.05, -.16), (.33, .02, -.26), (.42, .06, -.27), (.48, .08, -.20)]], n); r = np.interp(t, [0, .1, .6, .80, .90, .97, 1], [.030, .027, .018, .015, .036, .030, .010])      # râu đọng giọt sương
        if s.el == 'Storm':      # râu gấp khúc như tia chớp
            z = np.array([(0, 0, 0), (.13, -.07, -.10), (.25, -.04, -.02), (.38, .03, -.17), (.48, .08, -.08), (.62, .15, -.20)]); P = r0+np.stack([np.interp(np.linspace(0, 5, 11), range(6), z[:, i]) for i in range(3)], 1); r = np.interp(np.linspace(0, 1, 11), [0, .6, 1], [.031, .025, .007])
        V, F, C = loft(P, [0, 0, 1], r, r, lambda i, a: k['whisk'][0 if math.sin(a) > .4 else 1], 5, 1.)
        s.pair(V, F, C, lambda V: s.ramp('Head', 'WhiskerL' if V[:, 0].mean() > 0 else 'WhiskerR', V, r0*[np.sign(V[:, 0].mean()), 1, 1], .6, .05, .6), 'whisker')
        # lỗ mũi, má hồng
        q = b.march([hp_(.085, -2.3, 2.092)], [0, 1, 0])[0]; s.decal(q, b.grad(q[None])[0], .027, .015, [(0, 1, mix(k['body'][2], k['ink'], .7))], 7, 'Head', rot=-.45, off=.006)
        s.decal(hp_(.515, -1.47, 1.925), unit([.66, -.74, -.05]), .095, .055, [(0, 1, k['blush'])], 12, 'Head', rot=.10)
        # mào lửa (chi tiết rồng thời Lý) trên trán, ngọn giữa uốn chữ S, hai ngọn con xòe hai bên
        c0 = b.march([hp_(0, -2.2, 2.62)], unit([0, .75, -.18]))[0]
        if s.el == 'Ice':       # mào ba giọt băng + hạt sương giữa trán
            W = lambda V: s.ramp('Head', 'ManeC', V, c0, .8, .1, 1.3)
            for d, L, w_, two in (((0, -.10, 1), .50, .098, False), ((.42, -.08, .9), .34, .072, True)):
                d = unit(d); V, F, C = s.shard(c0+np.array([.055*two, .03, -.07]), d, unit(np.array([.5*two, -1, .1])), L, w_, w_*.72, k['mane'][1:]); (s.pair(V, F, C, W, 'crest') if two else s.put(V, F, C, W(V), 'crest'))
        elif s.el == 'Storm':       # mào tia chớp nhỏ, hơi lệch cho tinh nghịch
            nr = unit([.45, -.88, .10]); V, F, C = s.bolt([c0+[-.02, .0, -.10], c0+[.0, -.03, .14], c0+[-.02, .03, .36], c0+[.03, .10, .66]], nr, .56, .085, k['mane'][1:], [.34, .72], shape=[(-.03, 0, .05, 0), (-.20, .36, .05, .27), (-.03, .41, .21, .32), (-.17, .71, .02, .62), (-.03, .75, .14, .65), (-.10, 1, -.10, 1)]); s.put(V, F, C, s.ramp('Head', 'ManeC', V, c0, .8, .1, 1.3), 'crest')
        elif fire:
            def cr(ctrl, wd, th_, n, nr, pair=False):
                P = curve([c0+np.array(c) for c in ctrl], n); t = np.linspace(0, 1, n); w = wd*np.sin(np.pi*(.05+.95*t**.95))**.9; w[-1] = 0; T = th_*np.sin(np.pi*(.10+.90*t**.8))**.8; T[-1] = 0; V, F, C = lock(P, nr, w, T, band(k['mane'][1:], [.36, .70], n), 6, 1.)
                W = s.ramp('Head', 'ManeC', V, c0, .8, .1, 1.3); s.pair(V, F, C, W, 'crest') if pair else s.put(V, F, C, W, 'crest')
            cr([(0, -.02, -.12), (0, -.07, .06), (0, -.07, .24), (0, .07, .38), (0, .10, .50), (0, .01, .64)], .085, .072, 10, [1, 0, 0]); cr([(.03, .00, -.06), (.075, -.01, .06), (.095, .02, .17), (.165, .05, .31)], .048, .040, 7, [.45, -.9, .2], True)
        else:
            c0 = b.march([hp_(0, -2.2, 2.68)], unit([0, .75, -.18]))[0]
            s.scroll(c0+[-.03, .10, .0], [-.10, -.12, 1], [.62, .78, .10], .15, .165, .070, .062, 'ManeC', turns=1.25, seg=6, tag='crest', n=13)      # lọn mây hất lệch như tóc mái
            s.swirl(hp_(.098, -1.5, 2.615), [.10, -.90, .42], .098, .032, 2.0, math.pi*1.02, 'Head', 13)
        # lông mày
        bp = hp_(.35, -1.42, 2.69); nb_ = unit([.30, -.80, .52]); bp = b.march([bp+nb_*.5], -nb_)[0]; n = 6; t = np.linspace(0, 1, n)
        P = curve([bp+np.array(c) for c in ([(-.10, .0, -.02), (.0, -.01, .015), (.08, .02, .02), (.17, .06, .02)] if fire else [(-.09, .0, -.02), (.0, -.0, .015), (.08, .02, .015), (.15, .05, -.02)])], n); P = b.snap(P, 3)+b.grad(P)*.012
        if s.el == 'Storm':       # một bên mày nhướn
            for sx, up, lift in ((1, .0, .0), (-1, .10, .085)):
                q0 = hp_(.34, -1.42, 2.69); q0 = b.march([q0+nb_*.5+[0, 0, lift]], -nb_)[0]; P = curve([q0+np.array(c) for c in ((-.115, 0, -.035-up*.5), (0, -.01, .0+up*.3), (.10, .03, .045+up*.1), (.19, .08, .0-up*.6))], n); P = b.snap(P, 3)+b.grad(P)*.012
                V, F, C = lock(P, nb_, .052*np.sin(np.pi*(.28+.72*t)), .032*np.sqrt(np.clip(1.02-t, 0, 1)), band([k['mane'][1], k['mane'][2]], [.5], n), 6, 1.); V, F, C = (V, F, C) if sx > 0 else mirror(V, F, C); s.put(V, F, C, 'Head', 'brow')
            return
        if s.el == 'Ice': P = b.snap(np.linspace(-1, 1, n)[:, None]*[.080, .02, -.022]+bp+[.02, 0, .03]-np.outer(np.linspace(-1, 1, n)**2, [0, 0, .035]), 3); P = P+b.grad(P)*.012
        w = (.048*np.sin(np.pi*(.25+.75*t)) if fire else .042*np.sqrt(np.clip(1.02-(2*t-1)**2, 0, 1))); V, F, C = lock(P, nb_, w, .030*np.sqrt(np.clip(1.02-t, 0, 1)), band([k['mane'][1], k['mane'][2]] if fire else [k['mane'][0], k['mane'][0]], [.5], n), 6, 1.); s.pair(V, F, C, 'Head', 'brow')
    def shard(s, p, d, nr, L, w, th, cols, cuts=(.42, .80), blunt=.0, seg=6):
        """tinh thể băng / cánh sương: đáy thon, vai rộng, chóp từ tròn tới nhọn"""
        d = unit(d); t = np.array([0, .34, .68, .88, 1.]) if blunt else np.array([0, .40, .74, 1.]); f = np.array([.58, .95, .92, .55, 0]) if blunt else np.array([.62, 1., .72, 0]); P = p+np.outer(t*L, d); V, F, C = loft(P, nr, f*w, f*th, IJ(seg), seg, 1.)
        return V, F, cel(V, F, C, lambda i: cols[int(np.searchsorted(cuts, (t[i]+t[i+1])/2))])
    def bolt(s, ctrl, nr, w, th, cols, cuts, shape=None, flip=1):
        """tia chớp phồng: mỗi vòng là cặp điểm trái/phải lệch nhau nên hai mép gấp khúc sắc"""
        sh = shape or [(-.14, 0, .16, 0), (-.21, .36, .04, .29), (-.03, .41, .21, .32), (-.18, .71, .02, .62), (-.03, .75, .15, .65), (-.10, 1, -.10, 1)]
        c = curve(ctrl, 40); Ln = np.linspace(0, 1, 40); f = lambda y: np.array([np.interp(y, Ln, c[:, i]) for i in range(3)]); nr = unit(nr); V = []
        for i, (lx, ly, rx, ry) in enumerate(sh):
            T = lambda y: unit(f(min(y+.05, 1))-f(max(y-.05, 0))); g = lambda x, y: f(y)+unit(np.cross(T(y), nr))*x*w*flip; a, b_ = g(lx, ly), g(rx, ry); h = th*(1-.9*(ly+ry)/2) if i < len(sh)-1 else 0; mid = (a+b_)/2; V += [a, mid+nr*h, b_, mid-nr*h]
        V = np.array(V); F = []; C = []
        for i in range(len(sh)-1):
            for j in range(4): q = (j+1) % 4; F += [(i*4+j, i*4+q, i*4+4+q), (i*4+j, i*4+4+q, i*4+4+j)]; C += [np.full((3, 3), (i, j, 0.))]*2
        V, F, C = weld(V, np.array(F), np.array(C, float)); c0 = V.mean(0); vol = np.einsum('ij,ij->i', V[F[:, 0]]-c0, np.cross(V[F[:, 1]]-c0, V[F[:, 2]]-c0)).sum()
        if vol < 0: F = F[:, ::-1]; C = C[:, ::-1]
        y = [(a[1]+a[3]+b_[1]+b_[3])/4 for a, b_ in zip(sh[:-1], sh[1:])]; return V, F, cel(V, F, C, lambda i: cols[int(np.searchsorted(cuts, y[i]))])
    def manew(s, bone, p, L):
        return lambda V: s.ramp('Head', bone if V[:, 0].mean() >= 0 or bone == 'ManeC' else 'ManeR', V, p*[1 if V[:, 0].mean() >= 0 or p[0] == 0 else -1, 1, 1], L, .1, .95)
    def decal(s, p, n, a, c_, rings, m, W, rot=0., pair=True, off=.010, shape=None, tag='mark'):
        """dán hình phẳng lên da: rings=[(r0,r1,màu)], shape(góc)->hệ số bán kính"""
        n = unit(n); U = unit(np.cross([0, 0, 1.], n)); Vv = np.cross(n, U); c, sn = math.cos(rot), math.sin(rot); U, Vv = U*c+Vv*sn, Vv*c-U*sn; th = 2*np.pi*np.arange(m)/m; f = np.ones(m) if shape is None else shape(th)
        put = lambda r: s.b.march(p+n*.4+np.outer(a*r*np.cos(th), U)+np.outer(c_*r*np.sin(th), Vv), -n)+n*off
        for r0, r1, col in rings:
            fn = f if shape is not None else 1
            if r0 == 0 and m < 9: V, F, C = patch([put(r1*fn)], lambda i, j: col, center=put(0*th)[0]+n*.003)
            elif r0 == 0: V, F, C = patch([put(r1*fn*.55), put(r1*fn)], lambda i, j: col, center=put(0*th)[0]+n*.003)
            else: V, F, C = patch([put(r0*fn), put(r1*fn)], lambda i, j: col)
            V, F, C = s.fix(V, F, C, n); (s.pair(V, F, C, W, tag) if pair else s.put(V, F, C, W(V) if callable(W) else W, tag))
    def scroll(s, p0, e1, e2, L, R, w, th, bone, nr=None, turns=1.3, seg=6, n=14, tag='mane', both=False, a='Head', dark=0, cols=None):
        """mây cuộn: cuống đi theo e1 rồi cuộn về phía e2"""
        e1 = unit(e1); e2 = np.asarray(e2, float); e2 = unit(e2-(e2@e1)*e1); nr = np.cross(e1, e2) if nr is None else nr; k = s.k; cols = cols or k['mane']
        ph = np.linspace(-np.pi/2, -np.pi/2+turns*2*np.pi, 60); f = np.linspace(0, 1, 60); r = R*(1-.80*f**.85); sp = np.c_[L+r*np.cos(ph), R+r*np.sin(ph)]; st = np.c_[np.linspace(0, L*.9, 8), R*.18*np.sin(np.linspace(0, np.pi, 8))]
        q = np.r_[st, sp]; l = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]; g = np.linspace(0, 1, n)**.92*l[-1]; q = np.stack([np.interp(g, l, q[:, i]) for i in (0, 1)], 1); t = np.linspace(0, 1, n)
        P = p0+np.outer(q[:, 0], e1)+np.outer(q[:, 1], e2); W_ = w*np.interp(t, [0, .25, .55, .85, 1], [.75, 1.05, .95, .72, .55]); T = th*np.interp(t, [0, .3, .8, 1], [.8, 1, 1.05, .9])
        V, F, C = lock(P, nr, W_, T, band(cols, [.10, .30, .70], n), seg, .9, 'rim')
        wf = (lambda V: s.ramp(a, bone if V[:, 0].mean() > 0 or bone[-1] not in 'LR' else bone[:-1]+'R', V, p0*np.array([np.sign(V[:, 0].mean()) if both else 1, 1, 1]), L+2*R, .1, .9)) if bone else s.weights
        (s.pair(V, F, C, wf, tag) if both else s.put(V, F, C, wf(V), tag))
    # ------------------------------------------------------------ bờm
    def mane(s):
        k, b = s.k, s.b; c = hp_(0, -.80, 2.25)
        def root(al, y=-.62): e = np.array([math.sin(al), 0, math.cos(al)]); return b.march([c+[0, y+.80, 0]+e*1.6], -e)[0]-e*.05, e
        def back(x, z, y=.75): d = unit([x, y, z]); p = b.march([c+d*1.7], -d)[0]; return p-d*.06, d
        if s.el == 'Ice':       # vương miện cánh băng xòe như hoa sen, hai bên rủ xuống như thạch nhũ
            pal = k['mane']
            for al, L, w, y, bk, dn in ((0, .66, .150, -.66, .55, 0), (25, .62, .148, -.66, .55, 0), (50, .60, .145, -.66, .55, 0), (76, .56, .138, -.66, .55, -.10), (102, .52, .125, -.68, .45, -.45), (124, .44, .105, -.72, .30, -.95)):
                p, e = root(math.radians(al), y); d = unit(e+[0, bk, dn]); V, F, C = s.shard(p, d, unit(np.array([0, 1, 0])-d[1]*d+e*.15), L, w, .070, pal, (.22, .55, .84) if al < 90 else (.22, .5, .8), blunt=1 if al < 90 else 0); wf = s.manew('ManeC' if al == 0 else 'ManeL', p, L); (s.pair(V, F, C, wf, 'mane') if al else s.put(V, F, C, wf(V), 'mane'))
            for al, L, w in ((13, .42, .095), (38, .42, .092), (63, .40, .090), (90, .36, .082)):
                p, e = root(math.radians(al), -.76); d = unit(e+[0, .12, 0]); V, F, C = s.shard(p, d, unit([0, 1, 0]), L, w, .05, [pal[1], pal[3]], (.45,)); s.pair(V, F, C, s.manew('ManeL', p, L), 'mane')
            for x, z, L, w in ((0, .50, .50, .150), (.30, .34, .48, .140), (.52, .02, .46, .130), (.20, .06, .46, .140), (0, .16, .44, .135), (.36, -.30, .42, .120), (0, -.30, .42, .125)):
                p, g = back(x, z); d = unit(g*.55+[x*.4, .35, z*.5+.10 if z > -.1 else -.55]); V, F, C = s.shard(p, d, unit(g-(g@d)*d), L, w, .060, pal, (.22, .52, .82)); wf = s.manew('ManeC' if x < .1 else 'ManeL', p, L); (s.pair(V, F, C, wf, 'mane') if x else s.put(V, F, C, wf(V), 'mane'))
            u = s.u_of(-.60, 1.25); p0, tt, dd, rr = b.at(u); X = np.array([1, 0, 0.])       # khăn sương bông quanh cổ
            for row, (du, m_, L, w) in enumerate(((-.02, 9, .28, .150), (.13, 10, .26, .144))):
                p1, t1, d1, r1 = b.at(u+du)
                for a in ((np.arange(m_)+.5*row)/m_*2*np.pi):
                    if math.sin(a) < -1e-6: continue
                    o = d1*math.cos(a)+X*math.sin(a); q = b.march([p1+o*(r1+.35)], -o)[0]
                    if np.linalg.norm(q-p1) > r1*1.7: continue
                    g = b.grad(q[None])[0]; dn = unit(t1*.9+g*.55); V, F, C = s.shard(q-g*.045-dn*.05, dn, unit(g-(g@dn)*dn), L, w, .078, [tri('#FFFFFF', '#E9F0FF', '#BCC8F0')], (), blunt=1); W = s.one(q); W = W if abs(math.sin(a)) > 1e-6 else s.one(q*[0, 1, 1]); (s.pair(V, F, C, W, 'collar') if abs(math.sin(a)) > 1e-6 else s.put(V, F, C, W, 'collar'))
        elif s.el == 'Storm':       # lọn bờm gấp khúc như tia chớp, vuốt ngược ra sau
            pal = k['mane']
            for al, L, w, tip, dz, y in ((0, 1.06, .86, .36, .14, -.62), (31, 1.02, .82, .32, .10, -.62), (62, .98, .80, .29, .04, -.62), (92, .88, .74, .25, -.04, -.62), (118, .68, .60, .18, -.10, -.64)):
                p, e = root(math.radians(al), y); up = np.array([0, 0, 1.]); bk = np.array([0, 1, 0.]); V, F, C = s.bolt([p, p+e*.17+bk*L*.28, p+e*.20+bk*L*.62+up*dz*.5, p+e*(.20+tip)+bk*L*.95+up*dz], unit(np.cross(bk, e)*.75+e*.66) if al else [1, 0, 0], w, .105, pal, [.16, .50, .84]); wf = s.manew('ManeL' if al else 'ManeC', p, L); (s.pair(V, F, C, wf, 'mane') if al else s.put(V, F, C, wf(V), 'mane'))
            for al, L, w in ((15, .54, .50), (46, .58, .52), (77, .56, .50), (106, .46, .44)):
                p, e = root(math.radians(al), -.80); bk = np.array([0, 1, 0.]); V, F, C = s.bolt([p, p+e*.20+bk*L*.25, p+e*.38+bk*L*.72], e*.5+unit(np.cross(bk, e)), w, .075, pal[1:], [.4, .8], flip=-1); s.pair(V, F, C, s.manew('ManeL', p, L), 'mane')
            for x, z, L, w in ((0, .60, .74, .96), (.42, .42, .72, .92), (.64, .0, .62, .84), (.22, .06, .68, .90), (.36, -.32, .54, .76), (0, -.26, .52, .74)):       # hàng gáy, xòe theo sọ
                p, g = back(x, z); d = unit(g*.72+[x*.6, .25, z*.5+.08 if z > .05 else -.42]); nr = unit(g-(g@d)*d); V, F, C = s.bolt([p, p+d*L*.35+nr*.05, p+d*L*.7+nr*.06, p+d*L+nr*.14], nr, w, .115, pal, [.10, .50, .84], flip=1 if x < .3 else -1); wf = s.manew('ManeC' if x < .1 else 'ManeL', p, L); (s.pair(V, F, C, wf, 'mane') if x else s.put(V, F, C, wf(V), 'mane'))
        elif s.el == 'Fire':
            def flame(al, L, w, bone, flare=.16, tip=.12, y=-.62, both=True, n=8, dz=0, cols=None, th=.06, curl=1.):
                p, e = root(math.radians(al), y); bk = unit(np.array([0, 1, 0])+.10*e); up = np.array([0, 0, 1.]); sd = np.cross(bk, e)*0+up*.6+e*.4
                P = curve([p, p+e*flare*.9+bk*L*.20, p+e*flare*1.05+bk*L*.48+up*dz*.3-sd*.05*curl, p+e*flare*.70+bk*L*.74+up*dz*.6-sd*.035*curl, p+e*flare*.75+bk*L*.90+up*dz+sd*tip*.45*curl, p+e*flare*.8+bk*L*.92+up*dz+sd*tip*1.25*curl], n)
                t = np.linspace(0, 1, n); W = w*np.sin(np.pi*(.27+.73*t))**.95; W[-1] = 0; V, F, C = lock(P, e, W, th*np.sqrt(np.clip(1-t**1.5, 0, 1)), band(cols or k['mane'], [.16, .42, .72], n), 6, 1.1)
                wf = lambda V: s.ramp('Head', bone if V[:, 0].mean() >= 0 or bone == 'ManeC' else 'ManeR', V, p*[1 if V[:, 0].mean() >= 0 else -1, 1, 1], L, .1, .95)
                s.pair(V, F, C, wf, 'mane') if both else s.put(V, F, C, wf(V), 'mane')
            flame(0, 1.02, .16, 'ManeC', .20, .26, both=False, n=9, y=-.60, dz=.10); flame(29, .92, .15, 'ManeL', .20, .24, dz=.08); flame(57, .88, .15, 'ManeL', .20, .22, dz=.05); flame(84, .82, .145, 'ManeL', .18, .22, dz=.02); flame(110, .70, .13, 'ManeL', .16, .20)
            for x, z, L, w, dz in ((0, .42, .62, .15, .04), (.26, .30, .60, .14, .02), (.40, -.02, .54, .13, -.04), (.16, -.02, .52, .13, -.05), (.26, -.32, .42, .11, -.10), (0, -.36, .40, .12, -.10)):   # hàng gáy, che kín sau đầu
                d = unit([x, .75, z]); p = b.march([c+d*1.7], -d)[0]-d*.05; e = unit([x*1.3, 0, z+.35]); bk = unit(d+[0, .35, 0]); n = 7; t = np.linspace(0, 1, n); up = np.array([0, 0, 1.])
                P = curve([p, p+bk*L*.30+e*.05, p+bk*L*.62+e*.045+up*dz*.5, p+bk*L*.85+e*.08+up*dz, p+bk*L*.95+e*.20+up*dz], n); W = w*np.sin(np.pi*(.30+.70*t))**.9; W[-1] = 0; V, F, C = lock(P, unit(e+d*.2), W, .06*np.sqrt(1-t**1.5), band(k['mane'], [.2, .48, .76], n), 6, 1.1)
                wf = lambda V: s.ramp('Head', 'ManeC' if x < .2 else 'ManeL' if V[:, 0].mean() > 0 else 'ManeR', V, p*[1 if V[:, 0].mean() >= 0 or x == 0 else -1, 1, 1], L, .1, .95)
                s.pair(V, F, C, wf, 'mane') if x else s.put(V, F, C, wf(V), 'mane')
            for al, L in ((16, .50), (46, .56), (74, .52), (100, .44)): flame(al, L, .115, 'ManeL', .22, .20, y=-.80, n=7, cols=[k['mane'][1], k['mane'][2], k['mane'][2], k['mane'][3]], th=.05)
        else:
            for al, L, R, w, y, sg, n in ((31, .26, .235, .098, -.62, 1, 15), (68, .30, .25, .102, -.60, 1, 16), (104, .26, .205, .086, -.60, 1, 13)):
                p, e = root(math.radians(al), y); e1 = unit(e*.70+[.10, .85, 0]); s.scroll(p, e1, [0, 0, sg], L, R, w, .105, 'ManeL', nr=unit(np.cross(e1, [0, 0, 1.])), both=True, n=n)
            for al, L, R, w, y, sg in ((50, .13, .125, .056, -.84, 1), (86, .13, .115, .052, -.84, 1)):
                p, e = root(math.radians(al), y); e1 = unit(e*.9+[.05, .5, .1]); s.scroll(p, e1, [0, 0, sg], L, R, w, .06, 'ManeL', nr=unit(np.cross(e1, [0, 0, 1.])), both=True, n=10, turns=1.05)
            p, e = root(0, -.60); s.scroll(p, [0, .9, .35], [0, -.3, 1], .30, .27, .108, .12, 'ManeC', nr=[1, 0, 0], n=15, turns=1.3)
            for d, e1, sg, L, R, w, n in (((.33, .72, .42), (.45, 0, -.6), 1, .10, .21, .096, 12), ((.32, .85, -.36), (.45, 0, -.8), 1, .10, .175, .080, 12)):
                d = unit(d); p = b.march([c+[0, .02, 0]+d*1.7], -d)[0]; g = b.grad(p[None])[0]; e1 = unit(np.array(e1)-(np.array(e1)@g)*g); p = p-e1*L+g*.03; e2 = np.cross(g, e1); e2 = e2 if e2[0] > 0 else -e2
                s.scroll(p-e2*R*.8, e1, e2, L, R, w, .085, 'ManeL', nr=g, both=True, n=n, turns=1.2)
    # ------------------------------------------------------------ vây lưng
    def fins(s):
        b, k = s.b, s.k; u = s.u_of(-.60, 1.24); i = 0; fire = s.el == 'Fire'; s.finu = []
        while u < b.L-.20:
            p, t, d, r = b.at(u); f = u/b.L; sz = np.interp(f, [0, .3, .55, .75, 1], [.62, 1, .86, .55, .40]); base = b.march([p+d*(r+.08)], -d)[0]-d*.035; s.finu.append(u)
            if s.el == 'Ice':       # nhũ băng nhỏ, cao thấp xen kẽ
                h = (.34 if i % 2 == 0 else .22)*sz**.8; V, F, C = s.shard(base-d*.02, d+t*.42, [1, 0, 0], h, .075*sz**.7, .050*sz**.6, k['fin'], (.38, .75), seg=4); s.put(V, F, C, s.one(p+d*r*.8), 'fin'); u += .225*sz*np.interp(f, [.5, .66, .72, 1], [1, 1.4, 1.9, 1.9]); i += 1; continue
            if s.el == 'Storm':       # vây răng cưa
                h = .36*sz; V, F, C = s.bolt([base, base+(d*.5+t*.12)*h, base+(d+t*.42)*h], [1, 0, 0], 1.05*sz, .062*sz**.5, k['fin'], [.36, .60], shape=[(-.13, 0, .13, 0), (-.05, .50, .13, .30), (.03, .48, .23, .36), (.10, 1, .10, 1)], flip=1 if np.cross(unit(d), [1, 0, 0])@t > 0 else -1); s.put(V, F, C, s.one(p+d*r*.8), 'fin'); u += .275*sz*np.interp(f, [.5, .66, .72, 1], [1, 1.4, 1.9, 1.9]); i += 1; continue
            if fire: ctrl = [(0, 0), (.02, .13), (.09, .22), (.20, .29)]; w = .105; n = 5; th = .05; prof = lambda q: np.sin(np.pi*(.30+.70*q))**.75; cuts = [.40, .74]
            else: ctrl = [(0, 0), (.06, .14), (.18, .25), (.36, .31)]; w = .088; n = 5; th = .045; prof = lambda q: np.sqrt(np.clip(1-(1.12*q-.30)**2/.68, 0, 1)); cuts = [.34, .70]
            q = np.linspace(0, 1, n); P = curve([base+t*a*sz+d*h*sz for a, h in ctrl], n); W = w*sz*prof(q); W[-1] = 0 if fire else W[-1]*0
            V, F, C = lock(P, [1, 0, 0], W, th*sz**.5*np.sqrt(np.clip(1-q, 0, 1)), band(k['fin'], cuts, n), 4, 1.); s.put(V, F, C, s.one(p+d*r*.8), 'fin')
            u += (.235 if fire else .245)*sz*np.interp(f, [.5, .66, .72, 1], [1, 1.5, 2.3, 2.3]); i += 1
    # ------------------------------------------------------------ vảy
    def scales(s):
        b, k = s.b, s.k; L, M, D = k['scale']
        def scute(u, ang, sz, c0=L):
            p, t, d, r = b.at(u); o = d*math.cos(ang)+np.array([1, 0, 0])*math.sin(ang); q = b.march([p+o*(r+.12)], -o)[0]; N = b.grad(q[None])[0]; T = unit(t-(t@N)*N); S = np.cross(N, T)
            if b.parts(q[None])[0, 3] < b.parts(q[None])[0, 2]-.10: return
            sh = [(-.62, 0), (-.30, .56), (.16, .64), (.54, .42), (.72, 0), (.54, -.42), (.16, -.64), (-.30, -.56)]; lift = lambda a: -.012+.062*np.clip((a+.6)/1.3, 0, 1)
            R = lambda f, e: b.march([q+N*.3+(T*a+S*c)*f*sz for a, c in sh], -N)+N*np.array([(lift(a)+e) for a, c in sh])[:, None]*(sz/.13)
            rr = b.march([q+N*.3+(T*(a*1.13+.05*(a > 0))+S*c*1.14)*sz for a, c in sh], -N); rows = [R(1., 0.), rr+N*np.where(np.array([a for a, c in sh]) > -.4, .006, -.03)[:, None]]; V, F, C = patch(rows, lambda i, j: D, center=q+(T*.1*sz+N*.040)*(sz/.13)); V, F, C = s.fix(V, F, C, N)
            top = (F == len(V)-1).any(1); a = (V[F].mean(1)-q)@T; C[top] = c0; kf = top | (a > -.25*sz); F, C = F[kf], C[kf]; s.pair(V, F, C, s.one(q), 'scale')
        ua, ub = s.u_of(-.44, 1.04), s.u_of(.98, .60); n = 6
        for row, (a, sz, o) in enumerate(((.44, .165, 0), (.82, .160, .5), (1.18, .140, 0))):
            for i in range(n if row < 2 else n-1): scute(ua+(ub-ua)*(i+o+.1)/(n-.2), a, sz, mix(L, M, row*.5))
        for i, u in enumerate(np.linspace(ub+.12, ub+.72, 4)): scute(u, .66, .115-.016*i, mix(L, M, .5))
    # ------------------------------------------------------------ chóp đuôi
    def tail_tip(s):
        b, k = s.b, s.k; p, t, d, r = b.at(b.L); I5 = 'Tail5'; X = np.array([1, 0, 0.])
        if s.el == 'Ice':       # chùm tinh thể nở như bông hoa sương
            m = k['mane']; p = p-t*.10; ax = unit(t+[0, 0, .25]); sd = np.cross(X, ax); V, F, C = s.shard(p, ax, X, .86, .175, .150, [m[1], m[2], m[3]], (.40, .75)); s.put(V, F, C, I5, 'tailtip')
            for h, n_, L, w, sp, a0 in ((.02, 6, .56, .125, .62, 0.), (.0, 6, .30, .085, 1.15, np.pi/6)):
                for a in a0+np.arange(n_)*2*np.pi/n_: o = sd*math.cos(a)+X*math.sin(a); d_ = unit(ax*math.cos(sp)+o*math.sin(sp)); V, F, C = s.shard(p+ax*(.06+h)+o*.02, d_, unit(ax-(ax@d_)*d_), L, w, w*.62, [m[1], m[2], m[3]] if h else [m[0], m[2]], (.35, .72) if h else (.4,), blunt=0); s.put(V, F, C, I5, 'tailtip')
        elif s.el == 'Storm':       # tia chớp lớn, thêm hai tia con
            m = k['mane']; p = p-t*.10; up = unit(t*.45+[0, 0, .9]); bk = np.cross(X, up); bk = bk if bk[1] > 0 else -bk
            V, F, C = s.bolt([p, p+up*.40+bk*.06, p+up*.80+bk*.10, p+up*1.16+bk*.22], X, 1.25, .16, [m[1], m[2], m[3]], [.34, .72]); s.put(V, F, C, I5, 'tailtip')
            V, F, C = s.bolt([p, p+up*.16+bk*.16, p+up*.30+bk*.44], X, .70, .10, [m[1], m[3]], [.45], shape=[(-.10, 0, .14, 0), (-.14, .46, .06, .36), (0, .50, .20, .40), (.02, 1, .02, 1)], flip=-1); s.put(V, F, C, I5, 'tailtip')
            V, F, C = s.bolt([p+X*.02, p+up*.18+X*.16, p+up*.46+X*.32], -bk, .66, .09, [m[1], m[3]], [.45], shape=[(-.10, 0, .14, 0), (-.14, .46, .06, .36), (0, .50, .20, .40), (.02, 1, .02, 1)]); s.pair(V, F, C, I5, 'tailtip')
        elif s.el == 'Fire':
            up = unit(t*.55+[0, 0, .8]); bk = np.cross(X, up); bk = bk if bk[1] > 0 else -bk; p = p-t*.10
            def fl(ctrl, w, nr, n, cols, cuts, th, off=0.):
                P = curve([p+bk*a+up*c+X*x for x, a, c in ctrl], n); q = np.linspace(0, 1, n); W = w*np.sin(np.pi*(.20+.80*q**.9))**.8; W[-1] = 0; W[0] = min(W[0], .105)
                return lock(P+np.asarray(nr)*off, nr, W, th*np.sqrt(np.clip(1-q, 0, 1)), band(cols, cuts, n), 6, 1.)
            m = k['mane']; V, F, C = fl([(0, 0, 0), (0, .05, .22), (0, .0, .48), (0, -.10, .70), (0, .02, .98)], .235, X, 11, [m[1], m[2], m[2]], [.25, .6], .13); s.put(V, F, C, I5, 'tailtip')
            for sx in (1, -1): V, F, C = fl([(0, 0, .06), (0, .05, .24), (0, .0, .44), (0, -.05, .66)], .145, X*sx, 7, [m[3], m[3]], [.5], .06, .098); s.put(V, F, C, I5, 'tailtip')
            for ctrl, w, n in (([(0, .02, .06), (0, .20, .20), (0, .22, .40), (0, .33, .60)], .11, 7), ([(0, -.02, .05), (0, -.18, .18), (0, -.20, .36), (0, -.32, .52)], .10, 7)): V, F, C = fl(ctrl, w, X, n, [m[1], m[2], m[3]], [.35, .70], .07); s.put(V, F, C, I5, 'tailtip')
            V, F, C = fl([(.02, .10, .02), (.15, .12, .13), (.16, .13, .27), (.25, .15, .42)], .085, [0, 1, 0], 6, [m[1], m[2], m[3]], [.35, .7], .055); s.pair(V, F, C, I5, 'tailtip')
        else:
            p = p-t*.09; dn = -d
            s.scroll(p, t, dn if dn[2] > 0 else d, .20, .275, .112, .10, 'Tail5', nr=X, turns=1.35, n=17, seg=6, tag='tailtip', a='Tail5'); up = dn if dn[2] > 0 else d
            s.scroll(p+t*.02, unit(-up*.75+t*.6), -t*.2-up*0+t, .16, .13, .062, .065, 'Tail5', nr=X, turns=1.1, n=11, tag='tailtip', a='Tail5')
            g = k['bamboo']
            for a, c, L in ((.55, .85, .46), (-.25, 1.0, .40)):       # lá trúc
                e = unit(t*a+up*c); n = 7; q = np.linspace(0, 1, n); P = curve([p, p+e*L*.35+t*.02, p+e*L*.7, p+e*L-t*.06], n); w = .062*np.sin(np.pi*(.12+.88*q))**.9; w[-1] = 0
                for sx in (1, -1): V, F, C = lock(P+np.outer(q*.20*sx, X), unit(X+t*.3*sx), w, .022*(1-.7*q), lambda i: g, 6, 1.); s.put(V, F, C, I5, 'tailtip')
    # ------------------------------------------------------------ dấu hiệu nguyên tố
    def ring(s, c, t, r, w, cols, W, tag='bamboo', seg=10, pair=False):
        """đốt trúc: vòng nổi ôm quanh ống"""
        t = unit(t); A = unit(np.cross(t, [0, .3, 1.]) if abs(t[2]) < .9 else np.cross(t, [0, 1., 0])); B = np.cross(t, A); a = 2*np.pi*np.arange(seg)/seg; D = np.outer(np.cos(a), A)+np.outer(np.sin(a), B)
        P0 = c+D*(r+.25); H = s.b.march(P0, -D); rr = np.minimum(((H-c)*D).sum(1), r*1.35); row = lambda o, h: c+t*o+D*(rr+h)[:, None]
        n = D@LIGHT; tn = np.where(n > .45, 0, np.where(n > -.35, 1, 2)); rows = [row(-w, -.02), row(-w*.62, .026), row(w*.62, .026), row(w, -.02)]
        V, F, C = patch(rows, lambda i, j, at: cols[tn[j]] if i == 1 else cols[2]*.80)
        m = np.cross(V[F[:, 1]]-V[F[:, 0]], V[F[:, 2]]-V[F[:, 0]]); cen = V[F].mean(1)-c; F, C = (F, C) if (m*cen).sum() > 0 else (F[:, ::-1], C[:, ::-1])
        (s.pair(V, F, C, W, tag) if pair else s.put(V, F, C, W(V), tag))
    def studs(s, c, r, w, col):
        """đinh tán trên đai trống"""
        for a in np.radians([-150, -112, -74, -36, 2, 40, 78]):
            D = np.array([math.cos(a), math.sin(a), 0]); H = s.b.march([c+D*(r+.25)], -D)[0]; q = c+D*(min((H-c)@D, r*1.35)+.026); T = np.array([-D[1], D[0], 0]); Z = np.array([0, 0, 1.]); R_ = .040
            V = np.array([q+D*.022]+[q+(T*math.cos(x)+Z*math.sin(x))*R_-D*.012 for x in np.arange(5)*2*np.pi/5+np.pi/2]); F = np.array([(0, 1+i, 1+(i+1) % 5) for i in range(5)]); s.pair(*s.fix(V, F, np.broadcast_to(col, (5, 3, 3)), D), s.weights, 'mark')
    def swirl(s, p, n, R, w, turns, a0, W, m):
        """xoáy mây chạm nổi, ôm theo mặt da"""
        t = np.linspace(0, 1, m); ph = a0+t*turns*np.pi; r = R*(1-.86*t); n = unit(n); U = unit(np.cross([0, 0, 1.], n)); Vv = np.cross(n, U)
        P = s.b.march(p+n*.4+np.outer(r*np.cos(ph), U)+np.outer(r*np.sin(ph), Vv), -n)+n*.008; w = w*np.interp(t, [0, .3, .85, 1], [.25, 1, 1, .7])
        V, F, C = loft(P, n, w, .016+0*t, lambda i, a: s.k['mane'][3][0] if math.sin(a) > .5 else s.k['mane'][1][1], 4, 1.); s.pair(V, F, C, W, 'mark')
    def marks(s):
        b, k = s.b, s.k; hp = np.array([.68, .50, .66]); hn = unit([.95, .02, .28])
        def dots(L):
            for p, r, c_ in L: g = b.grad(np.array([p]))[0]; q = b.snap([p])[0]; s.decal(q, g, r, r*1.15, [(0, 1, c_)], 6, s.weights, off=.009)
        if s.el == 'Ice':       # bông tuyết sáu cánh trong vòng tròn trống đồng
            w_, l_ = rgb('#FFFFFF'), rgb('#A99BF0'); star = lambda th: np.where(np.arange(len(th)) % 2 == 0, 1., .36)
            s.decal(hp, hn, .175, .175, [(0, 1, w_)], 12, s.weights, shape=star, off=.016, rot=np.pi/6); s.decal(hp, hn, .175, .175, [(0, .20, l_), (1.10, 1.24, w_)], 18, s.weights, off=.020)
            U = unit(np.cross([0, 0, 1.], hn)); Vv = np.cross(hn, U)
            for a in np.arange(6)*np.pi/3: o = U*math.cos(a)+Vv*math.sin(a); s.decal(hp+o*.122, hn, .034, .019, [(0, 1, l_ if 0 else w_)], 4, s.weights, rot=a, off=.018)
            dots((((.60, -1.25, 1.82), .020, w_), ((.64, -1.17, 1.75), .015, w_), ((.60, .16, .80), .022, w_), ((.58, .10, .70), .015, w_), ((.63, .27, .92), .014, w_)))
        elif s.el == 'Storm':       # mặt trống hội: tâm, vành răng cưa, vòng ngoài; đai trống ở chân
            y, c_, v, li = rgb('#FFD640'), rgb('#FFF6B8'), rgb('#4A2F98'), rgb('#C8F04A'); saw = lambda th: np.where(np.arange(len(th)) % 2 == 0, 1., .74)
            s.decal(hp, hn, .175, .175, [(0, 1.0, y)], 24, s.weights, shape=saw, off=.015); s.decal(hp, hn, .175, .175, [(0, .56, v)], 14, s.weights, off=.021); s.decal(hp, hn, .175, .175, [(1.12, 1.27, y)], 20, s.weights, off=.016)
            bz = [(-.10, .44), (.20, .44), (.04, .10), (.24, .10), (-.14, -.46), (-.02, -.06), (-.24, -.06)]; U = unit(np.cross([0, 0, 1.], hn)); Vv = np.cross(hn, U); V = b.march(hp+hn*.4+np.array([U*x*.175+Vv*z*.175 for x, z in bz]), -hn)+hn*.028; F = np.array([(0, 6, 5), (0, 5, 2), (0, 2, 1), (5, 4, 3), (5, 3, 2)]); C = np.repeat(np.repeat(c_[None, None], 3, 1), 5, 0); s.pair(*s.fix(V, F, C, hn), s.weights, 'mark')
            for q, r in ((np.array([.395, -.44, .33]), .20), (np.array([.45, .57, .32]), .215)):
                s.ring(q, [0, 0, 1], r, .125, k['drum'], s.weights, pair=True, tag='band', seg=11); s.studs(q, r, .125, li)
            dots((((.60, -1.25, 1.82), .020, y), ((.64, -1.17, 1.75), .015, y), ((.50, -.52, 1.08), .026, y), ((.48, -.62, 1.00), .018, y), ((.60, .16, .80), .022, y)))
        elif s.el == 'Fire':
            y, o = rgb('#FFE27A'), rgb('#C9302C')       # mặt trời Đông Sơn trên hông sau
            n = 10; star = lambda th: np.where(np.arange(len(th)) % 2 == 0, 1., .42)
            s.decal(hp, hn, .175, .175, [(0, 1, y)], 2*n, s.weights, shape=star, off=.016); s.decal(hp, hn, .175, .175, [(0, .22, o), (1.10, 1.24, y)], 20, s.weights, off=.020)
            for p, n_, r in (((.60, -1.25, 1.82), None, .020), ((.64, -1.17, 1.75), None, .015), ((.50, -.52, 1.08), None, .026), ((.48, -.62, 1.00), None, .018), ((.52, -.42, .98), None, .015), ((.60, .16, .80), None, .022), ((.58, .10, .70), None, .015)):
                g = b.grad(np.array([p]))[0]; q = b.snap([p])[0]; s.decal(q, g, r, r*1.25, [(0, 1, rgb('#FFD25A') if q[2] < 1.5 else rgb('#D93A2B'))], 5, lambda V: s.weights(V), off=.009)
        else:
            s.swirl(hp, hn, .165, .030, 2.3, np.pi*.5, s.weights, 14)
            for f in (.14, .42, .70):
                u = s.ut[0]+.05+(b.L-s.ut[0])*f; p, tt, d, r = b.at(u); s.ring(p, tt, r, .045+.12*r, k['bamboo'], s.weights)
            s.ring(np.array([.395, -.44, .33]), [0, 0, 1], .20, .062, k['bamboo'], s.weights, pair=True); s.ring(np.array([.45, .57, .32]), [0, 0, 1], .215, .062, k['bamboo'], s.weights, pair=True)

if __name__ == '__main__':
    import dragon_blend; dragon_blend.main(sys.argv[1:])
