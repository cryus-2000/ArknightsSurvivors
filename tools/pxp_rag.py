#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""把「一堆平涂圆片」的爆炸帧条改成边缘参差的火团和烟缕（docs/451 §1.3；12-23 点头后已经 --apply，游戏里不再读预览那份）。

读 game/art/fx/pxp/pxp_<键>.png 和 data/pxp_eyjafjalla.json 里的同名条目，27 张。
现有干员的图只许持平（docs/368），所以新旧两份不能都进提交：没点头之前只在本地出一份预览，点头以后直接顶替原图。
只挪像素：不加颜色、不加半透明档；张数、每秒张数、落点都不变，四边各加 PAD 格透明边（挪出去的火舌不被裁掉）。
  - 第一张（闪光）：原来是正圆，拉出长短、间隔都不齐的几个尖；试 24 组，取最不对称的一组
  - 火团：按随帧慢慢换形的噪声错位，圆边变成火舌；细火星线不动（弯了像毛刺）
  - 尾巴：暗红的部分从外往里按竖长的噪声咬掉，剩成块的烟缕；小于 MIN_BIT 格的碎点直接去掉
随机数按键名取种子，重跑结果不变。

用法（仓库根目录）：
  py -3.12 tools/pxp_rag.py            本地预览：出 pxp_<键>_rg.png 和 data/pxp_ey_rg.json（都在 .gitignore 里）；之后导入一次、重建贴图索引
  py -3.12 tools/pxp_rag.py --check    预览图和原图还对不对得上，不写文件
  py -3.12 tools/pxp_rag.py --clean    删掉预览
  py -3.12 tools/pxp_rag.py --apply    点头以后：顶替同名原图和条目（条目记 "rag": 1，再跑不会打散第二遍；重烤原图以后要再跑一次）
