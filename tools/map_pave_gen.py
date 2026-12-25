# -*- coding: utf-8 -*-
"""成片的石板地（docs/458，旋钮 render/sami_pave，缺省关；冻湖是 render/sami_lake）：程序生成石板图集，不用外部素材，固定种子、重跑结果一样。

游戏里 world/map.gd 的 _bake_pave 按低频噪声定哪一片有石板、哪里是边，一块块拼进地面区块（只在区块生成时画一次）。
这里每块石板一张小图：完整 / 开裂 / 边上残缺各几种，正面朝镜头那条边带 3 格厚度，下一排石板会把它盖住，只有最外一排露出来。

原作依据（PRTS 关卡地图，只看图、没用原图像素）：
  萨米「压雪石板」—— 第三、四层：灰石板压着一层雪，石缝里是苔，隔几块有一块刻着枝杈纹
      https://torappu.prts.wiki/assets/map_preview/ro3_n_3_1.png 、 ro3_n_4_8.png
地面是背景：明暗只在地砖上下各一两档里走，最亮不超过原来铺地贴图的亮面。

用法：py -3.12 tools/map_pave_gen.py [预览图路径]
"""
import math, os, random, sys
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "art", "world")

CW, CH = 32, 23          # 一块石板占的格子（美术像素）；高是宽的 0.72，和地面上的圈同一个扁度
SW, SH = 36, 31          # 小图尺寸：四周留 2 格，下边留 6 格（厚度 3 + 影子 3）
OX, OY = 2, 2            # 石板左上角在小图里的位置（和 map.gd 的 pave.org 一致）

# 色阶：0 石缝 / 裂缝最深处，1 厚度面，2 背光，3 本色，4 受光，5 棱上一线
# 萨米的地面上还要盖一层提白、云影和网点（约留四五成对比），所以图里的石头和冰要画得比想要的深
SM = [(48, 56, 68), (64, 73, 88), (82, 93, 109), (94, 105, 122), (107, 119, 137), (130, 142, 162)]
SM_SNOW = [(138, 150, 172), (148, 160, 182), (163, 174, 195)]       # 就用雪地地砖自己的三档，盖上去和周围是同一片雪
SM_MOSS = [(56, 66, 50), (72, 82, 56), (92, 101, 68)]


