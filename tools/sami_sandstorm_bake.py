# -*- coding: utf-8 -*-
"""萨米结局四「时光之沙」场外的沙尘暴贴图（docs/393 §13.6「沙暴边界」；画法在 themes/sami/mech/sandstorm.gd）。

素材来源：GCP Vertex Gemini（tools/imagegen/pixgen.py，只发文字提示词，没发任何参照图），五张原图在 build/imagegen/sandstorm_far/，不进 git。
1 格 = 2 世界像素，和沙地贴图 sand_arena.png 同一像素格。产物（game/art/world/sami/）：
  sandstorm_far.png    800 × 472，双向无缝，不透明，5 档色：满屏翻卷的沙团，右边被风撕成横丝
  sandstorm_crest.png  800 × 472，双向无缝，只留受光的沙头和飞丝（暗处是空的）：叠在上面走得更快，两层错开就在翻
  sandstorm_puff.png   960 × 288 = 12 帧 × 6 种，每格 80 × 48：圈边滚的沙团，冒头 → 鼓起翻卷 → 撕散；花纹从同一张图里取
  sandstorm_line.png   600 × 440，双向无缝：横扫的沙条（沙带 + 短划、断头、亮暗两色，略往下斜）
  sandstorm_grain.png  384 × 240，双向无缝：沙粒（1–3 格）
做法：五张都缩到美术像素、去掉大团明暗 → 在一张首尾相接的大图上一块块拼（image quilting：每块从五张里挑接得最顺的，沿差别最小的线裁开）
→ 亮处往下风拖横丝（顺手把裁缝盖住）→ 加一层大片的疏密 → 按分位切 5 档。
画幅要比整屏大：最终 Boss 战的视野约 1522 × 856 世界像素 = 761 × 428 格。12-28 第一版 480 × 270，三张一样高，一屏里上下一起重复，看得出来。

用法：py -3.12 tools/sami_sandstorm_bake.py [--src build/imagegen/sandstorm_far]
"""
import argparse, glob, os
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "art", "world", "sami")
W, H, NX, NY = 800, 472, 7, 7                         # 沙幕 / 沙头的画幅，拼几块
PQ = (480, 270, 4, 4, 39)                             # 沙团图集取花纹用的那张小的（种子 39：48 个里竖着的裁缝最少）
SC = 0.25                                             # 原图 → 美术像素
SEED = 17                                              # 沙幕的种子：24 个里接得顺、同一段素材又用得最少的一个
PREF = [0.30, 0.0, 0.12, 0.25, 0.10]                  # 五张的偏好（越小越爱用；第 2 张沙头和飞丝最像样）
FAR = np.array([[118, 87, 56], [144, 109, 72], [170, 132, 89], [195, 156, 108], [219, 183, 133]], np.uint8)          # 暗沟 → 沙头
PUFF = np.array([[120, 86, 54], [158, 120, 80], [194, 154, 107], [222, 188, 138], [244, 220, 172]], np.uint8)
PUFF_A = np.array([0.42, 0.62, 0.80, 0.92, 1.0])                                                                     # 越暗越透：身子透下去，亮边是实的
PW, PH, NF, NV = 80, 48, 12, 6


def noise(h, w, cy, cx, rng, wrap=False):
    """值噪声，格子 cy × cx；wrap = 双向无缝"""
    gy = max(1, round(h / cy)) if wrap else int(np.ceil(h / cy)) + 2
    gx = max(1, round(w / cx)) if wrap else int(np.ceil(w / cx)) + 2
    g = rng.random((gy, gx))
    y = np.arange(h) * (gy / h if wrap else 1 / cy)
    x = np.arange(w) * (gx / w if wrap else 1 / cx)
    yi, xi = y.astype(int), x.astype(int)
    fy, fx = (y - yi)[:, None], (x - xi)[None, :]
    fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
    y1, x1 = (yi + 1) % gy, (xi + 1) % gx
    yi, xi = yi % gy, xi % gx
    return (g[yi][:, xi] * (1 - fx) + g[yi][:, x1] * fx) * (1 - fy) + (g[y1][:, xi] * (1 - fx) + g[y1][:, x1] * fx) * fy


