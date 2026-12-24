"""Hai file MP3 để duyệt nhanh trên điện thoại + mục lục mốc thời gian (out/nghe-thu-*.txt)."""
import soundfile as sf
from dsp import *
from nhac_chung import OUT

SILENCE = 1.0
TMP = OUT / "tmp"


def stereo_tmp(name):
    x, _ = sf.read(str(TMP / f"{name}.wav"), dtype="float64", always_2d=True)
    return np.repeat(x, 2, axis=1) if x.shape[1] == 1 else x


def music(fn):
    return read_audio(OUT / fn)


def stems(prefix, which=("nen", "giai-dieu", "trong")):
    return sum(music(f"{prefix}-{s}.ogg") for s in which)


def cut(x, a, b, fa=0.4, fb=1.2):
    return fade(x[int(a * SR) : int(b * SR)], fa, fb)


def build(path, txt, items):
    parts, at, lines = [], 0.0, []
    for label, y in items:
        lines.append(f"{int(at // 60)}:{at % 60:04.1f}  {label}")
        parts += [y, np.zeros((int(SILENCE * SR), 2))]
        at += len(y) / SR + SILENCE
    write_ogg(path, np.concatenate(parts), 160)
    lines.append(f"Tổng {int(at // 60)}:{at % 60:04.1f}")
    txt.write_text("\n".join(lines), encoding="utf-8", newline="\n")
    print("\n".join(lines))


def group(*names):
    return np.concatenate([np.concatenate([stereo_tmp(n), np.zeros((int(0.25 * SR), 2))]) for n in names])


def breath(e):
    a, loop, z = stereo_tmp(f"BreathStart{e}1"), stereo_tmp(f"BreathLoop{e}"), stereo_tmp(f"BreathEnd{e}1")
    n = int(2.6 * SR)
    out = np.zeros((n, 2))
    u = np.arange(n) / SR
    out += np.resize(loop, (n, 2)) * (np.clip(u / 0.18, 0, 1) * np.clip((2.0 - u) / 0.22, 0, 1))[:, None] * 0.9
    out[: len(a)] += a
    m = min(len(z), n - int(1.85 * SR))
    out[int(1.85 * SR) : int(1.85 * SR) + m] += z[:m] * 0.8
    return np.clip(out, -1, 1)


