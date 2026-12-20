#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""提丰（docs/404）特效审片录像：图鉴演示（tests/fx_audit_shot.tscn，1280×720，--fixed-fps 30 逐帧 = 原速 30 帧、原色）逐招逐档录，
左上角标「招式 · 档位」，静音（不带音轨），拼成一个 mp4。照 ling_fx_rec.py（docs/370）改：不混音。

  python tools/typhon_fx_rec.py all          全部：普攻 E0/E1/E2 → S1 E0/E1/E2 → S2 E1/E2 → S3 E2 → 终结技 E2 → 连携实战段
  python tools/typhon_fx_rec.py one --stage 2 --mode 3 --secs 4     单段（调试，留 png 帧在 build/typhon_fx/fr_one_*）
  python tools/typhon_fx_rec.py link        连携「狩猎灾异」：能天使当队长、提丰在队
输出 build/typhon_fx/<名>.mp4。本机同时至多 2 个 Godot（--jobs 缺省 2），窗口在屏幕外、静音（--audio-driver Dummy）。
"""
import argparse, glob, os, shutil, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import godot_runner as GR
import imageio_ffmpeg

FF = imageio_ffmpeg.get_ffmpeg_exe()
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GAME = os.path.join(ROOT, "game")
OUT = os.path.join(ROOT, "build", "typhon_fx")
TIER = ["精零", "精一", "精二"]
MODE = {3: "普攻「猎矢」", 0: "S1「迅捷打击·γ型」", 1: "S2「冰原秩序」", 2: "S3「“永恒狩猎”」", 4: "终结技「冰原的影子」"}
GROUPS = {
    "all": [(3, 0, 4), (3, 1, 5), (3, 2, 6), (0, 0, 5), (0, 1, 5), (0, 2, 5), (1, 1, 6), (1, 2, 6), (2, 2, 8), (4, 2, 5)],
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


def enc(fdir, pat, mp4):
    subprocess.run([FF, "-y", "-loglevel", "error", "-framerate", "30", "-i", os.path.join(fdir, pat), "-an",
                    "-c:v", "libx264", "-crf", "20", "-pix_fmt", "yuv420p", mp4], check=True)


def gallery_clip(mode, stage, secs, tag, extra=(), keep=False):
    fdir = os.path.join(OUT, "fr_" + tag)
    shutil.rmtree(fdir, ignore_errors=True)
    os.makedirs(fdir)
    n = int(secs * 30)
    args = [GR.find_godot(), "--audio-driver", "Dummy", "--fixed-fps", "30", "--path", GAME, "res://tests/fx_audit_shot.tscn", "--",
            "--shot_op=typhon", "--shot_stage=%d" % stage, "--shot_mode=%d" % mode, "--shot_dir=" + fdir.replace("\\", "/"),
            "--shot_start=0.6", "--shot_every=1", "--shot_n=%d" % n, "--shot_w=1280", "--shot_h=720",
            "--bal=fx/px_plane=1", "--seed=11"] + list(extra)
    out, err, to = GR.run_godot(args, 1800)
    open(os.path.join(OUT, tag + ".log"), "w", encoding="utf-8").write((out or "") + "\n" + (err or ""))
    errs = GR.script_errors(out or "", err or "")
    nfr = len(glob.glob(os.path.join(fdir, "f_*.png")))
    mp4 = os.path.join(OUT, tag + ".mp4")
    if nfr:
        if not keep:
            label(fdir, "提丰 · %s · %s" % (MODE[mode], TIER[stage]))
        enc(fdir, "f_%04d.png", mp4)
    if not keep:
        shutil.rmtree(fdir, ignore_errors=True)
    print(tag, "帧", nfr, "脚本错误", errs[:3], "超时" if to else "", flush=True)
    return mp4, errs


def run_clip(t0, secs, tag, ops_args, title, rtfrom=None):
    fdir = os.path.join(OUT, "fr_" + tag)
    shutil.rmtree(fdir, ignore_errors=True)
    os.makedirs(fdir)
    args = [GR.find_godot(), "--path", GAME, "--audio-driver", "Dummy", "--resolution", "1280x720", "--fixed-fps", "30", "--",
            "--balance", "--realtime", "--rtfrom=%g" % (max(0.0, t0 - 3) if rtfrom is None else rtfrom), "--nodeath", "--seed=11", "--bal=fx/px_plane=1",
            "--recframes=%g,%d" % (t0, int(secs * 30)), "--shotdir=" + fdir.replace(os.sep, "/"), "--maxt=%d" % (t0 + secs + 4)] + ops_args
    out, err, to = GR.run_godot(args, 3600)
    open(os.path.join(OUT, tag + ".log"), "w", encoding="utf-8").write((out or "") + "\n" + (err or ""))
    errs = GR.script_errors(out or "", err or "")
    nfr = len(glob.glob(os.path.join(fdir, "rec_*.png")))
    mp4 = os.path.join(OUT, tag + ".mp4")
    if nfr:
        label(fdir, title)
        enc(fdir, "rec_%05d.png", mp4)
    shutil.rmtree(fdir, ignore_errors=True)
    print(tag, "帧", nfr, "脚本错误", errs[:3], "超时" if to else "", flush=True)
    return mp4, errs


def concat(parts, mp4):
    lst = os.path.join(OUT, "_concat.txt")
    with open(lst, "w", encoding="utf-8") as f:
        for p in parts:
            if os.path.exists(p):
                f.write("file '%s'\n" % p.replace("\\", "/"))
    subprocess.run([FF, "-y", "-loglevel", "error", "-f", "concat", "-safe", "0", "-i", lst, "-an", "-c:v", "libx264", "-crf", "20", "-pix_fmt", "yuv420p", mp4], check=True)
    os.remove(lst)
    print("→", mp4, "%.1f MB" % (os.path.getsize(mp4) / 1048576.0))


LINK_ARGS = ["--op=exusiai", "--squad=typhon", "--bot=expert", "--maxprog", "--elite2", "--sptest", "--bal=link/v2_gap=5"]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["all", "one", "link"])
    ap.add_argument("--stage", type=int, default=2)
    ap.add_argument("--mode", type=int, default=3)
    ap.add_argument("--secs", type=float, default=4.0)
    ap.add_argument("--jobs", type=int, default=2)
    ap.add_argument("--t0", type=float, default=30.0)
    ap.add_argument("--extra", default="")
    a = ap.parse_args()
    os.makedirs(OUT, exist_ok=True)
    ex = a.extra.split() if a.extra else []
    if a.cmd == "all":
        clips = GROUPS["all"]
        with ThreadPoolExecutor(a.jobs) as pool:
            res = list(pool.map(lambda c: gallery_clip(c[0], c[1], c[2], "all_%02d_m%d_e%d" % (clips.index(c), c[0], c[1]), ex), clips))
        parts = [r[0] for r in res]
        parts.append(run_clip(a.t0, 8, "all_link", LINK_ARGS, "提丰 · 连携「狩猎灾异」· 能天使队长放技能 → 提丰朝那片敌群里最重的敌人补一支重箭", rtfrom=a.t0 - 3)[0])
        concat(parts, os.path.join(OUT, "typhon_all.mp4"))
    elif a.cmd == "one":
        gallery_clip(a.mode, a.stage, a.secs, "one_m%d_e%d" % (a.mode, a.stage), ex, keep=True)
    elif a.cmd == "link":
        run_clip(a.t0, 10, "typhon_link", LINK_ARGS + ex, "连携「狩猎灾异」· 能天使队长 + 提丰")


if __name__ == "__main__":
    main()
