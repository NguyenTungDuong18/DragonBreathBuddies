"""1. Vịnh Rồng Hạ và 4. Cưỡi mây: cùng giai điệu, cùng nhịp 108, cùng 36 ô nhịp = đúng 80 giây, để chuyển qua lại khớp nhau.
Giai điệu tự viết. Bố cục: mở (4) - A Bắc (8) - A' (8) - B Nam, đàn bầu hỏi sáo đáp (8) - C cao trào (8)."""
import sys
from phoi import *

D = notes("D3 A3 D4 A4")
G = notes("D3 G3 B3 D4")
EM = notes("E3 G3 B3 E4")
AS = notes("E3 A3 D4 E4")
BM = notes("D3 B3 D4 A4")
DM = notes("D3 A3 D4 F4")
F = notes("C3 F3 A3 C4")
C = notes("C3 G3 C4 D4")
CHORDS = [D, D, G, AS] + [D, G, EM, AS, D, G, EM, D] + [BM, G, EM, G, EM, D, G, AS] + [DM, F, C, DM, DM, F, C, AS] + [G, D, BM, AS, G, EM, AS, D]
ROOT = "D2 D2 G2 A2 D2 G2 E2 A2 D2 G2 E2 D2 B1 G2 E2 G2 E2 D2 G2 A2 D2 F2 C2 D2 D2 F2 C2 A2 G2 D2 B1 A2 G2 E2 A2 D2".split()

SAO_A = """D5:1! A5:1.5~ B5:.5^ A5:1 | G5:.5 A5:.5 B5:2~ A5:.5 G5:.5 | B5:.75' D6:1.25^ B5:.5 A5:1 G5:.5 | A5:2.4~ r:.6 E5:.5' G5:.5
A5:1 D6:1.5!~ E6:.5 D6:1 | B5:.5^ D6:.5 B5:1 G5:1 A5:.5 B5:.5 | A5:1m G5:.5 E5:.5 G5:1.5~ E5:.5 | D5:2.4~ r:.6 A5:.5' B5:.5"""
SAO_A2 = """D6:1! E6:.5^ D6:.5 B5:1 A5:1~ | B5:.5' D6:.25 B5:.25 A5:1 G5:.5 A5:.5 B5:1~ | E6:1.5~/ D6:.5 B5:.5 D6:.5 A5:1 | B5:1.9~ r:.6 A5:.25' B5:.25 D6:.5 E6:.5
G6:1.5!~ E6:.5 D6:1^ B5:1 | A5:.5 B5:.5 D6:1~ E6:.5m D6:.5 B5:.5 A5:.5 | G5:.5' A5:.5 B5:1 A5:.5 G5:.5 E5:1 | A5:2.6~\\ r:1.4"""
BAU_B = "A4:1.5~ C5:.5_ A4:1_ G4:1_ | A4:.5 G4:.5_ F4:2.2~ r:.8 | G4:1 A4:1_ C5:1.5~ D5:.5_ | A4:3~ r:1"
SAO_B = """r:.5 D6:1' C6:.5^ A5:2~ | C6:.5' A5:.5 G5:1~ A5:.5 C6:.5 A5:1 | G5:.5' A5:.5 F5:1~ G5:1 A5:.5 C6:.5 | D6:1/ E6:2!~ r:.25 B5:.25' D6:.5"""
SAO_C = """G6:1.5!~ E6:.5 D6:1^ E6:1 | D6:.5 B5:.5 A5:1~ B5:.5' D6:.5 E6:1 | D6:2!~ B5:.5 A5:.5 B5:.5 D6:.5 | A5:2.4~ r:.6 G5:.5' A5:.5
B5:1 G6:1!~ E6:1^ D6:1 | E6:.5m D6:.5 B5:1~ A5:.5' B5:.5 D6:1 | D6:.5 B5:.5 A5:.5 G5:.5 E5:1/ A5:1~ | D6:3!~\\ r:1"""
KEN_A2 = "E4:2 G4:1 A4:1 | D4:3 r:1 | G4:2 A4:1 B4:1 | A4:3 r:1"
KEN_C = "G4:2! D4:1 E4:1 | D4:2 A3:2 | B3:2 D4:1 E4:1 | A3:3 r:1 | B3:1 G4:2! D4:1 | E4:2 B3:1 D4:1 | A3:2 E4:2 | D4:3! r:1"


def scale_at(bar):
    return NAM_D if 20 <= bar < 27 else BAC_D


