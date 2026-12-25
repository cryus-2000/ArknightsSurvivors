#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""哈兰的刀节鞭（双王「鞭扫」「鞭梢」「战意鞭笞」的鞭身，docs/448 §10.7）：一节节钢灰刀刃 + 鞭梢的黑弯钩，烘成一张图。

造型依据：原作哈兰杜汗的两把长刀（game/art/enemies/sami/e_sami_khan_attack@2x.png 第 1、3、5 帧），颜色从帧里取：
  刃口一排亮钢，一颗亮一颗灰；另一面是深褐色的刀背；外圈近黑描边；到头是一根黑弯钩，朝刀背那边弯。
  节缝里露出来的绳用他身上那几条红绳带的暗红。

输出 game/themes/sami/fx/twin/whip.png（1 纹素 = 2 世界像素）：每格 CELL 见方、原点在正中；
  列 = 朝向（从朝右起顺时针 DIRS 等分），每个朝向单独栅格化，不转贴图；行 = 刀节从粗到细 SIZES 几档，最后一行是弯钩。
  每节往根那头带一小截绳，画的时候从梢往根摆，里面一节正好压住外面一节的绳头。刃口一律在朝光（左上）的一面。
改了格子 / 朝向数 / 档数，跑完会核对 mech_fx.gd 的 WB_*，对不上就报错。
用法（仓库根目录）：py -3.12 tools/sami_whip_gen.py [--preview 图片路径]
"""
import argparse, math, os, re

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "themes", "sami", "fx", "twin", "whip.png")
GD = os.path.join(ROOT, "game", "themes", "sami", "mech", "mech_fx.gd")
CELL, DIRS, SS = 36, 32, 8
# 每档刀节不算描边的宽、长（美术像素），从靠手的到靠梢的；描边四周各加 1。越往梢越细越短，但都细长：又短又胖的一样大一排，看着是一串珠子
SIZES = [(5.0, 20.0), (4.5, 18.0), (4.0, 16.0), (3.5, 14.0), (3.1, 12.5), (2.7, 11.0)]
TEETH = 6.2   # 刃口每隔这么长一颗亮钢、一个锯齿
LIGHT = (-0.45, -0.89)

NONE, HI, MID, LOW, BACK, BACK2, ROPE, ROPE2, HOOK, HOOK2 = range(10)
COL = {HI: (228, 216, 210), MID: (166, 152, 150), LOW: (108, 100, 102), BACK: (68, 50, 50), BACK2: (44, 30, 32),
       ROPE: (128, 10, 8), ROPE2: (70, 4, 4), HOOK: (20, 18, 22), HOOK2: (56, 42, 44)}
EDGE = (18, 18, 22)


def inside(poly, x, y):
    """点在凸 / 凹多边形里（射线法），x、y 是数组"""
    hit = np.zeros(x.shape, bool)
    for (x0, y0), (x1, y1) in zip(poly, poly[1:] + poly[:1]):
        cross = (y0 > y) != (y1 > y)
        hit ^= cross & (x < (x1 - x0) * (y - y0) / ((y1 - y0) or 1e-9) + x0)
    return hit


def blade(w, ln, x, y):
    """一节刀：x 朝鞭梢，y > 0 是刃口。斜口的刀片，刃口那边往前出一个尖；刃口分几颗，每颗后半截往里收一格成锯齿，前半截一点亮钢"""
    h = ln * 0.5
    r = np.zeros(x.shape, int)
    r[(x > -h - 6.4) & (x < -h + 2.0) & (y > 0) & (y < 1.0)] = ROPE
    r[(x > -h - 6.4) & (x < -h + 2.0) & (y <= 0) & (y > -1.0)] = ROPE2
    c = max(1, round(ln / TEETH))
    f = np.clip((x + h) / ln * c, 0, c - 1e-6) % 1.0   # 在这一颗里从后往前 0 → 1
    b = inside([(-h - 0.4, -0.48 * w), (h - 0.3 * ln, -0.48 * w), (h + 1.0, 0.54 * w), (-h + 2.0, 0.54 * w)], x, y)
    b &= y < 0.54 * w - 1.15 * (1 - f) * (f < 0.62)
    steel = y > -0.04 * w
    r[b & steel] = MID
    r[b & steel & (f > 0.52) & (f < 0.96)] = HI
    r[b & steel & (f < 0.2)] = LOW
    r[b & ~steel] = BACK2
    r[b & ~steel & (x > -h + 1.6) & (x < h - 0.34 * ln)] = BACK
    return r


def hook(x, y):
    """鞭梢的黑弯钩：越往尖越细，朝刀背那边弯；根上还带一点钢"""
    r = np.zeros(x.shape, int)
    r[(x > -11.6) & (x < -4.4) & (y > 0) & (y < 1.0)] = ROPE
    r[(x > -11.6) & (x < -4.4) & (y <= 0) & (y > -1.0)] = ROPE2
    best = np.full(x.shape, 9.0)
    at = np.zeros(x.shape)
    for t in np.linspace(0, 1, 60):
        cx = (1 - t) ** 2 * -5.0 + 2 * t * (1 - t) * 2.4 + t * t * 7.6
        cy = 2 * t * (1 - t) * 1.2 + t * t * -4.4
        d = np.hypot(x - cx, y - cy) - (2.0 - 1.25 * t)
        at = np.where(d < best, t, at)
        best = np.minimum(best, d)
    b = best < 0
    r[b] = HOOK
    r[b & (best < -0.75) & (at < 0.6)] = HOOK2
    r[b & (best < -0.6) & (at < 0.16)] = MID
    return r


def cell(kind, d):
    """第 d 个朝向的一格。先按 SS 倍算出每个子像素是什么，再合成一个美术像素一种颜色，最后给刀身勾一圈近黑的边"""
    a = d * math.tau / DIRS
    g = (np.arange(CELL * SS) + 0.5) / SS - CELL / 2
    X, Y = np.meshgrid(g, g)
    x = X * math.cos(a) + Y * math.sin(a)
    y = -X * math.sin(a) + Y * math.cos(a)
    if -math.sin(a) * LIGHT[0] + math.cos(a) * LIGHT[1] < -1e-6:   # 刃口翻到朝光的一面
        y = -y
    r = hook(x, y) if kind == len(SIZES) else blade(*SIZES[kind], x, y)
    k = r.reshape(CELL, SS, CELL, SS).transpose(0, 2, 1, 3).reshape(CELL, CELL, -1)
    n = np.stack([(k == m).sum(2) for m in range(10)], 2) / float(SS * SS)
    solid = n[:, :, [HI, MID, LOW, BACK, BACK2, HOOK, HOOK2]].sum(2)
    rope = n[:, :, [ROPE, ROPE2]].sum(2)
    body = solid >= 0.45
    im = np.zeros((CELL, CELL, 4), np.uint8)
    w = n.copy()
    w[:, :, HI] *= 1.35   # 亮点别被旁边的灰吃掉
    w[:, :, [NONE, ROPE, ROPE2]] = 0
    for m, c in COL.items():
        im[body & (w.argmax(2) == m)] = (*c, 255)
    p = np.pad(body & (n[:, :, [HOOK, HOOK2]].sum(2) < 0.3), 1)
    edge = (p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:]) & ~body
    im[edge] = (*EDGE, 255)
    rp = (rope >= 0.45) & ~body & ~edge
    im[rp] = (*COL[ROPE2], 255)
    im[rp & (n[:, :, ROPE] >= n[:, :, ROPE2])] = (*COL[ROPE], 255)
    ys, xs = np.where(im[:, :, 3] > 0)
    assert min(xs.min(), ys.min()) > 0 and max(xs.max(), ys.max()) < CELL - 1, "第 %d 行朝向 %d 画出格了" % (kind, d)   # 四周留 1 格空，免得采到邻格
    return im


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--preview", default="", help="另存一张 4 倍放大的预览")
    args = ap.parse_args()
    sheet = np.concatenate([np.concatenate([cell(k, d) for d in range(DIRS)], 1) for k in range(len(SIZES) + 1)], 0)
    Image.fromarray(sheet, "RGBA").save(OUT, optimize=True)
    print("whip.png %d×%d，%d 个朝向，刀节 %d 档 + 弯钩" % (sheet.shape[1], sheet.shape[0], DIRS, len(SIZES)))
    if args.preview:
        im = Image.new("RGBA", (sheet.shape[1], sheet.shape[0]), (168, 178, 190, 255))
        im.alpha_composite(Image.fromarray(sheet, "RGBA"))
        im.resize((im.width * 4, im.height * 4), Image.NEAREST).convert("RGB").save(args.preview)
    src = open(GD, encoding="utf-8").read()
    for name, v in (("WB_CELL", CELL), ("WB_DIRS", DIRS), ("WB_SIZES", len(SIZES))):
        m = re.search(r"^const %s := (\d+)" % name, src, re.M)
        assert m and int(m.group(1)) == v, "mech_fx.gd 的 %s 该是 %d" % (name, v)
    m = re.search(r"^const WB_LENS := \[([^\]]*)\]", src, re.M)
    want = [s[1] * 2 for s in SIZES]
    assert m and [float(v) for v in m.group(1).split(",")] == want, "mech_fx.gd 的 WB_LENS 该是 %s" % want


if __name__ == "__main__":
    main()
