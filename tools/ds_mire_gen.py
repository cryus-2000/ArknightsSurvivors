# -*- coding: utf-8 -*-
"""水月的溟痕照原作重画（docs/458，旋钮 render/mire_calm，缺省开）：程序生成，不用原作像素，固定种子、重跑结果一样。

依据：愚人号 SN-EX-6 对局截图（膜铺开一大片的样子，最清楚）；PRTS 地图预览 ro2_n_4_5「溟痕乐园」、act17side_03 / act17side_ex04、act36side_06。
看到的：一层半透明的灰膜，绷在大大小小的圆洞之间，边都是往里凹的弧，几个洞交界的地方宽、两洞之间窄；正中一个洞，蓝光贴着洞的下沿右沿抹开，
左沿一段青白的亮；膜上有往外散的浅色褶光，离远了就淡下去。蓝只在发光的地方，膜本身是灰的。没有绿色，没有小疙瘩，没有一根根的枝。

膜按世界坐标铺（周期 128 美术像素），固定在地上：溟痕长大只是露出更多，几滩挨着时膜自然接上。

出三张图（game/art/world/mire/）：
  mire2_web        256×640：五层竖排，每层 128×128（横着重复一遍，取一行不用折返）
                   0 整张膜 + 蓝光　1 暗一档　2 再暗一档，没有蓝光　3 小滩用：同一张膜缩小一半，巴掌大一滩也看得到亮心　4 最外一圈的边：有膜搭上来的地方亮，洞口上淡
                   游戏里从外到里一圈圈取 4 → 2 → 1 → 0，所以膜越往外越暗；小滩（横半径 < 22）只取 3，不描边：怪物拖出来的一串才连成一片
  mire2_web_emit   256×256：0、1 两层的发光
  mire2_edge       1024×192：黑潮圈边那条长带的岸边，16 像素一格。x = 相位（(px/16) × 8 + py/16）× 16，y = 片号 × 16；
                   片号同 mire_edge_atlas（N E S W、外角 NW NE SE SW、内角 NW NE SE SW）

用法：py -3.12 tools/ds_mire_gen.py [预览图路径]
"""
import math, os, random, sys
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from ds_seabed_gen import OUT, SQ, pn, save, sh

P = 128                    # 周期（美术像素）
TAU = math.tau
WASH = (16, 25, 43, 108)                                                                 # 洞里：地面蒙一层暗蓝，还看得见
FILM = np.array([(47, 54, 72, 150), (58, 66, 87, 172), (72, 81, 105, 192), (92, 102, 128, 212), (118, 129, 156, 232), (152, 164, 189, 246)], np.uint8)
VEIL = (38, 48, 70, 134)                                                                # 洞沿里面薄薄一层：膜绷到这里快没了
BLUE = np.array([(48, 74, 158, 214), (64, 102, 210, 234), (108, 156, 244, 250)], np.uint8)
CY = np.array([(92, 166, 232, 255), (150, 214, 250, 255), (222, 244, 255, 255)], np.uint8)
MOT = [(26, 26, 1.0, 0, -95), (92, 20, 0.8, 35, 160), (60, 64, 0.95, -20, 20), (112, 70, 0.8, 10, None), (24, 102, 0.88, 25, -150), (84, 112, 0.9, -10, -60)]     # 亮心：中间那个洞的中心、大小、转多少度、哪一边豁开（和旁边的洞连成一个）
yy, xx = np.mgrid[0:P, 0:P].astype(float)


def tor(a):
    return (a + P / 2) % P - P / 2


def blur(m, s):
    k = np.fft.fftfreq(P)[:, None] ** 2 + np.fft.fftfreq(P)[None] ** 2
    return np.fft.ifft2(np.fft.fft2(m.astype(float)) * np.exp(-2 * math.pi ** 2 * s * s * k)).real


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def holes():
    """膜上的洞，先大后小往里塞。洞和洞之间留多宽就是膜多宽：亮心附近宽，远处窄，窄到没有就破开，连成一个大洞"""
    r = random.Random(29)
    hs = [(a, b, 9.5 * s, 1.0) for a, b, s, _t, _o in MOT]
    for a, b, s, _t, o in MOT:
        if o is not None:
            hs.append((a + 14 * s * math.cos(math.radians(o)), b + 14 * s * math.sin(math.radians(o)) * SQ, 7.5 * s, 1.0))
    wide = lambda x, y: max(max(0.0, 1 - math.hypot(tor(x - a), tor(y - b) / SQ) / (30 * s)) for a, b, s, _t, _o in MOT)
    for lo, hi, n in ((13, 17, 900), (10, 13, 900), (7.5, 10, 1500), (5.5, 7.5, 1500)):
        for _ in range(n):
            x, y, q, e = r.uniform(0, P), r.uniform(0, P), r.uniform(lo, hi), r.uniform(0.8, 1.15)
            w = wide(x, y)
            if (w > 0.2 and q > 11) or (w < 0.12 and q < 8):         # 小洞只挤在亮心旁边
                continue
            gap = -2.0 + 8 * w + r.uniform(0, 3.5)
            if all(math.hypot(tor(x - a), tor(y - b) / SQ) > q + c + gap for a, b, c, _e in hs):
                hs.append((x, y, q, e))
    return hs


