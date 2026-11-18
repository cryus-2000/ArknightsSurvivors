#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""令（docs/370 v2）原作 | 新版 逐招并排对照图：左 = 原作 prefab 回放关键帧（build/ark_ref/ling/ref/，tools/ref_fx/rebuild_prefab.py 出），
右 = 新版演示录像（build/ling_fx/all_*.mp4，tools/ling_fx_rec.py all 留下的分段）里特效最多的 4 帧（按画面变化量挑、间隔 ≥ 0.2 秒）。
输出 build/ling_fx/ling_compare.png。只读，不开 Godot。
"""
import glob, os, subprocess, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from melee_impact_rec import FF
import godot_runner as GR

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REF = os.path.join(GR.common_root(), "build", "ark_ref", "ling", "ref")
OUT = os.path.join(ROOT, "build", "ling_fx")
ROWS = [   # 名、分段、原作 prefab、新版截取框（1280×720 里的 x, y, w, h）
    ("普攻「灯影」", "all_2_m3_e2", ["ling_skill_01_trail_01", "ling_skill_01_hit_01"], (520, 270, 320, 180)),
    ("S1「重进酒」", "all_5_m0_e2", ["ling_skill_01_start_01", "ling_skill_01_hit_01"], (500, 260, 360, 202)),
    ("S2「笑鸣瑟」", "all_7_m1_e2", ["ling_skill_02_start_01", "ling_skill_02_hit_01"], (480, 250, 400, 226)),
    ("S3「宁作吾」", "all_8_m2_e2", ["ling_skill_03_start_02", "ling_skill_03_hit_01"], (480, 250, 400, 226)),
    ("终结技「诗短梦长」", "all_9_m4_e2", [], (240, 130, 800, 450)),
    ("连携「对影」", "all_link", [], (400, 200, 480, 270)),
]
CW, CH = 320, 180


def font(sz):
    for f in ["C:/Windows/Fonts/msyh.ttc", "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc"]:
        if os.path.exists(f):
            return ImageFont.truetype(f, sz)
    return ImageFont.load_default()


def ref_cells(names):
    out = []
    for n in names:
        p = os.path.join(REF, n + "_ref_keyframes.png")
        if not os.path.exists(p):
            continue
        im = Image.open(p).convert("RGB")
        w, h = im.size
        cw, ch = w // 4, h // 2
        for i in [1, 2]:   # 每个 prefab 取 0.23 / 0.43 秒两帧（起势 + 最满）
            c = im.crop((i * cw + cw // 5, ch // 8, i * cw + 4 * cw // 5, 7 * ch // 8))
            out.append(c.resize((CW, CH), Image.LANCZOS))
    return out[:4]


def new_cells(clip, box):
    mp4 = os.path.join(OUT, clip + ".mp4")
    if not os.path.exists(mp4):
        return []
    x, y, w, h = box
    r = subprocess.run([FF, "-loglevel", "error", "-i", mp4, "-vf", "crop=%d:%d:%d:%d" % (w, h, x, y), "-f", "rawvideo", "-pix_fmt", "rgb24", "-"], capture_output=True)
    fr = np.frombuffer(r.stdout, np.uint8).reshape(-1, h, w, 3)
    med = np.median(fr[::5].astype(np.int16), axis=0)
    lum = fr.mean(axis=3)
    # 按「浓墨像素 + 画面变化」挑帧；整屏发白 / 压暗的帧（冲击帧、定格）不挑
    score = np.array([np.abs(f.astype(np.int16) - med).sum() + 40.0 * float((l < 22).sum()) - (1e12 if (l.mean() > 120 or l.mean() < 18) else 0.0) for f, l in zip(fr, lum)])
    picks = []
    for i in np.argsort(-score):
        if all(abs(int(i) - j) >= 6 for j in picks):
            picks.append(int(i))
        if len(picks) == 4:
            break
    return [Image.fromarray(fr[i]).resize((CW, CH), Image.LANCZOS) for i in sorted(picks)]


def main():
    fn, fs = font(20), font(14)
    LW = 230
    W = LW + CW * 8 + 30
    H = 40 + len(ROWS) * (CH + 10)
    cv = Image.new("RGB", (W, H), (24, 28, 34))
    d = ImageDraw.Draw(cv)
    d.text((LW + 10, 8), "原作（ling.ab prefab 回放）", font=fn, fill=(220, 220, 220))
    d.text((LW + CW * 4 + 40, 8), "新版 v2 水墨（实机演示截帧）", font=fn, fill=(220, 220, 220))
    for k, (name, clip, refs, box) in enumerate(ROWS):
        y = 40 + k * (CH + 10)
        d.text((10, y + CH // 2 - 12), name, font=fn, fill=(255, 255, 255))
        rc = ref_cells(refs)
        for i in range(4):
            x = LW + i * CW
            if i < len(rc):
                cv.paste(rc[i], (x, y))
            else:
                d.rectangle((x, y, x + CW - 2, y + CH - 2), outline=(60, 66, 76))
                if i == 0:
                    d.text((x + 10, y + CH // 2 - 8), "原作无（本作新增）", font=fs, fill=(150, 150, 150))
        for i, c in enumerate(new_cells(clip, box)):
            cv.paste(c, (LW + CW * 4 + 30 + i * CW, y))
    p = os.path.join(OUT, "ling_compare.png")
    cv.save(p)
    print(p, cv.size)


if __name__ == "__main__":
    main()
