"""Bộ dựng kiến trúc Việt Nam: mái ngói vảy từng hàng + đầu đao + bờ nóc lưỡng long chầu nguyệt, cột tròn chân tảng, kẻ bẩy, cửa bức bàn,
lan can chấn song, bậc thềm rồng, tường gạch xây so le, khối vát cạnh. Tọa độ Roblox (x phải, y lên), mặt trước +Z, gốc ở chân giữa vật.
LOD = 1 cho mesh xa: bỏ chi tiết nhỏ, giữ dáng và màu."""
import math, os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import M, V3, unit, lerp, rnd, rotX, rotY, rotZ, curve

LOD = 0
ROOF_K = 1.7   # nới độ thưa cột ngói để giữ ngân sách dung lượng
def set_lod(n):
    global LOD; LOD = n
def lodv(a, b): return a if LOD == 0 else b

def sh(c, k): return tuple(max(0, min(255, int(v * k))) for v in c)
def mix(a, b, t): return tuple(int(x * (1 - t) + y * t) for x, y in zip(a, b))
def pick(cols, *seed): return cols[int(rnd(*seed) * len(cols)) % len(cols)]

# ---------- bảng màu ----------
TILE = [(226, 112, 74), (196, 82, 60), (146, 52, 52)]             # ngói đỏ
TILE_OLD = [(176, 128, 98), (146, 106, 84), (104, 78, 70)]         # ngói mốc
TILE_JADE = [(96, 170, 150), (64, 134, 122), (40, 96, 96)]         # ngói men ngọc (thủy đình, tháp)
CREAM = (255, 238, 204); CREAMD = (232, 206, 168); GILT = (255, 200, 88); GILTD = (206, 142, 58)
STONE = [(200, 200, 188), (164, 168, 162), (114, 122, 126)]
LIME = [(238, 232, 214), (206, 198, 180), (160, 152, 142)]         # đá vôi, vữa
BRICK = [(214, 122, 84), (190, 100, 70), (156, 78, 60)]            # gạch nung
BRICKC = [(208, 112, 74), (182, 90, 62), (146, 72, 54)]            # gạch Chăm đỏ sẫm
WOOD = [(214, 164, 106), (158, 102, 64), (104, 66, 46)]
RED = [(226, 84, 62), (196, 52, 44), (140, 34, 40)]
JADE = [(160, 228, 196), (96, 188, 162), (50, 134, 130)]
LEAF = [(156, 212, 98), (94, 174, 88), (50, 124, 84)]
PINK = [(255, 214, 224), (255, 158, 186), (226, 104, 146)]
MOSS = (92, 150, 82); MOSSD = (58, 108, 70); INK = (24, 60, 74); BRZ = (92, 56, 44); WHITE = (255, 255, 255)
THATCH = [(238, 204, 120), (208, 168, 92), (166, 128, 72)]

# ---------- mặt, khối ----------
def face(m, pts, col, out=None):
    """Đa giác phẳng một mặt; out = hướng pháp tuyến mong muốn (tự đảo thứ tự đỉnh)"""
    P = [np.asarray(p, float) for p in pts]; n = np.zeros(3)
    for i in range(len(P)): n += np.cross(P[i], P[(i + 1) % len(P)])
    if out is not None and np.dot(n, out) < 0: P = P[::-1]
    m.add(P, [tuple(range(len(P)))], [col], False)
def colfn(col):
    return col if callable(col) else (lambda f, j: col)
def block(m, c, size, col, ch=0.0, nb=1, top=True, bottom=False, taper=None):
    """Khối chữ nhật: c = (x tâm, y chân, z tâm), size = (rộng, cao, sâu). taper = (rộng đỉnh, sâu đỉnh). ch = vát mép trên.
    nb tầng dải ngang (để màu đổi theo độ cao: rêu, bóng). col là màu hoặc hàm (mặt 'f','b','l','r','t', dải j) -> màu"""
    cx, y0, cz = c; w, h, d = size; tw, td = taper if taper else (w, d); f = colfn(col); hs = h - ch
    def ring(y):
        k = (y - y0) / h; sx = (w + (tw - w) * k) / 2; sz = (d + (td - d) * k) / 2
        return [(cx - sx, cz - sz), (cx + sx, cz - sz), (cx + sx, cz + sz), (cx - sx, cz + sz)]
    for nm, (a, b, out) in (('f', (3, 2, (0, 0, 1))), ('b', (1, 0, (0, 0, -1))), ('r', (2, 1, (1, 0, 0))), ('l', (0, 3, (-1, 0, 0)))):
        for j in range(nb):
            ya, yb = y0 + hs * j / nb, y0 + hs * (j + 1) / nb; ra, rb = ring(ya), ring(yb)
            face(m, [(ra[a][0], ya, ra[a][1]), (ra[b][0], ya, ra[b][1]), (rb[b][0], yb, rb[b][1]), (rb[a][0], yb, rb[a][1])], f(nm, j), out)
    yt = y0 + h
    if ch > 0:
        rs = ring(y0 + hs); rt = [(x + (cx - x) * 0 + np.sign(cx - x) * ch, z + np.sign(cz - z) * ch) for x, z in ring(yt)]
        for i in range(4):
            j = (i + 1) % 4; face(m, [(rs[i][0], y0 + hs, rs[i][1]), (rs[j][0], y0 + hs, rs[j][1]), (rt[j][0], yt, rt[j][1]), (rt[i][0], yt, rt[i][1])], f('t', 0), (0, 1, 0))
        if top: face(m, [(x, yt, z) for x, z in rt], f('t', 0), (0, 1, 0))
    elif top: face(m, [(x, yt, z) for x, z in ring(yt)], f('t', 0), (0, 1, 0))
    if bottom: face(m, [(x, y0, z) for x, z in ring(y0)], f('b', 0), (0, -1, 0))
    return m
def stone_cols(cols=STONE, seed=0):
    """Màu khối đá: mặt trước sáng nhất, mặt phải tối, mái trên sáng"""
    return lambda f, j: {'f': cols[0], 'l': cols[1], 'b': cols[2], 'r': cols[1], 't': cols[0]}[f]
def plinth(m, c, w, d, steps, cols=STONE, ch=.25, nb=2):
    """Bệ nhiều bậc: steps = [(cao, thu vào mỗi phía)], bậc đầu ở dưới cùng; trả về cao độ mặt bệ"""
    y = c[1]; k = 0
    for i, (h, ins) in enumerate(steps):
        k += ins; block(m, (c[0], y, c[2]), (w - 2 * k, h, d - 2 * k), lambda f, j, i=i: cols[min(2, i % 2 + (1 if f in 'lr' else 0))] if f != 't' else cols[0], ch, nb if LOD == 0 else 1); y += h
    return y
