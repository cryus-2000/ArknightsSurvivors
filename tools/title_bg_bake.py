"""标题页新背景烘焙（12-28 用户「主页面的背景可以升级一下」，docs/460）
源：art/incoming/title_bg_1228/{city,tide,ice,ice_day}.webp（谷歌云 gemini-3-pro-image 出的厚涂底图，构图照原作两张主视觉）
出：game/art/ui/title_deep/plate_{city,tide}.png + mask_*.png（428×240，3 像素格）、jelly_0c.png
    game/themes/sami/ui/title/plate_{ice,ice_day}.png + mask_*.png（640×360，2 像素格）
像素化：每格取离中位最近的六成像素求均值（边缘不糊）→ 一套固定色板 → 清孤点；再手修读不清的地方。
遮罩：R = 会摆的（水草 / 枝叶 / 草，值 = 幅度），G = 会流的（浪光 / 贴地雪），B = 灯火
用法：python tools/title_bg_bake.py [--preview 目录]
"""
import os, sys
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


def city():
    W, H = 428, 240
    a, pal = pixelize(Image.open(os.path.join(SRC, "city.webp")).convert("RGB"), W, H, 26, AMBER)
    a = a.copy()
    # 塔脚那团明火和溅出来的暖点去掉（水里不该有明火），只留塔顶灯室
    w = warm(a)
    w[:120] = False
    a = nearest_cool(a, ndi.binary_dilation(w, iterations=1) & (np.arange(H)[:, None] > 120))
    yy, xx = np.mgrid[0:H, 0:W]
    ring = np.hypot(xx - 278.0, (yy - 167) * 0.95) < 11.5   # 火苗周围那圈晕：换成塔身上面一段的石纹
    a[ring] = a[np.clip(yy - 26, 0, H - 1), np.clip(xx + 7, 0, W - 1)][ring]
    # 灯室：窗里的亮紫换成暖灯，由里往外三档
    yy, xx = np.mgrid[0:H, 0:W]
    room = poly(W, H, [(303, 44), (319, 47), (317, 60), (301, 56)]) & ((lum(a) > 78) | warm(a))
    d = np.hypot(xx - 310.5, (yy - 51) * 1.1)
    for lim, c in ((99, AMBER[2]), (5.2, AMBER[1]), (2.6, AMBER[0])):
        a[room & (d < lim)] = c
    m = np.zeros((H, W, 3), np.uint8)
    dark = lum(a) < 13
    # 水草：近景剪影，越往上摆幅越大（右下的珊瑚是硬的，不摆）
    for pts, y0, y1, k in (([(66, 128), (118, 128), (108, 232), (60, 232)], 230, 132, 255),
                           ([(158, 160), (210, 160), (212, 240), (158, 240)], 240, 166, 255)):
        r = poly(W, H, pts)
        g = np.clip((y0 - yy) / float(y0 - y1), 0, 1) ** 1.3 * k
        near = ndi.binary_dilation(dark & r, iterations=2) & r
        m[..., 0] = np.maximum(m[..., 0], (g * near).astype(np.uint8))
    m[..., 1] = ((lum(a) < 13) & (yy > 112)) * 255   # 近景剪影：盖在水母前面
    m[..., 2] = (room & warm(a)) * 255
    return a, m


