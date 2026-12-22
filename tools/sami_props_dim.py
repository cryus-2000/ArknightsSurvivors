# -*- coding: utf-8 -*-
"""雪地上太亮的小景物压暗两档（docs/396 §15，旋钮 render/props_dim，缺省不用）。

来由：半埋雪里的鹿角是雪地上最亮的一块，游戏里过一遍提亮和冷色调以后整件顶到近白，角和雪糊成一个颜色，远看像会发光的珊瑚、像掉落物。
做法：只改明暗，不改形状 / 尺寸 / 描边。亮度沿雪地自己的色阶（LEVELS，取自 sami_props_light.py 与 sami_shrub_gen.py 的几档颜色）往下挪 STEP 档，
每个像素按亮度比例整体压，原来偏暖的角、偏蓝的雪各自的色相都留着。
输出 <名字>_d.png；地图 json 的 dim 表写「原名 → 压暗的那张」。

用法：py -3.12 tools/sami_props_dim.py [--step 2]
"""
import argparse, os
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART = os.path.join(ROOT, "game", "art", "world", "sami")
NAMES = ["sami_antler"]
# 雪地色阶（亮度，从暗到亮）：外描边 44,58,76 / 内暗线 70,90,112 / 背光 94,134,162 / 亮面内线 134,164,186 / 雪影 167,205,221 / 雪顶 230,242,248
LEVELS = np.array([57.0, 87.0, 127.0, 159.0, 198.0, 240.0])
W = np.array([0.2126, 0.7152, 0.0722])


def dim(a, step):
    rgb, al = a[..., :3].astype(float), a[..., 3]
    L = rgb @ W
    p = np.interp(L, LEVELS, np.arange(len(LEVELS)))          # 现在在第几档（带小数）
    q = np.maximum(p - step, np.minimum(p, 1.0))              # 往下挪 step 档；本来就暗的（内暗线以下、描边）不动
    L2 = np.where(L > LEVELS[-1], np.interp(q, np.arange(len(LEVELS)), LEVELS) * L / LEVELS[-1], np.interp(q, np.arange(len(LEVELS)), LEVELS))
    k = np.where(L > LEVELS[0], L2 / np.maximum(L, 1.0), 1.0)
    out = np.clip(rgb * np.minimum(k, 1.0)[..., None], 0, 255)
    return np.dstack([np.where((al > 0)[..., None], np.round(out), rgb), al]).astype(np.uint8)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--step", type=float, default=2.0)
    o = ap.parse_args()
    for n in NAMES:
        a = np.array(Image.open(os.path.join(ART, n + ".png")).convert("RGBA"))
        b = dim(a, o.step)
        assert (a[..., 3] == b[..., 3]).all()
        Image.fromarray(b, "RGBA").save(os.path.join(ART, n + "_d.png"), optimize=True)
        m = a[..., 3] > 0
        print(n, "%d×%d" % (a.shape[1], a.shape[0]), "平均亮度 %.0f → %.0f，最亮 %.0f → %.0f" % (
            (a[m][:, :3] @ W).mean(), (b[m][:, :3] @ W).mean(), (a[m][:, :3] @ W).max(), (b[m][:, :3] @ W).max()))


if __name__ == "__main__":
    main()
