"""1. Vịnh Rồng Hạ (Bay) và 4. Cưỡi mây (Flight): cùng chủ đề, cùng nhịp 108, cùng 52 ô nhịp (115,6 giây), cùng hòa thanh, để chuyển qua lại khớp nhau.
Bố cục A-B-A' có phát triển: Mở (4) - A chủ đề Bắc, sáo (8) - A2 nhị mang chủ đề, sáo đáp (8) - B điệu Nam, bầu hỏi sáo đáp (8)
 - Phát triển: chủ đề leo bậc, nhị và sáo hòa (8) - A' cao trào, cả dàn (12) - Kết: bầu nhắc lại động cơ chủ đề, nối về đầu bài (4).
Mỗi bản xuất 3 lớp: Nen, GiaiDieu, Trong."""
import sys
from nhac_chung import *

BAC_M = Mode(2, BAC)  # Rê Bắc
NAM_M = Mode(2, NAM)  # Rê Nam
SEC = {"intro": range(0, 4), "A": range(4, 12), "A2": range(12, 20), "B": range(20, 28), "dev": range(28, 36), "Ap": range(36, 48), "out": range(48, 52)}
CHORDS = [D_, D_, G_, AS_] + [D_, G_, EM_, AS_, D_, G_, EM_, D_] + [D_, G_, BM_, AS_, D_, G_, EM_, AS_] + [DM_, F_, C_, DM_, DM_, F_, C_, AS_] \
    + [G_, D_, BM_, AS_, G_, EM_, AS_, D_] + [D_, G_, EM_, AS_, D_, G_, BM_, G_, EM_, AS_, D_, D_] + [G_, D_, AS_, D_]
assert len(CHORDS) == 52


def mode_at(bar):
    return NAM_M if 20 <= bar < 28 else BAC_M


Q_A = THEME_Q + " | " + THEME_A
# Câu chủ đề trang điểm: thêm láy, vuốt, nhấn
Q_A_ORN = "5:1.5~ 6:.5^ 7:1 6:1 | 5:1' 3:.5 4:.5 5:2~ | 7:1.5!~ 8:.5^ 7:1 6:1 | 5:2.4~\\ r:.6 6:.5' 5:.5"
Q_A_VAR = "7:1.5~ 8:.5^ 9:1 8:1 | 7:1 5:.5 6:.5 7:2~ | 8:1!~ 7:.5 6:.5 5:1 3:1 | 5:3~\\ r:1"
SEQ_1 = "6:1.5~ 7:.5 8:1 7:1 | 6:1' 4:1 6:2~ | 7:1.5~ 8:.5 9:1 8:1 | 7:1' 5:1 7:2~"
SEQ_2 = "9:1.5!~ 10:.5^ 9:1 8:1 | 7:2! 8:1 9:1 | 10:2!~ 9:1 8:1 | 7:3~ r:1"
BAU_B = "4:1.5~ 2:.5_ 3:1_ 1:1_ | 2:.5 1:.5_ 0:2.2~ r:.8 | 1:1 2:1_ 3:1.5~ 4:.5_ | 3:3~ r:1"
SAO_B = "r:.5 5:1' 4:.5^ 3:2~ | 4:.5' 3:.5 2:1~ 3:.5 4:.5 3:1 | 2:.5' 3:.5 1:1~ 2:1 3:.5 4:.5 | 5:1/ 6:2!~ r:.25 4:.25' 5:.5"


