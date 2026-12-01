# -*- coding: utf-8 -*-
"""萨米地图景物统一打光（11-27 用户选 A1「均匀月光」；docs/396 §14.1 色板）。

输入：各景物「未打光」原图（git show，脚本可重复跑、不会叠加）：
  旧景物取 8a8eae472（GCP 出图原版），11-27 形状返工的 4 件（枯草丛 / 积雪隆起 / 红菇 / 倒伏原木）取 366e7c5cb。
做法（只改颜色，不改形状 / 尺寸）：
  1. 描边：外圈黑描边 → 深冷色 OUTL；内部黑线：两侧都是亮面的提成 IN_L，其余 IN_D；本身深色的大块（树干、灌丛）不算线，只偏冷 25%。
  2. 月光从左上来（LIGHT）：外形算伪高度 → 法线 → 与主光点积；受光面往月光冷白 MOON、背光面往冷蓝灰 COLD。
  3. 积雪亮边（RIM 里的树 / 石头 / 原木 / 山脊 / 鹿角）：上方是透明的外缘像素 = 雪顶，换成 SNOW、往里一格半混；
     左侧是透明的外缘像素只在厚实处（3×3 不透明 ≥ 7）才算受光边，细枝不整条刷白。亮边一侧不再描深色。
  4. 红菇压暗：A 档进游戏（sami_mushroom），B 档（更压）只出到 --outb 目录给审。
用法：python tools/sami_props_light.py [--outb 目录]
"""
import argparse, io, os, subprocess
import numpy as np
from PIL import Image
import scipy.ndimage as ndi

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "art", "world", "sami")
OLD, NEW = "8a8eae472", "366e7c5cb"   # 灌丛 11-30 起由 tools/sami_shrub_gen.py 生成，不在这里重打光
SRC = {"prop_sami_tree": OLD, "prop_sami_deadtree": OLD, "prop_sami_icerock": OLD, "terrain_sami_ridge": OLD,
       "sami_stones": OLD, "sami_antler": OLD, "sami_glint": OLD,
       "prop_sami_logs": NEW, "sami_grass": NEW, "sami_snowtuft": NEW, "sami_mushroom": NEW}
RIM = {"prop_sami_tree", "prop_sami_deadtree", "prop_sami_icerock", "terrain_sami_ridge", "sami_stones", "prop_sami_logs", "sami_antler"}
FRAMES = {"sami_glint": 2}
OUTL = np.array([44, 58, 76.0])      # 外描边：深冷色（标题页暗部提一档）
IN_D = np.array([70, 90, 112.0])     # 内线（暗部之间）
IN_L = np.array([134, 164, 186.0])   # 内线（两侧都是亮面）
COLD = np.array([94, 134, 162.0])    # 背光冷蓝灰
MOON = np.array([236, 246, 250.0])   # 受光月光冷白
SNOW = np.array([230, 242, 248.0])   # 积雪亮边
LIGHT = np.array([-0.62, -0.62, 0.48])
LIGHT = LIGHT / np.linalg.norm(LIGHT)


def src(name):
    b = subprocess.run(["git", "show", "%s:game/art/world/sami/%s.png" % (SRC[name], name)], cwd=ROOT, capture_output=True, check=True).stdout
    return np.array(Image.open(io.BytesIO(b)).convert("RGBA")).astype(float)


def lum(rgb):
    return rgb @ [0.299, 0.587, 0.114]


def relight(a, rim):
    rgb, al = a[..., :3].copy(), a[..., 3]
    m = al > 0
    L = lum(rgb)
    dark = m & (L < 48)
    outer = m & ~ndi.binary_erosion(m, structure=np.ones((3, 3)))
    # 1) 描边
    bright = m & (L >= 150)
    nb = ndi.uniform_filter(bright.astype(float), 3) * 9
    dn = ndi.uniform_filter(dark.astype(float), 3) * 9
    line = dark & ~outer & (dn <= 4.5)
    mass = dark & ~outer & ~line
    rgb[dark & outer] = OUTL
    rgb[line & (nb >= 4)] = IN_L
    rgb[line & (nb < 4)] = IN_D
    rgb[mass] = rgb[mass] + (IN_D - rgb[mass]) * 0.25
    # 2) 月光：伪高度 → 法线
    h = ndi.distance_transform_edt(m)
    h = ndi.gaussian_filter(np.minimum(h, 6.0), 1.2)
    gy, gx = np.gradient(h)
    n = np.dstack([-gx, -gy, np.full_like(h, 0.9)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    d = n @ LIGHT
    ys = np.nonzero(m)[0]
    if ys.size:
        t = (np.arange(a.shape[0])[:, None] - ys.min()) / max(1, ys.max() - ys.min())
        d = d + (0.25 - 0.5 * t)
    body = m & ~dark
    Lb = lum(rgb)
    lit = np.clip(d, 0, 1)[..., None]
    shd = np.clip(-d, 0, 1)[..., None]
    snow = (Lb >= 150)[..., None]
    out = np.where(snow, rgb + (MOON - rgb) * lit * 0.35, rgb * (1.0 + 0.10 * lit))
    out = out + (COLD - out) * shd * np.where(snow, 0.45, 0.3)
    rgb[body] = out[body]
    # 3) 积雪亮边（左上）
    if rim:
        pad = np.pad(m, 1)
        up_empty = ~pad[:-2, 1:-1]
        left_empty = ~pad[1:-1, :-2]
        thick = ndi.uniform_filter(m.astype(float), 3) * 9 >= 7
        edge = m & (up_empty | (left_empty & thick))
        rgb[edge] = SNOW
        inner = m & ~edge & ndi.binary_dilation(edge, structure=np.array([[0, 0, 0], [0, 0, 0], [0, 1, 0]], bool))  # 雪顶下面一格
        rgb[inner] = rgb[inner] + (SNOW - rgb[inner]) * 0.45
    return np.dstack([np.clip(rgb, 0, 255), al]).astype(np.uint8)


def mush(a, s_mul, v_mul):
    rgb = a[..., :3].astype(float) / 255
    red = (a[..., 3] > 0) & (rgb[..., 0] > rgb[..., 1] + 0.12) & (rgb[..., 0] > rgb[..., 2] + 0.08)
    g = lum(rgb * 255)[..., None] / 255
    t = (g + (rgb - g) * s_mul) * v_mul
    out = a.copy().astype(float)
    out[red, :3] = np.clip(t[red] * 255, 0, 255)
    return out.astype(np.uint8)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--outb", default="")
    o = ap.parse_args()
    for nm in SRC:
        a = src(nm)
        fr = FRAMES.get(nm, 1)
        w = a.shape[1] // fr
        lit = np.concatenate([relight(a[:, i * w:(i + 1) * w], nm in RIM) for i in range(fr)], axis=1)
        if nm == "sami_mushroom":
            Image.fromarray(mush(lit, 0.72, 0.86), "RGBA").save(os.path.join(OUT, nm + ".png"))
            if o.outb:
                Image.fromarray(mush(lit, 0.55, 0.74), "RGBA").save(os.path.join(o.outb, "sami_mushroom_b.png"))
        else:
            Image.fromarray(lit, "RGBA").save(os.path.join(OUT, nm + ".png"))
        print(nm, lit.shape[1], "x", lit.shape[0])


if __name__ == "__main__":
    main()
