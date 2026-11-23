#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""提丰特效重做样张（docs/404 §8，11-23）：三个方向（--bal=fx/ty_dir=1/2/3）各录一条 ≤ 10 秒图鉴演示
（普攻 → S1 → S2 → S3 剑雨 → 终结技，tests/fx_audit_shot.tscn，1280×720，--fixed-fps 30 逐帧 = 原速 30 帧、原色、静音），
再出一张关键帧拼图（每招 3 帧，2 倍裁切放大，最近邻）。

  python tools/typhon_fx_dir.py probe --mode 2 --stage 2 --secs 5      单段长录（留帧在 build/typhon_fx2/fr_probe_*，挑窗口用）
  python tools/typhon_fx_dir.py dir --d 1                               方向 A：build/typhon_fx2/dir_A.mp4 + dir_A_sheet.png
  python tools/typhon_fx_dir.py all                                     三个方向
本机同时至多 2 个 Godot（--jobs 缺省 2），窗口在屏幕外、静音（--audio-driver Dummy）。
"""
import argparse, glob, os, shutil, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import godot_runner as GR
import imageio_ffmpeg

FF = imageio_ffmpeg.get_ffmpeg_exe()
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GAME = os.path.join(ROOT, "game")
OUT = os.path.join(GR.common_root(), "build", "typhon_fx2")
SHEET_NAME = ["dir_A"]
EXTRA = []   # 额外 --bal=…（对照用）
ZOOM = [0.68]   # 图鉴演示镜头缩放（缺省 0.68 ≈ 实机的 0.57 倍）；full 用 1.2 ≈ 实机战斗尺寸
NAMES = {1: "A 白羽紫晕", 2: "B 黑矢影猎", 3: "C 冰原寒星"}
TAG = {1: "A", 2: "B", 3: "C"}
# (模式, 精英阶段, 起录秒, 时长, 标签, 拼图取帧（段内秒）)
SEGS = [
    (3, 0, 1.0, 1.6, "普攻「猎矢」", [0.30, 0.45, 0.62]),
    (0, 0, 1.2, 1.8, "S1「迅捷打击·γ型」", [0.5, 1.0, 1.4]),
    (1, 1, 1.6, 2.0, "S2「冰原秩序」（换原作动作）", [0.6, 1.0, 1.5]),
    (2, 2, 2.0, 2.6, "S3「“永恒狩猎”」剑雨", [0.8, 0.95, 1.1]),
    (4, 2, 3.3, 2.0, "终结技「冰原的影子」", [0.5, 0.7, 0.95]),
]
# 定 A 后的全招式演示（11-23）：普攻分精零 / 精一（满层黑箭）/ 精二（钉影），技能各录一段
FULL = [
    (3, 0, 1.0, 2.0, "普攻「猎矢」· 精零", []),
    (3, 1, 6.5, 2.5, "普攻 · 精一「锐如兽牙」1–4 层紫倒刺、满层黑箭", []),
    (3, 2, 2.0, 3.0, "普攻 · 精二「钉影」每第 3 箭插地黑箭", []),
    (0, 0, 1.2, 2.6, "S1「迅捷打击·γ型」蓝紫火苗、冷蓝箭", []),
    (1, 1, 1.4, 3.0, "S2「冰原秩序」换原作动作、双箭弓弧、白弓弧罩身", []),
    (2, 2, 2.0, 3.6, "S3「“永恒狩猎”」斜上放箭 → 剑雨 + 范围圈", []),
    (4, 2, 3.0, 2.6, "终结技「冰原的影子」", []),
]


def font(sz):
    from PIL import ImageFont
    for f in ["C:/Windows/Fonts/msyh.ttc", "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc"]:
        if os.path.exists(f):
            return ImageFont.truetype(f, sz)
    return ImageFont.load_default()


def label(fdir, text):
    from PIL import Image, ImageDraw
    fn = font(26)
    for p in sorted(glob.glob(os.path.join(fdir, "f_*.png"))):
        im = Image.open(p).convert("RGB")
        d = ImageDraw.Draw(im)
        d.rectangle((10, 10, 24 + int(d.textlength(text, font=fn)), 52), fill=(0, 0, 0))
        d.text((17, 14), text, font=fn, fill=(255, 255, 255))
        im.save(p)


def clip(mode, stage, start, secs, tag, dv):
    fdir = os.path.join(OUT, "fr_" + tag)
    shutil.rmtree(fdir, ignore_errors=True)
    os.makedirs(fdir)
    args = [GR.find_godot(), "--audio-driver", "Dummy", "--fixed-fps", "30", "--path", GAME, "res://tests/fx_audit_shot.tscn", "--",
            "--shot_op=typhon", "--shot_stage=%d" % stage, "--shot_mode=%d" % mode, "--shot_dir=" + fdir.replace("\\", "/"),
            "--shot_start=%g" % start, "--shot_every=1", "--shot_n=%d" % int(round(secs * 30)), "--shot_w=1280", "--shot_h=720",
            "--bal=fx/px_plane=1", "--bal=fx/ty_dir=%d" % dv, "--bal=gallery/demo_zoom=%g" % ZOOM[0], "--bal=fx/hit_flash_mul=0", "--seed=11"] + EXTRA
    out, err, to = GR.run_godot(args, 1800)
    open(os.path.join(OUT, tag + ".log"), "w", encoding="utf-8").write((out or "") + "\n" + (err or ""))
    errs = GR.script_errors(out or "", err or "")
    print(tag, "帧", len(glob.glob(os.path.join(fdir, "f_*.png"))), "脚本错误", errs[:3], "超时" if to else "", flush=True)
    return fdir, errs


CROP = (430, 205, 830, 430) if False else (360, 250, 880, 500)   # 干员 + 前方敌群（图鉴演示镜头固定），2 倍放大


def pick(fdir, n, secs):
    """按帧间差挑特效最多的 n 帧（相隔至少 5 帧）：普攻的箭只飞 0.1 秒，固定时间点抓不到"""
    from PIL import Image, ImageChops, ImageStat
    m = int(round(secs * 30))
    prev = None
    sc = []
    for i in range(m):
        p = os.path.join(fdir, "raw_%04d.png" % i)
        if not os.path.exists(p):
            break
        im = Image.open(p).convert("L").crop(CROP)
        sc.append(sum(ImageStat.Stat(ImageChops.difference(im, prev)).sum) if prev is not None else 0.0)
        prev = im
    out = []
    for k in range(n):   # 分 n 段各取帧间差最大的一帧（不让三帧都落在同一下命中白闪上）
        lo, hi = len(sc) * k // n, len(sc) * (k + 1) // n
        if hi > lo:
            out.append(max(range(lo, hi), key=lambda i: sc[i]))
    return out


def sheet(dv, fdirs):
    from PIL import Image, ImageDraw
    fn = font(22)
    cw, ch, sc = CROP[2] - CROP[0], CROP[3] - CROP[1], 2
    rows = len(SEGS)
    W, H = cw * sc * 3, (ch * sc + 40) * rows + 50
    out = Image.new("RGB", (W, H), (20, 18, 26))
    dr = ImageDraw.Draw(out)
    dr.text((12, 10), "提丰特效样张 · 方向 %s（每招 3 帧，2 倍裁切放大，原色）" % NAMES[dv], font=fn, fill=(255, 255, 255))
    for r, (seg, fdir) in enumerate(zip(SEGS, fdirs)):
        y0 = 50 + r * (ch * sc + 40)
        dr.text((12, y0 + 6), seg[4], font=fn, fill=(220, 210, 255))
        for c, fi in enumerate(pick(fdir, 3, seg[3])):
            im = Image.open(os.path.join(fdir, "raw_%04d.png" % fi)).convert("RGB")
            out.paste(im.crop(CROP).resize((cw * sc, ch * sc), Image.NEAREST), (c * cw * sc, y0 + 36))
    pth = os.path.join(OUT, "%s_sheet.png" % SHEET_NAME[0])
    out.save(pth)
    return pth


def enc(fdir, mp4):
    subprocess.run([FF, "-y", "-loglevel", "error", "-framerate", "30", "-i", os.path.join(fdir, "f_%04d.png"), "-an",
                    "-c:v", "libx264", "-crf", "18", "-pix_fmt", "yuv420p", mp4], check=True)


def run_dir(dv, jobs, segs=None, name=None):
    global SEGS
    if segs is not None:
        SEGS = segs
    SHEET_NAME[0] = name or ("dir_%s" % TAG[dv])
    tags = ["d%s_%d" % (TAG[dv], i) for i in range(len(SEGS))]
    with ThreadPoolExecutor(jobs) as pool:
        res = list(pool.map(lambda i: clip(SEGS[i][0], SEGS[i][1], SEGS[i][2], SEGS[i][3], tags[i], dv), range(len(SEGS))))
    fdirs = [r[0] for r in res]
    for fdir in fdirs:   # 拼图用未加字的原帧
        for p in glob.glob(os.path.join(fdir, "f_*.png")):
            shutil.copy(p, p.replace("f_", "raw_"))
    sh = sheet(dv, fdirs)
    parts = []
    for i, fdir in enumerate(fdirs):
        label(fdir, "提丰 · 方向 %s · %s" % (NAMES[dv], SEGS[i][4]))
        mp = os.path.join(OUT, tags[i] + ".mp4")
        enc(fdir, mp)
        parts.append(mp)
    lst = os.path.join(OUT, "_concat_%s.txt" % TAG[dv])
    with open(lst, "w", encoding="utf-8") as f:
        for p in parts:
            f.write("file '%s'\n" % p.replace("\\", "/"))
    mp4 = os.path.join(OUT, "%s.mp4" % SHEET_NAME[0])
    subprocess.run([FF, "-y", "-loglevel", "error", "-f", "concat", "-safe", "0", "-i", lst, "-an", "-c:v", "libx264", "-crf", "18", "-pix_fmt", "yuv420p", mp4], check=True)
    os.remove(lst)
    for p in parts:
        os.remove(p)
    for fdir in fdirs:
        shutil.rmtree(fdir, ignore_errors=True)
    print("→", mp4, sh, flush=True)
    return [e for r in res for e in r[1]]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["probe", "dir", "all", "full"])
    ap.add_argument("--d", type=int, default=1)
    ap.add_argument("--mode", type=int, default=3)
    ap.add_argument("--stage", type=int, default=2)
    ap.add_argument("--start", type=float, default=0.6)
    ap.add_argument("--secs", type=float, default=5.0)
    ap.add_argument("--jobs", type=int, default=2)
    ap.add_argument("--zoom", type=float, default=1.2)
    a = ap.parse_args()
    os.makedirs(OUT, exist_ok=True)
    if a.cmd == "probe":
        ZOOM[0] = a.zoom
        clip(a.mode, a.stage, a.start, a.secs, "probe_m%d_d%d" % (a.mode, a.d), a.d)
    elif a.cmd == "full":
        ZOOM[0] = a.zoom
        run_dir(1, a.jobs, FULL, "typhon_A_full")
    elif a.cmd == "dir":
        run_dir(a.d, a.jobs)
    else:
        for dv in (1, 2, 3):
            run_dir(dv, a.jobs)


if __name__ == "__main__":
    main()
