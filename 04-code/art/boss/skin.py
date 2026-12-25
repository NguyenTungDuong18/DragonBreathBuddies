"""Nướng ảnh màu vẽ tay cho lưới boss: trải UV, tính màu cho TỪNG ĐIỂM ẢNH từ bản nặn gốc (không phải từ lưới đã tỉa).
 Xếp vào atlas 1024 ở art/boss/tex/<khóa>.png. Không dùng pháp tuyến: mảng sáng tối vẽ thẳng vào màu cho nhẹ."""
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
def unwrap(V, F, ch, wide=1):
    """ch: số mảnh của từng mặt; -1: để Blender tự chia. wide: xếp vào mấy ô vuông cạnh nhau"""
    out = np.zeros((len(F), 3, 2)); auto = ch < 0; me = bpy.data.meshes.new('uv'); me.from_pydata(V.tolist(), [], F.tolist()); me.uv_layers.new(name='UV'); o = bpy.data.objects.new('uv', me); bpy.context.scene.collection.objects.link(o); bpy.context.view_layer.objects.active = o; o.select_set(True)
    cut = {}
    for f, tri in enumerate(F.tolist()):
        for k in range(3): cut.setdefault((min(tri[k], tri[k-1]), max(tri[k], tri[k-1])), []).append(ch[f])
    me.edges.foreach_set('use_seam', [len(set(cut.get((min(e.vertices), max(e.vertices)), [0]))) > 1 for e in me.edges]); E = lambda: bpy.ops.object.mode_set(mode='EDIT'); X = lambda: bpy.ops.object.mode_set(mode='OBJECT')
    def pick(m): X(); me.vertices.foreach_set('select', np.zeros(len(V), bool)); me.edges.foreach_set('select', np.zeros(len(me.edges), bool)); me.polygons.foreach_set('select', m); E()
    E(); bpy.ops.mesh.select_mode(type='FACE'); pick(~auto); bpy.ops.uv.unwrap(method='CONFORMAL', margin=0.)
    if auto.any(): pick(auto); bpy.ops.uv.smart_project(angle_limit=math.radians(70), island_margin=0.)
    pick(np.ones(len(F), bool)); bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.average_islands_scale(); X()
    def read(): uv = np.empty(len(F)*6, np.float32); me.uv_layers.active.data.foreach_get('uv', uv); return uv.reshape(-1, 3, 2).astype(float)
    uv = read(); d = uv[:, 1:]-uv[:, :1]; area = np.abs(d[:, 0, 0]*d[:, 1, 1]-d[:, 0, 1]*d[:, 1, 0]); isle = islands(F, uv); size = np.bincount(isle, area, len(F)); box = np.zeros(len(F), int); load = np.zeros(wide)
    for i in np.argsort(-size)[:(size > 0).sum()]: box[i] = load.argmin(); load[box[i]] += size[i]                    # chia đều diện tích mảnh cho các ô
    out = np.zeros_like(uv)
    for w in range(wide): m = box[isle] == w; pick(m); bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.pack_islands(rotate=True, margin_method='FRACTION', margin=.005, shape_method='CONCAVE'); X(); out[m] = (read()[m]+[w, 0])/[wide, 1]
    bpy.data.objects.remove(o); return out
def islands(F, uv):
    """số đảo UV của từng mặt: hai mặt chung đảo khi chung đỉnh và cùng toạ độ UV ở đỉnh đó"""
    key = np.unique(np.c_[F.ravel(), np.round(uv.reshape(-1, 2)*1e5).astype(np.int64)], axis=0, return_inverse=True)[1].reshape(-1, 3); lab = np.arange(key.max()+1)
    while True:
        new = lab.copy(); m = new[key].min(1); [np.minimum.at(new, key[:, i], m) for i in range(3)]; new = new[new]
        if (new == lab).all(): return np.unique(lab[key[:, 0]], return_inverse=True)[1].reshape(-1)
        lab = new
def spread(mask, arrs, it):
    """loang màu ra ngoài mép mảnh UV"""
    m = mask.copy()
    for _ in range(it):
        for ax, d in ((0, 1), (0, -1), (1, 1), (1, -1)):
            r = np.roll(m, d, ax) & ~m
            for a in arrs: a[r] = np.roll(a, d, ax)[r]
            m |= r
    return m
