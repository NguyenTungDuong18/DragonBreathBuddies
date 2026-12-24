"""Hộp đồ nghề âm thanh: bus, vang, nén, đo độ to, ghi OGG. Không dùng mẫu âm của ai cả."""
import numpy as np
from numba import njit
from scipy.signal import butter, fftconvolve, lfilter, sosfilt, sosfiltfilt

SR = 44100


def rng_of(seed):
    return np.random.default_rng(seed)


def hz(midi):
    return 440.0 * 2.0 ** ((np.asarray(midi, dtype=np.float64) - 69.0) / 12.0)


def db(x):
    return 10.0 ** (x / 20.0)


def bp(x, lo, hi, order=2):
    return sosfilt(butter(order, [lo, min(hi, SR * 0.49)], "band", fs=SR, output="sos"), x)


def hp(x, f, order=2):
    return sosfilt(butter(order, f, "high", fs=SR, output="sos"), x, axis=0)


def lp(x, f, order=2):
    return sosfilt(butter(order, min(f, SR * 0.49), "low", fs=SR, output="sos"), x, axis=0)


def shelf(x, f, gain_db, high=True):
    """Kệ tần: cộng thêm phần trên hoặc dưới tần số f."""
    side = hp(x, f, 1) if high else lp(x, f, 1)
    return x + side * (db(gain_db) - 1.0)


def noise(n, rng):
    return rng.standard_normal(n)


def smooth_noise(n, rate_hz, rng):
    """Dao động ngẫu nhiên chậm, biên độ khoảng 1: làm tiếng đàn 'có người chơi'."""
    count = max(4, int(n / SR * rate_hz) + 4)
    pts = rng.standard_normal(count)
    pos = np.linspace(0, count - 1.001, n)
    i = pos.astype(int)
    f = pos - i
    f = f * f * (3 - 2 * f)
    return pts[i] * (1 - f) + pts[np.minimum(i + 1, count - 1)] * f


def adsr_exp(n, attack, tau):
    t = np.arange(n) / SR
    return np.minimum(1.0, t / max(attack, 1e-5)) * np.exp(-t / tau)


def fade(x, a=0.002, b=0.01):
    x = x.copy()
    na, nb = max(1, int(a * SR)), max(1, int(b * SR))
    ramp_a, ramp_b = np.linspace(0, 1, na), np.linspace(1, 0, nb)
    if x.ndim == 2:
        ramp_a, ramp_b = ramp_a[:, None], ramp_b[:, None]
    x[:na] *= ramp_a
    x[-nb:] *= ramp_b
    return x


def norm(x, peak=1.0):
    m = np.max(np.abs(x))
    return x if m < 1e-9 else x * (peak / m)


@njit(cache=True, fastmath=True)
def var_lowpass(x, cutoff, sr):
    """Lọc thông thấp 2 tầng (SVF) có tần số cắt đổi theo thời gian."""
    n = len(x)
    y = np.empty(n)
    a = b = c = d = 0.0
    for i in range(n):
        g = min(0.98, 1.0 - np.exp(-2 * np.pi * cutoff[i] / sr))
        a += g * (x[i] - a)
        b += g * (a - b)
        c += g * (b - c)
        d += g * (c - d)
        y[i] = d + 0.6 * (b - d)
    return y


@njit(cache=True, fastmath=True)
def resonator(x, freq, q, sr):
    """Bộ cộng hưởng băng thông có tần số và Q đổi theo thời gian (dạng Chamberlin/TPT)."""
    n = len(x)
    y = np.empty(n)
    s1 = s2 = 0.0
    for i in range(n):
        g = np.tan(np.pi * min(freq[i], sr * 0.45) / sr)
        k = 1.0 / q[i]
        h = 1.0 / (1.0 + g * (g + k))
        v1 = h * (s1 + g * (x[i] - s2))
        v2 = s2 + g * v1
        s1 = 2 * v1 - s1
        s2 = 2 * v2 - s2
        y[i] = v1 * k
    return y