class Slab:
    """一块石板：lv = 每格的色阶（-1 = 空），col = 额外上色的格（苔、雪）"""

    def __init__(self, seed, light, big=False):
        self.r = random.Random(seed)
        self.cw, self.ch = (CW * 2, CH * 2) if big else (CW, CH)
        self.W, self.H = self.cw + SW - CW, self.ch + SH - CH
        self.light = light                     # 主光从哪边来：+1 右上，-1 左上（萨米）
        self.lv = np.full((self.H, self.W), -1, np.int8)
        self.sh = np.zeros((self.H, self.W), np.uint8)
        self.col = {}
        self.face()

    # ---- 石面 ----
    def noise(self, scale):
        n = 14
        g = [[self.r.random() for _ in range(n)] for _ in range(n)]
        out = np.zeros((self.ch, self.cw))
        for y in range(self.ch):
            for x in range(self.cw):
                fx, fy = x / scale, y / (scale * 0.72)
                ix, iy = int(fx) % (n - 1), int(fy) % (n - 1)
                tx, ty = fx - int(fx), fy - int(fy)
                tx, ty = tx * tx * (3 - 2 * tx), ty * ty * (3 - 2 * ty)
                a = g[iy][ix] * (1 - tx) + g[iy][ix + 1] * tx
                b = g[iy + 1][ix] * (1 - tx) + g[iy + 1][ix + 1] * tx
                out[y, x] = a * (1 - ty) + b * ty
        return out

    def face(self):
        """石面 31×22（右、下各让一格给石缝），四角削掉一两格；大块明暗分两三档，不撒单格碎点"""
        w, h = self.cw - 1, self.ch - 1
        cut = [self.r.choice((0, 0, 1, 1)) for _ in range(4)]
        n = self.noise(11.0)
        for y in range(h):
            for x in range(w):
                c = min((x + y, cut[0]), ((w - 1 - x) + y, cut[1]), (x + (h - 1 - y), cut[2]), ((w - 1 - x) + (h - 1 - y), cut[3]), key=lambda k: k[0] - k[1])
                if c[0] < c[1]:
                    continue
                self.lv[OY + y, OX + x] = 3 + (1 if n[y, x] > 0.66 else -1 if n[y, x] < 0.30 else 0)

    def solid(self, x, y):
        return 0 <= x < self.W and 0 <= y < self.H and self.lv[y, x] >= 0

    def cell(self, x, y, v):
        if self.solid(x, y):
            self.lv[y, x] = v

    def line(self, pts, v=0, lit=True, wide=False):
        """刻痕 / 裂缝：1 格宽的折线；lit = 背光那一侧（往下一格）补一格受光边，看着是陷下去的"""
        cells = []
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            n = max(1, int(round(max(abs(x1 - x0), abs(y1 - y0)))))
            for i in range(n + 1):
                cells.append((int(round(x0 + (x1 - x0) * i / n)), int(round(y0 + (y1 - y0) * i / n))))
        cs = set(cells)
        if wide:
            cs |= {(x + 1, y) for x, y in cells if self.r.random() < 0.55}
        for x, y in cs:
            if lit and (x, y + 1) not in cs and self.solid(x, y + 1) and self.lv[y + 1, x] < 5:
                self.lv[y + 1, x] = min(5, self.lv[y + 1, x] + 1)
        for x, y in cs:
            self.cell(x, y, v)
        return cells

    def crack(self, big, forks):
        """斜裂纹：从一条边劈到另一条边，走几段折线，再岔一两根"""
        r = self.r
        a = r.random() < 0.5
        x, y = (OX + r.uniform(2, 11), OY) if a else (OX + r.uniform(18, 28), OY)
        ex = OX + (r.uniform(17, 29) if a else r.uniform(2, 13))
        n = r.randint(3, 4)
        pts = [(x, y)]
        for i in range(1, n + 1):
            t = i / n
            pts.append((x + (ex - x) * t + r.uniform(-3, 3) * (i < n), y + (self.ch - 2) * t))
        self.line(pts, 0, wide=big)
        for _ in range(forks):
            px, py = pts[r.randint(1, n - 1)]
            s = r.choice((-1, 1))
            q = (px + s * r.uniform(5, 9), py + r.uniform(-4, 5))
            self.line([(px, py), q, (q[0] + s * r.uniform(2, 6), q[1] + r.uniform(1, 5))], 0 if big else 1)

    def bite(self, side, depth):
        """残缺：从一边咬掉一块，缺口是几段直边（石头断面），不是圆弧"""
        r = self.r
        n = 4
        ks = [depth * r.uniform(0.45, 1.25) for _ in range(n + 1)]
        for y in range(self.H):
            for x in range(self.W):
                if self.lv[y, x] < 0:
                    continue
                u, v = (x - OX) / (self.cw - 1), (y - OY) / (self.ch - 1)
                along, into = ((u, v), (u, 1 - v), (v, u), (v, 1 - u))[side]
                i = min(n - 1, int(along * n))
                f = along * n - i
                if into < ks[i] * (1 - f) + ks[i + 1] * f:
                    self.lv[y, x] = -1

    def branch(self):
        """萨米刻石：一根主干往两边分杈的浅刻纹（第四层那几块带枝杈纹的石板），刻在大石板上"""
        r = self.r
        cx = OX + self.cw // 2 - 1 + r.randint(-4, 4)
        bot, top = OY + self.ch - 6, OY + 6
        self.line([(cx, bot), (cx + 2, bot - 14), (cx - 1, bot - 24), (cx + 1, top)], 1)
        for t, sd, l in ((0.18, -1, 17), (0.30, 1, 19), (0.48, -1, 15), (0.60, 1, 13), (0.76, -1, 9), (0.86, 1, 7)):
            y = bot + (top - bot) * t
            q = (cx + sd * l * 0.55, y - 5 - r.randint(0, 2))
            self.line([(cx, y), q, (cx + sd * l, q[1] - 2 - r.randint(0, 3))], 1)
            if l > 12:
                self.line([q, (q[0] + sd * 1, q[1] - 6)], 1)

    # ---- 收尾 ----
    def finish(self):
        """棱：受光两边提一档、背光两边压一档；朝镜头那边加 3 格厚度和一道影子"""
        lv = self.lv.copy()
        L = self.light
        for y in range(self.H):
            for x in range(self.W):
                if self.lv[y, x] < 0:
                    continue
                if self.lv[y, x] >= 2:
                    if not self.solid(x, y - 1):
                        lv[y, x] = 5 if self.r.random() < 0.72 else 4
                    elif not self.solid(x + L, y):
                        lv[y, x] = max(lv[y, x], 4)
                    elif not self.solid(x - L, y) or not self.solid(x, y + 1):
                        lv[y, x] = 2
        thick = np.zeros_like(self.sh)
        for y in range(self.H):
            for x in range(self.W):
                if self.lv[y, x] < 0:
                    continue
                for d in range(1, 4):
                    if y + d < self.H and self.lv[y + d, x] < 0:
                        thick[y + d, x] = 1 if d < 3 else 2
        for y in range(self.H):
            for x in range(self.W):
                if thick[y, x] and lv[y, x] < 0:
                    lv[y, x] = 1 if thick[y, x] == 1 else 0
        for y in range(self.H):                    # 影子：往背光那边偏一格，两档
            for x in range(self.W):
                if lv[y, x] >= 0:
                    for dx, dy, a in ((-L, 1, 110), (-L * 2, 2, 60), (0, 1, 110), (0, 2, 60), (-L, 0, 90)):
                        if 0 <= x + dx < self.W and 0 <= y + dy < self.H and lv[y + dy, x + dx] < 0:
                            self.sh[y + dy, x + dx] = max(self.sh[y + dy, x + dx], a)
        self.lv = lv

    def moss(self, amt):
        """石缝里的苔：贴着石板边长，一丛丛"""
        n = self.noise(6.0)
        for y in range(self.H):
            for x in range(self.W):
                if self.lv[y, x] < 0 or not (OX <= x < OX + self.cw - 1 and OY <= y < OY + self.ch - 1):
                    continue
                e = min(x - OX, OX + self.cw - 2 - x, (y - OY) * 1.3, (OY + self.ch - 2 - y) * 1.3)
                k = n[y - OY, x - OX] * 7.0 * amt - e
                if k > 0.6:
                    self.col[(x, y)] = SM_MOSS[2 if k > 3.2 else 1 if k > 1.5 else 0]

    def snow(self, amt, top=True):
        """压在石面上的雪：一两摊，边缘亮一线、下沿带一格冷影"""
        n = self.noise(12.0) * 0.72 + self.noise(5.0) * 0.28
        on = np.zeros((self.H, self.W), bool)
        for y in range(self.ch - 1):
            for x in range(self.cw - 1):
                if self.lv[OY + y, OX + x] >= 0:
                    on[OY + y, OX + x] = n[y, x] + (0.10 if top and y < 7 else 0.0) > 1.0 - amt
        for y in range(self.H):
            for x in range(self.W):
                if on[y, x]:
                    up = y > 0 and on[y - 1, x]
                    dn = y + 1 < self.H and on[y + 1, x]
                    self.col[(x, y)] = SM_SNOW[2 if not up else 0 if not dn else 1]
                elif y > 0 and on[y - 1, x] and self.lv[y, x] >= 2:
                    self.lv[y, x] = 2

    def image(self, pal):
        im = np.zeros((self.H, self.W, 4), np.uint8)
        dk = pal[0]
        for y in range(self.H):
            for x in range(self.W):
                if self.lv[y, x] >= 0:
                    im[y, x] = (*pal[self.lv[y, x]], 255)
                elif self.sh[y, x]:
                    im[y, x] = (*(int(c * 0.5) for c in dk), int(self.sh[y, x]))
                if (x, y) in self.col:
                    im[y, x] = (*self.col[(x, y)], 255)
        return im


