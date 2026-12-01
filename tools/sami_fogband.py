# -*- coding: utf-8 -*-
"""萨米地面横向细雾带贴图（docs/396 §14，11-28 协调人：目标图有横飘的地面雾带）。
FFT 滤波噪声（天然可平铺）：横向长、纵向窄的频带 → 一条条细长雾丝；白色，透明度承载形状。
用法：python tools/sami_fogband.py  → game/art/world/sami/sami_fogband.png（128×64，游戏里 ×4 铺）"""
import os
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
W, H = 128, 64
rng = np.random.default_rng(1128)
F = np.fft.fft2(rng.standard_normal((H, W)))
ky = np.fft.fftfreq(H)[:, None] * H
kx = np.fft.fftfreq(W)[None, :] * W
amp = np.exp(-(kx / 1.6) ** 2) * np.exp(-((np.abs(ky) - 5.0) / 2.5) ** 2)   # 横向 ~1–2 个周期，纵向 ~5 条
n = np.real(np.fft.ifft2(F * amp))
n = (n - n.mean()) / n.std()
# 细丝调制（横向稍快的第二层，让带子有断续）
F2 = np.fft.fft2(rng.standard_normal((H, W)))
amp2 = np.exp(-((np.abs(kx) - 4.0) / 2.0) ** 2) * np.exp(-(ky / 3.0) ** 2)
m = np.real(np.fft.ifft2(F2 * amp2)); m = (m - m.mean()) / m.std()
v = n + 0.45 * m
a = np.clip((v - 0.35) / 1.4, 0, 1) ** 1.3
a = np.round(a * 6) / 6   # 像素化：6 档透明度
img = np.zeros((H, W, 4), np.uint8)
img[..., :3] = 255
img[..., 3] = (a * 255).astype(np.uint8)
Image.fromarray(img, "RGBA").save(os.path.join(ROOT, "game", "art", "world", "sami", "sami_fogband.png"))
print("coverage", (a > 0).mean().round(3), "mean a", a.mean().round(3))
