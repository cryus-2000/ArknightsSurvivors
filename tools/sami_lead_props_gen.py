#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""「木裂」埃克提尔尼尔照原作改用的小件（docs/448 §13），烘成一张图 game/themes/sami/fx/lead/canon.png。

1 纹素 = 2 世界像素，硬边不透明。造型依据：
  战士 war / ghost   原作敌人「木裂战士」的骨骼（青兜帽尖喙、鹿角、刻符文的锤），取三个姿势：立锤、扛锤、砸地。war = 盖着雪站在那里的碑（长冬、战士之誓从雪里站起来），
                     bare = 雪被队长冲刺带起的风拂掉以后的同一尊碑；rim = 碑外面一圈两格宽的边（白，画的时候染金：现在冲过去能拂）
                     参照剧情图里他身后那排落满雪、披斗篷、戴尖盔长角的战士；ghost = 青色的影子（英雄之誓）
  荆棘 thorn / twig  树痕部落的荆棘（原作攻击特效里的藤条）：两股绞在一起，根粗梢细，刺朝前弯，朝上的一面落着雪。根在左、梢在右
  手 hand            剥离本我：黑水里伸出来的手，四个姿势
  盔 helm            他留下的盔：剧情图里那顶青色尖喙、带黄色斜纹的头盔，搁在盖雪的木箱上；0 = 暗着，1 = 点亮
  雪花 fl_*          霜息炸开的六角雪花（实机：白到青），三种大小、各两个角度
  黑烟 smoke         自我泯灭时头顶冒的黑烟，五格 = 冒出来 → 散
  脚印 foot          狂奔踩下的脚印，左右各一
  裂冰 ice           黑痕砸裂的冰块，四种
  冰板 plate         重锤砸下去，沿裂缝一块块掀起来的；puff 狂奔的脚印里炸开的霜

