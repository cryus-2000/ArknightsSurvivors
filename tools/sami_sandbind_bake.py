# -*- coding: utf-8 -*-
"""萨米结局四沙尘暴里的「积沙」「沙埋」贴图（docs/448 §10.16；画法在 themes/sami/mech/sand_bind.gd）。

全是代码画的，没有外部素材；光从左上来，风从左往右。颜色比圈边的沙团（tools/sami_sandstorm_bake.py 的 PUFF）两头拉开：
人站在沙幕前面，同一套沙色叠上去就看不出来了，所以受光面提亮、背光面压深，贴地那边再压一道深棕的影子。
1 格 = 2 世界像素。产物 game/art/world/sami/sand_bind.png，512 × 220：
  第 0 行  埋住 · 身后  8 帧循环，每格 64 × 48（脚底在 28, 38）
  第 1 行  埋住 · 身前  8 帧循环
  第 2 行  涌上来       身后 4 帧 + 身前 4 帧
  第 3 行  垮掉吹散     8 帧（不分前后）
  第 4 行  积沙那一圈   8 帧循环，每格 64 × 28（圈心在 32, 15）；画的时候按积了多少切一个扇面
做法：沙堆 = 顶上一条起伏的轮廓、底下贴着地面的半个椭圆，面上是从尖上一股股往下淌的沙（每帧往下 2 格）；
裹身的风沙 = 三股细沙绕着人的椭圆，左边吹进来、右边撕散吹出去；积沙 = 一股股短弧，越往后越往外卷。
循环的纹理都按 8 帧一个周期平移，首尾接得上。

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
A = np.array([0.62, 0.78, 0.88, 0.95, 1.0])      # 飘着的沙：各档透明度，暗处透一点、亮处是实的
HA = np.array([0.90, 0.94, 0.97, 1.0, 1.0])      # 堆实的沙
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
WIND = wrapn(48, 32, 1.0, 6.0, 8)        # 风里的横丝：横向 32 一个周期，一帧走 4 格
FINE = np.random.default_rng(9).random((48, 64))


def put(o, m, lv, k=1.0, al=None):
    """把一层盖上去：m = 哪些格子，lv = 第几档，al = 各档透明度（缺省 A）"""
    lv = np.clip(lv, 0, 4).astype(int)
    a = np.where(m, (A if al is None else al)[lv] * k, 0.0)[..., None]
    over(o, PAL[lv], a)


def over(o, col, a):
    b = o[..., 3:]
    na = a + b * (1 - a)
    c = np.where(na > 0, (col * a + o[..., :3] * b * (1 - a)) / np.maximum(na, 1e-6), 0)
    o[..., :3], o[..., 3:] = c, na


def shade(o, m, a):
    """影子：m 往下、往右各露出一格当边，贴地那几行再往背光那边拖出去几格；压在已经画好的东西下面"""
    e = np.zeros_like(m)
    e[1:] |= m[:-1]
    e[:, 1:] |= m[:, :-1]
    e[1:, 1:] |= m[:-1, :-1]
    for i in range(2, 6):
        e[:, i:] |= m[:, :-i] & (Y[:, i:] > i - 5) & (Y[:, i:] < 7 - i * 0.6)
    e &= ~m
    u = np.zeros_like(o)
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


TOP = [(-22, 0), (-18, 1.2), (-14, 3.0), (-11, 5.4), (-8.5, 8.8), (-6.5, 12.0), (-4, 14.0), (-1, 14.6), (2, 14.0), (4.5, 12.0), (7, 8.6), (10, 5.6), (14, 3.6), (20, 2.0), (32, 0)]   # 上面陡、裙边缓，背风拖长尾
FOOT = [(-22, 0), (-20, 1.6), (-16, 3.6), (-10, 5.8), (0, 7.0), (8, 6.2), (16, 4.2), (24, 2.0), (32, 0)]                                                                  # 贴地那条边


def heap(o, f, hs, ws, back=False, wear=0.0, lean=0.0, dark=0.6):
    """沙堆：hs 多高、ws 多宽（1 = 埋住时）；back = 身后露出来的那一点；wear = 被风吹掉几成（从左边先没）；lean = 往背风那边推了几格"""
    q = X - lean * np.clip(-Y / 15, 0, 1)
    q = np.where(q < 0, q / ws, q / min(ws, 1.09))         # 背风的尾巴不跟着摊宽，免得顶到格子边
    H = np.round(curve(TOP, q) * hs + 0.7 * SOFT[7][None, :] * np.minimum(curve(TOP, q) * hs / 6, 1))
    B = np.round(curve(FOOT, q) * (0.5 + 0.5 * min(1.0, hs * 1.7)))
    m = (q > -22) & (q < 32) & (H + B > 0)
    if back:
        H = np.round(H * 0.72) + 3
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
    w = np.clip((s + 2.0) / 5.0, 0, 1)
    lv = (1 - w) * (3.8 - 1.2 * v ** 1.2) + w * (2.25 - 0.95 * v) + 0.42 * n
    lv = np.clip(np.floor(lv + 0.55 * BAYER + 0.45 * FINE), 1, 4)
    lv = np.where((d < 1) & (q < 9), np.where(q < 3, 4, 3), lv)      # 上沿
    if back:
        lv = np.where(d < 1, 3, np.where(q < -3, 2, 1))
    # 贴地那条边散成颗粒；背风的尾巴撕成横丝
    e = B - Y
    m &= back | ~((e < 1) & (FINE > 0.55)) & ~((e < 2) & (FINE > 0.82))
    m &= ~((q > 9) & (EDGE < -1.05 + 0.10 * (q - 9)))
    m &= ~((q > 20) & (EDGE < 0.35))
    if wear > 0:
        m &= wear * 1.75 - 0.6 * (q + 22) / 54 + 0.17 * EDGE < 0.60
    u = np.zeros_like(o)
    put(u, m, lv, 1.0, HA)
    if dark > 0 and not back:
        shade(u, m & (q < 14), dark)
    over(o, u[..., :3], u[..., 3:])


def gust(o, f, yc, rx, ry, slope, seed, back=False, thin=0.0):
    """裹身的风沙：三股细沙，yc = 腰在哪、rx / ry = 椭圆；左边吹进来、右边越吹越散"""
    q = np.sqrt(np.clip(1 - (X / rx) ** 2, 0, 1))
    for i, (dy, dr, th, sd) in enumerate(((0.0, 1.0, 1.5, 0), (-2.4, 0.72, 1.0, 11), (2.2, 0.86, 1.0, 23))):
        y0 = yc + dy + (-ry if back else ry) * dr * q + slope * X
        n = WIND[(yy.astype(int) // 2 + seed + sd) % 48, (xx.astype(int) - 4 * f + seed * 7 + sd) % 32]
        far = np.clip((np.abs(X) - rx * 0.7) / np.where(X < 0, 15.0, 27.0), 0, 1)
        m = (np.abs(Y - y0) <= th * 0.5 * (1 - 0.35 * far) + 0.05) & (n > (-0.75 if i == 0 else -0.1) + 2.3 * far + 2.2 * thin) & (far < 1)
        lv = (4 if i == 0 else 3) - (far > 0.45).astype(int) - (n < 0.2).astype(int) - (1 if back else 0)
        put(o, m, lv)


def plume(o, f, y0, x0, k):
    """尖上被风削下来的沙：一截截横丝往右飞，越远越稀越低"""
    r = np.random.default_rng(31)
    for i in range(int(26 * k)):
        u = (r.random() + f / N) % 1.0
        x = x0 + 30.0 * u
        y = y0 + r.uniform(-3.5, 5.0) + 4.0 * u * u
        ln = int(r.integers(1, 4))
        for j in range(ln):
            a, b = int(round(FX + x)) + j, int(round(FY + y))
            if 0 <= a < CW and 0 <= b < CH and o[b, a, 3] < 0.5:
                o[b, a] = (*PAL[4 if u < 0.35 else 3], (1.0 - 0.75 * u) * (0.65 if j == 0 else 1.0))


def grains(o, pts):
    """飞起来的沙：[x, y, 几格长, 第几档]"""
    for x, y, n, lv in pts:
        for i in range(int(n)):
            a, b = int(round(FX + x)) - i, int(round(FY + y))
            if 0 <= a < CW and 0 <= b < CH:
                o[b, a] = (*PAL[int(lv)], 1.0 if i == 0 else 0.6)


def back(f):
    o = np.zeros((CH, CW, 4))
    gust(o, f, -22.0, 13.0, 3.0, -0.05, 11, back=True)
    heap(o, f, 1.0, 1.0, back=True)
    return o


def front(f):
    o = np.zeros((CH, CW, 4))
    heap(o, f, 1.0, 1.0)
    plume(o, f, -13.5, 2.0, 1.0)
    gust(o, f, -19.5, 12.5, 3.4, -0.15, 29)
    return o


RISE = [(0.34, 0.86, -5.0), (0.80, 0.94, -3.0), (1.22, 1.02, 4.0), (1.05, 1.0, 1.0)]    # 高、宽、往背风那边推：一股沙从左边涌过来，扑过头再落稳


def rise(i, bk):
    hs, ws, lean = RISE[i]
    o = np.zeros((CH, CW, 4))
    if bk:
        if i >= 2:
            gust(o, i, -22.0, 13.0, 3.0, -0.05, 11, back=True, thin=0.4 if i == 2 else 0.15)
        heap(o, i, hs, ws, back=True, lean=lean)
        return o
    heap(o, i, hs, ws, lean=lean)
    if i >= 2:
        plume(o, i, -14.0 * hs, 2.0 + lean, 0.6)
        gust(o, i, -19.5, 12.5, 3.4, -0.15, 29, thin=0.4 if i == 2 else 0.15)
    r = np.random.default_rng(40 + i)
    g = []
    for s in range((9, 16, 18, 6)[i]):      # 扑上来时带起的沙，都往右飞
        x = r.uniform(-12, 4) + (0, 2, 9, 14)[i] * r.uniform(0.6, 1.4)
        g.append((x, -(4, 11, 18, 17)[i] * r.uniform(0.72, 1.12), r.integers(1, 4), 3 + (r.random() < 0.5)))
    grains(o, g)
    return o


FALL = [(0.96, 1.05, 0.0), (0.70, 1.16, 0.0), (0.46, 1.25, 0.05), (0.31, 1.30, 0.16), (0.22, 1.33, 0.27), (0.16, 1.35, 0.37), (0.12, 1.36, 0.46), (0.09, 1.36, 0.55)]


def fall(i):
    hs, ws, wear = FALL[i]
    o = np.zeros((CH, CW, 4))
    heap(o, i, hs, ws, back=True, wear=wear)
    heap(o, i, hs, ws, wear=wear, dark=(0.6, 0.55, 0.45, 0.35, 0.25, 0.15, 0.0, 0.0)[i])
    if i < 2:
        gust(o, i, -19.5 + 4.0 * i, 12.5 + 3.0 * i, 3.4, -0.12, 29, thin=(0.3, 0.7)[i])
    r = np.random.default_rng(77)
    g = []
    for s in range(26):                      # 抖下来的沙：往外抛一下再落，落地以后贴地往右走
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
    im = np.zeros((4 * CH + RH, N * CW, 4))
    for f in range(N):
        im[0:CH, f * CW:(f + 1) * CW] = back(f)
        im[CH:2 * CH, f * CW:(f + 1) * CW] = front(f)
        im[2 * CH:3 * CH, f * CW:(f + 1) * CW] = rise(f % 4, f < 4)
        im[3 * CH:4 * CH, f * CW:(f + 1) * CW] = fall(f)
        im[4 * CH:, f * CW:(f + 1) * CW] = ring(f)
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
