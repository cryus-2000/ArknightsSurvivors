"""高频通用音效候选（docs/441，12-11 用户「游戏内音效廉价」「原作音效也不一定好用」）：
hit / kill / kill_big / hurt / hurt_heavy / pickup / levelup / ui_ok / ui_move 各出三版，来源混搭：
  A 原作客户端（主仓库 build/ak_src，热更新 26-10-22-14-02-11-51447808 导出，11-05 用户确认可进包）
  B 授权录音：Kenney CC0「Impact Sounds」「Interface Sounds」（F:/ArknightsSurvivors_assets/kenney，12-11 用户同意下载）、
    Freesound CC0（build/sfx_candidates_1024/freesound，meta.json 逐条核对）、Sonniss GDC 2026 截取件 build/ui_sfx_1109b/*.wav
    （免版税可商用、免署名、不得单独再分发 / AI 训练；原始库 build/sfx_lib 12-11 已不在本机，只能用 11-09 截好的件）
  C 分层：原作或录音做主体，再叠一层录音的瞬态 / 低频
统一处理：切掉起头静音、截短、40 Hz 高通、按需低通 / 高频搁架削刺耳、1 ms 淡入 + 指数淡出，
响度按 K 计权 50 ms 短时峰值对齐现版（再加 LUFS_OFS 微调），峰值限 −1 dBFS。现版原文件备份为 <音名>_cur.wav。
输出：game/audio/sfx_cand_1211/<音名>_<a|b|c>.wav（文件名小写，asset_lint N1） + candidates.json（来源、截取、授权）；该目录有 .gdignore，不进包。
--install A,B,…：把选定版（九个音按顺序，每个一个字母）写进 game/audio/sfx/<音名>.wav；缺省推荐见 RECOMMEND。
用法：python game/tools/gen_sfx_hifreq_1211.py [--install RECOMMEND|<九个字母，逗号分隔>]
"""
import argparse, json, os, shutil
from fractions import Fraction

import numpy as np
import soundfile as sf
from scipy.signal import butter, resample_poly, sosfilt

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
MAIN = os.path.normpath(os.path.join(ROOT, "..", "..", "..")) if ".claude" in ROOT else ROOT
AK = os.path.join(MAIN, "build", "ak_src")
SON = os.path.join(MAIN, "build", "ui_sfx_1109b")
KEN = "F:/ArknightsSurvivors_assets/kenney"   # Kenney「Impact Sounds」「Interface Sounds」CC0（12-11 用户同意下载，不进 git）
FSD = os.path.join(MAIN, "build", "sfx_candidates_1024", "freesound")   # 10-24 下载的 Freesound 条目，meta.json 记许可（全部页面核对为 CC0 1.0）
SFX = os.path.join(ROOT, "game", "audio", "sfx")
OUT = os.path.join(ROOT, "game", "audio", "sfx_cand_1211")
SR = 44100
NAMES = ["hit", "kill", "kill_big", "hurt", "hurt_heavy", "pickup", "levelup", "ui_ok", "ui_move"]
LIC_AK = "原作客户端（明日方舟，热更新 26-10-22-14-02-11-51447808 导出；11-05 用户确认可进包，docs/279 A 类）"
LIC_FSD = "Freesound CC0 1.0（下载时逐条核对许可页，build/sfx_candidates_1024/freesound/meta.json）"
FSD_SRC = {"865993": "Freesound 865993 db465「mp5_fire」CC0", "827945": "Freesound 827945 areniporgen「Springfield Armory 1911 Operator (Suppressed)」CC0",
           "645316": "Freesound 645316 DarkShroom「snub_nose_357_magnum_noisegate」CC0"}
LIC_KEN = "Kenney CC0 1.0（kenney.nl，包内 License.txt）"
LIC_SON = "Sonniss GDC 2026 Game Audio Bundle：免版税可商用、免署名；不得单独再分发 / 用于 AI 训练（docs/113 §20）"
SON_SRC = {"ok_1": "UIClick_UI Button Analog Vintage Double Click Neutral（Sonniss GDC 2026）",
           "ok_2": "MECHLtch_Click Deep Mechanism Latch Button Nearfield（Sonniss GDC 2026）",
           "ok_3": "Interface Percussion Snap（Sonniss GDC 2026）",
           "move_1": "CLOCKTick_You're Running Late（Sonniss GDC 2026）",
           "move_2": "Interface Pop High Short（Sonniss GDC 2026）",
           "move_3": "MACHMech_Mechanism Counting Machine Interact Loose（Sonniss GDC 2026）",
           "start_1": "EffectiveTrailer_Booms_Vol2_214（Federico Soler，Sonniss GDC 2026）",
           "start_2": "ROBTMvmt_Tower Deploy Hitech Robot Motor Dark Thump（Epic Stock Media，Sonniss GDC 2026）",
           "start_3": "UIAlert_Collect Scifi Futuristic Electronic Bass Burst Sweep Heavy 04（Epic Stock Media，Sonniss GDC 2026）",
           "back_3": "SBvr_Power Button 003（Sonniss GDC 2026）"}
