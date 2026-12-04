"""docs/415 第 5 步：把 run/ult_moves_b.gd / ult_moves_c.gd 里各人的终结技段拆到 run/ult_op/<id>.gd（每人一个，extends 原文件），
原文件只留公用（分派 / 瞄准 / 伤害 / 共用画法 / 被两人以上用到的函数与常量）。

  python tools/ult_split.py            # 只打印计划（每人分到哪些定义、公用留下哪些）
  python tools/ult_split.py --apply

规则：
  - 顶层定义 = 函数 / 常量 / static var，连同紧挨在前面的注释行（# 或 ##，中间没有空行）；
  - 各人的种子 = start / step 分派里写到的函数；从种子沿「本文件内的名字引用」走到的定义归这个人；
  - 公用 = 分派 / 瞄准等入口（handles / aim_kind / aim_r / start / step）及它们引用到的，加上被两人以上走到的，再加上公用引用到的（闭包）；
  - static var 一律留公用（脚本带 static var 会一直留在 GDScriptCache，docs/415 §2.3）；
  - 各人文件 extends 原文件，所以各人函数里不加前缀调公用照旧成立；公用里的 start / step 分派改成 `_OP("<id>").<函数>`。
挪动不改函数体。
"""
import os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RUN = os.path.join(ROOT, "game", "scripts", "run")
OPDIR = os.path.join(RUN, "ult_op")
RES = "res://scripts/run/"

ENTRY_DEF = ["handles", "aim_kind", "aim_r", "start", "step"]
SEEDS = {
    "ult_moves_b": {"skadi": ["_sd_start", "_sd_step"], "gladiia": ["_gl_start", "_gl_step"], "angelina": ["_an_start", "_an_step"],
                    "eyjafjalla": ["_ey_start", "_ey_step"], "wisadel": ["_wd_start", "_wd_step"],
                    "specter_unchained": ["_su_start", "_su_step"], "mizuki": ["_mz_start", "_mz_step"]},
    "ult_moves_c": {"saria": ["_sa_start", "_sa_step"], "suzuran": ["_su_start", "_su_step"], "logos": ["_lo_start", "_lo_step"],
                    "hoshiguma": ["_ho_start", "_ho_step"], "siege": ["_sg_start", "_sg_step"],
                    "irene": ["_irv_start", "_irv_step", "_ir_start", "_ir_step"], "lappland": ["_la_start", "_la_step"],
                    "lumen": ["_lu_start", "_lu_step"]},
    # 第 5 步补（协调人 12-02）：ult_moves.gd 自己的 5 人
    "ult_moves": {"texas": ["_tx_start", "_tx_step"], "exusiai": ["_ex_start", "_ex_step"], "skalter": ["_sk_start", "_sk_step"],
                  "kaltsit": ["_ka_start", "_ka_step"], "ulpianus": ["_ul_start", "_ul_step"]},
}
## 各文件被外部调用的入口（ult.gd / ult_aim 经 Moves.* 调）
ENTRY_OF = {"ult_moves": ["aim_kind", "aim_r", "start", "step", "start_cult", "step_cult", "tick_bg"]}
DEF_RE = re.compile(r"^(?:static\s+func|func|const|static\s+var|var)\s+([A-Za-z_]\w*)")


def parse(src):
    """返回 (头部行, 定义块列表 [(名字, 行列表)])；头部 = 第一个函数之前的全部（extends / 文件说明 / 开头的常量）"""
    L = src.split("\n")
    first = next(i for i, l in enumerate(L) if re.match(r"^(?:static\s+)?func\s", l))
    # 头部止于第一个函数前那段紧挨的注释
    h = first
    while h > 0 and L[h - 1].startswith("#"):
        h -= 1
    head = L[:h]
    blocks = []
    i = h
    n = len(L)
    while i < n:
        # 收集注释 + 定义
        j = i
        while j < n and L[j] == "":
            j += 1
        if j >= n:
            break
        k = j
        while k < n and L[k].startswith("#"):
            k += 1
        if k >= n:
            blocks.append((None, L[j:n]))
            break
        if L[k] == "":
            # 独立注释段（节标题），后面空一行：当成无名块，跟下一个定义走
            blocks.append((None, L[j:k]))
            i = k
            continue
        m = DEF_RE.match(L[k])
        assert m, "第 %d 行不是定义：%r" % (k + 1, L[k])
        e = k + 1
        if re.match(r"^(?:static\s+)?func\s", L[k]):
            while e < n and (L[e] == "" or L[e][0] in "\t "):
                e += 1
            while L[e - 1] == "":
                e -= 1
        else:
            depth = sum(L[k].count(c) for c in "[{(") - sum(L[k].count(c) for c in "]})")
            while depth > 0 and e < n:
                depth += sum(L[e].count(c) for c in "[{(") - sum(L[e].count(c) for c in "]})")
                e += 1
        blocks.append((m.group(1), L[j:e]))
        i = e
    return head, blocks


def refs(lines):
    s = "\n".join(lines)
    s = re.sub(r'"(?:[^"\\\n]|\\.)*"', '""', s)
    s = re.sub(r"#[^\n]*", "", s)
    return set(re.findall(r"(?<![.\w])([A-Za-z_]\w*)", s))


