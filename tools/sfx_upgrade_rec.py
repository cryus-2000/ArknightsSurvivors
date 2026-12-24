# -*- coding: utf-8 -*-
"""合成音效升级（docs/455）：录实战 / Boss 招式的画面与音效事件，统计谁最常听到又最像合成。
混音口径全部沿用 tools/sfx_overhaul_rec.py（测试局照旧 Dummy 静音，sfx.gd --sfxtrace 记事件，离线混音）。产物在本工作树 build/sfx_upgrade_1225/（不进 git）。

  battle --tag X --squad "--op=… --squad=…" [--theme sami] [--start 480 --secs 30] [--stat]   实战一段；--stat 只要统计：小窗口、只存一张图、不出视频
  boss   --tag X --boss vine --plan 自然之怒,盘根 [--extra …]                              萨米 Boss 演示（tests/sami_fx_demo --ai）逐招录
  rank   --tags a,b,c                                                                      合并统计 → markdown + rank.json
"""
import argparse, glob, json, os, re, shutil, subprocess, sys
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import godot_runner as GR
import sfx_overhaul_rec as R
import sfx_feat as F

R.OUT = OUT = os.path.join(R.ROOT, "build", "sfx_upgrade_1225")
FPS, SR = R.FPS, R.SR


def base_args(res):
    return [GR.find_godot(), "--path", os.path.join(R.ROOT, "game")], ["--audio-driver", "Dummy", "--resolution", res, "--fixed-fps", str(FPS), "--"]


def grab(out, d, start, tag, n, extra=None):
    tr = mus = None
    req = {}
    moves = []
    for ln in out.splitlines():
        if ln.startswith("SFXTRACE "):
            tr = json.loads(ln[9:])
        elif ln.startswith("MUSTRACE "):
            mus = json.loads(ln[9:])
        elif ln.startswith("SFXREQ "):
            req = json.loads(ln[7:])
        elif ln.startswith("SAMI_FX_DEMO_MOVE"):
            m = re.search(r"t=[\d.]+ (\S+) busy=([\d.-]+) pf=(\d+)", ln)
            if m:
                moves.append([int(m.group(3)), m.group(1), float(m.group(2))])
    if tr is None:
        return None
    T = {"frame0": tr["frame0"], "trace": tr["trace"], "mus": mus or {}, "req": req, "n": n, "start": start, "moves": moves}
    T.update(extra or {})
    json.dump(T, open(os.path.join(d, "trace.json"), "w", encoding="utf-8"), ensure_ascii=False)
    return T


def encode(fdir, pat, d):
    subprocess.run([R.FF, "-y", "-loglevel", "error", "-framerate", str(FPS), "-i", os.path.join(fdir, pat), "-c:v", "libx264", "-preset", "veryfast", "-crf", "15",
                    "-pix_fmt", "yuv420p", os.path.join(d, "video.mp4")], check=True)


def prep(tag):
    subprocess.run([sys.executable, os.path.join(R.ROOT, "tools", "asset_index.py")], cwd=R.ROOT, check=True)   # 新工作树没有 index.json：贴图全空，演示脚本报错后空转
    d = os.path.join(OUT, tag)
    fdir = os.path.join(d, "frames")
    shutil.rmtree(fdir, ignore_errors=True)
    os.makedirs(fdir)
    return d, fdir


def fail(out, err, to):
    print("失败：", "超时" if to else "；".join(GR.script_errors(out, err)[:3]) or out[-800:])
    return 1


def cmd_battle(a):
    d, fdir = prep(a.tag)
    head, tail = base_args("640x360" if a.stat else "1280x720")
    n = int(a.secs * FPS)
    args = head + tail + ["--balance", "--nodeath", "--seed=%d" % a.seed, "--bot=expert", "--realtime", "--rtfrom=%g" % max(0.0, a.start - 3.0),
                          "--recframes=%g,%d" % (a.start, n), "--shotdir=" + fdir, "--sfxtrace", "--sfxstat", "--recchoice"] + a.squad.split()
    args += ["--theme=" + a.theme] if a.theme else []
    args += ["--recstride=1000000"] if a.stat else []
    out, err, to = GR.run_godot(args + ["--bal=" + b for b in a.bal], 1800)
    T = None if to or GR.script_errors(out, err) else grab(out, d, a.start, a.tag, n, {"theme": a.theme or "deep_sea", "squad": a.squad})
    if T is None:
        return fail(out, err, to)
    if not a.stat:
        encode(fdir, "rec_%05d.png", d)
    shutil.rmtree(fdir, ignore_errors=True)
    print(a.tag, "实播", len(T["trace"]))
    return 0


