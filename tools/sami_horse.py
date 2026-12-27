# -*- coding: utf-8 -*-
"""可汗的坐骑（双王「决胜」换形态，docs/448 §10.10）：程序骨架 → 站 / 奔 / 人立三种姿势的侧面像素图，给 tools/sami_mount_gen.py 拼人用。

造型只照官方插图里哈兰杜汗骑的那匹：弓起的脖子整片黑鳞甲、黑面甲、头顶一簇红翎、红皮毛、胸前黑甲、腿上长毛盖住蹄子、细长的尾巴末端一大团红穗、红缰绳。
和 tools/sami_cavalry_gen.py（冲阵的骑兵）是同一匹马的大号：椭球 / 渐细的肢体 → 每像素一个材质和一档明暗 → 色阶。
那边的材质按离地高度分（只跑平的），人立时会错，这里换成按部件自己的位置分。

骨架坐标：x 前、y 左（朝镜头）、z 上，单位 = 马肩高；镜头基本放平，和原作小人的侧面一致。
"""
import math

import numpy as np

from sami_cavalry_gen import FORE, HIND, V, dirdeg, key, rotp, strand

SS = 5
S = 37.8            # 美术像素 / 马肩高（12-28 跟着哈兰收小，原来 45）
TILT = 9.0          # 镜头俯角
HIDE, BARD, FLAME, HOOF, EYE, SADDLE, TRIM, FUR, BONE = range(9)


def _h(r):
    return np.array([[int(c[i:i + 2], 16) for i in (1, 3, 5)] for c in r], np.uint8)


RGB = {
    HIDE: _h(["#1e0507", "#430a0b", "#6b1210", "#912017", "#b63a26"]),
    BARD: _h(["#0b0c11", "#191b22", "#2c2f38", "#474b56", "#717681"]),
    FLAME: _h(["#4c0708", "#820f0c", "#b8200f", "#e2451b", "#ff8148"]),
    HOOF: _h(["#090506", "#150b0c", "#241213", "#381c1a", "#4d2a26"]),
    EYE: _h(["#ffb060"] * 5),
    SADDLE: _h(["#0c0b0f", "#1a191f", "#2b2a32", "#403f49", "#595866"]),
    TRIM: _h(["#54080a", "#7e100d", "#ad1f12", "#d4381b", "#f0602e"]),
    FUR: _h(["#2a0607", "#560d0c", "#861a12", "#b13120", "#d65a36"]),
    BONE: _h(["#4d3b33", "#7d6250", "#ad8b6c", "#d3b48d", "#efdab4"]),
}

HIP = V(-0.42, 0, 0.78)     # 人立时绕着转的点
SEAT = V(-0.07, 0, 1.015)   # 鞍面


class Sc:
    def __init__(self):
        self.p = []

    def ell(self, c, ax, mat, part, lit=0.0, w=1.0, fn=None, u=0.0):
        self.p.append((np.asarray(c, float), np.asarray(ax, float), mat, part, lit, w, fn, u))

    def ball(self, c, r, mat, part, **k):
        self.ell(c, np.eye(3) * r, mat, part, **k)

    def limb(self, a, b, ra, rb, mat, part, flat=1.0, u0=0.0, u1=0.0, dense=0.40, **k):
        a, b = np.asarray(a, float), np.asarray(b, float)
        L = np.linalg.norm(b - a) + 1e-9
        d = (b - a) / L
        yv = V(0, 1, 0) - d * d[1]
        yv /= np.linalg.norm(yv) + 1e-9
        zv = np.cross(d, yv)
        n = max(2, int(L / (min(ra, rb) * dense + 0.005)) + 1)
        for i in range(n):
            q = i / (n - 1)
            r = ra + (rb - ra) * q
            self.ell(a + (b - a) * q, np.stack([d * r, yv * r * flat, zv * r], 1), mat, part, u=u0 + (u1 - u0) * q, **k)

    def chain(self, pts, rad, mat, part, flat=1.0, **k):
        n = len(pts) - 1
        for i in range(n):
            self.limb(pts[i], pts[i + 1], rad[i], rad[i + 1], mat, part, flat, u0=i / n, u1=(i + 1) / n, **k)