MORTAR = (104, 78, 66)
def brick(m, o, u, v, W, H, bw, bh, cols, out, seed=0, mortar=MORTAR):
    """Mặt tường gạch xếp so le: o góc dưới trái, u/v trục ngang/dọc đơn vị. Nền vữa tối theo từng hàng, gạch thụt vào 0,06 nên có mạch vữa hai chiều.
    LOD 1: một mảng"""
    o = np.asarray(o, float); u = unit(u); v = unit(v); out = unit(np.asarray(out, float))
    if LOD or W <= bw or H <= bh: face(m, [o, o + u * W, o + u * W + v * H, o + v * H], cols[1], out); return
    nr = max(1, round(H / bh)); bh = H / nr; g = .07
    for r in range(nr):
        off = bw / 2 if r % 2 else 0.0; xs = [0.0] + [off + k * bw for k in range(-1, int(W / bw) + 2) if 0 < off + k * bw < W - .01] + [W]
        xs = sorted(set(round(x, 3) for x in xs)); p = o + v * r * bh
        face(m, [p, p + u * W, p + u * W + v * bh, p + v * bh], mortar, out)
        for a, b in zip(xs[:-1], xs[1:]):
            if b - a < .3: continue
            c = pick(cols, seed, r, a); k = p + out * .035
            face(m, [k + u * (a + g) + v * g, k + u * (b - g) + v * g, k + u * (b - g) + v * (bh - g), k + u * (a + g) + v * (bh - g)], c, out)
def quoins(m, x, z, y0, h, sx, sz, size=(1.4, 1.1), cols=STONE):
    """Đá góc xen dài ngắn dọc một cạnh đứng tại (x, z); sx, sz = hướng ra ngoài của hai mặt"""
    if LOD: return
    n = int(h / size[1])
    for i in range(n):
        L = size[0] * (1.0 if i % 2 else 1.7); y = y0 + i * size[1]; c = cols[i % 2]
        face(m, [V3(x - sx * L, y + .03, z + sz * .02), V3(x, y + .03, z + sz * .02), V3(x, y + size[1] - .03, z + sz * .02), V3(x - sx * L, y + size[1] - .03, z + sz * .02)], c, V3(0, 0, sz))
        L2 = size[0] * (1.7 if i % 2 else 1.0)
        face(m, [V3(x + sx * .02, y + .03, z - sz * L2), V3(x + sx * .02, y + .03, z), V3(x + sx * .02, y + size[1] - .03, z), V3(x + sx * .02, y + size[1] - .03, z - sz * L2)], sh(c, .93), V3(sx, 0, 0))
def grass(m, pts, h=1.6, seed=0):
    """Khóm cỏ dại mọc chân tường tại các điểm pts"""
    if LOD: return
    for i, p in enumerate(pts):
        for q in range(2):
            a = rnd(seed, i, q) * 6.28; d = V3(math.sin(a), 0, math.cos(a)); b = np.asarray(p, float)
            m.blade(b, b + d * .5 + V3(0, h * (.7 + .6 * rnd(seed, i, q + 3)), 0), .3, .08, [LEAF[2], LEAF[1], LEAF[0]], bend=d * .3, side=np.cross(d, (0, 1, 0)), n=2)
def vine(m, top, L, seed=0, out=(0, 0, 1)):
    """Dây leo rủ từ mép trên xuống L stud, dán sát vách"""
    if LOD: return
    t = np.asarray(top, float); o = V3(*out) * .12
    m.blade(t + o, t + o + V3(rnd(seed, 1) - .5, -L, 0) * 1, .55, .08, [LEAF[2], LEAF[1], LEAF[1], LEAF[0]], bend=V3(.4, 0, .25), n=4, side=np.cross(V3(0, 1, 0), V3(*out)))
def lathe_open(m, prof, n, col, c=(0, 0, 0), phase=0.0, k=(1, 1, 1), caps=True):
    """Tiện tròn không đáy; col(i, j)"""
    f = colfn2(col); V = []; F = []; C = []; c = np.asarray(c, float); k = np.asarray(k, float)
    for r, y in prof:
        for j in range(n): a = (j + phase) / n * 2 * math.pi; V.append(V3(math.sin(a) * r, y, math.cos(a) * r) * k + c)
    for i in range(len(prof) - 1):
        for j in range(n): F.append((i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j)); C.append(f(i, j))
    if caps and prof[-1][0] > 1e-3: F.append(tuple((len(prof) - 1) * n + j for j in range(n))); C.append(f(len(prof) - 2, 0))
    return m.add(V, F, C)
def colfn2(col): return col if callable(col) else (lambda i, j: col)

# ---------- thân gỗ, cột, kẻ bẩy ----------
def column(m, x, z, y0, h, r, n=8, shaft=RED, base=STONE, gild=True):
    """Cột tròn trên chân tảng đá (tảng hình trống hơi phình), thân hơi thon, đai vàng trên cùng"""
    n = min(n, 6) if LOD == 0 else 4
    hb = r * .85
    lathe_open(m, [(r * 1.6, y0), (r * 1.45, y0 + hb)], n, lambda i, j: base[0] if j % 2 else base[1], (x, 0, z), caps=False)
    f = lambda i, j: shaft[0] if (j % 2 == 0) else shaft[1]
    lathe_open(m, [(r * .98, y0 + hb), (r * .86, y0 + h)], n, f, (x, 0, z), caps=False)
    if gild and LOD == 0 and r > .6: lathe_open(m, [(r * .94, y0 + h * .86), (r * 1.03, y0 + h * .9)], n, GILT, (x, 0, z), caps=False)
    return m
def bracket(m, base, tip, w=.5, th=.45, col=WOOD, tipcol=GILT):
    """Kẻ bẩy chạm: dầm cong từ cột đỡ ra mép mái, đầu cuộn"""
    if LOD: return
    b, t = np.asarray(base, float), np.asarray(tip, float); mid = lerp(b, t, .55) + V3(0, -.12 * np.linalg.norm(t - b), 0)
    P = curve([b, mid, t], 5); m.tube(P, [th * 1.1, th, th * .8, th * .7, th * .8], lambda i, j: tipcol if i >= 3 else col[1 + (j % 2)] if isinstance(col, list) else col, 4, flat=w / th)
