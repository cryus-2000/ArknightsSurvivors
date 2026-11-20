"""docs/397 §4.6 萨米卡片第二轮两个方向（程序画的静态示意，不是游戏截图）：
  方向 1 浅色雪卡：冷灰白卡面 + 深炭字 + 细冰线描边，银色只做细节；
  方向 2 贴原作：照原作「文化比较」实机图取色（纯黑徽章 / 纯白描线 / #e1e6e6 正文 / #050709→#2c3943 底），不用原作的发光青（落在保留色区间）。
每个方向：升级卡、节点卡、主按钮（常态 / 悬停 / 不可用），分别放在「暗化的局内背景」和「亮雪地背景」上；与水月实机卡并排。

用法：python tools/probes/sami_ui_cards_light.py <输出目录> <水月选卡截图.png> [原作文化比较截图.png]
信息版式同 sami_ui_cards_sheet（272×382）：只换板、框、饰件、配色；语义色（干员色条、稀有签）不动。
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sami_ui_cards_sheet as base  # noqa: E402
from sami_ui_cards_sheet import (CW, CH, CARDS, F, CJK_B, LAT_B, hexc, label, render_card, tw, ctext,  # noqa: E402
                                 snow_field, cond_en, StyleA)

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(base.ROOT, "build", "397w")
IS_SHOT = sys.argv[2] if len(sys.argv) > 2 else None
REF = sys.argv[3] if len(sys.argv) > 3 else None
CARDS2 = [CARDS[0], CARDS[1]]


def octagon(cx, cy, r):
    return [(cx + r * math.cos(math.pi / 8 + math.pi / 4 * k), cy + r * math.sin(math.pi / 8 + math.pi / 4 * k)) for k in range(8)]


def chamfer(w, h, k):
    return [(k, 0), (w - 1 - k, 0), (w - 1, k), (w - 1, h - 1 - k), (w - 1 - k, h - 1), (k, h - 1), (0, h - 1 - k), (0, k)]


# ================================================================ 方向 1：浅色雪卡
class Light(StyleA):
    key = "w1"
    title = "方向 1　浅色雪卡"
    sub = "冷灰白卡面（亮度封顶 ~90%）+ 深炭字 + 细冰线双描边；银色只在四角刻点、图标环；主按钮深炭底白字"
    PAPER_T, PAPER_B = hexc("#eef1f4"), hexc("#dde2e7")
    INK = hexc("#1b2026")
    SUB = hexc("#4a5460")
    ICE = hexc("#8c9cad")          # 细冰线：冷灰蓝，饱和 ~16%，色相 ~210°（离 194° 16°，且只做 1 像素线）
    SILVER = hexc("#a9b3be")
    ACC = hexc("#1b2026")          # 主按钮 / 标签：深炭
    ACC_INK = hexc("#eef1f4")
    OP = hexc("#c7b8ff")

    def panel(self, im, s):
        d = ImageDraw.Draw(im)
        w, h = im.size
        t, b = np.array(self.PAPER_T[:3]), np.array(self.PAPER_B[:3])
        for y in range(h):
            c = t + (b - t) * (y / h)
            d.line([(0, y), (w, y)], fill=(int(c[0]), int(c[1]), int(c[2]), 250))
        # 极淡雪粒纹理（1 倍像素）
        L = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
        ld = ImageDraw.Draw(L)
        rng = np.random.default_rng(3)
        for _ in range(90):
            ld.point([(int(rng.integers(2, CW - 2)), int(rng.integers(2, CH - 2)))], fill=hexc("#ffffff", int(rng.integers(120, 230))))
        for _ in range(40):
            ld.point([(int(rng.integers(2, CW - 2)), int(rng.integers(2, CH - 2)))], fill=hexc("#8c9cad", 40))
        ld.rectangle([0, 0, CW - 1, CH - 1], outline=self.ICE)
        ld.rectangle([3, 3, CW - 4, CH - 4], outline=hexc("#8c9cad", 90))
        for (x, y) in ((3, 3), (CW - 4, 3), (3, CH - 4), (CW - 4, CH - 4)):   # 四角银色小冰晶
            for dx, dy in ((0, -2), (0, 2), (-2, 0), (2, 0), (0, -1), (0, 1), (-1, 0), (1, 0)):
                ld.point([(x + dx, y + dy)], fill=self.SILVER)
            ld.point([(x, y)], fill=hexc("#ffffff"))
        im.alpha_composite(L.resize(im.size, Image.NEAREST))

    def tag(self, im, s, c):
        d = ImageDraw.Draw(im)
        x, y = 14 * s, 16 * s
        en = cond_en(c["en"], 10, self.ACC_INK, s)
        bw = en.width + 10 * s
        d.rectangle([x, y, x + bw, y + 18 * s], fill=self.ACC)
        im.alpha_composite(en, (int(x + 5 * s), int(y + 3 * s)))
        d.text((x + bw + 6 * s, y + 1.5 * s), c["cat"], font=F(CJK_B, 11 * s), fill=self.INK)
        d.text((CW * s - 24 * s, y - 1 * s), c["idx"], font=F(LAT_B, 14 * s), fill=self.SUB)

    def icon_bg(self, im, s, cx, cy):
        d = ImageDraw.Draw(im)
        for r, a in ((70, 150), (60, 70)):
            R = r * s
            d.ellipse([cx - R, cy - R, cx + R, cy + R], outline=hexc("#8c9cad", a), width=max(1, s))
        for k in range(24):              # 冰线刻度
            a = 2 * math.pi * k / 24
            l = (6 if k % 6 == 0 else 3) * s
            R = 70 * s
            d.line([(cx + R * math.cos(a), cy + R * math.sin(a)), (cx + (R + l) * math.cos(a), cy + (R + l) * math.sin(a))],
                   fill=self.SILVER if k % 6 else self.ICE, width=max(1, s))
        oc = octagon(cx, cy, 46 * s)      # 深炭八边形徽章（像素图标要深底才读得清）
        d.polygon(oc, fill=hexc("#1b2026"))
        d.line(oc + [oc[0]], fill=self.SILVER, width=max(1, s))

    def button(self, im, s, c, y, state="normal"):
        d = ImageDraw.Draw(im)
        x0, x1 = 16 * s, (CW - 16) * s
        fill, ink = {"normal": (self.ACC, self.ACC_INK), "hover": (hexc("#2c343d"), hexc("#ffffff")),
                     "disabled": (hexc("#c3cad2"), hexc("#7d8792"))}[state]
        d.rectangle([x0, y, x1, y + 30 * s], fill=fill)
        if state == "hover":
            d.rectangle([x0 - 2 * s, y - 2 * s, x1 + 2 * s, y + 32 * s], outline=self.SILVER, width=max(1, s))
        ctext(d, CW * s / 2, y + 5 * s, f"{c['btn']}  [{c['key']}]", F(CJK_B, 14 * s), ink)

    def chip(self, im, s, aff, y):
        d = ImageDraw.Draw(im)
        f = F(CJK_B, 11 * s)
        txt, kind = aff
        col = self.OP if kind == "op" else hexc("#1b2026")
        wl = tw(d, "影响", f)
        wc = tw(d, txt, f) + 14 * s
        x = CW * s / 2 - (wl + 8 * s + wc) / 2
        d.text((x, y), "影响", font=f, fill=self.SUB)
        x += wl + 8 * s
        d.rectangle([x, y, x + wc, y + 17 * s], fill=hexc("#cfd6dd"))
        d.rectangle([x, y, x + 2 * s, y + 17 * s], fill=col if kind != "op" else hexc("#7a5cff"))
        d.text((x + 8 * s, y + 1 * s), txt, font=f, fill=self.INK)


# ================================================================ 方向 2：贴原作（文化比较实机图取色）
class Canon(StyleA):
    key = "w2"
    title = "方向 2　贴原作（黑白几何）"
    sub = "取色自原作「文化比较」实机图：纯黑 #000000 徽章 / 纯白 #ffffff 描线 / 正文 #e1e6e6 / 底 #050709→#2c3943；八边形切角卡、星图带刻度注记、符文行；原作发光青不用"
    INK = hexc("#ffffff")
    SUB = hexc("#e1e6e6")
    ACC = hexc("#e1e6e6")
    ACC_INK = hexc("#000000")
    OP = hexc("#c7b8ff")

    def panel(self, im, s):
        L = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
        mask = Image.new("L", (CW, CH), 0)
        poly = chamfer(CW, CH, 12)
        ImageDraw.Draw(mask).polygon(poly, fill=255)
        g = Image.new("RGBA", (CW, CH))
        gd = ImageDraw.Draw(g)
        t, b = np.array([0x05, 0x07, 0x09]), np.array([0x14, 0x1b, 0x21])   # #050709 起，底部只走到 #2c3943 的四成，保证字对比
        for y in range(CH):
            c = t + (b - t) * (y / CH)
            gd.line([(0, y), (CW, y)], fill=(int(c[0]), int(c[1]), int(c[2]), 240))
        L.paste(g, (0, 0), mask)
        d = ImageDraw.Draw(L)
        d.polygon(poly, outline=hexc("#ffffff", 200))
        inner = chamfer(CW - 8, CH - 8, 9)
        d.polygon([(x + 4, y + 4) for x, y in inner], outline=hexc("#ffffff", 50))
        for (x, y) in ((CW // 2, 0), (CW // 2, CH - 1)):    # 上下中点小菱形（原作线端的菱形节点）
            d.polygon([(x, y - 3), (x + 3, y), (x, y + 3), (x - 3, y)], fill=hexc("#ffffff"))
        im.alpha_composite(L.resize(im.size, Image.NEAREST))

    def tag(self, im, s, c):
        d = ImageDraw.Draw(im)
        x, y = 16 * s, 16 * s
        en = cond_en(c["en"], 10, self.ACC_INK, s)
        bw = en.width + 10 * s
        d.rectangle([x, y, x + bw, y + 18 * s], fill=self.ACC)
        im.alpha_composite(en, (int(x + 5 * s), int(y + 3 * s)))
        d.text((x + bw + 6 * s, y + 1.5 * s), c["cat"], font=F(CJK_B, 11 * s), fill=self.INK)
        d.text((CW * s - 26 * s, y - 1 * s), c["idx"], font=F(LAT_B, 14 * s), fill=hexc("#e1e6e6", 160))

    def icon_bg(self, im, s, cx, cy):
        d = ImageDraw.Draw(im)
        W1 = hexc("#ffffff", 70)
        W2 = hexc("#ffffff", 30)
        R = 74 * s
        d.ellipse([cx - R, cy - R, cx + R, cy + R], outline=W1, width=max(1, s))
        r2 = 52 * s
        d.ellipse([cx - r2, cy - r2, cx + r2, cy + r2], outline=W2, width=max(1, s))
        d.polygon([(cx, cy - R), (cx + R, cy), (cx, cy + R), (cx - R, cy)], outline=W1)
        for k in range(8):
            a1 = math.pi / 4 * k - math.pi / 2
            a2 = math.pi / 4 * (k + 3) - math.pi / 2
            d.line([(cx + R * math.cos(a1), cy + R * math.sin(a1)), (cx + R * math.cos(a2), cy + R * math.sin(a2))], fill=W2, width=max(1, s))
        # 原作星图上的刻度注记（「60° 1/5 SCALE」这类小字）
        f = F(LAT_B, 5 * s)
        d.text((cx - R - 2 * s, cy - 40 * s), "60° 1/5 SCALE", font=f, fill=hexc("#ffffff", 90))
        d.text((cx + 22 * s, cy + 46 * s), "240° 2/5 SCALE", font=f, fill=hexc("#ffffff", 90))
        oc = octagon(cx, cy, 44 * s)
        d.polygon(oc, fill=hexc("#000000"))
        d.line(oc + [oc[0]], fill=hexc("#ffffff"), width=max(2, 2 * s))
        oc2 = octagon(cx, cy, 39 * s)
        d.line(oc2 + [oc2[0]], fill=hexc("#ffffff", 120), width=max(1, s))
        if not getattr(self, "_band_now", False):
            self.runes(d, cx, 44 * s, s, 11)

    def runes(self, d, cx, y, s, n, seed=4):
        rng = np.random.default_rng(seed)
        gw, gh, gap = 4 * s, 6 * s, 3 * s
        x = cx - n * (gw + gap) / 2
        col = hexc("#ffffff", 150)
        for _ in range(n):
            d.line([(x + gw / 2, y), (x + gw / 2, y + gh)], fill=col, width=max(1, s))
            for _k in range(rng.integers(1, 3)):
                yy = y + rng.integers(0, 4) * gh / 4
                sgn = rng.choice([-1, 1])
                d.line([(x + gw / 2, yy), (x + gw / 2 + sgn * gw / 2, yy + gh / 4)], fill=col, width=max(1, s))
            x += gw + gap

    def button(self, im, s, c, y, state="normal"):
        d = ImageDraw.Draw(im)
        x0, x1 = 16 * s, (CW - 16) * s
        k = 6 * s
        poly = [(x0 + k, y), (x1 - k, y), (x1, y + 15 * s), (x1 - k, y + 30 * s), (x0 + k, y + 30 * s), (x0, y + 15 * s)]
        if state == "normal":
            d.polygon(poly, fill=self.ACC)
            ink = self.ACC_INK
        elif state == "hover":
            d.polygon(poly, fill=hexc("#ffffff"))
            d.line(poly + [poly[0]], fill=hexc("#ffffff"), width=max(1, s))
            for sgn in (-1, 1):   # 原作「开始 >」的双折线箭头
                xx = CW * s / 2 + sgn * 70 * s
                for j in range(2):
                    xj = xx + sgn * j * 5 * s
                    d.line([(xj - sgn * 3 * s, y + 9 * s), (xj, y + 15 * s), (xj - sgn * 3 * s, y + 21 * s)], fill=hexc("#000000"), width=max(1, s))
            ink = self.ACC_INK
        else:
            d.polygon(poly, fill=hexc("#000000"))
            d.line(poly + [poly[0]], fill=hexc("#ffffff", 70), width=max(1, s))
            ink = hexc("#e1e6e6", 90)
        ctext(d, CW * s / 2, y + 5 * s, f"{c['btn']}  [{c['key']}]", F(CJK_B, 14 * s), ink)

    def chip(self, im, s, aff, y):
        d = ImageDraw.Draw(im)
        f = F(CJK_B, 11 * s)
        txt, kind = aff
        col = self.OP if kind == "op" else hexc("#ffffff")
        wl = tw(d, "影响", f)
        wc = tw(d, txt, f) + 14 * s
        x = CW * s / 2 - (wl + 8 * s + wc) / 2
        d.text((x, y), "影响", font=f, fill=hexc("#e1e6e6", 170))
        x += wl + 8 * s
        d.rectangle([x, y, x + wc, y + 17 * s], fill=hexc("#000000"), outline=hexc("#ffffff", 60))
        d.rectangle([x, y, x + 2 * s, y + 17 * s], fill=col)
        d.text((x + 8 * s, y + 1 * s), txt, font=f, fill=self.INK)


# ---------------------------------------------------------------- 背景
def bright_snow(w, h, s, seed=3, dim=0.86, rock_thr=0.84):
    """亮雪原占位：冷白雪 + 低频阴影 + 稀疏岩块；选卡时压暗按 dim 近似（不去饱和）。"""
    rng = np.random.default_rng(seed)
    pix = 2 * s
    gw, gh = w // pix + 2, h // pix + 2

    def lowfreq(cell):
        cw_, ch_ = gw // cell + 2, gh // cell + 2
        g = rng.random((ch_, cw_))
        img = Image.fromarray((g * 255).astype(np.uint8)).resize((cw_ * cell, ch_ * cell), Image.BICUBIC)
        return np.asarray(img, dtype=np.float32)[:gh, :gw] / 255.0
    n = 0.6 * lowfreq(24) + 0.3 * lowfreq(8) + 0.1 * lowfreq(3)
    hi, lo = np.array([0xe4, 0xe9, 0xee], np.float32), np.array([0xb4, 0xbe, 0xc9], np.float32)
    t = np.clip((n - 0.3) / 0.4, 0, 1)[..., None]
    base_ = lo * (1 - t) + hi * t + rng.random((gh, gw, 1)) * 6 - 3
    rock = (lowfreq(10) > rock_thr) & (t[..., 0] < 0.6)
    base_[rock] = np.array([0x3a, 0x40, 0x48])
    base_ = base_ * dim
    img = Image.fromarray(np.clip(base_, 0, 255).astype(np.uint8), "RGB").resize((gw * pix, gh * pix), Image.NEAREST)
    return img.crop((0, 0, w, h)).convert("RGBA")


def heading2(im, s, cx, y, dark_text):
    d = ImageDraw.Draw(im)
    col = (24, 28, 34, 255) if dark_text else (236, 240, 244, 255)
    e = cond_en("SAMI · CHOOSE ONE", 10, col[:3] + (170,), s, italic=False, track=5)
    im.alpha_composite(e, (int(cx - e.width / 2), int(y)))
    ctext(d, cx, y + 16 * s, "选择", F(CJK_B, 24 * s), col)


def scene(st, s, bright, w=610, h=470):
    bg = bright_snow(w * s, h * s, s) if bright else snow_field(w * s, h * s, s, seed=7)
    heading2(bg, s, w * s / 2, 8 * s, bright)
    gap = 22
    x = (w - (2 * CW + gap)) / 2
    for c in CARDS2:
        card = render_card(st, c, s)
        sh = Image.new("RGBA", card.size, (0, 0, 0, 0))
        sh.paste((0, 0, 0, 90 if bright else 110), (0, 0, card.width, card.height), card.split()[3])
        sh = sh.filter(ImageFilter.GaussianBlur(6 * s))
        bg.alpha_composite(sh, (int(x * s + 3 * s), int(66 * s + 5 * s)))
        bg.alpha_composite(card, (int(x * s), int(66 * s)))
        x += CW + gap
    return bg


def button_panel(st, bright, s=2):
    """主按钮三态，2 倍，放在卡面底色上。"""
    w, h = CW * s, 3 * 46 * s + 20 * s
    im = Image.new("RGBA", (w + 40, h), (0, 0, 0, 0))
    bg = bright_snow(w + 40, h, s) if bright else snow_field(w + 40, h, s, seed=2)
    im.alpha_composite(bg)
    card = Image.new("RGBA", (CW * s, CH * s), (0, 0, 0, 0))
    st.panel(card, s)
    im.alpha_composite(card.crop((0, 0, w, h)), (20, 0))
    c = CARDS[0]
    for i, state in enumerate(("normal", "hover", "disabled")):
        layer = Image.new("RGBA", (CW * s, 40 * s), (0, 0, 0, 0))
        st.button(layer, s, c, 5 * s, state)
        im.alpha_composite(layer, (20, int(10 * s + i * 46 * s)))
    return im


def main():
    os.makedirs(OUT, exist_ok=True)
    styles = [Light(), Canon()]
    W = 1900
    SH = 470
    shot = Image.open(IS_SHOT).convert("RGBA") if IS_SHOT and os.path.exists(IS_SHOT) else None
    rowh = SH + 80
    H = 150 + rowh + 2 * (rowh + 60) + int(CH * 1.2) + 110
    im = Image.new("RGBA", (W, H), hexc("#0c0f13"))
    d = ImageDraw.Draw(im)
    label(d, 36, 22, "萨米卡片第二轮：方向 1 浅色雪卡 / 方向 2 贴原作，与水月实机卡对照（docs/397 §4.6）", 32)
    label(d, 36, 68, "程序画的方向示意，不是游戏截图（水月一行除外）。信息版式与水月完全相同；语义色（干员色条、稀有签）不动；不用绿色、不用冰蓝 194° / 倒计时青 175°。", 16, (150, 160, 172), False)
    label(d, 36, 96, "每个方向：左 = 暗化的局内背景（现行地图压暗），中 = 亮雪地背景（地图会话新底，选卡压暗按 86% 近似），右 = 主按钮常态 / 悬停 / 不可用（2 倍）。", 16, (150, 160, 172), False)
    y = 136
    label(d, 36, y, "水月（现行，实机截图 1 倍）", 22, (200, 190, 255))
    if shot is not None:
        k = shot.width / 1280
        crop = shot.crop((int(180 * k), int(92 * k), int(1100 * k), int(588 * k)))
        crop = crop.resize((int(crop.width * SH / crop.height), SH), Image.LANCZOS)
        im.alpha_composite(crop, (36, y + 36))
        xn = 36 + crop.width + 24
    else:
        xn = 960
    notes = ["炭灰玻璃板 + 平直细线框；白底英文标签 + 灰蓝实心按钮", "图标后细圆环 + 放射刻度；板面平涂",
             "方向 1 和它：板面明暗完全反过来（浅卡深字），差异最大", "方向 2 和它：同是深色，但纯黑纯白高对比、八边形切角剪影、星图注记，",
             "  水月是中性炭灰 + 灰蓝，对比度低、直角"]
    for i, ln in enumerate(notes):
        label(d, xn, y + 44 + i * 30, "· " + ln, 16, (205, 212, 220), False)
    if REF and os.path.exists(REF):
        ref = Image.open(REF).convert("RGBA")
        ref = ref.resize((int(ref.width * 200 / ref.height), 200), Image.LANCZOS)
        im.alpha_composite(ref, (xn, y + 36 + SH - 200))
        label(d, xn + ref.width + 12, y + 36 + SH - 200, "原作参照：文化比较实机图", 15, (150, 160, 172), False)
        label(d, xn + ref.width + 12, y + 36 + SH - 172, "（方向 2 的取色来源，只作内部参照）", 15, (150, 160, 172), False)
        sw = [("#000000", "徽章底"), ("#ffffff", "描线"), ("#e1e6e6", "正文"), ("#050709", "底·暗"), ("#2c3943", "底·亮")]
        for j, (hx, nm) in enumerate(sw):
            xx = xn + ref.width + 12 + j * 70
            d.rectangle([xx, y + 36 + SH - 130, xx + 56, y + 36 + SH - 84], fill=hexc(hx), outline=hexc("#5a6470"))
            label(d, xx, y + 36 + SH - 78, hx, 12, (170, 178, 188), False)
            label(d, xx, y + 36 + SH - 60, nm, 12, (170, 178, 188), False)
    y += rowh
    for st in styles:
        label(d, 36, y, st.title, 24)
        label(d, 36, y + 34, st.sub, 15, (160, 170, 182), False)
        a = scene(st, 1, False)
        b = scene(st, 1, True)
        im.alpha_composite(a, (36, y + 64))
        im.alpha_composite(b, (36 + a.width + 16, y + 64))
        bp = button_panel(st, True)
        im.alpha_composite(bp, (36 + 2 * a.width + 32, y + 64))
        bp2 = button_panel(st, False)
        if y + 64 + bp.height + 10 + bp2.height <= y + 64 + SH:
            im.alpha_composite(bp2, (36 + 2 * a.width + 32, y + 64 + bp.height + 10))
        y += rowh + 60
        p = os.path.join(OUT, f"397w_{st.key}.png")
        one = Image.new("RGBA", (a.width * 2 + 16 + 40, a.height + 40), hexc("#0c0f13"))
        one.alpha_composite(a, (20, 20))
        one.alpha_composite(b, (36 + a.width, 20))
        one.convert("RGB").save(p, optimize=True)
    label(d, 36, y, "1.2 倍单卡对照：水月 → 方向 1 升级卡 / 节点卡 → 方向 2 升级卡 / 节点卡（亮雪地底）", 22, (232, 200, 150))
    sc = 1.2
    cw, chh = int(CW * sc), int(CH * sc)
    bgc = bright_snow(W - 72, chh + 40, 2)
    xs = 20
    if shot is not None:
        k = shot.width / 1280
        c0 = shot.crop((int(197 * k), int(190 * k), int((197 + CW) * k), int((190 + CH) * k))).resize((cw, chh), Image.LANCZOS)
        bgc.alpha_composite(c0, (xs, 20))
    xs += cw + 24
    for st in styles:
        for c in CARDS2:
            cc = render_card(st, c, 2).resize((cw, chh), Image.LANCZOS)
            bgc.alpha_composite(cc, (xs, 20))
            xs += cw + 24
    im.alpha_composite(bgc, (36, y + 40))
    p = os.path.join(OUT, "397w_overview.png")
    im.convert("RGB").save(p, optimize=True)
    print(p)


if __name__ == "__main__":
    main()