def reverb_ir(seconds, seed, predelay=0.018, bright=0.55, early=0.5, size=1.0):
    """Đáp ứng xung căn phòng: phản xạ sớm + đuôi nhiễu tắt dần, tiếng cao tắt trước. Trái phải khác nhau."""
    rng = rng_of(seed)
    n = int(SR * (seconds * 1.25 + predelay))
    t = np.arange(n) / SR
    out = np.zeros((n, 2))
    bands = [(60, 250, 1.15), (250, 900, 1.0), (900, 2800, 0.78), (2800, 7000, 0.5 * (0.5 + bright)), (7000, 15000, 0.3 * (0.4 + bright))]
    gains = [0.8, 1.0, 0.9, 0.75 * (0.4 + bright), 0.5 * bright]
    pre = int(predelay * SR)
    for ch in range(2):
        for (lo, hi, k), g in zip(bands, gains):
            tail = bp(noise(n, rng), lo, hi) * np.exp(-6.91 * t / (seconds * k))
            tail *= 1 - np.exp(-t / (0.012 * size))
            out[pre:, ch] += g * tail[: n - pre]
        for _ in range(14):
            at = int((0.004 + 0.075 * size * rng.random() ** 1.3) * SR) + pre // 2
            if at < n:
                out[at, ch] += early * rng.choice([-1, 1]) * 6.0 * np.exp(-at / SR / (0.05 * size))
    # Phản xạ sớm có nhiều tiếng cao quá thì nghe như lon thiếc
    out = lp(out, 9000 + 5000 * bright, 1)
    # Chuẩn hóa theo dải nhạc hay nằm (300-3000 Hz), để tỉ lệ vang ghi trong bài đúng như tai nghe
    spec = np.abs(np.fft.rfft(out, axis=0)) ** 2
    fr = np.fft.rfftfreq(n, 1 / SR)
    return out / np.sqrt(np.mean(spec[(fr > 300) & (fr < 3000)]))


class Bus:
    """Một nhạc cụ hoặc nhóm nhạc cụ, stereo, có phần đuôi được cuộn vòng về đầu bài."""

    def __init__(self, seconds, tail=9.0):
        self.n = int(round(seconds * SR))
        self.buf = np.zeros((self.n + int(tail * SR), 2))

    def add(self, x, at, gain=1.0, pan=0.0):
        start = int(round(at * SR))
        if start < 0:  # nốt đến sớm một chút ở đầu bài thì nằm ở cuối vòng
            start += self.n
        if x.ndim == 1:
            a = (np.clip(pan, -1, 1) + 1) * np.pi / 4
            x = np.stack([x * np.cos(a), x * np.sin(a)], axis=1) * 1.414
        m = min(len(x), len(self.buf) - start)
        if m > 0:
            self.buf[start : start + m] += x[:m] * gain

    def wrapped(self):
        out = self.buf[: self.n].copy()
        rest = self.buf[self.n :]
        while len(rest):
            m = min(self.n, len(rest))
            out[:m] += rest[:m]
            rest = rest[m:]
        return out


def circ(fn, x, warm=2.0):
    """Chạy bộ lọc nhân quả trên vòng lặp: mồi bằng đoạn cuối để chỗ nối liền mạch."""
    w = min(len(x), int(warm * SR))
    return fn(np.concatenate([x[-w:], x]))[w:]


