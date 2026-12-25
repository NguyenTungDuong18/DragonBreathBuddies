"""Nặn, nướng ảnh và xuất mesh boss. Chạy trong Blender:
  blender -b --python art/boss/build_boss.py -- High|Medium|Light|Potato|root|stump|thorn ... [--nhap thư-mục]   (ghi src/shared/MeshData/Boss*.luau)
  --nhap: lưu thêm bản nháp <tên>.pkl cho render_boss.py xem, khỏi nặn lại
Mỗi file: bones = cả bộ xương; layers[tên] = { mesh = lưới, bones = phần xương lớp đó cần, skin = ảnh nướng (MobSkin.luau) }.
Màu đỉnh vẫn là màu thật để máy không dựng được ảnh thì vẫn đẹp; có ảnh thì MobSkin.white thay bằng trắng."""
import sys, os, base64, time, pickle
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.abspath(os.path.join(HERE, '../..')); sys.path[:0] = [HERE, os.path.join(ROOT, 'art/lib')]
import numpy as np, zstandard, meshpack
import boss_moc as M, boss_small as Sm, skin as K

SIZE = dict(High=dict(mesh=768, limbs=768, crown=512), Medium=dict(mesh=384, limbs=384, crown=256))
def rbx(P): return np.stack([-P[..., 0], P[..., 2], P[..., 1]], -1).astype(np.float32)

DRAFT = {}
def layer(g, bones, size=0, field=None):
    """một lớp -> chuỗi Luau; bỏ xương không dính tới lớp này (giữ xương cha)"""
    V, F, N, C, W = (np.concatenate(x) for x in (g.V, g.F, g.N, g.C, g.W)); UV = np.zeros((len(F), 3, 2)); extra = ''; B = None
    if size:
        UV, B = K.bake_skin(g, size, field); z = zstandard.ZstdCompressor(level=19).compress(K.skin_bytes(B)); extra = f',skin={{size={size},data="{base64.b64encode(z).decode()}"}}'
    DRAFT['last'] = (V, F, N, C, W, UV, B); names = [b[0] for b in bones]; use = set(np.nonzero(W.max(0) > 0)[0]); skinned = len(names) > 1
    for i in sorted(use, reverse=True):
        while bones[i][1]: i = names.index(bones[i][1]); use.add(i)
    keep = sorted(use); o = np.argsort(-W[:, keep], 1)[:, :4]; w = np.take_along_axis(W[:, keep], o, 1); w = w/w.sum(1, keepdims=True); o, w = [np.pad(a, ((0, 0), (0, 4-a.shape[1]))) for a in (o, w)]
    f = F.reshape(-1); uv = np.stack([UV[..., 0], 1-UV[..., 1]], -1).reshape(-1, 2); t, nv, nt = meshpack._pack(rbx(V[f]), rbx(N.reshape(-1, 3)), np.c_[C.reshape(-1, 3), np.ones(len(f))].astype(np.float32), uv.astype(np.float32), o[f].astype(np.uint8), w[f].astype(np.float32), np.arange(len(f)), bool(size), skinned)
    return f'{{mesh={t}'+(f',bones={rig(bones, keep)}' if skinned else '')+extra+'}', nt
def rig(bones, keep):
    names = [bones[i][0] for i in keep]; row = lambda b: '{name="%s",parent=%d,pos={%.4f,%.4f,%.4f}}' % (b[0], names.index(b[1])+1 if b[1] else 0, *rbx(np.array(b[2], float))); return '{'+','.join(row(bones[i]) for i in keep)+'}'
def write(name, bones, layers, sizes={}, field=None):
    out = []; info = []; draft = {}
    for k, g in layers.items(): t, n = layer(g, bones, sizes.get(k, 0), field); out.append(f'{k}={t}'); info.append(f'{k} {n}'); draft[k] = DRAFT['last']
    path = os.path.join(ROOT, 'src/shared/MeshData', name+'.luau'); open(path, 'w', encoding='utf8', newline='\n').write('-- Tự sinh bởi art/boss/build_boss.py, đừng sửa tay\nreturn {bones='+rig(bones, range(len(bones)))+',\nlayers={'+',\n'.join(out)+'}}\n'); print(f'{name}: '+', '.join(info)+f', {os.path.getsize(path)//1024} KB', flush=True)
    if DRAFT.get('dir'): pickle.dump((bones, draft), open(os.path.join(DRAFT['dir'], name+'.pkl'), 'wb'))
def main(which):
    t = time.time()
    if '--nhap' in which: DRAFT['dir'] = which[which.index('--nhap')+1]; lv = [x for x in ('High', 'Medium', 'Light', 'Potato') if x in which]
    if lv:
        B = M.Boss()
        for x in lv: write('BossMocTinh'+x, B.b, B.layers(x), SIZE.get(x, {}), B.field)
    for key, cls, name in (('root', Sm.Root, 'BossRoot'), ('stump', Sm.Stump, 'BossStump'), ('thorn', Sm.Thorn, 'BossThorn')):
        if key in which:
            c = cls(); write(name, c.b, c.layers(0), dict(mesh=dict(root=192, stump=384).get(key, 0)), c.field)
            if key != 'thorn': write(name+'Light', c.b, c.layers(1))
    print('xong', round(time.time()-t))
if __name__ == '__main__': main(sys.argv[sys.argv.index('--')+1:])
