#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""可汗骑兵帧条（双王「可汗冲阵」「天途」的骑影，docs/448 §9.2）：程序骨架 → 九个朝向 × 8 帧冲刺，像素化后拼成一张图。

造型依据（只照官方图，不自己加东西）：
  坐骑 = 官方插图里哈兰杜汗骑的那匹：黑面甲、头顶三根红翎、颈到胸黑鳞甲、红皮毛、细尾末端一大团红穗；
  骑手 = 可汗片影（官方插图 + 原作帧条）：近黑的影子、火焰状黑羽往后飘、红眼、圆盾沿一道红焰、三叉长枪、破披风；
  起步留下的灰影 = 官方插图里士兵背后叠着的平涂灰影（这里出白剪影，颜色由代码定）；
  枪尖前的破风尖锥 = 12-23 用户「前面的那个三角形的冲刺感」，用可汗的红；蹄后拉长的沙尘用双王场地的沙色。

另出 khan_wedge.png：决胜可汗自己骑马冲锋时身前那道破风（docs/448 §10.10）。他那匹比亲随的大两成多，照人马的大小另画，不拿小的放大；
一行一个朝向（同 HEADS）、每行 4 帧（同尖锥），格子和原点抄进 twin_ride.gd 的 WG_*。

输出 game/themes/sami/fx/twin/cavalry.png（1 纹素 = 2 世界像素），分三块：
  上：每格 CELL 大小、ORG 是马脚下的原点；一行一个朝向（HEADS），每行 8 帧，彩色；
  中：同样的格子和行，左 4 列 = 前 4 帧的白剪影，右 4 列 = 尖锥（第 0 帧刚成形，1–3 帧循环；每行的原点不同，见 CAV_WO）；
  下：沙尘，每格 DUST 大小、原点在正中；5 行 = 离水平线 0 / 22.5 / 45 / 67.5 / 90°，每行 4 段（起 → 展 → 破 → 散）× 3 种样子。
只画朝右的半圈，朝左由代码镜像。改了格子 / 原点 / 帧数，跑完会核对 mech_fx.gd 的 CAV_*，对不上就报错并印出该写的数。
用法（仓库根目录）：py -3.12 tools/sami_cavalry_gen.py [--preview 图片路径]

