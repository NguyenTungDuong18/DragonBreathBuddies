"""Nhóm công trình cao và lớn: tháp chùa 9 tầng, cổng thành, tường thành, chòi góc, tháp Chăm, hải đăng, tượng rồng, trống đồng đứng, đèn đá, cây thông."""
import arch
from arch import *
import drum

def oct_ring(r, y, n=8, a0=math.pi / 8): return [V3(math.sin(a0 + i / n * 6.2832) * r, y, math.cos(a0 + i / n * 6.2832) * r) for i in range(n)]
def brick_block(m, cx, cz, y0, w, d, h, cols=BRICK, bw=3.4, bh=1.7, trim=STONE, ch=0.0, seed=0, faces='fblr'):
    """Khối gạch: bốn mặt xây so le, đỉnh vát, bóng chân"""
    hx, hz = w / 2, d / 2
    if 'f' in faces: brick(m, V3(cx - hx, y0, cz + hz), (1, 0, 0), (0, 1, 0), w, h - ch, bw, bh, cols, (0, 0, 1), seed)
    if 'b' in faces: brick(m, V3(cx + hx, y0, cz - hz), (-1, 0, 0), (0, 1, 0), w, h - ch, bw, bh, cols, (0, 0, -1), seed + 1)
    if 'r' in faces: brick(m, V3(cx + hx, y0, cz + hz), (0, 0, -1), (0, 1, 0), d, h - ch, bw, bh, cols, (1, 0, 0), seed + 2)
    if 'l' in faces: brick(m, V3(cx - hx, y0, cz - hz), (0, 0, 1), (0, 1, 0), d, h - ch, bw, bh, cols, (-1, 0, 0), seed + 3)
    for fc, (p0, du, nrm, Lw) in (('f', ((cx - hx, cz + hz), (1, 0), (0, 0, 1), w)), ('b', ((cx + hx, cz - hz), (-1, 0), (0, 0, -1), w)), ('r', ((cx + hx, cz + hz), (0, -1), (1, 0, 0), d)), ('l', ((cx - hx, cz - hz), (0, 1), (-1, 0, 0), d))):
        if fc not in faces:                                                                  # mặt không xây gạch từng viên: một mảng gạch phẳng, vẫn tô rêu ở chân
            q = V3(p0[0], y0, p0[1]); e = V3(du[0], 0, du[1]) * Lw; face(m, [q, q + e, q + e + V3(0, h - ch, 0), q + V3(0, h - ch, 0)], cols[1], nrm)
    yt = y0 + h
    if ch > 0:
        for (a, b, o) in (((-hx, hz), (hx, hz), (0, 0, 1)), ((hx, hz), (hx, -hz), (1, 0, 0)), ((hx, -hz), (-hx, -hz), (0, 0, -1)), ((-hx, -hz), (-hx, hz), (-1, 0, 0))):
            face(m, [V3(cx + a[0], yt - ch, cz + a[1]), V3(cx + b[0], yt - ch, cz + b[1]), V3(cx + b[0] - np.sign(b[0]) * ch, yt, cz + b[1] - np.sign(b[1]) * ch), V3(cx + a[0] - np.sign(a[0]) * ch, yt, cz + a[1] - np.sign(a[1]) * ch)], trim[0], o)
        face(m, [V3(cx - hx + ch, yt, cz - hz + ch), V3(cx + hx - ch, yt, cz - hz + ch), V3(cx + hx - ch, yt, cz + hz - ch), V3(cx - hx + ch, yt, cz + hz - ch)], trim[0], (0, 1, 0))
    else: face(m, [V3(cx - hx, yt, cz - hz), V3(cx + hx, yt, cz - hz), V3(cx + hx, yt, cz + hz), V3(cx - hx, yt, cz + hz)], trim[0], (0, 1, 0))
def merlon(m, cx, y, cz, w, h, d, alongx, cols=BRICK, trim=STONE, slit=True):
    """Răng cưa thành có khe bắn tên thật: hai trụ, dầm đỉnh, lòng khe tối. Dài w theo x (alongx) hoặc theo z, dày d"""
    col = lambda f, j: cols[1] if f in 'fb' else cols[2] if f in 'lr' else trim[0]
    if LOD or not slit: block(m, (cx, y, cz), (w, h, d) if alongx else (d, h, w), col, .2, 1); return
    gap = max(.5, w * .2); pw = (w - gap) / 2; ty = y + h * .68
    for sg in (-1, 1):
        o = sg * (gap / 2 + pw / 2); block(m, (cx + o, y, cz) if alongx else (cx, y, cz + o), (pw, h, d) if alongx else (d, h, pw), col, 0, 1)
    block(m, (cx, ty, cz), (gap + .04, h * .32, d) if alongx else (d, h * .32, gap + .04), lambda f, j: trim[0] if f == 't' else cols[1], .12, 1)
    n = V3(0, 0, 1) if alongx else V3(1, 0, 0); e = V3(1, 0, 0) if alongx else V3(0, 0, 1)
    for sd in (-1, 1): face(m, [V3(cx, y + .1, cz) + e * gap / 2 * 0 - n * sd * d * .1 - e * gap / 2, V3(cx, y + .1, cz) - n * sd * d * .1 + e * gap / 2, V3(cx, ty, cz) - n * sd * d * .1 + e * gap / 2, V3(cx, ty, cz) - n * sd * d * .1 - e * gap / 2], INK, n * sd)
def merlons(m, P, step, w, h, d, cols=BRICK, y=0.0, trim=STONE, slit=True):
    """Hàng răng cưa dọc đoạn thẳng P[0]->P[1]"""
    a, b = np.asarray(P[0], float), np.asarray(P[1], float); L = np.linalg.norm(b - a); t = unit(b - a); n = int(round(L / step))
    for i in range(n):
        c = a + t * (L * (i + .5) / n); merlon(m, c[0], y, c[2], w, h, d, abs(t[0]) > .5, cols, trim, slit)

