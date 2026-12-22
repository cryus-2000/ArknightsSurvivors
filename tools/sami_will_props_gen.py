#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""「萨米的意志」照原作改用的小件（docs/448 §11，旋钮 boss/will_canon），烘成一张图 game/themes/sami/fx/will/canon.png。

1 纹素 = 2 世界像素，硬边不透明。造型依据：原作实机录像（build/ark_ref/will/，来源见那里的 来源.txt）和原始骨骼 enemy_2054_smdeer：
  冰凌 spear_*    近黑的钝根、灰青的碎面、发亮的尖，斜着砸下来，大小不一；插在雪里的 stake 是同一根
  命中 hit        一记白的硬爆，溅出冰碴 chip、雪块 lump，留一团灰蓝的雾 mist
  藤 vine / tip   自然涌动的冰冻枝条：银灰、挂霜、带深描边。一节一节照 16 个方向拼，每节都落在像素格上；twig 是节上岔出去的小枝
  枝 sprout       本体脚下、圈里窜出来的枝条（四格长高）
  缠 coil / ring  缠在人腿上的藤（带雪带小冰晶）和缠住那一下的冰环
  眼 eye / flare  本体蓝冰里并排的两颗白四芒星；亮起来那一下两颗之间拉一道光
  风 wind / gust  绕着本体的寒风；吹出去的那一阵一阵（寒息）
  浪 wave         枝条在雪底下往前拱、掀起来的一段雪浪（雪浪）：浪唇、背光的浪面、脚下翻着的雪块；wave_e 是收下去的那一头
  崩 slide_*      一整股冲下来的雪（雪崩）：打头的浪 head、身后顺流的雪 body（上下能接）、散开的尾 tail
  倒 felled       银凇倒下来（崩落）：树身绕着根转，从直立到倒向正南九格，往左倒 = 左右翻
  光 gaze         从那双眼睛落下来的冷光（能上下接）
  冰藤 root       砸断的粗藤，断口露着蓝冰芯

