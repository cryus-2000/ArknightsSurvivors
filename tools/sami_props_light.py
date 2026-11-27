# -*- coding: utf-8 -*-
"""萨米地图景物统一打光 + 描边改色（11-27 用户：新素材没有打光和阴影、和画面割裂；docs/396 §14）。

输入：各景物「未打光」原图，取自提交 8a8eae472（git show，脚本可重复跑、不会叠加）。
做法（只改颜色，不改形状 / 尺寸）：
  1. 描边：外圈黑描边 → 深冷色 OUT；内部黑线选择性保留——两侧都是亮面（雪 / 冰）的内线提成浅冷色 IN_L（不再是黑缝），
     其余内线用 IN_D（比外圈浅一档）；本身深色的大块（树干、灌丛）不算线，保留原色只偏冷 25%。
  2. 受光：场景主光从左上来（LIGHT）。由外形算伪高度（到边缘的距离，平滑）→ 法线 → 与主光点积：
     受光面提亮、雪面偏暖白；背光面往冷冰蓝 COLD 混（雪顶受光、背光偏冷蓝）。
  3. 红菇另出两档压暗（饱和度 / 明度往雪地靠）：sami_mushroom（A 档，缺省用）/ sami_mushroom_b（B 档，更压）。
用法：python tools/sami_props_light.py
"""
import io, os, subprocess
import numpy as np
from PIL import Image
import scipy.ndimage as ndi

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "art", "world", "sami")
SRC_REV = "8a8eae472"
NAMES = ["prop_sami_tree", "prop_sami_deadtree", "prop_sami_icerock", "prop_sami_scaffold", "terrain_sami_ridge",
         "sami_iceflower", "sami_stones", "sami_shrub", "sami_snowtuft", "sami_antler", "sami_mushroom", "sami_glint"]
FRAMES = {"sami_glint": 2}
OUTL = np.array([44, 56, 84.0])      # 外圈描边：深冷蓝灰（原 (8,14,24) 一类纯黑）
IN_D = np.array([70, 84, 116.0])     # 内线（暗部之间）
IN_L = np.array([128, 146, 182.0])   # 内线（两侧都是亮面）
COLD = np.array([118, 146, 196.0])   # 背光冷冰蓝
WARM = np.array([255, 252, 244.0])   # 受光雪面暖白
LIGHT = np.array([-0.62, -0.62, 0.48])   # 左上偏前
LIGHT = LIGHT / np.linalg.norm(LIGHT)


def src(name):
    b = subprocess.run(["git", "show", "%s:game/art/world/sami/%s.png" % (SRC_REV, name)], cwd=ROOT, capture_output=True, check=True).stdout
    return np.array(Image.open(io.BytesIO(b)).convert("RGBA")).astype(float)


def lum(rgb):
    return rgb @ [0.299, 0.587, 0.114]


def relight(a):
    rgb, al = a[..., :3].copy(), a[..., 3]
    m = al > 0
    L = lum(rgb)
    dark = m & (L < 48)
    outer = m & ~ndi.binary_erosion(m, structure=np.ones((3, 3)))
    # 1) 描边
    bright = m & (L >= 150)
    nb = ndi.uniform_filter(bright.astype(float), 3) * 9   # 3×3 邻域亮面数
    dn = ndi.uniform_filter(dark.astype(float), 3) * 9    # 3×3 邻域暗像素数：≤ 4 算细线，多了是本身深色的大块（树干、灌丛）
    line = dark & ~outer & (dn <= 4.5)
    mass = dark & ~outer & ~line
    rgb[dark & outer] = OUTL
    rgb[line & (nb >= 4)] = IN_L
    rgb[line & (nb < 4)] = IN_D
    rgb[mass] = rgb[mass] + (IN_D - rgb[mass]) * 0.25    # 深色大块保留原色，只偏冷一点
    # 2) 受光：伪高度 → 法线
    h = ndi.distance_transform_edt(m)
    h = ndi.gaussian_filter(np.minimum(h, 6.0), 1.2)
    gy, gx = np.gradient(h)
    n = np.dstack([-gx, -gy, np.full_like(h, 0.9)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    d = n @ LIGHT                                    # -1 背光 … 1 受光
    # 竖向：上半偏受光（雪顶），下半偏背光
    ys = np.nonzero(m)[0]
    if ys.size:
        t = (np.arange(a.shape[0])[:, None] - ys.min()) / max(1, ys.max() - ys.min())
        d = d + (0.25 - 0.5 * t)
    body = m & ~dark
    Lb = lum(rgb)
    lit = np.clip(d, 0, 1)[..., None]
    shd = np.clip(-d, 0, 1)[..., None]
    snow = (Lb >= 150)[..., None]
    out = rgb.copy()
    out = np.where(snow, out + (WARM - out) * lit * 0.35, out * (1.0 + 0.12 * lit))     # 受光：雪面往暖白、其余提亮
    out = out + (COLD - out) * shd * np.where(snow, 0.45, 0.28)                        # 背光：往冷冰蓝
    rgb[body] = out[body]
    return np.dstack([np.clip(rgb, 0, 255), al]).astype(np.uint8)


def mush(a, s_mul, v_mul):
    rgb = a[..., :3].astype(float) / 255
    mx, mn = rgb.max(2), rgb.min(2)
    red = (a[..., 3] > 0) & (rgb[..., 0] > rgb[..., 1] + 0.12) & (rgb[..., 0] > rgb[..., 2] + 0.08)
    g = lum(rgb * 255)[..., None] / 255
    t = rgb.copy()
    t = g + (t - g) * s_mul
    t = t * v_mul
    out = a.copy().astype(float)
    out[red, :3] = np.clip(t[red] * 255, 0, 255)
    return out.astype(np.uint8)


def main():
    for nm in NAMES:
        a = src(nm)
        fr = FRAMES.get(nm, 1)
        w = a.shape[1] // fr
        lit = np.concatenate([relight(a[:, i * w:(i + 1) * w]) for i in range(fr)], axis=1)
        if nm == "sami_mushroom":
            Image.fromarray(mush(lit, 0.72, 0.86), "RGBA").save(os.path.join(OUT, "sami_mushroom.png"))
            Image.fromarray(mush(lit, 0.55, 0.76), "RGBA").save(os.path.join(OUT, "sami_mushroom_b.png"))
        else:
            Image.fromarray(lit, "RGBA").save(os.path.join(OUT, nm + ".png"))
        print(nm, lit.shape[1], "x", lit.shape[0])


if __name__ == "__main__":
    main()