def fill(mask, a):
    """lấp hết chỗ trống bằng màu lân cận (qua các mức thu nhỏ) để nhìn xa không kéo màu lạ vào mép"""
    lv = [(np.where(mask[..., None], a, 0), mask.astype(float)[..., None])]
    while min(lv[-1][0].shape[:2]) > 1: lv.append(tuple(x.reshape(x.shape[0]//2, 2, x.shape[1]//2, 2, -1).sum((1, 3)) for x in lv[-1]))
    out = lv[-1][0]/np.maximum(lv[-1][1], 1e-9)
    for c, w in lv[-2::-1]: up = out.repeat(2, 0).repeat(2, 1); out = np.where(w > 0, c/np.maximum(w, 1e-9), up)
    a[~mask] = out[~mask]
def bake_skin(soup, S, field, wide=1):
    """trả bản UV mới cho soup và ảnh màu cao S, rộng S*wide"""
    V, F = np.concatenate(soup.V), np.concatenate(soup.F); N, K = np.concatenate(soup.N), np.concatenate(soup.C); n = [len(f) for f in soup.F]; at = np.r_[0, np.cumsum(n)]; leaf = np.concatenate([np.full(k, x == 'leaf') for k, x in zip(n, soup.src)]); UV = np.concatenate(soup.UV).astype(float); lf = LEAF if leaf.any() else 0
    ch = np.full(len(F), -1); [ch.__setitem__(slice(at[i], at[i+1]), charts(soup.V[i], soup.F[i]-soup.v0[i], x[1], x[0])+at[i]) for i, x in enumerate(soup.src) if isinstance(x, tuple)]; UV[~leaf] = unwrap(V, F[~leaf], ch[~leaf], wide)*[1, 1-lf]+[0, lf]; UV[leaf] = UV[leaf]*[1, lf*.96]; X_ = S*wide; tri = np.full((S, X_), -1); L = np.zeros((S, X_, 3)); px = np.stack([UV[..., 0]*X_, (1-UV[..., 1])*S], -1)      # ảnh: hàng 0 ở trên
    for f in np.nonzero(~leaf)[0]:
        a, b, c = px[f]; x0, y0 = np.maximum(np.floor(px[f].min(0)-.5).astype(int), 0); x1, y1 = np.minimum(np.ceil(px[f].max(0)+.5).astype(int), (X_-1, S-1)); det = (b[0]-a[0])*(c[1]-a[1])-(c[0]-a[0])*(b[1]-a[1])
        if abs(det) < 1e-9: continue
        X, Y = np.meshgrid(np.arange(x0, x1+1)+.5, np.arange(y0, y1+1)+.5); l1 = ((X-a[0])*(c[1]-a[1])-(c[0]-a[0])*(Y-a[1]))/det; l2 = ((b[0]-a[0])*(Y-a[1])-(X-a[0])*(b[1]-a[1]))/det; l0 = 1-l1-l2; m = (l0 >= -.03) & (l1 >= -.03) & (l2 >= -.03); yy, xx = np.nonzero(m); tri[yy+y0, xx+x0] = f; L[yy+y0, xx+x0] = np.stack([l0[m], l1[m], l2[m]], 1)
    mask = tri >= 0; t = tri[mask]; w = L[mask][..., None]; P = (V[F[t]]*w).sum(1); Nl = unit((N[t]*w).sum(1)); C = (K[t]*w).sum(1);
    for i, src in enumerate(soup.src):
        q = np.nonzero((t >= at[i]) & (t < at[i+1]))[0]
        if not len(q) or not isinstance(src, tuple): continue      # lá, mảnh nhỏ: giữ màu đỉnh
        p = P[q]
        c, maj, occ = src; own = maj[t[q]-at[i]]; Gr = np.zeros(len(q))
        for _ in range(2): p = p-Nl[q]*np.clip(c.g.at(p), -.18, .18)[:, None]                                       # về đúng mặt nặn gốc
        for k in np.unique(own):
            m = own == k; pr = c.add[k]; _, a, b = pr.eval(p[m]); n6 = max(3, round(2*np.pi*pr.rm/.75)); u = b/(2*np.pi); wv = noise2(u*n6*.5, a*.3, max(n6//2, 1), 5)*1.6; Gr[m] = np.clip(np.abs(2*noise2(u*n6, a*.18+wv, n6, pr.seed % 50+7)-1)/.35, 0, 1)      # vệt cọ to, dài theo thớ
        nh = c.normal(p, c.h*.9); nh = np.where(((nh*Nl[q]).sum(1) < .15)[:, None], Nl[q], nh); oc = (occ[F[t[q]]-soup.v0[i]]*L[mask][q]).sum(1); C[q] = c.paint(p, unit(nh+Nl[q]*.25), own, Gr)*(.38+.68*sstep(oc*1.12))[:, None]
    col = np.zeros((S, X_, 3)); col[mask] = np.clip(C, 0, 1); full = spread(mask, [col], 10); fill(full, col)
    if lf: leaf_cells(col, S, X_, lf, K[leaf])
    print(f'  ảnh {X_}x{S}: phủ {mask.mean()*100:.0f}%'); return UV, calm(tune(lift(col)))
def leaf_cells(col, S, X_, lf, K):
    """8 mẫu lá vẽ tay: hai nửa sáng tối, gân giữa, mép cháy; màu lấy từ dải màu đỉnh của lá"""
    h = int(S*lf*.98); w = X_//8; K = K.reshape(-1, 3); pick = K[np.argsort(K.sum(1))[(np.linspace(.4, .97, 8)*(len(K)-1)).astype(int)]]; y, x = np.mgrid[0:h, 0:w]; u = (x+.5)/w*2-1; v = 1-(y+.5)/h
    for i in range(8): c = pick[i]*((.72+.35*v)*np.where(u > 0, 1.18, .9)*(1+.4*np.exp(-(u/.09)**2)))[..., None]; dry = sstep((v-.8)/.15)[..., None]; col[S-h:S, i*w:(i+1)*w] = np.clip(c*(1-dry)+hexc('B0763A')*dry, 0, 1)
def lift(C):
    """sáng và tươi hơn một nấc: sân Mộc Tinh trong Studio tối hơn cảnh duyệt trong Blender (đã so bằng mắt từ 60 stud)"""
    v = np.maximum(C.max(-1, keepdims=True), .004); g = C.mean(-1, keepdims=True); return np.clip((g+(C-g)*1.18)*np.minimum(v**.78, .95)/v, 0, 1)
def tune(C):
    """nấc cuối, chỉnh bằng mắt trong Studio (bóng boss là khối gọn nên thân ít bóng tự đổ): gỗ ấm và đậm hơn, rêu dịu lại, tím và trống đồng giữ nguyên"""
    r, g, b = C[..., 0], C[..., 1], C[..., 2]; v = C.max(-1); moss = np.clip((g-np.maximum(r, b))*4, 0, 1)*np.clip(1-(b-r)*4, 0, 1); cool = np.clip((b-r)*4, 0, 1); wood = (1-moss)*(1-cool)
    m = C.mean(-1, keepdims=True); D = m+(C-m)*(1.3-.35*moss)[..., None]; return np.clip(D*(np.maximum(v, .004)**.28*.95*(1-.2*moss))[..., None]*(1+wood[..., None]*np.array([.1, -.03, -.1])), 0, 1)
def calm(C):
    """bớt loang lổ: kéo các mảng gỗ về gần sắc giữa một phần ba; khe sâu, rêu, tím, trống đồng giữ nguyên"""
    r, g, b = C[..., 0], C[..., 1], C[..., 2]; v = np.maximum(C.max(-1), .004); wood = np.clip((r-np.maximum(g, b))*14+.6, 0, 1); k = .36*wood*sstep((v-.1)/.1)*(1-sstep((v-.82)/.1)); return np.clip(C*((v+(.52-v)*k)/v)[..., None]*(1-(k*.25)[..., None]*np.array([-.02, .02, -.1])), 0, 1)
def paste(folder, key, x, y, col):
    """dán bản nướng vào atlas 1024 ở góc trên trái (x, y); giữ nguyên phần của món khác"""
    os.makedirs(folder, exist_ok=True); path = os.path.join(folder, key+'.png'); px = np.ones((1024, 1024, 4), np.float32)
    if os.path.exists(path): im = bpy.data.images.load(path, check_existing=False); im.colorspace_settings.name = 'Non-Color'; im.pixels.foreach_get(b := np.empty(1024*1024*4, np.float32)); px = b.reshape(1024, 1024, 4)[::-1].copy(); bpy.data.images.remove(im)
    px[y:y+col.shape[0], x:x+col.shape[1], :3] = col; im = bpy.data.images.new(key, 1024, 1024, alpha=False); im.colorspace_settings.name = 'Non-Color'; im.pixels.foreach_set(px[::-1].ravel()); im.filepath_raw = path; im.file_format = 'PNG'; im.save(); bpy.data.images.remove(im)
