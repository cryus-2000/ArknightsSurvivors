# -*- coding: utf-8 -*-
"""合成音效升级候选（docs/455，12-25 用户「现在音效很多也是程序音效，看看有没有办法改善」）。
每个音 2–3 版，全部用原作客户端素材（主仓库 build/ak_src，11-05 用户确认可进包）分层：起音瞬态 + 主体材料 + 短尾。
处理口径沿用 docs/441 §8「亮头无尾」：起音 HEAD 毫秒全频带保留，之后把持续音调（谐波 / 打击分离的谐波部分）收掉，噪声质感按 tail 秒收尾；
响度按 K 计权 50 毫秒短时峰值对齐现版（单声不变响），峰值 ≤ −1 dBFS。
输出 game/audio/sfx_cand_1225/<音名>_<a|b|c>.wav + candidates.json（来源、截取、特征），目录有 .gdignore，不进包；本脚本不改 game/audio/sfx/。
用法：py -3.12 game/tools/gen_sfx_upgrade_1225.py [音名…]
规格在 game/tools/sfx_upgrade_1225_spec.py。
"""
import json, os, sys
from fractions import Fraction

import numpy as np
import soundfile as sf
from scipy.ndimage import median_filter
from scipy.signal import butter, istft, resample_poly, sosfilt, stft

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
sys.path[:0] = [HERE, os.path.join(ROOT, "tools")]
import gen_sfx_hifreq_1211 as H
import sfx_feat as F

SR = H.SR
SFX = os.path.join(ROOT, "game", "audio", "sfx")
OUT = os.path.join(ROOT, "game", "audio", "sfx_cand_1225")


def flt(x, hz, kind, order=2):
    return sosfilt(butter(order, hz, kind, fs=SR, output="sos"), x)


def hpss(x, pm=2.0):
    """谐波 / 打击分离（中值滤波法，同 librosa.decompose.hpss 的做法，本机没装 librosa）：返回 (持续音调, 瞬态与噪声)"""
    n = len(x)
    _, _, D = stft(np.concatenate([x, np.zeros(1024)]), SR, nperseg=1024, noverlap=896)
    S = np.abs(D)
    h = median_filter(S, size=(1, 17))
    p = median_filter(S, size=(17, 1))
    m = p ** 2 / (p ** 2 + (pm * h) ** 2 + 1e-12)
    _, y = istft(D * m, SR, nperseg=1024, noverlap=896)
    y = np.concatenate([y, np.zeros(max(0, n - len(y)))])[:n]
    return x - y, y


def L(name, t0=0.0, dur=0.3, at=0.0, db=0.0, rate=1.0, hp=0.0, lp=0.0, tone=0.0, head=15, tail=0.0, fin=1.0, pre=False):
    """一层。t0 从起音算（pre=True 从文件头算，保留渐强）；tone = 起音 head 毫秒之后持续音调留多少（1 不动，0 掐掉）；
    tail = 指数收尾时间常数秒（0 = 只在末尾 30% 淡出）；fin = 淡入毫秒；db 是各层归一到短时响度后的相对音量"""
    return dict(name=name, t0=t0, dur=dur, at=at, db=db, rate=rate, hp=hp, lp=lp, tone=tone, head=head, tail=tail, fin=fin, pre=pre)


def render(l):
    p = os.path.join(SFX, l["name"][4:] + ".wav") if l["name"].startswith("sfx:") else H.ak_path(l["name"])
    x = H.load(p)
    s0 = 0 if l["pre"] else H.onset(x)
    x = x[s0 + int(l["t0"] * SR):][:int(l["dur"] * l["rate"] * SR) + 64]
    if l["rate"] != 1.0:
        fr = Fraction(1.0 / l["rate"]).limit_denominator(1000)
        x = resample_poly(x, fr.numerator, fr.denominator)
    x = x[:int(l["dur"] * SR)].astype(np.float64)
    if l["tone"] < 1.0 and len(x) > 2048:
        h, q = hpss(x)
        t = np.arange(len(x)) / SR * 1000.0
        g = 1.0 + (l["tone"] - 1.0) * np.clip((t - l["head"]) / 20.0, 0, 1)
        x = h * g + q
    if l["hp"]:
        x = flt(x, l["hp"], "high")
    if l["lp"]:
        x = flt(x, l["lp"], "low", 4)
    n = len(x)
    if l["tail"]:
        t = np.arange(n) / SR
        x *= np.exp(-np.maximum(t - l["head"] / 1000.0, 0) / l["tail"])
    k = int(n * 0.3)
    x[n - k:] *= np.cos(np.linspace(0, np.pi / 2, k)) ** 2
    a = min(n, max(2, int(l["fin"] / 1000.0 * SR)))
    x[:a] *= np.linspace(0, 1, a)
    return x * 10 ** ((l["db"] - 20.0 - H.kloud(x)) / 20.0)


