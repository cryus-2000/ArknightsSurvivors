"""docs/397 §4.5 萨米卡片 A「霜银 · 冰晶」的三个雪原变体（程序画的静态示意，不是游戏截图）。

用法：python tools/probes/sami_ui_cards_variants.py <输出目录> [水月选卡实机截图.png]
输出：397v_overview.png（水月实机卡并排 + 三个变体 1 倍场景 + 2 倍四卡对照）、397v_<key>.png（每个变体 1 倍 + 2 倍）。
信息版式（标签条 / 序号 / 图标 / 名字 / 说明 / 「影响」/ 按钮）与 sami_ui_cards_sheet 完全相同，只换框、饰件、底纹、板色。
装饰按 1 倍设计像素画在小图上再最近邻放大（像素感），不走矢量线。
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sami_ui_cards_sheet as base  # noqa: E402
from sami_ui_cards_sheet import (CW, CH, CARDS, F, CJK_B, hexc, label, render_card,  # noqa: E402
                                 snow_field, heading, StyleA)

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(base.ROOT, "build", "397v")
IS_SHOT = sys.argv[2] if len(sys.argv) > 2 else None


def px_layer():
    return Image.new("RGBA", (CW, CH), (0, 0, 0, 0))


def up(layer, s):
    return layer.resize((CW * s, CH * s), Image.NEAREST)


def grad_panel(im, top, bot, alpha=234):
    d = ImageDraw.Draw(im)
    w, h = im.size
    top, bot = np.array(top), np.array(bot)
    for y in range(h):
        c = top + (bot - top) * (y / h)
        d.line([(0, y), (w, y)], fill=(int(c[0]), int(c[1]), int(c[2]), alpha))


# ================================================================ 变体 1：霜花 · 冰裂
class V1(StyleA):
    key = "v1"
    title = "变体 1　霜花 · 冰裂"
    sub = "A 的板岩玻璃 + 霜银；直角双线框换成「从四角长出的霜花枝」，对角各一道冰裂纹；星图 / 八边形徽章保留"
    diff = ["框：水月是平直细线框 + 放射刻度光环；这里四角长出不对称霜花枝，边线中段留空",
            "纹：板面对角两道冰裂纹（极淡），像玻璃结冰；水月板面是干净平涂",
            "色：主色霜银（饱和 <10%），水月是灰蓝按钮 + 白标签",
            "距水月：中 —— 仍是深色冷调玻璃，差异靠框形；远看最像 A 原稿"]

    def panel(self, im, s):
        grad_panel(im, (0x1b, 0x22, 0x2c), (0x0e, 0x12, 0x18))
        L = px_layer()
        d = ImageDraw.Draw(L)
        line = hexc("#c9d3e0", 70)
        # 外框只留四角段，中段留给霜花去「长」
        for (x0, y0, x1, y1) in ((0, 0, CW - 1, 0), (0, CH - 1, CW - 1, CH - 1)):
            d.line([(x0, y0), (x0 + 70, y1)], fill=line)
            d.line([(x1 - 70, y0), (x1, y1)], fill=line)
        for x in (0, CW - 1):
            d.line([(x, 0), (x, 90)], fill=line)
            d.line([(x, CH - 91), (x, CH - 1)], fill=line)
        rng = np.random.default_rng(21)
        for (cx, cy, sx, sy) in ((2, 2, 1, 1), (CW - 3, 2, -1, 1), (2, CH - 3, 1, -1), (CW - 3, CH - 3, -1, -1)):
            self.frost(d, cx, cy, sx, sy, rng)
        # 冰裂纹：左上 → 内、右下 → 内，各一道带分叉的折线
        crack = hexc("#d6e0ec", 70)
        for (x, y, dx, dy) in ((6, 120, 1, 0.55), (CW - 7, 268, -1, -0.5)):
            pts = [(x, y)]
            for _ in range(9):
                x += dx * rng.integers(5, 10)
                y += dy * rng.integers(3, 9) + rng.integers(-3, 4)
                pts.append((x, y))
                if rng.random() < 0.35:
                    bx, by = x + dx * rng.integers(4, 9), y + rng.integers(-9, -2) * (1 if dy > 0 else -1)
                    d.line([(x, y), (bx, by)], fill=crack)
            d.line(pts, fill=crack)
        im.alpha_composite(up(L, s))
        ImageDraw.Draw(im).line([(1, 1), (im.width - 2, 1)], fill=hexc("#ffffff", 50), width=max(1, s))

    def frost(self, d, cx, cy, sx, sy, rng):
        """角上的霜花：沿两条边 + 对角各一根主枝，主枝上 60° 侧枝，越往外越短。"""
        col = hexc("#eef3f8", 240)
        dim = hexc("#c9d3e0", 170)
        for (ux, uy, ln, kmax) in ((1, 0, 60, 7), (0, 1, 84, 12), (0.72, 0.72, 26, 6)):
            ux, uy = ux * sx, uy * sy
            ex, ey = cx + ux * ln, cy + uy * ln
            d.line([(cx, cy), (round(ex), round(ey))], fill=col)
            t, side = 6, 1
            while t < ln - 3:
                k = (1 - t / ln) * kmax + 2
                px_, py_ = cx + ux * t, cy + uy * t
                for sd in ((side,) if rng.random() < 0.6 else (-1, 1)):
                    a = math.atan2(uy, ux) + sd * math.pi / 3
                    qx, qy = px_ + math.cos(a) * k, py_ + math.sin(a) * k
                    if 2 <= qx < CW - 2 and 2 <= qy < CH - 2:
                        c_ = dim if t > ln / 2 else col
                        d.line([(round(px_), round(py_)), (round(qx), round(qy))], fill=c_)
                        if k > 6:   # 二级小枝
                            mx, my = (px_ + qx) / 2, (py_ + qy) / 2
                            b = a + sd * math.pi / 3
                            d.line([(round(mx), round(my)), (round(mx + math.cos(b) * 3), round(my + math.sin(b) * 3))], fill=dim)
                side = -side
                t += 8 + int(rng.integers(0, 4))
        d.point([(cx, cy)], fill=hexc("#ffffff"))


# ================================================================ 变体 2：积雪 · 风痕（暗苔绿板）
class V2(StyleA):
    key = "v2"
    title = "变体 2　积雪 · 风痕（暗苔绿板）"
    sub = "卡片上沿压一层不规则积雪（像素雪檐 + 两侧短冰挂）；板面斜向风痕 + 稀疏雪粒；板色改暗苔绿，冷白作主色"
    MOSS_T, MOSS_B = (0x22, 0x30, 0x28), (0x10, 0x18, 0x14)
    ACC = hexc("#e8eef2")     # 冷白
    LINE = hexc("#b9c8c0", 80)
    SUB = hexc("#9faea6")
    diff = ["轮廓：卡顶有积雪檐，选卡一排看过去是一条雪线 —— 水月卡顶是平直描边",
            "色：板底暗苔绿（≈150°，低饱和）+ 冷白，呼应地图 A「黑苔原雪斑」；水月是中性炭灰",
            "纹：斜向风痕 + 雪粒（≤6% 不透明），水月板面无底纹",
            "距水月：远 —— 轮廓和色相都换了；风险：积雪白块在 2 倍下抢标签条，已压在标签条以上"]

    def panel(self, im, s):
        grad_panel(im, self.MOSS_T, self.MOSS_B)
        L = px_layer()
        d = ImageDraw.Draw(L)
        rng = np.random.default_rng(5)
        # 风痕：斜向（左下 → 右上）短线，极淡
        for _ in range(70):
            x, y = rng.integers(-20, CW), rng.integers(14, CH - 6)
            ln = rng.integers(8, 26)
            d.line([(x, y), (x + ln, y - ln // 4)], fill=hexc("#dfe8e2", int(rng.integers(8, 18))))
        for _ in range(55):   # 雪粒
            x, y = rng.integers(3, CW - 3), rng.integers(14, CH - 4)
            d.point([(x, y)], fill=hexc("#eef3f0", int(rng.integers(30, 80))))
        d.rectangle([0, 0, CW - 1, CH - 1], outline=self.LINE)
        d.rectangle([4, 4, CW - 5, CH - 5], outline=hexc("#b9c8c0", 30))
        # 积雪檐：上沿 0–11 像素的起伏雪层（亮面 + 阴影线），两侧多堆一点
        prof = []
        ph = rng.random(3) * 6
        for x in range(CW):
            t = x / (CW - 1)
            hgt = 8 + 2.2 * math.sin(t * 7 + ph[0]) + 1.4 * math.sin(t * 19 + ph[1]) + 3.5 * (abs(t - 0.5) * 2) ** 3
            prof.append(int(round(max(3, min(13, hgt)))))
        for x, hgt in enumerate(prof):
            d.line([(x, 0), (x, hgt - 1)], fill=hexc("#e9eff3", 250))
            d.point([(x, hgt)], fill=hexc("#9fb0bd", 230))           # 雪层下沿阴影
            if x % 7 == 3:
                d.point([(x, 1)], fill=hexc("#ffffff"))               # 雪面闪点
        # 两侧短冰挂（不进标签条的 x 范围：只在最左 / 最右 10 像素内）
        for x0, n in ((3, 4), (CW - 9, 4)):
            for i in range(n):
                xx = x0 + i * 2
                ln = int(rng.integers(3, 9))
                y0 = prof[xx] + 1
                d.line([(xx, y0), (xx, y0 + ln)], fill=hexc("#d8e4ec", 200))
        im.alpha_composite(up(L, s))

    def chip(self, im, s, aff, y):
        StyleA.chip(self, im, s, aff, y)


# ================================================================ 变体 3：族树 · 刻纹（暗苔绿板 + 阶梯切角）
class V3(StyleA):
    key = "v3"
    title = "变体 3　族树 · 刻纹（暗苔绿板）"
    sub = "阶梯切角框；按钮上一道萨米几何刻纹带（节点卡 / 密文板标签条下再加一道）；图标后面星图换成族树（树冠 / 树干 / 根对称）白描"
    MOSS_T, MOSS_B = (0x22, 0x30, 0x28), (0x10, 0x18, 0x14)
    ACC = hexc("#e2e8ea")
    LINE = hexc("#c4d0c8", 110)
    diff = ["框：阶梯切角（木作 / 刻写感），水月是直角细线框",
            "纹：按钮上一道几何刻纹带（节点卡标签条下再一道），菱形点霜银；图标后面是族树而不是水月的放射刻度圈",
            "色：暗苔绿板 + 霜银白描，和 V2 同一配色关系",
            "距水月：最远 —— 剪影、饰件、色都不同；风险：饰件最多，小屏上刻纹带会糊成一条虚线"]
    band_kinds = ("node",)

    def panel(self, im, s):
        L = px_layer()
        d = ImageDraw.Draw(L)
        k, st = 9, 3
        w, h = CW, CH
        poly = [(k, 0), (w - k, 0), (w - k, st), (w - st, st), (w - st, k), (w - 1, k), (w - 1, h - k), (w - st, h - k),
                (w - st, h - st), (w - k, h - st), (w - k, h - 1), (k, h - 1), (k, h - st), (st, h - st), (st, h - k),
                (0, h - k), (0, k), (st, k), (st, st), (k, st)]
        mask = Image.new("L", (w, h), 0)
        ImageDraw.Draw(mask).polygon(poly, fill=255)
        g = Image.new("RGBA", (w, h))
        grad_panel(g, self.MOSS_T, self.MOSS_B, 236)
        L.paste(g, (0, 0), mask)
        d.polygon(poly, outline=self.LINE)
        inner = [(x + (4 if x < w / 2 else -4), y + (4 if y < h / 2 else -4)) for x, y in poly]
        d.polygon(inner, outline=hexc("#c4d0c8", 34))
        # 底部刻纹带（按钮上方）
        self._band_px(d, 326)
        im.alpha_composite(up(L, s))

    def _band_px(self, d, y0):
        y1 = y0 + 6
        col = hexc("#9fb0a6")
        d.line([(14, y0), (CW - 15, y0)], fill=col)
        d.line([(14, y1), (CW - 15, y1)], fill=col)
        x, i = 16, 0
        while x + 10 < CW - 16:
            if i % 3 == 1:
                cx, cy = x + 5, (y0 + y1) // 2
                d.polygon([(cx, y0 + 1), (cx + 2, cy), (cx, y1 - 1), (cx - 2, cy)], fill=self.ACC)
            else:
                d.line([(x, y1 - 1), (x + 5, y0 + 1), (x + 10, y1 - 1)], fill=col)
            x += 10
            i += 1

    def band(self, im, s):
        L = px_layer()
        self._band_px(ImageDraw.Draw(L), 42)
        im.alpha_composite(up(L, s))

    def icon_bg(self, im, s, cx, cy):
        """族树：树冠三层折枝 + 树干 + 镜像的根，外加一圈淡圆；中间仍是黑底白描八边形徽章（放图标）。"""
        L = px_layer()
        d = ImageDraw.Draw(L)
        X, Y = CW // 2, 128
        c = hexc("#d4ded8", 70)
        cf = hexc("#d4ded8", 34)
        d.ellipse([X - 74, Y - 74, X + 74, Y + 74], outline=cf)
        d.line([(X, Y - 78), (X, Y + 78)], fill=c)
        for sgn in (-1, 1):            # 上：树冠（越高越窄的人字枝）；下：根（镜像）
            for i, (dy, wd) in enumerate(((-70, 16), (-60, 30), (-50, 42))):
                yy = Y + dy * sgn
                d.line([(X, yy), (X - wd, yy + 12 * sgn)], fill=c)
                d.line([(X, yy), (X + wd, yy + 12 * sgn)], fill=c)
                d.point([(X - wd, yy + 12 * sgn), (X + wd, yy + 12 * sgn)], fill=hexc("#eef3f0", 160))
        for side in (-1, 1):           # 两侧刻点
            for j in range(3):
                d.point([(X + side * (60 + j * 5), Y)], fill=hexc("#eef3f0", 130))
        im.alpha_composite(up(L, s))
        # 八边形徽章（同 A）
        d2 = ImageDraw.Draw(im)
        rb = 46 * s
        oct_ = [(cx + rb * math.cos(math.pi / 8 + math.pi / 4 * k), cy + rb * math.sin(math.pi / 8 + math.pi / 4 * k)) for k in range(8)]
        d2.polygon(oct_, fill=hexc("#070a08", 238))
        d2.line(oct_ + [oct_[0]], fill=hexc("#e2e8ea", 210), width=max(1, s))
        rb2 = rb - 4 * s
        oct2 = [(cx + rb2 * math.cos(math.pi / 8 + math.pi / 4 * k), cy + rb2 * math.sin(math.pi / 8 + math.pi / 4 * k)) for k in range(8)]
        d2.line(oct2 + [oct2[0]], fill=hexc("#e2e8ea", 60), width=max(1, s))


VARIANTS = [V1(), V2(), V3()]


def scene(st, s, w=920, h=470, seed=7):
    bg = snow_field(w * s, h * s, s, seed=seed)
    heading(bg, s, w * s / 2, 8 * s, "选择", "SAMI · CHOOSE ONE", (236, 240, 244, 255), (170, 180, 192, 255))
    gap = 22
    x = (w - (3 * CW + 2 * gap)) / 2
    for c in CARDS:
        card = render_card(st, c, s)
        sh = Image.new("RGBA", card.size, (0, 0, 0, 0))
        sh.paste((0, 0, 0, 110), (0, 0, card.width, card.height), card.split()[3])
        sh = sh.filter(ImageFilter.GaussianBlur(6 * s))
        bg.alpha_composite(sh, (int(x * s + 3 * s), int(66 * s + 5 * s)))
        bg.alpha_composite(card, (int(x * s), int(66 * s)))
        x += CW + gap
    return bg


def is_strip():
    """水月实机选卡截图：裁出卡片区并缩到与 1 倍场景同高。"""
    if not IS_SHOT or not os.path.exists(IS_SHOT):
        return None
    im = Image.open(IS_SHOT).convert("RGBA")
    return im


def main():
    os.makedirs(OUT, exist_ok=True)
    scenes = [(v, scene(v, 1)) for v in VARIANTS]
    for v, sc in scenes:
        two = scene(v, 2, w=870, seed=9)
        W = 1800
        im = Image.new("RGBA", (W, 90 + sc.height + 60 + two.height + 30), hexc("#0c0f13"))
        d = ImageDraw.Draw(im)
        label(d, 30, 18, v.title, 28)
        label(d, 30, 56, v.sub, 16, (160, 170, 182), False)
        im.alpha_composite(sc, (30, 90))
        for i, ln in enumerate(v.diff):
            label(d, 30 + sc.width + 24, 100 + i * 30, "· " + ln, 15, (205, 212, 220), False)
        label(d, 30, 90 + sc.height + 20, "2 倍", 16, (160, 170, 182), False)
        im.alpha_composite(two, (30, 90 + sc.height + 54))
        p = os.path.join(OUT, f"397v_{v.key}.png")
        im.convert("RGB").save(p, optimize=True)
        print(p)

    shot = is_strip()
    W = 1880
    SH = 470
    H = 150 + (SH + 70) + 3 * (SH + 70) + int(CH * 1.55) + 100
    im = Image.new("RGBA", (W, H), hexc("#0c0f13"))
    d = ImageDraw.Draw(im)
    label(d, 36, 22, "萨米卡片 · A「霜银 · 冰晶」的三个雪原变体，与水月实机卡对照（docs/397 §4.5）", 32)
    label(d, 36, 68, "程序画的方向示意，不是游戏截图（第一行除外）。信息版式与水月 / A 完全相同：只换框、饰件、底纹、板色；语义色（干员色、稀有、「影响」标签）不动。", 16, (150, 160, 172), False)
    label(d, 36, 96, "雪地为压暗灰蓝雪 + 黑苔原占位；卡片文字按 docs/76，「范式中和仪」效果为样例拟定。", 16, (150, 160, 172), False)
    y = 140
    label(d, 36, y, "水月（现行，实机截图 1 倍）", 22, (200, 190, 255))
    if shot is not None:
        sw, sh_ = shot.size
        # 截图是 1280×720 逻辑分辨率：卡片区大约在中间 y 120–620
        k = sw / 1280
        crop = shot.crop((int(180 * k), int(92 * k), int(1100 * k), int(588 * k)))
        crop = crop.resize((int(crop.width * SH / crop.height), SH), Image.LANCZOS)
        im.alpha_composite(crop, (36, y + 36))
        xn = 36 + crop.width + 24
    else:
        label(d, 36, y + 60, "（缺实机截图）", 18, (200, 120, 120))
        xn = 960
    for i, ln in enumerate(["炭灰玻璃板 + 平直细线框、直角剪影", "白底英文标签 + 灰蓝实心按钮", "图标后：细圆环 + 一圈放射刻度", "板面平涂、无底纹；A 原稿的银标签 / 银按钮 / 圆环和它同一家族 → 用户说的「重复度高」", "标签条 / 序号 / 名字 / 说明 / 「影响」/ 按钮位置属信息版式，三个变体都不动"]):
        label(d, xn, y + 44 + i * 30, "· " + ln, 16, (205, 212, 220), False)
    y += SH + 70
    for v, sc in scenes:
        label(d, 36, y, v.title, 22)
        im.alpha_composite(sc, (36, y + 36))
        yy = y + 44
        for ln in v.diff:
            for part in wrap_cn(d, "· " + ln, W - (36 + sc.width + 24) - 36):
                label(d, 36 + sc.width + 24, yy, part, 15, (205, 212, 220), False)
                yy += 24
            yy += 8
        y += SH + 70
    # 2 倍四卡对照：水月 / V1 / V2 / V3 的升级卡
    label(d, 36, y, "2 倍单卡对照（升级卡 · 同一张内容）：水月 → 变体 1 → 变体 2 → 变体 3", 22, (232, 200, 150))
    bgc = snow_field(W - 72, int(CH * 1.55) + 40, 2, seed=5)
    xs = 20
    if shot is not None:
        sw, sh_ = shot.size
        # 实机截图里第一张卡（按 choice_panel 三卡居中排布估）
        k = sw / 1280
        card0 = shot.crop((int(197 * k), int(190 * k), int((197 + CW) * k), int((190 + CH) * k)))
        card0 = card0.resize((int(CW * 1.55), int(CH * 1.55)), Image.LANCZOS)
        bgc.alpha_composite(card0, (xs, 20))
    xs += int(CW * 1.55) + 26
    for v in VARIANTS:
        c2 = render_card(v, CARDS[0], 2).resize((int(CW * 1.55), int(CH * 1.55)), Image.LANCZOS)
        bgc.alpha_composite(c2, (xs, 20))
        xs += int(CW * 1.55) + 26
    im.alpha_composite(bgc, (36, y + 40))
    p = os.path.join(OUT, "397v_overview.png")
    im.convert("RGB").save(p, optimize=True)
    print(p)


def wrap_cn(d, txt, width):
    return base.wrap(d, txt, F(CJK_B, 15), width)


if __name__ == "__main__":
    main()