# ---------------- tháp chùa 9 tầng ----------------
def pagoda(lod=0):
    arch.set_lod(lod); m = M(); y = plinth(m, (0, 0, 0), 34, 34, [(1.6, 0), (1.6, 1.4), (1.6, 1.4)], STONE, .2, 1)      # bệ: mặt y = 4.8
    for i in range(9):
        rw = 27.0 - i * 2.35; bw = rw * .66; hb = 7.4 - i * .22; hr = 4.9 - i * .17
        brick_block(m, 0, 0, y, bw, bw, hb, BRICK, 4.6 - i * .25, 2.2 - i * .06, STONE, .35 if lod == 0 else 0, i, 'fblr' if lod == 0 else 'fb')
        if lod == 0:
            for sx in (-1, 1):
                for sz in (-1, 1): block(m, (sx * (bw / 2 - .1), y, sz * (bw / 2 - .1)), (1.0, hb, 1.0), stone_cols(STONE), .12, 1)      # trụ ốp góc
            for d, nrm in (((0, 1), (0, 0, 1)), ((0, -1), (0, 0, -1)), ((1, 0), (1, 0, 0)), ((-1, 0), (-1, 0, 0))):
                c = V3(d[0] * (bw / 2 + .06), y + hb * .56, d[1] * (bw / 2 + .06))
                if i == 0: door(m, V3(d[0] * (bw / 2 + .04), y, d[1] * (bw / 2 + .04)), (d[1] or 1, 0, -d[0]) if d[0] == 0 else (0, 0, d[0]), nrm, bw * .3, hb * .74, 2, RED) if d == (0, 1) else None
                if i > 0 or d != (0, 1): round_window(m, c, bw * .17, nrm, ring=GILT)
        ya, _ = roof(m, rw, rw, hr, 0, y0=y + hb - .2, curl=1.0, tile=TILE, colw=3.4 if lod == 0 else 9, rows=3 if lod == 0 else 1, seed=i, horns=True, ridge=False)
        y = ya + .3
    finial(m, (0, y - .2, 0), 15.5, 1.5)
    return norm(finish(m, 3.8, .6, 2, .0), h=110)
# ---------------- cổng thành ----------------
def gate_grand(lod=0):
    arch.set_lod(lod); m = M(); D = 22.0; hd = D / 2; H = 32.0
    for sx in (-1, 1):                                                                         # hai trụ cổng gạch trên chân đá
        x0 = sx * 30; brick_block(m, x0, 0, 3.2, 30, D, H - 3.2, BRICK, 5.0, 2.5, STONE, .3 if lod == 0 else 0, 4 + sx, 'fb')
        block(m, (x0, 0, 0), (31.2, 3.2, D + 1.2), stone_cols(STONE), .3, 1)
        for xq, sq in ((x0 + 15, 1), (x0 - 15, -1)):
            for zq, szq in ((hd, 1), (-hd, -1)): quoins(m, xq, zq, 3.4, 28.4, (1 if xq > 0 else -1), szq, (2.6, 2.4))
        grass(m, [V3(x0 + k * 6.5 - 13 + rnd(k, sx) * 1.2, .2, hd + .8) for k in range(5)], 1.8, sx + 5)
        for kk in range(3): vine(m, V3(x0 - 12 + kk * 11 + 2 * sx, 31.8, hd + .05), 9 + 5 * rnd(kk, sx), kk + sx)
        face(m, [V3(sx * 15, 0, -hd), V3(sx * 15, 0, hd), V3(sx * 15, 30, hd), V3(sx * 15, 30, -hd)], STONE[1], V3(-sx, 0, 0))
    block(m, (0, 30, 0), (30.4, 4.0, D), lambda f, j: BRICK[0] if f in 'fb' else STONE[1], .0, 1)                                             # dầm trên lối đi
    face(m, [V3(-15, 30, -hd), V3(15, 30, -hd), V3(15, 30, hd), V3(-15, 30, hd)], STONE[2], (0, -1, 0))
    block(m, (0, H - .2, 0), (92, 1.8, D + 2.2), lambda f, j: STONE[0] if f == 't' else STONE[1], .3, 1)                                      # gờ mái đua
    block(m, (0, 34.2, 0), (92, .8, D + 3), lambda f, j: GILTD if f in 'fb' else STONE[1], 0, 1)
    block(m, (0, 31.0, hd - .1), (13.4, 3.4, .9), lambda f, j: RED[1] if f == 'f' else WOOD[2], 0, 1)                                           # bảng hiệu son thếp vàng
    block(m, (0, 31.4, hd + .4), (11.6, 2.6, .4), lambda f, j: RED[0] if f == 'f' else GILT, 0, 1)
    door(m, V3(-14.9, 0, 0), (0, 0, 1), (1, 0, 0), 9, 26, 2, RED); door(m, V3(14.9, 0, 0), (0, 0, -1), (-1, 0, 0), 9, 26, 2, RED)       # hai cánh cổng mở áp vào vách lối đi
    for sx in (-1, 1):                                                                                                                         # trụ ốp, gờ ngang, cờ hiệu trên hai trụ cổng
        for kx in (-9.5, 0, 9.5): block(m, (sx * 30 + kx, 3.2, hd + .35), (2.6, 28.6, .8), lambda f, j: STONE[0] if f in 'ft' else STONE[1], .12, 1)
        block(m, (sx * 30, 17.4, hd + .2), (31, .9, .6), lambda f, j: STONE[0] if f in 'ft' else STONE[1], .1, 1)
        for kx in (-5, 5):
            block(m, (sx * 30 + kx, 18.4, hd + .5), (4.0, 9.6, .2), lambda f, j: RED[1] if f == 'f' else RED[2], 0, 1); block(m, (sx * 30 + kx, 18.4, hd + .62), (3.2, 8.8, .1), lambda f, j: RED[0] if f == 'f' else GILT, 0, 1)
    yt = 35.0                                                                                                                                  # sân thượng và lầu cổng
    for z in (-hd + .6, hd - .6):
        for sx in (-1, 1): merlons(m, [(sx * 45.4, 0, z), (sx * 4.6, 0, z)], 4.6, 2.8, 2.2, 1.2, BRICK, yt, slit=False)
    for x in (-24, -12, 0, 12, 24):
        for z in (-5.4, 5.4): column(m, x, z, yt, 7.8, 1.05, 8 if lod == 0 else 4)
    y1 = yt + 7.8
    wall = lambda x0, z0, x1, z1, y0, y1_: [face(m, [V3(x0, y0, z0), V3(x1, y0, z1), V3(x1, y1_, z1), V3(x0, y1_, z0)], LIME[0 if k else 1], o) for k, o in enumerate((np.cross(V3(x1 - x0, 0, z1 - z0), (0, 1, 0)), -np.cross(V3(x1 - x0, 0, z1 - z0), (0, 1, 0))))]
    wall(-24, -5.4, 24, -5.4, yt, y1); [wall(sx * 24, -5.4, sx * 24, 5.4, yt, y1) for sx in (-1, 1)]
    for xd in (-12, 0, 12): door(m, (xd, yt, 5.5), (1, 0, 0), (0, 0, 1), 8.8, 7.0, 2, RED)
    for x in (-24, -12, 0, 12, 24): bracket(m, (x, y1 - .3, 5.8), (x, y1 + 1.6, 9.6), .7, .55, WOOD, GILT); bracket(m, (x, y1 - .3, -5.8), (x, y1 + 1.6, -9.6), .7, .55, WOOD, GILT)
    ya, _ = roof(m, 62, 22, 8.0, 19, y0=y1 + .3, curl=1.0, tile=TILE, colw=3.2 if lod == 0 else 12, seed=1, orn=True, dragon_r=.8)
    for x in (-5, 5):
        for z in (-3, 3): column(m, x, z, ya - .6, 3.8, .7, 6 if lod == 0 else 4)
    block(m, (0, ya - .6, 0), (13.2, 4.0, 8.2), lambda f, j: LIME[1] if f != 't' else LIME[0], 0, 1)
    for s in (-1, 1): round_window(m, (0, ya + 1.4, s * 4.15), 1.3, (0, 0, s))
    yb, _ = roof(m, 19, 14, 5.6, 4.6, y0=ya + 3.0, curl=1.0, tile=TILE, colw=3.0 if lod == 0 else 12, seed=2, orn=lod == 0, dragon_r=.55)
    for sx in (-1, 1):                                                                                                                         # hai lầu bên
        px = sx * 38
        for dx in (-3.4, 3.4):
            for dz in (-3.4, 3.4): column(m, px + dx, dz, yt, 5.2, .7, 6 if lod == 0 else 4)
        block(m, (px, yt, 0), (7.4, 4.8, 7.4), lambda f, j: LIME[1] if f != 't' else LIME[0], 0, 1)
        roof_at(m, px, yt + 5.2, 0, 17.6, 15.6, 6.0, 2.4, curl=1.0, tile=TILE, colw=3.2, seed=3 + sx)
    return norm(finish(m, 4.6, .55, 3, .0), w=90, h=60)
