#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""四招帧条的重画版（docs/457 §18），盖掉各干员脚本出的同名件，别的件不动：
  sz  铃兰三技能尾焰 s3_r*_b / s3_r*_f   —— 一条有尖、有绒边、白尾尖的狐尾，从细长到蓬开，扫完收成一缕
  lm  流明二技能水柱 downpour_e1/e2_up    —— 顶上散成几缕、水头圆鼓、身子透光、落地溅开的水
  su  归溟幽灵鲨一技能光柱 s1col_up       —— 顶上淡出的一束光，先细后亮再散成光缕
  tx  德克萨斯一技能精二剑阵 tx_array_r65_gd —— 三段粗细有变化的弧加几粒源石碎晶，没有放射线
颜色都取自原来那张帧条。身子半透，亮边和水头是实的。
用法（仓库根目录）：python tools/pxplane_bake_soft_ends.py [--only sz,lm,su,tx] [--out 目录]，之后 Godot --import 一次。
注意：各干员自己的 bake 脚本全量重烘会盖回旧样子，跑完要再跑本脚本。
"""
import argparse, json, math, os

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART = os.path.join(ROOT, "game", "art", "fx", "pxp")
DATA = os.path.join(ROOT, "game", "data")
SY = 0.72
hx = lambda s: np.array([int(s[i:i + 2], 16) for i in (0, 2, 4)], float)
FUR = [hx(c) for c in ("2e2618", "5e4e34", "9a8058", "ccae78", "e8d4a8", "fbf1d8", "ffffff")]      # 铃兰头发 / 尾巴
WAT = [hx(c) for c in ("2a5282", "4285ad", "7fb2d6", "c4e0f2", "ffffff")]                          # 流明的水
SEA = [hx(c) for c in ("234d94", "3a77c2", "78afe6", "c4e2fa", "ffffff")]                          # 归溟深海蓝
AMB = [hx(c) for c in ("2c1406", "5a2808", "9c4610", "e2781c", "ffac3c", "ffdc9c", "ffffff")]      # 德克萨斯琥珀


def hf(*k):
    """坐标哈希 0–1（不用随机数，重跑结果一样）"""
    v = 0
    for i, q in enumerate(k):
        v ^= (int(q) * (73856093, 19349663, 83492791, 2654435)[i % 4]) & 0xFFFFFFFF
    v = (v ^ (v >> 13)) * 1274126177 & 0xFFFFFFFF
    return ((v ^ (v >> 16)) & 0xFFFF) / 65535.0


class Fr:
    def __init__(self, w, h, ox, oy):
        self.c, self.a, self.ox, self.oy = np.zeros((h, w, 3)), np.zeros((h, w)), ox, oy
        self.Y, self.X = np.mgrid[0:h, 0:w]
        self.Y, self.X = self.Y - oy, self.X - ox

    def over(self, m, c, a):
        """盖一层：m 遮罩，c 一个色或整幅，a 透明度"""
        a = np.broadcast_to(np.asarray(a, float), self.a.shape)[m]
        c = c[m] if getattr(c, "ndim", 1) == 3 else np.broadcast_to(c, (int(m.sum()), 3))
        n = a + self.a[m] * (1 - a)
        ok = n > 0.001
        out = np.zeros((len(n), 3))
        out[ok] = ((c * a[:, None] + self.c[m] * (self.a[m] * (1 - a))[:, None])[ok]) / n[ok][:, None]
        self.c[m], self.a[m] = out, n

    def dot(self, x, y, c, a=1.0):
        self.over((self.X == int(round(x))) & (self.Y == int(round(y))), c, a)


# ---------------------------------------------------------------- 铃兰：狐尾

S3_R = (94, 110, 126, 142)
A0, SWEEP = -math.pi * 0.6, math.tau * 0.84


def tail_frame(R, f):
    """返回 (整帧, 前半圈遮罩)。u = 离尾尖的比例（0 尾尖 → 1 尾根），v = 横着的位置（−1…1，正 = 迎光那侧）"""
    fr = Fr(2 * R + 60, int(2 * R * SY) + 60, R + 30, int(R * SY) + 40)
    sc = R / 126.0
    head = A0 + min(1.0, (f + 0.5) / 9.0) * SWEEP
    ln = (0.55, 1.05, 1.5, 1.85, 2.05, 2.1, 2.1, 2.1, 2.05, 1.6, 1.0, 0.5)[f]
    th = (0.45, 0.72, 0.92, 1.0, 1.0, 1.0, 1.0, 1.0, 0.95, 0.72, 0.45, 0.24)[f]
    fade = (0.9, 1, 1, 1, 1, 1, 1, 1, 1, 0.9, 0.75, 0.55)[f]
    q = np.linspace(0, 1, int(ln * R))
    a = head - q * ln
    rr = R * (0.92 + 0.08 * np.sin(a * 3 + 1.0))
    gx, gy = rr * np.cos(a), rr * np.sin(a) * SY
    arc = q * ln * R
    W = 12.5 * sc * th
    lift = 5 + W * 0.75 + 3.0 * np.sin(arc * 0.035 - f * 0.9)
    cx, cy = gx, gy - lift
    tx, ty = np.gradient(cx), np.gradient(cy)
    nl = np.hypot(tx, ty) + 1e-6
    nx, ny = -ty / nl, tx / nl
    lit = np.clip((nx * -0.45 + ny * -0.9) * 1.5, -1, 1)          # 这一段的正面迎光多少：绕到侧面时连续过渡，不突然换边
    updir = np.where(ny > 0, -1.0, 1.0)
    P = np.stack([fr.X.ravel(), fr.Y.ravel()], 1).astype(np.float32)
    C = np.stack([cx, cy], 1).astype(np.float32)
    idx = np.zeros(len(P), int)
    for i in range(0, len(P), 20000):
        d = ((P[i:i + 20000, None, :] - C[None]) ** 2).sum(2)
        idx[i:i + 20000] = d.argmin(1)
    idx = idx.reshape(fr.X.shape)
    dx, dy = fr.X - cx[idx], fr.Y - cy[idx]
    dv = dx * nx[idx] + dy * ny[idx]
    along = dx * tx[idx] / nl[idx] + dy * ty[idx] / nl[idx]
    u, s = q[idx], arc[idx]
    ends = np.abs(along) < 1.6
    prof = np.where(u < 0.24, np.clip(u / 0.24, 0, 1) ** 0.62, np.clip(1 - (u - 0.24) / 0.76, 0, 1) ** 0.85)
    def tuft(per, ph):                                           # 绒边：一撮一撮往尾根方向倒，长短、疏密都不一样
        z = s / (per * sc) + ph + 0.55 * np.sin(s * 0.071 + ph * 9)
        big = np.vectorize(lambda k: 0.25 + 1.0 * hf(k, int(ph * 100), f // 3))(np.floor(z).astype(int))
        return (z % 1.0) ** 1.3 * big * np.clip(prof * 2.0, 0, 1) * 5.0 * sc * th
    hu = W * prof + tuft(15.0, 0.15)
    hd = W * prof * 0.86 + tuft(18.0, 0.6)
    body = ends & (dv <= hu) & (dv >= -hd) & (np.maximum(hu, hd) > 0.7)
    v = np.where(dv >= 0, dv / np.maximum(hu, 0.6), dv / np.maximum(hd, 0.6))
    sh = v * lit[idx]
    lv = np.where(sh > 0.42, 5, np.where(sh > -0.34, 4, 3))
    al = np.where(sh > 0.42, 0.95, np.where(sh > -0.34, 0.80, 0.72))
    wave = v * 7.5 + 0.055 * s + 1.3 * np.sin(s * 0.045 + 1.0)                                   # 顺着尾巴走的毛缕
    dash = np.vectorize(lambda k, j: hf(k, j, 5))(np.floor(s / 17).astype(int), np.floor(wave / math.pi).astype(int))
    strand = (np.sin(wave) > 0.80) & (dash > 0.35) & (np.abs(v) < 0.86)
    lv = np.where(strand, lv - 1, lv)
    al = np.where(strand, 0.88, al)
    tip = u < 0.27 + 0.055 * np.sin(v * 9.0) + 0.02 * np.sin(s)                                  # 白尾尖，交界是锯齿
    lv = np.where(tip, np.minimum(lv + 1, 6), lv)
    al = np.where(tip, np.minimum(al + 0.10, 1.0), al)
    al = al * np.clip((1.0 - u) / 0.42, 0.18, 1.0) * fade                                        # 往尾根越来越淡
    fr.over(body, np.array(FUR)[lv], al)
    rim = body & (~np.roll(body, 1, 0) | ~np.roll(body, 1, 1))
    fr.over(rim & (u < 0.7), FUR[6], 0.85 * fade)
    low = body & ~np.roll(body, -1, 0)
    fr.over(low & (u < 0.8), FUR[2], 0.65 * fade)
    front = gy[idx] > 0.5
    for k in range(7):                                                                           # 从尾背上飘起来的小火苗
        qk = 0.30 + 0.09 * k + 0.03 * hf(k, f)
        age = (f + k * 2) % 4
        i = min(len(q) - 1, int(qk * len(q)))
        h = (5, 7, 5, 3)[age] * sc * th
        if h < 2 or f > 10:
            continue
        x, y = cx[i] + nx[i] * updir[i] * (W * 0.8) + 2 * hf(k, 3) - 1, cy[i] + ny[i] * updir[i] * (W * 0.75) - 2 - 2.6 * age
        t = np.clip((y - fr.Y) / h, 0, 1)
        m = (fr.Y <= y) & (fr.Y > y - h) & (np.abs(fr.X - x - 1.6 * t * t) <= np.maximum(0.5, h * 0.27 * (1 - t) * (0.55 + 1.6 * t)))
        fr.over(m, FUR[5] if age < 2 else FUR[4], (0.95, 0.9, 0.7, 0.5)[age] * fade)
        front = np.where(m, gy[i] > 0.5, front)
    return fr, front


def flat(c, a):
    """收成 7 个毛色 × 5 档透明度（像素画该有的干净色块；贴图也小一半，铃兰的特效预算才够）"""
    a = np.array((0, 0.25, 0.45, 0.65, 0.85, 1.0))[np.digitize(a, (0.10, 0.35, 0.55, 0.75, 0.95))]
    near = ((c[..., None, :] - np.array(FUR)) ** 2).sum(-1).argmin(-1)
    return np.array(FUR)[near] * (a > 0)[..., None], a


def bake_sz():
    out = {}
    for R in S3_R:
        B, F = [], []
        for f in range(12):
            fr, front = tail_frame(R, f)
            for lst, keep in ((B, ~front), (F, front)):
                g = Fr(fr.a.shape[1], fr.a.shape[0], fr.ox, fr.oy)
                g.c, g.a = flat(fr.c, fr.a * keep)
                lst.append(g)
        out["s3_r%d_b" % R], out["s3_r%d_f" % R] = B, F
    return out


# ---------------------------------------------------------------- 流明：水柱

def stream(f, i, x0, gy, w, land, stop, seed):
    """一股从天上倒下来的水。land = 落地那一帧，stop = 上头断水那一帧；gy = 落点高低。"""
    H = 150
    if i < land - 1 or i > stop + 2:
        return
    bot = gy if i >= land else gy - 44
    cut = i - stop                                                   # 断水以后：尾巴往下掉、收尖
    top = gy - H if cut < 0 else gy - (112, 66, 26, 8)[cut]
    y = f.Y
    k = y - top
    inside = (y >= top) & (y <= bot)
    cx = x0 + 1.5 * np.sin((y - gy) * 0.045 + seed) + 0.7 * np.sin((y - i * 21) * 0.13 + seed * 2)
    hw = w / 2.0 * (0.86 + 0.16 * np.sin((y - i * 23) * 0.17 + seed) + 0.10 * np.sin((y - i * 17) * 0.41 + seed * 3))
    hw = hw * (1.0 + 0.45 * np.clip((y - gy + 13) / 13.0, 0, 1) ** 2) if i >= land else hw
    if i < land:                                                     # 水头：圆鼓的一团
        r = bot - y
        hw = np.where(r < 9, w / 2.0 * 1.30 * np.sqrt(np.clip(1 - ((r - 5.0) / 5.2) ** 2, 0, 1)) + (r > 5) * 0.0, hw)
    if cut < 0:
        soft = np.clip(k / 70.0, 0, 1)                               # 顶上散开、淡出
        hw = hw * (0.42 + 0.58 * soft)
    else:
        soft = np.clip(k / 16.0, 0.25, 1)
        hw = hw * np.clip(k / 26.0, 0.05, 1) ** 0.6
    d = f.X - cx
    lane = np.round(d / 2.0).astype(int)
    run = np.vectorize(lambda a, b: hf(a, b, seed))(lane, np.floor((y - i * 27) / 15.0).astype(int))
    m = inside & (np.abs(d) <= hw)
    if cut < 0:                                                      # 最上面只剩几缕，长短不一
        endk = np.vectorize(lambda a: 8 + 34 * hf(a, seed, 9))(lane)
        m = m & (k > endk)
    band = np.floor(soft * 5) / 5.0
    f.over(m, WAT[2], 0.50 * np.clip(band + 0.1, 0, 1))
    f.over(m & (run > 0.50) & (np.abs(d) < hw * 0.72), WAT[3], 0.82 * np.clip(band + 0.05, 0, 1))
    f.over(m & (run > 0.74) & (np.abs(d) < hw * 0.55), WAT[4], 0.95 * band)
    f.over(m & (d < -hw + 1.05), WAT[3], 0.90 * band)
    f.over(m & (d > hw - 1.05), WAT[1], 0.85 * band)
    if i < land:
        f.over(m & (bot - y < 3.2) & (d < hw * 0.4), WAT[4], 0.95)
    for j in range(5):                                               # 甩出来的水珠
        yy = gy - 20 - 105 * hf(j, seed, 1) + (i - land) * 24
        if top + 34 < yy < bot - 6:
            xx = x0 + (1 if j % 2 else -1) * (w / 2.0 + 1.5 + 2 * hf(j, seed, 2))
            for q in range(3):
                f.dot(xx, yy - q, WAT[3] if q < 2 else WAT[2], 0.9 - 0.25 * q)


def crown(f, i, x0, gy, w, land, seed, big):
    """落地：两边翻起来的水唇 + 往外跳的水珠 + 贴地一圈白沫"""
    t = i - land
    if t < 0 or t > 5:
        return
    up = (0.45, 0.95, 1.0, 0.72, 0.35, 0.0)[t]
    out = (3, 6, 9, 11.5, 13, 14)[t] * big
    fade = (1, 1, 1, 0.85, 0.6, 0.35)[t]
    for sd in (-1, 1) if up > 0.3 else ():
        s = (f.X - x0) * sd - w * 0.30
        q = np.clip(s / out, 0, 1)
        h = 11.5 * big * up * (q ** 1.5) * (0.85 + 0.15 * sd)         # 唇往外翘
        thick = 1.0 + 3.2 * big * (1 - q) * (1 - 0.14 * t)
        m = (s >= 0) & (s <= out) & (f.Y <= gy - h + 0.6) & (f.Y >= gy - h - thick)
        f.over(m, WAT[2], 0.62 * fade)
        f.over(m & (f.Y <= gy - h - thick + 1.2), WAT[4], 0.95 * fade)
        f.over(m & (f.Y > gy - h - 0.6), WAT[1], 0.7 * fade)
        for j in range(4 if big >= 1 else 3):
            vx, vy = (1.5 + 1.9 * hf(j, seed, sd + 2)) * big, (3.0 + 2.4 * hf(j, seed, sd + 5)) * big
            px, py = x0 + sd * (w * 0.4 + vx * (t + 1)), gy - vy * (t + 1) + 0.62 * (t + 1) ** 2
            if py < gy + 1 and t < 5:
                f.dot(px, py, WAT[4] if t < 3 else WAT[3], fade)
                f.dot(px, py + 1, WAT[2], 0.8 * fade)
    e = np.hypot((f.X - x0) / (w * 0.6 + out), (f.Y - gy) / ((w * 0.6 + out) * 0.34))
    ang = np.floor((np.arctan2(f.Y - gy, f.X - x0) + math.pi) * 3.2).astype(int)
    gap = np.vectorize(lambda a: hf(a, seed, 7))(ang) > 0.16 * t
    f.over((np.abs(e - 1) < 0.10 - 0.008 * t) & gap & (f.Y >= gy - 1), WAT[3], 0.85 * fade)


def bake_lm():
    out = {}
    sets = {"downpour_e1_up": (10, [(0, 0, 8.0, 2, 4, 3)]),
            "downpour_e2_up": (12, [(-13, -3, 6.0, 3, 6, 11), (14, -2, 5.5, 4, 7, 23), (0, 1, 11.5, 2, 5, 5)])}
    for key, (n, cols) in sets.items():
        F = []
        for i in range(n):
            f = Fr(70, 172, 35, 158)
            for (x0, gy, w, land, stop, seed) in cols:
                stream(f, i, x0, gy, w, land, stop, seed)
                crown(f, i, x0, gy, w, land, seed, 1.25 if w > 9 else (1.0 if w > 7 else 0.8))
            F.append(f)
        out[key] = F
    return out


# ---------------------------------------------------------------- 归溟幽灵鲨：光柱

def bake_su():
    H = 128
    F = []
    #      外晕半宽 透明  内束半宽 透明  芯半宽 透明
    K = [(3.0, .30, 1.6, .75, 0.6, 1.0), (8.5, .34, 5.2, .55, 2.4, 1.0), (7.6, .30, 4.2, .50, 1.5, 1.0),
         (6.4, .20, 3.0, .38, 0.6, .85), (5.2, .10, 1.6, .24, 0.0, .0), (0, 0, 0, 0, 0, 0), (0, 0, 0, 0, 0, 0)]
    for i, (o, oa, b, ba, c, ca) in enumerate(K):
        f = Fr(61, H + 14, 30, H + 4)
        k = f.Y + H                                                    # 离顶端多少
        foot = np.clip((f.Y + 12) / 12.0, 0, 1) ** 2
        wide = (0.52 + 0.48 * np.clip(k / 80.0, 0, 1)) * (1 + 0.9 * foot)  # 上窄下宽，脚下外张
        lane = f.X
        stag = np.vectorize(lambda a: hf(a, 41))(lane)
        soft = np.floor(np.clip((k - 34 * stag) / 62.0, 0, 1) * 6) / 6.0   # 顶上一缕一缕地淡出，不是一刀切平
        col = (f.Y <= 0) & (k >= 0)
        d = np.abs(f.X)
        if o > 0:
            f.over(col & (d <= o * wide), SEA[1], oa * soft)
            f.over(col & (d <= b * wide), SEA[2], ba * soft)
            f.over(col & (d <= c * wide * (0.7 + 0.3 * soft)) & (soft > 0.3), SEA[4], ca * soft)
            f.over(col & (np.abs(d - o * wide) < 0.6), SEA[2], 0.55 * soft)
            ray = np.vectorize(lambda a, j: hf(a, j, 13))(lane, np.floor((f.Y + i * 9) / 23.0).astype(int))
            f.over(col & (d <= o * wide) & (d > c * wide) & (ray > 0.80), SEA[3], 0.70 * soft)
        if i <= 3:                                                     # 砸地：贴地一片光，往两边收尖
            L = (10, 24, 21, 15)[i]
            hh = (1.6, 3.4, 2.8, 1.8)[i]
            e = np.clip(1 - (d / L) ** 1.4, 0, 1)
            f.over((np.abs(f.Y - 1) <= hh * e) & (d <= L), SEA[2], (.7, .75, .55, .35)[i])
            f.over((np.abs(f.Y - 1) <= hh * e * 0.45) & (d <= L * 0.72), SEA[4], (.9, 1.0, .85, .5)[i])
        if i >= 2:                                                     # 散成往上飘的光缕
            for j in range(11):
                x = (hf(j, 2) - 0.5) * 17
                y = -8 - 78 * hf(j, 3) - (i - 2) * (5 + 5 * hf(j, 4))
                ln = int((7 + 8 * hf(j, 5)) * (1 - 0.16 * (i - 2)))
                if i == 6 and j % 2:
                    continue
                m = (np.abs(f.X - round(x)) < 0.6) & (f.Y <= y) & (f.Y > y - ln)
                f.over(m, SEA[3], (.55, .75, .80, .60, .35)[i - 2])
                f.over(m & (f.Y > y - 3), SEA[4], (.6, .9, .9, .65, .35)[i - 2])
        F.append(f)
    return {"s1col_up": F}


# ---------------------------------------------------------------- 德克萨斯：剑阵

def bake_tx():
    R = 65
    F = []
    arcs = [(-2.55, 1.30, 3.4), (-0.62, 1.05, 2.8), (1.05, 1.42, 3.8)]   # 起角、长、最粗：三段不齐
    grow = [0.50, 0.84, 0.97, 1.0, 1.0, 1.01, 1.02, 1.03]
    ramp = [(6, 6, 5), (6, 5, 4), (5, 4, 3), (4, 3, 2), (3, 3, 2), (3, 2, 1), (2, 1, 0), (1, 1, 0)]
    alph = [1, 1, 1, 1, .95, .85, .7, .45]
    for i in range(8):
        f = Fr(2 * R + 12, int(2 * R * SY) + 14, R + 6, int(R * SY) + 7)
        yy = f.Y / SY
        r, a = np.hypot(f.X, yy), np.arctan2(yy, f.X)
        for n, (a0, ln, w) in enumerate(arcs):
            keep = 1.0 if i < 4 else (0.92, 0.74, 0.5, 0.3)[i - 4]
            mid = a0 + ln / 2
            q = ((a - mid + math.pi) % math.tau - math.pi) / (ln / 2 * keep)
            p = np.clip(1 - np.abs(q) ** 2.2, 0, 1) ** 0.8                # 中间粗、两头尖
            rr = R * grow[i] - 2 - 1.5 * n + 1.5 * np.sin(a * 2 + n)
            t = w * p * (0.7 if i == 0 else 1.0) * (1 if i < 5 else 0.8)
            m = (np.abs(q) < 1) & (np.abs(r - rr + t * 0.5) <= t * 0.5 + 0.35) & (p > 0.05)
            hi, md, lo = ramp[i]
            z = (r - rr + t) / np.maximum(t, 0.6)
            f.over(m, np.where((z > 0.62)[..., None], AMB[hi], np.where((z > 0.28)[..., None], AMB[md], AMB[lo])), alph[i])
            if i in (2, 3, 4):                                           # 弧里侧拖一点余光
                g = (np.abs(q) < 0.8) & (r < rr - t) & (r > rr - t - 5 * p)
                f.over(g, AMB[3], 0.20)
        if 1 <= i <= 6:                                                  # 溅在弧边上的源石碎晶，短促一闪再暗下去
            for j in range(11):
                aa = -2.5 + 0.545 * j + 0.3 * hf(j, 6)
                rr = R * grow[i] * (0.70 + 0.26 * hf(j, 7))
                x, y = round(rr * math.cos(aa)), round(rr * math.sin(aa) * SY)
                L = 2 + int(3.0 * hf(j, 8)) - (1 if i >= 5 else 0)             # 斜着的小碎片，方向各不一样
                th = (0.5, -0.9, 1.2, -0.4)[j % 4]
                p1, p2 = (f.X - x) * math.cos(th) + (f.Y - y) * math.sin(th), -(f.X - x) * math.sin(th) + (f.Y - y) * math.cos(th)
                m = (np.abs(p1) <= L * 0.5) & (np.abs(p2) <= 0.8 * (1 - np.abs(p1) / (L * 0.5 + 0.8)) + 0.25)
                f.over(m, AMB[(0, 4, 3, 3, 3, 2, 1)[i]], 0.95)
                f.over(m & (p1 > L * 0.05), AMB[(0, 6, 5, 5, 4, 3, 2)[i]], 1.0)
        F.append(f)
    return {"tx_array_r65_gd": F}


# ---------------------------------------------------------------- 存盘

def save(prefix, meta, key, frames, art):
    A = np.stack([f.a for f in frames])
    ys, xs = np.where(A.max(0) > 0.02)
    x0, x1, y0, y1 = max(0, xs.min() - 1), xs.max() + 2, max(0, ys.min() - 1), ys.max() + 2
    w, h = int(x1 - x0), int(y1 - y0)
    sheet = np.zeros((h, w * len(frames), 4), np.uint8)
    emit = []
    for i, f in enumerate(frames):
        c, a = f.c[y0:y1, x0:x1], f.a[y0:y1, x0:x1]
        cc = np.zeros((h, w, 4))
        cc[:, :, :3], cc[:, :, 3] = c, a * 255
        cc[:, :, :3][a <= 0.02] = 0
        cc[:, :, 3][a <= 0.02] = 0
        c8 = np.clip(np.round(cc), 0, 255).astype(np.uint8)
        c8 = c8[:, :w]
        sheet[:c8.shape[0], i * w:i * w + c8.shape[1]] = c8
        lum = c8[:, :, 0] * 0.3 + c8[:, :, 1] * 0.59 + c8[:, :, 2] * 0.11
        yy, xx = np.where((lum > 236) & (c8[:, :, 3] > 225))
        step = max(1, math.ceil(len(yy) / 32.0))
        emit.append([[int(xx[k]), int(yy[k]), "%02x%02x%02x" % tuple(c8[yy[k], xx[k], :3])] for k in range(0, len(yy), step)])
    p = os.path.join(art, "pxp_%s%s.png" % (prefix, key))
    Image.fromarray(sheet).save(p, optimize=True)
    fr0 = frames[0]
    old = meta.get(key, {})
    meta[key] = {"n": len(frames), "fps": 15, "w": w, "h": h, "ox": int(fr0.ox - x0), "oy": int(fr0.oy - y0), "loop": bool(old.get("loop", False)), "emit": emit}
    return os.path.getsize(p)


JOBS = {"sz": ("suzuran", "sz_", bake_sz), "lm": ("lumen", "lm_", bake_lm), "su": ("specter_unchained", "su_", bake_su), "tx": ("texas", "", bake_tx)}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="sz,lm,su,tx")
    ap.add_argument("--out", default="", help="只看样子：帧条写到这个目录，不动游戏里的贴图和数据")
    a = ap.parse_args()
    for j in a.only.split(","):
        op, prefix, fn = JOBS[j]
        mp = os.path.join(DATA, "pxp_%s.json" % op)
        meta = json.load(open(mp, encoding="utf-8"))
        n = sum(save(prefix, meta, k, fr, a.out or ART) for k, fr in fn().items())
        dst = os.path.join(a.out, "pxp_%s.json" % op) if a.out else mp
        with open(dst, "w", encoding="utf-8", newline="\n") as f:
            json.dump(meta, f, ensure_ascii=False, separators=(",", ":"))
        print("%s %.1f KB" % (j, n / 1024.0))


if __name__ == "__main__":
    main()
