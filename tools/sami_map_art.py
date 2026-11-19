# -*- coding: utf-8 -*-
"""萨米主题地图贴图生成（docs/396）：程序画像素图，确定性（固定种子），重跑结果不变。

输出 game/art/world/sami/*.png（1x 源像素，游戏里按 PX=2 放大；地砖 16px → 32 世界像素）。
色板依据 docs/396 §3：底色黑苔原（中性偏橄榄、明度约 0.16，与水月地面同档）、雪是压暗的灰蓝（215–222°，低饱和），
避开冰蓝 / 青蓝 194°、倒计时青 175°（±15°）与意志 Boss 弹的虹光紫 285°。
用法：python tools/sami_map_art.py [--sheet <预览图路径>]
"""
import argparse, os
import numpy as np
from PIL import Image
from scipy import ndimage as ndi

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "art", "world", "sami")

# ---------------------------------------------------------------- 色板（sRGB 0–255）
OUTL = (14, 16, 18)
TUNDRA = [(19, 22, 23), (26, 30, 30), (33, 38, 36), (41, 46, 42)]          # 黑苔原 4 档
MOSS = [(36, 42, 30), (46, 53, 36), (58, 64, 42), (72, 76, 48)]             # 橄榄苔
SNOW = [(120, 128, 144), (146, 153, 168), (170, 177, 190), (190, 196, 207), (210, 214, 222)]  # 灰蓝雪（约 218°，11-20 雪原版提亮；景物顶雪 / 雪堆）
SNOWG = [(132, 144, 166), (148, 160, 182), (163, 174, 195), (178, 188, 207)]  # 雪原地面 4 档（中高明度灰蓝，不用纯白）
SHADE = (104, 114, 134)                                                     # 雪面背光 / 投影的冷灰蓝
ICE = [(24, 30, 40), (31, 38, 50), (40, 48, 62), (56, 64, 80), (78, 86, 102)]  # 冰湖（约 218°，低饱和）
RUST = [(48, 34, 26), (64, 44, 30), (82, 56, 36), (100, 70, 44)]           # 枯草锈褐（约 25°）
BARK = [(22, 19, 18), (32, 27, 24), (44, 37, 32), (58, 49, 41), (72, 62, 52)]  # 树皮暗褐灰
STONE = [(30, 32, 35), (42, 45, 49), (55, 58, 63), (70, 73, 78), (86, 89, 94)]  # 岩石中性灰（微冷）
NEEDLE = [(22, 28, 25), (30, 38, 33), (40, 49, 42)]                        # 针叶墨绿灰
BONE = [(70, 66, 58), (96, 90, 78), (122, 116, 102)]
MUSH = [(70, 30, 28), (98, 44, 36), (124, 64, 50)]                          # 暗砖红菌盖（原作初霜湖泽有红菇）
GLINT_A = [(120, 100, 64), (170, 146, 92)]                                  # 虹光点：暗金
GLINT_B = [(112, 74, 86), (156, 108, 116)]                                  # 虹光点：玫瑰灰
FROSTF = [(150, 154, 162), (186, 189, 196)]                                 # 冰晶花：银白（饱和度 < 0.1）
RUNE = (92, 84, 66)                                                          # 石墙刻痕：暗赭

BAYER4 = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0


def rng(seed):
    return np.random.default_rng(seed)


def canvas(w, h):
    return np.zeros((h, w, 4), np.uint8)


def put(img, mask, col):
    img[mask, 0], img[mask, 1], img[mask, 2] = col[0], col[1], col[2]
    img[mask, 3] = 255


