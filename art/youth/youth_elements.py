"""Phần riêng của từng nguyên tố: bờm, mào, sừng, râu, vây, đuôi, hoa văn. Mỗi lớp nối tiếp mô típ của rồng bé cùng hệ."""
import math
import numpy as np
from build_youth import *
X = np.array([1, 0, 0.])

class Fire(Base):
    FIN = dict(size=1, n=5, ctrl=[(0, 0), (.04, .22), (.16, .40), (.36, .56)], w=.20, th=.075, prof=lambda q: np.sin(np.pi*(.30+.70*q))**.75, cuts=[.40, .74], step=.40)
    def flame(s, p, e, b, L, w, th, nr, n=9, up=0., cols=None, cuts=(.15, .40, .70), tag='mane', W=None, pair=True, wav=1.):
        """lọn lửa: phình ở gốc, uốn chữ S rồi vuốt nhọn. e = hướng tỏa ra, b = hướng trôi về sau"""
        z = np.array([0, 0, 1.]); c = [p, p+(e*.21+b*.16)*L, p+(e*(.33+.06*wav)+b*.42)*L, p+(e*(.32-.05*wav)+b*.74)*L+z*up*.35*L, p+(e*(.40+.16*wav)+b*1.04)*L+z*up*L]
        P = curve(c, n); q = np.linspace(0, 1, n); wd = w*np.interp(q, [0, .14, .32, .56, .80, 1], [.62, 1.05, 1.12, .84, .44, 0]); wd[-1] = 0; T = th*np.interp(q, [0, .2, .5, .8, 1], [.8, 1, .85, .5, 0]); T[-1] = 0; k = s.k['mane']
        V, F, C = lock(P, nr, wd, T, band(cols or k, cuts, n), 4, 1.); (s.pair if pair else s.put)(V, F, C, W, tag)
    def head_bits(s):
        k, b = s.k, s.b; s.horn('antler'); s.ear(); s.nose(); s.whisker([(0, 0, 0), (.08, .05, .02), (.19, .20, -.02), (.35, .46, -.13), (.54, .80, -.20), (.76, 1.14, -.10), (1.0, 1.46, .10)])
        s.brow([(.17, -.62, .40), (.27, -.52, .47), (.38, -.38, .50), (.50, -.16, .54)], [k['mane'][1], k['mane'][2]], .085)
        # mào lửa thời Lý giữa trán: ngọn chữ S, hai ngọn con
        c0 = b.march([hp(0, -1.4, .62)], unit([0, .75, -.30]))[0]; m = k['mane'][1:]
        def cr(ct, wd, th, n, nr, pair=False):
            P = curve([c0+HS*np.array(c) for c in ct], n); t = np.linspace(0, 1, n); w = wd*np.sin(np.pi*(.05+.95*t**.95))**.9; w[-1] = 0; T = th*np.sin(np.pi*(.10+.90*t**.8))**.8; T[-1] = 0; V, F, C = lock(P, nr, w, T, band(m, [.36, .70], n), 6, 1.); (s.pair if pair else s.put)(V, F, C, s.flow('Head', 'ManeC1', 'ManeC1', c0, .9, (.3, 1.3), (2, 3)), 'crest')
        cr([(0, -.02, -.10), (0, -.08, .08), (0, -.03, .28), (0, .13, .44), (0, .16, .62), (0, .03, .84)], .115, .095, 9, X); cr([(.04, .02, -.05), (.10, .0, .10), (.12, .08, .26), (.21, .16, .46)], .066, .055, 6, [.45, -.9, .2], True)
        # chòm râu lửa dưới cằm
        p = hp(0, -.86, -.43); s.flame(p, np.array([0, .25, -1.]), np.array([0, .9, -.35]), .60, .085, .06, X, 6, cols=m, cuts=(.3, .7), tag='beard', W='Jaw', pair=False)
        q = hp(.17, -.52, -.40); s.flame(q, np.array([.35, .1, -.8]), np.array([.05, .9, -.25]), .42, .075, .05, [1, 0, -.3], 5, cols=m, cuts=(.3, .7), tag='beard', W='Jaw')
    def mane(s):
        b = s.b; c = hp(0, .02, .06)
        def root(al, y, dep=.10): e = np.array([math.sin(al), 0, math.cos(al)]); o = np.array([0, y*HS, 0]); return b.march([c+o+e*1.8], -e)[0]-e*dep, e
        bk = np.array([0, 1., 0])
        # lớp ngoài: bốn lọn mỗi bên + lọn giữa, dài dần lên trên
        for al, y, L, w, up in ((24, .28, 1.75, .235, .30), (52, .24, 1.62, .235, .16), (80, .20, 1.42, .225, .02), (106, .14, 1.16, .205, -.10), (130, .06, .88, .17, -.18)):
            a = math.radians(al); p, e = root(a, y); s.flame(p, e, bk, L, w, .13, e, 9, up, W=s.flow('Head', 'ManeL1', 'ManeL2', p, L*1.15), wav=1 if al % 4 else .4)
        for al, y, L, w, up in ((38, .02, .98, .18, .24), (68, -.02, .92, .175, .06), (98, -.06, .78, .16, -.08)):      # lớp trong ngắn, sáng hơn
            a = math.radians(al); p, e = root(a, y); s.flame(p, e, bk, L, w, .10, e, 7, up, cols=s.k['mane'][1:], cuts=(.34, .68), W=s.flow('Head', 'ManeL1', 'ManeL2', p, L*1.2))
        for ax, az, L, w, up in ((.42, .30, 1.45, .22, .12), (.40, -.22, 1.10, .20, -.10)):      # sau gáy
            d = unit([ax, .85, az]); p = b.march([c+d*1.9], -d)[0]-d*.10; s.flame(p, unit([ax, .1, az]), bk, L, w, .13, unit([ax, .15, az]), 8, up, W=s.flow('Head', 'ManeL1', 'ManeL2', p, L*1.15))
        p, e = root(0, .30); s.flame(p, e, bk, 1.95, .25, .16, X, 10, .34, W=s.flow('Head', 'ManeC1', 'ManeC2', p, 2.2), pair=False)
        p, e = root(0, .08); s.flame(p, e, bk, 1.15, .18, .12, X, 7, .34, cols=s.k['mane'][1:], cuts=(.34, .68), W=s.flow('Head', 'ManeC1', 'ManeC2', p, 1.5), pair=False)
        # bờm gáy dọc cổ
        for u, L, w in ((s.U['Neck2']*.52, 1.45, .22), (s.U['Neck2']*1.02, 1.20, .20)):
            for sx, l2 in ((0, L), (1, L*.86)):
                p, t, d, r = b.at(u); o = unit(d+X*sx*.95); q = b.march([p+o*(r+.5)], -o)[0]-o*.10; s.flame(q, o, unit(t+[0, .5, .15]), l2, w, .12, o if sx else X, 8, .02, W=s.flow(s.one(p+d*r*.7), 'ManeN1', 'ManeN2', q, L*1.15), pair=bool(sx))
    def tail_tip(s):
        b, k = s.b, s.k; p, t, d, r = b.at(b.L); m = k['mane']; up = unit(t*.7+[0, 0, .6]); bk = np.cross(X, up); bk = bk if bk[1] > 0 else -bk; p = p-t*.14
        W = lambda V: (lambda a: eye_bn('Tail6')*(1-a)+eye_bn('TailTip')*a)(sstep(-.05, .45, (V-p)@up)[:, None])
        def fl(ct, w, nr, n, cols, cuts, th, off=0., pair=False):
            P = curve([p+bk*a+up*c+X*x for x, a, c in ct], n); q = np.linspace(0, 1, n); wd = w*np.sin(np.pi*(.18+.82*q**.9))**.8; wd[-1] = 0; V, F, C = lock(P+np.asarray(nr, float)*off, nr, wd, th*np.sqrt(np.clip(1-q, 0, 1)), band(cols, cuts, n), 6, 1.); (s.pair if pair else s.put)(V, F, C, W, 'tailtip')
        fl([(0, 0, 0), (0, .10, .40), (0, .02, .86), (0, -.16, 1.26), (0, .06, 1.80)], .40, X, 10, [m[0], m[1], m[2], m[2]], [.12, .30, .6], .17)
        fl([(.0, .02, .16), (0, .10, .46), (0, .03, .84), (0, -.10, 1.24)], .23, X, 7, [m[3], m[3]], [.5], .07, .125, True)
        fl([(0, .04, .10), (0, .36, .36), (0, .42, .74), (0, .66, 1.14)], .20, X, 7, [m[1], m[2], m[3]], [.35, .70], .11); fl([(0, -.03, .08), (0, -.32, .32), (0, -.38, .64), (0, -.62, .98)], .18, X, 7, [m[1], m[2], m[3]], [.35, .70], .10)
        fl([(.05, .06, .02), (.26, .14, .24), (.30, .16, .50), (.48, .24, .80)], .15, bk, 6, [m[1], m[2], m[3]], [.35, .7], .09, 0, True)
    def marks(s):
        b, k = s.b, s.k; y, o = rgb('#FFE27A'), rgb('#C9302C'); h = np.array([1.2, 1.28, 2.28]); hn = unit([1, .02, .16]); n = 10
        s.star(h, hn, .27, n, y); s.decal(h, hn, .27, .27, [(0, .22, o)], 8, s.weights, off=.036); s.decal(h, hn, .27, .27, [(1.10, 1.24, y)], 18, s.weights, off=.022)
        for p, r in (((.9, -1.52, 2.02), .045), ((.9, -1.64, 1.84), .030), ((.9, -1.38, 1.84), .026), ((.7, -3.46, 5.04), .032), ((.7, -3.34, 4.92), .024)):
            q = b.snap([p])[0]; g = b.grad(q[None])[0]; s.decal(q, g, r, r*1.3, [(0, 1, rgb('#FFD25A') if q[2] < 4 else rgb('#D93A2B'))], 5, s.weights, off=.014)
        # lửa ở khuỷu và gót chân (mô típ rồng Lý Trần)
        for (p, e, bk, L) in ((np.array([.84, -.78, 1.52]), np.array([.35, .3, .35]), np.array([.05, .75, .55]), .72), (np.array([.82, 1.80, .90]), np.array([.2, .4, .3]), np.array([.05, .65, .70]), .66)):
            z = np.array([0, 0, 1.]); y1 = np.array([.12, 1, 0])
            for e2, l2, w in ((0, 1., .125), (1, .66, .10)):
                P = curve([p-[.06, .06, .05+.12*e2], p+(y1*.24+z*(.05-.15*e2))*l2*L, p+(y1*(.42+.1*e2)+z*(.32-.2*e2))*l2*L, p+(y1*(.46+.25*e2)+z*(.62-.25*e2))*l2*L, p+(y1*(.78+.4*e2)+z*(.98-.3*e2))*l2*L], 7); q = np.linspace(0, 1, 7); wd = w*np.interp(q, [0, .2, .45, .75, 1], [.8, 1.15, 1, .55, 0]); th = .075*np.interp(q, [0, .3, 1], [1, 1, 0])
                V, F, C = lock(P, X, wd, th, band(k['mane'][1:], (.34, .68), 7), 4, 1.); s.pair(V, F, C, s.one(p), 'tuft')

