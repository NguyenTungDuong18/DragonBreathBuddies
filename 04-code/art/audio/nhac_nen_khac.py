"""6. Nền cảnh trứng nở (Hatch, 10 giây, dâng dần, không lặp) và 7. Đêm êm (Night, 100 giây, lặp, khi treo máy).
Cả hai đều mang chủ đề của game: Hatch là động cơ ba nốt dâng lên; Night là bản ru chậm."""
import sys
from khuc_hieu import *
from nhac_chung import *

DM = Mode(2, BAC)


def hatch_bed():
    s = Sting(10.0, 81)
    r = s.rng
    # Nhịp tim của quả trứng dồn dần
    at, gap, k = 0.2, 1.25, 0
    while at < 9.1:
        u = min(1.0, at / 9.0)
        s.put("trong", big_drum(r, 0.22 + 0.7 * u ** 1.3, 58 + 6 * u), at, 0.5 + 0.5 * u)
        if u > 0.45:  # nửa sau có tiếng trống con đỡ
            s.put("trong", drum(190, r, 0.35 + 0.4 * u, 0.1, 0.2, 0.5, 0.5), at + gap * 0.5, 0.6)
        at += gap
        gap = max(0.3, gap * 0.86)
    # Dây nền dâng từng bậc
    for t0, ch, v, cut in [(0.0, "D3 A3", 0.45, 900), (2.2, "G3 D4", 0.55, 1200), (4.4, "E3 B3 E4", 0.65, 1600), (6.4, "A3 E4 A4", 0.78, 2200), (8.0, "D3 A3 D4 A4", 0.9, 3000)]:
        s.chord("day", ch, t0, 3.0 if t0 < 8 else 2.0, v, 1.4, cut, 1.4)
    # Động cơ chủ đề (Rê Mi Sol) vang trên đàn tranh, mỗi lần cao hơn và đầy hơn
    for t0, base, v in [(1.0, 62, 0.4), (3.2, 69, 0.55), (5.4, 74, 0.7)]:
        for j, d in enumerate((0, 2, 5)):
            s.put("tranh", tranh(base + d, r, v), t0 + j * 0.42, 1, -0.4 + 0.4 * j)
    s.run("tranh", 57, 93, 6.3, 2.4, 0.5)
    s.phrase("sao", flute, "D6:.8p E6:.6p G6:3.5~", 6.0, 0.42)
    # Gió dâng và chũm chọe đảo ngược về đỉnh
    t = np.arange(int(8.2 * SR)) / SR
    riser = resonator(noise(len(t), r), 300 * 2 ** (4.4 * (t / 8.2) ** 1.5), np.full(len(t), 2.2), float(SR)) * (t / 8.2) ** 2.2
    s.put("gio", norm(riser), 1.0)
    s.put("chieng", cymbal(r, 0.9, 2.8, 1.2)[::-1], 7.0, 0.9)
    s.put("chieng", gong(73.4, r, 0.8, 5.0, 2.2, 0.2), 0.0, 0.7)
    s.put("chieng", gong(98, r, 0.9, 5.0, 2.2, 0.2), 9.4, 0.8)
    return finish(s, {"trong": -20, "day": -22, "tranh": -24, "sao": -21, "gio": -24, "chieng": -26}, {"trong": 0.25, "sao": 0.4, "day": 0.3, "tranh": 0.3, "chieng": 0.4, "gio": 0.1}, HALL, -19)


CH = [D_, D_, G_, AS_, D_, G_, EM_, AS_, D_, D_, BM_, G_, EM_, AS_, D_, D_, G_, D_, EM_, AS_, G_, EM_, AS_, D_, D_]
assert len(CH) == 25


def night():
    s = Song(60, 25, 91)
    r = s.rng
    line = lambda name, fn, text, bar, octave=4, pan=0.0, gain=1.0, **kw: s.line(name, fn, DM.text(text, octave), bar, pan, gain, scale=DM.pcs, **kw)
    line("bau", bau, THEME_Q + " | " + THEME_A, 0, 3, -0.1, 0.8)
    line("sao", flute, "r:4 | 5:2p~ 6:1p 7:1p~ | 5:3p~ r:1 | r:4", 4, 4, 0.1, 0.8)
    line("bau", bau, THEME_Q + " | " + THEME_A, 8, 3, -0.1, 0.8)
    line("nhi", nhi, "r:4 | r:2 7:1p 6:1p | 5:3p~/ r:1 | 3:4p~\\", 12, 3, 0.2, 0.6)
    line("sao", flute, "7:1.5p~ 8:.5p 7:1p 6:1p | 5:2p~ 3:2p_ | 5:4p~ | r:4", 16, 4, 0.1, 0.8)
    line("bau", bau, THEME_HEAD + " r:1 | 5:4~ | r:4 | 5:3~\\ r:1", 20, 3, -0.1, 0.8)
    s.pad("day", CH, 0, 0.55, 1300, 1.6, 1.0)
    s.pad("cao", [[m + 12 for m in c[2:]] for c in CH], 0, 0.3, 1800, 2.2, 1.0)
    for bar in range(25):
        tones = sorted(CH[bar])
        for k, idx in enumerate([0, 2, 1, 3, 2, 1, 3, 2]):
            if r.random() < 0.2:
                continue
            s.bus("tranh").add(tranh(tones[idx % len(tones)] + 12, r, 0.3 + 0.12 * (k % 4 == 0), 2.4), s.at(bar, k / 2) + s.human(0.012), 1, -0.3 + 0.08 * k)
        if bar % 2 == 0:
            s.bus("bass").add(bass(CH[bar][0] - 12, r, 0.5, 3.5), s.at(bar) + 0.01)
    levels = {"bau": -20, "sao": -21, "nhi": -24, "tranh": -25, "day": -24, "cao": -30, "bass": -26}
    sends = {"bau": 0.45, "sao": 0.5, "nhi": 0.45, "tranh": 0.4, "day": 0.35, "cao": 0.5, "bass": 0.06}
    out, solo, _ = mix(s, levels, reverb_ir(3.2, 95, 0.03, 0.5, 0.5, 1.4), sends, master=-20.0, echo={"bau": (2, 0.25, 2), "sao": (1.5, 0.2, 2)}, glue=(-15, 1.5, 0.05, 0.3),
                       dynamics=[(0, 0.9), (8, 1.0), (16, 1.0), (22, 0.92), (24.5, 0.9)])
    return out, solo, {"Mix": out}


if __name__ == "__main__":
    which = sys.argv[1:] or ["hatch", "night"]
    if "hatch" in which:
        y = hatch_bed()
        write_ogg(str(OUT / "nhac-trung-no.ogg"), y, 144)
        print("hatch", len(y) / SR, round(lufs(y), 2))
    if "night" in which:
        out, _, stems = night()
        xuat("dem-em", out, stems)
        print("night", len(out) / SR, round(lufs(out), 2))
