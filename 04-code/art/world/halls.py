"""Nhóm công trình kiểu nhà: đình làng, đền đỉnh núi, cầu đá, nhà sàn, sạp chợ, thủy đình, cổng đổ, bậc đá vách núi."""
import arch
from arch import *

def colonnade(m, xs, zs, y0, h, r, skip=lambda x, z: False, n=8):
    for x in xs:
        for z in zs:
            if not skip(x, z): column(m, x, z, y0, h, r, n)
def wall(m, x0, z0, x1, z1, y0, y1, cols, bands=3):
    """Tường thẳng đứng từ (x0,z0) tới (x1,z1): chân đá, thân vôi, diềm gỗ tối; hướng mặt tự tính theo phía ngoài tâm"""
    a, b = V3(x0, 0, z0), V3(x1, 0, z1); t = unit(b - a); out = np.cross(t, V3(0, 1, 0)); L = np.linalg.norm(b - a)
    hs = [y0, y0 + (y1 - y0) * .22, y1 - (y1 - y0) * .13, y1]
    for i in range(3):
        c = cols[min(i, len(cols) - 1)]
        for o in (out, -out): face(m, [a + V3(0, hs[i], 0), b + V3(0, hs[i], 0), b + V3(0, hs[i + 1], 0), a + V3(0, hs[i + 1], 0)], c, o)
def dragon_steps(m, cx, z_top, z_bot, y_top, width, r, n=7):
    """Bậc thềm rồng: hai con rồng đá bò theo hai bên bậc, đầu ở chân bậc, đuôi ở bệ"""
    for s in (-1, 1):
        P = curve([V3(cx + s * width / 2, y_top + r * 1.1, z_top), V3(cx + s * width / 2, y_top + r * 1.9, z_top + (z_bot - z_top) * .25), V3(cx + s * width / 2, y_top * .55 + r * 1.2, z_top + (z_bot - z_top) * .55),
                    V3(cx + s * width / 2, r * 1.4, z_bot - r * 1.8), V3(cx + s * width / 2, r * 1.9, z_bot - r * .4), V3(cx + s * width / 2, r * 2.6, z_bot + r * 1.2)], 13)
        dragon(m, P, r, cols=STONE, crest=[JADE[0], JADE[1], JADE[2]])
        block(m, (cx + s * width / 2, 0, (z_top + z_bot) / 2), (r * 2.2, y_top * .62, abs(z_bot - z_top) * .96), stone_cols(STONE), .1, 1)

# ---------------- đình làng ----------------
def communal_house(lod=0):
    arch.set_lod(lod); m = M()
    y = plinth(m, (0, 0, -1.5), 54, 27, [(1.4, 0), (1.5, 1.2)], STONE)                          # bệ hai bậc: mặt bệ y = 2.9
    xs = (-24, -12, 0, 12, 24)
    for x in xs:
        for z in (-12.5, 10.5): column(m, x, z, y, 11.6, .95, 8)
    for z in (-1.5,): [column(m, x, z, y, 11.6, .95, 8) for x in (-24, 24)]
    for z in (-6.5, 3.5):                                                                      # cột con giữa nhà
        for x in (-12, 12): column(m, x, z, y, 11.6, .8, 6)
    y1 = y + 11.6
    for z in (-12.5, 10.5):                                                                    # xà ngang đỡ mái
        block(m, (0, y1 - .6, z), (50, 1.2, 1.3), lambda f, j: WOOD[1] if f != 't' else WOOD[0], .1, 1)
    wall(m, -20, -9.5, 20, -9.5, y, y1 - .6, [LIME[2], LIME[0], WOOD[2]])                       # tường hậu
    for sx in (-1, 1): wall(m, sx * 20, -9.5, sx * 20, 6.5, y, y1 - .6, [LIME[2], LIME[0], WOOD[2]])
    for xd in (-9.5, 0, 9.5): door(m, (xd, y, 7.0), (1, 0, 0), (0, 0, 1), 8.4, 8.6, 2, RED)       # ba bộ cửa bức bàn
    for sx in (-1, 1):
        wall(m, sx * 14.7, 7, sx * 20, 7, y, y1 - .6, [LIME[2], LIME[0], WOOD[2]])
        round_window(m, (sx * 17.5, y + 6, 7.1), 1.5, (0, 0, 1))
    for x in xs:                                                                               # kẻ bẩy chạm đỡ mép mái
        bracket(m, (x, y1 - .3, 10.9), (x, y1 + 1.8, 14.6), .7, .55, WOOD, GILT); bracket(m, (x, y1 - .3, -12.9), (x, y1 + 1.8, -16.6), .7, .55, WOOD, GILT)
    for z in (-12.5, -1.5, 10.5):
        for sx in (-1, 1): bracket(m, (sx * 24.3, y1 - .3, z), (sx * 28.3, y1 + 1.8, z), .7, .55, WOOD, GILT)
    ytop, _ = roof(m, 56, 31, 12.5, 14.0, y0=y1 + .4, curl=1.0, orn=True, dragon_r=.85, colw=2.8, seed=3)
    dragon_steps(m, 0, 11, 18.4, y, 7.4, .85)                                                  # bậc rồng chính giữa mặt tiền
    steps(m, (0, 0, 11.6), 7.4, 7.4, y, 8)
    for sx in (-1, 1):                                                                         # đôi nghê đá và lư hương trước hiên
        m.blob((sx * 7.5, y + 1.2, 9.6), (1.5, 1.2, 1.5), STONE, 5, .05, 6, 3)
    m.lathe([(.8, y), (1.5, y + .5), (1.2, y + 1.5), (1.8, y + 2.4), (.2, y + 2.8)], 8, lambda i, j: GILTD if i % 2 else GILT, c=(0, 0, 9.8))
    return finish(m, 3.2, .6, 1, .1)
