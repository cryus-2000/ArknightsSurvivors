"""docs/397 §7 萨米界面方向 2「贴原作」定稿稿（程序画的静态示意，不是游戏截图）：
  397f_upgrade.png  升级三选一      397f_node.png  节点翻卡
  397f_event.png    事件页          397f_hud.png   战斗 HUD 主色
每张 = 萨米 1280×720 整屏示意（亮雪原地图占位）+ 右栏：水月实机同屏截图 + 用到的色板令牌 + 要点；HUD 那张另给暗底对照。

用法：python tools/probes/sami_ui_final.py <输出目录> <水月截图目录（含 shot_choice_2/3/4.png）>
色值全部来自 §7.1 色板（原作「文化比较」实机图取色 + 保持不变的语义色）；不用绿色、冰蓝 194°、倒计时青 175°、原作发光青。
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sami_ui_cards_sheet as base  # noqa: E402
from sami_ui_cards_sheet import CW, CH, F, CJK_B, CJK, LAT_B, LAT_S, SERIF, hexc, tw, ctext, cond_en, wrap, px_icon, growth_icon, label  # noqa: E402
from sami_ui_cards_light import Canon, octagon, chamfer  # noqa: E402
import sami_ui_cards_light as light  # noqa: E402


def bright_snow(w, h, s, seed=3, dim=0.86):
    return light.bright_snow(w, h, s, seed=seed, dim=dim, rock_thr=0.9)

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(base.ROOT, "build", "397f")
SHOTS = sys.argv[2] if len(sys.argv) > 2 else None

# ---------------------------------------------------------------- §7.1 萨米色板（令牌）
P = {
    "INK": "#ffffff",        # 描线 / 主文字（原作纯白）
    "TEXT": "#e1e6e6",       # 正文（原作正文色）
    "SUB": "#8e979c",        # 次要字（正文压 60%）
    "BG": "#050709",         # 面板底（原作背景暗端）
    "BG2": "#141b21",        # 卡底下端（往原作 #2c3943 走四成）
    "PLATE": "#050709",      # HUD 底板（亮雪原上的托底，alpha 0.86）
    "BADGE": "#000000",      # 徽章底（原作纯黑）
    "LINE": "#ffffff",       # 细线（alpha 0.16–0.30）
    "COLLAPSE": "#6f45c3",   # 坍缩 / 范式（原作坍缩范式紫）
    # 语义色：跨主题不变（ui.gd 现值）
    "RED": "#ff3d8b", "GOLD": "#f4c04e", "VIOLET": "#7c6bff", "PURPLE": "#a885ff",
}
C = {k: hexc(v) for k, v in P.items()}
CANON = Canon()
W0, H0 = 1280, 720


def rgba(k, a):
    return C[k][:3] + (a,)


def plate(im, box, k=8, a=219, line=60):
    """亮雪原上的托底板：#050709 / alpha 0.86，八边切角，白 0.24 细边。"""
    x0, y0, x1, y1 = [int(v) for v in box]
    w, h = x1 - x0, y1 - y0
    L = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(L)
    poly = chamfer(w, h, k)
    d.polygon(poly, fill=rgba("PLATE", a))
    if line:
        d.polygon(poly, outline=rgba("INK", line))
    im.alpha_composite(L, (x0, y0))


def heading(im, cx, y, en, cn, sub=None):
    d = ImageDraw.Draw(im)
    plate(im, (cx - 230, y - 6, cx + 230, y + (78 if sub else 58)), k=10, a=200, line=0)
    e = cond_en(en, 10, rgba("TEXT", 190), 1, italic=False, track=5)
    im.alpha_composite(e, (int(cx - e.width / 2), int(y)))
    f = F(CJK_B, 26)
    w = tw(d, cn, f)
    ctext(d, cx, y + 14, cn, f, C["INK"])
    for sgn in (-1, 1):   # 原作线端菱形
        x0 = cx + sgn * (w / 2 + 16)
        d.line([(x0, y + 32), (x0 + sgn * 120, y + 32)], fill=rgba("INK", 120), width=1)
        xm = x0 + sgn * 124
        d.polygon([(xm, y + 29), (xm + 3, y + 32), (xm, y + 35), (xm - 3, y + 32)], fill=C["INK"])
    if sub:
        ctext(d, cx, y + 52, sub, F(CJK_B, 13), C["TEXT"])


