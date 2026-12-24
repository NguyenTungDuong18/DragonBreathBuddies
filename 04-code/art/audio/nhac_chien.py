"""Nhạc Mốc 6+7: Rừng tre (3 lớp, lớp Trong là bộ gõ chiến đấu) và Mộc Tinh (2 giai đoạn, mỗi giai đoạn một file).
Cùng chủ đề của game (THEME_Q, THEME_A). Rừng tre: Rê Nam, nhịp 96, 24 ô nhịp = 60 giây. Mộc Tinh: Rê Nam trầm, 32 ô nhịp (A bệ vệ, B trống đồng thưa rồi dồn), giai đoạn 1 nhịp 112 (68,57 s), giai đoạn 2 nhịp 126 (60,95 s).
python nhac_chien.py tre|boss1|boss2   (không đối số: dựng cả ba)"""
import sys
from nhac_chung import *

DM = Mode(2, NAM)  # Rê Nam: Rê Fa Sol La Đô
A_, B_, C_, D_, E_ = notes("D3 A3 D4 G4"), notes("F3 C4 F4 G4"), notes("G3 D4 G4 C5"), notes("A3 D4 G4 A4"), notes("C3 G3 C4 D4")
PROG = [A_, B_, C_, A_, A_, B_, D_, E_]
CHORDS = PROG * 3


def tre_rung():
    """Rừng tre: ngũ cung Nam dịu, t'rưng (đàn tre) và sáo nêu chủ đề; trống chiến đấu ở lớp Trong."""
    s = Song(96, 24, 41)
    r = s.rng
    line = lambda name, fn, text, bar, octave=4, pan=0.0, gain=1.0, **kw: s.line(name, fn, DM.text(text, octave), bar, pan, gain, scale=DM.pcs, **kw)
    # t'rưng nêu chủ đề, sáo đáp, bầu thở dài ở đoạn giữa
    for bar0, pan in ((0, -0.3), (12, -0.2)):
        events, _ = parse(DM.text(THEME_Q.replace("~", "") + " | " + THEME_A.replace("~", ""), 4))
        for beat, d, m, _f in events:
            s.bus("trung").add(trung(m, r, 0.8 * (0.85 + 0.2 * r.random())), s.at(bar0, beat) + s.human(0.006), 1, pan)
            for k in range(1, int(d * 4)) if d >= 1.0 else []:
                s.bus("trung").add(trung(m, r, 0.4 * max(0.2, 1 - 0.1 * k)), s.at(bar0, beat + k / 4) + s.human(0.008), 1, pan + 0.08 * (-1) ** k)
    line("sao", flute, THEME_Q + " | " + THEME_A, 4, 4, 0.1)
    line("sao", flute, "5:1.5~ 6:.5^ 7:1 6:1 | 5:1' 3:.5 4:.5 5:2~ | 7:1.5!~ 8:.5^ 7:1 6:1 | 5:3~\\ r:1", 8, 4, 0.1)
    line("bau", bau, "4:1.5~ 2:.5_ 3:1_ 1:1_ | 2:.5 1:.5_ 2:2~_ r:1 | 3:1.5~ 2:.5_ 1:1 0:1_ | 2:3~ r:1", 16, 4, 0.15)
    line("sao", flute, "7:1.5~ 8:.5^ 9:1 8:1 | 7:1 5:.5 6:.5 7:2~ | 8:1!~ 7:.5 6:.5 5:1 3:1 | 5:3~\\ r:1", 20, 4, 0.1)
    line("ken", horn, "0:4~ | 0:4~ | 2:4~ | 0:4~", 20, 3, 0.0, 0.6)
    s.pad("day", CHORDS, 0, 0.55, 1400, 0.9)
    for bar in range(24):
        tones, low = sorted(CHORDS[bar]), CHORDS[bar][0] - 12
        for k, (beat, idx, v) in enumerate([(0, 0, 0.75), (1, 2, 0.45), (1.5, 1, 0.55), (2.5, 3, 0.6), (3, 2, 0.45)]):
            s.bus("nguyet").add(nguyet(tones[idx] + 12, r, v), s.at(bar, beat) + s.human(0.007), 1, 0.35)
        for beat, m, v in [(0, low, 0.9), (2, low + 7 if (low + 7) % 12 in DM.pcs else low + 12, 0.6)]:
            s.bus("bass").add(bass(m, r, v), s.at(bar, beat) + s.human(0.004))
        for k in range(4):  # tre gõ đều như gió lay rừng, rất nhẹ (không thuộc lớp chiến đấu)
            if r.random() < 0.7:
                s.bus("tre_nen").add(tre(r, 0.3 + 0.15 * (k % 2), 760 + 80 * (k % 3)), s.at(bar, k + 0.5) + s.human(0.01), 1, -0.5 + 0.3 * k / 3)
    # Lớp Trong: bộ gõ chiến đấu
    tung = lambda q, v: drum(165 * (1 + 0.01 * q.normal()), q, v, 0.2, 0.12, 0.3, 0.8, 0.2, 0.7)
    tang = lambda q, v: drum(247 * (1 + 0.01 * q.normal()), q, v, 0.12, 0.1, 0.55, 0.6, 0.2, 0.9)
    cai = lambda q, v: big_drum(q, v, 70)
    bars = list(range(24))
    s.grid("cai", cai, "X.......x.o.....|X...o...x...o.x.", bars)
    s.grid("con", tung, "..o...x...o...x.|..o...x..xo...x.", bars, 0.25)
    s.grid("con", tang, "o.x.o.x.o.x.o.xo", bars, 0.35)
    s.grid("tre", lambda q, v: tre(q, v, 920), "x.o.x.o.x.o.x.oo|o.x.o.x.o.xxo.x.", bars, -0.4)
    s.grid("go", phach, "....x.......x...", bars, -0.3)
    for bar in range(0, 24, 4):
        s.hit("dong", lambda q, v: bronze(q, v, 98), bar, 0, 0.9, 0)
        s.hit("chieng", lambda q, v: cong(196, q, v), bar, 0, 0.65, 0.2)
    for bar in (7, 15, 23):
        s.roll("con", tang, bar, 3, 1, 0.35, 0.9, 4, 0.3)
    levels = {"trung": -19.5, "sao": -18.5, "bau": -20, "nguyet": -25, "ken": -26, "day": -26.5, "bass": -23.5, "tre_nen": -35,
              "cai": -22.5, "con": -23.5, "tre": -29, "go": -31.5, "dong": -26, "chieng": -30}
    sends = {"trung": 0.22, "sao": 0.3, "bau": 0.32, "nguyet": 0.16, "ken": 0.3, "day": 0.28, "bass": 0.04, "tre_nen": 0.4,
             "cai": 0.16, "con": 0.16, "tre": 0.3, "go": 0.2, "dong": 0.3, "chieng": 0.3}
    STEM_OF.update({"tre_nen": "Nen", "tre": "Trong"})
    return mix(s, levels, reverb_ir(2.2, 91, 0.02, 0.5), sends, echo={"sao": (0.75, 0.16, 1), "bau": (1.5, 0.22, 2)},
               dynamics=[(0, 0.92), (4, 1.0), (16, 0.95), (20, 1.05), (23.9, 0.92)], groups=groups_of(levels))


