"""Đo bằng số các tiếng chiến đấu ở out/tmp (bản gốc trước khi gói): đỉnh, DC, độ to theo nhóm, đầu va của tiếng trúng đòn, mốc Hợp Hơi.
python kiem_tra_chien.py [--anh]   Thoát mã 1 nếu có mục không đạt. Ghi out/bao-cao-chien.txt"""
import sys
import numpy as np
import soundfile as sf
from dsp import SR, true_peak_db, _k_weight
from chien_dau import CHIEN, GROUPS
from nhac_chung import OUT

TMP = OUT / "tmp"
LINES, FAILS = [], []


def say(s=""):
    print(s)
    LINES.append(s)


def check(ok, name, detail=""):
    say(f"  {'ĐẠT ' if ok else 'LỖI '} {name} {detail}")
    if not ok:
        FAILS.append(name)


def short_lufs(x, win=0.4):
    w = int(win * SR)
    y = _k_weight(np.pad(x, (0, w))[:, None])[:, 0]
    c = np.cumsum(y ** 2)
    return -0.691 + 10 * np.log10(np.max((c[w:] - c[:-w]) / w) + 1e-12)


def attack_ms(x):
    """Từ lúc vượt 10% đỉnh tới lúc chạm 90% đỉnh, theo bao (cửa sổ 0,5 ms)."""
    a = np.abs(x)
    k = int(0.0005 * SR)
    env = np.maximum.reduceat(a, np.arange(0, len(a), k))
    pk = env.max()
    i0 = int(np.argmax(env >= 0.1 * pk))
    i1 = int(np.argmax(env >= 0.9 * pk))
    return i1 * 0.5, i0 * 0.5


def centroid(x):
    sp = np.abs(np.fft.rfft(x * np.hanning(len(x))))
    f = np.fft.rfftfreq(len(x), 1 / SR)
    return float((sp * f).sum() / (sp.sum() + 1e-9))


def music():
    """Nhạc mới: các lớp bằng nhau từng mẫu, độ to quanh -18 LUFS, đỉnh thật, DC, chỗ nối vòng lặp (dùng hàm đo của kiem_tra.py)."""
    from kiem_tra import seam
    from dsp import lufs, read_audio
    say("== NHẠC MỚI (đọc lại từ file đã nén) ==")
    sets = {"Rừng tre": ["nhac-rung-tre-nen.ogg", "nhac-rung-tre-giai-dieu.ogg", "nhac-rung-tre-trong.ogg"], "Mộc Tinh 1": ["nhac-moc-tinh-1.ogg"], "Mộc Tinh 2": ["nhac-moc-tinh-2.ogg"]}
    for name, files in sets.items():
        if not all((OUT / f).exists() for f in files):
            continue
        audio = [read_audio(OUT / f) for f in files]
        frames = {sf.info(str(OUT / f)).frames for f in files}
        check(len(frames) == 1, f"{name}: các lớp bằng nhau từng mẫu", str(frames))
        total = sum(audio)
        i, tp, dc = lufs(total), true_peak_db(total), float(np.abs(total.mean(axis=0)).max())
        j, t, c = seam(total)
        say(f"  {name:11s} dài {len(total) / SR:7.3f}s | {i:6.2f} LUFS | đỉnh thật {tp:5.2f} | DC {dc:.5f} | nối: nhảy {j:.4f} thường {t:.4f} gai {c:.2f}")
        check(-19.5 <= i <= -16.5, f"{name}: độ to quanh -18 LUFS", f"{i:.2f}")
        check(tp <= -1.0 and dc < 0.002, f"{name}: đỉnh thật <= -1 dBTP, không DC", f"{tp:.2f} {dc:.5f}")
        check(j <= 3 * t and c < 3.0, f"{name}: lặp liền không lách tách")
        if len(audio) > 1:
            say("              lớp: " + ", ".join(f"{f.split('-')[-1][:-4]} {lufs(a):.1f}" for f, a in zip(files, audio)))


