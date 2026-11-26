# -*- coding: utf-8 -*-
"""萨米雪原氛围二版素材（11-26 协调人退回后，docs/396 §12.2）。

GCP Vertex Gemini（tools/imagegen/pixgen.py gen）出图：
  sami_icepatch  冻湖冰面 2×2（洋红底，取第 2 张）→ sami_ice.png：4 块 112 美术像素，12 色；烘进地面区块，运行时加反光闪点
程序生成：
  sami_drift.png 风吹雪堆起伏：周期噪声在频域按风向各向异性滤波（顺风长、横风短，天然无缝）→ 暗处浅冰蓝、亮处白（高调白雪版），透明度 5 档；256 美术像素平铺烘进地面区块
用法：python tools/sami_snow_atmos_bake.py
"""
import glob, os
import numpy as np
from PIL import Image
import scipy.ndimage as ndi

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUTD = os.path.join(ROOT, "game", "art", "world", "sami")
GEN = os.path.join(ROOT, "build", "imagegen")
WIND = np.array([-1.0, 0.45]) / np.hypot(1.0, 0.45)


def raw(tag, i):
    return sorted(glob.glob(os.path.join(GEN, tag, "raw_*_%d.png" % i)))[0]


def magenta(a):
    return (a[..., 0] > 170) & (a[..., 2] > 170) & (a[..., 1] < 140) & (a[..., 0].astype(int) - a[..., 1] > 60)


def box_small(rgb, keep, size):
    a = np.dstack([rgb.astype(float) * keep[..., None], keep.astype(float)])
    sm = np.asarray(Image.fromarray(a.astype(np.float32)[..., 0]).resize(size, Image.BOX))  # placeholder to get shape
    out = np.zeros((size[1], size[0], 4))
    for c in range(4):
        out[..., c] = np.asarray(Image.fromarray(a[..., c].astype(np.float32)).resize(size, Image.BOX))
    al = out[..., 3]
    rgbo = out[..., :3] / np.maximum(al[..., None], 1e-6)
    return rgbo, al


def quant(rgb, mask, n):
    q = np.asarray(Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8)).quantize(colors=n, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB"))
    return np.dstack([q, mask * 255]).astype(np.uint8)


def ice():
    a = np.asarray(Image.open(raw("sami_icepatch", 1)).convert("RGB"))
    fg = ~ndi.binary_dilation(magenta(a), iterations=2)
    lab, n = ndi.label(fg)
    sizes = ndi.sum(np.ones(fg.shape), lab, range(1, n + 1))
    ids = (np.argsort(sizes)[::-1][:4] + 1).tolist()
    S = 112
    sheet = np.zeros((S, S * 4, 4), np.uint8)
    for k, i in enumerate(ids):
        sl = ndi.find_objects((lab == i).astype(int))[0]
        m = (lab == i)[sl]
        c = a[sl]
        sc = S / max(m.shape)
        size = (max(1, round(m.shape[1] * sc)), max(1, round(m.shape[0] * sc)))
        rgb, al = box_small(c, m, size)
        rgb = rgb * 1.0
        t = quant(rgb, al > 0.5, 12)
        y0 = (S - size[1]) // 2; x0 = (S - size[0]) // 2
        sheet[y0:y0 + size[1], k * S + x0:k * S + x0 + size[0]] = t
    Image.fromarray(sheet, "RGBA").save(os.path.join(OUTD, "sami_ice.png"), optimize=True)


def drift():
    N = 256
    rng = np.random.default_rng(7)
    F = np.fft.fft2(rng.standard_normal((N, N)))
    fy = np.fft.fftfreq(N)[:, None]
    fx = np.fft.fftfreq(N)[None, :]
    along = fx * WIND[0] + fy * WIND[1]
    across = -fx * WIND[1] + fy * WIND[0]
    filt = np.exp(-(along / 0.006) ** 2 - (across / 0.045) ** 2) * (np.hypot(fx, fy) > 0.003)
    v = np.real(np.fft.ifft2(F * filt))
    v /= v.std()
    dk = np.clip(-v - 0.3, 0, 1.6) / 1.6
    lt = np.clip(v - 0.5, 0, 1.4) / 1.4
    al = np.maximum(dk * 0.42, lt * 0.3)
    al = np.round(al * 4) / 4 * 0.8
    col = np.where((dk >= lt)[..., None], np.array([118, 148, 190.0]), np.array([236, 242, 252.0]))
    out = np.dstack([col, al * 255]).astype(np.uint8)
    Image.fromarray(out, "RGBA").save(os.path.join(OUTD, "sami_drift.png"), optimize=True)


if __name__ == "__main__":
    ice(); drift()
    for n in ("sami_ice", "sami_drift"):
        print(n, Image.open(os.path.join(OUTD, n + ".png")).size)