def cmd_boss(a):
    d, fdir = prep(a.tag)
    head, tail = base_args("1280x720")
    args = head + ["res://tests/sami_fx_demo.tscn"] + tail + ["--ai", "--theme=sami", "--boss=" + a.boss, "--rec=" + fdir, "--sfxtrace", "--recframes=99999,0", "--lead=%g" % a.lead, "--tail=2"]
    args += ["--plan=" + a.plan] if a.plan else []
    out, err, to = GR.run_godot(args + a.extra.split(), 1800)
    n = len(glob.glob(os.path.join(fdir, "f*.png")))
    T = None if to or GR.script_errors(out, err) or not n else grab(out, d, 0.0, a.tag, n, {"theme": "sami", "boss": a.boss})
    if T is None:
        return fail(out, err, to)
    encode(fdir, "f%05d.png", d)
    shutil.rmtree(fdir, ignore_errors=True)
    print(a.tag, "帧", n, "实播", len(T["trace"]), "招", [m[1] for m in T["moves"]])
    return 0


def klevel(x):
    """K 计权后 50 毫秒窗口的最大短时响度（dB），口径同 docs/441"""
    from scipy.signal import butter, sosfilt
    y = sosfilt(butter(2, 38, "high", fs=SR, output="sos"), x)
    y = y + sosfilt(butter(1, 1500, "high", fs=SR, output="sos"), y) * (10 ** (4 / 20.0) - 1.0)
    w = int(0.05 * SR)
    p = np.convolve(y * y, np.ones(w) / w, mode="valid") if len(y) > w else np.array([np.mean(y * y)])
    return 10 * np.log10(p.max() + 1e-12)


def cmd_rank(a):
    A = {}
    tags = a.tags.split(",")
    for tag in tags:
        T = R.load(tag)[1]
        k = 30.0 / (T["n"] / FPS)
        for fr, name, vol, pitch in T["trace"]:
            if name.startswith(("voice:", "vduck:", "ultev:")):
                continue
            A.setdefault(name, {}).setdefault(tag, []).append((float(vol), float(pitch), k))
    rows = []
    for name, by in A.items():
        x = R.decode(R.sfx_path(name, {}))
        if x is None:
            continue
        ev = [e for t in by.values() for e in t]
        vol = 10 * np.log10(np.mean([10 ** (e[0] / 10) for e in ev]))
        cnt = {t: sum(e[2] for e in v) for t, v in by.items()}
        lev = klevel(x) + vol + R.BUS["SFX"]
        f = F.feat(x) or {}
        best = max(cnt.values())
        rows.append({"name": name, "per30": {t: round(c, 1) for t, c in cnt.items()}, "max30": round(best, 1), "sum": round(sum(cnt.values()), 1), "runs": len(cnt), "vol": round(vol, 1),
                     "lev": round(lev, 1), "heard": round(10 * np.log10(best + 1e-9) + lev, 1), **f})
    rows.sort(key=lambda r: -r["heard"])
    json.dump(rows, open(os.path.join(OUT, "rank%s.json" % a.suffix), "w", encoding="utf-8"), ensure_ascii=False, indent=0)
    print("| 音 | 局数 | 每 30 秒（最多一局 / 合计） | 播放 dB | 单声响度 | 总响度 | 音调性 | 尾巴铃响 | 起音 ms | 长 s | <200 / <1k / <4k / 以上 |\n|---|---|---|---|---|---|---|---|---|---|---|")
    for r in rows[: a.top]:
        print("| %s | %d | %.0f / %.0f | %.1f | %.1f | %.1f | %.2f | %.1f | %d | %.2f | %s |" % (r["name"], r["runs"], r["max30"], r["sum"], r["vol"], r["lev"], r["heard"], r.get("ton", 0),
              r.get("ring", 0), r.get("att", 0), r.get("dur", 0), " / ".join("%d%%" % round(100 * b) for b in r.get("band", []))))
    return 0


def main():
    ap = argparse.ArgumentParser()
    sp = ap.add_subparsers(dest="cmd", required=True)
    b = sp.add_parser("battle")
    b.add_argument("--tag", required=True)
    b.add_argument("--squad", default=R.SQUAD)
    b.add_argument("--theme", default="")
    b.add_argument("--start", type=float, default=480.0)
    b.add_argument("--secs", type=float, default=30.0)
    b.add_argument("--seed", type=int, default=7)
    b.add_argument("--bal", nargs="*", default=[])
    b.add_argument("--stat", action="store_true")
    s = sp.add_parser("boss")
    s.add_argument("--tag", required=True)
    s.add_argument("--boss", required=True)
    s.add_argument("--plan", default="")
    s.add_argument("--lead", type=float, default=2.0)
    s.add_argument("--extra", default="")
    r = sp.add_parser("rank")
    r.add_argument("--tags", required=True)
    r.add_argument("--top", type=int, default=60)
    r.add_argument("--suffix", default="")
    a = ap.parse_args()
    return {"battle": cmd_battle, "boss": cmd_boss, "rank": cmd_rank}[a.cmd](a)


if __name__ == "__main__":
    sys.exit(main())
