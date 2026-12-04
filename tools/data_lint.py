# -*- coding: utf-8 -*-
"""数据契约检查（docs/126 R2，快检不开 Godot 的一项）：game/data 下那些只有「加载容错」、没有 schema 的数据，查最容易静默出错的几类。

失败（退出码 1）：
  1. 任何 game/data/**/*.json 里同一个对象出现重复的键（JSON.parse 只留最后一个，前面的改了等于白改）。
  2. waves.json 引用了 enemies.json 里没有的敌人 id（threat 的 pool / horde / horde_mix 主体与特种、mid_pool、endings 的 boss）；
     Boss 位（mid_pool、endings.boss）的 id 不是 role boss 或缺 enemies/bosses/<script>.gd（boss_ai.script_of，不出招）；events 选项给的藏品不在 relics.json。
  3. balance.json 疑似拼错的键：代码里 Bal.v / Bal.vi / BalS.v / MfBal.v("段/键", 缺省) 读的路径 json 里没有，
     而同一段里有一个名字很像、却没有任何代码读到的键（读不到时静默取缺省值，改了 json 等于没改）。
提示（不算失败）：balance.json 里没有在代码里以字面路径出现的叶子键（可能是动态拼的路径，也可能是死键），只报个数，--verbose 列出。

用法：python tools/data_lint.py [--verbose]
"""
import difflib
import glob
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import theme_paths as TP   # 主题数据路径（docs/367 §2）
DATA = os.path.join(ROOT, "game", "data")
SCRIPTS = os.path.join(ROOT, "game", "scripts")


def _rel(p):
    try:
        return os.path.relpath(p, ROOT).replace("\\", "/")
    except ValueError:   # 不在同一个盘
        return p


def _load(path, errs):
    """读 json；对象里出现重复键时记错误（object_pairs_hook 能看到全部键值对）"""
    def hook(pairs):
        seen = {}
        for k, v in pairs:
            if k in seen:
                errs.append("%s：重复的键「%s」（只有最后一个生效）" % (_rel(path), k))
            seen[k] = v
        return seen
    with open(path, encoding="utf-8") as f:
        return json.load(f, object_pairs_hook=hook)


def check_dupes(errs):
    n = 0
    for p in sorted(f for d in TP.data_dirs() for f in glob.glob(os.path.join(d, "**", "*.json"), recursive=True)):
        _load(p, errs)
        n += 1
    return n


def _boss_scripts(ens):
    """enemies.json 里 role == boss 且 scripts/enemies/bosses/<script 或种类名>.gd 存在的种类（boss_ai.script_of 的约定）"""
    out = set()
    for k, d in ens.items():
        if d.get("role") == "boss" and os.path.exists(os.path.join(SCRIPTS, "enemies", "bosses", str(d.get("script", k)) + ".gd")):
            out.add(k)
    return out


def check_waves(errs):
    ens = _load(TP.data_file("enemies.json"), [])["enemies"]
    enemies = set(ens.keys())
    relics = {str(it.get("id")) for it in _load(TP.data_file("relics.json"), []).get("items", []) if isinstance(it, dict)}
    w = _load(TP.data_file("waves.json"), [])
    bosses = _boss_scripts(ens)

    def need(eid, where):
        if eid not in enemies:
            errs.append("waves.json %s：敌人「%s」不在 enemies.json" % (where, eid))

    for i, t in enumerate(w.get("threat", [])):
        for k in ("pool", "horde"):
            for eid in t.get(k, []):
                need(eid, "threat[%d].%s" % (i, k))
        for j, mx in enumerate(t.get("horde_mix", [])):
            for eid in mx.get("body", []):
                need(eid, "threat[%d].horde_mix[%d].body" % (i, j))
            for x in mx.get("extra", []):
                need(x.get("id", ""), "threat[%d].horde_mix[%d].extra" % (i, j))
    boss_ids = [(eid, "mid_pool[%d]" % i) for i, grp in enumerate(w.get("mid_pool", [])) for eid in grp]
    boss_ids += [(e.get("boss", ""), "endings.%s.boss" % k) for k, e in w.get("endings", {}).items() if e.get("boss")]
    for eid, where in boss_ids:
        need(eid, where)
        if bosses and eid not in bosses:
            errs.append("waves.json %s：Boss「%s」不是 role boss 或没有 enemies/bosses/<script>.gd（不会出招）" % (where, eid))
    for ev in w.get("events", []):
        for oi, op in enumerate(ev.get("options", [])):
            for x in op.get("ops", []):
                if isinstance(x, dict) and "relic" in x and relics and str(x["relic"]) not in relics:
                    errs.append("waves.json events.%s.options[%d]：藏品「%s」不在 relics.json" % (ev.get("id", "?"), oi, x["relic"]))