# ---------------- tường thành ----------------
def wall_seg(lod=0):
    arch.set_lod(lod); m = M(); L = 40.0; hw = 4.0; ytop = 16.2
    for sd in (-1, 1):                                                                                                                          # mặt ngoài / trong: chân đá, thân gạch
        z = sd * hw; o = V3(-L / 2, 0, z); out = V3(0, 0, sd)
        for i in range(10 if lod == 0 else 2):
            xa = -L / 2 + i * L / (10 if lod == 0 else 2); xb = xa + L / (10 if lod == 0 else 2); c = STONE[i % 2] if lod == 0 else STONE[0]
            face(m, [V3(xa, 0, z), V3(xb, 0, z), V3(xb, 3.2, z - sd * .4), V3(xa, 3.2, z - sd * .4)], c if i % 3 else STONE[1], out)
        brick(m, V3(-L / 2, 3.2, z - sd * .4), (1, 0, 0), (0, 1, 0), L, 12.0, 2.4, 1.2, BRICK, (0, 0, sd), 3 + sd)
        face(m, [V3(-L / 2, 15.2, z - sd * .4), V3(L / 2, 15.2, z - sd * .4), V3(L / 2, 16.2, z + sd * .5), V3(-L / 2, 16.2, z + sd * .5)], STONE[0], V3(0, 1, sd * .5))        # gờ mái đua
        face(m, [V3(-L / 2, 16.2, z + sd * .5), V3(L / 2, 16.2, z + sd * .5), V3(L / 2, 16.2, z - sd * 1.4), V3(-L / 2, 16.2, z - sd * 1.4)], STONE[0], (0, 1, 0))
    face(m, [V3(-L / 2, 16.2, -hw + 1.4), V3(L / 2, 16.2, -hw + 1.4), V3(L / 2, 16.2, hw - 1.4), V3(-L / 2, 16.2, hw - 1.4)], sh(STONE[1], 1.02), (0, 1, 0))                        # mặt đi trên tường
    for sd in (-1, 1):                                                                                                                          # lan can: bên ngoài có răng cưa, bên trong thấp
        z = sd * (hw - .55)
        if sd > 0:
            for i in range(10): merlon(m, -18 + i * 4, 16.2, z, 2.6, 2.6, 1.2, True)
            block(m, (0, 16.2, z), (L, 1.0, 1.1), lambda f, j: BRICK[1] if f in 'fb' else STONE[0], 0, 1)
        else: block(m, (0, 16.2, z), (L, 1.1, 1.1), lambda f, j: BRICK[1] if f in 'fb' else STONE[0], .15, 1)
    if lod == 0:
        for xc in (-10, 10):                                                                                                                    # khe bắn tên
            face(m, [V3(xc - .3, 6.6, hw + .02 - .4), V3(xc + .3, 6.6, hw + .02 - .4), V3(xc + .3, 10.4, hw + .02 - .4), V3(xc - .3, 10.4, hw + .02 - .4)], INK, (0, 0, 1))
            m.blob((xc, 12.4, hw + .5), (.8, .6, 1.2), STONE, 3, .06, 5, 2); m.tube([V3(xc, 12.0, hw - .2), V3(xc, 11.6, hw + 1.6)], [.45, .35], STONE[1], 5)   # máng thoát nước đầu thú
        block(m, (0, 3.2, hw + .1), (3.6, 12.6, 1.0), lambda f, j: STONE[0] if f in 'ft' else STONE[1], .15, 1)                                # trụ ốp giữa đoạn
        block(m, (0, 3.2, -hw - .1), (3.6, 12.6, 1.0), lambda f, j: STONE[0] if f in 'bt' else STONE[1], .15, 1)
    if lod == 0:
        for sd in (-1, 1): grass(m, [V3(-18 + k * 4.2 + rnd(k, sd) * 1.5, 0, sd * (hw + .45)) for k in range(10)], 1.5, 3 + sd)
        for k, xv in enumerate((-14.5, -3.8, 7.2, 16.6)): vine(m, V3(xv, 15.2, hw - .4), 6 + 4 * rnd(k, 1), k)
    return finish(m, 6.5, .75, 4, .0)
