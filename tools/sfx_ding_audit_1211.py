# -*- coding: utf-8 -*-
"""高频「叮铃」音效普查（docs/441 §7，12-11）。

读 build/sfx_overhaul_1211/<tag>/trace.json（后期 8:00 起 30 秒，各阵容一局，sfx.gd 节流后真正放出的音效），
每个音按实播音量 / 平均音高算：
  hf      2 kHz 以上能量占比
  hf_db   2 kHz 以上分量的 50 ms 峰值响度（含播放音量 + 音效总线，dBFS）
  ring    尾巴（峰后 60–400 ms）2–9 kHz 的音调性（谱峰 / 中位数，log10）：叮、铃 > 2
  tail    2 kHz 以上包络从峰值掉到 −25 dB 的时间（秒）：铃声余响
  harsh   刺耳度 = 10^(hf_db/20) × (1 + max(ring−1, 0)) × (0.4 + min(tail, 1.2))   （相对值）
  score   刺耳度 × 每 30 秒次数（通用音取各局平均；干员音取该干员所在局）
python tools/sfx_ding_audit_1211.py [--tags new,sq2,...] [--sub 音名=路径 ...] → 打印 markdown，写 build/sfx_overhaul_1211/ding_audit.json
"""
import argparse, json, os, sys
import numpy as np
from scipy.signal import butter, sosfilt

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sfx_overhaul_rec as R

SR = R.SR
EXTRA = ["crit_tick", "ult_ready", "beacon_tick", "beacon_lit", "hh_star6", "hh_reveal", "hh_card", "hh_done", "hh_burst", "hh_zip", "hh_drop"]
EXTRA_NOTE = {"crit_tick": "暴击叠响（combat.gd，每次暴击）", "ult_ready": "终结技就绪（每局数次）", "beacon_tick": "新手引导信标",
              "beacon_lit": "信标点亮", "hh_star6": "寻访：十连末张 / 光炸", "hh_reveal": "寻访：揭示", "hh_card": "寻访：翻牌（音高递增）",
              "hh_done": "寻访：完成", "hh_burst": "寻访：光炸", "hh_zip": "寻访：拉链", "hh_drop": "寻访：落下"}
SOS_HP = butter(4, 2000, "highpass", fs=SR, output="sos")
SOS_BP = butter(4, [2000, 9000], "bandpass", fs=SR, output="sos")


def env_db(x, w=int(0.05 * SR), hop=int(0.01 * SR)):
    if len(x) < w:
        x = np.pad(x, (0, w - len(x)))
    e = np.array([np.sqrt(np.mean(x[i:i + w] ** 2)) for i in range(0, len(x) - w + 1, hop)])
    return 20 * np.log10(e + 1e-9)


def feat(x, pitch=1.0, vol_db=0.0):
    if x is None or len(x) < 256:
        return None
    if abs(pitch - 1.0) > 1e-3:
        x = np.interp(np.arange(0, len(x) - 1, pitch), np.arange(len(x)), x)
    g = 10 ** ((vol_db + R.BUS["SFX"]) / 20)
    x = x * g
    S = np.abs(np.fft.rfft(x * np.hanning(len(x)))) ** 2
    f = np.fft.rfftfreq(len(x), 1 / SR)
    hf = float(S[f >= 2000].sum() / (S.sum() + 1e-18))
    h = sosfilt(SOS_HP, x)
    ed = env_db(h)
    hf_db = float(ed.max())
    ip = int(ed.argmax())
    below = np.where(ed[ip:] < hf_db - 25)[0]
    tail = float((below[0] if len(below) else len(ed) - ip) * 0.01)
    pk = int(np.argmax(np.abs(x)))
    t = sosfilt(SOS_BP, x)[pk + int(0.06 * SR): pk + int(0.4 * SR)]
    ring = 0.0
    if len(t) > 2048 and np.abs(t).max() > 1e-5:
        T = np.abs(np.fft.rfft(t * np.hanning(len(t)))) ** 2
        ft = np.fft.rfftfreq(len(t), 1 / SR)
        m = (ft > 2000) & (ft < 9000)
        ring = float(np.log10(T[m].max() / (np.median(T[m]) + 1e-18)))
    harsh = 10 ** (hf_db / 20) * (1 + max(ring - 1.0, 0.0)) * (0.4 + min(tail, 1.2))
    return {"hf": hf, "hf_db": hf_db, "ring": ring, "tail": tail, "harsh": harsh, "len": len(x) / SR}


