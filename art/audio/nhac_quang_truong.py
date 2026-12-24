"""2. Quảng trường Trống Đồng: ấm, hội hè. Nhịp 100, 32 ô nhịp = 76,8 giây. Sol Bắc (Sol La Đô Rê Mi), đoạn giữa chuyển sang hệ có Fa.
Đàn t'rưng hỏi, sáo đáp; trống đồng giữ phách đầu, trống cơm và sênh tiền chạy nhẹ."""
from phoi import *

BAC_G = [7, 9, 0, 2, 4]
BAC_F = [5, 7, 9, 0, 2]
G, C, AM, DS, EM = notes("D3 G3 D4 G4"), notes("E3 G3 C4 E4"), notes("E3 A3 C4 E4"), notes("D3 A3 D4 G4"), notes("E3 G3 D4 E4")
F, DM = notes("F3 A3 C4 F4"), notes("D3 A3 D4 F4")
CHORDS = [G, C, AM, DS, G, C, DS, G] + [C, G, AM, EM, C, AM, DS, G] + [F, C, DM, C, F, DM, G, DS] + [G, C, EM, AM, C, DS, G, DS]
ROOT = "G2 C3 A2 D3 G2 C3 D3 G2 C3 G2 A2 E2 C3 A2 D3 G2 F2 C3 D3 C3 F2 D3 G2 D3 G2 C3 E2 A2 C3 D3 G2 D3".split()

TRUNG_A = """G4:.5 A4:.5 C5:.5 D5:.5 E5:1 D5:.5 C5:.5 | E5:.5 D5:.25 C5:.25 A4:.5 C5:.5 G4:1.5 A4:.5 | C5:.5 E5:.5 D5:.5 C5:.5 A4:.5 C5:.5 D5:.5 E5:.5 | D5:2 r:1 D5:.5 E5:.5
G5:1 E5:.5 D5:.5 E5:.5 G5:.5 D5:1 | C5:.5 D5:.5 E5:1 D5:.5 C5:.5 A4:1 | D5:.5 C5:.25 A4:.25 G4:.5 A4:.5 C5:.5 D5:.5 A4:1 | G4:2 r:2"""
SAO_1 = """E5:1.5~ G5:.5 A5:1 G5:.5^ E5:.5 | D5:.5 E5:.5 G5:2~ r:1 | C6:1^ A5:.5 G5:.5 A5:.5 C6:.5 G5:1 | E5:2.4~ r:.6 G5:.5' A5:.5
C6:1.5~/ D6:.5 C6:.5 A5:.5 G5:1 | A5:.5m G5:.5 E5:.5 D5:.5 E5:1 G5:1 | D5:.5 E5:.5 G5:.5 A5:.5 D5:1.5~ E5:.5 | G5:2.6~\\ r:1.4"""
BAU_2 = "A4:1.5~ C5:.5_ A4:1_ G4:1_ | G4:.5 A4:.5_ C5:2~_ r:1 | D5:1.5~ C5:.5_ A4:1 F4:1_ | G4:3~ r:1"
SAO_2 = "C6:1~ A5:.5 F5:.5 G5:.5 A5:.5 C6:1 | D6:1.5~/ C6:.5 A5:.5m G5:.5 F5:1 | G5:.5' A5:.5 C6:.5 D6:.5 G5:1~ A5:.5 G5:.5 | D5:1 E5:.5 G5:.5 A5:1.4~ r:.6"
SAO_3 = """G5:1! A5:.5 C6:.5 D6:1~ C6:.5 A5:.5 | C6:.5^ A5:.5 G5:1 E5:.5 G5:.5 A5:1 | D6:1~/ C6:.5 A5:.5 G5:1 E5:.5 G5:.5 | A5:2.5~ r:.5 A5:.5' C6:.5
E6:1!~ D6:.5 C6:.5 A5:.5m G5:.5 C6:1 | D6:.5 C6:.5 A5:.5 G5:.5 A5:1 D5:.5 E5:.5 | G5:3~\\ r:1 | r:4"""


def trung_line(s, text, bar, vel=0.8, pan=-0.3, up=0):
    events, _ = parse(text)
    for beat, d, m, _f in events:
        s.bus("trung").add(trung(m + up, s.rng, vel * (0.85 + 0.2 * s.rng.random())), s.at(bar, beat) + s.human(0.006), 1, pan)
        if d >= 1.0:  # nốt dài: vê hai dùi
            for k in range(1, int(d * 4)):
                s.bus("trung").add(trung(m + up, s.rng, vel * 0.42 * (1 - 0.1 * k)), s.at(bar, beat + k / 4) + s.human(0.008), 1, pan + 0.08 * (-1) ** k)


