"""Bản trộn nghe thử một trận đánh, dựng TỪ GÓI ĐÃ NÉN bằng đúng mốc trong AudioPack*.luau và độ to trong SoundBook.luau.
python tron_thu.py            -> 07-am-thanh/nang-cap/nghe-thu-{mang-tinh,moc-tinh}.ogg, in số đo cân bằng, ảnh phổ out/anh-tron.png"""
import json
import subprocess
from pathlib import Path
import numpy as np
from dsp import SR, read_audio, write_ogg, lufs, true_peak_db, limit
from nhac_chung import OUT

GOC = Path(__file__).resolve().parents[2]
DEST = GOC.parent / "07-am-thanh/nang-cap"
DUMP = '''local s=require("%s/src/client/Audio/SoundBook") local a=require("%s/src/client/Audio/AudioPack") local f=require("%s/src/client/Audio/AudioPackFight")
print(require("@lune/serde").encode("json",{book=s.entries,packs={a,f}}))'''


def load():
    tmp = OUT / "tmp_dump.luau"
    rel = "../../.."
    tmp.write_text(DUMP % (rel, rel, rel), encoding="utf-8")
    try:
        text = subprocess.run([str(GOC / "tools/lune.exe"), "run", str(tmp)], capture_output=True, check=True, encoding="utf-8").stdout
    finally:
        tmp.unlink()
    data = json.loads(text)
    packs = {"Sfx": "goi-tieng-dong.ogg", "Loop": "goi-vong-lap.ogg", "Fight": "goi-chien-dau.ogg"}
    return data["book"], {**data["packs"][0], **data["packs"][1]}, {k: read_audio(DEST / v) for k, v in packs.items()}


BOOK, REGION, AUDIO = load()


class Tran:
    def __init__(self, sec, seed):
        self.bus = {k: np.zeros((int(sec * SR), 2)) for k in ("nhac", "dong")}
        self.duck = np.ones(int(sec * SR))
        self.r = np.random.default_rng(seed)
        self.last = {}

    def cut(self, name):
        a, b, pack = REGION[name]
        return AUDIO[pack][int(a * SR):int(b * SR)]

    def add(self, bus, x, at, gain):
        i = int(at * SR)
        n = min(len(x), len(self.bus[bus]) - i)
        if n > 0:
            self.bus[bus][i:i + n] += x[:n] * gain

    def play(self, name, at, vol=1.0, speed=1.0):
        e = BOOK.get(name) or BOOK[name.rstrip("0123456789")]
        pick = name
        if e["variants"] > 1 and name in BOOK:
            k = int(self.r.integers(1, e["variants"] + 1))
            k = k % e["variants"] + 1 if k == self.last.get(name) else k
            self.last[name] = k
            pick = f"{name}{k}"
        x = self.cut(pick)
        speed *= 1 + self.r.uniform(-1, 1) * e["vary"]
        t = np.arange(int(len(x) / speed)) * speed
        x = np.stack([np.interp(t, np.arange(len(x)), x[:, c]) for c in (0, 1)], axis=1)
        self.add("dong", x, at, e["volume"] * vol)

    def breath(self, element, a, b, hits=1):
        """Giữ phun từ a tới b; mỗi 0,2 giây một nhịp trúng."""
        self.play(f"BreathStart{element}", a)
        loop = self.cut(f"BreathLoop{element}")
        n = int((b - a) * SR)
        u = np.arange(n) / SR
        env = np.clip(u / 0.18, 0, 1) * np.interp(u, [0.5, 1.5], [1, 0.65]) * np.clip((b - a - u) / 0.22, 0, 1)
        self.add("dong", np.resize(loop, (n, 2)) * env[:, None], a, BOOK[f"BreathLoop{element}"]["volume"])
        self.play(f"BreathEnd{element}", b)
        for at in np.arange(a + 0.2, b, 0.2):
            for h in range(hits):
                self.play(f"Hit{element}Light", at, 1 if h == 0 else 0.6)

    def music(self, files, gains, a, b, fade=1.2, start=0.0):
        n = int((b - a) * SR)
        u = np.arange(n) / SR
        for f, g in zip(files, gains):
            x = read_audio(OUT / f if (OUT / f).exists() else DEST / f)
            x = np.roll(x, -int(start * SR), axis=0)
            level = np.interp(u, *zip(*g)) if isinstance(g, list) else g
            y = np.resize(x, (n, 2)) * (np.clip(u / fade, 0, 1) * np.clip((b - a - u) / fade, 0, 1) * level)[:, None]
            self.add("nhac", y, a, 0.5)

    def dim(self, at, amount, sec):
        t = np.arange(len(self.duck)) / SR - at
        g = np.where(t < 0, 1, np.where(t < sec, amount + (1 - amount) * np.exp(-9 * np.maximum(t, 0)), 1 - (1 - amount) * np.exp(-1.6 * np.maximum(t - sec, 0))))
        self.duck = np.minimum(self.duck, g)

    def out(self, name):
        nhac, dong = self.bus["nhac"] * self.duck[:, None], self.bus["dong"]
        x = nhac + dong
        print(f"{name}: trộn {lufs(x):.1f} LUFS | nhạc {lufs(nhac):.1f} | tiếng động {lufs(dong):.1f} | đỉnh thật trước giới hạn {true_peak_db(x):.1f} dBTP")
        y = np.stack([limit(x[:, c], -1.5, 0.002, 0.08) for c in (0, 1)], axis=1)
        write_ogg(str(DEST / f"nghe-thu-{name}.ogg"), y, 160)
        return x, nhac, dong


