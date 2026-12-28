"""标题页背景烘焙（12-28 用户选定：水月蓝眼泪、萨米冰原断环，docs/460）
源：art/incoming/title_bg_1228/{tears,ice}.webp（谷歌云 gemini-3-pro-image 出的厚涂底图，构图照原作两张主视觉）
出：game/art/ui/title_deep/tears_{base,mask,zone}.png（428×240，3 像素格）
    game/themes/sami/ui/title/ice_{base,mask}.png（640×360，2 像素格）
像素化：每格取离中位最近的六成像素求均值（边缘不糊）→ 一套固定色板 → 清孤点；再手修读不清的地方。各通道的意思写在两个着色器开头
（shaders/title_deep.gdshader、themes/sami/ui/title_ice.gdshader）。
用法：python tools/title_bg_bake.py [--preview 目录]
"""
import heapq, os, sys
import numpy as np
import scipy.ndimage as ndi
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "art", "incoming", "title_bg_1228")
DEEP = os.path.join(ROOT, "game", "art", "ui", "title_deep")
SAMI = os.path.join(ROOT, "game", "themes", "sami", "ui", "title")
AMBER = [(255, 222, 150), (242, 164, 80), (186, 102, 56), (112, 68, 62)]


def lab(a):
    a = a / 255.0
    a = np.where(a > 0.04045, ((a + 0.055) / 1.055) ** 2.4, a / 12.92)
    l = np.cbrt(a @ np.array([[.4122214708, .5363325363, .0514459929], [.2119034982, .6806995451, .1073969566], [.0883024619, .2817188376, .6299787005]]).T)
    return l @ np.array([[.2104542553, .7936177850, -.0040720468], [1.9779984951, -2.4285922050, .4505937099], [.0259040371, .7827717662, -.8086757660]]).T