class Kit(Base):
    """khối dùng chung cho Gió, Băng, Sét: mây cuộn, tinh thể, tia chớp"""
    def scroll(s, p0, e1, e2, L, R, w, th, W, nr=None, turns=1.25, n=13, tag='mane', pair=True, cols=None, cuts=(.10, .30, .70), sag=0.):
        """dải mây: cuống dài trôi theo e1 rồi cuộn tròn về phía e2"""
        e1 = unit(e1); e2 = np.asarray(e2, float); e2 = unit(e2-(e2@e1)*e1); nr = np.cross(e1, e2) if nr is None else np.asarray(nr, float); cols = cols or s.k['mane']
        ph = np.linspace(-np.pi/2, -np.pi/2+turns*2*np.pi, 60); f = np.linspace(0, 1, 60); r = R*(1-.80*f**.85); sp = np.c_[L+r*np.cos(ph), R+r*np.sin(ph)]; q0 = np.linspace(0, 1, 10); st = np.c_[L*.97*q0, -sag*np.sin(np.pi*q0)+R*.12*np.sin(2*np.pi*q0)]
        q = np.r_[st, sp]; l = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]; g = np.linspace(0, 1, n)**.86*l[-1]; q = np.stack([np.interp(g, l, q[:, i]) for i in (0, 1)], 1); t = np.linspace(0, 1, n); P = p0+np.outer(q[:, 0], e1)+np.outer(q[:, 1], e2)
        wd = w*np.interp(t, [0, .25, .55, .85, 1], [.70, 1.10, 1., .74, .50]); T = th*np.interp(t, [0, .3, .8, 1], [.8, 1, 1.05, .8]); V, F, C = loft(P, nr, wd, T, IJ(4), 4, 1.); bd = band(cols, cuts, n); i = np.round(C[:, 0, 0]).astype(int); j = np.round(C[:, 0, 1]).astype(int); C = np.array([bd(a)[(0, 1, 1, 0)[b % 4]] for a, b in zip(i, j)]); (s.pair if pair else s.put)(V, F, C, W, tag)
    def shard(s, p, d, nr, L, w, th, cols, W, cuts=(.42, .80), blunt=0, seg=5, tag='mane', pair=True):
        """tinh thể băng / cánh sương: đáy thon, vai rộng, chóp từ tròn tới nhọn"""
        d = unit(d); t = np.array([0, .34, .68, .88, 1.]) if blunt else np.array([0, .36, .70, 1.]); f = np.array([.58, .95, .92, .55, 0]) if blunt else np.array([.60, 1., .74, 0]); V, F, C = loft(p+np.outer(t*L, d), nr, f*w, f*th, IJ(seg), seg, 1.)
        (s.pair if pair else s.put)(V, F, cel(V, F, C, lambda i: cols[int(np.searchsorted(cuts, (t[i]+t[i+1])/2))]), W, tag)
    BOLT = [(-.14, 0, .16, 0), (-.21, .36, .04, .29), (-.03, .41, .21, .32), (-.18, .71, .02, .62), (-.03, .75, .15, .65), (-.10, 1, -.10, 1)]
    def bolt(s, ctrl, nr, w, th, cols, cuts, W, shape=None, flip=1, tag='mane', pair=True):
        """tia chớp phồng: mỗi vòng là cặp điểm trái/phải lệch nhau nên hai mép gấp khúc sắc"""
        sh = shape or s.BOLT; c = curve(ctrl, 40); Ln = np.linspace(0, 1, 40); f = lambda y: np.array([np.interp(y, Ln, c[:, i]) for i in range(3)]); nr = unit(nr); V = []
        for i, (lx, ly, rx, ry) in enumerate(sh):
            T = lambda y: unit(f(min(y+.05, 1))-f(max(y-.05, 0))); g = lambda x, y: f(y)+unit(np.cross(T(y), nr))*x*w*flip; a, b_ = g(lx, ly), g(rx, ry); h = th*(1-.9*(ly+ry)/2) if i < len(sh)-1 else 0; mid = (a+b_)/2; V += [a, mid+nr*h, b_, mid-nr*h]
        V = np.array(V); F = []; C = []
        for i in range(len(sh)-1):
            for j in range(4): q = (j+1) % 4; F += [(i*4+j, i*4+q, i*4+4+q), (i*4+j, i*4+4+q, i*4+4+j)]; C += [np.full((3, 3), (i, j, 0.))]*2
        V, F, C = weld(V, np.array(F), np.array(C, float)); c0 = V.mean(0)
        if np.einsum('ij,ij->i', V[F[:, 0]]-c0, np.cross(V[F[:, 1]]-c0, V[F[:, 2]]-c0)).sum() < 0: F = F[:, ::-1]; C = C[:, ::-1]
        y = [(a[1]+a[3]+b_[1]+b_[3])/4 for a, b_ in zip(sh[:-1], sh[1:])]; (s.pair if pair else s.put)(V, F, cel(V, F, C, lambda i: cols[int(np.searchsorted(cuts, y[i]))]), W, tag)
    def swirl(s, p, n, R, w, turns, a0, W, m, c0, c1):
        """xoáy mây chạm nổi, ôm theo mặt da"""
        t = np.linspace(0, 1, m); ph = a0+t*turns*np.pi; r = R*(1-.86*t); n = unit(n); U = unit(np.cross([0, 0, 1.], n)); Vv = np.cross(n, U); P = s.b.march(p+n*.6+np.outer(r*np.cos(ph), U)+np.outer(r*np.sin(ph), Vv), -n)+n*.012; w = w*np.interp(t, [0, .3, .85, 1], [.25, 1, 1, .7])
        V, F, C = loft(P, n, w, .024+0*t, lambda i, a: c0 if math.sin(a) > .5 else c1, 4, 1.); s.pair(V, F, C, W, 'mark')
    def root(s, al, y, dep=.10, c=(0, .02, .06)):
        """gốc lọn bờm trên sọ ở góc al (độ, 0 = đỉnh đầu)"""
        a = math.radians(al); e = np.array([math.sin(a), 0, math.cos(a)]); return s.b.march([hp(*c)+[0, y*HS, 0]+e*1.8], -e)[0]-e*dep, e
    def nape(s, x, z, dep=.10):
        d = unit([x, .85, z]); return s.b.march([hp(0, .02, .06)+d*1.9], -d)[0]-d*dep, d
    def neck(s, f, a, dep=.08):
        """điểm trên cổ: f = hệ số vị trí khớp Neck2, a = góc quanh cổ (0 = sống lưng)"""
        p, t, d, r = s.b.at(s.U['Neck2']*f); o = unit(d*math.cos(a)+X*math.sin(a)); return s.b.march([p+o*(r+.5)], -o)[0]-o*dep, o, t, s.one(p+d*r*.6)
    def mw(s, p, L, side=True): return s.flow('Head', 'ManeL1' if side else 'ManeC1', 'ManeL2' if side else 'ManeC2', p, L*1.15)
    def nw(s, p, L, base): return s.flow(base, 'ManeN1', 'ManeN2', p, L*1.15)
    def dots(s, L):
        for p, r, c in L: q = s.b.snap([p])[0]; g = s.b.grad(q[None])[0]; s.decal(q, g, r, r*1.15, [(0, 1, c)], 5, s.weights, off=.014)
    HIP, HN = np.array([1.2, 1.28, 2.28]), unit([1, .02, .16])
    def limb(s):
        """bốn vòng ở chân: (tâm, trục, bán kính)"""
        return [(np.array([.765, -1.32, .86]), unit([0, -.52, -.84]), .24), (np.array([.80, 1.52, 1.0]), unit([0, .70, -.70]), .24)]
