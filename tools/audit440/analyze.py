"""docs/440 分析：读 cloud-results/cca-* 的批跑 JSON，输出单档折级、分桶难度曲线、组合叠加、常规回归。

python tools/audit440/analyze.py [结果根目录，缺省 build/audit440]   （根目录下放各 cloud-results 分支取出的 cloud-results/cca-XX/cca/<tag>/*.json）
口径同 docs/425 §14.5：u = 0.136 logit / 级；配对 = 开局 + 种子固定效应的逻辑回归。
"""
import json
import math
import re
import sys
from collections import defaultdict
from pathlib import Path

import numpy as np

U = 0.136
HERE = Path(__file__).parent
MAN = json.loads((HERE / "manifest.json").read_text(encoding="utf-8"))
UNIT_NAMES = {u["name"] for u in MAN["units"]}
UNITS = {u["name"]: u for u in MAN["units"]}
TABLE = {  # 表上分数 v1.2
    "intel": [1, 3], "scatter": [6, 17], "spec": [2, 4], "erosion": [2, 5], "cover": [1, 2],
    "burden": [2, 4], "medshort": [1], "scarce": [2], "ban_cls": [2, 3], "ult_cap": [2, 4],
    "active": [3, 6], "stim": [3, 5], "antimob": [1], "hunt": [5, 13], "snipe": [2, 3],
    "advmob": [3, 7], "inert": [3, 4], "residue": [5, 8], "boss_hp": [2, 4, 6],
    "candle": [3, 6], "abyss": [1, 2], "flood": [3],
}


def load(root):
    recs = defaultdict(list)
    for f in Path(root).rglob("*.json"):
        if "/cca/" not in f.as_posix() and "\\cca\\" not in str(f):
            continue
        try:
            d = json.loads(f.read_text(encoding="utf-8"))
        except Exception:
            continue
        tag = d.get("args", {}).get("tag", "")
        # 部分云端代理把组合的 tag 写成单元名本身（漏了 -i），先按清单精确匹配
        unit = tag if tag in UNIT_NAMES else re.sub(r"-\d+$", "", tag)
        for r in d.get("records", []):
            x = r.get("data") or {}
            if "win" not in x:
                continue
            recs[unit].append({"start": r["squad"][0], "seed": int(r["seed"]), "win": bool(x["win"]),
                               "t": float(x.get("t", 0) or 0)})
    return recs


def logit_fit(rows, ridge=0.05):
    """rows: list of (start, seed, x_treat(0/1), win). 返回 β_treat, se。开局 + 种子固定效应，弱岭防分离。"""
    starts = sorted({r[0] for r in rows})
    seeds = sorted({r[1] for r in rows})
    si = {s: i for i, s in enumerate(starts)}
    di = {s: i for i, s in enumerate(seeds)}
    p = 1 + len(starts) + len(seeds) - 1
    X = np.zeros((len(rows), p))
    y = np.zeros(len(rows))
    for k, (st, sd, tr, w) in enumerate(rows):
        X[k, 0] = tr
        X[k, 1 + si[st]] = 1
        j = di[sd]
        if j > 0:
            X[k, len(starts) + j] = 1
        y[k] = w
    b = np.zeros(p)
    pen = np.full(p, ridge)
    pen[0] = 1e-6
    for _ in range(100):
        eta = X @ b
        mu = 1 / (1 + np.exp(-eta))
        W = mu * (1 - mu)
        H = X.T @ (X * W[:, None]) + np.diag(pen)
        g = X.T @ (y - mu) - pen * b
        step = np.linalg.solve(H, g)
        b += step
        if np.abs(step).max() < 1e-8:
            break
    cov = np.linalg.inv(H)
    return float(b[0]), float(math.sqrt(cov[0, 0]))


def base_eta(base):
    """基线局拟合开局 + 种子效应，返回 (start, seed) -> η（未出现的种子用开局均值）"""
    starts = sorted({r["start"] for r in base})
    seeds = sorted({r["seed"] for r in base})
    rows = [(r["start"], r["seed"], 0, r["win"]) for r in base]
    si = {s: i for i, s in enumerate(starts)}
    di = {s: i for i, s in enumerate(seeds)}
    p = len(starts) + len(seeds) - 1
    X = np.zeros((len(rows), p)); y = np.zeros(len(rows))
    for k, (st, sd, _, w) in enumerate(rows):
        X[k, si[st]] = 1
        if di[sd] > 0:
            X[k, len(starts) + di[sd] - 1] = 1
        y[k] = w
    b = np.zeros(p)
    for _ in range(100):
        mu = 1 / (1 + np.exp(-(X @ b)))
        H = X.T @ (X * (mu * (1 - mu))[:, None]) + np.eye(p) * 0.3
        st = np.linalg.solve(H, X.T @ (y - mu) - 0.3 * b)
        b += st
        if np.abs(st).max() < 1e-8:
            break

    def eta(start, seed):
        v = b[si[start]]
        if seed in di and di[seed] > 0:
            v += b[len(starts) + di[seed] - 1]
        return v
    return eta


def eff_level(games, eta):
    """解 Σσ(η−δ) = 胜局，返回 (级, 级下限标记)"""
    w = sum(g["win"] for g in games)
    es = [eta(g["start"], g["seed"]) for g in games]
    target = w if w > 0 else 0.5
    lo, hi = -10.0, 30.0
    for _ in range(80):
        mid = (lo + hi) / 2
        s = sum(1 / (1 + math.exp(-(e - mid))) for e in es)
        if s > target:
            lo = mid
        else:
            hi = mid
    return (lo + hi) / 2 / U, w == 0


