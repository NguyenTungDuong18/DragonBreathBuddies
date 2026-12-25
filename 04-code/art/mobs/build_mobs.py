"""Dựng 4 quái Rừng tre: blender -b --python build_mobs.py -- [MangTinh CuMoc TreGay TreTramDot] [--fast]
Mỗi con ra src/shared/MeshData/Mob<Tên>.luau gồm: mesh (bản đầy đủ, có UV), lite (bản gọn tô màu đỉnh), xương, meta;
Ba con thường dùng chung tờ ảnh MobNho, tinh anh có tờ riêng MobTreTramDot (SHEETS). Mỗi tờ ra Tex<Tờ>.luau: bản nhúng dự phòng 512, có mã ảnh trong
src/client/World/Skins/<Tờ>.model.json và đã thấy ảnh hiện trong Studio thì xóa được bằng một lệnh: rm src/shared/MeshData/TexMob*.luau; và art/tai-len/<Tờ>.png 1024 và <Tờ>E.png 512 để tải lên. Dựng một con là dựng cả tờ.
--fast: chỉ đếm tam giác. Hạn: 7.000 tam giác (tinh anh 12.000), bản gọn dưới một phần ba."""
import os, sys, time
from types import SimpleNamespace
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import mobkit as K

BUDGET = dict(MangTinh=(7000, 2300), CuMoc=(7000, 2300), TreGay=(7000, 2300), TreTramDot=(12000, 3900))
SIZE = dict(MangTinh=512, CuMoc=512, TreGay=512, TreTramDot=768); REACH = dict(MangTinh=1.1, CuMoc=1.1, TreGay=1.2, TreTramDot=2.4)
GAIN = dict(MobNho=(1.18, .27), MobTreTramDot=(1.04, .2))  # quái nhỏ sáng hơn để từ 60 stud vẫn nổi trên nền lá khô; tinh anh đủ to, sáng nữa là nhạt mất vẻ dữ
KINDS = list(BUDGET); SHEETS = dict(MobNho=KINDS[:3], MobTreTramDot=KINDS[3:])

def order(bones):
    """cha đứng trước con; trả về [(tên, chỉ số cha tính từ 1 hoặc 0, vị trí)]"""
    ids = {b[0]: i + 1 for i, b in enumerate(bones)}; out = [(n, ids[p] if p else 0, h) for n, p, h in bones]; assert all(p <= i for i, (_, p, _) in enumerate(out)); return out

def scaled(mod):
    """xương, mắt, mốc bám ở cỡ thật trong game (hình vẽ ở cỡ gốc, phóng META['scale'] lần lúc xuất)"""
    k, m = mod.META['scale'], mod.META; up = lambda v: tuple(k * x for x in v)
    return SimpleNamespace(BONES=[(n, p, up(h)) for n, p, h in mod.BONES], META=dict(m, height=k * m['height'], radius=k * m['radius'], eyes=[(b, up(q), up(s), t) for b, q, s, t in m['eyes']], anchors={a: (b, up(q)) for a, (b, q) in m['anchors'].items()}))

def build(kind):
    mod = importlib.import_module(kind.lower()); names = [b[0] for b in mod.BONES]; ms = []
    for lod in (0, 1):
        M = K.Mesh(names, lod); mod.build(M); M.scale = mod.META['scale']; ms.append(M)
    tri = [sum(len(p['F']) for p in M.parts) for M in ms]; print(f'{kind}: thân {tri[0]} (hạn {BUDGET[kind][0]}), bản gọn {tri[1]} (hạn {BUDGET[kind][1]}), xương {len(names)}, khối {len(ms[0].parts)}')
    return ms, scaled(mod), all(a <= b for a, b in zip(tri, BUDGET[kind]))

def facing(M):
    """không khối nào chìa mặt lưng ra ngoài: Blender vẽ cả hai mặt nên không lộ, Studio cắt bỏ là thủng (mặt Cú Mộc từng bị)"""
    from mathutils.bvhtree import BVHTree
    from mathutils import Vector
    ps = M.corners(); V = np.vstack([p['V'] for p in ps]); at = np.cumsum([0] + [len(p['V']) for p in ps]); F = np.vstack([p['F'] + o for p, o in zip(ps, at)]); own = np.repeat(np.arange(len(ps)), [len(p['F']) for p in ps])
    tree = BVHTree.FromPolygons(V.tolist(), F.tolist()); mid = (V.min(0) + V.max(0)) / 2; R = np.ptp(V, 0).max(); hit, back = np.zeros(len(ps)), np.zeros(len(ps))
    for yaw in np.radians(range(0, 360, 45)):
        f = np.array([np.sin(yaw), -np.cos(yaw), .3]); f /= np.linalg.norm(f); r = K.unit(np.cross([0, 0, 1.], f)); u = np.cross(f, r)
        for x in np.linspace(-.6, .6, 40):
            for y in np.linspace(-.6, .6, 40):
                k = tree.ray_cast(Vector(mid + f * R * 2 + r * x * R + u * y * R), Vector(-f))[2]
                if k is not None: a, b, c = V[F[k]]; hit[own[k]] += 1; back[own[k]] += np.cross(b - a, c - a) @ f < 0
    bad = [(ps[i]['name'], int(back[i]), int(hit[i])) for i in np.flatnonzero((hit > 20) & (back > hit / 2))]; assert not bad, ('mặt lật ngược', bad)

