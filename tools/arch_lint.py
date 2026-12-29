# -*- coding: utf-8 -*-
"""arch_lint.py — 代码结构检查（docs/465 第一步，规矩写在 docs/spec/code.md）。只读、纯标准库、不开 Godot、几秒跑完。

七样：
  接线      调别的模块的函数 / 变量，那边必须真有；代码里「先问有没有」的名字，全仓至少有一处定义
  旋钮      开关在代码里的缺省要和 balance.json 同向；同一个旋钮在几处读，缺省要一样
  敌人字段  给敌人字典加新字段，要在 tools/enemy_fields.json 写一句意思；读了却没人写过的，多半是名字拼错
  只减不增  外面直接用别的脚本带下划线的成员、公共代码里写死的怪物编号、game.gd 的变量、超过 1500 行的文件
  互相抓着  把自己交给另一个对象存着，对方要用弱引用；不然两个都收不掉，每局留一份在内存里
  主题隔开  一个主题目录不许指着另一个主题的目录（单主题出包会把别的主题删掉）
  画面写规则  画面代码不许写规则要读的字段（开不开画面，同一个种子会打出不同结果）

旧账记在 tools/arch_lint_baseline.json，在里面的不算错；新冒出来的就失败。
用法：
  python tools/arch_lint.py                     只报新问题（有 = 退出码 1）
  python tools/arch_lint.py --list [哪一样]      连旧账一起列
  python tools/arch_lint.py --field <名字>       这个敌人字段谁写、谁读；加 --mean "意思" 就是登记它
  python tools/arch_lint.py --update-baseline   旧账少了：划掉修好的，数字调低（只会变严，新问题不收）
  python tools/arch_lint.py --accept "原因"      确实要新增：连原因一起记进基线（会出现在提交的改动里，给合入的人看）
  python tools/arch_lint.py --selftest          在内存里各塞一处错，看七样是不是都报得出来
"""
import argparse
import bisect
import collections
import json
import os
import re
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
BASELINE = os.path.join(HERE, "arch_lint_baseline.json")
FIELDS = os.path.join(HERE, "enemy_fields.json")
ENGINE = os.path.join(HERE, "arch_engine_members.json")
ENGINE_BASES = ["RefCounted", "Node2D", "Control", "CanvasLayer", "Texture2D", "SubViewport", "GDScript"]   # 本仓库脚本继承的引擎类
GAME = "scripts/game.gd"
SPAWNER = "scripts/run/spawner.gd"
OPS = "scripts/characters/data_operator.gd"
BIG = 1500
SECS = ["接线", "旋钮", "敌人字段", "只减不增", "互相抓着", "主题隔开", "画面写规则"]

# ---------------------------------------------------------------- 读代码
TOK = re.compile(r'"""(?:\\.|[^\\])*?"""|"(?:\\.|[^"\\\n])*"|\'(?:\\.|[^\'\\\n])*\'|#[^\n]*', re.S)
DEF = re.compile(r"^(?:@\w+(?:\([^)\n]*\))?\s+)*(?:static\s+)?(var|const|func|signal|enum|class)\s+(\w+)", re.M)
ENUM = re.compile(r"^enum\b\s*\w*\s*\{([^}]*)\}", re.M)
EXT = re.compile(r'^extends\s+(?:"res://([^"]+)"|(\w+))', re.M)
FUNC = re.compile(r"^(?:static\s+)?func\s+(\w+)\s*\(([^\n]*)", re.M)
SCRIPT = r'(?:preload|load)\(\s*"res://([^"]+\.gd)"\s*\)'
THEMED = re.compile(r'(?:ThemePack\.make_module\(\s*\w+\s*,|mech_by_id\.get\()\s*"(\w+)"\s*(.)')
DEV = re.compile(r"run/(autotest|auto_play|motion_shot|outwin_probe|ult_bench|boss_bench)\.gd$|core/(bot|god_suite|heap_probe|frame_rec)\.gd$|ak_mock\.gd$")   # 只在测试时跑


