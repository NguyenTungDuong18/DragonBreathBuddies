"""Ảnh phổ TRƯỚC (file cũ ở thư mục 07-am-thanh) và SAU (bản mới) cùng bố cục để so sánh. python anh_pho.py <thư mục ảnh>"""
import sys
from pathlib import Path
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
from scipy.signal import spectrogram
from dsp import SR, read_audio, lufs, true_peak_db
from nhac_chung import OUT

OLD = Path(r"C:\Users\Admin\source\DragonBreathBuddies\07-am-thanh")


def draw(path, title, items):
    fig, axes = plt.subplots(len(items), 2, figsize=(18, 2.8 * len(items)), squeeze=False, gridspec_kw={"width_ratios": [1, 2]})
    for (a, b), (name, x) in zip(axes, items):
        m = x.mean(axis=1)
        t = np.arange(len(m)) / SR
        step = max(1, len(m) // 6000)
        a.plot(t[::step], m[::step], lw=0.4, color="#1E9C94")
        a.set_title(f"{name} | {len(m) / SR:.1f} s | {lufs(x):.1f} LUFS | {true_peak_db(x):.1f} dBTP", fontsize=9)
        a.set_ylim(-1, 1)
        f, tt, s = spectrogram(m, SR, nperseg=4096, noverlap=2048 if len(m) > SR * 20 else 3500)
        keep = (f > 40) & (f < 12000)
        b.pcolormesh(tt, f[keep], 10 * np.log10(s[keep] + 1e-11), vmin=-100, vmax=-35, cmap="magma", shading="auto", rasterized=True)
        b.set_yscale("log")
    fig.suptitle(title)
    plt.tight_layout()
    plt.savefig(path, dpi=70)
    plt.close(fig)


def stems(prefix):
    return sum(read_audio(OUT / f"{prefix}-{s}.ogg") for s in ("nen", "giai-dieu", "trong"))


if __name__ == "__main__":
    dest = Path(sys.argv[1])
    dest.mkdir(parents=True, exist_ok=True)
    draw(dest / "truoc-nhac.png", "TRUOC: nhac cu (mot file moi bai)", [
        ("Bay (nhac-vinh-rong-ha)", read_audio(OLD / "nhac-vinh-rong-ha.ogg")), ("Flight (nhac-cuoi-may)", read_audio(OLD / "nhac-cuoi-may.ogg")),
        ("Plaza (nhac-quang-truong)", read_audio(OLD / "nhac-quang-truong.ogg")), ("Cave (nhac-dong-ngoc)", read_audio(OLD / "nhac-dong-ngoc.ogg"))])
    draw(dest / "sau-nhac.png", "SAU: nhac moi (tong ba lop Nen + GiaiDieu + Trong)", [
        ("Bay", stems("nhac-bay")), ("Flight", stems("nhac-cuoi-may")), ("Plaza", stems("nhac-quang-truong")),
        ("Cave", read_audio(OUT / "nhac-dong-ngoc.ogg")), ("Night", read_audio(OUT / "nhac-dem-em.ogg")), ("Hatch", read_audio(OUT / "nhac-trung-no.ogg"))])
    # Tiếng động: cùng tên, bản cũ so với bản mới
    import soundfile as sf
    pairs = [("AdultRoar1", "AdultRoar1"), ("BreathLoopFire", "BreathLoopFire"), ("CrystalBreak", "CrystalBreak1"), ("StingLevelUp", "StingLevelUp"), ("AdultLand", "AdultLand1"), ("UiClick", "UiClick1")]
    def tone(path):
        x = read_audio(path) if not str(path).endswith(".wav") else sf.read(str(path), dtype="float64", always_2d=True)[0]
        return np.repeat(x, 2, axis=1) if x.shape[1] == 1 else x
    draw(dest / "truoc-tieng.png", "TRUOC: tieng dong cu", [(o, tone(OLD / "tung-tieng" / f"{o}.ogg")) for o, _ in pairs])
    draw(dest / "sau-tieng.png", "SAU: tieng dong moi (ban goc truoc khi nen)", [(n, tone(OUT / "tmp" / f"{n}.wav")) for _, n in pairs])
