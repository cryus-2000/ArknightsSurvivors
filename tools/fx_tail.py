# -*- coding: utf-8 -*-
"""末帧还亮的一次性特效帧条（game/data/fx_tail.json，render/fx_edge.gd 读）。
播完那一刻画面还亮着就被拿掉，看着是「啪」地没了；表里的条末尾会分级淡掉几帧。

判法：每帧亮度 = 各像素 max(r, g, b) × alpha 之和，末帧超过最亮一帧的 25% 就算还亮。循环条不算；
末帧要交接给本体或循环条的（投下来的拟嗣、升起的晶柱、张开的旋涡……）也不算，淡了会闪一下。

  python tools/fx_tail.py           核对表和现在的图是否一致
  python tools/fx_tail.py --write   重画过帧条之后重写表
"""
import glob, json, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
G = os.path.join(ROOT, "game")
OUT = os.path.join(G, "data", "fx_tail.json")
CUT = 0.25
# 转平面帧条：表名 → 键名前缀（同 render/fx_pxplane.gd META_PREFIXED，其余的表键名已经带前缀）
PRE = {"angelina": "an", "eyjafjalla": "ey", "exusiai": "ex", "gladiia": "gl", "irene": "ir", "kaltsit": "ka", "logos": "lg", "lumen": "lm",
       "lappland": "lp", "saria": "sa", "sbell2": "sb", "skalter": "sk", "specter_unchained": "su", "suzuran": "sz", "typhon": "ty", "ulpianus": "ul", "wisadel": "wd"}
# 末帧交接给本体 / 循环条，或本来就是常驻件
KEEP = re.compile(r"brood_land|_open|_rise|_appear|_grow|_hold|_loop|_idle|_tile|death|dissolve|crater|_rock|anchor_front|chain_front|tornado")


def light(im, box):
    import numpy as np
    a = np.asarray(im.crop(box), dtype=float) / 255.0
    return float((a[..., :3].max(-1) * a[..., 3]).sum())


def bright_end(im, boxes):
    v = [light(im, b) for b in boxes]
    return max(v) > 0 and v[-1] / max(v) > CUT


def px():
    from PIL import Image
    out = []
    for f in sorted(glob.glob(os.path.join(G, "data", "pxp_*.json"))):
        own = os.path.basename(f)[4:-5]
        if own.endswith("_rg"):
            continue
        for k, m in json.load(open(f, encoding="utf-8")).items():
            if k == "_doc" or m.get("loop") or int(m["n"]) < 2:
                continue
            key = "%s_%s" % (PRE[own], k) if own in PRE else k
            p = os.path.join(G, "art", "fx", "pxp", "pxp_%s.png" % key.replace("_d-", "_dm").lower())
            if KEEP.search(key) or not os.path.exists(p):
                continue
            w, h, n = int(m["w"]), int(m["h"]), int(m["n"])
            boxes = []
            for i in range(n):
                x, y = i * w, 0
                if "cols" in m:
                    x, y = i % int(m["cols"]) * w, i // int(m["cols"]) * h
                elif "frame_offsets" in m:
                    o = int(m["frame_offsets"][i])
                    x, y = max(0, o), max(0, -o)
                boxes.append((x, y, x + w, y + h))
            if bright_end(Image.open(p).convert("RGBA"), boxes):
                out.append(key)
    return sorted(set(out))


def v6():
    from PIL import Image
    src = "".join(open(os.path.join(G, "scripts", f), encoding="utf-8").read() for f in ("art.gd", "game.gd"))
    out = []
    for k, n, fps in re.findall(r'"(fx_\w+)"\s*:\s*\[(\d+)\s*,\s*([\d.]+)', src):
        n = int(n)
        p = next((q for q in (os.path.join(G, "art", "fx", k + s) for s in ("@2x.png", ".png")) if os.path.exists(q)), None)
        if n < 2 or float(fps) < 8 or p is None or KEEP.search(k):
            continue
        im = Image.open(p).convert("RGBA")
        w = im.width // n
        if bright_end(im, [(i * w, 0, (i + 1) * w, im.height) for i in range(n)]):
            out.append(k)
    return sorted(set(out))


def build():
    return {"_doc": "末帧还亮的一次性帧条，收尾分级淡掉（render/fx_edge.gd）；重画过帧条后 python tools/fx_tail.py --write", "px": px(), "v6": v6()}


def check():
    now, old = build(), json.load(open(OUT, encoding="utf-8")) if os.path.exists(OUT) else {}
    errs = []
    for s in ("px", "v6"):
        a, b = set(now[s]), set(old.get(s, []))
        errs += ["%s 少了 %s" % (s, k) for k in sorted(a - b)] + ["%s 多了 %s" % (s, k) for k in sorted(b - a)]
    return errs, "%d + %d 条末帧还亮" % (len(now["px"]), len(now["v6"]))


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    if "--write" in sys.argv:
        d = build()
        with open(OUT, "w", encoding="utf-8", newline="\n") as f:
            f.write(json.dumps(d, ensure_ascii=False, indent=0).replace('",\n"', '", "') + "\n")
        print("写好 %s：%d + %d 条" % (OUT, len(d["px"]), len(d["v6"])))
    else:
        errs, detail = check()
        print(detail)
        print("\n".join(errs))
        sys.exit(1 if errs else 0)
