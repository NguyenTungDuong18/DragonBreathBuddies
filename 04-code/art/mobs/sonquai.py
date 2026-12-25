"""Sơn chất liệu cho quái, chạy trên từng điểm ảnh lúc nướng. Mỗi hàm tạo trả về paint(c, cap=False) -> (màu sRGB, cao độ stud, phát sáng, nhám).
c.s chạy dọc thớ, c.c chạy ngang thớ (stud); c.x: -1..1 ngang (nắp: 1 ở vành, 0 ở tâm); c.t: 0 gốc -> 1 ngọn."""
import numpy as np
from mobkit import rgb, mix, step, noise, fbm, crack

VIOLET, HOT, NIGHT = rgb('8B45F0'), rgb('D9A8FF'), rgb('1E1228')
MOSS, MOSS2 = rgb('74883A'), rgb('3E5226')
RAW, RAW2 = rgb('D9BE86'), rgb('8F6A3C')  # gỗ tươi chỗ gãy
WHITE = np.ones(3)
def xyz(c, f): return c.P[:, 0] * f + 11.3, c.P[:, 1] * f + 4.7, c.P[:, 2] * f + 8.1

def _finish(c, C, h, e, r, moss=0., damp=0., glow=0.):
    """lớp chung: nứt ác mộng phát sáng, rêu ở mặt ngửa và trong hốc, ẩm dần xuống chân, mốc đen"""
    if glow:
        x, y, z = xyz(c, .85); v = crack(x + .35 * noise(x * 3, y * 3, z * 3), y, z, .035); on = step(.60 - .22 * glow, .72 - .22 * glow, fbm(x * .7 + 5, y * .7, z * .7, 2)); v = v * on
        C = mix(C, NIGHT, np.clip(v * 2.2, 0, 1)); h = h - .05 * np.clip(v * 1.6, 0, 1); k = step(.45, .85, v); C = mix(C, VIOLET, k); C = mix(C, HOT, step(.8, 1, v) * .7); e = np.maximum(e, k)
    x, y, z = xyz(c, 2.3); m0 = fbm(x, y, z, 3)
    k = step(.30, .16, m0) * .55; C = mix(C, rgb('241A1C'), k)  # mốc
    if moss:
        m = step(.62, .74, .42 * np.clip(c.N[:, 2], -.2, 1) + .55 * m0 + .2 * (1 - c.ao) + .26 * moss) * (1 - e); g = noise(*[a * 9 for a in (x, y, z)]); C = mix(C, mix(MOSS2, MOSS, g ** 1.3), m * .92); h = h + m * (.02 + .03 * g); r = r + (1 - r) * m
    if damp: w = step(damp, 0, c.P[:, 2] + .5 * m0) * .5; C = C * (1 - .55 * w)[:, None]; r = r * (1 - .45 * w)
    return np.clip(C, 0, 1), h, e, r

def _broken(c, dark=True):
    """mặt gãy: thớ gỗ tươi tua ra, lòng tối"""
    f = noise(np.arctan2(c.c - c.w / 2, c.s - c.h / 2) * 9, c.x * 2, c.k); C = mix(RAW2, RAW, f); C = mix(C, NIGHT, step(.82, .45, c.x) if dark else step(.5, .1, c.x) * .6); return C, f * .02, np.zeros(len(f)), np.full(len(f), .95)

def culm(live='7F8F43', deep='3F5128', dead='B0935A', dry=.5, moss=.4, glow=.3, nodes=(0., 1.), damp=0., belly=None):
    """thân tre già: thớ dọc, mảng khô, vết chẻ, mắt đốt có phấn trắng và vành đen"""
    A, B, D = rgb(live), rgb(deep), rgb(dead)
    def paint(c, cap=False):
        if cap: return _broken(c)
        x, y, z = xyz(c, .9); f = fbm(c.c * 8, c.s * .45, c.k, 3); fine = noise(c.c * 30, c.s * 1.1, c.k); C = mix(B, A, np.clip(f * 1.15 + .25 * (fine - .5), 0, 1)); pt = step(.62 - .3 * dry, .8 - .3 * dry, fbm(x, y, z, 3) + .16 * (fine - .5)); C = mix(C, mix(D * .55, D, f), pt)
        if belly is not None: k = step(.15, .6, -c.N[:, 1]) * .8; C = mix(C, rgb(belly) * (.72 + .4 * f)[:, None], k)
        h = .012 * f + .01 * fine
        cr = crack(c.c * 1.7 + .12 * noise(c.s * 3, c.k), c.s * .22, c.k, .05) * step(.45, .6, noise(c.c * .9, c.s * .5, c.k + 3)); C = mix(C, rgb('20161A'), np.clip(cr * 1.8, 0, 1) * .9); C = mix(C, RAW, np.clip(crack(c.c * 1.7 + .12 * noise(c.s * 3, c.k), c.s * .22, c.k, .09) - cr, 0, 1) * .35 * step(.45, .6, noise(c.c * .9, c.s * .5, c.k + 3))); h = h - .045 * cr
        for q in nodes:
            d = (c.t - q) * c.h; w = .5 * min(1., c.w / 3); C = mix(C, rgb('CFC59A'), np.exp(-((d + .1 * w) / (.13 * w)) ** 2) * .42 * (.5 + f)); k = np.exp(-(d / (.045 * w)) ** 2); C = mix(C, rgb('2A1F1B'), k * .8); h = h - .03 * k + .03 * np.exp(-((np.abs(d) - .1 * w) / (.05 * w)) ** 2)
        return _finish(c, C, h, np.zeros(len(f)), .62 + .3 * pt, moss, damp, glow)
    return paint

