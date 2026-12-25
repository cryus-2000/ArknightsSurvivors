#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""藤蔓两只（纠缠藤蔓 / 古老藤蔓）照原作改用的小件（docs/448 §14），烘成一张图 game/themes/sami/fx/vine/canon.png。

1 纹素 = 2 世界像素，硬边不透明。造型依据是原作骨骼贴图：身子是一截光滑粗壮的灰褐根，没有刺；梢头染色（纠缠青绿、古老酒红），藤臂末端是两根弯钩，
挂着金铃和金流苏。成对的件前一半是纠缠的颜色，后一半是古老的：
  藤臂 arm     伸长的藤臂，根在左、钩爪在右，钩后面挂一颗金铃（直刺、横抽）
  根 root      地底下钻出来的长根，光滑、偶尔岔一根须，梢头染色（纠缠、自然之怒的根路）
  根丛 burst   顶破冻土翻出来的几根粗根，三种（致幻缠绕、破土、古根合围）
  根芽 sprout  小号的三种（根涌）
  缠腿 leg     绕着队长脚边收紧的须，四格
  冻土 lump / slab / heave  崩起来的冻土块（带雪皮、草根）；古老掀飞的大块冻土；自然之怒、破土时地上整块翘起来的
  活性源石 ori / shard  黑芯橙边的源石簇；崩碎的小片
  熔岩 lava、火苗 flame、着火的树皮 bark

