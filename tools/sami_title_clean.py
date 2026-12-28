"""萨米标题页枝叶层的收尾（12-28）：抠图时没抠掉的天空（灰紫色 134,151,175 的整块）改透明，枝条边上零散的灰紫点和亮白毛边
换成旁边枝条的颜色。只改 front.png 与 sway_0–3.png，形状和摆动不变；重复运行结果不变。
用法：py -3.12 -X utf8 tools/sami_title_clean.py（在 sami_title_bake.py 之后跑）
"""
import os
import numpy as np
from PIL import Image
from scipy import ndimage as nd

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "game", "themes", "sami", "ui", "title")
LAV = (134, 151, 175)
BIG = 40        # 连成这么大一块的就是没抠掉的天空


def lum(a):
    return 0.299 * a[..., 0] + 0.587 * a[..., 1] + 0.114 * a[..., 2]


def inner_colour(rgb, ok, y, x):
    """3×3 / 5×5 里可信像素中亮度居中的那个颜色"""
    for k in (1, 2):
        ys, xs = np.nonzero(ok[max(0, y - k):y + k + 1, max(0, x - k):x + k + 1])
        if len(ys):
            c = rgb[max(0, y - k):y + k + 1, max(0, x - k):x + k + 1][ys, xs]
            return c[np.argsort(lum(c.astype(float)))[len(c) // 2]]
    return None


def clean(name, xmax):
    p = os.path.join(OUT, name)
    im = np.array(Image.open(p).convert("RGBA"))
    op = im[..., 3] > 0
    lav = op & (im[..., :3] == LAV).all(-1)
    lav[:, xmax:] = False
    lab, n = nd.label(lav, np.ones((3, 3)))
    size = np.bincount(lab.ravel())
    big = lav & (size[lab] >= BIG)
    im[big] = 0
    op &= ~big
    small = lav & ~big
    # 亮白毛边：贴着透明的像素，比里面的枝条亮一大截
    edge = op & ~nd.binary_erosion(op, border_value=1)
    edge[:, xmax:] = False
    body = op & ~edge & ~small
    L = lum(im[..., :3].astype(float))
    new = im.copy()
    k = 0
    for y, x in zip(*np.nonzero(edge | small)):
        c = inner_colour(im[..., :3], body, y, x)
        if c is None:       # 天空残块抠掉后剩下的孤点
            if big.any() and L[y, x] > 120:
                new[y, x] = 0
                k += 1
            continue
        if small[y, x] or L[y, x] > lum(c.astype(float)) + 34:
            new[y, x, :3] = c
            k += 1
    lab, _ = nd.label(new[..., 3] > 0, np.ones((3, 3)))      # 脱离枝条的碎点（每帧里同样处理）
    size = np.bincount(lab.ravel())
    bits = (lab > 0) & (size[lab] < 12)
    bits[:, xmax:] = False
    new[bits] = 0
    Image.fromarray(new).save(p, optimize=True)
    print(f"{name}: 天空残块 {int(big.sum())} 格改透明，零散点和毛边 {k} 格换色")


if __name__ == "__main__":
    clean("front.png", 330)
    for i in range(4):
        clean(f"sway_{i}.png", 10 ** 6)
