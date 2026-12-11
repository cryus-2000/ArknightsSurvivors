# -*- coding: utf-8 -*-
"""高频音效重做（docs/441，12-11）：后期混战录像 + 叠响诊断 + 候选对照 mp4。

录像口径同 tools/exu_sync_rec.py / ult_rec.py：测试局照旧 --audio-driver Dummy 静音，录屏时 --sfxtrace 记下每次「真正放出」的音效
（sfx.gd 节流之后），MUSTRACE 记配乐，这里离线混音合进 mp4（音效 + 配乐，总线按玩家缺省设置：配乐 0.8 / 音效 0.9）。
--fixed-fps 30 时 sfx.gd 的节流时钟按渲染帧算（_clock），录像里的叠响与真机实时一致。

子命令：
  run   --tag cur|new [--bal ...]   录一段（缺省 8:00 起 30 秒），存 build/sfx_overhaul_1211/<tag>/：video.mp4（无声）、trace.json、reqlog.txt（SFXLOG 请求）
  diag  --tag cur                   每秒请求 / 实播次数、同名同时在响数、同帧开播数 → 打印 markdown（贴进 docs/441）
  cands                             每个音：现版 / A / B / C 各「单发 ×3 + 3 秒实机」→ <音名>.mp4，再拼 候选总览.mp4
  compare                           现版（cur 录像 + 旧文件）与新版缺省（new 录像 + 推荐文件）各 20 秒 → 现版对新版.mp4
候选文件在 game/audio/sfx_cand_1211/<音名>_<a|b|c>.wav（.gdignore，不进包），现版原文件备份为 <音名>_cur.wav
"""
import argparse, glob, json, os, shutil, subprocess, sys, wave
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import godot_runner as GR

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SFX = os.path.join(ROOT, "game", "audio", "sfx")
CAND = os.path.join(ROOT, "game", "audio", "sfx_cand_1211")
OUT = os.path.join(GR.common_root(), "build", "sfx_overhaul_1211")
SR = 44100
FPS = 30
NAMES = ["hit", "kill", "kill_big", "hurt", "hurt_heavy", "pickup", "levelup", "ui_ok", "ui_move"]
ZH = {"hit": "命中", "kill": "击杀", "kill_big": "大体型击杀", "hurt": "受击", "hurt_heavy": "重受击", "pickup": "拾取", "levelup": "升级",
      "ui_ok": "界面确认", "ui_move": "界面移动"}
SQUAD = "--op=skadi --squad=exusiai,eyjafjalla,suzuran"
BUS = {"Music": 20 * np.log10(0.8), "SFX": 20 * np.log10(0.9), "Voice": 20 * np.log10(0.8)}

import imageio_ffmpeg
FF = imageio_ffmpeg.get_ffmpeg_exe()
_dec = {}


def decode(path):
    if path not in _dec:
        if not path or not os.path.exists(path):
            _dec[path] = None
        else:
            r = subprocess.run([FF, "-loglevel", "error", "-i", path, "-f", "f32le", "-ac", "1", "-ar", str(SR), "-"], capture_output=True)
            _dec[path] = np.frombuffer(r.stdout, dtype=np.float32).astype(np.float64) if r.returncode == 0 else None
    return _dec[path]


def sfx_path(name, sub):
    """sub：{音名: 文件路径} 替换表（候选 / 现版备份）"""
    if name in sub:
        return sub[name]
    return os.path.join(SFX, name + ".wav")


def place(buf, x, at, pitch, gain):
    if x is None or len(x) < 2 or at >= len(buf):
        return
    y = np.interp(np.arange(0, len(x) - 1, float(pitch)), np.arange(len(x)), x) * gain
    if at < 0:
        y = y[-at:]
        at = 0
    j = min(len(buf), at + len(y))
    buf[at:j] += y[: j - at]


