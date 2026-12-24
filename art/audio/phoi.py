"""Phối khí: dàn nhạc cụ thành từng lớp, cân độ to theo số đo LUFS, vang, rồi hoàn thiện bản lặp liền mạch."""
from instruments import *


class Song:
    def __init__(self, bpm, bars, seed):
        self.spb = 60.0 / bpm
        self.bars = bars
        self.seconds = bars * 4 * self.spb
        assert abs(self.seconds * SR - round(self.seconds * SR)) < 1e-6
        self.rng = rng_of(seed)
        self.stems = {}
        self.cache = {}

    def bus(self, name):
        if name not in self.stems:
            self.stems[name] = Bus(self.seconds)
        return self.stems[name]

    def at(self, bar, beat=0.0):
        return (bar * 4 + beat) * self.spb

    def human(self, amount=0.006):
        return self.rng.normal(0, amount)

    def hit(self, name, maker, bar, beat, vel, pan=0.0, loose=0.004, variants=3):
        """Gõ một tiếng; mỗi mức mạnh nhẹ có vài bản khác nhau để không lặp y hệt."""
        level = max(0.15, min(1.0, round(vel * 8) / 8))
        bank = self.cache.setdefault((name, maker), {})
        takes = bank.setdefault(level, [])
        if len(takes) < variants:
            takes.append(maker(self.rng, level))
            y = takes[-1]
        else:
            y = takes[self.rng.integers(len(takes))]
        self.bus(name).add(y, self.at(bar, beat) + self.human(loose), 0.94 + 0.12 * self.rng.random(), pan)

    def grid(self, name, maker, pattern, bars, pan=0.0, gain=1.0, loose=0.004):
        """pattern: chuỗi 16 ô mỗi ô nhịp (X mạnh, x vừa, o nhẹ, . nghỉ); nhiều ô nhịp thì cách nhau bằng '|'."""
        cells = [p.replace(" ", "") for p in pattern.split("|")]
        for i, bar in enumerate(bars):
            cell = cells[i % len(cells)]
            for k, c in enumerate(cell):
                if c in "Xxo":
                    vel = {"X": 1.0, "x": 0.72, "o": 0.42}[c] * gain
                    self.hit(name, maker, bar, k * 4 / len(cell), vel, pan, loose)

    def roll(self, name, maker, bar, beat, beats, v0, v1, per_beat=4, pan=0.0):
        count = int(beats * per_beat)
        for k in range(count):
            self.hit(name, maker, bar, beat + k / per_beat, v0 + (v1 - v0) * k / max(1, count - 1), pan, 0.005)

    def line(self, name, fn, text, bar, pan=0.0, gain=1.0, late=0.0, **kw):
        """Một câu nhạc liền hơi, bắt đầu ở ô nhịp `bar`."""
        events, beats = parse(text)
        lead_in = 0.2
        shifted = [(b, d, m, f) for b, d, m, f in events]
        y = fn(shifted, self.spb, beats * self.spb + 3.0, kw.pop("scale"), seed=int(self.rng.integers(1e6)), late=lead_in + late, **kw)
        self.bus(name).add(y, self.at(bar) - lead_in, gain, pan)

    def pad(self, name, chords, first, vel=0.7, cutoff=1900, attack=0.7, legato=0.25):
        """chords: danh sách nốt mỗi ô nhịp; ô nhịp giống nhau liền kề thì giữ luôn."""
        i = 0
        while i < len(chords):
            j = i
            while j + 1 < len(chords) and chords[j + 1] is chords[i]:
                j += 1
            sec = (j - i + 1) * 4 * self.spb + legato
            for k, m in enumerate(chords[i]):
                self.bus(name).add(strings(m, sec, self.rng, vel * (0.9 if k else 1.0), attack, 0.9, cutoff), self.at(first + i) - 0.12)
            i = j + 1

    def gliss(self, name, lo, hi, scale, bar, beat, seconds, vel=0.6, pan=0.0, maker=tranh):
        """Tiếng Á: quẹt một loạt dây về đúng phách."""
        notes = [m for m in range(lo, hi + 1) if m % 12 in scale]
        end = self.at(bar, beat)
        for k, m in enumerate(notes):
            u = k / len(notes)
            self.bus(name).add(maker(m, self.rng, vel * (0.55 + 0.45 * u), 1.6), end - seconds * (1 - u) ** 0.85 + self.human(0.003), 0.8, pan + 0.4 * (u - 0.5))


def mix(song, levels, reverb, sends, master=-16.0, echo=None, glue=(-15, 1.7, 0.03, 0.22), dynamics=None, low=42, sparkle=2.5, verbose=True):
    """levels: LUFS đích từng lớp (tương đối); sends: tỉ lệ vang; echo: {tên: (số phách, tỉ lệ, số lần)}."""
    dry = 0
    wet = 0
    # Đường to nhỏ theo đoạn: [(ô nhịp, hệ số)], nối vòng về đầu bài
    if dynamics:
        bars, gains = zip(*dynamics)
        pos = np.arange(int(round(song.seconds * SR))) / SR / (4 * song.spb)
        curve = np.interp(pos, bars, gains, period=song.bars)[:, None]
    else:
        curve = 1.0
    solo = {}
    for name, target in levels.items():
        x = song.stems[name].wrapped()
        x = circ(lambda v: hp(v, low), x)
        now = lufs(x)
        x = x * db(target - now)
        if echo and name in echo:
            beats, amount, times = echo[name]
            step = int(round(beats * song.spb * SR))
            tap = x
            for k in range(1, times + 1):
                tap = circ(lambda v: lp(v, 4200 - 700 * k, 1), tap)[:, ::-1]
                x = x + np.roll(tap, step * k, axis=0) * amount**k
        x = x * curve
        solo[name] = x
        dry = dry + x
        wet = wet + x * sends.get(name, 0.15)
    space = circ_convolve(circ(lambda v: hp(v, 170), wet), reverb)
    out = circ(lambda v: shelf(v, 3200, sparkle), dry + space)
    out = circ(lambda v: compress(v, *glue), out - out.mean(axis=0), 4.0)
    for _ in range(4):
        out = out * db(master - lufs(out))
        out = circ(limit, out, 1.0)
    if verbose:
        total = lufs(dry)
        print("  lớp:", ", ".join(f"{k} {lufs(v) - total:+.1f}" for k, v in solo.items()), f"| vang {lufs(space) - total:+.1f}")
    return out, solo


BAC_D = [2, 4, 7, 9, 11]  # điệu Bắc: Rê Mi Sol La Si
NAM_D = [2, 5, 7, 9, 0]  # điệu Nam: Rê Fa Sol La Đô


def notes(text):
    return [note(x) for x in text.split()]