def husk(light='94683F', mid='5A3A28', dark='2A1B1B', moss=.25, tip=.62, glow=0.):
    """bẹ măng già: sống lá nổi, gân dọc, lông tơ sẫm, mép tước sợi sáng, ngọn cháy tím đen"""
    A, B, D = rgb(light), rgb(mid), rgb(dark)
    def paint(c, cap=False):
        if cap: return _broken(c)
        ax = np.abs(c.x); f = fbm(c.c * 6, c.s * .6, c.k, 3); vein = np.abs(((c.c * 10 + .5 * noise(c.s * 1.5, c.c * 2, c.k)) % 1) - .5) * 2; vein = 1 - (1 - vein) * step(.25, .7, noise(c.c * 3, c.s * 1.2, c.k + 2)); fine = noise(c.c * 34, c.s * 2.2, c.k); C = mix(B, A, np.clip(f * 1.3 - .15 + .2 * (fine - .5), 0, 1)); C = C * (.78 + .26 * step(.1, .6, vein))[:, None]; h = .018 * vein + .008 * fine
        C = mix(C, rgb('C79C61'), step(.72, .98, ax + .22 * (fine - .5)) * .55 * step(.05, .3, c.t)); C = mix(C, D, step(.16, 0, c.t) * .7)
        C = mix(C, rgb('2A1720'), step(tip - .16, tip + .16, c.t + .24 * (f - .5)) * .92); C = mix(C, rgb('5B3E7E'), step(.86, 1, c.t) * .5)
        cr = crack(c.c * 2.6, c.s * .5, c.k, .045) * step(.5, .62, noise(c.c * 1.3, c.s * .9, c.k + 9)); C = mix(C, NIGHT, np.clip(cr * 1.7, 0, 1) * .85); h = h - .035 * cr
        return _finish(c, C, h, np.zeros(len(f)), np.full(len(f), .72), moss, 0, glow)
    return paint

def bark(light='86613F', mid='553A28', dark='261915', moss=.4, glow=.35, scale=1., damp=0.):
    """vỏ gỗ già: mảng vỏ nứt sâu theo thớ"""
    A, B, D = rgb(light), rgb(mid), rgb(dark)
    def paint(c, cap=False):
        if cap: return _broken(c, False)
        w = noise(c.s * 1.6, c.c * 1.1, c.k) * .55; f = fbm(c.c * 5 * scale, c.s * .8, c.k, 3); cr = crack(c.c * 1.5 * scale + w, c.s * .55 * scale, c.k, .11); hz = crack(c.s * 1.3 * scale + w, c.c * .7, c.k + 4, .05) * .6; cr = np.maximum(cr, hz); fine = noise(c.c * 26, c.s * 2, c.k); C = mix(B, A, np.clip(f * 1.4 - .2 + .3 * (fine - .5), 0, 1)); C = mix(C, D, np.clip(cr * 1.35, 0, 1)); h = .02 * fine + .02 * f - .07 * cr
        x, y, z = xyz(c, 1.7); C = mix(C, rgb('8D9078'), step(.66, .74, fbm(x, y, z + 20, 3)) * .5)
        return _finish(c, C, h, np.zeros(len(f)), np.full(len(f), .85), moss, damp, glow)
    return paint

def splint(light='C9A56C', mid='8A6239', dark='3A2519', tip=.7, bars=0., moss=0., cold=True):
    """dăm gỗ, lông gỗ: thớ thẳng, sống giữa, vạch ngang nhạt, ngọn cháy"""
    A, B, D = rgb(light), rgb(mid), rgb(dark)
    def paint(c, cap=False):
        if cap: return _broken(c, False)
        f = fbm(c.c * 9, c.s * .4, c.k, 3); fine = noise(c.c * 38, c.s * 1.2, c.k); C = mix(B, A, np.clip(f * 1.5 - .25 + .3 * (fine - .5), 0, 1)); h = .02 * f + .014 * fine; mid_ = np.exp(-(c.x / .09) ** 2); C = mix(C, D, mid_ * .5); h = h - .02 * mid_
        if bars: C = mix(C, D, step(.55, .75, np.sin((c.s + .12 * np.abs(c.x) + .05 * f) * bars * 6.283) * .5 + .5) * .62)
        cr = crack(c.c * 3.2, c.s * .35, c.k, .06) * step(.42, .58, noise(c.c * 1.5, c.s, c.k)); C = mix(C, D * .6, np.clip(cr * 1.6, 0, 1)); h = h - .03 * cr
        C = mix(C, rgb('271626') if cold else D, step(tip - .15, tip + .2, c.t + .3 * (f - .5)) * .93); C = mix(C, D, step(.14, 0, c.t) * .65)
        return _finish(c, C, h, np.zeros(len(f)), np.full(len(f), .8), moss)
    return paint