def mix(tr, mus, f_from, n_frames, sub=None, music=True):
    """trace（[帧, 名, dB, 音高]）+ MUSTRACE → 单声道；f_from 起 n_frames 帧"""
    sub = sub or {}
    n = int((n_frames / FPS) * SR)
    fx = np.zeros(n)
    for fr, name, vol, pitch in tr:
        if name.startswith("vduck:"):
            continue
        if name.startswith("voice:"):
            x, bus = decode(os.path.join(ROOT, "game", "audio", "voice", name[6:] + ".ogg")), "Voice"
        else:
            x, bus = decode(sfx_path(name, sub)), "SFX"
        place(fx, x, int((fr - f_from) / FPS * SR), pitch, 10 ** ((float(vol) + BUS[bus]) / 20.0))
    mu = np.zeros(n)
    if music:
        step = SR // FPS
        pos = {}
        mg = 10 ** (BUS["Music"] / 20.0)
        for fr, hz, ents in mus.get("frames", []):
            at = int((fr - f_from) / FPS * SR)
            live = set()
            for path, vol, ppos in ents:
                p = os.path.join(ROOT, "game", path[6:].replace("/", os.sep)) if path.startswith("res://") else path
                x = decode(p)
                if x is None or len(x) < step:
                    continue
                live.add(path)
                p0 = pos.get(path, int(float(ppos) * SR) % len(x))
                pos[path] = (p0 + step) % len(x)
                if 0 <= at < n:
                    seg = np.take(x, np.arange(p0, p0 + step) % len(x))
                    j = min(n, at + step)
                    mu[at:j] += seg[: j - at] * 10 ** (float(vol) / 20.0) * mg
            for k in list(pos):
                if k not in live:
                    del pos[k]
    return fx + mu


def limit(y, ceil=0.94):
    """近似 Master 上的 HardLimiter（-0.5 dB）：快攻慢放的峰值压缩，不做整段归一（新旧响度差要听得出）"""
    env = np.abs(y)
    g = np.ones_like(y)
    over = env > ceil
    if over.any():
        tgt = np.where(over, ceil / np.maximum(env, 1e-9), 1.0)
        rel = np.exp(-1.0 / (0.08 * SR))
        cur = 1.0
        tl = tgt.tolist()
        out = g.tolist()
        for i in range(len(tl)):
            t = tl[i]
            cur = t if t < cur else t + (cur - t) * rel
            out[i] = cur
        g = np.array(out)
    return np.clip(y * g, -1, 1)


def write_wav(path, y):
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((np.clip(y, -1, 1) * 32767).astype(np.int16).tobytes())


def load(tag):
    d = os.path.join(OUT, tag)
    return d, json.load(open(os.path.join(d, "trace.json"), encoding="utf-8"))