def boss(phase):
    """Mộc Tinh: cây cổ thụ biết đi. Trống đồng trầm, tù và, nhị gõ nhịp chạy; giai đoạn 2 nhanh, dày, thêm chũm chọe và dàn trống."""
    bpm = 112 if phase == 1 else 126
    s = Song(bpm, 32, 50 + phase)
    r = s.rng
    line = lambda name, fn, text, bar, octave=4, pan=0.0, gain=1.0, **kw: s.line(name, fn, DM.text(text, octave), bar, pan, gain, scale=DM.pcs, **kw)
    chords = [A_, A_, B_, B_, C_, C_, A_, E_, A_, A_, B_, B_, D_, C_, E_, E_, C_, C_, A_, A_, B_, B_, E_, E_, C_, D_, A_, B_, D_, C_, E_, E_]
    s.pad("day", chords, 0, 0.6, 1200, 0.5)
    thua = range(16, 20)  # đoạn B mở đầu thưa: chỉ trống cái, đồng và tù và, lấy hơi rồi dồn lại
    for bar in range(32):
        low = chords[bar][0] - 12
        for k in range(8) if bar not in thua else (0, 4):  # nhị/dây gõ nhịp chạy: ostinato nốt tám
            idx = [0, 0, 2, 0, 1, 0, 2, 1][k]
            if phase == 1 and k % 2 and bar % 4 != 3:
                continue
            s.bus("ost").add(staccato(chords[bar][idx] + 12, r, 0.6 + 0.2 * (k % 4 == 0), 0.16), s.at(bar, k / 2) + s.human(0.004), 1, -0.3 + 0.08 * k)
        s.bus("bass").add(bass(low, r, 0.9), s.at(bar, 0) + s.human(0.004))
        s.bus("bass").add(bass(low if bar % 2 else low + 7 if (low + 7) % 12 in DM.pcs else low, r, 0.6), s.at(bar, 2) + s.human(0.004))
    line("ken", horn, "0:2~ 2:2~ | 0:4~ | 3:1.5~ 2:.5 0:2~ | 2:4~", 0, 3, 0, 0.8)
    line("ken", horn, "0:2~ 2:2~ | 0:4~ | 4:1.5!~ 3:.5 2:2~ | 0:4~", 8, 3, 0, 0.85)
    line("nhi", nhi, THEME_Q + " | " + THEME_A, 4, 4, 0.2, 0.8)
    line("nhi", nhi, "7:1.5!~ 8:.5^ 9:1 8:1 | 7:1 5:.5 6:.5 7:2~ | 8:1!~ 7:.5 6:.5 5:1 3:1 | 5:3~\\ r:1", 12, 4, 0.2, 0.8)
    line("ken", horn, "2:3~ 3:1 | 2:2~ 0:2~ | 4:3~ 3:1 | 2:4~", 16, 3, 0, 0.95)
    line("nhi", nhi, "8:1.5!~ 7:.5 6:1 5:1 | 6:1.5~ 5:.5 3:2~ | 5:.5 6:.5 7:1~ 8:.5 7:.5 6:1 | 7:3~ r:1", 20, 4, 0.2, 0.85)
    line("ken", horn, "0:2~ 2:2~ | 3:2~ 2:2~ | 4:1.5!~ 3:.5 2:2~ | 0:4~", 24, 3, 0, 0.85)
    line("nhi", nhi, "10:1.5!~ 9:.5 8:1 7:1 | 8:1 7:.5 6:.5 5:2~ | 6:1!~ 7:.5 8:.5 7:1 5:1 | 5:3~\\ r:1", 28, 4, 0.2, 0.9)
    if phase == 2:
        line("sao", flute, "10:1 9:.5 8:.5 7:1 8:1 | 9:1 8:.5 7:.5 6:2 | 8:.5 9:.5 10:.5 9:.5 8:1 6:1 | 7:3 r:1", 24, 4, 0.1, 0.7)
        line("sao", flute, "10:.5 9:.5 8:.5 9:.5 10:1 8:1 | 9:.5 8:.5 7:.5 8:.5 9:2 | 10:.5 9:.5 8:.5 7:.5 6:1 8:1 | 7:3 r:1", 4, 4, 0.1, 0.7)
    cai = lambda q, v: big_drum(q, v, 52)
    tung = lambda q, v: drum(110 * (1 + 0.01 * q.normal()), q, v, 0.3, 0.3, 0.4, 1.2, 0.2, 0.7)
    bars = range(32)
    day = [b for b in bars if b not in thua]
    s.grid("cai", cai, "X.....x.X.o...x.|X..o..x.X.....o.", bars)
    s.grid("con", tung, "..x...o...x...o.|..x.o.o...x..xo.", day, 0.25)
    s.grid("tre", lambda q, v: tre(q, v, 700), "o.o.o.o.o.o.o.oo", day, -0.4)
    for bar in range(0, 32, 2):
        s.hit("dong", lambda q, v: bronze(q, v, 74), bar, 0, 0.95, 0)
    for bar in (3, 7, 11, 15, 19, 23, 27, 31):
        s.roll("con", tung, bar, 3, 1, 0.4, 0.95, 4, 0.2)
    if phase == 2:
        s.grid("dan", lambda q, v: war_drums(q, v, 66), "X.......x.......|X.......x...x...", day)
        for bar in range(0, 32, 2):
            s.hit("cym", lambda q, v: cymbal(q, v), bar, 2, 0.5, 0.2)
        s.grid("tien", sinh_tien, "o.o.o.o.o.o.o.oo", day, -0.5)
    levels = {"day": -26, "ost": -24, "bass": -23, "ken": -24.5, "nhi": -22, "cai": -21.5, "con": -23, "tre": -31, "dong": -24.5}
    sends = {"day": 0.28, "ost": 0.18, "bass": 0.04, "ken": 0.3, "nhi": 0.28, "cai": 0.16, "con": 0.16, "tre": 0.3, "dong": 0.3, "sao": 0.3, "dan": 0.16, "cym": 0.3, "tien": 0.16}
    if phase == 2:
        levels.update({"sao": -23.5, "dan": -23, "cym": -33, "tien": -37})
    return mix(s, levels, reverb_ir(1.8, 95, 0.02, 0.5), sends, dynamics=[(0, 0.95), (8, 1.05), (15.9, 0.95), (16, 0.85), (20, 0.98), (24, 1.08), (31.9, 0.95)])


def main(what):
    if what == "tre":
        out, _, stems = tre_rung()
        files = xuat("rung-tre", out, stems)
    else:
        out, _, _ = boss(int(what[-1]))
        files = xuat(f"moc-tinh-{what[-1]}", out, {"Mix": out})
    print(what, "LUFS", round(lufs(out), 2), "dài", len(out) / SR, files, flush=True)


if __name__ == "__main__":
    for w in sys.argv[1:] or ["tre", "boss1", "boss2"]:
        main(w)