def runes(d, cx, y, n, col, seed=4, s=1):
    CANON.runes(d, cx, y, s, n, seed)


# ---------------------------------------------------------------- 卡片（升级卡：信息版式同 choice_panel）
def upgrade_card(c, icon, s=1, hover=False):
    st = CANON
    im = Image.new("RGBA", (CW * s, CH * s), (0, 0, 0, 0))
    st.panel(im, s)
    st.tag(im, s, c)
    st._band_now = False
    d = ImageDraw.Draw(im)
    cx, cy = CW * s / 2, 128 * s
    st.icon_bg(im, s, cx, cy)
    im.alpha_composite(icon, (int(cx - icon.width / 2), int(cy - icon.height / 2)))
    ctext(d, cx, 210 * s, c["name"], F(CJK_B, 20 * s), C["INK"])
    f = F(CJK_B, 14 * s)
    y = 246 * s
    for ln in wrap(d, c["desc"], f, (CW - 40) * s):
        ctext(d, cx, y, ln, f, C["TEXT"])
        y += 21 * s
    if c.get("lv"):
        ctext(d, cx, y + 2 * s, c["lv"], F(CJK_B, 11 * s), C["SUB"])
    if c.get("aff"):
        st.chip(im, s, c["aff"], 304 * s)
    st.button(im, s, c, 336 * s, "hover" if hover else "normal")
    if hover:   # 选中：外扩 3 像素白线 + 四角白菱形
        out = Image.new("RGBA", (im.width + 12 * s, im.height + 12 * s), (0, 0, 0, 0))
        od = ImageDraw.Draw(out)
        poly = chamfer(out.width, out.height, 15 * s)
        od.polygon(poly, outline=rgba("INK", 235))
        od.line(poly + [poly[0]], fill=rgba("INK", 235), width=max(2, 2 * s))
        out.alpha_composite(im, (6 * s, 6 * s))
        return out
    return im


def op_icon(shot, box, size):
    """干员节点卡的立绘小像：从水月实机截图里裁（同一份游戏素材，主题无关）。"""
    if shot is None:
        return Image.new("RGBA", (size, size), (0, 0, 0, 0))
    ic = shot.crop(box).convert("RGBA").resize((size, size), Image.NEAREST)
    m = Image.new("L", (size, size), 0)
    ImageDraw.Draw(m).polygon(octagon(size / 2, size / 2, size / 2 - 1), fill=255)
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    out.paste(ic, (0, 0), m)
    return out


# ---------------------------------------------------------------- 节点卡（翻卡：卡背 + 节点图标 + 名字）
def scout_icon(col):
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.line([(2, 13), (8, 3), (14, 13)], fill=col)      # 山形
    d.line([(5, 13), (8, 8), (11, 13)], fill=col)
    d.line([(8, 1), (8, 3)], fill=col)
    d.point([(1, 14), (15, 14)], fill=col)
    d.line([(1, 15), (15, 15)], fill=col)
    return im