KINDS = (7, 5, 6)          # 完整 / 开裂 / 残缺各几张（和地图 json 的 pave.kinds 一致）
BITE = ((0, 0.34), (1, 0.42), (2, 0.36), (3, 0.40), (1, 0.58), (0, 0.55))


def sink(s, i):
    """有几块沉下去一点：整面暗一档，看着高低不平"""
    if i in (2, 5):
        s.lv[s.lv >= 3] -= 1


def sm(kind, i):
    s = Slab(700 + kind * 40 + i, -1, kind == 3)
    if kind == 0:
        sink(s, i)
    if kind == 1:
        s.crack(False, i % 2)
    if kind == 2:
        s.bite(*BITE[i])
    if kind == 3:
        if i < 2:
            s.branch()
        if i > 0:
            s.crack(False, 1)
    s.finish()
    s.moss((0.35, 0.6, 0.5, 0.45)[kind])
    s.snow((0.24, 0.20, 0.24, 0.16)[kind] + 0.06 * (i % 3))
    return s.image(SM)


BIG = 3                    # 大石板（2×2 格）几张，排在每行最后


def sheet(rows):
    n = sum(KINDS)
    bw, bh = SW + CW, SH + CH
    out = np.zeros((bh * len(rows), SW * n + bw * BIG, 4), np.uint8)
    for r, fn in enumerate(rows):
        c = 0
        for i in range(BIG):
            out[r * bh:(r + 1) * bh, SW * n + i * bw:SW * n + (i + 1) * bw] = fn(3, i)
        for k, m in enumerate(KINDS):
            for i in range(m):
                out[r * bh:r * bh + SH, c * SW:(c + 1) * SW] = fn(k, i)
                c += 1
    return Image.fromarray(out, "RGBA")


