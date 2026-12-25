#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""利刃两只（“邪魔的利刃” / 游荡者）照原作改用的小件（docs/448 §16），烘成一张图 game/themes/sami/fx/blade/canon.png。

1 纹素 = 2 世界像素，硬边不透明。原作依据：它走到哪黑雾铺到哪（【国度】）；冬夜展览馆写它用黑色长枪、黑色的河流像活物一样立起来、身边绕着漆黑的亡魂；
实机是暗红漩涡后一道细红斩光、命中一颗红色四角星。所以只有四样料：黑雾、黑潮、黑枪、红斩光。黑雾一律是往上舔的雾舌，不画成棉花团。
  浪 crest    黑潮：贴地卷起来的黑雾浪，上沿 = 前沿（一线暗红），下面拖雾舌，四格往前翻；中线贴在第 CREST_MID 行
  枪 spear    平放的黑色长枪，枪尖在右，枪刃一线暗红
  潮墙 wall   立起来的黑潮：顶沿几道宽窄不一的圆浪，身子是往上提的水纹，底下散成雾。横着能接上，两格轮着（进二幕四周那道墙、铺场的浪头）
  雾舌 wisp   往上舔的黑雾，四种各四格（小撮、斜倒、高缕、贴地一片）
  雾丘 mound  沉在雾下的人 / 要爬出来的东西顶起来的一团，四格
  雾柱 pillar 人从雾里拼起来时裹在外面的雾，四格由矮到高再散
  球 orb      手上凝出来的黑球，红芯，三格
  星 star     命中的红色四角星，三格（炸开、撑满、碎）
  霜 frost    封冻国度长出来的冰晶，四簇；chip 崩碎的小片
  亡魂 ghost  倒在它刀下、跟着它走的木裂战士（待机两格、举、抡、砸、收），beast 是角兽（待机两格、低头、顶、收）：
              取本作现成帧条压成黑影、红眼、下摆散成雾（原来在局里现算，还拿的是利刃自己的帧）
