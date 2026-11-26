# -*- coding: utf-8 -*-
"""萨米地图小景物 / 木栈架换成 GCP 出图（11-26，替掉 tools/sami_map_art.py 的程序占位，docs/396 §13）。

源：build/imagegen/<tag>/pix_*.png（tools/imagegen/pixgen.py gen + pixel --palette "" --colors 12 --margin 0，参照冰晶花 / 灌丛 / 冰岩）。
选定（按原图文件名排序的序号，0 起）：
  sami_snowtuft     ← sami_tuft2 2      雪丛：风压雪包 + 几根枯草
  sami_antler       ← sami_antler2 0    半埋雪里的脱落鹿角（原作Ⅱ层兽角）
  sami_mushroom     ← sami_mush2 2      雪里的红菇（原作Ⅰ层红菇）
  sami_glint        ← sami_glint2 1     冰晶碎簇，2 帧（第 2 帧最亮的面再提亮 = 一闪）
  prop_sami_scaffold← sami_scaffold 2   风化木栈架残骸（原作Ⅴ层无瑕花园地图边的木栈架），替掉程序「雪顶砖墙」prop_sami_wall
用法：python tools/sami_props_v2.py
"""
import glob, os
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GEN = os.path.join(ROOT, "build", "imagegen")
OUT = os.path.join(ROOT, "game", "art", "world", "sami")
PICK = {"sami_snowtuft": ("sami_tuft2", 2), "sami_antler": ("sami_antler2", 0), "sami_mushroom": ("sami_mush2", 2),
        "sami_glint": ("sami_glint2", 1), "prop_sami_scaffold": ("sami_scaffold", 2)}


def trim(a):
    ys, xs = np.nonzero(a[..., 3] > 0)
    return a[ys.min():ys.max() + 1, xs.min():xs.max() + 1]


def main():
    for name, (tag, i) in PICK.items():
        raws = sorted(glob.glob(os.path.join(GEN, tag, "raw_*.png")))
        pix = raws[i].replace("raw_", "pix_")
        a = trim(np.array(Image.open(pix).convert("RGBA")))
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
