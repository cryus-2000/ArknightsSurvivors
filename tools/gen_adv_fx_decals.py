# -*- coding: utf-8 -*-
"""进阶杂兵出手特效的贴地小贴花（docs/425 §12.32，12-06 退回后重做）：程序生成，1 美术像素 = 2×2 纹素（@2x），不转不缩、按美术像素对齐。

  fx_goo_blob@2x.png     富营养的滑动者冲刺黏液痕：6 帧（小 ×2 / 中 ×2 / 大 ×2），每帧 20×14 美术像素。
                         暗蓝绿、不发光、边缘不规整；沿弯曲路径一块块叠着落，宽窄靠大小交替，1.6 秒内各自淡掉（render/adv_fx.gd）
  fx_icebrk_crack@2x.png 雪怪小队凿冰人镐落处的裂冰：2 帧（0 普通 28×16 / 1 砸冻结目标 40×22，同画布 40×22），
                         浅青冰面 + 深一档冰蓝裂纹 + 白色高光，萨米亮雪地上也读得出

    python tools/gen_adv_fx_decals.py
"""
import math, os, random
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "art", "fx")


def up2(im):
    return im.resize((im.width * 2, im.height * 2), Image.NEAREST)


def noise_blob(w, h, rx, ry, rnd, rough=0.28):
    """不规整椭圆：半径按角度加两三个低频正弦 + 随机抖动；返回 1 / 0 掩码（行列表）"""
    cx, cy = (w - 1) / 2.0, (h - 1) / 2.0
    ph = [rnd.uniform(0, 6.28) for _ in range(3)]
    amp = [rnd.uniform(0.08, rough), rnd.uniform(0.05, rough * 0.8), rnd.uniform(0.03, rough * 0.5)]
    m = [[0] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            dx, dy = (x - cx) / rx, (y - cy) / ry
            a = math.atan2(dy, dx)
            r = 1.0 + amp[0] * math.sin(2 * a + ph[0]) + amp[1] * math.sin(3 * a + ph[1]) + amp[2] * math.sin(5 * a + ph[2])
            if math.hypot(dx, dy) <= r + rnd.uniform(-0.06, 0.06):
                m[y][x] = 1
    return m


def goo():
    rnd = random.Random(1206)
    W, H = 20, 14
    sizes = [(3.2, 2.2), (3.8, 2.6), (5.0, 3.2), (5.6, 3.6), (6.8, 4.4), (7.4, 4.8)]
    # 水月海底本身是暗蓝绿（约 40,55,60）：黏液取更暗的芯 + 一圈湿亮边，不发光（不加色、亮边也低于海嗣弹的亮度）
    base = (5, 9, 11, 235)     # 暗芯
    wet = (10, 17, 19, 240)      # 稠一点的湿斑
    rim = (40, 60, 63, 215)    # 上沿 / 外沿一像素湿亮边
    strip = Image.new("RGBA", (W * len(sizes), H))
    for i, (rx, ry) in enumerate(sizes):
        m = noise_blob(W, H, rx, ry, rnd)
        # 偶尔带一两颗溅点（大块才带）
        if i >= 2:
            for _ in range(rnd.randint(1, 2)):
                a = rnd.uniform(0, 6.28)
                x = int(round((W - 1) / 2 + math.cos(a) * (rx + 1.6)))
                y = int(round((H - 1) / 2 + math.sin(a) * (ry + 1.2)))
                if 0 <= x < W and 0 <= y < H:
                    m[y][x] = 1
        im = Image.new("RGBA", (W, H))
        p = im.load()
        cx, cy = (W - 1) / 2.0, (H - 1) / 2.0
        for y in range(H):
            for x in range(W):
                if not m[y][x]:
                    continue
                c = base
                if math.hypot((x - cx) / (rx * 0.55), (y - cy + 0.4) / (ry * 0.5)) < 1.0 and rnd.random() < 0.85:
                    c = wet
                if y > 0 and not m[y - 1][x] and rnd.random() < 0.45:
                    c = rim
                elif rnd.random() < 0.02:
                    c = rim   # 零星湿亮点
                p[x, y] = c
        strip.paste(im, (W * i, 0))
    up2(strip).save(os.path.join(OUT, "fx_goo_blob@2x.png"))


def crack():
    W, H = 40, 22
    patch = (206, 232, 244, 150)   # 浅青冰面（半透明，雪地上偏冷偏亮）
    facet = (236, 248, 255, 200)   # 冰面高光
    line = (52, 104, 146, 235)     # 裂纹：深一档冰蓝（色相 ~205°），亮雪上读得出
    edge = (120, 170, 205, 190)    # 冰面外沿
    strip = Image.new("RGBA", (W * 2, H))
    for fi, (rx, ry, nb, blen) in enumerate([(12.5, 6.5, 4, 10), (18.5, 9.5, 6, 16)]):
        rnd = random.Random(77 + fi)
        im = Image.new("RGBA", (W, H))
        p = im.load()
        m = noise_blob(W, H, rx, ry, rnd, 0.22)
        cx, cy = (W - 1) / 2.0, (H - 1) / 2.0
        for y in range(H):
            for x in range(W):
                if m[y][x]:
                    border = any(not (0 <= x + dx < W and 0 <= y + dy < H and m[y + dy][x + dx]) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
                    p[x, y] = edge if border else patch
        # 高光：左上一小片斜面
        for y in range(H):
            for x in range(W):
                if m[y][x] and p[x, y] == patch:
                    u = (x - cx) / rx + (y - cy) / ry * 1.3
                    if -1.05 < u < -0.55 and rnd.random() < 0.8:
                        p[x, y] = facet
        # 裂纹：从镐落点（中心）放出 nb 条折线，每条 1 像素、走几步折一次，偶尔分叉；只在冰面掩码里画
        def walk(x, y, a, n, depth):
            for _ in range(n):
                a += rnd.uniform(-0.35, 0.35)
                x += math.cos(a) * 1.3
                y += math.sin(a) * 0.7   # 地面透视：竖向压扁
                ix, iy = int(round(x)), int(round(y))
                if not (0 <= ix < W and 0 <= iy < H) or not m[iy][ix]:
                    return
                p[ix, iy] = line
                if depth < 1 and rnd.random() < 0.08:
                    walk(x, y, a + rnd.choice((-0.9, 0.9)), n // 2, depth + 1)
        for k in range(nb):
            a0 = k / nb * 6.283 + rnd.uniform(-0.3, 0.3)
            walk(cx, cy, a0, rnd.randint(int(blen * 0.6), blen), 0)
        # 落点：中心一小簇碎裂（深 + 白相间）
        for dx, dy, c in ((0, 0, line), (1, 0, facet), (-1, 0, line), (0, -1, facet), (1, 1, line), (-1, 1, facet)):
            p[int(cx) + dx, int(cy) + dy] = c
        strip.paste(im, (W * fi, 0))
    up2(strip).save(os.path.join(OUT, "fx_icebrk_crack@2x.png"))


if __name__ == "__main__":
    goo()
    crack()
    print("写入 fx_goo_blob@2x.png / fx_icebrk_crack@2x.png")
