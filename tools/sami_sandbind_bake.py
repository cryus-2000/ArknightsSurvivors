# -*- coding: utf-8 -*-
"""萨米结局四沙尘暴里的「积沙」「沙埋」贴图（docs/448 §10.16；画法在 themes/sami/mech/sand_bind.gd）。

全是代码画的，没有外部素材；光从左上来，风从左往右。颜色比圈边的沙团（tools/sami_sandstorm_bake.py 的 PUFF）两头拉开：
人站在沙幕前面，同一套沙色叠上去就看不出来了，所以受光面提亮，外沿压一道深棕的影子。
1 格 = 2 世界像素。产物 game/art/world/sami/sand_bind.png，512 × 364：
  第 0 行  埋住 · 身后  8 帧循环，每格 64 × 48（脚底在 28, 38）
  第 1 行  埋住 · 身前  8 帧循环
  第 2 行  涌上来       身后 4 帧 + 身前 4 帧
  第 3 行  垮掉吹散     8 帧（不分前后）
  第 4 行  积沙那一圈   8 帧循环，每格 64 × 28（圈心在 32, 15）；画的时候按积了多少切一个扇面
  再往下   积沙往腿上堆 五档各一行、8 帧循环，每格 64 × 24（脚底在 28, 15）；最后一行是五档的身后半
做法：沙堆 = 顶上一条起伏的轮廓、底下贴着地面的半个椭圆，面上是从尖上一股股往下淌的沙（每帧往下 2 格），
盖在人身上的那几格半透明；绕身的沙一粒粒顺风飞；地上那圈 = 一股股短弧，越往后越往外卷。循环的都按 8 帧一个周期，首尾接得上。

用法：py -3.12 tools/sami_sandbind_bake.py [--out <目录>]
"""
import argparse, os
import numpy as np
from PIL import Image
from sami_sandstorm_bake import OUT, noise

CW, CH, FX, FY = 64, 48, 28, 38          # 一格多大、脚底在哪
RW, RH, RX, RY = 64, 28, 32, 15          # 积沙那一行
N = 8
# 暗 → 亮。萨米整屏调色会把红压掉四分之一、把蓝抬一点，画的时候还要乘场景的暖色（sand_bind._col）：
# 这几档是按「进了实机是什么颜色」倒推的（受光面约 200, 158, 108，背光面约 164, 120, 76）
PAL = np.array([(94, 62, 36), (146, 98, 58), (204, 150, 94), (236, 196, 136), (240, 226, 180)], float)
RIM = np.array([52, 34, 22], float)      # 贴地的影子
A = np.array([0.90, 0.94, 0.97, 1.0, 1.0])       # 沙堆各档的透明度
LV = 5                                   # 积沙分几档往上积，每档 8 帧，每格 64 × LH（脚底在 28, LY）
LH, LY = 24, 15
yy, xx = np.mgrid[0:CH, 0:CW].astype(float)
X, Y = xx - FX, yy - FY


def wrapn(h, w, cy, cx, seed):
    """双向无缝的值噪声（−1…1 上下）"""
    n = noise(h, w, cy, cx, np.random.default_rng(seed), True)
    return (n - n.mean()) / n.std()


FLOW = wrapn(64, 16, 2.6, 6.0, 5)        # 一股股往下淌的沙：[绕着尖的方位, 离尖多远]，竖向 16 一个周期，一帧走 2 格
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], float)[np.arange(48)[:, None] % 4, np.arange(64)[None, :] % 4] / 16 + 1 / 32   # 两档之间用网点过渡
EDGE = wrapn(48, 64, 1.0, 5.0, 6)        # 横丝
SOFT = wrapn(48, 64, 3.0, 3.0, 12)       # 明暗交界、轮廓的弯
FINE = np.random.default_rng(9).random((48, 64))


def put(o, m, lv, k=1.0):
    """把一层盖上去：m = 哪些格子，lv = 第几档，k = 再透几成"""
    lv = np.clip(lv, 0, 4).astype(int)
    a = np.where(m, A[lv] * k, 0.0)[..., None]
    over(o, PAL[lv], a)


def over(o, col, a):
    b = o[..., 3:]
    na = a + b * (1 - a)
    c = np.where(na > 0, (col * a + o[..., :3] * b * (1 - a)) / np.maximum(na, 1e-6), 0)
    o[..., :3], o[..., 3:] = c, na


