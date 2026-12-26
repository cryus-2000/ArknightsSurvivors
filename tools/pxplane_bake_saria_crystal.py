#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""塞雷娅晶体「通透版」帧条（docs/457 §16）：盖掉 tools/pxplane_bake_saria.py 出的同名晶体件，别的件不动。

样子：带切面的方解石——斜切的顶、看得见的棱、半透的身子（地面和人透得过来），亮边和顶面是实的，根部一点琥珀光。
每簇高矮、粗细、歪向都不一样；碎的时候是这一簇自己裂成几大块往外飞，不是撒点。
颜色照旧：琥珀 → 白（晶柱、护盾、晶刺），三技能那种是冷白晶身、琥珀从根里透上来。
用法（仓库根目录）：python tools/pxplane_bake_saria_crystal.py [--only 键前缀,键前缀] [--out 目录]，之后 Godot --import 一次。
注意：pxplane_bake_saria.py 全量重烘会盖回旧样子，跑完要再跑本脚本。
"""
import argparse, json, math, os

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART = os.path.join(ROOT, "game", "art", "fx", "pxp")
META = os.path.join(ROOT, "game", "data", "pxp_saria.json")
SY = 0.72
hx = lambda s: np.array([int(s[i:i + 2], 16) for i in (0, 2, 4)], float)
AMB = [hx(c) for c in ("2a1606", "5a300c", "9a5a16", "d88a2a", "f5b860", "ffe2b0", "ffffff")]
WHT = [hx(c) for c in ("4a2a0c", "8a5018", "e2a050", "f4d09a", "ffeed0", "fffaf2", "ffffff")]
#        左面  中面  右面  左顶  中顶  右顶      （色号, 透明度）
FACE = [(5, .90), (4, .74), (2, .86), (6, 1.0), (5, .94), (3, .90)]


class Fr:
    def __init__(self, w=120, h=110, ox=60, oy=70):
        self.c, self.a, self.ox, self.oy = np.zeros((h, w, 3)), np.zeros((h, w)), ox, oy
        self.Y, self.X = np.mgrid[0:h, 0:w]
        self.Y, self.X = self.Y - oy, self.X - ox

    def over(self, m, c, a):
        """盖一层：m 遮罩，c 颜色（一个色或整幅），a 透明度"""
        a = np.broadcast_to(np.asarray(a, float), self.a.shape)[m]
        c = c[m] if getattr(c, "ndim", 1) == 3 else np.broadcast_to(c, (int(m.sum()), 3))
        n = a + self.a[m] * (1 - a)
        ok = n > 0.001
        out = np.zeros((len(n), 3))
        out[ok] = ((c * a[:, None] + self.c[m] * (self.a[m] * (1 - a))[:, None])[ok]) / n[ok][:, None]
        self.c[m], self.a[m] = out, n


def xtal(f, x, y, w, h, tilt, seed, ramp, cut=0.0, glint=-1.0, hot=0.0):
    """一根斜切顶的棱柱。(x, y) 根部中点，w 粗、h 高、tilt 歪几度（正 = 往右）；cut > 0 顶上断掉一截；glint 0–1 亮光走到哪儿；hot 刚破土时发白"""
    rs = np.random.RandomState(seed)
    t = math.radians(tilt)
    dx, dy = f.X - x, f.Y - y
    s = dx * math.sin(t) - dy * math.cos(t)
    v = (dx * math.cos(t) + dy * math.sin(t)) / (w / 2.0 * (0.90 + 0.10 * np.clip(s / h, 0, 1)))
    v1, v2 = rs.uniform(-0.50, -0.20), rs.uniform(0.28, 0.50)
    if w < 7:                                                                     # 细的只有两个面：一亮一暗
        v1, v2 = -1.0, rs.uniform(0.05, 0.25)
    apex = rs.uniform(-0.45, 0.10)
    sh = np.array([rs.uniform(0.66, 0.76), rs.uniform(0.76, 0.84), rs.uniform(0.62, 0.72), rs.uniform(0.50, 0.62)]) * h
    top = h * (1 - cut)
    shoulder = np.interp(v, [-1, v1, v2, 1], sh)
    k = np.clip((s - shoulder) / np.maximum(1.0, h - shoulder), 0, 1)            # 顶面里往尖上走多少
    lo, hi = -1 + (apex + 1) * k, 1 + (apex - 1) * k
    top = top + (v * 0.5 - 0.1) * w * 0.32 if cut > 0 else top                    # 断口是斜着的一个平面
    m = (s > -1.2) & (s < top) & (v >= lo - 0.02) & (v <= hi + 0.02) & (np.abs(v) <= 1.0)
    if not m.any():
        return
    r1, r2 = v1 + (apex - v1) * k, v2 + (apex - v2) * k
    face = np.where(v < r1, 0, np.where(v < r2, 1, 2)) + np.where(s > shoulder, 3, 0)
    lv = np.array([q[0] for q in FACE])[face]
    al = np.array([q[1] for q in FACE])[face]
    # 身子里的光：根部透出琥珀，往上变浅；里头一两道斜的裂面
    u = np.clip(s / h, 0, 1)
    col = np.array(ramp)[lv]
    root = np.clip(1 - u * 2.0, 0, 1)[..., None] * 0.72
    col = col * (1 - root) + AMB[3] * root
    al = al * (0.86 + 0.14 * u)
    f.over(m, col, al)
    for q in range(1 if w >= 7 else 0):
        a, b = rs.uniform(0.18, 0.62) * h, rs.uniform(0.5, 1.1) * w * 0.5
        z = m & (face < 3) & (np.abs(s - a - v * b) < 0.55)
        f.over(z, ramp[5], 0.42)
    # 棱：左外缘一线最亮，两条内棱短一截，右外缘压一线深色把形收住
    px = 2.0 / w
    e = lambda a: np.abs(v - a) < px * 0.52
    f.over(m & (v - lo < px * 0.95), ramp[6], np.clip(0.45 + 0.6 * u, 0, 0.98))
    if w >= 7:
        f.over(m & e(r1) & (s > h * 0.22), ramp[6], np.clip(0.15 + 0.75 * u, 0, 0.9))
    f.over(m & (hi - v < px * 0.95), ramp[1], 0.55)
    if cut > 0:
        f.over(m & (s > top - 2.4), ramp[5], 0.9)
        f.over(m & (s > top - 1.0), ramp[6], 1.0)
    if hot > 0:
        f.over(m, ramp[6] if ramp is WHT else ramp[5], hot)
    if 0 <= glint <= 1:                                                            # 一点高光顺着左棱往上走
        gs = h * (0.15 + 0.85 * glint)
        z = m & (np.abs(s - gs) < 1.1) & (np.abs(v - r1) < px * 0.6 + 0.02)
        f.over(z, ramp[6], 1.0)


def ground(f, rx, k=1.0):
    """根部：一片琥珀光映在地上 + 一点接地的暗"""
    d = (f.X / rx) ** 2 + ((f.Y - 0.5) / (rx * 0.42)) ** 2
    f.over(d < 1.0, AMB[3], 0.16 * k)
    f.over(d < 0.55, AMB[1], 0.30 * k)


# 每簇：[(x, y, 粗, 高, 歪, 断口)]，先画后面的
CLUSTER = {
    "big0": [(4, -1, 5, 13, 23, 0), (-1, 0, 8, 20, -4, 0), (-6, 0, 4, 8, -32, 0)],
    "big1": [(-4, -1, 5, 16, -18, 0), (2, 0, 8, 19, 11, 0.32), (7, 0, 4, 6, 38, 0)],
    "big2": [(-5, -1, 5, 10, -26, 0), (2, 0, 7, 21, 6, 0), (6, 1, 4, 7, 32, 0)],
    "cal0": [(4, -1, 5, 12, 25, 0), (-1, 0, 9, 19, -6, 0), (-7, 0, 5, 8, -34, 0)],
    "cal1": [(-5, -1, 5, 13, -24, 0), (2, 0, 9, 20, 9, 0.32), (8, 0, 4, 7, 40, 0)],
    "nub0": [(0, 0, 5, 9, -8, 0), (3, 1, 4, 5, 26, 0)],
    "nub1": [(0, 0, 5, 7, 14, 0), (-3, 1, 3, 4, -30, 0)],
    "nub2": [(-1, 0, 4, 8, -20, 0), (2, 0, 5, 9, 12, 0.36)],
}


def cluster(f, name, ramp, k=1.0, g=1.0, ox=0.0, oy=0.0, glint=-1.0, hot=0.0, sh=True):
    """k 整体大小，g 长出来多少（0–1）"""
    L = CLUSTER[name]
    if sh:
        F = Fr(f.a.shape[1], f.a.shape[0], f.ox + ox, f.oy + oy)
        ground(F, 10 * k if len(L) > 2 else 6 * k, min(1.0, g * 1.4))
        f.over(F.a > 0, F.c, F.a)
    for n, (x, y, w, h, t, cut) in enumerate(L):
        gg = np.clip(g * 1.35 - 0.12 * n, 0, 1.12) if g < 1 else g            # 一根接一根顶出来，主晶先到
        if gg * h * k < 1.5:
            continue
        xtal(f, ox + x * k, oy + y * k, max(3.0, w * k * (0.72 + 0.28 * min(1, gg))), h * k * gg, t, 17 * n + len(name) * 7 + ord(name[-1]), ramp, cut,
             glint * 1.6 - 0.3 * n if glint >= 0 else -1.0, hot)


def shatter(src, i, n, seed, up=1.0, cells=8, cx=0.0, cy=-9.0):
    """这一簇自己裂开：按几块碎片各飞各的，越飞越小越淡。i = 0 裂纹亮起，1 … n-1 飞散"""
    f = Fr(src.a.shape[1], src.a.shape[0], src.ox, src.oy)
    m = src.a > 0.35
    ys, xs = np.nonzero(m)
    rs = np.random.RandomState(seed)
    P = np.stack([xs, ys], 1)[rs.choice(len(xs), min(cells, len(xs)), replace=False)].astype(float)
    d = np.stack([(src.X + src.ox - p[0]) ** 2 + ((src.Y + src.oy - p[1]) * 0.8) ** 2 for p in P])
    own = np.argmin(d, 0)
    d2 = np.sort(d, 0)
    seam = m & (np.sqrt(d2[1]) - np.sqrt(d2[0]) < 0.55)
    if i == 0:
        f.over(src.a > 0, src.c, src.a)
        f.over(seam, AMB[6], 1.0)
        return f
    for q, p in enumerate(P):
        z = m & (own == q)
        yy, xx = np.nonzero(z)
        if len(yy) < 2:
            continue
        mx, my = xx.mean(), yy.mean()
        vx, vy = (mx - src.ox - cx) * 0.34 + rs.uniform(-0.6, 0.6), (my - src.oy - cy) * 0.22 - rs.uniform(1.2, 2.6) * up
        t = i * 1.55
        gx, gy = mx + vx * t, my + vy * t + 0.33 * t * t
        base = src.oy + (mx - src.ox) * 0.05 + 2 + 3 * rs.rand()
        gy = min(gy, base)
        a = rs.uniform(-0.5, 0.5) * i
        k = 1.0 - 0.13 * i
        ca, sa = math.cos(a), math.sin(a)
        H, W = f.a.shape
        Y, X = np.mgrid[0:H, 0:W]
        u, v = (X - gx) / k, (Y - gy) / k
        sx, sy = np.round(mx + u * ca + v * sa).astype(int), np.round(my - u * sa + v * ca).astype(int)
        ok = (sx >= 0) & (sy >= 0) & (sx < W) & (sy < H)
        zz = np.zeros((H, W), bool)
        zz[ok] = z[sy[ok], sx[ok]]
        c = np.zeros((H, W, 3))
        al = np.zeros((H, W))
        c[ok], al[ok] = src.c[sy[ok], sx[ok]], src.a[sy[ok], sx[ok]]
        fade = np.clip(1.15 - (i - 1) / (n - 1.0), 0, 1)
        f.over(zz, c, np.clip(al * 1.1, 0, 1) * fade)
        if i <= 2:                                                                  # 断面一线白
            e = zz & ~np.roll(zz, (1, 1), (0, 1))
            f.over(e, AMB[6], 0.9 * fade)
    return f


def dust_ring(f, i, r, seed):
    """破土：根部一圈细碎的琥珀屑"""
    rs = np.random.RandomState(seed)
    for _ in range(9):
        a, d = rs.uniform(0, 2 * math.pi), r * (0.55 + 0.22 * i) * rs.uniform(0.8, 1.2)
        x, y = d * math.cos(a), d * math.sin(a) * 0.45 - max(0, 3.2 * i - 1.1 * i * i) * rs.rand()
        s = 1 if rs.rand() < 0.5 else 0
        z = (np.abs(f.X - round(x)) <= s) & (np.abs(f.Y - round(y)) <= 0)
        f.over(z, AMB[4 if rs.rand() < 0.5 else 3], max(0.0, 0.85 - 0.2 * i))


def grow_frames(name, ramp, k, n):
    G = {4: [0.30, 0.78, 1.10, 1.0], 6: [0.16, 0.42, 0.74, 1.08, 1.03, 1.0]}[n]
    F = []
    for i, g in enumerate(G):
        f = Fr()
        cluster(f, name, ramp, k, g if g < 1 or g > 1.0 else 0.9999, hot=0.55 if g > 1.05 else 0.0)
        if i < 4:
            dust_ring(f, i, 10 * k, 5)
        F.append(f)
    return F


def idle_frames(name, ramp, k):
    F = []
    for i in range(6):
        f = Fr()
        cluster(f, name, ramp, k, 1.0, glint=(i / 4.0 if i < 5 else -1.0))
        F.append(f)
    return F


def brk_frames(name, ramp, k, n=5):
    s = Fr()
    cluster(s, name, ramp, k, 1.0, sh=False)
    return [shatter(s, i, n, 9 + ord(name[-1])) for i in range(n)]


# ---------------------------------------------------------------- 小件：环绕钙晶、碎晶、晶刺、护盾、地面斑、碎晶喷射

WAIST = 10
BASH_R = (40, 49, 58, 68)
DIRS = (-90, -45, 0, 45, 90)


def gem(f, cx, cy, w, h, ph):
    """环绕钙晶：上下都尖的一块，慢慢转——棱从左走到右，迎光的面最亮"""
    x, y = f.X - cx, f.Y - cy
    k = np.clip(np.where(y < -1.5, (-1.5 - y) / (h / 2.0 - 0.9), (y + 1.5) / (h / 2.0 + 2.1)), 0, 1)       # 腰在偏上，上短下长
    half = (w / 2.0) * np.clip((1 - k) * 1.15, 0, 1)
    m = (np.abs(x) <= half + 0.05) & (k < 1)
    v = x / np.maximum(half, 0.5)
    lv, al = np.full(v.shape, 2), np.full(v.shape, 0.70)
    for q in range(7):                                                             # 六条棱均匀绕一圈，转 60 度正好接上
        a0, a1 = math.radians(-120 + 60 * (q + ph)), math.radians(-60 + 60 * (q + ph))
        mid = (a0 + a1) / 2
        if math.cos(mid) <= -0.2:
            continue
        lit = math.cos(mid + 0.7)
        z = (v >= math.sin(max(a0, -math.pi / 2))) & (v <= math.sin(min(a1, math.pi / 2)))
        lv = np.where(z, np.where(y < -1.5, 5 if lit > 0.75 else 4 if lit > 0.3 else 3, 4 if lit > 0.75 else 3), lv)
        al = np.where(z, 0.88 if lit > 0.75 else 0.66, al)
    f.over(m, np.array(AMB)[lv], al)
    for q in range(7):
        a0 = math.radians(-120 + 60 * (q + ph))
        if abs(a0) < math.pi / 2:
            f.over(m & (np.abs(x - math.sin(a0) * half) < 0.5), AMB[5] if a0 < 0.2 else AMB[4], 0.7)
    f.over(m & (x < -half + 0.9), AMB[5], 0.85)
    f.over(m & (x > half - 0.9), AMB[2], 0.8)


def chunk(f, x, y, L, w, deg, a=1.0, lv=5):
    """一小块飞着的碎晶：斜切的长块，一面亮一面暗，尖朝飞的方向"""
    t = math.radians(deg)
    s, v = (f.X - x) * math.cos(t) + (f.Y - y) * math.sin(t), -(f.X - x) * math.sin(t) + (f.Y - y) * math.cos(t)
    q = np.clip((s + L / 2) / L, 0, 1)
    hw = w / 2.0 * np.where(q < 0.38, 0.30 + 1.84 * q, (1 - q) / 0.62)
    m = (np.abs(s) <= L / 2) & (np.abs(v) <= np.maximum(hw, 0.42))
    up = v < 0 if math.cos(t) >= 0 else v > 0
    f.over(m, np.where(up[..., None], AMB[lv], AMB[3]), np.where(up, 0.95, 0.80) * a)
    f.over(m & (q > 0.84), AMB[6], 0.95 * a)


def orb():
    F = []
    for i in range(6):
        f = Fr()
        gem(f, 0, 0, 8, 13, i / 6.0)
        F.append(f)
    return F


def orb_brk():
    s = Fr()
    gem(s, 0, 0, 8, 13, 0.0)
    return [shatter(s, i, 4, 3, cells=6, cy=0) for i in range(4)]


def chip():
    """碎晶撞上：一小点白，迸出三块长短不一的碎晶"""
    F = []
    for i in range(4):
        f = Fr()
        if i == 0:
            f.over((np.abs(f.X) + np.abs(f.Y) * 1.3 <= 2.6), AMB[6], 0.95)
        for q, (a, v, L) in enumerate(((-150, 2.6, 5), (-58, 3.2, 6), (20, 2.4, 4))):
            t = 0.7 + i
            x, y = v * t * math.cos(math.radians(a)), v * t * math.sin(math.radians(a)) * 0.9 + 0.55 * t * t
            chunk(f, x, y, L * (1 - 0.12 * i), 3.0, a + 35 * i * (1 if q % 2 else -1), 1.0 - 0.24 * i)
        F.append(f)
    return F


def small(f, x, y, h, w, tilt, seed, g=1.0, hot=0.0, glint=-1.0):
    """地上冒出来的一小根，根部带一点琥珀光"""
    if h * g < 1.5:
        return
    z = ((f.X - x) / (w * 0.9)) ** 2 + ((f.Y - y) / (w * 0.42)) ** 2 < 1
    f.over(z, AMB[2], 0.32)
    xtal(f, x, y, w, h * g, tilt, seed, AMB, 0.0, glint, hot)


def ring_up(R, n, h0, seed):
    """一圈往外拱的碎晶：疏密、高矮、歪向都不匀，三两成群；末了一起裂开"""
    rs = np.random.RandomState(seed)
    P = []
    for i in range(n):
        a = 2 * math.pi * (i + rs.uniform(-0.32, 0.32)) / n
        P.append((a, rs.uniform(0.90, 1.05), h0 * rs.uniform(0.75, 1.35), rs.randint(1000), rs.rand() < 0.45))
    s = Fr(2 * R + 50, 2 * R + 50, R + 25, R + 25)

    def put(f, k, hk, hot):
        for a, z, h, sd, two in sorted(P, key=lambda q: math.sin(q[0])):
            r = R * (0.55 + 0.35 * min(1.0, k / 2.0)) * z
            x, y = r * math.cos(a), r * math.sin(a) * SY
            small(f, x, y, h, 5 if h0 > 7 else 4, 24 * math.cos(a), sd, hk, hot)
            if two:
                small(f, x + 3.5 * (1 if sd % 2 else -1), y + 1, h * 0.55, 3.4, 24 * math.cos(a) + (26 if sd % 2 else -26), sd + 1, hk, hot)
    F = []
    for k in range(3):
        f = Fr(2 * R + 50, 2 * R + 50, R + 25, R + 25)
        put(f, k, (0.45, 1.1, 1.0)[k], (0.0, 0.5, 0.0)[k])
        F.append(f)
    put(s, 2, 1.0, 0.0)
    for k in (1, 2):                                                                # 碎：每块往外上方崩一下就没
        f = Fr(2 * R + 50, 2 * R + 50, R + 25, R + 25)
        for a, z, h, sd, two in P:
            r = R * 0.90 * z
            for q in range(3 if h0 > 7 else 2):
                b = a + (q - 1) * 0.16
                d = r + k * (1.6 + q % 2)
                chunk(f, d * math.cos(b), d * math.sin(b) * SY - h * (0.62 - 0.28 * q) - 1.5 * k + 1.3 * k * k, 4.6 - 0.8 * k, 2.8, math.degrees(math.atan2(math.sin(b) * SY - 0.5, math.cos(b))), 0.95 - 0.42 * (k - 1), 4 + (q % 2))
        F.append(f)
    return F


def qspk(tier, v):
    """后期剑气「晶刺地波」的一根：冒出、立一下、裂开"""
    h, w = (8, 11, 14)[tier], (4.4, 5.0, 5.8)[tier]
    tl = 11 if v == 0 else -13
    s = Fr()
    F = []
    for g, hot in ((0.4, 0.3), (1.08, 0.5 if tier >= 2 else 0.25), (1.0, 0.0)):
        f = Fr()
        small(f, 0, 0, h, w, tl, 40 + v, g, hot)
        if tier >= 1:
            small(f, 3 if v else -3, 1, h * 0.45, 3.4, -tl * 2.2, 50 + v, g, hot)
        F.append(f)
        s = f
    return F + [shatter(s, 0, 4, 6 + v, cells=5, cy=-h / 2.0), shatter(s, 2, 4, 6 + v, cells=5, cy=-h / 2.0)]


BACK = [(-160, 7, 4.6), (-128, 10, 5.4), (-108, 6, 3.8), (-84, 11, 5.6), (-52, 8, 4.8), (-26, 9, 5.2)]          # 护盾后半圈：角度、高、粗
FRONT = [(12, 4, 4.2), (47, 3.4, 3.8), (71, 4, 4.4), (118, 3.4, 3.8), (152, 4, 4.4)]                            # 前半圈只到脚面（用户 11-05：别挡住队长）


def link_shell(front):
    F = []
    L = FRONT if front else BACK
    s = Fr()
    for k in range(23):
        f = Fr()
        for i, (d, h, w) in enumerate(L):
            a = math.radians(d)
            g = 1.0 if k > 4 else min(1.08, (k + 1.4 - 0.25 * (i % 3)) / 4.0)
            gl = ((k - 5 - 2 * i) / 4.0) if 5 <= k - 2 * i <= 9 and not front else -1.0
            small(f, 20 * math.cos(a), 20 * math.sin(a) * SY, h, w, 20 * math.cos(a), 70 + i + (20 if front else 0), max(0.15, g), 0.5 if k == 4 else 0.0, gl)
        if k == 18:
            s = f
        if k >= 19:
            f = Fr()
            for i, (d, h, w) in enumerate(L):                                       # 到时：每根裂成两三块往外倒
                a, t = math.radians(d), k - 18
                for q in range(2 if front else 3):
                    x = (20 + (1.2 + 0.5 * q) * t) * math.cos(a) + (q - 1) * 1.8
                    y = 20 * math.sin(a) * SY - h * (0.7 - 0.3 * q) - (1.6 - 0.3 * q) * t + 0.62 * t * t
                    chunk(f, x, min(y, 20 * math.sin(a) * SY + 2), 4.4 - 0.5 * t, 2.8, d + 40 * t * (1 if q % 2 else -1), 1.05 - 0.24 * t, 4 + q % 2)
        F.append(f)
    return F


def link_patch(v):
    """钙化的地面：一小片半透的琥珀壳 + 几根高矮不一的小晶，慢慢长出、最后缩回去"""
    rs = np.random.RandomState(300 + v)
    P = sorted([(rs.uniform(-10, 10), rs.uniform(-4, 4), rs.uniform(3.4, 7.0), rs.uniform(3.4, 4.6), rs.uniform(-26, 26), rs.randint(999)) for _ in range(5)], key=lambda q: q[1])
    e = rs.uniform(0.72, 1.08, 9)
    e[-1] = e[0]
    F = []
    for k in range(24):
        f = Fr()
        u = min(1.0, (k + 1) / 4.0) if k < 18 else 1.0
        fade = 1.0 if k < 18 else (24 - k) / 6.5
        th = np.arctan2(f.Y / 6.5, f.X / 15.0)
        d = np.hypot(f.Y / 6.5, f.X / 15.0) / (np.interp(th, np.linspace(-math.pi, math.pi, 9), e) * max(u, 0.05))
        f.over(d < 1.0, AMB[2], 0.22 * fade)
        f.over(d < 0.62, AMB[3], 0.14 * fade)
        for i, (x, y, h, w, t, sd) in enumerate(P):
            g = min(1.0, max(0.0, (k - 0.6 * i) / 3.0)) * (1.0 if k < 18 else max(0.0, 1 - (k - 17) / 6.0))
            small(f, x, y, h, w, t, sd, g, 0.35 if k == 3 + i // 2 else 0.0)
        F.append(f)
    return F


def s3cast_up():
    """钙质化起手：脚下崩起一把大小不一的碎晶，飞起来再落下"""
    rs = np.random.RandomState(17)
    P = [(rs.uniform(0, 360), rs.uniform(3.2, 6.6), rs.uniform(5.0, 8.0), rs.uniform(5.0, 10.0), rs.choice([-1, 1])) for _ in range(9)]
    F = []
    for i in range(5):
        f = Fr()
        for a, v, vy, L, sp in P:
            t = i + 0.7
            x = v * t * math.cos(math.radians(a))
            y = v * t * math.sin(math.radians(a)) * SY - vy * t * 1.25 + 1.75 * t * t
            chunk(f, x, y, L, 3.4, math.degrees(math.atan2(-vy * 1.25 + 3.5 * t, v * math.cos(math.radians(a)))) , 1.0 if i < 3 else 1.0 - 0.34 * (i - 2), 5 if sp > 0 else 4)
        F.append(f)
    return F


def cbash(R, deg):
    """钙质化期间出拳：一把碎晶顺着扇形打出去，大块在中间、碎的在两边，飞到头往下掉"""
    rs = np.random.RandomState(9)
    P = []
    for i in range(9):
        t = -0.82 + 1.64 * (i + 0.5) / 9 + rs.uniform(-0.09, 0.09)
        P.append((t, rs.uniform(0.86, 1.0), (10.0 if abs(t) < 0.35 else 6.5) * rs.uniform(0.75, 1.2), rs.uniform(0.7, 1.3)))
    F = []
    for k in range(5):
        f = Fr(2 * R + 40, 2 * R + 40, R + 20, R + 20)
        for t, z, L, dr in P:
            a = math.radians(deg) + t
            dx, dy = math.cos(a), math.sin(a) * SY
            r = R * (0.30, 0.60, 0.84, 0.94, 0.97)[k] * z
            y = dy * r - WAIST - 1 + (0, 0.5, 1.8, 4.5, 7.5)[k] * dr
            chunk(f, dx * r, y, L * (1.15, 1.1, 1.0, 0.8, 0.6)[k], 3.4, math.degrees(math.atan2(dy, dx)) + (0, 0, 8, 26, 50)[k] * dr, (1.0, 1.0, 0.95, 0.7, 0.35)[k])
        F.append(f)
    return F


def jobs():
    J = {}
    J["sa_orb"], J["sa_orbbrk"], J["sa_chip"], J["sa_s3cast_up"] = orb, orb_brk, chip, s3cast_up
    for R in (45, 54):
        J["sa_shat2_r%d_up" % R] = lambda R=R: ring_up(R, 9, 10, 71)
    J["sa_markb_up"] = lambda: ring_up(22, 6, 7, 75)
    for t in range(3):
        for v in (0, 1):
            J["sa_qspk_e%d_v%d" % (t, v)] = lambda t=t, v=v: qspk(t, v)
    J["sa_lk_b"], J["sa_lk_f"] = lambda: link_shell(False), lambda: link_shell(True)
    for v in range(3):
        J["sa_lk_patch_v%d" % v] = lambda v=v: link_patch(v)
    for R in BASH_R:
        for d in DIRS:
            J["sa_cbash_r%d_d%d" % (R, d)] = lambda R=R, d=d: cbash(R, d)
    for v in range(3):
        for b, k in (("B", 1.0), ("S", 0.82)):
            J["sa_pil%s%d_rise" % (b, v)] = lambda v=v, k=k: grow_frames("big%d" % v, AMB, k, 4)
            J["sa_pil%s%d_idle" % (b, v)] = lambda v=v, k=k: idle_frames("big%d" % v, AMB, k)
            J["sa_pil%s%d_brk" % (b, v)] = lambda v=v, k=k: brk_frames("big%d" % v, AMB, k)
    for v in range(2):
        J["sa_cal%d_grow" % v] = lambda v=v: grow_frames("cal%d" % v, WHT, 1.0, 6)
        J["sa_cal%d_idle" % v] = lambda v=v: idle_frames("cal%d" % v, WHT, 1.0)
        J["sa_cal%d_brk" % v] = lambda v=v: brk_frames("cal%d" % v, WHT, 1.0)
    return J


def pack(key, F, old):
    al = np.max([f.a for f in F], axis=0)
    ys, xs = np.nonzero(al > 0.03)
    x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
    w, h = int(x1 - x0), int(y1 - y0)
    strip = np.zeros((h, w * len(F), 4), np.uint8)
    emit = []
    for i, f in enumerate(F):
        a = np.round(np.clip(f.a[y0:y1, x0:x1], 0, 1) * 8) / 8
        c = np.minimum(255, np.round(f.c[y0:y1, x0:x1] / 5.0) * 5)
        strip[:, i * w:(i + 1) * w, :3] = c
        strip[:, i * w:(i + 1) * w, 3] = np.round(a * 255)
        py, px = np.nonzero((a > 0.85) & (c @ np.array([0.2126, 0.7152, 0.0722]) >= 238))
        idx = np.linspace(0, len(px) - 1, min(2 if key == "sa_orb" else 12, len(px))).astype(int) if len(px) else []
        # 会动的钙晶只留两点：发光点比贴图慢一帧，多了就散在外头
        emit.append([[int(px[j]), int(py[j]), "%02x%02x%02x" % tuple(int(v) for v in c[py[j], px[j]])] for j in idx])
    strip[strip[..., 3] == 0] = 0
    return strip, {"n": len(F), "fps": 15, "w": w, "h": h, "ox": int(F[0].ox - x0), "oy": int(F[0].oy - y0), "loop": bool(old.get("loop", False)), "emit": emit}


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
        F = fn()
        k = key[3:]                                                                  # 登记表里不带 sa_
        assert len(F) == reg[k]["n"], (key, len(F), reg[k]["n"])           # 帧数跟着玩法时刻走，不能变
        strip, m = pack(key, F, reg[k])
        p = os.path.join(a.out or ART, "pxp_%s.png" % key.replace("_d-", "_dm").lower())
        Image.fromarray(strip, "RGBA").save(p, optimize=True)
        reg[k] = {**reg[k], **m}
        n += 1
        size += os.path.getsize(p)
    json.dump(reg, open(os.path.join(a.out, "meta.json") if a.out else META, "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))
    print("%d 张，%.1f KB" % (n, size / 1024.0))


if __name__ == "__main__":
    main()
