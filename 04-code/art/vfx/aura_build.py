"""Dựng riêng các mesh của aura_meshes.py (không đụng mesh của đội khác) -> src/shared/MeshData/Vfx*.luau + cập nhật đúng các dòng trong VfxMeta.luau.
Chạy: blender -b --python art/vfx/aura_build.py [-- Tên1 Tên2 ...]   (không tên = dựng hết mesh của aura_meshes)
      ... -- spell Tên1 ...   dựng mesh của spell_meshes.py thay vì aura_meshes
RETIRED: mesh hào quang cũ không còn dùng, xóa file và dòng meta."""
import sys, os, re
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bpy
import build_vfx as V
import aura_meshes

bpy.ops.wm.read_factory_settings(use_empty=True)
only = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
if 'spell' in only:
    import spell_meshes; spell_meshes.build(V)
else:
    aura_meshes.build(V)
if only:  # chỉ giữ meta của mesh được chọn (file mesh khác vẫn ghi lại giống hệt vì dựng tất định)
    for k in list(V.META):
        if k not in only: del V.META[k]
meta_path = os.path.join(V.OUT, 'VfxMeta.luau')
lines = open(meta_path, encoding='utf-8').read().split('\n')
RET = getattr(aura_meshes, 'RETIRED', ())
new = {}
for k, v in V.META.items():
    rest = ', rest = { ' + ', '.join('%.3f' % x for b in v['rest'] for x in b) + ' }' if v['rest'] else ''
    new[k] = '\t%s = { size = { %.4f, %.4f, %.4f }, center = { %.4f, %.4f, %.4f }, tris = %d%s },' % (k, *v['size'], *v['center'], v['tris'], rest)
out, seen = [], set()
for ln in lines:
    m = re.match(r'\t(\w+) = \{', ln)
    if m and m[1] in RET: continue
    if m and m[1] in new: out.append(new[m[1]]); seen.add(m[1]); continue
    out.append(ln)
at = max(i for i, ln in enumerate(out) if ln.strip() == '}')
for k, ln in new.items():
    if k not in seen: out.insert(at, ln); at += 1
open(meta_path, 'w', encoding='utf-8', newline='\n').write('\n'.join(out))
for k in RET:
    p = os.path.join(V.OUT, k + '.luau')
    if os.path.exists(p): os.remove(p)
for k in V.META:  # meshpack ghi CRLF trên Windows: đưa về LF cho khớp kho mã
    p = os.path.join(V.OUT, k + '.luau')
    if os.path.exists(p):
        b = open(p, 'rb').read()
        open(p, 'wb').write(b.replace(b'\r\n', b'\n'))
print('XONG', len(new), 'mesh;', 'tam giác', {k: V.META[k]['tris'] for k in new})
