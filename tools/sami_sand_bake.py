# -*- coding: utf-8 -*-
"""萨米结局四「时光之沙」双王场地的地面贴图（docs/393 §13.6；11-25 用户认可的 B2 方向，F:/ArknightsSurvivors_build/sami-map-art/sand_arena_B2_1125.jpg）。

素材来源：GCP Vertex Gemini（tools/imagegen/pixgen.py）——
  sami_sand_b      分层沙丘地面（外圈沙丘脊 → 风蚀坡 → 中心平沙，无沙陷、无道具）
  sami_sand_props  道具图集（木桶 / 板条箱 / 板车 / 木板 / 绞盘 / 石板块 / 车轮，洋红底）
产物：game/art/world/sami/sand_arena.png，1040 × 640 美术像素（1 美术像素 = 2 世界像素，与萨米雪地图同一像素格），
  画在场地中心（2080 × 1280 世界像素，盖住半径 520 的场地）；运行时在四周镜像平铺，见 themes/sami/mech/mech_sand.gd。
做法同示意图：像素化 → 往均值收（低对比）→ 10 阶色（场地边外压暗一档改在运行时逐顶点乘，烘进贴图会被量化成一圈色阶）→
  道具按干员身高（约 20 美术像素）定尺寸、≤12 色，成簇放在场地边外侧（离贴图边 ≥ 40，镜像平铺时不贴着出双份）。

用法：python tools/sami_sand_bake.py [--src build/imagegen]
"""
import argparse, glob, os
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "art", "world", "sami", "sand_arena.png")
AW, AH = 1040, 640
CX, CY = AW // 2, AH // 2
EDGE = 260   # 场地边（世界半径 520）
WIDTHS = {"barrel": 11, "barrel2": 20, "crate": 13, "cart": 26, "planks": 18, "winch": 16, "slabchunk": 18, "wheel": 12}
# 簇：中心（美术像素）+ [名字, dx, dy（脚底）]
CLUSTERS = [
    ((287, 160), [("cart", -4, -10), ("barrel2", 20, -4), ("barrel", -20, 2), ("planks", 10, 16)]),
    ((753, 160), [("winch", -12, -8), ("crate", 10, 2), ("barrel", -30, 0)]),
    ((760, 486), [("cart", 4, 0), ("planks", 30, 14), ("wheel", -20, 10)]),
    ((282, 486), [("slabchunk", -6, -4), ("barrel2", 20, 14), ("crate", -24, 20)]),
    ((505, 52), [("planks", 0, 0), ("barrel", -20, -4)]),
    ((540, 594), [("wheel", -14, 0), ("slabchunk", 16, 2)]),
    ((214, 330), [("barrel", 0, 0)]),
    ((828, 304), [("crate", 0, 0)]),
]


def raw(src, tag):
    return sorted(glob.glob(os.path.join(src, tag, "raw_*.png")))[-1]


def magenta_mask(a):
    return (a[..., 0] > 0.6) & (a[..., 2] > 0.6) & (a[..., 1] < 0.42) & (a[..., 0] - a[..., 1] > 0.3)


def defringe(rgba):
    a = rgba.astype(float)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    m = (r > g + 6) & (b > g + 12)
    L = 0.299 * r + 0.587 * g + 0.114 * b
    a[m, 0] = L[m] * 0.92
    a[m, 1] = L[m] * 0.97
    a[m, 2] = L[m] * 1.06
    a[m & (r > g + 25) & (b > g + 25), 3] = 0
    return np.clip(a, 0, 255).astype(np.uint8)


def fit(img, w, h):
    s = max(w / img.width, h / img.height)
    img = img.resize((max(w, round(img.width * s)), max(h, round(img.height * s))), Image.LANCZOS)
    x, y = (img.width - w) // 2, (img.height - h) // 2
    return img.crop((x, y, x + w, y + h))


def pix_small(rgba, size):
    a = rgba.astype(float)
    pm = a.copy(); pm[..., :3] *= a[..., 3:4] / 255
    sm = np.asarray(Image.fromarray(pm.astype(np.uint8)).resize(size, Image.BOX)).astype(float)
    al2 = sm[..., 3]
    rgb = np.where(al2[..., None] > 0, sm[..., :3] * 255 / np.maximum(al2[..., None], 1), 0)
    return np.clip(rgb, 0, 255).astype(np.uint8), al2 > 110


def ground(src):
    im = fit(Image.open(raw(src, "sami_sand_b")).convert("RGBA"), AW, AH)
    rgb, _ = pix_small(np.asarray(im), (AW, AH))
    g = rgb.astype(float)
    m = g.reshape(-1, 3).mean(0)
    g = m + (g - m) * 0.8                                               # 整体低对比；场地边外压暗由运行时逐顶点乘（连续，不出色阶圈）
    q = Image.fromarray(np.clip(g, 0, 255).astype(np.uint8)).quantize(colors=10, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    return q.convert("RGBA")


def props(src):
    import scipy.ndimage as ndi
    sh = np.asarray(Image.open(raw(src, "sami_sand_props")).convert("RGB"))
    fg = ~ndi.binary_dilation(magenta_mask(sh.astype(float) / 255), iterations=2)
    lab, n = ndi.label(fg)
    sizes = ndi.sum(np.ones(fg.shape), lab, range(1, n + 1))
    ids = (np.argsort(sizes)[::-1][:8] + 1).tolist()
    rowh = sh.shape[0] / 2
    ids.sort(key=lambda i: (int(ndi.center_of_mass(lab == i)[0] // rowh), ndi.center_of_mass(lab == i)[1]))
    out = {}
    for nm, i in zip(["barrel", "barrel2", "crate", "cart", "planks", "winch", "slabchunk", "wheel"], ids):
        mm = lab == i
        ys, xs = np.nonzero(mm)
        rgba = defringe(np.dstack([sh, mm * 255]).astype(np.uint8))[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
        w = WIDTHS[nm]
        h = max(1, round(rgba.shape[0] * w / rgba.shape[1]))
        rr, keep = pix_small(rgba, (w, h))
        qq = np.asarray(Image.fromarray(rr).quantize(colors=12, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB"))
        out[nm] = Image.fromarray(np.dstack([qq, keep * 255]).astype(np.uint8), "RGBA")
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", default=os.path.join(ROOT, "build", "imagegen"))
    a = ap.parse_args()
    img = ground(a.src)
    pr = props(a.src)
    for (cx, cy), items in CLUSTERS:
        for nm, dx, dy in items:
            p = pr[nm]
            img.alpha_composite(p, (int(cx + dx - p.width / 2), int(cy + dy - p.height)))
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    img.convert("RGB").save(OUT, optimize=True)
    print(OUT, img.size)


if __name__ == "__main__":
    main()
