# -*- coding: utf-8 -*-
"""水月海床小景物第二版（docs/451 §2.2，缺省关 render/ground_v2）：程序生成，不用外部素材。
原来只有海藻 / 珊瑚 / 石头 / 贝壳各一张、均匀撒开，石头和贝壳的亮面接近纯白，比怪物还亮、容易看成掉落物。
这里出成套的大中小：海藻三种、珊瑚一小种、石头三种、碎贝一种；主光从右上来（跟光束与 deep_sea.json 的 shadow 偏向一致），
右上受光、左下背光；最亮只到中灰，描边用深冷色不用纯黑，受光一侧不描边。
输出 game/art/world/ds/*.png（脚底在下边中点；两帧的横排，摆动只动上半截）。用法：python tools/ds_props_gen.py [预览图路径]
"""
import math, os, random, sys
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "art", "world", "ds")

OL = (12, 22, 32)          # 描边：深冷色
# 海藻：背光 / 本色 / 受光 / 梢头
KELP = [(17, 44, 52), (28, 68, 72), (52, 104, 100), (92, 150, 134)]
KELP_BACK = [(14, 34, 42), (20, 50, 56), (32, 72, 74), (48, 92, 90)]   # 后排的叶子压一档，前后分得开
CORAL = [(38, 32, 56), (66, 56, 92), (100, 88, 126), (142, 130, 162)]
STONE = [(30, 40, 48), (48, 60, 68), (70, 84, 90), (100, 114, 116)]
SHELL = [(52, 56, 66), (92, 94, 104), (134, 136, 140)]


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


def kelp(w, h, n, seed, frame):
    """n 条长叶从同一个根散开往上飘：叶身两像素宽（左暗右亮）、边走边弯，梢头收成一像素；条与条之间留空，不糊成一丛草。
    摆动只动上半截（第二帧弯曲的相位往前走一点）"""
    rnd = random.Random(seed)
    img = blank(w, h)
    blades = []
    for i in range(n):
        u = ((i + 0.5) / n * 2.0 - 1.0) if n > 1 else 0.0
        blades.append((u, h * rnd.uniform(0.72, 1.0) * (1.0 - 0.30 * u * u), u * w * 0.40 + rnd.uniform(-0.8, 0.8),
                       rnd.uniform(1.0, 1.9), rnd.uniform(0, math.tau), i % 2 == 1))
    blades.sort(key=lambda b: not b[5])      # 后排先画
    for (u, bh, lean, amp, ph, back) in blades:
        pal = KELP_BACK if back else KELP
        bh = int(round(bh)) - 2
        for s in range(bh):
            t = s / max(1, bh - 1)
            wob = amp * math.sin(ph + t * 5.0 + frame * 0.9 * t) * min(1.0, t * 1.6)
            x = w / 2.0 + u * 1.6 + lean * t ** 0.8 + wob
            y = h - 2 - s
            xi = int(round(x - 0.5))
            put(img, xi, y, pal[1])
            if t < 0.86:
                put(img, xi + 1, y, pal[2] if s % 4 < 2 else pal[1])     # 叶缘的亮面隔两格断一下，像皱边
                put(img, xi, y, pal[0] if s % 6 < 3 else pal[1])
            if t > 0.90:
                put(img, xi, y, pal[3])
    return outline(img)


def coral(w, h, n, seed):
    """小珊瑚：从根部分叉的短枝，一像素宽，枝头亮"""
    rnd = random.Random(seed)
    img = blank(w, h)
    tips = []

    def grow(x, y, ang, ln, d):
        for _ in range(ln):
            x += math.cos(ang)
            y -= math.sin(ang)
            put(img, int(round(x)), int(round(y)), CORAL[2] if d == 0 else CORAL[1])
            ang += rnd.uniform(-0.15, 0.15)
        tips.append((int(round(x)), int(round(y))))
        if d > 0:
            for s in (-1, 1):
                grow(x, y, ang + s * rnd.uniform(0.45, 0.75), max(2, int(ln * 0.8)), d - 1)

    for i in range(n):
        grow(w / 2.0, h - 2, math.radians(146 - 112 * (i + 0.5) / n), max(2, int(h * 0.36)), 1)
    for (x, y) in tips:
        put(img, x, y, CORAL[3])
    return outline(img)


def stone(w, h, seed):
    """石头：带棱角的剪影（顶上三四个折点、底边平），三个面——右上受光、正面中灰、左侧背光；顶棱断断续续亮一格"""
    rnd = random.Random(seed)
    k = rnd.uniform(0.40, 0.62)
    top = [(1, h - 2), (max(1, w * 0.06), h * rnd.uniform(0.52, 0.66)), (w * k * 0.55, h * rnd.uniform(0.12, 0.26)), (w * k, 0.6),
           (w * rnd.uniform(0.76, 0.86), h * rnd.uniform(0.20, 0.36)), (w - 2, h * rnd.uniform(0.60, 0.74)), (w - 2, h - 2)]
    img = blank(w, h)
    ridge = w * k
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
        if x > w * 0.28 and yt < h - 3 and rnd.random() < 0.75:
            put(img, x, yt, STONE[3])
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
    """碎贝：两片小弧，最亮只到中灰"""
    rnd = random.Random(seed)
    img = blank(w, h)
    for (cx, cy, r) in ((3, h - 2, 2), (w - 4, h - 2, 1)):
        for x in range(-r, r + 1):
            hh = int(round(math.sqrt(max(0, r * r - x * x)) * 0.9))
            for y in range(hh + 1):
                put(img, cx + x, cy - y, SHELL[2] if y == hh and x >= 0 else SHELL[1] if (x + r) % 2 == 0 else SHELL[0])
    return outline(img)


def strip(fs):
    return np.concatenate(fs, axis=1)


SPRITES = {
    "ds_kelp_l": lambda: strip([kelp(24, 28, 5, 41, f) for f in (0, 1)]),
    "ds_kelp": lambda: strip([kelp(18, 19, 4, 17, f) for f in (0, 1)]),
    "ds_kelp_s": lambda: kelp(12, 10, 3, 6, 0),
    "ds_coral_s": lambda: coral(18, 14, 3, 8),
    "ds_stone_l": lambda: stone(21, 14, 12),
    "ds_stone": lambda: stone(13, 9, 7),
    "ds_pebbles": lambda: pebbles(17, 7, 4, 4),
    "ds_shells": lambda: shells(11, 5, 2),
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
