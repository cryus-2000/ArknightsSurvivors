# -*- coding: utf-8 -*-
"""音效特征（docs/455）：选素材和验收候选用的客观量，不替代人耳。
每个文件一行：长度、起音毫秒、有效长度（包络掉 30 dB）、频谱重心、四段能量占比、尾巴铃响（同 docs/441 §7：峰后 60–400 ms 在 2–9 kHz 的谱峰 / 中位数 log10，>3 = 听得出的叮）、
音调性（全段 100–6000 Hz 里最强 3 根谱线占的能量，纯正弦接近 1，噪声接近 0）、起音脆度（起音后 15 毫秒内 6 kHz 以上峰值 dBFS）、击打次数。
python tools/sfx_feat.py <输出.json> <文件或目录>...   （目录递归找 .wav / .ogg）
"""
import json, os, sys
import numpy as np
import soundfile as sf
from math import gcd
from scipy.signal import butter, resample_poly, sosfilt

SR = 44100
SOS_HP6 = butter(4, 6000, "highpass", fs=SR, output="sos")
SOS_BP = butter(4, [2000, 9000], "bandpass", fs=SR, output="sos")


def load(p):
    x, sr = sf.read(p, always_2d=True)
    x = x.mean(axis=1)
    if sr != SR and len(x):
        k = gcd(SR, sr)
        x = resample_poly(x, SR // k, sr // k)
    return x


def feat(x):
    if len(x) < 512 or np.abs(x).max() < 1e-4:
        return None
    pk = np.abs(x).max()
    y = x / pk
    w = 220
    e = np.sqrt(np.convolve(y * y, np.ones(w) / w, mode="same"))[::44]
    ip = int(e.argmax())
    on = int(np.argmax(e > e.max() * 0.1))
    dead = np.where(e[ip:] < e.max() * 10 ** (-30 / 20))[0]
    eff = (int(dead[0]) if len(dead) else len(e) - ip) + ip - on
    n = min(len(y), int(1.5 * SR))
    s = y[on * 44:on * 44 + n]
    S = np.abs(np.fft.rfft(s * np.hanning(len(s)))) ** 2
    f = np.fft.rfftfreq(len(s), 1 / SR)
    T = S.sum() + 1e-18
    band = [float(S[(f >= a) & (f < b)].sum() / T) for a, b in [(0, 200), (200, 1000), (1000, 4000), (4000, 22050)]]
    cen = float((f * S).sum() / T)
    m = (f > 100) & (f < 6000)
    Sm = S[m].copy()
    tot = Sm.sum() + 1e-18
    df = f[1] - f[0]
    hw = max(2, int(15 / df))
    ton = 0.0
    for _ in range(3):
        i = int(Sm.argmax())
        a, b = max(0, i - hw), i + hw + 1
        ton += float(Sm[a:b].sum() / tot)
        Sm[a:b] = 0
    p = int(np.argmax(np.abs(y)))
    t = sosfilt(SOS_BP, y)[p + int(0.06 * SR):p + int(0.4 * SR)]
    ring = 0.0
    if len(t) > 2048 and np.abs(t).max() > 1e-4:
        Q = np.abs(np.fft.rfft(t * np.hanning(len(t)))) ** 2
        ft = np.fft.rfftfreq(len(t), 1 / SR)
        q = Q[(ft > 2000) & (ft < 9000)]
        ring = float(np.log10(q.max() / (np.median(q) + 1e-18)))
    h = sosfilt(SOS_HP6, y)[on * 44:on * 44 + int(0.015 * SR) + 44]
    crisp = float(20 * np.log10(np.abs(h).max() + 1e-6)) if len(h) else -120.0
    d = np.diff(np.concatenate([[0], e]))
    hits, last = 0, -99
    for i in np.where(d > e.max() * 0.06)[0]:
        if i - last > 60:
            hits += 1
        last = i
    return {"dur": round(len(x) / SR, 3), "att": ip - on, "eff": round(eff / 1000, 3), "cen": round(cen), "band": [round(v, 2) for v in band], "ton": round(ton, 2),
            "ring": round(ring, 1), "crisp": round(crisp), "hits": hits, "peak": round(float(20 * np.log10(pk)), 1)}


def walk(ps):
    for p in ps:
        if os.path.isfile(p):
            yield p
        for dp, _, fs in os.walk(p):
            for f in fs:
                if f.endswith((".wav", ".ogg")):
                    yield os.path.join(dp, f)


def main():
    out = {}
    for p in walk(sys.argv[2:]):
        try:
            r = feat(load(p))
        except Exception as ex:
            r = None
            print("读不了", p, ex, file=sys.stderr)
        if r:
            r["path"] = p.replace("\\", "/")
            out[os.path.splitext(os.path.basename(p))[0]] = r
    json.dump(out, open(sys.argv[1], "w", encoding="utf-8"), ensure_ascii=False)
    print(len(out), "个")


if __name__ == "__main__":
    main()
