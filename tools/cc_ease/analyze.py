"""读 cloud-results/cce-<轮>-* 的批跑 JSON，出每单元 胜 / 局、胜率、通关平均用时、败局存活中位、最好开局胜率。

python tools/cc_ease/analyze.py <结果根目录> pre [post+post2]   → 打印 markdown 对照表（两轮时并列；+ 号合并补测轮）
根目录下放各分支取出的 cloud-results/cce-<轮>-XX/cce/<tag>/*.json
"""
import json
import re
import statistics as st
import sys
from collections import defaultdict
from pathlib import Path

HERE = Path(__file__).parent
NAME = {"intel": "情报受限", "scatter": "结晶散逸", "spec": "专精限制", "erosion": "侵蚀", "cover": "失去掩护",
        "burden": "负重行军", "medshort": "医疗短缺", "scarce": "物资匮乏", "ban_cls": "编制禁令", "ult_cap": "阻抑",
        "active": "活性", "stim": "刺激", "antimob": "反机动", "hunt": "猎杀小队", "snipe": "狙击压制",
        "advmob": "强化个体", "inert": "惰性", "residue": "源石残留", "boss_hp": "Boss 强化",
        "candle": "残烛", "abyss": "深渊之息", "flood": "漫灌"}
GNAME = ["成长组叠满", "续航组叠满", "构筑组叠满", "敌人组叠满", "Boss 组叠满", "主题组叠满"]
ROMAN = ["", "Ⅰ", "Ⅱ", "Ⅲ"]
FINAL_T = 600.0   # 最终 Boss 10:00 登场（spawner.is_final_boss_type）；藏品数 = 此前拿到的不同藏品件数


def load(root, rnd):
    M = json.loads((HERE / f"manifest_{rnd}.json").read_text(encoding="utf-8"))
    names = {u["name"] for u in M["units"]}
    recs = defaultdict(list)
    for f in Path(root).rglob("*.json"):
        p = f.as_posix()
        if f"/cce-{rnd}-" not in p:
            continue
        try:
            d = json.loads(f.read_text(encoding="utf-8"))
        except Exception:
            continue
        tag = d.get("args", {}).get("tag", "")
        unit = tag if tag in names else re.sub(r"-\d+$", "", tag)
        if unit not in names:
            continue
        for r in d.get("records", []):
            x = r.get("data") or {}
            if "win" not in x:
                continue
            tk = [k for k in x.get("relic_take", []) if float(k[0]) <= FINAL_T]
            recs[unit].append({"start": r["squad"][0], "seed": int(r["seed"]), "win": bool(x["win"]),
                               "t": float(x.get("t", 0) or 0), "rel": len({str(k[1]) for k in tk}), "rel_n": len(tk)})
    return M, recs


def label(u):
    k = u["kind"]
    if k == "base":
        return "底板（无条目）"
    if k == "single":
        e, t = u["contract"].split(":")
        return f"{NAME[e]} {ROMAN[int(t)]}"
    if k == "group":
        return GNAME[int(u["name"].split("-g")[1])]
    if k == "full":
        return "满选"
    return "随机组合"


def stats(rs):
    if not rs:
        return None
    w = [r for r in rs if r["win"]]
    l = [r for r in rs if not r["win"]]
    by = defaultdict(list)
    for r in rs:
        by[r["start"]].append(r["win"])
    best = max(by.items(), key=lambda kv: (sum(kv[1]) / len(kv[1]), kv[0]))
    return {"n": len(rs), "w": len(w), "wr": len(w) / len(rs),
            "tw": st.mean(r["t"] for r in w) if w else None,
            "tl": st.median(r["t"] for r in l) if l else None,
            "best": (best[0], sum(best[1]), len(best[1])),
            "rel": st.median(r["rel"] for r in rs if r["t"] >= FINAL_T) if any(r["t"] >= FINAL_T for r in rs) else None}


def mmss(t):
    return "—" if t is None else f"{int(t) // 60}:{int(t) % 60:02d}"


def cell(s):
    if s is None:
        return "—", "—", "—", "—"
    return (f"{s['w']}/{s['n']}（{s['wr']*100:.0f}%）", mmss(s["tw"]), mmss(s["tl"]),
            "—" if s["rel"] is None else f"{s['rel']:g}")


if __name__ == "__main__":
    root, rnds = sys.argv[1], sys.argv[2:]
    def load_merged(spec):   # 「post+post2」：后一轮有数据的单元覆盖前一轮（补测只重跑受影响的单元）
        M, recs = None, {}
        for r in spec.split("+"):
            M, rc = load(root, r)
            recs.update(rc)
        return M, recs
    data = [load_merged(r) for r in rnds]
    M0 = data[0][0]
    for th, tn in (("deep_sea", "水月"), ("sami", "萨米")):
        print(f"\n### {tn}\n")
        hdr = "| 条目 / 组合 | 等级 |"
        sep = "|---|---|"
        for r in rnds:
            hdr += f" {r} 胜 / 局 | {r} 通关均时 | {r} 败局存活中位 | {r} 10:00 藏品中位 |"
            sep += "---|---|---|---|"
        print(hdr + " 末轮 |\n" + sep + "---|")
        for u in M0["units"]:
            if u["theme"] != th:
                continue
            lvs = [str(next(x["level"] for x in M["units"] if x["name"] == u["name"])) for M, _ in data]
            row = f"| {label(u)} | {' → '.join(dict.fromkeys(lvs)) if len(set(lvs)) > 1 else lvs[0]} |"
            zero = False
            for M, recs in data:
                s = stats(recs.get(u["name"], []))
                a, b, c, d = cell(s)
                row += f" {a} | {b} | {c} | {d} |"
                zero = bool(s and s["w"] == 0)   # 只看最后一轮
            if u["kind"] == "combo":
                row = row.replace("随机组合", f"随机组合 {u['name'].split('-', 1)[1]}")
            print(row[:-1] + ("| **0 胜** |" if zero else "| |"))
    print("\n组合明细：")
    for u in M0["units"]:
        if u["kind"] in ("group", "combo", "full"):
            print(f"- {u['name']}：{u['contract']}")