每件的位置写在 CELLS 里，跑完核对 lead_canon.gd 的 CELLS，对不上就报错。战士要读原作骨骼 build/prts_ref/_raw/sami_warrior（tools/prts_spine.py 拉，不入库）。
用法（仓库根目录）：py -3.12 tools/sami_lead_props_gen.py [--preview 图片路径 [--only 名字,…] [--k 3]]
"""
import argparse, math, os, re, sys, tempfile

import numpy as np
from PIL import Image
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import knight_props_gen as KN  # noqa: E402
from sami_twin_props_gen import SS, curve, grid, vote  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "themes", "sami", "fx", "lead", "canon.png")
GD = os.path.join(ROOT, "game", "themes", "sami", "mech", "lead_canon.gd")
INK = (12, 12, 16)
BARK = [(104, 86, 82), (60, 46, 48), (38, 29, 33), (22, 17, 22)]   # 荆棘：受光、身、暗、背光
FROST = [(255, 255, 255), (214, 232, 244), (160, 188, 210), (104, 134, 164)]
TEAL = [(206, 255, 244), (120, 226, 208), (58, 160, 150), (26, 96, 98), (12, 50, 58)]
HELM = [(112, 168, 166), (62, 110, 112), (36, 74, 78), (20, 44, 50)]
YEL = [(226, 222, 76), (177, 177, 41)]
WATER = [(120, 146, 168), (44, 52, 70), (20, 22, 32), (8, 8, 13)]   # 黑水：一线冷光、身、暗、最深

CELLS = {
    "thorn": [0, 0, 320, 40, 2],
    "twig": [640, 0, 150, 30, 2],
    "war": [0, 40, 56, 52, 3],
    "ghost": [168, 40, 56, 52, 3],
    "hand": [336, 40, 34, 52, 4],
    "helm": [472, 40, 36, 38, 2],
    "fl_l": [544, 40, 43, 43, 2],
    "fl_m": [630, 40, 25, 25, 2],
    "fl_s": [680, 40, 13, 13, 2],
    "smoke": [706, 40, 24, 28, 5],
    "foot": [630, 68, 11, 8, 2],
    "ice": [630, 77, 20, 18, 4],
    "bare": [0, 96, 56, 52, 3],
    "rim": [168, 96, 60, 56, 3],
    "plate": [348, 96, 44, 38, 4],
    "puff": [524, 96, 48, 42, 4],
}
SIZE = (940, 152)


def ramp(im, t, cols):
    n = len(cols)
    k = np.clip((t * n).astype(int), 0, n - 1)
    out = np.zeros(im.shape[:2] + (4,), np.uint8)
    for i, c in enumerate(cols):
        out[k == i] = (*c, 255)
    return out


def ring_of(a):
    p = np.pad(a, 1)
    return (p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:]) & ~a


# ---- 荆棘：主藤 + 绞在外面的一股，刺一根根从藤上长出来，越往梢越细
def bramble(cell, i, L, w0, w1, amp):
    w, h = CELLS[cell][2:4]
    X, Y = grid(w, h)
    rng = np.random.default_rng(90 + i * 7 + w)
    m = np.zeros(X.shape, int)
    cy = h / 2
    ph = rng.uniform(0, 6.28, 4)

    def mid(x):
        f = np.clip(x / L, 0, 1)
        return cy + amp * (np.sin(x * 0.045 + ph[0]) * 0.7 + np.sin(x * 0.11 + ph[1]) * 0.35) * np.clip(x / 26, 0, 1) * (1 - 0.35 * f)

    def rad(x):
        f = np.clip(x / L, 0, 1)
        return (w0 + (w1 - w0) * f ** 0.8) * (1 + 0.1 * np.sin(x * 0.21 + ph[2]))
    # 刺先画，根压在藤底下
    x = 9.0
    s = 1 if i else -1
    while x < L - 6:
        f = x / L
        ln = (11.0 - 5.2 * f) * rng.uniform(0.8, 1.12) * (h / 40) ** 0.7
        r = float(rad(np.array(x)))
        by = float(mid(np.array(x))) + s * r * 0.6
        c0, c1 = int(max(0, x - 5) * SS), int(min(w, x + ln + 6) * SS)   # 只在这根刺周围那一小块里算
        sub = m[:, c0:c1]
        a, t, sd = curve(X[:, c0:c1], Y[:, c0:c1], [(x, by), (x + ln * 0.2, by + s * ln * 0.6), (x + ln * 0.9, by + s * ln * 0.92)], 2.5 - 0.9 * f, 0.2)
        sub[a] = np.where((t > 0.66)[a], 7, np.where((sd * s > 0.1)[a], 2, 3))
        x += rng.uniform(10.0, 16.0) * (1 - 0.35 * f)
        s = -s if rng.random() < 0.8 else s
    for q in range(2):   # 第二股绕着主藤走，一会儿在前一会儿在后
        d2 = mid(X) + np.sin(X * 0.13 + ph[3]) * rad(X) * 1.05
        front = np.cos(X * 0.13 + ph[3]) > 0
        r2 = rad(X) * 0.5
        on = (np.abs(Y - d2) < r2) & (X > 2) & (X < L - 14) & (front if q else ~front)
        v = (Y - d2) / np.maximum(r2, 0.1)
        if q == 0:
            m[on] = np.where(v[on] < -0.2, 3, 4)
        else:
            m[on] = np.where(v[on] < -0.35, 1, np.where(v[on] < 0.35, 2, 4))
        if q == 0:   # 主藤压在后半股上
            v0 = (Y - mid(X)) / np.maximum(rad(X), 0.1)
            body = (np.abs(v0) < 1) & (X > 0) & (X < L)
            grain = np.sin(X * 0.9 + v0 * 3.1 + np.sin(X * 0.17) * 2) > 0.72
            m[body] = np.where(v0[body] < -0.45, 1, np.where(v0[body] < 0.25, 2, np.where(v0[body] < 0.7, 3, 4)))
            m[body & grain & (np.abs(v0) < 0.7)] = 4
    # 朝上的一面断断续续落着雪
    top = np.abs(Y - (mid(X) - rad(X) * 0.82)) < 1.3 * (1 - 0.5 * X / L)
    m[top & (np.sin(X * 0.07 + ph[1] * 2) + 0.5 * np.sin(X * 0.19 + ph[2]) > 0.25) & (X < L * 0.9) & (X > 3)] = 5
    im = vote(m, w, h, BARK + [FROST[0], FROST[1], FROST[1]], 0.4, edge=INK)
    return im


def thorn(i):
    return bramble("thorn", i, 316.0, 7.0, 1.5, 3.6)


def twig(i):
    return bramble("twig", i, 147.0, 4.4, 1.1, 2.4)


# ---- 战士：原作骨骼渲染 → 缩到纹素 → 上色
_WAR = {}
SHOTS = [("Attack_A", .1), ("Idle", 0.0), ("Attack_B", .3)]


def shots():
    if not _WAR:
        import prts_spine as S
        raw = os.path.join(S.RAW, "sami_warrior", "enemy_2046_smwar")
        out = tempfile.mkdtemp(prefix="leadprops_")
        fr = S.run_render({"skel": raw + ".skel", "atlas": raw + ".atlas", "out_dir": out, "size": 1200, "flip": False,
                           "frames": [{"name": "w%d" % k, "anim": a, "t": t} for k, (a, t) in enumerate(SHOTS)]})["frames"]
        ims = [Image.open(f["file"]).convert("RGBA") for f in fr]
        ref = ims[0].getbbox()
        foot, k = ref[3], 47.0 / (ref[3] - ref[1])   # 立锤那格从锤顶到脚 47 纹素高（比场上的木裂战士高四分之一，连雪）
        cx = (ref[0] + ref[2]) / 2 + 5 / k
        w, h = CELLS["war"][2:4]
        for i, im in enumerate(ims):
            bw, bh = w / k, h / k
            box = (cx - bw / 2, foot - bh + 3 / k, cx + bw / 2, foot + 3 / k)
            big = im.transform((w * SS, h * SS), Image.Transform.EXTENT, box, Image.Resampling.BICUBIC)
            a = np.asarray(big).astype(float)
            q = a.reshape(h, SS, w, SS, 4).transpose(0, 2, 1, 3, 4).reshape(h, w, -1, 4)
            al = q[..., 3:4]
            rgb = (q[..., :3] * al).sum(2) / np.maximum(al.sum(2), 1)
            _WAR[i] = (rgb, al[..., 0].mean(2) >= 118)
        for f in fr:
            os.remove(f["file"])
        os.rmdir(out)
    return _WAR


def war(i, snow=True):
    rgb, on = shots()[i]
    h, w = on.shape
    lum = (rgb @ [0.3, 0.59, 0.11]) / 255.0
    teal = (rgb[..., 1] - rgb[..., 0]) > 18
    t = np.clip(lum * 1.5, 0, 0.999)
    im = ramp(rgb, 1 - t, [(150, 172, 190), (106, 128, 148), (72, 92, 112), (46, 60, 78), (32, 42, 56)])
    im[teal] = ramp(rgb, 1 - np.clip(lum * 1.9, 0, 0.999), [(126, 170, 178), (84, 130, 140), (54, 94, 106), (36, 66, 78)])[teal]
    # 积雪：从上往下每一列，身子的上表面压一层；越宽的面压得越厚
    rng = np.random.default_rng(31 + i)
    wob = np.round(np.sin(np.arange(w) * 0.9 + i) * 0.8 + rng.uniform(-0.5, 0.5, w)).astype(int)
    for x in range(w if snow else 0):
        y = 0
        while y < h:
            if on[y, x] and (y == 0 or not on[y - 1, x]):
                run = 0
                while y + run < h and on[y + run, x]:
                    run += 1
                d = min(run - 1, (3 if run > 10 else 2 if run > 4 else 1) + max(0, wob[x]))
                for z in range(max(1, d)):
                    if y + z < h:
                        im[y + z, x] = (*(FROST[0] if z < d - 1 else FROST[1]), 255)
                y += run
            else:
                y += 1
    ed = ring_of(on)
    im[~on] = 0
    im[ed] = (22, 30, 42, 255)
    foot = h - 3
    for x in range(w):   # 脚下的雪堆
        u = 1 - ((x - w * 0.42) / 19.0) ** 2
        d = (4.4 if snow else 2.2) * u + math.sin(x * 0.8 + i) * 0.7 if u > 0.06 else 0.0
        for y in range(int(round(foot - d)), h):
            if d > 0.6 and y >= 0:
                im[y, x] = (*(FROST[0] if y < foot - d + 1.6 else FROST[1] if y < foot - d + 3.6 else FROST[2]), 255)
    return im


def rim(i):
    a = ndimage.binary_fill_holes(np.pad(war(i)[..., 3] > 0, 2))   # 只描外圈，锤柄和胳膊中间的空不描
    b = a | ring_of(a)
    b |= ring_of(np.pad(b, 1))[1:-1, 1:-1]
    im = np.zeros(a.shape + (4,), np.uint8)
    im[b & ~a] = 255
    return im


def ghost(i):
    rgb, on = shots()[i]
    lum = (rgb @ [0.3, 0.59, 0.11]) / 255.0
    im = ramp(rgb, 1 - np.clip(lum * 1.75 + 0.06, 0, 0.999), TEAL[1:])
    im[~on] = 0
    inner = on & ~ring_of(~on)
    im[on & ~inner] = (*TEAL[0], 255)   # 影子：外圈一道亮边，不勾黑
    h, w = on.shape
    for y in range(h - 12, h):   # 脚往下散开
        for x in range(w):
            if im[y, x, 3] and [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]][y % 4][x % 4] < (y - (h - 12)) * 1.5:
                im[y, x] = 0
    return im


# ---- 黑水里伸出来的手：小臂、手掌、四指一拇指，指尖勾着往上够
def hand(i):
    w, h = CELLS["hand"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    lean, spread, bend, tall = [(-2.0, 1.0, 0.25, 0.0), (4.0, 0.8, 0.75, 5.0), (0.0, 1.15, 0.1, -3.0), (-5.0, 0.7, 0.9, 7.0)][i]
    cx, py = w / 2 + lean, 21.0 + tall
    a, t, s = curve(X, Y, [(w / 2 - lean * 0.6, h + 2), (w / 2 - lean * 0.4, h - 12), (cx, py + 5)], 5.4, 3.5)
    m[a] = np.where(s[a] < -0.1, 2, 3)
    palm = ((X - cx) / 6.2) ** 2 + ((Y - py) / 5.8) ** 2 < 1
    m[palm] = np.where((X - cx + (Y - py) * 0.4)[palm] < -1.0, 2, 3)
    for k in range(4):
        u = (k - 1.5) / 1.5
        bx, by = cx + u * 4.6, py - 3.6 + abs(u) * 1.4
        ln = [9.5, 12.0, 11.5, 8.5][k]
        ex = bx + u * 5.0 * spread + lean * 0.35
        kn = (bx + (ex - bx) * 0.6 + u * 1.2, by - ln * 0.62)
        tip = (ex + (3.2 if lean >= 0 else -3.2) * bend, by - ln * (1.0 - 0.45 * bend))
        a, t, s = curve(X, Y, [(bx, by + 2), kn, (ex, by - ln * (1.08 - 0.1 * bend)), tip], 1.75, 0.75)
        m[a] = np.where((t > 0.86)[a], 1, np.where(s[a] < 0, 2, 3))
    sd = -1 if lean >= 0 else 1
    a, t, s = curve(X, Y, [(cx + sd * 4.5, py + 2.5), (cx + sd * 10.5, py - 0.5), (cx + sd * 11.5, py - 6.0)], 1.9, 0.8)
    m[a] = np.where((t > 0.84)[a], 1, 2)
    for x0 in (-3.2, 1.8):   # 往下淌的水
        m[(np.abs(X - (w / 2 + x0)) < 0.55) & (Y > py + 8) & (m > 0) & (np.sin(Y * 0.7 + x0) > -0.3)] = 1
    return vote(m, w, h, WATER, 0.42, edge=(4, 4, 8))


# ---- 他留下的盔：雪盖着的木箱上搁一顶青色尖喙盔，侧面两道黄斜纹
def helm(i):
    w, h = CELLS["helm"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)

    def poly(pts, tone, keep=None):
        c = np.zeros(X.shape, bool)
        n = len(pts)
        for q in range(n):
            (x0, y0), (x1, y1) = pts[q], pts[(q + 1) % n]
            c ^= ((y0 > Y) != (y1 > Y)) & (X < (x1 - x0) * (Y - y0) / ((y1 - y0) or 1e-9) + x0)
        m[c & keep if keep is not None else c] = tone
    poly([(5, 25), (31, 25), (32.5, 36), (3.5, 36)], 7)   # 箱子：板、缝、铁角
    for y in (28.6, 32.4):
        poly([(4, y), (32, y), (32, y + 0.9), (4, y + 0.9)], 8)
    poly([(5, 25), (8, 25), (7.4, 36), (3.5, 36)], 8)
    poly([(28, 25), (31, 25), (32.5, 36), (28.8, 36)], 8)
    sx = 25.0 + np.sin(X * 0.7) * 0.9 - 1.9 * np.exp(-((X - 9) / 7) ** 2)
    m[(Y > sx - 2.6) & (Y < sx + 1.6 + np.sin(X * 1.1) * 0.9) & (X > 3) & (X < 33)] = 9
    # 盔：后脑圆、前面一只往右下弯的尖喙
    poly([(6.5, 22.5), (5.5, 15), (8.5, 8.5), (14, 5.2), (20, 5.8), (25, 10), (30, 17), (34, 23.6), (26, 21.5), (20, 23.4), (12, 23.8)], 3)
    poly([(8.5, 8.5), (14, 5.2), (20, 5.8), (25, 10), (19, 11.4), (11, 13)], 2)
    poly([(9.5, 9), (14, 6.2), (18.5, 6.6), (14.5, 9.2)], 1)
    poly([(25, 10), (30, 17), (34, 23.6), (26.5, 19), (19, 11.4)], 2)
    poly([(26, 21.5), (34, 23.6), (26.5, 19), (18, 18.6), (12, 21), (12, 23.8), (20, 23.4)], 4)
    poly([(15.6, 12.4), (18.2, 12.0), (15.4, 19.6), (13.4, 19.8)], 5)
    poly([(20.0, 12.6), (21.8, 12.8), (19.8, 18.4), (18.2, 18.6)], 6)
    m[(Y < 5.2 + 0.09 * (X - 15) ** 2 + 1.8) & (Y > 4 + 0.09 * (X - 15) ** 2) & (X > 9) & (X < 21)] = 9   # 盔顶的雪
    cols = HELM + YEL + [(98, 78, 62), (54, 42, 36), FROST[1]]
    if not i:
        cols = [tuple(int(v * 0.62 + 16) for v in c) for c in cols[:4]] + [(120, 120, 60), (96, 96, 50), (72, 60, 54), (42, 34, 32), FROST[1]]
    return vote(m, w, h, cols, 0.42, edge=INK)


# ---- 六角雪花：六根主枝、每根两对小枝，芯里白、往外变青
def flake(cell, i):
    w, h = CELLS[cell][2:4]
    X, Y = grid(w, h)
    x, y = X - w / 2, Y - h / 2
    r, a = np.hypot(x, y), np.arctan2(y, x) + (math.pi / 6 if i else 0.0)
    st = math.tau / 6
    da = a - np.round(a / st) * st
    al, pe = r * np.cos(da), np.abs(r * np.sin(da))
    R = w / 2 - 1.2
    hw = 0.62 if w < 20 else (0.85 if w < 30 else 1.25)
    on = (pe < hw * (1.15 - 0.5 * al / R)) & (al < R)
    if w > 20:
        for f, ln in ((0.42, 0.34), (0.68, 0.24)):
            on |= (np.abs(al - (R * f + pe * 0.72)) < hw * 0.72) & (pe < R * ln)
    on |= (r < R * 0.24) & (pe < R * 0.16)
    m = np.zeros(X.shape, int)
    m[on] = np.where(r[on] < R * 0.42, 1, np.where(r[on] < R * 0.74, 2, 3))
    return vote(m, w, h, [(255, 255, 255), (206, 250, 246), (120, 222, 216)], 0.34, edge=(30, 92, 104) if w > 20 else None)


def smoke(i):
    w, h = CELLS["smoke"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    k = i / 4.0
    rng = np.random.default_rng(7)
    nz = np.random.default_rng(3).random((h, w))[np.clip(Y.astype(int), 0, h - 1), np.clip(X.astype(int), 0, w - 1)]
    for q in range(6):
        u = q / 5.0
        x = w / 2 + math.sin(u * 5.0 + i * 0.8) * (2.0 + 3.6 * u)
        y = h - 4 - u * (12 + 8 * k)
        r = (4.6 - 1.9 * u) * (0.75 + 0.5 * k) * rng.uniform(0.85, 1.15)
        d = np.hypot(X - x, (Y - y) * 0.92)
        on = (d < r) & (nz > max(0.0, k * 1.5 - 0.75))
        m[on] = np.where((X - x - (Y - y))[on] < -r * 0.5, 1, np.where(d[on] < r * 0.8, 2, 3))
    return vote(m, w, h, [(70, 72, 84), (30, 30, 38), (14, 14, 19)], 0.42, edge=None)


def foot(i):
    w, h = CELLS["foot"][2:4]
    X, Y = grid(w, h)
    y = Y - h / 2 - (0.6 if i else -0.6)
    m = np.zeros(X.shape, int)
    m[((X - 6.8) / 3.4) ** 2 + (y / 2.3) ** 2 < 1] = 1
    m[((X - 2.4) / 1.8) ** 2 + (y / 1.8) ** 2 < 1] = 1
    m[(m == 1) & (y < -0.7)] = 2
    return vote(m, w, h, [(70, 92, 122), (40, 56, 84)], 0.45, edge=None)


def ice(i):
    w, h = CELLS["ice"][2:4]
    X, Y = grid(w, h)
    rng = np.random.default_rng(50 + i)
    n = 5 + i % 2
    pts = [(w / 2 + math.cos(k / n * math.tau + rng.uniform(-.3, .3)) * rng.uniform(6.2, 8.8), h / 2 - 1 + math.sin(k / n * math.tau + rng.uniform(-.3, .3)) * rng.uniform(4.0, 5.6)) for k in range(n)]

    def inside(dy):
        c = np.zeros(X.shape, bool)
        for q in range(n):
            (x0, y0), (x1, y1) = pts[q], pts[(q + 1) % n]
            c ^= ((y0 + dy > Y) != (y1 + dy > Y)) & (X < (x1 - x0) * (Y - y0 - dy) / ((y1 - y0) or 1e-9) + x0)
        return c
    m = np.zeros(X.shape, int)
    for dy in (3.0, 2.0, 1.0):
        m[inside(dy)] = 4
    top = inside(0)
    m[top] = np.where((X + Y * 1.6)[top] < w * 0.5 + h * 0.62, 1, 2)
    m[top & (np.abs((X - w / 2) * 0.6 + (Y - h / 2)) < 0.7)] = 3
    return vote(m, w, h, FROST, 0.42, edge=(26, 40, 62))


def plate(i):
    """锤子砸下去，沿着裂缝一块块掀起来的冰板：0 = 刚翘起一条边，1 = 掀到最高、整面立着，2 = 往外倒，3 = 摔碎了。朝右倒，左边的翻过来。
    厚板子、钝角，沿上还压着雪；不许画成冰锥（12-26 用户：尖刺用得太多）"""
    w, h = CELLS["plate"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    cx, by = w / 2, h - 6.0

    def poly(pts, dx=0.0, dy=0.0):
        c = np.zeros(X.shape, bool)
        for q in range(len(pts)):
            (x0, y0), (x1, y1) = pts[q], pts[(q + 1) % len(pts)]
            x0, x1, y0, y1 = cx + x0 + dx, cx + x1 + dx, by - y0 + dy, by - y1 + dy
            c ^= ((y0 > Y) != (y1 > Y)) & (X < (x1 - x0) * (Y - y0) / ((y1 - y0) or 1e-9) + x0)
        return c

    def board(pts, tx, ty, snow):                                   # 板面 + 往 (tx, ty) 那边露出来的厚度；snow = 压着雪的是第几条边到第几条边
        for q in range(8, 0, -1):
            m[poly(pts, tx * q / 8.0, ty * q / 8.0)] = 5
        f = poly(pts)
        m[f] = 4
        u = (X - cx) * 0.8 - (Y - by) * 0.6
        m[f & ((u + 40) % 17 < 6.5)] = 3                              # 冰面上斜着的大块反光，硬边
        m[f & ((u + 40) % 17 < 1.6)] = 2
        m[f & ~poly(pts, 1.5, 1.2)] = 2                               # 左上受光的那道棱
        cr = np.abs((X - cx) * 0.75 + (Y - by) * 0.5 + 6 + 2.2 * np.sign(np.sin(Y * 0.55))) < 0.55
        m[f & cr] = 5
        for e in snow:                                                # 雪只压在朝上的边，薄薄一条
            (x0, y0), (x1, y1) = pts[e], pts[(e + 1) % len(pts)]
            t = np.clip(((X - cx - x0) * (x1 - x0) + (by - y0 - Y) * (y0 - y1) * -1) / ((x1 - x0) ** 2 + (y1 - y0) ** 2), 0, 1)
            d = np.hypot(X - cx - x0 - t * (x1 - x0), Y - by + y0 + t * (y1 - y0))
            m[d < 1.7 + 0.5 * np.sin(X * 0.9)] = 1

    if i == 0:
        board([(-18, 7), (-13, 13), (3, 11), (6, 14), (18, 6), (9, 0), (-8, 2)], -1.0, 5.0, [1, 3])
    elif i == 1:
        board([(-12, 0), (-17, 19), (-9, 28), (-3, 24), (6, 31), (13, 27), (10, 13), (14, 1)], 5.0, 1.0, [1, 3])
    elif i == 2:
        board([(-9, 0), (-4, 15), (3, 14), (8, 21), (20, 15), (18, 3), (7, 1)], 1.0, 4.6, [0, 2, 3])
    else:
        board([(-20, 1), (-17, 8), (-7, 6), (-5, 1), (-12, -2)], 0, 3.4, [1])
        board([(-3, 2), (-1, 9), (7, 7), (13, 9), (12, 2), (4, -1)], 0, 3.6, [1])
        board([(13, 0), (16, 5), (20, 2), (18, -2)], 0, 2.6, [])
    rng = np.random.default_rng(90 + i)
    for q in range([5, 9, 9, 5][i]):                                 # 脚下崩起来的碎雪
        x, r = cx + rng.uniform(-17, 17), rng.uniform(1.5, 3.4)
        y = by + rng.uniform(0.5, 3.0)
        e = np.hypot((X - x) / r, (Y - y) / (r * 0.8))
        on = e < 1
        m[on] = np.where((Y - y)[on] < 0.2 * r, 1, 2)
    m[(X < 1) | (X > w - 1) | (Y < 1) | (Y > h - 1)] = 0
    return vote(m, w, h, FROST, 0.42, edge=(26, 40, 62))


def puff(i):
    """脚印里炸开的霜：一团雪粉往四面鼓开，外头掉着小雪花。冒头 → 炸开 → 散成几团 → 落下来"""
    w, h = CELLS["puff"][2:4]
    X, Y = grid(w, h)
    m = np.zeros(X.shape, int)
    cx, by = w / 2, h - 7.0
    blobs = [[(0, 4, 6.4), (-7, 2, 4.2), (7, 2, 4.6), (1, 9, 4.0)],
             [(0, 9, 9.0), (-9, 6, 6.6), (10, 7, 6.8), (-6, 16, 6.2), (6, 18, 6.8), (0, 23, 5.4), (-15, 3, 4.0), (16, 3, 4.4), (-14, 13, 3.4), (15, 15, 3.6)],
             [(-13, 4, 5.4), (-17, 8, 3.4), (-9, 7, 3.2), (-12, 19, 5.0), (-7, 22, 3.2), (3, 27, 3.6), (7, 25, 4.8), (13, 13, 5.6), (17, 17, 3.0), (10, 9, 3.4), (4, 2, 4.0), (16, 2, 2.6), (-2, 13, 2.2)],
             [(-15, 2, 3.8), (-10, 1, 3.2), (13, 2, 4.0), (18, 1, 2.8), (-2, 0, 3.0), (5, 1, 2.6)]][i]
    KN.cloud(X, Y, m, [(cx + x, by - y, r) for x, y, r in blobs], 1, 4 if i < 3 else 3)
    rng = np.random.default_rng(70 + i)
    for q in range([3, 9, 12, 6][i]):                                # 掉着的小雪花
        a = rng.uniform(0.1, math.pi - 0.1)
        d = [13, 23, 22, 17][i] * rng.uniform(0.85, 1.05)
        x, y = cx + math.cos(a) * d, by - math.sin(a) * d * [0.8, 1.2, 1.2, 0.5][i] - 1
        m[((np.abs(X - x) + np.abs(Y - y)) < rng.choice([1.4, 1.4, 2.2])) & (m == 0)] = 1
    m[(X < 1) | (X > w - 1) | (Y < 1) | (Y > h - 1)] = 0
    return vote(m, w, h, FROST, 0.42, edge=(60, 88, 122))


MAKE = {"thorn": thorn, "twig": twig, "war": war, "bare": lambda i: war(i, False), "rim": rim, "ghost": ghost, "hand": hand, "helm": helm, "smoke": smoke, "foot": foot, "ice": ice, "plate": plate, "puff": puff,
        "fl_l": lambda i: flake("fl_l", i), "fl_m": lambda i: flake("fl_m", i), "fl_s": lambda i: flake("fl_s", i)}


def check_gd():
    if not os.path.exists(GD):
        return
    s = open(GD, encoding="utf-8").read()
    blk = s[s.index("const CELLS"):]
    blk = blk[:blk.index("\n}")]
    got = {k: [int(x) for x in v.split(",")] for k, v in re.findall(r'"(\w+)":\s*\[([\d, ]+)\]', blk)}
    if got != CELLS:
        sys.exit("lead_canon.gd 的 CELLS 对不上：%s" % {k: (got.get(k), CELLS.get(k)) for k in set(got) | set(CELLS) if got.get(k) != CELLS.get(k)})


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
            sheet[y:y + h, x + i * w:x + (i + 1) * w] = MAKE[n](i)
    im = Image.fromarray(sheet, "RGBA")
    if a.preview:
        bg = Image.new("RGBA", im.size, (168, 188, 208, 255))
        bg.alpha_composite(im)
        b = im.getbbox()
        bg = bg.crop(b)
        bg.resize((bg.width * a.k, bg.height * a.k), Image.NEAREST).convert("RGB").save(a.preview)
        return
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    im.save(OUT)
    check_gd()
    print(OUT, im.size, "不透明 %.0f%%" % (100 * (sheet[..., 3] > 0).mean()))


if __name__ == "__main__":
    main()
