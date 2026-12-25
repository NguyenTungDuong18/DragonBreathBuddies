"""Ve khung hinh tu hat_sim.luau: hat, dai sang, mesh, rong that trong mot canh rung gia lap (KHONG phai anh Roblox).
  python art/vfx/hat_ve.py <vao.json> <ra.jpg> [cot=2] [rong=800] [cam=x,y,z] [nhin=x,y,z] [quai=x,z;x,z]
Tron mau theo tai lieu: ket qua = mau*alpha + nen*(1 - alpha*(1-LightEmission))."""
import base64, json, math, os, re, sys
import cv2, numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); MD = HERE + "/../../src/shared/MeshData/"; TEX = HERE + "/tex/"
A = dict(a.split("=", 1) for a in sys.argv[3:]); vec = lambda s: np.array([float(v) for v in s.split(",")])
J = json.load(open(sys.argv[1])); W = int(A.get("rong", 800)); H = W * 9 // 16
EYE, LOOK = vec(A.get("cam", "9,15,24")), vec(A.get("nhin", "0,4,-13")); FOV = 70
f = LOOK - EYE; f /= np.linalg.norm(f); r = np.cross(f, [0, 1, 0]); r /= np.linalg.norm(r); u = np.cross(r, f); K = H / 2 / math.tan(math.radians(FOV / 2))
def proj(P):
    d = np.asarray(P, float) - EYE; z = d @ f; zz = np.maximum(z, .1); return np.stack([W / 2 + d @ r / zz * K, H / 2 - d @ u / zz * K], -1), z
_t = {}
def tex(n):
    if n not in _t and n == '': _t[n] = np.ones((8, 8, 4), np.float32)
    if n not in _t:
        im = cv2.imread(TEX + n.lower() + ".png", cv2.IMREAD_UNCHANGED) if os.path.exists(TEX + n.lower() + ".png") else None
        if im is None: # anh co san trong may, doc qua Pillow
            import glob; from PIL import Image
            p = max(glob.glob(r"C:\Program Files*\Roblox\Versions\*\content\textures\particles"), key=os.path.getmtime); im = np.asarray(Image.open(p + "/" + n + ".dds").convert("RGBA"))[..., [2, 1, 0, 3]]
        im = im.astype(np.float32) / 255; im[..., :3] *= im[..., 3:]; _t[n] = im # nhan truoc alpha
    return _t[n]
def cell(im, g, i):
    s = im.shape[0] // g; i = int(i) % (g * g); return im[i // g * s:i // g * s + s, i % g * s:i % g * s + s]
_m = {}
def mesh(n):
    if n not in _m:
        t = open(MD + n + ".luau").read(); body = t[t.index("mesh={"):]; g = lambda k, ty, w: np.frombuffer(base64.b64decode(re.search(r'[{,]%s="([^"]*)"' % k, body)[1]), ty).reshape(-1, w)
        k = float(re.search(r"scale=([\d.e-]+)", body)[1]); P = g("pos", np.int16, 3) * k; C = g("col", np.uint8, 4)[:, :3] / 255; T = g("tri", np.uint16, 3).astype(int); N = g("nrm", np.int8, 3) / 127
        bi = bw = None; names = []
        if 'bi="' in body: bi, bw = g("bi", np.uint8, 4), g("bw", np.uint8, 4) / 255; names = re.findall(r'\{name="([^"]+)"', t)
        _m[n] = (P, C, T, N, bi, bw, names)
    return _m[n]
SUN = np.array([.45, .8, .35]); SUN /= np.linalg.norm(SUN)
def tris(V, C, T, img, dep, lamps, neon=False, tr=0):
    q, z = proj(V); a, b, c = (V[T[:, i]] for i in range(3)); n = np.cross(b - a, c - a); n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9); m = (a + b + c) / 3
    L = np.ones((len(T), 3)) if neon else np.outer(.30 + .62 * np.clip(n @ SUN, 0, 1) + .12 * n[:, 1], [1, .97, .86])
    if not neon:
        for l in lamps:
            d = np.array(l["p"]) - m; D = np.linalg.norm(d, axis=1); w = np.clip((n * d).sum(1) / np.maximum(D, .1), 0, 1) * np.clip(1 - D / l["r"], 0, 1) ** 2 * l["b"] * 1.6; L = L + w[:, None] * np.array(l["c"])
    col = np.clip(C[T].mean(1) * L, 0, 1.5); zt = z[T].mean(1); front = ((EYE - m) * n).sum(1) > 0
    for i in np.argsort(-zt):
        if zt[i] < .5 or not front[i]: continue
        p = np.round(q[T[i]] * 8).astype(np.int32)
        if tr > .02:
            o = img.copy(); cv2.fillConvexPoly(o, p, col[i][::-1].tolist(), cv2.LINE_8, 3); img[:] = img * tr + o * (1 - tr)
        else: cv2.fillConvexPoly(img, p, col[i][::-1].tolist(), cv2.LINE_8, 3)
        cv2.fillConvexPoly(dep, p, float(zt[i]), cv2.LINE_8, 3)