def shade(o, m, a, rim=None):
    """影子：m 往下、往右各露出一格当边，贴地那几行再往背光那边拖出去几格；压在已经画好的东西下面"""
    e = np.zeros_like(m)
    e[1:] |= m[:-1]
    e[:, 1:] |= m[:, :-1]
    e[1:, 1:] |= m[:-1, :-1]
    for i in range(2, 6):
        e[:, i:] |= m[:, :-i] & (Y[:, i:] > i - 5) & (Y[:, i:] < 7 - i * 0.6)
    e &= ~m
    u = np.zeros_like(o)
    if rim is not None:                  # 朝光那边和顶上一道淡边：背后正好是亮沙丘时靠它分开
        l = np.zeros_like(m)
        l[:, :-1] |= rim[:, 1:]
        l[:-1] |= rim[1:]
        u[l & ~m] = (*RIM, a * 0.7)
    u[e] = (*RIM, a)
    over(u, o[..., :3].copy(), o[..., 3:].copy())
    o[:] = u


def curve(pts, x):
    """过这几个点的光滑曲线（单调三次插值，不冲过头）；两头之外 = 端点的值"""
    px, py = np.array([q[0] for q in pts], float), np.array([q[1] for q in pts], float)
    h, d = np.diff(px), np.diff(py) / np.diff(px)
    m = np.concatenate([[d[0]], np.where(d[:-1] * d[1:] > 0, 2 * d[:-1] * d[1:] / np.where(d[:-1] + d[1:] == 0, 1, d[:-1] + d[1:]), 0), [d[-1]]])
    i = np.clip(np.searchsorted(px, x, "right") - 1, 0, len(h) - 1)
    t = np.clip((x - px[i]) / h[i], 0, 1)
    return ((1 + 2 * t) * (1 - t) ** 2 * py[i] + t * (1 - t) ** 2 * h[i] * m[i] + t * t * (3 - 2 * t) * py[i + 1] + t * t * (t - 1) * h[i] * m[i + 1])


TOP = [(-24, 0), (-20, 1.0), (-16, 3.2), (-12, 6.6), (-9, 9.6), (-6, 11.8), (-3, 13.0), (0, 13.4), (3, 13.0), (6, 11.4), (9, 8.8), (12, 6.2), (16, 3.6), (22, 1.9), (34, 0)]   # 圆缓的坡，背风拖长尾
FOOT = [(-24, 0), (-21, 1.6), (-16, 3.8), (-9, 6.0), (0, 7.0), (9, 6.2), (17, 4.2), (25, 2.0), (34, 0)]                                                                                 # 贴地那条边


