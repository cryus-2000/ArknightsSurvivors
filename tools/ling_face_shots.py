#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""令龙出手朝向对照（docs/370 §14）：图鉴演示精二、正常镜头，--bal=fx/ling_face_dbg=1 打出每次出手的帧号 / 种类 / 目标在左右 / 屏幕坐标；
每种龙挑一次目标在左、一次在右，取出手后第 6 帧（出手帧条中段），以龙为中心裁 200×160 放大 2 倍。
  python tools/ling_face_shots.py <标签>     → build/ling_fx/face_<标签>.png（中间帧用完即删）"""
import glob, os, re, shutil, sys
from concurrent.futures import ThreadPoolExecutor
from PIL import Image, ImageDraw, ImageFont
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import godot_runner as GR
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GAME = os.path.join(ROOT, "game")
OUT = os.path.join(ROOT, "build", "ling_fx")
RUNS = {0: 6.0, 1: 7.0, 2: 9.0}
KINDS = ["qp", "xy", "xy2", "xj", "xj2"]


def shoot(mode, tag):
    fdir = os.path.join(OUT, "face_%s_%d" % (tag, mode))
    shutil.rmtree(fdir, ignore_errors=True)
    os.makedirs(fdir)
    args = [GR.find_godot(), "--audio-driver", "Dummy", "--fixed-fps", "30", "--path", GAME, "res://tests/fx_audit_shot.tscn", "--",
            "--shot_op=ling", "--shot_stage=2", "--shot_mode=%d" % mode, "--shot_dir=" + fdir.replace("\\", "/"),
            "--shot_start=0.6", "--shot_every=1", "--shot_n=%d" % int(RUNS[mode] * 30), "--shot_w=1280", "--shot_h=720",
            "--bal=fx/px_plane=1", "--bal=gallery/demo_zoom=1", "--bal=fx/ling_face_dbg=1", "--seed=11"]
    out, err, to = GR.run_godot(args, 1800)
    return fdir, out or ""


def main():
    tag = sys.argv[1] if len(sys.argv) > 1 else "x"
    with ThreadPoolExecutor(2) as ex:
        res = list(ex.map(lambda m: shoot(m, tag), RUNS))
    picks = {}
    for fdir, out in res:
        fr2idx = {}
        for ln in out.splitlines():
            m = re.match(r"FXSHOT (\d+) (\d+)", ln)
            if m:
                fr2idx[int(m.group(2))] = int(m.group(1))
        for ln in out.splitlines():
            m = re.match(r"LGFACE (\d+) (\w+) (-?1) (-?\d+) (-?\d+)", ln)
            if not m:
                continue
            fr, kind, side, x, y = int(m.group(1)), m.group(2), int(m.group(3)), int(m.group(4)), int(m.group(5))
            key = (kind, side)
            idx = fr2idx.get(fr + 6)
            if key in picks or idx is None or not (100 < x < 1180 and 80 < y < 660):
                continue
            f = os.path.join(fdir, "f_%04d.png" % idx)
            if os.path.exists(f):
                picks[key] = Image.open(f).convert("RGB").crop((x - 100, y - 120, x + 100, y + 40)).resize((400, 320), Image.NEAREST)
    fn = ImageFont.truetype("C:/Windows/Fonts/msyh.ttc", 18)
    cols = [k for k in KINDS if (k, -1) in picks or (k, 1) in picks]
    sheet = Image.new("RGB", (len(cols) * 410 + 10, 2 * 350 + 10), (16, 18, 22))
    d = ImageDraw.Draw(sheet)
    for c, k in enumerate(cols):
        for r, side in enumerate((-1, 1)):
            x0, y0 = 10 + c * 410, 10 + r * 350
            if (k, side) in picks:
                sheet.paste(picks[(k, side)], (x0, y0 + 24))
            d.text((x0, y0), "%s · 目标在%s" % (k, "左" if side < 0 else "右"), font=fn, fill=(255, 255, 255))
    sheet.save(os.path.join(OUT, "face_%s.png" % tag))
    print("picks", sorted(picks))
    for fdir, _ in res:
        shutil.rmtree(fdir, ignore_errors=True)


if __name__ == "__main__":
    main()
