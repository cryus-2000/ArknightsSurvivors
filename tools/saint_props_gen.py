#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""圣徒两位照原作改用的小件（docs/448 §21），烘成一张图 game/themes/deep_sea/fx/saint/canon.png。

1 纹素 = 2 世界像素，硬边。原作依据（PRTS、docs/452d）：卡门和伊比利亚是同一个老人，一门手炮、一把细剑、腰间一盏提灯，宗教裁判所的首领。
所以全场只有四样料：
  火药    muzzle 枪口火（朝右）；tracer 拖着白炽尾巴的铁弹；blast 炮弹炸开；flame 地上烧着的火；scorch 焦痕；mote 火星
  硝烟    smoke 沿弹道留下的一条烟（横着能接上）；puff 一团烟
  铁和铜  shell 飞着的铁弹；pot 火药罐；casing 退出来的铜壳
  剑      blade 细剑扫过去的一片白弧（横着能接上）；stab 往前一刺
  人      squad 审判庭的火铳手：提灯立着、朝五个方向端枪；pop 火铳的枪口火
每件的位置写在 CELLS 里，跑完核对 saint_canon.gd 的 CELLS，对不上就报错。
用法（仓库根目录）：py -3.12 tools/saint_props_gen.py [--preview 图片路径 [--only 名字,…] [--k 3]]
"""
import argparse, math, os, re, sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sami_twin_props_gen import curve, grid, vote  # noqa: E402
from props_zoom import zoom, zoom_grid  # noqa: E402

grid = zoom_grid(grid)
ZOOM = {"squad": (0.85, 23, 46)}      # 比队长（40）高出一截的收一号

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "themes", "deep_sea", "fx", "saint", "canon.png")
GD = os.path.join(ROOT, "game", "themes", "deep_sea", "mech", "saint_canon.gd")
INK = (16, 14, 22)
FIRE = [(255, 250, 228), (255, 222, 134), (255, 164, 62), (222, 90, 30), (132, 44, 30), (62, 24, 30)]
SMOKE = [(228, 224, 216), (184, 178, 172), (136, 131, 134), (90, 87, 98), (54, 53, 66)]
IRON = [(228, 234, 244), (160, 166, 180), (100, 104, 120), (56, 58, 74), (28, 28, 40)]
SILVER = [(252, 254, 255), (210, 220, 236), (144, 156, 184), (88, 98, 128)]
BRASS = [(255, 230, 160), (216, 158, 66), (140, 88, 36)]
COAT = [(134, 142, 170), (74, 78, 100), (48, 50, 68), (31, 32, 46)]
P = FIRE + SMOKE + IRON       # 1–6 火，7–11 烟，12–16 铁
SCORCH = [(20, 17, 22), (34, 28, 32), (54, 42, 40), (222, 90, 30)]

CELLS = {
    "muzzle": [0, 0, 64, 48, 4],
    "tracer": [256, 0, 160, 16, 2],
    "stab": [256, 16, 120, 24, 3],
    "smoke": [0, 48, 160, 30, 4],
    "blade": [0, 78, 160, 34, 3],
    "flame": [480, 78, 18, 28, 8],
    "puff": [0, 112, 44, 40, 12],
    "shell": [528, 112, 13, 13, 4],
    "pot": [580, 112, 13, 17, 4],
    "casing": [528, 130, 8, 7, 4],
    "mote": [562, 130, 6, 6, 3],
    "blast": [0, 152, 88, 72, 6],
    "scorch": [528, 152, 64, 36, 1],
    "squad": [0, 224, 48, 48, 6],
    "scorch2": [528, 188, 64, 36, 1],
    "pop": [288, 224, 28, 18, 3],
}
SIZE = (640, 272)


def noise(X, Y, s, sd, wrap=0):
    """块状噪声 0–1：s = 一格多大；wrap = 横着几格接回来"""
    rng = np.random.default_rng(sd)
    t = rng.random((64, 64))
    x, y = X / s, Y / s
    ix, iy = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = x - ix, y - iy
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    n = wrap or 64
    a, b = t[iy % 64, ix % n], t[iy % 64, (ix + 1) % n]
    c, d = t[(iy + 1) % 64, ix % n], t[(iy + 1) % 64, (ix + 1) % n]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def billow(X, Y, balls, wrap=0):
    """一堆球叠成的烟：返回（在不在里面、朝左上的受光 -1–1、离最近的边多深 0–1）。后面的球压前面的"""
    on = np.zeros(X.shape, bool)
    lg = np.zeros(X.shape)
    dp = np.zeros(X.shape)
    for cx, cy, r in balls:
        for q in ((-wrap, 0, wrap) if wrap else (0,)):
            dx, dy = (X - cx - q) / r, (Y - cy) / r
            d = np.hypot(dx, dy)
            i = d < 1
            on |= i
            lg[i] = (-0.5 * dx - 0.86 * dy)[i]
            dp[i] = np.maximum(dp, 1 - d)[i]
    return on, lg, dp


def smoke_tone(lg, n):
    z = lg + (n - 0.5) * 0.7
    return np.where(z > 0.62, 7, np.where(z > 0.18, 8, np.where(z > -0.3, 9, np.where(z > -0.72, 10, 11))))


# ---------------------------------------------------------------- 火药
def muzzle(f):
    """枪口火：正前一舌最长，两侧各一舌斜着喷；亮芯 → 满 → 芯空掉、火舌断开 → 只剩暗红的碎片"""
    w, h = CELLS["muzzle"][2:4]
    X, Y = grid(w, h)
    dx, dy = X - 5, Y - h / 2
    d, a = np.hypot(dx, dy), np.arctan2(dy, dx)
    lobes = [(0.0, 56, .19), (.16, 44, .13), (-.2, 40, .13), (.66, 30, .15), (-.7, 27, .16), (1.25, 15, .2), (-1.2, 17, .2), (2.6, 7, .6)]
    L = np.zeros(X.shape) + 5
    for c, ln, wd in lobes:
        L = np.maximum(L, ln * np.exp(-((a - c) / wd) ** 2))
    L *= [.7, 1.0, 1.04, 1.06][f]
    n = noise(X, Y, 3.2, 11 + f)
    L *= 0.86 + 0.28 * n
    t = 1 - d / np.maximum(L, 1)
    m = np.zeros(X.shape, int)
    if f < 2:
        k = [.16, .3][f]
        m[t > 0] = np.where(t > k + .24, 1, np.where(t > k + .06, 2, np.where(t > k - .1, 3, 4)))[t > 0]
    else:
        gone = (d < [18, 34][f - 2] * (0.7 + 0.6 * n)) | (np.sin(d * .55 + n * 6 + a * 5) > [.55, -.1][f - 2])
        on = (t > 0) & ~gone
        m[on] = np.where(t > .5, [2, 4][f - 2], np.where(t > .22, [3, 5][f - 2], [4, 5][f - 2]))[on]
    return vote(m, w, h, P, 0.4, edge=None)


def pop(f):
    """火铳的枪口火：一小撮"""
    w, h = CELLS["pop"][2:4]
    X, Y = grid(w, h)
    dx, dy = X - 3, Y - h / 2
    d, a = np.hypot(dx, dy), np.arctan2(dy, dx)
    L = np.zeros(X.shape) + 3
    for c, ln, wd in [(.05, 23, .2), (.62, 11, .2), (-.6, 12, .2), (1.4, 6, .3), (-1.4, 6, .3)]:
        L = np.maximum(L, ln * np.exp(-((a - c) / wd) ** 2))
    L *= [.8, 1.05, 1.1][f] * (.86 + .28 * noise(X, Y, 2.6, 31 + f))
    t = 1 - d / np.maximum(L, 1)
    m = np.zeros(X.shape, int)
    m[t > 0] = np.where(t > .5, 1, np.where(t > .24, 2, 3))[t > 0]
    if f == 2:
        m[(d < 11) | (np.sin(d * 1.1 + a * 4) > .3)] = 0
        m[m > 0] = np.minimum(m[m > 0] + 2, 5)
    return vote(m, w, h, P, 0.4, edge=None)


def tracer(f):
    """右头是铁弹，后头拖一条白炽的尾巴：近处宽、白，往后细、黄、橙，末了断成火星"""
    w, h = CELLS["tracer"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    x = X / w
    c = h / 2 + 0.7 * np.sin(X * .11 + f * 2) * (1 - x)
    hw = 0.5 + 4.9 * np.clip(x, 0, .94) ** 1.7
    n = noise(X, Y, 4, 21 + f)
    u = np.abs(Y - c) / (hw * (0.82 + 0.36 * n))
    on = (u < 1) & (x < .955)
    m[on] = np.where(u < .3 + .28 * x, 1, np.where(u < .62, 2, np.where(u < .84, 3, 4)))[on]
    m[on & (x < .3)] = np.where(u < .5, 3, 4)[on & (x < .3)]
    m[(x < .34) & (np.sin(X * .42 + f * 1.9 + n * 4) > (x / .34) * 1.5 - .5)] = 0
    b = np.hypot(X - w * .955, Y - h / 2)
    m[b < 5.4] = 1
    m[b < 4.0] = 14
    m[(b < 4.0) & (Y < h / 2 - 1.2)] = 13
    m[np.hypot(X - w * .955 + 1.3, Y - h / 2 + 1.6) < 1.0] = 12
    return vote(m, w, h, P, 0.42, edge=None)


def smoke(f):
    """弹道上留下的一条硝烟，横着接得上：刚打完是紧紧一股，越散越胖、越破，最后剩几丝。
    一整股拧着走的烟：几缕长的互相绞着，每一缕上沿亮、下沿暗，不是一颗颗排开的球"""
    w, h = CELLS["smoke"][2:4]
    X, Y = grid(w, h)
    q = X * math.tau / w
    m = np.zeros(X.shape, int)
    amp = [1.0, 2.6, 4.4, 6.0][f]
    q = q + .5 * np.sin(q + 1.3) + .3 * np.sin(q * 2 + 4.0)      # 疏密不匀：不然几缕绞在一起像链子
    small = noise(X, Y, 4, 72, 40)
    hole = noise(X, Y * 2.0, 8, 74, 20)
    # [转几圈, 相位, 离中线多远, 粗细]：后面的先画
    for i, (tw, ph, off, th) in enumerate([(1, 3.3, .9, .8), (2, 5.0, -1.1, .65), (1, 1.2, -.5, 1.2), (1, .2, .5, 1.05), (2, 2.6, .1, .7)]):
        c = h / 2 - f + amp * (np.sin(q * tw + ph) * .8 + off * .6)
        hw = th * [2.3, 4.0, 4.4, 3.6][f] * (.74 + .3 * np.sin(q * (tw + 1) + ph * 2) + .22 * np.sin(q * 3 + ph * 3))
        v = (Y - c) / np.maximum(hw, .3)
        on = (np.abs(v) < 1) & (hw > .5) & (hole + .35 * (1 - np.abs(v)) > [0, .24, .46, .66][f])
        m[on] = smoke_tone(-v * .62 + .1 - .05 * i, small)[on]
    return vote(m, w, h, P, 0.42, edge=None)


def puff(i):
    """一团烟：前六格一种，后六格另一种。冒出来 → 鼓满 → 从里头破开 → 散成几片"""
    w, h = CELLS["puff"][2:4]
    X, Y = grid(w, h)
    v, f = divmod(i, 6)
    rng = np.random.default_rng(90 + v)
    k = [.42, .7, .92, 1.04, 1.1, 1.14][f]
    par = [(rng.uniform(-1, 1), rng.uniform(-.9, .9), rng.uniform(.5, 1.0)) for _ in range(13)]
    balls = [(w / 2 + x * 13 * k * (1 - .3 * abs(y)), h / 2 + 2 + y * 9.5 * k - 1.2 * f, (3.6 + 5.0 * s) * (k ** .7)) for x, y, s in sorted(par, key=lambda q: q[1])]
    on, lg, dp = billow(X, Y, balls)
    n = noise(X, Y, 5.5, 93 + v)
    on &= n + dp * .8 > [0, 0, .16, .5, .8, 1.0][f]
    m = np.zeros(X.shape, int)
    m[on] = smoke_tone(lg, noise(X, Y, 4, 95 + v))[on]
    if f == 0:   # 刚冒出来还带着火光
        hot = on & (np.hypot(X - w / 2, Y - h / 2 - 2) < 5.5 + 3 * n)
        m[hot] = np.where(lg > .2, 2, 3)[hot]
    return vote(m, w, h, P, 0.42, edge=None)


def blast(f):
    """炮弹落地：一团白炽的尖 → 火球翻上来 → 火往里缩、外头全是烟 → 烟柱 → 破开 → 散"""
    w, h = CELLS["blast"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    cx, by = w / 2, h - 12
    if f == 0:
        dx, dy = X - cx, (Y - by) / .86
        a, d = np.arctan2(dy, dx), np.hypot(dx, dy)
        rng = np.random.default_rng(140)
        L = np.zeros(X.shape) + 11
        for q in range(15):
            c = -math.pi + (q + rng.uniform(.1, .9)) * math.tau / 15
            ln = rng.uniform(17, 40) * (.62 + .5 * max(0, -math.sin(c)))
            L = np.maximum(L, ln * np.exp(-((np.angle(np.exp(1j * (a - c)))) / rng.uniform(.08, .17)) ** 2))
        t = 1 - d / L
        m[t > 0] = np.where(t > .42, 1, np.where(t > .2, 2, np.where(t > .07, 3, 4)))[t > 0]
        return vote(m, w, h, P, 0.4, edge=None)
    rng = np.random.default_rng(141)
    k = [0, .74, .94, 1.04, 1.1, 1.16][f]
    par = [(rng.uniform(-1, 1), rng.uniform(0, 1), rng.uniform(.45, 1)) for _ in range(20)]
    balls = []
    for x, y, s in sorted(par, key=lambda q: q[1]):
        sp = 27 * (1 - .45 * y) if y > .25 else 34
        balls.append((cx + x * sp * k, by - y * 42 * k * (1.0 + .05 * f) - 1, (5.2 + 7.2 * s) * k ** .8))
    on, lg, dp = billow(X, Y, balls)
    n = noise(X, Y, 6, 143)
    n2 = noise(X, Y, 4, 144)
    on &= n + dp * .8 > [0, 0, .06, .3, .62, .9][f]
    on &= Y < by + 7 + 2 * n
    m[on] = smoke_tone(lg - (.16 if f < 3 else 0), n2)[on]
    r = np.hypot((X - cx) / 1.15, Y - (by - 13 * k))
    heat = 1.25 - r / ([0, 27, 21, 13, 0, 0][f] or 1) + (n2 - .5) * .9 + lg * .22
    if f < 4:
        hot = on & (heat > .1)
        m[hot] = np.where(heat > .98, 1, np.where(heat > .72, 2, np.where(heat > .46, 3, np.where(heat > .26, 4, 5))))[hot]
    return vote(m, w, h, P, 0.42, edge=None)


def flame(i):
    """地上烧着的火：两种，各四格。一大两小几舌，根上宽、尖上撕开；芯亮边暗"""
    w, h = CELLS["flame"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    v, f = divmod(i, 4)
    ph = math.tau * f / 4
    par = [[(-3.4, .52, 2.6, 0.4), (3.2, .66, 2.8, 2.6), (-.4, 1.0, 3.8, 4.2)], [(3.6, .46, 2.4, 1.1), (-2.8, .8, 3.2, 3.0), (1.0, .62, 3.4, 5.2)]][v]
    for x0, s0, b0, p0 in par:
        by = h - 1.5 - 1.2 * abs(math.sin(p0 * 1.7))
        H = 23.0 * s0 * (0.84 + 0.2 * math.sin(ph + p0))
        t = np.clip((by - Y) / H, 0, 1)
        mid = w / 2 + x0 + (1.0 + 2.6 * t) * np.sin(t * 4.6 - ph + p0) * t
        hw = b0 * np.sin(np.clip(t * .82 + .22, 0, 1) * math.pi) ** .75 * (1 - .35 * t) + .2
        u = np.abs(X - mid) / hw
        on = (u < 1) & (Y < by) & (Y > by - H) & ~((t > .66) & (np.sin(t * 19 - ph * 2 + p0 * 3) > .3))
        heat = (1 - u) * 1.05 + .55 * np.sin(np.clip(t * 1.2 + .1, 0, 1) * math.pi) - .4
        tone = np.where(heat > .98, 1, np.where(heat > .7, 2, np.where(heat > .36, 3, np.where(heat > .1, 4, 5))))
        put = on & ((m == 0) | (tone < m))
        m[put] = tone[put]
    return vote(m, w, h, P, 0.4, edge=None)


def scorch(i, sd=160):
    """焦痕：中间一摊黑，往外甩几道长短不一的灰"""
    w, h = CELLS["scorch"][2:4]
    X, Y = grid(w, h)
    dx, dy = X - w / 2, (Y - h / 2) / .56
    d, a = np.hypot(dx, dy), np.arctan2(dy, dx)
    rng = np.random.default_rng(sd)
    L = np.zeros(X.shape) + 13
    for q in range(13):
        c = -math.pi + (q + rng.uniform(.05, .95)) * math.tau / 13
        L = np.maximum(L, rng.uniform(15, 31) * np.exp(-((np.angle(np.exp(1j * (a - c)))) / rng.uniform(.09, .24)) ** 2))
    n = noise(X, Y, 3.4, sd + 1)
    t = 1 - d / (L * (.8 + .4 * n))
    m = np.zeros(X.shape, int)
    m[t > 0] = np.where(t > .45, 1, np.where(t > .18, 2, 3))[t > 0]
    m[(t > 0) & (t < .26) & (n > .74)] = 0
    m[(t > .2) & (t < .7) & (noise(X, Y, 2.2, sd + 2) > .9)] = 4
    return vote(m, w, h, SCORCH, 0.42, edge=None)


def mote(i):
    w, h = CELLS["mote"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    r = [2.4, 1.7, 1.1][i]
    d = np.abs(X - w / 2) + np.abs(Y - h / 2)
    m[d < r] = 3
    m[d < r * .6] = [1, 2, 3][i]
    return vote(m, w, h, P, 0.35, edge=None)


# ---------------------------------------------------------------- 铁和铜
def shell(i):
    """飞着的铁弹：转四格，身上一道烧红的缝"""
    w, h = CELLS["shell"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    dx, dy = X - w / 2, Y - h / 2
    d = np.hypot(dx, dy)
    z = -.55 * dx - .83 * dy
    m[d < 5.4] = np.where(z > 2.6, 13, np.where(z > -.6, 14, np.where(z > -3.2, 15, 16)))[d < 5.4]
    a = i * math.pi / 4 + .3
    s = dx * math.sin(a) - dy * math.cos(a)
    c = dx * math.cos(a) + dy * math.sin(a)
    m[(d < 4.9) & (np.abs(s + .06 * c * c) < .8)] = 3
    m[(d < 3.0) & (np.abs(s + .06 * c * c) < .5)] = 2
    m[np.hypot(dx + 1.8, dy + 2.6) < 1.0] = 12
    return vote(m, w, h, P, 0.45, edge=INK)


def pot(i):
    """火药罐：黑陶小罐，口上一截烧着的引线，翻着跟头飞"""
    w, h = CELLS["pot"][2:4]
    X, Y = grid(w, h)
    a = [-.5, .1, .7, 1.4][i]
    dx, dy = X - w / 2, Y - h / 2 - 1
    x, y = dx * math.cos(a) + dy * math.sin(a), -dx * math.sin(a) + dy * math.cos(a)
    m = np.zeros(X.shape, int)
    b = np.hypot(x, y * .94) < 4.6
    z = -.6 * dx - .8 * dy
    m[b] = np.where(z > 2.3, 13, np.where(z > -.4, 15, 16))[b]
    m[b & (np.abs(y - .4) < .75)] = 14
    m[(np.abs(x) < 2.0) & (y < -4.0) & (y > -6.0)] = 14
    m[(np.abs(x - .5 * np.sin(y * 1.6)) < .7) & (y < -5.8) & (y > -7.4)] = 9
    m[np.hypot(x - .3, y + 7.4) < 1.5] = 2
    m[np.hypot(x - .3, y + 7.4) < .8] = 1
    return vote(m, w, h, P, 0.42, edge=INK)


def casing(i):
    w, h = CELLS["casing"][2:4]
    X, Y = grid(w, h)
    a = [.2, 1.0, 1.7, 2.5][i]
    dx, dy = X - w / 2, Y - h / 2
    x, y = dx * math.cos(a) + dy * math.sin(a), -dx * math.sin(a) + dy * math.cos(a)
    m = np.zeros(X.shape, int)
    on = (np.abs(x) < 2.7) & (np.abs(y) < 1.4)
    m[on] = np.where(y < -.4, 1, np.where(y < .6, 2, 3))[on]
    return vote(m, w, h, BRASS, 0.4, edge=INK)


# ---------------------------------------------------------------- 剑
def blade(f):
    """细剑扫过的一片，横着接得上：上沿是一道锋利的白，往里是顺着弧走的几缕银灰；第二、三格从里头散开"""
    w, h = CELLS["blade"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    top = 3.0 + .6 * np.sin(X * math.tau / w * 3)
    t = (Y - top) / (h - 5)
    n = noise(X, Y * 5.0, 14, 200 + f, 0)
    s = np.sin(X * math.tau / w * 2 + 9) * .5 + .5
    row = np.random.default_rng(201).random(h * 8)
    lane = row[np.clip((Y * 1.0).astype(int), 0, h - 1)]
    x0 = (X / w + lane * 3.1) % 1.0
    lim = [1.0, .66, .42][f] * (.62 + .38 * lane)
    on = (t > 0) & (t < lim) & ((t < [.32, .2, .13][f]) | (x0 < [.8, .56, .34][f] - .35 * t))
    m[on] = np.where(t < [.13, .1, .07][f], 1, np.where(t < .3, np.where(lane > .4, 2, 1), np.where(lane > .55, 2, np.where(lane > .22, 3, 4))))[on]
    if f == 2:
        m[on & (np.sin(X * math.tau / w * 9 + lane * 9) > .5)] = 0
    return vote(m, w, h, SILVER, 0.42, edge=None)


def stab(f):
    """往前一刺：一根细长的白，根上两缕散开的银灰"""
    w, h = CELLS["stab"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    x = X / w
    c = h / 2
    hw = [5.6, 3.6, 1.8][f] * np.sin(np.clip(x * 1.02, 0, 1) ** 1.9 * math.pi) ** .8
    u = (Y - c) / np.maximum(hw, .01)
    on = (np.abs(u) < 1) & (hw > .25)
    m[on] = np.where(np.abs(u) < .4, 1, np.where(np.abs(u) < .72, 2, 3))[on]
    rng = np.random.default_rng(210)
    for q in range(7):
        y0 = rng.uniform(-9, 9)
        a, b = rng.uniform(0, .3) + .12 * f, rng.uniform(.45, .8)
        s = (x > a) & (x < b) & (np.abs(Y - c - y0 * (1 - .55 * x)) < (.95 - .2 * f) * (1 - np.abs((x - a) / (b - a) * 2 - 1) ** 3))
        m[s & (m == 0)] = 2 if q % 3 == 0 else 3
    return vote(m, w, h, SILVER, 0.42, edge=None)


# ---------------------------------------------------------------- 审判庭的火铳手
AIM = [None, -1.15, -.55, 0.0, .5, 1.0]     # 0 = 提灯立着；1–5 = 朝上到朝下五个方向端枪
SHOULDER = (23.0, 20.5)                      # 肩窝在格子里哪一点
BARREL = 21.0                                # 枪口离肩窝多远


def quad(X, Y, pts):
    """凸多边形"""
    on = np.ones(X.shape, bool)
    s = 0
    for i in range(len(pts)):
        (x0, y0), (x1, y1) = pts[i], pts[(i + 1) % len(pts)]
        s += (x1 - x0) * (y1 + y0)
    for i in range(len(pts)):
        (x0, y0), (x1, y1) = pts[i], pts[(i + 1) % len(pts)]
        c = (x1 - x0) * (Y - y0) - (y1 - y0) * (X - x0)
        on &= (c <= 0) if s > 0 else (c >= 0)
    return on


def squad(i):
    """朝右站着：宽檐帽、短披肩、长大衣，左边一道冷光勾着；腰后挂一盏灯。脚下留给烟"""
    w, h = CELLS["squad"][2:4]
    X, Y = grid(w, h)
    C = COAT + IRON + FIRE            # 1–4 衣，5–9 铁，10–15 火
    m = np.zeros(X.shape, int)
    a = AIM[i]
    ln = 0.0 if a is None else 1.5
    # 腿和靴
    for x0, x1 in ((17, 21), (23, 27)) if a is None else ((14, 18.5), (25, 29)):
        m[quad(X, Y, [(x0 + ln, 33), (x1 + ln, 33), (x1, 46), (x0, 46)])] = 4
        m[quad(X, Y, [(x0 - .3, 43.6), (x1 + 1.6, 43.6), (x1 + 2, 46), (x0 - .3, 46)])] = 3
    # 大衣：下摆往后飘
    coat = quad(X, Y, [(17.5 + ln, 19), (26.5 + ln, 19), (28.5 + ln, 37), (12.5, 40)])
    m[coat] = np.where(X - 16 + (Y - 30) * .22 < 1.4, 1, np.where(X < 22 + ln, 3, 4))[coat]
    m[coat & (np.abs(X - 23.6 - ln - (Y - 20) * .1) < .5)] = 2
    m[coat & (np.abs(Y - 29.5) < .8)] = 4
    # 灯：挂在腰后
    lx, ly = 13.6, 31.5
    m[(np.abs(X - lx) < .6) & (Y > ly - 6) & (Y < ly - 2)] = 7
    m[(np.abs(X - lx) < 2.6) & (np.abs(Y - ly) < 3.4)] = 8
    m[(np.abs(X - lx) < 1.7) & (np.abs(Y - ly) < 2.3)] = 12
    m[(np.abs(X - lx) < 1.0) & (np.abs(Y - ly - .3) < 1.5)] = 10
    # 披肩
    cape = quad(X, Y, [(18 + ln, 16.5), (27 + ln, 16.5), (29.5 + ln, 25), (14.5 + ln, 26)])
    m[cape] = np.where(X - 15 - ln + (Y - 25) * -.42 < 1.6, 1, np.where(X < 22.5 + ln, 2, 3))[cape]
    m[cape & (Y > 24.2 - (X - 22) * .06)] = 2
    # 头和帽
    hx = 22.6 + ln
    m[np.hypot(X - hx, (Y - 14) * .95) < 3.7] = 3
    m[(np.hypot(X - hx, (Y - 14) * .95) < 3.7) & (X < hx - 2.2)] = 1
    brim = np.abs(Y - 11.2 - (X - hx) * .06) < 1.0
    m[brim & (np.abs(X - hx) < 7.6)] = 4
    m[brim & (np.abs(X - hx) < 7.6) & (Y < 11.0 + (X - hx) * .06) & (X < hx + 1)] = 1
    crown = quad(X, Y, [(hx - 3.6, 4.6), (hx + 3.4, 5.0), (hx + 4.2, 11), (hx - 4.4, 11)])
    m[crown] = np.where(X < hx - 2.6, 1, np.where(X < hx + 1.4, 3, 4))[crown]
    m[crown & (np.abs(Y - 9.6) < .7)] = 2
    # 枪和手
    sx, sy = SHOULDER[0] + ln, SHOULDER[1]
    b = -1.32 if a is None else a
    if a is None:
        sx, sy = 27.5, 30
    c, s = math.cos(b), math.sin(b)
    u, v = (X - sx) * c + (Y - sy) * s, -(X - sx) * s + (Y - sy) * c
    m[(u > -5) & (u < 5) & (np.abs(v - (.6 if u.max() else 0)) < 1.7 - .1 * u)] = 9
    m[(u > 0) & (u < BARREL) & (np.abs(v) < 1.35)] = 7
    m[(u > 0) & (u < BARREL) & (v < -.3) & (v > -1.35)] = 5
    m[(u > BARREL - 2.2) & (u < BARREL) & (np.abs(v) < 1.9)] = 6
    m[(u > 7) & (u < 11.5) & (v > -.2) & (v < 2.5)] = 2
    if a is not None:
        c2, _, _ = curve(X, Y, [(20 + ln, 21), (24 + ln, 24), (sx + c * 9, sy + s * 9 + 1)], 2.4, 1.7)
        m[c2 & (m != 5)] = 2
    return vote(m, w, h, C, 0.42, edge=INK)


MAKE = {"muzzle": muzzle, "pop": pop, "tracer": tracer, "stab": stab, "smoke": smoke, "blade": blade, "flame": flame, "puff": puff, "shell": shell, "pot": pot,
        "casing": casing, "mote": mote, "blast": blast, "scorch": scorch, "scorch2": lambda i: scorch(i, 170), "squad": squad}


def check_gd():
    if not os.path.exists(GD):
        return
    s = open(GD, encoding="utf-8").read()
    blk = s[s.index("const CELLS"):]
    blk = blk[:blk.index("\n}")]
    got = {k: [int(x) for x in v.split(",")] for k, v in re.findall(r'"(\w+)":\s*\[([\d, ]+)\]', blk)}
    if got != CELLS:
        sys.exit("saint_canon.gd 的 CELLS 对不上：%s" % {k: (got.get(k), CELLS.get(k)) for k in set(got) | set(CELLS) if got.get(k) != CELLS.get(k)})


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
