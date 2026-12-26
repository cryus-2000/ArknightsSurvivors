#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""推进之王锤击「清透版」帧条（docs/457 §9，用户 12-26 点头）：盖掉 tools/pxplane_bake.py --op siege 出的同名件，别的件不动。

样子：一锤下来，锤头划过一道金弧；落点一团不规则的白金亮光，砸出一个小坑，蹦起几颗碎石，两边扬一点薄尘，很快散掉。
  - 普攻 arc_r* / imp_atk_*：小坑 + 碎石 + 薄尘。精一多两颗碎石和几滴通红的铁水，精二铁水和亮边换白金。没有圈，没有裂光。
  - 号令一锤 arc_s1_* / imp_s1_*：坑大一圈，外加一圈断开的金浪往外推（冲锋号令的标志，只这一圈）。
  - 碎颅击 arc_s3 / s3_up / s3_gd / s3_pit_gd：一道金白裂光往前劈开，长 90 美术像素 = 「破阵」的伤害长度；裂光只给这一招。
  - 破阵（普攻带的那条）fis_l90_gd：暗的细裂纹，不发亮；岩刺照旧。
  - 跃空锤 slam_r55_* / rift_r70_* / trail_*：落地砸坑，坑口往外裂几道长短不一的暗缝（用户 11-05「S2 的裂地感不要去掉」），一整圈薄尘滚到伤害边；
    裂地多一股往上喷的土。没有线圈、珠子和光锥。空中那一抡和普攻锤弧同一种画法。
  - 锤击冲击波 wave_*：一排被推起来的尘和碎石，越推越散。震地 / 狮吼 quake_*：一圈往外滚的薄尘，不画线圈。
包体：同一套能共用的就共用（精零、精一共用 _e1），总量不超过原来（tools/fx_budget.py）。
透明度按亮度分六档：越暗越透，地面和人看得见，只有亮边和裂光是实的。
用料：tools/fx_src/siege_hammer_parts.png（碎坑、碎石、尘团，Gemini 出图后压成小件）；锤弧、裂光、亮光是算出来的。