class Src:
    """全部 GDScript：raw 原文、code 去注释、st 再把字符串掏空（三份行号一致）"""

    def __init__(self, root=ROOT, patch=None):
        self.g = os.path.join(root, "game")
        self.raw, self.code, self.st, self.other = {}, {}, {}, {}
        for sub in ("scripts", "themes"):
            for d, _, ff in os.walk(os.path.join(self.g, sub)):
                for f in ff:
                    p = os.path.join(d, f)
                    r = os.path.relpath(p, self.g).replace("\\", "/")
                    if f.endswith(".gd"):
                        self.raw[r] = open(p, encoding="utf-8-sig", errors="replace").read().replace("\r\n", "\n")
                    elif sub == "themes" and f.endswith((".json", ".tscn", ".tres")):
                        self.other[r] = p
        for r, add in (patch or {}).items():
            self.raw[r] = self.raw.get(r, "") + add
        for r, s in self.raw.items():
            self.code[r] = TOK.sub(lambda m: "" if m.group(0)[0] == "#" else m.group(0), s)
            self.st[r] = TOK.sub(lambda m: "" if m.group(0)[0] == "#" else '""' + "\n" * m.group(0).count("\n"), s)
        self.files = sorted(self.raw)
        self.ext, self.own, self._mem, self._typ, self._nl, self._part = {}, {}, {}, {}, {}, {}
        for r in self.files:
            m = EXT.search(self.code[r])
            self.ext[r] = (m.group(1) or m.group(2)) if m else "RefCounted"
            mem = {x.group(2): x.group(1) for x in DEF.finditer(self.st[r])}
            for x in ENUM.finditer(self.st[r]):
                for y in re.findall(r"(\w+)\s*(?:=[^,}]*)?(?:,|$)", x.group(1)):
                    mem[y] = "const"
            self.own[r] = mem
        self.themed = {}   # 主题模块名 / 机制名 -> 脚本（几个主题各有一份的记成空）
        for r, p in self.other.items():
            if re.fullmatch(r"themes/\w+/theme\.json", r):
                d = json.load(open(p, encoding="utf-8"))
                for k, v in list(d.get("modules", {}).items()) + [(x["id"], x["script"]) for x in d.get("mechanics", [])]:
                    k = ("m " if isinstance(d.get("modules", {}).get(k), str) and d["modules"][k] == v else "k ") + k
                    self.themed[k] = "" if k in self.themed else str(v).replace("res://", "")
        self.classes = {}
        for r in self.files:
            m = re.search(r"^class_name\s+(\w+)", self.st[r], re.M)
            if m:
                self.classes[m.group(1)] = r

    def line(self, r, pos, src="code"):
        k = (r, src)
        if k not in self._nl:
            self._nl[k] = [m.start() for m in re.finditer("\n", getattr(self, src)[r])]
        return bisect.bisect_left(self._nl[k], pos) + 1

    def base(self, r):
        """最底下继承的引擎类"""
        for _ in range(20):
            e = self.ext.get(r, "RefCounted")
            if e in self.classes:
                e = self.classes[e]
            if e not in self.raw:
                return e
            r = e
        return "RefCounted"

    def parents(self, r):
        out = []
        for _ in range(20):
            e = self.ext.get(r)
            e = self.classes.get(e, e)
            if e not in self.raw:
                break
            out.append(e)
            r = e
        return out

    def members(self, r):
        if r not in self._mem:
            d = {}
            for p in [r] + self.parents(r):
                for k, v in self.own[p].items():
                    d.setdefault(k, v)
            self._mem[r] = d
        return self._mem[r]

    def funcs(self, r):
        """[(名字, 参数, 起, 止)]，位置对应 st"""
        t = self.st[r]
        ms = list(FUNC.finditer(t))
        cut = [m.start() for m in ms] + [len(t)]
        return [(m.group(1), m.group(2), m.start(), cut[i + 1]) for i, m in enumerate(ms)]

    def consts(self, r):
        """名字 -> 脚本：const / static var X = preload("….gd")，含父类里的"""
        out = {}
        for p in [r] + self.parents(r):
            for m in re.finditer(r'^(?:static\s+)?(?:const|var)\s+(\w+)[^=\n]*=\s*' + SCRIPT + r"[ \t]*$", self.code[p], re.M):
                if m.group(2) in self.raw:
                    out.setdefault(m.group(1), m.group(2))
        return out

    def part_of(self, r):
        """每个函数的第一个参数都写明是同一个脚本 → 那个脚本，否则 None"""
        if r not in self._part:
            con = self.consts(r)
            ts = {con.get((re.match(r"\s*\w+\s*:\s*(\w+)", a) or [0, ""])[1]) for _, a, _, _ in self.funcs(r)}
            self._part[r] = ts.pop() if len(ts) == 1 else None
        return self._part[r]

    def types(self, r):
        """成员变量 -> 它装的是哪个脚本的对象（写了类型的、只由一种 .new() 建的、game.gd 里用到才建的）"""
        if r in self._typ:
            return self._typ[r]
        self._typ[r] = {}
        out = {}
        for p in reversed(self.parents(r)):
            out.update(self.types(p))
        con = self.consts(r)
        src = self.code[r]
        names = {k for k, v in self.own[r].items() if v == "var"}

        def new_of(expr):
            m = re.match(SCRIPT + r"\.new\(", expr)
            if m:
                return m.group(1)
            m = THEMED.match(expr)   # 主题清单里登记的模块 / 机制：只有一个主题有、又没写后备的，就是它
            if m:
                return self.themed.get(("m " if expr[0] == "T" else "k ") + m.group(1), "") if m.group(2) == ")" else ""
            m = re.match(r"(\w+)\.new\(", expr)
            return con.get(m.group(1), self.classes.get(m.group(1))) if m else None
        seen = collections.defaultdict(set)
        for m in re.finditer(r"^(?:@[^\n]*?[ \t])?(?:static[ \t]+)?var[ \t]+(\w+)[ \t]*(?::[ \t]*(\w+))?[ \t]*:?=?[ \t]*([^\n]*)", src, re.M):
            n, ann, val = m.groups()
            t = con.get(ann) or self.classes.get(ann) if ann else None
            t = t or new_of(val)
            if t:
                seen[n].add(t)
        for m in re.finditer(r"^[ \t]+(?:self\.)?(\w+)\s*=\s*([^\n]+)", src, re.M):
            if m.group(1) in names:
                t = new_of(m.group(2))
                if t:
                    seen[m.group(1)].add(t)
        for m in re.finditer(r'^var (\w+):[^\n]*\n\tget:\n(?:[^\n]*\n){1,2}?\t+_lz_\w+ = load\("res://([^"]+)"\)', src, re.M):
            seen[m.group(1)].add(m.group(2))
        for n, ts in seen.items():
            if len(ts) == 1:
                t = ts.pop()
                if t in self.raw:
                    out[n] = t
        if r == GAME:
            out["ch"] = OPS   # 开局干员：squad.add() 建的，类型写的是 RefCounted
        self._typ[r] = out
        return out


def is_draw(r):
    """画面和界面"""
    return r.startswith(("scripts/render/", "scripts/screens/")) or "/ui/" in r or paints_world(r)


def is_rule(r):
    return not is_draw(r) and not DEV.search(r) and not re.search(r"scripts/(run/(enemy_demo|demo|telemetry|perf\w*|gallery_progress)|core/perf\w*|\w+)\.gd$", r) \
        or r in ("scripts/boss_ai.gd", "scripts/relic_fx.gd", "scripts/endings.gd", GAME)


# ---------------------------------------------------------------- 一、接线
def engine_names(S, r, _c={}):
    """脚本 r 从引擎类继承来的成员名（tools/arch_engine_members.json，引擎自己导出的），加上脚本对象自带的 new / resource_path …"""
    b = S.base(r)
    if b not in _c:
        if not _c.get("*"):
            _c["*"] = json.load(open(ENGINE, encoding="utf-8"))["classes"]
        out, k = set(), b if b in _c["*"] else "RefCounted"
        for k in (k, "GDScript"):
            while k:
                out |= set(_c["*"][k]["names"].split())
                k = _c["*"][k]["extends"]
        _c[b] = out
    return _c[b]


def dump_engine(api):
    """引擎升级后重做名单：Godot --headless --dump-extension-api 得到 extension_api.json，再 python tools/arch_lint.py --engine 那个文件"""
    d = json.load(open(api, encoding="utf-8"))
    cls = {c["name"]: c for c in d["classes"]}
    need = set()
    for w in ENGINE_BASES:
        while w:
            need.add(w)
            w = cls[w].get("inherits")
    rows = []
    for n in sorted(need):
        c = cls[n]
        nm = {m["name"] for k in ("methods", "properties", "signals", "constants", "enums") for m in c.get(k, [])} | {v["name"] for e in c.get("enums", []) for v in e["values"]}
        rows.append('  %s: %s' % (json.dumps(n), json.dumps({"extends": c.get("inherits", ""), "names": " ".join(sorted(x for x in nm if "/" not in x))}, ensure_ascii=False)))
    with open(ENGINE, "w", encoding="utf-8", newline="\n") as f:
        f.write('{\n "_doc": %s,\n "engine": %s,\n "classes": {\n%s\n }\n}\n' % (json.dumps("tools/arch_lint.py 用：引擎类自带的成员名，免得把 queue_redraw 这类当成没定义。重做办法见 arch_lint.py 的 dump_engine", ensure_ascii=False),
                json.dumps(d["header"]["version_full_name"]), ",\n".join(rows)))
    print("写好 %s：%d 个类" % (os.path.relpath(ENGINE, ROOT), len(rows)))


