#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""「萨米的意志」照原作改用的小件（docs/448 §11，旋钮 boss/will_canon），烘成一张图 game/themes/sami/fx/will/canon.png。

1 纹素 = 2 世界像素，硬边不透明。造型依据：原作实机录像（build/ark_ref/will/，来源见那里的 来源.txt）和原始骨骼 enemy_2054_smdeer：
  冰凌 spear_*    近黑的钝根、灰青的碎面、发亮的尖，斜着砸下来，大小不一；插在雪里的 stake 是同一根
  命中 hit        一记白的硬爆，溅出冰碴 chip、雪块 lump，留一团灰蓝的雾 mist
  藤 vine / tip   自然涌动的冰冻枝条：银灰、挂霜、带深描边。一节一节照 16 个方向拼，每节都落在像素格上；twig 是节上岔出去的小枝
  枝 sprout       本体脚下、圈里窜出来的枝条（四格长高）
  缠 coil / splash 缠在人身上的细藤（两三圈，各斜各的）和缠住那一下脚下溅开的冰
  眼 eye / flare  本体蓝冰里并排的两颗白四芒星；亮起来那一下两颗之间拉一道光
  风 wind / gust  绕着本体的寒风；吹出去的那一阵一阵（寒息）
  浪 wave_a/b/c   枝条在雪底下往前拱、掀起来的一段雪浪（雪浪），三种轮着用，各九个朝向（朝西的左右翻）
  崩 slide / rut  一整股冲下来的雪（雪崩）：前脸翻滚的雪团、中间实的一长段、越来越稀的尾巴，六格一圈；冲过的道留下 rut，东一座西一座的矮雪堆
  堆 heap_c / _p  冰刺簇、冰峰脚下那堆雪单独一件，刺升降的时候压在切口前头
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
BARK = [(226, 235, 244), (166, 181, 201), (112, 127, 153), (62, 74, 100)]   # 霜、亮、身、背光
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
    "hit": [264, 78, 63, 54, 8],
    "vine_o": [0, 134, 24, 24, 32],
    "vine_b": [0, 158, 24, 24, 32],
    "tip_o": [0, 182, 28, 28, 16],
    "tip_b": [0, 210, 28, 28, 16],
    "crys": [448, 182, 38, 34, 4],
    "root": [600, 182, 56, 50, 2],
    "sprout": [0, 238, 48, 54, 12],
    "coil": [0, 296, 52, 40, 4],
    "coil_b": [208, 296, 52, 40, 1],
    "coil_w": [260, 296, 52, 40, 1],
    "burrow": [312, 296, 60, 34, 1],
    "splash": [372, 296, 90, 40, 4],
    "twig": [0, 336, 24, 24, 32],
    "thick": [0, 360, 60, 64, 12],
    "stick": [0, 424, 28, 28, 16],
    "heap_c": [448, 424, 38, 14, 4],
    "heap_p": [448, 438, 66, 18, 4],
    "felled": [0, 464, 46, 46, 9],
    "peak": [414, 464, 66, 66, 4],
    "slide": [0, 530, 104, 300, 6],
    "wave_a": [0, 830, 76, 76, 9],
    "wave_b": [0, 906, 76, 76, 9],
    "wave_c": [0, 982, 76, 76, 9],
    "gust": [0, 1058, 64, 64, 10],
    "puff": [0, 1122, 64, 36, 12],
    "plume": [0, 1158, 64, 58, 12],
    "gaze": [0, 1216, 120, 64, 6],
    "spill": [0, 1280, 66, 28, 3],
    "fat_o": [0, 1308, 24, 24, 16],
    "fat_b": [384, 1308, 24, 24, 16],
    "rut": [0, 1332, 88, 64, 3],
    "wind": [264, 1332, 50, 92, 5],
    "seam": [514, 1332, 50, 92, 5],
}
SIZE = (768, 1424)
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


DRIFT = [(252, 254, 255), (222, 231, 247), (184, 199, 230), (144, 162, 205), (102, 120, 172)]      # 涌动的雪：亮 → 背光五档


class Drift:
    """一整片涌动的雪：先一团一团叠出高低，再统一从左上打光。团和团之间是软的暗沟，不是一圈圈黑边"""

    def __init__(self, w, h, flow=False):
        """flow = 顺着上下流的雪：左右不抖（抖了两侧全是一层层的横片），改成上下错"""
        self.w, self.h = w, h
        X, Y = grid(w, h)
        k1, k2 = (math.tau * round(h * q / math.tau) / h for q in (0.50, 1.15))      # 上下接得上
        self.X = X + 1.0 * np.sin(Y * k1 + 0.7) + 0.35 * np.sin(Y * k2 + 2.1)
        self.Y = Y + 0.7 * np.sin(X * 0.46 + 1.3)
        if flow:                                               # 脚下那一截照旧，往上才顺
            c = np.clip((h - 30 - Y) / 34, 0, 1)
            self.X = self.X * (1 - c) + c * (X + 1.6 * np.sin(Y * 0.105 + 0.7) + 0.5 * np.sin(Y * 0.27 + 2.0))
            self.Y = self.Y * (1 - c) + c * (Y + 1.6 * np.sin(X * 0.33 + 1.3) + 0.6 * np.sin(X * 0.81))
        self.Z = np.full(self.X.shape, -20.0)
        self.M = np.zeros(self.X.shape, bool)

    def drop(self, x, y, r, st=0.0, sd=0, k=0.6, lift=0.0, back=-math.pi / 2, flat=0.88):
        """一团雪，朝 back 那边拖长 st 倍、收尖"""
        c, n = math.cos(back), math.sin(back)
        a, b = (self.X - x) * c + (self.Y - y) * n, -(self.X - x) * n + (self.Y - y) * c        # a = 往尾巴走多远
        ra, rb = r * math.hypot(c, n * flat), r * math.hypot(n, c * flat)
        long = ra * (1 + st / 0.88)
        v = np.clip(a / long, 0, 1)
        s1 = min(1.0, st)
        db = (b - np.sin(v * 3.1 + sd) * r * 0.35 * s1 * v) / (rb * (1 - 0.70 * v * s1))
        da = np.where(a > 0, a / long, a / ra)
        A = np.arctan2(self.Y - y, self.X - x)
        d = np.hypot(da, db) / (1 + 0.055 * np.sin(3 * A + sd) + 0.045 * np.sin(5 * A + sd * 2) + 0.03 * np.sin(8 * A + sd * 3))
        q = d < 1
        self.M |= q
        self.Z[q] = np.maximum(self.Z, np.sqrt(np.clip(1 - d * d, 0, 1)) * r * k + lift)[q]

    def tones(self, base=0.0, add=0.0, cut=(0.725, 0.50, 0.24, -0.10)):
        """base = 底下垫的大形（高低），add = 哪里再亮、再暗一点；返回 0 空 / 1–5 亮到暗"""
        Z = np.where(self.M, np.maximum(self.Z, 0) + base, 0)
        for ax in (0, 1, 0, 1):
            Z = sum(np.roll(Z, q, ax) for q in range(-2, 3)) / 5
        gy, gx = np.gradient(Z, 1.0 / SS)
        lit = (0.50 * gx + 0.62 * gy + 0.62) / np.sqrt(gx * gx + gy * gy + 1) + add
        m = 1 + sum((lit <= q).astype(int) for q in cut)
        m[~self.M] = 0
        return m


def side_ring(im):
    """轮廓外面一圈：左右和下沿（朝上的不要）"""
    al = im[:, :, 3] > 0
    p = np.pad(al, 1)
    return (p[1:-1, :-2] | p[1:-1, 2:] | p[:-2, 1:-1]) & ~al


def over(*ims):
    """一张压一张，后头的在上面"""
    r = ims[0].copy()
    for im in ims[1:]:
        q = im[:, :, 3] > 0
        r[q] = im[q]
    return r


