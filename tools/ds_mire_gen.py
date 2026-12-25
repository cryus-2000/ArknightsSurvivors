# -*- coding: utf-8 -*-
"""水月的溟痕照原作重画（docs/458，旋钮 render/mire_calm，缺省关）：程序生成，不用原作像素，固定种子、重跑结果一样。

依据（PRTS 关卡地图预览）：水月肉鸽第四层「溟痕乐园」ro2_n_4_5（二十多格连成一片）、愚人号 act17side_03 / act17side_ex04、act36side_06。
看到的：一张镂空的灰蓝网，粗细不一、会断开；网眼有大有小，看得见底下的地面；一个大洞，右下贴着一片蓝紫的膜，左沿一小段青白的亮光；
从膜上散开几根灰白的枝杈，洞下垂两根短的。没有绿色，没有小疙瘩，亮的地方很少。

网按世界坐标铺（周期 128 美术像素），固定在地上：溟痕长大只是露出更多，几滩挨着时网自然接上。

出三张图（game/art/world/mire/）：
  mire2_web        256×640：五层竖排，每层 128×128（横着重复一遍，取一行不用折返）
                   0 整张网 + 膜 + 枝杈 + 亮光　1 细一档，还有膜和亮光　2 再细一档，只有网　3 小滩用：只有网　4 最外一圈：断续的一道边
                   游戏里从外到里一圈圈取 4 → 2 → 1 → 0，所以枝越往外越细；小滩（横半径 < 22）取 4 → 3
  mire2_web_emit   256×256：0、1 两层的发光
  mire2_edge       1024×192：黑潮圈边那条长带的岸边，16 像素一格。x = 相位（(px/16) × 8 + py/16）× 16，y = 片号 × 16；
                   片号同 mire_edge_atlas（N E S W、外角 NW NE SE SW、内角 NW NE SE SW）

用法：py -3.12 tools/ds_mire_gen.py [预览图路径]
"""
import math, os, random, sys
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from ds_seabed_gen import OUT, SQ, pn, rank, save, sh

P = 128                    # 网的周期（美术像素）
TAU = math.tau
WASH = (6, 15, 30, 112)                                                                 # 网眼里：地面压一层暗蓝
WEB = np.array([(25, 35, 46), (45, 60, 73), (65, 84, 97), (94, 114, 124)], np.uint8)
BR = np.array([(60, 82, 98), (88, 112, 126), (122, 144, 154), (158, 176, 180)], np.uint8)
BLUE = np.array([(48, 68, 126), (66, 98, 176), (100, 142, 216)], np.uint8)
CY = np.array([(70, 164, 206), (120, 220, 240), (200, 248, 252)], np.uint8)
MOT = [(34, 32, 1.0, 0), (104, 82, 0.95, 1), (38, 98, 0.78, 2), (98, 20, 0.8, 3)]      # 四丛：大洞的中心、大小、编号；多大一滩都至少露出一丛
ANG = ((-2.35, -1.75, -0.95, -0.3), (-2.2, -1.3, -0.6), (-2.0, -1.2, -0.3), (-2.45, -1.5, -0.8))    # 每丛枝杈朝哪几个方向散开（都朝上）
yy, xx = np.mgrid[0:P, 0:P].astype(float)


def tor(a):
    return (a + P / 2) % P - P / 2


def blur(m, s):
    k = np.fft.fftfreq(P)[:, None] ** 2 + np.fft.fftfreq(P)[None] ** 2
    return np.fft.ifft2(np.fft.fft2(m.astype(float)) * np.exp(-2 * math.pi ** 2 * s * s * k)).real


class Pix:
    """枝杈的像素：同一格取亮的，朝光（右上）亮一档、背光暗一档"""
    def __init__(self):
        self.p = {}

    def dot(self, x, y, w, v):
        for dy in range(-3, 4):
            for dx in range(-3, 4):
                if dx * dx + dy * dy <= (w / 2) ** 2 + 0.15:
                    q = (int(round(x)) + dx) % P, (int(round(y)) + dy) % P
                    u = v + (1 if dx - dy > 0 and w > 1.7 else 0) - (1 if dx - dy < 0 and w > 1.7 else 0)
                    self.p[q] = max(self.p.get(q, 0), max(0, min(3, u)))


