"""Phác thảo NHANH dáng rồng Trưởng thành: dùng bộ dựng Thiếu niên + kéo dài đuôi + nắn lại sống lưng. Chưa có xương, chưa tối ưu.
python3 sketch.py look Fire side,front,q34 | sheet Fire | four | grow"""
import sys, os, math
Y = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'youth'); sys.path.insert(0, os.path.abspath(Y))
import numpy as np, build_youth as B, youth_core as K
B.SPINE[:] = B.SPINE[:10]+[(2.72, 2.00, .465), (3.50, 1.56, .425), (4.5, 1.36, .39), (5.7, 1.30, .355), (6.9, 1.34, .315), (8.1, 1.48, .275), (9.2, 1.74, .235), (10.2, 2.16, .195), (10.95, 2.80, .155), (11.35, 3.55, .125)]
for i, m_ in enumerate([1.05, 1.16, 1.30, 1.38, 1.30, 1.22, 1.22, 1.22, 1.16, 1.14]): y_, z_, r_ = B.SPINE[i]; B.SPINE[i] = (y_, z_, r_*m_)
for g_ in B.LEGS: g_[0] = (*g_[0][:3], g_[0][3]*1.12); g_[1] = (*g_[1][:3], g_[1][3]*1.24); g_[2] = (*g_[2][:3], g_[2][3]*1.28); g_[3] = (*g_[3][:3], g_[3][3]*1.2)
B.LEGS[1][0] = (*B.LEGS[1][0][:3], .53); B.LEGS[1][1] = (*B.LEGS[1][1][:3], .37)
import youth_elements as E, youth_blend as D, bpy
from mathutils import Matrix, Vector
S = 1.55                                                  # cỡ so với Thiếu niên
def surface(s):
    b = s.b; hp, base_mesh, sstep = B.hp, K.base_mesh, K.sstep
    def size(V):
        q = b.parts(V); h = np.clip(np.interp(q[:, 4], b.sp[:, 4], .40*b.sp[:, 3]), .075, .24); on = sstep(.12, 0, q[:, 1]-np.minimum(q[:, 2], q[:, 3])); h = h*(1-on)+.135*on
        h = np.where(q[:, 3] < np.minimum(q[:, 1], q[:, 2])-.03, .16, h); h = np.where(V[:, 2] < .34, .10, h); m = np.linalg.norm((V-hp(0, -.85, -.18))/[.50, .62, .30], axis=1); return np.where(m < 1, .075, h)
    return base_mesh(b, size, (-1.3, -5.1, -.1), (1.3, 11.7, 6.1))
B.Base.surface = surface
# ---- bờm, mào, râu dài và rậm hơn
G = dict(mane=1.55, crest=1.35, beard=1.15, tailtip=1.6, tuft=1.7, fin=1.3)
def grow(cls, name, f):
    old = getattr(cls, name)
    def new(s, *a, **k): a, k = f(list(a), k, G.get(k.get('tag', 'mane'), 1.)); return old(s, *a, **k)
    setattr(cls, name, new)
def fl(a, k, g):
    if k.get('tag', 'mane') == 'mane' and a[0][2] < 4.72: a[3] *= 1.12; a[4] *= 1.75; a[5] *= 1.3; k['wav'] = .1; a[2] = B.unit(a[2]+np.array(a[1])*.45); return a, k   # bờm gáy: bản rộng, xuôi
    a[3] *= g; a[4] *= 1+.30*(g-1); return a, k
def sc(a, k, g): a[3] *= g; a[4] *= 1+.55*(g-1); a[5] *= 1+.45*(g-1); return a, k
def sh(a, k, g): a[3] *= g; a[4] *= 1+.40*(g-1); return a, k
def bo(a, k, g): c = [np.asarray(x, float) for x in a[0]]; a[0] = [c[0]+(x-c[0])*g for x in c]; a[2] *= 1+.55*(g-1); return a, k
grow(E.Fire, 'flame', fl); grow(E.Kit, 'scroll', sc); grow(E.Kit, 'shard', sh); grow(E.Kit, 'bolt', bo)
for c in (E.Fire, E.Wind): c.FIN = dict(c.FIN, size=1.38, w=c.FIN['w']*1.25, step=c.FIN['step']*.74)
def horn(s, sty):
    """gạc lớn bốn nhánh"""
    k, b = s.k, s.b; root = b.march([B.hp(.27, -.02, 1.6)], [0, 0, -1])[0]-[0, 0, .07]; X = lambda c: root+B.HS*np.array(c)
    hc = lambda n0: (lambda i, a: k['horntip'] if i >= n0 else k['horn'][0 if math.sin(a) > .5 else 1 if math.sin(a) > -.6 else 2]); n = 10
    P = B.curve([X(c) for c in [(0, 0, 0), (.09, .18, .30), (.28, .52, .56), (.44, .98, .78), (.46, 1.34, 1.14), (.34, 1.52, 1.62)]], n); r = np.interp(np.linspace(0, 1, n), [0, .12, .5, .85, 1], [.150, .135, .105, .070, .014]); V, F, C = B.loft(P, [.3, -.7, .6], r, r*.92, hc(n-2), 6, 1.); s.pair(V, F, C, 'Head', 'horn')
    for p0, ct, rr in (((.14, .27, .40), [(0, 0, 0), (.14, -.14, .22), (.18, -.18, .54)], .074), ((.33, .66, .63), [(0, 0, 0), (.20, .06, .12), (.36, .16, .44)], .066), ((.45, 1.06, .85), [(0, 0, 0), (.10, .20, .04), (.24, .48, .20)], .056), ((.46, 1.30, 1.10), [(0, 0, 0), (.12, -.06, .18), (.18, -.10, .42)], .046)):
        Q = B.curve([X(np.array(p0)+c) for c in ct], 5); r2 = rr*np.array([1, 1.05, .9, .6, .12])*B.HS; V, F, C = B.loft(Q, [.3, -.7, .6], r2, r2, hc(3), 5, 1.); s.pair(V, F, C, 'Head', 'horn')