def tide():
    W, H = 428, 240
    a, pal = pixelize(Image.open(os.path.join(SRC, "tide.webp")).convert("RGB"), W, H, 26, AMBER)
    a = a.copy()
    rng = np.random.default_rng(1228)
    # 半截石像、铁链、水里那根锈铁读不出是什么：换成同一行别处的海面（海面本来就是一道道横纹）
    junk = poly(W, H, [(303, 113), (331, 113), (331, 146), (303, 146)]) | poly(W, H, [(278, 134), (304, 118), (304, 146), (278, 146)]) | poly(W, H, [(261, 126), (275, 126), (275, 147), (261, 147)])
    for y in range(110, 148):
        xs = np.nonzero(junk[y])[0]
        if len(xs) == 0:
            continue
        row = np.concatenate([a[y, 336:356], a[y, 336:356][::-1]] * 6)
        o = int(rng.integers(0, 20))
        x0, x1 = max(xs.min() - int(rng.integers(0, 9)), 0), xs.max() + int(rng.integers(0, 5))
        fill = row[o:o + x1 - x0]
        keep = np.array([junk[y, max(x - 6, 0):x + 7].any() for x in range(x0, x1)])   # 两段之间没有杂物的海面留着
        a[y, x0:x1][keep] = fill[keep]
    # 灯头：洇到塔外的橙色去掉，灯室重画
    w = warm(a)
    w[70:] = False
    a = nearest_cool(a, ndi.binary_dilation(w, iterations=1) & (np.arange(H)[:, None] < 70))
    paint(a, 362, 47, ["..k.k..", ".kkkkk.", ".kbabk.", ".kaaak.", ".kbabk.", "kkkkkkk", ".kkkkk."], dict(LAMP, k=(24, 22, 36)))
    # 暖色只留灯在海面上的倒影那一条
    yy, xx = np.mgrid[0:H, 0:W]
    w = warm(a) & (yy > 70) & ~((xx > 356) & (xx < 374) & (yy > 112) & (yy < 152))
    a = nearest_cool(a, w)
    m = np.zeros((H, W, 3), np.uint8)
    r, g, b = [a[..., i].astype(int) for i in range(3)]
    foam = (yy > 128) & (b > 120) & (g > 82) & (b > r + 26)
    m[..., 1] = foam * 255
    m[..., 2] = warm(a) * 255
    return a, m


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
    return a, ice_mask(a, [(0, 0), (132, 0), (122, 110), (108, 165), (118, 262), (92, 262), (82, 300), (78, 360), (0, 360)], (128, 350, [(128, 0), (204, 0), (226, 26), (268, 52), (268, 70), (226, 72), (262, 84), (282, 90), (352, 108), (352, 126), (336, 144), (272, 164), (238, 150), (196, 156), (166, 158), (128, 150)]),
                       [(292, 360), (322, 320), (356, 304), (360, 268), (420, 258), (505, 256), (532, 242), (598, 228), (640, 200), (640, 360)],
                       [([(466, 228), (640, 228), (640, 360), (476, 360)], 352, 236), ([(396, 292), (470, 292), (470, 354), (396, 354)], 350, 296)], 186)


def ice_day():
    a, _ = pixelize(Image.open(os.path.join(SRC, "ice_day.webp")).convert("RGB"), 640, 360, 34, CREAM)
    return a, ice_mask(a, [(0, 0), (92, 0), (76, 180), (66, 270), (92, 318), (0, 330)], (88, 222, [(88, 0), (150, 0), (196, 40), (222, 130), (216, 214), (150, 214), (88, 200)]),
                       [(330, 360), (380, 312), (384, 280), (430, 260), (640, 224), (640, 360)],
                       [([(318, 268), (396, 268), (396, 342), (330, 342)], 338, 276), ([(486, 234), (612, 234), (612, 326), (520, 326)], 322, 240)], 192)


def jelly():
    """主水母图层里混进了两片原背景礁石的亮边（跟着水母一起飘）：小块、离身体远、暗的去掉"""
    j = np.asarray(Image.open(os.path.join(DEEP, "jelly_0.png")).convert("RGBA")).copy()
    lb, n = ndi.label(j[..., 3] > 0, structure=np.ones((3, 3)))
    for i in range(1, n + 1):
        ys, xs = np.nonzero(lb == i)
        if len(xs) < 400 and xs.min() > 62 and ys.min() > 92:
            j[lb == i] = 0
    Image.fromarray(j).save(os.path.join(DEEP, "jelly_0c.png"), optimize=True)


def main():
    jelly()
    prev = sys.argv[sys.argv.index("--preview") + 1] if "--preview" in sys.argv else ""
    for name, fn, out in (("city", city, DEEP), ("tide", tide, DEEP), ("ice", ice, SAMI), ("ice_day", ice_day, SAMI)):
        a, m = fn()
        Image.fromarray(a).quantize(colors=64, dither=Image.Dither.NONE).convert("RGB").save(os.path.join(out, "plate_%s.png" % name), optimize=True)
        Image.fromarray(m).save(os.path.join(out, "mask_%s.png" % name), optimize=True)
        print(name, a.shape, len(np.unique(a.reshape(-1, 3), axis=0)), "色")
        if prev:
            k = 4 if a.shape[1] < 600 else 3
            Image.fromarray(a).resize((a.shape[1] * k, a.shape[0] * k), Image.NEAREST).save(os.path.join(prev, name + "_x.png"))
            Image.fromarray(m).resize((a.shape[1] * 2, a.shape[0] * 2), Image.NEAREST).save(os.path.join(prev, name + "_m.png"))


if __name__ == "__main__":
    main()
