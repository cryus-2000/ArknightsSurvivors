"""「亮头无尾」版（docs/441 §8，12-11 用户听后：去叮推荐版太沉闷）。
保留起音 5–15 毫秒的清脆瞬态（全频带，不低通，可到 6–8 kHz），只去掉之后持续的正弦音调与铃尾：
  1) 谐波 / 打击分离（librosa HPSS，STFT 1024 / hop 128，软掩码；亮版打击分量 margin 2，短音调也归 H）：H = 持续音调，P = 瞬态与噪声质感
  2) 起音后 HEAD 毫秒内保留原样（H + P，瞬态再提 boost dB），之后 H 在 fade 毫秒内淡到 h_db（亮 = 掐掉，中 = 留 −10 dB 短尾）
  3) P 自身的尾巴按 tail 秒指数收掉；响度按 K 计权 50 ms 短时峰值对齐「现版」（不比现版低），峰值限 −1 dBFS（软削波追回）
来源（base）：第一批九个音取已装推荐版（levelup 取第一批 C 版录音）；去叮十一个音取现版，relic 改用原作 g_ui_collection_rl6 不低通，
crit_tick 用 Kenney impactMetal_light_000（金属磕碰，铃尾由 HPSS 去掉）；pickup 在第一批 A 版上叠 Kenney click_002 的头 30 毫秒。
输出 game/audio/sfx_cand_1211/bright/<音名>_{cur,rec,mid,bright}.wav（现版 / 推荐 / 中 / 亮）+ bright.json；不进包。
--install bright|mid|rec|cur：把该版写进 game/audio/sfx/。
"""
import argparse, json, os, shutil, sys

import librosa
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_sfx_hifreq_1211 as H

SR = H.SR
OUT = os.path.join(H.OUT, "bright")
DING = os.path.join(H.OUT, "ding")
FIRST = {"hit": "c", "kill": "c", "kill_big": "c", "hurt": "c", "hurt_heavy": "c", "pickup": "a", "ui_ok": "b", "ui_move": "c", "levelup": "c"}
DEDING = ["op_irene_atk", "op_irene_big", "op_mizuki_atk", "op_irene_s1", "relic", "crit_tick", "swing", "skill", "ult_ready", "hh_star6"]
NAMES = ["op_irene_atk", "op_mizuki_atk", "relic", "pickup", "hit", "kill", "kill_big", "hurt", "hurt_heavy", "levelup", "ui_ok", "ui_move",
         "op_irene_big", "op_irene_s1", "crit_tick", "swing", "skill", "ult_ready", "hh_star6"]
# 亮 / 中 参数：head 起音保留毫秒、boost 瞬态提升 dB、h_db 起音后音调残留（-99 = 掐掉）、fade 音调淡出毫秒、tail P 尾巴收掉时间常数秒
MODES = {"bright": {"head": 12, "boost": 3.0, "h_db": -99.0, "fade": 10, "tail": 0.08, "pm": 2.0},
         "mid": {"head": 15, "boost": 1.5, "h_db": -10.0, "fade": 60, "tail": 0.14, "pm": 1.0}}
LIFT = 0.5   # 亮 / 中 比现版短（无尾）：单发峰值响度目标抬 0.5 dB
LIFT_N = {"relic": 3.0}   # relic 现版是 0.8 秒长铃串，亮版 0.32 秒：同局实测单这一个音低 3.4 dB，单独补
TAIL = {"hh_star6": 2.5, "ult_ready": 1.6, "relic": 1.6, "levelup": 1.6, "kill_big": 1.5, "hurt_heavy": 1.5, "op_irene_big": 1.5, "op_irene_s1": 1.5, "skill": 1.5}


def cur_path(n):
    return os.path.join(H.OUT, n + "_cur.wav") if n in FIRST else os.path.join(DING, n + "_cur.wav")


def base_of(n):
    if n == "relic":
        _, x, m = H.lay(("ak", "g_ui_collection_rl6"), 0.0, 0.6, hp=60, fout=0.4)
        return x, "原作 g_ui_collection_rl6 0–0.6 秒（不低通）", "ak"
    if n == "crit_tick":
        _, x, m = H.lay(("ken", "impact-sounds/impactMetal_light_000"), 0.0, 0.2, hp=200, fout=0.5)
        return x, "Kenney impact-sounds「impactMetal_light_000」CC0 0–0.2 秒", "ken"
    if n == "pickup":   # 第一批 A（原作计分「嗒」）几乎没有 2 kHz 以上：叠 Kenney click_002 的头 30 毫秒（1.5 kHz 高通）补脆度
        x = H.load(os.path.join(H.OUT, "pickup_a.wav"))
        x = x[H.onset(x):]
        _, c, _ = H.lay(("ken", "interface-sounds/click_002"), 0.0, 0.03, hp=1500, fout=0.5)
        x[:len(c)] += c * np.abs(x).max() * 0.5
        return x, "第一批 A 版 + Kenney interface-sounds「click_002」CC0 0–0.03 秒（1.5 kHz 高通）", "first+ken"
    if n in FIRST:
        return H.load(os.path.join(H.OUT, "%s_%s.wav" % (n, FIRST[n]))), "第一批 %s 版（来源见 candidates.json）" % FIRST[n].upper(), "first"
    return H.load(cur_path(n)), "现版（来源同现版，见 docs/279）", "cur"


