"""Mesh nhỏ cho đội map: núi xa C/D, thửa ruộng lúa xanh/vàng, chòi canh ruộng, cụm cây bám vách đá."""
import arch
from arch import *

def far_c():
    """Bóng núi xa kiểu cột đá vôi: ba trụ cao nhọn, màu đặc nhạt"""
    arch.set_lod(0); m = M(); T = [(204, 226, 236), (174, 204, 222), (146, 184, 208)]
    for i, (x, z, r, h) in enumerate(((-30, 6, 15, 150), (6, -8, 20, 175), (40, 8, 13, 112), (-6, 14, 10, 78))):
        m.lathe([(r * .95, -8), (r * 1.0, h * .25), (r * .8, h * .55), (r * .55, h * .8), (r * .2, h * .95), (.1, h)], 5, lambda a, j, i=i: T[0] if j in (1, 2) and a > 1 else T[1] if j in (0, 1, 2, 3) else T[2], c=(x, 0, z), phase=i * .3)
    return m
def far_d():
    """Dải đồi thấp nối nhau với một đỉnh cao lệch: dáng bầu, thoải"""
    arch.set_lod(0); m = M(); T = [(200, 224, 224), (170, 202, 210), (140, 180, 196)]
    for i, (x, z, r, h) in enumerate(((-52, 0, 28, 46), (-18, -6, 24, 64), (16, 4, 30, 118), (52, -4, 26, 52), (78, 10, 18, 36))):
        m.lathe([(r * 1.05, -8), (r, h * .28), (r * .78, h * .6), (r * .4, h * .88), (.1, h)], 7, lambda a, j: T[0] if j in (1, 2, 3) and a > 1 else T[1] if j in (0, 1, 2, 3, 4) else T[2], c=(x, 0, z), k=(1, 1, .8), phase=i * .5)
    return m
def rice_field(gold=False):
    """Thửa ruộng 12x12: bờ đất, mặt nước, ba mươi sáu khóm lúa; gold: bông vàng cúi"""
    arch.set_lod(0); m = M(); MUD = [(168, 126, 88), (140, 102, 72), (104, 76, 58)]
    G = [(250, 214, 96), (228, 180, 70), (190, 140, 56)] if gold else [(150, 214, 92), (96, 176, 78), (54, 128, 72)]
    for sd in (-1, 1):
        block(m, (0, 0, sd * 5.7), (12, .9, .6), lambda f, j: MUD[0] if f == 't' else MUD[1], .1, 1); block(m, (sd * 5.7, 0, 0), (.6, .9, 10.8), lambda f, j: MUD[0] if f == 't' else MUD[1], .1, 1)
    face(m, [V3(-5.4, .45, -5.4), V3(5.4, .45, -5.4), V3(5.4, .45, 5.4), V3(-5.4, .45, 5.4)], (120, 176, 150) if not gold else (176, 170, 120), (0, 1, 0))
    for i in range(6):
        for j in range(6):
            x, z = -4.5 + i * 1.8 + .25 * (rnd(i, j) - .5), -4.5 + j * 1.8 + .25 * (rnd(j, i, 3) - .5); k = 1 + .25 * rnd(i, j, 9)
            lathe_open(m, [(.7, .45), (.5, 1.3 * k), (.12, 2.0 * k)], 4, lambda a, q: G[min(2, 2 - a)] if not gold or a < 1 else G[0], (x, 0, z), phase=rnd(i, j) * 4, caps=False)
            if gold: m.blob((x + .35, 1.8 * k, z), (.5, .22, .22), (G[0], G[0], G[1]), i * 7 + j, 0, 4, 2)
    return finish(m, 1.0, .25, 21, 0, tone=False)
