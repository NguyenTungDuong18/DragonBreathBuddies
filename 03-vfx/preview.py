"""Xem trước hiệu ứng ngoài Roblox (KHÔNG phải ảnh chụp Roblox). Đọc lại đúng mesh + xương đã xuất ở
src/shared/MeshData/Vfx*.luau và chạy đúng biên đạo src/client/Vfx/Choreo.luau bằng tools/lune, tự da-xương rồi tô bằng raster.c.
Trời, đất, núi, bloom và hạt nhỏ chỉ là phông mô phỏng.
  python3 art/vfx/preview.py sheet [--times ..] | hero | drum | strip --t0 .6 --fps 24 --n 24 | breath --element Fire | clip | clip-breath
"""
import sys, os, re, math, json, base64, subprocess, argparse, ctypes
import numpy as np
from PIL import Image, ImageFilter, ImageDraw, ImageFont
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..')); HERE = os.path.dirname(os.path.abspath(__file__))
MD = os.path.join(ROOT, 'src', 'shared', 'MeshData'); TMP = '/tmp/vfxprev'; os.makedirs(TMP, exist_ok=True)
so = TMP + '/raster.so'
if not os.path.exists(so) or os.path.getmtime(so) < os.path.getmtime(HERE + '/raster.c'):
    subprocess.run(['gcc', '-O3', '-march=native', '-ffast-math', '-shared', '-fPIC', '-o', so, HERE + '/raster.c', '-lm'], check=True)
LIB = ctypes.CDLL(so); fp = lambda a: a.ctypes.data_as(ctypes.POINTER(ctypes.c_float))
hexc = lambda h: np.array([int(h[i:i+2], 16) / 255 for i in (1, 3, 5)], np.float32)
META = {}
for m in re.finditer(r'(\w+) = \{ size = \{ ([^}]*) \}, center = \{ ([^}]*) \}, tris = (\d+)(?:, rest = \{ ([^}]*) \})?', open(MD + '/VfxMeta.luau').read()):
    fl = lambda s: np.array([float(x) for x in s.split(',')]) if s else None
    META[m[1]] = dict(size=fl(m[2]), center=fl(m[3]), tris=int(m[4]), rest=fl(m[5]).reshape(-1, 3) if m[5] else None)
_mesh = {}
def mesh_of(name):
    if name not in _mesh:
        s = open(f'{MD}/{name}.luau').read(); g = lambda k: re.search(k + r'="([^"]*)"', s); sc = float(re.search(r'scale=([\d.e-]+)', s)[1])
        d = lambda k, t, w: np.frombuffer(base64.b64decode(g(k)[1]), t).reshape(-1, w)
        P = d('pos', np.int16, 3) * sc; C = d('col', np.uint8, 4)[:, :3] / 255; T = d('tri', np.uint16, 3).astype(int); W = None
        if g('bi'):
            bi = d('bi', np.uint8, 4); bw = d('bw', np.uint8, 4) / 255; n = len(META[name]['rest']); W = np.zeros((len(P), n + 1))
            for j in range(4): np.add.at(W, (np.arange(len(P)), bi[:, j]), bw[:, j])
            W = W[:, 1:] / W.sum(1, keepdims=True)              # xương 0 là root
        _mesh[name] = (P, C, T, W)
    return _mesh[name]
def rot(ax, a):
    c, s = math.cos(a), math.sin(a); return np.array({'x': [[1, 0, 0], [0, c, -s], [0, s, c]], 'y': [[c, 0, s], [0, 1, 0], [-s, 0, c]], 'z': [[c, -s, 0], [s, c, 0], [0, 0, 1]]}[ax])
def look(d, up=(0, 1, 0)):
    d = np.array(d, float); d /= max(np.linalg.norm(d), 1e-9); r = np.cross(d, up)
    if np.linalg.norm(r) < 1e-4: r = np.array([1.0, 0, 0])
    r /= np.linalg.norm(r); return np.column_stack([r, np.cross(r, d), -d])
def verts(p, cam):
    """-> đỉnh thế giới, tam giác, màu, alpha"""
    if p[0] == 'p':
        _, slot, name, mode, x, y, z, a, b, c, sx, sy, sz, tr, r, g, bl = p; P, C, T, _ = mesh_of(name); pos = np.array([x, y, z], float)
        if mode == 0: M = rot('x', a) @ rot('z', b) @ rot('y', c)
        elif mode == 1: d = cam - pos; d /= np.linalg.norm(d); pos = pos - d * a; M = look(d) @ rot('z', b)
        else: M = look((a, b, c))
        V = ((P + META[name]['center']) * (sx, sy, sz)) @ M.T + pos
    else:
        _, slot, name, size, tr, r, g, bl, bones = p; P, C, T, W = mesh_of(name); n = W.shape[1]; Bn = np.array(bones, float).reshape(-1, 12); assert len(Bn) == n, name
        V = np.zeros_like(P, float); rest = META[name]['rest']
        for i in range(n):                                     # đúng công thức skinning: Σ w · (R·s(v − nghỉ) + vị trí)
            w = W[:, i]; k = w > 0; V[k] += w[k, None] * ((P[k] - rest[i]) * size @ Bn[i, 3:].reshape(3, 3).T + Bn[i, :3])
    return V, T, C * np.array([r, g, bl]), 1 - tr
