"""Gộp tiếng động thành 2 gói (SfxPack: tiếng ngắn, LoopPack: tiếng lặp), ghi AudioPack.luau, AudioIds.luau và DANH-SACH-TAI.json.
Nhạc không gộp: mỗi lớp (stem) một file riêng, độ dài bằng nhau từng mẫu.
Đọc bản gốc không nén ở out/tmp/*.wav (do ra_tieng.py dựng) nên chỉ nén MỘT lần."""
import json
from pathlib import Path
import numpy as np
import soundfile as sf
from dsp import SR, write_ogg, read_audio

OUT = Path(__file__).parent / "out"
TMP = OUT / "tmp"
LUA = Path(__file__).parent / "../../src/client/Audio"

# Tiếng lặp: tên -> (là loop?) lấy từ chính tên file; danh sách khóa cứng để không phụ thuộc thứ tự
LOOPS = {"BreathLoopFire", "BreathLoopWind", "BreathLoopIce", "BreathLoopStorm", "FlightWindLo", "FlightWindHi", "SeaLoop", "TornadoLoop", "CaveAir", "EggHold"}

MUSIC = [
    # (khóa AudioIds, file, tên hiển thị, mô tả)
    ("MusicBayNen", "nhac-bay-nen.ogg", "Bay Theme - Bed", "Bay area music, foundation layer: warm strings and bass. Seamless loop, 115.6 s."),
    ("MusicBayGiaiDieu", "nhac-bay-giai-dieu.ogg", "Bay Theme - Melody", "Bay area music, melody layer: bamboo flute, zither, monochord, fiddle. Same length as the other Bay layers."),
    ("MusicBayTrong", "nhac-bay-trong.ogg", "Bay Theme - Drums", "Bay area music, percussion layer: drums, clappers, gongs. Same length as the other Bay layers."),
    ("MusicFlightNen", "nhac-cuoi-may-nen.ogg", "Flight Theme - Bed", "Fast flight music, foundation layer. Same tempo and harmony as the Bay theme."),
    ("MusicFlightGiaiDieu", "nhac-cuoi-may-giai-dieu.ogg", "Flight Theme - Melody", "Fast flight music, melody layer. Same tempo and harmony as the Bay theme."),
    ("MusicFlightTrong", "nhac-cuoi-may-trong.ogg", "Flight Theme - Drums", "Fast flight music, war drum layer. Same tempo and harmony as the Bay theme."),
    ("MusicPlazaNen", "nhac-quang-truong-nen.ogg", "Plaza Theme - Bed", "Village plaza festival music, foundation layer. Seamless loop."),
    ("MusicPlazaGiaiDieu", "nhac-quang-truong-giai-dieu.ogg", "Plaza Theme - Melody", "Village plaza festival music, melody layer: xylophone, flute, fiddle."),
    ("MusicPlazaTrong", "nhac-quang-truong-trong.ogg", "Plaza Theme - Drums", "Village plaza festival music, percussion layer."),
    ("MusicCave", "nhac-dong-ngoc.ogg", "Cave Theme", "Mysterious cave ambience with stone chimes and monochord. Seamless loop, one file."),
    ("MusicHatch", "nhac-trung-no.ogg", "Hatch Build-up", "10 second rising cue under the egg hatching cutscene. Not a loop."),
    ("MusicNight", "nhac-dem-em.ogg", "Calm Night Theme", "Soft lullaby version of the main theme for idle moments. Seamless loop."),
]


def pack(names, loop_pad, path):
    gap = np.zeros((int(0.3 * SR), 2))
    pieces, at, rows = [gap], len(gap), []
    for n in names:
        x, sr = sf.read(str(TMP / f"{n}.wav"), dtype="float64", always_2d=True)
        assert sr == SR, n
        x = np.repeat(x, 2, axis=1) if x.shape[1] == 1 else x
        if loop_pad:  # đệm hai đầu bằng chính vòng lặp: Roblox lặp lệch vài mili giây cũng không hở tiếng
            lead = int(0.12 * SR)
            pieces += [x[-lead:], x, x[:lead]]
            start = at + lead
            at += len(x) + 2 * lead
        else:
            pieces.append(x)
            start = at
            at += len(x)
        rows.append((n, start / SR, (start + len(x)) / SR, start, len(x)))
        pieces.append(gap)
        at += len(gap)
    whole = np.concatenate(pieces)
    write_ogg(str(path), whole, 176)
    back = read_audio(str(path)).mean(axis=1)
    worst = 1.0
    for n, a, b, start, ln in rows:  # từng khúc sau khi nén phải trùng bản gốc
        x = sf.read(str(TMP / f"{n}.wav"), dtype="float64", always_2d=True)[0].mean(axis=1)
        y = back[start : start + ln]
        worst = min(worst, float(np.dot(x, y) / np.sqrt(np.dot(x, x) * np.dot(y, y) + 1e-12)))
    print(f"{path.name}: {len(rows)} tiếng, {len(whole) / SR:.1f} giây, {path.stat().st_size / 1e6:.2f} MB, khớp thấp nhất với bản gốc {worst:.3f}")
    assert worst > 0.9, "gói bị hỏng so với bản gốc"
    return rows, len(whole) / SR