def door(m, o, ex, n, w, h, leaves=2, cols=RED, frame=WOOD, open_=False, seed=0):
    """Cửa bức bàn: o = giữa chân cửa, ex = hướng ngang đơn vị, n = hướng ra ngoài. Mỗi cánh có khung và ô bàn nổi"""
    o = np.asarray(o, float); ex = unit(ex); n = unit(n); up = V3(0, 1, 0)
    face(m, [o - ex * w / 2 - n * .05, o + ex * w / 2 - n * .05, o + ex * w / 2 + up * h - n * .05, o - ex * w / 2 + up * h - n * .05], INK, n)
    lw = w / leaves
    for L in range(leaves):
        a = o - ex * w / 2 + ex * lw * L; b = a + ex * lw; d = n * .12
        face(m, [a + d, b + d, b + up * h + d, a + up * h + d], cols[1], n)
        if LOD: continue
        rows = 3 if h > 8 else 2; pw = lw * .62; ph = h / rows * .62
        for r in range(rows):
            c0 = a + ex * lw / 2 + up * (h * (r + .5) / rows); e = n * .12 + n * .16
            Pc = [c0 - ex * pw / 2 - up * ph / 2 + d, c0 + ex * pw / 2 - up * ph / 2 + d, c0 + ex * pw / 2 + up * ph / 2 + d, c0 - ex * pw / 2 + up * ph / 2 + d]
            Pt = [c0 - ex * pw * .4 - up * ph * .4 + e, c0 + ex * pw * .4 - up * ph * .4 + e, c0 + ex * pw * .4 + up * ph * .4 + e, c0 - ex * pw * .4 + up * ph * .4 + e]
            for i in range(4): j = (i + 1) % 4; face(m, [Pc[i], Pc[j], Pt[j], Pt[i]], cols[2] if i in (0, 3) else cols[0], n)
            face(m, Pt, cols[1] if (r + L) % 2 else sh(cols[1], 1.08), n)
        face(m, [a + ex * lw * .94 + d + up * h * .46 + n * .02, a + ex * lw * 1.0 + d + up * h * .46, a + ex * lw * 1.0 + d + up * h * .54, a + ex * lw * .94 + d + up * h * .54], GILT, n)
def round_window(m, c, r, n, rot=None, ring=GILT, hole=INK, spokes=True, nsp=8):
    """Cửa sổ tròn chữ thọ: viền vàng, nền tối, nan hoa"""
    c = np.asarray(c, float); n = unit(n); ex = unit(np.cross(V3(0, 1, 0), n)); ey = np.cross(n, ex); k = 14 if LOD == 0 else 8
    P = lambda rr, a, o=0: c + ex * math.cos(a) * rr + ey * math.sin(a) * rr + n * o
    for i in range(k):
        a, b = i / k * 6.2832, (i + 1) / k * 6.2832
        face(m, [P(r, a), P(r, b), P(r * .78, b, .05), P(r * .78, a, .05)], ring, n); face(m, [P(r * .78, a, .05), P(r * .78, b, .05), P(0, 0, .02)], hole, n)
    if spokes and LOD == 0:
        for i in range(nsp): a = i / nsp * 6.2832; face(m, [P(r * .08, a - .06, .09), P(r * .78, a - .04, .09), P(r * .78, a + .04, .09), P(r * .08, a + .06, .09)], ring, n)
def lotus_cap(m, c, r, h, cols=PINK, n=8):
    """Búp sen / cổ lô trang trí đầu cột, đỉnh mái"""
    for i in range(n):
        a = i / n * 6.2832; o = V3(math.sin(a), 0, math.cos(a)); m.blade(c + o * r * .15, c + o * r * .9 + V3(0, h, 0), r * .5, r * .12, [cols[2], cols[1], cols[0]], side=np.cross(o, (0, 1, 0)), bend=o * r * .3, n=2)
    m.lathe([(r * .1, c[1] + h * .1), (r * .3, c[1] + h * .55), (.05, c[1] + h * 1.05)], 6, GILT, c=(c[0], 0, c[2]))
def finial(m, c, h, r=.6, col=GILT):
    """Đỉnh nhọn nhiều tầng: ba quả cầu nhỏ dần + kim"""
    x, y, z = c
    prof = [(r * .5, y), (r * 1.3, y + h * .1), (r * 1.0, y + h * .2), (r * .6, y + h * .25), (r * 1.0, y + h * .36), (r * .5, y + h * .42), (r * .75, y + h * .5), (r * .3, y + h * .6), (.08, y + h)]
    m.lathe(prof, 6 if LOD == 0 else 4, lambda i, j: col if i % 2 else GILTD, c=(x, 0, z))

