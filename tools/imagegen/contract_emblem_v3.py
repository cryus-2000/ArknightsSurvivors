"""危机合约赛季徽记 D1 断三角刻印 · 水母三变体 + 雪山修正（docs/425 §12.16，12-04 用户「里面的水母是不是有点奇怪」）。

  python tools/imagegen/contract_emblem_v3.py <输出目录>

v2 的水母问题：伞盖 + 直竖线像一把伞 / 「本」字，叠在三角上而不是长在笔画里。v3 按标题页深海水母（art/ui/title_deep/jelly_0.png：
偏高的圆顶伞体 + 裙边、宽口腕、弯曲长触须）重画，母题长进三角（原作燃灰 / 渊默的做法）：
  J1 伞顶：三角顶部化成伞盖（实心圆顶 + 裙边缺口），两腰从伞缘落到底角；口腕与长短不一的弯触须从底边断口垂出框外；
  J2 负形：实心三角里挖出水母剪影（伞盖 + 弯触须），触须穿过底边后由挖空变成实线继续下垂；
  J3 斜游：水母斜向右上游出三角顶，伞盖冲破右腰，弯触须向左下拖过细线腰；
  P2 雪山修正：三角本身就是山——顶部实心雪冠（锯齿雪线）+ 左下第二座小峰细线 + 风雪横划（不再三角里套三角）。
52 格（26 格）单独简化：只留伞盖 + 两三根粗触须 / 雪冠 + 粗腰。笔画按格数设下限，三个尺寸各自重画。
复用 contract_emblem_v2 的 Canvas 与字标；输出 sheet.png（列 = J1 / J2 / J3 / P2（萨米）/ 旧 v2 对照；行 = 280 字标组合 / 88 / 52）、px/。
"""
import sys, os, math
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import contract_emblem_v2 as V2
from contract_emblem_v2 import Canvas, THEMES, CELLS, F_HEAVY, F_LAT, F_SHEET, RED, BG, PX

A, BL, BR = (0.5, 0.05), (0.07, 0.84), (0.93, 0.84)


def curve(cv, box, pts, w0, w1, col="a", cut=False, mincell=1.0, ymin=None):
    """折线近似曲线：宽度从 w0 渐变到 w1，关节补圆；ymin = 只画 y ≥ ymin 的段"""
    n = len(pts)
    for i in range(n - 1):
        if ymin is not None and max(pts[i][1], pts[i + 1][1]) < ymin:
            continue
        w = w0 + (w1 - w0) * i / max(1, n - 2)
        cv.line(box, pts[i], pts[i + 1], w, col, cut, mincell)
        ww = cv.minw(box, w, mincell)
        d = cv.da if col == "a" else cv.dr
        x, y = cv.P(box, *pts[i + 1])
        r = ww * box[2] * cv.W / 2
        d.ellipse([x - r, y - r, x + r, y + r], fill=0 if cut else 255)


def tentacle(x, y, L, amp, waves, phase, ang=0.0, k=24):
    """从 (x, y) 沿方向 ang（0 = 正下，正值向右偏）长 L 的弯触须：横向正弦，越往下摆幅越大"""
    dx, dy = math.sin(ang), math.cos(ang)
    px_, py_ = dy, -dx
    out = []
    for i in range(k + 1):
        s = i / k
        off = amp * math.sin(2 * math.pi * waves * s + phase) * (s ** 0.7)
        out.append((x + dx * L * s + px_ * off, y + dy * L * s + py_ * off))
    return out


def bell(cv, box, cx, cy, rx, ry, rot=0.0, col="a", cut=False, k=40):
    """伞盖：上半椭圆（可旋转），底边平"""
    pts = []
    for i in range(k + 1):
        t = math.pi + math.pi * i / k
        x, y = rx * math.cos(t), ry * math.sin(t)
        pts.append((cx + x * math.cos(rot) - y * math.sin(rot), cy + x * math.sin(rot) + y * math.cos(rot)))
    cv.poly(box, pts, col, cut)
    return pts


def frame(cv, box, detail, left_lines=True, base_gap=(0.40, 0.56)):
    thick = 0.085 if detail else 0.13
    cv.line(box, A, BR, thick, mincell=2)
    cv.line(box, (base_gap[1], 0.84), (BR[0] + 0.03, 0.84), thick, mincell=2)
    cv.line(box, (BL[0] - 0.02, 0.84), (base_gap[0], 0.84), thick * (0.55 if detail else 1.0), mincell=2 if detail == 0 else 1)
    if left_lines:
        k = 3 if detail == 2 else (2 if detail == 1 else 1)
        for i in range(k):
            o = i * 0.055
            cv.line(box, (A[0] - o * 0.35, A[1] + o * 0.9), (BL[0] + o * 0.55, BL[1]), 0.032 if detail else 0.11, mincell=1 if detail else 2)


