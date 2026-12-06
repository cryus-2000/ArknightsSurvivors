"""危机合约赛季徽记 L1 → 三层交错（docs/425 §12.20，12-04 用户选 L1 后「去试试看」原作那种三层交错）。

  python tools/imagegen/contract_emblem_v6.py <输出目录>

三层粗细分明：中层 = L1 主体三角（最粗）+ 错位纵深；内层 = 主题图案（中等粗）；外层 = 1 格细描线。
交错：每个部件是一张独立遮罩 + 一个 z；合成时按 z 从低到高铺，高层部件在比它低、且不属于同组的部件上
「挖 1 格缝」（只挖紧贴它的一圈），于是交叉处读成「压过去」，被压的线两侧各断 1 格。同一条线可以分段给不同 z，
做出「上、下、上」轮流压线。
  水月：外层声呐弧（局内 HUD 声呐，本作自有元素，不是原作）——出三角那段在三角后面、进三角那段压在触须前面，有断口；
        内层弯垂触须 + 深蓝之树的枝根（PRTS 深蓝之树 / 事件：「一棵大树拔地而起」「如同根茎般的触须」）从底边分叉长出、
        与触须轮流上下交错后穿出底边；红点缀 = 红斜劈，另出一版换成一点灯火（水月的灯火）。
  萨米：外层风雪线（PRTS 区域页眉「风雪蔽目」）从山后掠过、进山的那段断开；内层利刃（PRTS「“邪魔的利刃”」/ 关卡「利刃所指」，
        本作萨米 Boss 也叫利刃）从山峰后面斜穿出来、压在山脚前。
52 格去掉外层；88 格外层减量。输出 sheet.png（L1 原样并排）、zoom.png（280 交错处 4 像素一格 = 对照图的 2 倍）、px/。
"""
import sys, os, math
import numpy as np
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import contract_emblem_v2 as V2
import contract_emblem_v3 as V3
from contract_emblem_v2 import Canvas, THEMES, CELLS, F_SHEET, RED, BG, PX
from contract_emblem_v3 import curve, tentacle

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
L1_PX = os.path.join(ROOT, "Claude outputs", "contract_emblem_v5_1204", "px")
A, BL, BR = (0.5, 0.05), (0.07, 0.84), (0.93, 0.84)
RIM = 0.52


def dark(c, k):
    return tuple(int(v * (1 - k)) for v in c)


def in_tri(x, y):
    if y < A[1] or y > BL[1]:
        return False
    hw = (y - A[1]) / (BL[1] - A[1]) * (BR[0] - A[0])
    return abs(x - 0.5) <= hw


class Pieces:
    """一个尺寸的全部部件：[z, 组, 色键, 画布, 阈值, 能被挖缝]；色键 a 主题色 / d 淡一档 / r 红（画布红遮罩恒为红）"""
    def __init__(self, n):
        self.n = n
        self.items = []

    def new(self, z, group, col="a", thresh=128, gappable=True):
        cv = Canvas(self.n)
        self.items.append([z, group, col, cv, thresh, gappable])
        return cv

    def image(self, acc):
        n = self.n
        cols = {"a": acc, "d": dark(acc, 0.55), "r": RED}
        out = np.zeros((n, n, 4), np.uint8)
        zbuf = np.full((n, n), -1e9)
        gbuf = np.full((n, n), "", object)
        gap_ok = np.zeros((n, n), bool)
        for z, grp, col, cv, th, gp in sorted(self.items, key=lambda it: it[0]):
            ma = np.asarray(cv.acc.resize((n, n), Image.BOX)) >= th
            mr = np.asarray(cv.red.resize((n, n), Image.BOX)) >= th
            m = ma | mr
            if not m.any():
                continue
            # 1 格缝：紧贴本部件一圈、属于更低且不同组的已铺格子清掉
            halo = np.zeros_like(m)
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    halo |= np.roll(np.roll(m, dy, 0), dx, 1)
            halo &= ~m
            cut = halo & (zbuf < z) & (gbuf != grp) & gap_ok & (out[..., 3] > 0)
            out[cut] = 0
            zbuf[cut] = -1e9
            c = cols["r"] if col == "r" else cols[col]
            out[ma] = (*c, 255)
            out[mr] = (*RED, 255)
            zbuf[m] = z
            gbuf[m] = grp
            gap_ok[m] = gp
        return Image.fromarray(out, "RGBA")


