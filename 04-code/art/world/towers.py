"""Nhóm công trình cao và lớn: tháp chùa bảy tầng, cổng thành, tường thành, chòi góc, tháp Chăm, hải đăng, tượng rồng, trống đồng đứng, đèn đá, cây thông."""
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

# ---------------- tháp chùa Hoa Lư: bảy tầng thân đặc ----------------
PAG_W = (27.0, 24.6, 22.2, 19.8, 17.6, 15.6, 13.8); PAG_H = (15.0, 12.8, 11.6, 10.6, 9.8, 9.0, 8.4)
def pagoda(lod=0):
    arch.set_lod(lod); m = M(); CH = quad4([(-.84, 0), (.84, 0)])
    ybase = 7.0; loft(m, CH, [(1, 0), (1, 1.6), (.97, 2.0), (.95, 2.0), (.95, 4.0), (.98, 4.6), (.98, 5.0), (.93, 5.2), (.9, 5.2), (.9, 6.4), (.92, 6.6), (.92, 7.0)], lambda i, j, y: STONE[0 if i in (4, 5, 10) else 1 if (i + j) % 3 else 2], 21.5, dy=9, dx=8, jit=.35, seed=4)
    g = M(); steps(g, (0, 0, 27), 9.0, 8.0, ybase, 9, toward=(0, 0, -1))                               # thềm bốn mặt, má rồng cuộn
    for sx in (-1, 1): g.tube(curve([(sx * 5.2, .8, 27.4), (sx * 5.2, 2.6, 26.2), (sx * 5.2, 4.4, 23.0), (sx * 5.2, 8.0, 19.4)], 6), [1.3, 1.0, .95, .9, .85, .5], lambda i, j: STONE[(i + j) % 2], 5); g.blob((sx * 5.2, 1.4, 27.2), (1.5, 1.5, 1.5), STONE, sx, .06, 7, 4)
    for q in range(4):
        for sx in (-1, 1):
            x = sx * (7.6 + q * 3.1); block(g, (x, ybase, 18.6), (.8, 2.5, .8), stone_cols(STONE), .15, 1)
            if q: block(g, (x - sx * 1.55, ybase + .5, 18.6), (2.4, 1.3, .35), lambda f, j: STONE[1] if f != 't' else STONE[0], .08, 1)
    four(m, g); y = ybase
    plan = quad4([(-1, 0), (-.8, 0), (-.8, -.07), (-.42, -.07), (-.42, 0), (.42, 0), (.42, -.07), (.8, -.07), (.8, 0)])
    for i, (w, h) in enumerate(zip(PAG_W, PAG_H)):
        hw = w / 2; n2 = PAG_W[i + 1] / 2 if i < 6 else .9; top = h * .64
        wallc = lambda k, j, yy, i=i: STONE[1] if k == 0 else STONE[0] if k in (1, 2) else RED[1 + int(yy) % 2] if j % 9 in (0, 8, 1, 3, 5, 7) else pick(BRICK, i, j, int(yy * .5))
        loft(m, plan, [(1.07, y), (1.07, y + .9), (1.02, y + 1.3), (1, y + 1.3), (1, y + top + 1.0)], wallc, hw, dy=6, dx=9, jit=.1, seed=i, cap=False)
        f = M(); zc = hw * .96
        if i < 6: arch_door(f, 0, y + (1.3 if i else .2), zc, w * .2, top * (.62 if i else .8), .8 - i * .06, .55, STONE, INK if i else INK, leaf=None if i else RED)
        for sx in (-1, 1) if i < 4 else ():                                                        # mặt gốm tròn khảm sen ở hai gian bên
            c = V3(sx * hw * .61, y + top * .5, hw * .93 + .02); R0 = w * .078
            for q in range(8):
                a0, a1 = q / 8 * 6.2832, (q + 1) / 8 * 6.2832; P = lambda r, a, e: c + V3(math.cos(a) * r, math.sin(a) * r, e)
                face(f, [P(R0, a0, .4), P(R0, a1, .4), P(R0 * .76, a1, .32), P(R0 * .76, a0, .32)], GILTD if q % 2 else GILT, (0, 0, 1))
                face(f, [P(R0 * .76, a0, .1), P(R0 * .76, a1, .1), P(R0 * .2, (a0 + a1) / 2, .36)], (58, 110, 104) if q % 2 else (92, 150, 138), (0, 0, 1))
        k = max(.62, .92 - i * .05); nb = 3 if i < 3 else 2
        for q in range(nb): dougong(f, (-1 + 2 * (q + .5) / nb) * hw * .98, y + top - 1.3 * k - .1, hw - .1, k)
        if i:                                                                                      # hành lang lan can quanh tầng
            e = hw + 1.5; block(f, (0, y - .35, hw + .8), (2 * e, .9, 1.7), lambda ff, j: STONE[0] if ff == 't' else STONE[1], .12, 1)
            np_ = 4 if i < 4 else 0
            for q in range(np_): block(f, (-e + .3 + q * (2 * e - .6) / np_, y + .5, e - .25), (.45, 2.0, .45), lambda ff, j: RED[1] if ff != 't' else GILT, 0, 1)
            for yy, th in ((y + 2.0, .3), (y + 1.1, .22))[:2 if i < 3 else 1]: block(f, (0, yy, e - .25), (2 * e, th, .28), lambda ff, j: RED[0] if ff == 't' else RED[1], 0, 1, bottom=True)
        four(m, f)
        E = hw + 7.4 - i * .55; skirt(m, y + top + .3, E, n2 + (1.0 if i < 6 else 0), hw * .98, h - top - .3 if i < 6 else 8.4, 2.7 - i * .16, TILE if i % 2 == 0 else [(206, 96, 66), (178, 72, 56), (128, 46, 48)], rows=3 if i in (0, 6) else 2, colw=3.9 - i * .15, seed=i, raft=i < 1)
        y += h if i < 6 else top + 8.4
    rr = [(2.2, y - .6), (2.9, y + .2), (2.6, y + 1.2), (1.3, y + 1.7)]                             # chóp: đài sen, chín vành, ngọc
    for q in range(8): a = 1.9 - q * .17; b = y + 2.0 + q * 1.25; rr += [(a * .62, b), (a, b + .35), (a, b + .7), (a * .62, b + .95)]
    b = y + 12.4; m.lathe(rr + [(.3, b), (.95, b + .8), (.9, b + 1.6), (.2, b + 2.4), (.04, b + 5.2)], 9, lambda i, j: GILT if i % 4 in (1, 2) else GILTD)
    for i in range(9): a = i / 9 * 6.2832; o = V3(math.sin(a), 0, math.cos(a)); m.blade(o * 1.4 + V3(0, y - .4, 0), o * 3.6 + V3(0, y + 1.7, 0), 1.3, .3, [GILTD, GILT], side=np.cross(o, (0, 1, 0)), bend=o * .8, n=2)
    return norm(finish(m, 5.0, .5, 2, .05), w=54, h=110, d=54)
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
    arch.set_lod(lod); m = M(); L = 60.0; hw = 4.0; ytop = 16.2
    for sd in (-1, 1):                                                                                                                          # mặt ngoài / trong: chân đá, thân gạch
        z = sd * hw; o = V3(-L / 2, 0, z); out = V3(0, 0, sd)
        for i in range(15 if lod == 0 else 2):
            xa = -L / 2 + i * L / (15 if lod == 0 else 2); xb = xa + L / (15 if lod == 0 else 2); c = STONE[i % 2] if lod == 0 else STONE[0]
            face(m, [V3(xa, 0, z), V3(xb, 0, z), V3(xb, 3.2, z - sd * .4), V3(xa, 3.2, z - sd * .4)], c if i % 3 else STONE[1], out)
        brick(m, V3(-L / 2, 3.2, z - sd * .4), (1, 0, 0), (0, 1, 0), L, 12.0, 2.4, 1.2, BRICK, (0, 0, sd), 3 + sd)
        face(m, [V3(-L / 2, 15.2, z - sd * .4), V3(L / 2, 15.2, z - sd * .4), V3(L / 2, 16.2, z + sd * .5), V3(-L / 2, 16.2, z + sd * .5)], STONE[0], V3(0, 1, sd * .5))        # gờ mái đua
        face(m, [V3(-L / 2, 16.2, z + sd * .5), V3(L / 2, 16.2, z + sd * .5), V3(L / 2, 16.2, z - sd * 1.4), V3(-L / 2, 16.2, z - sd * 1.4)], STONE[0], (0, 1, 0))
    face(m, [V3(-L / 2, 16.2, -hw + 1.4), V3(L / 2, 16.2, -hw + 1.4), V3(L / 2, 16.2, hw - 1.4), V3(-L / 2, 16.2, hw - 1.4)], sh(STONE[1], 1.02), (0, 1, 0))                        # mặt đi trên tường
    for sd in (-1, 1):                                                                                                                          # lan can: bên ngoài có răng cưa, bên trong thấp
        z = sd * (hw - .55)
        if sd > 0:
            for i in range(15): merlon(m, -28 + i * 4, 16.2, z, 2.6, 2.6, 1.2, True)
            block(m, (0, 16.2, z), (L, 1.0, 1.1), lambda f, j: BRICK[1] if f in 'fb' else STONE[0], 0, 1)
        else: block(m, (0, 16.2, z), (L, 1.1, 1.1), lambda f, j: BRICK[1] if f in 'fb' else STONE[0], .15, 1)
    if lod == 0:
        for xc in (-20, 0, 20):                                                                                                                    # khe bắn tên
            face(m, [V3(xc - .3, 6.6, hw + .02 - .4), V3(xc + .3, 6.6, hw + .02 - .4), V3(xc + .3, 10.4, hw + .02 - .4), V3(xc - .3, 10.4, hw + .02 - .4)], INK, (0, 0, 1))
            m.blob((xc, 12.4, hw + .5), (.8, .6, 1.2), STONE, 3, .06, 5, 2); m.tube([V3(xc, 12.0, hw - .2), V3(xc, 11.6, hw + 1.6)], [.45, .35], STONE[1], 5)   # máng thoát nước đầu thú
        for xt in (-10, 10): block(m, (xt, 3.2, hw + .1), (3.6, 12.6, 1.0), lambda f, j: STONE[0] if f in 'ft' else STONE[1], .15, 1)                                # trụ ốp giữa đoạn
        for xt in (-10, 10): block(m, (xt, 3.2, -hw - .1), (3.6, 12.6, 1.0), lambda f, j: STONE[0] if f in 'bt' else STONE[1], .15, 1)
    if lod == 0:
        for sd in (-1, 1): grass(m, [V3(-28 + k * 4.2 + rnd(k, sd) * 1.5, 0, sd * (hw + .45)) for k in range(14)], 1.5, 3 + sd)
        for k, xv in enumerate((-25.5, -14.5, -3.8, 7.2, 16.6, 26)): vine(m, V3(xv, 15.2, hw - .4), 6 + 4 * rnd(k, 1), k)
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
SAND = [(226, 186, 136), (200, 160, 112), (150, 118, 86)]
def cham_great(lod=0):
    """Tháp chính cụm Tháp Chăm: thân giật cấp nhiều trụ ốp, vòm nhọn chồng lớp, phù điêu, tháp góc, tiền sảnh"""
    arch.set_lod(lod); m = M(); B = BRICKC + [(120, 56, 44)]
    loft(m, quad4([(-1, 0), (-.7, 0), (-.7, .04), (.7, .04), (.7, 0)]), [(1, 0), (1, 1.6), (.96, 2.0), (.93, 2.0), (.93, 4.2), (.96, 4.8), (.96, 5.4), (.88, 5.6), (.86, 5.6), (.86, 7.6), (.88, 8.0)], lambda i, j, y: SAND[0 if i in (5, 9) else 1 if (i * 3 + j) % 4 else 2], 21, jit=.5, seed=3); y = 8.0
    slim = quad4([(-1, 0), (-.8, 0), (-.8, -.07), (-.42, -.07), (-.42, .08), (.42, .08), (.42, -.07), (.8, -.07), (.8, 0)]); side = [(-1, 0), (-.83, 0), (-.83, -.07), (-.72, -.07), (-.72, -.01), (-.56, -.01), (-.56, -.08), (-.42, -.08), (-.42, .08), (-.3, .08), (-.3, .02), (.3, .02), (.3, .08), (.42, .08), (.42, -.08), (.56, -.08), (.56, -.01), (.72, -.01), (.72, -.07), (.83, -.07), (.83, 0)]; plan = quad4(side)
    tiers = ((28.0, 33.0), (20.6, 18.5), (15.0, 13.0), (10.6, 9.0))
    def cornice(yy, k, s): return [(k * a, yy + b * s) for a, b in ((1, 0), (1.05, .2), (1.05, 1.1), (1.12, 1.4), (1.12, 2.4), (1.05, 2.7), (.98, 3.4))]
    def turret(x, z, yy, s):
        q = [(-1, -1), (-1, 1), (1, 1), (1, -1)]; R = [(1, 0), (1, 1.5), (1.18, 1.6), (1.18, 2.0), (.74, 2.1), (.74, 3.1), (.9, 3.2), (.9, 3.5), (.5, 3.6), (.5, 4.3), (.62, 4.4), (.12, 5.8)]
        loft(m, q, [(k, yy + h * s) for k, h in R], lambda i, j, y: SAND[0] if i in (2, 6, 9) else B[(i + j) % 3], s * .95, dy=20, dx=20, c=(x, z), jit=.05, seed=int(x + yy))
    for i, (w, h) in enumerate(tiers):
        hw = w / 2; s = (1, .8, .62, .46)[i]
        rings = [(1.09, y), (1.09, y + 1.3 * s), (1.04, y + 1.8 * s), (1.04, y + 2.5 * s), (1, y + 2.8 * s), (1, y + h - 3.4 * s)] + cornice(y + h - 3.4 * s, 1, s)[1:]
        loft(m, plan if i < 2 else slim, rings, lambda k, j, yy, i=i: SAND[(k + j) % 2] if k in (0, 2, 6, 8) else B[3] if j % (21 if i < 2 else 9) in (2, 6, 14, 18) else pick(B[:3], i, j, int(yy / 1.6)), hw, dy=7, dx=9, jit=.16, seed=i)
        f = M(); z = hw * 1.02; ah = h * .62; aw = w * .2
        for q in range(3):                                                                         # ba lớp vòm nhọn chồng lên nhau
            if i > 1 and q == 0: continue
            arch_door(f, 0, y + 2.6 * s, z + (.9 - q * .35) * s, aw * (1.0 - q * .0) + (2 - q) * -.0 + q * 2.0 * s, ah + q * 2.0 * s, 1.0 * s, .7 * s, SAND if q % 2 == 0 else [B[0], B[1], B[3]], (70, 34, 30) if q == (0 if i < 2 else 1) else B[1], point=.75, n=8)
        for q in range(5): a = (q - 2) * .5; b = V3(math.sin(a) * aw * .72, y + 2.6 * s + ah + (math.cos(a) - 1) * aw * .5 + 1.4 * s, z + .9 * s); f.blade(b, b + V3(math.sin(a) * 2.2 * s, 3.4 * s * (1.25 - abs(a) * .5), .2), 1.3 * s, .5 * s, [B[1], SAND[1], SAND[0]], bend=(math.sin(a) * .8 * s, 0, .3 * s), n=3)      # lá lửa trên trán vòm
        if i < 2:                                                                                  # phù điêu thần đứng chắp tay trong vòm
            u = ah / 11; zz = z + .9 * s; yy = y + 2.6 * s; G = SAND
            f.blob((0, yy + 6.9 * u, zz + .35), (.75 * u, .95 * u, .5), G, 1, .03, 7, 4); f.lathe([(.7 * u, yy + 7.5 * u), (.8 * u, yy + 7.8 * u), (.45 * u, yy + 8.5 * u), (.05, yy + 9.5 * u)], 6, G[0], c=(0, 0, zz + .3), k=(1, 1, .6)); f.blob((0, yy + 4.9 * u, zz + .25), (1.15 * u, 1.35 * u, .55), G, 2, .03, 7, 4)
            for sx in (-1, 1): f.tube([(sx * .55 * u, yy + 3.9 * u, zz + .3), (sx * .6 * u, yy + 1.9 * u, zz + .35), (sx * .55 * u, yy + .2, zz + .3)], [.62 * u, .5 * u, .42 * u], G[1], 5); f.tube(curve([(sx * 1.1 * u, yy + 5.8 * u, zz + .3), (sx * 1.5 * u, yy + 4.6 * u, zz + .5), (0, yy + 5.2 * u, zz + .9)], 5), .3 * u, G[0], 5)
        for sx in (-1, 1):                                                                         # ô phù điêu hoa lá giữa hai trụ ốp
            for q in range(3 if i == 0 else 0): c = V3(sx * hw * .64, y + h * (.2 + q * (.155 if i == 0 else .26)), hw * 1.0); f.blade(c - V3(0, 2.2 * s, 0), c + V3(0, 2.4 * s, .1), hw * .06, .5, SAND[::-1], n=3)
        ye = y + h
        for q in range(7 if i < 2 else 5): n_ = 7 if i < 2 else 5; x = (-1 + 2 * (q + .5) / n_) * hw * .98; b = V3(x, ye - .8 * s, hw * 1.06); f.blade(b, b + V3(0, 2.6 * s, .15), 1.0 * s, .35 * s, [B[1], SAND[1], SAND[0]], n=2)      # diềm lá nhọn trên gờ
        four(m, f)
        if i < 3:
            for sx in (-1, 1):
                for sz in (-1, 1): turret(sx * (hw * .84), sz * (hw * .84), ye - .1, 1.75 - i * .36)
        y = ye - .1
    n = 10; m.lathe([(4.9, y - .2), (5.6, y + .9), (5.9, y + 2.4), (5.2, y + 4.4), (3.8, y + 5.9), (3.2, y + 6.2)], n, lambda i, j: B[(i + j) % 3])                                                        # chóp: bầu lá sen, linga
    for q in range(12): a = q / 12 * 6.2832; o = V3(math.sin(a), 0, math.cos(a)); m.blade(o * 5.2 + V3(0, y + .4, 0), o * 4.6 + V3(0, y + 5.6, 0), 2.0, .6, [SAND[2], SAND[1], SAND[0]], side=np.cross(o, (0, 1, 0)), bend=o * 1.6, n=3)
    m.lathe([(3.2, y + 6), (3.7, y + 6.8), (2.4, y + 7.8), (1.9, y + 8.4), (2.3, y + 9.4), (2.0, y + 11.4), (.9, y + 12.8), (.1, y + 13.6)], 10, lambda i, j: SAND[(i + j) % 2])
    p = M(); pl = quad4([(-1, 0), (-.8, 0), (-.8, -.08), (.8, -.08), (.8, 0)])                       # tiền sảnh có cửa vòm thật
    loft(p, pl, [(1.08, 5.0), (1.08, 9.4), (1, 9.8), (1, 20.5), (1.06, 20.7), (1.06, 21.5), (1.14, 21.7), (1.14, 22.8), (.86, 23), (.8, 25.4), (.92, 25.6), (.92, 26.5), (.55, 26.8), (.45, 29.4), (.1, 32)], lambda k, j, yy: SAND[(k + j) % 2] if k in (0, 5, 7, 11) else pick(B[:3], 9, j, int(yy / 1.6)), 6.4, dy=2.8, dx=3.4, jit=.14, seed=9, c=(0, 17.0))
    for q in range(2): arch_door(p, 0, 8.0, 23.3 + .6 - q * .3, 5.6 + q * 2.0, 11 + q * 1.8, 1.0, .8, SAND if q == 0 else B, INK if q == 0 else B[1], point=.7)
    steps(p, (0, 0, 31), 8.0, 9.0, 8.0, 12, toward=(0, 0, -1)); m.join(p)
    for sx in (-1, 1): block(m, (sx * 4.9, 0, 26.6), (1.5, 5.5, 8.6), lambda f, j: SAND[1 if f != 't' else 0], .3, 1); m.blob((sx * 4.9, 7.0, 29.0), (1.1, 1.6, 1.2), SAND, 5, .08, 7, 4)
    V = np.array(m.V); return norm(finish(m, 7.0, .45, 6, .1), h=112, keep_xz=True)
