"""Phần riêng của từng hệ ở dạng Trưởng thành: bờm, mào, gạc, ria, râu, vây, đuôi, hoa văn."""
import math
import numpy as np
from build_adult import *

class Kit(Base):
    def scroll(s, p0, e1, e2, L, R, w, th, W, nr=None, turns=1.25, n=13, tag='mane', pair=True, cols=None, cuts=(.10, .30, .70), sag=0.):
        """dải mây: cuống dài trôi theo e1 rồi cuộn tròn về phía e2"""
        e1 = unit(e1); e2 = np.asarray(e2, float); e2 = unit(e2-(e2@e1)*e1); nr = np.cross(e1, e2) if nr is None else np.asarray(nr, float); cols = cols or s.k['mane']
        ph = np.linspace(-np.pi/2, -np.pi/2+turns*2*np.pi, 60); f = np.linspace(0, 1, 60); r = R*(1-.80*f**.85); sp = np.c_[L+r*np.cos(ph), R+r*np.sin(ph)]; q0 = np.linspace(0, 1, 10); st = np.c_[L*.97*q0, -sag*np.sin(np.pi*q0)+R*.12*np.sin(2*np.pi*q0)]
        q = np.r_[st, sp]; l = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]; g = np.linspace(0, 1, n)**.86*l[-1]; q = np.stack([np.interp(g, l, q[:, i]) for i in (0, 1)], 1); t = np.linspace(0, 1, n); P = p0+np.outer(q[:, 0], e1)+np.outer(q[:, 1], e2)
        wd = w*(s.SCW if s.SCW is not None else np.interp(t, [0, .25, .55, .85, 1], [.70, 1.10, 1., .80, .62])); wd = wd if np.ndim(wd) else np.full(n, wd); T = th*np.interp(t, [0, .3, .8, 1], [.8, 1, 1.05, .8]); V, F, C = s.grad_loft(P, nr, wd, T, cols, cuts, 3 if n > 16 else 4); (s.pair if pair else s.put)(V, F, C, W, tag)
    SCW = None      # biên dạng bề rộng dải cuộn (None = mặc định); Gió đặt riêng để cuộn mảnh, thấy rõ xoắn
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
        if sh is s.BOLT and tag in ('mane', 'nape', 'crest'):      # gai nhọn ở các góc gấp khúc ngoài của tia
            tc = np.asarray(cols[-1][0] if len(np.shape(cols[-1])) == 2 else cols[-1], float); Vs, Fs, Cs = [], [], []
            for i, side in ((1, 0), (3, 0), (4, 1)):
                lx, ly, rx, ry = sh[i]; yy, xx = (ry, rx) if side else (ly, lx); Tn = unit(f(min(yy+.05, 1))-f(max(yy-.05, 0))); sd = unit(np.cross(Tn, nr)); a = f(yy)+sd*xx*w*flip; o_ = sd*(1 if side else -1)*flip; n0 = 4*len(Vs)
                P4 = np.array([a-Tn*.07*w+nr*th*.3, a+Tn*.07*w+nr*th*.3, a-nr*th*.3, a+o_*.12*w+Tn*.09*w]); F4 = np.array([(0, 1, 3), (1, 2, 3), (2, 0, 3)])
                if (np.cross(P4[F4[:, 1]]-P4[F4[:, 0]], P4[F4[:, 2]]-P4[F4[:, 0]]).sum(0)@(P4[3]-P4[:3].mean(0))) < 0: F4 = F4[:, ::-1]      # mặt quay ra ngoài
                tc = np.asarray(cols[int(np.searchsorted(cuts, yy))][1], float); Vs.append(P4); Fs += [tuple(n0+j for j in t_) for t_ in F4]; Cs += [(tc, tc, tc)]*3
            (s.pair if pair else s.put)(np.concatenate(Vs), np.array(Fs), np.array(Cs), W, tag)
    def swirl(s, p, n, R, w, turns, a0, W, m, c0, c1):
        """xoáy mây chạm nổi, ôm theo mặt da"""
        t = np.linspace(0, 1, m); ph = a0+t*turns*np.pi; r = R*(1-.86*t); n = unit(n); U = unit(np.cross([0, 0, 1.], n)); Vv = np.cross(n, U); P = s.b.march(p+n*.6+np.outer(r*np.cos(ph), U)+np.outer(r*np.sin(ph), Vv), -n)+n*.012; w = w*np.interp(t, [0, .3, .85, 1], [.25, 1, 1, .7])
        V, F, C = loft(P, n, w, .024+0*t, lambda i, a: c0 if math.sin(a) > .5 else c1, 4, 1.); s.pair(V, F, C, W, 'mark')
    def root(s, al, y, dep=.12, c=(0, .02, .02)):
        """gốc lọn bờm trên sọ ở góc al (độ, 0 = đỉnh đầu)"""
        a = math.radians(al); e = np.array([math.sin(a), 0, math.cos(a)]); return s.b.march([hp(*c)+[0, y*HS, 0]+e*2.0], -e)[0]-e*dep, e
    def nape(s, y, z, a, dep=.12):
        """điểm trên cổ ở góc a quanh cổ (0 = sống lưng), kèm hướng xuôi về đuôi"""
        p, t, d, r = s.b.at(s.u_of(y, z)); o = unit(d*math.cos(a)+X*math.sin(a)); q = s.out(p, o)[0]; return q-o*dep, o, t, s.one(p+d*r*.5)
    def hw(s, p, L, side=True): return s.flow('Head', 'ManeL1' if side else 'ManeC1', 'ManeL2' if side else 'ManeC2', p, L*1.1)
    def nw(s, p, L, W, lower): return s.flow(W, 'ManeM1' if lower else 'ManeN1', 'ManeM2' if lower else 'ManeN2', p, L*1.1)
    # ba lớp bờm: quanh sau đầu, gáy trên, gáy dưới. Lớp con vẽ hình lọn theo hệ của mình
    HEADM = [(20, .34, 2.3, .34, .55), (48, .32, 2.35, .36, .28), (78, .28, 2.2, .35, -.02), (108, .22, 1.9, .31, -.32), (136, .10, 1.5, .25, -.60)]
    HEADM3 = [(41, .22, 1.15, .20, .46), (71, .18, 1.12, .20, .12), (101, .12, 1.0, .19, -.18), (129, .04, .86, .17, -.46)]
    HEADM2 = [(34, .10, 1.45, .26, .62), (64, .08, 1.45, .26, .30), (94, .04, 1.30, .24, -.05), (122, -.02, 1.05, .21, -.38)]
    NECKM = [(-3.18, 6.7, 0, 2.1, .34, 0), (-3.18, 6.55, .85, 2.0, .33, 0), (-3.10, 5.95, 0, 2.0, .34, 0), (-3.10, 5.8, .85, 1.9, .33, 0), (-3.2, 5.15, 0, 1.8, .33, 1), (-3.2, 5.0, .85, 1.75, .32, 1), (-3.12, 4.38, 0, 1.4, .30, 1), (-3.12, 4.25, .85, 1.35, .28, 1)]
    def mane(s):
        for al, y, L, w, rise in s.HEADM: p, e = s.root(al, y); s.tress(p, e, unit(bk+e*.16+up*rise), L, w, s.hw(p, L), 'mane', al > 0, 0)
        s.NOL = True      # lớp trong không viền: mềm, bớt nặng nét
        for al, y, L, w, rise in s.HEADM2: p, e = s.root(al, y); s.tress(p, e, unit(bk+e*.22+up*rise), L, w, s.hw(p, L), 'mane', al > 0, 1)
        for al, y, L, w, rise in s.HEADM3: p, e = s.root(al, y); s.tress(p, e, unit(bk+e*.30+up*rise), L, w, s.hw(p, L), 'mane', al > 0, 2)
        s.NOL = False
        for y, z, a, L, w, lo in s.NECKM: p, o, t, W = s.nape(y, z, a); s.tress(p, o, unit(t*.72+o*.42+bk*.30), L, w, s.nw(p, L, W, lo), 'nape', a > 0, 0)

