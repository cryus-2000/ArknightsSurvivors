# -*- coding: utf-8 -*-
"""贴地光的形状小图 game/shaders/dl_shape.png（384×96，四种形状横排，单通道灰度）。

原来 optical.gdshader 每个像素、每盏灯现算两个正弦的不规则边；形状只跟种子有关，先烘好，后期只查一次图（docs/454 §3.1、docs/453 §2）。
每格 96×96 覆盖 ±1.5 倍半径（纵向已压扁 1.6 倍），值 = 衰减平方。改了形状重跑本脚本再 --import。
"""
import os
import numpy as np
from PIL import Image

N, SPAN = 96, 3.0
SEEDS = [1.0, 2.0, 3.0, 4.0]


def shape(sd):
    c = ((np.arange(N) + 0.5) / N - 0.5) * SPAN
    x, y = np.meshgrid(c, c)
    r = np.maximum(np.hypot(x, y), 1e-6)
    dx, dy = x / r, y / r
    k = 1.0 + 0.17 * np.sin(dx * 5.3 + sd * 3.1) + 0.15 * np.sin(dy * 7.1 + dx * 3.0 - sd * 1.7)
    d = np.clip(r * k, 0.0, 1.0)
    f = 1.0 - d * d * (3.0 - 2.0 * d)
    return f * f


if __name__ == "__main__":
    out = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "game", "shaders", "dl_shape.png")
    im = np.concatenate([shape(s) for s in SEEDS], axis=1)
    assert im[0].max() == 0 and im[-1].max() == 0 and im[:, ::N].max() == 0, "形状顶到格子边了"
    Image.fromarray((im * 255 + 0.5).astype("uint8"), "L").save(out, optimize=True)
    print(out, im.shape, os.path.getsize(out))
