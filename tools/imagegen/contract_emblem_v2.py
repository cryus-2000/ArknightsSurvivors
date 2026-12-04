"""危机合约赛季徽记 v2：参照板 + 两个方向的程序重画像素稿（docs/425 §12.15，12-04 用户「这些都没什么设计感」）。

  python tools/imagegen/contract_emblem_v2.py <输出目录>

参照：build/cc_ref/logo/（PRTS 下载的原作 20 个赛季标识，内部参照，不进 git / 包）。
两个方向（都不套「外框 + 居中图标」）：
  D1 断三角刻印：原作经典赛季的语言——母题长进三角的笔画里（不是放进框），一边粗一边三细线、底边断口、红色斜劈；
     280 = 字标组合（「潮汐」行动 + #1 + 英文代号，英文带一道镂刻横切）；88 / 52 = 只留字形。
  D2 作战番号牌：原作作战赛季的语言——大号「#1」+ 反白英文条 + 括号中文名 + 「///」红斜杠，左上一枚斜杠拼成的小字形。
母题：水月 = 水母（D1 伞盖 + 触须从三角底边垂下；D2 箭头伞盖 + 斜杠触须）；萨米 = 雪山（双峰 + 雪线；斜杠风雪）。
画法：每个尺寸按游戏里的格数（280 → 140、88 → 44、52 → 26 格）直接重画（8 倍超采样后按覆盖率 ≥ 0.5 取格），
笔画宽度按格数设下限、小尺寸自动减细节，所以 52 不是 280 缩出来的。白 → 主题色、红 → 合约红 #c8282d、其余透明。
输出：board.png（参照板 + 共性标注）、sheet.png（两个方向 × 水月 / 萨米 × 三种尺寸 + 签名灰）、px/*.png（一格一像素）。
"""
import sys, os, glob, re, math
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
REF = os.path.join(ROOT, "build", "cc_ref", "logo")
F_HEAVY = os.path.join(ROOT, "game", "fonts", "ui_heavy.ttf")
F_LAT = os.path.join(ROOT, "game", "fonts", "montserrat_bold.ttf")
F_SHEET = "C:/Windows/Fonts/msyh.ttc"
RED = (200, 40, 45)
THEMES = {
    "deep_sea": {"name": "水月", "cn": "潮汐", "en": "TIDEWATER", "acc": (96, 224, 232), "card": (12, 22, 28)},
    "sami": {"name": "萨米", "cn": "雪境", "en": "SNOWBOUND", "acc": (226, 238, 246), "card": (24, 28, 34)},
}
GREY = (160, 160, 168)
BG = (18, 18, 20)
PANEL = (28, 28, 32)
CELLS = {280: 140, 88: 44, 52: 26}
SS = 8   # 超采样
PX = 2   # 对照图里一格几像素（≈ 1280×720 观感）


class Canvas:
    def __init__(self, n):
        self.n = n
        self.W = n * SS
        self.acc = Image.new("L", (self.W, self.W), 0)
        self.red = Image.new("L", (self.W, self.W), 0)
        self.da = ImageDraw.Draw(self.acc)
        self.dr = ImageDraw.Draw(self.red)

    def P(self, box, x, y):
        bx, by, bs = box
        return ((bx + x * bs) * self.W, (by + y * bs) * self.W)

    def minw(self, box, w, cells):
        """笔画宽：归一宽度与「至少 cells 格」取大"""
        return max(w, cells / (self.n * box[2]))

    def poly(self, box, pts, col="a", cut=False):
        d = self.da if col == "a" else self.dr
        d.polygon([self.P(box, x, y) for x, y in pts], fill=0 if cut else 255)
        if cut and col == "a":
            self.dr.polygon([self.P(box, x, y) for x, y in pts], fill=0)

    def line(self, box, a, b, w, col="a", cut=False, mincell=1.0):
        w = self.minw(box, w, mincell)
        (x1, y1), (x2, y2) = a, b
        dx, dy = x2 - x1, y2 - y1
        L = math.hypot(dx, dy) or 1.0
        nx, ny = -dy / L * w / 2, dx / L * w / 2
        self.poly(box, [(x1 + nx, y1 + ny), (x2 + nx, y2 + ny), (x2 - nx, y2 - ny), (x1 - nx, y1 - ny)], col, cut)

    def rect(self, box, x0, y0, x1, y1, col="a", cut=False):
        self.poly(box, [(x0, y0), (x1, y0), (x1, y1), (x0, y1)], col, cut)

    def dome(self, box, cx, cy, r, col="a", cut=False):
        d = self.da if col == "a" else self.dr
        (x0, y0), (x1, y1) = self.P(box, cx - r, cy - r), self.P(box, cx + r, cy + r)
        d.pieslice([x0, y0, x1, y1], 180, 360, fill=0 if cut else 255)

    def text(self, box, x, y, s, size, font, col="a", anchor="la", cut=False):
        d = self.da if col == "a" else self.dr
        f = ImageFont.truetype(font, max(4, int(size * box[2] * self.W)))
        d.text(self.P(box, x, y), s, font=f, fill=0 if cut else 255, anchor=anchor)

    def text_w(self, box, s, size, font):
        f = ImageFont.truetype(font, max(4, int(size * box[2] * self.W)))
        return f.getlength(s) / (box[2] * self.W)

    def cells(self, acc_col, red_col=RED):
        a = np.asarray(self.acc.resize((self.n, self.n), Image.BOX)) >= 128
        r = np.asarray(self.red.resize((self.n, self.n), Image.BOX)) >= 128
        out = np.zeros((self.n, self.n, 4), np.uint8)
        out[a] = (*acc_col, 255)
        out[r] = (*red_col, 255)
        return Image.fromarray(out, "RGBA")


