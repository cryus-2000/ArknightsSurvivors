"""危机合约赛季徽记 D1-a 加层次（docs/425 §12.18，12-04 用户「能不能再稍微堆叠有点设计？但是不要为了堆叠而堆叠」）。

  python tools/imagegen/contract_emblem_v5.py <输出目录>

底稿 = v4 的 a 弯垂（水月）/ v3 的 P2（萨米），原样不动；每个方案只加一层，层用「淡一档」的主题色（主题色压暗 55%），
大三角水印再暗一档（压暗 82%），取格时叠放顺序：水印 < 淡层 < 主题色 < 红。
  L1 错位纵深：右腰与右段底边后面错开一道淡色副本——原作铅封 / 起源的多层描边，给三角厚度；52 格去掉。
  L2 内弧 + 出框：伞盖里一道细内弧（伞的厚度，呼应渊默的内旋），左底角细线向外、右腰向下各延出框一截（原作笔画出框的不对称）；
     萨米 = 雪冠里一道平行于雪线的细缝 + 同样的出框细线。52 格只留出框细线。
  L3 水中阴影：触须后面一层淡色错位阴影（水里的纵深），280 另加一枚很暗、只描边、放大出框的大三角水印（原作界面的大三角水印）；
     萨米 = 风雪横划与小峰的淡色阴影。52 格去掉。
输出 sheet.png（列 = 水月 a 原样 / L1 / L2 / L3 / 萨米 P2 原样 / L1 / L2 / L3；行 = 280 字标组合 / 88 / 52）、px/。
"""
import sys, os, math
import numpy as np
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import contract_emblem_v2 as V2
import contract_emblem_v3 as V3
import contract_emblem_v4 as V4
from contract_emblem_v2 import Canvas, THEMES, CELLS, F_SHEET, RED, BG, PX
from contract_emblem_v3 import curve, tentacle

A, BL, BR = (0.5, 0.05), (0.07, 0.84), (0.93, 0.84)
RIM = V4.RIM


def dark(c, k):
    return tuple(int(v * (1 - k)) for v in c)


class Layers:
    """一个尺寸的三张画布：主层（主题色 + 红）、淡层、水印层"""
    def __init__(self, n):
        self.cv, self.dim, self.wm = Canvas(n), Canvas(n), Canvas(n)

    def image(self, acc):
        n = self.cv.n
        def m(c, which):
            im = c.acc if which == "a" else c.red
            return np.asarray(im.resize((n, n), Image.BOX)) >= 128
        out = np.zeros((n, n, 4), np.uint8)
        out[m(self.wm, "a")] = (*dark(acc, 0.82), 255)
        out[m(self.dim, "a")] = (*dark(acc, 0.55), 255)
        out[m(self.cv, "a")] = (*acc, 255)
        out[m(self.cv, "r")] = (*RED, 255)
        return Image.fromarray(out, "RGBA")


def a_tents(detail):
    """v4 a 弯垂的触须参数（与 V4.va 同一组）"""
    if detail == 0:
        return [(0.42, 0.46, 0.05, 0.0), (0.58, 0.36, 0.05, math.pi)]
    if detail == 2:
        return [(0.34, 0.24, 0.03, 0.4), (0.42, 0.36, 0.04, 2.6), (0.5, 0.48, 0.05, 0.0), (0.58, 0.32, 0.04, 3.4), (0.66, 0.2, 0.03, 1.6)]
    return [(0.38, 0.28, 0.04, 2.6), (0.5, 0.46, 0.05, 0.0), (0.62, 0.24, 0.04, 3.4)]


def offset_frame(c, box, detail, o=(0.04, 0.035)):
    thick = 0.085 if detail else 0.13
    c.line(box, (A[0] + o[0], A[1] + o[1]), (BR[0] + o[0], BR[1] + o[1]), thick, mincell=2)
    c.line(box, (0.56 + o[0], 0.84 + o[1]), (BR[0] + 0.03 + o[0], 0.84 + o[1]), thick, mincell=2)


def out_lines(c, box, detail):
    """左底角细线向外、右腰顺势向下各延出一截"""
    w = 0.022 if detail else 0.06
    c.line(box, (BL[0] - 0.02, 0.84), (-0.12, 0.84), w, mincell=1)
    dx, dy = BR[0] - A[0], BR[1] - A[1]
    L = math.hypot(dx, dy)
    c.line(box, BR, (BR[0] + dx / L * 0.16, BR[1] + dy / L * 0.16), w, mincell=1)


