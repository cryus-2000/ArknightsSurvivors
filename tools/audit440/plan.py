"""docs/440 危机合约数值复测：生成云端批跑单元与例行任务分包（manifest.json）。

单元 = 一组 balance_run 命令（同一提交）；例行任务 = 若干单元，约 224 局。
python tools/audit440/plan.py  → tools/audit440/manifest.json
"""
import json
import random
from pathlib import Path

INTEG = "7fd5fce98"
MAIN = "3567d55fa"
HERE = Path(__file__).parent

# 板上条目（v1.2，contract_data.gd）：id -> (各档级, cal)
GEN = {
    "intel": ([1, 3], "ok"), "scatter": ([6, 17], "ok"), "spec": ([2, 4], "ok"),
    "erosion": ([2, 5], "ok"), "cover": ([1, 2], "ok"), "burden": ([2, 4], "judged"),
    "medshort": ([1], "ok"), "scarce": ([2], "ok"), "ban_cls": ([2, 3], "judged"),
    "ult_cap": ([2, 4], "judged"), "active": ([3, 6], "ok"), "stim": ([3, 5], "ok"),
    "antimob": ([1], "ok"), "hunt": ([5, 13], "ok"), "snipe": ([2, 3], "ok"),
    "advmob": ([3, 7], "ok"), "inert": ([3, 4], "ok"), "residue": ([5, 8], "ok"),
    "boss_hp": ([2, 4, 6], "ok"),
}
THEME = {
    "deep_sea": {"candle": ([3, 6], "ok"), "abyss": ([1, 2], "ok"), "flood": ([3], "ok")},
    "sami": {},
}


def entries(th):
    d = dict(GEN)
    d.update(THEME[th])
    return d


def max_total(th):
    return sum(v[0][-1] for v in entries(th).values())


def extra(th, contract):
    s = f"--maxt=1000 --theme={th} --meta=0"
    if contract is not None:
        s += f" --contract={contract}"
    return s


def cmd(tag, th, contract, seed0, seeds):
    return {"tag": tag, "seed0": seed0, "seeds": seeds, "games": 7 * seeds,
            "extra": extra(th, contract)}


def unit112(name, th, contract):
    """同 S13/S14：seed0 1/5/9/13 × seeds 4 × 7 开局 = 112 局"""
    return {"name": name, "theme": th, "contract": contract,
            "cmds": [cmd(f"{name}-{i}", th, contract, 1 + 4 * i, 4) for i in range(4)]}


def combos(th, lo, hi, n, rng, kmin=1, kmax=99):
    es = {k: v for k, v in entries(th).items() if v[1] == "ok"}
    keys = sorted(es)
    out, seen = [], set()
    tries = 0
    while len(out) < n and tries < 200000:
        tries += 1
        k = rng.randint(kmin, min(kmax, len(keys)))
        pick = rng.sample(keys, k)
        c = {e: rng.randint(1, len(es[e][0])) for e in pick}
        lv = sum(es[e][0][t - 1] for e, t in c.items())
        sig = tuple(sorted(c.items()))
        if lo <= lv <= hi and sig not in seen:
            seen.add(sig)
            out.append((lv, c))
    assert len(out) == n, (th, lo, hi, len(out))
    return out


def cstr(c):
    return ",".join(f"{e}:{t}" for e, t in sorted(c.items()))


def build():
    rng = random.Random(440)
    units = []
    for th, tiers in (("deep_sea", None), ("sami", ["hunt:1", "hunt:2", "scatter:2", "residue:2", "snipe:2", "boss_hp:3", "active:2", "advmob:2"])):
        pfx = "ds" if th == "deep_sea" else "sm"
        units.append(dict(unit112(f"{pfx}-base", th, ""), commit=INTEG, kind="base"))
        if tiers is None:
            tiers = [f"{e}:{t + 1}" for e, v in entries(th).items() if v[1] == "ok" for t in range(len(v[0]))]
        for t in tiers:
            u = unit112(f"{pfx}-{t.replace(':', '')}", th, t)
            units.append(dict(u, commit=INTEG, kind="tier"))
    # 难度曲线 + 叠加：分桶随机组合，每组合 7 开局 × 2 种子（种子落在基线的 1–16 内，可配对）
    for th in ("deep_sea", "sami"):
        pfx = "ds" if th == "deep_sea" else "sm"
        mx = max_total(th)
        buckets = [(1, 3, 8, 1, 3), (4, 7, 8, 1, 3), (8, 11, 8, 3, 5), (12, 15, 8, 3, 5),
                   (16, 23, 8, 3, 6), (24, 35, 8, 4, 9), (36, 59, 4, 6, 99), (60, mx - 1, 4, 10, 99)]
        for lo, hi, n, kmin, kmax in buckets:
            cs = combos(th, lo, hi, n, rng, kmin, kmax)
            for j, (lv, c) in enumerate(cs):
                name = f"{pfx}-L{lo}-{j}"
                s0 = 1 + 2 * ((j + lo) % 8)
                units.append({"name": name, "theme": th, "contract": cstr(c), "commit": INTEG,
                              "kind": "combo", "bucket": f"{lo}-{hi}", "level": lv,
                              "cmds": [cmd(name, th, cstr(c), s0, 2)]})
        full = {e: len(v[0]) for e, v in entries(th).items()}
        name = f"{pfx}-full"
        units.append({"name": name, "theme": th, "contract": cstr(full), "commit": INTEG,
                      "kind": "combo", "bucket": "full", "level": mx,
                      "cmds": [cmd(f"{name}-{i}", th, cstr(full), 1 + 4 * i, 4) for i in range(2)]})
    # 常规回归（不带 --contract）：main vs 整合版，seed 1–32
    for commit, cn in ((MAIN, "main"), (INTEG, "integ")):
        for th in ("deep_sea", "sami"):
            pfx = "ds" if th == "deep_sea" else "sm"
            name = f"reg-{cn}-{pfx}"
            units.append({"name": name, "theme": th, "contract": None, "commit": commit, "kind": "reg",
                          "cmds": [cmd(f"{name}-{i}", th, None, 1 + 4 * i, 4) for i in range(8)]})
    return units


def pack(units, cap=224):
    jobs = []
    for commit in (INTEG, MAIN):
        cur, n = [], 0
        for u in units:
            if u["commit"] != commit:
                continue
            g = sum(c["games"] for c in u["cmds"])
            if cur and n + g > cap:
                jobs.append({"commit": commit, "units": cur, "games": n})
                cur, n = [], 0
            cur.append(u["name"])
            n += g
        if cur:
            jobs.append({"commit": commit, "units": cur, "games": n})
    for i, j in enumerate(jobs):
        j["name"] = f"cca-{i:02d}"
    return jobs


if __name__ == "__main__":
    units = build()
    jobs = pack(units)
    (HERE / "manifest.json").write_text(json.dumps({"units": units, "jobs": jobs}, ensure_ascii=False, indent=1), encoding="utf-8")
    tot = sum(j["games"] for j in jobs)
    print(len(units), "units", len(jobs), "jobs", tot, "games")
    for j in jobs:
        print(j["name"], j["commit"], j["games"], " ".join(j["units"])[:150])