def heap(o, f, hs, ws, back=False, wear=0.0, lean=0.0, dark=0.45, foot=1.0):
    """沙堆：hs 多高、ws 多宽（1 = 埋住时）；back = 身后露出来的那一点；wear = 被风吹掉几成（从左边先没）；lean = 往背风那边推了几格；foot = 贴地那边往前铺几成。
    上沿几格薄薄盖着，底下的衣服透得出来；背风那边越远越稀。都用网点，不用半透明的渐变"""
    q = X - lean * np.clip(-Y / 15, 0, 1)
    q = np.where(q < 0, q / ws, q / min(ws, 1.06))         # 背风的尾巴不跟着摊宽，免得顶到格子边
    H = np.round(curve(TOP, q) * hs + 0.9 * SOFT[7][None, :] * np.minimum(curve(TOP, q) * hs / 6, 1))
    B = np.round(curve(FOOT, q) * (0.5 + 0.5 * min(1.0, hs * 1.7)) * foot)
    m = (q > -24) & (q < 34) & (H + B > 0)
    if back:
        H = np.round(H * 0.72) + 2 + (hs > 0.5)
        B = -np.round(B * 0.3)
    m &= (Y >= -H) & (Y <= B)
    d = Y + H                                              # 离上沿几格
    v = np.clip(d / np.maximum(H + B, 1), 0, 1)
    # 从尖上一股股往下淌：方位定哪一股，离尖多远定淌到哪
    dx, dy = X - lean + 1.0, Y + 15.0 * hs + 2.0
    rho = np.hypot(dx, dy)
    at = np.round(np.arctan2(dy, dx) / np.pi * 30).astype(int) % 64, np.round(rho - 2 * f).astype(int) % 16
    n = np.clip(FLOW[at], -1.3, 1.3)
    s = dx - 0.18 * np.maximum(dy, 0) + 1.2 * SOFT         # 朝光（负）还是背光
    lv = 4.15 - 2.0 * np.clip((s + 9.0) / 24.0, 0, 1) ** 0.85 - 0.75 * v + 0.40 * n      # 从左到右慢慢暗下去，右坡不能暗到和地面一个色
    lv = np.clip(np.floor(lv + 0.55 * BAYER + 0.45 * FINE), 1, 4)
    lv = np.where((d < 1) & (q < 10), np.where(q < 4, 4, 3), lv)     # 上沿
    if back:
        lv = np.where(d < 1, 3, np.where(q < -3, 2, 1))
    # 薄的地方：盖在人身上的那几格是半透明的，衣服的颜色映得出来；两边的坡和背风那边越远越稀；贴地那条边一段一段地缺
    e = B - Y
    thin = 1.0
    if not back:
        t = np.clip((d + 0.4) / min(6.5, 1.0 + 6.0 * hs), 0, 1)
        on = (np.abs(X - 1) < 8) & (d >= 1)
        thin = np.where(on, np.round(np.clip(0.45 + 0.60 * t + 0.12 * n, 0.45, 1) * 8) / 8, 1.0)
        cov = np.where(d < 1, 0.86, 0.60 + 0.50 * t) + 0.17 * n
        cov = np.maximum(cov * np.clip(1.25 - (q - 6) / 20, 0.3, 1), np.where(np.abs(X) < 9, 0, np.clip(1.3 - (q - 6) / 18, 0, 1)))
        m &= on | (cov > 0.30 * BAYER + 0.45 * FINE + 0.12)       # 稀的地方跟着往下淌的那几股走，不排成一行一行的点
        m &= ~((e < 1) & (EDGE < (0.25 if foot == 1.0 else -0.6))) & ~((e < 2) & (EDGE < -0.75) & (foot == 1.0))
    m &= ~((q > 9) & (EDGE < -1.05 + 0.10 * (q - 9)))
    m &= ~((q > 20) & (EDGE < 0.35))
    if wear > 0:
        m &= wear * 1.75 - 0.6 * (q + 24) / 56 + 0.17 * EDGE < 0.60
    u = np.zeros_like(o)
    put(u, m, lv, thin)
    if dark > 0 and not back:
        shade(u, m & (q < 8), dark, m & (q < 5) & (np.abs(X - 1) > 6))      # 背风的尾巴是散的，不垫影子；贴着人的那一段不描
    over(o, u[..., :3], u[..., 3:])


def gust(o, f, yc, ry, slope, seed, n, back=False, spread=6.0, x0=-17.0, x1=34.0):
    """绕身的风沙：一粒粒顺风飞，过身子那一段往外鼓（前面的往下鼓、后面的往上鼓），越往后越稀越散；yc = 腰在哪"""
    r = np.random.default_rng(seed)
    for i in range(n):
        u = (r.random() + f / N) % 1.0
        x = x0 + (x1 - x0) * u
        b = np.sqrt(max(0.0, 1.0 - (x / 14.0) ** 2))
        y = yc + r.uniform(-0.5, 0.5) * spread * (0.5 + 1.1 * u) + (-ry if back else ry) * b + slope * x
        ln = 1 + int(r.random() < 0.55) + int(r.random() < 0.3 and u > 0.2)
        k = min(1.0, 7.0 * u) * (1.0 - u) ** 0.6
        if k < 0.16:
            continue
        lv = max(1, (4 if r.random() < 0.6 else 3) - int(u > 0.5) - int(u > 0.8) - int(back))
        for j in range(ln):
            a, c = int(round(FX + x)) - j, int(round(FY + y))
            if 0 <= a < o.shape[1] and 0 <= c < o.shape[0]:
                over(o[c:c + 1, a:a + 1], PAL[lv][None, None], np.array([[[min(1.0, 0.45 + 0.75 * k) * (1.0 if j == 0 else 0.6)]]]))


def grains(o, pts):
    """飞起来的沙：[x, y, 几格长, 第几档]"""
    for x, y, n, lv in pts:
        for i in range(int(n)):
            a, b = int(round(FX + x)) - i, int(round(FY + y))
            if 0 <= a < CW and 0 <= b < CH:
                o[b, a] = (*PAL[int(lv)], 1.0 if i == 0 else 0.6)


def back(f):
    o = np.zeros((CH, CW, 4))
    gust(o, f, -17.0, 3.0, -0.05, 11, 16, back=True)
    heap(o, f, 1.0, 1.0, back=True)
    return o