def node_card(name, en, icon16, corner=None, s=1, hover=False):
    im = Image.new("RGBA", (CW * s, CH * s), (0, 0, 0, 0))
    CANON.panel(im, s)
    d = ImageDraw.Draw(im)
    cx, cy = CW * s / 2, 150 * s
    # 卡背纹样：大星图（原作文化比较的同心圆 + 多角星 + 刻度注记），全卡最淡一层
    R = 108 * s
    for r, a in ((R, 46), (R * 0.78, 26), (R * 0.5, 20)):
        d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=rgba("INK", a), width=max(1, s))
    for k in range(8):
        a1 = math.pi / 4 * k - math.pi / 2
        a2 = math.pi / 4 * (k + 3) - math.pi / 2
        d.line([(cx + R * math.cos(a1), cy + R * math.sin(a1)), (cx + R * math.cos(a2), cy + R * math.sin(a2))], fill=rgba("INK", 24), width=max(1, s))
    for k in range(12):
        a = 2 * math.pi * k / 12
        d.line([(cx + R * math.cos(a), cy + R * math.sin(a)), (cx + (R + 6 * s) * math.cos(a), cy + (R + 6 * s) * math.sin(a))], fill=rgba("INK", 90), width=max(1, s))
    d.text((cx - R, cy - R + 4 * s), "60° 1/5 SCALE", font=F(LAT_B, 5 * s), fill=rgba("INK", 90))
    # 节点徽章：黑底双白线八边形
    oc = octagon(cx, cy, 52 * s)
    d.polygon(oc, fill=C["BADGE"])
    d.line(oc + [oc[0]], fill=C["INK"], width=max(2, 2 * s))
    oc2 = octagon(cx, cy, 46 * s)
    d.line(oc2 + [oc2[0]], fill=rgba("INK", 110), width=max(1, s))
    ic = icon16.resize((16 * 5 * s, 16 * 5 * s), Image.NEAREST)
    im.alpha_composite(ic, (int(cx - ic.width / 2), int(cy - ic.height / 2)))
    # 名字（游戏节点名用衬线体）+ 原作英文小签 + 符文行
    ctext(d, cx, 258 * s, name, F(SERIF, 26 * s), C["INK"])
    e = cond_en(en, 10, rgba("TEXT", 200), s, italic=False, track=4)
    im.alpha_composite(e, (int(cx - e.width / 2), int(298 * s)))
    CANON.runes(d, cx, 322 * s, s, 9, seed=len(name))
    if corner:   # 结局线角标：语义色不动（水月同位的红角）
        k = 34 * s
        d.polygon([(CW * s - 1 - k, 0), (CW * s - 13 * s, 0), (CW * s - 1, 12 * s), (CW * s - 1, k)], fill=hexc(corner))
    if hover:
        out = Image.new("RGBA", (im.width + 12 * s, im.height + 12 * s), (0, 0, 0, 0))
        od = ImageDraw.Draw(out)
        poly = chamfer(out.width, out.height, 15 * s)
        od.line(poly + [poly[0]], fill=rgba("INK", 235), width=max(2, 2 * s))
        out.alpha_composite(im, (6 * s, 6 * s))
        return out
    return im


# ---------------------------------------------------------------- HUD
def hud(im, shot, collapse=2, ult=41, sonar=True):
    d = ImageDraw.Draw(im)
    # 顶部：击杀 / 时间 + 区域名
    plate(im, (572, 4, 708, 78), k=8)
    for x, en, num in ((604, "KILLS", "50"), (676, "TIME", "00:55")):
        e = cond_en(en, 7, rgba("SUB", 255), 1, italic=False, track=2)
        im.alpha_composite(e, (int(x - e.width / 2), 9))
        ctext(d, x, 16, num, F(LAT_B, 22), C["INK"])
    d.line([(640, 12), (640, 44)], fill=rgba("INK", 70))
    ctext(d, 640, 46, "初霜湖泽", F(CJK_B, 11), C["TEXT"])
    runes(d, 640, 63, 9, None, seed=2)
    # 右上：源石锭 / 藏品 / 暂停 / 倍速
    plate(im, (1046, 6, 1272, 66), k=8)
    for x, en, num in ((1064, "INGOT", "0"), (1122, "RELICS", "0")):
        e = cond_en(en, 7, rgba("SUB", 255), 1, italic=False, track=2)
        im.alpha_composite(e, (x, 13))
        d.text((x, 24), num, font=F(LAT_B, 20), fill=C["INK"])
    for x, t in ((1182, "II"), (1226, "1×")):
        d.rectangle([x, 26, x + 38, 50], outline=rgba("INK", 150))
        ctext(d, x + 19, 29, t, F(LAT_B, 12), C["INK"])
    # 左下：声呐（A 类，只换线色；事件页不显示，同水月）
    if sonar:
        _sonar(im)
    _bottom(im, shot, collapse, ult)


def _sonar(im):
    d = ImageDraw.Draw(im)
    plate(im, (18, 534, 186, 708), k=10, a=200)
    cx, cy = 102, 621
    for r in (76, 50, 24):
        d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=rgba("INK", 60))
    d.line([(cx - 78, cy), (cx + 78, cy)], fill=rgba("INK", 30))
    d.line([(cx, cy - 78), (cx, cy + 78)], fill=rgba("INK", 30))
    d.rectangle([cx - 2, cy - 2, cx + 2, cy + 2], fill=C["INK"])
    for (x, y) in ((140, 600), (150, 640), (70, 660), (120, 580)):
        d.point([(x, y), (x + 1, y)], fill=C["RED"])
    e = cond_en("SONAR", 7, rgba("SUB", 255), 1, italic=False, track=2)
    im.alpha_composite(e, (26, 540))