# ---------------------------------------------------------------- D1 断三角刻印

def d1_glyph(cv, box, motif, detail):
    """box 内画字形；detail 2 = 280、1 = 88、0 = 52"""
    A, BL, BR = (0.5, 0.05), (0.07, 0.84), (0.93, 0.84)
    thick = 0.085 if detail else 0.13
    # 右边粗笔
    cv.line(box, A, BR, thick, mincell=2)
    # 底边：右段粗、左段细，中间断口（水母中触须 / 雪山雪线穿过）
    cv.line(box, (0.56, 0.84), (BR[0] + 0.03, 0.84), thick, mincell=2)
    cv.line(box, (BL[0] - 0.02, 0.84), (0.40, 0.84), thick * (0.55 if detail else 1.0), mincell=2 if detail == 0 else 1)
    # 左边：三道细线（52 收成一道）
    k = 3 if detail == 2 else (2 if detail == 1 else 1)
    for i in range(k):
        o = i * 0.055
        cv.line(box, (A[0] - o * 0.35, A[1] + o * 0.9), (BL[0] + o * 0.55, BL[1]), 0.032 if detail else 0.11, mincell=1 if detail else 2)
    if motif == "jelly":
        # 伞盖（平底半圆，中间一道镂刻横线）
        cv.dome(box, 0.5, 0.52, 0.2 if detail else 0.24)
        if detail:
            cv.rect(box, 0.28, 0.42, 0.72, 0.45 if detail == 2 else 0.465, cut=True)
        # 触须：两侧短、中间一根穿过底边断口垂到框外
        xs = [0.38, 0.5, 0.62] if detail else [0.42, 0.58]
        for i, x in enumerate(xs):
            y1 = 0.99 if abs(x - 0.5) < 0.01 or (detail == 0 and i == 0) else 0.74
            cv.line(box, (x, 0.52), (x, y1), 0.04 if detail else 0.09, mincell=1 if detail else 2)
        if detail == 2:   # 三细线也从底边垂下，像触须
            for i in range(3):
                cv.line(box, (0.12 + i * 0.05, 0.84), (0.12 + i * 0.05, 0.9 + i * 0.03), 0.03)
    elif motif == "peak":   # motif = 其他（如 "none"）只画三角框与红斜劈（v4 换触须用）
        # 双峰：主峰实心 + 右侧小峰描边，中间一道斜雪线
        cv.poly(box, [(0.5, 0.26), (0.26 if detail else 0.24, 0.76), (0.74 if detail else 0.76, 0.76)])
        if detail:
            cv.line(box, (0.36, 0.56), (0.6, 0.48), 0.035, cut=True)
            cv.line(box, (0.66, 0.44), (0.84, 0.76), 0.035)
        if detail == 2:   # 三细线换成风雪横划
            for i in range(3):
                cv.line(box, (0.04, 0.5 + i * 0.07), (0.16 - i * 0.02, 0.5 + i * 0.07), 0.03)
    # 红色斜劈：从右上穿过粗边
    cv.line(box, (0.56, 0.22), (0.98, 0.0), 0.07 if detail else 0.11, col="r", mincell=2)


def d1(cv, th, motif, sz):
    if sz == 280:
        d1_glyph(cv, (0.2, 0.0, 0.6), motif, 2)
        cv.text((0, 0, 1), 0.2, 0.47, "#1", 0.06, F_LAT, anchor="rs")
        # 字标：「潮汐」行动 #1 / TIDEWATER（镂刻横切）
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
        d1_glyph(cv, (0.04, 0.02, 0.92), motif, 1)
    else:
        d1_glyph(cv, (0.0, 0.0, 1.0), motif, 0)


