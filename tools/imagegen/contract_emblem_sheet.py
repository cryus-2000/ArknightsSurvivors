"""危机合约赛季徽记：生图候选像素化 + 对照图（docs/425 §12.14，12-04 用户「试试看生图」）。

  python tools/imagegen/contract_emblem_sheet.py <现有徽记截图 cc_emblems.png> <输出目录>

生图原图在 build/imagegen/cce_d{1,2,3}{j,p}/raw_*.png（pixgen gen --raw-prompt，白形 + 红点缀 + 纯黑底；j = 水月水母、p = 萨米雪山）。
像素化：按非黑外框裁正方形 → 每格算白 / 红覆盖率（≥ 0.45 白、≥ 0.40 红）→ 白换主题色、红换合约红 #c8282d、黑透明。
格数按游戏里一格（1920×1080 下 3 屏幕像素、本地 2 单位）：主页 280 → 140 格，抬头卡 88 → 44 格，签名 52 → 26 格。
对照图每格画 2 像素（≈ 1280×720 下的实际观感）；现有 A / B / C 从游戏截图 cc_emblems.png（1920 宽，一格 3 像素）裁出后缩到同比例。
输出：<输出目录>/sheet.png（横排 现有 A/B/C + 生图候选，纵排 280 水月 / 88 水月 / 88 萨米 / 52 签名灰）、px/*.png（每格 1 像素、透明底）、raw/（原图副本）。
"""
import sys, os, glob, shutil
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
GEN = os.path.join(ROOT, "build", "imagegen")
RED = (200, 40, 45)
DEEP = (96, 224, 232)
SAMI = (226, 238, 246)
GREY = (160, 160, 168)
BG = (18, 18, 20)
CARD_DEEP = (12, 22, 28)
CARD_SAMI = (24, 28, 34)
PANEL = (28, 28, 32)
CELLS = {280: 140, 88: 44, 52: 26}
PX = 2   # 对照图里一格画几像素


def pixelize(src, cells, accent):
    im = np.asarray(Image.open(src).convert("RGB")).astype(float) / 255.0
    r, g, b = im[..., 0], im[..., 1], im[..., 2]
    white = (r > 0.6) & (g > 0.6) & (b > 0.6)
    red = (r > 0.5) & (g < 0.35) & (b < 0.35)
    ys, xs = np.nonzero(white | red)
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    side = int(max(y1 - y0, x1 - x0) * 1.04)
    cy, cx = (y0 + y1) // 2, (x0 + x1) // 2
    out = np.zeros((cells, cells, 4), np.uint8)
    step = side / cells
    for j in range(cells):
        for i in range(cells):
            ya, yb = int(cy - side / 2 + j * step), int(cy - side / 2 + (j + 1) * step)
            xa, xb = int(cx - side / 2 + i * step), int(cx - side / 2 + (i + 1) * step)
            ya, xa = max(ya, 0), max(xa, 0)
            if yb <= ya or xb <= xa:
                continue
            w = white[ya:yb, xa:xb].mean() if yb <= white.shape[0] and xb <= white.shape[1] else 0
            rd = red[ya:yb, xa:xb].mean() if yb <= red.shape[0] and xb <= red.shape[1] else 0
            if rd >= 0.40 and rd >= w:
                out[j, i] = (*RED, 255)
            elif w >= 0.45:
                out[j, i] = (*accent, 255)
    return Image.fromarray(out, "RGBA")