# ---------------- đền đỉnh núi ----------------
def temple(lod=0):
    arch.set_lod(lod); m = M()
    cz = -4.0
    y = plinth(m, (0, 0, cz), 50, 42, [(1.6, 0), (1.6, 1.4), (1.6, 1.4)], STONE)              # ba bậc đài, mặt đài y = 4.8
    steps(m, (0, 0, 25), 13, 8.2, y, 12, toward=(0, 0, -1))                                   # bậc lên giữa mặt tiền
    dragon_steps(m, 0, 17, 25, y, 13.4, .95)
    # Nhà chính ba tầng mái
    hx, hz = 11, 9.5; c0 = (0, cz - 2)
    for x in (-hx, hx, -hx / 2, hx / 2):
        for z in (c0[1] - hz, c0[1] + hz): column(m, x, z, y, 8.4, .85, 8)
    y1 = y + 8.4
    wall(m, -hx, c0[1] - hz + .3, hx, c0[1] - hz + .3, y, y1, [LIME[2], LIME[0], WOOD[2]])
    for sx in (-1, 1): wall(m, sx * hx, c0[1] - hz, sx * hx, c0[1] + hz, y, y1, [LIME[2], LIME[0], WOOD[2]])
    for xd in (-4, 4): door(m, (xd, y, c0[1] + hz), (1, 0, 0), (0, 0, 1), 7.2, 7.6, 2, RED)
    for sx in (-1, 1): round_window(m, (sx * 9.4, y + 5.4, c0[1] + hz + .1), 1.3, (0, 0, 1))
    for x in (-hx, -hx / 2, hx / 2, hx): bracket(m, (x, y1 - .3, c0[1] + hz + .3), (x, y1 + 1.4, c0[1] + hz + 3.6), .6, .5, WOOD, GILT)
    ya, _ = roof_at(m, 0, 0, c0[1], 33, 28, 7.6, 7.5, y0=y1 + .3, curl=1.0, tile=TILE_OLD, moss=.2, colw=2.8, orn=False, seed=5)
    block(m, (0, ya - 4.2, c0[1]), (12.6, 4.8, 10.2), lambda f, j: STONE[1] if f != 't' else STONE[0], .2, 1)        # cổ đá đặc nối hai tầng, không hở
    y2 = ya + .6                                                                              # tầng hai thu nhỏ
    for x in (-5.4, 5.4):
        for z in (c0[1] - 4.2, c0[1] + 4.2): column(m, x, z, y2, 5.4, .65, 6)
    block(m, (0, y2, c0[1]), (11.6, 5.2, 9.2), lambda f, j: LIME[1] if f != 't' else LIME[0], 0, 1)
    door(m, (0, y2, c0[1] + 4.65), (1, 0, 0), (0, 0, 1), 4.4, 4.4, 2, RED)
    for sd in (-1, 1): round_window(m, (sd * 5.85, y2 + 2.6, c0[1]), 1.2, (sd, 0, 0)); round_window(m, (0, y2 + 2.6, c0[1] - 4.65), 1.2, (0, 0, -1))
    yb, _ = roof_at(m, 0, 0, c0[1], 22, 18, 6.6, 4.2, y0=y2 + 5.4, curl=1.0, tile=TILE_OLD, moss=.15, colw=2.4, seed=6)
    block(m, (0, yb - 3.6, c0[1]), (8.4, 4.1, 7.2), lambda f, j: STONE[1] if f != 't' else STONE[0], .2, 1); y3 = yb + .5
    block(m, (0, y3, c0[1]), (7.4, 3.8, 6.2), lambda f, j: LIME[1] if f != 't' else LIME[0], 0, 1)
    for sd in (-1, 1): round_window(m, (0, y3 + 2.0, c0[1] + sd * 3.15), 1.0, (0, 0, sd)); round_window(m, (sd * 3.75, y3 + 2.0, c0[1]), 1.0, (sd, 0, 0))
    yc, _ = roof_at(m, 0, 0, c0[1], 14.5, 12.5, 5.4, 0, y0=y3 + 3.8, curl=1.0, tile=TILE_OLD, moss=.1, colw=2.2, seed=7)       # đỉnh tháp nhọn
    finial(m, (0, yc, c0[1]), 8.8, 1.1)
    # hai nhà phụ hai bên
    for sx in (-1, 1):
        px = sx * 19.6
        for dx in (-3, 3):
            for dz in (-3, 3): column(m, px + dx, cz + dz, y, 5.2, .55, 6)
        block(m, (px, y, cz), (7.4, 4.8, 7.4), lambda f, j: LIME[1] if f != 't' else LIME[0], 0, 1)
        roof_at(m, px, y + 5.0, cz, 13.4, 13.4, 5.2, 1.6, curl=.9, tile=TILE_OLD, moss=.12, colw=2.6, seed=8 + sx)
    for sx in (-1, 1):                                                                         # lan can quanh đài
        railing(m, [V3(sx * 23.3, y, cz + 18.6), V3(sx * 23.3, y, cz - 19.6), V3(sx * 10, y, cz - 19.6)], 2.0, 5, 3.4, post=STONE)
        railing(m, [V3(sx * 23.3, y, cz + 18.6), V3(sx * 8.2, y, cz + 18.6)], 2.0, 5, 3.4, post=STONE)
    m.lathe([(.7, y), (1.4, y + .6), (1.1, y + 1.6), (1.7, y + 2.6), (.2, y + 3.1)], 8, lambda i, j: GILTD if i % 2 else (156, 108, 62), c=(0, 0, cz + 11))
    return finish(m, 3.4, .75, 4, .3)
