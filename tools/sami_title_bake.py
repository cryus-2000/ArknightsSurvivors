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
    walk_frames(src, up_f, pal, k, (GW - w) // 2, GH - h)


def _pix_small(rgba, size):
    a = rgba.astype(float)
    pm = a.copy(); pm[..., :3] *= a[..., 3:4] / 255
    sm = np.asarray(Image.fromarray(pm.astype(np.uint8)).resize(size, Image.BOX)).astype(float)
    al2 = sm[..., 3]
    rgb = np.where(al2[..., None] > 0, sm[..., :3] * 255 / np.maximum(al2[..., None], 1), 0)
    return np.clip(rgb, 0, 255).astype(np.uint8), al2 > 110


def walk_frames(src, up_f, pal, k, ox, oy):
    """慢步走帧（11-25 用户：角兽「走走路，再吃草」）：GCP Gemini 以同一张底图出一排走路图（12 帧），
    只取每帧的腿（肚皮线以下）；肚皮线以上一律用抬头帧（底图）的原像素 → 身体、头、角与吃草帧逐像素相同，只有四腿交替；
    腿最收拢的帧（经过位）身体抬 1 像素做起伏。与吃草帧同一格子、同一落位（ox, oy）、同一调色板，脚底基线一致。"""
    import scipy.ndimage as ndi
    sheet = np.asarray(Image.open(raw(src, "walk_sheet")).convert("RGB"))
    fg = ~ndi.binary_dilation(magenta_mask(sheet.astype(float) / 255), iterations=2)
    lab, n = ndi.label(fg)
    sizes = ndi.sum(np.ones(fg.shape), lab, range(1, n + 1))
    ids = (np.argsort(sizes)[::-1][:12] + 1).tolist()
    cy = {i: ndi.center_of_mass(lab == i) for i in ids}
    rowh = sheet.shape[0] / 2
    ids.sort(key=lambda i: (int(cy[i][0] // rowh), cy[i][1]))
    h, w = up_f.shape[:2]
    upa = up_f[..., 3] > 0
    widths = upa.sum(1)
    wt = widths[: int(h * 0.8)].max()
    r = h - 1
    while r > 0 and widths[r] < 0.55 * wt:
        r -= 1
    y_leg = r + 1                                     # 肚皮线（以下是腿）
    def torso_cx(a, y):
        ys, xs = np.nonzero(a[max(0, y - 8):y])
        return xs.mean()
    cx_up = torso_cx(upa, y_leg)
    legs, spreads = [], []
    for i in ids:
        m = lab == i
        ys, xs = np.nonzero(m)
        y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
        rgba = defringe(np.dstack([sheet[y0:y1, x0:x1], m[y0:y1, x0:x1] * 255]).astype(np.uint8))
        kk = h / float(y1 - y0)                       # 每帧缩到与抬头帧同高
        rgb, keep = _pix_small(rgba, (max(1, round((x1 - x0) * kk)), h))
        q = np.asarray(Image.fromarray(rgb).quantize(palette=pal, dither=Image.Dither.NONE).convert("RGB"))
        fa = keep
        dx = int(round(cx_up - torso_cx(fa, y_leg)))
        leg = np.zeros((h, w, 4), np.uint8)
        for yy in range(y_leg, h):
            for xx in range(fa.shape[1]):
                tx = xx + dx
                if fa[yy, xx] and 0 <= tx < w:
                    leg[yy, tx, :3] = q[yy, xx]
                    leg[yy, tx, 3] = 255
        bx = np.nonzero(leg[h - 6:, :, 3].any(0))[0]
        spreads.append(bx.max() - bx.min() if len(bx) else 0)
        legs.append(leg)
    med = float(np.median(spreads))
    strip = Image.new("RGBA", (GW * len(legs), GH))
    for i, (leg, sp) in enumerate(zip(legs, spreads)):
        bob = 1 if sp < med else 0                     # 腿收拢（经过位）时身体抬 1 像素
        cell = np.zeros((GH, GW, 4), np.uint8)
        top = up_f[:y_leg]
        cell[oy - bob:oy - bob + y_leg, ox:ox + w][top[..., 3] > 0] = top[top[..., 3] > 0]
        lg = leg[y_leg:]
        sub = cell[oy + y_leg:oy + h, ox:ox + w]
        sub[lg[..., 3] > 0] = lg[lg[..., 3] > 0]
        if bob:   # 抬起后肚皮线下空出的一行用腿最上一行补齐
            row = leg[y_leg]
            cell[oy + y_leg - 1, ox:ox + w][row[..., 3] > 0] = row[row[..., 3] > 0]
        strip.paste(Image.fromarray(cell, "RGBA"), (i * GW, 0))
    strip.save(os.path.join(OUT, "deer_walk.png"), optimize=True)
    print("walk frames", len(legs), "y_leg", y_leg, "spreads", spreads)


BRANCH_SEQ = [(0, 0.0), (1, 0.0), (2, 0.5), (-2, 1.0), (1, 1.0), (-1, 1.0), (0, 1.0)]   # 每帧（枝梢竖向位移 美术像素, 去雪程度）：松动下坠 → 压弯 → 回弹 → 余振 → 停
BRANCH_R = 34.0      # 局部弯曲半径（离枝梢越近位移越大，半径外不动）


def front_and_branches(src):
    """前景 + 雪枝掉雪逐帧（11-25 用户：落雪要有动态感，只这一根枝的局部回弹）。
    front 与「去雪」局部重绘图（GCP Gemini 以前景原图为参照，只把三根最外枝梢的积雪去掉，像素对齐）都在 4 倍分辨率上处理：
    每根枝取枝梢附近一块，按 BRANCH_SEQ 逐帧：在去雪区域里把原图渐变成去雪图，再以枝梢为中心做局部竖向弯曲（离枝梢越远越不动），
    缩回美术像素、用前景同一套调色板（最近色）量化。第 0 帧与 front.png 逐像素相同，不会跳。"""
    import json
    import scipy.ndimage as ndi
    from scipy.ndimage import map_coordinates
    S = 4
    f4 = np.asarray(fit(Image.fromarray(cut(raw(src, "t1_front"))), LW * S, LH * S)).astype(float)
    n4 = np.asarray(fit(Image.fromarray(cut(raw(src, "front_nosnow"))), LW * S, LH * S)).astype(float)
    def down(a4):
        rgb, keep = _pix_small(a4.astype(np.uint8), (LW, LH))
        return rgb, keep
    rgb0, keep0 = down(f4)
    pal = Image.fromarray(rgb0).quantize(colors=32, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    def quant(rgb, keep):
        q = np.asarray(Image.fromarray(rgb).quantize(palette=pal, dither=Image.Dither.NONE).convert("RGB"))
        return np.dstack([q, keep * 255]).astype(np.uint8)
    front = quant(rgb0, keep0)
    Image.fromarray(front, "RGBA").save(os.path.join(OUT, "front.png"), optimize=True)
    # 去雪处：两图在美术像素上明显不同的地方 → 3 块最大的就是 3 根枝梢
    rgbn, keepn = down(n4)
    d = np.abs(rgb0.astype(float) - rgbn.astype(float)).sum(-1) / 3 > 18
    d &= keep0
    lab, n = ndi.label(ndi.binary_dilation(d, iterations=2))
    sizes = ndi.sum(np.ones(d.shape), lab, range(1, n + 1))
    ids = (np.argsort(sizes)[::-1][:3] + 1).tolist()
    branches = []
    for bi, i in enumerate(sorted(ids, key=lambda i: ndi.center_of_mass(lab == i)[1], reverse=True)):
        m = lab == i
        ys, xs = np.nonzero(m)
        tip = np.array([xs.max(), ys[xs == xs.max()].mean()])          # 最右端 = 枝梢
        x0, y0 = int(max(0, xs.min() - 14)) // 1, int(max(0, ys.min() - 16))
        x1, y1 = int(min(LW, xs.max() + 10)), int(min(LH, ys.max() + 14))
        m4 = ndi.gaussian_filter(np.kron(ndi.binary_dilation(m, iterations=2).astype(float), np.ones((S, S))), 3)[..., None]
        Y, X = np.mgrid[y0 * S:y1 * S, x0 * S:x1 * S].astype(float)
        dist = np.hypot(X / S - tip[0], Y / S - tip[1])
        w = np.clip(1 - dist / BRANCH_R, 0, 1) ** 1.5
        frames = []
        for dy, sn in BRANCH_SEQ:
            blend = f4 * (1 - sn * m4) + n4 * (sn * m4)
            win = blend[y0 * S:y1 * S, x0 * S:x1 * S]
            pm = win.copy(); pm[..., :3] *= pm[..., 3:4] / 255
            src_y = Y - dy * S * w - y0 * S
            src_x = X - x0 * S
            out = np.stack([map_coordinates(pm[..., c], [src_y, src_x], order=1, mode="nearest") for c in range(4)], -1)
            al = out[..., 3:4]
            out[..., :3] = np.where(al > 0, out[..., :3] * 255 / np.maximum(al, 1), 0)
            rgb, keep = _pix_small(np.clip(out, 0, 255).astype(np.uint8), (x1 - x0, y1 - y0))
            frames.append(quant(rgb, keep))
        # 弯曲半径外、去雪区外的像素钉死成 front 原像素（窗口边缘采样差异不会出现接缝）
        yy, xx = np.mgrid[y0:y1, x0:x1]
        far = (np.hypot(xx - tip[0], yy - tip[1]) > BRANCH_R + 1) & ~ndi.binary_dilation(m, iterations=3)[y0:y1, x0:x1]
        for fr in frames:
            fr[far] = front[y0:y1, x0:x1][far]
        # 第 0 帧应与 front 同块一致（同一管线、同一调色板）
        same = (frames[0] == front[y0:y1, x0:x1]).all(-1).mean()
        strip = Image.new("RGBA", ((x1 - x0) * len(frames), y1 - y0))
        for k, fr in enumerate(frames):
            strip.paste(Image.fromarray(fr, "RGBA"), (k * (x1 - x0), 0))
        strip.save(os.path.join(OUT, "branch_%d.png" % bi), optimize=True)
        branches.append({"rect": [x0, y0, x1 - x0, y1 - y0], "tip": [float(tip[0]), float(tip[1])], "n": len(frames)})
        print("branch", bi, "rect", (x0, y0, x1 - x0, y1 - y0), "tip", tip.round(1), "rest==front", round(float(same), 3))
    print("BRANCHES（抄进 title_bg.gd 常量）:", json.dumps(branches))
    return pal


def fx_frames(src, pal):
    """雪块散开 / 落地雪雾特效帧（GCP Gemini 特效图集）：上排 5 帧雪块下坠散开，下排取前 3 帧溅起的雪雾、再按稀疏度做 2 帧消散；
    同一比例缩到美术像素、用前景调色板量化（颜色与枝上积雪一致）"""
    import scipy.ndimage as ndi
    sh = np.asarray(Image.open(raw(src, "snowfx_sheet")).convert("RGB"))
    H, W = sh.shape[:2]
    def slices(y0, y1, xa, xb, n):
        band = sh[int(H * y0):int(H * y1), int(W * xa):int(W * xb)]
        fg = ~ndi.binary_dilation(magenta_mask(band.astype(float) / 255), iterations=2)
        cols = np.nonzero(fg.mean(0) > 0.002)[0]
        X0, X1 = cols.min(), cols.max() + 1
        out = []
        for k in range(n):
            a = int(X0 + (X1 - X0) * k / n); b = int(X0 + (X1 - X0) * (k + 1) / n)
            m = fg[:, a:b]
            ys, xs = np.nonzero(m)
            rgba = defringe(np.dstack([band[:, a:b], m * 255]).astype(np.uint8))[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
            out.append(rgba)
        return out
    def shrink(lst, w0, cell):
        k = w0 / float(lst[0].shape[1])
        res = []
        for r in lst:
            rgb, keep = _pix_small(r, (max(1, round(r.shape[1] * k)), max(1, round(r.shape[0] * k))))
            q = np.asarray(Image.fromarray(rgb).quantize(palette=pal, dither=Image.Dither.NONE).convert("RGB"))
            res.append(np.dstack([q, keep * 255]).astype(np.uint8))
        strip = Image.new("RGBA", (cell[0] * len(res), cell[1]))
        for i, r in enumerate(res):
            im = Image.fromarray(r, "RGBA")
            if im.width > cell[0] or im.height > cell[1]:
                im.thumbnail(cell, Image.NEAREST)
            strip.paste(im, (i * cell[0] + (cell[0] - im.width) // 2, cell[1] - im.height))   # 底对齐（雪雾贴地）；雪块按中心用
        return strip, res
    clumps = slices(0.08, 0.45, 0.0, 1.0, 5)
    cs, _ = shrink(clumps, 9, (24, 24))
    cs.save(os.path.join(OUT, "fx_clump.png"), optimize=True)
    splash = slices(0.6, 0.88, 0.0, 0.58, 3)
    ss, res = shrink(splash, 22, (40, 24))
    # 消散 2 帧：第 3 帧随机稀疏掉一半、再掉到四分之一
    last = res[-1]
    strip = Image.new("RGBA", (40 * 5, 24))
    strip.paste(ss, (0, 0))
    for j, keepfrac in enumerate([0.5, 0.25]):
        r = last.copy()
        drop = np.random.default_rng(7 + j).random(r.shape[:2]) > keepfrac   # 随机稀疏（固定种子），不出条纹
        r[drop, 3] = 0
        im = Image.fromarray(r, "RGBA")
        strip.paste(im, ((3 + j) * 40 + (40 - im.width) // 2, 24 - im.height))
    strip.save(os.path.join(OUT, "fx_splash.png"), optimize=True)
    print("fx clump", [c.shape[:2] for c in clumps], "splash cells 5")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", default=os.path.join(ROOT, "build", "imagegen"))
    a = ap.parse_args()
    os.makedirs(OUT, exist_ok=True)
    far = fit(Image.open(raw(a.src, "t1_far")).convert("RGBA"), LW, LH)
    pix(far, (LW, LH)).save(os.path.join(OUT, "far.png"), optimize=True)
    mid = sky_key(fit(Image.fromarray(cut(raw(a.src, "t1_mid"))), LW, LH), 0.5, 0.7)
    pix(mid, (LW, LH)).save(os.path.join(OUT, "mid.png"), optimize=True)
    pal = front_and_branches(a.src)   # 11-25 用户：画面静止，只有雪枝掉雪时局部回弹
    fx_frames(a.src, pal)
    graze_frames(a.src)
    print("ok ->", OUT)


if __name__ == "__main__":
    main()
