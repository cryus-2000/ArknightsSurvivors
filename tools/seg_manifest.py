"""干员段清单（docs/415 §2.4 / §3）：每名干员各跑一局短局，记下 ObCore._S 用到了哪些 seg（--seglog 每个新调用处打一行 SEGLOAD）。

  python tools/seg_manifest.py              # 全员各跑两局（当队长 / 当凯尔希的队友），打印每人用到的段，标出「不是本人的段」及调用处
  python tools/seg_manifest.py --write      # 同上，并写 game/data/op_segs.json（开局 / 入队按它预读）
  python tools/seg_manifest.py --ops irene,texas

按发布版口径跑（--novalidate：招募校验只在调试版开）。
不是本人的段 = 公用代码在没用到那人积木时也调进了那个段：要么在调用处先判断（docs/415 §2.4），要么函数本来就是公用的（挪进 ob_hw）。
本机 Godot 经 tools/godot_runner（全机上限）；每会话 ≤ 2 个。
"""
import argparse, glob, json, os, re, sys
from concurrent.futures import ThreadPoolExecutor
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import godot_runner as GR

ROOT = GR.ROOT
GAME = os.path.join(ROOT, "game")
OUT = os.path.join(GAME, "data", "op_segs.json")
NEUTRAL = "kaltsit"   # 没有自己的 seg：当队长时只 load 队友的段
# 常驻公用段（docs/415 §2.2）：冲刺 / 弹体 / 悬浮 / 线形与留场框架，所有干员都走；seg_ling 暂按旧口径常驻（HIDDEN 6 人另单）
ALWAYS = {"seg_texas", "seg_exusiai", "seg_angelina", "seg_hoshiguma", "seg_ling"}
OWN = {"specter_unchained": "seg_specter"}


def op_ids():
    return sorted(os.path.basename(p)[:-5] for p in glob.glob(os.path.join(GAME, "data", "characters", "*.json")))


def own_seg(op):
    if op in OWN:
        return OWN[op]
    return "seg_" + op if os.path.exists(os.path.join(GAME, "scripts", "characters", "blocks", "seg_%s.gd" % op)) else None


def run(extra):
    args = [GR.find_godot(), "--headless", "--audio-driver", "Dummy", "--path", GAME, "--",
            "--balance", "--seed=1", "--bot=expert", "--maxt=75", "--relics=all", "--maxprog", "--sptest",
            "--bosstimes=20,40,60", "--seglog", "--novalidate"] + extra
    r = GR.run_godot(args, 600)
    out = "\n".join(str(x) for x in (r if isinstance(r, tuple) else [r]))
    segs, who = [], {}
    for m in re.finditer(r"^SEGLOAD (\S+)(?: (.*))?$", out, re.M):
        if m.group(1) not in segs:
            segs.append(m.group(1))
        who.setdefault(m.group(1), []).append((m.group(2) or "").strip())
    errs = [l for l in out.splitlines() if "SCRIPT ERROR" in l or "Parse Error" in l]
    return segs, who, errs, "BALANCE " in out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--write", action="store_true")
    ap.add_argument("--ops", default="")
    ap.add_argument("--jobs", type=int, default=2)
    a = ap.parse_args()
    ids = [x for x in a.ops.split(",") if x] or op_ids()
    jobs = []
    for op in ids:
        jobs.append((op, "lead", ["--op=" + op, "--norecruit"]))
        if op != NEUTRAL:
            jobs.append((op, "mate", ["--op=" + NEUTRAL, "--squad=" + op, "--norecruit"]))
    base_segs, base_who, _e, _ok = run(["--op=" + NEUTRAL, "--norecruit"])
    base_segs = [x for x in base_segs if x not in ALWAYS]
    base_who = {k: v for k, v in base_who.items() if k not in ALWAYS}
    print("凯尔希单人：", base_segs)
    with ThreadPoolExecutor(max(1, a.jobs)) as ex:
        res = list(ex.map(lambda j: (j, run(j[2])), jobs))
    man = {}
    bad = 0
    sites = {}
    for sg, ws in base_who.items():
        for w in ws:
            sites.setdefault((sg, w.split("<")[0]), set()).add(NEUTRAL)
    for (op, role, _x), (segs, who, errs, ok) in res:
        if errs or not ok:
            print("✗ %s %s：%s" % (op, role, errs[0][:200] if errs else "没跑完"))
            bad += 1
            continue
        mine = set(segs) - (set(base_segs) if role == "mate" else set()) - ALWAYS
        man.setdefault(op, set()).update(mine)
        own = own_seg(op)
        foreign = sorted(s for s in mine if s != own)
        print("%-12s %-4s 用到 %s%s" % (op, role, sorted(mine), ("  ← 不是本人：" + ", ".join(foreign)) if foreign else ""))
        for sg in foreign:
            for w in who.get(sg, []):
                sites.setdefault((sg, w.split("<")[0]), set()).add(op)
    print()
    print("不是本人的段，按调用处（段 / 调用处 / 触发的干员）：")
    for (sg, w), ops in sorted(sites.items(), key=lambda kv: (-len(kv[1]), kv[0])):
        print("  %-15s %-28s %2d：%s" % (sg, w, len(ops), ",".join(sorted(ops))))
    if a.write and not bad:
        data = {op: sorted(v) for op, v in sorted(man.items())}
        data["_base"] = sorted(base_segs)
        json.dump(data, open(OUT, "w", encoding="utf-8", newline="\n"), ensure_ascii=False, indent=1)
        print("写了", os.path.relpath(OUT, ROOT))
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
