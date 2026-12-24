"""Tiếng động bổ sung (đợt nâng cấp): cưỡi rồng, trứng, rồng con, gầm gừ thở, bước chân theo cỡ, chim, gió bay hai tầng, hơi hang, giao diện gỗ-tre-chiêng.
Mỗi tiếng ghép: đầu va (transient) + thân + đuôi + không gian (vang)."""
from tieng_dong import *

MADE.pop("UiOpen", None)  # bản cũ một biến thể; thay bằng UiOpen1, UiOpen2 bên dưới


def fit(y, n):
    """Cắt hoặc đệm lặng cho đúng n mẫu."""
    return y[:n] if len(y) >= n else np.pad(y, (0, n - len(y)))


def swish(t, r, lo, hi, centre, width, q=1.8):
    """Tiếng vút: nhiễu qua bộ cộng hưởng trượt từ lo đến hi quanh thời điểm centre."""
    sweep = lo + (hi - lo) / (1 + np.exp(-(t - centre) / (width / 4)))
    y = resonator(noise(len(t), r), sweep, np.full(len(t), q), float(SR))
    return y / (np.std(y) + 1e-9) * np.exp(-(((t - centre) / width) ** 2))


# ===== Cưỡi rồng =====
@sfx("shot", -17, 4)
def MountRunStep(r, v=0):
    t = T(0.5)
    f = [58, 64, 55, 61][v]
    y = fit(drum(f, r, 0.75, 0.1, 0.4, 0.3, 0.5, 0.2, 0.6), len(t))  # thân: dậm xuống đất
    y += 0.55 * bp(noise(len(t), r), 100, 900) * np.exp(-t / 0.04)  # đầu va: móng chạm đất
    y += 0.5 * crackle(len(t), r, 40, False, 700, 4000) * np.exp(-t / 0.07)  # sỏi đá văng
    put(y, rim(r, 0.3, 900 + 60 * v), 0.0, 0.5)  # móng cắc
    put(y, sinh_tien(r, 0.35), 0.02 + 0.01 * v, 0.5)  # vảy đồng kêu nhẹ
    return wet(fade(y, 0.0005, 0.1), ROOM, 0.1, 0.2)


@sfx("shot", -16, 2)
def MountLeap(r, v=0):
    t = T(0.7)
    y = 0.9 * swish(t, r, 350, 2100 + 300 * v, 0.2, 0.16)  # gió vút lên
    y += fit(drum(70 + 8 * v, r, 0.9, 0.1, 0.4, 0.35, 0.4), len(t))  # đạp đất bật lên
    y += 0.5 * crackle(len(t), r, 30, False, 600, 3500) * np.exp(-t / 0.08)
    y += 0.35 * voice(np.full(len(t), 180.0 + 20 * v), 0.7, r, [(500, 4, 1), (1400, 5, 0.5)], 0.2, 25, 0.5, 1.0, 0, 1.2) * np.exp(-(((t - 0.09) / 0.05) ** 2))  # tiếng 'hự' của người
    put(y, sinh_tien(r, 0.5), 0.1, 0.6)
    return wet(fade(y, 0.001, 0.15), ROOM, 0.12, 0.3)


@sfx("shot", -17, 2)
def MountFlip(r, v=0):
    t = T(1.0)
    y = 0.8 * swish(t, r, 300, 2600, 0.28, 0.2) + 0.7 * swish(t, r, 2200, 380, 0.6, 0.2)  # lên rồi xuống: vòng lộn
    for at in (0.1, 0.52):  # vải áo, dây thổ cẩm phần phật
        y += 0.5 * bp(noise(len(t), r), 700, 3500) * np.exp(-(((t - at) / 0.04) ** 2))
    notes = [88, 91, 95, 98] if v == 0 else [98, 95, 91, 88]
    for k, m in enumerate(notes):  # chuông nhỏ vút qua như tiếng đàn tranh quẹt
        put(y, tranh(m - 12, r, 0.5 + 0.1 * k, 0.8), 0.18 + 0.07 * k, 0.4)
    put(y, sinh_tien(r, 0.6), 0.25, 0.5)
    return wet(fade(y, 0.002, 0.25), HALL, 0.12, 0.6)


