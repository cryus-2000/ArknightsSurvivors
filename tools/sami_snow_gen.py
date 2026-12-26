# -*- coding: utf-8 -*-
"""萨米的雪地（docs/458，旋钮 render/sami_snow、render/sami_lake，缺省开）：程序生成，不用外部素材，固定种子、重跑结果一样。

出三张图（game/art/world/sami/）：
  sami_bed    768×768，四边能接上，不透明 —— 地面主体：大片平雪、几道长长的风吹雪坎，雪没盖严的地方露出一摊摊冻土
  sami_slab   3 张 144×144 横排 —— 零星的贴花：从雪里露出一角的石板残片（游戏里几屏才碰见一处）
  sami_lake   3 张 288×288 横排 —— 大片冻湖

原作依据（PRTS 关卡地图，只看图、没用原图像素；地址 https://torappu.prts.wiki/assets/map_preview/<编号>.png）：
  冻土：第一、二层，薄雪没盖严，底下露出灰褐色的冻土              ro3_n_1_1 、 ro3_n_1_3 、 ro3_n_2_1
  石板：第三、四层压着雪的石板，隔几块有一块刻着枝杈纹            ro3_n_3_1 、 ro3_n_4_8
  冻湖：第五层深青冰面、长裂纹                                      ro3_n_5_2 、 ro3_b_4
用户 12-26：「萨米地图的石板感也有点强」——成片铺的石板整个去掉，只留零星残片。
地面是背景：敌人比雪地暗，所以冻土只比雪暗一档，不能暗到把敌人吃掉。主光左上。

用法：py -3.12 tools/sami_snow_gen.py [预览图路径]
"""
import math, os, random, sys
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from ds_seabed_gen import N, OUT, SQ, WH, WW, fbm, pn, rank, save, sh, slabs, solid

SNOW = np.array([(132, 144, 166), (140, 152, 174), (148, 160, 182), (156, 167, 189), (163, 174, 195), (178, 188, 207)], np.uint8)      # 沿用雪地地砖的几档
SOIL = np.array([(94, 99, 113), (108, 111, 124), (117, 120, 132), (126, 129, 141)], np.uint8)
STONE = [(56, 66, 80), (70, 80, 96), (90, 101, 118), (99, 110, 128), (108, 119, 137), (150, 161, 182)]


def bed():
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float64)
    tone = rank(fbm(1011, (260, 110, 48), sx=1.7))
    lv = np.digitize(tone, (0.16, 0.84)) + 1                     # 雪面大块的明暗：三档，边界软
    # 风吹雪坎：往右上斜的长脊，迎光一线亮、背后一条宽宽的淡影，只在几片地方有
    ph = yy * 10.0 / N + xx * 4.0 / N + (pn(1021, 210) - 0.5) * 2.2 + (pn(1022, 80) - 0.5) * 0.7
    q = np.floor(ph)
    fr = ph - q
    amp = rank(fbm(1031, (210, 90, 36), sx=1.6))
    gate = np.clip((amp - 0.52) / 0.22, 0, 1)                    # 0 = 平的，1 = 坎最高；两头自然收细
    im = SNOW[lv].copy()
    w = 0.16 * gate                                              # 影子多宽（占一道的几成）
    s1, s2 = fr < w * 0.42, fr < w
    im[s2 & (gate > 0.05)] = SNOW[np.clip(lv - 1, 0, 5)][s2 & (gate > 0.05)]
    im[s1 & (gate > 0.25)] = SNOW[np.clip(lv - 2, 0, 5)][s1 & (gate > 0.25)]
    c = fr > 1 - 0.035 * gate
    im[c & (gate > 0.12)] = SNOW[np.clip(lv + 1, 0, 5)][c & (gate > 0.12)]
    c = fr > 1 - 0.014 * gate
    im[c & (gate > 0.35)] = SNOW[5]
    # 冻土：雪薄的地方露出来，一摊摊，里头还留着几条雪
    thin = rank(fbm(1041, (230, 100, 42, 18), sx=1.7)) - gate * 0.10
    left = pn(1047, 20, sx=2.4) * 0.65 + pn(1048, 9, sx=1.8) * 0.35
    so = solid(solid((thin > 0.865) & (left < 0.56 + (thin - 0.865) * 2.2)))
    st = fbm(1051, (46, 20, 9))
    v = np.where(st > 0.58, 3, np.where(st > 0.40, 2, 1))
    im[so] = SOIL[v][so]
    for d, k in ((2, 1), (1, 0)):                                # 左上的雪边比冻土高一点，往里落一线影子
        e = so & (~sh(so, d) | ~sh(so, 0, d))
        im[e] = SOIL[k]
    lit = ~so & (sh(so, 1) | sh(so, 0, 1))                       # 右下的雪边迎光
    im[lit] = SNOW[5]
    r = random.Random(61)                                        # 冻土上几颗小石子
    ys, xs = np.nonzero(so & sh(so, 4) & sh(so, -4) & sh(so, 0, 5) & sh(so, 0, -5))
    for _ in range(26):
        i = r.randrange(len(ys)); y, x = ys[i], xs[i]
        for j in range(r.randint(1, 3)):
            x1, y1, w1 = (x + r.randint(-7, 7)) % N, (y + r.randint(-4, 4)) % N, r.choice((2, 3, 4))
            for i2 in range(w1):
                im[y1, (x1 + i2) % N] = SNOW[2 if i2 < w1 / 2 else 0]
                im[(y1 + 1) % N, (x1 + i2 + 1) % N] = SOIL[0]
    return Image.fromarray(np.dstack([im, np.full((N, N), 255, np.uint8)]), "RGBA")


