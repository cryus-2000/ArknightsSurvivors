# -*- coding: utf-8 -*-
"""去叮对照 mp4（docs/441 §7，12-11）：build/sfx_overhaul_1211/去叮对照_1211.mp4（≤ 3 分钟）。

1) 拾取连发：现版（音高随经验条递增到 1.4）对 不递增（sfx/pickup_rise = 0）
2) 排前几位的高频音：现版 / 各候选 → 单发（游戏里最常见的几种调用音量 / 音高）+ 实机 3 秒（该音最密的局、最密的 3 秒）
3) 现版对去叮缺省：同一段混战各 10 秒
录像与混音沿用 tools/sfx_overhaul_rec.py（--sfxtrace 实播事件离线混音）；只有 new 局有画面，别的阵容局用 new 局静帧并标明。
python tools/sfx_deding_rec.py
"""
import json, os, shutil, sys
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sfx_overhaul_rec as R

DING = os.path.join(R.ROOT, "game", "audio", "sfx_cand_1211", "ding")
TAGS = ["new", "sq2", "sq3", "sq4", "sq5", "sq6"]
ORDER = ["op_irene_atk", "op_irene_big", "op_mizuki_atk", "relic", "swing", "op_irene_s1", "crit_tick", "swing", "skill", "ult_ready", "levelup", "hh_star6"]
ZH = {"op_irene_atk": "艾丽妮普攻", "op_irene_big": "艾丽妮重击", "op_mizuki_atk": "水月普攻", "op_irene_s1": "艾丽妮技能 1", "relic": "藏品 / 补给 / 护盾 / 磁铁", "crit_tick": "暴击叮", "swing": "敌人挥砍预警", "skill": "敌人技能预警",
      "ult_ready": "终结技就绪", "levelup": "升级", "hh_star6": "寻访钟音"}
SHOTS = {"op_irene_atk": [(-10.7, 1.0)] * 4, "op_irene_big": [(-10.0, 1.0)] * 2, "op_mizuki_atk": [(-8.0, 1.0)] * 4, "op_irene_s1": [(-4.0, 1.0)] * 2, "relic": [(-4.0, 1.2), (-6.0, 1.3), (-12.0, 1.6)], "swing": [(0.0, 0.5), (-2.0, 0.55), (-9.0, 0.9)],
         "skill": [(-12.0, 1.4), (-12.0, 1.4), (-2.0, 0.8)], "ult_ready": [(0.0, 1.0), (-3.0, 1.0)],
         "levelup": [(-2.0, 1.0), (-2.0, 1.0)], "hh_star6": [(-5.0, 1.0)]}
# 去叮缺省（balance.json sfx 段同步）：调用处升调封顶
PMAX = {"relic": 1.0}
SGL, LIVE = 1.7, 2.0   # 单发 / 实机段长（秒）：总长压在 3 分钟内
REC = json.load(open(os.path.join(DING, "recommend.json"), encoding="utf-8")) if os.path.exists(os.path.join(DING, "recommend.json")) else {}


def path_of(name, key):
    if key == "cur":
        return os.path.join(DING, name + "_cur.wav")
    p = os.path.join(DING, "%s_%s.wav" % (name, key.lower()))
    return p if os.path.exists(p) else ""   # 删：空路径 → decode 得 None → 不出声


def singles(name, key):
    sub = {name: path_of(name, key)}
    y = np.zeros(int(SGL * R.SR))
    x = R.decode(sub[name])
    if name == "crit_tick":   # 命中 + 暴击叮 连打 5 下
        for i in range(5):
            at = int((0.15 + i * 0.36) * R.SR)
            R.place(y, R.decode(R.sfx_path("hit", {})), at, 1.0, 10 ** ((-8.0 + R.BUS["SFX"]) / 20))
            R.place(y, x, at, 1.0, 10 ** ((-6.8 + R.BUS["SFX"]) / 20))
        return y
    calls = SHOTS[name]
    step = (SGL - 0.2) / len(calls)
    for i, (v, p) in enumerate(calls):
        if key != "cur":
            p = min(p, PMAX.get(name, 9.0))
        R.place(y, x, int((0.15 + i * step) * R.SR), p, 10 ** ((v + R.BUS["SFX"]) / 20))
    return y


