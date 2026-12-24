"""5. Khúc hiệu: lên Trưởng thành (nổ đúng giây 3,1 như hiệu ứng Ascend), trứng lộ diện năm độ hiếm (HatchReveal_*), lên cấp, Hợp Hơi. Rê Bắc.
Mọi khúc đều chứa động cơ chủ đề của game (5-6-7: Rê Mi Sol) ở dạng nào đó."""
import sys
from phoi import *

S = Mode(2, BAC).pcs  # Rê Bắc


class Sting(Song):
    """Khúc ngắn đặt nốt theo giây, không lặp."""

    def __init__(self, seconds, seed):
        super().__init__(60, 1, seed)
        self.seconds = seconds
        self.length = seconds

    def put(self, name, y, at, gain=1.0, pan=0.0):
        self.bus(name).add(y, at, gain, pan)

    def phrase(self, name, fn, text, at, spb, pan=0.0, gain=1.0, **kw):
        events, beats = parse(text)
        self.put(name, fn(events, spb, beats * spb + 1.5, S, seed=int(self.rng.integers(1e6)), late=0.1, **kw), max(0, at - 0.1) if at >= 0.1 else 0, gain, pan)

    def chord(self, name, text, at, sec, vel=0.8, attack=0.1, cutoff=2600, release=1.2):
        for m in notes(text):
            self.put(name, strings(m, sec, self.rng, vel, attack, release, cutoff), at)

    def run(self, name, lo, hi, at, sec, vel=0.6, maker=tranh):
        ms = [m for m in range(lo, hi + 1) if m % 12 in S]
        for k, m in enumerate(ms):
            u = k / len(ms)
            self.put(name, maker(m, self.rng, vel * (0.5 + 0.5 * u)), at + sec * u, 1, -0.5 + u)


def finish(s, levels, sends, room, loud):
    pad = int(0.05 * SR)
    dry = wet = 0
    for name, target in levels.items():
        x = s.stems[name].buf[: int(s.length * SR)]
        x = hp(x, 40) * db(target - lufs(x))
        dry = dry + x
        wet = wet + x * sends.get(name, 0.25)
    space = np.stack([fftconvolve(hp(wet, 170)[:, c], room[:, c])[: len(wet)] for c in range(2)], axis=1)
    out = shelf(dry + space, 3200, 2.5)
    t = np.arange(len(out)) / SR
    out *= np.clip((s.length - t) / min(1.2, s.length * 0.35), 0, 1)[:, None] ** 1.5
    for _ in range(3):
        out = out * db(loud - lufs(out))
        out = limit(out, -2.3)
    return fade(out, 0.001, 0.05)


HALL = reverb_ir(2.6, 91)
ROOM = reverb_ir(1.4, 92, 0.012, 0.65)


