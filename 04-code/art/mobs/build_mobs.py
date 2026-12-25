"""Dựng 4 quái Rừng tre: blender -b --python build_mobs.py -- [MangTinh CuMoc TreGay TreTramDot] [--fast]
Mỗi con ra src/shared/MeshData/Mob<Tên>.luau gồm: mesh (bản đầy đủ, có UV), lite (bản gọn tô màu đỉnh), skin (ảnh nướng nén zstd), xương, meta.
--fast: chỉ đếm tam giác. Hạn: 7.000 tam giác (tinh anh 12.000), bản gọn dưới một phần ba."""
import os, sys, time
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import mobkit as K

BUDGET = dict(MangTinh=(7000, 2300), CuMoc=(7000, 2300), TreGay=(7000, 2300), TreTramDot=(12000, 3900))
SIZE = dict(MangTinh=512, CuMoc=512, TreGay=512, TreTramDot=1024); REACH = dict(MangTinh=1.1, CuMoc=1.1, TreGay=1.2, TreTramDot=2.4)
KINDS = list(BUDGET)

def order(bones):
    """cha đứng trước con; trả về [(tên, chỉ số cha tính từ 1 hoặc 0, vị trí)]"""
    ids = {b[0]: i + 1 for i, b in enumerate(bones)}; out = [(n, ids[p] if p else 0, h) for n, p, h in bones]; assert all(p <= i for i, (_, p, _) in enumerate(out)); return out

def build(kind):
    mod = importlib.import_module(kind.lower()); names = [b[0] for b in mod.BONES]; ms = []
    for lod in (0, 1):
        M = K.Mesh(names, lod); mod.build(M); ms.append(M)
    tri = [sum(len(p['F']) for p in M.parts) for M in ms]; print(f'{kind}: thân {tri[0]} (hạn {BUDGET[kind][0]}), bản gọn {tri[1]} (hạn {BUDGET[kind][1]}), xương {len(names)}, khối {len(ms[0].parts)}')
    return ms, mod, all(a <= b for a, b in zip(tri, BUDGET[kind]))

def skin_bytes(B):
    """ảnh thô xếp theo lớp để nén gọn: R, G, B, pháp tuyến x, y, phát sáng, nhám (mỗi lớp S×S byte, hiệu với điểm bên trái)"""
    q = lambda a, bits: (np.round(np.clip(a, 0, 1) * (2 ** bits - 1)) * (255 / (2 ** bits - 1))).astype(np.uint8); lay = [q(B['col'][..., i], 6) for i in range(3)] + [np.round(np.clip(B[k], -1, 1) * 21).astype(int) * 6 + 127 for k in ('nx', 'ny')] + [q(B['emi'], 4), q(B['rgh'], 4)]
    return b''.join(np.diff(l.astype(np.int16), axis=1, prepend=0).astype(np.uint8).tobytes() for l in lay)

def export(kind, ms, mod, B):
    import base64, zstandard
    sys.path.insert(0, os.path.join(K.ROOT, 'art', 'lib')); import meshpack
    ax = lambda a: np.stack([-a[:, 0], a[:, 2], a[:, 1]], 1); bones = order(mod.BONES); parts = []
    for key, M, colors in (('mesh', ms[0], True), ('lite', ms[1], True)):
        P, N, C, U, W = K.flatten(M, B, colors); o = np.argsort(-W, 1)[:, :4]; w = np.take_along_axis(W, o, 1).astype(np.float32); t, nv, nt = meshpack._pack(ax(P).astype(np.float32), ax(N).astype(np.float32), np.c_[C, np.ones(len(C))].astype(np.float32), U.astype(np.float32), o.astype(np.uint8), w, np.arange(len(P)), key == 'mesh', True); parts.append(f'{key}={t}'); print(' ', key, 'đỉnh', nv, 'tam giác', nt)
    z = zstandard.ZstdCompressor(level=19).compress(skin_bytes(B)); parts.append(f'skin={{size={B["S"]},data="{base64.b64encode(z).decode()}"}}')
    head = {b[0]: np.array(b[2], float) for b in mod.BONES}; vec = lambda v: '{%.4f,%.4f,%.4f}' % (-v[0], v[2], v[1]); parts.append('bones={' + ','.join('{name="%s",parent=%d,pos=%s}' % (n, p, vec(h)) for n, p, h in bones) + '}'); m = mod.META
    eyes = ','.join('{bone="%s",pos=%s,size={%.3f,%.3f,%.3f},tilt=%d}' % (b, vec(np.array(q) - head[b]), s[0], s[2], s[1], tilt) for b, q, s, tilt in m['eyes']); anc = ','.join('%s={bone="%s",pos=%s}' % (k, b, vec(np.array(q) - head[b])) for k, (b, q) in m['anchors'].items())
    parts.append('meta={kind="%s",height=%.2f,radius=%.2f,eyes={%s},anchors={%s}}' % (kind, m['height'], m['radius'], eyes, anc)); path = os.path.join(K.ROOT, 'src', 'shared', 'MeshData', f'Mob{kind}.luau')
    open(path, 'w', encoding='utf-8', newline='\n').write('-- Tự sinh bởi art/mobs/build_mobs.py, đừng sửa tay\nreturn {' + ',\n'.join(parts) + '}\n'); print('  ghi', path, os.path.getsize(path) // 1024, 'KB, ảnh nén', len(z) // 1024, 'KB')

def main(argv):
    for kind in [a for a in argv if a in KINDS] or KINDS:
        t = time.time(); ms, mod, ok = build(kind)
        if '--fast' in argv: continue
        assert ok, 'quá hạn tam giác'; B = K.bake(ms[0], SIZE[kind], REACH[kind]); print('  mật độ %.0f điểm ảnh/stud, dùng %.0f%%, %.0f giây' % (B['density'], B['used'] * 100, time.time() - t)); export(kind, ms, mod, B)
if __name__ == '__main__': main(sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else [])
