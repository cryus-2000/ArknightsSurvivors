#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""干员特效预烘的像素画笔（docs/459）：软东西（雪雾 / 火苗 / 光 / 拖尾）分级透明 + Bayer 抖边，不描黑边；箭、冰这类实体照旧实画。
给 pxplane_bake_typhon.py / pxplane_bake_sbell2.py 用；输出帧条 PNG（横排）+ pxp_<owner>.json 的一条元数据（w / h / ox / oy / n / fps / loop / emit）。"""
import math
import numpy as np
from PIL import Image, ImageDraw

B4 = (np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) + 0.5) / 16.0


def hexc(s):
    s = s.lstrip("#")
    return np.array([int(s[i:i + 2], 16) for i in (0, 2, 4)], float)


def h1(x):
    v = math.sin(x * 12.9898) * 43758.5453
    return v - math.floor(v)


def _vn(x, y, seed, per=0):
    """平滑值噪声；per > 0 时按 per 格循环（无缝）"""
    xi, yi = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = x - xi, y - yi
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)

    def h(a, b):
        if per:
            a, b = a % per, b % per
        n = (a * 374761393 + b * 668265263 + int(seed) * 1442695041) & 0x7fffffff
        n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
        return ((n ^ (n >> 16)) & 0xffff) / 65535.0
    a = h(xi, yi) * (1 - fx) + h(xi + 1, yi) * fx
    b = h(xi, yi + 1) * (1 - fx) + h(xi + 1, yi + 1) * fx
    return a * (1 - fy) + b * fy


def fbm(x, y, seed, octv=3, per=0):
    s, a, t = 0.0, 0.5, 0.0
    for o in range(octv):
        s = s + a * _vn(x * (1 << o), y * (1 << o), seed + o * 17, per * (1 << o) if per else 0)
        t += a
        a *= 0.5
    return s / t


def sm(a, b, x):
    k = np.clip((x - a) / (b - a), 0, 1)
    return k * k * (3 - 2 * k)


class Fr:
    def __init__(s, w, h, ox, oy):
        s.w, s.h, s.ox, s.oy = w, h, ox, oy
        s.c = np.zeros((h, w, 3))
        s.a = np.zeros((h, w))
        s.em = []
        yy, xx = np.mgrid[0:h, 0:w]
        s.x, s.y = xx - ox + 0.0, yy - oy + 0.0          # 原点（世界锚点）为 0 的像素坐标
        s.b = B4[yy % 4, xx % 4]
        s.b2 = B4[(yy + 2) % 4, (xx + 1) % 4]

    def over(s, col, al):
        al = np.clip(np.broadcast_to(al, s.a.shape), 0, 1)
        n = al + s.a * (1 - al)
        z = n > 0
        c = np.broadcast_to(col, s.c.shape)
        s.c[z] = ((c * al[..., None] + s.c * (s.a * (1 - al))[..., None])[z]) / n[z][:, None]
        s.a = n

    def soft(s, d, tone, pal, lad=(0, .2, .4, .62, .86), dith=.62, tdith=.35):
        """d 浓度 0..1 → 分级透明（级间 Bayer 抖）；tone 明暗 0..1 → 色阶（暗 → 亮）"""
        n = len(lad) - 1
        i = np.clip(np.floor(np.clip(d, 0, 1) * n + 0.5 + (s.b - .5) * dith), 0, n).astype(int)
        i = np.where(d <= 0.02, 0, i)
        m = len(pal)
        t = np.clip(np.floor(np.clip(tone, 0, .999) * m + (s.b2 - .5) * tdith), 0, m - 1).astype(int)
        s.over(np.array(pal)[t], np.array(lad)[i])

    def hard(s, mask, col, al=1.0):
        s.over(col, np.where(mask, al, 0.0))

    def px(s, x, y, col, al=1.0):
        i, j = int(round(x)) + s.ox, int(round(y)) + s.oy
        if 0 <= i < s.w and 0 <= j < s.h:
            m = np.zeros_like(s.a)
            m[j, i] = al
            s.over(col, m)

    def glow(s, x, y, hx):
        i, j = int(round(x)) + s.ox, int(round(y)) + s.oy
        if 0 <= i < s.w and 0 <= j < s.h:
            s.em.append([i, j, hx.lstrip("#")])

    def img(s):
        a = np.round(s.a * 255)
        out = np.dstack([np.round(s.c), a])
        out[a < 6] = 0
        return out.clip(0, 255).astype(np.uint8)


def mask(f, pts):
    """多边形内的格子（点按锚点坐标给）"""
    im = Image.new("L", (f.w, f.h))
    ImageDraw.Draw(im).polygon([(x + f.ox, y + f.oy) for x, y in pts], fill=1)
    return np.array(im) > 0


def line(f, a, b, col, al, m=None):
    n = int(max(abs(a[0] - b[0]), abs(a[1] - b[1]))) + 1
    for t in range(n + 1):
        x, y = a[0] + (b[0] - a[0]) * t / n, a[1] + (b[1] - a[1]) * t / n
        i, j = int(round(x)) + f.ox, int(round(y)) + f.oy
        if 0 <= i < f.w and 0 <= j < f.h and (m is None or m[j, i]):
            f.px(x, y, col, al)


def puff(f, cx, cy, rx, ry, seed, k, fade, lean=0.0, sc=.16, eat=1.0):
    """一捧雪沫：低频噪声顶出来的团块（不是一颗颗圆球），左上受光；k 0→1 翻开，fade 1→0 从里往外、从稀处化掉 → (浓度, 明暗)"""
    x, y = f.x - cx - lean * (cy - f.y), f.y - cy
    n1 = fbm(f.x * sc + seed * 13.1 + 40, f.y * sc + 40 + k * 1.6, seed * 7 + 3, 3)
    n2 = fbm(f.x * sc * 2.4 + 90 + seed, f.y * sc * 2.4 + 90 + k * 2.4, seed * 7 + 5, 2)
    H = 1.0 - np.hypot(x / rx, y / ry) + (n1 - .5) * 1.15 + (n2 - .5) * .35
    gy, gx = np.gradient(H)
    lit = np.clip(.48 + (gx * .55 + gy * .83) * 3.4 * min(rx, ry) / 10 + (H - .4) * .22, 0, 1)
    ho = np.clip(1 - np.hypot(x / (rx * .9), y / (ry * .9)), 0, 1) * (1 - fade) * 1.2 * eat
    d = sm(.02, .62, H - ho - (1 - fade) * .75 * (1.25 - n2))
    return d, lit


LAD = np.array([0, .15, .30, .46, .62, .78, .90, 1.0])


def snap(im, pal):
    """收色：颜色归到色板最近一色，透明度归到 LAD 几级（几层叠出来的零碎中间色收掉，像素更干净，包体也小一半）"""
    a = im[..., 3] / 255.0
    q = LAD[np.argmin(np.abs(a[..., None] - LAD), -1)]
    P = np.array(pal, float)
    z = q > 0
    c = im[z][:, :3].astype(float)
    w = np.array([.30, .55, .15])
    k = np.argmin((((c[:, None] - P[None]) ** 2) * w).sum(-1), -1)
    out = np.zeros_like(im)
    out[z, :3] = np.round(P[k])
    out[..., 3] = np.round(q * 255)
    return out


def strip(frs, fps=15, loop=False, pal=None):
    """→ (PIL 图, 元数据)；一排放不下 4096 就折行，元数据写 cols（fx_pxplane._frame_region 按它取帧）；折行挑最不浪费的列数"""
    w, h, n = frs[0].w, frs[0].h, len(frs)
    per = min(n, 4096 // w)
    if per < n:
        ok = [c for c in range(1, per + 1) if h * -(-n // c) <= 4096]
        per = min(ok, key=lambda c: (c * -(-n // c), abs(c * w - h * -(-n // c))))
    rows = (n + per - 1) // per
    assert rows == 1 or h * rows <= 4096
    im = np.zeros((h * rows, w * per, 4), np.uint8)
    for i, f in enumerate(frs):
        im[(i // per) * h:(i // per + 1) * h, (i % per) * w:(i % per + 1) * w] = f.img() if pal is None else snap(f.img(), pal)
    m = {"n": n, "fps": fps, "w": w, "h": h, "ox": frs[0].ox, "oy": frs[0].oy, "loop": loop, "emit": [f.em for f in frs]}
    if rows > 1:
        m["cols"] = per
    return Image.fromarray(im), m, rows