def wall_tower(lod=0):
    arch.set_lod(lod); m = M(); S = 16.0
    block(m, (0, 0, 0), (S, 3.4, S), stone_cols(STONE), .3, 1)
    brick_block(m, 0, 0, 3.4, S - 1.2, S - 1.2, 16.4, BRICK, 2.4, 1.2, STONE, .4 if lod == 0 else 0, 7)
    for sx in (-1, 1):
        for sz in (-1, 1): quoins(m, sx * (S / 2 - .6), sz * (S / 2 - .6), 3.4, 16.4, sx, sz, (1.5, 1.2))
    if lod == 0:
        for k, (gx, gz) in enumerate(((-7, 8.4), (0, 8.4), (7, 8.4), (-7, -8.4), (7, -8.4), (8.4, 0), (-8.4, 0))): grass(m, [V3(gx + rnd(k, 1) - .5, .2, gz + rnd(k, 2) - .5)], 1.6, k)
        for k, (gx, gz, o) in enumerate(((-3.5, 6.8, (0, 0, 1)), (4.5, 6.8, (0, 0, 1)), (6.8, -2, (1, 0, 0)))): vine(m, V3(gx, 19.2, gz), 8 + 3 * k, k, o)
    if lod == 0:
        for d, n in (((0, 1), (0, 0, 1)), ((0, -1), (0, 0, -1)), ((1, 0), (1, 0, 0)), ((-1, 0), (-1, 0, 0))):
            for k in (-3.2, 0, 3.2):
                n = V3(*n); c = V3(d[0] * (S / 2 - .55) + (k if d[0] == 0 else 0), 9.6, d[1] * (S / 2 - .55) + (k if d[1] == 0 else 0)); e = unit(np.cross(V3(0, 1, 0), n)); u = V3(0, 1, 0)
                face(m, [c - e * .28 - u * 1.9 + n * .03, c + e * .28 - u * 1.9 + n * .03, c + e * .28 + u * 1.9 + n * .03, c - e * .28 + u * 1.9 + n * .03], INK, n)
    block(m, (0, 19.8, 0), (S - .2, 1.6, S - .2), lambda f, j: STONE[0] if f == 't' else STONE[1], .3, 1)
    for x in (-5.2, 5.2):
        for z in (-5.2, 5.2): column(m, x, z, 21.2, 6.0, .75, 6 if lod == 0 else 4)
    for sd in (-1, 1):
        face(m, [V3(-5.2, 21.2, sd * 5.2), V3(5.2, 21.2, sd * 5.2), V3(5.2, 26.4, sd * 5.2), V3(-5.2, 26.4, sd * 5.2)], LIME[1], V3(0, 0, sd)); face(m, [V3(sd * 5.2, 21.2, -5.2), V3(sd * 5.2, 21.2, 5.2), V3(sd * 5.2, 26.4, 5.2), V3(sd * 5.2, 26.4, -5.2)], LIME[1], V3(sd, 0, 0))
        door(m, (0, 21.2, 5.3), (1, 0, 0), (0, 0, 1), 4.0, 4.6, 2, RED) if sd > 0 else None
        round_window(m, (sd * 5.3, 24.0, 0), 1.2, (sd, 0, 0)) if lod == 0 else None
    for sx in (-1, 1): merlons(m, [(sx * 7.6, 0, -7.2), (sx * 7.6, 0, 7.2)], 3.6, 1.2, 2.0, 2.0, BRICK, 21.4, slit=False)
    ya, _ = roof(m, 16, 16, 5.8, 0, y0=26.2, curl=1.0, tile=TILE, colw=3.0 if lod == 0 else 8, seed=5, horns=True, ridge=False)
    finial(m, (0, ya - .1, 0), 3.6, .9)
    return norm(finish(m, 5.0, .6, 5, .0), w=16, h=34, d=16)