def match(y, ref):
    """响度对齐 ref（K 计权 50 ms 短时峰值），峰值封 0.89；差的用软削波追，最多追 3 dB（再多瞬态就糊了），追不上就如实偏低。返回 (波形, 追了几 dB)"""
    y = y * 10 ** ((ref - H.kloud(y)) / 20.0)
    drive = 0.0
    while True:
        pk = np.abs(y).max()
        if pk > 0.89:
            y = y * 0.89 / pk
        short = ref - H.kloud(y)
        if short < 0.3 or drive >= 3.0:
            break
        d = min(short, 0.75)
        drive += d
        y = np.tanh(y / 0.89 * 10 ** (d / 20.0) * 0.8) / np.tanh(0.8 * 10 ** (d / 20.0)) * 0.89
    over = H.kloud(y) - ref
    if over > 0:
        y = y * 10 ** (-over / 20.0)
    return y, drive


def build(layers, ref, maxlen=0.0):
    n = max(int((l["at"] + l["dur"]) * SR) for l in layers)
    y = np.zeros(n + 64)
    for l in layers:
        x = render(l)
        a = int(l["at"] * SR)
        y[a:a + len(x)] += x[: len(y) - a]
    y = flt(y, 40, "high")
    idx = np.where(np.abs(y) > np.abs(y).max() * 2e-3)[0]
    y = y[max(0, idx[0] - 22): idx[-1] + 64]
    if maxlen and len(y) > maxlen * SR:
        y = y[:int(maxlen * SR)]
    # 压刺：4 kHz 以上能量超过 35% 的，起音 12 毫秒之后按 3 dB 一档往下搁（最多 9 dB），起音本身不动 → 清楚但不扎耳
    on = H.onset(y)
    w = np.clip((np.arange(len(y)) - on - 0.012 * SR) / (0.008 * SR), 0, 1)
    cut = 0
    base, hi = y, flt(y, 4500, "high", 1)
    while cut < 9 and F.feat(y)["band"][3] > 0.35:
        cut += 3
        y = base + hi * w * (10 ** (-cut / 20.0) - 1.0)
    k = min(len(y) // 4, 660)
    y[-k:] *= np.linspace(1, 0, k)
    return match(y, ref)


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    from sfx_upgrade_1225_spec import SPEC
    os.makedirs(OUT, exist_ok=True)
    open(os.path.join(OUT, ".gdignore"), "w").close()
    jp = os.path.join(OUT, "candidates.json")
    J = json.load(open(jp, encoding="utf-8")) if os.path.exists(jp) else {}
    only = sys.argv[1:]
    for name, sp in SPEC.items():
        if only and name not in only:
            continue
        cur = H.load(os.path.join(SFX, sp["cur"] + ".wav"))
        ref = H.kloud(cur) + sp.get("ofs", 0.0)
        f0 = F.feat(cur)
        J[name] = {"zh": sp["zh"], "cur": sp["cur"], "rec": sp["rec"], "cur_feat": f0, "v": {}}
        print("%-22s 现版  dur%.2f att%-3d b%s ton%.2f ring%.1f crisp%d 响度%.1f" % (name, f0["dur"], f0["att"], "/".join("%02d" % round(100 * b) for b in f0["band"]), f0["ton"], f0["ring"], f0["crisp"], H.kloud(cur)))
        for k, (zh, layers) in sp["v"].items():
            y, drive = build(layers, ref, sp.get("max", 0.0))
            sf.write(os.path.join(OUT, "%s_%s.wav" % (name, k.lower())), y, SR, subtype="PCM_16")
            f = F.feat(y)
            short = H.kloud(y) - ref
            J[name]["v"][k] = {"zh": zh, "layers": [{a: b for a, b in l.items()} for l in layers], "feat": f, "loud_ofs": round(short, 1), "drive": round(drive, 1)}
            bad = [w for w, c in [("铃响", f["ring"] > 2.5), ("音调", f["ton"] > 0.55), ("响度差", abs(short) > 1.0), ("起音慢", f["att"] > sp.get("att", 60)), ("峰值", f["peak"] > -0.9)] if c]
            print("%-22s %s     dur%.2f att%-3d b%s ton%.2f ring%.1f crisp%d 响度%+.1f 追%.1f %s" % ("", k, f["dur"], f["att"], "/".join("%02d" % round(100 * b) for b in f["band"]), f["ton"], f["ring"], f["crisp"], short, drive, " ".join(bad)))
    json.dump(J, open(jp, "w", encoding="utf-8"), ensure_ascii=False, indent=1)


if __name__ == "__main__":
    main()
