# -*- coding: utf-8 -*-
"""萨米雪原地面细节贴花（11-26 雪原氛围加强，docs/396 §12）。

素材：GCP Vertex Gemini（tools/imagegen/pixgen.py gen --tag sami_snowdetail）出的 3×3 风蚀雪纹 / 冰裂 / 浅坑方块图。
做法：每块取内部 → 亮度高通（去掉整块明暗，只留雪纹 / 裂纹）→ 暗处画浅冰蓝、亮处画淡白，透明度跟高通幅度走 →
  乘不规则软边椭圆遮罩 → 盒式缩到 96 美术像素（= 192 世界像素）→ 透明度量化 5 档（像素感，不出柔光盘）。
产物：game/art/world/sami/sami_detail.png，9 块横排 96 × 96，运行时由 map._bake_decals 按格哈希烘进地面区块（在小景物之下）。
用法：python tools/sami_snow_detail.py [raw.png]
"""
import glob, os, sys
import numpy as np
from PIL import Image
import scipy.ndimage as ndi

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "art", "world", "sami", "sami_detail.png")
S = 96
DARK = np.array([110, 140, 182], float)   # 浅冰蓝（高调白雪版，11-26）
LIGHT = np.array([232, 238, 248], float)


def main():
    src = sys.argv[1] if len(sys.argv) > 1 else sorted(glob.glob(os.path.join(ROOT, "build", "imagegen", "sami_snowdetail", "raw_*_0.png")))[0]
    a = np.asarray(Image.open(src).convert("RGB")).astype(float)
    mag = (a[..., 0] > 200) & (a[..., 2] > 200) & (a[..., 1] < 120)
    lab, n = ndi.label(ndi.binary_erosion(~mag, iterations=4))
    sizes = ndi.sum(np.ones(mag.shape), lab, range(1, n + 1))
    ids = (np.argsort(sizes)[::-1][:9] + 1).tolist()
    boxes = [ndi.find_objects((lab == i).astype(int))[0] for i in ids]
    boxes.sort(key=lambda b: (b[0].start // 200, b[1].start))
    sheet = np.zeros((S, S * 9, 4), np.uint8)
    yy, xx = np.mgrid[0:S, 0:S]
    for k, (sy, sx) in enumerate(boxes):
        h, w = sy.stop - sy.start, sx.stop - sx.start
        c = a[sy.start + h // 7: sy.stop - h // 7, sx.start + w // 7: sx.stop - w // 7]
        L = c @ [0.299, 0.587, 0.114]
        hp = L - ndi.gaussian_filter(L, 10)
        hp = np.asarray(Image.fromarray(hp.astype(np.float32)).resize((S, S), Image.BOX))
        sd = hp.std() + 1e-6
        dk = np.clip(-hp / sd - 0.4, 0, 2.5) / 2.5
        lt = np.clip(hp / sd - 0.6, 0, 2.5) / 2.5
        rng = np.random.default_rng(k)
        noise = ndi.gaussian_filter(rng.standard_normal((S, S)), 7)
        noise /= np.abs(noise).max()
        r = np.hypot((xx - S / 2) / (S * 0.46), (yy - S / 2) / (S * 0.38)) + noise * 0.22
        m = np.clip((1.0 - r) / 0.45, 0, 1) ** 1.3
        al = np.maximum(dk * 0.75, lt * 0.45) * m
        col = np.where((dk >= lt)[..., None], DARK, LIGHT)
        al = np.round(al * 4) / 4 * 0.8          # 5 档
        out = np.dstack([col, al * 255]).astype(np.uint8)
        sheet[:, k * S:(k + 1) * S] = out
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    Image.fromarray(sheet, "RGBA").save(OUT, optimize=True)
    print(OUT, sheet.shape)


if __name__ == "__main__":
    main()
