# -*- coding: utf-8 -*-
"""水月的海床（docs/458，旋钮 render/ds_seabed，缺省开）：程序生成，不用外部素材，固定种子、重跑结果一样。

出三张图：
  ds_bed    768×768，四边能接上，不透明 —— 地面主体：大片平沙，隔一段才有一处矮岩台，几片沙纹，石头边上长一点苔
  ds_mat    512×512，四边能接上，透明底 —— 盖在上面的一层：零星几丛贴地的短海草、几撮碎石。和 ds_bed 大小不同，叠起来要走很远才重复
  ds_wreck  5 张 144×144 横排 —— 零星的贴花：半埋的肋骨、半埋的石板残片（游戏里几屏才碰见一处）

原作依据（PRTS 关卡地图，只看图、没用原图像素；地址 https://torappu.prts.wiki/assets/map_preview/<编号>.png）：
  岩台：第五、六层台子外面那圈波浪边、一层压一层往下沉的岩床      ro2_n_5_1 、 ro2_n_6_1
  苔绿：第三、四层石头边沿和洼处的黄绿色苔                          ro2_n_3_4 、 ro2_n_4_2
  肋骨：第三、四层两侧立着的白色大肋骨                              ro2_n_3_4 、 ro2_n_4_5
  石板：第一、二层伊比利亚铺地的残片                                ro2_n_1_3 、 ro2_n_2_4
用户 12-26：「海床不要显得太过于拥挤」——岩台、沙纹、苔、海草、碎石都减到原来的两三成，藤壶（成撮的小圆孔）整个去掉。
用户 12-28：「像素感是不是有点弱？跟特效和美术风格不太像」——不再画平涂色块和圆滑曲线：明暗交界是一级级的碎块，面上是短划颗粒，石头有立面、棱和影子，跟山石、角色一个画法。
  台面不画石缝（12-26「太像石板路」），台沿只有 6 格高，免得看着像会挡路。
地面是背景：不比原来的地砖亮多少，彩度交给地图统一压（env_sat 0.4）。主光右上（跟光束一致）。

用法：py -3.12 tools/ds_seabed_gen.py [预览图路径]
"""
import math, os, random, sys
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "art", "world")

SQ = 0.72                  # 扁度：和地面上的圈一致
N = 768

# 岩：由深到浅；最后一档只给台沿那一线
ROCK = np.array([(5, 12, 20), (10, 23, 33), (17, 36, 48), (26, 50, 63), (37, 66, 80), (53, 87, 100), (80, 118, 128)], np.uint8)
# 沙：比岩石暖一点、灰一点
SAND = np.array([(11, 27, 34), (18, 39, 47), (25, 50, 59), (33, 62, 71), (44, 77, 85), (62, 98, 104)], np.uint8)
MOSS = np.array([(13, 36, 30), (22, 50, 34), (36, 66, 38), (56, 86, 48)], np.uint8)
GRASS = np.array([(8, 21, 28), (14, 34, 40), (21, 46, 50), (31, 61, 62), (44, 78, 76)], np.uint8)


_WARP = {}


def _warp(w, h):
    """取噪声前先把坐标推歪（能平铺）：值噪声的格子是横平竖直的，不推歪会露出笔直的边"""
    if (w, h) not in _WARP:
        _WARP[(w, h)] = None                                     # 先占位：算推歪量本身时不推
        k = lambda s: (pn(s, 118, w, h) - 0.5) * 92 + (pn(s + 1, 44, w, h) - 0.5) * 34 + (pn(s + 2, 17, w, h) - 0.5) * 11
        _WARP[(w, h)] = (k(5001), k(5011) * SQ)
    return _WARP[(w, h)]