def check_mid_exclusive(errs, runs=100):
    """12-04（用户：游荡者和利刃不要同局）：各主题 waves 的 mid_exclusive 互斥组——组里的类型都在 mid_pool 里；
    按 spawner._boss_group 的抽法（mid_first / person / mid_prefer_new_family / mid_exclusive）用 runs 个种子各抽两次，
    同一互斥组的类型不得同局出现。只模拟抽取规则，不开 Godot"""
    import random
    for man in sorted(glob.glob(os.path.join(ROOT, "game", "themes", "*", "theme.json"))):
        try:
            tm = json.load(open(man, encoding="utf-8"))
        except Exception:
            continue
        wp = str(tm.get("data", {}).get("waves", ""))
        ep = str(tm.get("data", {}).get("enemies", ""))
        if not wp.startswith("res://") or not ep.startswith("res://"):
            continue
        w = _load(os.path.join(ROOT, "game", wp[6:]), errs)
        ex = w.get("mid_exclusive", [])
        if not ex:
            continue
        ens = _load(os.path.join(ROOT, "game", ep[6:]), errs).get("enemies", {})
        pool = w.get("mid_pool", [])
        first = [int(x) for x in w.get("mid_first", [])]
        types = {t for grp in pool for t in grp}
        tag = os.path.basename(os.path.dirname(man))
        for grp in ex:
            for t in grp:
                if t not in types:
                    errs.append("%s waves mid_exclusive：「%s」不在 mid_pool" % (tag, t))
        def person(t):
            return str(ens.get(t, {}).get("person", ""))
        def family(t):
            return str(ens.get(t, {}).get("family", ""))
        for seed in range(runs):
            rng = random.Random(seed)
            used = []
            for idx in (1, 2):
                cand = []
                up = {person(t) for u in used for t in pool[u] if person(t)}
                for i in range(len(pool)):
                    if i in used or (idx == 1 and first and i not in first):
                        continue
                    if any(person(t) and person(t) in up for t in pool[i]):
                        continue
                    cand.append(i)
                if w.get("mid_prefer_new_family") and used:
                    uf = {family(t) for u in used for t in pool[u] if family(t)}
                    fresh = [i for i in cand if not any(family(t) in uf for t in pool[i])]
                    cand = fresh or cand
                ok = [i for i in cand if not any(any(t in grp for u in used for t in pool[u]) and any(t in grp for t in pool[i]) for grp in ex)]
                cand = ok or cand
                if not cand:
                    break
                used.append(cand[rng.randrange(len(cand))])
            got = {t for u in used for t in pool[u]}
            for grp in ex:
                if len(got & set(grp)) > 1:
                    errs.append("%s 中期 Boss 互斥失效：种子 %d 同局抽到 %s" % (tag, seed, "、".join(sorted(got & set(grp)))))
                    return


BAL_CALL = re.compile(r'\b(?:Bal|BalS|MfBal)\.(?:v|vi)\(\s*"([A-Za-z0-9_]+(?:/[A-Za-z0-9_]+)+)"(\s*\+)?')
PATH_LIT = re.compile(r'"([A-Za-z0-9_]+(?:/[A-Za-z0-9_]+)+)"')


def _leaves(d, p=""):
    for k, v in d.items():
        if k.startswith("_"):
            continue
        q = p + "/" + k if p else k
        if isinstance(v, dict):
            yield from _leaves(v, q)
        else:
            yield q