def tile(img_cells, bg, box):
    """一格 PX 像素放大，贴在 box×box 的底色上居中"""
    t = Image.new("RGB", (box, box), bg)
    big = img_cells.resize((img_cells.width * PX, img_cells.height * PX), Image.NEAREST)
    t.paste(big, ((box - big.width) // 2, (box - big.height) // 2), big)
    return t


def crop_shot(shot, cx, cy, size_local, box):
    """从 1920 宽游戏截图（本地 → 屏幕 ×1.5，一格 3 像素）裁徽记，缩到一格 PX 像素"""
    s = size_local * 1.5
    c = shot.crop((int(cx * 1.5 - s / 2), int(cy * 1.5 - s / 2), int(cx * 1.5 + s / 2), int(cy * 1.5 + s / 2)))
    c = c.resize((int(round(s * PX / 3)), int(round(s * PX / 3))), Image.NEAREST)
    t = Image.new("RGB", (box, box), BG)
    t.paste(c, ((box - c.width) // 2, (box - c.height) // 2))
    return t


def main():
    shot_path, out = sys.argv[1], sys.argv[2]
    os.makedirs(os.path.join(out, "px"), exist_ok=True)
    os.makedirs(os.path.join(out, "raw"), exist_ok=True)
    shot = Image.open(shot_path).convert("RGB")
    rows = [(280, "主页 280 · 水月"), (88, "抬头卡 88 · 水月"), (88, "抬头卡 88 · 萨米"), (52, "签名 52 · 灰")]
    cols = []   # (标题, [四格图])
    # 现有 A / B / C（contract_screen._draw_emblems 的位置）
    for i, nm in enumerate(["A 警示菱（现有）", "B 六角盾（现有）", "C 刻印三角（现有）"]):
        cx = 220.0 + i * 420.0
        cards = []
        for (sz, _), (x, y) in zip(rows, [(cx, 250), (cx - 190 + 72, 521), (cx - 190 + 204, 521), (cx - 190 + 322, 521)]):
            cards.append(crop_shot(shot, x, y, sz, CELLS[sz] * PX + 24 if sz != 280 else CELLS[sz] * PX + 24))
        cols.append((nm, cards))
    dirs = [("d1", "生图 1 八角印"), ("d2", "生图 2 盾形"), ("d3", "生图 3 V 形徽")]
    for d, nm in dirs:
        js = sorted(glob.glob(os.path.join(GEN, f"cce_{d}j", "raw_*.png")))
        ps = sorted(glob.glob(os.path.join(GEN, f"cce_{d}p", "raw_*.png")))
        for k, jf in enumerate(js):
            pf = ps[min(k, len(ps) - 1)]
            tag = f"{d}_{k + 1}"
            shutil.copy(jf, os.path.join(out, "raw", f"{tag}_jelly.png"))
            shutil.copy(pf, os.path.join(out, "raw", f"{d}_{min(k, len(ps) - 1) + 1}_peak.png"))
            imgs = [pixelize(jf, CELLS[280], DEEP), pixelize(jf, CELLS[88], DEEP), pixelize(pf, CELLS[88], SAMI), pixelize(pf, CELLS[52], GREY)]
            for nmx, im in zip(["deep280", "deep88", "sami88", "sig52"], imgs):
                im.save(os.path.join(out, "px", f"{tag}_{nmx}.png"))
            bgs = [BG, CARD_DEEP, CARD_SAMI, PANEL]
            cols.append((f"{nm} · {k + 1}", [tile(im, bgc, CELLS[sz] * PX + 24) for im, bgc, (sz, _) in zip(imgs, bgs, rows)]))
    font_p = "C:/Windows/Fonts/msyh.ttc"
    font = ImageFont.truetype(font_p, 18) if os.path.exists(font_p) else ImageFont.load_default()
    cw = CELLS[280] * PX + 24 + 12
    rh = [CELLS[sz] * PX + 24 + 12 for sz, _ in rows]
    left, top = 170, 40
    sheet = Image.new("RGB", (left + cw * len(cols), top + sum(rh)), (10, 10, 12))
    dr = ImageDraw.Draw(sheet)
    for ci, (nm, cards) in enumerate(cols):
        x = left + ci * cw
        dr.text((x + 6, 10), nm, fill=(238, 238, 240), font=font)
        y = top
        for ri, card in enumerate(cards):
            sheet.paste(card, (x + (cw - 12 - card.width) // 2, y))
            y += rh[ri]
        if ci == 2:
            dr.line([(x + cw - 6, 0), (x + cw - 6, sheet.height)], fill=(200, 40, 45), width=3)
    y = top
    for ri, (_, nm) in enumerate(rows):
        dr.text((10, y + 10), nm, fill=(160, 160, 168), font=font)
        y += rh[ri]
    sheet.save(os.path.join(out, "sheet.png"))
    print("sheet", sheet.size, len(cols), "列")


if __name__ == "__main__":
    main()
