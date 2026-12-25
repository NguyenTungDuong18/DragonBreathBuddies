"""Nặn, nướng ảnh và xuất mesh boss. Chạy trong Blender:
  blender -b --python art/boss/build_boss.py -- High|Low|Potato|root|stump|thorn ... [--nhap thư-mục]   (ghi src/shared/MeshData/Boss*.luau)
  --nhap: lưu thêm bản nháp <tên>.pkl cho render_boss.py xem, khỏi nặn lại
Mỗi file: bones = cả bộ xương; layers[tên] = { mesh = lưới nén (BossMesh.luau giải), bones = phần xương lớp đó cần, skin = khóa mẫu da trong src/client/World/Skins }.
Màu đỉnh vẫn là màu thật để chưa có mã ảnh thì vẫn đẹp. Ảnh ở art/boss/tex."""
import sys, os, base64, time, pickle
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.abspath(os.path.join(HERE, '../..')); sys.path[:0] = [HERE]
import numpy as np, zstandard
import boss_moc as M, boss_small as Sm, skin as K

TEX = os.path.join(HERE, 'tex')
SKIN = dict(BossMocTinhHigh=dict(mesh=('BossBody', 0, 0, 1024, 1), limbs=('BossLimbs', 0, 0, 1024, 1), crown=('BossMix', 0, 0, 512, 2)), BossStump=dict(mesh=('BossMix', 0, 512, 512, 1)), BossRoot=dict(mesh=('BossMix', 512, 512, 512, 1)))      # khóa ảnh, góc trên trái, cao, rộng mấy lần cao
def rbx(P): return np.stack([-P[..., 0], P[..., 2], P[..., 1]], -1).astype(np.float32)

DRAFT = {}
def squeeze(pos, nrm, col, uv, bi, bw, tri):
    """xếp đỉnh theo lượt dùng, lấy hiệu, tách byte rồi nén zstd; thứ tự khối phải khớp BossMesh.luau"""
    c = pos[tri].astype(int).mean(1); q = ((c-c.min(0))/np.maximum(np.ptp(c, 0), 1)*1023).astype(int); key = sum(((q[:, a] >> b) & 1) << (3*b+a) for a in range(3) for b in range(10)); tri = tri[np.argsort(key, kind='stable')]
    flat = tri.ravel(); first = np.full(len(pos), 1 << 30); np.minimum.at(first, flat, np.arange(len(flat))); order = np.argsort(first); new = np.empty(len(pos), int); new[order] = np.arange(len(pos)); idx = new[flat]
    top = np.r_[0, np.maximum.accumulate(idx+1)[:-1]]; code = top-idx                    # 0: đỉnh mới; k: lùi k so với đỉnh mới kế tiếp
    diff = lambda a: np.diff(a[order].astype(int), axis=0, prepend=0) & 65535; wide = lambda a: b''.join((a.T >> s & 255).astype(np.uint8).tobytes() for s in (0, 8)); thin = lambda a: (diff(a) & 255).astype(np.uint8).T.tobytes()
    raw = wide(code[:, None])+wide(diff(pos))+thin(nrm)+thin(col)+(wide(diff(uv)) if uv is not None else b'')+(thin(bi)+thin(bw) if bi is not None else b''); return base64.b64encode(zstandard.ZstdCompressor(level=22).compress(raw)).decode()
def layer(g, bones, spot=None, field=None):
    """một lớp -> chuỗi Luau; bỏ xương không dính tới lớp này (giữ xương cha)"""
    V, F, N, C, W = (np.concatenate(x) for x in (g.V, g.F, g.N, g.C, g.W)); UV = np.zeros((len(F), 3, 2)); extra = ''; B = None
    if spot:
        key, x, y, S, wide = spot; UV, col = K.bake_skin(g, S, field, wide); extra = f',skin="{key}"'; K.paste(TEX, key, x, y, col); UV = np.stack([(x+UV[..., 0]*S*wide)/1024, 1-(y+(1-UV[..., 1])*S)/1024], -1); B = key
    DRAFT['last'] = (V, F, N, C, W, UV, B); names = [b[0] for b in bones]; use = set(np.nonzero(W.max(0) > 0)[0]); skinned = len(names) > 1
    for i in sorted(use, reverse=True):
        while bones[i][1]: i = names.index(bones[i][1]); use.add(i)
    keep = sorted(use); o = np.argsort(-W[:, keep], 1)[:, :4]; w = np.take_along_axis(W[:, keep], o, 1); w = w/w.sum(1, keepdims=True); o, w = [np.pad(a, ((0, 0), (0, 4-a.shape[1]))) for a in (o, w)]
    f = F.reshape(-1); uv = np.stack([UV[..., 0], 1-UV[..., 1]], -1).reshape(-1, 2); t, nt = pack(rbx(V[f]), rbx(N.reshape(-1, 3)), np.c_[C.reshape(-1, 3), np.ones(len(f))].astype(np.float32), uv.astype(np.float32), o[f].astype(np.uint8), w[f].astype(np.float32), np.arange(len(f)), bool(spot), skinned)
    return f'{{mesh={t}'+(f',bones={rig(bones, keep)}' if skinned else '')+extra+'}', nt