# ---------------------------------------------------------------- 公用：L1 中层

def frame_l1(P, box, detail, peak=False):
    """中层：v2 D1 三角框（不含红）+ L1 错位纵深淡层；peak = 萨米雪冠 / 小峰"""
    cv = P.new(1.0, "mid")
    V2.d1_glyph(cv, box, "none", detail)
    cv.red = Image.new("L", (cv.W, cv.W), 0)   # 红斜劈另作一个部件
    cv.dr = ImageDraw.Draw(cv.red)
    if peak:
        ys = 0.34 if detail else 0.42
        hw = (ys - A[1]) / (BL[1] - A[1]) * (BR[0] - A[0])
        n = 5 if detail else 3
        zig = [(0.5 - hw, ys)] + [(0.5 - hw + 2 * hw * i / n, ys + (0.07 if i % 2 else 0.0)) for i in range(1, n)] + [(0.5 + hw, ys)]
        cv.poly(box, [A] + zig[::-1])
    if detail:
        d = P.new(0.2, "depth", "d", gappable=False)
        o = (0.04, 0.035)
        thick = 0.085
        d.line(box, (A[0] + o[0], A[1] + o[1]), (BR[0] + o[0], BR[1] + o[1]), thick, mincell=2)
        d.line(box, (0.56 + o[0], 0.84 + o[1]), (BR[0] + 0.03 + o[0], 0.84 + o[1]), thick, mincell=2)
    return cv


def red_slash(P, box, detail, z=4.0):
    P.new(z, "red", "r").line(box, (0.56, 0.22), (0.98, 0.0), 0.07 if detail else 0.11, col="r", mincell=2)


def lamp(P, box, detail, z=4.0):
    """一点灯火：伞盖上方的小火苗（红），52 格只留一个点"""
    cv = P.new(z, "red", "r")
    cx, cy = 0.5, 0.235 if detail else 0.24
    h = 0.15 if detail else 0.16
    w = 0.048 if detail else 0.06
    # 水滴：下半圆 + 尖顶三角
    r = w
    by = cy + h * 0.5 - r
    cv.poly(box, [(cx + r * math.cos(t), by + r * math.sin(t)) for t in [math.pi * i / 16 for i in range(17)]], col="r")
    cv.poly(box, [(cx - r, by), (cx - r * 0.4, by - h * 0.3), (cx, cy - h * 0.5), (cx + r * 0.6, by - h * 0.25), (cx + r, by)], col="r")
    if detail == 2:   # 焰心镂空一点
        cv.rect(box, cx - 0.012, by - 0.01, cx + 0.012, by + 0.02, col="r", cut=True)


def chunks(pts, zf):
    """把一条折线按点分段，相邻同 z 合并：返回 [(z, 子折线)]"""
    out = []
    for i in range(len(pts) - 1):
        z = zf(pts[i], pts[i + 1])
        if out and out[-1][0] == z:
            out[-1][1].append(pts[i + 1])
        else:
            out.append([z, [pts[i], pts[i + 1]]])
    return out


# ---------------------------------------------------------------- 水月

def a_tents(detail):
    if detail == 0:
        return [(0.42, 0.46, 0.05, 0.0), (0.58, 0.36, 0.05, math.pi)]
    if detail == 2:
        return [(0.34, 0.24, 0.03, 0.4), (0.42, 0.36, 0.04, 2.6), (0.5, 0.48, 0.05, 0.0), (0.58, 0.32, 0.04, 3.4), (0.66, 0.2, 0.03, 1.6)]
    return [(0.38, 0.28, 0.04, 2.6), (0.5, 0.46, 0.05, 0.0), (0.62, 0.24, 0.04, 3.4)]


def jelly(P, box, detail):
    """内层主体：伞盖（含镂刻横线）+ 弯垂触须，同一组不互挖"""
    cv = P.new(2.0, "jelly")
    cv.dome(box, 0.5, RIM, 0.2 if detail else 0.24)
    if detail:
        cv.rect(box, 0.28, 0.42, 0.72, 0.45 if detail == 2 else 0.465, cut=True)
    for x, L, amp, ph in a_tents(detail):
        if detail == 0:
            curve(cv, box, tentacle(x, RIM, L, amp, 1.0, ph), 0.1, 0.08, mincell=2)
        else:
            curve(cv, box, tentacle(x, RIM, L, amp, 1.0, ph), 0.04, 0.02)