# ---------- mái ngói ----------
def roof(m, w, d, h, rl, y0=0.0, curl=1.0, lift=None, tile=TILE, rows=None, colw=2.6, flare=.1, lip=None, horns=True, ridge=True, fascia=True, soffit=True,
         orn=False, dragon_r=0.5, hipcol=CREAM, seed=0, moss=0.0, edge=GILT, det=None):
    """Mái đao: mép mái w x d, bờ nóc dài 2*rl, cao h. Ngói từng hàng có mép dày (bóng đổ), cột ngói xen màu, bờ guột + đầu đao cuộn ở bốn góc.
    Trả về (y đỉnh bờ nóc, y mép mái thấp nhất)"""
    lift = h * .3 * curl if lift is None else lift; det = (1 if min(w, d) >= 22 else 0) if det is None else det
    colw = colw * ROOF_K; rows = max(2, rows - 1) if rows and LOD == 0 else (rows or (max(2, int(round(h / 2.8))) if LOD == 0 else 1)); lip = lip if lip is not None else max(.3, h * .06)          # mép ngói dày để thấy từng lớp
    segs = [max(2, int(round(w / colw))), max(2, int(round(d / colw)))] * 2
    if LOD: segs = [2, 2, 2, 2]
    cor = [(-1, 1), (1, 1), (1, -1), (-1, -1)]; per = []; cl = min(11, max(3, .22 * min(w, d) + 2.5))
    for e in range(4):
        a, b = cor[e], cor[(e + 1) % 4]; Le = w if e % 2 == 0 else d
        for i in range(segs[e]):
            f = i / segs[e]; per.append((lerp(a, b, f), min(1, min(f, 1 - f) * Le / cl)))
    N = len(per); kc = [sum(segs[:e]) for e in range(4)]
    def pt(k, v):
        q, dist = per[k % N]; c = (1 - dist) ** 2.2; out = 1 + flare * c * (1 - v) ** 2 * curl
        ex, ez = q[0] * w / 2 * out, q[1] * d / 2 * out; rx = max(-rl, min(rl, ex))
        return V3(ex + (rx - ex) * v, y0 + h * (v ** 1.55 * .86 + v * .14) + lift * c * (1 - v) ** 2.2, ez * (1 - v))
    P = [[pt(k, i / rows) for k in range(N)] for i in range(rows + 1)]
    def nrm(i, k):
        a = P[i][(k + 1) % N] - P[i][(k - 1) % N]; b = P[min(rows, i + 1)][k] - P[max(0, i - 1)][k]; n = np.cross(b, a)
        n = unit(n) if np.linalg.norm(n) > 1e-6 else V3(0, 1, 0)
        return n if n[1] > 0 else -n
    NR = [[nrm(i, k) for k in range(N)] for i in range(rows + 1)]
    for r in range(rows):
        t = r / max(1, rows - 1)
        for k in range(N):
            k2 = (k + 1) % N; lw_ = lip * (1.6 if r == 0 else 1.0)
            lo, lo2 = P[r][k] + NR[r][k] * lw_, P[r][k2] + NR[r][k2] * lw_
            base = tile[k % 2] if (k + (r % 2) * (0 if LOD else 0)) % 2 == 0 else tile[1]
            col = sh(tile[k % 2], .9 + .14 * t + .05 * (rnd(seed, r, k) - .5)); col = mix(col, MOSS, .55) if moss and rnd(seed, r, k, 7) < moss else col
            q = [lo, lo2, P[r + 1][k2], P[r + 1][k]]; upn = lambda a, b, c: unit(np.cross(q[b] - q[a], q[c] - q[a]))[1]      # ô góc mái vênh: chọn đường chéo để cả hai nửa cùng ngửa lên
            A, B = ((0, 1, 2), (0, 2, 3)), ((0, 1, 3), (1, 2, 3)); sg = np.sign(sum(upn(*x) for x in A + B)) or 1
            for tr in max((A, B), key=lambda D: min(sg * upn(*x) for x in D)): face(m, [q[i] for i in tr], col, (0, 1, 0))
            if r > 0 and LOD == 0: face(m, [P[r][k], P[r][k2], lo2, lo], tile[2], (P[r][k] - P[r + 1][k]))
    E0 = [P[0][k] + NR[0][k] * lip * 1.6 for k in range(N)]; fh = max(.22, h * .075); E1 = [e - V3(0, fh, 0) for e in E0]
    outd = lambda k: V3(per[k][0][0] * d, 0, per[k][0][1] * w)
    if fascia:
        for k in range(N): k2 = (k + 1) % N; face(m, [E0[k], E0[k2], E1[k2], E1[k]], edge if (k % 2 and LOD == 0) else CREAM, outd(k))
    if soffit and not LOD:
        S = [V3(e[0] * .78, min(e[1] + fh * .6, pt(k, .22)[1] - .45), e[2] * .78) for k, e in enumerate(E1)]      # ở góc đao, trần không được chồi lên khỏi ngói
        for k in range(N): k2 = (k + 1) % N; face(m, [E1[k], E1[k2], S[k2], S[k]], RED[2] if k % 2 else BRZ, (0, -1, 0))
    th = max(.2, h * .05) if LOD == 0 else max(.35, h * .07); ytop = y0 + h
    if horns and not LOD:
        for e in range(4):
            k = kc[e]; rr = int(rows * .78); path = [P[i][k] + V3(0, th * .7, 0) for i in range(rr, -1, -1)]
            dr = P[0][k] - P[1][k]; dr[1] = 0; dr = unit(dr) if np.linalg.norm(dr) > 1e-6 else unit(V3(per[k][0][0], 0, per[k][0][1])); r0 = (h * .13 * curl + .5) * (1.0 if LOD == 0 else .8)
            tip = [path[-1] + dr * r0 * math.sin(a) * 1.25 + V3(0, r0 * (1 - math.cos(a)) * 1.15 + (-.25 if a < .5 else 0), 0) for a in np.linspace(.35, 2.5, 4 if LOD == 0 else 3)] if curl else []
            pts = path + tip; R = [th * 1.25] * len(path) + [th * (1.25 - .22 * i) for i in range(len(tip))]
            m.tube(pts, R, lambda i, j: hipcol if (i % 3) else edge, 4)
            if tip and LOD == 0 and det: m.blade(tip[-1], tip[-1] + dr * -.2 * r0 + V3(0, r0 * .9, 0), th * 1.3, th * .5, [edge, GILTD], side=np.cross(dr, (0, 1, 0)), n=2)
    if ridge and rl > .2 and not LOD:
        L = rl; Pq = [V3(-L - th * 2.4, ytop + th * 5.5 * curl + th, 0), V3(-L - th * .4, ytop + th * 2.8, 0), V3(-L * .62, ytop + th * 1.05, 0), V3(0, ytop + th * .9, 0), V3(L * .62, ytop + th * 1.05, 0), V3(L + th * .4, ytop + th * 2.8, 0), V3(L + th * 2.4, ytop + th * 5.5 * curl + th, 0)]
        m.tube(Pq, [th * .45, th * 1.1, th * 1.45, th * 1.5, th * 1.45, th * 1.1, th * .45], lambda i, j: hipcol if i % 2 == 0 else edge, 5 if (LOD == 0 and det) else 4)
        if LOD == 0 and det:
            for s in (-1, 1):                                  # đuôi kìm vút lên: ba lá lửa
                b = Pq[0] if s < 0 else Pq[-1]
                for q in range(3): m.blade(b + V3(0, -th * (.8 - q * .4), 0), b + V3(s * th * (1.8 + q * .9), th * (2.4 + q * 1.1), 0), th * .9, th * .4, [GILTD, edge, CREAM], bend=V3(s * th * .8, th, 0), side=(0, 0, 1), n=2)
            for i in range(1, 5): m.blade(V3(-L + L * 2 * i / 5, ytop + th * 1.9, 0), V3(-L + L * 2 * i / 5, ytop + th * 3.2, 0), th * .55, th * .3, [GILTD, GILT], side=(1, 0, 0), n=2)  # răng cưa bờ nóc
    elif ridge and not LOD: finial(m, (0, ytop, 0), max(2.5, h * .55), th * 1.6)
    if orn and ridge and rl > 1.5 and LOD == 0: moon_dragons(m, rl, ytop + th * 1.4, dragon_r)
    return ytop, y0 - fh
def roof_at(m, x, y, z, *a, **kw):
    """Mái dựng tại (x, y, z): dựng ở gốc rồi ghép vào"""
    k = M(); r = roof(k, *a, **kw); m.join(k, t=(x, y, z)); return r
