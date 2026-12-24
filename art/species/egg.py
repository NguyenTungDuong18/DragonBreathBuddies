"""Bốn quả trứng: vỏ chia mảnh theo xương (P1..P9), ba nấc vết nứt, lõi sáng, ổ chạm. python3 art/species/egg.py [Fire Wind Ice Storm]
Vỏ vỡ theo từng tam giác nên lúc lành thì liền khít, lúc nứt thì mép răng cưa tự nhiên. Đáy ổ ở y = 0, trứng cao khoảng 4,1 stud.
Ngân sách: tối đa 6.000 tam giác mỗi trứng (cộng mọi phần, kể cả nét viền lộn ngược); in ra khi dựng.
Bản 24/12: vỏ mượt (lưới đều, không nhấp nhô), vảy / hoa văn riêng từng hệ dán nổi khối bằng hai lớp, vết nứt là dải rộng sáng
trên viền tối nằm sát vỏ, mép vỏ dày, ổ nhiều lớp cánh sen. Mesh không xương (ổ, lõi, vành, vết nứt) vẽ đúng tọa độ gốc: xem EggView.luau."""
from kit import *
Y0, H, R0 = .30, 3.75, 1.46
BUDGET = 6000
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
NA, ROWS = 22, np.array([.0, .12, .34, .62, .95, 1.30, 1.65, 2.00, 2.34, 2.68, 2.98, 3.26, 3.50, 3.69, 3.85, H])   # lưới vỏ: 22 cột x 16 hàng, đều nên vỏ mượt
class Egg:
    def __init__(s, el):
        s.el = el; s.k = S[el]; s.c = [(0, .50)]+[(a, y) for a, y in ((.35, 1.55), (2.35, 1.45), (4.35, 1.65))]+[(a, y) for a, y in ((-.55, 2.75), (.85, 2.95), (2.2, 2.7), (3.75, 2.9))]+[(.25, 3.68)]; s.cen = np.array([on(a, y) for a, y in s.c]); s.cen[0] = [0, Y0, 0]
        s.o = Orn([('Root', -1, (0, Y0, 0))]+[(f'P{i+1}', 0, tuple(p*[.62, 1, .62])) for i, p in enumerate(s.cen)]); s.o.perface = True; s.shell(); s.band(); getattr(s, el.lower())(); s.crack()
    def piece(s, P):
        """mảnh vỏ chứa điểm P; đường ranh gợn để vết nứt ngoằn ngoèo"""
        P = np.asarray(P, float); d = np.linalg.norm(P[:, None]-s.cen[None], axis=2)*np.array([.80, 1, 1, 1, 1, 1, 1, 1, .95]); w = .16*np.sin(P@np.array([[4.1, 7.3, 2.2, 5.7, 3.1, 6.4, 8.2, 4.9, 5.5], [6.3, 3.8, 8.1, 4.4, 7.2, 5.1, 3.3, 6.9, 4.2], [5.2, 6.6, 4.7, 7.9, 6.1, 3.7, 7.0, 5.8, 8.3]])); return (d+w).argmin(1)
    def add(s, V, F, C, ol=0): V = np.asarray(V, float); F = np.asarray(F); k = s.piece(V[F].mean(1))+1; s.o.add(V, F, C, k, ol); s.o.P[-1] = (*s.o.P[-1][:3], k, ol)
    def solid(s, V, F, C, ol=.028):            # khối nổi: đi trọn theo một mảnh
        V = np.asarray(V, float); F = np.asarray(F); k = np.full(len(F), s.piece(V.mean(0)[None])[0]+1); s.o.add(V, F, C, k, ol); s.o.P[-1] = (*s.o.P[-1][:3], k, ol)
    def deco(s, V, F, C, ol=0):                # mảng dán bất kỳ: tự lật mặt cho hướng ra ngoài, từng mặt theo mảnh của nó
        V = np.asarray(V, float); F = np.array(F); nn = np.cross(V[F[:, 1]]-V[F[:, 0]], V[F[:, 2]]-V[F[:, 0]]); bad = (nn*(V[F].mean(1)-[0, Y0+H/2, 0])).sum(1) < 0; F[bad] = F[bad][:, ::-1]; s.add(V, F, C, ol)
    def shell(s):
        k = s.k; n = NA; P = []; I = []
        for i, y in enumerate(ROWS):
            m = 1 if i in (0, len(ROWS)-1) else n; a = 2*np.pi*(np.arange(m)+.5*(i % 2))/m; I.append(np.arange(m)+len(P)); P += list(on(a, np.full(m, y)))
        P = np.array(P); F = []
        for i in range(len(ROWS)-1):
            A, B = I[i], I[i+1]
            for j in range(n):
                q = (j+1) % n
                if len(A) == 1: F += [(A[0], B[j], B[q])]
                elif len(B) == 1: F += [(A[j], B[0], A[q])]
                elif i % 2 == 0: F += [(A[j], B[j], A[q]), (B[j], B[q], A[q])]
                else: F += [(A[j], B[j], B[q]), (A[j], B[q], A[q])]
        F = np.array(F); nn = np.cross(P[F[:, 1]]-P[F[:, 0]], P[F[:, 2]]-P[F[:, 0]]); bad = (nn*(P[F].mean(1)-[0, Y0+H/2, 0])).sum(1) < 0; F[bad] = F[bad][:, ::-1]
        ym = P[F][:, :, 1].mean(1)-Y0; C = np.array([k['low'][2] if y < .25 else k['low'][1] if y < .6 else k['low'][0] if y < .95 else k['deep'] if y < 2.05 else k['up'][2] if y < 2.8 else k['up'][1] if y < 3.3 else k['up'][0] for y in ym]); s.P0, s.F0 = P, F
        s.add(P, F, C, .034); c = np.array([0, Y0+H/2, 0]); s.k0 = s.piece(P[F].mean(1)); Q = c+(P-c)*.95; inn = np.array([mix(k['up'][0], [1, 1, 1], .55) if y > 1.2 else mix(k['up'][1], [1, 1, 1], .35) for y in ym])
        s.add(Q, F[:, ::-1], inn); s.o.P[-1] = (*s.o.P[-1][:3], s.k0+1, 0)
        E = {}
        for f, t3 in enumerate(F):
            for a, b in ((0, 1), (1, 2), (2, 0)): E.setdefault(tuple(sorted((t3[a], t3[b]))), []).append(f)
        s.seam = [(e, f) for e, f in E.items() if len(f) == 2 and s.k0[f[0]] != s.k0[f[1]]]; W = []; T = []; K = []
        for (a, b), fs in s.seam:                 # thành vỏ dày ở mép vỡ, sáng như ruột trứng
            for f in fs:
                m = P[F[f]].mean(0); o = len(W); W += [P[a], P[b], Q[b], Q[a]]; q = [(o, o+1, o+2), (o, o+2, o+3)]; nn = np.cross(P[b]-P[a], Q[b]-P[a]); q = q if nn@(m-P[a]) < 0 else [x[::-1] for x in q]; T += q; K += [s.k0[f]+1]*2
        s.o.add(W, T, mix(k['up'][0], [1, 1, .9], .7), np.array(K), 0); s.o.P[-1] = (*s.o.P[-1][:3], np.array(K), 0)
    def lay(s, a, y, shape, h, col, rot_=0., cx=0.):
        """dán hình phẳng (đơn vị stud) lên vỏ quanh (a, y)"""
        q = np.asarray(shape, float); c, sn = np.cos(rot_), np.sin(rot_); q = np.r_[[q.mean(0) if cx is None else [cx, 0]], q]; q = np.c_[q[:, 0]*c+q[:, 1]*sn, -q[:, 0]*sn+q[:, 1]*c]; r = max(float(prof(y)), .25); V = on(a+q[:, 0]/r, np.clip(y+q[:, 1], .02, H-.02), np.full(len(q), h)); m = len(q)-1; F = np.array([(0, 1+i, 1+(i+1) % m) for i in range(m)]); n = np.cross(V[F[:, 1]]-V[0], V[F[:, 2]]-V[0]).sum(0); F = F if n@(V[0]-[0, Y0+H/2, 0]) > 0 else F[:, ::-1]; k = np.full(m, s.piece(V[:1])[0]+1); s.o.add(V, F, col, k, 0); s.o.P[-1] = (*s.o.P[-1][:3], k, 0)
    def emboss(s, a, y, shape, h, cols, rot_=0.):
        """dán nổi hai lớp (viền tối bên dưới, mặt sáng nhỏ hơn bên trên) cho cảm giác vảy / khắc nổi chỉ với ít tam giác"""
        q = np.asarray(shape, float); s.lay(a, y, q*1.0, h, cols[0], rot_); s.lay(a, y, q*.68, h+.022, cols[1], rot_)
    def ribbon(s, a, y, pts, wid, h, col):
        """dải cong dán lên vỏ: pts (m,2) stud quanh (a, y), wid độ rộng từng điểm"""
        pts = np.asarray(pts, float); m = len(pts); t = np.gradient(pts, axis=0); t = t/(np.linalg.norm(t, axis=1, keepdims=True)+1e-9); nr = np.c_[-t[:, 1], t[:, 0]]; wid = np.asarray(wid, float)
        L = pts+nr*wid[:, None]/2; R = pts-nr*wid[:, None]/2; r = max(float(prof(y)), .5)
        def P2(q): return on(a+q[:, 0]/r, np.clip(y+q[:, 1], .04, H-.04), np.full(len(q), h))
        V = np.r_[P2(L), P2(R)]; F = []
        for i in range(m-1): F += [(i, m+i, m+i+1), (i, m+i+1, i+1)]
        s.deco(V, F, col)
    def hoop(s, y0, y1, h, cols, n=22):
        """vành nổi quanh vỏ"""
        a = 2*np.pi*np.arange(n)/n; ys = [y0-.02, y0, y1, y1+.02]; hs = [-.02, h, h, -.02]; V = np.concatenate([on(a, np.full(n, y), np.full(n, q)) for y, q in zip(ys, hs)]); F = []; C = []
        for i in range(3):
            for j in range(n): q = (j+1) % n; F += [(i*n+j, i*n+n+j, i*n+n+q), (i*n+j, i*n+n+q, i*n+q)]; C += [cols[(1 if j % 11 in (1, 2, 3, 4, 5, 6) else 0) if i == 1 else 2]]*2
        F = np.array(F); f = F[0]; F = F if np.cross(V[f[1]]-V[f[0]], V[f[2]]-V[f[0]])@(V[f[0]]*[1, 0, 1]) > 0 else F[:, ::-1]; s.add(V, F, np.array(C))
    def band(s):                                # băng Đông Sơn: hai vành, răng cưa, chim Lạc bay vòng quanh, sao ở mặt trước và sau
        k = s.k; B = k['band']; lt = mix(B[0], [1, 1, 1], .3); s.hoop(.97, 1.08, .045, B); s.hoop(1.96, 2.07, .045, B); n = 20
        for i in range(n):
            a = 2*np.pi*(i+.5)/n; w = 2*np.pi*1.45/n*.46
            for y, sg in ((1.12, 1), (1.92, -1)): s.lay(a, y, [(-w, 0), (w, 0), (0, .15*sg)], .020, B[1])
        bird = np.array([(-.34, .02), (-.20, .055), (-.15, .10), (-.10, .055), (-.02, .06), (.06, .22), (.17, .20), (.10, .05), (.22, .03), (.36, .10), (.36, -.03), (.20, -.045), (.02, -.05), (-.12, -.02), (-.2, .015)])
        for a in [.78, 1.38, 1.98, 2.58]+[3.92, 4.52, 5.12, 5.72]:
            q = bird*1.05; r = 1.48
            V = on(a+np.r_[0.02, q[:, 0]]/r, 1.50+np.r_[.0, q[:, 1]], np.full(16, .024)); F = [(0, 1+i, 1+(i+1) % 15) for i in range(15)]; F = np.array(F); f = F[3]; F = F if np.cross(V[f[1]]-V[f[0]], V[f[2]]-V[f[0]])@(V[0]*[1, 0, 1]) > 0 else F[:, ::-1]; kk = np.full(len(F), s.piece(V[:1])[0]+1); s.o.add(V, F, B[0], kk, 0); s.o.P[-1] = (*s.o.P[-1][:3], kk, 0)
        for a in (0, np.pi):
            s.lay(a, 1.52, disc(.50, 16), .050, B[2]); s.lay(a, 1.52, disc(.44, 16), .056, B[1]); s.lay(a, 1.52, disc(.37, 16), .062, k['deep']); s.lay(a, 1.52, star(.35, .15, 10), .068, lt); s.lay(a, 1.52, disc(.11, 8), .074, k['a'][1][1])
    def leaf(s, a, y, L_, w, cols, cuts, lift, lean=0., th=.075, n=5, p=.8, a0=.12, seg=4, ol=.028):
        """khối lá / ngọn lửa ốp theo vỏ, chóp vểnh ra"""
        t = np.linspace(0, 1, n); aa = a+lean*np.sin(t*np.pi*.85)*t/max(float(prof(y)), .5); yy = np.clip(y+L_*t, .05, H-.04); P = on(aa, yy, .01+lift*t**2.2); N = unit(P-on(aa, yy, -.3)); W = w*np.sin(np.pi*(a0+(1-a0)*t))**p; W[-1] = 0; V, F, C = loft(P, N, W, th*np.sqrt(np.clip(1-t**2, 0, 1)), lambda i, q: np.array([i, 0, 0.]), seg, 1.1); i = np.round(C[:, 0, 0]).astype(int); nn = unit(np.cross(V[F[:, 1]]-V[F[:, 0]], V[F[:, 2]]-V[F[:, 0]]))@L; tn = np.where(nn > .4, 0, np.where(nn > -.35, 1, 2)); C = np.array([cols[int(np.searchsorted(cuts, (x+.5)/(n-1)))][q] for x, q in zip(i, tn)]); s.solid(V, F, C, ol)
    def shine(s):
        for q, dy in (([(-.10, -.38), (.02, -.40), (.12, -.05), (.14, .22), (.02, .16), (-.08, -.10)], 0), ([(-.02, .30), (.12, .30), (.14, .42), (.04, .42)], .02)): s.lay(-.72, 2.62+dy, np.array(q)*1.1, .012, mix(s.k['up'][0], [1, 1, 1], .75))
    def fire(s):                                # ngọn lửa liếm lên từ băng, vảy lửa xếp so le trên mái, chỏm than
        A = s.k['a']; s.shine(); drop = np.array([(0, .20), (.10, .09), (.15, -.04), (.08, -.16), (-.08, -.16), (-.15, -.04), (-.10, .09)])
        for r_, (y, m) in enumerate(((2.36, 11), (2.76, 9), (3.14, 7), (3.48, 5))):
            for i in range(m): s.emboss(2*np.pi*(i+.5*(r_ % 2))/m, y, drop*(1.2-.1*r_), .022, [A[0][1], A[2][1] if r_ % 2 else A[1][1]])
        for i in range(6):
            a = 2*np.pi*(i+.5)/6; b = i % 3; s.leaf(a, 2.02, (1.18, .84, 1.02)[b], .29, [A[0], A[1], A[2]], [.42, .76], .16, (.30, -.26, .24)[b])
            s.leaf(a+np.pi/6, 2.02, (.56, .44, .5)[b], .15, [A[1], A[2]], [.5], .10, (.12, -.10, .1)[b], .06, 4, ol=.022)
        for i in range(3): s.leaf(2*np.pi*i/3+.3, 3.40, .34, .17, [s.k['cap'], A[2]], [.6], .30, .10, .06, 4, ol=.022)
    def wind(s):                                # mây cuộn chạm đình chùa, lá trúc
        A = s.k['a']; s.shine(); ink = s.k['ink']
        def swirl(a, y, Rr, w, turns, a0, sg, stem=0., m=11):
            t = np.linspace(0, 1, m); ph = a0+sg*t*turns*2*np.pi; r = Rr*(1-.84*t); X = np.c_[r*np.cos(ph), r*np.sin(ph)]
            if stem: d = np.array([-np.sin(a0), np.cos(a0)])*sg; X = np.r_[X[0]-d*np.linspace(stem, stem/3, 2)[:, None]-np.array([np.cos(a0), np.sin(a0)])*(np.linspace(.35, 0, 2)[:, None]*stem), X]
            m = len(X); t = np.linspace(0, 1, m); wd = w*np.interp(t, [0, .25, .7, 1], [.3, 1.05, .9, .5]); s.ribbon(a, y, X, wd+.055, .026, ink); s.ribbon(a, y, X, wd, .042, A[0][1] if y > 2.9 else A[0][0])
        for i in range(5): a = 2*np.pi*i/5+.32; swirl(a, 2.62, .36, .115, 1.05, np.pi, -1, .55); swirl(a+.66, 2.34, .20, .075, .9, 0, 1, .3, 9)
        for i in range(5): swirl(2*np.pi*i/5+.95, 3.0, .20, .07, 1.0, np.pi, -1, .28, 9)
        for i in range(3): swirl(2*np.pi*i/3+.2, 3.5, .16, .06, .9, np.pi, -1, .2, 8)
        for i in range(6):
            a = 2*np.pi*i/6+.25
            for ln in (-.20, .10): s.leaf(a+ln*.5, .42, .46, .075, [s.k['band']], [], .05, ln, .035, 4, .9, seg=3, ol=.022)
    def ice(s):                                 # mũ băng nhỏ giọt thạch nhũ, tinh thể mọc quanh băng, hoa sương lục giác
        A = s.k['a']; n = 10; a = 2*np.pi*np.arange(2*n)/(2*n); d = [.62, .30, .92, .26, .52, .34, .80, .24, .56, .30]; ys = np.array([3.16 if i % 2 else 3.16-d[i//2]*.62 for i in range(2*n)])
        c = s.k['cap']; rows = [on(a, ys, np.where(np.arange(2*n) % 2, .05, .07)), on(a, np.full(2*n, 3.30), np.full(2*n, .10)), on(a, np.full(2*n, 3.62), np.full(2*n, .09))]; V = np.concatenate(rows+[[[0, Y0+H+.09, 0]]]); F = []; C = []
        for i in range(2):
            for j in range(2*n): k = (j+1) % (2*n); F += [(i*2*n+j, i*2*n+2*n+j, i*2*n+2*n+k), (i*2*n+j, i*2*n+2*n+k, i*2*n+k)]; C += [c[2-i] if i else (c[1] if j % 4 < 2 else c[2])]*2
        for j in range(2*n): F.append((4*n+j, 6*n, 4*n+(j+1) % (2*n))); C.append(c[0])
        F = np.array(F); nn = np.cross(V[F[:, 1]]-V[F[:, 0]], V[F[:, 2]]-V[F[:, 0]]); b = (nn*(V[F].mean(1)-[0, Y0+H/2, 0])).sum(1) < 0; F[b] = F[b][:, ::-1]; s.add(V, F, np.array(C), .026)
        hexa = disc(.17, 6)
        for r_, (y, m) in enumerate(((2.45, 9), (2.80, 8))):
            for i in range(m): s.emboss(2*np.pi*(i+.5*(r_ % 2))/m, y, hexa*(1+.1*r_), .020, [A[0][1], A[1][1] if r_ else A[2][0]])
        for i in range(6):
            a = 2*np.pi*i/6+.31; b = i % 2; s.leaf(a, 2.03, (.62, .40)[b], (.17, .14)[b], [A[0], A[1], A[2]], [.3, .7], (.34, .22)[b], 0, .13, 4, .55, .22, 4, ol=.026)
        for a, y, r in ((.30, 3.0, .15), (1.75, 2.62, .13), (3.4, 2.9, .15), (4.75, 2.7, .12), (.95, .55, .12), (-.95, .55, .12), (2.7, .56, .12), (3.9, .56, .12)): s.lay(a, y, star(r, r*.34, 6), .018, A[2][0] if y < 1 else A[0][1]); s.lay(a, y, star(r*.42, r*.2, 6), .026, A[2][1])
    def storm(s):                               # tia chớp nổi từ chỏm xuống, vành đinh trống
        A = s.k['a']; s.shine()
        for i in range(6):
            a = 2*np.pi*i/6+.52; q = 1.0 if i % 2 == 0 else .72; Z = np.array([(-.02, 0), (.30, .42), (.08, .42), (.24, 1), (-.26, .46), (-.04, .46), (-.24, .06)])*[.95*q, -1.16*q]; y = 3.34; r = 1.05
            f = on(a+Z[:, 0]/r, y+Z[:, 1], np.full(7, .10)); g = on(a+Z[:, 0]/r, y+Z[:, 1], np.full(7, -.03)); V = np.r_[f, g]; F = []; C = []
            for x in ((0, 1, 2), (0, 2, 5), (0, 5, 6), (2, 3, 5), (3, 4, 5)): F.append(x); C.append(A[2][1] if x != (3, 4, 5) else A[1][1])
            for j in range(7): k = (j+1) % 7; F += [(j, 7+j, 7+k), (j, 7+k, k)]; C += [A[1][2]]*2
            V = np.array(V); F = np.array(F); c = V.mean(0); nn = np.cross(V[F[:, 1]]-V[F[:, 0]], V[F[:, 2]]-V[F[:, 0]]); o = unit(c*[1, 0, 1]+[0, .2, 0])
            F[:5] = [t if x@o > 0 else t[::-1] for t, x in zip(F[:5], nn[:5])]; F[5:] = F[5:] if np.cross(V[7]-V[0], V[1]-V[0])@o*0+np.sign(np.cross(f[1]-f[0], f[2]-f[0])@o) < 0 else F[5:][:, ::-1]; s.solid(V, F, np.array(C))
        for i in range(8): a = 2*np.pi*i/8; V, F, C = ball(.07, [A[2][0], A[1][0], A[1][1]], on(a, 2.20, .02), 5, 3); s.solid(V, F, C, 0)
        V, F, C = lathe([(0, .17), (.30, .10), (.52, -.05), (.56, -.16)], 10, s.k['cap']); s.solid(V+np.array([0, Y0+H, 0]), F, C, .02)
        for i in range(6): s.lay(2*np.pi*i/6+.39, .62, np.array([(-.02, .20), (.12, .02), (.03, .02), (.08, -.20), (-.12, .02), (-.02, .02), (-.10, .18)]), .018, A[1][1])
        for r_, (y, m) in enumerate(((2.45, 9), (2.85, 8))):
            for i in range(m): s.emboss(2*np.pi*(i+.5*(r_ % 2))/m, y, np.array([(0, .15), (.13, 0), (0, -.15), (-.13, 0)])*(1+.1*r_), .020, [A[0][1], A[2][1]])
    def crack(s):                               # ba nấc nứt: lan từ mặt trước phía trên; dải sáng rộng trên viền tối, nằm sát vỏ
        P = s.P0; src = on(np.array([-.12]), np.array([2.75]))[0]; mid = np.array([(P[a]+P[b])/2 for (a, b), _ in s.seam]); d = np.linalg.norm(mid-src, axis=1); order = np.argsort(d); m = len(order); lv = np.zeros(m, int); lv[order[int(m*.22):]] = 1; lv[order[int(m*.58):]] = 2; s.cr = []
        c = np.array([0, Y0+H/2, 0])
        for q, w in ((0, .060), (1, .050), (2, .042)):
            o = Orn()
            for i in np.where(lv == q)[0]:
                a, b = (P[x] for x in s.seam[i][0]); n = unit((a+b)/2-c); u = unit(b-a); sd = np.cross(n, u)
                for k, h, col, ex in ((w+.038, .088, s.k['ink']*.5, w*1.1), (w, .102, [1, 1, 1], w*.8)):
                    A_, B_ = a-u*ex, b+u*ex; V = np.array([A_+sd*k, B_+sd*k, B_-sd*k, A_-sd*k])+n*h; F = np.array([(0, 1, 2), (0, 2, 3)]); F = F if np.cross(V[1]-V[0], V[2]-V[0])@n > 0 else F[:, ::-1]; o.add(V, F, col, 0, 0)
            s.cr.append(o)
    def nest(s):                                # ổ chạm: bệ tròn, vành răng cưa, hai lớp cánh sen
        o = Orn(); k = s.k; N, Pt = k['nest']; B = k['band']; seg = 14; o.add(*lathe([(1.12, .66), (1.42, .60), (1.50, .50), (1.36, .42), (1.44, .16), (1.62, .10), (1.62, 0)], seg, col=lambda i, j, t: N[min(t, 1)] if i in (0,) else B[t] if i in (1, 4) else N[2] if i == 2 else N[t]), 0, .035)
        for i in range(14): a = 2*np.pi*(i+.5)/14; V, F, C = plate([(-.17, 0), (.17, 0), (0, .17)], .03, B[1], None, 0, back=False); o.add(V, F, C, 0, 0, rot('y', -np.degrees(a)), (1.425*np.sin(a), .19, -1.425*np.cos(a)))
        for lay, (n, L_, w, y, r, tilt, c, nn) in enumerate(((6, .92, .46, .28, 1.18, 40, [N, Pt], 5), (6, .72, .38, .42, 1.12, 22, [Pt, k['fin']], 4))):
            for i in range(n):
                a = 2*np.pi*(i+.5*lay)/n; V, F, C = blade(L_, w, .085, c, [.62], curve_z=.10, n=nn, seg=4, p=.62, a=.22); o.add(V, F, C, 0, .030, rot('y', -np.degrees(a))@rot('x', -tilt), (r*np.sin(a), y, -r*np.cos(a)))
        return o
    def out(s):
        core = Orn(); V, F, _ = lathe([(0, .5)]+[(np.sin(x), .5*np.cos(x)) for x in np.linspace(0, np.pi, 7)[1:-1]]+[(0, -.5)], 10, tri('FFFFFF FFFFFF FFFFFF')); core.add(V*[1.26, 3.4, 1.26]+[0, Y0+H/2-.05, 0], F, [1, 1, 1], 0, 0); g = Orn(); g.add(*lathe([(1.40, .63), (1.52, .60), (1.40, .57)], 18, tri('FFFFFF FFFFFF FFFFFF')), 0, 0)
        white = [1, 1, 1]; parts = dict(nest=(s.nest(), s.k['ink']), crack1=(s.cr[0], white), crack2=(s.cr[1], white), crack3=(s.cr[2], white), core=(core, white), ring=(g, white))
        total = s.o.tris()+sum(o.tris() for o, _ in parts.values()); print(f'  {s.el}: vỏ+hoa văn {s.o.tris()}, ổ {parts["nest"][0].tris()}, nứt {sum(parts[f"crack{i}"][0].tris() for i in (1, 2, 3))}, lõi+vành {core.tris()+g.tris()}: tổng {total} / {BUDGET}')
        assert total <= BUDGET, f'trứng {s.el} vượt ngân sách {total} > {BUDGET}'
        s.o.export('Egg'+s.el, s.k['ink'], parts)
if __name__ == '__main__':
    for e in sys.argv[1:] or S: Egg(e).out()
