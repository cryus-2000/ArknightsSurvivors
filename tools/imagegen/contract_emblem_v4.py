"""危机合约赛季徽记 D1 · 只改触须的三个变体（docs/425 §12.17，12-04 用户「原本的三角形设计我挺喜欢的…下面那几个须，垂直的有点丑」）。

  python tools/imagegen/contract_emblem_v4.py <输出目录>

v2 D1 水月版的三角、伞盖（含镂刻横线）、红斜劈、#1、字标全部原样（直接调 v2 的画法，只把母题设成「只要伞盖」），只重画触须：
  a 弯垂：五根 S 形弯触须，长短不一，中间最长穿过底边断口；
  b 飘散：触须向两侧张开、末端回卷，像在水里漂；
  c 少而长：两三根从断口垂出框外，由粗渐细，末端断成两三个点。
52 格（26 格）简化：a / b 两根粗弯须，c 一根长须 + 末端一点。萨米用 v3 的 P2 修正版。
输出 sheet.png（列 = v2 原版 / a / b / c / 萨米 P2；行 = 280 字标组合 / 88 / 52）、px/。
"""
import sys, os, math
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import contract_emblem_v2 as V2
import contract_emblem_v3 as V3
from contract_emblem_v2 import Canvas, THEMES, CELLS, F_SHEET, RED, BG, PX
from contract_emblem_v3 import curve, tentacle

RIM = 0.52   # v2 伞盖底边


def base(cv, box, detail):
    """v2 D1 原样，但不画触须：借 v2 的画法画一个「没有母题」的三角，再补伞盖 + 镂刻横线（红斜劈 v2 已画，红色在取格时压在白上）"""
    V2.d1_glyph(cv, box, "none", detail)
    cv.dome(box, 0.5, RIM, 0.2 if detail else 0.24)
    if detail:
        cv.rect(box, 0.28, 0.42, 0.72, 0.45 if detail == 2 else 0.465, cut=True)


def dots(cv, box, pts, n, gap, r):
    """沿曲线末端方向续出 n 个点"""
    (x1, y1), (x2, y2) = pts[-2], pts[-1]
    L = math.hypot(x2 - x1, y2 - y1) or 1.0
    ux, uy = (x2 - x1) / L, (y2 - y1) / L
    for i in range(1, n + 1):
        cx, cy = x2 + ux * gap * i, y2 + uy * gap * i
        cv.rect(box, cx - r, cy - r, cx + r, cy + r)


def va(cv, box, detail):
    base(cv, box, detail)
    if detail == 0:
        for x, L, ph in [(0.42, 0.46, 0.0), (0.58, 0.36, math.pi)]:
            curve(cv, box, tentacle(x, RIM, L, 0.05, 1.0, ph), 0.1, 0.08, mincell=2)
        return
    tents = [(0.34, 0.24, 0.03, 0.4), (0.42, 0.36, 0.04, 2.6), (0.5, 0.48, 0.05, 0.0), (0.58, 0.32, 0.04, 3.4), (0.66, 0.2, 0.03, 1.6)] if detail == 2 \
        else [(0.38, 0.28, 0.04, 2.6), (0.5, 0.46, 0.05, 0.0), (0.62, 0.24, 0.04, 3.4)]
    for x, L, amp, ph in tents:
        curve(cv, box, tentacle(x, RIM, L, amp, 1.0, ph), 0.04, 0.02)


def vb(cv, box, detail):
    base(cv, box, detail)
    if detail == 0:
        for x, ang in [(0.4, -0.45), (0.6, 0.45)]:
            curve(cv, box, tentacle(x, RIM, 0.4, 0.05, 0.8, 0.0 if ang < 0 else math.pi, ang=ang), 0.1, 0.08, mincell=2)
        return
    tents = [(0.33, 0.26, -0.75, 0.03), (0.4, 0.36, -0.4, 0.04), (0.5, 0.44, 0.05, 0.04), (0.6, 0.34, 0.45, 0.04), (0.67, 0.24, 0.8, 0.03)] if detail == 2 \
        else [(0.36, 0.3, -0.6, 0.04), (0.5, 0.42, 0.05, 0.04), (0.64, 0.3, 0.6, 0.04)]
    for x, L, ang, amp in tents:
        # 末端回卷：相位让尾巴朝中线弯回来
        ph = 0.0 if ang < 0 else math.pi
        curve(cv, box, tentacle(x, RIM, L, amp, 0.75, ph, ang=ang), 0.04, 0.018)


def vc(cv, box, detail):
    base(cv, box, detail)
    if detail == 0:
        pts = tentacle(0.48, RIM, 0.42, 0.04, 0.6, 0.0)
        curve(cv, box, pts, 0.11, 0.08, mincell=2)
        dots(cv, box, pts, 1, 0.1, 0.045)
        return
    tents = [(0.45, 0.38, 0.035, 0.0, 2), (0.53, 0.43, 0.04, 2.4, 2), (0.61, 0.28, 0.03, 1.2, 0)] if detail == 2 \
        else [(0.46, 0.46, 0.04, 0.0, 2), (0.55, 0.52, 0.04, 2.4, 1)]
    for x, L, amp, ph, nd in tents:
        pts = tentacle(x, RIM, L, amp, 0.7, ph)
        curve(cv, box, pts, 0.06 if detail == 2 else 0.07, 0.016)
        if nd:
            dots(cv, box, pts, nd, 0.035 if detail == 2 else 0.06, 0.013 if detail == 2 else 0.02)


def v2_orig(cv, box, detail):
    V2.d1_glyph(cv, box, "jelly", detail)


def main(out):
    os.makedirs(os.path.join(out, "px"), exist_ok=True)
    deep, sami = THEMES["deep_sea"], THEMES["sami"]
    cols = [("v2 原版", deep, v2_orig), ("a 弯垂", deep, va), ("b 飘散", deep, vb), ("c 少而长", deep, vc), ("萨米 P2（v3 修正）", sami, V3.p2)]
    rows = [280, 88, 52]
    font = ImageFont.truetype(F_SHEET, 18)
    cw = CELLS[280] * PX + 24 + 16
    rh = [CELLS[s] * PX + 24 + 12 for s in rows]
    left, top = 60, 40
    sh = Image.new("RGB", (left + cw * len(cols), top + sum(rh)), (10, 10, 12))
    dr = ImageDraw.Draw(sh)
    for ci, (nm, th, g) in enumerate(cols):
        x = left + ci * cw
        dr.text((x + 4, 10), nm, fill=(238, 238, 240) if 0 < ci < 4 else (150, 150, 158), font=font)
        y = top
        for ri, sz in enumerate(rows):
            cv = Canvas(CELLS[sz])
            V3.lockup(cv, th, g, sz)
            im = cv.cells(th["acc"])
            im.save(os.path.join(out, "px", "%s_%d.png" % (["v2", "a", "b", "c", "sami_p2"][ci], sz)))
            t = V2.tile(im, BG if sz == 280 else th["card"], CELLS[sz] * PX + 24)
            sh.paste(t, (x + (cw - 16 - t.width) // 2, y))
            y += rh[ri]
        if ci in (0, 3):
            dr.line([(x + cw - 8, 0), (x + cw - 8, sh.height)], fill=RED, width=3)
    y = top
    for ri, sz in enumerate(rows):
        dr.text((10, y + 10), str(sz), fill=(160, 160, 168), font=font)
        y += rh[ri]
    sh.save(os.path.join(out, "sheet.png"))
    print("sheet", sh.size)


if __name__ == "__main__":
    main(sys.argv[1])
