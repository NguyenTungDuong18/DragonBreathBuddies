"""Dựng hình duyệt hào quang / tiến hóa / lên rồng / trứng từ kết quả THẬT của module (chạy trong Roblox giả bằng aura_dump.luau).
KHÔNG phải ảnh Roblox. Hạt nhỏ là mô phỏng gần đúng theo thông số emitter. Rồng: mesh thật nếu có DragonAdult*, không thì bản phác thảo.
  aura --element Fire --script idle --t 2 [--cam x,y,z] | review | clip | moment ... (xem cuối tệp)"""
import sys, os, json, math, subprocess, argparse
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
def _load_preview():
    """Linux có gcc: dùng preview.py gốc. Máy khác (Windows): nạp preview.py đã vá để tô bằng numba (aura_raster.py), có alpha theo đỉnh"""
    import shutil, types, tempfile
    if os.name != 'nt' and shutil.which('gcc'):
        import preview
        return preview
    here = os.path.dirname(os.path.abspath(__file__)); src = open(os.path.join(here, 'preview.py'), encoding='utf-8').read()
    src = src.replace("TMP = '/tmp/vfxprev'", "TMP = %r" % os.path.join(tempfile.gettempdir(), 'vfxprev').replace('\\', '/'))
    a, b = src.index("so = TMP + '/raster.so'"), src.index("hexc = lambda")
    src = src[:a] + "import aura_raster\nVA = {}\nLIB = None\nfp = None\n" + src[b:]
    src = src.replace("C = d('col', np.uint8, 4)[:, :3] / 255;", "C = d('col', np.uint8, 4)[:, :3] / 255; VA[name] = d('col', np.uint8, 4)[:, 3] / 255;")
    src = src.replace("return V, T, C * np.array([r, g, bl]), 1 - tr", "return V, T, C * np.array([r, g, bl]), (1 - tr) * (VA[name][T].mean(1) if name in VA else 1)")
    src = src.replace("A_.append(np.full(len(T), al, np.float32))", "A_.append(np.broadcast_to(np.asarray(al, np.float32), (len(T),)))")
    src = src.replace("LIB.raster(len(T), fp(v), fp(C), fp(A), W, H, ctypes.c_float(f), fp(zb), fp(im))", "aura_raster.raster(v, C, A, W, H, np.float32(f), zb, im)")
    src = src.replace("'/usr/share/fonts/truetype/google-fonts/ofl/opensans/OpenSans[wdth,wght].ttf'", "'C:/Windows/Fonts/segoeui.ttf'")
    src = src.replace("ROOT + '/tools/lune'", "ROOT + '/tools/lune.exe'")
    mod = types.ModuleType('preview'); mod.__file__ = os.path.join(here, 'preview.py'); sys.modules['preview'] = mod
    exec(compile(src, 'preview.py', 'exec'), mod.__dict__)
    return mod
P = _load_preview()
from preview import META, mesh_of, draw, sheet, video, ROOT, HERE, TMP
from PIL import Image
CF = lambda c: (np.array(c[:3]), np.array(c[3:12]).reshape(3, 3))
def part_verts(p):
    name, size, cf, tr, col, bones = p; V, C, T, W = mesh_of(name); m = META[name]; pos, R = CF(cf); k = np.array(size) / m['size']
    if W is None: X = V * k                                        # mesh xuất ra đã cân tâm
    else:
        B = np.array(bones, float).reshape(-1, 12); X = np.zeros_like(V, float); s = k[0]
        for i, r in enumerate(m['rest']):
            w = W[:, i]; q = w > 0; X[q] += w[q, None] * ((V[q] - r) * s @ B[i, 3:].reshape(3, 3).T + r + B[i, :3])
    return X @ R.T + pos, T, np.clip(C * np.array(col) / .6, 0, 1.2), (1 - tr) * (P.VA[name][T].mean(1) if name in getattr(P, 'VA', {}) else 1)   # chia NEON_DIM: Neon trong game sáng bù lại; alpha theo đỉnh nếu có
_st = {}
def frames_of(Q):
    F = -np.gradient(Q, axis=0); F /= np.linalg.norm(F, axis=1, keepdims=True); R = np.cross(F, [0, 1, 0]); R /= np.linalg.norm(R, axis=1, keepdims=True); return np.stack([R, np.cross(R, F), -F], 2)
def rest_of(el):
    if not os.path.exists(f'{TMP}/standin_{el}.npz'): return None   # có rồng thật (DragonAdult*) thì không cần bản phác thảo
    if el not in _st: _st[el] = dict(np.load(f'{TMP}/standin_{el}.npz'))
    d = _st[el]; return [[float(u), float(q[1]), float(q[2]), float(q[0])] for u, q in zip(d['UQ'][::4], d['Q'][::4])]