B.Base.horn = horn
ow = B.Base.whisker
def whisker(s, ctrl, n=11, r0=.045, prof=None, sharp=False): c = np.array(ctrl, float); return ow(s, (c*[1.35, 1.75, 1.5]).tolist(), int(n*1.4), r0*1.25, prof, sharp)
B.Base.whisker = whisker
t3 = B.tri
for k_ in B.SPEC.values(): k_['lidc'] = k_.get('lidc') or [k_['body'][1], k_['body'][1]*.6+k_['body'][2]*.4, k_['body'][2]]
B.SPEC['Fire'].update(scale=t3('#FFE38A', '#FFC24A', '#C9442F')); B.SPEC['Wind'].update(scale=t3('#F4FFD0', '#D2F29A', '#23958F')); B.SPEC['Ice'].update(scale=t3('#FFFFFF', '#DAD2FF', '#4C8CCB')); B.SPEC['Storm'].update(scale=t3('#FFF4A0', '#FFD944', '#50329F'))
# ---- nắn sống lưng: cổ cao chữ S, thân dài thêm, đuôi lượn ba khúc
def spline(P, n=400):
    P = np.array(P, float); t = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; from scipy.interpolate import CubicSpline; q = CubicSpline(t, P)(np.linspace(0, t[-1], n)); l = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]; return q, l
def frames(T):
    X0 = np.array([1, 0, 0.]); X = X0-(T@X0)[:, None]*T; X /= np.linalg.norm(X, axis=1, keepdims=True); return np.stack([X, T, np.cross(X, T)], 2)