def _bottom(im, shot, collapse, ult):
    d = ImageDraw.Draw(im)
    # 底部中：坍缩区（替灯火槽位）+ 生命
    plate(im, (300, 636, 590, 716), k=8)
    bx, by = 336, 676
    oc = octagon(bx, by, 24)
    d.polygon(oc, fill=C["BADGE"])
    d.line(oc + [oc[0]], fill=C["INK"], width=2)
    for r, a in ((18, 230), (14, 120)):          # 黑烟环示意（原作「抗干扰刻度下一圈黑烟环 = 坍缩等级」，这里白描）
        d.arc([bx - r, by - r, bx + r, by + r], 200, 520 - 40 * (r == 10), fill=rgba("INK", a), width=2)
    ctext(d, bx, by - 8, str(collapse), F(LAT_B, 12), C["INK"])
    d.text((372, 643), "坍缩", font=F(CJK_B, 11), fill=C["TEXT"])
    d.text((402, 643), f"等级 {collapse}  范式 ×1", font=F(CJK_B, 11), fill=C["SUB"])
    d.text((528, 640), "146", font=F(LAT_B, 18), fill=C["INK"])
    d.text((566, 648), "/146", font=F(LAT_B, 9), fill=C["SUB"])
    d.text((372, 666), "生命", font=F(CJK_B, 10), fill=C["SUB"])
    d.rectangle([402, 671, 582, 676], fill=rgba("INK", 40))
    d.rectangle([402, 671, 582, 676], fill=C["INK"])
    d.text((372, 686), "坍缩", font=F(CJK_B, 10), fill=C["SUB"])
    d.rectangle([402, 691, 582, 696], fill=rgba("INK", 30))
    for i in range(8):                            # 坍缩值分 8 格（原作坍缩等级 0–8）
        x = 402 + i * 22.5
        d.rectangle([x + 1, 691, x + 21, 696], fill=C["COLLAPSE"] if i < collapse else rgba("INK", 30))
    # 队长头像 + 等级 + 终结技
    if shot is not None:
        k = shot.width / 1280
        av = shot.crop((int(603 * k), int(626 * k), int(678 * k), int(701 * k))).convert("RGBA").resize((75, 75), Image.NEAREST)
        m = Image.new("L", (75, 75), 0)
        ImageDraw.Draw(m).ellipse([3, 3, 71, 71], fill=255)
        bg = Image.new("RGBA", (75, 75), (0, 0, 0, 0))
        bg.paste(av, (0, 0), m)
        im.alpha_composite(bg, (603, 626))
        sq = shot.crop((int(696 * k), int(652 * k), int(800 * k), int(710 * k))).convert("RGBA").resize((104, 58), Image.NEAREST)
        plate(im, (690, 646, 806, 716), k=6, a=200, line=0)
        im.alpha_composite(sq, (696, 652))
    d.ellipse([600, 623, 681, 704], outline=C["INK"], width=2)
    d.arc([594, 617, 687, 710], -90, -90 + 360 * ult / 100, fill=C["INK"], width=3)     # 终结技充能弧
    d.arc([594, 617, 687, 710], -90 + 360 * ult / 100, 270, fill=rgba("INK", 50), width=3)
    plate(im, (620, 609, 662, 625), k=3, a=240)
    ctext(d, 641, 610, "LV 20", F(LAT_B, 9), C["INK"])
    plate(im, (596, 702, 690, 719), k=3, a=230, line=0)
    d.rectangle([600, 704, 612, 716], outline=rgba("INK", 160))
    ctext(d, 606, 704, "Q", F(LAT_B, 8), C["INK"])
    d.text((618, 703), f"终结技 {ult}%", font=F(CJK_B, 10), fill=C["TEXT"])
    # 随行
    plate(im, (812, 660, 940, 712), k=6, a=200)
    oc = octagon(832, 686, 13)
    d.polygon(oc, fill=C["BADGE"])
    d.line(oc + [oc[0]], fill=C["INK"])
    d.text((852, 666), "随行", font=F(CJK_B, 13), fill=C["INK"])
    d.text((852, 688), "队友不受伤", font=F(CJK_B, 9), fill=C["SUB"])