# ------------------------------------------------------------------ run
def cmd_run(a):
    d = os.path.join(OUT, a.tag)
    fdir = os.path.join(d, "frames")
    shutil.rmtree(fdir, ignore_errors=True)
    os.makedirs(fdir, exist_ok=True)
    subprocess.run([sys.executable, os.path.join(ROOT, "tools", "asset_index.py")], cwd=ROOT, check=False)
    GR.ensure_imported(os.path.join(ROOT, "game"))
    args = [GR.find_godot(), "--path", os.path.join(ROOT, "game"), "--audio-driver", "Dummy", "--resolution", "1280x720", "--fixed-fps", str(FPS), "--",
            "--balance", "--nodeath", "--seed=%d" % a.seed, "--bot=expert", "--realtime", "--rtfrom=%g" % max(0.0, a.start - 3.0),
            "--recframes=%g,%d" % (a.start, int(a.secs * FPS)), "--shotdir=" + fdir, "--sfxtrace", "--sfxstat", "--sfxlog", "--recchoice"] + (a.squad or SQUAD).split() + ["--bal=" + b for b in a.bal]
    out, err, to = GR.run_godot(args, 3600)
    errs = GR.script_errors(out, err)
    tr = mus = None
    req = {}
    reqlog = []
    for ln in out.splitlines():
        if ln.startswith("SFXTRACE "):
            tr = json.loads(ln[9:])
        elif ln.startswith("MUSTRACE "):
            mus = json.loads(ln[9:])
        elif ln.startswith("SFXREQ "):
            req = json.loads(ln[7:])
        elif ln.startswith("SFXLOG "):
            p = ln.split()
            if len(p) >= 6 and float(p[1]) >= a.start - 0.5:
                reqlog.append(ln)
    n = len(glob.glob(os.path.join(fdir, "rec_*.png")))
    if errs or to or tr is None or n == 0:
        print("失败：", "超时" if to else ("；".join(errs[:3]) or "没有帧 / 没有 SFXTRACE"))
        return 1
    json.dump({"frame0": tr["frame0"], "trace": tr["trace"], "mus": mus or {}, "req": req, "n": n, "start": a.start, "bal": a.bal},
              open(os.path.join(d, "trace.json"), "w", encoding="utf-8"))
    open(os.path.join(d, "reqlog.txt"), "w", encoding="utf-8").write("\n".join(reqlog) + "\n")
    if not a.novideo:
        subprocess.run([FF, "-y", "-loglevel", "error", "-framerate", str(FPS), "-i", os.path.join(fdir, "rec_%05d.png"),
                        "-c:v", "libx264", "-crf", "14", "-pix_fmt", "yuv420p", os.path.join(d, "video.mp4")], check=True)
    shutil.rmtree(fdir, ignore_errors=True)
    print(a.tag, "帧", n, "实播事件", len(tr["trace"]), "请求行", len(reqlog))
    return 0


# ------------------------------------------------------------------ diag
def dur(name):
    x = decode(sfx_path(name, {}))
    return 0.0 if x is None else len(x) / SR