def warp_fn(d, side=1, air=False):
    b = d.b; u = np.linspace(0, b.L, 700); c = np.array([b.at(x)[0] for x in u]); T = np.gradient(c, u, axis=0); T /= np.linalg.norm(T, axis=1, keepdims=True)
    ua, uh = d.u_of(-1.24, 2.62), d.u_of(2.1, 2.45); ub = d.u_of(.22, 2.62); DY, n = 1.7, len(u); c2 = c.copy(); k = K.sstep(ub, uh-.5, u); c2[:, 1] += DY*k; c2[:, 2] += .34*np.sin(np.pi*np.clip((u-ub)/(uh-ub), 0, 1))**2
    P0 = np.array([0, -3.72, 7.15]); t0 = T[0]; q, l = spline([P0, P0+t0*.62, (0, -3.02, 5.55), (0, -3.05, 4.55), (0, -2.62, 3.62), (0, -1.98, 2.98), c[np.searchsorted(u, ua)]+T[np.searchsorted(u, ua)]*0]); m = u < ua
    for i in range(3): c2[m, i] = np.interp(u[m]/ua*l[-1], l, q[:, i])
    iu = np.searchsorted(u, uh); s = (u[iu:]-uh)/(b.L-uh); Lt = (b.L-uh)*1.30; yaw = side*math.radians(34)*np.sin(2*np.pi*(1.1*s+.02))*np.clip(s*7, 0, 1); z0 = c2[iu, 2]
    pit = np.radians(np.interp(s, [0, .07, .15, .25, .35, .46, .56, .67, .77, .88, 1], [-22, -40, -4, 48, 0, -46, 0, 50, 14, 34, 72] if not air else [-10, -6, 8, 14, 0, -14, 6, 30])); st = np.stack([np.sin(yaw)*np.cos(pit), np.cos(yaw)*np.cos(pit), np.sin(pit)], 1); c2[iu:] = c2[iu]+np.r_[np.zeros((1, 3)), np.cumsum((st[1:]+st[:-1])/2*np.diff(s)[:, None]*Lt, axis=0)]
    g = np.exp(-np.linspace(-2.5, 2.5, 41)**2); g /= g.sum(); c2 = np.stack([np.convolve(np.pad(c2[:, i], 20, mode='reflect', reflect_type='odd'), g, 'valid') for i in range(3)], 1)
    T2 = np.gradient(c2, u, axis=0); T2 /= np.linalg.norm(T2, axis=1, keepdims=True); R = np.einsum('nij,nkj->nik', frames(T2), frames(T)); hb = [i for i, x in enumerate(B.BN) if x in ('Head', 'Jaw') or x[:4] in ('Mane', 'Whis', 'Eyel') and x[:5] != 'ManeN']; nb = [i for i, x in enumerate(B.BN) if x[:5] == 'ManeN']; lf = [i for i, x in enumerate(B.BN) if x[:4] == 'LegF']; lb = [i for i, x in enumerate(B.BN) if x[:4] == 'LegB']
    fat = np.interp(u, [0, ua, ub, uh, b.L], [1.0, 1.04, 1., 1.06, 1.22]); uf, ur, un = d.u_of(-1.0, 2.62), d.u_of(1.45, 2.75), d.U['Neck2']
    def f(V, W, N=None, F=None, pin=None):
        V = V.copy(); h = W[:, hb].sum(1); yl = (V[:, 1]-B.HC[1])/B.HS; t = np.clip((-.42-yl)/.8, 0, 1)*np.clip(h*1.5, 0, 1)*(np.abs(V[:, 0]) < 1.4); V[:, 1] -= .40*B.HS*t; V[:, 2] -= .05*t
        x = np.concatenate([d.b.parts(q)[:, 4] for q in np.array_split(V, 20)]); w = lambda i: W[:, i].sum(1); x = x*(1-h); a, bb, nn = w(lf), w(lb), w(nb); x = x*(1-a)+uf*a; x = x*(1-bb)+ur*bb; x = x*(1-nn)+un*nn; x = x if pin is None else pin(x, h); i = np.clip(np.searchsorted(u, x), 0, len(u)-1); r = R[i]; k_ = (1+(fat[i]-1)*(1-a-bb))[:, None]; Vn = c2[i]+np.einsum('nij,nj->ni', r, (V-c[i])*k_)
        return Vn if N is None else (Vn, np.einsum('fvij,fvj->fvi', r[F], N))
    f.c2, f.u = c2, u; return f
def simple(name, V, F, C, N, mat, col):
    me = bpy.data.meshes.new(name); me.from_pydata((V*S).tolist(), [], F.tolist()); me.polygons.foreach_set('use_smooth', np.ones(len(F), bool)); a = me.color_attributes.new('Col', 'FLOAT_COLOR', 'CORNER'); a.data.foreach_set('color', np.c_[D.lin(np.asarray(C).reshape(-1, 3)), np.ones(len(F)*3)].astype(np.float32).ravel()); me.color_attributes.active_color = a; me.normals_split_custom_set(N.reshape(-1, 3).tolist()); me.materials.append(mat); o = bpy.data.objects.new(name, me); col.objects.link(o); return o
CACHE = {}
def build(el, mats, side=1, pearl=True):
    d = CACHE.get(el) or E.Dragon(el); CACHE[el] = d; w = warp_fn(d, side); col = bpy.context.scene.collection; e = bpy.data.objects.new('A'+el, None); col.objects.link(e); V, F, C, N, W = d.g.out(); ps = []; n0 = 0; tg = []; f0 = 0
    for v_, f_ in zip(d.g.V, d.g.F): tg.append(d.g.TF[f0]); ps.append((n0, n0+len(v_), d.g.TF[f0])); n0 += len(v_); f0 += len(f_)
    def pin(x, h):
        x = x.copy()                                     # mỗi lọn bờm / vây đi cứng theo gốc của nó, không bị bẻ gãy
        for a_, b_, t_ in ps:
            if t_ in ('mane', 'fin', 'collar') and h[a_:b_].max() < .5: x[a_:b_] = x[a_:a_+4].mean()
        return x
    V2, N2 = w(V, W, N, F, pin); V2[:, 2] = np.maximum(V2[:, 2], .0); o = [simple('b'+el, V2, F, C, N2, mats['body'], col)]
    HV, HF, HN, HW, HO = D.shell(d); X, Nn = w(HV, HW, HN, HF, pin); A = D.hull(X, HF, Nn, HW, HO, B.OUTLINE*.95); ink = np.broadcast_to(np.array(d.k['out3']), (len(A[1]), 3, 3)); ol = simple('o'+el, A[0], A[1], ink, A[2][A[1]], mats['outline'], col); ol.visible_shadow = ol.visible_diffuse = False; o.append(ol)
    for q in o: q.parent = e
    print(el, len(F), len(A[1])); return e, d, w