def melody(s, drive):
    r = s.rng
    line = lambda name, fn, mode, text, bar, octave=4, pan=0.0, gain=1.0, **kw: s.line(name, fn, mode.text(text, octave), bar, pan, gain, scale=mode.pcs, **kw)
    # Mở: bầu nói động cơ chủ đề thật chậm
    line("bau", bau, BAC_M, "r:2 5:2_ | 8:3~/ r:1 | r:1 5:1 6:1_ 5:1_ | 8:3~ r:1", 0, 3, 0.12)
    # A: sáo nêu chủ đề, rồi lặp lại có trang điểm
    line("sao", flute, BAC_M, Q_A, 4, 4, -0.05)
    line("sao", flute, BAC_M, Q_A_ORN, 8, 4, -0.05)
    line("bau", bau, BAC_M, "r:4 | 5:2 6:1_ 5:1_ | r:4 | 8:2.5~ 6:1.5_", 8, 3, 0.3, 0.5)
    # A2: nhị mang chủ đề, sáo đáp bằng câu biến thể; bầu đỡ phía sau
    line("nhi", nhi, BAC_M, Q_A, 12, 4, 0.18, 0.9)
    line("sao", flute, BAC_M, Q_A_VAR, 16, 4, -0.05)
    line("nhi", nhi, BAC_M, "r:4 | 5:2~ 3:2_ | r:4 | 7:2.5~ 5:1.5_", 16, 3, 0.2, 0.55)
    line("bau", bau, BAC_M, "r:4 | 5:2 6:1_ 5:1_ | r:4 | 8:2.5~ 6:1.5_", 12, 3, 0.3, 0.5)
    # B: điệu Nam, bầu hỏi sáo đáp
    line("bau", bau, NAM_M, BAU_B, 20, 4, 0.12)
    line("sao", flute, NAM_M, SAO_B, 24, 4, -0.05)
    line("nhi", nhi, NAM_M, "r:4 | r:4 | 2:2~ 3:1_ 2:1_ | 1:3~ r:1", 24, 3, 0.2, 0.5)
    # Phát triển: chủ đề leo bậc, sáo ở trên, nhị ở dưới một quãng tám
    line("sao", flute, BAC_M, SEQ_1, 28, 4, -0.05)
    line("nhi", nhi, BAC_M, SEQ_1, 28, 3, 0.2, 0.8)
    line("sao", flute, BAC_M, SEQ_2, 32, 4, -0.05)
    line("nhi", nhi, BAC_M, SEQ_2, 32, 3, 0.2, 0.9)
    # A': cao trào, sáo và nhị cùng chủ đề, tù và đôi một quãng tám dưới
    line("sao", flute, BAC_M, Q_A, 36, 4, -0.05)
    line("nhi", nhi, BAC_M, Q_A, 36, 4, 0.2, 0.9)
    line("ken", horn, BAC_M, Q_A, 36, 3, 0.0, 0.85)
    line("sao", flute, BAC_M, Q_A_ORN, 40, 4, -0.05)
    line("nhi", nhi, BAC_M, Q_A_VAR, 40, 4, 0.2, 0.9)
    line("ken", horn, BAC_M, "5:4 | 8:4 | 7:2 6:2 | 5:4", 40, 3, 0.0, 0.8)
    line("sao", flute, BAC_M, THEME_TAIL + " r:2 | 5:4~ | r:4 | 5:2.5~\\ r:1.5", 44, 4, -0.05)
    line("bau", bau, BAC_M, "r:4 | r:2 8:1 7:1_ | 6:2~ 5:2_ | 3:3.5~", 44, 3, 0.3, 0.7)
    # Kết: bầu nhắc động cơ chủ đề, treo ở nốt 5 để nối về đầu bài
    line("bau", bau, BAC_M, THEME_HEAD + " r:1 | 5:1.5~ 7:.5_ 6:2~ | r:4 | 5:2.5~ r:1.5", 48, 3, 0.12)
    line("sao", flute, BAC_M, "r:4 | r:2 8:1p 7:.5p 6:.5p | 5:3p~ r:1 | r:4", 48, 4, -0.05, 0.7)


def accompany(s, drive):
    """Tranh rải, nguyệt và bass giữ nhịp. drive: bản Cưỡi mây rải móc kép."""
    r = s.rng
    quiet = set(SEC["intro"]) | set(SEC["B"]) | set(SEC["out"])
    for bar in range(52):
        tones = CHORDS[bar]
        ladder = sorted({m + o for m in tones for o in (12, 24)} | {tones[0] + 36})
        light = bar in quiet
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
        low = tones[0] - 12
        fifth = low + 7 if (low + 7) % 12 in mode_at(bar).pcs else low + 12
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
    for bar in (4, 12, 20, 28, 36, 44, 48):
        s.gliss("tranh", 57, 88, mode_at(bar).pcs, bar, 0, 0.62, 0.6, -0.2)


