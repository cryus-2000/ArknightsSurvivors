#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""偏执泡影照原作改用的小件（docs/448 §19），烘成一张图 game/themes/deep_sea/fx/paranoia/canon.png。

1 纹素 = 2 世界像素，硬边。原作依据（PRTS、docs/452c）：她是海沫变的（“变成最厌恶的样子”）；身子是一只骨头长成的笼子，
里头两团乳黄的光，底下拖着鳍一样的裙；大群的祈望堵住了她的喉咙，她发不出声音，只剩泡沫。所以全场只有四样料：
  泡    bubble 装得下一个人的大泡（鼓起来三格、晃两格、破三格）；orb_s / orb_m / orb_l 飘着追人的泡，里头含着一团乳黄的光
  骨笼  cage 水里升起来的小骨笼（两种 × 暗 / 亮 / 射出去那一下）；rib 结茧时合拢的骨肋；chip 碎骨；thread 弹与弹之间的细骨丝
  海水  crest / swell / spray / foam   一阶段紫、二阶段青蓝（带 _c），水的形状和骑士、伊莎玛拉同一套画法（tools/knight_props_gen.py）
  海沫  girl 她从前的样子，照海沫的原作骨骼取的姿势，用沫的颜色画：站着、蓄力、挥出去、回头、散成沫