# ---------------- tháp Chăm ----------------
def cham_tower(lod=0):
    arch.set_lod(lod); m = M(); B = BRICKC
    y = plinth(m, (0, 0, 0), 20, 20, [(1.4, 0), (1.4, 1.0), (1.4, 1.0)], [(214, 176, 126), (186, 148, 104), (150, 118, 86)], .2, 1)
    tiers = [(14.2, 13.0), (11.0, 9.4), (8.2, 7.4), (5.6, 5.0)]
    def mini(cx, cz, yy, s):                                                                                                                      # tháp nhỏ trang trí bốn góc
        for k in range(3): block(m, (cx, yy + k * s * .55, cz), (s * (1 - .28 * k), s * .55, s * (1 - .28 * k)), lambda f, j, k=k: B[k % 2] if f != 't' else STONE[0], .06, 1)
        m.lathe([(s * .16, yy + s * 1.65), (s * .22, yy + s * 1.9), (.03, yy + s * 2.4)], 5, GILT, c=(cx, 0, cz))
    for i, (w, h) in enumerate(tiers):
        brick(m, V3(-w / 2, y, w / 2), (1, 0, 0), (0, 1, 0), w, h, 4.2, 2.0, B, (0, 0, 1), i) if lod == 0 else face(m, [V3(-w / 2, y, w / 2), V3(w / 2, y, w / 2), V3(w / 2, y + h, w / 2), V3(-w / 2, y + h, w / 2)], B[1], (0, 0, 1))
        for (o, u, n) in ((V3(w / 2, y, w / 2), (0, 0, -1), (1, 0, 0)), (V3(w / 2, y, -w / 2), (-1, 0, 0), (0, 0, -1)), (V3(-w / 2, y, -w / 2), (0, 0, 1), (-1, 0, 0))):
            brick(m, o, u, (0, 1, 0), w, h, 4.2, 2.0, B, n, i + 5) if lod == 0 else face(m, [o, o + unit(u) * w, o + unit(u) * w + V3(0, h, 0), o + V3(0, h, 0)], B[1], n)
        for sx in (-1, 1):                                                                                                                       # trụ ốp bằng sa thạch ở góc và giữa mặt
            for sz in (-1, 1): block(m, (sx * w / 2, y, sz * w / 2), (1.1, h, 1.1), stone_cols([(226, 186, 136), (200, 160, 112), (160, 124, 90)]), .12, 1)
        if lod == 0:
            for d, n in (((0, 1), (0, 0, 1)), ((0, -1), (0, 0, -1)), ((1, 0), (1, 0, 0)), ((-1, 0), (-1, 0, 0))):
                n = V3(*n); c = V3(d[0] * (w / 2 + .04), y + h * .5, d[1] * (w / 2 + .04)); e = unit(np.cross(V3(0, 1, 0), n)); uu = V3(0, 1, 0)
                aw, ah = w * .17, h * .36                                                                                                         # cửa giả vòm nhọn bậc thang
                arch_pts = [c - e * aw - uu * ah]; arch_pts += [c + e * aw * math.cos(t) * 1.0 + uu * (ah * (.1 + .9 * math.sin(t)) ** .9) for t in np.linspace(math.pi, 0, 9)] + [c + e * aw - uu * ah]
                face(m, [p + n * .04 for p in arch_pts], (88, 44, 38) if (i > 0 or d != (0, 1)) else INK, n)
                if i == 0 and d == (0, 1): block(m, (0, y, w / 2 + 1.0), (aw * 3.2, h * .5, 2.0), stone_cols([(226, 186, 136), (200, 160, 112), (160, 124, 90)]), .2, 1)
        yt = y + h
        block(m, (0, yt, 0), (w + 1.2, .9, w + 1.2), lambda f, j: (226, 186, 136) if f == 't' else (190, 150, 104), .25, 1)
        block(m, (0, yt + .9, 0), (w + .2, .45, w + .2), lambda f, j: GILTD if f != 't' else (226, 186, 136), 0, 1)
        if lod == 0:
            for sx in (-1, 1):
                for sz in (-1, 1): mini(sx * (w / 2 - .5), sz * (w / 2 - .5), yt + 1.35, 1.7 - i * .15)
        y = yt + 1.35
    prof = [(1.9, y), (2.5, y + 1.0), (2.8, y + 2.2), (2.0, y + 3.6), (1.1, y + 4.6)]
    lathe_open(m, prof, 8, lambda i, j: B[0] if j % 2 else B[1], (0, 0, 0))
    m.lathe([(1.1, y + 4.6), (1.5, y + 5.0), (1.0, y + 6.0), (.7, y + 7.2), (1.0, y + 7.8), (.05, y + 10.8)], 8, lambda i, j: GILT if i else GILTD)
    return norm(finish(m, 3.8, .55, 6, .15), w=20, h=58, d=20)
# ---------------- hải đăng ----------------
def lighthouse(lod=0):
    arch.set_lod(lod); m = M(); n = 8
    block(m, (0, 0, 0), (19.0, 1.8, 19.0), stone_cols(STONE), .4, 1)
    lathe_open(m, [(8.6, 1.8), (8.6, 4.2), (7.6, 4.6)], 8, lambda i, j: STONE[1 + j % 2], phase=.5)
    prof = [(7.4, 4.6), (6.6, 20), (5.9, 38), (5.4, 52), (5.0, 60.0)]
    for band in range(len(prof) - 1):
        (r0, y0), (r1, y1) = prof[band], prof[band + 1]; nb = 3 if lod == 0 else 1
        for q in range(nb):
            ya, yb = y0 + (y1 - y0) * q / nb, y0 + (y1 - y0) * (q + 1) / nb; ra, rb = r0 + (r1 - r0) * q / nb, r0 + (r1 - r0) * (q + 1) / nb
            c = BRICK[0] if (band + q) % 2 else (250, 240, 220)
            for j in range(n):
                a0, a1 = (j + .5) / n * 6.2832, (j + 1.5) / n * 6.2832; P = [V3(math.sin(a0) * ra, ya, math.cos(a0) * ra), V3(math.sin(a1) * ra, ya, math.cos(a1) * ra), V3(math.sin(a1) * rb, yb, math.cos(a1) * rb), V3(math.sin(a0) * rb, yb, math.cos(a0) * rb)]
                face(m, P, c if j % 2 == 0 else sh(c, .93), V3(math.sin((a0 + a1) / 2), 0, math.cos((a0 + a1) / 2)))
    if lod == 0:
        for k, yy in enumerate((11, 24, 37, 50)):
            r = 7.4 - (yy - 4.6) * .0475
            for j in range(0, n, 2):
                a = (j + 1) / n * 6.2832; c = V3(math.sin(a) * (r + .05), yy, math.cos(a) * (r + .05)); nn = V3(math.sin(a), 0, math.cos(a)); e = unit(np.cross(V3(0, 1, 0), nn))
                face(m, [c - e * .55 - V3(0, 1.2, 0), c + e * .55 - V3(0, 1.2, 0), c + e * .55 + V3(0, 1.0, 0), c - e * .55 + V3(0, 1.0, 0)], INK, nn)
        door(m, V3(0, 4.2, 7.4), (1, 0, 0), (0, 0, 1), 3.4, 5.6, 2, RED)
    lathe_open(m, [(6.6, 59.0), (7.6, 60.0), (8.4, 60.8), (8.4, 61.2)], 16 if lod == 0 else 8, lambda i, j: STONE[0] if i else STONE[2], phase=.5, caps=False)     # ban công
    face(m, [V3(math.sin(i / 16 * 6.2832) * 8.4, 61.2, math.cos(i / 16 * 6.2832) * 8.4) for i in range(16)], STONE[1], (0, 1, 0))
    if lod == 0:
        for i in range(16): a = i / 16 * 6.2832; block(m, (math.sin(a) * 8.2, 61.2, math.cos(a) * 8.2), (.5, 2.0, .5), stone_cols(STONE), 0, 1)
        m.tube([V3(math.sin(i / 16 * 6.2832) * 8.2, 63.1, math.cos(i / 16 * 6.2832) * 8.2) for i in range(17)], .2, RED[1], 4)
    for j in range(n):                                                                                                      # phòng đèn sáng
        a0, a1 = (j + .5) / n * 6.2832, (j + 1.5) / n * 6.2832; r = 5.2
        P = [V3(math.sin(a0) * r, 61.2, math.cos(a0) * r), V3(math.sin(a1) * r, 61.2, math.cos(a1) * r), V3(math.sin(a1) * r, 68.6, math.cos(a1) * r), V3(math.sin(a0) * r, 68.6, math.cos(a0) * r)]
        face(m, P, (255, 240, 170), V3(math.sin((a0 + a1) / 2), 0, math.cos((a0 + a1) / 2)))
        m.tube([V3(math.sin(a0) * (r + .15), 61.2, math.cos(a0) * (r + .15)), V3(math.sin(a0) * (r + .15), 68.6, math.cos(a0) * (r + .15))], .28, GILTD, 4)
    m.lathe([(8.0, 68.6), (6.2, 69.4), (3.4, 74.0), (1.2, 77.4), (.2, 78.4)], 8, lambda i, j: RED[j % 2 and 1 or 0] if i < 3 else GILT, phase=.5)
    m.lathe([(.3, 78.0), (.9, 78.6), (.2, 79.4)], 6, GILT); m.tube([V3(0, 78.4, 0), V3(0, 81.0, 0)], .12, GILTD, 4)
    return norm(finish(m, 3.6, .5, 7, .0), h=80)
