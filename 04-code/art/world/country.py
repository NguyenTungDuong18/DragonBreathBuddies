"""Cụm mesh gộp theo bản đồ: làng chài, chợ nổi, giàn vó, ruộng bậc thang, dải núi xa. Vị trí đọc từ country.json (tools/country.luau).
Mỗi cụm đặt đúng hệ tọa độ thế giới, chỉ dời gốc: làng quanh Village (y = 0 là mặt nước), ruộng quanh TerraceSlope (y = 0 tuyệt đối), núi quanh tâm vịnh."""
import json, os
import arch, halls
from arch import *
from weather import fbm
D = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'country.json')))
BAMB = [(206, 178, 112), (170, 140, 84), (122, 96, 60)]; NET = (96, 128, 132); CLOTH = [(196, 72, 58), (226, 206, 168), (70, 118, 122)]
def log(m, a, b, r, col=WOOD, n=5): m.tube([V3(*a), V3(*b)], r, col if isinstance(col, tuple) else (lambda i, j: col[(i + j) % 2]), n)
def lantern(m, x, y, z, k=1.0): m.lathe([(.2, y + 1.9 * k), (.75 * k, y + 1.6 * k), (1.05 * k, y + .9 * k), (.8 * k, y + .2 * k), (.25, y)], 7, lambda i, j: (232, 96, 58) if i in (1, 2) else GILTD, c=(x, 0, z))
def jar(m, x, y, z, k, i=0): m.lathe([(.55 * k, y), (1.05 * k, y + .7 * k), (1.0 * k, y + 1.3 * k), (.5 * k, y + 1.8 * k), (.7 * k, y + 2.0 * k), (.3 * k, y + 1.9 * k)], 8, [(150, 82, 54), (122, 66, 46)] [i % 2], c=(x, 0, z))
def basket_boat(m, c, r, lean=0.0):
    """thuyền thúng: vành tre, lòng sâu"""
    k = M(); k.lathe([(r * .3, 0), (r * .8, r * .16), (r, r * .5), (r * 1.06, r * .66), (r * .94, r * .66), (r * .72, r * .24), (.05, r * .12)], 12, lambda i, j: BAMB[(i + j) % 2] if i != 3 else BAMB[2]); R = rotX(lean); m.join(k, R, c)
def net_sheet(m, a, b, sag, n=8, rows=3, col=NET):
    """lưới phơi trên sào từ a đến b: màn lưới mắt vuông bằng dây mảnh, có phao gỗ"""
    a, b = V3(*a), V3(*b); d = unit(b - a); w = unit(np.cross(d, (0, 1, 0))) * .05
    P = lambda i, j: lerp(a, b, i / n) - V3(0, sag * j / rows * (1 + .35 * math.sin(i * 1.7)), 0)
    for i in range(n + 1): face(m, [P(i, 0) - d * .06, P(i, 0) + d * .06, P(i, rows) + d * .06, P(i, rows) - d * .06], col, w); face(m, [P(i, 0) - d * .06, P(i, 0) + d * .06, P(i, rows) + d * .06, P(i, rows) - d * .06], col, -w)
    for j in range(1, rows + 1):
        for i in range(n):
            for s in (1, -1): face(m, [P(i, j), P(i + 1, j), P(i + 1, j) + V3(0, .13, 0), P(i, j) + V3(0, .13, 0)], col, w * s)
    for i in range(0, n + 1, 2): m.blob(P(i, rows), (.26, .2, .26), WOOD, i, .05, 5, 2)
def deck(m, w, d, y, k=0, th=.8):
    """sàn ván rời so le trên dầm và bó tre nổi"""
    n = max(4, round(w / 2.5)); b = w / n
    for i in range(n):
        e = rnd(k, i) * .7; x = -w / 2 + (i + .5) * b; h = th + rnd(k, i, 2) * .12; block(m, (x, y - th, (rnd(k, i, 3) - .5) * .5), (b * .94, h, d + e), lambda f, j, i=i: sh(WOOD[0 if f == 't' and i % 3 else 1], .86 + .2 * rnd(k, i, 5)), .08, 1, bottom=True)
def floats(m, w, d, y, r, n):
    for i in range(n): x = -w / 2 + r + (w - 2 * r) * i / (n - 1); log(m, (x, y, -d / 2 - 1), (x, y, d / 2 + 1), r, BAMB if i % 2 else BAMB[1:], 6)