def main():
    music()
    rows = {}
    for name, (_, group) in sorted(CHIEN.items()):
        p = TMP / f"{name}.wav"
        if not p.exists():
            continue
        x = sf.read(str(p), dtype="float64")[0]
        rows[name] = (group, x)
    say(f"== TIẾNG CHIẾN ĐẤU: {len(rows)} tiếng ==")
    bad = [n for n, (g, x) in rows.items() if true_peak_db(x[:, None]) > -1.0 or abs(x.mean()) > 0.002 or not np.isfinite(x).all() or (np.abs(x) >= 0.999).any()]
    check(not bad, "đỉnh thật dưới -1 dBTP, không DC, không vỡ", ", ".join(bad))
    say("  nhóm | số | độ to ngắn hạn (LUFS) thấp..cao | lệch")
    for g in GROUPS:
        vals = [short_lufs(x, 0.1 if g in ('hitL', 'hitH') else 0.4) for n, (gg, x) in rows.items() if gg == g]
        if not vals:
            continue
        spread = max(vals) - min(vals)
        say(f"  {g:11s} {len(vals):3d}  {min(vals):6.2f} .. {max(vals):6.2f}  lệch {spread:4.2f} dB")
        check(spread < 3.0, f"nhóm {g}: lệch độ to dưới 3 dB", f"{spread:.2f}")
    hits = {n: x for n, (g, x) in rows.items() if g in ("hitL", "hitH")}
    worst = {n: attack_ms(x)[0] for n, x in hits.items()}
    slow = [f"{n} {v:.1f}ms" for n, v in worst.items() if v >= 10]
    check(not slow, "tiếng trúng đòn: đầu va (lên 90% đỉnh) dưới 10 ms", ", ".join(slow) + f" | chậm nhất {max(worst.values()):.1f} ms")
    say("  tên | dài | độ to | đỉnh | đầu va ms | trọng tâm phổ Hz")
    for n, (g, x) in rows.items():
        say(f"  {n:22s} {len(x) / SR:5.2f}s {short_lufs(x):6.2f} {true_peak_db(x[:, None]):6.2f} {attack_ms(x)[0]:5.1f} {centroid(x):6.0f}")
    f = rows.get("FusionScene")
    if f is not None:
        x = f[1]
        e = lambda a, b: 20 * np.log10(np.sqrt(np.mean(x[int(a * SR):int(b * SR)] ** 2)) + 1e-9)
        peak = max(e(0.0, 0.2), e(1.6, 1.8))
        say(f"== Hợp Hơi ==\n  dài {len(x) / SR:.3f}s | 0,0-0,2 {e(0.0, 0.2):.1f} | 0,2-0,9 {e(0.2, 0.9):.1f} | 0,9-1,5 {e(0.9, 1.45):.1f} | 1,50-1,58 {e(1.5, 1.58):.1f} | 1,6-1,8 {e(1.6, 1.8):.1f} | 2,0-3,0 {e(2.0, 3.0):.1f} | 3,0-3,2 {e(3.0, 3.19):.1f} dBFS")
        check(abs(len(x) / SR - 3.2) < 0.01, "FusionScene dài đúng 3,2 giây")
        check(e(1.5, 1.58) < e(0.9, 1.45) - 18, "mốc 1,5: lặng nửa nhịp trước khi nổ")
        check(e(1.6, 1.8) > e(0.9, 1.45) + 3, "mốc 1,6: chiêu nổ lớn hơn đoạn dẫn")
        check(e(3.0, 3.19) < e(2.0, 3.0) - 6, "3,0-3,2: ngân tắt")
        on = int(np.argmax(np.abs(x[int(1.55 * SR):]) > 0.1 * np.abs(x).max())) / SR + 1.55
        check(abs(on - 1.6) < 0.03, "nổ bắt đầu ở 1,6 s", f"{on:.3f}")
    (OUT / "bao-cao-chien.txt").write_text("\n".join(LINES), encoding="utf-8", newline="\n")
    if "--anh" in sys.argv:
        anh(rows)
    if FAILS:
        sys.exit(1)


def anh(rows):
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    names = [a for a in sys.argv if a not in ("--anh",) and a in rows] or sorted(rows)[:12]
    fig, ax = plt.subplots(len(names), 2, figsize=(11, 1.6 * len(names)))
    ax = np.atleast_2d(ax)
    for i, n in enumerate(names):
        x = rows[n][1]
        t = np.arange(len(x)) / SR
        ax[i, 0].plot(t, x, lw=0.4)
        ax[i, 0].set_ylabel(n, rotation=0, ha="right", fontsize=7)
        ax[i, 0].set_ylim(-1, 1)
        ax[i, 1].specgram(x, NFFT=1024, Fs=SR, noverlap=768, cmap="magma", vmin=-110)
        ax[i, 1].set_ylim(0, 12000)
    fig.tight_layout()
    fig.savefig(str(OUT / "anh-chien.png"), dpi=70)


if __name__ == "__main__":
    main()