每件的位置写在 CELLS 里，跑完核对 vine_canon.gd 的 CELLS，对不上就报错。
用法（仓库根目录）：py -3.12 tools/sami_vine_props_gen.py [--preview 图片路径 [--only 名字,…] [--k 3]]
"""
import argparse, math, os, re, sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sami_twin_props_gen import SS, curve, grid, vote  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "themes", "sami", "fx", "vine", "canon.png")
GD = os.path.join(ROOT, "game", "themes", "sami", "mech", "vine_canon.gd")
INK = (14, 11, 13)
BARK = [(152, 134, 124), (96, 82, 78), (66, 55, 55), (40, 33, 35)]   # 受光、身、暗、背光（原作 Body_A / Hand_B 取色）
TIP = [[(120, 246, 190), (38, 160, 104), (16, 92, 60)], [(246, 130, 192), (178, 50, 116), (108, 26, 74)]]
STRIPE = (178, 186, 222)   # 古老身上那道淡紫亮纹
GOLD = [(255, 240, 200), (232, 198, 146), (178, 132, 82), (74, 50, 34)]
SOIL = [(134, 104, 80), (96, 72, 56), (64, 47, 40), (38, 28, 27)]
FROST = [(255, 255, 255), (214, 232, 244), (160, 188, 210)]
FIRE = [(255, 250, 214), (255, 208, 96), (250, 128, 38), (190, 52, 22), (96, 24, 18)]
ORI = [(255, 226, 140), (255, 158, 48), (196, 88, 22), (70, 44, 40), (32, 24, 28)]

CELLS = {
    "arm": [0, 0, 320, 40, 2],
    "root": [0, 40, 320, 28, 2],
    "burst": [0, 68, 52, 60, 6],
    "slab": [312, 68, 46, 30, 4],
    "ori": [496, 68, 30, 38, 4],
    "sprout": [312, 98, 22, 26, 6],
    "lump": [444, 106, 22, 20, 3],
    "lava": [510, 106, 14, 14, 4],
    "shard": [566, 106, 12, 12, 4],
    "leg": [176, 128, 34, 22, 8],
    "flame": [448, 128, 14, 22, 4],
    "bark": [504, 128, 14, 12, 3],
    "heave": [0, 154, 64, 38, 4],
}
SIZE = (640, 192)


def limb(X, Y, m, pts, w0, w1, tint=0.8, light=-0.35, stripe=False):
    """一根光滑的根：朝左上的一面受光，梢头 tint 以后染色。m 里 1–4 = 树皮四档，5–7 = 梢色三档，8 = 亮纹"""
    a, t, s = curve(X, Y, pts, w0, w1)
    w = w0 + (w1 - w0) * t
    v = s / np.maximum(w, 0.3)
    x0, y0 = pts[0]
    x1, y1 = pts[-1]
    if abs(x1 - x0) < abs(y1 - y0) and y1 > y0 or abs(x1 - x0) >= abs(y1 - y0) and x1 < x0:
        v = -v   # 光一直从左上来：换了走向，左右手跟着换
    tone = np.where(v < light, 1, np.where(v < 0.25, 2, np.where(v < 0.72, 3, 4)))
    ring = (np.sin(t * 46 + v * 1.4) > 0.9) & (np.abs(v) < 0.6) & (w > 2.4)
    tone = np.where(ring, np.minimum(tone + 1, 4), tone)
    if stripe:
        tone = np.where((v < light + 0.12) & (v > light - 0.32) & (t > 0.06) & (t < 0.5) & (w > 2.6), 8, tone)
    tip = np.where(v < light, 5, np.where(v < 0.4, 6, 7))
    m[a] = np.where((t > tint)[a], tip[a], tone[a])


def pal(kind):
    return BARK + TIP[kind] + [STRIPE] + GOLD


def bell(X, Y, m, x, y, r):
    """金铃：圆、左上一点亮、底下一道缝"""
    d = np.hypot(X - x, Y - y)
    on = d < r
    m[on] = np.where((np.hypot(X - x + r * 0.35, Y - y + r * 0.35) < r * 0.42)[on], 9, np.where((X - x + Y - y)[on] < r * 0.5, 10, 11))
    m[on & (np.abs(X - x) < 0.6) & (Y > y + r * 0.1)] = 12


def arm(kind):
    w, h = CELLS["arm"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    cy = 17.0
    mid = cy + 1.6 * np.sin(X * 0.03) + 0.9 * np.sin(X * 0.083 + 1.1)
    f = np.clip(X / 288, 0, 1)
    rad = 7.6 - 2.9 * f + 0.5 * np.sin(X * 0.14)
    v = (Y - mid) / rad
    on = (np.abs(v) < 1) & (X < 290)
    grain = np.sin(X * 0.24 + v * 2.2 + 2.0 * np.sin(X * 0.051)) > 0.86
    tone = np.where(v < -0.42, 1, np.where(v < 0.2, 2, np.where(v < 0.68, 3, 4)))
    tone = np.where(grain & (np.abs(v) < 0.72), np.minimum(tone + 1, 4), tone)
    if kind:
        tone = np.where((np.abs(v + 0.5) < 0.17) & (np.sin(X * 0.045) > -0.2), 8, tone)
    m[on] = tone[on]
    for x0 in (214.0, 246.0):   # 缠在臂上的布条
        c = (np.abs(X - x0 - (Y - cy) * 0.35) < 2.6) & on
        m[c] = np.where(v[c] < -0.2, 5, 6)
    e = float(cy + 1.6 * math.sin(288 * 0.03) + 0.9 * math.sin(288 * 0.083 + 1.1))
    bell(X, Y, m, 268.0, e + 12.6, 5.2)
    m[(np.abs(X - 268.0) < 0.7) & (Y > e + 4) & (Y < e + 8.4)] = 11
    limb(X, Y, m, [(284, e), (296, e + 9), (306, e + 12), (312, e + 20)], 3.7, 0.7, 0.62)   # 下钩
    limb(X, Y, m, [(284, e - 0.5), (300, e - 9), (315, e - 8), (317, e + 5)], 4.4, 0.8, 0.66)   # 上钩
    limb(X, Y, m, [(280, e - 2), (288, e - 11), (296, e - 15)], 2.2, 0.6, 0.5)
    return vote(m, w, h, pal(kind), 0.4, edge=INK)


def root(kind):
    w, h = CELLS["root"][2:4]
    X, Y = grid(w, h)
    rng = np.random.default_rng(21 + kind)
    m = np.zeros(X.shape, int)
    L = 317.0
    ph = rng.uniform(0, 6.28, 3)

    def mid(x):
        return h / 2 + 1.5 * np.sin(x * 0.035 + ph[0]) + 0.8 * np.sin(x * 0.1 + ph[1])
    x = 22.0
    s = 1
    while x < L - 40:   # 岔出来的须：短、软、往前贴着长
        f = x / L
        by = float(mid(np.array(x))) + s * 3.6 * (1 - 0.6 * f)
        ln = rng.uniform(15, 24) * (1 - 0.4 * f)
        c0, c1 = int(max(0, x - 6) * SS), int(min(w, x + ln + 8) * SS)
        limb(X[:, c0:c1], Y[:, c0:c1], m[:, c0:c1], [(x, by - s * 2), (x + ln * 0.3, by + s * 3.4), (x + ln * 0.7, by + s * 2.4), (x + ln, by + s * rng.uniform(3.5, 6.0))], 1.7, 0.5, 0.7)
        x += rng.uniform(30, 46)
        s = -s
    f = np.clip(X / L, 0, 1)
    rad = (7.4 - 5.9 * f ** 1.25) * (1 + 0.06 * np.sin(X * 0.17 + ph[2]))
    v = (Y - mid(X)) / rad
    on = (np.abs(v) < 1) & (X < L)
    tone = np.where(v < -0.42, 1, np.where(v < 0.2, 2, np.where(v < 0.68, 3, 4)))
    ring = (np.sin(X * 0.33 + v * 1.6 + 2.4 * np.sin(X * 0.04)) > 0.9) & (np.abs(v) < 0.7) & (rad > 2.6)
    tone = np.where(ring, np.minimum(tone + 1, 4), tone)
    if kind:
        tone = np.where((np.abs(v + 0.5) < 0.18) & (np.sin(X * 0.05 + 1) > -0.1) & (rad > 3), 8, tone)
    tip = np.where(v < -0.3, 5, np.where(v < 0.4, 6, 7))
    m[on] = np.where((f + 0.035 * np.sin(v * 7 + 1) + 0.02 * np.sin(X * 0.8 + v * 3) > 0.9)[on], tip[on], tone[on])   # 梢色一缕缕往上染，不齐头切开
    return vote(m, w, h, pal(kind), 0.4, edge=INK)


def soil_base(X, Y, m, cx, cy, rx, ry, rng, k0):
    """翻开的冻土口子：一圈土块，朝上的一面带雪。k0 = 土色在色表里从几号起，雪跟在后面"""
    for q in range(9):
        a = math.pi * (q + 0.5) / 9
        x, y = cx + math.cos(a) * rx * rng.uniform(0.85, 1.05), cy + math.sin(a) * ry * rng.uniform(0.8, 1.1)
        r = rng.uniform(2.8, 4.4)
        d = np.maximum(np.abs(X - x) * 0.9 + np.abs(Y - y) * 0.5, np.abs(Y - y) * 1.25)
        on = d < r
        m[on] = np.where((Y - y)[on] < -r * 0.42, k0 + 4, np.where((Y - y)[on] < r * 0.1, k0, np.where((Y - y)[on] < r * 0.45, k0 + 1, k0 + 2)))


def burst(i):
    kind, k = divmod(i, 3)
    w, h = CELLS["burst"][2:4]
    X, Y = grid(w, h)
    rng = np.random.default_rng(300 + k)
    m = np.zeros(X.shape, int)
    cx, by = w / 2, h - 9.0
    m[((X - cx) / 19.0) ** 2 + ((Y - by) / 6.4) ** 2 < 1] = 16   # 坑底
    plan = [
        [(-7, -34, -20, 3.6), (8, -38, 20, 3.4), (-1, -47, 7, 4.6), (13, -20, 20, 2.4), (-13, -19, -22, 2.4)],
        [(-3, -45, -19, 4.7), (10, -33, 4, 3.6), (5, -42, 21, 3.3), (-12, -24, -4, 2.6)],
        [(3, -46, 19, 4.8), (-9, -36, -2, 3.6), (-5, -28, -22, 3.0), (14, -21, 22, 2.4)],
    ][k]
    for x0, y1, x1, r in sorted(plan, key=lambda q: -q[3])[::-1]:
        bx = cx + x0
        ex, ey = cx + x1, by + y1
        limb(X, Y, m, [(bx, by + 2), (bx + (x0 - x1) * 0.35, by + y1 * 0.45), (bx + (x1 - x0) * 0.35, ey - 3), (ex, ey + abs(x1 - x0) * 0.22)], r, 0.55, 0.74, stripe=kind == 1)
    front = m.copy()
    soil_base(X, Y, front, cx, by, 18.5, 5.6, rng, 13)
    m = np.where(Y > by - 1.0, front, m)
    return vote(m, w, h, pal(kind) + SOIL + [FROST[1]], 0.42, edge=INK)


def sprout(i):
    kind, k = divmod(i, 3)
    w, h = CELLS["sprout"][2:4]
    X, Y = grid(w, h)
    rng = np.random.default_rng(400 + k)
    m = np.zeros(X.shape, int)
    cx, by = w / 2, h - 5.0
    m[((X - cx) / 7.6) ** 2 + ((Y - by) / 2.8) ** 2 < 1] = 16
    for x0, y1, x1, r in [[(-1, -18, 6, 2.5), (-3, -11, -7, 1.6)], [(2, -17, -6, 2.4), (3, -10, 7, 1.6)], [(-2, -15, -7, 1.9), (2, -19, 4, 2.3)]][k]:
        limb(X, Y, m, [(cx + x0, by + 1), (cx + x0 * 1.6, by + y1 * 0.6), (cx + x1, by + y1 - 1), (cx + x1 * 1.15, by + y1 * 0.72)], r, 0.5, 0.68)
    front = m.copy()
    soil_base(X, Y, front, cx, by, 7.4, 2.4, rng, 13)
    m = np.where(Y > by, front, m)
    return vote(m, w, h, pal(kind) + SOIL + [FROST[1]], 0.42, edge=INK)


def blob(X, Y, w, h, rng, n, rx, ry, cy):
    a = np.arctan2((Y - cy) / ry, (X - w / 2) / rx)
    r = np.hypot((X - w / 2) / rx, (Y - cy) / ry)
    lim = np.ones(X.shape)
    for q in range(n):   # 削几刀：冻硬的土崩开都是平面，不是圆球
        d = math.tau * q / n + rng.uniform(-0.3, 0.3)
        lim = np.minimum(lim, rng.uniform(0.74, 0.96) / np.maximum(np.cos(a - d), 0.05))
    return r < lim


def lump(i):
    w, h = CELLS["lump"][2:4]
    X, Y = grid(w, h)
    rng = np.random.default_rng(500 + i)
    m = np.zeros(X.shape, int)
    rx, ry = [(9.0, 6.8), (7.4, 6.0), (5.6, 4.6)][i]
    cy = 9.0
    s = [-1, 1, -1][i]   # 一侧耷拉出一缕草根
    a, t, sd = curve(X, Y, [(w / 2 + s * rx * 0.5, cy + ry * 0.2), (w / 2 + s * rx * 0.95, cy + ry * 0.9), (w / 2 + s * rx * 1.05, cy + ry + 2.6)], 0.8, 0.4)
    m[a] = 6
    on = blob(X, Y, w, h, rng, 7, rx, ry, cy)
    v = (X - w / 2) / rx * 0.5 + (Y - cy) / ry
    m[on] = np.where(v[on] < 0.05, 1, np.where(v[on] < 0.5, 2, 3))
    m[on & (np.sin(X * 1.1 + Y * 1.7) > 0.93)] = 4
    m[on & ((Y - cy) < -ry * 0.42 + np.sin(X * 0.9) * 0.6)] = 5
    return vote(m, w, h, SOIL + [FROST[0], BARK[1]], 0.42, edge=INK)


def heave(i):
    """整块掀起来的冻土：两三块厚板子互相顶着翘起来，面上还盖着雪，断口露着一层层的土。边角是钝的，不许立成一根根尖的（12-26 用户：尖刺用得太多）"""
    w, h = CELLS["heave"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    cx, by = w / 2, h - 6.0
    plan = [[(12, 0, 15, 15.0, 0.5), (-10, 1, 16, 14.0, -0.44), (3, 4, 10, 8.0, 0.08)],
            [(-13, 1, 13, 12.0, -0.3), (8, 0, 18, 16.0, 0.56), (-4, 4, 9, 7.0, -0.1)],
            [(14, 1, 12, 12.0, 0.62), (-7, 0, 19, 15.5, -0.38), (9, 5, 8, 6.5, 0.1)],
            [(-13, 0, 13, 14.0, -0.6), (7, 1, 16, 13.0, 0.3), (-3, 4, 9, 7.0, 0.05)]][i]
    core = ((X - cx) / 23.0) ** 2 + ((Y - by - 1) / 15.0) ** 2                        # 板子底下拱起来的一堆土：中间不是空的
    m[core < 1] = 3
    m[(core < 1) & (np.sin(X * 0.8 + 1.7 * np.sin(Y * 0.5 + i)) > 0.45)] = 4
    for q, (x, y, hw, th, a) in enumerate(plan):                 # a = 翘多少（负的左头高）
        c, s = math.cos(a), math.sin(a)
        ox, oy = cx + x, by + y - abs(s) * hw * 0.75 - th * 0.35
        u = (X - ox) * c + (Y - oy) * s
        v = -(X - ox) * s + (Y - oy) * c
        lim = hw - 1.3 * np.abs(np.sin(v * 0.8 + q * 2 + i))
        r = np.maximum(np.abs(u) - lim + 2.4, 0) ** 2 + np.maximum(np.abs(v) - th / 2 + 2.0, 0) ** 2   # 角磨圆了
        on = (r < 5.0) & (np.abs(u) < lim + 0.4) & (np.abs(v) < th / 2 + 0.6 * np.sin(u * 0.7 + i))
        z = v / (th / 2)
        m[on] = np.where(z[on] < -0.05, 1, np.where(z[on] < 0.5, 2, 3))
        m[on & (np.abs(z - 0.32 - 0.12 * np.sin(u * 0.5 + q)) < 0.09)] = 4
        m[on & (z < -0.3 + 0.13 * np.sin(u * 0.8 + q + i))] = 5
        m[on & (z < -0.66 + 0.1 * np.sin(u * 0.5 + i)) & (z > -0.86)] = 6
    rng = np.random.default_rng(640 + i)
    for q in range(9):                                           # 脚下崩碎的土块
        x, r = cx + (q / 8 * 2 - 1) * 25 + rng.uniform(-2, 2), rng.uniform(1.8, 3.6)
        y = by + 1 + rng.uniform(-1, 2.0)
        e = np.hypot((X - x) / r, (Y - y) / (r * 0.75))
        on = e < 1
        m[on] = np.where((Y - y)[on] < -0.25 * r, 5 if q % 3 == 0 else 1, 3)
    m[Y > h - 1.5] = 0
    return vote(m, w, h, SOIL + [FROST[0], FROST[1], BARK[1]], 0.42, edge=INK)


def slab(i):
    w, h = CELLS["slab"][2:4]
    X, Y = grid(w, h)
    rng = np.random.default_rng(600 + i)
    m = np.zeros(X.shape, int)
    tilt = [0.32, -0.3, 0.16, -0.18][i]
    x, y = X - w / 2, Y - h / 2 + 1
    v = y + x * tilt
    half = [18.0, 17.0, 19.5, 14.5][i]
    lim = half - 2.6 * np.abs(np.sin(Y * 0.55 + i)) - np.where(v > 0, v * 0.6, 0)
    on = (np.abs(x) < lim) & (v > -6.0) & (v < 7.6 + 1.6 * np.sin(X * 0.6 + i * 2))
    m[on] = np.where(v[on] < -0.4, 1, np.where(v[on] < 4.2, 2, 3))
    m[on & (np.abs(np.sin(x * 0.42 + i) * 3 + 1.6 - v) < 0.55)] = 4
    m[on & (v < -2.6 + 0.7 * np.sin(X * 0.8 + i))] = 5
    m[on & (v < -3.8 + 0.5 * np.sin(X * 0.5 + i)) & (v > -4.9)] = 6
    for q in range(7):   # 断口底下一缕缕细草根，长短不齐
        x0 = w / 2 + (q - 3 + rng.uniform(-0.3, 0.3)) * half * 0.27
        y0 = h / 2 + 5 - (x0 - w / 2) * tilt
        ln = rng.uniform(1.5, 4.5)
        a, t, sd = curve(X, Y, [(x0, y0), (x0 + rng.uniform(-1, 1), y0 + ln * 0.5), (x0 + rng.uniform(-2, 2), y0 + ln)], 0.6, 0.4)
        m[a & (m == 0)] = 7
    return vote(m, w, h, SOIL + [FROST[0], FROST[1], BARK[1]], 0.42, edge=INK)


def crystal(X, Y, m, x, y, a, L, r):
    """一根源石晶柱：六棱，黑身、橙边、尖头发亮"""
    d = (math.sin(a), -math.cos(a))
    u = (X - x) * d[0] + (Y - y) * d[1]
    v = (X - x) * -d[1] + (Y - y) * d[0]
    hw = np.where(u < L * 0.72, r * (0.82 + 0.18 * u / L), r * np.maximum(0, (L - u) / (L * 0.28)))
    on = (u > 0) & (u < L) & (np.abs(v) < hw)
    q = v / np.maximum(hw, 0.2)
    m[on] = np.where(u[on] > L * 0.88, 1, np.where(q[on] < -0.62, 2, np.where(q[on] < 0.0, 4, np.where(q[on] < 0.74, 5, 3))))
    m[on & (np.abs(q - 0.02) < 0.2) & (u > L * 0.45)] = 2


def ori(i):
    w, h = CELLS["ori"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    cx, by = w / 2, h - 5
    for x, a, L, r in [
        [(-5, -.5, 17, 3.2), (6, .55, 15, 3.0), (1, .05, 29, 4.6), (-9, -.95, 10, 2.2), (10, .95, 9, 2.2)],
        [(4, .32, 25, 4.2), (-3, -.24, 20, 3.8), (-8, -.8, 11, 2.4), (9, .9, 11, 2.4)],
        [(-3, -.3, 26, 4.3), (4, .26, 18, 3.6), (9, .8, 11, 2.4)],
        [(0, .1, 17, 3.4), (-5, -.6, 12, 2.6), (6, .6, 12, 2.6)]][i]:
        crystal(X, Y, m, cx + x, by, a, L, r)
    m[((X - cx) / 11.5) ** 2 + ((Y - by - 0.6) / 2.6) ** 2 < 1] = 5
    m[(((X - cx) / 11.5) ** 2 + ((Y - by - 0.6) / 2.6) ** 2 < 1) & (np.sin(X * 1.3 + i) > 0.55)] = 3
    return vote(m, w, h, ORI, 0.4, edge=INK)


def shard(i):
    w, h = CELLS["shard"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    a = [0.5, 1.9, -0.7, 2.7][i]
    L = [10.0, 8.6, 9.4, 7.6][i]
    crystal(X, Y, m, w / 2 - math.sin(a) * L / 2, h / 2 + math.cos(a) * L / 2, a, L, 2.4)
    return vote(m, w, h, ORI, 0.4, edge=INK)


def leg(i):
    """缠腿：一圈圈收紧的须，近的半圈压在前面（远的半圈由 vine_canon 画在队长后面，这里只出前半圈）"""
    kind, k = divmod(i, 4)
    w, h = CELLS["leg"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    cx = w / 2
    r = [14.5, 12.6, 11.2, 11.8][k]
    for q, (y, rr) in enumerate(((17.0, 1.0), (12.2, 0.88), (7.6, 0.74))):
        if q > k and k < 2:
            continue
        x0 = r * rr
        limb(X, Y, m, [(cx - x0, y - 3.4), (cx - x0 * 0.7, y + 4.2), (cx + x0 * 0.7, y + 4.2), (cx + x0, y - 3.8)], 1.9 - q * 0.25, 1.1, 0.78 if q % 2 == 0 else 1.1)
    if k >= 1:
        limb(X, Y, m, [(cx + r, 16), (cx + r * 0.2, 9), (cx - r * 0.5, 7), (cx - r * 0.35, 2.6)], 1.4, 0.45, 0.62)
    return vote(m, w, h, pal(kind), 0.4, edge=INK)


def lava(i):
    w, h = CELLS["lava"][2:4]
    X, Y = grid(w, h)
    x, y = X - w / 2, Y - h / 2
    a = np.arctan2(y, x)
    r = np.hypot(x, y)
    lim = 5.0 + 0.55 * np.sin(a * 3 + i * 1.6) + 0.35 * np.sin(a * 5 - i * 2.1)
    m = np.zeros(X.shape, int)
    on = r < lim
    c = np.hypot(x + 0.8, y + 0.9)
    m[on] = np.where(c[on] < 1.7, 1, np.where(c[on] < 3.0, 2, np.where(c[on] < 4.5, 3, 4)))
    m[on & (np.sin(a * 2.0 + i * 1.9) > 0.8) & (r > 3.0)] = 5   # 结了壳的几块
    return vote(m, w, h, FIRE, 0.42, edge=(44, 10, 8))


def flame(i):
    w, h = CELLS["flame"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    cx, by = w / 2, h - 2.0
    s = [-1, 0.6, 1, -0.4][i]
    tall = [17, 14, 18, 15][i]
    for scale, tone in ((1.0, 4), (0.8, 3), (0.56, 2), (0.3, 1)):
        u = (by - Y) / (tall * scale)
        c = cx + s * 2.2 * u * u + 0.8 * np.sin(u * 5 + i)
        hw = 4.8 * scale * np.sqrt(np.maximum(0, u + 0.06)) * np.maximum(0, 1 - u) ** 0.7 * 1.9
        m[(u > -0.05) & (u < 1) & (np.abs(X - c) < hw)] = tone
    return vote(m, w, h, FIRE, 0.4, edge=(70, 16, 12))


def bark(i):
    w, h = CELLS["bark"][2:4]
    X, Y = grid(w, h)
    x, y = X - w / 2, Y - h / 2
    a = [0.4, -0.5, 1.2][i]
    u, v = x * math.cos(a) + y * math.sin(a), -x * math.sin(a) + y * math.cos(a)
    m = np.zeros(X.shape, int)
    on = (np.abs(u) < 5.0) & (np.abs(v - 0.04 * u * u) < 2.0)
    m[on] = np.where(v[on] < -0.3, 1, 2)
    m[on & (u > 1.6)] = 3
    m[on & (u > 3.2)] = 4
    return vote(m, w, h, [BARK[1], BARK[3], FIRE[2], FIRE[1]], 0.4, edge=INK)


MAKE = {"arm": arm, "root": root, "burst": burst, "slab": slab, "ori": ori, "sprout": sprout, "lump": lump, "lava": lava, "shard": shard, "leg": leg, "flame": flame, "bark": bark, "heave": heave}


def check_gd():
    if not os.path.exists(GD):
        return
    s = open(GD, encoding="utf-8").read()
    blk = s[s.index("const CELLS"):]
    blk = blk[:blk.index("\n}")]
    got = {k: [int(x) for x in v.split(",")] for k, v in re.findall(r'"(\w+)":\s*\[([\d, ]+)\]', blk)}
    if got != CELLS:
        sys.exit("vine_canon.gd 的 CELLS 对不上：%s" % {k: (got.get(k), CELLS.get(k)) for k in set(got) | set(CELLS) if got.get(k) != CELLS.get(k)})


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--preview")
    ap.add_argument("--only")
    ap.add_argument("--k", type=int, default=3)
    a = ap.parse_args()
    sheet = np.zeros((SIZE[1], SIZE[0], 4), np.uint8)
    for n, (x, y, w, h, c) in CELLS.items():
        if a.only and n not in a.only.split(","):
            continue
        for i in range(c):
            sheet[y:y + h, x + i * w:x + (i + 1) * w] = MAKE[n](i)
    im = Image.fromarray(sheet, "RGBA")
    if a.preview:
        bg = Image.new("RGBA", im.size, (150, 172, 198, 255))
        bg.alpha_composite(im)
        bg = bg.crop(im.getbbox())
        bg.resize((bg.width * a.k, bg.height * a.k), Image.NEAREST).convert("RGB").save(a.preview)
        return
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    im.save(OUT)
    check_gd()
    print(OUT, im.size, "不透明 %.0f%%" % (100 * (sheet[..., 3] > 0).mean()))


if __name__ == "__main__":
    main()
