"""Kiểm bằng SỐ mọi thứ sẽ tải lên (không có tai người): độ dài các lớp nhạc bằng nhau từng mẫu, LUFS, đỉnh thật, DC, chỗ nối vòng lặp,
cân bằng dải tần, độ đều giữa các tiếng động, giới hạn của Roblox. Ghi out/bao-cao-kiem-tra.txt. Thoát mã 1 nếu có mục không đạt.
python kiem_tra.py [--hinh anh.png]"""
import json
import sys
from pathlib import Path
import numpy as np
import soundfile as sf
from dsp import SR, lufs, read_audio, true_peak_db, _k_weight
from nhac_chung import OUT

BANDS = [(30, 60), (60, 125), (125, 250), (250, 500), (500, 1000), (1000, 2000), (2000, 4000), (4000, 8000), (8000, 16000)]
LINES, FAILS = [], []


def say(text=""):
    print(text)
    LINES.append(text)


def check(ok, name, detail=""):
    say(f"  {'ĐẠT ' if ok else 'LỖI '} {name} {detail}")
    if not ok:
        FAILS.append(name)


def seam(x):
    """Chỗ nối so với mọi chỗ khác: bước nhảy mẫu / bước nhảy thường, và gai đạo hàm bậc hai tại chỗ nối / mức 99,5%."""
    m = x.mean(axis=1) if x.ndim == 2 else x
    jump = abs(m[0] - m[-1])
    typical = np.percentile(np.abs(np.diff(m)), 99)
    w = 2048
    ring = np.concatenate([m[-4 * w :], m[: 4 * w]])
    second = np.abs(np.diff(ring, 2))
    centre = second[4 * w - 40 : 4 * w + 40].max()
    around = np.percentile(second, 99.5)
    return jump, typical, centre / max(around, 1e-9)


def bands(x):
    m = x.mean(axis=1) if x.ndim == 2 else x
    spec = np.abs(np.fft.rfft(m)) ** 2
    fr = np.fft.rfftfreq(len(m), 1 / SR)
    e = np.array([spec[(fr >= a) & (fr < b)].sum() for a, b in BANDS])
    return 10 * np.log10(e / e.sum() + 1e-12)


def short_term_max(x):
    """LUFS cửa sổ 400 ms to nhất (như cách cân độ to cho tiếng ngắn)."""
    m = x if x.ndim == 2 else x[:, None]
    y = _k_weight(np.pad(m, ((0, int(0.4 * SR)), (0, 0))))
    p = np.sum(y**2, axis=1)
    c = np.concatenate([[0], np.cumsum(p)])
    w = int(0.4 * SR)
    win = (c[w:] - c[:-w]) / w
    return -0.691 + 10 * np.log10(win.max() + 1e-12)


def music(items):
    say("== NHẠC (đọc lại từ file đã nén) ==")
    sets = {}
    for it in items:
        k = it["key"]
        if k.startswith("Music"):
            for fam in ("Bay", "Flight", "Plaza"):
                if k.startswith("Music" + fam):
                    sets.setdefault(fam, {})[k[len("Music" + fam):]] = it["file"]
                    break
            else:
                sets.setdefault(k[5:], {})[""] = it["file"]
    lengths = {}
    for fam, stems in sets.items():
        audio = {s: read_audio(OUT / f) for s, f in stems.items()}
        n = {len(a) for a in audio.values()}
        info = {s: sf.info(str(OUT / f)).frames for s, f in stems.items()}
        check(len(set(info.values())) == 1 and n == set(info.values()), f"{fam}: các lớp bằng nhau từng mẫu", f"{info}")
        total = sum(audio.values())
        lengths[fam] = len(total)
        i, tp = lufs(total), true_peak_db(total)
        dc = float(np.abs(total.mean(axis=0)).max())
        j, t, c = seam(total)
        loop = fam != "Hatch"
        say(f"  {fam:7s} dài {len(total) / SR:7.3f} s | tổng {i:6.2f} LUFS | đỉnh thật {tp:5.2f} dBTP | DC {dc:.5f} | nối: nhảy {j:.4f} / thường {t:.4f}, gai {c:.2f}")
        if len(stems) > 1:
            say("          lớp: " + ", ".join(f"{s} {lufs(a):.1f} LUFS" for s, a in audio.items()))
        check(-19.5 <= i <= -16.5 or fam in ("Hatch", "Night"), f"{fam}: độ to quanh -18 LUFS", f"{i:.2f}")
        check(tp <= -1.0, f"{fam}: đỉnh thật <= -1 dBTP", f"{tp:.2f}")
        check(dc < 0.002, f"{fam}: không có DC", f"{dc:.5f}")
        if loop:
            check(j <= 3 * t and c < 3.0, f"{fam}: lặp liền không lách tách", f"nhảy {j:.4f}, gai {c:.2f}")
        for s, a in audio.items():
            stp = true_peak_db(a)
            check(stp <= -1.0 and np.isfinite(a).all(), f"{fam}/{s or 'Mix'}: đỉnh và hữu hạn", f"{stp:.2f}")
        b = bands(total)
        say("          dải 30-60..8k-16k (dB so với tổng): " + " ".join(f"{v:.0f}" for v in b))
        check(b[8] < -20 and b[7] < -12 and b[1:7].max() > -12, f"{fam}: dải tần cân (không chói, có thân)")
    check(lengths.get("Bay") == lengths.get("Flight"), "Bay và Flight dài bằng nhau từng mẫu (chia chung đồng hồ)", f"{lengths.get('Bay')} / {lengths.get('Flight')}")
    return sets