_rd = {}
def real(el, fr):
    if el not in _rd:
        import re, base64; s = open(f'{ROOT}/src/shared/MeshData/DragonAdult{el}.luau').read(); names = re.findall(r'name="(\w+)",parent', s); L = []
        for q in ('mesh=', 'outline='):
            if q not in s: continue
            b = s[s.index(q):]; g = lambda k, t, w: np.frombuffer(base64.b64decode(re.search(k + r'="([^"]*)"', b)[1]), t).reshape(-1, w)
            L.append((g('pos', np.int16, 3) * float(re.search(r'scale=([\d.e-]+)', b)[1]), g('col', np.uint8, 4)[:, :3] / 255, g('tri', np.uint16, 3).astype(int), g('bi', np.uint8, 4).astype(int), g('bw', np.uint8, 4) / 255))
        n = np.cumsum([0] + [len(l[0]) for l in L]); _rd[el] = names, *[np.concatenate([l[i] + (n[k] if i == 2 else 0) for k, l in enumerate(L)]) for i in range(5)]
    names, V, C, T, BI, BW = _rd[el]; M = np.array([fr['skin'][x] for x in names]); W = BW / np.maximum(BW.sum(1, keepdims=True), 1e-6); O = np.zeros_like(V)
    for j in range(4): m = M[BI[:, j]]; O += W[:, j:j+1] * (np.einsum('nij,nj->ni', m[:, 3:].reshape(-1, 3, 3), V) + m[:, :3])
    return O, T, C, 1.0
def dragon(el, fr, shade=None):
    rest_of(el); d = _st[el]
    if 'L' not in d:
        R0 = frames_of(d['Q']); i = np.clip(np.searchsorted(d['UQ'], d['U']), 0, 120); L = np.einsum('nji,nj->ni', R0[i], d['V'] - d['Q'][i]); h = (d['U'] < .06) & (d['V'][:, 1] > 7.6); L[h] = d['V'][h] - d['Q'][0]; d['L'], d['h'] = L, h
    S = np.array(fr['spine']).reshape(41, 12); x = np.clip(d['U'], 0, 1) * 40; i = np.minimum(39, x.astype(int)); f = (x - i)[:, None]; G = S[i] * (1 - f) + S[i+1] * f; Rr = CF(fr['root'])[1]
    V = G[:, :3] + np.einsum('nij,nj->ni', G[:, 3:].reshape(-1, 3, 3), d['L']); h = d['h']; V[h] = S[0, :3] + d['L'][h] @ Rr.T; return V, d['F'], d['C'], 1.0, True
def dust_verts(D, t, cam):
    out = []
    for e in D:
        n = int(min(220, e['rate'] * e['life'] * .85 + e.get('emitted', 0)))
        if n < 1: continue
        r = np.random.default_rng(abs(hash(e['id'])) % 9999); ph = (r.random(n) + t / e['life']) % 1; cyc = np.floor(r.random(n) * 1 + t / e['life']); pos, R = CF(e['cf']); b = (r.random((n, 3)) - .5) * e['size']
        v = r.normal(size=(n, 3)); v /= np.linalg.norm(v, axis=1, keepdims=True); a = ph * e['life']; X = pos + b @ R.T + v * (e['speed'] * .7 * a)[:, None]; X[:, 1] += .5 * e['rise'] * a * a; s = e['big'] * .42 * np.sin(np.pi * ph) ** .5
        d = cam - X; d /= np.linalg.norm(d, axis=1, keepdims=True); rt = np.cross([0, 1, 0], d); rt /= np.linalg.norm(rt, axis=1, keepdims=True); up = np.cross(d, rt); q = np.stack([X + rt * s[:, None] * .6, X + up * s[:, None], X - rt * s[:, None] * .6, X - up * s[:, None]], 1).reshape(-1, 3)
        k = np.arange(n)[:, None] * 4; T = np.concatenate([k + [0, 1, 2], k + [0, 2, 3]]); out.append((q, T, np.tile(np.clip(np.array(e['color']) * 1.05, 0, 1), (len(q), 1)), .95 if e['big'] < 1 else .14))   # hạt lớn = khói mờ (Transparency ~0,86), không phải hình đặc
    return out
def tri_dragon(el, fr):
    if fr.get('skin'): return real(el, fr)
    V, F, C, al, _ = dragon(el, fr); return V, F, C, al
