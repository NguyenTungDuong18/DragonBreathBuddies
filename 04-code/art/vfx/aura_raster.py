"""Bộ tô tam giác bằng numba (thay raster.c khi máy không có gcc, ví dụ Windows). Chỉ để xem trước, KHÔNG phải ảnh Roblox.
Dùng: from aura_raster import raster; raster(v(n*3,3) float32 trong hệ camera, màu(n,3), alpha(n), W, H, f, zbuf(H,W), ảnh(H,W,3))"""
import numpy as np
from numba import njit


@njit(cache=True, fastmath=True, error_model='numpy')
def _one(ax, ay, az, bx, by, bz, cx, cy, cz, r, g, b, al, W, H, f, zb, im):
    x = np.empty(3); y = np.empty(3); iz = np.empty(3)
    iz[0], iz[1], iz[2] = 1.0 / az, 1.0 / bz, 1.0 / cz
    x[0], y[0] = W * .5 + ax * iz[0] * f, H * .5 - ay * iz[0] * f
    x[1], y[1] = W * .5 + bx * iz[1] * f, H * .5 - by * iz[1] * f
    x[2], y[2] = W * .5 + cx * iz[2] * f, H * .5 - cy * iz[2] * f
    A = (x[1] - x[0]) * (y[2] - y[0]) - (x[2] - x[0]) * (y[1] - y[0])
    if A >= -1e-6:
        return  # mặt sau bị bỏ như Roblox
    x0 = int(np.floor(min(x[0], min(x[1], x[2])))); x1 = int(np.ceil(max(x[0], max(x[1], x[2]))))
    y0 = int(np.floor(min(y[0], min(y[1], y[2])))); y1 = int(np.ceil(max(y[0], max(y[1], y[2]))))
    x0 = max(x0, 0); y0 = max(y0, 0); x1 = min(x1, W); y1 = min(y1, H)
    for j in range(y0, y1):
        for i in range(x0, x1):
            X = i + .5; Y = j + .5
            w0 = ((x[1] - X) * (y[2] - Y) - (x[2] - X) * (y[1] - Y)) / A
            w1 = ((x[2] - X) * (y[0] - Y) - (x[0] - X) * (y[2] - Y)) / A
            w2 = 1 - w0 - w1
            if w0 < 0 or w1 < 0 or w2 < 0:
                continue
            z = w0 * iz[0] + w1 * iz[1] + w2 * iz[2]
            if z <= zb[j, i]:
                continue
            if al > .995:
                zb[j, i] = z
                im[j, i, 0] = r; im[j, i, 1] = g; im[j, i, 2] = b
            else:
                im[j, i, 0] += (r - im[j, i, 0]) * al
                im[j, i, 1] += (g - im[j, i, 1]) * al
                im[j, i, 2] += (b - im[j, i, 2]) * al


@njit(cache=True, fastmath=True, error_model='numpy')
def raster(v, col, al, W, H, f, zb, im):
    N = np.float32(.4)
    n = v.shape[0] // 3
    o = np.empty((4, 3), np.float32)
    for i in range(n):
        m = 0
        for k in range(3):
            a = v[i * 3 + k]; b = v[i * 3 + (k + 1) % 3]
            if a[2] > N:
                o[m, 0], o[m, 1], o[m, 2] = a[0], a[1], a[2]; m += 1
            if (a[2] > N) != (b[2] > N):
                q = (N - a[2]) / (b[2] - a[2])
                for d in range(3):
                    o[m, d] = a[d] + (b[d] - a[d]) * q
                m += 1
        c = col[i]
        if m >= 3:
            _one(o[0, 0], o[0, 1], o[0, 2], o[1, 0], o[1, 1], o[1, 2], o[2, 0], o[2, 1], o[2, 2], c[0], c[1], c[2], al[i], W, H, f, zb, im)
        if m == 4:
            _one(o[0, 0], o[0, 1], o[0, 2], o[2, 0], o[2, 1], o[2, 2], o[3, 0], o[3, 1], o[3, 2], c[0], c[1], c[2], al[i], W, H, f, zb, im)