def raft_house(v, tint):
    """nhà bè: bè tre, sàn ván, nhà gỗ trụ tròn, mái lá dày hai tầng dốc, hiên, lưới phơi, chum, thúng. Mặt tiền -Z, y = 0 là mặt nước"""
    arch.set_lod(0); m = M(); wall = [[(178, 132, 86), (150, 104, 68)], [(150, 122, 94), (124, 98, 74)], [(120, 134, 118), (98, 112, 100)]][tint - 1]; top = 1.9
    floats(m, 20, 24, .1, 1.15, 7); deck(m, 20, 24, top, v)
    for z in (-9, 0, 9): log(m, (-10.4, .95, z), (10.4, .95, z), .35, WOOD[2], 4)
    cx, cz, w, d, h = -2.5, 2.0, 11.0, 12.0, 7.4 + v * .5; x0, x1, z0, z1 = cx - w / 2, cx + w / 2, cz - d / 2, cz + d / 2
    for x in (x0, cx, x1):
        for z in (z0, z1): log(m, (x, top, z), (x, top + h + .4, z), .42, WOOD[1:], 6)
    for (ax, az, bx, bz, o) in ((x0, z0, x1, z0, (0, 0, -1)), (x0, z1, x1, z1, (0, 0, 1)), (x0, z0, x0, z1, (-1, 0, 0)), (x1, z0, x1, z1, (1, 0, 0))):
        n = 7
        for i in range(n):                                                                         # vách ván đứng chồng mí
            a, b = lerp(V3(ax, 0, az), V3(bx, 0, bz), i / n), lerp(V3(ax, 0, az), V3(bx, 0, bz), (i + 1) / n); q = V3(*o) * (.18 if i % 2 else 0); face(m, [a + q + V3(0, top, 0), b + q + V3(0, top, 0), b + q + V3(0, top + h, 0), a + q + V3(0, top + h, 0)], sh(wall[i % 2], .9 + .2 * rnd(v, i, ax)), o)
        for y in (top + 2.7, top + h - .3): log(m, (ax + o[0] * .25, y, az + o[2] * .25), (bx + o[0] * .25, y, bz + o[2] * .25), .2, WOOD[2], 4)
    def opening(x, y, z, w_, h_, o, lit):                                                          # cửa, cửa sổ chống: khung nổi, lòng tối hoặc ánh đèn
        t = V3(-o[2], 0, o[0]); c = V3(x, y, z) + V3(*o) * .3; U = V3(0, 1, 0)
        face(m, [c - t * w_ / 2, c + t * w_ / 2, c + t * w_ / 2 + U * h_, c - t * w_ / 2 + U * h_], (240, 180, 96) if lit else INK, o)
        for s in (-1, 1): log(m, c + t * s * w_ / 2, c + t * s * w_ / 2 + U * h_, .22, WOOD[1], 4)
        log(m, c - t * (w_ / 2 + .4) + U * h_, c + t * (w_ / 2 + .4) + U * h_, .26, WOOD[1], 4)
        if lit:
            log(m, c - t * w_ / 2, c + t * w_ / 2, .2, WOOD[1], 4); a = c + U * (h_ + .1); e = V3(*o) * 1.7 - U * .7                              # cánh chống xiên
            for s in (1, -1): face(m, [a - t * w_ / 2, a + t * w_ / 2, a + t * w_ / 2 + e, a - t * w_ / 2 + e], WOOD[1 if s > 0 else 2], V3(0, s, 0))
    opening(cx, top, z0, 3.2, 5.2, (0, 0, -1), False); opening(x1, top + 2.6, cz, 3.6, 2.4, (1, 0, 0), True); opening(x0, top + 2.6, cz + 1, 3.0, 2.2, (-1, 0, 0), True)
    r = M(); saddle_roof(r, d + 1.2, w + 2.6, 6.2 + v * .8, 0, 1.6, THATCH, 6, 1.4, 1.6, seed=v); m.join(r, rotY(math.pi / 2), (cx, top + h - .4, cz))      # mái lá dày, nóc dọc theo Z
    for s in (-1, 1):                                                                              # lớp lá viền mép mái xù xì
        for i in range(11): z = cz - 7.6 + i * 1.5; p = V3(cx + s * 7.7, top + h - .55 + .7 * ((z - cz) / 8) ** 2, z); m.blade(p, p + V3(s * .7, -1.5 - .7 * rnd(v, i, s), 0), .9, .3, THATCH[::-1], side=(0, 0, 1), n=2)
    hz = z0 - 4.4                                                                                  # hiên trước: mái vải trên hai cọc
    for x in (cx - 4.6, cx + 4.6): log(m, (x, top, hz), (x, top + 5.6, hz), .26, BAMB, 5)
    for i in range(6):
        xa, xb = cx - 5.4 + i * 1.8, cx - 5.4 + (i + 1) * 1.8; c = CLOTH[(i % 2) if v != 1 else 1 + i % 2]
        for (za, ya, zb, yb) in ((z0 - .1, top + h - .9, (z0 + hz) / 2, top + 5.5), ((z0 + hz) / 2, top + 5.5, hz - .6, top + 5.2)):
            for s in (1, -1): face(m, [V3(xa, ya, za), V3(xb, ya, za), V3(xb, yb, zb), V3(xa, yb, zb)], sh(c, 1 if s > 0 else .6), V3(0, s, -.2 * s))
        face(m, [V3(xa, top + 5.2, hz - .6), V3(xb, top + 5.2, hz - .6), V3((xa + xb) / 2, top + 4.3, hz - .65)], sh(c, .9), (0, 0, -1)); face(m, [V3(xa, top + 5.2, hz - .6), V3(xb, top + 5.2, hz - .6), V3((xa + xb) / 2, top + 4.3, hz - .65)], sh(c, .6), (0, 0, 1))
    for z in (-11, 11): log(m, (9, .5, z), (9, 8.6, z), .32, BAMB, 5)                                # hai cọc góc, sào phơi lưới
    log(m, (9, 8.2, -11.6), (9, 8.2, 11.6), .16, BAMB, 4); net_sheet(m, (9, 8.1, -7.5 + v * 2), (9, 8.1, 3.5 + v * 2), 4.6, 9, 4)
    log(m, (9, 7.6, -11), (6.6, 7.9, -11), .14, BAMB[1], 4); lantern(m, 6.8, 5.6, -11)
    for i in range(3 + v % 2): jar(m, 5.0 + (i % 2) * 1.9, top, 8.6 - i * 1.3, .95 + .3 * rnd(v, i), i)
    for i in range(3): block(m, (6.3, top + i * .55 * (i > 0), -3.5 + i * 2.3), (2.2, 1.6, 1.9), lambda f, j, i=i: WOOD[i % 2] if f != 't' else (120, 146, 132), .1, 1)                     # thùng cá
    if v == 0: basket_boat(m, (5.8, top + .1, -7.6), 2.3)
    elif v == 1: basket_boat(m, (3.6, top + 2.2, 8.9), 2.2, -1.25)
    else:
        for q in range(5): p = V3(4.9 + .8 * q, top + 4.2, 7.4); m.blade(p, p - V3(0, 1.9, 0), .45, .16, [(206, 214, 214), (150, 166, 170)], n=2)              # cá phơi
        log(m, (4.2, top + 4.3, 7.4), (9, top + 4.3, 7.4), .12, BAMB, 4); log(m, (4.2, top, 7.4), (4.2, top + 4.6, 7.4), .18, BAMB, 4)
    for q, (x, z) in enumerate(((-10.2, -8), (-10.2, 6), (10.2, 2))): m.blob((x, .7, z), (.9, 1.0, .9), [(92, 70, 54), (70, 54, 44), (50, 40, 36)], q, .05, 7, 3)               # lốp đệm mạn bè
    return m