def tame_trace(tr, files, pmax, pickup_flat):
    out = []
    for fr, name, vol, pitch in tr:
        if name in files and files[name] == "":
            continue
        if name in pmax:
            pitch = min(float(pitch), pmax[name])
        if pickup_flat and name == "pickup":
            pitch = 1.0 + (hash((fr, vol)) % 7 - 3) * 0.01
        out.append([fr, name, vol, pitch])
    return out


def main():
    T = {t: R.load(t)[1] for t in TAGS if os.path.exists(os.path.join(R.OUT, t, "trace.json"))}
    video = os.path.join(R.OUT, "new", "video.mp4")
    meta = json.load(open(os.path.join(DING, "ding.json"), encoding="utf-8"))
    tmp = os.path.join(R.OUT, "tmp_ding")
    shutil.rmtree(tmp, ignore_errors=True)
    os.makedirs(tmp)
    parts = []
    k = [0]

    def seg(t_from, secs, au, text, sub, still):
        k[0] += 1
        p = os.path.join(tmp, "%03d.mp4" % k[0])
        R.segment(p, video, t_from, secs, R.limit(au), text, sub, still=still)
        parts.append(p)

    # 1) 拾取连发
    Tn = T["new"]
    bt = R.busiest(Tn, "pickup", 4.0)
    f_from = Tn["frame0"] + int(bt * R.FPS)
    for flat, lab in [(False, "现版：拾取音高随经验条递增（1.0 → 1.4）"), (True, "去叮：拾取音高不递增（sfx/pickup_rise = 0）")]:
        tr = tame_trace(Tn["trace"], {}, {}, flat)
        seg(bt, 4.0, R.mix(tr, Tn["mus"], f_from, 4 * R.FPS), lab, "拾取连发 · 实机 4 秒", False)
    # 2) 逐个音
    for name in ORDER:
        if name not in meta:
            continue
        cnt = {t: sum(1 for e in T[t]["trace"] if e[1] == name) for t in T}
        tg = max(cnt, key=cnt.get) if cnt else None
        live = tg is not None and cnt[tg] >= 3
        keys = ["cur"] + [x for x in meta[name] if x != "cur"]
        for key in keys:
            zh = "现版" if key == "cur" else meta[name][key]["zh"]
            tag = "%s %s · %s" % ("现版" if key == "cur" else key, name, ZH[name]) + ("  ★推荐" if REC.get(name) == key else "")
            cap = "" if key == "cur" or name not in PMAX else "（音高封顶 %.1f）" % PMAX[name]
            seg(0.0, SGL, singles(name, key), tag, ("单发 · " + zh + cap)[:60], True)
            if live:
                Tl = T[tg]
                b = R.busiest(Tl, name)
                ff = Tl["frame0"] + int(b * R.FPS)
                tr = tame_trace(Tl["trace"], {name: path_of(name, key)} if key != "cur" else {},
                                {name: PMAX[name]} if key != "cur" and name in PMAX else {}, False)
                au = R.mix(tr, Tl["mus"], ff, int(LIVE * R.FPS), {name: path_of(name, key)})
                if tg == "new":
                    seg(b, LIVE, au, tag, "实机 %.1f 秒" % LIVE, False)
                else:
                    seg(b if b < 25 else 0.0, LIVE, au, tag, "实机 %.1f 秒（%s 局的声音，画面为示意静帧）" % (LIVE, tg), True)
    # 3) 现版对去叮缺省
    files_new = {n: path_of(n, REC[n]) for n in REC if n in meta}
    at = R.busiest(Tn, "relic", 8.0) or 5.0
    ff = Tn["frame0"] + int(at * R.FPS)
    cur_files = {n: path_of(n, "cur") for n in meta}
    seg(at, 8.0, R.mix(Tn["trace"], Tn["mus"], ff, 8 * R.FPS, cur_files), "现版（第一批推荐已装）", "同一段混战 8 秒", False)
    tr = tame_trace(Tn["trace"], files_new, PMAX, True)
    seg(at, 8.0, R.mix(tr, Tn["mus"], ff, 8 * R.FPS, files_new), "去叮缺省", "推荐候选 + 藏品音高封顶 + 拾取不递增", False)
    final = os.path.join(R.OUT, "去叮对照_1211.mp4")
    R.concat(parts, final)
    shutil.rmtree(tmp, ignore_errors=True)
    tot = sum(1 for _ in parts)
    print(final, "段数", tot)


if __name__ == "__main__":
    main()