def branch(u, v):
    """枝杈纹：一根主干、两对斜枝"""
    k = (np.abs(u) < 0.055) & (np.abs(v) < 0.66)
    for y0 in (-0.30, 0.14):
        k |= (np.abs(np.abs(u) + (v - y0) - 0.10) < 0.06) & (np.abs(u) < 0.46) & (v < y0 + 0.10)
    return k


def slab_sheet():
    """石板残片：和水月同一套画法换颜色、换刻纹，再左右翻过来（主光左上）；只有一张刻着纹"""
    none = lambda u, v: np.zeros(u.shape, bool)
    out = []
    for i in range(3):
        a = slabs(i, STONE, branch if i == 2 else none)[:, ::-1].copy()
        sh1 = (a[..., 3] > 0) & (a[..., 3] < 255)
        a[sh1, :3] = SNOW[0]                                     # 影子落在雪上，不是黑的
        a[sh1, 3] = 190
        out.append(a)
    return Image.fromarray(np.concatenate(out, 1), "RGBA")


COVW, COVH = 768, 512      # 冻湖用的噪声的周期


def _pnoise(seed, cell, sx=1.0):
    """能平铺的值噪声：cell 是格子大小；sx > 1 = 横着拉长"""
    r = np.random.RandomState(seed)
    ny, nx = COVH // cell, max(1, int(COVW / (cell * sx)))
    g = r.rand(ny, nx)
    yy, xx = np.mgrid[0:COVH, 0:COVW].astype(np.float64)
    fx, fy = xx * nx / COVW, yy * ny / COVH
    ix, iy = fx.astype(int), fy.astype(int)
    tx, ty = fx - ix, fy - iy
    tx, ty = tx * tx * (3 - 2 * tx), ty * ty * (3 - 2 * ty)
    q = lambda a, b: g[a % ny, b % nx]
    return (q(iy, ix) * (1 - tx) + q(iy, ix + 1) * tx) * (1 - ty) + (q(iy + 1, ix) * (1 - tx) + q(iy + 1, ix + 1) * tx) * ty


def _solid(on):
    """去掉单格的毛刺和小洞"""
    k = sum(np.roll(on, (dy, dx), (0, 1)).astype(int) for dy in (-1, 0, 1) for dx in (-1, 0, 1))
    return k >= 5


