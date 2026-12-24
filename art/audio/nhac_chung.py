"""Đồ dùng chung cho các bản nhạc: hợp âm, nhóm stem, trống, ghi file nhiều lớp."""
from pathlib import Path
from phoi import *

OUT = Path(__file__).parent / "out"

D_ = notes("D3 A3 D4 A4")
G_ = notes("D3 G3 B3 D4")
EM_ = notes("E3 G3 B3 E4")
AS_ = notes("E3 A3 D4 E4")
BM_ = notes("D3 B3 D4 A4")
DM_ = notes("D3 A3 D4 F4")
F_ = notes("C3 F3 A3 C4")
C_ = notes("C3 G3 C4 D4")

# Ba lớp của mỗi bài: Nen (dây nền + trầm), GiaiDieu (sáo, đàn), Trong (bộ gõ)
STEM_OF = {
    "day": "Nen", "cao": "Nen", "bass": "Nen",
    "sao": "GiaiDieu", "bau": "GiaiDieu", "nhi": "GiaiDieu", "tranh": "GiaiDieu", "nguyet": "GiaiDieu", "trung": "GiaiDieu", "ken": "GiaiDieu", "da": "GiaiDieu", "tieu": "GiaiDieu",
    "trong": "Trong", "con": "Trong", "go": "Trong", "tien": "Trong", "chieng": "Trong", "vi": "Trong", "dong": "Trong", "com": "Trong", "cai": "Trong",
}


def groups_of(levels):
    groups = {"Nen": [], "GiaiDieu": [], "Trong": []}
    for name in levels:
        groups[STEM_OF[name]].append(name)
    return groups


def drums(drive=False):
    """Bộ trống của bản Bay / Plaza / Flight."""
    trong = lambda r, v: big_drum(r, v, 72)
    con = lambda r, v: drum(148 * (1 + 0.01 * r.normal()), r, v, tau=0.2, drop=0.3, snap=0.6, seconds=0.9)
    con2 = lambda r, v: drum(196 * (1 + 0.01 * r.normal()), r, v, tau=0.16, drop=0.25, snap=0.65, seconds=0.8)
    dan = lambda r, v: war_drums(r, v, 74)
    cym = lambda r, v: cymbal(r, v)
    return trong, con, con2, dan, cym


def ken_roots(s, chords, first, bars, scale, octave=3, gain=0.7, **kw):
    """Tù và giữ nốt gốc hợp âm, mỗi nhịp một nốt dài."""
    for i in bars:
        s.line("ken", horn, f"{name_of(chords[i - first][0] + (12 if octave > 3 else 0))}:4~", i, 0.0, gain, scale=scale, **kw)


def xuat(name, out, stems, kbps=144):
    """Ghi từng lớp ra out/nhac-<tên>-<lớp>.ogg (hoặc một file duy nhất nếu chỉ có một lớp)."""
    OUT.mkdir(exist_ok=True)
    if len(stems) == 1:
        write_ogg(str(OUT / f"nhac-{name}.ogg"), out, kbps)
        return [f"nhac-{name}.ogg"]
    files = []
    for g, x in stems.items():
        fn = f"nhac-{name}-" + {"Nen": "nen", "GiaiDieu": "giai-dieu", "Trong": "trong"}[g] + ".ogg"
        write_ogg(str(OUT / fn), x, kbps)
        files.append(fn)
    return files
