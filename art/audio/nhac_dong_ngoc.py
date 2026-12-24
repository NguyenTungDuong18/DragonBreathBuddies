"""3. Động Ngọc (Cave): huyền bí mà không đáng sợ. Nhịp 60, 30 ô nhịp = 120 giây, La Nam rồi La Oán ở đoạn giữa.
Cùng chủ đề của game, chậm và thưa: đàn bầu nêu lên như tiếng vọng. Đàn đá vọng qua lại hai vách, tiêu trầm, giọt nước rơi đúng thang âm.
Bố cục: Mở (4) - A (8) - B Oán (8) - A' (6) - Kết (4). Một file (hang chỉ cần một lớp)."""
from nhac_chung import *

AN, AO = Mode(9, NAM), Mode(9, OAN)
AM_, C_, D_, EM_, G_, F_ = notes("A2 E3 A3 C4"), notes("G2 G3 C4 E4"), notes("D3 A3 D4 E4"), notes("E3 G3 D4 E4"), notes("G2 D3 G3 A3"), notes("F2 C3 A3 E4")
CHORDS = [AM_, AM_, F_, F_] + [AM_, AM_, F_, F_, C_, C_, D_, D_] + [AM_, F_, C_, D_, AM_, F_, EM_, EM_] + [AM_, F_, C_, D_, EM_, AM_] + [AM_, AM_, F_, F_]
assert len(CHORDS) == 30

DA = """0:1.5 4:.5 3:2 | r:1 2:.5 3:.5 4:2 | r:4 | r:2 7:.5 4:1.5 | r:1 4:1 3:.5 2:1.5 | r:4 | 0:.5 3:.5 4:1 8:2 | r:4"""
TIEU = "r:1 1:1p 3:2~/ | 2:.5 3:.5 5:2.5~ r:.5 | 3:1 2:.5 1:.5^ 0:2~ | 1:3~\\ r:1"
TIEU_2 = "r:2 0:1 1:1 | 3:2.5~ 5:.5^ 3:1 | 2:1 1:3~\\"


