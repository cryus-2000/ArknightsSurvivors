#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""提丰的特效帧条（docs/459，方向 A「白羽紫晕」）：箭身、拖尾、弓口、命中、S1 火苗、S2 羽弧、S3 箭雨与范围圈。
箭和插地黑箭实画；羽毛拖尾、紫晕、火苗、光柱都是透的（分级透明 + Bayer 抖边，不描黑边、不用放射尖刺）。终结技不在这里（用户定稿，照旧）。
带方向的帧条（arr / tr_* / mz_*）：右半圈 17 个方向（−90° 到 90°，每 11.25° 一个），往左射时整张翻过来；帧序 = 方向 × 每方向帧数 + 帧。
输出 game/art/fx/pxp/pxp_ty_*.png + game/data/pxp_typhon.json；1 图上像素 = 2 世界像素。
用法（仓库根目录）：python tools/pxplane_bake_typhon.py [--only tr,hit] [--preview 目录]，之后 Godot --import 一次、tools/asset_index.py 一次。"""
import argparse, json, math, os, sys
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pxsoft import Fr, strip, hexc, h1, fbm, sm, mask, line, puff

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART = os.path.join(ROOT, "game", "art", "fx", "pxp")
META = os.path.join(ROOT, "game", "data", "pxp_typhon.json")
VD, V1, V2, V3, V4, WH, BK = [hexc(c) for c in ("1e1030", "3b1d5e", "6b3fb3", "a57cf0", "d9c6ff", "f6f0ff", "0b0810")]
B0, B1, B2, B3 = [hexc(c) for c in ("b9c4ff", "7f86f5", "4b3fc4", "2a1f78")]
SHW = hexc("e4dfee")
PAL = [BK, VD, V1, V2, V3, V4, WH, SHW]
PALB = [BK, B3, B2, B1, B0, WH]
TAU = math.tau
ND = 17


def dirs():
    for i in range(ND):
        a = -math.pi / 2 + math.pi * i / (ND - 1)
        yield i, math.cos(a), math.sin(a)


# ---------------------------------------------------------------- 箭身：锚点 = 箭尖。四种：平时 / S1 蓝 / 满层黑箭 / 钉影大黑箭
def body(f, c, s, kind, S=1.0, x0=0.0, y0=0.0, plume=False, ext=0.0):
    """一支箭：细长箭头带两枚倒钩、单线箭杆一侧受光、两片往后掠的箭羽。kind 0 白 / 1 S1 蓝 / 2 黑 / 3 钉影大黑箭 / 4 刚插地转紫"""
    dark = kind in (2, 3)
    lit, shade, rim = (B0, B1, WH) if kind == 1 else (V4, V3, WH)
    main = BK if dark else (V4 if kind == 4 else WH)
    P = lambda u, v: (x0 - c * u - s * v, y0 - s * u + c * v)       # u 箭尖往后，v 侧向
    up = -1.0 if c >= 0 else 1.0                                    # 受光的一侧（朝上）
    line(f, P(5 * S, 0), P((20 + ext) * S, 0), BK if dark else (V3 if kind == 4 else SHW), 1)
    line(f, P(6 * S, up), P((17 + ext) * S, up), rim if dark else main, .95 if dark else .55)
    if kind == 3:
        line(f, P(5, -up), P(24, -up), BK, 1)
        line(f, P(8, -up * 2), P(20, -up * 2), V4, .7)
    elif not dark:
        line(f, P(7, -up), P(13, -up), shade, .62)
    for sd in (-1, 1):                                              # 箭羽：边上缺一两个口
        a, b = (15.0 + ext, 23.5 + ext)
        F = [P(a * S, sd * .4), P((a + 2.6) * S, sd * 2.6 * S), P((a + 5.2) * S, sd * 3.6 * S), P((b + .4) * S, sd * 3.7 * S), P((b - 2.0) * S, sd * .5)]
        on = sd == up
        f.over(((WH if on else V4) if plume else BK if dark else (main if on else lit)), np.where(mask(f, F), 1.0 if dark or on else .92, 0))
        line(f, F[0], F[2], (V3 if plume else rim if on else shade), 1 if on else .8)
        if plume:                                                   # 插地的大黑箭：白羽上斜着几道羽枝，羽根还是黑的
            for t in (17.6 + ext, 20.0 + ext, 22.2 + ext):
                line(f, P(t * S, sd * .8), P((t + 1.8) * S, sd * 2.9 * S), V3, .85)
            line(f, P(a * S, 0), P((b - 1.5) * S, 0), BK, 1)
        q = P((a + 4.8) * S, sd * 3.2 * S)
        f.px(q[0], q[1], shade, 1)
    H = [P(0, 0), P(4.4 * S, 1.5 * S), P(8.2 * S, 3.4 * S), P(6.2 * S, .7 * S), P(6.2 * S, -.7 * S), P(8.2 * S, -3.4 * S), P(4.4 * S, -1.5 * S)]
    f.over(main, np.where(mask(f, H), 1, 0))
    for a, b in ((0, 1), (1, 2), (0, 6), (6, 5)):
        line(f, H[a], H[b], WH if dark or (a, b) in ((0, 6), (6, 5)) else lit, 1)
    line(f, P(0, 0), P(5 * S, 0), main if not dark else V3, 1)
    f.px(x0, y0, WH, 1)
    return P


def arr():
    frs = []
    for kind in range(4):
        for i, c, s in dirs():
            f = Fr(69, 69, 34, 34)
            P = body(f, c, s, kind, 1.4 if kind == 3 else 1.0)
            f.glow(0, 0, "f6f0ff")
            f.glow(*P(4, 0), "b9c4ff" if kind == 1 else "d9c6ff")
            frs.append(f)
    return frs


# ---------------------------------------------------------------- 拖尾：锚点 = 箭羽末端；每方向 5 帧：刚离弓的两档短的 + 满长三拍
TL = {"n": 34, "s1": 40, "s2": 50, "d": 42}


def trail(kind):
    T0 = TL[kind]
    C = int(T0 * .5) + 9
    frs = []
    for i, c, s in dirs():
        for k in range(5):
            f = Fr(2 * C + 1, 2 * C + 1, C, C)                          # 图中心 = 拖尾中点，画的时候再挪回去
            T = T0 * (.34, .68, 1, 1, 1)[k]
            ph = k * 1.7
            x, y = f.x - c * T0 * .5, f.y - s * T0 * .5                 # 换回以箭羽末端为原点
            u = -(x * c + y * s)
            v = -x * s + y * c
            q = np.clip(u / T, 0, 1)
            on = (u > -3.5) & (u < T)
            n1 = fbm(u * .10 - ph * .55 + 40, v * .42 + 20, 3, 2)        # 顺着箭道拉长的丝
            n2 = fbm(u * .22 - ph * .8 + 10, v * .9 + 50, 7, 2)
            if kind == "s1":                                          # 蓝紫火舌：往后舔、边上分叉
                w = (1.6 + 3.6 * sm(0, .16, q)) * (1 - q) ** .55
                bend = np.sin(u * .32 - ph * 1.9) * 1.7 * q
                e = np.abs(v - bend) / (w + .3) + (n2 - .5) * 1.7 * (.35 + q)
                d = sm(1.12, .25, e) * (1 - q ** 2.2) * on
                f.soft(d, np.clip(1.02 - e * .62 - q * .62, 0, .999), [B3, B2, B1, B0, WH], (0, .28, .50, .74, .95))
                for j in range(5):                                     # 几点火星离开火舌
                    r = (h1(j * 3.1) + k * .23) % 1.0
                    if r < q.max() and k > 1:
                        uu, vv = T * (.35 + .6 * r), (h1(j * 5.7) - .5) * 13 * (.4 + r)
                        f.px(-(uu - T0 * .5) * c - vv * s, -(uu - T0 * .5) * s + vv * c, B0 if r < .5 else B1, .9)
                frs.append(f)
                continue
            # 中间一根长羽：羽轴亮、两边羽枝顺着往后斜、末端散开
            wid = {"n": 2.5, "s2": 3.6, "d": 3.4}[kind]
            w = wid * (.55 + .45 * sm(0, .12, q)) * (1 - q) ** .6
            wob = np.sin(u * .16 - ph) * 1.1 * q
            vv = v - wob
            barb = fbm(u * .55 + np.abs(vv) * .9 + 9, np.abs(vv) * .3 + 3, 13, 2)      # 斜着的羽枝
            e = np.abs(vv) / (w + .35)
            d = sm(1.2, .15, e + (barb - .5) * 1.3 * (.3 + q) + np.clip(q - .55, 0, 1) * (n1 - .2) * 2.2) * on
            tone = np.clip(1.05 - e * .55 - q * .95 + (n1 - .5) * .5, 0, .999)
            if kind == "d":                                           # 满层：紫黑的羽，边上一圈冷紫
                f.soft(d * .9, np.clip(.05 + e * .62 - q * .15 + (n1 - .5) * .4, 0, .999), [BK, VD, V2, V3, V4], (0, .24, .42, .60, .78))
            else:
                mist = sm(1.0, .1, np.abs(vv) / (w * 1.9 + 1.2) + (n1 - .5) * 1.1) * on * (1 - q) ** .7        # 外面一层很淡的紫晕
                f.soft(mist * .85, np.clip(.75 - q * .8, 0, .999), [V2, V3], (0, .10, .20, .30, .40))
                f.soft(d, tone, [V2, V3, V4, WH], (0, .26, .48, .74, .95))
            m = (np.abs(vv) < .55) & on & (q < .62)
            f.over(WH if kind != "d" else V4, np.where(m, .95 - q * .7, 0))
            if kind == "s2":                                           # S2：两翼往后张开的白色羽弧（连着的，越往后越细越淡）
                for sd in (-1, 1):
                    q2 = np.clip((u + 14) / (T * .56 + 14), 0, 1)
                    vc = sd * (1.2 + 8.6 * q2 ** .70)
                    th = 1.6 * np.sin(np.clip(q2 * 1.04, 0, 1) * math.pi) ** .7 + .15
                    o2 = (u > -14) & (q2 < 1)
                    e2 = np.abs(v - vc) / th
                    d2 = sm(1.25, .35, e2) * o2
                    inn = sd * (v - vc) < 0
                    feath = sm(7.5, 0, np.abs(v - vc)) * inn * o2 * sm(.34, .62, fbm(u * .30 + np.abs(v) * .6 - ph * .5, np.abs(v) * .35, 23, 2)) * (1 - q2) ** .5
                    f.soft(feath * .8, np.clip(.9 - q2, 0, .999), [V2, V3, V4], (0, .12, .24, .36, .5))
                    f.soft(d2, np.clip(1.05 - q2 * 1.05, 0, .999), [V2, V3, V4, WH], (0, .26, .46, .66, .86))
            frs.append(f)
    return frs


# ---------------------------------------------------------------- 小羽毛：命中和爆发里往外飘的
def feather(f, x, y, a, ln, w, al=1.0, dark=False, blue=False):
    """一片羽：弯的羽轴，受光半边白、背光半边淡紫，尾端缺一个口"""
    c, s = math.cos(a), math.sin(a)
    bend = .16 * ln * (1 if c >= 0 else -1)
    P = lambda t, v: (x + c * ln * t - s * (v + bend * t * t), y + s * ln * t + c * (v + bend * t * t))
    hi, lo, ed = (B0, B1, WH) if blue else ((V1, BK, V4) if dark else (WH, V4, V3))
    up = -1 if c >= 0 else 1
    f.over(lo, np.where(mask(f, [P(.05, 0), P(.35, -up * w * .8), P(.75, -up * w), P(.98, -up * w * .35), P(.86, 0)]), al * .9, 0))
    f.over(hi, np.where(mask(f, [P(.05, 0), P(.30, up * w * .8), P(.70, up * w), P(1.0, up * w * .3), P(.9, 0)]), al, 0))
    for t in np.linspace(-.18, .82, int(ln) + 2):
        q = P(t, 0)
        f.px(q[0], q[1], ed, al)


def cloud(f, cx, cy, rx, ry, seed, k, fade, pal, lad, lean=0.0, sc=.17):
    """一团紫晕：外缘一线亮、里面空一点看得见地，往后从稀处化掉"""
    d, t = puff(f, cx, cy, rx, ry, seed, k, fade, lean, sc)
    core = np.clip(1 - np.hypot((f.x - cx) / (rx * .8), (f.y - cy) / (ry * .8)), 0, 1)
    f.soft(d * (1 - .45 * core * min(1, k * 2.5)), np.clip(t * 1.05 - .04, 0, .999), pal, lad)


# ---------------------------------------------------------------- 命中：箭钻进去的一点白 → 紫晕翻开 → 几片羽毛散开往下飘
def hit(kind, v, n=8):
    """n 普攻 / s1 蓝火 / s2 大羽 / d 满层黑羽"""
    R = {"n": 1.0, "s1": 1.1, "s2": 1.45, "d": 1.25}[kind]
    W = int(58 * R) | 1
    blue, dark = kind == "s1", kind == "d"
    frs = []
    for i in range(n):
        f = Fr(W, W, W // 2, W // 2 + 2)
        k = i / (n - 1.0)
        op = 1 - (1 - min(1.0, (i + 1) / 4.0)) ** 2
        fade = 1 - max(0.0, (k - .22) / .78)
        pal = [B3, B2, B1, B0] if blue else ([BK, VD, V1, V3] if dark else [V2, V3, V3, V4])
        cloud(f, 1.5, -2 - 3 * k, (7 + 12 * op) * R, (5.5 + 8.5 * op) * R, v * 3 + 5, k, fade, pal, (0, .16, .30, .44, .58) if not dark else (0, .24, .40, .56, .68))
        if blue:                                                      # 蓝火舌往上舔两下
            for j in range(4):
                x0 = (j - 1.5) * 6.5 * R * (.5 + .5 * op) + 2 * (h1(v + j) - .5)
                hh = (6 + 7 * h1(v * 3 + j * 1.9)) * R * math.sin(min(1, .25 + k * 1.25) * math.pi)
                if hh > 1.5:
                    uy = (3 * R - f.y) / hh
                    ww = 2.9 * R * np.clip(1 - uy, 0, 1) ** .8 * sm(-.05, .30, uy)
                    d = sm(1.15, .2, np.abs(f.x - x0 - np.sin(uy * 3.2 + i * 1.4 + j) * 1.3 * uy) / (ww + .2)) * (uy > 0) * (uy < 1)
                    f.soft(d, np.clip(1.05 - uy * .8, 0, .999), [B2, B1, B0, WH], (0, .3, .5, .75, .95))
        nf = {"n": 2, "s1": 1, "s2": 4, "d": 3}[kind]
        for j in range(nf):                                            # 羽毛：先被冲出去，再晃着落
            if i < 1 or k > .62 + .38 * h1(v * 2 + j * 3.3):
                continue
            a = -math.pi * (.08 + .84 * (j + .25 + .5 * h1(v + j * 1.3)) / nf)
            sp = (9 + 11 * h1(v * 5 + j * 2.1)) * R
            x = math.cos(a) * sp * op
            y = math.sin(a) * sp * op * .72 + 16 * k * k * R + 1.2 * math.sin(i * 1.1 + j)
            ln = (8.0 + 4.0 * h1(v + j * 4.7)) * (1.12 if kind == "s2" else 1)
            feather(f, x, y, a + math.pi * .5 * (h1(j * 7.7 + v) - .5) + k * 1.6 * (1 if j % 2 else -1), ln, 2.3, 1.0 if k < .55 else .7, dark, blue)
        if i <= 1:                                                    # 白芯：斜着一枚小四芒，第二拍就收
            L = (6.5 * R, 3.6 * R)[i]
            for ax, ay, m in ((1, 0, 1), (0, 1, .8)):
                q = np.abs(f.x * ay - f.y * ax) * (L / 1.6) + np.abs(f.x * ax + f.y * ay)
                f.over(WH, np.where(q < L * m, 1, 0))
            f.over(WH if not dark else BK, np.where(np.hypot(f.x, f.y) < (2.2, 1.0)[i] * R, 1, 0))
            f.glow(0, 0, "f6f0ff"); f.glow(3, 0, "d9c6ff"); f.glow(-3, 0, "d9c6ff")
        frs.append(f)
    return frs


# ---------------------------------------------------------------- 弓口：S1 一团往前舔的蓝火；S2 一枚长芒 + 两片往后甩的羽
def muzzle(kind, n=5):
    C = 23
    frs = []
    for i, c, s in dirs():
        for k in range(n):
            f = Fr(2 * C + 1, 2 * C + 1, C, C)
            u = f.x * c + f.y * s
            v = -f.x * s + f.y * c
            q = k / (n - 1.0)
            if kind == "s1":
                L = (13, 19, 17, 13, 9)[k]
                st = (0, 0, 3, 7, 11)[k]
                t = np.clip((u - st) / L, 0, 1)
                w = 4.6 * np.sin(np.clip(t * .9 + .12, 0, 1) * math.pi) ** .8 * (1 - q * .45)
                e = np.abs(v - np.sin(u * .38 + k * 1.3) * 1.5 * t) / (w + .2) + (fbm(u * .2 - k * .9 + 30, v * .45 + 30, 5, 2) - .5) * 1.8 * (.3 + t)
                d = sm(1.1, .2, e) * (u > st - 1) * (u < st + L) * (1 - q * .35)
                f.soft(d, np.clip(1.08 - t * .55 - e * .4 - q * .35, 0, .999), [B3, B2, B1, B0, WH], (0, .28, .5, .74, .95))
            else:
                if k <= 2:
                    Lf, Lb, Ls = ((15, 7, 7), (19, 5, 4), (12, 0, 2))[k]
                    la = np.where(u >= 0, Lf, Lb + .01)
                    d1 = np.abs(v) * (1.0 + np.abs(u) / la * 2.2) + np.abs(u) / la * 1.9
                    f.over(V4, np.where((d1 < 2.6) & (np.abs(u) < la), .62, 0))
                    f.over(WH, np.where((d1 < 1.9) & (np.abs(u) < la), 1, 0))
                    f.over(WH, np.where(np.abs(u) * (Ls / 1.3) + np.abs(v) < Ls, 1, 0))
                    f.glow(0, 0, "f6f0ff"); f.glow(c * 5, s * 5, "d9c6ff")
                for sd in (-1, 1):
                    a = math.atan2(s, c) + math.pi - sd * (.62 - .22 * q)
                    r = 2.5 + 6.5 * (1 - (1 - q) ** 2)
                    if k < n - 1 or sd > 0:
                        feather(f, math.cos(a) * r, math.sin(a) * r, a - sd * .12, 11 - 3 * q, 2.1, 1 if k < 3 else .62)
            frs.append(f)
    return frs


# ---------------------------------------------------------------- S1 常驻：脚边的蓝紫火苗（三种高矮，8 帧循环）；起手一圈猛地窜高
def flame(f, x0, hh, w0, ph, y0=0.0, al=1.0, pal=None):
    uy = (y0 - f.y) / hh
    ww = w0 * np.clip(1 - uy, 0, 1) ** .75 * np.clip(.35 + uy * 4.2, 0, 1)
    sw = np.sin(uy * 3.4 - ph) * (1.0 + hh * .05) * uy
    nz = fbm(f.x * .32 + x0 * .7 + 30, f.y * .22 + ph * .72 + 30, 17, 2, 0)
    e = np.abs(f.x - x0 - sw) / (ww + .15) + (nz - .5) * 1.25 * np.clip(uy, 0, 1)
    d = sm(1.12, .22, e) * (uy > 0) * (uy < 1.02) * al * np.clip(.30 + uy * 3.4, 0, 1)
    f.soft(d, np.clip(.98 - uy * .50 - e * .50 - np.clip(.24 - uy, 0, 1) * 2.4, 0, .999), pal or [B3, B2, B1, B1, B0, WH], (0, .24, .44, .66, .88))


def flames(v, n=8):
    frs = []
    H = (9, 13, 17)[v]
    for i in range(n):
        f = Fr(17, 27, 8, 23)
        ph = i / n * TAU
        flame(f, 0, H * (1 + .22 * math.sin(ph + v)), 3.2 + v * .5, ph, .5)
        flame(f, 3.2, H * (.52 + .12 * math.sin(ph * 2 + v)), 2.0, ph + 2, .5)
        t = (i / n + .3 * v) % 1.0
        if t < .8:
            f.px(1.5 * math.sin(t * 7 + v), -H - 6 * t, B0 if t < .45 else B1, .9)
        if v == 2 and i % 4 < 2:
            f.glow(0, -H * .5, "7f86f5")
        frs.append(f)
    return frs


def shroud(n=8):
    """S3 永恒狩猎：身子两侧一层紫焰往上舔，中间留空，不糊住她"""
    frs = []
    for i in range(n):
        f = Fr(49, 47, 24, 40)
        ph = i / n * TAU
        for j, (x, h, w) in enumerate(((-19, 12, 3.0), (-14, 23, 4.0), (-10, 13, 2.4), (19, 13, 3.0), (14, 21, 4.0), (10, 15, 2.4))):
            flame(f, x, h * (1 + .20 * math.sin(ph + j * 1.9)), w, ph + j * 2.3, 2 - abs(x) * .06, .82, [VD, V2, V2, V3, V4, WH])
        for j in range(5):
            t = (i / n + j / 5.0 * 1.0 + .13 * j) % 1.0
            x = (-15, 13, -9, 17, 3)[j] + 1.6 * math.sin(t * 6 + j)
            f.px(x, -12 - 26 * t, WH if t < .35 else V4, 1 if t < .6 else .6)
        if i % 4 < 2:
            f.glow(-12, -10, "a57cf0"); f.glow(12, -10, "a57cf0")
        frs.append(f)
    return frs


def star(n=5):
    """S3 每轮放箭：弓口一颗紫色大四芒星，芒是收尖的，外面一团紫晕（原作实机的那颗大十字星）"""
    frs = []
    for i in range(n):
        f = Fr(63, 63, 31, 31)
        k = i / (n - 1.0)
        cloud(f, 0, 0, 9 + 10 * k, 8 + 9 * k, 77, min(1, k * .9), 1 - k * .9, [V2, V3, V3, V4], (0, .14, .28, .42, .56))
        L, w = ((22, 2.7), (30, 2.1), (23, 1.3), (12, .7), (0, 0))[i]
        if L:                                                         # 四根芒：根上圆、往外收成一线，颜色跟着从白到紫
            for ax, ay, m in ((1, 0, .80), (0, 1, 1.0)):
                a, b = np.abs(f.x * ax + f.y * ay), np.abs(f.x * ay - f.y * ax)
                t = np.clip(1 - a / (L * m), 0, 1)
                hw = w * t ** 1.9 + .35
                f.soft(sm(hw * 2.2 + 1.0, hw * .6, b) * t ** .35 * (a < L * m) * (1, 1, .85, .7, 0)[i], np.clip(1.10 - b / (hw * 2.2 + 1) * .75 - (1 - t) * .85 - k * .2, 0, .999), [V2, V3, V4, WH], (0, .26, .48, .74, 1.0))
            f.over(WH, np.where(np.hypot(f.x, f.y) < (3.4, 2.4, 1.2, 0, 0)[i], 1, 0))
        if i <= 1:
            f.glow(0, 0, "f6f0ff"); f.glow(0, -8, "d9c6ff"); f.glow(0, 8, "d9c6ff"); f.glow(8, 0, "d9c6ff"); f.glow(-8, 0, "d9c6ff")
        frs.append(f)
    return frs


STK = [-.30 + .075 * i for i in range(9)]                              # 钉影黑箭的倾角（弧度），seg_typhon 给的是 ±0.12–0.30，终结技 ±0.32


def stake():
    """精二钉影 / 终结技：斜插进影子的大黑箭；每个倾角两帧：平时、箭根亮起"""
    frs = []
    for a in STK:
        ux, uy = math.sin(a) * 1.4, -math.cos(a)
        m = math.hypot(ux, uy)
        for lit in (0, 1):
            f = Fr(37, 40, 18, 34)
            c, s_ = -ux / m, -uy / m                                    # 箭尖朝下
            body(f, c, s_, 3, 1.25, c * 11, s_ * 11, True, 4)
            f.a = np.where(f.y > .5, 0, f.a)
            rr = np.hypot(f.x / 5.5, (f.y - 1) / 1.6)
            f.over(VD, np.where(rr < 1.25, .55, 0))
            f.over(V4 if lit else V2, np.where((rr < 1) & (f.y > 0), .95 if lit else .75, 0))
            if lit:
                f.glow(0, 0, "d9c6ff")
            frs.append(f)
    return frs


def flare(n=8):
    frs = []
    for i in range(n):
        f = Fr(72, 50, 36, 42)
        k = i / (n - 1.0)
        up = math.sin(min(1.0, .22 + k * 1.5) * math.pi * .5) * (1 - max(0.0, (k - .45) / .55) ** 1.4)
        for back in (1, 0):
            for j in range(8):
                x = (j - 3.5) * 7.4 * (.75 + .25 * min(1, k * 3)) + 3 * (h1(j * 2.3 + back) - .5) + back * 3
                hh = (15 + 21 * h1(j * 3.7 + back * 5)) * (1 - abs(j - 3.5) / 7.5) * up * (.72 if not back else 1)
                if hh > 2.5:
                    flame(f, x, hh, 3.4 + 1.2 * h1(j + back), i * 1.5 + j * 2.1, 3 - back * 3 + 2 * (1 - abs(j - 3.5) / 4), .75 if back else 1)
        if i <= 2:
            f.glow(0, -10, "b9c4ff"); f.glow(-12, -6, "7f86f5"); f.glow(12, -6, "7f86f5")
        frs.append(f)
    return frs


# ---------------------------------------------------------------- S2 常驻：身侧两道羽弧，光顺着羽弧慢慢往上走；起手两道羽弧往外张开
def arc(f, sd, rr, sy, half, th, lead, al, barbs=1.0, lean=.20):
    """一道羽弧：外缘一线亮、里面羽枝顺着弧往里斜；lead 0..1 = 亮光走到哪儿"""
    xs = f.x * sd + f.y * lean                                       # 上头往外撇：像收着的一对翅膀，不是一对括号
    an = np.arctan2(f.y / sy, xs)
    rad = np.hypot(xs, f.y / sy)
    t = np.clip(1 - np.abs(an) / half, 0, 1)
    on = (t > 0) & (xs > 0)
    w = th * t ** .6
    e = (rr - rad) / (w + .1)                                        # 0 外缘 → 1 里侧
    body = sm(-.35, .05, e) * sm(1.7, .2, e) * on
    comb = fbm(an * rr * .42 + (rr - rad) * .55 + 40, (rr - rad) * .22 + 20, 29, 2)
    fe = sm(3.8, .6, e) * (e > .1) * on * sm(.36, .66, comb) * barbs
    pos = (.5 - an / (2 * half))                                     # 从下往上 0..1
    lit = np.exp(-((pos - lead) / .20) ** 2)
    f.soft(fe * .75 * al, np.clip(.25 + lit * .6, 0, .999), [V2, V3, V4], (0, .10, .20, .32, .46))
    f.soft(body * al, np.clip(.30 + t * .32 + lit * .55, 0, .999), [V2, V3, V4, WH], (0, .28, .5, .76, 1.0))


def aura(n=16):
    frs = []
    for i in range(n):
        f = Fr(57, 57, 28, 28)
        ph = i / n * TAU
        for sd in (-1, 1):
            arc(f, sd, 20.0 + .8 * math.sin(ph + sd), 1.2, .74 + .05 * math.sin(ph), 2.5, ((i / n * 1.5 + (.4 if sd > 0 else 0)) % 1.5) - .25, .70)
        for j in range(3):                                             # 三粒白光慢慢往上
            t = (i / n + j / 3.0) % 1.0
            x, y = (j - 1) * 8 + 2 * math.sin(t * 6 + j), 14 - 32 * t
            if .06 < t < .9:
                f.px(x, y, WH, 1 if t < .7 else .62)
                if .2 < t < .55:
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        f.px(x + dx, y + dy, V4, .62)
        if i % 4 < 2:
            f.glow(20, -4, "d9c6ff"); f.glow(-20, -4, "d9c6ff")
        frs.append(f)
    return frs


def aura_go(n=8):
    frs = []
    for i in range(n):
        f = Fr(97, 91, 48, 46)
        k = i / (n - 1.0)
        op = 1 - (1 - k) ** 2.2
        for sd in (-1, 1):
            arc(f, sd, 10 + 30 * op, 1.12, .78 - .18 * k, (7.0 * (1 - k) + 1.6), .1 + 1.1 * k, 1 - max(0, (k - .4) / .6) ** 1.3, 1.0, .24)
        for j in range(6):
            if k > .55 + .45 * h1(j * 2.7) or i < 1:
                continue
            a = -math.pi * (j + .5) / 6 + (h1(j) - .5) * .7
            r = 34 * op * (.55 + .45 * h1(j * 3.9))
            feather(f, math.cos(a) * r, math.sin(a) * r * .8 + 12 * k * k, a + 1.2 * (h1(j * 5.1) - .5) + k * 1.4 * (1 if j % 2 else -1), 9 + 4 * h1(j * 8.3), 2.4, 1 if k < .55 else .62)
        if i <= 1:
            f.glow(0, 0, "f6f0ff")
        frs.append(f)
    return frs


# ---------------------------------------------------------------- S3：竖着落下的白箭（箭 + 一道长光尾）；插地两拍后冷成黑箭，最后散掉
def rain(n=3):
    frs = []
    for i in range(n):
        f = Fr(15, 104, 7, 98)
        u = -f.y
        q = np.clip((u - 20) / 74, 0, 1)
        w = 2.6 * (1 - q) ** .8 + .3
        nz = fbm(f.x * .8 + 20, u * .06 + i * 2.7 + 20, 5, 2)
        d = sm(1.2, .1, np.abs(f.x) / w + np.clip(q - .3, 0, 1) * (nz - .25) * 2.6) * (u > 12) * (q < 1)
        f.soft(d, np.clip(1.0 - q * 1.05 - np.abs(f.x) * .10, 0, .999), [V2, V3, V4, WH], (0, .16, .32, .50, .72))
        f.over(WH, np.where((f.x == 0) & (u > 4) & (q < .34), .9, 0))
        body(f, 0, 1, 0, 1.1)
        f.glow(0, 0, "f6f0ff"); f.glow(0, -8, "d9c6ff")
        frs.append(f)
    return frs


# 竖插在地上的雨箭：手摆的像素（箭尾一格弦口，两片窄羽往上掠，杆一侧一线亮边）。k 黑 v 羽枝 l 左边线 r 右边线（受光）
PIN = """
...k...
...k...
l..k..r
lk.k.kr
lkvkvkr
lkkkkkr
lvkkkvr
lkvkvkr
lkkkkkr
lvkkkvr
lkvkvkr
.lkkkr.
..lkr..
""".split() + ["...kr.."] * 15


def upright(f, tone):
    K, V, L, Rr = ((V4, V3, V3, WH), (V2, V3, V3, WH), (BK, V2, V2, V4))[tone]
    for j, row in enumerate(PIN):
        for i, ch in enumerate(row):
            if ch != ".":
                f.px(i - 3, j - len(PIN) + 1, {"k": K, "v": V, "l": L, "r": Rr}[ch], 1)


def pin():
    """0–1 刚插下（白、紫），2 黑箭立着，3–6 化成紫灰散掉；箭头埋进地里几格"""
    frs = []
    for i in range(7):
        f = Fr(17, 34, 8, 29)
        k = 0 if i < 3 else (i - 2) / 4.2
        upright(f, min(i, 2))
        f.a = np.where(f.y > .5, 0, f.a)                              # 地面以下的不画
        if k > 0:
            nz = fbm(f.x * .5 + 7, f.y * .3 + 7, 31, 2)
            f.a = np.where(nz * .7 + f.b * .3 < k * 1.05, 0, f.a)
            for j in range(5):
                f.px((h1(j * 3.1 + i) - .5) * 12, -24 * h1(j * 5.3) - 3 * i + 6, V3 if j % 2 else V2, .7)
        g_ = {0: (V4, .9), 1: (V3, .8), 2: (V2, .62)}.get(i, (V2, .45))
        f.over(g_[0], np.where(np.hypot(f.x / 4.6, (f.y - 1) / 1.5) < 1, g_[1] * (1 - k * .8), 0))      # 箭根压实的一小片
        if i == 0:
            f.glow(0, -2, "f6f0ff")
        frs.append(f)
    return frs


def impact(big, n=9):
    """落地：一道贴地往两边推开的紫晕 + 往上翻的羽毛；big = 每轮最后那支重箭"""
    S = 1.7 if big else 1.0
    frs = []
    for i in range(n):
        f = Fr(int(66 * S) | 1, int(46 * S), int(33 * S), int(33 * S))
        k = i / (n - 1.0)
        op = 1 - (1 - min(1.0, (i + 1) / 5.0)) ** 2
        fade = 1 - max(0.0, (k - .2) / .8)
        for sd in (-1, 1):                                             # 两股贴地往外翻的尘光
            cloud(f, sd * (5 + 15 * op) * S, -(2.5 + 3 * op) * S, (7 + 8 * op) * S, (4.5 + 4.5 * op) * S, 3 + (sd > 0) * 4 + big * 9, k, fade, [V2, V3, V3, V4], (0, .16, .30, .44, .58), .2 * sd)
        m = 6 if big else 2
        for j in range(m):
            if i < 1 or k > .6 + .4 * h1(j * 3.3 + big):
                continue
            a = -math.pi * (.12 + .76 * (j + .5) / m) + .35 * (h1(j * 1.9) - .5)
            sp = (12 + 14 * h1(j * 2.7 + big)) * S
            x, y = math.cos(a) * sp * op, math.sin(a) * sp * op * 1.05 + 26 * k * k * S - 2
            feather(f, x, y, a + 1.4 * (h1(j * 7.1) - .5) + k * 2 * (1 if j % 2 else -1), (8 + 4 * h1(j * 4.1)) * (1.2 if big else 1), 2.2 + .5 * big, 1 if k < .55 else .62, dark=j % 3 == 2)
        if i <= 1:
            L = ((13, 8) if big else (8, 5))[i]
            q = np.abs(f.y + 3) * (L / 1.8) + np.abs(f.x)
            f.over(WH, np.where(q < L * 1.25, 1, 0))
            q = np.abs(f.x) * (L / 1.8) + np.abs(f.y + 3)
            f.over(WH, np.where(q < L, 1, 0))
            f.glow(0, -3, "f6f0ff"); f.glow(6 * S, -2, "d9c6ff"); f.glow(-6 * S, -2, "d9c6ff")
        frs.append(f)
    return frs


def column(big, n=5):
    """原作落点那道竖直紫光：透的，芯一线白，往上越来越淡、两边抖散，几拍收成一线"""
    W, H = (31, 110) if big else (19, 78)
    frs = []
    for i in range(n):
        f = Fr(W, H, W // 2, H - 4)
        k = i / (n - 1.0)
        u = np.clip(-f.y / (H - 6), 0, 1)
        w = (W * .40) * (1 - k * .82) * (1 - u * .55)
        nz = fbm(f.x * .35 + 9, f.y * .05 + i * 1.9 + 9, 47, 2)
        e = np.abs(f.x) / (w + .2) + (nz - .5) * .9
        d = sm(1.15, .1, e) * (1 - u) ** .8 * (f.y <= 0) * (1 - k * .55)
        f.soft(d, np.clip(.98 - e * .7 - u * .35 - k * .3, 0, .999), [V2, V3, V4, WH], (0, .12, .26, .42, .62))
        f.over(WH, np.where((f.x == 0) & (f.y <= 0) & (u < .72 - k * .3), np.clip(1.0 - u * .9 - k * .5, 0, 1), 0))
        if i <= 1:
            f.glow(0, -6, "d9c6ff")
        frs.append(f)
    return frs


def ring(hot, n=None):
    """S3 箭雨范围圈（她唯一的圈，半径就是真范围）：一圈细的亮边贴着地，三段羽光顺着圈慢慢走；hot = 落地那一拍整圈亮起来往里漾一下"""
    n = n or (6 if hot else 12)
    R = 50.0
    frs = []
    for i in range(n):
        f = Fr(109, 59, 54, 29)
        an = np.arctan2(f.y * 2.0, f.x)
        rad = np.hypot(f.x, f.y * 2.0)
        yk = np.sqrt((f.x / np.maximum(rad, 1)) ** 2 + (f.y * 4.0 / np.maximum(rad, 1)) ** 2)                # 椭圆上换算回屏幕距离
        dist = (R - rad) / np.maximum(yk, .6)                          # > 0 圈里
        ph = (an / TAU * 3 + (0 if hot else i / n)) % 1.0
        comet = np.clip(1 - ph / .62, 0, 1)
        if hot:
            k = i / (n - 1.0)
            wave = np.clip(1 - dist / 13.0, 0, 1) ** 1.5 * (dist > 0) * (1 - k) ** 1.2                      # 只往圈里漏一层光，不另起一圈
            f.soft(wave * .8, np.clip(.7 - k * .5, 0, .999), [V2, V3, V4], (0, .12, .24, .38, .5))
            f.soft(sm(1.7, .4, np.abs(dist)) * (1 - k * .9), np.clip(1.05 - k * .9, 0, .999), [V2, V3, V4, WH], (0, .3, .55, .8, 1))
            if i < 2:
                for j in range(6):
                    f.glow(math.cos(j / 6 * TAU) * R, math.sin(j / 6 * TAU) * R * .5, "d9c6ff")
        else:
            f.soft(sm(1.15, .35, np.abs(dist)) * .9, np.clip(.30 + comet * .75, 0, .999), [V2, V3, V4, WH], (0, .36, .56, .78, .95))
            w = 6.5 * comet ** .8
            comb = fbm(an * 9 + dist * .5 + 40, dist * .3 + 20, 53, 2)
            fe = sm(1.0, .1, dist / (w + .1)) * (dist > .5) * (comet > 0) * sm(.34, .62, comb + comet * .15)
            f.soft(fe * .85, np.clip(comet * .95, 0, .999), [V2, V3, V4], (0, .10, .22, .34, .48))
        frs.append(f)
    return frs


def build(only):
    S = {"arr": (arr, 0), "ring": (lambda: ring(0), 1), "ring_h": (lambda: ring(1), 0), "rain": (rain, 1), "pin": (pin, 0),
         "imp": (lambda: impact(0), 0), "imp_b": (lambda: impact(1), 0), "col": (lambda: column(0), 0), "col_b": (lambda: column(1), 0),
         "aura": (aura, 1), "aura_go": (aura_go, 0), "flare": (flare, 0), "shroud": (shroud, 1), "mz_s3": (star, 0), "stk": (stake, 0)}
    for k in TL:
        S["tr_" + k] = (lambda k=k: trail(k), 0)
    for k in ("s1", "s2"):
        S["mz_" + k] = (lambda k=k: muzzle(k), 0)
    for k in ("n", "s1", "s2", "d"):
        for v in range(2):
            S["hit_%s%d" % (k, v)] = (lambda k=k, v=v: hit(k, v), 0)
    for v in range(3):
        S["fl_%d" % v] = (lambda v=v: flames(v), 1)
    out = {}
    for k, (fn, loop) in S.items():
        if only and not any(k.startswith(o) for o in only):
            continue
        im, m, _ = strip(fn(), 15, bool(loop), PAL + PALB if k in ("arr",) else (PALB if "s1" in k or k.startswith("fl") else PAL))
        if k.startswith("tr_"):
            m["emit"] = [[] for _ in range(m["n"])]
        out[k] = (im, m)
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="")
    ap.add_argument("--preview", default="")
    a = ap.parse_args()
    res = build([x for x in a.only.split(",") if x])
    if a.preview:
        os.makedirs(a.preview, exist_ok=True)
        for k, (im, m) in res.items():
            im.save(os.path.join(a.preview, k + ".png"))
        json.dump({k: m for k, (im, m) in res.items()}, open(os.path.join(a.preview, "meta.json"), "w"))
        return
    meta = json.load(open(META, encoding="utf-8")) if os.path.exists(META) else {}
    meta["_doc"] = "提丰的特效帧条（docs/459）：tools/pxplane_bake_typhon.py 生成，不手改"
    for k, (im, m) in res.items():
        im.save(os.path.join(ART, "pxp_ty_%s.png" % k), optimize=True)
        meta[k] = m
    json.dump(meta, open(META, "w", encoding="utf-8", newline="\n"), ensure_ascii=False, separators=(",", ":"))
    print("strips", len(res), "kpx", sum(im.size[0] * im.size[1] for im, m in res.values()) // 1000, "KB", sum(os.path.getsize(os.path.join(ART, "pxp_ty_%s.png" % k)) for k in res) // 1024)


if __name__ == "__main__":
    main()
