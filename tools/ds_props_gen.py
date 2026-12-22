# -*- coding: utf-8 -*-
"""水月海床小景物第二版（docs/451 §2.2，缺省关 render/ground_v2）：程序生成，不用外部素材。
原来只有海草 / 珊瑚 / 石头 / 贝壳各一张、均匀撒开，石头和贝壳的亮面接近纯白，比怪物还亮、容易看成掉落物。
这里出成套的大中小：海草三种、珊瑚一小种、石头三种、碎贝一种，种类和原来一样，没加新东西。

配色和造型照原作水月肉鸽的场景（只看图，没用原图的像素；下面的色值取自这两张关卡地图）：
  第五层 https://prts.wiki/w/ISW-NO_好梦在何方 —— 海草是蓝紫色的宽带子、两头收尖、弯成 S 形；石缝里长着暗粉色的小珊瑚枝；石面浅灰紫、裂纹近黑
  第六层 https://prts.wiki/w/ISW-DF_大群所向 —— 石块紫灰、棱面分明、带斜裂纹；石头边上叠着黄褐色的贝片
主光从右上来（跟光束与 deep_sea.json 的 shadow 偏向一致），右上受光、左下背光；比原作整体压暗，最亮只到中灰，
描边用深冷色不用纯黑，受光一侧不描边。地图加载时还会统一降饱和（env_sat 0.4），所以这里的饱和度给得比原作高一些，
到画面上才还看得出是蓝紫的海草、暗粉的珊瑚。
输出 game/art/world/ds/*.png（脚底在下边中点；两帧的横排，摆动只动上半截）。用法：python tools/ds_props_gen.py [预览图路径]
"""
import math, os, random, sys
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "art", "world", "ds")

OL = (14, 17, 30)          # 描边：深冷色
# 海草（第五层）：背光 / 本色 / 受光 / 叶尖
KELP = [(25, 33, 62), (46, 57, 104), (66, 80, 136), (88, 104, 162)]
KELP_BACK = [(16, 21, 42), (30, 38, 70), (43, 53, 94), (55, 67, 114)]   # 后排的叶子压一档，前后分得开
CORAL = [(62, 32, 50), (108, 52, 72), (150, 76, 92), (176, 100, 114)]  # 第五层石缝里的暗粉小枝
STONE = [(33, 35, 56), (56, 58, 86), (80, 81, 114), (102, 103, 138)]    # 第六层石块的紫灰
CRACK = (24, 25, 40)
SHELL = [(58, 50, 52), (94, 78, 66), (128, 107, 84)]                    # 第六层的黄褐贝片


def blank(w, h):
    return np.zeros((h, w, 4), np.uint8)


def put(img, x, y, c):
    h, w = img.shape[:2]
    if 0 <= x < w and 0 <= y < h:
        img[y, x] = (*c, 255)


def outline(img, lit_open=True):
    """只在剪影外一圈补描边；lit_open：右 / 上邻的外圈不补（受光侧留白，免得每件都像贴纸）"""
    h, w = img.shape[:2]
    a = img[..., 3] > 0
    out = img.copy()
    for y in range(h):
        for x in range(w):
            if a[y, x]:
                continue
            left = x + 1 < w and a[y, x + 1]      # 本体在右边 → 这里是左侧外圈
            below = y > 0 and a[y - 1, x]         # 本体在上边 → 这里是下侧外圈
            right = x > 0 and a[y, x - 1]
            above = y + 1 < h and a[y + 1, x]
            if left or below or (not lit_open and (right or above)):
                out[y, x] = (*OL, 255)
    return out


def kelp(w, h, blades, frame):
    """宽带子一条条分开长：根部细、中段最宽、梢头收尖，弯成 S 形；带子翻面的地方亮边换到另一侧。
    blades = [(根的位置, 往哪边倒, 高（占画布）, 弯的幅度, 弯的起点, 最宽几格, 后排？, 在哪翻面)]，后排的写前面。
    摆动只动上半截（第二帧弯曲的相位往前走一点）"""
    img = blank(w, h)
    for (dx, lean, hk, amp, ph, wide, back, turn) in blades:
        pal = KELP_BACK if back else KELP
        bh = int(round(h * hk)) - 2
        one = blank(w, h)
        for s in range(bh):
            t = s / max(1, bh - 1)
            wob = amp * (math.sin(ph + t * 5.6 + frame * 0.8 * t) - math.sin(ph)) * min(1.0, t * 1.3)
            cx = w / 2.0 + dx + lean * t + wob
            wd = 1.0 + (wide - 1.0) * max(0.0, math.sin(math.pi * min(1.0, t ** 0.85 * 1.02))) ** 0.75   # 这一行有多宽
            n_px = max(1, int(round(wd)))
            x0 = int(round(cx - n_px / 2.0))
            y = h - 2 - s
            for k in range(n_px):
                lit = k == n_px - 1 if t < turn else k == 0          # 亮边：翻面以后换到左边
                dark = k == 0 if t < turn else k == n_px - 1
                c = pal[1]
                if n_px == 1:
                    c = pal[3] if t > 0.8 else pal[1]
                elif lit:
                    c = pal[3] if t > 0.5 and not back else pal[2]
                elif dark and n_px > 2:
                    c = pal[0]
                put(one, x0 + k, y, c)
        one = outline(one)                 # 每条自己描边，条与条之间分得开
        m = one[..., 3] > 0
        img[m] = one[m]
    return img