def mound(w, h, cx, gy, half, up, seed, add=0.0):
    """东西入地处拱起来的一片雪：扁、宽、两边慢慢没进地里，不描黑边（描了边又窄又扁，看着像鞋）"""
    D = Drift(w, h)
    rng = np.random.default_rng(seed)
    n = max(5, int(half / 2.1))
    for k in range(n):
        u = (k + rng.uniform(0.25, 0.75)) / n * 2 - 1
        z = 1 - abs(u) ** 1.7
        r = max(1.3, up * (0.30 + 0.62 * z) * rng.uniform(0.75, 1.2))
        D.drop(cx + u * half, gy - r * 0.18 + rng.uniform(-0.8, 1.2) * (0.4 + z), r, 0.0, int(rng.integers(1, 999)), 0.55, 1.5 * z, flat=0.62)
    return vote(D.tones(0.0, add), w, h, DRIFT, 0.5, edge=None)


def stake(i):
    """插在地里的冰凌：就是刚砸下来的那一根（同样的斜度、同样黑根亮尖），尖扎进雪里，断口参差，脚下拱起一圈雪（那圈雪就是挡路的大小）"""
    w, h = CELLS["stake"][2:4]
    X, Y = grid(w, h)
    ang = math.radians([17, 13, 19, 15, 21, 12][i])
    L, R = [59, 61, 55, 63, 52, 60][i], [7.9, 7.3, 7.7, 7.1, 7.6, 6.9][i]
    bury = [0.66, 0.68, 0.70, 0.67, 0.71, 0.65][i]
    bx, gy = w / 2 + 2.0, h - 8.0
    x0, y0 = bx - L * bury * math.sin(ang), gy - L * bury * math.cos(ang)
    m = spear_mat(X, Y, (x0, y0), ang, L, R, 911 + 17 * i, bury + 0.05)
    # 断口：根上不是圆头，是崩断的几个尖角；尖角里头露一条亮的断面
    rng = np.random.default_rng(560 + i)
    ux, uy = math.sin(ang), math.cos(ang)
    U = (X - x0) * ux + (Y - y0) * uy
    V = ((X - x0) * uy - (Y - y0) * ux) / R
    ks = np.linspace(-1.05, 1.05, 6)
    cut = np.interp(V, ks, rng.permutation([-0.5, 3.4, 0.8, 4.6, 1.8, 5.6])[:6])
    m[U < cut] = 0
    m[(m > 0) & (U < cut + 1.7)] = 5
    m[Y > gy + 1] = 0
    return over(vote(m, w, h, ICE, 0.42, edge=INK, weight=[1] * 5 + [1.1, 1.2]), mound(w, h, bx - 1.0, gy + 1.6, [13.0, 12.5, 13, 12.5, 13, 12][i], 5.2, 40 + i))


def hit(i):
    """砸中那一下：白的硬爆，尖刺长短不一、往上的更长；两种撒法，各四格 = 白爆、撑开、碎开、散"""
    v0, f = divmod(i, 4)
    w, h = CELLS["hit"][2:4]
    X, Y = grid(w, h)
    cx, cy = w / 2, h * 0.66
    rng = np.random.default_rng([77, 131][v0])
    A = np.arctan2(Y - cy, X - cx)
    D = np.hypot(X - cx, (Y - cy) * 1.15)
    grow = [0.66, 1.0, 1.06, 1.12][f]
    v = np.full(X.shape, -9.0)
    n = [17, 13][v0]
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
    """崩出来的雪块。不描圈：落在雪上会变成一个个空心圈；只在背光那半边压一道暗边"""
    w, h = CELLS["lump"][2:4]
    X, Y = grid(w, h)
    rng = np.random.default_rng(520 + i)
    m = np.zeros(X.shape, int)
    k = [2, 3, 2, 3, 4, 2, 3, 1][i]
    sz = [1.0, 0.95, 0.7, 0.8, 1.0, 0.85, 0.7, 0.75][i]
    for q in range(k):
        x, y, r = w / 2 + (q - (k - 1) / 2) * 2.5 * sz + rng.uniform(-0.5, 0.5), h / 2 + rng.uniform(-1.1, 1.1) * sz, rng.uniform(2.1, 3.1) * sz + 0.4
        m[np.hypot(X - x, Y - y) < r] = 1
    d = (Y - h / 2) + 0.45 * (X - w / 2)
    m[(m > 0) & (d > 0.5 * sz)] = 2
    m[(m > 0) & (d > 2.0 * sz)] = 3
    im = vote(m, w, h, [DRIFT[0], DRIFT[2], DRIFT[3]], 0.42, edge=None)
    al = np.pad(im[:, :, 3] > 0, 1)
    ring = (al[1:-1, :-2] | al[:-2, 1:-1]) & ~al[1:-1, 1:-1]           # 右边和下边
    im[ring] = (*SNOW_INK, 255)
    return im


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
    m[inside] = a + 1
    m[inside & (side > 0.22)] = a + 2
    m[inside & (side < -0.46) & x_up] = a
    m[inside & (side > 0.66)] = a + 3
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


VR = (3.1, 2.0, 4.3)       # 中、细、根上最粗的那几节，半径（美术格）