def pixelize(im, w, h, colors, keep=(), k=5):
    s = max(w / im.width, h / im.height)
    b = im.resize((round(im.width * s * k), round(im.height * s * k)), Image.LANCZOS)
    x, y = (b.width - w * k) // 2, (b.height - h * k) // 2
    a = np.asarray(b.crop((x, y, x + w * k, y + h * k))).astype(float)
    c = a.reshape(h, k, w, k, 3).transpose(0, 2, 1, 3, 4).reshape(h, w, k * k, 3)
    med = np.median(c, axis=2, keepdims=True)
    o = np.argsort(np.abs(c - med).sum(-1), axis=2)[:, :, :int(k * k * 0.6)]
    m = np.take_along_axis(c, o[..., None], axis=2).mean(2)
    m = np.clip(m + (m - ndi.gaussian_filter(m, (1.2, 1.2, 0))) * 0.5, 0, 255)
    q = Image.fromarray(m.astype(np.uint8)).quantize(colors=colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    pal = np.array(q.getpalette()[:colors * 3]).reshape(-1, 3).astype(float)
    if len(keep):
        pal = np.vstack([pal, np.array(keep, float)])
    M, P = lab(m), lab(pal)
    idx = ((M[:, :, None] - P[None, None]) ** 2).sum(-1).argmin(-1)
    L = M[..., 0]
    for _ in range(2):   # 清孤点：四邻都不同色的格换成邻里的多数色；比周围亮出一截的（高光、灯）留着
        st = np.stack([np.roll(idx, 1, 0), np.roll(idx, -1, 0), np.roll(idx, 1, 1), np.roll(idx, -1, 1)], -1)
        alone = (st != idx[..., None]).all(-1)
        best = idx.copy()
        for j in range(4):
            best = np.where(alone & ((st == st[..., j:j + 1]).sum(-1) >= 2), st[..., j], best)
        idx = np.where(alone & (L - ndi.uniform_filter(L, 3) < 0.10), best, idx)
    return pal[idx].astype(np.uint8), pal


def warm(a):
    r, g, b = [a[..., i].astype(int) for i in range(3)]
    return r > b + 24


def lum(a):
    return a.astype(float) @ np.array([0.299, 0.587, 0.114])


def poly(w, h, pts):
    im = Image.new("L", (w, h), 0)
    ImageDraw.Draw(im).polygon([tuple(p) for p in pts], fill=255)
    return np.asarray(im) > 0


def nearest_cool(a, mask):
    """把 mask 里的格换成附近不在 mask 里的颜色（最近的那格）"""
    i = ndi.distance_transform_edt(mask, return_distances=False, return_indices=True)
    return a[i[0], i[1]]


def paint(a, x, y, rows, pal):
    for j, r in enumerate(rows):
        for i, ch in enumerate(r):
            if ch != ".":
                a[y + j, x + i] = pal[ch]


LAMP = {"a": AMBER[0], "b": AMBER[1], "c": AMBER[2], "d": AMBER[3]}


def cells(im, w, h, k=5):
    """每个美术像素对应的 k×k 个原图像素"""
    s = max(w / im.width, h / im.height)
    b = im.resize((round(im.width * s * k), round(im.height * s * k)), Image.LANCZOS)
    x, y = (b.width - w * k) // 2, (b.height - h * k) // 2
    a = np.asarray(b.crop((x, y, x + w * k, y + h * k))).astype(float)
    return a.reshape(h, k, w, k, 3).transpose(0, 2, 1, 3, 4).reshape(h, w, k * k, 3)


def glow_of(c):
    """荧光有多强 0–1：蓝绿比红多出多少，加上发白的浪尖"""
    r, g, b = c[..., 0], c[..., 1], c[..., 2]
    q = np.clip((0.55 * b + 0.45 * g - 1.2 * r - 16) / 135.0, 0, 1)
    hot = np.clip((c @ np.array([.299, .587, .114]) - 92) / 110.0, 0, 1) * (b > r + 6)
    return np.maximum(q, hot)


def shore_distance(cost, H, W):
    """离外海多远：沿水走便宜、翻石头贵；浪的亮头按这个距离推进"""
    D = np.full((H, W), 1e9)
    h = []
    for x in range(250, W):
        D[126, x] = 0
        heapq.heappush(h, (0.0, 126, x))
    step = [(dy, dx, 1.414 if dy and dx else 1) for dy in (-1, 0, 1) for dx in (-1, 0, 1) if dy or dx]
    while h:
        d, y, x = heapq.heappop(h)
        if d > D[y, x]:
            continue
        for dy, dx, l in step:
            v, u = y + dy, x + dx
            if 112 <= v < H and 0 <= u < W and d + l * cost[v, u] < D[v, u]:
                D[v, u] = d + l * cost[v, u]
                heapq.heappush(h, (D[v, u], v, u))
    D[D > 1e8] = 0
    return D


def tears():
    W, H = 428, 240
    c = cells(Image.open(os.path.join(SRC, "tears.webp")).convert("RGB"), W, H)
    yy, xx = np.mgrid[0:H, 0:W]
    med = np.median(c, axis=2, keepdims=True)
    o = np.argsort(np.abs(c - med).sum(-1), axis=2)[:, :, :15]
    m = np.take_along_axis(c, o[..., None], axis=2).mean(2)
    m = np.clip(m + (m - ndi.gaussian_filter(m, (1.2, 1.2, 0))) * 0.5, 0, 255)
    g = glow_of(m)
    g[yy < 112] = 0
    g[g < 0.05] = 0
    amber = m[..., 0] > m[..., 2] + 20
    g[amber] = 0
    # 没亮的底：荧光只加了绿和蓝，红通道就是石头和海本来的明暗
    r = m[..., 0]
    lit = g > 0.12
    r = np.where(lit, np.minimum(r, 26 + (r - 26).clip(0) * 0.12), r)
    r = np.where(lit, ndi.gaussian_filter(r, 0.7), r)
    k = np.clip(g / 0.12, 0, 1)[..., None]
    k[yy < 112] = 0
    base = m * (1 - k) + np.stack([r * 0.95, r * 0.95 + 2, r * 1.26 + 11], -1) * k
    q = Image.fromarray(base.clip(0, 255).astype(np.uint8)).quantize(colors=30, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    pal = np.vstack([np.array(q.getpalette()[:90]).reshape(-1, 3).astype(float), np.array(AMBER, float)])
    M, P = lab(base), lab(pal)
    idx = ((M[:, :, None] - P[None, None]) ** 2).sum(-1).argmin(-1)
    for _ in range(2):   # 清孤点
        st = np.stack([np.roll(idx, 1, 0), np.roll(idx, -1, 0), np.roll(idx, 1, 1), np.roll(idx, -1, 1)], -1)
        alone = (st != idx[..., None]).all(-1) & ~amber
        best = idx.copy()
        for j in range(4):
            best = np.where(alone & ((st == st[..., j:j + 1]).sum(-1) >= 2), st[..., j], best)
        idx = np.where(alone, best, idx)
    a = pal[idx].astype(np.uint8)
    # 灯头：洇到塔外的暖色去掉，灯室重画
    w = warm(a)
    w[yy > 70] = False
    a = nearest_cool(a, ndi.binary_dilation(w, iterations=1) & (yy < 70))
    paint(a, 362, 48, ["ddddd", "cbabd", "cabac", "cbabd"], LAMP)
    # 荧光点：原图里单独的小亮点（一格里最亮的几个像素比中位亮出一大截），像素化会抹掉，另存成会闪的点
    gh = glow_of(c)
    pop = np.sort(gh, axis=2)[:, :, -4:].mean(2) - np.median(gh, axis=2)
    sp = (pop > 0.30) & (ndi.maximum_filter(g, 5) < 0.42) & (yy > 125) & ~amber & (pop == ndi.maximum_filter(pop, 3))
    tw = np.zeros((H, W), np.uint8)
    tw[sp] = np.random.default_rng(1228).integers(24, 256, int(sp.sum()))
    water = (a[..., 2].astype(int) - a[..., 0] > 14) & (yy > 112)
    D = shore_distance(np.where(g > 0.07, 1.0, np.where(water, 1.2, 5.0)), H, W)
    mask = np.stack([g * 255, np.clip(D, 0, 510) / 2, tw], -1).astype(np.uint8)
    # 天：云慢慢飘。每格能挪多少 = 离天的边界多远，边上为 0，所以不会撕开
    third = lambda pts: [(x / 3, y / 3) for x, y in pts]
    sky = poly(W, H, third([(350, 0), (372, 100), (366, 186), (392, 186), (420, 172), (448, 205), (468, 318), (850, 318), (960, 292), (1030, 288), (1074, 250),
                            (1080, 130), (1116, 130), (1120, 218), (1168, 222), (1174, 250), (1230, 236), (1284, 224), (1284, 0)]))
    d = ndi.distance_transform_edt(np.pad(sky, ((40, 0), (0, 40)), mode="edge"))[40:, :W]
    # 外海：浪线从远处往岸边一道道推
    sea = poly(W, H, third([(700, 340), (1284, 340), (1284, 470), (1205, 462), (1130, 490), (1040, 500), (950, 505), (840, 488), (800, 442), (770, 440), (745, 440), (715, 395)]))
    sea = ndi.binary_erosion(sea, iterations=1)
    halo = np.clip(ndi.gaussian_filter(g * (g > 0.3), (3.2, 3.2)) * 3.2, 0, 1)
    zone = np.stack([np.clip(d * 0.5, 0, 14) / 14 * 255, sea * 255, halo * 255], -1).astype(np.uint8)
    return {"base": a, "mask": mask, "zone": zone}


CREAM = [(243, 234, 218), (214, 203, 190), (190, 183, 178)]


def ice_mask(a, trunk, branch, rocks, grass, plain_y):
    H, W = a.shape[:2]
    yy, xx = np.mgrid[0:H, 0:W]
    L = lum(a)
    m = np.zeros((H, W, 3), np.uint8)
    # 冷杉枝：和树干连成一片的暗部（带上雪边），离树干越远摆得越大
    # 只认枝条本身的黑，雪边靠闭运算带进来；天上的暗云亮一截，圈不进来
    x0, x1, zone = branch
    zone = poly(W, H, zone)
    lb, n = ndi.label((L < 34) & zone, structure=np.ones((3, 3)))
    s = ndi.sum(np.ones(lb.shape), lb, range(1, n + 1))
    tree = np.isin(lb, 1 + np.nonzero(s > 60)[0])
    tree = ndi.binary_closing(np.pad(tree, 9), iterations=7)[9:-9, 9:-9] & zone
    near = ndi.binary_dilation(tree, iterations=2) & zone
    m[..., 0] = (np.clip((xx - x0) / float(x1 - x0), 0, 1) ** 1.2 * 255 * near).astype(np.uint8)
    # 枯草：只取细亮条（比周围亮、又细）和贴着它的一圈，草梢摆得最大；石头不跟着动
    thin = L - ndi.grey_opening(L, size=(3, 3)) > 16
    for pts, y0, y1 in grass:
        r = poly(W, H, pts)
        k = np.clip((y0 - yy) / float(y0 - y1), 0, 1) ** 1.3 * 255
        m[..., 0] = np.maximum(m[..., 0], (k * (ndi.binary_dilation(thin & r, iterations=1) & r)).astype(np.uint8))
    # 贴地吹的雪：冰原一带，树和近处岩石上不画
    off = poly(W, H, trunk) | near | poly(W, H, rocks)
    k = np.clip((yy - plain_y) / 30.0, 0, 1)
    m[..., 1] = (k * 255 * ~off * (yy > plain_y)).astype(np.uint8)
    return m


def ice():
    a, _ = pixelize(Image.open(os.path.join(SRC, "ice.webp")).convert("RGB"), 640, 360, 34, CREAM)
    m = ice_mask(a, [(0, 0), (92, 0), (76, 180), (66, 270), (92, 318), (0, 330)], (88, 222, [(88, 0), (150, 0), (196, 40), (222, 130), (216, 214), (150, 214), (88, 200)]),
                 [(330, 360), (380, 312), (384, 280), (430, 260), (640, 224), (640, 360)],
                 [([(318, 268), (396, 268), (396, 342), (330, 342)], 338, 276), ([(486, 234), (612, 234), (612, 326), (520, 326)], 322, 240)], 192)
    # 云能挪多少：离天的边界多远（边上为 0，不会撕开），太阳和日晕那一圈不挪
    H, W = 360, 640
    yy, xx = np.mgrid[0:H, 0:W]
    sky = poly(W, H, [(168, 0), (202, 50), (210, 100), (226, 132), (214, 170), (222, 178), (330, 184), (366, 170), (420, 150), (434, 100), (452, 60), (456, 34),
                      (476, 8), (496, 16), (500, 44), (476, 60), (472, 112), (486, 100), (512, 100), (520, 140), (534, 164), (552, 186), (640, 186), (640, 0)])
    d = ndi.distance_transform_edt(np.pad(sky, ((40, 0), (0, 40)), mode="edge"))[40:, :W]
    m[..., 2] = (np.clip(d * 0.5, 0, 16) / 16 * np.clip((np.hypot(xx - 460.0, yy - 118.0) - 104) / 80.0, 0, 1) * 255).astype(np.uint8)
    return {"base": a, "mask": m}


def main():
    prev = sys.argv[sys.argv.index("--preview") + 1] if "--preview" in sys.argv else None
    for name, fn, out in (("tears", tears, DEEP), ("ice", ice, SAMI)):
        for k, x in fn().items():
            Image.fromarray(x).save(os.path.join(out, "%s_%s.png" % (name, k)), optimize=True)
            if prev:
                os.makedirs(prev, exist_ok=True)
                Image.fromarray(x).resize((1280, 720), Image.NEAREST).save(os.path.join(prev, "%s_%s.png" % (name, k)))
            print(name, k, x.shape, len(np.unique(x.reshape(-1, 3), axis=0)), "色")


if __name__ == "__main__":
    main()
