# -*- coding: utf-8 -*-
"""合成音效升级试听片（docs/455）：build/sfx_upgrade_1225/音效候选试听_1225.mp4（30 fps，≤ 30 MB）。
第一段 实战通用音：每个编号依次「现版 / A / B…」，每版单发 0.7 秒 + 同一段实战 2 秒（画面、配乐、别的音完全相同，只换这一个音）
第二段 萨米 Boss 材料音：每种材料一招，同一段画面依次「现版 / A / B」（现版 = 五种材料共用的 cue_* 低音）
第三段 整体：两主题实战 + Boss 各一段，现版一遍、推荐方案全换一遍
混音沿用 tools/sfx_overhaul_rec.py（音效 0.9、配乐 0.8、末级压限），候选在 game/audio/sfx_cand_1225/，编号和取材窗口写在 PLAN。
py -3.12 tools/sfx_upgrade_cut.py [--check] [--now | --batch2]   --check 只算响度与次数，不出片；
  --now 出 13–17 装进游戏后的 Boss 实录；--batch2 出第二批（18–24 号）候选试听
"""
import json, os, shutil, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sfx_overhaul_rec as R
import sfx_upgrade_rec as U
from sfx_upgrade_plan import COMMON, BOSS, WHOLE, COMMON2, CUR2, CAND2, NOW, SOLO

CAND = os.path.join(R.ROOT, "game", "audio", "sfx_cand_1225")
J = json.load(open(os.path.join(CAND, "candidates.json"), encoding="utf-8"))
FPS, SR = R.FPS, R.SR


def cand(n, k):
    return os.path.join(CAND, "%s_%s.wav" % (n, k.lower()))


def rec_sub(skip=()):
    """推荐方案的替换表（通用音直接按文件名换）"""
    return {n: cand(n, v["rec"]) for n, v in J.items() if not n.startswith("bm_") and v["rec"] not in ("", "现版") and n not in skip}


def mat_at(T, fr, spec):
    """这一帧属于哪种材料：按招名时段（出招帧起，到下一招出招前）"""
    cur = spec.get("base", "")
    for pf, nm, _ in T["moves"]:
        if fr >= pf:
            cur = spec["moves"].get(nm, spec.get("base", ""))
    return cur


def boss_trace(T, spec, letter):
    """把共用的 cue_* / 落地 boom / 触手 / 低音 hit 换成材料音：起手 cue → 材料起手；同一帧结算的几条并成一条材料命中。
    spec.amb = 连着落的小落点（boom，如藤蔓熔岩口、意志冰凌）用的材料，比招式低 4 dB，spec.gap 帧内只放一声。letter 为 {材料: 字母} 或单个字母"""
    out, hit_f = [], {}
    f_hit = {e[0] for e in T["trace"] if e[1].startswith("cue_") and e[1].endswith("_hit")}
    L = (lambda m: letter) if isinstance(letter, str) else (lambda m: letter.get(m, "A"))
    sub, last = {}, -99

    def put(fr, m, part, vol, pitch):
        k = L(m)
        nm = "bm_%s_%s" % (m, part)
        if k not in J[nm]["v"]:
            k = J[nm]["rec"]
        key = nm + "#" + k
        sub[key] = cand(nm, k)
        out.append([fr, key, vol, pitch])

    for e in T["trace"]:
        fr, name, vol, pitch = e[0], e[1], float(e[2]), float(e[3])
        m = mat_at(T, fr, spec)
        if name.startswith("cue_") and name.endswith("_start") and m:
            put(fr, m, "start", max(vol, -5.0), pitch)
        elif name.startswith("cue_") and name.endswith("_hit") and m:
            if hit_f.get(fr) is None:
                hit_f[fr] = 1
                put(fr, m, "hit", max(vol, -2.0), pitch)
        elif name in ("boom", "tentacle", "swing") or (name == "hit" and pitch < 0.62):
            if fr in f_hit and m:
                continue   # 并进材料命中
            if name == "boom" and (spec.get("amb") or m):
                if fr - last < spec.get("gap", 0):
                    continue
                last = fr
                put(fr, spec.get("amb") or m, "hit", vol - 4.0, 1.0 + ((fr * 7) % 11 - 5) * 0.012)
            else:
                out.append(e)
        else:
            out.append(e)
    return out, sub


def one(name, path, vol, pitch, secs=0.7):
    y = np.zeros(int(secs * SR))
    R.place(y, R.decode(path), int(0.08 * SR), pitch, 10 ** ((vol + R.BUS["SFX"]) / 20))
    return y