def cmd_diag(a):
    d, T = load(a.tag)
    f0, n = T["frame0"], T["n"]
    secs = n / FPS
    t0 = T["start"]
    req = {}
    for ln in open(os.path.join(d, "reqlog.txt"), encoding="utf-8"):
        p = ln.split()
        if len(p) < 6:
            continue
        t = float(p[1]) - t0
        if 0 <= t < secs:
            req.setdefault(p[2], []).append(t)
    play = {}
    frames = {}
    for fr, name, vol, pitch in T["trace"]:
        t = (fr - f0) / FPS
        play.setdefault(name, []).append((t, float(vol), float(pitch)))
        frames.setdefault((fr, name), 0)
        frames[(fr, name)] += 1
    rows = []
    allnames = sorted(set(req) | set(play), key=lambda k: -len(req.get(k, [])))
    print("| 音名 | 请求 / 秒（均 / 峰） | 实播 / 秒（均 / 峰） | 同名同时在响（峰 / 均） | 同帧开播峰 | 音高范围 | 音量范围 dB |")
    print("|---|---|---|---|---|---|---|")
    tot_req = tot_play = 0
    for k in allnames:
        rq = np.array(req.get(k, []))
        pl = play.get(k, [])
        pt = np.array([e[0] for e in pl])
        tot_req += len(rq)
        tot_play += len(pl)
        if len(rq) + len(pl) < 3 and k not in NAMES:
            continue
        rps = np.histogram(rq, bins=int(secs), range=(0, int(secs)))[0] if len(rq) else np.zeros(1)
        pps = np.histogram(pt, bins=int(secs), range=(0, int(secs)))[0] if len(pt) else np.zeros(1)
        L = dur(k) if not k.startswith("voice:") else 0.0
        conc = []
        if len(pl) and L > 0:
            ends = [(e[0], e[0] + L / e[2]) for e in pl]
            grid = np.arange(0, secs, 0.005)
            c = np.zeros(len(grid))
            for s, e in ends:
                c[int(s / 0.005):int(min(e, secs) / 0.005)] += 1
            conc = c
        fmax = max([v for (fr, nm), v in frames.items() if nm == k] or [0])
        pr = "%.2f–%.2f" % (min(e[2] for e in pl), max(e[2] for e in pl)) if pl else "-"
        vr = "%.0f – %.0f" % (min(e[1] for e in pl), max(e[1] for e in pl)) if pl else "-"
        cs = "%d / %.1f" % (int(conc.max()), float(conc[conc > 0].mean())) if len(conc) and conc.max() > 0 else "-"
        print("| %s | %.1f / %d | %.1f / %d | %s | %d | %s | %s |" % (k, len(rq) / secs, rps.max(), len(pl) / secs, pps.max(), cs, fmax, pr, vr))
    # 全部音效同时在响数
    grid = np.zeros(int(secs / 0.005) + 1)
    for fr, name, vol, pitch in T["trace"]:
        if name.startswith(("voice:", "vduck:")):
            continue
        L = dur(name)
        s = (fr - f0) / FPS
        grid[int(s / 0.005):int(min(s + L / float(pitch), secs) / 0.005)] += 1
    print("\n合计：请求 %.1f / 秒，实播 %.1f / 秒；全部音效同时在响 峰 %d、中位 %.0f、95%% 分位 %.0f" % (
        tot_req / secs, tot_play / secs, int(grid.max()), float(np.median(grid)), float(np.percentile(grid, 95))))
    # 音效层与配乐层的响度（RMS dBFS，按缺省总线）
    fx = mix(T["trace"], {}, f0, n, music=False)
    mu = mix([], T["mus"], f0, n, music=True)
    def db(y):
        return 20 * np.log10(np.sqrt((y ** 2).mean()) + 1e-9)
    print("响度：音效层 %.1f dBFS RMS，配乐层 %.1f dBFS RMS，峰 音效 %.1f dBFS" % (db(fx), db(mu), 20 * np.log10(np.abs(fx).max() + 1e-9)))
    # 九个音占音效层能量的比例
    share = {}
    for k in NAMES + ["other"]:
        sel = [e for e in T["trace"] if (e[1] == k) or (k == "other" and e[1] not in NAMES)]
        share[k] = (mix(sel, {}, f0, n, music=False) ** 2).sum()
    tot = sum(share.values()) or 1.0
    print("音效层能量占比：" + "，".join("%s %.0f%%" % (k, 100 * v / tot) for k, v in sorted(share.items(), key=lambda kv: -kv[1]) if v / tot > 0.005))
    return 0


# ------------------------------------------------------------------ 视频拼装
def label_args(text, sub=""):
    font = "C\\:/Windows/Fonts/msyh.ttc"
    text = text.replace(":", "\\:")
    sub = sub.replace(":", "\\:")
    s = "drawbox=x=0:y=0:w=iw:h=56:color=0x0a1018@0.82:t=fill,drawtext=fontfile='%s':text='%s':x=16:y=10:fontsize=30:fontcolor=white" % (font, text)
    if sub:
        s += ",drawtext=fontfile='%s':text='%s':x=w-tw-16:y=16:fontsize=22:fontcolor=0xb8c4d0" % (font, sub)
    return s


def segment(path_mp4, video, t_from, secs, audio, text, sub="", still=False):
    """video 从 t_from 起 secs 秒（still=True 时冻结在 t_from 那一帧）+ audio（numpy）→ path_mp4"""
    wav = path_mp4[:-4] + ".wav"
    write_wav(wav, audio)
    if still:
        vin = ["-ss", "%.3f" % t_from, "-i", video]
        vf = "trim=end_frame=1,loop=loop=%d:size=1:start=0,setpts=N/%d/TB," % (int(secs * FPS) + 2, FPS) + label_args(text, sub)
    else:
        vin = ["-ss", "%.3f" % t_from, "-t", "%.3f" % secs, "-i", video]
        vf = label_args(text, sub)
    subprocess.run([FF, "-y", "-loglevel", "error"] + vin + ["-i", wav, "-vf", vf, "-r", str(FPS), "-t", "%.3f" % secs,
                    "-c:v", "libx264", "-crf", "20", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "192k", "-ar", str(SR), "-ac", "1", path_mp4], check=True)
    os.remove(wav)