def smooth(pts, m=6):
    """折线 → 顺滑的曲线（Catmull-Rom）"""
    P = [np.asarray(p, float) for p in pts]
    P = [2 * P[0] - P[1]] + P + [2 * P[-1] - P[-2]]
    out = []
    for i in range(1, len(P) - 2):
        for j in range(m):
            t = j / m
            out.append(0.5 * ((2 * P[i]) + (P[i + 1] - P[i - 1]) * t + (2 * P[i - 1] - 5 * P[i] + 4 * P[i + 1] - P[i + 2]) * t * t + (3 * P[i] - P[i - 1] - 3 * P[i + 1] + P[i + 2]) * t ** 3))
    out.append(P[-2])
    return out


def resample(v, n):
    x = np.linspace(0, 1, len(v))
    return list(np.interp(np.linspace(0, 1, n), x, v))


def ik2(a, c, l1, l2, bend):
    """两节：a 到 c，中间那个关节往 bend（+1 前、-1 后）弯；够不着就拉直"""
    dx, dz = c[0] - a[0], c[2] - a[2]
    d = min(math.hypot(dx, dz), l1 + l2 - 1e-4)
    base = math.atan2(dz, dx)
    al = math.acos(max(-1.0, min(1.0, (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d))))
    best = None
    for s in (1, -1):
        q = base + s * al
        k = V(a[0] + math.cos(q) * l1, a[1], a[2] + math.sin(q) * l1)
        if best is None or (k[0] - best[0]) * bend > 0:
            best = k
    return best


# ------------------------------------------------------------ 材质花纹：(马身局部坐标 P, 法线 N, 沿链位置 u) → 材质、明暗加减、留不留
def f_neck(P, N, u):
    """脖子：整片黑鳞，只有喉咙那一道露红毛"""
    a = N[..., 0] * 0.80 - N[..., 2] * 0.60
    mat = np.where(a > 0.62, HIDE, BARD)
    return mat, np.where(mat == BARD, scale_lines(N, u, 13.0), 0.0), None


def scale_lines(N, u, rows):
    r = (u * rows) % 1.0
    col = (N[..., 0] * 1.55 - N[..., 2] * 0.35) * 2.6 + (0.5 if int(u * rows) % 2 else 0.0)
    return np.where(r < 0.27, -0.42, 0.0) + np.where((col % 1.0) < 0.20, -0.26, 0.0)


def f_crest(P, N, u):
    return np.full(N.shape[:-1], BARD), scale_lines(N, u, 13.0) + 0.06, None


def f_head(P, N, u):
    """面甲：额头到鼻梁黑，下颌红"""
    f = N[..., 0] * 0.55 + N[..., 2] * 0.83
    return np.where(f > (0.02 if u < 0.78 else 0.45), BARD, HIDE), 0.0, None


def f_plate(P, N, u):
    r = (P[..., 2] * 12.0 + P[..., 0] * 3.0) % 1.0
    c = (P[..., 0] * 9.0 + (np.floor(P[..., 2] * 12.0 + P[..., 0] * 3.0) % 2) * 0.5) % 1.0
    return np.full(N.shape[:-1], BARD), np.where(r < 0.25, -0.42, 0.0) + np.where(c < 0.18, -0.22, 0.0), None


def f_saddle(P, N, u):
    """鞍毯：深色、红边，前后往下收成尖"""
    x, z = P[..., 0] + 0.04, P[..., 2]
    low = 0.575 + 0.55 * np.abs(x)
    side = 0.235 - 0.10 * np.clip(0.95 - z, 0, 1)
    mat = np.where((z < low + 0.050) | (np.abs(x) > side - 0.040), TRIM, SADDLE)
    fold = np.where(((x * 7.0 + z * 1.5) % 1.0) < 0.16, -0.22, 0.0)     # 几道布褶
    return mat, np.where(mat == SADDLE, fold, 0.0), (z > low) & (np.abs(x) < side)


STRIDE = 0.25        # 小跑：蹄子落地时前后各走多远


def trot(t):
    """一条腿第 t 拍：(前后, 离地, 蹄子转几度)。前半圈踩着地匀速往后，后半圈提起来往前"""
    t %= 1.0
    if t < 0.5:
        return STRIDE * (1 - 4 * t), 0.0, 24.0 - 40 * max(0.0, t - 0.36) / 0.14
    u = (t - 0.5) * 2
    return STRIDE * (-math.cos(math.pi * u)), 0.20 * math.sin(math.pi * u) ** 0.8, 24.0 - 80 * math.sin(math.pi * min(1.0, u * 1.15)) ** 0.7