def paint(D, lum, blue, near, cy, cut, dim, glow, wash):
    """一层的像素：D 离洞沿多远，lum 膜多亮，blue 蓝光多强，near 离亮心多近（远的膜淡），cy 青白亮点（-1 = 没有）"""
    keep = np.digitize(near, (0.06, 0.2, 0.36))
    fade = np.array([0.38, 0.64, 0.86, 1.0])[keep]
    m = blur(D > cut, 0.9) > 0.5
    im, em = np.zeros((P, P, 4), np.uint8), np.zeros((P, P, 4), np.uint8)
    im[:] = (*WASH[:3], wash)
    im[~m & (blur(D > cut - 1.8, 0.9) > 0.5) & (keep > 1)] = (*VEIL[:3], max(wash, VEIL[3]))
    s1, s2 = ~m & sh(m, 1), ~m & ~sh(m, 1) & sh(m, 2)             # 膜浮在地上：洞的上沿有两格影子
    im[s1 & (keep > 1)], im[s2 & (keep > 2)] = (10, 21, 42, 168), (12, 25, 50, max(wash, 134))
    v = np.digitize(lum - dim, (0.20, 0.34, 0.50, 0.70, 0.92))
    v = np.where(m & ~sh(m, 1) & (keep > 1), np.minimum(5, v + 1), v)
    c = FILM[v].copy()
    k = (c[..., 3] / 255 * fade)[..., None]                       # 膜盖在暗蓝上面
    o = k + wash / 255 * (1 - k)
    c = np.dstack([(c[..., :3] * k + np.array(WASH[:3]) * (wash / 255) * (1 - k)) / o, o * 255]).round().astype(np.uint8)
    im[m] = c[m]
    if glow:
        bl, bv = m & (blue > 0.42 + dim), np.digitize(blue, (0.70, 0.96))
        im[bl] = BLUE[np.clip(bv + (v > 4), 0, 2)][bl]
        for i, t in ((0, 50), (1, 95), (2, 140)):
            em[bl & (bv == i)] = (*BLUE[i][:3], t)
        for q in range(3):
            im[m & (cy == q)], em[m & (cy == q)] = CY[q], (*CY[q][:3], (110, 190, 255)[q])
    return im, em