def pack(P, N, C, U, B, W, T, hasuv, skinned):
    """như meshpack._pack nhưng làm tròn gọn hơn (màu 6 bit, UV 16 bit, trọng số 1/15) và nén"""
    scale = float(np.abs(P).max())/32767; w = np.round(W*15).astype(int)*17; w[:, 0] = 255-w[:, 1:].sum(1); u = np.round(np.clip(U, 0, 1)*65535).astype(int)*hasuv; q = np.round(P/scale).astype(int); n = np.round(N*63).astype(int)*2; k = np.round(np.clip(C[:, :3], 0, 1)*63).astype(int)*4
    rows = np.concatenate([q, n, k, u, B*(w > 0), w], 1); _, first, inv = np.unique(rows, axis=0, return_index=True, return_inverse=True); tri = inv.reshape(-1)[T].reshape(-1, 3); tri = tri[(tri[:, 0] != tri[:, 1]) & (tri[:, 1] != tri[:, 2]) & (tri[:, 0] != tri[:, 2])]; assert len(first) < 60000 and len(tri) < 20000, (len(first), len(tri))
    r = rows[first]; z = squeeze(r[:, :3], r[:, 3:6], r[:, 6:9], r[:, 9:11] if hasuv else None, r[:, 11:15] if skinned else None, r[:, 15:19] if skinned else None, tri)
    return f'{{scale={scale!r},vertices={len(first)},triangles={len(tri)},uvs={str(hasuv).lower()},bones={str(skinned).lower()},zip="{z}"}}', len(tri)
def rig(bones, keep):
    names = [bones[i][0] for i in keep]; row = lambda b: '{name="%s",parent=%d,pos={%.4f,%.4f,%.4f}}' % (b[0], names.index(b[1])+1 if b[1] else 0, *rbx(np.array(b[2], float))); return '{'+','.join(row(bones[i]) for i in keep)+'}'
def write(name, bones, layers, field=None):
    out = []; info = []; draft = {}
    for k, g in layers.items(): t, n = layer(g, bones, SKIN.get(name, {}).get(k), field); out.append(f'{k}={t}'); info.append(f'{k} {n}'); draft[k] = DRAFT['last']
    path = os.path.join(ROOT, 'src/shared/MeshData', name+'.luau'); open(path, 'w', encoding='utf8', newline='\n').write('-- Tự sinh bởi art/boss/build_boss.py, đừng sửa tay\nreturn {bones='+rig(bones, range(len(bones)))+',\nlayers={'+',\n'.join(out)+'}}\n'); print(f'{name}: '+', '.join(info)+f', {os.path.getsize(path)//1024} KB', flush=True)
    if DRAFT.get('dir'): pickle.dump((bones, draft), open(os.path.join(DRAFT['dir'], name+'.pkl'), 'wb'))
def main(which):
    t = time.time()
    if '--nhap' in which: DRAFT['dir'] = which[which.index('--nhap')+1]; lv = [x for x in ('High', 'Low', 'Potato') if x in which]
    if lv:
        B = M.Boss()
        for x in lv: write('BossMocTinh'+x, B.b, B.layers(x), B.field)
    for key, cls, name in (('root', Sm.Root, 'BossRoot'), ('stump', Sm.Stump, 'BossStump'), ('thorn', Sm.Thorn, 'BossThorn')):
        if key in which:
            c = cls(); write(name, c.b, c.layers(0), c.field)
            if key != 'thorn': write(name+'Light', c.b, c.layers(1))
    print('xong', round(time.time()-t))
if __name__ == '__main__': main(sys.argv[sys.argv.index('--')+1:])