def main():
    names = sorted(p.stem for p in TMP.glob("*.wav"))
    loops = [n for n in names if n in LOOPS]
    shots = [n for n in names if n not in LOOPS]
    missing = LOOPS - set(loops)
    assert not missing, f"thiếu tiếng lặp: {missing}"
    rows_s, sec_s = pack(shots, False, OUT / "goi-tieng-dong.ogg")
    rows_l, sec_l = pack(loops, True, OUT / "goi-vong-lap.ogg")
    lua = "--!strict\n-- AudioPack: do art/audio/dong_goi.py sinh ra, đừng sửa tay.\n-- Tên tiếng -> { giây bắt đầu, giây kết thúc, gói } trong file gói tương ứng (Sfx = goi-tieng-dong.ogg, Loop = goi-vong-lap.ogg).\nreturn {\n"
    for rows, tag in ((rows_s, "Sfx"), (rows_l, "Loop")):
        lua += "".join(f'\t{n} = {{ {a:.4f}, {b:.4f}, "{tag}" }},\n' for n, a, b, _, _ in rows)
    lua += "} :: { [string]: { any } }\n"
    (LUA / "AudioPack.luau").write_text(lua, encoding="utf-8", newline="\n")
    # Danh sách tải lên
    items = [
        {"key": "SfxPack", "file": "goi-tieng-dong.ogg", "seconds": round(sec_s, 2), "displayName": "SFX Pack", "description": f"{len(rows_s)} short sound effects joined into one file: dragon voices, footsteps, mount moves, eggs, crystals, UI, stingers."},
        {"key": "LoopPack", "file": "goi-vong-lap.ogg", "seconds": round(sec_l, 2), "displayName": "Loop Pack", "description": f"{len(rows_l)} looping sounds joined into one file: elemental breaths, wind, sea, tornado, cave air, egg hum. Each loop is padded on both sides."},
    ]
    for key, fn, title, desc in MUSIC:
        p = OUT / fn
        info = sf.info(str(p))
        items.append({"key": key, "file": fn, "seconds": round(info.frames / info.samplerate, 3), "displayName": title, "description": desc})
    assert len(items) <= 20, "quá 20 file"
    for it in items:
        p = OUT / it["file"]
        info = sf.info(str(p))
        assert p.stat().st_size < 20e6 and info.duration < 420 and info.samplerate <= 48000, it
    (OUT / "DANH-SACH-TAI.json").write_text(json.dumps(items, indent=2, ensure_ascii=False), encoding="utf-8", newline="\n")
    ids = "--!strict\n-- AudioIds: nơi DUY NHẤT cần dán mã âm thanh sau khi tải file lên Roblox (do art/audio/dong_goi.py sinh khung, dán xong thì giữ nguyên).\n"
    ids += "-- Dán mỗi con số hoặc cả chuỗi rbxassetid://... đều được. Để trống \"\" thì game tự dùng tiếng có sẵn của Roblox (Fallback.luau), không báo lỗi.\n"
    ids += "-- Mã riêng của một tiếng lẻ (ví dụ AdultRoar1 = \"...\") luôn được ưu tiên hơn gói. Đổi file gói thì phải đổi cả AudioPack.luau đi cùng.\n"
    ids += "local AudioIds: { [string]: string } = {\n"
    for it in items:
        ids += f'\t{it["key"]} = "", -- {it["file"]}\n'
    ids += "}\n\nreturn AudioIds\n"
    (LUA / "AudioIds.luau").write_text(ids, encoding="utf-8", newline="\n")
    print(f"{len(items)} file cần tải. Xong.")


if __name__ == "__main__":
    main()