TRE = ["nhac-rung-tre-nen.ogg", "nhac-rung-tre-giai-dieu.ogg", "nhac-rung-tre-trong.ogg"]


def mang_tinh():
    """40 giây: vào rừng, 3 Măng Tinh rồi một Tre Trăm Đốt; phun, chiêu 1, chiêu 2, lướt, né sát, hạ, nhặt vảy, lên cấp."""
    s = Tran(40, 3)
    s.music(TRE, [1.0, 0.75, [(0, 0), (4, 0), (5.2, 0.9), (34, 0.9), (36, 0)]], 0, 40)
    s.play("MangWindup", 3.2)
    s.play("MangStrike", 3.9, 0.8)
    s.play("Dash", 3.6)
    s.play("DashPerfect", 3.95)
    s.breath("Fire", 4.4, 7.4)
    for at in (5.0, 5.9, 6.8):
        s.play("MangHurt", at, 0.6)
    for at, sk, fly in ((7.8, "FireBall", 0.45), (15.4, "FireBall", 0.5), (28.4, "FireBall", 0.5)):
        s.play(sk + "Cast", at)
        s.play(sk + "Blast", at + fly)
        s.play("HitFireHeavy", at + fly + 0.04)
        s.play("MangHurt", at + fly + 0.05, 0.9)
    for k, at in enumerate((8.35, 15.95, 19.3, 31.6)):
        s.play("MobPurify", at, 1, 1.18 if k < 3 else 0.9)
        for c in range(4):
            s.play("Gold", at + 0.25 + 0.075 * c, 1, 2 ** ([0, 2, 4, 7][c] / 12))
    s.play("MangWindup", 9.6)
    s.play("MangStrike", 10.3, 0.9)
    s.play("PlayerHurt", 10.32)
    s.dim(10.32, 0.6, 0.5)
    s.breath("Fire", 11.0, 15.0, 2)
    s.play("SkillReady", 13.8)
    s.play("FireCoilCast", 18.4)
    s.play("FireCoilBlast", 19.0)
    s.play("HitFireHeavy", 19.05)
    s.play("TreTramDotWindup", 21.6)
    s.play("Dash", 22.1)
    s.play("TreTramDotStrike", 22.5)
    s.breath("Fire", 23.0, 28.0)
    for at in (23.6, 24.8, 26.0, 27.2):
        s.play("TreTramDotHurt", at, 0.6)
    s.play("TreTramDotWindup", 25.4)
    s.play("TreTramDotStrike", 26.3, 0.9)
    s.play("NoMana", 28.2)
    s.breath("Fire", 29.6, 31.5)
    s.play("StingLevelUp", 32.4, 0.9)
    s.dim(32.4, 0.4, 2.2)
    return s.out("mang-tinh")


