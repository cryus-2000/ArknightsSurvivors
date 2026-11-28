#!/usr/bin/env python3
"""危机合约校准（docs/425 §3）：随机组合批跑命令生成 + 逻辑回归定危机等级。

不改游戏代码：合约条目全部用 --bal=difficulty/standard/<键>=<值> 拼在常规档（--tier=0）上。

  python tools/contract_calib.py table                     # 打印条目表与每档 --bal
  python tools/contract_calib.py gen --out build/cc_calib  # 生成 S0 / S1 各份云端命令（run_<份>.sh）与 manifest.json
  python tools/contract_calib.py fit --res <目录或 json…>   # 读批跑 json，拟合每档 β，换算危机等级，写报告

合约由 seed 决定（S1_SEED0 + i），gen / fit 用同一函数重建，可复现。
"""
from __future__ import annotations

import argparse
import glob
import json
import math
import os
import random
import sys

# 常规档自带的倍率（balance.json difficulty/standard）：合约的「+N%」乘在它上面
STD_ENEMY_HP = 1.14

# 水月可跑的 13 条（通用 10 + 水月 3），每档写入的键；值是绝对值（不是增量）。guess = 初始猜测风险（docs/425 §1.2）
ENTRIES: list[dict] = [
    {"id": "huoxing", "name": "源石环境：活性", "tiers": [
        {"enemy_hp": STD_ENEMY_HP * 1.2},
        {"enemy_hp": STD_ENEMY_HP * 1.45, "boss_fight_enemy_hp": STD_ENEMY_HP},
        {"enemy_hp": STD_ENEMY_HP * 1.7, "boss_fight_enemy_hp": STD_ENEMY_HP}], "guess": [2, 3, 5]},
    {"id": "ciji", "name": "源石环境：刺激", "tiers": [
        {"enemy_dmg": 1.15}, {"enemy_dmg": 1.3}, {"enemy_dmg": 1.45}], "guess": [2, 4, 6]},
    {"id": "affix", "name": "敌方词条", "tiers": [
        {"affix_start": 300, "affix_max": 0.45}, {"affix_start": 240, "affix_max": 0.55}], "guess": [1, 2]},
    {"id": "bosshp", "name": "Boss 强化", "tiers": [
        {"boss_hp": 1.15}, {"boss_hp": 1.35}, {"boss_hp": 1.35, "final_boss_hp": 1.3}], "guess": [1, 2, 4]},
    {"id": "bosswarn", "name": "Boss 迅击", "tiers": [
        {"boss_warn": 0.85}, {"boss_warn": 0.75, "boss_dmg": 1.15}], "guess": [1, 3]},
    {"id": "buxi", "name": "不息", "tiers": [{"final_stop_mobs": 0}], "guess": [4]},
    {"id": "qinshi", "name": "源石环境：侵蚀", "tiers": [{"max_hp": 0.9}, {"max_hp": 0.8}], "guess": [1, 3]},
    {"id": "duoxing", "name": "源石环境：惰性", "tiers": [
        {"ctrl_start": 300}, {"ctrl_start": 180, "frost_max": 1}], "guess": [1, 2]},
    {"id": "shentou", "name": "目标：深度渗透", "tiers": [{"ingot": 0.85}, {"ingot": 0.7}, {"ingot": 0.5}], "guess": [1, 2, 3]},
    {"id": "late", "name": "后期强化", "tiers": [{"dmg_late_cap": 0.5}, {"dmg_late_cap": 0.8}], "guess": [1, 2]},
    {"id": "canzhu", "name": "残烛（水月）", "tiers": [
        {"lamp_hit": 1.3, "oil_drop": 0.7}, {"lamp_hit": 1.6, "oil_drop": 0.4}], "guess": [1, 3]},
    {"id": "manguan", "name": "漫灌（水月）", "tiers": [
        {"horde": 1.2}, {"horde": 1.6, "horde_in_boss": 1}], "guess": [1, 3]},
    {"id": "shenyuan", "name": "深渊之息（水月）", "tiers": [
        {"mire_dmg": 1.3, "nerve_rate": 1.3}, {"mire_dmg": 1.6, "nerve_rate": 1.6, "beacon_every": 1.3}], "guess": [1, 3]},
]
EID = {e["id"]: e for e in ENTRIES}

