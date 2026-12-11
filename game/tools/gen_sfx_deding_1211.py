"""去「叮铃」候选（docs/441 §7，12-11 用户澄清：嫌的主要是高频叮声 / 铃声 / 清脆音调）。
排在前面的高频音每个出 2–3 版：
  闷   现版降调 + 低通（叮的基频压到 2 kHz 以下、泛音切掉）
  短   现版只留起头几十毫秒，尾巴的铃声余响剪掉，再低通、降音量
  换   换成不带音调的闷声（原作客户端 / Kenney CC0 / Sonniss 截取件，来源与授权同 gen_sfx_hifreq_1211.py）
  删   不出文件：balance.json sfx/mute 里列名即可整条不放
响度：按 K 计权 50 ms 短时峰值对齐现版再加 db（去叮一律不比现版响）；峰值限 −1 dBFS。
输出 game/audio/sfx_cand_1211/ding/<音名>_<键小写>.wav + ding.json（现版备份 <音名>_cur.wav）；目录在 sfx_cand_1211 下，不进包。
--install 名=键,…：把选定版写进 game/audio/sfx/<音名>.wav（键 cur = 还原现版）。
用法：python game/tools/gen_sfx_deding_1211.py [--install RECOMMEND|relic=B,…]
"""
import argparse, json, os, shutil, sys
from fractions import Fraction

import numpy as np
from scipy.signal import butter, resample_poly, sosfilt

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_sfx_hifreq_1211 as H

SR = H.SR
SFX = H.SFX
OUT = os.path.join(H.OUT, "ding")


def tame(name, rate=1.0, lp=0.0, keep=0.0, fade=0.05, hp=0.0, shelf=0.0):
    """现版文件变形：rate < 1 降调（变长）；keep > 0 只留起头 keep 秒 + fade 秒指数淡出"""
    x = H.load(os.path.join(OUT, name + "_cur.wav"))
    if rate != 1.0:
        fr = Fraction(1.0 / rate).limit_denominator(1000)
        x = resample_poly(x, fr.numerator, fr.denominator)
    if keep > 0:
        s0 = H.onset(x)
        n = int((keep + fade) * SR)
        x = x[s0:s0 + n].copy()
        k = int(fade * SR)
        if len(x) > k:
            x[-k:] *= np.exp(-np.linspace(0, 6.0, k))
    if hp > 0:
        x = sosfilt(butter(2, hp, "high", fs=SR, output="sos"), x)
    if lp > 0:
        x = sosfilt(butter(4, lp, "low", fs=SR, output="sos"), x)
    if shelf < 0:
        h = sosfilt(butter(1, 3000, "high", fs=SR, output="sos"), x)
        x = x + h * (10 ** (shelf / 20.0) - 1.0)
    return [(0, x, {"src": "现版变形", "kind": "cur", "rate": rate, "lp": lp, "keep": keep, "shelf": shelf})]


NAMES = ["op_irene_atk", "op_irene_big", "op_mizuki_atk", "op_irene_s1", "relic", "crit_tick", "ult_ready", "swing", "skill", "levelup", "hh_star6"]


