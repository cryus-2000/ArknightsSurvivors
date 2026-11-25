"""萨米密文板宣告界面 · 方向 A 提设计感（docs/397 §8.5，11-25）：同一版式两档装饰 L1「精修」/ L2「繁饰」。

在 sami_totem_mock.py 方向 A 的版式上加：冷色金属 / 霜面板材（拉丝 + 颗粒 + 切角 + 高光 / 阴影）、族色斜纹带、
菱形凹槽托板图标、原作风符文装饰带（装饰笔画，不是可读文字）、萨米三角纹底纹、选中态借宣告演出的多重菱形 + 两侧箭头、
底栏「拼合槽」（布局上 / 本因下两枚菱形顶点相接，同宣告演出）。L2 再加冰裂、双层框、刻度、选中时小号宣告框与诗句预览。
只出静态样张，不改游戏代码；颜色不碰保留的 194° 冰蓝 / 175° 倒计时青。

用法：python tools/probes/sami_totem_mock2.py <出图目录> <参照图目录 sami_ui_ref> <游戏截图作底>
"""
import math
import os
import random
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

sys.path.insert(0, os.path.dirname(__file__))
import sami_totem_mock as M  # noqa: E402

S = M.S
W, H = M.W, M.H
P, F, hexc, diamond, text, tw = M.P, M.F, M.hexc, M.diamond, M.text, M.tw
CJK, CJK_B = M.CJK, M.CJK_B
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
LAT_B = os.path.join(ROOT, "game", "fonts", "montserrat_bold.ttf")
LAT_S = os.path.join(ROOT, "game", "fonts", "montserrat_semibold.ttf")
INK, SUB, WHITE = M.INK, M.SUB, M.WHITE
FAM = M.FAM
SYN = M.SYN
RUNE_FONT = "E:/ArknightsSurvivors/build/sami_script_ref/fonts/official/FarNorthRunes-Heavy.4369c7.ttf"  # 鹰角官方萨米文字字体（官网 CDN，样张参照用，进包待用户定）
# 原作宣告界面分组头右侧的萨米文字（字形比对低清截图得出：布局旁 KVAMA、本因旁 AESTAR，docs/397 §8.6；词义未查证）
HEAD_RUNE = {"布局": "KVAMA", "本因": "AESTAR"}
ALIGN = False   # True = 对齐事件面板语言（撕边墨条分组头 + 行左端撕边 + 原作式「✓开始宣告」无底板按钮），出 totem_A_L1v2
STEEL_T = np.array([30, 38, 44])
STEEL_B = np.array([10, 14, 17])


def lat(px, bold=True):
    return F(LAT_B if bold else LAT_S, px)


# ---------- 材质 ----------

