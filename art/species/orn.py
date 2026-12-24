"""Phụ kiện của 20 loài. python3 art/species/orn.py [tên...]
Cỡ chuẩn: vòng cổ và vòng sừng bán kính 1; mào sau đầu bán kính khoảng 1; SpeciesLook tự nhân theo từng giai đoạn."""
from kit import *
B = {}
def orn(f): B[f.__name__] = f; return f
def torus(o, r, m, cols, seg=22, ms=6, twist=0, ol=.03):
    a = 2*np.pi*np.arange(seg)/seg; b = 2*np.pi*np.arange(ms)/ms; V = np.array([[(r+m*np.cos(y))*np.sin(x), m*np.sin(y), -(r+m*np.cos(y))*np.cos(x)] for x in a for y in b]); F = []; I = []
    for i in range(seg):
        for j in range(ms): k = (i+1) % seg; h = (j+1) % ms; p, q, s, t = i*ms+j, i*ms+h, k*ms+h, k*ms+j; F += [(p, s, q), (p, t, s)]; I += [(i, j)]*2
    F = np.array(F); n = np.cross(V[F[0, 1]]-V[F[0, 0]], V[F[0, 2]]-V[F[0, 0]]); c = np.array([r*np.sin(a[0]), 0, -r*np.cos(a[0])]); F = F if n@(V[F[0]].mean(0)-c) > 0 else F[:, ::-1]
    C = shade(V, F, cols) if not twist else np.array([cols[0 if (i+j*twist) % 3 == 0 else 1] if (j % ms) not in (ms-1,) else cols[2] for i, j in I]); o.add(V, F, C, 0, ol)
@orn
def Cord():                                   # dây lụa bện quanh cổ, nơ trước ngực
    o = Orn(); torus(o, 1.02, .085, SILK, 24, 6, 1, .035); X = np.array([0, -.02, -1.10])
    for s in (1, -1):
        P = np.array([(0, 0, 0), (.16*s, .13, -.03), (.36*s, .10, -.02), (.34*s, -.06, .0), (.14*s, -.06, -.02), (0, 0, 0)])+X; o.add(*_bow(P, .075), 0, .03); o.add(*blade(.44, .075, .03, [SILK], []), 0, .03, rot('z', 180+24*s), X+np.array([.03*s, 0, 0]))
    o.add(*ball(.105, SILK, X+np.array([0, 0, -.03]), 6, 4), 0, .03); return o
def _bow(P, w): Q = curve(P, 9); t = np.linspace(0, 1, 9); return _blade(Q, w*(.5+.6*np.sin(np.pi*t)), .035+0*t, [SILK]*9, 4, 1.)
from kit import _blade
def bell(o, s=1., top=0., bone=0):
    y = lambda v: top+v*s; pr = [(.02, -.10), (.17, -.13), (.235, -.22), (.25, -.34), (.262, -.37), (.262, -.42), (.262, -.60), (.285, -.72), (.33, -.80), (.345, -.86), (.30, -.88), (.25, -.80)]; pr = [(r*s, y(h)) for r, h in pr]
    def col(i, j, t): return GROOVE if i in (4,) else mix(METAL[0], [1, 1, .9], .35) if i == 8 and t < 2 else GROOVE if i >= 9 else (METAL[2] if i == 5 and j % 2 else METAL[t])
    o.add(*lathe(pr, 14, col=col), bone, .032*s)
    for a in np.arange(5)*2*np.pi/5: o.add(*ball(.05*s, [mix(METAL[0], [1, 1, .85], .4), METAL[0], METAL[1]], (.262*s*np.sin(a), y(-.51), -.262*s*np.cos(a)), 5, 3), bone, 0)
    a = np.linspace(-.3, np.pi+.3, 7); o.add(*tube(np.c_[.085*s*np.cos(a), y(-.09)+.09*s*np.sin(a), 0*a], .030*s, METAL, 5), bone, .025*s); o.add(*ball(.085*s, [METAL[1], METAL[2], GROOVE], (0, y(-.90), 0), 7, 4), bone, .025*s)