class FaceCol(list): pass
YOUTH = .38
def shot(el, fr, size, off=None, cam=None, tgt=None, fov=50, glow=.0, bloom=.35, ss=2, beast=True, small=False):
    c = np.array(cam if cam is not None else CF(fr['cam'])[0], float); g = np.array(tgt if tgt is not None else CF(fr['cam'])[0] - CF(fr['cam'])[1][:, 2] * 30, float)
    ps = [part_verts(p) for p in fr['parts'] or []] + dust_verts(fr['dust'] or [], fr['t'], c)
    if beast and 'spine' in fr:
        V, F, C, al = tri_dragon(el, fr); r0 = np.array(fr['root'][:3]); V = r0 + (V - r0) * YOUTH if small else V; k = F.reshape(-1); ps.insert(0, (V, F, C, al) if fr.get('skin') else (V[k], np.arange(len(k)).reshape(-1, 3), np.repeat(C, 3, 0), al))
    o = -np.array(CF(fr['root'])[0]) * [1, 0, 1] if 'root' in fr else np.zeros(3)      # phông đứng yên theo rồng
    ps = [(V + o, T, C, a) for V, T, C, a in ps]; return draw([], c + o, g + o, fov, size, glow, bloom, ss, extra=ps)
def run(jobs):
    i, o = f'{TMP}/aj{os.getpid()}.json', f'{TMP}/ao{os.getpid()}.json'; json.dump(jobs, open(i, 'w')); r = subprocess.run([ROOT + ('/tools/lune.exe' if os.name == 'nt' else '/tools/lune'), 'run', HERE + '/aura_dump.luau', i, o], capture_output=True, text=True)
    if r.stdout.strip() or r.returncode: print(r.stdout[-1500:], r.stderr[-1500:])
    d = json.load(open(o)); os.remove(i); os.remove(o); return d