用法（仓库根目录）：python tools/pxplane_bake_siege.py [--only 键前缀,键前缀]，之后 Godot --import 一次。
注意：pxplane_bake.py --op siege 全量重烘会盖回旧样子，跑完要再跑本脚本。
"""
import argparse, json, math, os

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART = os.path.join(ROOT, "game", "art", "fx", "pxp")
META = os.path.join(ROOT, "game", "data", "pxp_siege.json")
SRC = os.path.join(ROOT, "tools", "fx_src", "siege_hammer_parts")
SY = 0.72
EMIT_MAX = 48
# 0–5 石和尘（暗 → 亮），6–11 本人金（暗 → 白），就是原来帧条那套橙金。
# 游戏里会把颜色提亮一档、往黄偏：e08e26 上屏是金，ffbf3c 是浅金；拿浅金当主色上屏会变柠檬黄。
PAL = np.array([[int(h[i:i + 2], 16) for i in (0, 2, 4)] for h in
                ("1a1613", "2a2420", "4a4038", "6e6254", "9a8a72", "c4b498", "3a1c0a", "6b3812", "a85e1a", "e08e26", "ffbf3c", "fff1b8")], float)
CLEAR = (np.array([30, 62, 100, 150, 205]), np.array([0.0, 0.16, 0.34, 0.52, 0.76, 0.96]))
DIRS = [-90, -45, 0, 45, 90]
DIRS9 = [-90, -67, -45, -22, 0, 22, 45, 67, 90]


def clear(rgb):
    return CLEAR[1][np.digitize(rgb @ np.array([0.30, 0.55, 0.15]), CLEAR[0])]


def load_parts():
    a = np.array(Image.open(SRC + ".png").convert("RGBA")).astype(float)
    P = {}
    for k, (x, y, w, h) in json.load(open(SRC + ".json", encoding="utf-8")).items():
        s = a[y:y + h, x:x + w].copy()
        s[..., 3] = np.where(s[..., 3] > 0, clear(s[..., :3]), 0.0)
        P[k] = s
    return P


PARTS = load_parts()


class Fr:
    """一帧画布；原点在 (ox, oy)，坐标都是美术像素"""

    def __init__(self, w, h, ox, oy):
        self.c = np.zeros((h, w, 3))
        self.a = np.zeros((h, w))
        self.ox, self.oy = ox, oy

    def px(self, x, y, lv, al):
        x, y, lv, al = [np.ravel(q) for q in np.broadcast_arrays(np.atleast_1d(x), y, lv, al)]
        x, y, lv = np.round(x + self.ox).astype(int), np.round(y + self.oy).astype(int), lv.astype(int)
        k = (x >= 0) & (y >= 0) & (x < self.a.shape[1]) & (y < self.a.shape[0]) & (al > 0.03)
        o = np.argsort(al[k], kind="stable")
        x, y, lv, al = x[k][o], y[k][o], lv[k][o], al[k][o]
        keep = al >= self.a[y, x]
        self.c[y[keep], x[keep]] = PAL[lv[keep]]
        self.a[y[keep], x[keep]] = al[keep]

    def put(self, s, x, y, k=1.0):
        """小件底边中点落在 (x, y)"""
        h, w = s.shape[:2]
        x0, y0 = int(round(x + self.ox - w / 2.0)), int(round(y + self.oy - h))
        for j in range(h):
            for i in range(w):
                al = min(1.0, s[j, i, 3] * k)
                X, Y = x0 + i, y0 + j
                if al > 0.03 and 0 <= X < self.a.shape[1] and 0 <= Y < self.a.shape[0]:
                    b = self.a[Y, X]
                    n = al + b * (1 - al)
                    self.c[Y, X] = (s[j, i, :3] * al + self.c[Y, X] * b * (1 - al)) / n
                    self.a[Y, X] = n


def gate(s, k, seed):
    """散：先从边上和薄的地方掉，一小块一小块没，剩下的也跟着变淡"""
    s = s.copy()
    h, w = s.shape[:2]
    r = np.random.RandomState(abs(seed) + 1)
    n = np.repeat(np.repeat(r.rand(h // 2 + 1, w // 2 + 1), 2, 0), 2, 1)[:h, :w] * 0.75 + 0.25 * r.rand(h, w)
    s[..., 3] = np.where(n < k, s[..., 3] * (0.55 + 0.45 * min(1.0, k)), 0)
    return s


def dark(s, k):
    s = s.copy()
    s[..., :3] *= k
    return s


def rim(s, lv):
    """迎光的左上边受一线金光"""
    s = s.copy()
    a = s[..., 3] > 0
    up = a.copy()
    up[1:, 1:] &= ~a[:-1, :-1]
    s[up, :3] = PAL[lv]
    s[up, 3] = 0.85
    return s


def flash(f, x, y, rx, seed, lv=(9, 10, 11), k=1.0):
    """砸中那一下：不规则的一团白金，不画放射线"""
    e = np.random.RandomState(seed).rand(12) ** 1.5
    e[-1] = e[0]
    H, W = f.a.shape
    yy, xx = np.mgrid[0:H, 0:W]
    dx, dy = xx - f.ox - x, (yy - f.oy - y) / 0.6
    th, rr = np.arctan2(dy, dx), np.hypot(dx, dy)
    r = 0.55 + 0.75 * np.interp(th, np.linspace(-np.pi, np.pi, 12), e)
    for q, c, a in ((1.0, lv[0], 0.62), (0.72, lv[1], 0.86), (0.42, lv[2], 1.0)):
        m = rr < rx * q * r
        f.c[m] = PAL[c]
        f.a[m] = np.maximum(f.a[m], a * k)


# ---------------------------------------------------------------- 锤弧（挂在人身上，原点 = 脚底）

def arc(d, reach, tier, heavy=False, patch=False):
    """锤头在竖直面里从身后上方抡到身前落点；头亮尾淡，贴着弧有几道顺势的亮丝"""
    dx, dy = math.cos(math.radians(d)), math.sin(math.radians(d))
    rho = reach * 0.7 / 0.94
    big = heavy or patch
    wid = 0.46 if big else 0.36
    seq = [(128, -20), (104, -20), (62, -20), (22, -20)] if not big else [(160, -20), (132, -20), (88, -20), (46, -20), (16, -20)]
    rs = np.random.RandomState(107 + int(reach) + d)
    n1 = rs.rand(64)
    F = []
    for i, (a0, a1) in enumerate(seq):
        f = Fr(150, 130, 75, 100)
        u, v = np.meshgrid(np.linspace(0, 1, 420), np.linspace(0, 1, 46))
        ph = np.radians(a0 + (a1 - a0) * u)
        ph -= np.radians(9.0) * (1 - (2 * v - 1) ** 2) * u ** 8 * -1.0      # 锤头那一端是圆的，不是一刀切平
        s = 1.05 - wid * (0.15 + 0.85 * v) * (u ** 0.8 * (1 - 0.35 * u ** 6)) * v ** 0.15
        X = s * rho * np.cos(ph)
        Z = 15 + s * rho * 0.88 * np.sin(ph)
        L = 0.42 * s * rho * np.sin(ph)
        x = X * dx - L * dy
        y = (X * dy + L * dx * 0.4) * SY - Z
        lane = np.interp(v * 9 + u * 0.8, np.arange(12), n1[:12])
        B = 0.95 * u ** 1.1 + 0.42 * (1 - v) ** 1.6 + 0.34 * (lane - 0.5) - 0.10
        if tier >= 2 or heavy:                         # 精二：整道更白
            B = B + 0.10
        lv = np.select([B > 1.18, B > 0.98, B > 0.58, B > 0.30], [11, 10, 9, 8], 7)
        al = np.clip(0.10 + 0.86 * B, 0.0, 1.0)
        al = np.where((lane < 0.34) & (u < 0.8), al * 0.4, al)
        z = v < 0.10                                   # 外缘一线亮边，往尾巴越来越细
        lv = np.where(z & (u > 0.25), np.where(u > 0.5, 11, 10), lv)
        al = np.where(z, np.clip(0.15 + 0.95 * u, 0, 1), al)
        k = [1.0, 0.92, 0.7, 0.5, 0.36][i]
        if i >= 1:                                     # 收：从尾巴先散
            hs = rs.rand(64, 64)
            keep = hs[(y + 90).astype(int) % 64, (x + 90).astype(int) % 64] < 1.15 - 0.24 * i + 0.35 * (u - 0.5)
            al = np.where(keep, al, 0)
        f.px(x, y, lv, al * k)
        F.append(f)
    return F


# ---------------------------------------------------------------- 落点

ROCKS = ["rock%d" % i for i in (0, 2, 3, 4, 5, 6, 7, 2)]


def pebbles(f, i, L, seed):
    """碎石：顶起、落回、弹一下，最后一格一格没"""
    for n, (rk, vx, vy, ox) in enumerate(L):
        t = i * 2.0
        T = -2 * vy / 0.62
        if t < T:
            z, gx = -(vy * t + 0.31 * t * t), ox + vx * t
        else:
            t2, v2 = t - T, vy * 0.36
            T2 = -2 * v2 / 0.62
            z = -(v2 * t2 + 0.31 * t2 * t2) if t2 < T2 else 0.0
            gx = ox + vx * T + vx * 0.5 * min(t2, T2)
        s = PARTS[rk]
        if z > 1:
            s = np.rot90(s, (i + n) % 4)
        if i <= 1:
            s = rim(s, 9)
        if i >= 8:
            s = gate(s, 0.8 - 0.3 * (i - 8), seed + n + i)
        f.put(s, gx, 2 + ox * 0.35 + (n % 3) * 2 - max(0.0, z), 1.25)


def rock_set(n, seed, sp):
    rs = np.random.RandomState(seed)
    out = []
    for i in range(n):
        a = -math.pi * (0.12 + 0.76 * (i + rs.rand() * 0.8) / n)
        v = rs.uniform(0.6, 1.0) * sp
        out.append((ROCKS[(i * 3 + 1) % 8], v * math.cos(a) * 1.2, -rs.uniform(1.9, 3.4) * (0.7 + sp * 0.18), rs.uniform(-4, 4)))
    return out


def noise(H, W, cell, seed):
    r = np.random.RandomState(abs(seed) + 1).rand(H // cell + 2, W // cell + 2)
    y, x = np.mgrid[0:H, 0:W] / float(cell)
    i, j = y.astype(int), x.astype(int)
    u, v = y - i, x - j
    u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
    return (r[i, j] * (1 - v) + r[i, j + 1] * v) * (1 - u) + (r[i + 1, j] * (1 - v) + r[i + 1, j + 1] * v) * u


def dust(f, blobs, al, thin, seed, lit=None):
    """一片连着的薄尘：几团叠成一个起伏的面，上左受光；thin 越大破得越开（0 → 1）。lit = [(x, y) 朝前的方向, 色号]，前沿一线金光"""
    H, W = f.a.shape
    yy, xx = np.mgrid[0:H, 0:W]
    F = np.zeros((H, W))
    for x, y, r in blobs:
        F += np.exp(-(((xx - f.ox - x) / r) ** 2 + ((yy - f.oy - y) / (r * 0.8)) ** 2) * 1.5)
    n = noise(H, W, 5, seed) * 0.40 + noise(H, W, 3, seed + 50) * 0.35 + noise(H, W, 2, seed + 90) * 0.25
    n = np.clip((n - 0.5) * 1.9 + 0.5, 0, 1)
    q = np.minimum(F, 1.3) * (0.35 + 1.1 * n) - thin * (0.25 + 1.15 * n[::-1, ::-1])
    m = q > 0.24
    G = np.minimum(F, 1.4) * 0.8 + 1.3 * n
    L = np.roll(G, (-1, -1), (0, 1)) - np.roll(G, (1, 1), (0, 1))
    core, up = q > 0.46, L > 0.16
    lv = np.where(up | (q > 0.9), 5, 4)
    a = np.where(core, np.where(up, 0.62, np.where(L < -0.2, 0.26, 0.38)), 0.16) * al * (1 - 0.3 * thin)
    if lit:
        (dx, dy), g = lit
        e = core & ~np.roll(core, (-int(round(dy)), -int(round(dx))), (0, 1)) & (n > 0.40)
        lv, a = np.where(e, g, lv), np.where(e, 0.8, a)
    n1 = a[m] + f.a[m] * (1 - a[m])
    f.c[m] = (PAL[lv[m]] * a[m][:, None] + f.c[m] * (f.a[m] * (1 - a[m]))[:, None]) / n1[:, None]
    f.a[m] = n1


def side_dust(f, i, wx, big, seed):
    if i > 7:
        return
    rs = np.random.RandomState(seed)
    k = 1 - (1 - min(1.0, (i + 1) / 6.0)) ** 1.8
    B = []
    for sd in (-1, 1):
        for q in range(4 if big else 3):
            r = rs.uniform(3.4, 5.6) * (1.25 if big else 1.0) * (0.7 + 0.45 * k)
            B.append((sd * (wx * 0.7 + (rs.uniform(3, 11) + 2.4 * q) * k), 3 - rs.uniform(0, 7) * k - r * 0.4 + 2 * (sd < 0), r))
    dust(f, B, 1.0, max(0.0, (i - 2) / 5.5), seed, [(0, -1), 9] if i <= 1 else None)


def embers(f, i, tier, seed, n):
    """铁水点：精一金橙，精二白金；落地冷下去"""
    rs = np.random.RandomState(seed)
    for _ in range(n):
        a, v, vy = rs.uniform(0, 2 * math.pi), rs.uniform(1.0, 2.5), rs.uniform(1.6, 3.4)
        t = i * 1.6
        z = vy * t - 0.34 * t * t
        if i > 7 or z < -1:
            continue
        lv = (11 if i < 3 else 10 if i < 5 else 9) if tier >= 2 else (10 if i < 2 else 9 if i < 4 else 8)
        x, y = v * t * math.cos(a), v * t * math.sin(a) * SY - max(0, z)
        f.px(np.array([x]), np.array([y]), lv, 0.95)
        if i < 5:
            f.px(np.array([x - math.cos(a)]), np.array([y + 1]), max(7, lv - 1), 0.55)


def imp_up(kind, tier):
    s1, s3 = kind == "s1", kind == "s3"
    F = []
    rx = 17 if s3 else 14 if s1 else 10 + tier
    peb = rock_set({"atk": 3 + tier, "s1": 5 + tier, "s3": 9}[kind], {"atk": 5, "s1": 9, "s3": 3}[kind] + tier, {"atk": 1.5, "s1": 2.0, "s3": 2.6}[kind])
    for i in range(11 if (s1 or s3) else 10):
        f = Fr(170, 130, 85, 85)
        side_dust(f, i, 13 if s3 else 10 if s1 else 7, s1 or s3, 40 + tier)
        pebbles(f, i, peb, 60)
        if tier >= 1 or s3:
            embers(f, i, 2 if s3 else tier, 21 + tier, 8 if s3 else 3 + 2 * tier)
        if i == 0:
            flash(f, 0, -2, rx, 4)
        elif i == 1:
            flash(f, 0, -2, rx * 0.72, 5, (8, 9, 10) if tier < 2 and not s3 else (9, 10, 11), 0.9)
        elif i == 2:
            flash(f, 0, -1, rx * 0.4, 6, (8, 8, 9), 0.7)
        if s1 and 0 < i < 7:        # 号令：一圈断开的金浪往外推
            th = np.linspace(0, 2 * math.pi, 900)
            R = 12 + 34 * (1 - (1 - i / 6.0) ** 1.8)
            br = np.sin(th * 3 + 0.7) + 0.6 * np.sin(th * 5 + 2.1) > -0.35 + 0.18 * i
            for w, lv, al in ((0, 10 if i < 3 else 9, 0.9), (-1, 9 if i < 3 else 8, 0.6), (-2, 8, 0.3)):
                f.px(((R + w) * np.cos(th))[br], ((R + w) * SY * np.sin(th))[br], lv, al * (1.0 - 0.13 * i))
        F.append(f)
    return F


def crater(f, i, size, x=0.0, y=0.0, n=11):
    s = PARTS["crater%d_%s" % (size, "h" if i < 4 else "w")]
    if i >= 7:
        s = dark(s, 0.72)
    if i >= n - 4:
        s = gate(s, (n - i) / 5.0, 3 + i)
    if i == 0:
        s = s[::2, ::2]
    f.put(s, x, y + s.shape[0] * 0.5, 1.0)


def imp_gd(kind, tier):
    F = []
    for i in range(11):
        f = Fr(80, 60, 40, 30)
        crater(f, i, 21 if kind == "s1" else 15)
        F.append(f)
    return F


def crack_path(seed=31, lo=0.06, hi=0.13, turn=0.8):
    rs = np.random.RandomState(seed)
    u, v, sg = [0.0], [0.0], 1.0
    while u[-1] < 1.0:
        u.append(u[-1] + rs.uniform(lo, hi))
        v.append(sg * rs.uniform(0.8, 3.2) * (0.55 + 0.6 * u[-1]))
        sg = -sg if rs.rand() < turn else sg
    br = [(0.16, 40, 13), (0.30, -34, 17), (0.46, 30, 15), (0.60, -42, 11), (0.74, 27, 12)]      # 岔口位置、岔开几度、多长
    return np.array(u), np.array(v), br


CRACK = crack_path()


def crack(f, d, i, heat, lim, x0=3.0, seed=5, keep=1.0, L=90.0, w=3.4, path=None):
    """往前劈的一道裂口：根粗尖细、带几条短岔。贴地：先按方向转，再按地面压扁。heat 3 白金 → 0 冷下去"""
    H, W = f.a.shape
    CU, CV, CB = path or CRACK
    Y, X = np.mgrid[0:H, 0:W]
    gx, gy = X - f.ox, (Y - f.oy) / SY
    c, s = math.cos(math.radians(d)), math.sin(math.radians(d))
    u, v = (gx * c + gy * s - x0) / L, -gx * s + gy * c
    lo = 0.5 * (abs(s) + abs(c) / SY) + 0.05                   # 最细也要占满一格，线不断
    hw = np.maximum(w * np.clip(1 - u, 0, 1) ** 0.75 * (0.8 + 0.2 * np.sin(u * 47)) * np.clip(u * 14 + 0.25, 0, 1), lo)
    e = np.abs(v - np.interp(u, CU, CV)) / hw
    m = (u >= 0) & (u < lim)
    lv = np.zeros((H, W), int)
    al = np.zeros((H, W))

    def lay(z, l, a):
        lv[z], al[z] = l, a
    if heat >= 2:
        lay(m & (e < 2.3) & (u < 0.8), 8 if heat == 3 else 7, 0.34)      # 裂口两边被照亮的一圈地面
    else:
        lay(m & (e < 1.9) & (u < 0.8), 1, 0.30)                          # 翻起来的土边
    for ub, ab, lb in CB:                                                 # 短岔
        if ub > lim:
            continue
        t = math.radians(ab)
        du, dv = (u - ub) * L, v - np.interp(ub, CU, CV)
        q, r = du * math.cos(t) + dv * math.sin(t), -du * math.sin(t) + dv * math.cos(t)
        r = r - 1.6 * np.sin(q * 0.55)
        z = (q >= 0) & (q < lb * min(1.0, (lim - ub) * 4)) & (np.abs(r) < lo)
        near = q < lb * 0.45
        lay(z & near, {3: 10, 2: 9, 1: 7, 0: 1}[heat], {3: 0.92, 2: 0.74, 1: 0.5, 0: 0.36}[heat])
        lay(z & ~near, {3: 9, 2: 8, 1: 6, 0: 1}[heat], {3: 0.76, 2: 0.55, 1: 0.45, 0: 0.28}[heat])
    lay(m & (e < 1.0), {3: 9, 2: 8, 1: 7, 0: 1}[heat], {3: 0.95, 2: 0.78, 1: 0.52, 0: 0.42}[heat])
    z = m & (e < 0.62)
    lay(z & (hw > lo) | (z & (heat >= 2)), {3: 11, 2: 10, 1: 8, 0: 0}[heat], {3: 1.0, 2: 0.92, 1: 0.6, 0: 0.5}[heat])
    z = m & (u > 0.82)                                                    # 尖上淡下去
    al[z] *= np.clip(1.15 - (u[z] - 0.82) * 4.5, 0.25, 1)
    if keep < 1.0:
        al = np.where(np.random.RandomState(seed).rand(H, W) < keep, al, 0)
    z = al > 0.03
    f.c[z], f.a[z] = PAL[lv[z]], al[z]


def s3_gd(d):
    F = []
    for i in range(13):
        f = Fr(230, 180, 115, 90)
        crack(f, d, i, 3 if i < 3 else 2 if i < 5 else 1 if i < 8 else 0, [0.42, 0.85][i] if i < 2 else 1.0, keep=1.0 if i < 10 else (13 - i) / 4.0)
        F.append(f)
    return F


def s3_pit():
    F = []
    for i in range(14):
        f = Fr(80, 60, 40, 30)
        crater(f, i, 34, n=14)
        F.append(f)
    return F


def fis_gd(d):
    F = []
    for i in range(9):
        f = Fr(230, 180, 115, 90)
        crack(f, d, i, 1 if i < 3 else 0, [0.5, 0.9][i] if i < 2 else 1.0, x0=2.0, keep=1.0 if i < 6 else (9 - i) / 4.0)
        F.append(f)
    return F


# ---------------------------------------------------------------- 冲击波、震地

def wave_up(S, tier, d):
    """一排被推起来的薄尘（件自己往前走）：中间在前、两头拖后，前沿一线金光，里头滚着几块碎石；越推越散"""
    c, s = math.cos(math.radians(d)), math.sin(math.radians(d))
    rs = np.random.RandomState(S + d + 200)
    n = {18: 11, 24: 14, 30: 17}[S]
    P = [((q + rs.uniform(-0.3, 0.3)) / (n - 1) * 2 - 1, rs.uniform(4.6, 6.6), rs.uniform(0, 5), rs.uniform(0, 4)) for q in range(n)]
    F = []
    for i in range(8):
        f = Fr(150, 130, 75, 72)
        B = []
        for o, r, z, bk in P:
            r = r * (0.80 + 0.06 * i) * (1 - 0.40 * o * o)
            b = -o * o * S * 0.55 - bk * (0.5 + 0.25 * i)
            off = o * S * (0.8 + 0.05 * i)
            B.append((c * b - s * off, (s * b + c * off) * SY - z * (0.6 + 0.12 * i) * (1 - abs(o)) - 1, r))
        front = [(np.sign(c) if abs(c) > 0.3 else 0, np.sign(s) if abs(s) > 0.3 else 0), (10 if tier >= 2 else 9) if i < 3 else 9]
        dust(f, B, 1.0, max(0.0, (i - 2) / 5.0), S + tier, front if i < 5 else None)
        for q in range(1 + tier + (S - 18) // 12):
            if i > 5:
                break
            o = (q + 0.5) / (1 + tier + (S - 18) // 12) * 1.5 - 0.75
            off, b = o * S * 0.8, 3 - o * o * S * 0.4 + (q % 2) * 3
            z = max(0.0, (6 + 4 * (q % 2)) - abs(i - 2.5) * 3.4)
            f.put(np.rot90(PARTS[ROCKS[(q * 3 + 2) % 8]], (i + q) % 4), c * b - s * off, (s * b + c * off) * SY + 1 - z, 1.25)
        F.append(f)
    return F


def wave_gd(S, tier, d):
    """浪脚下一层压暗的影子，断断续续"""
    c, s = math.cos(math.radians(d)), math.sin(math.radians(d))
    rs = np.random.RandomState(S)
    F = []
    for i in range(7):
        f = Fr(110, 90, 55, 45)
        u = rs.uniform(-1, 1, 260)
        b = -np.abs(u) * S * 0.42 - rs.uniform(0, 7, 260)
        k = rs.rand(260) < 0.9 - 0.1 * i
        f.px((c * b - s * u * S * 0.9)[k], ((s * b + c * u * S * 0.9) * SY + 2)[k], 1, 0.30)
        F.append(f)
    return F


def quake(R, roar):
    """一圈往外滚的薄尘：厚薄不一、断断续续，推到伤害边就散；不画线圈"""
    rs = np.random.RandomState(R + (9 if roar else 0))
    n = int(R * (0.62 if roar else 0.5))
    P = [(2 * math.pi * (i + rs.uniform(-0.45, 0.45)) / n, rs.uniform(0.86, 1.02), rs.uniform(3.0, 6.0) * (1.15 if roar else 1.0)) for i in range(n)]
    P = [q for q in P if math.sin(q[0] * 2 + 0.6) + 0.7 * math.sin(q[0] * 3 + R) > -0.75]          # 留几处空
    F = []
    for i in range(8 if roar else 7):
        f = Fr(2 * R + 60, 2 * R + 50, R + 30, R + 30)
        k = 1 - (1 - min(1.0, (i + 1) / 6.0)) ** 1.7
        r = R * (0.32 + 0.68 * k)
        dust(f, [(r * z * math.cos(a), r * z * math.sin(a) * SY - 1, b * (0.65 + 0.5 * k)) for a, z, b in P], 0.95 if roar else 0.8,
             max(0.0, (i - 1) / 5.6), R, [(0, -1), 9 if roar else 8] if i < 2 else None)
        F.append(f)
    return F


# ---------------------------------------------------------------- 跃空锤（二技能，docs/457 §14）

def ring_dust(f, i, R, seed, front, n=12):
    """落地那一下往外滚的一圈薄尘，推到伤害边（R）就停、散。front = True 只留人前面那半圈（画在人上面），False 只留人后面那半圈（画在地上）"""
    rs = np.random.RandomState(seed)
    m = int(R * 0.75)
    k = 1 - (1 - min(1.0, (i + 1.6) / 7.0)) ** 1.9
    B = []
    for q in range(m):
        a = 2 * math.pi * (q + rs.uniform(-0.4, 0.4)) / m
        fat = 1.0 + 0.24 * math.sin(a * 2 + seed) + 0.18 * math.sin(a * 5 + 1.3 * seed)      # 有的地方厚、有的地方薄，不是一根匀粗的绳
        z, b, h = 1.0 - rs.uniform(0.0, 0.10) * fat, rs.uniform(4.6, 7.0) * fat, rs.uniform(0.0, 6.0) * fat
        gap = min(abs((a - g + math.pi) % (2 * math.pi) - math.pi) - w for g, w in ((-0.62, 0.34), (2.35, 0.42)))     # 一闪而过的圈不画整圈（docs/451）：右上、左下各空一段，两头慢慢收细
        if gap < 0:
            continue
        b *= min(1.0, 0.45 + gap / 0.55)
        rr = R * k * z
        up = h * math.sin(math.pi * min(1.0, (i + 1) / 7.0))           # 浪头鼓起来再落平
        B.append((rr * math.cos(a), rr * math.sin(a) * SY - 2 - up, b * (0.62 + 0.42 * k) * (1.0 if i < 6 else 0.92)))
    t = max(0.0, (i - 3) / (n - 3.0))
    if t >= 1.0:
        return
    dust(f, B, (1.0 - t) ** 1.2, 0.30 * t, seed + 3, [(0, -1), (9 if i < 2 else 8)] if i < 3 else None)      # 散：整圈一起变薄，不碎成一颗颗
    y = np.arange(f.a.shape[0])[:, None] - f.oy
    f.a[np.broadcast_to((y < 0) if front else (y >= 0), f.a.shape)] = 0


def web():
    """坑口往外裂的六道：方向挤一边、疏一边，长短差一倍多，每道只岔一两下"""
    out = []
    for a, l, w, sd, br in ((-171, 1.0, 3.0, 41, 2), (-126, 0.46, 1.9, 44, 0), (-38, 0.74, 2.4, 47, 1), (9, 0.95, 2.8, 52, 2), (58, 0.52, 2.0, 58, 0), (114, 0.86, 2.6, 61, 1)):
        u, v, b = crack_path(sd, 0.14, 0.34, 0.55)            # 短裂口走长步子，不然像锯齿
        out.append((a, l, w, (u, v * 1.6, [b[1], b[3]][:br] if sd % 2 else [b[2], b[0]][:br])))
    return out


WEB = web()


def slam_gd(R, rift=False):
    """砸坑 + 从坑口往外裂的几道，长短不一、方向不匀；裂口只红热一下就冷成暗缝，不发白光（白金裂光只给碎颅击）"""
    F = []
    n = 14 if rift else 12
    L = R * (0.72 if rift else 0.58)
    for i in range(n):
        f = Fr(2 * R + 40, 2 * R + 20, R + 20, R + 10)
        ring_dust(f, i, R, R + 4, False, n)
        g = Fr(2 * R + 40, 2 * R + 20, R + 20, R + 10)
        hot = 2 if i < (2 if rift else 1) else 1 if i < (4 if rift else 3) else 0
        for a, l, w, path in WEB:
            crack(g, a, i, hot, [0.45, 0.85][i] if i < 2 else 1.0, x0=6.0, keep=1.0 if i < n - 4 else (n - i) / 5.0, L=L * l, w=w * (1.15 if rift else 1.0), path=path)
        crater(g, i, 34, n=n)
        rs = np.random.RandomState(R)                                     # 坑口翘起来的几块
        for q, a in enumerate((-150, -98, -25, 22, 118, 171)):
            if i < 1:
                break
            rk = PARTS[("rock1", "rock3", "rock0", "rock1", "rock6", "rock3")[q]]
            if i <= 3:
                rk = rim(rk, 9)
            if i >= n - 4:
                rk = gate(rk, (n - i) / 5.0, q + i)
            d = 19 + rs.uniform(-2, 5)
            g.put(rk, d * math.cos(math.radians(a)), d * math.sin(math.radians(a)) * SY + 3 - (2 if i == 1 else 0), 1.1)
        m = g.a > 0.03                                                    # 尘盖在裂缝外面，坑和裂缝压在尘上
        k = g.a[m][:, None]
        b = f.a[m][:, None]
        o = k + b * (1 - k)
        f.c[m] = (g.c[m] * k + f.c[m] * b * (1 - k)) / o
        f.a[m] = o[:, 0]
        F.append(f)
    return F


def slam_up(R, tier, rift=False):
    F = []
    n = 13 if rift else 12
    peb = [(a, vx, vy * (1.55 if rift else 1.35), ox) for a, vx, vy, ox in rock_set(11 if rift else 7 + tier, 13 + tier + (5 if rift else 0), 3.1 if rift else 2.7)]
    for i in range(n):
        f = Fr(2 * R + 40, 2 * R + 60, R + 20, R + 45)
        ring_dust(f, i, R, R + 4, True, n)
        if rift and i < 9:                                                # 裂地：地底一股土往上喷，再塌下来
            t = i / 8.0
            top = 54 * math.sin(math.pi * min(1.0, 0.24 + t * 0.62))
            rs = np.random.RandomState(77)
            B = []
            for q in range(20):
                h = q / 19.0
                B.append((rs.uniform(-1, 1) * (3 + 8 * h) * (0.7 + 0.8 * t), 2 - top * h, rs.uniform(5.4, 7.6) * (1.0 - 0.35 * h) * (0.85 + 0.35 * t)))
            if t < 1.0:
                dust(f, B, 1.25 * (1 - t) ** 0.7, 0.45 * t, 91, [(-1, 0), 9] if i < 3 else None)
        elif not rift:
            side_dust(f, i, 14, True, 46 + tier)
        pebbles(f, i, peb, 64)
        embers(f, i, tier, 33 + tier, 4 + 2 * tier)
        if i < 3:
            flash(f, 0, -2, (21 if rift else 19) * (1.0, 0.72, 0.4)[i], 4 + i, ((9, 10, 11), (9, 10, 11) if tier >= 2 else (8, 9, 10), (8, 8, 9))[i], (1.0, 0.9, 0.7)[i])
        F.append(f)
    return F


def trail(d, D, tier):
    """空中抡锤：起跳一道淡淡的上升痕，到顶后锤头从身后越过头顶抡到身前。和普攻的锤弧同一种画法，对着原作起跳动作的锤头走"""
    dx, dy = math.cos(math.radians(d)), math.sin(math.radians(d))
    rs = np.random.RandomState(311 + d + D)
    n1 = rs.rand(64)
    F = []
    for i in range(8):
        f = Fr(170, 150, 85, 100)
        t1 = min(0.42, i / 15.0 + 0.045)
        t0 = max(0.0, t1 - (0.16 if i < 7 else 0.10))
        if i < 4:                                                         # 起跳：跟着身子往上走的一缕
            u = np.linspace(t0, t1, 160) / 0.42
            q = np.linspace(0, 1, 160)
            for w in (-1, 0, 1):
                x, z = D * u * dx, 4 * 24 * u * (1 - u) + 14
                f.px(x, D * u * dy * SY - z + w, np.where(q > 0.6, 9, 8), np.clip(q * 0.75, 0, 1) * (1.0 if w == 0 else 0.45) * (0.6 + 0.1 * i))
        if i >= 3:
            v, q = np.meshgrid(np.linspace(0, 1, 40), np.linspace(0, 1, 420))
            tt = np.maximum(t0, 0.20) + (t1 - np.maximum(t0, 0.20)) * q
            uu = tt / 0.42
            s = np.clip((tt - 0.20) / 0.22, 0, 1)
            ph = np.radians(172 - 188 * s ** 1.35)                        # 172 度（身后）→ −16 度（身前、快到地）
            rho = 27.0 * (1.06 - 0.44 * v * q ** 0.8)
            X, Z = rho * np.cos(ph), rho * np.sin(ph) + 4 * 24 * uu * (1 - uu) + 17
            lat = 0.42 * rho * np.sin(ph)
            x = D * uu * dx + X * dx - lat * dy
            y = (D * uu * dy + X * dy + lat * dx * 0.4) * SY - Z
            lane = np.interp(v * 8 + q * 0.8, np.arange(12), n1[:12])
            B = 0.95 * q ** 1.1 + 0.42 * (1 - v) ** 1.6 + 0.34 * (lane - 0.5) - 0.10 + (0.10 if tier >= 2 else 0.0)
            lv = np.select([B > 1.18, B > 0.98, B > 0.58, B > 0.30], [11, 10, 9, 8], 7)
            al = np.clip(0.06 + 0.86 * B, 0.0, 1.0)
            al = np.where((lane < 0.34) & (q < 0.8), al * 0.4, al)
            z = v < 0.10
            lv = np.where(z & (q > 0.25), np.where(q > 0.5, 11, 10), lv)
            al = np.where(z, np.clip(0.15 + 0.95 * q, 0, 1), al)
            if i >= 6:
                hs = rs.rand(64, 64)
                al = np.where(hs[(y + 110).astype(int) % 64, (x + 110).astype(int) % 64] < (0.95 if i == 6 else 0.6) + 0.35 * (q - 0.5), al, 0) * (0.85 if i == 6 else 0.5)
            f.px(x, y, lv, al)
        F.append(f)
    return F


# ---------------------------------------------------------------- 出件

def jobs():
    J = {}
    for t in (1, 2):                      # 精零和精一的锤弧、冲击波同一套，只有落点分三档
        for r in (46, 56, 66):
            for d in DIRS:
                J["sg_arc_r%d_e%d_up_d%d" % (r, t, d)] = lambda d=d, r=r, t=t: arc(d, r, t)
        for d in DIRS:
            J["sg_arc_s1_e%d_up_d%d" % (t, d)] = lambda d=d, t=t: arc(d, 58, t, patch=True)
        for S in (18, 24, 30):
            for d in DIRS:
                J["sg_wave_s%d_e%d_up_d%d" % (S, t, d)] = lambda S=S, t=t, d=d: wave_up(S, t, d)
                if t == 1:                # 浪脚的影子不分档
                    J["sg_wave_s%d_e1_gd_d%d" % (S, d)] = lambda S=S, d=d: wave_gd(S, 1, d)
    for t in range(3):
        for k in ("atk", "s1"):
            J["sg_imp_%s_e%d_up" % (k, t)] = lambda k=k, t=t: imp_up(k, t)
            J["sg_imp_%s_e%d_gd" % (k, t)] = lambda k=k, t=t: imp_gd(k, t)
    for d in DIRS:
        J["sg_arc_s3_up_d%d" % d] = lambda d=d: arc(d, 60, 2, heavy=True)
        J["sg_fis_l90_gd_d%d" % d] = lambda d=d: fis_gd(d)
    for d in DIRS9:
        J["sg_s3_gd_d%d" % d] = lambda d=d: s3_gd(d)
    J["sg_s3_pit_gd"] = s3_pit              # 坑哪个方向都一样，单独一条
    J["sg_s3_up"] = lambda: imp_up("s3", 2)
    J["sg_slam_r55_e1_gd"] = lambda: slam_gd(55)                 # 坑和裂缝两档共用，档位差在上层（铁水、亮光）
    J["sg_rift_r70_e1_gd"] = lambda: slam_gd(70, True)
    for t in (1, 2):                        # 跃空锤：落地（伤害半径 55）、路线「再跃·裂地」（70）、空中抡锤
        J["sg_slam_r55_e%d_up" % t] = lambda t=t: slam_up(55, t)
        J["sg_rift_r70_e%d_up" % t] = lambda t=t: slam_up(70, t, True)
        for D in (24, 45):
            for d in DIRS:
                J["sg_trail_l%d_e%d_up_d%d" % (D, t, d)] = lambda D=D, t=t, d=d: trail(d, D, t)
    for R in (35, 45, 55):
        J["sg_quake_r%d_q_gd" % R] = lambda R=R: quake(R, False)
        J["sg_quake_r%d_roar_gd" % R] = lambda R=R: quake(R, True)
    return J


def pack(key, F):
    al = np.max([f.a for f in F], axis=0)
    ys, xs = np.nonzero(al > 0.03)
    x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
    w, h = int(x1 - x0), int(y1 - y0)
    strip = np.zeros((h, w * len(F), 4), np.uint8)
    emit = []
    for i, f in enumerate(F):
        a = np.round(f.a[y0:y1, x0:x1] * 8) / 8
        c = np.minimum(255, np.round(f.c[y0:y1, x0:x1] / 6.0) * 6) if key.startswith(("sg_slam", "sg_rift")) else np.round(f.c[y0:y1, x0:x1])   # 尘叠出来的颜色太碎，收一收，包小
        strip[:, i * w:(i + 1) * w, :3] = c
        strip[:, i * w:(i + 1) * w, 3] = np.round(a * 255)
        py, px = np.nonzero((a > 0.8) & (c @ np.array([0.2126, 0.7152, 0.0722]) >= 226))
        cap = EMIT_MAX if key.startswith(("sg_s3", "sg_imp_s1", "sg_arc_s")) else 32
        idx = np.linspace(0, len(px) - 1, min(cap, len(px))).astype(int) if len(px) else []
        emit.append([[int(px[j]), int(py[j]), "%02x%02x%02x" % tuple(int(v) for v in c[py[j], px[j]])] for j in idx])
    strip[strip[..., 3] == 0] = 0
    return strip, {"n": len(F), "fps": 15, "w": w, "h": h, "ox": int(F[0].ox - x0), "oy": int(F[0].oy - y0), "loop": False, "emit": emit}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="")
    ap.add_argument("--out", default="", help="只出到这个目录看样子，不进游戏")
    a = ap.parse_args()
    reg = json.load(open(META, encoding="utf-8"))
    n = size = 0
    for key, fn in jobs().items():
        if not key.startswith(tuple(a.only.split(","))):
            continue
        strip, m = pack(key, fn())
        p = os.path.join(a.out or ART, "pxp_%s.png" % key.replace("_d-", "_dm").lower())
        Image.fromarray(strip, "RGBA").save(p, optimize=True)
        reg[key] = m
        n += 1
        size += os.path.getsize(p)
    doc = reg.pop("_doc", "")
    if "pxplane_bake_siege" not in doc:
        doc += "；锤弧、落点、碎颅击地裂、破阵裂纹、冲击波、震地这几类由 tools/pxplane_bake_siege.py 出（docs/457 §9）"
    reg = dict(sorted(reg.items()))
    json.dump({"_doc": doc, **reg}, open(os.path.join(a.out, "meta.json") if a.out else META, "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))
    print("%d 张，%.1f KB" % (n, size / 1024.0))


if __name__ == "__main__":
    main()