bk, up = np.array([0, 1., 0]), np.array([0, 0, 1.])

class Wind(Kit):
    FIN = dict(size=1, n=5, ctrl=[(0, 0), (.10, .22), (.30, .40), (.64, .47)], w=.155, th=.07, prof=lambda q: np.sqrt(np.clip(1-(1.12*q-.30)**2/.68, 0, 1)), cuts=[.34, .70], step=.50)
    def head_bits(s):
        k, b = s.k, s.b; s.horn('antler'); s.ear(((.18, .10, .0), (.38, .26, -.12), (.52, .46, -.32))); s.nose()
        s.whisker([(0, 0, 0), (.08, .05, .02), (.20, .20, -.01), (.40, .46, -.12), (.62, .80, -.18), (.86, 1.14, -.07), (.94, 1.38, .14), (.86, 1.26, .28), (.82, 1.10, .17)], 12, prof=([0, .1, .6, .93, 1], [1, .92, .70, .55, .30]))
        s.brow([(.19, -.60, .42), (.28, -.50, .48), (.38, -.36, .50), (.47, -.18, .50)], [k['mane'][0], k['mane'][0]], .078)
        c0 = b.march([hp(0, -1.4, .62)], unit([0, .75, -.30]))[0]; s.scroll(c0+[-.04, .10, -.02], [-.12, -.10, 1], [.55, .84, .10], .24, .22, .095, .085, s.flow('Head', 'ManeC1', 'ManeC1', c0, .9, (.3, 1.3), (2, 3)), tag='crest', n=12, pair=False)      # lọn mây trước trán
        s.swirl(hp(.13, -.62, .33), [.12, -.80, .58], .13, .036, 2.0, math.pi*1.02, 'Head', 9, k['mane'][3][0], k['mane'][1][1])
        s.scroll(hp(0, -.80, -.42), [0, .55, -.75], [0, .8, .5], .26, .12, .062, .055, 'Jaw', nr=X, tag='beard', n=9, pair=False); s.scroll(hp(.17, -.50, -.40), [.35, .5, -.75], [.1, .9, .4], .16, .10, .05, .045, 'Jaw', tag='beard', n=7)
    def mane(s):
        for al, L, R, w, y, sg, n in ((26, 1.42, .30, .155, .28, 1, 12), (56, 1.30, .30, .155, .24, 1, 11), (86, 1.10, .27, .140, .20, 1, 11), (118, .84, .23, .120, .12, 1, 10)):
            p, e = s.root(al, y); e1 = unit(bk+e*.26+up*(.10 if al < 60 else -.08)); s.scroll(p, e1, e*.55+up*sg, L, R, w, .13, s.mw(p, L+2*R), n=n, sag=.10)
        for al, L, R, w, y in ((58, .56, .19, .10, .0),): p, e = s.root(al, y); s.scroll(p, unit(bk+e*.75), e*.4+up, L, R, w, .085, s.mw(p, L+2*R), n=9, turns=1.05, cols=s.k['mane'][1:], cuts=(.3, .7))
        p, e = s.root(0, .30); s.scroll(p, unit(bk+up*.34), up, 1.55, .36, .165, .15, s.mw(p, 2.2, False), nr=X, n=14, pair=False, sag=.12)
        for x, z, L, R in ((.42, .28, 1.12, .25), (.40, -.24, .84, .22)): p, d = s.nape(x, z); s.scroll(p, unit(bk+d*.4), up*(1 if z > 0 else -1)+d*[.4, 0, 0], L, R, .125, .12, s.mw(p, L+2*R), n=9)
        for f, a, L, R in ((.56, 0, 1.0, .27), (1.0, 0, .80, .24), (.62, 1.0, .78, .22), (1.04, 1.0, .60, .19)): p, o, t, W = s.neck(f, a); s.scroll(p, unit(t+o*.55+bk*.4), o+up*.3, L, R, .125, .115, s.nw(p, L+2*R, W), nr=X if a == 0 else None, n=9, pair=a > 0)
    def tail_tip(s):
        b, k = s.b, s.k; p, t, d, r = b.at(b.L); p = p-t*.12; u = unit(t*.7+[0, 0, .6]); f = np.cross(X, u); f = f if f[1] > 0 else -f; W = lambda V: (lambda a: eye_bn('Tail6')*(1-a)+eye_bn('TailTip')*a)(sstep(-.05, .45, (V-p)@u)[:, None])
        s.scroll(p, u, -f, .52, .40, .175, .15, W, nr=X, turns=1.3, n=14, tag='tailtip', pair=False); s.scroll(p+t*.05, unit(f+u*.7), u, .26, .19, .09, .09, W, nr=X, turns=1.1, n=10, tag='tailtip', pair=False)
        for a, c, L, sp in ((.35, 1.0, 1.15, .10), (.75, .75, 1.0, .34), (1.05, .35, .82, .22), (-.15, 1.05, .95, .30)):       # chùm lá trúc
            e = unit(f*a+u*c); n = 5; q = np.linspace(0, 1, n); w = .125*np.interp(q, [0, .25, .5, .8, 1], [.35, .95, 1, .5, 0]); P = p+np.outer(q*L, e)+np.outer(sp*L*q, X)+np.outer(-.22*q**2.2*L, u)*.6+u*.06; V, F, C = lock(P, unit(X+f*.25), w, .035*(1-.8*q), lambda i: k['bamboo'], 4, 1.); s.pair(V, F, C, W, 'tailtip')
    def marks(s):
        b, k = s.b, s.k; s.swirl(s.HIP, s.HN, .27, .046, 2.3, np.pi*.5, s.weights, 11, k['mane'][3][0], k['mane'][1][1])
        for f in (.20, .46, .70, .90): u = s.U['Spine5']+(b.L-s.U['Spine5'])*f; p, t, d, r = b.at(u); s.ring(p, t, r, .05+.13*r, k['bamboo'], s.weights, seg=8)
        for c, t, r in s.limb(): s.ring(c, t, r, .075, k['bamboo'], s.weights, seg=7, pair=True)
        for p, W in ((np.array([.84, -.86, 1.50]), None), (np.array([.82, 1.80, .92]), None)): s.scroll(p-[.04, .08, .02], unit([.12, .8, .5]), up, .28, .15, .075, .065, s.one(p), nr=X, turns=1.05, n=7, tag='tuft')

