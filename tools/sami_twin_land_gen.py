#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""双王大圈砸下来铺满整圈用的图（docs/448 §10.11，旋钮 boss/twin_canon），烘成 game/themes/sami/fx/twin/land.png。

用户 12-25「Boss 的特效范围和预警范围要对的上」：征服 / 敕令的圈宽 480、决胜那两下宽 880，原来落下来只有一根 44 px 的光柱、几道细雷。
1 纹素 = 2 世界像素，硬边；烟、沙和地上那层底色按几档透下去（airy、patch），火、雷、光柱不透。造型依据和 sami_twin_props_gen.py 同一套：
  哈兰  原作征服落地 smkght_skill_end_01 的红白雷、_04 的黑石黑烟 → 每道雷脚下炸起一整团黑烟，缝里透火，崩出黑石；地面一片焦黑，中间还烧着。
  路加  原作敕令落地的高光柱（docs/393 §10.4 实机对照）、smlion_* 的沙 → 光柱砸下来，一整道沙墙从底下往外滚到圈边；地面一片被照亮的金沙。
两样都不出尖。用户 12-26：「你特别喜欢用尖刺，这个我觉得也导致重复度过高」；原来三种都是地上顶出一丛尖的。

每样在图里的位置写在 CELLS 里，跑完会核对 twin_land.gd 的 CELLS，对不上就报错。
另出两张，白底只有透明度（烟绺还带三档明暗），颜色画的时候染：
  lane.png  窄道预警（冲阵、天途、鞭子、友伴、对决）的实底，twin_warn.gd 用。
  wash.png  上半张是扇形、圈、沙漏的实底，twin_warn.gd 用；下头两行是烟绺（圈边的烟沙、冲过去扬起来的沙），再往下是两条干笔触（鞭梢的焦痕、友伴的爪痕、流沙河的沙沿），twin_canon.gd 用；最底下两行是首尾相接的沙流，twin_river.gd 用。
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
LANE = os.path.join(os.path.dirname(OUT), "lane.png")
WASH = os.path.join(os.path.dirname(OUT), "wash.png")
WASH_SIZE = (352, 464)
FLOOR = (352, 256)                          # 实底那块多大；最长的扇形 660 像素 = 330 纹素，最宽的 450 像素 = 225 纹素
WISP = [[256, 88, 22, 4], [278, 44, 14, 8]] # 烟绺：大的、小的 [第几行起, 多长, 多宽, 几种]，同 twin_canon.gd 的 WISP
SCAR = [[292, 10, 4], [332, 6, 4]]           # 干笔触：宽的、细的 [第几行起, 多宽, 几格]，横着铺满整行，四格越来越碎；同 twin_canon.gd 的 SCAR
FLOW = [356, 54, 336]                         # 流沙河的两行沙流：第几行起、多宽、多长一循环（右边多出来的接着开头再来一段）；同 twin_river.gd
LANE_SIZE = (704, 96)   # 同 twin_warn.gd 的 LANE_SIZE；最长的道 1280 像素 = 640 纹素，最宽的 80 像素 = 40 纹素，留一点错开用
GD = os.path.join(ROOT, "game", "themes", "sami", "mech", "twin_land.gd")
SS = G.SS
# 名字: [左, 上, 格宽, 格高, 格数]；一行横排
CELLS = {
    "k_x": [0, 0, 96, 92, 7],        # 正中最大的一团爆烟：七格一条命
    "k_l": [0, 92, 60, 76, 6],       # 大，两个样子：六格一条命
    "k_l2": [0, 168, 60, 76, 6],
    "k_m": [0, 244, 44, 56, 12],     # 中：两个样子各六格
    "k_s": [216, 300, 30, 38, 12],   # 小
    "r_t": [360, 92, 20, 28, 12],    # 鞭子一路抽过去翻起来的烟，小的、大的：矮一点、窄一点
    "r_s": [480, 648, 30, 38, 6],
    "r_s2": [480, 686, 30, 38, 6],
    "l_b": [0, 496, 56, 44, 12],     # 沙墙里的一团沙，底下透金光：大的两个样子、小的三个样子，各六格
    "l_c": [0, 540, 36, 32, 18],
    "l_a": [0, 648, 80, 60, 6],      # 墙上最高的那几堆：一个顶好几团，两个样子
    "l_a2": [0, 708, 80, 60, 6],
    "s_b": [0, 572, 56, 44, 12],     # 只有沙、不透光的：扇形和沙漏推过去的那道墙
    "s_c": [0, 616, 36, 32, 18],
    "s_a": [0, 768, 80, 60, 6],
    "s_a2": [0, 828, 80, 60, 6],
    "s_t": [360, 120, 24, 22, 12],   # 最小的：友伴一路犁起来的
    "k_pit": [0, 412, 44, 30, 12],   # 地上的一块焦土：三个样子，各四格越来越碎
    "l_pit": [0, 442, 44, 30, 12],
    "k_hot": [216, 372, 36, 24, 12], # 上头还烧着的一块
    "l_hot": [0, 472, 36, 24, 12],
    "bolt": [0, 300, 72, 112, 3],    # 粗雷：上下能接
    "beam": [360, 168, 56, 64, 5],   # 粗光柱：上下能接，五格越来越细
    "flare": [216, 338, 96, 34, 3],  # 光柱脚下溅开的一圈
    "k_dab": [360, 142, 22, 15, 12], # 窄道上的一小块焦土 / 沙，三个样子各四格
    "s_dab": [216, 396, 22, 15, 12],
    "k_ember": [360, 232, 18, 12, 12],
}
SIZE = (672, 888)
FOOT = 5.0   # 脚离格子底边多远
# 每格 [哪种画法, 到顶多高（纹素）, 各样子的种子]；种子是挑过的：沙团要圆，上头窄成三角的排一溜又像一丛尖
UPS = {"k_x": ["k", 66.0, [41]], "k_l": ["k", 50.0, [3]], "k_l2": ["k", 50.0, [9]], "k_m": ["k", 37.0, [4, 5]], "k_s": ["k", 25.0, [6, 7]],
       "r_t": ["r", 16.5, [27, 28]], "r_s": ["r", 25.0, [6]], "r_s2": ["r", 25.0, [7]],
       "l_a": ["l", 43.0, [88]], "l_a2": ["l", 43.0, [54]], "s_a": ["s", 43.0, [88]], "s_a2": ["s", 43.0, [54]],
       "l_b": ["l", 31.0, [33, 54]], "l_c": ["l", 21.0, [33, 2, 25]], "s_b": ["s", 31.0, [3, 54]], "s_c": ["s", 21.0, [33, 25, 37]], "s_t": ["s", 14.0, [23, 54]]}
