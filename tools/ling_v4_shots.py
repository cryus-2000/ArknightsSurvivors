#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""令特效 v3 | v4 1 倍并排截图（docs/370 §10）：图鉴演示场景但镜头改成正常游戏缩放（--bal=gallery/demo_zoom=1，不用远景），
精二，三段：S1 后清平调「墨击」/ 开局逍遥调「墨弹」/ S3 宁作吾（弦惊调「剑痕」+ 水面白莲金剑）；同种子 v3（fx/ling_v4=0）与 v4 各跑一遍，
每段挑「墨 + 画面变化」最多的一帧，640×360 1 倍裁切（不缩放），左 v3 右 v4。输出 build/ling_fx/ling_v4_compare.png；中间帧用完即删。"""
import glob, os, shutil, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import godot_runner as GR

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GAME = os.path.join(ROOT, "game")
OUT = os.path.join(ROOT, "build", "ling_fx")
SEGS = [(0, "清平调 · 普攻「墨击」（S1 后）", 5.0), (3, "逍遥调 · 普攻「墨弹」（开局调）", 4.0), (2, "S3 宁作吾：弦惊调「剑痕」+ 水面白莲 + 金柄剑", 6.0)]


def shoot(v4, mode, secs):
    fdir = os.path.join(OUT, "v4s_%d_%d" % (v4, mode))
    shutil.rmtree(fdir, ignore_errors=True)
    os.makedirs(fdir)
    args = [GR.find_godot(), "--audio-driver", "Dummy", "--fixed-fps", "30", "--path", GAME, "res://tests/fx_audit_shot.tscn", "--",
            "--shot_op=ling", "--shot_stage=2", "--shot_mode=%d" % mode, "--shot_dir=" + fdir.replace("\\", "/"),
            "--shot_start=0.6", "--shot_every=1", "--shot_n=%d" % int(secs * 30), "--shot_w=1280", "--shot_h=720",
            "--bal=fx/px_plane=1", "--bal=gallery/demo_zoom=1", "--bal=fx/ling_v4=%d" % v4, "--seed=11"]
    out, err, to = GR.run_godot(args, 1800)
    return fdir, GR.script_errors(out or "", err or "")


def best(fdir, box, skip_frac=0.25):
    fs = sorted(glob.glob(os.path.join(fdir, "f_*.png")))
    arr = [np.asarray(Image.open(f).convert("RGB").crop(box), dtype=np.int16) for f in fs]
    med = np.median(np.stack(arr[::6]), axis=0)
    sc = []
    for i, a in enumerate(arr):
        lum = a.mean(axis=2)
        s = np.abs(a - med).sum() + 30.0 * float((lum < 24).sum())
        if i < len(arr) * skip_frac:
            s = -1
        sc.append(s)
    return fs[int(np.argmax(sc))]


def main():
    jobs = [(v, m, s) for (m, _, s) in SEGS for v in (0, 1)]
    with ThreadPoolExecutor(2) as ex:
        res = list(ex.map(lambda j: shoot(*j), jobs))
    for j, r in zip(jobs, res):
        print(j, len(glob.glob(os.path.join(r[0], "f_*.png"))), "帧", r[1][:3])
    fn = None
    for f in ["C:/Windows/Fonts/msyh.ttc"]:
        if os.path.exists(f):
            fn = ImageFont.truetype(f, 22)
    W, H = 640, 360
    box = (320, 170, 320 + W, 170 + H)
    sheet = Image.new("RGB", (W * 2 + 30, 44 + len(SEGS) * (H + 40)), (16, 18, 22))
    d = ImageDraw.Draw(sheet)
    d.text((10, 8), "v3（现状）", font=fn, fill=(220, 220, 220))
    d.text((W + 30, 8), "v4：粗笔大块 + 墨下纸晕 + 停 0.7–0.8 秒；S3 水面光圈 + 白莲 + 金柄剑 + 龙头祥云旋", font=fn, fill=(220, 220, 220))
    for r, (mode, name, _) in enumerate(SEGS):
        y = 44 + r * (H + 40)
        d.text((10, y), name + "（精二，1 倍，正常游戏镜头）", font=fn, fill=(255, 255, 255))
        f1 = best(res[jobs.index((1, mode, SEGS[r][2]))][0], box)
        idx = os.path.basename(f1)
        for c, v in enumerate((0, 1)):
            fdir = res[jobs.index((v, mode, SEGS[r][2]))][0]
            p = os.path.join(fdir, idx)   # 同一帧号：同种子同时刻
            if os.path.exists(p):
                sheet.paste(Image.open(p).convert("RGB").crop(box), (c * (W + 30), y + 30))
    p = os.path.join(OUT, "ling_v4_compare.png")
    sheet.save(p)
    print(p)
    for r in res:
        shutil.rmtree(r[0], ignore_errors=True)


if __name__ == "__main__":
    main()
