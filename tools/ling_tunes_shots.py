#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""令三调签名并排（docs/370 §14）：图鉴演示精二、1 倍正常镜头、同种子；清平调（S1，模式 0）/ 逍遥调（S2 后墨弹，模式 1）/ 弦惊调（S3 后剑痕，模式 2）
三遍取同一帧号（三遍都在出招的那一帧：各遍画面变化量归一后取三者最小值最大的帧），裁 760×430 并排。→ build/ling_fx/ling_tunes.png"""
import glob, os, shutil, sys
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from PIL import Image, ImageDraw, ImageFont
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import godot_runner as GR
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GAME = os.path.join(ROOT, "game")
OUT = os.path.join(ROOT, "build", "ling_fx")
RUNS = [(0, "清平调（S1，守·近身）：实心墨印成片 + 宽矮贴地护盾弧"), (1, "逍遥调（S2，远程·鸣瑟）：青色细长提笔 + 贴弹道颤动弦线"), (2, "弦惊调（S3，剑）：大月牙墨弧 + 剑痕直线")]
N = 240
BOX = (220, 150, 980, 580)


def shoot(mode):
    fdir = os.path.join(OUT, "tune_%d" % mode)
    shutil.rmtree(fdir, ignore_errors=True)
    os.makedirs(fdir)
    args = [GR.find_godot(), "--audio-driver", "Dummy", "--fixed-fps", "30", "--path", GAME, "res://tests/fx_audit_shot.tscn", "--",
            "--shot_op=ling", "--shot_stage=2", "--shot_mode=%d" % mode, "--shot_dir=" + fdir.replace("\\", "/"),
            "--shot_start=0.6", "--shot_every=1", "--shot_n=%d" % N, "--shot_w=1280", "--shot_h=720",
            "--bal=fx/px_plane=1", "--bal=gallery/demo_zoom=1", "--seed=11"]
    GR.run_godot(args, 1800)
    return fdir


def main():
    with ThreadPoolExecutor(2) as ex:
        dirs = list(ex.map(lambda r: shoot(r[0]), RUNS))
    acts = []
    for fdir in dirs:
        fs = sorted(glob.glob(os.path.join(fdir, "f_*.png")))
        arr = [np.asarray(Image.open(f).convert("RGB").crop(BOX), dtype=np.int16) for f in fs]
        med = np.median(np.stack(arr[::8]), axis=0)
        def ink(x):   # 新增的墨（比背景暗 40 以上）+ 新增的青边（B − R > 70 且 B > 140）
            dk = (med.sum(axis=2) - x.sum(axis=2)) > 120
            tl = ((x[..., 2] - x[..., 0]) > 70) & (x[..., 2] > 140) & ~(((med[..., 2] - med[..., 0]) > 70) & (med[..., 2] > 140))
            return float(dk.sum()), float(tl.sum())
        dt = np.array([ink(x) for x in arr], dtype=float)
        mode = RUNS[len(acts)][0]   # 各调按自己的签名打分：清平 = 新增黑墨，逍遥 = 新增青，弦惊 = 两者
        a = dt[:, 0] if mode == 0 else (dt[:, 1] if mode == 1 else dt[:, 0] + 2 * dt[:, 1])
        acts.append(a / max(1.0, a.max()))
    n = min(len(a) for a in acts)
    score = np.min(np.stack([a[:n] for a in acts]), axis=0)
    score[: int(n * 0.3)] = -1
    bi = int(np.argmax(score))
    W, H = BOX[2] - BOX[0], BOX[3] - BOX[1]
    fn = ImageFont.truetype("C:/Windows/Fonts/msyh.ttc", 20)
    sheet = Image.new("RGB", (W * 3 + 40, H + 70), (16, 18, 22))
    d = ImageDraw.Draw(sheet)
    d.text((10, 6), "令 · 三调签名（精二，1 倍正常镜头，同种子，同一帧 第 %d 帧 ≈ %.1f 秒）" % (bi, 0.6 + bi / 30.0), font=fn, fill=(255, 255, 255))
    for i, (fdir, (mode, name)) in enumerate(zip(dirs, RUNS)):
        f = os.path.join(fdir, "f_%04d.png" % bi)
        sheet.paste(Image.open(f).convert("RGB").crop(BOX), (10 + i * (W + 10), 64))
        d.text((14 + i * (W + 10), 36), name, font=fn, fill=(230, 230, 230))
    sheet.save(os.path.join(OUT, "ling_tunes.png"))
    print("frame", bi)
    if not os.environ.get("KEEP"):
        for fdir in dirs:
            shutil.rmtree(fdir, ignore_errors=True)


if __name__ == "__main__":
    main()