def layers():
    """五层，每层 (本体, 发光)"""
    X, Y = xx + (pn(911, 24, P, P, 1) - 0.5) * 6, yy + (pn(912, 24, P, P, 1) - 0.5) * 5       # 推弯：洞不是正椭圆
    F = np.stack([np.hypot(tor(X - a), tor(Y - b) / SQ / e) - q for a, b, q, e in holes()])
    F.sort(0)
    D, ridge = F[0], F[1] - F[0]                                # 离最近的洞沿多远（> 0 是膜）；是不是正在两个洞的正中间
    soft = pn(913, 20, P, P, 1.3) * 0.6 + pn(914, 9, P, P, 1.2) * 0.4 - 0.5
    near, far, blue, dots = np.zeros((P, P)), np.zeros((P, P)), np.zeros((P, P)), []
    cy, cy2 = np.full((P, P), -1), np.full((P, P), -1)
    spot = pn(915, 6, P, P, 1.5)
    for k, (a, b, s, t, _o) in enumerate(MOT):
        hd = np.hypot(tor(X - a), tor(Y - b) / SQ) - 9.5 * s      # 离中间那个洞的沿多远
        th = (np.degrees(np.arctan2(tor(Y - b) / SQ, tor(X - a))) - t) % 360
        r = random.Random(40 + k)
        lobe = 1 + 0.22 * np.sin(np.radians(3 * th) + r.uniform(0, 6)) + 0.16 * np.sin(np.radians(5 * th) + r.uniform(0, 6))
        near = np.maximum(near, np.clip(1 - hd / (22 * s * lobe), 0, 1))
        far = np.maximum(far, np.clip(1 - hd / (50 * s * lobe), 0, 1) * (0.62 + 0.38 * np.sin(np.radians(2 * th) + r.uniform(0, 6))))
        # 蓝光：贴着洞的下沿和右沿抹开，中间断几处
        bump = lambda c, w: np.clip(1 - np.abs((th - c + 180) % 360 - 180) / w, 0, 1) ** 0.6
        g = np.max([bump(70, 62), 0.85 * bump(-8, 34), 0.8 * bump(143, 22), 0.7 * bump(-62, 20)], 0)
        blue = np.maximum(blue, g * np.clip(1.12 - np.abs(hd - 1.5) / (6.5 * s), 0, 1))
        # 青白的亮沿：洞的左沿一段
        arc = (hd > -0.3) & (hd < 1.6) & (((th > 152) & (th < 226)) | ((th > 116) & (th < 134)))
        hot = (th > 168) & (th < 200) | (th > 120) & (th < 128)
        cy[arc] = np.where((hd < 0.8) & hot, 2, np.where(hd < 0.9, 1, 0))[arc]
        arc = (hd > -0.8) & (hd < 2.0) & (th > 150) & (th < 230)       # 缩小一半的那层用：画宽一点，隔格取样才不断
        cy2[arc] = np.where(hot, 1, 0)[arc]
        dots += [(int(a + dx * s) % P, int(b + dy * s) % P) for dx, dy in ((22, 1), (-17, 10), (6, -14))]
    blue = blue + (spot - 0.5) * 0.9
    # 褶光：膜正中间一条柔的亮，从亮心顺着膜往外走，越远越淡越细
    fold = blur(np.clip(1 - ridge / (1.6 + 4.5 * far), 0, 1) * (D > 0), 0.9) * step(0.05, 0.8, far + 0.5 * soft)
    lum = 0.10 + 0.26 * step(0, 0.9, near) + 0.12 * step(1, 6, D) + 0.72 * fold + 0.5 * soft
    near = np.maximum(near, 0.8 * far) + 0.5 * soft
    keep = np.digitize(near, (0.06, 0.2))
    out = [paint(D, lum, blue, near, cy, c, d, g, WASH[3]) for c, d, g in ((0.0, 0.0, True), (0.25, 0.07, True), (0.5, 0.15, False))]
    for im, em in out[:2]:
        for x, y in dots:
            im[y, x], em[y, x] = CY[1], (*CY[1][:3], 180)
    half = lambda a: np.tile(a[::2, ::2], (2, 2))                  # 缩小一半：在算明暗之前取样，出来仍是干净的像素
    out.append(paint(half(D) / 2, half(lum), half(blue), half(near) + 0.08, half(cy2), 0.0, 0.0, True, 134))
    im = np.zeros((P, P, 4), np.uint8)
    im[:] = (54, 68, 94, 175)
    im[(blur(D > -1.5, 0.9) > 0.5) & (keep > 0)] = (74, 90, 118, 205)      # 圈边：有膜搭上来的地方亮，洞口上只剩淡淡一线
    im[(blur(D > 0, 0.9) > 0.5) & (keep > 1)] = (100, 116, 146, 220)
    out.append((im, None))
    return out


def wave(seed, k, n=P):
    """岸线离格边多远（16 像素一格时 4–11）：几个整周期的正弦叠起来，首尾接得上，只有缓坡没有小齿"""
    r = random.Random(seed)
    ph = [r.uniform(0, math.tau) for _ in range(3)]
    return [k * (7.4 + 2.2 * math.sin(math.tau * (2 * i / n) + ph[0]) + 1.3 * math.sin(math.tau * (3 * i / n) + ph[1]) + 0.5 * math.sin(math.tau * (7 * i / n) + ph[2])) for i in range(n)]


def edges(L, C):
    """长带的岸边：离岸越近，膜越暗（和溟痕的几圈一个规矩），最外一格是那道边"""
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
    can, add = np.zeros((240, 400, 4), np.uint8), np.zeros((240, 400, 3))
    for cx, cy, rx, sd in ((75, 75, 56, 1), (150, 110, 44, 2), (235, 60, 32, 3), (290, 150, 24, 4), (330, 60, 14, 5), (345, 72, 12, 6), (358, 84, 13, 7), (220, 190, 18, 8), (90, 195, 34, 9)):
        am = min(2.0, rx * 0.04)
        glow = S['mire2_web_emit'].astype(float)
        for li, g in ((4, 0), (2, 1.6), (1, 4), (0, 8)) if rx >= 22 else ((3, 0),):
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
                            if li < 2:
                                add[Y, xs] = glow[li * P + Y % P, xs % P, :3] * glow[li * P + Y % P, xs % P, 3:] / 255 * 0.5
    bed.alpha_composite(Image.fromarray(can))
    bed = Image.fromarray(np.clip(np.asarray(bed.convert("RGB")) + add, 0, 255).astype(np.uint8))
    bed.resize((1200, 720), 0).save(path)


if __name__ == "__main__":
    S = build()
    for n, a in S.items():
        save(Image.fromarray(a, "RGBA"), os.path.join(OUT, "mire", n + ".png"))
    if len(sys.argv) > 1:
        preview(sys.argv[1], S)
