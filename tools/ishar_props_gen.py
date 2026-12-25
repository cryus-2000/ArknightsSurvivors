#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""伊莎玛拉照原作改用的小件（docs/448 §18），烘成一张图 game/themes/deep_sea/fx/ishar/canon.png。

1 纹素 = 2 世界像素，硬边不透明。原作依据（PRTS、docs/452c）：变身以后白鳞、背上一排金棘、嘴里含着青光；
「她不再歌唱，它为大群发声」；抗争之泪是白金色的星芒；第三结局里海水变成鲜红，之后是大静谧。所以全场只有四样料：
  金棘  spine   从地里、水里刺出来的金色棘刺，一丛一丛，高矮差两三倍
  白鳞  scale   崩下来的鳞片；plate 立在她四周的整片大鳞（一只连线的海嗣一片）
  泪    star    白金星芒，长短不一的八道芒；bloom 落地绽开的四格；mote 飘着的光屑
  海水  crest / swell / spray / foam   青绿一套、鲜红一套（带 _r），水的形状和最后的骑士同一套画法（tools/knight_props_gen.py）
另有 thorn（海嗣沿地刺出来的骨刺）、vein（海嗣连到她身上的那道水脉）、voice（声：一道道弧，前沿亮、往后散）。
每件的位置写在 CELLS 里，跑完核对 ishar_canon.gd 的 CELLS，对不上就报错。
用法（仓库根目录）：py -3.12 tools/ishar_props_gen.py [--preview 图片路径 [--only 名字,…] [--k 3]]
"""
import argparse, math, os, re, sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import knight_props_gen as KN  # noqa: E402
from sami_twin_props_gen import curve, grid, vote  # noqa: E402
from props_zoom import zoom, zoom_grid  # noqa: E402

grid = zoom_grid(grid)
ZOOM = {"spine": (0.85, 17, 49), "spray": (0.82, 29, 49), "spray_r": (0.82, 29, 49)}      # 比队长（40）高出一截的收一号

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "themes", "deep_sea", "fx", "ishar", "canon.png")
GD = os.path.join(ROOT, "game", "themes", "deep_sea", "mech", "ishar_canon.gd")
INK = (4, 22, 30)
INK_R = (26, 4, 12)
INK_G = (30, 18, 14)
TEAL = [(240, 255, 250), (178, 240, 226), (98, 206, 196), (44, 156, 156), (20, 106, 116), (10, 68, 82), (5, 38, 50)]
CRIM = [(255, 230, 222), (248, 168, 158), (222, 90, 90), (178, 42, 56), (126, 20, 40), (80, 10, 30), (44, 5, 20)]
GOLD = [(255, 250, 222), (250, 224, 140), (222, 172, 66), (168, 114, 36), (108, 66, 26), (60, 34, 20)]
BONE = [(250, 252, 244), (218, 226, 212), (164, 180, 172), (104, 124, 124), (56, 72, 80)]
PAL_G = GOLD + TEAL          # 1–6 金，7–13 水
PAL_B = BONE + TEAL          # 1–5 骨，6–12 水
SCALE = [(255, 255, 250), (226, 236, 232), (176, 196, 198), (116, 140, 150), (62, 82, 96), (250, 224, 140), (222, 172, 66)]
STAR = [(255, 255, 255), (255, 248, 214), (250, 224, 140), (222, 172, 66), (150, 226, 226), (60, 150, 164)]

CELLS = {
    "crest": [0, 0, 160, 32, 4],
    "crest_r": [0, 32, 160, 32, 4],
    "swell": [0, 64, 60, 30, 4],
    "swell_r": [240, 64, 60, 30, 4],
    "voice": [480, 64, 160, 15, 1],
    "vein": [480, 80, 80, 7, 2],
    "spray": [0, 94, 58, 54, 4],
    "spray_r": [232, 94, 58, 54, 4],
    "spine": [464, 94, 34, 54, 5],
    "foam": [0, 148, 34, 18, 5],
    "foam_r": [170, 148, 34, 18, 5],
    "scale": [340, 148, 12, 11, 6],
    "mote": [412, 148, 9, 9, 4],
    "star": [448, 148, 30, 30, 2],
    "thorn": [508, 148, 22, 40, 4],
    "bloom": [0, 178, 60, 50, 4],
    "plate": [240, 188, 26, 34, 3],
}
SIZE = (640, 228)


def sea(fn, i, red):
    """借骑士那套水的画法，换成青绿 / 鲜红的海水"""
    old = KN.PAL, KN.INK
    pal = CRIM if red else TEAL
    KN.PAL, KN.INK = pal + KN.PAL[7:], INK_R if red else INK
    try:
        return getattr(KN, fn)(i)
    finally:
        KN.PAL, KN.INK = old


def swell(f, red):
    """水面拱起来：一座圆鼓鼓的水包，一格比一格高；顶上顶着碎沫，水从两边淌下来，脚边一圈断开的沫线"""
    w, h = CELLS["swell"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    cx, by = w / 2, h - 5.0
    W, H = [13.0, 18.0, 23.0, 26.5][f], [4.5, 8.5, 13.5, 19.0][f]
    x = (X - cx - 1.2 * (by - Y) / H) / W
    prof = lambda u: (np.exp(-((u + 0.06) / 0.4) ** 2) + 0.4 * np.exp(-((u - 0.52) / 0.2) ** 2) + 0.3 * np.exp(-((u + 0.62) / 0.17) ** 2)) * np.clip((1 - np.abs(u)) * 4, 0, 1)
    top = H * prof(x)                                   # 中间一座大的，两边跟着矮的，肩是凹下去的
    y = by - Y
    on = (np.abs(x) < 1) & (y < top) & (y > -2.4 * np.sqrt(np.clip(1 - x * x, 0, 1)))
    d = np.clip(y / np.maximum(top, 0.1), -1, 1)       # 0 水面 → 1 水包的皮
    tone = 5 - 1.5 * d - 1.4 * np.clip(-x, -0.4, 1) + 0.9 * np.clip(x, 0, 1)
    m[on] = np.clip(np.round(tone[on]), 3, 6)
    for k, a0, a1 in ((0.86, -0.75, 0.1), (0.62, -0.5, 0.42), (0.4, -0.86, -0.2), (0.34, 0.1, 0.7)):   # 顺着水包淌的亮线，长短不一
        c = on & (np.abs(y - top * k) < 0.55) & (x > a0) & (x < a1)
        m[c] = 2 if k > 0.6 else 3
    rng = np.random.default_rng(700 + f)
    for q in range([1, 3, 5, 7][f]):           # 顶上的碎沫：稀稀拉拉几坨，不盖成一顶帽子
        u = rng.uniform(-0.62, 0.5)
        yy = by - H * float(prof(np.array(u))) + rng.uniform(-0.3, 0.9)
        rx, ry = rng.uniform(1.0, 3.6), rng.uniform(0.6, 1.2)
        c = ((X - cx - 1.2 - u * W) / rx) ** 2 + ((Y - yy) / ry) ** 2 < 1
        m[c] = np.where((Y - yy)[c] < 0.3 * ry, 1, 2)
    for q in range([0, 1, 3, 6][f]):           # 甩起来的水珠
        c = (X - cx - rng.uniform(-15, 17)) ** 2 + (Y - by + H + rng.uniform(0.5, 4.5)) ** 2 < rng.uniform(0.5, 1.2) ** 2
        m[c] = 1 + q % 2
    for a0, a1 in ((-0.98, -0.5), (-0.36, 0.08), (0.2, 0.62), (0.74, 1.0)):   # 脚边的沫线
        c = (x > a0) & (x < a1) & (np.abs(y + 2.2 * np.sqrt(np.clip(1 - x * x, 0, 1))) < 0.65)
        m[c] = 1
    return vote(m, w, h, CRIM if red else TEAL, 0.4, edge=INK_R if red else INK)


#        往哪歪   多高  根多粗  根在哪
TONGUES = [(-.78, 26, 3.0, -7), (.82, 22, 2.8, 8), (-.4, 38, 3.6, -4), (.46, 33, 3.4, 5), (-.06, 46, 4.2, 0), (.2, 24, 2.6, 3), (-1.05, 14, 2.2, -9), (1.15, 12, 2.0, 10)]


def spray(f, red):
    """水炸起来：几股水舌从一处往外翻，梢上卷成珠子，断开，落下去。起 → 满 → 断 → 落"""
    w, h = CELLS["spray"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    cx, by = w / 2, h - 5.0
    rng = np.random.default_rng(720)
    up = [0.5, 1.0, 1.04, 0.0][f]
    for q, (lean, L, r, x0) in enumerate(TONGUES if f < 3 else []):
        L2, r2 = min(L * up, 45.0), r * [1.25, 1.0, 0.62][f]
        ex, ey = cx + x0 + lean * L2 * 0.72, by - L2 * (1 - 0.16 * lean * lean)
        if f == 2:
            ex, ey = ex + lean * 5, ey + 3 + 2 * abs(lean)
        c, t, sd = curve(X, Y, [(cx + x0 * 0.55, by + 1), (cx + x0 * 0.9 + lean * L2 * 0.1, by - L2 * 0.62), (cx + x0 + lean * L2 * 0.42, by - L2 * 1.12), (ex, ey)], r2 * 1.35, r2 * 0.1)
        if f == 2:   # 中间断开几截，每一截两头尖
            br = np.sin(t * (9 + q % 3 * 2) + q * 2.1)
            c &= (t > 0.25) & (np.abs(sd) < r2 * (1.2 - t) * np.clip(br + 0.25, 0, 1))
        ww = np.maximum(r2 * 1.35 * (1 - 0.92 * t), 0.4)
        z = sd / ww
        tone = np.where(z < -0.35, 2, np.where(z < 0.2, 3, np.where(z < 0.62, 4, 5)))
        tone = np.where(np.abs(z + 0.1) < 0.16, 2, tone)         # 舌面上一道流光
        tone = np.where(t > 0.82, np.minimum(tone, 1 + (z > 0.3)), tone)
        tone = np.where(t < 0.16, np.minimum(tone + 1, 6), tone)
        m[c] = tone[c]
        for z in range(3 if f else 1):            # 梢头前面甩出去的几滴，越远越小
            k2 = 2.6 + 3.1 * z + 0.7 * (q % 3)
            vx, vy = lean * 0.75, -0.55 + 0.5 * abs(lean) + 0.24 * z
            n = math.hypot(vx, vy) + 1e-6
            dx, dy = X - ex - vx / n * k2, Y - ey - vy / n * k2
            rb = [1.5, 1.15, 0.8][z] * (0.8 + 0.2 * (q % 3))
            m[(dx * dx + dy * dy < rb * rb)] = 1 + (z + q) % 2
    if f < 2:                                 # 水舌之间连着的那片水幕
        k = np.clip(1 - ((X - cx) / [12.0, 15.0][f]) ** 2, 0, 1)
        sheet = (by - Y < [9.0, 15.0][f] * k ** 0.7 * (0.8 + 0.2 * np.sin(X * 1.1 + f))) & (Y <= by) & (k > 0)
        m[sheet & (m == 0)] = np.where((X - cx)[sheet & (m == 0)] < -2, 4, 5)
    for q in range([3, 6, 13, 13][f]):        # 甩出去的水珠，越甩越远
        a = -math.pi * rng.uniform(0.1, 0.9)
        R = rng.uniform(14, 27) * [0.7, 1.0, 1.0, 0.95][f]
        x, y = cx + math.cos(a) * R * 1.0, by - 6 + math.sin(a) * R * [1.1, 1.45, 1.2, 0.7][f]
        rr = rng.uniform(0.65, 1.7) * [1, 1, 1, 0.8][f]
        c = ((X - x) / rr) ** 2 + ((Y - y) / (rr * 1.25)) ** 2 < 1
        m[c] = np.where((X - x)[c] < 0.1, 1, 3)
    rw = [9.0, 13.0, 16.0, 19.0][f]
    if f < 3:
        foot(X, Y, m, cx, by, rw, 730 + f, 1, 0.9)
    else:                                     # 落回去：一圈断开的水纹
        for k, a0, a1 in ((1.0, 0.3, 1.5), (1.0, 2.1, 3.6), (1.0, 4.2, 5.6), (0.6, 1.0, 2.6), (0.6, 3.6, 5.0)):
            e = np.hypot((X - cx) / (rw * k), (Y - by) / (rw * k * 0.26))
            ang = np.arctan2((Y - by) / 0.26, X - cx) % math.tau
            m[(np.abs(e - 1) < 0.085 / k) & (ang > a0) & (ang < a1)] = 1 if k == 1.0 else 2
    m[Y > h - 1.2] = 0
    return vote(m, w, h, CRIM if red else TEAL, 0.38, edge=INK_R if red else INK)


def horn(X, Y, m, p0, lean, L, r, base, ring=True):
    """一根棘：根粗尖细、往一边弯，左面受光、右面深；身上几圈生长纹；尖上发白"""
    ex, ey = p0[0] + lean * L, p0[1] - L * math.sqrt(max(0.05, 1 - lean * lean * 0.5))
    mid = (p0[0] + lean * L * 0.18, p0[1] - L * 0.62)
    c, t, sd = curve(X, Y, [p0, mid, (ex, ey)], r, 0.35)
    w = np.maximum(r + (0.35 - r) * t, 0.4)
    z = sd / w * (1 if lean >= 0 else -1)
    tone = np.where(z < -0.45, 2, np.where(z < 0.15, 3, np.where(z < 0.6, 4, 5)))
    tone = np.where(t > 0.8, np.minimum(tone, np.where(z < 0.3, 1, 2)), tone)
    tone = np.where((t < 0.22) & (z > -0.45), np.minimum(tone + 1, 6 if base == 0 else 5), tone)
    if ring:
        g = np.abs(((t * L / 5.2) + 0.12 * z) % 1.0 - 0.5) < 0.09
        tone = np.where(g & (t < 0.72) & (z > -0.6), np.minimum(tone + 1, 6 if base == 0 else 5), tone)
    m[c] = base + np.clip(tone[c], 1, 6 if base == 0 else 5)


def foot(X, Y, m, cx, by, rw, sd, k0, big=1.0):
    """根上翻起来的水沫：一小坨一小坨，大小差两三倍。k0 = 水的第一档在色表里排第几"""
    b = np.zeros(m.shape, int)
    KN.foam_base(b, X, Y, cx, by, rw, sd, big)
    m[b > 0] = np.where(b[b > 0] == 1, k0, k0 + 2)


SPINES = [  # 每丛：(根的偏移, 往哪歪, 多高, 多粗)，后面的先画。根挤在一起、往外岔，粗的那根在前
    [(-6, -.36, 27, 3.2), (6, .56, 21, 3.0), (3, .3, 37, 3.9), (-2, -.1, 47, 5.0), (8, .86, 11, 2.2)],
    [(5, .36, 30, 3.6), (-4, -.28, 37, 4.4), (1, .12, 21, 3.2), (-7, -.76, 13, 2.4)],
    [(-1, .2, 41, 4.8), (-5, -.42, 20, 3.0), (5, .6, 23, 3.1)],
    [(-3, -.3, 21, 3.4), (3, .34, 27, 3.8), (0, .02, 13, 2.6)],
    [(2, .44, 16, 2.8), (-3, -.34, 19, 3.2)],
]


def spine(i):
    w, h = CELLS["spine"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    cx, by = w / 2 - 0.5, h - 5.0
    for x0, lean, L, r in SPINES[i]:
        horn(X, Y, m, (cx + x0, by), lean, L, r, 0)
    m[Y > by + 0.8] = 0
    foot(X, Y, m, cx, by, [14, 13, 11, 10, 8][i], 500 + i, 7, 0.95)
    return vote(m, w, h, PAL_G, 0.4, edge=INK_G)


def thorn(i):
    """海嗣的骨刺：白骨色，直一些、短一些，根上也是水沫"""
    w, h = CELLS["thorn"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    cx, by = w / 2 - 0.5, h - 4.5
    for x0, lean, L, r in [[(-4, -.3, 18, 1.9), (3, .26, 32, 2.7)], [(5, .4, 15, 1.8), (-1, -.1, 27, 2.6)], [(-3, -.34, 24, 2.3), (4, .3, 17, 1.9)], [(0, .2, 15, 2.0), (5, .5, 9, 1.4)]][i]:
        horn(X, Y, m, (cx + x0, by), lean, L, r, 0, ring=False)
    m[Y > by + 0.8] = 0
    foot(X, Y, m, cx, by, [8.5, 8, 8, 7][i], 520 + i, 6, 0.8)
    return vote(m, w, h, PAL_B, 0.4, edge=INK)


def scale(i):
    """崩下来的鳞：贝壳一样的扇形，带一道金边"""
    w, h = CELLS["scale"][2:4]
    X, Y = grid(w, h)
    a = [0.3, 1.5, 2.6, 3.7, 4.8, 5.7][i]
    s = [1.0, 0.8, 1.05, 0.65, 0.9, 0.55][i]
    x, y = X - w / 2, Y - h / 2
    u, v = (x * math.cos(a) + y * math.sin(a)) / s, (-x * math.sin(a) + y * math.cos(a)) / s / [1, .7, .55, 1, .8, 1][i]
    r = np.hypot(u + 1.2, v)
    on = (r < 5.0) & (u > -3.6 + 0.25 * np.abs(v))
    m = np.zeros(X.shape, int)
    m[on] = np.where(r[on] > 4.0, 6, np.where(v[on] < -1.2, 1, np.where(v[on] < 1.0, 2, 3)))
    m[on & (np.abs(r % 1.9 - 0.95) < 0.22) & (r < 3.9)] = 4
    return vote(m, w, h, SCALE, 0.42, edge=INK)


def blade(X, Y, m, x0, by, H, W, out, back, crack=None):
    """一瓣长鳞：根细、腰宽、尖收回来往里弯。out = 腰往外鼓多少，back = 尖往里收多少；外沿一圈金，中间一道脊，几道顺着长的纹"""
    pts = [(x0, by + 1), (x0 - out * 1.5, by - H * 0.42), (x0 - out * 0.9, by - H * 0.86), (x0 + back, by - H)]
    c, t, sd = curve(X, Y, pts, W * 1.3, W * 1.3)
    t0 = np.clip(t, 0, 1)
    hw = W * np.sin(np.pi * np.clip(t0 * 0.86 + 0.14, 0, 1)) ** 0.62 * (1 - 0.25 * t0) * np.clip((1.02 - t0) / 0.2, 0.0, 1.0) ** 0.7
    on = (np.abs(sd) < hw) & (Y < by + 0.6) & (t > 0.0) & (t < 0.995)
    ring = (np.abs(sd) < hw + 1.0) & ~on & (Y < by + 0.6) & (t > 0.0) & (m > 0)
    m[ring] = 5
    u = sd / np.maximum(hw, 0.3)                    # 负的一侧在外
    m[on] = np.where(u[on] < -0.12, 2, np.where(u[on] < 0.42, 3, 4))
    m[on & (np.abs(u + 0.2) < 0.13)] = 1             # 脊
    for k, w0 in ((0.18, 0.05), (-0.52, 0.045), (0.55, 0.05)):   # 顺着长的纹，根上密、梢上收
        m[on & (np.abs(u - k) < w0) & (t > 0.12) & (t < 0.7)] = 4 if k > 0 else 3
    m[on & (np.abs((t0 * 5.2 + 0.35 * np.abs(u)) % 1.0 - 0.5) < 0.045) & (t < 0.8)] = 4
    m[on & (u < -0.7) & (t > 0.1)] = 6
    m[on & (u < -0.86) & (t > 0.1)] = 7
    m[on & (u > 0.8)] = 7
    m[on & (t > 0.86)] = np.where(u[on & (t > 0.86)] < 0.1, 6, 7)
    if crack:
        for q in crack:
            KN.seam(X, Y, m, [(x0 + dx, by - dz) for dx, dz in q], 0.85, 5, on)


def plate(i):
    """立在她四周的一瓣长鳞：从水里长出来，尖往她那边弯，一圈瓣合起来护着她。0 正面 1 侧着 2 裂了"""
    w, h = CELLS["plate"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    cx, by = w / 2, h - 4.0
    cr = [[(-9, 20), (-4, 17), (-6, 12), (0, 8)], [(-4, 17), (2, 19)], [(-6, 12), (-10, 9)]] if i == 2 else None
    if i == 1:
        blade(X, Y, m, cx + 5.0, by, 17.0, 3.0, 3.5, 5.0)
        blade(X, Y, m, cx - 0.5, by, 28.0, 4.2, 6.0, 8.5)
    else:
        blade(X, Y, m, cx + 7.0, by, 16.0, 3.6, 2.0, 3.5)
        blade(X, Y, m, cx - 1.0, by, 28.5, 6.6, 4.0, 7.5, cr)
    pal = SCALE + TEAL
    foot(X, Y, m, cx, by + 0.4, [9.5, 7.5, 9.5][i], 540 + i, 8, 0.85)
    return vote(m, w, h, pal, 0.42, edge=INK)


RAYS = [(0.0, 1.0), (0.82, .52), (1.52, .86), (2.42, .4), (3.2, .94), (3.98, .5), (4.7, 1.0), (5.55, .44)]   # 八道芒：角度不匀、长短差一倍多


def rays(X, Y, m, cx, cy, R, r0, turn, sy=1.0, k0=0.0):
    for a, L in RAYS:
        a += turn
        dx, dy = math.cos(a), math.sin(a) * sy
        L2 = R * L
        u = (X - cx) * dx + (Y - cy) * dy
        n = math.hypot(dx, dy)
        u /= n
        v = np.abs(-(X - cx) * dy + (Y - cy) * dx) / n
        hw = r0 * np.clip(1 - u / L2, 0, 1) ** 1.25
        c = (u > k0 * L2) & (u < L2) & (v < np.maximum(hw, 0.36))
        t = np.where(v < hw * 0.35, 1, np.where(v < hw * 0.7, 2, 3))
        t = np.where((u > L2 * 0.55) & (t > 1), t + 1, t)
        m[c & ((m == 0) | (t < m))] = t[c & ((m == 0) | (t < m))]


def star(i):
    w, h = CELLS["star"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    rays(X, Y, m, w / 2, h / 2, 13.6 if i == 0 else 12.2, 2.9, -math.pi / 2 + (0.0 if i == 0 else 0.3))
    d = np.hypot(X - w / 2, Y - h / 2)
    m[d < 3.7] = 2
    m[d < 2.7] = 1
    return vote(m, w, h, STAR, 0.36, edge=(10, 48, 60))


def bloom(f):
    """星泪落地绽开：先一团白，再长短不一的光针往外射，断开，剩几点"""
    w, h = CELLS["bloom"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    cx, by = w / 2, h - 13.0
    rng = np.random.default_rng(610)
    n = 15
    for q in range(n):
        a = -math.pi * (q + rng.uniform(0.15, 0.85)) / n if q < 11 else math.pi * (q - 11 + rng.uniform(0.2, 0.8)) / 4
        L = rng.uniform(0.5, 1.0) * (27 if q < 11 else 12) * [0.5, 1.0, 1.08, 1.12][f]
        r = rng.uniform(1.1, 2.3) * [1.0, 1.0, 0.75, 0.5][f]
        k0 = [0.0, 0.12, 0.5, 0.78][f]
        dx, dy = math.cos(a), math.sin(a) * (1.0 if q < 11 else 0.45)
        u = (X - cx) * dx + (Y - by) * dy
        v = np.abs(-(X - cx) * dy + (Y - by) * dx)
        t = u / L
        hw = r * np.clip(1 - np.abs(t - (0.35 + k0 * 0.5)) / (0.66 - k0 * 0.4), 0, 1)
        c = (t > k0) & (t < 1) & (v < np.maximum(hw, 0.3))
        m[c] = np.where(v[c] < hw[c] * 0.45, 1, np.where(t[c] > 0.7, 3, 2))
    if f < 2:
        d = np.hypot((X - cx) / 1.25, (Y - by) / 0.8)
        R = [8.5, 5.0][f]
        m[d < R] = 2
        m[d < R * 0.72] = 1
    for q in range([0, 8, 12, 9][f]):
        x0, y0 = cx + rng.uniform(-24, 24), by - rng.uniform(-6, 26)
        c = np.abs(X - x0) + np.abs(Y - y0) < rng.uniform(0.9, 1.7)
        m[c & (m == 0)] = 1 + q % 3
    return vote(m, w, h, STAR, 0.36, edge=(24, 58, 66) if f < 3 else None)


def mote(i):
    w, h = CELLS["mote"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    R = [3.9, 2.9, 2.0, 1.2][i]
    for a, L in ((0.1, 1.0), (1.62, .8), (3.24, .7), (4.8, 1.0)):
        u = (X - w / 2) * math.cos(a) + (Y - h / 2) * math.sin(a)
        v = np.abs(-(X - w / 2) * math.sin(a) + (Y - h / 2) * math.cos(a))
        c = (u > 0) & (u < R * L) & (v < np.maximum(1.0 * (1 - u / (R * L)), 0.32))
        m[c] = 2
    m[np.hypot(X - w / 2, Y - h / 2) < [1.3, 1.1, 0.9, 0.75][i]] = 1
    return vote(m, w, h, STAR, 0.36, edge=None)


def foam(i, red):
    """水退下去以后地上留的沫：几条断断续续的弯沫线，不是实心的一片"""
    w, h = CELLS["foam"][2:4]
    pal = CRIM if red else TEAL
    out = np.zeros((h, w, 4), np.uint8)
    rng = np.random.default_rng(640 + i)
    cx, cy = w / 2, h / 2
    for q in range([4, 5, 3, 5, 4][i]):
        a0, r = rng.uniform(0, math.tau), rng.uniform(4, 14)
        n = int(r * rng.uniform(1.2, 2.6))
        ox, oy = rng.uniform(-5, 5), rng.uniform(-2, 2)
        for z in range(n):
            if rng.random() < 0.2:
                continue
            a = a0 + z / r
            x, y = int(cx + ox + math.cos(a) * r), int(cy + oy + math.sin(a) * r * 0.5)
            if 0 <= x < w and 0 <= y < h:
                out[y, x] = (*pal[0 if z % 5 < 2 else 1], 255)
                if z % 7 == 3 and y + 1 < h:
                    out[y + 1, x] = (*pal[2], 255)
    return out


def voice(_i):
    """声：前沿（上沿）一道亮弧，后面跟着两三道越来越细、越来越断的弧；横着能接上"""
    w, h = CELLS["voice"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    k = math.tau / w
    for q, (y0, r, cut) in enumerate(((3.1, 1.75, 9.0), (7.0, 1.05, 1.15), (10.4, 0.75, 0.55), (13.1, 0.5, 0.1))):
        yy = y0 + 0.9 * np.sin(X * k * 5 + q * 1.7) + 0.5 * np.sin(X * k * 13 + q * 2.9)
        rr = r * (0.8 + 0.3 * np.sin(X * k * 9 + q))
        on = (np.abs(Y - yy) < rr) & (np.sin(X * k * 11 + q * 2.1) + 0.6 * np.sin(X * k * 23 + q) < cut)
        d = (Y - yy) / np.maximum(rr, 0.1)
        m[on] = np.where(d[on] < 0.1, 1 + min(q, 2), 2 + min(q, 2)) if q else np.where(d[on] < -0.2, 1, np.where(d[on] < 0.5, 2, 3))
    return vote(m, w, h, TEAL, 0.4, edge=(6, 60, 72))


def vein(f):
    """海嗣连到她身上的水脉：贴着地的一道细流，粗细不匀，里头一截一截的亮往前赶"""
    w, h = CELLS["vein"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    k = math.tau / w
    y0 = h / 2 + 0.9 * np.sin(X * k * 4) + 0.5 * np.sin(X * k * 9 + 1)
    r = 1.25 + 0.55 * np.sin(X * k * 7 + 2) + 0.3 * np.sin(X * k * 11)
    d = np.abs(Y - y0)
    m[d < r] = 5
    m[d < r * 0.62] = 4
    glow = np.sin(X * k * 6 - math.pi * f) > 0.35
    m[(d < r * 0.8) & glow] = 3
    m[(d < r * 0.42) & (np.sin(X * k * 6 - math.pi * f) > 0.68)] = 1
    return vote(m, w, h, TEAL, 0.36, edge=INK)


MAKE = {
    "crest": lambda i: sea("crest", i, False), "crest_r": lambda i: sea("crest", i, True),
    "swell": lambda i: swell(i, False), "swell_r": lambda i: swell(i, True),
    "spray": lambda i: spray(i, False), "spray_r": lambda i: spray(i, True),
    "foam": lambda i: foam(i, False), "foam_r": lambda i: foam(i, True),
    "spine": spine, "thorn": thorn, "scale": scale, "plate": plate, "star": star, "bloom": bloom, "mote": mote, "voice": voice, "vein": vein,
}


def check_gd():
    if not os.path.exists(GD):
        return
    s = open(GD, encoding="utf-8").read()
    blk = s[s.index("const CELLS"):]
    blk = blk[:blk.index("\n}")]
    got = {k: [int(x) for x in v.split(",")] for k, v in re.findall(r'"(\w+)":\s*\[([\d, ]+)\]', blk)}
    if got != CELLS:
        sys.exit("ishar_canon.gd 的 CELLS 对不上：%s" % {k: (got.get(k), CELLS.get(k)) for k in set(got) | set(CELLS) if got.get(k) != CELLS.get(k)})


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
