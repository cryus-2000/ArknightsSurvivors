#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""伊祖米克照原作改用的小件（docs/448 §20），烘成一张图 game/themes/deep_sea/fx/izumik/canon.png。

1 纹素 = 2 世界像素，硬边。原作依据（PRTS、docs/452c）：她是生态泉源，一整套生物场所；伞盖珠光、顶上一朵白花结、枝根银白像珊瑚，
触须从蓝到粉；子代把学来的带回母体；她把群星也学进来。所以全场只有四样料：
  触须枝根  root 从地里钻出来的银白触须（四种，梢头粉）；coral 矮的枝根；arm 一整条往外漂的触须；chip 碎枝；thread 螺旋里的横档
  珠光伞盖  margin 伞缘（粉边、青膜，横着能接上）；cocoon 裹着子代的一层膜；flower 花结（合着 → 张开 → 亮）；bead 一粒珠光
  群青海水  crest / swell / spray / foam 形状和骑士、伊莎玛拉同一套画法；gush 泉眼涌起来的水柱；pit 地陷下去的空洞
  星        river 星尘的河；mote 星
每件的位置写在 CELLS 里，跑完核对 izumik_canon.gd 的 CELLS，对不上就报错。
用法（仓库根目录）：py -3.12 tools/izumik_props_gen.py [--preview 图片路径 [--only 名字,…] [--k 3]]
"""
import argparse, math, os, re, sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ishar_props_gen as IS  # noqa: E402
import knight_props_gen as KN  # noqa: E402
import paranoia_props_gen as PA  # noqa: E402
from sami_twin_props_gen import curve, grid, vote  # noqa: E402
from props_zoom import zoom, zoom_grid  # noqa: E402

grid = zoom_grid(grid)
ZOOM = {"root": (0.73, 23, 75), "gush": (0.72, 28, 90), "cocoon": (0.84, 18, 43), "spray": (0.82, 29, 49)}      # 比队长（40）高出一截的收一号

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "themes", "deep_sea", "fx", "izumik", "canon.png")
GD = os.path.join(ROOT, "game", "themes", "deep_sea", "mech", "izumik_canon.gd")
INK = (8, 12, 36)
ULT = [(242, 248, 255), (192, 216, 255), (120, 162, 250), (64, 104, 222), (38, 64, 162), (24, 42, 112), (14, 24, 66)]
SIL = [(250, 252, 255), (212, 221, 238), (162, 176, 206), (110, 124, 162), (64, 74, 112)]
PNK = [(252, 212, 246), (226, 146, 226), (168, 98, 190)]
SKY = [(196, 226, 250), (138, 184, 236), (92, 124, 218), (56, 72, 160)]
PEARL = [(255, 255, 255), (206, 250, 242), (226, 160, 228), (178, 120, 200), (110, 176, 186)]   # 膜：高光、青白、粉边、深粉、膜里的青
ROCK = [(120, 134, 160), (78, 90, 118), (48, 56, 82), (18, 22, 44), (8, 10, 24)]
STAR = [(255, 255, 255), (222, 236, 255), (150, 190, 255), (90, 120, 230), (236, 190, 250), (200, 130, 230)]
P = SIL + PNK + SKY       # 1–5 银白，6–8 粉，9–12 蓝

CELLS = {
    "crest": [0, 0, 160, 32, 4],
    "swell": [0, 32, 60, 30, 4],
    "foam": [240, 32, 34, 18, 5],
    "mote": [410, 32, 9, 9, 4],
    "bead": [446, 32, 7, 7, 3],
    "chip": [410, 41, 10, 10, 6],
    "thread": [470, 32, 80, 5, 2],
    "spray": [0, 62, 58, 54, 4],
    "pit": [232, 62, 72, 44, 3],
    "flower": [448, 62, 48, 32, 4],
    "root": [0, 116, 46, 80, 4],
    "gush": [184, 116, 56, 96, 4],
    "cocoon": [408, 116, 36, 46, 4],
    "coral": [552, 116, 29, 34, 3],
    "margin": [0, 212, 160, 30, 2],
    "river": [320, 212, 160, 30, 2],
    "arm": [0, 242, 160, 18, 2],
}
SIZE = (640, 260)


def water(fn, i):
    """借现成那套水的画法，换成群青"""
    old = KN.PAL, KN.INK, IS.TEAL, IS.INK
    KN.PAL, KN.INK, IS.TEAL, IS.INK = ULT + KN.PAL[7:], INK, ULT, INK
    try:
        return KN.crest(i) if fn == "crest" else getattr(IS, fn)(i, False)
    finally:
        KN.PAL, KN.INK, IS.TEAL, IS.INK = old


def star_mote(i):
    old = IS.STAR
    IS.STAR = [STAR[0], STAR[1 + i % 2 * 3], STAR[2], STAR[3], STAR[4], STAR[5]]
    try:
        return IS.mote(i)
    finally:
        IS.STAR = old


def borrow(fn, i):
    """碎枝、横档：偏执泡影的骨头换成她的银白"""
    old = PA.P_CAGE, PA.INK
    PA.P_CAGE, PA.INK = SIL + PNK + PA.P_CAGE[8:], INK
    try:
        return getattr(PA, fn)(i)
    finally:
        PA.P_CAGE, PA.INK = old


# ---------------------------------------------------------------- 触须、枝根
def tent(X, Y, m, pts, r0, r1, suck=1, pink=0.68):
    """一根触须：根粗梢细，左面受光；一侧一串吸盘（越往梢越小）；梢头发粉"""
    c, t, sd = curve(X, Y, pts, r0, r1)
    w = np.maximum(r0 + (r1 - r0) * t, 0.4)
    z = sd / w
    n = np.where(z < -0.42, 1, np.where(z < 0.12, 2, np.where(z < 0.62, 3, 4)))
    pk = np.where(z < -0.3, 6, np.where(z < 0.45, 7, 8))
    edge = pink + 0.05 * np.sin(z * 3)
    n = np.where(t > edge, pk, np.where((t > edge - 0.1) & (z > 0.1), 8, n))
    m[c] = n[c]
    k = len(pts) - 1
    q = 0.08
    while q < pink - 0.02:                                    # 吸盘：贴着一侧，前大后小，疏密不匀
        at = [sum(math.comb(k, i) * q ** i * (1 - q) ** (k - i) * p[a] for i, p in enumerate(pts)) for a in (0, 1)]
        nx = [sum(math.comb(k, i) * (q + .02) ** i * (1 - q - .02) ** (k - i) * p[a] for i, p in enumerate(pts)) for a in (0, 1)]
        dx, dy = nx[0] - at[0], nx[1] - at[1]
        d = math.hypot(dx, dy) + 1e-6
        rr = (r0 + (r1 - r0) * q)
        ox, oy = at[0] - dy / d * suck * rr * 0.62, at[1] + dx / d * suck * rr * 0.62
        e = np.hypot(X - ox, Y - oy)
        rs = max(0.75, rr * 0.42)
        m[e < rs] = 4
        m[e < rs * 0.62] = 6
        q += 0.07 + 0.035 * ((int(q * 100) * 7) % 3)


def antler(X, Y, m, p, a, L, r, dep, rng):
    """一截珊瑚枝：走一段分两叉，头上圆"""
    e = (p[0] + math.cos(a) * L, p[1] + math.sin(a) * L)
    c, t, sd = curve(X, Y, [p, ((p[0] + e[0]) / 2 + math.sin(a) * L * .12, (p[1] + e[1]) / 2 - math.cos(a) * L * .12), e], r, r * 0.74)
    z = sd / (r * 0.87)
    n = np.where(z < -0.3, 1, np.where(z < 0.25, 2, np.where(z < 0.7, 3, 4)))
    m[c] = n[c]
    if dep > 0:
        for s in (-1, 1):
            antler(X, Y, m, e, a + s * rng.uniform(0.35, 0.8), L * rng.uniform(0.5, 0.82), r * 0.74, dep - 1, rng)


ROOTS = [   # (主触须的控制点, 根粗, 吸盘在哪侧), 再加一根细的
    ([(22, 74), (14, 52), (30, 34), (23, 6)], 6.0, 1, [(29, 75), (36, 60), (33, 46), (41, 36)]),
    ([(25, 74), (30, 48), (10, 30), (8, 12), (17, 7)], 5.6, -1, [(18, 75), (10, 62), (12, 52), (4, 44)]),
    ([(20, 74), (16, 50), (36, 32), (38, 14), (28, 8)], 5.8, 1, [(28, 75), (38, 66), (36, 56), (42, 52)]),
    ([(21, 74), (28, 56), (18, 40), (27, 22)], 4.8, -1, [(28, 75), (34, 56), (26, 46), (37, 30)]),
]


def root(i):
    w, h = CELLS["root"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    pts, r, s, thin = ROOTS[i]
    rng = np.random.default_rng(900 + i)
    antler(X, Y, m, (w / 2 - 9, 74), -2.3, 7.5, 2.0, 1, rng)
    antler(X, Y, m, (w / 2 + 10, 75), -0.85, 6.0, 1.8, 1, rng)
    tent(X, Y, m, thin, 2.9 if i < 3 else 3.6, 0.5, -s, 0.62)
    tent(X, Y, m, pts, r, 0.55, s)
    m[Y > 75.5] = 0
    b = np.zeros(m.shape, int)
    KN.foam_base(b, X, Y, w / 2, 75.0, 13.0, 910 + i, 0.9)
    m[b > 0] = np.where(b[b > 0] == 1, 9, 11)
    return vote(m, w, h, P, 0.4, edge=INK)


def coral(i):
    w, h = CELLS["coral"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    rng = np.random.default_rng([931, 947, 958][i])
    for a, L, x0 in (((-2.35, 8, -3), (-0.8, 9, 3), (-1.55, 11, 0)), ((-2.6, 7, -4), (-1.25, 12, 1)), ((-1.9, 11, -1), (-0.55, 7, 4)))[i]:
        antler(X, Y, m, (w / 2 + x0, h - 6), a, L, 2.3, 2 if L > 8.5 else 1, rng)
    b = np.zeros(m.shape, int)
    KN.foam_base(b, X, Y, w / 2, h - 5.0, 8.0, 960 + i, 0.8)
    m[b > 0] = np.where(b[b > 0] == 1, 9, 11)
    return vote(m, w, h, P, 0.4, edge=INK)


def arm(f):
    """整条往外漂的触须：左头是根（蓝），右头是梢（粉），下沿一串吸盘。粗细由画的时候收"""
    w, h = CELLS["arm"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    u = X / w
    y0 = h / 2 + 0.7 * np.sin(X * 0.21 + math.pi * f)
    r = 6.0 + 0.5 * np.sin(X * 0.33 + 1.3)
    z = (Y - y0) / r
    on = np.abs(z) < 1
    blue = np.where(z < -0.55, 9, np.where(z < 0.05, 10, np.where(z < 0.6, 11, 12)))
    pink = np.where(z < -0.45, 6, np.where(z < 0.35, 7, 8))
    pearl = np.where(z < -0.45, 6, np.where(z < 0.2, 9, 10))
    e = u + 0.02 * np.sin(z * 4)
    m[on] = np.where(e > 0.8, pink, np.where(e > 0.64, pearl, blue))[on]
    m[on & (np.abs(z + 0.25) < 0.1) & (np.sin(X * 0.17 + f) > -0.2)] = 1                      # 顺着身子一道流光
    x = 5.0
    q = 0
    while x < w * 0.86:
        rs = 1.9 * (1 - 0.45 * x / w)
        d = np.hypot(X - x, Y - (y0 + r * 0.55))
        m[on & (d < rs)] = 12
        m[on & (d < rs * 0.62)] = 9 if x < w * 0.6 else 6
        x += [6.5, 8.0, 5.6, 7.2][q % 4]
        q += 1
    return vote(m, w, h, P, 0.4, edge=INK)


# ---------------------------------------------------------------- 珠光伞盖
def alpha(im, m, w, h, n, ks):
    """某几种材质换成半透明 {色号: 透明度}"""
    k = m.reshape(h, IS.grid.__globals__["SS"], w, -1).transpose(0, 2, 1, 3).reshape(h, w, -1)
    q = np.stack([(k == z).mean(2) for z in range(n + 1)], 2)
    pick = q[:, :, 1:].argmax(2) + 1
    body = q[:, :, 1:].sum(2) >= 0.4
    for z, al in ks.items():
        im[body & (pick == z), 3] = al
    return im


def margin(f):
    """伞缘：上沿是往外推的那一边，一瓣一瓣的粉边；后面一层青色的膜，膜上有从伞心放出来的管子，越往后越淡。横着能接上"""
    w, h = CELLS["margin"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    edges = [0, 27, 52, 84, 108, 135, 160]                                                    # 六瓣，宽窄不一
    front = np.full(X.shape, 9.0)
    seam = np.full(X.shape, 99.0)
    for a, b in zip(edges, edges[1:]):
        on = (X >= a) & (X < b)
        t = (X - a) / (b - a)
        front = np.where(on, 8.2 - 5.4 * np.sqrt(np.clip(np.sin(math.pi * t), 0, 1)) * (0.8 + 0.2 * ((b - a) > 26)) + (0.7 if f else 0) * np.sin(math.tau * t), front)
        seam = np.where(on, np.minimum(X - a, b - X), seam)
    y = Y - front
    m[(y > 0) & (y < 21)] = 7
    m[(y > 0) & (y < 12)] = 6
    m[(y > 3.0) & (y < 20) & (seam < 0.9)] = 5
    m[(y > 5.0) & (y < 15 + 4 * np.sin(X * 0.4)) & (np.abs(np.sin(X * math.pi / 160 * 17 + 0.4)) < 0.16)] = 2
    m[(y > 0) & (y < 3.9)] = 4
    m[(y > 0) & (y < 2.7)] = 3
    m[(y > 0) & (y < 1.2) & (np.sin(X * math.tau / 160 * 7 + f) > -0.3)] = 1
    cols = PEARL + [PEARL[4], (84, 120, 196)]
    im = alpha(vote(m, w, h, cols, 0.4, edge=INK), m, w, h, len(cols), {5: 200, 6: 120, 7: 62})
    ink = (im[..., :3] == INK).all(2) & (np.arange(h)[:, None] > 12)
    im[ink] = 0                                                                               # 膜的下沿散在水里，不勾边
    return im


def flower(f):
    """花结（她伞顶那朵，也落在地上当泉眼）：四瓣环，从上往下看是扁的。合着 → 张开 → 全开 → 里头亮起来"""
    w, h = CELLS["flower"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    k = [0.42, 0.74, 1.0, 1.0][f]
    cx, cy = w / 2, h / 2 + 0.5
    petals = [(0, -6.6 * k, 7.2, 4.2), (-13.0 * k, -0.6, 9.4, 5.2), (13.0 * k, -0.6, 9.4, 5.2), (0, 7.0 * k, 7.6, 6.4)]
    for q, (ox, oy, rx, ry) in enumerate(petals):
        rx, ry = rx * (0.55 + 0.45 * k), ry * (0.55 + 0.45 * k)
        for lift, base in ((1.4, 4), (0.0, 1)):                                               # 底下先一层影子边
            d = np.hypot((X - cx - ox) / rx, (Y - cy - oy - lift) / ry)
            ring = (d < 1) & (d > 1 - 2.5 / min(rx, ry) * 1.0)
            tone = np.where(Y - cy - oy < -ry * 0.25, 1, np.where((X - cx - ox) < 0, 2, 3)) if base == 1 else np.full(X.shape, 5)
            m[ring] = tone[ring]
        hole = np.hypot((X - cx - ox) / rx, (Y - cy - oy) / ry) < 1 - 2.5 / min(rx, ry)
        m[hole] = [12, 11, 11, 9][f]
        if f == 3:
            m[np.hypot((X - cx - ox) / rx, (Y - cy - oy) / ry) < 0.34] = 1
    c = np.hypot((X - cx) / 3.6, (Y - cy) / 2.6)
    m[c < 1] = 2
    m[c < 0.55] = 1
    return vote(m, w, h, P, 0.4, edge=INK)


def cocoon(f):
    """裹住子代的那层膜：从脚下往上裹（两格），裹满了一鼓一收（两格）。里头看得见子代"""
    w, h = CELLS["cocoon"][2:4]
    X, Y = grid(w, h)
    cx, by = w / 2, h - 3.0
    rx, ry = [(13.0, 11.0), (15.5, 17.0), (15.8, 20.0), (15.0, 20.8)][f]
    pal = [PEARL[0], PEARL[1], PEARL[2], (120, 190, 206), (150, 170, 216), (60, 76, 160), (60, 76, 160)]
    fm = PA.film(X, Y, cx, by - ry, rx, ry, f + 2, 1.0)
    u, v = (X - cx) / rx, (Y - (by - ry)) / ry
    d = np.hypot(u, v)
    for q, a in enumerate((-0.34, 0.4)):                                          # 从顶上拢下来的几道丝，顺着鼓起来的面弯
        z = np.abs(u - a * np.sqrt(np.clip(1 - v * v, 0, 1)) * (1 + 0.1 * math.sin(f * 2.0 + q)))
        fm[(z < 0.04) & (d < 0.9) & (np.sin(Y * 0.5 + q * 2 + f) > -0.2)] = [2, 3][q]
    im = PA.glass(fm, w, h, pal, INK, 132, 196)
    m = np.zeros(X.shape, int)
    antler(X, Y, m, (cx - 10, by), -2.1, 6.0, 1.6, 1, np.random.default_rng(970))
    antler(X, Y, m, (cx + 10, by), -1.0, 6.0, 1.6, 1, np.random.default_rng(973))
    b = vote(m, w, h, P, 0.4, edge=INK)
    im[b[..., 3] > 0] = b[b[..., 3] > 0]
    return im


def bead(i):
    """一粒珠光：圆的，左上一点高光，右下一道粉"""
    w, h = CELLS["bead"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    R = [3.1, 2.3, 1.5][i]
    d = np.hypot(X - w / 2, Y - h / 2)
    m[d < R] = 2
    m[(d < R) & ((X - w / 2) + (Y - h / 2) > R * 0.75)] = 3
    m[np.hypot(X - w / 2 + R * .3, Y - h / 2 + R * .3) < R * 0.5] = 1
    return vote(m, w, h, PEARL, 0.4, edge=(64, 104, 222) if i == 0 else None)


# ---------------------------------------------------------------- 水、星
def gush(f):
    """泉眼涌起来的水柱：拱起 → 冲到顶、顶上翻开 → 断成几股往外洒 → 落回去"""
    w, h = CELLS["gush"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    cx, by = w / 2, h - 6.0
    rng = np.random.default_rng(980)
    H = [44, 80, 74, 0][f]
    if f < 3:
        t = (by - Y) / H                                                                       # 0 根 → 1 顶
        tc = np.clip(t, 0, 1)
        half = [12.0, 12.5, 9.0][f] * (0.72 + 0.75 * np.exp(-tc * 7.0) + 0.5 * np.clip(tc - 0.72, 0, 1) / 0.28) + 1.2 * np.sin(Y * 0.33 + f * 2) + 0.7 * np.sin(Y * 0.9 + 1)
        x = X - cx - 1.4 * np.sin(Y * 0.12 + f)
        z = x / np.maximum(half, 0.5)
        on = (t > 0) & (t < 1) & (np.abs(z) < 1)
        if f == 2:                                                                             # 断开：一截一截，每截两头尖
            on &= np.abs(z) < 0.35 + 0.9 * np.abs(np.sin(Y * 0.17 + z * 1.4))
        v = z + 0.16 * np.sin(Y * 0.21 + X * 0.5)
        tone = np.where(v < -0.62, 3, np.where(v < -0.28, 2, np.where(v < 0.02, 3, np.where(v < 0.3, 4, np.where(v < 0.48, 3, np.where(v < 0.78, 5, 6))))))
        tone = np.where((np.abs(v + 0.42) < 0.1) & (np.sin(Y * 0.3) > -0.5), 1, tone)
        m[on] = tone[on]
        top = by - H
        for q in range([2, 3, 4][f]):                                                          # 半腰往两边甩出去的几股
            sg = 1 if q % 2 else -1
            y1 = by - H * rng.uniform(0.04, 0.34)
            L = rng.uniform(11, 19) * [0.7, 1.0, 1.1][f]
            c, tt, sd = curve(X, Y, [(cx + sg * 5, y1), (cx + sg * (8 + L * .5), y1 - L * 1.05), (cx + sg * (7 + L), y1 - L * .35)], rng.uniform(3.2, 4.8), 0.5)
            zz = sd / np.maximum(3.4 * (1 - tt), 0.5)
            m[c] = np.where(tt > 0.78, 1, np.where(zz * sg < -0.1, 2, np.where(zz * sg < 0.5, 3, 4)))[c]
        for q in range([4, 9, 11][f]):                                                         # 顶上翻开的水舌
            a = -math.pi * (0.12 + 0.76 * (q + rng.uniform(0.1, 0.9)) / [4, 9, 11][f])
            L = rng.uniform(9, 21) * [0.55, 1.0, 1.15][f]
            ex, ey = cx + math.cos(a) * L * 1.15, top + 6 + math.sin(a) * L * 0.5 + [0, 3, 9][f] * abs(math.cos(a))
            c, tt, sd = curve(X, Y, [(cx + math.cos(a) * 4, top + 9), (cx + math.cos(a) * L * .6, top + 1 + math.sin(a) * L * .7), (ex, ey)], rng.uniform(2.4, 4.2) * [1, 1, 0.7][f], 0.5)
            zz = sd / np.maximum(3.0 * (1 - tt), 0.5)
            m[c] = np.where(tt > 0.72, 1, np.where(zz < -0.1, 2, np.where(zz < 0.5, 3, 4)))[c]
            for d in range(2):
                r = rng.uniform(0.8, 1.7)
                m[np.hypot(X - ex - math.cos(a) * (3 + 3 * d), Y - ey - 1.5 * d - [0, 0, 3][f]) < r] = 1 + d
    for q in range([4, 9, 16, 16][f]):
        x, y = cx + rng.uniform(-24, 24) * [0.6, 0.9, 1, 1][f], by - rng.uniform(4, [40, 78, 74, 34][f])
        r = rng.uniform(0.7, 1.7)
        m[((X - x) / r) ** 2 + ((Y - y) / (r * 1.4)) ** 2 < 1] = 1 + q % 3
    b = np.zeros(m.shape, int)
    KN.foam_base(b, X, Y, cx, by, [14, 19, 22, 24][f], 985 + f, [1.0, 1.2, 1.0, 0.7][f])
    m[b > 0] = np.where(b[b > 0] == 1, 1, 3)
    m[(X < 1) | (X > w - 1) | (Y < 1) | (Y > h - 1)] = 0
    return vote(m, w, h, ULT, 0.38, edge=INK)


def pit(f):
    """地陷下去的空洞：裂开 → 塌了一半 → 塌到底。洞口一块缺一块不缺，北边看得见断开的土壁，往外窜几道裂缝，底下映着一点水光"""
    w, h = CELLS["pit"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    cx, cy = w / 2, h / 2 + 0.5
    rng = np.random.default_rng(1003)
    n = 15
    an = np.sort((np.arange(n) + rng.uniform(-0.32, 0.32, n)) / n * math.tau)
    ra = rng.uniform(0.7, 1.0, n)
    R = [12.0, 23.0, 30.5][f]
    ang = np.arctan2((Y - cy) / 0.6, X - cx) % math.tau
    d = np.hypot(X - cx, (Y - cy) / 0.6)
    rr = R * np.interp(ang, np.r_[an - math.tau, an, an + math.tau], np.r_[ra, ra, ra])         # 折线洞口：角是硬的
    for q in range([8, 8, 7][f]):                                                              # 裂缝往外窜
        a = math.tau * (q + rng.uniform(0.1, 0.9)) / 8
        r0, r1 = R * 0.8, min(R * [2.6, 1.45, 1.2][f] + rng.uniform(0, 4), 35)
        c, _t, _s = curve(X, Y, [(cx + math.cos(a) * r0, cy + math.sin(a) * r0 * .6), (cx + math.cos(a + .16) * (r0 + r1) / 2, cy + math.sin(a + .16) * (r0 + r1) * .3), (cx + math.cos(a) * r1, cy + math.sin(a) * r1 * .6)], 1.15, 0.35)
        m[c] = 4
    for q in range([0, 6, 9][f]):                                                              # 洞口边上翘起来的几块地皮，大小差三倍
        a = rng.uniform(0, math.tau)
        r = R * rng.uniform(0.98, 1.1)
        x, y, s = cx + math.cos(a) * r, cy + math.sin(a) * r * .6, rng.uniform(1.4, 4.0)
        c = (np.abs((X - x) * 0.9 + (Y - y) * 0.5) < s) & (np.abs((Y - y) - (X - x) * 0.25) < s * 0.5)
        m[c] = np.where((Y - y)[c] < 0, 1, 3)
    hole = d < rr
    m[hole] = 5
    wall = [2.0, 4.5, 7.0][f]
    up = np.hypot(X - cx, (Y - wall - cy) / 0.6) < R * np.interp(np.arctan2((Y - wall - cy) / 0.6, X - cx) % math.tau, np.r_[an - math.tau, an, an + math.tau], np.r_[ra, ra, ra])
    side = hole & ~up                                                                          # 北边露出来的那截土壁
    depth = np.sin(X * 0.9 + np.floor(Y / 2.4)) > 0.2
    m[side] = np.where(depth, 3, 2)[side]
    m[side & (np.sin(Y * 1.25 + 0.4 * np.sin(X * 0.4)) > 0.75)] = 4
    lip = (d < rr) & (d > rr - 1.3) & (np.sin(ang) > 0.05)
    m[lip] = 2
    if f:
        g = hole & up & (d < rr * 0.7) & (np.abs(np.sin((Y - cy) * 0.8 + np.sin(X * 0.25) * 0.8)) < 0.16) & (np.sin(X * 0.35 + Y) > 0.35)
        m[g] = 6
    return vote(m, w, h, ROCK + [ULT[3]], 0.4, edge=(8, 10, 24))


def river(f):
    """星尘的河：深蓝里一粒粒星，中间密、两边疏，几条细细的星流顺着走。横着能接上"""
    w, h = CELLS["river"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    k = math.tau / w
    y0 = h / 2 + 1.2 * np.sin(X * k * 2 + 0.6) + 0.7 * np.sin(X * k * 5)
    half = 9.4 + 1.6 * np.sin(X * k * 3 + 1.2) + 1.1 * np.sin(X * k * 8)
    z = (Y - y0) / half
    m[np.abs(z) < 1] = 8
    m[np.abs(z) < 0.66] = 7
    for q, (a, s) in enumerate(((-0.42, 1), (0.05, 2), (0.46, 1))):
        yy = y0 + a * half + 0.9 * np.sin(X * k * (6 + q) + q)
        m[(np.abs(Y - yy) < 0.55) & (np.sin(X * k * (9 + 2 * q) + q * 2 + f * 0.9) > 0.1)] = 3 + q % 2
    rng = np.random.default_rng(995)
    for q in range(64):
        x, g = rng.uniform(0, w), rng.normal(0, 0.42)
        if abs(g) > 1.15:
            continue
        i = min(int(x * 4), w * 4 - 1)
        y = float(y0[0, min(i, X.shape[1] - 1)] if y0.ndim == 2 else h / 2) + g * 10
        r = rng.choice([0.6, 0.85, 1.25, 1.8], p=[.38, .32, .19, .11]) * (1.15 if (q + f) % 2 else 0.8)
        dx = np.abs(X - x)
        dx = np.minimum(dx, w - dx)
        c = np.hypot(dx, Y - y) < r
        if r > 1.3:
            c |= (dx < r * 2.1) & (np.abs(Y - y) < 0.5) | (np.abs(Y - y) < r * 2.1) & (dx < 0.5)
        m[c] = [1, 1, 2, 5, 6][q % 5]
    cols = STAR + [(44, 70, 184), (26, 42, 124)]
    return alpha(vote(m, w, h, cols, 0.4, edge=None), m, w, h, len(cols), {7: 214, 8: 138})


MAKE = {
    "crest": lambda i: water("crest", i), "swell": lambda i: water("swell", i), "spray": lambda i: water("spray", i), "foam": lambda i: water("foam", i),
    "mote": star_mote, "bead": bead, "chip": lambda i: borrow("chip", i), "thread": lambda i: borrow("thread", i),
    "pit": pit, "flower": flower, "root": root, "gush": gush, "cocoon": cocoon, "coral": coral, "margin": margin, "river": river, "arm": arm,
}


def check_gd():
    if not os.path.exists(GD):
        return
    s = open(GD, encoding="utf-8").read()
    blk = s[s.index("const CELLS"):]
    blk = blk[:blk.index("\n}")]
    got = {k: [int(x) for x in v.split(",")] for k, v in re.findall(r'"(\w+)":\s*\[([\d, ]+)\]', blk)}
    if got != CELLS:
        sys.exit("izumik_canon.gd 的 CELLS 对不上：%s" % {k: (got.get(k), CELLS.get(k)) for k in set(got) | set(CELLS) if got.get(k) != CELLS.get(k)})


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--preview")
    ap.add_argument("--only", default="")
    ap.add_argument("--k", type=int, default=3)
    a = ap.parse_args()
    im = np.zeros((SIZE[1], SIZE[0], 4), np.uint8)
    only = [q for q in a.only.split(",") if q]
    used = np.zeros((SIZE[1], SIZE[0]), bool)
    for n, (x, y, w, h, k) in CELLS.items():
        assert x + w * k <= SIZE[0] and y + h <= SIZE[1], n
        assert not used[y:y + h, x:x + w * k].any(), "%s 和别的格子叠了" % n
        used[y:y + h, x:x + w * k] = True
        if only and n not in only:
            continue
        zoom(n, ZOOM)
        for i in range(k):
            im[y:y + h, x + i * w:x + (i + 1) * w] = MAKE[n](i)
    if a.preview:
        p = Image.fromarray(im)
        if only:
            x0 = min(CELLS[n][0] for n in only); y0 = min(CELLS[n][1] for n in only)
            x1 = max(CELLS[n][0] + CELLS[n][2] * CELLS[n][4] for n in only); y1 = max(CELLS[n][1] + CELLS[n][3] for n in only)
            p = p.crop((x0, y0, x1, y1))
        bg = Image.new("RGBA", p.size, (52, 62, 66, 255))
        bg.alpha_composite(p)
        bg.resize((p.width * a.k, p.height * a.k), 0).convert("RGB").save(a.preview, quality=92)
        return
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    Image.fromarray(im).save(OUT, optimize=True)
    check_gd()
    print("写好", os.path.relpath(OUT, ROOT), os.path.getsize(OUT) // 1024, "KB")


if __name__ == "__main__":
    main()