def coral(w, h, stems):
    """小珊瑚：几根分开的细枝，枝头亮、根部暗。stems = [(根 x, [从根往上每格往哪边走 -1 / 0 / 1], [(第几格分叉, 往哪边, 几格)])]"""
    img = blank(w, h)
    for (x, path, forks) in stems:
        y = h - 2
        pts = []
        for i, st in enumerate(path):
            x += st
            pts.append((x, y - i))
        for (at, side, n) in forks:
            fx, fy = pts[at]
            for k in range(1, n + 1):
                put(img, fx + side * k, fy - (k + 1) // 2, CORAL[3] if k == n else CORAL[2])
        for i, (px, py) in enumerate(pts):
            put(img, px, py, CORAL[3] if i == len(pts) - 1 else CORAL[0] if i == 0 else CORAL[1] if i < len(pts) * 0.5 else CORAL[2])
    return outline(img)


def stone(w, h, top, ridge, cracks, seed=0):
    """石头：平顶、缺角、棱面分明（top = 顶上的折点，按格）；三个面——右上受光、正面中灰、左侧背光；顶棱断断续续亮一格；
    cracks = 斜裂纹经过的格"""
    rnd = random.Random(seed)
    img = blank(w, h)
    top = [(1, h - 2)] + list(top) + [(w - 2, h - 2)]
    for x in range(1, w - 1):
        yt = h - 2.0
        for (x0, y0), (x1, y1) in zip(top, top[1:]):
            if x0 <= x <= x1 and x1 > x0:
                yt = y0 + (y1 - y0) * (x - x0) / (x1 - x0)
        yt = int(round(yt))
        for y in range(yt, h - 1):
            v = (y - yt) / max(1.0, h - 2 - yt)
            split = ridge + (y / h - 0.5) * w * 0.20           # 棱线往右下斜
            face = 2 if x > split and v < 0.55 else (1 if x > split - w * 0.22 else 0)
            put(img, x, y, STONE[face])
        if x > w * 0.28 and yt < h - 3 and rnd.random() < 0.8:
            put(img, x, yt, STONE[3])
    for (x, y) in cracks:
        if img[y, x, 3] > 0:
            put(img, x, y, CRACK)
    return outline(img)


def pebbles(w, h, seed, n):
    """碎石一把：中间大、两边小，前后错开一两像素，每粒上亮下暗"""
    rnd = random.Random(seed)
    img = blank(w, h)
    for i in range(n):
        u = (i + 0.5) / n
        big = 1.0 - abs(u * 2.0 - 1.0)
        pw = 2 + int(round(big * 2 + rnd.random() * 0.8))
        ph = 1 + int(round(big * 1.6 + rnd.random() * 0.5))
        x = int(round(1 + u * (w - 3) - pw / 2.0))
        y = h - 2 - (i % 2) * rnd.randint(1, 2)
        for yy in range(ph):
            for xx in range(pw):
                if yy == ph - 1 and pw > 2 and xx == 0:
                    continue                                  # 左上角削掉一格，不是方块
                put(img, x + xx, y - yy, STONE[2] if yy == ph - 1 else (STONE[1] if xx > 0 else STONE[0]))
    return outline(img)


def shells(w, h, seed):
    """贝片：两三片扁圆叠在一起，上沿亮一线、下沿暗"""
    img = blank(w, h)
    for (cx, cy, rx, ry) in ((w * 0.66, h - 3.1, 2.6, 1.3), (w * 0.30, h - 2.6, 2.9, 1.5)):
        for y in range(h):
            for x in range(w):
                dx, dy = (x - cx) / rx, (y - cy) / ry
                if dx * dx + dy * dy <= 1.0:
                    put(img, x, y, SHELL[2] if dy < -0.25 and dx > -0.55 else SHELL[1] if dy < 0.5 else SHELL[0])
    return outline(img)


def strip(fs):
    return np.concatenate(fs, axis=1)


# 根的位置, 往哪边倒, 高, 弯的幅度, 弯的起点, 最宽, 后排, 翻面
KELP_L = [(1.0, 6.5, 0.70, 1.3, 2.6, 3, True, 0.5), (-1.0, -2.5, 1.00, 1.7, 0.6, 3, True, 0.6),
          (-2.0, -6.5, 0.60, 1.2, 3.4, 4, False, 0.45), (1.5, 2.5, 0.88, 1.8, 3.9, 4, False, 0.55)]
KELP_M = [(0.5, 4.5, 0.72, 1.0, 2.6, 3, True, 0.5), (-1.5, -4.5, 0.74, 1.1, 3.2, 3, False, 0.5), (0.5, 0.5, 1.00, 1.4, 0.4, 4, False, 0.6)]
KELP_S = [(-1.0, -2.5, 0.80, 0.7, 3.0, 2, False, 0.5), (1.0, 2.0, 1.00, 0.8, 0.5, 3, False, 0.6)]

SPRITES = {
    "ds_kelp_l": lambda: strip([kelp(24, 28, KELP_L, f) for f in (0, 1)]),
    "ds_kelp": lambda: strip([kelp(18, 19, KELP_M, f) for f in (0, 1)]),
    "ds_kelp_s": lambda: kelp(12, 10, KELP_S, 0),
    "ds_coral_s": lambda: coral(18, 14, [(6, [0, -1, 0, -1, 0, 0, -1], [(2, 1, 2), (4, -1, 2)]), (9, [0, 0, 1, 0, 0, 0, 0, 1, 0, 0], [(3, 1, 3), (5, -1, 2), (7, 1, 2)]),
                                          (13, [0, 1, 0, 0, 1], [(2, -1, 1), (3, 1, 1)])]),
    "ds_stone_l": lambda: stone(21, 14, [(2, 8), (5, 2.6), (8, 1), (15, 1), (18, 5)], 10.5,
                                [(12, 2), (13, 3), (13, 4), (14, 5), (14, 6), (15, 7), (16, 4), (15, 4), (7, 6), (6, 7), (6, 8)], 12),
    "ds_stone": lambda: stone(13, 9, [(2, 4), (4, 1), (9, 1), (11, 5)], 6.2, [(8, 2), (8, 3), (9, 4), (9, 5)], 7),
    "ds_pebbles": lambda: pebbles(17, 7, 4, 4),
    "ds_shells": lambda: shells(11, 6, 2),
}

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    made = {}
    for name, fn in SPRITES.items():
        a = fn()
        Image.fromarray(a, "RGBA").save(os.path.join(OUT, name + ".png"), optimize=True)
        made[name] = a
        print(name, "%dx%d" % (a.shape[1], a.shape[0]), "bytes", os.path.getsize(os.path.join(OUT, name + ".png")))
    if len(sys.argv) > 1:      # 预览：铺在真地砖上，按地图 json 的 env_sat / env_bright 处理过，3 倍 = 1080p 下的实际大小
        tile = Image.open(os.path.join(ROOT, "game", "art", "world", "_legacy", "tiles.png")).convert("RGBA")
        W = Image.new("RGBA", (256, 64))
        for ty in range(4):
            for tx in range(16):
                v = (tx * 7 + ty * 5) % 4
                W.paste(tile.crop((v * 16, 0, v * 16 + 16, 16)), (tx * 16, ty * 16))
        x = 4
        for a in made.values():
            im = Image.fromarray(a, "RGBA")
            W.alpha_composite(im, (x, 40 - im.height))
            x += im.width + 4
        for i, nm in enumerate(("seaweed", "coral", "rock", "shell_prop")):      # 旧的四张放第二排对照
            im = Image.open(os.path.join(ROOT, "game", "art", "world", "_legacy", nm + ".png")).convert("RGBA")
            W.alpha_composite(im, (4 + i * 40, 63 - im.height))
        d = np.asarray(W.convert("RGB")).astype(np.float32)
        lu = (d * (0.2126, 0.7152, 0.0722)).sum(2, keepdims=True)
        d = np.clip((lu + (d - lu) * 0.4) * 1.1, 0, 255).astype(np.uint8)
        Image.fromarray(d).resize((W.width * 5, W.height * 5), 0).save(sys.argv[1])
