#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""令转平面（docs/370 v2 水墨版）帧条：原作令特效贴图（ling.ab，用户 11-18 批准原作贴图像素化后进包，memory spine-direct-ok）
像素化成硬边分层的水墨件，键前缀 ln_ → game/art/fx/pxp/pxp_ln_<键>.png + game/data/pxp_ling.json。

  blot_v0..v3   浓墨墨团（原作 blood_11 墨溅）：长出 3 拍 → 停 → 边缘先干、墨点一粒粒脱落（实色分层，不做半透明）
  blot_s0..s1   小墨点（同上，缩小）
  stroke_v0/v1  横向飞白笔触（原作 char_ling_10 / char_ling_07）：从左往右写出 → 停 → 飞白处先断
  swoosh_v0/v1  弯钩笔势（原作 S2 起手两道勾笔，程序按笔毛走笔）：同上，带一格青边
  wash          青色水洗（原作 ling_x_06）：三档青实色，写出 → 停 → 碎开
  ring          金色笔圈（原作 S3 起手金色笔势圈）：绕一圈写出 → 金褪成墨 → 碎开
颜色：浓墨 #0b0e14 / 中墨 #1c242e / 淡墨 #34414d，青边 #6bdcf2 / 亮青 #c8f4ff，金 #ffcf6a / 暗金 #c0782a。
原作贴图在主仓库 build/ark_ref/ling/tex/（tools/ref_fx/arkab.py 导出；原图不进 git，烤出来的像素帧条进包）。
用法：python tools/pxplane_ling_art.py [--preview 预览.png]
"""
import argparse, json, math, os, random
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MAIN = os.path.dirname(os.path.dirname(os.path.dirname(ROOT))) if ".claude" in ROOT else ROOT
SRC = os.path.join(MAIN, "build", "ark_ref", "ling", "tex")
OUT = os.path.join(ROOT, "game", "art", "fx", "pxp")
META = os.path.join(ROOT, "game", "data", "pxp_ling.json")

K0, K1, K2 = (11, 14, 20), (28, 36, 46), (52, 65, 77)
T, TH = (107, 220, 242), (200, 244, 255)
TD, TM = (30, 74, 88), (42, 127, 153)
G, GD = (255, 207, 106), (192, 120, 42)
N = 6


def lum(name):
    im = Image.open(os.path.join(SRC, name + ".png")).convert("RGBA")
    a = np.asarray(im, dtype=np.float32) / 255.0
    v = a[..., :3].mean(axis=2) * a[..., 3]
    return v


def crop(v, thr=0.08):
    ys, xs = np.where(v > thr)
    return v[ys.min():ys.max() + 1, xs.min():xs.max() + 1]


def fit(v, w, h):
    im = Image.fromarray((np.clip(v, 0, 1) * 255).astype(np.uint8), "L").resize((w, h), Image.BOX)
    return np.asarray(im, dtype=np.float32) / 255.0


def noise(w, h, seed):
    r = np.random.RandomState(seed)
    n = r.rand(h, w)
    # 两次 3×3 平均：成块脱落，不是满屏单点噪
    for _ in range(2):
        p = np.pad(n, 1, mode="edge")
        n = sum(p[dy:dy + h, dx:dx + w] for dy in range(3) for dx in range(3)) / 9.0
    n = (n - n.min()) / max(1e-6, n.max() - n.min())
    return n


def tiers(v, cols, thr):
    """v ∈ [0,1] → RGBA：v > thr[i] 用 cols[i]（从浓到淡），都不到就透明"""
    h, w = v.shape
    out = np.zeros((h, w, 4), np.uint8)
    for c, t in reversed(list(zip(cols, thr))):
        m = v > t
        out[m, :3] = c
        out[m, 3] = 255
    return out


def rim(img, col, every=1, seed=0):
    """左上露边的实心像素改成青边（一格），every > 1 时隔几格才改（不连成细线）"""
    a = img[..., 3] > 0
    h, w = a.shape
    up = np.zeros_like(a)
    up[1:, :] = a[:-1, :]
    lf = np.zeros_like(a)
    lf[:, 1:] = a[:, :-1]
    edge = a & (~up | ~lf)
    r = np.random.RandomState(seed)
    pick = edge & (r.rand(h, w) < 1.0 / every)
    img[pick, :3] = col
    return pick


def reveal_x(img, k):
    out = img.copy()
    w = img.shape[1]
    out[:, int(math.ceil(w * k)):, 3] = 0
    return out


def erode(img, nz, k, lighten=True):
    out = img.copy()
    m = nz < k
    out[m, 3] = 0
    if lighten:   # 干掉的墨颜色退一档（浓 → 中 → 淡），青边也退成淡墨（不留一圈青框）
        a = out[..., 3] > 0
        for c0, c1 in [(K1, K2), (K0, K1), (T, K2), (TH, K2)]:
            mm = a & np.all(out[..., :3] == c0, axis=2)
            out[mm, :3] = c1
    return out


def strip(frames):
    h = max(f.shape[0] for f in frames)
    w = max(f.shape[1] for f in frames)
    out = np.zeros((h, w * len(frames), 4), np.uint8)
    for i, f in enumerate(frames):
        oy, ox = (h - f.shape[0]) // 2, (w - f.shape[1]) // 2
        out[oy:oy + f.shape[0], i * w + ox:i * w + ox + f.shape[1]] = f
    return out, w, h


def emit_of(frames, cols=(TH, G)):
    em = []
    for f in frames:
        lst = []
        for c in cols:
            ys, xs = np.where(np.all(f[..., :3] == c, axis=2) & (f[..., 3] > 0))
            for y, x in list(zip(ys, xs))[:6]:
                lst.append([int(x), int(y), "%02x%02x%02x" % c])
        em.append(lst)
    return em


# ---------------------------------------------------------------- 件

def blot(v, w, h, seed):
    base = fit(v, w, h)
    nz = noise(w, h, seed)
    full = tiers(base, [K0, K1, K2], [0.5, 0.26, 0.12])
    rim(full, T, every=3, seed=seed)
    fr = []
    for k in [0.5, 0.8, 1.0, 1.0]:
        sw, sh = max(2, int(w * k)), max(2, int(h * k))
        sm = tiers(fit(v, sw, sh), [K0, K1, K2], [0.5, 0.26, 0.12])
        if k < 1.0:
            rim(sm, TH if k < 0.6 else T, every=3, seed=seed)
        fr.append(sm)
    fr[3] = full.copy()
    fr += [erode(full, nz, 0.35), erode(full, nz, 0.7)]
    return fr


def stroke(v, w, h, seed):
    base = fit(v, w, h)
    nz = noise(w, h, seed)
    full = tiers(base, [K0, K1, K2], [0.42, 0.2, 0.08])
    top = rim(full, T, every=4, seed=seed)
    fr = [reveal_x(full, 0.4), reveal_x(full, 0.8), full.copy(), full.copy(), erode(full, nz, 0.3), erode(full, nz, 0.65)]
    fr[0][..., :3][np.all(fr[0][..., :3] == T, axis=2)] = TH
    return fr


def swoosh(w, h, seed, hook=1.0):
    """弯钩笔势：笔毛 7 根沿二次曲线走笔，越往后越细、随机断（飞白）"""
    r = random.Random(seed)
    img = np.zeros((h, w, 4), np.uint8)
    p0, p1, p2 = (1, h * 0.75), (w * 0.55, h * (0.75 - 0.9 * hook)), (w - 2, h * 0.35)
    hairs = [r.uniform(-1, 1) for _ in range(7)]
    drop = [r.uniform(0.55, 1.0) for _ in range(7)]
    steps = w * 3
    order = np.zeros((h, w), np.float32)
    for s in range(steps):
        t = s / (steps - 1)
        x = (1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * p1[0] + t * t * p2[0]
        y = (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * p1[1] + t * t * p2[1]
        width = 2.6 * (1.0 - 0.75 * t) + 0.4
        for j, hj in enumerate(hairs):
            if t > drop[j] and (s + j) % 3:
                continue
            yy, xx = int(round(y + hj * width)), int(round(x))
            if 0 <= yy < h and 0 <= xx < w:
                img[yy, xx, :3] = K0 if abs(hj) < 0.6 else K1
                img[yy, xx, 3] = 255
                order[yy, xx] = t
    rim(img, T, every=2, seed=seed)
    nz = noise(w, h, seed)
    fr = []
    for k in [0.35, 0.7, 1.0, 1.0]:
        f = img.copy()
        f[order > k, 3] = 0
        fr.append(f)
    fr[0][..., :3][np.all(fr[0][..., :3] == T, axis=2)] = TH
    fr += [erode(img, nz, 0.35), erode(img, nz, 0.7)]
    return fr


def wash(v, w, h, seed):
    base = fit(v, w, h)
    nz = noise(w, h, seed)
    streak = np.repeat(noise(w // 6 + 1, h, seed + 5), 6, axis=1)[:, :w]   # 横向刷痕：一段段起伏，墨色不平涂
    base = base * (0.55 + 0.6 * streak)
    full = tiers(base, [TM, TD], [0.5, 0.25])
    hi = base > 0.85
    full[hi, :3] = T
    full[hi, 3] = 255
    fr = [reveal_x(full, 0.45), reveal_x(full, 0.85), full.copy(), full.copy(), erode(full, nz, 0.35, False), erode(full, nz, 0.7, False)]
    return fr


def ring(w, h, seed):
    """金色笔圈：椭圆（地面透视 0.5）绕 300°，头粗尾细带飞白；后两拍金退成墨、碎开"""
    r = random.Random(seed)
    img = np.zeros((h, w, 4), np.uint8)
    order = np.zeros((h, w), np.float32)
    cx, cy, R = w / 2, h / 2, w / 2 - 2
    a0 = -2.2
    steps = 360
    hairs = [r.uniform(-1, 1) for _ in range(6)]
    for s in range(steps):
        t = s / (steps - 1)
        a = a0 + t * math.radians(300)
        wd = 2.4 * (1 - 0.7 * t) + 0.3
        for j, hj in enumerate(hairs):
            if t > 0.6 and (s + j * 7) % 5 == 0:
                continue
            rr = R + hj * wd
            x, y = int(round(cx + math.cos(a) * rr)), int(round(cy + math.sin(a) * rr * 0.5))
            if 0 <= y < h and 0 <= x < w:
                img[y, x, :3] = G if abs(hj) < 0.5 else GD
                img[y, x, 3] = 255
                order[y, x] = t
    nz = noise(w, h, seed)
    fr = []
    for k in [0.35, 0.7, 1.0]:
        f = img.copy()
        f[order > k, 3] = 0
        fr.append(f)
    ink = img.copy()
    a = ink[..., 3] > 0
    ink[a & np.all(ink[..., :3] == G, axis=2), :3] = K0
    ink[a & np.all(ink[..., :3] == GD, axis=2), :3] = K1
    rim(ink, T, every=3, seed=seed)
    fr += [ink, erode(ink, nz, 0.35), erode(ink, nz, 0.7)]
    return fr


def build():
    rnd = {}
    sp = crop(lum("blood_11"), 0.1)
    h0, w0 = sp.shape
    variants = [sp, np.rot90(sp, 1), np.fliplr(sp), np.rot90(np.flipud(sp), 1)]
    for i, v in enumerate(variants):
        rnd["blot_v%d" % i] = blot(v, 26, 20, 11 + i)
    rnd["blot_s0"] = blot(variants[0], 13, 10, 31)
    rnd["blot_s1"] = blot(variants[2], 13, 10, 32)
    st = crop(lum("char_ling_10"), 0.12)
    rnd["stroke_v0"] = stroke(st, 56, 8, 41)
    st2 = crop(lum("char_ling_07"), 0.12)
    rnd["stroke_v1"] = stroke(np.fliplr(st2), 46, 7, 42)
    rnd["swoosh_v0"] = swoosh(36, 16, 51, 1.0)
    rnd["swoosh_v1"] = swoosh(30, 16, 52, 0.7)
    rnd["wash"] = wash(crop(lum("ling_x_06")[:128, :], 0.1), 46, 12, 61)
    rnd["ring"] = ring(56, 30, 71)
    return rnd


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--preview", default="")
    a = ap.parse_args()
    meta = {"_doc": "docs/370 令转平面 v2 水墨版帧条：tools/pxplane_ling_art.py 生成（原作 ling.ab 贴图像素化），键加前缀 ln_ 对应 art/fx/pxp/pxp_ln_<键>.png；n 帧数、fps、w / h 单帧尺寸（美术像素）、ox / oy 原点、loop、emit 每帧热芯 [x, y, 颜色]"}
    prev = []
    for k, frames in build().items():
        if k != "ring":   # v3（docs/370 §8）：其余件改运行时毛笔（render/ling_brush.gd），只烤金色笔圈
            continue
        img, w, h = strip(frames)
        Image.fromarray(img, "RGBA").save(os.path.join(OUT, "pxp_ln_%s.png" % k))
        meta[k] = {"n": len(frames), "fps": 15, "w": w, "h": h, "ox": w // 2, "oy": h // 2, "loop": False, "emit": emit_of(frames)}
        prev.append(img)
        print(k, "%d×%d × %d" % (w, h, len(frames)))
    json.dump(meta, open(META, "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))
    if a.preview:
        W = max(p.shape[1] for p in prev)
        H = sum(p.shape[0] + 2 for p in prev)
        cv = np.zeros((H, W, 4), np.uint8)
        cv[..., :3] = (36, 48, 58)
        cv[..., 3] = 255
        y = 0
        for p in prev:
            m = p[..., 3] > 0
            cv[y:y + p.shape[0], :p.shape[1]][m] = p[m]
            y += p.shape[0] + 2
        Image.fromarray(cv, "RGBA").resize((W * 6, H * 6), Image.NEAREST).save(a.preview)


if __name__ == "__main__":
    main()
