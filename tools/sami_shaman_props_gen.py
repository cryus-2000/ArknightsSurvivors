#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""雪祀两只（陷落雪祀 / 空洞雪祀）照原作改用的小件（docs/448 §15），烘成一张图 game/themes/sami/fx/shaman/canon.png。

1 纹素 = 2 世界像素，硬边不透明。造型依据是原作骨骼贴图：杖是一根黑枯枝，杖头垂一根黑绳，绳上一颗骨珠、一截骨管，绳端一只根爪；
角上套着骨环、挂着灰布条；脸是一个黑洞。关卡「新部族」「夺树者」：没有树的部族、被腐化的族树。
  绳 rope      结霜的黑绳，根在左、根爪在右（寒链、根爪牵行、木桩之间拉的绳）；陷落霜白，空洞泛紫
  木桩 stake   歪斜的部族枯木桩：枯枝、兽角、骨环、灰布条，四种；倒下的 fallen 两种
  图腾 totem   指路的木图腾桩，桩顶是和它的脸一样的方黑洞：闭着、半睁、睁开
  枯枝 bough   贴着地长出去的结霜枯枝叉；snag 从雪里顶出来的一丛；twig 小的。前一半霜白，后一半枝头带紫腐气
  霜花 rime     寒链抓住的地方贴着地绽开的；vapor 地缝里冒上来的寒气；chip 碎冰
  族树 ftree   完好、腐化、净过（裹一层白霜）
  黑壳 shell   净树时从树身剥下来的
  雪浪 roll    寒灾前沿翻卷的雪，四格；黑雪 flake
  馈赠 gift    根爪攥着的一团光，四格转