def circ_convolve(x, ir):
    n = len(x)
    out = np.empty_like(x)
    m = len(ir)
    pad = np.concatenate([x[-min(m, n) :], x]) if m <= n else np.concatenate([x] * (m // n + 2))
    for ch in range(2):
        out[:, ch] = fftconvolve(pad[:, ch], ir[:, ch])[len(pad) - n : len(pad)]
    return out


def _k_weight(x):
    x = lfilter([1.53512485958697, -2.69169618940638, 1.19839281085285], [1, -1.69065929318241, 0.73248077421585], x, axis=0)
    return lfilter([1, -2, 1], [1, -1.99004745483398, 0.99007225036621], x, axis=0)


def lufs(x):
    """Độ to tích hợp theo BS.1770 (có cổng). Hệ số chuẩn cho 48 kHz, ở 44,1 kHz lệch dưới 0,1 dB."""
    if x.ndim == 1:
        x = x[:, None]
    y = _k_weight(x)
    win, hop = int(0.4 * SR), int(0.1 * SR)
    if len(y) < win:
        y = np.pad(y, ((0, win - len(y)), (0, 0)))
    c = np.concatenate([np.zeros((1, y.shape[1])), np.cumsum(y**2, axis=0)])
    starts = np.arange(0, len(y) - win + 1, hop)
    p = np.sum((c[starts + win] - c[starts]) / win, axis=1) + 1e-12
    loud = -0.691 + 10 * np.log10(p)
    gate = loud > -70
    if not gate.any():
        return -99.0
    rel = -0.691 + 10 * np.log10(np.mean(p[gate])) - 10
    gate &= loud > rel
    return float(-0.691 + 10 * np.log10(np.mean(p[gate])))


@njit(cache=True)
def _gain_env(level, thresh, ratio, att, rel):
    n = len(level)
    out = np.empty(n)
    e = 0.0
    for i in range(n):
        over = max(0.0, level[i] - thresh) * (1 - 1 / ratio)
        e += (att if over > e else rel) * (over - e)
        out[i] = e
    return out


def compress_gain(x, thresh_db=-20, ratio=2.0, attack=0.02, release=0.18):
    """Đường hệ số nén (1 chiều) để áp chung cho mọi lớp: các lớp cộng lại vẫn đúng bản trộn."""
    mono = np.sqrt(np.mean(x**2, axis=1) if x.ndim == 2 else x**2)
    level = 20 * np.log10(np.sqrt(lfilter([0.002], [1, -0.998], mono**2)) + 1e-7)
    red = _gain_env(level, thresh_db, ratio, 1 - np.exp(-1 / (attack * SR)), 1 - np.exp(-1 / (release * SR)))
    return db(-red)


def compress(x, thresh_db=-20, ratio=2.0, attack=0.02, release=0.18):
    """Nén nhẹ để dính các nhạc cụ vào nhau."""
    g = compress_gain(x, thresh_db, ratio, attack, release)
    return x * (g[:, None] if x.ndim == 2 else g)


def limit_gain(x, ceiling_db=-1.6, look=0.004, release=0.09):
    """Hệ số chặn đỉnh có nhìn trước, đo trên bản tăng mẫu 4 lần để không vượt đỉnh thật."""
    from scipy.signal import resample_poly
    from scipy.ndimage import minimum_filter1d, uniform_filter1d
    c = db(ceiling_db)
    up = np.abs(resample_poly(x, 4, 1, axis=0))
    pk = up.max(axis=1) if x.ndim == 2 else up
    pk = pk[: len(x) * 4].reshape(-1, 4).max(axis=1)
    need = np.minimum(1.0, c / np.maximum(pk, 1e-9))
    w = int(look * SR)
    need = minimum_filter1d(need, 2 * w + 1)
    r = np.exp(-1 / (release * SR))
    need = _release(need, r)
    return uniform_filter1d(need, w)


def limit(x, ceiling_db=-1.6, look=0.004, release=0.09):
    need = limit_gain(x, ceiling_db, look, release)
    return x * (need[:, None] if x.ndim == 2 else need)


@njit(cache=True)
def _release(g, r):
    out = np.empty(len(g))
    e = 1.0
    for i in range(len(g)):
        e = min(g[i], 1 - (1 - e) * r)
        out[i] = e
    return out


def write_ogg(path, x, kbps=128, title=""):
    """Ghi OGG Vorbis (hoặc MP3 nếu đuôi .mp3) bằng soundfile; không cần ffmpeg. kbps chỉ gần đúng: Vorbis dùng chất lượng VBR."""
    import soundfile as sf
    x = np.clip(np.asarray(x, dtype=np.float64), -1, 1)
    p = str(path)
    ch = 1 if x.ndim == 1 else x.shape[1]
    if p.endswith(".mp3"):
        fmt, sub, level = "MP3", "MPEG_LAYER_III", 0.2
    else:
        fmt, sub, level = "OGG", "VORBIS", min(0.9, max(0.05, 1.1 - kbps / 200.0))
    # Ghi từng khối nhỏ: ghi một lần cả bài làm libsndfile bản Windows tràn ngăn xếp (đã gặp, chết im lặng)
    with sf.SoundFile(p, "w", SR, ch, format=fmt, subtype=sub, compression_level=level) as f:
        for i in range(0, len(x), 8192):
            f.write(x[i : i + 8192])


def read_audio(path):
    """Đọc ra mảng (mẫu, kênh) float64 ở SR."""
    import soundfile as sf
    x, sr = sf.read(str(path), dtype="float64", always_2d=True)
    if sr != SR:
        from scipy.signal import resample_poly
        from math import gcd
        g = gcd(SR, sr)
        x = resample_poly(x, SR // g, sr // g, axis=0)
    return x


def true_peak_db(x):
    """Đỉnh thật (dBTP) đo trên bản tăng mẫu 4 lần."""
    from scipy.signal import resample_poly
    up = resample_poly(x, 4, 1, axis=0)
    return float(20 * np.log10(np.max(np.abs(up)) + 1e-12))