def root_path(x0, y0, x1, y1, bend, k=16):
    """底边起点到终点的一根弯根（二次曲线）"""
    mx, my = (x0 + x1) / 2 + bend, (y0 + y1) / 2
    return [((1 - t) ** 2 * x0 + 2 * (1 - t) * t * mx + t * t * x1, (1 - t) ** 2 * y0 + 2 * (1 - t) * t * my + t * t * y1) for t in [i / k for i in range(k + 1)]]


def roots(P, box, detail, dense):
    """深蓝之树的枝根：从底边分叉，向内向上缠进触须之间，再向下穿出底边。
    与触须交错：按根所在的横向区间（触须之间）轮流 z = 2.5 / 1.5（上、下、上）；穿底边那段压在三角上（z 2.5）"""
    tx = [t[0] for t in a_tents(detail)]
    bounds = [(tx[i] + tx[i + 1]) / 2 for i in range(len(tx) - 1)]

    def zf(p, q):
        x = (p[0] + q[0]) / 2
        y = (p[1] + q[1]) / 2
        if y > 0.8:
            return 2.5
        k = sum(1 for b in bounds if x > b)
        return 2.5 if k % 2 == 0 else 1.5

    # 每根枝根从底边下方近乎竖直地穿过底边（压在底边上），在三角里向内弯、穿过两根触须（压一根、被一根压），
    # 底边下方分一叉；底边只在穿过处断 1 格缝
    if detail == 0:
        specs = [((0.3, 1.0), (0.3, 0.84), 0.0), ((0.7, 1.0), (0.7, 0.84), 0.0)]
        w0, w1 = 0.07, 0.07
    elif not dense:
        specs = [((0.3, 0.99), (0.47, 0.62), -0.1), ((0.7, 0.99), (0.53, 0.62), 0.1),
                 ((0.3, 0.92), (0.2, 1.0), 0.0), ((0.7, 0.92), (0.8, 1.0), 0.0)]
        w0, w1 = 0.028, 0.016
    else:
        specs = [((0.27, 0.99), (0.47, 0.6), -0.12), ((0.73, 0.99), (0.53, 0.6), 0.12),
                 ((0.27, 0.92), (0.17, 1.0), 0.0), ((0.73, 0.92), (0.83, 1.0), 0.0),
                 ((0.4, 1.0), (0.555, 0.7), -0.06), ((0.6, 1.0), (0.445, 0.7), 0.06)]
        w0, w1 = 0.026, 0.016
    if detail == 1:
        specs = specs[:2]
        w0, w1 = 0.045, 0.03
    for (x0, y0), (x1, y1), bend in specs:
        pts = root_path(x0, y0, x1, y1, bend)
        for z, seg in chunks(pts, zf):
            curve(P.new(z, "root", thresh=110), box, seg, w0, w1, mincell=1)


def sonar(P, box, detail, dense):
    """外层声呐弧：1 格细线、有断口；三角外那段在三角后面（z 0.5），进三角那段压在触须 / 枝根前面（z 3）"""
    if detail == 0:
        return
    # 弧心在伞盖：侧面从三角后面绕出，底下一段压过垂出底边的触须 / 枝根
    if detail == 1:
        arcs = [((0.5, 0.5), 0.47, -20, 200, [(60, 120)])]
    elif not dense:
        arcs = [((0.5, 0.5), 0.47, -22, 202, [(8, 14), (64, 70), (110, 116), (166, 172)]),
                ((0.5, 0.5), 0.55, -32, 8, []), ((0.5, 0.5), 0.55, 172, 212, [])]
    else:
        arcs = [((0.5, 0.5), 0.4, -26, 44, [(10, 16)]), ((0.5, 0.5), 0.4, 136, 206, [(164, 170)]),
                ((0.5, 0.5), 0.47, -22, 202, [(30, 36), (84, 96), (144, 150)]),
                ((0.5, 0.5), 0.55, -32, 8, []), ((0.5, 0.5), 0.55, 172, 212, [])]
    def zf(p, q):
        x, y = (p[0] + q[0]) / 2, (p[1] + q[1]) / 2
        return 3.0 if (y > 0.86 or in_tri(x, y)) else 0.5   # 三角外在后，底边以下压在触须 / 枝根前

    for (cx, cy), r, a0, a1, gaps in arcs:
        segs, cur = [], []
        for i in range(int((a1 - a0) / 2) + 1):
            a = a0 + i * 2
            if any(g0 <= a <= g1 for g0, g1 in gaps):
                if len(cur) > 1:
                    segs.append(cur)
                cur = []
                continue
            cur.append((cx + r * math.cos(math.radians(a)), cy + r * math.sin(math.radians(a))))
        if len(cur) > 1:
            segs.append(cur)
        for s in segs:
            for z, seg in chunks(s, zf):
                for i in range(len(seg) - 1):
                    P.new(z, "sonar", thresh=70).line(box, seg[i], seg[i + 1], 0.006, mincell=1)