COVW, COVH = 768, 512      # 盖在石板上的一层雪，四边能接上；美术像素，3×2 个地面区块，比一屏（640×360）大，同屏看不到重复


def _pnoise(seed, cell, sx=1.0):
    """能平铺的值噪声：cell 是格子大小；sx > 1 = 横着拉长"""
    r = np.random.RandomState(seed)
    ny, nx = COVH // cell, max(1, int(COVW / (cell * sx)))
    g = r.rand(ny, nx)
    yy, xx = np.mgrid[0:COVH, 0:COVW].astype(np.float64)
    fx, fy = xx * nx / COVW, yy * ny / COVH
    ix, iy = fx.astype(int), fy.astype(int)
    tx, ty = fx - ix, fy - iy
    tx, ty = tx * tx * (3 - 2 * tx), ty * ty * (3 - 2 * ty)
    q = lambda a, b: g[a % ny, b % nx]
    return (q(iy, ix) * (1 - tx) + q(iy, ix + 1) * tx) * (1 - ty) + (q(iy + 1, ix) * (1 - tx) + q(iy + 1, ix + 1) * tx) * ty


def _solid(on):
    """去掉单格的毛刺和小洞"""
    k = sum(np.roll(on, (dy, dx), (0, 1)).astype(int) for dy in (-1, 0, 1) for dx in (-1, 0, 1))
    return k >= 5


def cover(tiles, seed, th, sx, lit, dark, light, thin):
    """雪漫过石板：面上就是地砖自己的像素；游戏里只盖在有石板的地方（按石板层的遮罩），空地上不出边线。
    外面一圈薄的（半透明，露出石板），里面厚的：受光那侧一格亮，另一侧往外两格影子落在石板上"""
    tl = np.asarray(Image.open(os.path.join(OUT, tiles + ".png")).convert("RGB"))
    n = sum(_pnoise(seed + i, c, sx) * w for i, (c, w) in enumerate(((128, 0.30), (64, 0.34), (32, 0.18), (16, 0.12), (8, 0.06))))
    on = _solid(n > np.quantile(n, 1.0 - th))
    veil = _solid(n > np.quantile(n, 1.0 - th - thin)) & ~on
    r = np.random.RandomState(seed + 9)
    im = np.zeros((COVH, COVW, 4), np.uint8)
    for y in range(0, COVH, 16):
        for x in range(0, COVW, 16):
            v = r.randint(4)
            im[y:y + 16, x:x + 16, :3] = tl[:16, v * 16:v * 16 + 16]
    im[..., 3] = np.where(on, 255, np.where(veil, 120, 0))
    up = on & ~np.roll(on, 1, 0)                       # 上沿
    side = on & ~np.roll(on, light, 1)                 # 受光那边的侧沿（light = -1 主光在右，+1 在左）
    im[(up | side)] = (*lit, 255)
    for dy, dx, a in ((2, 0, 90), (1, light, 130), (1, 0, 160)):
        im[np.roll(on, (dy, dx), (0, 1)) & ~on] = (*dark, a)
    im[im[..., 3] == 0] = 0
    return Image.fromarray(im, "RGBA")


