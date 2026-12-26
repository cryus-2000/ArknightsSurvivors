#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""圣聆初雪的软特效帧条（docs/459）：S1 雪雾、S2 夜空、S3 雪旋涡、霜涛雪浪、命中雪团、终结技的雪幕与暖光、积雪地面图块。
雪和光都是透的（分级透明 + Bayer 抖边，不描黑边），只有前沿一线亮；配色照 fx_pxplane_sb.gd 原有的那几色。
输出 game/art/fx/pxp/pxp_sb_*.png + game/data/pxp_sbell2.json；1 图上像素 = 2 世界像素。
用法（仓库根目录）：python tools/pxplane_bake_sbell2.py [--only gust,sky] [--preview 目录]，之后 Godot --import 一次、tools/asset_index.py 一次。"""
import argparse, json, math, os, sys
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pxsoft import Fr, strip, hexc, h1, fbm, sm, _vn, mask, line, puff

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART = os.path.join(ROOT, "game", "art", "fx", "pxp")
META = os.path.join(ROOT, "game", "data", "pxp_sbell2.json")
WH, IC, SA, CY, NV = [hexc(c) for c in ("dcecff", "9fd8ff", "3a78d8", "7fd4f2", "16234a")]
BE, BE2, LT = [hexc(c) for c in ("a07a4a", "d2a964", "f2d48e")]
WW = hexc("f2f8ff")
M1 = SA * .55 + IC * .45       # 斗篷浅蓝与宝蓝之间的一档（雪雾背光面）
G0, G1, G2, G3, GS = [hexc(c) for c in ("76879b", "8c9eb2", "a5b6c8", "d6e2ee", "1c2840")]   # 雪地的五档灰白
SNOW = [SA * .8 + NV * .2, M1, IC, WH, WW]      # 雪雾：暗 → 亮
TAU = math.tau
NV2, NV3 = NV * .7 + SA * .3, NV * .42 + SA * .58
PAL = [NV * .75, NV, NV2, NV3, SA * .75 + CY * .25, SA, SNOW[0], M1, IC, WH, WW, BE, BE2, LT, hexc("fff0c4")]


# ---------------------------------------------------------------- S1 铃音吹雪：一整片雪雾带往前横扫，前沿是翻卷的雪浪头，后面拖着风痕
def gust(deg, R=88.0, n=10):
    a0 = math.radians(deg)
    half = 0.98
    ca, sa = math.cos(a0), math.sin(a0)
    ex = R * 1.12
    pts = [(math.cos(a0 + t) * ex, math.sin(a0 + t) * ex * .86) for t in np.linspace(-half, half, 9)] + [(0, 0)]
    x0, x1 = min(p[0] for p in pts) - 12, max(p[0] for p in pts) + 12
    y0, y1 = min(p[1] for p in pts) - 12, max(p[1] for p in pts) + 12
    w, h, ox, oy = int(x1 - x0), int(y1 - y0), int(-x0), int(-y0)
    frs = []
    for i in range(n):
        f = Fr(w, h, ox, oy)
        k = min(1.0, (i + 1) / 7.0)
        ke = 1 - (1 - k) ** 2.2
        fade = 1 - max(0.0, (i - 6) / (n - 6.0))
        yy = f.y / .86
        r = np.hypot(f.x, yy)
        th = np.arctan2(yy, f.x) - a0
        th = (th + math.pi) % TAU - math.pi
        u = th / half
        # 前沿是一缕缕长短不一的雪头，每缕往后拖一条越来越淡的尾；噪声沿推进方向拉长、逐帧往前流，再被低频噪声扭一下（有卷，不是直线）
        head = R * (.18 + .82 * ke)
        nF = fbm(u * 4.2 + 9, np.full_like(u, i * .22), 5, 2)
        hd = head * (1 + .34 * (nF - .5) - .22 * u * u)
        wp = fbm(r * .040 - i * .55, u * 2.2 + 20, 13, 2) - .5
        wp2 = fbm(r * .11 - i * .9, u * 5.0 + 50, 19, 2) - .5
        rr = r + wp2 * 9
        ss = u * (6 + r * .10) + wp * 4.2 + wp2 * 1.6
        st1 = fbm(rr * .042 - i * .80, ss * 1.0 + 40, 11, 3)
        st2 = fbm(rr * .085 - i * 1.15, ss * 2.3 + 80, 23, 2)
        L = R * (.50 + .22 * ke)
        back = (hd - rr) / L                                     # 0 雪头 → 1 尾
        prof = sm(-.03, .11, back) * np.clip(1.08 - back, 0, 1) ** 1.25
        side_ = sm(1.06, .60, np.abs(u) + (st1 - .5) * .8)
        mist = fbm(rr * .05 - i * .55, ss * .45 + 60, 29, 3)
        d = prof * side_ * sm(3, 16, r) * (.18 + .55 * sm(.30, .62, mist) + .85 * sm(.40, .72, st1 * .72 + st2 * .28))
        d = np.where(st2 * .6 + f.b * .4 < (1 - fade) * .92, 0, d) * (.45 + .55 * fade)
        tone = .16 + .66 * np.clip(1 - back * 1.2, 0, 1) + .55 * (st2 - .5) + .45 * (mist - .5)
        f.soft(np.clip(d, 0, 1), np.clip(tone, 0, .999), SNOW, (0, .15, .30, .46, .62, .78))
        # 雪头那一线亮边：只在浓的几缕上有
        lip = (back > -.005) & (back < .040) & (st2 > .50) & (np.abs(u) < .85)
        f.over(WW, np.where(lip & (f.b < fade * .8), .85, 0))
        # 甩在前头的雪粒（2×1 / 1×1）
        for j in range(26):
            uj = h1(j * 5.7 + 1) * 1.8 - .9
            rr = head * (1.0 - .20 * uj * uj) * (.55 + .56 * ((h1(j * 2.9) + i * .06) % 1.0))
            if fade < h1(j * 9.1):
                continue
            aj = a0 + uj * half * .95
            x, y = rr * math.cos(aj), rr * math.sin(aj) * .86
            c = WW if j % 3 else IC
            f.px(x, y, c, .9)
            if j % 2 == 0:
                f.px(x - ca * 1.2, y - sa * 1.2, IC, .55)
        if fade > .6:
            for j in range(3):
                uj = (h1(j * 13.0 + i) - .5) * 1.1
                aj = a0 + uj * half
                f.glow(head * .93 * math.cos(aj), head * .93 * math.sin(aj) * .86, "dcecff")
        frs.append(f)
    return frs


# ---------------------------------------------------------------- S2 星夜降临：一片夜空从身边漫开，边上是抖散的雪，里面一道淡天光和细星
def sky(R=76.0, n=17):
    SQ = .62
    w, h = int(R * 2.24), int(R * 2.24 * SQ) + 8
    frs = []
    stars = [(h1(j * 1.7 + 3), math.sqrt(h1(j * 2.9 + 5)) * .9, h1(j * 4.1)) for j in range(46)]
    for i in range(n):
        f = Fr(w, h, w // 2, h // 2)
        t = (i + .5) / 15.0
        k = min(1.0, max(0.0, t / .5))
        ke = 1 - (1 - k) ** 2.4
        fade = 1 - max(0.0, min(1.0, (t - .62) / .5))
        x, y = f.x / R, f.y / (R * SQ)
        q = np.hypot(x, y)
        a = np.arctan2(y, x)
        nz = fbm(x * 2.6 + 7, y * 2.6 + 3, 3, 3)
        nz2 = fbm(x * 6 + 1, y * 6 + 9, 9, 2)
        rr = ke * (.80 + .34 * nz)
        in_ = rr - q                                            # > 0 在夜空里
        d = sm(-.02, .26, in_) * .92
        d = np.where(nz2 < (1 - fade) * 1.25 - .1, 0, d)       # 退场：从稀处化开
        # 天光：一道斜着的淡蓝带，慢慢流
        band = np.exp(-((y + .16 + .30 * x + .12 * np.sin(x * 4 + i * .22)) / .20) ** 2) * fbm(x * 3 - i * .05, y * 5, 17, 2)
        band2 = np.exp(-((y - .34 + .22 * x + .10 * np.sin(x * 3 - i * .18 + 2)) / .13) ** 2) * fbm(x * 3 + i * .05, y * 5, 27, 2)
        NVS = PAL[:5]
        f.soft(d * (.62 + .2 * nz), np.clip(.24 + .95 * band + .55 * band2 + .10 * (nz2 - .5), 0, .97), NVS, (0, .18, .34, .50, .62), tdith=.8)
        # 边上的雪：一圈抖散的雪雾，断续、往里卷
        aw = a + q * 1.6 - i * .10
        swirl = fbm(np.cos(aw) * 2.4 + 20, np.sin(aw) * 2.4 + q * 2.2 + 20, 41, 3)
        rim = np.exp(-((in_ - .03) / .075) ** 2) * sm(.40, .66, swirl)
        f.soft(np.clip(rim * 1.1 * (fade ** .7), 0, 1), np.clip(.35 + .9 * (swirl - .4) + .35 * (-y), 0, .99), [M1, IC, WH, WW], (0, .22, .42, .62, .80))
        for j, (sa_, sr, sw) in enumerate(stars):
            aa = sa_ * TAU
            sx, sy = math.cos(aa) * sr * R * .92, math.sin(aa) * sr * R * SQ * .92
            if sr > ke * .86 or fade < sw * .9:
                continue
            tw = .5 + .5 * math.sin(i * .8 + j * 2.3)
            if j % 9 == 0:                                       # 四芒细星：臂 2 格，明灭
                f.px(sx, sy, WW, 1)
                if tw > .35:
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        f.px(sx + dx, sy + dy, IC, .85)
                if tw > .75:
                    for dx, dy in ((2, 0), (-2, 0), (0, 2), (0, -2)):
                        f.px(sx + dx, sy + dy, IC, .45)
                    f.glow(sx, sy, "dcecff")
            else:
                f.px(sx, sy, WH if j % 3 else IC, .35 + .6 * tw)
        frs.append(f)
    return frs


# ---------------------------------------------------------------- S3 雪旋涡：5 条宽雪带往外螺旋，连成片、透光，转的那一侧一线亮边
def whirl(R=106.0, n=11):
    SQ = .62
    w, h = int(R * 2.16), int(R * 2.16 * SQ) + 10
    frs = []
    arm = [(.0, 1.0, 1.0), (1.17, .72, .90), (2.62, 1.12, .97), (3.72, .60, .84), (4.95, .95, 1.0)]   # 起角 / 宽 / 长：长短粗细不一
    for i in range(n):
        f = Fr(w, h, w // 2, h // 2)
        k = min(1.0, (i + 1) / 8.0)
        ke = 1 - (1 - k) ** 2
        fade = 1 - max(0.0, (i - 5) / (n - 5.0))
        x, y = f.x, f.y / SQ
        r = np.hypot(x, y)
        a = np.arctan2(y, x)
        rmax = 18 + (R - 18) * ke
        rot = 1.0 + 3.0 * ke
        D = np.zeros_like(r)
        T = np.zeros_like(r)
        E = np.zeros_like(r)
        for c, (a0, wd, ln) in enumerate(arm):
            rm = rmax * ln
            u = r / rm
            ph = a0 + rot + u * 2.35
            s = ((a - ph + math.pi) % TAU - math.pi) * np.maximum(r, 6)      # > 0 = 转动的前方
            wide = (5.0 + 25.0 * np.sin(np.clip(u, 0, 1) * math.pi) ** .75 * wd) * (.45 + .55 * ke)
            sw = s / wide
            wb = fbm(u * 5 - i * .35 + c * 7, sw * 1.2 + 30, 45 + c, 2) - .5     # 带子自己扭，边不是一条净线
            sw = sw + wb * .55
            nn = fbm(u * 7 - i * .55, sw * 4.6 + c * 13 + 20, 51 + c, 3)         # 顺着带子拉长的雪丝
            q = np.where(sw > 0, sw / .30, -sw / (1.15 + .5 * wb))
            dd = np.clip(1 - q, 0, 1) ** .8 * sm(1.06, .74, u + (nn - .5) * .30) * sm(.05, .26, u)
            dd = dd * (.18 + 1.35 * sm(.33, .66, nn))
            tn = np.clip(.92 - np.clip(q, 0, 1) * .62 + (nn - .5) * 1.1, 0, 1)
            m = dd > D
            T = np.where(m, tn, T)
            D = np.maximum(D, dd)
            E = np.maximum(E, np.where((sw > -.02) & (sw < .10) & (u > .20) & (u < .95), sm(.44, .62, nn), 0))
        n2 = fbm(x * .16 + i * .2, y * .16, 77, 2) * .62 + f.b * .38
        D = np.where(n2 < (1 - fade) * .95, 0, D)
        f.soft(np.clip(D * 1.05, 0, 1), np.clip(T, 0, .999), SNOW, (0, .16, .32, .48, .64, .80))
        E = np.where(n2 < (1 - fade) * 1.1, 0, E)
        f.over(WW, np.where((E > .5) | ((E > .12) & (f.b < .5)), .92, 0))
        for j in range(44):                                       # 甩出去的雪粒
            a1 = arm[j % 5][0] + rot + 2.2 + (h1(j * 3.3) - .4) * 1.0
            rr = rmax * (.55 + .53 * h1(j * 5.1))
            if fade < h1(j * 7.9) or rr > R * 1.05:
                continue
            px_, py_ = math.cos(a1) * rr, math.sin(a1) * rr * SQ
            f.px(px_, py_, WW if j % 3 else IC, .95)
            if j % 4 == 0:
                f.px(px_ + 1, py_, IC, .7)
        if fade > .5:
            for c, (a0, wd, ln) in enumerate(arm):
                rr = rmax * ln * .8
                a1 = a0 + rot + .8 * 2.35
                f.glow(math.cos(a1) * rr, math.sin(a1) * rr * SQ, "dcecff")
        frs.append(f)
    return frs


def storm(R=25.0, n=15):
    """风雪漫卷：一小团打转的雪，15 帧转一圈（三条长短不一的雪带）"""
    SQ = .56
    frs = []
    for i in range(n):
        f = Fr(58, 36, 29, 18)
        x, y = f.x, f.y / SQ
        r, a = np.hypot(x, y), np.arctan2(y, x)
        D, T = np.zeros_like(r), np.zeros_like(r)
        for c, (a0, wd, ln) in enumerate(((0, 1.0, 1.0), (2.3, .75, .86), (4.0, .9, .96))):
            u = r / (R * ln)
            s = ((a - (a0 + i / n * TAU + u * 2.0) + math.pi) % TAU - math.pi) * np.maximum(r, 4)
            sw = s / ((2.0 + 7.5 * np.sin(np.clip(u, 0, 1) * math.pi) ** .7) * wd)
            nn = fbm(u * 6 + c * 5, sw * 3 + 20 + c * 9, 111 + c, 2)
            dd = np.clip(1 - np.where(sw > 0, sw / .35, -sw / 1.3), 0, 1) * sm(1.05, .7, u) * sm(.05, .3, u) * (.35 + 1.1 * sm(.32, .62, nn))
            tn = np.clip(.9 - np.where(sw > 0, 0, -sw) * .5 + (nn - .5) * .8, 0, 1)
            T = np.where(dd > D, tn, T)
            D = np.maximum(D, dd)
        f.soft(np.clip(D, 0, 1), np.clip(T, 0, .999), SNOW, (0, .16, .32, .48, .64))
        for j in range(8):
            a1 = TAU * (h1(j * 3.3) + i / n * (1 if j % 2 else 2))
            rr = R * (.6 + .4 * h1(j * 5.1))
            f.px(math.cos(a1) * rr, math.sin(a1) * rr * SQ, WW, .9)
        frs.append(f)
    return frs


# ---------------------------------------------------------------- 霜涛：浪头滚过一格雪，那格雪扬起一捧雪沫（往右上翻，左边用翻转）
def crest(v, n=7):
    frs = []
    for i in range(n):
        f = Fr(46, 38, 19, 30)
        k = i / (n - 1.0)
        up = math.sin(min(1.0, (k + .12) * 1.45) * math.pi * .5)
        fade = 1 - max(0.0, (k - .40) / .60)
        d, t = puff(f, 1 + 5.5 * up, -4 - 7.0 * up, 13 + 4.5 * up, 5.5 + 8.0 * up, v + 1, k, fade, .35 * up, .15)
        d = d * sm(3.5, -1.5, f.y)                                 # 脚下贴着地
        f.soft(d, t, SNOW[1:] + [WW], (0, .20, .38, .56, .74))
        for j in range(9):
            if fade < h1(j * 2.7 + v) * .8:
                continue
            x = (h1(j * 5.1 + v) - .3) * 26 * (.4 + k)
            y = -7 - (9 + 16 * h1(j * 7.3 + v)) * math.sin(min(1, k * 1.15) * math.pi * .72)
            f.px(x, y, WW if j % 3 else IC, .95)
        if i == 1:
            f.glow(2, -8, "dcecff")
        frs.append(f)
    return frs


# ---------------------------------------------------------------- 命中：先一颗亮星，雪沫从身上翻开、往下塌着散，几片扁冰片甩出去
def hit(v, big, n=9):
    S = 1.4 if big else 1.0
    W = int(64 * S) | 1
    frs = []
    for i in range(n):
        f = Fr(W, W, W // 2, W // 2)
        k = i / (n - 1.0)
        op = 1 - (1 - min(1.0, (i + 1) / 5.0)) ** 2
        fade = 1 - max(0.0, (i - 1.5) / (n - 2.0))
        d = np.zeros_like(f.a)
        t = np.zeros_like(f.a)
        for j in range(3):                                          # 三股雪沫，大小、去向都不一样
            a = h1(v * 2.3 + j) * .9 + (-2.4, -.5, 2.1)[j]
            q = (2 + 11 * op * (1.0, .8, .6)[j]) * S
            r = (9.5, 7.8, 6.4)[j] * S * (.70 + .62 * op)
            dj, tj = puff(f, math.cos(a) * q, math.sin(a) * q * .7 + 6 * k * k, r * 1.15, r * .85, v * 3 + j + 1, k, fade, 0, .17 / S)
            t = np.where(dj > d, tj, t)
            d = np.maximum(d, dj)
        f.soft(d, t, SNOW[1:] + [WW], (0, .15, .28, .42, .56))
        if i <= 2:                                                # 亮星：横竖两臂，长短不一，两拍就收
            L = [(8, 6), (12, 9), (5, 4)][i]
            for dx, dy, ln in ((1, 0, L[0]), (-1, 0, L[0] * .7), (0, -1, L[0]), (0, 1, L[1])):
                for s in range(0, int(ln * S)):
                    f.px(dx * s, dy * s, WW if s < ln * S * .6 else IC, 1)
                    if s < ln * S * .35:
                        f.px(dx * s + abs(dy), dy * s + abs(dx), WH, 1)
            f.glow(0, 0, "f2f8ff")
        for j in range(5 if not big else 8):                      # 扁冰片：三格宽的小菱片，往外甩、往下落
            a = TAU * h1(j * 4.7 + v * 2.0)
            q = (6 + 21 * op * (.5 + .6 * h1(j * 2.1 + v))) * S
            x, y = math.cos(a) * q, math.sin(a) * q * .7 - 5 * op + 13 * k * k
            if i < 1 or (1 - k) < .2 + .3 * h1(j * 3.3):
                continue
            f.px(x, y, WW, 1); f.px(x + 1, y, IC, 1); f.px(x - 1, y, IC, .9)
            if i < 5:
                f.px(x, y - 1, WH, .9); f.px(x, y + 1, SA, .9)
        frs.append(f)
    return frs


# ---------------------------------------------------------------- 终结技：斜着压下来的雪幕（循环）、祈愿的暖光、胸前那团光、大雪片
def veil(v, n=10):
    W, H = 128, 84
    frs = []
    for i in range(n):
        f = Fr(W, H, W // 2, H // 2)
        # 沿斜向（左下）拉长的雪丝，周期流动
        al = (-f.x * .55 + f.y * .83)
        sd_ = (f.x * .83 + f.y * .55)
        s1 = fbm((al - i * 6.4) / 32.0 * 2 + 64, sd_ * .23 + 60 + v * 9, 81 + v, 3)
        s2 = fbm((al - i * 9.6) / 24.0 * 2 + 64, sd_ * .5 + 60, 91 + v, 2)
        env = np.clip(1 - np.hypot(f.x / (W * .5), f.y / (H * .5)), 0, 1) ** .7
        d = sm(.42, .78, s1) * env
        f.soft(d * .95, np.clip(.25 + 1.0 * (s2 - .35), 0, .999), [G2, G3, WH, WW], (0, .10, .20, .30, .42))
        for j in range(16):
            t = (h1(j * 3.3 + v) + i / n) % 1.0
            x = (h1(j * 7.1 + v) - .5) * W * .9 - t * 20 + 10
            y = (t - .5) * H * .95
            e = 1 - (abs(x) / (W * .5)) ** 2 - (abs(y) / (H * .5)) ** 2
            if e > .1:
                f.px(x, y, WW, .95); f.px(x + 1, y - 1, IC, .7)
        frs.append(f)
    return frs


def wish(n=6):
    frs = []
    for i in range(n):
        f = Fr(15, 19, 7, 9)
        fl = .85 + .15 * math.sin(i / n * TAU)
        q = np.hypot(f.x, f.y + .3)
        f.soft(np.clip(1 - q / (6.6 * fl), 0, 1) ** 1.2, np.clip(1 - q / 6.0, 0, .99), [BE, BE2, LT], (0, .16, .34, .52, .80))
        f.hard((np.abs(f.x) + np.abs(f.y) <= 1), LT, 1)
        f.px(0, 0, hexc("fff0c4"), 1)
        for s in range(3, 6 + (i % 2)):                            # 往下拖一小截余光
            f.px(0, s, BE2, .5 - .1 * (s - 3))
        f.glow(0, 0, "f2d48e")
        frs.append(f)
    return frs


def heart(n=9):
    """胸前聚起来的暖光：由小到大，边上抖着几缕，最后一拍最满"""
    frs = []
    for i in range(n):
        f = Fr(61, 61, 30, 30)
        g = (i + 1) / n
        a = np.arctan2(f.y, f.x)
        q = np.hypot(f.x, f.y)
        nn = fbm(np.cos(a) * 2.2 + 5 + i * .3, np.sin(a) * 2.2 + 5, 101, 2)
        r = (4 + 17 * g) * (.86 + .34 * nn)
        f.soft(np.clip(1.05 - q / r, 0, 1) ** 1.1, np.clip(1 - q / r + .05, 0, .999), [BE, BE2, BE2, LT, hexc("fff0c4")], (0, .16, .34, .54, .86))
        core = 1.5 + 4.5 * g
        f.hard(q <= core, hexc("fff0c4"), .96)
        for j in range(int(6 + 8 * g)):                           # 还在往里收的细光点
            aa = TAU * h1(j * 3.9)
            rr = r.max() * (1.75 - ((h1(j * 2.2) + i * .17) % 1.0))
            if 6 < rr < 29:
                f.px(math.cos(aa) * rr, math.sin(aa) * rr, LT, .9)
                f.px(math.cos(aa) * (rr + 1.2), math.sin(aa) * (rr + 1.2), BE2, .55)
        for dx in (-2, 0, 2):
            f.glow(dx, 0, "f2d48e")
        frs.append(f)
    return frs


# ---------------------------------------------------------------- 免死「圣山的祝福」：一块透光的冰柱把队长包在里面（长出来 / 站着一道光慢慢扫过 / 裂 / 碎开）
SHP = [(-13, 2), (-16, -13), (-13, -27), (-5, -38), (4, -41), (13, -31), (15, -15), (12, 2)]       # 外轮廓（脚底中心为原点，图上像素）
SHF = [([0, 1, 2, 3, 8, 10], .22, 0), ([3, 4, 9, 8], .16, 3), ([8, 9, 11, 10], .10, 2), ([4, 5, 6, 7, 11, 9], .30, 1), ([0, 10, 11, 7], .26, 1)]  # 面：顶点、浓度、色阶
SHI = [(-5, -29), (5, -30), (-4, -3), (6, -2)]                                                    # 里面几个棱点：编号 8、9、10、11


def shell(kind, n):
    V = SHP + SHI
    frs = []
    for i in range(n):
        f = Fr(48, 54, 24, 47)
        tones = [SA, M1, IC, WH]
        top = -43.0
        cut = np.ones_like(f.a, bool)
        if kind == "grow":                                        # 从脚下往上包：上沿参差、一线白
            y1 = 3 - 47 * ((i + 1) / n) ** .8
            e = y1 + 5 * (fbm(f.x * .3 + 3, np.zeros_like(f.x) + i * .2, 7, 2) - .5) * 2
            cut = f.y > e
        for ids, al, tn in SHF:
            m = mask(f, [V[q] for q in ids]) & cut
            al2 = al + .10 * sm(-10, 3, f.y) + np.where(f.b > .6, .06, 0)
            f.over(tones[tn], np.where(m, al2, 0))
        body = mask(f, SHP) & cut
        ph = (i / n) if kind == "loop" else -1
        if ph >= 0:                                              # 一道斜光从左下扫到右上
            c = (f.x * .8 - f.y * .6) - (-30 + 92 * ph)
            f.over(WW, np.where(body & (np.abs(c) < 2.6), .34, np.where(body & (np.abs(c - 5) < 1), .26, 0)))
        nb = fbm(f.x * .2 + 9, f.y * .2, 13, 2)                    # 里面几处冰裂纹 / 气泡
        f.over(WH, np.where(body & (np.abs(nb - .56) < .012), .40, 0))
        for a, b, col, al in ((8, 10, WH, .55), (9, 11, IC, .5), (8, 9, WH, .7), (3, 8, WH, .7), (4, 9, IC, .6), (10, 11, IC, .4), (10, 0, IC, .4), (11, 7, SA, .5)):
            line(f, V[a], V[b], col, al, cut)
        for a, b, col, al, w in ((0, 1, IC, .8, 1), (1, 2, WW, .95, 1), (2, 3, WW, 1, 2), (3, 4, WW, 1, 1), (4, 5, WH, .9, 1), (5, 6, IC, .8, 1), (6, 7, SA, .9, 1), (7, 0, SA, .55, 1)):
            line(f, V[a], V[b], col, al, cut)
            if w == 2:
                line(f, (V[a][0] + 1, V[a][1]), (V[b][0] + 1, V[b][1]), WH, .8, cut)
        for j, (x, w, h) in enumerate(((-14, 4, 5), (-8, 3, 3), (9, 4, 4), (14, 3, 6))):           # 脚边冒出来的几块矮冰
            k = 1.0 if kind != "grow" else min(1.0, (i + 1) / 3.0)
            pts = [(x - w, 4), (x - w * .3, 4 - h * k), (x + w, 4)]
            f.over(IC, np.where(mask(f, pts), .62, 0))
            line(f, pts[0], pts[1], WW, .95)
            line(f, pts[1], pts[2], SA, .7)
        if kind == "grow":
            edge = body & (f.y < e + 1.6)
            f.over(WW, np.where(edge, .95, 0))
        if kind == "crack":
            P = [(-11, -6), (-4, -14), (-7, -21), (2, -27), (0, -33), (7, -37)]
            Q = [(-4, -14), (5, -11), (11, -17)]
            R_ = [(2, -27), (9, -24), (13, -27)]
            for pp, st in ((P, 0), (Q, 1), (R_, 1)):
                for a, b in list(zip(pp, pp[1:]))[:2 + i * 2] if i >= st else []:
                    line(f, a, b, WW, 1)
                    line(f, (a[0], a[1] + 1), (b[0], b[1] + 1), SA, .6)
            if i == n - 1:
                f.over(WW, np.where(body, .30, 0))
        frs.append(f)
    return frs


# ---------------------------------------------------------------- 冻住的敌人：脚下往上拱起几块矮冰（圆钝、有大有小，不是一圈尖刺），下半身透过冰看得见
def ice(hw, sd):
    """hw = 半宽（图上像素）。0–4 帧长出来，5–12 帧站着（一点亮光从左走到右）"""
    frs = []
    for i in range(13):
        H = int(hw * 1.5) + 6
        f = Fr(int(hw * 2.5) + 6, H + int(hw * .5) + 4, int(hw * 1.25) + 3, H)
        k = min(1.0, (i + 1) / 5.0) ** .7
        L = [(-.86, -.10, .42, .62), (.84, -.12, .44, .70), (-.40, .08, .46, .52), (.42, .10, .42, .46), (.0, .20, .44, .34)]   # 中心 x、y，半宽，高（占 hw）
        for j, (cx, cy, w, h) in enumerate(L):
            q = max(0.0, min(1.0, k * 1.35 - .12 * j))
            if q <= 0:
                continue
            r = lambda t: (h1(sd * 7.1 + j * 3.3 + t) - .5) * .16
            x0, y0, w2, hh = cx * hw, cy * hw, w * hw * (.7 + .3 * q), h * hw * q
            T = [(-1.0, 0), (-.92 + r(1), -.55 + r(2)), (-.38 + r(3), -1.0), (.34 + r(4), -.92 + r(5)), (.94 + r(6), -.42 + r(7)), (1.0, .02), (.3, .24), (-.45, .22)]
            P = [(x0 + a * w2, y0 + b * hh) for a, b in T]
            M = (x0 + (-.12 + r(8)) * w2, y0 - .42 * hh)
            f.over(IC, np.where(mask(f, [P[1], P[2], P[3], M]), .74, 0))
            f.over(M1, np.where(mask(f, [P[0], P[1], M, P[6], P[7]]), .56, 0))
            f.over(SA, np.where(mask(f, [P[3], P[4], P[5], P[6], M]), .62, 0))
            for a, b, col, al in ((P[1], P[2], WW, 1), (P[2], P[3], WW, 1), (P[0], P[1], WH, .8), (P[3], P[4], IC, .9), (P[4], P[5], SA, .9), (P[1], M, WH, .6), (P[3], M, WH, .5), (P[7], P[6], SA, .5)):
                line(f, a, b, col, al)
            if i >= 5 and abs((i - 5) / 8.0 * 2.4 - 1.2 - cx) < .18:
                f.px(P[2][0] + 1, P[2][1] + 1, WW, 1); f.px((P[2][0] + P[3][0]) / 2, P[2][1] + 1, WW, 1)
                f.glow(P[2][0], P[2][1], "dcecff")
        frs.append(f)
    return frs


def ice_break(sd, n=7):
    """化开 / 碎掉：几块钝冰往两边滚落，带一点雪沫"""
    frs = []
    for i in range(n):
        f = Fr(72, 48, 36, 32)
        k = i / (n - 1.0)
        op = 1 - (1 - k) ** 2
        d, t = puff(f, 0, -7 - 5 * op, 17 * (.6 + .7 * op), 8 * (.7 + .7 * op), sd + 31, k, 1 - k, 0, .12)
        f.soft(d, t, SNOW[1:] + [WW], (0, .15, .28, .42, .56))
        for j in range(6):
            if k > .5 + .5 * h1(sd + j * 2.9):
                continue
            x = (j - 2.5) * 4 * (1 + 1.3 * op) + 3 * (h1(sd + j) - .5)
            y = -7 - 13 * h1(sd * 3 + j * 1.7) * 4 * k * (1 - k) * 1.3 + 8 * k * k
            sz = (2.4 + 2.6 * h1(sd + j * 7.3)) * (1 - .4 * k)
            ro = h1(j * 4.4) * TAU + k * 4 * (h1(j * 6.1) - .5)
            pts = [(x + math.cos(ro + o) * sz * m, y + math.sin(ro + o) * sz * m * .85) for o, m in ((0, 1.15), (1.5, .9), (2.9, 1.05), (4.4, .85))]
            f.over(IC, np.where(mask(f, pts), .74, 0))
            line(f, pts[2], pts[3], WW, 1); line(f, pts[3], pts[0], WW, .9); line(f, pts[0], pts[1], SA, .8)
        frs.append(f)
    return frs


def shell_break(n=10):
    """碎开：大小不一的冰块往外甩、翻着往下掉，中间腾起一团雪沫"""
    frs = []
    for i in range(n):
        f = Fr(108, 92, 54, 62)
        k = i / (n - 1.0)
        op = 1 - (1 - min(1.0, (i + 1) / 6.0)) ** 2
        fade = 1 - max(0.0, (k - .35) / .65)
        d = np.zeros_like(f.a); t = np.zeros_like(f.a)
        for j, (a, q, r) in enumerate(((-2.6, 15, 15), (-1.2, 13, 13), (.1, 16, 12), (2.7, 10, 11))):
            dj, tj = puff(f, math.cos(a) * q * op, -18 + math.sin(a) * q * op + 8 * k * k, r * (.6 + .6 * op), r * .8 * (.6 + .6 * op), j + 21, k, fade, 0, .11)
            t = np.where(dj > d, tj, t); d = np.maximum(d, dj)
        f.soft(d, t, SNOW[1:] + [WW], (0, .15, .28, .42, .56))
        for j in range(11):
            a = -math.pi * .5 + (h1(j * 3.7) - .5) * 5.2
            sp = 16 + 30 * h1(j * 5.9)
            x = math.cos(a) * sp * op * 1.05 + (h1(j) - .5) * 12
            y = -20 + (h1(j * 1.7) - .5) * 26 + math.sin(a) * sp * op * .55 + 34 * k * k
            y = min(y, 6 + 8 * h1(j * 9.1))
            sz = (2.2 + 4.6 * h1(j * 7.3)) * (1 - .35 * k)
            if k > .55 + .45 * h1(j * 2.9):
                continue
            ro = h1(j * 4.4) * TAU + k * 5 * (h1(j * 6.1) - .5)
            pts = [(x + math.cos(ro + o) * sz * m, y + math.sin(ro + o) * sz * m * .8) for o, m in ((0, 1.25), (1.5, .8), (2.7, 1.0), (4.3, .75))]
            f.over(IC, np.where(mask(f, pts), .72, 0))
            line(f, pts[2], pts[3], WW, 1); line(f, pts[3], pts[0], WW, .95)
            line(f, pts[0], pts[1], SA, .85); line(f, pts[1], pts[2], IC, .9)
        if i <= 1:
            f.glow(0, -20, "f2f8ff"); f.glow(-3, -26, "dcecff"); f.glow(4, -14, "dcecff")
        frs.append(f)
    return frs


def knot(n=4):
    """互扣结纹（原作 sbell2_005：两大两小四个直角三角扣成一个菱形结），白图，颜色由代码给；四种大小"""
    BIG = [((-.06, -1.04), (1, .05)), ((1, .05), (-1, .05)), ((-.06, -1.04), (-.06, 1.04)), ((-1, .05), (-.06, 1.04))]
    SM = [((-.24, -.80), (-.84, -.22)), ((-.84, -.22), (.24, -.22)), ((-.24, -.80), (-.24, .28)), ((.24, .84), (.84, .28)), ((.84, .28), (-.24, .28)), ((.24, .84), (.24, -.22))]
    frs = []
    for i in range(n):
        f = Fr(45, 45, 22, 22)
        S = (11, 14, 17, 21)[i]
        for seg, w in [(q, 2) for q in BIG] + [(q, 1) for q in SM]:
            (x0, y0), (x1, y1) = seg
            m = int(max(abs(x1 - x0), abs(y1 - y0)) * S) + 1
            for t in range(m + 1):
                x, y = (x0 + (x1 - x0) * t / m) * S, (y0 + (y1 - y0) * t / m) * S
                f.px(x, y, WW, 1)
                if w == 2:
                    f.px(x + (abs(x1 - x0) <= abs(y1 - y0)), y + (abs(x1 - x0) > abs(y1 - y0)), WW, 1)
        f.c[:] = 255
        frs.append(f)
    return frs


def flake(n=6):
    """六种雪片，从近处的一小撮绒到远处的一粒：芯一点亮、边上散开看得见后面（一帧一种）"""
    frs = []
    for i in range(n):
        f = Fr(13, 13, 6, 6)
        r = [1.0, 1.4, 1.9, 2.5, 3.4, 4.6][i]
        a = np.arctan2(f.y, f.x)
        q = np.hypot(f.x, f.y)
        nb = fbm(f.x * .45 + i * 7, f.y * .45 + 3, 17 + i, 2)
        e = r * (1.0 + .12 * np.cos(a * 2 + i * 1.7) + .9 * (nb - .5) * min(1, r / 3.0))
        f.soft(np.clip(1.25 - q / e, 0, 1), np.clip(.72 - q / (e * 2.4), 0, .99), [IC, WH, WW], (0, .22, .42, .62, .82))
        if i < 4:
            f.px(0, 0, WW, 1); f.px(-1 if i % 2 else 1, 0, WW, .9 if i else .5)
        frs.append(f)
    return frs


def land(n=8):
    """雪片落地：贴着地面摊开的一小捧雪粉，薄薄一层，很快就融进雪地里"""
    frs = []
    for i in range(n):
        f = Fr(30, 16, 15, 11)
        k = i / (n - 1.0)
        op = 1 - (1 - min(1.0, k * 1.6 + .2)) ** 2
        d, t = puff(f, 0, -1.5 - 1.5 * op, 5 + 7.5 * op, 2.2 + 2.6 * op, 41, k, 1 - k, .1, .16)
        f.soft(d, np.clip(t + .12, 0, .999), [G2, G3, WW], (0, .16, .32, .48, .64))
        for j in range(5):
            if h1(j * 2.3) > k:
                f.px((h1(j * 5.1) - .5) * 20 * op, -2 - 9 * math.sin(math.pi * min(1, k * 1.2 + .1)) * h1(j * 7.7), WW, .9)
        frs.append(f)
    return frs


# ---------------------------------------------------------------- 积雪地面：对偶格图块（一块夹在四格中心之间，四角各 0–3 级 → 256 种 × 3×3 相位），往外漫的边、受光的雪棱
SN = 21
SP = 3
LV = (0.0, .80, .98, 1.26)


def snow_atlas():
    N = SN * SP                                                  # 噪声周期 63 图上像素（无缝）
    yy, xx = np.mgrid[0:N, 0:N].astype(float)
    n1 = fbm(xx / N * 6, yy / N * 6, 5, 3, 6)
    n2 = fbm(xx / N * 12, yy / N * 12, 15, 2, 12)
    wind = fbm(xx / N * 3 + yy / N * 3, yy / N * 12 - xx / N * 3, 25, 2, 3)     # 斜风吹出来的雪纹
    fine = np.random.RandomState(7).rand(N, N)
    B = np.tile(np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]), (N // 4 + 1, N // 4 + 1))[:N, :N]
    B = (B + .5) / 16
    # 周期 63 不是 4 的倍数：抖动改用逐点白噪 + Bayer 混合，块边不出缝
    dz = .5 * fine + .5 * B
    im = np.zeros((SP * SN * 16, SP * SN * 16, 4), np.uint8)
    fx = (np.arange(SN) + .5) / SN
    X, Y = np.meshgrid(fx, fx)
    X, Y = X * X * (3 - 2 * X), Y * Y * (3 - 2 * Y)              # 孤零零一格雪是圆的，不是菱形
    for c in range(256):
        l = [c & 3, (c >> 2) & 3, (c >> 4) & 3, (c >> 6) & 3]     # 左上 右上 左下 右下
        v = [LV[q] for q in l]
        base = v[0] * (1 - X) * (1 - Y) + v[1] * X * (1 - Y) + v[2] * (1 - X) * Y + v[3] * X * Y
        gx = ((v[1] - v[0]) * (1 - Y) + (v[3] - v[2]) * Y) / SN
        gy = ((v[2] - v[0]) * (1 - X) + (v[3] - v[1]) * X) / SN
        for py in range(SP):
            for px in range(SP):
                sl = (slice(py * SN, py * SN + SN), slice(px * SN, px * SN + SN))
                if c == 0:
                    continue
                k1, k2, w, z = n1[sl], n2[sl], wind[sl], dz[sl]
                f = base + (k1 - .5) * .86 + (k2 - .5) * .24 - .5       # > 0 有雪
                g = np.hypot(gx, gy) + .012
                dist = f / g                                          # 离边多远（图上像素）
                a = np.zeros((SN, SN))
                col = np.zeros((SN, SN, 3))
                ins = f > 0
                depth = np.clip(dist / 7.0, 0, 1)
                t = .34 + .17 * (w - .5) + .30 * (k1 - .5) + .34 * (k2 - .5) + (z - .5) * .34 + .10 * depth     # 风纹压得很淡：三层叠起来还是一片雪，不成一道道斜纹
                col[:] = G1
                col[t < .27] = G0
                col[t > .52] = G2
                a = np.where(ins, np.where(depth + (z - .5) * .6 > .5, .24, .17), 0)     # 薄薄一层：地面的石头、裂缝都透得出来，亮的只有雪棱
                a = np.where(ins & (t > .52), a + .09, np.where(ins & (t < .27), a - .09, a))      # 雪纹是厚薄，不是色块
                rim = ins & (dist < np.where(k2 > .52, 2.1, np.where(k2 > .40, 1.1, 0)))      # 棱断断续续、粗细不匀，不是一圈描边
                up = (gy > .004) | (gx > .010)                        # 雪在下 / 右 = 上缘、左缘
                col[rim & up] = G3
                a = np.where(rim & up, np.where(k2 > .58, .78, .58), a)
                dn = rim & ~up
                col[dn] = G0
                a = np.where(dn, .54, a)
                # 雪缘外一格：下缘压一线影，别处散几粒
                out = (~ins) & (dist > -1.6) & ~up
                col[out] = GS
                a = np.where(out, .34, a)
                gr = (~ins) & (dist < -1.6) & (dist > -6) & (fine[sl] > .93)
                col[gr] = G2
                a = np.where(gr, .55, a)
                sp = ins & (fine[sl] > .996)
                col[sp] = WW
                a = np.where(sp, .9, a)
                ty, tx = (c // 16) * SP * SN + py * SN, (c % 16) * SP * SN + px * SN
                im[ty:ty + SN, tx:tx + SN, :3] = np.round(col)
                im[ty:ty + SN, tx:tx + SN, 3] = np.round(a * 255)
    return Image.fromarray(im)


DIRS = (-90, -45, 0, 45, 90)


def build(only):
    S = {}
    for d in DIRS:
        k = "gust_%s%d" % ("m" if d < 0 else "", abs(d))
        S[k] = (lambda d=d: gust(d), False)
    S["sky"] = (lambda: sky(), False)
    S["whirl"] = (lambda: whirl(), False)
    for v in range(3):
        S["crest_%d" % v] = (lambda v=v: crest(v), False)
    for v in range(2):
        S["hit_%d" % v] = (lambda v=v: hit(v, False), False)
        S["hitb_%d" % v] = (lambda v=v: hit(v + 5, True), False)
        S["veil_%d" % v] = (lambda v=v: veil(v), True)
    S["storm"] = (storm, True)
    S["shell_g"] = (lambda: shell("grow", 6), False)
    S["shell_s"] = (lambda: shell("loop", 24), True)
    S["shell_x"] = (lambda: shell("crack", 5), False)
    S["shell_b"] = (shell_break, False)
    for i, hw in enumerate((9, 13, 19, 28)):
        S["ice_%d" % i] = (lambda hw=hw, i=i: ice(hw, i + 1), False)
    for i in range(2):
        S["ice_b%d" % i] = (lambda i=i: ice_break(i * 5 + 2), False)
    S["wish"] = (wish, True)
    S["heart"] = (heart, False)
    S["flake"] = (flake, False)
    S["land"] = (land, False)
    S["knot"] = (knot, False)
    res = {}
    for k, (fn, loop) in S.items():
        if only and not any(k.startswith(o) for o in only):
            continue
        im, m, rows = strip(fn(), 15, loop, PAL if k != "knot" else [hexc("ffffff")])
        assert rows == 1, k
        res[k] = (im, m)
    return res


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="")
    ap.add_argument("--preview", default="")
    a = ap.parse_args()
    only = [x for x in a.only.split(",") if x]
    res = build(only)
    snow = snow_atlas() if not only or "snow" in only else None
    if a.preview:
        os.makedirs(a.preview, exist_ok=True)
        for k, (im, m) in res.items():
            im.save(os.path.join(a.preview, k + ".png"))
        json.dump({k: m for k, (im, m) in res.items()}, open(os.path.join(a.preview, "meta.json"), "w"))
        if snow:
            snow.save(os.path.join(a.preview, "snow.png"))
        return
    meta = json.load(open(META, encoding="utf-8")) if os.path.exists(META) else {}
    meta["_doc"] = "圣聆初雪的软特效帧条（docs/459）：tools/pxplane_bake_sbell2.py 生成，不手改"
    for k, (im, m) in res.items():
        im.save(os.path.join(ART, "pxp_sb_%s.png" % k), optimize=True)
        meta[k] = m
    if snow:
        snow.save(os.path.join(ART, "pxp_sb_snow.png"), optimize=True)
    json.dump(meta, open(META, "w", encoding="utf-8", newline="\n"), ensure_ascii=False, separators=(",", ":"))
    n = sum(im.size[0] * im.size[1] for im, m in res.values()) + (snow.size[0] * snow.size[1] if snow else 0)
    print("strips", len(res), "kpx", n // 1000, "KB", sum(os.path.getsize(os.path.join(ART, "pxp_sb_%s.png" % k)) for k in list(res) + (["snow"] if snow else [])) // 1024)


if __name__ == "__main__":
    main()
