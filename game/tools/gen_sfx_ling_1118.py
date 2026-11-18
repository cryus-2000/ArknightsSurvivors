#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""令（docs/370 §4）的干员音效与终结技音效：只用原作令系录音（lanternsoul / lanternevolution 一族，用户 11-05 确认原作音源可进包），截一段、淡出、削低频轰鸣，不新合成。

  op_ling_atk   普攻灯影出手          p_atk_lantern_s           0.00–0.34 秒
  op_ling_hit   清平 / 逍遥 / 墨龙出手 p_imp_lanternsoul_n       0.00–0.40 秒
  op_ling_big   弦惊第二形态剑势      p_imp_lanternsoulsword_n  0.00–0.80 秒
  op_ling_end   龙散去（天赋）        p_skill_lanternsoulend    0.00–0.70 秒
  op_ling_s1    重进酒（召清平）      p_skill_lantern_cast      0.00–1.00 秒
  op_ling_s2    笑鸣瑟（召逍遥 + 鸣瑟）p_skill_lantern           0.00–1.20 秒
  op_ling_s3    宁作吾（弦惊合龙）    p_skill_lanternevolution  0.00–1.80 秒
  ult_ling_sf   终结技定格提示        p_imp_lanternsoul_h       0.00–0.50 秒
  ult_ling_cast 起笔铺墨池            p_skill_lanternsoulboost  0.00–1.00 秒
  ult_ling_roll 卷行（第一下）        p_atk_lanternsoul_h       0.00–0.80 秒
  ult_ling_final 下劈（冲击帧第一拍）  p_imp_lanternsoulsword_h  0.00–1.60 秒

响度：峰值归一（普攻 / 出手 −9 dBFS，技能 / 终结技 −4 dBFS），80 Hz 高通去轰鸣，末尾 60–200 ms 线性淡出；单声道 44.1 kHz 16 位（同现有 op_* / ult_*）。
原作素材在主仓库 build/ak_src/flat/、wav_atk/（不进 git）。

用法（仓库根目录）：python game/tools/gen_sfx_ling_1118.py           → 只写 build/sfx_ling_1118/
                    python game/tools/gen_sfx_ling_1118.py --apply   → 再写进 game/audio/sfx/
"""
import argparse, os, shutil

import numpy as np
import soundfile as sf
from scipy.signal import butter, sosfilt

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
MAIN = os.path.dirname(os.path.dirname(os.path.dirname(ROOT))) if ".claude" in ROOT else ROOT
AK = [os.path.join(MAIN, "build", "ak_src", "flat"), os.path.join(MAIN, "build", "ak_src", "wav_atk")]
SFX = os.path.join(ROOT, "game", "audio", "sfx")
OUT = os.path.join(MAIN, "build", "sfx_ling_1118")
SR = 44100

# 名字 → (原作文件, 起, 长, 峰值 dBFS, 淡出秒)
TABLE = {
    "op_ling_atk": ("p_atk_lantern_s.wav", 0.0, 0.34, -9.0, 0.08),
    "op_ling_hit": ("p_imp_lanternsoul_n.wav", 0.0, 0.40, -9.0, 0.10),
    "op_ling_big": ("p_imp_lanternsoulsword_n.wav", 0.0, 0.80, -6.0, 0.20),
    "op_ling_end": ("p_skill_lanternsoulend.wav", 0.0, 0.70, -8.0, 0.20),
    "op_ling_s1": ("p_skill_lantern_cast.wav", 0.0, 1.00, -4.0, 0.20),
    "op_ling_s2": ("p_skill_lantern.wav", 0.0, 1.20, -4.0, 0.25),
    "op_ling_s3": ("p_skill_lanternevolution.wav", 0.0, 1.80, -4.0, 0.30),
    "ult_ling_sf": ("p_imp_lanternsoul_h.wav", 0.0, 0.50, -6.0, 0.12),
    "ult_ling_cast": ("p_skill_lanternsoulboost.wav", 0.0, 1.00, -4.0, 0.25),
    "ult_ling_roll": ("p_atk_lanternsoul_h.wav", 0.0, 0.80, -5.0, 0.20),
    "ult_ling_final": ("p_imp_lanternsoulsword_h.wav", 0.0, 1.60, -3.0, 0.40),
}


def find(name):
    for d in AK:
        p = os.path.join(d, name)
        if os.path.exists(p):
            return p
    raise FileNotFoundError(name)


def load(name, t0, dur):
    x, sr = sf.read(find(name), always_2d=True)
    x = x.mean(axis=1)
    if sr != SR:
        x = np.interp(np.arange(0, len(x), sr / SR), np.arange(len(x)), x)
    return x[int(t0 * SR):int((t0 + dur) * SR)].copy()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--apply", action="store_true")
    a = ap.parse_args()
    os.makedirs(OUT, exist_ok=True)
    hp = butter(4, 80, "high", fs=SR, output="sos")
    total = 0
    for nm, (src, t0, dur, peak, fade) in TABLE.items():
        x = load(src, t0, dur)
        x = sosfilt(hp, x)
        n = int(fade * SR)
        if n > 0 and n < len(x):
            x[-n:] *= np.linspace(1.0, 0.0, n)
        x[:int(0.003 * SR)] *= np.linspace(0.0, 1.0, int(0.003 * SR))   # 3 ms 淡入去爆音
        m = float(np.max(np.abs(x))) or 1.0
        x = x / m * (10 ** (peak / 20.0))
        p = os.path.join(OUT, nm + ".wav")
        sf.write(p, x.astype(np.float32), SR, subtype="PCM_16")
        total += os.path.getsize(p)
        print("%-16s %-30s %.2f 秒  %4d KB" % (nm, src, len(x) / SR, os.path.getsize(p) // 1024))
        if a.apply:
            shutil.copy(p, os.path.join(SFX, nm + ".wav"))
    print("合计 %.2f MB%s" % (total / 1048576.0, "（已写进 game/audio/sfx/）" if a.apply else ""))


if __name__ == "__main__":
    main()