# ---------------- tượng rồng Lý/Trần ----------------
def dragon_statue(lod=0):
    arch.set_lod(lod); m = M()
    y = plinth(m, (0, 0, 0), 24, 24, [(1.6, 0), (1.6, 1.4), (1.6, 1.4)], STONE, .2, 1)
    m.lathe([(8.6, y), (9.2, y + .8), (8.4, y + 1.8), (7.0, y + 2.4)], 12, lambda i, j: STONE[1] if i == 0 else STONE[0], phase=.5)       # chân tảng sen
    for ring, (n, r, hgt, w) in enumerate(((12, 8.4, 2.2, 2.4), (12, 6.8, 3.4, 2.0))):
        for i in range(n):
            a = (i + ring * .5) / n * 6.2832; o = V3(math.sin(a), 0, math.cos(a)); m.blade(o * (r - 1.4) + V3(0, y + 1.4 + ring * 1.2, 0), o * (r + .6) + V3(0, y + 2.0 + hgt + ring * 1.2, 0), w, .5, [STONE[2], STONE[1], STONE[0]], side=np.cross(o, (0, 1, 0)), bend=o * .7, n=2)
    y0 = y + 4.2
    m.tube(curve([(0, y + 2.2, -1), (.5, y0 + 12, -.6), (-.5, y0 + 26, 0), (0, y0 + 36, 2.5)], 8), lambda t: 2.9 - 1.4 * t, lambda i, j: STONE[1] if (i + j) % 2 else STONE[2], 8)       # trụ đá giữa: thân rồng quấn sát trụ, đuôi nằm trên đài sen
    P = curve([(8.2, y + 3.0, 3.4), (6.6, y + 3.8, -3.6), (-4.6, y0 + 3.2, -2.4), (4.6, y0 + 10, 1.6), (-4.6, y0 + 18, 2.2), (4.4, y0 + 26, 1.8), (-3.4, y0 + 33, 2.6), (0.4, y0 + 38.4, 8.0), (.4, y0 + 41.0, 12.4), (0, y0 + 40.4, 16.0)], 56 if lod == 0 else 22)
    dragon(m, P, 3.0, cols=STONE, crest=[JADE[0], JADE[1], JADE[2]], eye=GILT, n=8, pearl=True)
    if lod == 0:
        for q, t in enumerate((.18, .32, .5, .66)):                                                                         # bốn chân có vuốt
            p = P[int(t * (len(P) - 1))]; s = 1 if q % 2 else -1; dr = unit(V3(s * 1, -.35, .7)); e = p + dr * 6.0
            m.tube(curve([p, lerp(p, e, .5) + V3(0, 1.3, 0), e], 5), [1.5, 1.3, .95, .8, .75], STONE[1 + q % 2 * 0], 6)
            for c in (-1, 0, 1): m.blade(e, e + dr * 1.5 + V3(c * .6, -1.0, .5 * abs(c)), .5, .3, [STONE[0], WHITE], n=2)
        for i in range(5):                                                                                                  # mây cuộn quanh gốc tượng
            a = i / 5 * 6.2832 + .4; m.blob((math.sin(a) * 9.2, y + 3.0 + (i % 2) * 1.2, math.cos(a) * 9.2), (3.4, 1.3, 3.0), [(244, 252, 252), (212, 232, 240), (176, 208, 226)], i, .06, 7, 3)
        for k in range(10): a = -1.5 + k * .3; m.blade(V3(0, y0 + 40.0, 14.6), V3(math.sin(a) * 5.4, y0 + 40.0 + math.cos(a) * 5.4 + 2.4, 13.6), 1.5, .4, [GILTD, GILT, (255, 236, 160)], bend=(0, 0, -.8), side=(0, 0, 1), n=3)  # hào quang sau đầu
    return norm(finish(m, 3.6, .5, 8, .1), h=60, w=24, d=24, keep_xz=True)
