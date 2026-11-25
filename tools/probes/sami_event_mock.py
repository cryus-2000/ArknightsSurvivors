"""萨米事件面板样张（docs/397 §9，11-25）：照原作萨米事件界面（用户给的 B 站截图「萨米肉鸽中三大结局Boss及解锁条件一览」00:54）。

同一版式两档还原：E1「贴近原作」（撕边墨条 + 冰霜 + 雾 + 大号线描图标）/ E2「本作简化」（直切条、只留左端撕边、小图标，手机横屏更清楚）。
插画是占位（PRTS 萨米主题 KV 冷色调色）；选项图标从用户给的原作截图裁出作参照（进包要换客户端原图，见 §9.3）。
选项与效果文字取自截图里看得清的原文；事件正文截图左侧被裁掉，样张只放看得清的半句并用省略号标出。

用法：python tools/probes/sami_event_mock.py <出图目录> <sami_ui_ref 目录> <原作截图 webp>
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageEnhance

sys.path.insert(0, os.path.dirname(__file__))
import sami_totem_mock as M  # noqa: E402

S = M.S
W, H = M.W, M.H
P, F, hexc, text, tw = M.P, M.F, M.hexc, M.text, M.tw
CJK, CJK_B = M.CJK, M.CJK_B
INK = M.INK
HI = hexc("#e05a4e")       # 原作效果说明里的红色数字
HI2 = hexc("#9fb4c8")      # 原作「特别」的浅蓝灰高亮（不碰 194° 冰蓝：取低饱和钢蓝）


def fbm1d(n, seed, oct_=4, amp=1.0):
    rng = np.random.default_rng(seed)
    out = np.zeros(n)
    for o in range(oct_):
        k = 2 ** o
        pts = rng.uniform(-1, 1, n // max(1, (64 // k)) + 2)
        xs = np.linspace(0, len(pts) - 1, n)
        out += np.interp(xs, np.arange(len(pts)), pts) * amp / k
    return out


def illustration(ref_dir):
    im = Image.open(os.path.join(ref_dir, "ending_01_cross_mountains.png")).convert("RGB").resize((W * S, H * S), Image.LANCZOS)
    # 冷色调：去饱和 + 压暗 + 蓝白分离
    im = ImageEnhance.Color(im).enhance(0.25)
    a = np.asarray(im).astype(np.float32) / 255
    lum = a.mean(axis=2, keepdims=True)
    cold = np.concatenate([lum * 0.80, lum * 0.90, lum * 1.0], axis=2)
    cold = np.clip(cold ** 1.45 * 0.72, 0, 1)
    im = Image.fromarray((cold * 255).astype(np.uint8)).convert("RGBA")
    return im


def fog(img, L):
    rng = np.random.default_rng(5)
    h, w = img.size[1], img.size[0]
    small = rng.uniform(0, 1, (18, 32)).astype(np.float32)
    f = Image.fromarray((small * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC).filter(ImageFilter.GaussianBlur(P(30)))
    fa = np.asarray(f).astype(np.float32) / 255
    yy = np.linspace(0, 1, h)[:, None]
    k = (0.06 + 0.16 * yy) * (1.0 if L == 1 else 0.5)
    a = (fa * k * 255).astype(np.uint8)
    lay = Image.new("RGBA", (w, h), (215, 225, 232, 0))
    lay.putalpha(Image.fromarray(a))
    img.alpha_composite(lay)


def torn_strip(w, h, seed, L, tone=(24, 31, 38), left_only=False):
    """原作选项标题条：墨迹刷出的暗条，左右端撕边、上下缘毛糙、带冰霜白点与拉丝"""
    W2, H2 = P(w), P(h)
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:H2, 0:W2].astype(np.float32)
    left = P(26) + fbm1d(H2, seed, 5, P(18))[:, None]
    right = W2 - P(10) - (0 if left_only else 1) * fbm1d(H2, seed + 1, 5, P(10))[:, None]
    top = (P(4) + fbm1d(W2, seed + 2, 4, P(3 if L == 1 else 1.2)))[None, :]
    bot = (H2 - P(4) - fbm1d(W2, seed + 3, 4, P(3 if L == 1 else 1.2)))[None, :]
    if left_only:
        right = np.full_like(right, W2)
    m = (xx > left) & (xx < right) & (yy > top) & (yy < bot)
    # 刷痕：沿横向的明暗条
    streak = np.repeat(rng.normal(0, 1, (H2, 1)), W2, axis=1)
    base = np.array(tone, np.float32)[None, None, :] + (streak[:, :, None] * (7 if L == 1 else 3))
    # 左端渐亮的冷光（原作条子左段偏亮）
    gl = np.clip(1 - (xx - left) / P(w * 0.6), 0, 1)[:, :, None]
    base = base + gl * (34 if L == 1 else 16)
    base += rng.normal(0, 4, (H2, W2, 1))
    a = m.astype(np.float32) * (232 if L == 1 else 240)
    # 撕边内侧半透明毛边
    edge = np.clip((xx - left) / P(14), 0, 1) * np.clip((right - xx) / P(8), 0, 1)
    a *= 0.55 + 0.45 * edge
    arr = np.concatenate([np.clip(base, 0, 255), a[:, :, None]], axis=2).astype(np.uint8)
    lay = Image.fromarray(arr, "RGBA")
    if L == 1:
        d = ImageDraw.Draw(lay)
        r2 = np.random.default_rng(seed + 9)
        for _ in range(int(w * 0.25)):          # 冰霜白点
            x = r2.uniform(P(30), W2 - P(10))
            y = r2.choice([r2.uniform(0, P(7)), r2.uniform(H2 - P(7), H2), r2.uniform(0, H2)])
            rr = r2.uniform(0.5, 1.6) * S
            d.ellipse([x - rr, y - rr, x + rr, y + rr], fill=(225, 235, 240, int(r2.uniform(60, 170))))
        for _ in range(6):                      # 斜向刮痕
            x = r2.uniform(P(60), W2 - P(40))
            d.line([(x, 0), (x + P(r2.uniform(8, 20)), H2)], fill=(200, 210, 218, 50), width=S)
    return lay


def body_block(w, h, sel, L):
    """标题条下面的说明块：右端实黑、向左渐隐（原作）；选中项为浅钢灰霜面"""
    W2, H2 = P(w), P(h)
    xx = np.linspace(0, 1, W2)[None, :]
    if sel:
        k = np.clip(xx * 1.6 - 0.1, 0, 1)
        col = np.array([118, 132, 142], np.float32) if L == 1 else np.array([70, 80, 88], np.float32)
        a = (np.clip(k * 1.3, 0, 1) * (230 if L == 1 else 240)).repeat(H2, axis=0)
        yy = np.linspace(0, 1, H2)[:, None]
        rgb = col[None, None, :] * (1.05 - 0.35 * yy[:, :, None]) * np.ones((H2, W2, 1))
    else:
        k = np.clip(xx * 2.2 - 0.35, 0, 1)
        a = (k * 235).repeat(H2, axis=0)
        rgb = np.zeros((H2, W2, 3)) + 4
    arr = np.concatenate([np.clip(rgb, 0, 255), a[:, :, None]], axis=2).astype(np.uint8)
    return Image.fromarray(arr, "RGBA")


def line_icon(src, box, px, alpha=1.0):
    """从原作截图裁出线描图标：亮线 → 白色 + 按亮度取透明"""
    im = Image.open(src).convert("L").crop(box)
    im = im.resize((P(px), P(px * im.height / im.width)), Image.LANCZOS)
    a = np.asarray(im).astype(np.float32)
    lo, hi = np.percentile(a, 55), np.percentile(a, 99.5)
    a = np.clip((a - lo) / max(1.0, hi - lo), 0, 1) * 255 * alpha
    lay = Image.new("RGBA", im.size, (230, 236, 240, 0))
    lay.putalpha(Image.fromarray(a.astype(np.uint8)))
    return lay


def check_btn(d, cx, cy, r, L):
    d.ellipse([P(cx - r), P(cy - r), P(cx + r), P(cy + r)], fill=(232, 238, 242, 245), outline=(255, 255, 255, 120), width=P(2))
    if L == 1:
        d.ellipse([P(cx - r - 6), P(cy - r - 6), P(cx + r + 6), P(cy + r + 6)], outline=(255, 255, 255, 60), width=P(1))
    d.line([(P(cx - r * .45), P(cy)), (P(cx - r * .1), P(cy + r * .35)), (P(cx + r * .5), P(cy - r * .35))], fill=(60, 110, 160, 255), width=P(4))


def render(od, ref_dir, shot, L):
    img = illustration(ref_dir)
    fog(img, L)
    d = ImageDraw.Draw(img, "RGBA")
    # 左下压暗渐变，事件正文压在插画上（原作）
    g = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ga = np.zeros((img.size[1], img.size[0]), np.float32)
    yy = np.linspace(0, 1, img.size[1])[:, None]
    xx = np.linspace(0, 1, img.size[0])[None, :]
    ga += np.clip((yy - 0.55) / 0.45, 0, 1) * np.clip(1.2 - xx * 1.4, 0, 1) * 200
    g.putalpha(Image.fromarray(ga.astype(np.uint8)))
    img.alpha_composite(g)
    # 事件名（左上，本作规格；原作截图被视频标题遮住，未查证位置）
    # 事件名未查到（PRTS 事件一览抓取丢了标题），只写节点类型，不编事件名
    text(d, (36, 30), "EVENT", F(CJK, 11), (200, 210, 216, 170))
    text(d, (36, 46), "不期而遇", F(CJK_B, 26), INK)
    d.line([(P(36), P(88)), (P(220), P(88))], fill=(255, 255, 255, 90), width=P(1))
    body = ["……走到半路时，你突然发现，与你一同前行的，", "不是……", "……在兽道尽头，巨大的白色角兽正在花圃……", "清泉从祂身旁潺潺流过。"]
    y = H - 160
    for ln in body:
        text(d, (36, y), ln, F(CJK, 17), (232, 236, 238, 240))
        y += 28
    # 右侧选项：三条，第二条选中展开
    icon_src = shot
    knot = line_icon(icon_src, (1770, 245, 1990, 430), 98, 0.9 if L == 1 else 0.7)
    leave = line_icon(icon_src, (1795, 1005, 1960, 1150), 82, 0.9 if L == 1 else 0.7)
    x0 = 610
    opts = [("奉上密文板", "我愿向祂寻求", False, knot), ("寻求“树痕”的踪迹", None, True, None), ("啜饮清泉", "从祂身边走过", False, leave)]
    y = 54
    for i, (title, sub, sel, ic) in enumerate(opts):
        th = 46
        bh = 196 if sel else 108
        # 说明块
        bb = body_block(W - x0 + 20, bh, sel, L)
        img.alpha_composite(bb, (P(x0 - 20), P(y + th - 8)))
        # 标题条（原作：条在左上，标题居中，选中项条更长）
        sw = (W - x0 - 130) if not sel else (W - x0 - 40)
        sx = x0 + (110 if not sel else 10)
        st = torn_strip(sw, th, 40 + i, L, left_only=(L == 2))
        img.alpha_composite(st, (P(sx), P(y)))
        text(d, (sx + sw / 2 + 8, y + 8), title, F(CJK_B, 22), INK, "ma")
        if L == 1:
            for k in range(3):
                d.ellipse([P(sx + sw / 2 - 120 - k * 9), P(y + 22), P(sx + sw / 2 - 118 - k * 9), P(y + 24)], fill=(220, 228, 232, 160))
        if sel:
            by = y + th + 22
            f = F(CJK_B, 18)
            parts = [("提升", INK), ("4", HI), ("坍缩值，获得一组", INK), ("特别", HI2), ("的密文板", INK)]
            xx2 = x0 + 50
            for s, c in parts:
                text(d, (xx2, by), s, f, c)
                xx2 += tw(d, s, f)
            text(d, (x0 + 50, by + 36), "当前坍缩值7/8", F(CJK_B, 18), (230, 236, 240, 255))
            text(d, (W - 40, by - 4), "确定这么做？", F(CJK_B, 19), INK, "ra")
            check_btn(d, W - 86, by + 72, 26 if L == 1 else 22, L)
            if L == 1:
                # 原作选中块里淡淡的菱形结纹底（截图可见轮廓，具体纹样未查清 → 用同一结纹图标压暗代替）
                ghost = line_icon(icon_src, (1770, 245, 1990, 430), 120, 0.15)
                img.alpha_composite(ghost, (P(W - 330), P(by + 10)))
        else:
            text(d, (x0 + 110, y + th + 28), sub, F(CJK_B, 19), (215, 222, 226, 235))
            if ic is not None:
                img.alpha_composite(ic, (P(W - 30 - ic.width / S), P(y + th - 4)))
        y += th + bh + (8 if L == 1 else 12)
    out = os.path.join(od, "sami_event_E%d.png" % L)
    M.save(img, out)


if __name__ == "__main__":
    od, ref_dir, shot = sys.argv[1], sys.argv[2], sys.argv[3]
    os.makedirs(od, exist_ok=True)
    render(od, ref_dir, shot, 1)
    render(od, ref_dir, shot, 2)
