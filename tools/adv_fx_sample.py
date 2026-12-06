# -*- coding: utf-8 -*-
"""进阶杂兵出手特效样张（docs/425 §12.32）：图鉴敌人演示（真实 AI、不死演示靶、只有这一只）里录一段原速 mp4，
--dirs 里的各版本前后拼成一条，左上角标版本。经 godot_runner 静音起 tests/adv_fx_capture.tscn，30 帧，960×540 渲染：
每帧左半 = 1 倍实际观感（960×540 最近邻 ×2 = 1080p 屏幕，取正中 960×1080），右半 = 正中 240×270 放大 4 倍（看细节）。
没有音轨（夹具不接音频）。

用法：python tools/adv_fx_sample.py slider_adv --secs 9 --orbit 60
      python tools/adv_fx_sample.py snsbr_adv --theme sami --secs 14 --cold_demo
输出：主仓库 Claude outputs/adv_mobs_1205/fx/<id>_v2.mp4
"""
import argparse, glob, os, shutil, subprocess, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import godot_runner as GR

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ap = argparse.ArgumentParser()
ap.add_argument("type")
ap.add_argument("--theme", default="deep_sea")
ap.add_argument("--secs", type=float, default=9.0)
ap.add_argument("--orbit", type=float, default=0.0)
ap.add_argument("--frozen_from", type=int, default=-1)
ap.add_argument("--name", default="")
ap.add_argument("--cold_demo", action="store_true", help="凿冰人：两只夹击、推进寒冷量表，录出连中冻住的过程（见夹具说明）")
ap.add_argument("--crowd_from", type=int, default=-1, help="凿冰人：从该帧起再来两只从上下围上来，看出手位错开")
ap.add_argument("--hurt_at", type=int, default=-1)
ap.add_argument("--herd", type=int, default=0)
ap.add_argument("--kill_at", default="")
ap.add_argument("--grid", action="store_true", help="全部普通怪排网格、奇数帧闪白（排查闪白方块）")
ap.add_argument("--flash", action="store_true", help="每 10 帧让全部敌人受击闪白 3 帧（闪白画法对照）")
ap.add_argument("--dirs", default="1", help="要录的版本（0 = 不加特效，同基础型；1 = 加）")
a = ap.parse_args()

OUT = os.path.join(GR.common_root(), "Claude outputs", "adv_mobs_1205", "fx")
os.makedirs(OUT, exist_ok=True)
GR.ensure_imported(os.path.join(ROOT, "game"))
from PIL import Image, ImageDraw, ImageFont
font = ImageFont.truetype(r"C:\Windows\Fonts\msyh.ttc", 30)
LBL = {"0": "不加特效（同基础型）", "1": "进阶型出手"}
seq = os.path.join(GR.common_root(), "build", "adv_fx_sample", a.type, "seq")
shutil.rmtree(seq, ignore_errors=True)
os.makedirs(seq)
n = 0
for dv in a.dirs.split(","):
    fdir = os.path.join(GR.common_root(), "build", "adv_fx_sample", a.type, "d" + dv)
    shutil.rmtree(fdir, ignore_errors=True)
    os.makedirs(fdir)
    args = [GR.find_godot(), "--path", os.path.join(ROOT, "game"), "--audio-driver", "Dummy", "--resolution", "960x540", "res://tests/adv_fx_capture.tscn", "--",
            "--theme=" + a.theme, "--enemy=" + a.type, "--advfx=" + dv, "--frames=%d" % int(a.secs * 30), "--capture=" + fdir.replace(os.sep, "/"),
            "--orbit=%g" % a.orbit, "--frozen_from=%d" % a.frozen_from] + (["--cold_demo"] if a.cold_demo else []) + (["--crowd_from=%d" % a.crowd_from] if a.crowd_from >= 0 else []) +         (["--hurt_at=%d" % a.hurt_at] if a.hurt_at >= 0 else []) + (["--herd=%d" % a.herd] if a.herd > 0 else []) + (["--kill_at=" + a.kill_at] if a.kill_at else []) + (["--flash"] if a.flash else []) + (["--grid"] if a.grid else [])
    out, err, to = GR.run_godot(args, 900)
    if a.grid:
        print([l for l in out.splitlines() if l.startswith("GRID")])
    if os.environ.get("ADVFX_LIST"):   # 排查环 / 盘归属：夹具逐帧打印的特效来源清单
        open(os.path.join(fdir, "fxlist.txt"), "w", encoding="utf-8").write("\n".join(l for l in out.splitlines() if l.startswith("FXL")))
    errs = GR.script_errors(out, err)
    fs = sorted(glob.glob(os.path.join(fdir, "f*.png")))
    if errs or to or not fs:
        print("失败", dv, "超时" if to else "；".join(errs[:3]), len(fs))
        print(out[-2000:], err[-2000:])
        sys.exit(1)
    text = "%s · %s" % (a.name or a.type, LBL.get(dv, dv))
    if a.herd > 0 or a.cold_demo or a.crowd_from >= 0:
        text += " · 群体演示"   # 协调人 12-06：一条只放 1 只怪，多只同种的另录一条并在角上标明
    for p in fs:
        src = Image.open(p).convert("RGB")
        im = Image.new("RGB", (1920, 1080))
        im.paste(src.resize((1920, 1080), Image.NEAREST).crop((480, 0, 1440, 1080)), (0, 0))
        im.paste(src.crop((360, 135, 600, 405)).resize((960, 1080), Image.NEAREST), (960, 0))
        d = ImageDraw.Draw(im)
        d.line([(960, 0), (960, 1080)], fill=(10, 16, 24), width=4)
        for tx, xx in (("1 倍", 12), ("放大 4 倍", 972)):
            tw = d.textlength(tx, font=font)
            d.rectangle([xx - 12, 1030, xx + tw + 12, 1080], fill=(10, 16, 24))
            d.text((xx, 1036), tx, font=font, fill=(235, 240, 245))
        w = d.textlength(text, font=font)
        d.rectangle([0, 0, 24 + w, 50], fill=(10, 16, 24))
        d.text((12, 6), text, font=font, fill=(235, 240, 245))
        im.save(os.path.join(seq, "s%05d.png" % n))
        n += 1
import imageio_ffmpeg
ff = imageio_ffmpeg.get_ffmpeg_exe()
final = os.path.join(OUT, "%s_%s.mp4" % (a.type, a.name or "v2"))
crf = 18
while True:
    subprocess.run([ff, "-y", "-loglevel", "error", "-framerate", "30", "-i", os.path.join(seq, "s%05d.png"), "-c:v", "libx264", "-crf", str(crf), "-preset", "slow",
                    "-pix_fmt", "yuv420p", final], check=True)
    mb = os.path.getsize(final) / 1048576.0
    if mb <= 29.0 or crf >= 34:
        break
    crf += 2
print("帧", n, "；crf", crf, "；%.1f MiB" % mb, final)