P_PICK = 0.4        # 每条入选概率
GUESS_CAP = 24      # 初始猜测风险超过这个的组合丢掉重抽（太难的局几乎全输，信息量低）
S1_SEED0 = 1001     # S1 的 seed 从这里起，一个 seed 一张合约（7 名开局各跑一局）
BASE_EXTRA = "--maxt=1000 --theme=deep_sea --meta=0"
S0_ARMS = {"normal": "--tier=0", "high": "--tide=3", "deep": "--tide=10"}   # 常规 / 高压 / 深潮


def contract_for_seed(seed: int) -> dict:
    """seed → {条目 id: 档(1 起)}；可复现。"""
    rng = random.Random(seed * 7919 + 17)
    while True:
        c = {}
        for e in ENTRIES:
            if rng.random() < P_PICK:
                c[e["id"]] = rng.randint(1, len(e["tiers"]))
        if sum(EID[k]["guess"][v - 1] for k, v in c.items()) <= GUESS_CAP:
            return c


def bal_args(c: dict) -> str:
    kv: dict = {}
    for k, v in c.items():
        kv.update(EID[k]["tiers"][v - 1])
    return " ".join(f"--bal=difficulty/standard/{k}={_fmt(x)}" for k, x in sorted(kv.items()))


def _fmt(x) -> str:
    if isinstance(x, float):
        return f"{x:.4f}".rstrip("0").rstrip(".")
    return str(x)


def cmd_line(tag: str, seed: int, seeds: int, extra: str, out: str) -> str:
    return (f'python3 tools/balance_run.py --preset starts --bot expert --seeds {seeds} --seed0 {seed} '
            f'--jobs "$GODOT_MAX_PROCS" --nocache --tag {tag} --out {out} --extra="{extra}"')


def do_table(_a) -> None:
    for e in ENTRIES:
        for i, t in enumerate(e["tiers"]):
            print(f"{e['name']} {'ⅠⅡⅢ'[i]}  猜测 {e['guess'][i]}  {bal_args({e['id']: i + 1})}")


def do_gen(a) -> None:
    os.makedirs(a.out, exist_ok=True)
    chunks: dict[str, list[str]] = {}
    # S0：三档各 seed 1–16 × 7 开局，每 4 个 seed 一条命令（28 局，单条 < 10 分钟）→ 12 条，分 2 份
    s0 = []
    for arm, ex in S0_ARMS.items():
        for q, s in enumerate((1, 5, 9, 13)):
            s0.append(cmd_line(f"cc-s0-{arm}{q}", s, 4, f"{BASE_EXTRA} {ex}", f"build/cloud/cc-s0/{arm}{q}"))
    chunks["s0p0"] = s0[:6]
    chunks["s0p1"] = s0[6:]
    manifest = {}
    n = a.contracts
    per = a.per
    for i in range(n):
        seed = S1_SEED0 + i
        c = contract_for_seed(seed)
        manifest[seed] = c
        part = f"s1p{i // per}"
        extra = f"{BASE_EXTRA} --tier=0 {bal_args(c)}".strip()
        chunks.setdefault(part, []).append(cmd_line(f"cc-s1-{seed}", seed, 1, extra, f"build/cloud/cc-{part}/c{seed}"))
    for part, lines in chunks.items():
        with open(os.path.join(a.out, f"run_{part}.sh"), "w", encoding="utf-8", newline="\n") as f:
            f.write("#!/usr/bin/env bash\nset -u\nsource tools/cloud/env.sh\nexport PYTHONIOENCODING=utf-8\n")
            f.write("\n".join(lines) + "\n")
    with open(os.path.join(a.out, "manifest.json"), "w", encoding="utf-8") as f:
        json.dump({"s1_seed0": S1_SEED0, "contracts": manifest}, f, ensure_ascii=False, indent=1)
    sizes = {k: len(v) for k, v in chunks.items()}
    picks = {e["id"]: 0 for e in ENTRIES}
    for c in manifest.values():
        for k in c:
            picks[k] += 1
    print("份数与命令数：", sizes)
    print("各条目入选张数：", picks)
    print("猜测风险均值：", round(sum(sum(EID[k]["guess"][v - 1] for k, v in c.items()) for c in manifest.values()) / max(1, n), 2))


