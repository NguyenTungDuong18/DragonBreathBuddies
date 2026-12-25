"""Mặt trống Đông Sơn đúc nổi -> art/world/tex/DrumFace{,N,R,M}.png (màu, pháp tuyến, nhám, kim loại).  Chạy: python art/world/paint_drum.py
Ảnh là một múi 45 độ trong toạ độ cực: u = góc trong múi, v = bán kính / 61,4 (v = 0 ở tâm). Mesh YardDrum lặp u tám lần quanh trống.
Dùng lại hình hươu, hạc, chim Lạc, thuyền, nhà sàn của drum.py: ở đây mỗi mảng, nét là một lớp độ cao thay vì tam giác."""
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'bamboo')]
import drum
from drum import circle, line
from paint_tex import noise, normal
W, S, R1, SEC = 1024, 3072, 61.4, math.pi / 4
im = Image.new('L', (S, S), 60); d = ImageDraw.Draw(im)

class Arc:
    """hoạ tiết đặt trên vành: tâm ở góc a, bán kính rc; x chạy theo cung, r ra ngoài"""
    m = None
    def __init__(s, a, rc): s.a, s.rc = a, rc
    def px(s, p): return (s.a + p[0] / s.rc) / SEC * S, (s.rc + p[1]) / R1 * S
class Ray(Arc):
    """hoạ tiết quay quanh tâm trống: x ngang tia, r bán kính"""
    def __init__(s, a): s.a = a
    def px(s, p): return (s.a + math.atan2(p[0], max(p[1], .01))) / SEC * S, math.hypot(*p) / R1 * S

def fill(c, pts, v, rim=True):
    pts = [np.array(p, float) for p in pts]; P = [c.px(p + (q - p) * t / k) for p, q in zip(pts, pts[1:] + pts[:1]) for k in [1 + int(np.linalg.norm(q - p) / .5)] for t in range(k)]      # chia cạnh: thẳng ngoài đời là cong trong ảnh
    for o in (-S, 0, S):
        Q = [(x + o, y) for x, y in P]; d.polygon(Q, fill=v)
        if rim: d.line(Q + Q[:2], fill=max(20, v - 95), width=5)
def level(top): return 24 if top == drum.INK else 236 if top in (None, drum.GOLD[0]) else 206 if top == drum.GOLD[1] else 176 if top == drum.GOLD[2] else 130 if top in drum.PAT else 215
def plate(c, poly, h=0, b=0, top=None, lit=None, dark=None): fill(c, poly, level(top))
def dot(c, x, y, r, h=0, n=7, top=None, lit=None, dark=None): fill(c, circle(x, y, max(r, .2), 14), level(top), False)
def stroke(c, pts, w=.4, h=0, top=None, lit=None, dark=None, closed=False, mode=None, lift=0):
    pts = [np.array(p, float) for p in pts]; n = len(pts); WW = [w(i / max(1, n - 1)) for i in range(n)] if callable(w) else list(np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(w)), w)) if hasattr(w, '__len__') else [w] * n; L, R = [], []
    for i in range(n):
        a, b = pts[max(i - 1, 0)] if not closed else pts[i - 1], pts[min(i + 1, n - 1)] if not closed else pts[(i + 1) % n]; t = (b - a) / max(np.linalg.norm(b - a), 1e-9); q = np.array([-t[1], t[0]]) * max(WW[i], .16) / 2; L.append(pts[i] + q); R.append(pts[i] - q)
    if closed: L.append(L[0]); R.append(R[0])
    fill(c, L + R[::-1], level(top), False)
drum.plate, drum.dot, drum.stroke = plate, dot, stroke

def band(r0, r1, v): d.rectangle([0, r0 / R1 * S, S, r1 / R1 * S], fill=v)
def rope(r, w=.42, v=224): band(r - w / 2 - .16, r + w / 2 + .16, 30); band(r - w / 2, r + w / 2, v)
def around(r, n, fn):
    for i in range(n): fn(Arc((i + .5) / n * SEC, r))
def teeth(r, n, h, v=205): around(r, n, lambda c: fill(c, [(-r * SEC / n * .42, -h / 2), (r * SEC / n * .42, -h / 2), (0, h / 2)], v))
def comb(r, n, h): around(r, n, lambda c: fill(c, [(-.13, -h / 2), (.13, -h / 2), (.13, h / 2), (-.13, h / 2)], 196, False))
def eyes(r, n, k=1.0):
    """vòng tròn chấm giữa nối nhau bằng tiếp tuyến"""
    def one(c): fill(c, circle(0, 0, .95 * k, 24), 226); fill(c, circle(0, 0, .62 * k, 20), 40, False); fill(c, circle(0, 0, .3 * k, 14), 232, False)
    step = r * SEC / n; around(r, n, lambda c: stroke(c, [(-step / 2 + .5 * k, .74 * k), (step / 2 - .5 * k, -.74 * k)], .2)); around(r, n, one)

