"""Mesh nhỏ cho đội map: núi xa C/D, thửa ruộng lúa xanh/vàng, chòi canh ruộng, cụm cây bám vách đá."""
import arch
from arch import *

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
JOBS = {'WorldFieldHut': (field_hut, {}), }
