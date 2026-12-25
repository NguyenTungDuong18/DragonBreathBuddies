"""Tiếng chiến đấu (Mốc 6+7), tổng hợp hoàn toàn: trúng đòn 4 hệ, 8 chiêu, lướt, quái, Mộc Tinh, Hợp Hơi, người chơi.
Quy tắc: mỗi tiếng một âm chính sắc + tối đa hai lớp phụ; đầu va (click) luôn là chỗ to nhất trong 10 ms đầu với tiếng trúng đòn.
Ghi bản gốc vào out/tmp/<tên>.wav: python chien_dau.py [tên...]   (dong_goi_chien.py gộp, kiem_tra_chien.py đo)"""
import sys
import zlib
from tieng_dong import *  # noqa: F401,F403 (np, SR, T, put, wet, ROOM, HALL, glass, crackle, shatter, voice, swell, fit_to, finish, nhạc cụ...)
from nhac_chung import OUT
from scipy.signal import lfilter
from dsp import _k_weight

VARIANTS = {}
CHIEN = {}  # tên -> (hàm, nhóm đo, LUFS đích)
GROUPS = {  # nhóm đo: độ to ngắn hạn đích. Trong cùng nhóm lệch nhau dưới 3 dB
    "hitL": -19.0, "hitH": -15.5, "cast": -17.5, "blast": -14.5, "blastS": -18.0, "dash": -19.0, "tick": -21.0, "heart": -25.0,
    "windup": -19.0, "strike": -15.5, "hurtMob": -22.0, "purify": -19.0, "purifyBoss": -15.0,
    "hurt": -15.5, "down": -15.0, "up": -19.0,
    "bossRoar": -11.5, "bossStep": -16.0, "bossSlam": -12.5, "bossRoot": -15.0, "bossThorn": -16.0, "bossStun": -17.0, "bossGong": -14.0,
    "fusion": -13.0, "pair": -14.5, "ui": -20.0,
}


# Nhóm cần làm nổi đầu va (bản gốc đặc, phẳng). Tiếng ngắn khác đã nhọn sẵn, làm thêm chỉ khiến bộ giới hạn ép nhỏ đi
PUNCH = {"blast", "bossStep", "bossSlam", "bossRoot", "bossThorn", "bossGong", "purify", "purifyBoss", "fusion", "pair", "down", "ui"}


# Bản thứ v của một tiếng khác thật về cấu trúc, không chỉ cao độ: sắc (đầu va chói gọn), đầy thân (đầu va trầm, thân dày), thoáng (đuôi dài, nhiều hơi)
FLAVORS = [
    {"lo": 1.0, "hi": 1.0, "ctau": 1.0, "f": 1.0, "btau": 1.0, "air": 0.0, "wet": 1.0},
    {"lo": 0.55, "hi": 0.75, "ctau": 1.7, "f": 0.86, "btau": 1.5, "air": 0.0, "wet": 0.7},
    {"lo": 1.3, "hi": 1.0, "ctau": 0.7, "f": 1.14, "btau": 0.8, "air": 0.5, "wet": 1.8},
]
CUR = FLAVORS[0]


def pk(items, v):
    return items[v % len(items)]


def make(group, variants=1):
    """Đăng ký tiếng; variants > 1 thì sinh Tên1..TênN, hàm nhận (r, v)."""
    def deco(fn):
        if variants == 1:
            CHIEN[fn.__name__] = ((lambda r, fn=fn: fn(r, 0)), group)
        else:
            for i in range(variants):
                CHIEN[f"{fn.__name__}{i + 1}"] = ((lambda r, i=i, fn=fn: fn(r, i)), group)
            VARIANTS[fn.__name__] = variants
        return fn
    return deco


# ---------------------------------------------------------------- viên gạch cơ bản
def click(t, r, lo=2500, hi=9000, tau=0.0018):
    """Đầu va: nhiễu băng rộng tắt cực nhanh. Làm tiếng 'đánh trúng' nghe liền tay."""
    return bp(noise(len(t), r), lo * CUR["lo"], min(hi * CUR["hi"], 16000)) * np.exp(-t / (tau * CUR["ctau"]))


def thump(t, f, tau, drop=1.6, fall=0.02):
    ph = 2 * np.pi * np.cumsum(f * CUR["f"] * (1 + drop * np.exp(-t / fall))) / SR
    return np.sin(ph) * np.exp(-t / (tau * CUR["btau"]))


def sweep(t, r, f0, f1, q=2.0):
    """Nhiễu qua bộ cộng hưởng trượt từ f0 tới f1 suốt đoạn: tiếng vút, gió, rít."""
    k = CUR["f"]
    f = f0 * k * (f1 / f0) ** np.clip(t / max(t[-1], 1e-6), 0, 1)
    y = resonator(noise(len(t), r), f, np.full(len(t), float(q)), float(SR))
    return y / (np.std(y) + 1e-9)


def buzz(t, f0, f1, tau, harm=9):
    """Tia điện: sóng răng cưa trượt cao độ, méo nhẹ."""
    ph = 2 * np.pi * np.cumsum(f0 + (f1 - f0) * np.clip(t / t[-1], 0, 1)) / SR
    return np.tanh(1.6 * sum(np.sin(k * ph + k * k * 0.2) / k for k in range(1, harm))) * np.exp(-t / tau) * 0.6


def env(t, a, d):
    """Vào a giây rồi tắt theo hằng số d."""
    return np.clip(t / a, 0, 1) * np.exp(-np.maximum(0, t - a) / d)