def deep(dense, red="slash"):
    def g(P, box, detail):
        frame_l1(P, box, detail)
        jelly(P, box, detail)
        roots(P, box, detail, dense)
        sonar(P, box, detail, dense)
        (lamp if red == "lamp" else red_slash)(P, box, detail)
    return g


# ---------------------------------------------------------------- 萨米

def snow_lines(P, box, detail, dense):
    """外层风雪线：斜向细线从山后掠过——三角外露出（z 0.5，被三角压出缝），进三角的那段断开不画"""
    if detail == 0:
        return
    if detail == 1:
        lines = [((-0.06, 0.44), (0.3, 0.56)), ((0.66, 0.62), (1.06, 0.74))]
    elif not dense:
        lines = [((-0.1, 0.4), (0.4, 0.56)), ((0.58, 0.58), (1.08, 0.74)), ((-0.08, 0.6), (0.24, 0.7)), ((0.7, 0.3), (1.06, 0.42))]
    else:
        lines = [((-0.1, 0.34), (0.42, 0.5)), ((-0.1, 0.48), (0.3, 0.6)), ((-0.08, 0.64), (0.2, 0.72)), ((0.6, 0.22), (1.08, 0.36)),
                 ((0.62, 0.5), (1.08, 0.64)), ((0.74, 0.7), (1.06, 0.8)), ((-0.06, 0.88), (0.36, 0.98))]
    for (x0, y0), (x1, y1) in lines:
        k = 40
        cur = []
        for i in range(k + 1):
            t = i / k
            p = (x0 + (x1 - x0) * t, y0 + (y1 - y0) * t)
            if in_tri(*p) or (i % 13 in (11, 12)):   # 进山断开 + 风里的小断口
                if len(cur) > 1:
                    P.new(0.5, "snow", thresh=70).line(box, cur[0], cur[-1], 0.006, mincell=1)
                cur = []
            else:
                cur.append(p)
        if len(cur) > 1:
            P.new(0.5, "snow", thresh=70).line(box, cur[0], cur[-1], 0.006, mincell=1)


def small_peak(P, box, detail):
    """内层：左下小峰两道细线 + 一道山脊（P2 原样）"""
    if not detail:
        return
    cv = P.new(1.6, "peak2")
    cv.line(box, (0.2, 0.84), (0.36, 0.58), 0.035)
    cv.line(box, (0.36, 0.58), (0.5, 0.84), 0.035)
    cv.line(box, (0.56, 0.5), (0.66, 0.66), 0.03)


def blade(P, box, detail, alt):
    """利刃（红）：刀柄与护手在右上框外，刀身从山峰后面斜穿下来、下半截压在山脚前（上、下、上：后 → 前）"""
    if not alt:
        h, tip = (0.82, 0.06), (0.3, 0.98)
    else:
        h, tip = (0.9, 0.12), (0.2, 0.9)
    dx, dy = tip[0] - h[0], tip[1] - h[1]
    L = math.hypot(dx, dy)
    ux, uy = dx / L, dy / L
    nx, ny = -uy, ux
    w = 0.05 if detail else 0.08
    k = 24
    pts = [(h[0] + dx * i / k, h[1] + dy * i / k) for i in range(k + 1)]
    for i in range(k):
        (x0, y0), (x1, y1) = pts[i], pts[i + 1]
        my = (y0 + y1) / 2
        z = 0.8 if my < (0.5 if not alt else 0.44) else 3.0   # 上半截在山后、下半截压在山脚前
        s0 = 1.0 - 0.75 * (i / k) ** 2
        s1 = 1.0 - 0.75 * ((i + 1) / k) ** 2
        cv = P.new(z, "blade", "r")
        cv.poly(box, [(x0 + nx * w * s0 / 2, y0 + ny * w * s0 / 2), (x1 + nx * w * s1 / 2, y1 + ny * w * s1 / 2),
                      (x1 - nx * w * s1 / 2, y1 - ny * w * s1 / 2), (x0 - nx * w * s0 / 2, y0 - ny * w * s0 / 2)], col="r")
    # 护手 + 柄（红，压在最上）
    g = P.new(4.0, "blade_h", "r")
    gw = 0.1 if detail else 0.14
    g.line(box, (h[0] + nx * gw / 2, h[1] + ny * gw / 2), (h[0] - nx * gw / 2, h[1] - ny * gw / 2), 0.03 if detail else 0.06, col="r", mincell=2 if detail == 0 else 1)
    g.line(box, h, (h[0] - ux * 0.08, h[1] - uy * 0.08), 0.03 if detail else 0.06, col="r", mincell=2 if detail == 0 else 1)