def plan(base):
    path = os.path.join(RUN, base + ".gd")
    src = open(path, encoding="utf8").read()
    head, blocks = parse(src)
    names = {nm for nm, _ in blocks if nm}
    dup = [nm for nm in names if sum(1 for b, _ in blocks if b == nm) > 1]
    assert not dup, dup
    body = {nm: ls for nm, ls in blocks if nm}
    g = {nm: (refs(ls[[i for i, l in enumerate(ls) if not l.startswith("#")][0] + 1:]) & names) - {nm} for nm, ls in body.items()}

    def closure(seeds):
        seen, st = set(), list(seeds)
        while st:
            x = st.pop()
            if x in seen:
                continue
            seen.add(x)
            st.extend(g.get(x, ()))
        return seen

    ENTRY = ENTRY_OF.get(base, ENTRY_DEF)
    head_refs = refs(head) & names
    seed_all = {x for s in SEEDS[base].values() for x in s}
    for e in ("start", "step"):
        g[e] = g[e] - seed_all   # 分派边：改成 _OP 后公用不再直接引用种子
    reach = {op: closure(s) - set(ENTRY) for op, s in SEEDS[base].items()}
    cnt = {}
    for op, r in reach.items():
        for x in r:
            cnt[x] = cnt.get(x, 0) + 1
    # 入口引用到的（不经分派）：入口函数体里除了分派到种子之外的名字
    entry_refs = set()
    for e in ENTRY:
        entry_refs |= g.get(e, set()) - seed_all
    common = set(ENTRY) | head_refs | entry_refs | {x for x, c in cnt.items() if c > 1}
    common |= {nm for nm in names if body[nm][-1].startswith("static var") or any(l.startswith("static var") for l in body[nm])}
    common = closure(common)
    # 种子本身不能进公用（否则分派还得改）——出现就报
    bad = seed_all & common
    assert not bad, "种子被公用引用：%s" % bad
    own = {}
    for op, r in reach.items():
        for x in r - common:
            own[x] = op
    left = names - common - set(own)
    return path, head, blocks, common, own, left


def main():
    apply = "--apply" in sys.argv
    only = [a[7:] for a in sys.argv[1:] if a.startswith("--base=")]   # 只拆这几个文件（已拆过的别再跑）
    for base in (only or SEEDS):
        path, head, blocks, common, own, left = plan(base)
        print("== %s：公用 %d 个定义，各人 %d，没人用到 %d" % (base, len(common), len(own), len(left)))
        if left:
            print("   没人走到（留公用）：", ", ".join(sorted(left)))
        per = {}
        for nm, op in own.items():
            per.setdefault(op, []).append(nm)
        for op in SEEDS[base]:
            ks = sorted(per.get(op, []))
            sz = sum(len("\n".join(ls)) for nm, ls in blocks if nm in ks)
            print("   %-18s %3d 个定义 %6.1f KB" % (op, len(ks), sz / 1024))
        csz = len("\n".join(head)) + sum(len("\n".join(ls)) for nm, ls in blocks if nm not in own)
        print("   公用留 %.1f KB" % (csz / 1024))
        if not apply:
            continue
        os.makedirs(OPDIR, exist_ok=True)
        # 各人文件：按原顺序；无名块（节标题）跟着下一个定义走
        out = {op: [] for op in SEEDS[base]}
        keep = []
        pend = []
        for nm, ls in blocks:
            if nm is None:
                pend.append(ls)
                continue
            dst = out[own[nm]] if nm in own else keep
            for p in pend:
                dst.append(p)
            pend = []
            dst.append(ls)
        keep.extend(pend)
        for op, bl in out.items():
            txt = ["## docs/415 第 5 步：%s 的终结技招式（由 %s.gd 拆出，按编队运行时读；公用函数 / 常量在父脚本里，不加前缀直接用）" % (op, base),
                   'extends "%s%s.gd"' % (RES, base)]
            for ls in bl:
                txt.append("")
                txt.append("")
                txt.extend(ls)
            open(os.path.join(OPDIR, op + ".gd"), "w", encoding="utf8", newline="").write("\n".join(txt) + "\n")
        # 公用：分派改 _OP
        src_lines = list(head)
        for ls in keep:
            src_lines.append("")
            src_lines.append("")
            src_lines.extend(ls)
        s = "\n".join(src_lines).rstrip("\n") + "\n"
        seed_op = {f: op for op, fs in SEEDS[base].items() for f in fs}
        for e in ("start", "step"):
            m = re.search(r"(?m)^static func %s\(.*\n(?:(?:\t.*|)\n)*?(?=\n*(?:static func|#|const|$))" % e, s)
            blk = m.group(0)
            nb = blk
            for f, op in seed_op.items():
                nb = re.sub(r"(?<![.\w])%s\(" % re.escape(f), '_OP("%s").%s(' % (op, f), nb)
            s = s.replace(blk, nb)
        s = s.rstrip("\n") + "\n\n\n" + OP_LOADER + "\n"
        open(path, "w", encoding="utf8", newline="").write(s)
        print("   写了 %s 与 %d 个 ult_op 文件" % (os.path.relpath(path, ROOT), len(out)))


OP_LOADER = '''# ================================================================ docs/415 第 5 步：各人招式按编队运行时读
## 各人文件 run/ult_op/<id>.gd（extends 本文件）。载入页 / 招募卡预读 / 入队经 fx_pxplane.px_warm → ult_ops.warm 先读，这里兜底同步读；跨局经 px_release → ult_ops.release 放掉编队外的
const UltOp = preload("res://scripts/run/ult_ops.gd")
static func _OP(id: String) -> GDScript:
	return UltOp.get_op(id)'''


if __name__ == "__main__":
    main()