class Ice(Kit):
    def head_bits(s):
        k, b = s.k, s.b; s.horn('crystal'); s.ear(((.16, .10, -.06), (.30, .22, -.22), (.38, .34, -.44)), wid=.165); s.nose()
        s.whisker([(0, 0, 0), (.07, .05, .0), (.18, .20, -.09), (.32, .44, -.27), (.48, .74, -.42), (.66, 1.06, -.46), (.84, 1.36, -.34)], 13, prof=([0, .1, .6, .80, .90, .97, 1], [1, .9, .6, .5, 1.3, 1.1, .08]))
        s.brow([(.20, -.60, .43), (.28, -.51, .48), (.36, -.40, .50), (.44, -.26, .49)], [k['mane'][0], k['mane'][0]], .070, True)
        c0 = b.march([hp(0, -1.4, .62)], unit([0, .75, -.30]))[0]; W = s.flow('Head', 'ManeC1', 'ManeC1', c0, .9, (.3, 1.3), (2, 3))      # mào ba giọt băng
        s.shard(c0+[0, .05, -.10], [0, .08, 1], [0, -1, .1], .86, .135, .10, k['mane'][1:], W, tag='crest', pair=False); s.shard(c0+[.08, .06, -.08], [.40, .12, .9], unit([.5, -1, .1]), .58, .10, .075, k['mane'][1:], W, tag='crest')
        m = k['mane'][1:]
        for x, y, L in ((0, -.84, .52), (.15, -.60, .40), (.20, -.34, .32)): s.shard(hp(x, y, -.40), [x*.8, .35, -1], [0, -1, -.3], L, .085, .065, m, 'Jaw', seg=4, tag='beard', pair=x > 0)      # nhũ băng dưới cằm
    def mane(s):
        pal = s.k['mane']
        for al, L, w, y, dn, bl in ((22, 1.42, .235, .30, .42, 1), (48, 1.34, .235, .26, .28, 1), (74, 1.20, .225, .22, .06, 1), (100, 1.06, .20, .16, -.28, 0), (126, .92, .165, .08, -.75, 0)):      # cánh băng lớn, dưới má rủ như thạch nhũ
            p, e = s.root(al, y); d = unit(bk+e*.55+up*dn); s.shard(p, d, unit(e-(e@d)*d+up*.1), L, w, .115, pal, s.mw(p, L), (.22, .55, .84), bl)
        for al, L, w, y in ((35, .84, .155, .04), (61, .80, .150, .0), (87, .72, .145, -.04), (113, .60, .125, -.08)): p, e = s.root(al, y); d = unit(e*.9+bk*.72); s.shard(p, d, unit(bk-(bk@d)*d), L, w, .08, [pal[1], pal[3]], s.mw(p, L), (.45,))
        p, e = s.root(0, .30); d = unit(bk+up*.62); s.shard(p, d, X, 1.62, .20, .17, pal, s.mw(p, 1.62, False), (.22, .55, .84), 1, pair=False); p, e = s.root(0, .06); s.shard(p, unit(bk*.8+up), X, .92, .14, .12, [pal[1], pal[3]], s.mw(p, 1.2, False), (.45,), pair=False)
        for x, z, L, w in ((.44, .32, 1.16, .21), (.46, -.02, 1.04, .20), (.38, -.36, .86, .175)): p, d = s.nape(x, z); d2 = unit(bk+d*.5+up*(z*.9)); s.shard(p, d2, unit(d-(d@d2)*d2), L, w, .11, pal, s.mw(p, L), (.22, .52, .82), 1)
        for f, a, L, w in ((.50, 0, 1.02, .19), (.86, 0, .90, .18), (1.22, 0, .74, .16), (.60, .85, .84, .165), (.98, .85, .72, .155), (1.32, .80, .58, .14)): p, o, t, W = s.neck(f, a); d = unit(t*.8+o*.62+bk*.4); s.shard(p, d, unit(o-(o@d)*d) if a else X, L, w, .10, pal, s.nw(p, L, W), (.22, .55, .84), pair=a > 0)
        fl = [tri('#FFFFFF', '#F0F4FF', '#BCC8F0')]       # khăn sương bông quanh cổ như hồi bé
        for f, n0, L in ((1.10, 0, .46), (1.42, .5, .50)):
            for i in range(5):
                a = math.pi-(i+n0)*.42
                if a > math.pi+.01: continue
                p, o, t, W = s.neck(f, a, .05); g = s.b.grad(p[None])[0]; d = unit(t+g*.80); W = s.one(p*[0 if i+n0 == 0 else 1, 1, 1]); v = i % 2; s.shard(p-d*.06+g*.05*v, d, unit(g-(g@d)*d), L*(1+.10*v), .205, .10, [fl[0] if v else tri('#F4F7FF', '#DCE6FF', '#B4C2EE')], W, (), 1, 4, 'collar', pair=i+n0 > 0)
    def fins(s):
        b, k = s.b, s.k; u = s.u_of(-2.02, 3.14); ua, ub = s.u_of(s.SEAT[0], 2.65), s.u_of(s.SEAT[1], 2.62); i = 0
        while u < b.L-.25:
            p, t, d, r = b.at(u); sz = np.interp(u, [0, ua-.3, ub, ub+.9, b.L*.70, b.L], [.80, .74, .70, 1.12, .92, .55])
            if not (ua-.14 < u < ub+.10): base = b.march([p+d*(r+.1)], -d)[0]-d*.06; h = (.74 if i % 2 == 0 else .46)*sz; s.shard(base, d+t*.55, X, h, .150*sz**.8, .085*sz**.6, k['fin'], s.one(p+d*r*.8), (.36, .72), 0, 4, 'fin', False); i += 1
            u += (1 if u > ub else 1.3)*.30*sz*np.interp(u/b.L, [.6, 1], [1, 1.6])
    def tail_tip(s):
        b, k = s.b, s.k; m = k['mane']; p, t, d, r = b.at(b.L); p = p-t*.12; ax = unit(t*.8+[0, 0, .5]); sd = np.cross(X, ax); W = lambda V: (lambda a: eye_bn('Tail6')*(1-a)+eye_bn('TailTip')*a)(sstep(-.05, .45, (V-p)@ax)[:, None])
        s.shard(p, ax, X, 1.55, .27, .23, [m[1], m[2], m[3]], W, (.36, .72), 0, 6, 'tailtip', False)      # bông hoa sương sáu cánh
        for n_, L, w, sp, a0, c, h in ((6, 1.08, .20, .66, 0., [m[1], m[2], m[3]], .08), (6, .60, .135, 1.18, np.pi/6, [m[0], m[2], m[2]], .03)):
            for a in a0+np.arange(n_)*2*np.pi/n_: o = sd*math.cos(a)+X*math.sin(a); d_ = unit(ax*math.cos(sp)+o*math.sin(sp)); s.shard(p+ax*h+o*.03, d_, unit(ax-(ax@d_)*d_), L, w, w*.55, c, W, (.32, .70), 0, 5, 'tailtip', False)
    def marks(s):
        b, k = s.b, s.k; w_, l_ = rgb('#FFFFFF'), rgb('#A99BF0'); h, hn = s.HIP, s.HN; s.star(h, hn, .27, 6, w_, .34); s.decal(h, hn, .27, .27, [(0, .20, l_)], 6, s.weights, off=.036); s.decal(h, hn, .27, .27, [(1.10, 1.24, w_)], 18, s.weights, off=.022)
        U = unit(np.cross([0, 0, 1.], hn)); Vv = np.cross(hn, U)
        for a in np.arange(6)*np.pi/3: o = U*math.cos(a)+Vv*math.sin(a); s.decal(h+o*.19, hn, .05, .028, [(0, 1, w_)], 4, s.weights, rot=a, off=.026)
        s.dots([((.9, -1.52, 2.02), .042, w_), ((.9, -1.64, 1.84), .028, w_), ((.9, -1.38, 1.84), .024, w_), ((.7, -3.46, 5.04), .030, w_), ((.7, -3.34, 4.92), .022, w_)])
        for p, z in ((np.array([.84, -.86, 1.46]), 1.), (np.array([.82, 1.78, .90]), .95)): s.shard(p-[.04, .06, 0], [.12, .72, .72], X, .66*z, .12, .085, k['mane'][1:], s.one(p), seg=4, tag='tuft'); s.shard(p-[.04, .04, .16], [.2, 1, .12], X, .44*z, .095, .07, k['mane'][1:], s.one(p), seg=4, tag='tuft')

