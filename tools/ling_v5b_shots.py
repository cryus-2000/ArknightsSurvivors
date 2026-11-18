#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""令 v5 全招式自查联络表（docs/370 §11）：图鉴演示、正常镜头（gallery/demo_zoom=1）、精二，每招按间隔取 8 帧拼一张，查洇墨层位 / 光照 / 叠团。
  python tools/ling_v5b_shots.py [模式…]     缺省 3 0 1 2 4（普攻 / S1 / S2 / S3 / 终结技）
输出 build/ling_fx/v5b_m<模式>.png；中间帧用完即删。本机至多 2 个 Godot，静音。"""
import glob, os, shutil, sys
from concurrent.futures import ThreadPoolExecutor
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import godot_runner as GR

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GAME = os.path.join(ROOT, "game")
OUT = os.path.join(ROOT, "build", "ling_fx")
SECS = {3: 4.0, 0: 5.0, 1: 7.0, 2: 9.0, 4: 6.0}


def shoot(mode):
    fdir = os.path.join(OUT, "v5b_%d" % mode)
    shutil.rmtree(fdir, ignore_errors=True)
    os.makedirs(fdir)
    args = [GR.find_godot(), "--audio-driver", "Dummy", "--fixed-fps", "30", "--path", GAME, "res://tests/fx_audit_shot.tscn", "--",
            "--shot_op=ling", "--shot_stage=2", "--shot_mode=%d" % mode, "--shot_dir=" + fdir.replace("\\", "/"),
            "--shot_start=0.6", "--shot_every=1", "--shot_n=%d" % int(SECS[mode] * 30), "--shot_w=1280", "--shot_h=720",
            "--bal=fx/px_plane=1", "--bal=gallery/demo_zoom=1", "--seed=11"] + sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [
            GR.find_godot(), "--audio-driver", "Dummy", "--fixed-fps", "30", "--path", GAME, "res://tests/fx_audit_shot.tscn", "--",
            "--shot_op=ling", "--shot_stage=2", "--shot_mode=%d" % mode, "--shot_dir=" + fdir.replace("\\", "/"),
            "--shot_start=0.6", "--shot_every=1", "--shot_n=%d" % int(SECS[mode] * 30), "--shot_w=1280", "--shot_h=720",
            "--bal=fx/px_plane=1", "--bal=gallery/demo_zoom=1", "--seed=11"]
    out, err, to = GR.run_godot(args, 1800)
    return fdir, GR.script_errors(out or "", err or "")


def main():
    modes = [int(a) for a in sys.argv[1:] if a.isdigit()] or [3, 0, 1, 2, 4]
    with ThreadPoolExecutor(2) as ex:
        res = dict(zip(modes, ex.map(shoot, modes)))
    for m, (fdir, errs) in res.items():
        fs = sorted(glob.glob(os.path.join(fdir, "f_*.png")))
        print(m, len(fs), "帧", errs[:5])
        if not fs:
            continue
        pick = [fs[int(i * (len(fs) - 1) / 7)] for i in range(8)]
        W, H = 640, 360
        sheet = Image.new("RGB", (W * 4, H * 2))
        for i, f in enumerate(pick):
            sheet.paste(Image.open(f).convert("RGB").crop((320, 170, 960, 530)), ((i % 4) * W, (i // 4) * H))
        sheet.save(os.path.join(OUT, "v5b_m%d.png" % m))
        shutil.rmtree(fdir, ignore_errors=True)


if __name__ == "__main__":
    main()
