#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""最后的骑士照原作改用的小件（docs/448 §17），烘成一张图 game/themes/deep_sea/fx/knight/canon.png。

1 纹素 = 2 世界像素，硬边不透明。原作依据：骑枪冲向波涛、跟巨浪搏斗（《愚人号》，萌娘百科引）；寒冷是他的能力（PRTS）；
关卡「命运的宠儿」里会挡路、会被打碎的碎石；重生后召来马身鱼尾的罗辛南特。所以全场只有四样料：
冻住的海浪、他手里那支银枪、碎冰碎霜、罗辛南特的蓝紫鱼尾。
  浪 wave     立着的冻浪：海水掀起来、卷过头那一刻冻住，浪舌下面挂着冰柱。五种大小差一倍多
  浪头 crest  往前推的一道冻浪：上沿 = 前沿（白沫），下面是一道道往后拉的水纹，四格往前翻；判定中线在第 CREST_MID 行
  冰柱 stone  几根粗的多棱冰柱并着从地里顶出来，脚下的地被掀翻；整的、裂的、只剩断根（12-25 用户「不太像柱子」，从裹着碎石的冻浪改过来）
  冰棱 spike  斜刺出来的冰棱，三种
  枪 lance    他手里那支枪（取自原作贴图 F_Weapon），平放，枪尖在右；第二格裹着一层霜
  碎冰 chip   六种
  水包 swell  水面拱起来的一团，四格（越来越高，最后一格顶上裂开白沫）
  水花 spray  炸起来的水，四格（起、满、散、落）
  霜 frost    贴地的霜花，五块
  海雾 mist   他散进去、又从里头走出来的那团雾，六格（聚、涌、满、散、撕开、剩几缕）
  尾 tail     罗辛南特的鱼尾扫过去带起来的蓝紫水幕，横着铺，两格
