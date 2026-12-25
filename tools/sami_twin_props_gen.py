#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""双王照原作改用的小件（docs/448 §10.8，旋钮 boss/twin_canon），烘成一张图 game/themes/sami/fx/twin/props.png。

1 纹素 = 2 世界像素，硬边不透明，每件自带近黑描边。造型依据：
  哈兰的营旗  官方图「和约」（File:Mu'ahada_As-Sultan）右半边：灰钢三叉枪头，枪头下一束灰黑长鬃，一条细红带子随风飘。
  路加的营旗  同一张图左半边：细黑旗杆、小枪尖，一面黑旗，尾巴撕成两叉。
  四角星      同一张图里到处都是；原作路加每个技能预制体里都有 cross_star（黄 / 白 / 橙）。
  雷          原作征服落地 smkght_skill_end_01 的 thunder（白 / 红）。
  光柱        原作敕令落地的高光柱（docs/393 §10.4 的实机对照）。
  黑石、黑烟  原作征服落地 smkght_skill_end_04 的 dark rock（黑 / 白）、smoke（黑 / 白）。
  插地的兵器  原作骨骼里两个人各自的兵器（C_R_Weapon / C_Sword），竖直倒过来、尖没进地里。要重渲得有 build/prts_ref 里的原始骨骼
              （--arms）；平时直接用存好的 tools/sami_twin_arms/*.png。

每件在图里的位置写在 CELLS 里，跑完会核对 twin_canon.gd 的 CELLS，对不上就报错。
用法（仓库根目录）：py -3.12 tools/sami_twin_props_gen.py [--arms] [--preview 图片路径]
"""
import argparse, math, os, re, subprocess, sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "themes", "sami", "fx", "twin", "props.png")
GD = os.path.join(ROOT, "game", "themes", "sami", "mech", "twin_canon.gd")
ARMS = os.path.join(ROOT, "tools", "sami_twin_arms")
SS = 6
# 名字: [左, 上, 格宽, 格高, 格数]；一行横排
CELLS = {
    "khan_flag": [0, 0, 44, 84, 4],
    "luka_flag": [176, 0, 52, 84, 4],
    "star": [0, 84, 64, 72, 5],
    "spark": [320, 84, 26, 30, 4],
    "rock": [320, 114, 13, 13, 8],
    "flare": [320, 128, 44, 18, 2],
    "beam": [0, 156, 22, 64, 4],
    "bolt": [88, 156, 52, 112, 3],
    "smoke1": [244, 156, 40, 38, 6],
    "sand1": [244, 194, 40, 38, 6],
    "arms": [244, 232, 40, 74, 2],
    "smoke2": [0, 306, 40, 38, 6],
    "sand2": [240, 306, 40, 38, 6],
    "smoke3": [0, 344, 40, 38, 6],
    "sand3": [240, 344, 40, 38, 6],
}
SIZE = (484, 382)
EDGE = (18, 16, 20)


def grid(w, h):
    y, x = np.mgrid[0:h * SS, 0:w * SS]
    return (x + 0.5) / SS, (y + 0.5) / SS


def vote(mat, w, h, cols, need=0.42, edge=EDGE, weight=None):
    """每个美术像素里哪种材质最多就上哪种颜色；占不到 need 的留空；四周勾一圈近黑的边"""
    k = mat.reshape(h, SS, w, SS).transpose(0, 2, 1, 3).reshape(h, w, -1)
    n = np.stack([(k == m).mean(2) for m in range(len(cols) + 1)], 2)
    body = n[:, :, 1:].sum(2) >= need
    if weight is not None:
        n[:, :, 1:] *= np.array(weight)[None, None, :]
    pick = n[:, :, 1:].argmax(2)
    im = np.zeros((h, w, 4), np.uint8)
    for i, c in enumerate(cols):
        im[body & (pick == i)] = (*c, 255)
    if edge is not None:
        p = np.pad(body, 1)
        ring = (p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:]) & ~body
        im[ring] = (*edge, 255)
    return im


def curve(X, Y, pts, w0, w1):
    """沿贝塞尔曲线走的一条，宽从 w0 收到 w1；返回（在不在里面、走到哪一段 0–1、偏离中线多少）"""
    best = np.full(X.shape, 1e9)
    at = np.zeros(X.shape)
    side = np.zeros(X.shape)
    n = len(pts) - 1
    prev = None
    for t in np.linspace(0, 1, 90):
        c = [0.0, 0.0]
        for i, p in enumerate(pts):
            b = math.comb(n, i) * t ** i * (1 - t) ** (n - i)
            c[0] += b * p[0]
            c[1] += b * p[1]
        d = np.hypot(X - c[0], Y - c[1]) - (w0 + (w1 - w0) * t)
        if prev is not None:
            tx, ty = c[0] - prev[0], c[1] - prev[1]
            s = ((X - c[0]) * -ty + (Y - c[1]) * tx) / (math.hypot(tx, ty) + 1e-9)   # 顺着走的方向，左手边是负
            side = np.where(d < best, s, side)
        at = np.where(d < best, t, at)
        best = np.minimum(best, d)
        prev = c
    return best < 0, at, side


# ---- 营旗。脚在格子底边正中偏左（x = FX），风往右吹（时光之沙的风沙也往右走）
def khan_flag(f):
    w, h = CELLS["khan_flag"][2:4]
    X, Y = grid(w, h)
    fx = 15.0
    ph = math.tau * f / 4
    m = np.zeros(X.shape, int)
    # 材质 1 亮钢 2 钢 3 暗钢 4 杆 5 杆亮边 6 黑鬃 7 灰鬃 8 红带 9 暗红带
    for k in range(5):   # 鬃束：几缕火苗一样的长毛，根在枪头下，往风的方向卷
        u = k / 4.0
        s1 = math.sin(ph + k * 1.1) * 1.8
        s2 = math.sin(ph + k * 1.1 - 1.2) * 3.0
        ln = 15.0 + 6.0 * (k % 2) + 2.0 * u
        a, t, _ = curve(X, Y, [(fx - 1.6 + 3.0 * u, 27.0), (fx + 4 + 2 * u, 31.0 + 5 * u + s1), (fx + 0.55 * ln, 31 + 9 * u - s1), (fx + ln, 30.0 + 10.0 * u + s2)], 1.9, 0.25)
        m[a] = np.where(((t * 6 + k) % 2.0 < 0.8)[a] & (t > 0.12)[a], 7, 6)
    r1 = math.sin(ph + 0.6) * 2.4
    r2 = math.sin(ph - 1.4) * 4.0
    a, t, s = curve(X, Y, [(fx + 0.6, 29.0), (fx + 7, 38 + r1), (fx + 12, 27 - r1), (fx + 19, 42 + r2), (fx + 26, 34 + r2)], 0.95, 0.55)
    m[a] = np.where((s < 0)[a], 8, 9)
    pole = (np.abs(X - fx) < 1.0) & (Y > 24.0) & (Y < 83.0)
    m[pole] = 4
    m[pole & (X < fx - 0.1)] = 5
    # 三叉：中间一根直的，两边从杆头往外弯上去、尖再往外撇一点
    a = (np.abs(X - fx) < 1.25 * np.clip((Y - 2.0) / 9.0, 0, 1) + 0.12) & (Y > 2.0) & (Y < 25.0)
    m[a] = 2
    m[a & (X < fx - 0.15)] = 1
    for sg in (-1, 1):
        a, t, s = curve(X, Y, [(fx, 24.5), (fx + sg * 10.5, 25.0), (fx + sg * 6.4, 15.0), (fx + sg * 6.0, 10.0), (fx + sg * 10.0, 5.0)], 1.35, 0.25)
        m[a] = 2 if sg < 0 else 3
        m[a & ((X - fx) * sg > 6.4 + 0.5 * (Y > 12)) & (sg < 0)] = 1
    c = (np.abs(X - fx) < 2.4) & (np.abs(Y - 26.2) < 1.3)
    m[c] = 3
    m[c & (Y < 26.0)] = 2
    return vote(m, w, h, [(196, 196, 202), (132, 134, 142), (82, 82, 92), (46, 40, 42), (84, 74, 74), (34, 28, 32), (84, 78, 84), (206, 46, 22), (126, 18, 12)], 0.4, weight=[1.3, 1, 1, 1, 1, 1, 1, 1.5, 1.2])


def luka_flag(f):
    w, h = CELLS["luka_flag"][2:4]
    X, Y = grid(w, h)
    fx = 7.0
    ph = math.tau * f / 4
    m = np.zeros(X.shape, int)
    # 材质 1 旗黑 2 褶暗 3 褶亮 4 杆 5 杆亮边 6 枪尖 7 枪尖亮
    L = 40.0
    u = (X - fx) / L
    wave = np.sin(ph - u * 5.4) * (0.4 + 3.4 * u)
    droop = 7.5 * np.clip(u, 0, None) ** 1.4
    top = 10.5 + droop + wave
    bot = 30.5 + droop * 1.25 + np.sin(ph - u * 5.4 - 0.7) * (0.2 + 3.2 * u) - 2.5 * u
    mid = (top + bot) * 0.5
    # 尾巴撕成两叉：越靠中线剪得越深；上面那条长，下面那条短一截；断口毛
    jag = np.floor((Y * 1.3 + np.sin(Y * 2.1) * 1.2) % 3.0) * 0.022
    end = np.where(Y < mid, 1.0 - 0.9 * np.clip(1.0 - (mid - Y) / 6.0, 0, 1) * 0.36, 0.86 - 0.9 * np.clip(1.0 - (Y - mid) / 6.0, 0, 1) * 0.24) - jag
    cloth = (u > 0.0) & (u < end) & (Y > top) & (Y < bot)
    fold = np.cos(ph - u * 5.4 + 0.9 + (Y - top) * 0.05)
    m[cloth] = 1
    m[cloth & (fold < -0.55)] = 2
    m[cloth & (fold > 0.62)] = 3
    pole = (np.abs(X - fx) < 0.95) & (Y > 8.0) & (Y < 83.0)
    m[pole] = 4
    m[pole & (X < fx - 0.1)] = 5
    tip = np.abs(X - fx) < np.where(Y < 5.5, (Y - 1.4) * 0.5, (9.0 - Y) * 0.55 + 0.3)
    tip &= (Y > 1.4) & (Y < 9.4)
    m[tip] = 6
    m[tip & (X < fx - 0.1)] = 7
    return vote(m, w, h, [(38, 34, 42), (24, 21, 27), (66, 61, 72), (40, 33, 32), (86, 72, 62), (92, 90, 98), (176, 174, 180)], 0.42, weight=[1, 1.1, 1.1, 1, 1, 1, 1.2])


# ---- 四角星：四条边都往里凹；白心、金身、橙边
def star(cell, ry, rx, core, fat):
    w, h = CELLS[cell][2:4]
    X, Y = grid(w, h)
    x, y = np.abs(X - w / 2) / rx, np.abs(Y - h / 2) / ry
    d = x ** fat + y ** fat
    m = np.zeros(X.shape, int)
    m[d < 1.0] = 3
    m[d < 0.86] = 2
    m[d < core] = 1
    return vote(m, w, h, [(255, 252, 232), (255, 206, 84), (238, 138, 34)], 0.36, edge=None, weight=[1.15, 1, 1])


def stars():
    big = [star("star", 25, 20, 0.80, 0.50), star("star", 35, 30, 0.84, 0.42), star("star", 33, 28, 0.74, 0.40), star("star", 26, 21, 0.60, 0.38), star("star", 15, 12, 0.46, 0.40)]
    small = [star("spark", 10, 8, 0.78, 0.54), star("spark", 14, 12, 0.80, 0.47), star("spark", 12, 9.5, 0.66, 0.45), star("spark", 7, 5.5, 0.52, 0.46)]
    return big, small


# ---- 黑石：两块各滚四格，左上受光
def rock(i):
    w, h = CELLS["rock"][2:4]
    X, Y = grid(w, h)
    kind, step = i // 4, i % 4
    # 先定死外形（极角、半径），每格转 40° 左右；半径差得大才有棱角
    P0 = [[(0.1, 5.2), (1.2, 3.2), (2.3, 4.6), (3.5, 5.3), (4.9, 3.0)], [(0.3, 4.4), (1.9, 2.4), (3.0, 4.5), (4.6, 2.2)]][kind]
    P = [(w / 2 + r * math.cos(a + step * 0.72), h / 2 + r * math.sin(a + step * 0.72)) for a, r in P0]
    c = (w / 2 - 0.9, h / 2 - 0.7)   # 棱的交点偏左上，三个面大小才不一样
    m = np.zeros(X.shape, int)
    for (x0, y0), (x1, y1) in zip(P, P[1:] + P[:1]):
        s = [(x0 - X) * (y1 - Y) - (x1 - X) * (y0 - Y), (x1 - X) * (c[1] - Y) - (c[0] - X) * (y1 - Y), (c[0] - X) * (y0 - Y) - (x0 - X) * (c[1] - Y)]
        ins = ((s[0] >= 0) & (s[1] >= 0) & (s[2] >= 0)) | ((s[0] <= 0) & (s[1] <= 0) & (s[2] <= 0))
        nx, ny = (x0 + x1) / 2 - w / 2, (y0 + y1) / 2 - h / 2
        lit = -(0.5 * nx + 0.87 * ny) / math.hypot(nx, ny)
        m[ins] = 1 if lit > 0.62 else (2 if lit > -0.25 else 3)
    return vote(m, w, h, [(158, 152, 158), (78, 70, 78), (38, 32, 40)], 0.45)


# ---- 光柱：竖着能接的一段，四格越来越细；柱脚溅开的一圈另画
def beam(f):
    w, h = CELLS["beam"][2:4]
    x = np.arange(w) + 0.5 - w / 2
    rng = np.random.default_rng(5150)
    hw = [9.5, 7.0, 4.4, 2.2][f]
    im = np.zeros((h, w, 4), np.uint8)
    for y in range(h):
        wob = (0.9 * math.sin(math.tau * y / h * 2 + f) + 0.6 * math.sin(math.tau * y / h * 5 + 2 * f)) * (1.0 if f < 3 else 0.4)
        for i in range(w):
            a = abs(x[i])
            if a < hw * 0.42 + wob * 0.3:
                im[y, i] = (255, 252, 236, 255)
            elif a < hw * 0.72 + wob * 0.6:   # 越往外越透：光不能画得像根柱子
                im[y, i] = (255, 214, 96, 225)
            elif a < hw + wob:
                im[y, i] = (240, 150, 40, 150)
    if f < 3:   # 边上往上窜的光丝
        for k in range(6 - f):
            cx = int(round(w / 2 + rng.choice([-1, 1]) * (hw + rng.uniform(1.0, 2.0))))
            y0, ln = rng.integers(0, h), rng.integers(8, 20)
            for y in range(ln):
                if 0 <= cx < w:
                    im[(y0 + y) % h, cx] = (255, 206, 84, 190)
    return im


def flare(f):
    """柱脚：贴地的一圈亮沙，中间高两边低"""
    w, h = CELLS["flare"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    k = [1.0, 0.72][f]
    d = ((X - w / 2) / (20.0 * k)) ** 2 + ((Y - 11.0) / (5.6 * k)) ** 2
    jag = 0.16 * np.sin(np.arctan2(Y - 11.0, X - w / 2) * 11 + f * 2)
    m[d < 1.0 + jag] = 3
    m[d < 0.62 + jag] = 2
    m[d < 0.26 + jag * 0.5] = 1
    return vote(m, w, h, [(255, 252, 236), (255, 214, 96), (240, 150, 40)], 0.4, edge=None)


# ---- 雷：一段 112 高，头尾都在正中，上下能接；深红边、红身、白芯，带两根岔
def jag(p, q, amp, rng, lv):
    """中点位移：把 p→q 折成 2^lv 段，折的幅度一层比一层小"""
    if lv == 0:
        return [p]
    dx, dy = q[0] - p[0], q[1] - p[1]
    ln = math.hypot(dx, dy)
    k = rng.uniform(-1, 1)
    k = math.copysign(0.35 + 0.65 * abs(k), k) * amp
    t = rng.uniform(0.38, 0.62)
    c = (p[0] + dx * t - dy / ln * k, p[1] + dy * t + dx / ln * k)
    return jag(p, c, amp * 0.55, rng, lv - 1) + jag(c, q, amp * 0.55, rng, lv - 1)


def bolt(i):
    w, h = CELLS["bolt"][2:4]
    X, Y = grid(w, h)
    rng = np.random.default_rng([14, 58, 33][i])
    main_ = jag((w / 2, 0.0), (w / 2, float(h)), 15.0, rng, 4) + [(w / 2, float(h))]

    def seg(p, q, w0, w1):
        dx, dy = q[0] - p[0], q[1] - p[1]
        t = np.clip(((X - p[0]) * dx + (Y - p[1]) * dy) / (dx * dx + dy * dy + 1e-9), 0, 1)
        return np.hypot(X - p[0] - dx * t, Y - p[1] - dy * t) - (w0 + (w1 - w0) * t)
    d = np.full(X.shape, 1e9)
    for p, q in zip(main_, main_[1:]):
        d = np.minimum(d, seg(p, q, 2.0, 2.0))
    for k in (3, 9) if i < 2 else (2, 6, 11):   # 岔：从折角往外往下甩，越来越细
        p = main_[k]
        sg = 1 if main_[k][0] > (main_[k - 1][0] + main_[k + 1][0]) / 2 else -1
        q = (min(max(p[0] + sg * rng.uniform(11, 17), 3), w - 3), min(p[1] + rng.uniform(16, 26), h - 2))
        br = jag(p, q, 5.0, rng, 2) + [q]
        for j, (a, b) in enumerate(zip(br, br[1:])):
            d = np.minimum(d, seg(a, b, 1.35 - 0.3 * j, 1.05 - 0.3 * j))
    m = np.zeros(X.shape, int)
    m[d < 0.95] = 3
    m[d < 0.0] = 2
    m[d < -0.95] = 1
    return vote(m, w, h, [(255, 246, 238), (242, 74, 48), (126, 14, 12)], 0.42, edge=None, weight=[1.35, 1, 0.9])


# ---- 贴地起来的一团黑烟 / 一团沙，六格。画法同落地那批（sami_twin_land_gen.py：一堆球揉成一整块）。
# 原来是几个描了边的圆瓣摞起来，散的时候每瓣剩一道弯，几团挨着就是一堆黑棉花、一地小月牙
KCOL = [(132, 118, 130), (90, 77, 92), (58, 48, 60), (34, 27, 36), (246, 104, 46), (150, 30, 20)]     # 亮、中、暗、最暗、火、暗红
SCOL = [(255, 236, 186), (246, 212, 142), (222, 177, 104), (180, 130, 68)]
PUFF = (18.0, 36.0)       # 脚在格子里哪儿，同 twin_canon.gd _puffs
# 几瓣 [横, 高, 半径, 前后]：鼓起来的一大团、贴地的一长条、小的
BIG = [(0.02, 0.50, 0.54, 0.10), (-0.48, 0.58, 0.38, 0.02), (0.50, 0.62, 0.40, 0.0), (0.12, 0.80, 0.38, -0.10), (-0.58, 0.22, 0.29, 0.18), (0.54, 0.22, 0.31, 0.20), (-0.08, 0.16, 0.37, 0.26)]
LOW = [(-0.10, 0.60, 0.54, 0.06), (-0.52, 0.46, 0.42, 0.02), (0.44, 0.54, 0.46, 0.0), (0.80, 0.26, 0.28, 0.14), (-0.80, 0.20, 0.24, 0.16), (0.22, 0.18, 0.38, 0.24), (-0.30, 0.16, 0.38, 0.26)]
SMALL = [(0.0, 0.52, 0.60, 0.08), (0.44, 0.60, 0.46, 0.0), (-0.48, 0.42, 0.44, 0.04), (0.56, 0.24, 0.38, 0.18), (-0.10, 0.18, 0.44, 0.26)]
PUFFS = {"smoke1": (25.0, 14.0, 5, BIG), "smoke2": (16.0, 14.5, 1, LOW), "smoke3": (15.0, 9.5, 5, SMALL),   # 名字: (多高, 半宽, 种子, 几瓣)
         "sand1": (20.0, 14.0, 15, BIG), "sand2": (13.5, 14.0, 8, LOW), "sand3": (12.5, 9.0, 5, SMALL)}


def puff(cell, f):
    """整团往右滚（往左的由 twin_canon.gd 翻面）。烟：翻出来（贴地的两种根上透着红），到顶，从底下和薄处蚀掉，末格剩几绺淡的。
    沙：鼓起来，往下塌成贴地的几绺，带沙粒。两样都不描边、越散越透（描了黑边、整块不透明，就成一堆石头）"""
    import sami_twin_land_gen as L
    top, hw, seed, lobes = PUFFS[cell]
    k = cell.startswith("smoke")
    w, h = CELLS[cell][2:4]
    X, Y = grid(w, h)
    x, y = X - PUFF[0], PUFF[1] - Y
    u = np.random.default_rng(seed * 17 + 3).uniform
    gx = ([0.60, 0.90, 1.0, 1.05, 1.09, 1.12] if k else [0.64, 0.90, 1.0, 1.05, 1.10, 1.14])[f]     # 多宽
    gy = ([0.60, 0.90, 1.0, 1.05, 1.09, 1.12] if k else [0.54, 0.92, 1.0, 0.86, 0.60, 0.36])[f]     # 多高
    lift = [0.0, 0.0, 0.02, 0.06, 0.12, 0.18][f] if k else 0.0
    lean = [0.0, 0.03, 0.07, 0.12, 0.18, 0.24][f]
    n1 = L.vnoise(X, Y, 4.0, np.random.default_rng(seed + 11), 0.0, 0.12 * f)
    n2 = L.vnoise(X, Y, 2.0, np.random.default_rng(seed + 12), 0.0, 0.2 * f)
    R = (top + hw) * 0.5
    balls = []
    for i, (px, py, r, z) in enumerate(lobes):
        q = u(0, 1)
        r = r * R * 0.92 * u(0.9, 1.1) * (gx if k else 0.45 * gx + 0.55 * gy) * (1.0 if f < 4 else 0.96 - 0.12 * q)
        cy = max(py * top * gy + lift * top * (0.4 + py), r * 0.45)
        cx = (px + u(-0.05, 0.05)) * hw * gx + lean * cy * 0.55
        balls.append((cx, cy, r, z * R, False))
        r3 = np.random.default_rng(seed * 7 + i)
        for j in range(5 if r > 6 else 3):
            a, d = r3.uniform(0, math.tau), r * r3.uniform(0.52, 0.74)
            balls.append((cx + d * math.cos(a), cy + d * math.sin(a), r * r3.uniform(0.34, 0.50), z * R + r * 0.42, True))
    wob = 1.0 if k else 1.5
    on, nx, ny, nz, seam = L.volume(x + 2.4 * wob * (n1 - 0.5), y + 2.0 * wob * (n2 - 0.5), balls, 0.9, 2.2)
    up = np.clip(y / (top * gy), 0, 1.2)
    s = -0.50 * nx + 0.66 * ny + 0.42 * nz + 0.32 * (up - 0.45) - 0.40 * seam + (0.16 if k else 0.34) * (n2 - 0.5)   # 光从左上来
    m = np.zeros(X.shape, int)
    m[on] = 3
    m[on & (s > (0.46 if k else 0.40))] = 2
    m[on & (s > (0.82 if k else 0.80))] = 1
    m[on & (s < (0.12 if k else 0.08))] = 4
    if k and f <= 1:      # 刚冒头，根上和缝里透着红
        e0 = [0.70, 0.36][f] * (1.0 - [1.0, 1.6][f] * up)
        e = e0 * (0.42 + 0.9 * seam + 0.6 * np.clip(-ny, 0, 1)) + 0.40 * (n1 - 0.5) * (e0 > 0.05)
        m[on & (e > 0.36)] = 6
        m[on & (e > 0.80)] = 5
    if k and f >= 3:      # 从底下和薄的地方成片地蚀；末两格横着扯开，剩几绺往上飘的，不留一颗颗圆的
        n3 = L.vnoise(X * [1.0, 0.62, 0.5][f - 3], Y + 0.35 * X * [0, 0.3, 0.5][f - 3], [6.5, 4.6, 3.4][f - 3], np.random.default_rng(seed + 31), 0.0, 0.0)
        m[on & ([0.52, 0.72, 0.90][f - 3] * n3 + 0.40 * np.clip(up, 0, 1) ** 0.8 + 0.14 * nz <= [0.16, 0.55, 0.80][f - 3])] = 0
        if f == 5:        # 快没了：淡一档
            m[m == 4] = 3
    if not k and f >= 3:  # 横着的几绺先断开，剩贴地的一层
        n3 = L.vnoise(X * 0.45, Y, 3.2, np.random.default_rng(seed + 31), 0.0, 0.0)
        m[on & (0.80 * n3 + 0.20 * n1 + 0.14 * (1.0 - np.abs(x / hw)) - 0.12 * np.clip(up - 0.4, 0, 1) < [0.20, 0.42, 0.60][f - 3])] = 0
    m[y < -1.2 * np.sqrt(np.clip(1 - (x / (hw * 1.1)) ** 2, 0, 1)) - 1.0 * (n1 - 0.5)] = 0
    L.trim(m)
    cols = KCOL if k else SCOL
    im = vote(m, w, h, cols, 0.42, edge=None, weight=[1.1, 1, 1, 1, 1.2, 1.0][:len(cols)])
    im[~L.drop_small(im[:, :, 3] > 0, 9 if k else 5)] = 0
    im = L.airy(im, (L.AIR_K if k else L.AIR_L)[f], PUFF[1], top * gy, cols[:2], KCOL[4:] if k else [], 2.4 if k else 2.0)
    if not k and f >= 1:          # 泼出去的沙粒
        t = 0.09 * f
        for j in range([0, 12, 18, 18, 14, 8][f]):
            r2 = np.random.default_rng(seed * 97 + j)
            vx, vy = r2.normal(0.30, 0.55) * 34.0, r2.uniform(40.0, 92.0)
            qx, qy = int(PUFF[0] + r2.uniform(-0.7, 0.8) * hw + vx * t), int(PUFF[1] - (vy * t - 150.0 * t * t) - 2)
            if 2 <= qx < w - 3 and 2 <= qy < PUFF[1] - 1 and not im[qy, qx, 3]:
                im[qy, qx] = (*SCOL[1 if j % 3 else 2], 255)
    return im


# ---- 插地的兵器
KEEP = {"khan": ("C_R_Weapon", ("Skill_End", 1.2)), "lion": ("C_Sword", ("Skill_2_End", 2.3))}


def render_arms():
    """从原始骨骼里只留兵器渲一帧（竖直朝上那一刻），1 倍图存进 tools/sami_twin_arms"""
    import json
    import spine_px_pose as S
    P = S.P
    node = os.path.join(P.COMMON, "build", "prts_ref", "_node", "node_modules")
    os.environ["NODE_PATH"] = node
    old = P.write_cfg
    tmp = os.path.join(P.COMMON, "build", "spine_px", "_twin_arms")
    os.makedirs(tmp, exist_ok=True)
    os.makedirs(ARMS, exist_ok=True)
    for eid, (slot, at) in KEEP.items():
        def cfg(e, d, slot=slot):
            old(e, d)
            k = "sami_" + e + P.SUFFIX
            src = json.load(open(os.path.join(P.CFG, k + ".src.json"), encoding="utf-8"))
            js = ("const {load}=require(%s);load(%s).then(r=>console.log(JSON.stringify(r.data.slots.map(s=>s.name))))"
                  % (json.dumps(os.path.join(ROOT, "tools", "spine_run_trial", "load.js")), json.dumps(src)))
            r = subprocess.run(["node", "-e", js], capture_output=True, text=True, encoding="utf-8")
            assert r.returncode == 0, r.stderr[-800:]
            hide = [s for s in json.loads(r.stdout.strip().splitlines()[-1]) if s != slot]
            for fn in (k + ".json", k + "_px.json"):
                p = os.path.join(P.CFG, fn)
                d2 = json.load(open(p, encoding="utf-8"))
                d2["hide"] = hide
                json.dump(d2, open(p, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
        P.write_cfg = cfg
        try:
            S.render(eid, {"arm": {"f": [(at[0], at[1], 0.1)]}}, tmp)
        finally:
            P.write_cfg = old
        im = Image.open(os.path.join(tmp, "e_sami_%s_arm@2x.png" % eid)).convert("RGBA")
        im = im.resize((im.width // 2, im.height // 2), Image.NEAREST)
        im.crop(im.getbbox()).save(os.path.join(ARMS, eid + ".png"), optimize=True)
        print("重渲 %s.png %s" % (eid, im.getbbox()))


def arm(i):
    w, h = CELLS["arms"][2:4]
    im = Image.open(os.path.join(ARMS, ("khan", "lion")[i] + ".png")).convert("RGBA").transpose(Image.FLIP_TOP_BOTTOM)
    a = np.array(im)
    sunk = [10, 17][i]   # 没进地里的一截
    a = a[:a.shape[0] - sunk]
    o = np.zeros((h, w, 4), np.uint8)
    xs = np.where(a[-1, :, 3] > 0)[0]
    x0 = w // 2 - int(round(xs.mean()))
    y0 = h - 4 - a.shape[0]
    assert y0 >= 0 and x0 >= 0 and x0 + a.shape[1] <= w, (y0, x0, a.shape)
    o[y0:y0 + a.shape[0], x0:x0 + a.shape[1]] = a
    # 入地处翻起的沙：两头薄、中间拱，左高右低，颜色跟着场地的沙（暗边也用沙色，不勾黑）
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    u = X - w / 2
    top = h - 1.6 - np.maximum(0.0, 3.4 - 0.055 * (u + 1.5) ** 2 + 0.7 * np.sin(u * 1.25 + 0.8 + i))
    m[(Y > top) & (Y < h - 1.6 + 0.8 * np.cos(u * 0.35)) & (np.abs(u) < 10.5)] = 2
    m[(m == 2) & (Y < top + 1.3) & (u < 4.0)] = 1
    b = vote(m, w, h, [(214, 200, 174), (170, 152, 126)], 0.45, edge=None)
    b[-1] = 0
    keep = b[:, :, 3] > 0
    o[keep] = b[keep]
    return o


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--preview", default="", help="另存一张 3 倍放大的预览")
    ap.add_argument("--arms", action="store_true", help="从原始骨骼重渲两把兵器")
    args = ap.parse_args()
    if args.arms:
        sys.path.insert(0, os.path.join(ROOT, "tools"))
        render_arms()
    big, small = stars()
    sets = {"khan_flag": [khan_flag(f) for f in range(4)], "luka_flag": [luka_flag(f) for f in range(4)], "star": big, "spark": small,
            "rock": [rock(i) for i in range(8)], "flare": [flare(f) for f in range(2)], "beam": [beam(f) for f in range(4)], "bolt": [bolt(i) for i in range(3)],
            "arms": [arm(i) for i in range(2)], **{c: [puff(c, f) for f in range(6)] for c in PUFFS}}
    sheet = np.zeros((SIZE[1], SIZE[0], 4), np.uint8)
    for name, (x, y, w, h, n) in CELLS.items():
        assert len(sets[name]) == n and x + w * n <= SIZE[0] and y + h <= SIZE[1], name
        for i, im in enumerate(sets[name]):
            assert im.shape == (h, w, 4), (name, im.shape)
            tgt = sheet[y:y + h, x + w * i:x + w * (i + 1)]
            assert not tgt[:, :, 3].any(), name + " 和别的格子叠了"
            tgt[:] = im
            if name not in ("beam", "bolt"):   # 竖着接的两样顶到格子边；其余四周留空，免得采到邻格
                a = im[:, :, 3] > 0
                assert not (a[:, 0].any() or a[:, -1].any() or a[0].any()), "%s 第 %d 格贴边" % (name, i)
            assert name in PUFFS or name == "beam" or set(np.unique(im[:, :, 3])) <= {0, 255}, name   # 只有烟、沙和光是透的
    Image.fromarray(sheet, "RGBA").save(OUT, optimize=True)
    print("props.png %d×%d，%d KB" % (*SIZE, os.path.getsize(OUT) // 1024))
    if args.preview:
        im = Image.new("RGBA", SIZE, (168, 178, 190, 255))
        im.alpha_composite(Image.fromarray(sheet, "RGBA"))
        im.resize((im.width * 3, im.height * 3), Image.NEAREST).convert("RGB").save(args.preview)
    if os.path.exists(GD):
        src = open(GD, encoding="utf-8").read()
        for name, v in CELLS.items():
            m = re.search(r'"%s": \[([\d, ]+)\]' % name, src)
            assert m and [int(q) for q in m.group(1).split(",")] == v, "twin_canon.gd 的 CELLS 里 %s 该是 %s" % (name, v)


if __name__ == "__main__":
    main()
