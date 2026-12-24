"""Dựng mọi tiếng động ra out/tmp/<tên>.wav (không nén), chạy song song. python ra_tieng.py [tên...]"""
import sys
import numpy as np
import soundfile as sf
from multiprocessing import Pool
from dsp import SR, lufs

import tieng_dong, tieng_dong_moi, khuc_hieu
from tieng_dong import MADE, render
from nhac_chung import OUT

TMP = OUT / "tmp"
LOOPS = {n for n, (_, k, _) in MADE.items() if k == "loop"}


def one(name):
    if name in khuc_hieu.MAKE:
        y = khuc_hieu.MAKE[name]()
        kind = "shot"
    else:
        y = render(name)
        kind = MADE[name][1]
    assert np.isfinite(y).all(), name
    sf.write(str(TMP / f"{name}.wav"), y.astype(np.float32), SR, subtype="FLOAT")
    peak = 20 * np.log10(np.abs(y).max() + 1e-12)
    return f"{name:22s} {kind:4s} {len(y) / SR:5.2f}s đỉnh {peak:5.1f} dB"


def all_names():
    return sorted(set(MADE) | set(khuc_hieu.MAKE))


if __name__ == "__main__":
    TMP.mkdir(parents=True, exist_ok=True)
    names = sys.argv[1:] or all_names()
    with Pool(12) as pool:
        for line in pool.imap_unordered(one, names):
            print(line, flush=True)