每件的位置写在 CELLS 里，跑完核对 shaman_canon.gd 的 CELLS，对不上就报错。
用法（仓库根目录）：py -3.12 tools/sami_shaman_props_gen.py [--preview 图片路径 [--only 名字,…] [--k 3]]
"""
import argparse, math, os, re, sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import knight_props_gen as KN  # noqa: E402
from sami_twin_props_gen import SS, curve as curve_all, grid, vote as vote_all  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "themes", "sami", "fx", "shaman", "canon.png")
GD = os.path.join(ROOT, "game", "themes", "sami", "mech", "shaman_canon.gd")
INK = (12, 10, 14)
WOOD = [(92, 84, 90), (52, 46, 54), (30, 26, 34)]                 # 1–3 枯木：受光、身、背光（原作杖是纯黑，提一档才看得出木头）
BONE = [(248, 232, 196), (222, 186, 134), (150, 110, 72)]         # 4–6 骨：角环、珠、管（原作 #f8e8c4 / #e9c793 / #b98c5a）
RIBB = [(132, 130, 136), (84, 82, 90)]                            # 7–8 灰布条
FROST = [(255, 255, 255), (206, 220, 250), (134, 152, 226), (70, 78, 178)]   # 9–12 霜：白 → 冰靛
ROT = [(206, 140, 255), (134, 62, 206), (70, 28, 118)]            # 13–15 腐气
VOID = [(6, 4, 10)]                                               # 16 黑洞
PAL = WOOD + BONE + RIBB + FROST + ROT + VOID

CELLS = {
    "rope": [0, 0, 240, 18, 2],
    "ftree": [0, 18, 80, 100, 3],
    "roll": [240, 18, 44, 40, 4],
    "bough": [240, 58, 44, 26, 4],
    "flake": [416, 58, 10, 10, 4],
    "shell": [416, 68, 12, 12, 4],
    "gift": [240, 84, 22, 22, 4],
    "chip": [328, 84, 10, 10, 4],
    "stake": [0, 118, 30, 58, 4],
    "totem": [120, 118, 30, 66, 3],
    "fallen": [210, 118, 54, 24, 2],
    "snag": [318, 118, 42, 46, 4],
    "twig": [210, 142, 18, 24, 6],
    "rime": [210, 166, 50, 34, 4],
    "vapor": [410, 166, 20, 36, 5],
}
SIZE = (512, 204)


def curve(X, Y, pts, w0, w1):
    """只在曲线经过的那一块里算（整格算太慢），外面当作不在里面"""
    b = max(w0, w1) + 1.5
    x0, x1 = min(p[0] for p in pts) - b, max(p[0] for p in pts) + b
    y0, y1 = min(p[1] for p in pts) - b, max(p[1] for p in pts) + b
    sl = np.s_[max(0, int((y0 - Y[0, 0]) * SS)):max(0, int((y1 - Y[0, 0]) * SS) + 1), max(0, int((x0 - X[0, 0]) * SS)):max(0, int((x1 - X[0, 0]) * SS) + 1)]
    a, t, s = np.zeros(X.shape, bool), np.zeros(X.shape), np.zeros(X.shape)
    if X[sl].size:
        a[sl], t[sl], s[sl] = curve_all(X[sl], Y[sl], pts, w0, w1)
    return a, t, s


def vote(m, w, h, pal, need, edge):
    """勾边：只挨着雪和霜的地方不用黑边，换成冰靛；脚下的雪堆再浅一档，不像垫了个盘子"""
    im = vote_all(m, w, h, pal, need, edge=edge)
    if edge != INK:
        return im
    on = im[..., 3] > 0
    ink = on & (im[..., :3] == INK).all(2)
    fr = np.zeros(on.shape, bool)
    for c in FROST:
        fr |= on & (im[..., :3] == c).all(2)
    other = on & ~ink & ~fr
    near = lambda q: np.pad(q, 1)[:-2, 1:-1] | np.pad(q, 1)[2:, 1:-1] | np.pad(q, 1)[1:-1, :-2] | np.pad(q, 1)[1:-1, 2:]
    sw = ink & near(fr) & ~near(other)
    im[sw] = (*FROST[3], 255)
    low = sw.copy()
    low[:h - 9] = False
    im[low] = (*FROST[2], 255)
    return im


def limb(X, Y, m, pts, w0, w1, base=1, light=-0.3, frost=0.0, rot=0.0):
    """一根枯枝：左上受光；frost = 从哪一段起梢头结霜（0 = 不结），rot = 从哪一段起染腐气"""
    a, t, s = curve(X, Y, pts, w0, w1)
    w = w0 + (w1 - w0) * t
    v = s / np.maximum(w, 0.3)
    x0, y0 = pts[0]
    x1, y1 = pts[-1]
    if abs(x1 - x0) < abs(y1 - y0) and y1 > y0 or abs(x1 - x0) >= abs(y1 - y0) and x1 < x0:
        v = -v
    tone = np.where(v < light, base, np.where(v < 0.45, base + 1, 3 if base == 2 else base + 2))
    if frost:
        j = t + 0.06 * np.sin(X * 1.7 + Y * 1.1)
        tone = np.where((j > frost) & (v < 0.35), np.where(v < -0.25, 9, 10), np.where((j > frost) & (v < 0.75), 11, tone))
    if rot:
        j = t + 0.05 * np.sin(X * 1.3 - Y * 1.6)
        tone = np.where(j > rot, np.where(v < -0.1, 13, 14), tone)
    m[a] = tone[a]


def ring(X, Y, m, x, y, a, hw, hh=1.5):
    """套在杆上的骨环"""
    c, s = math.cos(a), math.sin(a)
    u, v = (X - x) * c + (Y - y) * s, -(X - x) * s + (Y - y) * c
    on = (np.abs(u) < hw) & (np.abs(v) < hh)
    m[on] = np.where(u[on] < -hw * 0.3, 4, np.where(u[on] < hw * 0.4, 5, 6))


def snow_foot(X, Y, m, cx, by, rx, ry=2.8):
    """脚下堆的雪：几坨大小不一、高低错开的雪包，不是一条平板"""
    m[(Y > by + ry * 0.3)] = 0   # 雪埋住的那截不露出来
    n = max(3, int(rx / 2.6))
    for k in range(n):
        f = (k + 0.5) / n * 2 - 1
        j = math.sin(k * 12.9 + cx * 3.1 + rx)
        x, r = cx + f * rx * 0.86, rx / n * (1.5 + 0.5 * j) * (1.15 - 0.45 * abs(f))
        y = by + 0.9 * math.sin(k * 7.3 + rx) + (0.9 if abs(f) > 0.6 else 0.0)
        q = ((X - x) / r) ** 2 + ((Y - y) / min(ry, r * 0.72)) ** 2
        on = q < 1
        v = (Y - y) / ry
        m[on] = np.where(v[on] < -0.2, 9, np.where(v[on] < 0.45, 10, 11))


def claw(X, Y, m, x, y, s=1.0, frost=0.55, rot=0.0):
    """根爪：四根弯着的细根从一个疙瘩里张开（原作绳端那只）"""
    for dy0, pts in ((-1, [(0, 0), (8, -6), (15, -6), (20, -1)]), (0, [(0, 0), (9, -2), (16, -1), (22, 3)]), (1, [(0, 0), (8, 5), (14, 7), (19, 4)]), (0, [(0, 0), (3, 6), (7, 8), (12, 8)])):
        limb(X, Y, m, [(x + px * s, y + dy0 + py * s) for px, py in pts], 1.7 * s, 0.55, 2, frost=frost, rot=rot)
    on = np.hypot(X - x, Y - y) < 2.8 * s
    m[on] = np.where((X + Y)[on] < x + y, 1, 2)


def rope(k):
    w, h = CELLS["rope"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    cy = 9.0
    mid = cy + 0.7 * np.sin(X * 0.09)
    v = (Y - mid)
    on = (X < 216) & (np.abs(v) < 2.0 + 0.35 * np.sin(X * 0.8))
    tw = np.sin(X * 0.85 + v * 1.5)   # 绞着的两股
    m[on] = np.where(tw[on] > 0.55, 1, np.where(v[on] < 0.6, 2, 3))
    fr = (X < 214) & (v < -0.7) & (v > -3.3 - 0.8 * np.sin(X * 0.37) - 0.6 * np.sin(X * 1.1)) & (np.sin(X * 0.13 + 1.0) + 0.5 * np.sin(X * 0.41) > -0.75)
    m[fr] = np.where(v[fr] < -2.0, 9, 10)
    for q in range(13):   # 底下挂的小冰溜子
        x0 = 10 + q * 16 + 3 * math.sin(q * 2.3)
        ln = 3.0 + 2.2 * abs(math.sin(q * 1.7))
        ic = (np.abs(X - x0) < 1.3 * (1 - (v - 1.4) / ln)) & (v > 1.2) & (v < 1.4 + ln)
        m[ic] = np.where(X[ic] < x0, 10, 11 if k == 0 else 14)
    d = np.abs(X - 172) / 5.4 + np.abs(Y - cy) / 5.0   # 菱形骨珠
    m[d < 1] = np.where((X + Y)[d < 1] < 172 + cy - 2, 4, np.where((X + Y)[d < 1] < 172 + cy + 3, 5, 6))
    m[(np.hypot(X - 172, Y - cy) < 1.2)] = 3
    on = (np.abs(X - 195) < 8) & (np.abs(Y - cy) < 2.9)   # 一截骨管
    m[on] = np.where((Y - cy)[on] < -1, 4, np.where((Y - cy)[on] < 1.2, 5, 6))
    m[on & ((np.abs(X - 190) < 0.7) | (np.abs(X - 200) < 0.7))] = 6
    claw(X, Y, m, 215, cy, 1.0, 0.5 if k == 0 else 0.0, 0.0 if k == 0 else 0.5)
    return vote(m, w, h, PAL, 0.4, edge=INK)


def antler(X, Y, m, x, y, s, k=1.0):
    limb(X, Y, m, [(x, y), (x + s * 6 * k, y - 3 * k), (x + s * 10 * k, y - 9 * k), (x + s * 9 * k, y - 14 * k)], 1.5, 0.6, 4)
    limb(X, Y, m, [(x + s * 5 * k, y - 4 * k), (x + s * 5 * k, y - 8 * k), (x + s * 4 * k, y - 11 * k)], 1.1, 0.5, 4)


def ribbon(X, Y, m, pts, w=1.3):
    a, t, s = curve(X, Y, pts, w, 0.7)
    m[a] = np.where(np.sin(t * 9)[a] > 0, 7, 8)


def stake(i):
    w, h = CELLS["stake"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    cx, by = 15.0, h - 5.0
    lean, top = [(3, -44), (-4, -47), (-2, -39), (5, -46)][i]
    tx, ty = cx + lean, by + top
    ribbon(X, Y, m, [(tx, ty + 9), (tx - 6, ty + 14), (tx - 3, ty + 20), (tx - 8, ty + 27)] if i % 2 == 0 else [(tx, ty + 8), (tx + 6, ty + 13), (tx + 4, ty + 21), (tx + 8, ty + 26)])
    limb(X, Y, m, [(cx, by + 2), (cx + lean * 0.2, by + top * 0.4), (cx + lean * 0.9, by + top * 0.7), (tx, ty)], 3.5, 2.1, 1)
    if i == 0:   # 枯枝叉
        limb(X, Y, m, [(tx, ty + 2), (tx - 3, ty - 3), (tx - 7, ty - 4)], 1.6, 0.6, 1, frost=0.4)
        limb(X, Y, m, [(tx, ty + 2), (tx + 4, ty - 2), (tx + 5, ty - 7)], 1.6, 0.6, 1, frost=0.4)
        limb(X, Y, m, [(cx + 1, by - 20), (cx - 5, by - 25), (cx - 10, by - 24)], 1.4, 0.6, 1, frost=0.5)
    elif i == 1:   # 一对兽角
        antler(X, Y, m, tx + 1, ty + 5, 1, 0.8)
        antler(X, Y, m, tx - 1, ty + 5, -1, 0.7)
    elif i == 2:   # 断头，斜插一根枝
        limb(X, Y, m, [(tx, ty + 5), (tx + 6, ty - 1), (tx + 10, ty - 7)], 1.7, 0.6, 1, frost=0.45)
        limb(X, Y, m, [(tx + 5, ty), (tx + 9, ty + 1), (tx + 13, ty - 1)], 1.1, 0.5, 1, frost=0.5)
        m[(np.abs(X - tx) < 3) & (np.abs(Y - ty + (X - tx) * 0.6) < 1.4)] = 7
    else:   # 角和枝各一
        antler(X, Y, m, tx - 1, ty + 5, -1, 0.85)
        limb(X, Y, m, [(tx, ty + 2), (tx + 2, ty - 3), (tx + 6, ty - 6)], 1.5, 0.6, 1, frost=0.4)
    a = math.atan2(top, lean) + math.pi / 2
    ring(X, Y, m, cx + lean * 0.7, by + top * 0.6, a, 3.7)
    ring(X, Y, m, cx + lean * 0.78, by + top * 0.68, a, 3.5, 1.1)
    on = (np.abs(Y - (by + top * 0.44)) < 2.0) & (np.abs(X - (cx + lean * 0.4)) < 3.9)   # 绳绕了几圈
    m[on] = np.where(np.sin(Y[on] * 3.4) > 0, 3, 1)
    snow_foot(X, Y, m, cx, by + 1, 9.0)
    return vote(m, w, h, PAL, 0.42, edge=INK)


def fallen(i):
    w, h = CELLS["fallen"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    y = h - 8.0
    limb(X, Y, m, [(6, y - 1), (22, y - 3), (36, y - 1), (46, y - 4)], 3.2, 2.0, 1)
    ring(X, Y, m, 34, y - 2.0, -0.1, 1.3, 3.2)
    if i == 0:
        antler(X, Y, m, 44, y - 3, 1, 0.6)
        limb(X, Y, m, [(38, y - 2), (42, y - 9), (48, y - 11)], 1.3, 0.5, 1, frost=0.4)
    else:
        limb(X, Y, m, [(40, y - 2), (45, y - 10), (43, y - 15)], 1.4, 0.5, 1, frost=0.4)
        limb(X, Y, m, [(26, y - 3), (28, y - 9), (33, y - 12)], 1.2, 0.5, 1, frost=0.5)
    m[(np.hypot(X - 6, (Y - y + 1) * 0.9) < 3.0)] = 7   # 断口
    m[(np.hypot(X - 6, (Y - y + 1) * 0.9) < 1.4)] = 3
    snow_foot(X, Y, m, 24, y + 3.6, 20, 3.0)
    return vote(m, w, h, PAL, 0.42, edge=INK)


def totem(i):
    """指路的图腾桩：桩身刻着一道道纹，两侧支着横枝，桩顶一张方脸——和雪祀的脸一样是个黑洞"""
    w, h = CELLS["totem"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    cx, by = 15.0, h - 5.0
    antler(X, Y, m, cx + 4, 17, 1, 0.95)
    antler(X, Y, m, cx - 4, 17, -1, 0.95)
    ribbon(X, Y, m, [(cx + 6, 34), (cx + 10, 40), (cx + 7, 47), (cx + 11, 54)])
    ribbon(X, Y, m, [(cx - 6, 34), (cx - 9, 41), (cx - 6, 46)])
    on = (np.abs(X - cx) < 5.0 - (by - Y) * 0.02) & (Y > 32) & (Y < by + 1)
    q = (X - cx) / 5.0
    m[on] = np.where(q[on] < -0.4, 1, np.where(q[on] < 0.4, 2, 3))
    for y0 in (44, 47, 54):   # 刻纹：一层层折线
        m[on & (np.abs((Y - y0) - np.abs(X - cx) * 0.5) < 0.75)] = 5
    limb(X, Y, m, [(cx - 4, 51), (cx - 9, 48), (cx - 12, 50)], 1.4, 0.6, 1, frost=0.5)
    ang = np.arctan2((Y - 25) / 12.0, (X - cx) / 9.6)   # 头：一圈毛帽，底下尖出毛领，中间一张黑洞脸
    rr = np.hypot((X - cx) / 9.6, (Y - 25) / 12.0)
    fur = rr < 0.88 + 0.13 * np.abs(((ang * 14 / math.tau) % 1) * 2 - 1)
    lt = (Y - 25) / 12.0 + (X - cx) / 9.6 * 0.5
    m[fur] = np.where(lt[fur] < -0.25, 9, np.where(lt[fur] < 0.55, 10, 11))
    m[fur & (np.abs(np.sin(ang * 7)) < 0.2) & (rr > 0.72)] = 11
    ph = [0.0, 3.2, 6.6][i]
    face = (np.abs(X - cx) < 5.6) & (np.abs(Y - 26) < 6.6) & (np.abs(X - cx) + np.abs(Y - 26) < 10.6)
    m[face] = np.where((Y - 26)[face] < -3, 1, 2)   # 没睁开时是块木头脸
    hole = face & (np.abs(Y - 26) < ph)
    m[hole] = 16
    if i == 0:
        m[face & (np.abs(Y - 26) < 0.8) & (np.abs(X - cx) < 4.4)] = 16
    elif i == 2:
        d = np.hypot(X - cx, Y - 26)
        m[hole & (d < 2.9)] = 11
        m[hole & (d < 1.7)] = 9
    ring(X, Y, m, cx, 38.5, 0.0, 5.4, 1.2)
    snow_foot(X, Y, m, cx, by + 1, 10.5, 3.0)
    return vote(m, w, h, PAL, 0.42, edge=INK)


def forks(X, Y, m, root, ang, L, wd, rng, frost, rot, depth=0):
    """一根枯枝和它岔出去的几根"""
    x, y = root
    c, s = math.cos(ang), math.sin(ang)
    b = rng.uniform(-0.18, 0.18) * L
    p = [(x, y), (x + c * L * 0.4 - s * b, y + s * L * 0.4 + c * b), (x + c * L * 0.75 - s * b * 0.6, y + s * L * 0.75 + c * b * 0.6), (x + c * L, y + s * L)]
    if depth < 2:
        for q, sg in ((0.42, 1), (0.62, -1)) if depth == 0 else ((0.55, rng.choice([-1, 1])),):
            bx = x + c * L * q - s * b * 0.8 * math.sin(math.pi * q)
            byy = y + s * L * q + c * b * 0.8 * math.sin(math.pi * q)
            forks(X, Y, m, (bx, byy), ang + sg * rng.uniform(0.55, 0.85), L * rng.uniform(0.38, 0.5), wd * 0.6, rng, frost, rot, depth + 1)
    limb(X, Y, m, p, wd, 0.6, 1, frost=(frost if depth == 0 else 0.2 if frost else 0.0), rot=(0.6 if depth == 0 else 0.35) if rot else 0.0)


def bough(i):
    kind, k = divmod(i, 2)
    w, h = CELLS["bough"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    forks(X, Y, m, (0.5, h / 2), 0.0, 42.0, 2.7, np.random.default_rng(12 + k * 5), 0.35, kind)
    return vote(m, w, h, PAL, 0.36, edge=INK)


def snag(i):
    kind, k = divmod(i, 2)
    w, h = CELLS["snag"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    rng = np.random.default_rng(40 + k)
    cx, by = w / 2, h - 5.0
    for x0, a, L, wd in ([(-1, -1.85, 26, 2.6), (3, -1.05, 27, 2.6), (-5, -2.5, 19, 2.0), (1, -1.5, 37, 3.2), (6, -0.6, 17, 1.8)], [(2, -1.72, 38, 3.2), (-4, -2.25, 25, 2.6), (6, -0.85, 24, 2.4), (-7, -2.75, 15, 1.7)])[k]:
        forks(X, Y, m, (cx + x0, by + 1), a, L, wd, rng, 0.3, kind, 1)
    snow_foot(X, Y, m, cx, by + 1, 13, 3.2)
    return vote(m, w, h, PAL, 0.38, edge=INK)


def twig(i):
    kind, k = divmod(i, 3)
    w, h = CELLS["twig"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    rng = np.random.default_rng(70 + k)
    cx, by = w / 2, h - 4.0
    for x0, a, L in ([(0, -1.7, 17), (1, -0.9, 11)], [(-1, -1.3, 18), (0, -2.3, 11)], [(0, -1.9, 14), (1, -1.15, 16)])[k]:
        forks(X, Y, m, (cx + x0, by + 1), a, L, 1.6, rng, 0.3, kind, 1)
    snow_foot(X, Y, m, cx, by + 1, 6.0, 2.2)
    return vote(m, w, h, PAL, 0.36, edge=INK)


def spike(X, Y, m, x, y, a, L, r):
    """一根冰棱：左面亮、右面冰靛"""
    d = (math.sin(a), -math.cos(a))
    u = (X - x) * d[0] + (Y - y) * d[1]
    v = (X - x) * -d[1] + (Y - y) * d[0]
    hw = r * np.where(u < L * 0.35, 0.8 + 0.2 * u / (L * 0.35), np.maximum(0, (L - u) / (L * 0.65)))
    on = (u > 0) & (u < L) & (np.abs(v) < hw)
    q = v / np.maximum(hw, 0.2)
    m[on] = np.where(q[on] < -0.35, 9, np.where(q[on] < 0.1, 10, np.where(q[on] < 0.62, 11, 12)))
    m[on & (np.abs(q - 0.1) < 0.12)] = 9


def rime(i):
    """贴着地绽开的霜花：六瓣宽叶、瓣头是圆的，瓣和瓣之间露着靛色的缝，和地面一样压扁。骨朵 → 半开 → 全开 → 碎成几瓣。不许画成冰锥（12-26 用户：尖刺用得太多）"""
    w, h = CELLS["rime"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    cx, by = w / 2, h / 2 + 0.5
    k = [0.4, 0.72, 1.0, 1.0][i]
    for n, L, wd, a0 in ((6, 23.5, 6.6, 0.26), (6, 14.0, 4.6, 0.26 + math.pi / 6)):
        for a in sorted((a0 + math.tau * q / n for q in range(n)), key=math.sin):
            l = L * k * (0.93 + 0.07 * math.sin(a * 5 + 1))
            off = 3.4 if i == 3 and L > 20 else 0.0                                          # 碎了：外圈一瓣瓣崩开
            dx, dy = X - cx - math.cos(a) * off, (Y - by) / 0.62 - math.sin(a) * off
            u, v = (dx * math.cos(a) + dy * math.sin(a)) / l, -dx * math.sin(a) + dy * math.cos(a)
            hw = wd * (0.6 + 0.4 * k) * np.sqrt(np.clip(1 - ((u - 0.66) / np.where(u > 0.66, 0.34, 0.72)) ** 2, 0, 1)) * (0.8 + 0.2 * np.cos(np.clip(u - 0.66, -1, 1) * 9))
            out = (u > 0.0) & (u < 1.04) & (np.abs(v) < hw + 1.15)
            m[out] = 12
            on = (u > 0.05) & (u < 1) & (np.abs(v) < hw)
            if i == 3:
                on &= np.abs(np.sin(u * 5.4 + a * 3)) > 0.2
            z = v / np.maximum(hw, 0.3)
            m[on] = np.where(z < 0.1, np.where(u > 0.5, 9, 10), np.where(u > 0.62, 10, 11))[on]
            m[on & (np.abs(z) < 0.12) & (u < 0.86)] = 11                                     # 中脉
            m[on & (np.abs(np.abs(z) - (u * 9 % 2.2) * 0.5) < 0.13) & (u > 0.25) & (u < 0.8) & (L > 20)] = 11   # 羽状的细脉
    e = np.hypot(X - cx, (Y - by) / 0.7)
    m[e < 3.4 * k] = 9
    m[e < 1.5 * k] = 12
    return vote(m, w, h, PAL, 0.4, edge=(20, 22, 62))


def vapor(i):
    """地缝里冒上来的寒气：一缕粗、一缕细的薄雾往上飘，根上细、越高越宽越散，半透明、不勾边（勾了边就像一根根白骨头）。冒头 → 往上窜 → 最高 → 从根上断开 → 散"""
    w, h = CELLS["vapor"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    cx, by = w / 2, h - 1.5
    lo, hi = [(0, 11), (0, 22), (1, 33), (12, 34), (22, 35)][i]
    yy = by - Y
    for s, (ph, amp, wd, dx, fr) in enumerate([(0.2, 3.6, 1.25, -1.0, 0.21), (0.9, 2.2, 0.62, 4.2, 0.27)]):   # 一缕主的、一缕细的，往同一边飘，不绞成麻花
        c = cx + dx * np.clip(yy / 9.0, 0.0, 1.3) + amp * np.sin(yy * fr + ph - i * 0.55) * np.clip(yy / 16.0, 0.1, 1.0)
        t = np.clip((yy - lo) / max(hi - lo, 1), 0, 1)
        hw = wd * (1.1 + 3.6 * np.sin(np.pi * t ** 0.8) ** 0.8 * (0.45 + yy / 46.0)) * (0.8 if i == 4 else 1.0)
        z = (X - c) / np.maximum(hw, 0.1)
        on = (yy > lo + 3 * s) & (yy < hi - (hi - lo) * 0.34 * s) & (np.abs(z) < 1)
        if i >= 3:                                                   # 散的时候中间一段段断开
            on &= np.sin(yy * 0.75 + s * 2.0) > (-0.55 if i == 3 else -0.05)
        m[on & (m == 0)] = 11
        m[on & (np.abs(z + 0.15) < 0.62)] = 10
        m[on & (np.abs(z + 0.25) < 0.3) & (i < 4)] = 9
    im = vote(m, w, h, PAL, 0.4, edge=None)
    a = im[..., 3].astype(float)
    lum = im[..., :3].sum(2)
    a *= np.where(lum > 700, 0.86, np.where(lum > 560, 0.62, 0.4))
    im[..., 3] = a.astype(np.uint8)
    return im


def chip(i):
    w, h = CELLS["chip"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    a = [0.5, 1.9, -0.7, 2.7][i]
    L = [8.6, 7.4, 8.0, 6.6][i]
    spike(X, Y, m, w / 2 - math.sin(a) * L / 2, h / 2 + math.cos(a) * L / 2, a, L, 2.2)
    return vote(m, w, h, PAL, 0.4, edge=(20, 22, 62))


def shell(i):
    w, h = CELLS["shell"][2:4]
    X, Y = grid(w, h)
    x, y = X - w / 2, Y - h / 2
    a = [0.4, -0.5, 1.2, 2.2][i]
    u, v = x * math.cos(a) + y * math.sin(a), -x * math.sin(a) + y * math.cos(a)
    m = np.zeros(X.shape, int)
    on = (np.abs(u) < [4.6, 4.0, 4.8, 3.6][i]) & (np.abs(v - 0.05 * u * u) < 2.0)
    m[on] = np.where(v[on] < -0.4, 14, np.where(v[on] < 0.6, 3, 2))
    return vote(m, w, h, PAL, 0.4, edge=INK)


def flake(i):
    """黑雪：六角雪花，芯黑，边上一点冰靛"""
    w, h = CELLS["flake"][2:4]
    X, Y = grid(w, h)
    x, y = X - w / 2, Y - h / 2
    m = np.zeros(X.shape, int)
    r = np.hypot(x, y)
    a = np.arctan2(y, x) + [0.0, 0.26, 0.5, 0.8][i]
    R = [4.3, 3.6, 4.2, 3.0][i]
    lim = R * (0.42 + 0.58 * np.abs(np.cos(a * 3)) ** 2.4)
    on = r < lim
    m[on] = np.where(r[on] > R * 0.72, 12, 16)
    return vote(m, w, h, PAL, 0.4, edge=None)


def roll(i):
    """寒灾前沿的雪浪：往前（右）卷的一团，底下压着黑，浪尖甩出碎雪。四格 = 卷了四分之一圈"""
    w, h = CELLS["roll"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    cx, cy = 21.0, 23.0
    x, y = X - cx, (Y - cy)
    r = np.hypot(x / 18.0, y / 15.0)
    a = np.arctan2(y, x)
    ph = i * math.tau / 4
    lim = 0.92 + 0.07 * np.sin(a * 5 + ph) + 0.05 * np.sin(a * 9 - ph * 2)
    on = r < lim
    sw = np.sin(a * 1.0 + r * 7.5 - ph)   # 往里卷的旋
    sh = y / 15.0 * 0.9 + x / 18.0 * 0.25
    m[on] = np.where(sh[on] < -0.35, 9, np.where(sh[on] < 0.12, 10, np.where(sh[on] < 0.55, 11, 12)))
    m[on & (sw > 0.72) & (r > 0.2)] = np.where((sh < 0.1), 11, 12)[on & (sw > 0.72) & (r > 0.2)]
    m[on & (sw < -0.86) & (r > 0.3)] = 9
    for q in range(5):   # 浪尖
        b = -1.1 + q * 0.42 + 0.16 * math.sin(ph + q)
        limb(X, Y, m, [(cx + 15 * math.cos(b), cy + 12 * math.sin(b)), (cx + 20 * math.cos(b) + 2, cy + 17 * math.sin(b)), (cx + 21 * math.cos(b) + 4, cy + 16 * math.sin(b) + 3)], 2.4, 0.6, 9)
    on = ((X - cx + 1) / 19) ** 2 + ((Y - (h - 5)) / 3.6) ** 2 < 1
    m[on] = np.where((Y - (h - 5))[on] < 0, 11, 12)
    return vote(m, w, h, PAL, 0.4, edge=(24, 26, 74))


def gift(i):
    """反自然馈赠：根爪攥着的一团光"""
    w, h = CELLS["gift"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    cx, cy = w / 2, h / 2
    r = np.hypot(X - cx, Y - cy)
    m[r < 6.4] = 14
    m[r < 5.0] = 13
    m[r < 3.0] = 9
    for q in range(4):
        a = i * math.tau / 16 + q * math.tau / 4
        p = [(cx + 9.4 * math.cos(a + z) * k, cy + 9.4 * math.sin(a + z) * k) for z, k in ((0, 0.42), (0.25, 0.95), (0.8, 1.0), (1.15, 0.62))]
        limb(X, Y, m, p, 1.6, 0.6, 2)
    return vote(m, w, h, PAL, 0.4, edge=INK)


def ftree(i):
    """族树：粗干、枝干露着，只有枝头积雪；树身系着部族的布条和骨环。1 = 腐化：皮发黑、裂缝里透紫、枝头滴腐气；2 = 净过：整棵裹着白霜"""
    w, h = CELLS["ftree"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    cx, by = 40.0, h - 7.0
    bark = {0: (1, 0), 1: (2, 1), 2: (9, 0)}[i]
    rng = np.random.default_rng(5)
    boughs = [((cx - 1, 46), -2.45, 34, 3.6), ((cx + 2, 44), -0.62, 35, 3.6), ((cx, 38), -1.75, 30, 3.8), ((cx + 1, 36), -1.2, 31, 3.6), ((cx - 3, 54), -2.85, 25, 2.6), ((cx + 4, 56), -0.28, 24, 2.6)]
    tips = []

    def grow(root, ang, L, wd, d):
        x, y = root
        c, s = math.cos(ang), math.sin(ang)
        b = rng.uniform(-0.16, 0.16) * L
        p = [(x, y), (x + c * L * 0.4 - s * b, y + s * L * 0.4 + c * b), (x + c * L * 0.75 - s * b, y + s * L * 0.75 + c * b), (x + c * L, y + s * L)]
        if d < 2:
            for q, sg in ((0.45, 1), (0.68, -1)):
                grow((x + c * L * q - s * b * 0.75, y + s * L * q + c * b * 0.75), ang + sg * rng.uniform(0.45, 0.75), L * rng.uniform(0.42, 0.55), wd * 0.6, d + 1)
        limb(X, Y, m, p, wd, 0.7, bark[0], rot=0.55 if i == 1 and d else 0.0)
        tips.append((x + c * L * 0.8, y + s * L * 0.8, 5.4 - d * 1.1))
    for r0, a, L, wd in boughs:
        grow(r0, a, L, wd, 0)
    base = m.copy()
    for x, y, r in tips:   # 枝头的雪：上面平、下面锯齿
        on = ((X - x) / (r * 1.15)) ** 2 + ((Y - y + 1.6) / (r * 0.7)) ** 2 + 0.3 * np.sin(X * 1.1 + y) < 1
        v = (Y - y + 1.6) / (r * 0.7)
        if i == 1:
            if r > 4:
                m[on] = np.where(v[on] < -0.2, 11, 12)
        else:
            m[on] = np.where(v[on] < -0.1, 9, np.where(v[on] < 0.5, 10, 11))
    a, t, s = curve(X, Y, [(cx, by + 2), (cx - 2, by - 20), (cx + 3, by - 38), (cx, 34)], 8.4, 4.4)   # 树干
    v = s / (8.4 - 4.0 * t)
    tone = np.where(v < -0.35, 0, np.where(v < 0.35, 1, 2)) + bark[0]
    if i == 1:
        tone = np.where(v < -0.45, 1, np.where(v < 0.3, 2, 3))
    grain = (np.sin(X * 1.5 + 2.2 * np.sin(Y * 0.16)) > 0.8) & (np.abs(v) < 0.8)
    tone = np.where(grain, np.minimum(tone + 1, 3 if i < 2 else 12), tone)
    if i == 1:
        ck = np.abs(np.sin(X * 0.55 + 1.7 * np.sin(Y * 0.23) + 0.6)) < 0.13
        tone = np.where(ck & (np.abs(v) < 0.75), 13, tone)
        tone = np.where((np.abs(np.sin(X * 0.55 + 1.7 * np.sin(Y * 0.23) + 0.6)) < 0.26) & (np.abs(v) < 0.75) & ~ck, 15, tone)
    m[a] = tone[a]
    for dx, y1, r in ((-15, by + 1, 3.2), (13, by + 2, 3.0), (-8, by + 4, 2.6), (7, by + 4, 2.4)):   # 根
        limb(X, Y, m, [(cx + dx * 0.3, by - 7), (cx + dx * 0.7, by - 2), (cx + dx, y1)], r + 1.2, 1.0, bark[0])
    ribbon(X, Y, m, [(cx - 7, by - 22), (cx - 2, by - 19), (cx + 6, by - 23)], 1.7)   # 系在树上的布条、骨环
    ribbon(X, Y, m, [(cx + 5, by - 22), (cx + 9, by - 16), (cx + 6, by - 9), (cx + 10, by - 3)], 1.5)
    ring(X, Y, m, cx, by - 27, 0.0, 6.2, 1.2)
    snow_foot(X, Y, m, cx, by + 1.5, 23, 3.6)
    if i == 1:
        for x, y, r in tips[::2]:   # 枝头往下滴的腐气
            limb(X, Y, m, [(x, y + 1), (x + 0.6, y + 5), (x, y + 8)], 1.4, 0.6, 13)
    return vote(m, w, h, PAL, 0.4, edge=INK if i < 2 else (52, 62, 120))


MAKE = {"rope": rope, "stake": stake, "fallen": fallen, "totem": totem, "bough": bough, "snag": snag, "twig": twig, "rime": rime, "vapor": vapor, "chip": chip, "shell": shell, "flake": flake, "roll": roll, "gift": gift, "ftree": ftree}


def check_gd():
    if not os.path.exists(GD):
        return
    s = open(GD, encoding="utf-8").read()
    blk = s[s.index("const CELLS"):]
    blk = blk[:blk.index("\n}")]
    got = {k: [int(x) for x in v.split(",")] for k, v in re.findall(r'"(\w+)":\s*\[([\d, ]+)\]', blk)}
    if got != CELLS:
        sys.exit("shaman_canon.gd 的 CELLS 对不上：%s" % {k: (got.get(k), CELLS.get(k)) for k in set(got) | set(CELLS) if got.get(k) != CELLS.get(k)})


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--preview")
    ap.add_argument("--only")
    ap.add_argument("--k", type=int, default=3)
    a = ap.parse_args()
    sheet = np.zeros((SIZE[1], SIZE[0], 4), np.uint8)
    for n, (x, y, w, h, c) in CELLS.items():
        if a.only and n not in a.only.split(","):
            continue
        for i in range(c):
            box = sheet[y:y + h, x + i * w:x + (i + 1) * w]
            if box[..., 3].any():
                sys.exit("%s 第 %d 格压到别的格子上了" % (n, i))
            box[:] = MAKE[n](i)
    im = Image.fromarray(sheet, "RGBA")
    if a.preview:
        bg = Image.new("RGBA", im.size, (150, 172, 198, 255))
        bg.alpha_composite(im)
        bg = bg.crop(im.getbbox())
        bg.resize((bg.width * a.k, bg.height * a.k), Image.NEAREST).convert("RGB").save(a.preview)
        return
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    im.save(OUT)
    check_gd()
    print(OUT, im.size, "不透明 %.0f%%" % (100 * (sheet[..., 3] > 0).mean()))


if __name__ == "__main__":
    main()
