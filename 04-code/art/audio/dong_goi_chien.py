"""Gộp tiếng chiến đấu thành MỘT gói (goi-chien-dau.ogg), ghi AudioPackFight.luau và DANH-SACH-TAI-CHIEN.json, chép file sang 07-am-thanh/nang-cap.
Không đụng AudioPack.luau, AudioIds.luau và gói cũ (đã tải, đã có mã). Nhạc rừng tre và Mộc Tinh do nhac_chien.py dựng, ghi ở out/.
python dong_goi_chien.py"""
import json
import shutil
from pathlib import Path
import numpy as np
import soundfile as sf
from dsp import SR, write_ogg, read_audio
from chien_dau import CHIEN

OUT = Path(__file__).parent / "out"
TMP = OUT / "tmp"
LUA = Path(__file__).parent / "../../src/client/Audio"
DEST = Path(__file__).parent / "../../../07-am-thanh/nang-cap"

MUSIC = [  # (khóa AudioIds, file, tên hiển thị, mô tả)
    ("MusicBambooNen", "nhac-rung-tre-nen.ogg", "Bamboo Forest - Bed", "Bamboo forest area music, foundation layer: soft strings, low bamboo drone. Seamless loop."),
    ("MusicBambooGiaiDieu", "nhac-rung-tre-giai-dieu.ogg", "Bamboo Forest - Melody", "Bamboo forest area music, melody layer: bamboo flute, monochord, xylophone. Same length as the other layers."),
    ("MusicBambooTrong", "nhac-rung-tre-trong.ogg", "Bamboo Forest - Combat Drums", "Bamboo forest area music, combat percussion layer: drums, bamboo clappers, gong. Same length as the other layers."),
    ("MusicBoss1", "nhac-moc-tinh-1.ogg", "Boss Theme - Phase 1", "Boss fight music, phase 1: heavy bronze drums, horn, fiddle. Seamless loop."),
    ("MusicBoss2", "nhac-moc-tinh-2.ogg", "Boss Theme - Phase 2", "Boss fight music, phase 2: faster and denser version of phase 1, same key. Seamless loop."),
]


def main():
    names = sorted(CHIEN)
    gap = np.zeros((int(0.3 * SR), 2))
    pieces, at, rows = [gap], len(gap), []
    for n in names:
        x, sr = sf.read(str(TMP / f"{n}.wav"), dtype="float64", always_2d=True)
        assert sr == SR, n
        x = np.repeat(x, 2, axis=1) if x.shape[1] == 1 else x
        rows.append((n, at / SR, (at + len(x)) / SR, at, len(x)))
        pieces += [x, gap]
        at += len(x) + len(gap)
    whole = np.concatenate(pieces)
    path = OUT / "goi-chien-dau.ogg"
    write_ogg(str(path), whole, 176)
    back = read_audio(str(path)).mean(axis=1)
    worst = 1.0
    for n, a, b, start, ln in rows:  # từng khúc sau khi nén phải trùng bản gốc
        x = sf.read(str(TMP / f"{n}.wav"), dtype="float64", always_2d=True)[0].mean(axis=1)
        y = back[start : start + ln]
        worst = min(worst, float(np.dot(x, y) / np.sqrt(np.dot(x, x) * np.dot(y, y) + 1e-12)))
    print(f"{path.name}: {len(rows)} tiếng, {len(whole) / SR:.1f} giây, {path.stat().st_size / 1e6:.2f} MB, khớp thấp nhất {worst:.3f}")
    assert worst > 0.9, "gói bị hỏng so với bản gốc"
    lua = "--!strict\n-- AudioPackFight: do art/audio/dong_goi_chien.py sinh ra, đừng sửa tay.\n-- Tên tiếng -> { giây bắt đầu, giây kết thúc, \"Fight\" } trong goi-chien-dau.ogg (mã dán ở AudioIds.FightPack).\nreturn {\n"
    lua += "".join(f'\t{n} = {{ {a:.4f}, {b:.4f}, "Fight" }},\n' for n, a, b, _, _ in rows)
    lua += "} :: { [string]: { any } }\n"
    (LUA / "AudioPackFight.luau").write_text(lua, encoding="utf-8", newline="\n")
    items = [{"key": "FightPack", "file": path.name, "seconds": round(len(whole) / SR, 2), "displayName": "Combat SFX Pack",
              "description": f"{len(rows)} short combat sound effects joined into one file: elemental hits, dragon skills, dash, mobs, boss, fusion, player feedback."}]
    for key, fn, title, desc in MUSIC:
        p = OUT / fn
        if p.exists():
            info = sf.info(str(p))
            items.append({"key": key, "file": fn, "seconds": round(info.frames / info.samplerate, 3), "displayName": title, "description": desc})
    for it in items:
        p = OUT / it["file"]
        info = sf.info(str(p))
        assert p.stat().st_size < 20e6 and info.duration < 420 and info.samplerate <= 48000, it
        shutil.copy(p, DEST / it["file"])
        it["mb"] = round(p.stat().st_size / 1e6, 2)
    (DEST / "DANH-SACH-TAI-CHIEN.json").write_text(json.dumps(items, indent=2, ensure_ascii=False), encoding="utf-8", newline="\n")
    for it in items:
        print(f'{it["file"]:32s} {it["mb"]:5.2f} MB {it["seconds"]:8.2f} s  {it["key"]}')


if __name__ == "__main__":
    main()