def ascend():
    s = Sting(8.2, 41)
    r = s.rng
    hit = 3.1
    # Dâng lên: trống dồn nhanh dần, dây kéo cao dần, tù và gọi ba nốt
    at, gap = 0.0, 0.5
    while at < hit - 0.05:
        u = at / hit
        s.put("trong", war_drums(r, 0.3 + 0.55 * u, 74), at, 0.4 + 0.6 * u)
        gap = 0.42 * (1 - u) + 0.075
        at += gap
    for k, (chord, t0) in enumerate([("D3 A3", 0.0), ("E3 B3", 0.9), ("G3 D4", 1.7), ("A3 E4", 2.4)]):
        s.chord("day", chord, t0, 0.95 if k < 3 else 0.75, 0.55 + 0.13 * k, 0.35, 1500 + 500 * k, 0.4)
    s.phrase("ken", horn, "D4:1 E4:1 G4:1 A4:1.2!", 0.55, 0.6, players=3)
    s.run("tranh", 50, 90, 1.2, 1.85, 0.6)
    t = np.arange(int(1.6 * SR)) / SR
    riser = resonator(noise(len(t), r), 400 * 2 ** (3.2 * t / 1.6), np.full(len(t), 2.0), float(SR)) * (t / 1.6) ** 2
    s.put("gio", norm(riser), hit - 1.6)
    # Nổ
    s.put("no", war_drums(r, 1.0, 62, 6), hit)
    s.put("no", bronze(r, 1.0, 73), hit, 0.8)
    s.put("chieng", gong(73.4, r, 1.0, 5.5, 2.4, 0.2), hit)
    s.put("chieng", cymbal(r, 1.0, 3.5, 1.5), hit, 0.8)
    s.chord("day2", "D3 A3 D4 A4 D5", hit, 1.35, 0.95, 0.05, 3600, 0.3)
    s.chord("day2", "G2 G3 B3 D4 B4", hit + 1.4, 0.75, 0.95, 0.05, 3600, 0.3)
    s.chord("day2", "D3 A3 D4 A4 D5", hit + 2.2, 1.9, 1.0, 0.05, 3800, 1.0)
    s.phrase("ken2", horn, "D4:1.5! A4:1.5! B4:.75 A4:.75 D5:3!~", hit, 0.42, players=4)
    s.phrase("ken2", horn, "D3:3! G3:1.5 D3:3.5!", hit, 0.42, players=3)
    s.phrase("sao", flute, "D6:.5! E6:.25 G6:.25 A6:2!~ G6:.5^ E6:.5 D6:3!~", hit + 0.42, 0.34)
    for beat in (1.4, 1.75, 2.0, 2.2):
        s.put("no", war_drums(r, 0.95 if beat == 2.2 else 0.6, 70), hit + beat, 0.8)
    s.run("tranh2", 62, 93, hit + 2.2, 0.8, 0.55)
    return finish(s, {"trong": -19, "day": -23, "ken": -22, "tranh": -25, "gio": -25, "no": -16, "chieng": -21, "day2": -20, "ken2": -18.5, "sao": -19.5, "tranh2": -27},
                  {"trong": 0.2, "no": 0.22, "ken2": 0.35, "sao": 0.4, "day2": 0.3, "gio": 0.1}, HALL, -14)


def hatch(rank):
    """rank 1..5. Cùng một nét nhạc, càng hiếm càng nhiều nhạc cụ và lên cao hơn."""
    s = Sting([1.7, 2.3, 3.0, 4.2, 5.6][rank - 1], 50 + rank)
    r = s.rng
    tune = [("A5", 0), ("B5", 0.11), ("D6", 0.22), ("E6", 0.33), ("A6", 0.46)][: 3 if rank < 3 else 5]
    for name, at in tune:
        s.put("chuong", bell(note(name), r, 0.75, 2.2), at, 1, r.uniform(-0.4, 0.4))
        s.put("trung", trung(note(name) - 12, r, 0.8), at)
    levels = {"chuong": -21, "trung": -22}
    if rank >= 2:
        s.run("tranh", 62, 86 + 2 * rank, 0.1, 0.45, 0.6)
        levels["tranh"] = -24
    if rank >= 3:
        s.phrase("sao", flute, {3: "D6:.5' E6:.5 A5:.5^ B5:.5 D6:2.4~", 4: "D6:.5' E6:.5 G6:1~ E6:.5m D6:.5 E6:3!~", 5: "D6:.5' E6:.5 G6:1~ A6:1! G6:.5 E6:.5 G6:1^ A6:4!~"}[rank], 0.42, 0.36)
        s.put("trong", big_drum(r, 0.8, 74), 0.42)
        levels.update({"sao": -18.5, "trong": -23})
    if rank >= 4:
        s.put("trong", war_drums(r, 0.95, 72), 0.0)
        for k in range(6):
            s.put("trong", war_drums(r, 0.3 + 0.1 * k, 78, 3), 1.0 + 0.09 * k, 0.6)
        s.put("trong", war_drums(r, 1.0, 68), 1.56)
        s.put("chieng", gong(98, r, 0.9, 4.0, 1.8), 1.56 if rank == 4 else 0.0)
        s.put("chieng", cymbal(r, 0.8), 1.56, 0.7)
        s.chord("day", "D3 A3 D4 A4", 0.42, 1.1, 0.7, 0.15, 2600, 0.3)
        s.chord("day", "G3 B3 D4 G4" if rank == 4 else "G2 D3 B3 G4", 1.56, 1.0, 0.85, 0.08, 3000, 0.4)
        s.phrase("ken", horn, "D4:1 A4:1.1 B4:1! A4:1 D5:2!~", 0.42, 0.54, players=3)
        levels.update({"chieng": -23, "day": -22, "ken": -21, "trong": -19.5})
    if rank == 5:  # Thần thoại: cầu vồng chuông chạy suốt và hợp âm cuối bay lên
        s.chord("day", "D3 A3 D4 A4 D5 E5", 2.6, 1.8, 1.0, 0.08, 3600, 1.0)
        s.put("trong", war_drums(r, 1.0, 62, 6), 2.6)
        s.put("chieng", gong(73.4, r, 1.0, 3.0, 2.0), 2.6)
        ms = [m for m in range(81, 106) if m % 12 in S]
        for k in range(26):
            s.put("cau_vong", bell(ms[(k * 3) % len(ms)], r, 0.35 + 0.3 * r.random(), 1.6), 1.2 + 0.11 * k, 1, 0.8 * np.sin(k))
        s.run("tranh", 57, 93, 2.0, 0.6, 0.7)
        levels["cau_vong"] = -25
    return finish(s, levels, {"chuong": 0.35, "sao": 0.38, "ken": 0.35, "day": 0.3, "cau_vong": 0.5}, HALL if rank > 3 else ROOM, [-18, -17, -16, -15, -14.5][rank - 1])