def plate_layer(w, h, fam=None, state="normal", L=1, seed=0, band=84, chamfer=12):
    """一块板（像素 = 超采样后尺寸）：钢色渐变 + 拉丝 + 颗粒 + 族色斜纹带 + 切角 + 高光 / 阴影"""
    W2, H2 = P(w), P(h)
    rng = np.random.default_rng(seed)
    t = np.linspace(0, 1, H2)[:, None, None]
    img = (STEEL_T * (1 - t) + STEEL_B * t).repeat(W2, axis=1).astype(np.float32)
    # 拉丝：横向条纹
    streak = rng.normal(0, 1, (H2, 1, 1)).astype(np.float32)
    streak = np.repeat(streak, W2, axis=1)
    img += streak * (2.2 if L == 1 else 3.2)
    img += rng.normal(0, 1, (H2, W2, 1)).astype(np.float32) * 3.0
    if fam:
        fc = np.array(hexc(FAM[fam])[:3], np.float32)
        x = np.arange(W2)[None, :, None] / float(P(band + 120))
        k = np.clip(1.0 - np.clip((x * P(band + 120) - P(band)) / P(120), 0, 1), 0, 1)
        k = k * (0.92 if state != "off" else 0.5)
        # 斜纹：族色带里暗条纹（原作板面的做旧拓印感）
        yy, xx = np.mgrid[0:H2, 0:W2]
        hatch = (((xx + yy) // P(5)) % 2 == 0)[:, :, None].astype(np.float32)
        fcol = fc[None, None, :] * (0.78 + 0.22 * hatch)
        img = img * (1 - k) + fcol * k
    if state == "sel":
        img = img * 1.18 + 10
    img = np.clip(img, 0, 255)
    if state == "off":
        g = img.mean(axis=2, keepdims=True)
        img = img * 0.25 + g * 0.75
    a = np.full((H2, W2, 1), 238 if state != "off" else 120, np.float32)
    arr = np.concatenate([img, a], axis=2).astype(np.uint8)
    lay = Image.fromarray(arr, "RGBA")
    d = ImageDraw.Draw(lay)
    # 高光 / 阴影线
    d.line([(0, 0), (W2, 0)], fill=(255, 255, 255, 70), width=P(1))
    d.line([(0, H2 - 1), (W2, H2 - 1)], fill=(0, 0, 0, 200), width=P(1))
    if state == "sel" and fam:
        fc = hexc(FAM[fam])
        for i in range(P(10)):
            d.line([(0, H2 - 1 - i), (W2, H2 - 1 - i)], fill=(min(255, fc[0] + 60), fc[1] + 20, fc[2] + 20, int(90 * (1 - i / P(10)))), width=1)
    if state == "off":
        for k2 in range(-H2, W2, P(7)):
            d.line([(k2, H2), (k2 + H2, 0)], fill=(0, 0, 0, 70), width=P(1))
    # 切角：右上大切、左下小切
    mask = Image.new("L", (W2, H2), 255)
    md = ImageDraw.Draw(mask)
    md.polygon([(W2 - P(chamfer), 0), (W2, 0), (W2, P(chamfer))], fill=0)
    md.polygon([(0, H2 - P(chamfer / 2)), (0, H2), (P(chamfer / 2), H2)], fill=0)
    lay.putalpha(Image.fromarray(np.minimum(np.array(lay.split()[3]), np.array(mask))))
    return lay


def chamfer_outline(d, x, y, w, h, col, width=1.5, chamfer=12, off=0):
    c = chamfer
    pts = [(x - off, y - off), (x + w - c, y - off), (x + w + off, y + c), (x + w + off, y + h + off), (x + c / 2, y + h + off), (x - off, y + h - c / 2)]
    d.line([(P(px), P(py)) for px, py in pts + [pts[0]]], fill=col, width=P(width), joint="curve")


def ice_cracks(d, x, y, w, h, seed, n=3, a=90):
    r = random.Random(seed)
    for _ in range(n):
        px, py = x + r.uniform(0, w), y + r.choice([0, h])
        ang = r.uniform(0.6, 2.5) * (1 if py == y else -1)
        for _seg in range(r.randint(3, 6)):
            L = r.uniform(5, 14)
            nx, ny = px + L * math.cos(ang), py + L * math.sin(ang)
            nx = min(max(nx, x), x + w)
            ny = min(max(ny, y), y + h)
            d.line([(P(px), P(py)), (P(nx), P(ny))], fill=(235, 242, 245, a), width=P(1))
            if r.random() < 0.35:
                b = ang + r.choice([-1, 1]) * r.uniform(0.5, 1.0)
                d.line([(P(px), P(py)), (P(px + 6 * math.cos(b)), P(py + 6 * math.sin(b)))], fill=(235, 242, 245, int(a * .6)), width=P(1))
            px, py, ang = nx, ny, ang + r.uniform(-0.5, 0.5)


# ---------- 符文装饰带（原作 UI 标题旁的萨米文字，这里只画装饰笔画，不造可读字） ----------

def rune(d, x, y, h, seed, col, width=1.2):
    r = random.Random(seed)
    w = h * 0.55
    d.line([(P(x), P(y)), (P(x), P(y + h))], fill=col, width=P(width))
    for _ in range(r.randint(1, 3)):
        y0 = y + r.choice([0, h * .25, h * .5])
        y1 = y0 + r.choice([h * .25, h * .5])
        side = r.choice([1, -1]) if r.random() < .3 else 1
        d.line([(P(x), P(y0)), (P(x + w * side), P(y1))], fill=col, width=P(width))
    if r.random() < .3:
        d.line([(P(x + w), P(y)), (P(x + w), P(y + h))], fill=col, width=P(width))
    return w + h * .35


def rune_strip(d, x, y, h, n, seed, col, width=1.2):
    for i in range(n):
        x += rune(d, x, y, h, seed * 97 + i, col, width)
    return x


def tri_motif(d, cx, cy, r, col, width=1.5):
    """萨米 UI 的几何三角纹（原作主界面编队 / 干员入口的嵌套三角）"""
    for k, rr in enumerate([r, r * .72, r * .44]):
        pts = [(cx, cy - rr), (cx + rr * .87, cy + rr * .5), (cx - rr * .87, cy + rr * .5)]
        d.polygon([(P(a), P(b)) for a, b in pts], outline=col, width=P(width))


# ---------- 组件 ----------

def socket(img, d, cx, cy, r, ref, sel, L, fam):
    """菱形凹槽托板图标；选中借宣告演出：多重菱形 + 两侧小箭头（L2 加小号交叉线束）"""
    d.polygon(diamond(cx, cy, r + 3), fill=(4, 6, 8, 235))
    d.line([diamond(cx, cy, r + 3)[i] for i in (3, 0, 1)], fill=(0, 0, 0, 255), width=P(1.5))      # 上缘阴影
    d.line([diamond(cx, cy, r + 3)[i] for i in (1, 2, 3)], fill=(255, 255, 255, 60), width=P(1))   # 下缘高光
    img.alpha_composite(M.icon(ref, r * 1.8), (P(cx - r * .9), P(cy - r * .9)))
    if sel:
        for rr, a in [(r + 8, 230), (r + 13, 110)] + ([(r + 18, 60)] if L >= 2 else []):
            d.polygon(diamond(cx, cy, rr), outline=(255, 255, 255, a), width=P(1.5 if a > 200 else 1))
        for sx in (-1, 1):
            ax = cx + sx * (r + 20)
            d.polygon([(P(ax + sx * 6), P(cy)), (P(ax), P(cy - 4)), (P(ax), P(cy + 4))], fill=WHITE)
        if L >= 2:
            for k in (-2, 0, 2):
                o = k * 2.5
                d.line([(P(cx - r - 22 + o), P(cy - r - 22)), (P(cx - r - 8 + o), P(cy - r - 8))], fill=(220, 225, 228, 120), width=P(1))
                d.line([(P(cx + r + 22 + o), P(cy - r - 22)), (P(cx + r + 8 + o), P(cy - r - 8))], fill=(220, 225, 228, 120), width=P(1))
                d.line([(P(cx - r - 22 + o), P(cy + r + 22)), (P(cx - r - 8 + o), P(cy + r + 8))], fill=(220, 225, 228, 120), width=P(1))
                d.line([(P(cx + r + 22 + o), P(cy + r + 22)), (P(cx + r + 8 + o), P(cy + r + 8))], fill=(220, 225, 228, 120), width=P(1))


def row(img, x, y, w, idx, b, kind_en, state, L, seed):
    h = 64
    lay = plate_layer(w, h, b["col"], state, L, seed)
    if ALIGN:
        import sami_event_mock as EV
        a = np.array(lay.split()[3]).astype(np.float32)
        H2 = a.shape[0]
        edge = (P(10) + EV.fbm1d(H2, seed, 5, P(7))).astype(int)
        for yy_ in range(H2):
            e = max(0, edge[yy_])
            a[yy_, :e] = 0
            a[yy_, e:e + P(6)] *= np.linspace(0.4, 1, P(6))[:max(0, min(P(6), a.shape[1] - e))]
        lay.putalpha(Image.fromarray(a.astype(np.uint8)))
    img.alpha_composite(lay, (P(x), P(y)))
    d = ImageDraw.Draw(img, "RGBA")
    off = state == "off"
    sel = state == "sel"
    if sel:
        chamfer_outline(d, x, y, w, h, (255, 255, 255, 235), 1.5)
        if L >= 2:
            chamfer_outline(d, x, y, w, h, (255, 255, 255, 70), 1, off=4)
    if L >= 2 and not off:
        faint(img, lambda dd: ice_cracks(dd, x + w - 120, y, 120, h, seed, n=2, a=255), 0.22 if not sel else 0.35)
    socket(img, d, x + 40, y + h / 2, 22, b["ref"], sel, L, b["col"])
    tx = x + 98
    ink = INK if not off else (150, 156, 160, 255)
    # 编号 + 英文小标（参考站式的编号排印）
    text(d, (tx, y + 7), "%02d" % idx, lat(10), (255, 255, 255, 150 if not off else 70))
    text(d, (tx + 20, y + 8), kind_en, lat(8, False), (200, 206, 210, 140 if not off else 60))
    text(d, (tx, y + 21), b["name"], F(CJK_B, 16), ink)
    nx = tx + tw(d, b["name"], F(CJK_B, 16)) + 8
    if b.get("n", 1) > 1:
        d.polygon(diamond(nx + 9, y + 32, 9), fill=(5, 7, 9, 240), outline=INK, width=P(1))
        text(d, (nx + 9, y + 26), str(b["n"]), lat(9), INK, "ma")
    ex = x + 210
    yy = y + 14 if len(b["lines"]) > 1 else y + 24
    for ln in b["lines"]:
        col = ink
        if ln.startswith("【协语】"):
            col = SYN if not off else (120, 90, 90, 255)
        text(d, (ex, yy), ln, F(CJK, 12), col)
        yy += 19
    if off:
        text(d, (x + w - 14, y + h - 18), "无可配布局", F(CJK, 10), (150, 156, 160, 200), "ra")
    if sel:
        text(d, (x + w - 16, y + 8), "已选", F(CJK_B, 11), INK, "ra")
    return h


def group_head(img, d, x, y, w, cn, sub, en, top_filled, L, seed):
    if ALIGN:
        import sami_event_mock as EV
        img.alpha_composite(EV.torn_strip(w * 0.62, 32, 70 + seed, 1), (P(x - 22), P(y)))
    M.half_diamond(d, x + 12, y + 16, 9, top_filled)
    text(d, (x + 30, y + 2), cn, F(CJK_B, 19), INK)
    cx = x + 30 + tw(d, cn, F(CJK_B, 19)) + 10
    text(d, (cx, y + 4), sub, F(CJK, 11), SUB)
    text(d, (cx, y + 19), en, lat(8, False), (200, 206, 210, 150))
    rs = HEAD_RUNE.get(cn, "")
    if rs:
        d.text((P(x + 196), P(y + 6)), rs, font=ImageFont.truetype(RUNE_FONT, P(17)), fill=(225, 230, 232, 190))
    # 细线 + 刻度
    d.line([(P(x), P(y + 34)), (P(x + w), P(y + 34))], fill=(255, 255, 255, 80), width=P(1))
    d.line([(P(x), P(y + 34)), (P(x + 60), P(y + 34))], fill=(255, 255, 255, 230), width=P(2))
    if L >= 2:
        for i in range(0, int(w), 8):
            d.line([(P(x + i), P(y + 34)), (P(x + i), P(y + 37 if i % 40 else y + 40))], fill=(255, 255, 255, 70), width=P(1))


def top_bar(img, d, L):
    bar = plate_layer(W, 44, None, "normal", L, 99, chamfer=0)
    bar.putalpha(Image.fromarray((np.array(bar.split()[3]) * 0.85).astype(np.uint8)))
    img.alpha_composite(bar, (0, 0))
    d.polygon([(P(14), P(22)), (P(24), P(12)), (P(24), P(32))], fill=INK)
    text(d, (38, 8), "密文宣告", F(CJK_B, 18), INK)
    text(d, (122, 12), "TOTEM", lat(10), (255, 255, 255, 200))
    text(d, (122, 25), "DECLARATION", lat(7, False), SUB)
    # 原作宣告页顶栏有没有萨米文字、写什么：未查到 → 不放
    # 坍缩值：7 格紫菱，宣告后熄 1 格
    x = W - 330
    text(d, (x, 8), "坍缩值", F(CJK_B, 13), INK)
    text(d, (x, 26), "COLLAPSE", lat(7, False), SUB)
    for i in range(10):
        cx = x + 70 + i * 17
        if i < 6:
            d.polygon(diamond(cx, 22, 7), fill=hexc("#6f45c3"))
        elif i == 6:
            d.polygon(diamond(cx, 22, 7), outline=hexc("#6f45c3"), width=P(1.5))
            d.line([(P(cx - 5), P(22)), (P(cx + 5), P(22))], fill=hexc("#b9a2ec"), width=P(1))
        else:
            d.polygon(diamond(cx, 22, 7), outline=(255, 255, 255, 50), width=P(1))
    text(d, (x + 250, 10), "7 → 6", F(CJK_B, 14), INK)


def faint(img, draw_fn, k):
    """先在透明层上用不透明色画，再整体乘透明度合成（PIL 粗线描边在 RGBA 混合下会叠亮成虚线）"""
    lay = Image.new("RGBA", img.size, (0, 0, 0, 0))
    draw_fn(ImageDraw.Draw(lay))
    a = (np.array(lay.split()[3]).astype(np.float32) * k).astype(np.uint8)
    lay.putalpha(Image.fromarray(a))
    img.alpha_composite(lay)


def map_bg(img, d, L):
    # 萨米三角纹底纹 + 大号符文水印
    faint(img, lambda dd: tri_motif(dd, 900, 360, 230, (255, 255, 255, 255), 2), 0.07 if L == 1 else 0.1)
    if L >= 2:
        faint(img, lambda dd: tri_motif(dd, 1170, 150, 90, (255, 255, 255, 255), 1.2), 0.09)


def node(img, d, x, y, w, h, label, en, state, L, seed):
    lay = plate_layer(w, h, None, "sel" if state == "chosen" else "normal", L, seed, chamfer=8)
    if state == "normal":
        lay.putalpha(Image.fromarray((np.array(lay.split()[3]) * 0.6).astype(np.uint8)))
    img.alpha_composite(lay, (P(x), P(y)))
    col = (255, 255, 255, 235) if state != "normal" else (255, 255, 255, 50)
    chamfer_outline(d, x, y, w, h, col, 1.5 if state != "normal" else 1, chamfer=8)
    # 节点左侧小菱形标
    d.polygon(diamond(x + 14, y + h / 2, 5), fill=INK if state != "normal" else None, outline=INK if state == "normal" else None, width=P(1))
    text(d, (x + 26, y + h / 2 - 15), label, F(CJK_B, 13), INK if state != "normal" else SUB)
    text(d, (x + 26, y + h / 2 + 4), en, lat(7, False), (210, 215, 218, 160 if state != "normal" else 70))
    if state == "chosen":
        # 借宣告演出：节点外套多重菱形 + 交叉线束
        cx, cy = x + w / 2, y + h / 2
        for k in range(-2, 3):
            o = k * 5
            d.line([(P(cx - 50 + o), P(cy - 42)), (P(cx - 30 + o), P(cy - 26))], fill=(230, 235, 238, 150), width=P(1))
            d.line([(P(cx + 50 + o), P(cy + 42)), (P(cx + 30 + o), P(cy + 26))], fill=(230, 235, 238, 150), width=P(1))
        if L >= 2:
            faint(img, lambda dd: dd.polygon(diamond(cx, cy, w * .62), outline=(255, 255, 255, 255), width=P(1)), 0.25)
        text(d, (x + w - 8, y + 5), "◆ 已定", F(CJK_B, 10), INK, "ra")


def timing_map(img, d, x0, y0, L):
    cols = [("现在", "NOW", [("立刻 45 秒", "IMMEDIATE")]),
            ("战斗", "COMBAT", [("下一场精英", "NEXT ELITE"), ("敌群来袭", "ENEMY WAVE")]),
            ("路口", "CROSSING", [("下一个路口", "NEXT CROSSING"), ("之后的路口", "LATER")]),
            ("首领", "BOSS", [("下一个 Boss", "NEXT BOSS")])]
    lit = {"下一场精英"}
    chosen = "下一个 Boss"
    pos = {}
    cw, gap, nh = 146, 44, 50
    for i, (head, hen, items) in enumerate(cols):
        x = x0 + i * (cw + gap)
        text(d, (x, y0), "%02d" % (i + 1), lat(10), (255, 255, 255, 120))
        text(d, (x + 20, y0 - 1), head, F(CJK_B, 12), SUB)
        text(d, (x + 20 + tw(d, head, F(CJK_B, 12)) + 6, y0 + 3), hen, lat(7, False), (200, 206, 210, 110))
        d.line([(P(x), P(y0 + 20)), (P(x + cw), P(y0 + 20))], fill=(255, 255, 255, 40), width=P(1))
        for j, (it, en) in enumerate(items):
            y = y0 + 44 + j * 92 + (46 if len(items) == 1 else 0)
            st = "chosen" if it == chosen else ("lit" if it in lit else "normal")
            node(img, d, x, y, cw, nh, it, en, st, L, 300 + i * 10 + j)
            pos[it] = (x, y)
    order = [["立刻 45 秒"], ["下一场精英", "敌群来袭"], ["下一个路口", "之后的路口"], ["下一个 Boss"]]
    for a, bb in zip(order, order[1:]):
        for p in a:
            for q in bb:
                ax, ay = pos[p][0] + cw, pos[p][1] + nh / 2
                bx, by = pos[q][0], pos[q][1] + nh / 2
                mx = (ax + bx) / 2
                hot = q == chosen or (p in lit)
                c = (255, 255, 255, 150 if hot else 45)
                d.line([(P(ax), P(ay)), (P(mx), P(ay)), (P(mx), P(by)), (P(bx), P(by))], fill=c, width=P(1.2))
                d.polygon(diamond(mx, (ay + by) / 2, 2.5), fill=c)
    text(d, (x0, y0 + 260), "布局「猎手」可选：下一场精英 / 下一个 Boss · 点节点自选时机", F(CJK, 12), SUB)


def bottom_bar(img, d, L):
    y = H - 84
    bar = plate_layer(W, 84, None, "normal", L, 77, chamfer=0)
    img.alpha_composite(bar, (0, P(y)))
    d.line([(0, P(y)), (P(W), P(y))], fill=(255, 255, 255, 110), width=P(1))
    # 原作底栏右下弧形那串萨米文字：截图太糊未能辨认 → 不放
    # 拼合槽：布局上 / 本因下两枚菱形顶点相接（同宣告演出），中间小四菱形符
    cx = 50
    for (ref, cy) in [("lieshou", y + 22), ("gechang", y + 62)]:
        d.polygon(diamond(cx, cy, 21), fill=(4, 6, 8, 240), outline=WHITE, width=P(1.5))
        img.alpha_composite(M.icon(ref, 34), (P(cx - 17), P(cy - 17)))
    for (dx, dy) in [(-4, 0), (4, 0), (0, -4), (0, 4)]:
        d.polygon(diamond(cx + 26 + dx, y + 42 + dy, 3), outline=WHITE, width=P(1))
    if L >= 2:
        for rr in (46, 52):
            d.polygon(diamond(cx, y + 42, rr), outline=(255, 255, 255, 40), width=P(1))
    tx = 104
    text(d, (tx, y + 12), "猎手 · 歌唱", F(CJK_B, 15), INK)
    text(d, (tx + tw(d, "猎手 · 歌唱", F(CJK_B, 15)) + 10, y + 16), "自选：下一个 Boss", F(CJK, 12), SUB)
    text(d, (tx, y + 38), "【柯瓦狄协语】", F(CJK_B, 13), SYN)
    text(d, (tx + tw(d, "【柯瓦狄协语】", F(CJK_B, 13)), y + 38), "全队攻速 +50%，斗志昂扬无人机助战", F(CJK, 13), INK)
    if L >= 2:
        text(d, (tx, y + 60), "引弓捕影风声切，逐猎无终日  ◆  弹弦高唱声回环，千羽驻林间", F(CJK, 11), (220, 226, 228, 150))
    if ALIGN:
        # 原作：右下「✓开始宣告」无底板——白色圆形对勾 + 大字（tap_combine.jpg），同事件面板「确定这么做？」的圆钮
        cx2, cy2 = W - 214, y + 42
        d.ellipse([P(cx2 - 20), P(cy2 - 20), P(cx2 + 20), P(cy2 + 20)], fill=(232, 238, 242, 250))
        d.line([(P(cx2 - 9), P(cy2)), (P(cx2 - 2), P(cy2 + 7)), (P(cx2 + 10), P(cy2 - 7))], fill=(5, 7, 9, 255), width=P(3))
        text(d, (cx2 + 30, cy2 - 18), "开始宣告", F(CJK_B, 26), INK)
        text(d, (cx2 + 32, cy2 + 14), "坍缩值 −1", F(CJK, 10), M.SUB)
        return
    # 按钮：浅色霜面切角板 + 斜向光泽
    bx, bw, bh = W - 250, 228, 52
    by = y + 16
    btn = Image.new("RGBA", (P(bw), P(bh)), (0, 0, 0, 0))
    bd = ImageDraw.Draw(btn)
    bd.polygon([(0, 0), (P(bw - 14), 0), (P(bw), P(14)), (P(bw), P(bh)), (P(7), P(bh)), (0, P(bh - 7))], fill=(225, 230, 230, 248))
    for k in range(3):
        sx = P(190 + k * 14)
        bd.polygon([(sx, 0), (sx + P(10), 0), (sx - P(30), P(bh)), (sx - P(40), P(bh))], fill=(255, 255, 255, 120 - k * 30))
    img.alpha_composite(btn, (P(bx), P(by)))
    chamfer_outline(d, bx, by, bw, bh, (255, 255, 255, 80), 1, chamfer=14, off=4)
    cx2 = bx + 32
    d.polygon(diamond(cx2, by + bh / 2, 15), fill=(5, 7, 9, 255))
    d.line([(P(cx2 - 6), P(by + bh / 2)), (P(cx2 - 1), P(by + bh / 2 + 5)), (P(cx2 + 7), P(by + bh / 2 - 5))], fill=INK, width=P(2.5))
    text(d, (bx + 58, by + 7), "开始宣告", F(CJK_B, 20), (5, 7, 9, 255))
    text(d, (bx + 58, by + 33), "DECLARE", lat(8, False), (40, 46, 50, 255))
    text(d, (bx + 104, by + 30), "· 坍缩值 −1", F(CJK, 10), (40, 46, 50, 255))


def render(shot, out, L):
    img = M.backdrop(shot, blur=2, dim=178)
    d = ImageDraw.Draw(img, "RGBA")
    map_bg(img, d, L)
    top_bar(img, d, L)
    L_, E_ = M.lieshou_gechang_inv()
    # 左栏底：竖向霜面板（比 v1 更实），右缘一条亮线
    colw = 424
    col = plate_layer(colw, H - 44 - 84, None, "normal", L, 55, chamfer=0)
    col.putalpha(Image.fromarray((np.array(col.split()[3]) * 0.72).astype(np.uint8)))
    img.alpha_composite(col, (0, P(44)))
    d.line([(P(colw), P(44)), (P(colw), P(H - 84))], fill=(255, 255, 255, 60), width=P(1))
    if L >= 2:
        for i in range(44, H - 84, 10):
            d.line([(P(colw), P(i)), (P(colw + (6 if i % 50 == 4 else 3)), P(i))], fill=(255, 255, 255, 70), width=P(1))
    x, w = 10, colw - 22
    y = 54
    group_head(img, d, x, y, w, "布局", "艾塔布局", "LAYOUT", True, L, 1)
    y += 44
    for i, b in enumerate(L_):
        y += row(img, x, y, w, i + 1, b, "LAYOUT · " + b["col"], "sel" if i == 0 else "normal", L, 10 + i) + 4
    y += 6
    group_head(img, d, x, y, w, "本因", "法玛谋篇", "CAUSE", False, L, 2)
    y += 44
    for i, b in enumerate(E_):
        y += row(img, x, y, w, i + 1, b, "CAUSE · " + b["col"], "sel" if i == 0 else ("off" if i == 1 else "normal"), L, 20 + i) + 4
    timing_map(img, d, 470, 120, L)
    bottom_bar(img, d, L)
    M.save(img, out)


if __name__ == "__main__":
    od, refdir, shot = sys.argv[1], sys.argv[2], sys.argv[3]
    os.makedirs(od, exist_ok=True)
    m = {"lieshou": "totem_red_layout_lieshou", "gechang": "totem_red_cause_gechang", "shuguan": "totem_green_layout_shuguan",
         "yuanshi": "totem_blue_layout_yuanshi", "daolai": "totem_all_layout_daolai", "xiyue": "totem_green_cause_xiyue",
         "xunshi": "totem_blue_cause_xunshi"}
    for k, v in m.items():
        M.REF[k] = Image.open(os.path.join(refdir, v + ".png")).convert("RGBA")
    render(shot, os.path.join(od, "totem_A_L1.png"), 1)
    render(shot, os.path.join(od, "totem_A_L2.png"), 2)
    ALIGN = True
    render(shot, os.path.join(od, "totem_A_L1v2.png"), 1)
