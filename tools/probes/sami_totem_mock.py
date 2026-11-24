"""萨米密文板宣告界面样张（docs/397 §8，11-25）：方向 A「原作分栏」、方向 B「拼板台」、共用「宣告演出」帧。

只出静态 1280×720 样张，不改游戏代码。参照图与出处见 docs/397 §8.1（build/totem_ref/，不进 git）。
板图标用 PRTS 原图缩小（样张用；进包时按 docs 像素化）。效果 / 时机文字是占位，进代码后由 mech_totem 的 timing_text / effect_text 给。

用法：python tools/probes/sami_totem_mock.py <出图目录> <参照图目录 sami_ui_ref> <游戏截图作底>
"""
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

S = 2  # 超采样
W, H = 1280, 720
CJK_B = "C:/Windows/Fonts/Noto Sans SC Bold (TrueType).otf"
CJK = "C:/Windows/Fonts/Noto Sans SC (TrueType).otf"
_fc = {}


def F(path, px):
    k = (path, px)
    if k not in _fc:
        _fc[k] = ImageFont.truetype(path, int(px * S))
    return _fc[k]


def hexc(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


# docs/397 §7.1 萨米色板 + 原作密文板族色（PRTS 模板 密文板图标）
INK = hexc("#e1e6e6")
SUB = hexc("#8e979c")
WHITE = hexc("#ffffff")
PLATE = hexc("#050709", 220)
FAM = {"RED": "#9f2c2c", "GREEN": "#1f6458", "BLUE": "#214d6e", "NONE": "#464646", "ALL": "#6e6d6e"}
SYN = hexc("#e05a4e")      # 协语提示（原作同类增强为红字）
RHET = hexc("#6fa8dc")     # 修辞（原作蓝字）

REF = {}


def icon(name, px):
    im = REF[name].resize((int(px * S), int(px * S)), Image.LANCZOS)
    return im


def P(v):
    return int(round(v * S))


def diamond(cx, cy, r):
    return [(P(cx), P(cy - r)), (P(cx + r), P(cy)), (P(cx), P(cy + r)), (P(cx - r), P(cy))]


def text(d, xy, s, font, fill, anchor="la"):
    d.text((P(xy[0]), P(xy[1])), s, font=font, fill=fill, anchor=anchor)


def tw(d, s, font):
    return d.textlength(s, font=font) / S


def backdrop(shot, blur=3, dim=150):
    bg = Image.open(shot).convert("RGBA").resize((W * S, H * S), Image.NEAREST)
    bg = bg.filter(ImageFilter.GaussianBlur(blur * S))
    bg.alpha_composite(Image.new("RGBA", bg.size, (3, 5, 7, dim)))
    return bg


def half_diamond(d, cx, cy, r, top_filled):
    """原作分组头图标：布局 = 上半实心，本因 = 下半实心（BV1bM4y1x7rC 02:02）"""
    d.polygon(diamond(cx, cy, r), outline=INK, width=P(1.2))
    if top_filled:
        d.polygon([(P(cx - r), P(cy)), (P(cx), P(cy - r)), (P(cx + r), P(cy))], fill=INK)
    else:
        d.polygon([(P(cx - r), P(cy)), (P(cx), P(cy + r)), (P(cx + r), P(cy))], fill=INK)


def group_head(d, x, y, w, cn, sub, top_filled):
    d.rectangle([P(x), P(y), P(x + w), P(y + 26)], fill=hexc("#0d1115", 235))
    half_diamond(d, x + 16, y + 13, 8, top_filled)
    text(d, (x + 32, y + 3), cn, F(CJK_B, 14), INK)
    text(d, (x + 32 + tw(d, cn, F(CJK_B, 14)) + 8, y + 7), sub, F(CJK, 10), SUB)
    # 原作分组头右侧的符文装饰：用短竖线组代替（样张不造字）
    for i in range(7):
        xx = x + 150 + i * 9
        d.line([(P(xx), P(y + 9)), (P(xx), P(y + 17))], fill=hexc("#8e979c", 120), width=P(1))


def check_mark(d, cx, cy, r, a=90):
    d.ellipse([P(cx - r), P(cy - r), P(cx + r), P(cy + r)], outline=hexc("#ffffff", a), width=P(3))
    d.line([(P(cx - r * .45), P(cy)), (P(cx - r * .1), P(cy + r * .35)), (P(cx + r * .5), P(cy - r * .35))], fill=hexc("#ffffff", a), width=P(4))


def row(img, d, x, y, w, b, sel=False, off=False):
    """原作左栏一行：族色底 + 左侧菱形板 + 板名 + 右侧效果文字；选中叠圆圈对勾水印；不可用整行发灰"""
    h = 62
    lay = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ld = ImageDraw.Draw(lay)
    base = hexc(FAM[b["col"]], 235)
    # 左浓右淡的族色底（原作行底是族色渐隐到暗）
    for i in range(int(w)):
        t = i / w
        a = int(235 * (1 - 0.55 * t))
        c = (int(base[0] * (1 - .5 * t) + 13 * .5 * t), int(base[1] * (1 - .5 * t) + 17 * .5 * t), int(base[2] * (1 - .5 * t) + 21 * .5 * t), a)
        ld.line([(P(x + i), P(y)), (P(x + i), P(y + h))], fill=c, width=S)
    if sel:
        ld.rectangle([P(x), P(y), P(x + w), P(y + h)], outline=hexc("#ffffff", 200), width=P(1.5))
        check_mark(ld, x + w - 34, y + h / 2, 22, 110)
    ic = icon(b["ref"], 40)
    lay.alpha_composite(ic, (P(x + 10), P(y + 3)))
    text(ld, (x + 30, y + 46), b["name"] + (" ×%d" % b["n"] if b.get("n", 1) > 1 else ""), F(CJK_B, 11), INK, "ma")
    yy = y + 8
    for ln in b["lines"]:
        col = INK
        if ln.startswith("【协语】"):
            col = SYN
        text(ld, (x + 62, yy), ln, F(CJK, 12), col)
        yy += 17
    if off:
        lay2 = Image.new("RGBA", img.size, (0, 0, 0, 0))
        lay = Image.blend(lay2, lay, 0.38)
    img.alpha_composite(lay)
    return h


def lieshou_gechang_inv():
    L = [
        {"name": "猎手", "ref": "lieshou", "col": "RED", "n": 2, "lines": ["自选：下一场精英 / 下一个 Boss"]},
        {"name": "树冠", "ref": "shuguan", "col": "GREEN", "lines": ["下一个路口"]},
        {"name": "源石", "ref": "yuanshi", "col": "BLUE", "lines": ["立刻 45 秒"]},
        {"name": "到来", "ref": "daolai", "col": "ALL", "lines": ["接下来 2 个路口"]},
    ]
    E = [
        {"name": "歌唱", "ref": "gechang", "col": "RED", "lines": ["全队攻速 +50%", "【协语】斗志昂扬无人机助战"]},
        {"name": "喜悦", "ref": "xiyue", "col": "GREEN", "lines": ["路口卡多 1 张"]},
        {"name": "巡视", "ref": "xunshi", "col": "BLUE", "lines": ["期间拾取范围 +60%"]},
    ]
    return L, E


def top_bar(d, title_right=True):
    # 左上：返回 + 标题；右上：坍缩值（docs/397 §7 HUD 口径，压托底板）
    d.rectangle([0, 0, P(W), P(38)], fill=hexc("#050709", 200))
    text(d, (16, 8), "‹", F(CJK_B, 18), INK)
    text(d, (36, 9), "密文宣告", F(CJK_B, 15), INK)
    text(d, (110, 13), "TOTEM", F(CJK, 10), SUB)
    if title_right:
        x = W - 190
        d.polygon(diamond(x, 19, 9), fill=hexc("#6f45c3"))
        text(d, (x + 16, 10), "坍缩值 7  →  6", F(CJK_B, 13), INK)


def bottom_bar(img, d, ready, syn_text):
    y = H - 74
    d.rectangle([0, P(y), P(W), P(H)], fill=hexc("#050709", 236))
    d.line([(0, P(y)), (P(W), P(y))], fill=hexc("#ffffff", 50), width=P(1))
    # 左：两块叠成的组合图标（原作底栏左侧大菱形）
    cx, cy = 46, y + 37
    if ready:
        a = icon("lieshou", 44)
        b = icon("gechang", 44)
        img.alpha_composite(a, (P(cx - 22), P(cy - 34)))
        img.alpha_composite(b, (P(cx - 22), P(cy - 10)))
    else:
        d.polygon(diamond(cx, cy, 26), outline=hexc("#8e979c", 160), width=P(1.5))
    if ready:
        text(d, (92, y + 14), "自选：下一个 Boss", F(CJK, 13), INK)
        text(d, (92, y + 38), "【柯瓦狄协语】", F(CJK_B, 13), SYN)
        text(d, (92 + tw(d, "【柯瓦狄协语】", F(CJK_B, 13)), y + 38), syn_text, F(CJK, 13), INK)
    else:
        text(d, (92, y + 26), "密文宣告可降低坍缩值。使用同色密文组合可以触发协语，使效果增强", F(CJK, 13), SUB)
    # 右：按钮（原作：未选满灰「拼合本因和布局」→ 选满「开始宣告」带对勾圆标）
    bx, bw = W - 236, 216
    if ready:
        d.rectangle([P(bx), P(y + 14), P(bx + bw), P(y + 60)], fill=hexc("#e1e6e6", 245))
        cx2 = bx + 30
        d.ellipse([P(cx2 - 12), P(y + 25), P(cx2 + 12), P(y + 49)], fill=hexc("#050709"))
        d.line([(P(cx2 - 6), P(y + 37)), (P(cx2 - 1), P(y + 42)), (P(cx2 + 7), P(y + 32))], fill=INK, width=P(2.5))
        text(d, (bx + 52, y + 24), "开始宣告", F(CJK_B, 19), hexc("#050709"))
    else:
        d.rectangle([P(bx), P(y + 14), P(bx + bw), P(y + 60)], fill=hexc("#3a4248", 230))
        text(d, (bx + bw / 2, y + 26), "拼合本因和布局", F(CJK_B, 16), SUB, "ma")


def node_box(d, x, y, w, h, label, state):
    """时机节点（对应原作地图节点）：normal 灰 / lit 可选发亮描白 / chosen 选中加白色交叉划痕"""
    fill = {"normal": hexc("#2a3036", 220), "lit": hexc("#4a535b", 240), "chosen": hexc("#5a646c", 250)}[state]
    d.rectangle([P(x), P(y), P(x + w), P(y + h)], fill=fill, outline=hexc("#ffffff", 230 if state != "normal" else 40), width=P(2 if state != "normal" else 1))
    if state == "chosen":
        # 原作选中节点的白色裂纹 / 交叉划痕闪光
        for k in range(-3, 4):
            d.line([(P(x + w / 2 + k * 9 - 22), P(y - 8)), (P(x + w / 2 + k * 9 + 22), P(y + h + 8))], fill=hexc("#ffffff", 150), width=P(1))
            d.line([(P(x + w / 2 + k * 9 + 22), P(y - 8)), (P(x + w / 2 + k * 9 - 22), P(y + h + 8))], fill=hexc("#ffffff", 110), width=P(1))
        for (sx, sy) in [(x + w + 6, y - 6), (x - 8, y + h + 4)]:
            d.line([(P(sx - 7), P(sy)), (P(sx + 7), P(sy))], fill=WHITE, width=P(1.5))
            d.line([(P(sx), P(sy - 7)), (P(sx), P(sy + 7))], fill=WHITE, width=P(1.5))
        lw = tw(d, label, F(CJK_B, 13))
        d.rectangle([P(x + w / 2 - lw / 2 - 6), P(y + h / 2 - 11), P(x + w / 2 + lw / 2 + 6), P(y + h / 2 + 11)], fill=hexc("#050709", 230))
    text(d, (x + w / 2, y + h / 2 - 9), label, F(CJK_B, 13), INK if state != "normal" else SUB, "ma")


def timing_map(d, x0, y0, chosen=True):
    """右侧「时机图」：本作没有节点地图，把时机画成地图节点——立刻 → 精英 → 路口 → Boss，按这块布局能选的发亮，自选的那个点上去"""
    cols = [("现在", ["立刻 45 秒"]), ("战斗", ["下一场精英", "大群来袭"]), ("路口", ["下一个路口", "之后的路口"]), ("首领", ["下一个 Boss"])]
    lit = {"下一场精英", "下一个 Boss"}
    pos = {}
    cw, gap = 132, 62
    for i, (head, items) in enumerate(cols):
        x = x0 + i * (cw + gap)
        text(d, (x + cw / 2, y0), head, F(CJK, 11), SUB, "ma")
        for j, it in enumerate(items):
            y = y0 + 34 + j * 96 + (48 if len(items) == 1 else 0)
            st = "normal"
            if it in lit:
                st = "lit"
            if chosen and it == "下一个 Boss":
                st = "chosen"
            node_box(d, x, y, cw, 54, it, st)
            pos[it] = (x, y)
    # 连线（原作地图的曲线连线，这里画折线）
    order = [["立刻 45 秒"], ["下一场精英", "大群来袭"], ["下一个路口", "之后的路口"], ["下一个 Boss"]]
    for a, b in zip(order, order[1:]):
        for p in a:
            for q in b:
                ax, ay = pos[p][0] + cw, pos[p][1] + 27
                bx, by = pos[q][0], pos[q][1] + 27
                mx = (ax + bx) / 2
                d.line([(P(ax), P(ay)), (P(mx), P(ay)), (P(mx), P(by)), (P(bx), P(by))], fill=hexc("#ffffff", 70), width=P(1.2))
    text(d, (x0, y0 + 250), "布局「猎手」可选：下一场精英 / 下一个 Boss（发亮）· 点节点自选时机", F(CJK, 12), SUB)


def dir_a(shot, out):
    img = backdrop(shot, blur=1.5, dim=170)
    d = ImageDraw.Draw(img)
    top_bar(d)
    L, E = lieshou_gechang_inv()
    x, w = 0, 400
    d.rectangle([0, P(38), P(w + 6), P(H - 74)], fill=hexc("#050709", 150))
    y = 46
    group_head(d, x + 4, y, w - 8, "布局", "艾塔布局", True)
    y += 30
    for i, b in enumerate(L):
        y += row(img, d, x + 4, y, w - 8, b, sel=(i == 0)) + 4
    y += 4
    group_head(d, x + 4, y, w - 8, "本因", "法玛谋篇", False)
    y += 30
    for i, b in enumerate(E):
        y += row(img, d, x + 4, y, w - 8, b, sel=(i == 0), off=(i == 1)) + 4
    timing_map(d, 452, 120)
    bottom_bar(img, d, True, "全队攻速 +50%，斗志昂扬无人机助战")
    save(img, out)


def dir_b(shot, out):
    img = backdrop(shot, blur=2.5, dim=185)
    d = ImageDraw.Draw(img)
    top_bar(d)
    L, E = lieshou_gechang_inv()
    # 中央拼板台：大菱形按原作分组头图标拆成上下两半——上半放布局，下半放本因
    cx, cy, R = 640, 300, 170
    d.polygon(diamond(cx, cy, R + 18), outline=hexc("#ffffff", 50), width=P(1))
    d.polygon(diamond(cx, cy, R), fill=hexc("#0b0f13", 210), outline=hexc("#ffffff", 200), width=P(2))
    d.line([(P(cx - R), P(cy)), (P(cx + R), P(cy))], fill=hexc("#ffffff", 140), width=P(1.5))
    # 上半：布局族色；下半：本因族色
    up = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ud = ImageDraw.Draw(up)
    ud.polygon([(P(cx - R + 10), P(cy - 4)), (P(cx), P(cy - R + 10)), (P(cx + R - 10), P(cy - 4))], fill=hexc(FAM["RED"], 120))
    ud.polygon([(P(cx - R + 10), P(cy + 4)), (P(cx), P(cy + R - 10)), (P(cx + R - 10), P(cy + 4))], fill=hexc(FAM["RED"], 120))
    img.alpha_composite(up)
    img.alpha_composite(icon("lieshou", 92), (P(cx - 46), P(cy - 128)))
    img.alpha_composite(icon("gechang", 92), (P(cx - 46), P(cy + 36)))
    text(d, (cx, cy - 32), "布局 · 猎手", F(CJK_B, 13), INK, "ma")
    text(d, (cx, cy + 14), "本因 · 歌唱", F(CJK_B, 13), INK, "ma")
    # 拼缝两侧：协语标记
    text(d, (cx + R + 22, cy - 10), "同色 · 柯瓦狄协语", F(CJK_B, 13), SYN)
    text(d, (cx - R - 22, cy - 10), "坍缩值 −1", F(CJK_B, 13), INK, "ra")
    # 左：布局库（菱形格），右：本因库
    def grid(items, gx, head, top_filled):
        group_head(d, gx - 20, 64, 250, head[0], head[1], top_filled)
        for k, b in enumerate(items):
            col, rw = k % 2, k // 2
            x = gx + col * 104 + (52 if rw % 2 else 0)
            y = 150 + rw * 92
            ic = icon(b["ref"], 78)
            sel = k == 0
            off = head[0] == "本因" and k == 1
            if off:
                ic = Image.blend(Image.new("RGBA", ic.size, (0, 0, 0, 0)), ic, 0.35)
            img.alpha_composite(ic, (P(x), P(y)))
            if sel:
                d.polygon(diamond(x + 39, y + 39, 46), outline=WHITE, width=P(2))
            text(d, (x + 39, y + 82), b["name"], F(CJK_B, 11), INK if not off else SUB, "ma")
            if b.get("n", 1) > 1:
                d.ellipse([P(x + 62), P(y + 2), P(x + 80), P(y + 20)], fill=hexc("#050709"), outline=INK, width=P(1))
                text(d, (x + 71, y + 3), str(b["n"]), F(CJK_B, 11), INK, "ma")
    grid(L, 52, ("布局", "艾塔布局"), True)
    grid(E, 1000, ("本因", "法玛谋篇"), False)
    # 拼板台下：自选时机（菱形小钮，对应原作在地图上点节点）
    y = 498
    text(d, (cx, y), "自选时机", F(CJK, 12), SUB, "ma")
    opts = [("下一场精英", False), ("下一个 Boss", True)]
    for i, (s, on) in enumerate(opts):
        bx = cx - 150 + i * 170
        d.rectangle([P(bx), P(y + 22), P(bx + 130), P(y + 56)], fill=hexc("#4a535b" if on else "#1a2026", 240), outline=hexc("#ffffff", 220 if on else 70), width=P(1.5))
        text(d, (bx + 65, y + 29), s, F(CJK_B, 13), INK if on else SUB, "ma")
    bottom_bar(img, d, True, "全队攻速 +50%，斗志昂扬无人机助战")
    save(img, out)


def declare(shot, out):
    """宣告演出定格（照原作 TapTap 攻略协语截图）：压暗模糊 → 大菱形线框 + 两侧菱圈 → 布局上顶点、本因下顶点 → 中间族色纹样 → 横带左右两句诗，中间四菱形符；协语时下方一行小字"""
    img = backdrop(shot, blur=6, dim=205)
    d = ImageDraw.Draw(img)
    cx, cy = 640, 330
    # 两侧成排的菱形 + 圆形线框
    for side in (-1, 1):
        for k, (dx, dy) in enumerate([(200, -70), (200, 70), (300, 0), (400, -70), (400, 70)]):
            x, y = cx + side * dx, cy + dy
            d.polygon(diamond(x, y, 62), outline=hexc("#ffffff", 45), width=P(1))
            d.ellipse([P(x - 34), P(y - 34), P(x + 34), P(y + 34)], outline=hexc("#ffffff", 45), width=P(1))
            d.line([(P(x - 20), P(y - 20)), (P(x + 20), P(y + 20))], fill=hexc("#ffffff", 40), width=P(1))
            d.line([(P(x + 20), P(y - 20)), (P(x - 20), P(y + 20))], fill=hexc("#ffffff", 40), width=P(1))
    # 斜向交叉的多重线（大 X）
    for k in range(-3, 4):
        o = k * 7
        d.line([(P(cx - 230 + o), P(cy - 260)), (P(cx + 230 + o), P(cy + 260))], fill=hexc("#c8ccd0", 28 if k else 60), width=P(1.5))
        d.line([(P(cx + 230 + o), P(cy - 260)), (P(cx - 230 + o), P(cy + 260))], fill=hexc("#c8ccd0", 28 if k else 60), width=P(1.5))
    # 大菱形：多重线框
    for r, a in [(170, 70), (158, 160), (150, 230)]:
        d.polygon(diamond(cx, cy, r), outline=hexc("#ffffff", a), width=P(2 if a > 200 else 1))
    d.polygon(diamond(cx, cy, 148), fill=hexc("#0a0c0f", 235))
    # 中间族色纹样：红族 = 三角符文 + 碎裂纹理（照截图，具体纹样待实机高清帧核对）
    tex = Image.new("RGBA", img.size, (0, 0, 0, 0))
    td = ImageDraw.Draw(tex)
    import random
    rnd = random.Random(7)
    for _ in range(260):
        x = cx + rnd.uniform(-110, 110)
        y = cy + rnd.uniform(-110, 110)
        if abs(x - cx) + abs(y - cy) > 130:
            continue
        L = rnd.uniform(4, 16)
        a = rnd.uniform(0, math.pi)
        td.line([(P(x), P(y)), (P(x + L * math.cos(a)), P(y + L * math.sin(a)))], fill=hexc("#b8322a", rnd.randint(60, 170)), width=P(1.2))
    for k, r in enumerate([62, 46, 30]):
        pts = [(P(cx), P(cy - r)), (P(cx + r * .9), P(cy + r * .6)), (P(cx - r * .9), P(cy + r * .6))]
        td.polygon(pts, outline=hexc("#d8473c", 230), width=P(5 if k == 0 else 3))
    img.alpha_composite(tex)
    # 上下两块板（带白边小菱形 + 小箭头）
    for (name, y) in [("lieshou", cy - 176), ("gechang", cy + 176)]:
        d.polygon(diamond(cx, y, 44), fill=hexc("#050709"), outline=WHITE, width=P(2))
        img.alpha_composite(icon(name, 70), (P(cx - 35), P(y - 35)))
        for sx in (-1, 1):
            d.polygon([(P(cx + sx * 54), P(y)), (P(cx + sx * 48), P(y - 5)), (P(cx + sx * 48), P(y + 5))], fill=WHITE)
    # 横带：左布局诗 ◆ 右本因诗
    band = Image.new("RGBA", img.size, (0, 0, 0, 0))
    bd = ImageDraw.Draw(band)
    bd.rectangle([P(cx - 400), P(cy - 20), P(cx + 400), P(cy + 20)], fill=(0, 0, 0, 175))
    img.alpha_composite(band)
    f = F(CJK, 16)
    text(d, (cx - 30, cy - 11), "引弓捕影风声切，逐猎无终日", f, WHITE, "ra")
    text(d, (cx + 30, cy - 11), "弹弦高唱声回环，千羽驻林间", f, WHITE, "la")
    for (dx, dy) in [(-6, 0), (6, 0), (0, -6), (0, 6)]:
        d.polygon(diamond(cx + dx, cy + dy, 5), outline=WHITE, width=P(1.5))
    # 协语小字（BV1qV4y1b7zD 06:01：「触发了 XX 之柯瓦狄协语」，XX 高亮）
    s1, s2, s3 = "触发了", "「歌唱」", "之柯瓦狄协语"
    f2 = F(CJK, 13)
    tot = tw(d, s1 + s2 + s3, f2)
    x = cx - tot / 2
    y = cy + 222
    text(d, (x, y), s1, f2, INK)
    x += tw(d, s1, f2)
    text(d, (x, y), s2, F(CJK_B, 13), SYN)
    x += tw(d, s2, F(CJK_B, 13))
    text(d, (x, y), s3, f2, INK)
    save(img, out)


def save(img, out):
    img = img.resize((W, H), Image.LANCZOS).convert("RGB")
    img.save(out)
    print(out)


def sheet(pairs, out):
    """原作 / 本作对照：每行左原作参照（等比缩到 640 宽）、右本作样张（640×360）"""
    rows = []
    for ref, ours, cap in pairs:
        a = Image.open(ref).convert("RGB")
        a = a.resize((640, int(a.height * 640 / a.width)), Image.LANCZOS)
        b = Image.open(ours).convert("RGB").resize((640, 360), Image.LANCZOS)
        h = max(a.height, b.height) + 26
        r = Image.new("RGB", (1290, h), (12, 14, 16))
        r.paste(a, (0, 26))
        r.paste(b, (650, 26))
        dd = ImageDraw.Draw(r)
        dd.text((4, 4), cap[0], font=ImageFont.truetype(CJK, 13), fill=(200, 205, 205))
        dd.text((654, 4), cap[1], font=ImageFont.truetype(CJK, 13), fill=(200, 205, 205))
        rows.append(r)
    out_im = Image.new("RGB", (1290, sum(r.height + 8 for r in rows)), (12, 14, 16))
    y = 0
    for r in rows:
        out_im.paste(r, (0, y))
        y += r.height + 8
    out_im.save(out)
    print(out)


if __name__ == "__main__":
    od, refdir, shot = sys.argv[1], sys.argv[2], sys.argv[3]
    os.makedirs(od, exist_ok=True)
    m = {"lieshou": "totem_red_layout_lieshou", "gechang": "totem_red_cause_gechang", "shuguan": "totem_green_layout_shuguan",
         "yuanshi": "totem_blue_layout_yuanshi", "daolai": "totem_all_layout_daolai", "xiyue": "totem_green_cause_xiyue",
         "xunshi": "totem_blue_cause_xunshi"}
    for k, v in m.items():
        REF[k] = Image.open(os.path.join(refdir, v + ".png")).convert("RGBA")
    dir_a(shot, os.path.join(od, "totem_A_column.png"))
    dir_b(shot, os.path.join(od, "totem_B_board.png"))
    declare(shot, os.path.join(od, "totem_declare.png"))
    if len(sys.argv) > 4:
        rd = sys.argv[4]
        sheet([(os.path.join(rd, "tap_combine.jpg"), os.path.join(od, "totem_A_column.png"), ("原作 · 宣告组合页（TapTap 萌新攻略截图）", "本作方向 A「原作分栏」")),
               (os.path.join(rd, "17173_totem.png"), os.path.join(od, "totem_B_board.png"), ("原作 · 未选满（17173 入门截图）", "本作方向 B「拼板台」")),
               (os.path.join(rd, "tap_xieyu.jpg"), os.path.join(od, "totem_declare.png"), ("原作 · 宣告演出（TapTap 萌新攻略截图）", "本作 · 宣告演出（A / B 共用）"))],
              os.path.join(od, "totem_compare.png"))