# ---------------- cầu đá cong ----------------
def stone_bridge(lod=0):
    arch.set_lod(lod); m = M(); L = 60.0; W = 14.0; hw = W / 2
    top = lambda x: 2.4 + 6.8 * (1 - (x / (L / 2)) ** 2) ** .85
    xs = np.linspace(-L / 2, L / 2, 25 if lod == 0 else 9); nt = len(xs) - 1
    arc = lambda x: 7.0 * max(0.0, 1 - (x / 23.0) ** 2) ** .5 if abs(x) < 23 else 0.0
    for i in range(nt):                                                                         # mặt cầu bậc thang: mặt bậc + mặt đứng
        xa, xb = xs[i], xs[i + 1]; ya = top((xa + xb) / 2); col = STONE[0] if i % 2 else sh(STONE[0], .95); yp = top((xs[i - 1] + xa) / 2) if i else ya
        face(m, [V3(xa, ya, -hw + 1.4), V3(xb, ya, -hw + 1.4), V3(xb, ya, hw - 1.4), V3(xa, ya, hw - 1.4)], sh(col, 1.04), (0, 1, 0))
        for sd in (-1, 1): face(m, [V3(xa, ya, sd * (hw - 1.4)), V3(xb, ya, sd * (hw - 1.4)), V3(xb, ya, sd * hw), V3(xa, ya, sd * hw)], STONE[1], (0, 1, 0))
        if i: face(m, [V3(xa, min(ya, yp), -hw + 1.4), V3(xa, min(ya, yp), hw - 1.4), V3(xa, max(ya, yp), hw - 1.4), V3(xa, max(ya, yp), -hw + 1.4)], STONE[2], (-1 if ya > yp else 1, 0, 0))
    ex = np.linspace(-L / 2, L / 2, 41 if lod == 0 else 13)
    for sd in (-1, 1):                                                                          # mặt bên: tường chắn đá + vòm cuốn
        z = sd * hw
        for i in range(len(ex) - 1):
            xa, xb = ex[i], ex[i + 1]; ta, tb = top(xa) - .2, top(xb) - .2; aa, ab = arc(xa), arc(xb); c = STONE[1] if (i % 2) else STONE[0]
            if aa + ab > 0.05: face(m, [V3(xa, aa + 1.6 * (aa > 0), z), V3(xb, ab + 1.6 * (ab > 0), z), V3(xb, tb, z), V3(xa, ta, z)], c, V3(0, 0, sd))
            else: face(m, [V3(xa, 0, z), V3(xb, 0, z), V3(xb, tb, z), V3(xa, ta, z)], c, V3(0, 0, sd))
            if aa > 0 and ab > 0 and lod == 0:                                                   # vòng đá cuốn so le
                face(m, [V3(xa, aa, z + sd * .08), V3(xb, ab, z + sd * .08), V3(xb, ab + 1.6, z + sd * .08), V3(xa, aa + 1.6, z + sd * .08)], STONE[2] if i % 2 else (176, 150, 112), V3(0, 0, sd))
        for i in range(len(ex) - 1):                                                            # lòng vòm (gầm cầu)
            xa, xb = ex[i], ex[i + 1]
            if arc(xa) > 0 and arc(xb) > 0: face(m, [V3(xa, arc(xa), -hw), V3(xb, arc(xb), -hw), V3(xb, arc(xb), hw), V3(xa, arc(xa), hw)], sh(STONE[2], .9), (0, -1, 0))
        for e in (-1, 1):                                                                       # mặt đứng đầu cầu
            face(m, [V3(e * L / 2, 0, -hw), V3(e * L / 2, 0, hw), V3(e * L / 2, top(e * L / 2) - .2, hw), V3(e * L / 2, top(e * L / 2) - .2, -hw)], STONE[1], V3(e, 0, 0))
        P = [V3(x, top(x) + .1, z * .88) for x in np.linspace(-L / 2 + 2, L / 2 - 2, 7)]
        wallP = [V3(x, top(x) - .2, z * .94) for x in np.linspace(-L / 2 + 1.5, L / 2 - 1.5, 21 if lod == 0 else 8)]
        for i in range(len(wallP) - 1):                                                         # lan can đá thấp chạy theo vòm cầu
            a, b = wallP[i], wallP[i + 1]
            face(m, [a + V3(0, 0, -.8), b + V3(0, 0, -.8), b + V3(0, 1.7, -.8), a + V3(0, 1.7, -.8)], STONE[1], V3(0, 0, -1)); face(m, [a + V3(0, 0, .8), b + V3(0, 0, .8), b + V3(0, 1.7, .8), a + V3(0, 1.7, .8)], STONE[1], V3(0, 0, 1))
            face(m, [a + V3(0, 1.7, -.8), b + V3(0, 1.7, -.8), b + V3(0, 1.7, .8), a + V3(0, 1.7, .8)], STONE[0], (0, 1, 0))
        for h_, s_ in ((-1, 1), (1, -1)):                                                         # rồng đá lan can: đuôi ở đầu cầu, đầu hướng đỉnh cầu
            ang = np.linspace(h_ * (L / 2 - 2.4), h_ * 3.5, 14)
            Pd = [V3(x, top(x) + 3.0 + .6 * math.sin((j / 13) * 6.4 * h_ * (-1)), z * .94) for j, x in enumerate(ang)]
            dragon(m, Pd, 1.3, cols=STONE, crest=[JADE[0], JADE[1], JADE[2]], detail=1)
        for e in (-1, 1):                                                                       # trụ đầu cầu có búp sen
            block(m, (e * (L / 2 - .9), top(e * (L / 2 - .9)) - .2, z * .94), (1.8, 4.2, 1.8), stone_cols(STONE), .2, 1)
            m.lathe([(.5, top(e * (L / 2 - .9)) + 4.0), (1.2, top(e * (L / 2 - .9)) + 4.5), (.9, top(e * (L / 2 - .9)) + 5.4), (.05, top(e * (L / 2 - .9)) + 6.4)], 6, lambda i, j: PINK[1] if i < 2 else GILT, c=(e * (L / 2 - .9), 0, z * .94))
    return finish(m, 3.0, .55, 9, .15)
