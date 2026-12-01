"""docs/397 萨米界面方向稿：局内卡片三个外观方向（程序画的静态示意，不是游戏截图）。

用法：python tools/probes/sami_ui_cards_sheet.py [输出目录]
缺省输出 docs/reference/397_*.png：
  397_dir_a.png / 397_dir_b.png / 397_dir_c.png  每个方向：1 倍场景（三张卡叠在萨米雪地占位上）+ 2 倍三张卡
  397_overview.png                                总览：三类界面清单摘要 + 三个方向并排
卡片信息版式照现行 choice_panel（272×382：标签条 / 序号 / 图标 / 名字 / 说明 / 「影响」/ 按钮），
只换框、装饰、底纹、配色。雪地是压暗的灰蓝雪 + 黑苔原占位（地图会话的正式地砖到了再换）。
只用 PIL + numpy；中文用本机 Noto Sans SC Bold（与游戏 ui.ttf 同族），拉丁用游戏的 Montserrat。
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "docs", "reference")
CJK_B = "C:/Windows/Fonts/Noto Sans SC Bold (TrueType).otf"
CJK = "C:/Windows/Fonts/Noto Sans SC (TrueType).otf"
SERIF = os.path.join(ROOT, "game", "fonts", "serif.ttf")
LAT_B = os.path.join(ROOT, "game", "fonts", "montserrat_bold.ttf")
LAT_S = os.path.join(ROOT, "game", "fonts", "montserrat_semibold.ttf")
ICON_SPEED = os.path.join(ROOT, "game", "art", "ui", "growth", "growth_speed.png")

CW, CH = 272, 382
_fc = {}


def F(path, size):
    k = (path, int(size))
    if k not in _fc:
        _fc[k] = ImageFont.truetype(path, max(6, int(size)))
    return _fc[k]


def hexc(s, a=255):
    s = s.lstrip("#")
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), a)


def tw(d, txt, font):
    b = d.textbbox((0, 0), txt, font=font)
    return b[2] - b[0]


def ctext(d, cx, y, txt, font, fill):
    d.text((cx - tw(d, txt, font) / 2, y), txt, font=font, fill=fill)


def cond_en(txt, size, fill, s, italic=True, track=1.0):
    """压缩斜体英文小标（游戏 UI.cond：横向 0.82 + 略斜）。返回 RGBA 小图。"""
    f = F(LAT_B, size * s)
    tmp = Image.new("RGBA", (int(len(txt) * size * s * 1.2 + 20), int(size * s * 1.8)), (0, 0, 0, 0))
    dd = ImageDraw.Draw(tmp)
    x = 2
    for ch in txt:
        dd.text((x, 0), ch, font=f, fill=fill)
        x += tw(dd, ch, f) + track * s
    tmp = tmp.crop((0, 0, int(x + 4), tmp.height))
    tmp = tmp.resize((max(1, int(tmp.width * 0.82)), tmp.height), Image.LANCZOS)
    if italic:
        sh = 0.18
        tmp = tmp.transform((int(tmp.width + tmp.height * sh), tmp.height), Image.AFFINE,
                            (1, sh, -tmp.height * sh, 0, 1, 0), Image.BICUBIC)
    bb = tmp.getbbox()
    return tmp.crop((0, 0, bb[2] + 1, tmp.height)) if bb else tmp


def wrap(d, txt, font, width):
    lines, cur = [], ""
    for ch in txt:
        if tw(d, cur + ch, font) > width and cur:
            if ch in "，。；、）」%":
                cur += ch
                continue
            lines.append(cur)
            cur = ch
        else:
            cur += ch
    if cur:
        lines.append(cur)
    return lines


# ---------------------------------------------------------------- 像素小图标（16×16）
def px_icon(kind, col):
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    c = col
    if kind == "lossgain":      # 失与得：天平
        d.line([(8, 2), (8, 13)], fill=c)
        d.line([(3, 4), (13, 4)], fill=c)
        d.line([(5, 14), (11, 14)], fill=c)
        for x0 in (1, 10):
            d.line([(x0 + 2, 4), (x0, 9)], fill=c)
            d.line([(x0 + 2, 4), (x0 + 4, 9)], fill=c)
            d.line([(x0, 9), (x0 + 4, 9)], fill=c)
        d.point([(8, 1)], fill=c)
    elif kind == "neutralizer":  # 范式中和仪：六角框里一枚冰晶核
        pts = [(8, 1), (14, 4), (14, 11), (8, 14), (2, 11), (2, 4)]
        d.polygon(pts, outline=c)
        d.line([(8, 4), (8, 11)], fill=c)
        d.line([(5, 6), (11, 9)], fill=c)
        d.line([(5, 9), (11, 6)], fill=c)
        d.point([(8, 7)], fill=(255, 255, 255, 255))
    return im


def pixel_icon_rgba(kind, col, scale):
    return px_icon(kind, col).resize((16 * scale, 16 * scale), Image.NEAREST)


def growth_icon(scale):
    im = Image.open(ICON_SPEED).convert("RGBA")
    return im.resize((32 * scale, 32 * scale), Image.NEAREST)


# ---------------------------------------------------------------- 萨米雪地占位
def snow_field(w, h, s, seed=7, darken=True):
    """压暗的灰蓝雪 + 黑苔原斑块 + 稀疏雪粒 + 苔原虹光点；pix = 2*s 设计像素格。"""
    rng = np.random.default_rng(seed)
    pix = 2 * s
    gw, gh = w // pix + 2, h // pix + 2
    # 低频噪声：几层双线性插值
    def lowfreq(cell):
        cw_, ch_ = gw // cell + 2, gh // cell + 2
        g = rng.random((ch_, cw_))
        img = Image.fromarray((g * 255).astype(np.uint8)).resize((cw_ * cell, ch_ * cell), Image.BICUBIC)
        return np.asarray(img, dtype=np.float32)[:gh, :gw] / 255.0
    n = 0.55 * lowfreq(22) + 0.3 * lowfreq(9) + 0.15 * lowfreq(3)
    snow = np.array([0x4a, 0x57, 0x69], np.float32)   # 灰蓝雪
    snow_hi = np.array([0x5c, 0x6a, 0x7e], np.float32)
    moss = np.array([0x16, 0x1a, 0x1f], np.float32)   # 黑苔原
    t = np.clip((n - 0.36) / 0.16, 0, 1)[..., None]
    base = moss * (1 - t) + (snow * 0.8 + snow_hi * 0.2) * t
    jitter = rng.random((gh, gw, 1)) * 10 - 5
    base = base + jitter
    # 雪粒
    sp = rng.random((gh, gw)) < 0.012
    base[sp] = base[sp] * 0.4 + np.array([0xb8, 0xc4, 0xd4]) * 0.6
    # 苔原上的虹光点（只落在苔原上）
    ir = (rng.random((gh, gw)) < 0.004) & (t[..., 0] < 0.3)
    hues = rng.random(ir.sum())
    cols = np.stack([0.6 + 0.4 * np.cos(2 * np.pi * (hues + k / 3)) for k in range(3)], 1) * 200
    base[ir] = cols
    img = Image.fromarray(np.clip(base, 0, 255).astype(np.uint8), "RGB").resize((gw * pix, gh * pix), Image.NEAREST)
    img = img.crop((0, 0, w, h))
    if darken:   # 选卡时 ui_band 去饱和压暗（近似）
        a = np.asarray(img, np.float32)
        g = a.mean(axis=2, keepdims=True)
        a = (a * 0.5 + g * 0.5) * 0.58
        img = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGB")
    return img.convert("RGBA")


# ---------------------------------------------------------------- 卡片内容（玩家可见文字按 docs/76）
CARDS = [
    {"kind": "upgrade", "en": "MOBILITY", "cat": "机动 · 基础", "idx": "1", "name": "轻盈",
     "desc": "队长移动速度 +10%", "lv": "等级 1 → 2", "aff": ("队长 · 斯卡蒂", "op"), "btn": "选择", "key": "1"},
    {"kind": "node", "en": "LOST AND FOUND", "cat": "路口", "idx": "2", "name": "失与得",
     "desc": "付出代价，换取资源", "lv": "", "aff": None, "btn": "翻开", "key": "2"},
    {"kind": "relic", "en": "DEBUFF", "cat": "削弱敌人 · 稀有", "idx": "3", "name": "范式中和仪",
     "desc": "国度中的敌人攻击速度 -30%", "lv": "", "rare": "RARE", "aff": ("全队", "all"), "btn": "选择", "key": "3"},
]


# ================================================================ 方向 A：霜银 · 冰晶刻线
class StyleA:
    key = "a"
    title = "方向 A　霜银 · 冰晶刻线"
    sub = "深板岩玻璃板 + 银白双线；四角冰晶刻点；图标底 = 圆形星图 + 黑底白描八边形徽章（原作文化比较的语言）；主操作 = 霜银底墨字"
    INK = hexc("#eef2f6")
    SUB = hexc("#9ba7b6")
    LINE = hexc("#c9d3e0", 90)
    ACC = hexc("#dfe6ee")          # 主色：霜银（饱和 < 10%，不占冰蓝 / 青蓝保留色）
    ACC_INK = hexc("#111820")
    OP = hexc("#c7b8ff")           # 干员色示意（斯卡蒂原用干员色，这里只示意）

    def panel(self, im, s):
        d = ImageDraw.Draw(im)
        w, h = im.size
        top, bot = np.array([0x1a, 0x21, 0x2b]), np.array([0x0e, 0x12, 0x18])
        for y in range(h):
            c = top + (bot - top) * (y / h)
            d.line([(0, y), (w, y)], fill=(int(c[0]), int(c[1]), int(c[2]), 232))
        d.rectangle([0, 0, w - 1, h - 1], outline=self.LINE, width=max(1, s))
        # 内衬细线（双线框）
        m = 5 * s
        d.rectangle([m, m, w - 1 - m, h - 1 - m], outline=hexc("#c9d3e0", 34), width=max(1, s // 1))
        # 四角冰晶刻点
        for cx, cy in ((m, m), (w - 1 - m, m), (m, h - 1 - m), (w - 1 - m, h - 1 - m)):
            self.flake(d, cx, cy, 4 * s, self.ACC, s)
        # 顶部一线高光
        d.line([(1, 1), (w - 2, 1)], fill=hexc("#ffffff", 60), width=max(1, s))

    def flake(self, d, cx, cy, r, col, s):
        for k in range(6):
            a = math.pi / 3 * k + math.pi / 6
            d.line([(cx, cy), (cx + r * math.cos(a), cy + r * math.sin(a))], fill=col, width=max(1, s))
        d.ellipse([cx - s, cy - s, cx + s, cy + s], fill=col)

    def tag(self, im, s, c):
        d = ImageDraw.Draw(im)
        x, y = 14 * s, 16 * s
        en = cond_en(c["en"], 10, self.ACC_INK, s)
        bw = en.width + 10 * s
        d.rectangle([x, y, x + bw, y + 18 * s], fill=self.ACC)
        im.alpha_composite(en, (int(x + 5 * s), int(y + 3 * s)))
        d.rectangle([x + bw, y, x + bw + tw(d, c["cat"], F(CJK_B, 11 * s)) + 12 * s, y + 18 * s], fill=hexc("#0b0f14", 220))
        d.text((x + bw + 6 * s, y + 1.5 * s), c["cat"], font=F(CJK_B, 11 * s), fill=self.INK)
        d.text((CW * s - 24 * s, y - 1 * s), c["idx"], font=F(LAT_B, 14 * s), fill=self.SUB)
        if c.get("rare"):
            r = cond_en(c["rare"], 8, self.ACC_INK, s)
            d.rectangle([x, y + 22 * s, x + r.width + 8 * s, y + 35 * s], fill=hexc("#a9b8cc"))
            im.alpha_composite(r, (int(x + 4 * s), int(y + 24 * s)))

    def icon_bg(self, im, s, cx, cy):
        """原作「文化比较」的语言：圆形几何星图（同心圆 + 内接菱形 + 八角星线）+ 黑底白描八边形徽章。"""
        d = ImageDraw.Draw(im)
        faint = hexc("#c9d3e0", 46)
        R = 72 * s
        d.ellipse([cx - R, cy - R, cx + R, cy + R], outline=faint, width=max(1, s))
        r2 = 58 * s
        d.ellipse([cx - r2, cy - r2, cx + r2, cy + r2], outline=hexc("#c9d3e0", 26), width=max(1, s))
        d.polygon([(cx, cy - R), (cx + R, cy), (cx, cy + R), (cx - R, cy)], outline=faint)
        for k in range(8):   # 八角星：隔三连线
            a1 = math.pi / 4 * k - math.pi / 2
            a2 = math.pi / 4 * (k + 3) - math.pi / 2
            d.line([(cx + R * math.cos(a1), cy + R * math.sin(a1)), (cx + R * math.cos(a2), cy + R * math.sin(a2))], fill=hexc("#c9d3e0", 22), width=max(1, s))
        for k in range(4):   # 四向刻度
            a = math.pi / 2 * k
            d.line([(cx + (R - 4 * s) * math.cos(a), cy + (R - 4 * s) * math.sin(a)), (cx + (R + 5 * s) * math.cos(a), cy + (R + 5 * s) * math.sin(a))], fill=hexc("#dfe6ee", 150), width=max(1, s))
        # 黑底白描八边形徽章
        rb = 46 * s
        oct_ = [(cx + rb * math.cos(math.pi / 8 + math.pi / 4 * k), cy + rb * math.sin(math.pi / 8 + math.pi / 4 * k)) for k in range(8)]
        d.polygon(oct_, fill=hexc("#07090c", 235))
        d.line(oct_ + [oct_[0]], fill=hexc("#dfe6ee", 210), width=max(1, s))
        rb2 = rb - 4 * s
        oct2 = [(cx + rb2 * math.cos(math.pi / 8 + math.pi / 4 * k), cy + rb2 * math.sin(math.pi / 8 + math.pi / 4 * k)) for k in range(8)]
        d.line(oct2 + [oct2[0]], fill=hexc("#dfe6ee", 60), width=max(1, s))
        if not getattr(self, "_band_now", False):   # 符文副标放在标签条下（有刻纹带的卡就不画）
            self.runes(d, cx, 44 * s, s, 11)

    def runes(self, d, cx, y, s, n, seed=4):
        """自绘的折线「符文」装饰行（不承载信息、不用原作 FarNorthRunes 字体）。"""
        rng = np.random.default_rng(seed)
        gw, gh, gap = 4 * s, 6 * s, 3 * s
        x = cx - n * (gw + gap) / 2
        col = hexc("#c9d3e0", 120)
        for _ in range(n):
            d.line([(x + gw / 2, y), (x + gw / 2, y + gh)], fill=col, width=max(1, s))
            for _k in range(rng.integers(1, 3)):
                yy = y + rng.integers(0, 4) * gh / 4
                sgn = rng.choice([-1, 1])
                d.line([(x + gw / 2, yy), (x + gw / 2 + sgn * gw / 2, yy + gh / 4)], fill=col, width=max(1, s))
            x += gw + gap

    def button(self, im, s, c, y):
        d = ImageDraw.Draw(im)
        x0, x1 = 16 * s, (CW - 16) * s
        d.rectangle([x0, y, x1, y + 30 * s], fill=self.ACC)
        t = f"{c['btn']}  [{c['key']}]"
        ctext(d, CW * s / 2, y + 5 * s, t, F(CJK_B, 14 * s), self.ACC_INK)

    def chip(self, im, s, aff, y):
        d = ImageDraw.Draw(im)
        f = F(CJK_B, 11 * s)
        txt, kind = aff
        col = self.OP if kind == "op" else self.ACC
        wl = tw(d, "影响", f)
        wc = tw(d, txt, f) + 14 * s
        x = CW * s / 2 - (wl + 8 * s + wc) / 2
        d.text((x, y), "影响", font=f, fill=self.SUB)
        x += wl + 8 * s
        d.rectangle([x, y, x + wc, y + 17 * s], fill=hexc("#0b0f14", 230))
        d.rectangle([x, y, x + 2 * s, y + 17 * s], fill=col)
        d.text((x + 8 * s, y + 1 * s), txt, font=f, fill=self.INK)


# ================================================================ 方向 B：族树 · 木牍刻纹
class StyleB(StyleA):
    key = "b"
    title = "方向 B　族树 · 木牍刻纹"
    sub = "暖深木色板 + 阶梯切角；顶边一道萨米几何刻纹带；主操作 = 赭红（12°）；图标底 = 年轮"
    INK = hexc("#efe7da")
    SUB = hexc("#a89a88")
    LINE = hexc("#7a6250", 200)
    ACC = hexc("#c2563c")          # 赭红：距预警洋红 340° 约 32°、灯火橙 27° 约 15°
    ACC_INK = hexc("#fbf3ea")
    BAND = hexc("#8e6f50")

    def panel(self, im, s):
        d = ImageDraw.Draw(im)
        w, h = im.size
        top, bot = np.array([0x26, 0x1e, 0x18]), np.array([0x15, 0x11, 0x0e])
        k = 7 * s   # 阶梯切角
        mask = Image.new("L", (w, h), 0)
        md = ImageDraw.Draw(mask)
        st = k // 3
        poly = [(k, 0), (w - k, 0), (w - k, st), (w - k + st, st), (w - k + st, 2 * st), (w - k + 2 * st, 2 * st),
                (w - k + 2 * st, k), (w, k), (w, h - k), (w - st, h - k), (w - st, h - k + st), (w - 2 * st, h - k + st),
                (w - 2 * st, h - st), (w - k, h - st), (w - k, h), (k, h), (k, h - st), (2 * st, h - st),
                (2 * st, h - k + st), (st, h - k + st), (st, h - k), (0, h - k), (0, k), (2 * st, k), (2 * st, 2 * st),
                (st * 2, 2 * st), (st, 2 * st), (st, st), (k, st)]
        poly = [(k, 0), (w - k, 0), (w - k, st), (w - st, st), (w - st, k), (w, k), (w, h - k), (w - st, h - k),
                (w - st, h - st), (w - k, h - st), (w - k, h), (k, h), (k, h - st), (st, h - st), (st, h - k),
                (0, h - k), (0, k), (st, k), (st, st), (k, st)]
        md.polygon(poly, fill=255)
        grad = Image.new("RGBA", (w, h))
        gd = ImageDraw.Draw(grad)
        for y in range(h):
            c = top + (bot - top) * (y / h)
            gd.line([(0, y), (w, y)], fill=(int(c[0]), int(c[1]), int(c[2]), 238))
        # 木纹：极淡的横向细纹
        rng = np.random.default_rng(3)
        for _ in range(26):
            yy = rng.integers(40 * s, h - 10 * s)
            gd.line([(rng.integers(0, w // 3), yy), (rng.integers(w // 2, w), yy + rng.integers(-2, 3) * s)], fill=hexc("#3a2e24", 90), width=1)
        im.paste(grad, (0, 0), mask)
        d.polygon(poly, outline=self.LINE)
        # 顶部萨米几何刻纹带（三角 + 菱形交替）
        y0, y1 = 42 * s, 50 * s
        d.line([(10 * s, y0), (w - 10 * s, y0)], fill=self.BAND, width=max(1, s))
        d.line([(10 * s, y1), (w - 10 * s, y1)], fill=self.BAND, width=max(1, s))
        step = 12 * s
        x = 14 * s
        i = 0
        while x + step < w - 12 * s:
            if i % 3 == 1:
                cx = x + step / 2
                d.polygon([(cx, y0 + 1 * s), (cx + 3 * s, (y0 + y1) / 2), (cx, y1 - 1 * s), (cx - 3 * s, (y0 + y1) / 2)], fill=self.ACC)
            else:
                d.line([(x, y1 - s), (x + step / 2, y0 + s), (x + step, y1 - s)], fill=self.BAND, width=max(1, s))
            x += step
            i += 1

    def tag(self, im, s, c):
        d = ImageDraw.Draw(im)
        x, y = 14 * s, 15 * s
        en = cond_en(c["en"], 10, self.ACC_INK, s)
        bw = en.width + 10 * s
        d.rectangle([x, y, x + bw, y + 18 * s], fill=self.ACC)
        im.alpha_composite(en, (int(x + 5 * s), int(y + 3 * s)))
        d.text((x + bw + 6 * s, y + 1.5 * s), c["cat"], font=F(CJK_B, 11 * s), fill=self.INK)
        d.text((CW * s - 24 * s, y - 1 * s), c["idx"], font=F(LAT_B, 14 * s), fill=self.SUB)
        if c.get("rare"):
            r = cond_en(c["rare"], 8, hexc("#1a140f"), s)
            d.rectangle([CW * s - 60 * s, y + 39 * s, CW * s - 60 * s + r.width + 8 * s, y + 52 * s], fill=hexc("#d8b98a"))
            im.alpha_composite(r, (int(CW * s - 56 * s), int(y + 41 * s)))

    def icon_bg(self, im, s, cx, cy):
        d = ImageDraw.Draw(im)
        rng = np.random.default_rng(11)
        for i, r in enumerate((30, 40, 49, 57, 64, 70)):
            rr = r * s
            # 年轮：略不圆
            pts = []
            for k in range(90):
                a = 2 * math.pi * k / 90
                j = 1 + 0.025 * math.sin(a * 3 + i) + 0.01 * rng.standard_normal()
                pts.append((cx + rr * j * math.cos(a), cy + rr * j * 0.96 * math.sin(a)))
            d.line(pts + [pts[0]], fill=hexc("#8e6f50", 40 + i * 14), width=max(1, s))

    def button(self, im, s, c, y):
        d = ImageDraw.Draw(im)
        x0, x1 = 16 * s, (CW - 16) * s
        st = 3 * s
        d.polygon([(x0 + st, y), (x1 - st, y), (x1, y + st), (x1, y + 30 * s - st), (x1 - st, y + 30 * s),
                   (x0 + st, y + 30 * s), (x0, y + 30 * s - st), (x0, y + st)], fill=self.ACC)
        ctext(d, CW * s / 2, y + 5 * s, f"{c['btn']}  [{c['key']}]", F(CJK_B, 14 * s), self.ACC_INK)

    def chip(self, im, s, aff, y):
        d = ImageDraw.Draw(im)
        f = F(CJK_B, 11 * s)
        txt, kind = aff
        col = hexc("#c7b8ff") if kind == "op" else hexc("#d8b98a")
        wl = tw(d, "影响", f)
        wc = tw(d, txt, f) + 14 * s
        x = CW * s / 2 - (wl + 8 * s + wc) / 2
        d.text((x, y), "影响", font=f, fill=self.SUB)
        x += wl + 8 * s
        d.rectangle([x, y, x + wc, y + 17 * s], fill=hexc("#120e0b", 235))
        d.rectangle([x, y, x + 2 * s, y + 17 * s], fill=col)
        d.text((x + 8 * s, y + 1 * s), txt, font=f, fill=self.INK)


# ================================================================ 方向 C：手簿 · 勘察笔记（浅色）
class StyleC(StyleA):
    key = "c"
    title = "方向 C　手簿 · 勘察笔记（浅色）"
    sub = "雪白纸面（亮度封顶 ~88%）+ 墨线双框 + 点阵方格；序号像手簿页码；主操作 = 墨黑底纸白字；红印章只点稀有"
    INK = hexc("#151a20")
    SUB = hexc("#5c6470")
    LINE = hexc("#151a20")
    ACC = hexc("#151a20")
    ACC_INK = hexc("#e4e8ed")
    RED = hexc("#b5432f")

    def panel(self, im, s):
        d = ImageDraw.Draw(im)
        w, h = im.size
        d.rectangle([0, 0, w - 1, h - 1], fill=hexc("#dfe3e8", 245))
        # 细方格（勘察手簿）
        g = 16 * s   # 点阵方格（只画交点，保持干净）
        for x in range(g, w, g):
            for y in range(g, h, g):
                d.rectangle([x, y, x + max(0, s - 1), y + max(0, s - 1)], fill=hexc("#7d8896", 90))
        d.rectangle([0, 0, w - 1, h - 1], outline=self.LINE, width=max(1, 2 * s))
        m = 5 * s
        d.rectangle([m, m, w - 1 - m, h - 1 - m], outline=hexc("#151a20", 120), width=max(1, s))
        # 右下角折角
        k = 14 * s
        d.polygon([(w - 1 - k, h - 1), (w - 1, h - 1 - k), (w - 1, h - 1)], fill=hexc("#2a2f36"))
        d.polygon([(w - 1 - k, h - 1), (w - 1, h - 1 - k), (w - 1 - k, h - 1 - k)], fill=hexc("#c3c9d1"))

    def tag(self, im, s, c):
        d = ImageDraw.Draw(im)
        x, y = 14 * s, 15 * s
        en = cond_en(c["en"], 10, self.INK, s)
        im.alpha_composite(en, (int(x), int(y + 3 * s)))
        d.line([(x, y + 20 * s), (x + en.width, y + 20 * s)], fill=self.INK, width=max(1, s))
        d.text((x + en.width + 8 * s, y + 1.5 * s), c["cat"], font=F(CJK_B, 11 * s), fill=self.SUB)
        # 页码式序号
        n = "0" + c["idx"]
        d.text((CW * s - 16 * s - tw(d, n, F(LAT_B, 18 * s)), y - 3 * s), n, font=F(LAT_B, 18 * s), fill=self.INK)
        if c.get("rare"):
            # 红印章
            rx, ry = CW * s - 64 * s, 70 * s
            st = Image.new("RGBA", (int(44 * s), int(22 * s)), (0, 0, 0, 0))
            sd = ImageDraw.Draw(st)
            sd.rectangle([0, 0, st.width - 1, st.height - 1], outline=self.RED, width=max(1, 2 * s))
            ctext(sd, st.width / 2, 2 * s, "稀有", F(CJK_B, 12 * s), self.RED)
            st = st.rotate(-8, resample=Image.BICUBIC, expand=True)
            im.alpha_composite(st, (int(rx), int(ry)))

    def icon_bg(self, im, s, cx, cy):
        d = ImageDraw.Draw(im)
        r = 62 * s
        d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=hexc("#151a20", 150), width=max(1, s))
        # 罗盘刻度
        for k in range(48):
            a = 2 * math.pi * k / 48
            l = (8 if k % 12 == 0 else 4 if k % 4 == 0 else 2) * s
            d.line([(cx + r * math.cos(a), cy + r * math.sin(a)), (cx + (r + l) * math.cos(a), cy + (r + l) * math.sin(a))],
                   fill=hexc("#151a20", 160), width=max(1, s))
        d.line([(cx - r - 14 * s, cy), (cx - r - 4 * s, cy)], fill=self.INK, width=max(1, s))
        d.line([(cx + r + 4 * s, cy), (cx + r + 14 * s, cy)], fill=self.INK, width=max(1, s))
        # 图标底一块浅灰，保证像素图标在浅底上也读得清
        r2 = 46 * s
        d.ellipse([cx - r2, cy - r2, cx + r2, cy + r2], fill=hexc("#2a3038"))

    def button(self, im, s, c, y):
        d = ImageDraw.Draw(im)
        x0, x1 = 16 * s, (CW - 16) * s
        d.rectangle([x0, y, x1, y + 30 * s], fill=self.ACC)
        ctext(d, CW * s / 2, y + 5 * s, f"{c['btn']}  [{c['key']}]", F(CJK_B, 14 * s), self.ACC_INK)

    def chip(self, im, s, aff, y):
        d = ImageDraw.Draw(im)
        f = F(CJK_B, 11 * s)
        txt, kind = aff
        col = hexc("#7a5cff") if kind == "op" else self.INK
        wl = tw(d, "影响", f)
        wc = tw(d, txt, f) + 14 * s
        x = CW * s / 2 - (wl + 8 * s + wc) / 2
        d.text((x, y), "影响", font=f, fill=self.SUB)
        x += wl + 8 * s
        d.rectangle([x, y, x + wc, y + 17 * s], outline=self.INK, width=max(1, s))
        d.rectangle([x, y, x + 3 * s, y + 17 * s], fill=col)
        d.text((x + 8 * s, y + 1 * s), txt, font=f, fill=self.INK)


class StyleAR(StyleA):
    """推荐组合：A 为底，节点卡 / 密文板加 B 的几何刻纹带（霜银色，不用赭红）。"""
    key = "ar"
    title = "推荐　A + 霜银刻纹带（节点卡 / 密文板专属）"
    sub = "升级 / 藏品 / 商店卡同 A；节点卡与密文板在标签条下加一道萨米几何刻纹带（霜银），作萨米机制的记号"
    band_kinds = ("node",)

    def band(self, im, s):
        d = ImageDraw.Draw(im)
        w = im.width
        y0, y1 = 42 * s, 50 * s
        col = hexc("#9aa8ba")
        d.line([(12 * s, y0), (w - 12 * s, y0)], fill=col, width=max(1, s))
        d.line([(12 * s, y1), (w - 12 * s, y1)], fill=col, width=max(1, s))
        step = 12 * s
        x, i = 16 * s, 0
        while x + step < w - 14 * s:
            if i % 3 == 1:
                cx = x + step / 2
                d.polygon([(cx, y0 + 1 * s), (cx + 3 * s, (y0 + y1) / 2), (cx, y1 - 1 * s), (cx - 3 * s, (y0 + y1) / 2)], fill=self.ACC)
            else:
                d.line([(x, y1 - s), (x + step / 2, y0 + s), (x + step, y1 - s)], fill=col, width=max(1, s))
            x += step
            i += 1


STYLES = [StyleA(), StyleB(), StyleC()]


def render_card(st, c, s):
    """一张卡：信息版式照 choice_panel，只换外观。"""
    im = Image.new("RGBA", (CW * s, CH * s), (0, 0, 0, 0))
    st.panel(im, s)
    st.tag(im, s, c)
    st._band_now = c["kind"] in getattr(st, "band_kinds", ())
    if st._band_now:
        st.band(im, s)
    d = ImageDraw.Draw(im)
    cx, cy = CW * s / 2, 128 * s
    st.icon_bg(im, s, cx, cy)
    if c["kind"] == "upgrade":
        ic = growth_icon(3 * s)
    elif c["kind"] == "node":
        ic = pixel_icon_rgba("lossgain", (233, 236, 241, 255) if st.key != "c" else (233, 236, 241, 255), 5 * s)
    else:
        ic = pixel_icon_rgba("neutralizer", (210, 222, 236, 255), 5 * s)
    im.alpha_composite(ic, (int(cx - ic.width / 2), int(cy - ic.height / 2)))
    # 名字
    ctext(d, cx, 210 * s, c["name"], F(CJK_B, 20 * s), st.INK)
    # 说明
    f = F(CJK_B, 14 * s)
    y = 246 * s
    for ln in wrap(d, c["desc"], f, (CW - 40) * s):
        ctext(d, cx, y, ln, f, st.SUB if st.key != "c" else hexc("#2b313a"))
        y += 21 * s
    if c.get("lv"):
        ctext(d, cx, y + 2 * s, c["lv"], F(CJK_B, 11 * s), st.SUB)
    if c["kind"] == "node":
        ctext(d, cx, 290 * s, "翻开前不知道代价是什么", F(CJK_B, 11 * s), st.SUB)
    if c.get("aff"):
        st.chip(im, s, c["aff"], 304 * s)
    st.button(im, s, c, 336 * s)
    return im


def heading(im, s, cx, y, cn, en, col_main, col_sub):
    d = ImageDraw.Draw(im)
    e = cond_en(en, 10, col_sub, s, italic=False, track=5)
    im.alpha_composite(e, (int(cx - e.width / 2), int(y)))
    f = F(CJK_B, 24 * s)
    w = tw(d, cn, f)
    ctext(d, cx, y + 16 * s, cn, f, col_main)
    for sgn in (-1, 1):
        x0 = cx + sgn * (w / 2 + 14 * s)
        d.line([(x0, y + 32 * s), (x0 + sgn * 12 * s, y + 32 * s)], fill=col_main, width=max(2, 2 * s))
        for i in range(60):
            a = int(120 * (1 - i / 60))
            xx = x0 + sgn * (18 + i * 3) * s
            d.line([(xx, y + 32 * s), (xx + sgn * 3 * s, y + 32 * s)], fill=col_main[:3] + (a,), width=max(1, s))


def scene(st, s, w=920, h=470, cards=CARDS, seed=7):
    bg = snow_field(w * s, h * s, s, seed=seed)
    heading(bg, s, w * s / 2, 8 * s, "选择", "SAMI · CHOOSE ONE", (236, 240, 244, 255), (170, 180, 192, 255))
    gap = 22
    x = (w - (len(cards) * CW + (len(cards) - 1) * gap)) / 2
    for c in cards:
        card = render_card(st, c, s)
        # 投影
        sh = Image.new("RGBA", card.size, (0, 0, 0, 0))
        sh.paste((0, 0, 0, 110), (0, 0, card.width, card.height), card.split()[3])
        sh = sh.filter(ImageFilter.GaussianBlur(6 * s))
        bg.alpha_composite(sh, (int(x * s + 3 * s), int(66 * s + 5 * s)))
        bg.alpha_composite(card, (int(x * s), int(66 * s)))
        x += CW + gap
    return bg


def label(d, x, y, txt, size=18, col=(232, 236, 240), bold=True):
    d.text((x, y), txt, font=F(CJK_B if bold else CJK, size), fill=col)


def direction_sheet(st):
    W = 1800
    one = scene(st, 1)
    two = scene(st, 2, w=870, h=470, seed=9)  # 2 倍：同一场景的设计像素 ×2
    H = 90 + one.height + 60 + two.height + 30
    im = Image.new("RGBA", (W, H), hexc("#0c0f13"))
    d = ImageDraw.Draw(im)
    label(d, 30, 18, st.title, 28)
    label(d, 30, 56, st.sub, 16, (160, 170, 182), False)
    im.alpha_composite(one, (30, 90))
    label(d, 30 + one.width + 24, 100, "1 倍（1280×720 逻辑像素下的实际大小）", 16, (160, 170, 182), False)
    notes = {
        "a": ["· 水月：炭灰板 + 青色主按钮 + 放射细线光环", "· 萨米 A：板岩玻璃 + 霜银按钮 + 星图 / 八边形徽章", "· 风险：整体偏灰、与水月同属「深色玻璃」，", "  差异主要在主色和饰角，辨识度中等"],
        "b": ["· 木色 + 赭红，和水月冷紫最远，辨识度最高", "· 刻纹带呼应密文板（布局 / 本因）的「刻写」", "· 风险：暖色在灰蓝雪上抢眼；赭红离灯火橙 15°，", "  萨米无灯火所以不冲突，但离预警洋红只 32°"],
        "c": ["· 浅纸面 + 墨线，与水月深色板完全不同", "· 「探险者手簿」切主题标题「探索者」", "· 风险：浅卡面积大、手机上刺眼；像素图标要垫深底；", "  HUD 不能跟着浅色（盖住战场），只用于暂停类卡片"],
    }[st.key]
    for i, ln in enumerate(notes):
        label(d, 30 + one.width + 24, 136 + i * 28, ln, 16, (205, 212, 220), False)
    y2 = 90 + one.height + 20
    label(d, 30, y2, "2 倍（同一场景放大 2 倍渲染：1440p / 4K 桌面与手机缩放后的观感）", 16, (160, 170, 182), False)
    im.alpha_composite(two, (30, y2 + 34))
    p = os.path.join(OUT, f"397_dir_{st.key}.png")
    im.convert("RGB").save(p, optimize=True)
    return p, one


CLASSES = [
    ("A 通用（不动）", "#9ba7b6", [
        "设置 / 键位 / 触屏布局编辑", "选人（B+）· 图鉴外壳与干员页（C4′ 锚点）",
        "作战记录 · 加载页 · 寻访 · 勋章 · 反馈", "指挥圆盘（终末地风格）· 暂停菜单 · 指南外壳"]),
    ("B 换色（版式不动，走主题色板）", "#d9c8a0", [
        "HUD 通用件：生命 / 等级 / 击杀时间 / 编队 / 藏品栏", "结算 · 图鉴里的敌人页 / 藏品页 / 档案页（内容按主题换）",
        "Boss 血条 · 横幅 · Tab 属性面板 · 终结技徽记", "暂停 / 指南的强调色（青 → 主题主色）"]),
    ("C 重做外观（信息版式沿用）", "#e8a08e", [
        "局内卡片：升级 / 藏品 / 招募 / 商店 / 节点卡", "事件页 · 商人立绘框 · 结局页 · 标题页 · 难度页",
        "HUD 主题机制区：坍缩值 / 国度提示 / 密文板宣告（新）", "认知树（原作对应「文化比较」：4 阶段菱形网格）"]),
]


RESEARCH = [
    ("界面骨架", "黑底 + 白色线描几何（八边形 / 菱形徽章、圆形星图、刻度）+ 一行符文装饰副标；冷灰蓝 #536d7e→#aec5d7；强调是发光青（本作保留色，不照搬）"),
    ("局外成长", "原名「文化比较」，耗「理性视阈」：4 阶段翻页，每页菱形网格从「开始」汇到大菱形「大自然的怜悯」（FREE）"),
    ("密文板", "近八边形切角卡 + 白色做旧刻纹 + 网点；族群红 #b83f38 / 自然青绿 #34847c（≈174°，撞倒计时青）/ 灵魂蓝 #3473ab；全色三色拼、无色灰"),
    ("坍缩", "抗干扰刻度下一圈黑烟环 = 坍缩等级 0–8；范式紫 #6f45c3、白线图标，普通 / 深化用两颗圆点区分"),
    ("节点 / 藏品", "无萨米节点图标文件（未查证）；节点英文可用：LOST AND FOUND / SCOUT / BOSKY PASSAGE…；藏品图标无底框"),
    ("未查证", "局内地图 / 战斗 HUD / 密文宣告界面截图（B站抽帧未做）；游戏内藏品底框；结局页版式"),
]


def overview(paths_scenes):
    W = 1880
    rows = []
    for st, sc in paths_scenes:
        rows.append((st, sc))
    RH = 300
    H = 470 + RH + len(rows) * 520 + 40
    im = Image.new("RGBA", (W, H), hexc("#0c0f13"))
    d = ImageDraw.Draw(im)
    label(d, 36, 22, "萨米主题界面重设计 · 第一阶段总览（docs/397）：调研 + 三类清单 + 卡片候选", 34)
    label(d, 36, 70, "程序画的方向示意，不是游戏截图。雪地为压暗灰蓝雪 + 黑苔原占位；卡片文字按 docs/76，「范式中和仪」效果为样例拟定。", 16, (150, 160, 172), False)
    d.rectangle([36, 108, W - 36, 108 + RH - 20], fill=hexc("#11161c"), outline=hexc("#9ba7b6", 90))
    label(d, 56, 122, "原作调研摘要（PRTS，§1；参照图只作内部参照，不进包）", 22, (220, 228, 236))
    for j, (k, v) in enumerate(RESEARCH):
        yy = 162 + j * 38
        label(d, 56, yy, k, 17, (232, 200, 150))
        label(d, 176, yy, v, 16, (205, 212, 220), False)
    cw = (W - 72 - 40) // 3
    for i, (name, col, items) in enumerate(CLASSES):
        x = 36 + i * (cw + 20)
        y = 110 + RH
        d.rectangle([x, y, x + cw, y + 320], fill=hexc("#141920"), outline=hexc(col, 120))
        d.rectangle([x, y, x + 6, y + 320], fill=hexc(col))
        label(d, x + 22, y + 16, name, 22, hexc(col)[:3])
        for j, it in enumerate(items):
            label(d, x + 22, y + 62 + j * 60, "· " + it, 17, (214, 220, 228), False)
    label(d, 36, 450 + RH, "卡片三个方向 + 推荐组合（每行：1 倍场景 + 2 倍局部）；推荐 A（最贴原作黑底白描几何），节点卡 / 密文板加霜银刻纹带 —— docs/397 §4.4", 18, (232, 200, 150))
    y = 490 + RH
    for st, sc in rows:
        label(d, 36, y, st.title, 22)
        im.alpha_composite(sc, (36, y + 36))
        crop = render_card(st, CARDS[1 if st.key == "ar" else 0], 2).crop((0, 0, CW * 2, 470))
        bgc = snow_field(CW * 2 + 40, 470, 2, seed=5)
        bgc.alpha_composite(crop, (20, 0))
        im.alpha_composite(bgc, (36 + sc.width + 24, y + 36))
        label(d, 36 + sc.width + 24 + bgc.width + 18, y + 40, "2 倍", 16, (150, 160, 172), False)
        y += 520
    p = os.path.join(OUT, "397_overview.png")
    im.convert("RGB").save(p, optimize=True)
    return p


def main():
    os.makedirs(OUT, exist_ok=True)
    out = []
    for st in STYLES:
        p, one = direction_sheet(st)
        print(p)
        out.append((st, one))
    ar = StyleAR()
    out.append((ar, scene(ar, 1)))
    print(overview(out))


if __name__ == "__main__":
    main()
