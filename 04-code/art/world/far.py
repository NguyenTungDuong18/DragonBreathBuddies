"""Mesh xa `<Tên>Far` (<= 500 tam giác) cùng dáng và màu với bản gần: khối hộp, mái chóp một hàng, tiện thô. Cỡ bao ép về đúng cỡ bản gần."""
import arch
from arch import *
from bbox import info
def like(m, name):
    """Ép mesh xa về đúng cỡ bao của bản gần đã dựng"""
    lo, hi = info('World' + name)[:2]; V = np.array(m.V); a, b = V.min(0), V.max(0); k = (hi - lo) / np.maximum(b - a, 1e-6)
    m.V = [(v - a) * k + lo for v in m.V]; return m

def _roof(m, w, d, h, y0, rl=0.0, tile=TILE): return roof(m, w, d, h, rl, y0=y0, curl=1.0, tile=tile, rows=1, orn=False)[0]
def pagoda_far():
    from towers import PAG_W, PAG_H
    arch.set_lod(1); m = M(); block(m, (0, 0, 0), (43, 7, 43), lambda f, j: STONE[1] if f != 't' else STONE[0], 0, 1); y = 7
    for i, (w, h) in enumerate(zip(PAG_W, PAG_H)):
        t = h * .64; E = w / 2 + 7.4 - i * .55; I = PAG_W[i + 1] / 2 if i < 6 else .6; hr = h - t if i < 6 else 8.4
        block(m, (0, y, 0), (w, t + .6, w), lambda f, j: RED[1] if j else mix(RED[2], INK, .3), 0, 2, top=False)
        for k in range(4):                                                                         # mái vênh góc: mỗi phía hai nửa gập ở giữa
            q = M(); c = TILE[1]; L_, C_, R_ = V3(-E - 1, y + t + 2.2, E + 1), V3(0, y + t - .2, E), V3(E + 1, y + t + 2.2, E + 1); a, b = V3(-I, y + t + hr, I), V3(I, y + t + hr, I)
            face(q, [L_, C_, a], c, (0, 1, 1)); face(q, [C_, b, a], c, (0, 1, 1)); face(q, [C_, R_, b], c, (0, 1, 1)); face(q, [L_, C_, V3(0, y + t, 0)], RED[2], (0, -1, 0)); face(q, [C_, R_, V3(0, y + t, 0)], RED[2], (0, -1, 0)); m.join(q, rotY(k * math.pi / 2))
        y += h if i < 6 else t + 8.4
    m.lathe([(2.6, y - .4), (1.8, y + 2), (1.0, y + 11), (.9, y + 14), (.05, y + 17.6)], 5, GILT); return like(m, 'PagodaTower')

def cham_great_far():
    arch.set_lod(1); m = M(); S = [(226, 186, 136), (200, 160, 112)]; block(m, (0, 0, 0), (42, 8, 42), S[1], 0, 1); y = 8.0
    for i, (w, h) in enumerate(((28.0, 33.0), (20.6, 18.5), (15.0, 13.0), (10.6, 9.0))):
        block(m, (0, y, 0), (w, h - 2.4, w), lambda f, j: BRICKC[1], 0, 1); block(m, (0, y + h - 2.4, 0), (w * 1.12, 2.2, w * 1.12), S[1], 0, 1, bottom=True)
        for k in range(4): q = M(); block(q, (0, y + 2, w / 2), (w * .3, h * .62, 1.2), S[0], 0, 1); m.join(q, rotY(k * math.pi / 2))
        if i < 2:
            for sx in (-1, 1):
                for sz in (-1, 1): m.lathe([(1.9 - i * .4, y + h), (1.6 - i * .4, y + h + 5 - i), (.05, y + h + 9 - i * 2)], 4, BRICKC[0], c=(sx * w * .42, 0, sz * w * .42), phase=.5)
        y += h - .1
    m.lathe([(5.2, y), (5.8, y + 2.4), (3.4, y + 6), (2.4, y + 8), (2.0, y + 11), (.1, y + 13.6)], 4, S[0]); block(m, (0, 0, 17), (13, 23, 13), lambda f, j: BRICKC[1], 0, 1, taper=(12, 12)); m.lathe([(7, 23), (4, 27), (.1, 32)], 4, S[1], c=(0, 0, 17), phase=.5)
    face(m, [V3(-2.8, 8, 23.7), V3(2.8, 8, 23.7), V3(2.8, 17, 23.7), V3(0, 20, 23.7), V3(-2.8, 17, 23.7)], INK, (0, 0, 1)); face(m, [V3(-4, 0, 31), V3(4, 0, 31), V3(4, 8, 22), V3(-4, 8, 22)], S[1], (0, 1, 1)); return like(m, 'ChamGreat')