# ---------------- nhà sàn ----------------
def stilt_house(lod=0):
    arch.set_lod(lod); m = M(); fy = 6.8
    for x in (-9.5, -3.2, 3.2, 9.5):
        for z in (-5.6, 5.6):
            lathe_open(m, [(1.1, 0), (1.15, .5), (.62, .6), (.56, fy)], 5 if lod == 0 else 4, lambda i, j: STONE[1] if i == 0 else WOOD[1 + j % 2], (x, 0, z))
    for z in (-5.6, 0, 5.6): m.tube([V3(-10.4, fy - 1.0, z), V3(10.4, fy - 1.0, z)], .34, WOOD[2], 4)
    block(m, (0, fy, 0), (24, .8, 16.4), lambda f, j: WOOD[0] if f == 't' else WOOD[2] if f == 'b' else WOOD[1], 0, 1)           # sàn
    block(m, (0, fy, 7.6), (14, .8, 3.6), lambda f, j: WOOD[0] if f == 't' else WOOD[1], 0, 1)                                 # hiên trước
    for i in range(10):                                                                                                       # cầu thang gỗ
        y = fy * (i + 1) / 10 + .0; z = 14.4 - i * .72; block(m, (0, y - .3, z), (3.6, .5, .85), lambda f, j: WOOD[0] if f == 't' else WOOD[2], 0, 1)
    for s in (-1, 1): m.tube([V3(s * 1.9, 0.4, 14.9), V3(s * 1.9, fy + 3.2, 7.4)], .17, WOOD[2], 4)
    wy = fy + .8
    for sd in (-1, 1):
        for i in range(8 if lod == 0 else 2):                                                                                   # vách ván đứng, ván xen màu
            x0 = -9.6 + i * 2.4
            face(m, [V3(x0, wy, sd * 7.3), V3(x0 + 2.4, wy, sd * 7.3), V3(x0 + 2.4, wy + 5, sd * 7.3), V3(x0, wy + 5, sd * 7.3)], WOOD[(i % 2) * 0 + 0] if i % 2 else (196, 146, 92), V3(0, 0, sd))
    for sx in (-1, 1): face(m, [V3(sx * 9.6, wy, -7.3), V3(sx * 9.6, wy, 7.3), V3(sx * 9.6, wy + 5, 7.3), V3(sx * 9.6, wy + 5, -7.3)], WOOD[1], V3(sx, 0, 0))
    door(m, (-3.6, wy, 7.35), (1, 0, 0), (0, 0, 1), 3.6, 4.4, 2, [WOOD[0], WOOD[1], WOOD[2]])
    for x in (3.4, 7.2): face(m, [V3(x - 1.1, wy + 1.6, 7.36), V3(x + 1.1, wy + 1.6, 7.36), V3(x + 1.1, wy + 3.6, 7.36), V3(x - 1.1, wy + 3.6, 7.36)], INK, (0, 0, 1))
    railing(m, [V3(-6.8, wy, 9.4), V3(-2.2, wy, 9.4)], 2.2, 5, 1.0, rail=WOOD, post=[WOOD[1]] * 3); railing(m, [V3(2.2, wy, 9.4), V3(6.8, wy, 9.4)], 2.2, 5, 1.0, rail=WOOD, post=[WOOD[1]] * 3)
    block(m, (0, wy + 5, 0), (19.6, .6, 15.6), lambda f, j: WOOD[2], 0, 1)
    saddle_roof(m, 17.6, 13.4, 5.8, wy + 5.4, 2.2, THATCH, 5, 1.6, 1.8)
    for i in range(3): m.blob((-7 + i * 1.7, 0.7, 8.6), (.8, .7, .8), (JADE[0], JADE[1], JADE[2]), i, .05, 5, 2)
    return finish(m, 2.2, .35, 2, .1)