@orn
def Bell(): o = Orn(); bell(o); return o     # chuông đồng nhỏ, treo ở gốc (0,0,0)
@orn
def Collar():                                 # kiềng đồng: răng cưa, vòng nổi, mặt trống ở ngực, ba lục lạc lá
    o = Orn(); n = 24; pr = [(1.03, .20), (1.13, .21), (1.17, .15), (1.15, .10), (1.18, -.13), (1.22, -.17), (1.20, -.25), (1.08, -.25)]
    def col(i, j, t): return GROOVE if i in (2, 4) else METAL[t]
    o.add(*lathe(pr, n, col=col), 0, .04); a = 2*np.pi*(np.arange(n)+.5)/n
    for j in range(n):
        if abs(np.sin((j+.5)*np.pi/n)) < .22: continue      # chỗ mặt trống che
        k = (j+1) % n; g = lambda q, r, y: np.array([r*np.sin(q), y, -r*np.cos(q)]); a0, a1 = 2*np.pi*(j+.5)/n, 2*np.pi*(j+1.5)/n; V = np.array([g(a0, 1.172, -.125), g(a1, 1.172, -.125), g((a0+a1)/2, 1.158, .085)]); F = np.array([(0, 1, 2)]); nn = np.cross(V[1]-V[0], V[2]-V[0]); F = F if nn@np.array([np.sin(a0), 0, -np.cos(a0)]) > 0 else F[:, ::-1]; o.add(V, F, GROOVE, 0, 0)
    T = np.array([0, -.10, -1.22]); M = rot('x', -14)
    o.add(*plate(disc(.40, 20), .10, METAL[0], METAL[2], bev=.06), 0, .04, M, T); o.add(*ringplate(.345, .295, .03, GROOVE, 20, -.056), 0, 0, M, T); o.add(*plate(star(.27, .105, 10), .03, GROOVE, None, -.058, back=False), 0, 0, M, T); o.add(*plate(star(.24, .10, 10), .03, mix(METAL[0], [1, 1, .85], .5), None, -.070, back=False), 0, 0, M, T); o.add(*ball(.075, SILK, (0, 0, -.08), 8, 4), 0, 0, M, T)
    for x in (-.24, 0, .24): o.add(*blade(.30 if x else .36, .07, .03, [METAL], []), 0, .03, rot('x', -14)@rot('z', 180-x*60), T+np.array([x, -.30 if x else -.36, -.04]))
    return o
@orn
def HornRing():                               # vòng đồng ôm sừng
    o = Orn(); pr = [(1.0, .52), (1.24, .55), (1.32, .42), (1.18, .34), (1.20, -.34), (1.34, -.42), (1.26, -.56), (1.0, -.52)]; o.add(*lathe(pr, 10, col=lambda i, j, t: GROOVE if i in (2, 4) else METAL[t]), 0, .09)
    for a in np.arange(5)*2*np.pi/5: o.add(*ball(.17, [mix(METAL[0], [1, 1, .85], .5), SILK[0], SILK[1]], (1.20*np.sin(a), 0, -1.20*np.cos(a)), 5, 3), 0, 0)
    return o
# ---------------------------------------------------------------- dải lụa có xương
RB = 8
def chain(n=RB): return [('R%d' % (i+1), i-1, (0, 0, i/n)) for i in range(n)]
def soft(z, n=RB):
    """trọng số trơn dọc chuỗi xương"""
    x = np.clip(z*n-.5, 0, n-1); i = np.floor(x).astype(int); f = sstep(0, 1, x-i); W = np.zeros((len(z), n)); W[np.arange(len(z)), i] = 1-f; W[np.arange(len(z)), np.minimum(i+1, n-1)] += f; return W
@orn
def Ribbon(k=1.):                                 # dải lụa dài 1, rộng dần rồi đuôi én
    o = Orn(chain()); m = 17; z = np.linspace(0, 1, m); w = k*.088*np.interp(z, [0, .08, .5, 1], [.55, .9, 1.05, .80]); V = []; F = []; C = []
    for i in range(m):
        e = .06 if i == m-1 else 0
        for j, x in enumerate((-1, -.62, 0, .62, 1)): V.append((w[i]*x, .010*(1-x*x), z[i]+e*abs(x)-(.05 if e and x == 0 else 0)))
        for j, x in enumerate((1, .62, 0, -.62, -1)): V.append((w[i]*x, -.010*(1.2-x*x), z[i]+e*abs(x)-(.05 if e and x == 0 else 0)))
    col = [METAL[0], SILK[0], SILK[1], METAL[1], METAL[2], METAL[1], SILK[2], SILK[2], METAL[2], METAL[2]]
    for i in range(m-1):
        for j in range(10): k = (j+1) % 10; p, q, r, t = i*10+j, i*10+k, i*10+10+k, i*10+10+j; F += [(p, t, r), (p, r, q)]; C += [col[j] if i < m-2 else METAL[0] if j < 5 else METAL[2]]*2
    V = np.array(V); F = np.array(F); n = np.cross(V[F[1, 1]]-V[F[1, 0]], V[F[1, 2]]-V[F[1, 0]]); F = F if n[1] > 0 else F[:, ::-1]; o.add(V, F, np.array(C), soft(V[:, 2]), .010); return o