def level_up():
    s = Sting(2.0, 61)
    r = s.rng
    for name, at, v in [("D5", 0, .7), ("A5", 0.1, .75), ("B5", 0.2, .8), ("E6", 0.32, .95)]:
        s.put("nguyet", nguyet(note(name) - 12, r, v), at)
        s.put("chuong", bell(note(name), r, v * 0.8, 1.8), at)
    s.phrase("sao", flute, "A5:.5' B5:.5 E6:2~", 0.1, 0.22)
    s.put("trong", big_drum(r, 0.7, 80), 0.0)
    s.put("trong", big_drum(r, 0.9, 80), 0.32)
    s.put("tien", sinh_tien(r, 0.9), 0.32)
    return finish(s, {"nguyet": -22, "chuong": -21, "sao": -19, "trong": -22, "tien": -30}, {"sao": 0.3, "chuong": 0.35}, ROOM, -16)


def fusion():
    """Hai hơi thở quyện vào nhau (bầu và sáo cùng trượt về một nốt), rồi trống và tù và bung ở giây 0,4."""
    s = Sting(3.2, 71)
    r = s.rng
    s.phrase("bau", bau, "D4:.9 A4:2_~", 0.0, 0.36)
    s.phrase("sao", flute, "E5:.5/ G5:.45 A5:.6! B5:.5 D6:2.4!~", 0.0, 0.36)
    s.run("tranh", 57, 86, 0.02, 0.36, 0.7)
    s.put("trong", war_drums(r, 1.0, 68, 5), 0.4)
    s.put("trong", war_drums(r, 0.6, 76, 3), 0.76, 0.7)
    s.put("trong", war_drums(r, 0.9, 70), 1.12, 0.9)
    s.put("chieng", cymbal(r, 0.9), 0.4)
    s.put("chieng", gong(98, r, 0.8, 2.6, 1.5), 0.4)
    s.phrase("ken", horn, "D4:1! G4:1! A4:3!~", 0.4, 0.36, players=3)
    s.chord("day", "D3 A3 D4 A4", 0.4, 1.4, 0.85, 0.05, 3000, 0.8)
    return finish(s, {"bau": -21, "sao": -20, "tranh": -24, "trong": -17, "chieng": -23, "ken": -20, "day": -23}, {"sao": 0.35, "ken": 0.3, "trong": 0.2}, HALL, -14.5)


MAKE = {"StingAscend": ascend, "StingLevelUp": level_up, "StingFusion": fusion}
for _i, _n in enumerate(["Common", "Rare", "Epic", "Legendary", "Mythic"], start=1):
    MAKE["HatchReveal_" + _n] = (lambda k: lambda: hatch(k))(_i)

if __name__ == "__main__":
    for name in sys.argv[1:] or MAKE:
        y = MAKE[name]()
        write_ogg(f"out/{name}.ogg", y, 128)
        print(name, round(len(y) / SR, 2), "giây", round(lufs(y), 1), "LUFS")