def percussion(s, drive):
    trong, con, con2, dan, cym = drums(drive)
    A, B = list(SEC["A"]) + list(SEC["A2"]), list(SEC["B"])
    full = A + list(SEC["dev"]) + list(SEC["Ap"])
    sparse = list(SEC["intro"]) + list(SEC["out"])
    if not drive:
        s.grid("trong", trong, "X.......o.......", sparse)
        s.grid("trong", trong, "X.....x...X.....|X.....x...X...o.", full)
        s.grid("trong", trong, "X.........o.....", B, gain=0.8)
        s.grid("con", con, "...o..x...o.x...|...o..x..o..x.xo", full + B, 0.25)
        s.grid("con", con2, "............o..o|..........o...ox", full, -0.3)
        s.grid("go", rim, "....x.......x...|....x..o....x.o.", full + B, 0.1)
        s.grid("go", phach, "o.o.x.o.o.o.x.o.", full, -0.45, 0.8)
        s.grid("go", phach, "....o.......o...", sparse + B, -0.45)
        s.grid("tien", sinh_tien, "..o...o...o...o.|..o...o...o..oo.", full + B, 0.5)
    else:
        s.grid("trong", dan, "X..o..x.X..o....", sparse)
        s.grid("trong", dan, "X..xo.X.x.X.o.x.|X..xo.X.x.X.xoxx", full)
        s.grid("trong", dan, "X.....x...o.x...", B)
        s.grid("con", con, "oooxooxoooxoooxo|ooxooxooxooxoxxx", full, 0.3)
        s.grid("con", con2, "..x...o...x..oo.|..x...o...x.xxxX", full, -0.35)
        s.grid("con", con, "o.o.x.o.o.o.x.o.", sparse + B, 0.3)
        s.grid("go", rim, "....X.......X...", full, 0.1)
        s.grid("go", phach, "o.x.o.x.o.x.o.x.", range(52), -0.45)
        s.grid("tien", sinh_tien, "o.x.o.x.o.x.o.x.", range(52), 0.5)
        for bar in range(52):
            root = CHORDS[bar][0] - 12 + 12
            up = root + 7 if (root + 7) % 12 in mode_at(bar).pcs else root + 12
            for k, (m, v) in enumerate([(root, 1), (root, .55), (root, .6), (up, .8), (root, .55), (root, .6), (root + 12, .9), (up, .6)] * 2):
                if bar in set(sparse) | set(B) and k % 2:
                    continue
                s.bus("vi").add(staccato(m, s.rng, v * (0.92 + 0.16 * s.rng.random())), s.at(bar, k / 4) + s.human(0.004))
    who = con if not drive else dan
    for bar in (3, 11, 19, 27, 35, 47):
        s.roll("con" if not drive else "trong", who, bar, 2, 2, 0.3, 0.95, 4 if bar != 27 else 6, 0.1)
    for bar in (4, 12, 20, 28, 36, 44):
        s.hit("chieng", cym, bar, 0, 0.75 if bar != 20 else 0.4, 0.3)
    for bar in (4, 28, 36) if not drive else (0, 4, 12, 24, 28, 32, 36, 44, 48):
        s.hit("chieng", lambda r, v: gong(98, r, v), bar, 0, 0.8, -0.25)


def build(drive=False):
    s = Song(108, 52, 11 if not drive else 12)
    melody(s, drive)
    accompany(s, drive)
    s.pad("day", CHORDS, 0, 0.7, 2300 if drive else 1700)
    ken_roots(s, CHORDS, 0, list(SEC["dev"]) + list(SEC["Ap"])[:8] if drive else list(SEC["dev"]), BAC_M.pcs, 3, 0.6 if not drive else 0.75)
    percussion(s, drive)
    levels = {"sao": -17.5, "bau": -19.5, "nhi": -20, "tranh": -25, "nguyet": -28.5, "bass": -23.5, "day": -25.5, "ken": -25, "trong": -21.5, "con": -26.5, "go": -31, "tien": -35, "chieng": -31}
    if drive:
        levels.update({"trong": -18, "con": -24, "vi": -23.5, "ken": -22.5, "tranh": -25.5, "chieng": -28, "tien": -33, "day": -24.5, "bass": -23, "nhi": -18.5})
    sends = {"sao": 0.34, "bau": 0.36, "nhi": 0.3, "tranh": 0.24, "nguyet": 0.18, "bass": 0.04, "day": 0.3, "ken": 0.36, "trong": 0.17, "con": 0.2, "go": 0.22, "tien": 0.2, "chieng": 0.3, "vi": 0.2}
    levels = {k: v for k, v in levels.items() if k in s.stems}
    dyn = [(0, 0.72), (3.5, 0.78), (4, 0.95), (11.9, 0.95), (12, 1.0), (19.5, 1.02), (20, 0.74), (24, 0.86), (27.5, 0.98), (28, 1.0), (33, 1.08), (35.5, 1.12), (36, 1.18), (46, 1.18), (47.9, 0.8), (51, 0.74)]
    return mix(s, levels, reverb_ir(2.3, 77), sends, echo={"sao": (0.75, 0.2, 2), "bau": (1.5, 0.25, 2), "nhi": (1.5, 0.15, 1)}, dynamics=dyn, groups=groups_of(levels))


if __name__ == "__main__":
    which = sys.argv[1:] or ["bay", "bay_xa"]
    for name in which:
        out, _, stems = build(name == "bay_xa")
        files = xuat("bay" if name == "bay" else "cuoi-may", out, stems)
        print(name, "LUFS", round(lufs(out), 2), "dài", len(out) / SR, files)
