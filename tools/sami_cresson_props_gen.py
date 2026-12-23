#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""「无垠回荡克雷松」照原作改用的小件（docs/448 §12，旋钮 boss/cresson_canon），烘成一张图 game/themes/sami/fx/cresson/canon.png。

1 纹素 = 2 世界像素，硬边不透明。造型依据：原作实机录像（build/ark_ref/cresson/，来源见那里的 来源.txt）：
  眼 eye / beam   球正中那只空洞的眼：黑心、一圈白，左右一道横着拉开的光；出手时炸亮
  金带 band_f/_b  「无敌」的标记：斜着绕球的一条扁金带，断成三截、切口是平的；_f 压在球前、_b 在球后，八格转三分之一圈
  碎金 gold       稳定场里金带碎成的小片
  雾 mist         闪现时从球里甩出来的深蓝长条
  竖缝 slit       合上剩下的那道缝：中间白、外面紫
  黑环 rings      倒下以后的一圈圈黑环，往里收
  空眼 gape       苗圃里睁开的眼（空洞之眼）：竖缝越睁越大
  无根花 flower / big   郁金香一样收口的品红 / 紫花，芯里蓝白光，花下一小截细杆，断着、不着地；六格 = 花苞 → 开 → 枯 → 碎
  球影 ball       维度回荡的小球：同一颗黑蓝球、一只眼
  塔 tower / post 空间稳定设施：黑色格架，左右各一块铜边灰板，顶上平放一块铜框方银晶；四格 = 熄、亮、充能、放光。post 是场边的小桩