def sami(dense):
    def g(P, box, detail):
        frame_l1(P, box, detail, peak=True)
        small_peak(P, box, detail)
        snow_lines(P, box, detail, dense)
        blade(P, box, detail, dense)
    return g


# ---------------------------------------------------------------- 出图

def render(th, g, sz):
    P = Pieces(CELLS[sz])
    txt = P.new(5.0, "text", gappable=False)
    V3.lockup(txt, th, lambda cv, box, detail: g(P, box, detail), sz)
    return P.image(th["acc"])


def main(out):
    os.makedirs(os.path.join(out, "px"), exist_ok=True)
    D, S = THEMES["deep_sea"], THEMES["sami"]
    cols = [("水月 L1 原样", D, None, "deep_L1"), ("X1 声呐两弧 + 枝根", D, deep(False), "deep_X1"), ("X2 声呐三弧 + 枝根加密", D, deep(True), "deep_X2"),
            ("X1 · 灯火代红斜劈", D, deep(False, "lamp"), "deep_X1_lamp"),
            ("萨米 L1 原样", S, None, "sami_L1"), ("X1 风雪四道 + 利刃", S, sami(False), "sami_X1"), ("X2 风雪七道 + 利刃斜角", S, sami(True), "sami_X2")]
    rows = [280, 88, 52]
    font = ImageFont.truetype(F_SHEET, 18)
    cw = CELLS[280] * PX + 24 + 16
    rh = [CELLS[s] * PX + 24 + 12 for s in rows]
    left, top = 60, 40
    sh = Image.new("RGB", (left + cw * len(cols), top + sum(rh)), (10, 10, 12))
    dr = ImageDraw.Draw(sh)
    big = {}
    for ci, (nm, th, g, key) in enumerate(cols):
        x = left + ci * cw
        dr.text((x + 4, 10), nm, fill=(150, 150, 158) if g is None else (238, 238, 240), font=font)
        y = top
        for ri, sz in enumerate(rows):
            if g is None:
                im = Image.open(os.path.join(L1_PX, "%s_%d.png" % (key, sz))).convert("RGBA")
            else:
                im = render(th, g, sz)
                im.save(os.path.join(out, "px", "%s_%d.png" % (key, sz)))
                if sz == 280:
                    big[key] = (im, th)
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
    # 280 交错处放大：只取字形区（280 档 box = (0.2, 0, 0.6)），一格 4 像素
    Z = 4
    keys = list(big.keys())
    n = CELLS[280]
    g0, g1 = int(0.14 * n), int(0.86 * n)
    gw = (g1 - g0) * Z
    zs = Image.new("RGB", (len(keys) * (gw + 20) + 20, int(0.64 * n) * Z + 60), (10, 10, 12))
    zd = ImageDraw.Draw(zs)
    for i, k in enumerate(keys):
        im, th = big[k]
        crop = im.crop((g0, 0, g1, int(0.64 * n)))
        crop = crop.resize((crop.width * Z, crop.height * Z), Image.NEAREST)
        bgt = Image.new("RGB", crop.size, BG)
        bgt.paste(crop, (0, 0), crop)
        zs.paste(bgt, (20 + i * (gw + 20), 44))
        zd.text((20 + i * (gw + 20), 12), k + "（280 字形区，一格 4 像素）", fill=(238, 238, 240), font=font)
    zs.save(os.path.join(out, "zoom.png"))
    print("sheet", sh.size, "zoom", zs.size)


if __name__ == "__main__":
    main(sys.argv[1])