LAKE = 288                 # 冻湖一张的边长（美术像素）；湖面约 270×190，占一屏的四成宽
ICE = [(32, 60, 80), (42, 72, 94), (56, 88, 110), (78, 110, 132)]     # 湖心深 → 岸边浅
ICE_CR, ICE_CR2 = (118, 148, 168), (22, 46, 64)                          # 裂纹亮线 / 它背光的一侧


def lake(i):
    """一片冻湖：两三个椭圆并起来再用噪声咬出湖湾（岸线不是圆的），湖心深、岸边浅；几条长裂纹从一岸走到另一岸、各走各的不交在一点；
    风把雪吹成横条铺在冰上，靠岸厚、湖心少"""
    rr = np.random.RandomState(900 + i)
    r = random.Random(900 + i)
    L = LAKE
    yy, xx = np.mgrid[0:L, 0:L].astype(np.float64)
    nz = _pnoise(910 + i, 32)[:L, :L] * 0.6 + _pnoise(920 + i, 16)[:L, :L] * 0.28 + _pnoise(930 + i, 8)[:L, :L] * 0.12
    f = np.full((L, L), -9.0)
    lobes = ([(0.40, 0.46, 0.33, 0.20), (0.64, 0.56, 0.29, 0.20)], [(0.36, 0.56, 0.28, 0.19), (0.60, 0.44, 0.34, 0.17), (0.72, 0.60, 0.20, 0.13)],
             [(0.50, 0.42, 0.40, 0.14), (0.42, 0.59, 0.27, 0.18)])[i]
    for cx, cy, a, b in lobes:
        f = np.maximum(f, 1.0 - np.sqrt(((xx / L - cx) / a) ** 2 + ((yy / L - cy) / b) ** 2))
    f = f + (nz - 0.5) * 0.62
    on = _solid(_solid(f > 0.02))
    m = np.zeros((L, L), bool)                          # 只留从中间连得到的那一片
    m[int(lobes[0][1] * L) - 6:int(lobes[0][1] * L) + 6, int(lobes[0][0] * L) - 6:int(lobes[0][0] * L) + 6] = True
    m &= on
    while True:
        g = (m | np.roll(m, 1, 0) | np.roll(m, -1, 0) | np.roll(m, 1, 1) | np.roll(m, -1, 1)) & on
        if (g == m).all():
            break
        m = g
    on = m
    dist = np.zeros((L, L))                             # 离岸几格
    e = on.copy()
    for _ in range(60):
        dist += e
        e = e & np.roll(e, 1, 0) & np.roll(e, -1, 0) & np.roll(e, 1, 1) & np.roll(e, -1, 1)
    dep = 0.5 + np.clip(dist / 80.0, 0, 0.5)
    v = dist + (nz - 0.5) * 60.0
    lv = np.where(v > 38, 0, np.where(v > 17, 1, np.where(v > 6, 2, 3)))
    band = np.sin((xx * 0.55 + yy) / 13.0 + 5.0 * _pnoise(970 + i, 64)[:L, :L]) + (_pnoise(980 + i, 16)[:L, :L] - 0.5) * 1.6
    lv = np.clip(lv + (_solid(band > 1.02)), 0, 3)      # 斜着的几道冰面反光：亮一档，断断续续
    im = np.zeros((L, L, 4), np.uint8)
    im[..., :3] = np.array(ICE, np.uint8)[lv]
    # 裂纹
    cr = np.zeros((L, L), bool)
    def walk(x, y, ang, n, fork):
        for _ in range(n):
            ang += r.uniform(-0.55, 0.55)
            for _ in range(r.randint(7, 17)):
                x += math.cos(ang); y += math.sin(ang) * 0.72
                if not (1 <= x < L - 1 and 1 <= y < L - 1) or not on[int(y), int(x)]:
                    return
                cr[int(y), int(x)] = True
            if fork and r.random() < 0.34:
                walk(x, y, ang + r.choice((-1, 1)) * r.uniform(0.7, 1.2), 2, False)
    ys, xs = np.nonzero(on)
    for c in range(4):
        x = xs.min() + (xs.max() - xs.min()) * (0.16 + 0.22 * c) + r.uniform(-8, 8)
        col = np.nonzero(on[:, int(x)])[0]
        up = c % 2 == 0
        walk(x, (col.min() + 2) if up else (col.max() - 2), (1 if up else -1) * r.uniform(0.7, 1.5) + (0 if up else 0.0), 12, True)
    im[np.roll(cr, 1, 0) & on, :3] = ICE_CR2
    im[cr, :3] = ICE_CR
    # 冰上的积雪：横条，靠岸多
    sn = _pnoise(940 + i, 32, 3.0)[:L, :L] * 0.55 + _pnoise(950 + i, 16, 3.0)[:L, :L] * 0.30 + _pnoise(960 + i, 8, 2.0)[:L, :L] * 0.15
    sw = _solid(sn > 0.42 + (dep - 0.5) * 0.52) & on
    on = on & ~sw                                       # 被雪盖住的地方就是雪地本身（透明），岸线照剩下的冰面重算
    seen = np.zeros((L, L), bool)
    for y0, x0 in zip(*np.nonzero(on)):                 # 去掉零碎的小水洼
        if seen[y0, x0]:
            continue
        st, comp = [(y0, x0)], []
        seen[y0, x0] = True
        while st:
            y, x = st.pop()
            comp.append((y, x))
            for y2, x2 in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
                if 0 <= y2 < L and 0 <= x2 < L and on[y2, x2] and not seen[y2, x2]:
                    seen[y2, x2] = True
                    st.append((y2, x2))
        if len(comp) < 500:
            for y, x in comp:
                on[y, x] = False
    # 岸：主光左上，上岸和左岸的雪坎往冰上落影子，下岸和右岸的雪坎迎光
    ins = np.zeros((L, L), np.uint8)
    for d in (3, 2, 1):
        ins[on & (~np.roll(on, d, 0) | ~np.roll(on, d - 1, 1))] = d
    for d, k in ((3, 0.90), (2, 0.78), (1, 0.66)):
        q = ins == d
        im[q, :3] = (im[q, :3] * k).astype(np.uint8)
    im[..., 3] = np.where(on, 255, 0)
    im[~on, :3] = 0
    im[~on & (np.roll(on, 1, 0) | np.roll(on, 1, 1))] = (178, 188, 207, 255)
    return im