_ak_index = {}


def ak_path(name):
    if not _ak_index:
        for dp, _, fs in os.walk(AK):
            for f in fs:
                if f.endswith(".wav"):
                    _ak_index.setdefault(f[:-4], os.path.join(dp, f))
    return _ak_index[name]


def load(path):
    x, sr = sf.read(path, always_2d=True)
    x = x.mean(axis=1)
    if sr != SR:
        fr = Fraction(SR, sr).limit_denominator(2000)
        x = resample_poly(x, fr.numerator, fr.denominator)
    return x


def onset(x, thr=0.06):
    a = np.abs(x)
    return max(0, int(np.argmax(a > a.max() * thr)) - 22)


def lay(src, t0=0.0, dur=0.2, rate=1.0, gain_db=0.0, at=0.0, hp=40.0, lp=0.0, shelf=0.0, fout=0.6, trim=True):
    """一层：src = ("ak", 名) / ("son", 件名)；t0 从起音（trim）后算；rate > 1 升调变短；fout 淡出占比（指数）"""
    kind, name = src
    if kind == "ken":
        pk, fn = name.split("/")
        path = os.path.join(KEN, pk, "Audio", fn + ".ogg")
    else:
        path = ak_path(name) if kind == "ak" else (os.path.join(FSD, name + ".mp3") if kind == "fsd" else os.path.join(SON, name + ".wav"))
    x = load(path)
    s0 = (onset(x) if trim else 0) + int(t0 * SR)
    x = x[s0:s0 + int(dur * rate * SR) + 64]
    if rate != 1.0:
        fr = Fraction(1.0 / rate).limit_denominator(1000)
        x = resample_poly(x, fr.numerator, fr.denominator)
    x = x[:int(dur * SR)]
    if hp > 0:
        x = sosfilt(butter(2, hp, "high", fs=SR, output="sos"), x)
    if lp > 0:
        x = sosfilt(butter(4, lp, "low", fs=SR, output="sos"), x)
    if shelf < 0:   # 4 kHz 以上削 shelf dB（一阶高通分出高频再按比例加回）
        h = sosfilt(butter(1, 4000, "high", fs=SR, output="sos"), x)
        x = x + h * (10 ** (shelf / 20.0) - 1.0)
    n = len(x)
    x[:44] *= np.linspace(0, 1, min(44, n))
    k = int(n * fout)
    if k > 8:
        x[n - k:] *= np.exp(-np.linspace(0, 5.0, k))
    x = x / (np.abs(x).max() + 1e-9) * 10 ** (gain_db / 20.0)
    return int(at * SR), x, {"src": ("原作 " + name) if kind == "ak" else (FSD_SRC[name] if kind == "fsd" else ("Kenney %s「%s」CC0" % tuple(name.split("/")) if kind == "ken" else SON_SRC[name])), "kind": kind,
                             "cut": [round(t0, 3), round(t0 + dur * rate, 3)], "rate": rate, "gain_db": gain_db, "at": at, "lp": lp, "shelf": shelf}


def kloud(x):
    """K 计权（近似：38 Hz 高通 + 1.5 kHz 以上 +4 dB）后 50 ms 窗口的最大短时 RMS（dB）"""
    y = sosfilt(butter(2, 38, "high", fs=SR, output="sos"), x)
    y = y + sosfilt(butter(1, 1500, "high", fs=SR, output="sos"), y) * (10 ** (4 / 20.0) - 1.0)
    w = int(0.05 * SR)
    p = np.convolve(y * y, np.ones(w) / w, mode="valid") if len(y) > w else np.array([np.mean(y * y)])
    return 10 * np.log10(p.max() + 1e-12)


