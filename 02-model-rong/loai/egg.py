"""Bốn quả trứng: vỏ chia mảnh theo xương (P1..P9), ba nấc vết nứt, lõi sáng, ổ chạm. python3 art/species/egg.py [Fire Wind Ice Storm]
Vỏ vỡ theo từng tam giác nên lúc lành thì liền khít, lúc nứt thì mép răng cưa tự nhiên. Đáy ổ ở y = 0, trứng cao khoảng 4,1 stud."""
from kit import *
Y0, H, R0 = .30, 3.75, 1.46
def prof(y):                                   # bán kính vỏ theo độ cao (từ đáy trứng)
    c = 1-2*np.clip(np.asarray(y, float)/H, 0, 1); return R0*np.sqrt(np.clip(1-c*c, 0, 1))*(1+.17*c)
def on(a, y, h=0.):                            # điểm trên mặt vỏ: góc a (0 = mặt trước), cao y, nhô h
    a, y = np.asarray(a, float), np.asarray(y, float); r = prof(y); e = .02; dr = (prof(np.clip(y+e, 0, H))-prof(np.clip(y-e, 0, H)))/(2*e); n = np.stack([np.sin(a), -dr, -np.cos(a)], -1); n = unit(n); return np.stack([r*np.sin(a), y+Y0, -r*np.cos(a)], -1)+n*np.asarray(h)[..., None]
S = dict(
    Fire=dict(up=tri('FFE9B4 FFD08A F5A860'), low=tri('E2503A C73A2E 8E2230'), cap=tri('FF9A52 F2702F C94A28'), band=tri('F6CE74 D29A3E 8A5722'), deep=rgb('6E1A22'), a=[tri('D93A2B C02C2A 8E1C28'), tri('FF8A35 FF6A2A D9452A'), tri('FFE27A FFC23D FF9F33')], ink=rgb('4A1420'), nest=[tri('A8553A 84392C 592220'), tri('FF8A45 E85A30 B0342A')], fin=tri('FFD65C FFB03A F07A2F')),
    Wind=dict(up=tri('F6FFFA D4F7EA 9ADCCB'), low=tri('4FCBB5 2BA99B 187A78'), cap=tri('A4F0DA 62D9BF 2FAAA0'), band=tri('F0FAAE BFE36B 7DB548'), deep=rgb('135E60'), a=[tri('5FD6C6 2CB0A6 198686'), tri('C4F8E8 7BE0CF 3BB4AB'), tri('FFFFFF F2FFFB B2F0E2')], ink=rgb('0F3D46'), nest=[tri('B9C98A 8DA45C 5D7540'), tri('E8F6A8 BFE36B 7DB548')], fin=tri('FFFFFF D4FAEF 8FE0D3')),
    Ice=dict(up=tri('F4FBFF CFEBFB 93C6EC'), low=tri('6FB4EA 4A8FD6 2F63AC'), cap=tri('FFFFFF F1F5FF C6D0F4'), band=tri('EDEBFF C3BBF8 8E84DC'), deep=rgb('2A4C94'), a=[tri('7FC3F0 5AA5E0 3E7FC4'), tri('E4F6FF B4DFFA 7FB2EA'), tri('FFFFFF E6E0FF B7ABF4')], ink=rgb('16305C'), nest=[tri('B9C8EC 8A9FD6 5A6CB0'), tri('FFFFFF DCE8FF A3B8EC')], fin=tri('FFFFFF E6E0FF B7ABF4')),
    Storm=dict(up=tri('CDBBFF A68CF4 7657D2'), low=tri('6A49C8 4A2F98 2C1A66'), cap=tri('8E6BE8 6F4CCB 4B2FA0'), band=tri('FFE98A FFC93A C98A24'), deep=rgb('2C1A66'), a=[tri('5B3BB0 4A2F98 35217A'), tri('FFD445 FFC233 E8982C'), tri('FFFDDC FFF08A FFD040')], ink=rgb('24124F'), nest=[tri('8A5A9C 643A7C 40225A'), tri('FFE45C FFC93A E09A2C')], fin=tri('FFE45C FFC93A E09A2C')))