def pose_stand(ph=0.0, **k):
    p = {"pitch": 0.0, "dz": 0.0, "neck": 0.0, "head": 0.0, "ph": ph, "tail": 0.0, "legs": "stand", "ext": 0.0, "blow": 0.0, "lift": 0.0}
    p.update(k)
    return p


def build(p):
    """p：pitch 人立角度（抬头为正）、dz / dx 身子升降、neck 脖子往前探多少度、head 低头多少度、ph 毛发飘的相位（0–1 一圈）、
    tail 尾巴往上甩多少（0 垂着、1 平着往后）、blow 毛发往后吹（0 垂着、1 平着）、
    legs：stand 四蹄站定（lift = 刨地的那只前蹄抬多高）、("trot", t) 小跑第 t 拍、("run", t) 奔跑第 t 拍、("rear", 前蹄收多少, 刨到哪一拍) 人立、
    ("brake", k) 前蹄蹬出去刹住"""
    s = Sc()
    ph, blow = p["ph"], p["blow"]
    sh = V(p.get("dx", 0.0), 0, p["dz"])

    def B(q):
        return rotp(np.asarray(q, float), HIP, p["pitch"]) + sh

    ex, ez = rotp(V(1, 0, 0), V(0, 0, 0), p["pitch"]), rotp(V(0, 0, 1), V(0, 0, 0), p["pitch"])
    s.inv = lambda P: _unrot(P - sh, HIP, p["pitch"])

    def el(c, rx, ry, rz, mat, part, **k):
        s.ell(B(c), np.stack([ex * rx, V(0, 1, 0) * ry, ez * rz], 1), mat, part, **k)

    br = 0.006 * math.sin(2 * math.pi * ph)     # 喘气
    # ---- 身子：胸深、腰收、臀圆
    spine = [(0.47, 0.80, 0.175, 0.135), (0.40, 0.785, 0.235, 0.170), (0.28, 0.775, 0.262, 0.195), (0.10, 0.770, 0.252, 0.210), (-0.08, 0.780, 0.232, 0.210),
             (-0.24, 0.795, 0.215, 0.205), (-0.38, 0.805, 0.226, 0.205), (-0.50, 0.800, 0.215, 0.180), (-0.60, 0.780, 0.160, 0.130)]
    for i in range(len(spine) - 1):
        a, b = spine[i], spine[i + 1]
        for j in range(6 + (i == len(spine) - 2)):
            q = j / 6
            x, z, rv, ry = [a[n] + (b[n] - a[n]) * q for n in range(4)]
            el(V(x, 0, z), 0.10, ry + br, rv + br, HIDE, "body")
    for sd in (-1, 1):      # 肩、臀的肌肉
        s.ell(B(V(0.33, sd * 0.120, 0.76)), np.stack([(ex * 0.95 + ez * 0.3) * 0.13, V(0, 0.085, 0), (ez * 0.95 - ex * 0.3) * 0.25], 1), HIDE, "body", lit=0.05)
        s.ell(B(V(-0.44, sd * 0.115, 0.79)), np.stack([ex * 0.19, V(0, 0.100, 0), ez * 0.215], 1), HIDE, "body", lit=0.05)
    # ---- 腿
    for kind, sd in (("F", 1), ("F", -1), ("H", 1), ("H", -1)):
        part, y, lit = kind + ("L" if sd > 0 else "R"), 0.115 * sd, 0.0 if sd > 0 else -0.30     # 远侧那两条压暗
        mode = p["legs"]
        if kind == "F":
            e = B(V(0.35, y, 0.62))
            l1, l2, l3 = 0.270, 0.215, 0.075
            if mode == "stand":
                up = p["lift"] if sd > 0 else 0.0
                ft = V(e[0] - sh[0] * 0 + (0.015 if sd > 0 else 0.075) + up * 0.10, y, 0.105 + up * 0.17)
                ft[0] = 0.35 + (-0.02 if sd > 0 else 0.17) + up * 0.14
                kn = ik2(e, ft, l1, l2, 1)
                pa = 24.0 - up * 95.0
            elif mode[0] in ("trot", "brake"):
                fx, up, pa = trot(mode[1] + (0.0 if sd > 0 else 0.5)) if mode[0] == "trot" else (0.30 * mode[1] + (0.0 if sd > 0 else 0.10), 0.0, 40.0)
                ft = V(0.37 + fx, y, 0.105 + up)
                kn = ik2(e, ft, l1, l2, 1)
            elif mode[0] == "run":
                a1, a2, a3 = key(FORE, mode[1] + (0.50 if sd > 0 else 0.62))
                kn = e + dirdeg(a1) * l1
                ft = kn + dirdeg(a2) * l2
                pa = a3
            else:
                k0 = mode[1]
                w = math.sin(2 * math.pi * (mode[2] + (0.0 if sd > 0 else 0.45)))
                a1 = p["pitch"] * 0.55 + 62 * k0 + 9 * w + (0 if sd > 0 else 16)
                a2 = a1 - (112 + 22 * w + (0 if sd > 0 else -26)) * k0
                kn = e + dirdeg(a1) * l1
                ft = kn + dirdeg(a2) * l2
                pa = a2 - 26 * k0
            top = e + V(0, 0, 0.05)
            s.limb(top, e + (kn - e) * 0.45, 0.112, 0.080, HIDE, part, 0.8, lit=lit)
            s.limb(e + (kn - e) * 0.45, kn, 0.080, 0.054, HIDE, part, 0.9, lit=lit)
            s.ball(kn, 0.055, HIDE, part, lit=lit)
            s.limb(kn, ft, 0.047, 0.042, HIDE, part, lit=lit)
            low, seg = (kn, ft), (l2, l3)
        else:
            hp = B(V(-0.42, y, 0.77))
            l1, l2, l3 = 0.225, 0.265, 0.235
            if mode == "stand" or mode[0] in ("rear", "trot", "brake"):
                if mode[0] == "trot":      # 对角：近侧后腿跟远侧前腿同拍
                    fx, up, pa = trot(mode[1] + (0.5 if sd > 0 else 0.0))
                    ft = V(-0.50 + fx, y, 0.105 + up * 0.8)
                    st = hp + dirdeg(26 + fx * 60) * l1
                elif mode[0] == "brake":
                    ft = V(-0.34 + (0.0 if sd > 0 else 0.16), y, 0.105)
                    st = hp + dirdeg(44) * l1
                    pa = 30.0
                elif mode == "stand":
                    ft = V(-0.56 + (0.0 if sd > 0 else 0.20), y, 0.105)
                    st = hp + dirdeg(24) * l1
                    pa = 24.0
                else:       # 后蹄踩死在地上，胯往下坐
                    ft = V(-0.40 + (0.0 if sd > 0 else 0.17), y, 0.105)
                    st = hp + dirdeg(48 + p["pitch"] * 0.18) * l1
                    pa = 26.0
                hk = ik2(st, ft, l2, l3, -1)
            else:
                a1, a2, a3, a4 = key(HIND, mode[1] + (0.0 if sd > 0 else 0.12))
                st = hp + dirdeg(a1) * l1
                hk = st + dirdeg(a2) * l2
                ft = hk + dirdeg(a3) * l3
                pa = a4
            s.limb(hp, st, 0.170, 0.122, HIDE, part, 0.62, lit=lit)
            s.limb(st, hk, 0.118, 0.056, HIDE, part, 0.75, lit=lit)
            s.ball(hk, 0.056, HIDE, part, lit=lit)
            s.limb(hk, ft, 0.049, 0.043, HIDE, part, lit=lit)
            low = (hk, ft)
        h = ft + dirdeg(pa) * 0.070
        s.limb(ft, h, 0.044, 0.042, HIDE, part, lit=lit)
        s.limb(h - dirdeg(pa) * 0.005, h + dirdeg(pa) * 0.050, 0.050, 0.066, HOOF, part, lit=lit)
        # 腿毛：从小腿中段往下披，盖住半个蹄子；跑起来往后拖
        dn = (low[1] - low[0]) / (np.linalg.norm(low[1] - low[0]) + 1e-9)
        for i, (q, bx, L) in enumerate(((0.45, -0.050, 0.20), (0.62, -0.055, 0.22), (0.80, -0.050, 0.20), (0.92, 0.030, 0.13), (0.70, 0.010, 0.17))):
            r0 = low[0] + (low[1] - low[0]) * q + V(bx, 0.03 * sd, 0)
            d = dn * (1 - 0.55 * blow) + V(-0.55 - 0.9 * blow, 0, -0.10)
            pt, rr = strand(r0, d, L * (1 + 0.25 * blow), 0.034, 4, ph, i * 1.3 + sd + (kind == "H") * 2, 0.022, 0.01, pw=0.7)
            s.chain(pt, rr, FUR, part, 0.8, lit=lit)
    # ---- 脖子：弓着；往前探 / 往后收由 neck 定
    base = V(0.38, 0, 0.92)

    def N(q):
        return B(rotp(np.asarray(q, float), base, -p["neck"]))

    cen = smooth([N((0.33, 0, 0.88)), N((0.50, 0, 1.04)), N((0.60, 0, 1.23)), N((0.655, 0, 1.41)), N((0.74, 0, 1.535))], 8)
    s.chain(cen, resample([0.235, 0.205, 0.168, 0.140, 0.118], len(cen)), BARD, "neck", 0.62, fn=f_neck)
    cr = smooth([N((0.21, 0, 0.99)), N((0.33, 0, 1.19)), N((0.425, 0, 1.38)), N((0.52, 0, 1.535)), N((0.655, 0, 1.625))], 8)
    s.chain(cr, resample([0.085, 0.092, 0.090, 0.082, 0.062], len(cr)), BARD, "neck", 0.95, fn=f_crest)
    # ---- 头
    poll = N((0.755, 0, 1.545))
    ha = math.radians(p["pitch"] * 0.35 - p["neck"] * 0.35 - 56.0 - p["head"])
    fw, up = V(math.cos(ha), 0, math.sin(ha)), V(-math.sin(ha), 0, math.cos(ha))
    hd = [poll, poll + fw * 0.17, poll + fw * 0.34, poll + fw * 0.47]
    s.chain(hd, [0.130, 0.122, 0.088, 0.074], HIDE, "head", 0.72, fn=f_head)
    s.ball(poll + fw * 0.12 - up * 0.070, 0.094, HIDE, "head")
    s.ball(poll + fw * 0.50 - up * 0.012, 0.070, HIDE, "head")
    s.ball(poll + fw * 0.535 + up * 0.030 + V(0, 0.05, 0), 0.018, HOOF, "head", w=2.0, lit=-1.0)     # 鼻孔
    s.limb(poll + fw * 0.38 - up * 0.052 + V(0, 0.05, 0), poll + fw * 0.53 - up * 0.040 + V(0, 0.05, 0), 0.012, 0.012, HOOF, "head", w=2.2, lit=-1.0)     # 嘴缝
    s.ball(poll + fw * 0.185 + up * 0.028 + V(0, 0.088, 0), 0.030, EYE, "head", w=3.0)
    for sd in (1, -1):
        s.limb(poll + up * 0.080 + V(0, sd * 0.05, 0) - fw * 0.02, poll + up * 0.225 - fw * 0.075 + V(0, sd * 0.06, 0), 0.040, 0.008, BARD, "ear", lit=0.0 if sd > 0 else -0.3)
    # 头顶一簇红翎：三根，跑起来往后倒
    for i, (a0, L) in enumerate(((104, 0.40), (126, 0.36), (84, 0.29))):
        a = math.radians(a0 + 34 * blow + p["pitch"] * 0.35 + 5 * math.sin(2 * math.pi * (ph + i * 0.2)))
        d = V(math.cos(a), 0, math.sin(a))
        r0 = poll + up * 0.10 - fw * 0.01
        s.chain([r0, r0 + d * L * 0.50, r0 + d * L], [0.018, 0.050, 0.008], FLAME, "plume", 0.6, w=1.6, lit=-0.05)
    # 下巴上那撮往上卷的红须
    pt, rr = strand(poll + fw * 0.36 - up * 0.075, (-0.9, 0, -0.75), 0.21, 0.036, 5, ph, 1.0, 0.03, 0.0, lift=0.10)
    s.chain(pt, rr, FLAME, "head", lit=-0.12)
    # 胸甲 + 红边 + 垂下来的长毛
    for i in range(7):
        q = i / 6
        el(V(0.500 - 0.030 * q, 0, 0.955 - 0.30 * q), 0.070, 0.150 - 0.055 * q, 0.085, BARD, "chest", fn=f_plate)
    for sd in (1, -1):
        s.limb(B(V(0.36, sd * 0.175, 0.90)), B(V(0.50, sd * 0.070, 0.62)), 0.026, 0.022, TRIM, "chest", w=1.4)
    for i, (yy, L) in enumerate(((0.09, 0.27), (-0.07, 0.27), (0.02, 0.33), (0.13, 0.20))):
        pt, rr = strand(B(V(0.475 - 0.03 * i, yy, 0.64)), V(-0.30 - 0.9 * blow, 0, -1.0 + 0.45 * blow), L, 0.050, 5, ph, i * 1.3, 0.030, 0.02)
        s.chain(pt, rr, FUR, "chest", 0.8, lit=-0.08)
    # ---- 鞍毯、肚带、腹侧长毛
    for x in (-0.16, -0.08, 0.0, 0.08):
        el(V(x, 0, 0.785), 0.30, 0.232, 0.262, SADDLE, "saddle", fn=f_saddle)
    for i, (x, L) in enumerate(((-0.30, 0.20), (-0.20, 0.17), (-0.36, 0.24), (0.24, 0.17))):
        pt, rr = strand(B(V(x, 0.155, 0.63)), V(-0.35 - 0.9 * blow, 0, -1.0 + 0.45 * blow), L, 0.040, 4, ph, i * 1.1, 0.03, 0.02)
        s.chain(pt, rr, FUR, "body", lit=-0.15)
    # ---- 尾：细长一根，末端一大团红穗
    t0 = B(V(-0.665, 0, 0.885))
    td = V(-1.0, 0, 0.30 * p["tail"] - 0.62 * (1 - p["tail"]) + p["pitch"] / 60.0 * -0.35)
    pt, rr = strand(t0, td, 0.60, 0.050, 8, ph, 0.4, 0.055, 0.05, lift=0.16 - 0.24 * p["tail"], tip=0.032, pw=0.45)
    s.chain(pt, rr, HIDE, "tail")
    te = pt[-1]
    dd = 0.55 * (1 - p["tail"])
    for i, (dz, L) in enumerate(((0.05, 0.60), (-0.32, 0.58), (-0.68, 0.46), (0.38, 0.46), (-0.10, 0.50))):
        q, r2 = strand(te + V(0.05, 0, 0), (-1.0, 0.08 * (i - 2), dz - dd), L, 0.112, 7, ph, i * 0.9 + 0.8, 0.075, 0.04, pw=0.72)
        s.chain(q, r2, FLAME, "tail", 0.8, lit=-0.14)
    s.seat = B(SEAT)
    s.bit = poll + fw * 0.455 - up * 0.045 + V(0, 0.07, 0)
    s.stir = B(V(0.03, 0.24, 0.63))
    return s