def sfx():
    say("== TIẾNG ĐỘNG (bản gốc trước khi gói) ==")
    tmp = OUT / "tmp"
    rows = []
    for p in sorted(tmp.glob("*.wav")):
        x, sr = sf.read(str(p), dtype="float64", always_2d=True)
        loop = p.stem in {"BreathLoopFire", "BreathLoopWind", "BreathLoopIce", "BreathLoopStorm", "FlightWindLo", "FlightWindHi", "SeaLoop", "TornadoLoop", "CaveAir", "EggHold"}
        st = lufs(x) if loop else short_term_max(x)
        tp = true_peak_db(x)
        dc = float(np.abs(x.mean(axis=0)).max())
        clips = int((np.abs(x) >= 0.999).sum())
        j, t, c = seam(x) if loop else (0, 1, 0)
        rows.append((p.stem, len(x) / sr, st, tp, dc, clips, loop, j, t, c))
    bad = [r for r in rows if r[3] > -1.0 or r[4] > 0.002 or r[5] > 0 or not np.isfinite(r[2])]
    check(not bad, "không vỡ tiếng, không DC, đỉnh <= -1 dBTP", ", ".join(r[0] for r in bad))
    badloop = [r[0] for r in rows if r[6] and not (r[7] <= 3 * r[8] and r[9] < 3.0)]
    check(not badloop, "mọi tiếng lặp nối liền", ", ".join(badloop))
    say("  tên | dài | độ to (LUFS) | đỉnh thật")
    groups = {}
    for n, sec, st, tp, dc, cl, loop, j, t, c in rows:
        base = n.rstrip("0123456789")
        groups.setdefault(base, []).append(st)
        say(f"  {n:24s} {sec:6.2f} s {st:7.1f}  {tp:6.2f}{'  (lặp)' if loop else ''}")
    # Biến thể cùng một tiếng không được chênh nhau quá 3 dB
    spread = {b: max(v) - min(v) for b, v in groups.items() if len(v) > 1 and b != "EggCrack"}  # EggCrack 1-3 cố ý tăng dần
    worst = sorted(spread.items(), key=lambda kv: -kv[1])[:3]
    check(all(v < 3.0 for v in spread.values()), "các biến thể cùng tiếng chênh nhau < 3 dB", ", ".join(f"{k} {v:.1f}" for k, v in worst))
    return rows


def uploads(items):
    say("== GIỚI HẠN CỦA ROBLOX ==")
    check(len(items) <= 20, f"số file tải lên <= 20", f"{len(items)}")
    for it in items:
        p = OUT / it["file"]
        info = sf.info(str(p))
        ok = p.stat().st_size < 20e6 and info.duration < 420 and info.samplerate <= 48000
        check(ok, f"{it['file']}", f"{p.stat().st_size / 1e6:.2f} MB, {info.duration:.1f} s, {info.samplerate} Hz")
    for it in items:
        check(all(k in it for k in ("key", "file", "seconds", "displayName", "description")), f"danh sách: {it['key']} đủ trường")


def plot(path, items):
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    from scipy.signal import spectrogram
    keys = [("Bay", "nhac-bay-"), ("Flight", "nhac-cuoi-may-"), ("Plaza", "nhac-quang-truong-")]
    mixes = [(n, sum(read_audio(OUT / f"{pre}{s}.ogg") for s in ("nen", "giai-dieu", "trong"))) for n, pre in keys]
    mixes += [("Cave", read_audio(OUT / "nhac-dong-ngoc.ogg")), ("Night", read_audio(OUT / "nhac-dem-em.ogg")), ("Hatch", read_audio(OUT / "nhac-trung-no.ogg"))]
    fig, axes = plt.subplots(len(mixes), 2, figsize=(18, 3.0 * len(mixes)), squeeze=False, gridspec_kw={"width_ratios": [1, 2]})
    for (a, b), (name, x) in zip(axes, mixes):
        m = x.mean(axis=1)
        t = np.arange(len(m)) / SR
        step = max(1, len(m) // 6000)
        a.plot(t[::step], m[::step], lw=0.4, color="#1E9C94")
        a.set_title(f"{name} ({len(m) / SR:.1f} s)", fontsize=9)
        a.set_ylim(-1, 1)
        f, tt, s = spectrogram(m, SR, nperseg=4096, noverlap=2048 if len(m) > SR * 20 else 3500)
        keep = (f > 40) & (f < 12000)
        b.pcolormesh(tt, f[keep], 10 * np.log10(s[keep] + 1e-11), vmin=-100, vmax=-35, cmap="magma", shading="auto", rasterized=True)
        b.set_yscale("log")
    plt.tight_layout()
    plt.savefig(path, dpi=70)


def main():
    args = sys.argv[1:]
    items = json.loads((OUT / "DANH-SACH-TAI.json").read_text(encoding="utf-8"))
    music(items)
    sfx()
    uploads(items)
    say(f"\nTổng: {len(FAILS)} mục lỗi" + (": " + "; ".join(FAILS) if FAILS else ""))
    (OUT / "bao-cao-kiem-tra.txt").write_text("\n".join(LINES), encoding="utf-8", newline="\n")
    if "--hinh" in args:
        plot(args[args.index("--hinh") + 1], items)
    sys.exit(1 if FAILS else 0)


if __name__ == "__main__":
    main()