CHAIN = re.compile(r"(?<![\w.])([A-Za-z_]\w*)((?:\.[A-Za-z_]\w*)+)(\s*\()?")
ALIAS = re.compile(r"(?<![\w.])var\s+(\w+)\s*(?::\s*(\w+))?\s*:?=\s*([\w.]+)[ \t]*$", re.M)
ALIAS_NEW = re.compile(r"(?<![\w.])var\s+(\w+)\s*(?::\s*\w+)?\s*:?=\s*(?:" + SCRIPT + r"|(\w+))(\.new\(|[ \t]*$)", re.M)


def scan_calls(S):
    """→ (对不上的 [(脚本, 目标脚本, 名字, 行)], 外面用下划线成员的 [(脚本, 目标脚本, 名字, 行)], 查过几处)"""
    bad, priv, n = [], [], 0
    for r in S.files:
        st, code = S.st[r], S.code[r]
        typ, con = S.types(r), S.consts(r)
        ismod = S.own[r].get("g") or any(S.own[p].get("g") for p in S.parents(r))
        spans = [("", "", 0, len(st))] if not FUNC.search(st) else [("", "", 0, FUNC.search(st).start())] + S.funcs(r)
        up = set(S.parents(r)) | {r}
        cl = code.split("\n")
        for _, args, a, b in spans:
            body = st[a:b]
            loc, dead = {}, set()
            for m in re.finditer(r"(?<![\w.])var\s+(\w+)\b|(?<![\w.])for\s+(\w+)\b", body):   # 局部变量盖住同名成员
                dead.add(m.group(1) or m.group(2))
            for m in re.finditer(r"(\w+)\s*(?::\s*(\w+))?\s*(?:=[^,)]*)?(?=[,)])", args.split(")")[0] + ")"):
                t = con.get(m.group(2)) or S.classes.get(m.group(2)) if m.group(2) else None
                loc[m.group(1)] = t if t else (GAME if m.group(1) in ("g", "game", "_g") and not m.group(2) else None)
            cand = collections.defaultdict(list)
            for m in ALIAS.finditer(body):
                cand[m.group(1)].append(_walk(S, r, typ, m.group(3).split(".")))
            l0 = S.line(r, a, "st")
            for m in ALIAS_NEW.finditer("\n".join(cl[l0 - 1:l0 - 1 + body.count("\n") + 1])):
                t = con.get(m.group(3), S.classes.get(m.group(3))) if m.group(3) else m.group(2)
                if t:
                    cand[m.group(1)].append(t)
            multi = collections.Counter(m.group(1) for m in re.finditer(r"(?<![\w.])var\s+(\w+)", body))
            for k, ts in cand.items():
                if len(set(ts)) == 1 and multi[k] == len(ts) and ts[0] in S.raw:   # 同名声明了几次也行，只要每次都是同一个脚本
                    loc[k] = ts[0]
            for m in CHAIN.finditer(body):
                root, names = m.group(1), m.group(2)[1:].split(".")
                if root in loc:
                    cur = loc[root]
                elif root in dead:
                    continue
                elif root == "self":
                    cur = r
                elif root in ("g", "game", "_g") and (ismod or root in S.members(r)) and root not in typ:
                    cur = GAME if ismod else None
                elif root in typ:
                    cur = typ[root]
                elif r == GAME and root in S.types(GAME):
                    cur = S.types(GAME)[root]
                else:
                    continue
                for i, nm in enumerate(names):
                    if cur is None or cur not in S.raw:
                        break
                    mem = S.members(cur)
                    n += 1
                    if nm not in mem:
                        if nm not in engine_names(S, cur):
                            bad.append((r, cur, nm, S.line(r, a + m.start(), "st")))
                        break
                    if nm.startswith("_") and not _family(S, r, cur, up):
                        priv.append((r, cur, nm, S.line(r, a + m.start(), "st")))
                    cur = S.types(cur).get(nm) if mem[nm] == "var" else None
        for m in re.finditer(SCRIPT + r"(?:\.new\([^()\n]*\))?\.(\w+)", code):   # load("….gd").名字
            t, nm = m.group(1), m.group(2)
            if t in S.raw:
                n += 1
                if nm not in S.members(t) and nm not in engine_names(S, t):
                    bad.append((r, t, nm, S.line(r, m.start())))
                elif nm.startswith("_") and nm in S.members(t) and not _family(S, r, t, up):
                    priv.append((r, t, nm, S.line(r, m.start())))
    return bad, priv, n


def _family(S, r, t, up):
    """同一个类拆成几个文件的：父子类；fx_pxplane_sk.gd 这种跟着 fx_pxplane.gd 起名的分块；全是静态函数、第一个参数就是对方的（op_rush.gd）；由对方建出来专给它用的"""
    if t in up or r in S.parents(t) or set(S.parents(t)) & up or S.part_of(r) == t:
        return True
    a, b = r.rsplit("/", 1)[-1][:-3], t.rsplit("/", 1)[-1][:-3]
    return a.startswith(b + "_") or b.startswith(a + "_") or r in S.types(t).values() and t in S.types(r).values()


def _walk(S, r, typ, names):
    cur = GAME if names[0] in ("g", "game", "_g") and names[0] not in typ else (r if names[0] == "self" else typ.get(names[0]))
    for nm in names[1:]:
        if cur is None or cur not in S.raw:
            return None
        cur = S.types(cur).get(nm)
    return cur


ASK_OK = {"is_pixel_opaque", "restart"}   # 引擎别的类才有的（贴图）；g._do_action.call_deferred("restart") 里的是参数不是函数名
ASK = {
    "has_method": re.compile(r'has_method\(\s*&?"(\w+)"'),
    "has_signal": re.compile(r'has_signal\(\s*&?"(\w+)"'),
    "in": re.compile(r'"(\w+)"\s+in\s+(?:g|game|_g|w|o|op|sc|m|mu|mech|foe|scr|s|b)\b(?![\w.\[(])'),
    "call": re.compile(r'(?<![\w.])(?:g|game|_g)(?:\.\w+)*\.(?:call|callv|call_deferred)\(\s*&?"(\w+)"'),   # 只看 g.… 开头的：别的多半是存着匿名函数的变量
    "Callable": re.compile(r'Callable\(\s*[^,()\n]+,\s*&?"(\w+)"'),
}
ASK_IN = re.compile(r'"(\w+)"\s+in\s+((?:g|game|_g)(?:\.\w+)+)(?![\w.\[(])')
ASK_G = re.compile(r'(?<![\w.])(?:g|game|_g)\.(?:get|set)\(\s*&?"(\w+)"')