def clearest(T, name, secs):
    """这个音最听得清的一段从第几秒起：逐 50 毫秒算它占全混音的能量比，取窗口内合计最高的（只按次数挑会挑到被别的重音盖住的地方）"""
    f0, n = T["frame0"], int(T["n"])
    only = R.mix([e for e in T["trace"] if e[1] == name], {}, f0, n, {})
    rest = R.mix([e for e in T["trace"] if e[1] != name], T["mus"], f0, n, {})
    b = int(0.05 * SR)
    m = min(len(only), len(rest)) // b
    eo, er = [np.square(y[:m * b]).reshape(m, b).sum(1) + 1e-9 for y in (only, rest)]
    c = np.concatenate([[0], np.cumsum(eo / (eo + er))])
    w = int(round(secs / 0.05))
    k = max(range(2, max(3, m - w)), key=lambda i: c[i + w] - c[i] - (0.5 * (eo / (eo + er))[i - 2:i + 1].max()))   # 别从一声的中间切进去
    return round(k * 0.05 * FPS) / FPS


class Cut:
    """画面逐段编成无声片，声音整条拼好最后一次合进去（逐段带 AAC 再拼，每段多出几十毫秒，三分钟会差出近 4 秒）"""

    def __init__(self, tmp):
        self.tmp, self.jobs, self.au, self.n, self.log = tmp, [], [], 0, []

    def seg(self, tag, t0, secs, au, text, sub="", still=False):
        n = int(round(secs * FPS))
        a0, a1 = int(round(self.n / FPS * SR)), int(round((self.n + n) / FPS * SR))
        self.n += n
        au = R.limit(au)[: a1 - a0]
        au = np.pad(au, (0, a1 - a0 - len(au)))
        k = 132   # 段头段尾 3 毫秒淡入淡出，切换处不「啪」
        au[:k] *= np.linspace(0, 1, k)
        au[-k:] *= np.linspace(1, 0, k)
        self.au.append(au)
        self.jobs.append((os.path.join(self.tmp, "%03d.mp4" % len(self.jobs)), os.path.join(R.OUT, tag, "video.mp4"), t0, n, text, sub, still))

    @staticmethod
    def enc(j):
        p, video, t0, n, text, sub, still = j
        vf = ("trim=end_frame=1,loop=loop=%d:size=1:start=0,setpts=N/%d/TB," % (n + 2, FPS) if still else "") + R.label_args(text, sub) + ",scale=960:540:flags=lanczos"
        subprocess.run([R.FF, "-y", "-loglevel", "error", "-ss", "%.3f" % t0, "-i", video, "-an", "-vf", vf, "-r", str(FPS), "-frames:v", str(n),
                        "-c:v", "libx264", "-preset", "veryfast", "-crf", "14", "-pix_fmt", "yuv420p", p], check=True)

    def run(self, final, mb=27.5):
        """压到 mb 兆以内：两遍编码，声音 192 kbps"""
        with ThreadPoolExecutor(4) as ex:
            list(ex.map(self.enc, self.jobs))
        raw, wav, log = [os.path.join(self.tmp, f) for f in ("raw.mp4", "all.wav", "pass")]
        R.concat([j[0] for j in self.jobs], raw)
        R.write_wav(wav, np.concatenate(self.au))
        base = [R.FF, "-y", "-loglevel", "error", "-i", raw, "-i", wav, "-r", str(FPS), "-c:v", "libx264", "-preset", "veryfast",
                "-b:v", "%dk" % int(mb * 8000 / (self.n / FPS) - 200), "-pix_fmt", "yuv420p", "-passlogfile", log]
        subprocess.run(base + ["-map", "0:v", "-pass", "1", "-an", "-f", "null", os.devnull], check=True)
        subprocess.run(base + ["-map", "0:v", "-map", "1:a", "-pass", "2", "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart", final], check=True)


