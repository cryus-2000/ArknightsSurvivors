"""萨米标题页图层烘焙（11-25，用户定方向 1「暴风雪原」）
源：pixgen（Gemini，gemini-3.1-flash-image）出的分层原图 build/imagegen/sami_t1_* 与 sami_t_leap_sheet（不进 git）。
输出 game/themes/sami/ui/title/：
  far.png / mid.png / front.png  656×372 美术像素（屏幕 640×360 + 视差余量 16×12），各 ≤32 色；mid / front 透明底
  deer_leap.png                  角兽跳跃占位帧条（Gemini 试做 6 帧抠出）：横排 6 格，每格 FW×FH，朝右，脚底贴格底；
                                 Codex 正式帧条同格式替换（单子 Claude outputs/codex_brief_sami_title_deer_1125.md）
用法：python tools/sami_title_bake.py [--src <imagegen 目录>]
"""
import argparse, glob, os
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "themes", "sami", "ui", "title")
LW, LH = 656, 372
FW, FH = 96, 64      # 帧格（美术像素）
BODY_H = 52          # 6 帧里最高一帧的高（含角）：中景靠前的雪面上（11-25 第三次：34 太小太淡、几乎看不见）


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


def leap_frames(src):
    import scipy.ndimage as ndi
    sheet = Image.open(raw(src, "t_leap_sheet")).convert("RGB")
    sa = np.asarray(sheet).astype(float) / 255
    nm = ~magenta_mask(sa)
    cols = np.nonzero(nm.mean(0) > 0.3)[0]
    rows = np.nonzero(nm.mean(1) > 0.3)[0]
    X0, X1, Y0, Y1 = cols.min(), cols.max() + 1, rows.min(), rows.max() + 1
    out = []
    for i in range(6):
        x0 = int(X0 + (X1 - X0) * i / 6) + 4
        x1 = int(X0 + (X1 - X0) * (i + 1) / 6) - 4
        a = sa[Y0 + 4:Y1 - 4, x0:x1]
        L = a @ np.array([0.299, 0.587, 0.114])
        purple = (a[..., 0] > a[..., 1] + 0.02) & (a[..., 2] > a[..., 1] + 0.05)   # 淡紫地面 / 雾（混了洋红底）
        al = np.clip((L - 0.55) / 0.12, 0, 1) * (~magenta_mask(a)) * (~purple)
        rowfill = (al > 0.3).mean(1)   # 去掉底部地面亮带：从下往上，整行都亮（或全空）的行删掉
        yb = len(rowfill)
        while yb > 0 and (rowfill[yb - 1] > 0.45 or rowfill[yb - 1] == 0):
            yb -= 1
        al[yb:] = 0
        lab, n = ndi.label(al > 0.3)
        if n > 1:
            sizes = ndi.sum(np.ones_like(al), lab, range(1, n + 1))
            al = al * ndi.binary_dilation(lab == int(np.argmax(sizes)) + 1, iterations=4)
        fr = Image.fromarray(np.dstack([a * 255, al * 255]).astype(np.uint8), "RGBA")
        out.append(fr.crop(fr.getchannel("A").point(lambda v: 255 if v > 40 else 0).getbbox()))
    return out


SWAY_N = 6           # 雪枝 / 枯草摆动帧数（一个完整来回）
SWAY_BOUGH = 2.4     # 枝梢最大竖向位移（美术像素）
SWAY_GRASS = 2.2     # 草梢最大横移
TRUNK_X, REACH = -40.0, 440.0   # 画外树干位置、到最远枝梢的水平距离（层坐标）
GRASS_X0, GRASS_Y0 = 0.55, 0.45