def lakes():
    return Image.fromarray(np.concatenate([lake(i) for i in range(3)], 1), "RGBA")


def preview(path):
    """铺两屏（640×360 美术像素 = 游戏一屏），按地图的染色处理，放大 2 倍"""
    b, sl, lk = (Image.open(os.path.join(OUT, "sami", n + ".png")).convert("RGBA") for n in ("sami_bed", "sami_slab", "sami_lake"))
    S = Image.new("RGB", (1280, 1446))
    for k, (ox, oy) in enumerate(((0, 0), (430, 390))):
        W = Image.new("RGBA", (640, 360))
        for y in range(-oy, 360, N):
            for x in range(-ox, 640, N):
                W.paste(b, (x, y))
        if k:
            t = Image.new("RGBA", W.size); t.paste(lk.crop((0, 0, 288, 288)), (330, 40)); W.alpha_composite(t)
        for i, (x, y) in enumerate(((60, 190), (400, 30)) if k == 0 else ((90, 60),)):
            W.alpha_composite(sl.crop(((i + k * 2) * WW, 0, (i + k * 2) * WW + WW, WH)), (x, y))
        d = np.clip(np.asarray(W.convert("RGB")).astype(np.float32) * np.array((0.83, 1.07, 1.14)) * 0.92, 0, 255).astype(np.uint8)
        S.paste(Image.fromarray(d).resize((1280, 720), 0), (0, k * 726))
    S.save(path)


if __name__ == "__main__":
    for n, f in (("sami_bed", bed), ("sami_slab", slab_sheet), ("sami_lake", lakes)):
        save(f(), os.path.join(OUT, "sami", n + ".png"))
    if len(sys.argv) > 1:
        preview(sys.argv[1])
