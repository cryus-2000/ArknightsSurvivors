"""危机合约整体下调（12-17 用户「至少保证组合起来能打得过」）：现状 / 调后两轮云端批跑清单。

单元 = 一组 balance_run 命令；例行任务 = 若干单元，约 224 局。
python tools/cc_ease/plan.py <轮名 pre|post> <提交>  → tools/cc_ease/manifest_<轮名>.json
同一份单元表两轮共用（种子相同，可逐单元对照）。
"""
import json
import random
import sys
from pathlib import Path

HERE = Path(__file__).parent

# 板上条目（v1.3 + 12-15 结晶散逸只留 Ⅰ，contract_data.gd）：id -> (组, 各档级)
GEN = {
    "intel": (0, [1, 3]), "scatter": (0, [3]), "spec": (0, [2, 4]),
    "erosion": (1, [2, 5]), "cover": (1, [1, 2]), "burden": (1, [2, 4]), "medshort": (1, [1]),
    "scarce": (2, [2]), "ban_cls": (2, [2, 3]), "ult_cap": (2, [2, 4]),
    "active": (3, [3, 6]), "stim": (3, [3, 5]), "antimob": (3, [1]), "hunt": (3, [5, 13]),
    "snipe": (3, [2, 3]), "advmob": (3, [3, 7]), "inert": (3, [3, 4]), "residue": (3, [5, 8]),
    "boss_hp": (4, [2, 4, 6]),
}
OVR = {"deep_sea": {"intel": (0, [1, 2])},
       "sami": {"advmob": (3, [1, 2]), "boss_hp": (4, [2, 3, 4]), "inert": (3, [1])}}
THEME = {"deep_sea": {"candle": (5, [2, 4]), "abyss": (5, [1, 2]), "flood": (5, [3])}, "sami": {}}
PFX = {"deep_sea": "ds", "sami": "sm"}


def entries(th):
    d = dict(GEN)
    d.update(OVR[th])
    d.update(THEME[th])
    return d


def max_total(th):
    return sum(v[1][-1] for v in entries(th).values())


def cstr(c):
    return ",".join(f"{e}:{t}" for e, t in sorted(c.items()))


def level(th, c):
    es = entries(th)
    return sum(es[e][1][t - 1] for e, t in c.items())


def unit(name, th, c, kind, seed0s, seeds=4):
    ct = "" if c is None else cstr(c)
    return {"name": name, "theme": th, "contract": ct, "kind": kind,
            "level": 0 if c is None else level(th, c),
            "cmds": [{"tag": f"{name}-{i}", "seed0": s, "seeds": seeds, "games": 7 * seeds} for i, s in enumerate(seed0s)]}


def combos(th, lo, hi, n, rng):
    es = entries(th)
    keys = sorted(es)
    out, seen = [], set()
    while len(out) < n:
        k = rng.randint(4, len(keys))
        pick = rng.sample(keys, k)
        c = {e: rng.randint(1, len(es[e][1])) for e in pick}
        sig = cstr(c)
        if lo <= level(th, c) <= hi and sig not in seen:
            seen.add(sig)
            out.append(c)
    return out


def build():
    rng = random.Random(1217)
    units = []
    for th in ("deep_sea", "sami"):
        p = PFX[th]
        es = entries(th)
        units.append(unit(f"{p}-base", th, None, "base", [1, 5, 9, 13]))
        for i, (e, (g, lv)) in enumerate(sorted(es.items())):
            units.append(unit(f"{p}-{e}{len(lv)}", th, {e: len(lv)}, "single", [1 + 4 * (i % 4)]))
        for g in range(6):
            c = {e: len(lv) for e, (gg, lv) in es.items() if gg == g}
            if len(c) >= 2:
                units.append(unit(f"{p}-g{g}", th, c, "group", [1 + 4 * (g % 4)]))
        for j, (lo, hi) in enumerate([(18, 24), (30, 38), (45, 58)]):
            for k, c in enumerate(combos(th, lo, hi, 3, rng)):
                units.append(unit(f"{p}-L{lo}-{k}", th, c, "combo", [1 + 4 * ((j + k) % 4)]))
        full = {e: len(lv) for e, (g, lv) in es.items()}
        units.append(unit(f"{p}-full", th, full, "full", [1, 9]))
    return units


def pack(units, rnd, cap=224):
    jobs, cur, n = [], [], 0
    for u in units:
        g = sum(c["games"] for c in u["cmds"])
        if cur and n + g > cap:
            jobs.append({"units": cur, "games": n})
            cur, n = [], 0
        cur.append(u["name"])
        n += g
    if cur:
        jobs.append({"units": cur, "games": n})
    for i, j in enumerate(jobs):
        j["name"] = f"cce-{rnd}-{i:02d}"
    return jobs


if __name__ == "__main__":
    rnd, commit = sys.argv[1], sys.argv[2]
    units = build()
    jobs = pack(units, rnd)
    for j in jobs:
        j["commit"] = commit
    (HERE / f"manifest_{rnd}.json").write_text(json.dumps({"round": rnd, "commit": commit, "units": units, "jobs": jobs}, ensure_ascii=False, indent=1), encoding="utf-8")
    print(len(units), "units", len(jobs), "jobs", sum(j["games"] for j in jobs), "games", "max", max_total("deep_sea"), max_total("sami"))
    for u in units:
        if u["kind"] in ("group", "combo", "full"):
            print(u["name"], u["level"], u["contract"])


# 调后（12-17 v2.0）分数表：复测沿用 pre 的同一份单元（同组合、同种子），只换提交和等级
NEW = {"intel": [1, 2], "scatter": [3], "spec": [2, 3], "erosion": [1, 3], "cover": [1, 2], "burden": [2, 4], "medshort": [1],
       "scarce": [2], "ban_cls": [2, 3], "ult_cap": [1, 3], "active": [2, 4], "stim": [2, 4], "antimob": [1], "hunt": [3, 7],
       "snipe": [1, 2], "advmob": [2, 4], "inert": [2, 3], "residue": [3, 5], "boss_hp": [1, 3, 4],
       "candle": [1, 3], "abyss": [1, 2], "flood": [2]}
NEW_TH = {"deep_sea": {}, "sami": {"intel": [1, 3], "advmob": [1, 2], "boss_hp": [1, 2, 3], "inert": [1]}}


def post_from_pre(commit):
    M = json.loads((HERE / "manifest_pre.json").read_text(encoding="utf-8"))
    for u in M["units"]:
        t = dict(NEW, **NEW_TH[u["theme"]])
        u["level"] = sum(t[e][int(k) - 1] for e, k in (x.split(":") for x in u["contract"].split(",") if x)) if u["contract"] else 0
    for j in M["jobs"]:
        j["name"] = j["name"].replace("cce-pre-", "cce-post-")
        j["commit"] = commit
    M["round"], M["commit"] = "post", commit
    (HERE / "manifest_post.json").write_text(json.dumps(M, ensure_ascii=False, indent=1), encoding="utf-8")
    return M