def tear(L, n, dec, rng):
    """亮处往下风（右）拖横丝：每行拖多长由横向噪声定，越拖越暗"""
    ln = noise(*L.shape, 1.0, 40.0, rng, True) ** 2.2 * n
    o = L.copy()
    for k in range(1, int(n) + 1):
        s = np.roll(L, k, 1) - dec * k
        o = np.where((np.roll(ln, k, 1) > k) & (s > o), s, o)
    return o


def load(p):
    """原图 → 明暗场（美术像素，均值 0、标准差 1），去掉大团明暗"""
    im = Image.open(p).convert("RGB")
    a = np.asarray(im.resize((round(im.width * SC), round(im.height * SC)), Image.BOX)).astype(float) / 255
    L = np.pad(a @ np.array([0.299, 0.587, 0.114]), 24, mode="reflect")
    fy = np.fft.fftfreq(L.shape[0]).reshape(-1, 1) * 80
    fx = np.fft.fftfreq(L.shape[1]).reshape(1, -1) * 110
    L = np.real(np.fft.ifft2(np.fft.fft2(L) * (1 - 0.75 * np.exp(-(fy ** 2 + fx ** 2) / 1.44))))[24:-24, 24:-24]
    return (L - L.mean()) / L.std()


def cut(e):
    """误差面 e 里从上到下一条误差最小的线：每行的断点"""
    h, w = e.shape
    c = e.copy()
    for y in range(1, h):
        l = np.pad(c[y - 1], 1, constant_values=1e9)
        c[y] += np.minimum(np.minimum(l[:-2], l[1:-1]), l[2:])
    p = np.zeros(h, int)
    p[-1] = int(np.argmin(c[-1]))
    for y in range(h - 2, -1, -1):
        q = max(0, p[y + 1] - 1)
        p[y] = q + int(np.argmin(c[y, q:p[y + 1] + 2]))
    return p


