"""Dựng và xuất mesh boss. Chạy trong Blender:
  blender -b --python art/boss/build_boss.py -- moc|root|stump|thorn|all   (ghi src/shared/MeshData/Boss*.luau)
  thêm `--look` để chỉ dựng và in số tam giác, không ghi file."""
import sys, os
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.abspath(os.path.join(HERE, '../..'))
sys.path[:0] = [HERE, os.path.join(ROOT, 'art/lib')]
import numpy as np
import meshpack
import boss_geo as G, boss_moc as M, boss_small as Sm

BUDGET = dict(BossMocTinh=(15000, 7000), BossRoot=(1500, 800), BossStump=(3000, 1500), BossThorn=(400, 250))
def to_roblox(P): return np.stack([-P[..., 0], P[..., 2], P[..., 1]], -1)

def pack_geo(g, skin=True):
    V, F, N, K, B, W, O = g.out(); nl = len(F)*3; P = to_roblox(V[F].reshape(-1, 3)).astype(np.float32); Nn = to_roblox(N.reshape(-1, 3)).astype(np.float32)
    Kc = np.concatenate([np.repeat(K, 3, 0), np.ones((nl, 1))], 1).astype(np.float32); return meshpack._pack(P, Nn, Kc, np.zeros((nl, 2), np.float32), B[F].reshape(-1, 4), W[F].reshape(-1, 4), np.arange(nl), False, skin)
def pack_hull(h, skin=True):
    V, F, N, _, B, W, O = h.out(); vn = np.zeros_like(V); np.add.at(vn, F.reshape(-1), N.reshape(-1, 3)); vn = G.unit(vn); X = V+vn*O[:, None]; F2 = F[:, ::-1]
    nl = len(F2)*3; P = to_roblox(X[F2].reshape(-1, 3)).astype(np.float32); Nn = to_roblox((-vn)[F2].reshape(-1, 3)).astype(np.float32)
    Kc = np.concatenate([np.tile(G.INK, (nl, 1)), np.ones((nl, 1))], 1).astype(np.float32); return meshpack._pack(P, Nn, Kc, np.zeros((nl, 2), np.float32), B[F2].reshape(-1, 4), W[F2].reshape(-1, 4), np.arange(nl), False, skin)

def write(name, bones, layers, look=False, skin=True):
    """layers: {tên: (geo, hull?)}; mesh có viền thì truyền cặp (mesh, hull)"""
    parts = []; info = {}
    for key, g in layers.items():
        text, nv, nt = (pack_hull if key == 'outline' else pack_geo)(g, skin); parts.append(f'{key}={text}'); info[key] = (nv, nt)
    idx = {b[0]: i for i, b in enumerate(bones)}; rows = []
    for n, p, h in bones:
        x, y, z = to_roblox(np.asarray(h, float)); rows.append(f'{{name="{n}",parent={idx[p]+1 if p else 0},pos={{{x:.5f},{y:.5f},{z:.5f}}}}}')
    if skin: parts.append('bones={'+','.join(rows)+'}')
    lim = BUDGET[name]; ok = info['mesh'][1] <= lim[0] and info.get('outline', (0, 0))[1] <= lim[1]
    path = os.path.join(ROOT, 'src/shared/MeshData', name+'.luau')
    if not look:
        open(path, 'w', encoding='utf8').write('-- Tự sinh bởi art/boss/build_boss.py, đừng sửa tay\nreturn {'+',\n'.join(parts)+'}\n')
    print(f'{name}: '+', '.join(f'{k} {v[1]} tam giác/{v[0]} đỉnh' for k, v in info.items())+f', {len(bones)} xương, '+('đạt ngân sách' if ok else 'QUÁ NGÂN SÁCH')+('' if look else f', {os.path.getsize(path)//1024} KB'))
    return ok

def make(mod, layer='mesh', hull=False, lod=.5):
    g = G.Geo(mod.bones(), hull, lod); mod.build(g, layer); return g

def build_all(which, look=False):
    ok = True
    if which in ('moc', 'all'):
        b = M.bones(); mesh, hull = make(M), make(M, hull=True)
        ok &= write('BossMocTinh', b, dict(mesh=mesh, outline=hull, dark=make(M, 'dark'), bloom=make(M, 'bloom')), look)
    for key, mod, name in (('root', Sm.Root, 'BossRoot'), ('stump', Sm.Stump, 'BossStump'), ('thorn', Sm.Thorn, 'BossThorn')):
        if which in (key, 'all'):
            layers = dict(mesh=make(mod)); layers['outline'] = make(mod, hull=True, lod=.5); ok &= write(name, mod.bones(), layers, look, key != 'thorn')
    return ok

if __name__ == '__main__':
    a = sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else ['all']
    if not build_all(a[0], '--look' in a): sys.exit(1)