def screen(shot, kind):
    """萨米 1280×720 整屏示意。kind: upgrade / node / event / hud。"""
    dim = 1.0 if kind == "hud" else 0.86
    im = bright_snow(W0, H0, 1, seed=11, dim=dim)
    if kind == "upgrade":
        heading(im, 640, 98, "LEVEL UP · CHOOSE ONE", "升级！ Lv.20", "选择一项强化")
        cards = [
            ({"en": "MOBILITY", "cat": "机动 · 基础", "idx": "1", "name": "轻盈", "desc": "队长移动速度 +10%", "lv": "等级 1 → 2",
              "aff": ("队长 · 斯卡蒂", "op"), "btn": "选择", "key": "1"}, growth_icon(3)),
            ({"en": "SQUAD", "cat": "协同", "idx": "2", "name": "协同 · 专 1/4", "desc": "全队干员技能强度 +10%", "lv": "技能强度 ×1.00 → ×1.10",
              "aff": ("全队", "all"), "btn": "选择", "key": "2"}, growth_icon(3)),
            ({"en": "NODE", "cat": "成长节点", "idx": "3", "name": "斯卡蒂 · 狂舞", "desc": "每次横扫变为两连斩：0.12 秒后反向回挥一刀", "lv": "",
              "aff": ("斯卡蒂", "op"), "btn": "选择", "key": "3"}, op_icon(shot, (598, 270, 682, 354), 80)),
        ]
        x = 197
        for i, (c, ic) in enumerate(cards):
            card = upgrade_card(c, ic, 1, hover=(i == 0))
            off = 6 if i == 0 else 0
            sh = Image.new("RGBA", card.size, (0, 0, 0, 0))
            sh.paste((0, 0, 0, 120), (0, 0, card.width, card.height), card.split()[3])
            im.alpha_composite(sh.filter(ImageFilter.GaussianBlur(6)), (x - off + 3, 190 - off + 6))
            im.alpha_composite(card, (x - off, 190 - off))
            x += 308
        plate(im, (540, 582, 740, 604), k=4, a=190, line=0)
        ctext(ImageDraw.Draw(im), 640, 585, "点击卡片，或按 1–3 选择", F(CJK_B, 12), C["TEXT"])
    elif kind == "node":
        heading(im, 640, 98, "NODE · CHOOSE ONE", "初霜湖泽 · 途中", "选一张翻开，翻开即生效")
        d = ImageDraw.Draw(im)
        d.line([(40, 380), (350, 380)], fill=rgba("BADGE", 150), width=1)
        d.line([(930, 380), (1240, 380)], fill=rgba("BADGE", 150), width=1)
        for x in (40, 1240):
            d.polygon([(x, 375), (x + 5, 380), (x, 385), (x - 5, 380)], fill=C["BADGE"])
        lossgain = px_icon("lossgain", (255, 255, 255, 255))
        for i, (nm, en, ic, cor) in enumerate((("失与得", "LOST AND FOUND", lossgain, None), ("先行一步", "SCOUT", scout_icon((255, 255, 255, 255)), "#ff3d8b"))):
            card = node_card(nm, en, ic, corner=cor, hover=(i == 0))
            off = 6 if i == 0 else 0
            x = 351 + i * 308 - off
            sh = Image.new("RGBA", card.size, (0, 0, 0, 0))
            sh.paste((0, 0, 0, 120), (0, 0, card.width, card.height), card.split()[3])
            im.alpha_composite(sh.filter(ImageFilter.GaussianBlur(6)), (x + 3, 190 - off + 6))
            im.alpha_composite(card, (x, 190 - off))
        plate(im, (540, 582, 740, 604), k=4, a=190, line=0)
        ctext(ImageDraw.Draw(im), 640, 585, "点击卡片翻开，或按 1–2", F(CJK_B, 12), C["TEXT"])
    elif kind == "event":
        event_page(im)
    hud(im, shot, sonar=(kind != "event"))
    return im


