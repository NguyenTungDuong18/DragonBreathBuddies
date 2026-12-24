"""Tiếng động trong game, tổng hợp hoàn toàn. Mỗi tiếng ghép nhiều lớp: đầu va (transient), thân, đuôi, không gian (vang).
Bản gốc của từng tiếng ghi vào out/tmp/<tên>.wav (không nén), dong_goi.py gộp thành gói rồi mới nén một lần.
python tieng_dong.py [tên...]"""
import zlib
from instruments import *

ROOM = reverb_ir(0.9, 5, 0.008, 0.6)
HALL = reverb_ir(2.0, 6, 0.02, 0.5)
CAVE = reverb_ir(2.8, 7, 0.03, 0.7)
MADE = {}


def sfx(kind="shot", loud=-15.0, variants=1):
    """Đăng ký một tiếng. variants > 1: sinh Tên1..TênN, hàm nhận thêm số thứ tự v (0..N-1) để đổi cao độ hoặc kiểu."""
    def deco(fn):
        if variants == 1:
            MADE[fn.__name__] = (fn, kind, loud)
        else:
            for i in range(variants):
                MADE[f"{fn.__name__}{i + 1}"] = ((lambda r, i=i: fn(r, i)), kind, loud)
        return fn
    return deco


def T(sec):
    return np.arange(int(sec * SR)) / SR


def wet(x, room, amount, tail=0.8):
    y = np.concatenate([x, np.zeros(int(tail * SR))])
    return y + amount * fftconvolve(y, room[:, 0])[: len(y)]


def put(out, y, at, gain=1.0):
    a = int(at * SR)
    m = min(len(y), len(out) - a)
    if m > 0:
        out[a : a + m] += y[:m] * gain


def ring_noise(n, rng, shape):
    """Nhiễu tuần hoàn đúng n mẫu (lặp không có chỗ nối). shape: tần số -> biên độ."""
    f = np.fft.rfftfreq(n, 1 / SR)
    spec = shape(np.maximum(f, 1)) * np.exp(2j * np.pi * rng.random(len(f)))
    spec[0] = 0
    y = np.fft.irfft(spec, n)
    return y / np.std(y)


def ring_slow(n, rng, rate):
    """Dao động chậm tuần hoàn, độ lệch chuẩn 1."""
    return ring_noise(n, rng, lambda f: np.exp(-((f / rate) ** 2)))


def band(lo, hi, tilt=0.0):
    return lambda f: (f / lo) ** tilt / np.sqrt((1 + (lo / f) ** 6) * (1 + (f / hi) ** 6))


