#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""【作废，别再跑】12-22 用户定：「维什戴尔改回原本的黑红，我们要遵守原著，不要自己乱改」，颜色已整套退回 12-03 之前（docs/430 §2）。
留着只为看懂当时是怎么换的。原说明：维什戴尔特效由红往橙金偏（docs/430，12-03 玩家反馈「一直在躲自己的技能」：她的黑红和敌方红 / 暗红 / 品红同色系）。
把指定脚本里的颜色字面量（Color("#hex") / Color(r, g, b[, a])，含 HDR 过曝值）里红 / 品红色相（≥300° 或 <22°、饱和度 ≥0.18）
转到橙金（亮色 34°、暗色 28°），明度 / 饱和度 / 透明度不动；蓝、灰、白不动。JSON 里键名含 col 的三元数组同样处理（保留原排版）。
帧条另由 tools/pxplane_bake_wisadel.py（pxplane_wisadel_art.py 的色阶已改）与 tools/ult_wd_recolor.py 重烤。
用法：python tools/wd_orange_shift.py [--dry] [--png]（只跑一次；再跑会把已经是橙的再判一遍，不会变——橙不在红区间）"""
import colorsys, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
G = os.path.join(ROOT, "game")
# 整个文件都是维什戴尔的
WHOLE = ["scripts/render/fx_pxplane_wd.gd", "scripts/run/ult_wd_proto.gd", "scripts/characters/blocks/seg_wisadel.gd"]
# 文件里只改这些函数（从 func 行到下一个顶层 func / 文件尾）
FUNCS = {"scripts/run/ult_moves_b.gd": ["_wd_start", "_wd_step", "_wd_v3", "_wd_v2", "_wdc"]}
# 这些常量在 fx_pxplane_wd.gd 里手定（同 pxplane_wisadel_art.py），自动换色跳过
SKIP_CONST = ("const FIRE ", "const SMOKE ", "const SOUL ", "const IRON ")
JSONS = ["data/characters/wisadel.json"]
# 手绘 / 旧版贴图（不经 pxplane_bake_wisadel 烤的）逐像素同一套换色；.import 不动
PNGS = ["art/fx/fx_wisadel_cannon@2x.png", "art/fx/fx_wisadel_gift_mark@2x.png", "art/fx/fx_wisadel_mark@2x.png", "art/fx/fx_wisadel_soul@2x.png",
        "art/fx/proj/proj_wisadel_soul_shell@2x.png", "art/fx/fx_wd_cannon@2x.png", "art/fx/fx_wd_cannon_nr@2x.png", "art/fx/fx_ws_crater@2x.png"]


# 12-03 第二轮（协调人：再往金偏到 40–45°，和伊比利亚橙弹 25–30° 拉开）：第一轮换成的橙（28–34°）连同红一起转到金
HUE_MAX = 37.0
HUE_HI = 43.0
HUE_LO = 40.0


def shift_rgb(r, g, b):
    m = max(r, g, b)
    if m <= 0:
        return r, g, b
    h, s, v = colorsys.rgb_to_hsv(r / m, g / m, b / m)
    hd = h * 360.0
    if s < 0.18 or not (hd >= 300.0 or hd < HUE_MAX):
        return r, g, b
    lum = (0.3 * r + 0.59 * g + 0.11 * b)
    nh = (HUE_HI if lum > 0.35 else HUE_LO) / 360.0
    nr, ng, nb = colorsys.hsv_to_rgb(nh, s, v)
    return nr * m, ng * m, nb * m


def fmt(x):
    s = ("%.3f" % x).rstrip("0").rstrip(".")
    return s if s not in ("", "-0") else "0"


def sub_line(line):
    def hexrep(mo):
        hx = mo.group(1)
        r, g, b = int(hx[0:2], 16), int(hx[2:4], 16), int(hx[4:6], 16)
        nr, ng, nb = shift_rgb(r / 255.0, g / 255.0, b / 255.0)
        out = "%02x%02x%02x" % tuple(max(0, min(255, int(round(c * 255)))) for c in (nr, ng, nb))
        return 'Color("#' + out + hx[6:] + '")'

    def fltrep(mo):
        vals = [float(mo.group(k)) for k in (2, 4, 6)]
        nr, ng, nb = shift_rgb(*vals)
        if (nr, ng, nb) == tuple(vals):
            return mo.group(0)
        return mo.group(1) + fmt(nr) + mo.group(3) + fmt(ng) + mo.group(5) + fmt(nb)

    line = re.sub(r'Color\("#([0-9a-fA-F]{6}(?:[0-9a-fA-F]{2})?)"\)', hexrep, line)
    line = re.sub(r"(Color\(\s*)(-?[0-9.]+)(\s*,\s*)(-?[0-9.]+)(\s*,\s*)(-?[0-9.]+)(?=\s*[,)])", fltrep, line)   # 只换前三个分量，透明度可以是表达式
    return line


def do_gd(rel, funcs=None, dry=False):
    p = os.path.join(G, rel)
    src = open(p, encoding="utf-8").read().split("\n")
    out = []
    inside = funcs is None
    n = 0
    for ln in src:
        if funcs is not None and re.match(r"^(static )?func ", ln):
            nm = re.match(r"^(?:static )?func (\w+)", ln).group(1)
            inside = nm in funcs
        if inside and not ln.startswith(SKIP_CONST) and "Color" in ln:
            nl = sub_line(ln)
            if nl != ln:
                n += 1
                if dry:
                    print("  -", ln.strip()[:150])
                    print("  +", nl.strip()[:150])
            out.append(nl)
        else:
            out.append(ln)
    if not dry:
        open(p, "w", encoding="utf-8", newline="\n").write("\n".join(out))
    print(rel, "lines changed:", n)


def do_json(rel, dry=False):
    """文本级替换（保留原排版）：键名含 col 的 3 元数字数组（含 trail_col 里的 main / alt）"""
    p = os.path.join(G, rel)
    s = open(p, encoding="utf-8").read()
    num = r"(-?[0-9.]+)"
    pat = re.compile(r'("(?:[A-Za-z_]*col[A-Za-z_]*|main|alt)"\s*:\s*\[)(\s*)' + num + r"(\s*,\s*)" + num + r"(\s*,\s*)" + num)
    n = [0]

    def rep(mo):
        r, g, b = float(mo.group(3)), float(mo.group(5)), float(mo.group(7))
        nr, ng, nb = shift_rgb(r, g, b)
        if (nr, ng, nb) == (r, g, b):
            return mo.group(0)
        n[0] += 1
        return mo.group(1) + mo.group(2) + fmt(nr) + mo.group(4) + fmt(ng) + mo.group(6) + fmt(nb)

    s2 = pat.sub(rep, s)
    if not dry:
        open(p, "w", encoding="utf-8", newline="\n").write(s2)
    print(rel, "colors changed:", n[0])


def do_png(rel, dry=False):
    from PIL import Image
    p = os.path.join(G, rel)
    im = Image.open(p).convert("RGBA")
    px = im.load()
    cache = {}
    n = 0
    for y in range(im.height):
        for x in range(im.width):
            c = px[x, y]
            if c[3] == 0:
                continue
            k = c[:3]
            if k not in cache:
                nr, ng, nb = shift_rgb(k[0] / 255.0, k[1] / 255.0, k[2] / 255.0)
                cache[k] = tuple(max(0, min(255, int(round(v * 255)))) for v in (nr, ng, nb))
            if cache[k] != k:
                n += 1
                px[x, y] = cache[k] + (c[3],)
    if not dry:
        im.save(p, optimize=True)
    print(rel, "pixels changed:", n)


if __name__ == "__main__":
    sys.exit("作废：维什戴尔按原作用黑红（用户 12-22，docs/430 §2），不再换色")
    dry = "--dry" in sys.argv
    for rel in WHOLE:
        do_gd(rel, None, dry)
    for rel, fs in FUNCS.items():
        do_gd(rel, fs, dry)
    for rel in JSONS:
        do_json(rel, dry)
    if "--png" in sys.argv:
        for rel in PNGS:
            do_png(rel, dry)
