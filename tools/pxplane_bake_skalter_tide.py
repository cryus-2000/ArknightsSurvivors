#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""浊心斯卡蒂三技能「潮涌」的红水柱帧条（docs/457 §11，用户 12-26 点头）：game/art/fx/pxp/pxp_sk_tide_{a,b}.png + data/pxp_skalter.json 里的 tide_a / tide_b。

样子：红水从地面冲起来，柱身透光、水纹往上走，顶上参差；塌下去散成水滴。a 高 78 格，b 高 67 格，五根柱子两种轮着用、左右翻着用。
用料：tools/fx_src/skalter_tide_parts.png（Gemini 出图后压成小件，吸附到她自己的酒红色阶）。
用法（仓库根目录）：python tools/pxplane_bake_skalter_tide.py [--out 目录]，之后 Godot --import 一次。
"""
import argparse, json, math, os, random

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART = os.path.join(ROOT, "game", "art", "fx", "pxp")
META = os.path.join(ROOT, "game", "data", "pxp_skalter.json")
SRC = os.path.join(ROOT, "tools", "fx_src", "skalter_tide_parts")
PAL = np.array([[int(h[i:i + 2], 16) for i in (0, 2, 4)] for h in ("1c060d", "3a0d1b", "5e1424", "86202d", "a8323c", "dc4048", "ffb4bc", "ffffff")], float)
W, H, OX, OY = 70, 130, 35, 112
N = 11


def load():
    a = np.array(Image.open(SRC + ".png").convert("RGBA")).astype(float)
    P = {}
    for k, (x, y, w, h) in json.load(open(SRC + ".json", encoding="utf-8")).items():
        s = a[y:y + h, x:x + w].copy()
        lum = s[..., :3] @ np.array([0.30, 0.55, 0.15])
        s[..., 3] = np.where(s[..., 3] > 0, np.array([0.0, 0.18, 0.34, 0.50, 0.76, 0.96])[np.digitize(lum, [30, 62, 100, 150, 205])], 0)
        P[k] = s
    return P


P = load()


def roll(s, d, top=16, bot=8):
    """柱身水纹往上走，头尾不动，轮廓不变"""
    s = s.copy()
    top, bot = min(top, s.shape[0] // 4), min(bot, s.shape[0] // 6)
    b = s[top:-bot].copy()
    r = np.roll(b, -d, 0)
    z = (b[..., 3] > 0) & (r[..., 3] > 0)
    b[z] = r[z]
    s[top:-bot] = b
    return s


def fall(s, cut, seed):
    """顶端参差地往下塌，断口一线亮沫"""
    s = s.copy()
    w = s.shape[1]
    e = np.repeat(np.random.RandomState(seed).randint(-8, 9, w // 2 + 1), 2)[:w]
    for x in range(w):
        c = max(0, int(cut + e[x]))
        z = s[c:c + 2, x, 3] > 0
        s[:c, x, 3] = 0
        s[c:c + 2, x][z] = [*PAL[6], 0.85]
    return s


def gate(s, k, seed):
    s = s.copy()
    r = np.random.RandomState(seed)
    h, w = s.shape[:2]
    n = np.repeat(np.repeat(r.rand(h // 2 + 1, w // 2 + 1), 2, 0), 2, 1)[:h, :w] * 0.7 + 0.3 * r.rand(h, w)
    s[..., 3] = np.where(n < k, s[..., 3], 0)
    return s


def frames(v):
    z = 1.0 if v == "a" else 0.86
    T = [P["%s%d" % (v, i)] for i in range(5)]
    rng = random.Random(3 if v == "a" else 8)
    dr = [(rng.uniform(-6, 6), rng.uniform(-74, -36) * z, rng.uniform(-1.6, 1.6), rng.uniform(-2.0, 0.5), rng.choice([1, 1, 2]), rng.uniform(3.0, 5.5)) for _ in range(16)]
    out = []
    for b in range(N):
        c, a = np.zeros((H, W, 3)), np.zeros((H, W))
        yy, xx = np.mgrid[0:H, 0:W]
        a[((xx - OX) / 11.0) ** 2 + ((yy - OY) / 4.0) ** 2 < 1] = 0.16 if b < 8 else 0.08      # 脚下一小片影子
        if b == 0:
            s = T[0]
        elif b == 1:
            s = T[1]
        elif b < 5:
            s = roll(T[2], (b - 1) * 9)
        elif b < 6:
            s = fall(roll(T[2], (b - 1) * 9), T[2].shape[0] * 0.24, 4)
        elif b < 8:
            s = fall(T[3], T[3].shape[0] * (0.16 + 0.26 * (b - 6)), b)
        else:
            s = gate(T[4], 1.0 - 0.30 * (b - 7.6), 5)
        layers = [s]
        if 0 < b < 7:                                   # 脚边一圈水花一直翻着
            layers.append(T[0] if b < 4 else gate(T[0], 1.15 - 0.2 * (b - 3), b))
        for s in layers:
            h, w = s.shape[:2]
            x0, y0 = OX - w // 2, OY - h + 3
            for j in range(h):
                for i in range(w):
                    al = s[j, i, 3]
                    if al > 0.03 and 0 <= y0 + j < H and 0 <= x0 + i < W:
                        q = a[y0 + j, x0 + i]
                        n = al + q * (1 - al)
                        c[y0 + j, x0 + i] = (s[j, i, :3] * al + c[y0 + j, x0 + i] * q * (1 - al)) / n
                        a[y0 + j, x0 + i] = n
        for x, y, vx, vy, sz, t0 in dr:                 # 塌下来的水滴
            t = (b - t0) * 1.6
            if t < 0:
                continue
            X, Y = OX + x + vx * t, OY + y + vy * t + 0.62 * t * t
            if Y > OY + 1:
                continue
            X, Y = int(round(X)), int(round(Y))
            for j in range(sz):
                for i in range(1 if sz == 1 or j else 2):
                    if 0 <= Y + j < H and 0 <= X + i < W:
                        c[Y + j, X + i], a[Y + j, X + i] = PAL[6 if j == 0 and sz > 1 else 5], 0.92
        out.append((c, a))
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="", help="只出到这个目录看样子，不进游戏")
    o = ap.parse_args()
    reg = json.load(open(META, encoding="utf-8"))
    for v in ("a", "b"):
        F = frames(v)
        al = np.max([a for _, a in F], axis=0)
        ys, xs = np.nonzero(al > 0.03)
        x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
        w, h = int(x1 - x0), int(y1 - y0)
        strip = np.zeros((h, w * N, 4), np.uint8)
        emit = []
        for i, (c, a) in enumerate(F):
            c, a = np.round(c[y0:y1, x0:x1]), np.round(a[y0:y1, x0:x1] * 14) / 14
            strip[:, i * w:(i + 1) * w, :3] = c
            strip[:, i * w:(i + 1) * w, 3] = np.round(a * 255)
            py, px = np.nonzero((a > 0.7) & (c[..., 1] > 150))
            idx = np.linspace(0, len(px) - 1, min(16, len(px))).astype(int) if len(px) and i < 7 else []
            emit.append([[int(px[j]), int(py[j]), "%02x%02x%02x" % tuple(int(q) for q in c[py[j], px[j]])] for j in idx])
        strip[strip[..., 3] == 0] = 0
        p = os.path.join(o.out or ART, "pxp_sk_tide_%s.png" % v)
        Image.fromarray(strip, "RGBA").save(p, optimize=True)
        reg["tide_%s" % v] = {"n": N, "fps": 15, "w": w, "h": h, "ox": int(OX - x0), "oy": int(OY - y0), "loop": False, "emit": emit}
        print(v, strip.shape, os.path.getsize(p))
    if "skalter_tide" not in reg.get("_doc", ""):
        reg["_doc"] = reg.get("_doc", "") + "；tide_a / tide_b = 潮涌红水柱，由 tools/pxplane_bake_skalter_tide.py 出（docs/457 §11）"
    json.dump(reg, open(os.path.join(o.out, "meta.json") if o.out else META, "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))


if __name__ == "__main__":
    main()