def _unrot(P, piv, deg):
    r = math.radians(-deg)
    d = P - piv
    c, q = math.cos(r), math.sin(r)
    return np.stack([piv[0] + c * d[..., 0] - q * d[..., 2], d[..., 1] + piv[1], piv[2] + q * d[..., 0] + c * d[..., 2]], -1)


LIGHT = V(-0.34, 0.46, 0.90)
LIGHT /= np.linalg.norm(LIGHT)


def cam():
    f = math.radians(TILT)
    return np.array([[1, 0, 0], [0, -math.sin(f), math.cos(f)], [0, math.cos(f), math.sin(f)]])


def to_px(q, org, s_px=S):
    """骨架坐标 → 图里的美术像素（左上角为原点）"""
    c = cam() @ np.asarray(q, float)
    return org[0] + c[0] * s_px, org[1] - c[1] * s_px


def render(sc, cell, org, s_px=S, only=None, skip=()):
    """画成美术像素；only / skip 按部件名挑（近侧的头颈要不要单独出）"""
    M = cam()
    W, H, k = cell[0] * SS, cell[1] * SS, s_px * SS
    ox, oy = org[0] * SS, org[1] * SS
    dep = np.full((H, W), -1e9, np.float32)
    mat = np.full((H, W), -1, np.int16)
    lig = np.zeros((H, W), np.float32)
    par = np.full((H, W), -1, np.int16)
    wgt = np.ones((H, W), np.float32)
    Ls = M @ LIGHT
    parts = {}
    for c, ax, m, part, lit, w, fn, u in sc.p:
        if part in skip or (only and part not in only):
            continue
        cc, A = M @ c, M @ ax
        cov = A @ A.T
        ex, ey = math.sqrt(cov[0, 0]), math.sqrt(cov[1, 1])
        x0, x1 = max(0, int(ox + (cc[0] - ex) * k)), min(W, int(ox + (cc[0] + ex) * k) + 2)
        y0, y1 = max(0, int(oy - (cc[1] + ey) * k)), min(H, int(oy - (cc[1] - ey) * k) + 2)
        if x0 >= x1 or y0 >= y1:
            continue
        Q = np.linalg.inv(cov + np.eye(3) * 1e-9)
        dx = ((np.arange(x0, x1) + 0.5 - ox) / k - cc[0])[None, :]
        dy = (-(np.arange(y0, y1) + 0.5 - oy) / k - cc[1])[:, None]
        aa, bb = Q[2, 2], Q[0, 2] * dx + Q[1, 2] * dy
        disc = bb * bb - aa * (Q[0, 0] * dx * dx + 2 * Q[0, 1] * dx * dy + Q[1, 1] * dy * dy - 1)
        ok = disc > 0
        if not ok.any():
            continue
        dz = (-bb + np.sqrt(np.maximum(disc, 0))) / aa
        D = cc[2] + dz
        sub = dep[y0:y1, x0:x1]
        win = ok & (D > sub)
        if not win.any():
            continue
        n = np.stack(np.broadcast_arrays(Q[0, 0] * dx + Q[0, 1] * dy + Q[0, 2] * dz, Q[1, 0] * dx + Q[1, 1] * dy + Q[1, 2] * dz, Q[2, 0] * dx + Q[2, 1] * dy + Q[2, 2] * dz), -1)
        n /= np.linalg.norm(n, axis=-1, keepdims=True) + 1e-9
        li = n @ Ls + lit
        mm = np.full(D.shape, m, np.int16)
        if fn is not None:
            P = sc.inv(np.stack(np.broadcast_arrays(cc[0] + dx, cc[1] + dy, D), -1) @ M)
            mm, add, keep = fn(P, n @ M, u)
            li = li + add
            if keep is not None:
                win = win & keep
                if not win.any():
                    continue
        pid = parts.setdefault(part, len(parts))
        sub[win] = D[win]
        mat[y0:y1, x0:x1][win] = mm[win]
        lig[y0:y1, x0:x1][win] = np.broadcast_to(li, D.shape)[win]
        par[y0:y1, x0:x1][win] = pid
        wgt[y0:y1, x0:x1][win] = w
    return _shade(*_down(dep, mat, lig, par, wgt, cell))


