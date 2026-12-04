"""把 seg 里其实谁都会走到的通用函数 / 常量挪进公用链尾 ob_hw.gd（docs/415 §2.4），并改写调用处。

  python tools/seg_move.py hw_parse_cond e5_scan ...        # 只打印计划
  python tools/seg_move.py --apply hw_parse_cond e5_scan ...

规则：
  - 函数（含紧挨着的 ## 注释）/ 常量原样剪到 ob_hw.gd 末尾「docs/415：从各人段挪来的公用函数」一节；
  - 挪过去的函数体里不加前缀引用的、仍留在原段的名字 → 报出来（要么一起挪，要么改 _S），不自动改；
  - 调用处：ob_hw 里 `_S(&"seg_x").foo` → `foo`；其他 ob_* 里 → `_F().foo`；seg 里 → `foo`；
    链外 `X._S(&"seg_x").foo` → `X.foo`（X 都指 ob_hw）；`load(".../seg_x.gd").foo` → `load(".../ob_hw.gd").foo`。
挪动不改函数体；ob_hw 原本就能被所有 seg 不加前缀访问，所以 seg 里原来不加前缀的调用照旧成立。
"""
import os, re, sys, glob
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import seg_split as SS

GAME = SS.GAME
BLK = SS.BLK
HW = SS.path_of("ob_hw")
MARK = "\n\n# ================================================================ docs/415：从各人段挪来的公用函数（谁都会走到，不能留在按编队加载的段里）\n"


def cut(src, name):
    """返回 (新源码, 剪下的块)；块 = 定义 + 前面紧挨的 ## 注释 + 函数体（到下一个顶层定义 / 注释块之前）"""
    lines = src.split("\n")
    idx = None
    for i, ln in enumerate(lines):
        if re.match(r'^(?:static\s+)?func\s+%s\b' % re.escape(name), ln) or re.match(r'^(?:const|static var|var)\s+%s\b' % re.escape(name), ln):
            idx = i
            break
    if idx is None:
        return src, None
    start = idx
    while start > 0 and lines[start - 1].startswith("##"):
        start -= 1
    end = idx + 1
    if lines[idx].startswith(("static func", "func")):
        while end < len(lines) and (lines[end] == "" or lines[end].startswith(("\t", " "))):
            end += 1
        while end > idx + 1 and lines[end - 1] == "":
            end -= 1
    else:
        # 常量可能跨行（括号没合上）
        depth = lines[idx].count("[") + lines[idx].count("{") + lines[idx].count("(") - lines[idx].count("]") - lines[idx].count("}") - lines[idx].count(")")
        while depth > 0 and end < len(lines):
            depth += lines[end].count("[") + lines[end].count("{") + lines[end].count("(") - lines[end].count("]") - lines[end].count("}") - lines[end].count(")")
            end += 1
    block = "\n".join(lines[start:end])
    rest = lines[:start] + lines[end:]
    # 去掉剪出后多出的连续空行
    out = re.sub(r"\n{4,}", "\n\n\n", "\n".join(rest))
    return out, block


def main():
    apply = "--apply" in sys.argv
    names = [a for a in sys.argv[1:] if not a.startswith("--")]
    owner = {n: SS.OWNER.get(n) for n in names}
    bad = [n for n, o in owner.items() if o not in SS.SEGS]
    if bad:
        print("不在 seg 里：", bad)
        sys.exit(1)
    files = {}

    def rd(p):
        if p not in files:
            files[p] = open(p, encoding="utf8").read()
        return files[p]

    blocks = []
    for n in names:
        p = SS.path_of(owner[n])
        new, blk = cut(rd(p), n)
        files[p] = new
        blocks.append((n, owner[n], blk))
    # 挪过去的块里仍引用原段的名字
    moved = set(names)
    prefix_left = "--prefix-left" in sys.argv   # 挪过去的块里仍引用留在段里的名字：加 _S(&"seg_x"). 前缀（只改被挪的块）
    for k, (n, o, blk) in enumerate(blocks):
        body_ids = set(re.findall(r"(?<![.\w])([A-Za-z_]\w*)", re.sub(r'"[^"\n]*"|#[^\n]*', "", blk)))
        left = sorted(x for x in body_ids if SS.OWNER.get(x) in SS.SEGS and x not in moved and x != n)
        if left:
            print("! %s（%s）里还引用留在段里的：%s%s" % (n, o, ", ".join("%s@%s" % (x, SS.OWNER[x]) for x in left), "（加前缀）" if prefix_left else ""))
            if prefix_left:
                lines = blk.split("\n")
                for i, ln in enumerate(lines):
                    if ln.startswith(("static func", "func", "const", "var", "##")) and i == 0:
                        continue
                    code, sep, com = ln.partition("#")
                    for x in left:
                        code = re.sub(r'(?<![.\w"])%s\b' % re.escape(x), '_S(&"%s").%s' % (SS.OWNER[x], x), code)
                    lines[i] = code + sep + com
                blocks[k] = (n, o, "\n".join(lines))
    hw = rd(HW)
    if MARK.strip() not in hw:
        hw = hw.rstrip("\n") + MARK
    hw = hw.rstrip("\n") + "\n\n" + "\n\n\n".join("## （docs/415 由 %s 挪来）\n%s" % (o, blk) for n, o, blk in blocks) + "\n"
    files[HW] = hw
    # 调用处
    for f in glob.glob(os.path.join(GAME, "**", "*.gd"), recursive=True):
        src = rd(f)
        base = os.path.basename(f)[:-3]
        is_blk = os.path.dirname(f).replace(os.sep, "/").endswith("characters/blocks")
        for n in names:
            o = owner[n]
            pat_s = re.compile(r'(\b\w+\.)?_S\(&"%s"\)\.%s\b' % (o, re.escape(n)))
            def rep_s(m):
                if is_blk and base == "ob_hw":
                    return n
                if is_blk and base in SS.COMMON:
                    return "_F()." + n
                if is_blk and base in SS.SEGS:
                    return n
                return (m.group(1) or "") + n if m.group(1) else "_F()." + n
            src = pat_s.sub(rep_s, src)
            src = src.replace('load("%s%s.gd").%s' % (BLK, o, n), 'load("%sob_hw.gd").%s' % (BLK, n))
        files[f] = src
    changed = 0
    for p, s in files.items():
        if open(p, encoding="utf8").read() != s:
            changed += 1
            if apply:
                open(p, "w", encoding="utf8", newline="").write(s)
            else:
                print("改", os.path.relpath(p, SS.ROOT))
    print("%s %d 个文件" % ("写了" if apply else "将改", changed))


if __name__ == "__main__":
    main()