def hpss(x, pm=1.0):
    """pm > 1：打击分量只留明显的瞬态 / 噪声，模糊的（短音调）归到 H 一起掐掉"""
    D = librosa.stft(x, n_fft=1024, hop_length=128)
    _, Pm = librosa.decompose.hpss(D, kernel_size=(17, 17), margin=(1.0, pm), mask=True)
    p = librosa.istft(D * Pm, hop_length=128, length=len(x))
    return x - p, p


def brighten(x, n, mode):
    m = MODES[mode]
    x = np.concatenate([x, np.zeros(1024)])
    h, p = hpss(x, m["pm"])
    on = H.onset(x)
    t = (np.arange(len(x)) - on) / SR
    head = m["head"] / 1000.0
    # 音调：起音 head 内全留，之后 fade 内淡到 h_db
    hg = np.ones(len(x))
    after = t > head
    floor = 0.0 if m["h_db"] < -90 else 10 ** (m["h_db"] / 20)
    k = np.clip((t - head) / (m["fade"] / 1000.0), 0, 1)
    hg[after] = 1.0 + (floor - 1.0) * k[after]
    if floor > 0:
        hg[after] *= np.exp(-np.maximum(t[after] - head, 0) / (m["tail"] * TAIL.get(n, 1.0)))
    # 瞬态与噪声：起音 head 内提 boost dB，之后按 tail 收
    pg = np.ones(len(x))
    pg[(t >= 0) & (t <= head)] = 10 ** (m["boost"] / 20)
    late = t > head * 2
    pg[late] = np.exp(-(t[late] - head * 2) / (m["tail"] * TAIL.get(n, 1.0)))
    y = h * hg + p * pg
    y[t < -0.002] = 0.0
    # 截到 −60 dB
    a = np.abs(y)
    idx = np.where(a > a.max() * 1e-3)[0]
    y = y[max(0, on - 22): (idx[-1] + 64) if len(idx) else len(y)]
    n8 = min(len(y) // 4, 441)
    y[-n8:] *= np.linspace(1, 0, n8)
    return y


def match(y, ref):
    y = y * 10 ** ((ref - H.kloud(y)) / 20.0)
    for _ in range(6):
        pk = np.abs(y).max()
        if pk > 0.89:
            y *= 0.89 / pk
        short = ref - H.kloud(y)
        if short < 0.3:
            break
        drive = 10 ** (min(short, 1.5) / 20.0)
        y = np.tanh(y * drive / 0.89 * 1.2) / np.tanh(1.2) * 0.89
    over = H.kloud(y) - ref
    if over > 0.3:
        y *= 10 ** (-over / 20.0)
    return y


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--install", default="")
    a = ap.parse_args()
    os.makedirs(OUT, exist_ok=True)
    meta = {}
    for n in NAMES:
        rec = os.path.join(OUT, n + "_rec.wav")
        if not os.path.exists(rec):   # 推荐 = 此刻已装的文件（op_irene_big 推荐是 vol_ofs −5，直接烘进备份）
            if n == "op_irene_big":
                H.write(rec, H.load(os.path.join(H.SFX, n + ".wav")) * 10 ** (-5 / 20))
            else:
                shutil.copy2(os.path.join(H.SFX, n + ".wav"), rec)
        shutil.copy2(cur_path(n), os.path.join(OUT, n + "_cur.wav"))
        ref = H.kloud(H.load(cur_path(n)))
        x, src, kind = base_of(n)
        meta[n] = {"cur_kloud": round(ref, 2), "base": src, "kind": kind}
        for mode in ("mid", "bright"):
            y = match(brighten(x.copy(), n, mode), ref + LIFT + LIFT_N.get(n, 0.0))
            H.write(os.path.join(OUT, "%s_%s.wav" % (n, mode)), y)
            meta[n][mode] = {"len": round(len(y) / SR, 3), "kloud": round(H.kloud(y), 2), "peak_db": round(20 * np.log10(np.abs(y).max() + 1e-9), 2)}
            print("%-14s %-6s %.3fs kloud %.1f（现版 %.1f）" % (n, mode, len(y) / SR, H.kloud(y), ref))
    json.dump({"modes": MODES, "sounds": meta}, open(os.path.join(OUT, "bright.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    if a.install:
        for n in NAMES:
            shutil.copy2(os.path.join(OUT, "%s_%s.wav" % (n, a.install)), os.path.join(H.SFX, n + ".wav"))
        print("装入", a.install, len(NAMES), "个")


if __name__ == "__main__":
    main()
