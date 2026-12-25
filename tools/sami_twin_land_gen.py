#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""双王大圈砸下来铺满整圈用的图（docs/448 §10.11，旋钮 boss/twin_canon），烘成 game/themes/sami/fx/twin/land.png。

用户 12-25「Boss 的特效范围和预警范围要对的上」：征服 / 敕令的圈宽 480、决胜那两下宽 880，原来落下来只有一根 44 px 的光柱、几道细雷。
1 纹素 = 2 世界像素，硬边不透明。造型依据和 sami_twin_props_gen.py 同一套：
  哈兰  原作征服落地 smkght_skill_end_01 的红白雷、_04 的黑石黑烟 → 地上炸开的黑烟土柱，根上透红；地面一片焦黑，中间还烧着。
  路加  原作敕令落地的高光柱（docs/393 §10.4 实机对照）、smlion_* 的沙 → 一柱柱光从沙里透上来，沙往四面掀；地面一片被照亮的金沙。

每样在图里的位置写在 CELLS 里，跑完会核对 twin_land.gd 的 CELLS，对不上就报错。
用法（仓库根目录）：py -3.12 tools/sami_twin_land_gen.py [--preview 图片路径]
"""
import argparse, math, os, re, sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sami_twin_props_gen as G

ROOT = G.ROOT
OUT = os.path.join(ROOT, "game", "themes", "sami", "fx", "twin", "land.png")
GD = os.path.join(ROOT, "game", "themes", "sami", "mech", "twin_land.gd")
SS = G.SS
# 名字: [左, 上, 格宽, 格高, 格数]；一行横排
CELLS = {
    "k_l": [0, 0, 60, 100, 6],       # 炸起来的一柱，大：六格一条命
    "k_s": [360, 0, 30, 48, 6],      # 小，两个样子
    "k_s2": [360, 48, 30, 48, 6],
    "k_m": [0, 100, 44, 72, 12],     # 中：两个样子各六格
    "k_pit": [0, 172, 44, 30, 12],   # 地上的一块焦土：三个样子，各四格越来越碎
    "k_hot": [0, 202, 36, 24, 12],   # 上头还烧着的一块
    "l_l": [0, 226, 60, 100, 6],
    "l_s": [360, 226, 30, 48, 6],
    "l_s2": [360, 274, 30, 48, 6],
    "l_m": [0, 326, 44, 72, 12],
    "l_pit": [0, 398, 44, 30, 12],
    "l_hot": [0, 428, 36, 24, 12],
    "bolt": [0, 452, 72, 112, 3],    # 粗雷：上下能接
    "beam": [216, 452, 56, 64, 5],   # 粗光柱：上下能接，五格越来越细
    "flare": [216, 516, 96, 34, 3],  # 光柱脚下溅开的一圈
    "s_m": [0, 564, 44, 72, 12],     # 只有沙、不透光的：扇形和沙漏整片炸过去、友伴犁过去用，每样两个样子
    "s_s": [0, 636, 30, 48, 12],
    "s_t": [0, 684, 20, 34, 12],     # 最小的：窄道上一柱接一柱
    "k_t": [240, 684, 20, 34, 12],
    "k_dab": [0, 718, 22, 15, 12],   # 窄道上的一小块焦土 / 沙，三个样子各四格
    "s_dab": [264, 718, 22, 15, 12],
    "k_ember": [0, 733, 18, 12, 12],
}
SIZE = (540, 745)
FOOT = 5.0   # 柱脚离格子底边多远
KHAN = dict(cols=[(128, 114, 126), (56, 46, 57), (33, 26, 34), (255, 232, 196), (244, 92, 44), (140, 26, 18)], edge=(17, 12, 16))
LION = dict(cols=[(252, 236, 196), (226, 196, 138), (186, 148, 94), (255, 250, 230), (255, 212, 92), (236, 148, 40)], edge=(134, 98, 54))


def seg_d(X, Y, p, q, w0, w1):
    dx, dy = q[0] - p[0], q[1] - p[1]
    t = np.clip(((X - p[0]) * dx + (Y - p[1]) * dy) / (dx * dx + dy * dy + 1e-9), 0, 1)
    side = ((X - p[0]) * -dy + (Y - p[1]) * dx) / (math.hypot(dx, dy) + 1e-9)
    return np.hypot(X - p[0] - dx * t, Y - p[1] - dy * t) - (w0 + (w1 - w0) * t), t, side


def spike(X, Y, P, w0, u0, u1, thin, ph, sand=False):
    """从地里蹿起来的一股：沿贝塞尔 P 走，根上宽 w0、尖上收没；只画 u0–u1 那一截。一坨一坨不匀，越往尖上越断得开，像土甩出去，不像一片花瓣。
    返回（里头、走到几成、偏左右几成）"""
    n = 26
    pts, wd = [], []
    for i in range(n + 1):
        u = u0 + (u1 - u0) * i / n
        a = (1 - u) ** 2, 2 * u * (1 - u), u * u
        pts.append((sum(k * p[0] for k, p in zip(a, P)), sum(k * p[1] for k, p in zip(a, P))))
        body = (1.0 - u) ** 0.62 + 0.10
        body *= 1.0 + (0.16 + 0.34 * u) * math.sin(u * 19.0 + ph) + (0.08 + 0.26 * u) * math.sin(u * 43.0 + 2.0 * ph)
        if sand:   # 沙比土散：一股从半腰起就断成一截截，越往上越细
            body *= 1.06 - 0.62 * u
            if u > 0.30 and math.sin(u * 47.0 + 1.7 * ph) < 1.5 * (u - 0.30) - 0.80:
                body = 0.0
        elif u > 0.46 and math.sin(u * 30.0 + 1.7 * ph) < 1.3 * (u - 0.46) - 0.86:   # 断口
            body = 0.0
        tail = min(1.0, (u - u0) / 0.16 + 0.25) if u0 > 0.0 else 1.0      # 断开的那截，后头也是收尖的
        lead = min(1.0, (u1 - u) / 0.10 + 0.05)
        wd.append(max(0.05, w0 * thin * body * tail * lead))
    best = np.full(X.shape, 1e9)
    at = np.zeros(X.shape)
    sd = np.zeros(X.shape)
    for i in range(n):
        d, t, s = seg_d(X, Y, pts[i], pts[i + 1], wd[i], wd[i + 1])
        k = d < best
        best = np.where(k, d, best)
        at = np.where(k, u0 + (u1 - u0) * (i + t) / n, at)
        sd = np.where(k, s / max(0.6, (wd[i] + wd[i + 1]) * 0.5), sd)
    if sand:   # 边上毛出一颗颗沙
        cell = np.floor(X) * 12.9898 + np.floor(Y) * 78.233
        best = best + 1.5 * np.abs(np.sin(cell) * 43758.5453 % 1.0 - 0.18) * np.clip(at * 1.6, 0.25, 1.0) - 0.35
    return best < 0, at, sd


def streak(w, h, sx, sy, rng, up=0.0):
    """值噪声，超采样；sx、sy 是横竖两个方向的格距（纹素），竖着拉长像往上蹿的一缕缕；up = 整片往上走了几个纹素"""
    X, Y = G.grid(w, h)
    x, y = X / sx, (Y + up) / sy + 1.0
    xi, yi = x.astype(int), y.astype(int)
    fx, fy = x - xi, y - yi
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    v = rng.random((int(yi.max()) + 2, int(xi.max()) + 2))
    return (v[yi, xi] * (1 - fx) + v[yi, xi + 1] * fx) * (1 - fy) + (v[yi + 1, xi] * (1 - fx) + v[yi + 1, xi + 1] * fx) * fy


def plume(m, X, Y, w, h, gy, H, seed, f):
    """只有沙的一柱：几股沙并在一起往上涌，越往上越宽、越散，顶上碎成一块块；不是一根根尖"""
    n1 = streak(w, h, 5.0, 8.0, np.random.default_rng(seed * 7 + 1), [0, 5, 9, 12, 14][f])
    n2 = streak(w, h, 1.9, 2.8, np.random.default_rng(seed * 7 + 2), [0, 7, 12, 16, 19][f])
    rng = np.random.default_rng(seed)
    tong = {44: [(-0.72, 0.52), (0.66, 0.60), (-0.26, 0.80), (0.16, 1.0)], 30: [(-0.70, 0.52), (0.62, 0.64), (-0.04, 1.0)], 20: [(0.50, 0.56), (-0.16, 1.0)]}[w]   # 正中最高，两边低
    flip = -1.0 if seed % 2 else 1.0
    grow = [0.34, 0.86, 1.0, 1.06, 1.12][f]
    val = np.full(X.shape, -9.0)
    sd = np.zeros(X.shape)
    for x, k in tong:
        x = x * flip + rng.uniform(-0.12, 0.12)
        ln = H * k * rng.uniform(0.90, 1.04) * grow
        bw = w * {44: 0.120, 30: 0.135, 20: 0.170}[w] * rng.uniform(0.85, 1.2)
        u = (gy - Y) / ln
        ax = w / 2 + x * w * 0.20 + math.sin(0.62 * x) * ln * (0.25 * u + 0.75 * np.clip(u, 0, 1.2) ** 2) + 0.05 * w * (n1 - 0.5)
        hw = bw * (1.15 + 0.75 * np.clip(u, 0, 1)) * np.sqrt(np.clip(1.0 - np.clip(u, 0, 1) ** 5, 0, 1)) + 1e-3
        v = 1.0 - np.abs(X - ax) / hw
        v = np.where(u > 1.0, -9.0, v)
        k = v > val
        val = np.where(k, v, val)
        sd = np.where(k, (X - ax) / hw, sd)
    u = np.clip((gy - Y) / (H * grow), 0, 1)
    thr = [0.02, 0.05 + 0.34 * u, 0.12 + 0.52 * u, 0.30 + 0.50 * u, 0.56 + 0.36 * u][f] - np.clip(0.4 - u, 0, 1) * [0.4, 0.3, 0.2, 0.0, 0.0][f]
    a = val + 0.95 * (n1 - 0.5) + 0.75 * (n2 - 0.5) > thr
    if f >= 3:   # 根先断
        a &= u > [0.16, 0.34][f - 3] + 0.2 * (n1 - 0.5)
    tone = sd + 1.5 * (n1 - 0.5) + 0.5 * (n2 - 0.5)
    m[a] = 2
    m[a & (tone < -0.22)] = 1        # 左上受光
    m[a & (tone > 0.34)] = 3


GROW = [0.44, 0.92, 1.0, 1.0, 1.05]        # 尖蹿到几成
ERODE = [0.0, 0.0, 0.0, 0.40, 0.70]        # 根从几成起断开
THIN = [1.15, 1.0, 0.92, 0.72, 0.46]
HOT = [0.86, 0.42, 0.17, 0.0, 0.0]         # 从根往上几成还烧着
LOBE = [0.0, 0.46, 0.80, 1.0, 0.96, 0.72]  # 根上翻起来的烟 / 沙团多大
HOLLOW = [0.0, 0.0, 0.0, 0.12, 0.72, 0.94]
FLASH = [1.0, 0.62, 0.0, 0.0, 0.0, 0.0]


def burst(job):
    """炸起来的一柱（mode k = 黑烟土柱、l = 沙柱里透一道光、s = 只有沙）。六格：冒尖、蹿高、到顶、断开、散、剩几道弯"""
    mode, cell, seed, f = job
    w, h = CELLS[cell][2:4]
    X, Y = G.grid(w, h)
    pal = KHAN if mode == "k" else LION
    rng = np.random.default_rng(seed)
    gy = h - FOOT
    H = h - FOOT - 5.0
    m = np.zeros(X.shape, int)
    fn = streak(w, h, 2.4, 999.0, np.random.default_rng(seed + 400))
    low = gy - 0.6 + 2.6 * np.sqrt(np.clip(1.0 - ((X - w / 2) / (w * 0.40)) ** 2, 0, 1)) + 2.4 * (fn - 0.5)   # 脚埋在土里：正中靠前、两边靠后，边上不齐
    n = {60: 8, 44: 7, 30: 5, 20: 4}[w]
    ks = []
    for i in range(n):   # 正中的最高，越靠边越矮、越往外歪；同一格里长短要差得开
        x = (i + 0.5) / n * 2 - 1 + rng.uniform(-0.12, 0.12)
        th = 0.60 * x + rng.uniform(-0.12, 0.12)
        ln = H * (1.0 - 0.52 * abs(x) ** 1.2) * [1.0, 0.72, 0.9, 0.62, 0.96, 0.7, 0.84, 0.66][(i * 3 + seed) % 8]
        if abs(x) < 0.3:
            ln = max(ln, H * 0.9)
        ks.append((abs(x), x, th, ln, w * (0.066 if mode == "k" else 0.058) * rng.uniform(0.8, 1.25)))
    # 光：路加的每一柱中间透出来一道，比沙高
    shaft = [0.8, 1.9, 1.35, 0.6, 0.0, 0.0][f] * (w / 44.0) ** 0.5 if mode == "l" else 0.0
    if f < 5 and mode == "s":
        plume(m, X, Y, w, h, gy, H, seed, f)
        m[Y > low] = 0
    elif f < 5:
        for ax, x, th, ln, bw in sorted(ks, reverse=True):   # 边上的先画，正中的压在前面
            bx = w / 2 + x * w * 0.24
            up = [0.0, 0.0, 0.0, 0.03, 0.05][f] * H
            tip = (bx + math.sin(th) * ln * 1.06, gy - math.cos(th) * ln * (1.0 - 0.10 * abs(th)) - up)
            mid = (bx + math.sin(th) * ln * 0.34, gy - math.cos(th) * ln * 0.60 - up)
            u1 = min(1.0, GROW[f] * (0.94 + 0.06 * math.sin(i * 2.0)))
            a, u, s = spike(X, Y, [(bx, gy), mid, tip], bw, ERODE[f], u1, THIN[f], seed * 1.9 + x * 7.0, mode != "k")
            a &= Y < low
            m[a] = 2
            m[a & (s > 0.30)] = 1        # 左上受光（顺着往上走，左手边）
            m[a & (s < -0.34)] = 3
            hot = HOT[f] * (1.0 - 0.45 * ax) if mode != "s" else 0.0
            if hot > 0.0:
                jag = 0.10 * np.sin(X * 1.7 + x * 5.0) + 0.06 * np.sin(X * 3.9 + Y * 0.6)
                m[a & (u < hot + jag)] = 6
                m[a & (u < hot * 0.72 + jag) & (np.abs(s) < 0.72)] = 5
                m[a & (u < hot * 0.44 + jag) & (np.abs(s) < 0.42)] = 4
    # 甩出去的碎块：跟着几根尖飞，到顶再往下掉
    if 1 <= f <= 4:
        T = [0.0, 0.10, 0.19, 0.29, 0.41][f]
        for j in range({60: 9, 44: 7, 30: 5, 20: 3}[w]):
            r2 = np.random.default_rng(seed * 31 + j)
            vx = r2.uniform(-1, 1) * w * 1.15
            vy = H * r2.uniform(2.6, 4.6) * (1.0 - 0.3 * abs(vx) / (w * 1.15))
            cx = w / 2 + vx * T
            cy = gy - (vy * T - 0.5 * 15.0 * H * T * T)
            z = r2.uniform(0.9, 1.9) * (1.0 if f < 4 else 0.75)
            if cy > gy - 1.0 or not (2 < cx < w - 2) or cy < 3:
                continue
            q = (np.abs(X - cx) + 0.7 * np.abs(Y - cy) < z * 1.25) & (np.abs(Y - cy) < z)
            m[q] = 2
            m[q & (Y - cy < -0.15 * z)] = 1 if mode != "k" else (5 if f <= 2 and j % 3 == 0 else 1)
    grit = np.zeros((h, w), bool)
    if mode != "k" and 1 <= f <= 4:
        T = [0.0, 0.10, 0.19, 0.29, 0.41][f]
        for j in range(int(w * [0, 0.7, 1.1, 1.0, 0.5][f])):
            r2 = np.random.default_rng(seed * 97 + j)
            vx, vy = r2.normal(0, 0.62) * w, H * r2.uniform(1.4, 4.9)
            gx, gyy = int(w / 2 + vx * (0.25 + T * 1.7)), int(gy - (vy * T - 7.5 * H * T * T) - 2)
            if 2 <= gx < w - 3 and 2 <= gyy < gy - 1:
                grit[gyy, gx] = True
                if j % 3 == 0:
                    grit[gyy, gx + 1] = True
    # 根上翻起来、贴地往外滚的一圈团
    if LOBE[f] > 0.0:
        L = LOBE[f]
        ho = HOLLOW[f]
        spread = [0, 0.62, 0.84, 1.0, 1.10, 1.16][f]
        lift = [0, 0.0, 0.0, 0.02, 0.05, 0.08][f] * h
        base = w * 0.155
        for k, (px, up, r) in enumerate([(0.10, 0.95, 0.92), (-0.34, 0.62, 0.86), (0.40, 0.55, 0.80), (-0.62, 0.10, 0.70), (0.66, 0.12, 0.64), (-0.16, 0.16, 0.98), (0.26, 0.06, 0.88)]):
            rr = base * r * L * (1.0 + 0.10 * math.sin(seed + k * 2.3))
            if rr < 1.1:
                continue
            cx = w / 2 + px * w * 0.44 * spread + 0.5 * math.sin(seed * 1.3 + k)
            cy = gy - max(rr * 0.86, up * base * 1.5 * L) - lift * (0.4 + up)
            dx, dy = X - cx, Y - cy
            a = np.hypot(dx, dy) < rr
            if ho > 0.0:
                a &= np.hypot(dx + 0.30 * rr, dy - 0.56 * rr) > rr * ho * (0.82 + 0.14 * math.sin(k * 1.7 + seed))
            a &= (X > 1.5) & (X < w - 1.5) & (Y < low + 0.8)
            m[a] = 2
            m[a & (np.hypot(dx + 0.24 * rr, dy + 0.34 * rr) > 1.02 * rr)] = 3
            m[a & (np.hypot(dx - 0.20 * rr, dy - 0.26 * rr) > 0.98 * rr) & (dy < 0.25 * rr)] = 1
            if f <= 2 and mode != "s":   # 底下还透着红 / 金
                m[a & (gy - Y < [0, 3.4, 2.2][f] * (w / 44.0) + 0.9 * np.sin(X * 1.1 + k))] = 5 if f == 1 else 6
    if FLASH[f] > 0.0 and mode != "s":   # 根上那一下亮：扁扁一团，边上毛
        k = FLASH[f]
        ang = np.arctan2(Y - gy + 1.5, X - w / 2)
        d = ((X - w / 2) / (w * 0.40 * k)) ** 2 + ((Y - gy + 1.5) / (w * 0.105 * k)) ** 2 + 0.16 * np.sin(ang * 7 + seed)
        a = (d < 1.0) & (Y < gy + 2.6)
        m[a] = 6
        m[a & (d < 0.62)] = 5
        m[a & (d < 0.30)] = 4
    if shaft > 0.0:
        top = 2.2 + [0.50, 0.0, 0.0, 0.18][f] * H
        body = np.clip((Y - top) / (H * 0.30), 0.0, 1.0) ** 0.8   # 上头收成尖
        wob = 0.22 * np.sin(Y * 0.55 + seed) + 0.16 * np.sin(Y * 1.3 + 2 * seed)
        ax = np.abs(X - w / 2 - 0.2 * np.sin(seed))
        on = (Y > top) & (Y < gy)
        if f == 3:   # 断成几截往上飘
            on &= ((Y + 3 * f) % 11.0) < 6.0
        for c, k in ((6, 1.75), (5, 1.15), (4, 0.62)):
            m[on & (ax < (shaft * k + wob * 0.5) * body)] = c
    m[:, :2 * SS] = 0   # 外头还要勾一圈边，再空一格
    m[:, -2 * SS:] = 0
    m[:2 * SS] = 0
    im = G.vote(m, w, h, pal["cols"], 0.40, edge=pal["edge"], weight=[1.15, 1, 1, 1.35, 1.1, 1.0])
    # 贴地那一头不勾边：和地上的焦土、沙连成一片，不是一根根插着的
    ink = (im[:, :, 3] > 0) & (im[:, :, :3] == pal["edge"]).all(2)
    solid = (im[:, :, 3] > 0) & ~ink
    y0 = int(gy) - 2
    under = np.zeros_like(ink)
    under[y0 + 1:] = ink[y0 + 1:] & solid[y0:-1]
    im[under] = 0
    ink &= ~under   # 只剩角上连着的那几点也去掉
    p = np.pad(solid, 1)
    near = p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:]
    im[ink & ~near] = 0
    on = grit & (im[:, :, 3] == 0)
    im[on] = (*pal["cols"][0 if f < 3 else 1], 255)
    return im


def noise(w, h, step, rng):
    """值噪声，双线性插开；w、h 按纹素"""
    gx, gy = int(w / step) + 3, int(h / step) + 3
    v = rng.random((gy, gx))
    x, y = np.meshgrid((np.arange(w) + 0.5) / step, (np.arange(h) + 0.5) / step)
    xi, yi = x.astype(int), y.astype(int)
    fx, fy = x - xi, y - yi
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    return (v[yi, xi] * (1 - fx) + v[yi, xi + 1] * fx) * (1 - fy) + (v[yi + 1, xi] * (1 - fx) + v[yi + 1, xi + 1] * fx) * fy


def patch(mode, hot, var, stage, cell=""):
    """地上的一块：边缘毛、没有描边（叠在一起看不出一块一块）。四格越来越碎"""
    w, h = CELLS[cell or mode + ("_hot" if hot else "_pit")][2:4]
    rng = np.random.default_rng((7 if mode == "k" else 77) * 100 + (50 if hot else 0) + var + (20 if cell else 0))
    x, y = np.meshgrid((np.arange(w) + 0.5) / w * 2 - 1, (np.arange(h) + 0.5) / h * 2 - 1)
    a = np.arctan2(y, x)
    edge = 0.80 + sum(rng.uniform(0.02, 0.065) * np.sin(k * a + rng.uniform(0, 6.28)) for k in range(2, 8))
    n1 = noise(w, h, 6.0, rng)
    n2 = noise(w, h, 2.6, rng)
    v = 1.0 - np.hypot(x, y) / edge + 0.50 * (n1 - 0.5) + 0.30 * (n2 - 0.5)
    if hot:   # 烧着的一洼：边不分瓣，几块挨着就连成一片
        v = 0.90 - np.hypot(x, y) ** 1.5 + 1.0 * (noise(w, h, 7.0, rng) - 0.5) + 0.85 * (n2 - 0.5)
    v[[0, -1], :] = -9
    v[:, [0, -1]] = -9
    on = v > [0.0, 0.22, 0.42, 0.62][stage]
    im = np.zeros((h, w, 4), np.uint8)
    t = noise(w, h, 4.0, rng) * 0.6 + n2 * 0.4
    if mode == "k":
        cols = [(255, 210, 128), (250, 118, 46), (196, 40, 24), (104, 18, 16)] if hot else [(66, 47, 48), (47, 32, 36), (92, 70, 68), (170, 54, 32)]
    else:
        cols = [(255, 240, 172), (255, 212, 96), (244, 166, 48), (196, 118, 34)] if hot else [(214, 176, 108), (190, 148, 84), (238, 208, 146), (166, 122, 62)]
    if hot:   # 芯最亮，越靠边越暗；后两格只剩暗的
        q = np.clip((v - [0.0, 0.22, 0.42, 0.62][stage]) / 0.5, 0, 1) + 0.35 * (t - 0.5)
        lv = np.where(q > [0.86, 1.02, 9, 9][stage], 0, np.where(q > [0.30, 0.36, 0.46, 9][stage], 1, np.where(q > [0.06, 0.08, 0.10, 0.22][stage], 2, 3)))
    else:
        lv = np.where(t > 0.66, 2, np.where(t < 0.36, 1, 0))
        lv = np.where((t > 0.485) & (t < 0.515) & (v > 0.35), 3, lv)
    for i, c in enumerate(cols):
        im[on & (lv == i)] = (*c, 255)
    return im


def bolt(i):
    """粗雷：深红边、红身、白芯，带岔；头尾都在正中，上下能接"""
    w, h = CELLS["bolt"][2:4]
    X, Y = G.grid(w, h)
    rng = np.random.default_rng([5, 21, 47][i])
    main_ = G.jag((w / 2, 0.0), (w / 2, float(h)), 19.0, rng, 4) + [(w / 2, float(h))]
    d = np.full(X.shape, 1e9)
    for j, (p, q) in enumerate(zip(main_, main_[1:])):
        k = 4.6 + 0.8 * math.sin(j * 2.2 + i)
        d = np.minimum(d, seg_d(X, Y, p, q, k, k)[0])
    for k in (2, 6, 10, 13):
        p = main_[k]
        sg = 1 if p[0] > (main_[k - 1][0] + main_[k + 1][0]) / 2 else -1
        q = (min(max(p[0] + sg * rng.uniform(15, 25), 3), w - 3), min(p[1] + rng.uniform(16, 30), h - 2))
        br = G.jag(p, q, 6.0, rng, 2) + [q]
        for j, (a, b) in enumerate(zip(br, br[1:])):
            d = np.minimum(d, seg_d(X, Y, a, b, 2.3 - 0.45 * j, 1.9 - 0.45 * j)[0])
    m = np.zeros(X.shape, int)
    m[d < 1.0] = 3
    m[d < -0.2] = 2
    m[d < -1.7] = 1
    return G.vote(m, w, h, [(255, 246, 238), (242, 74, 48), (126, 14, 12)], 0.42, edge=None, weight=[1.2, 1, 0.9])


def beam(f):
    """粗光柱：不是一整条，是几股光并着，中间一股白、边上几股金、越往外越细越稀。上下能接"""
    w, h = CELLS["beam"][2:4]
    im = np.zeros((h, w, 4), np.uint8)
    k = [1.0, 0.86, 0.56, 0.30, 0.12][f]
    rng = np.random.default_rng(909)
    x = np.arange(w) + 0.5 - w / 2
    y = np.arange(h)
    # 每股 [离中线几成, 半宽几成, 颜色档]：后画的压前面
    for off, hw, lv in [(-0.86, 0.045, 2), (0.80, 0.06, 2), (-0.66, 0.10, 2), (0.60, 0.12, 2), (0.0, 0.56, 2), (-0.62, 0.045, 1), (0.52, 0.05, 1), (0.02, 0.42, 1), (0.36, 0.05, 0), (-0.03, 0.25, 0)]:
        ph = rng.uniform(0, 6.28, 3)
        c = off * 26.0 * k + 0.7 * k * np.sin(math.tau * y / h + ph[0]) + 0.5 * k * np.sin(math.tau * 3 * y / h + ph[1])
        r = np.maximum(0.6 if f < 4 else 0.45, hw * 26.0 * k * (1.0 + 0.16 * np.sin(math.tau * 2 * y / h + ph[2])))
        if abs(off) > 0.55 and f >= 2:   # 边上的几股先断成一截截
            r = np.where((y + int(ph[0] * 9)) % 32 < [0, 0, 21, 12, 5][f], r, 0.0)
        a = np.abs(x[None, :] - c[:, None]) < r[:, None]
        im[a] = (*[(255, 252, 236), (255, 216, 98), (242, 156, 44)][min(2, lv + (1 if f >= 4 else 0))], 255)
    return im


def flare(f):
    w, h = CELLS["flare"][2:4]
    X, Y = G.grid(w, h)
    m = np.zeros(X.shape, int)
    k = [1.0, 0.84, 0.6][f]
    cy = h * 0.62
    ang = np.arctan2((Y - cy) * 2.2, X - w / 2)
    d = ((X - w / 2) / (44.0 * k)) ** 2 + ((Y - cy) / (11.0 * k)) ** 2
    jag = 0.10 * np.sin(ang * 9 + f * 2.0) + 0.09 * np.sin(ang * 17 + f) + 0.05 * np.sin(ang * 5 - f)
    m[d < 0.98 + jag] = 3
    m[d < 0.60 + jag] = 2
    m[d < 0.26 + jag * 0.6] = 1
    return G.vote(m, w, h, [(255, 252, 236), (255, 216, 98), (242, 156, 44)], 0.4, edge=None)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--preview", default="", help="另存一张 3 倍放大的预览")
    args = ap.parse_args()
    jobs, at = [], []
    for md, s0 in (("k", 3), ("l", 11)):
        for cell, seeds in ((md + "_l", [s0]), (md + "_m", [s0 + 1, s0 + 2]), (md + "_s", [s0 + 3]), (md + "_s2", [s0 + 4])):
            for v, sd in enumerate(seeds):
                for f in range(6):
                    jobs.append((md, cell, sd, f))
                    at.append((cell, v * 6 + f))
    for md, cell, seeds in (("s", "s_m", [21, 22]), ("s", "s_s", [23, 24]), ("s", "s_t", [25, 26]), ("k", "k_t", [27, 28])):
        for v, sd in enumerate(seeds):
            for f in range(6):
                jobs.append((md, cell, sd, f))
                at.append((cell, v * 6 + f))
    sets = {k: [None] * v[4] for k, v in CELLS.items()}
    with ProcessPoolExecutor(6) as ex:
        for (cell, i), im in zip(at, ex.map(burst, jobs)):
            sets[cell][i] = im
    for md in "kl":
        for hot in (False, True):
            for v in range(3):
                for s in range(4):
                    sets[md + ("_hot" if hot else "_pit")][v * 4 + s] = patch(md, hot, v, s)
    for cell, md, hot in (("k_dab", "k", False), ("s_dab", "l", False), ("k_ember", "k", True)):
        for v in range(3):
            for s in range(4):
                sets[cell][v * 4 + s] = patch(md, hot, v, s, cell)
    sets["bolt"] = [bolt(i) for i in range(3)]
    sets["beam"] = [beam(f) for f in range(5)]
    sets["flare"] = [flare(f) for f in range(3)]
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
    assert set(np.unique(sheet[:, :, 3])) <= {0, 255}
    Image.fromarray(sheet, "RGBA").save(OUT, optimize=True)
    print("land.png %d×%d，%d KB" % (*SIZE, os.path.getsize(OUT) // 1024))
    if args.preview:
        im = Image.new("RGBA", SIZE, (160, 156, 152, 255))
        im.alpha_composite(Image.fromarray(sheet, "RGBA"))
        im.resize((im.width * 3, im.height * 3), Image.NEAREST).convert("RGB").save(args.preview)
    if os.path.exists(GD):
        src = open(GD, encoding="utf-8").read()
        for name, v in CELLS.items():
            m = re.search(r'"%s": \[([\d, ]+)\]' % name, src)
            assert m and [int(q) for q in m.group(1).split(",")] == v, "twin_land.gd 的 CELLS 里 %s 该是 %s" % (name, v)


if __name__ == "__main__":
    main()