def skin_bytes(B):
    """ảnh thô xếp theo lớp để nén gọn: R, G, B, phát sáng (mỗi lớp S×S byte, hiệu với điểm bên trái)"""
    q = lambda a, bits: (np.round(np.clip(a, 0, 1) * (2 ** bits - 1)) * (255 / (2 ** bits - 1))).astype(np.uint8); lay = [q(B['col'][..., i], 5) for i in range(3)] + [q(B['emi'], 4)]
    return b''.join(np.diff(l.astype(np.int16), axis=1, prepend=0).astype(np.uint8).tobytes() for l in lay)

def sheet(name, small, big):
    import base64, zstandard
    z = zstandard.ZstdCompressor(level=19).compress(skin_bytes(small)); open(os.path.join(K.ROOT, 'src', 'shared', 'MeshData', f'Tex{name}.luau'), 'w', encoding='utf-8', newline='\n').write(f'-- Tự sinh bởi art/mobs/build_mobs.py, đừng sửa tay\nreturn {{size={small["S"]},data="{base64.b64encode(z).decode()}"}}\n')
    out = lambda k, a: K.png(os.path.join(K.ROOT, 'art', 'tai-len', name + k + '.png'), a)
    out('', big['col']); out('E', np.repeat(small['emi'][..., None], 3, 2)); print(name, 'bản nhúng', len(z) // 1024, 'KB')

def export(kind, name, ms, mod, B):
    sys.path.insert(0, os.path.join(K.ROOT, 'art', 'lib')); import meshpack
    ax = lambda a: np.stack([-a[:, 0], a[:, 2], a[:, 1]], 1); bones = order(mod.BONES); parts = []
    for key, M, colors in (('mesh', ms[0], True), ('lite', ms[1], True)):
        P, N, C, U, W = K.flatten(M, B, colors); o = np.argsort(-W, 1)[:, :4]; w = np.take_along_axis(W, o, 1).astype(np.float32); t, nv, nt = meshpack._pack(ax(P).astype(np.float32), ax(N).astype(np.float32), np.c_[C, np.ones(len(C))].astype(np.float32), U.astype(np.float32), o.astype(np.uint8), w, np.arange(len(P)), key == 'mesh', True); parts.append(f'{key}={t}'); print(' ', key, 'đỉnh', nv, 'tam giác', nt)
    head = {b[0]: np.array(b[2], float) for b in mod.BONES}; vec = lambda v: '{%.4f,%.4f,%.4f}' % (-v[0], v[2], v[1]); parts.append('bones={' + ','.join('{name="%s",parent=%d,pos=%s}' % (n, p, vec(h)) for n, p, h in bones) + '}'); m = mod.META
    eyes = ','.join('{bone="%s",pos=%s,size={%.3f,%.3f,%.3f},tilt=%d}' % (b, vec(np.array(q) - head[b]), s[0], s[2], s[1], tilt) for b, q, s, tilt in m['eyes']); anc = ','.join('%s={bone="%s",pos=%s}' % (k, b, vec(np.array(q) - head[b])) for k, (b, q) in m['anchors'].items())
    parts.append('meta={kind="%s",skin="%s",scale=%.2f,height=%.2f,radius=%.2f,eyes={%s},anchors={%s}}' % (kind, name, m['scale'], m['height'], m['radius'], eyes, anc)); path = os.path.join(K.ROOT, 'src', 'shared', 'MeshData', f'Mob{kind}.luau')
    open(path, 'w', encoding='utf-8', newline='\n').write('-- Tự sinh bởi art/mobs/build_mobs.py, đừng sửa tay\nreturn {' + ',\n'.join(parts) + '}\n'); print('  ghi', path, os.path.getsize(path) // 1024, 'KB')

def main(argv):
    want = [a for a in argv if a in KINDS] or KINDS
    for name, kinds in SHEETS.items():
        if not set(kinds) & set(want): continue
        built = [build(k) for k in kinds]
        if '--fast' in argv: continue
        assert all(b[2] for b in built), 'quá hạn tam giác'
        for ms, *_ in built: [facing(M) for M in ms]
        bake = lambda S: [K.bake(b[0][0], S, REACH[k], lay, GAIN[name]) for k, b, lay in zip(kinds, built, K.layout([b[0][0] for b in built], S))]
        big = bake(1024); sheet(name, K.merge(bake(512)), K.merge(big))
        for k, (ms, mod, _), B in zip(kinds, built, big): print('  mật độ %.0f điểm ảnh/stud' % (B['density'] / mod.META['scale'])); export(k, name, ms, mod, B)
if __name__ == '__main__': main(sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else [])