def watermark(c, box):
    """大三角水印：只描边、放大 1.6 倍、出框裁掉（原作界面的大三角水印），压暗 82% 只当底纹"""
    s, cx, cy = 1.6, 0.5, 0.56
    p = [(cx + (x - 0.5) * s, cy + (y - 0.52) * s) for x, y in [A, BR, BL]]
    for i in range(3):
        c.line(box, p[i], p[(i + 1) % 3], 0.05)


# ---------------------------------------------------------------- 水月（a 弯垂 + 一层）

def deep(layer):
    def g(L, box, detail):
        cv = L.cv
        V4.va(cv, box, detail)
        if layer == 1 and detail:
            offset_frame(L.dim, box, detail)
        elif layer == 2:
            if detail:
                pts = [(0.5 + 0.14 * math.cos(t), RIM + 0.14 * math.sin(t)) for t in [math.radians(205 + 130 * j / 20) for j in range(21)]]
                curve(cv, box, pts, 0.022, 0.022, cut=True)
            out_lines(cv, box, detail)
        elif layer == 3 and detail:
            for x, Lh, amp, ph in a_tents(detail):
                curve(L.dim, box, tentacle(x + 0.03, RIM + 0.02, Lh + 0.03, amp, 1.0, ph), 0.04, 0.02)
            if detail == 2:
                watermark(L.wm, box)
    return g


# ---------------------------------------------------------------- 萨米（P2 + 同一套手法）

def sami(layer):
    def g(L, box, detail):
        cv = L.cv
        V3.p2(cv, box, detail)
        if layer == 1 and detail:
            offset_frame(L.dim, box, detail)
        elif layer == 2:
            if detail:
                cv.line(box, (0.4, 0.3), (0.6, 0.3), 0.022, cut=True)   # 雪冠里一道平行雪线的细缝
            out_lines(cv, box, detail)
        elif layer == 3 and detail:
            o = (0.03, 0.025)
            L.dim.line(box, (0.2 + o[0], 0.84 + o[1]), (0.36 + o[0], 0.58 + o[1]), 0.035)
            L.dim.line(box, (0.36 + o[0], 0.58 + o[1]), (0.5 + o[0], 0.84 + o[1]), 0.035)
            if detail == 2:
                for i in range(3):
                    L.dim.line(box, (0.02 + o[0], 0.5 + i * 0.07 + o[1]), (0.15 - i * 0.025 + o[0], 0.5 + i * 0.07 + o[1]), 0.03)
                watermark(L.wm, box)
    return g


def main(out):
    os.makedirs(os.path.join(out, "px"), exist_ok=True)
    D, S = THEMES["deep_sea"], THEMES["sami"]
    cols = [("a 原样", D, deep(0), "deep_a"), ("L1 错位纵深", D, deep(1), "deep_L1"), ("L2 内弧 + 出框", D, deep(2), "deep_L2"), ("L3 水中阴影", D, deep(3), "deep_L3"),
            ("萨米 P2 原样", S, sami(0), "sami_p2"), ("萨米 L1", S, sami(1), "sami_L1"), ("萨米 L2", S, sami(2), "sami_L2"), ("萨米 L3", S, sami(3), "sami_L3")]
    rows = [280, 88, 52]
    font = ImageFont.truetype(F_SHEET, 18)
    cw = CELLS[280] * PX + 24 + 16
    rh = [CELLS[s] * PX + 24 + 12 for s in rows]
    left, top = 60, 40
    sh = Image.new("RGB", (left + cw * len(cols), top + sum(rh)), (10, 10, 12))
    dr = ImageDraw.Draw(sh)
    for ci, (nm, th, g, key) in enumerate(cols):
        x = left + ci * cw
        dr.text((x + 4, 10), nm, fill=(150, 150, 158) if ci in (0, 4) else (238, 238, 240), font=font)
        y = top
        for ri, sz in enumerate(rows):
            L = Layers(CELLS[sz])
            V3.lockup(L.cv, th, lambda cv, box, detail, g=g, L=L: g(L, box, detail), sz)
            im = L.image(th["acc"])
            im.save(os.path.join(out, "px", "%s_%d.png" % (key, sz)))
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
