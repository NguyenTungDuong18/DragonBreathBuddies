"""Gộp mọi tiếng động và khúc hiệu vào MỘT file để chủ game chỉ phải tải lên một lần, và ghi bảng vị trí cho game."""
from pathlib import Path
from dsp import *

OUT = Path("out")
LUA = Path("../../src/client/Audio/AudioPack.luau")
LOOPS = {"BreathLoopFire", "BreathLoopWind", "BreathLoopIce", "BreathLoopStorm", "FlightWind", "SeaLoop", "TornadoLoop"}


def main():
    files = sorted(p for p in OUT.glob("*.ogg") if p.stem[0].isupper())
    gap = np.zeros((int(0.3 * SR), 2))
    pieces, at, rows = [gap], len(gap), []
    for p in files:
        x = read_audio(str(p))
        x = np.repeat(x, 2, axis=1) if x.shape[1] == 1 else x
        lead = int(0.12 * SR)
        if p.stem in LOOPS:  # đệm hai đầu bằng chính vòng lặp: lặp lệch vài mili giây cũng không hở tiếng
            pieces += [x[-lead:], x, x[:lead]]
            start = at + lead
            at += len(x) + 2 * lead
        else:
            pieces.append(x)
            start = at
            at += len(x)
        rows.append((p.stem, start / SR, (start + len(x)) / SR))
        pieces.append(gap)
        at += len(gap)
    whole = np.concatenate(pieces)
    write_ogg(str(OUT / "goi-tieng-dong.ogg"), whole, 144)
    text = "--!strict\n-- AudioPack: do art/audio/dong_goi.py sinh ra, đừng sửa tay. Tên tiếng -> { giây bắt đầu, giây kết thúc } trong goi-tieng-dong.ogg.\nreturn {\n"
    text += "".join(f"\t{n} = {{ {a:.4f}, {b:.4f} }},\n" for n, a, b in rows)
    LUA.write_text(text + "} :: { [string]: { number } }\n")
    print(f"{len(rows)} tiếng, {len(whole) / SR:.1f} giây, {(OUT / 'goi-tieng-dong.ogg').stat().st_size / 1e6:.2f} MB")
    # Kiểm tra lại từ file đã nén: từng khúc phải trùng file gốc
    back = read_audio(str(OUT / "goi-tieng-dong.ogg")).mean(axis=1)
    worst = 1.0
    for n, a, b in rows:
        x = read_audio(str(OUT / f"{n}.ogg")).mean(axis=1)
        y = back[int(round(a * SR)) : int(round(a * SR)) + len(x)]
        worst = min(worst, float(np.dot(x, y) / np.sqrt(np.dot(x, x) * np.dot(y, y) + 1e-12)))
    print(f"khớp thấp nhất giữa gói và file gốc: {worst:.3f}")


main()