class Storm(Kit):
    def head_bits(s):
        k, b = s.k, s.b; s.horn('antler'); s.ear(((.16, .06, .20), (.30, .14, .42), (.44, .28, .66)), (.46, .02, .22), .17); s.nose()
        s.whisker([(0, 0, 0), (.13, .12, -.10), (.24, .28, .06), (.42, .48, -.18), (.56, .76, -.02), (.78, 1.00, -.26), (.92, 1.30, -.06), (1.14, 1.56, -.22)], 15, .044, ([0, .6, 1], [1, .8, .15]), True)
        s.brow([(.17, -.63, .39), (.27, -.52, .48), (.38, -.38, .53), (.53, -.16, .60)], [k['mane'][1], k['mane'][2]], .088)
        c0 = b.march([hp(0, -1.4, .62)], unit([0, .75, -.30]))[0]; s.bolt([c0+[0, .04, -.14], c0+[0, -.02, .22], c0+[0, .10, .56], c0+[0, .20, 1.0]], unit([.45, -.88, .10]), .84, .12, k['mane'][1:], [.34, .72], s.flow('Head', 'ManeC1', 'ManeC1', c0, .9, (.3, 1.3), (2, 3)), tag='crest', pair=False)
        m = k['mane'][1:]
        for x, y, L in ((0, -.84, .66), (.16, -.54, .46)): q = hp(x, y, -.40); s.bolt([q, q+[x*.2, .22*L, -.42*L], q+[x*.4, .62*L, -.80*L]], X, .52 if x == 0 else .42, .06, m, [.4, .75], 'Jaw', tag='beard', pair=x > 0)
    def mane(s):
        pal = s.k['mane']
        for al, L, w, tip, dz, y in ((26, 1.75, 1.22, .42, .30, .28), (54, 1.62, 1.20, .36, .16, .24), (82, 1.42, 1.12, .30, .0, .20), (108, 1.18, .98, .24, -.16, .14), (130, .92, .80, .16, -.26, .06)):
            p, e = s.root(al, y); s.bolt([p, p+e*.26+bk*L*.28, p+e*.34+bk*L*.62+up*dz*.5, p+e*(.34+tip)+bk*L*.98+up*dz], unit(np.cross(bk, e)*.45+e*.9), w, .15, pal, [.12, .48, .82], s.mw(p, L))
        for al, L, w in ((40, .96, .80), (68, .92, .78), (96, .78, .70)): p, e = s.root(al, .0); s.bolt([p, p+e*.30+bk*L*.25, p+e*.52+bk*L*.80], unit(e*.8+np.cross(bk, e)*.6), w, .10, pal[1:], [.4, .8], s.mw(p, L), flip=-1)
        p, e = s.root(0, .30); s.bolt([p, p+up*.24+bk*.6, p+up*.44+bk*1.2, p+up*1.0+bk*1.9], X, 1.25, .17, pal, [.12, .48, .82], s.mw(p, 2.0, False), pair=False); p, e = s.root(0, .06); s.bolt([p, p+up*.30+bk*.35, p+up*.66+bk*.85], X, .86, .12, pal[1:], [.4, .8], s.mw(p, 1.2, False), flip=-1, pair=False)
        for x, z, L, w in ((.44, .30, 1.40, 1.10), (.46, -.04, 1.22, 1.0), (.36, -.36, .98, .90)): p, d = s.nape(x, z); s.bolt([p, p+d*.16+bk*L*.35, p+d*.28+bk*L*.7+up*z*.3, p+d*.52+bk*L+up*z*.6], unit([d[0], .12, d[2]]), w, .14, pal, [.10, .48, .82], s.mw(p, L), flip=1 if z > 0 else -1)
        for f, a, L, w in ((.52, 0, 1.36, 1.05), (.98, 0, 1.12, .95), (.62, .95, 1.10, .92), (1.06, .95, .90, .82)): p, o, t, W = s.neck(f, a); g = unit(t+bk*.5); s.bolt([p, p+o*.22+g*L*.35, p+o*.30+g*L*.7, p+o*.52+g*L], o if a else X, w, .13, pal, [.10, .48, .82], s.nw(p, L, W), pair=a > 0)
    def fins(s):
        b, k = s.b, s.k; u = s.u_of(-2.02, 3.14); ua, ub = s.u_of(s.SEAT[0], 2.65), s.u_of(s.SEAT[1], 2.62)
        while u < b.L-.25:
            p, t, d, r = b.at(u); sz = np.interp(u, [0, ua-.3, ub, ub+.9, b.L*.70, b.L], [.80, .74, .70, 1.12, .92, .55])
            if not (ua-.14 < u < ub+.10): base = b.march([p+d*(r+.1)], -d)[0]-d*.07; h = .74*sz; s.bolt([base, base+(d*.5+t*.16)*h, base+(d+t*.55)*h], X, 2.0*sz, .10*sz**.5, k['fin'], [.30, .60], s.one(p+d*r*.8), [(-.14, 0, .13, 0), (-.05, .50, .13, .30), (.02, .48, .24, .36), (.10, 1, .10, 1)], 1 if np.cross(unit(d), X)@t > 0 else -1, 'fin', False)
            u += (1 if u > ub else 1.3)*.42*sz*np.interp(u/b.L, [.6, 1], [1, 1.6])
    def tail_tip(s):
        b, k = s.b, s.k; m = k['mane']; p, t, d, r = b.at(b.L); p = p-t*.14; u = unit(t*.55+[0, 0, .8]); f = np.cross(X, u); f = f if f[1] > 0 else -f; W = lambda V: (lambda a: eye_bn('Tail6')*(1-a)+eye_bn('TailTip')*a)(sstep(-.05, .45, (V-p)@u)[:, None]); sm = [(-.10, 0, .14, 0), (-.14, .46, .06, .36), (0, .50, .20, .40), (.02, 1, .02, 1)]
        s.bolt([p, p+u*.75+f*.10, p+u*1.45+f*.18, p+u*2.15+f*.42], X, 2.15, .24, [m[1], m[2], m[3]], [.34, .72], W, tag='tailtip', pair=False)
        s.bolt([p, p+u*.30+f*.32, p+u*.56+f*.92], X, 1.30, .15, [m[1], m[3]], [.45], W, sm, -1, 'tailtip', False); s.bolt([p, p+u*.26-f*.26, p+u*.62-f*.66], X, 1.1, .13, [m[1], m[3]], [.45], W, sm, 1, 'tailtip', False); s.bolt([p+X*.03, p+u*.34+X*.30, p+u*.86+X*.62], -f, 1.2, .13, [m[1], m[3]], [.45], W, sm, 1, 'tailtip')
    def studs(s, c, t, r, col, n=5):
        t = unit(t); A = unit(np.cross(t, [1., 0, 0])); B = np.cross(t, A)
        for a in np.arange(n)*2*np.pi/n+.3:
            D = A*math.cos(a)+B*math.sin(a); H = s.b.march([c+D*(r+.3)], -D)[0]; q = c+D*(min((H-c)@D, r*1.5)+.036); T = np.cross(D, t); V = np.array([q+D*.03]+[q+(T*math.cos(x)+t*math.sin(x))*.055-D*.012 for x in np.arange(4)*np.pi/2]); F = np.array([(0, 1+i, 1+(i+1) % 4) for i in range(4)]); s.pair(*s.fix(V, F, np.broadcast_to(col, (4, 3, 3)), D), s.weights, 'mark')
    def marks(s):
        b, k = s.b, s.k; y, c_, v, li = rgb('#FFD640'), rgb('#FFF6B8'), rgb('#4A2F98'), rgb('#C8F04A'); h, hn = s.HIP, s.HN      # mặt trống hội: vành răng cưa, giữa có tia chớp
        s.star(h, hn, .27, 11, y, .74, .022); s.decal(h, hn, .27, .27, [(0, .56, v)], 8, s.weights, off=.034); s.decal(h, hn, .27, .27, [(1.12, 1.27, y)], 18, s.weights, off=.020)
        U = unit(np.cross([0, 0, 1.], hn)); Vv = np.cross(hn, U); bz = [(-.10, .44), (.20, .44), (.04, .10), (.24, .10), (-.14, -.46), (-.02, -.06), (-.24, -.06)]; V = b.march(h+hn*.6+np.array([U*x*.27+Vv*z*.27 for x, z in bz]), -hn)+hn*.046; F = np.array([(0, 6, 5), (0, 5, 2), (0, 2, 1), (5, 4, 3), (5, 3, 2)]); s.pair(*s.fix(V, F, np.repeat(np.repeat(c_[None, None], 3, 1), 5, 0), hn), s.weights, 'mark')
        for c, t, r in s.limb(): s.ring(c, t, r, .15, k['drum'], s.weights, seg=9, pair=True, tag='band'); s.studs(c, t, r, li)
        for f in (.30, .62, .88): u = s.U['Spine5']+(b.L-s.U['Spine5'])*f; p, t, d, r = b.at(u); s.ring(p, t, r, .06+.16*r, k['drum'], s.weights, seg=9, tag='band')
        s.dots([((.9, -1.52, 2.02), .042, y), ((.9, -1.64, 1.84), .028, y), ((.7, -3.46, 5.04), .030, y), ((.7, -3.34, 4.92), .022, y)])
        m = k['mane'][1:]
        for p, z in ((np.array([.84, -.86, 1.46]), 1.), (np.array([.82, 1.78, .90]), .95)): q = p-[.04, .08, 0]; s.bolt([q, q+np.array([.06, .30, .22])*z, q+np.array([.12, .52, .68])*z], X, .80, .085, m, [.4, .75], s.one(p), tag='tuft')

CLASSES = dict(Fire=Fire, Wind=Wind, Ice=Ice, Storm=Storm)
def Dragon(el): return CLASSES[el](el)