def aura(el, script='idle', seconds=.05, fps=20, warm=3., cam=(-34, 9, -20), **k): return dict(kind='aura', element=el, script=script, seconds=seconds, fps=fps, warm=warm, cam=cam, rest=rest_of(el), real=True, **k)
EL, VI = ('Fire', 'Wind', 'Ice', 'Storm'), dict(Fire='Lửa', Wind='Gió', Ice='Băng', Storm='Sét'); OUTN = dict(Fire='lua', Wind='gio', Ice='bang', Storm='set')
if __name__ == '__main__':
    ap = argparse.ArgumentParser(); ap.add_argument('shot'); ap.add_argument('--element', default='Fire'); ap.add_argument('--script', default='idle'); ap.add_argument('--warm', type=float, default=3.); ap.add_argument('--cam', default='-34,9,-20'); ap.add_argument('--size', nargs=2, type=int); ap.add_argument('--out'); ap.add_argument('--quality', default='High'); ap.add_argument('--rarity'); ap.add_argument('--ss', type=int, default=2); a = ap.parse_args(); cam = tuple(map(float, a.cam.split(',')))
    if a.shot == 'four':
        J = run([aura(e, a.script, warm=a.warm, cam=cam, quality=a.quality, rarity=a.rarity) for e in EL]); ims = [shot(e, j[0], tuple(a.size or (820, 600)), ss=a.ss) for e, j in zip(EL, J)]; [print(e, len(j[0]['parts']), 'mảnh', sum(META[p[0]]['tris'] for p in j[0]['parts'])) for e, j in zip(EL, J)]; sheet(ims, [VI[e] for e in EL], 2, a.out or TMP + '/four.png')
    def moment(call, seconds, fps, el, **k): return dict(kind='moment', call=call, seconds=seconds, fps=fps, element=el, quality=a.quality, **k)
    if a.shot == 'ascend':
        sz = tuple(a.size or (420, 420)); j = run([moment('Ascend', 5.3, 60, a.element, rest=rest_of(a.element), real=True, cam=[-46, 14, -46])])[0]; ts = [.4, 1., 1.6, 2.1, 2.6, 2.95, 3.12, 3.2, 3.35, 3.6, 4.2, 4.8]; fr = [j[int(t * 60) - 1] for t in ts]
        ims = [shot(a.element, f, sz, cam=(-46, 14, -46), tgt=(0, 11, 0), fov=52, small=f['t'] < 3.1, glow=.0) for f in fr]; print('mảnh', max(len(f['parts']) for f in j), 'tam giác', max(sum(META[p[0]]['tris'] for p in f['parts']) for f in j if f['parts'])); sheet(ims, [P.sec(t) for t in ts], 4, a.out or TMP + '/ascend.png')
    if a.shot == 'mount':
        K = [('YouthHop', (0, 4, 16), 1.2), ('YouthSit', (0, 4, 16), 1.2), ('AdultLeap', (0, 9, 32), 4), ('AdultLand', (0, 13, 42), 3), ('AdultRoar', (-26, 6, -4), 0), ('Dismount', (0, 4, 16), 1.2)]; J = run([moment('Mount', 1.0, 60, a.element, what=k, cam=list(c), at=[0, 8, 6] if k == 'AdultRoar' else [0, 0, 0]) for k, c, _ in K]); ims = []; lb = []
        for (k, c, y), j in zip(K, J):
            for t in (.07, .18, .35, .6): ims.append(shot(a.element, j[int(t * 60) - 1], tuple(a.size or (400, 280)), cam=c, tgt=(0, y, 0) if k != 'AdultRoar' else (0, 8, -8), fov=50)); lb.append(f'{k} {P.sec(t)}')
        sheet(ims, lb, 8, a.out or TMP + '/mount.png')
    if a.shot == 'hatch':
        J = run([moment('Crack', .8, 60, 'Fire', rarity='Legendary', step=k, cam=[0, 6, 17]) for k in (1, 2, 3)] + [moment('Burst', 2.4, 60, e, rarity=r, cam=[0, 6, 17]) for e, r in (('Fire', 'Common'), ('Ice', 'Epic'), ('Storm', 'Legendary'), ('Wind', 'Mythic'))] + [moment('Pillar', 6., 60, 'Fire', rarity=r, cam=[0, 9, 62]) for r in ('Legendary', 'Mythic')]); ims = []; lb = []; sz = tuple(a.size or (400, 320))
        for k in range(3): ims.append(shot('Fire', J[k][8], sz, cam=(0, 6, 17), tgt=(0, 2.6, 0), fov=48)); lb.append(f'Nứt {k+1}')
        ims.append(shot('Fire', J[3][32], sz, cam=(0, 6, 17), tgt=(0, 2.6, 0), fov=48)); lb.append('Thường: ánh báo trước')
        for j, n in zip(J[3:7], ('Lửa, Thường', 'Băng, Sử thi', 'Sét, Huyền thoại', 'Gió, Thần thoại')):
            for t in (.45, .7, .85, 1.2): ims.append(shot('Fire', j[int(t * 60)], sz, cam=(0, 6, 17), tgt=(0, 2.6, 0), fov=48)); lb.append(f'{n} {P.sec(t)}')
        for j, n in zip(J[7:], ('Cột Huyền thoại', 'Cột Thần thoại')):
            for t in (.3, 3.): ims.append(shot('Fire', j[int(t * 60)], sz, cam=(0, 9, 62), tgt=(0, 17, 0), fov=52)); lb.append(f'{n} {P.sec(t)}')
        sheet(ims, lb, 4, a.out or TMP + '/hatch.png')
    if a.shot == 'review':                                     # renders/hao-quang-<hệ>.png: 6 ô mỗi hệ
        for e in ([a.element] if a.out else EL):
            V = [('Đứng yên', dict(script='idle')), ('Phun hơi', dict(script='breath', cam=(-29, 8, -17))), ('Bay nhanh', dict(script='fast', cam=(-42, 13, 10))), ('Người cưỡi nhìn từ sau', dict(script='fly', cam=(0, 12, 27))), ('Huyền thoại', dict(script='idle', rarity='Legendary', cam=(-30, 9, -26))), ('Thần thoại', dict(script='breath', rarity='Mythic', cam=(-36, 10, -14)))]
            J = run([aura(e, **{'warm': 3.4, **k}) for _, k in V]); sheet([shot(e, j[0], (640, 460), ss=3) for j in J], [f'{VI[e]}: {n}' for n, _ in V], 3, a.out or f'{ROOT}/renders/hao-quang-{OUTN[e]}.png')
    if a.shot == 'clip':                                       # bốn hệ, 8 giây: đứng, phun hơi, chạy, bay
        fps = 24; J = run([aura(e, 'show', seconds=8, fps=30, warm=1.5, cam=(-37, 10, -17), rarity='Common') for e in EL]); sz = (448, 336)
        def gen():
            for i in range(len(J[0])):
                S = Image.new('RGB', (896, 672))
                for k, e in enumerate(EL): S.paste(shot(e, J[k][i], sz, ss=2, bloom=.25), (k % 2 * 448, k // 2 * 336))
                yield S
        video(gen(), a.out or ROOT + '/renders/hao-quang-chuyen-dong.mp4', 30, (896, 672))
    if a.shot == 'clip-ascend':
        J = run([moment('Ascend', 5.4, 30, e, rest=rest_of(e), real=True, cam=[-50, 15, -50]) for e in EL]); sz = (448, 336)
        def gen():
            for i in range(len(J[0])):
                S = Image.new('RGB', (896, 672))
                for k, e in enumerate(EL): S.paste(shot(e, J[k][i], sz, cam=(-46, 14, -46), tgt=(0, 11, 0), fov=52, bloom=.25, small=J[k][i]['t'] < 3.1), (k % 2 * 448, k // 2 * 336))
                yield S
        video(gen(), a.out or ROOT + '/renders/tien-hoa.mp4', 30, (896, 672))