@sfx("shot", -12.5, 3)
def MountLand(r, v=0):
    t = T(1.4)
    y = 1.0 * fit(big_drum(r, 1.0, [48, 52, 45][v]), len(t)) + 0.7 * fit(drum(70, r, 0.9, 0.2, 0.5, 0.5, 1.4), len(t))  # thân
    y += 1.0 * bp(noise(len(t), r), 60, 800) * np.exp(-t / 0.12)  # đầu va: đất rung
    y += 0.5 * crackle(len(t), r, 50, False, 500, 2800) * np.exp(-t / 0.25)  # bụi, sỏi
    put(y, bronze(r, 0.45, 62 + 3 * v), 0.015, 0.45)  # đuôi: đồng ngân thấp
    put(y, sinh_tien(r, 0.8), 0.03, 0.5)
    return wet(fade(np.tanh(1.1 * y), 0.0005, 0.25), HALL, 0.16, 0.7)


@sfx("shot", -17, 2)
def DismountLand(r, v=0):
    t = T(0.55)
    y = fit(drum(110 + 12 * v, r, 0.75, 0.08, 0.3, 0.4, 0.5, 0.3, 0.7), len(t)) + 0.6 * bp(noise(len(t), r), 200, 1800) * np.exp(-t / 0.05)
    y += 0.35 * bp(noise(len(t), r), 800, 4000) * np.exp(-(((t - 0.08) / 0.05) ** 2))  # vải áo
    put(y, sinh_tien(r, 0.35), 0.01, 0.5)
    return wet(fade(y, 0.0005, 0.12), ROOM, 0.1, 0.2)


# ===== Bước chân theo cỡ =====
@sfx("shot", -23, 3)
def FootBaby(r, v=0):
    y = np.zeros(int(0.3 * SR))
    for k, at in enumerate((0, 0.09)):
        put(y, drum(260 + 30 * v + 20 * k, r, 0.55, 0.04, 0.2, 0.4, 0.2, 0.3, 0.7), at)
        put(y, rim(r, 0.15, 1300), at, 0.6)
    return fade(y, 0.0005, 0.06)


@sfx("shot", -20, 3)
def FootYouth(r, v=0):
    t = T(0.4)
    y = fit(drum([130, 120, 142][v], r, 0.7, 0.06, 0.3, 0.4, 0.4, 0.3, 0.7), len(t)) + 0.45 * crackle(len(t), r, 30, False, 800, 3500) * np.exp(-t / 0.06)
    put(y, rim(r, 0.3, 1000), 0.0, 0.5)
    return wet(fade(y, 0.0005, 0.08), ROOM, 0.08, 0.15)


# ===== Giọng rồng: gừ, thở =====
@sfx("shot", -15, 3)
def AdultGrowl(r, v=0):
    sec = [1.6, 1.9, 1.4][v]
    t = T(sec)
    u = t / sec
    base = [52, 58, 64][v] * swell(u, [(0, 0.9), (0.3, 1.1), (0.7, 1.0), (1, 0.8)])
    mouth = swell(u, [(0, 0.3), (0.3, 0.75), (0.7, 0.6), (1, 0.3)])
    y = voice(base, sec, r, [(120 + 90 * mouth, 3, 1.2), (300 + 160 * mouth, 4, 0.8), (700 + 300 * mouth, 5, 0.25)], 0.7, 22 + 4 * v, 0.3, 0.9, 0.5, 1.8, 0.02)
    env = swell(u, [(0, 0), (0.12, 0.85), (0.5, 1), (0.85, 0.7), (1, 0)])
    rasp = resonator(noise(len(t), r), 450 + 500 * mouth, np.full(len(t), 1.5), float(SR)) * np.maximum(0, 1 + 0.9 * smooth_noise(len(t), 30, r))
    y = (y + 0.18 * rasp / np.std(rasp) * mouth) * env
    return wet(fade(np.tanh(1.3 * y), 0.01, 0.2), ROOM, 0.2, 0.5)


@sfx("shot", -22, 3)
def AdultBreathe(r, v=0):
    sec = [1.8, 2.1, 1.6][v]
    t = T(sec)
    u = t / sec
    inn = swell(u, [(0, 0), (0.1, 0.4), (0.32, 1), (0.45, 0.3), (0.5, 0)])
    out = swell(u, [(0.42, 0), (0.55, 0.6), (0.72, 1), (1, 0)])
    x = noise(len(t), r)
    y = resonator(x, 650 + 450 * u * 0 + 350 * inn, np.full(len(t), 1.6), float(SR)) * inn
    y += 1.15 * resonator(x, 320 + 200 * out, np.full(len(t), 1.4), float(SR)) * out  # thở ra trầm, ấm hơn
    y = y / (np.std(y) + 1e-9)
    y += 0.5 * np.sin(2 * np.pi * np.cumsum(46 + 8 * out) / SR) * out * (0.6 + 0.4 * np.sin(2 * np.pi * 6 * t))  # rung khò khè trong lồng ngực
    return wet(fade(y * 0.7, 0.02, 0.25), ROOM, 0.15, 0.4)


