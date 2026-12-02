"""docs/415 第 5 步补（协调人 12-02）：run/ult_fx_c.gd 里只被一人用到的函数 / 常量挪进那人的 run/ult_op/<id>.gd。

  python tools/ult_fx_split.py            # 只打印计划
  python tools/ult_fx_split.py --apply

规则：
  - 各人的种子 = 她的 ult_op 文件里出现的 `FC.<名字>`；在 ult_fx_c 内部沿名字引用走到的定义归她；被两人以上走到的留在 ult_fx_c；
  - 挪过去的块里仍引用留在 ult_fx_c 的名字 → 加 `FC.` 前缀（只改挪过去的块）；
  - 她文件里原来的 `FC.<挪过来的名字>` → 去掉前缀；
  - 挪过来的名字和她父脚本链（ult_moves_b / c）或她文件里已有的名字撞了 → 报错不改；
  - static var 不挪（留 ult_fx_c，挪过去的块里加 FC. 前缀访问）。
挪动不改函数体（除加 / 去 FC. 前缀）。
"""
import os, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ult_split as US

RUN = US.RUN
FCP = os.path.join(RUN, "ult_fx_c.gd")


def main():
    apply = "--apply" in sys.argv
    src = open(FCP, encoding="utf8").read()
    head, blocks = US.parse(src)
    names = {nm for nm, _ in blocks if nm}
    body = {nm: ls for nm, ls in blocks if nm}
    g = {nm: (US.refs(ls[[i for i, l in enumerate(ls) if not l.startswith("#")][0] + 1:]) & names) - {nm} for nm, ls in body.items()}
    statics = {nm for nm, ls in body.items() if any(l.startswith("static var") for l in ls)}

    def closure(seeds):
        seen, st = set(), list(seeds)
        while st:
            x = st.pop()
            if x in seen:
                continue
            seen.add(x)
            st.extend(g.get(x, ()))
        return seen

    ops = {}
    for f in sorted(os.listdir(US.OPDIR)):
        if f.endswith(".gd"):
            t = open(os.path.join(US.OPDIR, f), encoding="utf8").read()
            used = set(re.findall(r"\bFC\.([A-Za-z_]\w*)", t)) & names
            if used:
                ops[f[:-3]] = (t, used)
    reach = {op: closure(u) for op, (t, u) in ops.items()}
    cnt = {}
    for r in reach.values():
        for x in r:
            cnt[x] = cnt.get(x, 0) + 1
    common = closure({x for x, c in cnt.items() if c > 1} | statics | (US.refs(head) & names))
    own = {x: op for op, r in reach.items() for x in r if x not in common}
    # 文件头里的常量（第一个函数之前）也留在 ult_fx_c；父脚本里有同名同义的 preload（Bal / PF / A）不加前缀
    head_names = {m.group(1) for l in head for m in [US.DEF_RE.match(l)] if m} - {"Bal", "PF", "A"}
    pref = common | head_names
    left = names - common - set(own)
    print("ult_fx_c：留 %d 个定义（%s），没人用 %d（%s）" % (len(common), ", ".join(sorted(common)), len(left), ", ".join(sorted(left))))
    bad = False
    for op, (t, used) in ops.items():
        mv = sorted(x for x, o in own.items() if o == op)
        sz = sum(len("\n".join(body[x])) for x in mv)
        # 父脚本链里的名字
        base = re.search(r'^extends "res://scripts/run/(\w+)\.gd"', t, re.M).group(1)
        bsrc = open(os.path.join(RUN, base + ".gd"), encoding="utf8").read()
        _, bb = US.parse(bsrc)
        _, ob = US.parse(t.split("\n", 1)[1]) if re.search(r"(?m)^(?:static\s+)?func\s", t) else (None, [])
        defs = lambda txt: set(re.findall(r"(?m)^(?:static\s+func|func|const|static\s+var|var)\s+(\w+)", txt))   # 含文件头常量（parse 把它们算进 head，12-02 漏过 LU_WARM）
        clash = set(mv) & (defs(bsrc) | defs(t))
        print("  %-18s 挪 %2d 个 %5.1f KB%s" % (op, len(mv), sz / 1024, ("  撞名：%s" % clash) if clash else ""))
        bad = bad or bool(clash)
    if bad or not apply:
        return
    keep_lines = list(head)
    per = {op: [] for op in ops}
    pend = []
    for nm, ls in blocks:
        if nm is None:
            pend.append(ls)
            continue
        dst = per[own[nm]] if nm in own else keep_lines
        if dst is keep_lines:
            for p in pend:
                keep_lines.append("")
                keep_lines.append("")
                keep_lines.extend(p)
            keep_lines.append("")
            keep_lines.append("")
            keep_lines.extend(ls)
        else:
            dst.extend(pend)
            dst.append(ls)
        pend = []
    for p in pend:
        keep_lines.extend(["", ""] + p)
    for op, (t, used) in ops.items():
        mine = {x for x, o in own.items() if o == op}
        out = []
        for ls in per[op]:
            nl = []
            for i, ln in enumerate(ls):
                if ln.startswith("#") or (i == 0 and US.DEF_RE.match(ln)) or (US.DEF_RE.match(ln) and not ln.startswith("\t")):
                    nl.append(ln)
                    continue
                code, sep, com = ln.partition("#")
                if code.count('"') % 2 == 0:
                    for x in sorted(pref, key=len, reverse=True):
                        code = re.sub(r'(?<![.\w"])%s\b' % re.escape(x), "FC." + x, code)
                nl.append(code + sep + com)
            out.append(nl)
        for x in mine:
            t = re.sub(r"\bFC\.%s\b" % re.escape(x), x, t)
        t = t.rstrip("\n") + "\n\n\n# ---------------------------------------------------------------- docs/415：由 ult_fx_c.gd 挪来（只她用）\n"
        t += "\n\n\n".join("\n".join(ls) for ls in out) + "\n"
        open(os.path.join(US.OPDIR, op + ".gd"), "w", encoding="utf8", newline="").write(t)
    s = "\n".join(keep_lines).rstrip("\n") + "\n"
    s = re.sub(r"\n{4,}", "\n\n\n", s)
    open(FCP, "w", encoding="utf8", newline="").write(s)
    print("写好")


if __name__ == "__main__":
    main()