def red_slash(cv, box, detail, at="top"):
    if at == "top":
        cv.line(box, (0.56, 0.22), (0.98, 0.0), 0.07 if detail else 0.11, col="r", mincell=2)
    else:
        cv.line(box, (0.72, 0.98), (1.0, 0.72), 0.07 if detail else 0.11, col="r", mincell=2)


# ---------------------------------------------------------------- 水母三变体

def j1(cv, box, detail):
    """伞顶：三角顶化成伞盖，两腰从伞缘落下"""
    thick = 0.085 if detail else 0.13
    cy, rx, ry = 0.40, 0.29, 0.33
    if detail == 2:   # 隐约的三角顶：两道细线从伞肩收到顶点（破框）
        cv.line(box, (0.5 - rx * 0.62, 0.40 - ry * 0.78), (0.5, 0.0), 0.022)
        cv.line(box, (0.5 + rx * 0.62, 0.40 - ry * 0.78), (0.5, 0.0), 0.022)
    bell(cv, box, 0.5, cy, rx, ry)
    if detail:
        # 伞体内一道镂空弧（伞的厚度）+ 裙边缺口
        for i in range(1):
            r2 = 0.6
            pts = [(0.5 + rx * r2 * math.cos(t), cy + ry * r2 * math.sin(t)) for t in [math.pi + math.pi * j / 20 for j in range(21)]]
            curve(cv, box, pts, 0.03, 0.03, cut=True)
        for i in range(5 if detail == 2 else 3):
            x = 0.5 - rx + (i + 0.5) * (2 * rx) / (5 if detail == 2 else 3)
            cv.dome(box, x, cy + 0.02, 0.045 if detail == 2 else 0.06, cut=True)
    # 两腰：右粗、左细线，从伞缘落到底角
    cv.line(box, (0.5 + rx, cy), BR, thick, mincell=2)
    k = 3 if detail == 2 else (2 if detail == 1 else 1)
    for i in range(k):
        o = i * 0.05
        cv.line(box, (0.5 - rx + o, cy + 0.01), (BL[0] + o * 1.1, BL[1]), 0.032 if detail else 0.11, mincell=1 if detail else 2)
    # 底边断开
    cv.line(box, (0.6, 0.84), (BR[0] + 0.03, 0.84), thick, mincell=2)
    cv.line(box, (BL[0] - 0.02, 0.84), (0.34, 0.84), thick * (0.55 if detail else 1.0), mincell=2 if detail == 0 else 1)
    # 口腕（宽、弯）+ 长短不一的弯触须，从断口垂出框外
    if detail:
        for x, ph in [(0.45, 0.0), (0.53, 2.4)]:   # 口腕：两条中宽的波浪带
            curve(cv, box, tentacle(x, cy, 0.56, 0.05, 1.2, ph), 0.055, 0.03)
        for x, L, amp, ph in ([(0.3, 0.36, 0.04, 1.0), (0.37, 0.62, 0.06, 2.2), (0.62, 0.66, 0.06, 0.4), (0.69, 0.38, 0.04, 2.8)] if detail == 2 else [(0.34, 0.56, 0.06, 2.2), (0.64, 0.6, 0.06, 0.4)]):
            curve(cv, box, tentacle(x, cy + 0.01, L, amp, 1.3, ph), 0.028, 0.016)
    else:
        curve(cv, box, tentacle(0.46, cy, 0.62, 0.06, 0.7, 0.0), 0.12, 0.08, mincell=2)
        curve(cv, box, tentacle(0.62, cy, 0.5, 0.05, 0.8, 0.5), 0.08, 0.08, mincell=2)
    red_slash(cv, box, detail, "bottom")