def scan_asks(S):
    """「先问有没有」：→ [(脚本, 怎么问, 名字, 行)]，名字全仓没有一处定义；另给出问了几处"""
    names = set()
    for r in S.files:
        for m in re.finditer(r"^[ \t]*(?:@\w+(?:\([^)\n]*\))?\s+)*(?:static\s+)?(?:func|var|const|signal|enum|class)\s+(\w+)", S.st[r], re.M):
            names.add(m.group(1))
    gm = S.members(GAME)
    eng = engine_names(S, GAME) | ASK_OK
    bad, n = [], 0
    for r in S.files:
        for k, rx in ASK.items():
            for m in rx.finditer(S.code[r]):
                n += 1
                if m.group(1) not in names and m.group(1) not in eng:
                    bad.append((r, k, m.group(1), S.line(r, m.start())))
        for m in ASK_G.finditer(S.code[r]):
            n += 1
            if m.group(1) not in gm and m.group(1) not in eng:
                bad.append((r, "g.get", m.group(1), S.line(r, m.start())))
        for m in ASK_IN.finditer(S.code[r]):
            t = _walk(S, r, S.types(r), m.group(2).split("."))
            if t in S.raw:   # 认得出是哪个脚本的对象才算（字典、数组里找键的不算）
                n += 1
                if m.group(1) not in S.members(t) and m.group(1) not in names:
                    bad.append((r, "in " + m.group(2), m.group(1), S.line(r, m.start())))
    return bad, n


# ---------------------------------------------------------------- 二、旋钮
KNOB = re.compile(r'"([A-Za-z_]\w*(?:/\w+)+)"\s*,\s*(-?\d+(?:\.\d+)?|true|false)\s*[,)]')
CALLED = re.compile(r"(\w+)\(\s*$")
READERS = {"v", "vi", "base_v", "_bv", "_kv", "wcv"}
WEBKNOB = re.compile(r'(?<!func )(?<!\w)mobile_knob\(\s*"(\w+)"\s*,\s*(-?\d+(?:\.\d+)?)')


def _leaves(d, p="", out=None):
    out = {} if out is None else out
    for k, v in d.items():
        q = p + "/" + k if p else k
        if isinstance(v, dict):
            _leaves(v, q, out)
        elif isinstance(v, (int, float)):
            out[q] = float(v)
    return out


def scan_knobs(S, bal=None):
    """→ (方向相反 {旋钮: (代码缺省, 表里, 脚本, 行)}, 几处缺省不同 {旋钮: {缺省: [脚本:行]}}, 代码缺省值和表里不同的个数, 表里没有的个数)"""
    if bal is None:
        bal = json.load(open(os.path.join(S.g, "data", "balance.json"), encoding="utf-8"))
    leaf = _leaves(bal)
    num = lambda x: float(x == "true") if x in ("true", "false") else float(x)
    use = collections.defaultdict(lambda: collections.defaultdict(list))
    for r in S.files:
        for m in KNOB.finditer(S.code[r]):
            k, d = m.groups()
            fn = CALLED.search(S.code[r], max(0, m.start() - 40), m.start())
            if fn and (k in leaf or fn.group(1) in READERS):
                use[k][num(d)].append("%s:%d" % (r, S.line(r, m.start())))
        for m in WEBKNOB.finditer(S.code[r]):
            use["web/" + m.group(1)][num(m.group(2))].append("%s:%d" % (r, S.line(r, m.start())))
    flip, multi = {}, {}
    for k, ds in use.items():
        if len(ds) > 1:
            multi[k] = ds
        if k in leaf:
            for d, at in ds.items():
                if (d == 0) != (leaf[k] == 0):
                    flip[k] = (d, leaf[k], at[0])
    off = sum(1 for k, ds in use.items() if k in leaf and any(abs(d - leaf[k]) > 1e-9 for d in ds))
    return flip, multi, off, sum(1 for k in use if k not in leaf)


# ---------------------------------------------------------------- 三、敌人字段
DICT = set("get has erase duplicate keys values merge merged size is_empty clear has_all hash find_key append push_back".split())
EF = r'(?<![\w.])(?:%s)(?:\.([A-Za-z_]\w*)(?!\w|\s*\()|\[\s*&?"(\w+)"\s*\])\s*((?:[-+*/%%|&]|\*\*)?=(?!=))?'
EGET = r'(?<![\w.])(?:%s)\.(get|has|erase|get_or_add)\(\s*&?"(\w+)"'
NOT_ENEMY = re.compile(r"scripts/(screens|core|run/(autotest|motion_shot|ult_bench|music\w*|telemetry|build\w*|shop\w*|progression|run_\w+|cards?\w*|skill_link|link\w*))|/ui/|settings|title|gallery|endings|ui_motion|art\.gd|sfx|feedback|pad\.gd|touch")


def _enemy_vars(body, args):
    """这段函数里哪些名字装的是敌人：e（本仓库一律用它叫敌人），加上接住刷怪函数返回值的变量"""
    out = {"e"}
    for m in re.finditer(r"(?<![\w.])var\s+(\w+)\s*(?::\s*\w+)?\s*:?=\s*[\w.]*\b(?:spawn_enemy|new_enemy)\(", body):
        out.add(m.group(1))
    m = re.search(r"(?<![\w.])var\s+e\s*(?::\s*(\w+))?\s*:?=\s*(\{|\[|Vector2|Color|\"|-?\d)", body)
    if m or re.search(r"(?<![\w.])e\s*:\s*(?:InputEvent\w*|float|int|String|Vector2|Color|Node\w*|Control|Array)\b", args):
        out.discard("e")
    return out


