# -*- coding: utf-8 -*-
"""水月的海床（docs/458，旋钮 render/ds_seabed，缺省关）：程序生成，不用外部素材，固定种子、重跑结果一样。

出三张图：
  ds_bed    768×768，四边能接上，不透明 —— 地面主体：大片平沙，隔一段才有一处波浪边的岩台或洼地，几片沙纹，石头边上长一点苔
  ds_mat    512×512，四边能接上，透明底 —— 盖在上面的一层：零星几丛贴地的短海草、几撮碎石。和 ds_bed 大小不同，叠起来要走很远才重复
  ds_wreck  5 张 144×144 横排 —— 零星的贴花：半埋的肋骨、半埋的石板残片（游戏里几屏才碰见一处）

原作依据（PRTS 关卡地图，只看图、没用原图像素；地址 https://torappu.prts.wiki/assets/map_preview/<编号>.png）：
  岩台：第五、六层台子外面那圈波浪边、一层压一层往下沉的岩床      ro2_n_5_1 、 ro2_n_6_1
  苔绿：第三、四层石头边沿和洼处的黄绿色苔                          ro2_n_3_4 、 ro2_n_4_2
  肋骨：第三、四层两侧立着的白色大肋骨                              ro2_n_3_4 、 ro2_n_4_5
  石板：第一、二层伊比利亚铺地的残片                                ro2_n_1_3 、 ro2_n_2_4
用户 12-26：「海床不要显得太过于拥挤」——岩台、沙纹、苔、海草、碎石都减到原来的两三成，藤壶（成撮的小圆孔）整个去掉。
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
ROCK = np.array([(6, 15, 23), (11, 24, 34), (17, 35, 46), (25, 47, 58), (33, 57, 69), (42, 68, 80), (58, 88, 98)], np.uint8)
# 沙：比岩石暖一点、灰一点
SAND = np.array([(14, 32, 40), (20, 41, 50), (26, 50, 59), (32, 58, 67), (39, 67, 76), (50, 80, 88)], np.uint8)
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


STEP = 8                   # 一级岩台几格高
LEV = 2                    # 几级


def seabed():
    H = rank(fbm(11, (380, 180, 80, 30), sx=1.5))
    lv = np.digitize(H, (0.10, 0.88))                            # 0 洼地（暗），1 平地，2 高出来的岩台
    silt = rank(fbm(41, (300, 130, 50), sx=1.6))              # 沙：名次高的地方有沙，把岩台盖住
    tone = fbm(71, (60, 26, 12))
    fine = pn(77, 7)
    im = np.zeros((N, N, 3), np.uint8)
    zlv = np.zeros((N, N), int)                                  # 这一格最后画的是第几级
    top = np.ones((N, N), bool)                                  # 是台面还是立面
    base = 1.35 + tone * 1.9
    idx = np.clip(base, 0, 5)
    def rockpaint(m, v):
        im[m] = ROCK[np.clip(np.round(v[m]).astype(int), 0, 6)]
    rockpaint(np.ones((N, N), bool), np.where(tone > 0.50, 3, 2))
    cols = pn(83, 9, sx=0.5)                                     # 立面上的竖纹
    for l in range(1, LEV + 1):
        m = smooth(lv >= l, 7)
        up = sh(m, -l * STEP)
        prev = up.copy()
        # 台脚：贴着立面最暗，往左下一层层淡出去
        for d in range(12, 0, -1):
            s = sh(up, STEP + d, -(d + 1) // 2) & ~up & ~(sh(up, STEP) & ~up)
            k = 0 if d <= 4 else 1
            if d > 8:
                s &= fine > 0.45
            im[s] = np.minimum(im[s], ROCK[k])
        for d in range(STEP, 0, -1):                             # 立面：越往下越暗，带竖纹
            f = sh(up, d) & ~up
            v = np.where(cols > 0.60, 2, 1) + (1 if d <= 2 else 0) - (1 if d >= STEP - 1 else 0) + (1 if l == LEV else 0)
            im[f] = ROCK[np.clip(v, 0, 6)][f]
            top[f] = False
            zlv[f] = l
        v = l + 1.75 + (tone > 0.56).astype(float) + ((tone > 0.44) & (fine > 0.80)).astype(float) * 0.0
        im[up] = ROCK[np.clip(np.floor(v).astype(int), 0, 5)][up]
        top[up] = True
        zlv[up] = l
        lip = up & ~sh(up, -1)                                   # 朝镜头那条棱：受光一线，断断续续
        im[lip & (cols > 0.28)] = ROCK[min(6, l + 3)]
        im[lip & (cols <= 0.28)] = ROCK[min(6, l + 2)]
        rl = up & ~sh(up, 0, -1) & ~lip                          # 右边沿迎光
        im[rl] = ROCK[min(6, l + 3)]
        bk = up & (~sh(up, 1) | ~sh(up, 0, 1)) & ~lip & ~rl      # 后沿、左沿：压一档
        im[bk] = ROCK[l + 1]
    # 裂纹：沿噪声的等值线走，只留一段段，不成网
    cr = np.zeros((N, N), bool)
    for s, t in ((91, 0.5), (95, 0.47)):
        n = pn(s, 74) * 0.7 + pn(s + 1, 24) * 0.3
        edge = (n > t) & ~(sh(n, 1) > t) | (n > t) & ~(sh(n, 0, 1) > t)
        cr |= edge & (pn(s + 2, 60) > 0.80)
    cr &= top & sh(top, 2) & sh(top, -2)
    im[sh(cr, 1) & top] = np.minimum(255, im[sh(cr, 1) & top].astype(int) * 1.16).astype(np.uint8)
    im[cr] = ROCK[0]

    # 沙：漫在低处和台面上，把一部分台沿埋掉。边缘是整齐的一摊摊，外沿一线暗
    cover = silt + (0.13 * (zlv == 1) - 0.06 * (zlv == 0) - 0.10 * (zlv == 2)) - (~top) * 0.14
    sd = smooth(smooth(cover > 0.24, 9), 6)
    lum = 1.3 + tone * 1.9 + (zlv - 1) * 0.55
    im2 = SAND[np.clip(np.round(lum).astype(int), 0, 4)]
    # 沙纹：近横向的一道道波峰，跟着水流弯，两头收细、断开；每道 = 一线亮 + 下面一两格暗
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float64)
    warp = (pn(101, 150) - 0.5) * 5.2 + (pn(102, 62) - 0.5) * 1.7 + (pn(103, 26) - 0.5) * 0.5
    ph = yy * 54.0 / N + xx * 9.0 / N + warp
    fr = ph - np.floor(ph)
    q = np.floor(ph)
    qa = sh(q, 1)
    qa[0] -= 54                                                  # 顶边接的是上一张的底边，相位差正好 54 道
    crest = q != qa
    amp = rank(fbm(111, (150, 60, 24), sx=1.4))                  # 哪里纹路深、哪里平
    brk = pn(113, 20, sx=1.8)
    on = (amp > 0.74) & (brk > 0.60 - (amp - 0.74) * 1.2)       # 只有几片地方有沙纹，其余是平的
    c1 = crest & on
    lumi = np.clip(np.round(lum).astype(int), 0, 4)
    def bump(m, k):
        im2[m] = SAND[np.clip(lumi[m] + k, 0, 5)]
    bump(sh(c1, 3), -1)
    bump(sh(c1, 2), -1)
    bump(sh(c1, 1), -1)
    bump(sh(c1, -1) & (amp > 0.86), 1)
    bump(c1, 1)
    im[sd] = im2[sd]
    e = sd & ~sh(sd, -1)                                         # 沙的下沿：一线亮、底下一格影子
    im[e] = SAND[4]
    im[sh(sd, 1) & ~sd] = ROCK[1]
    im[sd & ~sh(sd, 1)] = SAND[2]

    # 苔：长在石头台沿往里几格、还有石面的洼处；一丛丛，上面亮下面暗
    lipd = np.zeros((N, N))
    for l in range(1, LEV + 1):
        up = sh(smooth(lv >= l, 7), -l * STEP)
        for d in range(0, 14):
            b = up & ~sh(up, -(d + 1)) & (zlv == l) & top
            lipd[b & (lipd == 0)] = 15 - d
    mz = rank(fbm(131, (170, 70, 30), sx=1.3))
    mt = pn(135, 9) * 0.6 + pn(136, 5) * 0.4
    ms = (mz > 0.66) & (lipd > 0) & (lipd / 15.0 * 0.62 + (mz - 0.66) * 0.7 + (mt - 0.5) * 0.9 > 0.46) & ~sd & top
    ms = solid(ms)
    mv = np.where(mt > 0.62, 2, np.where(mt > 0.40, 1, 0))
    im[ms] = MOSS[mv][ms]
    im[ms & ~sh(ms, 1)] = MOSS[2]
    im[ms & ~sh(ms, 1) & (mt > 0.55)] = MOSS[3]
    im[sh(ms, 1) & ~ms & ~sd] = ROCK[0]
    dr = sh(ms & ~sh(ms, -1), 0)                                 # 从台沿垂下来几格
    for d in range(1, 5):
        g = sh(dr, d) & ~top & (pn(139, 4, sx=0.8) > 0.36 + d * 0.09)
        im[g] = MOSS[max(0, 2 - d // 2)]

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