# ---------------- sạp chợ ----------------
def market_stall(lod=0):
    arch.set_lod(lod); m = M(); S = [(236, 74, 66), (255, 246, 226)]
    for x in (-4.3, 4.3):
        for z in (-3.2, 3.2): m.tube([V3(x, 0, z), V3(x, 8.6 if z < 0 else 7.2, z)], [.28, .24], WOOD[1], 5)
    m.tube([V3(-4.6, 8.7, -3.2), V3(4.6, 8.7, -3.2)], .22, WOOD[2], 4); m.tube([V3(-4.6, 7.3, 3.4), V3(4.6, 7.3, 3.4)], .22, WOOD[2], 4)
    n = 8
    for i in range(n):                                                                                                     # mái vải sọc dốc xuống trước, mép răng cưa
        xa, xb = -5.4 + 10.8 * i / n, -5.4 + 10.8 * (i + 1) / n; c = S[i % 2]
        face(m, [V3(xa, 8.9, -3.6), V3(xb, 8.9, -3.6), V3(xb, 7.5, 4.2), V3(xa, 7.5, 4.2)], c, (0, 1, .4))
        face(m, [V3(xa, 7.5, 4.2), V3(xb, 7.5, 4.2), V3((xa + xb) / 2, 6.4, 4.5)], sh(c, .92), (0, 0, 1))
        face(m, [V3(xa, 8.9, -3.6), V3(xb, 8.9, -3.6), V3(xb, 8.2, -3.8), V3(xa, 8.2, -3.8)], sh(c, .85), (0, 0, -1))
    block(m, (0, 0, 1.4), (9.2, 3.0, 2.8), lambda f, j: WOOD[0] if f == 't' else WOOD[1], .12, 1)                              # quầy
    for i, (x, col) in enumerate(((-3.2, (255, 150, 60)), (-.8, (130, 200, 90)), (1.6, (240, 80, 90)), (3.6, (255, 214, 80)))):
        m.lathe([(1.1, 3.0), (1.3, 3.4), (1.5, 3.9), (1.3, 4.0)], 7, WOOD[(i + 1) % 3], c=(x, 0, 1.4))
        for q in range(5): m.blob((x + math.sin(q * 1.3) * .6, 4.3, 1.4 + math.cos(q * 1.3) * .5), .48, (sh(col, 1.2), col, sh(col, .75)), q + i, .05, 5, 2)
    for x in (-3.4, 3.4): block(m, (x, 0, -1.8), (2.4, 2.2, 1.8), lambda f, j: WOOD[1] if f != 't' else WOOD[0], .1, 1)
    m.lathe([(.5, 3.5), (1.3, 4.3), (1.1, 5.3), (.4, 5.9)], 8, (206, 142, 86), c=(0, 0, -1.8))
    for x, c in ((-3.8, (255, 92, 70)), (3.8, (255, 190, 70))): m.lathe([(.25, 6.6), (.9, 6.0), (1.0, 5.2), (.4, 4.7)], 7, c, c=(x, 0, 3.8)); m.tube([V3(x, 7.3, 3.8), V3(x, 6.6, 3.8)], .05, BRZ, 3)
    block(m, (0, 4.4, 3.9), (4.6, 1.4, .3), lambda f, j: GILT if f == 'f' else WOOD[2], 0, 1)
    return finish(m, 1.4, .3, 2, 0)