def claw(base='4A3426', horn='BFA878', tip='1F1420'):
    A, B, D = rgb(base), rgb(horn), rgb(tip)
    def paint(c, cap=False):
        f = fbm(c.c * 14, c.s * 1.2, c.k, 2); C = mix(A, B, step(.12, .5, c.t + .3 * (f - .5))); C = mix(C, D, step(.55, .95, c.t + .25 * (f - .5)) * .85); return np.clip(C * (.75 + .5 * f)[:, None], 0, 1), .012 * f, np.zeros(len(f)), .55 - .15 * c.t
    return paint

def root(light='7E5F42', mid='4F3828', dark='241815', moss=.35, damp=0., glow=.0, tip=1.2):
    """rễ già: thớ vặn xoắn"""
    A, B, D = rgb(light), rgb(mid), rgb(dark)
    def paint(c, cap=False):
        tw = c.c * 6 + c.s * 2.2; f = fbm(tw, c.s * .5, c.k, 3); g = np.abs((tw * .9 + .5 * noise(c.s * 2, c.k)) % 1 - .5) * 2; C = mix(D, mix(B, A, np.clip(f * 1.4 - .2, 0, 1)), np.clip(.25 + g, 0, 1)); h = .035 * g + .01 * f; C = mix(C, NIGHT, step(tip - .3, tip, c.t) * .85); return _finish(c, C, h, np.zeros(len(f)), np.full(len(f), .85), moss, damp, glow)
    return paint

def cord(vein=.5):
    """dây ác mộng: bện xoắn, tím than, mạch sáng chạy trong rãnh"""
    def paint(c, cap=False):
        w = max(c.w, .05); g = np.abs((c.c / w * 3 + c.s * 1.6) % 1 - .5) * 2; f = fbm(c.c * 9, c.s * 2, c.k, 2); C = mix(rgb('170C22'), rgb('5A3A78'), np.clip(g * .8 + .5 * (f - .5), 0, 1)); on = step(1 - vein, 1.1 - vein, noise(c.s * 1.3, c.k)); e = step(.26, .04, g) * on; C = mix(C, VIOLET, e); C = mix(C, HOT, step(.1, 0, g) * on * .5); return C, .05 * g, e, np.full(len(f), .5)
    return paint

def core(dim=.0):
    """lõi ác mộng: thớ sáng cuộn trong bóng tối"""
    def paint(c, cap=False):
        x, y, z = xyz(c, 1.9); f = fbm(x + 1.2 * noise(x, y, z), y, z * .6, 3); v = np.clip(1 - np.abs(f - .5) / .085, 0, 1); C = mix(rgb('2A1146'), VIOLET, np.clip(v * 1.3 + .15, 0, 1)); C = mix(C, HOT, step(.6, 1, v)); e = np.clip(.16 + v * 1.0, 0, 1) * (1 - dim); return C, .03 * f, e, np.full(len(f), .4)
    return paint

def leaf(light='8C8A45', mid='5E5A2C', dark='33261A', dead=.5, tip=.75):
    """lá tre mục: sống lá, gân xiên, mép cháy, lỗ thủng sẫm"""
    A, B, D = rgb(light), rgb(mid), rgb(dark)
    def paint(c, cap=False):
        f = fbm(c.c * 7, c.s * .7, c.k, 3); vein = np.abs((c.c * 9) % 1 - .5) * 2; C = mix(B, A, np.clip(f * 1.4 - .2, 0, 1)); C = mix(C, rgb('8A5A30') * (.6 + .6 * f)[:, None], step(.7 - .4 * dead, .9 - .4 * dead, fbm(*xyz(c, 1.4), 3))); C = C * (.85 + .2 * vein)[:, None]; mr = np.exp(-(c.x / .07) ** 2); C = mix(C, rgb('B8A565'), mr * .5); C = mix(C, D, step(.7, 1, np.abs(c.x) + .5 * (f - .5)) * .7); C = mix(C, rgb('2C1928'), step(tip - .2, tip + .2, c.t + .3 * (f - .5)) * .85); hole = step(.74, .78, fbm(c.c * 3, c.s * 3, c.k, 2)); C = mix(C, D * .5, hole); return np.clip(C, 0, 1), .012 * vein + .03 * mr - .02 * hole, np.zeros(len(f)), np.full(len(f), .7)
    return paint

def shroom(c, cap=False):
    f = fbm(c.c * 5, c.s * 5, c.k, 2); b = np.sin(c.t * 22 + 3 * f) * .5 + .5; C = mix(rgb('6E4630'), rgb('B98A58'), b); C = mix(C, rgb('E0CFA2'), step(.38, .5, c.t) * step(.66, .5, c.t)); C = mix(C, rgb('CDB489'), step(.55, .7, c.t)); return C * (.8 + .3 * f)[:, None], .02 * b, np.zeros(len(f)), np.full(len(f), .75)