def now_cut(C, tr):
    """13–17 装进去之后的实录：录到什么放什么"""
    t_at = 0.0
    for tag, t0, secs, zh in NOW:
        T = tr(tag)
        au = R.mix(T["trace"], T["mus"], T["frame0"] + int(t0 * FPS), int(secs * FPS), {})
        C.seg(tag, t0, secs, au, zh, "已换新音", False)
        print("%d:%02d  %s  峰值响度 %.1f" % (int(t_at) // 60, int(t_at) % 60, zh, U.klevel(au)))
        t_at += secs
    return t_at


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    check = "--check" in sys.argv
    b2 = "--batch2" in sys.argv
    TT = {}

    def tr(tag):
        if tag not in TT:
            TT[tag] = R.load(tag)[1]
        return TT[tag]

    tmp = os.path.join(R.OUT, "tmp_cut")
    os.makedirs(tmp, exist_ok=True)
    C = Cut(tmp)
    if "--now" in sys.argv:
        secs = now_cut(C, tr)
        if not check:
            final = os.path.join(R.OUT, "Boss材料音实录_1225.mp4")
            C.run(final)
            shutil.rmtree(tmp, ignore_errors=True)
            print(final, "%.1f MB" % (os.path.getsize(final) / 1e6), "时长 %.0f 秒" % secs)
        return
    t_at = 0.0
    marks = []
    for i, (name, tag, secs) in enumerate(COMMON2 if b2 else COMMON, 18 if b2 else 1):
        T = tr(tag)
        if not secs:   # 没有实战段：每版单发放两遍
            marks.append((t_at, "%d %s，只有单发" % (i, J[name]["zh"])))
            for k in ["现版"] + sorted(J[name]["v"]):
                ls = CUR2[name] if k == "现版" else [(None,) + CAND2[name]]
                y = np.zeros(int(1.4 * SR))
                for nm, vol, pit in ls:
                    R.place(y, R.decode(R.sfx_path(nm, {}) if nm else cand(name, k)), int(0.08 * SR), pit, 10 ** ((vol + R.BUS["SFX"]) / 20))
                star = "  ★推荐" if k == J[name]["rec"] else ""
                C.seg(tag, 0.5, 2.8, np.concatenate([y, y]), "%d-%s  %s%s" % (i, k, J[name]["zh"], star), "单发两遍", True)
                t_at += 2.8
            continue
        ev = [e for e in T["trace"] if e[1] == name]
        b = clearest(T, name, secs)
        ff = T["frame0"] + int(b * FPS)
        vol = float(np.median([e[2] for e in ev]))
        pit = float(np.median([e[3] for e in ev]))
        vol, pit = SOLO.get(name, (vol, pit)) if b2 else (vol, pit)
        vs = [("现版", R.sfx_path(name, {}))] + [(k, cand(name, k)) for k in J[name]["v"]]
        n_in = sum(1 for e in ev if ff <= e[0] < ff + secs * FPS)
        marks.append((t_at, "%d %s（%s），窗口内 %d 次" % (i, J[name]["zh"], name, n_in)))
        for k, p in vs:
            star = "  ★推荐" if k == J[name]["rec"] else ""
            title = "%d-%s  %s%s" % (i, k, J[name]["zh"], star)
            C.seg(tag, b, 0.7, one(name, p, vol, pit), title, "单发", True)
            au = R.mix(T["trace"], T["mus"], ff, int(secs * FPS), {} if k == "现版" else {name: p})
            C.seg(tag, b, secs, au, title, "实战", False)
            t_at += 0.7 + secs
    nb = len(COMMON)
    for i, (m, tag, t0, secs, spec) in enumerate([] if b2 else BOSS, nb + 1):
        T = tr(tag)
        ff = T["frame0"] + int(t0 * FPS)
        nm = J["bm_%s_hit" % m]
        zh = nm["zh"].split(" ")[0]
        ks = ["现版"] + sorted(set(nm["v"]) | set(J["bm_%s_start" % m]["v"]))
        marks.append((t_at, "%d Boss 材料音 · %s（%s）" % (i, zh, spec["title"])))
        for k in ks:
            if k == "现版":
                t2, sub = T["trace"], {}
            else:
                t2, sub = boss_trace(T, spec, k)
            star = "  ★推荐" if k == nm["rec"] else ""
            C.seg(tag, t0, secs, R.mix(t2, T["mus"], ff, int(secs * FPS), sub), "%d-%s  Boss %s%s" % (i, k, zh, star), spec["title"], False)
            t_at += secs
    for tag, t0, secs, zh, spec in [] if b2 else WHOLE:
        T = tr(tag)
        ff = T["frame0"] + int(t0 * FPS)
        marks.append((t_at, "整体 · " + zh))
        for lab in ("现版", "推荐全换"):
            sub, t2 = {}, T["trace"]
            if lab != "现版":
                if spec:
                    t2, sub = boss_trace(T, spec, {m: J["bm_%s_hit" % m]["rec"] for m in ("ice", "earth", "wood", "fire", "sand")})
                sub = {**rec_sub(), **sub}
            au = R.mix(t2, T["mus"], ff, int(secs * FPS), sub)
            C.log.append((tag, lab, U.klevel(au)))
            C.seg(tag, t0, secs, au, "整体 · %s · %s" % (zh, lab), "", False)
            t_at += secs
    for t, s in marks:
        print("%d:%02d  %s" % (int(t) // 60, int(t) % 60, s))
    for l in C.log:
        print("整体短时峰值响度 %s %s %.1f" % l)
    if check:
        return
    final = os.path.join(R.OUT, "音效候选第二批_1225.mp4" if b2 else "音效候选试听_1225.mp4")
    C.run(final)
    shutil.rmtree(tmp, ignore_errors=True)
    print(final, "%.1f MB" % (os.path.getsize(final) / 1e6), "时长 %.0f 秒" % t_at)


if __name__ == "__main__":
    main()
