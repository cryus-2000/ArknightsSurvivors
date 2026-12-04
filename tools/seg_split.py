"""干员积木链拆分（docs/415 第 2 步）：20 个 seg 从「继承上一个 seg」改成「继承公用链尾 ob_hw」，跨段调用按定义位置机械改写。

  python tools/seg_split.py --report      # 只统计，不写文件
  python tools/seg_split.py --apply       # 改写

规则（每个名字实际定义在哪个文件决定）：
  1. seg 文件第一行 extends 改成 ob_hw.gd。
  2. seg 里 `_F().foo` → foo 在公用 ob_* 或本文件：`foo`；在别的 seg_x：`_S(&"seg_x").foo`。
  3. seg 里不加前缀的 `foo(` / `FOO`，定义在别的 seg_x → `_S(&"seg_x").foo`。
  4. ob 里 `_F().foo`，foo 在 seg_x → `_S(&"seg_x").foo`；在公用照旧（_F() 改指 ob_hw）。
  5. 其他文件里绑定到积木文件的名字（const X = preload(…blocks/…) / 别名 / var = load(…)）`X.foo`：
     foo 在公用而 X 指 seg 或 op_blocks → X 照旧（seg 继承 ob_hw 能看到）/ op_blocks 改指 ob_hw；
     foo 在另一个 seg_x → 链上文件写 `_S(&"seg_x").foo`，链外文件写 `load("…/seg_x.gd").foo`。
不改函数体逻辑；漏网的跨段不加前缀调用在 Godot 编译期就会报错（不再继承，找不到名字）。
"""
import os, re, sys, glob, collections

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
GAME = os.path.join(ROOT, "game")
BLK = "res://scripts/characters/blocks/"
COMMON = ["ob_geom", "ob_core", "ob_check", "ob_fx", "ob_vortex", "ob_summon", "ob_elite", "ob_hw"]
SEGS = ["seg_hoshiguma", "seg_angelina", "seg_texas", "seg_exusiai", "seg_skadi", "seg_eyjafjalla", "seg_logos",
        "seg_ulpianus", "seg_irene", "seg_specter", "seg_lumen", "seg_mizuki", "seg_siege", "seg_suzuran",
        "seg_wisadel", "seg_saria", "seg_skalter", "seg_lappland", "seg_gladiia", "seg_ling"]
CHAIN = COMMON + SEGS
TAIL = "ob_hw"


def path_of(name):
    return os.path.join(GAME, "scripts", "characters", "blocks", name + ".gd")


# ------------------------------------------------------------------ 词法：标出代码区（去掉字符串 / 注释）
TOK = re.compile(r'"""[\s\S]*?"""|\'\'\'[\s\S]*?\'\'\'|[&^]?"(?:\\.|[^"\\\n])*"|\'(?:\\.|[^\'\\\n])*\'|#[^\n]*|[A-Za-z_]\w*|.', re.S)


def tokens(src):
    """[(start, end, text, kind)] kind: id / str / com / ch"""
    out = []
    for m in TOK.finditer(src):
        t = m.group(0)
        if t.startswith("#"):
            k = "com"
        elif t[0] in "\"'" or (len(t) > 1 and t[0] in "&^" and t[1] in "\"'"):
            k = "str"
        elif t[0].isalpha() or t[0] == "_":
            k = "id"
        else:
            k = "ch"
        out.append((m.start(), m.end(), t, k))
    return out


def defs_of(src):
    d = set()
    for m in re.finditer(r'^(?:static\s+)?func\s+(\w+)', src, re.M):
        d.add(m.group(1))
    for m in re.finditer(r'^(?:const|static var|var)\s+(\w+)', src, re.M):
        d.add(m.group(1))
    return d


def load_defs():
    owner = {}
    dup = []
    for c in CHAIN:
        for n in defs_of(open(path_of(c), encoding="utf8").read()):
            if n in owner:
                dup.append((n, owner[n], c))
            owner[n] = c
    return owner, dup


OWNER, DUP = load_defs()


def locals_of(src):
    """本文件里出现过的局部名（var / const / for / 参数），用来查和别段同名的歧义"""
    s = set()
    for m in re.finditer(r'\b(?:var|const)\s+(\w+)', src):
        s.add(m.group(1))
    for m in re.finditer(r'\bfor\s+(\w+)', src):
        s.add(m.group(1))
    for m in re.finditer(r'func\s+\w+\s*\(([^)]*)\)', src):
        for p in m.group(1).split(","):
            p = p.strip().split(":")[0].split("=")[0].strip()
            if p:
                s.add(p)
    return s


