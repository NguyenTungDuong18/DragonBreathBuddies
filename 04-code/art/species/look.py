"""Vẽ nhanh bằng CPU đúng những gì game sẽ dựng: đọc MeshData, tư thế xương và bảng đổi màu do sim.luau ghi ra.
Ánh sáng: màu đỉnh gần phẳng + một chút sáng mềm, viền = vỏ lộn ngược, mặt sau không vẽ (giống Roblox)."""
import re, os, sys, json, base64, glob, subprocess, numpy as np, numba as nb
from PIL import Image, ImageDraw, ImageFont
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')); MD = ROOT+'/src/shared/MeshData/'; TMP = '/tmp/sp/'; os.makedirs(TMP, exist_ok=True)
FONT = '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'; INK = (74, 82, 100); BG = np.array([.93, .95, .97])
_c = {}
def mesh(name):
    if name in _c: return _c[name]
    s = open(MD+name+'.luau').read(); bp = s.index('\nbones=') if '\nbones=' in s else len(s); r = {}
    for k, t in re.findall(r'(\w+)=(\{scale=[^}]*\})', s):
        g = lambda f: base64.b64decode(re.search(r'\b'+f+r'="([^"]*)"', t).group(1)); sc = float(re.search(r'scale=([\d.e+-]+)', t).group(1))
        m = dict(P=np.frombuffer(g('pos'), np.int16).reshape(-1, 3)*sc, N=np.frombuffer(g('nrm'), np.int8).reshape(-1, 3)/127., C=np.frombuffer(g('col'), np.uint8).reshape(-1, 4), T=np.frombuffer(g('tri'), np.uint16).reshape(-1, 3).astype(np.int64))
        if 'bi="' in t: m['B'] = np.frombuffer(g('bi'), np.uint8).reshape(-1, 4); m['W'] = np.frombuffer(g('bw'), np.uint8).reshape(-1, 4)/255.
        r[k] = m
    r['bones'] = [(a, int(p)-1, np.array(eval('['+q+']'))) for a, p, q in re.findall(r'\{name="(\w+)",parent=(\d+),pos=\{([^}]+)\}', s[bp:])]; _c[name] = r; return r
def write_colors():
    o = {}
    for f in glob.glob(MD+'*.luau'):
        n = os.path.basename(f)[:-5]
        if not n.startswith(('Dragon', 'Egg', 'Orn')): continue
        m = mesh(n); o[n] = {k: ['%02x%02x%02x' % tuple(c) for c in np.unique(m[k]['C'][:, :3], axis=0)] for k in m if k != 'bones'}
    json.dump(o, open(TMP+'colors.json', 'w'))
def simulate(jobs):
    write_colors(); json.dump(jobs, open(TMP+'jobs.json', 'w')); r = subprocess.run([ROOT+'/tools/lune', 'run', 'art/species/sim.luau', TMP+'jobs.json', TMP+'out.json'], cwd=ROOT, capture_output=True, text=True)
    if r.stdout.strip() or r.stderr.strip(): print(r.stdout, r.stderr)
    r.check_returncode(); return json.load(open(TMP+'out.json'))
def cfm(c): M = np.eye(4); M[:3, 3] = c[:3]; M[:3, :3] = np.array(c[3:12]).reshape(3, 3); return M
def pose(part, maps):
    m = mesh(part['mesh']); d = m[part['kind']]; s = part['scale']; P, N = d['P']*s, d['N']; A = cfm(part['cf'])
    if 'B' in d and part['bones']:
        G = []; K = []
        for n, p, q in m['bones']:
            q = q*s; L = np.eye(4); L[:3, 3] = q-(m['bones'][p][2]*s if p >= 0 else 0); g = L@cfm(part['bones'][n]); g = G[p]@g if p >= 0 else g; G.append(g); I = np.eye(4); I[:3, 3] = -q; K.append(g@I)
        K = np.array(K); X = np.einsum('ni,nijk->njk', d['W'], K[d['B']]); P = np.einsum('njk,nk->nj', X[:, :3, :3], P)+X[:, :3, 3]; N = np.einsum('njk,nk->nj', X[:, :3, :3], N)
    P = P@A[:3, :3].T+A[:3, 3]; N = N@A[:3, :3].T; N = N/np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9); C = d['C'][:, :3]/255.
    if part['key']:
        mp = maps[part['mesh']+'|'+part['key']]; u, inv = np.unique(d['C'][:, :3], axis=0, return_inverse=True); C = np.array([[int(mp['%02x%02x%02x' % tuple(c)][i:i+2], 16)/255 for i in (0, 2, 4)] for c in u])[inv.reshape(-1)]
    C = C*np.array([int(part['color'][i:i+2], 16)/255 for i in (0, 2, 4)]); return P, N, C, d['T'], part['alpha'], part['neon']
