"""Mesh riêng của Cầu Lửa và Vườn Băng: lưỡi lửa khối, chùm nổ, hoa băng nhiều cánh, băng bám chân quái.
Chạy: blender -b --python art/vfx/aura_build.py -- spell VfxFlameHorn VfxFireBurst VfxIceBloom VfxIceFoot"""
import math
import numpy as np
TAU = 2 * math.pi


def build(V):
    M, finish, chain, rnd = V.M, V.finish, V.chain, V.rnd
    CORE, LIGHT, MID, DARK, INK = V.F_CORE, V.F_LIGHT, V.F_MID, V.F_DARK, V.F_INK
    WHITE = V.hexc('#FFFDF0')

    def out_tri(m, t, c, ctr):
        n = np.cross(t[1] - t[0], t[2] - t[0])
        if np.linalg.norm(n) > 1e-7:
            m.tri(*(t if np.dot(n, sum(t) / 3 - ctr) > 0 else t[::-1]), c)

    # lưỡi lửa khối: ngọn nhọn về -Y, bụng phồng, mép màu răng cưa; 5 xương dọc thân (b1 = ngọn)
    m = M('VfxFlameHorn'); L = 6.0; n = 6
    prof = [(0, 0), (.16, .20), (.34, .44), (.52, .70), (.70, .88), (.86, .72), (1, .15)]
    cols = [DARK, DARK, MID, LIGHT, CORE, CORE]
    rows = []
    for j, (t, r) in enumerate(prof):
        hook = .55 * (1 - t) ** 2 - .15
        rows.append([np.array([.55 * r * math.cos(TAU * i / n), L * (t - .5) + (.34 if i % 2 else -.34) * (1 if 1 < j < 6 else 0), hook + r * math.sin(TAU * i / n)]) for i in range(n)])
    for j in range(len(prof) - 1):
        ctr = sum(rows[j] + rows[j + 1]) / (2 * n)
        for i in range(n):
            a, b, c, d = rows[j][i], rows[j][(i + 1) % n], rows[j + 1][i], rows[j + 1][(i + 1) % n]
            out_tri(m, (a, b, c), cols[j], ctr); out_tri(m, (b, d, c), cols[j], ctr)
    m.hull(.13, INK); chain(m, 5, -L / 2, L / 2)

    # chùm nổ quay về camera: sao 9 cánh lệch, viền mực, cam, vàng, lõi trắng
    m = M('VfxFireBurst'); K = 9
    for lyr, (k, col) in enumerate(((1.06, INK), (1.0, MID), (.78, LIGHT), (.52, WHITE))):
        for side in (1, -1):
            P = []
            for i in range(K * 2):
                a = TAU * (i + .35 * (rnd(i, 3) - .5)) / (K * 2)
                r = (4.6 + 1.5 * rnd(i, 7)) if i % 2 == 0 else 2.5
                r = r * k + (.38 if lyr == 0 else 0)
                P.append(np.array([r * math.cos(a), -.05 * lyr * side, r * math.sin(a)]))
            o = np.array([0, -.05 * lyr * side, 0])
            for i in range(K * 2):
                t = (o, P[i], P[(i + 1) % (K * 2)]); m.tri(*(t if side > 0 else t[::-1]), col)
    finish(m)

    IC, IL, IM, ID, IK, LAV = V.I_CORE, V.I_LIGHT, V.I_MID, V.I_DARK, V.I_INK, V.I_LAV

    def crystal(m, base, up, length, w, turn):
        """cánh pha lê: gốc thon, phình ở 1/3, vai vát, ngọn nhọn; mỗi mặt một sắc"""
        up = np.array(up, float); up /= np.linalg.norm(up)
        s = np.cross(up, [0, 1, 0]); s /= np.linalg.norm(s); f = np.cross(s, up)
        base = np.array(base, float); k = 5
        ring = lambda t, r: [base + up * length * t + (s * math.cos(TAU * i / k + turn) + f * math.sin(TAU * i / k + turn) * .8) * r * w for i in range(k)]
        A, B, C, T = ring(0, .45), ring(.34, 1.0), ring(.72, .80), base + up * length + s * w * .15
        face = [IC, IL, IM, LAV, IL]; low = [IM, ID, ID, IM, ID]; tip = [IC, IC, IL, IC, IM]
        ctr = base + up * length * .5
        for i in range(k):
            j = (i + 1) % k
            out_tri(m, (A[i], A[j], B[i]), low[i], ctr); out_tri(m, (A[j], B[j], B[i]), low[i], ctr)
            out_tri(m, (B[i], B[j], C[i]), face[i], ctr); out_tri(m, (B[j], C[j], C[i]), face[i], ctr)
            out_tri(m, (C[i], C[j], T), tip[i], ctr)

    # hoa băng: 5 cánh, mỗi cánh một xương ở gốc nên nở ra, lảo đảo và vỡ rời được
    m = M('VfxIceBloom'); bones = []
    for i, (l, w) in enumerate(((4.4, .74), (3.3, .60), (2.9, .56), (2.3, .50), (2.0, .46))):
        c = np.array([(i - 2) * 2.6, 0, 0]); bones.append(c); m.tag = str(i); crystal(m, c, (0, 0, 1), l, w, i * .9)
    m.hull(.11, IK); finish(m, bones, lambda p, t: [(int(t), 1)])

    # băng bám chân: phiến mỏng gãy cạnh và vài mầm băng thấp quanh mép
    m = M('VfxIceFoot'); K = 9
    P = [np.array([math.cos(TAU * i / K), math.sin(TAU * i / K), 0]) * (2.5 + .7 * (rnd(i, 2) - .5) + (.35 if i % 2 else 0)) for i in range(K)]
    c0 = np.array([0, 0, .16])
    for i in range(K):
        a, b = P[i], P[(i + 1) % K]; ia, ib = a * .62 + c0, b * .62 + c0
        for t, col in (((c0, ia, ib), IL if i % 2 else IC), ((ia, a, ib), IM), ((a, b, ib), IL)): m.tri(*t, col)
        o, q = a * 1.07 - [0, 0, .02], b * 1.07 - [0, 0, .02]; m.tri(a, o, q, IK); m.tri(a, q, b, IK)
    s = M('mam')
    for i in range(6):
        a = TAU * (i + .3 * rnd(i, 4)) / 6; d = np.array([math.cos(a), math.sin(a), 0])
        crystal(s, d * 1.7, d * .75 + np.array([0, 0, 1.0]), 1.0 + .6 * rnd(i, 9), .28, i)
    s.hull(.08, IK); m.add(s); finish(m)
