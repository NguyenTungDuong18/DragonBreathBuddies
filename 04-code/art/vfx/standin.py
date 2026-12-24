"""Rồng Trưởng thành ĐÓNG THẾ (bản phác thảo của lead) -> /tmp/vfxprev/standin_<hệ>.npz để dựng hình duyệt hào quang
khi chưa có mesh thật. python3 art/vfx/standin.py Fire Wind Ice Storm"""
import sys, os
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..')); sys.path.insert(0, ROOT + '/art/adult_sketch')
import numpy as np, sketch as K
E, D, B, S = K.E, K.D, K.B, K.S
for el in sys.argv[1:]:
    d = E.Dragon(el); w = K.warp_fn(d, 1); V, F, C, N, W = d.g.out(); got = {}
    def pin(x, h): got['x'] = x.copy(); return x
    V2, _ = w(V, W, N, F, pin); V2[:, 2] = np.maximum(V2[:, 2], 0); xb = got['x']
    HV, HF, HN, HW, HO = D.shell(d); X, Nn = w(HV, HW, HN, HF, pin); xo = got['x']; A = D.hull(X, HF, Nn, HW, HO, B.OUTLINE * .95)
    c = w.c2 * S; l = np.r_[0, np.cumsum(np.linalg.norm(np.diff(c, axis=0), axis=1))]; un = l / l[-1]
    par = lambda x: np.interp(x, w.u, un)
    # mỗi đỉnh viền lấy tham số của đỉnh gốc gần nhất
    from scipy.spatial import cKDTree
    t = cKDTree(X); xo2 = par(xo)[t.query(A[0])[1]]; rb = lambda v: np.column_stack([-v[:, 0], v[:, 2], v[:, 1]])
    V3 = np.concatenate([V2, A[0]]) * S; F3 = np.concatenate([F, A[1] + len(V2)]); col = np.asarray(C).reshape(-1, 3, 3)[:, 0] if np.asarray(C).size == len(F) * 9 else np.asarray(C).reshape(-1, 3)
    if col.max() > 1.01: col = col / 255
    ink = np.tile(np.array(d.k['out3'], float), (len(A[1]), 1)).reshape(len(A[1]), -1)[:, :3]
    i = np.linspace(0, len(c) - 1, 121).astype(int)
    np.savez_compressed(f'/tmp/vfxprev/standin_{el}.npz', V=rb(V3).astype(np.float32), F=F3, C=np.concatenate([col, ink]).astype(np.float32), U=np.concatenate([par(xb), xo2]).astype(np.float32), Q=rb(c[i]), UQ=un[i])
    print(el, len(F3), V3.min(0).round(1), V3.max(0).round(1), 'len', l[-1].round(1), 'fwd', rb(c[:1] - c[40:41]))