class Fire(Kit):
    STAR = 12; FAT = 1.04
    def tress(s, p, e, f, L, w, W, tag, pr, lay, cols=None, cuts=None, wav=1., n=7, th=.42):
        """lọn bờm dày bản rộng, uốn chữ S như lưỡi lửa, chóp hất"""
        m = s.k['mane']; cols = cols or ([m[0], m[1], m[2], m[3]] if lay == 0 else [m[1], m[2], m[3]]); cuts = cuts or ((.16, .46, .78) if lay == 0 else (.30, .68)); nr = e if pr else X; g = unit(np.cross(np.cross(f, e), f)) if abs(f@e) < .98 else up; sv = unit(g*.6+up*.4)
        ct = [p, p+f*L*.22+g*L*.10, p+f*L*.50+g*L*.135*wav-sv*L*.03, p+f*L*.78+g*L*.06-sv*L*.02, p+f*L*1.0+sv*L*.15*wav]
        s.blade(ct, nr, w, w*th, cols, cuts, W, tag, n, ([0, .12, .35, .60, .82, 1], [.70, 1.0, 1.08, .86, .46, 0]), pr)
    def head_bits(s):
        k = s.k; m = k['mane']
        s.antler([(0, 0, 0), (.10, .30, .34), (.26, .78, .60), (.42, 1.36, .78), (.50, 1.94, 1.06), (.44, 2.40, 1.52)], [(.18, [(.06, -.10, .24), (.10, -.10, .56)], .105), (.40, [(.14, .02, .20), (.24, .10, .56)], .10), (.60, [(.16, .12, .16), (.30, .30, .48)], .09), (.78, [(-.02, .18, .22), (.0, .24, .52)], .075), (.52, [(.20, .22, -.02), (.42, .52, .04)], .075)], .17)
        s.whisker([(.16, -.10, .04), (.42, .04, .02), (.72, .42, -.12), (.94, .98, -.28), (1.22, 1.56, -.18), (1.52, 2.10, .10), (1.72, 2.70, .16)])
        # chiến quan lửa: quạt ngọn lửa dựng sau trán, xòe như tia mặt trời
        for a, L, w, y in ((0, 1.95, .27, .02), (24, 1.62, .235, .06), (50, 1.25, .20, .10)):
            p, e = s.root(a, y, .14); d = unit(e+bk*.62); W = s.flow('Head', 'ManeC1', 'ManeC1', p, L*1.2, (.2, 1.2), (2, 3)); s.blade([p, p+d*L*.25-bk*.06, p+d*L*.55+bk*.12, p+d*L*.80+bk*.06, p+d*L+bk*.30], unit([0, -1, .4]) if a else X*1., w, w*.34 if a else w*.5, [m[1], m[2], m[3]], (.28, .62), W, 'crest', 7, ([0, .15, .4, .7, 1], [.7, 1, .95, .5, 0]), a > 0)
        # đĩa mặt trời giữa trán
        q = s.b.march([hp(0, -1.2, .75)], unit([0, .9, -.45]))[0]; s.disc(q+unit([0, -.62, .78])*.06, [0, -.62, .78], .17, 'Head', False, 10, 8, .05, cols=(k['rim'], k['plate'][2], k['glow']))
        # chòm râu lửa
        for x, y, L, w in ((0, -1.34, 1.25, .20), (.13, -1.10, .95, .15), (.19, -.78, .72, .12)): p = hp(x, y, -.40); f = unit([x*1.2, .55, -1]); s.blade([p, p+f*L*.3+[x*.2, -.06, 0], p+f*L*.62+[x*.3, .02, 0], p+f*L+[x*.2, .26, .10]], X if x == 0 else unit([1, -.4, .1]), w, w*.55, [m[0], m[1], m[2]], (.30, .70), s.flow('Jaw', 'Beard', 'Beard', p, L*1.2, (.1, .8), (2, 3)), 'beard', 6, pr=x > 0)
    def fins(s):
        m = s.k['fin']
        for i, (u, z) in enumerate(s.fin_rows()): p, t, d, r = s.b.at(u); q = s.out(p, d)[0]-d*.08; s.blade([q-t*.10*z, q+(t*.10+d*.36)*z, q+(t*.34+d*.66)*z, q+(t*.74+d*.86)*z], X, .30*z, .10*z**.6, [m[0], m[1], m[2]], (.36, .70), s.one(p+d*r*.8), 'fin', 4, ([0, .34, .7, 1], [.95, 1, .60, 0]), False)
    def tail_tip(s):
        b, k = s.b, s.k; m = k['mane']; p, t, d, r = b.at(b.L); u = unit(t*.8+[0, 0, .45]); f = np.cross(X, u); f = f if f[1] > 0 else -f; p = p-t*.16; W = lambda V: (lambda a: eye_bn(f'Tail{TAILS}')*(1-a)+eye_bn('TailTip')*a)(sstep(-.05, .9, (V-p)@u)[:, None])
        def fl(ct, w, nr, cols, cuts, th, pr=False, off=0.): s.blade([p+f*a+u*c+X*x+np.asarray(nr, float)*off for x, a, c in ct], nr, w, th, cols, cuts, W, 'tailtip', 9, ([0, .18, .42, .72, 1], [.55, 1.05, 1, .5, 0]), pr)
        fl([(0, 0, 0), (0, .16, .7), (0, .02, 1.5), (0, -.26, 2.2), (0, .14, 3.1)], .56, X, [m[0], m[1], m[2], m[3]], (.14, .40, .74), .22); fl([(0, .02, .2), (0, .12, .7), (0, .02, 1.3), (0, -.14, 1.95)], .30, X, [m[3], [k['glow']]*3], (.6,), .08, True, .17)
        fl([(0, .06, .1), (0, .58, .55), (0, .66, 1.2), (0, 1.05, 1.95)], .30, X, [m[1], m[2], m[3]], (.35, .70), .14); fl([(0, -.05, .1), (0, -.52, .5), (0, -.60, 1.05), (0, -1.0, 1.7)], .27, X, [m[1], m[2], m[3]], (.35, .70), .13); fl([(.06, .08, .05), (.42, .2, .42), (.50, .24, .88), (.80, .36, 1.4)], .22, f, [m[1], m[2], m[3]], (.35, .7), .12, True)
    def marks(s):
        m = s.k['mane']
        for (p, L, w) in ((np.array([1.10, -.92, 1.72]), 1.15, .19), (np.array([1.06, 3.34, 1.02]), 1.05, .17)):      # lửa ở khuỷu và gót
            W = s.one(p)
            for e2, l2 in ((0, 1.), (1, .66)): y1 = np.array([.14, 1, 0]); s.blade([p-[.08, .10, .06+.2*e2], p+(y1*.30+up*(.05-.15*e2))*l2*L, p+(y1*.52+up*(.34-.2*e2))*l2*L, p+(y1*.62+up*(.66-.3*e2))*l2*L, p+(y1*1.0+up*(.98-.3*e2))*l2*L], X, w*(1-.2*e2), w*.55, m[1:], (.34, .68), W, 'tuft', 5)
        s.NOL = True      # vòng đồng cổ chân
        for c, t, r in ((np.array([.995, -1.62, 1.02]), unit([0, -.62, -.78]), .30), (np.array([1.04, 2.86, 1.12]), unit([0, .80, -.60]), .30)): s.ring(c, t, r, .10, s.k['rim'], s.weights, 'band', 8, True, .06)
        s.NOL = False