def load_counts(tags):
    per = {}
    ops_in = {}
    for tg in tags:
        p = os.path.join(R.OUT, tg, "trace.json")
        if not os.path.exists(p):
            continue
        T = json.load(open(p, encoding="utf-8"))
        secs = T["n"] / R.FPS
        c = {}
        for fr, name, vol, pitch in T["trace"]:
            if name.startswith("voice:") or name.startswith("vduck:"):
                continue
            d = c.setdefault(name, [0, 0.0, 0.0])
            d[0] += 1
            d[1] += float(vol)
            d[2] += float(pitch)
        per[tg] = {k: (v[0] * 30.0 / secs, v[1] / v[0], v[2] / v[0]) for k, v in c.items()}
        ops_in[tg] = sorted({k.split("_")[1] for k in c if k.startswith("op_")})
    return per, ops_in


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--tags", default="new,sq2,sq3,sq4,sq5,sq6")
    ap.add_argument("--sub", nargs="*", default=[])
    ap.add_argument("--top", type=int, default=30)
    a = ap.parse_args()
    sub = dict(s.split("=", 1) for s in a.sub)
    tags = [t for t in a.tags.split(",") if t]
    per, ops_in = load_counts(tags)
    tags = list(per)
    names = sorted({n for t in per.values() for n in t} | set(EXTRA))
    rows = []
    for n in names:
        hits = [(tg, per[tg][n]) for tg in tags if n in per[tg]]
        if n.startswith("op_") or n.startswith("ult_") and n != "ult_ready":
            cnt = max([h[1][0] for h in hits], default=0.0)   # 干员音：只在带该干员的局里出现
        else:
            cnt = sum(h[1][0] for h in hits) / max(1, len(tags))
        vol = np.mean([h[1][1] for h in hits]) if hits else -8.0
        pit = np.mean([h[1][2] for h in hits]) if hits else 1.0
        fe = feat(R.decode(R.sfx_path(n, sub)), pit, vol)
        if fe is None:
            continue
        fe.update(name=n, n30=cnt, vol=float(vol), pitch=float(pit), score=fe["harsh"] * cnt, note=EXTRA_NOTE.get(n, ""))
        rows.append(fe)
    mx = max(r["harsh"] for r in rows)
    for r in rows:
        r["harsh_n"] = 100 * r["harsh"] / mx
    rows.sort(key=lambda r: -r["score"])
    sm = max(r["score"] for r in rows) or 1
    print("局：%s（各 30 秒）；阵容：%s" % (",".join(tags), " / ".join("+".join(ops_in[t]) for t in tags)))
    print("| # | 音 | 每 30 秒 | 播放 dB / 音高 | ≥2 kHz 占比 | 高频峰值 dBFS | 尾巴铃响 | 高频余响 s | 刺耳度 | 排序分 |")
    print("|---|---|---|---|---|---|---|---|---|---|")
    for i, r in enumerate(rows[:a.top]):
        print("| %d | %s | %.1f | %.1f / %.2f | %.0f%% | %.1f | %.1f | %.2f | %.0f | %.0f |" % (
            i + 1, r["name"], r["n30"], r["vol"], r["pitch"], 100 * r["hf"], r["hf_db"], r["ring"], r["tail"], r["harsh_n"], 100 * r["score"] / sm))
    print()
    print("局外 / 不在录像里的高频音（按刺耳度）：")
    for r in sorted([r for r in rows if r["n30"] == 0], key=lambda r: -r["harsh"])[:15]:
        print("- %s %s：≥2k %.0f%%，峰值 %.1f，铃响 %.1f，余响 %.2f s，刺耳度 %.0f" % (r["name"], r["note"], 100 * r["hf"], r["hf_db"], r["ring"], r["tail"], r["harsh_n"]))
    json.dump(rows, open(os.path.join(R.OUT, "ding_audit.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)


if __name__ == "__main__":
    main()