@orn
def Plume(k=1.):                                  # lông đuôi chim Lạc: sống vàng, phiến đỏ, mắt lông ở ngọn
    o = Orn(chain()); m = 15; z = np.linspace(0, 1, m); w = np.interp(z, [0, .1, .55, .72, .82, .92, 1], np.array([.016, .028, .040, .062, .112, .096, 0])*k); V, F, C = loft(np.c_[0*z, 0*z, z], [0, 1, 0], w, .012*np.sqrt(np.clip(1-z**8, 0, 1)), lambda i, a: np.array([i, np.sin(a), 0]), 6, 1.); i = C[:, 0, 0]/(m-1); up = C[:, 0, 1] > 0
    c = np.where((i > .74)[:, None], SILK[1], np.where((i > .5)[:, None], SILK[0], METAL[0]))*np.where(up, 1, .75)[:, None]; o.add(V, F, c, soft(V[:, 2]), .010)
    for r, cc, h in ((.070, METAL[0], .014), (.046, SILK[2], .017), (.022, rgb('FFF6D8'), .020)): d = disc(r*k, 10); D = np.r_[[[0, h, .85]], np.c_[d[:, 0], np.full(10, h-.002), .85+d[:, 1]]]; f = np.array([(0, 1+k, 1+(k+1) % 10) for k in range(10)]); nn = np.cross(D[f[0, 1]]-D[0], D[f[0, 2]]-D[0]); f = f if nn[1] > 0 else f[:, ::-1]; o.add(D, f, cc, soft(D[:, 2]), 0)
    return o
@orn
def RibbonSlim(): return Ribbon(.46)            # rồng lớn: dải mảnh, không che người cưỡi
@orn
def PlumeSlim(): return Plume(.48)
# ---------------------------------------------------------------- Huyền thoại: mào lơ lửng sau đầu (mặt trước nhìn -Z)
@orn
def HaloFire():                               # nhật thực: đĩa đen, vành nhật hoa
    o = Orn(); n = 18; G = [rgb('FFFBDC'), rgb('FFE88A'), rgb('FFC23E'), rgb('F2782A')]
    for i in range(n):
        big = i % 2 == 0; L_ = .50 if i % 6 == 0 else .40 if big else .22; t3 = lambda c: [mix(c, [1, 1, 1], .3), c, c*np.array([.93, .80, .72])]; V, F, C = blade(L_, .095 if big else .07, .035, [t3(G[1]), t3(G[2]), t3(G[3])], [.35, .7], n=6, seg=4, curve_x=.05*(1 if big else -1)); o.add(V, F, C, 0, .022, None, (0, .56, 0)); V, F, C, b, l = o.P.pop(); M = rot('z', -360*i/n); o.add(V@M.T, F, C, 0, l)
    o.add(*ringplate(.64, .50, .09, G[1], 28), 0, .022); o.add(*ringplate(.545, .50, .10, G[0], 28, -.005), 0, 0); o.add(*ringplate(.51, .27, .11, rgb('1A0F20'), 28), 0, .012); o.add(*ringplate(.44, .405, .02, rgb('5A2A4E'), 28, -.058), 0, 0)      # để hở giữa cho người cưỡi nhìn qua
    for i in range(8): V, F, C = plate([(-.035, 0), (.035, 0), (0, .075)], .02, rgb('8A3A3E'), None, -.058, back=False); o.add(V+np.array([0, .30, 0]), F, C, 0, 0, rot('z', 45*i))
    return o