def j2(cv, box, detail):
    """负形：实心三角里挖出水母，触须出底边后转成实线；52 格挖不下，改成粗框三角里一只实心小水母"""
    if detail == 0:
        frame(cv, box, 0, base_gap=(0.36, 0.64))
        bell(cv, box, 0.5, 0.56, 0.2, 0.2)
        for x, ph in [(0.42, 2.0), (0.58, 0.4)]:
            curve(cv, box, tentacle(x, 0.56, 0.42, 0.06, 0.9, ph), 0.09, 0.08, mincell=1.6)
        red_slash(cv, box, 0, "top")
        return
    cv.poly(box, [A, BR, BL])
    cy, rx, ry = (0.64, 0.19, 0.21) if detail else (0.6, 0.25, 0.27)
    bell(cv, box, 0.5, cy, rx, ry, cut=True)
    if detail:
        pts = [(0.5 + rx * 0.55 * math.cos(t), cy + ry * 0.55 * math.sin(t)) for t in [math.pi + math.pi * j / 20 for j in range(21)]]
        curve(cv, box, pts, 0.03, 0.03)   # 伞体里留一道实弧（伞的厚度）
    if detail:
        cv.line(box, (0.12, 0.84), (0.42, 0.06), 0.022, cut=True)   # 左腰两道细缝（不对称）
        if detail == 2:
            cv.line(box, (0.18, 0.84), (0.45, 0.13), 0.018, cut=True)
    tents = ([(0.37, 0.3, 0.04, 0.8), (0.44, 0.36, 0.05, 2.0), (0.5, 0.34, 0.05, 0.0), (0.57, 0.33, 0.05, 2.6), (0.63, 0.26, 0.035, 1.4)] if detail == 2
             else [(0.41, 0.34, 0.05, 2.0), (0.5, 0.36, 0.05, 0.0), (0.59, 0.3, 0.05, 2.6)] if detail == 1
             else [(0.38, 0.4, 0.05, 2.0), (0.62, 0.38, 0.05, 0.4)])
    for x, L, amp, ph in tents:
        pts = tentacle(x, cy, L, amp, 1.0, ph)
        w0, w1 = (0.05, 0.022) if detail else (0.1, 0.08)
        curve(cv, box, pts, w0, w1, cut=True, mincell=1 if detail else 2)
        curve(cv, box, pts, w0, w1, ymin=0.88, mincell=1 if detail else 2)
    red_slash(cv, box, detail, "top")


def j3(cv, box, detail):
    """斜游：水母向右上冲出三角顶，触须向左下拖"""
    frame(cv, box, detail)
    rot = math.radians(32)
    cx, cy = (0.6, 0.26) if detail else (0.6, 0.3)
    rx, ry = (0.22, 0.2) if detail else (0.27, 0.24)
    # 伞盖外围先挖一圈，把框线隔开
    bell(cv, box, cx, cy, rx + 0.05, ry + 0.05, rot, cut=True)
    pts = bell(cv, box, cx, cy, rx, ry, rot)
    if detail:
        inner = [(cx + (p[0] - cx) * 0.58, cy + (p[1] - cy) * 0.58) for p in pts]
        curve(cv, box, inner, 0.03, 0.03, cut=True)
    # 伞缘中点与「向下」方向（垂直伞缘，指向左下）
    mx, my = cx, cy
    ang = rot   # 向下偏左：tentacle 的 ang 正值向右，所以取 -rot 再转
    dirx, diry = -math.sin(rot), math.cos(rot)
    tents = ([(-0.14, 0.62, 0.04, 0.4), (-0.06, 0.74, 0.05, 2.0), (0.02, 0.66, 0.05, 1.0), (0.1, 0.5, 0.035, 2.8), (0.16, 0.36, 0.03, 0.2)] if detail == 2
             else [(-0.1, 0.66, 0.05, 2.0), (0.0, 0.7, 0.05, 1.0), (0.1, 0.5, 0.04, 2.8)] if detail == 1
             else [(-0.06, 0.64, 0.06, 2.0), (0.08, 0.56, 0.06, 1.0)])
    for o, L, amp, ph in tents:
        sx = mx + o * math.cos(rot)
        sy = my + o * math.sin(rot)
        w0, w1 = (0.04, 0.018) if detail else (0.1, 0.08)
        if abs(o) < 0.03 and detail:
            w0, w1 = 0.08, 0.035   # 口腕
        curve(cv, box, tentacle(sx, sy, L, amp, 1.0, ph, ang=-rot), w0, w1, mincell=1 if detail else 2)
    red_slash(cv, box, detail, "bottom")


# ---------------------------------------------------------------- 雪山修正