def scan_fields(S):
    """→ (出生清单里的名字, {字段: {脚本: [行]}} 谁写, 谁读)"""
    c = S.code[SPAWNER]
    i = c.index('var e := {\n\t\t"id": next_id, "type": type')
    tmpl = set(re.findall(r'"(\w+)"\s*:', c[i:c.index("\n\t}\n", i)]))
    W, R = collections.defaultdict(lambda: collections.defaultdict(list)), collections.defaultdict(lambda: collections.defaultdict(list))
    for r in S.files:
        if NOT_ENEMY.search(r):
            continue
        code, lines = S.code[r], S.code[r].split("\n")
        for _, args, a, b in S.funcs(r):
            l0 = S.line(r, a, "st")
            body = "\n".join(lines[l0 - 1:S.line(r, max(a, b - 1), "st")])
            ev = _enemy_vars(body, args)
            nl = [m.start() for m in re.finditer("\n", body)]
            at = lambda p: l0 + bisect.bisect_left(nl, p)
            if not ev:
                continue
            who = "|".join(sorted(ev))
            for m in re.finditer(EF % who, body):
                k = m.group(1) or m.group(2)
                if m.group(1) and k in DICT:
                    continue
                if m.group(3):
                    W[k][r].append(at(m.start()))
                if m.group(3) != "=":
                    R[k][r].append(at(m.start()))
            for m in re.finditer(EGET % who, body):
                (W if m.group(1) in ("erase", "get_or_add") else R)[m.group(2)][r].append(at(m.start()))
    return tmpl, W, R


def written_keys(S):
    """全仓凡是当键写过的名字（字典字面量、.x = 、["x"] = 、merge 进去的都算）：读到的字段不在里面，就是没人写过"""
    out = set()
    for r in S.files:
        out |= set(re.findall(r'"(\w+)"\s*:', S.code[r]))
        out |= set(re.findall(r'\[\s*&?"(\w+)"\s*\]\s*(?:[-+*/|&]?=)(?!=)', S.code[r]))
        out |= set(re.findall(r"\.(\w+)\s*(?:[-+*/|&]?=)(?!=)", S.st[r]))
        out |= set(re.findall(r'(?:set|get_or_add|set_meta)\(\s*&?"(\w+)"', S.code[r]))
        out |= set(re.findall(r'\b_?\w+\(\s*\w+,\s*&?"(\w+)",', S.code[r]))   # 经帮手函数写的：tell(e, "izu_pops", p)
    for p in S.other.values():
        if p.endswith("enemies.json"):
            out |= set(re.findall(r'"(\w+)"\s*:', open(p, encoding="utf-8").read()))
    return out


def load_fields():
    """→ ({名字: 意思}, {没写意思的旧字段})"""
    if not os.path.exists(FIELDS):
        return {}, set()
    d = json.load(open(FIELDS, encoding="utf-8"))
    return d.get("fields", {}), {x for v in d.get("legacy", {}).values() for x in v.split()}


def save_fields(doc, legacy):
    with open(FIELDS, "w", encoding="utf-8", newline="\n") as f:
        json.dump({"_doc": "敌人字典上的字段（docs/spec/code.md §4）。出生就有的 78 种在 run/spawner.gd new_enemy，不用写在这里。fields = 后来往上加的，写清是什么、谁清掉；legacy = 12-29 立检查时就有、还没写意思的，用到哪个顺手登记哪个：python tools/arch_lint.py --field 名字 --mean \"意思\"",
                   "fields": dict(sorted(doc.items())), "legacy": _letters(legacy)}, f, ensure_ascii=False, indent=1)
        f.write("\n")


def register(k, mean):
    doc, legacy = load_fields()
    doc[k] = mean
    save_fields(doc, legacy - {k})


# ---------------------------------------------------------------- 四、只减不增
WORDY = set("blade lead shadow tracer path husk drone knight tear brood lion will khan caster mother warrior shell".split())   # 也是日常用词：这一行在讲怪物才算
MOBLINE = re.compile(r"\btype\b|spawn|boss|enem|foe", re.I)


def monster_ids(S):
    ids = set()
    for r, p in S.other.items():
        if r.endswith("/data/enemies.json"):
            d = json.load(open(p, encoding="utf-8"))
            ids |= {k for k, v in d.get("enemies", d).items() if isinstance(v, dict)}
    return ids


def scan_monsters(S):
    """公共代码（不含 Boss 自己的脚本）里写死的怪物编号：{脚本: 几处}"""
    ids = monster_ids(S)
    out = collections.Counter()
    for r in S.files:
        if r.startswith("themes/") or "/enemies/bosses/" in r or DEV.search(r):
            continue
        for l in S.code[r].split("\n"):
            if '"' not in l:
                continue
            hit = [x for x in re.findall(r'"(\w+)"', l) if x in ids]
            if hit:
                about = len(set(hit)) > 1 or MOBLINE.search(l)
                out[r] += sum(1 for x in hit if x not in WORDY or about)
    return +out


# ---------------------------------------------------------------- 五、互相抓着
NODES = {"RefCounted", "Resource"}


def scan_holds(S):
    """A（引用计数的脚本）把自己交给 B 存成普通成员，A 又把 B 存着：→ [(A, 行, B, B 里的成员)]"""
    keep = {}
    for r in S.files:   # _init 的第几个参数被存进了哪个普通成员
        m = re.search(r"^func _init\(([^)\n]*)\)[^\n]*\n((?:[ \t]+[^\n]*\n|\n)*)", S.st[r] + "\n", re.M)
        if not m or not m.group(1).strip():
            continue
        ps = [re.split(r"[:=]", x)[0].strip() for x in m.group(1).split(",")]
        for x in re.finditer(r"^\t(?:self\.)?(\w+)\s*=\s*(\w+)[ \t]*$", m.group(2), re.M):
            if x.group(2) in ps and not _weak(S, r, x.group(1)):
                keep.setdefault(r, {})[ps.index(x.group(2))] = x.group(1)
    bad = []
    for r in S.files:
        if S.base(r) not in NODES:
            continue
        con, own = S.consts(r), S.members(r)
        code = S.code[r]
        for m0 in re.finditer(r"\.new\(([^()\n]*)\)", code):
            args = [x.strip() for x in m0.group(1).split(",")]
            if "self" not in args:
                continue
            m = re.compile(r"(?:(?<![\w.])(\w+)|" + SCRIPT + r")$").search(code, code.rfind("\n", 0, m0.start()) + 1, m0.start())
            t = (con.get(m.group(1), S.classes.get(m.group(1))) if m.group(1) else m.group(2)) if m else None
            if t not in S.raw or S.base(t) not in NODES:
                continue
            tt = next((x for x in [t] + S.parents(t) if "_init" in S.own[x]), t)
            kept = keep.get(tt, {}).get(args.index("self"))
            head = code[code.rfind("\n", 0, m.start()) + 1:m.start()]
            stored = re.match(r"^(?:@[^\n]*?\s)?(?:static\s+)?var\s+\w+", head) or \
                (re.match(r"^\s+(?:self\.)?(\w+)\s*=\s*$", head) and re.match(r"^\s+(?:self\.)?(\w+)", head).group(1) in own) or re.search(r"(append|push_back)\(\s*$|\]\s*=\s*$", head)
            if kept and stored:
                bad.append((r, S.line(r, m.start()), t, kept))
        for m in re.finditer(r"(?<![\w.])(\w+)\.(\w+)\s*=\s*self[ \t]*$", S.st[r], re.M):   # 手动写进去的：x.host = self
            t = S.types(r).get(m.group(1))
            if t and S.base(t) in NODES and S.members(t).get(m.group(2)) == "var" and not _weak(S, t, m.group(2)):
                bad.append((r, S.line(r, m.start(), "st"), t, m.group(2)))
    return bad


