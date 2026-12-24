"""Ảnh trứng: python3 art/species/eggs.py try|review"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from look import *
def eggs(jobs, size, ss=3, az=18, el=12, dist=17, at=(0, 2.05, 0), fov=19):
    o = simulate(jobs); return [render(p, o['maps'], view(az, el, dist, at), at, fov, size, ss, shadow=(0, 0, 2.0, 2.0)) for p in o['scenes']]
W = lambda w, **k: dict(wait=w, **k)
if __name__ == '__main__' and sys.argv[1] == 'try':
    j = [dict(egg=e, events=[W(.02)]) for e in EL]+[dict(egg='Fire', rarity=r, events=[W(.1, crack=k), W(.7)]) for r, k in (('Rare', 1), ('Epic', 2), ('Legendary', 3))]+[dict(egg='Wind', rarity='Mythic', events=[W(.1, crack=3), W(.5, open=True), W(.32)])]
    grid(eggs(j, (470, 440)), 4).save(TMP+'eggs.png')
if __name__ == '__main__' and sys.argv[1] == 'hatch':
    T = (.1, .75, 1.45, 2.7, 3.5, 4.12, 5.2); el = sys.argv[2]; o = simulate([dict(stage='Baby', element=el, state='Hatch', time=t) for t in T]); grid([render(p, o['maps'], view(38, 14, 14, (0, 1.6, 0)), (0, 1.6, 0), 20, (300, 300), 3, shadow=(0, .1, 1.3, 1.8)) for p in o['scenes']], 7).save(TMP+'hatch.png')