def p2(cv, box, detail):
    """三角本身就是山：实心雪冠 + 锯齿雪线、左下小峰细线、风雪横划"""
    frame(cv, box, detail)
    # 雪冠：顶点到锯齿雪线
    ys = 0.34 if detail else 0.42
    hw = (ys - A[1]) / (BL[1] - A[1]) * (BR[0] - A[0])
    zig = [(0.5 - hw, ys)]
    n = 5 if detail else 3
    for i in range(1, n):
        x = 0.5 - hw + 2 * hw * i / n
        zig.append((x, ys + (0.07 if i % 2 else -0.0)))
    zig.append((0.5 + hw, ys))
    cv.poly(box, [A] + zig[::-1])
    if detail:
        # 第二座小峰（左下，细线）+ 一道山脊
        cv.line(box, (0.2, 0.84), (0.36, 0.58), 0.035)
        cv.line(box, (0.36, 0.58), (0.5, 0.84), 0.035)
        cv.line(box, (0.56, 0.5), (0.66, 0.66), 0.03)
    if detail == 2:
        for i in range(3):
            cv.line(box, (0.0, 0.5 + i * 0.07), (0.13 - i * 0.025, 0.5 + i * 0.07), 0.03)
    red_slash(cv, box, detail, "top")


def lockup(cv, th, glyph, sz):
    """D1 字标组合（同 v2）：280 = 字形 + 「XX」行动 #1 + 英文代号；88 / 52 = 只留字形"""
    if sz == 280:
        glyph(cv, (0.2, 0.0, 0.6), 2)
        cv.text((0, 0, 1), 0.2, 0.47, "#1", 0.06, F_LAT, anchor="rs")
        cn = th["cn"]
        cv.text((0, 0, 1), 0.06, 0.64, "「", 0.13, F_HEAVY)
        cv.text((0, 0, 1), 0.17, 0.64, cn, 0.15, F_HEAVY)
        w = cv.text_w((0, 0, 1), cn, 0.15, F_HEAVY)
        cv.text((0, 0, 1), 0.17 + w, 0.70, "」", 0.13, F_HEAVY)
        cv.text((0, 0, 1), 0.17 + w + 0.1, 0.645, "行动", 0.065, F_HEAVY)
        cv.text((0, 0, 1), 0.94, 0.66, "#1", 0.06, F_LAT, col="r", anchor="ra")
        cv.text((0, 0, 1), 0.5, 0.97, th["en"], 0.125, F_LAT, anchor="ms")
        cv.rect((0, 0, 1), 0.0, 0.905, 1.0, 0.918, cut=True)
    elif sz == 88:
        glyph(cv, (0.04, 0.02, 0.92), 1)
    else:
        glyph(cv, (0.0, 0.0, 1.0), 0)


def v2_old(motif):
    return lambda cv, box, detail: V2.d1_glyph(cv, box, motif, detail)


def main(out):
    os.makedirs(os.path.join(out, "px"), exist_ok=True)
    deep, sami = THEMES["deep_sea"], THEMES["sami"]
    cols = [("J1 伞顶", deep, j1), ("J2 负形", deep, j2), ("J3 斜游", deep, j3),
            ("P2 雪山（修正）", sami, p2), ("v2 旧水母（对照）", deep, v2_old("jelly")), ("v2 旧雪山（对照）", sami, v2_old("peak"))]
    rows = [280, 88, 52]
    font = ImageFont.truetype(F_SHEET, 18)
    cw = CELLS[280] * PX + 24 + 16
    rh = [CELLS[s] * PX + 24 + 12 for s in rows]
    left, top = 90, 40
    sh = Image.new("RGB", (left + cw * len(cols), top + sum(rh)), (10, 10, 12))
    dr = ImageDraw.Draw(sh)
    for ci, (nm, th, g) in enumerate(cols):
        x = left + ci * cw
        dr.text((x + 4, 10), nm, fill=(238, 238, 240) if ci < 4 else (120, 120, 128), font=font)
        y = top
        for ri, sz in enumerate(rows):
            cv = Canvas(CELLS[sz])
            lockup(cv, th, g, sz)
            im = cv.cells(th["acc"])
            if ci < 4:
                im.save(os.path.join(out, "px", "%s_%d.png" % (nm.split()[0], sz)))
            t = V2.tile(im, BG if sz == 280 else th["card"], CELLS[sz] * PX + 24)
            sh.paste(t, (x + (cw - 16 - t.width) // 2, y))
            y += rh[ri]
        if ci == 3:
            dr.line([(x + cw - 8, 0), (x + cw - 8, sh.height)], fill=RED, width=3)
    y = top
    for ri, sz in enumerate(rows):
        dr.text((10, y + 10), str(sz), fill=(160, 160, 168), font=font)
        y += rh[ri]
    sh.save(os.path.join(out, "sheet.png"))
    print("sheet", sh.size)


if __name__ == "__main__":
    main(sys.argv[1])