def gate_far():
    arch.set_lod(1); m = M()
    for sx in (-1, 1): block(m, (sx * 30, 0, 0), (30, 32, 22), lambda f, j: BRICK[1] if f in 'fblr' else STONE[0], 0, 1)
    block(m, (0, 30, 0), (30.4, 4.0, 22), lambda f, j: BRICK[0] if f in 'fb' else STONE[1], 0, 1); block(m, (0, 32, 0), (92, 2.6, 25), lambda f, j: STONE[1], 0, 1)
    block(m, (0, 35, 0), (50, 7.8, 11), lambda f, j: LIME[1] if f != 't' else LIME[0], 0, 1); y = _roof(m, 62, 22, 8, 43, 19)
    block(m, (0, y - .6, 0), (13, 4, 8), lambda f, j: LIME[1], 0, 1); _roof(m, 19, 14, 5.6, y + 2.4, 4.6)
    for sx in (-1, 1): block(m, (sx * 38, 35, 0), (7.4, 4.8, 7.4), lambda f, j: LIME[1], 0, 1); _roof(m, 17.6, 15.6, 6, 40.2, 2.4)
    return like(m, 'GateGrand')

def wall_tower_far():
    arch.set_lod(1); m = M(); block(m, (0, 0, 0), (16, 19.8, 16), lambda f, j: BRICK[1] if f != 't' else STONE[0], 0, 1); block(m, (0, 21, 0), (10.4, 5.2, 10.4), lambda f, j: LIME[1], 0, 1)
    y = _roof(m, 16, 16, 5.8, 26.2); m.lathe([(.5, y), (.05, y + 3.6)], 4, GILT); return like(m, 'WallTower')

def cham_far():
    arch.set_lod(1); m = M(); y = plinth(m, (0, 0, 0), 20, 20, [(2.0, 0), (2.4, 1.4)], [(214, 176, 126)] * 3, 0, 1)
    for w, h in ((14.2, 13.0), (11.0, 9.4), (8.2, 7.4), (5.6, 5.0)): block(m, (0, y, 0), (w, h, w), lambda f, j: BRICKC[1] if f != 't' else (226, 186, 136), 0, 1); y += h + 1.35
    m.lathe([(2.4, y - 1.0), (2.8, y + 1.2), (1.4, y + 3.6), (.9, y + 5.6), (.05, y + 10.8)], 6, lambda i, j: BRICKC[0] if i < 3 else GILT); return like(m, 'ChamTower')

def lighthouse_far():
    arch.set_lod(1); m = M(); W_ = (236, 228, 210); m.lathe([(16.4, 0), (15.0, 9.4), (10.6, 10)], 10, STONE[1], phase=.5); r = lambda y: 10.6 - 4.2 * min(1, max(0, (y - 10) / 94)) ** .8
    for q in range(6): a, b = 10 + q * 94 / 6, 10 + (q + 1) * 94 / 6; m.lathe([(r(a), a), (r(b), b)], 9, BRICK[0] if q % 2 else W_, phase=.5)
    P = []
    for q in range(15): t = q / 14; a = 1.1 + t * 2.35 * 6.2832; y = 13 + 76 * t; P.append(V3(math.sin(a) * (r(y) + 2), y, math.cos(a) * (r(y) + 2)))
    a = 1.1 + 2.35 * 6.2832; o = V3(math.sin(a), 0, math.cos(a)); tn = V3(math.cos(a), 0, -math.sin(a)); P += [P[-1] + tn * 7 + o * 2 + V3(0, 5.5, 0), P[-1] + tn * 7 + o * 14 + V3(0, 9, 0)]
    m.tube(P, 2.0, (150, 166, 162), 4); m.blob(P[-1] + o * 2, (3, 2.4, 3.4), STONE, 1, .05, 4, 2)
    m.lathe([(9.8, 104), (9.8, 107), (5.8, 107), (5.8, 119)], 8, (244, 222, 150), phase=.5)
    for k in range(4): q = M(); face(q, [V3(-10.5, 121.6, 10.5), V3(0, 119.4, 9.2), V3(0, 128, 0)], TILE[1], (0, 1, 1)); face(q, [V3(0, 119.4, 9.2), V3(10.5, 121.6, 10.5), V3(0, 128, 0)], TILE[1], (0, 1, 1)); face(q, [V3(-10.5, 121.6, 10.5), V3(0, 119.4, 9.2), V3(10.5, 121.6, 10.5), V3(0, 119.2, 0)], RED[2], (0, -1, 0)); m.join(q, rotY(k * math.pi / 2))
    m.lathe([(1.8, 127.6), (1.4, 133), (.05, 140)], 5, GILT); return like(m, 'Lighthouse')

def statue_far():
    arch.set_lod(1); m = M(); y = plinth(m, (0, 0, 0), 24, 24, [(2.4, 0), (2.4, 2.8)], STONE, 0, 1)
    P = curve([(7.2, y + 5.2, -4.4), (-7.0, y + 10, -2.4), (7.4, y + 17, 1.0), (-7.2, y + 24.4, 3.0), (6.0, y + 31.6, 1.8), (-4.6, y + 37.4, 3.6), (0.4, y + 42.4, 8.0), (0, y + 44.4, 16.0)], 12)
    m.tube(P, lambda t: 1.0 + 2.4 * min(1, t * 2.4), lambda i, j: STONE[1] if j % 2 else JADE[1], 5); m.blob(P[-1] + V3(0, .5, 1.5), (2.8, 2.2, 3.6), (STONE[0], STONE[1], STONE[2]), 3, .05, 5, 2)
    return like(m, 'DragonStatue')