def front(f):
    o = np.zeros((CH, CW, 4))
    heap(o, f, 1.0, 1.0)
    gust(o, f, -15.5, 2.6, -0.10, 29, 30, spread=9.0)
    return o


def level(i, f, bk):
    """积沙：第 i 档，从没过鞋面到齐小腿；身后那半不动，身前 8 帧往下淌"""
    o = np.zeros((CH, CW, 4))
    hs = 0.15 + 0.43 * i / (LV - 1)
    heap(o, f, hs, 0.42 + 0.16 * i / (LV - 1), back=bk, dark=0.3, foot=0.62)      # 收在那一圈沙里面，不盖住它
    if not bk:
        gust(o, f, -14.0 * hs - 1.0, 1.0, -0.06, 50 + i, 3 + 2 * i, spread=3.0 + i)
    return o[FY - LY:FY - LY + LH]


RISE = [(0.80, 0.94, -3.0), (0.96, 0.98, -2.0), (1.24, 1.03, 3.0), (1.07, 1.0, 1.0)]    # 高、宽、往背风那边推：一股沙从左边涌过来，扑过头再落稳
SURGE = [(-15.0, 0.72, 0.5), (-8.0, 0.92, 0.62), None, None]                                 # 涌过来的那股：在哪、多高、多宽


def rise(i, bk):
    hs, ws, lean = RISE[i]
    o = np.zeros((CH, CW, 4))
    if bk:
        gust(o, i, -17.0, 3.0, -0.05, 11, (4, 8, 12, 14)[i], back=True)
        heap(o, i, hs, ws, back=True, lean=lean)
        return o
    heap(o, i, hs, ws, lean=lean)
    if SURGE[i]:
        x, h, k = SURGE[i]
        u = np.zeros_like(o)
        heap(u, i, h, k, dark=0.0)
        u = np.roll(u, int(x), 1)
        u[:, int(x):] = 0
        over(o, u[..., :3], u[..., 3:])
    gust(o, i, -15.5, 2.6, -0.10, 29, (6, 12, 24, 28)[i], spread=9.0)
    r = np.random.default_rng(40 + i)
    g = []
    for s in range((9, 16, 18, 6)[i]):      # 扑上来时带起的沙，都往右飞
        x = r.uniform(-14, 4) + (-4, 2, 9, 14)[i] * r.uniform(0.6, 1.4)
        g.append((x, -(8, 13, 18, 17)[i] * r.uniform(0.72, 1.15), r.integers(1, 4), 3 + (r.random() < 0.5)))
    grains(o, g)
    return o


FALL = [(0.96, 1.04, 0.0), (0.72, 1.14, 0.0), (0.50, 1.22, 0.05), (0.34, 1.26, 0.16), (0.24, 1.29, 0.27), (0.17, 1.31, 0.37), (0.12, 1.32, 0.46), (0.09, 1.32, 0.55)]


def fall(i):
    hs, ws, wear = FALL[i]
    o = np.zeros((CH, CW, 4))
    heap(o, i, hs, ws, back=True, wear=wear)
    heap(o, i, hs, ws, wear=wear, dark=(0.45, 0.42, 0.36, 0.3, 0.2, 0.12, 0.0, 0.0)[i])
    if i < 3:
        gust(o, i, -15.5 + 4.0 * i, 2.6, -0.08, 29, (24, 16, 8)[i], spread=9.0)
    r = np.random.default_rng(77)
    g = []
    for s in range(30):                      # 抖下来的沙：往外抛一下再落，落地以后贴地往右走
        a, vz, d = r.uniform(-1, 1), r.uniform(3.0, 7.5), r.uniform(0.4, 1.0)
        u = i * 0.62
        z = max(0.0, 7.0 + vz * u - 2.1 * u * u)
        if z <= 0.0 and i > 5:
            continue
        x = a * (9 + 5.0 * d * u) + 1.1 * u * u * d
        g.append((x, -z + 4.0 * d, 1 + int(i > 2 and r.random() < 0.6), 2 + int(r.integers(0, 3))))
    if i < 7:
        grains(o, g)
    return o