def limb(r, x, y, a, L, w0, bend, fork, px, d=0):
    """一根枝：根粗梢细，缓缓地弯，长的分一两次叉"""
    fk = [int(L * r.uniform(0.35, 0.5))] + ([int(L * r.uniform(0.6, 0.75))] if L > 18 else []) if fork and d < 2 else []
    sg = r.choice((-1, 1))
    for s in range(int(L)):
        k = s / L
        a += bend + r.uniform(-0.04, 0.04)
        x += math.cos(a) * 0.95
        y += math.sin(a) * 0.95 * 0.8
        px.dot(x, y, max(1.0, w0 * (1 - k * 0.8)), 1 if k < 0.55 else 2)
        if s in fk:
            limb(r, x, y, a + sg * r.uniform(0.45, 0.75), L * 0.5, max(1.2, w0 * (1 - k * 0.8) * 0.8), -bend, fork, px, d + 1)
            sg = -sg


def layers():
    """五层，每层 (本体, 发光)"""
    X, Y = xx + (pn(911, 26, P, P, 1) - 0.5) * 13, yy + (pn(912, 26, P, P, 1) - 0.5) * 10      # 推弯：洞口不是正椭圆
    ds = lambda a, b: np.hypot(tor(X - a), tor(Y - b) / SQ)
    # 网：几十个洞心，两边一样远的地方就是网；洞大小差得多
    r, pts = random.Random(12), []
    for _ in range(6000):
        x, y = r.uniform(0, P), r.uniform(0, P)
        if min(math.hypot(tor(x - a), tor(y - b) / SQ) / s for a, b, s, _k in MOT) < 17:
            continue
        md = r.uniform(16, 28)
        if all(math.hypot(tor(x - a), tor(y - b) / SQ) > max(md, m2 * 0.8) for a, b, m2 in pts):
            pts.append((x, y, md))
    F = np.stack([ds(a, b) for a, b, _ in pts] + [ds(a, b) - 3 * s for a, b, s, _k in MOT])
    F.sort(0)
    f = F[1] - F[0]
    mass, hole = np.zeros((P, P)), np.zeros((P, P), bool)
    for a, b, s, _k in MOT:
        for ox, oy, q in ((13, -6, 10), (9, 9, 10), (-3, 12, 7), (-13, 3, 5)):              # 实的那块：洞的右边和下边
            mass = np.maximum(mass, np.clip(1 - np.hypot(tor(xx - a - ox * s), tor(yy - b - oy * s) / SQ) / (q * 1.7 * s), 0, 1))
        hole |= ds(a, b) < 9.5 * s
    w = 2.3 + 7.6 * (pn(913, 17, P, P, 1) - 0.30) + 12 * mass                           # 粗细跟着噪声走，细到没有就断开：是枝，不是蜂窝
    lay = [(blur(f < w + dw, 1.15) > 0.5) & ~hole for dw in (0, -1.6, -3.4, 0.6)]
    # 枝杈：从膜的右上散开几根，左边一根，洞下垂两根
    px = Pix()
    for a, b, s, k in MOT:
        r = random.Random(60 + k)
        for j, ang in enumerate(ANG[k]):
            limb(r, a + 13 * s + (j - 1.5) * 1.6, b - 5 * s + abs(j - 1.5), ang + r.uniform(-0.12, 0.12), r.uniform(17, 25) * s, 3.0 * s, r.choice((-1, 1)) * r.uniform(0.008, 0.028), j != 0, px)
        limb(r, a - 13 * s, b - 3 * s, -2.5, 13 * s, 2.6, 0.03, True, px)
        for dx, L in ((-4, 12), (7, 9)):
            limb(r, a + dx * s, b + 14 * s * SQ + 2, math.pi / 2 + r.uniform(-0.25, 0.25), L * s, 3.0 * s, r.uniform(-0.02, 0.02), False, px)
    px.p = {q: v for q, v in px.p.items() if not hole[q[1], q[0]]}
    bm = np.zeros((P, P), bool)
    for x, y in px.p:
        bm[y, x] = True
    # 蓝紫膜：洞的右下，打散成几块
    blue = np.zeros((P, P))
    for a, b, s, _k in MOT:
        blue = np.maximum(blue, 1.25 * np.clip(1 - np.hypot(tor(xx - a - 5 * s), tor(yy - b - 9 * s) / 0.62) / (15 * s), 0, 1))
    blue = blue * 0.82 + (pn(914, 6, P, P, 1.5) * 0.65 + pn(915, 16, P, P, 1.3) * 0.35 - 0.5) * 2.0
    # 青白亮光：洞左沿弯弯的一小段，再零星两三粒
    cy = []
    for a, b, s, k in MOT:
        r = random.Random(80 + k)
        x, y = a - 9.5 * s, b - 6 * s
        for i in range(int(15 * s)):
            if i not in (5, 6):
                cy.append((x, y, 2 if i % 6 in (1, 2) else 1))
            if i == 9:
                cy += [(x - j, y + j * 0.4, 1 if j < 3 else 0) for j in range(1, 5)]
            y += 0.95
            x += (-0.45 if i < 4 else 0.1 if i < 8 else 0.7) + r.uniform(-0.35, 0.35)
        cy += [(a + dx * s, b + dy * s, 3) for dx, dy in ((20, 2), (3, -9), (-15, 11))]
    tone = rank(pn(902, 30, P, P, 1.4) * 0.65 + pn(903, 11, P, P, 1.2) * 0.35)
    full = np.full((P, P), 255, np.uint8)
    out = []
    for li, m in enumerate(lay):
        im, em = np.zeros((P, P, 4), np.uint8), np.zeros((P, P, 4), np.uint8)
        lb = bm if li == 0 else bm & m if li == 1 else bm & False
        al = m | lb
        im[~al] = WASH
        im[~al & sh(al, 1)] = (5, 11, 20, 205)                     # 网浮在地上：洞的上沿有两格影子
        im[~al & ~sh(al, 1) & sh(al, 2)] = (5, 12, 22, 160)
        lit = m & (~sh(m, 1) | ~sh(m, 0, -1))
        dk = m & (~sh(m, -1) | ~sh(m, 0, 1)) & ~lit
        v = 1 + (tone > 0.52).astype(int)
        v = np.where(lit, np.minimum(3, v + 1), np.where(dk, np.maximum(0, v - 1), v))
        im[m] = np.dstack([WEB[v], full])[m]
        if li < 2:
            bl, bv = m & (blue > 0.42), np.digitize(blue, (0.64, 0.98))
            im[bl] = np.dstack([BLUE[bv], full])[bl]
            for i, t in ((1, 46), (2, 96)):
                em[bl & (bv == i)] = (*BLUE[i], t)
            im[sh(lb, 1) & ~lb & m & ~bl] = (*WEB[0], 255)         # 枝杈在膜上的影子
            for (x, y), q in px.p.items():
                if lb[y, x]:
                    im[y, x], em[y, x] = (*BR[q], 255), 0
            for x, y, k in cy:
                x, y = int(round(x)) % P, int(round(y)) % P
                if k == 3 and not al[y, x]:
                    continue
                im[y, x], em[y, x] = (*CY[min(2, k)], 255), (*CY[min(2, k)], 255 if k > 1 else 190)
                for dx in (-1, 1) if k == 3 else ():
                    im[y, (x + dx) % P], em[y, (x + dx) % P] = (*CY[0], 255), (*CY[0], 120)
        out.append((im, em))
    im = np.zeros((P, P, 4), np.uint8)
    im[:] = WASH
    im[pn(916, 12, P, P, 1) > 0.36] = (62, 88, 106, 255)
    out.append((im, None))
    return out


