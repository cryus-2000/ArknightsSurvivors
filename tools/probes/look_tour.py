# -*- coding: utf-8 -*-
"""实机画面巡检（12-22）：按主题 / 时段抓真实步长的对局画面，拼成总览图，给美术体检和改前改后对照用。

  py -3.12 tools/probes/look_tour.py shot <名字> --theme=deep_sea --from=420 --n=6 --gap=4 [--seed=13 --op=skalter --squad=texas,exusiai] [-- 额外游戏参数]
  py -3.12 tools/probes/look_tour.py sheet <总览名> <名字1> <名字2> … [--cols=3 --w=960]

shot：快进到 --from 秒再切真实步长，之后每隔 --gap 秒存一张 1920×1080 原尺寸 PNG（共 --n 张）到 build/look_tour/<名字>/。
窗口经 tools/godot_runner 屏幕外、静音、不抢焦点。--game=<目录> 拍 tools/probes/game_snap.py 复制出来的副本（拍的时候可以继续改代码）。sheet：把各组画面按顺序拼一张带标签的 JPG。
"""
import glob, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
TOOLS = os.path.dirname(HERE)
ROOT = os.path.dirname(TOOLS)
sys.path.insert(0, TOOLS)
import godot_runner as gr

OUT = os.path.join(gr.common_root(), "build", "look_tour")


def shot(name, opt, extra):
    d = os.path.join(OUT, name)
    os.makedirs(d, exist_ok=True)
    for f in glob.glob(os.path.join(d, "rec_*.png")):
        os.remove(f)
    t0, n, gap = float(opt.get("--from", "420")), int(opt.get("--n", "6")), float(opt.get("--gap", "4"))
    stride = max(1, int(round(gap * 60)))
    args = [gr.find_godot(), "--path", opt.get("--game", os.path.join(ROOT, "game")), "--fixed-fps", "60", "--resolution", opt.get("--res", "1920x1080"), "--",
            "--balance", "--nodeath", "--bot=expert", "--realtime", "--seed=" + opt.get("--seed", "13"), "--op=" + opt.get("--op", "skalter"),
            "--squad=" + opt.get("--squad", "texas,exusiai"), "--quality=" + opt.get("--quality", "high"), "--theme=" + opt.get("--theme", "deep_sea"),
            "--rtfrom=%g" % t0, "--maxt=%g" % (t0 + n * gap + 1.5), "--recframes=%g,%d" % (t0 + 0.5, n * stride), "--recstride=%d" % stride,
            "--shotdir=" + d] + extra
    out, err, to = gr.run_godot(args, float(opt.get("--timeout", "560")))
    open(os.path.join(d, "run.log"), "w", encoding="utf-8").write(" ".join(args) + "\n" + out + "\n==== stderr\n" + err)
    print(name, "超时" if to else "", len(glob.glob(os.path.join(d, "rec_*.png"))), "张", "脚本错误 %d" % (out + err).count("SCRIPT ERROR"))


def sheet(name, groups, opt):
    from PIL import Image, ImageDraw
    cols, w = int(opt.get("--cols", "3")), int(opt.get("--w", "960"))
    tiles = []
    for gname in groups:
        for i, f in enumerate(sorted(glob.glob(os.path.join(OUT, gname, "rec_*.png")))):
            im = Image.open(f).convert("RGB")
            im = im.resize((w, im.height * w // im.width), Image.LANCZOS)
            ImageDraw.Draw(im).text((8, im.height - 18), "%s #%d" % (gname, i), fill=(255, 255, 0))
            tiles.append(im)
    if not tiles:
        sys.exit("没有图")
    h = tiles[0].height
    rows = (len(tiles) + cols - 1) // cols
    sh = Image.new("RGB", (cols * w, rows * h))
    for i, im in enumerate(tiles):
        sh.paste(im, ((i % cols) * w, (i // cols) * h))
    p = os.path.join(OUT, name + ".jpg")
    sh.save(p, quality=90)
    print(p, sh.size)


if __name__ == "__main__":
    a = sys.argv[1:]
    cut = a.index("--") if "--" in a else len(a)
    opt = {x.split("=", 1)[0]: (x.split("=", 1)[1] if "=" in x else "1") for x in a[:cut] if x.startswith("--")}
    pos = [x for x in a[:cut] if not x.startswith("--")]
    if pos[0] == "shot":
        shot(pos[1], opt, a[cut + 1:])
    else:
        sheet(pos[1], pos[2:], opt)
