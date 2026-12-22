#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""写死的音名有没有声音（docs/449 §5）：Sfx.play("名字") 遇到没有的名字直接不响、也不报错，
危机合约狙击手的 "shot" 就这样一直没声。本检查扫 game/scripts 和 game/themes 里 Sfx.play( / Sfx.play_at( 第一个参数写死的名字
（含同一个文件里 const 起的名字；拿 /root/Sfx 存成 sfx、rsfx、sx 这类局部变量再调的也算；和别的字符串拼起来的不算），两种情况报错：
  - game/audio/sfx 里没有这个文件，也不在 sfx.gd 的 ALT（缺文件借近似音）里；
  - 有文件，但不在开局预载（NAMES / OP_SFX），也没有任何地方 ensure 过它。

用法：python tools/sfx_name_lint.py（不开 Godot，<1 秒；退出码 1 = 有问题）
"""
import glob, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CALL = re.compile(r"\b(?:\w*[sS]fx\w*|sx)\.play(?:_at)?\(")
JOIN = re.compile(r'"[^"]*"\s*\+|\+\s*"[^"]*"')   # 拼出来的名字（"boss_" + k）只写了一半，核不了
STR = re.compile(r'"([^"]+)"')
CMP = re.compile(r'(?:==|!=)\s*"[^"]*"|"[^"]*"\s*(?:==|!=)|\.get\([^)]*\)|\[[^\]]*\]')   # 条件里比较的字符串、查表的键不是音名
CONST = re.compile(r'^const (\w+) := "([^"]+)"', re.M)


def _first_arg(s):
    """从左括号后面取第一个参数（括号配平）"""
    d = 0
    for i, ch in enumerate(s):
        if ch in "([{":
            d += 1
        elif ch in ")]}":
            if d == 0:
                return s[:i]
            d -= 1
        elif ch == "," and d == 0:
            return s[:i]
    return s


def _list(src, name):
    m = re.search(r"const %s := \[(.*?)\]" % name, src, re.S)
    return set(STR.findall(m.group(1))) if m else set()


def check(root=ROOT):
    scr = os.path.join(root, "game", "scripts")
    src = open(os.path.join(scr, "sfx.gd"), encoding="utf-8").read()
    alt = dict(re.findall(r'"(\w+)": \["(\w+)"', re.search(r"const ALT := \{(.*?)\}\n", src, re.S).group(1)))
    ops = set()
    for oid, kinds in re.findall(r'"(\w+)": \[([^\]]*)\]', re.search(r"const OP_SFX := \{(.*?)\n\}", src, re.S).group(1)):
        ops |= {"op_%s_%s" % (oid, k) for k in STR.findall(kinds)}
    files = {os.path.splitext(os.path.basename(p))[0] for p in glob.glob(os.path.join(root, "game", "audio", "sfx", "*.wav"))}
    preload = _list(src, "NAMES") | ops
    errs, n, late, ens = [], 0, {}, ""
    for p in sorted(glob.glob(os.path.join(scr, "**", "*.gd"), recursive=True) + glob.glob(os.path.join(root, "game", "themes", "**", "*.gd"), recursive=True)):
        txt = open(p, encoding="utf-8").read()
        consts = dict(CONST.findall(txt))
        for i, ln in enumerate(txt.splitlines(), 1):
            ln = ln.split("#", 1)[0]
            if "ensure(" in ln:
                ens += ln + "\n" + " ".join('"%s"' % v for k, v in consts.items() if re.search(r"\b%s\b" % k, ln)) + "\n"
            for m in CALL.finditer(ln):
                a = _first_arg(ln[m.end():])
                names = STR.findall(JOIN.sub("", CMP.sub("", a)))
                if a.strip() in consts:
                    names = [consts[a.strip()]]
                for q in names:
                    if "%" in q:
                        continue
                    n += 1
                    at = "%s:%d" % (os.path.relpath(p, os.path.join(root, "game")).replace("\\", "/"), i)
                    if q not in files and alt.get(q) not in files:
                        errs.append("%s 音效「%s」没有 audio/sfx/%s.wav，放不出声" % (at, q, q))
                    elif q not in preload and q not in alt:
                        late.setdefault(q, at)
    for q, at in late.items():
        if '"%s"' % q not in ens and not q.startswith("hh_"):   # hh_ 开头的 play 自己会 ensure
            errs.append("%s 音效「%s」有文件，但不在开局预载表、也没有 ensure，放不出声" % (at, q))
    return errs, "写死的音名 %d 处，%d 处放不出声" % (n, len(errs))


if __name__ == "__main__":
    es, det = check()
    print(det)
    for e in es:
        print("  " + e)
    sys.exit(1 if es else 0)