def env(glow, ground=True):
    """trời chạng vạng + núi đá vôi Hạ Long + đất; trục Roblox"""
    TR = []; CO = []; rng = np.random.default_rng(4)
    def add(V, F, C):
        V = np.array(V, float); V = np.column_stack([-V[:, 0], V[:, 2], V[:, 1]])
        for f, c in zip(F, C):
            for i in range(1, len(f) - 1): TR.append((V[f[0]], V[f[i]], V[f[i+1]])); TR.append((V[f[0]], V[f[i+1]], V[f[i]])); CO.extend([c, c])
    if ground:
        A, B = hexc('#2A5A58'), hexc('#D9773F'); V = []; F = []; C = []; RI = [0, 14, 20, 27, 35, 45, 58, 75, 100, 150, 260, 600]; n = 72
        for r in RI:
            for i in range(n): j = 0 if r in (0, 600) else rng.uniform(-.06, .06) * r; a = 2 * math.pi * i / n; V.append(((r + j) * math.cos(a), (r + j) * math.sin(a), 0))
        for k in range(len(RI) - 1):
            q = max(0, 1 - max(0, RI[k] - 14) / 62) ** 1.8 * glow; far = min(1, max(0, (RI[k] - 90) / 350))
            for i in range(n): F.append((k*n+i, (k+1)*n+i, (k+1)*n+(i+1) % n, k*n+(i+1) % n)); C.append((A * (1 - q) + B * q) * (1 - far) + hexc('#4C7F8E') * far)
        add(V, F, C)
    def karst(cx, cy, h, w, c1, c2, seed):
        r = np.random.default_rng(seed); V = []; F = []; C = []; n = 11; lv = [(0, 1.0), (.25, .95), (.5, .86), (.74, .66), (.9, .38), (1, .04)]
        for z, k in lv:
            for i in range(n): a = 2*math.pi*i/n; q = w * k * r.uniform(.82, 1.15); V.append((cx + q * math.cos(a), cy + q * math.sin(a), h * z * r.uniform(.96, 1.04)))
        for j in range(len(lv) - 1):
            for i in range(n): a = 2*math.pi*(i+.5)/n; F.append((j*n+i, j*n+(i+1) % n, (j+1)*n+(i+1) % n, (j+1)*n+i)); C.append(c1 if math.cos(a - 1.2 * (1 if cx < 0 else -1) + r.uniform(-.4, .4)) > 0 else c2)
        add(V, F, C)
    for x, y, h, w, l in ((-120, 210, 78, 24, 0), (-172, 250, 116, 32, 1), (-72, 280, 58, 26, 1), (112, 190, 92, 25, 0), (66, 300, 70, 30, 1), (180, 260, 128, 36, 1), (232, 220, 62, 30, 0), (-240, 230, 84, 34, 0), (12, 340, 46, 30, 1)):
        karst(x, -y, h, w, hexc('#2F6B7E') if l == 0 else hexc('#4A8794'), hexc('#234F66') if l == 0 else hexc('#3B7285'), int(x + 500))
    return np.array(TR), np.array(CO, np.float32)
_env = {}
def sky(W, H, pitch, f):
    y = (H / 2 - np.arange(H) - .5) / f; e = np.sin(np.arctan(y) + pitch); st = [(0, '#F2B48A'), (.10, '#C98A86'), (.22, '#5F7F96'), (.42, '#274F6B'), (.75, '#12283F')]
    return np.repeat(np.column_stack([np.interp(e, [s[0] for s in st], [hexc(s[1])[k] for s in st]) for k in range(3)])[:, None, :], W, 1).astype(np.float32)