def value_noise(w, h, cell, r, wrap=True):
    gx, gy = -(-w // cell) + 1, -(-h // cell) + 1
    lat = r.random((gy, gx))
    if wrap:
        lat[:, -1] = lat[:, 0]
        lat[-1, :] = lat[0, :]
    ys, xs = np.mgrid[0:h, 0:w] / float(cell)
    x0, y0 = xs.astype(int), ys.astype(int)
    fx, fy = xs - x0, ys - y0
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    a = lat[y0, x0] * (1 - fx) + lat[y0, x0 + 1] * fx
    b = lat[y0 + 1, x0] * (1 - fx) + lat[y0 + 1, x0 + 1] * fx
    return a * (1 - fy) + b * fy


def ramp_index(v, n, dither=0.0, ox=0, oy=0):
    """v 0..1 → 0..n-1；dither > 0 时按 Bayer 抖动（只在档边缘生效）"""
    h, w = v.shape
    th = BAYER4[(np.arange(h)[:, None] + oy) % 4, (np.arange(w)[None, :] + ox) % 4] - 0.5
    return np.clip(np.floor(v * n + th * dither), 0, n - 1).astype(int)


def paint_ramp(img, mask, idx, ramp):
    for i, c in enumerate(ramp):
        put(img, mask & (idx == i), c)


def outline(img, col=OUTL, diag=False):
    a = img[..., 3] > 0
    st = np.ones((3, 3), bool) if diag else ndi.generate_binary_structure(2, 1)
    ring = ndi.binary_dilation(a, st) & ~a
    put(img, ring, col)
    return img


def shade_volume(mask, light=(-0.55, -0.75, 0.55), soft=2.0, height=None):
    """体积受光：距边界的距离当高度，求法线后和光向点乘，返回 0..1"""
    if height is None:
        height = ndi.distance_transform_edt(mask)
        height = np.sqrt(height)
    hs = ndi.gaussian_filter(height.astype(float), soft)
    gy, gx = np.gradient(hs)
    n = np.dstack([-gx, -gy, np.full_like(gx, 0.6)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    L = np.array(light, float)
    L /= np.linalg.norm(L)
    d = (n * L).sum(axis=2)
    return np.clip(d * 0.5 + 0.5, 0, 1), n


def poly_mask(w, h, pts):
    from PIL import ImageDraw
    im = Image.new("L", (w, h), 0)
    ImageDraw.Draw(im).polygon([tuple(p) for p in pts], fill=255)
    return np.array(im) > 0


def line_mask(w, h, segs, width):
    from PIL import ImageDraw
    im = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(im)
    for (a, b), wd in zip(segs, width if isinstance(width, list) else [width] * len(segs)):
        d.line([tuple(a), tuple(b)], fill=255, width=int(wd))
        r = wd / 2.0
        for p in ((a, b) if wd > 1 else ()):
            d.ellipse([p[0] - r + 0.5, p[1] - r + 0.5, p[0] + r - 0.5, p[1] + r - 0.5], fill=255)
    return np.array(im) > 0


def ellipse_mask(w, h, cx, cy, rx, ry):
    ys, xs = np.mgrid[0:h, 0:w]
    return ((xs + 0.5 - cx) / rx) ** 2 + ((ys + 0.5 - cy) / ry) ** 2 <= 1.0


def blob_mask(w, h, cx, cy, rx, ry, r, rough=0.28, cell=6):
    n = value_noise(w, h, cell, r, wrap=False)
    ys, xs = np.mgrid[0:h, 0:w]
    d = np.sqrt(((xs + 0.5 - cx) / rx) ** 2 + ((ys + 0.5 - cy) / ry) ** 2)
    return d + (n - 0.5) * rough * 2 <= 1.0


def snow_cap(img, mask, n, r, thresh=0.35, depth=2, ramp=SNOW):
    """朝上的面（法线 y 分量朝上）和顶边盖一层雪；n = shade_volume 的法线"""
    h, w = mask.shape
    top = mask & ~np.vstack([np.zeros((1, w), bool), mask[:-1]])    # 上方是空的像素
    cap = top.copy()
    for k in range(1, depth):
        cap |= np.vstack([np.zeros((k, w), bool), top[:-k]]) & mask
    up = mask & (n[..., 1] < -thresh)
    noise = value_noise(w, h, 3, r, wrap=False)
    cap = (cap | up) & (noise > 0.25)
    lit = np.clip(0.55 - n[..., 0] * 0.6 + (noise - 0.5) * 0.3, 0, 1)
    idx = ramp_index(lit, len(ramp) - 1) + 1
    idx[top] = np.minimum(idx[top] + 1, len(ramp) - 1)
    for i, c in enumerate(ramp):
        put(img, cap & (idx == i), c)
    return cap


def save(img, name):
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray(img, "RGBA").save(os.path.join(OUT, name + ".png"))
    return name


# ---------------------------------------------------------------- 地砖：黑苔原 4 变体（16px，横排 64×16，可无缝平铺）

def tiles():
    """雪原地砖 4 变体（11-20 用户改方向：雪原打底）：灰蓝雪面 + 极淡的风纹；变体之间四档占比相同，铺开不出棋盘格"""
    W = 16
    img = canvas(W * 4, W)
    for v in range(4):
        r = rng(100 + v)
        t = canvas(W, W)
        n = value_noise(W, W, 4, r) * 0.6 + value_noise(W, W, 8, r) * 0.4
        n = n + (BAYER4[np.arange(W)[:, None] % 4, np.arange(W)[None, :] % 4] - 0.5) * 0.08
        q = np.quantile(n, [0.10, 0.45, 0.88])
        paint_ramp(t, np.ones((W, W), bool), np.digitize(n, q), SNOWG)
        if v == 1:   # 风纹：一道断续的背光细线
            m = line_mask(W, W, [((2, 9), (9, 8)), ((9, 8), (14, 9))], 1) & (r.random((W, W)) < 0.75)
            put(t, m, SNOWG[0])
        if v == 2:   # 露出的碎砂点（暗灰，极少）
            put(t, (np.arange(W)[None, :] == 5) & (np.arange(W)[:, None] == 11), (96, 98, 102))
            put(t, (np.arange(W)[None, :] == 12) & (np.arange(W)[:, None] == 4), (112, 114, 118))
        if v == 3:   # 雪面反光点 + 虹光点（暗金，1 像素）
            put(t, (np.arange(W)[None, :] == 3) & (np.arange(W)[:, None] == 6), SNOW[4])
            put(t, (np.arange(W)[None, :] == 10) & (np.arange(W)[:, None] == 12), GLINT_A[1])
        img[:, v * W:(v + 1) * W] = t
    return save(img, "sami_tiles")


# ---------------------------------------------------------------- 地形块：128px 源（游戏里 256），透明底 + 有机边缘，5 种

def _patch_blob(r, rx=54, ry=48, rough=0.32):
    S = 128
    m = np.zeros((S, S), bool)
    for _ in range(3):
        cx, cy = 64 + r.uniform(-14, 14), 64 + r.uniform(-14, 14)
        m |= blob_mask(S, S, cx, cy, rx * r.uniform(0.65, 1.0), ry * r.uniform(0.65, 1.0), r, rough, cell=10)
    m = ndi.binary_opening(m, iterations=1)
    return m


def _drift_mask(r, cx, cy, rx, ry, rough=0.22):
    """风吹雪堆：横向拉长（风从右往左吹），迎风（右）端圆钝、背风（左）端拖尖"""
    S = 128
    ys, xs = np.mgrid[0:S, 0:S]
    u = (xs + 0.5 - cx) / rx
    taper = np.where(u < 0, 1.0 + u * 0.55, 1.0)          # 背风端变细
    v = (ys + 0.5 - cy) / (ry * np.clip(taper, 0.25, 1.0))
    n = value_noise(S, S, 7, r, wrap=False)
    return u * u + v * v + (n - 0.5) * rough * 2 <= 1.0


def _cast_shadow(img, m, rows=2, alpha=150):
    """雪堆下沿外的投影：比底色更暗的半透明黑"""
    S = m.shape[0]
    sh = np.zeros_like(m)
    for k in range(1, rows + 1):
        sh |= np.vstack([np.zeros((k, S), bool), m[:-k]])
    sh &= ~m
    put(img, sh, SHADE)
    img[sh, 3] = alpha


def patch_drift(seed):
    """雪堆：2–3 条横向风吹雪垄，顶脊亮、下沿背光压暗、下沿外一道投影，顶面横向风痕"""
    S = 128
    r = rng(seed)
    img = canvas(S, S)
    m = np.zeros((S, S), bool)
    for k, cy0 in enumerate((40, 86)):
        cx = 64 + (16 if k == 0 else -12) + r.uniform(-6, 6)
        m |= _drift_mask(r, cx, cy0 + r.uniform(-4, 4), r.uniform(38, 50), r.uniform(11, 15))
    m = ndi.binary_opening(m, iterations=1)
    d = ndi.distance_transform_edt(m)
    hgt = np.sqrt(np.minimum(d, 7)) * 2.0
    sh, nn = shade_volume(m, light=(-0.35, -0.9, 0.45), soft=1.6, height=hgt)
    n = value_noise(S, S, 6, r)
    val = np.clip(-0.15 + 1.15 * sh + (n - 0.5) * 0.15, 0, 1)
    paint_ramp(img, m, ramp_index(val, 5, dither=0.6), SNOW)
    lower = m & ~np.vstack([m[2:], np.zeros((2, S), bool)])     # 最下 2 像素背光
    put(img, lower, SHADE)
    _cast_shadow(img, m, 2, 150)
    for _ in range(9):
        y, x = r.integers(8, 120), r.integers(8, 100)
        L = r.integers(6, 16)
        st = line_mask(S, S, [((x, y), (x + L, y))], 1) & m & (d > 3) & (r.random((S, S)) < 0.8)
        put(img, st, SNOW[4] if r.random() < 0.5 else SNOW[3])
    return img


def patch_scatter(seed):
    """薄雪：苔原上零散的小雪团 + 霜点（面积小，打破大片黑苔原又不铺灰）"""
    S = 128
    r = rng(seed)
    img = canvas(S, S)
    m = np.zeros((S, S), bool)
    for _ in range(11):
        cx, cy = r.uniform(18, 110), r.uniform(18, 110)
        if (cx - 64) ** 2 + (cy - 64) ** 2 > 52 ** 2:
            continue
        m |= _drift_mask(r, cx, cy, r.uniform(6, 13), r.uniform(2.5, 4.5), rough=0.3)
    sh, nn = shade_volume(m, light=(-0.35, -0.9, 0.45), soft=0.8)
    paint_ramp(img, m, ramp_index(np.clip(sh * 0.9, 0, 1), 4, dither=0.5), SNOW[:4])
    _cast_shadow(img, m, 1, 140)
    ys, xs = np.mgrid[0:S, 0:S]
    disk = (xs - 64) ** 2 + (ys - 64) ** 2 < 56 ** 2
    fl = disk & ~m & (value_noise(S, S, 9, r) > 0.55) & (r.random((S, S)) < 0.05)
    put(img, fl, SNOW[1])
    put(img, fl & (r.random((S, S)) < 0.3), SNOW[2])
    return img


def patch_ice(seed):
    S = 128
    r = rng(seed)
    img = canvas(S, S)
    m = _patch_blob(r, 52, 44, rough=0.22)
    d = ndi.distance_transform_edt(m)
    n = value_noise(S, S, 16, r)
    v = np.clip(0.35 + (n - 0.5) * 0.6 + np.minimum(d, 12) / 40.0, 0, 1)
    idx = ramp_index(v, 3, dither=0.8)
    paint_ramp(img, m, idx, ICE[1:4])
    # 岸边积雪一圈（压暗灰蓝），里面是冰
    shore = m & (d <= 3)
    sv = value_noise(S, S, 4, r)
    put(img, shore & (sv > 0.35), SNOW[1])
    put(img, shore & (d <= 1.5), SNOW[0])
    # 冰裂纹：随机折线分叉
    segs = []
    for _ in range(4):
        p = np.array([r.uniform(36, 92), r.uniform(36, 92)])
        a = r.uniform(0, np.pi * 2)
        for k in range(r.integers(3, 6)):
            q = p + np.array([np.cos(a), np.sin(a)]) * r.uniform(6, 13)
            segs.append((tuple(p), tuple(q)))
            if r.random() < 0.4:
                b = a + r.choice([-1, 1]) * r.uniform(0.6, 1.2)
                segs.append((tuple(q), tuple(q + np.array([np.cos(b), np.sin(b)]) * r.uniform(4, 8))))
            p = q
            a += r.uniform(-0.6, 0.6)
    cr = line_mask(S, S, segs, 1) & m & (d > 4)
    put(img, cr, ICE[3])
    # 裂纹旁偶有一点亮光（少量）
    gl = cr & (r.random((S, S)) < 0.06)
    put(img, gl, ICE[4])
    ring = ndi.binary_dilation(m, iterations=1) & ~m
    put(img, ring, SHADE)
    img[ring, 3] = 170
    return img


def patch_moss(seed):
    S = 128
    r = rng(seed)
    img = canvas(S, S)
    m = _patch_blob(r, 56, 50, rough=0.45)
    n = value_noise(S, S, 10, r) * 0.65 + value_noise(S, S, 5, r) * 0.35
    idx = ramp_index(np.clip(n * 1.1 - 0.05, 0, 1), 3, dither=0.4)
    paint_ramp(img, m, idx, [TUNDRA[3], MOSS[0], MOSS[1]])
    # 苔丛高光点（黄橄榄，原作昧明冻土的苔地）
    tuft = m & (value_noise(S, S, 4, r) > 0.7) & (r.random((S, S)) < 0.18)
    put(img, tuft, MOSS[2])
    # 冻枯草：一簇簇短竖笔（锈褐，原作初霜湖泽 / 密静林地的枯叶色）
    d = ndi.distance_transform_edt(m)
    for _ in range(70):
        x, y = r.uniform(6, 122), r.uniform(8, 122)
        if not m[int(y), int(x)] or d[int(y), int(x)] < 3:
            continue
        for q in range(int(r.integers(2, 4))):
            a = -np.pi / 2 + r.uniform(-0.5, 0.5)
            L = r.uniform(2, 4)
            x1 = x + q - 1
            put(img, line_mask(S, S, [((x1, y), (x1 + np.cos(a) * L, y + np.sin(a) * L))], 1), RUST[int(r.integers(1, 4))])
    # 零星霜点
    put(img, m & (r.random((S, S)) < 0.012), SNOW[1])
    edge = m & (d <= 1.5) & (r.random((S, S)) < 0.5)
    img[edge, 3] = 0
    return img


def patch_rust(seed):
    S = 128
    r = rng(seed)
    img = canvas(S, S)
    m = _patch_blob(r, 50, 44, rough=0.4)
    base = m & (r.random((S, S)) < 0.0)
    n = value_noise(S, S, 7, r)
    idx = ramp_index(np.clip(n, 0, 1), 2, dither=1.0)
    paint_ramp(img, m, idx, [TUNDRA[2], TUNDRA[3]])
    # 枯草丛：一簇簇短斜笔
    d = ndi.distance_transform_edt(m)
    for _ in range(170):
        x, y = r.uniform(4, 124), r.uniform(6, 124)
        if not m[int(y), int(x)] or d[int(y), int(x)] < 2:
            continue
        L = r.uniform(2, 5)
        a = -np.pi / 2 + r.uniform(-0.6, 0.6)
        c = RUST[r.choice([0, 1, 1, 2, 2, 3], p=[0.15, 0.2, 0.2, 0.2, 0.15, 0.1])]
        put(img, line_mask(S, S, [((x, y), (x + np.cos(a) * L, y + np.sin(a) * L))], 1), c)
    edge = m & (d <= 1.5) & (r.random((S, S)) < 0.5)
    img[edge, 3] = 0
    return img


def patch_rocks(seed):
    """碎岩地：雪里露出的一片灰岩块，每块顶上压雪、下沿一道冷影"""
    S = 128
    r = rng(seed)
    img = canvas(S, S)
    for _ in range(13):
        cx, cy = r.uniform(22, 106), r.uniform(22, 106)
        if (cx - 64) ** 2 + (cy - 64) ** 2 > 48 ** 2:
            continue
        rx, ry = r.uniform(4, 9), r.uniform(3, 6)
        m = blob_mask(S, S, cx, cy, rx, ry, r, 0.35, cell=3) & (img[..., 3] == 0)
        if not m.any():
            continue
        sh, n = shade_volume(m, soft=0.8)
        paint_ramp(img, m, ramp_index(np.clip(sh * 1.1 - 0.1, 0, 1), 5, dither=0.4), STONE)
        top = m & ~np.vstack([np.zeros((1, S), bool), m[:-1]])
        put(img, top | (m & np.vstack([np.zeros((1, S), bool), top[:-1]]) & (r.random((S, S)) < 0.6)), SNOW[3])
        shd = np.vstack([np.zeros((1, S), bool), m[:-1]]) & ~m & (img[..., 3] == 0)
        put(img, shd, SHADE)
        img[shd, 3] = 170
    g = (r.random((S, S)) < 0.01) & (img[..., 3] == 0)
    ys, xs = np.mgrid[0:S, 0:S]
    g &= (xs - 64) ** 2 + (ys - 64) ** 2 < 52 ** 2
    put(img, g, STONE[1])
    return img


def patches():
    ks = [patch_drift(201), patch_moss(204), patch_ice(203), patch_rocks(206)]
    return save(np.concatenate(ks, axis=1), "sami_patches")


# ---------------------------------------------------------------- 小景物

def shrub():
    """枯灌丛（锈褐，原作初霜湖泽 / 密静林地的枯叶丛）"""
    W, H = 16, 14
    r = rng(301)
    img = canvas(W, H)
    segs, wd = [], []
    for k in range(9):
        a = -np.pi / 2 + (k - 4) * 0.22 + r.uniform(-0.1, 0.1)
        L = r.uniform(7, 12)
        p0 = (8 + r.uniform(-1.5, 1.5), 13)
        p1 = (p0[0] + np.cos(a) * L, p0[1] + np.sin(a) * L)
        segs.append((p0, p1))
        wd.append(1)
    m = line_mask(W, H, segs, wd)
    ys = np.arange(H)[:, None] * np.ones((1, W))
    idx = np.clip(((H - ys) / H * 3.2 + r.random((H, W)) * 0.8).astype(int), 0, 3)
    paint_ramp(img, m, idx, RUST)
    put(img, m & (ys < 5) & (r.random((H, W)) < 0.3), SNOW[3])
    return save(outline(img), "sami_shrub")


def snowtuft():
    W, H = 16, 9
    r = rng(302)
    img = canvas(W, H)
    m = ellipse_mask(W, H, 8, 7.5, 7, 3.6)
    sh, n = shade_volume(m, soft=1.0)
    paint_ramp(img, m, ramp_index(sh, 4), SNOW[:4])
    for k in range(5):
        x = 3 + k * 2.5 + r.uniform(-0.5, 0.5)
        put(img, line_mask(W, H, [((x, 6), (x + r.uniform(-1.5, 1.5), r.uniform(0.5, 2.5)))], 1), RUST[1 + k % 2])
    return save(outline(img), "sami_snowtuft")


def stones():
    W, H = 16, 11
    r = rng(303)
    img = canvas(W, H)
    m = np.zeros((H, W), bool)
    for cx, cy, rx, ry in [(5.5, 7.5, 4.2, 3), (10.5, 8, 4, 2.8), (8, 4.6, 3.4, 2.6)]:
        m |= ellipse_mask(W, H, cx, cy, rx, ry)
    sh, n = shade_volume(m, soft=0.8)
    paint_ramp(img, m, ramp_index(sh, 5, dither=0.6), STONE)
    snow_cap(img, m, n, r, thresh=0.5, depth=1)
    return save(outline(img), "sami_stones")


def antler():
    """角兽遗骨：头骨 + 分叉的角（原作密静林地「角兽伏在密林里」）"""
    W, H = 18, 10
    img = canvas(W, H)
    skull = ellipse_mask(W, H, 9, 7, 3, 2.2)
    horns = line_mask(W, H, [((7, 6), (3, 3)), ((3, 3), (1, 1)), ((4, 4), (3, 1)), ((11, 6), (15, 3)), ((15, 3), (17, 1)), ((14, 4), (15, 1))], 1)
    put(img, horns, BONE[0])
    put(img, horns & (np.arange(H)[:, None] < 3), BONE[1])
    put(img, skull, BONE[1])
    put(img, skull & (np.arange(H)[:, None] <= 6) & (np.arange(W)[None, :] <= 9), BONE[2])
    put(img, (np.arange(W)[None, :] == 8) & (np.arange(H)[:, None] == 7), OUTL)
    put(img, (np.arange(W)[None, :] == 10) & (np.arange(H)[:, None] == 7), OUTL)
    return save(outline(img), "sami_antler")


def mushroom():
    W, H = 10, 9
    img = canvas(W, H)
    for cx, cy, s in [(3.5, 4.5, 1.0), (7, 6, 0.8)]:
        stem = (np.abs(np.arange(W)[None, :] + 0.5 - cx) < 0.9 * s + 0.2) & (np.arange(H)[:, None] > cy) & (np.arange(H)[:, None] < 9)
        put(img, stem, BONE[0])
        cap = ellipse_mask(W, H, cx, cy, 2.8 * s, 1.8 * s) & (np.arange(H)[:, None] <= cy + 0.2)
        put(img, cap, MUSH[1])
        put(img, cap & (np.arange(W)[None, :] < cx) & (np.arange(H)[:, None] < cy - 0.5), MUSH[2])
    return save(outline(img), "sami_mushroom")


def glint():
    """虹光点（原作昧明冻土「黑色苔原上析出点点虹光」）：2 帧，暗金 / 玫瑰灰交替，单像素十字，不发光"""
    W = 7
    img = canvas(W * 2, W)
    for f, (pa, pb) in enumerate([(GLINT_A, GLINT_B), (GLINT_B, GLINT_A)]):
        o = f * W
        c = np.zeros((W, W * 2), bool)
        c[3, o + 3] = True
        put(img, c, pa[1])
        cr = np.zeros((W, W * 2), bool)
        cr[2, o + 3] = cr[4, o + 3] = cr[3, o + 2] = cr[3, o + 4] = True
        put(img, cr, pa[0])
        s2 = np.zeros((W, W * 2), bool)
        s2[5, o + 1 if f == 0 else o + 5] = True
        put(img, s2, pb[0])
    return save(img, "sami_glint")


def iceflower():
    """冰晶花簇（原作无瑕花园「长出花簇般的冰晶」）：压暗的灰蓝白（v1 银白太亮，局内像拾取物），全程低频出现"""
    W, H = 14, 13
    r = rng(307)
    img = canvas(W, H)
    segs, wd = [], []
    for k, a in enumerate([-90, -60, -120, -35, -145, -78, -102]):
        L = [9, 7, 7, 5, 5, 8, 8][k]
        a = np.radians(a)
        segs.append(((7, 12), (7 + np.cos(a) * L, 12 + np.sin(a) * L)))
        wd.append(2 if k < 3 else 1)
    m = line_mask(W, H, segs, wd)
    sh = np.clip(0.5 - (np.arange(W)[None, :] - 7) / 14.0 + 0 * np.arange(H)[:, None], 0, 1)
    idx = ramp_index(sh, 3)
    paint_ramp(img, m, idx, [STONE[2], SNOW[1], SNOW[2]])
    tips = m & ~np.vstack([np.zeros((1, W), bool), m[:-1]])
    put(img, tips, SNOW[3])
    return save(outline(img), "sami_iceflower")


# ---------------------------------------------------------------- 大型景物（带碰撞，底座椭圆按贴图宽度算）

def tribe_tree():
    """族树：粗壮虬根 + 层层下垂的暗针叶（每层上沿压雪）；原作初霜湖泽 / 密静林地的巨树，冠形本作拟"""
    W, H = 72, 100
    r = rng(401)
    img = canvas(W, H)
    base_y = 96
    trunk = poly_mask(W, H, [(29, base_y), (32, 74), (33, 30), (35, 8), (37, 8), (39, 30), (40, 74), (44, base_y)])
    roots = line_mask(W, H, [((32, 90), (18, 96)), ((18, 96), (9, 98)), ((34, 92), (27, 98)), ((41, 90), (54, 95)), ((54, 95), (64, 97)),
                             ((39, 93), (46, 99))], [5, 3, 3, 5, 3, 3])
    wood = trunk | roots
    hgt = ndi.distance_transform_edt(wood)
    sh, n = shade_volume(wood, soft=1.0, height=np.sqrt(hgt))
    bark_n = value_noise(W, H, 2, r)
    paint_ramp(img, wood, ramp_index(np.clip(sh * 0.85 + (bark_n - 0.5) * 0.25, 0, 1), 5, dither=0.5), BARK)
    put(img, wood & (np.arange(W)[None, :] % 3 == 0) & (bark_n > 0.55) & trunk, BARK[0])
    # 针叶层：从下往上 7 层，每层一个下垂的扇形（中间高、两端垂），越往上越窄
    tiers = [(82, 34, 13), (70, 30, 13), (58, 25, 12), (46, 20, 12), (34, 15, 11), (23, 10, 10), (13, 6, 8)]
    ys, xs = np.mgrid[0:H, 0:W]
    for ti, (ty, hw, th) in enumerate(tiers):
        cx = 36 + r.uniform(-1.0, 1.0)
        u = (xs + 0.5 - cx) / hw
        top = ty - th + 2.0 + np.abs(u) ** 1.6 * th * 0.9
        bot = ty + np.abs(u) ** 1.3 * 2.5 + np.sin(xs * 1.7 + ti) * 1.2
        lay = (np.abs(u) <= 1.0) & (ys >= top) & (ys <= bot)
        lay &= ~((np.abs(u) > 0.8) & (r.random((H, W)) < 0.35))
        f = np.clip((ys - top) / np.maximum(bot - top, 1), 0, 1)
        v = np.clip(0.75 - f * 0.65 - u * 0.2 + (value_noise(W, H, 2, r) - 0.5) * 0.3, 0, 1)
        paint_ramp(img, lay, ramp_index(v, 3, dither=0.6), NEEDLE)
        cap = lay & (ys <= top + np.where(np.abs(u) < 0.6, 2.2, 1.2))
        cap &= value_noise(W, H, 3, r) > 0.22
        put(img, cap, SNOW[2])
        put(img, cap & (ys <= top + 0.8) & (u < 0.3), SNOW[4])
        put(img, cap & (ys <= top + 0.8) & (u >= 0.3), SNOW[3])
    drift = ellipse_mask(W, H, 20, 98, 10, 2.5) | ellipse_mask(W, H, 55, 98, 9, 2.2)
    put(img, drift & (img[..., 3] == 0), SNOW[1])
    put(img, drift & (img[..., 3] == 0) & (np.arange(H)[:, None] < 98), SNOW[2])
    return save(outline(img), "prop_sami_tree")


def stone_wall():
    """萨米石墙：粗石垒的矮墙，顶上积雪，正面几道暗赭刻痕（原作积冰岩骸「冷酷的战士筑起高墙」，样式本作拟）"""
    W, H = 64, 40
    r = rng(402)
    img = canvas(W, H)
    body = poly_mask(W, H, [(2, 38), (4, 12), (12, 9), (24, 11), (34, 7), (46, 10), (58, 8), (62, 14), (61, 38)])
    # 石块：按行错缝切块，每块单独受光
    rows = [(9, 17), (17, 25), (25, 32), (32, 39)]
    blocks = np.zeros((H, W), int)
    bid = 1
    for ri, (y0, y1) in enumerate(rows):
        x = -r.integers(0, 6)
        while x < W:
            w = r.integers(7, 13)
            blocks[y0:y1, max(0, x):min(W, x + w)] = bid
            bid += 1
            x += w
    blocks[:9] = 1
    blocks[~body] = 0
    for b in range(1, bid):
        bm = blocks == b
        if not bm.any():
            continue
        sh, n = shade_volume(bm, soft=0.7)
        tone = r.uniform(-0.12, 0.12)
        paint_ramp(img, bm, ramp_index(np.clip(sh * 0.8 + 0.08 + tone, 0, 1), 5, dither=0.4), STONE)
    # 缝
    seams = body & ((ndi.grey_dilation(blocks, size=(2, 2)) != blocks))
    put(img, seams, STONE[0])
    # 刻痕（几道折线符号）
    for cx in (16, 40):
        rm = line_mask(W, H, [((cx, 20), (cx + 3, 26)), ((cx + 3, 26), (cx + 6, 20)), ((cx + 3, 22), (cx + 3, 30))], 1)
        put(img, rm & body, RUNE)
    sh, n = shade_volume(body, soft=1.5)
    snow_cap(img, body, n, r, thresh=0.6, depth=4)
    return save(outline(img), "prop_sami_wall")


def ice_rock():
    """冰岩：棱面分明的灰岩巨石（扇形三角面各自受光），顶面压雪，背光面一层冷灰冰壳（不用冰蓝）"""
    W, H = 54, 44
    r = rng(403)
    img = canvas(W, H)
    pts = [(3, 42), (2, 30), (8, 18), (17, 9), (28, 4), (39, 8), (47, 16), (52, 28), (51, 42)]
    apex = (22, 22)
    m = poly_mask(W, H, pts)
    L = np.array([-0.55, -0.75, 0.55])
    L /= np.linalg.norm(L)
    tex = value_noise(W, H, 5, r)
    for a, b in zip(pts, pts[1:] + pts[:1]):
        tri = poly_mask(W, H, [apex, a, b]) & m
        if not tri.any():
            continue
        nv = np.array([(a[0] + b[0]) / 2.0 - apex[0], (a[1] + b[1]) / 2.0 - apex[1], 11.0])
        nv /= np.linalg.norm(nv)
        lit = float(np.clip(nv @ L * 0.5 + 0.5, 0, 1))
        paint_ramp(img, tri, ramp_index(np.clip(lit * 1.35 - 0.2 + (tex - 0.5) * 0.14, 0, 1), 5, dither=0.5), STONE)
    ys, xs = np.mgrid[0:H, 0:W]
    dark = (img[..., 0] <= STONE[1][0]) & m
    shell = dark & (xs > 30) & (ys > 28) & (value_noise(W, H, 4, r) > 0.6)
    put(img, shell, ICE[3])
    put(img, shell & (r.random((H, W)) < 0.12), ICE[4])
    dn = value_noise(W, 4, 6, r)[0]
    cap = np.zeros((H, W), bool)
    for x in range(W):
        col = np.where(m[:, x])[0]
        if col.size:
            dep = (2 + int(dn[x] * 3)) if x < 40 else 1
            cap[col[0]:col[0] + dep, x] = True
    cap &= m
    put(img, cap, SNOW[3])
    put(img, cap & ~np.vstack([np.zeros((1, W), bool), cap[:-1]]), SNOW[4])
    return save(outline(img), "prop_sami_icerock")


def dead_tree():
    """焦黑枯树（原作无瑕花园地图边缘的枯死黑树）"""
    W, H = 40, 66
    r = rng(404)
    img = canvas(W, H)
    segs = [((20, 64), (19, 40)), ((19, 40), (21, 22)), ((21, 22), (20, 6)), ((19, 40), (8, 30)), ((8, 30), (3, 22)), ((21, 30), (32, 20)),
            ((32, 20), (36, 10)), ((21, 22), (13, 12)), ((20, 14), (26, 4)), ((8, 30), (10, 22)), ((32, 20), (28, 12))]
    wd = [5, 4, 3, 2, 1, 2, 1, 2, 1, 1, 1]
    m = line_mask(W, H, segs, wd)
    m |= line_mask(W, H, [((18, 62), (11, 65)), ((22, 62), (30, 65))], 2)
    sh, n = shade_volume(m, soft=0.8)
    paint_ramp(img, m, ramp_index(sh, 3, dither=0.5), [(16, 15, 16), (26, 24, 25), (38, 35, 35)])
    snow_cap(img, m, n, r, thresh=0.5, depth=1)
    return save(outline(img), "prop_sami_deadtree")


def ridge():
    """雪岩山脊（terrain_，底座更宽）：灰岩断崖 + 压暗的积雪坡"""
    W, H = 128, 74
    r = rng(405)
    img = canvas(W, H)
    pts = [(2, 72), (10, 52), (22, 44), (30, 30), (42, 24), (52, 12), (60, 16), (70, 8), (80, 18), (92, 22), (102, 36), (114, 44), (122, 58), (126, 72)]
    m = poly_mask(W, H, pts)
    edge_noise = value_noise(W, H, 4, r)
    m &= ~((ndi.distance_transform_edt(m) < 2.5) & (edge_noise < 0.4))
    hgt = ndi.distance_transform_edt(m)
    sh, n = shade_volume(m, soft=3.0, height=hgt ** 0.8 + value_noise(W, H, 10, r) * 6)
    facet = value_noise(W, H, 7, r)
    v = np.clip(sh * 0.9 + (facet - 0.5) * 0.3, 0, 1)
    paint_ramp(img, m, ramp_index(v, 5, dither=0.4), STONE)
    # 岩缝
    cr = line_mask(W, H, [((52, 14), (48, 34)), ((48, 34), (52, 50)), ((70, 10), (74, 30)), ((74, 30), (70, 44)), ((30, 32), (34, 48)),
                          ((92, 24), (88, 40)), ((102, 38), (106, 54))], 1) & m
    put(img, cr, STONE[0])
    # 雪：朝上的坡面大片盖雪，峰顶多
    cap = snow_cap(img, m, n, r, thresh=0.38, depth=2)
    # 山脚积雪坡
    foot = m & (np.arange(H)[:, None] > 62) & (value_noise(W, H, 6, r) > 0.4)
    put(img, foot, SNOW[1])
    return save(outline(img), "terrain_sami_ridge")


def build_all():
    names = [tiles(), patches(), shrub(), snowtuft(), stones(), antler(), mushroom(), glint(), iceflower(),
             tribe_tree(), stone_wall(), ice_rock(), dead_tree(), ridge()]
    return names


def sheet(path, names):
    ims = [Image.open(os.path.join(OUT, n + ".png")).convert("RGBA") for n in names]
    sc = 4
    pad = 8
    rows, row, w = [], [], 0
    for im in ims:
        im = im.resize((im.width * sc, im.height * sc), Image.NEAREST)
        if w + im.width > 1800 and row:
            rows.append(row)
            row, w = [], 0
        row.append(im)
        w += im.width + pad
    rows.append(row)
    W = max(sum(i.width + pad for i in r) for r in rows)
    H = sum(max(i.height for i in r) + pad for r in rows)
    c = Image.new("RGBA", (W, H), TUNDRA[2] + (255,))
    y = 0
    for r in rows:
        x = 0
        for im in r:
            c.alpha_composite(im, (x, y))
            x += im.width + pad
        y += max(i.height for i in r) + pad
    c.save(path)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--sheet", default="")
    a = ap.parse_args()
    ns = build_all()
    print("wrote", len(ns), "->", OUT)
    if a.sheet:
        sheet(a.sheet, ns)