def scene():
    """rung toi: dat reu, than tre, suong"""
    g = np.random.default_rng(3); img = np.zeros((H, W, 3), np.float32); dep = np.full((H, W), 400, np.float32)
    x, y = np.meshgrid((np.arange(W) - W / 2) / K, (H / 2 - np.arange(H)) / K); D = f + x[..., None] * r + y[..., None] * u; D /= np.linalg.norm(D, axis=2, keepdims=True)
    fog = np.array([.36, .43, .37]); up = np.clip(D[..., 1:2] * 1.6 + .25, 0, 1); img[:] = fog * (1 - .55 * up) + np.array([.10, .16, .13]) * .55 * up
    t = np.where(D[..., 1] < -1e-3, -EYE[1] / np.minimum(D[..., 1], -1e-3), 1e4); P = EYE + D * t[..., None]
    n = lambda k, s: cv2.GaussianBlur(g.standard_normal((512, 512)).astype(np.float32), (0, 0), s) * s
    def at(m, k): return m[(P[..., 2] * k).astype(int) % 512, (P[..., 0] * k).astype(int) % 512]
    v = at(n(1, 6), 4) * .5 + at(n(2, 2), 9) * .35 + at(n(3, 16), 3) * .6; base = np.array([.17, .19, .11]) + v[..., None] * np.array([.055, .05, .032]); h = np.exp(-t / 95)[..., None]
    ok = (t < 390)[..., None]; img[:] = np.where(ok, np.clip(base, .03, 1) * h + fog * (1 - h), img); z = (D @ f) * t; dep[:] = np.where(ok[..., 0], z, dep)
    pts = sorted([(g.uniform(-60, 60), g.uniform(-95, 6)) for _ in range(150)], key=lambda p: -np.linalg.norm([p[0] - EYE[0], p[1] - EYE[2]]))
    for px, pz in pts:
        if abs(px) < 13 + max(0, -pz - 60) * .1 and pz > -58: continue
        if np.hypot(px - EYE[0], pz - EYE[2]) < 16: continue
        w = g.uniform(.45, .95); lean = g.uniform(-2, 2, 2); q, z = proj(np.array([[px, 0, pz], [px + lean[0], 45, pz + lean[1]]]))
        if z.min() < 2: continue
        k = np.exp(-z[0] / 70); c = np.array([.20, .25, .12]) * g.uniform(.7, 1.2)
        for s in range(5):
            o = (s - 2) / 5; sh = .55 + .45 * (s / 4); a, b = q[0].copy(), q[1].copy(); a[0] += o * w * K / z[0]; b[0] += o * w * K / z[1]; col = c * sh * k + fog * (1 - k)
            cv2.line(img, tuple(int(v) for v in a), tuple(int(v) for v in b), col.tolist(), max(1, int(w * K / z[0] / 5 + 1)), cv2.LINE_AA)
        cv2.line(dep, tuple(int(v) for v in q[0]), tuple(int(v) for v in q[1]), float(z[0]), max(1, int(w * K / z[0])))
    return img[..., ::-1].copy(), dep, P, ok[..., 0] # BGR
BG = scene()
def mob(x, z, img, dep, lamps, name="MobTreGay"):
    P, C, T, N, *_ = mesh(name); s = P.copy(); s[:, 1] -= s[:, 1].min(); tris(s * [-1, 1, -1] + [x, 0, z], C, T, img, dep, lamps)
