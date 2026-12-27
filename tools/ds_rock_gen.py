# -*- coding: utf-8 -*-
"""水月的山石（docs/458 §3，旋钮 render/ds_seabed）：程序生成，不用外部素材，固定种子、重跑结果一样。只换图：画布大小、站的位置、挡路的范围都和原来的 terrain_ridge / terrain_peak 一样。

  ds_ridge_a / b / c  128×80 —— 一堆棱面石块（顶替 terrain_ridge）
  ds_peak_a / b / c   96×96  —— 几根石柱挤成的石峰（顶替 terrain_peak）

原作依据（PRTS 关卡地图，只看图、没用原图像素；https://torappu.prts.wiki/assets/map_preview/<编号>.png）：
  第三、四层两侧堆着的石块：切出来的大棱面，顶面灰绿，棱边镶着黄绿的苔，侧面和石缝近乎全黑，底下垫着一层层扁石    ro2_n_3_4 、 ro2_n_4_2
  第五层背后那排黑色碎岩：同样的棱面，灰                                                                          ro2_n_5_5
做法：每块石头是几个平面切出来的立体，按游戏的俯视角度投到画面上，光从右上来，逐块算受光、互相遮挡和落在别的石头上的影子，再压到几档颜色、棱边提亮、缝里压黑。

用法：py -3.12 tools/ds_rock_gen.py [预览图路径]
"""
import math, os, sys
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from ds_seabed_gen import OUT, cells, crnd, save, soft

STONE = np.array([(6, 12, 18), (13, 23, 30), (24, 38, 45), (38, 55, 61), (55, 74, 77), (78, 97, 95), (110, 127, 119), (150, 165, 150)], np.uint8)
MOSS = np.array([(17, 38, 20), (36, 66, 22), (62, 98, 28), (98, 134, 40), (140, 164, 72)], np.uint8)
KV, KZ = 0.72, 0.694                                             # 地面往下一格、往上一格，在画面上各占多少
VIEW = np.array([0.0, -KZ, -KV])                                 # 视线：往里、往下
SUN = np.array([0.62, 0.30, 0.72])
SUN = SUN / np.linalg.norm(SUN)


def stone(r, x, y, z, a, b, h, tilt=0.12, sides=7, flat=False, lean=(0.0, 0.0), taper=(0.0, 0.30)):
    """一块石头 = 一组平面。x 右、y 朝镜头、z 上；a、b、h 半宽 / 半深 / 半高"""
    n = [(r.uniform(-tilt, tilt), r.uniform(-tilt, tilt) + 0.05, 1.0)]                    # 顶面
    t0 = r.uniform(0, 6.28)
    for i in range(sides):                                       # 侧面，微微往里收
        t = t0 + (i + r.uniform(-0.28, 0.28)) * 2 * math.pi / sides
        n.append((math.cos(t), math.sin(t), r.uniform(*taper)))
    for i in range(3 if flat else 5):                            # 顶边切掉的斜面
        t = t0 + (i + r.uniform(-0.3, 0.3)) * 2 * math.pi / (3 if flat else 5) + 0.5
        e = r.uniform(0.7, 1.2)
        n.append((math.cos(t), math.sin(t), e))
    n.append((0, 0, -1.0))
    n = np.array(n, float)
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    d = np.sqrt((a * n[:, 0]) ** 2 + (b * n[:, 1]) ** 2 + (h * n[:, 2]) ** 2)
    k = np.array([r.uniform(0.80, 0.96) for _ in range(len(n))])
    k[0], k[-1] = 0.86, 1.0
    if not flat:
        k[1 + sides:-1] *= 0.93
    if lean != (0.0, 0.0):                                       # 整块歪着立：越高越往一边偏
        n[:, 2] -= n[:, 0] * lean[0] + n[:, 1] * lean[1]
    return np.array([x, y, z + h]), n, d * k


def cast(P, D, st):
    """每条线打在这块石头的哪个面、多远；打不中 = inf"""
    c, n, d = st
    q = P - c
    nd = n @ D
    num = d - q @ n.T
    with np.errstate(divide="ignore", invalid="ignore"):
        t = num / nd
    en = np.where(nd < -1e-9, t, -np.inf)
    ex = np.where(nd > 1e-9, t, np.inf)
    f = en.argmax(-1)
    t0, t1 = en.max(-1), ex.min(-1)
    par = ((np.abs(nd) <= 1e-9) & (num < 0)).any(-1)
    return np.where((t0 < t1) & ~par, t0, np.inf), f