# ---- hình duyệt
from PIL import Image, ImageDraw, ImageFont
import tempfile, render_youth as RY
def text(im, t, xy, size=30, c=(74, 82, 100)): ImageDraw.Draw(im).text(xy, t, fill=c, font=ImageFont.truetype(RY.FONT, size))
def mats(): return dict(body=D.mat('b'), outline=D.mat('o', True))
OUT = os.path.join(B.ROOT, 'renders'); TAG = 'BẢN PHÁC THẢO'
def sheet(el='Fire', res=(1000, 750), sm=16):
    D.scene(res, sm); e, d, w = build(el, mats()); r = RY.rider(); hide = lambda v: [setattr(o, 'hide_render', v) for o in r.children]; ims = []; hide(True)
    for t, c in (('Bên', ((60, 8, 8), (0, 7.6, 6.6), 64)), ('Đầu', ((17, -27, 13), (0, -4.6, 11.2), 66)), ('Trước', ((0, -60, 9), (0, 0, 7.0), 78))): D.aim(*c); im = RY.grab(); text(im, t, (24, 18)); ims.append(im)
    i = np.searchsorted(w.u, d.u_of(-.45, 2.6)); p = w.c2[i]*S; r.location = (0, p[1], p[2]+.70*S+.95); hide(False); D.aim((34, -42, 15), (0, 3.6, 6.6), 66); im = RY.grab(); text(im, 'Chở nhân vật cao 5 stud', (24, 18)); ims.append(im); o = RY.tile(ims); text(o, TAG, (res[0]*2-290, 18), 30, (190, 90, 60)); o.save(os.path.join(OUT, 'phac-thao-truong-thanh-lua.png'))
def one(el, res=(1000, 700), sm=16):
    D.scene(res, sm); build(el, mats()); D.aim((48, -34, 13), (0, 5.4, 6.5), 66); RY.grab().save(f'/tmp/one_{el}.png')
def join():
    ims = []
    for el, t in (('Fire', 'Lửa'), ('Wind', 'Gió'), ('Ice', 'Băng'), ('Storm', 'Sét')): im = Image.open(f'/tmp/one_{el}.png').convert('RGB'); text(im, t, (24, 18), 34); ims.append(im)
    o = RY.tile(ims); text(o, TAG, (o.width-290, 18), 30, (190, 90, 60)); o.save(os.path.join(OUT, 'phac-thao-bon-rong-truong-thanh.png'))
def grow_sheet(sm=16):
    s = D.scene((1920, 900), sm); m = mats(); e = build('Fire', m)[0]
    c = np.concatenate([[(o.matrix_world@v.co)[:] for v in o.data.vertices] for o in e.children if o.name[0] == 'b']); print('CO', c.min(0).round(1), c.max(0).round(1))
    g = bpy.data.materials.new('G'); g.use_nodes = True; g.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (.42, .45, .5, 1)
    for z, h, w_, x in ((1, 2, .95, .5), (1, 2, .95, -.5), (3, 2, 1, 0), (4.5, 1, 1.1, 0), (3, 2, .9, 1.5), (3, 2, .9, -1.5)): bpy.ops.mesh.primitive_cube_add(size=1, location=(x, -24.2, z)); o = bpy.context.object; o.scale = (2 if x == 0 and h == 2 else .95, w_, h*.98); o.data.materials.append(g)
    for f, el, y in (('dragon/BabyDragons.blend', 'Baby', -20.0), ('youth/YouthDragons.blend', 'Youth', -13.8)):
        with bpy.data.libraries.load(os.path.join(B.ROOT, 'art', f)) as (a, b): b.objects = [n for n in a.objects if n.endswith('Fire') and not n.startswith('Rig')]
        for o in b.objects:
            print(el, o.name, o.type)
            if o.type != 'MESH': continue
            o.parent = None; o.modifiers.clear(); s.collection.objects.link(o); o.matrix_world = Matrix.Translation((0, y, 0)); o.data.materials.clear(); o.data.materials.append(m['outline' if 'utline' in o.name else 'body']); o.visible_shadow = 'utline' not in o.name
    D.aim((90, -.6, 11), (0, -.6, 6.3), 66); im = RY.grab(); [text(im, t, (x, 760), 26) for t, x in (('Người chơi', 4), ('Bé', 215), ('Thiếu niên', 345), ('Trưởng thành (cấp 25)', 1050))]; text(im, TAG, (1630, 18), 30, (190, 90, 60)); im.save(os.path.join(OUT, 'phac-thao-lon-len.png'))
if __name__ == '__main__': globals()[sys.argv[1]](*sys.argv[2:])
