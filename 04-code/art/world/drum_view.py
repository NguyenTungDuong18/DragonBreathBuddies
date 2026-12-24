"""Ảnh duyệt mặt trống quảng trường, ghép đúng như SceneList.lua (sao, 6 Lạc, 6 Hươu, 8 Thuyền, 12 Hình học) trên các đĩa của YardBuilder.
Chạy: blender -b -P art/world/drum_view.py -- <thư mục ra> <tag> [--spp N] [--only top,eye,close]. MESHDIR đổi nguồn mesh."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rlib import *
a = sys.argv[sys.argv.index('--') + 1:]; OUT, TAG = a[0], a[1]; SPP = int(a[a.index('--spp') + 1]) if '--spp' in a else 24; ONLY = a[a.index('--only') + 1].split(',') if '--only' in a else ['top', 'eye', 'close', 'obl', 'high']
os.makedirs(OUT, exist_ok=True)
def rotY(t): c, s = math.cos(t), math.sin(t); return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
def disc(r, y, col, n=120):
    V = [(0, y, 0)] + [(math.sin(i / n * 6.2832) * r, y, math.cos(i / n * 6.2832) * r) for i in range(n)]; T = [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)]
    return np.array(V), np.array(T), np.array(col) / 255.
T0, ST = -.36, .1   # khớp WorldLayout.Plaza.DrumTop0 / DrumStep mới
DISCS = [(90, -.5 - 3.6, (150, 140, 136)), (82, -.5, (232, 220, 198)), (79, -.46, (204, 118, 84)), (66.5, -.42, (232, 220, 198)), (61.4, T0, (92, 56, 44)), (60, T0 + ST, (150, 96, 58)), (54, T0 + 2 * ST, (92, 56, 44)), (53.2, T0 + 3 * ST, (214, 162, 92)), (44, T0 + 4 * ST, (92, 56, 44)), (43.2, T0 + 5 * ST, (150, 96, 58)),
         (35, T0 + 6 * ST, (92, 56, 44)), (34.2, T0 + 7 * ST, (214, 162, 92)), (20.4, T0 + 8 * ST, (92, 56, 44)), (19.6, T0 + 9 * ST, (243, 206, 140)), (5.4, T0 + 10 * ST, (255, 232, 162))]
PLACE = [('WorldDrumStar', 0, 1, 1)] + [('WorldDrumLac', 0, 6, 6)] + [('WorldDrumDeer', 0, 6, 6)] + [('WorldDrumBoat', 0, 8, 8)] + [('WorldDrumGeo', 0, 12, 12)]
def scene():
    reset(); mt = material('m')
    for r, y, c in DISCS: V, T, C = disc(r, y, c); obj('d', V, T, [C] * len(V), mt)
    for name, y, n, _ in PLACE:
        d = load(name)['mesh']; V, C, T = d
        for i in range(n):
            R = rotY(-i / n * 2 * math.pi) if n > 1 else np.eye(3); obj(name + str(i), V @ R.T + np.array([0, y, 0]), T, C, mt)
VIEWS = {'top': dict(eye=(0, 400, .01), at=(0, 0, 0), ortho=142, size=(1100, 1100)), 'eye': dict(eye=(0, 5.5, 52), at=(0, .3, -6), fov=64, size=(1100, 620)), 'close': dict(eye=(26, 5, 4), at=(26, 0, -26), fov=55, size=(1100, 620)), 'high': dict(eye=(0, 60, 48), at=(0, 0, -4), fov=58, size=(1100, 700)), 'obl': dict(eye=(0, 44, 104), at=(0, 0, 8), fov=50, size=(1100, 700))}
for k in ONLY:
    v = VIEWS[k]; scene(); render(f'{OUT}/trong_{k}_{TAG}.png', v['eye'], v['at'], v.get('fov', 40), v['size'], SPP, 12, ortho=v.get('ortho'), sun=(-.45, 1, .6), sun_e=3.0, amb=.95)
print('xong trống', TAG)