def drum_mon_far():
    arch.set_lod(1); m = M(); lathe_open(m, [(25.0, 0), (25.0, 4.4), (22.4, 4.9), (22.4, 6)], 12, STONE[1], phase=.5)
    lathe_open(m, [(21.0, 6.2), (16.8, 11.6), (15.6, 16.0), (16.8, 21.0), (20.0, 26.0), (23.0, 33.4), (23.4, 34.4)], 14, lambda i, j: (176, 128, 70) if (i + j) % 3 else (110, 176, 150), caps=False)
    m.add([V3(math.sin(i / 14 * 6.2832) * 23.2, 34.9, math.cos(i / 14 * 6.2832) * 23.2) for i in range(14)], [tuple(range(14))], [(214, 172, 96)], False); return like(m, 'DrumMonument')

def communal_far():
    arch.set_lod(1); m = M(); y = plinth(m, (0, 0, -1.5), 54, 27, [(1.4, 0), (1.5, 1.2)], STONE, 0, 1)
    block(m, (0, y, -1.5), (42, 10.4, 20), lambda f, j: LIME[1] if f != 't' else LIME[0], 0, 1); _roof(m, 62, 36, 13.5, y + 10.8, 14.5); return like(m, 'CommunalHouse')

def temple_far():
    arch.set_lod(1); m = M(); y = plinth(m, (0, 0, -4), 50, 42, [(1.6, 0), (1.6, 1.4), (1.6, 1.4)], STONE, 0, 1)
    block(m, (0, y, -6), (22, 8.4, 19), lambda f, j: LIME[1], 0, 1); k = M(); ya = _roof(k, 33, 28, 7.6, y + 8.7, 7.5); block(k, (0, ya - 4, 0), (12, 4.6, 10), lambda f, j: STONE[1], 0, 1)
    block(k, (0, ya + .6, 0), (11.6, 5.2, 9.2), lambda f, j: LIME[1], 0, 1); yb = _roof(k, 22, 18, 6.6, ya + 6, 4.2)
    block(k, (0, yb - 3, 0), (7.8, 7.3, 6.6), lambda f, j: LIME[1], 0, 1); yc = _roof(k, 14.5, 12.5, 5.4, yb + 4.3); k.lathe([(1, yc), (.05, yc + 9)], 4, GILT); m.join(k, None, (0, 0, -6))
    for sx in (-1, 1): block(m, (sx * 19.6, y, -4), (7.4, 4.8, 7.4), lambda f, j: LIME[1], 0, 1); _roof(m, 13.4, 13.4, 5.2, y + 5, 1.6)
    return like(m, 'Temple')

def bridge_far():
    arch.set_lod(1); m = M(); L = 60.0; hw = 7.0; xs = np.linspace(-L / 2, L / 2, 9); top = lambda x: 2.4 + 6.8 * (1 - (x / (L / 2)) ** 2) ** .85
    for i in range(8):
        xa, xb = xs[i], xs[i + 1]; face(m, [V3(xa, top(xa), -hw), V3(xb, top(xb), -hw), V3(xb, top(xb), hw), V3(xa, top(xa), hw)], STONE[0], (0, 1, 0))
        for sd in (-1, 1): face(m, [V3(xa, 0 if abs(xa) > 23 else top(xa) - 2.4, sd * hw), V3(xb, 0 if abs(xb) > 23 else top(xb) - 2.4, sd * hw), V3(xb, top(xb), sd * hw), V3(xa, top(xa), sd * hw)], STONE[1], V3(0, 0, sd))
    return like(m, 'StoneBridge')

def water_far():
    arch.set_lod(1); m = M(); block(m, (0, 0, 0), (26, 2.6, 26), lambda f, j: STONE[1], 0, 1); y = 2.6
    block(m, (0, y, 0), (18, 8.6, 18), lambda f, j: RED[1] if f != 't' else WOOD[2], 0, 1); ya = _roof(m, 25.8, 25.8, 7.4, y + 9, tile=TILE_JADE)
    block(m, (0, ya - .8, 0), (8.4, 4, 8.4), lambda f, j: CREAM, 0, 1); yb = _roof(m, 14.6, 14.6, 5.4, ya + 3.0, tile=TILE_JADE); m.lathe([(1.5, yb), (.05, yb + 4.4)], 4, GILT); return like(m, 'WaterPavilion')

JOBS = {'WorldPagodaTowerFar': (pagoda_far, {}), 'WorldGateGrandFar': (gate_far, {}), 'WorldWallTowerFar': (wall_tower_far, {}), 'WorldChamTowerFar': (cham_far, {}), 'WorldChamGreatFar': (cham_great_far, {}), 'WorldLighthouseFar': (lighthouse_far, {}),
        'WorldDragonStatueFar': (statue_far, {}), 'WorldDrumMonumentFar': (drum_mon_far, {}), 'WorldCommunalHouseFar': (communal_far, {}), 'WorldTempleFar': (temple_far, {}), 'WorldStoneBridgeFar': (bridge_far, {}), 'WorldWaterPavilionFar': (water_far, {})}
