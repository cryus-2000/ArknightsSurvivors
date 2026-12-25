#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""接潮三只（主教、蔑死体、斥亡体）照原作改用的小件（docs/448 §24），烘成一张图 game/themes/deep_sea/fx/tide/canon.png。

1 纹素 = 2 世界像素，硬边。原作依据（PRTS、docs/452d）：主教墨绿长袍、手里一根顶端开白珊瑚的法杖，和同伴共用一个意志；
蔑死体、斥亡体是两只螳螂虾：一对弯钩前肢、一把大尾扇，一只黑身黄边、一只黑蓝身蓝边钩爪里头发红，打人附带侵蚀。所以全场只有四样料：
  墨绿的潮水  crest / swell / spray / foam 形状和骑士、伊莎玛拉同一套画法；gush 地里涌起来的水柱，里头卷着珊瑚；stream 连着两具身体的那股水（横着能接上）；mote 光点
  白珊瑚      coral 从地里、水里长出来的一丛；sprig 崩断的碎枝
  钩爪        claw / clawb 双爪扫过的弯痕（黄 / 蓝红）；jab / jabb 前肢弹出去的那一下；scar / scarb 爪子划过留在地上的蚀痕；shell 崩下来的碎甲
  空泡        bub 螳螂虾砸下去激起来的水泡（小 → 大 → 破）
