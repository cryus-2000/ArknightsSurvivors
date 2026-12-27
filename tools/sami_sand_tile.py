# -*- coding: utf-8 -*-
"""黄沙幻境的沙地：四边无缝的平铺贴图（docs/410）。
双王场地的 sand_arena.png 是单幅，外面靠镜像接；幻境铺满整张图，镜像的沙丘左右对称，像万花筒。
这里只用它的像素重拼：抹掉烘进去的道具（搬同一幅里边缘最接近的一块沙来盖）→ 左右、上下各留一段重叠，
沿差别最小的一条缝裁开（不混色，色板不变）。边长取 80 美术像素的倍数（= 160 世界像素一格）。

用法：python tools/sami_sand_tile.py   → game/art/world/sami/sand_tile.png
"""
import os
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
D = os.path.join(ROOT, "game", "art", "world", "sami")
SIZES = [(800, 480), (880, 480), (800, 560), (880, 560)]   # 80 的倍数：一格 160 世界像素


def clean(a):
    """道具 = 不在沙子色板里的像素；整簇用附近的沙盖掉"""
    import scipy.ndimage as ndi
    f = a.astype(int)
    code = f[..., 0] * 65536 + f[..., 1] * 256 + f[..., 2]
    v, n = np.unique(code, return_counts=True)
    pal = v[np.argsort(n)[::-1][:10]]
    bad = ndi.binary_dilation(~np.isin(code, pal), iterations=3)
    lab, k = ndi.label(ndi.binary_dilation(bad, iterations=6))
    H, W = bad.shape
    out = a.copy()
    for sl in ndi.find_objects(lab):
        y0, y1, x0, x1 = max(sl[0].start - 4, 0), min(sl[0].stop + 4, H), max(sl[1].start - 4, 0), min(sl[1].stop + 4, W)
        h, w = y1 - y0, x1 - x0
        src = f[y0:y1, x0:x1]
        keep = ~bad[y0:y1, x0:x1]
        best = (1e18, None)
        for oy in range(-160, 161, 4):
            for ox in range(-200, 201, 4):
                yy, xx = y0 + oy, x0 + ox
                if yy < 0 or xx < 0 or yy + h > H or xx + w > W or bad[yy:yy + h, xx:xx + w].any():
                    continue
                e = (np.abs(f[yy:yy + h, xx:xx + w] - src).sum(2) * keep).sum()
                if e < best[0]:
                    best = (e, (yy, xx))
        yy, xx = best[1]
        m = ndi.binary_dilation(bad[y0:y1, x0:x1], iterations=2)
        out[y0:y1, x0:x1][m] = a[yy:yy + h, xx:xx + w][m]
    return out


HEAL = [(560, 40, 110, 100)]   # 看成品挑的：竖着裁断一条沙脊的地方
REACH = 4      # 缝每行最多横移几格：只许 1 格会裁出笔直的 45° 边


def seam(e):
    """e[行, 重叠列]：自上而下差别最小的一条缝 → (每行位置, 缝上差别的平方和)"""
    from scipy.ndimage import minimum_filter1d
    c = e.astype(float) ** 2 + 1.0
    s = c.copy()
    for y in range(1, len(c)):
        s[y] = c[y] + minimum_filter1d(s[y - 1], 2 * REACH + 1, mode="nearest")
    x = int(np.argmin(s[-1]))
    path = [x]
    for y in range(len(c) - 2, -1, -1):
        lo = max(0, x - REACH)
        x = lo + int(np.argmin(s[y][lo:x + REACH + 1]))
        path.append(x)
    return path[::-1], float(s[-1].min())


def wrap_x(a, w):
    """横向变成周期 w：右边多出来的一段盖回最左边，沿最小缝裁"""
    from scipy.ndimage import gaussian_filter
    ov = a.shape[1] - w
    left, right = a[:, :ov], a[:, w:]
    e = np.abs(left.astype(int) - right.astype(int)).sum(2).astype(float)
    e = gaussian_filter(e, 1.5)
    out = a[:, :w].copy()
    path, cost = seam(e)
    for y, x in enumerate(path):
        out[y, :x] = right[y, :x]
    return out, cost


B4 = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0 + 1 / 32.0


def heal(a, cx, cy, rx, ry):
    """接缝裁硬的一小块：搬同一张里边缘最接近的沙来盖，边上用 4 × 4 抖动过渡（不混色）"""
    H, W = a.shape[:2]
    yy, xx = np.mgrid[-ry:ry, -rx:rx]
    d = np.sqrt((xx / rx) ** 2 + (yy / ry) ** 2)
    ys, xs = (cy + yy) % H, (cx + xx) % W
    dst = a[ys, xs].astype(int)
    ring = (d > 0.62) & (d < 1.0)
    best = (1e18, 0, 0)
    for oy in range(0, H, 10):
        for ox in range(0, W, 10):
            if min(abs(ox), W - abs(ox)) < rx * 1.5 and min(abs(oy), H - abs(oy)) < ry * 1.5:
                continue
            e = np.abs(a[(ys + oy) % H, (xs + ox) % W].astype(int) - dst).sum(2)[ring].mean()
            if e < best[0]:
                best = (e, oy, ox)
    src = a[(ys + best[1]) % H, (xs + best[2]) % W]
    m = np.clip((1.0 - d) / 0.38, 0, 1) > B4[ys % 4, xs % 4]
    out = a.copy()
    out[ys[m], xs[m]] = src[m]
    return out


def main():
    a = np.asarray(Image.open(os.path.join(D, "sand_arena.png")).convert("RGB"))
    a = clean(a)
    best = (1e18, None, None)
    for w, h in SIZES:                       # 尺寸 × 裁取起点里挑接缝最不显的一种
        for x0 in range(0, a.shape[1] - w - 59, 20):
            for y0 in range(0, a.shape[0] - h - 59, 20):
                for xe in {a.shape[1], min(a.shape[1], x0 + w + 160)}:
                    b, c1 = wrap_x(a[y0:, x0:xe], w)
                    b, c2 = wrap_x(b.transpose(1, 0, 2), h)
                    if c1 + c2 < best[0]:
                        best = (c1 + c2, b.transpose(1, 0, 2), (w, h, x0, y0, xe))
    print("接缝", round(best[0]), "尺寸 / 起点", best[2])
    a = best[1]
    for q in HEAL:
        a = heal(a, *q)
    im = Image.fromarray(a)
    im.quantize(colors=len(im.getcolors(65536)), method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB").save(os.path.join(D, "sand_tile.png"), optimize=True)
    print("sand_tile.png", im.size, len(im.getcolors(65536)), "色")


if __name__ == "__main__":
    main()