def build():
    s = Song(100, 32, 21)
    r = s.rng
    trung_line(s, TRUNG_A, 0)
    trung_line(s, "r:4 | r:2 E5:.25 D5:.25 C5:.5 D5:1 | r:4 | r:2 G4:.5 A4:.5 C5:.5 D5:.5 | r:4 | r:4 | r:4 | r:2 D5:.5 E5:.5 G5:1", 8, 0.55)
    trung_line(s, TRUNG_A, 24, 0.6)
    s.line("sao", flute, SAO_1, 8, 0.1, scale=BAC_G)
    s.line("bau", bau, BAU_2, 16, 0.15, scale=BAC_F)
    s.line("sao", flute, SAO_2, 20, 0.1, scale=BAC_F)
    s.line("sao", flute, SAO_3, 24, 0.1, scale=BAC_G)
    s.pad("day", CHORDS, 0, 0.6, 1500, 0.9)
    for bar in range(32):
        tones, low = sorted(CHORDS[bar]), note(ROOT[bar])
        quiet = 16 <= bar < 20
        for k, (beat, idx, v) in enumerate([(0, 0, 0.8), (0.75, 2, 0.5), (1.5, 1, 0.6), (2, 3, 0.75), (2.75, 2, 0.5), (3.5, 1, 0.55)]):
            if quiet and k % 2:
                continue
            s.bus("nguyet").add(nguyet(tones[idx] + 12, r, v), s.at(bar, beat) + s.human(0.007), 1, 0.4)
        ladder = [t + 12 for t in tones] + [tones[1] + 24]
        for k in range(8):
            if r.random() < 0.3:
                continue
            s.bus("tranh").add(tranh(ladder[[0, 2, 1, 3, 4, 3, 2, 1][k]], r, 0.42 + 0.2 * (k % 4 == 0), 1.6, nhan(0.5, 5.6) if k == 4 and r.random() < 0.5 else None), s.at(bar, k / 2) + s.human(0.008), 1, -0.1 + 0.05 * k)
        for beat, m, v in [(0, low, 0.9), (1.5, low, 0.5), (2, low + 7 if (low + 7) % 12 in BAC_G + [5] else low + 12, 0.7)] + ([] if quiet else [(3.5, low + 12, 0.45)]):
            s.bus("bass").add(bass(m, r, v), s.at(bar, beat) + s.human(0.004))
        s.hit("dong", lambda q, v: bronze(q, v, 98), bar, 0, 0.85 if bar % 2 == 0 else 0.55, 0, 0.003)
        if bar % 4 == 2:
            s.hit("dong", lambda q, v: bronze(q, v, 131), bar, 2.5, 0.45, 0.2, 0.003)
    tung = lambda q, v: drum(165 * (1 + 0.01 * q.normal()), q, v, 0.22, 0.12, 0.25, 0.9, 0.2, 0.7)
    tang = lambda q, v: drum(247 * (1 + 0.01 * q.normal()), q, v, 0.13, 0.1, 0.5, 0.6, 0.2, 0.9)
    cai = lambda q, v: big_drum(q, v, 76)
    main = [b for b in range(32) if not 16 <= b < 20]
    s.grid("com", tung, "X..o..x...x.o...|X..o..x...x..o.o", main, 0.22)
    s.grid("com", tang, "..o.x..x.o..x.o.|..o.x..x.o.xx.xo", main, 0.32)
    s.grid("com", tung, "x.....o...x.....", range(16, 20), 0.22)
    s.grid("cai", cai, "x.........o.....", main)
    s.grid("tien", sinh_tien, "o.o.x.o.o.o.x.oo", range(4, 32), -0.5)
    s.grid("go", phach, "x..o..x.....x...", range(32), -0.35)
    s.grid("go", rim, "....o.......o..o", main, 0.45)
    for bar in (7, 15, 23, 31):
        s.roll("com", tang, bar, 3, 1, 0.35, 0.8, 4, 0.3)
    for bar in (8, 20, 24):
        s.gliss("tranh", 55, 86, BAC_G if bar != 20 else BAC_F, bar, 0, 0.55, 0.45, 0)
    levels = {"trung": -19, "sao": -18.5, "bau": -19.5, "nguyet": -25, "tranh": -27, "bass": -23.5, "day": -27, "dong": -25.5, "com": -24, "cai": -26, "tien": -34, "go": -31.5}
    sends = {"trung": 0.24, "sao": 0.3, "bau": 0.32, "nguyet": 0.16, "tranh": 0.24, "bass": 0.04, "day": 0.28, "dong": 0.3, "com": 0.18, "cai": 0.14, "tien": 0.16, "go": 0.2}
    return mix(s, levels, reverb_ir(1.7, 78, 0.014, 0.6), sends, echo={"sao": (0.75, 0.16, 1), "bau": (1.5, 0.22, 2)},
               dynamics=[(0, 0.92), (7.5, 0.92), (8, 1.0), (15.5, 1.0), (16, 0.8), (20, 0.95), (23.5, 1.0), (24, 1.1), (30, 1.08), (31.5, 0.9)])


if __name__ == "__main__":
    out, _ = build()
    write_ogg("out/nhac-quang-truong.ogg", out, 128)