def ring(f):
    """积沙：贴着地绕脚打转的沙。一股股短弧，头细尾宽、越往后越往外卷，顺时针走；一圈重复 3 段，一帧走 1/8 段，8 帧接上"""
    o = np.zeros((RH, RW, 4))
    r = np.random.default_rng(61)
    st = []
    for lay, n in ((0, 6), (1, 6), (2, 7)):          # 底（暗）→ 身 → 亮沿
        for i in range(n):
            st.append((lay, (i + r.uniform(-0.4, 0.4)) * 120 / n, r.uniform(*((26, 48), (22, 46), (12, 30))[lay]),
                       r.uniform(*((0.94, 1.08), (0.86, 1.02), (0.84, 1.06))[lay]), r.uniform(0.10, 0.34), (2.4, 2.7, 1.0)[lay] * r.uniform(0.6, 1.1)))
    for lay in range(3):
        px = {}
        for l, a0, ln, rad, out, th in st:
            if l != lay:
                continue
            for c in range(3):
                for j in np.arange(0, ln, 0.8):
                    u = j / ln                         # 0 = 尾，1 = 头（顺时针往前走）
                    a = np.radians(a0 + 120 * c + f * 15 + j)
                    ca, sa = np.cos(a), np.sin(a)
                    k = rad + out * (1 - u) ** 2       # 尾巴往外甩
                    t = th * min(1.0, 2.6 * (1 - u)) * min(1.0, 1.8 * u + 0.25)
                    x = RX + 15.0 * k * ca
                    y = RY + 8.0 * k * sa + (1.4, 0.0, -1.1)[lay]
                    for w in range(int(round(y - t / 2)), int(round(y + t / 2)) + (1 if t >= 0.5 else 0)):
                        lv = (1, 3, 4)[lay] - (1 if lay == 1 and (ca > 0.45 or w > y + 0.4) else 0) - (1 if lay == 2 and ca > 0.6 else 0)
                        q = (w, int(round(x)))
                        px[q] = max(px.get(q, 0), lv)
        for (y, x), lv in px.items():
            if 0 <= x < RW and 0 <= y < RH:
                o[y, x] = (*PAL[lv], (0.75, 0.95, 1.0)[lay])
    m = o[..., 3] > 0                                # 朝右那半圈被风撕出横丝
    ln = np.maximum(0, wrapn(RH, RW, 1.0, 5.0, 23)) * 2.6
    for q in range(1, 6):
        src = np.roll(m, q, 1) & (np.roll(ln, q, 1) > q - 0.3) & ~m & (np.arange(RW)[None, :] > RX + 5)
        o[src] = np.concatenate([PAL[np.full(src.sum(), 3 if q < 3 else 2)], np.full((src.sum(), 1), 0.9 - 0.13 * q)], 1)
    for i in range(30):                              # 甩出来的几粒
        a = np.radians(r.uniform(0, 120) + 120 * (i % 3) + f * 15)
        d = r.uniform(1.16, 1.5)
        x, y = int(round(RX + 15.0 * d * np.cos(a))), int(round(RY + 8.0 * d * np.sin(a)))
        if 0 <= x < RW and 0 <= y < RH and o[y, x, 3] == 0:
            o[y, x] = (*PAL[2 + i % 3], 0.85)
    m = o[..., 3] > 0.8
    e = np.zeros_like(m)
    e[1:] = m[:-1]
    e &= o[..., 3] == 0
    o[e] = (*RIM, 0.55)                              # 贴地的影子
    return o


def sheet():
    im = np.zeros((4 * CH + RH + (LV + 1) * LH, N * CW, 4))
    for f in range(N):
        im[0:CH, f * CW:(f + 1) * CW] = back(f)
        im[CH:2 * CH, f * CW:(f + 1) * CW] = front(f)
        im[2 * CH:3 * CH, f * CW:(f + 1) * CW] = rise(f % 4, f < 4)
        im[3 * CH:4 * CH, f * CW:(f + 1) * CW] = fall(f)
        im[4 * CH:4 * CH + RH, f * CW:(f + 1) * CW] = ring(f)
        for i in range(LV):
            im[4 * CH + RH + i * LH:4 * CH + RH + (i + 1) * LH, f * CW:(f + 1) * CW] = level(i, f, False)
        if f < LV:
            im[4 * CH + RH + LV * LH:, f * CW:(f + 1) * CW] = level(f, 0, True)
    o = np.zeros(im.shape, np.uint8)
    o[..., :3] = np.round(im[..., :3])
    o[..., 3] = np.round(im[..., 3] * 255)
    o[o[..., 3] == 0] = 0
    return Image.fromarray(o)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=OUT)
    a = ap.parse_args()
    p = os.path.join(a.out, "sand_bind.png")
    sheet().save(p, optimize=True)
    print(p, os.path.getsize(p), "字节")


if __name__ == "__main__":
    main()