# 每个候选：{"zh": 一句话, "layers": [lay(...)…]}；LUFS_OFS：相对现版短时峰值响度的偏移 dB
def specs():
    A, S, F, K = "ak", "son", "fsd", "ken"
    return {
        "hit": {
            "A": ("原作钝器命中（短促宽频闷击，削 8 kHz 以上）", [lay((A, "p_imp_posnspgn_n"), 0, 0.11, lp=8000)]),
            "B": ("录音：重拳闷击（Kenney CC0）截短", [lay((K, "impact-sounds/impactPunch_heavy_001"), 0, 0.12, hp=70, lp=7000)]),
            "C": ("分层：原作刀具命中做体 + 录音闷响低频", [lay((A, "p_imp_knfgrbg_n"), 0, 0.11, lp=7000), lay((F, "827945"), 0, 0.12, gain_db=-4, lp=500)]),
        },
        "kill": {
            "A": ("原作泡沫爆裂命中（中频「噗」的一声）", [lay((A, "p_imp_bublwlf_h"), 0, 0.2, lp=7500, shelf=-4)]),
            "B": ("录音：中拳 + 木块重击（Kenney CC0），短脆有肉感", [lay((K, "impact-sounds/impactPunch_medium_002"), 0, 0.19, hp=60, lp=7000), lay((K, "impact-sounds/impactWood_heavy_003"), 0, 0.1, gain_db=-5, hp=90)]),
            "C": ("分层：原作碎裂命中做体 + 录音闷响低频", [lay((A, "p_imp_tchdmt_s"), 0, 0.2, lp=7000, shelf=-3), lay((F, "827945"), 0, 0.16, rate=0.85, gain_db=-4, lp=600)]),
        },
        "kill_big": {
            "A": ("原作重型盾击（低频为主的厚重一下）", [lay((A, "p_imp_idgfshbl_h"), 0, 0.42, lp=6000)]),
            "B": ("录音：预告片重击 + 打击乐「啪」做瞬态（Sonniss）", [lay((S, "start_1"), 0, 0.42, rate=1.15, hp=80, lp=5000), lay((S, "ok_3"), 0, 0.12, rate=0.8, gain_db=0, hp=100, lp=6000)]),
            "C": ("分层：原作重盾击 + 录音重击低频", [lay((A, "p_imp_plsldtyms_s"), 0, 0.4, lp=7000), lay((S, "start_1"), 0, 0.42, rate=1.2, gain_db=-5, lp=900)]),
        },
        "hurt": {
            "A": ("原作重拳命中（短的身体闷击）", [lay((A, "p_imp_cypunch_h1"), 0, 0.26, lp=6000, shelf=-3)]),
            "B": ("录音：重拳闷击（Kenney CC0）+ 消音手枪闷响（Freesound CC0）补中频", [lay((K, "impact-sounds/impactPunch_heavy_000"), 0, 0.24, hp=50, lp=6000), lay((F, "827945"), 0, 0.2, gain_db=-5, hp=150, lp=5000)]),
            "C": ("分层：原作拳击命中 + 录音重击低频（受击要比命中更沉）", [lay((A, "p_imp_punchhit_n"), 0, 0.22, lp=6500), lay((S, "start_1"), 0, 0.26, rate=1.3, gain_db=-4, lp=700)]),
        },
        "hurt_heavy": {
            "A": ("原作钝器重击（起音快、低频尾）", [lay((A, "p_imp_blunt_n"), 0, 0.6, lp=4000)]),
            "B": ("录音：预告片重击 + 左轮短爆降调补中频（Sonniss + Freesound CC0；手机喇叭也听得到）", [lay((S, "start_1"), 0, 0.8, hp=60, lp=3000), lay((F, "645316"), 0, 0.3, rate=0.6, gain_db=-1, hp=120, lp=3000)]),
            "C": ("分层：原作重拳 + 录音重击降调低频", [lay((A, "p_imp_powerpunch_h"), 0, 0.55, lp=4500), lay((S, "start_1"), 0, 0.8, rate=0.8, gain_db=-3, lp=400)]),
        },
        "pickup": {
            "A": ("原作计分增加（短「嗒」，无余响）", [lay((A, "g_ui_scincrease"), 0, 0.09, lp=7000)]),
            "B": ("录音：界面拨弦短音（Kenney CC0）", [lay((K, "interface-sounds/pluck_001"), 0, 0.07, lp=7000)]),
            "C": ("分层：原作吸附声削高频 + 录音「啵」做体", [lay((A, "g_ui_adsorption"), 0, 0.08, lp=6000, shelf=-6, gain_db=-4), lay((S, "move_2"), 0, 0.08, rate=0.9)]),
        },
        "levelup": {
            "A": ("原作技能升级", [lay((A, "g_ui_skillupgrade"), 0, 0.5, lp=9000, shelf=-3)]),
            "B": ("录音：收集提示低音冲击扫（Sonniss）", [lay((S, "start_3"), 0, 0.26, lp=5000, shelf=-3)]),
            "C": ("分层：原作目标达成 + 录音低音冲击", [lay((A, "g_ui_targetachieve"), 0, 0.45, lp=7000, shelf=-4), lay((S, "start_3"), 0, 0.26, gain_db=-5, lp=1500)]),
        },
        "ui_ok": {
            "A": ("原作按钮确认（低沉短按）", [lay((A, "g_ui_btn_h"), 0, 0.22)]),
            "B": ("录音：老式双击按键（Sonniss）", [lay((S, "ok_1"), 0, 0.15, lp=9000)]),
            "C": ("分层：原作详情确认做体 + 录音闩扣瞬态", [lay((A, "g_ui_detailcheck"), 0, 0.2), lay((S, "ok_2"), 0, 0.06, gain_db=-5)]),
        },
        "ui_move": {
            "A": ("原作上调刻度（短「嗒」）", [lay((A, "g_ui_tickup"), 0, 0.07, lp=7000)]),
            "B": ("录音：界面选择短「嗒」（Kenney CC0）", [lay((K, "interface-sounds/select_002"), 0, 0.05, lp=8000)]),
            "C": ("分层：原作页签切换 + 录音钟表滴答瞬态", [lay((A, "g_ui_tabswitch"), 0, 0.07, lp=7000), lay((S, "move_1"), 0, 0.04, gain_db=-6, lp=8000)]),
        },
    }