def walk(m, w, k):
    """cầu ván: ván ngang so le trên hai dây dầm, cọc tre, dây lan can một bên, phao tre"""
    a, b = V3(w[0], 0, w[1]), V3(w[2], 0, w[3]); L = np.linalg.norm(b - a); t = unit(b - a); s = V3(-t[2], 0, t[0]); n = round(L / 1.5)
    for i in range(n):
        c = lerp(a, b, (i + .5) / n); y = 1.62 + .1 * rnd(k, i); hw = 1.75 + .25 * rnd(k, i, 1); e = t * (L / n * .45); q = [c - s * hw - e, c + s * hw - e, c + s * hw + e, c - s * hw + e]; col = sh(WOOD[0 if i % 3 else 1], .84 + .24 * rnd(k, i, 2))
        face(m, [p + V3(0, y, 0) for p in q], col, (0, 1, 0))
        for g in (-1, 1): face(m, [c + s * g * hw - e + V3(0, y, 0), c + s * g * hw + e + V3(0, y, 0), c + s * g * hw + e + V3(0, y - .35, 0), c + s * g * hw - e + V3(0, y - .35, 0)], WOOD[2], s * g)
    for g in (-1.3, 1.3): log(m, a + s * g + V3(0, 1.1, 0), b + s * g + V3(0, 1.1, 0), .28, WOOD[2], 4)
    np_ = max(2, round(L / 7)); P = []
    for i in range(np_ + 1):
        c = lerp(a, b, i / np_)
        for g in (-1, 1):
            h = 4.6 + .5 * rnd(k, i, g); p = c + s * g * 2.0; log(m, p + V3(0, -1.2, 0), p + V3(0, h if g > 0 else 2.4, 0), .24, BAMB, 5)
            if g > 0: P.append(p + V3(0, h - .3, 0))
        log(m, c - s * 2.6 + V3(0, .2, 0), c + s * 2.6 + V3(0, .2, 0), .7, BAMB, 6)
    for i in range(np_): p, q = P[i], P[i + 1]; m.tube([p, lerp(p, q, .5) - V3(0, .7, 0), q], .08, WOOD[1], 3)
