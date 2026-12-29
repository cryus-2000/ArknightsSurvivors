# 利刃刀光像素帧条（协调人 11-30：刀光要像素手绘多帧斩击，按精灵像素尺度、硬边、有限调色板，不是几何月牙）
# 1 美术格 = 2 世界像素。扇形斩：枢轴在帧左中，0° 朝右；整圈斩：枢轴在帧中心。
# 7 帧：0 刃尖起光 → 1 扫 45% → 2 扫 85% → 3 满弧爆亮（白热） → 4 残留 → 5 碎散 → 6 余烬
import math, sys, random
from PIL import Image

OUT = sys.argv[1]
OL = (6, 3, 8, 255)
BK = (16, 9, 15, 255)
BK2 = (38, 14, 20, 255)
RED = (150, 18, 24, 255)
RED2 = (232, 52, 38, 255)
HOT = (255, 246, 232, 255)
HOT2 = (255, 196, 150, 255)
NF = 7


def h(x, y, s):
    return ((x * 73856093) ^ (y * 19349663) ^ (s * 83492791)) & 0xFFFF


def frame(Rt, half, full, k):
    pad = 6
    if full:
        W = H = 2 * Rt + 2 * pad
        cx, cy = W // 2, H // 2
    else:
        W = Rt + 2 * pad
        H = int(2 * Rt * math.sin(min(half + 0.2, math.pi / 2))) + 2 * pad
        cx, cy = pad, H // 2
    im = Image.new("RGBA", (W, H))
    p = im.load()
    e0, e1 = -half, half
    sweep = [0.08, 0.45, 0.85, 1.0, 1.0, 1.0, 1.0][k]
    tail = [0.0, 0.0, 0.0, 0.0, 0.15, 0.55, 0.82][k]
    thick = [0.35, 0.8, 1.0, 1.0, 0.85, 0.6, 0.35][k]
    frag = [0.0, 0.0, 0.0, 0.0, 0.12, 0.45, 0.75][k]
    hd = e0 + (e1 - e0) * sweep
    tl = e0 + (e1 - e0) * tail
    tmax = Rt * 0.42 * thick
    for y in range(H):
        for x in range(W):
            dx, dy = x + 0.5 - cx, y + 0.5 - cy
            r = math.hypot(dx, dy)
            if r > Rt + 1 or r < 2:
                continue
            th = math.atan2(dy, dx)
            if full:
                th = (th - e0) % (2 * math.pi) + e0   # 整圈：从 e0 起算
            if th < tl - 0.02 or th > hd + 0.02:
                continue
            f = min(1.0, max(0.0, (th - e0) / (e1 - e0)))
            if full:
                dh = max(0.0, (hd - th)) / 2.2
                t = 3 + tmax * 0.75 * max(0.45, 1.0 - dh)
            else:
                t = 2 + tmax * (f ** 1.2) * ((1 - f) ** 0.3) / 0.47
            if k <= 2:   # 扫动中：刀头收成尖（刀头后 0.3 弧度内变薄），不是平切口
                t = 2 + (t - 2) * min(1.0, max(0.0, (hd - th) / 0.3)) ** 0.6
            inner = Rt - t
            if r < inner - 1:
                continue
            # 碎散：哈希块洞（2×2 块），尾部先碎
            if frag > 0:
                bx, by = x // 2, y // 2
                fk = frag * (1.4 - (th - tl) / max(0.01, hd - tl))
                if (h(bx, by, k) % 1000) / 1000.0 < fk:
                    continue
            # 描边
            if r > Rt or r < inner or th < tl or th > hd:
                p[x, y] = OL
                continue
            d = Rt - r            # 离外沿（刃口）
            u = d / max(1.0, t)   # 0 刃口 → 1 刀背
            headness = 1.0 - min(1.0, (hd - th) / 0.35)   # 刀头附近
            hot = k == 3 or (k <= 2 and headness > 0.5)
            if d < 2.0 + (1.6 if hot else 0.0):
                c = HOT
            elif d < 4.6 and hot:
                c = HOT2
            elif u < 0.3:
                c = RED2 if (headness > 0.3 or k == 3) else RED
            elif u < 0.42:
                c = RED
            else:
                c = BK2 if ((x + y) % 2 == 0 and u < 0.6) else BK
            # 尾巴抖散：尾段 15% 棋盘去点
            if f < (tl - e0) / (e1 - e0) + 0.12 and (x + y) % 2 == 1 and not full:
                continue
            p[x, y] = c
    # 速度线：扫的过程中弧内 2 道断续短线
    if k in (1, 2, 3):
        rnd = random.Random(k)
        for ri, rr in enumerate([Rt * 0.66, Rt * 0.5]):
            a = tl
            while a < hd:
                seg = rnd.uniform(0.06, 0.18)
                for s in range(int(seg * rr)):
                    aa = a + s / rr
                    if aa > hd:
                        break
                    xx, yy = int(cx + math.cos(aa) * rr), int(cy + math.sin(aa) * rr)
                    if 0 <= xx < W and 0 <= yy < H and p[xx, yy][3] == 0:
                        p[xx, yy] = HOT2 if ri == 0 else RED2
                a += seg + rnd.uniform(0.1, 0.25)
    return im


def strip(name, Rt, half, full):
    fr = [frame(Rt, half, full, k) for k in range(NF)]
    W, H = fr[0].size
    s = Image.new("RGBA", (W * NF, H))
    for i, f in enumerate(fr):
        s.paste(f, (i * W, 0))
    s.save(OUT + name + ".png")
    print(name, W, H)


# 11-30 新节奏表（docs/393 §15）：大横斩 / 接斩 / 收尾斩统一 90°（r180 / r150 共用 r180），旋身 r130 / r90 / r50；挥刃空挥 r70
strip("slash_r300", 150, math.pi / 3 + 0.12, False)
strip("slash_r180", 90, math.pi / 4 + 0.12, False)
strip("slash_r70", 35, math.pi / 4 + 0.12, False)
strip("spin_r200", 100, math.pi + 0.12, True)
strip("spin_r130", 65, math.pi + 0.12, True)
strip("spin_r90", 45, math.pi + 0.12, True)
strip("spin_r50", 25, math.pi + 0.12, True)