def save(im, p):
    """颜色不多：存成带透明的调色板 PNG，小一半"""
    a = np.asarray(im)
    u, inv = np.unique(a.reshape(-1, 4), axis=0, return_inverse=True)
    if len(u) <= 256:
        q = Image.fromarray(inv.reshape(a.shape[:2]).astype(np.uint8), "P")
        q.putpalette(u[:, :3].astype(np.uint8).tobytes())
        q.save(p, optimize=True, transparency=bytes(u[:, 3].tolist()))
    else:
        im.save(p, optimize=True)
    print(os.path.relpath(p, OUT), im.size, len(u), "colors", os.path.getsize(p), "bytes")


LAKE = 288                 # 冻湖一张的边长（美术像素）；湖面约 270×190，占一屏的四成宽
ICE = [(32, 60, 80), (42, 72, 94), (56, 88, 110), (78, 110, 132)]     # 湖心深 → 岸边浅
ICE_CR, ICE_CR2 = (118, 148, 168), (22, 46, 64)                          # 裂纹亮线 / 它背光的一侧


def lake(i):
    """一片冻湖：两三个椭圆并起来再用噪声咬出湖湾（岸线不是圆的），湖心深、岸边浅；几条长裂纹从一岸走到另一岸、各走各的不交在一点；
    风把雪吹成横条铺在冰上，靠岸厚、湖心少"""
    rr = np.random.RandomState(900 + i)
    r = random.Random(900 + i)
    L = LAKE
    yy, xx = np.mgrid[0:L, 0:L].astype(np.float64)
    nz = _pnoise(910 + i, 32)[:L, :L] * 0.6 + _pnoise(920 + i, 16)[:L, :L] * 0.28 + _pnoise(930 + i, 8)[:L, :L] * 0.12
    f = np.full((L, L), -9.0)
    lobes = ([(0.40, 0.46, 0.33, 0.20), (0.64, 0.56, 0.29, 0.20)], [(0.36, 0.56, 0.28, 0.19), (0.60, 0.44, 0.34, 0.17), (0.72, 0.60, 0.20, 0.13)],
             [(0.50, 0.42, 0.40, 0.14), (0.42, 0.59, 0.27, 0.18)])[i]
    for cx, cy, a, b in lobes:
        f = np.maximum(f, 1.0 - np.sqrt(((xx / L - cx) / a) ** 2 + ((yy / L - cy) / b) ** 2))
    f = f + (nz - 0.5) * 0.62
    on = _solid(_solid(f > 0.02))
    m = np.zeros((L, L), bool)                          # 只留从中间连得到的那一片
    m[int(lobes[0][1] * L) - 6:int(lobes[0][1] * L) + 6, int(lobes[0][0] * L) - 6:int(lobes[0][0] * L) + 6] = True
    m &= on
    while True:
        g = (m | np.roll(m, 1, 0) | np.roll(m, -1, 0) | np.roll(m, 1, 1) | np.roll(m, -1, 1)) & on
        if (g == m).all():
            break
        m = g
    on = m
    dist = np.zeros((L, L))                             # 离岸几格
    e = on.copy()
    for _ in range(60):
        dist += e
        e = e & np.roll(e, 1, 0) & np.roll(e, -1, 0) & np.roll(e, 1, 1) & np.roll(e, -1, 1)
    dep = 0.5 + np.clip(dist / 80.0, 0, 0.5)
    v = dist + (nz - 0.5) * 60.0
    lv = np.where(v > 38, 0, np.where(v > 17, 1, np.where(v > 6, 2, 3)))
    band = np.sin((xx * 0.55 + yy) / 13.0 + 5.0 * _pnoise(970 + i, 64)[:L, :L]) + (_pnoise(980 + i, 16)[:L, :L] - 0.5) * 1.6
    lv = np.clip(lv + (_solid(band > 1.02)), 0, 3)      # 斜着的几道冰面反光：亮一档，断断续续
    im = np.zeros((L, L, 4), np.uint8)
    im[..., :3] = np.array(ICE, np.uint8)[lv]
    # 裂纹
    cr = np.zeros((L, L), bool)
    def walk(x, y, ang, n, fork):
        for _ in range(n):
            ang += r.uniform(-0.55, 0.55)
            for _ in range(r.randint(7, 17)):
                x += math.cos(ang); y += math.sin(ang) * 0.72
                if not (1 <= x < L - 1 and 1 <= y < L - 1) or not on[int(y), int(x)]:
                    return
                cr[int(y), int(x)] = True
            if fork and r.random() < 0.34:
                walk(x, y, ang + r.choice((-1, 1)) * r.uniform(0.7, 1.2), 2, False)
    ys, xs = np.nonzero(on)
    for c in range(4):
        x = xs.min() + (xs.max() - xs.min()) * (0.16 + 0.22 * c) + r.uniform(-8, 8)
        col = np.nonzero(on[:, int(x)])[0]
        up = c % 2 == 0
        walk(x, (col.min() + 2) if up else (col.max() - 2), (1 if up else -1) * r.uniform(0.7, 1.5) + (0 if up else 0.0), 12, True)
    im[np.roll(cr, 1, 0) & on, :3] = ICE_CR2
    im[cr, :3] = ICE_CR
    # 冰上的积雪：横条，靠岸多
    sn = _pnoise(940 + i, 32, 3.0)[:L, :L] * 0.55 + _pnoise(950 + i, 16, 3.0)[:L, :L] * 0.30 + _pnoise(960 + i, 8, 2.0)[:L, :L] * 0.15
    sw = _solid(sn > 0.42 + (dep - 0.5) * 0.52) & on
    on = on & ~sw                                       # 被雪盖住的地方就是雪地本身（透明），岸线照剩下的冰面重算
    seen = np.zeros((L, L), bool)
    for y0, x0 in zip(*np.nonzero(on)):                 # 去掉零碎的小水洼
        if seen[y0, x0]:
            continue
        st, comp = [(y0, x0)], []
        seen[y0, x0] = True
        while st:
            y, x = st.pop()
            comp.append((y, x))
            for y2, x2 in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
                if 0 <= y2 < L and 0 <= x2 < L and on[y2, x2] and not seen[y2, x2]:
                    seen[y2, x2] = True
                    st.append((y2, x2))
        if len(comp) < 500:
            for y, x in comp:
                on[y, x] = False
    # 岸：主光左上，上岸和左岸的雪坎往冰上落影子，下岸和右岸的雪坎迎光
    ins = np.zeros((L, L), np.uint8)
    for d in (3, 2, 1):
        ins[on & (~np.roll(on, d, 0) | ~np.roll(on, d - 1, 1))] = d
    for d, k in ((3, 0.90), (2, 0.78), (1, 0.66)):
        q = ins == d
        im[q, :3] = (im[q, :3] * k).astype(np.uint8)
    im[..., 3] = np.where(on, 255, 0)
    im[~on, :3] = 0
    im[~on & (np.roll(on, 1, 0) | np.roll(on, 1, 1))] = (178, 188, 207, 255)
    return im