def moc_tinh():
    """44 giây: cồng, rống, quật cành, rễ, vòng gai, choáng, Hợp Hơi, giai đoạn 2, thanh tẩy. Hệ Sét."""
    s = Tran(46, 5)
    s.music(TRE[:2], [1.0, 0.6], 0, 3.2)
    s.play("BossGong", 1.0)
    s.play("BossRoar", 1.5)
    s.dim(1.0, 0.3, 4)
    s.music(["nhac-moc-tinh-1.ogg"], [1.0], 2.2, 25.0, 1.5)
    s.music(["nhac-moc-tinh-2.ogg"], [1.0], 23.8, 41.5, 1.5)
    for at in (4.2, 5.05, 13.0, 13.85, 28.2, 29.05):
        s.play("BossStep", at)
    s.breath("Storm", 5.0, 8.2)
    s.play("StormChainCast", 8.5)
    for k in range(3):
        s.play("StormChainBlast", 8.6 + 0.08 * k, 0.85 ** k)
    s.play("HitStormHeavy", 8.62)
    s.play("BossSlam", 9.72)
    s.play("Dash", 9.7)
    s.play("DashPerfect", 9.95)
    s.play("BossRoots", 11.0)
    s.breath("Storm", 10.4, 13.6)
    s.play("StormStepCast", 14.2)
    s.play("StormStepBlast", 14.3, 0.8)
    s.play("StormStepBlast", 14.34)
    s.play("HitStormHeavy", 14.36)
    s.play("BossThorns", 15.4)
    s.play("PlayerHurt", 16.6)
    s.dim(16.6, 0.6, 0.5)
    for k in range(5):
        s.play("Heartbeat", 17.0 + 0.8 * k, 0.8)
    s.breath("Storm", 17.4, 19.6)
    s.play("FusionScene", 20.0)
    s.play("FusionPair_FireTornado", 21.6)
    s.dim(20.0, 0.4, 3.4)
    s.play("HitStormHeavy", 21.65)
    s.play("BossRoar", 24.0, 0.85)
    s.dim(24.0, 0.35, 3)
    s.play("BossThorns", 26.4)
    s.breath("Storm", 27.4, 31.0)
    s.play("BossStun", 31.4)
    s.play("StormChainCast", 32.0)
    for k in range(3):
        s.play("StormChainBlast", 32.1 + 0.08 * k, 0.85 ** k)
    s.play("HitStormHeavy", 32.12)
    s.breath("Storm", 33.0, 37.4)
    s.play("BossSlam", 35.2)
    s.play("StormStepCast", 38.0)
    s.play("StormStepBlast", 38.14)
    s.play("HitStormHeavy", 38.16)
    s.play("BossPurify", 39.0)
    s.dim(39.0, 0.35, 4)
    s.play("StingLevelUp", 42.5, 0.9)
    return s.out("moc-tinh")


def do_can_bang(name, x, nhac, dong):
    """Từng giây: tiếng động nổi hơn nhạc bao nhiêu dB, tỉ lệ dải chói 2,5-6 kHz, dải trầm dưới 120 Hz."""
    m = x.mean(axis=1)
    rms = lambda v: 10 * np.log10(np.mean(v ** 2) + 1e-9)
    rows = []
    for k in range(len(m) // SR):
        s = slice(k * SR, (k + 1) * SR)
        p = np.abs(np.fft.rfft(m[s] * np.hanning(SR))) ** 2
        tot = p.sum() + 1e-12
        rows.append((rms(dong[s]) - rms(nhac[s]), 100 * p[2500:6000].sum() / tot, 100 * p[:120].sum() / tot, rms(m[s])))
    print(f"  {name}: giây: nổi hơn nhạc / %chói / %trầm / RMS")
    print("  " + "  ".join(f"{i}:{a:.0f}/{b:.0f}/{c:.0f}/{d:.0f}" for i, (a, b, c, d) in enumerate(rows)))


def anh(tracks):
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    fig, ax = plt.subplots(2 * len(tracks), 1, figsize=(20, 7 * len(tracks)))
    for i, (n, x) in enumerate(tracks.items()):
        m = x.mean(axis=1)
        ax[2 * i].plot(np.arange(len(m)) / SR, m, lw=0.3)
        ax[2 * i].set_title(n)
        ax[2 * i].set_xlim(0, len(m) / SR)
        ax[2 * i + 1].specgram(m, NFFT=2048, Fs=SR, noverlap=1024, cmap="magma", vmin=-120, vmax=-40)
        ax[2 * i + 1].set_yscale("log")
        ax[2 * i + 1].set_ylim(40, 16000)
    fig.tight_layout()
    fig.savefig(OUT / "anh-tron.png", dpi=60)


if __name__ == "__main__":
    tracks = {}
    for name, fn in (("mang-tinh", mang_tinh), ("moc-tinh", moc_tinh)):
        x, nhac, dong = fn()
        do_can_bang(name, x, nhac, dong)
        tracks[name] = x
    anh(tracks)
