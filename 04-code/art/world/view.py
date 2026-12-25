"""Ảnh duyệt công trình, mỗi mesh 2 góc kèm người cao 5 stud để so cỡ.
Chạy: blender -b -P art/world/view.py -- <thư mục ra> <Tên>... [--spp N] [--size W]
Đặt biến MESHDIR để đọc bản mesh khác (ví dụ bản TRƯỚC lấy từ git). Tên viết có hoặc không có tiền tố World."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rlib import *
a = sys.argv[sys.argv.index('--') + 1:]; OUT = a[0]; names = []; SPP = 24; W = 900; i = 1
while i < len(a):
    if a[i] == '--spp': SPP = int(a[i + 1]); i += 2
    elif a[i] == '--size': W = int(a[i + 1]); i += 2
    else: names.append(a[i]); i += 1
os.makedirs(OUT, exist_ok=True)

def fix(V, T):
    V = np.array(V, float); T = np.array(T); c = V.mean(0); a, b, d = V[T[:, 0]] - c, V[T[:, 1]] - c, V[T[:, 2]] - c; f = np.einsum('ij,ij->i', a, np.cross(b, d)) < 0; T[f] = T[f][:, ::-1]; return V, T
def box(lo, hi):
    V = [(x, y, z) for x in (lo[0], hi[0]) for y in (lo[1], hi[1]) for z in (lo[2], hi[2])]
    return fix(V, [(0, 1, 3), (0, 3, 2), (4, 6, 7), (4, 7, 5), (0, 4, 5), (0, 5, 1), (2, 3, 7), (2, 7, 6), (0, 2, 6), (0, 6, 4), (1, 5, 7), (1, 7, 3)])
def ball(c, r, n=10, m=6):
    V = [(0, r, 0), (0, -r, 0)] + [(r * math.sin(i / m * math.pi) * math.cos(j / n * 2 * math.pi), r * math.cos(i / m * math.pi), r * math.sin(i / m * math.pi) * math.sin(j / n * 2 * math.pi)) for i in range(1, m) for j in range(n)]; I = lambda i, j: 2 + (i - 1) * n + j % n; T = []
    for j in range(n):
        T += [(0, I(1, j), I(1, j + 1)), (1, I(m - 1, j), I(m - 1, j + 1))]
        for i in range(1, m - 1): T += [(I(i, j), I(i, j + 1), I(i + 1, j)), (I(i, j + 1), I(i + 1, j + 1), I(i + 1, j))]
    V, T = fix(V, T); return V + np.asarray(c, float), T
def human(x, y, z):
    """Người 5 stud: chân, thân, đầu"""
    parts = [(box((x - .55, y, z - .3), (x + .55, y + 2.2, z + .3)), (60, 70, 120)), (box((x - .7, y + 2.2, z - .35), (x + .7, y + 3.9, z + .35)), (238, 116, 52)), (ball((x, y + 4.45, z), .55), (246, 206, 170))]
    return parts
def one(name, tag, eye_dir, mt):
    d = load(name); V, C, T, N = d['mesh']; lo, hi = V.min(0), V.max(0); c = (lo + hi) / 2; r = np.linalg.norm(hi - lo) / 2; reset(); mat = material('m')
    sk = d['skin']; obj(name, V, T, C, skinned(sk[0]) if sk else mat, N=N, uv=sk and sk[1])
    if 'outline' in d: V2, C2, T2, _ = d['outline']; obj(name + '_vien', V2, T2, C2, mat)
    g = max(hi[0] - lo[0], hi[2] - lo[2]) * 3 + 200; y0 = min(lo[1], 0) if lo[1] > -3 else lo[1]
    obj('dat', [(-g, y0 - .02, -g), (g, y0 - .02, -g), (g, y0 - .02, g), (-g, y0 - .02, g)], [(0, 2, 1), (0, 3, 2)], [np.array((104, 112, 74)) / 255.] * 4, mat)
    hx = c[0] + (hi[0] - lo[0]) * .36; hz = hi[2] + 3.2 if eye_dir[2] > 0 else lo[2] - 3.2
    for k, ((hv, ht), col) in enumerate(human(hx, y0, hz)): obj(f'ng{k}', hv, ht, np.array(col) / 255., mat)
    e = np.array(eye_dir, float); e /= np.linalg.norm(e); fov = 36; dist = r / math.sin(math.radians(fov / 2)) * 1.0
    render(f'{OUT}/{name[5:] if name.startswith("World") else name}_{tag}.png', c + e * dist, c + np.array([0, -r * .04, 0]), fov, (W, int(W * .7)), SPP, 12, sun=(.63, .57, .52), sun_e=2.9, amb=.75)
for n in names:
    n = n if n.startswith(('World', 'Yard')) else 'World' + n
    one(n, 'a', (.35, .16, 1), 0); one(n, 'b', (1, .5, -.6), 0); print('xong', n)
