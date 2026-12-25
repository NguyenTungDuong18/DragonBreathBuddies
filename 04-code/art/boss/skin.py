"""Nướng ảnh cho lưới boss: trải UV, tính màu, pháp tuyến, mạch sáng, độ nhám cho TỪNG ĐIỂM ẢNH từ bản nặn gốc (không phải từ lưới đã tỉa).
 Ra ảnh màu và pháp tuyến (OpenGL), xếp vào atlas 1024 ở art/boss/tex: <khóa>.png và <khóa>N.png."""
import bpy, numpy as np, math, os
from sculpt import *
LEAF = .1                                                      # dải đáy ảnh dành cho 8 mẫu lá

def charts(V, F, maj, c):
    """chia mảnh trải: mỗi thớ gỗ bổ đôi theo chiều dọc; mảnh vụn nhập vào hàng xóm"""
    mid = V[F].mean(1); ang = np.zeros(len(F))
    for k in np.unique(maj): m = maj == k; ang[m] = c.add[k].eval(mid[m])[2]
    ch = maj*2+(ang > 0); e = np.sort(np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]), 1); t = np.tile(np.arange(len(F)), 3); o = np.lexsort((e[:, 1], e[:, 0])); e, t = e[o], t[o]; q = np.nonzero((e[1:] == e[:-1]).all(1))[0]; A, B = t[q], t[q+1]
    for _ in range(6):
        lab = np.arange(len(F)); same = ch[A] == ch[B]; a, b = A[same], B[same]
        for _ in range(400):
            new = lab.copy(); np.minimum.at(new, a, lab[b]); np.minimum.at(new, b, lab[a]); new = new[new]
            if (new == lab).all(): break
            lab = new
        small = np.bincount(lab, minlength=len(F))[lab] < 24
        if not small.any(): break
        for x, y in ((A, B), (B, A)): m = small[x] & ~small[y]; ch[x[m]] = ch[y[m]]
    return lab
def unwrap(V, F, ch):
    """ch: số mảnh của từng mặt; -1: để Blender tự chia"""
    out = np.zeros((len(F), 3, 2)); auto = ch < 0; me = bpy.data.meshes.new('uv'); me.from_pydata(V.tolist(), [], F.tolist()); me.uv_layers.new(name='UV'); o = bpy.data.objects.new('uv', me); bpy.context.scene.collection.objects.link(o); bpy.context.view_layer.objects.active = o; o.select_set(True)
    cut = {}
    for f, tri in enumerate(F.tolist()):
        for k in range(3): cut.setdefault((min(tri[k], tri[k-1]), max(tri[k], tri[k-1])), []).append(ch[f])
    me.edges.foreach_set('use_seam', [len(set(cut.get((min(e.vertices), max(e.vertices)), [0]))) > 1 for e in me.edges]); E = lambda: bpy.ops.object.mode_set(mode='EDIT'); X = lambda: bpy.ops.object.mode_set(mode='OBJECT')
    def pick(m): X(); me.vertices.foreach_set('select', np.zeros(len(V), bool)); me.edges.foreach_set('select', np.zeros(len(me.edges), bool)); me.polygons.foreach_set('select', m); E()
    E(); bpy.ops.mesh.select_mode(type='FACE'); pick(~auto); bpy.ops.uv.unwrap(method='CONFORMAL', margin=0.)
    if auto.any(): pick(auto); bpy.ops.uv.smart_project(angle_limit=math.radians(70), island_margin=0.)
    pick(np.ones(len(F), bool)); bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.average_islands_scale(); bpy.ops.uv.pack_islands(rotate=True, margin_method='FRACTION', margin=.0016, shape_method='CONCAVE'); X()
    uv = np.empty(len(F)*6, np.float32); me.uv_layers.active.data.foreach_get('uv', uv); bpy.data.objects.remove(o); return uv.reshape(-1, 3, 2).astype(float)
def spread(mask, arrs, it):
    """loang màu ra ngoài mép mảnh UV"""
    m = mask.copy()
    for _ in range(it):
        for ax, d in ((0, 1), (0, -1), (1, 1), (1, -1)):
            r = np.roll(m, d, ax) & ~m
            for a in arrs: a[r] = np.roll(a, d, ax)[r]
            m |= r
    return m
