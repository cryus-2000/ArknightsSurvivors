# -*- coding: utf-8 -*-
"""fx_dispatch_lint.py — 转平面特效的干员分发链，每个干员分支都要以 return / continue 收尾（只读，纯标准库，不开 Godot）。

用法：python tools/fx_dispatch_lint.py          退出码：有命中 1，否则 0

为什么：render/fx_pxplane.gd 的 ev / draw_floor / sort_items 是一长串 `if str(o.id) == "某干员": … return`，末尾是斯卡蒂的缺省画法。
两条分支同时加新干员、手工解冲突时容易「两边都留、只剩一行 return」（12-21 合 sbell2 时提丰三处都丢了，落进斯卡蒂分支多画一根水柱，
没有报错、冒烟也看不出来）。故意不收尾的分支写进 FALLTHROUGH。
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# (文件, 函数, 收尾语句)
TARGETS = [
    ("game/scripts/render/fx_pxplane.gd", "ev", "return"),
    ("game/scripts/render/fx_pxplane.gd", "draw_floor", "return"),
    ("game/scripts/render/fx_pxplane.gd", "draw_over", "return"),
    ("game/scripts/render/fx_pxplane.gd", "sort_items", "continue"),
]
# 有意落到后面公共画法的分支：(函数, 干员, 这名干员在该函数里的第几条分支) → 原因。
# 同一名干员可能有两条分支、只有一条是有意的（水月 draw_floor、流明 draw_over），所以豁免要写到第几条（12-22 复核查出）
FALLTHROUGH = {
    ("draw_over", "lumen", 1): "发光单元是本体附属物，画完照走后面的旧做法对照",
    ("draw_over", "siege", 1): "技力粒子是状态提示，画完照走后面的旧做法对照",
    ("draw_over", "texas", 1): "旧做法对照：先画直线刀光，再画通用整张贴图",
    ("draw_over", "mizuki", 1): "旧做法对照：先画深蓝之籽，再画通用整张贴图",
    ("draw_over", "logos", 1): "旧做法对照：先画咒言，再画通用整张贴图",
    ("draw_over", "skadi", 1): "已在链尾的通用画法里（剑气的旧做法对照）",
    ("draw_floor", "mizuki", 1): "开头先画地面印记（两种模式都画），转平面版在后面单独的 mizuki 分支收尾",
    ("sort_items", "skadi", 1): "已在链尾的通用画法里（剑气浪头）",
    ("sort_items", "hoshiguma", 1): "已在链尾的通用画法里（锯盾 / 剑气齐射）",
}
BRANCH = re.compile(r'^(\t+)(?:el)?if (?:str\(o\.id\)|id) == "(\w+)"[^:]*:\s*(?:#.*)?$')


def _func_lines(src, name):
    """函数体的 (行号, 行文本)；行号从 1 起"""
    lines = src.split("\n")
    out, on = [], False
    for i, l in enumerate(lines, 1):
        l = l.rstrip("\r")
        if re.match(r"^(?:static )?func %s\(" % re.escape(name), l):
            on = True
            continue
        if on and re.match(r"^\S", l) and not l.startswith("#"):
            break
        if on:
            out.append((i, l))
    return out


def scan(src, func, term):
    """→ (分支数, [(行号, 干员, 第几条)] 没有收尾的分支)。只看函数里最外层那条分发链（第一个分支所在的缩进）"""
    body = _func_lines(src, func)
    depth, n, bad, nth = None, 0, [], {}
    for k, (ln, l) in enumerate(body):
        m = BRANCH.match(l)
        if not m:
            continue
        ind = len(m.group(1))
        if depth is None:
            depth = ind
        if ind != depth:
            continue
        n += 1
        op = m.group(2)
        nth[op] = nth.get(op, 0) + 1
        last = ""
        for _, l2 in body[k + 1:]:
            if not l2.strip() or l2.strip().startswith("#"):
                continue
            ind2 = len(l2) - len(l2.lstrip("\t"))
            if ind2 <= ind:
                break
            if ind2 == ind + 1:   # 分支体最外层的语句；更深的行属于它里面的块
                last = l2.strip()
        if last.split("#")[0].strip() != term:
            bad.append((ln, op, nth[op]))
    return n, bad


def check(root=ROOT):
    errs, total = [], 0
    for path, func, term in TARGETS:
        src = open(os.path.join(root, path), encoding="utf-8").read()
        n, bad = scan(src, func, term)
        total += n
        if n < 5:
            errs.append("%s 的 %s 只认出 %d 个干员分支：分发写法变了，先改 fx_dispatch_lint 的 BRANCH" % (path, func, n))
        errs += ["%s:%d %s 的 %s 第 %d 条分支没有以 %s 收尾，会落进后面别的干员的画法（有意的话写进 FALLTHROUGH）" % (path, ln, func, op, k, term)
                 for ln, op, k in bad if (func, op, k) not in FALLTHROUGH]
        ids = {(op, k) for _, op, k in bad}
        errs += ["FALLTHROUGH 里的 %s / %s 第 %d 条已经收尾，改掉这条豁免" % (f, op, k) for f, op, k in FALLTHROUGH if f == func and (op, k) not in ids]
    return errs, "%d 条分发链、%d 个干员分支" % (len(TARGETS), total)


if __name__ == "__main__":
    e, d = check(sys.argv[1] if len(sys.argv) > 1 else ROOT)
    print("fx_dispatch_lint：%s，%s" % (d, "通过" if not e else "%d 处问题" % len(e)))
    for x in e:
        print("  " + x)
    sys.exit(1 if e else 0)
