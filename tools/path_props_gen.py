#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""塑路者照原作改用的小件（docs/448 §23），烘成一张图 game/themes/deep_sea/fx/path/canon.png。

1 纹素 = 2 世界像素，硬边。原作依据（PRTS、docs/452d）：两足海嗣，身子黑蓝、头顶一排白骨刺、一嘴蓝牙、背后几根须鞭梢上发蓝；
它替大群探路，分形就是它的影子。所以全场只有四样料：
  须根      vine 贴着地铺出去的路（几股黑蓝的须绞在一起，横着能接上）；arm 一整条甩出去的须鞭；briar 断根绞成的一圈，上面一截截平头的根茬（订正那圈）；limb 分形身后那条岔路（前三格活着、第四格灭了）
  白骨刺    spike 从地里顶出来的一簇（四种）；knot 路标，须根绞成的瘤（鼓包 → 长圆 → 裂开吐光 → 瘪了）；chip 碎骨
  黑蓝的地  furrow 冲过去犁开的沟（横着能接上）；slab 掀起来的地皮
  深海的水  crest / swell / spray / foam 形状和骑士、伊莎玛拉同一套画法；mote 须梢上的蓝光
每件的位置写在 CELLS 里，跑完核对 path_canon.gd 的 CELLS，对不上就报错。
用法（仓库根目录）：py -3.12 tools/path_props_gen.py [--preview 图片路径 [--only 名字,…] [--k 3]]
"""
import argparse, math, os, re, sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ishar_props_gen as IS  # noqa: E402
import knight_props_gen as KN  # noqa: E402
from sami_twin_props_gen import curve, grid, vote  # noqa: E402
from props_zoom import zoom, zoom_grid  # noqa: E402

grid = zoom_grid(grid)
ZOOM = {"spike": (0.76, 23, 59), "spray": (0.82, 29, 49)}      # 比队长（40）高出一截的收一号

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "themes", "deep_sea", "fx", "path", "canon.png")
GD = os.path.join(ROOT, "game", "themes", "deep_sea", "mech", "path_canon.gd")
INK = (7, 9, 20)
SEA = [(232, 242, 255), (176, 202, 246), (112, 150, 222), (62, 92, 166), (38, 58, 116), (22, 34, 76), (12, 18, 46)]
BONE = [(255, 250, 244), (241, 226, 216), (205, 184, 176), (150, 128, 130), (92, 78, 94)]       # 1–5
NAVY = [(98, 118, 170), (62, 76, 118), (40, 50, 82), (24, 30, 52)]                              # 6–9
BLUE = [(206, 224, 255), (124, 166, 255), (74, 116, 230), (44, 72, 168)]                        # 10–13
ROCK = [(118, 130, 146), (78, 90, 108), (50, 58, 78), (28, 32, 48)]                             # 14–17
P = BONE + NAVY + BLUE + ROCK

CELLS = {
    "crest": [0, 0, 160, 32, 4],
    "swell": [0, 32, 60, 30, 4],
    "foam": [240, 32, 34, 18, 5],
    "mote": [410, 32, 9, 9, 4],
    "chip": [410, 41, 10, 10, 6],
    "slab": [470, 32, 18, 14, 6],
    "spray": [0, 62, 58, 54, 4],
    "knot": [232, 62, 48, 46, 4],
    "furrow": [0, 116, 160, 24, 2],
    "vine": [320, 116, 160, 24, 2],
    "arm": [0, 140, 160, 16, 2],
    "limb": [0, 156, 80, 9, 4],
    "briar": [320, 140, 160, 34, 2],
    "spike": [0, 174, 46, 66, 6],
}
SIZE = (640, 240)


def water(fn, i):
    """借现成那套水的画法，换成深海的靛蓝"""
    old = KN.PAL, KN.INK, IS.TEAL, IS.INK
    KN.PAL, KN.INK, IS.TEAL, IS.INK = SEA + KN.PAL[7:], INK, SEA, INK
    try:
        return KN.crest(i) if fn == "crest" else getattr(IS, fn)(i, False)
    finally:
        KN.PAL, KN.INK, IS.TEAL, IS.INK = old


def mote(i):
    old = IS.STAR
    IS.STAR = [BLUE[0], BLUE[0 if i % 2 else 1], BLUE[1], BLUE[2], BLUE[1], BLUE[3]]
    try:
        return IS.mote(i)
    finally:
        IS.STAR = old


# ---------------------------------------------------------------- 白骨刺
def shard(X, Y, m, x, y, H, lean, r, bend=0.0):
    """一根骨刺：根粗尖利，左面受光、右面深，中间一道棱；根上三分之一发暗发粉。lean = 尖往哪边偏，bend = 弯多少"""
    c, t, sd = curve(X, Y, [(x, y), (x + lean * 0.35 + bend, y - H * 0.55), (x + lean, y - H)], r, 0.25)
    w = np.maximum(r + (0.25 - r) * t, 0.3)
    z = sd / w
    n = np.where(z < -0.5, 1, np.where(z < 0.08, 2, np.where(z < 0.5, 3, 4)))
    lo = t < 0.3 + 0.05 * np.sin(z * 4)
    n = np.where(lo, np.where(z < -0.1, 3, np.where(z < 0.45, 4, 5)), n)
    n = np.where((np.abs(z - 0.08) < 0.35 / np.maximum(w, 0.6)) & (t > 0.18) & (t < 0.86), np.where(lo, 4, 3), n)   # 棱
    n = np.where((np.abs(np.sin(t * 9.0 + x)) < 0.13) & (z > -0.3) & (t < 0.6), np.minimum(n + 1, 5), n)        # 几道横着的旧裂
    m[c] = n[c]


def turf(X, Y, m, cx, by, rw, sd, n=9):
    """脚下被顶翻的地：一块块朝外翘的黑蓝地皮，大小差三倍，缝里透一点蓝光"""
    rng = np.random.default_rng(sd)
    q = np.hypot((X - cx) / rw, (Y - by) / (rw * 0.3))
    m[(q < 0.86) & (m == 0)] = 9
    m[(q < 0.8) & (np.abs(np.sin(X * 0.8 + Y * 0.5 + sd)) < 0.2) & (m == 9)] = 12
    for z in range(n):
        a = math.tau * (z + rng.uniform(0.1, 0.9)) / n
        x, y = cx + math.cos(a) * rw * rng.uniform(0.7, 1.02), by + math.sin(a) * rw * 0.3
        rx, ry, k = rng.uniform(1.8, 5.0), rng.uniform(1.3, 2.8), rng.uniform(-0.35, 0.35)
        u, v = (X - x) + (Y - y) * k, (Y - y) - (X - x) * k * 0.6
        d = np.maximum(np.abs(u) / rx + 0.25 * np.abs(v) / ry, np.abs(v) / ry)
        c = d < 1
        m[c] = np.where(v[c] < -ry * 0.3, 14, np.where(v[c] < ry * 0.35, 15, np.where(u[c] < 0, 16, 17)))


SPIKES = [   # [x, 高, 往哪偏, 根粗, 弯]，从后往前
    [(-8, 34, -9, 3.0, -1), (9, 40, 8, 3.4, 1), (0, 57, 2, 4.6, 0.5), (-4, 24, -6, 2.8, 0), (6, 19, 6, 2.6, 0)],
    [(8, 27, 9, 2.9, 1), (-6, 50, -6, 4.3, -1), (3, 38, 5, 3.6, 0.6), (-10, 18, -7, 2.4, 0), (1, 16, 1, 2.4, 0)],
    [(-9, 22, -9, 2.7, -1), (0, 44, -3, 3.9, 0), (8, 52, 6, 4.2, 1), (-3, 27, -5, 3.0, 0), (11, 16, 6, 2.2, 0)],
    [(6, 30, 7, 3.2, 1), (-7, 38, -8, 3.6, -1), (0, 26, 1, 3.2, 0), (-11, 13, -6, 2.0, 0)],
    [(5, 22, 6, 2.8, 0.6), (-5, 27, -4, 3.0, -0.6), (0, 14, 1, 2.4, 0)],
    [(-3, 18, -5, 2.6, 0), (5, 14, 4, 2.2, 0)],
]


def spike(i):
    """从地里顶出来的一簇骨刺：和它头顶那排一个长法，高矮差一大截，往外岔着。0–3 大的，4、5 小的"""
    w, h = CELLS["spike"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    cx, by = w / 2, h - 7.0
    turf(X, Y, m, cx, by + 0.5, [15.5, 15.0, 15.5, 14.0, 10.0, 8.0][i], 40 + i, [10, 9, 10, 8, 6, 5][i])
    for x, H, lean, r, b in SPIKES[i]:
        shard(X, Y, m, cx + x * 0.86, by + (1.5 if H < 30 else 0.0), H, lean, r, b)
    m[(X < 1) | (X > w - 1) | (Y < 1) | (Y > h - 1)] = 0
    return vote(m, w, h, P, 0.42, edge=INK)


def knot(i):
    """路标：几股须根绞着鼓起一个瘤，瘤上绕着的缝里透蓝光。刚鼓包 → 长圆了 → 从当中裂开、里头一团蓝光（要往外吐了）→ 瘪下去，须发灰。
    圆的，不长刺（12-26 用户：尖刺用得太多）"""
    w, h = CELLS["knot"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    cx, by = w / 2, h - 11.0
    dead = i == 3
    for q, (a, L, r) in enumerate(((-2.7, 20, 2.6), (-0.35, 21, 2.4), (0.5, 17, 2.8), (2.55, 18, 2.6), (1.5, 9, 2.2))):      # 底下缠着的须
        ex, ey = cx + math.cos(a) * L, by + 3 + math.sin(a) * L * 0.42
        c, t, sd = curve(X, Y, [(cx, by), (cx + math.cos(a + 0.5) * L * 0.6, by + 2 + math.sin(a + 0.5) * L * 0.4), (ex, ey)], r, 0.7)
        z = sd / np.maximum(r + (0.7 - r) * t, 0.5)
        n = np.where(z < -0.35, 6, np.where(z < 0.3, 7, 8))
        if not dead:
            n = np.where(t > 0.72, np.where(z < 0.1, 11, 12), n)
        m[c] = n[c]
    rx, ry = [(10.0, 7.5), (12.0, 12.5), (14.0, 14.0), (12.5, 5.5)][i]
    oy = by + 2.5 - ry * 0.8
    dx, dy = (X - cx) / rx, (Y - oy) / ry
    wob = 1 + 0.05 * np.sin(np.arctan2(dy, dx) * 5 + i)                                 # 几个鼓包拼成的圆，不是正圆
    d = np.hypot(dx, dy) / wob
    b = d < 1
    v = dx * 0.55 + dy * 0.95
    m[b] = np.where(v[b] < -0.62, 6, np.where(v[b] < 0.08, 7, np.where(v[b] < 0.62, 8, 9)))
    tw = np.sin(np.arcsin(np.clip(dx, -1, 1)) * 3.2 + dy * 2.6 + 0.7)                    # 斜着绞上去的几股：缝里透光，股上一线亮
    m[b & (np.abs(tw) < 0.17) & (d < 0.93)] = 9 if dead else (12 if i else 13)
    m[b & (np.abs(tw - 0.55) < 0.12) & (v < 0.1) & (d < 0.88)] = 6
    if i == 1:
        m[b & (np.abs(tw) < 0.07) & (np.abs(dy) < 0.55)] = 11
    if i == 2:                                                                          # 从当中裂开：两片厚唇，里头一团光
        g = np.hypot((X - cx) / (6.6 + 1.2 * np.sin(Y * 0.7)), (Y - oy + 1.0) / 11.0)
        m[(g < 1.28) & b] = 6
        m[g < 1] = 13
        m[g < 0.84] = 12
        m[g < 0.62] = 11
        m[g < 0.36] = 10
    if dead:                                                                            # 瘪了：顶上塌下去一个黑窝
        g = np.hypot((X - cx - 1) / 6.5, (Y - oy + 1.2) / 2.2)
        m[g < 1.3] = 7
        m[g < 1] = 9
    for q, (x, y, r) in enumerate(((-11, 1.5, 3.2), (11.5, 2.0, 2.8), (-5, 4.2, 2.4), (6.5, 4.4, 2.6)) if i in (1, 2) else ()):    # 脚边挤着的小瘤
        e = np.hypot((X - cx - x) / r, (Y - by - y + 1) / (r * 0.85))
        c = e < 1
        m[c] = np.where(((X - cx - x) + (Y - by - y + 1) * 1.4)[c] < -0.6, 6, 8)
        m[e < 0.34] = 12
    m[(X < 1) | (X > w - 1) | (Y < 1) | (Y > h - 1)] = 0
    return vote(m, w, h, P, 0.42, edge=INK)


def chip(i):
    w, h = CELLS["chip"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    a = [0.4, 1.3, 2.2, 0.9, 2.8, 1.8][i]
    L, r = [(4.0, 1.9), (3.6, 1.5), (2.8, 2.2), (4.2, 1.3), (2.4, 1.7), (1.8, 1.3)][i]
    dx, dy = math.cos(a) * L, math.sin(a) * L
    shard(X, Y, m, w / 2 - dx, h / 2 + dy, dy * 2, dx * 2, r)
    return vote(m, w, h, P, 0.4, edge=INK)


def slab(i):
    """掀起来的一块地皮：上面一层迎光的壳，底下深，断面上一道蓝"""
    w, h = CELLS["slab"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    rng = np.random.default_rng(80 + i)
    rx, ry = [(6.8, 4.2), (5.2, 4.6), (4.2, 3.2), (6.0, 3.4), (3.2, 2.6), (4.8, 3.8)][i]
    c = KN.plate(X, Y, w / 2, h / 2, rng, [5, 4, 4, 5, 3, 4][i], rx + 0.8, ry + 0.8)
    f = (X - w / 2) / rx * 0.5 + (Y - h / 2) / ry
    m[c] = np.where(f[c] < -0.35, 14, np.where(f[c] < 0.15, 15, np.where(f[c] < 0.6, 16, 17)))
    m[c & (np.abs(f - 0.17) < 0.1) & (np.sin(X * 1.2 + i) > -0.2)] = 12
    return vote(m, w, h, P, 0.42, edge=INK)


# ---------------------------------------------------------------- 须根
def strand(X, Y, m, y0, r, ph, lit=True):
    """一股须：上面受光、下面深，背上断断续续一线蓝"""
    z = (Y - y0) / r
    on = np.abs(z) < 1
    m[on] = np.where(z < -0.45, 6, np.where(z < 0.2, 7, np.where(z < 0.65, 8, 9)))[on]
    if lit:
        m[on & (np.abs(z + 0.2) < 0.55 / r) & (np.sin(X * math.tau / 160 * 5 + ph) > -0.1)] = 11
        m[on & (np.abs(z + 0.2) < 0.4 / r) & (np.sin(X * math.tau / 160 * 5 + ph) > 0.75)] = 10


def vine(f):
    """铺在地上的路：三股粗细不一的须绞着往前爬，隔一段鼓一个小根瘤、岔出一根细须。横着能接上。f = 1 是断了以后的样子（不发光）"""
    w, h = CELLS["vine"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    k = math.tau / w
    c = h / 2 + 1.5
    for x, s, L in ((14, 1, 6), (47, -1, 7), (83, 1, 7.5), (104, -1, 5), (138, 1, 5.5), (152, -1, 6)):       # 岔出去的细须
        q, t, sd = curve(X, Y, [(x, c), (x + 6, c + s * L * 0.7), (x + 12, c + s * L)], 1.5, 0.4)
        m[q] = np.where(t > 0.6, 8 if f else 12, np.where(sd < 0, 7, 8))[q]
    a = c + 3.4 * np.sin(X * k * 3 + 0.4)
    b = c + 3.0 * np.sin(X * k * 3 + 2.6) + 0.5 * np.sin(X * k * 7)
    d = c + 2.6 * np.sin(X * k * 4 + 4.4)
    rs = [2.9 + 0.5 * np.sin(X * k * 5), 2.4 + 0.5 * np.sin(X * k * 6 + 1), 1.7 + 0.3 * np.sin(X * k * 9)]
    front = np.sin(X * k * 3 + 1.4) > 0
    for order in (0, 1):                                                                  # 绞：一段里谁在上面来回换
        for y0, r, ph, up in ((a, rs[0], 0.0, front), (b, rs[1], 2.0, ~front)):
            tmp = np.zeros(m.shape, int)
            strand(X, Y, tmp, y0, r, ph, not f)
            on = (tmp > 0) & (up if order else ~up)
            m[on] = tmp[on]
        if order == 0:
            tmp = np.zeros(m.shape, int)
            strand(X, Y, tmp, d, rs[2], 4.0, not f)
            m[tmp > 0] = tmp[tmp > 0]
    for x, r in ((26, 3.0), (70, 2.4), (96, 3.3), (128, 2.6)):                                  # 路上鼓着的小根瘤，芯里一点光
        e = np.hypot(X - x, (Y - c + 3.2) * 1.1)
        m[e < r] = np.where(((X - x) + (Y - c + 3.2) * 1.4)[e < r] < -0.4, 6, 8)
        m[e < r * 0.36] = 8 if f else 12
    return vote(m, w, h, P, 0.42, edge=INK)


def arm(f):
    """整条甩出去的须鞭：左头是根（黑蓝），右头梢上发蓝发亮。粗细由画的时候收"""
    w, h = CELLS["arm"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    u = X / w
    y0 = h / 2 + 0.6 * np.sin(X * 0.2 + math.pi * f)
    r = 5.4 + 0.4 * np.sin(X * 0.31 + 1)
    z = (Y - y0) / r
    on = np.abs(z) < 1
    dark = np.where(z < -0.5, 6, np.where(z < 0.1, 7, np.where(z < 0.62, 8, 9)))
    blue = np.where(z < -0.5, 10, np.where(z < 0.05, 11, np.where(z < 0.6, 12, 13)))
    e = u + 0.03 * np.sin(z * 5 + X * 0.3)
    m[on] = np.where(e > 0.62, blue, np.where((e > 0.48) & (z < 0.4), 12, dark))[on]
    m[on & (np.abs(z + 0.22) < 0.12) & (np.sin(X * 0.15 + f * 1.5) > 0.0) & (e < 0.62)] = 12
    m[on & (np.abs(np.sin(X * 0.36)) < 0.11) & (z > -0.4) & (e < 0.5)] = 9                    # 一节一节的箍
    return vote(m, w, h, P, 0.42, edge=INK)


def limb(f):
    """分形身后拖着的那条岔路：左头是尾（细、黑），右头接着弹（粗一点、里头一线蓝光）。f = 3 灭了"""
    w, h = CELLS["limb"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    u = X / w
    y0 = h / 2 + 0.7 * np.sin(X * 0.23 + f * 1.9) + 0.4 * np.sin(X * 0.61 + f)
    r = (1.0 + 1.5 * u) * (1.0 + 0.22 * np.sin(X * 0.47 + f * 2.3)) * np.clip(u / 0.12, 0.35, 1.0)
    z = (Y - y0) / r
    on = np.abs(z) < 1
    m[on] = np.where(z < -0.15, 8, 9)[on]
    if f < 3:
        core = np.abs(z + 0.1) < 0.2 + 0.32 * u
        m[on & core & (u > 0.3) & (np.sin(X * 0.42 + f * 2.0) > -0.75)] = 13
        m[on & core & (u > 0.62)] = 12
        m[on & (np.abs(z + 0.15) < 0.3) & (u > 0.84)] = 11
    return vote(m, w, h, P, 0.42, edge=INK)


def briar(f):
    """断掉的根合成的一圈：两股粗根绞着走，上面留着一截截扯断的根茬——钝头、断口是平的、都朝一个方向倒。f = 0 松着；1 勒紧了抽过去：根绷粗、断口迸蓝光。
    上沿朝要抽的那一边。横着能接上"""
    w, h = CELLS["briar"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    k = math.tau / w
    c = h - 9.0
    for x, L, r, up in ((10, 13, 2.6, 0.8), (34, 17, 3.2, 1.0), (52, 9, 2.2, 0.6), (77, 15, 3.0, 0.9), (98, 11, 2.4, 1.0), (118, 18, 3.3, 0.75), (143, 12, 2.6, 0.95)):
        L2, up2 = L * [0.85, 1.2][f], up * [0.55, 1.0][f]
        for o in (-w, 0, w):
            if not -30 < x + o < w + 30:
                continue
            ex, ey = x + o + L2, c - 2 - L2 * 0.72 * up2                                # 往前倒的一截，头上是齐的断口
            q, t, sd = curve(X, Y, [(x + o, c), (x + o + L2 * 0.35, c - 3 - L2 * 0.75 * up2), (ex, ey)], r, r * 0.82)
            z = sd / r
            q &= t < 0.93 + 0.05 * np.sin(sd * 3.0)
            m[q] = np.where(z < -0.3, 6, np.where(z < 0.35, 7, 8))[q]
            m[q & (t > 0.8)] = 2 if f == 0 else 11
            m[q & (t > 0.8) & (np.abs(z) < 0.45)] = 3 if f == 0 else 10
    strand(X, Y, m, c + 1.6 * np.sin(X * k * 5), [3.6, 4.3][f] + 0.5 * np.sin(X * k * 7), 1.0)
    strand(X, Y, m, c + 2.4 + 1.7 * np.sin(X * k * 5 + 2.6), [2.8, 3.4][f] + 0.4 * np.sin(X * k * 9), 3.0)
    return vote(m, w, h, P, 0.42, edge=INK)


def furrow(f):
    """冲过去犁开的沟：中间黑、两边翻起来的地皮大小不一，沟底一线蓝光。横着能接上。f = 1 光灭了"""
    w, h = CELLS["furrow"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    k = math.tau / w
    c = h / 2
    half = 5.2 + 0.9 * np.sin(X * k * 5 + 1) + 0.7 * np.sin(X * k * 13)
    y0 = c + 0.8 * np.sin(X * k * 3)
    z = np.abs(Y - y0)
    m[z < half] = 17
    m[(z < half * 0.62)] = 9
    if f == 0:
        yy = y0 + 1.2 * np.sin(X * k * 6 + 0.5)
        m[(np.abs(Y - yy) < 1.0) & (np.sin(X * k * 7 + 1) > -0.45)] = 12
        m[(np.abs(Y - yy) < 0.55) & (np.sin(X * k * 7 + 1) > 0.1)] = 11
    rng = np.random.default_rng(88)
    x = 0.0
    while x < w:
        for s in (-1, 1):
            rx, ry = rng.uniform(1.6, 5.4), rng.uniform(1.2, 2.7)
            px = x + rng.uniform(0, 6)
            py = c + s * (5.8 + rng.uniform(0, 3.0))
            sd = int(rng.integers(1 << 30))
            for o in (-w, 0, w):
                q = KN.plate(X, Y, px + o, py, np.random.default_rng(sd), 3 + sd % 3, rx + 1.0, ry + 0.8)
                v = (Y - py) + (X - px - o) * 0.25
                m[q] = np.where(v[q] < -ry * 0.25, 14, np.where(v[q] < ry * 0.4, 15, 16))
        x += rng.uniform(4.5, 12.0)
    return vote(m, w, h, P, 0.42, edge=INK)


MAKE = {
    "crest": lambda i: water("crest", i), "swell": lambda i: water("swell", i), "spray": lambda i: water("spray", i), "foam": lambda i: water("foam", i),
    "mote": mote, "chip": chip, "slab": slab, "knot": knot, "furrow": furrow, "vine": vine, "arm": arm, "limb": limb, "briar": briar, "spike": spike,
}


def check_gd():
    if not os.path.exists(GD):
        return
    s = open(GD, encoding="utf-8").read()
    blk = s[s.index("const CELLS"):]
    blk = blk[:blk.index("\n}")]
    got = {k: [int(x) for x in v.split(",")] for k, v in re.findall(r'"(\w+)":\s*\[([\d, ]+)\]', blk)}
    if got != CELLS:
        sys.exit("path_canon.gd 的 CELLS 对不上：%s" % {k: (got.get(k), CELLS.get(k)) for k in set(got) | set(CELLS) if got.get(k) != CELLS.get(k)})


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