# ---------------------------------------------------------------- D2 作战番号牌

def d2_glyph(cv, box, motif, detail):
    w = 0.07 if detail else 0.12
    if motif == "jelly":
        # 伞盖 = 向上的实心箭头（下沿内凹）；触须 = 斜杠，右倾
        cv.poly(box, [(0.5, 0.06), (0.9, 0.46), (0.68, 0.46), (0.5, 0.34), (0.32, 0.46), (0.1, 0.46)])
        n = 4 if detail else 3
        for i in range(n):
            x = 0.22 + i * (0.56 / (n - 1))
            cv.line(box, (x, 0.54), (x + 0.16, 0.96 - (0.12 if i % 2 else 0)), w, mincell=1 if detail else 2)
    else:
        # 雪山 = 两道向上的 V（大 + 小）；风雪 = 斜杠
        cv.line(box, (0.06, 0.62), (0.4, 0.12), 0.11 if detail else 0.16, mincell=2)
        cv.line(box, (0.38, 0.12), (0.74, 0.62), 0.11 if detail else 0.16, mincell=2)
        cv.line(box, (0.52, 0.62), (0.72, 0.34), 0.07 if detail else 0.12, mincell=1)
        cv.line(box, (0.7, 0.34), (0.94, 0.62), 0.07 if detail else 0.12, mincell=1)
        n = 3
        for i in range(n):
            x = 0.2 + i * 0.26
            cv.line(box, (x, 0.74), (x + 0.12, 0.96), w, mincell=1 if detail else 2)


def d2(cv, th, motif, sz):
    if sz == 280:
        d2_glyph(cv, (0.02, 0.02, 0.4), motif, 1)
        cv.text((0, 0, 1), 0.46, 0.33, "#1", 0.34, F_LAT, anchor="ls")
        cv.text((0, 0, 1), 0.47, 0.42, "OPERATION", 0.07, F_LAT, anchor="ls")
        # 反白英文条（左上切角）
        cv.poly((0, 0, 1), [(0.06, 0.47), (0.98, 0.47), (0.98, 0.6), (0.02, 0.6), (0.02, 0.51)])
        cv.text((0, 0, 1), 0.06, 0.575, th["en"], 0.105, F_LAT, anchor="ls", cut=True)
        # 括号中文名 + 小字行动
        cv.text((0, 0, 1), 0.02, 0.66, "「", 0.16, F_HEAVY)
        cv.text((0, 0, 1), 0.14, 0.66, th["cn"], 0.25, F_HEAVY)
        w = cv.text_w((0, 0, 1), th["cn"], 0.25, F_HEAVY)
        cv.text((0, 0, 1), 0.14 + w, 0.8, "」", 0.16, F_HEAVY)
        cv.text((0, 0, 1), 0.14 + w + 0.08, 0.67, "行", 0.075, F_HEAVY)
        cv.text((0, 0, 1), 0.14 + w + 0.08, 0.75, "动", 0.075, F_HEAVY)
        for i in range(3):   # 「///」
            cv.line((0, 0, 1), (0.8 + i * 0.065, 0.97), (0.86 + i * 0.065, 0.84), 0.03, col="r")
    elif sz == 88:
        d2_glyph(cv, (0.0, 0.0, 0.78), motif, 1)
        cv.text((0, 0, 1), 0.99, 0.99, "#1", 0.36, F_LAT, anchor="rs")
        cv.rect((0, 0, 1), 0.6, 0.93, 0.99, 0.99, col="r")
    else:
        d2_glyph(cv, (0.0, 0.0, 1.0), motif, 0)
        cv.rect((0, 0, 1), 0.0, 0.9, 0.3, 1.0, col="r")


DIRS = [("D1", "断三角刻印", d1), ("D2", "作战番号牌", d2)]


def render(fn, th, motif, sz, acc):
    cv = Canvas(CELLS[sz])
    fn(cv, th, motif, sz)
    return cv.cells(acc)