每件的位置写在 CELLS 里，跑完核对 will_canon.gd 的 CELLS，对不上就报错。
用法（仓库根目录）：py -3.12 tools/sami_will_props_gen.py [--preview 图片路径]
"""
import argparse, math, os, re, sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sami_twin_props_gen import SS, curve, grid, vote  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "themes", "sami", "fx", "will", "canon.png")
GD = os.path.join(ROOT, "game", "themes", "sami", "mech", "will_canon.gd")
INK = (14, 20, 30)
SNOW = [(252, 254, 255), (208, 219, 240), (150, 168, 208)]
SNOW_INK = (52, 64, 98)
BARK = [(214, 226, 238), (150, 166, 188), (96, 110, 136), (54, 64, 88)]   # 霜、亮、身、背光
ICE = [(16, 28, 34), (30, 52, 60), (56, 92, 102), (98, 146, 158), (160, 208, 218), (222, 246, 250), (255, 255, 255)]
CRYS = [(24, 44, 104), (40, 92, 176), (84, 158, 230), (178, 220, 250), (255, 255, 255)]

# 名字: [左, 上, 格宽, 格高, 格数]；一行横排
CELLS = {
    "spear_l": [0, 0, 38, 78, 3],
    "spear_m": [114, 0, 30, 58, 3],
    "spear_s": [204, 0, 22, 40, 3],
    "chip": [270, 0, 10, 10, 8],
    "lump": [270, 10, 16, 12, 8],
    "eye": [398, 0, 35, 41, 4],
    "flare": [538, 0, 76, 7, 2],
    "stake": [0, 78, 44, 56, 6],
    "hit": [264, 78, 66, 52, 4],
    "vine_o": [0, 134, 24, 24, 32],
    "vine_b": [0, 158, 24, 24, 32],
    "twig": [0, 336, 32, 32, 16],
    "tip_o": [0, 182, 28, 28, 16],
    "tip_b": [0, 210, 28, 28, 16],
    "crys": [448, 182, 38, 34, 4],
    "root": [600, 182, 56, 50, 2],
    "sprout": [0, 238, 36, 58, 14],
    "mist": [504, 238, 40, 38, 6],
    "coil": [0, 296, 52, 40, 4],
    "coil_b": [208, 296, 52, 40, 1],
    "ring": [260, 296, 62, 32, 4],
    "gaze": [508, 296, 120, 32, 1],
    "coil_w": [628, 296, 52, 40, 1],
    "wind": [0, 368, 136, 40, 5],
    "wave": [0, 408, 60, 42, 12],
    "wave_e": [0, 450, 44, 42, 6],
    "felled": [264, 450, 46, 46, 9],
    "slide_head": [0, 496, 100, 60, 4],
    "slide_body": [400, 496, 100, 64, 2],
    "slide_tail": [600, 496, 100, 64, 1],
    "gust": [0, 560, 64, 64, 10],
}
SIZE = (768, 624)
# 藤一节一节拼：16 个方向，每节的位移是整数格，接口才严丝合缝（will_canon.gd 的 STEP 同一张表）
STEP = [(11, 0), (10, 4), (8, 8), (4, 10), (0, 11), (-4, 10), (-8, 8), (-10, 4), (-11, 0), (-10, -4), (-8, -8), (-4, -10), (0, -11), (4, -10), (8, -8), (10, -4)]


def poly_noise(rng, n, lo, hi):
    return rng.uniform(lo, hi, n)


def spear_mat(X, Y, root, ang, L, R, seed, bury=1.0):
    """一根冰凌：root 钝根中心，ang 从竖直往右偏多少（弧度），L 长，R 最粗处半宽；返回 0 空 / 1–7 由暗到亮。bury < 1 = 尖埋进雪里，只露前面这一截"""
    rng = np.random.default_rng(seed)
    dx, dy = math.sin(ang), math.cos(ang)
    U = ((X - root[0]) * dx + (Y - root[1]) * dy) / L
    V = (X - root[0]) * dy - (Y - root[1]) * dx          # 正 = 右边（背光）
    # 外形：钝头 → 最粗 → 一路收尖；两边各自有几处缺口，不对称
    ks = np.linspace(0, 1, 9)
    jl = rng.uniform(-0.10, 0.08, 9)
    jr = rng.uniform(-0.10, 0.08, 9)
    jl[0] = jr[0] = 0
    jl[-2:] = jr[-2:] = 0
    base = np.where(U < 0.10, np.sqrt(np.clip(1 - ((0.10 - U) / 0.125) ** 2, 0, 1)), np.where(U < 0.26, 1.0, np.clip(1 - (U - 0.26) / 0.74, 0, 1) ** 0.86))
    hl = R * np.clip(base + np.interp(U, ks, jl) * (base > 0.12), 0, None)
    hr = R * np.clip(base + np.interp(U, ks, jr) * (base > 0.12), 0, None)
    inside = (U > -0.03) & (U < min(1.0, bury)) & (V > -hl) & (V < hr)
    vn = np.where(V < 0, V / np.maximum(hl, 1e-3), V / np.maximum(hr, 1e-3))
    # 碎面：顺着身子分几段，段界斜着切；每段再从一条竖棱分左右
    nb = 7
    cut = np.sort(np.concatenate([[0, 1.01], (np.arange(1, nb) + rng.uniform(-0.28, 0.28, nb - 1)) / nb]))
    sl = rng.uniform(-0.07, 0.07, nb)
    m = np.zeros(X.shape, int)
    for b in range(nb):
        lo = cut[b] + (sl[b] * vn if b else -0.2)
        hi = cut[b + 1] + (sl[(b + 1) % nb] * vn if b + 1 < nb else 0.2)
        in_b = inside & (U >= lo) & (U < hi)
        c = rng.uniform(-0.35, 0.35)
        uc = (cut[b] + cut[b + 1]) / 2
        tone = 0.2 + 4.9 * uc ** 0.95
        for side, bias in ((vn < c, 0.85), (vn >= c, -0.75)):
            k = tone + bias + rng.uniform(-0.75, 0.75)
            m[in_b & side] = int(np.clip(round(k), 0, 6)) + 1
    m[inside & (U > 0.86)] = 7
    m[inside & (vn < -0.52) & (U > 0.34) & (U < 0.95)] = np.minimum(m[inside & (vn < -0.52) & (U > 0.34) & (U < 0.95)] + 2, 7)   # 左边一道受光的亮棱
    m[inside & (U < 0.07)] = 1
    return m


def spear_geo(kind, i):
    """一根冰凌在格子里：钝根位置、斜角、长、半宽"""
    w, h = CELLS["spear_" + kind][2:4]
    L = {"l": 72.0, "m": 53.0, "s": 35.5}[kind] - [0, 3, 1.5][i]
    R = {"l": 7.6, "m": 5.6, "s": 3.9}[kind] * [1.0, 0.88, 1.08][i]
    a = math.radians([17.0, 13.0, 21.0][i])
    return (w - L * math.sin(a)) / 2 + 0.3, (h - L * math.cos(a)) / 2 + 0.6, a, L, R


def spear(kind, i):
    w, h = CELLS["spear_" + kind][2:4]
    X, Y = grid(w, h)
    x0, y0, a, L, R = spear_geo(kind, i)
    m = spear_mat(X, Y, (x0, y0), a, L, R, 700 + 31 * i + {"l": 0, "m": 7, "s": 19}[kind])
    return vote(m, w, h, ICE, 0.42, edge=INK, weight=[1, 1, 1, 1, 1, 1.1, 1.2])


def rim(im):
    """往外胖一圈的白剪影：垫在底下上色就是描边"""
    al = np.pad(im[:, :, 3] > 0, 1)
    g = al[1:-1, 1:-1] | al[:-2, 1:-1] | al[2:, 1:-1] | al[1:-1, :-2] | al[1:-1, 2:]
    return np.where(g[:, :, None], np.array([255, 255, 255, 255], np.uint8), 0).astype(np.uint8)


def snow_foot(m, X, Y, cx, gy, half, seed, a=8):
    """入地处的一堆雪：几个圆瓣拼的，左上受光；材质从 a 起三档（受光 / 中 / 背光）"""
    rng = np.random.default_rng(seed)
    n = max(3, int(half / 2.6))
    for k in range(n):
        u = (k + 0.5) / n * 2 - 1
        r = (1.0 - 0.45 * abs(u)) * half * 0.42 * rng.uniform(0.62, 1.32) + 0.9
        x, y = cx + u * half * rng.uniform(0.7, 0.95), gy - r * rng.uniform(0.15, 0.6)
        d = np.hypot(X - x, (Y - y) * 1.25)
        q = d < r
        m[q] = a + 1
        m[q & ((X - x) * 0.6 + (Y - y) > r * 0.28)] = a + 2
        m[q & ((X - x) * 0.7 + (Y - y) < -r * 0.12)] = a
    m[Y > gy + 0.2 + 2.0 * np.sqrt(np.clip(1 - ((X - cx) / (half * 1.02)) ** 2, 0, 1)) - 0.5 * np.abs(np.sin(X * 0.9 + seed))] = 0     # 前沿是弧的、毛的，不是一道平杠


def stake(i):
    """插在雪里的冰凌：和天上砸下来的朝同一边斜，歪多歪少、粗细长短各不一样，尖已经埋进去"""
    w, h = CELLS["stake"][2:4]
    X, Y = grid(w, h)
    ang = math.radians([15, 8, 24, 4, 19, 11][i])
    L = [58, 50, 46, 62, 44, 40][i]
    R = [6.6, 5.6, 6.0, 5.4, 6.4, 4.6][i]
    bury = [0.80, 0.80, 0.82, 0.78, 0.80, 0.82][i]
    gy = h - 6.0
    bx = w / 2
    root = (bx - L * bury * math.sin(ang), gy - L * bury * math.cos(ang))
    m = spear_mat(X, Y, root, ang, L, R, 911 + 17 * i, bury)
    snow_foot(m, X, Y, bx, gy + 1.4, [9.5, 8.5, 9, 8.5, 9, 7.5][i], 40 + i)
    return vote(m, w, h, ICE + SNOW, 0.42, edge=INK, weight=[1] * 5 + [1.1, 1.2, 1, 1, 1])


def hit(f):
    """砸中那一下：白的硬爆，尖刺长短不一、往上的更长；四格 = 白爆、撑开、碎开、散"""
    w, h = CELLS["hit"][2:4]
    X, Y = grid(w, h)
    cx, cy = w / 2, h * 0.66
    rng = np.random.default_rng(77)
    A = np.arctan2(Y - cy, X - cx)
    D = np.hypot(X - cx, (Y - cy) * 1.15)
    grow = [0.66, 1.0, 1.06, 1.12][f]
    v = np.full(X.shape, -9.0)
    n = 17
    for k in range(n):
        a = math.tau * (k + rng.uniform(-0.3, 0.3)) / n - math.pi / 2
        up = 0.5 - 0.5 * math.sin(a)
        ln = (13.0 + 14.0 * rng.random() ** 1.3) * (0.66 + 0.52 * up) * grow
        wd = rng.uniform(1.5, 2.9) * [1.0, 1.0, 0.8, 0.55][f]
        x, y = (X - cx) * math.cos(a) + (Y - cy) * 1.15 * math.sin(a), -(X - cx) * math.sin(a) + (Y - cy) * 1.15 * math.cos(a)
        r0 = [0.0, 0.0, 0.46, 0.68][f] * ln                    # 后两格：刺和中间断开，往外飞
        u = (x - r0) / max(ln - r0, 1e-3)
        sp = (wd * np.where(u < 0.25, np.clip(u / 0.25, 0, 1) if f >= 2 else 1.0, np.clip((1 - u) / 0.75, 0, 1)) - np.abs(y)) / 2.4
        v = np.maximum(v, np.where((u > 0) & (u < 1), sp, -9.0))
    if f < 2:
        v = np.maximum(v, (1 - D / ([7.0, 9.5][f] * (1 + 0.14 * np.sin(A * 5 + f)))) * 2.0)
    m = np.zeros(X.shape, int)
    m[v > 0.0] = 3
    m[v > 0.22] = 2
    m[v > [0.36, 0.42, 0.55, 0.7][f]] = 1
    return vote(m, w, h, [(255, 255, 255), (196, 238, 248), (104, 186, 214)], 0.36, edge=(38, 74, 100) if f < 3 else None, weight=[1.3, 1, 0.9])


def chip(i):
    w, h = CELLS["chip"][2:4]
    X, Y = grid(w, h)
    rng = np.random.default_rng(300 + i)
    a0 = rng.uniform(0, math.tau)
    P = [(w / 2 + r * math.cos(a0 + t), h / 2 + r * math.sin(a0 + t)) for t, r in [(0, rng.uniform(2.8, 3.8)), (rng.uniform(1.7, 2.3), rng.uniform(1.2, 2.2)), (rng.uniform(3.6, 4.4), rng.uniform(1.6, 3.4))]]
    s = [(P[k][0] - X) * (P[(k + 1) % 3][1] - Y) - (P[(k + 1) % 3][0] - X) * (P[k][1] - Y) for k in range(3)]
    ins = np.all([q >= 0 for q in s], 0) | np.all([q <= 0 for q in s], 0)
    m = np.zeros(X.shape, int)
    m[ins] = 2
    m[ins & ((X - w / 2) + (Y - h / 2) * 1.2 < 0)] = 1
    return vote(m, w, h, [(240, 252, 255), (126, 204, 226)], 0.36, edge=(40, 86, 112))


def lump(i):
    w, h = CELLS["lump"][2:4]
    X, Y = grid(w, h)
    rng = np.random.default_rng(520 + i)
    m = np.zeros(X.shape, int)
    k = [2, 3, 2, 3, 4, 2, 3, 1][i]
    sz = [1.0, 0.95, 0.7, 0.8, 1.0, 0.85, 0.7, 0.75][i]
    for q in range(k):
        x, y, r = w / 2 + (q - (k - 1) / 2) * 2.5 * sz + rng.uniform(-0.5, 0.5), h / 2 + rng.uniform(-1.1, 1.1) * sz, rng.uniform(1.9, 2.9) * sz + 0.35
        d = np.hypot(X - x, Y - y)
        m[(d < r)] = 1
    lo = (Y - h / 2) + 0.35 * (X - w / 2) > 1.1 * sz
    m[(m > 0) & lo] = 2
    return vote(m, w, h, SNOW[:2], 0.42, edge=SNOW_INK)


def eye(f):
    """四芒星：竖的长、横的短；四格 = 暗、平时、亮、闪"""
    w, h = CELLS["eye"][2:4]
    X, Y = grid(w, h)
    ax, ay = [(6.5, 9.5), (9.0, 14.0), (13.0, 17.5), (17.0, 20.0)][f]
    x, y = np.abs(X - w / 2), np.abs(Y - h / 2)
    v = np.sqrt(x / ax) + np.sqrt(y / ay)
    c = np.hypot(x, y)
    m = np.zeros(X.shape, int)
    m[(v < 1.0) | (c < [1.4, 2.0, 2.9, 4.4][f])] = 3
    m[(v < 0.90) | (c < [1.0, 1.5, 2.2, 3.5][f])] = 2
    m[(v < 0.78) | (c < [0.6, 1.0, 1.6, 2.7][f])] = 1
    return vote(m, w, h, [(255, 255, 255), (204, 240, 255), (112, 186, 244)], 0.36, edge=None)


def flare(f):
    """两颗星之间拉开的一道光：中间一条白、两头尖"""
    w, h = CELLS["flare"][2:4]
    X, Y = grid(w, h)
    u = np.abs(X - w / 2) / [30.0, 37.0][f]
    m = np.zeros(X.shape, int)
    m[np.abs(Y - h / 2) < [1.4, 2.6][f] * np.clip(1 - u, 0, 1) ** 0.7] = 2
    m[np.abs(Y - h / 2) < [0.75, 1.5][f] * np.clip(1 - u * 1.25, 0, 1) ** 0.6] = 1
    return vote(m, w, h, [(255, 255, 255), (156, 214, 250)], 0.36, edge=None)


# ---- 藤
def bark(m, inside, side, t, x_up, a=1, grain=0.0):
    """一截枝条上色：朝左上的一面亮、挂霜，另一面暗；顺着身子有一两道暗纹。side = 离中线多少（−1 受光 … 1 背光）"""
    m[inside] = a + 2
    m[inside & (side < -0.08)] = a + 1
    m[inside & (side < -0.55) & x_up] = a
    m[inside & (side > 0.42)] = a + 3
    if grain:
        m[inside & (np.abs(side - 0.12 - 0.16 * np.sin(t * grain)) < 0.11)] = a + 3


LIGHT = (-0.55, -0.84)


def seg_mat(X, Y, p, q, r0, r1, wob, knot=0.0):
    """p → q 的一节，两头圆；返回 (在不在里面, 侧向 −1…1 朝光为负, 走到哪)。wob = 中间往旁边拱多少，knot = 中间鼓多少（两头归零，接口对得上）"""
    dx, dy = q[0] - p[0], q[1] - p[1]
    ln = math.hypot(dx, dy)
    ux, uy = dx / ln, dy / ln
    nx, ny = -uy, ux
    if nx * LIGHT[0] + ny * LIGHT[1] > 0:      # 法线一律背光
        nx, ny = -nx, -ny
    t = np.clip(((X - p[0]) * ux + (Y - p[1]) * uy) / ln, 0, 1)
    off = wob * np.sin(math.pi * t)
    s = (X - p[0] - ux * ln * t) * nx + (Y - p[1] - uy * ln * t) * ny - off
    al = (X - p[0]) * ux + (Y - p[1]) * uy - ln * t
    r = r0 + (r1 - r0) * t + knot * np.sin(math.pi * t) ** 2
    return np.hypot(s, al) < r, s / r, t


VR = (3.1, 1.9)       # 粗藤、细藤的半径（美术格）


def vine(i, outline):
    """一节藤：每种粗细两张样子（0 = 鼓出一个节疤，1 = 往另一边拱、收细），八个方向（反方向同一张）。vine_o 是底下的描边"""
    w, h = CELLS["vine_o"][2:4]
    X, Y = grid(w, h)
    th, d, var = i // 16, (i % 16) % 8, (i % 16) // 8
    sx, sy = STEP[d]
    c = (w // 2, h // 2)
    p = (c[0] - sx // 2 + 0.5, c[1] - sy // 2 + 0.5)
    q = (p[0] + sx, p[1] + sy)
    wob = (0.9 if var == 0 else -1.3) * (1.0 if th == 0 else 0.8)
    knot = (1.0 if var == 0 else -0.7) * (1.0 if th == 0 else 0.7)
    if outline:
        a, _, _ = seg_mat(X, Y, p, q, VR[th] + 1.25, VR[th] + 1.25, wob, knot)
        return vote(np.where(a, 1, 0), w, h, [INK], 0.45, edge=None)
    a, s, t = seg_mat(X, Y, p, q, VR[th], VR[th], wob, knot)
    m = np.zeros(X.shape, int)
    m[a] = 3
    m[a & (s < 0.0)] = 2
    m[a & (s > 0.46)] = 4
    m[a & (np.abs(s - 0.18 - 0.2 * np.sin(t * 7 + var)) < (0.13 if th == 0 else 0.0))] = 4      # 顺着身子的一道裂
    if var == 0:                                                          # 节疤：横着一道深纹，迎光那边一点亮
        m[a & (np.abs(t - 0.5 - 0.10 * s) < 0.06) & (s > -0.35)] = 4
    m[a & (s < -0.30 - 0.32 * np.sin(t * 5.2 + 1.7 * var + th))] = 1       # 霜：一块宽一块窄
    if var == 1 and abs(sx) >= 8:                                         # 横着的节上头压一条雪
        m[a & (s < -0.30) & (np.abs(t - 0.5) < 0.30)] = 5
    return vote(m, w, h, BARK + [SNOW[0]], 0.45, edge=None, weight=[1.25, 1, 1, 1, 1.3])


def tip(i, outline):
    """梢：从中心往 16 个方向伸出去，越来越细、末了打个弯"""
    w, h = CELLS["tip_o"][2:4]
    X, Y = grid(w, h)
    sx, sy = STEP[i]
    ln = math.hypot(sx, sy)
    ux, uy = sx / ln, sy / ln
    c = (w // 2 + 0.5, h // 2 + 0.5)
    bend = 3.4 if i % 2 == 0 else -3.4
    pts = [c, (c[0] + ux * 5, c[1] + uy * 5), (c[0] + ux * 9.5 - uy * bend * 0.2, c[1] + uy * 9.5 + ux * bend * 0.2), (c[0] + ux * 10.5 - uy * bend, c[1] + uy * 10.5 + ux * bend)]
    e = 1.25 if outline else 0.0
    a, t, s = curve(X, Y, pts, VR[1] + e, 0.35 + e)
    if outline:
        return vote(np.where(a, 1, 0), w, h, [INK], 0.45, edge=None)
    nx, ny = -uy, ux
    s = s / (VR[1] * (1 - 0.8 * t)) * (1 if nx * LIGHT[0] + ny * LIGHT[1] < 0 else -1)
    m = np.zeros(X.shape, int)
    bark(m, a, s, t, True)
    m[a & (t > 0.62)] = 5
    m[a & (t > 0.62) & (s < 0.1)] = 6
    return vote(m, w, h, BARK + [CRYS[2], CRYS[3]], 0.42, edge=None, weight=[1.2, 1, 1, 1, 1, 1.1])


def twig(i):
    """节上岔出去的小枝：根在格子正中，朝 16 个方向，往顺时针那边打卷，半路再分一根短的；尖上一点蓝冰（另一边打卷的 = 左右翻）"""
    w, h = CELLS["twig"][2:4]
    X, Y = grid(w, h)
    a0 = math.atan2(STEP[i][1], STEP[i][0])
    c = (w / 2, h / 2)
    d = lambda o, a, r: (o[0] + r * math.cos(a), o[1] + r * math.sin(a))
    k1, k2 = d(c, a0 - 0.12, 6.0), d(c, a0 + 0.10, 11.5)
    m = np.zeros(X.shape, int)
    fork = d(c, a0 - 0.02, 7.6)
    for pts, r0, r1 in [([fork, d(fork, a0 - 0.55, 3.4), d(fork, a0 - 0.85, 6.4)], 1.15, 0.45), ([c, k1, k2, d(k2, a0 + 1.15, 4.4)], 1.9, 0.5)]:
        a, t, s = curve(X, Y, pts, r0, r1)
        lit = ((X - c[0]) * -math.sin(a0) + (Y - c[1]) * math.cos(a0)) * (1 if -math.sin(a0) * LIGHT[0] + math.cos(a0) * LIGHT[1] > 0 else -1) > -0.2
        m[a] = 3
        m[a & lit] = 1
        m[a & (t > 0.74)] = 5
    return vote(m, w, h, BARK + [CRYS[3]], 0.40, edge=INK, weight=[1, 1, 1, 1, 1.1])


def stem(X, Y, pts, w0, w1, T, n=70):
    """枝干长到 T（0–1）为止：同 curve，末了收尖"""
    best = np.full(X.shape, 1e9)
    at = np.zeros(X.shape)
    side = np.zeros(X.shape)
    wd = np.ones(X.shape)
    k = len(pts) - 1
    prev = None
    for t in np.linspace(0, T, n):
        c = [0.0, 0.0]
        for j, p in enumerate(pts):
            b = math.comb(k, j) * t ** j * (1 - t) ** (k - j)
            c[0] += b * p[0]
            c[1] += b * p[1]
        r = (w0 + (w1 - w0) * t) * min(1.0, 0.22 + (T - t) / 0.26)
        d = np.hypot(X - c[0], Y - c[1]) - r
        if prev is not None:
            tx, ty = c[0] - prev[0], c[1] - prev[1]
            l = math.hypot(tx, ty) + 1e-9
            nx, ny = -ty / l, tx / l
            if nx * LIGHT[0] + ny * LIGHT[1] > 0:
                nx, ny = -nx, -ny
            s = ((X - c[0]) * nx + (Y - c[1]) * ny) / r
            q = d < best
            side = np.where(q, s, side)
            at = np.where(q, t, at)
            best = np.minimum(best, d)
        prev = c
    return best < 0, side, at


# 每丛：几根枝（起点 x、三个控制点、根粗、从第几格开始长）；坐标以根为原点、y 往上为负
SPROUTS = [
    [((0, 0), (-7, -16), (6, -28), (-3, -47), 2.9, 0), ((-1.5, -17), (-9, -22), (-12, -30), (-7, -37), 1.6, 1), ((0.5, -26), (7, -29), (11, -35), (8, -42), 1.4, 1)],
    [((-2, 0), (4, -13), (-10, -23), (-8, -40), 2.7, 0), ((3, 0), (9, -10), (4, -21), (12, -33), 2.2, 0), ((-4, -18), (-10, -18), (-14, -24), (-11, -29), 1.4, 1)],
    [((1, 0), (9, -14), (-4, -30), (7, -49), 2.9, 0), ((3, -15), (11, -16), (15, -24), (10, -30), 1.5, 1), ((1, -30), (-6, -31), (-11, -38), (-7, -43), 1.3, 1)],
]


def sprout(i):
    """窜出地面的枝条：三种，各四格长高；最后两格（12、13）是碎掉的断枝"""
    w, h = CELLS["sprout"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    bx, gy = w / 2, h - 5.0
    if i >= 12:
        rng = np.random.default_rng(60 + i)
        for k in range(5):
            x, y, a, l = bx + rng.uniform(-11, 11), gy - rng.uniform(3, 34) * (1.0 if i == 12 else 0.55), rng.uniform(-1.2, 1.2) - math.pi / 2, rng.uniform(3, 6) * (1.0 if i == 12 else 0.7)
            q, s, t = seg_mat(X, Y, (x, y), (x + l * math.cos(a), y + l * math.sin(a)), 1.7, 0.9, 0)
            bark(m, q, s, t, True)
        return vote(m, w, h, BARK, 0.42, edge=INK)
    kind, f = divmod(i, 4)
    T = [0.36, 0.7, 0.94, 1.0][f]
    for p0, p1, p2, p3, r, late in SPROUTS[kind]:
        tt = T if late == 0 else max(0.0, (T - 0.42) / 0.58)
        if tt <= 0.05:
            continue
        P = [(bx + x, gy + y) for x, y in (p0, p1, p2, p3)]
        a, s, t = stem(X, Y, P, r, 0.7, tt)
        bark(m, a, s, t, True, 1, 16.0 if r > 2 else 0)
        m[a & (t > 0.86 * tt) & (tt > 0.8)] = 1
    snow_foot(m, X, Y, bx, gy + 1.6, [5.5, 7.5, 8.5, 8.5][f], 90 + kind, 5)
    return vote(m, w, h, BARK + SNOW, 0.42, edge=INK, weight=[1.25, 1, 1, 1, 1, 1, 1])


def coil(f, back=False):
    """缠在腿上的藤：绕三圈，压着雪、夹着小冰晶；前三格往上缠，第四格断开。back = 绕到身后的那半圈"""
    w, h = CELLS["coil"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    cx, gy = w / 2, h - 9.0
    loops = [(15.0, 4.4, 2.0, 2.15, 0.07), (12.6, 3.8, 9.6, 1.9, -0.17), (10.0, 3.0, 17.0, 1.6, 0.16)]
    order = [2, 1, 0] if not back else [0, 1, 2]
    for k in order:
        rx, ry, up, r, sl = loops[k]
        if f < 2 and k > f:
            continue
        a0, a1 = (math.pi - 0.05, math.tau + 0.05) if back else (-0.25, math.pi + 0.25)
        pts = [(cx + rx * math.cos(a), gy - up + ry * math.sin(a) + sl * rx * math.cos(a)) for a in np.linspace(a0, a1, 17)]
        body = np.zeros(X.shape, bool)
        dark = np.zeros(X.shape, bool)
        tone = np.zeros(X.shape)
        for j, (p, q) in enumerate(zip(pts, pts[1:])):
            if f == 3 and (j * 7 + k * 5) % 6 < 3:
                continue
            ins, sd, t = seg_mat(X, Y, p, q, r, r, 0)
            tone = np.where(ins, sd, tone)
            body |= ins
            dark |= seg_mat(X, Y, p, q, r + 1.1, r + 1.1, 0)[0]
        m[dark & ~body] = 10                                   # 圈和圈叠着的地方也有描边
        bark(m, body, tone, 0, True)
    if back:
        return vote(m, w, h, BARK + [INK] * 6, 0.45, edge=INK)
    if f != 3:
        for (x, y, x1, y1, x2, y2) in [(-14.5, -3, -19, -4, -18.5, -11), (12.5, -11.5, 17.5, -12, 18, -18.5), (-9.5, -18.5, -14, -20, -13, -25)][:f + 1]:    # 甩在外头的梢
            q, t, s = curve(X, Y, [(cx + x, gy + y), (cx + x1, gy + y1), (cx + x2, gy + y2)], 1.5, 0.4)
            m[q] = 2
            m[q & (t > 0.6)] = 1
        for (x, up, r) in [(-8.5, -0.5, 2.3), (7.0, 7.6, 2.1), (-3.5, 15.6, 1.8)][:f + 1]:      # 压在藤上的雪
            d = np.hypot((X - cx - x) * 0.72, Y - gy + up)
            m[d < r] = 6
            m[(d < r) & (Y - gy + up > 0.6)] = 7
        for (x, up, l, a) in [(9.5, 1.5, 7.0, 0.3), (-9.5, 9.0, 6.0, -0.35), (5.0, 16.0, 5.0, 0.25)][:f + 1]:      # 藤上结的小冰晶
            q, s, t = seg_mat(X, Y, (cx + x, gy - up), (cx + x + l * math.sin(a), gy - up - l * math.cos(a)), 1.7, 0.4, 0)
            m[q] = np.where(s[q] < 0, 9, 8)
        for (x, r) in [(-15.5, 2.4), (15.0, 2.7), (-11.0, 1.9), (4.0, 2.0)]:                 # 脚边几小堆雪
            d = np.hypot((X - cx - x) * 0.7, Y - gy - 4.4)
            m[d < r] = 6
            m[(d < r) & (Y - gy - 4.4 > 0.4)] = 7
    return vote(m, w, h, BARK + [SNOW[0], SNOW[0], SNOW[1], CRYS[2], CRYS[4], INK], 0.42, edge=INK, weight=[1.2, 1, 1, 1, 1, 1, 1, 1, 1.2, 1])


def ring(f):
    """贴地炸开的一圈冰：扁环，外沿是长短不一的冰刺；四格往外撑，最后断成几截"""
    w, h = CELLS["ring"][2:4]
    X, Y = grid(w, h)
    cx, cy = w / 2, h / 2 + 1
    A = np.arctan2((Y - cy) / 0.42, X - cx)
    D = np.hypot(X - cx, (Y - cy) / 0.42)
    R = [11, 17.5, 22, 24.5][f]
    rng = np.random.default_rng(8)
    jag = np.zeros(X.shape)
    for k in range(17):
        a = math.tau * (k + rng.uniform(-0.3, 0.3)) / 17
        da = np.abs((A - a + math.pi) % math.tau - math.pi)
        jag = np.maximum(jag, np.clip(1 - da / 0.13, 0, 1) * rng.uniform(1.5, 6.5) * [0.7, 1, 0.9, 0.5][f])
    th = [4.2, 3.6, 2.5, 1.6][f] * (1 + 0.25 * np.sin(A * 3 + 1))
    m = np.zeros(X.shape, int)
    m[(D > R - th) & (D < R + jag)] = 2
    m[(D > R - th * 0.62) & (D < R + jag * 0.45)] = 1
    m[(D > R - th) & (D < R - th * 0.66)] = 3
    if f == 3:
        m[np.sin(A * 6 + 0.7) > 0.1] = 0
    return vote(m, w, h, [(255, 255, 255), (178, 232, 246), (92, 172, 212)], 0.36, edge=(40, 84, 118) if f < 3 else None)


def crystal(m, X, Y, bx, by, ang, L, R, a=1):
    """一根往上长的蓝冰柱：三个面，尖顶"""
    dx, dy = math.sin(ang), -math.cos(ang)
    u = ((X - bx) * dx + (Y - by) * dy) / L
    v = ((X - bx) * -dy + (Y - by) * dx) / R
    hw = np.where(u < 0.72, 0.82 + 0.18 * u / 0.72, np.clip((1 - u) / 0.28, 0, 1))
    q = (u > -0.05) & (u < 1.0) & (np.abs(v) < hw)
    m[q] = a + 1
    m[q & (v < -0.28 * hw)] = a + 2
    m[q & (v > 0.42 * hw)] = a
    m[q & (u > 0.72) & (v < 0.1)] = a + 3
    m[q & (np.abs(v + 0.62 * hw) < 0.16) & (u > 0.25)] = a + 4


def crys(i):
    """藤上长出来的冰刺簇（冰藤蔓行里沿藤往下长的那一簇簇）"""
    w, h = CELLS["crys"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    gy, bx = h - 6.0, w / 2
    for x, a, l, r in [[(-6, -36, 14, 2.8), (6.5, 32, 15, 3.0), (-1, -9, 24, 3.9)], [(-6.5, -28, 18, 3.2), (2.5, 9, 25, 3.8), (8, 44, 11, 2.4)],
                       [(6, 24, 20, 3.4), (-2.5, -13, 23, 3.8), (-9, -46, 11, 2.4)], [(0.5, 5, 25, 4.0), (-7, -26, 15, 2.9)]][i]:
        crystal(m, X, Y, bx + x, gy, math.radians(a), l, r)
    snow_foot(m, X, Y, bx, gy + 0.8, 9.0, 213 + 5 * i, 6)
    return vote(m, w, h, CRYS + SNOW, 0.42, edge=INK, weight=[1, 1, 1, 1, 1.2, 1, 1, 1])


def root(i):
    """砸断的粗冰藤：从本体那边（上方）伸过来拱出雪面，断口朝人，露着蓝冰芯。第 1 格是它的剪影（描金边用）"""
    w, h = CELLS["root"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    gy = h - 6.0
    for pts, r0, r1 in [([(8, 12), (10, 30), (16, 40), (13, 41)], 2.6, 1.4), ([(44, 14), (45, 28), (37, 34), (39, 41)], 2.4, 1.2)]:
        a, t, s = curve(X, Y, pts, r0, r1)
        m[a] = 3
        m[a & (s < -0.3)] = 2
        m[a & (s > 1.0)] = 4
    a, t, s = curve(X, Y, [(24, 9), (15, 12), (15, 24), (27, 31)], 5.8, 10.4)
    r = 5.8 + 4.6 * t
    m[a] = 3
    m[a & (s / r > 0.30)] = 2
    m[a & (s / r > 0.72)] = 1
    m[a & (s / r < -0.45)] = 4
    for k in (-0.55, -0.1, 0.42):
        m[a & (np.abs(s / r - k - 0.08 * np.sin(t * 9 + k * 5)) < 0.055)] = 4
    d = np.hypot((X - 28.5) / 1.0, (Y - 31.5) / 0.94)      # 断口
    A = np.arctan2(Y - 31.5, X - 28.5)
    rr = 11.0 + 0.9 * np.sin(A * 7 + 1) + 0.7 * np.sin(A * 4)
    m[d < rr] = 4
    m[d < rr - 1.6] = 2
    m[d < rr - 3.0] = 5
    m[d < rr - 4.2] = 6
    m[(d < rr - 4.2) & ((X - 28.5) * 0.7 + (Y - 31.5) < -0.6)] = 7
    m[(d < rr - 4.6) & (np.abs((X - 28.5) * 0.9 - (Y - 31.5) * 0.4 + 2.0) < 1.0)] = 8
    m[(d < rr - 5.4) & (np.hypot(X - 26, Y - 28.5) < 1.7)] = 9
    snow_foot(m, X, Y, 27, gy + 2.0, 21, 5, 10)
    im = vote(m, w, h, BARK + CRYS + SNOW, 0.42, edge=INK)
    return rim(im) if i == 1 else im


def chunk(m, X, Y, x, y, r, seed, a, dark, line=0.95):
    """一块带棱的碎雪：顶面受光、侧面背光，外头一道暗线把它和后面的雪分开"""
    rng = np.random.default_rng(seed)
    n = 5 + seed % 2
    P = [(x + r * q * math.cos(t), y + r * q * 0.80 * math.sin(t)) for t, q in ((math.tau * (k + rng.uniform(-0.3, 0.3)) / n, rng.uniform(0.76, 1.16)) for k in range(n))]
    d = np.full(X.shape, -1e9)
    for (x0, y0), (x1, y1) in zip(P, P[1:] + P[:1]):
        ln = math.hypot(x1 - x0, y1 - y0) + 1e-9
        d = np.maximum(d, ((X - x0) * (y1 - y0) - (Y - y0) * (x1 - x0)) / ln)
    m[d < line] = dark
    q = d < 0
    c = rng.uniform(-0.22, 0.10) * r
    m[q] = a + 1
    m[q & ((X - x) * rng.uniform(0.2, 0.6) + (Y - y) < c)] = a
    m[q & ((X - x) * rng.uniform(0.5, 0.9) + (Y - y) > c + 0.62 * r)] = a + 2


FACE = [(120, 138, 188), (88, 104, 156)]     # 浪面背光的两档


def crest(m, X, Y, top, gy, lip, u, f, nf, seed, a=1):
    """一道浪从正面看：浪顶到浪唇是亮的，唇下一道深影，浪面背光、往脚下渐亮。a = 白、淡蓝、灰蓝、影、深影 的起始编号"""
    dep, bot = Y - top, top + lip
    in_ = (dep > 0) & (Y < gy)
    m[in_] = a + 2
    m[in_ & (Y - bot < (gy - bot) * 0.62)] = a + 3
    m[in_ & (Y - bot < 2.6 + 1.2 * np.sin(u * 9 + seed))] = a + 4
    lp = in_ & (Y < bot)
    m[lp] = a
    m[lp & (Y > bot - 3.0 - 1.4 * np.sin(u * 13 + seed * 1.7 + math.tau * f / nf))] = a + 1
    for q in range(4):                                        # 顺着往下淌的几道
        x0 = -0.86 + 0.5 * q + 0.16 * math.sin(seed * 3.1 + q)
        m[lp & (np.abs(u - x0 - 0.05 * np.sin(dep * 0.5)) < 0.022) & (dep > 2.2 + q % 2 * 2)] = a + 1
    return in_


def lobes(u, seed, f, nf, n=5):
    """浪唇的下沿：几条长短不一往下探的舌头，三四格里往下淌一圈"""
    rng = np.random.default_rng(seed)
    v = np.zeros(u.shape)
    for k in range(n):
        c = -0.95 + 1.9 * (k + rng.uniform(0.2, 0.8)) / n
        ph = (rng.uniform(0, 1) + f / nf) % 1.0
        ln = rng.uniform(3.0, 6.5) * (0.45 + 0.75 * math.sin(math.pi * ph))
        v = np.maximum(v, ln * np.clip(1 - np.abs(u - c) / rng.uniform(0.15, 0.26), 0, 1) ** 0.8)
    return v


def tumble(m, X, Y, x0, x1, gy, n, r0, r1, seed, f, nf, a, dark):
    """浪脚下被推着滚的雪块"""
    rng = np.random.default_rng(seed)
    L = []
    for q in range(n):
        ph = (rng.uniform(0, 1) + f / nf) % 1.0
        r = rng.uniform(r0, r1) * (0.75 + 0.35 * math.sin(math.pi * ph))
        x = x0 + (x1 - x0) * (q + rng.uniform(0.25, 0.75)) / n
        L.append((gy - r * 0.35 - 4.2 * math.sin(math.pi * ph) + rng.uniform(-0.8, 1.2), x, r, seed + 7 * q + 31 * f))
    for y, x, r, sd in sorted(L):
        chunk(m, X, Y, x, y, r, sd, a, dark, 0.7)


def top_edge(im, m, w, h, col=INK):
    """只在朝上、朝外的轮廓勾深边：一段叠一段的时候接成一整道浪，不会一格一格分开"""
    al = im[:, :, 3] > 0
    p = np.pad(al, 1)
    ring = (p[2:, 1:-1] | ((p[1:-1, :-2] | p[1:-1, 2:]) & p[2:, 1:-1])) & ~al
    im[ring] = (*col, 255)
    return im


def wave(i, end=False):
    """枝条在雪底下往前拱，掀起来的一段雪浪（三格一圈）。end = 往左收下去的那一头。
    依据：原作自然涌动起手那一下，本体脚下的雪被顶开，一片白扑出来，碎雪块往外飞，随后银灰的枝条窜出来"""
    w, h = CELLS["wave_e" if end else "wave"][2:4]
    X, Y = grid(w, h)
    k, f = divmod(i, 3)
    sd = 40 + 9 * k + (100 if end else 0)
    cx, gy = w / 2, h - 6.0
    half, H = (18.5, 24.0) if end else (26.5, 26.0)
    u = (X - cx) / half
    hump = 1 - 0.42 * np.abs(u) ** 2.4
    if end:
        hump = np.where(u < 0.25, 1 - 0.95 * np.clip((0.25 - u) / 1.25, 0, 1) ** 1.5, hump)
    rng = np.random.default_rng(sd)
    a1, a2 = rng.uniform(0, 6, 2)
    top = gy - H * hump * (1 + 0.075 * np.sin(u * 5.2 + a1) + 0.045 * np.sin(u * 11 + a2 + 2.1 * f))
    m = np.zeros(X.shape, int)
    lip = H * hump * 0.40 + lobes(u, sd, f, 3, 3 if end else 5) * np.clip(hump, 0, 1)
    q = crest(m, X, Y, top, gy, lip, u, f, 3, sd)
    m[np.abs(u) > 1.0 - 0.05 * np.sin(Y * 1.1 + a1)] = 0
    tumble(m, X, Y, cx - half * 0.98, cx + half * 0.98, gy + 1.5, 4 if end else 6, 2.4, 4.6, sd, f, 3, 1, 6)
    im = vote(m, w, h, SNOW + FACE + [SNOW_INK], 0.42, edge=None, weight=[1, 1, 1, 1, 1, 0.95])
    return top_edge(im, m, w, h, SNOW_INK if end else (30, 40, 70))


def flow(X, Y, seed, per=64.0):
    """顺着往下流的雪：竖着拉长的噪声，上下能接"""
    rng = np.random.default_rng(seed)
    v = np.zeros(X.shape)
    for sx, sy, k in ((7.0, 32.0, 1.0), (3.6, 16.0, 0.55)):
        nx, ny = int(math.ceil(X.max() / sx)) + 3, int(per / sy)
        t = rng.uniform(-1, 1, (ny, nx))
        gx, gyy = X / sx + 0.6 * np.sin(math.tau * Y / per + seed), Y / sy
        x0, y0 = np.floor(gx).astype(int), np.floor(gyy).astype(int)
        fx, fy = gx - x0, gyy - y0
        fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
        g = lambda a, b: t[b % ny, np.clip(a, 0, nx - 1)]
        v += k * ((g(x0, y0) * (1 - fx) + g(x0 + 1, y0) * fx) * (1 - fy) + (g(x0, y0 + 1) * (1 - fx) + g(x0 + 1, y0 + 1) * fx) * fy)
    return v


def flanks(X, Y, w, seed, per=64.0):
    """雪道两侧毛糙的边：离边还有多远（负 = 外头），上下能接"""
    a, b = (seed * 1.3) % 6, (seed * 2.7) % 6
    L = 6.5 + 2.2 * np.sin(math.tau * Y / per * 2 + a) + 1.6 * np.sin(math.tau * Y / per * 5 + b)
    R = 6.5 + 2.2 * np.sin(math.tau * Y / per * 2 + b + 1) + 1.6 * np.sin(math.tau * Y / per * 4 + a + 2)
    return np.minimum(X - L, w - R - X)


def slide(i, part):
    """雪崩：一整股雪顺着道冲下来。head 四格一圈；body 上下能接；tail 越往后越散。三样的流纹是同一张，叠起来接得上"""
    w, h = CELLS["slide_" + part][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    v = flow(X, Y, 3)
    ed = flanks(X, Y, w, 5)
    gy = h - 8.0
    if part == "head":
        u = (X - w / 2) / (w / 2 - 6.0)
        top = gy - 31.0 * (1 - 0.30 * np.abs(u) ** 2.6) + 1.8 * np.sin(u * 6 + 1) + 1.2 * np.sin(u * 13 + math.tau * i / 4)
        a = (Y <= top + 1) & (ed > 0)                          # 浪头后面接着身子
    elif part == "tail":
        t = 1 - Y / h                                          # 上头 = 最后面
        a = (ed > 13 * t) & (np.clip(0.5 + 0.42 * flow(X * 1.5, Y, 12), 0, 1) > t * 0.92 - 0.10)
    else:
        a = ed > 0
    m[a] = 2
    m[a & (v > 0.30)] = 1
    m[a & (v < -0.42)] = 3
    m[a & (ed < 2.4)] = 3
    m[a & (X > w / 2) & (ed < 3.4)] = 4
    if part != "head":
        rng = np.random.default_rng(60 + 3 * i + (part == "tail"))
        for q in range(8 if part == "body" else 5):            # 浮在上头跟着冲的雪块
            r = rng.uniform(2.4, 5.2)
            x, y = rng.uniform(16, w - 16), rng.uniform(r + 3, h - r - 3) if part == "body" else rng.uniform(h * 0.45, h - r - 3)
            chunk(m, X, Y, x, y, r, 300 + 11 * q + 5 * i, 1, 4, 0.8)
    else:
        lip = 12.0 * (1 - 0.3 * np.abs(u) ** 2) + lobes(u, 77, i, 4, 8) * 1.25
        crest(m, X, Y, top, gy, lip, u, i, 4, 7)
        m[(Y > top - 1.6) & (Y < top + 0.5) & (np.abs(u) < 0.96)] = 4      # 浪顶后面一道影，把浪头抬起来
        m[(np.abs(u) > 1.0) & (Y > top)] = 0
        tumble(m, X, Y, 7, w - 7, gy + 2.0, 11, 2.6, 5.6, 210, i, 4, 1, 6)
    im = vote(m, w, h, SNOW + FACE + [SNOW_INK], 0.42, edge=None, weight=[1, 1, 1, 1, 1, 0.95])
    al = im[:, :, 3] > 0
    p = np.pad(al, 1)
    side = (p[1:-1, :-2] | p[1:-1, 2:]) & ~al                  # 两侧勾深边；上下是接缝，不勾
    im[side] = (*SNOW_INK, 255)
    return im


def gust(i):
    """寒息里被吹着走的一片雪：十几道长短不一的雪丝全朝一个方向，头粗尾细、尾巴淡蓝，夹几粒散雪。
    五个方向（0、22.5、45、67.5、90 度），其余左右上下翻；各两种撒法"""
    w, h = CELLS["gust"][2:4]
    X, Y = grid(w, h)
    k, v = i % 5, i // 5
    a = math.radians(22.5 * k)
    x, y = (X - w / 2) * math.cos(a) + (Y - h / 2) * math.sin(a), -(X - w / 2) * math.sin(a) + (Y - h / 2) * math.cos(a)
    m = np.zeros(X.shape, int)
    rng = np.random.default_rng(912 + v)
    put = []
    while len(put) < 14:                                       # 中间密、边上稀，叠起来看不出一片一片的边
        ln = float(rng.choice([7, 9, 12, 16, 21], p=[0.28, 0.26, 0.22, 0.16, 0.08]))
        q = (rng.normal(0, 14) - ln / 2, rng.normal(0, 13), ln)
        if max(math.hypot(q[0], q[1]), math.hypot(q[0] + ln, q[1])) > 29 or any(abs(q[1] - o[1]) < 3.2 and q[0] < o[0] + o[2] + 4 and o[0] < q[0] + ln + 4 for o in put):
            continue
        put.append(q)
    for x0, y0, ln in put:
        u = np.clip((x - x0) / ln, 0, 1)
        t = (0.75 + ln * 0.045) * np.clip(u / 0.7, 0, 1) ** 0.6
        q = (x > x0) & (x < x0 + ln) & (np.abs(y - y0) < t)
        m[q] = 2
        m[q & (u > 0.42)] = 1
    for q in range(8):
        m[np.hypot(x - rng.uniform(-22, 22), y - rng.uniform(-19, 19)) < rng.uniform(0.6, 1.1)] = 1
    return vote(m, w, h, [(255, 255, 255), (170, 200, 230)], 0.36, edge=None)


TREE = Image.open(os.path.join(ROOT, "game", "themes", "sami", "fx", "will", "rime_tree_lit.png")).convert("RGBA")
TREE_FOOT = (12, 34)                                           # 树身和脚下雪堆分界的地方，绕着它转（取整数，横平竖直那几格才不会差半个像素）


def felled(i):
    """倒下来的银凇：现成的树图绕着根转 22.5 × i 度（0 = 直立，4 = 倒向正右，8 = 倒向正下），每个像素取占得最多的颜色，不糊。格子中心 = 树身中点"""
    w, h = CELLS["felled"][2:4]
    X, Y = grid(w, h)
    a = math.radians(22.5 * i)
    px, py = w / 2 - math.sin(a) * TREE_FOOT[1] / 2, h / 2 + math.cos(a) * TREE_FOOT[1] / 2      # 根在格子里的位置
    dx, dy = X - px, Y - py
    sx, sy = TREE_FOOT[0] + dx * math.cos(a) + dy * math.sin(a), TREE_FOOT[1] - dx * math.sin(a) + dy * math.cos(a)
    src = np.array(TREE)
    ix, iy = np.floor(sx).astype(int), np.floor(sy).astype(int)
    ok = (ix >= 0) & (ix < src.shape[1]) & (iy >= 0) & (iy < TREE_FOOT[1])
    col = np.where(ok[..., None], src[np.clip(iy, 0, src.shape[0] - 1), np.clip(ix, 0, src.shape[1] - 1)], 0)
    im = np.zeros((h, w, 4), np.uint8)
    for y in range(h):
        for x in range(w):
            q = col[y * SS:(y + 1) * SS, x * SS:(x + 1) * SS].reshape(-1, 4)
            q = q[q[:, 3] > 127]
            if len(q) >= SS * SS * 0.45:
                v, n = np.unique(q[:, :3], axis=0, return_counts=True)
                im[y, x] = (*v[n.argmax()], 255)
    return im


def mist(f):
    from sami_twin_props_gen import smoke
    return smoke(f, ((236, 243, 248), (196, 211, 223), (156, 176, 196), (222, 236, 246)), None)


def wind(f):
    """绕身的寒风：一条往下弯的弧带，里头几道长短不一的白风，五格转过一段（比本体宽，两头露在外面）"""
    w, h = CELLS["wind"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    cx = w / 2
    rng = np.random.default_rng(21)
    for k in range(5):
        rx = 66.0 - 3.0 * k + rng.uniform(-1, 1)
        ry = 23.0 - 1.8 * k
        c = np.clip((X - cx) / rx, -1, 1)
        yy = 3.0 + k * 2.7 + ry * np.sqrt(1 - c ** 2)
        ph = np.arccos(-c) / math.pi                      # 0 左端 → 1 右端
        for q in range(2):
            s0 = (rng.uniform(0, 1) + f / 5.0) % 1.0
            ln = rng.uniform(0.16, 0.36)
            u = (ph - (s0 * 1.35 - 0.35)) / ln
            th = rng.uniform(1.1, 2.1) * np.clip(np.sin(math.pi * np.clip(u, 0, 1)) ** 0.7, 0, 1)
            a = (u > 0) & (u < 1) & (np.abs(Y - yy) < th) & (np.abs(X - cx) < rx * 0.995)
            m[a] = 2
            m[a & (u > 0.45) & (np.abs(Y - yy + 0.2) < th * 0.62)] = 1
    return vote(m, w, h, [(255, 255, 255), (186, 212, 236)], 0.40, edge=None)


def gaze(_i):
    """目光：一道冷白的光，边上碎成竖条；上下能接。四档透明"""
    w, h = CELLS["gaze"][2:4]
    rng = np.random.default_rng(4)
    im = np.zeros((h, w, 4), np.uint8)
    col = np.zeros(w)
    x = 0
    while x < w:
        n = int(rng.integers(1, 6))
        col[x:x + n] = rng.uniform(-0.22, 0.22)
        x += n
    for i in range(w):
        u = abs((i + 0.5) / w * 2 - 1)
        v = 1.0 - max(0.0, (u - 0.30) / 0.70) ** 1.3 + col[i]
        a = 0 if v < 0.16 else 64 if v < 0.45 else 122 if v < 0.8 else 180
        im[:, i] = (232, 246, 255, a) if a else (0, 0, 0, 0)
    for k in range(26):                                     # 光里停住的雪粒
        i, j = int(rng.integers(12, w - 12)), int(rng.integers(0, h))
        im[j, i] = (255, 255, 255, 235)
    return im


SETS = {"spear_l": lambda i: spear("l", i), "spear_m": lambda i: spear("m", i), "spear_s": lambda i: spear("s", i), "chip": chip, "lump": lump, "eye": eye, "flare": flare, "stake": stake,
        "hit": hit, "vine_o": lambda i: vine(i, True), "vine_b": lambda i: vine(i, False), "tip_o": lambda i: tip(i, True), "tip_b": lambda i: tip(i, False), "twig": twig,
        "sprout": sprout, "coil": coil, "coil_b": lambda i: coil(2, True), "coil_w": lambda i: rim(coil(2)), "ring": ring, "crys": crys, "root": root, "mist": mist, "wind": wind, "gaze": gaze,
        "wave": wave, "wave_e": lambda i: wave(i, True), "gust": gust, "felled": felled,
        "slide_head": lambda i: slide(i, "head"), "slide_body": lambda i: slide(i, "body"), "slide_tail": lambda i: slide(i, "tail")}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--preview", default="", help="另存一张 3 倍放大的预览")
    ap.add_argument("--only", default="", help="只烘这几件（逗号隔开），配 --preview 看")
    ap.add_argument("--k", type=int, default=3)
    a = ap.parse_args()
    only = [q for q in a.only.split(",") if q]
    sheet = np.zeros((SIZE[1], SIZE[0], 4), np.uint8)
    used = np.zeros((SIZE[1], SIZE[0]), bool)
    for name, (x, y, w, h, n) in CELLS.items():
        assert x + w * n <= SIZE[0] and y + h <= SIZE[1], name
        assert not used[y:y + h, x:x + w * n].any(), name + " 和别的格子叠了"
        used[y:y + h, x:x + w * n] = True
        if only and name not in only:
            continue
        for i in range(n):
            im = SETS[name](i)
            assert im.shape == (h, w, 4), (name, im.shape)
            sheet[y:y + h, x + w * i:x + w * (i + 1)] = im
            al = im[:, :, 3] > 0
            if name != "gaze" and not name.startswith("slide") and (al[:, 0].any() or al[:, -1].any() or al[0].any() or al[-1].any()):
                print("  %s 第 %d 格贴边" % (name, i))
    if a.preview:
        ys, xs = np.where(sheet[:, :, 3] > 0)
        im = Image.new("RGBA", SIZE, (168, 178, 190, 255))
        im.alpha_composite(Image.fromarray(sheet, "RGBA"))
        im = im.crop((0, max(0, ys.min() - 2), min(SIZE[0], xs.max() + 3), ys.max() + 3))
        im.resize((im.width * a.k, im.height * a.k), Image.NEAREST).convert("RGB").save(a.preview)
    if only:
        return
    Image.fromarray(sheet, "RGBA").save(OUT, optimize=True)
    print("canon.png %d×%d，%d KB" % (*SIZE, os.path.getsize(OUT) // 1024))
    print("冰凌尖在格子里的位置 TIPS：", {k: [[round(x + L * math.sin(t)), round(y + L * math.cos(t))] for x, y, t, L, _ in (spear_geo(k[-1], i) for i in range(3))] for k in ("spear_l", "spear_m", "spear_s")})
    if os.path.exists(GD):
        src = open(GD, encoding="utf-8").read()
        for name, v in CELLS.items():
            q = re.search(r'"%s": \[([\d, ]+)\]' % name, src)
            assert q and [int(z) for z in q.group(1).split(",")] == v, "will_canon.gd 的 CELLS 里 %s 该是 %s" % (name, v)


if __name__ == "__main__":
    main()