def accompany(s, drive):
    """Đàn tranh rải, đàn nguyệt và bass giữ nhịp. drive: bản cưỡi mây chạy móc kép."""
    r = s.rng
    for bar in range(36):
        tones = CHORDS[bar]
        ladder = sorted({m + o for m in tones for o in (12, 24)} | {tones[0] + 36})
        light = bar < 4 or 20 <= bar < 24
        shape = [0, 2, 4, 3, 5, 4, 2, 3] if bar % 2 == 0 else [1, 3, 5, 4, 6, 5, 3, 2]
        steps = 16 if drive and not light else 8
        for k in range(steps):
            if not drive and (light and k % 2 or r.random() < 0.08):
                continue
            idx = shape[(k + (k // 8) * 3) % 8]
            m = ladder[min(idx, len(ladder) - 1)]
            vel = (0.8 if k % (steps // 4) == 0 else 0.52) * (0.85 + 0.25 * r.random())
            orn = nhan(0.55, 5.8) if steps == 8 and k in (2, 6) and r.random() < 0.45 else None
            s.bus("tranh").add(tranh(m, r, vel, 1.8, orn), s.at(bar, k * 4 / steps) + s.human(0.006), 1, -0.4 + 0.12 * (idx % 3))
        low = note(ROOT[bar])
        fifth = low + 7 if (low + 7) % 12 in scale_at(bar) else low + 12
        line = [(0, low, 1), (1.5, low, 0.6), (2, fifth, 0.75), (3, low + 12, 0.6), (3.5, fifth, 0.55)]
        if drive:
            line = [(0, low, 1), (0.75, low, 0.6), (1.5, low + 12, 0.7), (2, low, 0.9), (2.75, low, 0.6), (3, fifth, 0.75), (3.5, low + 12, 0.7)]
        if light:
            line = [(0, low, 0.9), (2.5, fifth, 0.5)]
        for beat, m, v in line:
            s.bus("bass").add(bass(m, r, v), s.at(bar, beat) + s.human(0.004), 1)
        if not light:
            for beat, idx, v in [(0.5, 1, 0.55), (1, 2, 0.75), (1.75, 1, 0.5), (2.5, 2, 0.6), (3, 3, 0.75), (3.75, 2, 0.5)]:
                s.bus("nguyet").add(nguyet(sorted(tones)[idx % len(tones)] + 12, r, v), s.at(bar, beat) + s.human(0.007), 1, 0.45)
    for bar in (4, 12, 16, 20, 28, 32):
        s.gliss("tranh", 57, 88, scale_at(bar), bar, 0, 0.62, 0.6, -0.2)


def melody(s):
    s.line("bau", bau, "r:2 D4:2_ | A4:3~/ r:1 | r:1 B4:1 D5:1_ B4:1_ | A4:3~ r:1", 0, 0.12, scale=BAC_D)
    s.line("sao", flute, "r:1 D6:1.5p~ E6:.5p B5:1p | A5:2p~ r:1 E5:.5p' A5:.5p", 2, scale=BAC_D)
    s.line("sao", flute, SAO_A, 4, -0.05, scale=BAC_D)
    s.line("sao", flute, SAO_A2, 12, -0.05, scale=BAC_D)
    s.line("bau", bau, BAU_B, 20, 0.12, scale=NAM_D)
    s.line("sao", flute, SAO_B, 24, -0.05, scale=NAM_D)
    s.line("sao", flute, SAO_C, 28, -0.05, scale=BAC_D)
    # Bầu đỡ phía sau sáo ở A' và C, chỉ vài nốt dài
    s.line("bau", bau, "r:4 | D4:2 E4:1_ G4:1_ | r:4 | D5:2.5~ B4:1.5_", 12, 0.3, 0.55, scale=BAC_D)
    s.line("bau", bau, "D5:4~ | r:4 | B4:2~ A4:2_ | E4:3.5~", 28, 0.3, 0.55, scale=BAC_D)


def build(drive=False):
    s = Song(108, 36, 11 if not drive else 12)
    melody(s)
    accompany(s, drive)
    s.pad("day", CHORDS, 0, 0.7, 2300 if drive else 1700)
    s.line("ken", horn, KEN_A2, 16, scale=BAC_D, gain=0.8)
    s.line("ken", horn, KEN_C, 28, scale=BAC_D)
    trong = lambda r, v: big_drum(r, v, 72)
    con = lambda r, v: drum(148 * (1 + 0.01 * r.normal()), r, v, tau=0.2, drop=0.3, snap=0.6, seconds=0.9)
    con2 = lambda r, v: drum(196 * (1 + 0.01 * r.normal()), r, v, tau=0.16, drop=0.25, snap=0.65, seconds=0.8)
    dan = lambda r, v: war_drums(r, v, 74)
    cym = lambda r, v: cymbal(r, v)
    if not drive:
        s.grid("trong", trong, "X.......o.......", range(0, 4))
        full = [b for b in range(4, 20)] + list(range(28, 36))
        s.grid("trong", trong, "X.....x...X.....|X.....x...X...o.", full)
        s.grid("trong", trong, "X.........o.....", range(20, 24), gain=0.8)
        s.grid("trong", trong, "X.....x...X.....", range(24, 28))
        s.grid("con", con, "...o..x...o.x...|...o..x..o..x.xo", full + list(range(24, 28)), 0.25)
        s.grid("con", con2, "............o..o|..........o...ox", full, -0.3)
        s.grid("go", rim, "....x.......x...|....x..o....x.o.", full + list(range(24, 28)), 0.1)
        s.grid("go", phach, "o.o.x.o.o.o.x.o.", full, -0.45, 0.8)
        s.grid("go", phach, "....o.......o...", list(range(0, 4)) + list(range(20, 28)), -0.45)
        s.grid("tien", sinh_tien, "..o...o...o...o.|..o...o...o..oo.", full + list(range(24, 28)), 0.5)
    else:
        s.grid("trong", dan, "X..o..x.X..o....", range(0, 4))
        full = list(range(4, 20)) + list(range(24, 36))
        s.grid("trong", dan, "X..xo.X.x.X.o.x.|X..xo.X.x.X.xoxx", full)
        s.grid("trong", dan, "X.....x...o.x...", range(20, 24))
        s.grid("con", con, "oooxooxoooxoooxo|ooxooxooxooxoxxx", full, 0.3)
        s.grid("con", con2, "..x...o...x..oo.|..x...o...x.xxxX", full, -0.35)
        s.grid("con", con, "o.o.x.o.o.o.x.o.", list(range(0, 4)) + list(range(20, 24)), 0.3)
        s.grid("go", rim, "....X.......X...", full, 0.1)
        s.grid("go", phach, "o.x.o.x.o.x.o.x.", range(36), -0.45)
        s.grid("tien", sinh_tien, "o.x.o.x.o.x.o.x.", range(36), 0.5)
        for bar in range(36):
            root = note(ROOT[bar]) + 12
            up = note(ROOT[bar]) + 19 if (note(ROOT[bar]) + 7) % 12 in scale_at(bar) else root + 12
            for k, (m, v) in enumerate([(root, 1), (root, .55), (root, .6), (up, .8), (root, .55), (root, .6), (root + 12, .9), (up, .6)] * 2):
                if (bar < 4 or 20 <= bar < 24) and k % 2:
                    continue
                s.bus("vi").add(staccato(m, s.rng, v * (0.92 + 0.16 * s.rng.random())), s.at(bar, k / 4) + s.human(0.004))
        s.line("ken", horn, "D4:3 r:1 | D4:2 G4:2 | E4:2 G4:1 B4:1 | A4:3 r:1 | D4:2 A4:2 | G4:3 r:1 | E4:2 G4:2 | A4:1 D4:2 r:1", 4, scale=BAC_D, gain=0.85)
    # Dồn trống dẫn vào đoạn mới, và chũm chọe mở đoạn
    who = con if not drive else dan
    for bar in (3, 11, 19, 27, 35):
        s.roll("con" if not drive else "trong", who, bar, 2, 2, 0.3, 0.95, 4 if bar != 27 else 6, 0.1)
    for bar in (4, 12, 20, 28):
        s.hit("chieng", cym, bar, 0, 0.75 if bar != 20 else 0.4, 0.3)
    for bar in (4, 28) if not drive else (0, 4, 12, 24, 28, 32):
        s.hit("chieng", lambda r, v: gong(98, r, v), bar, 0, 0.8, -0.25)
    levels = {"sao": -17.5, "bau": -19.5, "tranh": -25, "nguyet": -28.5, "bass": -23.5, "day": -25.5, "ken": -25, "trong": -21.5, "con": -26.5, "go": -31, "tien": -35, "chieng": -31}
    if drive:
        levels.update({"trong": -18, "con": -24, "vi": -23.5, "ken": -22.5, "tranh": -25.5, "chieng": -28, "tien": -33, "day": -24.5, "bass": -23})
    sends = {"sao": 0.34, "bau": 0.36, "tranh": 0.24, "nguyet": 0.18, "bass": 0.04, "day": 0.3, "ken": 0.36, "trong": 0.17, "con": 0.2, "go": 0.22, "tien": 0.2, "chieng": 0.3, "vi": 0.2}
    return mix(s, levels, reverb_ir(2.3, 77), sends, echo={"sao": (0.75, 0.2, 2), "bau": (1.5, 0.25, 2)},
        dynamics=[(0, 0.72), (3.5, 0.78), (4, 0.95), (11.9, 0.95), (12, 1.0), (19.5, 1.02), (20, 0.72), (24, 0.86), (27.5, 0.98), (28, 1.18), (34.5, 1.18), (35.9, 0.8)])


if __name__ == "__main__":
    which = sys.argv[1:] or ["vinh", "may"]
    for name in which:
        out, _ = build(name == "may")
        write_ogg({"vinh": "out/nhac-vinh-rong-ha.ogg", "may": "out/nhac-cuoi-may.ogg"}[name], out, 128)
        print(name, "LUFS", round(lufs(out), 2), "dài", len(out) / SR)