TRIS = 0
def draw(poses, cam, tgt, fov, size, glow=0., bloom=.5, ss=2, off=(0, 0, 0), extra=None):
    """một khung hình -> ảnh PIL"""
    global TRIS
    cam, tgt = np.array(cam, float), np.array(tgt, float); W, H = size[0] * ss, size[1] * ss; f = H / 2 / math.tan(math.radians(fov) / 2); M = look(tgt - cam)
    im = sky(W, H, math.asin(np.clip(-M[1, 2], -1, 1)), f).copy(); zb = np.zeros((H, W), np.float32); g = round(glow, 2)
    if g not in _env: _env[g] = env(g)
    batches = [(*_env[g], np.ones(len(_env[g][0]), np.float32))]; TRIS = 0; T_ = []; C_ = []; A_ = []
    for p in list(poses or []) + (extra or []):   # khung trống trong JSON là {}
        V, T, C, al = verts(p, cam) if isinstance(p, list) else p
        T_.append(V[T]); C_.append(C[T[:, 0]]); A_.append(np.full(len(T), al, np.float32)); TRIS += len(T)
    if T_:
        T_ = np.concatenate(T_) + np.array(off); C_ = np.concatenate(C_); A_ = np.concatenate(A_); o = np.argsort(-A_, kind='stable'); batches.append((T_[o], C_[o], A_[o]))
    for T, C, A in batches:
        v = (T.reshape(-1, 3) - cam) @ M; v[:, 2] *= -1; v = np.ascontiguousarray(v, np.float32); C = np.ascontiguousarray(C, np.float32); A = np.ascontiguousarray(A, np.float32)
        LIB.raster(len(T), fp(v), fp(C), fp(A), W, H, ctypes.c_float(f), fp(zb), fp(im))
    a = im.reshape(size[1], ss, size[0], ss, 3).mean((1, 3))
    if bloom:                                                  # mô phỏng Lighting.Bloom nhẹ
        lum = a.max(2, keepdims=True); br = a * np.clip((lum - .78) / .22, 0, 1) * np.clip((a[..., :1] - .7) / .3, 0, 1); gi = Image.fromarray((np.clip(br, 0, 1) * 255).astype(np.uint8)); k = size[1] / 1080; bl = lambda r: np.asarray(gi.filter(ImageFilter.GaussianBlur(r * k)), np.float32) / 255
        a = 1 - (1 - a) * (1 - np.clip(bloom * (.30 * bl(10) + .55 * bl(46)) * np.array([1, .72, .45]), 0, 1))
    return Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))
def dump(jobs):
    i, o = TMP + f'/j{os.getpid()}.json', TMP + f'/o{os.getpid()}.json'; json.dump(jobs, open(i, 'w')); subprocess.run([ROOT + '/tools/lune', 'run', HERE + '/dump.luau', i, o], check=True); r = json.load(open(o)); os.remove(i); os.remove(o); return r