def check_balance(errs, verbose):
    bal = _load(os.path.join(DATA, "balance.json"), [])
    leaves = set(_leaves(bal))
    reads, lits, prefixes = set(), set(), set()
    for p in glob.glob(os.path.join(SCRIPTS, "**", "*.gd"), recursive=True) + glob.glob(os.path.join(ROOT, "game", "themes", "**", "*.gd"), recursive=True):   # 主题包脚本（docs/364、368）也读 balance
        s = open(p, encoding="utf-8").read()
        for path, plus in BAL_CALL.findall(s):
            # 字面后紧跟 + 的是动态拼键（如 "boss/spd_all_k_" + str(type)）：只是前缀，不是完整键
            (prefixes if plus else reads).add(path)
        lits.update(PATH_LIT.findall(s))
    for p in glob.glob(os.path.join(ROOT, "tools", "*.py")):
        lits.update(PATH_LIT.findall(open(p, encoding="utf-8").read()))
    unread = sorted(x for x in leaves if x not in lits and x not in reads and not any(x.startswith(q) for q in prefixes))
    for r in sorted(reads):
        if r in leaves or "/" not in r or r.endswith("_"):
            continue   # 以 _ 结尾的是拼接前缀（"boss/spd_all_k_" + 类型），不是整键
        parent, last = r.rsplit("/", 1)
        sib = [x for x in unread if x.rsplit("/", 1)[0] == parent]
        close = difflib.get_close_matches(last, [x.rsplit("/", 1)[1] for x in sib], n=1, cutoff=0.8)
        if close:
            errs.append("balance.json 疑似拼错：代码读「%s」（json 里没有，走缺省值），json 里有「%s/%s」却没有代码读" % (r, parent, close[0]))
    return unread


def check_lanes(errs):
    """干员流派（docs/181）：每名干员 1–2 个、取值在七个流派里；藏品效果的 lane:<键> 作用域 / if.lane 也要是这七个之一；藏品分类（docs/197）"""
    lanes = {"multi", "melee", "summon", "control", "weak", "shield", "heal"}
    for f in sorted(glob.glob(os.path.join(DATA, "characters", "*.json"))):
        d = json.load(open(f, encoding="utf-8"))
        ls = d.get("lanes")
        if not isinstance(ls, list) or not 1 <= len(ls) <= 2 or any(x not in lanes for x in ls) or len(set(ls)) != len(ls):
            errs.append("characters/%s：lanes 要 1–2 个不重复的流派键（%s），现在是 %s" % (os.path.basename(f), "/".join(sorted(lanes)), ls))
    fx = json.load(open(TP.data_file("relic_effects.json"), encoding="utf-8")).get("relics", {})
    for rid, r in fx.items():
        for ef in r.get("effects", []):
            sc = str(ef.get("scope", ""))
            l = sc[5:] if sc.startswith("lane:") else str(ef.get("if", {}).get("lane", ""))
            if l and l not in lanes:
                errs.append("relic_effects.json #%s：流派「%s」不在七个流派里" % (rid, l))
    # 藏品分类只此一套（docs/197）：relics.json 每件恰好一个 lane（7 流派 + 职业 / 通用 / 生存 / 经济），旧的 lanes / cat / tags / effect_category 不得回来
    groups = lanes | {"class", "general", "survival", "economy"}
    meta = json.load(open(TP.data_file("relics.json"), encoding="utf-8"))
    if set(meta.get("lane_names", {})) != groups:
        errs.append("relics.json：lane_names 要正好是 %s" % "/".join(sorted(groups)))
    for r in meta.get("items", []):
        if r.get("lane") not in groups:
            errs.append("relics.json #%s：lane「%s」不合法" % (r.get("id"), r.get("lane")))
        for k in ("lanes", "cat", "tags"):
            if k in r:
                errs.append("relics.json #%s：旧分类字段 %s 已废除（docs/197）" % (r.get("id"), k))
    for rid, r in fx.items():
        for k in ("lanes", "tags", "effect_category"):
            if k in r:
                errs.append("relic_effects.json #%s：旧分类字段 %s 已废除（docs/197）" % (rid, k))


def main():
    verbose = "--verbose" in sys.argv
    errs = []
    n = check_dupes(errs)
    check_waves(errs)
    check_lanes(errs)
    unread = check_balance(errs, verbose)
    for e in errs:
        print("FAIL " + e)
    print("DATA LINT: %d 个 json，失败 %d；balance.json 里没有字面读点的叶子键 %d 个（动态拼路径或死键，--verbose 列出）" % (n, len(errs), len(unread)))
    if verbose:
        for x in unread:
            print("  unread " + x)
    return 1 if errs else 0


if __name__ == "__main__":
    sys.exit(main())
