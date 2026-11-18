#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""（v6 版，docs/370 §12：v5 | v6，fx/ling_v6=0/1）令特效 v4 | v5 1 倍并排截图 + 洇开 4 帧连拍（docs/370 §11）：图鉴演示场景、正常游戏镜头（gallery/demo_zoom=1），精二，同种子
v4（fx/ling_v5=0）与 v5 各跑：普攻落点（开局逍遥调光弹）、龙出手（S1 后清平扑咬）、S3 墨弧。并排图每段挑 v5 变化最大的一帧，两边取同一帧号；
连拍取 v5 普攻段里「地上变暗」突增的那一帧起 0 / 2 / 4 / 9 帧（约 0 / 1 / 2 / 4 拍），放大 2 倍看洇开过程。输出 build/ling_fx/ling_v5_compare.png、ling_v5_seep.png。"""
import glob, os, shutil, sys
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import godot_runner as GR

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GAME = os.path.join(ROOT, "game")
OUT = os.path.join(ROOT, "build", "ling_fx")
SEGS = [(1, "普攻落点（逍遥调墨弹）：光弹 → 墨洇进地面", 7.0), (3, "清平调墨击：扫过的地上洇墨", 4.0), (0, "龙出手：墨从龙尾 / 龙爪甩出、落地洇开", 5.0), (2, "S3 弦惊月牙墨弧（半透明，扫过处地上洇墨）", 6.0)]


def shoot(v5, mode, secs):
    fdir = os.path.join(OUT, "v6s_%d_%d" % (v5, mode))
    shutil.rmtree(fdir, ignore_errors=True)
    os.makedirs(fdir)
    args = [GR.find_godot(), "--audio-driver", "Dummy", "--fixed-fps", "30", "--path", GAME, "res://tests/fx_audit_shot.tscn", "--",
            "--shot_op=ling", "--shot_stage=2", "--shot_mode=%d" % mode, "--shot_dir=" + fdir.replace("\\", "/"),
            "--shot_start=0.6", "--shot_every=1", "--shot_n=%d" % int(secs * 30), "--shot_w=1280", "--shot_h=720",
            "--bal=fx/px_plane=1", "--bal=gallery/demo_zoom=1", "--bal=fx/ling_v6=%d" % v5, "--seed=11"]
    out, err, to = GR.run_godot(args, 1800)
    return fdir, GR.script_errors(out or "", err or "")


def load(fdir, box):
    fs = sorted(glob.glob(os.path.join(fdir, "f_*.png")))
    return fs, [np.asarray(Image.open(f).convert("RGB").crop(box), dtype=np.int16) for f in fs]


def font(sz):
    return ImageFont.truetype("C:/Windows/Fonts/msyh.ttc", sz) if os.path.exists("C:/Windows/Fonts/msyh.ttc") else ImageFont.load_default()


def main():
    jobs = [(v, m, s) for (m, _, s) in SEGS for v in (0, 1)]
    with ThreadPoolExecutor(2) as ex:
        res = dict(zip(jobs, ex.map(lambda j: shoot(*j), jobs)))
    for j, r in res.items():
        print(j, len(glob.glob(os.path.join(r[0], "f_*.png"))), "帧", r[1][:3])
    W, H = 960, 450
    box = (160, 135, 160 + W, 135 + H)
    fn = font(22)
    sheet = Image.new("RGB", (W * 2 + 30, 44 + len(SEGS) * (H + 40)), (16, 18, 22))
    d = ImageDraw.Draw(sheet)
    d.text((10, 8), "v5（整片半透明压暗）", font=fn, fill=(220, 220, 220))
    d.text((W + 30, 8), "v6（芯实边透 + 朝光一侧湿光 + 提灯暖光池 + 落墨青溅点）", font=fn, fill=(220, 220, 220))
    seep_src = None
    for r, (mode, name, secs) in enumerate(SEGS):
        y = 44 + r * (H + 40)
        d.text((10, y), name + "（精二，1 倍正常镜头；左边令脚下在提灯光里，右边敌群偏暗）", font=fn, fill=(255, 255, 255))
        fs1, a1 = load(res[(1, mode, secs)][0], box)
        _, a0s = load(res[(0, mode, secs)][0], box)
        sc = [np.clip(a0s[i] - a, 0, None).sum() if i > len(a1) * 0.25 and i < len(a0s) else -1 for i, a in enumerate(a1)]
        bi = int(np.argmax(sc))
        name_f = os.path.basename(fs1[bi])
        for c, v in enumerate((0, 1)):
            p = os.path.join(res[(v, mode, secs)][0], name_f)
            if os.path.exists(p):
                sheet.paste(Image.open(p).convert("RGB").crop(box), (c * (W + 30), y + 30))
        if mode == 1:
            seep_src = (fs1, a1)
    sheet.save(os.path.join(OUT, "ling_v6_compare.png"))
    # 洇开连拍：地上变暗像素数突增的那一帧
    fs1, a1 = seep_src
    dark = np.array([float((a.mean(axis=2) < 40).sum()) for a in a1])
    jump = np.diff(dark)
    j0 = int(np.argmax(jump[len(jump) // 4:])) + len(jump) // 4
    # 找洇墨中心：同一帧 v5 比 v4 暗得最多的地方（v4 没有这团墨）
    _, a0 = load(res[(0, 1, SEGS[0][2])][0], box)
    k9 = min(len(a1) - 1, j0 + 9)
    diff = (a0[k9].mean(axis=2) - a1[k9].mean(axis=2)) > 18
    ys, xs = np.where(diff)
    cy, cx = (int(ys.mean()), int(xs.mean())) if len(ys) else (H // 2, W // 2)
    S = 120
    seq = Image.new("RGB", (S * 2 * 4 + 50, S * 2 + 60), (16, 18, 22))
    d2 = ImageDraw.Draw(seq)
    d2.text((10, 6), "v6 普攻落点洇开过程（1 拍 = 1/15 秒，裁 120×120 放大 2 倍）", font=fn, fill=(240, 240, 240))
    for k, off in enumerate([0, 2, 4, 9]):
        i = min(len(fs1) - 1, j0 + off)
        im = Image.open(fs1[i]).convert("RGB").crop(box)
        x0, y0 = max(0, cx - S // 2), max(0, cy - S // 2)
        im = im.crop((x0, y0, x0 + S, y0 + S)).resize((S * 2, S * 2), Image.NEAREST)
        seq.paste(im, (10 + k * (S * 2 + 10), 40))
        d2.text((14 + k * (S * 2 + 10), 44), "第 %d 拍" % round(off / 2), font=font(18), fill=(255, 255, 255))
    seq.save(os.path.join(OUT, "ling_v6_seep.png"))
    print("ok", j0, cx, cy)
    for r in res.values():
        shutil.rmtree(r[0], ignore_errors=True)


if __name__ == "__main__":
    main()