def wave(seed, k, n=P):
    """岸线离格边多远（16 像素一格时 4–11）：几个整周期的正弦叠起来，首尾接得上，只有缓坡没有小齿"""
    r = random.Random(seed)
    ph = [r.uniform(0, math.tau) for _ in range(3)]
    return [k * (7.4 + 2.2 * math.sin(math.tau * (2 * i / n) + ph[0]) + 1.3 * math.sin(math.tau * (3 * i / n) + ph[1]) + 0.5 * math.sin(math.tau * (7 * i / n) + ph[2])) for i in range(n)]


def edges(L, C):
    """长带的岸边：离岸越近，网越细（和溟痕的几圈一个规矩），最外一格是那道断续的边"""
    NP = P // C
    hn, he, hs, hw = (wave(611 + i, C / 16.0) for i in range(4))
    out = np.zeros((12 * C, NP * NP * C, 4), np.uint8)
    for pi in range(NP):
        for pj in range(NP):
            gx, gy = pi * C, pj * C
            def inside(t, x, y):
                X, Y = (gx + x) % P, (gy + y) % P
                n, e, s, w = hn[X], C - 1 - he[Y], C - 1 - hs[X], hw[Y]
                if t == 0: return y >= n
                if t == 1: return x <= e
                if t == 2: return y <= s
                if t == 3: return x >= w
                # 角：两头分别接上相邻边片在接缝处的高度，中间走一段椭圆弧
                xl, xr, yt, yb = gx % P, (gx + C) % P, gy % P, (gy + C) % P
                if t == 4: a, b, q, r = C - hw[yb], C - hn[xr], C - x, C - y             # 外角 NW：里面在右下
                elif t == 5: a, b, q, r = C - 1 - he[yb] + 1, C - hn[xl], x + 1, C - y       # NE：左下
                elif t == 6: a, b, q, r = C - he[yt], C - hs[xl], x + 1, y + 1                # SE：左上
                elif t == 7: a, b, q, r = C - hw[yt], C - hs[xr], C - x, y + 1                # SW：右上
                elif t == 8: a, b, q, r = hw[yt], hn[xl], x + 0.5, y + 0.5                    # 内角 NW：只空出左上一角
                elif t == 9: a, b, q, r = he[yt], hn[xr], C - 0.5 - x, y + 0.5
                elif t == 10: a, b, q, r = he[yb], hs[xr], C - 0.5 - x, C - 0.5 - y
                else: a, b, q, r = hw[yb], hs[xl], x + 0.5, C - 0.5 - y
                d = (max(0, q) / a) ** 2 + (max(0, r) / b) ** 2
                return d <= 1.0 if t < 8 else d >= 1.0
            for t in range(12):
                m = np.array([[inside(t, x, y) for x in range(-8, C + 8)] for y in range(-8, C + 8)])
                q = m[8:-8, 8:-8]
                near = lambda k: ~(m[8 - k:C + 8 - k, 8:-8] & m[8 + k:C + 8 + k, 8:-8] & m[8:-8, 8 - k:C + 8 - k] & m[8:-8, 8 + k:C + 8 + k])
                c = np.zeros((C, C, 4), np.uint8)
                for li, k in ((0, 0), (1, 8), (2, 4), (4, 1)):
                    b = q & near(k) if k else q
                    c[b] = L[li][0][gy:gy + C, gx:gx + C][b]
                out[t * C:t * C + C, (pi * NP + pj) * C:(pi * NP + pj) * C + C] = c
    return out