def _weak(S, r, name):
    """这个成员是不是弱引用写法：var x: get: return _w.get_ref()"""
    for p in [r] + S.parents(r):
        m = re.search(r"^var %s\b[^\n]*:[ \t]*\n((?:[ \t]+[^\n]*\n)+)" % re.escape(name), S.st[p], re.M)
        if m and re.search(r"get_ref\(\)|weakref\(", m.group(1)):
            return True
    return False


# ---------------------------------------------------------------- 六、主题隔开
def scan_themes(S):
    bad = []
    for r in sorted(set(S.files) | set(S.other)):
        m = re.match(r"themes/(\w+)/", r)
        if not m:
            continue
        t = S.code[r] if r in S.code else open(S.other[r], encoding="utf-8", errors="replace").read()
        if r.endswith(".json"):   # 下划线开头的键是说明文字，里面提到别的主题不算
            t = re.sub(r'"_\w*"\s*:\s*"(?:\\.|[^"\\])*"', '""', t)
        for x in re.finditer(r"themes/(\w+)/([\w/.\-]*)", t):
            if x.group(1) != m.group(1) and os.path.isdir(os.path.join(S.g, "themes", x.group(1))):
                bad.append((r, t.count("\n", 0, x.start()) + 1, x.group(1) + "/" + x.group(2)))
    return bad


# ---------------------------------------------------------------- 七、画面写规则
# 画面本来就该写的几个公用口子：特效列表、下一帧的光、后期、贴图缓存、耗时统计、按层开关
DRAW_OUT = set("fx fx_top glow_next glow_tex_next post draw_off tex prof optical_on optical_lo head_bar_t hud".split())
FW = re.compile(r'(?<![\w.])(e|b|w|o|ch)(?:\.([A-Za-z_]\w*)|\[\s*&?"(\w+)"\s*\])\s*(?:[-+*/]?=)(?!=)')
FR = re.compile(r'(?<![\w.])(e|b|w|o|ch)(?:\.([A-Za-z_]\w*)(?!\w)|\[\s*&?"(\w+)"\s*\])(?!\s*=(?!=))')
FG = re.compile(r'(?<![\w.])(e|b|w|o|ch)\.(?:get|has)\(\s*&?"(\w+)"')
GW = re.compile(r"(?<![\w.])g\.(\w+)(?:\[[^\]\n]*\]|\.[xy])*\s*(?:[-+*/%|&^]?=)(?!=)")
GMUT = re.compile(r"(?<![\w.])g\.(\w+)(?:\[[^\]\n]*\])*\.(?:append|push_back|push_front|insert|erase|remove_at|clear|resize|merge|append_array|pop_back|pop_front|assign|shuffle)\s*\(")


def paints_world(r):
    """画世界的脚本（界面不算：界面要改状态，走 run/ 的函数；vfx.gd 不算：它是规则叫来登记特效的）"""
    b = r.rsplit("/", 1)[-1]
    return (r.startswith("scripts/render/") and b != "vfx.gd") or "_canon" in b or b.startswith("mech_fx") or re.match(r"themes/\w+/fx/", r) is not None


def scan_draw_writes(S):
    """→ {(脚本, 谁.字段): (行, 哪个规则脚本读它)}"""
    W, R = collections.defaultdict(dict), collections.defaultdict(dict)
    opm = S.members(OPS)
    for r in S.files:
        if DEV.search(r):
            continue
        c = S.code[r]
        if paints_world(r):
            for m in FW.finditer(c):
                W[(m.group(1), m.group(2) or m.group(3))].setdefault(r, S.line(r, m.start()))
            for rx in (GW, GMUT):
                for m in rx.finditer(S.st[r]):
                    if m.group(1) not in DRAW_OUT:
                        W[("g", m.group(1))].setdefault(r, S.line(r, m.start(), "st"))
        elif is_rule(r):
            for m in FR.finditer(c):
                R[(m.group(1), m.group(2) or m.group(3))].setdefault(r, m.start())
            for m in FG.finditer(c):
                R[(m.group(1), m.group(2))].setdefault(r, m.start())
            for m in re.finditer(r"(?<![\w.])g\.(\w+)", c):
                R[("g", m.group(1))].setdefault(r, m.start())
    out = {}
    for (v, k), ws in W.items():
        rs = R.get((v, k))
        if not rs or k in DICT or (v in ("o", "ch") and k not in opm):   # o 在画面代码里常指别的小字典，只认干员真有的成员
            continue
        x = sorted(rs)[0]
        for r, l in ws.items():
            out[(r, v + "." + k)] = (l, "%s:%d" % (x, S.line(x, rs[x])))
    return out


