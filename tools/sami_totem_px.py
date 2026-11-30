# -*- coding: utf-8 -*-
"""萨米密文板协语友军像素精灵（11-30 协调人：守卫 / 无人机原是占位圆点，用户在录像里看不出是什么）。

原作（PRTS 探索者的银凇止境 / 密文板研究，本因 族群类）：
  - 本因「崧格珐」协语：场上出现「斗志昂扬无人机」（敌人 Spine enemy_1106_byokai：四旋翼 + 蓝色广告箱）
  - 本因「索格娜」协语：场上出现「友方盾卫」（装置 盾卫，Spine char_spine/trap_024_npcsld/defaultskin/spine）
  - 原作两者都没有嘲讽（嘲讽等级 0）；盾卫有「列阵！：更容易受到敌方的攻击」+ 阻挡 3，本作的吸引范围是本作拟
做法（同 docs/365 B 方案：PRTS Spine 渲染 → 像素化 → 直接进包，11-18 / 11-19 用户批准）：
  1. tools/prts_spine.py（敌人表版本见 claude/sami-enemy-sprites；本次临时加 totem_drone = enemy_1106_byokai、totem_guard = trap_024_npcsld/defaultskin/spine）渲出待机 4 帧（build/prts_ref/totem_{guard,drone}/idle_f00–f03，同一缩放、脚底对齐）
  2. 四帧并集包围盒，按目标尺寸（@2x 像素）预乘 alpha BOX 缩小，alpha 二值（≥ 0.5）
  3. 不透明像素中位切分量化到 COLORS 色
  4. A1 月光（docs/396 §14.1）：伪高度法线点乘左上主光，受光面往月光冷白、背光面往冷蓝灰轻推；外圈描深冷色 OUTL，左上外缘提亮一档
  5. 出 game/art/world/npc/totem_<id>@2x.png（4 帧横排）与 @1x（2×2 预乘平均再二值）
用法：python tools/sami_totem_px.py   （先跑 prts_spine 出参照帧；参照帧在 build/，不进 git）
"""
import os, sys
import numpy as np
from PIL import Image
import scipy.ndimage as ndi

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import godot_runner as _GR
REF = os.path.join(_GR.common_root(), "build", "prts_ref")
OUT = os.path.join(ROOT, "game", "art", "world", "npc")
# 目标：盾卫按干员身高口径（idle 最高点到脚底约 78 @2x，docs/spec 干员尺度），无人机宽约同普通小怪
UNITS = {"guard": {"src": "totem_guard", "h": 74, "colors": 28},
         "drone": {"src": "totem_drone", "w": 76, "colors": 24}}
OUTL = np.array([28, 38, 52.0])     # 外描边：深冷色（比景物 OUTL 再深一档，单位要从雪地里跳出来）
COLD = np.array([94, 134, 162.0])   # 背光冷蓝灰
MOON = np.array([236, 246, 250.0])  # 受光月光冷白
LIGHT = np.array([-0.62, -0.62, 0.48])
LIGHT = LIGHT / np.linalg.norm(LIGHT)


def load_frames(src):
    fs = [np.asarray(Image.open(os.path.join(REF, src, "idle_f%02d.png" % k)).convert("RGBA")).astype(float) / 255.0 for k in range(4)]
    a = np.max([f[..., 3] for f in fs], axis=0)
    ys, xs = np.nonzero(a > 0.02)
    return fs, (xs.min(), ys.min(), xs.max() + 1, ys.max() + 1)


def shrink(f, box, size):
    x0, y0, x1, y1 = box
    c = f[y0:y1, x0:x1]
    pm = np.dstack([c[..., :3] * c[..., 3:4], c[..., 3:4]])
    im = Image.fromarray((pm * 255).round().astype(np.uint8), "RGBA")   # 预乘后按 RGBA 缩小，边缘不混黑
    r = np.asarray(im.resize(size, Image.BOX)).astype(float) / 255.0
    al = r[..., 3]
    rgb = np.where(al[..., None] > 1e-3, r[..., :3] / np.maximum(al[..., None], 1e-3), 0)
    return np.clip(rgb, 0, 1) * 255.0, al >= 0.5


