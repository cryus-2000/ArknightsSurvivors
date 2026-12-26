# 萨米密文板图标（docs/459 §2）：原作板面（PRTS「密文板研究」页的截图，docs/397 §8.2 说明来源）→ 像素化图集。
# 每块：削角菱形 + 白边（程序画，边是齐的）；板面按族色归到 4 档；粉笔画按「够白」取出来，亮 / 半亮两档。
# 另出 totem_nodes.png：时机图上的 6 个节点记号（手写像素画，13×13，白字留给界面染色），次序 = NODES。
# 用法：py -3.12 -X utf8 tools/sami_board_icons.py <拼好的整页截图.png> [--n 40] [--preview 图.png]
# 出：game/themes/sami/ui/board_icons.png（9 列；次序 = ORDER）。图标次序写在 totem_panel.gd 的 ICON_AT。
import argparse
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "game/themes/sami/ui/board_icons.png"
ORDER = ["R_L1", "R_L2", "R_L3", "R_L4", "R_L5", "R_L6", "G_L1", "G_L2", "G_L3",
         "G_L4", "G_L5", "G_L6", "B_L1", "B_L2", "B_L3", "B_L4", "B_L5", "B_L6",
         "A_L1", "A_L2", "boss2_a", "R_E1", "R_E2", "R_E3", "R_E4", "R_E5", "R_E6",
         "R_E7", "G_E1", "G_E2", "G_E3", "G_E4", "G_E5", "G_E6", "G_E7", "B_E1",
         "B_E2", "B_E3", "B_E4", "B_E5", "B_E6", "B_E7", "boss2_b"]
X0, Y0, DX, DY, S = 7.0, 4.6, 131.85, 159.15, 123.0


NODES = {
    "cross": """
..#.......#..
.###.....###.
#####...#####
..##.....##..
...##...##...
....##.##....
.....###.....
......#......
......#......
......#......
.....###.....
......#......
.............""",
    "mid": """
#...........#
#..#.....#..#
##.#.....#.##
.###.....###.
...#######...
..#########..
..#..###..#..
..#..###..#..
..####.####..
...#######...
....#.#.#....
....#.#.#....
.............""",
    "final": """
......#......
.#....#....#.
.##..###..##.
.###########.
.###########.
.............
.###########.
.#..#####..#.
.#..#####..#.
.#####.#####.
..#########..
...#.#.#.#...
...#.#.#.#...""",
    "elite": """
#...........#
##.........##
.##.......##.
..##.....##..
...##...##...
....##.##....
.....#.#.....
....##.##....
.#.##...##.#.
..##.....##..
..###...###..
.#..#...#..#.
#...........#""",
    "horde": """
.....###.....
.....###.....
......#......
.##.#####.##.
.##.#####.##.
..#..###..#..
####.###.####
####.###.####
.##..###..##.
.##..#.#..##.
.##..#.#..##.
.#...#.#...#.
.............""",
    "now": """
.###########.
..#.......#..
..#########..
...#######...
....#####....
.....###.....
......#......
.....#.#.....
....#.#.#....
...#..#..#...
..#..###..#..
..#.#####.#..
.###########.""",
}


def nodes():
    im = np.zeros((13, 13 * len(NODES), 4), np.uint8)
    for i, t in enumerate(NODES.values()):
        for y, ln in enumerate(t.strip().split("\n")):
            assert len(ln) == 13, (i, y, ln)
            for x, c in enumerate(ln):
                if c == "#":
                    im[y, i * 13 + x] = 255
    return Image.fromarray(im)


def hexc(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], float)


# 板面色：原图上取的族色，由暗到亮；橙 / 青是原画里的点缀
PAL = {
    "R": ["#4a1a1c", "#7a2626", "#a93a2f", "#d1702c"],
    "G": ["#1d463f", "#2c6a5c", "#3f9079", "#59b493"],
    "B": ["#1f3a5c", "#2d5a88", "#3f7db0", "#4fb0c4"],
    "A": ["#7a2626", "#a93a2f", "#2c6a5c", "#3f9079", "#2d5a88", "#3f7db0"],
    "b": ["#2b2c30", "#46484d", "#666970", "#858990"],
}
INK, INK2 = hexc("#eceae2"), hexc("#b9b6ad")
RIM, RIM2 = hexc("#f4f3ee"), hexc("#9c9fa4")


