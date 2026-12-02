# -*- coding: utf-8 -*-
"""萨米地图小景物 / 木栈架换成 GCP 出图（11-26，替掉 tools/sami_map_art.py 的程序占位，docs/396 §13）。

源：build/imagegen/<tag>/pix_*.png（tools/imagegen/pixgen.py gen + pixel --palette "" --colors 12 --margin 0，参照冰晶花 / 灌丛 / 冰岩）。
选定（按原图文件名排序的序号，0 起）：
  sami_snowtuft     ← sami_bulge3 0     积雪隆起：不描边，外两圈往地面色混，边缘融进雪地（11-27 用户嫌白馒头带黑边像贴纸）
  sami_antler       ← sami_antler2 0    半埋雪里的脱落鹿角（原作Ⅱ层兽角）
  sami_grass        ← sami_grass3 1     被雪压弯、横向铺开的低矮枯草丛（替冰晶花：11-27 用户嫌向上分叉像伸出地面的手）
  sami_glint        ← sami_glint2 1     冰晶碎簇，2 帧（第 2 帧最亮的面再提亮 = 一闪）
  prop_sami_logs    ← sami_log3 2       倒伏原木 + 两截木桩（替木栈架：11-27 用户嫌透视和俯视角不一致、像斜放的梯子）
  红菇 / 巨石去边见 tools/sami_props_shape.py
用法：python tools/sami_props_v2.py
"""
import glob, os
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GEN = os.path.join(ROOT, "build", "imagegen")
OUT = os.path.join(ROOT, "game", "art", "world", "sami")
PICK = {"sami_snowtuft": ("sami_bulge3", 0), "sami_antler": ("sami_antler2", 0), "sami_grass": ("sami_grass3", 1),
        "sami_glint": ("sami_glint2", 1), "prop_sami_logs": ("sami_log3", 2)}
GROUND = np.array([214, 222, 236.0])   # 白雪地面近似色：积雪隆起的外两圈往它混，边缘融进地面（不描边）


def trim(a):
    ys, xs = np.nonzero(a[..., 3] > 0)
    return a[ys.min():ys.max() + 1, xs.min():xs.max() + 1]


def main():
    for name, (tag, i) in PICK.items():
        raws = sorted(glob.glob(os.path.join(GEN, tag, "raw_*.png")))
        pix = raws[i].replace("raw_", "pix_")
        a = trim(np.array(Image.open(pix).convert("RGBA")))
        if name == "sami_snowtuft":
            m = a[..., 3] > 0
            import scipy.ndimage as ndi
            r1 = m & ~ndi.binary_erosion(m)
            r2 = m & ~ndi.binary_erosion(m, iterations=2) & ~r1
            f = a.astype(float)
            f[r1, :3] = f[r1, :3] * 0.3 + GROUND * 0.7
            f[r2, :3] = f[r2, :3] * 0.65 + GROUND * 0.35
            a = f.astype(np.uint8)
        if name == "sami_glint":
            b = a.copy().astype(float)
            L = b[..., :3] @ [0.299, 0.587, 0.114]
            hi = (b[..., 3] > 0) & (L >= np.quantile(L[b[..., 3] > 0], 0.75))
            b[hi, :3] = np.minimum(255, b[hi, :3] * 1.2 + 20)
            a = np.concatenate([a, b.astype(np.uint8)], axis=1)
        Image.fromarray(a, "RGBA").save(os.path.join(OUT, name + ".png"))
        print(name, a.shape[1], "x", a.shape[0])


if __name__ == "__main__":
    main()