def tip_w(s, p, u, L=.9): return lambda V: (lambda a: eye_bn(f'Tail{TAILS}')*(1-a)+eye_bn('TailTip')*a)(sstep(-.05, L, (V-p)@u)[:, None])
def tail_frame(b):
    p, t, d, r = b.at(b.L); u = unit(t*.8+[0, 0, .45]); f = np.cross(X, u); return p-t*.16, t, u, f if f[1] > 0 else -f
CR = ([0, .16, .62, 1], [.66, 1, .86, 0])                # mặt cắt dọc của tinh thể

class Wind(Kit):
    """dài, thon, bờm mây cuộn bay xuôi như dải lụa, vây như nan diều"""
    FAT = .92; STAR = 12; FSTEP = .74; HEADM2 = Kit.HEADM2[:3]
    def tress(s, p, e, f, L, w, W, tag, pr, lay):
        m = s.k['mane']; g = unit(np.cross(np.cross(f, e), f)) if abs(f@e) < .98 else up
        if lay or tag == 'nape': s.blade([p, p+f*L*.3+g*L*.10, p+f*L*.68+g*L*.05, p+f*L*1.15+g*L*.16], e if pr else X, w*1.05, w*.36, [m[1], m[2]], (.5,), W, tag, 5, ([0, .2, .5, 1], [.7, 1, .7, 0]), pr); return
        R = L*.150; s.SCW = np.interp(np.linspace(0, 1, 19), [0, .16, .40, .62, 1], [.62, .9, .40, .26, .24]); s.scroll(p, f, g+up*.25, L*.98, R*1.25, w*.78, w*.30, W, nr=None if pr else X, turns=1.9, n=19, tag=tag, pair=pr, cols=[m[0], m[1], m[2]], cuts=(.30, .70), sag=L*.07); s.SCW = None      # lọn thon, đuôi xoắn ốc dẹt gần hai vòng, xanh ngọc sang bạc hà
    def head_bits(s):
        k, m = s.k, s.k['mane']
        s.antler([(0, 0, 0), (.10, .42, .26), (.24, 1.06, .40), (.40, 1.78, .52), (.52, 2.42, .86), (.50, 2.86, 1.40)], [(.16, [(.05, -.02, .24), (.10, .12, .56)], .085), (.36, [(.10, .14, .20), (.18, .42, .52)], .08), (.56, [(.12, .22, .16), (.22, .58, .40)], .072), (.76, [(-.02, .22, .24), (-.02, .50, .46)], .06)], .135)
        s.whisker([(.16, -.10, .04), (.44, .10, .02), (.78, .56, -.14), (1.02, 1.18, -.30), (1.30, 1.86, -.16), (1.58, 2.50, .14), (1.70, 3.10, .10), (1.86, 3.60, -.08)], 13, .068)
        c0 = s.b.march([hp(0, -1.2, .75)], unit([0, .9, -.45]))[0]; Wc = s.flow('Head', 'ManeC1', 'ManeC1', c0, 1.8, (.2, 1.2), (2, 3))
        s.NOL = True      # chi tiết nhỏ không viền để giữ ngân sách viền
        s.scroll(c0+[0, .20, -.10], unit(bk*.55+up), bk+up*.2, .70, .30, .15, .12, Wc, nr=X, tag='crest', n=12, pair=False, cols=m[:3], cuts=(.3, .7)); s.scroll(c0+[.12, .24, -.12], unit(bk*.8+up*.8+X*.45), bk+up*.3, .52, .24, .12, .10, Wc, tag='crest', n=10, cols=m[:3], cuts=(.3, .7))
        s.disc(c0+unit([0, -.62, .78])*.05, [0, -.62, .78], .16, 'Head', False, 10, 6, .05, cols=(k['rim'], k['plate'][2], k['glow']))
        for x, y, L in ((0, -1.34, .72), (.13, -1.08, .52), (.18, -.76, .38)): p = hp(x, y, -.40); s.scroll(p, unit([x*1.2, .35, -1]), [0, 1, .1], L, .17, .10, .085, s.flow('Jaw', 'Beard', 'Beard', p, L*1.6, (.1, .8), (2, 3)), nr=X if x == 0 else None, tag='beard', n=7, pair=x > 0, cols=m, cuts=(.12, .4, .7))
        s.NOL = False
    def fins(s):
        m = s.k['fin']
        for u, z in s.fin_rows(): p, t, d, r = s.b.at(u); q = s.out(p, d)[0]-d*.08; s.blade([q-t*.12*z, q+(t*.22+d*.30)*z, q+(t*.66+d*.52)*z, q+(t*1.30+d*.62)*z], X, .23*z, .085*z**.6, [m[0], m[1], m[2]], (.34, .70), s.one(p+d*r*.8), 'fin', 4, ([0, .34, .7, 1], [.95, 1, .66, 0]), False)
    def tail_tip(s):
        b, k = s.b, s.k; p, t, u, f = tail_frame(b); W = tip_w(s, p, u); m = k['mane']; s.scroll(p, u, -f, 1.10, .58, .26, .22, W, nr=X, turns=1.3, n=13, tag='tailtip', pair=False, cols=m, cuts=(.1, .3, .6)); s.scroll(p+t*.05, unit(f+u*.9), u, .62, .30, .14, .13, W, nr=X, turns=1.1, n=10, tag='tailtip', pair=False, cols=m, cuts=(.1, .3, .6))
        for a, c, L, sp in ((.30, 1.0, 2.1, .12), (.75, .75, 1.8, .36), (1.05, .35, 1.45, .24), (-.20, 1.05, 1.7, .32)): e = unit(f*a+u*c); q = np.linspace(0, 1, 5)[:, None]; s.blade(p+q*L*e+sp*L*q*X-.13*q**2.2*L*u+u*.06, unit(X+f*.25), .19, .05, [k['bamboo']]*2, (.9,), W, 'tailtip', 5, ([0, .25, .5, .8, 1], [.35, .95, 1, .5, 0]), raw=True)
    def marks(s):
        b, k = s.b, s.k; m = k['mane']
        for f in (.12, .36, .60, .82): u = s.U['Tail1']+(b.L-s.U['Tail1'])*f; p, t, d, r = b.at(u); s.ring(p, t, r, .06+.10*r, k['bamboo'], s.weights, 'bamboo', 7, h=.11)
        for c, t, r in ((np.array([.995, -1.62, 1.02]), unit([0, -.62, -.78]), .30), (np.array([1.04, 2.86, 1.12]), unit([0, .80, -.60]), .30)): s.ring(c, t, r, .075, k['bamboo'], s.weights, 'bamboo', 8, True, .06)
        s.NOL = True
        for p, L in ((np.array([1.10, -.92, 1.72]), .60), (np.array([1.06, 3.34, 1.02]), .54)): s.scroll(p-[.06, .12, .05], unit([.14, .9, .55]), up, L, .22, .12, .10, s.one(p), nr=X, turns=1.05, n=7, tag='tuft', cols=m[1:], cuts=(.3, .65))
        s.NOL = False