def event_page(im):
    d = ImageDraw.Draw(im)
    # 左：插画框（八边切角黑框 + 白双线；插画位萨米另出，这里用白描雪山占位）
    x0, y0, x1, y1 = 58, 112, 618, 612
    w, h = x1 - x0, y1 - y0
    L = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ld = ImageDraw.Draw(L)
    poly = chamfer(w, h, 18)
    ld.polygon(poly, fill=rgba("BG", 240))
    rng = np.random.default_rng(8)
    # 占位插画：白描群山 + 地平线 + 星点（原作萨米主视觉的雪山意象），只作版式示意
    for layer, (base_y, amp, a) in enumerate(((300, 120, 70), (340, 80, 110), (380, 50, 170))):
        pts = [(0, base_y)]
        x = 0
        while x < w:
            x += int(rng.integers(30, 70))
            pts.append((min(x, w), base_y - int(rng.integers(0, amp))))
        ld.line(pts, fill=rgba("INK", a), width=1)
    for _ in range(60):
        ld.point([(int(rng.integers(10, w - 10)), int(rng.integers(10, 240)))], fill=rgba("INK", int(rng.integers(60, 200))))
    ctext(ld, w / 2, 150, "萨米事件插画位", F(CJK_B, 14), rgba("SUB", 255))
    ctext(ld, w / 2, 172, "（版式同水月 560×500；插画另出单子）", F(CJK, 11), rgba("SUB", 200))
    ld.polygon(poly, outline=rgba("INK", 210))
    inner = chamfer(w - 12, h - 12, 14)
    ld.polygon([(x + 6, y + 6) for x, y in inner], outline=rgba("INK", 60))
    # 说明区（覆在插画下部，黑渐变托底）
    G = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    gd = ImageDraw.Draw(G)
    for yy in range(300, h - 1):
        gd.line([(1, yy), (w - 2, yy)], fill=(5, 7, 9, int(min(240, (yy - 300) * 4))))
    mk = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mk).polygon(poly, fill=255)
    G.putalpha(Image.fromarray(np.minimum(np.asarray(G.split()[3]), np.asarray(mk))))
    L.alpha_composite(G)
    e = cond_en("EVENT", 8, rgba("TEXT", 200), 1, italic=False, track=4)
    L.alpha_composite(e, (98, 366))
    ld.text((98 + e.width + 8, 362), "·  失与得", font=F(CJK_B, 12), fill=C["SUB"])
    oc = octagon(62, 400, 26)
    ld.polygon(oc, fill=C["BADGE"])
    ld.line(oc + [oc[0]], fill=C["INK"], width=2)
    L.alpha_composite(px_icon("lossgain", (255, 255, 255, 255)).resize((32, 32), Image.NEAREST), (46, 384))
    ld.text((98, 380), "雪原上的交换", font=F(CJK_B, 26), fill=C["INK"])
    ld.text((98, 424), "（样例文字）一位萨米猎人愿意用她的补给，", font=F(CJK_B, 13), fill=C["TEXT"])
    ld.text((98, 444), "换你身上的一件东西。", font=F(CJK_B, 13), fill=C["TEXT"])
    CANON.runes(ld, 200, 474, 1, 14, seed=6)
    im.alpha_composite(L, (x0, y0))
    # 右：选项列
    e = cond_en("EVENT · CHOOSE ONE", 10, rgba("TEXT", 190), 1, italic=False, track=5)
    plate(im, (650, 122, 1244, 190), k=8, a=200, line=0)
    im.alpha_composite(e, (660, 131))
    d.text((660, 152), "选择一项", font=F(CJK_B, 20), fill=C["INK"])
    opts = [("付出代价", "生命上限 -10", "RED", "失去 10 点生命上限，得到一件藏品", True),
            ("讨价还价", "源石锭 -8", "GOLD", "用 8 源石锭换取她的补给", False),
            ("离开", None, None, "什么都不做", False)]
    y = 198
    for i, (t, chip, ck, desc, hov) in enumerate(opts):
        bx0, bx1, bh = 654, 1242, 96
        Lb = Image.new("RGBA", (bx1 - bx0, bh), (0, 0, 0, 0))
        bd = ImageDraw.Draw(Lb)
        poly = [(0, 0), (bx1 - bx0 - 14, 0), (bx1 - bx0 - 1, 14), (bx1 - bx0 - 1, bh - 1), (14, bh - 1), (0, bh - 15)]
        bd.polygon(poly, fill=rgba("BG", 232))
        bd.polygon(poly, outline=rgba("INK", 235 if hov else 70))
        if hov:
            bd.rectangle([0, 0, 3, bh - 16], fill=C["INK"])
        oc = octagon(52, bh / 2, 30)
        bd.polygon(oc, fill=C["BADGE"])
        bd.line(oc + [oc[0]], fill=rgba("INK", 220), width=2)
        ic = (px_icon("lossgain", (255, 255, 255, 255)) if i < 2 else scout_icon((255, 255, 255, 255))).resize((32, 32), Image.NEAREST)
        Lb.alpha_composite(ic, (36, int(bh / 2 - 16)))
        bd.text((104, 14), t, font=F(CJK_B, 20), fill=C["INK"])
        if chip:
            cw_ = tw(bd, chip, F(CJK_B, 11)) + 14
            x = 104 + tw(bd, t, F(CJK_B, 20)) + 14
            bd.rectangle([x, 19, x + cw_, 37], fill=C["BADGE"], outline=C[ck])
            bd.text((x + 7, 20), chip, font=F(CJK_B, 11), fill=C[ck])
        bd.text((104, 50), desc, font=F(CJK_B, 13), fill=C["TEXT"])
        bd.text((bx1 - bx0 - 40, bh / 2 - 14), str(i + 1), font=F(LAT_B, 20), fill=rgba("INK", 160))
        im.alpha_composite(Lb, (bx0, y))
        y += bh + 12
    plate(im, (654, y + 2, 860, y + 26), k=4, a=190, line=0)
    d.text((662, y + 5), "点击选项，或按 1–3", font=F(CJK_B, 12), fill=C["TEXT"])