def field_hut():
    """Chòi canh ruộng 6x6 cao 8: bốn cột, sàn, mái tranh chóp, thang tre"""
    arch.set_lod(0); m = M()
    for x in (-2.4, 2.4):
        for z in (-2.4, 2.4): m.tube([V3(x, 0, z), V3(x * .9, 3.4, z * .9)], [.3, .26], WOOD[1], 4)
    block(m, (0, 3.2, 0), (6, .5, 6), lambda f, j: WOOD[0] if f == 't' else WOOD[2], 0, 1)
    for sd in (-1, 1):
        face(m, [V3(-2.5, 3.7, sd * 2.6), V3(2.5, 3.7, sd * 2.6), V3(2.5, 4.9, sd * 2.6), V3(-2.5, 4.9, sd * 2.6)], WOOD[1], V3(0, 0, sd)); face(m, [V3(sd * 2.6, 3.7, -2.5), V3(sd * 2.6, 3.7, 2.5), V3(sd * 2.6, 4.9, 2.5), V3(sd * 2.6, 4.9, -2.5)], WOOD[1], V3(sd, 0, 0))
    for x in (-2.4, 2.4):
        for z in (-2.4, 2.4): m.tube([V3(x * .9, 3.4, z * .9), V3(x * .85, 6.2, z * .85)], .2, WOOD[2], 4)
    P = THATCH
    m.lathe([(4.6, 5.6), (4.2, 6.0), (2.4, 7.0), (.15, 8.0)], 4, lambda i, j: P[(i + j) % 2] if i < 2 else P[1], phase=.5)
    m.tube([V3(-.8, 0, 3.8), V3(-.7, 3.4, 2.7)], .14, WOOD[0], 4); m.tube([V3(.8, 0, 3.8), V3(.7, 3.4, 2.7)], .14, WOOD[0], 4)
    for i in range(6): y = .6 + i * .5; m.tube([V3(-.8 + .1 * y / 3.4, y, 3.8 - 1.1 * y / 3.4), V3(.8 - .1 * y / 3.4, y, 3.8 - 1.1 * y / 3.4)], .07, WOOD[1], 3)
    return norm(finish(m, 1.0, .3, 22, 0), w=6, h=8, d=6)
def rock_cliff_tree():
    """Cụm cây bám vách đá, rộng 10: ba cây thế nghiêng ra khỏi tảng đá, tán dẹt"""
    arch.set_lod(0); m = M(); ROCK = [(158, 156, 142), (124, 124, 114), (88, 90, 88)]; K = [(120, 188, 96), (70, 150, 84), (40, 108, 74)]
    for i, (x, y, z, r) in enumerate(((0, 2.0, -1, 4.2), (-3.2, 1.4, 0, 2.6), (3.2, 1.2, 0, 2.8))): m.blob((x, y, z), (r, r * .8, r * .9), ROCK, i, .26, 6, 3)
    for i, (x, h, lean) in enumerate(((-2.4, 8.0, -1.8), (.4, 11.0, 1.2), (3.1, 6.4, 2.2))):
        P = curve([(x, 1.6, 0), (x + lean * .3, h * .45, .3), (x + lean, h, 0)], 4); m.tube(P, [.55, .42, .3, .2], lambda a, j: WOOD[1] if (a + j) % 2 else WOOD[2], 5)
        e = P[-1]; m.blob(e + V3(lean * .3, .5, 0), (2.9 - i * .3, 1.0, 2.5 - i * .2), K, i, .15, 6, 3); m.blob(e + V3(-lean * .3, -.8, .6), (2.0, .8, 1.8), K, i + 5, .15, 5, 2)
    return finish(m, 2.0, .5, 23, 0, tone=False)
JOBS = {'WorldFarC': (far_c, {}), 'WorldFarD': (far_d, {}), 'WorldRiceField': (rice_field, {}), 'WorldRiceGold': (lambda: rice_field(True), {}), 'WorldFieldHut': (field_hut, {}), 'WorldRockCliffTree': (lambda: norm(rock_cliff_tree(), w=10, h=9.2, d=5), {})}