每件的位置写在 CELLS 里，跑完核对 cresson_canon.gd 的 CELLS，对不上就报错。
用法（仓库根目录）：py -3.12 tools/sami_cresson_props_gen.py [--preview 图片路径 [--only 名字,…] [--k 3]]
"""
import argparse, math, os, re, sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sami_twin_props_gen import SS, curve, grid, vote  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "themes", "sami", "fx", "cresson", "canon.png")
GD = os.path.join(ROOT, "game", "themes", "sami", "mech", "cresson_canon.gd")
INK = (10, 8, 22)
GOLD = [(255, 246, 170), (250, 220, 80), (240, 196, 40), (214, 160, 24), (176, 120, 16), (130, 84, 12), (92, 56, 10)]
MIST = [(22, 16, 62), (44, 40, 118), (84, 80, 190), (150, 150, 240)]
VIO = [(255, 252, 255), (226, 200, 255), (178, 112, 240), (110, 54, 176), (46, 20, 84)]
FLOW = [[(252, 190, 236), (226, 92, 188), (164, 44, 142), (92, 22, 92)], [(222, 190, 255), (164, 104, 232), (108, 56, 178), (58, 26, 108)]]   # 品红、紫：亮边、身、暗、背光
CORE = [(255, 255, 255), (184, 214, 255)]
STONE = [(232, 236, 240), (188, 194, 204), (134, 140, 156), (84, 88, 106), (50, 50, 68)]
STEEL = [(152, 164, 186), (98, 108, 130), (60, 68, 88), (34, 38, 54)]
BRASS = [(248, 214, 134), (204, 154, 74), (130, 88, 40)]
CRY = [(255, 255, 255), (214, 228, 242), (150, 176, 206), (96, 118, 152)]
CRY_OFF = [(150, 154, 166), (120, 124, 138), (92, 96, 112), (66, 70, 86)]

# 名字: [左, 上, 格宽, 格高, 格数]；一行横排
CELLS = {
    "band_f": [0, 0, 64, 42, 8],
    "band_b": [512, 0, 64, 42, 8],
    "mist": [0, 42, 96, 80, 5],
    "gape": [480, 42, 62, 92, 7],
    "slit": [914, 42, 25, 61, 4],
    "rings": [0, 134, 62, 62, 4],
    "eye": [248, 134, 33, 33, 6],
    "gold": [248, 168, 11, 11, 8],
    "tower": [446, 134, 44, 64, 4],
    "tower_w": [622, 134, 48, 68, 1],
    "post": [670, 134, 18, 34, 2],
    "ball": [550, 212, 28, 32, 2],
    "flower": [706, 134, 24, 26, 12],
    "big": [706, 160, 40, 48, 4],
    "beam_s": [868, 162, 57, 5, 1],
    "beam_m": [868, 168, 101, 7, 1],
    "beam_l": [868, 176, 151, 7, 1],
}
SIZE = (1024, 246)


def blank(w, h):
    return np.zeros((h, w, 4), np.uint8)


def ang(a, b):
    return (a - b + math.pi) % math.tau - math.pi


# ---- 金带：绕球一圈的扁带子（圆柱侧面），三截，每截之间留 24°；前半圈压在球前，后半圈在球后只露两头
def band(i, front):
    w, h = CELLS["band_f"][2:4]
    X, Y = grid(w, h)
    x, y = X - w / 2, Y - h / 2
    tilt = 0.17
    y = y - tilt * x
    A, B, H = 28.5, 9.5, 3.6
    s = np.clip(x / A, -1, 1)
    yy = B * np.sqrt(1 - s ** 2) * (1 if front else -1) + 1.0
    v = (y - yy) / H
    th = np.arctan2(np.sqrt(1 - s ** 2) * (1 if front else -1), s)
    ph = th + i / 8 * math.tau / 3
    seg = np.abs(ang(ph * 3, 0.0)) < math.pi - math.radians(24) * 1.5
    on = (np.abs(x) < A) & (np.abs(v) < 1) & seg
    m = np.zeros(X.shape, int)
    lit = 0.62 - 0.38 * v - 0.30 * np.abs(s - (-0.25)) ** 1.5 + (0 if front else -0.42)
    tone = np.clip(((1 - lit) * 6.4).astype(int), 0, 6)
    m[on] = tone[on] + 1
    return vote(m, w, h, GOLD, 0.45, edge=(58, 32, 8))


def gold(i):
    w, h = CELLS["gold"][2:4]
    X, Y = grid(w, h)
    a = [0.2, 1.0, 1.9, 2.6, 0.6, 1.5, 2.2, 2.9][i]
    L, H = [(3.0, 1.7), (2.6, 1.2), (3.2, 1.0), (2.4, 1.8)][i % 4]
    x, y = X - w / 2, Y - h / 2
    u, v = x * math.cos(a) + y * math.sin(a), -x * math.sin(a) + y * math.cos(a)
    m = np.zeros(X.shape, int)
    on = (np.abs(u) < L) & (np.abs(v) < H)
    m[on] = np.where(v[on] < -H * 0.2, 1, np.where(v[on] < H * 0.45, 2, 3))
    return vote(m, w, h, [GOLD[0], GOLD[1], GOLD[3]], 0.42, edge=(92, 56, 10))


# ---- 眼：0 只剩一道横缝、1 半睁、2 平时、3 平时（光晕大一点）、4 出手前亮起来、5 出手
def eye(i):
    w, h = CELLS["eye"][2:4]
    im = blank(w, h)
    cx, cy = w // 2, h // 2
    R, op, halo = [(4.6, 0.16, 7), (4.6, 0.5, 8.5), (4.6, 1, 9.5), (4.6, 1, 11), (5.6, 1, 13), (7.2, 1, 13.5)][i]
    for y in range(h):
        for x in range(w):
            dx, dy = x - cx, y - cy
            d = math.hypot(dx, dy / op)
            c = None
            if i == 5:
                q = math.hypot(dx, dy) * (1 + 0.32 * math.cos(4 * math.atan2(dy, dx)) * -1)
                if q < 4.2: c = (255, 255, 255)
                elif q < 6.6: c = (255, 250, 206)
                elif q < 8.6: c = (250, 226, 120) if (x + y) % 2 == 0 or q < 7.5 else (190, 200, 255)
                elif q < halo and (x + y) % 2 == 0: c = (136, 128, 250)
            else:
                if d < R * 0.5: c = (8, 6, 20)
                elif d < R: c = (255, 255, 255)
                elif d < R * 1.32: c = (184, 196, 255)
                elif math.hypot(dx, dy) < halo and (x + y) % 2 == 0: c = (124, 114, 242) if math.hypot(dx, dy) < halo * 0.8 else (84, 72, 190)
                if i == 4 and R <= d < R * 1.5: c = (255, 250, 206)
            if c: im[y, x] = (*c, 255)
    return im


def beam(name):
    w, h = CELLS[name][2:4]
    im = blank(w, h)
    cx, cy = w // 2, h // 2
    for y in range(h):
        for x in range(w):
            t = abs(x - cx) / (w / 2)
            e = abs(y - cy)
            hw = (h // 2) * (1 - t) ** 1.4
            if e == 0 and t < 0.96:
                im[y, x] = (*((255, 255, 255) if t < 0.62 else ((206, 212, 255) if t < 0.84 else (140, 140, 240))), 255)
            elif e <= hw + 0.2:
                im[y, x] = (*((206, 212, 255) if e < hw * 0.7 else (140, 140, 240)), 255)
    return im


# ---- 雾：从球里甩出来的深蓝长条，五格：冒头、最开、拉长、断开、散
def mist(i):
    w, h = CELLS["mist"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    rng = np.random.default_rng(7)
    r0 = [5, 9, 16, 24, 32][i]
    ln = [0.55, 1.0, 0.95, 0.7, 0.4][i]
    wd = [4.8, 5.6, 4.4, 3.0, 1.7][i]
    for k in range(17):
        a = k / 17 * math.tau + rng.uniform(-0.13, 0.13)
        L = rng.uniform(16, 27) * ln
        bend = rng.uniform(-0.5, 0.5)
        ky = 0.8
        P = []
        for q in (0, 0.5, 1.0):
            aa = a + bend * q * 0.7
            rr = min(r0 + L * q, 45)
            P.append((w / 2 + math.cos(aa) * rr, h / 2 + math.sin(aa) * rr * ky))
        on, at, side = curve(X, Y, P, wd * rng.uniform(0.7, 1.1), 0.4)
        tone = np.where(np.abs(side) < 0.35 * wd, 1, 2)
        tone = np.where(at > 0.62, 3, tone)
        if i == 0:
            tone = np.where(at < 0.25, 4, tone)
        m[on & (m == 0)] = tone[on & (m == 0)]
    return vote(m, w, h, MIST, 0.42, edge=None)


# ---- 竖缝：两头尖的一条，中间白、外面两道紫
def lens(w, h, hw, hh, core=0.0, rough=0.0, sd=0):
    X, Y = grid(w, h)
    x, y = X - w / 2, Y - h / 2
    t = np.clip(np.abs(y) / hh, 0, 1)
    prof = (1 - t ** 1.7) ** 1.15
    if rough:
        prof = prof * (1 + rough * np.sin(y * 0.9 + sd) * np.sin(y * 0.37 + sd * 2))
    e = np.abs(x) / np.maximum(hw * prof, 1e-6)
    m = np.zeros(X.shape, int)
    on = np.abs(y) < hh
    m[on & (e < 1.0)] = 4
    m[on & (e < 0.80)] = 3
    m[on & (e < 0.58)] = 2
    m[on & (e < 0.36)] = 1
    return m, x, y, e


def slit(i):
    w, h = CELLS["slit"][2:4]
    hw, hh = [(1.7, 17), (3.0, 25), (5.4, 28), (9.5, 28.8)][i]
    m, *_ = lens(w, h, hw, hh)
    im = vote(m, w, h, VIO[:4], 0.3, edge=None)
    if i:   # 边上一圈点子
        a = im[:, :, 3] > 0
        p = np.pad(a, 1)
        ring = (p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:]) & ~a
        yy, xx = np.mgrid[0:h, 0:w]
        im[ring & ((xx + yy) % 2 == 0)] = (*VIO[4], 255)
    return im


# ---- 苗圃里睁开的眼：缝 → 半睁 → 睁满；里面是黑的星空，正中一圈白的空眼
def gape(i):
    w, h = CELLS["gape"][2:4]
    hw, hh = [(1.6, 22), (3.4, 33), (8, 38), (14, 41), (20, 43), (24, 43.5), (27, 44.5)][i]
    X, Y = grid(w, h)
    x, y = X - w / 2, Y - h / 2
    t = np.clip(np.abs(y) / hh, 0, 1)
    ed = hw * (1 - t ** 2.0) ** 0.85
    d = ed - np.abs(x)
    m = np.zeros(X.shape, int)
    m[d > 0] = 3
    m[d > 1.2] = 2
    m[d > 2.4 + hw * 0.05] = 1
    if hw > 6:
        inn = 4.4 + hw * 0.07
        m[d > inn] = 5
        m[d > inn + 2.6] = 6
        q = np.hypot(x, y)
        R = min(hw * 0.36, 8)
        m[(q < R * 1.5) & (d > inn + 1)] = 4
        m[(q < R * 1.18) & (d > inn + 1)] = 1
        m[(q < R * 0.72) & (d > inn + 1)] = 6
    im = vote(m, w, h, [VIO[0], VIO[1], VIO[2], (150, 150, 240), (62, 34, 112), (16, 8, 36)], 0.35, edge=(46, 20, 84))
    if hw > 6:   # 黑里头的星点
        rng = np.random.default_rng(90)
        for _ in range(46):
            px, py = int(rng.integers(6, w - 6)), int(rng.integers(8, h - 8))
            if tuple(im[py, px, :3]) == (16, 8, 36) and math.hypot(px - w / 2, py - h / 2) > 12:
                im[py, px] = (*(VIO[0] if _ % 3 else (255, 120, 170)), 255)
    return im


# ---- 倒下：一圈圈黑环往里收（四格一圈）
def rings(i):
    w, h = CELLS["rings"][2:4]
    X, Y = grid(w, h)
    x, y = X - w / 2, Y - h / 2
    q = np.hypot(x, y)
    m = np.zeros(X.shape, int)
    k = ((q + i * 1.75) / 7.0) % 1.0
    m[q < 30] = 1
    m[(q < 30) & (k < 0.34)] = 2
    m[(q < 30) & (k < 0.12)] = 3
    m[(q > 27.4) & (q < 30)] = 4
    return vote(m, w, h, [(12, 9, 24), (36, 26, 62), (66, 50, 112), (6, 4, 14)], 0.42, edge=None)


# ---- 无根花：收口的杯形，四五片尖瓣，芯里蓝白光；花下一小截断掉的细杆
def cup(w, h, op, sd, pal, sway=0.0, tone=None, gone=0.0, k=1.0):
    """op 0 = 紧闭的花苞，1 = 全开；gone = 碎掉几成"""
    X, Y = grid(w, h)
    cx, by = w / 2, h * 0.70
    m = np.zeros(X.shape, int)
    H = h * 0.58 * k
    # 细杆：弯一点、往下越来越细，不着地
    on, at, _ = curve(X, Y, [(cx, by - 1), (cx - 1.5 - sway * 2, by + h * 0.13), (cx + 1.0 - sway * 3, h - 2.8)], w * 0.045 + 0.2, 0.25)
    m[on] = 4
    n = 5
    # 后排两瓣、芯光、前排三瓣
    order = [(-0.55, 1), (0.55, 1), None, (-1.0, 0), (1.0, 0), (0.0, 0)]
    for p in order:
        if p is None:
            if op > 0.25:
                gx, gy = (X - cx) / (w * 0.24 * op * k + 0.6), (Y - (by - H * 0.52)) / (H * 0.42)
                q = np.hypot(gx, gy)
                m[q < 1] = 6
                m[q < 0.55] = 5
            continue
        u, back = p
        lean = u * (0.10 + 0.55 * op) + sway * 0.10
        L = H * (1.0 if back else (0.94 - 0.16 * abs(u) * op)) * (1.0 if u else (1.0 - 0.38 * op))
        W = w * (0.15 - 0.02 * op) * k
        bx = cx + u * w * 0.10 * k
        tx, ty = bx + math.sin(lean) * L * (1 + 0.25 * op), by - math.cos(lean) * L
        mx, my = bx + u * w * (0.17 + 0.05 * op) * k, by - L * 0.42
        best = np.full(X.shape, 9.0)
        at_ = np.zeros(X.shape)
        sd_ = np.zeros(X.shape)
        for t in np.linspace(0, 1, 60):
            px = (1 - t) ** 2 * bx + 2 * t * (1 - t) * mx + t * t * tx
            py = (1 - t) ** 2 * by + 2 * t * (1 - t) * my + t * t * ty
            r = W * (0.35 + 1.9 * t * (1 - t) * 1.35) * (1 - t ** 2.6)
            d = np.hypot(X - px, Y - py) / max(r, 0.2)
            b = d < best
            best[b] = d[b]
            at_[b] = t
            sd_[b] = (X - px)[b]
        on = best < 1
        ton = np.where(back, 3, np.where((best > 0.62) & (sd_ * (1 if u <= 0 else -1) < 0), 1, np.where(at_ < 0.28, 3, 2)))
        ton = np.where((at_ > 0.8) & (back == 0), 1, ton)
        m[on] = ton[on]
    if gone:
        rng = np.random.default_rng(sd)
        nz = rng.random((h // 3 + 1, w // 3 + 1))
        kx, ky = np.clip((X / 3).astype(int), 0, nz.shape[1] - 1), np.clip((Y / 3).astype(int), 0, nz.shape[0] - 1)
        m[nz[ky, kx] < gone] = 0
    p = pal if tone is None else tone
    return vote(m, w, h, [p[0], p[1], p[2], (34, 16, 40), CORE[0], CORE[1]], 0.42, edge=INK)


WITHER = [(98, 66, 92), (62, 36, 62), (36, 18, 40), (20, 8, 24)]


def flower(i):
    w, h = CELLS["flower"][2:4]
    pal, s = FLOW[i // 6], i % 6
    if s < 4:
        return cup(w, h, [0.0, 0.12, 0.5, 1.0][s], i, pal, 0.3 if i // 6 else -0.3, k=[0.62, 0.86, 0.96, 0.9][s])
    return cup(w, h, 1.0, i, pal, 0.7, tone=WITHER, gone=0.0 if s == 4 else 0.5, k=0.88)


def big(i):
    w, h = CELLS["big"][2:4]
    return cup(w, h, 0.95, i, FLOW[i // 2], [-0.35, 0.35][i % 2], k=0.9)


# ---- 石环的一段：灰白石弧，朝向 i×22.5°；两种断法
def ball(i):
    w, h = CELLS["ball"][2:4]
    X, Y = grid(w, h)
    cx, cy, R = w / 2, h - 13.5, 10.2
    m = np.zeros(X.shape, int)
    s = [-1, 1][i]
    for P, tone in (([(cx - 6, cy - 7), (cx - 9 - s, cy - 11), (cx - 6 + s, cy - 15.5)], 5), ([(cx + 6, cy - 7), (cx + 9 + s, cy - 11), (cx + 8 - s, cy - 16.5)], 6)):
        on, at, _ = curve(X, Y, P, 1.7, 0.7)
        m[on] = tone
        m[on & (at < 0.4)] = 1
    x, y = X - cx, Y - cy
    q = np.hypot(x, y) * (1 + 0.05 * np.sin(np.arctan2(y, x) * 9 + i))
    m[q < R] = 1
    m[(q < R * 0.82) & (x > 1.0) & (np.sin(y * 0.6 + x * 0.3) > -0.4)] = 2
    m[(q < R * 0.7) & (np.hypot(x - 4, y - 2) < 3)] = 3
    im = vote(m, w, h, [(18, 14, 44), (34, 34, 128), (70, 72, 220), (10, 8, 22), (232, 60, 150), (190, 236, 250)], 0.42, edge=INK)
    ex, ey = int(cx), int(cy)
    for dy in range(-3, 4):
        for dx in range(-3, 4):
            d = math.hypot(dx, dy)
            if d < 1.2: im[ey + dy, ex + dx] = (8, 6, 20, 255)
            elif d < 2.7: im[ey + dy, ex + dx] = (255, 255, 255, 255)
    for dx in range(3, 9):
        for sg in (-1, 1):
            im[ey, ex + sg * dx] = (*((255, 255, 255) if dx < 6 else (170, 176, 255)), 255)
    return im


# ---- 塔：黑色格架往下收，左右各一块铜边灰板，顶上平放一块方晶（斜着看是菱形）、铜框，四角出铜榫
def tower_m(w, h, small=False):
    X, Y = grid(w, h)
    cx = w / 2
    m = np.zeros(X.shape, int)
    k = 0.40 if small else 1.0
    dy = 2.6 if small else 1.5

    def poly(pts, tone, keep=None):
        c = np.zeros(X.shape, bool)
        n = len(pts)
        for q in range(n):
            x0, y0 = pts[q]
            x1, y1 = pts[(q + 1) % n]
            c ^= ((y0 > Y) != (y1 > Y)) & (X < (x1 - x0) * (Y - y0) / ((y1 - y0) or 1e-9) + x0)
        if keep is not None:
            c &= keep
        m[c] = tone

    def p(x, y):
        return (cx + x * k, dy + y * k)
    if small:   # 场边的小桩：一根黑杆插在地上，顶上同一块方晶
        poly([(cx - 3.2, 10), (cx - 2.0, h - 4), (cx + 2.0, h - 4), (cx + 3.2, 10)], 4)
        poly([(cx - 2.2, 10), (cx - 1.2, h - 3), (cx, h - 3), (cx, 10)], 2)
        poly([(cx - 5, h - 2.8), (cx - 3, h - 6), (cx + 3, h - 6), (cx + 5, h - 2.8)], 6)
    else:
        lat = (np.floor((X + Y) / 2) % 2 == 0) | (np.floor((X - Y) / 2) % 2 == 0)
        # 格架：晶板底下的裙边，往下收成一个尖
        poly([p(-18, 18), p(-15, 34), p(-13, 52), p(0, 60), p(13, 52), p(15, 34), p(18, 18)], 4)
        poly([p(-18, 18), p(-15, 34), p(0, 46), p(15, 34), p(18, 18)], 3, lat)
        poly([p(-9, 48), p(0, 55), p(9, 48), p(9, 52), p(0, 59), p(-9, 52)], 2)
        poly([p(0, 55), p(9, 48), p(9, 52), p(0, 59)], 3)
        for s in (-1, 1):   # 左右的灰板和铜边
            poly([p(s * 17.5, 26), p(s * 6.5, 33), p(s * 6.5, 55), p(s * 15.5, 49.5)], 6 if s < 0 else 7)
            poly([p(s * 15.2, 30), p(s * 8.6, 34.2), p(s * 8.6, 51), p(s * 13.8, 47.6)], 2 if s < 0 else 3)
            poly([p(s * 15.2, 30), p(s * 12.2, 32), p(s * 11.6, 40), p(s * 14.4, 38.2)], 1 if s < 0 else 2)
    cy, rx, ry = 17.0, 19.5, 15.5
    for s in (-1, 1):   # 铜榫
        poly([p(s * 11.5 - 1.8, cy - 11), p(s * 11.5 + 1.8, cy - 11), p(s * 11.5 + 1.8, cy - 5), p(s * 11.5 - 1.8, cy - 5)], 6)
        poly([p(s * 11.5 - 1.8, cy + 6), p(s * 11.5 + 1.8, cy + 6), p(s * 11.5 + 1.8, cy + 13), p(s * 11.5 - 1.8, cy + 13)], 7)
    t = 2.4   # 晶板的厚度
    poly([p(-rx, cy), p(0, cy + ry), p(rx, cy), p(rx, cy + t), p(0, cy + ry + t), p(-rx, cy + t)], 7)
    poly([p(0, cy - ry), p(-rx, cy), p(0, cy + ry), p(rx, cy)], 6)
    f = 0.86
    poly([p(0, cy - ry * f), p(-rx * f, cy), p(0, cy + ry * f), p(rx * f, cy)], 9)
    if small:
        poly([p(0, cy - ry * f), p(-rx * f, cy), p(0, cy)], 8)
        poly([p(0, cy + ry * f), p(rx * f, cy), p(0, cy)], 10)
    else:   # 银白的切面：从中间往外一片片白，边上发灰
        for a0, a1, r0, tone in ((3.3, 3.9, .8, 8), (4.2, 4.6, .86, 8), (5.0, 5.5, .7, 8), (0.3, 0.7, .75, 8), (1.9, 2.5, .8, 8), (3.9, 4.2, .8, 10), (5.6, 6.1, .84, 10), (0.8, 1.5, .84, 10), (2.6, 3.1, .85, 11), (1.5, 1.8, .7, 11)):
            poly([p(0, cy), p(math.cos(a0) * rx * r0 * f, cy + math.sin(a0) * ry * r0 * f), p(math.cos((a0 + a1) / 2) * rx * r0 * f * 0.8, cy + math.sin((a0 + a1) / 2) * ry * r0 * f * 0.8),
                  p(math.cos(a1) * rx * r0 * f, cy + math.sin(a1) * ry * r0 * f)], tone, (np.abs(X - cx) / (rx * f) + np.abs(Y - dy - cy) / (ry * f)) < 0.97)
        poly([p(-2.5, cy), p(0, cy - 2), p(2.5, cy), p(0, cy + 2)], 8)
    return m


def tower(i):
    w, h = CELLS["tower"][2:4]
    cry = [CRY_OFF, CRY, [CRY[0], (240, 246, 226), (214, 230, 180), (158, 186, 140)], [CRY[0], CRY[0], (250, 252, 210), (226, 240, 160)]][i]
    return vote(tower_m(w, h), w, h, STEEL + [INK, BRASS[0], BRASS[1]] + cry, 0.42, edge=INK)


def tower_w(i):
    w, h = CELLS["tower_w"][2:4]
    a = np.pad(tower(1)[:, :, 3] > 0, 2)
    p = np.pad(a, 1)
    g = p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:] | a
    im = blank(w, h)
    im[g] = (255, 255, 255, 255)
    return im


def post(i):
    w, h = CELLS["post"][2:4]
    cry = [CRY_OFF, CRY][i]
    return vote(tower_m(w, h, True), w, h, STEEL + [INK, BRASS[0], BRASS[1]] + cry, 0.4, edge=INK)


SETS = {"band_f": lambda i: band(i, True), "band_b": lambda i: band(i, False), "mist": mist, "gape": gape, "slit": slit, "rings": rings, "eye": eye, "gold": gold,
        "tower": tower, "tower_w": tower_w, "post": post, "ball": ball, "flower": flower, "big": big,
        "beam_s": lambda i: beam("beam_s"), "beam_m": lambda i: beam("beam_m"), "beam_l": lambda i: beam("beam_l")}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--preview", default="", help="另存一张放大的预览")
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
            if not name.startswith("beam") and (al[:, 0].any() or al[:, -1].any() or al[0].any() or al[-1].any()):
                print("  %s 第 %d 格贴边" % (name, i))
    if a.preview:
        ys, xs = np.where(sheet[:, :, 3] > 0)
        im = Image.new("RGBA", SIZE, (176, 192, 208, 255))
        im.alpha_composite(Image.fromarray(sheet, "RGBA"))
        im = im.crop((max(0, xs.min() - 2), max(0, ys.min() - 2), min(SIZE[0], xs.max() + 3), ys.max() + 3))
        im.resize((im.width * a.k, im.height * a.k), Image.NEAREST).convert("RGB").save(a.preview)
    if only:
        return
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    Image.fromarray(sheet, "RGBA").save(OUT, optimize=True)
    print("canon.png %d×%d，%d KB" % (*SIZE, os.path.getsize(OUT) // 1024))
    if os.path.exists(GD):
        src = open(GD, encoding="utf-8").read()
        for name, v in CELLS.items():
            q = re.search(r'"%s": \[([\d, ]+)\]' % name, src)
            assert q and [int(z) for z in q.group(1).split(",")] == v, "cresson_canon.gd 的 CELLS 里 %s 该是 %s" % (name, v)


if __name__ == "__main__":
    main()
