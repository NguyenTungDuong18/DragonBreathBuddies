"""Đo từng file đã xuất: độ to, đỉnh thật, DC, chỗ nối vòng lặp, cân bằng dải tần, ảnh phổ."""
import re
import subprocess
import sys
from pathlib import Path
import numpy as np
from dsp import SR, lufs, read_audio

BANDS = [(30, 60), (60, 125), (125, 250), (250, 500), (500, 1000), (1000, 2000), (2000, 4000), (4000, 8000), (8000, 16000)]


def true_peak(path):
    log = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", path, "-af", "ebur128=peak=true", "-f", "null", "-"], capture_output=True, text=True).stderr
    tail = log[log.rfind("Summary") :]
    return float(re.search(r"I:\s+(-?[\d.]+) LUFS", tail)[1]), float(re.search(r"LRA:\s+(-?[\d.]+)", tail)[1]), float(re.search(r"Peak:\s+(-?[\d.inf]+)", tail)[1])


def seam(x):
    """Chỗ nối so với mọi chỗ khác trong bài: bước nhảy mẫu và chênh phổ hai bên."""
    m = x.mean(axis=1)
    jump = abs(m[0] - m[-1])
    typical = np.percentile(np.abs(np.diff(m)), 99)
    w = 2048
    ring = np.concatenate([m[-4 * w :], m[: 4 * w]])
    second = np.abs(np.diff(ring, 2))
    centre = second[4 * w - 40 : 4 * w + 40].max()
    around = np.percentile(second, 99.5)
    return jump, typical, centre / max(around, 1e-9)


def bands(x):
    m = x.mean(axis=1)
    spec = np.abs(np.fft.rfft(m)) ** 2
    fr = np.fft.rfftfreq(len(m), 1 / SR)
    e = np.array([spec[(fr >= a) & (fr < b)].sum() for a, b in BANDS])
    return 10 * np.log10(e / e.sum() + 1e-12)


def main(paths, plot):
    print("file | dài | LUFS | LRA | đỉnh thật | DC | nối: nhảy/thường, gai | dải 30-60..8-16k")
    for path in paths:
        x = read_audio(str(path))
        i, lra, tp = true_peak(str(path))
        j, t, c = seam(x)
        print(f"{Path(path).name} | {len(x) / SR:.3f} | {i:.1f} | {lra:.1f} | {tp:.1f} | {abs(x.mean()):.5f} | {j:.4f}/{t:.4f}, {c:.2f} | " + " ".join(f"{b:.0f}" for b in bands(x)))
    if plot:
        import matplotlib
        matplotlib.use("Agg")
        import matplotlib.pyplot as plt
        from scipy.signal import spectrogram
        fig, axes = plt.subplots(len(paths), 2, figsize=(18, 3.2 * len(paths)), squeeze=False, width_ratios=[1, 2])
        for (a, b), path in zip(axes, paths):
            x = read_audio(str(path))
            m = x.mean(axis=1)
            t = np.arange(len(m)) / SR
            step = max(1, len(m) // 6000)
            a.plot(t[::step], m[::step], lw=0.4, color="#1E9C94")
            a.set_title(Path(path).name, fontsize=9)
            a.set_ylim(-1, 1)
            f, tt, s = spectrogram(m, SR, nperseg=4096, noverlap=2048 if len(m) > SR * 20 else 3500)
            keep = (f > 40) & (f < 12000)
            b.pcolormesh(tt, f[keep], 10 * np.log10(s[keep] + 1e-11), vmin=-100, vmax=-35, cmap="magma", shading="auto", rasterized=True)
            b.set_yscale("log")
        plt.tight_layout()
        plt.savefig(plot, dpi=70)


if __name__ == "__main__":
    args = sys.argv[1:]
    plot = None
    if "--hinh" in args:
        k = args.index("--hinh")
        plot = args[k + 1]
        del args[k : k + 2]
    main(args or sorted(Path("out").glob("*.ogg")), plot)