@orn
def HaloIce():                                # trăng khuyết bạc, sao và chuỗi hạt sương
    o = Orn(); a = np.linspace(np.radians(-205), np.radians(25), 25); s = np.linspace(-1, 1, 25); R = .74; th = .235*(1-np.abs(s)**2.4)+.004; col = tri('FFFFFF E6ECFB A9B5DC'); wc = tri('FFFBE4 FFF1B4 E6CE82')
    P = np.c_[(R-.02)*np.cos(a), (R-.02)*np.sin(a)-.02, 0*a]; V, F, C = loft(P, [0, 0, 1], th, .085*(1-np.abs(s)**3)+.004, lambda i, b: np.array([np.cos(b), np.sin(b), 0]), 8, 1.); n = unit(np.cross(V[F[:, 1]]-V[F[:, 0]], V[F[:, 2]]-V[F[:, 0]])); r = np.linalg.norm(V[F].mean(1)[:, :2]+[0, .02], axis=1); C = np.array([(wc if q < .70 else col)[0 if x > .35 else 1 if x > -.3 else 2] for q, x in zip(r, n@L)]); o.add(V, F, C, 0, .026)
    for x, y, r in ((0, .30, .20), (-.42, .56, .085), (.40, .62, .10)): o.add(*plate(star(r, r*.36, 6 if r > .15 else 4, c=(x, y)), .06, wc[0], wc[2], bev=.12, center=(x, y)), 0, .022)
    for x, l in ((-.36, .16), (0, .26), (.36, .16)): y0 = -.02-np.sqrt(max(.95**2-x*x, 0)); [o.add(*ball(.045 if k else .03, tri('FFFFFF D6E6FF 9FB6EA'), (x, y0-.02-l*k/2, 0), 6, 4), 0, .018) for k in range(3)]
    return o
@orn
def HaloStorm():                              # vương miện sóng bạc đầu, giữa là hạt trai
    o = Orn(); W = [tri('2C86A0 14647E 0A3A55'), tri('5FD9D0 2FB0B4 178494'), tri('D6FFF6 8FEBDD 4CC2BE'), tri('FFFFFF F2FFFC B4E8E0')]
    for a, s, f in ((-108, .72, -1), (-76, .86, -1), (-42, 1.0, -1), (42, 1.0, 1), (76, .86, 1), (108, .72, 1)): V, F, C = scroll(.36*s, .20*s, .095*s, .055, W, 1.15, 12, 6, -f); o.add(V+np.array([0, .42, 0]), F, C, 0, .024, rot('z', -a))
    for f in (1, -1): V, F, C = scroll(.52, .19, .10, .06, W, 1.15, 12, 6, f); o.add(V+np.array([.10*f, .40, 0]), F, C, 0, .024)
    o.add(*ringplate(.50, .36, .10, rgb('F0C860'), 24), 0, .024); [o.add(*ball(.045, tri('FFD3C2 FF8A74 C9504C'), (.43*np.sin(x), .43*np.cos(x), -.06), 5, 3), 0, 0) for x in np.arange(12)*np.pi/6]; o.add(*ball(.25, tri('FFFFFF FFF0EE D9C4DE'), (0, 0, 0), 12, 7), 0, .024); return o
@orn
def HaloWind():                               # mặt trời mọc trên biển mây
    o = Orn(); G = tri('FFF6B8 FFD45C F0A040'); Cc = [tri('FFC2B0 FF9A8C E06E76'), tri('FFF0DC FFD8BC F4AE94'), tri('FFFFFF FFF8F0 F6D9CC')]
    for i, a in enumerate(np.linspace(-84, 84, 11)): V, F, C = blade(.34 if i % 2 == 0 else .22, .06, .03, [G], [], n=4, seg=4); o.add(V+np.array([0, .52, 0]), F, C, 0, .020, rot('z', -a))
    o.add(*plate(disc(.46, 26), .08, G[0], G[2], bev=.06), 0, .022); o.add(*ringplate(.40, .33, .03, G[2], 26, -.045), 0, 0); o.add(*plate(star(.27, .11, 8), .03, rgb('FFFFFF'), None, -.05, back=False), 0, 0)
    for x, y, s, f, r in ((-.10, -.42, 1.1, -1, 62), (.10, -.42, 1.1, 1, -62), (-.34, -.34, 1.05, -1, 30), (.34, -.34, 1.05, 1, -30), (-.62, -.30, .8, -1, 8), (.62, -.30, .8, 1, -8)): V, F, C = scroll(.22*s, .185*s, .085*s, .06, Cc, 1.2, 12, 6, f); o.add(V, F, C, 0, .024, rot('z', r), (x, y, -.07-.02*abs(x)))
    return o
