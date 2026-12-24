"""Gói nhanh: tiếng phải kêu NGAY khi bấm hoặc trúng, gộp thành các file ngắn dưới 10 giây (goi-nhanh-1.ogg...), ghi AudioPackFast.luau.
Lý do (đo trong Studio 25/12/2026, từ Play() tới lúc nghe được): file 10 giây khoảng 25 ms, file 199 giây khoảng 120 ms vì Roblox phát kiểu đọc dần.
Tiếng ở đây vẫn có trong goi-chien-dau.ogg làm bản dự phòng.  python dong_goi_nhanh.py"""
import json
import shutil
import numpy as np
import soundfile as sf
from dsp import SR, write_ogg, read_audio, fade
from chien_dau import CHIEN
from dong_goi_chien import OUT, TMP, LUA, DEST

# Mỗi lô xếp riêng: thêm lô mới thì file của lô cũ (đã tải) không đổi. Tên nhóm đo hoặc tên tiếng
LO = [("hitL", "hitH", "cast", "hurt", "dash", "NoMana1", "NoMana2", "NoMana3"), ("purify", "hurtMob")]
MAX, GAP = 9.9, 0.12


def tia_duoi(x):
    """Bỏ phần đuôi nhỏ hơn đỉnh 50 dB."""
    k = int(0.01 * SR)
    e = np.maximum.reduceat(np.abs(x), np.arange(0, len(x), k))
    n = min(len(x), (int(np.nonzero(e > e.max() * 10 ** (-50 / 20))[0][-1]) + 1) * k)
    return fade(x[:n], 0.0, 0.03)


def main():
    clips, bins = {}, []
    for lo in LO:
        moi = {n: tia_duoi(sf.read(str(TMP / f"{n}.wav"), dtype="float64")[0]) for n, (_, g) in CHIEN.items() if g in lo or n in lo}
        clips.update(moi)
        dau = len(bins)
        for n in sorted(moi, key=lambda n: (-len(moi[n]), n)):  # xếp cái dài trước cho kín file
            need = len(moi[n]) / SR + GAP
            spot = next((b for b in bins[dau:] if b["t"] + need <= MAX), None)
            if not spot:
                spot = {"t": GAP, "names": []}
                bins.append(spot)
            spot["names"].append(n)
            spot["t"] += need
    lua, items = [], []
    for i, b in enumerate(bins, 1):
        at, pieces = int(GAP * SR), [np.zeros(int(GAP * SR))]
        rows = []
        for n in sorted(b["names"]):
            rows.append((n, at, len(clips[n])))
            pieces += [clips[n], np.zeros(int(GAP * SR))]
            at += len(clips[n]) + int(GAP * SR)
        whole = np.concatenate(pieces)
        path = OUT / f"goi-nhanh-{i}.ogg"
        write_ogg(str(path), np.stack([whole, whole], axis=1), 192)
        back = read_audio(str(path)).mean(axis=1)
        for n, s, ln in rows:
            x, y = clips[n], back[s:s + ln]
            c = float(np.dot(x, y) / np.sqrt(np.dot(x, x) * np.dot(y, y)))
            assert c > 0.9, (n, c)
            lua.append((n, f'\t{n} = {{ {s / SR:.4f}, {(s + ln) / SR:.4f}, "Fast{i}" }},\n'))
        assert len(whole) / SR < 10
        shutil.copy(path, DEST / path.name)
        items.append({"key": f"Fast{i}Pack", "file": path.name, "seconds": round(len(whole) / SR, 3), "displayName": f"Combat Quick SFX {i}",
                      "description": f"{len(rows)} very short combat sounds (hits, casts, dash, hurt) kept in one short file for low latency.", "mb": round(path.stat().st_size / 1e6, 2)})
        print(path.name, len(rows), "tiếng", items[-1]["seconds"], "s", items[-1]["mb"], "MB")
    text = "--!strict\n-- AudioPackFast: do art/audio/dong_goi_nhanh.py sinh ra, đừng sửa tay.\n-- Tiếng cần kêu ngay, nằm trong các file ngắn dưới 10 giây (goi-nhanh-N.ogg, mã FastNPack ở AudioIds). Thiếu mã thì dùng AudioPackFight.\nreturn {\n"
    (LUA / "AudioPackFast.luau").write_text(text + "".join(t for _, t in sorted(lua)) + "} :: { [string]: { any } }\n", encoding="utf-8", newline="\n")
    (DEST / "DANH-SACH-TAI-NHANH.json").write_text(json.dumps(items, indent=2, ensure_ascii=False), encoding="utf-8", newline="\n")


if __name__ == "__main__":
    main()