def draw():
    # sao 16 cánh, lông công xen giữa
    band(0, 5.6, 214); [rope(r, .3) for r in (1.6, 3.0, 4.6)]; band(0, 1.1, 240)
    for i in range(2):
        c, f = Ray(i * SEC / 2), Ray((i + .5) * SEC / 2)
        fill(c, [(-1.0, 5.2), (-.3, 11.5), (0, 16.7), (.3, 11.5), (1.0, 5.2)], 236); stroke(c, [(0, 6.6), (0, 15.2)], .22, top=drum.INK)
        fill(f, [(0, 7.2), (.75, 9.5), (1.0, 12), (.6, 14.6), (0, 15.8), (-.6, 14.6), (-1.0, 12), (-.75, 9.5)], 150); fill(f, circle(0, 12.8, .56, 16), 232); fill(f, circle(0, 12.8, .28, 12), 30, False)
        for j in range(5): y = 8.2 + j * .85; stroke(f, [(-.62, y + .3), (0, y - .15), (.62, y + .3)], .17)
    rope(17.2); teeth(18.05, 14, .9); rope(18.9); rope(20.1, .6, 236)
    # chim Lạc
    comb(21.0, 28, .7); rope(21.7)
    for i in range(2): drum.lac_bird(Arc((i + .5) * SEC / 2, 27.3), .2, 0, .66)
    for i in range(3):
        c = Arc(i * SEC / 2, 27.3); [dot(c, 0, y, .3) for y in (-4.2, 4.2)]
    rope(33.0); comb(33.7, 44, .7); rope(34.6, .6, 236)
    # hươu và hạc
    for i in range(3): c = Arc((i + .5) * SEC / 3, 39.0); (drum.crane if i == 1 else drum.deer)(c, -.3, -.8, .8)
    rope(35.4, .3); rope(42.7, .3); eyes(43.8, 17); rope(44.9)
    # thuyền và nhà sàn
    c = Arc(SEC / 2, 49.2); drum.boat(c, 9.4, 0, .74); drum.stilt_house(c, -9.8, -.5, .84); rope(53.4)
    # vành ngoài: răng cưa đối đầu, vòng chấm, vạch lược
    teeth(54.5, 34, 1.3); rope(55.5); eyes(56.8, 20, 1.05); rope(58.1); comb(58.9, 78, .9); rope(59.8, .5); band(60.2, R1, 226); rope(60.8, .3)

def bake():
    draw(); h = np.asarray(im.resize((W, W), Image.BOX), float) / 255
    g = lambda s: nd.gaussian_filter(h, s, mode='wrap'); soft = g(1.0); cave = np.clip((g(7) - soft) * 2.4 + .1, 0, 1)      # cave: khe sâu cạnh gờ, nơi gỉ đọng
    n1, n2, n3 = noise(W, W, 6, 5, 4, 41), noise(W, W, 40, 32, 3, 42), noise(W, W, 3, 2, 4, 43); pit = np.clip((noise(W, W, 90, 80, 2, 44) - .72) * 5, 0, 1); hi = np.clip((soft - .3) * 1.7, 0, 1)
    rust = np.clip((n1 * .8 + n2 * .35 + cave * .8 - hi * .55 - .62) * 3, 0, 1); worn = np.clip(hi * (.5 + .8 * n3) - rust * .4, 0, 1)
    col = np.array([88, 67, 44.]) * (1 - hi[..., None]) + np.array([142, 102, 58.]) * hi[..., None]; col = col * (1 - .45 * worn[..., None]) + np.array([204, 158, 94.]) * .45 * worn[..., None]
    col *= (.8 + .34 * n2 * .6 + .2 * n3)[..., None] * (1 - .5 * cave * (1 - rust))[..., None] * (1 - .25 * pit)[..., None]; green = np.array([86, 104, 86.]) * (.62 + .7 * n2)[..., None]; col = col * (1 - rust[..., None] * .82) + green * rust[..., None] * .82
    rough = .5 - .2 * worn + .42 * rust + .12 * pit; metal = np.clip(.72 * (1 - rust * 1.1), 0, 1); relief = soft * 5 + n2 * .7 + rust * .5 - pit * .9
    g8 = lambda a: Image.fromarray(np.uint8((a * 255).clip(0, 255))); return Image.fromarray(np.uint8(col.clip(0, 255))), normal(relief, .6), g8(rough), g8(metal)
if __name__ == '__main__':
    for k, i in zip(('', 'N', 'R', 'M'), bake()): i.save(os.path.join(HERE, 'tex', f'DrumFace{k}.png'))