# 烟：受光、半受光、本色、背光、白热、橙、暗红；沙：受光、半受光、本色、背光（场上压暗时偏冷，这四色比眼睛要的再暖一点）、白、金、橙、塌平以后的两种（同地上那层沙）
KHAN = [(132, 118, 130), (90, 77, 92), (58, 48, 60), (34, 27, 36), (255, 232, 190), (246, 104, 46), (150, 30, 20)]
LION = [(255, 236, 186), (246, 212, 142), (222, 177, 104), (180, 130, 68), (255, 251, 232), (255, 214, 96), (238, 152, 42), (214, 178, 114), (194, 154, 90)]


def seg_d(X, Y, p, q, w0, w1):
    dx, dy = q[0] - p[0], q[1] - p[1]
    t = np.clip(((X - p[0]) * dx + (Y - p[1]) * dy) / (dx * dx + dy * dy + 1e-9), 0, 1)
    side = ((X - p[0]) * -dy + (Y - p[1]) * dx) / (math.hypot(dx, dy) + 1e-9)
    return np.hypot(X - p[0] - dx * t, Y - p[1] - dy * t) - (w0 + (w1 - w0) * t), t, side


def vnoise(X, Y, step, rng, ox=0.0, oy=0.0):
    """值噪声，超采样；ox、oy = 整片挪了几格（一格格往上翻用）"""
    x, y = X / step + ox + 3.0, Y / step + oy + 3.0
    xi, yi = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = x - xi, y - yi
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    v = rng.random((int(yi.max()) + 2, int(xi.max()) + 2))
    return (v[yi, xi] * (1 - fx) + v[yi, xi + 1] * fx) * (1 - fy) + (v[yi + 1, xi] * (1 - fx) + v[yi + 1, xi + 1] * fx) * fy


def volume(x, y, balls, soft, seam):
    """一堆球揉成一整块：每颗 [横, 高, 半径, 前后, 是不是小瓣]。返回 在不在里面、朝向（横、竖、朝外）、缝有多深（0–1）。
    只按最靠前的几颗算明暗、缝里揉开，看着是一整团在翻，不是一堆石子"""
    best = np.full(x.shape, -1e9)
    sec = np.full(x.shape, -1e9)
    hs = []
    for cx, cy, r, z, small in balls:
        dx, dy = (x - cx) / r, (y - cy) / r
        d2 = dx * dx + dy * dy
        hh = np.where(d2 < 1.0, z + r * np.sqrt(np.clip(1 - d2, 0, 1)), -1e9)
        hs.append((hh, dx, dy, 0.6 if small else 1.0))
        sec = np.where(hh > best, best, np.maximum(sec, hh))
        best = np.maximum(best, hh)
    nx, ny, wt = np.zeros(x.shape), np.zeros(x.shape), np.zeros(x.shape)
    for hh, dx, dy, k in hs:
        a = np.exp(np.clip((hh - best) / soft, -30, 0)) * (hh > -1e8) * k
        nx += a * dx
        ny += a * dy
        wt += a
    on = best > -1e8
    nx, ny = np.where(on, nx / np.maximum(wt, 1e-9), 0), np.where(on, ny / np.maximum(wt, 1e-9), 0)
    nz = np.sqrt(np.clip(1 - nx * nx - ny * ny, 0.02, 1))
    return on, nx, ny, nz, np.clip(1.0 - (best - sec) / seam, 0, 1) * (sec > -1e8)


def drop_small(solid, n):
    """去掉零星小碎块：连着不到 n 个像素的不要"""
    h, w = solid.shape
    seen, keep = np.zeros(solid.shape, bool), np.zeros(solid.shape, bool)
    for a0, b0 in zip(*np.nonzero(solid)):
        if seen[a0, b0]:
            continue
        st, pts = [(a0, b0)], []
        seen[a0, b0] = True
        while st:
            a, b = st.pop()
            pts.append((a, b))
            for p, q in ((a + 1, b), (a - 1, b), (a, b + 1), (a, b - 1)):
                if 0 <= p < h and 0 <= q < w and solid[p, q] and not seen[p, q]:
                    seen[p, q] = True
                    st.append((p, q))
        if len(pts) >= n:
            for a, b in pts:
                keep[a, b] = True
    return keep


BAY = (np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) + 0.5) / 16.0