def pent(i, base=79):
    """Nốt ngũ cung (Hò Xự Xang Xê Cống) thứ i từ base: dùng cho chuông gió, bậc thang."""
    return base + [0, 2, 5, 7, 9][i % 5] + 12 * (i // 5)


def out_of(sec):
    return np.zeros(int(sec * SR))


def taper(y, frac=0.3):
    """Hạ dần ở cuối đoạn để thân tiếng không bị cắt cụt (tiếng nào cũng phải tắt tự nhiên)."""
    n = max(8, int(len(y) * frac))
    y = y.copy()
    y[-n:] *= np.cos(np.linspace(0, np.pi / 2, n)) ** 2
    return y


def wet(x, room, amount, tail=0.8):  # noqa: F811 (ghi đè bản của tieng_dong: có hạ dần phần dry trước khi vang)
    x = taper(x)
    y = np.concatenate([x, np.zeros(int(tail * SR))])
    return y + amount * fftconvolve(y, room[:, 0])[: len(y)]


def soft(y):
    """Bão hòa nhẹ: chỉ ép phần vượt, đầu va vẫn nhô lên."""
    return 2.5 * np.tanh(y / 2.5)


def done(y, a=0.0005, b=0.06):
    return fade(taper(y - np.mean(y), 0.12), a, b)


# ---------------------------------------------------------------- TRÚNG ĐÒN: 4 hệ x nhẹ/nặng x 3 bản
@make("hitL", 3)
def HitFireLight(r, v):  # "phập": gõ khô, lửa phụt ngắn, vài hạt nổ lách tách
    t = T(0.26)
    y = 1.2 * click(t, r, 1800, 8000, 0.0018) + 0.35 * thump(t, pk([150, 165, 138], v), 0.045)
    y += 0.9 * fit_to(go(r, 0.9, pk([420, 470, 370], v)), len(t)) + 0.8 * sweep(t, r, 3000, 600, 1.4) * env(t, 0.004, 0.05)
    y += 0.5 * crackle(len(t), r, 60, False, 1500, 6000) * env(t, 0.01, 0.08)
    return done(wet(y, ROOM, 0.08, 0.1))


@make("hitL", 3)
def HitIceLight(r, v):
    t = T(0.34)
    y = 1.1 * click(t, r, 4000, 11000, 0.0012) + 0.55 * thump(t, 150, 0.04)
    y += 0.8 * fit_to(glass(r, pk([96, 98, 100], v), 0.9, 0.34), len(t))
    return done(wet(y, ROOM, 0.1, 0.12), 0.0003)


@make("hitL", 3)
def HitStormLight(r, v):
    t = T(0.26)
    y = 1.0 * click(t, r, 2200, 10000, 0.0015) + 0.8 * buzz(t, 1700, 140 + 20 * v, 0.045) + 0.55 * thump(t, 100, 0.05)
    y += 0.5 * crackle(len(t), r, 90, False, 2000, 11000) * env(t, 0.003, 0.07)
    return done(y)


@make("hitL", 3)
def HitWindLight(r, v):
    t = T(0.26)
    y = 1.0 * click(t, r, 1500, 7000, 0.002) + 0.9 * sweep(t, r, 3200, 800 + 80 * v, 2.2) * env(t, 0.012, 0.06)
    y += 0.6 * fit_to(tre(r, 0.9, pk([900, 1000, 820], v)), len(t)) + 0.4 * thump(t, 130, 0.04)
    return done(y)


@make("hitH", 3)
def HitFireHeavy(r, v):
    t = T(0.7)
    y = 1.0 * click(t, r, 1200, 8000, 0.003) + 1.0 * fit_to(big_drum(r, 0.95, pk([66, 72, 60], v)), len(t)) * np.exp(-t / 0.2)
    y += 0.9 * sweep(t, r, 2400, 260, 1.2) * env(t, 0.01, 0.14) + 0.6 * crackle(len(t), r, 55, False, 600, 5000) * env(t, 0.01, 0.25)
    put(y, bronze(r, 0.7, 86 + 6 * v), 0.0, 0.45)
    return done(wet(soft(1.1 * y), ROOM, 0.12, 0.2), 0.0005, 0.12)


@make("hitH", 3)
def HitIceHeavy(r, v):
    t = T(0.8)
    y = 1.2 * click(t, r, 2500, 11000, 0.002) + 0.45 * shatter(r, 0.8, 16, 0.07, 84, 104) + 0.6 * thump(t, 88, 0.16)
    for k, m in enumerate(pk([[91, 95, 98], [93, 96, 100], [89, 93, 98]], v)):
        put(y, glass(r, m, 0.7, 0.7), 0.04 + 0.05 * k, 0.3)
    return done(wet(y, ROOM, 0.14, 0.3), 0.0004, 0.15)


@make("hitH", 3)
def HitStormHeavy(r, v):
    t = T(0.8)
    y = 1.1 * click(t, r, 1500, 10000, 0.0025) + 0.55 * buzz(t, 2400, 70, 0.12) + 0.9 * fit_to(drum(70 + 4 * v, r, 1.0, 0.25, 0.5, 0.5, 0.8), len(t))
    y += 0.7 * crackle(len(t), r, 120, False, 1800, 11000) * env(t, 0.004, 0.2)
    put(y, bronze(r, 0.5, 74), 0.01, 0.5)
    return done(wet(soft(y), ROOM, 0.1, 0.2), 0.0005, 0.15)


@make("hitH", 3)
def HitWindHeavy(r, v):
    t = T(0.65)
    y = 1.0 * click(t, r, 1200, 7000, 0.003) + 1.1 * sweep(t, r, 4200, 400, 1.6) * env(t, 0.02, 0.16)
    y += 0.9 * fit_to(drum(80 + 5 * v, r, 0.9, 0.22, 0.5, 0.5, 0.7), len(t)) + 0.5 * fit_to(tre(r, 1.0, 640), len(t))
    return done(wet(y, ROOM, 0.1, 0.2), 0.0005, 0.12)


# ---------------------------------------------------------------- 8 CHIÊU: Cast (tụ rồi tung) và Blast (nổ), 2 bản mỗi cái
def charge(t, r, lo, hi, a=0.09, q=3.0):
    """Tụ: tiếng nhỏ vút lên trong a giây đầu rồi dứt đột ngột lúc tung (phần tung do tiếng chính chồng lên)."""
    return sweep(t, r, lo, hi, q) * np.clip(t / a, 0, 1) ** 2 * (t < a + 0.01) * 0.5


@make("cast", 3)
def FireBallCast(r, v):
    t = T(0.6)
    y = charge(t, r, 200, 900, 0.1) + 0.9 * sweep(t, r, 500, 1700 - 200 * v, 1.2) * env(np.maximum(t - 0.09, 0), 0.05, 0.14) * (t > 0.09)
    y += (t > 0.09) * (0.9 * thump(np.maximum(t - 0.09, 0), 96, 0.15) + 0.7 * click(np.maximum(t - 0.09, 0), r, 1500, 6000, 0.004))
    return done(wet(y, ROOM, 0.08, 0.2), 0.001, 0.15)


@make("blast", 3)
def FireBallBlast(r, v):
    t = T(1.0)
    y = 1.0 * click(t, r, 800, 7000, 0.006) + fit_to(big_drum(r, 1.0, 56 + 5 * v), len(t)) + 0.8 * sweep(t, r, 1800, 160, 0.9) * env(t, 0.02, 0.25)
    y += 0.7 * crackle(len(t), r, 60, False, 500, 4500) * env(t, 0.02, 0.4)
    put(y, bronze(r, 0.8, 70), 0.0, 0.5)
    return done(wet(soft(y), HALL, 0.14, 0.4), 0.0005, 0.25)


@make("cast", 3)
def FireCoilCast(r, v):  # rồng lửa xoáy: gầm cuộn dài
    t = T(0.9)
    rumble = voice(np.full(len(t), 70.0 + 10 * v) * (1 + 0.3 * np.sin(2 * np.pi * 5 * t)), 0.9, r, [(160, 3, 1.0), (420, 4, 0.6), (900, 5, 0.2)], 0.5, 30, 0.35, 0.9, 0.3, 1.6, 0.01)
    y = 0.9 * rumble * env(t, 0.1, 0.6) + 0.8 * sweep(t, r, 500, 2200, 1.4) * env(t, 0.15, 0.3) + 0.8 * click(t, r, 1000, 5000, 0.008)
    y += 0.5 * crackle(len(t), r, 50, False, 800, 5000) * env(t, 0.1, 0.4)
    return done(wet(soft(y), ROOM, 0.1, 0.3), 0.002, 0.2)


@make("blast", 3)
def FireCoilBlast(r, v):  # ba nhịp trống đất khi rồng lửa đi qua bầy
    t = T(0.9)
    y = out_of(0.9)
    for k, at in enumerate([0.0, 0.12, 0.26]):
        put(y, fit_to(drum(66 - 4 * k + 3 * v, r, 0.95 - 0.12 * k, 0.15, 0.5, 0.6, 0.6), 30000), at, 1.0)
    y += 0.8 * click(t, r, 900, 6000, 0.005) + 0.6 * crackle(len(t), r, 70, False, 600, 5000) * env(t, 0.02, 0.35)
    return done(wet(soft(y), ROOM, 0.12, 0.3), 0.0005, 0.2)


@make("cast", 3)
def WindBladeCast(r, v):  # ba nhát liềm cách nhau 0,15 giây
    y = out_of(0.55)
    for k in range(3):
        t = T(0.2)
        s = 0.9 * sweep(t, r, 5200 - 400 * k, 1100, 2.4) * env(t, 0.03, 0.07) + 0.8 * click(t, r, 2000, 9000, 0.002)
        put(y, s, 0.15 * k, 1.0 - 0.12 * k)
    put(y, fit_to(tre(r, 0.8, 780 + 40 * v), 9000), 0.0, 0.5)
    return done(y, 0.0008, 0.1)


@make("blastS", 3)
def WindBladeBlast(r, v):  # liềm chém trúng: tách gọn
    t = T(0.3)
    y = 1.0 * click(t, r, 1500, 9000, 0.0025) + 0.9 * fit_to(rim(r, 0.9, 1500 + 120 * v), len(t)) + 0.7 * sweep(t, r, 3500, 900, 2) * env(t, 0.01, 0.06)
    return done(y)


@make("cast", 3)
def WindVortexCast(r, v):  # bão xoáy dựng lên, cao độ leo dần
    t = T(1.0)
    y = 1.0 * sweep(t, r, 300, 1800 + 200 * v, 2.2) * np.clip(t / 0.6, 0, 1) ** 1.5 * np.exp(-np.maximum(0, t - 0.6) / 0.25)
    y *= 1 + 0.35 * np.sin(2 * np.pi * (4 + 6 * t / 1.0) * t)
    y += 0.5 * sweep(t, r, 90, 300, 1.5) * env(t, 0.4, 0.4) + 0.6 * click(t, r, 800, 4000, 0.006)
    return done(wet(y, ROOM, 0.1, 0.3), 0.01, 0.2)


@make("blast", 3)
def WindVortexBlast(r, v):  # bão sụp: hút vào rồi thụp
    t = T(0.9)
    y = 0.9 * sweep(t, r, 2200, 120, 1.5) * env(t, 0.03, 0.22) + 1.0 * fit_to(big_drum(r, 0.9, 62 + 4 * v), len(t)) + 0.8 * click(t, r, 700, 5000, 0.006)
    return done(wet(soft(y), ROOM, 0.12, 0.3), 0.0005, 0.2)


@make("cast", 3)
def IceLanceCast(r, v):  # giáo băng: rít lên và phóng
    t = T(0.4)
    y = 0.9 * sweep(t, r, 2200, 7500, 3.0) * env(t, 0.05, 0.1) + 0.9 * click(t, r, 3000, 11000, 0.002) + 0.6 * fit_to(glass(r, 100 + 2 * v, 0.7, 0.4), len(t))
    y += 0.5 * charge(t, r, 1500, 5000, 0.07, 4)
    return done(y, 0.001, 0.1)


@make("blast", 3)
def IceLanceBlast(r, v):  # đâm xuyên: nứt rồi ngân
    t = T(0.8)
    y = 1.1 * click(t, r, 2500, 11000, 0.002) + 0.9 * shatter(r, 0.8, 10, 0.05, 88, 102) + 0.8 * thump(t, 100, 0.1)
    put(y, glass(r, pk([95, 98], v), 0.8, 0.7), 0.02, 0.6)
    return done(wet(y, ROOM, 0.12, 0.3), 0.0004, 0.15)


@make("cast", 3)
def IceGardenCast(r, v):  # hoa băng nở: chuông thủy tinh leo bậc ngũ cung
    y = out_of(0.9)
    for k in range(6):
        put(y, glass(r, pent(k, 84 + 2 * v), 0.55 + 0.07 * k, 0.5), 0.07 * k, 0.6)
    put(y, 0.15 * bp(noise(len(y), r), 3000, 10000) * env(T(0.9), 0.2, 0.2), 0, 1.0)
    return done(wet(y, ROOM, 0.12, 0.3), 0.003, 0.2)


@make("blast", 3)
def IceGardenBlast(r, v):  # hoa băng bung: vỡ lấp lánh
    t = T(1.0)
    y = 1.1 * click(t, r, 2500, 11000, 0.003) + 0.9 * shatter(r, 1.0, 26, 0.1, 82, 106) + 0.9 * fit_to(drum(80 + 4 * v, r, 0.9, 0.2, 0.5, 0.5, 0.8), len(t))
    for k in range(4):
        put(y, glass(r, pent(k + 2, 90), 0.6, 0.6), 0.1 + 0.06 * k, 0.45)
    return done(wet(y, HALL, 0.14, 0.4), 0.0005, 0.25)


@make("cast", 3)
def StormChainCast(r, v):
    t = T(0.45)
    y = 1.0 * buzz(t, 2600, 180, 0.12) + 0.9 * click(t, r, 1800, 10000, 0.003) + 0.6 * crackle(len(t), r, 110, False, 2000, 11000) * env(t, 0.003, 0.14)
    y += 0.5 * charge(t, r, 800, 3500, 0.06, 3)
    return done(y, 0.0008, 0.1)


@make("blastS", 3)
def StormChainBlast(r, v):  # một mắt xích nhảy: tách điện
    t = T(0.32)
    y = 1.1 * click(t, r, 2000, 11000, 0.002) + 0.9 * buzz(t, 3000 + 300 * v, 300, 0.05) + 0.6 * thump(t, 110, 0.05)
    return done(y)


@make("cast", 3)
def StormStepCast(r, v):  # dịch chuyển: vút lên + điện
    t = T(0.34)
    y = 0.9 * sweep(t, r, 600, 6500, 2.5) * env(t, 0.08, 0.06) + 1.0 * buzz(t, 1400, 3200, 0.08) + 0.8 * click(t, r, 2000, 10000, 0.002)
    return done(y, 0.001, 0.08)


@make("blast", 3)
def StormStepBlast(r, v):  # nổ ở hai đầu: sấm cộc
    t = T(0.9)
    y = 1.1 * click(t, r, 1200, 9000, 0.004) + 1.0 * buzz(t, 2000, 60, 0.2) + fit_to(big_drum(r, 1.0, 58 + 5 * v), len(t))
    y += 0.6 * crackle(len(t), r, 100, False, 1500, 11000) * env(t, 0.005, 0.25)
    put(y, bronze(r, 0.7, 66), 0.0, 0.45)
    return done(wet(soft(y), HALL, 0.14, 0.4), 0.0005, 0.25)


# ---------------------------------------------------------------- LƯỚT, NÉ, HẾT MANA, CHIÊU SẴN SÀNG
@make("dash", 3)
def Dash(r, v):
    t = T(0.3)
    y = 0.9 * sweep(t, r, 900, 3800 - 400 * v, 1.6) * env(t, 0.06, 0.1) + 0.5 * fit_to(tre(r, 0.7, 900), len(t)) + 0.4 * click(t, r, 1000, 6000, 0.004)
    return done(y, 0.003, 0.08)


@make("dash", 3)
def DashPerfect(r, v):  # né sát: vút + keng thủy tinh, đáng thưởng
    t = T(0.5)
    y = 0.8 * sweep(t, r, 1200, 5000, 2) * env(t, 0.05, 0.08) + 0.9 * fit_to(glass(r, pk([100, 103], v), 0.9, 0.5), len(t)) + 0.7 * click(t, r, 3000, 10000, 0.0015)
    put(y, glass(r, pk([107, 110], v), 0.6, 0.4), 0.06, 0.5)
    return done(wet(y, ROOM, 0.1, 0.2), 0.001, 0.12)


@make("tick", 3)
def NoMana(r, v):  # gõ gỗ rơi tông: hết hơi
    t = T(0.26)
    y = fit_to(go(r, 0.9, pk([240, 220], v)), len(t)) + 0.5 * thump(t, 90, 0.06, 0.8)
    y = y * (1 - 0.25 * np.clip(t / 0.2, 0, 1))
    return done(y, 0.0004, 0.06)


@make("tick", 3)
def SkillReady(r, v):  # chiêu sẵn sàng: cộc tre + chuông nhỏ
    y = out_of(0.8)
    put(y, tre(r, 0.8, 1000 + 80 * v), 0.0, 0.7)
    put(y, bell(pent(2 + v, 93), r, 0.7, 0.8), 0.03, 0.5)
    return done(y * np.exp(-T(0.8) / 0.25), 0.0004, 0.2)


@make("tick", 3)
def UiPoints(r, v):  # cộng điểm: gõ tre rồi nốt chuông bậc cao dần
    y = out_of(0.5)
    put(y, tre(r, 0.7, 880), 0.0, 0.6)
    put(y, glass(r, pent(v + 1, 91), 0.7, 0.4), 0.02, 0.7)
    return done(y, 0.0004, 0.1)


@make("ui")
def UiMerge(r, v):  # ghép Ấn: hai mảnh đồng chạm nhau, nở sáng
    y = out_of(1.1)
    put(y, bronze(r, 0.7, 120), 0.0, 0.7)
    put(y, bronze(r, 0.7, 180), 0.12, 0.6)
    for k in range(4):
        put(y, glass(r, pent(k + 3, 88), 0.6, 0.6), 0.2 + 0.07 * k, 0.5)
    return done(wet(y, HALL, 0.15, 0.4), 0.0005, 0.25)


# ---------------------------------------------------------------- HẠ QUÁI, NGƯỜI CHƠI
def wind_chimes(r, n, sec, base, vel=0.6):
    y = out_of(sec)
    for k in range(n):
        put(y, glass(r, pent(int(r.integers(0, 8)), base), vel * r.uniform(0.6, 1), 0.7), k * 0.09 + r.uniform(0, 0.03), 0.6)
    return y


@make("purify", 3)
def MobPurify(r, v):  # cốc tre "bụp" xác nhận hạ, rồi chuông gió leo bậc như đom đóm bay lên
    t = T(1.3)
    y = 0.12 * bp(noise(len(t), r), 4000, 9000) * env(t, 0.2, 0.25)
    put(y, thump(T(0.3), 150, 0.09) + 0.6 * click(T(0.3), r, 1200, 6000, 0.003), 0.0, 1.0)
    put(y, tre(r, 1.0, pk([620, 560, 700], v)), 0.0, 0.8)
    for k, i in enumerate(pk([[0, 2, 4, 5, 7], [1, 2, 4, 6, 7], [0, 3, 4, 6, 8]], v)):
        put(y, glass(r, pent(i, pk([79, 81, 76], v)), 0.75 - 0.08 * k, 0.8), 0.07 + 0.075 * k, 0.6)
    return done(wet(y, HALL, 0.2, 0.4), 0.002, 0.3)


@make("purifyBoss", 1)
def BossPurify(r, v):
    y = wind_chimes(r, 18, 3.2, 74, 0.7)
    put(y, cong(98, r, 0.9, 3.0), 0.0, 0.8)
    put(y, big_drum(r, 0.9, 52), 0.0, 0.7)
    return done(wet(y, HALL, 0.25, 0.8), 0.001, 0.5)


@make("hurt", 3)
def PlayerHurt(r, v):  # trúng đòn: thịch đục + vang đồng
    t = T(0.4)
    y = 1.0 * click(t, r, 600, 4000, 0.006) + 1.0 * fit_to(drum(70 + 8 * v, r, 0.95, 0.12, 0.5, 0.5, 0.4), len(t)) + 0.6 * sweep(t, r, 900, 200, 1.5) * env(t, 0.004, 0.08)
    put(y, bronze(r, 0.5, 92 - 8 * v), 0.0, 0.4)
    return done(wet(soft(y), ROOM, 0.08, 0.1), 0.0004, 0.1)


@make("heart", 2)
def Heartbeat(r, v):  # lub-dub rất khẽ
    t = T(0.45)
    y = out_of(0.45)
    put(y, thump(T(0.16), 52 + 3 * v, 0.07, 1.2), 0.0, 1.0)
    put(y, thump(T(0.16), 46 + 3 * v, 0.06, 1.2), 0.17, 0.8)
    return done(lp(y, 220), 0.002, 0.1)


@make("down")
def PlayerDown(r, v):  # ngất: thanh đồng trầm tụt, trống chậm
    t = T(1.8)
    y = 0.9 * thump(t, 74, 0.5, 0.8) + 0.8 * click(t, r, 500, 3000, 0.01) + 0.6 * sweep(t, r, 1400, 150, 1.4) * env(t, 0.04, 0.4)
    put(y, bronze(r, 0.8, 70), 0.0, 0.8)
    put(y, big_drum(r, 0.6, 50), 0.35, 0.6)
    return done(wet(soft(y), HALL, 0.2, 0.6), 0.001, 0.4)


@make("up")
def PlayerUp(r, v):  # tỉnh: ba nốt chuông ấm leo lên
    y = out_of(1.4)
    for k in range(3):
        put(y, bell(pent(k * 2, 76), r, 0.6 + 0.1 * k, 1.0), 0.11 * k, 0.8)
    put(y, thump(T(0.3), 130, 0.1), 0, 0.5)
    return done(wet(y, HALL, 0.2, 0.5), 0.002, 0.3)


# ---------------------------------------------------------------- QUÁI THƯỜNG: Windup (gồng), Strike (đánh), Hurt (đau); 2 bản
def taps(r, count, sec, f0, f1, vel=0.7, accel=1.0):
    """Chuỗi gõ tre nhanh dần: nhịp bước (i/(count-1))**accel."""
    y = out_of(sec + 0.4)
    for i in range(count):
        u = (i / max(count - 1, 1)) ** accel
        put(y, tre(r, vel * (0.55 + 0.45 * u), f0 + (f1 - f0) * u), u * sec, 0.9)
    return y


@make("windup", 3)
def MangWindup(r, v):  # Măng Tinh: cọt kẹt nhỏ, leo cao
    t = T(0.45)
    y = 0.8 * sweep(t, r, 600, 1700 + 150 * v, 7) * env(t, 0.3, 0.08) + 0.7 * fit_to(taps(r, 3, 0.25, 800, 1100), len(t))
    return done(y, 0.003, 0.08)


@make("strike", 3)
def MangStrike(r, v):  # bộp
    t = T(0.3)
    y = 1.0 * click(t, r, 1200, 6000, 0.004) + 1.0 * thump(t, pk([230, 260], v), 0.07, 1.5) + 0.6 * fit_to(tre(r, 0.9, 700), len(t)) + 0.5 * sweep(t, r, 2500, 600, 1.8) * env(t, 0.01, 0.06)
    return done(y)


@make("hurtMob", 3)
def MangHurt(r, v):  # chít
    t = T(0.2)
    f = 1700 * (1 + 0.4 * np.sin(np.pi * np.clip(t / 0.16, 0, 1))) + 120 * v
    y = np.sin(2 * np.pi * np.cumsum(f) / SR) * env(t, 0.004, 0.07) + 0.3 * np.sin(4 * np.pi * np.cumsum(f) / SR) * env(t, 0.004, 0.05) + 0.4 * click(t, r, 2000, 8000, 0.002)
    return done(y)


def hoot(t, f0, f1, lvl=1.0):
    f = f0 + (f1 - f0) * np.clip(t / t[-1], 0, 1)
    ph = np.cumsum(f) / SR
    y = np.sin(2 * np.pi * ph) + 0.4 * np.sin(4 * np.pi * ph) + 0.15 * np.sin(6 * np.pi * ph)
    return y * lvl


@make("windup", 3)
def CuMocWindup(r, v):  # Cú Mộc: gỗ kẽo kẹt rồi "hu" trầm
    t = T(0.55)
    y = 0.7 * sweep(t, r, 180, 420, 9) * env(t, 0.3, 0.12) + 0.8 * hoot(t, 330 - 20 * v, 270) * np.clip((t - 0.15) / 0.05, 0, 1) * np.exp(-np.maximum(0, t - 0.2) / 0.12)
    return done(y, 0.004, 0.1)


@make("strike", 3)
def CuMocStrike(r, v):  # sà xuống: vút cánh + thụp
    t = T(0.4)
    y = 1.0 * sweep(t, r, 3000, 500, 1.6) * env(t, 0.03, 0.1) + 1.0 * click(t, r, 900, 5000, 0.004) + 1.0 * thump(t, 120 + 10 * v, 0.08)
    y += 0.5 * fit_to(go(r, 0.9, 260), len(t))
    return done(y)


@make("hurtMob", 3)
def CuMocHurt(r, v):
    t = T(0.22)
    y = 0.9 * hoot(t, pk([520, 560], v), 330) * env(t, 0.006, 0.09) + 0.5 * click(t, r, 1000, 5000, 0.003)
    return done(y)


@make("windup", 3)
def TreGayWindup(r, v):  # Tre Gãy: cong tre căng, rắc nhỏ
    t = T(0.55)
    y = 0.8 * sweep(t, r, 300, 1100, 10) * env(t, 0.35, 0.1) + 0.9 * fit_to(taps(r, 3, 0.3, 500, 700, 0.9, 0.5), len(t)) + 0.5 * click(t, r, 2000, 8000, 0.002) * (t > 0.3) * (t < 0.34)
    return done(y, 0.003, 0.1)


@make("strike", 3)
def TreGayStrike(r, v):  # rắc: tre nứt toạc
    t = T(0.35)
    y = 1.2 * click(t, r, 1500, 9000, 0.004) + 0.9 * sweep(t, r, 5500, 900, 2.5) * env(t, 0.008, 0.06) + 0.9 * fit_to(tre(r, 1.0, pk([520, 580], v)), len(t)) + 0.6 * thump(t, 140, 0.06)
    return done(y)


@make("hurtMob", 3)
def TreGayHurt(r, v):
    t = T(0.2)
    y = 1.0 * click(t, r, 1500, 8000, 0.003) + 0.8 * fit_to(tre(r, 0.9, pk([680, 740], v)), len(t))
    return done(y)


@make("windup", 3)
def TreTramDotWindup(r, v):  # Tre Trăm Đốt: lạch cạch nhanh dần
    y = taps(r, 14, 0.5, 600 + 40 * v, 1300, 0.7, 0.8)
    return done(fit_to(y, int(0.6 * SR)), 0.0004, 0.1)


@make("strike", 3)
def TreTramDotStrike(r, v):  # quất cả chuỗi đốt
    t = T(0.45)
    y = fit_to(taps(r, 6, 0.1, 900, 500, 1.0, 1.0), len(t)) + 1.0 * thump(t, 100 + 8 * v, 0.1) + 1.0 * click(t, r, 900, 7000, 0.005) + 0.6 * sweep(t, r, 3500, 600, 1.8) * env(t, 0.01, 0.1)
    return done(y)


@make("hurtMob", 3)
def TreTramDotHurt(r, v):
    y = taps(r, 3, 0.07, 1000, 700, 0.9)
    return done(fit_to(y, int(0.25 * SR)))


# ---------------------------------------------------------------- BOSS MỘC TINH
@make("bossRoar", 3)
def BossRoar(r, v):  # rống: giọng cây già trầm, gỗ kẽo, đá lở
    sec = 3.0
    t = T(sec)
    u = t / sec
    f0 = 44 * swell(u, [(0, 0.8), (0.1, 1.2), (0.45, 1.1), (1, 0.6)]) * (1 + 0.04 * v)
    mouth = swell(u, [(0, 0.3), (0.12, 1), (0.6, 0.9), (1, 0.3)])
    y = voice(f0, sec, r, [(120 + 90 * mouth, 3, 1.2), (300 + 250 * mouth, 4, 0.8), (780 + 500 * mouth, 5, 0.6), (1700 + 500 * mouth, 5, 0.25)], 0.55, 22, 0.3, 0.9, 0.5, 1.8, 0.01) * swell(u, [(0, 0), (0.03, 1), (0.14, 0.75), (0.28, 0.45), (0.4, 1), (0.55, 0.7), (0.75, 0.3), (1, 0)])
    y += 0.4 * sweep(t, r, 120, 700, 10) * env(t, 0.5, 0.8) * (1 + 0.5 * np.sin(2 * np.pi * 7 * t))
    y += 0.8 * fit_to(big_drum(r, 1.0, 40), len(t)) * np.exp(-t / 0.4) + 0.6 * click(t, r, 200, 3000, 0.02)
    put(y, bronze(r, 0.8, 55), 0.0, 0.6)
    y += 0.5 * crackle(len(t), r, 30, False, 300, 3000) * env(t, 0.4, 0.9)  # đá và vỏ cây lở
    return done(wet(soft(1.2 * y), HALL, 0.16, 1.0), 0.003, 0.5)


@make("bossStep", 3)
def BossStep(r, v):
    t = T(0.8)
    y = 1.0 * fit_to(big_drum(r, 1.0, 46 + 4 * v), len(t)) * np.exp(-t / 0.18) + 0.9 * click(t, r, 200, 2500, 0.012) + 0.6 * sweep(t, r, 300, 120, 6) * env(t, 0.1, 0.2)
    y += 0.5 * crackle(len(t), r, 40, False, 300, 2500) * env(t, 0.02, 0.2)
    return done(wet(soft(y), ROOM, 0.12, 0.3), 0.0006, 0.2)


@make("bossSlam", 3)
def BossSlam(r, v):  # quật cành: vút to rồi nện
    t = T(1.1)
    y = 0.9 * sweep(t, r, 600, 2500, 1.4) * env(t, 0.1, 0.05) * (t < 0.2)
    tt = np.maximum(t - 0.18, 0)
    h = (t >= 0.18)
    y += h * (1.2 * click(tt, r, 400, 5000, 0.01) + 1.0 * fit_to(big_drum(r, 1.0, 44 + 4 * v), len(t)) * 0 + 1.0 * thump(tt, 50 + 3 * v, 0.3, 1.2) + 0.8 * sweep(tt + 0.001, r, 1200, 150, 1.2) * env(tt, 0.01, 0.2))
    put(y, bronze(r, 0.9, 60), 0.18, 0.6)
    y += h * 0.5 * crackle(len(t), r, 50, False, 300, 3500) * env(tt, 0.01, 0.35)
    return done(wet(soft(1.1 * y), HALL, 0.2, 0.6), 0.002, 0.3)


@make("bossRoot", 3)
def BossRoots(r, v):  # rễ chạy dưới đất rồi trồi: ì ầm leo cao, rắc
    t = T(1.2)
    y = 0.9 * sweep(t, r, 80, 450, 4) * np.clip(t / 0.9, 0, 1) ** 1.5 * (1 + 0.5 * np.sin(2 * np.pi * 9 * t))
    y += 0.7 * crackle(len(t), r, 35, False, 500, 4000) * np.clip(t / 0.9, 0, 1)
    put(y, 1.2 * click(T(0.3), r, 800, 6000, 0.008) + 0.9 * thump(T(0.3), 62 + 4 * v, 0.2), 0.9, 1.0)
    return done(wet(soft(y), ROOM, 0.12, 0.3), 0.01, 0.2)


@make("bossThorn", 3)
def BossThorns(r, v):  # vòng gai lan ra: xào xạc sắc, nhiều tách nhỏ
    t = T(1.0)
    y = 0.9 * sweep(t, r, 1500, 5500, 2.2) * env(t, 0.3, 0.3) + 1.0 * crackle(len(t), r, 90, False, 1500, 9000) * env(t, 0.1, 0.5)
    y += 0.7 * click(t, r, 1000, 7000, 0.01) + 0.7 * thump(t, 90 + 6 * v, 0.12)
    return done(wet(y, ROOM, 0.1, 0.2), 0.002, 0.2)


@make("bossStun", 1)
def BossStun(r, v):  # choáng: chuông méo chao đảo rơi tông + thịch
    t = T(1.3)
    y = 0.9 * thump(t, 70, 0.3, 1.0)
    for k in range(5):
        put(y, bell(pent(5 - k, 70) - 0.0, r, 0.8 - 0.1 * k, 0.9), 0.14 * k, 0.6)
    y += 0.5 * sweep(t, r, 1800, 200, 3) * env(t, 0.02, 0.3)
    return done(wet(y, HALL, 0.2, 0.5), 0.001, 0.3)


@make("bossGong", 2)
def BossGong(r, v):  # cồng báo: ba nhịp trầm sáng ngời
    y = out_of(4.0)
    put(y, cong(pk([92, 98], v), r, 1.0, 4.0), 0.0, 1.0)
    put(y, bronze(r, 0.7, 62), 0.0, 0.6)
    put(y, bronze(r, 0.9, 262), 0.0, 0.4)  # ánh đồng ở trên, không thì chỉ còn tiếng ù
    return done(wet(y, HALL, 0.22, 0.8), 0.001, 0.8)


# ---------------------------------------------------------------- HỢP HƠI, đúng mốc 06 mục 4 (3,2 giây)
def choir(sec, f0, f1, r, lvl):
    """Giọng rồng ngân: hai giọng lệch nhẹ qua khoang miệng mở dần."""
    n = int(sec * SR)
    t = np.arange(n) / SR
    f = f0 + (f1 - f0) * np.clip(t / sec, 0, 1)
    y = voice(f, sec, r, [(500, 5, 1.0), (1100, 6, 0.5), (2600, 6, 0.15)], 0.1, 20, 0.05, 1.2, 0.1, 1.2, 0.006)
    y2 = voice(f * 1.004, sec, r, [(600, 5, 1.0), (1300, 6, 0.4), (2800, 6, 0.12)], 0.1, 23, 0.05, 1.2, 0.1, 1.2, 0.006)
    return (y + y2) * lvl * np.sin(np.pi * np.clip(t / sec, 0, 1)) ** 0.5


@make("fusion")
def FusionScene(r, v):
    """0,0 trống dồn | 0,2-0,9 rồng phụ ngân | 0,9-1,5 hai giọng hòa | 1,5 lặng nửa nhịp | 1,6-3,0 chiêu nổ | 3,0-3,2 ngân tắt."""
    y = out_of(3.2)
    pre = out_of(3.2)
    for k in range(10):  # trống dồn: nhanh dần, mạnh dần, tới 1,4
        at = 1.4 * (k / 10) ** 1.3
        put(pre, drum(70 + 4 * (k % 3), r, 0.55 + 0.04 * k, 0.12, 0.4, 0.5, 0.4), at, 1.0)
    put(pre, bronze(r, 0.9, 98), 0.0, 0.8)
    put(pre, choir(0.8, 196, 210, r, 0.5), 0.2, 0.7)
    put(pre, choir(0.6, 196, 220, r, 0.5), 0.9, 0.8)
    put(pre, choir(0.6, 294, 330, r, 0.45), 0.9, 0.8)
    t = T(3.2)
    gate = np.interp(t, [0, 1.44, 1.52, 1.6], [1, 1, 0.01, 0.01])  # lặng nửa nhịp trước khi nổ
    y += 0.5 * pre * gate
    tt = np.maximum(t - 1.6, 0)
    h = t >= 1.6
    boom = h * (1.2 * click(tt, r, 600, 7000, 0.01) + 1.0 * thump(tt, 52, 0.5, 1.4) + 0.8 * sweep(tt + 0.001, r, 3000, 200, 1.0) * env(tt, 0.02, 0.4)
                + 0.5 * crackle(len(t), r, 70, False, 500, 6000) * env(tt, 0.03, 0.6))
    y += np.tanh(boom)
    put(y, cong(98, r, 1.0, 1.7), 1.6, 0.9)
    put(y, bronze(r, 1.0, 66), 1.6, 0.8)
    put(y, big_drum(r, 1.0, 50), 1.6, 0.8)
    return done(wet(y, HALL, 0.12, 0.2)[: int(3.2 * SR)], 0.0005, 0.2)


def scatter(r, sec, maker, times, gain=0.6):
    """Rải nhiều tiếng ngắn (mỗi cái do maker(r, k) làm ra) tại các thời điểm cho trước."""
    y = out_of(sec)
    for k, at in enumerate(times):
        put(y, maker(r, k), at, gain)
    return y


def pair_layer(name, fn):
    CHIEN[f"FusionPair_{name}"] = (lambda r, fn=fn: done(fit_to(fn(r, T(1.4)), int(1.4 * SR)), 0.001, 0.2), "pair")


def _tornado(r, t):
    y = 0.9 * sweep(t, r, 250, 1600, 1.3) * env(t, 0.2, 0.8) * (1 + 0.4 * np.sin(2 * np.pi * 8 * t))
    return y + 0.7 * crackle(len(t), r, 70, False, 600, 5000) * env(t, 0.1, 0.7) + 0.7 * thump(t, 60, 0.4)


def _steam(r, t):
    y = 0.9 * bp(noise(len(t), r), 2500, 9000) * env(t, 0.08, 0.6) + 0.7 * sweep(t, r, 700, 300, 3) * env(t, 0.2, 0.5) + 0.8 * thump(t, 70, 0.3)
    return y + scatter(r, 1.4, lambda q, k: thump(T(0.1), 300 + 60 * k, 0.04), [0.2 * k for k in range(5)], 0.4)[: len(t)]


def _plasma(r, t):
    tt = np.maximum(t - 0.55, 0.001)
    y = 0.8 * sweep(t, r, 300, 5000, 4) * np.clip(t / 0.5, 0, 1) ** 2 * (t < 0.55)
    return y + (t >= 0.55) * (1.0 * buzz(tt, 800, 90, 0.5) + 1.0 * thump(tt, 56, 0.4))


def _crystal(r, t):
    rain = scatter(r, 1.4, lambda q, k: glass(q, pent(int(q.integers(0, 10)), 84), 0.7, 0.5), [0.09 * k for k in range(14)], 0.5)
    return rain + 0.5 * fit_to(shatter(r, 1.4, 14, 0.4, 84, 106), len(t))


def _aurora(r, t):
    y = 0.5 * sweep(t, r, 800, 3200, 5) * env(t, 0.5, 0.6)
    return y + scatter(r, 1.4, lambda q, k: bell(pent(k * 2, 79), q, 0.5, 1.2), [0.15 * k for k in range(5)], 0.5)


def _thunder(r, t):
    y = 1.0 * buzz(t, 1800, 50, 0.4) + 0.9 * thump(t, 48, 0.5) + 0.8 * crackle(len(t), r, 110, False, 1500, 11000) * env(t, 0.02, 0.5)
    return y + 0.5 * sweep(t, r, 200, 900, 2) * env(t, 0.3, 0.5)


def _resonance(r, t):
    return fit_to(gong(98, r, 0.9, 1.4, 1.0, 0.1), len(t)) + 0.8 * fit_to(gong(147, r, 0.7, 1.4, 0.9, 0.1), len(t)) + 0.7 * thump(t, 49, 0.4)


for _n, _f in (("FireTornado", _tornado), ("SteamSpring", _steam), ("PlasmaCannon", _plasma), ("CrystalRain", _crystal), ("AuroraSnow", _aurora), ("ThunderSpout", _thunder), ("Resonance", _resonance)):
    pair_layer(_n, _f)


# ---------------------------------------------------------------- dựng
def render_one(name):
    global CUR
    fn, group = CHIEN[name]
    base = name.rstrip("0123456789")
    CUR = FLAVORS[(int(name[len(base):]) - 1) % 3] if base in VARIANTS else FLAVORS[0]
    y = fn(rng_of(zlib.crc32(name.encode())))
    if CUR["air"] and group not in ("tick", "hurtMob", "purify", "hitL"):  # bản thoáng: thêm một lớp hơi sáng tắt chậm
        t = np.arange(len(y)) / SR
        y = y + CUR["air"] * 0.12 * np.max(np.abs(y)) * bp(noise(len(y), rng_of(7)), 3000, 9000) * env(t, 0.02, 0.18)
    y = np.asarray(y, dtype=np.float64)
    assert np.isfinite(y).all(), name
    return finish_short(y, GROUPS[group], group in ("hitL", "hitH"), group in PUNCH, group == "hitL")


def loud_of(x, sec):
    w = int(sec * SR)
    c = np.cumsum(_k_weight(np.pad(x, (0, w))[:, None])[:, 0] ** 2)
    return -0.691 + 10 * np.log10(np.max((c[w:] - c[:-w]) / w) + 1e-12)


def finish_short(x, loud, hit=False, punch=False, light=False):
    x = x - np.mean(x)
    x = hp(x, 28)
    x = shelf(x, 3800, -4.5)  # dịu tai: bớt dải 4-10 kHz để không mệt sau 30 phút
    x = lp(x, 13000, 1)
    k = int(0.010 * SR)
    if not hit:
        top = np.max(np.abs(x)) + 1e-9
        x = top * np.tanh(0.9 * x / top) / np.tanh(0.9)
    if hit:  # tiếng trúng: phần sau 10 ms không được to hơn đầu va (đầu va < 10 ms). Hạ bằng đường hệ số mượt, không bóp méo
        from scipy.ndimage import maximum_filter1d, uniform_filter1d
        c = 0.42 * np.max(np.abs(x[:k])) + 1e-9  # thân thấp hơn đầu va khoảng 7,5 dB: nghe 'cạch' rõ
        env_ = uniform_filter1d(maximum_filter1d(np.abs(x), int(0.004 * SR)), int(0.003 * SR))
        gain = np.minimum(1.0, c * np.exp(-np.arange(len(x)) / SR / (0.09 if light else 0.2)) / np.maximum(env_, 1e-9))
        gain[:k] = 1.0
        x = x * uniform_filter1d(gain, int(0.003 * SR))
    # Loa điện thoại mất hết dưới 200 Hz: sinh họa âm 160-700 Hz từ phần trầm để tiếng trống, cồng, nhịp tim vẫn nghe được
    low = lp(x, 130)
    e = lfilter([1 - np.exp(-1 / (0.02 * SR))], [1, -np.exp(-1 / (0.02 * SR))], np.abs(low)) + 1e-6  # họa âm tắt dần theo đúng tiếng gốc
    dry, extra = x, bp(e * np.tanh(3 * low / e + 0.6), 160, 700)
    for amount in (0.4, 0.8, 1.5, 2.5, 4.0, 6.0):  # tăng tới khi phần nghe được trên loa điện thoại chỉ kém bản đầy dưới 6 dB
        x = dry + amount * extra
        if loud_of(x, 0.1) - loud_of(hp(hp(x, 250), 250), 0.1) < 6:
            break
    if punch:
        fast, slow = (lfilter([1 - k], [1, -k], np.abs(x)) for k in (np.exp(-1 / (tau * SR)) for tau in (0.0015, 0.03)))
        gain = np.clip(fast / (slow + 1e-6 + 0.02 * fast.max()), 1, 2.6)  # nổi đầu va: tiếng nổ phải "đấm" rồi mới tan
        x = x * lfilter([0.02], [1, -0.98], gain - 1) + x
    x = x * db(loud - loud_of(x, 0.1 if hit else 0.4))  # tiếng trúng đo cửa sổ 100 ms vì cửa sổ 400 ms làm loãng tiếng ngắn
    y = limit(x, -2.3, 0.002, 0.06)
    return fade(y - np.mean(y), 0.0002, 0.02)


def one(name):
    import soundfile as sf
    y = render_one(name)
    sf.write(str(OUT / "tmp" / f"{name}.wav"), y.astype(np.float32), SR, subtype="FLOAT")
    return f"{name:22s} {len(y) / SR:5.2f}s"


if __name__ == "__main__":
    from multiprocessing import Pool
    (OUT / "tmp").mkdir(parents=True, exist_ok=True)
    names = sys.argv[1:] or sorted(CHIEN)
    with Pool(8) as pool:
        for line in pool.imap_unordered(one, names):
            print(line, flush=True)
