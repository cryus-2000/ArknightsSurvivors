# -*- coding: utf-8 -*-
"""「亮头无尾」对照 mp4（docs/441 §8，12-11）：build/sfx_overhaul_1211/亮版对照_1211.mp4（≤ 2 分钟）。

1) 优先六个音（艾丽妮 / 水月普攻、relic、拾取、命中、击杀）：现版 / 推荐 / 中 / 亮 各「单发 0.8 秒 + 实机 2 秒」
2) 其余十三个音：每个一段 2.3 秒，单发依次 现版 → 推荐 → 中 → 亮
3) 同一段混战 现版 vs 亮版缺省 各 10 秒（共 20 秒），并打印两段的 K 计权平均响度
文件在 game/audio/sfx_cand_1211/bright/<音名>_{cur,rec,mid,bright}.wav（gen_sfx_bright_1211.py）；混音同 tools/sfx_overhaul_rec.py。
python tools/sfx_bright_rec.py
"""
import os, shutil, sys
import numpy as np
from scipy.signal import butter, sosfilt

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sfx_overhaul_rec as R

BR = os.path.join(R.ROOT, "game", "audio", "sfx_cand_1211", "bright")
TAGS = ["new", "sq2", "sq3", "sq4", "sq5", "sq6"]
TOP = ["op_irene_atk", "op_mizuki_atk", "relic", "pickup", "hit", "kill"]
REST = ["kill_big", "hurt", "hurt_heavy", "levelup", "ui_ok", "ui_move", "op_irene_big", "op_irene_s1", "crit_tick", "swing", "skill", "ult_ready", "hh_star6"]
ZH = {"op_irene_atk": "艾丽妮普攻", "op_mizuki_atk": "水月普攻", "relic": "藏品 / 补给 / 护盾", "pickup": "拾取", "hit": "命中", "kill": "击杀",
      "kill_big": "大体型击杀", "hurt": "受击", "hurt_heavy": "重受击", "levelup": "升级", "ui_ok": "界面确认", "ui_move": "界面移动",
      "op_irene_big": "艾丽妮重击", "op_irene_s1": "艾丽妮技能 1", "crit_tick": "暴击", "swing": "敌人挥砍预警", "skill": "敌人技能预警",
      "ult_ready": "终结技就绪", "hh_star6": "寻访钟音"}
VER = [("cur", "现版"), ("rec", "推荐（去叮）"), ("mid", "中"), ("bright", "亮")]
VOL = {"op_irene_atk": -10.7, "op_mizuki_atk": -8.0, "relic": -4.0, "pickup": -14.0, "hit": -10.0, "kill": -8.0, "kill_big": -8.0, "hurt": 3.0,
       "hurt_heavy": -8.0, "levelup": -2.0, "ui_ok": 0.0, "ui_move": 0.0, "op_irene_big": -10.0, "op_irene_s1": -4.0, "crit_tick": -6.8,
       "swing": -2.0, "skill": -12.0, "ult_ready": 0.0, "hh_star6": -5.0}
PITCH = {"swing": 0.55, "skill": 1.4}


def fp(n, k):
    return os.path.join(BR, "%s_%s.wav" % (n, k))


def one(n, k, y, at):
    R.place(y, R.decode(fp(n, k)), int(at * R.SR), PITCH.get(n, 1.0), 10 ** ((VOL[n] + R.BUS["SFX"]) / 20))


def flat(tr, cur):
    """亮版缺省：拾取不随经验条升调、relic 音高封顶 1.0（balance.json sfx 段）；现版保留录到的音高"""
    if cur:
        return tr
    out = []
    for fr, name, vol, pitch in tr:
        if name == "pickup":
            pitch = 1.0 + (hash((fr, vol)) % 7 - 3) * 0.01
        elif name == "relic":
            pitch = min(float(pitch), 1.0)
        out.append([fr, name, vol, pitch])
    return out


def kmean(y):
    z = sosfilt(butter(2, 38, "high", fs=R.SR, output="sos"), y)
    z = z + sosfilt(butter(1, 1500, "high", fs=R.SR, output="sos"), z) * (10 ** (4 / 20.0) - 1.0)
    w = int(0.4 * R.SR)
    e = np.array([np.mean(z[i:i + w] ** 2) for i in range(0, len(z) - w, w)])
    e = e[e > 1e-7]
    return 10 * np.log10(np.mean(e)) - 0.691   # 近似 LUFS（400 ms 块，未做相对门限）


def main():
    T = {t: R.load(t)[1] for t in TAGS if os.path.exists(os.path.join(R.OUT, t, "trace.json"))}
    video = os.path.join(R.OUT, "new", "video.mp4")
    tmp = os.path.join(R.OUT, "tmp_bright")
    shutil.rmtree(tmp, ignore_errors=True)
    os.makedirs(tmp)
    parts = []

    def seg(t_from, secs, au, text, sub, still):
        p = os.path.join(tmp, "%03d.mp4" % len(parts))
        R.segment(p, video, t_from, secs, R.limit(au), text, sub, still=still)
        parts.append(p)

    for n in TOP:
        cnt = {t: sum(1 for e in T[t]["trace"] if e[1] == n) for t in T}
        tg = max(cnt, key=cnt.get)
        Tl = T[tg]
        b = R.busiest(Tl, n, 2.0)
        ff = Tl["frame0"] + int(b * R.FPS)
        for k, lab in VER:
            y = np.zeros(int(0.8 * R.SR))
            one(n, k, y, 0.1)
            title = "%s %s · %s" % (lab, n, ZH[n]) + ("  ★缺省" if k == "bright" else "")
            seg(b if tg == "new" else 0.0, 0.8, y, title, "单发", True)
            au = R.mix(flat(Tl["trace"], k == "cur"), Tl["mus"], ff, 2 * R.FPS, {n: fp(n, k)})
            if tg == "new":
                seg(b, 2.0, au, title, "实机 2 秒", False)
            else:
                seg(0.0, 2.0, au, title, "实机 2 秒（%s 局的声音，画面为示意静帧）" % tg, True)
    for n in REST:
        y = np.zeros(int(2.3 * R.SR))
        for i, (k, _) in enumerate(VER):
            one(n, k, y, 0.1 + i * 0.55)
        seg(0.0, 2.3, y, "%s · %s" % (n, ZH[n]), "单发依次：现版 → 推荐 → 中 → 亮", True)
    Tn = T["new"]
    at = 5.0
    ff = Tn["frame0"] + int(at * R.FPS)
    names = TOP + REST
    loud = {}
    for k, lab in [("cur", "现版（12-11 前的音效）"), ("bright", "亮版缺省（分支现状）")]:
        au = R.limit(R.mix(flat(Tn["trace"], k == "cur"), Tn["mus"], ff, 10 * R.FPS, {n: fp(n, k) for n in names}))
        loud[k] = kmean(au)
        seg(at, 10.0, au, lab, "同一段混战 8:05 起 10 秒", False)
    final = os.path.join(R.OUT, "亮版对照_1211.mp4")
    R.concat(parts, final)
    shutil.rmtree(tmp, ignore_errors=True)
    print(final, "段数", len(parts), "响度（近似 LUFS）现版 %.1f / 亮版 %.1f" % (loud["cur"], loud["bright"]))


if __name__ == "__main__":
    main()