# ---------------- hải đăng ----------------
def lighthouse(lod=0):
    """Hải đăng Mũi Rồng: tháp đá mười sáu cạnh cao 140, rồng đá quấn hai vòng rưỡi, đầu ngẩng ra biển"""
    arch.set_lod(lod); m = M(); n = 16; WH = [(244, 236, 218), (222, 212, 194), (190, 182, 170)]
    m.lathe([(16.6, 0), (16.2, 2.4), (15.2, 3.0), (15.0, 7.6), (15.8, 8.4), (15.8, 9.4), (13.4, 9.6), (13.0, 10.2)], n, lambda i, j: STONE[(i + j) % 2 + (1 if i in (0, 3) else 0)], phase=.5)
    for i in range(16): a = i / 16 * 6.2832; block(k := M(), (0, 9.4, 15.1), (3.2, 2.3, 1.2), stone_cols(STONE), .25, 1); m.join(k, rotY(a))        # răng cưa pháo đài
    rad = lambda y: 10.6 - 4.2 * min(1, max(0, (y - 10) / 94)) ** .8; prof = []; Y = np.linspace(10, 104, 25)
    for q, y in enumerate(Y): prof += [(rad(y) + (.22 if q % 4 == 0 else 0), y)]
    lathe_open(m, prof, n, lambda i, j: sh((BRICK if (i // 4) % 2 else WH)[(i * 7 + j * 3) % 3 if (i // 4) % 2 else (i * 5 + j * 3) % 3 // 2], .96 + .08 * rnd(i, j)), phase=.5, caps=False)
    for q in range(1, 6): y = 10 + q * 94 / 6; r = rad(y); m.lathe([(r - .2, y - 1.0), (r + .7, y - .7), (r + .7, y + .3), (r - .2, y + .8)], n, lambda i, j: STONE[i % 2], phase=.5)
    d = M(); arch_door(d, 0, 9.8, 10.3, 5.0, 9.0, 1.1, .9, STONE, INK, leaf=RED); m.join(d)
    for q in range(9): y = 24 + q * 8.6; k = M(); arch_door(k, 0, y, rad(y) * .985 - .1, 1.8, 4.2, .6, .6, STONE, INK, n=5); m.join(k, rotY(math.pi / 2 * q + .39 * (q % 2) * 0))
    T = 2.35; P = []
    for q in range(74):
        t = q / 73; y = 13 + 76 * t; a = 1.1 + t * T * 6.2832; r = rad(y) + 2.0 + .5 * math.sin(t * 60); P.append(V3(math.sin(a) * r, y + 1.0 * math.sin(t * 47), math.cos(a) * r))
    a = 1.1 + T * 6.2832; o = V3(math.sin(a), 0, math.cos(a)); tn = V3(math.cos(a), 0, -math.sin(a)); e = P[-1]
    P += list(curve([e + tn * 2.6 + V3(0, 1.4, 0), e + tn * 7 + o * 2.0 + V3(0, 5.5, 0), e + tn * 8.5 + o * 6 + V3(0, 9.5, 0), e + tn * 7.0 + o * 12 + V3(0, 9.0, 0)], 9))
    R = 2.25; dragon(m, P, R, up=(0, 1, 0), cols=[(206, 214, 206), (170, 182, 178), (118, 134, 140)], crest=JADE[::-1], eye=GILT, n=8, detail=2, pearl=True)
    for q, s in ((18, 1), (34, 1), (50, 1), (64, 1)):                                              # vuốt bám vào thân tháp
        p = P[q]; h = V3(p[0], 0, p[2]); h /= np.linalg.norm(h); t = unit(P[q + 1] - P[q - 1]); g = h * (rad(p[1] - 6) + .5) + V3(0, p[1] - 5.8, 0) + t * 2.5
        m.tube(curve([p, lerp(p, g, .5) + h * 1.8, g], 5), [1.3, 1.15, .9, .75, .8], (170, 182, 178), 6)
        for c in (-1, 0, 1): m.blade(g, g + V3(0, -1.6, 0) + t * c * 1.2 - h * .5, .5, .35, [STONE[0], WHITE], n=2, side=t)
    for i in range(16): a = i / 16 * 6.2832; k = M(); dougong(k, 0, 101.6, 6.2, .95, (STONE[1], STONE[0], STONE[1])); m.join(k, rotY(a))
    m.lathe([(6.2, 103), (9.4, 103.6), (10.2, 104.4), (10.2, 105.4), (9.6, 105.6)], n, lambda i, j: STONE[0 if i > 1 else 1], phase=.5)
    for i in range(16):
        a0, a1 = i / 16 * 6.2832, (i + 1) / 16 * 6.2832; q0 = V3(math.sin(a0) * 9.7, 105.5, math.cos(a0) * 9.7); q1 = V3(math.sin(a1) * 9.7, 105.5, math.cos(a1) * 9.7)
        block(m, tuple(q0), (.6, 2.8, .6), stone_cols(STONE), .1, 1); m.tube([q0 + V3(0, 2.5, 0), q1 + V3(0, 2.5, 0)], .24, RED[1], 4); m.tube([q0 + V3(0, 1.3, 0), q1 + V3(0, 1.3, 0)], .16, RED[2], 3)
    m.lathe([(6.6, 105.4), (6.6, 107.4), (6.0, 107.6), (5.7, 107.8), (5.7, 118.6), (6.4, 118.8), (6.4, 119.8)], 12, lambda i, j: (255, 236, 164) if i == 3 else STONE[i % 2], phase=.5)
    for i in range(12): a = (i + .5) / 12 * 6.2832; o = V3(math.sin(a), 0, math.cos(a)); m.tube([o * 5.8 + V3(0, 107.6, 0), o * 5.8 + V3(0, 118.8, 0)], .34, GILTD, 4)
    m.lathe([(6.0, 113.0), (6.0, 113.5), (5.6, 113.6)], 12, GILTD, phase=.5)
    t = M(); skirt(t, 119.6, 9.2, 1.2, 6.0, 8.2, 2.4, TILE, rows=4, colw=2.4, seed=8, raft=True); m.join(t)                                       # mái đao che đèn
    y = 127.6; m.lathe([(1.6, y), (2.3, y + .9), (2.0, y + 2.0), (1.0, y + 2.6), (1.5, y + 3.6), (.9, y + 4.8), (1.1, y + 5.8), (.3, y + 7.2), (.05, y + 12.4)], 9, lambda i, j: GILT if i % 2 else GILTD)
    return norm(finish(m, 6.0, .45, 7, .03), h=140, keep_xz=True)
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

JOBS = {
    'WorldPagodaTower': (pagoda, {}), 'WorldGateGrand': (gate_grand, {}),
    'WorldWallSeg': (lambda: norm(wall_seg(), w=60, h=22, d=9), {}), 'WorldWallTower': (wall_tower, {}), 'WorldChamTower': (cham_tower, {}), 'WorldChamGreat': (cham_great, {}),
    'WorldLighthouse': (lighthouse, {}), 'WorldDragonStatue': (dragon_statue, {}),
    'WorldDrumMonument': (lambda: norm(drum_monument(), w=46, d=46), {}), 'WorldStoneLantern': (stone_lantern, {}), 
}