def pn(seed, cell, w=N, h=N, sx=1.0):
    """能平铺的值噪声；竖着按扁度压，sx > 1 = 横着拉长"""
    r = np.random.RandomState(seed)
    nx, ny = max(2, round(w / (cell * sx))), max(2, round(h / (cell * SQ)))
    g = r.rand(ny, nx)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float64)
    wp = _warp(w, h)
    if wp is not None and cell >= 20:                            # 细碎的一层格子小，看不出直边，不用推
        xx, yy = (xx + wp[0]) % w, (yy + wp[1]) % h
    fx, fy = xx * nx / w, yy * ny / h
    ix, iy = fx.astype(int), fy.astype(int)
    tx, ty = fx - ix, fy - iy
    tx, ty = tx * tx * (3 - 2 * tx), ty * ty * (3 - 2 * ty)
    q = lambda a, b: g[a % ny, b % nx]                           # 首尾同一排格点，四边接得上
    return (q(iy, ix) * (1 - tx) + q(iy, ix + 1) * tx) * (1 - ty) + (q(iy + 1, ix) * (1 - tx) + q(iy + 1, ix + 1) * tx) * ty


def fbm(seed, cells, w=N, h=N, sx=1.0):
    out, a, s = 0.0, 1.0, 0.0
    for i, c in enumerate(cells):
        out = out + pn(seed + i, c, w, h, sx) * a
        s += a
        a *= 0.5
    return out / s


def rank(n):
    """换成 0–1 的名次：阈值就是占地面的几成"""
    o = np.empty(n.size)
    o[np.argsort(n, axis=None, kind="stable")] = np.arange(n.size) / n.size
    return o.reshape(n.shape)


def sh(m, dy, dx=0):
    return np.roll(m, (dy, dx), (0, 1))


def solid(m, k=5):
    return sum(sh(m, dy, dx).astype(int) for dy in (-1, 0, 1) for dx in (-1, 0, 1)) >= k


def smooth(m, r):
    """去掉零碎的小块和细尾巴：每格看周围 (2r+1)² 里过半是什么"""
    a = m.astype(np.float64)
    for ax in (0, 1):
        a = sum(np.roll(a, d, ax) for d in range(-r, r + 1)) / (2 * r + 1)
    return a > 0.5


def soft(seed, scales, w=N, h=N, sx=1.0):
    """能平铺的软噪声，换成 0–1 的名次。白噪声按频率滤出来的，没有格子，边界不会横平竖直。scales = 一层层的团块大小，后一层减半"""
    fy, fx = np.fft.fftfreq(h)[:, None], np.fft.fftfreq(w)[None, :]
    out, a = 0.0, 1.0
    for i, s in enumerate(scales):
        f = np.sqrt((fx * s * sx) ** 2 + (fy * s * SQ) ** 2)
        n = np.fft.ifft2(np.fft.fft2(np.random.RandomState(seed + i).randn(h, w)) * np.exp(-((f - 0.55) / 0.28) ** 2)).real
        out = out + n / n.std() * a
        a *= 0.5
    return rank(out)