NP = 9
class Egg:
    def __init__(s, el):
        s.el = el; s.k = S[el]; rng = np.random.default_rng(7); s.c = [(0, .50)]+[(a, y) for a, y in ((.35, 1.55), (2.35, 1.45), (4.35, 1.65))]+[(a, y) for a, y in ((-.55, 2.75), (.85, 2.95), (2.2, 2.7), (3.75, 2.9))]+[(.25, 3.68)]; s.cen = np.array([on(a, y) for a, y in s.c]); s.cen[0] = [0, Y0, 0]
        s.o = Orn([('Root', -1, (0, Y0, 0))]+[(f'P{i+1}', 0, tuple(p*[.62, 1, .62])) for i, p in enumerate(s.cen)]); s.o.perface = True; s.shell(rng); s.band(); getattr(s, el.lower())(); s.crack()
    def piece(s, P):
        """mảnh vỏ chứa điểm P; đường ranh gợn để vết nứt ngoằn ngoèo"""
        P = np.asarray(P, float); d = np.linalg.norm(P[:, None]-s.cen[None], axis=2)*np.array([.80, 1, 1, 1, 1, 1, 1, 1, .95]); w = .16*np.sin(P@np.array([[4.1, 7.3, 2.2, 5.7, 3.1, 6.4, 8.2, 4.9, 5.5], [6.3, 3.8, 8.1, 4.4, 7.2, 5.1, 3.3, 6.9, 4.2], [5.2, 6.6, 4.7, 7.9, 6.1, 3.7, 7.0, 5.8, 8.3]])); return (d+w).argmin(1)
    def add(s, V, F, C, ol=0): V = np.asarray(V, float); F = np.asarray(F); k = s.piece(V[F].mean(1))+1; s.o.add(V, F, C, k, ol); s.o.P[-1] = (*s.o.P[-1][:3], k, ol)
    def solid(s, V, F, C, ol=.028):            # khối nổi: đi trọn theo một mảnh
        V = np.asarray(V, float); F = np.asarray(F); k = np.full(len(F), s.piece(V.mean(0)[None])[0]+1); s.o.add(V, F, C, k, ol); s.o.P[-1] = (*s.o.P[-1][:3], k, ol)
    def shell(s, rng):
        k = s.k; ys = np.array([.0, .10, .28, .50, .74, .98, 1.17, 1.34, 1.52, 1.70, 1.88, 2.05, 2.24, 2.46, 2.68, 2.90, 3.10, 3.30, 3.48, 3.62, 3.71, H]); n = 26; P = []; I = []
        for i, y in enumerate(ys):
            m = 1 if i in (0, len(ys)-1) else n; a = 2*np.pi*(np.arange(m)+.5*(i % 2)+(rng.uniform(-.22, .22, m) if m > 1 else 0))/m; I.append(np.arange(m)+len(P)); lock = 5 <= i <= 11 or y > 3.2 or y < .3; P += list(on(a, np.full(m, y)+(0 if lock else rng.uniform(-.05, .05, m))))
        P = np.array(P); F = []; row = []
        for i in range(len(ys)-1):
            A, B = I[i], I[i+1]
            for j in range(n):
                q = (j+1) % n
                if len(A) == 1: t = [(A[0], B[j], B[q])]
                elif len(B) == 1: t = [(A[j], B[0], A[q])]
                elif i % 2 == 0: t = [(A[j], B[j], A[q]), (B[j], B[q], A[q])]
                else: t = [(A[j], B[j], B[q]), (A[j], B[q], A[q])]
                F += t; row += [i]*len(t)
        F = np.array(F); row = np.array(row); nn = np.cross(P[F[:, 1]]-P[F[:, 0]], P[F[:, 2]]-P[F[:, 0]]); bad = (nn*(P[F].mean(1)-[0, Y0+H/2, 0])).sum(1) < 0; F[bad] = F[bad][:, ::-1]
        t = np.where(row > 14, 0, np.where(row > 7, 1, 2)); C = np.array([(k['low'][min(2, max(0, 3-int(r//2)))] if r < 5 else k['deep'] if r < 11 else k['up'][0 if r > 16 else 1 if r > 13 else 2]) for r in row]); s.P0, s.F0 = P, F
        s.add(P, F, C, .040); c = np.array([0, Y0+H/2, 0]); s.k0 = s.piece(P[F].mean(1)); Q = c+(P-c)*.95; inn = np.array([mix(k['up'][0], [1, 1, 1], .5), k['up'][1]])[(row % 2)]
        s.add(Q, F[:, ::-1], inn); s.o.P[-1] = (*s.o.P[-1][:3], s.k0+1, 0)
        E = {}
        for f, t3 in enumerate(F):
            for a, b in ((0, 1), (1, 2), (2, 0)): E.setdefault(tuple(sorted((t3[a], t3[b]))), []).append(f)
        s.seam = [(e, f) for e, f in E.items() if len(f) == 2 and s.k0[f[0]] != s.k0[f[1]]]; W = []; T = []; K = []
        for (a, b), fs in s.seam:                 # thành vỏ dày ở mép vỡ
            for f in fs:
                m = P[F[f]].mean(0); o = len(W); W += [P[a], P[b], Q[b], Q[a]]; q = [(o, o+1, o+2), (o, o+2, o+3)]; nn = np.cross(P[b]-P[a], Q[b]-P[a]); q = q if nn@(m-P[a]) < 0 else [x[::-1] for x in q]; T += q; K += [s.k0[f]+1]*2
        s.o.add(W, T, k['up'][0], np.array(K), 0); s.o.P[-1] = (*s.o.P[-1][:3], np.array(K), 0)
    def lay(s, a, y, shape, h, col, rot_=0., cx=0.):
        """dán hình phẳng (đơn vị stud) lên vỏ quanh (a, y)"""
        q = np.asarray(shape, float); c, sn = np.cos(rot_), np.sin(rot_); q = np.r_[[q.mean(0) if cx is None else [cx, 0]], q]; q = np.c_[q[:, 0]*c+q[:, 1]*sn, -q[:, 0]*sn+q[:, 1]*c]; r = max(float(prof(y)), .25); V = on(a+q[:, 0]/r, np.clip(y+q[:, 1], .02, H-.02), np.full(len(q), h)); m = len(q)-1; F = np.array([(0, 1+i, 1+(i+1) % m) for i in range(m)]); n = np.cross(V[F[:, 1]]-V[0], V[F[:, 2]]-V[0]).sum(0); F = F if n@(V[0]-[0, Y0+H/2, 0]) > 0 else F[:, ::-1]; k = np.full(m, s.piece(V[:1])[0]+1); s.o.add(V, F, col, k, 0); s.o.P[-1] = (*s.o.P[-1][:3], k, 0)
    def hoop(s, y0, y1, h, cols, n=26):
        """vành nổi quanh vỏ"""
        a = 2*np.pi*np.arange(n)/n; ys = [y0-.02, y0, y1, y1+.02]; hs = [-.02, h, h, -.02]; V = np.concatenate([on(a, np.full(n, y), np.full(n, q)) for y, q in zip(ys, hs)]); F = []; C = []
        for i in range(3):
            for j in range(n): q = (j+1) % n; F += [(i*n+j, i*n+n+j, i*n+n+q), (i*n+j, i*n+n+q, i*n+q)]; C += [cols[(1 if j % 13 in (2, 3, 4, 5, 6, 7) else 0) if i == 1 else 2]]*2
        F = np.array(F); f = F[0]; F = F if np.cross(V[f[1]]-V[f[0]], V[f[2]]-V[f[0]])@(V[f[0]]*[1, 0, 1]) > 0 else F[:, ::-1]; s.add(V, F, np.array(C))
    def band(s):                                # băng Đông Sơn: hai vành, răng cưa, chim Lạc bay vòng quanh, sao ở mặt trước và sau
        k = s.k; B = k['band']; lt = mix(B[0], [1, 1, 1], .3); s.hoop(.97, 1.08, .045, B); s.hoop(1.96, 2.07, .045, B); n = 26
        for i in range(n):
            a = 2*np.pi*(i+.5)/n; w = 2*np.pi*1.45/n*.46
            for y, sg in ((1.12, 1), (1.92, -1)): s.lay(a, y, [(-w, 0), (w, 0), (0, .15*sg)], .020, B[1])
        bird = np.array([(-.34, .02), (-.20, .055), (-.15, .10), (-.10, .055), (-.02, .06), (.06, .22), (.17, .20), (.10, .05), (.22, .03), (.36, .10), (.36, -.03), (.20, -.045), (.02, -.05), (-.12, -.02), (-.2, .015)])
        for a in [.62, 1.12, 1.62, 2.12, 2.62]+[3.66, 4.16, 4.66, 5.16, 5.66]:
            q = bird*1.05; r = 1.48
            V = on(a+np.r_[0.02, q[:, 0]]/r, 1.50+np.r_[.0, q[:, 1]], np.full(16, .024)); F = [(0, 1+i, 1+(i+1) % 15) for i in range(15)]; F = np.array(F); f = F[3]; F = F if np.cross(V[f[1]]-V[f[0]], V[f[2]]-V[f[0]])@(V[0]*[1, 0, 1]) > 0 else F[:, ::-1]; kk = np.full(len(F), s.piece(V[:1])[0]+1); s.o.add(V, F, B[0], kk, 0); s.o.P[-1] = (*s.o.P[-1][:3], kk, 0); s.lay(a-.215, 1.522, disc(.016, 5), .034, k['ink'])
        for a in (0, np.pi):
            s.lay(a, 1.52, disc(.50, 20), .050, B[2]); s.lay(a, 1.52, disc(.455, 20), .056, B[1]); s.lay(a, 1.52, disc(.375, 20), .062, k['deep']); s.lay(a, 1.52, star(.35, .15, 12), .068, lt); s.lay(a, 1.52, disc(.11, 12), .074, k['a'][1][1])
    def leaf(s, a, y, L_, w, cols, cuts, lift, lean=0., th=.075, n=7, p=.8, a0=.12):
        """khối lá / ngọn lửa ốp theo vỏ, chóp vểnh ra"""
        t = np.linspace(0, 1, n); aa = a+lean*np.sin(t*np.pi*.85)*t/max(float(prof(y)), .5); yy = np.clip(y+L_*t, .05, H-.04); P = on(aa, yy, .01+lift*t**2.2); N = unit(P-on(aa, yy, -.3)); W = w*np.sin(np.pi*(a0+(1-a0)*t))**p; W[-1] = 0; V, F, C = loft(P, N, W, th*np.sqrt(np.clip(1-t**2, 0, 1)), lambda i, q: np.array([i, 0, 0.]), 6, 1.1); i = np.round(C[:, 0, 0]).astype(int); nn = unit(np.cross(V[F[:, 1]]-V[F[:, 0]], V[F[:, 2]]-V[F[:, 0]]))@L; tn = np.where(nn > .4, 0, np.where(nn > -.35, 1, 2)); C = np.array([cols[int(np.searchsorted(cuts, (x+.5)/(n-1)))][q] for x, q in zip(i, tn)]); s.solid(V, F, C)
    def shine(s):
        for q, dy in (([(-.10, -.38), (.02, -.40), (.12, -.05), (.14, .22), (.02, .16), (-.08, -.10)], 0), ([(-.02, .30), (.12, .30), (.14, .42), (.04, .42)], .02)): s.lay(-.72, 2.62+dy, np.array(q)*1.1, .012, mix(s.k['up'][0], [1, 1, 1], .75))
    def fire(s):                                # lửa liếm lên từ băng, chỏm than
        A = s.k['a']; s.shine()
        for i in range(9):
            a = 2*np.pi*(i+.5)/9; b = i % 3; s.leaf(a, 2.02, (1.18, .84, 1.02)[b], .27, [A[0], A[1], A[2]], [.42, .76], .16, (.30, -.26, .24)[b]); s.leaf(a+.02, 2.02, (.66, .44, .56)[b], .13, [A[1], A[2]], [.5], .10, (.17, -.13, .13)[b], .14)
        for i in range(9): a = 2*np.pi*i/9; s.leaf(a, 2.02, .40, .15, [A[1], A[2]], [.55], .10, .10)
        for i in range(5): s.leaf(2*np.pi*i/5+.3, 3.36, .36, .17, [s.k['cap'], A[2]], [.6], .30, .10)
        for a, y, r in ((.45, 3.05, .05), (1.9, 3.15, .06), (3.3, 3.0, .05), (-.35, 3.25, .045), (4.7, 3.2, .055), (.9, .62, .05), (-.8, .55, .045), (2.6, .6, .05), (4.0, .66, .05)): s.lay(a, y, star(r*1.5, r*.7, 4), .016, A[2][0] if y < 1 else A[1][1])
    def swirl(s, a, y, Rr, w, turns, a0, cols, h=.05, sg=1, stem=0., m=13):
        t = np.linspace(0, 1, m); ph = a0+sg*t*turns*2*np.pi; r = Rr*(1-.84*t); X = np.c_[r*np.cos(ph), r*np.sin(ph)]
        if stem: d = np.array([-np.sin(a0), np.cos(a0)])*sg; X = np.r_[X[0]-d*np.linspace(stem, stem/3, 3)[:, None]-np.array([np.cos(a0), np.sin(a0)])*(np.linspace(.35, 0, 3)[:, None]*stem), X]
        m = len(X); t = np.linspace(0, 1, m); P = on(a+X[:, 0]/max(float(prof(y)), .5), np.clip(y+X[:, 1], .05, H-.04), np.full(m, h*.6)); N = unit(P-on(a+X[:, 0]/max(float(prof(y)), .5), np.clip(y+X[:, 1], .05, H-.04), np.full(m, -.3))); W = w*np.interp(t, [0, .25, .7, 1], [.25, 1.05, .9, .55]); V, F, C = loft(P, N, W, h*np.interp(t, [0, .3, 1], [.6, 1, 1]), lambda i, q: np.array([i, 0, 0.]), 5, .9); i = np.round(C[:, 0, 0]).astype(int); nn = unit(np.cross(V[F[:, 1]]-V[F[:, 0]], V[F[:, 2]]-V[F[:, 0]]))@L; tn = np.where(nn > .35, 0, np.where(nn > -.4, 1, 2)); s.solid(V, F, np.array([cols[min(int(x/(m-1)*len(cols)), len(cols)-1)][q] for x, q in zip(i, tn)]))
    def wind(s):                                # mây cuộn chạm đình chùa, lá trúc
        A = s.k['a']; s.shine()
        for i in range(5): a = 2*np.pi*i/5+.32; s.swirl(a, 2.58, .36, .105, 1.35, np.pi*1.05, [A[0], A[1], A[2]], .085, -1, .55); s.swirl(a+.66, 2.36, .20, .066, 1.15, -.1, [A[0], A[1]], .070, 1, .36); s.swirl(a+.62, 3.02, .20, .066, 1.2, np.pi, [A[1], A[2]], .070, -1, .30)
        for i in range(3): s.swirl(2*np.pi*i/3+.2, 3.47, .20, .062, 1.1, np.pi, [s.k['cap'], A[2]], .080, -1, .22)
        for i in range(6):
            a = 2*np.pi*i/6+.25
            for ln in (-.20, .10): s.leaf(a+ln*.5, .42, .46, .075, [s.k['band']], [], .05, ln, .035, 5, .9)
    def ice(s):                                 # mũ băng nhỏ giọt thạch nhũ, tinh thể mọc quanh băng
        A = s.k['a']; n = 14; a = 2*np.pi*np.arange(2*n)/(2*n); d = [.62, .30, .92, .26, .52, .34, .80, .24, .56, .30, 1.0, .28, .60, .34]; ys = np.array([3.16 if i % 2 else 3.16-d[i//2]*.62 for i in range(2*n)])
        for q, h, c in ((0, .050, s.k['cap']),):
            rows = [on(a, ys, np.where(np.arange(2*n) % 2, .05, .07)), on(a, np.full(2*n, 3.24), np.full(2*n, .10)), on(a, np.full(2*n, 3.48), np.full(2*n, .10)), on(a, np.full(2*n, 3.66), np.full(2*n, .09))]; V = np.concatenate(rows+[[[0, Y0+H+.09, 0]]]); F = []; C = []
            for i in range(3):
                for j in range(2*n): k = (j+1) % (2*n); F += [(i*2*n+j, i*2*n+2*n+j, i*2*n+2*n+k), (i*2*n+j, i*2*n+2*n+k, i*2*n+k)]; C += [c[2-i] if i else (c[1] if j % 4 < 2 else c[2])]*2
            for j in range(2*n): F.append((6*n+j, 8*n, 6*n+(j+1) % (2*n))); C.append(c[0])
            F = np.array(F); nn = np.cross(V[F[:, 1]]-V[F[:, 0]], V[F[:, 2]]-V[F[:, 0]]); b = (nn*(V[F].mean(1)-[0, Y0+H/2, 0])).sum(1) < 0; F[b] = F[b][:, ::-1]; s.add(V, F, np.array(C), .026)
        for i in range(10):
            a = 2*np.pi*i/10+.31; b = i % 2; s.leaf(a, 2.03, (.62, .38)[b], (.17, .13)[b], [A[0], A[1], A[2]], [.3, .7], (.34, .22)[b], 0, .13, 5, .55, .22)
            if b == 0: s.leaf(a+.17, 2.03, .34, .10, [A[1], A[2]], [.5], .22, .06, .09, 5, .55, .22)
        for a, y, r in ((.30, 2.80, .20), (1.75, 2.72, .15), (3.4, 2.80, .19), (4.75, 2.7, .15), (.95, .55, .13), (-.95, .55, .13), (2.7, .56, .13), (3.9, .56, .13)): s.lay(a, y, star(r, r*.34, 6), .018, A[2][0] if y < 1 else A[0][1]); s.lay(a, y, star(r*.42, r*.2, 6), .026, A[2][1])
    def storm(s):                               # tia chớp nổi từ chỏm xuống, vành đinh trống
        A = s.k['a']; s.shine()
        for i in range(6):
            a = 2*np.pi*i/6+.52; q = 1.0 if i % 2 == 0 else .72; Z = np.array([(-.02, 0), (.30, .42), (.08, .42), (.24, 1), (-.26, .46), (-.04, .46), (-.24, .06)])*[.95*q, -1.16*q]; y = 3.34; r = 1.05
            f = on(a+Z[:, 0]/r, y+Z[:, 1], np.full(7, .10)); g = on(a+Z[:, 0]/r, y+Z[:, 1], np.full(7, -.03)); m = on(np.array([a]), np.array([y-.5*q]), np.array([.12])); V = np.r_[f, g]; F = []; C = []
            for x in ((0, 1, 2), (0, 2, 5), (0, 5, 6), (2, 3, 5), (3, 4, 5)): F.append(x); C.append(A[2][1] if x != (3, 4, 5) else A[1][1])
            for j in range(7): k = (j+1) % 7; F += [(j, 7+j, 7+k), (j, 7+k, k)]; C += [A[1][2]]*2
            V = np.array(V); F = np.array(F); c = V.mean(0); nn = np.cross(V[F[:, 1]]-V[F[:, 0]], V[F[:, 2]]-V[F[:, 0]]); o = unit(c*[1, 0, 1]+[0, .2, 0])
            F[:5] = [t if x@o > 0 else t[::-1] for t, x in zip(F[:5], nn[:5])]; vol = nn[5]@(V[F[5]].mean(0)-(V[0]+V[1]+V[7])/3); e = V[1]-V[0]; F[5:] = F[5:] if np.cross(V[7]-V[0], e)@o*0+np.sign(np.cross(f[1]-f[0], f[2]-f[0])@o) < 0 else F[5:][:, ::-1]; s.solid(V, F, np.array(C))
        for i in range(12): a = 2*np.pi*i/12; V, F, C = ball(.075, [A[2][0], A[1][0], A[1][1]], on(a, 2.20, .02), 6, 4); s.solid(V, F, C, .018)
        V, F, C = lathe([(0, .17), (.30, .10), (.52, -.05), (.56, -.16)], 10, s.k['cap']); s.solid(V+np.array([0, Y0+H, 0]), F, C); [s.solid(*(lambda v, f, c: (v, f, c))(*ball(.07, [A[2][0], A[1][0], A[1][1]], (.42*np.sin(a), Y0+H+.03, .42*np.cos(a)), 6, 4)), .016) for a in np.arange(5)*2*np.pi/5]
        for i in range(8): s.lay(2*np.pi*i/8+.39, .56, np.array([(-.02, .20), (.12, .02), (.03, .02), (.08, -.20), (-.12, .02), (-.02, .02), (-.10, .18)]), .018, A[1][1])
    def crack(s):                               # ba nấc nứt: lan từ mặt trước phía trên
        P = s.P0; src = on(np.array([-.12]), np.array([2.75]))[0]; mid = np.array([(P[a]+P[b])/2 for (a, b), _ in s.seam]); d = np.linalg.norm(mid-src, axis=1); order = np.argsort(d); m = len(order); lv = np.zeros(m, int); lv[order[int(m*.22):]] = 1; lv[order[int(m*.58):]] = 2; s.cr = []
        c = np.array([0, Y0+H/2, 0])
        for q, w in ((0, .034), (1, .027), (2, .022)):       # nét sáng trên nền viền tối, khớp nối bằng đĩa tròn
            o = Orn(); ends = set()
            for i in np.where(lv == q)[0]:
                a, b = (P[x] for x in s.seam[i][0]); n = unit((a+b)/2-c); sd = np.cross(n, unit(b-a)); ends |= set(s.seam[i][0])
                for k, h, col in ((w+.026, .118, s.k['ink']*.6), (w, .132, [1, 1, 1])): V = np.array([a+sd*k, b+sd*k, b-sd*k, a-sd*k])+n*h; F = np.array([(0, 1, 2), (0, 2, 3)]); F = F if np.cross(V[1]-V[0], V[2]-V[0])@n > 0 else F[:, ::-1]; o.add(V, F, col, 0, 0)
            for x in ends:
                n = unit(P[x]-c); t = unit(np.cross(n, [.3, 1, .2])); u = np.cross(n, t)
                for k, h, col in ((w+.026, .119, s.k['ink']*.6), (w*1.25, .133, [1, 1, 1])): V = np.r_[[P[x]], P[x]+(np.outer(np.cos(np.arange(6)*np.pi/3), t)+np.outer(np.sin(np.arange(6)*np.pi/3), u))*k]+n*h; F = np.array([(0, 1+j, 1+(j+1) % 6) for j in range(6)]); F = F if np.cross(V[1]-V[0], V[2]-V[0])@n > 0 else F[:, ::-1]; o.add(V, F, col, 0, 0)
            s.cr.append(o)
    def nest(s):                                # ổ chạm: bệ tròn, vành răng cưa, hai lớp cánh sen
        o = Orn(); k = s.k; N, Pt = k['nest']; B = k['band']; o.add(*lathe([(1.12, .66), (1.42, .60), (1.50, .50), (1.36, .42), (1.44, .16), (1.62, .10), (1.62, 0)], 20, col=lambda i, j, t: N[min(t, 1)] if i in (0,) else B[t] if i in (1, 4) else N[2] if i == 2 else N[t]), 0, .035)
        for i in range(20): a = 2*np.pi*(i+.5)/20; V, F, C = plate([(-.15, 0), (.15, 0), (0, .16)], .03, B[1], None, 0, back=False); o.add(V, F, C, 0, 0, rot('y', -np.degrees(a)), (1.425*np.sin(a), .19, -1.425*np.cos(a)))
        for lay, (n, L_, w, y, r, tilt, c) in enumerate(((10, .92, .36, .28, 1.18, 40, [N, Pt]), (10, .72, .30, .42, 1.12, 22, [Pt, k['fin']]))):
            for i in range(n):
                a = 2*np.pi*(i+.5*lay)/n; V, F, C = blade(L_, w, .085, c, [.62], curve_z=.10, n=6, seg=6, p=.62, a=.22); o.add(V, F, C, 0, .030, rot('y', -np.degrees(a))@rot('x', -tilt), (r*np.sin(a), y, -r*np.cos(a)))
        return o
    def out(s):
        core = Orn(); V, F, _ = lathe([(0, .5)]+[(np.sin(x), .5*np.cos(x)) for x in np.linspace(0, np.pi, 9)[1:-1]]+[(0, -.5)], 14, tri('FFFFFF FFFFFF FFFFFF')); core.add(V*[1.22, 3.35, 1.22]+[0, Y0+H/2-.05, 0], F, [1, 1, 1], 0, 0); g = Orn(); g.add(*lathe([(1.40, .63), (1.52, .60), (1.40, .57)], 22, tri('FFFFFF FFFFFF FFFFFF')), 0, 0)
        white = [1, 1, 1]; s.o.export('Egg'+s.el, s.k['ink'], dict(nest=(s.nest(), s.k['ink']), crack1=(s.cr[0], white), crack2=(s.cr[1], white), crack3=(s.cr[2], white), core=(core, white), ring=(g, white)))
if __name__ == '__main__':
    for e in sys.argv[1:] or S: Egg(e).out()