class Ice(Kit):
    """giáp pha lê, gạc lưỡi gươm, râu thạch nhũ"""
    STAR = 12; FAT = 1.0; FSTEP = .50
    def cry(s, p, d, nr, L, w, th, cols, cuts, W, tag, pr=True, seg=6): d = unit(d); big = tag in ('mane', 'nape', 'crest'); nn = 5 if big else 4; t = np.linspace(0, 1, nn)[:, None]; s.blade(p+t*L*d, nr, w, th, cols, cuts, W, tag, nn, ([0, .25, .5, .75, 1], [.88, 1, 1, .66, 0]) if big else ([0, .33, .67, 1], [.88, 1, .7, 0]), pr, seg if not big else 6, 'strip', True)      # lăng trụ lục giác mài vát đầu, chuyển sáng dần về ngọn
    def tress(s, p, e, f, L, w, W, tag, pr, lay):
        m = s.k['mane']; g = unit(np.cross(np.cross(f, e), f)) if abs(f@e) < .98 else up; d = unit(f+g*(.20 if lay == 0 else .42)); s.cry(p, d, unit(e-(e@d)*d) if pr else X, L*(.98 if tag == 'mane' else .92), w*(1.02 if tag == 'mane' else 1.25), w*.46, m if lay == 0 else [m[1], m[2], m[3]], (.2, .5, .8) if lay == 0 else (.3, .66), W, tag, pr)
    def head_bits(s):
        k, m = s.k, s.k['mane']
        s.antler([(0, 0, 0), (.16, .34, .40), (.34, .98, .62), (.56, 1.72, 1.04), (.50, 2.50, 1.86)], [(.25, [(.05, -.06, .34), (.10, .06, .82)], .14), (.50, [(.12, .10, .30), (.26, .44, .74)], .135), (.75, [(.12, .30, .10), (.34, .86, .22)], .12), (.50, [(.24, .26, -.04), (.50, .74, .0)], .10)], .215, 4, .34, True, nr=(.86, -.30, .30))
        s.whisker([(.14, -.10, .02), (.38, .04, -.10), (.62, .40, -.36), (.80, .92, -.62), (1.04, 1.46, -.70), (1.32, 2.02, -.52), (1.52, 2.50, -.20)], 13, .07, ([0, .1, .6, .80, .90, .97, 1], [1, .9, .6, .5, 1.1, .9, .08]))
        c0 = s.b.march([hp(0, -1.2, .75)], unit([0, .9, -.45]))[0]; W = s.flow('Head', 'ManeC1', 'ManeC1', c0, 1.8, (.2, 1.2), (2, 3))      # vương miện băng
        for a, L, w, y in ((0, 1.72, .24, -.02), (22, 1.42, .20, .02), (46, 1.12, .175, .08), (72, .86, .15, .14)): p, e = s.root(a, y, .14); d = unit(e+bk*.42); s.cry(p, d, unit([0, -1, .3]) if a else X, L, w, w*.55, [m[0], m[1], m[3]], (.25, .6), W, 'crest', a > 0)
        s.disc(c0+unit([0, -.62, .78])*.06, [0, -.62, .78], .17, 'Head', False, 6, 6, .05, cols=(k['rim'], k['plate'][2], k['glow']))
        for x, y, L, w in ((0, -1.36, 1.10, .125), (.12, -1.20, .86, .11), (.17, -.96, .72, .10), (.20, -.70, .56, .09)): p = hp(x, y, -.38); s.cry(p, [x*.7, .28, -1], [0, -1, -.3], L, w, w*.8, [m[0], m[2], m[3]], (.3, .7), s.flow('Jaw', 'Beard', 'Beard', p, L*1.3, (.1, .8), (2, 3)), 'beard', x > 0, 4)
    def fins(s):
        m = s.k['fin']
        for i, (u, z) in enumerate(s.fin_rows()): p, t, d, r = s.b.at(u); q = s.out(p, d)[0]-d*.10; z2 = z*(1. if i % 2 == 0 else .66); s.cry(q, d+t*.62, X, 1.12*z2, .215*z**.8, .12*z**.6, m, (.34, .72), s.one(p+d*r*.8), 'fin', False, 4)
    def tail_tip(s):
        b, k = s.b, s.k; m = k['mane']; p, t, u, f = tail_frame(b); W = tip_w(s, p, u); s.cry(p, u, X, 2.7, .40, .34, [m[0], m[1], m[3]], (.3, .66), W, 'tailtip', False)
        for n_, L, w, sp, a0, c, h in ((6, 1.90, .29, .60, 0., [m[1], m[2], m[3]], .12), (6, 1.05, .20, 1.15, np.pi/6, [m[0], m[1], m[3]], .04)):
            for a in a0+np.arange(n_)*2*np.pi/n_: o = f*math.cos(a)+X*math.sin(a); d_ = unit(u*math.cos(sp)+o*math.sin(sp)); s.cry(p+u*h+o*.04, d_, unit(u-(u@d_)*d_), L, w, w*.5, c, (.32, .70), W, 'tailtip', False, 5)
    def marks(s):
        m = s.k['mane']
        for p, L in ((np.array([1.10, -.94, 1.66]), 1.15), (np.array([1.06, 3.30, 1.0]), 1.05)): W = s.one(p); s.cry(p-[.06, .10, 0], [.12, .80, .72], X, L, .17, .11, m[1:], (.3, .66), W, 'tuft', True, 4); s.cry(p-[.06, .06, .22], [.2, 1, .10], X, L*.68, .14, .10, m[1:], (.3, .66), W, 'tuft', True, 4)
        s.NOL = True      # vòng đồng cổ chân
        for c, t, r in ((np.array([.995, -1.62, 1.02]), unit([0, -.62, -.78]), .30), (np.array([1.04, 2.86, 1.12]), unit([0, .80, -.60]), .30)): s.ring(c, t, r, .10, s.k['rim'], s.weights, 'band', 8, True, .06)
        s.NOL = False