# ---------------------------------------------------------------- 定稿页
SPEC = {
    "upgrade": ("定稿 1　升级三选一（C1 / C2 / C3 共用）", "shot_choice_2.png",
                ["卡：272×382 不变；八边切角 12、外框白 0.78、内框白 0.20（内缩 4）、上下线端白菱形",
                 "底：#050709 → #141b21 竖向渐变，alpha 0.94",
                 "标签条：#e1e6e6 底 + 黑英文；分类字白；序号 #e1e6e6 0.63",
                 "图标底：星图（白 0.27 / 0.12）+ 刻度注记 + 黑八边徽章（白 2px + 白 0.47 内线）",
                 "名字白 20；说明 #e1e6e6 14；等级 #8e979c 11",
                 "「影响」：黑底 + 白 0.24 边 + 语义色条（干员色 / 全队白）",
                 "按钮：两端尖角条；常态 #e1e6e6 底黑字，悬停纯白 + 双折线箭头，不可用黑底白 0.27 边",
                 "选中：卡外扩 6 像素白 2px 切角框（替水月的青色描边）"]),
    "node": ("定稿 2　节点翻卡（C4）", "shot_choice_3.png",
             ["卡背：同升级卡底 + 全卡大星图（白 0.18 / 0.10 / 0.08 + 12 刻度 + 注记）",
              "节点徽章：黑八边 r52，白 2px + 白 0.43 内线；节点图标白描像素 ×5",
              "名字：衬线体 26 白（同水月节点名字体）；下面原作英文小签 + 符文行",
              "结局线角标：右上三角，语义色不变（水月同位红角）",
              "两侧引导线 + 端点菱形改黑（亮雪原上读得清），替水月青色虚线",
              "节点英文小签用原作：LOST AND FOUND / SCOUT / BOSKY PASSAGE …"]),
    "event": ("定稿 3　事件页（C5）", "shot_choice_4.png",
              ["版式同水月 C 版：左插画框 560×500 + 右选项列，坐标不动",
               "插画框：撕纸边 → 八边切角黑框白双线；说明区黑渐变托底",
               "节点小签「EVENT · 失与得」+ 黑八边节点徽章 + 标题白 26 + 正文 #e1e6e6 13 + 符文行",
               "选项条：#050709 0.91 底，右上 / 左下切角；常态白 0.27 边，悬停白边 + 左侧 4px 白条",
               "选项图标：黑八边徽章（替水月圆环）；序号白 0.63",
               "后果小签：黑底 + 语义色边和字（危险洋红 / 源石锭金 …），色值不变",
               "插画与文字为占位样例，萨米事件插画另出单子"]),
    "hud": ("定稿 4　战斗 HUD 主色（B1–B4 + C8）", "shot_choice_2.png",
            ["主色：水月青 → 白 / #e1e6e6；所有 HUD 件压在 #050709 0.86 切角托底板上（亮雪原上不托底就看不见）",
             "顶部：KILLS / TIME 白数字 + 区域名（原作区域名，如「初霜湖泽」）+ 符文行",
             "坍缩区（替灯火槽位）：黑八边徽章 + 白描烟环 + 等级数字；坍缩条 8 格，满格用原作范式紫 #6f45c3",
             "生命条白；生命数字白 22",
             "队长头像：白 2px 圈 + 终结技白弧（未充能白 0.20），LV 牌黑底白字（替灯火引线）",
             "队友 / 随行 / 右上资源 / 暂停倍速：同一托底板 + 白线",
             "语义色不变：队长紫、危险洋红、源石锭金、核心金"]),
}