def cells(seed, cw, ch, w=N, h=N, metric=0.35):
    """能平铺的碎块：抖动格点按最近归属划分，距离以切比雪夫为主，所以边是一级一级的台阶，像手工点出来的像素团块。
    返回 (每格属于哪块, 块中心 y, 块中心 x, 离块边多远)"""
    r = np.random.RandomState(seed)
    nx, ny = max(3, round(w / cw)), max(3, round(h / ch))
    cw, ch = w / nx, h / ny
    jx, jy = r.rand(ny, nx), r.rand(ny, nx)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    gx, gy = (xx / cw).astype(int), (yy / ch).astype(int)
    d1 = np.full((h, w), 9e9, np.float32)
    d2, idx = d1.copy(), np.zeros((h, w), int)
    for oy in (-1, 0, 1):
        for ox in (-1, 0, 1):
            cx, cy = gx + ox, gy + oy
            ix, iy = cx % nx, cy % ny
            dx = np.abs(xx / cw - (cx + 0.15 + 0.7 * jx[iy, ix]))
            dy = np.abs(yy / ch - (cy + 0.15 + 0.7 * jy[iy, ix]))
            d = np.maximum(dx, dy) + metric * (dx + dy)
            n = d < d1
            d2 = np.where(n, d1, np.minimum(d2, d))
            d1 = np.where(n, d, d1)
            idx = np.where(n, iy * nx + ix, idx)
    k = np.arange(ny * nx)
    return idx, ((k // nx + 0.5) * ch).astype(int) % h, ((k % nx + 0.5) * cw).astype(int) % w, d2 - d1


def mosaic(f, c):
    """整块取块中心的值：平滑的场变成一块一块的"""
    return f[c[1], c[2]][c[0]]


def crnd(seed, c):
    """每块一个随机数"""
    return np.random.RandomState(seed).rand(len(c[1]))[c[0]]


def dashes(im, tone, pal, seed, n, dens, lo=0.35):
    """平地上的颗粒：一小撮一小撮两三格长的短划，比底色深一档或浅一档；浅的底下带一线影子。dens 高的地方多"""
    r = random.Random(seed)
    h, w = tone.shape

    def dash(x, y, m, k):
        for i in range(m):
            y1, x1 = y % h, (x + i) % w
            if tone[y1, x1] >= 0:
                im[y1, x1] = pal[max(0, min(len(pal) - 1, tone[y1, x1] + k))]
    for _ in range(n):
        x, y = r.randrange(w), r.randrange(h)
        if dens[y, x] < lo + r.random() * 0.5:
            continue
        k = r.choice((-1, -1, 1))
        dash(x, y, r.randint(2, 5), k)
        if r.random() < 0.5:
            dash(x + r.randint(-3, 3), y + r.choice((-2, 2)), r.randint(1, 4), k)
        if k == 1:
            dash(x - 1, y + 1, r.randint(2, 4), -1)


def chips(im, free, pal, seed, n, dens, lo, shadow, big=5, light=1):
    """散石：两到六格一块，迎光一角亮、背光一边暗、脚下一线影子。light = 1 主光右上，-1 左上"""
    r = random.Random(seed)
    h, w = free.shape
    for _ in range(n):
        cx, cy = r.randrange(w), r.randrange(h)
        if dens[cy, cx] < lo or not free[cy, cx]:
            continue
        for _ in range(r.randint(1, 5)):
            x, y = cx + r.randint(-13, 13), cy + r.randint(-7, 7)
            a = r.choice((2, 2, 3, 3, 4, big))
            b = max(1, round(a * 0.6))
            if not free[y % h, x % w]:
                continue
            for j in range(b):
                in0, in1 = (1 if j == 0 and a > 2 else 0), (1 if j == b - 1 and a > 3 else 0)
                for i in range(in0, a - in1):
                    u = i / max(1, a - 1) if light > 0 else 1 - i / max(1, a - 1)
                    k = 3 if j == 0 and u >= 0.5 else 2 if j == 0 or u >= 0.6 else 1
                    im[(y + j) % h, (x + i) % w] = pal[k]
            for i in range(a):
                im[(y + b) % h, (x + i - light) % w] = shadow


STEP = 6                   # 岩台一级几格高：矮矮一阶，走得上去；再高就像挡路的东西了
# 岩台：每处几个椭圆并起来 (中心 x, 中心 y, 半宽, 半高)；大的那处有两级
CRAGS = [[(150, 120, 46, 17), (196, 134, 34, 14)], [(560, 232, 58, 20), (618, 214, 42, 20), (520, 246, 26, 10)], [(330, 402, 30, 11)],
         [(92, 520, 34, 13), (62, 508, 22, 10)], [(476, 610, 50, 18), (436, 626, 30, 12)], [(712, 660, 26, 10)]]
CRAG2 = [(596, 214, 36, 13)]


def crag(im, m, lift, c, r1, r2, col):
    """一级岩台：m = 台面往下投到地上的样子，lift = 抬多高。台沿走碎块的边，有棱有角；立面是一根根宽窄高矮不齐的竖棱，和场上的山石一个画法；
    台面是整块粗石，只在台沿边上亮一道、零星几块深浅，不画石缝（一画就成了石板路）"""
    up = sh(m, -lift)
    cr1, cr2, seam = crnd(24, col), crnd(25, col), col[3] < 0.16
    D = np.zeros((N, N), int)                                    # 在台沿下面第几格
    for d in range(STEP + 5, 0, -1):
        D[sh(up, d) & ~up] = d
    colh = STEP - 1 + (cr1 * 5).astype(int)
    face = (D > 0) & (D <= colh)
    foot = (D > 0) & ~face
    for d in range(16, 0, -1):                                   # 脚下的影子往左下拖，外沿碎成块
        s = sh(up, STEP + d, -(d + 1) // 2) & ~up & ~face
        s &= (d < 10) | (r1 > 0.25 + (d - 10) * 0.11)
        im[s] = np.minimum(im[s], SAND[0] if d < 10 else SAND[1])
    im[foot] = ROCK[0]
    tone = 1 + (cr2 > 0.34).astype(int) + (cr2 > 0.74).astype(int) - (D >= colh - 1) - (seam & (D > 1))
    im[face] = ROCK[np.clip(tone, 0, 6)][face]
    k = face & (D <= 1 + (cr1 > 0.55))                           # 竖棱的顶：迎光
    im[k] = ROCK[np.where(cr2 > 0.34, 5, 4)][k]
    e = np.zeros((N, N), int)                                    # 离台沿几格
    for d in range(9, -1, -1):
        e[up & ~sh(up, -(d + 1))] = 10 - d
    tf = 3 + (mosaic(e, c) + r1 * 5 > 9.2).astype(int) - (r1 < 0.10)
    im[up] = ROCK[np.clip(tf, 0, 6)][up]
    q = up & (tf == 4) & ~sh(tf == 4, -1)
    im[sh(q, 1) & up & (r2 > 0.4)] = ROCK[2]
    lip = up & ~sh(up, -1)
    im[lip] = ROCK[np.where(cr1 > 0.30, 6, 5)][lip]
    rl = up & ~sh(up, 0, -1) & ~lip
    im[rl & (r2 > 0.3)] = ROCK[5]
    bk = up & (~sh(up, 1) | ~sh(up, 0, 1)) & ~lip & ~rl
    im[bk] = ROCK[1]
    return up, face, foot, lip, cr1


def blobs(groups, seed):
    """椭圆并起来、再用软噪声咬出进出"""
    yy, xx = np.mgrid[0:N, 0:N]
    f = np.full((N, N), -9.0)
    for x, y, a, b in groups:
        dx, dy = (xx - x + N // 2) % N - N // 2, (yy - y + N // 2) % N - N // 2
        f = np.maximum(f, 1 - np.sqrt((dx / a) ** 2 + (dy / b) ** 2))
    return f + (soft(seed, (46, 20)) - 0.5) * 0.7


def seabed():
    low = soft(41, (330, 150, 60), sx=1.5)
    dens = soft(43, (180, 70), sx=1.4)
    c, c2 = cells(1, 9, 4), cells(2, 5, 2.4)
    r1, r2 = crnd(3, c), crnd(4, c2)
    # 平沙：大片一个色，隔一段深一档或浅一档；交界不是一条圆滑的线，是碎成一块块的
    v = mosaic(low, c) + (r1 - 0.5) * 0.17 + (r2 - 0.5) * 0.06
    t = np.where(v < 0.17, 1, np.where(v > 0.80, 3, 2))
    im = SAND[t].copy()
    for a in (3, 2):                                             # 浅的压着深的：下沿一线影子，上沿断断续续一线亮
        m = t >= a
        e = m & ~sh(m, -1)
        im[sh(e, 1) & ~m & (r2 > 0.22)] = SAND[a - 2]
        im[m & ~sh(m, 1) & (r1 > 0.60)] = SAND[a + 1]
    dashes(im, t, SAND, 7, 3000, dens)

    # 沙纹：几片地方有。一道道短短的波脊，亮一线、底下暗一两格，两头收细、互相错开
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float64)
    warp = (pn(101, 150) - 0.5) * 5.2 + (pn(102, 62) - 0.5) * 1.7
    ph = yy * 64.0 / N + xx * 8.0 / N + warp
    q = np.floor(ph)
    qa = sh(q, 1)
    qa[0] -= 64                                                  # 顶边接的是上一张的底边，相位差正好 64 道
    crest = q != qa
    amp = soft(111, (170, 70), sx=1.4)
    cr = cells(113, 13, 6)
    on = mosaic(amp, cr) + (crnd(114, cr) - 0.5) * 0.34 > 0.86
    c1 = crest & on
    for d, k in ((2, -1), (1, -1), (0, 1)):
        m = sh(c1, d) & (on if d < 2 else sh(on, 0, 2) & on)
        im[m] = SAND[np.clip(t[m] + k, 0, 5)]

    # 岩台
    cb, col = cells(21, 13, 7), cells(23, 4.2, 60)
    f = np.maximum.reduce([blobs(g, 211 + i * 7) for i, g in enumerate(CRAGS)])
    m1 = smooth(mosaic(f, cb) > 0.06, 1)
    m2 = smooth(mosaic(blobs(CRAG2, 291), cb) > 0.06, 1) & sh(m1, -4) & sh(m1, 3)
    up, face, foot, lip, cr1 = crag(im, m1, STEP, c, r1, r2, col)
    u2, f2, g2, l2, _ = crag(im, m2, STEP * 2, c, r1, r2, col)
    dashes(im, np.where((up & ~(f2 | g2)) | u2, 3, -1), ROCK, 9, 5200, np.ones((N, N)))
    rock = up | face | foot | u2 | f2 | g2
    face, lip = (face & ~u2) | f2, (lip & ~(u2 | f2 | g2)) | l2

    # 碎石：台脚堆着一些，别处零星
    near = soft(61, (110, 50)) * 0.75
    for d in range(3, 24, 3):
        near = np.maximum(near, np.where(sh(up, STEP + d, -d // 2) & ~rock, 1.0 - d * 0.012, 0))
    chips(im, ~rock, ROCK[[1, 3, 4, 6]], 63, 900, near, 0.715, SAND[0], 6)

    # 苔：贴着台沿往里几格，一丛丛的团块，上面亮下面暗；从台沿垂下来几格
    ed = np.zeros((N, N))
    tops = (up & ~(f2 | g2)) | u2
    for d in range(12, -1, -1):
        ed[tops & ~sh(tops, -(d + 1))] = 13 - d
    cm = cells(133, 4, 2.6)
    mt = crnd(134, cm)
    ms = tops & (mosaic(soft(131, (150, 60)), cm) > 0.52) & (ed / 13.0 * 0.75 + mt * 0.6 > 0.72)
    im[ms] = MOSS[np.where(mt > 0.72, 2, np.where(mt > 0.35, 1, 0))][ms]
    im[ms & ~sh(ms, 1) & (r2 > 0.3)] = MOSS[3]
    im[sh(ms, 1) & ~ms & tops] = ROCK[1]
    dr = ms & lip
    for d in range(1, 7):
        g = sh(dr, d) & face & (cr1 > 0.18 + d * 0.12)
        im[g] = MOSS[2 if d < 3 else 1]

    return Image.fromarray(np.dstack([im, np.full((N, N), 255, np.uint8)]), "RGBA")


def mat():
    """贴地的短海草 + 碎石贝片（512×512，透明底）"""
    M = 512
    im = np.zeros((M, M, 4), np.uint8)
    z = rank(fbm(201, (84, 38, 17), M, M, 1.5))
    cl = pn(207, 11, M, M)                                       # 一丛一丛：丛和丛之间露出沙
    r = random.Random(23)
    def px(x, y, c, a=255):
        im[y % M, x % M] = (*[int(v) for v in c], a)
    lean = pn(205, 130, M, M)
    pts = []
    for y in range(0, M, 3):
        for x in range(0, M, 3):
            x1, y1 = (x + r.randint(-1, 1)) % M, (y + r.randint(-1, 1)) % M
            d = z[y1, x1] - 0.955
            if d > 0 and cl[y1, x1] > 0.52 - d * 2.2 and r.random() < 0.45 + d * 5:
                pts.append((y1, x1, d))
    g = np.zeros((M, M), bool)
    for y, x, d in pts:
        g[y, x] = True
    g = solid(sum(sh(g, dy, dx).astype(int) for dy in (-1, 0, 1) for dx in (-2, -1, 0, 1, 2)) > 0)
    im[g] = (*[int(v) for v in GRASS[0]], 120)                   # 草根底下一层半透明的影子
    for y, x, d in sorted(pts):                                  # 从远到近一根根盖
        h = r.randint(3, 6) + (3 if d > 0.05 else 0)
        s = (lean[y, x] - 0.30) * 1.1                            # 被水流压向一边，成片同向
        t = r.random()
        for i in range(h):
            k = i / (h - 1)
            px(x + int(round(s * i * (0.4 + k))), y - i, GRASS[min(4, (1 if k < 0.4 else 2 if k < 0.8 else 3) + (1 if t > 0.9 and k > 0.5 else 0))])
        px(x - 1, y, GRASS[0], 200)
    # 碎石：一撮三五块，右上亮左下影
    zz = fbm(211, (90, 40), M, M)
    for _ in range(30):
        cx, cy = r.randrange(M), r.randrange(M)
        if zz[cy, cx] < 0.5 or z[cy, cx] > 0.90:
            continue
        for _ in range(r.randint(2, 6)):
            x, y, w = cx + r.randint(-12, 12), cy + r.randint(-7, 7), r.choice((2, 2, 3, 4))
            h = 1 if w < 3 else 2
            for i in range(w):
                for j in range(h):
                    px(x + i, y + j, ROCK[5 if j == 0 and i >= w // 2 else 4 if j == 0 else 3])
                px(x + i - 1, y + h, ROCK[0], 190)
    return Image.fromarray(im, "RGBA")


WW = WH = 144
BONE = [(30, 40, 46), (52, 66, 70), (78, 94, 95), (102, 118, 116)]
SLAB = [(12, 24, 31), (18, 34, 42), (31, 53, 61), (38, 62, 70), (46, 72, 80), (60, 90, 97)]


def disc(im, x, y, w, c, a=255):
    for i in range(w):
        if 0 <= x + i < WW and 0 <= y < WH:
            im[y, x + i] = (*c, a)


def ribs(i):
    """半埋的肋骨：一排月牙形的肋条，粗的一头埋在沙里、往一边弯过去、梢头收尖，中间高两头矮；都贴着地，没有碰撞，走上去不别扭"""
    r = random.Random(300 + i)
    im = np.zeros((WH, WW, 4), np.uint8)
    n = (6, 4)[i]
    bones = []
    for k in range(n):
        t = k / (n - 1)
        x0 = (14, 26)[i] + k * (17, 21)[i] + r.uniform(-2, 2)
        y0 = 86 + (5, -7)[i] * math.sin(t * 2.4) + k * (1.5, -1)[i]
        L = (0.60 + 0.46 * math.sin((t * 0.80 + 0.14) * math.pi)) * (54, 60)[i] * r.uniform(0.94, 1.05)
        cut = 0.50 if k == (4, 1)[i] else 1.0                    # 断了一根
        p = []
        m = int(L * 1.6)
        for s in range(int(m * cut)):
            u = s / m                                            # 从根到梢，角度从朝上慢慢倒向右
            th = 1.72 - 1.55 * u ** 1.25
            x0 += math.cos(th) * 0.74
            y0 -= math.sin(th) * 0.74 * 0.94
            p.append((x0, y0, max(1.0, 6.4 * (1 - u) ** 0.62)))
        bones.append(p)
    a = np.zeros((WH, WW), bool)
    lay = []
    for p in bones:                                              # 每根按截面画：右上亮、左下暗、外侧一线描边
        m = np.zeros((WH, WW), bool)
        val = np.full((WH, WW), -9.0)
        yy, xx = np.mgrid[0:WH, 0:WW]
        for j, (x, y, w) in enumerate(p):
            x1, x2, y1, y2 = int(x - w), int(x + w) + 2, int(y - w), int(y + w) + 2
            sl = (slice(max(0, y1), y2), slice(max(0, x1), x2))
            dx, dy = xx[sl] - x, yy[sl] - y
            q = dx * dx + dy * dy <= (w / 2) ** 2 + 0.3
            m[sl] |= q
            val[sl] = np.where(q, np.maximum(val[sl], (dx * 0.55 - dy * 0.84) / max(1.0, w / 2)), val[sl])
        lay.append((p, m, val))
        a |= m
    im[(sh(a, 2, -3) | sh(a, 3, -5) | sh(a, 1, -2)) & ~a] = (6, 14, 20, 120)
    for p, m, val in lay:
        im[(sh(m, 1) | sh(m, 0, -1)) & ~m] = (*BONE[0], 255)
        c = np.where(val > 0.72, 3, np.where(val > -0.05, 2, 1))
        im[m] = np.dstack([np.array(BONE, np.uint8)[c], np.full((WH, WW), 255, np.uint8)])[m]
        x, y, w = p[0]
        for d in range(5):                                       # 根部堆着沙
            disc(im, int(x) - 8 + d * 2 - (d > 2), int(y) + 3 - d, 17 - d * 4 + (d > 2), tuple(int(v) for v in SAND[(1, 2, 3, 3, 4)[d]]))
    return im


def poly(pts):
    m = np.zeros((WH, WW), bool)
    yy, xx = np.mgrid[0:WH, 0:WW]
    ins = np.zeros((WH, WW), int)
    for (x0, y0), (x1, y1) in zip(pts, pts[1:] + pts[:1]):
        c = (yy >= y0) != (yy >= y1)
        with np.errstate(divide="ignore", invalid="ignore"):
            t = x0 + (yy - y0) * (x1 - x0) / (y1 - y0 if y1 != y0 else 1)
        ins += c & (xx < t)
    return (ins % 2 == 1) | m


def slabs(i, pal=None, carve=None):
    """半埋的石板残片：两三块，各歪各的，一角翘起一角埋进沙里；刻纹只剩一段。pal / carve(u, v) = 换一套颜色和刻纹（萨米）"""
    SLAB = pal if pal is not None else globals()["SLAB"]
    r = random.Random(400 + i)
    im = np.zeros((WH, WW, 4), np.uint8)
    nz = pn(410 + i, 12, 256, 256)[:WH, :WW]
    bury = fbm(420 + i, (60, 26), 256, 256)[:WH, :WW]
    spots = ([(54, 66, 27, -0.32), (98, 84, 18, 0.55)], [(48, 76, 22, 0.42), (88, 60, 25, -0.18), (110, 94, 11, 0.9)], [(72, 72, 30, 0.22)])[i]
    for cx, cy, s, a in spots:
        cs = []
        for k in range(4):                                       # 方石板转个角度，再按扁度压
            t = a + math.pi / 4 + k * math.pi / 2
            q = s * 1.38 * r.uniform(0.84, 1.08)
            cs.append((cx + q * math.cos(t), cy + q * math.sin(t) * SQ))
        k = r.randrange(4)                                       # 敲掉一个角
        p, q = cs[k], cs[(k + 1) % 4]
        o = cs[k - 1]
        cs[k:k + 1] = [(p[0] + (o[0] - p[0]) * 0.38, p[1] + (o[1] - p[1]) * 0.38), (p[0] + (cx - p[0]) * 0.22, p[1] + (cy - p[1]) * 0.22), (p[0] + (q[0] - p[0]) * 0.30, p[1] + (q[1] - p[1]) * 0.30)]
        m = poly(cs)
        yy, xx = np.mgrid[0:WH, 0:WW]
        u = ((xx - cx) * math.cos(a) + (yy - cy) / SQ * math.sin(a)) / s
        v = (-(xx - cx) * math.sin(a) + (yy - cy) / SQ * math.cos(a)) / s
        sunk = (yy - cy) / (s * SQ) * 0.30 - (xx - cx) / s * 0.34 + (bury - 0.5) * 0.9      # 左下那头埋进沙里
        vis = solid(m & (sunk < 0.16))
        sl = np.where(nz > 0.62, 4, np.where(nz > 0.34, 3, 2))
        if carve is None:
            ring = np.abs(np.maximum(np.abs(u), np.abs(v)) - 0.70) < 0.045
            dia = np.abs(np.abs(u) + np.abs(v) - 0.26) < 0.06
        else:
            ring = dia = carve(u, v)
        for d in range(4, 0, -1):
            f = sh(vis, d) & ~vis & sh(m, d) & ~m
            im[f] = (*SLAB[1 if d < 3 else 0], 255)
        for d, al in ((6, 70), (5, 120)):
            f = sh(vis, d, -2) & ~vis & (im[..., 3] == 0) & ~m
            im[f] = (6, 14, 20, al)
        im[vis] = np.dstack([np.array(SLAB, np.uint8)[sl], np.full((WH, WW), 255, np.uint8)])[vis]
        im[vis & (ring | dia) & (nz > 0.36)] = (*SLAB[2], 255)
        im[vis & (ring | dia) & (nz > 0.6)] = (*SLAB[1], 255)
        im[vis & ~sh(m, 1) & (nz > 0.3)] = (*SLAB[5], 255)
        im[vis & ~sh(m, 0, -1)] = (*SLAB[5], 255)
        im[vis & ~sh(m, -1)] = (*SLAB[4], 255)
        ed = vis & m & (~sh(vis, 1) | ~sh(vis, -1) | ~sh(vis, 0, 1)) & sh(m, 1) & sh(m, -1) & sh(m, 0, 1)
        im[ed] = (*SLAB[1], 255)                                 # 沙压上来的边：一线暗
        # 一道裂
        x, y = cx + r.uniform(-0.3, 0.3) * s, cy - s * 0.9
        for _ in range(int(s * 1.7)):
            x += r.uniform(-0.9, 1.1); y += 0.8
            if 0 <= int(y) < WH - 1 and 0 <= int(x) < WW and vis[int(y), int(x)]:
                im[int(y), int(x)] = (*SLAB[0], 255)
    return im


def wreck():
    return Image.fromarray(np.concatenate([ribs(0), ribs(1), slabs(0), slabs(1), slabs(2)], 1), "RGBA")


def save(im, p):
    """颜色不多：存成带透明的调色板 PNG，小一半"""
    a = np.asarray(im)
    u, inv = np.unique(a.reshape(-1, 4), axis=0, return_inverse=True)
    if len(u) <= 256:
        q = Image.fromarray(inv.reshape(a.shape[:2]).astype(np.uint8), "P")
        q.putpalette(u[:, :3].astype(np.uint8).tobytes())
        q.save(p, optimize=True, transparency=bytes(u[:, 3].tolist()))
    else:
        im.save(p, optimize=True)
    print(os.path.relpath(p, OUT), im.size, len(u), "colors", os.path.getsize(p), "bytes")


def preview(path, bed, mt, wk, grade=(1, 1, 1)):
    """铺两屏（640×360 美术像素 = 游戏一屏），按地图的去饱和 / 提亮处理，放大 2 倍"""
    out = []
    for ox, oy in ((0, 0), (420, 380)):
        W = Image.new("RGBA", (640, 360))
        for y in range(-(oy % N), 360, N):
            for x in range(-(ox % N), 640, N):
                W.paste(bed, (x, y))
        for y in range(-(oy % 512), 360, 512):
            for x in range(-(ox % 512), 640, 512):
                a = Image.new("RGBA", (640, 360)); a.paste(mt, (x, y)); W.alpha_composite(a)
        for k, (x, y) in enumerate(((60, 40), (420, 210)) if ox == 0 else ((90, 180), (330, 30), (480, 220))):
            c = (0, 3)[k] if ox == 0 else (2, 1, 4)[k]
            W.alpha_composite(wk.crop((c * WW, 0, c * WW + WW, WH)), (x, y))
        d = np.asarray(W.convert("RGB")).astype(np.float32)
        lu = (d * (0.2126, 0.7152, 0.0722)).sum(2, keepdims=True)
        d = np.clip((lu + (d - lu) * 0.4) * 1.1 * np.array(grade), 0, 255).astype(np.uint8)
        out.append(Image.fromarray(d).resize((1280, 720), 0))
    S = Image.new("RGB", (1280, 1446))
    S.paste(out[0], (0, 0)); S.paste(out[1], (0, 726))
    S.save(path)


if __name__ == "__main__":
    ims = {"ds_bed": seabed(), "ds_mat": mat(), "ds_wreck": wreck()}
    for k, v in ims.items():
        save(v, os.path.join(OUT, "ds", k + ".png"))
    if len(sys.argv) > 1:
        preview(sys.argv[1], ims["ds_bed"], ims["ds_mat"], ims["ds_wreck"])
