"""Bảng xem nhanh: python3 art/world/sheet.py out.png Tên1 Tên2 ..."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rlib import *
out, names = sys.argv[1], sys.argv[2:]; reset(); mt = material('m'); cols = math.ceil(math.sqrt(len(names) * 1.6))
for i, n in enumerate(names):
    d = load('World' + n); V = d['mesh'][0]; lo, hi = V.min(0), V.max(0); k = 8 / max(hi - lo); r, c = divmod(i, cols); a = .6; R = np.array([[math.cos(a), 0, math.sin(a)], [0, 1, 0], [-math.sin(a), 0, math.cos(a)]])
    for q, p in d.items(): obj(n + ('_vien' if q == 'outline' else ''), ((p[0] - (lo + hi) / 2) * k) @ R.T + np.array([c * 10, 0, r * 12.]), p[2], p[1], mt)
rows = math.ceil(len(names) / cols); W = cols * 10; H = rows * 9.4; at = np.array([(cols - 1) * 5, 0, (rows - 1) * 6.]); eye = at + np.array([0, 60, 70.]); render(out, eye, at, ortho=max(W, H * 1.6), size=(1280, int(1280 * H / W)), spp=6, sun_e=2.4, sky=((.8, .86, .9), (.8, .86, .9)))