def lakes():
    return Image.fromarray(np.concatenate([lake(i) for i in range(3)], 1), "RGBA")


SHEETS = {"sami/sami_pave": [sm]}
COVERS = {"sami/sami_pave_snow": ("sami/sami_tiles", 57, 0.52, 1.8, (170, 181, 201), (52, 62, 78), 1, 0.07)}


def _noise(x, y, cell, salt):
    """和 map.gd _cl_noise 同一种写法（哈希不同，只作预览）"""
    fx, fy = x / cell, y / cell
    ix, iy = math.floor(fx), math.floor(fy)
    tx, ty = fx - ix, fy - iy
    tx, ty = tx * tx * (3 - 2 * tx), ty * ty * (3 - 2 * ty)
    h = lambda a, b: random.Random(a * 7919 + b * 104729 + salt * 31).random()
    a = h(ix, iy) * (1 - tx) + h(ix + 1, iy) * tx
    b = h(ix, iy + 1) * (1 - tx) + h(ix + 1, iy + 1) * tx
    return a * (1 - ty) + b * ty


def preview(path):
    """铺一屏（640×360 美术像素，和游戏一屏一样大），按地图的去饱和 / 提亮处理，放大 2 倍"""
    W0, H0 = 640, 360
    for tex, cov, tiles, sat, br, gr in (("sami/sami_pave", "sami/sami_pave_snow", "sami/sami_tiles", 0.55, 1.15, (0.83, 1.07, 1.14)),):
        sh = Image.open(os.path.join(OUT, tex + ".png")).convert("RGBA")
        tl = Image.open(os.path.join(OUT, tiles + ".png")).convert("RGBA")
        cv = Image.open(os.path.join(OUT, cov + ".png")).convert("RGBA")
        W = Image.new("RGBA", (W0 + 64, H0 + 64))
        r = random.Random(5)
        for y in range(0, H0 + 64, 16):
            for x in range(0, W0 + 64, 16):
                v = r.randrange(4)
                W.paste(tl.crop((v * 16, 0, v * 16 + 16, 16)), (x, y))
        lay = Image.new("RGBA", W.size)
        def at(gx, gy):
            x, y = gx * CW, gy * CH
            return _noise(x, y, 220.0, 21) * 0.75 + _noise(x, y, 60.0, 5) * 0.25 - 0.44
        def put(gx, gy, box):
            x0, y0, w, h = box
            lay.alpha_composite(sh.crop((x0, y0, x0 + w, y0 + h)), (gx * CW, gy * CH))
        n1 = sum(KINDS) * SW
        for gy in range(0, H0 // CH + 1):
            for gx in range(0, W0 // CW + 1):
                q = random.Random((gx // 2) * 7919 + (gy // 2) * 31 + 5)
                if q.random() < 0.16 and min(at(gx // 2 * 2 + i, gy // 2 * 2 + j) for i in (0, 1) for j in (0, 1)) > 0.06:
                    if gx % 2 == 0 and gy % 2 == 0:
                        put(gx, gy, (n1 + q.randrange(BIG) * (SW + CW), 0, SW + CW, SH + CH))
                    continue
                d = at(gx, gy)
                if d < 0:
                    continue
                q = random.Random(gx * 7919 + gy * 31)
                p = q.random()
                if d < 0.05:
                    if p < 0.35:
                        continue
                    k = 2
                elif d < 0.10:
                    k = 2 if p < 0.35 else 1 if p < 0.7 else 0
                else:
                    if p < 0.05:
                        continue
                    k = 1 if p < 0.33 else 0
                put(gx, gy, ((sum(KINDS[:k]) + q.randrange(KINDS[k])) * SW, 0, SW, SH))
        full = Image.new("RGBA", W.size)
        for y in range(0, W.height, COVH):
            for x in range(0, W.width, COVW):
                full.paste(cv, (x, y))
        fa = np.asarray(full).copy()
        fa[np.asarray(lay)[..., 3] == 0] = 0
        W.alpha_composite(lay)
        W.alpha_composite(Image.fromarray(fa, "RGBA"))
        d = np.asarray(W.convert("RGB")).astype(np.float32)[8:8 + H0, 24:24 + W0]
        lu = (d * (0.2126, 0.7152, 0.0722)).sum(2, keepdims=True)
        d = np.clip((lu + (d - lu) * sat) * br * np.array(gr), 0, 255).astype(np.uint8)
        Image.fromarray(d).resize((W0 * 2, H0 * 2), 0).save(path)


if __name__ == "__main__":
    for name, rows in SHEETS.items():
        save(sheet(rows), os.path.join(OUT, name + ".png"))
    for name, a in COVERS.items():
        save(cover(*a), os.path.join(OUT, name + ".png"))
    save(lakes(), os.path.join(OUT, "sami", "sami_lake.png"))
    if len(sys.argv) > 1:
        preview(sys.argv[1])