class Storm(Kit):
    """góc cạnh, bờm sét răng cưa, mặt trống dọc sườn"""
    FAT = 1.02; STAR = 14; FSTEP = .60
    SM = [(-.10, 0, .14, 0), (-.14, .46, .06, .36), (0, .50, .20, .40), (.02, 1, .02, 1)]
    def tress(s, p, e, f, L, w, W, tag, pr, lay):
        m = s.k['mane']; g = unit(np.cross(np.cross(f, e), f)) if abs(f@e) < .98 else up; nr = unit(e*.9+np.cross(f, e)*.35) if pr else X; big = tag == 'mane'
        if lay: s.bolt([p, p+f*L*.45+g*L*.14, p+f*L*1.05+g*L*.22], nr, w*4.2, w*.42, [m[2], m[3]], [.45], W, flip=-1, tag=tag, pair=pr, shape=s.SM); return
        s.bolt([p, p+f*L*.34+g*L*.10, p+f*L*.68+g*L*.12, p+f*L*1.10+g*L*.26], nr, w*4.6, w*.46, [m[0], m[1], m[2], m[3]], [.12, .46, .80], W, flip=1, tag=tag, pair=pr)
    def head_bits(s):
        k, m = s.k, s.k['mane']
        s.antler([(0, 0, 0), (.20, .16, .52), (.26, .74, .60), (.50, .98, 1.10), (.50, 1.70, 1.22), (.66, 2.02, 1.96)], [(.2, [(-.02, -.20, .30), (.06, -.18, .74)], .115), (.4, [(.24, .06, .10), (.36, .44, .36)], .11), (.6, [(-.04, -.10, .34), (.08, .06, .78)], .10), (.8, [(.18, .26, .0), (.26, .70, .22)], .09)], .175, 5, .86, True)
        s.whisker([(.24, -.10, -.14), (.46, .14, -.04), (.70, .48, -.34), (.88, .92, -.10), (1.14, 1.30, -.44), (1.32, 1.80, -.14), (1.62, 2.24, -.42), (1.82, 2.76, -.08)], 17, .066, ([0, .6, 1], [1, .8, .15]), True)
        c0 = s.b.march([hp(0, -1.2, .75)], unit([0, .9, -.45]))[0]; W = s.flow('Head', 'ManeC1', 'ManeC1', c0, 1.8, (.2, 1.2), (2, 3))
        p, e = s.root(0, .0, .16); s.bolt([p, p+up*.62+bk*.12, p+up*1.20+bk*.46, p+up*2.0+bk*.80], unit([.55, -.8, .1]), 1.50, .20, m[1:], [.34, .72], W, tag='crest', pair=False)
        for a, L in ((30, 1.45), (58, 1.1)): p, e = s.root(a, .05, .14); d = unit(e+bk*.5); s.bolt([p, p+d*L*.35, p+d*L*.7+bk*.1, p+d*L*1.05+bk*.25], unit([.3, -1, .3]), 1.0, .13, m[1:], [.34, .72], W, tag='crest')
        s.disc(c0+unit([0, -.62, .78])*.06, [0, -.62, .78], .18, 'Head', False, 10, 8, .05, cols=(k['rim'], k['plate'][2], k['glow2']))
        for x, y, L in ((0, -1.36, 1.25), (.13, -1.10, .98), (.19, -.76, .74)): q = hp(x, y, -.40); s.bolt([q, q+[x*.3, .16*L, -.42*L], q+[x*.5, .46*L, -.86*L]], X if x == 0 else unit([1, -.4, .1]), .92 if x == 0 else .74, .11, [m[1], m[2]], [.5], s.flow('Jaw', 'Beard', 'Beard', q, L*1.2, (.1, .8), (2, 3)), tag='beard', pair=x > 0)
    def fins(s):
        m = s.k['fin']
        for u, z in s.fin_rows(): p, t, d, r = s.b.at(u); q = s.out(p, d)[0]-d*.12; h = 1.12*z; s.bolt([q, q+(d*.5+t*.18)*h, q+(d+t*.62)*h], X, 2.9*z, .15*z**.5, m, [.30, .60], s.one(p+d*r*.8), [(-.14, 0, .13, 0), (-.05, .50, .13, .30), (.02, .48, .24, .36), (.10, 1, .10, 1)], 1 if np.cross(unit(d), X)@t > 0 else -1, 'fin', False)
    def tail_tip(s):
        b, k = s.b, s.k; m = k['mane']; p, t, u, f = tail_frame(b); W = tip_w(s, p, u)
        s.bolt([p, p+u*1.2+f*.16, p+u*2.35+f*.28, p+u*3.5+f*.66], X, 3.3, .34, [m[1], m[2], m[3]], [.34, .72], W, tag='tailtip', pair=False); s.bolt([p, p+u*.5+f*.52, p+u*.95+f*1.5], X, 2.1, .22, [m[1], m[3]], [.45], W, s.SM, -1, 'tailtip', False); s.bolt([p, p+u*.42-f*.42, p+u*1.05-f*1.1], X, 1.8, .20, [m[1], m[3]], [.45], W, s.SM, 1, 'tailtip', False); s.bolt([p+X*.05, p+u*.55+X*.50, p+u*1.4+X*1.0], -f, 1.9, .2, [m[1], m[3]], [.45], W, s.SM, 1, 'tailtip')
    def marks(s):
        b, k = s.b, s.k; m = k['mane']; ua, ub = s.u_of(.35, 3.26), s.u_of(1.55, 3.36)      # mặt trống dọc sườn và đuôi
        for u, R in [(x, .27) for x in np.linspace(ua, ub, 2)]+[(s.U['Tail1']+(b.L-s.U['Tail1'])*f, .27-.16*f) for f in (.12, .32, .52)]: p, t, d, r = b.at(u); o = unit(X+d*.12); q = s.out(p, o)[0]; s.disc(q+o*.10, o, R, s.one(q-o*.05), star=5, m=7, h=.05, cols=(k['rim'], k['plate'][2], k['glow2']))
        for c, t, r in ((np.array([.995, -1.62, 1.02]), unit([0, -.62, -.78]), .30), (np.array([1.04, 2.86, 1.12]), unit([0, .80, -.60]), .30)): s.ring(c, t, r, .11, k['rim'], s.weights, 'band', 8, True, .06)
        for p, z in ((np.array([1.10, -.92, 1.66]), 1.), (np.array([1.06, 3.32, 1.0]), .95)): q = p-[.06, .14, 0]; s.bolt([q, q+np.array([.10, .56, .40])*z, q+np.array([.2, 1.0, 1.15])*z], X, 1.35, .13, m[1:], [.4, .75], s.one(p), tag='tuft')

CLASSES = dict(Fire=Fire, Wind=Wind, Ice=Ice, Storm=Storm)
def Dragon(el): return CLASSES[el](el)