"""
import argparse, glob, hashlib, io, json, os, re, sys, zlib

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART = os.path.join(ROOT, "game", "art", "fx", "pxp")
META = os.path.join(ROOT, "game", "data", "pxp_eyjafjalla.json")
PREV = os.path.join(ROOT, "game", "data", "pxp_ey_rg.json")
PRE = "ey_"
PICK = re.compile(r"^(boom|s1boom|s3boom|ignite)_r(\d+)(_e\d)?_up$")   # 爆团 / 二重咏唱 / 火山 / 点燃，立起层
PAD = 3
MIN_BIT = 7
EMIT_LUMA = 0.93   # 和烘焙脚本同一条线：只有最白的芯进发光层
EMIT_MAX = 48


def noise(h, w, sx, sy, seed):
    """平滑噪声 −1…1，格距 sx × sy 像素"""
    r = np.random.default_rng(seed)
    g = r.random((int(h / sy) + 3, int(w / sx) + 3)) * 2 - 1
    y, x = np.arange(h) / sy, np.arange(w) / sx
    y0, x0 = y.astype(int), x.astype(int)
    fy, fx = (y - y0)[:, None], (x - x0)[None, :]
    fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
    a, b, c, d = g[y0][:, x0], g[y0][:, x0 + 1], g[y0 + 1][:, x0], g[y0 + 1][:, x0 + 1]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def flow(h, w, i, seed, sx, sy):
    """相邻两帧之间连贯的噪声：火在翻，不是在闪"""
    k = i * 0.45
    a = int(k)
    return noise(h, w, sx, sy, seed + a * 17) * (1 - k + a) + noise(h, w, sx, sy, seed + (a + 1) * 17) * (k - a)


def grow(m):
    o = m.copy()
    o[1:] |= m[:-1]; o[:-1] |= m[1:]
    p = o.copy()
    p[:, 1:] |= o[:, :-1]; p[:, :-1] |= o[:, 1:]
    return p


def thick(m):
    """3×3 能放得下的部分（火团）；其余是一两格粗的火星线"""
    return grow(~grow(~m)) & m


def bits(m):
    """八连通分块，返回每个像素所在块的大小"""
    h, w = m.shape
    lab = np.zeros((h, w), int)
    size = [0]
    for y, x in zip(*np.nonzero(m)):
        if lab[y, x]:
            continue
        n = len(size); size.append(0); st = [(y, x)]; lab[y, x] = n
        while st:
            cy, cx = st.pop(); size[n] += 1
            for ny in range(max(0, cy - 1), min(h, cy + 2)):
                for nx in range(max(0, cx - 1), min(w, cx + 2)):
                    if m[ny, nx] and not lab[ny, nx]:
                        lab[ny, nx] = n; st.append((ny, nx))
    return np.array(size)[lab]


def symmetry(a):
    """轮廓有多对称：绕重心翻过来、转 90 / 180 度以后和自己的重合度，取最大"""
    b = thick(a[..., 3] > 0)
    ys, xs = np.nonzero(b)
    cy, cx = ys.mean(), xs.mean()
    dy, dx = ys - cy, xs - cx
    best = 0.0
    for my, mx in ((dy, -dx), (-dy, dx), (-dy, -dx), (dx, dy), (-dx, -dy), (dx, -dy), (-dx, dy)):
        y, x = np.rint(cy + my).astype(int), np.rint(cx + mx).astype(int)
        ok = (y >= 0) & (y < b.shape[0]) & (x >= 0) & (x < b.shape[1])
        hit = b[y[ok], x[ok]].sum()
        best = max(best, hit / (2 * len(ys) - hit))
    return best


def flare(f, seed):
    """闪光帧：试 24 组尖，不碰图边、面积和原来差不多的里头取最不对称的"""
    a0 = thick(f[..., 3] > 0).sum()
    best = None
    for t in range(24):
        a = spikes(f, seed + t * 977)
        m = a[..., 3] > 0
        edge = m[0].any() or m[-1].any() or m[:, 0].any() or m[:, -1].any()
        p = symmetry(a) + (1.0 if edge else 0.0) + (0.0 if 0.84 < thick(m).sum() / a0 < 1.08 else 0.2)
        if best is None or p < best[0]:
            best = (p, a)
    return best[1]


def spikes(f, seed):
    """最大的那一团按方向伸缩，圆盘变成长短不齐的尖；别的火星原样留着"""
    h, w = f.shape[:2]
    body = thick(f[..., 3] > 0)
    sz = bits(body)
    body &= sz == sz.max()
    ys, xs = np.nonzero(body)
    cy, cx, r0 = ys.mean(), xs.mean(), np.sqrt(body.sum() / np.pi)
    g = np.random.default_rng(seed + 71)
    n = 6 + int(r0 > 15) + int(r0 > 21)
    gap = g.uniform(0.55, 1.45, n)
    th = np.cumsum(gap) / gap.sum() * 2 * np.pi + g.uniform(0, 2 * np.pi)
    ln = g.permutation(np.linspace(0.02, 0.62, n))
    wd = g.uniform(0.26, 0.44, n)
    yy, xx = np.mgrid[0:h, 0:w]
    dy, dx = yy - cy, xx - cx
    ang = np.arctan2(dy, dx)
    s = np.full((h, w), 0.84)
    for t, l, b in zip(th, ln, wd):
        d = np.abs((ang - t + np.pi) % (2 * np.pi) - np.pi)
        s = np.maximum(s, 0.84 + l * np.clip(1 - d / b, 0, 1) ** 1.2)
    k = 0.6 + r0 * 0.022
    sy = np.clip(np.rint(cy + dy / s + noise(h, w, 3.4, 3.4, seed + 5) * k), 0, h - 1).astype(int)
    sx = np.clip(np.rint(cx + dx / s + noise(h, w, 3.4, 3.4, seed + 9) * k), 0, w - 1).astype(int)
    a = np.where(body[..., None], f, 0).astype(np.uint8)[sy, sx]
    a[bits(a[..., 3] > 0) < MIN_BIT] = 0
    rest = (f[..., 3] > 0) & ~body
    a[rest] = f[rest]
    return a


def rag(fs, seed, R):
    n = len(fs)
    big, mid = 1.6 + R * 0.032, 0.9 + R * 0.011
    out = []
    for i, f in enumerate(fs):
        if i == 0:
            out.append(flare(f, seed))
            continue
        h, w = f.shape[:2]
        yy, xx = np.mgrid[0:h, 0:w]
        body = thick(f[..., 3] > 0)
        mass = np.where(body[..., None], f, 0).astype(np.uint8)
        dx = flow(h, w, i, seed, 8, 8) * big + flow(h, w, i, seed + 5, 3.4, 3.4) * mid
        dy = flow(h, w, i, seed + 11, 8, 8) * big + flow(h, w, i, seed + 23, 3.4, 3.4) * mid
        sx = np.clip(np.rint(xx + dx).astype(int), 0, w - 1)
        sy = np.clip(np.rint(yy + dy).astype(int), 0, h - 1)
        a = mass[sy, sx]
        t = i / max(1, n - 1)
        if t > 0.35:
            q = (t - 0.35) / 0.65
            nz = flow(h, w, i, seed + 41, 3.6, 6.5) * 0.6
            lum = a[..., :3].astype(int).sum(axis=2)
            cold = (a[..., 3] > 0) & (lum < 330)
            m, rim = a[..., 3] > 0, np.full((h, w), 0.8)
            for j in range(5):   # 离边越近越先咬掉：火团是缩小、拉长，不是从中间烂出洞
                m = ~grow(~m)
                rim[m] -= 0.2
            dark = np.where(lum < 200, 0.18, 0.0)
            a[cold & (nz + rim + dark > 1.02 - 0.72 * q)] = 0
        a[bits(a[..., 3] > 0) < MIN_BIT] = 0
        line = (f[..., 3] > 0) & ~body
        a[line] = f[line]
        out.append(a)
    return out


def one(key, m, src):
    w, h, n = int(m["w"]), int(m["h"]), int(m["n"])
    im = np.asarray(Image.open(src).convert("RGBA"))
    fs = [np.pad(im[:, i * w:(i + 1) * w], ((PAD, PAD), (PAD, PAD), (0, 0))) for i in range(n)]
    seed = zlib.crc32(key.encode()) & 0xFFFFFF
    fs = rag(fs, seed, int(PICK.match(key).group(2)))
    emit = []
    for f in fs:
        c = f.astype(np.float32) / 255.0
        luma = c[..., 0] * 0.2126 + c[..., 1] * 0.7152 + c[..., 2] * 0.0722
        py, px = np.nonzero((c[..., 3] > 0.5) & (luma >= EMIT_LUMA))
        idx = np.arange(len(px))
        if len(idx) > EMIT_MAX:
            idx = idx[np.linspace(0, len(idx) - 1, EMIT_MAX).astype(int)]
        emit.append([[int(px[j]), int(py[j]), "%02x%02x%02x" % tuple(int(v) for v in f[py[j], px[j], :3])] for j in idx])
    b = io.BytesIO()
    Image.fromarray(np.concatenate(fs, axis=1), "RGBA").save(b, "PNG", optimize=True)
    return b.getvalue(), {"n": n, "fps": m["fps"], "w": w + 2 * PAD, "h": h + 2 * PAD, "ox": int(m["ox"]) + PAD, "oy": int(m["oy"]) + PAD,
                          "loop": m["loop"], "emit": emit}


def write_import(name, tmpl):
    """缺 .import 时照原图那份抄（路径换成自己的；uid 不写，Godot 导入时自己生成）"""
    dst = os.path.join(ART, name + ".import")
    if os.path.exists(dst):
        return
    old = os.path.basename(tmpl)[:-len(".import")]
    s = open(tmpl, encoding="utf-8").read()
    md = lambda f: hashlib.md5(("res://art/fx/pxp/" + f).encode()).hexdigest()
    s = s.replace(old + "-" + md(old), name + "-" + md(name)).replace("res://art/fx/pxp/" + old, "res://art/fx/pxp/" + name)
    s = "".join(l for l in s.splitlines(True) if not l.startswith("uid="))
    open(dst, "w", encoding="utf-8", newline="\n").write(s)


def clean():
    n = 0
    for f in glob.glob(os.path.join(ART, "pxp_%s*_rg.png*" % PRE)) + [PREV]:
        if os.path.exists(f):
            os.remove(f)
            n += 1
    print("删掉预览 %d 个文件" % n)


def main():
    ap = argparse.ArgumentParser()
    for q in ("--check", "--clean", "--apply"):
        ap.add_argument(q, action="store_true")
    a = ap.parse_args()
    if a.clean:
        clean()
        return 0
    reg = json.load(open(META, encoding="utf-8"))
    keys = sorted(k for k in reg if PICK.match(k))
    if any(reg[k].get("rag") for k in keys):
        print("已经顶替过 %d / %d 张" % (sum(1 for k in keys if reg[k].get("rag")), len(keys)))
        keys = [k for k in keys if not reg[k].get("rag")]
        if not keys:
            return 0
    prev = json.load(open(PREV, encoding="utf-8")) if a.check and os.path.exists(PREV) else {}
    bad, old_b, new_b = [], 0, 0
    for key in keys:
        src = os.path.join(ART, "pxp_%s%s.png" % (PRE, key))
        name = "pxp_%s%s_rg.png" % (PRE, key)
        png, m = one(key, reg[key], src)
        old_b += os.path.getsize(src); new_b += len(png)
        dst = os.path.join(ART, name)
        if a.check:
            same = os.path.exists(dst) and np.array_equal(np.asarray(Image.open(dst).convert("RGBA")), np.asarray(Image.open(io.BytesIO(png)).convert("RGBA")))
            if not same or prev.get(key + "_rg") != m:
                bad.append(key)
            continue
        if a.apply:
            open(src, "wb").write(png)
            reg[key] = dict(m, rag=1)
            continue
        open(dst, "wb").write(png)
        write_import(name, src + ".import")
        prev[key + "_rg"] = m
    n = len(keys)
    if a.check:
        print("和原图对得上 %d / %d 张" % (n - len(bad), n), " ".join(bad))
        return 1 if bad else 0
    if a.apply:
        clean()
    json.dump(reg if a.apply else prev, open(META if a.apply else PREV, "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))
    print("%s %d 张：原图 %.0f KB → 新图 %.0f KB" % ("顶替" if a.apply else "预览", n, old_b / 1024, new_b / 1024))
    return 0


if __name__ == "__main__":
    sys.exit(main())
