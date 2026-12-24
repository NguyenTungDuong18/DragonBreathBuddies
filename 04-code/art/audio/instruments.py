"""Nhạc cụ mô phỏng vật lý: sáo trúc, đàn bầu, đàn tranh, đàn nguyệt, t'rưng, đàn đá, trống, chiêng, dây, tù và."""
import re
import numpy as np
from numba import njit
from dsp import *

CR = 441  # nhịp điều khiển (lần/giây)
HOP = SR // CR
NAMES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def note(name):
    m = re.match(r"([A-G])([#b]?)(-?\d)$", name)
    return NAMES[m[1]] + {"#": 1, "b": -1, "": 0}[m[2]] + 12 * (int(m[3]) + 1)


def parse(text, start=0.0):
    """'D5:1.5~ r:.5' -> [(phách, độ dài, midi, dấu)]. Dấu:
    ~ rung sâu, / luyến từ dưới lên, \\ buông xuống cuối nốt, ^ láy trên, v láy dưới,
    m vỗ (nốt-trên-nốt), ' đánh lưỡi rõ, _ luyến không gảy lại, ! nhấn mạnh, , lấy hơi, p nhỏ."""
    out, at = [], start
    for token in text.replace("|", " ").split():
        m = re.match(r"([A-G][#b]?-?\d|r):([\d.]+)(.*)$", token)
        assert m, token
        d = float(m[2])
        if m[1] != "r":
            out.append((at, d, note(m[1]), m[3]))
        at += d
    return out, at


def neighbour(midi, scale, step):
    k = midi + step
    while k % 12 not in scale:
        k += step
    return k