# ---------------------------------------------------------------- 汇总
def collect(S, bal=None, fields=None):
    """→ (列表类 {样: {键: 说明}}, 数字类 {名字: {键: 几处}}, 补充说明 [...])"""
    items = {s: {} for s in SECS}
    asks, nask = scan_asks(S)
    for r, how, nm, l in asks:
        items["接线"].setdefault("%s ? %s" % (r, nm), "%s:%d 先问有没有「%s」（%s），全仓没有一处定义，所以永远走「没有」那条路" % (r, l, nm, how))
    bad, priv, ncall = scan_calls(S)
    for r, t, nm, l in bad:
        if "%s ? %s" % (r, nm) not in items["接线"]:   # 问过有没有、又接着用的，上面已经报了
            items["接线"].setdefault("%s -> %s.%s" % (r, t.rsplit("/", 1)[-1], nm), "%s:%d 用了 %s 的 %s，那边没有这个名字" % (r, l, t, nm))
    flip, multi, off, nojson = scan_knobs(S, bal)
    for k, (d, j, at) in sorted(flip.items()):
        items["旋钮"]["方向 " + k] = "%s：代码里缺省 %g，balance.json 里是 %g，一开一关（%s）。新版定稿就删旧侧；暂时不删就把代码缺省改成一样" % (k, d, j, at)
    for k, ds in sorted(multi.items()):
        items["旋钮"]["几处 " + k + " = " + " / ".join("%g" % d for d in sorted(ds))] = "%s 在几处读，缺省不一样：%s" % (k, "；".join("%g 在 %s" % (d, ds[d][0]) for d in sorted(ds)))
    tmpl, W, R = scan_fields(S)
    doc, legacy = fields if fields is not None else load_fields()
    known = tmpl | set(doc) | legacy
    for k in sorted(set(W) - known):
        r = sorted(W[k])[0]
        items["敌人字段"]["新 " + k] = "敌人新字段 %s（%s:%d 写）没登记：python tools/arch_lint.py --field %s --mean \"是什么、谁清掉\"。这里的 e 不是敌人就换个变量名" % (k, r, W[k][r][0], k)
    for k, v in sorted(doc.items()):
        if not str(v).strip():
            items["敌人字段"]["空 " + k] = "tools/enemy_fields.json 里 %s 没写意思" % k
    wr = written_keys(S)
    for k in sorted(set(R) - wr):
        r = sorted(R[k])[0]
        items["敌人字段"]["没人写 " + k] = "敌人字段 %s 有人读（%s:%d），全仓没有一处写它：多半是名字拼错" % (k, r, R[k][r][0])
    for r, l, t, mem in scan_holds(S):
        items["互相抓着"]["%s <-> %s" % (r, t)] = "%s:%d 把自己交给 %s，那边存成普通成员 %s：两个互相抓着，谁也收不掉。照 render/fx_edge.gd 的写法改成弱引用" % (r, l, t, mem)
    for r, l, x in scan_themes(S):
        items["主题隔开"].setdefault("%s -> %s" % (r, x), "%s:%d 指着另一个主题的 themes/%s：单主题出包会把那边删掉" % (r, l, x))
    for (r, k), (l, rd) in sorted(scan_draw_writes(S).items()):
        items["画面写规则"]["%s 写 %s" % (r, k)] = "%s:%d 画面代码写了 %s，规则在读（%s）：开不开画面结果会不一样。画面要记东西就另起名字，存在画面自己的表里" % (r, l, k, rd)
    nums = {
        "外面直接用下划线成员": collections.Counter("%s -> %s.%s" % (r, t.rsplit("/", 1)[-1], nm) for r, t, nm, l in priv if not DEV.search(r)),
        "公共代码里写死的怪物编号": scan_monsters(S),
        "game.gd 的变量": {k: 1 for k, v in S.own[GAME].items() if v == "var"},
        "超过 %d 行的脚本" % BIG: {r: 1 for r in S.files if S.raw[r].count("\n") + 1 > BIG},
    }
    info = ["跨模块用到 %d 处、「先问有没有」%d 处" % (ncall, nask), "旋钮代码缺省和表里不同 %d 个、只写在代码里 %d 个" % (off, nojson),
            "敌人字段 %d 种（出生清单 %d、写了意思 %d、旧账 %d）" % (len(set(W) | tmpl), len(tmpl), len(doc), len(legacy))]
    return items, nums, info


def load_baseline(path=BASELINE):
    if not os.path.exists(path):
        return {"items": {s: {} for s in SECS}, "nums": {}}
    d = json.load(open(path, encoding="utf-8"))
    d.setdefault("items", {})
    d.setdefault("nums", {})
    return d


def compare(items, nums, base):
    """→ (新问题 [(样, 键, 说明)], 已经没了的旧账 [(样, 键)])"""
    new, gone = [], []
    for s in SECS:
        old = base["items"].get(s, {})
        new += [(s, k, v) for k, v in items[s].items() if k not in old]
        gone += [(s, k) for k in old if k not in items[s]]
    for nm, cur in nums.items():
        by = _by(base["nums"].get(nm, {}))
        tot, was = sum(cur.values()), sum(by.values())
        if tot > was:
            up = sorted(((n - by.get(k, 0), k) for k, n in cur.items() if n > by.get(k, 0)), reverse=True)
            new.append(("只减不增", nm, "%s：%d → %d，只许减少。多出来的：%s" % (nm, was, tot, "；".join("%s%s" % (k, " +%d" % d if max(cur.values()) > 1 else "") for d, k in up[:6]) + (" …" if len(up) > 6 else ""))))
        elif tot < was:
            gone.append(("只减不增", "%s %d → %d" % (nm, was, tot)))
    return new, gone


def _by(old):
    """基线里的 by：{键: 几处}，或按首字母分行的名字串"""
    out = {}
    for k, v in old.get("by", {}).items():
        out.update({x: 1 for x in v.split()} if isinstance(v, str) else {k: v})
    return out


def _letters(names):
    """一串名字按首字母分行：两个分支各加各的，合并时不容易撞在同一行"""
    g = collections.defaultdict(list)
    for k in sorted(names):
        g[k.lstrip("_")[0].lower()].append(k)
    return {a: " ".join(v) for a, v in sorted(g.items())}


def save_baseline(base, path=BASELINE):
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        json.dump(base, f, ensure_ascii=False, indent=1)
        f.write("\n")


def update(items, nums, base, accept=None):
    """只收紧；accept 给了原因才把新问题收进来"""
    new, _ = compare(items, nums, base)
    today = time.strftime("%Y-%m-%d")
    for s in SECS:
        old = base["items"].get(s, {})
        base["items"][s] = {k: old[k] for k in old if k in items[s]}
    if accept:
        for s, k, _v in new:
            if s != "只减不增" and not (s == "敌人字段" and k.startswith(("新 ", "空 "))):   # 新字段要去 enemy_fields.json 写意思，不能一句原因带过
                base["items"][s][k] = "%s（%s）" % (accept, today)
    for nm, cur in nums.items():
        old = base["nums"].get(nm)
        tot, was = sum(cur.values()), sum(_by(old or {}).values())
        if old is None or tot <= was or accept:
            rec = {"raised": (old or {}).get("raised", []) + (["%s %d → %d：%s" % (today, was, tot, accept)] if old and tot > was else [])}
            rec["by"] = _letters(cur) if all(re.fullmatch(r"\w+", k) for k in cur) else dict(sorted(cur.items()))
            base["nums"][nm] = rec
    return base


def check(root=ROOT):
    """给 tools/check.py 用：(错误, 说明)"""
    items, nums, info = collect(Src(root))
    new, gone = compare(items, nums, load_baseline())
    errs = ["[%s] %s" % (s, v) for s, k, v in new]
    n_old = sum(len(v) for v in load_baseline()["items"].values())
    d = "、".join("%s %d" % (k, sum(v.values())) for k, v in nums.items()) + "；旧账 %d 条" % n_old
    if errs:
        d = "%d 处新问题（python tools/arch_lint.py 看全部；规矩见 docs/spec/code.md）。" % len(errs) + d
    elif gone:
        d += "；其中 %d 条已经没了，可以 --update-baseline 划掉" % len(gone)
    return errs, d