def render(stones, w, h, v0, seed, moss=1.0, strata=0.0, gain=0.35):
    yy, xx = np.mgrid[0:h, 0:w].astype(float)
    P = np.stack([xx - w / 2 + 0.5, (yy + 0.5 - v0) / KV, np.zeros_like(xx)], -1) - VIEW * 400
    best = np.full((h, w), np.inf)
    who, face = np.full((h, w), -1), np.full((h, w), -1)
    for i, s in enumerate(stones):
        t, f = cast(P, VIEW, s)
        k = t < best
        best[k], who[k], face[k] = t[k], i, f[k]
    on = who >= 0
    H = P + VIEW * np.where(on, best, 0)[..., None]              # 打中的点
    N = np.zeros((h, w, 3))
    for i, s in enumerate(stones):
        k = who == i
        N[k] = s[1][face[k]]
    lit = np.ones((h, w), bool)                                  # 被别的石头挡住光没有
    Q = H + N * 0.05
    for i, s in enumerate(stones):
        t, _ = cast(Q, SUN, s)
        te = np.where((t > 0.6) & np.isfinite(t), t, np.inf)
        lit &= ~(np.isfinite(te) & (who != i))
    dif = np.clip(N @ SUN, 0, 1)
    c, c2 = cells(seed, 5, 3, w, h), cells(seed + 1, 3, 2, w, h)
    r1, r2 = crnd(seed + 2, c), crnd(seed + 3, c2)
    rf = np.random.RandomState(seed + 4).rand(len(stones), 24)
    fr = np.where(on, rf[np.maximum(who, 0), np.maximum(face, 0)], 0)
    v = 0.7 + gain + dif * (4.6 if strata <= 0 else 5.4) + (fr - 0.5) * 0.9 + (r1 - 0.5) * 0.9 + (r2 - 0.5) * 0.35
    v -= np.where(lit, 0, 1.7)
    v -= np.clip(1.6 - H[..., 2] * 0.22, 0, 1.6)                 # 越贴地越暗
    v += np.clip((H[..., 2] - 26) * 0.012, 0, 0.6)
    if strata > 0:                                               # 竖着剥落的一条条
        k3 = cells(seed + 7, 3, 13, w, h)
        v += np.where(on & (N[..., 2] < 0.62), (crnd(seed + 8, k3) - 0.45) * 2.3, 0)
    tone = np.clip(np.round(v), 0, 6).astype(int)

    def nb(a, dy, dx, fill):
        b = np.full_like(a, fill)
        b[max(0, dy):h + min(0, dy), max(0, dx):w + min(0, dx)] = a[max(0, -dy):h - max(0, dy), max(0, -dx):w - max(0, dx)]
        return b
    up = N[..., 2] > 0.62                                        # 朝上的面
    edge = np.zeros((h, w), bool)
    for dy, dx in ((-1, 0), (0, -1), (0, 1)):                    # 同一块石头换面的那条棱：朝上的那一侧提亮
        w2, f2 = nb(who, dy, dx, -1), nb(face, dy, dx, -1)
        u2 = nb(N[..., 2], dy, dx, 0.0)
        edge |= on & (w2 == who) & (f2 != face) & (N[..., 2] > u2 + 0.05)
    tone = np.where(edge & lit & (r1 > 0.35), np.minimum(7, tone + 1 + (r2 > 0.5)), tone)
    if strata > 0:                                               # 断层：立面上隔一段横着错开一道，上沿黑、下沿亮，断断续续
        tl = (rf[np.maximum(who, 0), 22] - 0.5) * 0.9                # 每根柱子断口往哪边斜
        lv = np.floor((H[..., 2] + H[..., 0] * tl) / strata + rf[np.maximum(who, 0), 23] * 3 + (fr - 0.5) * 0.9 + (r1 - 0.5) * 0.30)
        side = on & ~up
        cut = side & (nb(lv, -1, 0, 0.0) != lv) & (nb(who, -1, 0, -1) == who) & (nb(face, -1, 0, -1) == face) & (r1 > 0.42)
        tone = np.where(cut, np.maximum(0, tone - 2), tone)
        tone = np.where(nb(cut, 1, 0, False) & side & lit & (r2 > 0.25), np.minimum(7, tone + 2), tone)
    seam = np.zeros((h, w), bool)                                # 两块石头之间：远的那块贴缝一格压黑
    for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
        w2, t2 = nb(who, dy, dx, -1), nb(best, dy, dx, np.inf)
        seam |= on & (w2 >= 0) & (w2 != who) & (t2 < best - 0.4)
    tone = np.where(seam, 0, tone)
    im = np.zeros((h, w, 4), np.uint8)
    im[on, :3] = STONE[tone[on]]
    im[on, 3] = 255
    # 苔：一片一片长在朝上的面上，靠棱的地方厚、往里散开；不是每块都有
    dist = np.full((h, w), 9)
    cur = on & up & ~seam
    b = np.zeros((h, w), bool)
    for dy, dx in ((-1, 0), (0, -1), (0, 1), (1, 0)):
        b |= cur & ((nb(who, dy, dx, -1) != who) | (nb(face, dy, dx, -1) != face))
    for d in range(5):
        dist[b & (dist == 9)] = d
        g = np.zeros((h, w), bool)
        for dy, dx in ((-1, 0), (0, -1), (0, 1), (1, 0)):
            g |= nb(b, dy, dx, False)
        b = g & cur & (dist == 9)
    rs = np.random.RandomState(seed + 5).rand(len(stones))
    have = np.where(on, rs[np.maximum(who, 0)], 0) * 0.5
    pt = soft(seed + 6, (9, 17), w, h, 1.5)
    pt = (pt - pt.min()) / (pt.max() - pt.min())
    ms = cur & (pt * 1.25 - have - np.minimum(dist, 5) * 0.07 + (r1 - 0.5) * 0.34 > 0.44 / max(moss, 0.1))
    mv = np.where(lit, 2, 1) + (r1 > 0.72) - (r2 < 0.22) + (edge & lit & (r2 > 0.6))
    im[ms, :3] = MOSS[np.clip(mv, 0, 4)][ms]
    dr = np.zeros((h, w), bool)                                  # 从棱上挂下来几格
    src = ms & (nb(face, -1, 0, -1) != face) & (nb(who, -1, 0, -1) == who)
    for d in range(1, 5):
        g = nb(src, d, 0, False) & on & ~up & (r1 > 0.30 + d * 0.13) & (nb(who, d, 0, -1) == who)
        im[g, :3] = MOSS[1 if d < 3 else 0]
    out = np.zeros((h, w), bool)                                 # 外沿一格描边，和场上别的景物一样
    for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
        out |= nb(on, dy, dx, False)
    out &= ~on
    im[out] = (4, 9, 14, 255)
    return im