def main():
    bay, fly = stems("nhac-bay"), stems("nhac-cuoi-may")
    bar = 4 * 60 / 108
    t = np.arange(len(bay)) / SR
    k = np.clip((t - 36 * bar) / 1.4, 0, 1)[:, None]  # giả lập lúc bắt đầu bay nhanh: chuyển lớp như trong game
    swap = bay * (1 - k) + fly * k
    plaza = stems("nhac-quang-truong")
    # Mô phỏng lớp thật: nền -> thêm giai điệu -> thêm trống
    nen, gd, tr = (music(f"nhac-bay-{s}.ogg") for s in ("nen", "giai-dieu", "trong"))
    seg = lambda x, a, b: x[int(a * SR) : int(b * SR)]
    a, b = 12 * bar, 28 * bar
    layered = np.concatenate([seg(nen, a, a + 4 * bar), seg(nen + 0.6 * gd, a + 4 * bar, a + 8 * bar), seg(nen + gd + 0.7 * tr, a + 8 * bar, a + 12 * bar), seg(nen + gd + 1.15 * tr, a + 12 * bar, b)])
    items = [
        ("Vịnh Rồng Hạ (Bay): cả bài, đủ ba lớp", cut(bay, 0, 115.5, 0.2, 1.5)),
        ("Lớp thật: nền, thêm giai điệu, thêm trống, rồi bùng (mỗi chặng 4 ô nhịp)", fade(layered, 0.3, 1.0)),
        ("Đang bay thì chuyển Vịnh sang Cưỡi mây (đổi ở ô nhịp 36)", cut(swap, 32 * bar, 44 * bar)),
        ("Cưỡi mây (Flight): mở đầu và đoạn A", cut(fly, 0, 30 * bar / 1.0 * 0.5)),
        ("Quảng trường Trống Đồng (Plaza): cả bài", cut(plaza, 0, 105.6, 0.2, 1.5)),
        ("Động Ngọc (Cave): 70 giây đầu", cut(music("nhac-dong-ngoc.ogg"), 0, 70)),
        ("Đêm êm (Night): 45 giây đầu", cut(music("nhac-dem-em.ogg"), 0, 45)),
        ("Nền cảnh trứng nở (Hatch), 10 giây", music("nhac-trung-no.ogg")),
        ("Lộ diện Sử thi (HatchReveal_Epic)", stereo_tmp("HatchReveal_Epic")),
        ("Lộ diện Thần thoại (HatchReveal_Mythic)", stereo_tmp("HatchReveal_Mythic")),
        ("Lên Trưởng thành (StingAscend)", stereo_tmp("StingAscend")),
        ("Lên cấp, Hợp Hơi", group("StingLevelUp", "StingFusion")),
    ]
    build(str(OUT / "nghe-thu-nhac.mp3"), OUT / "nghe-thu-nhac.txt", items)
    sfx = [(f"Hơi thở {vi}", breath(en)) for vi, en in [("Lửa", "Fire"), ("Gió", "Wind"), ("Băng", "Ice"), ("Sét", "Storm")]] + [
        ("Rồng Trưởng thành gầm, 4 kiểu", group("AdultRoar1", "AdultRoar2", "AdultRoar3", "AdultRoar4")),
        ("Rồng lớn gừ 3 kiểu, thở 3 kiểu", group("AdultGrowl1", "AdultGrowl2", "AdultGrowl3", "AdultBreathe1", "AdultBreathe2", "AdultBreathe3")),
        ("Thiếu niên gọi 3 kiểu, rồng bé kêu 4 kiểu", group("YouthCall1", "YouthCall2", "YouthCall3", "BabyChirp1", "BabyChirp2", "BabyChirp3", "BabyChirp4")),
        ("Bước chân: bé, Thiếu niên, Trưởng thành", group("FootBaby1", "FootBaby2", "FootYouth1", "FootYouth2", "FootHeavy1", "FootHeavy2", "FootHeavy3")),
        ("Cưỡi: chạy (4 bước), nhảy lên, lộn", group("MountRunStep1", "MountRunStep2", "MountRunStep3", "MountRunStep4", "MountLeap1", "MountLeap2", "MountFlip1", "MountFlip2")),
        ("Cưỡi: đáp xuống, xuống rồng, rồng lớn tiếp đất", group("MountLand1", "MountLand2", "MountLand3", "DismountLand1", "DismountLand2", "AdultLand1", "AdultLand2")),
        ("Trứng: lắc 3 kiểu, nứt 1-2-3, bung vỏ", group("EggShake1", "EggShake2", "EggShake3", "EggCrack1", "EggCrack2", "EggCrack3", "EggBurst")),
        ("Trứng: vỡ, rồng con ló ra, rồng con lắc mình", group("BabyPeek1", "BabyPeek2", "BabyShake1", "BabyShake2")),
        ("Lộ diện: Thường, Hiếm, Sử thi, Huyền thoại, Thần thoại", group("HatchReveal_Common", "HatchReveal_Rare", "HatchReveal_Epic", "HatchReveal_Legendary", "HatchReveal_Mythic")),
        ("Ngọc: trúng 4 kiểu, nứt 3 kiểu, vỡ 3 kiểu", group("CrystalHit1", "CrystalHit2", "CrystalHit3", "CrystalHit4", "CrystalCrack1", "CrystalCrack2", "CrystalCrack3", "CrystalBreak1", "CrystalBreak2", "CrystalBreak3")),
        ("Vàng 3 kiểu, Tim Rồng", group("Gold1", "Gold2", "Gold3", "Heart")),
        ("Lốc lửa: bùng, xoáy", group("TornadoBurst", "TornadoLoop")),
        ("Gió bay: nhẹ rồi mạnh; sóng biển; hơi hang; chim", group("FlightWindLo", "FlightWindHi", "CaveAir", "BirdCall1", "BirdCall2", "BirdCall3", "BirdCall4")),
        ("Hang: giọt nước 4 kiểu, chuông đèn lồng", group("CaveDrip1", "CaveDrip2", "CaveDrip3", "CaveDrip4", "LanternBell1", "LanternBell2")),
        ("Giao diện: chạm 3 kiểu, mở, đóng, lỗi, mua", group("UiClick1", "UiClick2", "UiClick3", "UiOpen1", "UiOpen2", "UiClose", "UiError", "UiBuy")),
        ("Sóng biển (một vòng 16 giây)", stereo_tmp("SeaLoop")),
        ("Trứng rung chờ nở (vòng lặp 3 giây)", stereo_tmp("EggHold")),
    ]
    build(str(OUT / "nghe-thu-tieng-dong.mp3"), OUT / "nghe-thu-tieng-dong.txt", sfx)


if __name__ == "__main__":
    main()