# ---------------------------------------------------------------- 自检
def selftest():
    """往内存里的代码各塞一处错（不碰磁盘），看是不是每样都报、又没有多报"""
    bal = json.load(open(os.path.join(ROOT, "game", "data", "balance.json"), encoding="utf-8"))
    bal["t5"] = {"y": 1.0}
    it, nu, _ = collect(Src())
    base = update(it, nu, {"items": {}, "nums": {}}, accept="自检")
    fl = load_fields()
    fl = (fl[0], fl[1] | {k[2:] for k in it["敌人字段"] if k.startswith("新 ")})
    bad = """
func _t(e):
	g.spawner.no_such_func(1)
	var w = g.world
	w.no_such_two()
	if g.world.has_method("no_such_three") or "no_such_four" in g.ch:
		pass
	g.spawner._norm = 1
	e.brand_new_field = 1.0
	if e.type == "izumik":
		return Bal.v("t5/x", 1.0) + Bal.v("t5/x", 2.0) + Bal.v("t5/y", 0.0)
	return e.get("atk_untill", 0.0)
"""
    host = 'extends RefCounted\nconst B = preload("res://scripts/run/%s.gd")\nvar b = B.new(self)\n'
    patch = {
        "scripts/run/combat.gd": bad,
        GAME: "\nvar one_more := 0\n",
        "scripts/run/t_big.gd": "extends RefCounted\n" + "# x\n" * (BIG + 5),
        "scripts/run/t_a.gd": host % "t_b", "scripts/run/t_b.gd": "extends RefCounted\nvar host\nfunc _init(h):\n\thost = h\n",
        "scripts/run/t_c.gd": host % "t_d",   # 弱引用写法，不该报
        "scripts/run/t_d.gd": "extends RefCounted\nvar _w: WeakRef\nvar host:\n\tget:\n\t\treturn _w.get_ref()\n\tset(v):\n\t\t_w = weakref(v)\nfunc _init(h):\n\thost = h\n",
        "themes/deep_sea/mech/t_x.gd": 'extends "res://themes/sami/mech/mech_cold.gd"\n',
        "scripts/render/world.gd": "\nfunc _t10(e):\n\te.stun = 0.0\n\tg.hp = 1.0\n",
    }
    want = [("接线", "no_such_func"), ("接线", "no_such_two"), ("接线", "no_such_three"), ("接线", "no_such_four"), ("旋钮", "方向 t5/y"), ("旋钮", "几处 t5/x"),
            ("敌人字段", "新 brand_new_field"), ("敌人字段", "没人写 atk_untill"), ("只减不增", "外面直接用下划线成员"), ("只减不增", "公共代码里写死的怪物编号"),
            ("只减不增", "game.gd 的变量"), ("只减不增", "超过 %d 行的脚本" % BIG), ("互相抓着", "t_a.gd"), ("主题隔开", "t_x.gd"), ("画面写规则", "world.gd 写 e.stun"), ("画面写规则", "world.gd 写 g.hp")]
    it, nu, _ = collect(Src(patch=patch), bal=bal, fields=fl)
    new, _ = compare(it, nu, base)
    miss = 0
    for sec, w in want:
        hit = [x for x in new if x[0] == sec and w in x[1]]
        new = [x for x in new if x not in hit]
        miss += len(hit) != 1
        print("%s %s：%s" % ("报了" if len(hit) == 1 else "没报", sec, w))
    for x in new:
        print("多报 %s：%s" % (x[0], x[2]))
    print("自检%s" % ("全过：%d 处错都报了，没有多报" % len(want) if not miss and not new else "不过：漏 %d、多 %d" % (miss, len(new))))
    return 1 if miss or new else 0


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--list", nargs="?", const="*", metavar="哪一样")
    ap.add_argument("--field")
    ap.add_argument("--mean", metavar="意思", help="和 --field 一起用：登记这个字段")
    ap.add_argument("--update-baseline", action="store_true")
    ap.add_argument("--accept", metavar="原因")
    ap.add_argument("--selftest", action="store_true")
    ap.add_argument("--engine", metavar="extension_api.json", help="引擎升级后重做 arch_engine_members.json")
    a = ap.parse_args()
    if a.engine:
        return dump_engine(a.engine)
    if a.selftest:
        return selftest()
    t0 = time.time()
    S = Src()
    if a.field:
        k = a.field
        if a.mean:
            register(k, a.mean)
        tmpl, W, R = scan_fields(S)
        doc, legacy = load_fields()
        print("%s：%s" % (k, doc.get(k) or ("在出生清单里（run/spawner.gd new_enemy）" if k in tmpl else "旧账，没写意思" if k in legacy else "没登记")))
        for nm, d in (("写", W), ("读", R)):
            for r, ls in sorted(d.get(k, {}).items()):
                print("  %s %s:%s%s" % (nm, r, ", ".join(map(str, ls[:8])), "  （画面）" if is_draw(r) else ""))
        return 0
    items, nums, info = collect(S)
    base = load_baseline()
    if a.update_baseline or a.accept:
        save_baseline(update(items, nums, base, a.accept))
        base = load_baseline()
    new, gone = compare(items, nums, base)
    if a.list:
        for s in SECS:
            if a.list in ("*", s):
                print("== %s（%d）" % (s, len(items[s])))
                for k, v in items[s].items():
                    print("  [%s] %s%s" % ("旧账" if k in base["items"].get(s, {}) else "新", v, "｜" + base["items"][s][k] if base["items"].get(s, {}).get(k) else ""))
        if a.list in ("*", "只减不增"):
            for nm, cur in nums.items():
                print("== %s：%d" % (nm, sum(cur.values())))
                if max(cur.values() or [0]) > 1 or len(cur) < 60:
                    for k, n in sorted(cur.items(), key=lambda x: -x[1])[:60]:
                        print("  %4d %s" % (n, k))
    for s, k, v in new:
        print("新问题 [%s] %s" % (s, v))
    for s, k in gone:
        print("已经没了 [%s] %s" % (s, k))
    print("；".join(info))
    print("、".join("%s %d" % (k, sum(v.values())) for k, v in nums.items()))
    print("新问题 %d，旧账 %d，已经没了 %d（%.1f 秒）" % (len(new), sum(len(v) for v in base["items"].values()), len(gone), time.time() - t0))
    return 1 if new else 0


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    sys.exit(main())