# ---------------------------------------------------------------- Thần thoại: quạt lớn có xương, và vật bay quanh
def fan(angles, r0): return [('Hub', -1, (0, 0, 0))]+[('B%d' % (i+1), 0, (r0*np.sin(np.radians(a)), r0*np.cos(np.radians(a)), 0)) for i, a in enumerate(angles)]
@orn
def FanFire():                                # chín lông Lạc xòe quanh mặt trống đồng
    A = np.linspace(-96, 96, 9); o = Orn(fan(A, .30)); G, R, Dk = tri('FFF2A8 FFC83A C98A24'), tri('FF7A6A DB2B3D 8F1433'), rgb('6A0E2A')
    for i, a in enumerate(A):
        s = 1.12-.30*abs(a/96)**1.5; M = rot('z', -a); T = np.array([0, .26, .02+.012*(i % 2)]); V, F, C = blade(1.02*s, .125*s, .035, [G, R, R, G], [.22, .55, .90], curve_z=.10, n=10, seg=6, p=.75, a=.10); o.add(V+T, F, C, i+1, .020, M)
        o.add(*tube(np.c_[[0, 0, 0, 0], np.linspace(.05, .74*s, 4), [-.030, -.036, -.034, -.0]], [.020, .017, .014, .006], G, 4), i+1, 0, M, M@T); y = .74*s
        for r, c, z in ((.080, G[0], -.042), (.055, Dk, -.050), (.030, G[0], -.058)): o.add(*plate(disc(r*s*1.12, 12, c=(0, y)), .012, c, None, z+.03, back=False, center=(0, y)), i+1, 0, M, T@M.T)
        if i % 2 == 0 and i in (0, 2, 4, 6, 8): pass
    for i, a in enumerate((A[:-1]+A[1:])/2): V, F, C = blade(.50, .075, .03, [G, tri('FFFFF0 FFF0B0 F2C24A')], [.5], n=6, seg=4); o.add(V+np.array([0, .28, -.03]), F, C, i+1 if a < 0 else i+2, .018, rot('z', -a))
    drum(o, .36, G); return o
def drum(o, r, G, k=12, z=-.05):
    """mặt trống đồng"""
    o.add(*plate(disc(r, 24), .12, G[0], G[2], z, bev=.05), 0, .022); o.add(*ringplate(r*.86, r*.74, .02, G[2], 24, z-.066), 0, 0); o.add(*plate(star(r*.64, r*.26, k), .02, G[2]*.75, None, z-.066, back=False), 0, 0); o.add(*plate(star(r*.56, r*.24, k), .02, mix(G[0], [1, 1, 1], .5), None, z-.076, back=False), 0, 0)
@orn
def LacBird():                                # chim Lạc bay, hai cánh có xương
    o = Orn([('Body', -1, (0, 0, 0)), ('WingL', 0, (-.06, .03, 0)), ('WingR', 0, (.06, .03, 0))]); G, R = tri('FFF2A8 FFC83A C98A24'), tri('FF7A6A DB2B3D 8F1433')
    P = curve([(0, .10, -.62), (0, .10, -.44), (0, .16, -.30), (0, .08, -.10), (0, 0, .12), (0, .02, .34)], 11); o.add(*_blade(P, np.interp(np.linspace(0, 1, 11), [0, .22, .30, .36, .5, .72, 1], [.008, .022, .062, .055, .085, .10, .02]), np.interp(np.linspace(0, 1, 11), [0, .22, .30, .36, .5, .72, 1], [.008, .022, .055, .05, .08, .085, .02]), [G]*3+[R]*8, 7, 1.), 0, .018)
    o.add(*tube([(0, .20, -.33), (0, .30, -.22), (0, .30, -.06)], [.03, .024, .004], G, 4), 0, .015)
    for x in (-.10, 0, .10): o.add(*blade(.52 if x == 0 else .40, .045, .016, [G, R], [.6], n=5, seg=4), 0, .015, rot('y', -x*200)@rot('x', 90), (x*.4, .02, .26))
    for s, b in ((-1, 1), (1, 2)):
        for k, (l, an) in enumerate(((.62, 0), (.54, 20), (.44, 42), (.32, 66))): M = rot('y', -s*an)@rot('z', -90*s); o.add(*blade(l, .075, .018, [G, R, G], [.3, .82], n=5, seg=4), b, .014, M, (.05*s, .035-.006*k, -.03+.045*k))
        o.add(*ball(.016, [INK]*3, (.052*s, .165, -.315), 5, 3), 0, 0)
    return o
