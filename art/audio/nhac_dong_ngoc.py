"""3. Động Ngọc: huyền bí mà không đáng sợ. Nhịp 60, 20 ô nhịp = 80 giây, La Nam (La Đô Rê Mi Sol).
Đàn đá vọng qua lại hai vách, đàn bầu nức nở, tiêu trầm, giọt nước rơi đúng vào thang âm."""
from phoi import *

NAM_A = [9, 0, 2, 4, 7]
AM, C, D, EM, G, F = notes("A2 E3 A3 C4"), notes("G2 G3 C4 E4"), notes("D3 A3 D4 E4"), notes("E3 G3 D4 E4"), notes("G2 D3 G3 A3"), notes("F2 C3 A3 E4")
CHORDS = [AM, AM, F, F, C, C, D, D, AM, AM, F, C, D, D, EM, EM, F, F, G, EM]
DA = """A4:1.5 E5:.5 D5:2 | r:1 C5:.5 D5:.5 E5:2 | r:4 | r:2 G5:.5 E5:1.5 | r:1 E5:1 D5:.5 C5:1.5 | r:4 | A4:.5 D5:.5 E5:1 A5:2 | r:4
A4:1.5 E5:.5 G5:2 | r:4 | C5:1 E5:1 G5:.5 A5:1.5 | r:4 | D5:.5 E5:.5 A5:3 | r:2 G5:1 E5:1 | r:4 | r:1 D5:.5 E5:.5 G5:2 | C6:1.5 A5:.5 E5:2 | r:4 | D5:1 E5:1 G5:2 | E5:1.5 D5:.5 C5:.5 D5:1.5"""
BAU_1 = "r:2 A3:2 | E4:3~/ D4:1_ | C4:1_ D4:1_ E4:2~ | r:2 G4:1 E4:1_ | A4:3.5~/ r:.5"
BAU_2 = "r:1 E4:1 G4:2~_ | A4:2~ C5:1_ A4:1_ | G4:1_ E4:2.5~_ r:.5 | r:2 D4:1 E4:1_ | A4:4~ | G4:1.5_ E4:2~_ r:.5"
TIEU = "r:1 E4:1p A4:2~/ | G4:.5 A4:.5 C5:2.5~ r:.5 | A4:1 G4:.5 E4:.5^ D4:2~ | E4:3~\\ r:1"
TIEU_2 = "r:2 D4:1 E4:1 | A4:2.5~ C5:.5^ A4:1 | G4:1 E4:3~\\"


def build():
    s = Song(60, 20, 31)
    r = s.rng
    events, _ = parse(DA)
    for k, (beat, d, m, _f) in enumerate(events):
        pan = 0.55 * (-1) ** (k // 3)
        s.bus("da").add(dan_da(m, r, 0.75), s.at(0, beat) + s.human(0.012), 1, pan)
        if r.random() < 0.35:
            s.bus("da").add(dan_da(m - 12, r, 0.45), s.at(0, beat) + 0.02, 1, pan)
    s.line("bau", bau, BAU_1, 2, -0.1, scale=NAM_A)
    s.line("bau", bau, BAU_2, 13, -0.1, scale=NAM_A)
    s.line("tieu", flute, TIEU, 8, 0.15, scale=NAM_A, low=True, breath=1.5)
    s.line("tieu", flute, TIEU_2, 17, 0.15, scale=NAM_A, low=True, breath=1.5)
    s.pad("day", CHORDS, 0, 0.6, 1000, 2.2, 1.0)
    s.pad("cao", [[m + 24 for m in c[2:]] for c in CHORDS], 0, 0.35, 1900, 2.6, 1.0)
    for bar in range(0, 20, 2):
        s.hit("cong", lambda q, v: gong(55, q, v, 7.0, 3.0, 0.5), bar, 0, 0.6 if bar % 4 == 0 else 0.35, 0.0)
        s.bus("bass").add(bass({57: 33, 55: 31, 62: 38, 64: 40, 53: 29}.get(CHORDS[bar][0] + (12 if CHORDS[bar][0] < 50 else 0), 33) + 12, r, 0.6, 3.0), s.at(bar) + 0.01)
    # Nhịp tim rất nhẹ của hang: trống trầm và gõ đá nhỏ
    for bar in range(20):
        s.hit("trong", lambda q, v: big_drum(q, v, 70), bar, 0, 0.55, 0)
        s.hit("trong", lambda q, v: big_drum(q, v, 70), bar, 0.5, 0.32, 0)
        if bar % 2:
            s.hit("go", lambda q, v: rim(q, v, 820), bar, 2.75, 0.4, -0.6)
            s.hit("go", lambda q, v: rim(q, v, 820), bar, 3.25, 0.25, 0.6)
    for _ in range(34):
        m = r.choice([81, 84, 86, 88, 91, 93])
        s.bus("nuoc").add(drop_sound(r, hz(m) / 1.25, r.uniform(0.25, 0.9)), r.uniform(0, s.seconds), 1, r.uniform(-0.85, 0.85))
    for bar in (3, 7, 11, 15, 19):
        for k, m in enumerate([m for m in range(81, 104) if m % 12 in NAM_A][: 7 + bar % 3]):
            s.bus("sao_bang").add(bell(m, r, 0.35, 2.5), s.at(bar, 1.5 + 0.13 * k) + s.human(0.01), 1, -0.7 + 0.2 * k)
    levels = {"da": -19, "bau": -19.5, "tieu": -19.5, "day": -25.5, "cao": -31, "cong": -27, "bass": -26, "trong": -26, "go": -34, "nuoc": -31, "sao_bang": -30}
    sends = {"da": 0.55, "bau": 0.5, "tieu": 0.5, "day": 0.35, "cao": 0.5, "cong": 0.4, "bass": 0.08, "trong": 0.25, "go": 0.7, "nuoc": 0.8, "sao_bang": 0.7}
    return mix(s, levels, reverb_ir(4.2, 79, 0.035, 0.55, 0.6, 1.8), sends, master=-17.0, echo={"da": (1.5, 0.4, 3), "nuoc": (0.75, 0.45, 3), "bau": (2, 0.25, 2), "tieu": (1.5, 0.22, 2)}, glue=(-13, 1.4, 0.05, 0.4),
               dynamics=[(0, 0.9), (4, 1.0), (8, 0.95), (12, 1.05), (17, 1.1), (19, 0.95)])


if __name__ == "__main__":
    out, _ = build()
    write_ogg("out/nhac-dong-ngoc.ogg", out, 128)