def prev_sig(toks, i):
    j = i - 1
    while j >= 0 and toks[j][3] == "ch" and toks[j][2] in " \t":
        j -= 1
    return j


def next_sig(toks, i):
    j = i + 1
    while j < len(toks) and toks[j][3] == "ch" and toks[j][2] in " \t":
        j += 1
    return j


def seg_ref(target, in_chain):
    if in_chain:
        return '_S(&"%s")' % target
    return 'load("%s%s.gd")' % (BLK, target)


# ------------------------------------------------------------------ 改写
def rewrite_chain_file(name, src, rep):
    is_seg = name in SEGS
    toks = tokens(src)
    own = defs_of(src)
    loc = locals_of(src) - own
    edits = []   # (start, end, new)
    for i, (a, b, t, k) in enumerate(toks):
        if k != "id":
            continue
        # _F().foo
        if t == "_F":
            j = next_sig(toks, i)
            if j + 1 < len(toks) and toks[j][2] == "(" and toks[j + 1][2] == ")":
                jd = next_sig(toks, j + 1)
                if jd < len(toks) and toks[jd][2] == ".":
                    jm = next_sig(toks, jd)
                    mem = toks[jm][2]
                    ow = OWNER.get(mem)
                    if ow is None:
                        rep["unknown_F"].append((name, mem))
                        continue
                    if ow in SEGS:
                        if is_seg and ow == name:
                            edits.append((a, toks[jm][0], ""))
                        else:
                            edits.append((a, toks[jd][0], seg_ref(ow, True)))
                        rep["F_seg"][name] += 1
                    elif is_seg:
                        edits.append((a, toks[jm][0], ""))   # 公用：seg 继承 ob_hw，直接调
                        rep["F_common_seg"][name] += 1
                    else:
                        rep["F_common_ob"][name] += 1        # ob 里调公用：_F() 改指 ob_hw，照旧
            continue
        if not is_seg:
            continue
        ow = OWNER.get(t)
        if ow is None or ow not in SEGS or ow == name:
            continue
        p = prev_sig(toks, i)
        if p >= 0 and toks[p][2] == ".":
            continue
        if p >= 0 and toks[p][2] in ("func", "var", "const"):
            continue
        n = next_sig(toks, i)
        nt = toks[n][2] if n < len(toks) else ""
        if nt == ":" and p >= 0 and toks[p][2] in ("{", ","):
            continue   # 字典键（lua 写法）不会是这种；保守跳过并记下
        if t in loc:
            rep["ambiguous"].append((name, t, ow, src.count("\n", 0, a) + 1))
            continue
        edits.append((a, b, seg_ref(ow, True) + "." + t))
        rep["bare_cross"][name] += 1
    return apply_edits(src, edits)


BIND_RE = re.compile(r'^\s*(?:const|var|static var)?\s*([\w.]+)\s*(?::\s*\w+\s*)?:?=\s*(pre)?load\("res://scripts/characters/(?:blocks/(\w+)|(op_blocks))\.gd"\)', re.M)
ALIAS_RE = re.compile(r'^\s*const\s+(\w+)\s*=\s*(\w+)\s*(?:#.*)?$', re.M)
INLINE_RE = re.compile(r'(pre)?load\("res://scripts/characters/(?:blocks/(\w+)|(op_blocks))\.gd"\)\s*\.\s*(\w+)')