每件的位置写在 CELLS 里，跑完核对 knight_canon.gd 的 CELLS，对不上就报错。
用法（仓库根目录）：py -3.12 tools/knight_props_gen.py [--preview 图片路径 [--only 名字,…] [--k 3]]
银枪那两格从 build/prts_ref/_raw/sea_knight 取（tools/prts_spine.py，不入库）；没有原图时保留现成图里的。
"""
import argparse, math, os, re, sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sami_twin_props_gen import SS, curve, grid, vote  # noqa: E402
from props_zoom import zoom, zoom_grid  # noqa: E402

grid = zoom_grid(grid)
ZOOM = {"stone": (0.85, 20, 53), "wave": (0.85, 22, 51), "spray": (0.82, 29, 49)}      # 比队长（40）高出一截的收一号

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "themes", "deep_sea", "fx", "knight", "canon.png")
GD = os.path.join(ROOT, "game", "themes", "deep_sea", "mech", "knight_canon.gd")
INK = (8, 22, 34)
SEA = [(246, 253, 255), (208, 234, 244), (146, 198, 218), (86, 152, 182), (48, 104, 136), (28, 70, 98), (15, 42, 62)]   # 1–7 白沫 → 深水
VIO = [(214, 216, 255), (152, 158, 255), (90, 98, 216), (57, 66, 158), (32, 36, 96)]   # 8–12 鱼尾（原作鬃毛、尾鳍的颜色）
ROCK = [(142, 156, 166), (92, 104, 116), (58, 66, 78), (34, 39, 50)]   # 13–16 碎石
BLU = [(168, 216, 255), (78, 142, 236), (38, 78, 172), (22, 42, 104)]   # 半血的蓝火：比冰深、比冰艳，和浪分得开
PAL = SEA + VIO + ROCK + BLU
FOG = [(214, 228, 234), (174, 196, 206), (128, 154, 168), (88, 112, 128)]   # 海雾：比冰灰、比冰暗，不抢

CELLS = {
    "crest": [0, 0, 160, 32, 4],
    "wave": [0, 32, 52, 56, 5],
    "stone": [0, 192, 40, 58, 6],
    "spike": [380, 32, 28, 46, 3],
    "lance": [464, 34, 88, 14, 2],
    "chip": [464, 50, 12, 11, 6],
    "frost": [464, 62, 34, 18, 5],
    "swell": [0, 90, 60, 30, 4],
    "spray": [240, 90, 58, 54, 4],
    "tail": [472, 90, 84, 28, 2],
    "flame": [432, 146, 34, 44, 6],
    "mist": [0, 146, 72, 46, 6],
}
SIZE = (640, 252)
CREST_MID = 9   # 浪头那格里判定中线在第几行（从上往下，按纹素）


def bez(pts, t):
    n = len(pts) - 1
    return tuple(sum(math.comb(n, i) * t ** i * (1 - t) ** (n - i) * p[z] for i, p in enumerate(pts)) for z in (0, 1))


def foam_base(m, X, Y, cx, by, rw, sd, big=1.0):
    """根：一小坨一小坨冻在地上的白沫，大小差两三倍，前后错开，不是一块平板"""
    rng = np.random.default_rng(sd)
    n = int(rw * 0.8)
    lumps = []
    for q in range(n):
        u = (q + rng.uniform(0.1, 0.9)) / n * 2 - 1
        lumps.append((cx + u * rw, by + 2.2 * math.sqrt(1 - u * u) * rng.uniform(0.2, 1.1) - 0.6, rng.uniform(1.3, 3.7) * big * (1 - 0.4 * abs(u)), rng.uniform(0.9, 1.9) * big))
    for x, y, rx, ry in sorted(lumps, key=lambda q: q[1]):
        d = ((X - x) / rx) ** 2 + ((Y - y) / ry) ** 2
        on = d < 1
        m[on] = np.where((Y - y)[on] < 0.25 * ry, 1, 3)


# 浪的五个样子：多高、根上半宽、浪尖伸多远、垂多低、旁边跟着的小浪（偏移、比例）
WAVES = [
    dict(H=45, B=11.0, T=22, D=13, side=(15, .42)),
    dict(H=33, B=10.0, T=19, D=9, side=(-13, .5)),
    dict(H=23, B=8.0, T=15, D=6, side=None),
    dict(H=39, B=9.5, T=24, D=15, side=(-12, .62)),
    dict(H=16, B=7.0, T=13, D=4, side=(9, .7)),
]


def one_wave(X, Y, m, cx, by, q, s, sd):
    """一道冻浪：后背是一道长坡，越往上越陡，到顶往前一扑，收成一个尖；前面是一整片往里凹的暗面。
    水纹从根上一条条收到尖上。只有往前扎的冰爪，底下不挂穗子：挂了穗子、两边一样圆，缩小以后就是一只水母"""
    H, B, T, D = (q[k] * s for k in ("H", "B", "T", "D"))
    back = [(cx - B * 1.75, by + 2), (cx - B * 0.75, by - H * 0.16), (cx - B * 0.72, by - H * 1.12), (cx + T * 0.45, by - H * 1.12), (cx + T, by - H + D)]
    frnt = [(cx + B * 1.15, by + 2), (cx + B * 0.5, by - H * 0.2), (cx + B * 0.3, by - H * 0.72), (cx + T * 0.42, by - H * 0.84), (cx + T, by - H + D)]
    ys, xs = X.shape
    step = X[0, 1] - X[0, 0]
    t = np.linspace(0, 1, 420)[:, None]
    z = np.linspace(0, 1, 150)[None, :]
    bb = [sum(math.comb(4, i) * t ** i * (1 - t) ** (4 - i) * p[k] for i, p in enumerate(back)) for k in (0, 1)]
    ff = [sum(math.comb(4, i) * t ** i * (1 - t) ** (4 - i) * p[k] for i, p in enumerate(frnt)) for k in (0, 1)]
    px = bb[0] * (1 - z) + ff[0] * z
    py = bb[1] * (1 - z) + ff[1] * z
    ix = np.floor((px - X[0, 0]) / step + 0.5).astype(int)
    iy = np.floor((py - Y[0, 0]) / step + 0.5).astype(int)
    T0, Z0 = np.broadcast_to(t, px.shape), np.broadcast_to(z, px.shape)
    rib = np.sin(Z0 * 17 + 2.2 * T0 + sd) + 0.5 * np.sin(Z0 * 39 + sd * 3 + 5 * T0)   # 收到尖上的水纹：粗细不一
    tone = np.where(Z0 < 0.3, 3, np.where(Z0 < 0.56, 4, np.where(Z0 < 0.8, 5, 6)))
    tone = np.where((rib > 0.95) & (Z0 < 0.9), np.maximum(tone - 1, 2), tone)
    tone = np.where((rib < -1.0) & (Z0 > 0.2), np.minimum(tone + 1, 7), tone)
    foam = np.interp(T0, [0, 0.22, 0.5, 0.72, 0.9, 1.0], [0.0, 0.05, 0.16, 0.3, 0.62, 1.1])   # 背脊上的白沫：到尖上全白
    foam = foam * (1 + 0.28 * np.sin(T0 * 31 + sd * 2) + 0.18 * np.sin(T0 * 67 + sd))
    tone = np.where(Z0 < foam + 0.1, 2, tone)
    tone = np.where(Z0 < foam, 1, tone)
    tone = np.where((Z0 > 0.94) & (T0 > 0.3) & (T0 < 0.86), 4, tone)   # 前沿薄，透一线光
    ok = (ix >= 0) & (ix < xs) & (iy >= 0) & (iy < ys) & (py < by + 0.6)
    m[iy[ok], ix[ok]] = tone[ok]
    rng = np.random.default_rng(int(sd * 100) + 7)
    n = max(3, int(5.5 * s + 0.5))
    for i in range(n):   # 往前扎的冰爪：直的、尖的，长短差两三倍，越靠尖越长
        f = 0.5 + 0.5 * (i + rng.uniform(-0.2, 0.2)) / max(1, n - 1)
        f = min(max(f, 0.0), 1.0)
        x0, y0 = bez(back, f)
        x1, y1 = bez(back, f - 0.05)
        dx, dy = x0 - x1, y0 - y1
        k = math.hypot(dx, dy) + 1e-9
        dx, dy = dx / k, dy / k
        out = 0.95 - 0.95 * (f - 0.5) / 0.5   # 背脊上的往外岔，尖上的顺着走
        ex, ey = dx + dy * out, dy - dx * out
        k = math.hypot(ex, ey)
        ex, ey = ex / k, ey / k
        L = (5.5 + 4.5 * (f - 0.5) / 0.5) * rng.uniform(0.7, 1.3) * (0.4 + 0.6 * s)
        r = (1.1 + 0.9 * s) * rng.uniform(0.8, 1.15)
        u = (X - x0) * ex + (Y - y0) * ey
        v = -(X - x0) * ey + (Y - y0) * ex
        c = (u > -2.2 * s) & (u < L) & (np.abs(v) < np.maximum(r * np.clip(1 - u / L, 0, 1), 0.0))
        m[c] = np.where(v[c] < 0.25 * r, 1, 2)
    for i in range(1 if s < 0.6 else 3):   # 冻住了：身上几道直直的冰棱面
        z0 = rng.uniform(0.25, 0.7)
        t0 = rng.uniform(0.18, 0.5)
        c = ok & (np.abs(Z0 - z0 - (T0 - t0) * 1.5) < 0.035 / max(s, 0.5)) & (np.abs(T0 - t0) < 0.13)
        m[iy[c], ix[c]] = 1 if i == 0 else 2


def wave(i):
    w, h = CELLS["wave"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    q = WAVES[i]
    cx, by = w / 2 - 5, h - 5.0
    if q["side"]:
        dx, s = q["side"]
        one_wave(X, Y, m, cx + dx, by + 0.6, q, s, 2.1 + i)
    one_wave(X, Y, m, cx, by, q, 1.0, 0.6 + i * 1.3)
    foam_base(m, X, Y, cx - 2, by, q["B"] * 1.5 + 2, 300 + i)
    return vote(m, w, h, PAL, 0.42, edge=INK)


def crest(f):
    """往前推的一道浪：上沿朝前。前沿是一排往前勾的白沫，紧跟着一道暗的（浪舌的影子），浪身是一条条往后拉的水纹，尾巴断成几缕"""
    w, h = CELLS["crest"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    ph = math.tau * f / 4
    rng = np.random.default_rng(17)
    # 前沿的鼓包：每个 9–19 宽，高矮差一倍；位置固定，随格子轻轻起伏
    xs, x = [], 0.0
    while x < w:
        ww = rng.uniform(9, 19)
        xs.append((x, ww, rng.uniform(2.6, 6.4), rng.uniform(0, 6.28)))
        x += ww
    k = w / x
    front = np.full(X.shape, 9.0)
    lean = np.zeros(X.shape)
    for x0, ww, hh, p0 in xs:
        a, b = x0 * k, (x0 + ww) * k
        t = (X - a) / (b - a)
        on = (t >= 0) & (t < 1)
        t2 = np.clip(t, 0, 1) ** 1.35   # 一律朝一边勾
        lift = hh * (1 + 0.16 * math.sin(ph + p0)) * np.sqrt(np.clip(1 - (2 * t2 - 1) ** 2, 0, 1))
        front = np.where(on, 8.6 - lift, front)
        lean = np.where(on, t, lean)
    bot = 20.0 + 1.6 * np.sin(X * 0.13 + 0.5) + 1.0 * np.sin(X * 0.37 + ph)
    u = (Y - front) / (bot - front)
    on = (Y > front) & (Y < bot)
    rib = np.sin(X * 0.62 + 1.7 * np.sin(X * 0.11) + Y * 0.16 + 0.5 * math.sin(ph))   # 浪身上往后拉的水纹
    tone = np.where(rib > 0.55, 3, np.where(rib > -0.35, 4, 5))
    tone = np.where(u > 0.62, tone + 1, tone)
    m[on] = tone[on]
    d = Y - front
    m[on & (d < 5.4)] = 6           # 浪舌底下的影子
    m[on & (d < 4.0)] = 2
    m[on & (d < 2.5)] = 1
    m[on & (d < 4.0) & (d > 1.6) & (lean > 0.78)] = 3   # 两个鼓包之间的凹处
    for i in range(34):   # 尾巴：一缕缕没跟上的水，长短差几倍
        x0 = rng.uniform(0, w)
        L = rng.uniform(2.5, 11) * (1 + 0.12 * math.sin(ph + i))
        r = rng.uniform(0.9, 2.3)
        t = (Y - 18.5) / L
        c = (t > 0) & (t < 1) & (np.abs(X - x0 - 1.5 * t * math.sin(i)) < r * np.clip(1 - t, 0, 1) ** 0.7)
        m[c & (m == 0)] = 5 if i % 3 else 4
        m[c & (np.abs(X - x0) < 0.5) & (t < 0.6)] = 2 if i % 4 == 0 else 4
    for i in range(9):   # 甩在前头的几粒沫
        x0, y0 = rng.uniform(3, w - 3), rng.uniform(0.8, 3.2)
        c = np.abs(X - x0) + np.abs(Y - y0 - 0.5 * math.sin(ph + i)) < rng.uniform(0.9, 1.5)
        m[c & (m == 0)] = 1
    return vote(m, w, h, PAL, 0.42, edge=INK)


def plate(X, Y, cx, cy, rng, n, rx, ry):
    a = np.arctan2((Y - cy) / ry, (X - cx) / rx)
    r = np.hypot((X - cx) / rx, (Y - cy) / ry)
    lim = np.full(X.shape, 1.4)
    for q in range(n):
        d = math.tau * q / n + rng.uniform(-0.35, 0.35)
        lim = np.minimum(lim, rng.uniform(0.74, 0.98) / np.maximum(np.cos(a - d), 0.05))
    return r < lim


def poly(X, Y, pts):
    """多边形里面（奇偶）"""
    on = np.zeros(X.shape, bool)
    for (x0, y0), (x1, y1) in zip(pts, pts[1:] + pts[:1]):
        if y0 != y1:
            on ^= ((Y >= min(y0, y1)) & (Y < max(y0, y1)) & (X < x0 + (Y - y0) / (y1 - y0) * (x1 - x0)))
    return on


def seam(X, Y, m, pts, wide, col, lim):
    for (x0, y0), (x1, y1) in zip(pts[:-1], pts[1:]):
        L = math.hypot(x1 - x0, y1 - y0)
        dx, dy = (x1 - x0) / L, (y1 - y0) / L
        u, v = (X - x0) * dx + (Y - y0) * dy, np.abs((X - x0) * -dy + (Y - y0) * dx)
        m[(u > -0.4) & (u < L + 0.4) & (v < wide) & lim] = col


def prism(X, Y, m, cx, by, w, H, lean, sd, chop=1.0):
    """一根多棱的冰柱：左面受光、正面透着里头的裂、右面深；顶上是一刀劈斜的断口。chop = 断口有多斜"""
    n = np.random.default_rng(sd)
    t = np.clip((by - Y) / H, 0, 1.2)
    hw = w / 2 * (1.06 - 0.12 * t)
    u = (X - cx - lean * t) / hw
    e0, e1 = -0.42, 0.36      # 两条竖棱在哪
    front = np.interp(u, [-1, e0, e1, 1], [H - 5 * chop, H - 11 * chop, H - 8 * chop, H - 1.5 * chop])
    back = np.interp(u, [-1, -0.3, 0.55, 1], [H - 5 * chop, H + 1.5 * chop, H + 3 * chop, H - 1.5 * chop])
    y = by - Y
    on = (np.abs(u) < 1) & (y > -1) & (y < back)
    top = on & (y >= front)
    wall = on & ~top
    m[wall & (u < e0)] = 3
    m[wall & (u >= e0) & (u < e1)] = 4
    m[wall & (u >= e1)] = 6
    # 面里头：顺着柱子走的长裂和断断续续的亮条，长短粗细都不一样
    for k in range(int(w * 0.8)):
        c = n.uniform(-0.92, 0.94)
        y0 = n.uniform(0.02, 0.72) * H
        y1 = y0 + n.uniform(0.1, 0.42) * H
        wd = n.uniform(0.35, 0.95) / hw
        s_ = wall & (np.abs(u - c - 0.05 * np.sin(y * 0.3 + k)) < wd) & (y > y0) & (y < y1)
        m[s_] = np.where(u[s_] < e0, 2, np.where(u[s_] < e1, 5 if k % 3 else 3, 5 if k % 2 else 7))
    # 横着的断面：一两道斜的亮口，像掰过又冻上
    for k in range(2 if H > 30 else 1):
        q = H * n.uniform(0.25, 0.68)
        s_ = wall & (np.abs(y - q - u * n.uniform(-4, 4)) < 0.55) & (u > n.uniform(-0.9, -0.3)) & (u < n.uniform(0.1, 0.8))
        m[s_] = np.where(u[s_] < e1, 2, 4)
    m[wall & (np.abs(u - e0) < 0.55 / hw)] = 2      # 竖棱：左边那条亮，右边那条暗
    m[wall & (np.abs(u - e1) < 0.45 / hw)] = 5
    m[wall & (u < -1 + 1.0 / hw)] = 1
    m[wall & (y > front - 1.1)] = 1                 # 断口的边
    m[top] = np.where(y[top] > (front + back)[top] / 2 + 0.6, 2, 1)


def stone(i):
    """冰柱：几根粗的多棱冰柱并着从地里顶出来，中间那根最粗最高，脚下的地被掀翻成石板。i = 0 整的，1 裂了，2 只剩断根；3–5 = 另一种排法（不靠镜像换样子：镜像会把受光面翻过来）"""
    b, i = i >= 3, i % 3
    w, h = CELLS["stone"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    cx, by = w / 2, h - 6.0
    rng = np.random.default_rng(71)
    if i < 2 and b:
        prism(X, Y, m, cx - 9.0, by - 1.5, 10.0, 35, -2.6, 25, 0.6)
        prism(X, Y, m, cx + 10.0, by - 1.0, 8.0, 21, 3.4, 26, 0.55)
        prism(X, Y, m, cx + 1.0, by, 17.0, 44, -0.6, 23)
        prism(X, Y, m, cx - 6.5, by + 1.2, 7.5, 13, -1.4, 28, 0.5)
    elif i < 2:
        prism(X, Y, m, cx + 9.5, by - 1.5, 9.5, 31, 3.0, 5, 0.6)
        prism(X, Y, m, cx - 9.0, by - 1.0, 8.5, 25, -3.2, 6, 0.55)
        prism(X, Y, m, cx - 0.5, by, 17.5, 47, 0.8, 3)
        prism(X, Y, m, cx + 7.5, by + 1.2, 7.5, 15, 1.6, 8, 0.5)
    if i < 2:
        if i == 1:
            on = m > 0
            P = lambda *q: [(cx + (-x if b else x), by - y) for x, y in q]
            for pts in (P((-9, 38), (-4, 33), (-6, 25), (2, 19), (-1, 10), (3, 2)), P((2, 19), (8, 23), (12, 18)), P((-6, 25), (-11, 21), (-13, 13)), P((-4, 33), (3, 36), (7, 32))):
                seam(X, Y, m, [(x + 1.0, y + 0.7) for x, y in pts], 0.6, 1, on)
                seam(X, Y, m, pts, 0.8, 7, on)
    else:
        s = -1 if b else 1
        prism(X, Y, m, cx + 9.0 * s, by - 1.5, 9.0, 11, 1.2 * s, 15, 0.7)
        prism(X, Y, m, cx - 8.5 * s, by - 1.0, 8.5, 8, -1.2 * s, 16, 0.6)
        prism(X, Y, m, cx - 0.5, by, 17.0, 15, 0.4, 13, 0.9)
    # 脚下：被顶翻的地面，一块块朝外翘着，大小不一；缝里冻着霜
    for x0, y0, rx, ry in ((-15, 1.5, 4.6, 3.0), (-8, -0.6, 5.6, 3.0), (15, 1.2, 4.2, 3.4), (1.5, -1.6, 6.2, 2.3), (9.5, -0.8, 4.4, 2.5), (-12.5, -2.0, 2.8, 1.7), (17, -1.6, 2.2, 1.5)):
        c = plate(X, Y, cx + x0, by - y0, rng, 5, rx, ry)
        f = (X - cx - x0) / rx * 0.55 + (Y - by + y0) / ry
        m[c] = np.where(f[c] < -0.55, 1, np.where(f[c] < -0.2, 13, np.where(f[c] < 0.3, 14, np.where(f[c] < 0.72, 15, 16))))
    return vote(m, w, h, PAL, 0.42, edge=INK)


def spike(i):
    """冰棱：几根斜刺的棱柱，左面受光、右面深，根上翻着碎冰"""
    w, h = CELLS["spike"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    cx, by = w / 2, h - 4.0
    plan = [[(-5, 17, -6, 2.6), (6, 22, 5, 2.8), (0, 38, 3, 3.9)], [(6, 14, 6, 2.3), (-3, 31, -6, 3.5)], [(-7, 12, -4, 2.2), (7, 27, 3, 3.1), (-1, 23, -4, 3.0)]][i]
    for x0, L, lean, r in plan:
        n = math.hypot(lean, L)
        dx, dy = lean / n, -L / n
        u = (X - cx - x0) * dx + (Y - by) * dy
        v = (X - cx - x0) * -dy + (Y - by) * dx
        hw = np.where(u < n * 0.55, r * (0.82 + 0.18 * u / (n * 0.55)), r * np.clip((n - u) / (n * 0.45), 0, 1) ** 0.9)
        on = (u > -1.5) & (u < n) & (np.abs(v) < np.maximum(hw, 0.45))
        z = v / np.maximum(hw, 0.45)
        m[on] = np.where(z[on] < -0.4, 1, np.where(z[on] < 0.12, 2, np.where(z[on] < 0.62, 4, 5)))
        m[on & (np.abs(z - 0.12) < 0.1)] = 3
        m[on & (u < n * 0.2) & (z > -0.4)] = 5
        m[on & (np.abs(u - n * 0.44 - v * 0.9) < 0.6) & (z > -0.4)] = 2   # 横着一道裂
    foam_base(m, X, Y, cx, by, 10.5, 340 + i, 0.9)
    return vote(m, w, h, PAL, 0.42, edge=INK)


def chip(i):
    w, h = CELLS["chip"][2:4]
    X, Y = grid(w, h)
    rng = np.random.default_rng(150 + i)
    c = plate(X, Y, w / 2, h / 2, rng, 3 + i % 3, [5.0, 4.4, 4.8, 3.4, 2.8, 5.2][i], [2.6, 4.2, 3.2, 3.0, 2.6, 2.0][i])
    m = np.zeros(X.shape, int)
    v = (X - w / 2) * 0.55 + (Y - h / 2)
    m[c] = np.where(v[c] < -1.0, 1, np.where(v[c] < 0.7, 3, 5))
    return vote(m, w, h, PAL, 0.42, edge=INK)


def lick(X, Y, m, cx, by, H, B, lean, sd):
    """一舌往上蹿的水：根宽尖细、整个往前倾，身上是顺着往上收的水纹，尖上全白。
    里头是实的：掏空一块就成了冰屋、成了水母"""
    v = np.clip((by - Y) / H, 0, 1)            # 0 根 1 尖
    mid = cx + lean * v ** 2.5
    hw = B * (1 - v) ** 0.8 * (1 + 0.16 * np.sin(v * 9 + sd)) + 0.35
    u = (X - mid) / hw
    on = (np.abs(u) < 1) & (Y < by + 0.5) & (Y > by - H)
    rib = np.sin(u * 5.2 + v * 3.1 + sd) + 0.5 * np.sin(u * 11.0 - v * 5 + sd * 2.3)
    tone = np.where(u < -0.35, 3, np.where(u < 0.3, 4, np.where(u < 0.72, 5, 6)))
    tone = np.where(rib > 1.0, np.maximum(tone - 1, 2), tone)
    tone = np.where(rib < -1.05, np.minimum(tone + 1, 7), tone)
    foam = -0.86 + 1.9 * np.clip(v - 0.5, 0, 1) ** 1.1 * 2 + 0.2 * np.sin(v * 26 + sd)
    tone = np.where(u < foam + 0.26, 2, tone)
    tone = np.where(u < foam, 1, tone)
    m[on] = tone[on]


def swell(f):
    """水面往上蹿：一丛水舌挤着往一边扑，高矮差两三倍，一格比一格高；最后一格最高那舌已经要扑出去"""
    w, h = CELLS["swell"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    cx, by = w / 2, h - 5.0
    k = [0.3, 0.55, 0.8, 1.0][f]
    rng = np.random.default_rng(350)
    par = [(-14, .5, 4.6), (12, .44, 4.2), (4, .74, 5.0), (-5, 1.0, 5.6), (-10, .34, 3.4), (8, .28, 3.2), (17, .22, 2.6), (-1, .4, 3.6)]   # 后面的先画
    for q, (x0, s0, b0) in enumerate(par):
        s = s0 * (1 + 0.16 * math.sin(f * 2.3 + q * 1.9))
        H = max(3.0, 23.0 * k * s)
        lick(X, Y, m, cx + x0 * (0.8 + 0.2 * k) - 3, by + (0.9 if q > 3 else 0.0), H, b0 * (0.75 + 0.35 * k), H * rng.uniform(0.6, 0.85), q * 1.7 + 0.5 * f)
    foam_base(m, X, Y, cx, by + 1.0, 17 + 8 * k, 360 + f, 0.7 + 0.25 * k)
    return vote(m, w, h, PAL, 0.4, edge=INK)


def lump(X, Y, m, x, y, r, k0=1, sq=1.0):
    """一坨圆沫：左上白，右下一弯影子。k0 = 最亮那一档的色号；小的只有白"""
    dx, dy = (X - x) / r, (Y - y) / (r * sq)
    on = dx * dx + dy * dy < 1
    s = dx * 0.62 + dy
    tone = np.where(s < 0.12, k0, np.where(s < 0.72, k0 + 1, k0 + 2)) if r > 2.0 else np.where(s < 0.35, k0, k0 + 1)
    m[on] = tone[on]


def cloud(X, Y, m, blobs, k0=1, n=4, soft=0.55):
    """一团雾 / 雪粉：几个圆包揉成一整团，明暗连着走，不是一颗颗珠子串起来。blobs = [(x, y, r)…]，k0 起的 n 档由亮到暗"""
    wt, nx, ny = 1e-9, 0.0, 0.0
    on = np.zeros(X.shape, bool)
    for x, y, r in blobs:
        dx, dy = X - x, Y - y
        q = r * r - dx * dx - dy * dy
        on |= q > 0
        w = np.where(q > 0, np.exp(np.sqrt(np.maximum(q, 0)) * soft), 1e-7)
        wt, nx, ny = wt + w, nx + w * dx / r, ny + w * dy / r
    s = (nx * 0.62 + ny) / wt
    m[on] = np.clip(np.floor((s[on] + 0.55) / 1.15 * n), 0, n - 1) + k0


def plume(X, Y, m, cx, by, peaks, sd, brk=0.0, crown=1.0):
    """水从底下拱起来：几个圆头连成一整团，根上往外铺开，顶是圆的；水顺着它往下淌。peaks = [(离中间多远, 多高, 多粗, 多直)…]，第一个最高；多直 = 2.7 是圆包，越大越像一根直的柱子。
    brk = 断到几成：身子上烂开一个个圆窟窿，越往上越空。
    不许画成一片片往外岔的尖舌（12-26 用户：尖刺用得太多，一眼全一样），也不许各站各的（一根根分开就成了冰柱）"""
    rng = np.random.default_rng(sd)
    x = X - cx
    yy = by - Y

    def prof(u, wob=1.0):
        t = 0.0
        for x0, H, W, e in peaks:
            t = t + (H * np.exp(-np.abs((u - x0) / W) ** e)) ** 3
        base = peaks[0][1] * 0.17 * np.exp(-np.abs(u / (peaks[0][2] * 2.7)) ** 3)            # 根上铺开的那一圈
        return np.cbrt(t + base ** 3) * (1 + wob * (0.035 * np.sin(u * 0.9 + sd) + 0.03 * np.sin(u * 1.9 + sd * 2)))

    top = prof(x + 0.7 * np.sin(yy * 0.3 + sd))                                                # 两边一鼓一缩，不是直上直下
    on = (yy > -1.0) & (yy < top) & (top > 1.6)
    d = np.clip(yy / np.maximum(top, 0.1), 0, 1)                                              # 0 根 → 1 顶
    sl = prof(x + 1.6, 0.0) - prof(x - 1.6, 0.0)                                              # 左坡 > 0 迎光，右坡背光
    lit = np.clip(sl / 9.0, -1, 1)
    tone = 4.1 - 1.5 * lit - 0.5 * d + 0.55 * np.sin(x * 1.05 + 1.3 * np.sin(yy * 0.13 + sd) + sd)   # 一缕缕往下淌的水
    m[on] = np.clip(np.round(tone[on]), 2, 6)
    run = on & (np.sin(x * 1.05 + 1.3 * np.sin(yy * 0.13 + sd) + sd + 0.9) < -0.93) & (np.sin(yy * 0.33 + np.round(x / 6.0) * 2.1) > -0.2)
    m[run] = 1
    if brk > 0:
        n = int(26 * brk)
        for q in range(n):
            hx = rng.uniform(-1.6, 1.6) * peaks[0][2]
            hy = float(prof(np.array(hx), 0.0)) * rng.uniform(0.3, 1.05)
            r = rng.uniform(1.2, 3.4) * (0.5 + 0.5 * brk) * (0.6 + 0.5 * hy / peaks[0][1])
            m[((x - hx) / r) ** 2 + ((yy - hy) / (r * 1.35)) ** 2 < 1] = 0
    for x0, H, W, e in peaks:                                                    # 每个圆头上顶着几坨白沫，大小差两三倍，露着水
        for z in range(max(2, int(W * 0.75 * crown))):
            u = x0 + W * rng.uniform(-1.0, 0.85)
            yt = min(float(prof(np.array(u), 0.0)), H)
            lump(X, Y, m, cx + u, by - max(yt, H * (0.62 if e > 3 else 0.0)) + rng.uniform(-0.4, 1.6) - brk * rng.uniform(0, 5), rng.uniform(1.1, 3.1) * crown * (1 - 0.25 * brk), 1, 0.85)


def spray(f):
    """炸起来的水：一汪水鼓起来 → 往四面甩出几股，脖子细、股头鼓成一颗圆水珠，长短粗细都不一样 → 股从根上断开，散成水珠 → 水珠掉回去，砸出一小圈水纹。
    不许画成尖舌（12-26 用户：尖刺用得太多），也不许画成一块平底的方墩（排成一排像一块块蛋糕）"""
    w, h = CELLS["spray"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    cx, by = w / 2, h - 7.0
    rng = np.random.default_rng(81)
    arms = [(-0.46, 29, 4.2, 0.36), (0.07, 41, 5.4, -0.14), (0.6, 23, 3.8, 0.3)]    # (离竖直偏多少, 多长, 多粗, 往下弯多少)。只要三股：五股往外张就成了海星
    k = [0.4, 1.0, 1.14][min(f, 2)]
    blobs = []
    if f < 3:
        for a, L, r, bend in arms:
            n = 13
            for q in range(n):
                u = q / (n - 1.0)
                if f == 2 and (u < 0.5 or 0.62 < u < 0.86):                 # 断开：根上没了，剩几颗大水珠
                    continue
                b = a + bend * u * u * (1 if a > 0 else -1)
                d = L * k * u
                blobs.append((cx + math.sin(b) * d * 0.92, by - math.cos(b) * d + (4.0 * u * u if f == 2 else 0.0),
                              r * (0.5 + 1.1 * (1 - u) ** 2 + 0.52 * max(0.0, (u - 0.76) / 0.24) ** 0.7) * [0.9, 1.0, 1.0][f]))    # 根粗、脖子细、头上鼓成一颗大水珠
        blobs += [(cx + x, by - y, r) for x, y, r in ([(0, 4, 9.6), (-9, 1.5, 5.2), (9, 1.5, 5.8)] if f == 0 else
                                                       [(0, 4.6, 9.4), (-6.5, 2.2, 6.0), (7, 2.4, 6.4)] if f == 1 else
                                                       [(-7, 1.6, 5.2), (4, 2.6, 6.4), (13, 0.8, 3.8), (-15, 0.4, 3.0), (-1, 1, 5.0)])]
        cloud(X, Y, m, blobs, 1, 5, 0.6)
        a = np.arctan2(X - cx, by + 9 - Y)                             # 一缕缕顺着往外甩的水
        run = (m > 1) & (np.sin(a * 13 + 0.5 * np.sin(np.hypot(X - cx, Y - by) * 0.3)) > 0.72)
        m[run] = np.maximum(m[run] - 1, 1)
    for q in range([3, 9, 12, 7][f]):                                  # 甩出去的小水珠：圆的，大小差两三倍；落的时候都在低处
        a = rng.uniform(-1.25, 1.25)
        R = rng.uniform(0.8, 1.12)
        x = cx + math.sin(a) * R * [17, 27, 29, 24][f]
        y = by - 2 - math.cos(a) * R * [20, 42, 38, 15][f]
        lump(X, Y, m, min(max(x, 3), w - 3), max(y, 3), rng.uniform(0.9, 2.2) * [0.8, 0.9, 1.05, 1.1][f], 1, 1.1)
    if f == 3:                                                         # 落回去：一小圈断开的水纹，当中一坨塌下去的沫
        for a0, a1 in ((0.35, 1.5), (2.3, 3.5), (4.4, 5.3)):
            e = np.hypot((X - cx) / 19.0, (Y - by) / 5.6)
            ang = np.arctan2((Y - by) / 0.3, X - cx) % math.tau
            m[(np.abs(e - 1) < 0.13) & (ang > a0) & (ang < a1)] = 2
        cloud(X, Y, m, [(cx - 3, by - 0.5, 4.0), (cx + 3.5, by, 3.2), (cx - 8, by + 0.6, 2.2)], 1, 4)
    m[Y > h - 1.2] = 0
    return vote(m, w, h, PAL, 0.4, edge=INK)


def flame(f):
    """半血以后绕着他的蓝火：贴着身后往上舔的几舌，芯亮边暗，尖上撕成火星；没有白沫、没有描边，跟浪分得开"""
    w, h = CELLS["flame"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    cx = w / 2
    b = len(PAL) - 3   # 色号从 1 数：b = 蓝火最亮那一档
    ph = math.tau * f / 6
    par = [(-8, .58, 3.0, 0.0), (6, .78, 3.4, 2.1), (-1, 1.0, 3.9, 4.0), (-12, .3, 2.0, 5.2), (11, .42, 2.3, 1.1)]
    for x0, s0, b0, p0 in par:
        by = h - 2.0 - 3.2 * abs(math.sin(p0 * 1.7 + 0.6))   # 舌根高低不齐，底边不连成一条线
        H = 34.0 * s0 * (0.86 + 0.16 * math.sin(ph + p0))
        v = np.clip((by - Y) / H, 0, 1)
        mid = cx + x0 * (1 - 0.2 * v) + (1.6 + 4.2 * v) * np.sin(v * 5.0 - ph + p0) * v
        hw = b0 * np.sin(np.clip(v * 0.96 + 0.04, 0, 1) * math.pi) ** 0.8 * (1 - 0.5 * v) + 0.2   # 根收进去：一舌一舌分开，不连成一堵墙
        u = np.abs(X - mid) / hw
        on = (u < 1) & (Y < by) & (Y > by - H)
        tear = (v > 0.62) & (np.sin(v * 21 - ph * 2 + p0 * 3) > 0.35)   # 尖上断开
        heat = (1 - u) * 1.1 + 0.5 * np.sin(np.clip(v * 1.25, 0, 1) * math.pi) - 0.42   # 最亮的在舌根往上一点，不在地上
        tone = np.where(heat > 0.98, b, np.where(heat > 0.62, b + 1, np.where(heat > 0.28, b + 2, b + 3)))
        put = on & ~tear
        m[put & ((m == 0) | (tone < m))] = tone[put & ((m == 0) | (tone < m))]
    return vote(m, w, h, PAL, 0.4, edge=None)


def frost(i):
    """贴地的霜花：一像素细的霜枝往外岔，枝上长短不一的小刺，外头散几粒霜。实心的一片会读成石板，所以只有线和点"""
    w, h = CELLS["frost"][2:4]
    out = np.zeros((h, w, 4), np.uint8)
    rng = np.random.default_rng(220 + i)
    cx, cy = w / 2, h / 2

    def dot(x, y, t):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < w and 0 <= y < h and (out[y, x, 3] == 0 or t == 1):
            out[y, x] = (*PAL[t - 1][:3], 255)

    n = [4, 5, 3, 5, 3][i]
    big = [15, 13, 16, 12, 9][i]
    a0 = rng.uniform(0, math.tau)
    for q in range(n):
        a = a0 + math.tau * (q + rng.uniform(-0.3, 0.3)) / n
        L = big * rng.uniform(0.45, 1.0)
        dx, dy = math.cos(a), math.sin(a) * 0.52
        for z in np.arange(1.5, L, 0.5):
            if z > L * 0.6 and int(z) % 4 == 0:   # 越往外越断
                continue
            dot(cx + dx * z, cy + dy * z, 1 if z < L * 0.45 else 2)
        z = rng.uniform(2.5, 4.0)
        while z < L - 1.5:   # 小刺：斜着往外，一边长一边短
            for s in (1, -1):
                b = a + s * rng.uniform(0.75, 1.05)
                l2 = (1 - z / L) * rng.uniform(2.5, 6.5) + 1.0
                for t in np.arange(0.8, l2, 0.5):
                    dot(cx + dx * z + math.cos(b) * t, cy + dy * z + math.sin(b) * 0.52 * t, 2)
            z += rng.uniform(2.6, 4.2)
    for _ in range(7):
        a, r = rng.uniform(0, math.tau), big * rng.uniform(0.5, 1.05)
        dot(cx + math.cos(a) * r, cy + math.sin(a) * r * 0.52, 2 if rng.random() < 0.6 else 3)
    return out


def mist(f):
    """海雾：一团团贴着水面翻的雾，边上被风撕成一缕缕，不是一串圆球；没有描边，跟硬邦邦的冰分得开"""
    w, h = CELLS["mist"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    cx, by = w / 2, h - 6.0
    rng = np.random.default_rng(410)
    k = [0.42, 0.74, 1.0, 1.08, 1.14, 1.2][f]
    gone = [0.0, 0.0, 0.0, 0.3, 0.62, 0.86][f]
    lumps = [(rng.uniform(-1, 1), rng.uniform(0, 1) ** 1.3, rng.uniform(4.5, 11.5), rng.uniform(0, 1)) for _ in range(17)]
    for x0, y0, r, late in sorted(lumps, key=lambda q: -q[1]):
        r2 = r * (0.55 + 0.45 * min(k, 1.0)) * (1 - 0.75 * max(0.0, gone - late * 0.5))
        if r2 < 1.6:
            continue
        x = cx + x0 * 15.5 * k + 1.5 * f * (1 if x0 > 0 else -1) * (f > 2)
        y = by - y0 * (25 - 9 * abs(x0)) * k - 1.4 * max(0, f - 2) - r2 * 0.3
        a = np.arctan2(Y - y, X - x)
        d = np.hypot((X - x) / 1.35, Y - y) / r2 + 0.13 * np.sin(a * 5 + x0 * 9) + 0.08 * np.sin(a * 11 + y0 * 9)
        on = d < 1
        v = ((X - x) * -0.35 + (Y - y)) / r2   # 上头亮、底下暗
        m[on] = np.where(v[on] < -0.5, 1, np.where(v[on] < -0.05, 2, np.where(v[on] < 0.55, 3, 4)))
    if f > 1:   # 横着撕开的口子：越到后面越宽
        tear = np.sin(Y * 0.95 + 1.6 * np.sin(X * 0.13 + f) + f * 1.3) + 0.5 * np.sin(X * 0.31 - Y * 0.5)
        m[tear > [9, 9, 1.05, 0.6, 0.1, -0.35][f]] = 0
    m[Y > by + 2.5] = 0
    return vote(m, w, h, FOG, 0.45, edge=None)


def tail(f):
    """蓝紫的水幕：上沿 = 扫过去的前沿，鳍条一根根往后斜拖"""
    w, h = CELLS["tail"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    ph = 1.7 * f
    top = 3.2 + 1.6 * np.sin(X * 0.13 + ph) + 1.1 * np.sin(X * 0.33 + ph * 2)
    s = X + (Y - top) * 0.7   # 鳍条往后斜
    fin = np.abs(((s + 2.4 * np.sin(s * 0.09 + ph)) / 6.2) % 1.0 - 0.5) * 2   # 0 = 鳍条，1 = 两条之间的膜
    L = 15 + 5 * np.sin(s * 0.17 + 1 + ph) + 3 * np.sin(s * 0.45 + ph)
    L = L * (1 - 0.42 * fin ** 1.5)
    d = Y - top
    on = (d > 0) & (d < L)
    u = d / np.maximum(L, 0.1)
    m[on] = np.where(fin[on] < 0.3, 9, np.where(u[on] < 0.4, 10, np.where(u[on] < 0.75, 11, 12)))
    m[on & (d < 3.2)] = 8
    m[on & (d < 1.7)] = 1
    m[on & (fin < 0.16) & (u < 0.7)] = 8
    return vote(m, w, h, PAL, 0.42, edge=(14, 16, 48))


def lance(i):
    """他手里那支枪：原作贴图转平、按身体帧条同一个比例缩小；第二格裹着一层霜（掷出去的）"""
    import sys as _s
    w, h = CELLS["lance"][2:4]
    from spine_px_enemy import COMMON, ENEMIES
    raw = os.path.join(COMMON, "build", "prts_ref", "_raw", "sea_knight", "enemy_2038_sydonq.png")
    if not os.path.exists(raw):
        if not os.path.exists(OUT):
            _s.exit("没有原作贴图，也没有现成的 canon.png，银枪画不出来")
        x, y = CELLS["lance"][:2]
        return np.asarray(Image.open(OUT).convert("RGBA").crop((x + i * w, y, x + (i + 1) * w, y + h)))
    im = Image.open(raw).convert("RGBA").crop((223, 903, 223 + 361, 903 + 120)).rotate(180)
    a = np.asarray(im).astype(float)
    H, W = a.shape[:2]
    yy, xx = np.mgrid[0:H, 0:W]
    x0, y0, x1, y1 = 4.0, 8.0, 357.0, 117.0
    L = math.hypot(x1 - x0, y1 - y0)
    dx, dy = (x1 - x0) / L, (y1 - y0) / L
    u, v = (xx - x0) * dx + (yy - y0) * dy, -(xx - x0) * dy + (yy - y0) * dx
    lim = np.where(u < 90, 15, np.where(u < 200, 27, np.where(u < 265, 16, 9)))   # 只留枪，旁边拼着的别的零件不要
    keep = (np.abs(v) < lim) & (a[..., 3] > 100)
    lum = a[..., :3] @ np.array([0.3, 0.59, 0.11]) / 255
    SILVER = [(250, 253, 255), (206, 216, 236), (140, 152, 178), (72, 80, 100), (38, 42, 56)]
    out = np.zeros((h, w, 4), np.uint8)
    k = 1.0 / ENEMIES["donq"]["scale"]   # 跟他身上那支一样长，枪尖靠右
    out_l = w - 2.5 - L / k
    for py in range(h):
        for px in range(w):
            us, vs = (px - out_l) * k, (py - h / 2 + 0.5) * k * 0.86   # 略略加粗：原图缩到这么小，枪身只剩一两格
            c = keep & (np.abs(u - us - k / 2) < k * 0.62) & (np.abs(v - vs) < k * 0.62)
            tot = ((np.abs(u - us - k / 2) < k * 0.62) & (np.abs(v - vs) < k * 0.62)).sum()
            if tot and c.sum() >= tot * 0.3:
                q = np.quantile(lum[c], 0.72)
                out[py, px] = SILVER[0 if q > 0.8 else (1 if q > 0.55 else (2 if q > 0.34 else (3 if q > 0.17 else 4)))] + (255,)
    cy = h // 2
    for px in range(int(w * 0.68), w - 2):   # 枪尖一直连到头
        rows = np.nonzero(out[:, px, 3])[0]
        c0 = int(round(rows.mean())) if len(rows) else cy
        out[c0, px] = SILVER[0] + (255,)
        if px < w - 12 and out[min(h - 1, c0 + 1), px, 3] == 0:
            out[c0 + 1, px] = SILVER[2] + (255,)
    if i == 1:   # 裹着霜：枪身外面不齐的一层冰壳，尖上最厚
        on = out[..., 3] > 0
        for px in range(16, w - 3):
            rows = np.nonzero(on[:, px])[0]
            if not len(rows):
                continue
            for s, r in ((-1, rows.min()), (1, rows.max())):
                n = int(1.35 + 0.9 * math.sin(px * 0.42 + s) + 0.6 * math.sin(px * 0.93 + s * 2)) if px > 26 else 0
                for z in range(1, n + 1):
                    if 0 < r + s * z < h - 1:
                        out[r + s * z, px] = SEA[0 if s < 0 else 1] + (255,)
    on = out[..., 3] > 0
    ink = np.zeros_like(on)
    ink[1:] |= on[:-1]; ink[:-1] |= on[1:]; ink[:, 1:] |= on[:, :-1]; ink[:, :-1] |= on[:, 1:]
    out[ink & ~on] = INK + (255,)
    return out


MAKE = {"crest": crest, "wave": wave, "stone": stone, "spike": spike, "lance": lance, "chip": chip, "frost": frost, "flame": flame, "swell": swell, "spray": spray, "tail": tail, "mist": mist}


def check_gd():
    if not os.path.exists(GD):
        return
    s = open(GD, encoding="utf-8").read()
    blk = s[s.index("const CELLS"):]
    blk = blk[:blk.index("\n}")]
    got = {k: [int(x) for x in v.split(",")] for k, v in re.findall(r'"(\w+)":\s*\[([\d, ]+)\]', blk)}
    if got != CELLS:
        sys.exit("knight_canon.gd 的 CELLS 对不上：%s" % {k: (got.get(k), CELLS.get(k)) for k in set(got) | set(CELLS) if got.get(k) != CELLS.get(k)})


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
        zoom(n, ZOOM)
        for i in range(c):
            assert x + (i + 1) * w <= SIZE[0] and y + h <= SIZE[1], n
            assert not sheet[y:y + h, x + i * w:x + (i + 1) * w].any(), n + " 压到别的格子"
            sheet[y:y + h, x + i * w:x + (i + 1) * w] = MAKE[n](i)
    im = Image.fromarray(sheet, "RGBA")
    if a.preview:
        bg = Image.new("RGBA", im.size, (64, 92, 104, 255))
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
