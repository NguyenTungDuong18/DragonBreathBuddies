"""Đo chỗ đeo phụ kiện từ MeshData (cổ, sừng) -> src/client/Species/Fit.luau. Chạy lại khi mesh rồng đổi: python3 art/species/fit.py"""
import sys, os, re; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from look import *
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
pal = open(ROOT+'/src/client/Species/Palettes.luau').read(); body = {}
for blk, stages in (('SOURCE', ('Baby', 'Youth')), ('ADULT', ('Adult',))):
    t = pal[pal.index('Palettes.%s = {' % blk):]; t = t[:t.index('\n}')]
    for e in EL:
        q = t[t.index('\t%s = {' % e):]; g = lambda k: re.search(r'\b%s = "([^"]+)"' % k, q).group(1).split(); body.update({(s, e): (g('body')+g('belly'), g('horn'), g('tip')[0]) for s in stages})
rgbi = lambda h: np.array([int(h[i:i+2], 16) for i in (0, 2, 4)])
def near(C, cols, tol=26): return np.min([np.linalg.norm(C.astype(int)-rgbi(c), axis=1) for c in cols], 0) < tol
NECK = dict(Baby=('Neck', 'Head', .28), Youth=('Neck1', 'Neck2', .35), Adult=('Neck2', 'Neck3', .30)); out = ['--!strict', '-- Tự sinh bởi art/species/fit.py: chỗ đeo phụ kiện, tính từ gốc xương (stud).', 'local Fit: { [string]: { [string]: any } } = {}']
f3 = lambda v: 'Vector3.new(%.3f, %.3f, %.3f)' % tuple(v)
for st in ('Baby', 'Youth', 'Adult'):
    out.append(f'Fit.{st} = {{')
    for e in EL:
        m = mesh('Dragon'+st+e); d = m['mesh']; P, C = d['P'], d['C'][:, :3]; J = {n: q for n, _, q in m['bones']}; names = [n for n, _, _ in m['bones']]; a, b, f = NECK[st]; skin, horn, tip = body[st, e]
        dom = np.array(names)[d['B'][np.arange(len(P)), d['W'].argmax(1)]]; ax = J[b]-J[a]; ax /= np.linalg.norm(ax); c = J[a]+(J[b]-J[a])*f; k = near(C, skin, 40); L = np.linalg.norm(J[b]-J[a]); h = (P-c)@ax; s = k & (abs(h) < L*.30); r = P[s]-c; r -= np.outer(r@ax, ax); fw = np.cross([1., 0, 0], ax); fw = fw if fw[2] < 0 else -fw
        x, z = r[:, 0], r@fw; near_ = np.hypot(x, z) < L*1.1; x, z = x[near_], z[near_]; zf, zb, xs = np.percentile(z, 96), np.percentile(z, 6), np.percentile(abs(x), 95); c = c+fw*(zf+zb)/2; R = (zf-zb)/2
        T = d['T']; q = near(C, horn+[tip], 14)[T].all(1) & (P[T][:, :, 0].mean(1) < -.05) & (P[T][:, :, 1].mean(1) > J['Head'][1]+.1); t = T[q]; _, w = np.unique(P.round(3), axis=0, return_inverse=True); w = w.reshape(-1); g = coo_matrix((np.ones(3*len(t)), (np.r_[w[t[:, 0]], w[t[:, 1]], w[t[:, 2]]], np.r_[w[t[:, 1]], w[t[:, 2]], w[t[:, 0]]])), (w.max()+1,)*2); _, lab = connected_components(g, False)
        L3 = lab[w[t[:, 0]]]; best = max(np.unique(L3), key=lambda l: np.ptp(P[t[L3 == l]].reshape(-1, 3)[:, 1])); H = np.unique(P[t[L3 == best]].reshape(-1, 3), axis=0)      # sừng = cụm cao nhất cùng màu sừng
        # gốc sừng: phần thấp nhất của cụm, trục theo hướng mọc của đoạn dưới
        y0 = np.percentile(H[:, 1], 2); hh = np.percentile(H[:, 1], 98)-y0; lo = H[H[:, 1] < y0+hh*.20]; hi = H[(H[:, 1] > y0+hh*.24) & (H[:, 1] < y0+hh*.42)]; hi = hi[np.abs(hi[:, 0]-np.median(lo[:, 0])) < hh*.30]; hx = hi.mean(0)-lo.mean(0); hx /= np.linalg.norm(hx); hc = lo.mean(0)+hx*hh*.10; v = lo-lo.mean(0); v -= np.outer(v@hx, hx); hr = np.percentile(np.linalg.norm(v, axis=1), 70)
        out.append(f'\t{e} = {{ neckBone = "{a}", neck = {f3(c-J[a])}, neckAxis = {f3(ax)}, neckX = {xs:.3f}, neckZ = {R:.3f}, horn = {f3(hc-J["Head"])}, hornAxis = {f3(hx)}, hornR = {hr:.3f}, head = {f3(J["Head"])}, top = {P[np.isin(dom, ["Head", "ManeC", "ManeC1", "ManeC2"])][:, 1].max():.2f} }},'); print(st, e, 'cổ', c.round(2), 'rx', round(xs, 2), 'rz', round(R, 2), 'sừng', hc.round(2), hx.round(2), round(hr, 3), len(H))
    out.append('}')
open(ROOT+'/src/client/Species/Fit.luau', 'w').write('\n'.join(out+['', 'return Fit', '']))
