# -*- coding: utf-8 -*-
"""每主题调色表（docs/429 第 2 项）：以缺省 game/shaders/optical_lut.png（水月沿用）为底，按主题参数叠一层调色，写 16³ 展开 256×16 的 LUT。

    python tools/theme_lut.py sami            # 写 game/themes/sami/lut.png（中高画质）与 lut_grade.png（低画质 post 路径）
    python tools/theme_lut.py sami --preview a.png b.png   # 对照：b = grade(a)，a 为缺省表下的截图（实机：新表 = grade(缺省表)，与此一致；整张图都过，含 HUD）

萨米参数（docs/396 §14 A1 均匀月光）：暗部往背光冷面 #1E3446 / #5E86A2 拉、亮部微冷白、整体中低饱和压一点；
高饱和像素（预警红 / 伤害红 / 干员标志色）按饱和度保护，不被拉灰。
"""
import os, sys
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BASE = os.path.join(ROOT, "game", "shaders", "optical_lut.png")

PRESETS = {
    "sami": {
        "shadow_tint": (0.74, 0.88, 1.12),   # 暗部乘色（偏冷）；12-02 三档对照选中间档（docs/img/429/lut_variants_sami.png）
        "high_tint": (0.96, 1.0, 1.04),      # 亮部乘色（微冷白）
        "desat": 0.3,                         # 中低饱和压掉的比例
        "protect": (0.6, 0.9),                # 饱和度在此区间内逐渐不压（高饱和全保：预警红 / 伤害红 / 干员标志色）
        "warm_cool": 0.04,                    # 暖色（橙 / 褐）色相往冷挪的量（色相 0–1）
    },
}


def _rgb2hsv(c):
    mx = c.max(-1); mn = c.min(-1); d = mx - mn
    h = np.zeros_like(mx)
    m = d > 1e-6
    r, g, b = c[..., 0], c[..., 1], c[..., 2]
    i = m & (mx == r); h[i] = ((g - b)[i] / d[i]) % 6
    i = m & (mx == g) & ~(mx == r); h[i] = (b - r)[i] / d[i] + 2
    i = m & (mx == b) & ~(mx == r) & ~(mx == g); h[i] = (r - g)[i] / d[i] + 4
    h = h / 6.0
    s = np.where(mx > 1e-6, d / np.maximum(mx, 1e-6), 0)
    return h, s, mx


def grade(c, p):
    """c: (..., 3) 0–1"""
    h, s, v = _rgb2hsv(c)
    y = (c * np.array([0.2126, 0.7152, 0.0722])).sum(-1, keepdims=True)
    lo, hi = p["protect"]
    keep = np.clip((s - lo) / (hi - lo), 0, 1)[..., None]
    out = c.copy()
    # 暖色往冷挪：只动橙褐（色相 0.03–0.14），按非保护部分
    warm = ((h > 0.03) & (h < 0.14))[..., None] * (1 - keep)
    if p["warm_cool"] > 0:
        out = out * (1 - warm * 0.35) + warm * 0.35 * (y + (out - y) * np.array([0.9, 0.95, 1.12]))
    # 降饱和
    out = y + (out - y) * (1 - p["desat"] * (1 - keep))
    # 分色：暗部 / 亮部乘色，按亮度插值
    t = np.clip(y / 0.7, 0, 1)
    tint = np.array(p["shadow_tint"]) * (1 - t) + np.array(p["high_tint"]) * t
    out = out * (tint * (1 - keep) + keep)
    return np.clip(out, 0, 1)


def identity():
    i = np.arange(16, dtype=np.float32) / 15.0
    g, b, r = np.meshgrid(i, i, i, indexing="ij")   # 行 = g，列 = b * 16 + r
    return np.stack([r, g, b], -1).transpose(0, 1, 2, 3).reshape(16, 16, 16, 3).transpose(0, 1, 2, 3).reshape(16, 256, 3)


def build(theme):
    """lut.png = grade(缺省表)，中高画质 optical 用；lut_grade.png = grade(恒等表)，低画质 post 用（post 不带缺省 S 曲线）"""
    base = np.asarray(Image.open(BASE).convert("RGB")).astype(np.float32) / 255.0
    out = grade(base, PRESETS[theme])
    dst = os.path.join(ROOT, "game", "themes", theme, "lut.png")
    Image.fromarray((out * 255 + 0.5).astype(np.uint8)).save(dst)
    Image.fromarray((grade(identity(), PRESETS[theme]) * 255 + 0.5).astype(np.uint8)).save(os.path.join(ROOT, "game", "themes", theme, "lut_grade.png"))
    return dst


def apply_lut(img, lut):
    """CPU 版 lut_apply（与 optical.gdshader 一致：b 轴线性插值，r / g 最近邻近似）"""
    a = np.asarray(img.convert("RGB")).astype(np.float32) / 255.0
    L = np.asarray(lut.convert("RGB")).astype(np.float32) / 255.0
    r = np.rint(a[..., 0] * 15).astype(int); g = np.rint(a[..., 1] * 15).astype(int)
    b = a[..., 2] * 15; b0 = np.floor(b).astype(int); b1 = np.minimum(b0 + 1, 15); fb = (b - b0)[..., None]
    o = L[g, b0 * 16 + r] * (1 - fb) + L[g, b1 * 16 + r] * fb
    return Image.fromarray((o * 255 + 0.5).astype(np.uint8))


if __name__ == "__main__":
    th = sys.argv[1]
    d = build(th)
    print("写", d)
    if "--preview" in sys.argv:
        i = sys.argv.index("--preview")
        a = np.asarray(Image.open(sys.argv[i + 1]).convert("RGB")).astype(np.float32) / 255.0
        Image.fromarray((grade(a, PRESETS[th]) * 255 + 0.5).astype(np.uint8)).save(sys.argv[i + 2])
