# -*- coding: utf-8 -*-
"""小怪死亡碎块（docs/453 §8）：把每种小怪 / 精英倒地帧条的最后一个完整画面切成几大块，烘进一张图集，实战只贴图。
用法：py -3.12 tools/gen_death_bits.py [--sheet=预览图.png]      换了怪的倒地图、加了新怪之后重跑，再 --import 一次、跑 tools/asset_index.py
      py -3.12 tools/gen_death_bits.py --check                   只查：每种小怪都切过、切的是现在这张倒地图（快检 death_bits）
输出：game/art/fx/bits/bits_<主题>.png 与 game/data/death_bits.json
  json：{"src": {帧条名: 原图文件的 crc32}, "tex": {主题: 图集名}, "bits": {帧条名: {"t": 主题, "d": 每美术像素几格, "f": 碎开的那一帧, "c": [[图集 x, y, 宽, 高, 块心离锚点 x, y], …]}}}
  位置和大小按减半后的像素：@2x 帧条多数是 2×2 重复的，运行时也减半读（art.gd _halve），d = 1；真有 2 倍细节的 d = 2。锚点取 enemy_pixels.json，和帧条绘制同一个
切法：带抖动的就近分块（切口是硬折线），块与块之间的切口压暗、整块压暗一档；不描白边、不加发光（不能像敌弹）。
Boss 不切：他们有自己的倒下演出，原作里也不碎。
"""
import glob, json, os, re, sys, zlib
import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
W = 128
DIM = 0.80        # 整块压暗
CUT = 0.45        # 切口
KEEP = 0.55       # 帧条末尾已经消散的怪：取像素还剩这么多的最后一帧
FRAME = {"e_sami_drone_death": 0}   # 帧条从第 2 帧起自己散成点：直接从完整的那一帧碎


def load():
    art = open(os.path.join(ROOT, "game/scripts/art.gd"), encoding="utf-8").read()
    frames = {m[0]: int(m[1]) for m in re.findall(r'"(e_\w+_death)": \[(\d+),', art)}
    anchors, mobs, boss = {}, {}, set()
    for p in sorted(glob.glob(os.path.join(ROOT, "game/**/enemy_pixels.json"), recursive=True)):
        def walk(o):
            for k, v in o.items():
                if isinstance(v, dict):
                    if "anchor" in v:
                        anchors[k] = v["anchor"]
                    else:
                        walk(v)
        walk(json.load(open(p, encoding="utf-8")))
    for p in sorted(glob.glob(os.path.join(ROOT, "game/themes/*/data/enemies.json"))):
        theme = p.replace("\\", "/").split("/themes/")[1].split("/")[0]
        def walk2(o):
            if isinstance(o, dict):
                if str(o.get("tex", "")).startswith("e_"):
                    if o.get("role") == "boss":
                        boss.add(o["tex"] + "_death")
                    else:
                        mobs[o["tex"] + "_death"] = theme
                for v in o.values():
                    walk2(v)
            elif isinstance(o, list):
                for v in o:
                    walk2(v)
        walk2(json.load(open(p, encoding="utf-8")))
    for n in boss:
        mobs.pop(n, None)
    path = {}
    for p in sorted(glob.glob(os.path.join(ROOT, "game/art/enemies/**/*_death*.png"), recursive=True)):
        n = os.path.basename(p)[:-4]
        if not n.endswith("_emit@2x") and (n.endswith("@2x") or n not in path):
            path[n.replace("@2x", "")] = (p, 2 if n.endswith("@2x") else 1)
    return frames, anchors, {n: t for n, t in mobs.items() if n in path and n in frames}, path


def crc(p):
    return zlib.crc32(open(p, "rb").read())


def check():
    """→ (错误, 说明)"""
    j = json.load(open(os.path.join(ROOT, "game/data/death_bits.json"), encoding="utf-8"))
    _, _, mobs, path = load()
    errs = ["%s 没有碎块" % n for n in mobs if n not in j["bits"]] + ["%s 不是小怪，不该有碎块" % n for n in j["bits"] if n not in mobs]
    errs += ["%s 的倒地图换过，碎块还是旧的" % n for n in mobs if n in j["src"] and j["src"][n] != crc(path[n][0])]
    for t, n in j["tex"].items():
        w, h = Image.open(os.path.join(ROOT, "game/art/fx/bits/%s.png" % n)).size
        errs += ["%s 有一块伸出图集" % k for k, b in j["bits"].items() if b["t"] == t for c in b["c"] if c[0] + c[2] > w or c[1] + c[3] > h]
    return ["%s（重跑 tools/gen_death_bits.py）" % e for e in errs], "%d 种小怪 %d 块" % (len(mobs), sum(len(b["c"]) for b in j["bits"].values()))