# ---------------- trống đồng đứng ----------------
def drum_monument(lod=0):
    arch.set_lod(lod); m = M(); R = 23.0; nn = 28
    lathe_open(m, [(25.0, 0), (25.0, 2.2), (23.8, 2.8), (23.8, 4.4), (22.4, 4.9), (22.4, 6)], 24, lambda i, j: STONE[0] if i % 2 else STONE[1], phase=.5, caps=False)           # bệ
    face(m, [V3(math.sin(i / 24 * 6.2832) * 22.4, 6, math.cos(i / 24 * 6.2832) * 22.4) for i in range(24)], STONE[1], (0, 1, 0))
    body = [(21.0, 6.2), (20.0, 8.4), (16.8, 11.6), (15.6, 16.0), (16.8, 21.0), (20.0, 26.0), (22.4, 30.6), (R, 33.4), (R + .4, 34.4)]
    BRZ_ = [(176, 128, 70), (164, 118, 66), (150, 106, 60)]; PA = [(158, 168, 112), (134, 148, 100)]; GD = (226, 188, 108)
    band = [PA[0], GD, BRZ_[0], BRZ_[1], GD, BRZ_[0], PA[1], GD]                                                                                    # mỗi dải một màu: chân lục, đai vàng, thân đồng, tầng mũ gỉ xanh
    lathe_open(m, body, nn, lambda i, j: sh(band[i], 1.05 if j % 2 else .95), caps=False)
    for k, (yy, rr, up) in enumerate(((12.4, 16.9, 1.7), (23.0, 18.4, 1.9))):                                                                       # đai răng cưa nổi
        for i in range(nn):
            a0, a1 = i / nn * 6.2832, (i + 1) / nn * 6.2832; am = (a0 + a1) / 2
            face(m, [V3(math.sin(a0) * rr, yy - up, math.cos(a0) * rr), V3(math.sin(a1) * rr, yy - up, math.cos(a1) * rr), V3(math.sin(am) * (rr + .7), yy + up * .6, math.cos(am) * (rr + .7))], GD if i % 2 else (200, 160, 90), V3(math.sin(am), .1, math.cos(am)))
    lathe_open(m, [(R + .4, 34.4), (R + .9, 34.7), (R + .4, 35.2), (R - .2, 35.2)], nn, GD, caps=False)
    K = .38; MAP = lambda f: (lambda x, r: tuple(K * t for t in f(x, r)))
    ID = MAP(lambda x, r: (x, -r)); c0 = drum.Ctx(m, ID, 35.3, 8); ch = drum.Ctx(m, ID, 35.45, 8)
    face(m, [V3(math.sin(i / 28 * 6.2832) * (R - .2), 35.2, math.cos(i / 28 * 6.2832) * (R - .2)) for i in range(28)], BRZ_[0], (0, 1, 0))
    drum.plate(ch, drum.circle(0, 0, 12, 16), .12, .3, (250, 226, 158), drum.GOLD_LIT, drum.GOLD[2]); drum.dot(ch, 0, 0, 3.6, .3, 10, (255, 238, 176))
    for i in range(14):
        a = i / 14 * 6.2832; cr = drum.Ctx(m, MAP(drum.polar_map(a)), 35.3, i); cf = drum.Ctx(m, MAP(drum.polar_map(a + math.pi / 14)), 35.3, i + 9)
        drum.plate(cr, [(-3.6, 20), (-.8, 32), (0, 43), (.8, 32), (3.6, 20), (0, 21.6)], .3, .5, (238, 200, 118))
        drum.plate(cf, [(0, 22), (2.0, 27), (2.3, 33), (1.6, 38), (0, 41), (-1.6, 38), (-2.3, 33), (-2.0, 27)], .25, .4, drum.PAT[1], drum.PAT[0], drum.PAT_DK)
    for rr, w in ((47, 1.0), (56.5, 1.1), (62, 1.0)): drum.stroke(c0, [(math.sin(i / 48 * 6.2832) * rr, math.cos(i / 48 * 6.2832) * rr) for i in range(36)], w, .3, closed=True)
    for rr, nd in ((51.5, 28), (59.5, 32)):
        for i in range(nd): a = (i + .5) / nd * 6.2832; drum.dot(c0, math.sin(a) * rr, math.cos(a) * rr, .9, .3, 4, drum.GOLD[i % 2 + 1])
    BIRD = [(6.2, 0), (4.4, .5), (3.0, .5), (1.5, 2.4), (-.8, 5.4), (-2.0, 5.2), (-1.2, 2.2), (-3.4, 1.2), (-6.4, 2.2), (-6.0, .6), (-3.6, 0), (-6.0, -.6), (-6.4, -2.2), (-3.4, -1.2), (-1.2, -2.2), (-2.0, -5.2), (-.8, -5.4), (1.5, -2.4), (3.0, -.5), (4.4, -.5)]
    for i in range(10):                                                                                                      # vành chim Lạc bay (hình bóng)
        a = (i + .5) / 10 * 6.2832; rr0 = 54.2; mp = (lambda aa: (lambda x, r: (math.sin(aa) * (rr0 + r) * K + math.cos(aa) * x * K, -math.cos(aa) * (rr0 + r) * K + math.sin(aa) * x * K)))(a)
        cb_ = drum.Ctx(m, mp, 35.3, 30 + i); cb_.pl = i % 4; drum.plate(cb_, [(x * 1.5, y * 1.2) for x, y in BIRD], .3, .35, drum.GOLD[i % 2])
    for i in range(4):                                                                                                       # bốn con cóc trên mép mặt trống
        a = i / 4 * 6.2832 + math.pi / 4; p = V3(math.sin(a) * (R - 2.2), 35.4, math.cos(a) * (R - 2.2)); o = V3(math.sin(a), 0, math.cos(a)); s = V3(math.cos(a), 0, -math.sin(a)); FG = ((176, 202, 140), (150, 180, 112), (120, 150, 92))
        m.blob(p + V3(0, 1.1, 0), (1.5, 1.0, 1.9), FG, i, .05, 5, 3, rotY(a)); m.blob(p + o * 1.7 + V3(0, 1.9, 0), (.9, .7, 1.0), FG, i + 5, .05, 5, 2, rotY(a))
        for sg in (-1, 1): m.blob(p + o * 2.1 + s * sg * .5 + V3(0, 2.5, 0), .32, (WHITE,) * 3, 1, 0, 4, 2); m.tube([p + s * sg * 1.1 + V3(0, .6, 0), p + s * sg * 2.4 + o * 1.8], .38, FG[1], 3)
    for i in range(4):                                                                                                       # quai (tai) trống
        a = i / 4 * 6.2832; m.tube(curve([V3(math.sin(a) * 18.8, 14.0, math.cos(a) * 18.8), V3(math.sin(a) * 21.8, 15.4, math.cos(a) * 21.8), V3(math.sin(a) * 21.8, 19.0, math.cos(a) * 21.8), V3(math.sin(a) * 18.6, 20.4, math.cos(a) * 18.6)], 6), 1.0, (212, 172, 96), 4)
    return finish(m, 3.0, .3, 9, .0)