# ===== Rồng con, trứng =====
@sfx("shot", -18, 3)
def EggShake(r, v=0):
    t = T(0.65)
    y = 0.8 * bp(noise(len(t), r), 180, 900) * swell(t, [(0, 0), (0.12, 1), (0.5, 0.4), (0.65, 0)]) * (0.5 + 0.5 * np.sin(2 * np.pi * 14 * t))  # lòng trứng lắc lư
    for k in range(4 + v):
        at = 0.04 + 0.09 * k * (1 - 0.04 * k)
        put(y, go(r, 0.9 * (0.8 ** k) + 0.2, [330, 390, 300][v] * (1 + 0.04 * k)), at)
        put(y, rim(r, 0.25, 800 + 70 * k), at + 0.003, 0.5)
    y += 0.5 * crackle(len(t), r, 40, False, 900, 5000) * np.exp(-t / 0.2)
    return wet(fade(y, 0.001, 0.12), ROOM, 0.1, 0.2)


@sfx("loop", -23)
def EggHold(r):
    n = 3 * SR
    t = np.arange(n) / SR
    trem = 0.75 + 0.25 * np.sin(2 * np.pi * t * 4 / 3)  # mọi tần số là bội của 1/3 Hz nên lặp không có chỗ nối
    y = sum(a * np.sin(2 * np.pi * f * t + p) for f, a, p in [(110, 1.0, 0.3), (165, 0.6, 1.1), (220, 0.45, 2.0), (330, 0.2, 0.7)]) * trem
    y += 0.35 * ring_noise(n, r, band(2500, 9000, 0)) * np.maximum(0, 0.5 + 0.7 * ring_slow(n, r, 5)) * 0.3
    y += 0.45 * crackle(n, r, 14, True, 2500, 9500)  # vỏ kêu lách tách li ti
    return y


@sfx("shot", -18, 2)
def BabyPeek(r, v=0):
    sec = 0.55
    t = T(sec)
    u = t / sec
    f = 610 * swell(u, [(0, 0.85), (0.4, 1.35 + 0.1 * v), (1, 1.75)])
    env = swell(u, [(0, 0), (0.2, 1), (0.65, 0.75), (1, 0)])
    y = voice(f, sec, r, [(1000 + 500 * env, 4, 1), (2500 + 400 * env, 6, 0.6), (4200, 6, 0.2)], 0.1, 26, 0.12, 1.35, 0, 1.1, 0.01) * env
    y += 0.5 * crackle(len(t), r, 50, False, 1500, 6000) * np.exp(-t / 0.12)  # vỏ sột soạt khi thò đầu ra
    put(y, rim(r, 0.3, 1500), 0.0, 0.5)
    return wet(fade(y, 0.004, 0.08), ROOM, 0.1, 0.25)


@sfx("shot", -18, 2)
def BabyShake(r, v=0):
    sec = 0.75
    t = T(sec)
    u = t / sec
    f = 560 * (1 + 0.06 * np.sin(2 * np.pi * (8 + 3 * v) * t))
    env = swell(u, [(0, 0), (0.1, 1), (0.8, 0.9), (1, 0)])
    y = voice(f, sec, r, [(900, 4, 1), (2300, 6, 0.5)], 0.5, 26 + 4 * v, 0.2, 1.3, 0, 1.2, 0.01) * env * (0.7 + 0.3 * np.sin(2 * np.pi * 15 * t))  # 'brrr' ngúng nguẩy
    for k in range(5):
        put(y, sinh_tien(r, 0.4), 0.04 + 0.12 * k, 0.5)  # vảy kêu lắc lư
    return wet(fade(y, 0.004, 0.12), ROOM, 0.1, 0.25)


# ===== Chim, gió, hang =====
def tweet(f0, f1, dur, r, vib=0.0, level=1.0):
    t = np.arange(int(dur * SR)) / SR
    f = f0 * (f1 / f0) ** (t / dur) * (1 + vib * np.sin(2 * np.pi * 38 * t))
    ph = 2 * np.pi * np.cumsum(f) / SR
    env = np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 0.7
    return (np.sin(ph) + 0.28 * np.sin(2 * ph + 0.5) + 0.08 * np.sin(3 * ph)) * env * level