# 名 -> {键: (一句话, 层 | None=删, 相对现版响度 dB)}
def specs():
    L = H.lay
    def op3(n, rate, lp, keep):
        return {"A": ("闷：降到 %.2f 倍 + %.1f kHz 低通" % (rate, lp / 1000), tame(n, rate=rate, lp=lp), -2.0),
                "B": ("短：只留 %d 毫秒 + 5 kHz 低通，尾巴剪掉" % int(keep * 1000 + 30), tame(n, keep=keep, fade=0.03, lp=5000), -3.0),
                "C": ("降音量：现版低 5 dB（balance.json sfx/vol_ofs）", tame(n), -5.0)}
    return {
        # 干员音（gen_sfx_ops.py 合成件）：普攻 / 重击每秒数次，2 kHz 以上的「叮」尾巴最密
        "op_irene_atk": op3("op_irene_atk", 0.8, 3000, 0.04),
        "op_irene_big": op3("op_irene_big", 0.85, 2500, 0.08),
        "op_mizuki_atk": op3("op_mizuki_atk", 0.8, 3000, 0.05),
        "op_irene_s1": op3("op_irene_s1", 0.8, 3000, 0.1),
        # 藏品 / 补给箱 / 护盾 / 磁铁 / 选卡确认共用：7 个 1.8–3.6 kHz 正弦叮（gen_sfx.py），调用处还升调到 1.2–1.6
        "relic": {
            "A": ("闷：降一个八度 + 2.2 kHz 低通 + 只留 0.28 秒", tame("relic", rate=0.5, lp=2200, keep=0.22, fade=0.06), -3.0),
            "B": ("换：原作 g_ui_collection_rl6（水月藏品获得）0–0.5 秒 + 5 kHz 低通", [L(("ak", "g_ui_collection_rl6"), 0.0, 0.5, lp=5000, shelf=-6, fout=0.5)], -2.0),
            "C": ("换：原作 g_ui_rlimprstngth 低频闷响 0–0.45 秒 + Kenney 软落地", [L(("ak", "g_ui_rlimprstngth"), 0.0, 0.45, lp=4000, fout=0.5),
                                                                            L(("ken", "interface-sounds/drop_002"), 0.0, 0.2, gain_db=-6, lp=3000)], -2.0),
        },
        "crit_tick": {
            "A": ("闷：降到 0.55 倍 + 2.5 kHz 低通 + 只留 0.06 秒", tame("crit_tick", rate=0.55, lp=2500, keep=0.04, fade=0.03), -4.0),
            "B": ("换：Kenney impactMetal_light 短促金属磕碰 + 4 kHz 低通（无音调余响）", [L(("ken", "impact-sounds/impactMetal_light_000"), 0.0, 0.09, lp=4000, fout=0.7)], -4.0),
            "X": ("删：暴击只靠画面（白闪 / 大号伤害数字）", None, 0.0),
        },
        "ult_ready": {
            "A": ("闷：拇指琴降到 0.75 倍 + 3 kHz 低通", tame("ult_ready", rate=0.75, lp=3000), -2.0),
            "B": ("短：只留第一下 0.12 秒 + 4 kHz 低通 + 低 4 dB", tame("ult_ready", keep=0.1, fade=0.06, lp=4000), -4.0),
            "C": ("换：原作 g_ui_energyblockfill（能量格充满）0–0.4 秒 + 5 kHz 低通", [L(("ak", "g_ui_energyblockfill"), 0.0, 0.4, lp=5000, fout=0.5)], -2.0),
        },
        "swing": {
            "A": ("闷：降到 0.85 倍 + 2.5 kHz 低通 + 低 3 dB", tame("swing", rate=0.85, lp=2500), -3.0),
            "B": ("换：Kenney 布料挥动（无音调，低 3 dB）", [L(("ken", "impact-sounds/impactSoft_medium_001"), 0.0, 0.16, lp=5000, fout=0.6)], -3.0),
        },
        "skill": {
            "A": ("闷：降到 0.8 倍 + 2.5 kHz 低通 + 只留 0.35 秒", tame("skill", rate=0.8, lp=2500, keep=0.3, fade=0.08), -3.0),
            "B": ("短：只留 0.18 秒 + 4 kHz 低通", tame("skill", keep=0.14, fade=0.06, lp=4000), -3.0),
        },
        "levelup": {
            "A": ("闷：现装 C 版降到 0.75 倍 + 2.5 kHz 低通 + 只留 0.3 秒", tame("levelup", rate=0.75, lp=2500, keep=0.24, fade=0.08), -3.0),
            "B": ("换：原作 g_ui_rlimprstngth 低频闷响（无上行音阶）", [L(("ak", "g_ui_rlimprstngth"), 0.0, 0.5, lp=4000, fout=0.5)], -2.0),
        },
        "hh_star6": {
            "A": ("闷：上行钟音降到 0.7 倍 + 3 kHz 低通 + 只留 0.8 秒", tame("hh_star6", rate=0.7, lp=3000, keep=0.7, fade=0.15), -4.0),
            "B": ("短：只留 0.35 秒 + 4 kHz 低通", tame("hh_star6", keep=0.25, fade=0.1, lp=4000), -4.0),
            "X": ("删：光炸只留 hh_burst", None, 0.0),
        },
    }