LUFS_OFS = {"pickup": -1.0, "ui_move": -1.0}
# 推荐缺省（docs/441 §4：起音快、中频有存在感、无音调余响；待用户审片改）
RECOMMEND = {"hit": "C", "kill": "C", "kill_big": "C", "hurt": "C", "hurt_heavy": "C", "pickup": "A", "levelup": "C", "ui_ok": "B", "ui_move": "C"}


def render(layers):
    n = max(at + len(x) for at, x, _ in layers)
    y = np.zeros(n)
    for at, x, _ in layers:
        y[at:at + len(x)] += x
    return y


def write(path, y):
    sf.write(path, np.clip(y, -1, 1).astype(np.float32), SR, subtype="PCM_16")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--install", default="")
    a = ap.parse_args()
    os.makedirs(OUT, exist_ok=True)
    open(os.path.join(OUT, ".gdignore"), "w").close()
    meta = {}
    for name, cands in specs().items():
        cur_bak = os.path.join(OUT, name + "_cur.wav")
        if not os.path.exists(cur_bak):
            shutil.copy2(os.path.join(SFX, name + ".wav"), cur_bak)
        ref = kloud(load(cur_bak))
        meta[name] = {"cur": {"zh": "现版：程序合成（game/tools/gen_sfx*.py）", "kloud": round(ref, 2)}}
        for key, (zh, layers) in cands.items():
            y = render(layers)
            y *= 10 ** ((ref + LUFS_OFS.get(name, 0.0) - kloud(y)) / 20.0)
            tgt = ref + LUFS_OFS.get(name, 0.0)
            for _ in range(6):   # 峰值因数高的原作 / 录音件限到 −1 dBFS 后偏轻：软削波最多追回约 3 dB
                pk = np.abs(y).max()
                if pk > 0.89:
                    y *= 0.89 / pk   # −1 dBFS
                short = tgt - kloud(y)
                if short < 0.4:
                    break
                drive = 10 ** (min(short, 1.5) / 20.0)
                y = np.tanh(y * drive / 0.89 * 1.2) / np.tanh(1.2) * 0.89
            over = kloud(y) - tgt
            if over > 0.2:
                y *= 10 ** (-over / 20.0)
            write(os.path.join(OUT, "%s_%s.wav" % (name, key.lower())), y)
            meta[name][key] = {"zh": zh, "len": round(len(y) / SR, 3), "kloud": round(kloud(y), 2), "peak_db": round(20 * np.log10(np.abs(y).max()), 2),
                               "layers": [m for _, _, m in layers],
                               "license": sorted({{"ak": LIC_AK, "son": LIC_SON, "fsd": LIC_FSD, "ken": LIC_KEN}[m["kind"]] for _, _, m in layers})}
            print("%-10s %s %.3fs kloud %.1f (现版 %.1f) %s" % (name, key, len(y) / SR, kloud(y), ref, zh))
    json.dump(meta, open(os.path.join(OUT, "candidates.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    if a.install:
        pick = RECOMMEND if a.install == "RECOMMEND" else dict(zip(NAMES, a.install.split(",")))
        for name, key in pick.items():
            src = os.path.join(OUT, (name + "_cur.wav") if key == "cur" else "%s_%s.wav" % (name, key.lower()))
            shutil.copy2(src, os.path.join(SFX, name + ".wav"))
            print("装入", name, "←", key)


if __name__ == "__main__":
    main()
