"""Dựng bộ công trình + mặt trống mới. Chạy: blender -b -P art/world/cong.py -- [Tên ...]   (không tên = dựng hết)
Ghi MeshData bằng LF để git không báo đổi dòng."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit
from kit import *
JOBS = {}
def load_jobs():
    import drum; JOBS.update(drum.JOBS)
    for mod in ('towers', 'halls', 'lesser', 'far', 'field', 'country'):
        try: __import__(mod); JOBS.update(sys.modules[mod].JOBS)
        except ModuleNotFoundError as e:
            if e.name != mod: raise
def lf(path):
    s = open(path, encoding='utf-8', newline='').read().replace('\r\n', '\n'); open(path, 'w', encoding='utf-8', newline='').write(s)
if __name__ == '__main__':
    import bpy; bpy.ops.wm.read_factory_settings(use_empty=True); load_jobs()
    want = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
    for name, (fn, o) in JOBS.items():
        if not want or name in want or name[5:] in want:
            export(fn(), name, **o); lf(os.path.join(OUT, name + '.luau'))
    print('tổng tam giác', sum(COUNT.values()), 'mesh', len(COUNT))
