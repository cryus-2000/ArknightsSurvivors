"""docs/440 补充分析：
1. 每个组合的有效级误差（Fisher 信息：se_δ = 1 / sqrt(Σp(1−p))），标出 |有效 − 标称| > 2·se 的组合；
2. 加性联合回归：基线 + 单档 + 曲线组合（不含满选）全部局一起拟合
   logit P(胜) = 开局 + 种子 − Σ β_k·[条目档 k]，β/u 即该档「在组合里」的平均级数。
用法：python tools/audit440/analyze2.py [结果根目录，缺省 build/audit440]
"""
import math
import sys
from collections import defaultdict

import numpy as np

import analyze as A


def combo_se(games, eta, lv):
    d = lv * A.U
    info = sum(p * (1 - p) for p in (1 / (1 + math.exp(-(eta(g["start"], g["seed"]) - d))) for g in games))
    return 1 / math.sqrt(max(info, 1e-9)) / A.U


def joint(rows, keys, ridge=0.05):
    """rows: (start, seed, set(keys), win)"""
    starts = sorted({r[0] for r in rows})
    seeds = sorted({r[1] for r in rows})
    si = {s: i for i, s in enumerate(starts)}
    di = {s: i for i, s in enumerate(seeds)}
    ki = {k: i for i, k in enumerate(keys)}
    nf = len(starts) + len(seeds) - 1
    p = nf + len(keys)
    X = np.zeros((len(rows), p))
    y = np.zeros(len(rows))
    for n, (st, sd, ks, w) in enumerate(rows):
        X[n, si[st]] = 1
        if di[sd] > 0:
            X[n, len(starts) + di[sd] - 1] = 1
        for k in ks:
            X[n, nf + ki[k]] = 1
        y[n] = w
    b = np.zeros(p)
    pen = np.full(p, ridge)
    for _ in range(200):
        mu = 1 / (1 + np.exp(-(X @ b)))
        H = X.T @ (X * (mu * (1 - mu))[:, None]) + np.diag(pen)
        st = np.linalg.solve(H, X.T @ (y - mu) - pen * b)
        b += st
        if np.abs(st).max() < 1e-8:
            break
    cov = np.linalg.inv(H)
    return {k: (-b[nf + i] / A.U, math.sqrt(cov[nf + i, nf + i]) / A.U) for k, i in ki.items()}


def parse(c):
    return set(x for x in c.split(",") if x) if c else set()


def main():
    root = sys.argv[1] if len(sys.argv) > 1 else "build/audit440"
    R = A.load(root)
    out = []
    P = out.append
    for th, pfx in (("deep_sea", "ds"), ("sami", "sm")):
        base = R.get(f"{pfx}-base", [])
        if not base:
            continue
        eta = A.base_eta(base)
        P(f"\n## {th} 组合离群（|有效 − 标称| > 2·se）")
        P("| 组合 | 标称 | 胜/局 | 有效级 ± se | 差 | 条目 |")
        P("|---|---|---|---|---|---|")
        rows = [(g["start"], g["seed"], set(), g["win"]) for g in base]
        keys = set()
        for name, u in A.UNITS.items():
            if u["theme"] != th or u["kind"] not in ("tier", "combo"):
                continue
            g = R.get(name, [])
            if not g:
                continue
            ks = parse(u["contract"])
            if u["kind"] == "combo" and u.get("bucket") == "full":
                continue
            keys |= ks
            rows += [(x["start"], x["seed"], ks, x["win"]) for x in g]
            if u["kind"] == "combo":
                lv, cens = A.eff_level(g, eta)
                se = combo_se(g, eta, lv)
                nom = u["level"]
                d = lv - nom
                if (not cens and abs(d) > 2 * se) or (cens and lv - nom > 2 * se):
                    P(f"| {name} | {nom} | {sum(x['win'] for x in g)}/{len(g)} | {'≥' if cens else ''}{lv:.1f} ± {se:.1f} | {d:+.1f} | {u['contract']} |")
        keys = sorted(keys)
        J = joint(rows, keys)
        P(f"\n## {th} 加性联合回归（{len(rows)} 局，不含满选）")
        P("| 条目档 | 表上 | 联合估计级 ± se | 差 | z |")
        P("|---|---|---|---|---|")
        for k in keys:
            e, t = k.split(":")
            tab = A.TABLE[e][int(t) - 1]
            lv, se = J[k]
            z = (lv - tab) / se
            P(f"| {e} {'ⅠⅡⅢ'[int(t)-1]} | {tab} | {lv:+.1f} ± {se:.1f} | {lv - tab:+.1f} | {z:+.1f}{' ←' if abs(z) >= 2 else ''} |")
    print("\n".join(out))


if __name__ == "__main__":
    main()