def bake_skin(soup, S, field):
    """trả bản UV mới cho soup và các lớp ảnh"""
    V, F = np.concatenate(soup.V), np.concatenate(soup.F); N, K = np.concatenate(soup.N), np.concatenate(soup.C); n = [len(f) for f in soup.F]; at = np.r_[0, np.cumsum(n)]; leaf = np.concatenate([np.full(k, x == 'leaf') for k, x in zip(n, soup.src)]); UV = np.concatenate(soup.UV).astype(float); lf = LEAF if leaf.any() else 0
    ch = np.full(len(F), -1); [ch.__setitem__(slice(at[i], at[i+1]), charts(soup.V[i], soup.F[i]-soup.v0[i], x[1], x[0])+at[i]) for i, x in enumerate(soup.src) if isinstance(x, tuple)]; UV[~leaf] = unwrap(V, F[~leaf], ch[~leaf])*[1, 1-lf]+[0, lf]; UV[leaf] = UV[leaf]*[1, lf*.96]; tri = np.full((S, S), -1); L = np.zeros((S, S, 3)); px = np.stack([UV[..., 0]*S, (1-UV[..., 1])*S], -1)      # ảnh: hàng 0 ở trên
    for f in np.nonzero(~leaf)[0]:
        a, b, c = px[f]; x0, y0 = np.maximum(np.floor(px[f].min(0)-.5).astype(int), 0); x1, y1 = np.minimum(np.ceil(px[f].max(0)+.5).astype(int), S-1); det = (b[0]-a[0])*(c[1]-a[1])-(c[0]-a[0])*(b[1]-a[1])
        if abs(det) < 1e-9: continue
        X, Y = np.meshgrid(np.arange(x0, x1+1)+.5, np.arange(y0, y1+1)+.5); l1 = ((X-a[0])*(c[1]-a[1])-(c[0]-a[0])*(Y-a[1]))/det; l2 = ((b[0]-a[0])*(Y-a[1])-(X-a[0])*(b[1]-a[1]))/det; l0 = 1-l1-l2; m = (l0 >= -.03) & (l1 >= -.03) & (l2 >= -.03); yy, xx = np.nonzero(m); tri[yy+y0, xx+x0] = f; L[yy+y0, xx+x0] = np.stack([l0[m], l1[m], l2[m]], 1)
    mask = tri >= 0; t = tri[mask]; w = L[mask][..., None]; P = (V[F[t]]*w).sum(1); Nl = unit((N[t]*w).sum(1)); C = (K[t]*w).sum(1); Nh = Nl.copy(); H = np.zeros(len(t)); E = np.zeros(len(t)); R = np.full(len(t), .85)
    for i, src in enumerate(soup.src):
        q = np.nonzero((t >= at[i]) & (t < at[i+1]))[0]
        if not len(q) or src == 'leaf': continue
        p = P[q]
        if src is None:                                         # mảnh nhỏ: giữ màu đỉnh, thêm hạt
            g = noise3(p, 5., 71)*.6+noise3(p, 11., 73)*.4; C[q] *= (.72+.56*g)[:, None]; H[q] = g*.05; continue
        c, maj, occ = src; own = maj[t[q]-at[i]]; Gr, Nut = np.zeros(len(q)), np.ones(len(q))
        for _ in range(2): p = p-Nl[q]*np.clip(c.g.at(p), -.18, .18)[:, None]                                       # về đúng mặt nặn gốc
        for k in np.unique(own):
            m = own == k; pr = c.add[k]; _, a, b = pr.eval(p[m]); n6 = max(6, round(2*np.pi*pr.rm/.3)); u = b/(2*np.pi); wv = noise2(u*n6*.5, a*.45, n6//2 or 1, 5)*1.6; f1 = np.abs(2*noise2(u*n6+0, a*.3+wv, n6, pr.seed % 50+7)-1); f2 = noise2(u*n6*3, a*1.6+wv, n6*3, 9); Gr[m] = np.clip(f1/.55, 0, 1)*.7+f2*.3; Nut[m] = np.clip(np.abs(2*noise2(u*n6*2, a*.55+wv*1.3, n6*2, pr.seed % 50+17)-1)/.16, 0, 1)*np.clip(f1/.2, 0, 1)      # thớ dọc: khe mảnh, sợi mịn
        nh = c.normal(p, c.h*.9); nh = np.where(((nh*Nl[q]).sum(1) < .15)[:, None], Nl[q], nh); Nh[q] = unit(nh+Nl[q]*.25); oc = (occ[F[t[q]]-soup.v0[i]]*L[mask][q]).sum(1); C[q] = c.paint(p, Nh[q], own, Gr)*((.24+.84*sstep(oc*1.12))*(.58+.46*Nut))[:, None]; H[q] = Gr*.12+Nut*.07; R[q] = .95-.25*Gr
        for path, r, _ in c.veins: d = np.min([np.linalg.norm(p-(a+np.clip(((p-a)@(b-a))/((b-a)@(b-a)), 0, 1)[:, None]*(b-a)), axis=1) for a, b in zip(path[:-1], path[1:])], 0); E[q] = np.maximum(E[q], np.exp(-(d/.42)**2))
    e1, e2 = V[F[:, 1]]-V[F[:, 0]], V[F[:, 2]]-V[F[:, 0]]; d1, d2 = UV[:, 1]-UV[:, 0], UV[:, 2]-UV[:, 0]; det = d1[:, 0]*d2[:, 1]-d2[:, 0]*d1[:, 1]; det = np.where(np.abs(det) < 1e-12, 1e-12, det); T = unit((e1*d2[:, 1:]-e2*d1[:, 1:])/det[:, None])[t]; sg = np.sign(det)[t]
    T = unit(T-Nl*(T*Nl).sum(1)[:, None]); B = np.cross(Nl, T)*sg[:, None]; col = np.zeros((S, S, 3)); nx, ny, h, emi, rgh = (np.zeros((S, S)) for _ in range(5)); rgh += .9; dens = math.sqrt(mask.sum()/max(np.linalg.norm(np.cross(e1, e2), axis=1)[~leaf].sum()/2, 1e-6)); h[mask] = H; spread(mask, [h], 2); gy, gx = np.gradient(h)
    nt = np.stack([(Nh*T).sum(1), (Nh*B).sum(1), np.maximum((Nh*Nl).sum(1), .1)], 1); nt[:, 0] -= gx[mask]*dens; nt[:, 1] += gy[mask]*dens; nt = unit(nt); col[mask] = np.clip(C, 0, 1); nx[mask], ny[mask] = nt[:, 0], nt[:, 1]; emi[mask], rgh[mask] = E, R; full = spread(mask, [col, nx, ny, emi, rgh], 4); col[~full] = col[mask].mean(0)
    if lf: leaf_cells(col, nx, ny, rgh, S, lf, K[leaf])
    print(f'  ảnh {S}: {dens:.1f} điểm mỗi stud, phủ {mask.mean()*100:.0f}%'); return UV, dict(S=S, col=col, nx=nx, ny=ny, emi=emi, rgh=rgh)
def leaf_cells(col, nx, ny, rgh, S, lf, K):
    """8 mẫu lá: gân giữa, gân xiên, mép khô, đốm mục; màu lấy từ dải màu đỉnh của lá"""
    h = int(S*lf*.98); w = S//8; tone = np.quantile(K.reshape(-1, 3), np.linspace(.15, .95, 8), axis=0); lum = K.reshape(-1, 3).sum(1); pick = K.reshape(-1, 3)[np.argsort(lum)[(np.linspace(.35, .97, 8)*(len(lum)-1)).astype(int)]]
    for i in range(8):
        y, x = np.mgrid[0:h, 0:w]; u = (x+.5)/w*2-1; v = 1-(y+.5)/h; vein = np.exp(-(u/.07)**2)+.5*np.exp(-((((v*7-np.abs(u)*1.6) % 1)-.5)/.13)**2); p = np.stack([u.ravel()*2+i*9, v.ravel()*5, np.zeros(u.size)], 1); n = noise3(p, 1.6, 81).reshape(u.shape); dry = sstep((np.abs(u)*.8+n*.7-.72)/.2); c = pick[i]*(.6+.5*v+.35*(n-.5))[..., None]*(1+.45*vein)[..., None]; c = c*(1-dry[..., None])+hexc('5A4426')*(.6+.6*n)[..., None]*dry[..., None]
        s = (slice(S-h, S), slice(i*w, (i+1)*w)); col[s] = np.clip(c, 0, 1); g = np.gradient(vein*1.2); nx[s] = np.clip(-g[1]*1.5+u*.3, -.7, .7); ny[s] = np.clip(g[0]*1.5, -.7, .7); rgh[s] = .7
def paste(folder, key, x, y, B):
    """dán bản nướng vào atlas 1024 ở góc trên trái (x, y); giữ nguyên phần của món khác"""
    S = B['S']; os.makedirs(folder, exist_ok=True); nx, ny = B['nx']*.5+.5, B['ny']*.5+.5; nz = np.sqrt(np.clip(1-B['nx']**2-B['ny']**2, 0, 1))*.5+.5
    for name, a in ((key, B['col']), (key+'N', np.dstack([nx, ny, nz]))):
        path = os.path.join(folder, name+'.png'); px = np.ones((1024, 1024, 4), np.float32)
        if os.path.exists(path): im = bpy.data.images.load(path, check_existing=False); im.colorspace_settings.name = 'Non-Color'; im.pixels.foreach_get(b := np.empty(1024*1024*4, np.float32)); px = b.reshape(1024, 1024, 4)[::-1].copy(); bpy.data.images.remove(im)
        px[y:y+S, x:x+S, :3] = np.clip(a, 0, 1); im = bpy.data.images.new(name, 1024, 1024, alpha=False); im.colorspace_settings.name = 'Non-Color'; im.pixels.foreach_set(px[::-1].ravel()); im.filepath_raw = path; im.file_format = 'PNG'; im.save(); bpy.data.images.remove(im)
