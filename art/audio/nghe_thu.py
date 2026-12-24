"""Hai file MP3 để duyệt nhanh trên điện thoại, và in mục lục thời gian."""
from dsp import *

SILENCE = 1.0


def stereo(name):
    x = read_audio(f"out/{name}.ogg")
    return np.repeat(x, 2, axis=1) if x.shape[1] == 1 else x


def cut(x, a, b):
    return fade(x[int(a * SR) : int(b * SR)], 0.4, 1.2)


def build(path, items):
    parts, at = [], 0.0
    for label, y in items:
        print(f"  {int(at // 60)}:{at % 60:04.1f}  {label}")
        parts += [y, np.zeros((int(SILENCE * SR), 2))]
        at += len(y) / SR + SILENCE
    write_ogg(path, np.concatenate(parts), 160)
    print(path, round(at, 1), "giây")


bay, fly = stereo("nhac-vinh-rong-ha"), stereo("nhac-cuoi-may")
bar = 4 * 60 / 108
t = np.arange(len(bay)) / SR
k = np.clip((t - 14 * bar) / 1.4, 0, 1)[:, None]  # giả lập lúc bắt đầu bay nhanh: chuyển lớp như trong game
swap = bay * (1 - k) + fly * k
q, c = stereo("nhac-quang-truong"), stereo("nhac-dong-ngoc")
build("out/nghe-thu-nhac.mp3", [
    ("Vịnh Rồng Hạ: mở đầu và đoạn A", cut(bay, 0, 12 * bar)),
    ("Vịnh Rồng Hạ: đàn bầu, sáo, cao trào, rồi qua chỗ nối vòng lặp", cut(np.concatenate([bay[int(20 * bar * SR) :], bay]), 0, 20 * bar)),
    ("Đang bay thì chuyển sang Cưỡi mây (đổi ở giây thứ 9)", cut(swap, 10 * bar, 20 * bar)),
    ("Quảng trường Trống Đồng", cut(q, 0, 38)),
    ("Động Ngọc", cut(c, 0, 48)),
    ("Khúc hiệu: lên Trưởng thành", stereo("StingAscend")),
] + [(f"Khúc hiệu: trứng nở {vi}", stereo("StingHatch" + en)) for vi, en in [("Thường", "Common"), ("Hiếm", "Rare"), ("Sử thi", "Epic"), ("Huyền thoại", "Legendary"), ("Thần thoại", "Mythic")]]
  + [("Khúc hiệu: lên cấp", stereo("StingLevelUp")), ("Khúc hiệu: Hợp Hơi", stereo("StingFusion"))])


def breath(e):
    a, loop, z = stereo("BreathStart" + e), stereo("BreathLoop" + e), stereo("BreathEnd" + e)
    n = int(2.6 * SR)
    out = np.zeros((n, 2))
    u = np.arange(n) / SR
    out += np.resize(loop, (n, 2)) * (np.clip(u / 0.18, 0, 1) * np.clip((2.0 - u) / 0.22, 0, 1))[:, None] * 0.9
    out[: len(a)] += a
    m = min(len(z), n - int(1.85 * SR))
    out[int(1.85 * SR) : int(1.85 * SR) + m] += z[:m] * 0.8
    return np.clip(out, -1, 1)


def group(*names):
    return np.concatenate([np.concatenate([stereo(n), np.zeros((int(0.25 * SR), 2))]) for n in names])


build("out/nghe-thu-tieng-dong.mp3", [(f"Hơi thở {vi}", breath(en)) for vi, en in [("Lửa", "Fire"), ("Gió", "Wind"), ("Băng", "Ice"), ("Sét", "Storm")]] + [
    ("Rồng Trưởng thành gầm, 3 kiểu", group("AdultRoar1", "AdultRoar2", "AdultRoar3")),
    ("Trưởng thành tiếp đất, bước chân", group("AdultLand", "FootHeavy", "FootHeavy")),
    ("Thiếu niên gọi, 2 kiểu", group("YouthCall1", "YouthCall2")),
    ("Rồng bé kêu, 3 kiểu", group("BabyChirp1", "BabyChirp2", "BabyChirp3")),
    ("Ngọc: trúng, nứt, vỡ; vàng; tim", group("CrystalHit", "CrystalCrack", "CrystalBreak", "Gold", "Heart")),
    ("Trứng: lắc, nứt 1-2-3, bung vỏ", group("EggWobble", "EggCrack1", "EggCrack2", "EggCrack3", "EggBurst")),
    ("Lốc lửa: bùng, xoáy", group("TornadoBurst", "TornadoLoop")),
    ("Nhảy lên rồng, gió khi bay", group("MountHop", "FlightWind")),
    ("Giao diện: chạm, mở, đóng, lỗi, mua", group("UiClick", "UiOpen", "UiClose", "UiError", "UiBuy")),
    ("Chuông đèn lồng, giọt nước trong hang", group("LanternBell", "CaveDrip1", "CaveDrip2")),
    ("Sóng biển", stereo("SeaLoop")),
])