每件的位置写在 CELLS 里，跑完核对 tide_canon.gd 的 CELLS，对不上就报错。
用法（仓库根目录）：py -3.12 tools/tide_props_gen.py [--preview 图片路径 [--only 名字,…] [--k 3]]
"""
import argparse, math, os, re, sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ishar_props_gen as IS  # noqa: E402
import izumik_props_gen as IZ  # noqa: E402
import knight_props_gen as KN  # noqa: E402
from sami_twin_props_gen import curve, grid, vote  # noqa: E402
from props_zoom import zoom, zoom_grid  # noqa: E402

grid = zoom_grid(grid)
ZOOM = {"spray": (0.82, 29, 49), "gush": (0.78, 32, 78), "coral": (0.94, 19, 40)}      # 尺子见 docs/spec/boss.md §9.1

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "themes", "deep_sea", "fx", "tide", "canon.png")
GD = os.path.join(ROOT, "game", "themes", "deep_sea", "mech", "tide_canon.gd")
INK = (3, 17, 21)
TIDE = [(236, 252, 240), (172, 226, 204), (88, 182, 158), (36, 132, 118), (16, 88, 84), (8, 56, 58), (4, 32, 36)]       # 1–7
CORAL = [(255, 252, 240), (244, 232, 206), (214, 192, 156), (160, 134, 104), (96, 78, 68)]                              # 8–12
P = TIDE + CORAL
YEL = [(255, 250, 178), (250, 222, 34), (206, 158, 12), (122, 84, 18)]                                                 # 1–4
PUR = [(206, 172, 230), (138, 80, 168), (82, 40, 112), (42, 20, 62), (18, 10, 32)]                                      # 5–9
BLU = [(214, 232, 255), (118, 166, 252), (58, 100, 214), (32, 52, 136)]
RED = [(255, 132, 128), (210, 38, 60), (112, 18, 44), (30, 26, 62), (12, 12, 30)]
A = YEL + PUR
B = BLU + RED
INK_A, INK_B = (12, 6, 20), (6, 8, 22)

CELLS = {
    "crest": [0, 0, 160, 32, 4],
    "swell": [0, 32, 60, 30, 4],
    "foam": [240, 32, 34, 18, 5],
    "mote": [410, 32, 9, 9, 4],
    "bub": [446, 32, 14, 14, 5],
    "shell": [516, 32, 12, 11, 3],
    "shellb": [552, 32, 12, 11, 3],
    "sprig": [410, 48, 13, 13, 6],
    "spray": [0, 62, 58, 54, 4],
    "gush": [232, 62, 64, 84, 4],
    "coral": [488, 62, 38, 46, 4],
    "stream": [0, 146, 160, 20, 3],
    "scar": [480, 146, 160, 20, 1],
    "scarb": [480, 166, 160, 20, 1],
    "claw": [0, 166, 160, 34, 3],
    "clawb": [0, 200, 160, 34, 3],
    "jab": [0, 234, 120, 28, 3],
    "jabb": [0, 262, 120, 28, 3],
}
SIZE = (640, 290)


def water(fn, i):
    """借现成那套水的画法，换成墨绿"""
    old = KN.PAL, KN.INK, IS.TEAL, IS.INK
    KN.PAL, KN.INK, IS.TEAL, IS.INK = TIDE + KN.PAL[7:], INK, TIDE, INK
    try:
        return KN.crest(i) if fn == "crest" else getattr(IS, fn)(i, False)
    finally:
        KN.PAL, KN.INK, IS.TEAL, IS.INK = old


def mote(i):
    old = IS.STAR
    IS.STAR = [(240, 255, 246), (214, 255, 236) if i % 2 else (170, 240, 214), (150, 236, 208), (70, 178, 156), (150, 236, 208), (40, 128, 116)]
    try:
        return IS.mote(i)
    finally:
        IS.STAR = old


# ---------------------------------------------------------------- 白珊瑚
def twig(X, Y, m, p, a, L, r, dep, rng, gold=True):
    """一截珊瑚：走一段分两叉，越往上越细；头上是一粒圆的，根上发暗"""
    e = (p[0] + math.cos(a) * L, p[1] + math.sin(a) * L)
    c, t, sd = curve(X, Y, [p, ((p[0] + e[0]) / 2 + math.sin(a) * L * .16, (p[1] + e[1]) / 2 - math.cos(a) * L * .16), e], r, r * 0.72)
    z = sd / (r * 0.86)
    n = np.where(z < -0.25, 8, np.where(z < 0.28, 9, np.where(z < 0.7, 10, 11)))
    if gold:
        n = np.where((t < 0.35), np.minimum(n + 1, 12), n)
    m[c] = n[c]
    if dep > 0:
        k = 3 if dep == 2 and rng.random() < 0.5 else 2
        for q in range(k):
            s = (q / (k - 1) * 2 - 1)
            twig(X, Y, m, e, a + s * rng.uniform(0.4, 0.85) + rng.uniform(-.12, .12), L * rng.uniform(0.48, 0.86), r * 0.74, dep - 1, rng, False)
    else:
        q = np.hypot(X - e[0], Y - e[1]) < r * 0.98
        m[q] = np.where((X - e[0]) + (Y - e[1]) < r * 0.3, 8, 9)[q]


TWIGS = [   # (朝哪, 第一截多长, 根在哪, 多粗, 分几次叉)，后面的先画
    [(-2.35, 9.0, -4, 2.4, 1), (-0.72, 9.5, 5, 2.5, 1), (-1.68, 14.5, 0, 3.2, 2)],
    [(-2.55, 7.0, -5, 2.2, 1), (-1.28, 13.0, 1, 3.0, 2)],
    [(-0.6, 8.0, 5, 2.2, 1), (-1.95, 11.5, -1, 2.8, 2)],
    [(-1.2, 7.0, 2, 2.3, 1), (-2.1, 5.5, -3, 2.0, 1)],
]


def coral(i):
    w, h = CELLS["coral"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    rng = np.random.default_rng([1204, 1211, 1227, 1233][i])
    for a, L, x0, r, dep in TWIGS[i]:
        twig(X, Y, m, (w / 2 + x0, h - 6.0), a, L, r, dep, rng)
    b = np.zeros(m.shape, int)
    KN.foam_base(b, X, Y, w / 2, h - 5.0, [12.0, 9.5, 9.5, 7.5][i], 1240 + i, 0.85)
    m[b > 0] = np.where(b[b > 0] == 1, 1, 3)
    m[(X < 1) | (X > w - 1) | (Y < 1) | (Y > h - 1)] = 0
    return vote(m, w, h, P, 0.42, edge=INK)


def sprig(i):
    """崩断的碎枝：一小截带一两个杈"""
    w, h = CELLS["sprig"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    rng = np.random.default_rng(1250 + i)
    a = [-0.5, -1.3, -2.4, 0.4, -0.9, 1.0][i]
    L, r, dep = [(4.2, 1.9, 1), (3.8, 1.7, 1), (4.4, 1.5, 1), (5.4, 1.4, 0), (3.6, 1.3, 1), (3.8, 1.2, 0)][i]
    twig(X, Y, m, (w / 2 - math.cos(a) * L * .8, h / 2 - math.sin(a) * L * .8), a, L, r, dep, rng, False)
    return vote(m, w, h, P, 0.38, edge=INK)


def gush(f):
    """潮汐柱：借泉眼那根水柱的形，换成墨绿，水里卷着几枝白珊瑚，跟着水往上长、顶上散开"""
    w, h = CELLS["gush"][2:4]
    old = IZ.CELLS["gush"], IZ.grid, IZ.vote
    got = {}

    def keep(m, *_a, **_k):
        got["m"] = m
        return None
    # 往上、往两边多留一圈，缩小以后顶上翻开的水花不会被切平
    W, H, dx, dy = w + 40, h + 40, 20.0, 40.0
    X, Y = grid(w, h)
    X, Y = X + dx, Y + dy
    IZ.CELLS["gush"], IZ.grid, IZ.vote = [0, 0, W, H, 4], (lambda *_: (X, Y)), keep
    try:
        IZ.gush(f)
    finally:
        IZ.CELLS["gush"], IZ.grid, IZ.vote = old
    m = got["m"].copy()
    rng = np.random.default_rng(1262)
    cx, by = W / 2, H - 6.0
    if f == 0:                                                                                 # 刚拱起来：圆头，不是一块方的
        m[(np.abs(X - cx) < 17) & (by - Y > 45 - 0.085 * (X - cx) ** 2 + 1.5 * np.sin(X * .9))] = 0
    if f < 3:
        up = [0.5, 1.0, 0.94][f]
        for q, (y0, a, L, r, s) in enumerate(((10, -2.2, 7.5, 2.0, -1), (24, -0.75, 8.0, 2.1, 1), (42, -2.05, 7.0, 1.9, -1), (56, -1.0, 7.5, 1.9, 1), (66, -1.9, 6.0, 1.6, -1))):
            if y0 * up + 8 > [44, 80, 74][f]:
                continue
            twig(X, Y, m, (cx + s * 4.0 + 1.4 * math.sin(y0 * .3), by - y0 * up), a, L, r, 1, rng, False)
        z = np.abs(X - cx - 5.0 * np.sin((by - Y) * 0.15 + f * 1.2)) < 1.0      # 一缕水从枝子前面绕过去
        m[z & (m > 0) & (np.sin((by - Y) * 0.15 + f * 1.2) > -0.2)] = 2
    return vote(m, w, h, P, 0.4, edge=INK)


def stream(f):
    """连着两具身体的那股水：几缕水拧着往前流，粗细不匀，里头漂着碎珊瑚。0 平时、1 涌起来、2 溅开。横着能接上"""
    w, h = CELLS["stream"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    k = math.tau / w
    c = h / 2
    half = [4.2, 6.6, 6.4][f] + 0.9 * np.sin(X * k * 4 + 1) + 0.8 * np.sin(X * k * 9 + f)
    y0 = c + 1.1 * np.sin(X * k * 3 + f)
    z = (Y - y0) / half
    on = np.abs(z) < 1
    if f == 2:
        on &= np.sin(X * k * 7 + z * 1.6) * 0.8 + np.sin(X * k * 3 + 1 - z) + 0.7 * np.sin(X * k * 12 + z * 3) > -0.45
    m[on] = np.where(np.abs(z) > 0.78, 6, np.where(z < 0.1, 4, 5))[on]
    for a, b, ph, r, n in ((3, .55, 0.0, .24, 3), (4, .5, 2.2, .2, 2), (5, .34, 4.0, .15, 2 if f else 3), (3, .7, 3.3, .12, 1 if f else 3)):   # 拧着的水缕，断断续续
        q = np.abs(z - b * np.sin(X * k * a + ph)) < r
        m[on & q & (np.sin(X * k * (a + 4) + ph * 2) > (-0.55 if n < 3 else -0.2))] = n
    if f:
        for x, s in ((9, -1), (33, 1), (52, -1), (77, 1), (98, 1), (121, -1), (146, 1)):                 # 沿边翻起来的沫
            r = 1.3 + (x % 5) * 0.32
            m[((X - x) / (r * 1.5)) ** 2 + ((Y - c - s * (half - 0.4)) / r) ** 2 < 1] = 1 if x % 2 else 2
    return vote(m, w, h, P, 0.4, edge=INK)


# ---------------------------------------------------------------- 钩爪
def claw(f, pal, ink):
    """双爪扫过的弯痕，横着接得上。上沿一道亮边 = 钩爪的刃口，往里黑芯，再往里顺着弧走的几缕；第二、三格从里头散开"""
    w, h = CELLS["claw"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    k = math.tau / w
    top = 3.0 + .7 * np.sin(X * k * 3) + .4 * np.sin(X * k * 8 + 1)
    t = (Y - top) / (h - 5)
    row = np.random.default_rng(1270).random(h * 4)
    lane = row[np.clip((Y * 0.8).astype(int), 0, h * 4 - 1)]
    x0 = (X / w + lane * 2.7) % 1.0
    lim = [.98, .74, .5][f] * (.58 + .42 * lane)
    on = (t > 0) & (t < lim) & ((t < [.42, .28, .16][f]) | (x0 < [.82, .58, .36][f] - .3 * t))
    edge = [.11, .09, .06][f]
    m[on] = np.where(t < edge * .5, 1, np.where(t < edge, 2, np.where(t < edge + .05, 3, np.where(t < .42, np.where(lane > .5, 8, 9), np.where(lane > .62, 6, np.where(lane > .3, 7, 8))))))[on]
    m[on & (np.abs(t - .24 - .05 * np.sin(X * k * 4)) < .03) & (np.sin(X * k * 6 + 1) > -.4)] = 6      # 黑芯里一线紫 / 红
    if f == 2:
        m[on & (np.sin(X * k * 10 + lane * 9) > .4)] = 0
    return vote(m, w, h, pal, 0.42, edge=ink if f < 2 else None)


def jab(f, pal, ink):
    """前肢弹出去的那一下：一根黑芯亮边的长钩，尖往下弯，根上拖着几缕"""
    w, h = CELLS["jab"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    c = h / 2 - 2.0
    x = X / w
    rng = np.random.default_rng(1281)
    for q in range([9, 7, 5][f]):                                                              # 拖在后头的几缕
        y0 = rng.uniform(-9, 10)
        a, b = rng.uniform(0, .28) + .1 * f, rng.uniform(.5, .82)
        u = np.clip((x - a) / (b - a), 0, 1)
        s = (x > a) & (x < b) & (np.abs(Y - c - y0 * (1 - .75 * u)) < (1.15 - .25 * f) * (1 - np.abs(u * 2 - 1) ** 3))
        m[s] = [6, 7, 2][q % 3] if q % 3 < 2 else (3 if f else 2)
    if f < 2:
        r = [5.2, 3.6][f]
        on, t, sd = curve(X, Y, [(w * .3, c + 2), (w * .62, c - 5.5), (w * .86, c - 3.0), (w - 5, c + 9.5)], r * .7, .5)
        ww = np.maximum(r * .7 * (1 - t) + .5, .6) * (0.55 + 1.5 * np.sin(np.clip(t, 0, 1) * math.pi) ** .8)
        on = (np.abs(sd) < ww) & (t > 0.01) & (t < 0.995)
        z = sd / ww
        m[on] = np.where(z < -.52, 1 if f == 0 else 2, np.where(z < -.2, 2, np.where(z < .3, 9, np.where(z < .62, 7, 6))))[on]
    return vote(m, w, h, pal, 0.4, edge=ink if f < 2 else None)


def scar(pal, ink):
    """爪子划过留在地上的蚀痕：一道往两边洇开的黑，里头发紫 / 发红，边上零星几点亮；横着能接上"""
    w, h = CELLS["scar"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    k = math.tau / w
    c = h / 2
    for y0, r, ph in ((-3.2, 2.3, 0.0), (2.9, 2.9, 2.0)):                                       # 两只爪子两道
        yy = c + y0 + 0.9 * np.sin(X * k * 3 + ph)
        half = r + 0.8 * np.sin(X * k * 7 + ph) + 0.6 * np.sin(X * k * 13 + 2 * ph)
        z = (Y - yy) / np.maximum(half, .4)
        on = np.abs(z) < 1
        m[on] = np.where(np.abs(z) > .62, 8, 9)[on]
        m[on & (np.abs(z + .1) < .26) & (np.sin(X * k * 6 + ph) > -.35)] = 7
        m[on & (np.abs(z + .1) < .13) & (np.sin(X * k * 6 + ph) > .35)] = 6
    rng = np.random.default_rng(1290)
    for q in range(17):                                                                        # 洇出去的滴
        x, y, r = rng.uniform(0, w), c + rng.choice([-1, 1]) * rng.uniform(5.0, 8.6), rng.uniform(.7, 1.9)
        for o in (-w, 0, w):
            m[((X - x - o) / (r * 1.4)) ** 2 + ((Y - y) / r) ** 2 < 1] = 8 if q % 3 else 7
    return vote(m, w, h, pal, 0.42, edge=ink)


def shell(i):
    """崩下来的碎甲：弯弯的一片，一条边是亮的。前三片黄，后三片蓝"""
    w, h = CELLS["shell"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    a = [0.3, 1.2, 2.3, 0.8, 2.6, 1.7][i]
    u = (X - w / 2) * math.cos(a) + (Y - h / 2) * math.sin(a)
    v = -(X - w / 2) * math.sin(a) + (Y - h / 2) * math.cos(a) + 0.09 * u * u - 0.6
    L, H = [(4.6, 2.4), (3.8, 2.8), (3.0, 1.9), (4.4, 2.2), (3.6, 2.6), (2.8, 2.0)][i]
    on = (np.abs(u) < L) & (np.abs(v) < H * (1 - (np.abs(u) / L) ** 2.4))
    m[on] = np.where(v < -H * .35, 1, np.where(v < -H * .05, 2, np.where(v < H * .45, 8, 9)))[on]
    return vote(m, w, h, A if i < 3 else B, 0.4, edge=INK_A if i < 3 else INK_B)


# ---------------------------------------------------------------- 空泡
def bub(i):
    """砸出来的水泡：只有一圈边和一点高光，里头是空的。小、中、大，再破成几截"""
    w, h = CELLS["bub"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    R = [2.2, 3.6, 5.2, 5.6, 6.0][i]
    x, y = X - w / 2, Y - h / 2
    d = np.hypot(x, y / 0.94)
    an = np.arctan2(y, x)
    ring = np.abs(d - R + .5) < [.95, .85, .8, .75, .6][i]
    if i >= 3:
        ring &= np.sin(an * (5 if i == 3 else 7) + 0.8) > (-.2 if i == 3 else .35)
    m[ring] = np.where((x + y < -R * .2) | (i == 3), 1, np.where(x + y < R * .6, 2, 3))[ring]
    if i < 3:
        m[np.hypot(x + R * .36, y + R * .38) < R * .2 + .25] = 1
    return vote(m, w, h, TIDE, 0.4, edge=None)


MAKE = {
    "crest": lambda i: water("crest", i), "swell": lambda i: water("swell", i), "spray": lambda i: water("spray", i), "foam": lambda i: water("foam", i),
    "mote": mote, "bub": bub, "shell": shell, "shellb": lambda i: shell(i + 3), "sprig": sprig, "gush": gush, "coral": coral, "stream": stream,
    "claw": lambda i: claw(i, A, INK_A), "clawb": lambda i: claw(i, B, INK_B), "jab": lambda i: jab(i, A, INK_A), "jabb": lambda i: jab(i, B, INK_B),
    "scar": lambda i: scar(A, INK_A), "scarb": lambda i: scar(B, INK_B),
}


def check_gd():
    if not os.path.exists(GD):
        return
    s = open(GD, encoding="utf-8").read()
    blk = s[s.index("const CELLS"):]
    blk = blk[:blk.index("\n}")]
    got = {k: [int(x) for x in v.split(",")] for k, v in re.findall(r'"(\w+)":\s*\[([\d, ]+)\]', blk)}
    if got != CELLS:
        sys.exit("tide_canon.gd 的 CELLS 对不上：%s" % {k: (got.get(k), CELLS.get(k)) for k in set(got) | set(CELLS) if got.get(k) != CELLS.get(k)})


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
