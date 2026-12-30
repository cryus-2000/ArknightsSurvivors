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
    # 这条现在没有效果：普通怪伤害 10-29 起只走 dmg_curve，dmg_late_cap 12-31 连代码一起删了。留着是为了 seed → 合约的对应不变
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

# S2（docs/425 §3.4）：白给分档改效果 + 复核档，各在常规上跑 seed 1–16 × 7 开局，和 S0 常规同 seed 配对。
# 值同 ENTRIES 写绝对值。后期强化（dmg_late_cap）在 10:00 内够不到上限，现有键修不了，不进 S2（移到 P1 新旋钮）。
S2_ARMS: dict[str, dict] = {
    "buxi2":  {"name": "不息（改：终局杂兵生命 +60%）", "kv": {"final_stop_mobs": 0, "boss_fight_enemy_hp": STD_ENEMY_HP * 1.6}},
    "duox2":  {"name": "源石环境：惰性 Ⅱ（改：2:00 起、寒霜 2 层冻结）", "kv": {"ctrl_start": 120, "frost_max": 2}},
    "elite1": {"name": "精英频出 Ⅰ（替深度渗透：精英间隔 −25%）", "kv": {"elite_interval": 0.75}},
    "elite2": {"name": "精英频出 Ⅱ（精英间隔 −50%）", "kv": {"elite_interval": 0.5}},
    "mg1":    {"name": "漫灌 Ⅰ（改：只开 Boss 在场时大群照常来袭）", "kv": {"horde_in_boss": 1}},
    "boss1":  {"name": "Boss 强化 Ⅰ（复核：Boss 生命 +15%）", "kv": {"boss_hp": 1.15}},
}
S0X_SEEDS = (17, 21, 25, 29)   # S2 同时给三档锚点补 seed 17–32（tag 仍是 cc-s0-*，fit 自动并入）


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
    # S2：6 个改档 × seed 1–16 + 三档锚点补 seed 17–32，每条 28 局 → 36 条，每份 6 条
    s2 = []
    for arm, d in S2_ARMS.items():
        kv = " ".join(f"--bal=difficulty/standard/{k}={_fmt(x)}" for k, x in sorted(d["kv"].items()))
        for q, s in enumerate((1, 5, 9, 13)):
            s2.append(cmd_line(f"cc-s2-{arm}{q}", s, 4, f"{BASE_EXTRA} --tier=0 {kv}", f"build/cloud/cc-s2/{arm}{q}"))
    for arm, ex in S0_ARMS.items():
        for q, s in enumerate(S0X_SEEDS, start=4):
            s2.append(cmd_line(f"cc-s0-{arm}{q}", s, 4, f"{BASE_EXTRA} {ex}", f"build/cloud/cc-s0x/{arm}{q}"))
    for i in range(0, len(s2), 6):
        chunks[f"s2p{i // 6}"] = s2[i:i + 6]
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
    lines.append("## S0 三档（高手机器人、无认知、7 开局 × 全部 seed）\n\n| 档 | 局数 | 胜率 |\n|---|---|---|")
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
    # 单位：两种锚点各算一次（锚点待用户定，docs/425 §0 第 5 条）
    #   A：u = (logit 常规 − logit 深潮) ÷ 18；B：u = (logit 常规 − logit 高压) ÷ 6
    #   u 的标准误按二项 logit 方差 1/(n p (1−p)) 合成
    def lg(p):
        p = min(max(p, 1e-3), 1 - 1e-3)
        return math.log(p / (1 - p))

    def lvar(arm):
        p, n = arm_p[arm]
        p = min(max(p, 1e-3), 1 - 1e-3)
        return 1.0 / (n * p * (1 - p))
    anchors = {}
    for key, arm, lvls in (("深潮=18", "deep", 18.0), ("高压=6", "high", 6.0)):
        if "normal" in arm_p and arm in arm_p:
            uu = (lg(arm_p["normal"][0]) - lg(arm_p[arm][0])) / lvls
            anchors[key] = (uu, math.sqrt(lvar("normal") + lvar(arm)) / lvls)
    u = anchors.get("深潮=18", (None,))[0]
    lines.append("## 单位（两种锚点）\n\n| 锚点 | u（logit / 级） | ±1 标准误 | 相对误差 | 另一档折合 |\n|---|---|---|---|---|")
    for key, (uu, us) in anchors.items():
        other = ("高压", "high") if key.startswith("深潮") else ("深潮", "deep")
        o = (lg(arm_p["normal"][0]) - lg(arm_p[other[1]][0])) / uu
        lines.append(f"| {key} | {uu:.4f} | {us:.4f} | {us / uu * 100:.0f}% | {other[0]} ≈ {o:.1f} 级 |")
    lines.append("")
    lines.append("## 每档效应与危机等级（累计；级数 ± 含 β 与 u 两部分误差）\n")
    hdr = "| 合约 | 档 | 增量 β（logit ±1 SE） | 累计 β |"
    for key in anchors:
        hdr += f" 折级（{key}） | 初版等级（{key}） |"
    lines.append(hdr + " 初始猜测 |")
    lines.append("|---|---|---|---|" + "---|---|" * len(anchors) + "---|")
    table = {}
    tables = {key: {} for key in anchors}
    for e in ENTRIES:
        cum = 0.0; cvar = 0.0; prev = {key: 0 for key in anchors}
        for t in range(len(e["tiers"])):
            bb, ss = beta[(e["id"], t + 1)]
            cum += bb; cvar += ss * ss
            row = f"| {e['name']} | {'ⅠⅡⅢ'[t]} | {bb:+.3f} ± {ss:.3f} | {cum:+.3f} ± {math.sqrt(cvar):.3f} |"
            for key, (uu, us) in anchors.items():
                lv = cum / uu
                lse = math.sqrt(cvar / uu ** 2 + (cum * us / uu ** 2) ** 2)
                # 初版定分：四舍五入，至少 1，档间至少 +1
                score = max(prev[key] + 1, int(round(lv)))
                prev[key] = score
                tables[key].setdefault(e["id"], []).append(score)
                row += f" {lv:.1f} ± {lse:.1f} | {score}{'（实测 ≤ 0，白给分嫌疑）' if lv <= 0 else ''} |"
            lines.append(row + f" {e['guess'][t]} |")
    table = tables.get("深潮=18", {})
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
    # S2：改档 / 复核档，与 S0 常规 seed 1–16 同 seed 配对；开局 + seed 固定效应
    s2 = [r for r in recs if r["tag"].startswith("cc-s2-")]
    if s2 and anchors:
        base = [r for r in s0 if r["tag"].startswith("cc-s0-normal") and r["seed"] <= 16]
        arms = [a2 for a2 in S2_ARMS if any(r["tag"].startswith(f"cc-s2-{a2}") for r in s2)]
        seeds = sorted({r["seed"] for r in base + s2})
        ops2 = sorted({r["op"] for r in base + s2})
        X2, y2 = [], []
        for r in base + s2:
            arm = next((a2 for a2 in arms if r["tag"].startswith(f"cc-s2-{a2}")), None)
            x = [1.0] + [1.0 if r["op"] == o else 0.0 for o in ops2[1:]] + [1.0 if r["seed"] == s else 0.0 for s in seeds[1:]]
            x += [1.0 if arm == a2 else 0.0 for a2 in arms]
            X2.append(x); y2.append(1.0 if r["win"] else 0.0)
        b2, se2 = logit_fit(X2, y2)
        off2 = len(ops2) + len(seeds) - 1
        lines.append(f"## S2 改档 / 复核（常规底板，seed 1–16 × 7 开局，与 S0 常规配对；开局 + seed 固定效应）\n")
        hdr = "| 档 | 局数 | 胜率（常规 seed 1–16：" + f"{sum(r['win'] for r in base) / max(1, len(base)) * 100:.1f}%） | β（logit ±1 SE） |"
        for key in anchors:
            hdr += f" 折级（{key}） |"
        lines.append(hdr)
        lines.append("|---|---|---|---|" + "---|" * len(anchors))
        s2out = {}
        for i, a2 in enumerate(arms):
            rs = [r for r in s2 if r["tag"].startswith(f"cc-s2-{a2}")]
            bb, ss = -b2[off2 + i], se2[off2 + i]
            row = f"| {S2_ARMS[a2]['name']} | {len(rs)} | {sum(r['win'] for r in rs) / len(rs) * 100:.1f}% | {bb:+.3f} ± {ss:.3f} |"
            for key, (uu, us) in anchors.items():
                lv = bb / uu
                lse = math.sqrt(ss * ss / uu ** 2 + (bb * us / uu ** 2) ** 2)
                row += f" {lv:.1f} ± {lse:.1f} |"
            lines.append(row)
            s2out[a2] = (bb, ss)
        lines.append("")
    else:
        s2out = {}
    rep = "\n".join(lines)
    print(rep)
    if a.out:
        os.makedirs(os.path.dirname(a.out) or ".", exist_ok=True)
        open(a.out, "w", encoding="utf-8").write(rep)
        json.dump({"u": u, "anchors": anchors, "s0": arm_p, "table": table, "tables": tables, "s2": s2out,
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