def crackle(n, rng, per_sec, loop=True, lo=900, hi=6500):
    out = np.zeros(n + SR // 4)
    for _ in range(int(per_sec * n / SR)):
        at = rng.integers(0, n)
        f, d = np.exp(rng.uniform(np.log(lo), np.log(hi))), rng.uniform(0.0008, 0.006)
        t = np.arange(int(0.03 * SR)) / SR
        y = (np.sin(2 * np.pi * f * t) + 0.8 * rng.standard_normal(len(t))) * np.exp(-t / d) * rng.uniform(0.15, 1) ** 2
        out[at : at + len(t)] += y
    if loop:
        out[: SR // 4] += out[n:]
    return out[:n]


# ===== Hơi thở =====
def fire_bed(n, r, gust=0.35):
    low = ring_noise(n, r, band(55, 260, -0.4)) * (1 + 0.45 * ring_slow(n, r, 7))
    mid = ring_noise(n, r, band(300, 1100, -0.7)) * np.maximum(0, 1 + gust * ring_slow(n, r, 11) + 0.25 * ring_slow(n, r, 28))
    air = ring_noise(n, r, band(1600, 5200, -0.6)) * np.maximum(0, 1 + 0.5 * ring_slow(n, r, 9))
    return np.tanh(0.62 * low + 0.6 * mid) + 0.17 * air


@sfx("loop", -20)
def BreathLoopFire(r):
    n = 3 * SR
    return fire_bed(n, r) + 0.75 * crackle(n, r, 26)


@sfx("shot", -16, 2)
def BreathStartFire(r, v=0):
    t = T(0.6)
    y = fire_bed(len(t), r, 0.2) * np.minimum(1, t / 0.05) ** 1.5 * np.exp(-np.maximum(0, t - 0.12) / 0.16)
    y += 0.9 * np.sin(2 * np.pi * np.cumsum(55 + 80 * np.exp(-t / 0.07)) / SR) * np.exp(-t / 0.13) * np.minimum(1, t / 0.01)
    return fade(y + 0.4 * crackle(len(t), r, 30, False) * np.exp(-t / 0.3), 0.004, 0.15)


@sfx("shot", -20, 2)
def BreathEndFire(r, v=0):
    t = T(0.9)
    y = fire_bed(len(t), r) * np.exp(-t / 0.13)
    y = var_lowpass(y, 300 + 5000 * np.exp(-t / 0.12), float(SR)) + 0.55 * crackle(len(t), r, 24, False) * np.exp(-t / 0.35)
    return fade(y, 0.02, 0.2)


def wind_bed(n, r, f0=620, depth=0.35):
    x = ring_noise(n, r, band(120, 6000, -0.35))
    c = f0 * 2 ** (depth * ring_slow(n, r, 1.6))
    y = circ(lambda v: resonator(v, np.concatenate([c[-(len(v) - n) :], c]), np.full(len(v), 2.4), float(SR)), x)
    y2 = circ(lambda v: resonator(v, np.concatenate([c[-(len(v) - n) :], c]) * 2.7, np.full(len(v), 3.5), float(SR)), x)
    return y / np.std(y) * 0.7 + y2 / np.std(y2) * 0.25 + 0.22 * ring_noise(n, r, band(90, 300, -0.5))


def ring_whistle(n, r, midi, level):
    """Tiếng sáo mơ hồ trong gió: nhiễu cực hẹp quanh một nốt."""
    f = hz(midi)
    y = ring_noise(n, r, lambda q: np.exp(-(((q - f) / 5) ** 2)) + 0.18 * np.exp(-(((q - 2 * f) / 9) ** 2)))
    return y * np.maximum(0, 0.7 + 0.6 * ring_slow(n, r, 1.3)) * level


@sfx("loop", -20.5)
def BreathLoopWind(r):
    n = 3 * SR
    return wind_bed(n, r, 780, 0.45) + ring_whistle(n, r, 81, 0.15) + ring_whistle(n, r, 86, 0.09)


@sfx("shot", -17, 2)
def BreathStartWind(r, v=0):
    t = T(0.6)
    x = noise(len(t), r)
    y = resonator(x, 350 + 1900 * np.clip(t / 0.22, 0, 1) ** 1.5 * np.exp(-np.maximum(0, t - 0.22) / 0.4), np.full(len(t), 2.2), float(SR))
    env = np.clip(t / 0.16, 0, 1) ** 1.6 * np.exp(-np.maximum(0, t - 0.18) / 0.13)
    s = flute([(0, 1, 81, "/")], 0.35, len(t) / SR, [2, 4, 7, 9, 11], 4)[: len(t)]
    return fade(norm(y * env) + 0.16 * norm(np.pad(s, (0, len(t) - len(s)))), 0.004, 0.15)


@sfx("shot", -21, 2)
def BreathEndWind(r, v=0):
    t = T(0.7)
    y = resonator(noise(len(t), r), 1300 * np.exp(-t / 0.35) + 250, np.full(len(t), 2.0), float(SR))
    return fade(y * np.exp(-t / 0.17), 0.02, 0.2)


GLASS = [86, 88, 91, 93, 95, 98, 100, 103]


def glass(r, midi, vel=0.7, sec=1.2):
    return bar(midi, r, vel, [1, 2.32, 4.25, 6.63], [0.42, 0.22, 0.1, 0.05], [1, 0.4, 0.25, 0.12], 0.06, sec, 0.003)


@sfx("loop", -21)
def BreathLoopIce(r):
    n = 3 * SR
    y = 0.42 * ring_noise(n, r, band(2600, 9000, 0.1)) * (1 + 0.3 * ring_slow(n, r, 6)) + 0.3 * wind_bed(n, r, 1500, 0.25)
    chimes = np.zeros(n + 2 * SR)
    for k in range(20):
        put(chimes, glass(r, r.choice(GLASS), r.uniform(0.25, 0.8)), k * 3 / 20 + r.uniform(0, 0.08), 0.75)
    chimes[: 2 * SR] += chimes[n:]
    return y + chimes[:n] + 0.35 * crackle(n, r, 16, True, 3500, 9500)


@sfx("shot", -17, 2)
def BreathStartIce(r, v=0):
    t = T(1.1)
    y = 0.5 * bp(noise(len(t), r), 2500, 9500) * np.clip(t / 0.08, 0, 1) * np.exp(-np.maximum(0, t - 0.1) / 0.12)
    for k, m in enumerate([86, 91, 95, 98]):
        put(y, glass(r, m, 0.5 + 0.12 * k), 0.025 * k, 0.6)
    return fade(y, 0.003, 0.2)


@sfx("shot", -20, 2)
def BreathEndIce(r, v=0):
    t = T(1.3)
    y = 0.3 * bp(noise(len(t), r), 3000, 9500) * np.exp(-t / 0.12)
    for k, m in enumerate([98, 95, 91]):
        put(y, glass(r, m, 0.6 - 0.12 * k), 0.06 * k, 0.6)
    return fade(y, 0.004, 0.2)


@sfx("loop", -20.5)
def BreathLoopStorm(r):
    n = 3 * SR
    t = np.arange(n) / SR
    wob = 0.4 * np.sin(2 * np.pi * t / 3 * 2) + 0.12 * ring_slow(n, r, 8)
    ph = 2 * np.pi * 96 * t + wob
    buzz = sum(np.sin(k * ph + k * k * 0.3) / k**0.75 for k in range(1, 26))
    gate = np.clip(0.75 + 0.5 * ring_slow(n, r, 13), 0.12, 1.8)
    hum = np.sin(ph) + 0.6 * np.sin(2 * ph)
    sparks = crackle(n, r, 34, True, 2200, 11000)
    arc = ring_noise(n, r, band(2500, 8000, 0)) * np.clip(ring_slow(n, r, 18) - 0.6, 0, 2)
    return np.tanh(0.32 * buzz * gate) * 0.6 + 0.35 * hum + 1.1 * sparks + 0.3 * arc


@sfx("shot", -16, 2)
def BreathStartStorm(r, v=0):
    t = T(0.55)
    f = 1800 * np.exp(-t / 0.05) + 96
    ph = 2 * np.pi * np.cumsum(f) / SR
    y = np.tanh(2 * sum(np.sin(k * ph) / k for k in range(1, 7))) * np.exp(-t / 0.12) * 0.5
    y += bp(noise(len(t), r), 1500, 10000) * np.exp(-t / 0.025) * 0.9 + 0.8 * crackle(len(t), r, 80, False, 2000, 11000) * np.exp(-t / 0.15)
    return fade(y, 0.0008, 0.12)


@sfx("shot", -20, 2)
def BreathEndStorm(r, v=0):
    t = T(0.6)
    ph = 2 * np.pi * np.cumsum(96 - 40 * t) / SR
    y = 0.5 * np.tanh(sum(np.sin(k * ph) / k for k in range(1, 9))) * np.exp(-t / 0.09) + crackle(len(t), r, 55, False, 2200, 10000) * np.exp(-t / 0.18)
    return fade(y, 0.004, 0.15)


# ===== Ngọc, quà =====
def crystal_bar(r, midi, vel, sec=1.2, bright=1.0):
    return bar(midi, r, vel, [1, 1.51, 2.76, 3.9, 5.4, 7.3], [0.28, 0.2, 0.16, 0.1, 0.07, 0.05], [1, 0.5, 0.6 * bright, 0.4 * bright, 0.3 * bright, 0.2 * bright], 0.35, sec, 0.004)


@sfx("shot", -18, 4)
def CrystalHit(r, v=0):
    a, b = [(88, 95), (91, 98), (86, 93), (93, 100)][v]
    y = crystal_bar(r, a, 0.8, 0.7) * 0.8
    put(y, crystal_bar(r, b, 0.5, 0.5), 0.012, 0.5)
    return fade(y + 0.35 * crackle(len(y), r, 25, False, 2500, 9000) * np.exp(-T(0.7)[: len(y)] / 0.08), 0.0004, 0.1)


def shatter(r, sec, pieces, spread, lo=80, hi=106):
    y = np.zeros(int(sec * SR))
    for _ in range(pieces):
        at = min(sec * 0.8, abs(r.exponential(spread)))
        put(y, crystal_bar(r, r.uniform(lo, hi), r.uniform(0.2, 0.9) * np.exp(-at / 0.5), 0.5, 1.3), at, 0.5)
    return y


@sfx("shot", -16, 3)
def CrystalCrack(r, v=0):
    t = T(0.8)
    y = shatter(r, 0.8, 7, 0.05, 84, 100) * 0.7
    y += 1.2 * bp(noise(len(t), r), 700, 6000) * np.exp(-t / 0.012) + 0.7 * crackle(len(t), r, 45, False, 1200, 7000) * np.exp(-t / 0.08)
    return fade(y, 0.0004, 0.15)


@sfx("shot", -14, 3)
def CrystalBreak(r, v=0):
    t = T(1.8)
    y = shatter(r, 1.8, 34, 0.16) * 0.75
    y += 1.6 * bp(noise(len(t), r), 500, 7000) * np.exp(-t / 0.03) + drum(95, r, 0.9, 0.16, 0.5, 0.6, 1.8)[: len(t)] * 0.8
    for k, m in enumerate([86, 91, 95, 98]):  # vỡ xong lấp lánh lên như có quà
        put(y, glass(r, m, 0.6), 0.16 + 0.055 * k, 0.45)
    return wet(fade(y, 0.0004, 0.3), ROOM, 0.12, 0.3)


@sfx("shot", -18, 3)
def Gold(r, k=0):
    y = np.zeros(int(0.7 * SR))
    lo, hi = [(95, 100), (98, 103), (93, 98)][k]
    for at, m, v in [(0, lo, 0.7), (0.055, hi, 0.9)]:
        put(y, bar(m, r, v, [1, 2.74, 5.2, 6.1], [0.22, 0.12, 0.06, 0.05], [1, 0.45, 0.3, 0.2], 0.25, 0.6, 0.004), at, 0.7)
    return y


@sfx("shot", -18)
def Heart(r):
    y = np.zeros(int(1.5 * SR))
    for at, m, v in [(0, 74, 0.7), (0.09, 79, 0.75), (0.18, 83, 0.9)]:
        put(y, bell(m, r, v, 1.2), at)
        put(y, 0.3 * np.sin(2 * np.pi * hz(m - 12) * T(0.8)) * adsr_exp(int(0.8 * SR), 0.01, 0.2), at)
    return wet(fade(y, 0.001, 0.2), ROOM, 0.15, 0.3)


# ===== Trứng =====
def egg_crack(step):
    def make(r):
        t = T(0.55 + 0.15 * step)
        y = 0.9 * crackle(len(t), r, 30 + 30 * step, False, 700, 4500) * np.exp(-t / (0.05 + 0.03 * step))
        for _ in range(1 + step):
            put(y, rim(r, r.uniform(0.6, 1), r.uniform(650, 1300)), abs(r.exponential(0.03)), 1.0)
        put(y, bell(79 + [0, 4, 7][step - 1], r, 0.5, len(t) / SR), 0.03, 0.28 * step)  # vết sau sáng hơn vết trước
        return fade(y, 0.0004, 0.15)
    return make


for _k in (1, 2, 3):
    MADE[f"EggCrack{_k}"] = (egg_crack(_k), "shot", -17.5 + _k * 0.8)


@sfx("shot", -14)
def EggBurst(r):
    t = T(1.4)
    y = 1.1 * crackle(len(t), r, 110, False, 600, 5000) * np.exp(-t / 0.12) + 1.3 * bp(noise(len(t), r), 400, 5000) * np.exp(-t / 0.03)
    y += drum(80, r, 1, 0.25, 0.6, 0.5, 1.4)[: len(t)]
    up = resonator(noise(len(t), r), 500 + 5000 * np.clip(t / 0.4, 0, 1), np.full(len(t), 2.0), float(SR))
    y += 0.5 * up / np.std(up) * np.exp(-(((t - 0.2) / 0.15) ** 2)) * 0.5
    for k in range(7):
        put(y, glass(r, GLASS[k], 0.5), 0.1 + 0.04 * k, 0.4)
    return wet(fade(y, 0.0004, 0.3), HALL, 0.15, 0.8)


# ===== Tiếng rồng =====
def voice(f0, sec, r, formants, rough=0.0, rough_hz=30.0, breath=0.15, tilt=1.0, sub=0.0, drive=1.5, jitter=0.012):
    """Giọng thú: dây thanh rung (xung có nhiễu loạn) qua các khoang cộng hưởng. f0, formants: mảng theo thời gian."""
    n = int(sec * SR)
    f = f0 * (1 + jitter * smooth_noise(n, 45, r) + jitter * smooth_noise(n, 9, r))
    ph = np.cumsum(f) / SR
    pulse = np.zeros(n)
    top = int(min(60, 9000 / max(30, f0.min())))
    for k in range(1, top + 1):
        pulse += np.sin(2 * np.pi * k * ph + 0.7 * np.sin(k)) / k**tilt * np.clip((SR * 0.42 - k * f) / 2000, 0, 1)
    if sub:
        for k in (0.5, 1.5, 2.5, 3.5):  # nửa cao độ: giọng thú to, gằn
            pulse += sub * np.sin(2 * np.pi * k * ph + k) / k**0.6
    am = 1 + rough * np.sin(2 * np.pi * np.cumsum(rough_hz * (1 + 0.25 * smooth_noise(n, 8, r))) / SR)
    src = pulse * am + breath * hp(noise(n, r), 200, 1) * (1 + 0.6 * rough * smooth_noise(n, 25, r))
    out = 0.12 * src
    for freq, q, a in formants:
        out += a * resonator(src, np.broadcast_to(freq, (n,)).astype(float).copy(), np.full(n, float(q)), float(SR))
    out = out / (np.std(out) + 1e-9)
    return np.tanh(drive * 0.6 * out) / drive


def fit_to(y, n):
    """Cắt hoặc đệm lặng cho đúng n mẫu."""
    return y[:n] if len(y) >= n else np.pad(y, (0, n - len(y)))


def swell(t, points):
    x, y = zip(*points)
    return np.interp(t, x, y)


def adult_roar(kind):
    def make(r):
        sec = [2.6, 3.0, 2.3, 2.0][kind]
        t = T(sec)
        u = t / sec
        base = [62, 54, 70, 66][kind]
        bend = swell(u, [(0, 0.72), (0.1, 1.15), (0.3, 1.25), (0.62, 1.05), (0.85, 0.82), (1, 0.6)])
        if kind == 1:  # hai đợt: gầm rồi ngân dài
            bend = swell(u, [(0, 0.7), (0.08, 1.1), (0.2, 1.0), (0.3, 1.3), (0.55, 1.2), (0.8, 0.9), (1, 0.6)])
        if kind == 3:  # tiếng gầm cộc: vọt lên rồi tắt nhanh, như hất đầu
            bend = swell(u, [(0, 0.9), (0.06, 1.3), (0.2, 1.1), (0.5, 0.95), (1, 0.7)])
        mouth = swell(u, [(0, 0.35), (0.12, 1.0), (0.55, 0.95), (0.85, 0.5), (1, 0.3)])
        env = swell(u, [(0, 0), (0.05, 0.75), (0.14, 1), (0.5, 0.88), (0.78, 0.42), (1, 0)]) ** 1.2
        if kind == 1:
            env = env * swell(u, [(0, 1), (0.15, 1), (0.21, 0.6), (0.3, 1.05), (1, 1)])
        if kind == 3:
            env = swell(u, [(0, 0), (0.03, 1), (0.2, 0.9), (0.55, 0.5), (1, 0)]) ** 1.1
        tract = lambda s: [(130 * s + 110 * mouth, 3, 1.15), (310 * s + 230 * mouth, 4, 0.8), (750 * s + 420 * mouth, 5, 0.3), (1900 * s + 500 * mouth, 5, 0.09)]
        chest = voice(base * bend, sec, r, tract(0.95), 0.4, 27, 0.25, 0.85, 0.45, 1.7, 0.008)
        throat = voice(base * 2.02 * bend, sec, r, tract(1.15), 0.5, 34, 0.3, 0.85, 0.3, 2.2, 0.012)
        howl = voice(base * 4.03 * bend * (1 + 0.012 * np.sin(2 * np.pi * 5 * t)), sec, r, tract(1.25), 0.2, 24, 0.1, 1.0, 0, 1.2, 0.01)
        air = noise(len(t), r)
        rasp = resonator(air, 500 + 1000 * mouth, np.full(len(t), 1.6), float(SR)) * np.maximum(0, 1 + 0.8 * smooth_noise(len(t), 38, r))
        y = 0.9 * chest + 0.75 * throat + 0.42 * howl * swell(u, [(0, 0), (0.15, 1), (0.6, 1), (0.8, 0)]) + 0.2 * rasp / np.std(rasp) * mouth
        subs = np.sin(2 * np.pi * np.cumsum(base * 0.62 * bend) / SR) * (1 + 0.3 * smooth_noise(len(t), 12, r))
        y = (y + 0.32 * subs) * env
        # Kim loại ngân rất nhẹ phía sau: rồng thiêng chứ không phải thú hoang
        halo = np.zeros(len(t))
        put(halo, gong(base * 2, r, 0.6, sec, 1.4, 0.4), 0.1, 0.55)
        y = np.tanh(1.25 * y) + halo * 0.4
        # Lớp ĐẦU VA: cú dậm ngực trầm và tiếng quật hơi ở đầu tiếng gầm, để tiếng gầm "đánh" vào tai trước khi nở ra
        head = 0.75 * fit_to(big_drum(r, 0.8, base * 0.85), len(t)) * np.exp(-t / 0.35) + 0.45 * bp(noise(len(t), r), 120, 1800) * np.exp(-t / 0.05)
        # Lớp ĐUÔI: hơi thở ra nặng nề sau khi gầm, nghe như lồng ngực xẹp xuống
        outt = sec * 0.78
        exhale = resonator(noise(len(t), r), 330 + 160 * np.exp(-np.maximum(0, t - outt) / 0.5), np.full(len(t), 1.5), float(SR))
        exhale = exhale / (np.std(exhale) + 1e-9) * 0.16 * np.clip((t - outt) / 0.25, 0, 1) * np.exp(-np.maximum(0, t - outt - 0.1) / 0.45)
        y = y + head + exhale
        return wet(fade(y, 0.004, 0.35), HALL, 0.3, 1.1)
    return make


for _k in (0, 1, 2, 3):
    MADE[f"AdultRoar{_k + 1}"] = (adult_roar(_k), "shot", -11.5)


def youth_call(kind):
    def make(r):
        sec = [0.85, 1.05, 0.75][kind]
        t = T(sec)
        u = t / sec
        if kind == 0:
            f = 235 * swell(u, [(0, 0.8), (0.15, 1.5), (0.45, 1.75), (0.8, 1.2), (1, 0.85)])
            env = swell(u, [(0, 0), (0.08, 1), (0.6, 0.85), (1, 0)])
        elif kind == 1:  # hai tiếng: ngắn rồi dài
            f = 225 * swell(u, [(0, 0.9), (0.1, 1.35), (0.24, 1.1), (0.34, 1.2), (0.5, 1.95), (0.8, 1.6), (1, 1.05)])
            env = swell(u, [(0, 0), (0.06, 1), (0.2, 0.7), (0.28, 0.05), (0.38, 1), (0.75, 0.8), (1, 0)])
        else:  # hai tiếng ngắn gọn, như gật đầu đáp lại
            f = 250 * swell(u, [(0, 1.0), (0.2, 1.6), (0.4, 1.2), (0.55, 1.55), (1, 1.0)])
            env = swell(u, [(0, 0), (0.08, 1), (0.3, 0.5), (0.4, 0.1), (0.5, 1), (0.8, 0.6), (1, 0)])
        m = env
        y = voice(f, sec, r, [(420 + 420 * m, 4, 1), (1150 + 600 * m, 5, 0.7), (2700, 6, 0.3)], 0.35, 30, 0.22, 1.0, 0.25, 1.5, 0.015)
        return wet(fade(y * env, 0.005, 0.1), ROOM, 0.18, 0.4)
    return make


for _k in (0, 1, 2):
    MADE[f"YouthCall{_k + 1}"] = (youth_call(_k), "shot", -15)


def baby_chirp(kind):
    def make(r):
        sec = [0.34, 0.5, 0.62, 0.42][kind]
        t = T(sec)
        u = t / sec
        if kind == 0:
            f = 620 * swell(u, [(0, 0.8), (0.4, 1.5), (1, 1.25)])
            env = swell(u, [(0, 0), (0.12, 1), (0.6, 0.8), (1, 0)])
        elif kind == 1:
            f = 600 * swell(u, [(0, 0.9), (0.25, 1.4), (0.42, 1.1), (0.55, 1.2), (0.8, 1.9), (1, 1.6)])
            env = swell(u, [(0, 0), (0.08, 1), (0.35, 0.6), (0.45, 0.02), (0.55, 1), (0.8, 0.8), (1, 0)])
        elif kind == 2:  # ngáp nhỏ rồi rung như mèo
            f = 560 * swell(u, [(0, 0.75), (0.35, 1.35), (0.7, 1.15), (1, 0.7)]) * (1 + 0.035 * np.sin(2 * np.pi * 24 * t))
            env = swell(u, [(0, 0), (0.15, 0.8), (0.4, 1), (1, 0)])
        else:  # tiếng 'ư?' ngắn lên giọng
            f = 700 * swell(u, [(0, 0.9), (0.3, 1.1), (1, 1.7)])
            env = swell(u, [(0, 0), (0.15, 1), (0.7, 0.9), (1, 0)])
        y = voice(f, sec, r, [(1000 + 500 * env, 4, 1), (2500 + 400 * env, 6, 0.6), (4200, 6, 0.2)], 0.12 if kind < 2 else 0.35, 26, 0.12, 1.35, 0.0, 1.1, 0.01)
        return wet(fade(y * env, 0.004, 0.05), ROOM, 0.1, 0.25)
    return make


for _k in (0, 1, 2, 3):
    MADE[f"BabyChirp{_k + 1}"] = (baby_chirp(_k), "shot", -17)


# ===== Cưỡi, bay =====
@sfx("shot", -11.5, 2)
def AdultLand(r, v=0):
    t = T(2.2)
    y = 1.1 * big_drum(r, 1.0, 44)[: len(t)] + 0.8 * drum(66, r, 1.0, 0.35, 0.6, 0.5, 2.2)[: len(t)]
    y += 1.0 * bp(noise(len(t), r), 60, 700) * np.exp(-t / 0.16) + 0.4 * bp(noise(len(t), r), 700, 3500) * np.exp(-t / 0.05)
    y += 0.5 * crackle(len(t), r, 45, False, 500, 2600) * np.exp(-t / 0.3) * np.clip(t / 0.05, 0, 1)
    wave = resonator(noise(len(t), r), 900 * np.exp(-t / 0.4) + 180, np.full(len(t), 1.2), float(SR))
    y += 0.4 * wave / np.std(wave) * np.clip(t / 0.08, 0, 1) * np.exp(-t / 0.4)
    put(y, bronze(r, 0.6, 72), 0.01, 0.6)
    return wet(fade(np.tanh(1.1 * y), 0.0005, 0.3), HALL, 0.2, 0.8)


@sfx("shot", -17, 4)
def FootHeavy(r, v=0):
    t = T(0.6)
    y = drum([58, 54, 62, 56][v], r, 0.8, 0.13, 0.5, 0.25, 0.6, 0.2, 0.6)[: len(t)] + 0.5 * bp(noise(len(t), r), 90, 900) * np.exp(-t / 0.05) + 0.3 * crackle(len(t), r, 30, False, 600, 3000) * np.exp(-t / 0.1)
    return fade(y, 0.0008, 0.15)


# ===== Giao diện =====
@sfx("shot", -20, 3)
def UiClick(r, v=0):
    n = int(0.14 * SR)
    first = [phach(r, 0.6), tre(r, 0.7, 900), go(r, 0.7, 420)][v][:n]
    return fade(np.pad(first, (0, n - len(first))) + 0.5 * np.pad(trung([86, 89, 84][v], r, 0.5)[:n], (0, 0)), 0.0004, 0.05)


@sfx("shot", -20)
def UiOpen(r):
    y = np.zeros(int(0.6 * SR))
    for k, m in enumerate([74, 79, 83]):
        put(y, trung(m, r, 0.6), 0.045 * k)
    return fade(y, 0.0005, 0.2)


@sfx("shot", -21)
def UiClose(r):
    y = np.zeros(int(0.5 * SR))
    for k, m in enumerate([79, 74]):
        put(y, trung(m, r, 0.55), 0.05 * k)
    return fade(y, 0.0005, 0.2)


@sfx("shot", -20)
def UiError(r):
    y = np.zeros(int(0.5 * SR))
    for k in range(2):
        put(y, trung(57 - k, r, 0.8), 0.1 * k)
        put(y, rim(r, 0.4, 420), 0.1 * k)
    return fade(y, 0.0005, 0.15)


@sfx("shot", -17)
def UiBuy(r):
    y = np.zeros(int(1.0 * SR))
    for k in range(4):
        put(y, bar([91, 95, 98, 103][k], r, 0.7, [1, 2.74, 5.2], [0.25, 0.12, 0.06], [1, 0.45, 0.3], 0.25, 0.6, 0.004), 0.05 * k, 0.6)
    put(y, sinh_tien(r, 0.9), 0.0)
    return fade(y, 0.0005, 0.2)


# ===== Tiếng nền =====
@sfx("shot", -21, 2)
def LanternBell(r, v=0):
    y = bell([91, 93][v], r, 0.6, 2.4)
    put(y, bell(95, r, 0.35, 1.8), 0.21)
    return wet(y, ROOM, 0.2, 0.3)


def cave_drip(kind):
    def make(r):
        y = drop_sound(r, [900, 1350, 1100, 1600][kind], 0.9)
        y = np.concatenate([y, np.zeros(int(0.5 * SR))])
        if kind % 2:
            put(y, drop_sound(r, 1700, 0.5), 0.13)
        return wet(y, CAVE, 0.45, 2.0)
    return make


for _k in (0, 1, 2, 3):
    MADE[f"CaveDrip{_k + 1}"] = (cave_drip(_k), "shot", -21)


@sfx("loop", -22)
def SeaLoop(r):
    n = 16 * SR
    t = np.arange(n) / SR
    y = 0.3 * ring_noise(n, r, band(80, 500, -0.6)) * (1 + 0.25 * ring_slow(n, r, 0.5))
    for start, size in [(0.5, 1.0), (4.6, 0.7), (8.1, 0.95), (12.4, 0.8)]:  # bốn con sóng không đều
        d = (t - start) % 16
        env = np.where(d < 1.7, (d / 1.7) ** 2, np.exp(-(d - 1.7) / 1.15)) * size
        y += env * (0.55 * ring_noise(n, r, band(180, 1300, -0.5)) + 0.26 * ring_noise(n, r, band(1500, 6500, -0.4)) * np.where(d > 1.2, 1, 0.3 + d * 0.58))
    return y


# ===== Lốc lửa =====
@sfx("shot", -11.5)
def TornadoBurst(r):
    t = T(2.0)
    y = 0.9 * big_drum(r, 1.0, 50)[: len(t)] + 0.7 * drum(75, r, 1, 0.3, 0.7, 0.6, 2.0)[: len(t)]
    bed = fire_bed(len(t), r, 0.3)
    y += 1.1 * bed * np.clip(t / 0.03, 0, 1) * np.exp(-t / 0.5)
    y += 0.7 * crackle(len(t), r, 60, False) * np.exp(-t / 0.5)
    sweep = resonator(noise(len(t), r), 300 + 2600 * np.exp(-t / 0.25), np.full(len(t), 1.8), float(SR))
    y += 0.45 * sweep / np.std(sweep) * np.exp(-t / 0.3)
    return wet(fade(np.tanh(y), 0.001, 0.4), HALL, 0.22, 0.8)


@sfx("loop", -18)
def TornadoLoop(r):
    n = 4 * SR
    t = np.arange(n) / SR
    spin = 0.5 + 0.5 * np.sin(2 * np.pi * t * 1.5 + 0.6 * np.sin(2 * np.pi * t / 4))  # xoáy lướt qua tai 1,5 vòng mỗi giây
    y = fire_bed(n, r, 0.3) * (0.65 + 0.5 * spin) + 0.5 * wind_bed(n, r, 520, 0.6) * (1.1 - 0.6 * spin)
    return y + 0.55 * crackle(n, r, 22) + 0.35 * ring_noise(n, r, band(35, 90, 0))


def finish(x, kind, loud):
    x = x - np.mean(x)
    if kind == "loop":
        x = circ(lambda v: hp(v, 30), x)
    else:
        x = hp(x, 28)
    # Độ to: tiếng ngắn đo cửa sổ 400 ms to nhất, tiếng lặp đo cả đoạn
    if kind == "loop":
        now = lufs(x)
    else:
        w = int(0.4 * SR)
        y = _k(np.pad(x, (0, w)))
        now = -0.691 + 10 * np.log10(np.max(np.convolve(y**2, np.ones(w) / w, "valid") if len(y) < 40000 else (np.cumsum(y**2)[w:] - np.cumsum(y**2)[:-w]) / w) + 1e-12)
    x = x * db(loud - now)
    fn = lambda v: limit(v, -2.3, 0.002, 0.06)
    return circ(fn, x, 0.5) if kind == "loop" else fade(fn(x), 0.0003, 0.02)


def _k(x):
    from dsp import _k_weight
    return _k_weight(x[:, None])[:, 0]


def render(name):
    fn, kind, loud = MADE[name]
    return finish(fn(rng_of(zlib.crc32(name.encode()))), kind, loud)
