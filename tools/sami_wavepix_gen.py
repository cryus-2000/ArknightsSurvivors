# 利刃刃波（剑气月牙）像素帧条（协调人 11-30：刃波 / 剑气要像素多帧质感，同一套 7 色、硬边，月牙有拖影和碎散，不要几何平涂月牙）
# 1 美术格 = 2 世界像素；月牙凸面朝右（= 飞行方向），帧中心 = 弹体中心。
# 9 帧：0 显形细缝 → 1 长到 3/4 → 2 满形白热（hold 结束、要飞了）→ 3 / 4 飞行两帧交替（刃口白光闪动）
#      → 5 / 6 碎散（2×2 块崩开、往后飘）→ 7 拖影实（暗红剪影）→ 8 拖影虚（7 的棋盘半透）
# 用法：python tools/sami_wavepix_gen.py <输出目录/>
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
S = 30          # 帧边长（美术格）
A = 13.0        # 月牙外弧半径
T = 6.0         # 中间最厚处
NF = 9


def crescent(span, thick, shift=0.0):
    """返回 {(x,y): 离前沿距离}；span = 上下半长，thick = 最厚处"""
    cx, cy = S / 2 + 3.0 + shift, S / 2
    ox = cx - A            # 外弧圆心
    ix = ox - thick        # 内弧圆心（同半径往后挪）
    m = {}
    for y in range(S):
        for x in range(S):
            px, py = x + 0.5, y + 0.5
            if abs(py - cy) > span:
                continue
            do = math.hypot(px - ox, py - cy)
            di = math.hypot(px - ix, py - cy)
            if do <= A and di > A:
                m[(x, y)] = A - do
    return m


def paint(im, m, hot=False, pal="fly", blink=0):
    p = im.load()
    for (x, y), d in m.items():
        if pal == "ghost":
            c = RED if d < 1.6 else BK2
        elif hot:
            c = HOT if d < 2.2 else (HOT2 if d < 3.2 else RED2)
        else:
            if d < 1.0:
                c = HOT if (y + blink) % 3 != 0 else HOT2
            elif d < 2.2:
                c = RED2
            elif d < 3.6:
                c = RED
            else:
                c = BK
        p[x, y] = c
    # 1 格描边
    for (x, y) in list(m.keys()):
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            q = (x + dx, y + dy)
            if q not in m and 0 <= q[0] < S and 0 <= q[1] < S and p[q][3] == 0:
                p[q] = OL


def frame(k):
    im = Image.new("RGBA", (S, S))
    rnd = random.Random(31 + k)
    if k == 0:
        paint(im, crescent(5.0, 2.2), hot=True)
    elif k == 1:
        paint(im, crescent(9.0, 4.0))
    elif k == 2:
        paint(im, crescent(11.5, T), hot=True)
    elif k in (3, 4):
        paint(im, crescent(11.5, T), blink=k)
    elif k in (5, 6):
        m = crescent(11.5, T, shift=-1.0 if k == 5 else -3.0)
        tmp = Image.new("RGBA", (S, S))
        paint(tmp, m)
        tp = tmp.load()
        p = im.load()
        keep = 0.62 if k == 5 else 0.3
        for by in range(0, S, 2):
            for bx in range(0, S, 2):
                if rnd.random() > keep:
                    continue
                ox = -rnd.randint(0, 2 if k == 5 else 4)
                oy = rnd.randint(-1, 1) * (1 if k == 5 else 2)
                for yy in range(2):
                    for xx in range(2):
                        sx, sy = bx + xx, by + yy
                        c = tp[sx, sy]
                        if c[3] == 0:
                            continue
                        if k == 6 and c in (HOT, HOT2):
                            c = RED2
                        tx, ty = sx + ox, sy + oy
                        if 0 <= tx < S and 0 <= ty < S:
                            p[tx, ty] = c
    elif k == 7:
        paint(im, crescent(10.0, T - 1.0), pal="ghost")
    elif k == 8:
        tmp = Image.new("RGBA", (S, S))
        paint(tmp, crescent(9.0, T - 2.0), pal="ghost")
        tp = tmp.load()
        p = im.load()
        for y in range(S):
            for x in range(S):
                if tp[x, y][3] and (x + y) % 2 == 0:
                    p[x, y] = tp[x, y]
    return im


s = Image.new("RGBA", (S * NF, S))
for k in range(NF):
    s.paste(frame(k), (k * S, 0))
s.save(OUT + "wave.png")
print("wave", S * NF, S)
