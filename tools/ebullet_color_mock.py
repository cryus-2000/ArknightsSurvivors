#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""敌弹统一色候选对照（docs/432，12-03 用户：敌方子弹统一改色，我方干员特效不动）。
底图 = 图鉴演示真实截图（main 553adc4ac，--seed=13，凯尔希 / 艾雅法拉 / 浊心斯卡蒂 / 艾丽妮放招的一帧，萨米雪地 + 水月地面），
裁中心 640×360 放大 2 倍（= 游戏 1080p 密度，1 美术格 = 2.52 屏幕像素），四人拼 2×2；
敌弹用 tools/danmaku_v2.py 的同一套画法（5 阶色带 + 暗边 + 柔光 + 白芯）按候选色画三档：小圆弹 4.5 / 米粒 6 / 尖刃 9 美术格；
另画一圈现行敌方预警（洋红 340°，白偏亮线 + 深色边）作参照。
  python tools/ebullet_color_mock.py <截图根目录 build/red_ops> <输出目录>
"""
import colorsys, math, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import danmaku_v2 as D

SRC, OUT = sys.argv[1], sys.argv[2]
os.makedirs(OUT, exist_ok=True)
F = ImageFont.truetype("C:/Windows/Fonts/msyh.ttc", 30)
FS = ImageFont.truetype("C:/Windows/Fonts/msyh.ttc", 22)

# 候选：主色（色带由 ramp_from 推：白 → 淡 → 亮 → 主 → 深 + 暗边）
CAND = {
    "A": ("毒绿 100°", (118, 236, 40)),
    "B": ("电紫 265°", (146, 84, 255)),
    "C": ("冷洋红 305°", (236, 64, 226)),
    "now": ("现状参照：游荡者暗红", (196, 36, 44)),
    # 12-03 用户「水月那个用原本怪物的颜色呢，蓝色」：水月敌弹统一成原本的海嗣蓝（11-08 改红前的杂兵弹色 optical_col_ebullet h 0.54 / s 0.8）
    "D1": ("水月蓝·原样 194°", tuple(int(c * 255) for c in colorsys.hsv_to_rgb(0.54, 0.8, 1.0))),
    "D2": ("水月蓝·调深 205°", tuple(int(c * 255) for c in colorsys.hsv_to_rgb(0.57, 0.95, 0.82))),
    "D3": ("水月蓝·原样 + 大白芯", tuple(int(c * 255) for c in colorsys.hsv_to_rgb(0.54, 0.8, 1.0)), "core"),
}
OPS = [("kaltsit", "凯尔希", {"deep_sea": 44, "sami": 33}), ("eyjafjalla", "艾雅法拉", {"deep_sea": 73, "sami": 4}),
       ("skalter", "浊心斯卡蒂", {"deep_sea": 69, "sami": 54}), ("irene", "艾丽妮", {"deep_sea": 30, "sami": 31})]
# 12-03 更正：只改普通怪（含精英）的弹，Boss 弹幕不动 → 水月蓝 D 档的第三格换成「能天使 + 普通怪群」，不再用浊心漩涡
OPS_NORMAL = OPS[:2] + [("exusiai", "能天使", {"deep_sea": 66, "sami": 66})] + OPS[3:]
TH = {"deep_sea": "水月地面", "sami": "萨米雪地"}
CX, CY, CW, CH = 120, 70, 640, 360
SCALE = 2.52


def quad(op, th, fr):
    im = Image.open(os.path.join(SRC, op, "before_%s" % th, "f_%04d.png" % fr)).convert("RGB")
    return im.crop((CX, CY, CX + CW, CY + CH)).resize((CW * 2, CH * 2), Image.NEAREST)


def bullets(w, h, seed):
    """一组三档弹：小圆弹环、米粒一串、尖刃三把（从右往左压过来，和我方特效交叠）"""
    rng = np.random.default_rng(seed)
    out = []
    cx, cy = w * 0.62, h * 0.42
    for i in range(14):   # 小圆弹：环
        a = i * math.tau / 14 + 0.2
        out.append(("orb", 4.5, cx + math.cos(a) * 150, cy + math.sin(a) * 108, math.cos(a), math.sin(a)))
    for i in range(7):    # 米粒：斜线一串
        out.append(("drop", 6, w * 0.92 - i * 95, h * 0.80 - i * 30 + rng.uniform(-6, 6), -1.0, -0.32))
    for i in range(3):    # 尖刃：三把
        out.append(("knife", 9, w * 0.30 + i * 130, h * 0.16 + i * 40, -0.6, 0.8))
    return out


def ramp_for(main, core=False):
    r = D.ramp_from(main)
    if core:   # 加亮芯：亮白区往外扩一档（淡 → 白、亮 → 原淡），白芯层覆盖面积约大一圈
        r = dict(r, pale=r["white"], light=r["pale"])
    return r


def draw_warn(cv, cx, cy, r):
    """现行敌方预警参照：深色边 + 洋红（往白偏）亮线（docs/430 §1）"""
    im = Image.fromarray(cv)
    d = ImageDraw.Draw(im)
    h = 340 / 360.0
    br = tuple(int(c * 255) for c in colorsys.hsv_to_rgb(h, 0.85, 1.0))
    br = tuple(int(c + (255 - c) * 0.55) for c in br)
    box = (cx - r, cy - r * 0.72, cx + r, cy + r * 0.72)
    d.ellipse(box, outline=(10, 6, 14), width=8)
    d.ellipse(box, outline=br, width=3)
    return np.array(im)


def compose(key, th):
    name, main = CAND[key][:2]
    D.STYLE["_c"] = {"ramp": ramp_for(main, len(CAND[key]) > 2), "shape": "orb", "small": "orb", "name": name, "shape_name": ""}
    D._cache.clear()
    tiles = []
    for k, (op, on, frs) in enumerate(OPS_NORMAL if key.startswith("D") else OPS):
        q = quad(op, th, frs[th])
        cv = np.array(q.convert("RGBA"))
        if k == 1:
            cv = draw_warn(cv, int(CW * 2 * 0.25), int(CH * 2 * 0.72), 120)
        items = bullets(cv.shape[1], cv.shape[0], k)
        for lay in ("glow", "body", "core"):
            for sh, R, x, y, vx, vy in items:
                D.draw(cv, "_c", sh, R, x, y, vx, vy, SCALE, layer=lay)
        t = Image.fromarray(cv, "RGBA").convert("RGB")
        dd = ImageDraw.Draw(t)
        dd.rectangle((10, CH * 2 - 50, 10 + 26 * len(on) + 120, CH * 2 - 10), fill=(0, 0, 0))
        dd.text((20, CH * 2 - 48), "我方 " + on, fill=(255, 255, 255), font=F)
        tiles.append(t)
    W, H = CW * 2, CH * 2
    two = key.startswith("D")   # 标题长，色样换到第二行
    head = 108 if two else 64
    sheet = Image.new("RGB", (W * 2 + 8, H * 2 + 8 + head), (14, 14, 18))
    for i, t in enumerate(tiles):
        sheet.paste(t, ((i % 2) * (W + 8), head + (i // 2) * (H + 8)))
    d = ImageDraw.Draw(sheet)
    r = D.STYLE["_c"]["ramp"]
    title = "方案 %s · %s · %s" % (key, name, TH[th]) if key != "now" else "%s · %s" % (name, TH[th])
    if key.startswith("D"):
        title += " · 仅普通怪弹（Boss 弹幕不改）"
    d.text((16, 12), title, fill=(255, 255, 255), font=F)
    x, y0 = (16, 58) if two else (900, 14)
    for lab, t in (("芯", "white"), ("淡", "pale"), ("亮", "light"), ("主", "main"), ("深", "deep"), ("暗描边", "edge")):
        c = r[t]
        d.rectangle((x, y0, x + 36, y0 + 36), fill=tuple(c), outline=(90, 90, 90))
        s = "%s #%02x%02x%02x" % (lab, *c)
        d.text((x + 44, y0 + 4), s, fill=(220, 220, 220), font=FS)
        x += 70 + 12 * len(s)
    d.text((W * 2 - 520, y0), "第二格附现行敌方预警圈（洋红 340°）", fill=(200, 200, 200), font=FS)
    sheet = sheet.resize((sheet.width * 3 // 4, sheet.height * 3 // 4), Image.LANCZOS)
    fn = os.path.join(OUT, "cand_%s_%s.jpg" % (key, "ds" if th == "deep_sea" else "sami"))
    sheet.save(fn, quality=88)
    return fn, r


if __name__ == "__main__":
    keys = sys.argv[3].split(",") if len(sys.argv) > 3 else list(CAND)
    ths = sys.argv[4].split(",") if len(sys.argv) > 4 else ["deep_sea", "sami"]
    for key in keys:
        for th in ths:
            fn, r = compose(key, th)
            print(fn, {t: "#%02x%02x%02x" % tuple(r[t]) for t in ("white", "main", "edge")})