JADE, PALE = tri('B8FFDF 4FD3A0 178A66'), tri('FFFFFF E4FFF2 A2E2CB')
@orn
def FanIce():                                 # hoa sen ngọc: cánh ngọc bích xen cánh băng
    A = np.linspace(-104, 104, 9); o = Orn(fan(A, .26)); Gd = tri('FFF6C8 FFDA6A D29E38')
    for i, a in enumerate(A):
        big = i % 2 == 0; s = (1.10 if big else .86)-.18*abs(a/104)**2; V, F, C = blade(.98*s, .175 if big else .13, .055, [tri('5FDDAA 23A97E 0F6E56'), JADE, PALE] if big else [tri('9FD8F2 6FBCE6 4A92C8'), tri('E4F8FF BFE9FF 8CC6EE'), tri('FFFFFF F4FDFF C6E4F6')], [.34, .74], curve_z=.12 if big else .05, n=7, seg=6, p=.85, a=.10); o.add(V+np.array([0, .22, .03 if big else -.04]), F, C, i+1, .022, rot('z', -a))
        if big: o.add(*plate(leafshape(.56*s, .035, 6)*[1, 1], .01, Gd[0], None, -.05, back=False), i+1, 0, rot('z', -a), rot('z', -a)@np.array([0, .36, .03]))
    bi(o, .34, -.08); return o
def bi(o, r, z, b=0):
    """ngọc bích: đĩa lỗ tròn, hạt nổi"""
    o.add(*ringplate(r, r*.30, .10, JADE[1], 22, z), b, .020); o.add(*ringplate(r*.99, r*.86, .02, JADE[0], 22, z-.052), b, 0); o.add(*ringplate(r*.42, r*.31, .02, JADE[0], 16, z-.052), b, 0)
    for a in np.arange(8)*np.pi/4: o.add(*ball(r*.085, [PALE[0], JADE[0], JADE[0]], (r*.62*np.sin(a), r*.62*np.cos(a), z-.045), 5, 3), b, 0)
@orn
def Jade():                                   # ngọc bích nhỏ có tua lụa
    o = Orn(); bi(o, .30, 0); [o.add(*ball(r, tri('FFF6C8 FFDA6A D29E38'), (0, y, 0), 6, 4), 0, .016) for y, r in ((.36, .05), (-.36, .055))]
    for x in (-.05, 0, .05): o.add(*blade(.44, .032, .02, [SILK], [], n=4, seg=4), 0, .012, rot('z', 180-x*160), (x*.5, -.38, 0))
    return o
@orn
def FanStorm():                               # vòng bảy trống sấm, tia chớp xen giữa
    A = np.linspace(-111, 111, 7); o = Orn(fan(A, .80)); G, Pp, R = tri('FFF8C0 FFD04A C88A20'), tri('C07CFF 8A3CF2 4A1AA8'), tri('FF9A7A E0503A 9A2430'); a = np.radians(np.linspace(-128, 128, 33))
    o.add(*tube(np.c_[.80*np.sin(a), .80*np.cos(a), 0*a+.05], np.interp(np.linspace(0, 1, 33), [0, .06, .94, 1], [.01, .042, .042, .01]), Pp, 5), 0, .018)
    for i, q in enumerate(A):
        s = 1.12-.16*abs(q/111); c = np.array([.80*np.sin(np.radians(q)), .80*np.cos(np.radians(q)), 0]); V, F, C = lathe([(.150, .13), (.172, .125), (.172, .075), (.205, 0), (.172, -.075), (.172, -.125), (.150, -.13)], 12, [G, G, Pp, Pp, G, G]); o.add(V*s, F, C, i+1, .020, rot('x', 90), c)
        for z, sg in ((-.131, 1), (.131, -1)):
            M = rot('y', 0 if sg > 0 else 180); o.add(*plate(disc(.152*s, 12), .012, rgb('FFFBEA'), None, 0, back=False), i+1, 0, M, c+[0, 0, z*s]); o.add(*plate(star(.105*s, .045*s, 8), .012, rgb('8A3CF2'), None, -.006, back=False), i+1, 0, M, c+[0, 0, z*s])
    for i, q in enumerate((A[:-1]+A[1:])/2): V, F, C = plate(bolt2(.46, .30), .05, rgb('FFE98A'), rgb('E39A2C')); o.add(V, F, C, i+1, .018, rot('z', -q), (.80*np.sin(np.radians(q)), .80*np.cos(np.radians(q)), .0))
    return o
