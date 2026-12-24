"""2. Quảng trường Trống Đồng (Plaza): ấm, hội hè. Nhịp 100, 44 ô nhịp = 105,6 giây. Sol Bắc, đoạn B sang Sol Xuân (có Fa).
Cùng chủ đề của game, nhưng ở đây đàn t'rưng nêu chủ đề đầu tiên (người dân gọi nhau), sáo trả lời.
Bố cục: Mở (4) - A (8) - A2 (8) - B Xuân (8) - Phát triển (8) - A' cao trào, cả làng (8). Ba lớp: Nen, GiaiDieu, Trong."""
import sys
from nhac_chung import *

GM, GX = Mode(7, BAC), Mode(7, XUAN)  # Sol Bắc, Sol Xuân
G_, C_, AM_, DS_, EM_ = notes("D3 G3 D4 G4"), notes("E3 G3 C4 E4"), notes("E3 A3 C4 E4"), notes("D3 A3 D4 G4"), notes("E3 G3 D4 E4")
F_, DM_ = notes("F3 A3 C4 F4"), notes("D3 A3 D4 F4")
CHORDS = [G_, C_, AM_, DS_] + [G_, C_, AM_, DS_, G_, C_, DS_, G_] + [C_, G_, AM_, EM_, C_, AM_, DS_, G_] + [F_, C_, DM_, C_, F_, DM_, G_, DS_] \
    + [G_, C_, EM_, AM_, C_, DS_, G_, DS_] + [G_, C_, AM_, DS_, C_, DS_, G_, G_]
assert len(CHORDS) == 44
B_RANGE, DEV = range(20, 28), range(28, 36)

TRUNG_A = "0:.5 1:.5 2:.5 3:.5 4:1 3:.5 2:.5 | 4:.5 3:.25 2:.25 1:.5 2:.5 0:1.5 1:.5 | 2:.5 4:.5 3:.5 2:.5 1:.5 2:.5 3:.5 4:.5 | 3:2 r:1 3:.5 4:.5"
TRUNG_B = "5:1 4:.5 3:.5 4:.5 5:.5 3:1 | 2:.5 3:.5 4:1 3:.5 2:.5 1:1 | 3:.5 2:.25 1:.25 0:.5 1:.5 2:.5 3:.5 1:1 | 0:2 r:2"
Q_A = THEME_Q + " | " + THEME_A
SAO_A2 = "5:1.5~ 6:.5^ 7:1 6:1 | 5:1' 3:.5 4:.5 5:2~ | 7:1.5!~ 8:.5^ 7:1 6:1 | 5:2.4~\\ r:.6 6:.5' 5:.5"
SAO_VAR = "7:1.5~ 8:.5^ 9:1 8:1 | 7:1 5:.5 6:.5 7:2~ | 8:1!~ 7:.5 6:.5 5:1 3:1 | 5:3~\\ r:1"
BAU_B = "4:1.5~ 2:.5_ 3:1_ 1:1_ | 2:.5 1:.5_ 2:2~_ r:1 | 3:1.5~ 2:.5_ 1:1 0:1_ | 2:3~ r:1"
SAO_B = "5:1 6:.5 7:.5 5:1 6:.5 7:.5 | 8:1.5~/ 7:.5 6:.5m 5:.5 4:1 | 5:.5' 6:.5 7:.5 8:.5 5:1~ 6:.5 5:.5 | 3:1 4:.5 5:.5 6:1.4~ r:.6"
SEQ = "6:1.5~ 7:.5 8:1 7:1 | 6:1' 4:1 6:2~ | 7:1.5~ 8:.5 9:1 8:1 | 7:1' 5:1 7:2~ | 9:1!~ 10:.5^ 9:.5 8:1 7:1 | 8:.5 7:.5 6:1 5:.5 6:.5 7:1 | 8:1~/ 7:.5 6:.5 5:1 3:.5 4:.5 | 5:2.5~ r:.5 5:.5' 6:.5"