def quad(img, dep, Q, src, col, a, le, b, z, soft=1.5):
    """dan anh (da nhan alpha) vao tu giac man hinh"""
    Q = np.asarray(Q, np.float32); x0, y0 = np.floor(Q.min(0)).astype(int) - 1; x1, y1 = np.ceil(Q.max(0)).astype(int) + 2; x0, y0, x1, y1 = max(0, x0), max(0, y0), min(W, x1), min(H, y1)
    if x1 <= x0 or y1 <= y0 or a <= .004: return
    h, w = src.shape[:2]; k = max(1, int(min(w, h) / max(8, np.abs(Q - Q.mean(0)).max() * 2)))
    if k > 1: src = cv2.resize(src, (max(2, w // k), max(2, h // k)), interpolation=cv2.INTER_AREA); h, w = src.shape[:2]
    M = cv2.getPerspectiveTransform(np.float32([[0, 0], [w, 0], [w, h], [0, h]]), np.float32(Q - [x0, y0])); o = cv2.warpPerspective(src, M, (x1 - x0, y1 - y0), flags=cv2.INTER_LINEAR, borderValue=0)
    d = dep[y0:y1, x0:x1]; al = (o[..., 3] * a * np.clip((d - z) / soft + .5, 0, 1))[..., None]; rgb = o[..., :3] / np.maximum(o[..., 3:], 1e-3); D = img[y0:y1, x0:x1]
    D[:] = rgb * col[::-1] * b * al + D * (1 - al * (1 - le))
def beam(img, dep, b):
    P = np.array(b["pts"]); n = len(P) - 1; t = tex(b["tex"]); h, w = t.shape[:2]; big = np.concatenate([t, t], 1)
    for i in range(n):
        p0, p1 = P[i], P[i + 1]; u0, u1 = i / n, (i + 1) / n
        def side(p, j):
            if not b["face"]: return np.array(b["side"])
            d = P[min(n, j + 1)] - P[max(0, j - 1)]; s = np.cross(d, EYE - p); return s / max(np.linalg.norm(s), 1e-6)
        w0, w1 = (b["w0"] + (b["w1"] - b["w0"]) * v for v in (u0, u1)); s0, s1 = side(p0, i) * w0 / 2, side(p1, i + 1) * w1 / 2
        q, z = proj(np.array([p0 + s0, p1 + s1, p1 - s1, p0 - s0]))
        if z.min() < 1: continue
        cut = 4 if b["face"] or len({v[1] for v in b['clear']}) > 1 else 1
        for j in range(cut): # chia nho de do trong hai dau muot
            a0, a1 = j / cut, (j + 1) / cut; x0 = ((u0 + (u1 - u0) * a0) * b["rep"] + b["off"]) % 1 * w; span = (u1 - u0) / cut * b["rep"] * w
            k = [c for c in b["clear"]]; c = np.interp(u0 + (u1 - u0) * (a0 + a1) / 2, [v[0] for v in k], [v[1] for v in k])
            m = 1
            while span > w: span /= 2; m *= 2
            piece = big[:, int(x0):int(x0) + max(2, int(span))]
            if m > 1: piece = np.concatenate([piece] * m, 1)
            Q = [q[0] + (q[1] - q[0]) * a0, q[0] + (q[1] - q[0]) * a1, q[3] + (q[2] - q[3]) * a1, q[3] + (q[2] - q[3]) * a0]
            quad(img, dep, Q, piece, np.array(b["c"]), 1 - c, b["le"], b["b"], z.mean() - b["z"] - (.3 if not b["face"] else 0), .4 if not b["face"] else 1.5)
def sprite(img, dep, s):
    if s["s"] < .02: return
    p = np.array(s["p"]); q, z = proj(p[None]); z = z[0]
    if z < .8: return
    t = tex(s["tex"]); g = s["grid"]; hx = hy = s["s"] / 2
    if s["sq"]: hx, hy = hx * 2 ** -s["sq"], hy * 2 ** s["sq"]
    a = math.radians(-s["rot"]); R, U = r, u; v = np.array(s["v"]); L = np.linalg.norm(v)
    if s["o"] == "VelocityParallel" and L > .01: U = v / L; R = np.cross(U, EYE - p); R /= max(np.linalg.norm(R), 1e-6)
    elif s["o"] == "VelocityPerpendicular" and L > .001: n = v / L; R = np.cross(n, [0, 1, 0] if abs(n[1]) < .95 else [1, 0, 0]); R /= np.linalg.norm(R); U = np.cross(R, n)
    X, Y = R * math.cos(a) + U * math.sin(a), U * math.cos(a) - R * math.sin(a); C = p + np.array([-X * hx + Y * hy, X * hx + Y * hy, X * hx - Y * hy, -X * hx - Y * hy]); Q, zz = proj(C)
    if zz.min() < .6: return
    col = np.array(s["c"]) * (1 - s["li"] * .45); flat = s["o"] == "VelocityPerpendicular"
    f0 = s["f"]; k = f0 - int(f0) if g else 0; al = s["a"]
    src = t if not g else (cell(t, g, f0) * (1 - k) + cell(t, g, min(g * g - 1, int(f0) + 1)) * k if s["tex"] in ("Smoke", "Fire", "Flame", "smoke", "fire", "flame") else cell(t, g, f0))
    quad(img, dep, Q, src, col, al, s["le"], s["b"], z - s["z"] - (.4 if flat else 0), .5 if flat else 1.5)
def laid(s): return s["o"] == "VelocityPerpendicular" and abs(s["v"][1]) > .9 * np.linalg.norm(s["v"]) and s["p"][1] < 1.2
def frame(F):
    img, dep = BG[0].copy(), BG[1].copy(); P, ok = BG[2], BG[3]
    for l in F["lamps"]:
        d = np.linalg.norm(P - np.array(l["p"]), axis=2); img += (np.clip(1 - d / l["r"], 0, 1) ** 2 * l["b"] * .55 * ok)[..., None] * np.array(l["c"])[::-1] * (img + .03)
    dep0 = np.full_like(dep, 1e6) # hoa van trai dat: ve ngay tren dat, truoc moi vat
    for b in F["beams"]:
        if not b["face"] and abs(b["side"][1]) < .5: beam(img, dep0, b)
    for s in F["sprites"]:
        if laid(s): sprite(img, dep0, s)
    for q in A.get("quai", "").split(";"):
        if q: v = q.split(","); mob(float(v[0]), float(v[1]), img, dep, F["lamps"], v[2] if len(v) > 2 else "MobTreGay")
    for d in F["dragons"]:
        V0, C, T, N, bi, bw, names = mesh(d["mesh"]); h = np.c_[V0, np.ones(len(V0))]; V = np.zeros_like(V0)
        B = {n: np.array(c) for n, c in d["bones"].items()}
        for i, n in enumerate(names):
            if n not in B: continue
            c = B[n]; X = V0 @ c[3:].reshape(3, 3).T + c[:3]; V += X * ((bi == i) * bw).sum(1)[:, None]
        tris(V, C, T, img, dep, F["lamps"])
    items = []
    for m in F["meshes"]:
        V0, C, T, N, bi, bw, names = mesh(m["name"]); c = np.array(m["cf"]); R3 = c[3:].reshape(3, 3); k = np.array(m["k"]); ct = np.array(m["center"])
        if "bones" in m:
            V = np.zeros_like(V0); rest = np.array(m["rest"]).reshape(-1, 3)
            for i in range(len(rest)): b = np.array(m["bones"][i]); V += ((V0 - rest[i]) @ b[3:].reshape(3, 3).T + rest[i] + b[:3]) * ((bi == i + 1) * bw).sum(1)[:, None]
            V = V + c[:3]
        else: V = (V0 - ct) * k @ R3.T + c[:3]
        tris(V, np.clip(C * np.array(m["c"]) / (.6 if m["neon"] else 1), 0, 1), T, img, dep, F["lamps"], m["neon"], m["tr"])
    for s in F["sprites"]:
        if not laid(s): items.append((((np.array(s["p"]) - EYE) @ f) - s["z"], 0, s))
    for b in F["beams"]:
        if b["face"] or abs(b["side"][1]) >= .5: items.append(((((np.array(b["pts"]).mean(0) - EYE) @ f) - b["z"]) if b["face"] else 1e4, 1, b))
    for z, k, i in sorted(items, key=lambda v: -v[0]): (beam if k else sprite)(img, dep, i)
    glow = cv2.GaussianBlur(np.clip(img - .85, 0, 2), (0, 0), W / 60); img = img + glow * .5
    return np.clip(img, 0, 1)
if __name__ == "__main__":
    from multiprocessing import Pool
    with Pool(8) as p: L = p.map(frame, J["frames"])
    n = int(A.get("cot", 2)); O = np.zeros((H * ((len(L) + n - 1) // n), W * n, 3), np.uint8)
    for i, im in enumerate(L):
        im = (im * 255).astype(np.uint8); cv2.putText(im, "%.2f s" % J["times"][i], (8, 20), 0, .55, (255, 255, 255), 1, cv2.LINE_AA); O[i // n * H:i // n * H + H, i % n * W:i % n * W + W] = im
    cv2.imwrite(sys.argv[2], O, [cv2.IMWRITE_JPEG_QUALITY, 90])