def ridge(i):
    """一堆石块：中间高两头低，后排高前排矮，脚边散着小的"""
    r = np.random.RandomState(700 + i)
    L = ([(-8, -8, 0, 23, 13, 19), (20, -7, 0, 18, 12, 14), (-33, -5, 0, 15, 11, 12), (3, 3, 0, 20, 9, 8), (41, -2, 0, 14, 10, 8), (-47, 0, 0, 10, 8, 6), (-22, 5, 0, 13, 7, 5), (28, 5, 0, 13, 7, 5)],
         [(18, -8, 0, 22, 13, 18), (-15, -8, 0, 19, 12, 15), (-39, -3, 0, 15, 11, 9), (43, -4, 0, 13, 10, 10), (-3, 3, 0, 20, 8, 8), (32, 5, 0, 13, 7, 5), (-26, 5, 0, 14, 7, 5), (52, 2, 0, 7, 6, 4)],
         [(0, -8, 0, 27, 13, 15), (-28, -6, 0, 17, 12, 17), (31, -6, 0, 16, 11, 12), (-46, 0, 0, 11, 9, 7), (-9, 4, 0, 17, 8, 7), (17, 4, 0, 14, 8, 6), (47, 0, 0, 10, 8, 6), (-30, 5, 0, 11, 6, 5)])[i]
    s = [stone(r, *q, sides=int(r.randint(6, 9)), lean=(r.uniform(-0.18, 0.18), 0.0)) for q in L]
    x, y, z, a, b, h = L[0]
    s.append(stone(r, x + r.uniform(-5, 5), y - 1, h * 1.66, a * 0.72, b * 0.75, 6, 0.2, 6, True))        # 最高那块上面压一片扁石
    for _ in range(9):                                           # 脚边碎石
        t = r.uniform(0.1, 3.04)
        s.append(stone(r, math.cos(t) * r.uniform(46, 55), math.sin(t) * r.uniform(8, 12), 0, r.uniform(2.5, 5), r.uniform(2.5, 4), r.uniform(1.5, 3), sides=5))
    return render(s, 128, 80, 80 - 13.5, 710 + i * 10)


