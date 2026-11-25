"""萨米标题页图层烘焙（11-25，用户定方向 1「暴风雪原」；同日改静止画面 + 原地吃草）
源（不进 git）：GCP Vertex 上的 Gemini（gemini-3.1-flash-image，pixgen 走 gcloud 令牌）出的图
  build/imagegen/sami_t1_{far,mid,front}   分层背景
  build/sami_graze/base.png                吃草底图（sami_t_graze_sheet 里的抬头站姿，放在 1024 洋红画布）
  build/imagegen/sami_graze_{eat,flick}    以底图为参照的局部重绘（低头吃 / 甩耳）
输出 game/themes/sami/ui/title/：
  far.png / mid.png / front.png  656×372 美术像素（屏幕 640×360 + 余量 16×12），各 ≤32 色；mid / front 透明底
  deer_graze.png                 角兽原地吃草 4 帧（低头吃 / 低头嚼 / 抬头张望 / 抬头甩耳），横排每格 64×64，朝右，脚底贴格底
用法：python tools/sami_title_bake.py [--src <imagegen 目录>]
"""
import argparse, glob, os
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "themes", "sami", "ui", "title")
LW, LH = 656, 372


def raw(src, tag):
    return sorted(glob.glob(os.path.join(src, "sami_" + tag, "raw_*.png")))[-1]


def magenta_mask(a):
    return (a[..., 0] > 0.6) & (a[..., 2] > 0.6) & (a[..., 1] < 0.42) & (a[..., 0] - a[..., 1] > 0.3)


def defringe(rgba):
    """抠洋红底后的紫边：偏洋红的像素换成同亮度冷灰，明显混了洋红的半透明雾直接去掉"""
    a = rgba.astype(float)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    m = (r > g + 6) & (b > g + 12)
    L = 0.299 * r + 0.587 * g + 0.114 * b
    a[m, 0] = L[m] * 0.92
    a[m, 1] = L[m] * 0.97
    a[m, 2] = L[m] * 1.06
    a[m & (r > g + 25) & (b > g + 25), 3] = 0
    return np.clip(a, 0, 255).astype(np.uint8)


def cut(path, grow=2):
    import scipy.ndimage as ndi
    im = np.asarray(Image.open(path).convert("RGB")).astype(float) / 255
    bg = ndi.binary_dilation(magenta_mask(im), iterations=grow)
    return defringe(np.dstack([im * 255, (~bg) * 255]).astype(np.uint8))


def fit(img, w, h):
    s = max(w / img.width, h / img.height)
    img = img.resize((max(w, round(img.width * s)), max(h, round(img.height * s))), Image.LANCZOS)
    x, y = (img.width - w) // 2, (img.height - h) // 2
    return img.crop((x, y, x + w, y + h))