def local(x, z): return x - D['village']['x'], z - D['village']['z']
def cluster(ids, walks):
    m = M()
    for i in ids: h = D['houses'][i]; x, z = local(h['x'], h['z']); m.join(raft_house(i % 3, h['tint']), rotY(h['yaw']), (x, 0, z))
    for k in walks: w = D['walks'][k]; walk(m, (*local(w[0], w[1]), *local(w[2], w[3])), k)
    return m
def market():
    """chợ nổi: một bè lớn, tám sạp, thảm giữa, cọc đèn, thuyền thúng neo quanh"""
    K = D['market']; m = M(); w, d = K['width'], K['depth']; floats(m, d, w, 0, 1.5, 6); m = like_turn(m); deck(m, w, d, 2.0, 9)
    for q in range(12): block(m, (-w / 2 + 6 + q * (w - 12) / 11, 2.0, 0), ((w - 8) / 12, .14, 6), lambda f, j, q=q: (150, 54, 48) if q % 2 else (176, 84, 58), 0, 1)
    for i in range(8):
        u = (i % 4 - 1.5) * 16; v = (-1 if i < 4 else 1) * 12; m.join(halls.market_stall(), rotY(0 if i < 4 else math.pi), (u, 2.0, v))
    ends = [(-w / 2 + 2, -d / 2 + 2), (0, -d / 2 + 2), (w / 2 - 2, -d / 2 + 2), (w / 2 - 2, d / 2 - 2), (0, d / 2 - 2), (-w / 2 + 2, d / 2 - 2)]
    for i, (x, z) in enumerate(ends):
        log(m, (x, -1, z), (x, 14, z), .42, BAMB, 6); x2, z2 = ends[(i + 1) % 6]; a, b = V3(x, 13.4, z), V3(x2, 13.4, z2); P = [lerp(a, b, t) - V3(0, 2.6 * math.sin(math.pi * t), 0) for t in np.linspace(0, 1, 7)]; m.tube(P, .08, WOOD[2], 3)
        for q in (1, 3, 5): lantern(m, P[q][0], P[q][1] - 2.3, P[q][2], 1.1)
    for i, (x, z) in enumerate(((-w / 2 - 3.5, 6), (w / 2 + 3.4, -8), (14, d / 2 + 3.6), (-12, -d / 2 - 3.4))): basket_boat(m, (x, -.3, z), 2.6)
    for i in range(6): jar(m, -w / 2 + 3 + (i % 3) * 2, 2.0, -d / 2 + 4 + (i // 3) * 2, 1.2, i)
    x, z = local(K['x'], K['z']); out = M(); out.join(m, rotY(K['yaw']), (x, 0, z)); return out
def like_turn(m): k = M(); k.join(m, rotY(math.pi / 2)); return k
def lift_net():
    """giàn vó khổng lồ cao 62: bốn chân tre bó, bốn gọng cong chụm đầu, lưới vuông võng xuống nước, chòi và trục quay kéo vó"""
    m = M(); H = 50.0; R = 25.0; hub = V3(0, H, 0)
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2; o = V3(math.cos(a), 0, math.sin(a)); s = V3(-o[2], 0, o[0]); foot = o * R * 1.28
        for g in (-1, 1):                                                                          # chân đôi, giằng chữ X
            m.tube([foot + s * g * 2.6 - V3(0, 4, 0), foot * .74 + s * g * 1.9 + V3(0, H * .34, 0), foot * .36 + s * g * 1.1 + V3(0, H * .72, 0), V3(0, H + 3, 0) + s * g * .6], [1.25, 1.05, .85, .6], lambda i, j: BAMB[(i + j) % 2], 6)
        for t in (.12, .3, .48, .66): p = lerp(foot, hub, t) ; w = 2.6 - 1.7 * t; log(m, p - s * (w + .5), p + s * (w + .5), .3, BAMB[2], 4); q = lerp(foot, hub, t + .17); log(m, p - s * w, q + s * w * .8, .2, BAMB[1], 4)
        n = 7; P = curve([hub - V3(0, 6, 0), o * R * .55 + V3(0, H - 5, 0), o * R * .98 + V3(0, H * .52, 0), o * R * 1.02 + V3(0, H * .34, 0)], n); m.tube(P, lambda t: .85 - .4 * t, lambda i, j: BAMB[i % 2], 6)     # gọng vó
    N = 14; W = R * 1.02 * math.sqrt(.5) * 1.0; yb = H * .34
    def Q(i, j): u, v = -1 + 2 * i / N, -1 + 2 * j / N; f = (1 - u * u) * (1 - v * v); e = max(abs(u), abs(v)); return V3(u * W * (1 - .06 * (1 - min(u * u, v * v))), yb - 13.5 * f ** .8 - 1.2 * (1 - (u * u * v * v)) * (e > .99), v * W * (1 - .06 * (1 - min(u * u, v * v))))
    for i in range(N + 1):                                                                         # mắt lưới: dây dẹt hai mặt
        for j in range(N):
            for a, b, o in ((Q(i, j), Q(i, j + 1), V3(.2, 0, 0)), (Q(j, i), Q(j + 1, i), V3(0, 0, .2))):
                k = 2.4 if i in (0, N) else 1
                for s in (1, -1): face(m, [a - o * k, a + o * k, b + o * k, b - o * k], (150, 158, 140) if i in (0, N) else (118, 140, 138), V3(0, s, 0))
    log(m, (0, H - 5, 0), (0, yb - 13, 0), .12, WOOD[2], 3)
    for i in range(5): m.blade((math.sin(i * 2.1) * 4, yb - 12.6, math.cos(i * 2.1) * 4), (math.sin(i * 2.1) * 4 + 1.8, yb - 12.1, math.cos(i * 2.1) * 4 + .8), .5, .35, [(214, 222, 224), (150, 168, 176)], n=3)         # cá mắc lưới
    h = M(); floats(h, 16, 16, .1, 1.1, 5); deck(h, 16, 16, 2.0, 4)                                 # bè chòi canh ở một góc, trục quay
    for x in (-4.4, 4.4):
        for z in (-4.4, 4.4): log(h, (x, 2, z), (x, 9, z), .34, BAMB, 5)
    r = M(); saddle_roof(r, 11, 10, 4.6, 0, 1.2, THATCH, 5, 1.4, 1.2); h.join(r, None, (0, 8.6, 0))
    log(h, (-6, 4.6, -7), (6, 4.6, -7), .7, WOOD, 8)
    for x in (-5, 0, 5):
        for q in range(4): a = q * math.pi / 2 + x; log(h, (x, 4.6, -7), (x, 4.6 + math.cos(a) * 3, -7 + math.sin(a) * 3), .2, BAMB[1], 4)
    for x in (-6, 6): log(h, (x, 2, -7), (x, 5.4, -7), .4, WOOD[1], 5)
    net_sheet(h, (7.4, 8, -7), (7.4, 8, 7), 4.2, 8, 3); lantern(h, -6.4, 5, 6.4, 1.2); m.join(h, None, (0, 0, -R * 1.42)); log(m, (0, 4.6, -R * 1.42 - 7), (0, H + 2, 0), .13, WOOD[2], 3)
    for i in range(5): a = i / 5 * 6.2832; m.blade((math.sin(a) * .5, H + 2, math.cos(a) * .5), (math.sin(a) * 2.2, H + 6.5, math.cos(a) * 2.2), .5, .25, BAMB[::-1], n=2)
    m.tube([V3(0, H, 0), V3(0, H + 12, 0)], [.45, .2], BAMB[1], 5)
    for i in range(5):                                                                             # cờ đuôi nheo
        xa, xb = i * 1.7, (i + 1) * 1.7; ya = lambda x: H + 9.6 + .5 * math.sin(x * .8); ha = lambda x: 2.1 * (1 - x / 9.5)
        for s in (1, -1): face(m, [V3(xa, ya(xa) - ha(xa), math.sin(xa * .6) * .5 + s * .08), V3(xb, ya(xb) - ha(xb), math.sin(xb * .6) * .5 + s * .08), V3(xb, ya(xb) + ha(xb), math.sin(xb * .6) * .5 + s * .08), V3(xa, ya(xa) + ha(xa), math.sin(xa * .6) * .5 + s * .08)], (196, 60, 46) if i % 2 else (222, 170, 70), V3(0, 0, s))
    return m
def village_far():
    m = M(); arch.set_lod(1)
    for h in D['houses']:
        x, z = local(h['x'], h['z']); k = M(); block(k, (0, 0, 0), (20, 1.9, 24), WOOD[1], 0, 1); block(k, (-2.5, 1.9, 2), (11, 7.6, 12), (160, 118, 78), 0, 1, top=False)
        a, b = V3(-10.4, 9.2, -6.6), V3(-10.4, 9.2, 10.6); c, d = V3(-2.5, 16.6, -7), V3(-2.5, 16.6, 11); e, f = V3(5.4, 9.2, -6.6), V3(5.4, 9.2, 10.6)
        face(k, [a, b, d, c], THATCH[1], (-1, 1, 0)); face(k, [e, f, d, c], THATCH[1], (1, 1, 0)); face(k, [a, e, c], WOOD[1], (0, 0, -1)); face(k, [b, f, d], WOOD[1], (0, 0, 1)); m.join(k, rotY(h['yaw']), (x, 0, z))
    for w in D['walks']: a, b = V3(*local(w[0], w[1]), 0), V3(*local(w[2], w[3]), 0); a, b = V3(a[0], 1.6, a[1]), V3(b[0], 1.6, b[1]); s = unit(np.cross(b - a, (0, 1, 0))) * 1.8; face(m, [a - s, a + s, b + s, b - s], WOOD[1], (0, 1, 0))
    K = D['market']; k = M(); block(k, (0, 0, 0), (K['width'], 2, K['depth']), WOOD[1], 0, 1)
    for i in range(8): u = (i % 4 - 1.5) * 16; v = (-1 if i < 4 else 1) * 12; block(k, (u, 9.2, v), (10.8, 1.2, 8), CLOTH[i % 2], 0, 1); block(k, (u, 2, v), (9.2, 3, 3), WOOD[1], 0, 1)
    m.join(k, rotY(K['yaw']), (*[local(K['x'], K['z'])[0], 0, local(K['x'], K['z'])[1]],)); return m
# ---------------- ruộng bậc thang ----------------
EARTH = [(134, 104, 74), (112, 86, 62), (90, 68, 50)]; GREEN = [(150, 186, 84), (116, 158, 66), (84, 124, 54)]; GOLD = [(226, 192, 98), (200, 160, 74), (150, 120, 58)]
def frame(p): return rotY(p['yaw']), V3(p['x'] - D['slope']['x'], 0, p['z'] - D['slope']['z'])
def blade2(m, b, tip, w, c, k, o):
    """lá lúa hai khúc: gốc tối, ngọn sáng ngả ra ngoài; chỉ một mặt, khóm ba lá quay ba hướng nên phía nào cũng thấy lá"""
    h = lerp(b, tip, .5) - o * .12; col = sh(c[k % 2], .92 + .16 * rnd(k, b[0], b[2]))
    f = V3(o[0], .4, o[2]); face(m, [b - w * .8, b + w * .8, h + w, h - w], mix(c[2], EARTH[2], .3), f); face(m, [h - w, h + w, tip], col, f)
def terrace(k):
    """một dải dọc sườn gồm tám thửa: bờ đất đắp gồ ghề có cỏ rủ, mặt ruộng, lúa cấy thành hàng. Mặt nước là Part phản chiếu (TerraceDress)"""
    m = M(); B = D['bank']
    for p in D['pieces'][k::8]:
        R, t = frame(p); L, d, y = p['len'], p['depth'], p['level']; q = M(); n = 9; sd = p['tread'] * 31 + k; xs = np.linspace(-L / 2, L / 2, n + 1); f = -d / 2
        J = lambda i, r: rnd(round((p['u'] + xs[i]) * 2), p['tread'], r) - .5                        # mép khớp giữa hai thửa kề
        prof = lambda i: [V3(xs[i], y - 4.6, f - .5 + J(i, 1) * .5), V3(xs[i], y - 2.4, f - .15 + J(i, 2) * .6), V3(xs[i], y - .5, f + J(i, 3) * .5), V3(xs[i], y + .38 + J(i, 4) * .3, f + .35 + J(i, 5) * .3), V3(xs[i], y + .32 + J(i, 6) * .2, f + B - .2), V3(xs[i], y - .55, f + B + .35)]
        A = [prof(i) for i in range(n + 1)]
        for i in range(n):
            for r in range(5): face(q, [A[i][r], A[i + 1][r], A[i + 1][r + 1], A[i][r + 1]], EARTH[(i + r) % 2 + (r == 0)] if r < 2 else mix(EARTH[1], GREEN[1], .35 + .5 * rnd(sd, i, r)) if r == 2 else GREEN[1 + (i + r) % 2], (0, .4, -1) if r < 3 else (0, 1, .5 if r == 4 else 0))
        C = GREEN if p['kind'] == 'green' else GOLD; wet = p['kind'] == 'water'
        for i in range(4):                                                                         # mặt bùn dưới lúa (dưới nước ở thửa ngập)
            xa, xb = -L / 2 + L * i / 4, -L / 2 + L * (i + 1) / 4; face(q, [V3(xa, y - (.75 if wet else .35), f + B), V3(xb, y - (.75 if wet else .35), f + B), V3(xb, y - (.75 if wet else .35), d / 2 + .4), V3(xa, y - (.75 if wet else .35), d / 2 + .4)], EARTH[2] if wet else mix(C[2], EARTH[2], .4), (0, 1, 0))
        def tuft(x, z, y0, h, c, s):
            for j in range(3):
                a = s * 6.28 + j * 2.1; o = V3(math.cos(a), 0, math.sin(a)); w = V3(-o[2], 0, o[0]) * .34; b = V3(x, y0, z); tip = b + o * h * .5 + V3(0, h * (.8 + .3 * rnd(s, j)), 0)
                blade2(q, b - o * .1, tip, w, c, j + int(s * 9), o)
        for i in range(13): x = -L / 2 + (i + rnd(sd, i)) * L / 13; tuft(x, f + .1 + .5 * rnd(sd, i, 2), y + .1, .9 + .7 * rnd(sd, i, 3), GREEN, rnd(sd, i, 4))                                  # cỏ rủ mép bờ
        nx, nz = (13, 3) if wet else (18, max(4, round((d - B) / 1.9)))
        if wet and (p['tread'] + k) % 2: nx = 0
        for i in range(nx):
            for j in range(nz):
                x = -L / 2 + (i + .5 + .4 * (rnd(sd, i, j) - .5)) * L / nx; z = f + B + .6 + (j + .5 + .4 * (rnd(sd, j, i, 7) - .5)) * (d - B - .8) / nz; tuft(x, z, y - (.7 if wet else .4), (1.3 if wet else 2.0) * (.8 + .4 * rnd(sd, i, j, 3)), GREEN if wet else C, rnd(sd, i, j, 5))
        if rnd(sd, 8) < .5: x = (rnd(sd, 9) - .5) * L * .7; q.blob((x, y - 1.6, f - .5), (1.4, 1.1, .9), [(128, 126, 114), (106, 104, 94), (82, 82, 74)], sd, .1, 7, 4)          # đá kè bờ
        m.join(q, R, t)
    return m
def terrace_far():
    m = M()
    for p in D['pieces']:
        R, t = frame(p); L, d, y = p['len'] / 2, p['depth'] / 2, p['level']; q = M(); c = {'water': (150, 182, 190), 'green': GREEN[1], 'gold': GOLD[1]}[p['kind']]
        face(q, [V3(-L, y + .2, -d + 1.2), V3(L, y + .2, -d + 1.2), V3(L, y + .2, d), V3(-L, y + .2, d)], c, (0, 1, 0)); face(q, [V3(-L, y + .3, -d), V3(L, y + .3, -d), V3(L, y + .3, -d + 1.2), V3(-L, y + .3, -d + 1.2)], GREEN[2], (0, 1, 0)); face(q, [V3(-L, y - 4.5, -d), V3(L, y - 4.5, -d), V3(L, y + .3, -d), V3(-L, y + .3, -d)], EARTH[1], (0, 0, -1)); m.join(q, R, t)
    return m
def paddy_patch(gold):
    """thửa lúa quanh thành 28 x 16: bờ đất thấp, hàng lúa dày; chân cắm sâu để khớp đất dốc nhẹ"""
    m = M(); C = GOLD if gold else GREEN; W, H = 14.0, 8.0
    for a, b in (((-W, -H), (W, -H)), ((W, -H), (W, H)), ((W, H), (-W, H)), ((-W, H), (-W, -H))): m.tube([lerp(V3(a[0], .1, a[1]), V3(b[0], .1, b[1]), q / 5) + V3((rnd(q, a[0]) - .5) * .4, rnd(q, a[1], 3) * .3, 0) for q in range(6)], .8, lambda i, j: mix(EARTH[1], GREEN[1], .5 * (j % 3 > 0)), 5)
    face(m, [V3(-W, .15, -H), V3(W, .15, -H), V3(W, .15, H), V3(-W, .15, H)], mix(C[2], EARTH[2], .4), (0, 1, 0))
    for i in range(24):
        for j in range(12):
            x, z = -W + .9 + (i + .4 * rnd(i, j)) * 1.13, -H + .9 + (j + .4 * rnd(j, i, 2)) * 1.22; h = 2.0 + .7 * rnd(i, j, 3); s = rnd(i, j, 5)
            for k in range(3):
                a = s * 6.28 + k * 2.1; o = V3(math.cos(a), 0, math.sin(a)); w = V3(-o[2], 0, o[0]) * .32; b = V3(x, .1, z); tip = b + o * h * .45 + V3(0, h, 0)
                blade2(m, b, tip, w, C, k + i, o)
    return m
# ---------------- núi xa: dải đá vôi Hạ Long ----------------
SKY = np.array([176, 200, 210.])
def range_strip(seed, r0, r1, hmin, hmax, count, haze, sides, rings):
    """một cung 45 độ quanh tâm vịnh: cụm trụ đá vôi vách đứng cao thấp đan nhau, mỗi trụ có vai thấp bám sườn; vách xám khía dọc, cây phủ ngọn và gờ; mờ dần theo lớp và về phía chân"""
    m = M(); rng = np.random.default_rng(seed); spec = []; peaks = rng.choice(count, max(2, count // 4), replace=False)
    for q in range(count):
        a = (-.5 + (q + .5 + rng.uniform(-.4, .4)) / count) * math.pi / 4; r = rng.uniform(r0, r1); h = hmax * rng.uniform(.72, 1) if q in peaks else hmin + (hmax * .5 - hmin) * rng.random() ** 1.3
        w = h * rng.uniform(.17, .27); spec.append((a, r, h, w))
        for _ in range(2 if h > hmax * .4 else 1): h2 = h * rng.uniform(.35, .72); spec.append((a + rng.choice((-1, 1)) * w * rng.uniform(.7, 1.4) / r, r + rng.uniform(-.8, .4) * w, h2, h2 * rng.uniform(.24, .4)))
    for q, (a, r, h, w) in enumerate(spec):
        k = sides if h > hmax * .3 else sides - 3; T = np.linspace(0, 1, rings if h > hmax * .3 else rings - 3) ** .9; T = np.r_[-.05, .015, .06, T[1:-1] * .93 + .06]; sharp = rng.uniform(1.5, 3.6); sq = rng.uniform(.75, 1.3); lean = rng.uniform(-.13, .13) * h; ph = rng.uniform(0, 6.28); cx, cz = math.sin(a) * r, math.cos(a) * r; P = []
        for i, t in enumerate(T):
            for j in range(k):
                b = ph + j / k * 6.2832; d = V3(math.cos(b), 0, math.sin(b)); g = fbm(np.array([[d[0] * 1.9 + q * 3.1, t * 3.4, d[2] * 1.9 + seed]]), 3)[0]; pr = (1.06 if t < .02 else .9 if t < .05 else (1 - max(0, t) ** sharp) ** .62 * (1.05 - .1 * t)) + (.045 * math.sin(t * 23 + q) if .1 < t < .85 else 0)
                rr = w * max(.08, pr) * (.45 + 1.1 * g + .1 * (j % 2)); P.append(V3(cx + d[0] * rr * sq + lean * t * math.cos(a), t * h + (g - .5) * h * .13 * (t > .1), cz + d[2] * rr / sq - lean * t * math.sin(a)))
        n = len(T); P.append(np.mean(P[-k:], 0) + V3(0, h * .03, 0)); F = []; C = []
        for i in range(n):
            for j in range(k):
                j2 = (j + 1) % k; A, B = i * k + j, i * k + j2
                for f in (((A, A + k, B + k), (A, B + k, B)) if i < n - 1 else ((A, len(P) - 1, B),)):
                    p = [P[x] for x in f]; nn = np.cross(p[1] - p[0], p[2] - p[0]); nn = nn / max(1e-9, np.linalg.norm(nn)); c = np.mean(p, 0); g = fbm((c * .03)[None], 5)[0]; st = fbm(np.array([[c[0] * .06, c[1] * .008, c[2] * .06]]), 9)[0]; y = c[1] / h
                    rock = np.array([158, 158, 150.]) * (.5 + .9 * st); tree = np.array([66, 88, 58.]) * (.75 + .6 * g); kk = np.clip((nn[1] * 1.3 + (g - .5) * 3.2 + (y - .72) * 1.1) * 2.4, 0, 1); col = rock * (1 - kk) + tree * kk
                    fog = haze + (1 - haze) * .6 * np.clip(1 - c[1] / (hmax * .3), 0, 1) ** 1.4; F.append(f); C.append(tuple(col * (1 - fog) + SKY * fog))
        m.add(P, F, C, False)
    return m
def village(*a): return lambda: cluster(*a)
_n = len(D['walks'])
JOBS = {
    'WorldVillageA': (village((0, 3, 4), (2, 3)), {}), 'WorldVillageB': (village((1, 5, 6), (0, 4, 5)), {}), 'WorldVillageC': (village((2, 7, 8), tuple(q for q in range(_n) if q not in (0, 2, 3, 4, 5))), {}),
    'WorldVillageMarket': (market, {}), 'WorldVillageFar': (village_far, {}), 'WorldLiftNet': (lift_net, {}),
    **{f'WorldTerrace{k + 1}': ((lambda k=k: terrace(k)), {}) for k in range(8)}, 'WorldTerraceFar': (terrace_far, {}), 'WorldPaddyGreen': (lambda: paddy_patch(False), {}), 'WorldPaddyGold': (lambda: paddy_patch(True), {}),
    'WorldFarA': (lambda: range_strip(11, 1580, 1760, 60, 260, 15, .2, 12, 11), {'smooth': True}), 'WorldFarB': (lambda: range_strip(23, 1580, 1780, 60, 310, 14, .22, 12, 11), {'smooth': True}),
    'WorldFarC': (lambda: range_strip(37, 1900, 2120, 120, 450, 14, .48, 10, 9), {'smooth': True}), 'WorldFarD': (lambda: range_strip(51, 2260, 2450, 200, 640, 13, .7, 9, 8), {'smooth': True}),
}
