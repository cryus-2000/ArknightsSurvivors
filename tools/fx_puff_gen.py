# -*- coding: utf-8 -*-
"""硬边雾团小图（docs/451 §1「特效统一」，fx/unify）：game/art/fx/fx_puff.png + 图里的排布表 game/data/fx_puff.json。

维什戴尔的红雾原来是一叠平涂半透明圆片，边缘一圈一圈叠在一起；这里用同样大小的硬边雾团顶上。
图是白的，只有两级不透明度（外层 / 团芯），交界处用网点过渡，颜色和浓淡由游戏里原来的数乘上去，所以换画法不换色。
1 像素 = 1 美术像素，不缩放：9 档半径各 2 个样子，按半径取最近一档。

    py -3.12 tools/fx_puff_gen.py            # 生成
    py -3.12 tools/fx_puff_gen.py --sheet x.png   # 另存一张放大的对照
"""
import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1] / "game"
RADII = [9, 12, 17, 23, 30, 39, 50, 63, 78]
VARS = 2
SQ = 0.8          # 高 / 宽，和原来的圆片一致
EDGE, CORE = 140, 255
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0


def noise(rng, xx, yy, step: float) -> np.ndarray:
    """平滑的值噪声，step = 一格几个像素"""
    gx, gy = xx / step, yy / step
    ix, iy = gx.astype(int), gy.astype(int)
    tx, ty = gx - ix, gy - iy
    tx, ty = tx * tx * (3 - 2 * tx), ty * ty * (3 - 2 * ty)
    q = rng.uniform(-1, 1, (iy.max() + 2, ix.max() + 2))
    return (q[iy, ix] * (1 - tx) + q[iy, ix + 1] * tx) * (1 - ty) + (q[iy + 1, ix] * (1 - tx) + q[iy + 1, ix + 1] * tx) * ty


def puff(r: int, seed: int) -> np.ndarray:
    rng = np.random.default_rng(1222 + r * 31 + seed * 7)
    w, h = r * 2 + 1, int(round(r * SQ)) * 2 + 1
    yy, xx = np.mgrid[0:h, 0:w].astype(float)
    x, y = (xx - r) / r, (yy - (h - 1) / 2) / (r * SQ)
    rho = np.hypot(x, y)
    # 中间浓、往外散，两层噪声把外形撕成一缕一缕的（不是圆片，也不是花瓣）
    ns = 0.62 * noise(rng, xx, yy, max(4.0, r / 2.2)) + 0.3 * noise(rng, xx, yy, max(2.5, r / 5.0))
    f = 1.0 - 1.1 * rho ** 2.0 + ns * (1.0 - 0.45 * rho)      # 到边上噪声收小：外形不碰画框，不会切出一段圆弧
    b = np.tile(BAYER, (h // 4 + 1, w // 4 + 1))[:h, :w]
    out = np.zeros((h, w), np.uint8)
    out[(f - 0.22) / 0.1 + 0.5 > b] = EDGE
    out[(f - 0.72) / 0.16 + 0.5 > b] = CORE
    # 去掉孤零零的单个像素：不要满屏碎点
    on = out > 0
    nb = sum(np.roll(np.roll(on, i, 0), j, 1).astype(int) for i in (-1, 0, 1) for j in (-1, 0, 1)) - on
    out[on & (nb < 3)] = 0
    return out


def main() -> int:
    cells, x, y, rowh, W = [], 1, 1, 0, 322
    ims = []
    for r in RADII[::-1]:
        for v in range(VARS):
            a = puff(r, v)
            h, w = a.shape
            if x + w + 1 > W:
                x, y, rowh = 1, y + rowh + 1, 0
            ims.append((a, x, y))
            cells.append([r, v, x, y, w, h])
            x += w + 1
            rowh = max(rowh, h)
    H = y + rowh + 1
    alpha = np.zeros((H, W), np.uint8)
    for a, px, py in ims:
        alpha[py:py + a.shape[0], px:px + a.shape[1]] = a
    img = np.dstack([np.full_like(alpha, 255)] * 3 + [alpha])
    img[alpha == 0] = 0
    dst = ROOT / "art/fx/fx_puff.png"
    Image.fromarray(img, "RGBA").save(dst, optimize=True)
    tab = {"radii": RADII, "vars": VARS, "cells": {f"{r}_{v}": [px, py, w, h] for r, v, px, py, w, h in cells}}
    (ROOT / "data/fx_puff.json").write_text(json.dumps(tab, separators=(",", ":")) + "\n", encoding="utf-8", newline="\n")
    print(dst.name, img.shape[1], "x", img.shape[0], dst.stat().st_size, "字节，展开", img.shape[0] * img.shape[1] * 4 // 1024, "KB")
    if "--sheet" in sys.argv:
        big = Image.new("RGB", (W * 3, H * 3), (58, 70, 72))
        im = Image.fromarray(img, "RGBA").resize((W * 3, H * 3), 0)
        red = Image.new("RGBA", im.size, (150, 30, 22, 255))
        red.putalpha(im.getchannel("A").point(lambda q: int(q * 0.45)))
        big.paste(red, (0, 0), red)
        big.save(sys.argv[sys.argv.index("--sheet") + 1])
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