def contour(events, spb, seconds, scale, rng, glide, vib, vib_rate=5.6, deep=0.5, late=0.0):
    """Đường cao độ (midi) liền một mạch cho cả câu, kèm mọi luyến láy. Trả về ở nhịp CR."""
    n = int(seconds * CR) + 1
    t = np.arange(n) / CR
    pitch = np.full(n, float(events[0][2]))
    vibs = np.zeros(n)
    spans = []
    prev_end, prev = -9.0, None
    for i, (beat, dur, midi, flag) in enumerate(events):
        t0 = beat * spb + late + rng.normal(0, 0.005)
        t1 = (beat + dur) * spb + late
        a, b = int(max(0, t0) * CR), min(n, int(t1 * CR) + 1)
        joined = prev is not None and beat * spb + late - prev_end < 0.03 and "," not in prev[3]
        pitch[a:] = midi
        local = t[a:b] - a / CR
        if joined:
            g = glide * (2.2 if "_" in flag else 1.0) * (0.8 + 0.4 * rng.random())
            g = min(g, dur * spb * 0.6)
            k = int(g * CR)
            c0 = max(0, a - k // 3)
            c1 = min(n, c0 + k + 1)
            if c1 > c0 + 1:
                u = np.linspace(0, 1, c1 - c0)
                pitch[c0:c1] = prev[2] + (midi - prev[2]) * (0.5 - 0.5 * np.cos(np.pi * u))
        elif "/" not in flag:
            pitch[a:b] -= 0.45 * np.exp(-local / 0.03)  # nốt đầu câu vào hơi thấp rồi lên đúng
        if "/" in flag:
            width = min(0.17, dur * spb * 0.4)
            pitch[a:b] -= 2.3 * (0.5 + 0.5 * np.cos(np.pi * np.clip(local / width, 0, 1)))
        g = min(0.075, dur * spb * 0.25)
        up, down = neighbour(midi, scale, 1) - midi, neighbour(midi, scale, -1) - midi
        bump = lambda c, w: np.exp(-(((local - c) / w) ** 4))
        if "^" in flag:
            pitch[a:b] += up * bump(g * 0.4, g * 0.62)
        if "v" in flag:
            pitch[a:b] += down * bump(g * 0.4, g * 0.62)
        if "m" in flag:
            pitch[a:b] += up * bump(g * 1.6, g * 0.6)
        if "t" in flag:
            pitch[a:b] += up * (0.5 - 0.5 * np.tanh(3 * np.cos(2 * np.pi * 9.5 * local))) * np.clip(local / 0.1, 0, 1)
        if "\\" in flag:
            back = t1 - t[a:b]
            pitch[a:b] -= 2.0 * np.clip(1 - back / 0.16, 0, 1) ** 2
        if dur * spb > 0.42:
            onset = 0.2 if "~" in flag else 0.3
            amount = vib * (deep / 0.2 if "~" in flag else 1.0)
            rate = vib_rate * (1 + 0.05 * rng.normal())
            swell = np.clip((local - onset) / 0.35, 0, 1)
            phase = 2 * np.pi * np.cumsum(rate * (1 + 0.12 * swell)) / CR if np.isscalar(rate) else 0
            vibs[a:b] = np.sin(phase) * swell * amount
        spans.append((a, b, midi, flag, joined, dur * spb))
        prev_end, prev = t1, (beat, dur, midi, flag)
    return pitch, vibs, spans


def to_audio_rate(x, n):
    return np.interp(np.arange(n) / HOP, np.arange(len(x)), x)


@njit(cache=True, fastmath=True)
def _bore(x, delay, g, a):
    """Nhiễu hơi đi qua ống trúc: đường trễ có hồi tiếp, nên tiếng gió cũng 'có cao độ'."""
    size = 2048
    buf = np.zeros(size)
    y = np.empty(len(x))
    s = 0.0
    w = 0
    for i in range(len(x)):
        d = delay[i]
        k = int(d)
        f = d - k
        v = buf[(w - k) % size] * (1 - f) + buf[(w - k - 1) % size] * f
        s += a * (v - s)
        out = x[i] + g * s
        buf[w] = out
        w = (w + 1) % size
        y[i] = out
    return y


def flute(events, spb, seconds, scale, seed=1, breath=1.0, low=False, late=0.0, vib=0.2):
    """Sáo trúc (low=True: tiêu, trầm và nhiều hơi hơn)."""
    rng = rng_of(seed)
    pitch, vibs, spans = contour(events, spb, seconds, scale, rng, 0.045, vib, 5.4, 0.42, late)
    m = len(pitch)
    press = np.zeros(m)
    chiff = np.zeros(m)
    for i, (a, b, midi, flag, joined, sec) in enumerate(spans):
        t = np.arange(b - a) / CR
        level = (1.18 if "!" in flag else 0.66 if "p" in flag else 0.94) * (1 + 0.05 * rng.normal())
        attack = 0.028 if ("'" in flag or "!" in flag) else 0.05
        env = level * (1 - np.exp(-t / attack)) if not joined or "'" in flag else np.full(b - a, level)
        if joined and "'" not in flag:  # luyến: chỉ hụt hơi rất nhẹ
            env = env * (1 - 0.22 * np.exp(-(((t - 0.012) / 0.022) ** 2)))
        if sec > 0.6:  # nốt dài phồng lên rồi nhỏ lại
            env = env * (0.86 + 0.2 * np.sin(np.pi * np.clip(t / sec, 0, 1) ** 0.8))
        nxt = spans[i + 1] if i + 1 < len(spans) else None
        tail = nxt is None or not nxt[4] or "'" in nxt[3]
        if tail:
            rel = 0.05 if (nxt is not None and "'" in nxt[3] and nxt[4]) else 0.1
            env = env * np.clip((b - a) / CR - t, 0, rel) / rel
        press[a:b] = np.maximum(env, 0)
        if not joined or "'" in flag:
            chiff[a:b] += (1.0 if "!" in flag else 0.65) * np.exp(-t / 0.022)
    press = np.convolve(press, np.hanning(9) / np.hanning(9).sum(), "same")
    n = int(seconds * SR)
    drift = smooth_noise(n, 3.0, rng) * 0.035 + smooth_noise(n, 11, rng) * 0.018
    vib_a = to_audio_rate(vibs, n)
    midi_a = to_audio_rate(pitch, n) + vib_a + drift
    f0 = hz(midi_a)
    p = to_audio_rate(press, n) * (1 + 0.9 * vib_a) * (1 + 0.05 * smooth_noise(n, 7, rng))
    p = np.maximum(p, 0)
    ch = to_audio_rate(chiff, n)
    phase = 2 * np.pi * np.cumsum(f0) / SR + smooth_noise(n, 60, rng) * 0.03
    reg = np.clip((midi_a - 74) / 14, -1, 1)  # âm khu cao thì gần hình sin, thấp thì dày bồi âm
    base = [0, -9 - 6 * reg, -13 - 8 * reg, -23 - 9 * reg, -28 - 9 * reg, -37 - 9 * reg, -42 - 8 * reg]
    out = np.zeros(n)
    for k, level in enumerate(base, start=1):
        amp = db(level) * p ** (1 + 0.55 * (k - 1)) * (1 + 0.12 * smooth_noise(n, 9, rng))
        if k == 2:
            amp = amp + 0.35 * ch * p  # âm đầu bị 'vọt' lên bồi hai như thổi thật
        amp = amp * np.clip((17000 - k * f0) / 3000, 0, 1)
        out += amp * np.sin(k * phase + rng.random() * 6.28)
    air = noise(n, rng)
    white = hp(air, 350, 1)
    drive = white * (0.016 * p + 0.11 * ch * p + 0.003 * (p > 0.01)) * breath * (1.9 if low else 1.0)
    tube = _bore(drive, SR / np.maximum(f0, 60) - 0.9, 0.93, 0.62)
    hiss = bp(air, 2600, 9500) * (0.013 * p**1.4 + 0.045 * ch * p) * breath
    out = out + tube * 0.55 + hiss
    # Thân trúc: hơi dày ở 700-1500 Hz, bớt chói
    out = out + 0.22 * bp(out, 650, 1500)
    out = lp(out, 7800, 1)
    return hp(out, 180 if low else 260) * 0.5


@njit(cache=True, fastmath=True)
def _string(exc, delay, loss, damp, stretch):
    """Karplus-Strong mở rộng: trễ thay đổi theo thời gian (nhấn, rung), nội suy bậc 3."""
    size = 4096
    buf = np.zeros(size)
    y = np.empty(len(exc))
    s = 0.0
    ax = ay = 0.0
    w = 0
    for i in range(len(exc)):
        d = delay[i]
        k = int(d)
        f = d - k
        a0 = buf[(w - k + 1) % size]
        a1 = buf[(w - k) % size]
        a2 = buf[(w - k - 1) % size]
        a3 = buf[(w - k - 2) % size]
        v = a1 + 0.5 * f * (a2 - a0 + f * (2 * a0 - 5 * a1 + 4 * a2 - a3 + f * (3 * (a1 - a2) + a3 - a0)))
        s = (1 - damp) * v + damp * s
        # thông tất bậc 1: dây thép hơi lệch bồi âm cho sáng
        ap = -stretch * s + ax + stretch * ay
        ax, ay = s, ap
        out = exc[i] + loss * ap
        buf[w] = out
        w = (w + 1) % size
        y[i] = out
    return y


def pluck(midi, seconds, rng, vel=0.8, t60=2.6, damp=0.28, where=0.13, stretch=0.0, bend=None, hard=1.0):
    """Một tiếng gảy. bend: hàm t -> lệch nửa cung (nhấn/rung sau khi gảy)."""
    n = int(seconds * SR)
    f = hz(midi)
    period = SR / f
    t = np.arange(n) / SR
    width = int(period)
    exc = np.zeros(n)
    burst = rng.uniform(-1, 1, width)
    ramp = np.minimum(1, np.arange(width) / 3.0)
    burst = burst * 0.65 + 0.9 * (np.arange(width) < period * 0.4) - 0.36
    burst = lp(burst * ramp, 1500 + 9000 * hard * vel**1.5, 1)
    exc[:width] = burst - burst.mean()
    shift = int(period * where)
    if shift > 0:  # chỗ gảy trên dây làm khuyết vài bồi âm
        exc[shift:] -= 0.85 * exc[:-shift]
    damp = damp * min(1.0, 200.0 / f) ** 0.8  # dây cao cần tắt tiếng cao chậm hơn trong mỗi vòng
    delay_fix = damp / (1 - damp) + (1 + stretch) / (1 - stretch)
    cents = np.zeros(n) if bend is None else bend(t)
    cents = cents + 0.12 * vel * np.exp(-t / 0.05)  # gảy mạnh thì dây căng, cao độ nhích lên
    period_t = SR / (f * 2 ** (cents / 12))
    loss = 10 ** (-3 / (t60 * f))
    y = _string(exc, np.maximum(3.0, period_t - delay_fix), loss, damp, stretch)
    return fade(y * vel, 0.0005, 0.06)


def body(x, modes, mix=0.5, seed=5):
    """Thùng đàn: chập với vài dao động tắt nhanh."""
    rng = rng_of(seed)
    t = np.arange(int(0.12 * SR)) / SR
    ir = sum(a * np.sin(2 * np.pi * f * t + rng.random() * 6) * np.exp(-t / d) for f, a, d in modes)
    ir = ir / np.sqrt(np.sum(ir**2))
    wet = fftconvolve(x, ir)[: len(x)]
    return x * (1 - mix) + wet * mix


TRANH_BODY = [(210, 1, 0.03), (335, 0.8, 0.025), (520, 0.8, 0.018), (840, 0.6, 0.012), (1450, 0.6, 0.008), (2600, 0.5, 0.005)]
NGUYET_BODY = [(160, 1, 0.03), (290, 1, 0.022), (470, 0.8, 0.015), (980, 0.5, 0.009), (1900, 0.35, 0.005)]


def nhan(depth, rate, delay=0.18, settle=0.0):
    """Tay trái nhấn rung dây sau khi gảy."""
    def f(t):
        s = np.clip((t - delay) / 0.12, 0, 1) * np.exp(-np.maximum(0, t - delay) / 1.1)
        return depth * (0.5 - 0.5 * np.cos(2 * np.pi * rate * np.maximum(0, t - delay))) * s + settle * np.exp(-t / 0.07)
    return f


def tranh(midi, rng, vel=0.8, seconds=2.6, orn=None):
    return body(pluck(midi, seconds, rng, vel, t60=3.0 * (69 / max(50, midi)) ** 1.5, damp=0.14, where=0.09, stretch=0.12, bend=orn, hard=1.2), TRANH_BODY, 0.35)


def nguyet(midi, rng, vel=0.8, seconds=1.4, orn=None):
    return body(pluck(midi, seconds, rng, vel, t60=1.1, damp=0.36, where=0.16, bend=orn, hard=0.6), NGUYET_BODY, 0.5)


def bass(midi, rng, vel=0.8, seconds=1.6):
    n = int(seconds * SR)
    y = pluck(midi, seconds, rng, vel, t60=2.2, damp=0.45, where=0.2, hard=0.25)
    t = np.arange(n) / SR
    sub = np.sin(2 * np.pi * hz(midi) * t) * adsr_exp(n, 0.006, 0.45) * vel * 0.55
    return fade(lp(body(y, NGUYET_BODY, 0.3), 1900, 1) + sub, 0.001, 0.08)


def bau(events, spb, seconds, scale, seed=2, late=0.0):
    """Đàn bầu: một dây, gảy ở điểm bồi âm rồi uốn cần. Cao độ trượt liền, rung rất sâu."""
    rng = rng_of(seed)
    pitch, vibs, spans = contour(events, spb, seconds, scale, rng, 0.13, 0.3, 5.0, 0.62, late)
    n = int(seconds * SR)
    midi_a = to_audio_rate(pitch, n) + to_audio_rate(vibs, n) + 0.02 * smooth_noise(n, 4, rng)
    f0 = hz(midi_a)
    phase = 2 * np.pi * np.cumsum(f0) / SR
    levels = [0, -7, -15, -17, -25, -27, -33, -35, -40]
    taus = [1.7, 1.2, 0.8, 0.62, 0.45, 0.34, 0.25, 0.2, 0.16]
    env = np.zeros((len(levels), len(pitch)))
    click = np.zeros(n)
    for a, b, midi, flag, joined, sec in spans:
        vel = 1.15 if "!" in flag else 0.62 if "p" in flag else 0.9
        if "_" in flag and joined:
            continue
        t = np.arange(len(pitch) - a) / CR
        for k, tau in enumerate(taus):
            new = vel ** (1 + 0.2 * k) * np.minimum(1, t / 0.004) * np.exp(-t / (tau * 1.35))
            old = env[k, a:]
            env[k, a:] = np.maximum(new, old * np.exp(-t / 0.02))
        at = a * HOP
        m = min(int(0.05 * SR), n - at)
        if m > 100:
            click[at : at + m] += vel * bp(noise(m, rng), 900, 4500) * np.exp(-np.arange(m) / SR / 0.007) * 0.16
    out = np.zeros(n)
    for k, level in enumerate(levels, start=1):
        out += db(level) * to_audio_rate(env[k - 1], n) * np.sin(k * phase)
    out = np.tanh(1.3 * out) / 1.3 + click
    out = out + 0.25 * bp(out, 300, 900)
    return hp(out, 90) * 0.55


def bar(midi, rng, vel, ratios, taus, levels, knock=0.2, seconds=2.0, pair=0.0):
    """Thanh gõ (t'rưng, đàn đá, chuông): tổng các dạng dao động riêng."""
    n = int(seconds * SR)
    t = np.arange(n) / SR
    f = hz(midi)
    y = np.zeros(n)
    for i, (r, tau, a) in enumerate(zip(ratios, taus, levels)):
        fr = f * r * (1 + 0.002 * rng.normal())
        if fr > 16000:
            continue
        amp = a * vel ** (1 + 0.35 * i)
        y += amp * np.sin(2 * np.pi * fr * t + 6.28 * rng.random()) * np.exp(-t / tau)
        if pair:
            y += 0.6 * amp * np.sin(2 * np.pi * fr * (1 + pair) * t + 6.28 * rng.random()) * np.exp(-t / (tau * 0.9))
    y *= np.minimum(1, t / 0.0012)
    y += knock * vel * bp(noise(n, rng), 700, 5200) * np.exp(-t / 0.006)
    return fade(y, 0.0004, 0.05)


def trung(midi, rng, vel=0.8):
    return bar(midi, rng, vel, [1, 2.0, 3.02, 5.8], [0.3, 0.12, 0.07, 0.03], [1, 0.12, 0.3, 0.16], 0.28, 1.2) * 0.6


def dan_da(midi, rng, vel=0.8):
    return bar(midi, rng, vel, [1, 2.756, 5.404, 8.93, 1.503], [1.7, 0.75, 0.35, 0.16, 0.5], [1, 0.42, 0.26, 0.14, 0.1], 0.22, 5.0, 0.0022) * 0.45


def bell(midi, rng, vel=0.8, seconds=3.5):
    return bar(midi, rng, vel, [1, 2.0, 2.41, 3.01, 4.52, 6.7, 9.1], [1.5, 1.2, 0.9, 0.6, 0.4, 0.22, 0.12], [0.8, 0.5, 0.35, 0.3, 0.2, 0.14, 0.08], 0.05, seconds, 0.0016) * 0.4


MEMBRANE = [(1.0, 1.0, 1.0), (1.59, 0.62, 0.62), (2.14, 0.42, 0.45), (2.3, 0.34, 0.4), (2.65, 0.26, 0.34), (2.92, 0.22, 0.3), (3.5, 0.16, 0.24), (4.06, 0.12, 0.2), (4.6, 0.08, 0.16)]


def drum(f, rng, vel=0.8, tau=0.42, drop=0.35, snap=0.5, seconds=1.8, shell=0.35, tone=1.0, drop_time=0.045):
    """Trống da: dạng dao động mặt trống + tụt cao độ lúc đánh + tiếng dùi + thùng gỗ."""
    n = int(seconds * SR)
    t = np.arange(n) / SR
    bend = 1 + drop * vel * np.exp(-t / drop_time)
    phase = 2 * np.pi * np.cumsum(f * bend) / SR
    y = np.zeros(n)
    where = 0.25 + 0.5 * rng.random()  # chỗ đánh lệch tâm mỗi lần một khác
    for i, (r, a, d) in enumerate(MEMBRANE):
        amp = a * (1 if i == 0 else tone * (0.6 + where * 0.7)) * vel ** (1 + 0.25 * i)
        y += amp * np.sin(phase * r * (1 + 0.004 * rng.normal()) + rng.random() * (0.4 if i == 0 else 6)) * np.exp(-t / (tau * d))
    y *= np.minimum(1, t / 0.0015)
    x = noise(n, rng)
    y += snap * vel**1.6 * bp(x, 900, 5200) * np.exp(-t / 0.009)
    y += 0.3 * snap * vel * bp(x, 180, 900) * np.exp(-t / 0.05)
    y += shell * vel * 0.35 * (np.sin(2 * np.pi * f * 3.7 * t) * np.exp(-t / 0.05) + np.sin(2 * np.pi * f * 5.3 * t + 1) * np.exp(-t / 0.03))
    return fade(np.tanh(1.25 * y) / 1.25, 0.0003, 0.08)


def big_drum(rng, vel=0.9, f=58):
    return drum(f * (1 + 0.01 * rng.normal()), rng, vel, tau=0.62, drop=0.42, snap=0.42, seconds=2.6, tone=0.8)


def war_drums(rng, vel=0.9, f=66, count=4, spread=0.012):
    """Dàn trống nhiều người đánh gần cùng lúc, trải rộng trái phải."""
    n = int(2.9 * SR)
    out = np.zeros((n, 2))
    for i in range(count):
        d = drum(f * (0.86 + 0.13 * i) * (1 + 0.01 * rng.normal()), rng, vel * (0.85 + 0.2 * rng.random()), tau=0.5, drop=0.4, snap=0.55, seconds=2.4)
        at = int(abs(rng.normal(0, spread)) * SR)
        pan = (i / max(1, count - 1) - 0.5) * 1.3
        a = (pan + 1) * np.pi / 4
        out[at : at + len(d), 0] += d * np.cos(a)
        out[at : at + len(d), 1] += d * np.sin(a)
    return out / np.sqrt(count) * 1.2


def rim(rng, vel=0.8, f=1150):
    """Gõ tang trống: 'cắc'."""
    n = int(0.25 * SR)
    t = np.arange(n) / SR
    y = sum(a * np.sin(2 * np.pi * f * r * (1 + 0.01 * rng.normal()) * t + rng.random() * 6) * np.exp(-t / d) for r, a, d in [(1, 1, 0.022), (1.52, 0.7, 0.016), (2.31, 0.5, 0.011), (3.4, 0.35, 0.007)])
    y += 0.7 * bp(noise(n, rng), 1500, 7000) * np.exp(-t / 0.004)
    return fade(y * vel, 0.0003, 0.02) * 0.6


def phach(rng, vel=0.8):
    return rim(rng, vel, 2050) * 0.8


def sinh_tien(rng, vel=0.8, seconds=0.35):
    """Sênh tiền: chùm đồng xu lắc."""
    n = int(seconds * SR)
    t = np.arange(n) / SR
    y = np.zeros(n)
    for _ in range(9):
        at = int(abs(rng.normal(0, 0.018)) * SR)
        f = rng.uniform(4800, 11800)
        s = np.sin(2 * np.pi * f * t[: n - at]) * np.exp(-t[: n - at] / rng.uniform(0.02, 0.07)) * rng.uniform(0.4, 1)
        y[at:] += s
    y += 1.2 * hp(noise(n, rng), 6500) * np.exp(-t / 0.028)
    return fade(y * vel, 0.001, 0.03) * 0.16


def cymbal(rng, vel=0.8, seconds=2.6, choke=1.0, f=320):
    """Chũm chọe: nhiều dạng kim loại lệch nhau + nhiễu, tiếng cao nở ra sau."""
    n = int(seconds * SR)
    t = np.arange(n) / SR
    y = np.zeros(n)
    for _ in range(46):
        fr = f * rng.uniform(1.0, 30) ** 1.02
        if fr < 15000:
            y += np.sin(2 * np.pi * fr * t + rng.random() * 6.28) * np.exp(-t / (choke * rng.uniform(0.25, 0.9) * (3000 / (fr + 2000)) ** 0.4)) * rng.uniform(0.3, 1)
    y = y * 0.09 + 0.5 * hp(noise(n, rng), 3800) * np.exp(-t / (0.45 * choke)) * (1 - 0.7 * np.exp(-t / 0.012))
    return fade(hp(y, 700) * vel, 0.0008, 0.2) * 0.5


def gong(f, rng, vel=0.8, seconds=6.0, tau=2.2, bloom=0.12):
    """Cồng chiêng: âm nền dày, bồi âm nở dần sau khi đánh."""
    n = int(seconds * SR)
    t = np.arange(n) / SR
    ratios = [1, 1.02, 1.52, 2.0, 2.03, 2.57, 3.02, 3.61, 4.19, 4.87, 5.6, 6.5, 7.6, 8.9]
    y = np.zeros(n)
    slide = 1 + 0.018 * np.exp(-t / 0.4)
    ph = 2 * np.pi * np.cumsum(f * slide) / SR
    for i, r in enumerate(ratios):
        a = 1.0 / (1 + 0.55 * i) * (0.75 + 0.5 * rng.random())
        grow = 1 - np.exp(-t / (0.004 + bloom * (i / len(ratios))))
        y += a * vel ** (1 + 0.15 * i) * grow * np.sin(ph * r * (1 + 0.003 * rng.normal()) + rng.random() * 6.28) * np.exp(-t / (tau / (1 + 0.22 * i)))
    y += 0.3 * vel * lp(noise(n, rng), 700) * np.exp(-t / 0.02)
    return fade(y, 0.001, 0.5) * 0.32


def bronze(rng, vel=0.8, f=98):
    """Trống đồng: thân kim loại rỗng, trầm ấm, ngân vừa phải và có hai âm gần nhau đập vào nhau."""
    n = int(4.0 * SR)
    t = np.arange(n) / SR
    y = np.zeros(n)
    for r, a, d in [(1, 1, 1.0), (1.013, 0.55, 1.1), (1.72, 0.5, 0.7), (2.31, 0.45, 0.8), (2.95, 0.34, 0.5), (3.72, 0.3, 0.42), (4.83, 0.2, 0.3), (6.27, 0.14, 0.22), (8.4, 0.09, 0.14), (11.2, 0.06, 0.1)]:
        y += a * vel ** (0.8 + r * 0.12) * np.sin(2 * np.pi * f * r * t + rng.random() * 6.28) * np.exp(-t / d)
    y *= np.minimum(1, t / 0.002)
    y += 0.35 * vel * bp(noise(n, rng), 300, 2600) * np.exp(-t / 0.012)
    return fade(np.tanh(y), 0.0005, 0.3) * 0.5


@njit(cache=True, fastmath=True)
def _saws(phase_inc, voices, seed_phase):
    n = phase_inc.shape[1]
    y = np.zeros(n)
    for v in range(voices):
        p = seed_phase[v]
        for i in range(n):
            d = phase_inc[v, i]
            p += d
            if p >= 1:
                p -= 1
            s = 2 * p - 1
            if p < d:  # polyBLEP khử răng cưa
                x = p / d
                s -= x + x - x * x - 1
            elif p > 1 - d:
                x = (p - 1) / d
                s -= x * x + x + x + 1
            y[i] += s
    return y / voices


def strings(midi, seconds, rng, vel=0.8, attack=0.5, release=0.7, cutoff=2100, swell=0.25, voices=5):
    """Dàn dây kéo: nhiều đàn hơi lệch nhau. Trả về stereo."""
    n = int((seconds + release) * SR)
    t = np.arange(n) / SR
    env = (1 - np.exp(-t / (attack / 2.2))) * np.clip((seconds + release - t) / release, 0, 1) ** 1.3
    env *= 1 + swell * np.sin(np.pi * np.clip(t / seconds, 0, 1))
    out = np.zeros((n, 2))
    for ch in range(2):
        inc = np.empty((voices, n))
        for v in range(voices):
            cents = rng.normal(0, 5.5) + 7 * np.sin(2 * np.pi * rng.uniform(4.6, 5.8) * t + rng.random() * 6) * np.clip(t / 0.8, 0, 1) + 3 * smooth_noise(n, 2, rng)
            inc[v] = hz(midi) * 2 ** (cents / 1200) / SR
        saw = _saws(inc, voices, rng.random(voices))
        cut = np.minimum(9000, (cutoff * 0.35 + cutoff * 0.75 * env * vel) * (1 + 0.1 * smooth_noise(n, 3, rng)))
        out[:, ch] = var_lowpass(saw, cut, float(SR))
        out[:, ch] += 0.012 * bp(noise(n, rng), 1500, 6000) * env
    return hp(out * env[:, None] * vel, 90) * 0.5


def staccato(midi, rng, vel=0.8, seconds=0.16):
    """Dây kéo ngắn, nhấn, dùng cho nền chạy đều khi cưỡi mây."""
    s = strings(midi, seconds, rng, vel, attack=0.022, release=0.12, cutoff=3400, swell=0, voices=4)
    n = len(s)
    t = np.arange(n) / SR
    bite = bp(noise(n, rng), 1800, 6500) * np.exp(-t / 0.018) * 0.05 * vel
    return s * (0.55 + 0.6 * np.exp(-t / 0.05))[:, None] + bite[:, None]


def horn(events, spb, seconds, scale, seed=3, late=0.0, players=3):
    """Tù và / kèn đồng trầm: thổi càng mạnh càng sáng. Stereo."""
    n = int(seconds * SR)
    out = np.zeros((n, 2))
    for v in range(players):
        rng = rng_of(seed * 100 + v)
        pitch, vibs, spans = contour(events, spb, seconds, scale, rng, 0.06, 0.08, 4.8, 0.16, late + abs(rng.normal(0, 0.008)))
        press = np.zeros(len(pitch))
        for i, (a, b, midi, flag, joined, sec) in enumerate(spans):
            t = np.arange(b - a) / CR
            level = (1.12 if "!" in flag else 0.6 if "p" in flag else 0.86) * (1 + 0.04 * rng.normal())
            env = level * ((1 - np.exp(-t / 0.055)) if not joined else (1 - 0.35 * np.exp(-t / 0.05)))
            env *= 0.88 + 0.2 * np.sin(np.pi * np.clip(t / max(sec, 0.01), 0, 1))
            nxt = spans[i + 1] if i + 1 < len(spans) else None
            if nxt is None or not nxt[4]:
                env *= np.clip((b - a) / CR - t, 0, 0.12) / 0.12
            press[a:b] = env
        press = np.convolve(press, np.hanning(13) / np.hanning(13).sum(), "same")
        p = np.maximum(0, to_audio_rate(press, n)) * (1 + 0.05 * smooth_noise(n, 6, rng))
        f0 = hz(to_audio_rate(pitch, n) + to_audio_rate(vibs, n) + 0.04 * smooth_noise(n, 3, rng) + rng.normal(0, 0.035))
        phase = 2 * np.pi * np.cumsum(f0) / SR
        y = np.zeros(n)
        for k in range(1, 19):
            peak = 1.0 / (1 + (k * f0 / 900) ** 1.1)
            y += peak * np.clip(p, 0, 1.3) ** (1 + 0.24 * k) * np.clip((14000 - k * f0) / 3000, 0, 1) * np.sin(k * phase + 0.4 * k)
        y += bp(noise(n, rng), 400, 2500) * p * 0.012
        pan = (v / max(1, players - 1) - 0.5) * 0.9
        a = (pan + 1) * np.pi / 4
        out[:, 0] += y * np.cos(a)
        out[:, 1] += y * np.sin(a)
    return hp(out, 70) * (0.6 / players)


def drop_sound(rng, f=1100, vel=0.8):
    """Giọt nước: bong bóng khí kêu, cao độ vút lên."""
    n = int(0.35 * SR)
    t = np.arange(n) / SR
    rise = f * (1 + 0.55 * (1 - np.exp(-t / 0.05)) + 0.8 * t)
    y = np.sin(2 * np.pi * np.cumsum(rise) / SR) * np.exp(-t / 0.045) * np.minimum(1, t / 0.002)
    y += 0.25 * bp(noise(n, rng), 2500, 7000) * np.exp(-t / 0.004)
    return fade(y * vel, 0.0005, 0.03) * 0.5


def nhi(events, spb, seconds, scale, seed=4, late=0.0):
    """Đàn nhị: hai dây tơ, vĩ kéo giữa hai dây, mặt da trăn làm tiếng mũi, nhiều luyến vuốt. Mô hình: dây kéo vĩ (răng cưa mềm,
    dập bồi âm trên 1,5 kHz theo formant của hộp da), ma sát vĩ có nhiễu, áp lực vĩ phồng xẹp theo từng nốt."""
    rng = rng_of(seed)
    pitch, vibs, spans = contour(events, spb, seconds, scale, rng, 0.11, 0.3, 5.9, 0.55, late)
    m = len(pitch)
    press = np.zeros(m)
    for i, (a, b, midi, flag, joined, sec) in enumerate(spans):
        t = np.arange(b - a) / CR
        level = (1.16 if "!" in flag else 0.6 if "p" in flag else 0.9) * (1 + 0.06 * rng.normal())
        env = level * (1 - np.exp(-t / (0.02 if joined else 0.06)))
        env = env * (0.88 + 0.18 * np.sin(np.pi * np.clip(t / max(sec, 0.01), 0, 1) ** 0.9))  # vĩ đẩy rồi kéo: phồng giữa nốt
        nxt = spans[i + 1] if i + 1 < len(spans) else None
        if nxt is None or not nxt[4]:
            env = env * np.clip((b - a) / CR - t, 0, 0.1) / 0.1
        press[a:b] = env
    press = np.convolve(press, np.hanning(9) / np.hanning(9).sum(), "same")
    n = int(seconds * SR)
    p = np.maximum(0, to_audio_rate(press, n)) * (1 + 0.05 * smooth_noise(n, 6, rng))
    midi_a = to_audio_rate(pitch, n) + to_audio_rate(vibs, n) + 0.05 * smooth_noise(n, 4.5, rng)
    f0 = hz(midi_a)
    phase = 2 * np.pi * np.cumsum(f0) / SR
    slip = 1 + 0.06 * smooth_noise(n, 31, rng)  # ma sát vĩ dính-trượt
    out = np.zeros(n)
    for k in range(1, 28):
        fk = k * f0
        formant = 1 + 2.4 * np.exp(-(((fk - 1650) / 650) ** 2)) + 1.2 * np.exp(-(((fk - 2900) / 900) ** 2))  # hộp da: giọng mũi
        amp = formant / k**1.05 * np.clip((15000 - fk) / 3000, 0, 1) * np.clip(p, 0, 1.3) ** (1 + 0.16 * k)
        out += amp * np.sin(k * phase + 0.5 * k * k * 0.07)
    out = out * slip
    grit = bp(noise(n, rng), 1800, 7000) * p * 0.018 * (1 + 0.5 * smooth_noise(n, 20, rng))
    out = out + grit
    out = out + 0.3 * bp(out, 900, 2300)
    return hp(lp(out, 7600, 1), 190) * 0.5


def cong(f, rng, vel=0.8, seconds=4.5):
    """Cồng Tây Nguyên: núm giữa nhô lên nên tiếng sáng và gọn hơn chiêng, ngân vừa."""
    return gong(f, rng, vel, seconds, 1.5, 0.05) * 1.1


def tre(rng, vel=0.8, f=780):
    """Gõ ống tre: thân rỗng cộng hưởng, nghe 'cộc' ấm."""
    n = int(0.45 * SR)
    t = np.arange(n) / SR
    y = sum(a * np.sin(2 * np.pi * f * r * (1 + 0.004 * rng.normal()) * t + rng.random() * 6) * np.exp(-t / d) for r, a, d in [(1, 1, 0.07), (2.4, 0.5, 0.035), (4.1, 0.25, 0.018), (6.2, 0.12, 0.01)])
    y += 0.8 * bp(noise(n, rng), 900, 4800) * np.exp(-t / 0.004)
    return fade(y * vel, 0.0003, 0.06) * 0.5


def go(rng, vel=0.8, f=330):
    """Gõ mõ gỗ: trầm hơn tre, tắt nhanh."""
    n = int(0.3 * SR)
    t = np.arange(n) / SR
    y = sum(a * np.sin(2 * np.pi * f * r * t + rng.random() * 6) * np.exp(-t / d) for r, a, d in [(1, 1, 0.05), (1.9, 0.6, 0.03), (3.3, 0.3, 0.015)])
    y += 0.6 * bp(noise(n, rng), 400, 3000) * np.exp(-t / 0.005)
    return fade(y * vel, 0.0003, 0.05) * 0.55