def concat(parts, final):
    lst = final + ".txt"
    open(lst, "w", encoding="utf-8").write("".join("file '%s'\n" % p.replace("\\", "/") for p in parts))
    subprocess.run([FF, "-y", "-loglevel", "error", "-f", "concat", "-safe", "0", "-i", lst, "-c", "copy", final], check=True)
    os.remove(lst)


# 每个音的单发示范：[(音量 dB, 音高)] 取游戏里最常见的调用（render/vfx.gd、run/combat.gd、run/pickups.gd …）
SHOTS = {"hit": [(-12.0, 1.05), (-8.0, 0.85), (0.0, 1.0)], "kill": [(-8.0, 1.1), (-8.0, 0.95), (-6.0, 0.8)],
         "kill_big": [(-8.0, 1.0)] * 3, "hurt": [(3.0, 1.0), (4.5, 0.9), (6.0, 0.8)], "hurt_heavy": [(-8.0, 1.0)] * 3,
         "pickup": [(-14.0, 1.0), (-14.0, 1.2), (-14.0, 1.4)], "levelup": [(-6.0, 1.3), (0.0, 0.7), (-4.0, 0.7)],
         "ui_ok": [(0.0, 1.0)] * 3, "ui_move": [(0.0, 1.0)] * 3}


def shots_audio(name, sub, secs=2.4):
    y = np.zeros(int(secs * SR))
    for i, (v, p) in enumerate(SHOTS[name]):
        place(y, decode(sfx_path(name, sub)), int((0.15 + i * 0.75) * SR), p, 10 ** ((v + BUS["SFX"]) / 20.0))
    return y


def busiest(T, name, win=3.0, other=None):
    """录像里这个音最密的 3 秒窗口起点（秒）"""
    f0 = T["frame0"]
    ts = np.array([(e[0] - f0) / FPS for e in T["trace"] if e[1] == name])
    secs = T["n"] / FPS
    if len(ts) == 0:
        return None
    best, bt = -1, 0.0
    for s in np.arange(0.0, max(0.1, secs - win), 0.25):
        c = ((ts >= s) & (ts < s + win)).sum()
        if c > best:
            best, bt = c, s
    return bt


def cand_sub(name, key):
    if key == "cur":
        p = os.path.join(CAND, name + "_cur.wav")
    else:
        p = os.path.join(CAND, "%s_%s.wav" % (name, key.lower()))
    return {name: p} if os.path.exists(p) else None


