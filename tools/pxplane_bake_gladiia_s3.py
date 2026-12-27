#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""歌蕾蒂娅三技能「碎漩狂舞」的水圈（docs/457 §10，用户 12-26 点头）：盖掉 s3open / s3loop / s3close 的 bk、up 六张，别的件不动。

样子：连成一整圈的矮水幕，又薄又透，只有浪沫线是亮的；两股细水线从浪顶接着往上绕，看得出在转。圈的大小 = 伤害范围（半径 65 美术像素）。
  - 起：从里往外推开、长高，5 拍；转：10 拍一循环，正好转半圈（花纹前后半圈相同，接得上）；收：往中心卷、越卷越高越淡，4 拍，后面接小水爆。
  - bk = 远半圈（画在怪后面），up = 近半圈（画在怪前面，压矮，不挡人）。
水身 2–5 成透明，浪沫 6–9 成；脚下一线浅影贴着地。
用法（仓库根目录）：python tools/pxplane_bake_gladiia_s3.py [--out 目录]，之后 Godot --import 一次。
注意：pxplane_bake_gladiia.py 全量重烘会盖回旧样子，跑完要再跑本脚本。
"""
import argparse, json, math, os

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART = os.path.join(ROOT, "game", "art", "fx", "pxp")
META = os.path.join(ROOT, "game", "data", "pxp_gladiia.json")
PAL = np.array([[int(h[i:i + 2], 16) for i in (0, 2, 4)] for h in
                ("0d1a2e", "182f51", "294a78", "3a65a0", "4c80c7", "8bacdb", "c9d9ee", "ffffff")])   # OP.gladiia 7 阶 + 压底
RF, FL, K = 60.0, 5.0, 0.72        # 圈脚半径、往上张开几格、地面压扁
HB, HF, TOP = 27.0, 14.0, 42.0     # 远半圈、近半圈水幕高，细水线绕到多高
LOOP = 10                          # 10 拍转半圈
STEP = math.pi / LOOP
W, H, OX, OY = 150, 190, 75, 125
rs = np.random.RandomState(9)
N1, N2 = rs.rand(32), rs.rand(64, 32)
SPRAY = [(q, rs.rand(), rs.rand(), rs.rand()) for q in rs.uniform(0, math.pi, 16)]


def v1(x):                         # 一维噪声，32 格一个周期 = 半圈
    i = np.floor(x).astype(int)
    f = x - i
    f = f * f * (3 - 2 * f)
    return N1[i % 32] * (1 - f) + N1[(i + 1) % 32] * f


def v2(x, y, per=32):              # 二维噪声，横向 per 格一个周期（per 是 32 的约数）
    i, j = np.floor(x).astype(int), np.floor(y).astype(int)
    f, g = x - i, y - j
    f, g = f * f * (3 - 2 * f), g * g * (3 - 2 * g)
    at = lambda a, b: N2[b % 64, a % per]
    return (at(i, j) * (1 - f) + at(i + 1, j) * f) * (1 - g) + (at(i, j + 1) * (1 - f) + at(i + 1, j + 1) * f) * g


def swell(q):                      # 整圈连着的起伏（半圈一个周期），加一点不规则的小浪
    u = q / math.pi * 32
    return 0.66 + 0.20 * np.sin(2 * q + 0.6) + 0.08 * np.sin(4 * q + 2.1) + 0.18 * (v2(u * 0.5, 0 * u + 3, 16) - 0.5) + 0.12 * (v1(u) - 0.5)


class Fr:
    def __init__(s):
        s.c, s.a = np.zeros((H, W, 3)), np.zeros((H, W))

    def px(s, x, y, lv, al):
        x, y, lv, al = [np.ravel(q) for q in np.broadcast_arrays(np.atleast_1d(x), y, lv, al)]
        x, y, lv = np.round(x + OX).astype(int), np.round(y + OY).astype(int), lv.astype(int)
        k = (x >= 0) & (y >= 0) & (x < W) & (y < H) & (al > 0.03)
        o = np.argsort(al[k], kind="stable")
        x, y, lv, al = x[k][o], y[k][o], lv[k][o], al[k][o]
        z = al >= s.a[y, x]
        s.c[y[z], x[z]], s.a[y[z], x[z]] = PAL[lv[z]], al[z]


def ring(beat, rk=1.0, hk=1.0, fade=1.0, top=1.0):
    """第 beat 拍的一整圈 → (远半圈, 近半圈)。rk 半径、hk 高度、top 细水线高度的倍数"""
    B, F = Fr(), Fr()
    rot = beat * STEP
    ph, s = np.meshgrid(np.linspace(0, 2 * math.pi, 1500, endpoint=False), np.linspace(0, 1, 60))
    q = ph - rot
    sw = swell(q)
    h = (HF + (HB - HF) * (0.5 - 0.5 * np.sin(ph))) * sw * hk
    R = (RF + FL * s) * rk
    x, y = R * np.cos(ph), R * K * np.sin(ph) - s * h
    near = np.sin(ph) > 0
    up, d = s * h, (1 - s) * h                       # 离圈脚几格、离浪顶几格
    u = q / math.pi * 32
    big = np.clip((sw - 0.5) / 0.45, 0, 1)
    # 水身：越往上越实一点；顺着转向拉长的水纹
    lv = np.full(x.shape, 4)
    al = np.where(near, 0.20, 0.25) + 0.13 * big * s
    st = v2(u * 0.25, up * 0.60 + q * 0 + 1.6 * np.sin(2 * q + 1) + 40, 8)
    z = st > 0.55
    al = np.where(z, 0.46, al)
    z = st > 0.74
    lv, al = np.where(z, 5, lv), np.where(z, 0.54, al)
    fine = v2(u * 0.5, up * 1.1 + 1.2 * np.sin(2 * q) + 7, 16)
    z = (fine > 0.80) & (s > 0.35)
    lv, al = np.where(z, 5, lv), np.where(z, 0.60, al)
    # 浪沫线：一直连着，粗细在变
    tn = v1(u) * 0.6 + v1(u * 2) * 0.4
    th = 0.7 + (0.8 + 2.8 * big) * tn ** 1.4
    z = d < th + 1.5 + 3.4 * big * v1(u + 17)
    lv, al = np.where(z, 5, lv), np.where(z, 0.56, al)
    z = d < th
    lv = np.where(z, np.where(big * tn > 0.24, 7, 6), lv)
    al = np.where(z, np.where(near, 0.92, 0.82) * (0.64 + 0.36 * np.clip(big * 1.5, 0, 1)), al)
    # 圈脚：断断续续一线白沫，底下贴一线浅影
    z = up < 1.0
    ft = v1(u + 20)
    lv, al = np.where(z, 6, lv), np.where(z, 0.20 + 0.42 * ft, al)
    for f, m in ((B, ~near), (F, near)):
        f.px(x[m], y[m], lv[m], al[m] * fade)
    p = np.linspace(0, 2 * math.pi, 900, endpoint=False)
    for o, a in ((1, 0.30), (2, 0.16)):
        sx, sy = RF * rk * np.cos(p), RF * rk * K * np.sin(p) + o
        nr = np.sin(p) > 0
        for f, m in ((B, ~nr), (F, nr)):
            f.px(sx[m], sy[m], 0, a * fade)
    # 两股细水线从浪顶接着往上绕，越高越淡
    for a0 in (0.4, 0.4 + math.pi):
        v = np.linspace(0, 1, 800)
        p = a0 + rot + v * math.pi * 1.5
        h0 = (HF + (HB - HF) * (0.5 - 0.5 * np.sin(p))) * swell(p - rot) * hk
        hh = h0 * (1 - v) ** 1.2 + TOP * v * hk * top
        r = (RF + FL + 1.5 * v) * rk
        sx, sy = r * np.cos(p), r * K * np.sin(p) - hh
        nr = np.sin(p) > 0
        for o in (0, 1):
            a = np.round((0.74 if o == 0 else 0.30) * (1 - v) ** 0.85 * 8) / 8 * fade
            if o == 1:
                a = np.where(v > 0.55, 0, a)
            for f, m in ((B, ~nr), (F, nr)):
                f.px(sx[m], sy[m] + o, 6 if o == 0 else 5, a[m])
    # 浪尖上被甩出去的水点
    for q0, r1, r2, r3 in SPRAY:
        t = (beat / float(LOOP) + r1) % 1.0
        for half in (0.0, math.pi):
            p = q0 + half + rot + t * 0.35
            sv = float(swell(np.array([q0]))[0])
            hh = (HF + (HB - HF) * (0.5 - 0.5 * math.sin(p))) * sv * hk + 7 * t * (1 + r2) - 15 * t * t
            r = (RF + FL + 2 + 9 * t * (0.6 + r3)) * rk
            if sv > 0.62 and hh > 0:
                (F if math.sin(p) > 0 else B).px(np.array([r * math.cos(p)]), np.array([r * K * math.sin(p) - hh]), 7 if t < 0.4 else 6, (0.95 - 0.6 * t) * fade)
    return B, F


def build():
    out = {}
    # 起：先在里面打转，一边推开一边长高
    op = [ring(i - 5, *a) for i, a in enumerate([(0.42, 0.22, 0.75, 0.3), (0.66, 0.48, 0.9, 0.4), (0.84, 0.76, 1.0, 0.6), (0.95, 0.94, 1.0, 0.8), (1.0, 1.04, 1.0, 0.95)])]
    lp = [ring(i) for i in range(LOOP)]
    # 收：往中心卷，越卷越高、转得越快
    cl = [ring(b, *a) for b, a in ((1.4, (0.86, 1.10, 1.0, 1.05)), (3.6, (0.62, 1.30, 0.95, 1.1)), (6.4, (0.38, 1.45, 0.9, 1.1)), (9.8, (0.17, 1.35, 0.85, 1.0)))]
    for k, L in (("s3open", op), ("s3loop", lp), ("s3close", cl)):
        out[k + "_bk"] = [q[0] for q in L]
        out[k + "_up"] = [q[1] for q in L]
    return out


def pack(F, loop):
    al = np.max([f.a for f in F], axis=0)
    ys, xs = np.nonzero(al > 0.03)
    x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
    w, h = int(x1 - x0), int(y1 - y0)
    strip = np.zeros((h, w * len(F), 4), np.uint8)
    emit = []
    for i, f in enumerate(F):
        a, c = np.round(f.a[y0:y1, x0:x1] * 14) / 14, f.c[y0:y1, x0:x1]
        strip[:, i * w:(i + 1) * w, :3] = c
        strip[:, i * w:(i + 1) * w, 3] = np.round(a * 255)
        py, px = np.nonzero((a > 0.8) & (c[..., 0] > 250))
        idx = np.linspace(0, len(px) - 1, min(20, len(px))).astype(int) if len(px) else []
        emit.append([[int(px[j]), int(py[j]), "ffffff"] for j in idx])
    strip[strip[..., 3] == 0] = 0
    return strip, {"n": len(F), "fps": 15, "w": w, "h": h, "ox": int(OX - x0), "oy": int(OY - y0), "loop": loop, "emit": emit}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="", help="只出到这个目录看样子，不进游戏")
    a = ap.parse_args()
    reg = json.load(open(META, encoding="utf-8"))
    size = 0
    for k, F in build().items():
        strip, reg[k] = pack(F, k.startswith("s3loop"))
        p = os.path.join(a.out or ART, "pxp_gl_%s.png" % k)
        Image.fromarray(strip, "RGBA").save(p, optimize=True)
        size += os.path.getsize(p)
        print(k, strip.shape, os.path.getsize(p))
    if "gladiia_s3" not in reg.get("_doc", ""):
        reg["_doc"] = reg.get("_doc", "") + "；s3open / s3loop / s3close 的 bk、up 由 tools/pxplane_bake_gladiia_s3.py 出（docs/457 §10）"
    json.dump(reg, open(os.path.join(a.out, "meta.json") if a.out else META, "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))
    print("%.1f KB" % (size / 1024.0))


if __name__ == "__main__":
    main()