每件的位置写在 CELLS 里，跑完核对 blade_canon.gd 的 CELLS，对不上就报错。
用法（仓库根目录）：py -3.12 tools/sami_blade_props_gen.py [--preview 图片路径 [--only 名字,…] [--k 3]]
"""
import argparse, math, os, re, sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sami_twin_props_gen import SS, curve, grid, vote  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "themes", "sami", "fx", "blade", "canon.png")
GD = os.path.join(ROOT, "game", "themes", "sami", "mech", "blade_canon.gd")
INK = (7, 6, 10)
FOG = [(92, 86, 108), (54, 49, 66), (30, 26, 38), (15, 13, 20)]   # 黑雾：受光的边、身、暗、最深（12-01 用户定黑灰，不加紫蓝）
RED = [(255, 226, 206), (240, 74, 56), (168, 26, 36), (92, 14, 26)]
STEEL = [(120, 122, 138), (62, 62, 76), (34, 33, 43), (18, 17, 24)]
ICE = [(255, 255, 255), (224, 236, 248), (176, 200, 224), (112, 138, 176)]
PAL = FOG + RED + STEEL + ICE   # 1–4 雾，5–8 红，9–12 铁，13–16 霜

CELLS = {
    "crest": [0, 0, 160, 26, 4],
    "spear": [0, 26, 150, 16, 1],
    "chip": [150, 28, 12, 10, 4],
    "orb": [200, 26, 22, 22, 3],
    "star": [270, 26, 46, 40, 3],
    "frost": [410, 26, 34, 22, 4],
    "wall": [0, 228, 160, 56, 2],
    "wisp": [0, 196, 24, 32, 16],
    "mound": [104, 98, 56, 30, 4],
    "pillar": [330, 66, 68, 84, 4],
    "ghost": [0, 150, 52, 45, 6],
    "beast": [312, 150, 36, 31, 5],
}
SIZE = (640, 286)
CREST_MID = 9   # 浪那格里判定中线在第几行（从上往下，按纹素）


def lick(X, Y, m, x, y, h, w, bend, ph, dn=False, top=1):
    """一条黑焰：根宽、和旁边的连成一片，往上收尖、带一点 S 弯。外面淡、芯最黑；朝左上的边受光。dn = 倒过来往下（浪尾）"""
    u = np.maximum(((Y - y) if dn else (y - Y)) / h, -0.09)
    c = x + bend * u * u + w * 0.85 * np.sin(u * 5.2 + ph) * np.maximum(u, 0) ** 1.3
    for scale, tone in ((1.0, 2), (0.76, 3), (0.5, 4)):
        v = np.clip(u / scale, 0, 1)
        hw = w * scale * np.sqrt(v + 0.12) * (1 - v) ** 1.05 * 2.1
        on = (u > -0.08) & (u < scale) & (np.abs(X - c) < hw)
        m[on] = np.maximum(m[on] * (m[on] <= 4), tone) if tone > 2 else np.where((m[on] == 0) | (m[on] > 4), tone, m[on])
        if tone == 2:
            m[on & (X < c - hw * 0.52) & (u > 0.12) & (m == 2)] = top


def root(m, X, Y, by, cx, hw, depth, ph):
    """根不切成一条平线：两边往上收，边上咬几口，看着是从地里舔上来的"""
    cut = by + 1.6 - depth * (np.abs(X - cx) / hw) ** 2.2 - 1.5 * np.maximum(0, np.sin(X * 0.95 + ph)) - 0.8 * np.sin(X * 0.41 + ph * 2)
    m[Y > cut] = 0


def crest(f):
    """上沿朝前。四格：鼓包往两边挪一点、浪尾的黑焰甩动；左右两头不收（收尖由 blade_canon 按 hws 做）"""
    w, h = CELLS["crest"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    rng = np.random.default_rng(71)
    ph = math.tau * f / 4
    x = -4.0
    while x < w + 6:   # 往后拖的黑焰：根连在浪身里，长短宽窄不一，一律往同一边扫
        ww = rng.uniform(3.4, 6.4)
        lick(X, Y, m, x, 10.0, rng.uniform(5.0, 9.6) + 1.0 * math.sin(ph + x), ww, rng.uniform(3, 8), ph + x * 0.7, dn=True)
        x += ww * rng.uniform(1.1, 1.9)
    top = 2.8 + 1.2 * np.sin(X * 0.105 + ph) + 1.0 * np.sin(X * 0.231 - ph * 2 + 1.3) + 0.6 * np.sin(X * 0.47 + ph + 2.2)   # 前沿：大小不一的鼓包
    bot = 14.0 + 1.4 * np.sin(X * 0.16 + 0.7) + 0.9 * np.sin(X * 0.39 + ph)
    on = (Y > top) & (Y < bot)
    u = (Y - top) / (bot - top)
    curlv = np.sin(X * 0.17 + u * 4.2 + ph) + 0.55 * np.sin(X * 0.41 - u * 5.0 - ph)   # 浪身里往后翻的卷
    tone = np.where((curlv > 0.9) & (u < 0.5), 1, np.where(curlv > 0.3, 2, np.where(curlv > -0.75, 3, 4)))
    tone = np.where(u > 0.72, np.maximum(tone, 3), tone)
    m[on] = tone[on]
    lip = on & (Y < top + 1.5)
    m[lip] = 7
    m[lip & (np.sin(X * 0.137 + ph) + 0.6 * np.sin(X * 0.31 + 2) > 0.85)] = 6   # 亮的只有几小段，不连成一条火线
    m[on & (Y >= top + 1.5) & (Y < top + 2.7)] = 8
    return vote(m, w, h, PAL, 0.4, edge=INK)


def spear(_i):
    w, h = CELLS["spear"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    cy = h / 2
    y = Y - cy
    shaft = (X > 3) & (X < 112) & (np.abs(y) < 1.5 + 0.25 * np.sin(X * 0.4))
    m[shaft] = np.where(y[shaft] < -0.5, 10, 11)
    for x0 in (30, 34, 78, 82):   # 缠柄
        m[shaft & (np.abs(X - x0 - y * 0.6) < 0.8)] = 9
    x = X - 106   # 枪头：细长的菱形，后面两片往后撇的倒刃
    hw = np.where(x < 9, 1.5 + x * 0.36, 4.8 * np.clip((42 - x) / 33, 0, 1) ** 0.9)
    head = (x > 0) & (x < 42) & (np.abs(y) < hw)
    m[head] = np.where(y[head] < -hw[head] * 0.45, 9, np.where(y[head] < 0.1, 10, 12))
    m[head & (np.abs(np.abs(y) - hw + 0.65) < 0.65)] = 7   # 刃口一线暗红
    m[head & (x > 31)] = 6
    m[head & (x > 37)] = 5
    for s in (1, -1):
        a, t, _ = curve(X, Y, [(112, cy + s * 1.5), (108, cy + s * 5), (99, cy + s * 6.4)], 1.7, 0.4)
        m[a] = np.where((t > 0.5)[a], 7, 11)
    for i in range(7):   # 柄尾散着雾，还没凝实
        x0 = 6 + i * 4.2
        a, t, sd = curve(X, Y, [(x0, cy), (x0 - 5, cy + (3 if i % 2 else -3)), (x0 - 9, cy + (1 if i % 2 else -1) * (2.0 + i % 3))], 1.9 - i * 0.15, 0.4)
        m[a] = np.where((sd < 0)[a], 2, 3)
    return vote(m, w, h, PAL, 0.4, edge=INK)


def wall(i):
    """黑潮立成的一道墙，横着能接上（160 一循环），画的时候沿一条线拉成帘子。顶是几道圆浪，宽窄、高低都不一样，不许画成尖的（12-26 用户：尖刺用得太多）；
    水纹从底下往上提，到顶上顺着浪头弯过去；底下不是一刀切平，散成一团团的雾。两格：水纹往上走一点"""
    w, h = CELLS["wall"][2:4]
    X, Y = grid(w, h)
    T = math.tau / w
    by = h - 5.0
    edges = [0, 31, 49, 88, 109, 141, 160]                           # 六道浪，宽窄不一
    rise = [9.5, 5.0, 13.0, 6.0, 10.5, 5.5]
    top = np.full(X.shape, 20.0)
    lob = np.zeros(X.shape)                                          # 在这道浪的哪里：0 = 左沿，1 = 右沿
    for a, b, A in zip(edges, edges[1:], rise):
        k = (X >= a) & (X < b)
        t = (X - a) / (b - a)
        top = np.where(k, 17.5 - A * np.sin(math.pi * np.clip(t, 0, 1) ** 1.25) ** 0.62 + 0.5 * np.sin(X * T * 11 + i * 2.1), top)
        lob = np.where(k, t, lob)
    d = Y - top                                                      # 离顶沿多深
    on = (d > 0) & (Y < by - 3 + 1.5 * np.sin(X * T * 7 + i))
    lean = 9.0 * np.exp(-d / 9.0)                                    # 越靠顶越往右弯
    c = np.sin((X - lean) * T * 11 + 1.1 * np.sin(Y * 0.12 + X * T * 2) + 1.4 * i) + 0.6 * np.sin((X - lean * 1.4) * T * 26 - Y * 0.06)
    tone = np.where(c > 1.15, 1, np.where(c > 0.35, 2, np.where(c > -0.75, 3, 4)))
    tone = np.where((d < 5.5) & (lob > 0.12) & (lob < 0.62), np.minimum(tone, 2), tone)      # 浪头迎光的那一面
    tone = np.where((d > 6.0) & (d < 11.0 + 3 * np.sin(X * T * 5)) & (lob > 0.5), np.maximum(tone, 4), tone)    # 浪头卷过去底下的阴影
    tone = np.where(Y > by - 13 + 4 * np.sin(X * T * 17) + 3 * np.sin(X * T * 6 + 1), np.maximum(tone, 3), tone)
    m = np.zeros(X.shape, int)
    m[on] = tone[on]
    m[on & (d < 1.6)] = 7                                            # 顶沿一线红，亮的只有几小段
    m[on & (d < 1.6) & (np.sin(X * T * 9 + 1.1 + i) > 0.62)] = 6
    rng = np.random.default_rng(98)
    for n in range(26):                                              # 底下散开的一团团雾
        cx, r = rng.uniform(0, w), rng.uniform(2.2, 5.0)
        cy = by - rng.uniform(1.0, 4.5)
        for ox in (-w, 0, w):
            k = np.hypot((X - cx - ox) / 1.35, Y - cy) < r
            m[k & (Y < h - 1.2)] = 3 if n % 3 else 4
    im = vote(m, w, h, PAL, 0.4, edge=INK)
    return im


def wisp(i):
    """雾舌四种：小的一撮、往一边倒的、抽得高高的一缕、贴地的一片；大小差一倍多，成片摆开也不会一个样"""
    k, f = divmod(i, 4)
    w, h = CELLS["wisp"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    ph = math.tau * f / 4
    cx, by = w / 2, h - 2.0
    s1, s2 = math.sin(ph), math.sin(ph + 1.7)
    plan = [
        [(3.0, 7 + 2 * s2, 2.0, 4 + s1, 0.4), (-1.5, 13 + 2 * s1, 2.7, 5 + 2 * s2, 1.9)],
        [(-7.0, 8 + 2 * s1, 2.2, -2 + s2, 2.2), (4.5, 13 + 2 * s2, 2.9, 7 + s1, 0.3), (-2.0, 20 + 2 * s1, 3.7, 10 + 2 * s2, 1.2)],
        [(5.0, 14 + 3 * s2, 2.6, 5 + s1, 2.6), (-6.0, 10 + 2 * s1, 2.4, -4 + s2, 0.9), (0.0, 27 + 2 * s2, 3.2, -5 + 3 * s1, 0.2)],
        [(-7.5, 6 + s1, 2.6, 4, 0.5), (7.0, 6 + s2, 2.5, 5, 1.4), (3.0, 8 + 2 * s1, 3.0, 7 + s2, 0.1), (-2.5, 11 + 2 * s2, 3.2, 8 + s1, 2.6)],
    ][k]
    rw = [6.5, 10.0, 9.0, 11.5][k]
    for q, (x, hh, ww, b, p0) in enumerate(plan):
        lick(X, Y, m, cx + x, by, hh, ww * 1.12, b, ph + p0, top=1 if q == len(plan) - 1 else 2)
    z = (np.abs(X - cx) / rw) ** 2 + ((Y - by - 0.5) / (3.4 + 0.8 * np.sin(X * 0.9 + ph))) ** 2   # 贴地的一层底，把几缕的根连成一片
    m[(z < 1) & (Y < by + 1)] = 4
    root(m, X, Y, by, cx, rw + 0.5, [3.0, 3.5, 3.5, 2.0][k], ph + k)
    if k in (1, 2) and f in (1, 2):   # 尖上撕下来的一丝，顺着它倒的方向
        x, hh, _, b, _ = plan[-1]
        lick(X, Y, m, cx + x + b * 1.1, by - hh * 0.92, 5.0, 1.0, b * 0.35, ph)
    return vote(m, w, h, PAL, 0.4, edge=INK)


def mound(f):
    w, h = CELLS["mound"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    ph = math.tau * f / 4
    cx, by = w / 2, h - 5.0
    for i, (x, hh, ww, b) in enumerate(((-18, 8, 6.0, 1), (19, 9, 5.4, 3), (-9, 17, 8.0, 2), (11, 14, 7.0, 4), (1, 22, 9.0, 5))):
        s = math.sin(ph + i * 1.7)
        lick(X, Y, m, cx + x, by + 2, hh + 2.0 * s, ww, b + 1.5 * s, ph + i * 1.3)
    d = ((X - cx) / 25.0) ** 2 + ((Y - by) / 4.6) ** 2
    on = (d < 1) & (Y > by - 1)
    m[on] = 4
    lip = on & (d > 0.62) & (Y > by + 0.5)
    m[lip] = 8   # 贴地那一圈暗红：雪地和黑雾上都读得出它在哪
    m[lip & (np.sin(X * 0.4 + ph) > 0.2)] = 7
    return vote(m, w, h, PAL, 0.4, edge=INK)


def pillar(f):
    """裹着人的雾：矮 → 齐胸 → 没顶 → 散成几片往上飘"""
    w, h = CELLS["pillar"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    cx, by = w / 2, h - 5.0
    ph = 1.3 * f
    if f < 3:
        k = [0.5, 0.82, 1.0][f]
        for i, (x, hh, ww, b) in enumerate(((-21, 30, 7.5, 2), (22, 26, 7.0, 4), (-12, 52, 10.0, 3), (13, 46, 9.5, 5), (-3, 70, 12.5, 6), (6, 58, 9.0, 8))):
            lick(X, Y, m, cx + x, by + 3, hh * k * (1 + 0.06 * math.sin(ph + i * 2)), ww * (0.8 + 0.2 * k), b, ph + i * 1.9)
        root(m, X, Y, by + 2, cx, 31.0, 9.0, ph)
        for i, (x, y) in enumerate(((-14, 60), (16, 54), (5, 70))):   # 断开飘上去的小片
            fx, fy = cx + x + 3 * f, by - y * k - 4
            m[(np.abs(X - fx) * 1.4 + np.abs(Y - fy) < 3.0) & (m == 0)] = 2
    else:
        rng = np.random.default_rng(93)
        for i in range(9):   # 散：断开的小焰，越高越小
            z = i / 8
            lick(X, Y, m, cx + rng.uniform(-22, 22) * (1 - 0.3 * z), by - 4 - 58 * z, rng.uniform(11, 17) * (1 - 0.4 * z), 4.6 * (1 - 0.45 * z), rng.uniform(1, 5), i * 2.0)
    return vote(m, w, h, PAL, 0.4, edge=INK)


def orb(f):
    w, h = CELLS["orb"][2:4]
    X, Y = grid(w, h)
    x, y = X - w / 2, Y - h / 2
    a = np.arctan2(y, x)
    r = np.hypot(x, y)
    ph = math.tau * f / 3
    m = np.zeros(X.shape, int)
    lim = 7.6 + 1.0 * np.sin(a * 3 + ph) + 0.7 * np.sin(a * 5 - ph * 2)
    on = r < lim
    sw = np.sin(a * 2 + r * 0.75 - ph * 2)   # 往里收的漩
    m[on] = np.where(sw[on] > 0.55, 2, np.where(sw[on] > -0.3, 3, 4))
    m[on & (sw > 0.72) & (r < 6.2)] = 7
    m[r < 2.6] = 6
    m[r < 1.4] = 5
    for q in range(3):   # 甩出去的两三缕
        b = ph + math.tau * q / 3
        c, t, _ = curve(X, Y, [(w / 2 + 6.5 * math.cos(b), h / 2 + 6.5 * math.sin(b)), (w / 2 + 9.5 * math.cos(b + 0.5), h / 2 + 9.5 * math.sin(b + 0.5)), (w / 2 + 9.8 * math.cos(b + 1.0), h / 2 + 9.8 * math.sin(b + 1.0))], 1.5, 0.4)
        m[c & ~on] = 3
    return vote(m, w, h, PAL, 0.42, edge=INK)


def star(f):
    """命中的四角星（原作实机）：横的长、竖的短一点，边往里凹；碎的那格断成四截"""
    w, h = CELLS["star"][2:4]
    X, Y = grid(w, h)
    x, y = np.abs(X - w / 2), np.abs(Y - h / 2)
    rx, ry, p = [(15, 12, 0.62), (22, 18.5, 0.5), (22.5, 19, 0.44)][f]
    d = (x / rx) ** p + (y / ry) ** p
    m = np.zeros(X.shape, int)
    m[d < 1] = 7
    m[d < 0.86] = 6
    if f < 2:
        m[d < 0.66] = 5
    else:
        m[(d < 0.8)] = 7
        m[np.hypot(x / rx, y / ry) < 0.3] = 0
        m[(np.abs(x / rx - 0.62) < 0.05) | (np.abs(y / ry - 0.6) < 0.05)] = 0
    return vote(m, w, h, PAL, 0.42, edge=(48, 6, 16))


def plate(X, Y, w, h, rng, n, rx, ry):
    a = np.arctan2((Y - h / 2) / ry, (X - w / 2) / rx)
    r = np.hypot((X - w / 2) / rx, (Y - h / 2) / ry)
    lim = np.full(X.shape, 1.4)
    for q in range(n):
        d = math.tau * q / n + rng.uniform(-0.35, 0.35)
        lim = np.minimum(lim, rng.uniform(0.72, 0.98) / np.maximum(np.cos(a - d), 0.05))
    return r < lim


def frost(i):
    """从冻住的地上长出来的一簇冰晶：几根斜刺的棱柱，左面受光、右面深，根上一小片霜"""
    w, h = CELLS["frost"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    cx, by = w / 2, h - 3.0
    m[((X - cx) / [11, 9, 12, 7][i]) ** 2 + ((Y - by + 0.5) / 2.2) ** 2 < 1] = 15
    plan = [[(-6, 8, -5, 2.0), (5, 11, 5, 2.2), (-1, 17, -2, 2.8)], [(5, 7, 6, 1.8), (-2, 13, -4, 2.5)],
            [(-8, 6, -4, 1.7), (7, 8, 6, 2.0), (3, 14, 3, 2.6), (-3, 10, -3, 2.1)], [(0, 9, 3, 2.2), (-4, 5, -3, 1.6)]][i]
    for x0, L, lean, r in plan:
        n = math.hypot(lean, L)
        dx, dy = lean / n, -L / n
        u = (X - cx - x0) * dx + (Y - by) * dy
        v = (X - cx - x0) * -dy + (Y - by) * dx
        hw = np.where(u < n * 0.62, r, r * np.clip((n - u) / (n * 0.38), 0, 1))
        on = (u > -1.5) & (u < n) & (np.abs(v) < np.maximum(hw, 0.4))
        m[on] = np.where(v[on] < -0.25 * r, 13, np.where(v[on] < 0.35 * r, 14, 16))
    return vote(m, w, h, PAL, 0.42, edge=(58, 76, 110))


def chip(i):
    w, h = CELLS["chip"][2:4]
    X, Y = grid(w, h)
    rng = np.random.default_rng(150 + i)
    m = np.zeros(X.shape, int)
    on = plate(X, Y, w, h, rng, 4, [5.0, 4.2, 4.8, 3.4][i], [3.4, 3.8, 2.8, 3.0][i])
    v = (X - w / 2) * 0.5 + (Y - h / 2)
    m[on] = np.where(v[on] < -0.8, 13, np.where(v[on] < 1.2, 14, 16))
    return vote(m, w, h, PAL, 0.42, edge=(44, 52, 76))


ENEMY = os.path.join(ROOT, "game", "art", "enemies", "sami")
SHADE = [(122, 116, 140), (66, 61, 80), (36, 32, 45), (17, 15, 23)]   # 三档拉开 + 左上边光（原来三档太近，读成一团黑）
GHOST = [("e_sami_warrior", 0), ("e_sami_warrior", 3), ("e_sami_warrior_attack", 2), ("e_sami_warrior_attack", 3), ("e_sami_warrior_attack", 4), ("e_sami_warrior_attack", 6)]
BEAST = [("e_sami_mhshep", 0), ("e_sami_mhshep", 2), ("e_sami_mhshep_attack", 1), ("e_sami_mhshep_attack", 3), ("e_sami_mhshep_attack", 5)]


def shade(cell, src, i, eye):
    """现成帧条 → 黑影。1 纹素 = 帧条 @2x 的 2 像素"""
    w, h = CELLS[cell][2:4]
    name, f = src[i]
    im = Image.open(os.path.join(ENEMY, name + "@2x.png")).convert("RGBA")
    fw = 104 if cell == "ghost" else 70
    fr = im.crop((f * fw, 0, (f + 1) * fw, im.height)).resize((fw // 2, im.height // 2), Image.NEAREST)
    px = np.zeros((h, w, 4), np.uint8)
    a = np.asarray(fr)[:h, :w]
    px[:a.shape[0], :a.shape[1]] = a
    on = px[..., 3] > 127
    lum = px[..., :3] @ np.array([0.3, 0.59, 0.11])
    foot = np.nonzero(on.any(1))[0].max()
    q1, q2 = np.quantile(lum[on], [0.45, 0.82])
    out = np.zeros((h, w, 4), np.uint8)
    rng = np.random.default_rng(170 + i)
    keep = on.copy()
    for y in range(h):   # 下摆散成雾：越往下缺得越多，成缕地缺；砸下去的锤子不散
        u = (y - (foot - 13)) / 13.0
        if u > 0:
            for x in range(w):
                if keep[y, x] and not (cell == "ghost" and i >= 4 and x >= 34) and math.sin(x * 1.25 + i * 0.9) * 0.5 + 0.5 < u * 1.05:
                    keep[y, x] = False
    for y in range(h):
        for x in range(w):
            if keep[y, x]:
                c = SHADE[1] if lum[y, x] > q2 else (SHADE[2] if lum[y, x] > q1 else SHADE[3])
                if y < foot - 11 and ((y == 0 or not keep[y - 1, x]) or (x == 0 or not keep[y, x - 1])):
                    c = SHADE[0]
                out[y, x] = c + (255,)
    ink = np.zeros_like(keep)
    ink[1:] |= keep[:-1]; ink[:-1] |= keep[1:]; ink[:, 1:] |= keep[:, :-1]; ink[:, :-1] |= keep[:, 1:]
    out[ink & ~keep] = INK + (255,)
    ex, ey = eye[i]
    out[ey, ex:ex + 2] = RED[1] + (255,)
    out[ey, ex + 1] = RED[0] + (255,)
    return out


def ghost(i):
    return shade("ghost", GHOST, i, [(27, 8), (27, 8), (24, 10), (27, 9), (30, 14), (30, 14)])


def beast(i):
    return shade("beast", BEAST, i, [(24, 12), (24, 12), (25, 13), (27, 11), (26, 12)])


MAKE = {"ghost": ghost, "beast": beast, "crest": crest, "spear": spear, "wall": wall, "wisp": wisp, "mound": mound, "pillar": pillar, "orb": orb, "star": star, "frost": frost, "chip": chip}


def check_gd():
    if not os.path.exists(GD):
        return
    s = open(GD, encoding="utf-8").read()
    blk = s[s.index("const CELLS"):]
    blk = blk[:blk.index("\n}")]
    got = {k: [int(x) for x in v.split(",")] for k, v in re.findall(r'"(\w+)":\s*\[([\d, ]+)\]', blk)}
    if got != CELLS:
        sys.exit("blade_canon.gd 的 CELLS 对不上：%s" % {k: (got.get(k), CELLS.get(k)) for k in set(got) | set(CELLS) if got.get(k) != CELLS.get(k)})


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
            assert x + (i + 1) * w <= SIZE[0] and y + h <= SIZE[1], n
            assert not sheet[y:y + h, x + i * w:x + (i + 1) * w].any(), n + " 压到别的格子"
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
