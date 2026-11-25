# -*- coding: utf-8 -*-
"""像素密度量测（11-25，协调人【任务】「萨米 Boss 像素和背景像素不匹配」）：
每个敌人一局 --spawntest=<id> --spawnhold，加 --bal=render/optical_int_zoom=1（光学整数镜头：1280×720 下 1 美术像素恰好 = 2 屏幕像素），
截第 SHOT 帧，分别裁 地面 / 队长 / 敌人，量：
  edge2 = 颜色跳变落在偶数格线上的比例（1.0 = 完全落在 2 像素格上 = 和地面同一像素格；0.5 = 随机，混了别的密度）
  run1  = 宽 1 屏幕像素的色块占比（> 0 说明有比 1 美术像素还细的细节：高清层或被非整数缩放重采样）
  blk   = 2×2 对齐块内四个像素同色的比例（越接近 1 越「方」）
输出 F:/ArknightsSurvivors_build/px_density/ 里的 crops、x6 放大对照图 px_density_cmp.png 与 px_density.json。

    python tools/px_density_probe.py [--jobs 2] [--sheet-only]
"""
import argparse, json, os, shutil, sys
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from PIL import Image, ImageDraw, ImageFont

TOOLS = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(TOOLS)
sys.path.insert(0, TOOLS)
import godot_runner as GR

OUT = "F:/ArknightsSurvivors_build/px_density"
SHOT = 72
# (主题, 敌人 id, 档)
CASES = [
    ("sami", "husk", "普通"), ("sami", "hound", "普通"), ("sami", "frostd", "精英"), ("sami", "uamord", "精英"),
    ("sami", "blade", "中期 Boss"), ("sami", "shaman", "中期 Boss（3:30）"), ("sami", "vine", "中期 Boss"), ("sami", "shaman2", "中期 Boss（7:00）"),
    ("sami", "will", "结局 Boss"), ("sami", "lead", "结局 Boss"), ("sami", "cresson", "结局 Boss"), ("sami", "khan", "结局 Boss（双王）"),
    ("deep_sea", "bone", "普通"), ("deep_sea", "runner", "普通"), ("deep_sea", "pocket", "精英"), ("deep_sea", "mother", "精英"),
    ("deep_sea", "carmen", "中期 Boss"), ("deep_sea", "path", "中期 Boss"), ("deep_sea", "ishar", "结局 Boss"), ("deep_sea", "izumik", "结局 Boss"),
]
FONT = ImageFont.truetype(r"C:\Windows\Fonts\msyh.ttc", 15)


def shoot(game, theme, eid):
    sd = os.path.join(OUT, "_%s_%s" % (theme, eid))
    shutil.rmtree(sd, ignore_errors=True)
    os.makedirs(sd)
    cmd = [GR.find_godot(), "--path", game, "--resolution", "1280x720", "--audio-driver", "Dummy", "--fixed-fps", "60", "--",
           "--balance", "--theme=" + theme, "--seed=1", "--op=mizuki", "--spawntest=" + eid, "--spawnhold", "--nohud",
           "--bal=render/optical_int_zoom=1", "--shotdir=" + sd]
    o, e, to = GR.run_godot(cmd, 240)
    p = os.path.join(sd, "shot_spawn_%s_%03d.png" % (eid, SHOT))
    pos = [l.split() for l in o.splitlines() if l.startswith("SPAWNPOS %d " % SHOT)]
    if not os.path.exists(p) or not pos:
        return None
    dst = os.path.join(OUT, "%s_%s.png" % (theme, eid))
    shutil.copy2(p, dst)
    json.dump([float(pos[0][3]), float(pos[0][4])], open(dst[:-4] + ".json", "w"))
    shutil.rmtree(sd, ignore_errors=True)
    return dst


def _edges(a):
    a = a.astype(int)
    ex = np.abs(np.diff(a, axis=1)).max(axis=2) > 6
    ey = np.abs(np.diff(a, axis=0)).max(axis=2) > 6
    return ex, ey


def ground_phase(full):
    """地面（左下一块）的像素格相位：跳变位置 x % 2、y % 2 取多数"""
    ex, ey = _edges(full[560:700, 40:400])
    px = int(np.bincount((np.nonzero(ex)[1] + 1 + 40) % 2, minlength=2).argmax())
    py = int(np.bincount((np.nonzero(ey)[0] + 1 + 560) % 2, minlength=2).argmax())
    return px, py