@nb.njit(fastmath=True, cache=True)
def _ras(S, Z, C, T, zb, im, a, tw):
    H, W = zb.shape
    for f in range(len(T)):
        i, j, k = T[f]; x0, y0, x1, y1, x2, y2 = S[i, 0], S[i, 1], S[j, 0], S[j, 1], S[k, 0], S[k, 1]; ar = (x1-x0)*(y2-y0)-(x2-x0)*(y1-y0)
        if ar >= -1e-9: continue                          # mặt sau
        if min(Z[i], Z[j], Z[k]) < .05: continue
        ax, bx = max(int(np.floor(min(x0, x1, x2))), 0), min(int(np.ceil(max(x0, x1, x2))), W-1); ay, by = max(int(np.floor(min(y0, y1, y2))), 0), min(int(np.ceil(max(y0, y1, y2))), H-1)
        for y in range(ay, by+1):
            for x in range(ax, bx+1):
                px, py = x+.5, y+.5; w0 = ((x1-px)*(y2-py)-(x2-px)*(y1-py))/ar; w1 = ((x2-px)*(y0-py)-(x0-px)*(y2-py))/ar; w2 = 1-w0-w1
                if w0 < 0 or w1 < 0 or w2 < 0: continue
                iz = w0/Z[i]+w1/Z[j]+w2/Z[k]
                if iz > zb[y, x]:
                    if tw: zb[y, x] = iz
                    for c in range(3): im[y, x, c] = im[y, x, c]*(1-a)+a*(w0*C[i, c]/Z[i]+w1*C[j, c]/Z[j]+w2*C[k, c]/Z[k])/iz
SUN = np.array([-.45, .80, -.40]); SUN /= np.linalg.norm(SUN)
def render(parts, maps, eye, at, fov=22, size=(400, 330), ss=3, bg=BG, shadow=None, soft=.16):
    W, H = size[0]*ss, size[1]*ss; eye, at = np.array(eye, float), np.array(at, float); f = at-eye; f /= np.linalg.norm(f); r = np.cross(f, [0, 1., 0]); r /= np.linalg.norm(r); u = np.cross(r, f); k = H/2/np.tan(np.radians(fov)/2)
    im = np.ones((H, W, 3))*bg; zb = np.zeros((H, W)); pr = lambda P: ((P-eye)@np.stack([r, u, f], 1))
    def put(P, C, T, a=1., tw=True): q = pr(P); z = q[:, 2]; S = np.stack([W/2+q[:, 0]/z*k, H/2-q[:, 1]/z*k], 1); _ras(S, z, C, T, zb, im, a, tw)
    if shadow:
        x, z, rx, rz = shadow; t = np.linspace(0, 2*np.pi, 49)[:-1]; P = np.r_[[[x, -.05, z]], np.c_[x+rx*np.cos(t), 0*t-.05, z+rz*np.sin(t)]]; T = np.array([(0, 1+(i+1) % 48, 1+i) for i in range(48)]); put(P, np.tile(bg*np.array([.905, .915, .932]), (49, 1)), T, 1., False)
    L = sorted([pose(p, maps) for p in parts], key=lambda p: p[4])
    for P, N, C, T, al, neon in L:
        l = np.clip(N@SUN, 0, 1)*1.25+.42; put(P, C if neon else np.clip(C*(1-soft+soft*l[:, None]), 0, 1), T, 1-al, al < .02)
    if any(p[5] and p[4] < .9 for p in L):                # Neon trong Roblox tỏa sáng: vẽ quầng mờ quanh các khối Neon còn thấy
        import cv2; g = np.zeros((H, W, 3)); z2 = zb*1.0005
        for P, N, C, T, al, neon in L:
            if neon and al < .9: q = pr(P); z = q[:, 2]; S = np.stack([W/2+q[:, 0]/z*k, H/2-q[:, 1]/z*k], 1); zz = zb*.9995; _ras(S, z, C/.72*1.05, T, zz, g, 1-al, True)
        im = np.where(g.sum(2, keepdims=True) > .35, np.maximum(im, np.clip(g, 0, 1)), im)
        for r, a in ((.012, .55), (.035, .55), (.08, .35)): b = cv2.GaussianBlur(g, (0, 0), max(H*r, .6)); im = 1-(1-np.clip(im, 0, 1))*(1-np.clip(b*a, 0, 1))
    im = im.reshape(size[1], ss, size[0], ss, 3).mean((1, 3)); return Image.fromarray((np.clip(im, 0, 1)*255+.5).astype(np.uint8))
def view(az, el, dist, at): a, e = np.radians(az), np.radians(el); return np.array(at)+dist*np.array([-np.sin(a)*np.cos(e), np.sin(e), -np.cos(a)*np.cos(e)])   # az 0 = nhìn thẳng mặt, + = thấy sườn trái
def grid(ims, n): w, h = ims[0].size; S = Image.new('RGB', (w*n, h*((len(ims)+n-1)//n)), tuple(int(x*255) for x in BG)); [S.paste(m, (i % n*w, i//n*h)) for i, m in enumerate(ims)]; return S
CAM = dict(Baby=dict(az=36, el=13, dist=14, at=(0, 1.5, .1), fov=17.5), Youth=dict(az=40, el=9, dist=34, at=(0, 3.55, .6), fov=17), Adult=dict(az=52, el=8, dist=80, at=(0, 6.2, 5), fov=19))
EL, RA = ('Fire', 'Ice', 'Storm', 'Wind'), ('Common', 'Rare', 'Epic', 'Legendary', 'Mythic')
def species(stage='Baby', els=EL, ras=RA, size=(400, 330), cam={}, ss=2, **kw):
    o = simulate([dict(stage=stage, element=e, rarity=r, **kw) for e in els for r in ras]); c = {**CAM[stage], **cam}; ims = []
    for p in o['scenes']: ims.append(render(p, o['maps'], view(c['az'], c['el'], c['dist'], c['at']), c['at'], c['fov'], size, ss, shadow={'Baby': (0, .15, 1.15, 1.75), 'Youth': (0, .8, 1.7, 5.2), 'Adult': (0, 6, 4, 16)}[stage]))
    return ims
if __name__ == '__main__':
    st = sys.argv[1]; ims = species(st, size=(380, 320) if st == 'Baby' else (420, 340)); grid(ims, 5).save(TMP+st+'.png')