def sheet(kind, shot_dir):
    title, shot_name, notes = SPEC[kind]
    shot = None
    if shot_dir and os.path.exists(os.path.join(shot_dir, shot_name)):
        shot = Image.open(os.path.join(shot_dir, shot_name)).convert("RGBA")
    shot2 = Image.open(os.path.join(shot_dir, "shot_choice_2.png")).convert("RGBA") if shot_dir else None
    sc = screen(shot2, kind)
    W = W0 + 60 + 560
    extra = 0
    if kind == "hud":
        extra = 300
    H = 90 + H0 + 40 + extra
    im = Image.new("RGBA", (W, H), hexc("#0c0f13"))
    d = ImageDraw.Draw(im)
    label(d, 30, 18, title, 28)
    label(d, 30, 56, "萨米 · 方向 2「贴原作」定稿稿（docs/397 §7）· 程序画的示意，不是游戏截图 · 1280×720 整屏 1 倍 · 亮雪原地图为占位", 15, (150, 160, 172), False)
    im.alpha_composite(sc, (30, 90))
    xr = 30 + W0 + 30
    label(d, xr, 90, "水月（现行，实机截图）", 18, (200, 190, 255))
    if shot is not None:
        th = shot.resize((540, int(540 * shot.height / shot.width)), Image.LANCZOS)
        im.alpha_composite(th, (xr, 120))
        yy = 120 + th.height + 20
    else:
        yy = 140
    label(d, xr, yy, "规格要点", 18, (232, 200, 150))
    yy += 32
    for n in notes:
        for part in wrap(d, "· " + n, F(CJK_B, 14), 540):
            label(d, xr, yy, part, 14, (205, 212, 220), False)
            yy += 22
        yy += 6
    yy += 10
    label(d, xr, yy, "色板令牌（§7.1）", 18, (232, 200, 150))
    yy += 30
    used = {"upgrade": ["INK", "TEXT", "SUB", "BG", "BG2", "BADGE", "VIOLET"],
            "node": ["INK", "TEXT", "BG", "BG2", "BADGE", "RED"],
            "event": ["INK", "TEXT", "SUB", "BG", "BADGE", "RED", "GOLD"],
            "hud": ["INK", "TEXT", "SUB", "PLATE", "BADGE", "COLLAPSE"]}[kind]
    for j, k in enumerate(used):
        x = xr + (j % 4) * 135
        y = yy + (j // 4) * 64
        d.rectangle([x, y, x + 40, y + 40], fill=C[k], outline=hexc("#5a6470"))
        label(d, x + 48, y + 2, k, 12, (220, 226, 232))
        label(d, x + 48, y + 20, P[k], 12, (160, 168, 178), False)
    if kind == "hud":
        y0 = 90 + H0 + 20
        label(d, 30, y0, "同一套 HUD 放在暗化背景（选卡压暗 / 夜间区域）上：托底板保证两种地图底都读得清", 16, (150, 160, 172), False)
        dark = base.snow_field(W0, H0, 1, seed=4)
        hud(dark, shot2)
        crop = dark.crop((0, 520, W0, H0)).resize((int(W0 * 1.25), int(200 * 1.25)), Image.NEAREST)
        crop = crop.crop((0, 0, W - 60, crop.height))
        im.alpha_composite(crop, (30, y0 + 30))
    p = os.path.join(OUT, f"397f_{kind}.png")
    im.convert("RGB").save(p, optimize=True)
    return p


def main():
    os.makedirs(OUT, exist_ok=True)
    for k in ("upgrade", "node", "event", "hud"):
        print(sheet(k, SHOTS))


if __name__ == "__main__":
    main()
