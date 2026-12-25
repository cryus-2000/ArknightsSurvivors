#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""双王倒下以后的收场（docs/448 §10.10），烘成一张图 game/themes/sami/fx/twin/fall.png，twin_fall.gd 用。

原作的倒下动作（Die_2 / Die）末尾是人直接没了，游戏里原来也是一帧没掉。这里从倒下帧条的最后一个实格接着往下演：
  哈兰  从头和背后往下烧，烧到的边先发红，再散成黑灰往身后飘（和他的黑烟、黑石一套）
  路加  从头往下塌成沙，落地摊开，再被吹散（和他的沙一套）
手里的兵器从身上抠掉，另出几个转着的格子：从手里落下来，转到尖朝下，插进沙里（插住以后用 props.png 的 arms）。

图里：第一行哈兰散、第二行路加散，各 N 格，每格 FW×FH，脚下原点在 ORG；第三行两把兵器各转几格，每格 78 见方，原点在正中。
1 纹素 = 2 世界像素，颜色只取那一格原有的和 ASH / SAND。跑完会核对 twin_fall.gd 里的常量，对不上就报错。
用法（仓库根目录）：py -3.12 tools/sami_twin_fall_gen.py [--preview 图片路径]
"""
import argparse, math, os, re

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART = os.path.join(ROOT, "game", "art", "enemies", "sami")
ARMS = os.path.join(ROOT, "tools", "sami_twin_arms")
OUT = os.path.join(ROOT, "game", "themes", "sami", "fx", "twin", "fall.png")
GD = os.path.join(ROOT, "game", "themes", "sami", "mech", "twin_fall.gd")
N = 10
DT = 0.06
FW, FH = 132, 112
ORG = (94, 104)
SP = 78
LAST = {"khan": 6, "lion": 5}               # 倒下帧条的最后一个实格
ANCHOR = {"khan": (78, 120), "lion": (54, 109)}   # 帧条里脚下的原点（1 倍，enemy_pixels.json 的 anchor × 格宽高）
AXIS = {"khan": ((97.0, 84.0), (133.5, 24.0)), "lion": ((81.5, 60.0), (7.5, 48.5))}   # 那一格里兵器的柄尾、尖
SPIN = {"khan": (5, 90.0), "lion": (4, 90.0)}     # 几格，转到几度（尖朝下）
ASH = [(18, 13, 17), (32, 26, 33), (52, 43, 53)]
EMBER = [(236, 92, 40), (196, 40, 24), (110, 18, 16)]
SAND = [(236, 208, 140), (206, 170, 104), (178, 140, 78), (128, 96, 54)]


def body(who):
    """最后一个实格，抠掉手里的兵器；(格子里的图, 脚下原点)"""
    im = Image.open(os.path.join(ART, "e_sami_%s_death.png" % who)).convert("RGBA")
    w = im.width // 8
    a = np.array(im.crop((w * LAST[who], 0, w * LAST[who] + w, im.height)))
    Y, X = np.mgrid[0:a.shape[0], 0:a.shape[1]]
    r, b = a[:, :, 0].astype(int), a[:, :, 2].astype(int)
    v = a[:, :, :3].max(2).astype(int)
    if who == "khan":
        cut = ((Y < 62) & (X >= 107)) | ((X >= 112) & (Y < 72)) | ((X >= 97) & (X <= 103) & (Y >= 75) & (Y <= 84) & (r - b < 24) & (v > 44))
    else:
        (x0, y0), (x1, y1) = AXIS[who]
        L = math.hypot(x1 - x0, y1 - y0)
        d = np.abs((X - x0) * (y1 - y0) - (Y - y0) * (x1 - x0)) / L
        gold = (r > 80) & (r * 10 > b * 14)
        cut = ((d < 3.6) & ((X < 33) | ((X < 38) & gold))) | ((X >= 65) & (X <= 68) & (Y >= 46) & (Y <= 54) & gold) | ((X >= 75) & (Y >= 56) & (Y <= 62))
    a[cut] = 0
    return a


def cell(who, a):
    ax, ay = ANCHOR[who]
    o = np.zeros((FH, FW, 4), np.uint8)
    h, w = a.shape[:2]
    ys, xs = np.nonzero(a[:, :, 3])
    tx, ty = xs - ax + ORG[0], ys - ay + ORG[1]
    ok = (tx >= 1) & (tx < FW - 1) & (ty >= 1) & (ty < FH - 1)
    assert ok.all(), (who, "有像素出格", (~ok).sum())
    o[ty, tx] = a[ys, xs]
    return o


def noise(rng, w, h, s):
    """块状噪声：s 格一个随机值，线性插值"""
    g = rng.random((h // s + 2, w // s + 2))
    y, x = np.mgrid[0:h, 0:w] / float(s)
    i, j = y.astype(int), x.astype(int)
    fy, fx = y - i, x - j
    return (g[i, j] * (1 - fy) + g[i + 1, j] * fy) * (1 - fx) + (g[i, j + 1] * (1 - fy) + g[i + 1, j + 1] * fy) * fx


def crumble(who):
    """身子一小块一小块（2×2）地散：每块有自己的离身时刻，离身以后各飞各的"""
    src = cell(who, body(who))
    rng = np.random.default_rng(20261225 + len(who))
    ys, xs = np.nonzero(src[:, :, 3])
    y0, y1, x0, x1 = ys.min(), ys.max(), xs.min(), xs.max()
    nz = noise(rng, FW, FH, 9) * 0.75 + noise(rng, FW, FH, 4) * 0.25
    T = N * DT
    khan = who == "khan"
    # 离身时刻：哈兰从头和背后往前往下，路加从头往下
    Y, X = np.mgrid[0:FH, 0:FW]
    v = (Y - y0) / float(y1 - y0)
    u = (X - x0) / float(x1 - x0)
    s = v * 0.62 + u * 0.38 if khan else v * 0.94 + np.abs(u - 0.5) * 0.12
    tau = (0.03 + s * (0.66 if khan else 0.56) + (nz - 0.5) * (0.42 if khan else 0.26)) * T
    B = {}
    for y, x in zip(ys, xs):
        B.setdefault((y // 2, x // 2), []).append((y, x))
    out = []
    grains = []
    for (by, bx), px in B.items():
        t0 = float(np.mean([tau[p] for p in px]))
        h = rng.random(6)
        grains.append((by, bx, px, max(0.0, t0), h))
    for f in range(N):
        t = (f + 0.5) * DT
        o = np.zeros((FH, FW, 4), np.uint8)
        fly = []
        for by, bx, px, t0, h in grains:
            if t < t0:
                near = t0 - t
                for y, x in px:
                    o[y, x] = src[y, x]
                    if near < 0.045 and khan:   # 烧到的边：里层暗红，最外一圈发亮
                        o[y, x, :3] = EMBER[(0 if h[1] < 0.55 else 1) if near < 0.018 else 2]
                    elif near < 0.035 and not khan and h[0] < 0.6:
                        o[y, x, :3] = SAND[0 if h[1] < 0.4 else 1]
                continue
            fly.append((by, bx, px, t - t0, h))
        for by, bx, px, a, h in sorted(fly, key=lambda q: -q[3]):
            y, x = by * 2.0, bx * 2.0
            if khan:   # 灰：往身后、往上飘，边飘边散
                life = 0.12 + 0.2 * h[0]
                if a > life or h[5] < 0.45:   # 近一半烧没了，剩下的成灰
                    continue
                k = a / life
                x += -(26 + 58 * h[1]) * a - 40 * a * a
                y += -(8 + 46 * h[2]) * a + 5 * math.sin(6.28 * (h[3] + 2.2 * a))
                c = EMBER[1] if a < 0.05 and h[5] < 0.6 else ASH[min(2, int(h[4] * 3))]
                n = 3 if k < 0.45 and h[3] < 0.5 else 2
            else:      # 沙：直往下掉，落地摊开一点就停住，最后吹散
                gy = ORG[1] + 2.5 - (2.0 + 9.0 * max(0.0, 1.0 - ((x - ORG[0]) / 34.0) ** 2)) * h[2]   # 堆成一个矮包
                fall = math.sqrt(max(0.0, gy - y) * 2.0 / 1500.0)
                if a < fall:
                    x += (h[1] - 0.5) * 34 * a
                    y += 750.0 * a * a
                    n = 2 if h[3] < 0.75 else 1
                else:
                    b = a - fall
                    x += (h[1] - 0.5) * (34 * fall + 26 * (1 - math.exp(-b * 9)))
                    y = gy - 5.0 * max(0.0, 1.0 - b / 0.05) * h[4]
                    if b > 0.06 + 0.3 * h[0] * h[2] ** 0.3 or (b > 0.02 and h[4] > 0.62):   # 从顶上和两头往下薄
                        continue
                    n = 2
                c = SAND[min(3, int(h[5] * 4))]
            for j in range(n):
                for i in range(n):
                    yy, xx = int(round(y)) + j, int(round(x)) + i
                    if 1 <= yy < FH - 1 and 1 <= xx < FW - 1:
                        o[yy, xx] = (*c, 255)
        out.append(o)
    return out


def big(a):
    """放大 8 倍（scale2x 三次），转的时候边不烂"""
    for _ in range(3):
        p = np.pad(a, ((1, 1), (1, 1), (0, 0)))
        c, u, d, l, r = p[1:-1, 1:-1], p[:-2, 1:-1], p[2:, 1:-1], p[1:-1, :-2], p[1:-1, 2:]
        eq = lambda m, n: (m == n).all(2)[:, :, None]
        ok = ~eq(u, d) & ~eq(l, r)
        o = np.zeros((a.shape[0] * 2, a.shape[1] * 2, 4), np.uint8)
        o[0::2, 0::2] = np.where(ok & eq(u, l), u, c)
        o[0::2, 1::2] = np.where(ok & eq(u, r), u, c)
        o[1::2, 0::2] = np.where(ok & eq(d, l), d, c)
        o[1::2, 1::2] = np.where(ok & eq(d, r), d, c)
        a = o
    return a


def spin(who):
    a = np.array(Image.open(os.path.join(ARMS, who + ".png")).convert("RGBA"))
    a[a[:, :, 3] < 128] = 0
    h, w = a.shape[:2]
    b = big(a)
    (x0, y0), (x1, y1) = AXIS[who]
    a0 = math.degrees(math.atan2(y1 - y0, x1 - x0))
    n, a1 = SPIN[who]
    if who == "lion":
        a0 += 360.0   # 往回转：尖从左边落下来
    out = []
    for i in range(n):
        th = math.radians(a0 + (a1 - a0) * i / float(n) + 90.0)   # 存的图尖朝上 = −90°
        o = np.zeros((SP, SP, 4), np.uint8)
        c, s = math.cos(th), math.sin(th)
        for y in range(SP):
            for x in range(SP):
                cnt = {}
                for j in (-0.25, 0.25):
                    for k in (-0.25, 0.25):
                        dx, dy = x + 0.5 + k - SP / 2.0, y + 0.5 + j - SP / 2.0
                        sx = (dx * c + dy * s + w / 2.0) * 8
                        sy = (-dx * s + dy * c + h / 2.0) * 8
                        if 0 <= sx < w * 8 and 0 <= sy < h * 8:
                            q = tuple(int(z) for z in b[int(sy), int(sx)])
                            cnt[q if q[3] else (0, 0, 0, 0)] = cnt.get(q if q[3] else (0, 0, 0, 0), 0) + 1
                        else:
                            cnt[(0, 0, 0, 0)] = cnt.get((0, 0, 0, 0), 0) + 1
                e = cnt.pop((0, 0, 0, 0), 0)
                if e <= 2 and cnt:
                    o[y, x] = max(sorted(cnt), key=lambda z: cnt[z])
        ed = o[:, :, 3] > 0
        assert not (ed[0].any() or ed[-1].any() or ed[:, 0].any() or ed[:, -1].any()), (who, i, "转出格了")
        out.append(o)
    return out, a0


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--preview", default="", help="另存一张 3 倍放大的预览")
    args = ap.parse_args()
    W = max(FW * N, SP * sum(n for n, _ in SPIN.values()))
    sheet = np.zeros((FH * 2 + SP, W, 4), np.uint8)
    want = {}
    x = 0
    for r, who in enumerate(("khan", "lion")):
        for i, im in enumerate(crumble(who)):
            sheet[FH * r:FH * (r + 1), FW * i:FW * (i + 1)] = im
        cells, a0 = spin(who)
        for i, im in enumerate(cells):
            sheet[FH * 2:, x + SP * i:x + SP * (i + 1)] = im
        (px, py), (tx, ty) = AXIS[who]
        cx, cy = (px + tx) * 0.5 - ANCHOR[who][0], (py + ty) * 0.5 - ANCHOR[who][1]
        want[who] = (x, len(cells), cx * 2.0, cy * 2.0)
        x += SP * len(cells)
    assert set(np.unique(sheet[:, :, 3])) <= {0, 255}
    Image.fromarray(sheet, "RGBA").save(OUT, optimize=True)
    print("fall.png %d×%d，%d KB" % (sheet.shape[1], sheet.shape[0], os.path.getsize(OUT) // 1024))
    for who, (sx, n, cx, cy) in want.items():
        print("%s 兵器从 x=%d 起 %d 格；离手那一刻中心离脚下 (%.1f, %.1f) px" % (who, sx, n, cx, cy))
    if args.preview:
        im = Image.new("RGBA", (sheet.shape[1], sheet.shape[0]), (168, 178, 190, 255))
        im.alpha_composite(Image.fromarray(sheet, "RGBA"))
        im.resize((im.width * 2, im.height * 2), Image.NEAREST).convert("RGB").save(args.preview)
    if os.path.exists(GD):
        src = open(GD, encoding="utf-8").read()
        for pat, v in ((r"const FR := Vector2\((\d+), (\d+)\)", (FW, FH)), (r"const ORG := Vector2\((\d+), (\d+)\)", ORG), (r"const N := (\d+)", (N,)), (r"const DT := ([\d.]+)", (DT,))):
            m = re.search(pat, src)
            assert m and tuple(float(q) for q in m.groups()) == tuple(float(q) for q in v), "twin_fall.gd 里 %s 该是 %s" % (pat, v)


if __name__ == "__main__":
    main()