另有 ray（两团光被骨笼切开射出来的那道光）、veil（鳍裙垂下来的幕）、mote（乳黄的光屑）。
海沫那几格要原作骨骼（build/prts_ref/_raw/highmo，tools/prts_spine.py highmo 下载，不入库）；没有的时候沿用图里现成的。
每件的位置写在 CELLS 里，跑完核对 paranoia_canon.gd 的 CELLS，对不上就报错。
用法（仓库根目录）：py -3.12 tools/paranoia_props_gen.py [--preview 图片路径 [--only 名字,…] [--k 3]]
"""
import argparse, glob, math, os, re, shutil, sys, tempfile

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ishar_props_gen as IS  # noqa: E402
import knight_props_gen as KN  # noqa: E402
from sami_twin_props_gen import curve, grid, vote  # noqa: E402
from props_zoom import zoom, zoom_grid  # noqa: E402

grid = zoom_grid(grid)
ZOOM = {"spray": (0.82, 29, 49), "spray_c": (0.82, 29, 49)}      # 比队长（40）高出一截的收一号

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "themes", "deep_sea", "fx", "paranoia", "canon.png")
GD = os.path.join(ROOT, "game", "themes", "deep_sea", "mech", "paranoia_canon.gd")
INK = (18, 9, 36)
INK_C = (4, 20, 30)
VIO = [(250, 240, 255), (222, 190, 255), (178, 120, 250), (124, 66, 206), (80, 40, 150), (48, 26, 98), (28, 16, 58)]
CYA = [(240, 254, 255), (176, 238, 250), (92, 206, 232), (40, 152, 190), (18, 104, 142), (10, 66, 98), (6, 38, 60)]
BONE = [(240, 243, 238), (200, 210, 214), (146, 162, 178), (94, 108, 132), (52, 60, 86)]
MILK = [(255, 253, 240), (255, 234, 184), (232, 190, 130), (168, 122, 96), (92, 62, 84)]
SKIRT = [(236, 206, 228), (196, 148, 196), (128, 146, 186), (84, 104, 150), (54, 66, 110), (32, 36, 72)]

CELLS = {
    "crest": [0, 0, 160, 32, 4],
    "crest_c": [0, 32, 160, 32, 4],
    "swell": [0, 64, 60, 30, 4],
    "swell_c": [240, 64, 60, 30, 4],
    "ray": [480, 64, 160, 30, 1],
    "thread": [464, 142, 80, 5, 2],
    "fake": [562, 130, 12, 12, 3],
    "spray": [0, 94, 58, 54, 4],
    "spray_c": [232, 94, 58, 54, 4],
    "foam": [464, 94, 34, 18, 5],
    "foam_c": [464, 112, 34, 18, 5],
    "mote": [464, 130, 9, 9, 4],
    "chip": [500, 130, 10, 10, 6],
    "girl": [0, 148, 64, 46, 9],
    "bubble": [0, 194, 58, 62, 8],
    "cage": [464, 194, 26, 34, 6],
    "rib": [0, 256, 46, 78, 3],
    "veil": [138, 256, 160, 30, 2],
    "orb_l": [458, 256, 46, 46, 3],
    "orb_s": [138, 286, 26, 26, 4],
    "orb_m": [242, 286, 34, 34, 4],
}
SIZE = (640, 334)


def water(fn, i, cyan):
    """借现成那套水的画法，换成紫的 / 青蓝的海水"""
    pal, ink = (CYA, INK_C) if cyan else (VIO, INK)
    old = KN.PAL, KN.INK, IS.TEAL, IS.INK
    KN.PAL, KN.INK, IS.TEAL, IS.INK = pal + KN.PAL[7:], ink, pal, ink
    try:
        return KN.crest(i) if fn == "crest" else getattr(IS, fn)(i, False)
    finally:
        KN.PAL, KN.INK, IS.TEAL, IS.INK = old


def put(out, X, Y, on, cols):
    """把一片布尔图按色号数组写进 m"""
    out[on] = cols[on] if isinstance(cols, np.ndarray) else cols


# ---------------------------------------------------------------- 骨笼
P_CAGE = BONE + MILK + VIO      # 1–5 骨，6–10 光，11–17 水


def bone(X, Y, m, pts, r0, r1, spur=()):
    """一根骨：中间细两头粗一点，左上受光；spur = 沿途岔出去的小刺 [(走到哪, 往哪边, 多长)]"""
    c, t, sd = curve(X, Y, pts, r0, r1)
    w = np.maximum(r0 + (r1 - r0) * t, 0.35)
    z = sd / w
    n = np.where(z < -0.3, 1, np.where(z < 0.25, 2, np.where(z < 0.7, 3, 4)))
    m[c] = n[c]
    k = len(pts) - 1
    for t0, side, L in spur:
        p = [sum(math.comb(k, i) * t0 ** i * (1 - t0) ** (k - i) * q[a] for i, q in enumerate(pts)) for a in (0, 1)]
        p2 = [sum(math.comb(k, i) * (t0 + .04) ** i * (1 - t0 - .04) ** (k - i) * q[a] for i, q in enumerate(pts)) for a in (0, 1)]
        dx, dy = p2[0] - p[0], p2[1] - p[1]
        d = math.hypot(dx, dy) + 1e-6
        dx, dy = dx / d, dy / d
        e = (p[0] + (-dy * side + dx * 0.7) * L, p[1] + (dx * side + dy * 0.7) * L)
        c, t, sd = curve(X, Y, [p, ((p[0] + e[0]) / 2 + dx, (p[1] + e[1]) / 2 + dy), e], (r0 + r1) * 0.36, 0.3)
        m[c] = np.where(sd[c] < 0, 1, 3)


def cage(i):
    """水里升起来的小骨笼：几根骨肋从水里长上来，在顶上合成一簇刺，里头含着一团光。暗 → 亮 → 射出去那一下发白"""
    w, h = CELLS["cage"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    lv, kind = i % 3, i // 3
    cx, cy, by = w / 2, 15.5, h - 5.0
    R = 8.6
    d = np.hypot((X - cx) / 0.94, (Y - cy) * 0.94)
    a = -((X - cx) * 0.5 + (Y - cy) * 0.75) / R                    # 光从左上打
    on = d < R
    if lv == 0:
        tone = np.where(a > 0.45, 9, np.where(a > -0.3, 10, 16))
    elif lv == 1:
        tone = np.where(a > 0.4, 6, np.where(a > -0.15, 7, np.where(a > -0.6, 8, 9)))
    else:
        tone = np.where(d < R * 0.72, 6, np.where(a > -0.2, 6, 7))
    m[on] = tone[on]
    bone(X, Y, m, [(cx - 4, by), (cx - 13.5, by - 8), (cx - 12.5, 4), (cx - 3.0, 4.6)], 1.5, 0.9, ((0.5, -1, 3.2),))     # 左肋
    bone(X, Y, m, [(cx + 4, by), (cx + 13.5, by - 8), (cx + 12.5, 4), (cx + 2.6, 4.6)], 1.5, 0.9, ((0.42, 1, 3.4), (0.68, 1, 2.6)))
    if kind == 0:   # 中间那根分成叉，和她头上那只笼子一个样
        bone(X, Y, m, [(cx - .5, by), (cx - 1.6, 21), (cx + .6, 15)], 1.7, 1.0)
        bone(X, Y, m, [(cx + .4, 16), (cx - 3.4, 12), (cx - 4.4, 7.5)], 1.05, 0.7)
        bone(X, Y, m, [(cx + .4, 16), (cx + 3.0, 11), (cx + 1.8, 5)], 1.05, 0.7)
        spikes = [(-4.5, -.55, 6), (-.6, -.1, 8.5), (3.2, .5, 6.5)]
    else:
        bone(X, Y, m, [(cx - 4.5, by - 3), (cx - 3.6, 15), (cx - 1.0, 5)], 1.2, 0.8)
        bone(X, Y, m, [(cx + 4.5, by - 3), (cx + 4.2, 17), (cx + 1.2, 5)], 1.2, 0.8)
        bone(X, Y, m, [(cx - 9.0, 17.5), (cx, 21.5), (cx + 9.4, 16)], 0.9, 0.9)
        spikes = [(-3.4, -.7, 5), (1.0, .12, 8), (4.2, .75, 5)]
    for x0, lean, L in spikes:
        bone(X, Y, m, [(cx + x0 * .6, 6.4), (cx + x0 * .8 + lean * L * .3, 6 - L * .5), (cx + x0 + lean * L * .7, 6.4 - L * .75)], 1.15, 0.3)
    m[Y > by + 0.8] = 0
    IS.foot(X, Y, m, cx, by, 9.0, 810 + kind, 11, 0.8)
    return vote(m, w, h, P_CAGE, 0.4, edge=INK)


def rib(i):
    """结茧时从水里伸上来、往中间合的骨肋。0 最外头鼓得最开，1 里头一点，2 正面那根，带横着搭过去的叉"""
    w, h = CELLS["rib"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    by = h - 5.0
    if i == 0:
        bone(X, Y, m, [(30, by), (-8, by - 14), (-4, 4), (43, 5)], 3.5, 0.6, ((0.3, -1, 7), (0.5, -1, 8.5), (0.68, -1, 6), (0.44, 1, 6)))
        cx = 28
    elif i == 1:
        bone(X, Y, m, [(25, by), (3, by - 20), (6, 8), (38, 3)], 3.0, 0.6, ((0.36, -1, 6.5), (0.6, -1, 7), (0.5, 1, 7)))
        cx = 24
    else:
        bone(X, Y, m, [(24, by), (17, by - 22), (30, 26), (23, 3)], 3.2, 0.7, ((0.62, 1, 6), (0.8, -1, 5)))
        bone(X, Y, m, [(22.5, 46), (12, 40), (5, 28)], 1.7, 0.5)
        bone(X, Y, m, [(24, 36), (36, 32), (42, 20)], 1.7, 0.5)
        cx = 23
    m[Y > by + 0.8] = 0
    IS.foot(X, Y, m, cx, by, 10.5, 820 + i, 11, 0.95)
    return vote(m, w, h, P_CAGE, 0.4, edge=INK)


def chip(i):
    """碎骨：长短粗细不一的几种断口"""
    w, h = CELLS["chip"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    a = [0.4, 1.3, 2.2, 0.9, 2.8, 1.8][i]
    L, r = [(4.0, 1.5), (3.6, 1.1), (2.6, 1.9), (4.2, 0.9), (2.0, 1.4), (1.5, 1.0)][i]
    dx, dy = math.cos(a) * L, math.sin(a) * L
    cx, cy = w / 2, h / 2
    bone(X, Y, m, [(cx - dx, cy - dy), (cx + dy * .3, cy - dx * .3), (cx + dx, cy + dy)], r, r * 0.5, ((0.5, 1, 2.2),) if i in (0, 3) else ())
    return vote(m, w, h, P_CAGE, 0.4, edge=INK)


def thread(f):
    """弹与弹之间搭着的骨丝：细细一根，隔一段鼓一个小节，横着能接上"""
    w, h = CELLS["thread"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    k = math.tau / w
    y0 = h / 2 + 0.55 * np.sin(X * k * 3 + f * 2.0)
    r = 0.62 + 0.75 * np.clip(np.sin(X * k * 5 + 1.1 + f), 0.55, 1) - 0.41
    d = (Y - y0) / r
    m[np.abs(d) < 1] = np.where(d[np.abs(d) < 1] < 0.1, 1, 3)
    return vote(m, w, h, P_CAGE, 0.34, edge=None)


# ---------------------------------------------------------------- 泡
def film(X, Y, cx, cy, rx, ry, seed=0, thick=1.0):
    """一层泡膜（返回色号，0 = 空、9 = 里头那一层淡淡的水色）：膜一边厚一边薄，左上一道亮弧，右下反一点光"""
    u, v = (X - cx) / rx, (Y - cy) / ry
    ang = np.arctan2(v, u)
    wob = 1 + 0.022 * np.sin(ang * 3 + seed * 2.1) + 0.014 * np.sin(ang * 5 - seed * 1.7)
    d = np.hypot(u, v) / wob
    R = min(rx, ry)
    t = (1 - d) * R                                        # 离膜外沿几纹素
    m = np.zeros(X.shape, int)
    m[d < 1] = 9
    th = (1.7 + 1.5 * (0.5 + 0.5 * np.cos(ang - 0.8))) * thick
    m[(d < 1) & (t < th + 1.6 * thick)] = 8                # 膜里侧一层半透的
    m[(d < 1) & (t < th)] = np.where((ang > -2.9) & (ang < -0.6), 2, np.where((ang > 0.1) & (ang < 1.7), 3, 4))[(d < 1) & (t < th)]
    hi = (d < 0.86) & (d > 0.70) & (ang > -2.75) & (ang < -1.8)
    m[hi] = 1
    m[(d < 0.84) & (d > 0.74) & (ang > -1.62) & (ang < -1.42)] = 1
    m[(d < 0.84) & (d > 0.75) & (ang > 0.45) & (ang < 1.15)] = 3
    return m


def glass(m, w, h, pal, ink, a_in=78, a_ring=150, milk=False):
    """vote 之后把 8、9 号（膜里侧、泡里头）换成半透明"""
    cols = pal + [pal[3], pal[4]] + (MILK if milk else [])
    im = vote(m, w, h, cols, 0.4, edge=ink)
    for c, al in ((pal[3], a_ring), (pal[4], a_in)):
        pass
    # 8、9 号和 4、5 号颜色相同，靠重投一次分辨
    k = m.reshape(h, IS.grid.__globals__["SS"], w, -1).transpose(0, 2, 1, 3).reshape(h, w, -1)
    n = np.stack([(k == q).mean(2) for q in range(len(cols) + 1)], 2)
    pick = n[:, :, 1:].argmax(2) + 1
    body = n[:, :, 1:].sum(2) >= 0.4
    im[body & (pick == 8), 3] = a_ring
    im[body & (pick == 9), 3] = a_in
    return im


def bubble(f):
    """装得下一个人的大泡。0–2 从水面鼓起来，3–4 满的、轻轻晃，5–7 破开：膜先裂口，卷成几片月牙往外甩，剩水珠"""
    w, h = CELLS["bubble"][2:4]
    X, Y = grid(w, h)
    cx, by = w / 2, h - 3.0
    if f < 5:
        rx, ry = [(13, 10), (20, 19), (25.5, 27.0), (26.2, 26.2), (24.8, 28.0)][f]
        return glass(film(X, Y, cx, by - ry, rx, ry, f), w, h, VIO, INK)
    m = np.zeros(X.shape, int)
    rng = np.random.default_rng(860)
    cy = by - 27
    q = f - 5
    for z in range(9):                                     # 膜碎成的月牙，长短差一倍多
        a = math.tau * (z + rng.uniform(0.1, 0.8)) / 9
        L = rng.uniform(0.18, 0.5) * [1.25, 0.8, 0.4][q]
        R = [25.5, 27.0, 28.0][q] * rng.uniform(0.94, 1.04)
        d = np.hypot(X - cx, Y - cy - [0, 0.6, 3][q])
        da = np.abs((np.arctan2(Y - cy, X - cx) - a + math.pi) % math.tau - math.pi)
        th = [2.0, 1.5, 0.95][q] * np.sqrt(np.clip(1 - (da / L) ** 2, 0, 1))
        c = (np.abs(d - R) < th) & (da < L)
        m[c] = np.where(d[c] > R, 1, 2) if z % 3 else np.where(d[c] > R, 2, 3)
    for z in range([10, 18, 14][q]):
        a, R = rng.uniform(0, math.tau), rng.uniform([18, 14, 16][q], 29)
        x, y = cx + math.cos(a) * R * 0.95, cy + math.sin(a) * R + [0, 1.5, 6][q]
        rr = rng.uniform(0.6, 1.7) * [1.1, 1, 0.75][q]
        c = np.hypot(X - x, Y - y) < rr
        m[c] = 1 + z % 3
    m[(X < 1) | (X > w - 1) | (Y < 1) | (Y > h - 1)] = 0
    return vote(m, w, h, VIO, 0.36, edge=INK if q < 2 else None)


def orb(cell, f, R, cyan, hot):
    """飘着的泡，里头含着一团乳黄的光（她那两团光，被水裹着）。hot = 光有多亮：0 暗 1 平时 2 快要撑破"""
    w, h = CELLS[cell][2:4]
    X, Y = grid(w, h)
    cx, cy = w / 2, h / 2
    sx = [1.0, 1.045, 0.965, 1.0][f % 4]
    m = film(X, Y, cx, cy, R * sx, R / sx, f + 3, 0.72 + R / 60.0)
    ox, oy = [(0.10, 0.12), (0.02, 0.16), (0.14, 0.06), (0.05, 0.1)][f % 4]
    a = np.arctan2(Y - cy - oy * R, X - cx - ox * R)
    d = np.hypot((X - cx - ox * R) * (1.0, 1.08, 0.94)[f % 3], Y - cy - oy * R) / (R * [0.34, 0.4, 0.5][hot]) / (1 + 0.05 * np.sin(a * 2 + f * 1.6) + 0.03 * np.sin(a * 5 + f))
    on = d < 1
    m[on & (m != 1)] = np.where(np.hypot(X - cx - ox * R + 0.12 * R, Y - cy - oy * R + 0.14 * R) < R * 0.17, 10, np.where(d < 0.72, 11, 12))[on & (m != 1)]
    m[(d >= 1) & (d < 1.22) & (m == 9)] = 13
    if hot == 2:                                           # 快要破：膜被撑薄，光团外头再晕一层，贴着膜的一侧透出弯弯一道
        m[(d >= 1) & (d < 1.34) & ((m == 9) | (m == 13))] = 13
        e2 = np.hypot(X - cx, Y - cy) / R
        m[(e2 > 0.74) & (e2 < 0.84) & (np.abs(np.arctan2(Y - cy, X - cx) - 0.7) < 0.62) & (m == 9)] = 12
    return glass(m, w, h, CYA if cyan else VIO, INK_C if cyan else INK, 120, 190, True)


# ---------------------------------------------------------------- 光、幕、光屑
def ray(_i):
    """骨笼切开的一道光：中间乳黄，两边镶紫，上头落着一道道骨肋的影子，横着能接上"""
    w, h = CELLS["ray"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    k = math.tau / w
    d = np.abs(Y - h / 2)
    e = 12.0 + 1.0 * np.sin(X * k * 7 + 1) + 0.7 * np.sin(X * k * 17)
    m[d < e] = 8                                            # 紫边（VIO 接在 MILK 后面）
    m[d < e - 2.2] = 7
    m[d < e - 4.0] = 6
    c = 7.0 + 0.5 * np.sin(X * k * 5) + 0.4 * np.sin(X * k * 13 + 2)
    m[d < c] = 3
    m[d < c - 1.4] = 2
    m[d < c - 3.4] = 1
    rng = np.random.default_rng(880)                         # 骨肋的影子：斜着的几道，粗细、间隔都不一样
    for x0, r, sl in ((9, 1.5, .5), (36, 0.8, .7), (52, 1.9, .4), (88, 1.1, .6), (99, 0.7, .8), (131, 1.7, .5)):
        u = (X - x0 - sl * (Y - h / 2) + w / 2) % w - w / 2
        s = (np.abs(u) < r * (0.55 + 0.45 * d / 11)) & (d < e - 0.8)
        m[s] = np.where(m[s] <= 3, np.minimum(m[s] + 2, 4), np.minimum(m[s] + 1, 9))
    for q in range(26):                                      # 边上甩出来的光屑
        x, y = rng.uniform(0, w), h / 2 + rng.choice([-1, 1]) * rng.uniform(12.2, 14.2)
        L = rng.uniform(1, 5)
        c = (np.abs((X - x + w / 2) % w - w / 2) < L) & (np.abs(Y - y) < 0.55)
        m[c & (m == 0)] = 7
    return vote(m, w, h, MILK + VIO, 0.4, edge=None)


def fake(i):
    """影子吐的空心泡：只有断开的一圈薄膜，没有芯，不伤人"""
    w, h = CELLS["fake"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    a = np.arctan2(Y - h / 2, X - w / 2)
    d = np.hypot(X - w / 2, Y - h / 2)
    on = (np.abs(d - 4.4) < 0.62) & (np.abs((a - i * 1.3 + math.pi) % math.tau - math.pi) > 0.45)
    m[on] = np.where((a > -2.8) & (a < -0.9), 1, 2)[on]
    im = vote(m, w, h, VIO, 0.36, edge=None)
    im[im[:, :, 3] > 0, 3] = 150
    return im


def veil(f):
    """鳍裙垂下来的幕：前沿（上沿）一道亮边，后面是一根根鳍条拉着的薄膜，越往后越散，梢上发粉。横着能接上"""
    w, h = CELLS["veil"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    k = math.tau / w
    ph = math.pi * f
    front = 4.0 + 1.5 * np.sin(X * k * 4 + ph) + 0.8 * np.sin(X * k * 9 + 1 - ph)
    n = 14
    xs = [(q + [0.0, .2, -.15, .1, -.25][q % 5]) * w / n for q in range(n)]
    lens = [22, 15, 19, 24, 13, 18, 23, 16, 21, 12, 20, 24, 14, 18]
    best = np.full(X.shape, 1e9)
    L = np.zeros(X.shape)
    for q, x0 in enumerate(xs):                              # 每一点归最近的那根鳍条管：两根之间的膜凹进去
        u = (X - x0 - 2.0 * np.sin((Y - 4) * 0.16 + q + ph) * (Y - 4) / 20 + w / 2) % w - w / 2
        c = np.abs(u) < best
        best = np.where(c, np.abs(u), best)
        L = np.where(c, lens[q] * (1 - (np.abs(u) / (w / n * 0.62)) ** 1.5 * 0.62), L)
    y = Y - front
    on = (y > 0) & (y < L)
    t = y / np.maximum(L, 1)
    m[on] = np.where(t < 0.3, 4, np.where(t < 0.66, 5, 4))[on]
    m[on & (t > 0.72)] = 2
    m[on & (t > 0.9)] = 1
    m[on & (best < 0.6)] = np.where(t < 0.62, 3, 1)[on & (best < 0.6)]
    m[on & (np.abs(best - 3.2) < 0.4) & (t < 0.7)] = 6
    m[(y > -1.0) & (y < 1.4) & (L > 0)] = 1
    m[(y >= 1.4) & (y < 2.6)] = 3
    return vote(m, w, h, SKIRT, 0.4, edge=INK)


def mote(i):
    w, h = CELLS["mote"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    d = np.hypot((X - w / 2) * [1, 1, 1, 1][i], Y - h / 2)
    R = [3.7, 2.8, 2.0, 1.2][i]
    e = d + 0.45 * np.minimum(np.abs(X - w / 2), np.abs(Y - h / 2))      # 四个角收一点，不是方块
    m[e < R] = 3
    m[e < R * 0.74] = 2
    m[e < R * 0.46] = 1
    return vote(m, w, h, MILK, 0.4, edge=(96, 48, 130) if i < 1 else None)


# ---------------------------------------------------------------- 海沫
#        原作轨, 时刻, 转多少度（正 = 往前倾）, 左右翻
# 站着那格用她「泡影，殆尽」架着镰刀的样子（Skill_2_Idle）：正是这一招，缩小了也认得出是谁
GIRL = [("Skill_2_Idle", 0.0, 0, False), ("Skill_2_Attack", 0.2, -3, False), ("Skill_1", 0.28, -4, False), ("Attack", 0.53, 10, False), ("Attack", 0.56, 20, False), ("Skill_2_Attack", 0.33, 0, True),
        ("Skill_2_Idle", 0.0, 0, True), ("Skill_2_Idle", 0.0, 0, True), ("Skill_2_Idle", 0.0, 0, True)]
GIRL_X = [32, 32, 32, 16, 36, 32, 32, 32, 32]   # 脚在格子里第几列（挥出去那格镰刀伸得远，人靠左）；和 paranoia_canon.gd 的 GIRL_X 一致
GIRL_H = 33.0        # 站着从脚到头顶几纹素
EYES = [(34, 37, 27), (32, 35, 26), (31, 34, 28), (20, 23, 27), (45, 48, 31), (28, 31, 27), (26, 29, 27)]   # 两只眼在哪一格纹素（左、右、行）：脸上只剩这两点
G_PAL = [(252, 246, 255), (226, 200, 255), (176, 130, 236), (116, 74, 186), (72, 42, 132), (42, 24, 84)]


def girl_all():
    """照原作骨骼取九格，缩到同一把尺子，压成沫的六档颜色：受光的边发白，暗的地方是深紫的水。后三格从脚往上散成沫"""
    import prts_spine as PS
    raw = os.path.join(PS.RAW, "highmo", "char_4066_highmo")
    if not os.path.exists(raw + ".skel"):
        return None
    tmp = tempfile.mkdtemp()
    try:
        r = PS.run_render({"skel": raw + ".skel", "atlas": raw + ".atlas", "out_dir": tmp, "size": 900, "flip": False,
                           "frames": [{"name": "g%d" % i, "anim": q[0], "t": q[1]} for i, q in enumerate(GIRL)]})
        ims = [Image.open(os.path.join(tmp, "g%d.png" % i)).convert("RGBA") for i in range(len(GIRL))]
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    k = GIRL_H / 337.0                                         # 900 见方里她从脚到头顶 337
    fx, fy = 431.0, 746.0                                      # 脚在哪（骨骼的原点附近，几个动作共用）
    w, h = CELLS["girl"][2:4]
    out = np.zeros((h, w * 9, 4), np.uint8)
    rng = np.random.default_rng(890)
    for i, im in enumerate(ims):
        _, _, rot, flip = GIRL[i]
        if rot:
            im = im.rotate(-rot, Image.BICUBIC, center=(fx, fy))
        W, H = int(w / k), int(h / k)
        x0, y0 = int(fx - W * ((w - GIRL_X[i]) if flip else GIRL_X[i]) / w), int(fy - H * 0.955)
        im = im.crop((x0, y0, x0 + W, y0 + H))
        if flip:
            im = im.transpose(Image.FLIP_LEFT_RIGHT)
        a = np.asarray(im.resize((w * 4, h * 4), Image.LANCZOS)).astype(float)
        al = a[:, :, 3].reshape(h, 4, w, 4).mean((1, 3)) / 255
        # 先按料分（脸和白裙 / 斗篷和镰刀刃 / 蓝紫的角和尾 / 灰发 / 黑的），每个纹素里谁占得多算谁：缩小了还分得出脸、头发、镰刀
        mx, mn = a[:, :, :3].max(2), a[:, :, :3].min(2)
        sat = (mx - mn) / np.maximum(mx, 1)
        cold = a[:, :, 2] > a[:, :, 0] + 22
        cls = np.where(mx < 78, 4, np.where(cold & (sat > 0.28), np.where(mx > 200, 1, 2), np.where(mx > 196, 0, np.where(mx > 150, 1, 3))))
        vote = np.stack([((cls == q) & (a[:, :, 3] > 128)).reshape(h, 4, w, 4).sum((1, 3)) * g for q, g in enumerate([1.25, 1.3, 1.1, 1.0, 0.72])])
        n = vote.argmax(0)
        body = al > 0.42
        P = np.pad(body, 1)
        rim = body & (~P[:-2, 1:-1] | ~P[1:-1, :-2])                       # 左上的边受光，右下的边沉一档
        n[rim] = np.maximum(n[rim] - 1, 0)
        rim2 = body & (~P[2:, 1:-1] | ~P[1:-1, 2:]) & ~rim
        n[rim2] = np.minimum(n[rim2] + 1, 4)
        c = np.zeros((h, w, 4), np.uint8)
        if i < len(EYES):
            n[EYES[i][2], [EYES[i][0], EYES[i][1]]] = 5
        c[body] = np.array([(*q, 255) for q in G_PAL], np.uint8)[n[body]]
        ring = (P[:-2, 1:-1] | P[2:, 1:-1] | P[1:-1, :-2] | P[1:-1, 2:]) & ~body
        c[ring] = (*INK, 255)
        if i >= 6:                                                         # 散成沫：从脚往上，一坨一坨变成泡，再飘开
            cut = [0.72, 0.4, 0.08][i - 6]
            yy, xx = np.mgrid[0:h, 0:w]
            fz = (yy / h) - cut + 0.09 * np.sin(xx * 0.9 + i) + 0.07 * np.sin(xx * 0.37 + yy * 0.6)
            c[fz > 0] = 0
            for q in range([26, 34, 26][i - 6]):
                ys, xs = np.nonzero(body & (yy / h > cut - 0.1))
                if not len(ys):
                    break
                z = rng.integers(len(ys))
                rr = rng.uniform(0.7, 3.0)
                px, py = xs[z] + rng.uniform(-6, 6) * (i - 5) * 0.5, ys[z] - rng.uniform(0, 7) * (i - 5) * 0.6
                dd = np.hypot(xx - px, yy - py)
                on = dd < rr
                c[on & (dd > rr - 1.1)] = (*G_PAL[int(rng.integers(0, 3))], 255)
                c[on & (dd <= rr - 1.1)] = (*G_PAL[3], 110)
        out[:, i * w:(i + 1) * w] = c
    return out


_girl = []


def girl(i):
    if not _girl:
        g = girl_all()
        if g is None:                                                       # 没有原作骨骼：沿用图里现成的
            x, y, w, h, k = CELLS["girl"]
            g = np.asarray(Image.open(OUT).convert("RGBA"))[y:y + h, x:x + w * k] if os.path.exists(OUT) else np.zeros((h, w * k, 4), np.uint8)
        _girl.append(g)
    w = CELLS["girl"][2]
    return _girl[0][:, i * w:(i + 1) * w]


MAKE = {
    "crest": lambda i: water("crest", i, False), "crest_c": lambda i: water("crest", i, True),
    "swell": lambda i: water("swell", i, False), "swell_c": lambda i: water("swell", i, True),
    "spray": lambda i: water("spray", i, False), "spray_c": lambda i: water("spray", i, True),
    "foam": lambda i: water("foam", i, False), "foam_c": lambda i: water("foam", i, True),
    "ray": ray, "thread": thread, "mote": mote, "chip": chip, "fake": fake, "girl": girl, "bubble": bubble, "cage": cage, "rib": rib, "veil": veil,
    "orb_l": lambda i: orb("orb_l", i, [16.5, 18.8, 20.6][i], True, i),
    "orb_s": lambda i: orb("orb_s", i, 10.6, True, 1),
    "orb_m": lambda i: orb("orb_m", i, 14.4, False, 1),
}


def check_gd():
    if not os.path.exists(GD):
        return
    s = open(GD, encoding="utf-8").read()
    blk = s[s.index("const CELLS"):]
    blk = blk[:blk.index("\n}")]
    got = {k: [int(x) for x in v.split(",")] for k, v in re.findall(r'"(\w+)":\s*\[([\d, ]+)\]', blk)}
    if got != CELLS:
        sys.exit("paranoia_canon.gd 的 CELLS 对不上：%s" % {k: (got.get(k), CELLS.get(k)) for k in set(got) | set(CELLS) if got.get(k) != CELLS.get(k)})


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