# 推荐（docs/441 §7）：「闷」版对正弦叮没用（降调后仍是音调，尾巴照样铃），「短」版把铃声余响剪掉最有效。
# op_irene_big 选 C = 不换文件，balance.json sfx/vol_ofs −5 dB；relic 另有 sfx/pitch_max 1.0
RECOMMEND = {"op_irene_atk": "B", "op_mizuki_atk": "B", "op_irene_s1": "B", "relic": "B", "crit_tick": "A", "swing": "B", "skill": "A",
             "ult_ready": "B", "levelup": "B", "hh_star6": "B"}
RECOMMEND_VOL = {"op_irene_big": "C"}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--install", default="")
    ap.add_argument("--only", default="")
    a = ap.parse_args()
    os.makedirs(OUT, exist_ok=True)
    jp = os.path.join(OUT, "ding.json")
    meta = json.load(open(jp, encoding="utf-8")) if os.path.exists(jp) else {}
    only = [k for k in a.only.split(",") if k]
    for name in NAMES:   # 现版 = 本分支此刻 game/audio/sfx 里的文件（levelup 已是第一批装入的 C 版）
        bak = os.path.join(OUT, name + "_cur.wav")
        if not os.path.exists(bak):
            shutil.copy2(os.path.join(SFX, name + ".wav"), bak)
    for name, cands in specs().items():
        if only and name not in only:
            continue
        bak = os.path.join(OUT, name + "_cur.wav")
        ref = H.kloud(H.load(bak))
        meta[name] = {"cur": {"zh": "现版", "kloud": round(ref, 2)}}
        for key, (zh, layers, db) in cands.items():
            if layers is None:
                meta[name][key] = {"zh": zh, "mute": True}
                continue
            y = H.render(layers)
            tgt = ref + db
            y *= 10 ** ((tgt - H.kloud(y)) / 20.0)
            pk = np.abs(y).max()
            if pk > 0.89:
                y *= 0.89 / pk
            H.write(os.path.join(OUT, "%s_%s.wav" % (name, key.lower())), y)
            lic = sorted({{"ak": H.LIC_AK, "son": H.LIC_SON, "fsd": H.LIC_FSD, "ken": H.LIC_KEN, "cur": "同现版（docs/279）"}[m["kind"]] for _, _, m in layers})
            meta[name][key] = {"zh": zh, "len": round(len(y) / SR, 3), "kloud": round(H.kloud(y), 2), "db": db, "layers": [m for _, _, m in layers], "license": lic}
            print("%-10s %s %.3fs kloud %.1f（现版 %.1f）%s" % (name, key, len(y) / SR, H.kloud(y), ref, zh))
    json.dump(meta, open(jp, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    rec = dict(RECOMMEND)
    rec.update(RECOMMEND_VOL)
    json.dump(rec, open(os.path.join(OUT, "recommend.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    if a.install:
        pick = RECOMMEND if a.install == "RECOMMEND" else dict(kv.split("=") for kv in a.install.split(","))
        for name, key in pick.items():
            src = os.path.join(OUT, (name + "_cur.wav") if key == "cur" else "%s_%s.wav" % (name, key.lower()))
            if os.path.exists(src):
                shutil.copy2(src, os.path.join(SFX, name + ".wav"))
                print("装入", name, "←", key)


if __name__ == "__main__":
    main()