def peak(i):
    """石峰：几根上细下粗的石柱挤在一起，中间那根最高，两边依次矮下去、都往中间靠；柱身横着错开几道断层，脚下堆着石块"""
    r = np.random.RandomState(800 + i)
    L = ([(2, -10, 13, 10, 104, 0.02), (-9, -8, 11, 9, 82, 0.10), (13, -8, 11, 9, 72, -0.08), (-18, -6, 10, 8, 58, 0.14), (22, -5, 10, 8, 50, -0.14), (4, -3, 11, 7, 60, -0.03), (-28, -3, 9, 8, 34, 0.18), (31, -2, 8, 7, 28, -0.18), (-7, 1, 10, 6, 40, 0.05), (14, 2, 10, 6, 30, -0.06)],
         [(-5, -10, 13, 10, 98, 0.05), (8, -9, 12, 9, 88, -0.03), (19, -7, 10, 8, 62, -0.12), (-17, -7, 11, 8, 66, 0.10), (-27, -4, 9, 8, 42, 0.18), (28, -4, 9, 8, 38, -0.16), (0, -2, 11, 7, 52, 0.0), (12, 1, 10, 6, 36, -0.05), (-12, 1, 10, 6, 30, 0.08)],
         [(6, -10, 13, 10, 90, -0.03), (-8, -9, 12, 10, 102, 0.05), (18, -8, 11, 9, 68, -0.10), (-20, -6, 11, 8, 56, 0.14), (28, -4, 9, 8, 40, -0.17), (-30, -2, 8, 7, 28, 0.18), (-1, -2, 11, 7, 46, 0.02), (11, 1, 10, 6, 34, -0.05), (-13, 1, 10, 6, 36, 0.08)])[i]
    s = []
    for x, y, a, b, H, ln in L:                                  # 柱子的立面往里收，收到顶上只剩一小块斜面
        tp = 0.42 * a / (H * 0.5)
        s.append(stone(r, x + ln * H * 0.5, y, 0, a * 0.74, b * 0.78, H * 0.5, 0.6, int(r.randint(6, 10)), False, (ln, -0.03), (tp * 0.7, tp * 1.5)))
    for q in ([(-17, 10, 11, 7, 8), (12, 11, 12, 6, 7), (-32, 4, 8, 6, 6), (32, 5, 8, 6, 5), (-3, 11, 7, 4, 4)], [(-12, 11, 12, 6, 8), (17, 10, 12, 7, 7), (34, 4, 7, 6, 5), (3, 11, 7, 4, 4)], [(13, 11, 12, 6, 7), (-18, 10, 12, 7, 8), (-34, 3, 7, 6, 5), (-2, 11, 8, 4, 4)])[i]:
        s.append(stone(r, q[0], q[1], 0, *q[2:], sides=int(r.randint(6, 9))))
    for _ in range(8):
        t = r.uniform(0.1, 3.04)
        s.append(stone(r, math.cos(t) * r.uniform(36, 42), math.sin(t) * r.uniform(9, 13), 0, r.uniform(2, 4), r.uniform(2, 3.5), r.uniform(1.5, 2.6), sides=5))
    return render(s, 96, 96, 96 - 13.0, 810 + i * 10, 1.15, 17.0, -0.45)


if __name__ == "__main__":
    ims = {n + "_" + "abc"[i]: f(i) for n, f in (("ds_ridge", ridge), ("ds_peak", peak)) for i in range(3)}
    if "--dry" not in sys.argv:
        for k, v in ims.items():
            save(Image.fromarray(v, "RGBA"), os.path.join(OUT, "ds", k + ".png"))
    p = [a for a in sys.argv[1:] if not a.startswith("-")]
    if p:                                                        # 预览：垫在海床上，最左边是原来的，放大 3 倍
        bed = Image.open(os.path.join(OUT, "ds", "ds_bed.png")).convert("RGBA")
        W = Image.new("RGBA", (560, 210))
        for x in range(0, 560, bed.width):
            W.paste(bed.crop((0, 60, bed.width, 270)), (x, 0))
        for n, x, y in (("terrain_ridge", 4, 10), ("terrain_peak", 20, 106)):
            W.alpha_composite(Image.open(os.path.join(OUT, "terrain", n + ".png")).convert("RGBA"), (x, y))
        for j, q in enumerate("abc"):
            W.alpha_composite(Image.fromarray(ims["ds_ridge_" + q], "RGBA"), (148 + j * 136, 10))
            W.alpha_composite(Image.fromarray(ims["ds_peak_" + q], "RGBA"), (164 + j * 136, 106))
        W.resize((1680, 630), 0).convert("RGB").save(p[0])
