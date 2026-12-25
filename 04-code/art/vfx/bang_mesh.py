"""Dung hai mesh bang that (khong vien muc): VfxCrystal (mui giao, nhon ve -Z) va VfxIceCluster (cum bang troi tu dat). Chi can numpy.
Ghi src/shared/MeshData/<ten>.luau va dong tuong ung trong VfxMeta.luau. Chay lai ra dung ket qua cu. Kem VfxShell: manh vo trung cong, mep vo."""
import base64, os, re
import numpy as np
MD = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "src", "shared", "MeshData")
def crystal(g, base, axis, L, w, tri, sides=6):
    """tinh the lang tru meo: goc hep, than, vai gay, mui lech"""
    axis = axis / np.linalg.norm(axis); a = np.cross(axis, [.3, .9, .2]); a /= np.linalg.norm(a); b = np.cross(axis, a)
    ang = (np.arange(sides) + g.uniform(-.22, .22, sides)) * 2 * np.pi / sides; rad = g.uniform(.78, 1.12, sides); flat = g.uniform(.72, 1)
    ring = lambda h, k, j: [base + axis * (L * (h + j * g.uniform(-1, 1))) + (a * np.cos(t) + b * np.sin(t) * flat) * w * r * k for t, r in zip(ang, rad)]
    rings = [ring(0, .72, 0), ring(.38, 1, .03), ring(.70, .86, .07)]; tip = base + axis * L + (a * g.uniform(-1, 1) + b * g.uniform(-1, 1)) * w * .25; foot = base - axis * L * .06
    tone = g.uniform(.84, 1.08, (4, sides))
    def face(p, h, k): # h: do cao 0..1 tung dinh de pha mau
        tri.append((np.array(p), [np.clip(np.array([.58, .82, .97]) * (1 - v) + np.array([.90, .98, 1]) * v, 0, 1) * k for v in h]))
    H = [.05, .40, .72]
    for i in range(sides):
        j = (i + 1) % sides
        for r in range(2):
            face([rings[r][i], rings[r][j], rings[r + 1][j]], [H[r], H[r], H[r + 1]], tone[r, i]); face([rings[r][i], rings[r + 1][j], rings[r + 1][i]], [H[r], H[r + 1], H[r + 1]], tone[r, i])
        face([rings[2][i], rings[2][j], tip], [.72, .72, 1], tone[2, i]); face([rings[0][j], rings[0][i], foot], [.1, .1, 0], .8)
def write(name, tri):
    P = np.concatenate([t[0] for t in tri]).astype(np.float32); C = np.concatenate([t[1] for t in tri]); n = np.cross(P[1::3] - P[::3], P[2::3] - P[::3]); n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
    N = np.repeat(n, 3, 0); k = float(np.abs(P).max()) / 32767; b = lambda a: base64.b64encode(a.tobytes()).decode()
    col = np.c_[np.round(np.clip(C, 0, 1) * 255), np.full(len(C), 255)].astype(np.uint8)
    body = f'mesh={{scale={k!r},vertices={len(P)},triangles={len(P) // 3},pos="{b(np.round(P / k).astype(np.int16))}",nrm="{b(np.round(N * 127).astype(np.int8))}",col="{b(col)}",tri="{b(np.arange(len(P)).astype(np.uint16))}"}}'
    open(f"{MD}/{name}.luau", "w", encoding="utf8", newline="\n").write("-- Tự sinh bởi art/vfx/bang_mesh.py, đừng sửa tay\nreturn {" + body + "}\n")
    lo, hi = P.min(0), P.max(0); f = lambda v: ", ".join("%.4f" % x for x in v)
    row = f"\t{name} = {{ size = {{ {f(hi - lo)} }}, center = {{ {f((hi + lo) / 2)} }}, tris = {len(P) // 3} }},\n"
    m = f"{MD}/VfxMeta.luau"; s = open(m, encoding="utf8", newline="").read(); s = re.sub(rf"\t{name} = .*\n", "", s); i = s.rindex("}"); open(m, "w", encoding="utf8", newline="\n").write(s[:i] + row + s[i:]); print(name, len(P) // 3, "tam giac")
g = np.random.default_rng(5); T = []; crystal(g, np.array([0, 0, 1.5]), np.array([0, 0, -1.]), 3.6, .42, T)
for a in (.5, 2.4, 4.3): crystal(g, np.array([np.cos(a) * .22, np.sin(a) * .22, 1.6]), np.array([np.cos(a) * .22, np.sin(a) * .22, -1]), g.uniform(1.3, 2), .22, T, 5)
write("VfxCrystal", T)
T = []; crystal(g, np.array([0, -.6, 0]), np.array([.08, 1, -.05]), 6.4, .85, T)
for i in range(8):
    a = i * 2.39996 + .3; o = np.array([np.cos(a), 0, np.sin(a)]); t = .30 + .09 * i; crystal(g, o * (.45 + .07 * i) + [0, -.5, 0], o * t + [0, 1, 0], 4.9 - .42 * i + g.uniform(-.3, .3), .62 - .035 * i, T, 5 + i % 2)
write("VfxIceCluster", T)
# manh vo trung: mieng cong hai lop, mep gay
T = []; n = 7; ang = np.arange(n) * 2 * np.pi / n + g.uniform(-.25, .25, n); rad = g.uniform(.55, 1.0, n); dome = lambda x, z, y: np.array([x, y - .38 * (x * x + z * z), z])
top = [dome(np.cos(a) * r, np.sin(a) * r * .8, .10) for a, r in zip(ang, rad)]; low = [q * [.92, 1, .92] - [0, .13, 0] for q in top]; c0, c1 = dome(0, 0, .10), dome(0, 0, -.03)
for i in range(n):
    j = (i + 1) % n; w = np.array([.96, .93, .88]) * g.uniform(.9, 1.05); inner = np.array([.62, .56, .52])
    for p, c in (([c0, top[j], top[i]], w), ([c1, low[i], low[j]], inner), ([top[i], top[j], low[j]], w * .8), ([top[i], low[j], low[i]], w * .8)): T.append((np.array(p), [np.clip(c, 0, 1)] * 3))
write("VfxShell", T)