def _down(dep, mat, lig, par, wgt, cell):
    W, H = cell
    d, m, l, p, w = [a.reshape(H, SS, W, SS).transpose(0, 2, 1, 3).reshape(H, W, SS * SS) for a in (dep, mat, lig, par, wgt)]
    alpha = ((m >= 0) * w).sum(-1) / (SS * SS) >= 0.46
    om, ol, od = np.full((H, W), -1, np.int16), np.zeros((H, W), np.float32), np.full((H, W), -1e9, np.float32)
    best = np.zeros((H, W), np.float32)
    for mt in np.unique(m[m >= 0]):
        sel = m == mt
        sc = (sel * w).sum(-1)
        b = sc > best
        if b.any():
            ol = np.where(b, np.where(sel, l, 0).sum(-1) / np.maximum(sel.sum(-1), 1), ol)
            od = np.where(b, np.where(sel, d, -1e9).max(-1), od)
            om, best = np.where(b, mt, om), np.where(b, sc, best)
    pm, bp = np.zeros((H, W), np.int32), np.zeros((H, W), np.int32)
    for pt in np.unique(p[p >= 0]):
        cn = (p == pt).sum(-1)
        pm, bp = np.where(cn > bp, pt, pm), np.maximum(cn, bp)
    om[~alpha] = -1
    return om, ol, alpha, od, pm


TH = [-0.02, 0.30, 0.60, 0.86]


def _shade(m, l, alpha, d, p):
    idx = np.digitize(l, TH)
    keep = np.isin(m, (EYE,))
    for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):       # 部件前后断开的地方压一道暗线
        q, qa, qp = [np.roll(np.roll(a, dy, 0), dx, 1) for a in (d, alpha, p)]
        idx = np.where(alpha & qa & (q - d > 0.06) & (qp != p) & ~keep, 0, idx)
    for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):       # 轮廓：最外一圈最暗，同原作小人的描边
        idx = np.where(alpha & ~np.roll(np.roll(alpha, dy, 0), dx, 1) & ~keep, np.where(np.isin(m, (FLAME, TRIM)), 1, 0), idx)
    out = np.zeros(m.shape + (4,), np.uint8)
    for mt in np.unique(m[m >= 0]):
        s = m == mt
        out[s, :3] = RGB[int(mt)][np.clip(idx[s], 0, 4)]
        out[s, 3] = 255
    return out
