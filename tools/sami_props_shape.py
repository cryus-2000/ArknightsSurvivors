# -*- coding: utf-8 -*-
"""萨米景物形状重做（11-27 用户：「这些形状不觉得怪吗」；docs/396 §14）。先过形状，光影另做。

- sami_mushroom：手画像素红菇一小簇（菌盖 + 菌柄 + 白点，三朵大小不一），GCP 像素化在 20 像素内糊成肉团，改手画。
- prop_sami_icerock：形状不动，只去外圈粗黑边（黑边像素换成相邻本体色压暗一档）。
- 其余（冰晶花 → 压弯枯草丛、雪丛 → 无描边积雪隆起、木栈架 → 倒伏原木 + 木桩）见 sami_props_v2.py。
用法：python tools/sami_props_shape.py
"""
import io, os, subprocess
import numpy as np
from PIL import Image
import scipy.ndimage as ndi

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "art", "world", "sami")

# 红菇一小簇（16 × 12）：. 透明 / K 深边（深冷红褐）/ R 菌盖 / r 菌盖暗面 / W 白点 / S 菌柄 / s 菌柄暗面 / n 脚下雪 / N 雪暗面
MUSH = [
    "......KKKK......",
    ".....KRRWRK.....",
    "....KRWRRRrK....",
    "....KrRRRWrK.KK.",
    ".KKK.KrrrrK.KRWK",
    "KRWRK.KSsK..KrrK",
    "KrRrK..KSsK..KS.",
    ".KSK...KSsK..KSs",
    ".KSs...KSsK..nSn",
    "nnSsn.nnSsnnnnNn",
    ".nnNnnnnNNnnnNn.",
    "...NNNnnnNNNN...",
]
PAL = {"K": (92, 40, 46), "R": (176, 64, 62), "r": (128, 46, 50), "W": (236, 230, 226), "S": (222, 214, 200), "s": (170, 164, 156),
       "n": (232, 238, 248), "N": (184, 198, 222)}


def mushroom():
    h, w = len(MUSH), len(MUSH[0])
    a = np.zeros((h, w, 4), np.uint8)
    for y, row in enumerate(MUSH):
        for x, ch in enumerate(row):
            if ch in PAL:
                a[y, x, :3] = PAL[ch]
                a[y, x, 3] = 255
    Image.fromarray(a, "RGBA").save(os.path.join(OUT, "sami_mushroom.png"))
    return a


def src(name, rev="8a8eae472"):
    b = subprocess.run(["git", "show", "%s:game/art/world/sami/%s.png" % (rev, name)], cwd=ROOT, capture_output=True, check=True).stdout
    return np.array(Image.open(io.BytesIO(b)).convert("RGBA"))


def icerock():
    a = src("prop_sami_icerock").astype(float)
    m = a[..., 3] > 0
    L = a[..., :3] @ [0.299, 0.587, 0.114]
    outer = m & ~ndi.binary_erosion(m, structure=np.ones((3, 3)))
    dark = m & (L < 48)
    body = m & ~dark
    # 外圈黑边：换成最近的本体像素色 × 0.82（暗一档，不是黑）；离边 1 像素内的黑线同样处理
    edge = dark & ndi.binary_dilation(outer, iterations=1)
    _, (iy, ix) = ndi.distance_transform_edt(~body, return_indices=True)
    a[edge, :3] = a[iy[edge], ix[edge], :3] * 0.82
    out = a.astype(np.uint8)
    Image.fromarray(out, "RGBA").save(os.path.join(OUT, "prop_sami_icerock.png"))
    return out


if __name__ == "__main__":
    print(mushroom().shape, icerock().shape)