def build():
    L = layers()
    dup = lambda a: np.concatenate([a, a], 1)
    return {"mire2_web": np.concatenate([dup(q[0]) for q in L]), "mire2_web_emit": np.concatenate([dup(q[1]) for q in L[:2]]), "mire2_edge": edges(L, 16)}


def preview(path, S):
    """铺在海床上看一屏（400×240 美术像素），放大 3 倍；取法同 map.gd 的 _calm_spans"""
    bed = Image.open(os.path.join(OUT, "ds", "ds_bed.png")).convert("RGBA").crop((60, 60, 460, 300))
    can = np.zeros((240, 400, 4), np.uint8)
    for cx, cy, rx, sd in ((75, 75, 56, 1), (150, 110, 44, 2), (235, 60, 32, 3), (290, 150, 24, 4), (330, 60, 14, 5), (345, 72, 12, 6), (358, 84, 13, 7), (220, 190, 18, 8), (90, 195, 34, 9)):
        am = min(2.0, rx * 0.04)
        for li, g in ((4, 0), (2, 1), (1, 4), (0, 8)) if rx >= 22 else ((4, 0), (3, 1)):
            ry = rx * SQ - g * 0.85
            for y in range(int(cy - ry) // 2 * 2, int(cy + ry) + 2, 2):
                t = (y + 1 - cy) / ry
                if abs(t) < 1:
                    h = (rx - g) * math.sqrt(1 - t * t)
                    x0 = round(cx - h - am * (0.8 * math.sin(y * 0.13 + sd) + math.sin(y * 0.06 + sd * 2.3)))
                    x1 = round(cx + h + am * (0.8 * math.sin(y * 0.12 + sd * 3.1) + math.sin(y * 0.07 + sd * 1.7)))
                    for Y in (y, y + 1):
                        if 0 <= Y < 240 and x1 > x0:
                            xs = np.arange(max(0, x0), min(400, x1))
                            can[Y, xs] = S["mire2_web"][li * P + Y % P, xs % P]
    bed.alpha_composite(Image.fromarray(can))
    bed.convert("RGB").resize((1200, 720), 0).save(path)


if __name__ == "__main__":
    S = build()
    for n, a in S.items():
        save(Image.fromarray(a, "RGBA"), os.path.join(OUT, "mire", n + ".png"))
    if len(sys.argv) > 1:
        preview(sys.argv[1], S)