@sfx("shot", -26, 4)
def BirdCall(r, v=0):
    y = np.zeros(int(1.6 * SR))
    if v == 0:  # ba tiếng hót lên cao
        for k, (a, b) in enumerate([(3300, 4600), (3700, 5100), (4200, 5600)]):
            put(y, tweet(a, b, 0.11, r), 0.0 + 0.2 * k)
    elif v == 1:  # rung họng, tụt xuống
        put(y, tweet(5600, 3000, 0.55, r, 0.06), 0.0)
        put(y, tweet(4800, 2800, 0.35, r, 0.05, 0.7), 0.7)
    elif v == 2:  # cu cu: hai tiếng trầm
        for k in range(3):
            put(y, tweet(950, 760, 0.17, r, 0.01), 0.0 + 0.3 * k, 0.8 - 0.1 * k)
    else:  # líu lo
        at = 0.0
        while at < 0.9:
            a = r.uniform(2800, 5500)
            put(y, tweet(a, a * r.uniform(0.75, 1.3), r.uniform(0.04, 0.09), r), at, r.uniform(0.5, 1))
            at += r.uniform(0.05, 0.1)
    return wet(fade(y * 0.5, 0.003, 0.1), HALL, 0.25, 1.0)


@sfx("loop", -26)
def FlightWindLo(r):
    n = 6 * SR
    y = wind_bed(n, r, 360, 0.4) + 0.25 * ring_noise(n, r, band(50, 180, -0.3)) + ring_whistle(n, r, 76, 0.03)
    return circ(lambda v: lp(v, 2600, 1), y)  # lọc theo vòng để chỗ nối liền


@sfx("loop", -19)
def FlightWindHi(r):
    n = 6 * SR
    y = wind_bed(n, r, 640, 0.5) + 0.7 * ring_noise(n, r, band(1500, 7500, -0.2)) * (1 + 0.35 * ring_slow(n, r, 4)) + 0.4 * ring_noise(n, r, band(60, 220, -0.3))
    return y + ring_whistle(n, r, 79, 0.08) + ring_whistle(n, r, 86, 0.05)


@sfx("loop", -29)
def CaveAir(r):
    n = 8 * SR
    y = 0.5 * ring_noise(n, r, band(35, 150, -0.2)) * (1 + 0.3 * ring_slow(n, r, 0.4))
    y += 0.3 * ring_noise(n, r, band(250, 1100, -0.7)) * (0.6 + 0.4 * ring_slow(n, r, 0.7))
    y += ring_whistle(n, r, 57, 0.06) + ring_whistle(n, r, 64, 0.04)
    return y


# ===== Giao diện: gỗ, tre, chiêng nhỏ =====
@sfx("shot", -20, 2)
def UiOpen(r, v=0):
    y = np.zeros(int(0.65 * SR))
    put(y, tre(r, 0.8, 820), 0.0)
    for k, m in enumerate([74, 79, 83]):
        put(y, trung(m + 2 * v, r, 0.55), 0.05 + 0.05 * k)
    put(y, cong(392, r, 0.35, 1.0), 0.04, 0.5)
    return wet(fade(y, 0.0005, 0.2), ROOM, 0.1, 0.2)


@sfx("shot", -21)
def UiClose(r):
    y = np.zeros(int(0.5 * SR))
    put(y, go(r, 0.8, 380), 0.0)
    for k, m in enumerate([79, 74]):
        put(y, trung(m, r, 0.5), 0.05 + 0.05 * k)
    return wet(fade(y, 0.0005, 0.2), ROOM, 0.08, 0.15)


@sfx("shot", -20)
def UiError(r):
    y = np.zeros(int(0.55 * SR))
    for k in range(2):
        put(y, go(r, 0.9, 260 - 20 * k), 0.12 * k)
        put(y, trung(57 - k, r, 0.7), 0.12 * k)
    put(y, cong(130, r, 0.35, 0.9), 0.0, 0.5)
    return fade(y, 0.0005, 0.15)


@sfx("shot", -17)
def UiBuy(r):
    y = np.zeros(int(1.1 * SR))
    for k in range(4):
        put(y, bar([91, 95, 98, 103][k], r, 0.7, [1, 2.74, 5.2], [0.25, 0.12, 0.06], [1, 0.45, 0.3], 0.25, 0.6, 0.004), 0.05 * k, 0.6)
    put(y, sinh_tien(r, 0.9), 0.0)
    put(y, cong(294, r, 0.5, 1.2), 0.18, 0.6)
    return wet(fade(y, 0.0005, 0.25), ROOM, 0.12, 0.2)