def dither(al, step=6):
    """透明度分成几档，档和档之间走网点：看着是化开的，像素还是硬的"""
    h, w = al.shape
    th = 0.5 + 0.36 * (np.tile(BAY, (h // 4 + 1, w // 4 + 1))[:h, :w] - 0.5)   # 网点只用在两档交界的地方，铺满了像纱窗
    return np.clip(np.floor(al * step + th) / step, 0.0, 1.0)


def inside(on, most=12):
    """离轮廓几格，最外一圈是 1"""
    d, cur, k = np.zeros(on.shape), on.copy(), 0
    while cur.any() and k < most:
        k += 1
        d[cur] = k
        p = np.pad(cur, 1)
        cur = cur & p[:-2, 1:-1] & p[2:, 1:-1] & p[1:-1, :-2] & p[1:-1, 2:]
    return d


# 软的东西要透（用户 12-26「有些新的特效是不是都太实了」：整块不透明再勾一圈黑边，烟就成了石头）。
# 一格一格 [身子多实, 受光的前沿多实, 边上剩几成, 根上再透掉几成]；火和白热不透
AIR_K = [(1.0, 1.0, 1.0, 0.0), (0.98, 1.0, 0.80, 0.0), (0.92, 1.0, 0.62, 0.05), (0.82, 0.95, 0.46, 0.35), (0.66, 0.84, 0.36, 0.60), (0.48, 0.66, 0.32, 0.70), (0.34, 0.48, 0.30, 0.70)]
AIR_L = [(0.96, 1.0, 0.85, 0.0), (0.88, 1.0, 0.70, 0.15), (0.78, 1.0, 0.56, 0.35), (0.66, 0.92, 0.46, 0.50), (0.50, 0.70, 0.40, 0.45), (0.36, 0.46, 0.40, 0.30)]


def airy(im, z, gy, H, lit, hot, soft):
    """按档化开：lit = 受光那几色，hot = 不透的（火），soft = 从边上往里几格才到最实，gy / H = 脚在第几行、有多高"""
    on = im[:, :, 3] > 0
    if not on.any():
        return im
    body, rim, edge, root = z
    d = np.clip((inside(on) - 1.0) / soft, 0.0, 1.0)
    al = body * (edge + (1.0 - edge) * d)
    is_ = lambda cs: np.any([np.all(im[:, :, :3] == c, axis=2) for c in cs], axis=0) if cs else np.zeros(on.shape, bool)
    al = np.where(is_(lit), np.maximum(al, rim * (0.86 + 0.14 * d)), al)
    up = np.clip((gy - np.arange(im.shape[0])[:, None]) / (0.62 * H), 0.0, 1.0)
    al = al * (1.0 - root * (1.0 - up) ** 1.2)
    al = np.where(is_(hot), 1.0, al)
    im = im.copy()
    im[:, :, 3] = np.round(np.where(on, dither(al), 0.0) * 255.0)
    im[im[:, :, 3] == 0] = 0
    return im


def smoke(w, h, H, seed, f, n):
    """一整团爆烟，七格（最大的）或六格：贴地一团火 → 火里翻出黑烟 → 到顶、根上还透红 → 黑了 → 从底下蚀掉、剩顶上一两团往上飘。
    整团往右歪（往左的由 twin_land.gd 翻面）。不描黑边，火灭了以后越来越透"""
    X, Y = G.grid(w, h)
    gy = h - FOOT
    x, y, W = X - w / 2, gy - Y, w * 0.5
    grow = [0.56, 0.88, 1.0, 1.04, 1.07, 1.09, 1.10][f]
    lift = [0.0, 0.0, 0.0, 0.02, 0.06, 0.11, 0.16][f]
    n1 = vnoise(X, Y, max(3.2, w * 0.075), np.random.default_rng(seed + 11), 0, 0.10 * f)
    n2 = vnoise(X, Y, max(2.0, w * 0.034), np.random.default_rng(seed + 12), 0, 0.16 * f)
    big = w >= 40
    lobes = []   # [横, 高, 半径, 前后, 杂凑]
    if f == 0:   # 贴地鼓起来的一团火：扁、两边都圆，不成三角
        u = np.random.default_rng(seed + 77).uniform
        for px, py, r, z in [(0.0, 0.14, 0.38, 0.2), (u(-0.36, -0.28), 0.13, 0.30, 0.25), (u(0.28, 0.36), 0.15, 0.31, 0.3), (u(-0.24, -0.12), 0.27, 0.25, 0.1),
                             (u(0.10, 0.22), 0.30, 0.26, 0.1), (u(-0.62, -0.54), 0.05, 0.15, 0.2), (u(0.54, 0.64), 0.06, 0.16, 0.2)]:
            lobes.append((px * W, py * H, r * W, z * W, 0.5))
    else:
        rng = np.random.default_rng(seed * 13 + 5)
        u = rng.uniform
        L = [(u(0.02, 0.12), 0.66, 0.40, 0.10), (-0.36 + u(-0.05, 0.05), 0.55 + u(-0.04, 0.04), 0.29, 0.0), (0.44 + u(-0.05, 0.05), 0.50 + u(-0.05, 0.05), 0.30, 0.04)]   # 顶上那一大团：一个主瓣带两个副瓣
        if big:
            L += [(-0.10 + u(-0.06, 0.06), 0.84, 0.25, -0.12), (0.30 + u(-0.05, 0.05), 0.80 + u(-0.03, 0.03), 0.21, -0.08)]
        L.append((-0.04 + u(-0.05, 0.05), 0.30, 0.33, 0.12))   # 柱身
        if not big:
            L.append((-0.06 + u(-0.05, 0.05), 0.10, 0.26, 0.20))
        L += [(-0.52 + u(-0.05, 0.05), 0.15, 0.22, 0.22), (0.40 + u(-0.05, 0.05), 0.15, 0.25, 0.26)]   # 脚下往两边滚出去的
        if big:
            L += [(-0.16 + u(-0.05, 0.05), 0.11, 0.24, 0.34), (0.12 + u(-0.04, 0.04), 0.07, 0.22, 0.30), (0.72 + u(-0.04, 0.02), 0.09, 0.15, 0.20), (-0.76 + u(-0.02, 0.04), 0.08, 0.13, 0.18)]
        for px, py, r, z in L:
            q = rng.random()
            cx, cy = px * W * grow, py * H * (0.72 + 0.28 * grow if f < 2 else grow) + lift * H * (0.4 + py)
            lobes.append((cx, cy, r * W * 1.02 * grow * (1.0 if f < 4 else 0.95 - 0.10 * q), z * W, q))
    balls = []
    for cx, cy, r, z, q in lobes:
        cy = max(cy, r * 0.42)
        balls.append((cx, cy, r, z, False))
        r3 = np.random.default_rng(int(q * 1e6))
        for j in range(6 if r > 6 else 4):   # 大瓣上再鼓出几个小瓣
            a, d = r3.uniform(0, math.tau), r * r3.uniform(0.52, 0.74)
            balls.append((cx + d * math.cos(a), cy + d * math.sin(a), r * r3.uniform(0.34, 0.50), z + r * 0.42, True))
    on, nx, ny, nz, seam = volume(x + 0.05 * w * (n1 - 0.5) * 1.3, y + 0.05 * w * (n2 - 0.5) * 1.1, balls, max(0.7, w * 0.020), w * 0.05)
    up = np.clip(y / (H * grow), 0, 1.2)
    m = np.zeros(X.shape, int)
    if f == 0:
        q = np.hypot(x / (w * 0.36), (y - H * 0.02) / (H * 0.50)) + 0.42 * (n1 - 0.5) + 0.22 * (n2 - 0.5)
        m[on] = 7
        m[on & (q < 0.96)] = 6
        m[on & (q < 0.60)] = 5
    else:
        s = -0.50 * nx + 0.66 * ny + 0.42 * nz + 0.34 * (up - 0.45) - 0.22 * (x / W) - 0.40 * seam + 0.16 * (n2 - 0.5)   # 光从左上来，底下和右边暗
        m[on] = 3
        m[on & (s > 0.46)] = 2
        m[on & (s > 0.80)] = 1
        m[on & (s < 0.12)] = 4
        if f <= 3:   # 根上和缝里的火，越往上越快熄
            k = [0, 1.30, 0.86, 0.36][f] * (1.0 - [0, 0.62, 1.15, 1.9][f] * up)
            e = k * (0.42 + 0.95 * seam + 0.75 * np.clip(-ny, 0, 1)) + 0.45 * (n1 - 0.5) * (k > 0.05)
            m[on & (e > 0.42)] = 7
            m[on & (e > 0.72)] = 6
            m[on & (e > 1.26)] = 5
        if f >= 3:   # 散：从底下和薄的地方蚀，用大块的噪声，不留一个个小钩子
            t = [0, 0, 0, 0.10, 0.45, 0.66, 0.80][f] + (0.08 if n == 6 and f == 5 else 0.0)
            n3 = vnoise(X, Y, max(5.0, w * 0.20), np.random.default_rng(seed + 31), 0, 0.10 * f)
            m[on & (0.52 * n3 + 0.46 * np.clip(up, 0, 1) ** 0.8 + 0.16 * nz - 0.10 * seam <= t)] = 0
    m[y < -1.6 * np.sqrt(np.clip(1 - (x / (w * 0.47)) ** 2, 0, 1)) - 1.3 * (n1 - 0.5)] = 0   # 贴地的底边两头圆上去
    if 1 <= f <= 4:   # 崩出去的黑石
        T = [0, 0.09, 0.18, 0.28, 0.40][f]
        for j in range(6 if w > 70 else (4 if big else 2)):
            r2 = np.random.default_rng(seed * 31 + j)
            vx = r2.uniform(0.35, 1.0) * r2.choice([-1, 1, 1]) * w * 1.15
            cx, cy = vx * T, H * 0.35 + H * r2.uniform(5.2, 7.6) * T - 13.5 * H * T * T
            z = r2.uniform(1.8, 3.0) * (w / 60.0) ** 0.30
            if cy < 2 or abs(cx) > W - 4 or gy - cy < 4:
                continue
            a = r2.uniform(0, 3.14) + 5.0 * T
            uu, vv = (x - cx) * math.cos(a) + (y - cy) * math.sin(a), -(x - cx) * math.sin(a) + (y - cy) * math.cos(a)
            q = (np.abs(uu) < z) & (np.abs(vv) < z * 0.72) & (np.abs(uu) + np.abs(vv) < z * 1.36)
            k = (y - cy) - 0.5 * (x - cx)
            m[q] = 3
            m[q & (k > 0.25 * z)] = 1
            m[q & (k < -0.45 * z)] = 4
    trim(m)
    im = G.vote(m, w, h, KHAN, 0.42, edge=None, weight=[1.1, 1, 1, 1, 1.3, 1.1, 1.0])
    solid = drop_small(im[:, :, 3] > 0, max(5, int(w * 0.16)))
    im[~solid] = 0
    return airy(im, AIR_K[f if n == 7 else [0, 1, 2, 3, 4, 5][f]], gy, H * grow, KHAN[:2], KHAN[4:7], max(2.0, w * 0.075))


def sand(w, h, H, seed, f, lit):
    """沙墙里的一团沙，六格：鼓起来 → 到顶 → 塌平，化成地上那层沙的颜色。lit = 底下透金光。不描边（一团团描了就成了一圈石头）"""
    X, Y = G.grid(w, h)
    gy = h - FOOT
    x, y, W = X - w / 2, gy - Y, w * 0.5 - 4.0
    u = np.random.default_rng(seed * 19 + 1).uniform
    kh = [0.50, 0.88, 1.0, 0.92, 0.66, 0.40][f]      # 多高
    kw = [0.62, 0.86, 1.0, 1.04, 1.07, 1.08][f]      # 多宽
    n1 = vnoise(X, Y, max(3.0, H * 0.20), np.random.default_rng(seed + 11), -0.10 * f, 0)
    n2 = vnoise(X, Y, 1.9, np.random.default_rng(seed + 12), -0.2 * f, 0)
    balls = []
    # 当中一大团，两边和脚下几团小的，顶上再鼓两团
    for i, (px, py, r, z) in enumerate([(u(-0.08, 0.08), 0.42, 0.50, 0.10), (-0.46 + u(-0.06, 0.06), 0.28, 0.36, 0.0), (0.46 + u(-0.06, 0.06), 0.30, 0.38, 0.04), (-0.22 + u(-0.08, 0.08), 0.66, 0.31, -0.1),
                                        (0.24 + u(-0.08, 0.08), 0.62, 0.33, -0.08), (-0.70 + u(-0.03, 0.05), 0.12, 0.22, 0.14), (0.70 + u(-0.05, 0.03), 0.12, 0.23, 0.16),
                                        (-0.24 + u(-0.08, 0.08), 0.12, 0.28, 0.22), (0.22 + u(-0.08, 0.08), 0.10, 0.27, 0.24)]):
        r *= H * u(0.88, 1.12)
        cx = min(max(px * W, -W + r * 0.95), W - r * 0.95) * kw
        cy = max(H * py * u(0.9, 1.1) * kh, r * kh * 0.40)
        r *= 0.35 + 0.65 * kh
        balls.append((cx, cy, r, z * H, False))
        r3 = np.random.default_rng(seed * 7 + i)
        for j in range(4):
            a, d = r3.uniform(-0.3, math.pi + 0.3), r * r3.uniform(0.50, 0.72)
            balls.append((cx + d * math.cos(a), cy + d * math.sin(a), r * r3.uniform(0.34, 0.50), z * H + r * 0.42, True))
    on, nx, ny, nz, seam = volume(x + H * 0.16 * (n1 - 0.5), y + H * 0.14 * (n2 - 0.5), balls, max(0.7, H * 0.045), H * 0.12)
    up = np.clip(y / (H * kh), 0, 1.2)
    s = -0.46 * nx + 0.72 * ny + 0.42 * nz + 0.30 * (up - 0.45) - 0.42 * seam + 0.16 * (n2 - 0.5)
    m = np.zeros(X.shape, int)
    m[on] = 3
    m[on & (s > 0.40)] = 2
    m[on & (s > 0.76)] = 1
    m[on & (s < 0.04)] = 4
    if lit and f <= 2:
        k = [1.25, 0.92, 0.52][f] * (1.0 - [0.45, 0.85, 1.35][f] * up)
        e = k * (0.60 + 0.60 * seam + 0.5 * np.clip(-ny, 0, 1)) + 0.35 * (n1 - 0.5) * (k > 0.05)
        m[on & (e > 0.40)] = 7
        m[on & (e > 0.62)] = 6
        m[on & (e > 0.98)] = 5
    if f >= 3:
        n3 = vnoise(X, Y, max(4.5, H * 0.34), np.random.default_rng(seed + 31), -0.12 * f, 0)
        m[on & (0.80 * n3 + 0.22 * n1 + 0.10 * (1.0 - np.abs(x / W)) - 0.16 * np.clip(up - 0.4, 0, 1) < [0, 0, 0, 0.12, 0.42, 0.62][f])] = 0
    if f >= 4:
        k = m > 0
        m[k] = 8
        m[k & (s > 0.55)] = 2
        m[k & (s < 0.12)] = 9
    r = np.sqrt(np.clip(1 - (x / (w * 0.47)) ** 2, 0, 1))   # 贴地的底边两头圆上去，越宽的弯得越多：平着一刀切，几堆并着就看得出是一块块摆上去的
    m[y < np.maximum(-1.4 * r, 0.075 * w * (1 - r) - 3.0) - 1.2 * (n1 - 0.5)] = 0
    trim(m)
    im = G.vote(m, w, h, LION, 0.42, edge=None, weight=[1.1, 1, 1, 1, 1.3, 1.1, 1, 1, 1])
    im[~drop_small(im[:, :, 3] > 0, max(4, int(H * 0.25)))] = 0
    im = airy(im, AIR_L[f], gy, H * kh, LION[:2], LION[4:7], max(2.0, H * 0.16))
    if 1 <= f <= 4:   # 泼出去的沙粒
        T = [0.0, 0.09, 0.18, 0.28, 0.40][f]
        for j in range(int(w * [0, 0.40, 0.62, 0.62, 0.36][f])):
            r2 = np.random.default_rng(seed * 97 + j)
            vx, vy = r2.normal(0.45, 0.45) * H * 3.4, H * r2.uniform(3.0, 7.0)
            gx, gyy = int(w / 2 + r2.uniform(-0.4, 0.8) * W + vx * T * 0.5), int(gy - (vy * T - 13.5 * H * T * T) - 2)
            for q in (gx, gx + 1) if j % 3 == 0 else (gx,):
                if 2 <= gx < w - 3 and 2 <= gyy < gy - 1 and not im[gyy, q, 3]:
                    im[gyy, q] = (*LION[0 if f < 3 else 1], 255)
    return im


def trim(m):
    """四周留两格空，免得采到邻格"""
    m[:, :2 * SS] = 0
    m[:, -2 * SS:] = 0
    m[:2 * SS] = 0


def burst(job):
    cell, seed, f = job
    w, h, n = CELLS[cell][2:5]
    md, H, seeds = UPS[cell]
    return smoke(w, h, H, seed, f, n // len(seeds)) if md in "kr" else sand(w, h, H, seed, f, md == "l")


def flat(w, h, sx, sy, rng):
    """横着拉长的值噪声：一道道贴着地走。w、h 按纹素，sx / sy = 一格多宽多高"""
    X, Y = np.meshgrid(np.arange(w) + 0.5, np.arange(h) + 0.5)
    return vnoise(X * sy / sx, Y, sy, rng)


GROUND = {"k": (0.18, 0.40), "l": (0.30, 0.55)}   # 地上那层底色：边上、当中多实。平均叠两层多，再实就是一张黑地毯


def patch(mode, hot, var, stage, cell=""):
    """地上的一块：横着拉开的几绺，边缘毛、没有描边，叠在一起看不出一块一块。四格越来越碎。
    圈里横着用，和雪地的笔触一个走向；扇形、窄道整块转过去用，就顺着沙被推走的方向。原来是一粒粒的碎斑，满地铺开像迷彩布"""
    w, h = CELLS[cell or mode + ("_hot" if hot else "_pit")][2:4]
    rng = np.random.default_rng((7 if mode == "k" else 77) * 100 + (50 if hot else 0) + var + (20 if cell else 0))
    x, y = np.meshgrid((np.arange(w) + 0.5) / w * 2 - 1, (np.arange(h) + 0.5) / h * 2 - 1)
    a = np.arctan2(y, x)
    edge = 0.84 + sum(rng.uniform(0.02, 0.05) * np.sin(k * a + rng.uniform(0, 6.28)) for k in range(2, 7))
    n1, n2 = flat(w, h, 13.0, 3.6, rng), flat(w, h, 5.0, 1.9, rng)
    v = 1.0 - np.hypot(x, y) / edge + 0.52 * (n1 - 0.5) + 0.26 * (n2 - 0.5)
    if hot:   # 烧着的一洼：边不分瓣，几块挨着就连成一片
        v = 0.92 - np.hypot(x, y) ** 1.6 + 1.0 * (flat(w, h, 13.0, 4.4, rng) - 0.5) + 0.7 * (n2 - 0.5)
    v[[0, -1], :] = -9
    v[:, [0, -1]] = -9
    th = [0.0, 0.22, 0.42, 0.62][stage]
    on = v > th
    im = np.zeros((h, w, 4), np.uint8)
    t = 0.74 * flat(w, h, 34.0, 3.6, rng) + 0.26 * flat(w, h, 14.0, 2.2, rng)   # 纹路要长、浓淡差要小：短了、深了，转着铺开就像一地木屑
    t = (t - t.mean()) / max(1e-6, t.std())
    if mode == "k":
        cols = [(255, 210, 128), (250, 118, 46), (196, 40, 24), (104, 18, 16)] if hot else [(58, 42, 45), (46, 32, 37), (76, 58, 59), (150, 46, 30)]
    else:   # 金沙凉下来的两档靠近沙色：再深就像地上落了叶子
        cols = [(255, 240, 172), (255, 212, 96), (246, 176, 66), (228, 158, 76)] if hot else [(214, 176, 108), (201, 162, 96), (228, 194, 130)]
    if hot:   # 亮暗跟着横纹走、边上暗一点，后两格只剩暗的；按离自己中心多远来分，一块就是一个圆饼
        q = t - 0.9 * np.clip(0.10 - (v - th), 0, 0.1) / 0.1
        a0, a1, a2 = [(0.25, -1.15, -9), (1.35, -0.35, -1.5), (9, 1.05, -0.55), (9, 9, 0.75)][stage]
        lv = np.where(q > a0, 0, np.where(q > a1, 1, np.where(q > a2, 2, 3)))
    else:
        lv = np.where(t > 1.05, 2, np.where(t < -0.85, 1, 0))
        if mode == "k":   # 焦土里零星几丝暗红
            lv = np.where((np.abs(t - 0.35) < 0.05) & (v > 0.4) & (n2 > 0.55), 3, lv)
    for i, c in enumerate(cols):
        im[on & (lv == i)] = (*c, 255)
    # 底色要看得见地面；边上更淡，叠着的地方自然深一点。不走网点：几层叠着就成了纱窗
    k = np.clip((v - th) / 0.34, 0.0, 1.0)
    if hot:
        al = 0.55 + 0.45 * np.clip(k * 2.2, 0.0, 1.0) - 0.18 * (lv == 3)
    else:
        a0, a1 = GROUND[mode]
        al = np.where(lv == 3, 0.8, (a0 + (a1 - a0) * k) * np.where(lv == 1, 1.12, np.where(lv == 2, 0.9, 1.0)))
    im[:, :, 3] = np.where(on, np.round(np.round(np.clip(al, 0, 1) * 6) / 6 * 255.0), 0)
    im[im[:, :, 3] == 0] = 0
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
    """粗光柱：不是一整条，是几股光并着，中间一股白、边上几股金、越往外越细越稀、越透（光不能画得像根柱子）。上下能接"""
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
        im[a] = [(255, 252, 236, 255), (255, 216, 98, 225), (242, 156, 44, 150)][min(2, lv + (1 if f >= 4 else 0))]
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


def lane():
    """窄道的实底：贴着地、顺着道走的长绺，像烟灰和沙被拖过去；浓淡分四档，边上带颗粒，和扇形、圈里撒的墨团一个质感。
    原来窄道也撒墨团，26 像素一格，一团就占满整条宽，缩小看是一格格拼起来的；划痕太密又像木板"""
    w, h = LANE_SIZE
    rng = np.random.default_rng(7)
    Y, X = np.mgrid[0:h, 0:w].astype(float)
    y = Y + 3.0 * np.sin(X / 47.0) + 1.6 * np.sin(X / 21.0 + 1.0)
    n = 0.6 * vnoise(X * 0.1, y, 8.0, rng) + 0.4 * vnoise(X * 0.083, y, 4.0, rng)
    n = (n - n.mean()) / n.std() + 0.9 * (rng.random((h, w // 2)).repeat(2, axis=1) - 0.5)
    return np.array([0.34, 0.54, 0.72, 0.9])[np.digitize(n, [-0.9, -0.1, 0.9])]


def wash():
    """扇形、圈、沙漏的实底：一层匀匀的薄灰，大片大片轻微的浓淡，零星几道拖过去的痕。横着铺，和雪地的笔触一个走向；扇形整块转过去用。
    原来撒墨团，26 像素一格，缩小看是一格格的豹纹斑；换成窄道那种长绺，铺大了又像木纹"""
    w, h = FLOOR
    rng = np.random.default_rng(11)
    Y, X = np.mgrid[0:h, 0:w].astype(float)
    wx = X + 9.0 * vnoise(X, Y, 40.0, rng)
    wy = Y + 12.0 * (vnoise(X, Y, 46.0, rng) - 0.5)
    n = 0.55 * vnoise(wx * 0.5, wy, 22.0, rng) + 0.30 * vnoise(wx * 0.5, wy, 9.9, rng) + 0.15 * vnoise(wx * 0.6, wy, 4.4, rng)
    grain = lambda: rng.random((h, w // 2)).repeat(2, axis=1)
    n = (n - n.mean()) / n.std() + grain() - 0.5
    al = np.array([0.44, 0.56, 0.68])[np.digitize(n, [-0.62, 0.62])]
    for i in range(34):   # 拖痕：长短粗细都不一样，头钝尾尖，越往尾巴越断
        L = rng.choice([14, 22, 34, 52, 78], p=[0.24, 0.28, 0.24, 0.16, 0.08]) * rng.uniform(0.8, 1.2)
        x0, y0 = rng.uniform(-10, w), rng.uniform(4, h - 4)
        th, bow = rng.uniform(0.6, 1.5) + L * 0.012, rng.uniform(-0.06, 0.06)
        s = np.clip((X - x0) / L, 0, 1)
        c = y0 + bow * (X - x0) + 1.6 * np.sin((X - x0) / 13.0 + i)
        t = th * np.minimum(1.0, s * 9.0) ** 0.5 * (1.0 - s) ** 0.6
        al[(np.abs(Y - c) < t) & (grain() > 0.10 + 0.35 * s ** 2)] = 0.82
    return al


def wisp(w, h, seed):
    """一绺贴地的烟 / 沙，头在左：一整条，中段实、两头收尖，尾巴慢慢散掉。返回 明暗、透明度。
    分成几股硬线的那版单看像三道爪痕"""
    rng = np.random.default_rng(seed)
    Y, X = np.mgrid[0:h, 0:w].astype(float) + 0.5
    s = X / w
    ph = rng.uniform(0, 6.28, 2)
    mid = h * 0.5 + h * 0.08 * np.sin(s * 4.0 + ph[0]) * s
    t = h * 0.46 * np.minimum(1.0, s * 3.0) ** 0.8 * (1.0 - s) ** 0.32 * (0.86 + 0.14 * np.sin(s * 9.0 + ph[1]))
    d = 1.0 - (np.abs(Y - mid) / np.maximum(t, 0.05)) ** 1.5
    n1 = vnoise(X * 0.13, Y, 3.6, rng)   # 顺着走的长丝
    n = 0.62 * n1 + 0.38 * vnoise(X * 0.45, Y, 4.6, rng)
    n = (n - n.mean()) / n.std()
    lv = np.digitize(np.where(d <= 0, -1.0, 0.92 * d - 0.75 * s ** 1.4 + 0.24 * n), [0.10, 0.38, 0.64])
    lv = np.where(drop_small(lv > 0, 14), lv, 0)
    lv[[0, -1]] = 0
    lv[:, [0, -1]] = 0
    above = np.vstack([np.zeros((1, w), int), lv[:-1]])
    tone = np.where((above < lv) & (lv >= 2), 1.0, np.where(n1 > 0.62, 0.88, np.where(n1 < 0.38, 0.66, 0.77)))   # 上沿受光
    return tone, np.array([0.0, 0.26, 0.50, 0.76])[lv]


def scar(h, seed):
    """地上的一道干笔触，四格一条命：当中实、边上起毛，一段重一段轻，越来越碎。只有透明度，颜色画的时候染。
    原来鞭梢的焦痕、友伴的爪痕都用直线段拼，断口齐、颜色实，像地上搁着几截棍子"""
    rng = np.random.default_rng(seed)
    w = WASH_SIZE[0]
    Y, X = np.mgrid[0:h, 0:w].astype(float) + 0.5
    t = np.abs(Y - h * 0.5) / (h * 0.5 - 1.0)
    fib = vnoise(X * 0.10, Y, 1.5, rng)          # 顺着走的丝
    clump = vnoise(X * 0.62, Y * 0.5, 9.0, rng)  # 一段重一段轻
    f = 1.05 - 0.85 * t ** 2.2 + 0.75 * (fib - 0.5) + 0.6 * (clump - 0.5) + 0.16 * (rng.random((h, w // 2)).repeat(2, axis=1) - 0.5)
    out = []
    for gone in (0.0, 0.2, 0.42, 0.62):
        lv = np.digitize(f - gone * (1.0 + 0.5 * (clump < 0.5)), [0.34, 0.56, 0.82])
        lv = np.where(drop_small(lv > 0, 4), lv, 0)
        lv[[0, -1]] = 0
        out.append(np.array([0.0, 0.34, 0.6, 0.86])[lv])
    return out


def flow(seed):
    """流沙河：河底一层、上头的亮沙一层，横着首尾相接。返回 (河底明暗, 河底透明度), 亮沙透明度"""
    w, h, loop = WASH_SIZE[0], FLOW[1], FLOW[2]
    rng = np.random.default_rng(seed)
    Y, X = np.mgrid[0:h, 0:w].astype(float) + 0.5

    def loopnoise(x, y, sx, sy):
        nx = max(1, round(loop / sx))
        g = rng.random((int(h / sy) + 4, nx))
        x, y = (x % loop) / loop * nx, np.clip(y / sy, 0.0, g.shape[0] - 1.001)
        xi, yi = x.astype(int), y.astype(int)
        u, v = x - xi, y - yi
        u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
        x2 = (xi + 1) % nx
        return (g[yi, xi] * (1 - u) + g[yi, x2] * u) * (1 - v) + (g[yi + 1, xi] * (1 - u) + g[yi + 1, x2] * u) * v

    t = np.abs(Y - h / 2) / (h / 2 - 2.0)                 # 0 河心、1 判定边
    bow = X + 9.0 * t ** 2                                 # 河心流得快：横着的纹往下游鼓
    wob = 5.2 * (loopnoise(X, Y, 42.0, 60.0) - 0.5)
    n = 0.55 * loopnoise(bow, Y + wob + 3.0, 40.0, 2.2) + 0.25 * loopnoise(bow, Y + wob + 3.0, 17.0, 3.4) + 0.2 * loopnoise(bow, Y * 0.6, 23.0, 9.0)
    n = (n - n.mean()) / n.std()
    body = 1.0 - np.clip((t - 0.5) / 0.5, 0, 1) ** 1.4     # 靠边薄
    lv = np.digitize(np.where(t > 1.0, -9.0, 0.9 * body + 0.2 * n), [0.2, 0.56, 0.84])
    lv = np.where(drop_small(lv > 0, 10), lv, 0)
    tone = np.array([0.6, 0.78, 0.9, 1.0])[np.digitize(n, [-0.75, 0.15, 1.0])]
    top = np.zeros((h, w))
    k = 0
    while k < 44:   # 一道道长短不一的浪头：顺着流、两头收尖，河心多、靠边少
        o = rng.normal(0, 0.42)
        if abs(o) > 0.84:
            continue
        k += 1
        ln = int(rng.choice([12, 18, 26, 40, 58], p=[.26, .26, .22, .16, .10]))
        x0, y0, amp, ph = rng.uniform(0, loop), h / 2 + o * (h / 2 - 3), rng.uniform(-1.6, 1.6), rng.uniform(0, 6.28)
        thick, a = 1.0 if ln < 20 else rng.choice([1.0, 1.6, 2.2]), rng.choice([0.5, 0.75, 0.95])
        for i in range(ln):
            f = i / ln
            hw = thick * min(1.0, 5 * f, 3.2 * (1 - f))
            if hw <= 0.35:
                continue
            y = y0 + amp * np.sin(f * 3.0 + ph)
            a0, a1 = int(np.floor(y - hw / 2 + 0.5)), int(np.floor(y + hw / 2 + 0.5)) + (1 if hw < 1 else 0)
            q = top[max(1, a0):min(h - 1, max(a1, a0 + 1)), int(x0 + i) % loop]
            q[:] = np.maximum(q, a if f < 0.8 else a * 0.6)
    top[:, loop:] = top[:, :w - loop]
    return (tone, np.array([0.0, 0.26, 0.46, 0.64])[lv]), top


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--preview", default="", help="另存一张 3 倍放大的预览")
    args = ap.parse_args()
    jobs, at = [], []
    for cell, (md, H, seeds) in UPS.items():
        n = CELLS[cell][4] // len(seeds)
        for v, sd in enumerate(seeds):
            for f in range(n):
                jobs.append((cell, sd, f))
                at.append((cell, v * n + f))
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
    assert len(np.unique(sheet[:, :, 3])) <= 9   # 透明度只有几档
    Image.fromarray(sheet, "RGBA").save(OUT, optimize=True)
    print("land.png %d×%d，%d KB" % (*SIZE, os.path.getsize(OUT) // 1024))
    im = np.full((LANE_SIZE[1], LANE_SIZE[0], 4), 255, np.uint8)
    im[:, :, 3] = np.round(lane() * 255.0)
    Image.fromarray(im, "RGBA").save(LANE, optimize=True)
    print("lane.png %d×%d，%d KB" % (*LANE_SIZE, os.path.getsize(LANE) // 1024))
    im = np.zeros((WASH_SIZE[1], WASH_SIZE[0], 4), np.uint8)
    im[:FLOOR[1], :, :3] = 255
    im[:FLOOR[1], :, 3] = np.round(wash() * 255.0)
    for (y, w, h, n), seeds in zip(WISP, ([1, 2, 4, 6], [23, 24, 25, 26, 27, 29, 30, 32])):
        assert w * n <= WASH_SIZE[0] and y + h <= WASH_SIZE[1] and len(seeds) == n
        for i, sd in enumerate(seeds):
            tone, al = wisp(w, h, sd)
            t = im[y:y + h, i * w:(i + 1) * w]
            t[:, :, :3] = np.round(tone * 255.0)[:, :, None]
            t[:, :, 3] = np.round(al * 255.0)
            t[t[:, :, 3] == 0] = 0
    for (y, h, n), sd in zip(SCAR, (5, 9)):
        for i, al in enumerate(scar(h, sd)[:n]):
            im[y + h * i:y + h * (i + 1), :, :3] = 255
            im[y + h * i:y + h * (i + 1), :, 3] = np.round(al * 255.0)
    y, h, _ = FLOW
    (tone, al), top = flow(12)
    im[y:y + h, :, :3] = np.round(tone * 255.0)[:, :, None]
    im[y:y + h, :, 3] = np.round(al * 255.0)
    im[y + h:y + 2 * h, :, :3] = 255
    im[y + h:y + 2 * h, :, 3] = np.round(top * 255.0)
    Image.fromarray(im, "RGBA").save(WASH, optimize=True)
    print("wash.png %d×%d，%d KB" % (*WASH_SIZE, os.path.getsize(WASH) // 1024))
    if args.preview:
        im = Image.new("RGBA", SIZE, (160, 156, 152, 255))
        im.alpha_composite(Image.fromarray(sheet, "RGBA"))
        im.resize((im.width * 3, im.height * 3), Image.NEAREST).convert("RGB").save(args.preview)
    if os.path.exists(GD):
        src = open(GD, encoding="utf-8").read()
        for name, v in CELLS.items():
            m = re.search(r'"%s": \[([\d, ]+)\]' % name, src)
            assert m and [int(q) for q in m.group(1).split(",")] == v, "twin_land.gd 的 CELLS 里 %s 该是 %s" % (name, v)
        src = open(os.path.join(os.path.dirname(GD), "twin_canon.gd"), encoding="utf-8").read()
        assert "const WISP := %s" % WISP in src and "const SCAR := %s" % SCAR in src and "const WASH_SIZE := Vector2%s" % (WASH_SIZE,) in src, "twin_canon.gd 的 WISP / SCAR / WASH_SIZE 对不上"
        src = open(os.path.join(os.path.dirname(GD), "twin_warn.gd"), encoding="utf-8").read()
        assert "const WASH_SIZE := Vector2%s" % (WASH_SIZE,) in src and "const FLOOR := Vector2%s" % (FLOOR,) in src, "twin_warn.gd 的 FLOOR / WASH_SIZE 对不上"
        src = open(os.path.join(os.path.dirname(GD), "twin_river.gd"), encoding="utf-8").read()
        assert "const FLOW := %s" % FLOW in src, "twin_river.gd 的 FLOW 对不上"


if __name__ == "__main__":
    main()