# ---------- 拟合 ----------

def load_records(paths: list[str]) -> list[dict]:
    files = []
    for p in paths:
        if os.path.isdir(p):
            files += glob.glob(os.path.join(p, "**", "*.json"), recursive=True)
        else:
            files += glob.glob(p)
    out = []
    for fp in files:
        try:
            d = json.load(open(fp, encoding="utf-8"))
        except Exception:
            continue
        if not isinstance(d, dict) or "records" not in d:
            continue
        tag = str(d.get("args", {}).get("tag", ""))
        for r in d["records"]:
            data = r.get("data") or {}
            if "win" not in data:
                continue
            out.append({"tag": tag, "seed": int(r["seed"]), "op": r["squad"][0], "win": bool(data["win"])})
    return out


def logit_fit(X, y, l2=1e-3, iters=60):
    import numpy as np
    X = np.asarray(X, float); y = np.asarray(y, float)
    b = np.zeros(X.shape[1])
    for _ in range(iters):
        p = 1 / (1 + np.exp(-(X @ b)))
        W = p * (1 - p)
        H = X.T @ (X * W[:, None]) + l2 * np.eye(X.shape[1])
        g = X.T @ (y - p) - l2 * b
        step = np.linalg.solve(H, g)
        b += step
        if np.max(np.abs(step)) < 1e-8:
            break
    p = 1 / (1 + np.exp(-(X @ b)))
    H = X.T @ (X * (p * (1 - p))[:, None]) + l2 * np.eye(X.shape[1])
    se = np.sqrt(np.diag(np.linalg.inv(H)))
    return b, se