def shape(n):
    """削角菱形：返回 (板面, 白边) 两张布尔图；中线对称，边是 1–2 像素的齐台阶"""
    c = (n - 1) / 2.0
    y, x = np.mgrid[0:n, 0:n]
    dx, dy = np.abs(x - c), np.abs(y - c)
    d = dx + dy
    cut = n * 0.5
    r = n * 0.625          # 削角：菱形比格子大，四个尖被格子切平
    body = (d <= r) & (np.maximum(dx, dy) <= cut)
    w = max(1, round(n / 26))
    inner = (d <= r - w * 1.5) & (np.maximum(dx, dy) <= cut - w)
    near = inner & ~((d <= r - w * 1.5 - 1.6) & (np.maximum(dx, dy) <= cut - w - 1))   # 紧贴白边那一圈：原图的边会糊进来
    return body, body & ~inner, near


def one(im, key, n):
    fam = key[0]
    a = np.asarray(im.resize((n * 4, n * 4), Image.LANCZOS)).astype(float)
    # 粉笔的白 = 最暗的那个通道抬起来多少（红绿蓝的板面这个通道都低）；灰板只能看亮度
    white = np.clip((a.min(2) - 88) / 120, 0, 1) if fam != "b" else np.clip((a.min(2) - 150) / 70, 0, 1)
    ink = white.reshape(n, 4, n, 4).mean((1, 3))
    # 板面色 = 格子里不算粉笔的部分
    wgt = (1 - white) ** 6 + 1e-4
    col = (a * wgt[..., None]).reshape(n, 4, n, 4, 3).sum((1, 3)) / wgt.reshape(n, 4, n, 4).sum((1, 3))[..., None]
    pal = np.array([hexc(h) for h in PAL[fam]])
    dist = ((col[:, :, None] - pal[None, None]) ** 2 * np.array([.3, .5, .2])).sum(3)
    idx = dist.argmin(2)
    for _ in range(2):   # 去杂点：四邻里没有一个同色的格子跟着多数走
        q = np.pad(idx, 1, mode="edge")
        nb = np.stack([q[:-2, 1:-1], q[2:, 1:-1], q[1:-1, :-2], q[1:-1, 2:]])
        cnt = np.stack([(nb == k).sum(0) for k in range(len(pal))])
        idx = np.where((nb == idx).sum(0) <= 1, cnt.argmax(0), idx)
    base = pal[idx]
    out = base.copy()
    body, rim, near = shape(n)
    ink = np.where(near, ink * 0.55, ink)
    out[ink > 0.24] = INK2
    out[ink > 0.44] = INK
    out[rim] = RIM
    y = np.mgrid[0:n, 0:n][0]
    out[rim & (y > n * 0.5)] = RIM * 0.86
    return np.dstack([out, np.where(body, 255, 0)]).astype(np.uint8)


def atlas(page, n):
    sheet = Image.new("RGBA", (9 * n, -(-len(ORDER) // 9) * n))
    for i, k in enumerate(ORDER):
        x, y = X0 + DX * (i % 9), Y0 + DY * (i // 9)
        sheet.paste(Image.fromarray(one(page.crop((round(x), round(y), round(x + S), round(y + S))), k, n)), (i % 9 * n, i // 9 * n))
    return sheet


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("page")
    ap.add_argument("--n", type=int, default=44)
    ap.add_argument("--preview")
    a = ap.parse_args()
    page = Image.open(a.page).convert("RGB")
    sheet = atlas(page, a.n)
    if a.preview:
        bg = Image.new("RGBA", sheet.size, (16, 20, 24, 255))
        bg.alpha_composite(sheet)
        bg.save(a.preview)
        return
    sheet.save(OUT, optimize=True)
    atlas(page, 24).save(OUT.with_name("board_icons_s.png"), optimize=True)   # 战斗里头顶冒的那一块：1 格 = 2 个世界像素
    nodes().save(OUT.with_name("totem_nodes.png"), optimize=True)
    print(OUT, sheet.size, OUT.stat().st_size)


if __name__ == "__main__":
    sys.exit(main())