def moon_dragons(m, rl, y, r, cols=None):
    """Lưỡng long chầu nguyệt: hai rồng mình uốn ba khúc quay đầu vào mặt trăng giữa nóc"""
    cols = cols or [(255, 226, 140), GILT, GILTD]; span = max(rl * .8, r * 9)
    for s in (-1, 1):
        P = curve([(s * span, y + r * .3, 0), (s * span * .78, y + r * 1.7, 0), (s * span * .6, y + r * .5, 0), (s * span * .44, y + r * 1.9, 0), (s * span * .3, y + r * .8, 0), (s * span * .18, y + r * 2.2, 0), (s * span * .1, y + r * 1.9, 0)], 12)
        dragon(m, P, r, cols=cols, crest=RED, eye=WHITE, fins=True)
    m.lathe([(r * .1, y + r * .2), (r * .9, y + r * 1.1), (r * 1.2, y + r * 2.2), (r * .9, y + r * 3.3), (.05, y + r * 4.1)], 8, lambda i, j: RED[0] if i < 3 else GILT)       # mặt nguyệt (ngọc) giữa nóc
    m.blade((0, y + r * 3.6, 0), (0, y + r * 6.2, 0), r * .6, r * .5, [RED[1], RED[0], GILT], n=3)

def dragon(m, P, r, up=(0, 1, 0), cols=STONE, crest=RED, eye=GILT, n=7, fins=True, pearl=None, detail=None):
    """Rồng thời Lý: thân tròn lượn nhiều khúc phủ vảy xen tông, mào lửa dọc lưng, đầu có sừng, râu, bờm. P[0] = đuôi, P[-1] = đầu"""
    det = detail or (2 if r >= 1.6 else 1); P = [np.asarray(p, float) for p in P]; k = len(P); u = unit(np.asarray(up, float)); n = (n if det == 2 else 6) if LOD == 0 else 5
    R = [r * (.18 + .82 * min(1, i / (k * .4)) ** .75) * (1 - .12 * max(0, (i - (k - 5)) / 4)) for i in range(k)]
    def bc(i, j):
        if j in (n // 2, n // 2 + 1, (n // 2 - 1) % n): return cols[0]
        if j == 0: return cols[2] if i % 2 else cols[1]
        return cols[1] if (i // 2 + j) % 2 else cols[0] if j % 2 else cols[2] if i % 3 == 0 else cols[1]
    m.tube(P, R, bc, n, up)
    if fins and LOD == 0:
        for i in range(1, k - 3, 1 if det == 2 else 3):
            t = unit(P[i + 1] - P[i - 1]); b = P[i] + u * R[i] * .8; s = R[i] * (1.5 + .3 * (i % 2)); m.blade(b, b + u * s - t * s * .8, R[i] * .5, R[i] * .16, [crest[2], crest[1], crest[0]], side=t, bend=-t * R[i] * .3, n=2)
    H = P[-1]; f = unit(P[-1] - P[-3]); s_ = unit(np.cross(f, u)); q = np.cross(s_, f); pos = lambda x, y, z: H + s_ * x * r + q * y * r + f * z * r
    m.tube([pos(0, .1, -.6), pos(0, .4, .4), pos(0, .35, 1.3), pos(0, .12, 2.4), pos(0, .25, 3.1), pos(0, .32, 3.7)], [r * x for x in (.95, 1.3, 1.15, .78, .8, .34)], lambda i, j: cols[0] if j in (0, 1, n - 1) else cols[1], n, u)
    m.tube([pos(0, -.55, .2), pos(0, -.95, 1.4), pos(0, -1.05, 2.8)], [r * .62, r * .52, r * .2], cols[1], 5, u)
    for a in (-1, 1):
        m.blob(pos(a * .85, .8, 1.35), r * .38, (eye,) * 3, 1, 0, 5, 2)
        if LOD or det == 1: continue
        m.tube(curve([pos(a * .45, .95, .4), pos(a * 1.0, 1.9, -.4), pos(a * 1.4, 2.9, -1.4), pos(a * 1.1, 3.8, -2.3)], 5), lambda t: r * (.26 * (1 - t) + .03), lambda i, j: cols[0] if i < 2 else GILT, 4, u)   # sừng
        m.tube(curve([pos(a * .5, .1, 3.3), pos(a * 1.5, .5, 2.6), pos(a * 2.3, -.3, 1.2), pos(a * 2.6, -1.4, -.5), pos(a * 3.4, -1.2, -2.0)], 7), lambda t: r * (.1 * (1 - t) + .02), GILT, 3, u)   # râu
        for i in range(4 if det == 2 else 2):                                                       # bờm
            b = pos(a * .6, .5 - i * .45, -.2); m.blade(b, b - f * r * (3.4 - i * .4) + s_ * a * r * (.9 + .5 * i) + q * r * (1.1 - i * .5), r * .5, r * .2, [crest[2], crest[1], crest[0], GILT], bend=q * r * .5, side=q, n=2)
    if LOD == 0:
        for i in range(3 if det == 2 else 2):
            b = pos(0, .9, 2.4 - i * .9); m.blade(b, b + q * r * (2.4 - i * .3) - f * r * (.6 + i * .9), r * .55, r * .22, [crest[1], crest[0], GILT], bend=f * r * .6, side=f, n=2)
        if pearl is not False and det == 2: m.blob(pos(0, -.8, 4.3), r * .42, (WHITE, (255, 232, 160), (255, 214, 120)), 1, 0, 6, 3)       # ngọc ngậm
    return m
def dragon_wave(p0, p1, amp, k=3, n=34, phase=0.0, y=0.0):
    """Đường uốn lượn giữa hai điểm để rồng bò theo (lan can, bệ): biên độ theo phương đứng"""
    p0, p1 = np.asarray(p0, float), np.asarray(p1, float)
    return [lerp(p0, p1, t) + V3(0, amp * math.sin(t * k * 2 * math.pi + phase) * (1 - .25 * t), 0) for t in np.linspace(0, 1, n)]

# ---------- lan can, bậc ----------
def railing(m, P, h=2.4, post_every=4, bal_every=2.0, cols=None, rail=RED, post=STONE, nbal=True, rr=.2):
    """Lan can chấn song dọc đường P (danh sách điểm): trụ đá có búp sen, thanh trên/dưới, song tiện"""
    P = [np.asarray(p, float) for p in P]; cols = cols or [WOOD[1], WOOD[0]]
    L = [0.0]
    for i in range(1, len(P)): L.append(L[-1] + np.linalg.norm(P[i] - P[i - 1]))
    tot = L[-1]; at = lambda s: P[min(len(P) - 2, max(0, int(np.searchsorted(L, s) - 1)))] + (P[min(len(P) - 1, int(np.searchsorted(L, s)))] - P[min(len(P) - 2, max(0, int(np.searchsorted(L, s) - 1)))]) * ((s - L[min(len(P) - 2, max(0, int(np.searchsorted(L, s) - 1)))]) / max(1e-6, L[min(len(P) - 1, int(np.searchsorted(L, s)))] - L[min(len(P) - 2, max(0, int(np.searchsorted(L, s) - 1)))]))
    up = V3(0, h, 0)
    m.tube([p + V3(0, h, 0) for p in P], rr, lambda i, j: rail[0] if j in (0, 1) else rail[1], 4 if LOD else 5)
    m.tube([p + V3(0, h * .16, 0) for p in P], rr * .8, rail[2], 4)
    npost = max(2, int(round(tot / post_every)) + 1)
    for i in range(npost):
        p = at(tot * i / (npost - 1)); block(m, (p[0], p[1] - .3, p[2]), (rr * 4.2, h + .6, rr * 4.2), stone_cols(post), .12, 1)
        if LOD == 0: m.lathe([(rr * 1.6, p[1] + h + .3), (rr * 1.9, p[1] + h + 1.0), (.04, p[1] + h + 1.9)], 4, lambda a, j: PINK[1] if a < 1 else GILT, c=(p[0], 0, p[2]))
    if nbal and LOD == 0:
        nb = max(1, int(tot / bal_every))
        for i in range(nb):
            if i % int(max(1, round(post_every / bal_every))) == 0: continue
            p = at(tot * (i + .5) / nb); m.tube([p + V3(0, h * .12, 0), p + V3(0, h * .96, 0)], [rr * .6, rr * .75], cols[0], 3)
def steps(m, o, width, length, rise, n, cols=STONE, ch=.12, toward=(0, 0, 1), landing=0.0):
    """Bậc thềm: o = giữa mép chân bậc dưới (đặt trên mặt đất), đi dọc `toward` (ngang) lên cao `rise`. Mặt bậc sáng, mặt đứng tối"""
    t = unit(V3(toward[0], 0, toward[2])); s = np.cross(V3(0, 1, 0), t); o = np.asarray(o, float); sw = s * width / 2
    for i in range(n):
        y0, y1 = o[1] + rise * i / n, o[1] + rise * (i + 1) / n; z0, z1 = length * i / n, length * (i + 1) / n
        a, b = o + t * z0, o + t * z1
        face(m, [V3(a[0], y1, a[2]) - sw, V3(a[0], y1, a[2]) + sw, V3(b[0], y1, b[2]) + sw, V3(b[0], y1, b[2]) - sw], cols[0] if i % 2 else sh(cols[0], .96), (0, 1, 0))
        face(m, [V3(a[0], y0, a[2]) - sw, V3(a[0], y0, a[2]) + sw, V3(a[0], y1, a[2]) + sw, V3(a[0], y1, a[2]) - sw], cols[1], -t)
    for sg in (-1, 1):                                                          # hai má bậc
        a, b = o + sw * sg, o + sw * sg + t * length
        face(m, [V3(a[0], o[1] - .01, a[2]), V3(b[0], o[1] - .01, b[2]), V3(b[0], o[1] + rise, b[2]), V3(a[0], o[1], a[2])], cols[1], s * sg)
def tile_row_wall(m, o, ex, n, W, H, cols, rows=None):
    """Tường vôi/đá chia dải ngang, màu đổi dần từ chân (ẩm tối) lên"""
    o = np.asarray(o, float); ex = unit(ex); rows = rows or (3 if LOD == 0 else 1)
    for r in range(rows): face(m, [o + V3(0, H * r / rows, 0), o + ex * W + V3(0, H * r / rows, 0), o + ex * W + V3(0, H * (r + 1) / rows, 0), o + V3(0, H * (r + 1) / rows, 0)], cols[min(len(cols) - 1, r)] if isinstance(cols, list) else cols, n)

# ---------- hoàn thiện: bóng giả, rêu ẩm chân tường ----------
def finish(m, moss_h=2.4, amount=.55, seed=0, age=0.0, tone=True, floor=0.0):
    """Tô lại màu từng mặt: sáng tối theo hướng mặt, rêu ẩm ở chân (đậm nhất sát nền, loang), khe tối ở chân, mặt dưới tối; age: rêu loang cả trên cao"""
    new = []; V = m.V
    for f, c in zip(m.F, m.C):
        a, b, d = V[f[0]], V[f[1]], V[f[2]]; nn = np.cross(b - a, d - a); ln = np.linalg.norm(nn)
        if ln < 1e-9: new.append(c); continue
        nn = nn / ln; cen = (a + b + d) / 3 if len(f) == 3 else np.mean([V[i] for i in f], 0); y = cen[1] - floor
        lum = .299 * c[0] + .587 * c[1] + .114 * c[2]
        if tone:
            k = 1 + .05 * nn[1] + .035 * nn[2] - .045 * abs(nn[0]) * (1 if nn[0] > 0 else .4) - (.2 if nn[1] < -.5 else 0); c = sh(c, k)
        gold = c[0] > 225 and c[1] > 160 and c[2] < 140
        if not gold and y < moss_h and amount > 0:
            t = (1 - max(0, y) / moss_h) ** 1.4 * amount * (.45 + .9 * rnd(seed, int(cen[0] * .6), int(cen[2] * .6), 3))
            if nn[1] > .6: t *= .55
            c = mix(c, MOSS if rnd(seed, int(cen[0] * 1.3), int(cen[2] * 1.3)) > .4 else MOSSD, min(.8, t))
            if y < .5: c = sh(c, .86)
        elif age > 0 and nn[1] > .35 and not gold and rnd(seed, int(cen[0] * .35), int(cen[1] * .35), int(cen[2] * .35)) < age: c = mix(c, MOSS, .5)
        new.append(c)
    m.C = new; return m

def saddle_roof(m, w, d, h, y0, sag=2.0, tile=THATCH, rows=5, colw=1.6, over=1.6, seed=0, ridgecol=GILTD, light=False):
    """Mái nhà sàn dáng thuyền: hai mái dốc, bờ nóc và mép mái võng giữa, hai đầu hồi vút lên, khau cút bắt chéo"""
    nx = (max(4, int(round(w / colw))) if LOD == 0 and not light else 4); hw = w / 2 + over; hd = d / 2
    ridge = lambda x: y0 + h + sag * (abs(x) / hw) ** 2
    eave = lambda x: y0 + sag * .55 * (abs(x) / hw) ** 2
    for sd in (-1, 1):
        for i in range(nx):
            xa, xb = -hw + 2 * hw * i / nx, -hw + 2 * hw * (i + 1) / nx
            for r in range(rows):
                ta, tb = r / rows, (r + 1) / rows
                P = lambda x, t: V3(x, eave(x) + (ridge(x) - eave(x)) * (t ** 1.25), sd * (hd + over * .5) * (1 - t) + 0 * t)
                col = sh(tile[r % 2], .92 + .12 * tb + .06 * (rnd(seed, i, r) - .5)) if rnd(seed, i, r) > .06 else tile[2]
                face(m, [P(xa, ta), P(xb, ta), P(xb, tb), P(xa, tb)], col, V3(0, 1, sd * .8))
    for sd in (-1, 1):
        a = [V3(x, eave(x) + .02, sd * (hd + over * .5)) for x in np.linspace(-hw, hw, 9)]
        for i in range(8): U = [V3(p[0], p[1] + .1, sd * (hd - over)) for p in (a[i], a[i + 1])]; face(m, [a[i], a[i + 1], U[1], U[0]], WOOD[2], (0, -1, 0)); face(m, [a[i], a[i + 1], a[i + 1] + V3(0, -.5, 0), a[i] + V3(0, -.5, 0)], WOOD[2], V3(0, 0, sd))
    for sx in (-1, 1):                                          # đầu hồi: tam giác ván đứng
        x = sx * hw; e = eave(x)
        G = lambda t, o: [V3(x - sx * o, e - .3 * (t == 0) + (ridge(x) - e) * t ** 1.25, g * (hd + over * .5) * (1 - t)) for g in (-1, 1)]          # viền cong đúng theo mái, không lòi ra ngoài
        for ta, tb in ((0, .3), (.3, .65), (.65, 1)):
            for o, c in ((0, WOOD[1]), (.2, WOOD[2])): a, b = G(ta, o), G(tb, o); face(m, [a[0], a[1], b[1], b[0]] if tb < 1 else [a[0], a[1], b[0]], c, V3(sx if o == 0 else -sx, 0, 0))
    npt = 5 if light else 13; m.tube([V3(x, ridge(x) + .25, 0) for x in np.linspace(-hw, hw, npt)], [.5] * npt, lambda i, j: ridgecol if i % 2 else WOOD[2], 4 if light else 5)
    for sx in ((-1, 1) if not light else ()):
        for sg in (-1, 1): m.tube(curve([V3(sx * hw * .98, ridge(hw) - 1.2, sg * .1), V3(sx * (hw * .98 + .4), ridge(hw) + 1.4, sg * 1.0), V3(sx * (hw * .98 + .9), ridge(hw) + 3.4, sg * 2.0)], 4), lambda t: .38 - .22 * t, WOOD[2], 4)
    return ridge(0)
def norm(m, w=None, h=None, d=None, keep_xz=False):
    """Co dãn cả khối cho đúng cỡ bao đã chốt, đặt chân giữa ở gốc (x, z giữa hộp bao, y thấp nhất = 0)"""
    V = np.array(m.V); lo, hi = V.min(0), V.max(0); k = V3(w / (hi[0] - lo[0]) if w else 1, h / (hi[1] - lo[1]) if h else 1, d / (hi[2] - lo[2]) if d else 1)
    c = V3(0 if keep_xz else (lo[0] + hi[0]) / 2, lo[1], 0 if keep_xz else (lo[2] + hi[2]) / 2)
    m.V = [(v - c) * k for v in m.V]; return m
def size_of(m):
    V = np.array(m.V); lo, hi = V.min(0), V.max(0); return lo, hi

# ---------- vật mốc khổng lồ: thân đặc nhiều trụ ốp, mái từng tầng dày, đấu củng ----------
def quad4(side):
    """Mặt bằng vuông đối xứng bốn phía từ một cạnh: side = [(u -1..1, độ nhô)] không gồm góc cuối; bán cạnh = 1"""
    P = []
    for k in range(4):
        for u, d in side:
            x, z = u, 1 + d
            for _ in range(k): x, z = z, -x
            P.append((x, z))
    return P
def loft(m, poly, rings, col, r=1.0, dy=4.4, dx=5.0, jit=0.0, seed=0, c=(0, 0), cap=True):
    """Chồng mặt bằng poly theo rings [(hệ số bán cạnh, y)]; col(i, j, y): i vòng gốc, j cạnh gốc. jit: mép sứt mẻ. Tự chia mặt cao hơn dy, rộng hơn dx."""
    wind = 1 if sum(poly[i][0] * poly[(i + 1) % len(poly)][1] - poly[(i + 1) % len(poly)][0] * poly[i][1] for i in range(len(poly))) < 0 else -1; J = []; Q = []
    for j, a in enumerate(poly):
        b = poly[(j + 1) % len(poly)]; n = max(1, math.ceil(math.hypot(b[0] - a[0], b[1] - a[1]) * r / dx))
        for q in range(n): Q.append(lerp(a, b, q / n)); J.append(j)
    R = []
    for i, (k, y) in enumerate(rings):
        if i:
            k0, y0 = rings[i - 1]; n = max(1, math.ceil(abs(y - y0) / dy))
            R += [(k0 + (k - k0) * q / n, y0 + (y - y0) * q / n, i - 1) for q in range(n)]
    R.append((*rings[-1], len(rings) - 1)); N = len(Q)
    def pt(i, j):
        j %= N; k, y, _ = R[i]; e = 1 - jit * rnd(seed, i, j) / r if jit else 1; return V3(c[0] + Q[j][0] * k * r * e, y - (jit * .6 * rnd(seed, j, i, 5) if jit and 0 < i < len(R) - 1 else 0), c[1] + Q[j][1] * k * r * e)
    for i in range(len(R) - 1):
        for j in range(N):
            a, b, p, q = pt(i, j), pt(i, j + 1), pt(i + 1, j + 1), pt(i + 1, j)
            if np.linalg.norm(np.cross(p - a, q - b)) < 1e-5: continue
            t = Q[(j + 1) % N] - Q[j]
            nn = V3(-t[1], 0, t[0]) * wind          # poly đi một chiều nên pháp tuyến luôn cùng phía
            up = V3(0, (R[i][0] - R[i + 1][0]) * r, 0); h = R[i + 1][1] - R[i][1]
            face(m, [a, b, p, q], col(R[i][2], J[j], R[i][1]), unit(nn) * max(h, 1e-3) + up)
    if cap: face(m, [pt(len(R) - 1, j) for j in range(N)], col(len(rings) - 1, 0, rings[-1][1]), (0, 1, 0))
def four(m, side):
    for k in range(4): m.join(side, rotY(k * math.pi / 2))
def skirt(m, y, E, I, B, h, lift, tile=TILE, rows=3, colw=2.8, seed=0, t=.42, raft=True, moss=.08):
    """Mái một tầng ôm quanh thân vuông: mép nửa cạnh E ở cao y, đầu trên nửa cạnh I ở y + h, gầm chạy vào thân nửa cạnh B.
    Ngói xếp lớp dày, diềm, rui, bờ guột và đầu đao cuộn"""
    n = 2 * max(3, round(E / colw)); U = np.linspace(-1, 1, n + 1); s = M()
    def P(u, v, dy=0.0): c = abs(u) ** 4 * (1 - v) ** 2; q = E + (I - E) * v + c * lift * .55; return V3(u * q, y + h * (.3 * v + .7 * v ** 1.6) + c * lift + dy, q)
    for r in range(rows):
        a, b = r / rows, (r + 1) / rows
        for i in range(n):
            k = t * (.8 + .45 * rnd(seed, r, i)) * (1.25 if r == 0 else 1); u, w = U[i], U[i + 1]; c = sh(tile[(i + r) % 2], .9 + .2 * rnd(seed, i, r, 3)); c = mix(c, MOSS, .5) if rnd(seed, i, r, 9) < moss else c
            face(s, [P(u, a, k), P(w, a, k), P(w, b, .04), P(u, b, .04)], c, (0, 1, .3)); face(s, [P(u, a), P(w, a), P(w, a, k), P(u, a, k)], tile[2], (0, 0, 1))
    fh = .75
    for i in range(n):
        u, w = U[i], U[i + 1]; face(s, [P(u, 0, -fh), P(w, 0, -fh), P(w, 0), P(u, 0)], GILTD if i % 2 else RED[2], (0, 0, 1))
        IN = lambda u: V3(u * B, y + .15, B); face(s, [P(u, 0, -fh), P(w, 0, -fh), IN(w), IN(u)], BRZ, (0, -1, 0))
        if raft:
            um = (u + w) / 2
            if abs(um) < .86 and i % 2:
                a, b = P(um, 0, -fh + .1) + V3(0, 0, -.5), IN(um) + V3(0, -.15, 0); e = V3(.28, 0, 0); d = V3(0, -.6, 0)
                face(s, [a - e + d, a + e + d, b + e + d, b - e + d], WOOD[1], (0, -1, 0)); face(s, [a - e + d, a + e + d, a + e, a - e], GILT, (0, 0, 1))
                for g in (-1, 1): face(s, [a + e * g + d, b + e * g + d, b + e * g, a + e * g], RED[2], (g, 0, 0))
    path = [P(1, v, t * .9) for v in (1, .8, .6, .4, .2, 0)]; o = unit(V3(1, 0, 1)); L = lift * .8 + .8
    tip = [path[-1] + o * L * math.sin(a) + V3(0, L * (1 - math.cos(a)) * 1.2, 0) for a in (.5, 1.1, 1.7, 2.3)]; th = max(.38, E * .026)
    s.tube(path + tip, [th * 1.2] * 6 + [th * 1.25, th, th * .7, th * .3], lambda i, j: CREAMD if i < 5 and i % 2 else GILT if i > 5 else tile[1], 4)
    for q in (.12, .34): b = P(1, q, t + th); s.blade(b, b + o * th * 1.2 + V3(0, th * 3.4, 0), th * 1.1, th * .5, [GILTD, GILT], side=o, n=2)
    if E > 15: b = P(1, 0, -fh) + o * .2; s.lathe([(.5, b[1] - 1.7), (.42, b[1] - .9), (.12, b[1] - .3), (.05, b[1] + .2)], 5, GILTD, c=(b[0], 0, b[2]))        # chuông gió góc mái
    four(m, s)
def dougong(m, x, y, z, k=1.0, cols=(RED[1], GILTD, (58, 104, 98))):
    """Đấu củng ba lớp chìa dần ra ngoài, đỉnh ở y + 1.9k"""
    for q, (w, h, d) in enumerate(((1.0, .7, .9), (2.2, .6, 1.7), (3.4, .6, 2.6))): block(m, (x, y + (0, .7, 1.3)[q] * k, z + d * k / 2 - .15), (w * k, h * k, d * k), cols[q], 0, 1, top=False, bottom=True)
def arch_door(m, x, y, z, w, h, t=.7, d=.5, frame=STONE, inside=INK, point=0.0, n=8, leaf=None):
    """Khung vòm nổi ở mặt +Z, lòng tối; point > 0: vòm nhọn kiểu Chăm. leaf: màu cánh cửa đóng"""
    def ring(e):
        a = w / 2 + e; hs = h - w / 2; P = [(-a, 0)]
        for q in range(n + 1): g = math.pi * (1 - q / n); P.append((math.cos(g) * a, hs + math.sin(g) * a * (1 + point * (1 - abs(math.cos(g))) ** 2)))
        return P + [(a, 0)]
    A, O = ring(0), ring(t); V = lambda p, e: V3(x + p[0], y + p[1], z + e); mid = V3(x, y + h * .5, z)
    for i in range(len(A) - 1):
        a, b, o, q = A[i], A[i + 1], O[i], O[i + 1]; c = frame[i % 2]
        if np.linalg.norm(V(a, 0) - V(b, 0)) < 1e-6: continue
        face(m, [V(a, d), V(b, d), V(q, d), V(o, d)], c, (0, 0, 1)); g = V((np.add(a, b)) / 2, 0) - mid; face(m, [V(o, 0), V(q, 0), V(q, d), V(o, d)], frame[1], g); face(m, [V(a, 0), V(b, 0), V(b, d), V(a, d)], frame[2], -g)
    face(m, [V(p, .06) for p in A], inside, (0, 0, 1))
    if leaf:
        for s in (-1, 1):
            block(m, (x + s * w * .245, y, z + .08), (w * .44, (h - w / 2) * .98, .22), lambda f, j: leaf[1], .08, 1)
            for q in range(3): block(m, (x + s * w * .245, y + (h - w / 2) * (.06 + q * .32), z + .2), (w * .3, (h - w / 2) * .24, .22), lambda f, j: leaf[0] if f != 't' else leaf[2], .06, 1)