def build():
    s = Song(60, 30, 31)
    r = s.rng
    line = lambda name, fn, mode, text, bar, octave=4, pan=0.0, gain=1.0, **kw: s.line(name, fn, mode.text(text, octave), bar, pan, gain, scale=mode.pcs, **kw)
    events, _ = parse(AN.text(DA, 4))
    for k, (beat, d, m, _f) in enumerate(events):  # mở: đàn đá gọi nhau giữa hai vách
        pan = 0.55 * (-1) ** (k // 3)
        s.bus("da").add(dan_da(m, r, 0.75), s.at(0, beat) + s.human(0.012), 1, pan)
        if r.random() < 0.35:
            s.bus("da").add(dan_da(m - 12, r, 0.45), s.at(0, beat) + 0.02, 1, pan)
    # A: bầu nêu chủ đề như tiếng vọng, tiêu trả lời
    line("bau", bau, AN, "r:2 5:2_ | 8:3~/ r:1 | r:4 | 5:1.5~ 7:.5_ 6:2~", 4, 3, -0.1)
    line("bau", bau, AN, THEME_Q + " | " + THEME_A, 8, 3, -0.1)
    line("tieu", flute, AN, TIEU, 12, 3, 0.15, low=True, breath=1.5)
    # B: Oán, bầu nức nở, tiêu trầm, đàn đá thưa
    line("bau", bau, AO, "5:1.5~/ 7:.5_ 8:2~ | r:1 8:1_ 6:.5 5:1.5~ | 3:1 5:1_ 6:1.5~ 5:.5_ | 6:3.5~\\ r:.5", 20, 3, -0.1)
    line("tieu", flute, AO, "r:2 3:1 5:1~ | 6:2.5~ 5:.5^ 3:1 | 2:1 3:1_ 5:2~/ | 3:3~\\ r:1", 24, 3, 0.15, low=True, breath=1.6)
    for bar in (20, 22, 24, 26):
        for k, (beat, deg) in enumerate([(0, 5), (1.5, 7), (3, 6)]):
            s.bus("da").add(dan_da(AO.midi(deg, 4), r, 0.5), s.at(bar, beat) + s.human(0.02), 1, 0.5 * (-1) ** k)
    # A': chủ đề trở lại có tù và trầm (xa) và nhị khóc nhẹ
    line("bau", bau, AN, THEME_Q + " | " + THEME_A, 28, 3, -0.1)
    line("nhi", nhi, AN, "r:4 | r:2 7:.5p 6:.5p 5:1p~ | 7:3p~/ r:1 | 5:4p~\\", 28, 3, 0.2, 0.5)
    line("ken", horn, AN, "0:4~ | 0:4~", 28, 2, 0.0, 0.5)
    line("tieu", flute, AN, TIEU_2, 32, 3, 0.15, low=True, breath=1.5)
    # Kết: bầu nhắc động cơ chủ đề rồi tan vào hang
    line("bau", bau, AN, THEME_HEAD + " r:1 | 5:3~ r:1 | r:4 | r:4", 38, 3, -0.1, 0.8)
    s.pad("day", CHORDS, 0, 0.6, 1000, 2.2, 1.0)
    s.pad("cao", [[m + 24 for m in c[2:]] for c in CHORDS], 0, 0.35, 1900, 2.6, 1.0)
    for bar in range(0, 30, 2):
        s.hit("cong", lambda q, v: gong(55, q, v, 7.0, 3.0, 0.5), bar, 0, 0.6 if bar % 4 == 0 else 0.35, 0.0)
        s.bus("bass").add(bass(CHORDS[bar][0], r, 0.6, 3.0), s.at(bar) + 0.01)
    for bar in range(30):  # nhịp tim của hang
        quiet = bar < 4 or bar >= 26
        s.hit("trong", lambda q, v: big_drum(q, v, 70), bar, 0, 0.4 if quiet else 0.55, 0)
        s.hit("trong", lambda q, v: big_drum(q, v, 70), bar, 0.5, 0.2 if quiet else 0.32, 0)
        if bar % 2:
            s.hit("go", lambda q, v: rim(q, v, 820), bar, 2.75, 0.4, -0.6)
            s.hit("go", lambda q, v: rim(q, v, 820), bar, 3.25, 0.25, 0.6)
    for _ in range(46):
        m = r.choice([81, 84, 86, 88, 91, 93])
        s.bus("nuoc").add(drop_sound(r, hz(m) / 1.25, r.uniform(0.25, 0.9)), r.uniform(0, s.seconds), 1, r.uniform(-0.85, 0.85))
    for bar in (3, 7, 11, 15, 19, 23, 27):
        for k, m in enumerate([m for m in range(81, 104) if m % 12 in (AO if 20 <= bar < 28 else AN).pcs][: 7 + bar % 3]):
            s.bus("sao_bang").add(bell(m, r, 0.35, 2.5), s.at(bar, 1.5 + 0.13 * k) + s.human(0.01), 1, -0.7 + 0.2 * k)
    levels = {"da": -19, "bau": -19.5, "tieu": -19.5, "nhi": -24, "ken": -29, "day": -25.5, "cao": -31, "cong": -27, "bass": -26, "trong": -26, "go": -34, "nuoc": -31, "sao_bang": -30}
    sends = {"da": 0.55, "bau": 0.5, "tieu": 0.5, "nhi": 0.5, "ken": 0.5, "day": 0.35, "cao": 0.5, "cong": 0.4, "bass": 0.08, "trong": 0.25, "go": 0.7, "nuoc": 0.8, "sao_bang": 0.7}
    levels = {k: v for k, v in levels.items() if k in s.stems}
    out, solo, _ = mix(s, levels, reverb_ir(4.2, 79, 0.035, 0.55, 0.6, 1.8), sends, master=-18.0, echo={"da": (1.5, 0.4, 3), "nuoc": (0.75, 0.45, 3), "bau": (2, 0.25, 2), "tieu": (1.5, 0.22, 2)}, glue=(-13, 1.4, 0.05, 0.4),
                       dynamics=[(0, 0.88), (4, 0.95), (12, 1.0), (19.5, 0.97), (20, 1.05), (27.5, 1.1), (28, 1.0), (30, 0.88)])
    return out, solo, {"Mix": out}


if __name__ == "__main__":
    out, _, stems = build()
    files = xuat("dong-ngoc", out, stems)
    print("LUFS", round(lufs(out), 2), "dài", len(out) / SR, files)