# ---------------- thủy đình ----------------
def water_pavilion(lod=0):
    arch.set_lod(lod); m = M()
    block(m, (0, 0, 0), (26, 1.2, 26), lambda f, j: STONE[2] if f != 't' else STONE[1], .3, 1, taper=(25, 25))
    y = 1.2 + plinth(m, (0, 1.2, 0), 24, 24, [(1.4, 0)], STONE, .2) - 1.2 + 0
    y = 2.6
    for x in (-8.6, 8.6):
        for z in (-8.6, 8.6): column(m, x, z, y, 8.6, 1.0, 8)
    for x in (0,):
        for z in (-8.6, 8.6): column(m, x, z, y, 8.6, .8, 6); column(m, z, x, y, 8.6, .8, 6)
    y1 = y + 8.6
    for s in (-1, 1):
        railing(m, [V3(-8.8, y, s * 9.8), V3(-2.4, y, s * 9.8)], 2.2, 3.4, 1.1, post=STONE); railing(m, [V3(2.4, y, s * 9.8), V3(8.8, y, s * 9.8)], 2.2, 3.4, 1.1, post=STONE)
        railing(m, [V3(s * 9.8, y, -8.8), V3(s * 9.8, y, 8.8)], 2.2, 4.4, 1.1, post=STONE)
    for x in (-8.6, 0, 8.6):
        for z in (-8.6, 8.6): bracket(m, (x * 1, y1 - .3, z), (x * 1.34 if abs(x) > 1 else x, y1 + 1.6, z * 1.3), .6, .5, WOOD, GILT)
    block(m, (0, y1 - 1.2, 0), (19.2, 1.2, 19.2), lambda f, j: WOOD[2], 0, 1)
    ya, _ = roof(m, 25.8, 25.8, 7.4, 0, y0=y1 + .4, curl=1.0, tile=TILE_JADE, colw=2.8, seed=11, hipcol=CREAM)
    block(m, (0, ya - .8, 0), (8.4, 4.0, 8.4), lambda f, j: CREAM if f != 't' else CREAMD, 0, 1)
    for sd, n in ((1, (0, 0, 1)), (-1, (0, 0, -1))): round_window(m, (0, ya + 1.2, sd * 4.25), 1.3, n)
    for sd, n in ((1, (1, 0, 0)), (-1, (-1, 0, 0))): round_window(m, (sd * 4.25, ya + 1.2, 0), 1.3, n)
    yb, _ = roof(m, 14.6, 14.6, 5.4, 0, y0=ya + 3.0, curl=.9, tile=TILE_JADE, colw=2.4, seed=12)
    m.lathe([(.4, yb), (1.5, yb + 1.2), (1.9, yb + 2.4), (1.4, yb + 3.6), (.2, yb + 4.4)], 8, lambda i, j: GILT if i % 2 else GILTD)
    return finish(m, 2.4, .45, 5, .0, floor=0)