def quilt(pool, W, H, nx, ny, seed):
    """在首尾相接的 W × H 上拼 nx × ny 块；返回 (明暗场, 缝有多糙)"""
    pw, ph, ox, oy = 156, 102, 36, 34
    rng = np.random.default_rng(seed)
    O, F, used, rough = np.zeros((H, W)), np.zeros((H, W), bool), [], 0.0
    cx, cy = np.arange(pw)[None, :], np.arange(ph)[:, None]
    for j in range(ny):
        for i in range(nx):
            ix = np.ix_((round(j * H / ny - oy / 2) + np.arange(ph)) % H, (i * W // nx - ox // 2 + np.arange(pw)) % W)
            old, fl = O[ix], F[ix]
            best = (1e18, None)
            for _ in range(1600):
                k = int(rng.integers(len(pool)))
                y, x = int(rng.integers(0, pool[k].shape[0] - ph)), int(rng.integers(0, pool[k].shape[1] - pw))
                c = ((pool[k][y:y + ph, x:x + pw] - old) ** 2)[fl].mean() if fl.any() else 0.0
                c += PREF[k]
                half = pool[k].shape[1] // 2 if k == 1 else 10 ** 6     # 第 2 张自己左右各一半是同一段
                for kk, uy, ux in used:
                    if kk == k:
                        d = min(abs(ux - x), abs(abs(ux - x) - half))
                        c += 1.6 * max(0.0, 1 - abs(uy - y) / 70) * max(0.0, 1 - d / 100)
                if c < best[0]:
                    best = (c, (k, y, x))
            k, y, x = best[1]
            used.append(best[1])
            q = pool[k][y:y + ph, x:x + pw]
            e = np.where(fl, (q - old) ** 2, 0.0)
            m = np.ones((ph, pw), bool)
            for on, a, tr, end in ((fl[ph // 2, 2], e[:, :ox], False, False), (fl[ph // 2, -3], e[:, -ox:], False, True),
                                   (fl[2, pw // 2], e[:oy, :], True, False), (fl[-3, pw // 2], e[-oy:, :], True, True)):
                if not on:
                    continue
                p = cut(a.T if tr else a)
                rough += float(np.take_along_axis(a.T if tr else a, p[:, None], 1).sum())
                p = p + ((ph - oy if tr else pw - ox) if end else 0)
                g = cy if tr else cx
                lim = p[None, :] if tr else p[:, None]
                m &= (g < lim) if end else (g >= lim)
            O[ix] = np.where(m | ~fl, q, old)
            F[ix] = True
    return (O - O.mean()) / O.std(), rough


def field(pool, w, h, nx, ny, seed):
    return tear(quilt(pool, w, h, nx, ny, seed)[0], 26, 0.05, np.random.default_rng(11))


def swell(T):
    """大片的疏密：有的地方沙头连成一片，有的地方只剩暗沟，免得满屏一样匀"""
    r = np.random.default_rng(17)
    n = 0.65 * noise(*T.shape, 118.0, 200.0, r, True) + 0.35 * noise(*T.shape, 59.0, 100.0, r, True)
    return T + 0.25 * (n - n.mean()) / n.std()


def far(T):
    return Image.fromarray(FAR[np.digitize(T, np.quantile(T, [0.15, 0.40, 0.68, 0.90]))])


def crest(T):
    lv = np.digitize(T, np.quantile(T, [0.62, 0.78, 0.92]))
    o = np.zeros((*T.shape, 4), np.uint8)
    o[..., :3] = np.array([[0, 0, 0], [178, 140, 95], [208, 171, 121], [236, 205, 156]], np.uint8)[lv]
    o[..., 3] = np.array([0, 120, 175, 225], np.uint8)[lv]
    return Image.fromarray(o)


def puffs(T):
    H, W = T.shape
    yy, xx = np.mgrid[0:PH, 0:PW].astype(float)
    # 从沙幕里挑六处左上有一块受光隆起的地方
    G = np.exp(-(((xx - PW * 0.36) / 17) ** 2 + ((yy - PH * 0.42) / 11) ** 2))
    s = np.real(np.fft.ifft2(np.fft.fft2(T) * np.conj(np.fft.fft2(np.pad(G - G.mean(), ((0, H - PH), (0, W - PW)))))))
    pk = []
    while len(pk) < NV:
        y0, x0 = np.unravel_index(np.argmax(s), s.shape)
        pk.append((int(y0), int(x0)))
        dy = np.abs(np.arange(H) - y0)
        dx = np.abs(np.arange(W) - x0)
        s[(np.minimum(dy, H - dy)[:, None] < 26) & (np.minimum(dx, W - dx)[None, :] < 44)] = -1e9
    out = np.zeros((NV * PH, NF * PW, 4), np.uint8)
    for v in range(NV):
        r2 = np.random.default_rng(100 + v)
        n1, n2 = noise(PH, PW * 2, 1.0, 9.0, r2), noise(PH, PW * 2, 4.0, 13.0, r2)
        for f in range(NF):
            out[v * PH:(v + 1) * PH, f * PW:(f + 1) * PW] = _puff(T, pk[v], (f + 0.5) / NF, n1, n2, yy, xx)
    return Image.fromarray(out)


def _puff(T, at, u, n1, n2, yy, xx):
    H, W = T.shape
    up = min(1.0, u / 0.36)
    up = up * up * (3 - 2 * up)                      # 鼓起来
    dn = max(0.0, (u - 0.52) / 0.48) ** 1.3          # 撕散
    # 花纹在团里往下风翻：上半走得快、下半慢
    X = (at[1] + xx - (12 * u * (1.25 - yy / PH)).astype(int)).astype(int) % W
    Y = (at[0] + yy + np.round(3 * np.sin((xx / PW - 0.3) * 2.0 + u * 2.2) - 5 * u)).astype(int) % H
    C = T[Y, X]
    cx, cy = PW * (0.38 + 0.12 * u), PH * (0.60 - 0.06 * up)
    dx = (xx - cx) / (PW * (0.17 + 0.17 * up + 0.10 * dn))
    dy = (yy - cy) / (PH * (0.18 + 0.26 * up - 0.05 * dn))
    dy = np.where(dy > 0, dy * 1.2, dy)
    E = 1 - (dx * dx + dy * dy)
    k = int(16 * u)
    a, b = n1[:, PW - k:2 * PW - k], n2[:, PW - k:2 * PW - k]
    I = E > 0
    C = (C - C[I].mean()) / (C[I].std() + 1e-6)      # 团内自己的明暗
    m = E + 0.34 * np.tanh(C) + 0.70 * (a - 0.5) + 0.60 * (b - 0.5) > 0.62 - 0.40 * up + 1.75 * dn ** 1.15
    # 往右拖丝：越到后面越长
    ln = n1[:, :PW] ** 2.2 * (4 + 24 * dn + 6 * u)
    mm, lag = m.copy(), np.zeros((PH, PW))
    for q in range(1, 30):
        sh, ok = np.zeros_like(m), np.zeros_like(m)
        sh[:, q:] = m[:, :-q]
        ok[:, q:] = ln[:, :-q] > q
        add = sh & ok & ~mm
        mm |= add
        lag[add] = q
    m = mm
    L = 0.72 * C - 0.55 * np.clip(dx, -1.2, 1.2) - 0.75 * np.clip(dy, -1.2, 1.2) + 0.7 * (b - 0.5) - 0.05 * lag
    lv = np.digitize(L, [-0.95, -0.15, 0.62, 1.35])
    m &= ~((lv == 0) & (a < 0.42))                   # 暗处挖洞，往里透
    u1, l1 = np.zeros_like(m), np.zeros_like(m)      # 亮边只留在左上那道弧上
    u1[1:, :] = m[:-1, :]
    l1[:, 1:] = m[:, :-1]
    rim = m & (~u1 | ~l1) & (dx + dy * 1.2 < -0.55) & (b > 0.30)
    lv[rim] = np.maximum(lv[rim], 3 + (b[rim] > 0.52))
    al = PUFF_A[lv] * np.where(yy > cy + PH * (0.18 + 0.26 * up - 0.05 * dn) * 0.35, 0.8, 1.0)
    im = np.zeros((PH, PW, 4), np.uint8)
    im[..., :3] = PUFF[lv]
    im[..., 3] = np.round(al * 255)
    im[~m] = 0
    return im


def _dash(o, x, y, n, col, a, slope, rng):
    """一道沙条：中间实、两头断开；每走 8–14 格往下错一格"""
    h, w = o.shape[:2]
    yy, nxt = y, rng.integers(5, 12)
    for i in range(n):
        if i == nxt:
            yy += slope
            nxt += rng.integers(8, 15)
        e = min(i, n - 1 - i)
        if e < 5 and rng.random() < 0.55 - 0.08 * e:
            continue
        o[yy % h, (x + i) % w] = (*col, a)


def _ribbon(o, x, y, n, t, col, a, rng):
    """一道横扫的沙带：几排沙条叠起来，中间厚、两头撕开，越靠边越透"""
    h, w = o.shape[:2]
    sl = rng.uniform(0.075, 0.105)
    for j in range(-t, t + 1):
        k = 1 - abs(j) / (t + 1)
        m = int(n * (0.45 + 0.55 * k) * rng.uniform(0.8, 1.0))
        x0 = int((n - m) * rng.uniform(0.25, 0.75))
        for i in range(m):
            e = min(i, m - 1 - i) / max(1.0, 0.22 * m)
            if e < 1 and rng.random() > 0.25 + 0.75 * e:
                continue
            if rng.random() < 0.06:
                continue
            o[(y + j + int((x0 + i) * sl)) % h, (x + x0 + i) % w] = (*col, int(a * (0.45 + 0.55 * k)))


def _spread(n, w, h, kx, ky, rng):
    """在首尾相接的 w × h 上撒 n 个点，尽量离得远；kx / ky = 横、竖多远算「一样远」（条子是横的，左右要空得多）"""
    pts = []
    for _ in range(n):
        best = (-1.0, None)
        for _ in range(60):
            x, y = int(rng.integers(0, w)), int(rng.integers(0, h))
            d = 9.0
            for a, b in pts:
                ex, ey = abs(a - x), abs(b - y)
                d = min(d, (min(ex, w - ex) / kx) ** 2 + (min(ey, h - ey) / ky) ** 2)
            if d > best[0]:
                best = (d, (x, y))
        pts.append(best[1])
    return pts


def lines():
    """画幅也要大：小了一屏里同一条会出现两回；条子的斜度跟着它自己飞的方向（往右下约 5 度），不横平"""
    rng = np.random.default_rng(23)
    w, h = 600, 440
    o = np.zeros((h, w, 4), np.uint8)
    LT, MD, DK = (246, 222, 172), (222, 188, 134), (92, 66, 42)
    for i, (x, y) in enumerate(_spread(43, w, h, 150.0, 17.0, rng)):
        n, t = ((150, 2), (96, 1), (128, 2), (84, 1), (170, 3), (110, 1), (72, 2))[i % 7]
        dk = i % 7 in (1, 4)
        _ribbon(o, x, y, n, t, DK if dk else (LT if i % 3 == 0 else MD), 120 if dk else 150, rng)
    for i, (x, y) in enumerate(_spread(244, w, h, 40.0, 5.0, rng)):
        n = int(rng.choice([7, 11, 16, 24, 38, 54], p=[0.2, 0.22, 0.22, 0.18, 0.12, 0.06]))
        kind = i % 5
        col = DK if kind in (1, 3) else (LT if kind == 0 else MD)
        a = 150 if kind in (1, 3) else (235 if kind == 0 else 200)
        _dash(o, x, y, n, col, a, 1, rng)
        if n >= 24:   # 长条子底下再垫半截，中间厚两头薄
            _dash(o, x + n // 5, y + 1, n // 2, DK if col != DK else MD, 130, 1, rng)
    return Image.fromarray(o)


def grains():
    rng = np.random.default_rng(31)
    w, h = 384, 240
    o = np.zeros((h, w, 4), np.uint8)
    for i in range(216):
        x, y, n = int(rng.integers(0, w)), int(rng.integers(0, h)), int(rng.choice([1, 2, 3], p=[0.45, 0.37, 0.18]))
        dark = i % 3 == 2
        for k in range(n):
            o[y, (x + k) % w] = (*((96, 68, 44) if dark else (250, 230, 186)), 170 if dark else (240 if k == n - 1 else 170))
    return Image.fromarray(o)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", default=os.path.join(ROOT, "build", "imagegen", "sandstorm_far"))
    ap.add_argument("--out", default=OUT)
    a = ap.parse_args()
    pool = [load(p) for p in sorted(glob.glob(os.path.join(a.src, "raw_*.png")))]
    T = swell(field(pool, W, H, NX, NY, SEED))
    for nm, im in (("far", far(T)), ("crest", crest(T)), ("puff", puffs(field(pool, *PQ))), ("line", lines()), ("grain", grains())):
        p = os.path.join(a.out, "sandstorm_%s.png" % nm)
        im.save(p, optimize=True)
        print(p, im.size, os.path.getsize(p) // 1024, "KB")


if __name__ == "__main__":
    main()