def cut(im, dens, seed):
    """一帧 → [(块图, x, y)]。先缩到 1 美术像素一格再分块，切口落在美术像素格上"""
    a = np.asarray(im).copy()
    solid = a[..., 3] > 110
    h, w = solid.shape
    gy, gx = np.mgrid[0:h, 0:w]
    gx, gy = gx // dens, gy // dens
    ys, xs = np.nonzero(solid)
    area = len(xs) / float(dens * dens)
    n = int(np.clip(round(area / 75.0), 3, 7))
    rng = np.random.default_rng(seed)
    pts = np.stack([xs // dens, ys // dens], 1).astype(float)
    c = [pts[rng.integers(len(pts))]]          # 最远点起手，再做几轮 k 均值：块大小匀称
    for _ in range(n - 1):
        d = np.min([((pts - q) ** 2).sum(1) for q in c], 0)
        c.append(pts[d.argmax()])
    c = np.array(c)
    for _ in range(6):
        own = ((pts[:, None] - c[None]) ** 2).sum(2).argmin(1)
        c = np.array([pts[own == i].mean(0) if (own == i).any() else c[i] for i in range(n)])
    ang, sq = rng.uniform(0, np.pi, n), rng.uniform(0.75, 1.3, n)   # 每块各自压扁一个方向：切口长短、朝向都不齐
    D = []
    for i in range(n):
        dx, dy = gx - c[i][0], gy - c[i][1]
        u, v = dx * np.cos(ang[i]) + dy * np.sin(ang[i]), -dx * np.sin(ang[i]) + dy * np.cos(ang[i])
        D.append((u * sq[i]) ** 2 + (v / sq[i]) ** 2)
    own = np.where(solid, np.argmin(D, 0), -1)
    out = []
    for i in range(n):
        m = own == i
        if m.sum() < 6 * dens * dens:
            continue
        edge = np.zeros_like(m)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            o = np.roll(own, (dy * dens, dx * dens), (0, 1))
            edge |= m & (o >= 0) & (o != i)
        y0, y1 = np.nonzero(m.any(1))[0][[0, -1]]
        x0, x1 = np.nonzero(m.any(0))[0][[0, -1]]
        b = a[y0:y1 + 1, x0:x1 + 1].astype(float)
        mm, ee = m[y0:y1 + 1, x0:x1 + 1], edge[y0:y1 + 1, x0:x1 + 1]
        b[..., :3] *= np.where(ee, CUT, DIM)[..., None]
        b[..., 3] = np.where(mm, 255, 0)
        b[~mm] = 0
        out.append((Image.fromarray(b.round().astype(np.uint8), "RGBA"), int(x0), int(y0)))
    return out


def main():
    frames, anchors, mobs, path = load()
    bits, tex, src, sheet = {}, {}, {}, []
    for theme in sorted(set(mobs.values())):
        cells = []
        for n in sorted(k for k, t in mobs.items() if t == theme):
            p, dens = path[n]
            im = Image.open(p).convert("RGBA")
            if dens == 2:
                half = im.resize((im.width // 2, im.height // 2), Image.NEAREST)
                if (np.asarray(half.resize(im.size, Image.NEAREST)) == np.asarray(im)).all():
                    im, dens = half, 1
            k = frames[n]
            fw = im.width // k
            cnt = [int((np.asarray(im.crop((i * fw, 0, i * fw + fw, im.height)))[..., 3] > 110).sum()) for i in range(k)]
            f = FRAME.get(n, max(i for i in range(k) if cnt[i] >= KEEP * max(cnt)))
            an = anchors.get(n, [0.5, 1.0])
            fr = im.crop((f * fw, 0, f * fw + fw, im.height))
            cs = cut(fr, dens, zlib.crc32(n.encode()))
            bits[n] = {"t": theme, "d": dens, "f": f, "c": []}
            src[n] = crc(p)
            sheet.append((n, fr, cs))
            for img, x, y in cs:
                cells.append((n, img, x + img.width / 2.0 - an[0] * fw, y + img.height / 2.0 - an[1] * im.height))
        order = sorted(range(len(cells)), key=lambda i: (-cells[i][1].height, i))
        x = y = row = 0
        put = {}
        for i in order:
            img = cells[i][1]
            if x + img.width + 1 > W:
                x, y, row = 0, y + row, 0
            put[i] = (x, y)
            x += img.width + 1
            row = max(row, img.height + 1)
        atlas = Image.new("RGBA", (W, y + row))
        for i, (n, img, ox, oy) in enumerate(cells):
            atlas.paste(img, put[i])
            bits[n]["c"].append([put[i][0], put[i][1], img.width, img.height, round(ox, 2), round(oy, 2)])
        os.makedirs(os.path.join(ROOT, "game/art/fx/bits"), exist_ok=True)
        q = os.path.join(ROOT, "game/art/fx/bits/bits_%s.png" % theme)
        atlas.save(q, optimize=True)
        tex[theme] = "bits_" + theme
        print("%s：%d 种 %d 块，%dx%d，%.1f KB" % (theme, len({c[0] for c in cells}), len(cells), W, atlas.height, os.path.getsize(q) / 1024.0))
    j = json.dumps({"src": src, "tex": tex, "bits": bits}, ensure_ascii=False, separators=(",", ":")).replace('"e_', '\n"e_') + "\n"
    open(os.path.join(ROOT, "game/data/death_bits.json"), "w", encoding="utf-8", newline="\n").write(j)
    for a in sys.argv[1:]:
        if a.startswith("--sheet="):
            s = Image.new("RGB", (8 * 220, (len(sheet) // 8 + 1) * 130), (120, 140, 165))
            for i, (n, fr, cs) in enumerate(sheet):
                ox, oy = i % 8 * 220, i // 8 * 130
                s.paste(fr, (ox, oy), fr)
                for img, x, y in cs:
                    cx, cy = x + img.width / 2 - fr.width / 2, y + img.height / 2 - fr.height / 2
                    s.paste(img, (int(ox + 110 + x + cx * 0.35), int(oy + 12 + y + cy * 0.35)), img)
            s.save(a[8:])


if __name__ == "__main__":
    if "--check" in sys.argv:
        e, d = check()
        print(d, "\n".join(e) or "都对得上")
        sys.exit(1 if e else 0)
    main()