# ---------------- đèn đá ----------------
def stone_lantern(lod=0):
    arch.set_lod(lod); m = M(); S = STONE
    lathe_open(m, [(2.1, 0), (2.3, .5), (1.9, .9)], 8, S[1], phase=.5)
    for i in range(8): a = (i + .5) / 8 * 6.2832; o = V3(math.sin(a), 0, math.cos(a)); m.blade(o * .6 + V3(0, .8, 0), o * 2.1 + V3(0, 1.5, 0), .9, .2, [S[2], S[1], S[0]], side=np.cross(o, (0, 1, 0)), bend=o * .2, n=2)
    lathe_open(m, [(.62, .9), (.58, 3.7)], 8, lambda i, j: S[0] if j % 2 else S[1], phase=.5)
    lathe_open(m, [(.9, 3.6), (1.3, 3.9), (1.9, 4.2), (.7, 4.5)], 8, S[0], phase=.5)
    for j in range(8):                                                                                                      # hộp đèn tám cạnh, bốn ô lửa
        a0, a1 = j / 8 * 6.2832, (j + 1) / 8 * 6.2832; r = 1.7; P = [V3(math.sin(a0) * r, 4.5, math.cos(a0) * r), V3(math.sin(a1) * r, 4.5, math.cos(a1) * r), V3(math.sin(a1) * r, 6.4, math.cos(a1) * r), V3(math.sin(a0) * r, 6.4, math.cos(a0) * r)]
        face(m, P, (255, 214, 120) if j % 2 == 0 else S[1], V3(math.sin((a0 + a1) / 2), 0, math.cos((a0 + a1) / 2)))
    m.lathe([(2.4, 6.4), (2.9, 6.6), (2.3, 7.4), (1.2, 7.9), (.6, 8.2)], 8, lambda i, j: S[0] if i else S[1], phase=.5)
    m.lathe([(.5, 8.1), (.7, 8.6), (.2, 9.0)], 6, GILT)
    return norm(finish(m, .8, .5, 10, .0), h=9)
# ---------------- cây thông ----------------
def pine(lod=0):
    arch.set_lod(lod); m = M(); D = [(74, 150, 94), (46, 112, 82), (28, 78, 66)]; BK = [(150, 104, 72), (112, 76, 56), (76, 52, 44)]
    P = curve([(0, -1, 0), (1.0, 6, .4), (-.8, 12, -.2), (1.4, 19, .5), (.2, 25, 0), (.6, 28.4, 0)], 14)
    m.tube(P, lambda t: 1.35 * (1 - t * .8) + .2, lambda i, j: BK[(i // 2 + j) % 3], 7 if lod == 0 else 5)
    for k, (y, ang, L, s) in enumerate(((6.5, .4, 7.4, 1.0), (10.6, 2.6, 8.4, 1.05), (14.6, 4.7, 7.4, 1.0), (18.6, 1.3, 7.0, .96), (22.4, 3.6, 5.8, .9), (25.6, 5.4, 4.2, .8), (28.2, 0, 3.0, .8))):
        o = V3(math.sin(ang), 0, math.cos(ang)); b = V3(.4 * math.sin(y * .5), y, .2); e = b + o * L + V3(0, 1.5, 0)
        m.tube(curve([b, lerp(b, e, .5) + V3(0, -.5, 0), e], 4), [.5, .4, .3, .24], BK[1], 5)
        c = e + o * 1.2 + V3(0, .6, 0)
        for q in range(2):                                                                                # mảng tán dẹt, nhiều lớp
            dx = o * (q * 2 - 1) * 1.8 + np.cross(o, (0, 1, 0)) * (q - .4) * 1.4; m.blob(c + dx + V3(0, q * .4, 0), (3.6 * s, 1.15 * s, 3.2 * s), D, k * 7 + q, .16, 7, 2)
        m.blob(c + V3(0, 1.0, 0), (2.5 * s, .8, 2.3 * s), [D[0], D[0], D[1]], k * 3, .14, 6, 2)
    m.blob(V3(.6, 29.6, 0), (2.4, 1.2, 2.2), [D[0], D[0], D[1]], 77, .14, 7, 3)
    for a in range(5): o = V3(math.sin(a * 1.26), 0, math.cos(a * 1.26)); m.tube([o * .9 + V3(0, -1, 0), o * 1.5 + V3(0, .2, 0)], [.5, .3], BK[1], 4)
    return norm(finish(m, 1.6, .4, 11, .0), h=30)

JOBS = {
    'WorldPagodaTower': (pagoda, {}), 'WorldGateGrand': (gate_grand, {}),
    'WorldWallSeg': (lambda: norm(wall_seg(), w=40, h=18, d=8), {}), 'WorldWallTower': (wall_tower, {}), 'WorldChamTower': (cham_tower, {}),
    'WorldLighthouse': (lighthouse, {}), 'WorldDragonStatue': (dragon_statue, {}),
    'WorldDrumMonument': (lambda: norm(drum_monument(), w=46, d=46), {}), 'WorldStoneLantern': (stone_lantern, {}), 'WorldPineTree': (pine, {}),
}