def do_fit(a) -> None:
    import numpy as np
    recs = load_records(a.res)
    s0 = [r for r in recs if r["tag"].startswith("cc-s0-")]
    s1 = [r for r in recs if r["tag"].startswith("cc-s1-")]
    lines = [f"# 危机合约校准 P0（docs/425 §3）\n", f"读入 S0 {len(s0)} 局、S1 {len(s1)} 局。\n"]
    # S0 三档
    arm_p = {}
    lines.append("## S0 三档（高手机器人、无认知、seed 1–16 × 7 开局）\n\n| 档 | 局数 | 胜率 |\n|---|---|---|")
    for arm in S0_ARMS:
        rs = [r for r in s0 if r["tag"].startswith(f"cc-s0-{arm}")]
        if rs:
            p = sum(r["win"] for r in rs) / len(rs)
            arm_p[arm] = (p, len(rs))
            lines.append(f"| {arm} | {len(rs)} | {p * 100:.1f}% |")
    lines.append("")
    # S1 回归：截距 + 开局固定效应 + 每档虚拟变量（档内累计：选 Ⅱ 时 Ⅰ、Ⅱ 两列都为 1，β 是「再加一档」的增量）
    ops = sorted({r["op"] for r in s1} | {r["op"] for r in s0})
    cols = []
    for e in ENTRIES:
        for t in range(len(e["tiers"])):
            cols.append((e["id"], t + 1))
    X, y = [], []
    rows = [(r, contract_for_seed(r["seed"])) for r in s1]
    # S0 常规档也作为「空合约」样本加入（同一底板）
    rows += [(r, {}) for r in s0 if r["tag"].startswith("cc-s0-normal")]
    for r, c in rows:
        x = [1.0] + [1.0 if r["op"] == o else 0.0 for o in ops[1:]]
        x += [1.0 if c.get(eid, 0) >= t else 0.0 for eid, t in cols]
        X.append(x); y.append(1.0 if r["win"] else 0.0)
    if not X:
        print("没有 S1 数据"); return
    b, se = logit_fit(X, y)
    off = 1 + len(ops) - 1
    beta = {cols[i]: (-b[off + i], se[off + i]) for i in range(len(cols))}   # 取负：难度效应为正
    # 单位：常规 → 深潮 的 logit 差 ÷ 18
    def lg(p):
        p = min(max(p, 1e-3), 1 - 1e-3)
        return math.log(p / (1 - p))
    u = None
    if "normal" in arm_p and "deep" in arm_p:
        u = (lg(arm_p["normal"][0]) - lg(arm_p["deep"][0])) / 18.0
    lines.append(f"## 单位\n\nu = (logit 常规 − logit 深潮) ÷ 18 = {u:.4f} logit / 级\n" if u else "## 单位\n\n缺 S0，无法定单位\n")
    if arm_p.get("high") and u:
        lines.append(f"高压折合 {(lg(arm_p['normal'][0]) - lg(arm_p['high'][0])) / u:.1f} 级。\n")
    lines.append("## 每档效应与危机等级（累计）\n")
    lines.append("| 合约 | 档 | 增量 β（logit，±1 标准误） | 累计 β | 累计折级 | 初版危机等级 | 初始猜测 |")
    lines.append("|---|---|---|---|---|---|---|")
    table = {}
    for e in ENTRIES:
        cum = 0.0; cvar = 0.0; prev = 0
        for t in range(len(e["tiers"])):
            bb, ss = beta[(e["id"], t + 1)]
            cum += bb; cvar += ss * ss
            lv = cum / u if u else float("nan")
            # 初版定分：四舍五入，至少 1，档间至少 +1
            score = max(prev + 1, int(round(lv))) if u else 0
            if u and lv <= 0:
                score_txt = f"{score}（实测 ≤ 0，白给分嫌疑）"
            else:
                score_txt = str(score)
            prev = score
            table.setdefault(e["id"], []).append(score)
            lines.append(f"| {e['name']} | {'ⅠⅡⅢ'[t]} | {bb:+.3f} ± {ss:.3f} | {cum:+.3f} ± {math.sqrt(cvar):.3f} | "
                         f"{lv:.1f} | {score_txt} | {e['guess'][t]} |")
    lines.append("")
    # 复核：所有 S1 合约的预测 vs 实测（按初版分数分桶）
    if u:
        lines.append("## 复核：按初版合约等级分桶的实测胜率\n\n| 合约等级 | 局数 | 实测胜率 |\n|---|---|---|")
        buckets: dict[int, list[bool]] = {}
        for r, c in rows:
            lvl = sum(table[k][v - 1] for k, v in c.items())
            buckets.setdefault(min(lvl // 4 * 4, 28), []).append(r["win"])
        for k in sorted(buckets):
            v = buckets[k]
            lines.append(f"| {k}–{k + 3}{'+' if k == 28 else ''} | {len(v)} | {sum(v) / len(v) * 100:.1f}% |")
        lines.append("")
    rep = "\n".join(lines)
    print(rep)
    if a.out:
        os.makedirs(os.path.dirname(a.out) or ".", exist_ok=True)
        open(a.out, "w", encoding="utf-8").write(rep)
        json.dump({"u": u, "s0": arm_p, "table": table,
                   "beta": {f"{k[0]}:{k[1]}": v for k, v in beta.items()}},
                  open(os.path.splitext(a.out)[0] + ".json", "w", encoding="utf-8"), ensure_ascii=False, indent=1)


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sp = ap.add_subparsers(dest="cmd", required=True)
    sp.add_parser("table")
    g = sp.add_parser("gen")
    g.add_argument("--out", default="build/cc_calib")
    g.add_argument("--contracts", type=int, default=288)
    g.add_argument("--per", type=int, default=32, help="每份云端任务的合约数（×7 局）")
    f = sp.add_parser("fit")
    f.add_argument("--res", nargs="+", required=True)
    f.add_argument("--out", default="build/cc_calib/report.md")
    a = ap.parse_args()
    {"table": do_table, "gen": do_gen, "fit": do_fit}[a.cmd](a)


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    main()