# ---------------- cổng đổ rêu ----------------
def gate_ruin(lod=0):
    arch.set_lod(lod); m = M(); S = STONE
    plinth(m, (0, 0, 0), 30, 9, [(.9, 0), (.9, 1.2)], S, .15)
    hexa = lambda x, top, w: lathe_open(m, [(w * .62, 1.8), (w * .56, top)], 6, lambda i, j: S[(j % 2)] if j != 0 else S[1], (x, 0, 0), caps=True)
    block(m, (-10.5, 1.8, 0), (4.6, 1.4, 4.6), stone_cols(S), .3, 1); hexa(-10.5, 20.8, 3.4)
    block(m, (10.5, 1.8, 0), (4.6, 1.4, 4.6), stone_cols(S), .3, 1); hexa(10.5, 12.6, 3.4)
    m.tube([V3(10.5, 12.6, 0), V3(10.5, 15.4, .5)], [1.1, .6], S[1], 4)                                                      # ngọn trụ gãy lởm chởm
    block(m, (-5.0, 17.2, 0), (13.4, 2.4, 3.2), lambda f, j: S[1] if f != 't' else S[0], .3, 1)                              # xà ngang còn nửa
    for i in range(3): m.box((-12 + i * 1.3, 20.8 + .6, 1.0), (.9, .6, 1.4), (150, 140, 120), rotZ(.2 * i))
    r = M(); roof(r, 13, 8, 4.0, 2.4, y0=0, curl=.6, tile=TILE_OLD, rows=3, colw=3.0, moss=.5, seed=2, horns=False, ridge=False, soffit=False); r.V = [v for v in r.V]; m.join(r, rotZ(0), (-8.6, 19.5, 0))
    for i, (x, z, a) in enumerate(((2.8, 6.2, .5), (-.8, 5.4, 1.2), (5.4, 4.6, -.3))): m.box((x, 1.9, z), (3.8, 1.8, 2.6), S[1 + i % 2], rotY(a))
    m.box((6.4, 2.6, -3.4), (5.0, 1.6, 2.4), S[0], rotZ(.14) @ rotY(.4)); m.box((-2.2, 2.2, -4.2), (3.0, 3.0, 3.0), S[1], rotY(.8))
    for sx in (-1, 1):
        for i in range(5): m.blade((sx * (6 + i * 1.7), 1.6, 3.6 + i % 2), (sx * (6 + i * 1.7) + .7, 3.8 + i % 3, 3.6 + i % 2), .5, .12, [LEAF[2], LEAF[1], LEAF[0]], side=(1, 0, 0), n=2)
    for i in range(6): m.blade((-10.2 + (i % 3) * .8, 19.2 - i * .6, 2.4), (-10.2 + (i % 3) * .8 + .3, 10.2 - i, 2.7), .5, .2, [LEAF[2], LEAF[1], LEAF[1], LEAF[0]], bend=(0, 0, .5), n=4)       # dây leo
    for q in range(5): m.blob((-12 + q * 2.6, 1.8, 3.0 + (q % 2)), (1.6, .8, 1.4), LEAF, q, .12, 6, 2)
    return finish(m, 8.0, .85, 6, .45)
