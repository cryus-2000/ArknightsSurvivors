#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""令（docs/370）特效审片录像：图鉴演示（tests/fx_audit_shot.tscn，1280×720，--fixed-fps 30 逐帧 = 原速 30 帧）逐招逐档录，
左上角标「招式 · 档位」，带离线混音（--shot_sfx 记下真正放出的音效，按帧号混进去），拼成一个 mp4。

  python tools/ling_fx_rec.py a          第一组：普攻 E0/E1/E2 + S1 E0/E1/E2 + S2 E1/E2
  python tools/ling_fx_rec.py b          第二组：S3 E2 + 终结技 E2
  python tools/ling_fx_rec.py one --stage 2 --mode 4 --secs 6    单段（调试）
  python tools/ling_fx_rec.py late       令当队长的中后期实战（8:00 起 30 秒，含终结技；普通局 --realtime + --recframes）
  python tools/ling_fx_rec.py link       连携「对影」：德克萨斯当队长、令在队（8:00 起 20 秒）
输出 build/ling_fx/<组>.mp4（中间帧用完即删）。本机同时至多 2 个 Godot（--jobs 缺省 2），窗口在屏幕外、静音。
"""
import argparse, glob, json, os, shutil, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import godot_runner as GR
from melee_impact_rec import mix_audio, write_wav, FF

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GAME = os.path.join(ROOT, "game")
OUT = os.path.join(ROOT, "build", "ling_fx")
TIER = ["精零", "精一", "精二"]
MODE = {3: "清平调 · 普攻「墨击」", 0: "S1「重进酒」（清平调）", 1: "S2「笑鸣瑟」→ 换逍遥调 · 普攻「墨弹」", 2: "S3「宁作吾」→ 换弦惊调 · 普攻「剑痕」", 4: "终结技「诗短梦长」"}
GROUPS = {
    "a": [(3, 0, 5), (3, 1, 5), (3, 2, 6), (0, 0, 6), (0, 1, 6), (0, 2, 6), (1, 1, 6), (1, 2, 6)],
    "b": [(2, 2, 10), (4, 2, 6)],
    "all": [(3, 0, 4), (3, 1, 4), (3, 2, 4), (0, 2, 5), (1, 1, 6), (1, 2, 7), (2, 2, 9), (4, 2, 6)],
}


def font(sz):
    from PIL import ImageFont
    for f in ["C:/Windows/Fonts/msyh.ttc", "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc"]:
        if os.path.exists(f):
            return ImageFont.truetype(f, sz)
    return ImageFont.load_default()


def label(fdir, text):
    from PIL import Image, ImageDraw
    fn = font(26)
    for p in sorted(glob.glob(os.path.join(fdir, "*.png"))):
        im = Image.open(p).convert("RGB")
        d = ImageDraw.Draw(im)
        d.rectangle((10, 10, 24 + int(d.textlength(text, font=fn)), 52), fill=(0, 0, 0))
        d.text((17, 14), text, font=fn, fill=(255, 255, 255))
        im.save(p)


def enc(fdir, pat, wav, mp4):
    args = [FF, "-y", "-loglevel", "error", "-framerate", "30", "-i", os.path.join(fdir, pat)]
    if wav and os.path.exists(wav):
        args += ["-i", wav, "-c:a", "aac", "-b:a", "128k", "-shortest"]
    else:
        args += ["-f", "lavfi", "-i", "anullsrc=r=44100:cl=mono", "-c:a", "aac", "-shortest"]
    args += ["-c:v", "libx264", "-crf", "23", "-pix_fmt", "yuv420p", mp4]
    subprocess.run(args, check=True)


def gallery_clip(mode, stage, secs, tag, extra=()):
    fdir = os.path.join(OUT, "fr_" + tag)
    shutil.rmtree(fdir, ignore_errors=True)
    os.makedirs(fdir)
    n = int(secs * 30)
    args = [GR.find_godot(), "--audio-driver", "Dummy", "--fixed-fps", "30", "--path", GAME, "res://tests/fx_audit_shot.tscn", "--",
            "--shot_op=ling", "--shot_stage=%d" % stage, "--shot_mode=%d" % mode, "--shot_dir=" + fdir.replace("\\", "/"),
            "--shot_start=0.6", "--shot_every=1", "--shot_n=%d" % n, "--shot_w=1280", "--shot_h=720", "--shot_sfx",
            "--bal=fx/px_plane=1", "--seed=11"] + list(extra)
    out, err, to = GR.run_godot(args, 1800)
    open(os.path.join(OUT, tag + ".log"), "w", encoding="utf-8").write((out or "") + "\n" + (err or ""))
    errs = GR.script_errors(out or "", err or "")
    tr = None
    for ln in (out or "").splitlines():
        if ln.startswith("SFXTRACE "):
            tr = json.loads(ln[9:])
    nfr = len(glob.glob(os.path.join(fdir, "f_*.png")))
    wav = None
    if tr is not None and nfr > 0:
        y, _ = mix_audio(tr, {}, nfr)
        wav = os.path.join(fdir, "mix.wav")
        write_wav(wav, y)
    label(fdir, "令 · %s · %s" % (MODE[mode], TIER[stage]))
    mp4 = os.path.join(OUT, tag + ".mp4")
    enc(fdir, "f_%04d.png", wav, mp4)
    shutil.rmtree(fdir, ignore_errors=True)
    print(tag, "帧", nfr, "音效", len(tr["trace"]) if tr else 0, "脚本错误", errs[:3], "超时" if to else "", flush=True)
    return mp4, errs


def run_clip(t0, secs, tag, ops_args, title, rtfrom=None):
    fdir = os.path.join(OUT, "fr_" + tag)
    shutil.rmtree(fdir, ignore_errors=True)
    os.makedirs(fdir)
    args = [GR.find_godot(), "--path", GAME, "--audio-driver", "Dummy", "--resolution", "1280x720", "--fixed-fps", "30", "--",
            "--balance", "--realtime", "--rtfrom=%g" % (max(0.0, t0 - 3) if rtfrom is None else rtfrom), "--nodeath", "--seed=11", "--bal=fx/px_plane=1",
            "--recframes=%g,%d" % (t0, int(secs * 30)), "--shotdir=" + fdir.replace(os.sep, "/"), "--maxt=%d" % (t0 + secs + 4), "--sfxtrace"] + ops_args
    out, err, to = GR.run_godot(args, 3600)
    open(os.path.join(OUT, tag + ".log"), "w", encoding="utf-8").write((out or "") + "\n" + (err or ""))
    errs = GR.script_errors(out or "", err or "")
    tr = mus = None
    for ln in (out or "").splitlines():
        if ln.startswith("SFXTRACE "):
            tr = json.loads(ln[9:])
        elif ln.startswith("MUSTRACE "):
            mus = json.loads(ln[9:])
    nfr = len(glob.glob(os.path.join(fdir, "rec_*.png")))
    wav = None
    if tr is not None and nfr > 0:
        y, _ = mix_audio(tr, mus or {}, nfr)
        wav = os.path.join(fdir, "mix.wav")
        write_wav(wav, y)
    label(fdir, title)
    mp4 = os.path.join(OUT, tag + ".mp4")
    enc(fdir, "rec_%05d.png", wav, mp4)
    shutil.rmtree(fdir, ignore_errors=True)
    print(tag, "帧", nfr, "脚本错误", errs[:3], "超时" if to else "", flush=True)
    return mp4, errs


def concat(parts, mp4, keep=False):
    lst = os.path.join(OUT, "_concat.txt")
    with open(lst, "w", encoding="utf-8") as f:
        for p in parts:
            f.write("file '%s'\n" % p.replace("\\", "/"))
    subprocess.run([FF, "-y", "-loglevel", "error", "-f", "concat", "-safe", "0", "-i", lst, "-c:v", "libx264", "-crf", "24", "-pix_fmt", "yuv420p",
                    "-c:a", "aac", "-b:a", "128k", mp4], check=True)
    os.remove(lst)
    for p in parts:
        if not keep:
            os.remove(p)
    print("→", mp4, "%.1f MB" % (os.path.getsize(mp4) / 1048576.0))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["a", "b", "all", "one", "late", "link"])
    ap.add_argument("--stage", type=int, default=2)
    ap.add_argument("--mode", type=int, default=3)
    ap.add_argument("--secs", type=float, default=6.0)
    ap.add_argument("--jobs", type=int, default=2)
    ap.add_argument("--extra", default="")
    a = ap.parse_args()
    os.makedirs(OUT, exist_ok=True)
    ex = a.extra.split() if a.extra else []
    if a.cmd in GROUPS:
        clips = GROUPS[a.cmd]
        with ThreadPoolExecutor(a.jobs) as pool:
            res = list(pool.map(lambda c: gallery_clip(c[0], c[1], c[2], "%s_%d_m%d_e%d" % (a.cmd, i_of(clips, c), c[0], c[1]), ex), clips))
        parts = [r[0] for r in res]
        if a.cmd == "all":   # 普攻近景：从精二普攻那段裁出弹道区域放大 3 倍（同一次录像，不另录），插在普攻三段之后
            src = parts[5]   # 逍遥调墨弹（S2 精二段）
            near = os.path.join(OUT, "all_near.mp4")
            subprocess.run([FF, "-y", "-loglevel", "error", "-i", src, "-vf",
                            "crop=426:240:440:230,scale=1278:720:flags=neighbor,pad=1280:720:1:0,drawbox=x=10:y=60:w=420:h=44:color=black:t=fill,"
                            "drawtext=fontfile='C\:/Windows/Fonts/msyh.ttc':text='逍遥调「墨弹」近景（精二，放大 3 倍）':x=17:y=66:fontsize=26:fontcolor=white",
                            "-c:v", "libx264", "-crf", "23", "-pix_fmt", "yuv420p", "-c:a", "copy", near], check=True)
            parts.insert(6, near)   # 连携「对影」：德克萨斯当队长、令在队，同种子 20.8 秒连携亮起（11-18 实测），录 19.6–24.6 秒
            parts.append(run_clip(215.0, 8, "all_link", ["--op=texas", "--squad=ling", "--bot=expert", "--maxprog", "--elite2", "--sptest", "--bal=link/v2_gap=5", "--bal=fx/recipe_log=1"],
                                  "令 · 连携「对影」· 德克萨斯队长放技能 → 令从墨里放出当前调的小龙", rtfrom=212)[0])
        concat(parts, os.path.join(OUT, "ling_%s.mp4" % a.cmd), keep=a.cmd == "all")
    elif a.cmd == "one":
        gallery_clip(a.mode, a.stage, a.secs, "one_m%d_e%d" % (a.mode, a.stage), ex)
    elif a.cmd == "late":
        run_clip(480, 30, "ling_late", ["--op=ling", "--bot=expert", "--maxprog", "--elite2"] + ex, "令当队长 · 8:00 实战（含终结技）")
    elif a.cmd == "link":
        run_clip(480, 20, "ling_link", ["--op=texas", "--squad=ling", "--bot=expert", "--maxprog", "--elite2", "--sptest", "--bal=fx/recipe_log=1", "--bal=link/v2_gap=5"] + ex, "连携「对影」· 德克萨斯队长 + 令")


def i_of(lst, c):
    return lst.index(c)


if __name__ == "__main__":
    main()