def stats(full, box, ph):
    """box = (x0, y0, x1, y1) 全图坐标；ph = 地面格相位。
    edge2 = 跳变落在地面同一 2 像素格线上的比例；run1 = 1 像素宽色块占比；blk = 按地面格对齐的 2×2 块同色比例"""
    x0, y0, x1, y1 = box
    a = full[y0:y1, x0:x1]
    ex, ey = _edges(a)
    xs = np.nonzero(ex)[1] + 1 + x0
    ys = np.nonzero(ey)[0] + 1 + y0
    n = len(xs) + len(ys)
    if n == 0:
        return {"edge2": None, "run1": None, "blk": None, "n": 0}
    on = np.sum(xs % 2 == ph[0]) + np.sum(ys % 2 == ph[1])
    runs = []
    for row in ex:
        runs += list(np.diff(np.nonzero(row)[0]))
    for col in ey.T:
        runs += list(np.diff(np.nonzero(col)[0]))
    runs = np.array(runs) if runs else np.array([2])
    # 2×2 块按地面格对齐：格线在 x % 2 == ph[0] 处 → 块起点同相位
    bx = x0 + ((ph[0] - x0) % 2)
    by = y0 + ((ph[1] - y0) % 2)
    b = full[by:y1, bx:x1].astype(int)
    h, w = b.shape[0] // 2 * 2, b.shape[1] // 2 * 2
    b = b[:h, :w].reshape(h // 2, 2, w // 2, 2, 3)
    same = (np.abs(b - b[:, :1, :, :1]).max(axis=(1, 3, 4)) <= 6)
    return {"edge2": round(float(on / n), 3), "run1": round(float(np.mean(runs == 1)), 3), "blk": round(float(same.mean()), 3), "n": int(n)}


def body_mask_crop(full, cx, cy, boss):
    bw, bh = (200, 220) if boss else (90, 90)
    x0 = int(cx - bw // 2) // 2 * 2
    y0 = int(cy - bh + (60 if boss else 24)) // 2 * 2
    return full[y0:y0 + bh, x0:x0 + bw], (x0, y0, bw, bh)


def analyse():
    res = []
    for theme, eid, tier in CASES:
        p = os.path.join(OUT, "%s_%s.png" % (theme, eid))
        if not os.path.exists(p):
            res.append({"theme": theme, "id": eid, "tier": tier, "missing": True})
            continue
        full = np.array(Image.open(p).convert("RGB"))
        cx, cy = json.load(open(p[:-4] + ".json"))
        boss = "Boss" in tier
        crop, box = body_mask_crop(full, cx, cy, boss)
        ph = ground_phase(full)
        x0, y0, bw, bh = box
        core = (x0 + bw // 5, y0 + bh // 5, x0 + bw * 4 // 5, y0 + bh * 4 // 5)   # 只量框中心 60%（多半是敌人身上）
        res.append({"theme": theme, "id": eid, "tier": tier, "box": box, "phase": ph,
                    "enemy": stats(full, core, ph), "ground": stats(full, (40, 600, 240, 700), ph),
                    "leader": stats(full, (608, 318, 672, 382), ph)})
    json.dump(res, open(os.path.join(OUT, "px_density.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    return res


def sheet(res):
    Z = 6
    cells = []
    for r in res:
        if r.get("missing"):
            continue
        full = Image.open(os.path.join(OUT, "%s_%s.png" % (r["theme"], r["id"]))).convert("RGB")
        x0, y0, bw, bh = r["box"]
        # 放大看：敌人身上一块 64×64 + 旁边地面 32×64 拼在一起（同屏同倍率）
        cxm, cym = x0 + bw // 2, y0 + bh // 2
        e = full.crop((cxm - 32, cym - 32, cxm + 32, cym + 32))
        cells.append((r, e))
    g0 = Image.open(os.path.join(OUT, "sami_husk.png")).convert("RGB")
    W = 64 * Z
    cols = 6
    rows = (len(cells) + 2 + cols - 1) // cols
    img = Image.new("RGB", (cols * (W + 12) + 12, 44 + rows * (W + 64)), (30, 34, 42))
    dr = ImageDraw.Draw(img)
    dr.text((12, 10), "1 美术像素 = 2 屏幕像素（optical_int_zoom=1，1280×720）再放大 ×6：每个美术像素应是 12×12 的方块；更细 = 混了别的像素密度", font=FONT, fill=(255, 235, 150))
    extra = [({"theme": "sami", "id": "地面", "tier": "雪地地面", "enemy": res[0]["ground"]}, g0.crop((80, 600, 144, 664))),
             ({"theme": "sami", "id": "队长", "tier": "干员（水月）", "enemy": res[0]["leader"]}, g0.crop((608, 318, 672, 382)))]
    for i, (r, e) in enumerate(extra + cells):
        x = 12 + (i % cols) * (W + 12)
        y = 44 + (i // cols) * (W + 64)
        img.paste(e.resize((W, W), Image.NEAREST), (x, y + 40))
        s = r["enemy"]
        dr.text((x, y), "%s %s · %s" % ("萨米" if r["theme"] == "sami" else "水月", r["id"], r["tier"]), font=FONT, fill=(220, 225, 235))
        dr.text((x, y + 19), "格线对齐 %s · 细于1格 %s · 方块 %s" % (s["edge2"], s["run1"], s["blk"]), font=FONT, fill=(160, 200, 255))
    p = os.path.join(OUT, "px_density_cmp.png")
    img.save(p)
    print(p, img.size)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--jobs", type=int, default=2)
    ap.add_argument("--sheet-only", action="store_true")
    ap.add_argument("ids", nargs="*", help="只重截这些 主题:id（缺省全部）")
    a = ap.parse_args()
    os.makedirs(OUT, exist_ok=True)
    if not a.sheet_only:
        game = os.path.join(ROOT, "game")
        GR.ensure_imported(game)
        with ThreadPoolExecutor(a.jobs) as ex:
            todo = [c for c in CASES if not a.ids or "%s:%s" % (c[0], c[1]) in a.ids]
            list(ex.map(lambda c: shoot(game, c[0], c[1]), todo))
    res = analyse()
    for r in res:
        if r.get("missing"):
            print(r["theme"], r["id"], "没截到")
        else:
            print("%-8s %-8s %-14s 敌人 %s | 地面 %s | 队长 %s" % (r["theme"], r["id"], r["tier"], r["enemy"], r["ground"], r["leader"]))
    sheet(res)


if __name__ == "__main__":
    main()