def cmd_cands(a):
    d, T = load("new")
    video = os.path.join(d, "video.mp4")
    meta = json.load(open(os.path.join(CAND, "candidates.json"), encoding="utf-8"))
    tmp = os.path.join(OUT, "tmp_cands")
    os.makedirs(tmp, exist_ok=True)
    allparts = []
    only = [k for k in a.only.split(",") if k]
    for name in NAMES:
        if only and name not in only:
            continue
        bt = busiest(T, name)
        live = bt is not None and name not in ("ui_ok", "ui_move")
        parts = []
        for key, lab in [("cur", "现版"), ("A", "A"), ("B", "B"), ("C", "C")]:
            sub = cand_sub(name, key)
            if sub is None:
                print(name, key, "缺文件")
                continue
            desc = "现版：程序合成" if key == "cur" else meta[name][key]["zh"]
            t = "%s %s · %s" % (lab, name, ZH[name])
            p1 = os.path.join(tmp, "%s_%s_1.mp4" % (name, key))
            segment(p1, video, bt or 0.0, 2.4, shots_audio(name, sub), t, "单发 ×3 · " + desc, still=True)
            parts.append(p1)
            if live:
                f_from = T["frame0"] + int(bt * FPS)
                au = limit(mix(T["trace"], T["mus"], f_from, 3 * FPS, sub))
                p2 = os.path.join(tmp, "%s_%s_2.mp4" % (name, key))
                segment(p2, video, bt, 3.0, au, t, "实机混战 3 秒 · " + desc)
                parts.append(p2)
            elif name in ("ui_ok", "ui_move"):
                # 界面音：选卡界面连按（移动 ×4 + 确认），配乐照常
                y = np.zeros(3 * SR)
                seq = [("ui_move", 0.3), ("ui_move", 0.62), ("ui_move", 0.94), ("ui_move", 1.26), ("ui_ok", 1.8)]
                for nm, at in seq:
                    place(y, decode(sfx_path(nm, sub)), int(at * SR), 1.0, 10 ** ((0.0 + BUS["SFX"]) / 20.0))
                f_from = T["frame0"]
                y = limit(y + mix([], T["mus"], f_from, 3 * FPS, {}))
                p2 = os.path.join(tmp, "%s_%s_2.mp4" % (name, key))
                segment(p2, video, 0.0, 3.0, y, t, "连按（移动 ×4 + 确认）· " + desc, still=True)
                parts.append(p2)
        final = os.path.join(OUT, "cand_%s.mp4" % name)
        concat(parts, final)
        allparts += parts
        print(final)
    if not only:
        concat(allparts, os.path.join(OUT, "高频音效候选对照_1211.mp4"))
        print(os.path.join(OUT, "高频音效候选对照_1211.mp4"))
    return 0


def cmd_compare(a):
    tmp = os.path.join(OUT, "tmp_cmp")
    os.makedirs(tmp, exist_ok=True)
    parts = []
    curback = {n: os.path.join(CAND, n + "_cur.wav") for n in NAMES if os.path.exists(os.path.join(CAND, n + "_cur.wav"))}
    for tag, lab, sub in [("cur", "现版（旧音效 + 旧节流）", curback), ("new", "新版缺省（推荐音效 + 叠响控制）", {})]:
        d, T = load(tag)
        f_from = T["frame0"] + int(a.at * FPS)
        au = limit(mix(T["trace"], T["mus"], f_from, int(a.secs * FPS), sub))
        p = os.path.join(tmp, tag + ".mp4")
        segment(p, os.path.join(d, "video.mp4"), a.at, a.secs, au, lab, "8:%02d 起 %d 秒 · 同种子" % (int(a.at), int(a.secs)))
        parts.append(p)
    final = os.path.join(OUT, "现版对新版_1211.mp4")
    concat(parts, final)
    print(final)
    return 0


def main():
    ap = argparse.ArgumentParser()
    sp = ap.add_subparsers(dest="cmd", required=True)
    r = sp.add_parser("run")
    r.add_argument("--tag", required=True)
    r.add_argument("--start", type=float, default=480.0)
    r.add_argument("--secs", type=float, default=30.0)
    r.add_argument("--seed", type=int, default=7)
    r.add_argument("--bal", nargs="*", default=[])
    r.add_argument("--squad", default="")
    r.add_argument("--novideo", action="store_true")
    g = sp.add_parser("diag")
    g.add_argument("--tag", default="cur")
    c = sp.add_parser("cands")
    c.add_argument("--only", default="")
    m = sp.add_parser("compare")
    m.add_argument("--at", type=float, default=5.0)
    m.add_argument("--secs", type=float, default=20.0)
    a = ap.parse_args()
    return {"run": cmd_run, "diag": cmd_diag, "cands": cmd_cands, "compare": cmd_compare}[a.cmd](a)


if __name__ == "__main__":
    sys.exit(main())