FROM = [dict(x=-19, y=5, z=17), dict(x=20, y=5, z=15)]; CAM, TGT, FOV = (0, 8, 74), (0, 20.5, 0), 44
def tornado(ts, cam=CAM, quality='High', seed=2.0, reduced=False): return dict(kind='tornado', times=list(ts), quality=quality, reduced=reduced, **{'from': FROM}, view=math.atan2(-cam[2], cam[0]), seed=seed)
def breath(e, ts, quality='High', wave=0.0, stop=None): return dict(kind='breath', element=e, times=list(ts), quality=quality, reduced=False, seed=1.3, wave=wave, m=dict(x=-12, y=4, z=0), d=dict(x=12, y=5, z=-3), **({'stop': stop} if stop else {}))
def glow_at(t): return 0 if t < .3 else min(1, (t - .3) * 6) * (1 if t < 2.5 else max(.12, 1 - (t - 2.5)))
def sheet(ims, labels, cols, out):
    W, H = ims[0].size; g = 4; rows = -(-len(ims) // cols); S = Image.new('RGB', (cols * (W + g) + g, rows * (H + g) + g), (15, 25, 32)); f = ImageFont.truetype('/usr/share/fonts/truetype/google-fonts/ofl/opensans/OpenSans[wdth,wght].ttf', max(12, W // 20)); d = ImageDraw.Draw(S)
    for i, (im, lb) in enumerate(zip(ims, labels)): x, y = g + (i % cols) * (W + g), g + (i // cols) * (H + g); S.paste(im, (x, y)); d.text((x + W * .03, y + W * .02), lb, font=f, fill='white', stroke_width=2, stroke_fill=(15, 25, 32))
    S.save(out)
def video(frames, out, fps, size):
    p = subprocess.Popen(['ffmpeg', '-y', '-loglevel', 'error', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', f'{size[0]}x{size[1]}', '-r', str(fps), '-i', '-', '-c:v', 'libx264', '-crf', '19', '-preset', 'medium', '-pix_fmt', 'yuv420p', '-movflags', '+faststart', out], stdin=subprocess.PIPE)
    for im in frames: p.stdin.write(im.tobytes())
    p.stdin.close(); assert p.wait() == 0
sec = lambda t: f'{t:.2f} s'.replace('.', ',')
BCAM, BTGT, BFOV = (0, 9, 30), (0, 4.5, 0), 38

if __name__ == '__main__':
    ap = argparse.ArgumentParser(); ap.add_argument('shot'); ap.add_argument('--size', nargs=2, type=int); ap.add_argument('--out'); ap.add_argument('--quality', default='High'); ap.add_argument('--times'); ap.add_argument('--seed', type=float, default=2.0); ap.add_argument('--ss', type=int, default=2)
    ap.add_argument('--cam', default='-9,5,47'); ap.add_argument('--ty', type=float, default=21.3); ap.add_argument('--fov', type=float, default=60); ap.add_argument('--t0', type=float, default=.6); ap.add_argument('--fps', type=float, default=24); ap.add_argument('--n', type=int, default=24); ap.add_argument('--cols', type=int, default=8); ap.add_argument('--element', default='Fire'); ap.add_argument('--wave', type=float, default=1.0); ap.add_argument('--stop', type=float); a = ap.parse_args()
    if a.shot in ('sheet', 'strip'):
        ts = [a.t0 + i / a.fps for i in range(a.n)] if a.shot == 'strip' else [float(x) for x in a.times.split(',')] if a.times else [.2, .34, .4, .8, 1.5, 2.2, 3.0]; sz = a.size or ((300, 300) if a.shot == 'strip' else (640, 640)); P = dump([tornado(ts, CAM, a.quality, a.seed)])[0]
        ims = []; tr = []
        for t, p in zip(ts, P): ims.append(draw(p, CAM, TGT, FOV, sz, glow_at(t), ss=a.ss)); tr.append(TRIS)
        lb = [sec(t) for t in ts]
        if a.shot == 'sheet' and not a.times:
            c = (0, 46, 30); ims.append(draw([p for p in dump([tornado([.56], c)])[0][0] if p[1] in ('star', 'birds', 'teeth')], c, (0, 0, 1), 50, sz, .9, .25, a.ss)); lb.append('Vòng xung kích mặt trống đồng')
        sheet(ims, lb, a.cols if a.shot == 'strip' else 4, a.out or TMP + '/sheet.png'); print('tris', max(tr), tr)
    elif a.shot == 'hero':
        cam = tuple(float(v) for v in a.cam.split(',')); t = float(a.times or 1.36); draw(dump([tornado([t], cam, a.quality, a.seed)])[0][0], cam, (0, a.ty, 0), a.fov, a.size or (1920, 1080), 1, .6, 3).save(a.out or TMP + '/hero.png'); print(TRIS)
    elif a.shot == 'breath':
        ts = [a.t0 + i / a.fps for i in range(a.n)]; sz = a.size or (480, 270); ims = [draw(p, BCAM, BTGT, BFOV, sz, .15, .3, a.ss) for p in dump([breath(a.element, ts, a.quality, a.wave, a.stop)])[0]]; sheet(ims, [sec(t) for t in ts], a.cols if a.cols != 8 else 4, a.out or TMP + '/breath.png'); print('tris', TRIS)
    elif a.shot == 'clip':
        sz = tuple(a.size or (960, 720)); n = int(4.4 * 30); ts = [max(0.001, i / 30 - .15) for i in range(n)]; cams = [(18 * math.sin(.35 * t - .6), 9 + 1.2 * t, 74 - 4 * t) for t in ts]; J = dump([tornado(ts, (0, 9, 72), a.quality, a.seed)])[0]
        video((draw(p if t < 4 else [], c, (0, 21.5, 0), 47, sz, glow_at(t), .5, a.ss) for t, p, c in zip(ts, J, cams)), a.out or ROOT + '/renders/loc-lua-chuyen-dong.mp4', 30, sz)
    elif a.shot == 'clip-breath':                              # 4 nguyên tố, miệng lắc lư để thấy dòng hơi uốn theo
        w, h = tuple(a.size or (960, 720)); sz = (w // 2, h // 2); n = int(4 * 30); ts = [(i + 1) / 30 for i in range(n)]; E = ('Fire', 'Wind', 'Ice', 'Storm'); J = dump([breath(e, ts, a.quality, a.wave, 3.1) for e in E])
        def gen():
            for i in range(n):
                S = Image.new('RGB', (w, h))
                for k in range(4): S.paste(draw(J[k][i], (0, 7.5, 27), (0, 4.5, 0), 40, sz, .15, .3, a.ss), (k % 2 * sz[0], k // 2 * sz[1]))
                yield S
        video(gen(), a.out or ROOT + '/renders/hoi-tho-chuyen-dong.mp4', 30, (w, h))