def front_frames(img):
    """前景逐帧摆动（11-25 第二次退回：着色器逐像素取整位移像扫描仪）：在 4 倍分辨率上做平滑形变（枝以画外树干为根、离根越远位移越大；
    草以下沿为根、越高越大），再各自像素化、统一用第 0 帧的调色板 → 每帧都是干净的像素图，帧间只有枝梢附近在变。
    输出 front.png（第 0 帧整张）+ front_sway.png：只放会变的矩形（各帧同一矩形，横排 SWAY_N 格），矩形位置写进 front_sway.json"""
    import json
    from scipy.ndimage import map_coordinates
    S = 4
    big = np.asarray(fit(img, LW * S, LH * S)).astype(float)
    H, W = big.shape[:2]
    yy, xx = np.mgrid[0:H, 0:W].astype(float)
    xl, yl = xx / S, yy / S                                   # 层坐标
    wb = np.clip((xl - TRUNK_X) / REACH, 0, 1) ** 1.7
    hg = np.clip((LH - yl) / (LH * (1 - GRASS_Y0)), 0, 1) ** 2
    grass = (xl > LW * GRASS_X0) & (yl > LH * GRASS_Y0)
    # 草区边缘软过渡（避免枝 / 草两种形变在交界处撕开）
    gk = np.clip((xl - LW * GRASS_X0) / 12, 0, 1) * np.clip((yl - LH * GRASS_Y0) / 12, 0, 1)
    pm = big.copy()
    pm[..., :3] *= pm[..., 3:4] / 255
    frames = []
    pal = None
    for k in range(SWAY_N):
        ph = 2 * np.pi * k / SWAY_N
        dyb = SWAY_BOUGH * np.sin(ph) * wb
        dxb = -SWAY_BOUGH * 0.3 * np.sin(ph) * wb * wb
        dxg = SWAY_GRASS * np.sin(ph + 0.8) * hg
        dx = (dxb * (1 - gk) + dxg * gk) * S
        dy = (dyb * (1 - gk)) * S
        out = np.stack([map_coordinates(pm[..., c], [yy - dy, xx - dx], order=1, mode="nearest") for c in range(4)], -1)
        al = out[..., 3:4]
        out[..., :3] = np.where(al > 0, out[..., :3] * 255 / np.maximum(al, 1), 0)
        im = Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), "RGBA")
        sm = np.asarray(im.resize((LW, LH), Image.BOX)).astype(float)
        keep = sm[..., 3] > 110
        rgb = Image.fromarray(sm[..., :3].astype(np.uint8))
        if pal is None:
            q = rgb.quantize(colors=32, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
            pal = q
        else:
            q = rgb.quantize(palette=pal, dither=Image.Dither.NONE)
        frames.append(np.dstack([np.asarray(q.convert("RGB")), keep * 255]).astype(np.uint8))
    Image.fromarray(frames[0], "RGBA").save(os.path.join(OUT, "front.png"), optimize=True)
    diff = np.zeros((LH, LW), bool)
    for f in frames[1:]:
        diff |= (f != frames[0]).any(-1)
    ys, xs = np.nonzero(diff)
    x0, x1, y0, y1 = int(xs.min()), int(xs.max()) + 1, int(ys.min()), int(ys.max()) + 1
    strip = Image.new("RGBA", ((x1 - x0) * SWAY_N, y1 - y0))
    for k, f in enumerate(frames):
        strip.paste(Image.fromarray(f[y0:y1, x0:x1], "RGBA"), (k * (x1 - x0), 0))
    strip.save(os.path.join(OUT, "front_sway.png"), optimize=True)
    with open(os.path.join(OUT, "front_sway.json"), "w", encoding="utf-8") as fh:
        json.dump({"n": SWAY_N, "rect": [x0, y0, x1 - x0, y1 - y0]}, fh)
    print("front sway rect", (x0, y0, x1 - x0, y1 - y0), "changed px", int(diff.sum()))


GW, GH = 64, 64      # 吃草帧格
GRAZE_H = 56         # 抬头站姿（含角）高；其余帧同一比例


def graze_frames(src):
    """原地吃草占位帧（11-25 用户：鹿常驻原地吃草）：Gemini 4 帧（低头吃 / 低头嚼 / 抬头张望 / 抬头甩耳），朝右。
    按列空隙切帧 → 抠洋红底 → 同一比例缩到抬头帧高 GRAZE_H → 以后蹄（底部 15% 行里最左的不透明像素）对齐、脚底贴格底"""
    import scipy.ndimage as ndi
    sheet = Image.open(raw(src, "t_graze_sheet")).convert("RGB")
    sa = np.asarray(sheet).astype(float) / 255
    fg = ~ndi.binary_dilation(magenta_mask(sa), iterations=2)
    # 每只鹿是一块连通区（角会伸进相邻帧的列范围，不能按列切）：取最大的 4 块、按 x 排序
    lab, n = ndi.label(fg)
    sizes = ndi.sum(np.ones(fg.shape), lab, range(1, n + 1))
    big = sorted((np.argsort(sizes)[::-1][:4] + 1).tolist(), key=lambda k: ndi.center_of_mass(lab == k)[1])
    frames = []
    for k in big:
        m = lab == k
        ys, xs = np.nonzero(m)
        y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
        al = ndi.binary_dilation(m, iterations=2)[y0:y1, x0:x1].astype(float)
        rgba = defringe(np.dstack([sa[y0:y1, x0:x1] * 255, al * 255]).astype(np.uint8))
        frames.append(Image.fromarray(rgba, "RGBA"))
    k = GRAZE_H / max(f.height for f in frames)
    pf = [pix(f, (max(1, round(f.width * k)), max(1, round(f.height * k))), 20) for f in frames]
    def rear(p):
        a = np.asarray(p)[..., 3] > 0
        h = a.shape[0]
        xs = np.nonzero(a[int(h * 0.85):].any(0))[0]
        return int(xs.min())
    strip = Image.new("RGBA", (GW * len(pf), GH))
    for i, p in enumerate(pf):
        strip.alpha_composite(p, (i * GW + 6 - rear(p) + 0, GH - p.height))
    strip.save(os.path.join(OUT, "deer_graze.png"), optimize=True)
    print("graze frames", len(pf), [p.size for p in pf])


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
    frs = leap_frames(a.src)
    k = BODY_H / max(f.height for f in frs)   # 6 帧同一比例
    strip = Image.new("RGBA", (FW * 6, FH))
    for i, f in enumerate(frs):
        p = pix(f, (max(1, round(f.width * k)), max(1, round(f.height * k))), 20)
        if p.width > FW:
            p = p.resize((FW, round(p.height * FW / p.width)), Image.NEAREST)
        pa = np.asarray(p).copy()   # 底部残留的地面亮条：从下往上，不透明宽度超过半帧的行清掉
        yb = pa.shape[0]
        while yb > 1 and ((pa[yb - 1, :, 3] > 0).sum() > 0.5 * pa.shape[1] or (pa[yb - 1, :, 3] > 0).sum() == 0):
            yb -= 1
        pa[yb:, :, 3] = 0
        p = Image.fromarray(pa).crop((0, 0, pa.shape[1], yb))
        strip.alpha_composite(p, (i * FW + (FW - p.width) // 2, FH - p.height))
    strip.save(os.path.join(OUT, "deer_leap.png"), optimize=True)
    print("ok ->", OUT)


if __name__ == "__main__":
    main()