def pix(img, size, colors=32, thr=110):
    """预乘 alpha 方格均值缩到美术像素 → 不透明度二值 → 量化（无抖动）"""
    a = np.asarray(img.convert("RGBA")).astype(float)
    pm = a.copy()
    pm[..., :3] *= a[..., 3:4] / 255
    sm = np.asarray(Image.fromarray(pm.astype(np.uint8)).resize(size, Image.BOX)).astype(float)
    al = sm[..., 3]
    rgb = np.where(al[..., None] > 0, sm[..., :3] * 255 / np.maximum(al[..., None], 1), 0)
    keep = al > thr
    q = np.asarray(Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8)).quantize(colors=colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB"))
    return Image.fromarray(np.dstack([q, keep * 255]).astype(np.uint8), "RGBA")


def fade_top(img, y0, soft):
    """中景层原图顺手画了天空：y0 以上渐隐"""
    a = np.asarray(img).copy()
    h = a.shape[0]
    k = np.clip((np.arange(h)[:, None] / h - y0) / soft, 0, 1)
    a[..., 3] = (a[..., 3] * k).astype(np.uint8)
    return Image.fromarray(a)


def sky_key(img, y0, y1):
    """中景层原图顺手画了天空：按亮度去掉。保留门槛随高度升高——y0 以上只留暗像素（林线），到 y1 全留；
    边界跟着画面明暗走，不出现一条直的横线"""
    a = np.asarray(img).copy().astype(float)
    h = a.shape[0]
    L = (a[..., :3] @ np.array([0.299, 0.587, 0.114])) / 255
    yy = np.arange(h)[:, None] / h
    thr = 0.3 + np.clip((yy - y0) / (y1 - y0), 0, 1) * 0.75
    a[..., 3] = a[..., 3] * np.clip((thr - L) / 0.05, 0, 1)
    return Image.fromarray(a.astype(np.uint8))


GW, GH = 64, 64      # 吃草帧格
GRAZE_H = 56         # 抬头站姿（含角）高；四帧同一比例


def graze_frames(src):
    """原地吃草帧（11-25 用户：鹿常驻原地吃草；帧条用 GCP 上的 Gemini 自己出，防闪烁）。
    同一张底图（build/sami_graze/base.png：Gemini 吃草图集里的抬头站姿，放在 1024 洋红画布上）做局部重绘：
      · 低头吃（eat）：Gemini 以底图为参照只改头颈 → 左半身（x < 520）换回底图原像素、y < 480 的残角清掉，保证身体和后腿与抬头帧逐像素相同；
      · 低头嚼：吃帧像素化后，只把嘴部（最右下的 6×4 美术像素）上移 1 像素；
      · 抬头张望：底图本身；
      · 抬头甩耳：底图，只把耳朵一小块（x 500–610、y 330–440）换成 Gemini 甩耳图。
    四帧同一个裁切框、同一个缩放、合起来量化成一套调色板 → 脚底基线、身体轮廓、颜色全部一致。"""
    import scipy.ndimage as ndi
    gd = os.path.join(ROOT, "build", "sami_graze")
    base = np.asarray(Image.open(os.path.join(gd, "base.png")).convert("RGB")).copy()
    eat = np.asarray(Image.open(raw(src, "graze_eat")).convert("RGB").resize((1024, 1024))).copy()
    flick = np.asarray(Image.open(raw(src, "graze_flick")).convert("RGB").resize((1024, 1024))).copy()
    mag = np.array([255, 0, 255], np.uint8)
    eat[:, :520] = base[:, :520]
    eat[:480, 520:] = mag
    up_flick = base.copy()
    up_flick[330:440, 500:610] = flick[330:440, 500:610]
    raws = [eat, base, up_flick]
    alphas = []
    for im in raws:
        fg = ~ndi.binary_dilation(magenta_mask(im.astype(float) / 255), iterations=2)
        lab, n = ndi.label(fg)
        if n > 1:
            sizes = ndi.sum(np.ones(fg.shape), lab, range(1, n + 1))
            fg = lab == int(np.argmax(sizes)) + 1
        alphas.append(fg)
    allm = np.any(alphas, 0)
    ys, xs = np.nonzero(allm)
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    k = GRAZE_H / float((np.nonzero(alphas[1])[0].max() + 1) - np.nonzero(alphas[1])[0].min())
    size = (max(1, round((x1 - x0) * k)), max(1, round((y1 - y0) * k)))
    smalls = []
    for im, al in zip(raws, alphas):
        rgba = defringe(np.dstack([im, al * 255]).astype(np.uint8))[y0:y1, x0:x1]
        a = rgba.astype(float)
        pm = a.copy(); pm[..., :3] *= a[..., 3:4] / 255
        sm = np.asarray(Image.fromarray(pm.astype(np.uint8)).resize(size, Image.BOX)).astype(float)
        al2 = sm[..., 3]
        rgb = np.where(al2[..., None] > 0, sm[..., :3] * 255 / np.maximum(al2[..., None], 1), 0)
        smalls.append((np.clip(rgb, 0, 255).astype(np.uint8), al2 > 110))
    # 一套调色板：三张拼起来一起量化
    cat = Image.fromarray(np.concatenate([r for r, _ in smalls], 1))
    pal = cat.quantize(colors=20, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    frames = []
    for rgb, keep in smalls:
        q = np.asarray(Image.fromarray(rgb).quantize(palette=pal, dither=Image.Dither.NONE).convert("RGB"))
        frames.append(np.dstack([q, keep * 255]).astype(np.uint8))
    eat_f, up_f, flick_f = frames
    # 嚼：嘴部（最右下角的不透明像素附近 6×4）上移 1 像素
    chew = eat_f.copy()
    op = eat_f[..., 3] > 0
    ys2, xs2 = np.nonzero(op[:, int(op.shape[1] * 0.6):])
    xs2 = xs2 + int(op.shape[1] * 0.6)
    yb = ys2.max()
    mx = xs2[ys2 >= yb - 2].max()
    bx0, bx1, by0, by1 = max(0, mx - 5), mx + 1, max(1, yb - 3), yb + 1
    chew[by0 - 1:by1 - 1, bx0:bx1] = eat_f[by0:by1, bx0:bx1]
    chew[by1 - 1, bx0:bx1, 3] = 0
    out = [eat_f, chew, up_f, flick_f]
    strip = Image.new("RGBA", (GW * 4, GH))
    w, h = out[0].shape[1], out[0].shape[0]
    for i, f in enumerate(out):
        strip.alpha_composite(Image.fromarray(f, "RGBA"), (i * GW + (GW - w) // 2, GH - h))
    strip.save(os.path.join(OUT, "deer_graze.png"), optimize=True)
    print("graze frames", [f.shape[:2] for f in out], "body px diff eat/up (left half)", int((eat_f[:, : w // 2] != up_f[:, : w // 2]).any(-1).sum()))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", default=os.path.join(ROOT, "build", "imagegen"))
    a = ap.parse_args()
    os.makedirs(OUT, exist_ok=True)
    far = fit(Image.open(raw(a.src, "t1_far")).convert("RGBA"), LW, LH)
    pix(far, (LW, LH)).save(os.path.join(OUT, "far.png"), optimize=True)
    mid = sky_key(fit(Image.fromarray(cut(raw(a.src, "t1_mid"))), LW, LH), 0.5, 0.7)
    pix(mid, (LW, LH)).save(os.path.join(OUT, "mid.png"), optimize=True)
    front = fit(Image.fromarray(cut(raw(a.src, "t1_front"))), LW, LH)   # 11-25 用户：画面静止，雪枝不摆
    pix(front, (LW, LH)).save(os.path.join(OUT, "front.png"), optimize=True)
    graze_frames(a.src)
    print("ok ->", OUT)


if __name__ == "__main__":
    main()
