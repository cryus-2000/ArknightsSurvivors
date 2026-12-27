"""黄沙幻境的风沙掩体（docs/410 §2.3，原作「土石结构」）：拿雪原那块大石头的形（game/art/world/sami/prop_sami_icerock.png）改成风蚀砂岩——
一大一小两块并排、换沙色五档、加横向层理、脚下堆沙；和其他大景物同一套画法，不另起风格。
输出 prop_sami_windbreak.png（1 像素 = 游戏里 2 像素）和背风区的沙尾 fx_sami_lee.png（石头背风一侧被挡住的静沙，向右画，游戏里按风向转 90° 的倍数）。
沙尾的外形就是判定：半宽 48 → 收到六成、长 150、尾端收圆（mech_lines.gd lee_half）。"""
import os
import numpy as np
from PIL import Image

DIR = os.path.normpath(os.path.join(os.path.dirname(__file__), "..", "game", "art", "world", "sami"))
W, H = 78, 54
# 石头明暗 → 沙岩色（暗到亮）；最暗一档只留在背光的底边
RAMP = np.array([(66, 45, 42), (98, 67, 54), (134, 94, 70), (170, 124, 88), (201, 156, 112), (226, 188, 142), (243, 217, 176)], float)
SAND = np.array([(158, 119, 88), (190, 150, 112), (211, 175, 137), (232, 202, 161)], float)
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0


def smooth(rng, n, step):
    k = rng.random(n // step + 3)
    x = np.arange(n) / step
    i = x.astype(int)
    f = x - i
    f = f * f * (3 - 2 * f)
    return k[i] * (1 - f) + k[i + 1] * f


def stone(src, size, flip, seed):
    """→ (明暗 0–6 浮点, 有没有像素)：形和棱面照原图，层理另加"""
    im = src.transpose(Image.FLIP_LEFT_RIGHT) if flip else src
    im = im.resize(size, Image.LANCZOS if size != src.size else 0)
    a = np.asarray(im, float)
    lum = a[..., :3] @ np.array([0.30, 0.59, 0.11]) / 255.0
    m = a[..., 3] > 128
    v = np.interp(lum, [0.12, 0.24, 0.40, 0.55, 0.72, 0.92], [0.0, 1.0, 2.4, 3.4, 4.6, 6.0])
    if flip:                                             # 翻过来以后光还从左上来：左右补一道明暗
        v += np.linspace(1.3, -1.3, size[0])[None, :]
    rng = np.random.default_rng(seed)
    warp = (smooth(rng, size[0], 11) - 0.5) * 7.0 + np.linspace(0, 3.0, size[0])   # 层理斜着走，顺着石头起伏
    thick = smooth(rng, size[1] * 3, 5)
    for y in range(size[1]):
        for x in range(size[0]):
            s = y + warp[x]
            p = s % 7.0
            if p < 1.0:
                v[y, x] -= 1.25                          # 层缝
            elif p < 2.0:
                v[y, x] += 0.7                           # 缝下的亮沿
            v[y, x] += (thick[int(s) % len(thick)] - 0.5) * 0.9
    return v, m


def main():
    src = Image.open(os.path.join(DIR, "prop_sami_icerock.png")).convert("RGBA")
    out = np.zeros((H, W, 4), np.uint8)
    # 小的在右后方，大的在左前方
    for size, pos, flip, seed in (((36, 33), (40, 15), True, 7), ((52, 46), (3, 3), False, 3)):
        v, m = stone(src, size, flip, seed)
        for y in range(size[1]):
            for x in range(size[0]):
                if not m[y, x]:
                    continue
                X, Y = x + pos[0], y + pos[1]
                q = int(np.clip(np.floor(v[y, x] + BAYER[Y % 4, X % 4] * 0.6), 0, 6))
                out[Y, X] = (*RAMP[q], 255)
    for y in range(38, H):                               # 脚下的堆沙：迎风（左）高、背风（右）拖长，外圈抖动散开
        for x in range(W):
            dx = (x - 38.0) / 38.5
            crest = 47.0 - 2.6 * np.sin((x + 6) * 0.17) - 1.6 * (dx < -0.35)
            r = dx * dx + ((y - 46.0) / 7.5) ** 2
            if r >= 1.0 or y < crest:
                continue
            if r > 0.68 and BAYER[y % 4, x % 4] < (r - 0.68) / 0.32:
                continue
            v = 3.3 - 1.5 * max(0.0, dx) - 0.28 * max(0.0, y - crest - 1.0)
            q = int(np.clip(np.floor(v + BAYER[y % 4, x % 4] * 0.8), 0, 3))
            out[y, x] = (*SAND[q], 255)
    for y in range(40, H):                               # 右下的落影：半透明两档，抖动收边
        for x in range(30, W):
            r = ((x - 50.0) / 28.0) ** 2 + ((y - 48.5) / 5.2) ** 2
            if r < 1.0 and (out[y, x, 3] == 0 or y > 49) and BAYER[y % 4, x % 4] > (r - 0.55) / 0.45:
                if out[y, x, 3] == 0:
                    out[y, x] = (70, 48, 40, 96)
    im = Image.fromarray(out, "RGBA")
    p = os.path.join(DIR, "prop_sami_windbreak.png")
    im.save(p)
    print("saved", p, im.size, len(im.getcolors()))


LEE_L, LEE_W, CAP = 150.0, 48.0, 34.0


def lee_half(al):
    """离石头 al 处的背风半宽（世界像素），和 mech_lines.gd lee_half 一致"""
    if al < 0 or al >= LEE_L:
        return 0.0
    w = LEE_W * (1.0 - 0.4 * al / LEE_L)
    if al < 20.0:
        w *= np.sqrt(max(0.0, 1.0 - ((20.0 - al) / 20.0) ** 2))
    if al > LEE_L - CAP:
        w *= np.sqrt(max(0.0, 1.0 - ((al - LEE_L + CAP) / CAP) ** 2))
    return w


def lee():
    w, h = 76, 50
    out = np.zeros((h, w, 4), np.uint8)
    half = np.array([lee_half((x + 0.5) * 2) / 2 for x in range(w)])
    rng = np.random.default_rng(9)
    rip = (smooth(rng, w, 8) - 0.5) * 5.0
    for y in range(h):
        for x in range(w):
            d = abs(y + 0.5 - h / 2)
            e = half[x] - d
            if e <= 0:
                continue
            b = BAYER[y % 4, x % 4]
            fade = 1.0 - x / w                          # 越靠近石头越暗
            a = 0.10 + 0.34 * fade + 0.10 * min(1.0, e / 8.0)
            if (y + rip[x]) % 6.0 < 1.2:
                a -= 0.10                                # 几道细沙纹
            q = np.floor(a * 8 + b * 0.9) / 8            # 八档透明度，抖动过渡
            out[y, x] = (92, 60, 44, int(np.clip(q, 0, 0.5) * 255))
            edge = e <= 1.0 or (x < w - 1 and half[x + 1] <= d and x > w - 20)
            if edge and x > 8 and (x // 5) % 2 == 0:     # 金色短划：对玩家有利的地方
                out[y, x] = (255, 214, 112, 235)
    p = os.path.join(DIR, "fx_sami_lee.png")
    Image.fromarray(out, "RGBA").save(p)
    print("saved", p, (w, h))


if __name__ == "__main__":
    main()
    lee()
