#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Boss 单场测试台（docs/170）：不跑满整局，用「正常编队打到该 Boss 时」的队伍快照直接开打 Boss。

三步：
    # 1. 录快照（在基线提交上跑一次就行）：高手机器人正常跑局（--nodeath 保证每个 seed 都能走到 10:00），
    #    每只 Boss 登场那一刻写一份快照 <开局>_m<认知>_s<seed>_slot<1|2|3>.json；BENCHREAL（真实局这场的结果）存 record.json
    python tools/boss_bench.py record --ops wisadel,skadi,kaltsit --metas 0,18 --seeds 1-16 --out build/boss_bench/snaps
    # 2. 开打：每只 Boss × 对应登场位的全部快照，各跑一局（--game 指向别的工作树的 game/ 做对照）
    python tools/boss_bench.py run --snaps build/boss_bench/snaps --bosses all --tag base --out build/boss_bench/res
    # 3. 出表（一份 = 单表；两份 = 对照 vs 改版）
    python tools/boss_bench.py table build/boss_bench/res/base.json build/boss_bench/res/new.json

登场位：塑路者 / 圣徒卡门 = 3:30（slot1，第一只中期 Boss 只从这两只里抽）；圣徒伊比利亚 / 接潮组 = 7:00（slot2）；
最终 Boss（偏执泡影 / 骑士 / 伊莎玛拉 / 伊祖米克）= 10:00（slot3）。--slot 可强制改。
同 seed 可复现：快照里存了 g.rng 状态，测试台局的随机数从登场那一刻接着走。
"""
import argparse, json, os, re, statistics, sys, time
from concurrent.futures import ThreadPoolExecutor

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import godot_runner as GR

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GAME = os.path.join(ROOT, "game")

# Boss 键 → (刷出的种类, 缺省登场位, 中文名)
BOSSES = {
    "path": (["path"], 1, "塑路者"),
    "carmen": (["carmen"], 1, "圣徒卡门"),
    "iberia": (["iberia"], 2, "圣徒伊比利亚"),
    "bishop+archon": (["bishop", "archon"], 2, "接潮组（主教+执政官）"),
    "bishop+immortal": (["bishop", "immortal"], 2, "接潮组（主教+斥亡者）"),
    "paranoia": (["paranoia"], 3, "偏执泡影"),
    "knight_boss": (["knight_boss"], 3, "最后的骑士"),
    "ishar": (["ishar"], 3, "伊莎玛拉"),
    "izumik": (["izumik"], 3, "伊祖米克"),
    # 萨米（docs/393 §3；快照要用 --extra --theme=sami 录）
    "blade": (["blade"], 1, "“邪魔的利刃”"),
    "wanderer": (["wanderer"], 2, "“邪魔的利刃”，游荡者"),
    "shaman": (["shaman"], 1, "陷落雪祀"),
    "shaman2": (["shaman2"], 2, "空洞雪祀"),
    "vine": (["vine"], 1, "纠缠藤蔓"),
    "vine2": (["vine2"], 2, "古老藤蔓"),
    "will": (["will"], 3, "萨米的意志"),
    "lead": (["lead"], 3, "「木裂」埃克提尔尼尔"),
    "cresson": (["cresson"], 3, "无垠回荡克雷松"),
    "khan+lion": (["khan", "lion"], 3, "哈兰杜汗 + 路加萨尔古斯"),
}
BOSSES.update({"shaman": (["shaman"], 1, "陷落雪祀"), "vine": (["vine"], 1, "纠缠藤蔓"), "shaman2": (["shaman2"], 2, "空洞雪祀"), "vine2": (["vine2"], 2, "古老藤蔓")})
SAMI = ["blade", "wanderer", "shaman", "vine", "shaman2", "vine2", "will", "lead", "cresson", "khan+lion"]
SAMI_FINAL = ["will", "lead", "cresson", "khan+lion"]   # 12-22 docs/448 D2：萨米最终 Boss 单场缺省 --maxt 300（§19.8 口径）
EARLY_T = 10.0   # 12-22 docs/448 D2：登场 10 秒内阵亡的局不计（进场噪声，§19.8），表里另列剔除数


def seeds_of(spec):
    out = []
    for part in str(spec).split(","):
        if "-" in part:
            a, b = part.split("-")
            out += list(range(int(a), int(b) + 1))
        elif part:
            out.append(int(part))
    return out


def run(args, timeout):
    out, err, to = GR.run_godot(args, timeout)
    return out, err, to


def cmd_record(a):
    game = os.path.abspath(a.game)
    GR.ensure_imported(game)
    os.makedirs(a.out, exist_ok=True)
    jobs = []
    for op in a.ops.split(","):
        for m in [int(x) for x in a.metas.split(",")]:
            for s in seeds_of(a.seeds):
                jobs.append((op, m, s))

    def one(j):
        op, m, s = j
        prefix = os.path.abspath(os.path.join(a.out, "%s_m%d_s%d" % (op, m, s)))
        args = [GR.find_godot(), "--headless", "--path", game, "--", "--balance", "--seed=%d" % s, "--op=" + op, "--bot=" + a.bot,
                "--tide=%d" % a.tide, "--meta=%d" % m, "--nodeath", "--benchsnap=" + prefix, "--maxt=%d" % a.maxt] + a.extra
        t0 = time.time()
        out, err, to = run(args, a.timeout)
        real = [json.loads(l[10:]) for l in out.splitlines() if l.startswith("BENCHREAL ")]
        bal = re.search(r"^BALANCE (\{.*\})\s*$", out, re.M)
        errs = GR.script_errors(out, err)
        rec = {"op": op, "meta": m, "seed": s, "wall": round(time.time() - t0, 1), "real": real, "timeout": to,
               "snaps": [l for l in out.splitlines() if l.startswith("BENCHSNAP ")], "script_errors": len(errs), "first_error": errs[0][:300] if errs else ""}
        if bal:
            d = json.loads(bal.group(1))
            rec["run_t"] = d.get("t")
            rec["floor_hits"] = d.get("floor_hits")
        print("%-10s m%-2d s%-3d %5.0fs  snaps=%d real=%s%s" % (op, m, s, rec["wall"], len(rec["snaps"]),
              ",".join("%s:%s/%.0fs" % (r["boss"], r["result"], r["fight_t"]) for r in real), "  错误 %d" % len(errs) if errs else ""), flush=True)
        return rec

    with ThreadPoolExecutor(max_workers=a.jobs) as ex:
        recs = list(ex.map(one, jobs))
    with open(os.path.join(a.out, "record_%s_m%s_s%s.json" % (a.ops.replace(",", "-"), a.metas.replace(",", "-"), a.seeds.replace(",", "-"))), "w", encoding="utf-8") as f:
        json.dump(recs, f, ensure_ascii=False, indent=1)
    print("快照目录：%s（%d 局）" % (a.out, len(recs)))


def cmd_run(a):
    game = os.path.abspath(a.game)
    GR.ensure_imported(game)
    keys = [k for k in BOSSES if k not in SAMI] if a.bosses == "all" else (SAMI if a.bosses == "sami" else a.bosses.split(","))
    snaps = sorted(f for f in os.listdir(a.snaps) if f.endswith(".json") and "_slot" in f)
    metas = set(int(x) for x in a.metas.split(",")) if a.metas else None
    ops = set(a.ops.split(",")) if a.ops else None
    jobs = []
    for k in keys:
        grp, slot, _ = BOSSES[k]
        slot = a.slot or slot
        for f in snaps:
            m = re.match(r"(.+)_m(\d+)_s(\d+)_slot(\d)\.json$", f)
            if not m or int(m.group(4)) != slot:
                continue
            if metas is not None and int(m.group(2)) not in metas:
                continue
            if ops is not None and m.group(1) not in ops:
                continue
            if a.max_seed and int(m.group(3)) > a.max_seed:
                continue
            jobs.append((k, grp, os.path.abspath(os.path.join(a.snaps, f)), m.group(1), int(m.group(2)), int(m.group(3))))

    def one(j):
        k, grp, path, op, meta, seed = j
        snap = json.load(open(path, encoding="utf-8"))
        mt = a.maxt or (300 if k in SAMI_FINAL else 180)
        args = [GR.find_godot(), "--headless", "--path", game, "--", "--balance"] + snap["args"] + [
            "--bossbench=" + path, "--benchboss=" + "+".join(grp), "--benchmaxt=%d" % mt] + a.extra
        if k in SAMI and not any(x.startswith("--theme=") for x in args):
            args.append("--theme=sami")   # 快照只存 seed / op / bot / tide / meta，主题要补上
        t0 = time.time()
        out, err, to = run(args, a.timeout)
        mm = re.search(r"^BENCH (\{.*\})\s*$", out, re.M)
        errs = GR.script_errors(out, err)
        rec = {"boss": k, "op": op, "meta": meta, "seed": seed, "wall": round(time.time() - t0, 1), "script_errors": len(errs),
               "first_error": errs[0][:300] if errs else ""}
        if mm:
            rec.update(json.loads(mm.group(1)))
        else:
            rec["error"] = "timeout" if to else "no BENCH line"
            rec["tail"] = out[-800:]
        print("%-16s %-10s m%-2d s%-3d %4.0fs  %s" % (k, op, meta, seed, rec["wall"],
              ("%s %.0fs 承伤%.0f%% 破绽输出%.0f%%" % (rec["result"], rec["fight_t"], rec["taken_pct"] * 100, rec["brk_dmg_share"] * 100)) if mm else rec["error"]), flush=True)
        return rec

    print("%d 局（%s）" % (len(jobs), ", ".join(keys)), flush=True)
    with ThreadPoolExecutor(max_workers=a.jobs) as ex:
        recs = list(ex.map(one, jobs))
    os.makedirs(a.out, exist_ok=True)
    path = os.path.join(a.out, a.tag + ".json")
    with open(path, "w", encoding="utf-8") as f:
        json.dump({"tag": a.tag, "game": game, "records": recs}, f, ensure_ascii=False, indent=1)
    md = table([path])
    with open(os.path.join(a.out, a.tag + ".md"), "w", encoding="utf-8") as f:
        f.write(md)
    print(md)


def _early(r):
    return r.get("result") == "dead" and float(r.get("fight_t", 999.0)) < EARLY_T


def _agg(rs):
    ok = [r for r in rs if "result" in r and not _early(r)]
    early = sum(1 for r in rs if "result" in r and _early(r))
    if not ok:
        return {"n": 0, "early": early} if early else None   # 全是登场 10 秒内阵亡：表里照出一行「0（剔 N）」
    n = len(ok)
    med = lambda xs: statistics.median(xs) if xs else 0.0
    wins = [r for r in ok if r["win"]]
    return {"n": n, "early": early, "err": len(rs) - n - early, "win": len(wins) / n,
            "dead": sum(r["result"] == "dead" for r in ok) / n, "timeout": sum(r["result"] == "timeout" for r in ok) / n,
            "t_win": med([r["fight_t"] for r in wins]), "t_all": med([r["fight_t"] for r in ok]),
            "taken": statistics.mean(r["taken_pct"] for r in ok), "boss_left": statistics.mean(r["boss_hp_left"] for r in ok),
            "brk_dmg": statistics.mean(r["brk_dmg_share"] for r in ok),
            "bsrc": statistics.mean(r.get("boss_src_share", 0.0) for r in ok),
            "qr": statistics.mean(1.0 if r.get("q_ready0") else 0.0 for r in ok), "qn": statistics.mean(r.get("q_casts", 0) for r in ok),
            "qb": sum(r.get("q_brk", 0) for r in ok) / max(1, sum(r.get("q_casts", 0) for r in ok)),
            "bavg": statistics.mean(r.get("bul_avg", 0.0) for r in ok), "bpk": max(r.get("bul_peak", 0) for r in ok),
            "tavg": statistics.mean(r.get("thr_avg", 0.0) for r in ok), "tpk": max(r.get("thr_peak", 0.0) for r in ok), "brk_t": statistics.mean(r["brk_time_share"] for r in ok),
            "fp": sum(1 for r in ok if r.get("fp_diff")), "se": sum(1 for r in rs if r.get("script_errors")),
            "gaps": _gapstat([x for r in ok for x in r.get("gaps", [])], sum(r["fight_t"] for r in ok)),
            "kin": (statistics.mean(r["kingdom_share"] for r in ok) if all("kingdom_share" in r for r in ok) else None)}


def _gapstat(gs, total_t):
    """空窗（11-30）：只数 ≥0.2 秒的段（一帧两帧的缝不算）；返回 中位 / P90 / 最长 / 空窗总时长占比"""
    gs = sorted(x for x in gs if x >= 0.2)
    if not gs:
        return (0.0, 0.0, 0.0, 0.0)
    p90 = gs[min(len(gs) - 1, int(len(gs) * 0.9))]
    return (statistics.median(gs), p90, gs[-1], sum(gs) / max(1.0, total_t))


def table(paths):
    data = [json.load(open(p, encoding="utf-8")) for p in paths]
    tags = [d["tag"] for d in data]
    L = ["# Boss 单场测试台结果（%s）" % " vs ".join(tags), "",
         "胜率 = 打死该 Boss（最终 Boss = 进入胜利）；超时 = 登场后 %s 秒没打死；承伤 = 队长掉血 / 最大生命；破绽输出 = 打在破绽（break_t 或 Boss 受伤倍率 > 1）上的伤害占比；"
         "破绽时间 = 有破绽的时间占比；用时取中位（胜局 / 全部）。fp = 还原后与快照不一致的局数，se = 有脚本错误的局数。"
         "登场 %.0f 秒内阵亡的局不计（局数列「剔 N」）；国度内 = 队长站在萨米国度里的时间占比（mech_kingdom.in_t）。"
         "v2 快照（12-22 三次复核起录的）另报 fp_tmp：录制时的临时修正还原后的去向，表末列出有「不会重建」（lost）或「多出来」（extra）的局。" % ("N", EARLY_T), ""]
    hdr = "| Boss | 认知 | 版本 | 局数 | 胜率 | 阵亡 | 超时 | 胜局用时 | 全部用时 | 承伤 | Boss 来源占比 | Boss 弹均值 / 峰值 | 威胁当量 均值 / 峰值 | Boss 余血 | 破绽输出 | 破绽时间 | fp/se | 空窗 中位 / P90 / 最长 / 占比 | 登场时 Q 可用 | 场均 Q / 其中命中破绽 | 国度内 |"
    L += [hdr, "|" + "---|" * 21]
    keys = []
    for d in data:
        for r in d["records"]:
            if r["boss"] not in keys:
                keys.append(r["boss"])
    metas = sorted({r["meta"] for d in data for r in d["records"]})
    for k in keys:
        for m in metas + ["全部"]:
            for d in data:
                rs = [r for r in d["records"] if r["boss"] == k and (m == "全部" or r["meta"] == m)]
                s = _agg(rs)
                if s is None:
                    continue
                if s["n"] == 0:
                    L.append("| %s | %s | %s | 0（剔 %d） |" % (BOSSES.get(k, (0, 0, k))[2], m, d["tag"], s["early"]) + " - |" * 17)
                    continue
                L.append("| %s | %s | %s | %s | **%.0f%%** | %.0f%% | %.0f%% | %.0f | %.0f | %.0f%% | %.0f%% | %.0f / %d | %.0f / %.0f | %.0f%% | %.0f%% | %.0f%% | %d/%d | %.1f / %.1f / %.1f / %.0f%% | %.0f%% | %.1f / %.0f%% | %s |" % (
                    BOSSES.get(k, (0, 0, k))[2], m, d["tag"], ("%d（剔 %d）" % (s["n"], s["early"])) if s["early"] else str(s["n"]), s["win"] * 100, s["dead"] * 100, s["timeout"] * 100, s["t_win"], s["t_all"],
                    s["taken"] * 100, s["bsrc"] * 100, s["bavg"], s["bpk"], s["tavg"], s["tpk"], s["boss_left"] * 100, s["brk_dmg"] * 100, s["brk_t"] * 100, s["fp"], s["se"],
                    s["gaps"][0], s["gaps"][1], s["gaps"][2], s["gaps"][3] * 100, s["qr"] * 100, s["qn"], s["qb"] * 100, ("%.0f%%" % (s["kin"] * 100)) if s["kin"] is not None else "-"))
    if len(data) == 2:
        L += ["", "## 改版 − 对照（同快照配对）", "", "| Boss | 认知 | 配对 | 胜率差 | 两边都胜的用时差（中位） | 承伤差 | 破绽输出差 |", "|---|---|---|---|---|---|---|"]
        for k in keys:
            for m in metas + ["全部"]:
                A = {(r["op"], r["meta"], r["seed"]): r for r in data[0]["records"] if r["boss"] == k and "result" in r and not _early(r) and (m == "全部" or r["meta"] == m)}
                B = {(r["op"], r["meta"], r["seed"]): r for r in data[1]["records"] if r["boss"] == k and "result" in r and not _early(r) and (m == "全部" or r["meta"] == m)}
                ks = sorted(set(A) & set(B))
                if not ks:
                    continue
                dw = (sum(B[x]["win"] for x in ks) - sum(A[x]["win"] for x in ks)) / len(ks)
                both = [B[x]["fight_t"] - A[x]["fight_t"] for x in ks if A[x]["win"] and B[x]["win"]]
                dt = statistics.mean(B[x]["taken_pct"] - A[x]["taken_pct"] for x in ks)
                db = statistics.mean(B[x]["brk_dmg_share"] - A[x]["brk_dmg_share"] for x in ks)
                L.append("| %s | %s | %d | %+.0f 点 | %s | %+.0f 点 | %+.0f 点 |" % (BOSSES.get(k, (0, 0, k))[2], m, len(ks), dw * 100,
                         ("%+.0f 秒" % statistics.median(both)) if both else "-", dt * 100, db * 100))
    L += _hbin_table(data, keys)
    L += _tmp_table(data)
    return "\n".join(L) + "\n"


def _tmp_table(data):
    """12-22 三次复核（docs/448 §6.5）：v2 快照还原后「不会重建」的临时修正（fp_tmp.lost：没还原的密文板时机、录制时不属于临时积木却缺了的 blk 行），
    按局列出；「会回来」（rebuild）只计局数：规则来源和按站位判的光环下一帧重写，录制时正开着的非永久技能 / 限时增益要等下次放技能才回来
    （剩余时长不还原）。windup = 快照拍在永久技能起手中、还原后补放的。旧快照没有 fp_tmp"""
    rows, nreb, wind = [], 0, []
    for d in data:
        for r in d["records"]:
            ft = r.get("fp_tmp") or {}
            if ft.get("rebuild"):
                nreb += 1
            if ft.get("windup"):
                wind.append("%s %s（%s）" % (r["boss"], r.get("snap", ""), "、".join(ft["windup"])))
            if ft.get("lost") or ft.get("extra"):
                rows.append("| %s | %s | %s | %s | %s |" % (d["tag"], BOSSES.get(r["boss"], (0, 0, r["boss"]))[2], r.get("snap", ""),
                                                           "；".join(ft.get("lost") or [])[:400], "；".join(ft.get("extra") or [])[:400]))
    if not rows and not nreb and not wind:
        return []
    L = ["", "## 快照临时项还原（fp_tmp）", "", "有会回来的临时项（rebuild：规则 / 站位光环下一帧重写；录制时正开着的非永久技能要等下次放，剩余时长不还原）的局 %d 个；"
         "下表是有「不会重建」（lost）或还原后「多出来」（extra）的局：" % nreb, ""]
    if wind:
        L[3] += "起手中补放的永久技能：" + "；".join(wind[:20])
    if rows:
        L += ["| 版本 | Boss | 快照 | 缺的行（lost） | 多出的行（extra） |", "|---|---|---|---|---|"] + rows
    else:
        L += ["（没有）"]
    return L


HB = ["0–5", "5–10", "10–15", "15–20", "20–25", "25–30", "30–35", "35–40", "40+"]


def _hbin_table(data, keys, top=12):
    """12-22 docs/448 D2：单发分布（hbin：每 5% 一档，占受击当时最大生命；键 = 来源/招式[/弹的来源层]@pct）。
    每只 Boss × 每份结果按受击次数取前 top 个键；持续伤害（苗圃 / 花墓 / 源石 / 藤痕 / 寒冷）不进 hbin。登场 10 秒内阵亡的局不计"""
    L = ["", "## 单发分布（hbin，受击次数；每 5%% 一档，占受击当时最大生命；每只取前 %d 个键）" % top, "",
         "| Boss | 版本 | 键 | 次数 | " + " | ".join(HB) + " | ≥20% 占比 |", "|" + "---|" * (len(HB) + 5)]
    for k in keys:
        for d in data:
            agg = {}
            for r in d["records"]:
                if r["boss"] != k or "result" not in r or _early(r):
                    continue
                for kk, v in (r.get("hbin") or {}).items():
                    a = agg.setdefault(kk, [0] * len(HB))
                    for i, x in enumerate(v[:len(HB)]):
                        a[i] += int(x)
            for kk, v in sorted(agg.items(), key=lambda x: -sum(x[1]))[:top]:
                n = sum(v)
                if n <= 0:
                    continue
                L.append("| %s | %s | %s | %d | %s | %.0f%% |" % (BOSSES.get(k, (0, 0, k))[2], d["tag"], kk, n, " | ".join(str(x) if x else "·" for x in v),
                                                                  100.0 * sum(v[4:]) / n))
    return L


def cmd_merge(a):
    """分块跑的结果（云端单条命令 10 分钟上限，按开局 / 认知拆开跑）合成一份"""
    recs, game = [], ""
    for p in a.parts:
        d = json.load(open(p, encoding="utf-8"))
        recs += d["records"]
        game = d.get("game", game)
    with open(a.out, "w", encoding="utf-8") as f:
        json.dump({"tag": a.tag, "game": game, "records": recs}, f, ensure_ascii=False, indent=1)
    print("%s：%d 局（%d 份）" % (a.out, len(recs), len(a.parts)))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    r = sub.add_parser("record")
    r.add_argument("--ops", default="wisadel,skadi,kaltsit")
    r.add_argument("--metas", default="0,18")
    r.add_argument("--seeds", default="1-16")
    r.add_argument("--bot", default="expert")
    r.add_argument("--tide", type=int, default=0)
    r.add_argument("--maxt", type=int, default=790)
    r.add_argument("--out", default=os.path.join(ROOT, "build", "boss_bench", "snaps"))
    r.add_argument("--game", default=GAME)
    r.add_argument("--jobs", type=int, default=max(1, (os.cpu_count() or 2) - 1))
    r.add_argument("--timeout", type=int, default=1800)
    r.add_argument("--extra", nargs="*", default=[])
    b = sub.add_parser("run")
    b.add_argument("--snaps", default=os.path.join(ROOT, "build", "boss_bench", "snaps"))
    b.add_argument("--bosses", default="all")
    b.add_argument("--slot", type=int, default=0)
    b.add_argument("--metas", default="")
    b.add_argument("--ops", default="")
    b.add_argument("--max-seed", type=int, default=0)
    b.add_argument("--maxt", type=int, default=0, help="单场上限秒数；缺省 180，萨米最终 Boss 300")
    b.add_argument("--tag", required=True)
    b.add_argument("--out", default=os.path.join(ROOT, "build", "boss_bench", "res"))
    b.add_argument("--game", default=GAME)
    b.add_argument("--jobs", type=int, default=max(1, (os.cpu_count() or 2) - 1))
    b.add_argument("--timeout", type=int, default=900)
    b.add_argument("--extra", nargs="*", default=[])
    mg = sub.add_parser("merge")
    mg.add_argument("--tag", required=True)
    mg.add_argument("--out", required=True)
    mg.add_argument("parts", nargs="+")
    t = sub.add_parser("table")
    t.add_argument("paths", nargs="+")
    a = ap.parse_args()
    if hasattr(a, "extra"):
        a.extra = [y for x in a.extra for y in x.split()]   # 11-28：--extra="--bal=a=1 --bal=b=2" 一次传多个覆盖（argparse 不收以 -- 开头的多值）
    if a.cmd == "record":
        cmd_record(a)
    elif a.cmd == "run":
        cmd_run(a)
    elif a.cmd == "merge":
        cmd_merge(a)
    else:
        print(table(a.paths))


if __name__ == "__main__":
    main()