# ---------------- bậc đá vách núi ----------------
def cliff_stairs(lod=0):
    arch.set_lod(lod); m = M(); n = 20; W = 12.0
    for i in range(n):
        y0, y1 = 20.0 * i / n, 20.0 * (i + 1) / n; z = 20 - i * 2.0; jx = (rnd(i, 1) - .5) * .6
        block(m, (jx, y0, z - 1.0), (W - .6 + (rnd(i, 2) - .5) * 1.0, 1.0, 2.0), lambda f, j, i=i: STONE[0] if f == 't' and i % 2 else STONE[1] if f == 't' else STONE[2] if f in 'lr' else (STONE[1]), .12, 1)
        if i % 5 == 4 and lod == 0:                                                                                           # chiếu nghỉ, đèn đá
            block(m, (0, y1, z - 3.0), (W + 1, .8, 3.2), lambda f, j: STONE[0] if f == 't' else STONE[2], .15, 1)
            for sx in (-1, 1): block(m, (sx * (W / 2 + .6), y1, z - 3.0), (1.4, 3.0, 1.4), stone_cols(STONE), .2, 1); m.lathe([(.2, y1 + 3.0), (.9, y1 + 3.6), (.9, y1 + 4.4), (.1, y1 + 5.2)], 6, lambda a, j: (255, 214, 120) if a else GILTD, c=(sx * (W / 2 + .6), 0, z - 3.0))
    ROCK = [(158, 156, 142), (124, 124, 114), (88, 90, 88)]
    for sx in (-1, 1):                                                                                                         # vách đá hai bên, rêu phủ
        for i in range(7):
            t = i / 6; m.blob((sx * (W / 2 + 2.6 + rnd(i, 4) * 1.6), 3.4 + t * 12, 15 - t * 30), (3.4 + rnd(i, 5) * 1.4, 3.2 + rnd(i, 6) * 1.2, 4.2), ROCK, i + sx, .3, 6, 3)
        P = [V3(sx * (W / 2 - .3), 20.0 * i / n + 1.4, 19 - i * 2.0) for i in range(n)]
        railing(m, P[:-1], 1.4, 6, 3.0, rail=WOOD, post=STONE, nbal=False, rr=.16) if lod == 0 else None
    return finish(m, 9.0, .8, 8, .5)

def sized(fn, **kw): return lambda: norm(fn(), **kw)
JOBS = {
    'WorldCommunalHouse': (sized(communal_house, w=60, h=34, d=34), {}),
    'WorldTemple': (sized(temple, w=50, h=46, d=50), {}),
    'WorldStoneBridge': (sized(stone_bridge, w=60, d=14), {}),
    'WorldStiltHouse': (sized(stilt_house, w=24, h=20, d=18), {}),
    'WorldWaterPavilion': (sized(water_pavilion, w=26, h=26, d=26), {}),
    'WorldGateRuin': (sized(gate_ruin, w=30, h=24), {}), 'WorldCliffStairs': (sized(cliff_stairs, h=20, d=40), {}),
}