def trung_line(s, mode, text, bar, vel=0.8, pan=-0.3, octave=4):
    events, _ = parse(mode.text(text, octave))
    for beat, d, m, _f in events:
        s.bus("trung").add(trung(m, s.rng, vel * (0.85 + 0.2 * s.rng.random())), s.at(bar, beat) + s.human(0.006), 1, pan)
        if d >= 1.0:  # nốt dài: vê hai dùi
            for k in range(1, int(d * 4)):
                s.bus("trung").add(trung(m, s.rng, vel * 0.42 * max(0.2, 1 - 0.1 * k)), s.at(bar, beat + k / 4) + s.human(0.008), 1, pan + 0.08 * (-1) ** k)


def build():
    s = Song(100, 44, 21)
    r = s.rng
    line = lambda name, fn, mode, text, bar, octave=4, pan=0.0, gain=1.0, **kw: s.line(name, fn, mode.text(text, octave), bar, pan, gain, scale=mode.pcs, **kw)
    # Mở: t'rưng nêu chủ đề
    trung_line(s, GM, Q_A.replace("~", ""), 0, 0.85)
    trung_line(s, GM, TRUNG_A, 4, 0.55)
    trung_line(s, GM, TRUNG_B, 8, 0.5)
    line("sao", flute, GM, Q_A, 4, 4, 0.1)
    line("sao", flute, GM, SAO_A2, 8, 4, 0.1)
    # A2: nhị nhắc chủ đề, sáo đáp, t'rưng đệm lại nhịp rộn
    line("nhi", nhi, GM, Q_A, 12, 4, 0.2, 0.85)
    line("sao", flute, GM, SAO_VAR, 16, 4, 0.1)
    trung_line(s, GM, TRUNG_A, 12, 0.5)
    trung_line(s, GM, TRUNG_B, 16, 0.5)
    # B: Sol Xuân, bầu hỏi, sáo đáp, t'rưng nhẹ
    line("bau", bau, GX, BAU_B, 20, 4, 0.15)
    line("sao", flute, GX, SAO_B, 24, 4, 0.1)
    trung_line(s, GX, "r:4 | 0:.5 1:.5 2:.5 3:.5 4:1 3:1 | r:4 | 3:.5 2:.5 1:.5 2:.5 0:2", 24, 0.4)
    # Phát triển: chủ đề leo bậc, nhị và sáo hòa, t'rưng dồn
    line("sao", flute, GM, SEQ, 28, 4, 0.1)
    line("nhi", nhi, GM, SEQ, 28, 3, 0.2, 0.85)
    trung_line(s, GM, TRUNG_A, 28, 0.5)
    trung_line(s, GM, TRUNG_B, 32, 0.55)
    # A': cả làng, sáo, nhị, t'rưng cùng chủ đề; tù và dưới
    line("sao", flute, GM, Q_A, 36, 4, 0.1)
    line("nhi", nhi, GM, Q_A, 36, 4, 0.2, 0.9)
    trung_line(s, GM, Q_A.replace("~", ""), 36, 0.7, 0.3, 4)
    line("ken", horn, GM, Q_A, 36, 3, 0.0, 0.7)
    line("sao", flute, GM, "7:1.5~ 8:.5^ 9:1 8:1 | 7:1 5:.5 6:.5 7:2~ | 8:1!~ 7:.5 6:.5 5:1 3:1 | 5:2.4~\\ r:1.6", 40, 4, 0.1)
    line("nhi", nhi, GM, "7:1.5~ 8:.5^ 9:1 8:1 | 7:1 5:.5 6:.5 7:2~ | 8:1!~ 7:.5 6:.5 5:1 3:1 | 5:2.4~\\ r:1.6", 40, 4, 0.2, 0.8)
    s.pad("day", CHORDS, 0, 0.6, 1500, 0.9)
    for bar in range(44):
        tones, low = sorted(CHORDS[bar]), CHORDS[bar][0] - 12
        quiet = bar in B_RANGE and bar < 24
        for k, (beat, idx, v) in enumerate([(0, 0, 0.8), (0.75, 2, 0.5), (1.5, 1, 0.6), (2, 3, 0.75), (2.75, 2, 0.5), (3.5, 1, 0.55)]):
            if quiet and k % 2:
                continue
            s.bus("nguyet").add(nguyet(tones[idx] + 12, r, v), s.at(bar, beat) + s.human(0.007), 1, 0.4)
        ladder = [t + 12 for t in tones] + [tones[1] + 24]
        for k in range(8):
            if r.random() < 0.3:
                continue
            s.bus("tranh").add(tranh(ladder[[0, 2, 1, 3, 4, 3, 2, 1][k]], r, 0.42 + 0.2 * (k % 4 == 0), 1.6, nhan(0.5, 5.6) if k == 4 and r.random() < 0.5 else None), s.at(bar, k / 2) + s.human(0.008), 1, -0.1 + 0.05 * k)
        mode = GX if bar in B_RANGE else GM
        for beat, m, v in [(0, low, 0.9), (1.5, low, 0.5), (2, low + 7 if (low + 7) % 12 in mode.pcs else low + 12, 0.7)] + ([] if quiet else [(3.5, low + 12, 0.45)]):
            s.bus("bass").add(bass(m, r, v), s.at(bar, beat) + s.human(0.004))
        s.hit("dong", lambda q, v: bronze(q, v, 98), bar, 0, 0.85 if bar % 2 == 0 else 0.55, 0, 0.003)
        if bar % 4 == 2:
            s.hit("dong", lambda q, v: bronze(q, v, 131), bar, 2.5, 0.45, 0.2, 0.003)
    tung = lambda q, v: drum(165 * (1 + 0.01 * q.normal()), q, v, 0.22, 0.12, 0.25, 0.9, 0.2, 0.7)
    tang = lambda q, v: drum(247 * (1 + 0.01 * q.normal()), q, v, 0.13, 0.1, 0.5, 0.6, 0.2, 0.9)
    cai = lambda q, v: big_drum(q, v, 76)
    main = [b for b in range(44) if not 20 <= b < 24]
    s.grid("com", tung, "X..o..x...x.o...|X..o..x...x..o.o", main, 0.22)
    s.grid("com", tang, "..o.x..x.o..x.o.|..o.x..x.o.xx.xo", main, 0.32)
    s.grid("com", tung, "x.....o...x.....", range(20, 24), 0.22)
    s.grid("cai", cai, "x.........o.....", main)
    s.grid("tien", sinh_tien, "o.o.x.o.o.o.x.oo", range(4, 44), -0.5)
    s.grid("go", phach, "x..o..x.....x...", range(44), -0.35)
    s.grid("go", rim, "....o.......o..o", main, 0.45)
    for bar in (7, 15, 23, 35, 43):
        s.roll("com", tang, bar, 3, 1, 0.35, 0.8, 4, 0.3)
    for bar in (4, 12, 20, 28, 36):
        s.gliss("tranh", 55, 86, (GX if bar == 20 else GM).pcs, bar, 0, 0.55, 0.45, 0)
    for bar in (4, 28, 36):
        s.hit("chieng", lambda q, v: cong(196, q, v), bar, 0, 0.7, 0.2)
    levels = {"trung": -19, "sao": -18.5, "bau": -19.5, "nhi": -20.5, "nguyet": -25, "tranh": -27, "bass": -23.5, "day": -27, "dong": -25.5, "com": -24, "cai": -26, "tien": -34, "go": -31.5, "ken": -25, "chieng": -30}
    sends = {"trung": 0.24, "sao": 0.3, "bau": 0.32, "nhi": 0.28, "nguyet": 0.16, "tranh": 0.24, "bass": 0.04, "day": 0.28, "dong": 0.3, "com": 0.18, "cai": 0.14, "tien": 0.16, "go": 0.2, "ken": 0.3, "chieng": 0.3}
    dyn = [(0, 0.9), (3.5, 0.92), (4, 1.0), (19.5, 1.02), (20, 0.8), (27.5, 0.95), (28, 1.0), (35.5, 1.06), (36, 1.15), (42, 1.12), (43.9, 0.92)]
    return mix(s, levels, reverb_ir(1.7, 78, 0.014, 0.6), sends, echo={"sao": (0.75, 0.16, 1), "bau": (1.5, 0.22, 2)}, dynamics=dyn, groups=groups_of(levels))


if __name__ == "__main__":
    out, _, stems = build()
    files = xuat("quang-truong", out, stems)
    print("LUFS", round(lufs(out), 2), "dài", len(out) / SR, files)