def tile(img, bg, box):
    t = Image.new("RGB", (box, box), bg)
    big = img.resize((img.width * PX, img.height * PX), Image.NEAREST)
    t.paste(big, ((box - big.width) // 2, (box - big.height) // 2), big)
    return t


def sheet(out):
    rows = [(280, "主页 280"), (88, "抬头卡 88"), (52, "52"), (52, "签名 52 · 灰")]
    cols = []
    for dk, dn, fn in DIRS:
        for tk, th in THEMES.items():
            motif = "jelly" if tk == "deep_sea" else "peak"
            cards = []
            for ri, (sz, _) in enumerate(rows):
                grey = ri == 3
                im = render(fn, th, motif, sz, GREY if grey else th["acc"])
                im.save(os.path.join(out, "px", "%s_%s_%d%s.png" % (dk, tk, sz, "_grey" if grey else "")))
                bg = PANEL if grey else (BG if sz == 280 else th["card"])
                cards.append(tile(im, bg, CELLS[sz] * PX + 24))
            cols.append(("%s %s · %s" % (dk, dn, th["name"]), cards))
    font = ImageFont.truetype(F_SHEET, 18)
    cw = CELLS[280] * PX + 24 + 16
    rh = [CELLS[sz] * PX + 24 + 12 for sz, _ in rows]
    left, top = 130, 40
    sh = Image.new("RGB", (left + cw * len(cols), top + sum(rh)), (10, 10, 12))
    dr = ImageDraw.Draw(sh)
    for ci, (nm, cards) in enumerate(cols):
        x = left + ci * cw
        dr.text((x + 4, 10), nm, fill=(238, 238, 240), font=font)
        y = top
        for ri, c in enumerate(cards):
            sh.paste(c, (x + (cw - 16 - c.width) // 2, y))
            y += rh[ri]
        if ci == 1:
            dr.line([(x + cw - 8, 0), (x + cw - 8, sh.height)], fill=RED, width=3)
    y = top
    for ri, (_, nm) in enumerate(rows):
        dr.text((10, y + 10), nm, fill=(160, 160, 168), font=font)
        y += rh[ri]
    sh.save(os.path.join(out, "sheet.png"))
    return sh.size


def board(out):
    def key(f):
        m = re.search(r"-(N?)(\d+)\.png", f)
        return (0, -1) if not m else ((1 if m.group(1) else 0), int(m.group(2)))
    fs = sorted(glob.glob(os.path.join(REF, "*.png")), key=key)
    fs = [f for f in fs if "头图" not in f]
    W, H, cols = 470, 140, 4
    gh = ((len(fs) + cols - 1) // cols) * H
    head = os.path.join(REF, "危机合约_作战赛季_头图.png")
    notes = [
        "原作危机合约标识的共性（PRTS 20 个赛季标识 + 作战赛季头图，内部参照）",
        "① 字形 + 字标成组：从不单放一个图标；经典赛季 = 左字形 + 「XX」行动 + #N + 英文代号，作战赛季 = #N BATTLEPLAN + 反白英文条 + 竖排「XX作战」",
        "② 经典赛季字形都是「三角」的变体：母题长进三角笔画里（燃灰的火焰、铅封的封签、渊默的漩涡），不是框里放图标",
        "③ 不对称：一边粗笔一边细线、断口、斜劈穿出外框、角上小号 #N",
        "④ 单色：标识本身白（底是暗紫灰），红只在界面上作大色块 / 渐变面板（头图），标识里几乎不用红（#12 的编号例外）",
        "⑤ 英文代号用自定义展示字：方硬、镂刻缺口、字宽不一；中文用「」括角 + 小号「行动」上标",
        "⑥ 界面：红黑大色块、网点（halftone）、半透明大三角水印、「///」三道斜杠、灰色 STAND BY 槽位",
        "→ 本作两个方向：D1 走 ②③（母题长进断三角）；D2 走作战赛季的番号牌（#1 + 反白条 + 括号中文 + ///）。都配本作代号「潮汐」/「雪境」行动",
    ]
    font = ImageFont.truetype(F_SHEET, 20)
    hi = Image.open(head).convert("RGB")
    hi.thumbnail((cols * W, 600))
    nh = 44 + len(notes) * 32
    bd = Image.new("RGB", (cols * W, gh + hi.height + nh + 20), (50, 39, 44))
    for i, f in enumerate(fs):
        im = Image.open(f).convert("RGBA")
        im = im.resize((im.width * 2, im.height * 2), Image.LANCZOS)
        bd.paste(im, ((i % cols) * W + 6, (i // cols) * H + 6), im)
    bd.paste(hi, (0, gh + 10))
    dr = ImageDraw.Draw(bd)
    y = gh + hi.height + 24
    for i, s in enumerate(notes):
        dr.text((16, y), s, fill=(244, 196, 48) if i == 0 or s.startswith("→") else (230, 230, 232), font=font)
        y += 32
    bd.save(os.path.join(out, "board.png"))
    return bd.size


if __name__ == "__main__":
    out = sys.argv[1]
    os.makedirs(os.path.join(out, "px"), exist_ok=True)
    print("board", board(out))
    print("sheet", sheet(out))
