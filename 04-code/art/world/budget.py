"""Tổng dung lượng MeshData/World* so với bản gốc (git HEAD). python art/world/budget.py"""
import os, subprocess, glob
R = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..')); D = os.path.join(R, 'src', 'shared', 'MeshData')
now = {os.path.basename(f)[:-5]: os.path.getsize(f) for f in glob.glob(D + '/World*.luau')}
old = {}
for n in subprocess.check_output(['git', '-C', R, 'ls-tree', '--name-only', '048844c', 'src/shared/MeshData/'], text=True).split():
    b = os.path.basename(n)
    if b.startswith('World'): old[b[:-5]] = int(subprocess.check_output(['git', '-C', R, 'cat-file', '-s', '048844c:' + n], text=True))
so, sn = sum(old.values()), sum(now.values())
print(f'gốc {so/1e6:.3f} MB ({len(old)} file), nay {sn/1e6:.3f} MB ({len(now)} file), tỉ lệ {sn/so:.2f}, hạn mức 2.20 = {2.2*so/1e6:.3f} MB, còn {(2.2*so-sn)/1e6:.3f} MB')
for n in sorted(now, key=lambda k: -now[k] + old.get(k, 0))[:25]: print(f'  {n:24s} {old.get(n,0)//1024:5d} -> {now[n]//1024:5d} KB')