def relight(rgb, m):
    L = rgb @ [0.299, 0.587, 0.114]
    h = ndi.gaussian_filter(np.minimum(ndi.distance_transform_edt(m), 5.0), 1.0)
    gy, gx = np.gradient(h)
    n = np.dstack([-gx, -gy, np.full_like(h, 0.9)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    d = n @ LIGHT
    ys = np.nonzero(m)[0]
    t = (np.arange(m.shape[0])[:, None] - ys.min()) / max(1, ys.max() - ys.min())
    d = d + (0.2 - 0.4 * t)   # 上亮下暗
    lit = np.clip(d, 0, 1)[..., None]
    shd = np.clip(-d, 0, 1)[..., None]
    out = rgb + (MOON - rgb) * lit * 0.18
    out = out + (COLD - out) * shd * 0.22
    # 深色（黑盾、机身）偏冷一档，不发灰
    dark = (L < 70)[..., None]
    out = np.where(dark, out + (np.array([30, 44, 60.0]) - out) * 0.25, out)
    pad = np.pad(m, 1)
    rim = m & (~pad[:-2, 1:-1] | ~pad[1:-1, :-2])   # 上方或左方是空 = 左上受光外缘
    out[rim] = out[rim] + (MOON - out[rim]) * 0.35
    return np.clip(out, 0, 255)


def outline(rgb, m):
    """外面加 1 像素深冷描边（只在右 / 下 / 左 / 上四邻，不加对角，免得糊）"""
    ring = ndi.binary_dilation(m, structure=np.array([[0, 1, 0], [1, 1, 1], [0, 1, 0]], bool)) & ~m
    rgb = rgb.copy()
    rgb[ring] = OUTL
    return rgb, m | ring


def quantize(frames, colors):
    """四帧一起量化（同一套色，不闪）"""
    allpx = np.concatenate([f[0][f[1]] for f in frames]).astype(np.uint8)
    pal_img = Image.fromarray(allpx.reshape(1, -1, 3), "RGB").quantize(colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    out = []
    for rgb, m in frames:
        q = Image.fromarray(rgb.astype(np.uint8), "RGB").quantize(palette=pal_img, dither=Image.Dither.NONE).convert("RGB")
        out.append((np.asarray(q).astype(float), m))
    return out


def build(uid, spec):
    fs, box = load_frames(spec["src"])
    bw, bh = box[2] - box[0], box[3] - box[1]
    s = spec["h"] / bh if "h" in spec else spec["w"] / bw
    w = int(round(bw * s / 2.0)) * 2
    h = int(round(bh * s / 2.0)) * 2
    frames = [shrink(f, box, (w, h)) for f in fs]
    frames = quantize(frames, spec["colors"])
    res = []
    for rgb, m in frames:
        rgb = relight(rgb, m)
        rgb = np.pad(rgb, ((2, 2), (2, 2), (0, 0)))
        m = np.pad(m, 2)
        rgb, m = outline(rgb, m)
        res.append(np.dstack([rgb, m * 255.0]).astype(np.uint8))
    strip = np.concatenate(res, axis=1)
    Image.fromarray(strip, "RGBA").save(os.path.join(OUT, "totem_%s@2x.png" % uid))
    # @1x：2×2 预乘平均再二值
    a = strip.astype(float) / 255.0
    pm = np.dstack([a[..., :3] * a[..., 3:4], a[..., 3:4]])
    H, W = pm.shape[0] // 2 * 2, pm.shape[1] // 2 * 2
    q = pm[:H, :W].reshape(H // 2, 2, W // 2, 2, 4).mean(axis=(1, 3))
    al = q[..., 3]
    rgb = np.where(al[..., None] > 1e-3, q[..., :3] / np.maximum(al[..., None], 1e-3), 0)
    one = np.dstack([rgb * 255, (al >= 0.5) * 255.0]).astype(np.uint8)
    Image.fromarray(one, "RGBA").save(os.path.join(OUT, "totem_%s@1x.png" % uid))
    fw = res[0].shape[1]
    print(uid, "frame", fw, "x", res[0].shape[0], "strip", strip.shape[1], "x", strip.shape[0])


if __name__ == "__main__":
    for k, v in UNITS.items():
        build(k, v)