@orn
def Axe():                                    # lưỡi tầm sét
    o = Orn(); G, S, Pp = tri('FFF8C0 FFD04A C88A20'), tri('E9D8FF B79AF0 7A58C4'), tri('C07CFF 8A3CF2 4A1AA8'); o.add(*tube([(0, -.42, 0), (0, -.10, 0), (0, .20, 0), (0, .36, 0)], [.032, .036, .036, .030], Pp, 6), 0, .018); [o.add(*ball(.05, G, (0, y, 0), 6, 4), 0, .016) for y in (-.45, .38)]
    a = np.linspace(-1.05, 1.05, 9); P = np.r_[np.c_[.10+.30*np.cos(a), .16+.30*np.sin(a)], [(.06, .30)], [(-.02, .27)], [(-.02, .05)], [(.06, .02)]]; o.add(*plate(P, .10, S[1], S[2], bev=.10, center=(.16, .16)), 0, .020); Q = np.r_[np.c_[.10+.305*np.cos(a), .16+.305*np.sin(a)], np.c_[.10+.225*np.cos(a), .16+.225*np.sin(a)][::-1]]
    for z in (-.056,): o.add(*plate(Q, .02, S[0], None, z, back=False, center=(.36, .16)), 0, 0)
    o.add(*plate(bolt2(.24, .16)+[.20, .04], .02, G[0], None, -.060, back=False), 0, 0); o.add(*lathe([(.06, .06), (.075, .05), (.075, -.05), (.06, -.06)], 8, G), 0, .012, None, (0, .16, 0)); return o
BAM, LEAF = tri('FFF4A0 FFCF3A CB8F20'), tri('FFF9C0 FFE25A E0A428')
def bamboo(o, L_, r, b, M, T, joints=3, ol=.018):
    y = np.linspace(0, L_, joints+1); pr = []
    for i in range(joints): pr += [(r*1.22, y[i]), (r*1.22, y[i]+r*.5), (r*.94, y[i]+r*.9), (r*.90, (y[i]+y[i+1])/2), (r*.94, y[i+1]-r*.3)]
    pr += [(r*1.22, L_), (r*1.0, L_+r*.3), (0, L_+r*.35)]; pr = [(a, c) for a, c in pr][::-1]; o.add(*lathe(pr, 6, col=lambda i, j, t: BAM[min(t+(1 if (len(pr)-2-i) % 5 == 0 else 0), 2)]), b, ol, M, T)
@orn
def FanWind():                                # khóm tre đằng ngà sau lưng, giữa là khiên sắt mây
    A = np.linspace(-78, 78, 7); o = Orn(fan(A, .20)); I = tri('D3DCE6 8794A4 46505E')
    for i, a in enumerate(A):
        s = 1.10-.26*abs(a/78)**1.6; M = rot('z', -a); T = M@np.array([0, .22, .03+.02*(i % 2)]); bamboo(o, .82*s, .052, i+1, M, T, 3)
        for k, (y, an) in enumerate(((.80, -38), (.84, 34), (.86, -4), (.52, 46 if i % 2 else -46))): o.add(*blade(.32 if k < 3 else .24, .052, .014, [LEAF], [], n=5, seg=4, p=.9), i+1, .013, M@rot('z', -an), T+M@np.array([0, y*s, -.03]))
    o.add(*plate(disc(.30, 20), .13, I[1], I[2], -.05, bev=.10), 0, .022); o.add(*ringplate(.265, .215, .03, BAM[1], 20, -.12), 0, 0)
    for f in (1, -1): o.add(*scroll(.03, .062, .024, .016, [tri('FFF4A0 FFDD5A E8A838')], 1.1, 9, 4, f), 0, 0, None, (.0, -.04, -.125))
    return o
@orn
def Bamboo():                                 # đốt tre vàng bay quanh
    o = Orn(); bamboo(o, .52, .070, 0, None, (0, -.26, 0), 2)
    for y, an, l in ((.12, 50, .40), (.02, -55, .36), (.26, 12, .42)): o.add(*blade(l, .065, .016, [LEAF], [], n=5, seg=4, p=.9), 0, .013, rot('z', -an), (0, y, -.03))
    return o
if __name__ == '__main__':
    for k in sys.argv[1:] or B: o = B[k](); o.export('Orn'+k)
