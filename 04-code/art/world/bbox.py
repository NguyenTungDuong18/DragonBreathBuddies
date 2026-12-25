"""Đo hộp bao, số tam giác, dung lượng của mesh đã đóng gói. python art/world/bbox.py [--dir thư_mục] Tên..."""
import sys, os, re, numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'lib')); from meshzip import read
a = sys.argv[1:]; D = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'src', 'shared', 'MeshData')
if '--dir' in a: i = a.index('--dir'); D = a[i + 1]; a = a[:i] + a[i + 2:]
def info(n):
    s = open(f'{D}/{n}.luau', encoding='utf-8').read(); i = s.find('mesh={'); b = s[i:s.find('}', i)]
    V = read(b, 'pos', '<i2').reshape(-1, 3) * float(re.search('scale=([^,]*)', b).group(1)); return V.min(0), V.max(0), int(re.search('triangles=(\\d+)', b).group(1)), os.path.getsize(f'{D}/{n}.luau')
if __name__ == '__main__':
    for n in a:
        n = n if n.startswith('World') else 'World' + n; lo, hi, t, sz = info(n); s = hi - lo
        print(f'{n:22s} x[{lo[0]:7.1f},{hi[0]:7.1f}] y[{lo[1]:6.1f},{hi[1]:6.1f}] z[{lo[2]:7.1f},{hi[2]:7.1f}] size {s[0]:6.1f} x {s[1]:6.1f} x {s[2]:6.1f}  tris {t:6d}  {sz // 1024} KB')