def vine(i, outline):
    """一节藤：三种粗细（前 16 格中、后 16 格细、再 16 格是根上最粗的，格子另放在 fat_o / fat_b），各两张样子（0 = 鼓出一个节疤，1 = 往另一边拱、收细）、
    八个方向（反方向同一张）。vine_o 是底下的描边。依据：原作自然涌动的藤灰白光滑，根粗梢细，顺着身子有几道细纹"""
    w, h = CELLS["vine_o"][2:4]
    X, Y = grid(w, h)
    th, d, var = i // 16, (i % 16) % 8, (i % 16) // 8
    sx, sy = STEP[d]
    c = (w // 2, h // 2)
    p = (c[0] - sx // 2 + 0.5, c[1] - sy // 2 + 0.5)
    q = (p[0] + sx, p[1] + sy)
    k = [0.9, 0.7, 1.0][th]
    wob = (0.7 if var == 0 else -0.9) * k
    knot = (0.8 if var == 0 else -0.5) * k
    if d % 4 == 0:      # 正横、正竖的：上面那两组数在受光那边正好抵掉，边成了一条尺子画的直线；换成两边都拱、往光那边拱
        wob, knot = ((0.1, 1.0) if var == 0 else (-1.2, 0.0))
    if outline:
        a, _, _ = seg_mat(X, Y, p, q, VR[th] + 1.05, VR[th] + 1.05, wob, knot)
        return vote(np.where(a, 1, 0), w, h, [INK], 0.45, edge=None)
    a, s, t = seg_mat(X, Y, p, q, VR[th], VR[th], wob, knot)
    m = np.zeros(X.shape, int)
    m[a] = 2
    m[a & (s > 0.34)] = 3
    m[a & (s > 0.74)] = 4
    m[a & (s < -0.34 - 0.26 * np.sin(t * 5.2 + 1.7 * var + th))] = 1       # 霜：一块宽一块窄
    if th != 1:
        m[a & (np.abs(s - 0.08 - 0.16 * np.sin(t * 6 + var * 2)) < 0.10) & (np.abs(t - 0.45) < 0.38)] = 3      # 顺着身子的细纹，断断续续
        if var == 0:
            m[a & (np.abs(t - 0.5 - 0.10 * s) < 0.05) & (s > 0.0)] = 4      # 节疤下头一道深纹
        elif abs(sx) >= 8:
            m[a & (s < -0.30) & (np.abs(t - 0.5) < 0.30)] = 5               # 横着的节上头压一条雪
    return vote(m, w, h, BARK + [SNOW[0]], 0.45, edge=None, weight=[1.2, 1, 1, 1, 1.3])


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
    """节上岔出去的小枝，根在格子正中，朝 16 个方向：前 16 格是一根短刺，后 16 格是一根长的、末了打个弯（往另一边弯 = 左右翻）"""
    w, h = CELLS["twig"][2:4]
    X, Y = grid(w, h)
    long, i = divmod(i, 16)
    a0 = math.atan2(STEP[i][1], STEP[i][0])
    c = (w / 2, h / 2)
    d = lambda o, a, r: (o[0] + r * math.cos(a), o[1] + r * math.sin(a))
    pts = [c, d(c, a0 - 0.18, 4.2), d(c, a0 + 0.04, 7.4), d(d(c, a0 + 0.10, 7.4), a0 + 0.95, 2.8)] if long else [c, d(c, a0 - 0.10, 3.4), d(c, a0 + 0.12, 6.4)]
    a, t, s = curve(X, Y, pts, 1.55, 0.35)
    lit = ((X - c[0]) * -math.sin(a0) + (Y - c[1]) * math.cos(a0)) * (1 if -math.sin(a0) * LIGHT[0] + math.cos(a0) * LIGHT[1] > 0 else -1) > -0.2
    m = np.zeros(X.shape, int)
    m[a] = 3
    m[a & lit] = 1
    m[a & (t > 0.80)] = 5
    return vote(m, w, h, BARK + [CRYS[3]], 0.40, edge=INK, weight=[1, 1, 1, 1, 1.1])


def stem(X, Y, pts, w0, w1, T, curl=0.0, n=70):
    """枝干长到 T（0–1）为止：同 curve，末了收尖。curl = 长满以后梢上再打个卷（弧度，正负是往哪边卷）"""
    k = len(pts) - 1
    P = []
    for t in np.linspace(0, T, n):
        x = sum(math.comb(k, j) * t ** j * (1 - t) ** (k - j) * p[0] for j, p in enumerate(pts))
        y = sum(math.comb(k, j) * t ** j * (1 - t) ** (k - j) * p[1] for j, p in enumerate(pts))
        P.append((x, y))
    c = max(0.0, (T - 0.86) / 0.14)
    if curl and c > 0:
        a = math.atan2(P[-1][1] - P[-4][1], P[-1][0] - P[-4][0])
        m = int(26 * c)
        for i in range(m):
            a += curl / 26 * (0.55 + 0.9 * i / 26)                 # 越往里卷得越紧
            P.append((P[-1][0] + 0.62 * math.cos(a), P[-1][1] + 0.62 * math.sin(a)))
    best = np.full(X.shape, 1e9)
    at = np.zeros(X.shape)
    side = np.zeros(X.shape)
    N = len(P)
    for i, (x, y) in enumerate(P):
        t = i / max(1, N - 1)
        r = (w0 + (w1 - w0) * t) * min(1.0, 0.30 + (1 - t) / 0.24)
        d = np.hypot(X - x, Y - y) - r
        if i:
            tx, ty = x - P[i - 1][0], y - P[i - 1][1]
            l = math.hypot(tx, ty) + 1e-9
            nx, ny = -ty / l, tx / l
            if nx * LIGHT[0] + ny * LIGHT[1] > 0:
                nx, ny = -nx, -ny
            s = ((X - x) * nx + (Y - y) * ny) / r
            q = d < best
            side = np.where(q, s, side)
            at = np.where(q, t * T, at)
        best = np.minimum(best, d)
    return best < 0, side, at


# 每丛：几根藤（四个控制点、根粗、从第几格开始长）；坐标以根为原点、y 往上为负。都往右外侧倒，互相交叉，末了打弯（往左倒 = 左右翻）
SPROUTS = [
    [((0, 0), (2, -14), (15, -20), (9, -32), 2.6, 0, 3.6), ((-2, 0), (-7, -10), (5, -20), (-3, -28), 2.1, 0, -3.4)],
    [((1, 0), (-7, -14), (9, -24), (2, -36), 2.6, 0, -3.8), ((3, 0), (9, -4), (14, -10), (10, -20), 1.9, 1, 2.8)],
    [((-1, 0), (8, -12), (-4, -24), (7, -32), 2.4, 0, 3.4), ((1, 0), (12, -8), (9, -18), (15, -23), 2.0, 0, 2.8)],
]
THICKS = [
    [((0, 0), (0, -22), (30, -22), (15, -47), 3.4, 0, -4.2), ((-3, 0), (-13, -18), (16, -33), (-3, -43), 2.8, 0, -3.8), ((3, 0), (15, -3), (30, -9), (23, -25), 2.3, 1, 3.2)],
    [((0, 0), (-12, -20), (19, -32), (0, -48), 3.4, 0, -4.2), ((3, 0), (18, -10), (3, -30), (19, -41), 2.7, 0, 3.8), ((-3, 0), (-16, -4), (-7, -23), (-16, -27), 2.2, 1, -3.2)],
    [((-2, 0), (-19, -12), (-2, -31), (-19, -42), 3.0, 0, -3.8), ((2, 0), (20, -10), (1, -31), (16, -48), 3.2, 0, 4.2), ((0, 0), (7, -12), (-7, -22), (0, -29), 2.2, 1, -2.4)],
]
THICK_X = [21, 28, 30]                                         # 根在格子里的横坐标（will_canon.gd 的 THICK_X 同一张表）


def clump(w, h, bx, up, L, f, seed, half):
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    gy = h - up
    T = [0.34, 0.68, 0.93, 1.0][f]
    for p0, p1, p2, p3, r, late, curl in L:
        tt = T if late == 0 else max(0.0, (T - 0.40) / 0.60)
        if tt <= 0.05:
            continue
        P = [(bx + x, gy + y) for x, y in (p0, p1, p2, p3)]
        dark, _, _ = stem(X, Y, P, r + 1.0, 1.9, tt, curl)
        m[dark & (m > 0)] = 5                                  # 后头的藤在交叉处被压出一道暗边
        a, s, t = stem(X, Y, P, r, 1.0, tt, curl)
        bark(m, a, s, t, True, 1, 15.0 if r > 2.4 else 0)
        m[a & (t > 0.90 * tt) & (tt > 0.8) & (s < 0.3)] = 1
    m[Y > gy + 1] = 0
    return over(vote(m, w, h, BARK + [INK], 0.42, edge=INK, weight=[1.25, 1, 1, 1, 1]), mound(w, h, bx, gy + 1.5, half * [0.6, 0.85, 1.0, 1.0][f], 4.6, seed))


def sprout(i):
    """窜出地面的枝条（小丛）：三种，各四格长高"""
    k, f = divmod(i, 4)
    return clump(*CELLS["sprout"][2:4], CELLS["sprout"][2] / 2 - 4, 6.0, SPROUTS[k], f, 90 + k, 9.0)


def thick(i):
    """窜出地面的冻藤（大丛）：三种，各四格长高。依据：原作自然涌动起手，本体脚下窜起几根又长又滑的藤，往外倒、互相交叉、梢头打卷，高到本体一半"""
    k, f = divmod(i, 4)
    return clump(*CELLS["thick"][2:4], THICK_X[k], 6.0, THICKS[k], f, 97 + k, 13.0)


PALE = [(240, 246, 252), (190, 204, 226), (128, 146, 180), (44, 56, 86)]      # 缠人的藤结满了霜，比别的藤白
LOOPS = [(15.5, 5.0, 3.5, 0.16), (13.0, 4.4, 13.0, -0.30), (10.5, 3.6, 22.0, 0.26)]      # 每一圈：横、竖、离地多高、斜多少


def coil(f, back=False):
    """缠在身上的冻藤：两三圈细藤各斜各的，人还看得见；脚边堆着雪。前三格往上缠，第四格断开。back = 绕到身后的那半圈。
    依据：原作自然涌动缠住人以后，身上是几圈白细藤斜着绕，脚下一堆雪"""
    w, h = CELLS["coil"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    cx, gy = w / 2, h - 9.0
    for k, (rx, ry, up, sl) in enumerate(LOOPS):
        if f < 2 and k > f:
            continue
        a0, a1 = (math.pi - 0.02, math.tau + 0.02) if back else (-0.55, math.pi + 0.20)
        pts = [(cx + rx * math.cos(a), gy - up + ry * math.sin(a) - sl * rx * math.cos(a)) for a in np.linspace(a0, a1, 19)]
        body, dark, tone = np.zeros(X.shape, bool), np.zeros(X.shape, bool), np.zeros(X.shape)
        for j, (p, q) in enumerate(zip(pts, pts[1:])):
            if f == 3 and (j * 5 + k * 4) % 7 < 4:
                continue
            r = 1.05 if back else 1.25 - 0.4 * max(0.0, (j - 12) / 6)
            ins, sd, _ = seg_mat(X, Y, p, q, r, r, 0)
            tone = np.where(ins, sd, tone)
            body |= ins
            dark |= seg_mat(X, Y, p, q, r + 1.0, r + 1.0, 0)[0]
        m[dark & ~body] = 4
        m[body] = 2
        m[body & (tone < 0.25)] = 1
        if back:
            m[body] = 3
    im = vote(m, w, h, PALE, 0.42, edge=PALE[3], weight=[1.25, 1.1, 1, 1])
    if back or f == 3:
        return im
    for (x, y, x1, y1, x2, y2) in [(14.0, -5.0, 20, -7, 18.5, -13), (-12.5, -10.5, -18, -11, -18.5, -17), (9.0, -23.0, 14.0, -25, 13.0, -28.0)][:f + 1]:    # 甩在外头的梢
        q, t, _ = curve(X, Y, [(cx + x, gy + y), (cx + x1, gy + y1), (cx + x2, gy + y2)], 1.4, 0.4)
        z = np.zeros(X.shape, int)
        z[q] = 2
        z[q & (t > 0.3)] = 1
        im = over(vote(z, w, h, PALE, 0.42, edge=PALE[3]), im)
    return over(im, mound(w, h, cx, gy + 5.4, [13.0, 17.0, 18.5][f], 4.4, 260))


def splash(f):
    """缠住那一下贴着地溅开的冰：一根根冰刺朝外，长短、疏密都不一样，不连成圈；四格 = 迸出、撑开、离地飞、散（原作自然涌动缠住人那一刻脚下溅开一片亮青的冰）"""
    w, h = CELLS["splash"][2:4]
    X, Y = grid(w, h)
    cx, cy, gy = w / 2, h / 2 + 3, 0.40
    rng = np.random.default_rng(12)
    m, v = np.zeros(X.shape, int), np.full(X.shape, -9.0)
    n = 19
    for k in range(n):
        a = math.tau * (k + rng.uniform(-0.42, 0.42)) / n
        q, wd, skip = rng.uniform(0.55, 1.0), rng.uniform(1.5, 2.9), rng.random()
        if f == 3 and skip < 0.35:
            continue
        r0, r1 = [(6, 19), (13, 32), (22, 38), (31, 41)][f]
        dx, dy = math.cos(a), math.sin(a) * gy
        p, e = (cx + dx * r0, cy + dy * r0 - [0, 1, 2.5, 2][f]), (cx + dx * (r0 + (r1 - r0) * q), cy + dy * (r0 + (r1 - r0) * q) - [2, 4, 4, 2][f] * q)
        L = math.hypot(e[0] - p[0], e[1] - p[1])
        ux, uy = (e[0] - p[0]) / L, (e[1] - p[1]) / L
        s, b = ((X - p[0]) * ux + (Y - p[1]) * uy) / L, -(X - p[0]) * uy + (Y - p[1]) * ux
        ww = wd * [1.1, 1.0, 0.8, 0.5][f] * np.where(s < 0.3, 0.45 + 0.55 * s / 0.3 if f else 1.0, np.clip((1 - s) / 0.7, 0, 1))
        v = np.maximum(v, np.where((s > 0) & (s < 1), (ww - np.abs(b)) / 2.2, -9.0))
    if f < 2:
        D = np.hypot(X - cx, (Y - cy) / gy)
        A = np.arctan2((Y - cy) / gy, X - cx)
        R = [9.0, 17.0][f] * (1 + 0.10 * np.sin(A * 4 + 1) + 0.07 * np.sin(A * 7))
        v = np.maximum(v, np.where(D < R, 0.6 if f == 0 else np.where(D > R - 6 - 2 * np.sin(A * 3), 0.6, -9.0), -9.0))
    m[v > 0.0] = 3
    m[v > 0.20] = 2
    m[v > [0.34, 0.42, 0.55, 0.7][f]] = 1
    return vote(m, w, h, [(255, 255, 255), (178, 232, 246), (92, 172, 212)], 0.36, edge=(40, 84, 118) if f < 3 else None, weight=[1.3, 1, 0.9])


def crystal(m, X, Y, bx, by, ang, L, R, a=1, tip=0.70):
    """一根往上长的蓝冰刺：三个面，从 tip（0–1）那里开始收尖，尖上近白"""
    dx, dy = math.sin(ang), -math.cos(ang)
    u = ((X - bx) * dx + (Y - by) * dy) / L
    v = ((X - bx) * -dy + (Y - by) * dx) / R
    hw = np.where(u < tip, 0.82 + 0.18 * u / tip, np.clip((1 - u) / (1 - tip), 0, 1))
    q = (u > -0.05) & (u < 1.0) & (np.abs(v) < hw)
    m[q] = a + 1
    m[q & (v < -0.28 * hw)] = a + 2
    m[q & (v > 0.42 * hw)] = a
    m[q & (u > tip - 0.05) & (v < 0.35 * hw)] = a + 3
    m[q & (u > tip + 0.36 * (1 - tip))] = a + 4
    m[q & (np.abs(v + 0.62 * hw) < 0.16) & (u > 0.25)] = a + 4


def crys(i):
    """藤上长出来的冰刺簇（冰藤蔓行里沿藤往下长的那一簇簇）"""
    w, h = CELLS["crys"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    gy, bx = h - 6.0, w / 2
    for x, a, l, r in [[(-6, -36, 14, 2.8), (6.5, 32, 15, 3.0), (-1, -9, 24, 3.9)], [(-6.5, -28, 18, 3.2), (2.5, 9, 25, 3.8), (8, 44, 11, 2.4)],
                       [(6, 24, 20, 3.4), (-2.5, -13, 23, 3.8), (-9, -46, 11, 2.4)], [(0.5, 5, 25, 4.0), (-7, -26, 15, 2.9)]][i]:
        crystal(m, X, Y, bx + 0.8 * x, gy, math.radians(0.72 * a), l, r)      # 两边的不往外撇太开：升到一半时脚要还在雪堆里
    return over(vote(m, w, h, CRYS, 0.42, edge=INK, weight=[1, 1, 1, 1, 1.2]), mound(w, h, bx, gy + 1.0, 14.0, 4.6, 213 + 5 * i))


def root(i):
    """砸断的粗冰藤：从雪里拱出来、朝天折断的一截，断口参差，藤皮里头戳出几块有棱角的蓝冰（可以打的就是它）。第 1 格是剪影（描金边用）"""
    w, h = CELLS["root"][2:4]
    X, Y = grid(w, h)
    gy = h - 7.0
    back = np.zeros(X.shape, int)
    for pts, r0, curl in [([(14, gy), (9, 35), (15, 27), (12.5, 20)], 2.0, -3.2), ([(42, gy), (47, 35), (41, 28), (43.5, 21)], 1.9, 3.0)]:      # 旁边两根细的，梢上打卷
        a, q, t = stem(X, Y, pts, r0, r0 * 0.5, 1.0, curl)
        bark(back, a, q, t, True)
    # 主干：下粗上细，往右歪；顶上按一条锯齿线断开
    ang = math.radians(13)
    ux, uy = math.sin(ang), -math.cos(ang)
    U, V = (X - 25) * ux + (Y - gy - 2) * uy, (X - 25) * -uy + (Y - gy - 2) * ux
    V = V - 1.6 * np.sin(U * 0.16 + 0.4)
    r = np.interp(U, [0, 8, 20, 34], [11.5, 9.4, 8.6, 9.2])
    ks = np.linspace(-1.05, 1.05, 9)
    front = np.interp(V / r, ks, [27, 30.5, 24.5, 28.0, 22.5, 26.0, 21.5, 27.0, 23.0])                 # 朝人这半边皮断得矮
    rear = np.interp(V / r, ks, [28, 33.0, 29.5, 35.0, 31.0, 36.5, 30.5, 33.5, 25.0])                 # 后头那半边高
    m = back.copy()
    m[(np.abs(V) < r) & (U > 0) & (U < rear)] = 4                                                     # 断口里头：背光的藤芯
    ice = np.zeros(X.shape, int)
    for x, a, l, rr in ((-4.6, 1, 15, 2.7), (4.8, 27, 15, 2.8), (0.4, 13, 21, 3.6)):                   # 冰芯：三块，有棱角
        crystal(ice, X, Y, 25 + ux * 21 - uy * 0 + x, gy + 2 + uy * 21 + x * 0.22, math.radians(a), l, rr, a=1, tip=0.58)
    q = np.abs(V) < r
    skin = q & (U > 0) & (U < front)
    v = V / r
    body = np.zeros(X.shape, int)
    body[skin] = 2
    body[skin & (v < -0.42 - 0.2 * np.sin(U * 0.55))] = 1
    body[skin & (v > 0.30)] = 3
    body[skin & (v > 0.70)] = 4
    for k in (-0.30, 0.08, 0.46):                                                                     # 顺着身子拧着走的纹
        body[skin & (np.abs(v - k - 0.16 * np.sin(U * 0.24 + k * 7)) < 0.055)] = 4
    body[skin & (U > front - 1.3)] = 1                                                                # 断茬上一道白
    ims = [vote(m, w, h, BARK, 0.42, edge=INK), vote(ice, w, h, CRYS, 0.42, edge=INK, weight=[1, 1, 1, 1, 1.2]), vote(body, w, h, BARK, 0.42, edge=INK)]
    a, q, t = stem(X, Y, [(38, gy + 2), (36, 30), (20, 33), (13, 22)], 2.7, 1.6, 1.0, 2.6)               # 一根细藤从前面绕过去
    m = np.zeros(X.shape, int)
    bark(m, a, q, t, True)
    ims.append(vote(m, w, h, BARK, 0.42, edge=INK))
    im = over(*ims, mound(w, h, w / 2 - 1, gy + 2.6, 24.0, 6.8, 271))
    return rim(im) if i == 1 else im


def stick(i):
    """炸断的一截藤：两头是参差的断茬，中间一道弯；前 8 格粗、后 8 格细，八个方向（再转半圈用同一张）"""
    w, h = CELLS["stick"][2:4]
    X, Y = grid(w, h)
    v, k = divmod(i, 8)
    a = math.pi / 8 * k
    x, y = (X - w / 2) * math.cos(a) + (Y - h / 2) * math.sin(a), -(X - w / 2) * math.sin(a) + (Y - h / 2) * math.cos(a)
    sg = 1 if -math.sin(a) * LIGHT[0] + math.cos(a) * LIGHT[1] < 0 else -1                             # y 往哪边是背光
    L, r = [10.6, 8.2][v], [3.5, 2.3][v]
    s = (y - [1.7, -1.4][v] * np.cos(x / L * 1.5)) / r * sg
    ks = np.linspace(-1.05, 1.05, 6)
    e0, e1 = np.interp(s, ks, np.array([6.5, 4.0, 0.0, 1.6, 4.6, 7.5]) * [1, 0.7][v]), np.interp(s, ks, np.array([2.4, 0.4, 3.0, 0.8, 2.6, 4.2]) * [1, 0.7][v])
    a = (np.abs(s) < 1) & (x > -L + e0) & (x < L - e1)
    m = np.zeros(X.shape, int)
    bark(m, a, s, (x + L) / (2 * L), True, 1, 9.0 if v == 0 else 0)
    m[a & (x > L - e1 - 1.1) & (s < 0.2)] = 1
    return vote(m, w, h, BARK, 0.42, edge=INK)


def heap_c(i):
    """冰刺簇脚下那堆雪，单独一件：冰刺升降的时候压在切口前头。和 crys 里的一模一样"""
    w, h = CELLS["crys"][2:4]
    return mound(w, h, w / 2, h - 5.0, 14.0, 4.6, 213 + 5 * i)[h - CELLS["heap_c"][3]:]


def heap_p(i):
    """冰峰脚下那堆雪，同上"""
    w, h = CELLS["peak"][2:4]
    return mound(w, h, w / 2, h - 7.4, 20.0, 7.4, 840 + i)[h - CELLS["heap_p"][3]:]


def peak(i):
    """冰峰：从地底下捅出来的一丛蓝冰刺，往四面张开，根上堆着雪。依据：原作本体身上扎出来的蓝冰刺；地里长出来的都是这种蓝冰，黑根亮尖的只从天上落"""
    w, h = CELLS["peak"][2:4]
    X, Y = grid(w, h)
    gy, bx = h - 9.0, w / 2
    L = [[(-10, -52, 22, 3.2), (11, 46, 25, 3.4), (-6, -24, 38, 4.4), (8, 21, 34, 4.2), (0, 3, 54, 5.6)],
         [(12, 55, 20, 3.0), (-11, -40, 28, 3.6), (7, 26, 43, 4.8), (-5, -14, 36, 4.2), (2, 7, 52, 5.4)],
         [(-12, -58, 18, 3.0), (9, 34, 32, 3.8), (-8, -30, 41, 4.6), (4, 14, 40, 4.4), (-2, -6, 53, 5.6)],
         [(11, 48, 24, 3.2), (-10, -46, 26, 3.4), (6, 18, 45, 4.8), (-6, -20, 33, 4.0), (0, -2, 56, 5.4)]][i]
    im = np.zeros((h, w, 4), np.uint8)
    for x, a, ln, r in L:
        m = np.zeros(X.shape, int)
        crystal(m, X, Y, bx + x * 0.7, gy + 2, math.radians(a), ln, r, tip=0.56)
        m[Y > gy + 1] = 0
        im = over(im, vote(m, w, h, CRYS, 0.42, edge=INK, weight=[1, 1, 1, 1, 1.2]))
    return over(im, mound(w, h, bx, gy + 1.6, 20.0, 7.4, 840 + i))


def burrow(_i):
    """冻藤从雪底下钻出来的口：雪拱起来裂开一道黑缝"""
    w, h = CELLS["burrow"][2:4]
    X, Y = grid(w, h)
    cx, cy = w / 2, h - 13.0
    im = mound(w, h, cx, cy + 1.0, 24.0, 10.0, 290)
    A = np.arctan2((Y - cy) * 1.9, X - cx)
    d = np.hypot(X - cx, (Y - cy) * 1.9) / (11.5 * (1 + 0.16 * np.sin(A * 5 + 1) + 0.10 * np.sin(A * 3)))
    m = np.where(d < 1.18, 2, 0)
    m[d < 1.0] = 1
    im = over(im, vote(m, w, h, [(18, 26, 44), DRIFT[4]], 0.5, edge=None))
    return over(im, mound(w, h, cx - 3, cy + 8.0, 17.0, 4.6, 293))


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


HEAP = 60.0                                                    # 雪团往后退多远接上下一圈


def heap(seed, n, gap, r0, r1, wide=40.0, per=HEAP):
    """在 道宽 × 一圈 里撒 n 团雪，互相离开 gap，前后能接：[横向 -1–1, 离脚下多远, 半径, 种子, 0–1]"""
    rng = np.random.default_rng(seed)
    L = []
    for _ in range(9000):
        u, t = rng.uniform(-1, 1), rng.uniform(0, per)
        if len(L) < n and all(math.hypot((u - a[0]) * wide, min(abs(t - a[1]), per - abs(t - a[1])) * 1.15) >= gap for a in L):
            L.append((u, t, rng.uniform(r0, r1), int(rng.integers(1, 999)), rng.uniform(0, 1)))
    return L


def slide(i):
    """雪崩：一整股雪顺着道冲下来。前脸一排翻滚的雪团，和判定一样宽；中间一长段是实的（相邻两道前后差 186 像素，并排能搭上），
    后面的雪越铺越薄，断成一片一片落在地上。六格一圈：雪团在脚下鼓出来、往后退（前沿跑得比后头快）；脚下那一排只上下翻，前沿总是满的"""
    w, h = CELLS["slide"][2:4]
    D = Drift(w, h, True)
    foot, hw = h - 8.0, 43.0                                   # 脚下 = 判定的前沿；半宽 = 雪道的一半（520 × 2 / 6 / 2 世界像素）
    long = h - 176.0                                           # 中间那一段拉长多少
    S = lambda t: np.where(t < 56, t, np.maximum(56.0, t - long))              # 拉长的一段都当离脚下 56 的地方画
    WIDE = ([0, 10, 34, 80, 120, 170], [40, 42.5, hw, 41, 37, 31])
    half = lambda t: float(np.interp(S(t), *WIDE)) + 1.2 * math.sin(t * 0.11)
    bow = lambda u, t: 6.0 * np.abs(u) ** 2.4 * np.clip(1 - t / 50, 0, 1)      # 中间往前鼓
    back = (i / 6 - 1) * HEAP
    calm = lambda t: float(np.interp(t, [26, 60, 56 + long, 84 + long], [0, 1, 1, 0]))                 # 前脸是翻滚的，身子平下来、顺着往后拉长
    for lap in range(-1, 6):
        for u, t, r, sd, rnd in heap(31, 26, 9, 4.5, 9.5):     # 落在后头的雪：扁扁一片一片，越往后越小、越稀
            t += lap * HEAP + back
            q = float(S(t))
            if 40 <= t and q <= 158 and rnd >= (q - 74) / 92:
                r *= np.interp(q, [40, 84, 158], [1.15, 0.9, 0.34])
                D.drop(w / 2 + u * (half(t) - r * 0.8), foot - t, r, 0.0, sd, 0.30, 0.0, flat=0.62)
    for L, k, lift in ((heap(8, 10, 18, 15, 20), 0.62, 0.0), (heap(5, 24, 10, 6.5, 10), 0.55, 5.5)):   # 大团，再压一层小团
        for lap in range(-1, 6):
            for u, t, r, sd, _ in L:
                t += lap * HEAP + back
                q = float(S(t))
                if -4 <= t and q <= 104:
                    r *= np.interp(q, [-4, 4, 22, 62, 104], [0.42, 0.68, 1.0, 0.84, 0.40])
                    c = calm(t)
                    D.drop(w / 2 + u * (half(t) - r * 0.94), foot - t - bow(u, t) - r * 0.35, r, np.interp(q, [0, 20, 60, 104], [0.0, 0.15, 0.45, 0.30]) + 0.9 * c, sd, k * np.interp(q, [40, 104], [1.0, 0.5]) * (1 - 0.45 * c), lift * min(1.0, r / 7) * (1 - 0.6 * c), flat=np.interp(q, [30, 104], [0.88, 0.68]))
    for j in range(9):                                         # 脚下那一排，大小不一，两头的小
        u, ph = -1 + 2 * (j + 0.5) / 9 + 0.05 * math.sin(j * 2.3), math.tau * (i / 6 + j * 0.37)
        r = [5.2, 8.6, 6.0, 9.4, 6.6, 8.2, 9.6, 6.4, 5.4][j] * (1 + 0.13 * math.sin(ph))
        D.drop(w / 2 + u * (hw - 1.5), foot - 4.5 - bow(u, 0) - 1.8 * math.sin(ph + 1.0), r, 0.0, 40 + 13 * j, 1.0, 2.0 + 3.0 * (j % 2))
    u = (D.X - w / 2) / hw
    t = foot - D.Y - bow(np.clip(u, -1, 1), foot - D.Y)
    q = S(t)
    wide = np.interp(q, *WIDE)
    D.M |= (t > 4) & (t < 62 + long + 4 * np.sin(u * 9)) & (np.abs(u) * hw < wide - 13 + 3 * np.sin(t * 0.33 + np.sign(u)))   # 中间是实的，团和团之间不漏地面
    ridge = 0.80 * np.interp(q, [0, 3, 9, 20, 34, 80, 150], [0, 10, 20, 28, 30, 18, 4]) * np.sqrt(np.clip(1 - (u * hw / (wide + 3)) ** 2, 0, 1))      # 前脸陡，往后慢慢低下去
    im = vote(D.tones(ridge, np.interp(q, [0, 8, 20, 40, 90, 120, 170], [0.17, 0.10, 0.03, 0.05, 0.02, -0.10, -0.24])), w, h, DRIFT, 0.5, edge=None)
    ring, row = side_ring(im), np.arange(h)[:, None] * np.ones((1, w))      # 两侧和脚下勾边，越往后越浅，尾巴不勾
    im[ring & (row > h - 40)] = (*SNOW_INK, 255)
    im[ring & (row <= h - 40) & (row > h - 96 - long)] = (*DRIFT[4], 255)
    return im


def seam(i):
    """并排两道雪崩中间那条缝上盖的一片雪：和雪崩的身子一样的雪，不描边，盖上去两道就并成一整股；下沿是后一道前脸的高度"""
    w, h = CELLS["seam"][2:4]
    D = Drift(w, h, True)
    foot = h - 5.0
    half = lambda t: float(np.interp(t, [-4, 6, 24, 56, 84], [8, 16, 20, 16, 7]))
    back = (i / 5 - 1) * HEAP
    for L, k in ((heap(57, 4, 15, 12, 17, wide=18.0), 0.32), (heap(63, 5, 10, 6, 9, wide=18.0), 0.28)):
        for lap in range(-1, 4):
            for u, t, r, sd, _ in L:
                t += lap * HEAP + back
                if 2 <= t <= 80:
                    r *= np.interp(t, [2, 10, 50, 80], [0.5, 1.0, 0.95, 0.35])
                    D.drop(w / 2 + u * max(1.0, half(t) - r * 0.7), foot - t, r, np.interp(t, [0, 40], [0.2, 0.9]), sd, k, 0.0, flat=0.85)
    t = foot - D.Y
    return vote(D.tones(np.interp(t, [0, 12, 60, 86], [2, 8, 9, 2]), np.interp(t, [0, 10, 40, 80], [0.10, 0.03, 0.04, 0.0])), w, h, DRIFT, 0.5, edge=None)


def rut(i):
    """雪崩冲过的道：中间刮平了，雪往两边推成东一座西一座的矮雪堆，大小不一；上下能接，三种轮着铺"""
    w, h = CELLS["rut"][2:4]
    rng = np.random.default_rng(650 + i)
    put = []
    for sg, n in ((-1, [2, 3, 1][i]), (1, [2, 1, 3][i])):
        y = rng.uniform(0, h)
        for k in range(n):
            half = rng.uniform(7.0, 17.0)
            put.append((w / 2 + sg * (w / 2 - half - 1.5 - rng.uniform(0, 5)), y % h, half, half * rng.uniform(0.30, 0.38) + 1.6))
            y += h / n * rng.uniform(0.75, 1.2)
    for k in range([3, 2, 4][i]):
        put.append((w / 2 + rng.uniform(-0.5, 0.5) * w / 2, rng.uniform(0, h), rng.uniform(4.0, 8.0), rng.uniform(2.6, 3.8)))
    ims = []
    for x, y, half, up in sorted(((x, y + lap * h, a, b) for x, y, a, b in put for lap in (-1, 0, 1)), key=lambda q: q[1]):
        if -8 < y < h + 12:
            ims.append(mound(w, h, x, y, half, up, int(x * 7 + (y % h) * 3)))
    return over(*ims)


WAVE_FOOT = 20.0                                               # 浪脚在格子中心往前多少（美术格）


def wave(i, f):
    """枝条在雪底下往前拱，掀起来的一段雪浪。i = 往哪推：0 正南、4 正东、8 正北，22.5 度一格（往西的左右翻）；三格一圈。
    前脸是翻滚的雪团，往后拖着雪；段和段叠在一起接成一整道，所以两头不勾边，只勾浪脚。
    依据：原作自然涌动起手那一下，本体脚下的雪被顶开，一片白扑出来，碎雪块往外飞，随后银灰的枝条窜出来"""
    w, h = CELLS["wave_a"][2:4]
    D = Drift(w, h)
    a = math.radians(90 - 22.5 * i)
    dx, dy = math.cos(a), math.sin(a)
    fx, fy = w / 2 + dx * WAVE_FOOT, h / 2 + dy * WAVE_FOOT + 3.0
    hw, per = 19.0, 34.0
    P = lambda u, t: (fx - dx * t - dy * u, fy - dy * t + dx * u)              # 横着偏 u、离脚下 t
    bk, back = a + math.pi, (f / 3 - 1) * per
    for lap in range(-1, 3):
        for u, t, r, sd, rnd in heap(61 + i, 12, 5.5, 2.4, 4.6, 18, per):      # 落在后头的散雪
            t += lap * per + back
            if 14 <= t <= 42 and rnd >= (t - 22) / 24:
                D.drop(*P(u * hw, t), r * np.interp(t, [14, 42], [1.1, 0.5]), 0.5, sd, 0.8, 0.5, bk)
    for L, k, lift in ((heap(23 + i, 5, 11, 9, 13, 18, per), 0.66, 0.0), (heap(47 + i, 11, 7, 4.2, 7.5, 18, per), 0.62, 4.5)):
        for lap in range(-1, 3):
            for u, t, r, sd, rnd in L:
                t += lap * per + back
                if -3 <= t <= 25:
                    r *= np.interp(t, [-3, 3, 11, 25], [0.42, 0.75, 1.0, 0.5])
                    x, y = P(u * (hw - r * 0.5), t)
                    D.drop(x, y - r * 0.45 - np.interp(t, [0, 9, 25], [0, 6, 0]), r, np.interp(t, [0, 12, 25], [0.0, 0.1, 0.7]), sd, k, lift * min(1.0, r / 5), bk)
    for j in range(6):                                         # 浪脚那一排，大小不一，只上下翻
        u, ph = (-1 + 2 * (j + 0.5) / 6) * (hw - 1), math.tau * (f / 3 + j * 0.37)
        D.drop(*P(u, 2.6 + 2.2 * math.sin(ph + 1.0) + 1.5 * math.sin(j * 2.1 + i)), [6.6, 3.8, 5.4, 4.2, 6.0, 3.6][(j + i) % 6] * (1 + 0.15 * math.sin(ph)), 0.0, 40 + 13 * j + i, 0.85, 2.5 + 1.5 * (j % 2))
    t = (fx - D.X) * dx + (fy - D.Y) * dy
    u = (D.Y - fy) * dx - (D.X - fx) * dy
    D.M |= (t > 3) & (t < 16 + 2 * np.sin(u * 0.6 + f * 2)) & (np.abs(u) < hw - 6 + 2.5 * np.sin(t * 0.8 + i))      # 团和团之间补实，边上不齐
    ridge = 0.8 * np.interp(t, [-6, 0, 5, 12, 20, 40], [0, 2, 8, 14, 11, 1])
    im = vote(D.tones(ridge, np.interp(t, [0, 6, 14, 26, 42], [-0.05, -0.03, 0.02, -0.06, -0.34])), w, h, DRIFT, 0.5, edge=None)
    al = np.pad(im[:, :, 3] > 0, 1)
    ring = (al[1:-1, :-2] | al[1:-1, 2:] | al[:-2, 1:-1] | al[2:, 1:-1]) & ~al[1:-1, 1:-1]
    y, x = np.mgrid[0:h, 0:w] + 0.5
    tt, uu = (fx - x) * dx + (fy - y) * dy, (y - fy) * dx - (x - fx) * dy
    im[ring & (tt < 3) & (np.abs(uu) < hw + 1)] = (*SNOW_INK, 255)
    return im


def puff(i):
    """贴着地往四周散开的一圈雪沫：两种撒法，各六格 = 鼓起、铺开、散成几团、剩几点"""
    w, h = CELLS["puff"][2:4]
    D = Drift(w, h)
    v, f = divmod(i, 6)
    rng = np.random.default_rng(400 + v)
    cx, gy = w / 2, h - 11.0
    R, r0, up = [6, 12, 17.5, 22, 25, 27][f], [6.5, 8.0, 7.4, 5.4, 3.6, 2.2][f], [2, 5, 6, 5, 3.5, 2.5][f]
    n = 9 + v
    for k in range(n):
        a = math.tau * (k + rng.uniform(-0.32, 0.32)) / n
        q, r, sd, cut = rng.uniform(0.72, 1.14), rng.uniform(0.62, 1.25), int(rng.integers(1, 999)), rng.random()
        if f >= 3 and cut < [0.10, 0.30, 0.52][f - 3]:
            continue
        x, y = cx + math.cos(a) * R * q, gy + math.sin(a) * R * q * 0.40
        D.drop(x, y - up * rng.uniform(0.4, 1.2), r0 * r, [0, 0.1, 0.35, 0.6, 0.6, 0.4][f], sd, 0.62, 0.0, a + math.pi)
    if f < 3:
        for k in range(4):
            D.drop(cx + rng.uniform(-7, 7), gy - rng.uniform(1, 7) - f, [6.5, 8.0, 5.0][f] * rng.uniform(0.8, 1.1), 0.0, 31 * k + v, 0.6, 2.0)
    return vote(D.tones(0.0, [0.04, 0.02, 0.0, -0.05, -0.12, -0.20][f]), w, h, DRIFT, 0.46, edge=None)


def plume(i):
    """往上冲起来的一股雪：底下是一整堆，越往上越碎、越小，到顶散成几块（一根根尖的像火苗，一根根圆头的像棍子，都不要）；
    两种撒法，各六格 = 拱起、冲起、到顶、断开、往下落、剩几点"""
    w, h = CELLS["plume"][2:4]
    D = Drift(w, h)
    v, f = divmod(i, 6)
    rng = np.random.default_rng(431 + v)
    cx, gy = w / 2, h - 8.0
    for k in range(34):
        t = (k + rng.uniform(0, 1)) / 34                       # 0 脚下 → 1 顶上
        u, r, sd, cut, z = rng.uniform(-1, 1), rng.uniform(0.75, 1.3), int(rng.integers(1, 999)), rng.random(), rng.uniform(0.75, 1.1)
        top = 41 * (1 - 0.45 * u * u) * z
        y = t ** 0.9 * top * [0.26, 0.68, 0.96, 1.02, 0.96, 0.84][f] - [0, 0, 0, 1, 5, 9][f] * (0.4 + t)
        x = u * (9 + 13 * t) * [0.75, 0.95, 1.0, 1.08, 1.15, 1.2][f]
        rr = r * (6.4 * (1 - t) ** 0.8 + 1.5) * [0.85, 1.0, 0.86, 0.60, 0.40, 0.28][f]
        if f >= 2 and cut < [0.10 + 0.25 * t, 0.42, 0.62, 0.80][f - 2] or y < 0:
            continue
        D.drop(cx + x, gy - y, rr, 0.25 if f < 3 else 0.0, sd, 0.64, 1.5 * (1 - t), math.radians(90 - u * 40))
    if f < 4:
        for k in range(6):
            u = -1 + 2 * (k + 0.5) / 6
            D.drop(cx + u * [8, 12, 14, 15][f], gy - rng.uniform(0.5, 3.0), [5.4, 6.2, 5.0, 3.0][f] * rng.uniform(0.75, 1.15), 0.0, 17 * k + v, 0.62, 1.5)
    return vote(D.tones(0.0, [0.05, 0.03, 0.0, -0.05, -0.12, -0.18][f]), w, h, DRIFT, 0.46, edge=None)


def spill(i):
    """浪塌下来、树砸下来以后铺在地上的碎雪：扁的一片，四周零零散散"""
    w, h = CELLS["spill"][2:4]
    D = Drift(w, h)
    rng = np.random.default_rng(470 + i)
    for k in range(26):
        a, q = rng.uniform(0, math.tau), rng.uniform(0, 1) ** 0.7
        D.drop(w / 2 + math.cos(a) * q * (w / 2 - 6), h / 2 + math.sin(a) * q * (h / 2 - 5), rng.uniform(2.2, 6.2) * (1.15 - 0.72 * q), 0.0, int(rng.integers(1, 999)), 0.34, 0.0, flat=0.55)
    return vote(D.tones(0.0, -0.06), w, h, DRIFT, 0.5, edge=None)


def gust(i):
    """寒息里被吹着走的几道雪丝：细，两头收尖，带一点弯，淡冰蓝。五个方向（0、22.5、45、67.5、90 度），其余左右上下翻；各两种撒法"""
    w, h = CELLS["gust"][2:4]
    X, Y = grid(w, h)
    k, v = i % 5, i // 5
    a = math.radians(22.5 * k)
    x, y = (X - w / 2) * math.cos(a) + (Y - h / 2) * math.sin(a), -(X - w / 2) * math.sin(a) + (Y - h / 2) * math.cos(a)
    m = np.zeros(X.shape, int)
    rng = np.random.default_rng(912 + v)
    put = []
    while len(put) < 4:
        ln = [38.0, 27.0, 32.0, 21.0][len(put)]
        q = (rng.normal(0, 9) - ln / 2, rng.normal(0, 13), ln, rng.uniform(1.6, 3.4) * (1 if len(put) % 2 else -1))
        if max(math.hypot(q[0], q[1]), math.hypot(q[0] + ln, q[1])) > 28 or any(abs(q[1] - o[1]) < 7.5 for o in put):
            continue
        put.append(q)
    for x0, y0, ln, bend in put:
        u = np.clip((x - x0) / ln, 0, 1)
        t = (0.62 + ln * 0.016) * np.sin(math.pi * u ** 0.8) ** 0.75
        q = (x > x0) & (x < x0 + ln) & (np.abs(y - y0 - bend * np.sin(math.pi * u)) < t)
        m[q] = 2
        m[q & (u > 0.38) & (u < 0.86)] = 1
    return vote(m, w, h, [(238, 246, 255), (178, 206, 236)], 0.34, edge=None)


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


def wind(f):
    """绕身的寒风：本体旁边一弯往上卷的风，几道粗细不一、两头收尖的白气叠成一个月牙；五格一圈往上走。这是右边那一弯，左边 = 左右翻。
    依据：录像里它半血以后身子两侧卷着的灰白弯风"""
    w, h = CELLS["wind"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    cx, cy = -8.0, h * 0.52
    A = np.degrees(np.arctan2(Y - cy, (X - cx) * 0.92))
    R = np.hypot((X - cx) * 0.92, Y - cy)
    rng = np.random.default_rng(26)
    for k in range(5):
        r0, ln, th, ph = [47.0, 42.5, 38.0, 44.5, 34.5][k], rng.uniform(44, 74), [2.7, 2.1, 1.6, 1.3, 1.3][k], (k * 0.37 + f / 5.0) % 1.0
        a1 = 72 - 150 * ph                                     # 风头在哪（下 → 上）
        u = (a1 + ln - A) / ln                                 # 0 = 尾，1 = 头
        t = th * np.clip(np.sin(math.pi * np.clip(u, 0, 1)) ** 0.8, 0, 1) * min(1.0, 4.0 * ph + 0.2, 4.5 * (1 - ph) + 0.2)
        q = (u > 0) & (u < 1) & (np.abs(R - r0 - 2.0 * np.sin(u * 4 + k)) < t) & (np.abs(A) < 82)
        m[q] = 2
        m[q & (u > 0.34) & (R - r0 - 2.0 * np.sin(u * 4 + k) < 0.25 * t)] = 1
    return vote(m, w, h, [(232, 242, 254), (164, 192, 226)], 0.40, edge=None)


def gaze(i):
    """目光落在地上那一段：中间一道实的白光，两边是一根根长短不一、两头收尖的光条，靠边稀、漏着地面；上下能接。
    六格 = 大亮两种撒法、收窄两种、只剩中间一道、碎成光点"""
    w, h = CELLS["gaze"][2:4]
    X, Y = grid(w, h)
    rng = np.random.default_rng(40 + i)
    core, out, n = [(17, 55, 17), (17, 55, 17), (10, 33, 10), (10, 33, 10), (5.5, 12, 3), (0, 14, 9)][i]
    m = np.zeros(X.shape, int)

    def put(x0, y0, ln, r, tone):
        dy = np.abs((Y - y0 + h / 2) % h - h / 2) / ln
        rr = r * np.clip(1 - dy ** 1.7, 0, 1)
        q = np.abs(X - x0) < rr
        m[q & ((m == 0) | (m > tone))] = tone
    if core:
        t = Y / h * math.tau
        e = core * (1 + 0.10 * np.sin(t + i) + 0.07 * np.sin(2 * t + 2 * i))
        d = np.abs(X - w / 2 - 0.8 * np.sin(t + 1))
        m[d < e] = 2
        m[d < e * 0.62] = 1
    for k in range(n):
        u = (k // 2 + rng.uniform(0.15, 0.85)) / max(1, n // 2) * (1 if k % 2 else -1)
        x0 = w / 2 + u * (out - core) + math.copysign(core * 0.9, u)
        z = 1 - abs(u)
        if i == 5:
            put(x0, rng.uniform(0, h), rng.uniform(2.0, 4.5), rng.uniform(0.7, 1.3), 1)
        else:
            put(x0, rng.uniform(0, h), rng.uniform(12, 20) + 12 * z, rng.uniform(1.3, 2.2) + 2.6 * z, 2 if z > 0.45 else 3)
            if z > 0.35:
                put(x0, rng.uniform(0, h), 9 + 8 * z, 0.7 + 1.3 * z, 1)
    return vote(m, w, h, [(255, 255, 255), (206, 232, 254), (142, 190, 236)], 0.42, edge=None)


SETS = {"spear_l": lambda i: spear("l", i), "spear_m": lambda i: spear("m", i), "spear_s": lambda i: spear("s", i), "chip": chip, "lump": lump, "eye": eye, "flare": flare, "stake": stake,
        "hit": hit, "vine_o": lambda i: vine(i, True), "vine_b": lambda i: vine(i, False), "fat_o": lambda i: vine(i + 32, True), "fat_b": lambda i: vine(i + 32, False), "tip_o": lambda i: tip(i, True), "tip_b": lambda i: tip(i, False), "twig": twig,
        "sprout": sprout, "coil": coil, "coil_b": lambda i: coil(2, True), "coil_w": lambda i: rim(coil(2)), "splash": splash, "rut": rut, "seam": seam, "crys": crys, "root": root, "peak": peak, "burrow": burrow, "thick": thick, "wind": wind, "gaze": gaze,
        "wave_a": lambda i: wave(i, 0), "wave_b": lambda i: wave(i, 1), "wave_c": lambda i: wave(i, 2), "gust": gust, "felled": felled, "slide": slide,
        "puff": puff, "plume": plume, "spill": spill, "stick": stick, "heap_c": heap_c, "heap_p": heap_p}


def straight(im):
    """雪的外形上最长的一条直边（上下或左右）有几格"""
    best = 0
    for M in (im[:, :, 3] > 0, im[:, :, 3].T > 0):
        d = np.diff(np.pad(M, 1).astype(int), axis=1)
        for x in range(d.shape[1]):
            run = 0
            for y in range(1, d.shape[0]):
                run = run + 1 if d[y, x] and d[y, x] == d[y - 1, x] else int(d[y, x] != 0)
                best = max(best, run)
    return best


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--preview", default="", help="另存一张 3 倍放大的预览")
    ap.add_argument("--only", default="", help="只烘这几件（逗号隔开），配 --preview 看")
    ap.add_argument("--k", type=int, default=3)
    ap.add_argument("--out", default="", help="整张存到别处看看，不动游戏里那张，也不核对格子表")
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
            if name != "gaze" and (al[:, 0].any() or al[:, -1].any() or al[0].any() or al[-1].any()):
                print("  %s 第 %d 格贴边" % (name, i))
            if name in ("puff", "plume", "wave_a", "wave_b", "wave_c", "slide", "spill", "rut", "seam") and straight(im) >= 8:
                print("  %s 第 %d 格有一条 %d 格的直边" % (name, i, straight(im)))
    if a.preview:
        ys, xs = np.where(sheet[:, :, 3] > 0)
        im = Image.new("RGBA", SIZE, (168, 178, 190, 255))
        im.alpha_composite(Image.fromarray(sheet, "RGBA"))
        im = im.crop((0, max(0, ys.min() - 2), min(SIZE[0], xs.max() + 3), ys.max() + 3))
        im.resize((im.width * a.k, im.height * a.k), Image.NEAREST).convert("RGB").save(a.preview)
    if only:
        return
    Image.fromarray(sheet, "RGBA").save(a.out or OUT, optimize=True)
    if a.out:
        return
    print("canon.png %d×%d，%d KB" % (*SIZE, os.path.getsize(OUT) // 1024))
    print("冰凌尖在格子里的位置 TIPS：", {k: [[round(x + L * math.sin(t)), round(y + L * math.cos(t))] for x, y, t, L, _ in (spear_geo(k[-1], i) for i in range(3))] for k in ("spear_l", "spear_m", "spear_s")})
    if os.path.exists(GD):
        src = open(GD, encoding="utf-8").read()
        for name, v in CELLS.items():
            q = re.search(r'"%s": \[([\d, ]+)\]' % name, src)
            assert q and [int(z) for z in q.group(1).split(",")] == v, "will_canon.gd 的 CELLS 里 %s 该是 %s" % (name, v)


if __name__ == "__main__":
    main()