def rewrite_other_file(rel, src, rep, in_chain=False):
    binds = {}
    pre = set()   # const preload 绑定：拆完改指 ob_hw，指向 seg 成员的一律写成 X._S(&"seg_x")
    for m in BIND_RE.finditer(src):
        tgt = m.group(3) or "op_blocks"
        if tgt in CHAIN or tgt == "op_blocks":
            nm = m.group(1).split(".")[-1]
            binds[nm] = tgt
            if m.group(2):
                pre.add(nm)
    if rel.endswith("characters/data_operator.gd"):   # 父类 character.gd 声明的两个名字（子类不许重名，只能继承来用）
        for nm in ("SegAngelina", "ObCheck"):
            binds[nm] = "seg_angelina"
            pre.add(nm)
    changed = True
    while changed:
        changed = False
        for m in ALIAS_RE.finditer(src):
            if m.group(2) in binds and m.group(1) not in binds:
                binds[m.group(1)] = binds[m.group(2)]
                if m.group(2) in pre:
                    pre.add(m.group(1))
                changed = True
    hub = next((h for h in ("ObCore", "ObCheck", "OB") if h in pre), None)
    edits = []
    # 内联 load("…").foo
    for m in INLINE_RE.finditer(src):
        tgt = m.group(2) or "op_blocks"
        mem = m.group(4)
        ow = OWNER.get(mem)
        if ow is None:
            continue
        new_t = resolve_target(tgt, ow)
        if new_t != tgt:
            s = m.start()
            e = m.start(4) - 1
            while src[e] != ".":
                e -= 1
            edits.append((s, e, 'load("%s%s.gd")' % (BLK, new_t)))
            rep["ext"][rel] += 1
    if binds:
        toks = tokens(src)
        for i, (a, b, t, k) in enumerate(toks):
            if k != "id" or t not in binds:
                continue
            p = prev_sig(toks, i)
            if p >= 0 and toks[p][2] == "." and not (p > 0 and toks[p - 1][2] in ("pv", "self")):
                # pv._sey 之类：只认 binds 里记的末段名，前面是 pv / self 的也算
                if not (p > 0 and toks[p - 1][3] == "id"):
                    continue
            d = next_sig(toks, i)
            if d >= len(toks) or toks[d][2] != ".":
                continue
            jm = next_sig(toks, d)
            mem = toks[jm][2]
            ow = OWNER.get(mem)
            if ow is None:
                continue
            tgt = binds[t]
            new_t = resolve_target(tgt, ow)
            start = a
            if p >= 0 and toks[p][2] == "." and p > 0 and toks[p - 1][3] == "id":
                start = toks[p - 1][0]
            if t in pre:
                if ow in COMMON:
                    continue   # 绑定改指 ob_hw，公用成员照旧
                edits.append((start, toks[d][0], '%s._S(&"%s")' % (hub or t, ow)))
                rep["ext"][rel] += 1
                continue
            if new_t == tgt:
                continue
            if new_t == TAIL and tgt == "op_blocks":
                continue
            edits.append((start, toks[d][0], seg_ref(new_t, in_chain)))
            rep["ext"][rel] += 1
    out = apply_edits(src, edits)
    out = out.replace('load("res://scripts/characters/op_blocks.gd")', 'load("%s%s.gd")' % (BLK, TAIL))
    out = re.sub(r'preload\("res://scripts/characters/blocks/seg_\w+\.gd"\)', 'preload("%s%s.gd")' % (BLK, TAIL), out)
    return out


def resolve_target(tgt, ow):
    """X 指 tgt、成员定义在 ow：拆完后该通过哪个文件取"""
    if ow in COMMON:
        if tgt == "op_blocks":
            return TAIL
        if tgt in SEGS:
            return tgt          # seg 继承 ob_hw
        if CHAIN.index(ow) <= CHAIN.index(tgt):
            return tgt
        return TAIL
    # 成员在 seg
    if tgt == ow:
        return tgt
    return ow


def apply_edits(src, edits):
    edits.sort(key=lambda e: e[0])
    out = []
    pos = 0
    for a, b, new in edits:
        if a < pos:
            continue
        out.append(src[pos:a])
        out.append(new)
        pos = b
    out.append(src[pos:])
    return "".join(out)


def main():
    apply = "--apply" in sys.argv
    rep = collections.defaultdict(lambda: collections.Counter())
    rep["ambiguous"] = []
    rep["unknown_F"] = []
    if DUP:
        print("同名定义：", DUP)
    results = {}
    for c in CHAIN:
        p = path_of(c)
        src = open(p, encoding="utf8").read()
        new = rewrite_chain_file(c, src, rep)
        if c in SEGS:
            new = re.sub(r'^extends\s+"res://scripts/characters/blocks/\w+\.gd"', 'extends "%s%s.gd"' % (BLK, TAIL), new, count=1, flags=re.M)
        results[p] = new
    for f in glob.glob(os.path.join(GAME, "**", "*.gd"), recursive=True):
        rel = os.path.relpath(f, GAME).replace(os.sep, "/")
        if rel.startswith("scripts/characters/blocks/") and os.path.basename(f)[:-3] in CHAIN:
            continue
        src = open(f, encoding="utf8").read()
        if "characters/blocks/" not in src and "op_blocks" not in src:
            continue
        new = rewrite_other_file(rel, src, rep)
        if new != src:
            results[f] = new
    for k in ("F_seg", "F_common_seg", "F_common_ob", "bare_cross", "ext"):
        print(k, sum(rep[k].values()), dict(rep[k].most_common(40)))
    print("ambiguous", rep["ambiguous"])
    print("unknown_F", rep["unknown_F"])
    if apply:
        n = 0
        for p, new in results.items():
            old = open(p, encoding="utf8").read()
            if old != new:
                with open(p, "w", encoding="utf8", newline="") as fh:
                    fh.write(new)
                n += 1
        print("写了 %d 个文件" % n)


if __name__ == "__main__":
    main()