def pct(a):
    return f"{100 * a:.1f}%"


def main():
    root = sys.argv[1] if len(sys.argv) > 1 else "build/audit440"
    R = load(root)
    out = []
    P = out.append
    for th, pfx in (("deep_sea", "ds"), ("sami", "sm")):
        base = R.get(f"{pfx}-base", [])
        if not base:
            continue
        P(f"\n## {th} 基线 {len(base)} 局 胜率 {pct(np.mean([g['win'] for g in base]))}")
        P("| 档 | 表上 | 局数 | 胜率 | 实测级 ± 误差 | 差 |")
        P("|---|---|---|---|---|---|")
        for name, u in UNITS.items():
            if u["kind"] != "tier" or u["theme"] != th:
                continue
            g = R.get(name, [])
            if not g:
                P(f"| {name} | | 0 | 缺 | | |")
                continue
            e, t = u["contract"].split(":")
            tab = TABLE[e][int(t) - 1]
            rows = [(r["start"], r["seed"], 0, r["win"]) for r in base] + [(r["start"], r["seed"], 1, r["win"]) for r in g]
            b, se = logit_fit(rows)
            lv, lse = -b / U, se / U
            P(f"| {e} {'ⅠⅡⅢ'[int(t)-1]} | {tab} | {len(g)} | {pct(np.mean([x['win'] for x in g]))} | {lv:+.1f} ± {lse:.1f} | {lv - tab:+.1f} |")
        eta = base_eta(base)
        # 组合
        P(f"\n### {th} 组合（叠加 / 曲线）")
        P("| 组合 | 标称级 | 局数 | 胜 | 有效级 | 败局存活中位 s | 条目 |")
        P("|---|---|---|---|---|---|---|")
        buckets = defaultdict(list)
        for name, u in UNITS.items():
            if u["kind"] != "combo" or u["theme"] != th:
                continue
            g = R.get(name, [])
            if not g:
                continue
            lv, floor = eff_level(g, eta)
            lost = sorted(x["t"] for x in g if not x["win"])
            med = lost[len(lost) // 2] if lost else float("nan")
            buckets[u["bucket"]].append((u, g))
            P(f"| {name} | {u['level']} | {len(g)} | {sum(x['win'] for x in g)} | {'≥' if floor else ''}{lv:.1f} | {med:.0f} | {u['contract'][:90]} |")
        P(f"\n### {th} 难度曲线（分桶）")
        P("| 桶 | 组合数 | 局数 | 胜率 | 标称均值 | 有效级 | 败局存活中位 s | 撑过 8 分钟 |")
        P("|---|---|---|---|---|---|---|---|")
        P(f"| 0（基线） | — | {len(base)} | {pct(np.mean([x['win'] for x in base]))} | 0 | 0 | {sorted(x['t'] for x in base if not x['win'])[len([x for x in base if not x['win']])//2]:.0f} | {pct(np.mean([x['t'] >= 480 or x['win'] for x in base]))} |")
        for bk in sorted(buckets, key=lambda s: (s == "full", int(s.split("-")[0]) if s != "full" else 999)):
            items = buckets[bk]
            allg = [x for _, g in items for x in g]
            lv, floor = eff_level(allg, eta)
            lost = sorted(x["t"] for x in allg if not x["win"])
            med = lost[len(lost) // 2] if lost else float("nan")
            nom = np.mean([u["level"] for u, _ in items])
            P(f"| {bk} | {len(items)} | {len(allg)} | {pct(np.mean([x['win'] for x in allg]))} | {nom:.1f} | {'≥' if floor else ''}{lv:.1f} | {med:.0f} | {pct(np.mean([x['t'] >= 480 or x['win'] for x in allg]))} |")
    # 常规回归
    P("\n## 常规回归（无 --contract）")
    # reg-main = origin/main 3567d55fa（首轮，对照选错）；reg-main2 = 本地 main 245cef3a1（ci/main-245cef3a1，补测）
    P("| 对照 | 主题 | main 局数 / 胜率 | 整合版 局数 / 胜率 | 同种子配对 胜→负 / 负→胜 | 结局相同 | 用时完全相同 |")
    P("|---|---|---|---|---|---|---|")
    for mk, pfx, th in (("main2", "ds", "水月"), ("main2", "sm", "萨米"), ("main", "ds", "水月"), ("main", "sm", "萨米")):
        a = {(r["start"], r["seed"]): r for r in R.get(f"reg-{mk}-{pfx}", [])}
        b = {(r["start"], r["seed"]): r for r in R.get(f"reg-integ-{pfx}", [])}
        ks = sorted(set(a) & set(b))
        if not ks:
            continue
        wl = sum(a[k]["win"] and not b[k]["win"] for k in ks)
        lw = sum(b[k]["win"] and not a[k]["win"] for k in ks)
        same = sum(a[k]["win"] == b[k]["win"] for k in ks)
        tsame = sum(abs(a[k]["t"] - b[k]["t"]) < 0.01 for k in ks)
        P(f"| {'245cef3a1' if mk == 'main2' else '3567d55fa'} | {th} | {len(a)} / {pct(np.mean([r['win'] for r in a.values()]))} | {len(b)} / {pct(np.mean([r['win'] for r in b.values()]))} | {wl} / {lw} | {same}/{len(ks)} | {tsame}/{len(ks)} |")
    print("\n".join(out))


if __name__ == "__main__":
    main()
