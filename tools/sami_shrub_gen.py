# -*- coding: utf-8 -*-
"""萨米雪原灌丛（11-30 用户：深色圆灌丛一颗颗像黑点）：程序生成像素灌丛，大 / 中 / 小三种。
剪影不圆：从根部分出几根枝，枝再分叉，枝梢不齐；枝顶堆积雪（雪顶）；颜色按 A1（docs/396 §14.1）
受光冷灰绿 / 背光冷蓝，最深只到 #3E5262（不接近纯黑）；没有外描边，右下一侧压暗一档当背光。
输出 game/art/world/sami/sami_shrub_s / sami_shrub / sami_shrub_l.png（脚底在下边中点）。
用法：python tools/sami_shrub_gen.py
"""
import math, os, random
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "art", "world", "sami")
DARK = (62, 82, 98)      # 背光枝 #3E5262
MID = (96, 118, 120)     # 枝中间调（冷灰绿）
LIT = (142, 162, 156)    # 受光枝
SNOW = (230, 242, 248)   # 积雪顶 #E6F2F8
SNOW_M = (167, 205, 221) # 积雪背光 #A7CDDD
SIZES = {"sami_shrub_s": (13, 10, 5, 11), "sami_shrub": (17, 14, 6, 23), "sami_shrub_l": (23, 18, 8, 37)}


def gen(w, h, n_branch, seed):
    rnd = random.Random(seed)
    m = np.zeros((h, w), np.uint8)   # 0 空 / 1 枝
    base_x = w // 2
    tips = []

    def grow(x, y, ang, length, depth):
        for _ in range(length):
            x += math.cos(ang)
            y -= math.sin(ang)
            ix, iy = int(round(x)), int(round(y))
            if 0 <= ix < w and 0 <= iy < h:
                m[iy, ix] = 1
            ang += rnd.uniform(-0.25, 0.25)
        tips.append((int(round(x)), int(round(y))))
        if depth > 0:
            for _ in range(rnd.randint(1, 2)):
                grow(x, y, ang + rnd.choice([-1, 1]) * rnd.uniform(0.35, 0.8), max(2, int(length * rnd.uniform(0.5, 0.75))), depth - 1)

    for i in range(n_branch):
        t = (i + 0.5) / n_branch
        ang = math.radians(150 - 120 * t + rnd.uniform(-10, 10))   # 左倾 → 右倾扇形
        grow(base_x + rnd.uniform(-1, 1), h - 1, ang, int(h * rnd.uniform(0.35, 0.55)), 2)
    # 枝梢加叶簇（菱形半径 1–2，随机缺角），让剪影有疏密、不成圆团
    for (x, y) in tips:
        r = rnd.choice([1, 1, 2])
        for dy in range(-r, r + 1):
            for dx in range(-r, r + 1):
                if abs(dx) + abs(dy) <= r and rnd.random() < 0.8 and 0 <= x + dx < w and 0 <= y + dy < h:
                    m[y + dy, x + dx] = 1
    # 下半部的枝加粗一像素（根部密、梢部疏）
    lo = m.copy()
    for y in range(h // 2, h):
        for x in range(w):
            if lo[y, x] and x + 1 < w and rnd.random() < 0.7:
                m[y, x + 1] = 1
    img = np.zeros((h, w, 4), np.uint8)
    ys, xs = np.nonzero(m)
    top = ys.min()
    for y, x in zip(ys, xs):
        # 光向左上：左 / 上半受光，右下背光
        k = (x - w / 2) / (w / 2) * 0.6 + (y - top) / max(1, h - top) * 0.8
        col = LIT if k < 0.15 else (MID if k < 0.75 else DARK)
        img[y, x] = (*col, 255)
    # 雪顶：每列最上面的枝像素（且上方是空）积雪，下一格半积雪
    for x in range(w):
        col_y = np.nonzero(m[:, x])[0]
        if col_y.size == 0:
            continue
        y0 = col_y.min()
        if y0 < h - 3:
            img[y0, x] = (*SNOW, 255)
            if y0 > 0 and rnd.random() < 0.5:
                img[y0 - 1, x] = (*SNOW, 255)   # 雪堆高出枝梢一格
            if y0 + 1 < h and m[y0 + 1, x]:
                img[y0 + 1, x] = (*(SNOW if x < w * 0.5 else SNOW_M), 255)
    return img


if __name__ == "__main__":
    for name, (w, h, nb, seed) in SIZES.items():
        a = gen(w, h, nb, seed)
        Image.fromarray(a, "RGBA").save(os.path.join(OUT, name + ".png"))
        print(name, w, "x", h, "px", int((a[..., 3] > 0).sum()))