骨架坐标：x 前、y 左、z 上，单位 = 马肩高；镜头正交。斜着、竖着冲不照实正对镜头（马身缩成一条，看不出是匹马）：
只转过去一半，另一半把整个画面往下压 / 往上抬，侧影始终露着，像扑出去（各朝向的角度见 POSE）。
"""
import argparse, math, os
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "themes", "sami", "fx", "twin")
FRAMES = 8
HEADS = [-90.0, -67.5, -45.0, -22.5, 0.0, 22.5, 45.0, 67.5, 90.0]   # 屏幕方向（度）：0 朝右，90 朝下

SS = 6            # 超采样
S = 29.0          # 美术像素 / 单位
CELL = (112, 90)  # 每格宽、高（美术像素）
ORG = (46, 66)    # 地面原点在格里的位置（马身中心脚下）
# 朝向 → 马身转过去多少、画面再转多少、镜头俯角（度）；往下冲为正
POSE = {-90.0: (-52, -49, 23), -67.5: (-42, -38, 24), -45.0: (-30, -26, 26), -22.5: (-17, -12, 29), 0.0: (0, 0, 32),
        22.5: (19, 11.5, 31), 45.0: (32, 25, 31), 67.5: (44, 37, 31), 90.0: (54, 47, 31)}

# 材质
HIDE, BARD, CLOTH, FLAME, SHIELD, STEEL, HOOF, EYE, SMOKE, SADDLE, TRIM, SKIN = range(12)

RAMP = {
    HIDE:   ["#240306", "#4a0608", "#74090d", "#9c0e10", "#c02a1c"],
    BARD:   ["#0c0c11", "#1b1b23", "#30303a", "#4c4c58", "#777784"],
    CLOTH:  ["#0a0708", "#191314", "#2e2627", "#483e3f", "#6a5e5e"],
    FLAME:  ["#5a0808", "#8c0e0a", "#c01c0e", "#e83a18", "#ff7440"],
    SHIELD: ["#201f23", "#3a383d", "#5c595f", "#807c83", "#a8a3a8"],
    STEEL:  ["#2a2830", "#55525e", "#8a8692", "#bab5bf", "#e4e0e4"],
    HOOF:   ["#0a0506", "#160b0c", "#251213", "#381b1b", "#4a2625"],
    EYE:    ["#ff5a30"] * 5,
    SMOKE:  ["#080506", "#120d0e", "#211a1b", "#352b2c", "#4c4041"],
    SADDLE: ["#0e0c10", "#1d1a21", "#302b35", "#474049", "#5e5661"],
    TRIM:   ["#5a0808", "#7a0c0a", "#a0160e", "#c82410", "#e83a18"],
    SKIN:   ["#060405", "#100b0c", "#1c1516", "#2c2324", "#403637"],
}
def hexc(h): return tuple(int(h[i:i+2], 16) for i in (1, 3, 5))
RGB = {m: [hexc(c) for c in r] for m, r in RAMP.items()}

# ------------------------------------------------------------ 步态关键帧（角度：从竖直向下量，往前为正）
FORE = [(0.00, 72, 66, 82), (0.10, 54, 52, 80), (0.25, 10, 10, 48), (0.42, -38, -46, -14), (0.55, -30, -104, -130), (0.70, 26, -88, -118), (0.85, 72, 4, -16)]
HIND = [(0.00, 66, -2, 32, 52), (0.10, 56, -14, 16, 52), (0.25, 28, -42, -10, 32), (0.42, -6, -72, -50, -26), (0.55, 0, -88, -46, -84), (0.70, 34, -66, 36, -22), (0.85, 66, -28, 50, 12)]

def key(tab, t):
    t = t % 1.0
    n = len(tab)
    for i in range(n):
        a, b = tab[i], tab[(i + 1) % n]
        ta, tb = a[0], b[0] + (1.0 if i == n - 1 else 0.0)
        if ta <= t < tb:
            k = (t - ta) / (tb - ta)
            p, q = tab[(i - 1) % n], tab[(i + 2) % n]
            out = []
            for j in range(1, len(a)):
                m0 = (b[j] - p[j]) * 0.5; m1 = (q[j] - a[j]) * 0.5
                k2, k3 = k * k, k * k * k
                out.append((2*k3-3*k2+1)*a[j] + (k3-2*k2+k)*m0*0.8 + (-2*k3+3*k2)*b[j] + (k3-k2)*m1*0.8)
            return out
    return list(tab[0][1:])

LSL = -0.13  # 枪往下压的斜率
LK = 0.90   # 腿长
RK = 1.16   # 腿粗
DZ = -0.100 # 腿短了，身子跟着放低；冲刺时再压低一点
def V(*a): return np.array(a, float)
def dirdeg(a): r = math.radians(a); return V(math.sin(r), 0, -math.cos(r))

class Scene:
    def __init__(self): self.p = []; self.tip = None
    def ell(self, c, ax, mat, part, tag=None, lit=0.0, w=1.0):
        """c 中心；ax = 3 个半轴向量（列）"""
        self.p.append((np.asarray(c, float), np.asarray(ax, float), mat, part, tag, lit, w))
    def ball(self, c, r, mat, part, **k): self.ell(c, np.eye(3) * r, mat, part, **k)
    def limb(self, a, b, ra, rb, mat, part, flat=1.0, n=None, side=None, **k):
        """从 a 到 b 的一段，半径 ra→rb；flat = 横向（y）相对半径"""
        a, b = np.asarray(a, float), np.asarray(b, float)
        L = np.linalg.norm(b - a) + 1e-9
        u = (b - a) / L
        yv = V(0, 1, 0) if side is None else np.asarray(side, float)
        yv = yv - u * yv.dot(u); yv /= np.linalg.norm(yv) + 1e-9
        zv = np.cross(u, yv)
        if n is None: n = max(2, int(L / (min(ra, rb) * 0.45 + 0.006)) + 1)
        for i in range(n):
            k0 = i / (n - 1)
            r = ra + (rb - ra) * k0
            self.ell(a + (b - a) * k0, np.stack([u * r, yv * r * flat, zv * r], 1), mat, part, **k)
    def chain(self, pts, rad, mat, part, flat=1.0, side=None, **k):
        for i in range(len(pts) - 1):
            self.limb(pts[i], pts[i + 1], rad[i], rad[i + 1], mat, part, flat, side=side, **k)

def rotp(p, piv, deg):
    """绕 y 轴转（抬头为正）"""
    r = math.radians(deg); d = np.asarray(p, float) - piv
    c, s = math.cos(r), math.sin(r)
    return piv + V(c * d[0] - s * d[2], d[1], s * d[0] + c * d[2])

def strand(root, dirv, L, r0, seg, tau, ph, amp, side_amp, lift=0.0, tip=0.0, pw=0.85, waves=1.1, speed=1.0):
    pts, rad = [], []
    dirv = np.asarray(dirv, float); dirv = dirv / np.linalg.norm(dirv)
    for i in range(seg + 1):
        u = i / seg
        w = math.sin(2 * math.pi * (u * waves - tau * speed) + ph)
        w2 = math.cos(2 * math.pi * (u * waves * 0.8 - tau * speed) + ph * 1.7)
        q = np.asarray(root, float) + dirv * (L * u) + V(0, side_amp * w2 * u, amp * w * u + lift * u * u)
        pts.append(q); rad.append(max(tip, r0 * (1 - u) ** pw))
    return pts, rad

def build(tau):
    """步态第 tau（0–1）拍的骨架"""
    s = Scene()
    ext = math.cos(2 * math.pi * (tau - 0.5))       # 1 = 四腿伸展，-1 = 收拢
    bob = 0.040 * ext + 0.03
    pit = 3.0 * math.sin(2 * math.pi * (tau - 0.30)) - 3.5      # 冲刺：前低后高
    C = V(0, 0, 0.78)
    def B(p): return rotp(p, C, pit) + V(0, 0, bob + DZ)
    # ---- 躯干
    spine = [(0.50, 0.77, 0.215, 0.150), (0.38, 0.775, 0.262, 0.180), (0.20, 0.775, 0.262, 0.200), (0.0, 0.78, 0.240, 0.205),
             (-0.20, 0.795, 0.212, 0.200), (-0.36, 0.815, 0.222, 0.200), (-0.50, 0.815, 0.222, 0.180), (-0.60, 0.80, 0.170, 0.140)]
    sag = -0.018 * ext
    for i in range(len(spine) - 1):
        a, b = spine[i], spine[i + 1]
        m = 6
        for j in range(m + (1 if i == len(spine) - 2 else 0)):
            k = j / m
            x, z, rv, rl = [a[q] + (b[q] - a[q]) * k for q in range(4)]
            z += sag * (1 - (x / 0.55) ** 2)
            c = B(V(x, 0, z))
            s.ell(c, np.stack([V(1, 0, 0) * 0.10, V(0, 1, 0) * rl, V(0, 0, 1) * rv], 1), HIDE, "body", tag="body")
    # 肩、臀肌肉
    for sd in (-1, 1):
        s.ell(B(V(0.36, sd * 0.115, 0.74)), np.stack([V(0.15, 0, 0.05), V(0, 0.085, 0), V(-0.05, 0, 0.24)], 1), HIDE, "body", tag="body")
        s.ell(B(V(-0.45, sd * 0.115, 0.76)), np.stack([V(0.20, 0, 0.02), V(0, 0.095, 0), V(-0.02, 0, 0.23)], 1), HIDE, "body", tag="body")
    # ---- 腿：左右错开
    legs = [("F", 1, 0.50), ("F", -1, 0.61), ("H", 1, 0.0), ("H", -1, 0.11)]
    for kind, sd, off in legs:
        t = tau + off
        part = kind + ("L" if sd > 0 else "R")
        y = 0.115 * sd
        if kind == "F":
            a1, a2, a3 = key(FORE, t)
            e = B(V(0.36, y, 0.60))
            k1 = e + dirdeg(a1) * 0.285 * LK
            f = k1 + dirdeg(a2) * 0.215 * LK
            h = f + dirdeg(a3) * 0.085 * LK
            s.limb(e + V(0, 0, 0.05), e + (k1 - e) * 0.35, 0.115, 0.082, HIDE, part, 0.8, tag="leg")
            s.limb(e + (k1 - e) * 0.35, k1, 0.086, 0.056, HIDE, part, 0.85, tag="leg")
            s.ball(k1, 0.054, HIDE, part, tag="leg")
            s.limb(k1, f, 0.043 * RK, 0.036 * RK, HIDE, part, 1.0, tag="low")
            s.limb(f, h, 0.042 * RK, 0.038 * RK, HIDE, part, 1.0, tag="low")
            s.limb(h, h + dirdeg(a3) * 0.055, 0.046 * RK, 0.060 * RK, HOOF, part, 1.0)
        else:
            a1, a2, a3, a4 = key(HIND, t)
            hp = B(V(-0.42, y, 0.76))
            st = hp + dirdeg(a1) * 0.245 * LK
            hk = st + dirdeg(a2) * 0.290 * LK
            f = hk + dirdeg(a3) * 0.245 * LK
            h = f + dirdeg(a4) * 0.080 * LK
            s.limb(hp, st, 0.165, 0.118, HIDE, part, 0.62, tag="leg")
            s.limb(st, hk, 0.116, 0.056, HIDE, part, 0.75, tag="leg")
            s.ball(hk, 0.055, HIDE, part, tag="leg")
            s.limb(hk, f, 0.046 * RK, 0.037 * RK, HIDE, part, 1.0, tag="low")
            s.limb(f, h, 0.042 * RK, 0.038 * RK, HIDE, part, 1.0, tag="low")
            s.limb(h, h + dirdeg(a4) * 0.055, 0.046 * RK, 0.060 * RK, HOOF, part, 1.0)
    # ---- 颈、头：冲刺时颈子放平往前探，伸展那几帧探得最远
    nk = 21.0 + 7.0 * ext
    base = B(V(0.44, 0, 0.90))
    def N(p): return rotp(B(V(*p)), base, -nk)
    npts = [N((0.36, 0, 0.90)), N((0.52, 0, 1.03)), N((0.655, 0, 1.17)), N((0.76, 0, 1.30)), N((0.845, 0, 1.385))]
    nrad = [0.225, 0.190, 0.155, 0.130, 0.108]
    s.chain(npts, nrad, HIDE, "neck", 0.60, tag="neck")
    # 颈背的鳞甲板（插图：颈背整片黑鳞，轮廓拱起）
    crest = [N((0.30, 0, 1.03)), N((0.44, 0, 1.18)), N((0.575, 0, 1.31)), N((0.70, 0, 1.415)), N((0.80, 0, 1.465))]
    s.chain(crest, [0.085, 0.085, 0.080, 0.070, 0.055], BARD, "neck", 0.95, tag="crest")
    poll = N((0.86, 0, 1.40))
    hd = 37.0 - 5.0 * ext       # 头往下的角度
    ha = math.radians(-hd) ; fw = V(math.cos(ha), 0, math.sin(ha)); up = V(-math.sin(ha), 0, math.cos(ha))
    HL = 1.16
    hd_pts = [poll, poll + fw * 0.15 * HL, poll + fw * 0.30 * HL, poll + fw * 0.415 * HL]
    s.chain(hd_pts, [0.122, 0.116, 0.082, 0.070], HIDE, "head", 0.72, tag="head")
    s.ball(poll + fw * 0.11 - up * 0.062, 0.088, HIDE, "head", tag="jaw")
    s.ball(poll + fw * 0.465 - up * 0.014, 0.068, HIDE, "head", tag="jaw")
    for sd in (-1, 1):   # 眼、耳
        s.ball(poll + fw * 0.165 + up * 0.030 + V(0, sd * 0.088, 0), 0.026, EYE, "head", w=3.0, tag=("eye", V(0.55, sd * 0.83, 0.1)))
        s.limb(poll + up * 0.07 + V(0, sd * 0.045, 0), poll + up * 0.19 - fw * 0.06 + V(0, sd * 0.06, 0), 0.034, 0.008, BARD, "head")
    # 三根红翎（往后倒一点）
    for i, (ang, L) in enumerate(((118, 0.36), (138, 0.31), (99, 0.27))):
        a = math.radians(ang + 5 * math.sin(2 * math.pi * (tau + i * 0.2)))
        d = V(math.cos(a), 0, math.sin(a))
        r0 = poll + up * 0.085 - fw * 0.02
        s.chain([r0, r0 + d * L * 0.45, r0 + d * L], [0.016, 0.044, 0.006], FLAME, "plume", 0.6, w=1.6)
    # 下巴一撮
    p, r = strand(poll + fw * 0.33 - up * 0.07, (-0.75, 0, -1.0), 0.17, 0.034, 4, tau, 1.0, 0.02, 0.0)
    s.chain(p, r, FLAME, "head")
    # 胸前鳞甲垂片 + 红穗
    s.ell(B(V(0.575, 0, 0.80)), np.stack([V(0.075, 0, -0.01), V(0, 0.150, 0), V(0.02, 0, 0.21)], 1), BARD, "chest", tag="peytral")
    for i, (yy, L) in enumerate(((0.09, 0.24), (-0.09, 0.24), (0.0, 0.28))):
        p, r = strand(B(V(0.56, yy, 0.62)), (-1.0, 0, -0.42), L, 0.046, 5, tau, i * 1.3, 0.05, 0.02)
        s.chain(p, r, FLAME, "chest", 0.8, lit=-0.45)
    # 鞍毯（深色、红边）+ 腹侧长毛
    for i in range(9):
        x = -0.19 + 0.045 * i
        z = 0.785 + sag * (1 - (x / 0.55) ** 2)
        s.ell(B(V(x, 0, z + 0.012)), np.stack([V(0.05, 0, 0), V(0, 0.218, 0), V(0, 0, 0.246)], 1), SADDLE, "body", tag="saddle")
    for sd in (-1, 1):
        for i in range(4):
            p, r = strand(B(V(-0.10 - 0.09 * i, sd * 0.16, 0.62)), (-1.0, 0, -0.55), 0.20 + 0.03 * (i % 2), 0.034, 4, tau, i * 1.1 + sd, 0.05, 0.02)
            s.chain(p, r, HIDE, "body")
    # ---- 尾：细长一根 + 末端大红穗
    p, r = strand(B(V(-0.66, 0, 0.90)), (-1.0, 0, 0.42), 0.44, 0.052, 6, tau, 0.4, 0.05, 0.05, lift=-0.13, tip=0.030, pw=0.45)
    s.chain(p, r, HIDE, "tail")
    te = p[-1]
    for i, (dz, L) in enumerate(((0.02, 0.50), (-0.28, 0.46), (-0.58, 0.36), (0.30, 0.38))):
        q, rr = strand(te + V(0.05, 0, 0), (-1.0, 0.10 * (i - 1.5), dz), L, 0.084, 5, tau, i * 0.9 + 0.8, 0.06, 0.04, pw=0.7)
        s.chain(q, rr, FLAME, "tail", 0.8, lit=-0.16)
    # ---- 骑手（片影）：伏在马颈上、枪放平
    lean = 43.0 + 6.0 * ext
    seat = B(V(-0.05, 0, 1.03)) + V(0, 0, 0.02 * -ext)
    def R(x, y, z):  # 骑手局部：z 沿躯干
        a = math.radians(lean)
        return seat + V(math.cos(a) * x + math.sin(a) * z, y, -math.sin(a) * x + math.cos(a) * z)
    s.limb(R(0, 0, 0.0), R(0, 0, 0.22), 0.135, 0.150, CLOTH, "rider", 1.15, tag="torso")
    s.limb(R(0, 0, 0.22), R(0.0, 0, 0.36), 0.150, 0.110, CLOTH, "rider", 1.30, tag="torso")
    for sd in (-1, 1):   # 腿夹马腹
        s.limb(R(0.02, sd * 0.13, 0.02), B(V(0.10, sd * 0.225, 0.82)), 0.085, 0.066, CLOTH, "rleg")
        s.limb(B(V(0.10, sd * 0.225, 0.82)), B(V(0.0, sd * 0.235, 0.60)), 0.058, 0.044, CLOTH, "rleg")
        s.limb(B(V(0.0, sd * 0.235, 0.585)), B(V(0.09, sd * 0.235, 0.565)), 0.042, 0.032, CLOTH, "rleg")
    hdc = R(0.045, 0, 0.545)
    s.limb(R(0, 0, 0.38), hdc, 0.075, 0.075, CLOTH, "rhead")
    s.ell(hdc, np.stack([V(0.142, 0, 0), V(0, 0.130, 0), V(0, 0, 0.150)], 1), SKIN, "rhead", tag="rface")
    s.ell(hdc + V(0.045, 0, -0.075), np.stack([V(0.085, 0, 0), V(0, 0.085, 0), V(0, 0, 0.080)], 1), SKIN, "rhead", tag="rface")
    for sd in (-1, 1):
        s.ball(hdc + V(0.092, sd * 0.070, -0.010), 0.030, EYE, "rhead", w=3.0, tag=("eye", V(0.80, sd * 0.60, 0.0)))
    # 火焰状黑羽往后飘
    for i, (dz, L, r0, y) in enumerate(((0.52, 0.52, 0.074, 0.0), (0.24, 0.60, 0.078, 0.03), (0.02, 0.52, 0.066, -0.03), (0.86, 0.38, 0.058, 0.0), (-0.22, 0.40, 0.050, 0.02), (1.35, 0.25, 0.044, 0.0))):
        p, r = strand(hdc + V(-0.03, y, 0.075), (-1.0, y, dz), L, r0, 7, tau, i * 1.05, 0.085, 0.05, pw=0.75, waves=1.25)
        s.chain(p, r, SMOKE, "plume2", 0.8)
    # 破披风：从肩往后飘，条状撕口
    for i, (yy, dz, L, r0) in enumerate(((0.0, -0.10, 0.80, 0.115), (0.10, -0.26, 0.66, 0.100), (-0.10, -0.26, 0.66, 0.100), (0.17, -0.46, 0.50, 0.085), (-0.17, -0.46, 0.50, 0.085), (0.05, 0.06, 0.62, 0.080))):
        p, r = strand(R(-0.10, yy, 0.27), (-1.0, yy * 0.9, dz), L, r0, 8, tau, i * 0.8 + 0.5, 0.075, 0.05, pw=0.62, waves=1.0)
        s.chain(p, r, CLOTH, "cape", 0.62)
    # 圆盾（左臂，朝镜头一侧）+ 红焰
    shc = R(-0.02, 0.285, 0.13)
    nr = V(0.16, 1.0, 0.12); nr /= np.linalg.norm(nr)
    ux = V(1, 0, 0) - nr * nr[0]; ux /= np.linalg.norm(ux); uz = np.cross(ux, nr); uz = uz if uz[2] > 0 else -uz
    R0 = 0.235
    s.ell(shc, np.stack([ux * R0, nr * 0.045, uz * R0], 1), SHIELD, "shield", tag=("shield", shc, ux, uz, R0))
    for i in range(8):   # 盾沿前下一道红焰月牙（插图 / 帧条）
        a = math.radians(-128 + 21 * i)
        d = ux * math.cos(a) + uz * math.sin(a)
        b0 = shc + d * R0 * 1.0 + nr * 0.02
        fl = 0.070 + 0.035 * math.sin(2 * math.pi * (tau * 1.0 + i * 0.37))
        rk = 0.55 + 0.45 * math.sin(math.pi * (i + 0.5) / 8.0)
        s.limb(b0, b0 + (d * 0.75 + V(-0.45, 0, 0.30)) * fl * rk * 1.35, 0.036 * rk, 0.010, FLAME, "shield", lit=-0.22)
    # 三叉长枪：右手平举（离镜头远的一侧），枪尖略低
    hy = 0.215
    hand = R(0.22, hy, 0.30)
    ld = V(1.0, -0.05, LSL); ld /= np.linalg.norm(ld)
    s.limb(R(0.03, 0.17, 0.32), hand, 0.066, 0.052, CLOTH, "rarm")
    butt = hand - ld * 0.50; neck = hand + ld * 1.40      # 够长，三叉整个露在马嘴前面
    s.limb(butt, neck, 0.019, 0.019, STEEL, "lance", tag="shaft", w=2.2)
    pv = V(0, 0, 1)
    tip = neck + ld * 0.36
    s.tip = tip
    s.limb(neck, tip, 0.026, 0.008, STEEL, "lance", tag="head", w=2.6)
    for sg in (-1, 1):   # 两侧叉：先外张再往前
        q0 = neck + ld * 0.02; q1 = neck + ld * 0.07 + pv * sg * 0.090; q2 = neck + ld * 0.20 + pv * sg * 0.100; q3 = neck + ld * 0.30 + pv * sg * 0.078
        s.chain([q0, q1, q2, q3], [0.022, 0.024, 0.020, 0.007], STEEL, "lance", tag="head", w=2.6)
    for i, (dz, L) in enumerate(((0.32, 0.27), (-0.10, 0.32), (-0.50, 0.24))):   # 枪缨
        p, r = strand(neck - ld * 0.03, (-1.0, 0, dz), L, 0.046, 5, tau, i * 1.2, 0.05, 0.02, pw=0.7)
        s.chain(p, r, FLAME if i == 1 else SMOKE, "lance")
    # 缰绳
    s.limb(poll + fw * 0.40 - up * 0.03 + V(0, 0.07, 0), R(0.22, 0.13, 0.08), 0.011, 0.011, TRIM, "rein", w=1.0)
    return s

LIGHT = V(-0.30, 0.45, 0.90); LIGHT /= np.linalg.norm(LIGHT)   # 屏幕系：左上前方来光（x 右、y 朝镜头、z 上）

MID = V(0, 0, 0.80)     # 人马的正中

def camera(head):
    """模型系 → 屏幕系（右、上、近）：矩阵、平移"""
    psi, rol, phi = map(math.radians, POSE[head])
    cp, sp = math.cos(psi), math.sin(psi)
    # 模型 y 朝左；朝右跑时让盾（+y）在镜头这边：世界 Y（朝镜头）= 模型 y
    M1 = np.array([[cp, -sp, 0], [sp, cp, 0], [0, 0, 1.0]])
    # 相机：X 右 = 世界 x；屏幕上 U = z cosφ − Y sinφ；深度 D = Y cosφ + z sinφ（大 = 近）
    M2 = np.array([[1, 0, 0], [0, -math.sin(phi), math.cos(phi)], [0, math.cos(phi), math.sin(phi)]])
    cr, sr = math.cos(rol), math.sin(rol)
    M = np.array([[cr, sr, 0], [-sr, cr, 0], [0, 0, 1.0]]) @ M2 @ M1
    return M, (M2 @ M1 - M) @ MID      # 绕身子正中转：转完要挪回来，不然人马偏到马道外面去


def render(tau, head, cell=CELL, org=ORG, s_px=S):
    """head：屏幕上的冲锋方向（HEADS 里的一个）。返回 (材质图, 明暗图, alpha) 的美术像素数组"""
    sc = build(tau)
    phi = math.radians(POSE[head][2])
    M, mv = camera(head)
    W, H = cell[0] * SS, cell[1] * SS
    k = s_px * SS
    ox, oy = org[0] * SS, org[1] * SS
    dep = np.full((H, W), -1e9, np.float32)
    mat = np.full((H, W), -1, np.int16)
    lig = np.zeros((H, W), np.float32)
    par = np.full((H, W), -1, np.int16)
    wgt = np.ones((H, W), np.float32)
    parts = {}
    Lw = LIGHT
    Ls = np.array([Lw[0], Lw[2] * math.cos(phi) - Lw[1] * math.sin(phi), Lw[1] * math.cos(phi) + Lw[2] * math.sin(phi)])
    for c, ax, m, part, tag, lit, w in sc.p:
        if isinstance(tag, tuple) and tag[0] == "eye" and (M @ tag[1])[2] < 0.12: continue
        cc = M @ c + mv; A = M @ ax
        cov = A @ A.T
        ex, ey = math.sqrt(cov[0, 0]), math.sqrt(cov[1, 1])
        x0 = int(math.floor(ox + (cc[0] - ex) * k)); x1 = int(math.ceil(ox + (cc[0] + ex) * k)) + 1
        y0 = int(math.floor(oy - (cc[1] + ey) * k)); y1 = int(math.ceil(oy - (cc[1] - ey) * k)) + 1
        x0, y0, x1, y1 = max(0, x0), max(0, y0), min(W, x1), min(H, y1)
        if x0 >= x1 or y0 >= y1: continue
        Q = np.linalg.inv(cov + np.eye(3) * 1e-9)
        dx = ((np.arange(x0, x1) + 0.5 - ox) / k - cc[0])[None, :]
        dy = (-(np.arange(y0, y1) + 0.5 - oy) / k - cc[1])[:, None]
        aa = Q[2, 2]; bb = Q[0, 2] * dx + Q[1, 2] * dy
        ccq = Q[0, 0] * dx * dx + 2 * Q[0, 1] * dx * dy + Q[1, 1] * dy * dy - 1
        disc = bb * bb - aa * ccq
        ok = disc > 0
        if not ok.any(): continue
        dz = (-bb + np.sqrt(np.maximum(disc, 0))) / aa
        D = cc[2] + dz
        sub = dep[y0:y1, x0:x1]
        win = ok & (D > sub)
        if not win.any(): continue
        nx = Q[0, 0] * dx + Q[0, 1] * dy + Q[0, 2] * dz
        ny = Q[1, 0] * dx + Q[1, 1] * dy + Q[1, 2] * dz
        nz = Q[2, 0] * dx + Q[2, 1] * dy + Q[2, 2] * dz
        nl = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-9
        nx, ny, nz = nx / nl, ny / nl, nz / nl
        li = nx * Ls[0] + ny * Ls[1] + nz * Ls[2] + lit
        mm = np.full(D.shape, m, np.int16)
        name = tag[0] if isinstance(tag, tuple) else tag
        # 模型系里的点和法线，用来分甲 / 毛、画鳞格
        if name in ("neck", "head", "body", "leg", "low", "saddle", "peytral", "crest", "shield", "torso", "rface"):
            P = (np.stack(np.broadcast_arrays(cc[0] + dx, cc[1] + dy, D), -1) - mv) @ M     # M 正交：逆 = 转置，行向量右乘 M
            Nm = np.stack(np.broadcast_arrays(nx, ny, nz), -1) @ M
            if name == "neck":      # 颈背三分之二黑鳞、喉部红毛
                t = np.array([-0.70, 0, 0.71])
                bard = (Nm @ t) > -0.30
                mm = np.where(bard, BARD, HIDE)
                ln = ((P[..., 0] * 0.71 + P[..., 2] * 0.70) * 10.5) % 1.0
                li = np.where(bard & (ln < 0.26), li - 0.42, li)
            elif name == "crest":
                ln = ((P[..., 0] * 0.71 + P[..., 2] * 0.70) * 10.5) % 1.0
                li = np.where(ln < 0.26, li - 0.42, li)
            elif name == "peytral":
                ln = (P[..., 2] * 11.0) % 1.0
                li = np.where(ln < 0.28, li - 0.40, li)
            elif name == "head":    # 面甲：额到鼻梁黑，下颌红
                f = Nm[..., 0] * 0.62 + Nm[..., 2] * 0.78
                mm = np.where(f > 0.10, BARD, HIDE)
            elif name == "leg" or name == "low":
                z = P[..., 2]
                mm = np.where(z < 0.17, HOOF, HIDE)
            elif name == "saddle":
                z = P[..., 2]; x = P[..., 0]
                edge = z < (0.665 + 0.22 * np.abs(x + 0.01))
                mm = np.where(edge, TRIM, SADDLE)
                cut = z < (0.625 + 0.22 * np.abs(x + 0.01))
                win = win & ~cut
            elif name == "shield":
                _, shc, ux, uz, R0 = tag
                q = P - shc
                a2 = q @ ux / R0; b2 = q @ uz / R0
                rr = np.sqrt(a2 * a2 + b2 * b2); th = np.arctan2(b2, a2)
                sw = np.sin(3.0 * th + rr * 7.0)
                li = np.where(rr > 0.84, li + 0.28, np.where(sw > 0.35, li - 0.45, li))
                li = np.where(rr < 0.20, li + 0.35, li)
        if not win.any(): continue
        pid = parts.setdefault(part, len(parts))
        sub[win] = D[win]
        mat[y0:y1, x0:x1][win] = mm[win]
        lig[y0:y1, x0:x1][win] = np.broadcast_to(li, D.shape)[win]
        par[y0:y1, x0:x1][win] = pid
        wgt[y0:y1, x0:x1][win] = w
    return down(dep, mat, lig, par, wgt, cell)

def down(dep, mat, lig, par, wgt, cell):
    W, H = cell
    def blk(a): return a.reshape(H, SS, W, SS).transpose(0, 2, 1, 3).reshape(H, W, SS * SS)
    d, m, l, p, w = map(blk, (dep, mat, lig, par, wgt))
    on = m >= 0
    cov = (on * w).sum(-1) / (SS * SS)
    alpha = cov >= 0.46
    out_m = np.full((H, W), -1, np.int16); out_l = np.zeros((H, W), np.float32); out_d = np.full((H, W), -1e9, np.float32)
    best = np.zeros((H, W), np.float32)
    for mt in np.unique(m[m >= 0]):
        sel = (m == mt)
        sc = (sel * w).sum(-1)
        b = sc > best
        if not b.any(): continue
        cnt = np.maximum(sel.sum(-1), 1)
        ml = (np.where(sel, l, 0)).sum(-1) / cnt
        md = np.where(sel, d, -1e9).max(-1)
        best = np.where(b, sc, best)
        out_m = np.where(b, mt, out_m); out_l = np.where(b, ml, out_l); out_d = np.where(b, md, out_d)
    # 部件号取最多的
    pm = np.zeros((H, W), np.int32); bestp = np.zeros((H, W), np.int32)
    for pt in np.unique(p[p >= 0]):
        cn = (p == pt).sum(-1); b = cn > bestp
        pm = np.where(b, pt, pm); bestp = np.where(b, cn, bestp)
    out_m[~alpha] = -1
    return out_m, out_l, alpha, out_d, pm

TH = [-0.05, 0.30, 0.62, 0.86]
def shade(m, l, alpha, d, p):
    H, W = m.shape
    idx = np.digitize(l, TH)
    # 部件之间的前后断层：后面那个像素压一档到最暗，腿和腿、人和马分得开
    for (dy, dx) in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        q = np.roll(np.roll(d, dy, 0), dx, 1)
        qa = np.roll(np.roll(alpha, dy, 0), dx, 1)
        qp = np.roll(np.roll(p, dy, 0), dx, 1)
        edge = alpha & qa & (q - d > 0.075) & (qp != p)
        idx = np.where(edge & ~np.isin(m, (EYE, STEEL)), 0, idx)
    for (dy, dx) in ((0, 1), (0, -1), (1, 0), (-1, 0)):   # 轮廓：最外一圈暗一档
        rim = alpha & ~np.roll(np.roll(alpha, dy, 0), dx, 1)
        idx = np.where(rim & ~np.isin(m, (EYE, STEEL, FLAME, TRIM)), np.minimum(idx, 1), idx)
    out = np.zeros((H, W, 4), np.uint8)
    for mt in np.unique(m[m >= 0]):
        pal = np.array(RGB[int(mt)], np.uint8)
        s = m == mt
        out[s, :3] = pal[np.clip(idx[s], 0, 4)]
        out[s, 3] = 255
    return out


def _one(job):
    return shade(*render(job[1] / FRAMES, job[0]))


# ------------------------------------------------------------ 破风尖锥：贴着枪尖张开的三角气浪，两臂往后收细、甩出风刃
WEDGE = [hexc(c) for c in ("#ffe6cc", "#ff7038", "#c41a10", "#520706")]   # 外沿 → 里面：迎风的亮边、火红、暗红、近黑
BIG, BO = (220, 200), (110, 110)     # 先画在大画布上，再按每行的外框裁进格子

def lerp(a, b, k): return a + (b - a) * k
def rnd(i): x = math.sin(i * 127.1 + 311.7) * 43758.5453; return x - math.floor(x)

def wedge(row, fr):
    """第 row 个朝向的第 fr 帧，画在 BIG 上，原点（马脚下）在 BO"""
    a = math.radians(HEADS[row]); h = abs(math.sin(a))
    f = np.array([math.cos(a), math.sin(a)]); n = np.array([-f[1], f[0]])      # 往前、往右手边（朝右冲时 = 屏幕下方）
    M, mv = camera(HEADS[row])
    def at(q): c = M @ q + mv; return np.array([c[0] * S, -c[1] * S])
    tip = np.mean([at(build(i / FRAMES).tip) for i in range(FRAMES)], 0)
    mid = at(MID)                                                             # 人马的中线：枪在一侧，尖端往中线收
    side = (tip - mid) @ n
    A = tip - n * side * lerp(0.0, 0.65, h) + f * lerp(16, 14, h)
    T, up, dn = lerp(88, 76, h), lerp(29, 23, h), lerp(21, 20, h)              # 臂长、上臂过骑手头顶、下臂到蹄边
    H, W = BIG[1] * SS, BIG[0] * SS
    X, Y = np.meshgrid((np.arange(W) + 0.5) / SS - BO[0], (np.arange(H) + 0.5) / SS - BO[1])
    dx, dy = X - A[0], Y - A[1]
    s = -(dx * f[0] + dy * f[1]); v = dx * n[0] + dy * n[1]; u = s / T
    lab = np.full((H, W), -1, int)
    new = fr == 0
    edge = np.clip(u, 0, 1) ** 0.94
    for sd, wd in ((-1, up), (1, dn)):
        q = v * sd; ed = wd * edge
        end = 0.50 if new else lerp(0.66, 0.80, rnd(fr * 3.1 + sd * 1.7 + row * 0.01))
        th = lerp(7.6, 6.4, h) * (0.8 if new else 1.0) * np.clip(1 - u / end, 0, 1) ** 0.5
        d = (ed - q) * math.cos(math.atan2(wd, T))
        on = (u >= 0) & (u < end) & (d >= 0) & (d < th) & (q >= -0.6)
        lab = np.where(on, np.where(d < th * 0.22, 0, np.where(d < th * 0.52, 1, np.where(d < th * 0.84, 2, 3))), lab)
        if new:
            continue
        ph = ((fr - 1) / 3.0 + (0.5 if sd > 0 else 0.0)) % 1.0                 # 臂尾断开一截，顺着臂往后甩
        t = np.clip((u - end - lerp(0.03, 0.09, ph)) / lerp(0.24, 0.13, ph), 0, 1)
        w2 = lerp(3.4, 2.2, ph) * (1 - t) ** 0.6
        lab = np.where((t > 0) & (t < 1) & (np.abs(q - wd * np.maximum(u, 0) ** 0.94) < w2 * 0.5), 1 if ph < 0.3 else 2, lab)
    inside = (s >= 0) & (np.abs(v) < np.where(v < 0, up, dn) * edge)
    lab = np.where(inside & (s < lerp(16, 13, h)) & (lab < 0), 2, lab)         # 尖端实心
    lab = np.where(inside & (s < lerp(10, 8, h)) & (lab != 0), 1, lab)
    lab = np.where(inside & (s < 4.5), 0, lab)
    return pick(lab, WEDGE)

KCELL = (124, 98)                    # 可汗那张每格多大
KK = 0.84                            # 12-28 可汗连人带马收小：下面的尺寸还按收小以前量的，取点时先除它
KBIG, KBO = (240, 260), (120, 160)

def bow(row, fr):
    """可汗本人的破风，第 row 个朝向的第 fr 帧，画在 KBIG 上，原点（脚下）在 KBO。他的身子始终是侧面（长 150、高 75，正中在脚上 42）：
    平着冲是一道尖锥顶在刀尖前；越竖着冲，迎风那一面越宽，锥子越圆越浅，像船头推开的浪，不然两臂全藏在身子后面，只露出一个空三角"""
    a = math.radians(HEADS[row]); h = abs(math.sin(a))
    f = np.array([math.cos(a), math.sin(a)]); n = np.array([-f[1], f[0]])
    A = np.array([0.0, -42.0]) + f / math.hypot(f[0] / 90.0, f[1] / 60.0)
    T, up, dn, q = lerp(122, 40, h), lerp(46, 68, h), lerp(38, 68, h), lerp(1.1, 2.0, h ** 1.5)      # 往后拖多长、上下各张多开、弧度（1 直、2 抛物线）
    H, W = KBIG[1] * SS, KBIG[0] * SS
    X, Y = [q / KK for q in np.meshgrid((np.arange(W) + 0.5) / SS - KBO[0], (np.arange(H) + 0.5) / SS - KBO[1])]
    dx, dy = X - A[0], Y - A[1]
    s = -(dx * f[0] + dy * f[1]); v = dx * n[0] + dy * n[1]
    lab = np.full((H, W), -1, int)
    new = fr == 0
    for sd, wd in ((-1, up), (1, dn)):
        m = np.maximum(v * sd, 0) / wd                                         # 沿臂走到几成
        d = (s - T * m ** q) / np.sqrt(1 + (T * q / wd * m ** (q - 1)) ** 2)   # 离迎风面多深
        end = 0.52 if new else lerp(0.70, 0.84, rnd(fr * 3.1 + sd * 1.7 + row * 0.01))
        th = (8.0 if new else 10.5) * np.clip(1 - m / end, 0, 1) ** 0.62
        th = th * (1 + 0.22 * np.sin(m * 21 + fr * 2.1 + sd))                  # 里沿一起一伏，不是一条匀带子
        on = (v * sd >= 0) & (m < end) & (d >= 0) & (d < th)
        lab = np.where(on, np.where(d < th * 0.24, 0, np.where(d < th * 0.55, 1, np.where(d < th * 0.85, 2, 3))), lab)
        if new:
            continue
        ph = ((fr - 1) / 3.0 + (0.5 if sd > 0 else 0.0)) % 1.0                 # 臂尾断开一截，顺着臂往后甩
        t = np.clip((m - end - lerp(0.03, 0.09, ph)) / lerp(0.22, 0.12, ph), 0, 1)
        lab = np.where((t > 0) & (t < 1) & (np.abs(d) < lerp(2.2, 1.4, ph) * (1 - t) ** 0.6), 1 if ph < 0.3 else 2, lab)
    return pick(lab, WEDGE)

def bow_row(row):
    """四帧裁进同一个格子；返回 (四帧, 原点在格里的位置)"""
    fs = [bow(row, k) for k in range(4)]
    ys, xs = np.where(np.max([f[..., 3] for f in fs], 0) > 0)
    w, h = xs.max() - xs.min() + 1, ys.max() - ys.min() + 1
    x0, y0 = (xs.min() + xs.max() + 1) // 2 - KCELL[0] // 2, (ys.min() + ys.max() + 1) // 2 - KCELL[1] // 2
    assert w < KCELL[0] - 1 and h < KCELL[1] - 1 and min(x0, y0) >= 0 and x0 + KCELL[0] <= KBIG[0] and y0 + KCELL[1] <= KBIG[1], "可汗第 %d 行放不进格子：%d×%d" % (row, w, h)
    return [f[y0:y0 + KCELL[1], x0:x0 + KCELL[0]] for f in fs], (int(KBO[0] - x0), int(KBO[1] - y0))

def pick(lab, pal, cov=0.45):
    """超采样的色号图 → 美术像素：每格取最多的色号，盖住不到一半的留空"""
    H, W = lab.shape[0] // SS, lab.shape[1] // SS
    B = lab.reshape(H, SS, W, SS).transpose(0, 2, 1, 3).reshape(H, W, -1)
    on = (B >= 0).mean(-1) >= cov
    out = np.zeros((H, W, 4), np.uint8)
    out[on, :3] = np.array(pal, np.uint8)[np.stack([(B == i).sum(-1) for i in range(len(pal))], -1).argmax(-1)[on]]
    out[on, 3] = 255
    return out

def wedge_row(row):
    """四帧裁进同一个格子；返回 (四帧, 原点在格里的位置)"""
    fs = [wedge(row, k) for k in range(4)]
    ys, xs = np.where(np.max([f[..., 3] for f in fs], 0) > 0)
    assert xs.max() - xs.min() < CELL[0] - 2 and ys.max() - ys.min() < CELL[1] - 2, "第 %d 行的尖锥放不进格子" % row
    x0, y0 = (xs.min() + xs.max() + 1) // 2 - CELL[0] // 2, (ys.min() + ys.max() + 1) // 2 - CELL[1] // 2
    return [f[y0:y0 + CELL[1], x0:x0 + CELL[0]] for f in fs], (int(BO[0] - x0), int(BO[1] - y0))


# ------------------------------------------------------------ 蹄后的沙尘：顺着跑的方向拉长的一绺
DUST = (44, 40)
DUSTC = [(197, 172, 147), (216, 193, 165), (233, 211, 183)]      # 同 mech_fx.gd 的 DUSTC：暗 / 中 / 亮
STAGE = [(13, 4.0, 0.0), (18, 6.4, 0.16), (19, 7.2, 0.52), (18, 7.6, 0.86)]   # 半长、半宽、破开多少

def vnoise(x, y, sd):
    """平滑噪声 0–1"""
    xi, yi = np.floor(x), np.floor(y); xf, yf = x - xi, y - yi
    xf, yf = xf * xf * (3 - 2 * xf), yf * yf * (3 - 2 * yf)
    def g(i, j): q = np.sin(i * 127.1 + j * 311.7 + sd * 74.7) * 43758.5453; return q - np.floor(q)
    return (g(xi, yi) * (1 - xf) + g(xi + 1, yi) * xf) * (1 - yf) + (g(xi, yi + 1) * (1 - xf) + g(xi + 1, yi + 1) * xf) * yf

def dust(row, st, var):
    a = math.radians(22.5 * row); f = (math.cos(a), math.sin(a))
    L, R, br = STAGE[st]
    W, H = DUST[0] * SS, DUST[1] * SS
    X, Y = np.meshgrid((np.arange(W) + 0.5) / SS - DUST[0] / 2, (np.arange(H) + 0.5) / SS - DUST[1] / 2)
    p, q = X * f[0] + Y * f[1], -X * f[1] + Y * f[0]
    sd = var * 17 + st * 5 + 3
    lob = vnoise(p / 5.0 + 9, q / 4.0 + 9, sd)
    rim = np.sqrt((p / L) ** 2 + (q / R) ** 2) - (lob - 0.5) * 0.55            # 边沿鼓包
    hole = vnoise(p / 4.2 + 31, q / 2.6 + 31, sd + 1)                         # 顺着跑的方向裂开
    on = (rim < 0.92) & (hole > br * lerp(0.5, 0.86, np.clip(np.abs(p) / L, 0, 1)))
    up = -Y / (R + abs(f[1]) * L * 0.35) + (lob - 0.5) * 0.9                    # 上亮下暗
    im = pick(np.where(on, np.where(up > 0.30, 2, np.where(up < -0.34, 0, 1)), -1), DUSTC, 0.5)
    # 扬起来的沙要透，越散越淡；受光的那一条留实（用户 12-26 嫌 Boss 特效太实，做法同 sami_twin_land_gen.py）
    import sami_twin_land_gen as T
    body, rim_, edge = [(0.92, 1.0, 0.75), (0.80, 1.0, 0.55), (0.62, 0.86, 0.45), (0.42, 0.60, 0.40)][st]
    return T.airy(im, (body, rim_, edge, 0.0), DUST[1], 1.0, [DUSTC[2]], [], 2.5)


def check_gd(wo, ko):
    """mech_fx.gd、twin_ride.gd 里抄的格子、原点要和这里一致"""
    want = {"CAV_FR": "Vector2(%d, %d)" % CELL, "CAV_ORG": "Vector2(%d, %d)" % ORG, "CAV_DU": "Vector2(%d, %d)" % DUST,
            "CAV_WO": "[" + ", ".join("Vector2(%d, %d)" % o for o in wo) + "]"}
    khan = {"WG_FR": "Vector2(%d, %d)" % KCELL, "WG_O": "[" + ", ".join("Vector2(%d, %d)" % o for o in ko) + "]"}
    out = []
    for f, wt in (("mech_fx.gd", want), ("twin_ride.gd", khan)):
        src = open(os.path.join(ROOT, "game", "themes", "sami", "mech", f), encoding="utf-8").read()
        bad = [k for k, v in wt.items() if "const %s := %s" % (k, v) not in src]
        if bad:
            out.append(f + " 要改成：\n" + "\n".join("const %s := %s" % (k, wt[k]) for k in bad))
    if out:
        raise SystemExit("\n".join(out))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--preview", default="", help="另存一张 3 倍放大的预览")
    args = ap.parse_args()
    jobs = [(a, i) for a in HEADS for i in range(FRAMES)]
    with ProcessPoolExecutor(8) as ex:
        wj = ex.map(wedge_row, range(len(HEADS)))
        kj = ex.map(bow_row, range(len(HEADS)))
        ims = list(ex.map(_one, jobs))
        wr, kr = list(wj), list(kj)
    for (a, i), im in zip(jobs, ims):
        ys, xs = np.where(im[..., 3] > 0)
        assert xs.min() > 0 and ys.min() > 0 and xs.max() < CELL[0] - 1 and ys.max() < CELL[1] - 1, "朝向 %g 第 %d 帧画出格了" % (a, i)   # 四周留 1 格空，免得采到邻帧
    top = np.concatenate([np.concatenate(ims[k * FRAMES:(k + 1) * FRAMES], 1) for k in range(len(HEADS))], 0)
    sil = np.where(top[:, :CELL[0] * 4, 3:] > 0, 255, 0).astype(np.uint8).repeat(4, 2)
    mid = np.concatenate([sil, np.concatenate([np.concatenate(w[0], 1) for w in wr], 0)], 1)
    low = np.zeros((DUST[1] * 5, top.shape[1], 4), np.uint8)
    dd = np.concatenate([np.concatenate([dust(r, st, v) for v in range(3) for st in range(4)], 1) for r in range(5)], 0)
    low[:, :dd.shape[1]] = dd
    sheet = np.concatenate([top, mid, low], 0)
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray(sheet, "RGBA").save(os.path.join(OUT, "cavalry.png"), optimize=True)
    big = np.concatenate([np.concatenate(r[0], 1) for r in kr], 0)
    Image.fromarray(big, "RGBA").save(os.path.join(OUT, "khan_wedge.png"), optimize=True)
    print("khan_wedge.png %d×%d，%d 个朝向 × 4 帧" % (big.shape[1], big.shape[0], len(HEADS)))
    H, W = sheet.shape[:2]
    print("cavalry.png %d×%d，%d 个朝向 × %d 帧，尖锥 4 帧，沙尘 5 × 12" % (W, H, len(HEADS), FRAMES))
    if args.preview:
        im = Image.new("RGBA", (W, H), (158, 156, 150, 255))
        im.alpha_composite(Image.fromarray(sheet, "RGBA"))
        im.resize((W * 3, H * 3), Image.NEAREST).convert("RGB").save(args.preview)
    check_gd([w[1] for w in wr], [k[1] for k in kr])


if __name__ == "__main__":
    main()
